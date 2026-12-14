!< figure_test_style_editor, FIGURE's style editor on the Fortran path (figure_style_editor), driven by its items.
program figure_test_style_editor
!< figure_test_style_editor, FIGURE's style editor on the Fortran path (figure_style_editor), driven by its items.
!<
!< szaghi/figure#15 G3 H7 (H0 b): `ig_show_style_editor` shows FIGURE's own editor on this path. Headless, by item
!< paths and synthetic input:
!<
!< 1. outside a frame: `FIG_ERR_STATE`, the message naming `ig_show_style_editor`;
!< 2. the editor as first shown, its window over the display, drawn by the CPU renderer, against the committed golden
!<    (src/tests/data/figure_test_style_editor.golden.png, #15 §4's defaults: no pixel over threshold 2): the same
!<    picture on every compiler;
!< 3. the parts chosen in the combos (theme "light", look "fluent", palette "nord", lines "okabe-ito"), each combo
!<    showing its choice afterwards;
!< 4. a size typed into its drag (FrameRounding 7) is the style's;
!< 5. the filter ("button") leaves the colours whose names hold it, and a colour's red typed into its edit (Button,
!<    128) is the style's;
!< 6. "Save" writes the file named in "File";
!< 7. the same changes made through the public API from the same start (`app%set_style` by parts, `ig_set_style_var`,
!<    `ig_set_style_color`) give the same colours and sizes at each step and, saved, the same file to the byte;
!< 8. the plots' editor is under the header "ImPlot";
!< 9. with `open`, the window's close button sets it false, and the window is not drawn afterwards;
!< 10. nothing is allocated per frame (#15 §5): the editor's call in a frame, counted by
!<    figure_test_plot_alloc_counter, allocates nothing, with a filter that leaves a few rows and with one that leaves
!<    many, in each tab.
use, intrinsic :: iso_fortran_env, only : error_unit, int32, int64, output_unit, real64
use figure, only : app_object, figure_last_error, ig_get_style_color, ig_get_style_var, ig_set_next_window, &
                   ig_set_style_color, ig_set_style_var, ig_show_style_editor, FIG_ERR_STATE
use figure_testing, only : test_capture, test_compare_image, test_item_click, test_item_exists, test_item_type_text, &
                           test_item_value, test_run
use figure_test_plot_alloc_counter, only : ALLOC_COUNTED, alloc_arm, alloc_count, alloc_disarm

implicit none
character(len=*), parameter :: GOLDEN = 'src/tests/data/figure_test_style_editor.golden.png' !< The committed reference.
character(len=*), parameter :: SHOT = 'figure_test_style_editor.shot.png.tmp'     !< The editor as first shown.
character(len=*), parameter :: SAVED = 'figure_test_style_editor.saved.toml.tmp'  !< The editor's Save.
character(len=*), parameter :: REPLAY = 'figure_test_style_editor.replay.toml.tmp' !< The API's save_style.
integer(int32),   parameter :: W = 900_int32  !< Display width [pixels].
integer(int32),   parameter :: H = 1200_int32 !< Display height [pixels].
integer(int32),   parameter :: NCHECK = 10_int32 !< Checks.
type(app_object)            :: app                !< Application.
logical                     :: test_passed(NCHECK) !< Per-check outcome.
logical                     :: with_open = .false. !< Pass `open` to the editor.
logical                     :: is_open = .true.    !< ... its value.
logical                     :: counting = .false.  !< Count the editor's allocations in the next frame.
integer(int64)              :: allocs(4)           !< Allocations of a frame: colours few, many; sizes few, many.
real(real64)                :: theme_bg(4)        !< WindowBg after the theme.
real(real64)                :: look_rounding(2)   !< FrameRounding after the look.
real(real64)                :: palette_bg(4)      !< WindowBg after the palette.
real(real64)                :: lines_bg(4)        !< WindowBg after the line palette.
real(real64)                :: button(4)          !< Button after the edit.
real(real64)                :: v(2), c(4)         !< A size, a colour.
integer(int32)              :: n, s               !< Values, status.
integer(int64)              :: failed             !< Pixels over the threshold.

test_passed = .false.
call app%init_headless(W, H)
! 1. outside a frame
call ig_show_style_editor(stat=s)
test_passed(1) = s == FIG_ERR_STATE .and. index(figure_last_error(), 'ig_show_style_editor') > 0
if (.not. test_passed(1)) write(error_unit, '(A,I0,A,A)') 'no frame: status ', s, ': ', figure_last_error()
! 2. the picture, before any input
call frames(3_int32)
call frame()
call test_capture(SHOT)
call frame()
test_passed(2) = test_compare_image(SHOT, GOLDEN, failed=failed, stat=s)
if (.not. test_passed(2)) write(error_unit, '(A,I0,A,I0,A,A)') 'golden: status ', s, ', ', failed, ' failed: ', &
                                                             figure_last_error()
! 3. the parts
call choose('Theme', 'light')
call ig_get_style_color('WindowBg', theme_bg)
call choose('Look', 'fluent')
call ig_get_style_var('FrameRounding', look_rounding, n)
call choose('Palette', 'nord')
call ig_get_style_color('WindowBg', palette_bg)
call choose('Lines', 'okabe-ito')
call ig_get_style_color('WindowBg', lines_bg)
test_passed(3) = shows('Style editor/Theme', 'light') .and. shows('Style editor/Look', 'fluent') .and. &
                 shows('Style editor/Palette', 'nord') .and. shows('Style editor/Lines', 'okabe-ito')
! 4. a size
call test_item_type_text('Style editor/Sizes/FrameRounding', '7')
call run()
call ig_get_style_var('FrameRounding', v, n)
test_passed(4) = n == 1_int32 .and. v(1) == 7.0_real64
if (.not. test_passed(4)) write(error_unit, '(A,I0,A,G0)') 'size: ', n, ' value(s), ', v(1)
! 5. the filter and a colour
call test_item_click('Style editor/Colors')
call run()
call test_item_type_text('Style editor/Filter', 'button')
call run()
test_passed(5) = test_item_exists('Style editor/Colors/Button/##X') .and. &
                 test_item_exists('Style editor/Colors/ButtonHovered/##X') .and. &
                 .not. test_item_exists('Style editor/Colors/WindowBg/##X') .and. &
                 .not. test_item_exists('Style editor/Colors/Text/##X')
if (.not. test_passed(5)) write(error_unit, '(A)') 'filter: the rows shown are not those holding "button"'
call test_item_type_text('Style editor/Colors/Button/##X', '128')
call run()
call ig_get_style_color('Button', button)
test_passed(5) = test_passed(5) .and. abs(button(1) - 128.0_real64 / 255.0_real64) < 1.0e-6_real64
if (.not. test_passed(5)) write(error_unit, '(A,4(1X,G0))') 'colour: Button is', button
! 6. Save
call test_item_type_text('Style editor/File', SAVED)
call run()
call test_item_click('Style editor/Save')
call run()
test_passed(6) = exists(SAVED)
if (.not. test_passed(6)) write(error_unit, '(A)') 'save: no file '//SAVED
! 7. the same through the API, from the same start
call through_api(test_passed(7))
! 8. the plots' editor
test_passed(8) = test_item_exists('Style editor/ImPlot')
! 10. no allocation per row
call allocations('Colors', 'button', allocs(1)) ! 3 rows
call allocations('Colors', 'bg', allocs(2))     ! 18 rows
call allocations('Sizes', 'align', allocs(3))   ! 5 rows
call allocations('Sizes', 'size', allocs(4))    ! 20 rows
test_passed(10) = all(allocs == 0_int64) ! all 0 without glibc (macOS, Windows): not counted there
if (.not. ALLOC_COUNTED) write(output_unit, '(A)') 'figure_test_style_editor: allocations not counted on this platform'
if (.not. test_passed(10)) write(error_unit, '(A,4(1X,I0))') 'allocations per frame:', allocs
! 9. the close button
with_open = .true.
call frames(2_int32)
call test_item_click('Style editor/#CLOSE')
call run()
test_passed(9) = .not. is_open
call frames(2_int32)
test_passed(9) = test_passed(9) .and. .not. test_item_exists('Style editor/ImPlot')
if (.not. test_passed(9)) write(error_unit, '(A,L1)') 'close: open is ', is_open
call app%destroy()
call delete(SHOT)
call delete(SAVED)
call delete(REPLAY)

write(output_unit, '(A,*(L2))') 'figure_test_style_editor checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine delete(path)
   !< A file deleted if present.
   character(len=*), intent(in) :: path !< File.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine delete

   subroutine frame()
   !< One frame: the style editor, its window over the display.

   if (.not. app%next_frame()) error stop 'figure_test_style_editor: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (counting) call alloc_arm()
   if (with_open) then
      call ig_show_style_editor(is_open)
   else
      call ig_show_style_editor()
   endif
   if (counting) call alloc_disarm()
   endsubroutine frame

   subroutine allocations(tab, text, n)
   !< The editor's allocations in a frame, steady, with the tab `tab` selected and the filter `text`.
   character(len=*), intent(in)  :: tab  !< Tab.
   character(len=*), intent(in)  :: text !< Filter.
   integer(int64),   intent(out) :: n    !< Allocations.

   call test_item_click('Style editor/'//tab)
   call run()
   call test_item_type_text('Style editor/Filter', text)
   call run()
   call frames(3_int32)
   counting = .true.
   call frame()
   counting = .false.
   n = alloc_count()
   endsubroutine allocations

   subroutine frames(k)
   !< `k` frames.
   integer(int32), intent(in) :: k !< Frames.
   integer(int32)             :: i !< Counter.

   do i = 1_int32, k
      call frame()
   enddo
   endsubroutine frames

   subroutine run()
   !< Frames until the queued input is done and the interface is idle.

   call frame()
   do while (test_run(120_int32))
      call frame()
   enddo
   endsubroutine run

   subroutine choose(part, choice)
   !< A part's combo opened, then its choice clicked.
   character(len=*), intent(in) :: part   !< The combo's label.
   character(len=*), intent(in) :: choice !< The choice.

   call test_item_click('Style editor/'//part)
   call run()
   call test_item_click('Style editor/'//part//'/'//choice)
   call run()
   endsubroutine choose

   function shows(path, text) result(yes)
   !< The item `path` shows `text` (reported when not).
   character(len=*), intent(in)  :: path  !< Path.
   character(len=*), intent(in)  :: text  !< Text.
   logical                       :: yes   !< It shows it.
   character(len=:), allocatable :: shown !< What it shows.

   yes = test_item_value(path, text, shown)
   if (.not. yes) write(error_unit, '(A)') path//' shows "'//shown//'", not "'//text//'"'
   endfunction shows

   subroutine through_api(ok)
   !< The editor's changes made through the public API from the same start: each step's colours and sizes, and the
   !< saved file to the byte.
   logical, intent(out) :: ok   !< Outcome.
   integer(int32)       :: k    !< Step.
   logical              :: step(6) !< Each step's outcome.

   step = .false.
   call app%set_style(name='seal') ! the start: the default style, as at init_headless
   call app%set_style(name='light')
   call ig_get_style_color('WindowBg', c)
   step(1) = all(c == theme_bg)
   call app%set_style(look='fluent')
   call ig_get_style_var('FrameRounding', v, n)
   step(2) = v(1) == look_rounding(1)
   call app%set_style(palette='nord')
   call ig_get_style_color('WindowBg', c)
   step(3) = all(c == palette_bg)
   call app%set_style(lines='okabe-ito')
   call ig_get_style_color('WindowBg', c)
   step(4) = all(c == lines_bg)
   call ig_set_style_var('FrameRounding', 7.0_real64)
   call ig_set_style_color('Button', button)
   call app%save_style(REPLAY)
   step(5) = exists(REPLAY)
   step(6) = same_bytes(SAVED, REPLAY)
   ok = all(step)
   do k = 1_int32, size(step, kind=int32)
      if (.not. step(k)) write(error_unit, '(A,I0,A)') 'through the API: step ', k, ' differs'
   enddo
   endsubroutine through_api

   function exists(path) result(yes)
   !< The file `path` exists.
   character(len=*), intent(in) :: path !< File.
   logical                      :: yes  !< It exists.

   inquire(file=path, exist=yes)
   endfunction exists

   function same_bytes(a, b) result(same)
   !< Two files hold the same bytes.
   character(len=*), intent(in)  :: a, b     !< Files.
   logical                       :: same     !< Same bytes.
   character(len=:), allocatable :: ta, tb   !< Their contents.

   same = .false.
   if (.not. (exists(a) .and. exists(b))) return
   call read_all(a, ta)
   call read_all(b, tb)
   same = ta == tb .and. len(ta) == len(tb)
   endfunction same_bytes

   subroutine read_all(path, text)
   !< A whole file as text.
   character(len=*),              intent(in)  :: path !< File.
   character(len=:), allocatable, intent(out) :: text !< Its bytes.
   integer(int32)                             :: u, nb !< Unit, bytes.

   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read')
   inquire(unit=u, size=nb)
   allocate(character(len=nb) :: text)
   if (nb > 0_int32) read(u) text
   close(u)
   endsubroutine read_all
endprogram figure_test_style_editor
