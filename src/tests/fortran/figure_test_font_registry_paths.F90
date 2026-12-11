!< figure_test_font_registry_paths, the font registry on both paths: native/figure_native.cpp's against the Fortran
!< path's figure_font_registry, side by side on one Dear ImGui atlas.
program figure_test_font_registry_paths
!< figure_test_font_registry_paths, the font registry on both paths: native/figure_native.cpp's against the Fortran
!< path's figure_font_registry, side by side on one Dear ImGui atlas.
!<
!< szaghi/figure#15 G3, the hub map's H3 (src/paths/fortran/hub/figure_font_registry.F90). Each operation runs twice:
!< through the hub's C++ entry with the registry hooks NULL (`fig_set_font`, `fig_add_fallback_font`, `fig_push_font`,
!< `fig_pop_font`, `fig_style_font`, `fig_test_glyph`: the C++ registry), then through the Fortran registry (its
!< procedures, or the same entries with the hooks set). The two registries fill the one atlas with fonts of their own,
!< so the fonts they make are compared: every source's configuration (`ImFontConfig`: name, bytes (the bundled ones by
!< address, a file's by their hash), size, merge mode, glyph offset, advances, rasterizer, flags, the font merged into)
!< and the font's own fields, each float by its bits; with the statuses, the messages, the default font and its name,
!< the style's base sizes. The operations:
!<
!< - (a) set_font before init*, then by name: the bundled names, 'proggy', every key of figure_font_bytes (the others
!<   are paths to the hub), font files (a long name cut at 39 bytes), a missing file, an empty name, a file that is not
!<   a font; each with the sizes 0 (keep), 15, 17.5, 200 and the refused -1 and 200.5;
!< - (b) the program's fallbacks: before init*, then 1 to 13 between frames (each merged into every font loaded, the
!<   16 sources of a font reached), a font loaded after them, one added twice, a missing file, a file not a font, a
!<   file stb_truetype does not read, the 14th refused; two added inside a frame, merged at the next frame's start;
!< - (c) push and pop sequences in a frame (a font, a size, both, the current one), the refusals outside a frame and
!<   of a size or a font;
!< - (d) fig_test_glyph over a glyph sample (ASCII, Latin-1, Greek, Lucide icons, Noto Sans Math's symbols, a glyph of
!<   a program's fallback, a glyph no source has) in each font: the source, the pixels, the advance, the height, the
!<   bitmap's hash;
!< - (e) a theme's font (`fig_style_font`'s ops), and the hub's entries reaching the Fortran registry when hooked;
!< - (f) Markdown's five fonts made by native/figure_markdown.cpp and adopted (icons, fallbacks, labels), in two
!<   applications, the C++ registry's and the Fortran one's, with fallbacks added before and after.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funptr, &
                                        c_int, c_int8_t, c_int16_t, c_int64_t, c_long_long, c_null_funptr, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure, only : app_object, FIG_OK
use figure_base, only : figure_last_error
use figure_c_native, only : fig_add_fallback_font, fig_pop_font, fig_push_font, fig_set_font, fig_set_last_error, fig_test_glyph
use figure_cimgui, only : igGetFont, igGetFontSize
use figure_core_fonts, only : core_font_default, core_font_set_default, core_font_source, core_font_sources
use figure_font_bytes, only : FONT_COUNT, FONT_KEYS, font_bytes
use figure_font_registry, only : font_add_fallback, font_attach, font_pop, font_push, font_set, font_style
use figure_hub_loop, only : loop_begin_frame, loop_end_frame
use figure_hub_loop_ref, only : ref_app_init_headless
use figure_style_imgui, only : imgui_style_get, imgui_style_put
use figure_ui_style, only : ui_style

implicit none

type, bind(C) :: im_vector
   !< `ImVector`: size, capacity, data.
   integer(c_int) :: size = 0_c_int     !< Size.
   integer(c_int) :: capacity = 0_c_int !< Capacity.
   type(c_ptr)    :: data               !< Data.
endtype im_vector

type, bind(C) :: dear_font
   !< `ImFont`'s first members (imgui.h, 1.93).
   type(c_ptr)        :: last_baked, owner_atlas !< LastBaked, OwnerAtlas.
   integer(c_int)     :: flags                   !< Flags.
   real(c_float)      :: density                 !< CurrentRasterizerDensity.
   integer(c_int)     :: font_id                 !< FontId.
   real(c_float)      :: legacy_size             !< LegacySize.
   type(im_vector)    :: sources                 !< Sources.
   integer(c_int16_t) :: ellipsis_char           !< EllipsisChar.
   integer(c_int16_t) :: fallback_char           !< FallbackChar.
endtype dear_font

type, bind(C) :: dear_config
   !< `ImFontConfig` (imgui.h, 1.93), up to FontLoaderData.
   character(kind=c_char) :: name(40)                       !< Name.
   type(c_ptr)            :: font_data                      !< FontData.
   integer(c_int)         :: font_data_size                 !< FontDataSize.
   logical(c_bool)        :: owned, merge_mode, pixel_snap_h !< FontDataOwnedByAtlas, MergeMode, PixelSnapH.
   integer(c_int8_t)      :: oversample_h, oversample_v     !< OversampleH, OversampleV.
   integer(c_int16_t)     :: ellipsis_char                  !< EllipsisChar.
   real(c_float)          :: size_pixels                    !< SizePixels.
   type(c_ptr)            :: glyph_ranges, exclude_ranges   !< GlyphRanges, GlyphExcludeRanges.
   real(c_float)          :: glyph_offset(2)                !< GlyphOffset.
   real(c_float)          :: min_adv, max_adv, extra_adv    !< GlyphMin/Max/ExtraAdvanceX.
   integer(c_int)         :: font_no, loader_flags          !< FontNo, FontLoaderFlags.
   real(c_float)          :: multiply, density, extra_scale !< RasterizerMultiply, RasterizerDensity, ExtraSizeScale.
   integer(c_int)         :: flags                          !< Flags.
   type(c_ptr)            :: dst_font, loader, loader_data  !< DstFont, FontLoader, FontLoaderData.
endtype dear_config

type :: snapshot
   !< What one registry shows after an operation.
   integer(c_int)                :: status = 0_c_int !< Status.
   character(len=:), allocatable :: message          !< The last error.
   character(len=:), allocatable :: font             !< A font's description.
   character(len=:), allocatable :: name             !< The default font's name.
   real(c_float)                 :: base = 0.0_c_float !< ImGuiStyle::FontSizeBase.
   real(c_float)                 :: next = 0.0_c_float !< ImGuiStyle::_NextFrameFontSizeBase.
endtype snapshot

interface
   subroutine fig_set_font_hooks(get, adopt, fallbacks, clear, style, add_fallback) bind(C, name='fig_set_font_hooks')
   !< The hub's font registry hooks (NULL: its own registry).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: get, adopt, fallbacks, clear, style, add_fallback !< Hooks.
   endsubroutine fig_set_font_hooks

   function fig_style_font(op, name, name_len, out, cap, out_len) result(status) bind(C, name='fig_style_font')
   !< The hub's font registry for a theme's font.
   import :: c_char, c_int
   implicit none
   integer(c_int), value,  intent(in)    :: op       !< Operation.
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int), value,  intent(in)    :: name_len !< Its length.
   character(kind=c_char), intent(inout) :: out(*)   !< Text.
   integer(c_int), value,  intent(in)    :: cap      !< Its room.
   integer(c_int),         intent(out)   :: out_len  !< Its length.
   integer(c_int)                        :: status   !< Status.
   endfunction fig_style_font

   function fig_markdown_fonts(fonts) result(status) bind(C, name='fig_markdown_fonts')
   !< Markdown's fonts (native/figure_markdown.cpp): regular, bold, italic, bold italic, code.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr), intent(out) :: fonts(5) !< `ImFont*`.
   integer(c_int)           :: status   !< Status.
   endfunction fig_markdown_fonts
endinterface

character(len=*), parameter :: ME = 'figure_test_font_registry_paths' !< This test.
character(len=*), parameter :: LF = new_line('a')                     !< New line.
character(len=*), parameter :: FONTS = 'third_party/fonts/'           !< The bundled fonts' files.
character(len=*), parameter :: STEM = 'figure_test_font_registry_paths_' !< Files written here.
character(len=*), parameter :: LONG = STEM//'a_font_file_named_well_past_thirty_nine_bytes.ttf' !< A long name.
character(len=*), parameter :: JUNK = STEM//'junk.ttf'                !< "true" and junk: not a font stb reads.
character(len=*), parameter :: JUNK_LONG = STEM//'junk_long.ttf'      !< The same over 100 bytes: 1799 tables declared.
integer(int32),   parameter :: NFB = 16_int32                         !< Fallback files written.
integer(int32),   parameter :: SECTIONS = 6_int32                     !< Sections.
character(len=*), parameter :: SECTION_NAMES(SECTIONS) = [character(len=20) :: 'set_font', 'fallbacks', &
                                                          'push and pop', 'test_glyph', 'theme font', 'markdown']

type(app_object) :: app              !< Application.
logical          :: ok(SECTIONS)     !< Outcome of each section.
integer(int32)   :: reported = 0     !< Differences printed.
integer(int64)   :: cases = 0_int64  !< Operations compared.
integer(int32)   :: k                !< Counter.

ok = .true.
call write_files()
call check_before_init(ok(1))
! the hub's C++ loop: the only one that asks a registry through the hub's hooks, so that either registry answers
if (ref_app_init_headless(640_c_int, 480_c_int) /= FIG_OK) error stop ME//': no init'
call check_set_font(ok(1))
call check_fallbacks(ok(2))
call check_push_pop(ok(3))
call check_glyphs(ok(4))
call check_theme_font(ok(5))
call app%destroy()
call check_markdown(ok(6))
call delete_files()
do k = 1, SECTIONS
   write(output_unit, '(A,A,L2)') ME//': ', SECTION_NAMES(k), ok(k)
enddo
write(output_unit, '(A,I0,A)') ME//': ', cases, ' operations compared'
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   ! ---- the two registries -----------------------------------------------------------------------------------------

   subroutine hooks(on)
   !< The Fortran registry hooked into the hub (on), or the hub's own (off).
   logical, intent(in) :: on !< Hooked.

   if (on) then
      call font_attach()
   else
      call fig_set_font_hooks(c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr)
   endif
   endsubroutine hooks

   function default_name() result(name)
   !< The default font's name, as the hub gives it (its own, or the Fortran registry's when hooked).
   character(len=:), allocatable :: name !< Name.
   character(len=4096)           :: buf  !< Text.
   integer(c_int)                :: n    !< Its length.
   integer(c_int)                :: st   !< Status.

   buf = ''
   st = fig_style_font(2_c_int, ' ', 0_c_int, buf, len(buf, c_int), n)
   name = buf(1:min(int(n), len(buf)))
   endfunction default_name

   subroutine take(s, status, font)
   !< A registry's state after an operation.
   type(snapshot), intent(out) :: s      !< Snapshot.
   integer(c_int), intent(in)  :: status !< The operation's status.
   type(c_ptr),    intent(in)  :: font   !< The font to describe.
   type(ui_style)              :: st     !< Dear ImGui's style.

   s%status = status
   s%message = figure_last_error()
   s%font = describe(font)
   s%name = default_name()
   call imgui_style_get(st)
   s%base = st%font_size_base
   s%next = st%next_frame_font_size_base
   endsubroutine take

   subroutine compare(flag, what, c, f)
   !< The C++ registry's snapshot against the Fortran one's.
   logical,          intent(inout) :: flag !< Outcome.
   character(len=*), intent(in)    :: what !< Operation.
   type(snapshot),   intent(in)    :: c    !< C++.
   type(snapshot),   intent(in)    :: f    !< Fortran.

   cases = cases + 1_int64
   if (c%status /= f%status) call mismatch(flag, what//': status '//itoa(int(c%status))//' and '//itoa(int(f%status)))
   if (.not. same(c%message, f%message)) call mismatch(flag, what//': messages'//LF//'  C++: '//c%message//LF// &
                                                       '  F:   '//f%message)
   if (.not. same(c%font, f%font)) call mismatch(flag, what//': fonts'//LF//'  C++: '//c%font//LF//'  F:   '//f%font)
   if (.not. same(c%name, f%name)) call mismatch(flag, what//': default font '//c%name//' and '//f%name)
   if (bits(c%base) /= bits(f%base)) call mismatch(flag, what//': FontSizeBase')
   if (bits(c%next) /= bits(f%next)) call mismatch(flag, what//': _NextFrameFontSizeBase')
   endsubroutine compare

   subroutine reset_state(font, base, next)
   !< The default font and the base sizes put back (between the two runs of an operation).
   type(c_ptr),   intent(in) :: font !< Default font.
   real(c_float), intent(in) :: base !< FontSizeBase.
   real(c_float), intent(in) :: next !< _NextFrameFontSizeBase.
   type(ui_style)            :: st   !< Dear ImGui's style.

   call core_font_set_default(font)
   call imgui_style_get(st)
   st%font_size_base = base
   st%next_frame_font_size_base = next
   call imgui_style_put(st)
   call fig_set_last_error('', 0_c_int)
   endsubroutine reset_state

   subroutine run_set(flag, name, size)
   !< set_font by both registries from the same state.
   logical,          intent(inout) :: flag !< Outcome.
   character(len=*), intent(in)    :: name !< Font.
   real(c_double),   intent(in)    :: size !< Size.
   type(snapshot)                  :: c    !< C++.
   type(snapshot)                  :: f    !< Fortran.
   type(c_ptr)                     :: font0 !< The default font before.
   type(ui_style)                  :: st   !< Dear ImGui's style before.
   integer(c_int)                  :: s    !< Status.

   font0 = core_font_default()
   call imgui_style_get(st)
   call reset_state(font0, st%font_size_base, st%next_frame_font_size_base)
   call hooks(.false.)
   s = fig_set_font(name, len(name, c_int), size)
   call take(c, s, core_font_default())
   call reset_state(font0, st%font_size_base, st%next_frame_font_size_base)
   call hooks(.true.)
   s = font_set(name, size)
   call take(f, s, core_font_default())
   call compare(flag, 'set_font '''//name//''' '//ftoa(size), c, f)
   endsubroutine run_set

   function font_of(registry, name) result(font)
   !< A registry's font by name (loaded if needed), the default font left as it was; null if it cannot be loaded.
   integer,          intent(in) :: registry !< 1 the C++'s, 2 the Fortran's.
   character(len=*), intent(in) :: name     !< Name.
   type(c_ptr)                  :: font     !< `ImFont*`.
   type(c_ptr)                  :: font0    !< The default font.
   character(len=4096)          :: buf      !< Text.
   integer(c_int)               :: n        !< Its length.
   integer(c_int)               :: s        !< Status.

   font0 = core_font_default()
   call hooks(registry == 2)
   s = fig_style_font(1_c_int, name, len(name, c_int), buf, len(buf, c_int), n) ! the registry's either way
   font = c_null_ptr
   if (s == FIG_OK) font = core_font_default()
   call core_font_set_default(font0)
   call hooks(.true.)
   endfunction font_of

   subroutine compare_fonts(flag, what, names)
   !< Every font of a list in both registries.
   logical,          intent(inout) :: flag     !< Outcome.
   character(len=*), intent(in)    :: what     !< Operation.
   character(len=*), intent(in)    :: names(:) !< Fonts.
   character(len=:), allocatable   :: dc, df   !< Descriptions.
   type(c_ptr)                     :: pc, pf   !< The two registries' fonts.
   integer(int32)                  :: i        !< Counter.

   do i = 1_int32, size(names, kind=int32)
      cases = cases + 1_int64
      pc = font_of(1, trim(names(i)))
      pf = font_of(2, trim(names(i)))
      if (c_associated(pc) .and. c_associated(pc, pf)) call mismatch(flag, what//', font '//trim(names(i))// &
                                                                     ': one font for both registries')
      dc = describe(pc)
      df = describe(pf)
      if (.not. same(dc, df)) call mismatch(flag, what//', font '//trim(names(i))//LF//'  C++: '//dc//LF//'  F:   '//df)
   enddo
   endsubroutine compare_fonts

   ! ---- the sections -----------------------------------------------------------------------------------------------

   subroutine check_before_init(flag)
   !< set_font and add_fallback_font before init*.
   logical, intent(inout) :: flag !< Outcome.
   integer(c_int)         :: sc   !< C++ status.
   integer(c_int)         :: sf   !< Fortran status.
   character(len=:), allocatable :: mc, mf !< Messages.

   call hooks(.false.)
   sc = fig_set_font('plex-mono', 9_c_int, 0.0_c_double)
   mc = figure_last_error()
   sf = font_set('plex-mono', 0.0_c_double)
   mf = figure_last_error()
   call compare_status(flag, 'set_font before init', sc, sf, mc, mf)
   sc = fig_add_fallback_font(FONTS//'IBMPlexMono-Regular.ttf', len(FONTS//'IBMPlexMono-Regular.ttf', c_int))
   mc = figure_last_error()
   sf = font_add_fallback(FONTS//'IBMPlexMono-Regular.ttf')
   mf = figure_last_error()
   call compare_status(flag, 'add_fallback_font before init', sc, sf, mc, mf)
   call hooks(.true.)
   endsubroutine check_before_init

   subroutine compare_status(flag, what, sc, sf, mc, mf)
   !< Two statuses and messages.
   logical,          intent(inout) :: flag   !< Outcome.
   character(len=*), intent(in)    :: what   !< Operation.
   integer(c_int),   intent(in)    :: sc, sf !< Statuses.
   character(len=*), intent(in)    :: mc, mf !< Messages.

   cases = cases + 1_int64
   if (sc /= sf) call mismatch(flag, what//': status '//itoa(int(sc))//' and '//itoa(int(sf)))
   if (.not. same(mc, mf)) call mismatch(flag, what//': messages'//LF//'  C++: '//mc//LF//'  F:   '//mf)
   endsubroutine compare_status

   subroutine check_set_font(flag)
   !< (a) set_font by name and size.
   logical, intent(inout) :: flag !< Outcome.
   real(c_double), parameter :: SIZES(6) = [0.0_c_double, 15.0_c_double, 17.5_c_double, 200.0_c_double, &
                                            -1.0_c_double, 200.5_c_double] !< Sizes.
   integer(int32) :: i !< Counter.
   integer(int32) :: j !< Counter.

   ! the context's first font, made through the hook at init: the Fortran registry's, under its name
   cases = cases + 1_int64
   if (.not. same(default_name(), 'plex-sans')) call mismatch(flag, 'init: default font '//default_name())
   if (.not. c_associated(core_font_default(), font_of(2, 'plex-sans'))) &
      call mismatch(flag, 'init: the default font is not the registry''s plex-sans')
   do i = 1_int32, size(SIZES, kind=int32)
      call run_set(flag, 'plex-mono', SIZES(i))
      call run_set(flag, 'plex-sans', SIZES(i))
      call run_set(flag, 'proggy', SIZES(i))
      call run_set(flag, FONTS//'IBMPlexSans-Bold.ttf', SIZES(i))
   enddo
   do j = 1_int32, FONT_COUNT
      call run_set(flag, trim(FONT_KEYS(j)), 0.0_c_double)
   enddo
   call run_set(flag, LONG, 16.0_c_double)
   call run_set(flag, FONTS//'IBMPlexSans-Italic.ttf', 0.0_c_double)
   call run_set(flag, STEM//'missing.ttf', 0.0_c_double)
   call run_set(flag, '', 0.0_c_double)
   call run_set(flag, FONTS//'LICENSE-Lucide.txt', 0.0_c_double)
   call run_set(flag, 'plex-sans', 15.0_c_double)
   endsubroutine check_set_font

   subroutine run_fallback(flag, path)
   !< add_fallback_font by both registries; then every font compared.
   logical,          intent(inout) :: flag !< Outcome.
   character(len=*), intent(in)    :: path !< File.
   integer(c_int)                  :: sc   !< C++ status.
   integer(c_int)                  :: sf   !< Fortran status.
   character(len=:), allocatable   :: mc, mf !< Messages.

   call fig_set_last_error('', 0_c_int)
   call hooks(.false.)
   sc = fig_add_fallback_font(path, len(path, c_int))
   mc = figure_last_error()
   call fig_set_last_error('', 0_c_int)
   call hooks(.true.)
   sf = font_add_fallback(path)
   mf = figure_last_error()
   call compare_status(flag, 'add_fallback_font '//path, sc, sf, mc, mf)
   endsubroutine run_fallback

   subroutine check_fallbacks(flag)
   !< (b) the program's fallbacks.
   logical, intent(inout) :: flag !< Outcome.
   character(len=64), parameter :: LOADED(6) = [character(len=64) :: 'plex-sans', 'plex-mono', 'proggy', &
                                                FONTS//'IBMPlexSans-Bold.ttf', LONG, &
                                                FONTS//'IBMPlexSans-Italic.ttf'] !< Fonts loaded by section (a).
   character(len=64) :: all_fonts(8) !< Every font loaded.
   integer(c_int)    :: running      !< Frame.
   integer(c_int)    :: s            !< Status.
   integer(int32)    :: i            !< Counter.

   all_fonts(1:6) = LOADED
   all_fonts(7) = FONTS//'IBMPlexSans-Regular.ttf' ! loaded after 5 fallbacks
   all_fonts(8) = FONTS//'IBMPlexSans-BoldItalic.ttf' ! loaded after 13
   call compare_fonts(flag, 'no fallback', LOADED)
   call run_fallback(flag, STEM//'missing.ttf')
   call run_fallback(flag, FONTS//'LICENSE-Lucide.txt')
   call run_fallback(flag, JUNK)
   call run_fallback(flag, JUNK_LONG)
   call run_fallback(flag, '')
   do i = 1_int32, 5_int32
      call run_fallback(flag, fallback_file(i))
      call compare_fonts(flag, 'fallback '//itoa(int(i)), LOADED)
   enddo
   call run_fallback(flag, fallback_file(3_int32)) ! added already
   call compare_fonts(flag, 'a font loaded after 5 fallbacks', all_fonts(7:7))
   do i = 6_int32, 11_int32
      call run_fallback(flag, fallback_file(i))
      call compare_fonts(flag, 'fallback '//itoa(int(i)), all_fonts(1:7))
   enddo
   ! two inside a frame: merged at the next frame's start
   s = loop_begin_frame(running)
   call run_fallback(flag, fallback_file(12_int32))
   call run_fallback(flag, fallback_file(13_int32))
   call compare_fonts(flag, 'fallbacks 12, 13 inside a frame', all_fonts(1:7))
   s = loop_end_frame()
   s = loop_begin_frame(running)
   call compare_fonts(flag, 'fallbacks 12, 13 at the next frame', all_fonts(1:7))
   s = loop_end_frame()
   call run_fallback(flag, fallback_file(14_int32)) ! the 14th
   call run_fallback(flag, fallback_file(13_int32)) ! added already, at the limit
   call compare_fonts(flag, 'a font loaded after 13 fallbacks', all_fonts(8:8))
   call compare_fonts(flag, '13 fallbacks', all_fonts)
   cases = cases + 1_int64
   if (core_font_sources(font_of(2, 'plex-sans')) /= 16_int32) call mismatch(flag, 'plex-sans: not 16 sources')
   endsubroutine check_fallbacks

   subroutine check_push_pop(flag)
   !< (c) push and pop sequences, in a frame and outside.
   logical, intent(inout) :: flag !< Outcome.
   character(len=64), parameter :: NAMES(8) = [character(len=64) :: 'plex-mono', '', 'proggy', 'plex-sans', '', &
                                               FONTS//'IBMPlexSans-Bold.ttf', 'plex-mono', ''] !< Pushed fonts.
   real(c_double), parameter :: PSIZES(8) = [0.0_c_double, 20.0_c_double, 13.5_c_double, 0.0_c_double, &
                                             0.0_c_double, 31.0_c_double, 200.0_c_double, 7.25_c_double] !< Sizes.
   character(len=:), allocatable :: dc(:), df(:) !< Descriptions after each step.
   real(c_float)  :: zc(2 * size(NAMES)), zf(2 * size(NAMES)) !< Font sizes after each step.
   integer(c_int) :: sc(2 * size(NAMES)), sf(2 * size(NAMES)) !< Statuses.
   integer(c_int) :: running !< Frame.
   integer(c_int) :: s       !< Status.
   integer(int32) :: i       !< Counter.
   integer(int32) :: n       !< Steps.
   character(len=:), allocatable :: mc, mf !< Messages.

   n = 2_int32 * size(NAMES, kind=int32)
   allocate(character(len=8192) :: dc(n), df(n))
   s = loop_begin_frame(running)
   call hooks(.false.)
   do i = 1_int32, size(NAMES, kind=int32)
      sc(i) = fig_push_font(trim(NAMES(i)), len_trim(NAMES(i), c_int), PSIZES(i))
      dc(i) = describe(igGetFont())
      zc(i) = igGetFontSize()
   enddo
   do i = size(NAMES, kind=int32) + 1_int32, n
      sc(i) = fig_pop_font()
      dc(i) = describe(igGetFont())
      zc(i) = igGetFontSize()
   enddo
   call hooks(.true.)
   do i = 1_int32, size(NAMES, kind=int32)
      sf(i) = font_push(trim(NAMES(i)), PSIZES(i))
      df(i) = describe(igGetFont())
      zf(i) = igGetFontSize()
   enddo
   do i = size(NAMES, kind=int32) + 1_int32, n
      sf(i) = font_pop()
      df(i) = describe(igGetFont())
      zf(i) = igGetFontSize()
   enddo
   do i = 1_int32, n
      cases = cases + 1_int64
      if (sc(i) /= sf(i)) call mismatch(flag, 'push/pop step '//itoa(int(i))//': status')
      if (dc(i) /= df(i)) call mismatch(flag, 'push/pop step '//itoa(int(i))//': font'//LF//'  C++: '//trim(dc(i))// &
                                        LF//'  F:   '//trim(df(i)))
      if (bits(zc(i)) /= bits(zf(i))) call mismatch(flag, 'push/pop step '//itoa(int(i))//': size '// &
                                                   ftoa(real(zc(i), c_double))//' and '//ftoa(real(zf(i), c_double)))
   enddo
   ! refusals in a frame
   call hooks(.false.)
   sc(1) = fig_push_font('plex-mono', 9_c_int, 200.5_c_double)
   mc = figure_last_error()
   call hooks(.true.)
   sf(1) = font_push('plex-mono', 200.5_c_double)
   mf = figure_last_error()
   call compare_status(flag, 'push a size 200.5', sc(1), sf(1), mc, mf)
   call hooks(.false.)
   sc(1) = fig_push_font(STEM//'missing.ttf', len(STEM//'missing.ttf', c_int), 0.0_c_double)
   mc = figure_last_error()
   call hooks(.true.)
   sf(1) = font_push(STEM//'missing.ttf', 0.0_c_double)
   mf = figure_last_error()
   call compare_status(flag, 'push a missing file', sc(1), sf(1), mc, mf)
   call hooks(.false.)
   sc(1) = fig_push_font(FONTS//'LICENSE-Lucide.txt', len(FONTS//'LICENSE-Lucide.txt', c_int), 0.0_c_double)
   mc = figure_last_error()
   call hooks(.true.)
   sf(1) = font_push(FONTS//'LICENSE-Lucide.txt', 0.0_c_double)
   mf = figure_last_error()
   call compare_status(flag, 'push a file not a font', sc(1), sf(1), mc, mf)
   s = loop_end_frame()
   ! outside a frame
   call hooks(.false.)
   sc(1) = fig_push_font('plex-mono', 9_c_int, 0.0_c_double)
   mc = figure_last_error()
   call hooks(.true.)
   sf(1) = font_push('plex-mono', 0.0_c_double)
   mf = figure_last_error()
   call compare_status(flag, 'push outside a frame', sc(1), sf(1), mc, mf)
   call hooks(.false.)
   sc(1) = fig_pop_font()
   mc = figure_last_error()
   call hooks(.true.)
   sf(1) = font_pop()
   mf = figure_last_error()
   call compare_status(flag, 'pop outside a frame', sc(1), sf(1), mc, mf)
   endsubroutine check_push_pop

   subroutine check_glyphs(flag)
   !< (d) fig_test_glyph over a sample in each font.
   logical, intent(inout) :: flag !< Outcome.
   character(len=64), parameter :: GFONTS(6) = [character(len=64) :: 'plex-sans', 'plex-mono', 'proggy', &
                                                FONTS//'IBMPlexSans-Bold.ttf', LONG, FONTS//'IBMPlexSans-Italic.ttf']
   integer(int32), parameter :: CODES(23) = [int(z'41', int32), int(z'67', int32), int(z'7E', int32),             &
                                             int(z'20', int32), int(z'E9', int32), int(z'DF', int32),             &
                                             int(z'3B1', int32), int(z'3A9', int32), int(z'2026', int32),         &
                                             int(z'E000', int32), int(z'E0B6', int32), int(z'E1F4', int32),       &
                                             int(z'E35F', int32), int(z'2211', int32), int(z'222B', int32),       &
                                             int(z'2200', int32), int(z'2208', int32),                             &
                                             int(z'27E8', int32), int(z'2500', int32), int(z'2588', int32),       &
                                             int(z'25CF', int32), int(z'4E00', int32), int(z'FFFD', int32)] !< Glyphs.
   character(len=4)     :: u      !< A glyph in UTF-8.
   integer(int32)       :: nu     !< Its bytes.
   character(len=256)   :: src(2) !< Sources.
   integer(c_int)       :: ns(2)  !< Their lengths.
   integer(c_long_long) :: px(2)  !< Pixels.
   real(c_double)       :: w(2)   !< Advances.
   real(c_double)       :: h(2)   !< Heights.
   integer(c_long_long) :: cs(2)  !< Checksums.
   integer(c_int)       :: st(2)  !< Statuses.
   integer(c_int)       :: running !< Frame.
   integer(c_int)       :: s       !< Status.
   integer(int32)       :: i, j, r !< Counters.

   s = loop_begin_frame(running)
   do i = 1_int32, size(GFONTS, kind=int32)
      do j = 1_int32, size(CODES, kind=int32)
         call utf8(CODES(j), u, nu)
         do r = 1_int32, 2_int32
            call hooks(r == 2_int32)
            src(r) = ''
            st(r) = fig_test_glyph(u, int(nu, c_int), trim(GFONTS(i)), len_trim(GFONTS(i), c_int), src(r), &
                                   len(src(r), c_int), ns(r), px(r), w(r), h(r), cs(r))
         enddo
         cases = cases + 1_int64
         if (st(1) /= st(2) .or. ns(1) /= ns(2) .or. src(1) /= src(2) .or. px(1) /= px(2) .or. cs(1) /= cs(2) .or. &
             transfer(w(1), 0_int64) /= transfer(w(2), 0_int64) .or. transfer(h(1), 0_int64) /= transfer(h(2), 0_int64)) &
            call mismatch(flag, 'test_glyph U+'//hex(CODES(j))//' in '//trim(GFONTS(i))//': C++ '// &
                          src(1)(1:max(0, min(int(ns(1)), len(src(1)))))//' '//itoa(int(px(1)))//' '//ftoa(w(1))// &
                          ', F '//src(2)(1:max(0, min(int(ns(2)), len(src(2)))))//' '//itoa(int(px(2)))//' '//ftoa(w(2)))
      enddo
   enddo
   s = loop_end_frame()
   endsubroutine check_glyphs

   subroutine check_theme_font(flag)
   !< (e) fig_style_font's ops by both registries; the hub's entries reaching the Fortran registry when hooked.
   logical, intent(inout) :: flag !< Outcome.
   character(len=4096) :: bc, bf  !< Texts.
   integer(c_int)      :: nc, nf  !< Their lengths.
   integer(c_int)      :: sc, sf  !< Statuses.
   type(c_ptr)         :: fc      !< A font.
   integer(int32)      :: i       !< Counter.
   character(len=64), parameter :: NAMES(5) = [character(len=64) :: 'plex-mono', 'proggy', STEM//'missing.ttf', &
                                               FONTS//'LICENSE-Lucide.txt', 'plex-sans'] !< Fonts.

   do i = 1_int32, size(NAMES, kind=int32)
      call hooks(.false.)
      bc = ''
      sc = fig_style_font(1_c_int, trim(NAMES(i)), len_trim(NAMES(i), c_int), bc, len(bc, c_int), nc)
      fc = core_font_default()
      call hooks(.true.)
      bf = ''
      sf = font_style(1_c_int, trim(NAMES(i)), bf, nf)
      cases = cases + 1_int64
      if (sc /= sf .or. nc /= nf .or. bc /= bf) call mismatch(flag, 'theme font '//trim(NAMES(i))//': '// &
                                                             trim(bc)//' and '//trim(bf))
      if (.not. same(describe(fc), describe(core_font_default()))) call mismatch(flag, 'theme font '// &
                                                                             trim(NAMES(i))//': fonts differ')
      call hooks(.false.)
      bc = ''
      sc = fig_style_font(2_c_int, ' ', 0_c_int, bc, len(bc, c_int), nc)
      call hooks(.true.)
      bf = ''
      sf = font_style(2_c_int, '', bf, nf)
      cases = cases + 1_int64
      if (sc /= sf .or. nc /= nf .or. bc /= bf) call mismatch(flag, 'theme font '//trim(NAMES(i))//': names '// &
                                                             trim(bc)//' and '//trim(bf))
      ! op 0 loads only
      call hooks(.false.)
      bc = ''
      sc = fig_style_font(0_c_int, trim(NAMES(i)), len_trim(NAMES(i), c_int), bc, 7_c_int, nc)
      call hooks(.true.)
      bf = ''
      sf = font_style(0_c_int, trim(NAMES(i)), bf(1:7), nf)
      cases = cases + 1_int64
      if (sc /= sf .or. nc /= nf .or. bc /= bf) call mismatch(flag, 'theme font '//trim(NAMES(i))//', op 0: '// &
                                                             trim(bc)//' and '//trim(bf))
   enddo
   ! hooked, the hub's entries are the Fortran registry's: the same fonts, the same name
   sc = fig_set_font('plex-mono', 9_c_int, 0.0_c_double)
   fc = core_font_default()
   cases = cases + 1_int64
   if (sc /= FIG_OK .or. .not. c_associated(fc, font_of(2, 'plex-mono'))) &
      call mismatch(flag, 'hooked fig_set_font: not the Fortran registry''s font')
   if (.not. same(default_name(), 'plex-mono')) call mismatch(flag, 'hooked fig_set_font: name '//default_name())
   sc = fig_set_font('plex-sans', 9_c_int, 15.0_c_double)
   endsubroutine check_theme_font

   subroutine check_markdown(flag)
   !< (f) Markdown's fonts adopted, in two applications: the C++ registry's, then the Fortran one's.
   logical, intent(inout) :: flag !< Outcome.
   type(c_ptr)                   :: mfonts(5) !< Markdown's fonts.
   character(len=8192)           :: dc(5)     !< The C++'s descriptions.
   character(len=8192)           :: df(5)     !< The Fortran's.
   integer(c_int)                :: sc, sf    !< Statuses.
   integer(int32)                :: r, i      !< Counters.
   character(len=:), allocatable :: mc, mf    !< Messages.

   do r = 1_int32, 2_int32
      if (ref_app_init_headless(640_c_int, 480_c_int) /= FIG_OK) error stop ME//': no init'
      call hooks(r == 2_int32)
      if (r == 1_int32) then
         sc = fig_add_fallback_font(fallback_file(1_int32), len(fallback_file(1_int32), c_int))
      else
         sf = font_add_fallback(fallback_file(1_int32))
      endif
      if (r == 1_int32) then
         sc = fig_markdown_fonts(mfonts)
         mc = figure_last_error()
      else
         sf = fig_markdown_fonts(mfonts)
         mf = figure_last_error()
      endif
      ! a fallback added after: it reaches the adopted fonts too
      if (r == 1_int32) then
         if (sc == FIG_OK) sc = fig_add_fallback_font(fallback_file(2_int32), len(fallback_file(2_int32), c_int))
      else
         if (sf == FIG_OK) sf = font_add_fallback(fallback_file(2_int32))
      endif
      do i = 1_int32, 5_int32
         if (r == 1_int32) then
            dc(i) = describe(mfonts(i))
         else
            df(i) = describe(mfonts(i))
         endif
      enddo
      call hooks(.true.) ! the context's end clears the registry hooked
      call app%destroy()
   enddo
   call compare_status(flag, 'markdown fonts', sc, sf, mc, mf)
   do i = 1_int32, 5_int32
      cases = cases + 1_int64
      if (dc(i) /= df(i)) call mismatch(flag, 'markdown font '//itoa(int(i))//LF//'  C++: '//trim(dc(i))//LF// &
                                        '  F:   '//trim(df(i)))
   enddo
   endsubroutine check_markdown

   ! ---- describing a font ------------------------------------------------------------------------------------------

   function describe(font) result(text)
   !< A font's fields and every source's configuration, as text: floats by their bits, the bundled bytes by their
   !< font, other bytes by their FNV-1a hash.
   type(c_ptr), intent(in)       :: font    !< `ImFont*`.
   character(len=:), allocatable :: text    !< Description.
   type(dear_font), pointer      :: f       !< Font.
   type(dear_config), pointer    :: cfg     !< Source.
   type(c_ptr), pointer          :: list(:) !< Sources.
   integer(int32)                :: k       !< Counter.
   real(c_float)                 :: sp      !< Size (core_font_source).
   type(c_ptr)                   :: dp      !< Bytes (core_font_source).
   integer(c_int)                :: dn      !< Their number.

   if (.not. c_associated(font)) then
      text = 'null'
      return
   endif
   call c_f_pointer(font, f)
   text = 'flags '//itoa(int(f%flags))//' legacy '//hex(bits(f%legacy_size))//' sources '//itoa(int(f%sources%size))// &
          ' ellipsis '//itoa(int(f%ellipsis_char))//' fallback '//itoa(int(f%fallback_char))
   if (f%sources%size <= 0) return
   call c_f_pointer(f%sources%data, list, [f%sources%size])
   do k = 1_int32, int(f%sources%size, int32)
      call c_f_pointer(list(k), cfg)
      text = text//LF//'    ['//itoa(int(k))//'] "'//cname(cfg%name)//'" '//bytes_id(cfg%font_data, cfg%font_data_size)// &
             ' owned '//lstr(logical(cfg%owned))//' merge '//lstr(logical(cfg%merge_mode))//' snap '// &
             lstr(logical(cfg%pixel_snap_h))//' over '//itoa(int(cfg%oversample_h))//','//itoa(int(cfg%oversample_v))// &
             ' ellipsis '//itoa(int(cfg%ellipsis_char))//' size '//hex(bits(cfg%size_pixels))//' ranges '// &
             lstr(c_associated(cfg%glyph_ranges))//lstr(c_associated(cfg%exclude_ranges))//' offset '// &
             hex(bits(cfg%glyph_offset(1)))//','//hex(bits(cfg%glyph_offset(2)))//' advance '//hex(bits(cfg%min_adv))// &
             ','//hex(bits(cfg%max_adv))//','//hex(bits(cfg%extra_adv))//' no '//itoa(int(cfg%font_no))//' loader '// &
             itoa(int(cfg%loader_flags))//' raster '//hex(bits(cfg%multiply))//','//hex(bits(cfg%density))//','// &
             hex(bits(cfg%extra_scale))//' flags '//itoa(int(cfg%flags))//' dst '//merge('self ', 'other', &
             c_associated(cfg%dst_font, font))
      ! the core's reading of the source agrees
      call core_font_source(font, k, sp, dp, dn)
      if (bits(sp) /= bits(cfg%size_pixels) .or. .not. c_associated(dp, cfg%font_data) .or. dn /= cfg%font_data_size) &
         text = text//' (core_font_source disagrees)'
   enddo
   if (core_font_sources(font) /= int(f%sources%size, int32)) text = text//' (core_font_sources disagrees)'
   endfunction describe

   function bytes_id(data, n) result(id)
   !< A source's bytes: the bundled font they are, or their size and hash.
   type(c_ptr),    intent(in)    :: data     !< Bytes.
   integer(c_int), intent(in)    :: n        !< Their number.
   character(len=:), allocatable :: id       !< Identity.
   integer(c_int8_t), pointer    :: b(:)     !< Bytes.
   integer(int64)                :: h        !< FNV-1a.
   integer(int32)                :: k        !< Counter.

   do k = 1_int32, FONT_COUNT
      b => font_bytes(k)
      if (c_associated(data, c_loc_first(b))) then
         id = 'bundled '//trim(FONT_KEYS(k))//' '//itoa(int(n))
         return
      endif
   enddo
   if (.not. c_associated(data) .or. n <= 0_c_int) then
      id = 'no bytes'
      return
   endif
   call c_f_pointer(data, b, [n])
   h = 1469598103934665603_int64
   do k = 1_int32, int(n, int32)
      h = ieor(h, int(b(k), int64) + merge(256_int64, 0_int64, b(k) < 0_c_int8_t))
      h = h * 1099511628211_int64
   enddo
   id = 'bytes '//itoa(int(n))//' '//hex64(h)
   endfunction bytes_id

   function c_loc_first(b) result(p)
   !< The address of an array's first byte.
   integer(c_int8_t), pointer, intent(in) :: b(:) !< Bytes.
   type(c_ptr)                            :: p    !< Address.

   p = c_null_ptr
   if (associated(b)) p = c_loc_of(b(1))
   endfunction c_loc_first

   function c_loc_of(x) result(p)
   !< `c_loc` of a byte.
   use, intrinsic :: iso_c_binding, only : c_loc
   integer(c_int8_t), target, intent(in) :: x !< Byte.
   type(c_ptr)                           :: p !< Address.

   p = c_loc(x)
   endfunction c_loc_of

   function cname(name) result(s)
   !< A C name of 40 bytes, to its NUL.
   character(kind=c_char), intent(in) :: name(40) !< Name.
   character(len=:), allocatable      :: s        !< Text.
   integer(int32)                     :: i        !< Counter.
   integer(int32)                     :: n        !< Length.

   n = 40_int32
   do i = 1_int32, 40_int32
      if (ichar(name(i)) == 0) then
         n = i - 1_int32
         exit
      endif
   enddo
   allocate(character(len=n) :: s)
   do i = 1_int32, n
      s(i:i) = name(i)
   enddo
   endfunction cname

   ! ---- files ------------------------------------------------------------------------------------------------------

   function fallback_file(i) result(path)
   !< The i-th fallback file written here.
   integer(int32), intent(in)    :: i    !< Number.
   character(len=:), allocatable :: path !< Path.

   path = STEM//'fallback_'//itoa(int(i))//'.ttf'
   endfunction fallback_file

   subroutine write_files()
   !< Fonts written here: the fallbacks (copies of Plex Mono, of Plex Sans Bold Italic), a long-named Plex Sans
   !< Italic, a file stb_truetype does not read.
   integer(c_int8_t), pointer :: b(:) !< Bytes.
   integer(int32)             :: i    !< Counter.

   do i = 1_int32, NFB
      if (mod(i, 2_int32) == 1_int32) then
         call copy_file(FONTS//'IBMPlexMono-Regular.ttf', fallback_file(i))
      else
         call copy_file(FONTS//'IBMPlexSans-BoldItalic.ttf', fallback_file(i))
      endif
   enddo
   call copy_file(FONTS//'IBMPlexSans-Italic.ttf', LONG)
   allocate(b(64))
   b = 7_c_int8_t
   b(1:4) = [116_c_int8_t, 114_c_int8_t, 117_c_int8_t, 101_c_int8_t] ! "true"
   call write_bytes(JUNK, b)
   deallocate(b)
   allocate(b(200))
   b = 7_c_int8_t
   b(1:4) = [116_c_int8_t, 114_c_int8_t, 117_c_int8_t, 101_c_int8_t] ! "true", then 0x0707 tables
   call write_bytes(JUNK_LONG, b)
   deallocate(b)
   endsubroutine write_files

   subroutine delete_files()
   !< The files written here removed.
   integer(int32) :: i !< Counter.

   do i = 1_int32, NFB
      call delete(fallback_file(i))
   enddo
   call delete(LONG)
   call delete(JUNK)
   call delete(JUNK_LONG)
   endsubroutine delete_files

   subroutine copy_file(from, to)
   !< A file copied.
   character(len=*), intent(in)   :: from     !< Source.
   character(len=*), intent(in)   :: to       !< Destination.
   integer(c_int8_t), allocatable :: b(:)     !< Bytes.
   integer                        :: u, n, ios !< Unit, size, status.

   open(newunit=u, file=from, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0) error stop ME//': cannot read '//from
   inquire(unit=u, size=n)
   allocate(b(n))
   read(u) b
   close(u)
   call write_bytes(to, b)
   endsubroutine copy_file

   subroutine write_bytes(path, b)
   !< Bytes written to a file.
   character(len=*),  intent(in) :: path !< File.
   integer(c_int8_t), intent(in) :: b(:) !< Bytes.
   integer                       :: u    !< Unit.

   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write')
   write(u) b
   close(u)
   endsubroutine write_bytes

   subroutine delete(path)
   !< A file removed (if there).
   character(len=*), intent(in) :: path !< File.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine delete

   ! ---- helpers ----------------------------------------------------------------------------------------------------

   subroutine mismatch(flag, what)
   !< A difference: the flag cleared, the first ones printed.
   logical,          intent(inout) :: flag !< Outcome.
   character(len=*), intent(in)    :: what !< What differs.

   flag = .false.
   reported = reported + 1
   if (reported <= 40) write(output_unit, '(A)') ME//': '//what
   endsubroutine mismatch

   pure function same(a, b) result(yes)
   !< Two texts equal in bytes and length.
   character(len=*), intent(in) :: a, b !< Texts.
   logical                      :: yes  !< Equal.

   yes = len(a) == len(b)
   if (yes) yes = a == b
   endfunction same

   elemental function bits(x) result(i)
   !< A float's bits.
   real(c_float), intent(in) :: x !< Float.
   integer(int32)            :: i !< Bits.

   i = transfer(x, 0_int32)
   endfunction bits

   subroutine utf8(code, u, n)
   !< A code point in UTF-8.
   integer(int32),   intent(in)  :: code !< Code point.
   character(len=4), intent(out) :: u    !< Bytes.
   integer(int32),   intent(out) :: n    !< Their number.
   character(len=1)              :: c(4) !< Bytes one by one.

   if (code < 128_int32) then
      n = 1_int32
      c(1) = achar(code)
   elseif (code < 2048_int32) then
      n = 2_int32
      c(1) = achar(192_int32 + ishft(code, -6))
      c(2) = achar(128_int32 + iand(code, 63_int32))
   elseif (code < 65536_int32) then
      n = 3_int32
      c(1) = achar(224_int32 + ishft(code, -12))
      c(2) = achar(128_int32 + iand(ishft(code, -6), 63_int32))
      c(3) = achar(128_int32 + iand(code, 63_int32))
   else
      n = 4_int32
      c(1) = achar(240_int32 + ishft(code, -18))
      c(2) = achar(128_int32 + iand(ishft(code, -12), 63_int32))
      c(3) = achar(128_int32 + iand(ishft(code, -6), 63_int32))
      c(4) = achar(128_int32 + iand(code, 63_int32))
   endif
   u = c(1)//c(2)//c(3)//c(4)
   endsubroutine utf8

   pure function lstr(l) result(s)
   !< A logical as T or F.
   logical, intent(in) :: l !< Logical.
   character(len=1)    :: s !< Text.

   s = merge('T', 'F', l)
   endfunction lstr

   pure function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i   !< Integer.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   pure function hex(i) result(s)
   !< 32 bits as hexadecimal.
   integer(int32), intent(in) :: i   !< Bits.
   character(len=8)           :: s   !< Text.

   write(s, '(Z8.8)') i
   endfunction hex

   pure function hex64(i) result(s)
   !< 64 bits as hexadecimal.
   integer(int64), intent(in) :: i !< Bits.
   character(len=16)          :: s !< Text.

   write(s, '(Z16.16)') i
   endfunction hex64

   pure function ftoa(x) result(s)
   !< A double as text.
   real(c_double), intent(in)    :: x   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=32)             :: buf !< Buffer.

   write(buf, '(G0)') x
   s = trim(adjustl(buf))
   endfunction ftoa
endprogram figure_test_font_registry_paths
