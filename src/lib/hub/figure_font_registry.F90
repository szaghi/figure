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

implicit none
private
public :: font_attach, font_set, font_add_fallback, font_push, font_pop, font_style
public :: font_context, font_fallbacks, font_clear
public :: get_font ! G3 H9: the B seam's core_test_glyph (figure_core_query)
public :: font_markdown ! G3 H9 (R3-4): the Fortran Markdown's fonts where no C++ hub makes them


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

interface
   module recursive subroutine font_attach()
   !< The hub's fonts by name are this registry's from now on (`fig_set_font_hooks`), the hub's own unused.
   endsubroutine font_attach

   module recursive function font_set(name, size) result(status)
   !< `fig_set_font`: the default font by name, and the base size (0: keep) from the next frame.
   character(len=*), intent(in) :: name   !< Font.
   real(c_double),   intent(in) :: size   !< Size [logical pixels], in (0, 200]; 0 keep.
   integer(c_int)               :: status !< Status.
   endfunction font_set

   module recursive function font_add_fallback(path) result(status)
   !< `fig_add_fallback_font`: a program's fallback font, merged into every font now (between frames) or at the next
   !< frame's start.
   character(len=*), intent(in)   :: path   !< TrueType/OpenType file.
   integer(c_int)                 :: status !< Status.
   endfunction font_add_fallback

   module recursive function font_push(name, size) result(status)
   !< `fig_push_font`: the font by name (empty: keep) and/or its size (0: keep) until `font_pop`, in a frame.
   character(len=*), intent(in)  :: name   !< Font, or ''.
   real(c_double),   intent(in)  :: size   !< Size [logical pixels], in (0, 200]; 0 keep.
   integer(c_int)                :: status !< Status.
   endfunction font_push

   module recursive function font_pop() result(status)
   !< `fig_pop_font`: back to the font before the last `font_push`.
   integer(c_int) :: status !< Status.
   endfunction font_pop

   module recursive function font_style(op, name, out, out_len) result(status)
   !< `fig_style_font`, a theme's font: op 0 load (`out` the message on a failure), 1 load and make it the default,
   !< 2 the default font's name into `out`. `out_len` the text's length (`out` holds its first `len(out)` bytes); the
   !< last error is not set.
   integer(c_int),   intent(in)    :: op      !< Operation.
   character(len=*), intent(in)    :: name    !< Font (ops 0, 1).
   character(len=*), intent(inout) :: out     !< Text.
   integer(c_int),   intent(out)   :: out_len !< Its length.
   integer(c_int)                  :: status  !< Status: `FIG_ERR_ARGUMENT` for a font that cannot be loaded.
   endfunction font_style

   module recursive subroutine font_context()
   !< A new context's font (`create_contexts`): 'plex-sans' loaded and made the default; on a failure Dear ImGui's
   !< stays, as the hub's.
   endsubroutine font_context

   module recursive subroutine font_fallbacks()
   !< The frame's start (`apply_fallbacks`): the fallbacks added inside the last frame, merged.
   endsubroutine font_fallbacks

   module recursive subroutine font_clear()
   !< The context's end (`destroy_contexts`): the fonts (the atlas') and the program's fallbacks forgotten.
   endsubroutine font_clear

   module recursive function hook_get(name, name_len, err, cap, err_len) result(font) bind(C)
   !< The hub's `get_font`: a font by name, or null with the message.
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int), value,  intent(in)    :: name_len !< Its length.
   character(kind=c_char), intent(inout) :: err(*)   !< Message.
   integer(c_int), value,  intent(in)    :: cap      !< Its room [bytes].
   integer(c_int),         intent(out)   :: err_len  !< Its length.
   type(c_ptr)                           :: font     !< `ImFont*`.
   endfunction hook_get

   module recursive function hook_adopt(font, key, key_len, label, label_len, err, cap, err_len) result(ok) bind(C)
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
   endfunction hook_adopt

   module recursive subroutine hook_fallbacks() bind(C)
   !< The hub's frame start: the fallbacks added inside the last frame, merged.
   endsubroutine hook_fallbacks

   module recursive subroutine hook_clear() bind(C)
   !< The hub's context end: the fonts (the atlas') and the program's fallbacks forgotten.
   endsubroutine hook_clear

   module recursive function hook_style(op, name, name_len, out, cap, out_len) result(status) bind(C)
   !< The hub's `fig_style_font`.
   integer(c_int), value,  intent(in)    :: op       !< Operation.
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int), value,  intent(in)    :: name_len !< Its length.
   character(kind=c_char), intent(inout) :: out(*)   !< Text.
   integer(c_int), value,  intent(in)    :: cap      !< Its room [bytes].
   integer(c_int),         intent(out)   :: out_len  !< Its length.
   integer(c_int)                        :: status   !< Status.
   endfunction hook_style

   module recursive function hook_add_fallback(path, path_len) result(status) bind(C)
   !< The hub's `fig_add_fallback_font`.
   character(kind=c_char), intent(in) :: path(*)  !< Path.
   integer(c_int), value,  intent(in) :: path_len !< Its length.
   integer(c_int)                     :: status   !< Status.
   endfunction hook_add_fallback

   module recursive function get_font(name, err) result(font)
   !< `get_font`: a font by name ("plex-sans", "plex-mono", "proggy") or TrueType/OpenType path, loaded at its first
   !< use with the icons and the fallbacks merged; null with the message.
   character(len=*),              intent(in)  :: name !< Name or path.
   character(len=:), allocatable, intent(out) :: err  !< Message (on a failure).
   type(c_ptr)                                :: font !< `ImFont*`.
   endfunction get_font

   module recursive function font_markdown(md_fonts) result(status)
   !< The Markdown renderer's fonts (native/figure_markdown.cpp's `fig_markdown_fonts` without imgui_rich_md's
   !< context): IBM Plex Sans regular, bold, italic and bold italic at 16 pixels, as imgui_rich_md's FontCollection loads
   !< them, and IBM Plex Mono at the text size (15) for the code; made at the first call of an application (a source
   !< named as imgui_rich_md names it, then adopted under FIGURE's key and name: the icons, the em, the program's
   !< fallbacks), found by their keys afterwards; forgotten with the context's fonts (`font_clear`). `FIG_ERR_STATE` before init,
   !< `FIG_ERR_FAILED` when a font cannot be made ("markdown: " and the reason).
   type(c_ptr), intent(out) :: md_fonts(5) !< `ImFont*`: regular, bold, italic, bold italic, code.
   integer(c_int)           :: status      !< Status.
   endfunction font_markdown
endinterface
endmodule figure_font_registry
