!< figure_test_gizmo_manipulate, the Fortran gizmos (`v%gizmo` on the Fortran path), recorded where they equalled ImGuizmo.
program figure_test_gizmo_manipulate
!< figure_test_gizmo_manipulate, the Fortran gizmos (`v%gizmo` on the Fortran path), recorded where they equalled ImGuizmo.
!<
!< szaghi/figure#15 P14, P27 (K12). A 400 x 400 view of a cube (eye at azimuth 30, elevation 20, 8 units from the
!< origin), and a gizmo moving a matrix at the origin through FIGURE's API on the Fortran path (`v%gizmo`: figure_gizmo,
!< on `v`), driven by scripted input, the camera and the matrix set again before each case; checked against the values
!< recorded from B where it equalled ImGuizmo's `Manipulate` (native/figure_view3d.cpp, driven by the same input at the
!< same frames; figure_test_expect). The cases:
!<
!< 1. translate, world: the x arrow dragged; 2. the same with a snap of 0.25; 3. translate, local, the matrix turned
!< 30 degrees about z: its own x arrow dragged; 4. translate on the screen's plane (the centre); 5. rotate, world: the
!< z ring dragged; 6. rotate, local, snap 15 degrees, the matrix turned: its z ring; 7. scale: the x handle dragged;
!< 8. scale, uniform (the centre), snap 0.5; 9. the pointer over the handles without a press, then a drag beside the
!< gizmo (the view orbits, the matrix stays).
!<
!< Checked on every frame: the matrix, whether the frame reported a move, the camera (azimuth, elevation, distance),
!< within 1e-5 (the matrix is single precision: ifx's sine and cosine differ from gfortran's in the last bit, a rotation
!< drifting by one unit of 6e-8; a move or a camera changed by a step is far beyond it); the picture of frame 12 of each case (the handle dragged) at |d| <= 2, no pixel failing. Not against the
!< recording: the input moved the matrix (cases 1-8), the view orbited (case 9). The handles' pixels come from the
!< view's matrices: the gizmo's axes are 80 pixels long seen across (a fifth of the view's side).
!<
!< The pictures are `figure_test_gizmo_manipulate.*.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_item_rect, ig_set_next_window, view3d_object, &
                   ImGuiWindowFlags_NoDecoration
use figure_testing, only : test_capture, test_mouse_button, test_mouse_move
use figure_test_expect, only : expect, expect_done
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 480_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 9_int32    !< Cases.
integer(int32), parameter :: NF = 26_int32      !< Frames per case.
integer(int32), parameter :: NSTATE = 20_int32  !< Values per frame: the matrix, moved, azimuth, elevation, distance.
real(real64),   parameter :: TOL = 1.0e-5_real64 !< The state's tolerance (single precision's last bits by compiler).
integer(int32), parameter :: SHOT = 12_int32    !< Frame pictured.
real(real64),   parameter :: SIDE = 400.0_real64 !< The view's side [pixels].
real(real64),   parameter :: DIST = 8.0_real64  !< The camera's distance.
real(real64),   parameter :: PI = acos(-1.0_real64) !< Pi.
type(app_object)          :: app                !< Application.
type(view3d_object)       :: v                  !< The view.
real(real64)              :: cube_xyz(3, 8)     !< Cube's vertices.
integer(int32)            :: cube_quads(4, 6)   !< Cube's faces.
real(real64)              :: m(4, 4)            !< The gizmo's matrix.
real(real64)              :: state(NSTATE, NF)  !< Per frame.
real(real64)              :: view0(2)           !< The view's top-left corner [pixels].
real(real64)              :: vm(4, 4), pm(4, 4) !< The view's matrices.
real(real64)              :: sf                 !< The gizmo's axis length [world units].
real(real64)              :: target(2)          !< The case's handle [pixels].
logical                   :: test_passed(NCASE) !< Per-case outcome.
integer(int32)            :: c, f, i, mesh, st  !< Case, frame, counter, mesh, status.

cube_xyz = reshape([-1, -1, -1,  1, -1, -1,  1, 1, -1,  -1, 1, -1, &
                    -1, -1,  1,  1, -1,  1,  1, 1,  1,  -1, 1,  1], [3, 8]) * 1.0_real64
cube_quads = reshape([1, 2, 3, 4,  5, 6, 7, 8,  1, 2, 6, 5,  2, 3, 7, 6,  3, 4, 8, 7,  4, 1, 5, 8], [4, 6])
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
call v%init(lighting=.false., background=[0.1_real64, 0.1_real64, 0.1_real64])
mesh = v%quads(cube_xyz, cube_quads, color=[0.8_real64, 0.6_real64, 0.2_real64], edges=.true.)
sf = 80.0_real64 * 2.0_real64 * DIST * tan(15.0_real64 * PI / 180.0_real64) / SIDE ! 80 pixels across, at the target
test_passed = .true.
do c = 1_int32, NCASE
   state = 0.0_real64
   call v%set_camera(target=[0.0_real64, 0.0_real64, 0.0_real64], distance=DIST, azimuth=30.0_real64, &
                     elevation=20.0_real64)
   m = start_matrix(c)
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_gizmo_manipulate: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('gizmo', flags=ImGuiWindowFlags_NoDecoration)) call draw(c, f)
      call ig_end()
      if (f == SHOT) call test_capture(picture(c), st)
      if (f == 1_int32) then
         call v%view_matrix(vm)
         call v%projection_matrix(pm)
         target = handle(c)
      endif
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_gizmo_manipulate: next_frame returned false headless'
   enddo
   do f = 1_int32, NF
      call expect('f' // itoa(f) // ' case ' // itoa(c) // ' state', state(:, f), tol=TOL)
   enddo
   if (c < NCASE .and. all(state(1:16, NF) == state(1:16, 1))) then ! the input moved the matrix
      write(output_unit, '(A,I0,A)') 'case ', c, ': the input moved nothing'
      test_passed(c) = .false.
   endif
   if (c == NCASE .and. state(18, NF) == state(18, 1)) then ! the view orbited
      write(output_unit, '(A,I0,A)') 'case ', c, ': the view did not orbit'
      test_passed(c) = .false.
   endif
   call expect_capture('case ' // itoa(c) // ' picture', picture(c))
enddo
call v%destroy()
call app%destroy()
call expect_done()

write(output_unit, '(A,*(L2))') 'figure_test_gizmo_manipulate checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine draw(k, fr)
   !< The view and the case's gizmo on a frame, and the state they leave.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: x0, y0, x1, y1, az, el, d, t3(3) !< The view's rectangle, the camera.
   logical                    :: changed     !< Moved.

   call v%draw('view', SIDE, SIDE)
   call ig_item_rect(x0, y0, x1, y1)
   view0 = [x0, y0]
   select case (k)
   case (2_int32)
      changed = v%gizmo('g', m, mode='translate', snap=0.25_real64)
   case (3_int32)
      changed = v%gizmo('g', m, mode='translate', space='local')
   case (5_int32)
      changed = v%gizmo('g', m, mode='rotate')
   case (6_int32)
      changed = v%gizmo('g', m, mode='rotate', space='local', snap=15.0_real64)
   case (7_int32)
      changed = v%gizmo('g', m, mode='scale')
   case (8_int32)
      changed = v%gizmo('g', m, mode='scale', snap=0.5_real64)
   case default
      changed = v%gizmo('g', m, mode='translate')
   endselect
   call v%get_camera(target=t3, distance=d, azimuth=az, elevation=el)
   state(1:16, fr) = reshape(m, [16])
   state(17, fr) = merge(1.0_real64, 0.0_real64, changed)
   state(18:20, fr) = [az, el, d]
   endsubroutine draw

   function start_matrix(k) result(a)
   !< The case's matrix at its start: the identity, turned 30 degrees about z for the local cases.
   integer(int32), intent(in) :: k      !< Case.
   real(real64)               :: a(4, 4) !< Matrix.
   real(real64)               :: t      !< Angle.
   integer(int32)             :: j      !< Counter.

   a = 0.0_real64
   do j = 1_int32, 4_int32
      a(j, j) = 1.0_real64
   enddo
   if (k == 3_int32 .or. k == 6_int32) then
      t = 30.0_real64 * PI / 180.0_real64
      a(1:2, 1) = [cos(t), sin(t)]
      a(1:2, 2) = [-sin(t), cos(t)]
   endif
   endfunction start_matrix

   function pixel(p) result(q)
   !< A world point's pixel in the view.
   real(real64), intent(in) :: p(3)   !< Point.
   real(real64)             :: q(2)   !< Pixel.
   real(real64)             :: e(4), cl(4) !< Eye and clip coordinates.

   e = matmul(vm, [p, 1.0_real64])
   cl = matmul(pm, e)
   q(1) = view0(1) + (cl(1) / cl(4) * 0.5_real64 + 0.5_real64) * SIDE
   q(2) = view0(2) + (1.0_real64 - (cl(2) / cl(4) * 0.5_real64 + 0.5_real64)) * SIDE
   endfunction pixel

   function handle(k) result(q)
   !< The pixel the case presses: an axis's middle, a ring's point facing the eye, or the centre.
   integer(int32), intent(in) :: k    !< Case.
   real(real64)               :: q(2) !< Pixel.
   real(real64)               :: t    !< Angle.

   select case (k)
   case (1_int32, 2_int32, 7_int32)
      q = pixel([0.55_real64 * sf, 0.0_real64, 0.0_real64])
   case (3_int32)
      t = 30.0_real64 * PI / 180.0_real64
      q = pixel([0.55_real64 * sf * cos(t), 0.55_real64 * sf * sin(t), 0.0_real64])
   case (5_int32, 6_int32) ! the z ring toward the eye (azimuth 30)
      t = 30.0_real64 * PI / 180.0_real64
      q = pixel([1.2_real64 * sf * cos(t), 1.2_real64 * sf * sin(t), 0.0_real64])
   case (9_int32)
      q = pixel([0.55_real64 * sf, 0.0_real64, 0.0_real64])
   case default
      q = pixel([0.0_real64, 0.0_real64, 0.0_real64])
   endselect
   endfunction handle

   subroutine pointer(k, fr)
   !< The input after frame fr.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: dx, dy !< The drag's step [pixels].

   dx = 9.0_real64
   dy = -4.0_real64
   if (k == 5_int32 .or. k == 6_int32) dy = 9.0_real64
   if (k == NCASE) then ! hover only, then a drag beside the gizmo
      select case (fr)
      case (2_int32:8_int32)
         call test_mouse_move(target(1) + 3.0_real64 * real(fr - 5_int32, real64), target(2) + 2.0_real64)
      case (10_int32)
         call test_mouse_move(view0(1) + 40.0_real64, view0(2) + 360.0_real64)
      case (12_int32)
         call test_mouse_button(.true.)
      case (14_int32:18_int32)
         call test_mouse_move(view0(1) + 40.0_real64 + 6.0_real64 * real(fr - 13_int32, real64), view0(2) + 360.0_real64)
      case (20_int32)
         call test_mouse_button(.false.)
      endselect
      return
   endif
   select case (fr)
   case (2_int32)
      call test_mouse_move(target(1), target(2))
   case (4_int32)
      call test_mouse_button(.true.)
   case (6_int32:15_int32)
      call test_mouse_move(target(1) + dx * real(fr - 5_int32, real64), target(2) + dy * real(fr - 5_int32, real64))
   case (18_int32)
      call test_mouse_button(.false.)
   case (21_int32)
      call test_mouse_move(target(1) - 30.0_real64, target(2) + 25.0_real64)
   endselect
   endsubroutine pointer

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.

   name = 'figure_test_gizmo_manipulate.' // itoa(k) // '.' // itoa(SHOT) // '.fortran.png.tmp'
   endfunction picture

   pure function itoa(n) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: n   !< Integer.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') n
   s = trim(buf)
   endfunction itoa
endprogram figure_test_gizmo_manipulate
