!< figure_test_foresight_follow, a gnuplot script in a window, run again when its data grow (szaghi/figure#17 2.2).
program figure_test_foresight_follow
!< figure_test_foresight_follow, a gnuplot script in a window, run again when its data grow (szaghi/figure#17 2.2).
!<
!< A script plotting a data file (`figure_test_foresight_follow.gp`, `.dat`, written by the test) shown by a
!< `foresight_view` (`script`, `show`), headless, its files looked at every 0.2 s (`period`):
!<
!< 1. over 0.5 s of unchanged files the script runs once and the figure is laid out once;
!< 2. rows appended: the script runs again within one period (and the figure is laid out again), once;
!< 3. zoomed (a wheel step) then rows appended, mode `keep`: the x range is the zoomed one;
!< 4. mode `follow`, rows appended: the x range keeps its width and ends at the newest abscissa;
!< 5. a double click after the runs: the run's own (autoscaled) ranges, the window then the golden
!<    src/tests/data/figure_test_foresight_follow.golden.png (test_compare_image's defaults);
!< 6. `follow('sideways')` is refused, `show` before `script` too.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit, error_unit
use figure, only : app_object, FIG_ERR_ARGUMENT, FIG_ERR_STATE, figure_time, ig_begin, ig_end, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration
use figure_foresight, only : foresight_view
use figure_testing, only : test_capture, test_compare_image, test_mouse_button, test_mouse_move, test_next_frame, &
                           test_wheel
use foresight, only : axes_view

implicit none
character(len=*), parameter :: GP = 'figure_test_foresight_follow.gp'   !< The script.
character(len=*), parameter :: DAT = 'figure_test_foresight_follow.dat' !< Its data.
character(len=*), parameter :: SHOT = 'figure_test_foresight_follow.png.tmp' !< The window after the reset.
character(len=*), parameter :: GOLDEN = 'src/tests/data/figure_test_foresight_follow.golden.png' !< Its reference.
integer(int32),   parameter :: NC = 8_int32                            !< Checks.
type(app_object)            :: app    !< Application.
type(foresight_view)        :: view   !< The view.
type(foresight_view)        :: empty  !< A view without a script.
type(axes_view)             :: v0, v1 !< The panel before and after.
real(real64)                :: t0     !< A time [s].
real(real64)                :: w0     !< A range's width.
real(real64)                :: p(2)   !< A point [screen pixels].
integer(int32)              :: rows   !< Rows written.
integer(int32)              :: r0     !< Runs before a step.
integer(int32)              :: l0     !< Layouts before a step.
integer(int32)              :: s      !< Status.
integer(int32)              :: k      !< Check.
logical                     :: ok(NC) !< Per check.

ok = .false.
open(newunit=k, file=GP, status='replace', action='write')
write(k, '(A)') 'set xlabel "iteration"; set ylabel "residual"; set logscale y'
write(k, '(A)') "plot '"//DAT//"' u 1:2 w l t 'continuity'"
close(k)
rows = 0_int32
call append(20_int32)
call app%init_headless(800_int32, 600_int32)
call view%script(GP, stat=s)
view%period = 0.2_real64
! 1. unchanged files: one run, one layout
t0 = figure_time()
do while (figure_time() - t0 < 0.5_real64)
   call frame()
enddo
ok(1) = view%runs == 1_int32 .and. view%renders == 1_int32 .and. s == 0_int32
! 2. rows appended: run again within a period, once
r0 = view%runs
l0 = view%renders
call append(20_int32)
t0 = figure_time()
do while (view%runs == r0 .and. figure_time() - t0 < 1.0_real64)
   call frame()
enddo
ok(2) = view%runs == r0 + 1_int32 .and. figure_time() - t0 <= 0.2_real64 + 0.15_real64
t0 = figure_time()
do while (figure_time() - t0 < 0.5_real64)
   call frame()
enddo
ok(2) = ok(2) .and. view%runs == r0 + 1_int32 .and. view%renders == l0 + 1_int32
! 3. a wheel step at the plot's middle, rows appended, mode keep: the zoomed x range again
v0 = view%device%panels(1)
p = view%event%origin + [0.5_real64 * (v0%area(1) + v0%area(2)), 0.5_real64 * (v0%area(3) + v0%area(4))]
call test_mouse_move(p(1), p(2))
call frames(3_int32)
call test_wheel(1.0_real64)
call frames(3_int32)
v0 = view%device%panels(1)
r0 = view%runs
call append(20_int32)
call until_run(r0)
call frames(2_int32)
v1 = view%device%panels(1)
ok(3) = view%runs == r0 + 1_int32 .and. all(abs(v1%x - v0%x) <= 1.0e-12_real64 * maxval(abs(v0%x)))
if (.not. ok(3)) write(error_unit, '(A,4ES22.14)') 'keep: ', v0%x, v1%x
! 4. mode follow: the width kept, the end at the newest abscissa (rows - 1: the first row's abscissa is 0)
call view%follow('follow', stat=s)
w0 = v1%x(2) - v1%x(1)
r0 = view%runs
call append(20_int32)
call until_run(r0)
call frames(2_int32)
v1 = view%device%panels(1)
ok(4) = s == 0_int32 .and. abs(v1%x(2) - real(rows - 1_int32, real64)) <= 1.0e-9_real64 .and. &
        abs((v1%x(2) - v1%x(1)) - w0) <= 1.0e-9_real64 * w0
if (.not. ok(4)) write(error_unit, '(A,2ES22.14,I6,ES22.14)') 'follow: ', v1%x, rows, w0
! 5. a double click: the run's own ranges (autoscaled: wider than the zoom, to the last row at least)
call test_mouse_move(p(1), p(2))
call test_next_frame()
call test_next_frame()
call test_mouse_button(.true.)
call test_next_frame()
call test_mouse_button(.false.)
call test_next_frame()
call test_mouse_button(.true.)
call test_next_frame()
call test_mouse_button(.false.)
call frames(8_int32)
v1 = view%device%panels(1)
ok(5) = v1%x(1) <= 0.0_real64 .and. v1%x(2) >= real(rows - 1_int32, real64)
if (.not. ok(5)) write(error_unit, '(A,2ES22.14)') 'reset: ', v1%x
! the window after the reset, its pointer moved off the figure (no readout), against the golden
call test_mouse_move(790.0_real64, 590.0_real64)
call frames(3_int32)
call frame()
call test_capture(SHOT)
call frames(2_int32)
ok(8) = test_compare_image(SHOT, GOLDEN)
open(newunit=k, file=SHOT, status='old', iostat=s)
if (s == 0_int32) close(k, status='delete')
! 6. the refusals
call view%follow('sideways', stat=s)
ok(6) = s == FIG_ERR_ARGUMENT
if (.not. app%next_frame()) error stop 'figure_test_foresight_follow: next_frame returned false'
call ig_set_next_window(0.0_real64, 0.0_real64, 800.0_real64, 600.0_real64, always=.true.)
if (ig_begin('follow', flags=ImGuiWindowFlags_NoDecoration)) call empty%show('none', stat=s)
call ig_end()
ok(7) = s == FIG_ERR_STATE
call view%release()
call app%destroy()
open(newunit=k, file=GP)
close(k, status='delete')
open(newunit=k, file=DAT)
close(k, status='delete')

do k = 1_int32, NC
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine append(n)
   !< `n` more rows of a decaying residual: iteration (from 0), value.
   integer(int32), intent(in) :: n    !< Rows.
   integer(int32)             :: u, j !< Unit, row.

   open(newunit=u, file=DAT, position='append', action='write')
   do j = rows, rows + n - 1_int32
      write(u, '(I0,1X,ES14.6)') j, exp(-real(j, real64) / 25.0_real64) * (1.0_real64 + 0.3_real64 * sin(real(j, real64)))
   enddo
   close(u)
   rows = rows + n
   endsubroutine append

   subroutine frame()
   !< One frame: the script's figure in a window at the display's top left.
   if (.not. app%next_frame()) error stop 'figure_test_foresight_follow: next_frame returned false'
   call ig_set_next_window(0.0_real64, 0.0_real64, 800.0_real64, 600.0_real64, always=.true.)
   if (ig_begin('follow', flags=ImGuiWindowFlags_NoDecoration)) call view%show('script')
   call ig_end()
   endsubroutine frame

   subroutine frames(n)
   !< `n` frames.
   integer(int32), intent(in) :: n !< Frames.
   integer(int32)             :: j !< Frame.

   do j = 1_int32, n
      call frame()
   enddo
   endsubroutine frames

   subroutine until_run(r0)
   !< Frames until the script ran again (at most 2 s).
   integer(int32), intent(in) :: r0 !< Runs before.
   real(real64)               :: t  !< Start [s].

   t = figure_time()
   do while (view%runs == r0 .and. figure_time() - t < 2.0_real64)
      call frame()
   enddo
   endsubroutine until_run
endprogram figure_test_foresight_follow
