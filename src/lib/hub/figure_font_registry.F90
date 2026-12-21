!< figure_font_registry, FIGURE's font registry on the Fortran path: the hub's fonts by name, their icons and fallbacks.
module figure_font_registry
!< figure_font_registry, FIGURE's font registry on the Fortran path: the hub's fonts by name, their icons and fallbacks.
!<
!< szaghi/figure#15 G3 (the hub map's H3, its font half). native/figure_native.cpp's registry in Fortran: `get_font`,
!< `merge_icons`, `em_per_size`, `merge_fallback`, `merge_fallbacks`, `read_font_file`, `apply_fallbacks`,
!< `figure_fonts::adopt` and the entries `fig_set_font`, `fig_add_fallback_font`, `fig_push_font`, `fig_pop_font` and
!< `fig_style_font`, with the C++'s arguments, statuses and messages, over the core's atlas calls (figure_core_fonts,
!< figure_core_layout's `cl_push_font` and `cl_pop_font`):
!<
!< - a font by name, loaded at its first use: 'plex-sans' and 'plex-mono' (the bundled bytes, figure_font_bytes, at 15
!<   pixels), 'proggy' (Dear ImGui's bitmap font at 13 pixels) or a TrueType/OpenType file (its bytes kept here while
!<   the context lives), each with the Lucide icons merged (lowered by 0.23 of the reference size), then Noto Sans Math
!<   and the program's fallbacks, each at the reference size that gives it the text font's em (`em_per_size`, over
!<   stb_truetype through figure_ui_stb); every source's advances bound by 1e30 (Dear ImGui's FLT_MAX overflows above
!<   the reference size);
!< - the program's fallbacks (at most 13: 16 sources a font), merged into every font loaded at once between frames,
!<   else at the next frame's start (the hub calls `apply_fallbacks` there);
!< - Markdown's fonts, made by native/figure_markdown.cpp, adopted (icons, fallbacks, a name);
!< - the default font and its name, the base size for the next frame (`ImGuiStyle::FontSizeBase` and
!<   `_NextFrameFontSizeBase`, through figure_core_style as the style engine commits a style).
!<
!< One registry over the one atlas: the hub, still C++, asks this one for every font by name through the hooks
!< `font_attach` registers (`fig_set_font_hooks`, at `app%init*`): the context's first font, a theme's of the hub's
!< own engine, test_glyph's, Markdown's adoption, the fallbacks at the frame's start, the clear at the context's end.
!< The Fortran frame loop (H4) calls the context's font, the fallbacks and the clear directly (`font_context`,
!< `font_fallbacks`, `font_clear`).
!< The fonts are kept in the order of their names, as the C++'s `std::map` (the fallbacks are merged into them in that
!< order). Every procedure is `recursive`; the registry is the main thread's, as Dear ImGui's atlas.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_funloc, c_funptr, &
                                        c_int, c_int8_t, c_loc, c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_hub_error, only : hub_last_error_set
use figure_core_fonts, only : core_font_add_default_bitmap, core_font_add_ttf, core_font_set_default, &
                              core_font_source, core_font_source_set, core_font_sources
use figure_core_layout, only : cl_pop_font, cl_push_font
use figure_core_scope, only : core_scope_in_frame
use figure_hub_state, only : hub_mode
use figure_font_bytes, only : FONT_LUCIDE, FONT_NOTO_MATH, FONT_PLEX_MONO, FONT_PLEX_SANS, FONT_PLEX_SANS_BOLD, &
                              FONT_PLEX_SANS_BOLD_ITALIC, FONT_PLEX_SANS_ITALIC, font_bytes
use figure_core_style, only : core_style_get, core_style_put
use figure_ui_style, only : ui_style
use figure_ui_stb, only : fig_stbtt_font_offset, fig_stbtt_fontinfo_size, fig_stbtt_init_font, &
                          fig_stbtt_scale_for_em, fig_stbtt_scale_for_pixel_height
use figure_core_refloop, only : ref_set_font_hooks

implicit none
private
public :: font_attach, font_set, font_add_fallback, font_push, font_pop, font_style
public :: font_context, font_fallbacks, font_clear
public :: get_font ! G3 H9: the B seam's core_test_glyph (figure_core_query)
public :: font_markdown ! G3 H9 (R3-4): the Fortran Markdown's fonts where no C++ hub makes them

real(c_float),  parameter :: DEFAULT_FONT_SIZE = 15.0_c_float !< The size the interface is drawn at [logical pixels].
real(c_float),  parameter :: PROGGY_FONT_SIZE = 13.0_c_float  !< Dear ImGui's bitmap font, sharp at this size only.
real(c_float),  parameter :: MAX_ADVANCE = 1.0e30_c_float     !< Every source's bound on the advances (finite).
integer(int32), parameter :: MAX_SOURCES = 16_int32           !< Sources a font (`ImFontGlyph::SourceIdx`, 4 bits).
integer(int32), parameter :: MAX_FALLBACKS = 13_int32         !< The program's fallbacks (16 less the text font,
                                                              !< Lucide and Noto Sans Math).
integer(int32), parameter :: ERR_CAP = 4096_int32             !< Bytes of a message handed to the hub.
character(len=*), parameter :: DEFAULT_FONT = 'plex-sans'     !< The default font of a new context.

type :: font_entry
   !< A font loaded, by its name.
   character(len=:), allocatable :: name               !< Its name (or path, or Markdown's key).
   type(c_ptr)                   :: font = c_null_ptr  !< `ImFont*`.
   real(c_float)                 :: em = 0.0_c_float   !< Its em per pixel of size (0: unknown).
endtype font_entry

type :: font_file
   !< A font file's bytes, read at run time (the atlas reads them where they are).
   character(len=:), allocatable  :: name     !< Its path.
   integer(c_int8_t), allocatable :: bytes(:) !< Its bytes.
endtype font_file

type(font_entry), allocatable, save         :: fonts(:)     !< The fonts, in the order of their names.
integer(int32),                save         :: nfonts = 0_int32 !< Their number.
type(font_file),  allocatable, save, target :: files(:)     !< The files of the fonts loaded from files.
integer(int32),                save         :: nfiles = 0_int32 !< Their number.
type(font_file),  allocatable, save, target :: fallbacks(:) !< The program's fallbacks, in order.
integer(int32),                save         :: nfallbacks = 0_int32 !< Their number.
integer(int32),                save         :: merged = 0_int32 !< The first ones, merged into the fonts.
character(len=:), allocatable, save         :: default_name !< The default font's name.

interface

   function c_fopen(path, mode) result(file) bind(C, name='fopen')
   !< C's `fopen`.
   import :: c_char, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Path, NUL-terminated.
   character(kind=c_char), intent(in) :: mode(*) !< Mode, NUL-terminated.
   type(c_ptr)                        :: file    !< `FILE*`, null on a failure.
   endfunction c_fopen

   function c_fread(buffer, item, count, file) result(n) bind(C, name='fread')
   !< C's `fread`.
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: buffer !< Where.
   integer(c_size_t), value :: item   !< Bytes an item.
   integer(c_size_t), value :: count  !< Items.
   type(c_ptr),       value :: file   !< `FILE*`.
   integer(c_size_t)        :: n      !< Items read.
   endfunction c_fread

   function c_fclose(file) result(status) bind(C, name='fclose')
   !< C's `fclose`.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr), value :: file   !< `FILE*`.
   integer(c_int)     :: status !< 0 on success.
   endfunction c_fclose
endinterface

contains
   recursive subroutine font_attach()
   !< The hub's fonts by name are this registry's from now on (`fig_set_font_hooks`), the hub's own unused.
   if (.not. allocated(default_name)) default_name = DEFAULT_FONT
   call ref_set_font_hooks(c_funloc(hook_get), c_funloc(hook_adopt), c_funloc(hook_fallbacks), c_funloc(hook_clear), &
                           c_funloc(hook_style), c_funloc(hook_add_fallback))
   endsubroutine font_attach

   recursive function font_set(name, size) result(status)
   !< `fig_set_font`: the default font by name, and the base size (0: keep) from the next frame.
   character(len=*), intent(in) :: name   !< Font.
   real(c_double),   intent(in) :: size   !< Size [logical pixels], in (0, 200]; 0 keep.
   integer(c_int)               :: status !< Status.
   character(len=:), allocatable :: err   !< Message.
   type(c_ptr)                  :: f      !< The font.
   type(ui_style)               :: s      !< Dear ImGui's style.

   if (hub_mode() == 0_c_int) then
      status = fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   if (size < 0.0_c_double .or. size > 200.0_c_double) then
      status = fail(FIG_ERR_ARGUMENT, 'set_font: size must be in (0, 200] pixels')
      return
   endif
   f = get_font(name, err)
   if (.not. c_associated(f)) then
      status = fail(read_or_argument(err), 'set_font: '//err)
      return
   endif
   call core_font_set_default(f)
   default_name = name
   if (size > 0.0_c_double) then
      ! Dear ImGui (1.92) takes the base size at the next NewFrame from _NextFrameFontSizeBase when set, as its own
      ! style editor does: a FontSizeBase written alone between frames does not reach the next frame.
      call core_style_get(s)
      s%font_size_base = real(size, c_float)
      s%next_frame_font_size_base = real(size, c_float)
      call core_style_put(s)
   endif
   status = FIG_OK
   endfunction font_set

   recursive function font_add_fallback(path) result(status)
   !< `fig_add_fallback_font`: a program's fallback font, merged into every font now (between frames) or at the next
   !< frame's start.
   character(len=*), intent(in)   :: path   !< TrueType/OpenType file.
   integer(c_int)                 :: status !< Status.
   character(len=:), allocatable  :: err    !< Message.
   integer(c_int8_t), allocatable, target :: bytes(:) !< The file's bytes.
   integer(int32)                 :: k      !< Counter.

   if (hub_mode() == 0_c_int) then
      status = fail(FIG_ERR_STATE, 'app%add_fallback_font: figure is not initialized')
      return
   endif
   status = FIG_OK
   do k = 1_int32, nfallbacks
      if (same(fallbacks(k)%name, path)) return ! merged already
   enddo
   if (nfallbacks >= MAX_FALLBACKS) then
      status = fail(FIG_ERR_ARGUMENT, "app%add_fallback_font: 13 fallback fonts already (Dear ImGui's 16 per font)")
      return
   endif
   if (.not. read_font_file(path, bytes, err)) then
      status = fail(read_or_argument(err), 'app%add_fallback_font: '//err)
      return
   endif
   if (.not. (em_per_size(c_loc(bytes), size(bytes, kind=c_int)) > 0.0_c_float)) then
      status = fail(FIG_ERR_ARGUMENT, 'app%add_fallback_font: '//path//' is not a font Dear ImGui reads')
      return
   endif
   call grow_files(fallbacks, nfallbacks)
   nfallbacks = nfallbacks + 1_int32
   fallbacks(nfallbacks)%name = path
   call move_alloc(bytes, fallbacks(nfallbacks)%bytes)
   if (.not. core_scope_in_frame()) call apply_fallbacks() ! inside a frame: before the next one
   endfunction font_add_fallback

   recursive function font_push(name, size) result(status)
   !< `fig_push_font`: the font by name (empty: keep) and/or its size (0: keep) until `font_pop`, in a frame.
   character(len=*), intent(in)  :: name   !< Font, or ''.
   real(c_double),   intent(in)  :: size   !< Size [logical pixels], in (0, 200]; 0 keep.
   integer(c_int)                :: status !< Status.
   character(len=:), allocatable :: err    !< Message.
   type(c_ptr)                   :: f      !< The font (null: the current one).

   if (.not. core_scope_in_frame()) then
      status = fail(FIG_ERR_STATE, 'ig_push_font: no frame is open')
      return
   endif
   if (size < 0.0_c_double .or. size > 200.0_c_double) then
      status = fail(FIG_ERR_ARGUMENT, 'ig_push_font: size must be in (0, 200] pixels')
      return
   endif
   f = c_null_ptr
   if (len(name) > 0) then
      f = get_font(name, err)
      if (.not. c_associated(f)) then
         status = fail(read_or_argument(err), 'ig_push_font: '//err)
         return
      endif
   endif
   if (size > 0.0_c_double) then
      call cl_push_font(f, real(size, c_float))
   else
      call cl_push_font(f, 0.0_c_float) ! 0: the current size; null font: the current one
   endif
   status = FIG_OK
   endfunction font_push

   recursive function font_pop() result(status)
   !< `fig_pop_font`: back to the font before the last `font_push`.
   integer(c_int) :: status !< Status.

   if (.not. core_scope_in_frame()) then
      status = fail(FIG_ERR_STATE, 'ig_pop_font: no frame is open')
      return
   endif
   call cl_pop_font()
   status = FIG_OK
   endfunction font_pop

   recursive function font_style(op, name, out, out_len) result(status)
   !< `fig_style_font`, a theme's font: op 0 load (`out` the message on a failure), 1 load and make it the default,
   !< 2 the default font's name into `out`. `out_len` the text's length (`out` holds its first `len(out)` bytes); the
   !< last error is not set.
   integer(c_int),   intent(in)    :: op      !< Operation.
   character(len=*), intent(in)    :: name    !< Font (ops 0, 1).
   character(len=*), intent(inout) :: out     !< Text.
   integer(c_int),   intent(out)   :: out_len !< Its length.
   integer(c_int)                  :: status  !< Status: `FIG_ERR_ARGUMENT` for a font that cannot be loaded.
   character(len=:), allocatable   :: text    !< Text.
   type(c_ptr)                     :: f       !< The font.

   status = FIG_OK
   if (op == 2_c_int) then
      if (.not. allocated(default_name)) default_name = DEFAULT_FONT
      text = default_name
   else
      f = get_font(name, text)
      if (.not. c_associated(f)) then
         status = FIG_ERR_ARGUMENT
      else
         text = ''
         if (op == 1_c_int) then
            call core_font_set_default(f)
            default_name = name
         endif
      endif
   endif
   out_len = len(text, c_int)
   if (len(text) > 0) out(1:min(len(text), len(out))) = text(1:min(len(text), len(out)))
   endfunction font_style

   ! the Fortran frame loop's direct calls (H4), the hooks' work

   recursive subroutine font_context()
   !< A new context's font (`create_contexts`): 'plex-sans' loaded and made the default; on a failure Dear ImGui's
   !< stays, as the hub's.
   character(len=256) :: text   !< A message (not used).
   integer(c_int)     :: n      !< Its length.
   integer(c_int)     :: status !< Status (not used).

   text = ''
   status = font_style(1_c_int, DEFAULT_FONT, text, n)
   endsubroutine font_context

   recursive subroutine font_fallbacks()
   !< The frame's start (`apply_fallbacks`): the fallbacks added inside the last frame, merged.
   call apply_fallbacks()
   endsubroutine font_fallbacks

   recursive subroutine font_clear()
   !< The context's end (`destroy_contexts`): the fonts (the atlas') and the program's fallbacks forgotten.
   call clear()
   endsubroutine font_clear

   ! the hooks the hub calls

   recursive function hook_get(name, name_len, err, cap, err_len) result(font) bind(C)
   !< The hub's `get_font`: a font by name, or null with the message.
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int), value,  intent(in)    :: name_len !< Its length.
   character(kind=c_char), intent(inout) :: err(*)   !< Message.
   integer(c_int), value,  intent(in)    :: cap      !< Its room [bytes].
   integer(c_int),         intent(out)   :: err_len  !< Its length.
   type(c_ptr)                           :: font     !< `ImFont*`.
   character(len=:), allocatable         :: msg      !< Message.

   font = get_font(from_c(name, name_len), msg)
   err_len = 0_c_int
   if (.not. c_associated(font)) call to_c(msg, err, cap, err_len)
   endfunction hook_get

   recursive function hook_adopt(font, key, key_len, label, label_len, err, cap, err_len) result(ok) bind(C)
   !< The hub's `figure_fonts::adopt`: a font made by Markdown, its sources' advances bounded, its first source named
   !< `label` (if any, `label_len` -1 for none), the icons and the fallbacks merged, registered under `key`; 1, or 0
   !< with the message.
   type(c_ptr),            value, intent(in)    :: font      !< `ImFont*`.
   character(kind=c_char),        intent(in)    :: key(*)    !< Key.
   integer(c_int),         value, intent(in)    :: key_len   !< Its length.
   character(kind=c_char),        intent(in)    :: label(*)  !< Label.
   integer(c_int),         value, intent(in)    :: label_len !< Its length (-1: none).
   character(kind=c_char),        intent(inout) :: err(*)    !< Message.
   integer(c_int),         value, intent(in)    :: cap       !< Its room [bytes].
   integer(c_int),                intent(out)   :: err_len   !< Its length.
   integer(c_int)                               :: ok        !< 1 adopted.
   character(len=:), allocatable                :: msg       !< Message.
   logical                                      :: done      !< Adopted.

   if (label_len >= 0_c_int) then
      done = adopt(font, from_c(key, key_len), msg, from_c(label, label_len))
   else
      done = adopt(font, from_c(key, key_len), msg)
   endif
   ok = merge(1_c_int, 0_c_int, done)
   err_len = 0_c_int
   if (.not. done) call to_c(msg, err, cap, err_len)
   endfunction hook_adopt

   recursive subroutine hook_fallbacks() bind(C)
   !< The hub's frame start: the fallbacks added inside the last frame, merged.
   call apply_fallbacks()
   endsubroutine hook_fallbacks

   recursive subroutine hook_clear() bind(C)
   !< The hub's context end: the fonts (the atlas') and the program's fallbacks forgotten.
   call clear()
   endsubroutine hook_clear

   recursive function hook_style(op, name, name_len, out, cap, out_len) result(status) bind(C)
   !< The hub's `fig_style_font`.
   integer(c_int), value,  intent(in)    :: op       !< Operation.
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int), value,  intent(in)    :: name_len !< Its length.
   character(kind=c_char), intent(inout) :: out(*)   !< Text.
   integer(c_int), value,  intent(in)    :: cap      !< Its room [bytes].
   integer(c_int),         intent(out)   :: out_len  !< Its length.
   integer(c_int)                        :: status   !< Status.
   character(len=ERR_CAP)                :: text     !< Text.
   integer(c_int)                        :: n        !< Its length.

   text = ''
   status = font_style(op, from_c(name, name_len), text, n)
   out_len = n
   call to_c(text(1:min(int(n), ERR_CAP)), out, cap, n)
   endfunction hook_style

   recursive function hook_add_fallback(path, path_len) result(status) bind(C)
   !< The hub's `fig_add_fallback_font`.
   character(kind=c_char), intent(in) :: path(*)  !< Path.
   integer(c_int), value,  intent(in) :: path_len !< Its length.
   integer(c_int)                     :: status   !< Status.

   status = font_add_fallback(from_c(path, path_len))
   endfunction hook_add_fallback

   ! the registry

   recursive function get_font(name, err) result(font)
   !< `get_font`: a font by name ("plex-sans", "plex-mono", "proggy") or TrueType/OpenType path, loaded at its first
   !< use with the icons and the fallbacks merged; null with the message.
   character(len=*),              intent(in)  :: name !< Name or path.
   character(len=:), allocatable, intent(out) :: err  !< Message (on a failure).
   type(c_ptr)                                :: font !< `ImFont*`.
   integer(c_int8_t), allocatable             :: bytes(:) !< A file's bytes.
   real(c_float)                              :: ref_size !< Reference size [pixels].
   real(c_float)                              :: em       !< The em per pixel of size.
   integer(int32)                             :: k        !< The font's place, or the file's.
   integer(int32)                             :: slash    !< The path's last separator.

   err = ''
   k = find(name)
   if (k > 0_int32) then
      font = fonts(k)%font
      return
   endif
   ref_size = DEFAULT_FONT_SIZE
   em = bundled_em(FONT_PLEX_SANS) ! proggy, a bitmap font, takes Plex Sans's
   if (same(name, 'plex-sans')) then
      font = add_bundled(FONT_PLEX_SANS, DEFAULT_FONT_SIZE, 'IBM Plex Sans', c_null_ptr, 0.0_c_float)
   elseif (same(name, 'plex-mono')) then
      font = add_bundled(FONT_PLEX_MONO, DEFAULT_FONT_SIZE, 'IBM Plex Mono', c_null_ptr, 0.0_c_float)
      em = bundled_em(FONT_PLEX_MONO)
   elseif (same(name, 'proggy')) then
      ! its reference size given explicitly (the default, 13, when left implicit): Dear ImGui merges a font with an
      ! explicit size, as the icons need for their finite bound on the advances, only into one with an explicit size
      ref_size = PROGGY_FONT_SIZE
      font = core_font_add_default_bitmap(PROGGY_FONT_SIZE, MAX_ADVANCE)
   else
      if (.not. read_font_file(name, bytes, err)) then
         font = c_null_ptr
         return
      endif
      k = 0_int32
      do slash = 1_int32, nfiles
         if (same(files(slash)%name, name)) k = slash
      enddo
      if (k == 0_int32) then
         call grow_files(files, nfiles)
         nfiles = nfiles + 1_int32
         k = nfiles
         files(k)%name = name
      endif
      call move_alloc(bytes, files(k)%bytes)
      slash = max(index(name, '/', back=.true.), index(name, '\', back=.true.))
      font = core_font_add_ttf(c_loc(files(k)%bytes), size(files(k)%bytes, kind=c_int), DEFAULT_FONT_SIZE, &
                               name(slash + 1:), c_null_ptr, 0.0_c_float, MAX_ADVANCE)
      if (c_associated(font)) em = em_per_size(c_loc(files(k)%bytes), size(files(k)%bytes, kind=c_int))
   endif
   if (.not. c_associated(font)) then
      err = 'cannot load the font '//name
      return
   endif
   if (.not. merge_icons(font, ref_size)) then
      err = 'cannot merge the icons into the font '//name
      font = c_null_ptr
      return
   endif
   if (.not. merge_fallbacks(font, em, err)) then
      font = c_null_ptr
      return
   endif
   call register(name, font, em)
   endfunction get_font

   recursive function font_markdown(md_fonts) result(status)
   !< The Markdown renderer's fonts (native/figure_markdown.cpp's `fig_markdown_fonts` without imgui_rich_md's
   !< context): IBM Plex Sans regular, bold, italic and bold italic at 16 pixels, as imgui_rich_md's FontCollection loads
   !< them, and IBM Plex Mono at the text size (15) for the code; made at the first call of an application (a source
   !< named as imgui_rich_md names it, then adopted under FIGURE's key and name: the icons, the em, the program's
   !< fallbacks), found by their keys afterwards; forgotten with the context's fonts (`font_clear`). `FIG_ERR_STATE` before init,
   !< `FIG_ERR_FAILED` when a font cannot be made ("markdown: " and the reason).
   type(c_ptr), intent(out) :: md_fonts(5) !< `ImFont*`: regular, bold, italic, bold italic, code.
   integer(c_int)           :: status      !< Status.
   integer(int32),   parameter :: FACES(5) = [FONT_PLEX_SANS, FONT_PLEX_SANS_BOLD, FONT_PLEX_SANS_ITALIC, &
                                              FONT_PLEX_SANS_BOLD_ITALIC, FONT_PLEX_MONO] !< Bundled fonts.
   real(c_float),    parameter :: SIZES(5) = [16.0_c_float, 16.0_c_float, 16.0_c_float, 16.0_c_float, &
                                              DEFAULT_FONT_SIZE] !< Reference sizes [pixels].
   character(len=*), parameter :: STEMS(5) = [character(len=28) :: 'IBMPlexSans-Regular 16', 'IBMPlexSans-Bold 16', &
      'IBMPlexSans-RegularItalic 16', 'IBMPlexSans-BoldItalic 16', 'Inconsolata-Medium 15'] !< imgui_rich_md's names.
   character(len=*), parameter :: KEYS(5) = [character(len=22) :: '<markdown>', '<markdown bold>', &
      '<markdown italic>', '<markdown bold italic>', '<markdown code>'] !< FIGURE's keys.
   character(len=*), parameter :: LABELS(5) = [character(len=25) :: 'IBM Plex Sans (Markdown)', 'IBM Plex Sans Bold', &
      'IBM Plex Sans Italic', 'IBM Plex Sans Bold Italic', 'IBM Plex Mono (Markdown)'] !< FIGURE's names.
   character(len=:), allocatable :: err !< Message.
   integer(int32)                :: k   !< Font.
   integer(int32)                :: i   !< Its place.

   md_fonts = c_null_ptr
   if (hub_mode() == 0_c_int) then
      status = fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   status = FIG_OK
   i = find(trim(KEYS(1)))
   if (i > 0_int32) then ! made already in this application
      do k = 1_int32, 5_int32
         i = find(trim(KEYS(k)))
         if (i > 0_int32) md_fonts(k) = fonts(i)%font
      enddo
      return
   endif
   do k = 1_int32, 5_int32
      md_fonts(k) = add_bundled(FACES(k), SIZES(k), trim(STEMS(k)), c_null_ptr, 0.0_c_float)
      if (.not. c_associated(md_fonts(k))) then
         md_fonts = c_null_ptr
         status = fail(FIG_ERR_FAILED, 'markdown: cannot load the font '//trim(KEYS(k)))
         return
      endif
      if (.not. adopt(md_fonts(k), trim(KEYS(k)), err, trim(LABELS(k)))) then
         md_fonts = c_null_ptr
         status = fail(FIG_ERR_FAILED, 'markdown: '//err)
         return
      endif
   enddo
   endfunction font_markdown

   recursive function adopt(font, key, err, label) result(ok)
   !< `figure_fonts::adopt`: a font made elsewhere (Markdown's) made one of the registry's.
   type(c_ptr),                   intent(in)           :: font  !< `ImFont*`.
   character(len=*),              intent(in)           :: key   !< Key.
   character(len=:), allocatable, intent(out)          :: err   !< Message (on a failure).
   character(len=*),              intent(in), optional :: label !< Its first source's name.
   logical                                             :: ok    !< Adopted.
   real(c_float)                                       :: ref_size !< Its reference size [pixels].
   type(c_ptr)                                         :: data     !< Its bytes.
   integer(c_int)                                      :: n        !< Their number.
   real(c_float)                                       :: em       !< Its em per pixel of size.
   integer(int32)                                      :: k        !< Source.

   err = ''
   ok = .false.
   if (core_font_sources(font) == 0_int32) then
      err = 'cannot load the font '//key
      return
   endif
   ! as get_font: a finite bound on the advances (FLT_MAX overflows to infinity above the reference size), before any
   ! glyph
   do k = 1_int32, core_font_sources(font)
      call core_font_source_set(font, k, MAX_ADVANCE)
   enddo
   if (present(label)) call core_font_source_set(font, 1_int32, MAX_ADVANCE, label)
   call core_font_source(font, 1_int32, ref_size, data, n)
   if (.not. merge_icons(font, ref_size)) then
      err = 'cannot merge the icons into the font '//key
      return
   endif
   em = em_per_size(data, n)
   if (.not. merge_fallbacks(font, em, err)) return
   call register(key, font, em) ! the program's fallbacks added later reach it too (apply_fallbacks)
   ok = .true.
   endfunction adopt

   recursive function merge_icons(dst, ref_size) result(ok)
   !< `merge_icons`: the Lucide icons merged into a text font just added (its reference size): lowered by 0.23 of
   !< the size, they are centred on the capitals of IBM Plex Sans.
   type(c_ptr),   intent(in) :: dst      !< `ImFont*`.
   real(c_float), intent(in) :: ref_size !< Its reference size [pixels].
   logical                   :: ok       !< Merged.

   ok = c_associated(add_bundled(FONT_LUCIDE, ref_size, 'Lucide', dst, 0.23_c_float * ref_size))
   endfunction merge_icons

   recursive function merge_fallback(dst, dst_em, data, n, name) result(ok)
   !< `merge_fallback`: a fallback font merged into a text font after its sources, at the reference size that gives it
   !< the text font's em; false with 16 sources already.
   type(c_ptr),      intent(in) :: dst    !< `ImFont*`.
   real(c_float),    intent(in) :: dst_em !< Its em per pixel of size (0: unknown).
   type(c_ptr),      intent(in) :: data   !< The fallback's bytes.
   integer(c_int),   intent(in) :: n      !< Their number.
   character(len=*), intent(in) :: name   !< Its name.
   logical                      :: ok     !< Merged.
   real(c_float)                :: ref_size !< The text font's reference size [pixels].
   real(c_float)                :: src_em   !< The fallback's em per pixel of size.
   real(c_float)                :: scaled   !< The fallback's reference size [pixels].
   type(c_ptr)                  :: first    !< The text font's bytes (unused).
   integer(c_int)               :: first_n  !< Their number (unused).

   ok = .false.
   if (core_font_sources(dst) >= MAX_SOURCES) return ! ImFontGlyph::SourceIdx has 4 bits
   call core_font_source(dst, 1_int32, ref_size, first, first_n)
   src_em = em_per_size(data, n)
   scaled = ref_size
   if (dst_em > 0.0_c_float .and. src_em > 0.0_c_float) scaled = ref_size * dst_em / src_em
   ok = c_associated(core_font_add_ttf(data, n, scaled, name, dst, 0.0_c_float, MAX_ADVANCE))
   endfunction merge_fallback

   recursive function merge_fallbacks(dst, dst_em, err) result(ok)
   !< `merge_fallbacks`: the fallbacks of a text font, in order: Noto Sans Math (bundled), then the program's merged.
   type(c_ptr),                   intent(in)    :: dst    !< `ImFont*`.
   real(c_float),                 intent(in)    :: dst_em !< Its em per pixel of size.
   character(len=:), allocatable, intent(inout) :: err    !< Message (on a failure).
   logical                                      :: ok     !< Merged.
   integer(c_int8_t), pointer                   :: math(:) !< Noto Sans Math's bytes.
   integer(int32)                               :: k       !< Counter.

   math => font_bytes(FONT_NOTO_MATH)
   ok = merge_fallback(dst, dst_em, c_loc(math), size(math, kind=c_int), 'Noto Sans Math')
   if (.not. ok) then
      err = 'cannot merge the fallback font Noto Sans Math'
      return
   endif
   do k = 1_int32, merged
      ok = merge_fallback(dst, dst_em, c_loc(fallbacks(k)%bytes), size(fallbacks(k)%bytes, kind=c_int), &
                          base_name(fallbacks(k)%name))
      if (.not. ok) then
         err = 'cannot merge the fallback font '//fallbacks(k)%name
         return
      endif
   enddo
   endfunction merge_fallbacks

   recursive subroutine apply_fallbacks()
   !< `apply_fallbacks`: the fallbacks added since the last merge, into every font loaded so far (those loaded later
   !< get them in get_font), between frames (a merge discards the font's baked glyphs).
   integer(int32) :: k    !< Font.
   logical        :: done !< Merged (not checked: font_add_fallback checked the file, a full font is left).

   do while (merged < nfallbacks)
      merged = merged + 1_int32
      do k = 1_int32, nfonts
         done = merge_fallback(fonts(k)%font, fonts(k)%em, c_loc(fallbacks(merged)%bytes), &
                               size(fallbacks(merged)%bytes, kind=c_int), base_name(fallbacks(merged)%name))
      enddo
   enddo
   endsubroutine apply_fallbacks

   recursive subroutine clear()
   !< The fonts forgotten (they belong to the context's atlas), with the files' bytes and the program's fallbacks (they
   !< belong to its application: a new init starts without them).
   if (allocated(fonts)) deallocate(fonts)
   if (allocated(files)) deallocate(files)
   if (allocated(fallbacks)) deallocate(fallbacks)
   nfonts = 0_int32
   nfiles = 0_int32
   nfallbacks = 0_int32
   merged = 0_int32
   default_name = DEFAULT_FONT
   endsubroutine clear

   recursive function read_font_file(name, bytes, err) result(ok)
   !< `read_font_file`: a font file's bytes, checked to be TrueType or OpenType; false with the message ("cannot read
   !< ..." or "... is not a TrueType or OpenType font"). Read with C's stdio, as the C++ reads it.
   character(len=*),               intent(in)    :: name     !< Path.
   integer(c_int8_t), allocatable, intent(out)   :: bytes(:) !< Its bytes.
   character(len=:),  allocatable, intent(inout) :: err      !< Message.
   logical                                       :: ok       !< Read, and a font.
   integer(c_size_t), parameter                  :: CHUNK = 65536_c_size_t !< Bytes a read.
   character(kind=c_char), allocatable           :: path(:)  !< The path, NUL-terminated.
   integer(c_int8_t), allocatable, target        :: buf(:)   !< Read so far.
   integer(c_int8_t), allocatable                :: grown(:) !< Room grown.
   type(c_ptr)                                   :: file     !< `FILE*`.
   integer(c_size_t)                             :: n        !< Bytes read.
   integer(c_size_t)                             :: got      !< Bytes in the last read.
   integer(int32)                                :: i        !< Counter.
   integer(c_int)                                :: closed   !< fclose's status.

   ok = .false.
   allocate(path(len(name) + 1))
   do i = 1_int32, len(name, int32)
      path(i) = name(i:i)
   enddo
   path(len(name) + 1) = c_null_char
   file = c_fopen(path, 'rb'//c_null_char)
   if (.not. c_associated(file)) then
      err = 'cannot read the font '//name
      return
   endif
   allocate(buf(CHUNK))
   n = 0_c_size_t
   do
      if (n + CHUNK > size(buf, kind=c_size_t)) then
         allocate(grown(2_c_size_t * size(buf, kind=c_size_t)))
         grown(1:n) = buf(1:n)
         call move_alloc(grown, buf)
      endif
      got = c_fread(c_loc(buf(n + 1_c_size_t)), 1_c_size_t, CHUNK, file)
      if (got <= 0_c_size_t) exit
      n = n + got
   enddo
   closed = c_fclose(file)
   allocate(bytes(n))
   bytes(1:n) = buf(1:n)
   ! TrueType (00 01 00 00, "true") or OpenType with TrueType or CFF outlines ("OTTO"): Dear ImGui reads them. Over 100
   ! bytes, as AddFontFromMemoryTTF asserts: a shorter file with a font's tag would have stb_truetype read its table
   ! directory past the end of the data; the table directory the header declares (12 bytes and 16 a table) within the
   ! data, for the same reason
   if (n > 100_c_size_t) then
      ok = (bytes(1) == 0_c_int8_t .and. bytes(2) == 1_c_int8_t .and. bytes(3) == 0_c_int8_t .and. &
            bytes(4) == 0_c_int8_t) .or. magic(bytes, 'true') .or. magic(bytes, 'OTTO')
      if (ok) ok = 12_c_size_t + 16_c_size_t * (256_c_size_t * iand(int(bytes(5), c_size_t), 255_c_size_t) + &
                                                iand(int(bytes(6), c_size_t), 255_c_size_t)) <= n
   endif
   if (.not. ok) err = name//' is not a TrueType or OpenType font'
   endfunction read_font_file

   ! helpers

   recursive function add_bundled(font, size_pixels, name, merge_into, offset_y) result(added)
   !< A bundled font's bytes added (not owned: they are static), its advances bound.
   integer(int32),   intent(in) :: font        !< `FONT_*`.
   real(c_float),    intent(in) :: size_pixels !< Reference size [pixels].
   character(len=*), intent(in) :: name        !< Name.
   type(c_ptr),      intent(in) :: merge_into  !< The font merged into (null: a new one).
   real(c_float),    intent(in) :: offset_y    !< Vertical offset of the glyphs [pixels].
   type(c_ptr)                  :: added       !< `ImFont*`.
   integer(c_int8_t), pointer   :: bytes(:)    !< Its bytes.

   bytes => font_bytes(font)
   added = core_font_add_ttf(c_loc(bytes), size(bytes, kind=c_int), size_pixels, name, merge_into, offset_y, &
                             MAX_ADVANCE)
   endfunction add_bundled

   recursive function bundled_em(font) result(em)
   !< A bundled font's em per pixel of size.
   integer(int32), intent(in) :: font     !< `FONT_*`.
   real(c_float)              :: em       !< Em.
   integer(c_int8_t), pointer :: bytes(:) !< Its bytes.

   bytes => font_bytes(font)
   em = em_per_size(c_loc(bytes), size(bytes, kind=c_int))
   endfunction bundled_em

   recursive function em_per_size(data, n) result(em)
   !< `em_per_size`: a font's em in pixels per pixel of the size Dear ImGui draws it at (it sizes a font by its height
   !< from ascent to descent, stb_truetype's ScaleForPixelHeight); 0 when the bytes are not a font stb_truetype reads.
   type(c_ptr),    intent(in)     :: data       !< The font's bytes.
   integer(c_int), intent(in)     :: n          !< Their number.
   real(c_float)                  :: em         !< Em per pixel of size.
   integer(c_int8_t), pointer     :: bytes(:)   !< The bytes.
   integer(c_int8_t), allocatable :: info(:)    !< A `stbtt_fontinfo`.
   real(c_float)                  :: per_em     !< 1 / unitsPerEm.
   real(c_float)                  :: per_height !< 1 / (ascent - descent).

   em = 0.0_c_float
   if (.not. c_associated(data) .or. n <= 0_c_int) return
   call c_f_pointer(data, bytes, [n])
   allocate(info(fig_stbtt_fontinfo_size()))
   if (fig_stbtt_init_font(info, bytes, fig_stbtt_font_offset(bytes, 0_c_int)) == 0_c_int) return
   per_em = fig_stbtt_scale_for_em(info, 1.0_c_float)
   per_height = fig_stbtt_scale_for_pixel_height(info, 1.0_c_float)
   if (per_em > 0.0_c_float .and. per_height > 0.0_c_float) em = per_height / per_em
   endfunction em_per_size

   recursive subroutine register(name, font, em)
   !< A font registered under its name (replacing one of the same name), in the order of the names.
   character(len=*), intent(in) :: name !< Name.
   type(c_ptr),      intent(in) :: font !< `ImFont*`.
   real(c_float),    intent(in) :: em   !< Its em per pixel of size.
   type(font_entry), allocatable :: grown(:) !< Room grown.
   integer(int32)               :: k    !< Place.
   integer(int32)               :: i    !< Counter.

   k = find(name)
   if (k == 0_int32) then
      if (.not. allocated(fonts)) allocate(fonts(8))
      if (nfonts == size(fonts, kind=int32)) then
         allocate(grown(2_int32 * nfonts))
         do i = 1_int32, nfonts
            if (allocated(fonts(i)%name)) then ! not move_alloc: nvfortran loses the length (#21)
               grown(i)%name = fonts(i)%name
               deallocate(fonts(i)%name)
            elseif (allocated(grown(i)%name)) then
               deallocate(grown(i)%name)
            endif
            grown(i)%font = fonts(i)%font
            grown(i)%em = fonts(i)%em
         enddo
         call move_alloc(grown, fonts)
      endif
      k = nfonts + 1_int32
      do while (k > 1_int32)
         if (.not. less(name, fonts(k - 1_int32)%name)) exit
         if (allocated(fonts(k - 1_int32)%name)) then ! not move_alloc: nvfortran loses the length (#21)
            fonts(k)%name = fonts(k - 1_int32)%name
            deallocate(fonts(k - 1_int32)%name)
         elseif (allocated(fonts(k)%name)) then
            deallocate(fonts(k)%name)
         endif
         fonts(k)%font = fonts(k - 1_int32)%font
         fonts(k)%em = fonts(k - 1_int32)%em
         k = k - 1_int32
      enddo
      nfonts = nfonts + 1_int32
      fonts(k)%name = name
   endif
   fonts(k)%font = font
   fonts(k)%em = em
   endsubroutine register

   recursive function find(name) result(k)
   !< A font's place by name; 0 if none.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: k    !< Place.
   integer(int32)               :: i    !< Counter.

   k = 0_int32
   do i = 1_int32, nfonts
      if (same(fonts(i)%name, name)) then
         k = i
         return
      endif
   enddo
   endfunction find

   recursive subroutine grow_files(list, n)
   !< Room for one more file in a list of `n`, the bytes kept where they are (the atlas reads them there).
   type(font_file), allocatable, intent(inout) :: list(:)  !< List.
   integer(int32),               intent(in)    :: n        !< Files in it.
   type(font_file), allocatable                :: grown(:) !< Room grown.
   integer(int32)                              :: i        !< Counter.

   if (.not. allocated(list)) allocate(list(4))
   if (n < size(list, kind=int32)) return
   allocate(grown(2_int32 * n))
   do i = 1_int32, n
      if (allocated(list(i)%name)) then ! not move_alloc: nvfortran loses the length (#21)
         grown(i)%name = list(i)%name
         deallocate(list(i)%name)
      elseif (allocated(grown(i)%name)) then
         deallocate(grown(i)%name)
      endif
      call move_alloc(list(i)%bytes, grown(i)%bytes)
   enddo
   call move_alloc(grown, list)
   endsubroutine grow_files

   pure function same(a, b) result(yes)
   !< Two texts equal, byte for byte and in length (as `std::string`'s ==; Fortran's pads with blanks).
   character(len=*), intent(in) :: a   !< Text.
   character(len=*), intent(in) :: b   !< Text.
   logical                      :: yes !< Equal.

   yes = len(a) == len(b)
   if (yes) yes = a == b
   endfunction same

   pure function less(a, b) result(yes)
   !< `std::string`'s <: the bytes compared as unsigned, then the lengths.
   character(len=*), intent(in) :: a   !< Text.
   character(len=*), intent(in) :: b   !< Text.
   logical                      :: yes !< a before b.
   integer(int32)               :: i   !< Counter.

   do i = 1_int32, min(len(a, int32), len(b, int32))
      if (ichar(a(i:i)) /= ichar(b(i:i))) then
         yes = ichar(a(i:i)) < ichar(b(i:i))
         return
      endif
   enddo
   yes = len(a) < len(b)
   endfunction less

   pure function magic(bytes, tag) result(yes)
   !< A file's first four bytes are `tag`.
   integer(c_int8_t), intent(in) :: bytes(:) !< Bytes (more than 4).
   character(len=4),  intent(in) :: tag      !< Tag.
   logical                       :: yes      !< Equal.
   integer(int32)                :: i        !< Counter.

   yes = .true.
   do i = 1_int32, 4_int32
      yes = yes .and. int(bytes(i), int32) == ichar(tag(i:i))
   enddo
   endfunction magic

   pure function base_name(path) result(base)
   !< A path's last part (after its last '/' or '\').
   character(len=*), intent(in)  :: path !< Path.
   character(len=:), allocatable :: base !< Its last part.

   base = path(max(index(path, '/', back=.true.), index(path, '\', back=.true.)) + 1:)
   endfunction base_name

   pure function from_c(text, n) result(s)
   !< A text given as bytes and a length.
   character(kind=c_char), intent(in) :: text(*) !< Bytes.
   integer(c_int),         intent(in) :: n       !< Their number (<= 0: none).
   character(len=:), allocatable      :: s       !< Text.
   integer(int32)                     :: i       !< Counter.

   allocate(character(len=max(0, n)) :: s)
   do i = 1_int32, int(max(0_c_int, n), int32)
      s(i:i) = text(i)
   enddo
   endfunction from_c

   pure subroutine to_c(text, out, cap, n)
   !< A text into a C buffer of `cap` bytes (at most), its length given.
   character(len=*),       intent(in)    :: text   !< Text.
   character(kind=c_char), intent(inout) :: out(*) !< Buffer.
   integer(c_int),         intent(in)    :: cap    !< Its room [bytes].
   integer(c_int),         intent(out)   :: n      !< The text's length.
   integer(int32)                        :: i      !< Counter.

   n = len(text, c_int)
   do i = 1_int32, min(len(text, int32), int(cap, int32))
      out(i) = text(i:i)
   enddo
   endsubroutine to_c

   recursive function read_or_argument(err) result(code)
   !< The status of a font's failure: `FIG_ERR_FAILED` for a file that cannot be read, else `FIG_ERR_ARGUMENT`.
   character(len=*), intent(in) :: err  !< Message.
   integer(c_int)               :: code !< Status.

   code = FIG_ERR_ARGUMENT
   if (len(err) >= 11) then
      if (err(1:11) == 'cannot read') code = FIG_ERR_FAILED
   endif
   endfunction read_or_argument

   recursive function fail(code, msg) result(status)
   !< The hub's `fail`: the calling thread's last error set, the code returned.
   integer(c_int),   intent(in) :: code   !< FIG_ERR_*.
   character(len=*), intent(in) :: msg    !< Message.
   integer(c_int)               :: status !< `code`.

   call hub_last_error_set(msg)
   status = code
   endfunction fail
endmodule figure_font_registry
