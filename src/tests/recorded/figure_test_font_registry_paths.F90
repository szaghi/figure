!< figure_test_font_registry_paths, the Fortran path's font registry (figure_font_registry), recorded where it equalled
!< native/figure_native.cpp's.
program figure_test_font_registry_paths
!< figure_test_font_registry_paths, the Fortran path's font registry (figure_font_registry), recorded where it equalled
!< native/figure_native.cpp's.
!<
!< szaghi/figure#15 G3, the hub map's H3 (src/paths/fortran/hub/figure_font_registry.F90), P27 (K12). Each operation
!< runs through the Fortran registry (its procedures) on B's core, checked against the values recorded from B where the
!< registry equalled the hub's C++ one (`fig_set_font`, `fig_add_fallback_font`, `fig_push_font`, `fig_pop_font`,
!< `fig_style_font`, `fig_test_glyph`, `fig_markdown_fonts` with the registry hooks NULL, run side by side on one Dear
!< ImGui atlas; figure_test_expect). Recorded per operation: the status, the message, the default font and its name, the
!< style's base sizes (each float by its bits), and the fonts the registry makes as the core's seam shows them
!< (figure_core_fonts: every source's reference size and bytes, the bundled ones by their font, a file's by its hash;
!< the side-by-side test also compared Dear ImGui's `ImFont` and `ImFontConfig` fields, which B's fonts, handles of its
!< own atlas, do not have). The operations:
!<
!< - (a) set_font before init*, then by name: the bundled names, 'proggy', every key of figure_font_bytes (the others
!<   are paths to the hub), font files (a long name cut at 39 bytes), a missing file, an empty name, a file that is not
!<   a font; each with the sizes 0 (keep), 15, 17.5, 200 and the refused -1 and 200.5;
!< - (b) the program's fallbacks: before init*, then 1 to 13 between frames (each merged into every font loaded, the
!<   16 sources of a font reached), a font loaded after them, one added twice, a missing file, a file not a font, a
!<   file stb_truetype does not read, the 14th refused; two added inside a frame, merged at the next frame's start;
!< - (c) push and pop sequences in a frame (a font, a size, both, the current one: the current size and a sample's
!<   width), the refusals outside a frame and of a size or a font;
!< - (d) the glyph test (figure_core_query's `core_test_glyph`) over a glyph sample (ASCII, Latin-1, Greek, Lucide
!<   icons, Noto Sans Math's symbols, a glyph of a program's fallback, a glyph no source has) in each font: the source,
!<   the pixels, the advance, the height, the bitmap's hash;
!< - (e) a theme's font (`font_style`'s ops), and set_font making the registry's font the default;
!< - (f) Markdown's five fonts (`font_markdown`: icons, fallbacks, labels), in an application of their own, with
!<   fallbacks added before and after.
use, intrinsic :: iso_c_binding, only : c_associated, c_double, c_f_pointer, c_float, c_int, c_int8_t, c_null_ptr, &
                                        c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, output_unit
use figure, only : app_object, FIG_OK
use figure_base, only : figure_last_error
use figure_core_fonts, only : core_font_default, core_font_set_default, core_font_source, core_font_sources
use figure_core_query, only : core_test_glyph
use figure_core_style, only : core_style_get, core_style_put
use figure_core_text, only : ct_font_size, ct_text_width
use figure_font_bytes, only : FONT_COUNT, FONT_KEYS, font_bytes
use figure_font_registry, only : font_add_fallback, font_markdown, font_pop, font_push, font_set, font_style
use figure_hub_leaves, only : hub_error_set
use figure_hub_loop, only : loop_begin_frame, loop_end_frame
use figure_test_expect, only : expect, expect_done
use figure_ui_style, only : ui_style

implicit none

type :: snapshot
   !< What the registry shows after an operation.
   integer(c_int)                :: status = 0_c_int !< Status.
   character(len=:), allocatable :: message          !< The last error.
   character(len=:), allocatable :: font             !< A font's description.
   character(len=:), allocatable :: name             !< The default font's name.
   real(c_float)                 :: base = 0.0_c_float !< The style's FontSizeBase.
   real(c_float)                 :: next = 0.0_c_float !< ... _NextFrameFontSizeBase.
endtype snapshot

character(len=*), parameter :: ME = 'figure_test_font_registry_paths' !< This test.
character(len=*), parameter :: FONTS = 'third_party/fonts/'           !< The bundled fonts' files.
character(len=*), parameter :: STEM = 'figure_test_font_registry_paths_' !< Files written here.
character(len=*), parameter :: LONG = STEM//'a_font_file_named_well_past_thirty_nine_bytes.ttf' !< A long name.
character(len=*), parameter :: JUNK = STEM//'junk.ttf'                !< "true" and junk: not a font stb reads.
character(len=*), parameter :: JUNK_LONG = STEM//'junk_long.ttf'      !< The same over 100 bytes: 1799 tables declared.
character(len=*), parameter :: SAMPLE = 'Wg0~ Ag'                     !< A text measured in the current font.
integer(int32),   parameter :: NFB = 16_int32                         !< Fallback files written.
integer(int32),   parameter :: SECTIONS = 6_int32                     !< Sections.
character(len=*), parameter :: SECTION_NAMES(SECTIONS) = [character(len=20) :: 'set_font', 'fallbacks', &
                                                          'push and pop', 'test_glyph', 'theme font', 'markdown']

type(app_object) :: app                         !< Application.
logical          :: ok(SECTIONS)                !< Outcome of each section (the checks not against the recording).
logical          :: recorded_ok                 !< The recorded checks passed.
integer(int32)   :: reported = 0                !< Failures printed.
integer(int64)   :: cases = 0_int64             !< Operations checked.
logical          :: hashed = .false.            !< The bundled fonts' hashes computed.
integer(int64)   :: bundled_hash(FONT_COUNT)    !< ... their FNV-1a.
integer(int32)   :: k                           !< Counter.

ok = .true.
call write_files()
call check_before_init()
call app%init_headless(640_int32, 480_int32)
call check_set_font(ok(1))
call check_fallbacks(ok(2))
call check_push_pop()
call check_glyphs()
call check_theme_font(ok(5))
call app%destroy()
call check_markdown()
call delete_files()
call expect_done(recorded_ok)
do k = 1, SECTIONS
   write(output_unit, '(A,A,L2)') ME//': ', SECTION_NAMES(k), ok(k)
enddo
write(output_unit, '(A,I0,A)') ME//': ', cases, ' operations checked'
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok) .and. recorded_ok
if (.not. (all(ok) .and. recorded_ok)) error stop 1

contains
   ! ---- the registry -------------------------------------------------------------------------------------------------

   function default_name() result(name)
   !< The default font's name, as the registry gives it.
   character(len=:), allocatable :: name !< Name.
   character(len=4096)           :: buf  !< Text.
   integer(c_int)                :: n    !< Its length.
   integer(c_int)                :: st   !< Status.

   buf = ''
   st = font_style(2_c_int, '', buf, n)
   name = buf(1:min(int(n), len(buf)))
   endfunction default_name

   subroutine take(s, status, font)
   !< The registry's state after an operation.
   type(snapshot), intent(out) :: s      !< Snapshot.
   integer(c_int), intent(in)  :: status !< The operation's status.
   type(c_ptr),    intent(in)  :: font   !< The font to describe.
   type(ui_style)              :: st     !< The style.

   s%status = status
   s%message = figure_last_error()
   s%font = describe_seam(font)
   s%name = default_name()
   call core_style_get(st)
   s%base = st%font_size_base
   s%next = st%next_frame_font_size_base
   endsubroutine take

   subroutine expect_snap(what, s, font)
   !< A snapshot's checks.
   character(len=*), intent(in) :: what !< Operation.
   type(snapshot),   intent(in) :: s    !< Snapshot.
   character(len=*), intent(in) :: font !< Its font's description (figure_core_fonts).

   cases = cases + 1_int64
   call expect(what//': status', int(s%status, int32))
   call expect(what//': message', s%message)
   call expect(what//': font', font)
   call expect(what//': default font', s%name)
   call expect(what//': base sizes', [real(s%base, real32), real(s%next, real32)])
   endsubroutine expect_snap

   subroutine expect_status(what, status, message)
   !< A status and a message checked.
   character(len=*), intent(in) :: what    !< Operation.
   integer(c_int),   intent(in) :: status  !< Status.
   character(len=*), intent(in) :: message !< Message.

   cases = cases + 1_int64
   call expect(what//': status', int(status, int32))
   call expect(what//': message', message)
   endsubroutine expect_status

   subroutine reset_state(font, base, next)
   !< The default font and the base sizes put back (before an operation).
   type(c_ptr),   intent(in) :: font !< Default font.
   real(c_float), intent(in) :: base !< FontSizeBase.
   real(c_float), intent(in) :: next !< _NextFrameFontSizeBase.
   type(ui_style)            :: st   !< The style.

   call core_font_set_default(font)
   call core_style_get(st)
   st%font_size_base = base
   st%next_frame_font_size_base = next
   call core_style_put(st)
   call hub_error_set('')
   endsubroutine reset_state

   subroutine run_set(name, size)
   !< set_font from the state before.
   character(len=*), intent(in)    :: name !< Font.
   real(c_double),   intent(in)    :: size !< Size.
   type(snapshot)                  :: f    !< Snapshot.
   type(c_ptr)                     :: font0 !< The default font before.
   type(ui_style)                  :: st   !< The style before.
   integer(c_int)                  :: s    !< Status.

   font0 = core_font_default()
   call core_style_get(st)
   call reset_state(font0, st%font_size_base, st%next_frame_font_size_base)
   s = font_set(name, size)
   call take(f, s, core_font_default())
   call expect_snap('set_font '''//name//''' '//ftoa(size), f, f%font)
   endsubroutine run_set

   function font_of(name) result(font)
   !< The registry's font by name (loaded if needed), the default font left as it was; null if it cannot be loaded.
   character(len=*), intent(in) :: name     !< Name.
   type(c_ptr)                  :: font     !< The font.
   type(c_ptr)                  :: font0    !< The default font.
   character(len=4096)          :: buf      !< Text.
   integer(c_int)               :: n        !< Its length.
   integer(c_int)               :: s        !< Status.

   font0 = core_font_default()
   s = font_style(1_c_int, name, buf, n)
   font = c_null_ptr
   if (s == FIG_OK) font = core_font_default()
   call core_font_set_default(font0)
   endfunction font_of

   subroutine compare_fonts(what, names)
   !< Every font of a list.
   character(len=*), intent(in)    :: what     !< Operation.
   character(len=*), intent(in)    :: names(:) !< Fonts.
   type(c_ptr)                     :: pf       !< A font.
   integer(int32)                  :: i        !< Counter.

   do i = 1_int32, size(names, kind=int32)
      cases = cases + 1_int64
      pf = font_of(trim(names(i)))
      call expect(what//', font '//trim(names(i)), describe_seam(pf))
   enddo
   endsubroutine compare_fonts

   ! ---- the sections -----------------------------------------------------------------------------------------------

   subroutine check_before_init()
   !< set_font and add_fallback_font before init*.
   integer(c_int)                :: sf !< Status.
   character(len=:), allocatable :: mf !< Message.

   sf = font_set('plex-mono', 0.0_c_double)
   mf = figure_last_error()
   call expect_status('set_font before init', sf, mf)
   sf = font_add_fallback(FONTS//'IBMPlexMono-Regular.ttf')
   mf = figure_last_error()
   call expect_status('add_fallback_font before init', sf, mf)
   endsubroutine check_before_init

   subroutine check_set_font(flag)
   !< (a) set_font by name and size.
   logical, intent(inout) :: flag !< Outcome.
   real(c_double), parameter :: SIZES(6) = [0.0_c_double, 15.0_c_double, 17.5_c_double, 200.0_c_double, &
                                            -1.0_c_double, 200.5_c_double] !< Sizes.
   integer(int32) :: i !< Counter.
   integer(int32) :: j !< Counter.

   ! the context's first font, made at init: the registry's, under its name
   cases = cases + 1_int64
   if (.not. same(default_name(), 'plex-sans')) call mismatch(flag, 'init: default font '//default_name())
   if (.not. c_associated(core_font_default(), font_of('plex-sans'))) &
      call mismatch(flag, 'init: the default font is not the registry''s plex-sans')
   do i = 1_int32, size(SIZES, kind=int32)
      call run_set('plex-mono', SIZES(i))
      call run_set('plex-sans', SIZES(i))
      call run_set('proggy', SIZES(i))
      call run_set(FONTS//'IBMPlexSans-Bold.ttf', SIZES(i))
   enddo
   do j = 1_int32, FONT_COUNT
      call run_set(trim(FONT_KEYS(j)), 0.0_c_double)
   enddo
   call run_set(LONG, 16.0_c_double)
   call run_set(FONTS//'IBMPlexSans-Italic.ttf', 0.0_c_double)
   call run_set(STEM//'missing.ttf', 0.0_c_double)
   call run_set('', 0.0_c_double)
   call run_set(FONTS//'LICENSE-Lucide.txt', 0.0_c_double)
   call run_set('plex-sans', 15.0_c_double)
   endsubroutine check_set_font

   subroutine run_fallback(path)
   !< add_fallback_font.
   character(len=*), intent(in)    :: path !< File.
   integer(c_int)                  :: sf   !< Status.
   character(len=:), allocatable   :: mf   !< Message.

   call hub_error_set('')
   sf = font_add_fallback(path)
   mf = figure_last_error()
   call expect_status('add_fallback_font '//path, sf, mf)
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
   call compare_fonts('no fallback', LOADED)
   call run_fallback(STEM//'missing.ttf')
   call run_fallback(FONTS//'LICENSE-Lucide.txt')
   call run_fallback(JUNK)
   call run_fallback(JUNK_LONG)
   call run_fallback('')
   do i = 1_int32, 5_int32
      call run_fallback(fallback_file(i))
      call compare_fonts('fallback '//itoa(int(i)), LOADED)
   enddo
   call run_fallback(fallback_file(3_int32)) ! added already
   call compare_fonts('a font loaded after 5 fallbacks', all_fonts(7:7))
   do i = 6_int32, 11_int32
      call run_fallback(fallback_file(i))
      call compare_fonts('fallback '//itoa(int(i)), all_fonts(1:7))
   enddo
   ! two inside a frame: merged at the next frame's start
   s = loop_begin_frame(running)
   call run_fallback(fallback_file(12_int32))
   call run_fallback(fallback_file(13_int32))
   call compare_fonts('fallbacks 12, 13 inside a frame', all_fonts(1:7))
   s = loop_end_frame()
   s = loop_begin_frame(running)
   call compare_fonts('fallbacks 12, 13 at the next frame', all_fonts(1:7))
   s = loop_end_frame()
   call run_fallback(fallback_file(14_int32)) ! the 14th
   call run_fallback(fallback_file(13_int32)) ! added already, at the limit
   call compare_fonts('a font loaded after 13 fallbacks', all_fonts(8:8))
   call compare_fonts('13 fallbacks', all_fonts)
   cases = cases + 1_int64
   if (core_font_sources(font_of('plex-sans')) /= 16_int32) call mismatch(flag, 'plex-sans: not 16 sources')
   endsubroutine check_fallbacks

   subroutine check_push_pop()
   !< (c) push and pop sequences, in a frame and outside.
   character(len=64), parameter :: NAMES(8) = [character(len=64) :: 'plex-mono', '', 'proggy', 'plex-sans', '', &
                                               FONTS//'IBMPlexSans-Bold.ttf', 'plex-mono', ''] !< Pushed fonts.
   real(c_double), parameter :: PSIZES(8) = [0.0_c_double, 20.0_c_double, 13.5_c_double, 0.0_c_double, &
                                             0.0_c_double, 31.0_c_double, 200.0_c_double, 7.25_c_double] !< Sizes.
   real(c_float)  :: zf(2 * size(NAMES)), wf(2 * size(NAMES)) !< Font size and the sample's width after each step.
   integer(c_int) :: sf(2 * size(NAMES)) !< Statuses.
   integer(c_int) :: running !< Frame.
   integer(c_int) :: s       !< Status.
   integer(int32) :: i       !< Counter.
   integer(int32) :: n       !< Steps.
   character(len=:), allocatable :: mf !< Message.

   n = 2_int32 * size(NAMES, kind=int32)
   s = loop_begin_frame(running)
   do i = 1_int32, size(NAMES, kind=int32)
      sf(i) = font_push(trim(NAMES(i)), PSIZES(i))
      zf(i) = ct_font_size()
      wf(i) = ct_text_width(SAMPLE)
   enddo
   do i = size(NAMES, kind=int32) + 1_int32, n
      sf(i) = font_pop()
      zf(i) = ct_font_size()
      wf(i) = ct_text_width(SAMPLE)
   enddo
   do i = 1_int32, n
      cases = cases + 1_int64
      call expect('push/pop step '//itoa(int(i))//': status', int(sf(i), int32))
      call expect('push/pop step '//itoa(int(i))//': size, width', [real(zf(i), real32), real(wf(i), real32)])
   enddo
   ! refusals in a frame
   sf(1) = font_push('plex-mono', 200.5_c_double)
   mf = figure_last_error()
   call expect_status('push a size 200.5', sf(1), mf)
   sf(1) = font_push(STEM//'missing.ttf', 0.0_c_double)
   mf = figure_last_error()
   call expect_status('push a missing file', sf(1), mf)
   sf(1) = font_push(FONTS//'LICENSE-Lucide.txt', 0.0_c_double)
   mf = figure_last_error()
   call expect_status('push a file not a font', sf(1), mf)
   s = loop_end_frame()
   ! outside a frame
   sf(1) = font_push('plex-mono', 0.0_c_double)
   mf = figure_last_error()
   call expect_status('push outside a frame', sf(1), mf)
   sf(1) = font_pop()
   mf = figure_last_error()
   call expect_status('pop outside a frame', sf(1), mf)
   endsubroutine check_push_pop

   subroutine check_glyphs()
   !< (d) the glyph test over a sample in each font.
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
   character(len=256)   :: src    !< Source.
   integer(c_int)       :: ns     !< Its length.
   integer(int64)       :: px     !< Pixels.
   real(c_double)       :: w      !< Advance.
   real(c_double)       :: h      !< Height.
   integer(int64)       :: cs     !< Checksum.
   integer(c_int)       :: st     !< Status.
   integer(c_int)       :: running !< Frame.
   integer(c_int)       :: s       !< Status.
   integer(int32)       :: i, j    !< Counters.

   s = loop_begin_frame(running)
   do i = 1_int32, size(GFONTS, kind=int32)
      do j = 1_int32, size(CODES, kind=int32)
         call utf8(CODES(j), u, nu)
         src = ''
         st = core_test_glyph(u(1:nu), trim(GFONTS(i)), src, ns, px, w, h, cs)
         cases = cases + 1_int64
         call expect('test_glyph U+'//hex(CODES(j))//' in '//trim(GFONTS(i)), glyph_text(st, ns, src, px, w, h, cs))
      enddo
   enddo
   s = loop_end_frame()
   endsubroutine check_glyphs

   subroutine check_theme_font(flag)
   !< (e) font_style's ops; set_font making the registry's font the default.
   logical, intent(inout) :: flag !< Outcome.
   character(len=4096) :: bf      !< Text.
   integer(c_int)      :: nf      !< Its length.
   integer(c_int)      :: sf, sc  !< Statuses.
   type(c_ptr)         :: fc      !< A font.
   integer(int32)      :: i       !< Counter.
   character(len=64), parameter :: NAMES(5) = [character(len=64) :: 'plex-mono', 'proggy', STEM//'missing.ttf', &
                                               FONTS//'LICENSE-Lucide.txt', 'plex-sans'] !< Fonts.

   do i = 1_int32, size(NAMES, kind=int32)
      bf = ''
      sf = font_style(1_c_int, trim(NAMES(i)), bf, nf)
      cases = cases + 1_int64
      call expect('theme font '//trim(NAMES(i))//', op 1', itoa(int(sf))//' '//itoa(int(nf))//' '//trim(bf))
      call expect('theme font '//trim(NAMES(i))//', op 1: font', describe_seam(core_font_default()))
      bf = ''
      sf = font_style(2_c_int, '', bf, nf)
      cases = cases + 1_int64
      call expect('theme font '//trim(NAMES(i))//', op 2', itoa(int(sf))//' '//itoa(int(nf))//' '//trim(bf))
      ! op 0 loads only
      bf = ''
      sf = font_style(0_c_int, trim(NAMES(i)), bf(1:7), nf)
      cases = cases + 1_int64
      call expect('theme font '//trim(NAMES(i))//', op 0', itoa(int(sf))//' '//itoa(int(nf))//' '//trim(bf))
   enddo
   ! set_font: the registry's font made the default, under its name
   sc = font_set('plex-mono', 0.0_c_double)
   fc = core_font_default()
   cases = cases + 1_int64
   if (sc /= FIG_OK .or. .not. c_associated(fc, font_of('plex-mono'))) &
      call mismatch(flag, 'set_font: not the registry''s font')
   if (.not. same(default_name(), 'plex-mono')) call mismatch(flag, 'set_font: name '//default_name())
   sc = font_set('plex-sans', 15.0_c_double)
   endsubroutine check_theme_font

   subroutine check_markdown()
   !< (f) Markdown's fonts made and adopted, in an application of their own.
   type(c_ptr)                   :: mfonts(5) !< Markdown's fonts.
   character(len=8192)           :: df(5)     !< Their descriptions.
   integer(c_int)                :: sf        !< Status.
   integer(int32)                :: i         !< Counter.
   character(len=:), allocatable :: mf        !< Message.

   call app%init_headless(640_int32, 480_int32)
   sf = font_add_fallback(fallback_file(1_int32))
   sf = font_markdown(mfonts)
   mf = figure_last_error()
   ! a fallback added after: it reaches the adopted fonts too
   if (sf == FIG_OK) sf = font_add_fallback(fallback_file(2_int32))
   do i = 1_int32, 5_int32
      df(i) = describe_seam(mfonts(i))
   enddo
   call app%destroy()
   call expect_status('markdown fonts', sf, mf)
   do i = 1_int32, 5_int32
      cases = cases + 1_int64
      call expect('markdown font '//itoa(int(i)), trim(df(i)))
   enddo
   endsubroutine check_markdown

   ! ---- describing a font, a glyph ---------------------------------------------------------------------------------

   function describe_seam(font) result(text)
   !< A font as the core's seam shows it (figure_core_fonts): its sources, each one's reference size by its bits and
   !< its bytes, a bundled font's by its key, others by their size and FNV-1a hash.
   type(c_ptr), intent(in)       :: font !< The font.
   character(len=:), allocatable :: text !< Description.
   integer(int32)                :: j, n !< Source, sources.
   real(c_float)                 :: sp   !< Size.
   type(c_ptr)                   :: dp   !< Bytes.
   integer(c_int)                :: dn   !< Their number.

   if (.not. c_associated(font)) then
      text = 'null'
      return
   endif
   n = core_font_sources(font)
   text = 'sources '//itoa(int(n))
   do j = 1_int32, n
      call core_font_source(font, j, sp, dp, dn)
      text = text//' | ['//itoa(int(j))//'] size '//hex(bits(sp))//' '//bytes_id(dp, dn)
   enddo
   endfunction describe_seam

   function bytes_id(data, n) result(id)
   !< A source's bytes: the bundled font they equal, or their size and hash.
   type(c_ptr),    intent(in)    :: data !< Bytes.
   integer(c_int), intent(in)    :: n    !< Their number.
   character(len=:), allocatable :: id   !< Identity.
   integer(c_int8_t), pointer    :: b(:) !< Bytes.
   integer(int64)                :: h    !< FNV-1a.
   integer(int32)                :: j    !< Counter.

   if (.not. c_associated(data) .or. n <= 0_c_int) then
      id = 'no bytes'
      return
   endif
   if (.not. hashed) then
      do j = 1_int32, FONT_COUNT
         b => font_bytes(j)
         bundled_hash(j) = 0_int64
         if (associated(b)) bundled_hash(j) = fnv(b)
      enddo
      hashed = .true.
   endif
   call c_f_pointer(data, b, [n])
   h = fnv(b)
   do j = 1_int32, FONT_COUNT
      if (h == bundled_hash(j)) then
         id = 'bundled '//trim(FONT_KEYS(j))//' '//itoa(int(n))
         return
      endif
   enddo
   id = 'bytes '//itoa(int(n))//' '//hex64(h)
   endfunction bytes_id

   function fnv(b) result(h)
   !< FNV-1a (64 bits) of bytes.
   integer(c_int8_t), intent(in) :: b(:) !< Bytes.
   integer(int64)                :: h    !< Hash.
   integer(int64)                :: j    !< Counter.

   h = 1469598103934665603_int64
   do j = 1_int64, size(b, kind=int64)
      h = ieor(h, int(b(j), int64) + merge(256_int64, 0_int64, b(j) < 0_c_int8_t))
      h = h * 1099511628211_int64
   enddo
   endfunction fnv

   function glyph_text(st, ns, src, px, w, h, cs) result(t)
   !< A glyph test's answers as text: status, source, pixels, advance and height by their bits, checksum.
   integer(c_int),   intent(in)  :: st     !< Status.
   integer(c_int),   intent(in)  :: ns     !< The source's length.
   character(len=*), intent(in)  :: src    !< Source.
   integer(int64),   intent(in)  :: px     !< Pixels.
   real(c_double),   intent(in)  :: w, h   !< Advance, height.
   integer(int64),   intent(in)  :: cs     !< Checksum.
   character(len=:), allocatable :: t      !< Text.

   t = itoa(int(st))//' "'//src(1:max(0, min(int(ns), len(src))))//'" '//i8toa(px)//' '// &
       hex64(transfer(w, 0_int64))//' '//hex64(transfer(h, 0_int64))//' '//hex64(cs)
   endfunction glyph_text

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
   integer(c_int8_t), allocatable :: b(:) !< Bytes.
   integer(int32)                 :: i    !< Counter.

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
   !< A failure: the flag cleared, the first ones printed.
   logical,          intent(inout) :: flag !< Outcome.
   character(len=*), intent(in)    :: what !< What failed.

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

   c = ' '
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

   pure function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i   !< Integer.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   pure function i8toa(i) result(s)
   !< A 64-bit integer as text.
   integer(int64), intent(in)    :: i   !< Integer.
   character(len=:), allocatable :: s   !< Text.
   character(len=24)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction i8toa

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
   !< A double as text, the same on every compiler (a label: G0 and list-directed output are the processor's).
   real(c_double), intent(in)    :: x   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=32)             :: buf !< Buffer.

   write(buf, '(ES12.5E2)') x
   s = trim(adjustl(buf))
   endfunction ftoa
endprogram figure_test_font_registry_paths
