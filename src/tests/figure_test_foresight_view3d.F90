!< figure_test_foresight_view3d, a foresight 3-D view turned and scaled by the mouse (szaghi/figure#17 2.3).
program figure_test_foresight_view3d
!< figure_test_foresight_view3d, a foresight 3-D view turned and scaled by the mouse (szaghi/figure#17 2.3).
!<
!< A pm3d surface (`set view 60, 30`) in a `foresight_view`, headless, driven by figure_testing's input:
!<
!< 1. a left drag of (60, 30) pixels sets the view by gnuplot's rule (mouse.c): rot_x = 60 + 180 * 30 / H, rot_z =
!<    30 + 360 * 60 / W, rounded to whole degrees (W x H the area), exactly; the figure laid out again;
!< 2. a drag far down clamps rot_x at 180; a drag left past 0 wraps rot_z into 0 to 360;
!< 3. a wheel step away from the user scales the view by 1 / 0.8;
!< 4. a double click restores the figure's view (60, 30, scale 1).
!< The time of the last layout is printed.
! oracle: drag wheel
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit, error_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_foresight, only : foresight_view
use figure_testing, only : test_drag, test_mouse_button, test_mouse_move, test_next_frame, test_wheel
use foresight, only : I4P, R8P, script_object, axes_view

implicit none
integer(int32), parameter     :: NC = 5_int32 !< Checks.
type(app_object)              :: app     !< Application.
type(script_object)           :: sc      !< The figure's script.
type(foresight_view)          :: view    !< The view.
character(len=:), allocatable :: iomsg   !< A script's message.
integer(I4P)                  :: iostat  !< A script's status.
real(real64)                  :: p(2)    !< A point [screen pixels].
real(real64)                  :: rx, rz  !< Expected angles [deg].
integer(int32)                :: l0      !< Layouts before a step.
integer(int32)                :: k       !< Check.
logical                       :: ok(NC)  !< Per check.

ok = .false.
call sc%init('figure_test_foresight_view3d.svg')
call sc%run_text('set view 60, 30; set isosamples 30; set xrange [-1:1]; set yrange [-1:1]'//new_line('a')// &
                 'splot x**2 - y**2 w pm3d t "saddle"', iostat, iomsg)
if (iostat /= 0_I4P) then
   write(error_unit, '(2A)') 'script: ', iomsg
   error stop 1
endif
sc%figure%width = 600.0_R8P
sc%figure%height = 450.0_R8P
call app%init_headless(800_int32, 600_int32)
call frames(3_int32)
ok(1) = view%device%npanels == 1_I4P
if (ok(1)) ok(1) = view%device%panels(1)%three_d
p = view%event%origin + 0.5_real64 * view%event%size

! 1. a drag of (60, 30)
l0 = view%renders
call test_drag(p(1), p(2), p(1) + 60.0_real64, p(2) + 30.0_real64)
call frames(6_int32)
rx = real(floor(0.5_real64 + mod(60.0_real64 + 180.0_real64 * 30.0_real64 / view%event%size(2), 360.0_real64)), &
          real64)
rz = real(floor(0.5_real64 + mod(30.0_real64 + 360.0_real64 * 60.0_real64 / view%event%size(1), 360.0_real64)), &
          real64)
ok(2) = real(sc%figure%panels(1)%view3d%rot_x, real64) == rx .and. &
        real(sc%figure%panels(1)%view3d%rot_z, real64) == rz .and. view%renders > l0
if (.not. ok(2)) write(error_unit, '(A,4F10.3)') 'turn: ', sc%figure%panels(1)%view3d%rot_x, &
                                                 sc%figure%panels(1)%view3d%rot_z, rx, rz

! 2. far down: rot_x at 180; left by more than the angle: rot_z wrapped
rx = real(sc%figure%panels(1)%view3d%rot_x, real64)
rz = real(sc%figure%panels(1)%view3d%rot_z, real64)
! (pressed 40 pixels away from the first press: two presses in place would be a double click)
call test_drag(p(1) + 40.0_real64, p(2) - 40.0_real64, p(1) + 40.0_real64 - 0.5_real64 * view%event%size(1), &
               p(2) - 40.0_real64 + 0.9_real64 * view%event%size(2))
call frames(6_int32)
ok(3) = real(sc%figure%panels(1)%view3d%rot_x, real64) == 180.0_real64 .and. &
        sc%figure%panels(1)%view3d%rot_z >= 0.0_R8P .and. sc%figure%panels(1)%view3d%rot_z < 360.0_R8P .and. &
        abs(real(sc%figure%panels(1)%view3d%rot_z, real64) - modulo(rz - 180.0_real64, 360.0_real64)) <= 1.0_real64
if (.not. ok(3)) write(error_unit, '(A,3F10.3)') 'clamp: ', sc%figure%panels(1)%view3d%rot_x, &
                                                 sc%figure%panels(1)%view3d%rot_z, rz

! 3. a wheel step: the view's scale by 1 / 0.8
call test_mouse_move(p(1), p(2))
call frames(3_int32)
call test_wheel(1.0_real64)
call frames(3_int32)
ok(4) = abs(sc%figure%panels(1)%view3d%scale - 1.25_R8P) <= 1.0e-12_R8P
if (.not. ok(4)) write(error_unit, '(A,F12.8)') 'scale: ', sc%figure%panels(1)%view3d%scale

! 4. a double click: the figure's view
call test_next_frame()
call test_mouse_button(.true.)
call test_next_frame()
call test_mouse_button(.false.)
call test_next_frame()
call test_mouse_button(.true.)
call test_next_frame()
call test_mouse_button(.false.)
call frames(8_int32)
ok(5) = sc%figure%panels(1)%view3d%rot_x == 60.0_R8P .and. sc%figure%panels(1)%view3d%rot_z == 30.0_R8P .and. &
        sc%figure%panels(1)%view3d%scale == 1.0_R8P
write(output_unit, '(A,F0.2,A)') 'laid out again in ', 1.0e3_real64 * view%render_seconds, ' ms'
call view%release()
call app%destroy()
open(newunit=k, file='figure_test_foresight_view3d.svg')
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
      if (.not. app%next_frame()) error stop 'figure_test_foresight_view3d: next_frame returned false'
      call ig_set_next_window(0.0_real64, 0.0_real64, 800.0_real64, 600.0_real64, always=.true.)
      if (ig_begin('view3d', flags=ImGuiWindowFlags_NoDecoration)) call view%draw('fig', sc%figure)
      call ig_end()
   enddo
   endsubroutine frames
endprogram figure_test_foresight_view3d
