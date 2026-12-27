!< figure_test_gizmo_cube, the Fortran view cube (`v%view_cube` on the Fortran path), recorded where it equalled ImGuizmo.
program figure_test_gizmo_cube
!< figure_test_gizmo_cube, the Fortran view cube (`v%view_cube` on the Fortran path), recorded where it equalled ImGuizmo.
!<
!< szaghi/figure#15 P14, P27 (K12). A 400 x 400 view of a cube with its view cube, driven by scripted input through
!< FIGURE's API on the Fortran path (`v%view_cube`: figure_gizmo, on `v`), the camera set again before each case,
!< checked against the values recorded from B where it equalled ImGuizmo's `ViewManipulate` (native/figure_view3d.cpp,
!< driven by the same input at the same frames; figure_test_expect). The cases (the cube top-right, 96 pixels, unless
!< said):
!<
!< 1. a click at the cube's centre, the eye at azimuth 10, elevation 5: the camera turned to the +x face over 40 frames;
!< 2. a click near the cube's top front edge (an edge or a corner of the cube), the eye at azimuth 35, elevation 30;
!< 3. a click on the top face, the eye at elevation 75 (the up vector chosen from the camera's right);
!< 4. a drag on the cube: the camera orbits, clamped at the poles;
!< 5. the cube bottom-left, 120 pixels: a click on it;
!< 6. the pointer across the cube without a press (its faces lit), then a drag on the view beside it (the view orbits).
!<
!< Checked on every frame: the camera (target, distance, azimuth, elevation; within 1e-9, as the compilers' last bits
!< and an ease's tail differ: nvfortran ends an ease at 0 where gfortran leaves 6.8e-38) and whether the frame turned
!< it by more than 1e-9 degrees; the picture of frame 8 of each case (the cube lit or turning) at |d| <= 2, no pixel failing. Not against the
!< recording: the input turned the camera, and (but in case 6) the cube turned it on some frame.
!<
!< The pictures are `figure_test_gizmo_cube.*.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_item_rect, ig_set_next_window, view3d_object, &
                   ImGuiWindowFlags_NoDecoration
use figure_testing, only : test_capture, test_mouse_button, test_mouse_move
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 480_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 6_int32    !< Cases.
integer(int32), parameter :: NF = 60_int32      !< Frames per case.
integer(int32), parameter :: NSTATE = 7_int32   !< Values per frame: target, distance, azimuth, elevation, turned.
integer(int32), parameter :: SHOT = 8_int32     !< Frame pictured.
real(real64),   parameter :: TOL = 1.0e-9_real64 !< The camera's tolerance (compilers' last bits, the eases' tails).
real(real64),   parameter :: TURN_MIN = 1.0e-9_real64 !< A turn [degrees] (an ease's tail of 1e-38 is none).
real(real64),   parameter :: VIEW_SIDE = 400.0_real64 !< The view's side [pixels].
real(real64),   parameter :: AZ(NCASE) = [10.0_real64, 35.0_real64, 20.0_real64, 30.0_real64, 10.0_real64, &
                                          30.0_real64] !< The cases' azimuths [degrees].
real(real64),   parameter :: EL(NCASE) = [5.0_real64, 30.0_real64, 75.0_real64, 20.0_real64, 5.0_real64, &
                                          20.0_real64] !< ... elevations.
type(app_object)          :: app                !< Application.
type(view3d_object)       :: v                  !< The view.
real(real64)              :: cube_xyz(3, 8)     !< Cube's vertices.
integer(int32)            :: cube_quads(4, 6)   !< Cube's faces.
real(real64)              :: state(NSTATE, NF)  !< Per frame.
real(real64)              :: view0(2)           !< The view's top-left corner [pixels].
real(real64)              :: cc(2)              !< The cube's centre [pixels].
logical                   :: test_passed(NCASE) !< Per-case outcome.
integer(int32)            :: c, f, i, mesh, st  !< Case, frame, counter, mesh, status.

cube_xyz = reshape([-1, -1, -1,  1, -1, -1,  1, 1, -1,  -1, 1, -1, &
                    -1, -1,  1,  1, -1,  1,  1, 1,  1,  -1, 1,  1], [3, 8]) * 1.0_real64
cube_quads = reshape([1, 2, 3, 4,  5, 6, 7, 8,  1, 2, 6, 5,  2, 3, 7, 6,  3, 4, 8, 7,  4, 1, 5, 8], [4, 6])
! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_gizmo_cube_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
call v%init(lighting=.false., background=[0.1_real64, 0.1_real64, 0.1_real64])
mesh = v%quads(cube_xyz, cube_quads, color=[0.8_real64, 0.6_real64, 0.2_real64], edges=.true.)
test_passed = .true.
do c = 1_int32, NCASE
   state = 0.0_real64
   call v%set_camera(target=[0.1_real64, -0.2_real64, 0.3_real64], distance=7.5_real64, azimuth=AZ(c), elevation=EL(c))
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_gizmo_cube: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('cube', flags=ImGuiWindowFlags_NoDecoration)) call draw(c, f)
      call ig_end()
      if (f == SHOT) call test_capture(picture(c), st)
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_gizmo_cube: next_frame returned false headless'
   enddo
   do f = 1_int32, NF
      call expect('f' // itoa(f) // ' case ' // itoa(c) // ' camera', state(:, f), tol=TOL)
   enddo
   if (all(state(5:6, NF) == state(5:6, 1))) then ! the input turned the camera (no test for nothing)
      write(output_unit, '(A,I0,A)') 'case ', c, ': the camera did not turn'
      test_passed(c) = .false.
   endif
   if (c /= NCASE .and. all(state(7, :) == 0.0_real64)) then
      write(output_unit, '(A,I0,A)') 'case ', c, ': the cube turned nothing'
      test_passed(c) = .false.
   endif
   call expect_capture('case ' // itoa(c) // ' picture', picture(c))
enddo
call v%destroy()
call app%destroy()
call expect_done()

write(output_unit, '(A,*(L2))') 'figure_test_gizmo_cube checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine draw(k, fr)
   !< The view and its cube on a frame, and the state they leave.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: x0, y0, x1, y1, t(3), d, a, e !< The view's rectangle, the camera.
   real(real64)               :: az0, el0   !< The camera before the cube.
   logical                    :: turned     !< The cube turned the camera.

   call v%draw('view', VIEW_SIDE, VIEW_SIDE)
   call ig_item_rect(x0, y0, x1, y1)
   view0 = [x0, y0]
   call v%get_camera(target=t, distance=d, azimuth=az0, elevation=el0)
   if (k == 5_int32) then
      call v%view_cube(size=120.0_real64, corner='bottom-left')
   else
      call v%view_cube()
   endif
   call v%get_camera(target=t, distance=d, azimuth=a, elevation=e) ! turned: seen from the camera (at a pole a turn of
   turned = abs(a - az0) > TURN_MIN .or. abs(e - el0) > TURN_MIN    ! the up vector may leave both as they were)
   state(:, fr) = [t, d, a, e, merge(1.0_real64, 0.0_real64, turned)]
   if (k == 5_int32) then
      cc = [view0(1) + 60.0_real64, view0(2) + VIEW_SIDE - 60.0_real64]
   else
      cc = [view0(1) + VIEW_SIDE - 48.0_real64, view0(2) + 48.0_real64]
   endif
   endsubroutine draw

   subroutine pointer(k, fr)
   !< The input after frame fr.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: p(2)  !< The pixel pressed.

   p = cc
   if (k == 2_int32) p = cc + [-20.0_real64, -12.0_real64]
   if (k == 3_int32) p = cc + [0.0_real64, -14.0_real64]
   select case (k)
   case (4_int32) ! a drag on the cube
      select case (fr)
      case (2_int32)
         call test_mouse_move(p(1), p(2))
      case (4_int32)
         call test_mouse_button(.true.)
      case (6_int32:20_int32)
         call test_mouse_move(p(1) + 3.0_real64 * real(fr - 5_int32, real64), p(2) + 4.0_real64 * real(fr - 5_int32, real64))
      case (22_int32)
         call test_mouse_button(.false.)
      endselect
   case (6_int32) ! hover across the cube, then a drag on the view
      select case (fr)
      case (2_int32:16_int32)
         call test_mouse_move(cc(1) - 45.0_real64 + 6.0_real64 * real(fr - 2_int32, real64), cc(2) - 20.0_real64 + &
                              3.0_real64 * real(fr - 2_int32, real64))
      case (18_int32)
         call test_mouse_move(view0(1) + 100.0_real64, view0(2) + 300.0_real64)
      case (20_int32)
         call test_mouse_button(.true.)
      case (22_int32:30_int32)
         call test_mouse_move(view0(1) + 100.0_real64 + 5.0_real64 * real(fr - 21_int32, real64), view0(2) + 300.0_real64)
      case (32_int32)
         call test_mouse_button(.false.)
      endselect
   case default ! a click
      select case (fr)
      case (2_int32)
         call test_mouse_move(p(1), p(2))
      case (4_int32)
         call test_mouse_button(.true.)
      case (5_int32)
         call test_mouse_button(.false.)
      case (8_int32)
         call test_mouse_move(-100.0_real64, -100.0_real64)
      endselect
   endselect
   endsubroutine pointer

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.

   name = 'figure_test_gizmo_cube.' // itoa(k) // '.' // itoa(SHOT) // '.fortran.png.tmp'
   endfunction picture

   pure function itoa(n) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: n   !< Integer.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') n
   s = trim(buf)
   endfunction itoa
endprogram figure_test_gizmo_cube
