!< figure_test_foresight_zoom, zoom, pan, box and reset on a foresight figure, by scripted input (szaghi/figure#17 2.1).
program figure_test_foresight_zoom
!< figure_test_foresight_zoom, zoom, pan, box and reset on a foresight figure, by scripted input (szaghi/figure#17 2.1).
!<
!< A foresight figure (x from 0 to 10, y from -2 to 2, set by the script) in a `foresight_view`, headless, driven by
!< figure_testing's input; the ranges read back from the panel the device recorded on the page laid out again:
!<
!< 1. a wheel step away from the user at a point zooms by ZOOM_STEP (0.8) about it: the value under the pointer stays,
!<    the ranges are the expected ones to 1e-12 relative;
!< 2. a left drag of (40, -20) pixels pans by 40 and -20 pixels of data;
!< 3. a right drag draws a box (its fill drawn while held) whose ranges the panel takes;
!< 4. a double click restores the script's ranges;
!< 5. on a logarithmic y axis (1 to 1000) a wheel step zooms in log space;
!< 6. the coordinates under the pointer are drawn over the plot area (the readout's box);
!< 7. `interactive=.false.`: the wheel changes nothing;
!< 8. bounds: 40 wheel steps out on the log axis, then 12 boxes of 4 pixels: the program goes on (foresight stops on an
!<    empty or a non-positive logarithmic range), the ranges finite, the log axis positive.
! oracle: wheel drag
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit, error_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_foresight, only : foresight_view
use figure_testing, only : test_drawn_extent, test_mouse_button, test_mouse_move, test_next_frame, test_drag, test_wheel
use foresight, only : I4P, R8P, script_object, axes_view

implicit none
real(real64),   parameter :: TOL = 1.0e-12_real64 !< Relative tolerance of a range.
real(real64),   parameter :: STEP = 0.8_real64    !< figure_foresight's ZOOM_STEP.
integer(int32), parameter :: NC = 9_int32         !< Checks.
type(app_object)              :: app       !< Application.
type(script_object)           :: lin       !< A figure with linear axes.
type(script_object)           :: lgy       !< ... with a log y axis.
type(foresight_view)          :: view      !< The view.
type(axes_view)               :: v0        !< The panel before an action.
type(axes_view)               :: v1        !< ... after it.
character(len=:), allocatable :: iomsg     !< A script's message.
integer(I4P)                  :: iostat    !< A script's status.
real(real64)                  :: m(2)      !< The pointer [area pixels].
real(real64)                  :: p(2)      !< A point [screen pixels].
real(real64)                  :: q(2)      !< Another.
real(real64)                  :: e(4)      !< An extent.
real(real64)                  :: tx, ty    !< Fractions along the axes.
real(real64)                  :: want(4)   !< Expected x and y ranges.
logical                       :: found     !< Something drawn in `probe` (the last frame of `frames`).
real(real64)                  :: probe(4)  !< A colour looked for inside the window (negative: none).
logical                       :: log_axis  !< Draw the log figure.
logical                       :: live      !< Interactive.
logical                       :: ok(NC)    !< Per check.
integer(int32)                :: k         !< Check.

ok = .false.
call lin%init('figure_test_foresight_zoom.lin.svg') ! (two names: foresight's save renames its .tmp over the file,
                                                   ! which Windows refuses when the file exists)
call lin%run_text('set xrange [0:10]; set yrange [-2:2]'//new_line('a')//'plot sin(x) t "sin"', iostat, iomsg)
call lgy%init('figure_test_foresight_zoom.log.svg')
call lgy%run_text('set xrange [0:10]; set yrange [1:1000]; set logscale y'//new_line('a')//'plot exp(x/1.5) t "e"', &
                  iostat, iomsg)
if (iostat /= 0_I4P) then
   write(error_unit, '(2A)') 'script: ', iomsg
   error stop 1
endif
lin%figure%width = 600.0_R8P
lin%figure%height = 400.0_R8P
lgy%figure%width = 600.0_R8P
lgy%figure%height = 400.0_R8P
log_axis = .false.
live = .true.
probe = -1.0_real64
found = .false.
call app%init_headless(800_int32, 600_int32)
call frames(3_int32)
v0 = view%device%panels(1)
ok(1) = all(abs(v0%x - [0.0_R8P, 10.0_R8P]) < 1.0e-12_R8P) .and. all(abs(v0%y - [-2.0_R8P, 2.0_R8P]) < 1.0e-12_R8P)

! 1. a wheel step at 30 % of the plot area's width, 40 % of its height from the top
p = screen(v0, 0.3_real64, 0.4_real64)
call test_mouse_move(p(1), p(2))
call frames(3_int32)
call test_wheel(1.0_real64)
call frames(3_int32)
m = view%event%mouse
v1 = view%device%panels(1)
tx = (m(1) - v0%area(1)) / (v0%area(2) - v0%area(1))
ty = (v0%area(4) - m(2)) / (v0%area(4) - v0%area(3))
want(1:2) = about(real(v0%x, real64), tx, STEP)
want(3:4) = about(real(v0%y, real64), ty, STEP)
ok(2) = near(real([v1%x, v1%y], real64), want)
if (.not. ok(2)) write(error_unit, '(A,4ES24.16,/,A,4ES24.16)') 'zoom: ', v1%x, v1%y, 'want: ', want

! 2. a left drag of (40, -20) pixels: the data follow the pointer, the ranges move by 40 and 20 pixels of the axes
v0 = view%device%panels(1)
p = screen(v0, 0.5_real64, 0.5_real64)
call test_drag(p(1), p(2), p(1) + 40.0_real64, p(2) - 20.0_real64)
call frames(6_int32)
v1 = view%device%panels(1)
want(1:2) = real(v0%x, real64) - 40.0_real64 / (v0%area(2) - v0%area(1)) * real(v0%x(2) - v0%x(1), real64)
want(3:4) = real(v0%y, real64) - 20.0_real64 / (v0%area(4) - v0%area(3)) * real(v0%y(2) - v0%y(1), real64)
ok(3) = near(real([v1%x, v1%y], real64), want)
if (.not. ok(3)) write(error_unit, '(A,4ES24.16,/,A,4ES24.16)') 'pan: ', v1%x, v1%y, 'want: ', want

! 3. a right drag from 20 %, 20 % to 60 %, 70 % (from the top): the box drawn while held, then its ranges
v0 = view%device%panels(1)
p = screen(v0, 0.2_real64, 0.2_real64)
q = screen(v0, 0.6_real64, 0.7_real64)
call test_mouse_move(p(1), p(2))
call test_next_frame()
call test_next_frame()
call test_mouse_button(.true., 'right')
call test_next_frame()
call test_mouse_move(q(1), q(2))
probe = [0.25_real64, 0.45_real64, 0.95_real64, 0.15_real64]
call frames(4_int32)
ok(4) = found
call test_mouse_button(.false., 'right')
call frames(4_int32)
v1 = view%device%panels(1)
! the corners as the area reported them (the pointer at whole pixels)
p = view%box_from
q = view%event%mouse
want(1) = real(v0%x(1), real64) + (p(1) - v0%area(1)) / (v0%area(2) - v0%area(1)) * real(v0%x(2) - v0%x(1), real64)
want(2) = real(v0%x(1), real64) + (q(1) - v0%area(1)) / (v0%area(2) - v0%area(1)) * real(v0%x(2) - v0%x(1), real64)
want(3) = real(v0%y(1), real64) + (v0%area(4) - q(2)) / (v0%area(4) - v0%area(3)) * real(v0%y(2) - v0%y(1), real64)
want(4) = real(v0%y(1), real64) + (v0%area(4) - p(2)) / (v0%area(4) - v0%area(3)) * real(v0%y(2) - v0%y(1), real64)
ok(4) = ok(4) .and. near(real([v1%x, v1%y], real64), want)
if (.not. ok(4)) write(error_unit, '(A,4ES24.16,/,A,4ES24.16,L2)') 'box: ', v1%x, v1%y, 'want: ', want, found

! 4. a double click: the script's ranges again
p = screen(v1, 0.5_real64, 0.5_real64)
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
probe = [1.0_real64, 1.0_real64, 1.0_real64, 0.85_real64]
call frames(8_int32)
v1 = view%device%panels(1)
ok(5) = near(real([v1%x, v1%y], real64), [0.0_real64, 10.0_real64, -2.0_real64, 2.0_real64])
if (.not. ok(5)) write(error_unit, '(A,4ES24.16)') 'reset: ', v1%x, v1%y

! 6. the readout's box over the plot area, the pointer resting on it (found on the last frame above)
ok(7) = found .and. e(1) >= view%event%origin(1) + v1%area(1) .and. e(2) >= view%event%origin(2) + v1%area(3)

! 5. the log y axis: a wheel step at 50 %, 25 % zooms in log space
probe = -1.0_real64
log_axis = .true.
call view%release()
call frames(3_int32)
v0 = view%device%panels(1)
p = screen(v0, 0.5_real64, 0.25_real64)
call test_mouse_move(p(1), p(2))
call frames(3_int32)
call test_wheel(1.0_real64)
call frames(3_int32)
m = view%event%mouse
v1 = view%device%panels(1)
tx = (m(1) - v0%area(1)) / (v0%area(2) - v0%area(1))
ty = (v0%area(4) - m(2)) / (v0%area(4) - v0%area(3))
want(1:2) = about(real(v0%x, real64), tx, STEP)
want(3:4) = 10.0_real64**about(log10(real(v0%y, real64)), ty, STEP)
ok(6) = near(real([v1%x, v1%y], real64), want) .and. v1%ylog
if (.not. ok(6)) write(error_unit, '(A,4ES24.16,/,A,4ES24.16)') 'log zoom: ', v1%x, v1%y, 'want: ', want

! 8. bounds: the log figure zoomed out 40 steps, then boxed 12 times by 4 pixels
v0 = view%device%panels(1)
p = screen(v0, 0.9_real64, 0.5_real64)
call test_mouse_move(p(1), p(2))
call frames(2_int32)
do k = 1_int32, 40_int32
   call test_wheel(-1.0_real64)
   call frames(2_int32)
enddo
do k = 1_int32, 12_int32
   v0 = view%device%panels(1)
   p = screen(v0, 0.5_real64, 0.5_real64)
   call test_mouse_move(p(1), p(2))
   call test_next_frame()
   call test_next_frame()
   call test_mouse_button(.true., 'right')
   call test_next_frame()
   call test_mouse_move(p(1) + 4.0_real64, p(2) + 4.0_real64)
   call test_next_frame()
   call test_mouse_button(.false., 'right')
   call frames(4_int32)
enddo
v1 = view%device%panels(1)
ok(9) = all(abs(v1%x) < huge(1.0_R8P)) .and. all(abs(v1%y) < huge(1.0_R8P)) .and. all(v1%y > 0.0_R8P) .and. &
        v1%x(2) /= v1%x(1) .and. v1%y(2) /= v1%y(1)
if (.not. ok(9)) write(error_unit, '(A,4ES22.14)') 'bounds: ', v1%x, v1%y

! 7. not interactive: the wheel changes nothing
live = .false.
v0 = view%device%panels(1)
call test_wheel(1.0_real64)
call frames(3_int32)
v1 = view%device%panels(1)
ok(8) = all(v1%x == v0%x) .and. all(v1%y == v0%y)
call view%release()
call app%destroy()
open(newunit=k, file='figure_test_foresight_zoom.lin.svg')
close(k, status='delete')
open(newunit=k, file='figure_test_foresight_zoom.log.svg')
close(k, status='delete')

do k = 1_int32, NC
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine frames(n)
   !< `n` frames: the figure in a window at the display's top left.
   integer(int32), intent(in) :: n !< Frames.
   integer(int32)             :: j !< Frame.

   do j = 1_int32, n
      if (.not. app%next_frame()) error stop 'figure_test_foresight_zoom: next_frame returned false'
      call ig_set_next_window(0.0_real64, 0.0_real64, 800.0_real64, 600.0_real64, always=.true.)
      if (ig_begin('zoom', flags=ImGuiWindowFlags_NoDecoration)) then
         if (log_axis) then
            call view%draw('fig', lgy%figure, interactive=live)
         else
            call view%draw('fig', lin%figure, interactive=live)
         endif
         if (j == n .and. probe(1) >= 0.0_real64) call test_drawn_extent(probe, e(1), e(2), e(3), e(4), found)
      endif
      call ig_end()
   enddo
   endsubroutine frames

   function screen(v, fx, fy) result(s)
   !< The screen point at the fractions `fx` of the plot area's width (from its left) and `fy` of its height (from its
   !< top).
   type(axes_view), intent(in) :: v      !< The panel.
   real(real64),    intent(in) :: fx, fy !< Fractions.
   real(real64)                :: s(2)   !< Point [screen pixels].

   s(1) = view%event%origin(1) + v%area(1) + fx * (v%area(2) - v%area(1))
   s(2) = view%event%origin(2) + v%area(3) + fy * (v%area(4) - v%area(3))
   endfunction screen

   pure function about(r, t, f) result(z)
   !< The range `r` multiplied by `f` about its fraction t.
   real(real64), intent(in) :: r(2) !< Range.
   real(real64), intent(in) :: t    !< Fixed point [fraction from the start].
   real(real64), intent(in) :: f    !< Factor.
   real(real64)             :: z(2) !< New range.
   real(real64)             :: c    !< Fixed point.

   c = r(1) + t * (r(2) - r(1))
   z = c + (r - c) * f
   endfunction about

   pure function near(a, b) result(is)
   !< Whether the ranges are equal to TOL relative (to the larger end).
   real(real64), intent(in) :: a(4), b(4) !< Ranges: x then y.
   logical                  :: is         !< Near.

   is = all(abs(a(1:2) - b(1:2)) <= TOL * maxval(abs(b(1:2)))) .and. &
        all(abs(a(3:4) - b(3:4)) <= TOL * maxval(abs(b(3:4))))
   endfunction near
endprogram figure_test_foresight_zoom
