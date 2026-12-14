!< figure_test_hub_frame_paths_lib, the script of figure_test_hub_frame_paths: the window frame's content.
module figure_test_hub_frame_paths_lib
!< figure_test_hub_frame_paths_lib, the script of figure_test_hub_frame_paths: the window frame's content.
!<
!< The Fortran path's own loop (`app%init*` with `decorations='figure'`): figure_hub_loop owns the Fortran frame and
!< draws it, nothing called by the test. Every answer is logged (`note`) and checked (`expect`, label `scenario <n>`);
!< each frame's draw data are checked after its end (`expect_drawdata`, label `scenario <n>: frame`): the frames are
!< driven by figure_hub_loop's `loop_end_frame` and `loop_begin_frame` (what `app%next_frame` calls, with
!< figure_scope_record's `sc_report`), the draw data read between the two.
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure, only : app_object, figure_last_error, FIG_OK, ig_begin, ig_begin_main_menu_bar, ig_begin_menu, ig_end, &
                   ig_end_main_menu_bar, ig_end_menu, ig_item_rect, ig_menu_item, ig_set_next_window, ig_text
use figure_core_render, only : core_render_frame
use figure_hub_frame, only : frame_hit
use figure_hub_leaves, only : hub_error_set
use figure_hub_loop, only : loop_begin_frame, loop_end_frame
use figure_render, only : render_frame
use figure_scope_record, only : sc_report
use figure_test_expect, only : expect, expect_drawdata
use figure_test_alloc_counter, only : alloc_arm, alloc_count, alloc_disarm
use figure_testing, only : test_frame_rect, test_frame_state, test_notification_rect

implicit none
private
public :: app, running, title, lg, nlog, line, note, frames, hit_grid, said, itoa, hexf, set_scenario, file_menu
public :: loop_allocs
public :: part_center, shown_center, in_frame

integer, parameter :: MAX_LINES = 40000 !< Log lines per run.

type :: line
   !< A log line.
   character(len=:), allocatable :: s !< Text.
endtype line

type(app_object)              :: app                !< The application.
integer                       :: scenario = 0       !< The scenario running (the checks' labels).
logical                       :: running = .false.  !< The loop runs.
logical                       :: in_frame = .false. !< A frame is open (its end at the next `frames`).
character(len=:), allocatable :: title              !< The window's title (the Fortran bar's).
integer                       :: nlog = 0           !< Lines of the scenario's log.
type(line)                    :: lg(MAX_LINES)      !< The log (for the checks that it is not vacuous).
integer(int64)                :: loop_allocs = 0_int64 !< Allocations of the Fortran loop's frame end and begin in
                                                       !< counted frames: the frame's end, its pictures, the next begin.
real(real64)                  :: file_menu(4) = 0.0_real64 !< The program's File menu (its item rectangle).

contains
   subroutine set_scenario(which)
   !< The scenario of the next run, its log emptied.
   integer, intent(in) :: which !< Scenario.

   scenario = which
   nlog = 0
   endsubroutine set_scenario

   subroutine note(text, checked)
   !< A line of the log, checked (unless `checked` is false).
   character(len=*), intent(in)           :: text    !< Text.
   logical,          intent(in), optional :: checked !< Checked (default true).

   if (nlog >= MAX_LINES) return
   nlog = nlog + 1
   lg(nlog)%s = text
   if (present(checked)) then
      if (.not. checked) return
   endif
   call expect('scenario '//itoa(scenario), text)
   endsubroutine note

   ! ---- frames -------------------------------------------------------------------------------------------------------
   subroutine frames(n, count)
   !< `n` frames of the program: the open one ended (`loop_end_frame`; its draw data checked), the next begun
   !< (`loop_begin_frame`), its queries logged, the program's UI drawn; the loop's end and begin counted with `count`.
   integer, intent(in)           :: n     !< Frames.
   logical, intent(in), optional :: count !< Count the Fortran loop's allocations.
   integer                       :: k     !< Frame.
   logical                       :: c     !< Counting.
   integer(c_int)                :: st, r, show !< Status, running flag, notify flag.
   type(render_frame), save      :: fr    !< The frame's draw data.

   c = .false.
   if (present(count)) c = count
   do k = 1, n
      if (.not. running) return
      st = FIG_OK
      if (in_frame) then
         in_frame = .false.
         if (c) call alloc_arm()
         st = loop_end_frame()
         if (c) call alloc_disarm()
         if (c) loop_allocs = loop_allocs + alloc_count()
         if (st == FIG_OK) then ! the frame rendered: its draw data
            call core_render_frame(fr)
            call note('frame '//itoa(nint(fr%size(1) * fr%fb_scale(1)))//'x'// &
                      itoa(nint(fr%size(2) * fr%fb_scale(2))), checked=.false.)
            call expect_drawdata('scenario '//itoa(scenario)//': frame', fr)
         endif
      endif
      r = 0_c_int
      if (st == FIG_OK) then
         if (c) call alloc_arm()
         st = loop_begin_frame(r)
         if (st == FIG_OK) st = sc_report(show)
         if (c) call alloc_disarm()
         if (c) loop_allocs = loop_allocs + alloc_count()
      endif
      if (st /= FIG_OK .or. r == 0_c_int) then
         running = .false.
         call note('the loop ended')
         return
      endif
      in_frame = .true.
      call queries()
      call ui()
   enddo
   endsubroutine frames

   subroutine ui()
   !< The program's interface: a main menu bar (inside the title bar) with a File menu, and a window below.

   if (ig_begin_main_menu_bar()) then
      if (ig_begin_menu('File')) then
         if (ig_menu_item('Quit')) call note('menu item clicked')
         call ig_end_menu()
      endif
      call ig_item_rect(file_menu(1), file_menu(2), file_menu(3), file_menu(4))
      call ig_end_main_menu_bar()
   endif
   call ig_set_next_window(100.0_real64, 100.0_real64, 300.0_real64, 200.0_real64)
   if (ig_begin('Below')) call ig_text('below the bar')
   call ig_end()
   endsubroutine ui

   subroutine queries()
   !< The frame's state as the tests read it, from the last frame: the bar's parts, minimized and maximized, the
   !< notifications shown (rectangles and alphas, newest first).
   character(len=8), parameter :: PARTS(0:6) = [character(len=8) :: 'bar', 'icon', 'menus', 'title', 'minimize', &
                                                'maximize', 'close'] !< Parts.
   real(real64)                :: r(4), a !< A rectangle, an alpha.
   logical                     :: found, mn, mx !< Drawn, state.
   integer(int32)              :: s      !< Status.
   integer                     :: p, i   !< Part, notification.

   do p = 0, 6
      call test_frame_rect(trim(PARTS(p)), r(1), r(2), r(3), r(4), found, s)
      call note('  '//trim(PARTS(p))//' '//hexf(r(1))//' '//hexf(r(2))//' '//hexf(r(3))//' '//hexf(r(4))//' '// &
                merge('T', 'F', found)//' '//itoa(int(s)))
   enddo
   call test_frame_state(mn, mx, s)
   call note('  state '//merge('T', 'F', mn)//merge('T', 'F', mx)//' '//itoa(int(s)))
   i = 0
   do
      i = i + 1
      call test_notification_rect(int(i, int32), r(1), r(2), r(3), r(4), found, a)
      if (.not. found) exit
      call note('  note '//itoa(i)//' '//hexf(r(1))//' '//hexf(r(2))//' '//hexf(r(3))//' '//hexf(r(4))//' alpha '// &
                hexf(a))
   enddo
   call note('  past the last shown: alpha '//hexf(a))
   endsubroutine queries

   subroutine hit_grid(w, h, bar_bottom)
   !< The hit test on a grid: every 10 pixels across, rows at the edges, through the bar and below it; one digit
   !< (SDL_HitTestResult) a point.
   real(real64), intent(in) :: w, h       !< The display.
   real(real64), intent(in) :: bar_bottom !< The bar's bottom.
   real(real64)             :: ys(16)     !< Rows.
   real(real64)             :: xs(89)     !< Columns.
   character(len=89)        :: row        !< A row.
   integer(c_int)           :: hit, s     !< Class, status.
   integer                  :: i, j       !< Row, column.

   ys = [0.0_real64, 1.0_real64, 5.5_real64, 6.0_real64, 11.5_real64, 12.0_real64, 0.5_real64 * bar_bottom, &
         bar_bottom - 0.5_real64, bar_bottom, 100.0_real64, 0.5_real64 * h, h - 12.5_real64, h - 12.0_real64, &
         h - 6.5_real64, h - 6.0_real64, h - 0.5_real64]
   do j = 1, 81
      xs(j) = 10.0_real64 * real(j - 1, real64)
   enddo
   xs(82:89) = [1.0_real64, 5.5_real64, 6.0_real64, 11.5_real64, w - 12.5_real64, w - 6.5_real64, w - 6.0_real64, &
                w - 0.5_real64]
   do i = 1, size(ys)
      do j = 1, size(xs)
         s = frame_hit(real(xs(j), c_float), real(ys(i), c_float), hit)
         row(j:j) = achar(48 + int(hit))
      enddo
      call note('  hits '//hexf(ys(i))//' '//row)
   enddo
   endsubroutine hit_grid

   subroutine part_center(part, x, y)
   !< The centre of a part of the bar.
   character(len=*), intent(in)  :: part !< Part.
   real(real64),     intent(out) :: x, y !< Centre.
   real(real64)                  :: r(4) !< Rectangle.

   call test_frame_rect(part, r(1), r(2), r(3), r(4))
   x = 0.5_real64 * (r(1) + r(3))
   y = 0.5_real64 * (r(2) + r(4))
   endsubroutine part_center

   subroutine shown_center(index, x, y, found)
   !< The centre of a notification shown in the last frame (1 the newest).
   integer(int32), intent(in)  :: index !< Index.
   real(real64),   intent(out) :: x, y  !< Centre.
   logical,        intent(out) :: found !< Shown.
   real(real64)                :: r(4)  !< Rectangle.

   call test_notification_rect(index, r(1), r(2), r(3), r(4), found)
   x = 0.5_real64 * (r(1) + r(3))
   y = 0.5_real64 * (r(2) + r(4))
   endsubroutine shown_center

   ! ---- text ---------------------------------------------------------------------------------------------------------
   function said(st) result(t)
   !< A status and the last error (then emptied).
   integer(c_int), intent(in)    :: st !< Status.
   character(len=:), allocatable :: t  !< Text.

   t = itoa(int(st))
   if (st /= FIG_OK) t = t//' "'//figure_last_error()//'"'
   call hub_error_set('')
   endfunction said

   function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function hexf(x) result(s)
   !< A single-precision value's bits as hexadecimal (x is a float widened to double: exact).
   real(real64), intent(in) :: x !< Value.
   character(len=8)         :: s !< Bits.

   write(s, '(Z8.8)') transfer(real(x, c_float), 0_int32)
   endfunction hexf

endmodule figure_test_hub_frame_paths_lib

program figure_test_hub_frame_paths
!< figure_test_hub_frame_paths, the window frame's content on the Fortran path (figure_hub_frame), recorded.
!<
!< szaghi/figure#15 G3, H4 (S2, S4), P27 (K12). Once a side-by-side test: each scenario ran on the hub's C++ loop with
!< the hub's own frame (side 1), with the Fortran frame on that loop (side 2) and on the Fortran path's loop (side 3),
!< sides 2 and 3 compared with side 1 line by line. The C++ hub goes at P27, and with it its loop (side 2 ran on it):
!< each scenario now runs on the Fortran path's loop with `decorations='figure'` (figure_hub_loop draws the Fortran
!< frame itself), and its values are checked against those recorded from it where it equalled the hub's
!< (figure_test_expect, src/tests/data/sbs):
!<
!< - every frame's draw data (`expect_drawdata`); the bar's seven rectangles, minimized and maximized, every
!<   notification shown (rectangle and largest vertex alpha) as the tests read them; the hit test on a grid through the
!<   edges, the corners, the bar and below it; each `test_capture` (once compared byte by byte with the hub's): its
!<   size and mean channel values, the last one as a picture;
!< - the bar: on the right and on the left, the menu bar's height and a look's TitleBarHeight (the menus centred in a
!<   taller bar), the dark style's inferred roles and a palette's; the buttons hovered (close in the error colour),
!<   maximize (the restore shape, no resize edges), a double-click on the empty bar, minimize, close as a quit request
!<   (confirm_quit) and as the end of the loop;
!< - the notifications: the four kinds, wrapped text, the fade (alphas below 1, the frames it asks), a click
!<   dismissing one, until clicked, the frames `test_run` draws while they fade, the last 100 of 105 kept (texts,
!<   kinds, shown), an unknown kind refused;
!< - the icon: refused headless, and for a window's program captured headless (FIGURE_CAPTURE_HEADLESS) the glyph and
!<   the image in the bar, their checks and messages (empty, two characters, a code point that is no icon, a side
!<   past 1024).
!<
!< The Fortran loop's frame end and begin allocate nothing in frames of a steady interface (counted by
!< figure_test_alloc_counter: the frame's end, Render, the next begin). Each scenario's log is checked not to be
!< vacuous (its frames drawn, its events there).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, int64, output_unit, real64
use figure, only : FIG_OK, fig_read_image, ICON_CHART_LINE, ICON_INFO
use figure_hub_frame, only : frame_rect, notify
use figure_testing, only : test_capture, test_click, test_frame_rect, test_mouse_move, test_run
use figure_test_expect, only : expect, expect_done, expect_picture
use figure_test_hub_frame_paths_lib, only : loop_allocs, app, file_menu, frames, hit_grid, itoa, lg, nlog, note, &
                                            in_frame, part_center, running, said, set_scenario, shown_center, title

implicit none
character(len=*), parameter :: STEM = 'figure_test_hub_frame_paths.' !< Files' prefix.
real(real64),     parameter :: W = 800.0_real64 !< Display width [pixels].
real(real64),     parameter :: H = 600.0_real64 !< Display height [pixels].
character(len=*), parameter :: THEME = STEM//'tmp.toml' !< A look with a taller title bar.
integer,          parameter :: SHOTS = 4 !< Captures a scenario.
logical                     :: test_passed(4) !< Per-check outcome.
integer                     :: sc, u        !< Scenario, unit.

interface
   function SDL_setenv_unsafe(name, value, overwrite) result(status) bind(C, name='SDL_setenv_unsafe')
   !< An environment variable set (the C library's `setenv`).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)   !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*)  !< Value, NUL-terminated.
   integer(c_int), value              :: overwrite !< Replace an existing value.
   integer(c_int)                     :: status    !< 0 on success.
   endfunction SDL_setenv_unsafe

   function SDL_unsetenv_unsafe(name) result(status) bind(C, name='SDL_unsetenv_unsafe')
   !< An environment variable removed (the C library's `unsetenv`).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   integer(c_int)                     :: status  !< 0 on success.
   endfunction SDL_unsetenv_unsafe
endinterface

open(newunit=u, file=THEME, status='replace')
write(u, '(A)') 'look = "seal"', 'palette = "seal"', '[figure.vars]', 'TitleBarHeight = 44'
close(u)
do sc = 1, 3
   call set_scenario(sc)
   select case (sc)
   case (1)
      call scenario_dark_right()
   case (2)
      call scenario_palette_left()
   case (3)
      call scenario_window_capture()
   endselect
   test_passed(sc) = happened(sc)
   call check_shots(sc)
enddo
open(newunit=u, file=THEME, status='old')
close(u, status='delete')
call expect('loop allocations', loop_allocs)
test_passed(4) = loop_allocs == 0_int64
write(output_unit, '(A,I0)') 'allocations of the Fortran loop''s frame end and begin in counted frames: ', loop_allocs
write(output_unit, '(A,4L2)') 'figure_test_hub_frame_paths checks:', test_passed
call expect_done()
if (.not. all(test_passed)) error stop 1

contains
   ! ---- the scenarios ------------------------------------------------------------------------------------------------
   subroutine start_headless(buttons)
   !< A headless init with FIGURE's frame.
   character(len=*), intent(in) :: buttons !< 'right' or 'left'.
   integer(int32)               :: s       !< Status.

   call app%init_headless(int(W, int32), int(H, int32), decorations='figure', buttons=buttons, stat=s)
   call note('init '//said(int(s, c_int)))
   running = s == FIG_OK
   title = 'FIGURE: the frame, side by side'
   call app%set_title(title)
   endsubroutine start_headless

   subroutine finish()
   !< The run ended: figure destroyed.

   call app%destroy() ! a frame still open is not ended: the shutdown draws no bar nor notification
   in_frame = .false.
   endsubroutine finish

   subroutine scenario_dark_right()
   !< The dark style (roles inferred from Dear ImGui's colours), the buttons on the right: notifications of every kind,
   !< the fade, a dismissal, the buttons, the quit paths, test_run, the last 100 kept, the refusals.
   real(real64)                  :: x, y   !< A point.
   real(real64)                  :: r(4)   !< The bar.
   logical                       :: found  !< Shown.
   integer                       :: k, n   !< Counters.
   integer(int32)                :: s      !< Status.
   integer(int8)                 :: image(4, 16, 16) !< An icon.
   character(len=:), allocatable :: list(:) !< Notifications' texts.
   character(len=7), allocatable :: kinds(:) !< ... kinds.
   logical,          allocatable :: shown(:) !< ... shown.
   real(c_float)                 :: rc(4)  !< A rectangle.
   integer(c_int)                :: f      !< Found.

   call start_headless('right')
   call app%set_confirm_quit(.true.)
   call frames(3)
   call test_frame_rect('bar', r(1), r(2), r(3), r(4))
   call hit_grid(W, H, r(4))
   ! the four kinds, a long text wrapped, a fade, one until clicked
   call app%notify('Saved the case.', stat=s)
   call note('notify '//said(int(s, c_int)))
   call app%notify('Exported 3 files.', 'success', 0.4_real64, stat=s)
   call app%notify('The mesh has 12 degenerate cells; they were skipped.', 'warning', 0.0_real64, stat=s)
   call app%notify('The solver stopped: the residual grew past 1e10 after 340 iterations, see the log for '// &
                   'the details of the last step and the boundary conditions in use.', 'error', 2.0_real64, stat=s)
   call frames(3)
   call frames(4, count=.true.)
   call test_capture(picture(1, 1))
   call frames(1)
   call frames(25) ! the success one fades out
   ! a click on the newest shown dismisses it
   call shown_center(1_int32, x, y, found)
   call note('dismiss at '//itoa(nint(x))//' '//itoa(nint(y))//' '//merge('T', 'F', found))
   call test_click(x, y)
   call frames(6)
   ! the close button hovered: the error colour, the ink on it
   call part_center('close', x, y)
   call test_mouse_move(x, y)
   call frames(3)
   call test_capture(picture(1, 2))
   call frames(1)
   call test_mouse_move(W / 2.0_real64, H / 2.0_real64)
   call frames(2)
   ! maximize: the restore shape, no resize edges; restored by a double-click on the empty bar
   call part_center('maximize', x, y)
   call test_click(x, y)
   call frames(6)
   call test_capture(picture(1, 3))
   call frames(1)
   call hit_grid(W, H, r(4))
   call test_click(0.5_real64 * (file_menu(3) + W / 2.0_real64) - 40.0_real64, 0.5_real64 * (r(2) + r(4)))
   call test_click(0.5_real64 * (file_menu(3) + W / 2.0_real64) - 40.0_real64, 0.5_real64 * (r(2) + r(4)))
   call frames(10)
   ! minimize; close with confirm_quit: a request
   call part_center('minimize', x, y)
   call test_click(x, y)
   call frames(6)
   call part_center('close', x, y)
   call test_click(x, y)
   call frames(6)
   call note('quit requested '//merge('T', 'F', app%quit_requested()))
   call note('quit requested again '//merge('T', 'F', app%quit_requested()))
   ! test_run while a notification fades
   call app%notify('Fading.', 'info', 0.3_real64)
   n = 0
   do while (test_run(200_int32, s))
      call frames(1)
      n = n + 1
   enddo
   call note('test_run drew '//itoa(n)//' frames, '//said(int(s, c_int)))
   ! the last 100 kept
   do k = 1, 105
      select case (mod(k, 4))
      case (0)
         call app%notify('note '//itoa(k), 'info', 1.0_real64)
      case (1)
         call app%notify('note '//itoa(k), 'success', 0.0_real64)
      case (2)
         call app%notify('note '//itoa(k), 'warning', 0.2_real64)
      case default
         call app%notify('note '//itoa(k), 'error', 3.0_real64)
      endselect
   enddo
   call frames(20)
   call app%notifications(list, kinds, shown)
   call note('kept '//itoa(size(list)))
   do k = 1, size(list)
      call note('  '//trim(list(k))//' '//trim(kinds(k))//' '//merge('T', 'F', shown(k)))
   enddo
   call frames(2, count=.true.)
   ! refusals: the icon headless, an unknown kind, an unknown part
   call app%set_icon(ICON_CHART_LINE, stat=s)
   call note('set_icon glyph '//said(int(s, c_int)))
   image = 0_int8
   call app%set_icon(image, stat=s)
   call note('set_icon image '//said(int(s, c_int)))
   call note('notify kind 7 '//said(notify('x', 7_c_int, ICON_INFO, 1.0_c_double)))
   call note('frame_rect 9 '//said(frame_rect(9_c_int, rc, f)))
   ! close without confirm_quit: the end of the loop
   call app%set_confirm_quit(.false.)
   call part_center('close', x, y)
   call test_click(x, y)
   call frames(8)
   call note('running '//merge('T', 'F', running))
   call finish()
   endsubroutine scenario_dark_right

   subroutine scenario_palette_left()
   !< A look's TitleBarHeight and a palette (roles given), the buttons on the left: the menus centred in the taller
   !< bar, the buttons hovered, maximize, notifications of every kind.
   real(real64)   :: x, y  !< A point.
   real(real64)   :: r(4)  !< The bar.
   integer(int32) :: s     !< Status.

   call start_headless('left')
   call app%load_style(THEME, stat=s)
   call note('load_style '//said(int(s, c_int)))
   call frames(3)
   call test_frame_rect('bar', r(1), r(2), r(3), r(4))
   call hit_grid(W, H, r(4))
   call app%notify('Info.', 'info', 1.0_real64)
   call app%notify('Success.', 'success', 1.0_real64)
   call app%notify('Warning.', 'warning', 1.0_real64)
   call app%notify('Error.', 'error', 1.0_real64)
   call frames(4)
   call frames(3, count=.true.)
   call test_capture(picture(2, 1))
   call frames(1)
   call part_center('minimize', x, y)
   call test_mouse_move(x, y)
   call frames(3)
   call test_capture(picture(2, 2))
   call frames(1)
   call part_center('maximize', x, y)
   call test_click(x, y)
   call frames(6)
   call test_capture(picture(2, 3))
   call frames(1)
   call hit_grid(W, H, r(4))
   call part_center('close', x, y)
   call test_mouse_move(x, y)
   call frames(3)
   call test_capture(picture(2, 4))
   call frames(40) ! every notification times out
   call finish()
   endsubroutine scenario_palette_left

   subroutine scenario_window_capture()
   !< A window's program captured headless (FIGURE_CAPTURE_HEADLESS): the icon in the bar, a glyph then an image, and
   !< their checks; notifications timed by the capture's frame clock.
   real(real64)   :: r(4)              !< The bar.
   integer(int32) :: s                 !< Status.
   integer(int8)  :: image(4, 16, 16)  !< An icon.
   integer(int8), allocatable :: wide(:, :, :) !< Too wide an icon.
   integer        :: i, j              !< Pixel.

   s = int(SDL_setenv_unsafe('FIGURE_CAPTURE'//c_null_char, STEM//'capture.'//c_null_char, 1_c_int), int32)
   s = int(SDL_setenv_unsafe('FIGURE_CAPTURE_HEADLESS'//c_null_char, '1'//c_null_char, 1_c_int), int32)
   s = int(SDL_setenv_unsafe('FIGURE_CAPTURE_FROM'//c_null_char, '1000000000'//c_null_char, 1_c_int), int32)
   title = 'FIGURE: captured'
   call app%init(title, 640, 400, decorations='figure', buttons='right', stat=s)
   call note('init '//said(int(s, c_int)))
   running = s == FIG_OK
   call frames(2)
   call app%set_icon(ICON_CHART_LINE, stat=s)
   call note('set_icon glyph '//said(int(s, c_int)))
   call frames(3)
   call test_frame_rect('bar', r(1), r(2), r(3), r(4))
   call hit_grid(640.0_real64, 400.0_real64, r(4))
   call test_capture(picture(3, 1))
   call frames(1)
   call app%set_icon('', stat=s)
   call note('set_icon empty '//said(int(s, c_int)))
   call app%set_icon(ICON_CHART_LINE//ICON_INFO, stat=s)
   call note('set_icon two '//said(int(s, c_int)))
   call app%set_icon('A', stat=s)
   call note('set_icon A '//said(int(s, c_int)))
   call app%set_icon(char(255), stat=s)
   call note('set_icon invalid '//said(int(s, c_int)))
   do j = 1, 16
      do i = 1, 16
         image(1, i, j) = int(16 * i - 1, int8)
         image(2, i, j) = int(16 * j - 1, int8)
         image(3, i, j) = int(-128 + 8 * (i + j), int8)
         image(4, i, j) = -1_int8
      enddo
   enddo
   call app%set_icon(image, stat=s)
   call note('set_icon image '//said(int(s, c_int)))
   call frames(3)
   call test_capture(picture(3, 2))
   call frames(1)
   allocate(wide(4, 1025, 2))
   wide = 0_int8
   call app%set_icon(wide, stat=s)
   call note('set_icon wide '//said(int(s, c_int)))
   call app%notify('Captured.', 'success', 0.5_real64)
   call frames(4)
   call test_capture(picture(3, 3))
   call frames(1)
   call app%set_icon(ICON_INFO, stat=s)
   call note('set_icon glyph again '//said(int(s, c_int)))
   call frames(20)
   call test_capture(picture(3, 4))
   call frames(1)
   call finish()
   s = int(SDL_unsetenv_unsafe('FIGURE_CAPTURE'//c_null_char), int32)
   s = int(SDL_unsetenv_unsafe('FIGURE_CAPTURE_HEADLESS'//c_null_char), int32)
   s = int(SDL_unsetenv_unsafe('FIGURE_CAPTURE_FROM'//c_null_char), int32)
   endsubroutine scenario_window_capture

   ! ---- checks -------------------------------------------------------------------------------------------------------
   function picture(scenario, shot) result(path)
   !< A capture's file.
   integer, intent(in)           :: scenario, shot !< Scenario, shot.
   character(len=:), allocatable :: path           !< File.

   path = STEM//itoa(scenario)//'.'//itoa(shot)//'.3.png.tmp'
   endfunction picture

   subroutine check_shots(scenario)
   !< A scenario's captures: each one's size and mean channel values (within 0.05 of a level, the CPU renderer may
   !< differ by a level or two across platforms), the last scenario's last one as a picture; the files removed.
   integer, intent(in)           :: scenario !< Scenario.
   integer(int8), allocatable    :: rgba(:,:,:) !< Pixels.
   integer(int8), allocatable    :: rgb(:)   !< ... RGB, rows from the top.
   character(len=:), allocatable :: label    !< Label.
   real(real64)                  :: mean(3)  !< Mean of each channel [0-255].
   integer(int32)                :: s        !< Status.
   integer                       :: shot, c  !< Shot, channel.
   logical                       :: there    !< The file exists.

   do shot = 1, SHOTS
      label = 'capture '//itoa(scenario)//'.'//itoa(shot)
      inquire(file=picture(scenario, shot), exist=there)
      call expect(label//' written', there)
      if (.not. there) cycle
      call fig_read_image(picture(scenario, shot), rgba, s)
      call expect(label//' size', [int(size(rgba, 2), int32), int(size(rgba, 3), int32), s])
      if (s == FIG_OK) then
         do c = 1, 3
            mean(c) = real(sum(int(iand(int(rgba(c, :, :), int32), 255_int32), int64)), real64) / &
                      real(size(rgba, 2) * size(rgba, 3), real64)
         enddo
         call expect(label//' mean', mean, tol=0.05_real64)
         if (scenario == 3 .and. shot == SHOTS) then
            rgb = reshape(rgba(1:3, :, :), [3 * size(rgba, 2) * size(rgba, 3)])
            call expect_picture(label, rgb, int(size(rgba, 2), int32), int(size(rgba, 3), int32))
         endif
      endif
      call remove_file(picture(scenario, shot))
   enddo
   endsubroutine check_shots

   subroutine remove_file(path)
   !< A file removed, if there.
   character(len=*), intent(in) :: path  !< File.
   integer                      :: v, ios !< Unit, status.
   logical                      :: there !< Exists.

   inquire(file=path, exist=there)
   if (.not. there) return
   open(newunit=v, file=path, status='old', iostat=ios)
   if (ios == 0) close(v, status='delete')
   endsubroutine remove_file

   function happened(scenario) result(yes)
   !< What a scenario is for happened (the log is not vacuous): frames drawn and their bar found, and per scenario its
   !< events.
   integer, intent(in) :: scenario !< Scenario.
   logical             :: yes      !< All of them.

   if (scenario == 3) then
      yes = has('frame 640x400', 10)
   else
      yes = has('frame 800x600', 10)
   endif
   yes = yes .and. has('  bar ', 1) .and. index(first('  bar '), ' T 0') > 0
   select case (scenario)
   case (1)
      yes = yes .and. has('  note 4 ', 1) .and. has('  state FT', 1) .and. has('  state TF', 1) .and. &
            has('quit requested T', 1) .and. has('the loop ended', 1) .and. has('kept 100', 1) .and. &
            has('  note 50 ', 1) .and. has('dismiss at', 1) .and. has('set_icon glyph 1 "set_icon: there is no', 1) .and. &
            has('notify kind 7 2 "notify: kind is', 1) .and. has('frame_rect 9 2 "frame rectangle: unknown part"', 1) .and. &
            faded() .and. .not. has('test_run drew 0 ', 1, quiet=.true.)
   case (2)
      yes = yes .and. has('load_style 0', 1) .and. has('  note 4 ', 1) .and. has('  state FT', 1)
   case (3)
      yes = yes .and. has('set_icon glyph 0', 1) .and. has('set_icon image 0', 1) .and. &
            has('set_icon empty 2 "set_icon: the icon is one ICON_* character"', 1) .and. &
            has('set_icon two 2 "set_icon: the icon is one ICON_* character"', 1) .and. &
            has('set_icon A 2 "set_icon: no icon has this code point', 1) .and. &
            has('set_icon wide 2 "set_icon: the image is rgba(4, width, height), 1 to 1024 pixels a side"', 1) .and. &
            has('  icon ', 1) .and. index(first('  icon '), ' T 0') > 0
   endselect
   if (.not. yes) write(error_unit, '(A,I0,A)') 'scenario ', scenario, ': an expected event is missing from its log'
   endfunction happened

   function has(prefix, at_least, quiet) result(yes)
   !< The log has at least `at_least` lines starting with `prefix` (else said, unless `quiet`).
   character(len=*), intent(in)           :: prefix   !< Start.
   integer,          intent(in)           :: at_least !< Lines.
   logical,          intent(in), optional :: quiet    !< Say nothing.
   logical                                :: yes      !< Found.
   integer                      :: i, n     !< Line, found.

   n = 0
   do i = 1, nlog
      if (index(lg(i)%s, prefix) == 1) n = n + 1
   enddo
   yes = n >= at_least
   if (present(quiet)) return
   if (.not. yes) write(error_unit, '(A)') 'missing from the logs: "'//prefix//'"'
   endfunction has

   function first(prefix) result(text)
   !< The log's last line starting with `prefix` ('' if none).
   character(len=*), intent(in)  :: prefix !< Start.
   character(len=:), allocatable :: text   !< Line.
   integer                       :: i      !< Line.

   text = ''
   do i = 1, nlog
      if (index(lg(i)%s, prefix) == 1) text = lg(i)%s
   enddo
   endfunction first

   function faded() result(yes)
   !< The log has a notification drawn with an alpha strictly between 0 and 1.
   logical :: yes !< Found.
   integer :: i, k !< Line, position.

   yes = .false.
   do i = 1, nlog
      if (index(lg(i)%s, '  note ') /= 1) cycle
      k = index(lg(i)%s, ' alpha ')
      if (k == 0) cycle
      if (lg(i)%s(k + 7:) /= '3F800000' .and. lg(i)%s(k + 7:) /= '00000000') yes = .true.
   enddo
   if (.not. yes) write(error_unit, '(A)') 'missing from the logs: a notification fading'
   endfunction faded
endprogram figure_test_hub_frame_paths
