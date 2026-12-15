!< figure_test_view3d_paths, the Fortran path's 3-D view (figure_view3d_native), checked against recorded values.
program figure_test_view3d_paths
!< figure_test_view3d_paths, the Fortran path's 3-D view (figure_view3d_native), checked against recorded values.
!<
!< szaghi/figure#15 G3 (step 05) and P27 (K12). Once a side-by-side test of the Fortran view against the native layer's
!< (native/figure_view3d.cpp, the same scenes, calls and synthetic input, to the bit); since K12 the Fortran view runs
!< alone and its values are checked against those recorded from it where it equalled the C++ (figure_test_expect,
!< src/tests/data/sbs). One headless program runs the scenes in a window, 40 idle frames after each run; each run
!< twice, as the side-by-side test ran the native view and then the Fortran one (the views' textures' ids, which the
!< draw data hold, as they were), the second checked. Checked on every frame (labels `f<frame> run <run> ...`): the
!< statuses, the render's count, size and resolution (`fig_view3d_info`), the caches' bytes (`fig_view3d_cache`), the
!< camera, the widget's rectangle, the hovered and clicked picks and 24 picks across the widget (`fig_view3d_pick`:
!< hit, mesh, element; the points' and the matrices' bits as digests), the rendered image (`fig_view3d_image`'s RGBA,
!< a digest of its bytes; the last frame's of each run a picture); the frame's draw data after its Render
!< (`expect_drawdata`). The runs:
!<
!< 1. every mesh kind (triangles with node scalars and a NaN, quads with cell scalars, flat and edged, a structured
!<    surface with node scalars and grid lines, a polyline with node scalars, segments with cell scalars), lighting
!<    on, one thread, the style's background; per frame: the camera set, orbit, pan, zoom, the six standard views, fit,
!<    one and two clipping planes, unclip, a mesh hidden and shown, a range set and automatic again, a colormap
!<    changed, the surface's data changed in place (`changed`), a mesh removed, the view's size from the region;
!< 2. the same on 4 threads (the blocks of rows and their bins: the cache bytes), its own background, then 34 draws
!<    without a render: the caches freed at the 30th;
!< 3. lighting off, 3 threads: the mouse (hover, a left drag orbiting at half resolution, held still, released; a
!<    click; right, middle and shift-left drags panning; the wheel; a double click fitting);
!< 4. the same input without fast moves (always full resolution);
!< 5. the overlay (`fig_view3d_overlay`): the view cube's rectangle, the pointer over it (the view takes no mouse), an
!<    overlay frame, a turn by the cube (the next draw a move);
!< 6. the refusals: statuses and messages of every argument check, and of a view not initialized;
!< 7. a large scene (a surface of 300 x 300 nodes), orbited over 12 frames on 4 threads (the bins of many blocks) and on
!<    1: the last images equal, the last a picture, and the render times printed.
use, intrinsic :: iso_c_binding, only : c_double, c_int, c_loc, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_item_rect, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration, FIG_OK
use figure_testing, only : test_key, test_mouse_button, test_mouse_move, test_wheel
use figure_core_render, only : core_render_frame
use figure_render, only : render_frame
use figure_test_expect, only : expect, expect_done, expect_drawdata, expect_picture, expect_skip, LIBM_RECORDED
use figure_view3d_native, only : f_create => fig_view3d_create, f_destroy => fig_view3d_destroy, &
                                 f_mesh => fig_view3d_mesh, f_scalar => fig_view3d_scalar, f_style => fig_view3d_style, &
                                 f_remove => fig_view3d_remove, f_changed => fig_view3d_changed, &
                                 f_camera => fig_view3d_camera, f_fit => fig_view3d_fit, f_standard => fig_view3d_standard, &
                                 f_move => fig_view3d_move, f_clip => fig_view3d_clip, f_unclip => fig_view3d_unclip, &
                                 f_draw => fig_view3d_draw, f_pick => fig_view3d_pick, f_image => fig_view3d_image, &
                                 f_info => fig_view3d_info, f_cache => fig_view3d_cache, f_matrices => fig_view3d_matrices, &
                                 f_widget => fig_view3d_widget, f_overlay => fig_view3d_overlay

implicit none
integer(int32), parameter :: W = 640_int32       !< Display width [pixels].
integer(int32), parameter :: H = 480_int32       !< Display height [pixels].
integer(int32), parameter :: NRUN = 5_int32      !< Runs with frames.
integer(int32), parameter :: NFMAX = 64_int32    !< Frames per side at most.
integer(int32), parameter :: NF(NRUN) = [26_int32, 40_int32, 64_int32, 64_int32, 16_int32] !< Frames per run.
integer(int32), parameter :: NPICK = 24_int32    !< Picks across the widget per frame.
real(real64),   parameter :: CAMERA_TOL = 1.0e-9_real64 !< The camera's tolerance where the math library is not the
                                                       !< recordings' (its values below 1000: a last bit 1e-13).
integer(int32), parameter :: NSTATE = 64_int32 + 6_int32 * NPICK !< Values per frame.
real(real64),   parameter :: VW = 360.0_real64   !< The view's width [pixels].
real(real64),   parameter :: VH = 260.0_real64   !< The view's height [pixels].
real(real64),   parameter :: PI = acos(-1.0_real64) !< Pi.
type(app_object)          :: app                 !< Application.
! the meshes' data (kept by address by both views: made again before each side)
integer(int32), parameter :: NLAT = 10_int32, NLON = 20_int32 !< The sphere's rings and meridians.
integer(int32), parameter :: SNI = 30_int32, SNJ = 16_int32   !< The surface's nodes.
integer(int32), parameter :: NHEL = 60_int32                  !< The helix's points.
real(real64),   target    :: sph_xyz(3, (NLAT + 1) * NLON)    !< Sphere's vertices.
integer(int32), target    :: sph_tri(3, 2 * NLAT * NLON)      !< ... triangles.
real(real64),   target    :: sph_s((NLAT + 1) * NLON)         !< ... node scalar.
real(real64),   target    :: cub_xyz(3, 8)                    !< Cube's vertices.
integer(int32), target    :: cub_q(4, 6)                      !< ... quads.
real(real64),   target    :: cub_s(6)                         !< ... cell scalar.
real(real64),   target    :: srf_xyz(3, SNI, SNJ)             !< Surface's nodes.
real(real64),   target    :: srf_s(SNI, SNJ)                  !< ... node scalar.
real(real64),   target    :: hel_xyz(3, NHEL)                 !< Helix's points.
real(real64),   target    :: hel_s(NHEL)                      !< ... node scalar.
real(real64),   target    :: seg_xyz(3, 12)                   !< Segments' points.
integer(int32), target    :: seg_c(2, 6)                      !< ... segments.
real(real64),   target    :: seg_s(6)                         !< ... cell scalar.
! a frame's state
integer(int64)            :: cur(NSTATE)                      !< State of the frame (bits).
type(render_frame)        :: drawn                            !< A frame's draw data.
integer(int32)            :: pending = 0_int32                !< The frame the next `next_frame` renders (0: none).
logical                   :: test_passed(NRUN + 2)            !< Per run, the refusals, the large scene.
integer(c_int)            :: hv                               !< The run's view.
integer(c_int)            :: mid(5)                           !< The run's meshes.
real(real64)              :: view0(2) = 0.0_real64            !< The view's corner [pixels] (frame 1).
integer(int32)            :: r, f, i, nfail, pass             !< Run, frame, counter, failures, pass.
logical                   :: checked = .false.                !< The pass checked.
integer(c_int)            :: st(40)                           !< The refusals' statuses.
character(len=128)        :: msg(40)                          !< ... messages.
integer(int32)            :: nc                               !< ... count.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
test_passed = .true.
do r = 1_int32, NRUN
   nfail = 0_int32
   do pass = 1_int32, 2_int32 ! the first pass where the native view ran (its textures' ids taken), the second checked
      checked = pass == 2_int32
      call make_data()
      call setup(r)
      do f = 1_int32, NF(r)
         call advance()
         call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
         if (ig_begin('view3d', flags=ImGuiWindowFlags_NoDecoration)) call frame(r, f)
         call ig_end()
         call input(r, f)
      enddo
      call test_key('shift', down=.false.) ! nothing held from a pass to the next
      call test_mouse_button(.false.)
      call test_mouse_button(.false., 'right')
      call test_mouse_button(.false., 'middle')
      call test_mouse_move(-100.0_real64, -100.0_real64)
      do i = 1_int32, 40_int32
         call advance()
      enddo
      call f_destroy(hv)
   enddo
   test_passed(r) = nfail == 0_int32
enddo
test_passed(NRUN + 1) = refusals()
test_passed(NRUN + 2) = large_scene()
call app%destroy()

write(output_unit, '(A,*(L2))') 'figure_test_view3d_paths direct checks:', test_passed
if (.not. all(test_passed)) error stop 'figure_test_view3d_paths: a direct check failed'
call expect_done()

contains
   ! ---- the scenes ---------------------------------------------------------------------------------------------------

   subroutine make_data()
   !< The meshes' arrays, as at the start of a side.
   integer(int32) :: i, j, k, a, b !< Counters, vertices.
   real(real64)   :: th, ph, t     !< Angles, parameter.

   do i = 0_int32, NLAT
      th = PI * real(i, real64) / real(NLAT, real64)
      do j = 0_int32, NLON - 1_int32
         ph = 2.0_real64 * PI * real(j, real64) / real(NLON, real64)
         k = i * NLON + j + 1_int32
         sph_xyz(:, k) = [cos(ph) * sin(th) - 2.0_real64, sin(ph) * sin(th), cos(th)]
         sph_s(k) = sph_xyz(3, k) + 0.3_real64 * sph_xyz(1, k)
      enddo
   enddo
   sph_s(5) = ieee_value(1.0_real64, ieee_quiet_nan)
   k = 0_int32
   do i = 0_int32, NLAT - 1_int32
      do j = 0_int32, NLON - 1_int32
         a = i * NLON + j + 1_int32
         b = i * NLON + mod(j + 1_int32, NLON) + 1_int32
         k = k + 1_int32
         sph_tri(:, k) = [a, b, b + NLON]
         k = k + 1_int32
         sph_tri(:, k) = [a, b + NLON, a + NLON]
      enddo
   enddo
   cub_xyz = reshape([-1, -1, -1,  1, -1, -1,  1, 1, -1,  -1, 1, -1, &
                      -1, -1,  1,  1, -1,  1,  1, 1,  1,  -1, 1,  1], [3, 8]) * 0.6_real64
   cub_xyz(1, :) = cub_xyz(1, :) + 1.5_real64
   cub_q = reshape([1, 2, 3, 4,  5, 6, 7, 8,  1, 2, 6, 5,  2, 3, 7, 6,  3, 4, 8, 7,  4, 1, 5, 8], [4, 6])
   cub_s = [1.0_real64, 2.0_real64, 3.0_real64, 4.0_real64, 5.0_real64, 6.0_real64]
   do j = 1_int32, SNJ
      do i = 1_int32, SNI
         srf_xyz(:, i, j) = [-3.0_real64 + 6.0_real64 * real(i - 1_int32, real64) / real(SNI - 1_int32, real64), &
                             -2.0_real64 + 4.0_real64 * real(j - 1_int32, real64) / real(SNJ - 1_int32, real64), 0.0_real64]
         srf_xyz(3, i, j) = -1.2_real64 + 0.3_real64 * sin(srf_xyz(1, i, j) * 1.7_real64) * cos(srf_xyz(2, i, j))
         srf_s(i, j) = srf_xyz(3, i, j) * srf_xyz(1, i, j)
      enddo
   enddo
   do i = 1_int32, NHEL
      t = 6.0_real64 * PI * real(i - 1_int32, real64) / real(NHEL - 1_int32, real64)
      hel_xyz(:, i) = [0.4_real64 * cos(t) + 1.5_real64, 0.4_real64 * sin(t), -1.0_real64 + t / (3.0_real64 * PI)]
      hel_s(i) = t
   enddo
   do i = 1_int32, 6_int32
      t = real(i, real64)
      seg_xyz(:, 2_int32 * i - 1_int32) = [-3.0_real64 + t * 0.8_real64, 2.3_real64, -1.0_real64]
      seg_xyz(:, 2_int32 * i) = [-3.0_real64 + t * 0.8_real64, 2.3_real64, 1.0_real64 - 0.2_real64 * t]
      seg_c(:, i) = [2_int32 * i - 1_int32, 2_int32 * i]
      seg_s(i) = t * t
   enddo
   endsubroutine make_data

   subroutine setup(run)
   !< A run's view, and its meshes.
   integer(int32), intent(in) :: run !< Run.
   real(c_double), target     :: bg(3), col(3), ecol(3) !< Colours.
   integer(c_int)             :: threads, fast, light, s !< Configuration, status.
   type(c_ptr)                :: pbg       !< Background or none.

   threads = 1_c_int
   fast = 1_c_int
   light = 1_c_int
   pbg = c_null_ptr
   bg = [0.15_c_double, 0.2_c_double, 0.25_c_double]
   select case (run)
   case (2_int32)
      threads = 4_c_int
      pbg = c_loc(bg)
   case (3_int32)
      threads = 3_c_int
      light = 0_c_int
   case (4_int32)
      fast = 0_c_int
   case (5_int32)
      threads = 2_c_int
      pbg = c_loc(bg)
   endselect
   s = f_create(threads, fast, light, pbg, hv)
   call check(s == FIG_OK, 'create')
   mid = 0_c_int
   s = f_mesh(hv, 0_c_int, c_loc(sph_xyz), size(sph_xyz, 2, c_long_long), c_loc(sph_tri), &
              size(sph_tri, 2, c_long_long), 0_c_int, 0_c_int, mid(1))
   s = f_scalar(hv, mid(1), c_loc(sph_s), size(sph_s, kind=c_long_long), 0_c_int)
   s = f_style(hv, mid(1), 'cool-warm', 9_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call check(s == FIG_OK, 'triangles')
   s = f_mesh(hv, 1_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, mid(2))
   s = f_scalar(hv, mid(2), c_loc(cub_s), 6_c_long_long, 1_c_int)
   ecol = [0.9_c_double, 0.9_c_double, 0.1_c_double]
   s = f_style(hv, mid(2), '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 1_c_int, c_loc(ecol), &
               1_c_int, -1_c_int)
   call check(s == FIG_OK, 'quads')
   s = f_mesh(hv, 2_c_int, c_loc(srf_xyz), int(SNI * SNJ, c_long_long), c_null_ptr, 0_c_long_long, SNI, SNJ, &
              mid(3))
   s = f_scalar(hv, mid(3), c_loc(srf_s), int(SNI * SNJ, c_long_long), 0_c_int)
   s = f_style(hv, mid(3), 'Viridis', 7_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call check(s == FIG_OK, 'surface')
   s = f_mesh(hv, 3_c_int, c_loc(hel_xyz), int(NHEL, c_long_long), c_null_ptr, 0_c_long_long, 0_c_int, 0_c_int, &
              mid(4))
   s = f_scalar(hv, mid(4), c_loc(hel_s), int(NHEL, c_long_long), 0_c_int)
   call check(s == FIG_OK, 'polyline')
   s = f_mesh(hv, 3_c_int, c_loc(seg_xyz), 12_c_long_long, c_loc(seg_c), 6_c_long_long, 0_c_int, 0_c_int, mid(5))
   s = f_scalar(hv, mid(5), c_loc(seg_s), 6_c_long_long, 1_c_int)
   col = [0.2_c_double, 0.9_c_double, 0.4_c_double]
   s = f_style(hv, mid(5), 'magma', 5_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_loc(col), -1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call check(s == FIG_OK, 'segments')
   endsubroutine setup

   subroutine frame(run, fr)
   !< A frame: the run's calls, the draw, the state checked.
   integer(int32), intent(in) :: run, fr !< Run, frame.
   real(c_double), target     :: n(3), p(3), t(3), d, a, e, fv, cube(4), col(3) !< Arguments.
   real(real64)               :: x0, y0, x1, y1, ww, hh !< The item's rectangle, the view's size.
   integer(c_int)             :: s, ds     !< Statuses.

   ww = VW
   hh = VH
   s = FIG_OK
   if (run <= 2_int32) then
      select case (fr)
      case (3_int32)
         t = [0.1_c_double, -0.2_c_double, 0.05_c_double]
         d = 7.0_c_double
         a = 25.0_c_double
         e = 35.0_c_double
         fv = 40.0_c_double
         s = f_camera(hv, 1_c_int, 31_c_int, t, d, a, e, fv)
      case (4_int32)
         s = f_move(hv, 200.0_c_double, -50.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double)
      case (5_int32)
         s = f_move(hv, 0.0_c_double, 0.0_c_double, 0.3_c_double, -0.2_c_double, 1.0_c_double)
      case (6_int32)
         s = f_move(hv, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 1.7_c_double)
      case (7_int32:12_int32)
         s = f_standard(hv, int(fr - 7_int32, c_int))
      case (13_int32)
         s = f_move(hv, -33.0_c_double, 12.0_c_double, 0.0_c_double, 0.0_c_double, 0.8_c_double)
         if (s == FIG_OK) s = f_fit(hv)
      case (14_int32)
         n = [1.0_c_double, 0.3_c_double, 0.0_c_double]
         p = [-0.5_c_double, 0.0_c_double, 0.0_c_double]
         s = f_clip(hv, n, p)
      case (15_int32)
         n = [0.0_c_double, -0.2_c_double, -1.0_c_double]
         p = [0.0_c_double, 0.0_c_double, 0.4_c_double]
         s = f_clip(hv, n, p)
      case (16_int32)
         s = f_unclip(hv)
         if (s == FIG_OK) s = f_style(hv, mid(1), '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, &
                                      -1_c_int, c_null_ptr, -1_c_int, 0_c_int)
      case (17_int32)
         s = f_style(hv, mid(1), '', 0_c_int, 1_c_int, -0.5_c_double, 0.5_c_double, c_null_ptr, -1_c_int, &
                     c_null_ptr, -1_c_int, 1_c_int)
      case (18_int32)
         s = f_style(hv, mid(3), 'inferno_r', 9_c_int, 1_c_int, -1.0_c_double, 2.0_c_double, c_null_ptr, 0_c_int, &
                     c_null_ptr, 1_c_int, -1_c_int)
      case (19_int32)
         s = f_style(hv, mid(1), '', 0_c_int, 2_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 0_c_int, &
                     c_null_ptr, 1_c_int, -1_c_int)
         if (s == FIG_OK) s = f_scalar(hv, mid(3), c_null_ptr, 0_c_long_long, 0_c_int)
         col = [0.7_c_double, 0.5_c_double, 0.9_c_double]
         if (s == FIG_OK) s = f_style(hv, mid(3), '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_loc(col), &
                                      1_c_int, c_null_ptr, 0_c_int, -1_c_int)
      case (20_int32)
         srf_xyz(3, :, :) = srf_xyz(3, :, :) * 1.5_real64 + 0.2_real64
         s = f_changed(hv, mid(3))
         if (s == FIG_OK) s = f_changed(hv, 0_c_int)
      case (21_int32)
         s = f_remove(hv, mid(2))
      case (22_int32)
         s = f_style(hv, mid(4), '', 0_c_int, 1_c_int, 2.0_c_double, 12.0_c_double, c_null_ptr, -1_c_int, &
                     c_null_ptr, -1_c_int, -1_c_int)
      case (23_int32)
         ww = 0.0_real64
         hh = -20.0_real64
      case (24_int32)
         s = f_remove(hv, 0_c_int)
      endselect
   elseif (run == 5_int32) then
      select case (fr)
      case (3_int32:9_int32)
         cube = [VW - 96.0_c_double, 0.0_c_double, VW, 96.0_c_double]
         s = f_overlay(hv, 1_c_int, cube)
      case (11_int32)
         s = f_overlay(hv, 2_c_int, cube)
      case (13_int32)
         s = f_overlay(hv, 4_c_int, cube)
      endselect
   endif
   call record(1_int32, int(s, int64))
   ds = f_draw(hv, 'view', 4_c_int, ww, hh)
   call record(2_int32, int(ds, int64))
   call ig_item_rect(x0, y0, x1, y1)
   if (fr == 1_int32) view0 = [x0, y0]
   if (run == 5_int32 .and. fr >= 3_int32 .and. fr <= 9_int32) then ! the cube's rectangle again, after the draw
      s = f_overlay(hv, 1_c_int, cube)
   endif
   call state(fr)
   endsubroutine frame

   subroutine input(run, fr)
   !< The input after a frame.
   integer(int32), intent(in) :: run, fr !< Run, frame.
   real(real64)               :: cx, cy  !< The view's centre.

   cx = view0(1) + 0.5_real64 * VW
   cy = view0(2) + 0.5_real64 * VH
   select case (run)
   case (3_int32, 4_int32)
      select case (fr)
      case (2_int32)
         call test_mouse_move(cx - 20.0_real64, cy + 10.0_real64) ! hover
      case (4_int32)
         call test_mouse_button(.true.)
      case (5_int32:12_int32)
         call test_mouse_move(cx - 20.0_real64 + 7.0_real64 * real(fr - 4_int32, real64), cy + 10.0_real64 - &
                              3.0_real64 * real(fr - 4_int32, real64)) ! a left drag: orbit
      case (15_int32)
         call test_mouse_button(.false.)
      case (18_int32)
         call test_mouse_move(cx + 30.0_real64, cy - 25.0_real64)
      case (20_int32)
         call test_mouse_button(.true.) ! a click
      case (21_int32)
         call test_mouse_button(.false.)
      case (24_int32)
         call test_mouse_button(.true., 'right')
      case (25_int32:30_int32)
         call test_mouse_move(cx + 30.0_real64 - 5.0_real64 * real(fr - 24_int32, real64), cy - 25.0_real64 + &
                              4.0_real64 * real(fr - 24_int32, real64)) ! a right drag: pan
      case (31_int32)
         call test_mouse_button(.false., 'right')
      case (33_int32)
         call test_mouse_button(.true., 'middle')
      case (34_int32:36_int32)
         call test_mouse_move(cx - 10.0_real64 * real(fr - 33_int32, real64), cy) ! a middle drag: pan
      case (37_int32)
         call test_mouse_button(.false., 'middle')
      case (39_int32)
         call test_key('shift', down=.true.)
         call test_mouse_button(.true.)
      case (40_int32:42_int32)
         call test_mouse_move(cx, cy + 9.0_real64 * real(fr - 39_int32, real64)) ! shift and left: pan
      case (43_int32)
         call test_mouse_button(.false.)
         call test_key('shift', down=.false.)
      case (45_int32)
         call test_wheel(1.0_real64)
      case (46_int32)
         call test_wheel(-2.0_real64)
      case (50_int32)
         call test_wheel(3.0_real64)
      case (52_int32)
         call test_mouse_button(.true.) ! a double click: fit
      case (53_int32)
         call test_mouse_button(.false.)
      case (54_int32)
         call test_mouse_button(.true.)
      case (55_int32)
         call test_mouse_button(.false.)
      case (58_int32)
         call test_mouse_move(-100.0_real64, -100.0_real64)
      endselect
   case (5_int32)
      select case (fr)
      case (4_int32)
         call test_mouse_move(view0(1) + VW - 40.0_real64, view0(2) + 40.0_real64) ! over the cube
      case (6_int32)
         call test_mouse_button(.true.)
      case (7_int32)
         call test_mouse_move(view0(1) + VW - 60.0_real64, view0(2) + 50.0_real64)
      case (8_int32)
         call test_mouse_button(.false.)
      case (10_int32)
         call test_mouse_move(cx, cy) ! over the view
      endselect
   endselect
   endsubroutine input

   ! ---- the record and the comparison --------------------------------------------------------------------------------

   subroutine state(fr)
   !< A frame's state, checked.
   integer(int32), intent(in) :: fr !< Frame.
   real(c_double)             :: t(3), d, a, e, fv, vm(16), pm(16), rect(4), ms, pt(3) !< Values.
   integer(c_int)             :: s, rn, rw, rh, hf, drawn, hit, msh, k !< Values.
   integer(c_long_long)       :: cb, el                        !< Cache bytes, element.
   integer(int8), allocatable, target :: img(:)                !< Image.
   real(c_double)             :: px, py                        !< A pick's pixel.

   s = f_info(hv, rn, ms, rw, rh, hf)
   call record(3_int32, int(s, int64))
   call record(4_int32, int(rn, int64))
   call record(5_int32, int(rw, int64))
   call record(6_int32, int(rh, int64))
   call record(7_int32, int(hf, int64))
   cb = -1_c_long_long
   s = f_cache(hv, cb)
   call record(8_int32, int(cb, int64))
   s = f_camera(hv, 0_c_int, 0_c_int, t, d, a, e, fv)
   call recordr(9_int32, [t, d, a, e, fv])
   s = f_matrices(hv, vm, pm)
   call recordr(16_int32, vm)
   call recordr(32_int32, pm)
   drawn = -1_c_int
   s = f_widget(hv, drawn, rect)
   call record(48_int32, int(drawn, int64))
   call recordr(49_int32, rect)
   do k = 1_c_int, 2_c_int ! hovered, clicked
      hit = 0_c_int
      msh = 0_c_int
      el = 0_c_long_long
      pt = 0.0_c_double
      s = f_pick(hv, k, 0.0_c_double, 0.0_c_double, hit, msh, el, pt)
      call record(53_int32 + 6_int32 * (k - 1_int32), int(hit, int64))
      call record(54_int32 + 6_int32 * (k - 1_int32), int(msh, int64))
      call record(55_int32 + 6_int32 * (k - 1_int32), int(el, int64))
      call recordr(56_int32 + 6_int32 * (k - 1_int32), pt)
   enddo
   do k = 0_c_int, NPICK - 1_c_int ! picks across the widget
      px = 7.0_c_double + (VW - 14.0_c_double) * real(mod(k, 6_c_int), c_double) / 5.0_c_double + 0.25_c_double
      py = 9.0_c_double + (VH - 18.0_c_double) * real(k / 6_c_int, c_double) / 3.0_c_double + 0.5_c_double
      hit = 0_c_int
      msh = 0_c_int
      el = 0_c_long_long
      pt = 0.0_c_double
      s = f_pick(hv, 0_c_int, px, py, hit, msh, el, pt)
      call record(65_int32 + 6_int32 * k, int(hit, int64))
      call record(66_int32 + 6_int32 * k, int(msh, int64))
      call record(67_int32 + 6_int32 * k, int(el, int64))
      call recordr(68_int32 + 6_int32 * k, pt)
   enddo
   rw = 0_c_int
   rh = 0_c_int
   s = f_image(hv, c_null_ptr, 0_c_long_long, rw, rh)
   allocate(img(4_int64 * int(rw, int64) * int(rh, int64)))
   if (size(img) > 0) s = f_image(hv, c_loc(img), size(img, kind=c_long_long), rw, rh)
   if (.not. checked) return
   call emit(r, fr, img, rw, rh)
   pending = fr
   endsubroutine state

   subroutine record(k, val)
   !< State value k of this frame (bits), kept.
   integer(int32), intent(in) :: k   !< Index.
   integer(int64), intent(in) :: val !< Value.

   cur(k) = val
   endsubroutine record

   subroutine recordr(k, vals)
   !< State values from k of this frame (`real64` bits).
   integer(int32), intent(in) :: k       !< First index.
   real(real64),   intent(in) :: vals(:) !< Values.
   integer(int32)             :: j       !< Counter.

   do j = 1_int32, size(vals, kind=int32)
      call record(k + j - 1_int32, transfer(vals(j), 0_int64))
   enddo
   endsubroutine recordr

   subroutine check(ok, what)
   !< A setup step done.
   logical,          intent(in) :: ok   !< Done.
   character(len=*), intent(in) :: what !< What.

   if (ok) return
   nfail = nfail + 1_int32
   write(output_unit, '(A,I0,A)') 'run ', r, ': '//what//' failed: '//figure_last_error()
   endsubroutine check

   function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=12)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   ! ---- the refusals -------------------------------------------------------------------------------------------------

   function refusals() result(ok)
   !< Every argument check's status and message, checked.
   logical                     :: ok    !< Enough refused.
   integer(c_int)              :: s, hh, m, mm, rw, rh, hit, msh, k !< Status, handles, values.
   real(c_double), target      :: n(3), p(3), t(3), d, a, e, fv, pt(3) !< Arguments.
   integer(int32), target      :: badc(3, 2) !< A connectivity out of range.
   integer(int8), target       :: small(4)  !< A small image array.
   integer(c_long_long)        :: el        !< Element.

   badc = reshape([1, 2, 3, 1, 9, 2], [3, 2])
   call make_data()
   nc = 0_int32
   s = f_create(0_c_int, 1_c_int, 1_c_int, c_null_ptr, hh)
   call keep(s)
   s = f_create(17_c_int, 1_c_int, 1_c_int, c_null_ptr, hh)
   call keep(s)
   s = f_create(2_c_int, 1_c_int, 1_c_int, c_null_ptr, hh)
   call keep(s)
   m = 0_c_int
   s = f_mesh(hh, 4_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, m)
   call keep(s)
   s = f_mesh(hh, 0_c_int, c_null_ptr, 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, m)
   call keep(s)
   s = f_mesh(hh, 0_c_int, c_loc(cub_xyz), -1_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, m)
   call keep(s)
   s = f_mesh(hh, 1_c_int, c_loc(cub_xyz), 8_c_long_long, c_null_ptr, 6_c_long_long, 0_c_int, 0_c_int, m)
   call keep(s)
   s = f_mesh(hh, 2_c_int, c_loc(srf_xyz), 10_c_long_long, c_null_ptr, 0_c_long_long, 2_c_int, 4_c_int, m)
   call keep(s)
   s = f_mesh(hh, 0_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(badc), 2_c_long_long, 0_c_int, 0_c_int, m)
   call keep(s)
   s = f_mesh(hh, 0_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(badc), 1_c_long_long, 0_c_int, 0_c_int, m)
   call keep(s)
   s = f_scalar(hh, m, c_loc(cub_s), 5_c_long_long, 0_c_int)
   call keep(s)
   s = f_scalar(hh, m, c_loc(cub_s), 5_c_long_long, 1_c_int)
   call keep(s)
   s = f_scalar(hh, 99_c_int, c_loc(cub_s), 1_c_long_long, 1_c_int)
   call keep(s)
   s = f_style(hh, m, 'no-such-map', 11_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, -1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call keep(s)
   s = f_style(hh, m, '', 0_c_int, 1_c_int, 1.0_c_double, 1.0_c_double, c_null_ptr, -1_c_int, c_null_ptr, &
               -1_c_int, -1_c_int)
   call keep(s)
   s = f_style(hh, 42_c_int, '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, -1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call keep(s)
   s = f_remove(hh, 42_c_int)
   call keep(s)
   s = f_changed(hh, 42_c_int)
   call keep(s)
   t = 0.0_c_double
   d = -1.0_c_double
   a = 0.0_c_double
   e = 0.0_c_double
   fv = 30.0_c_double
   s = f_camera(hh, 1_c_int, 2_c_int, t, d, a, e, fv)
   call keep(s)
   fv = 180.0_c_double
   s = f_camera(hh, 1_c_int, 16_c_int, t, d, a, e, fv)
   call keep(s)
   e = 91.0_c_double
   s = f_camera(hh, 1_c_int, 8_c_int, t, d, a, e, fv)
   call keep(s)
   s = f_standard(hh, 6_c_int)
   call keep(s)
   s = f_move(hh, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double)
   call keep(s)
   n = 0.0_c_double
   p = 0.0_c_double
   s = f_clip(hh, n, p)
   call keep(s)
   n = [0.0_c_double, 0.0_c_double, 1.0_c_double]
   do k = 1_c_int, 7_c_int
      s = f_clip(hh, n, p)
   enddo
   call keep(s)
   mm = 0_c_int
   s = f_mesh(hh, 1_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, mm)
   call keep(s)
   if (.not. app%next_frame()) error stop 'figure_test_view3d_paths: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('view3d', flags=ImGuiWindowFlags_NoDecoration)) then
      s = f_draw(hh, 'view', 4_c_int, 64.0_c_double, 48.0_c_double)
      call keep(s)
   endif
   call ig_end()
   s = f_image(hh, c_loc(small), 4_c_long_long, rw, rh)
   call keep(s)
   call f_destroy(hh)
   s = f_fit(hh)
   call keep(s)
   s = f_pick(hh, 0_c_int, 1.0_c_double, 1.0_c_double, hit, msh, el, pt)
   call keep(s)
   do k = 1_c_int, nc
      call expect('refusal ' // itoa(int(k, int32)), itoa(int(st(k), int32)) // ' ' // trim(msg(k)))
   enddo
   ok = .true.
   if (count(st(1:nc) /= FIG_OK) < 20_int32) then ! (the refusals refused)
      ok = .false.
      write(output_unit, '(A)') 'refusals: too few statuses not FIG_OK'
   endif
   endfunction refusals

   subroutine keep(status)
   !< A refusal's status and message kept.
   integer(c_int), intent(in) :: status !< Status.

   nc = nc + 1_int32
   st(nc) = status
   msg(nc) = ''
   if (status /= FIG_OK) msg(nc) = figure_last_error()
   endsubroutine keep

   function large_scene() result(ok)
   !< A large surface orbited over 12 frames by two views, on 4 threads and on 1: the last images equal, the first a
   !< picture; the mean render time of each printed.
   logical                         :: ok          !< Equal.
   integer(int32), parameter       :: NB = 300_int32 !< Nodes per side.
   integer(c_int), parameter       :: THREADS_OF(2) = [4_c_int, 1_c_int] !< The passes' threads.
   real(real64), allocatable, target :: bxyz(:,:,:), bs(:,:) !< The surface and its scalar.
   integer(int8), allocatable, target :: last(:,:) !< The last image of each pass.
   real(c_double)                  :: ms, total(2) !< Render times.
   integer(c_int)                  :: s, hh, m, rn, rw, rh, hf !< Status, view, mesh, info.
   integer(int32)                  :: ps, i, j, fr !< Pass, counters, frame.

   allocate(bxyz(3, NB, NB), bs(NB, NB))
   do j = 1_int32, NB
      do i = 1_int32, NB
         bxyz(:, i, j) = [real(i, real64) / NB - 0.5_real64, real(j, real64) / NB - 0.5_real64, 0.0_real64]
         bxyz(3, i, j) = 0.1_real64 * sin(12.0_real64 * bxyz(1, i, j)) * cos(9.0_real64 * bxyz(2, i, j))
         bs(i, j) = bxyz(3, i, j)
      enddo
   enddo
   allocate(last(4_int64 * W * H, 2))
   last = 0_int8
   total = 0.0_c_double
   ok = .true.
   do ps = 1_int32, 2_int32
      s = f_create(THREADS_OF(ps), 0_c_int, 1_c_int, c_null_ptr, hh)
      s = f_mesh(hh, 2_c_int, c_loc(bxyz), int(NB, c_long_long)**2, c_null_ptr, 0_c_long_long, NB, NB, m)
      s = f_scalar(hh, m, c_loc(bs), int(NB, c_long_long)**2, 0_c_int)
      do fr = 1_int32, 12_int32
         call advance()
         call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
         if (ig_begin('view3d', flags=ImGuiWindowFlags_NoDecoration)) then
            s = f_move(hh, 3.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double)
            s = f_draw(hh, 'view', 4_c_int, 600.0_c_double, 440.0_c_double)
         endif
         call ig_end()
         s = f_info(hh, rn, ms, rw, rh, hf)
         if (fr > 2_int32) total(ps) = total(ps) + ms
      enddo
      s = f_image(hh, c_loc(last(1, ps)), size(last, 1, kind=c_long_long), rw, rh)
      ok = ok .and. rw == 600_c_int .and. rh == 440_c_int
      call f_destroy(hh)
   enddo
   if (any(last(:, 2) /= last(:, 1))) then
      ok = .false.
      write(output_unit, '(A,I0,A)') 'large scene: the last image on 1 thread differs from that on 4 (', &
                                     count(last(:, 2) /= last(:, 1)), ' bytes)'
   endif
   call expect_picture('large scene: the last image', last(1:4 * 600 * 440, 1), 600_int32, 440_int32, channels=4_int32)
   write(output_unit, '(A,I0,A)') 'large scene (', 2_int32 * (NB - 1_int32)**2, &
      ' triangles, 600 x 440), mean render [ms]:'
   write(output_unit, '(A,F0.2,A,F0.2)') '  4 threads ', total(1) / 10.0_c_double, ', 1 thread ', &
                                         total(2) / 10.0_c_double
   endfunction large_scene

   ! ---- the checks' records ----------------------------------------------------------------------------------------

   subroutine advance()
   !< The next frame; the draw data of the frame it rendered checked (`f<frame> run <run> frame`).

   if (.not. app%next_frame()) error stop 'figure_test_view3d_paths: next_frame returned false headless'
   if (pending <= 0_int32) return
   call core_render_frame(drawn)
   call expect_drawdata('f' // itoa(pending) // ' run ' // itoa(r) // ' frame', drawn)
   pending = 0_int32
   endsubroutine advance

   subroutine emit(run, fr, img, rw, rh)
   !< A frame's state checked (labels `f<frame> run <run> ...`): the statuses, the render's info, the caches' bytes,
   !< the widget, the picks' hits, meshes and elements as integers; the camera and the widget's rectangle as reals; the
   !< matrices, the picks' points and the image as digests of their bits; the run's last image as a picture.
   integer(int32), intent(in)         :: run, fr !< Run, frame.
   integer(int8),  intent(in), target :: img(:)  !< The image (RGBA).
   integer(c_int), intent(in)         :: rw, rh  !< Its size.
   character(len=:), allocatable      :: p       !< Labels' prefix.
   character(len=:), allocatable      :: t       !< Text.
   integer(int32)                     :: k       !< Pick.

   p = 'f' // itoa(fr) // ' run ' // itoa(run) // ' '
   call expect(p // 'statuses, info, cache', itoa64(cur(1:8)))
   ! the camera, the matrices and the picks' points come from the double-precision sine, cosine and tangent: where the
   ! math library is not the recordings' (LIBM_RECORDED: Intel's, Apple's, MinGW's last bit differs from glibc's for
   ! some arguments) the camera is checked at CAMERA_TOL and the matrices' and points' digests (bits: no tolerance
   ! applies) are skipped; the picks' hits, meshes and elements, the image's digest and the pictures still check them
   if (LIBM_RECORDED) then
      call expect(p // 'camera', transfer(cur(9:15), 0.0_real64, 7))
      call expect(p // 'matrices', digest64(cur(16:47)))
   else
      call expect(p // 'camera', transfer(cur(9:15), 0.0_real64, 7), CAMERA_TOL)
      call expect_skip(p // 'matrices')
   endif
   call expect(p // 'widget drawn', int(cur(48), int32))
   call expect(p // 'widget rect', transfer(cur(49:52), 0.0_real64, 4))
   t = ''
   do k = 0_int32, NPICK + 1_int32 ! hovered, clicked, then the picks across the widget
      t = t // itoa64(cur(53 + 6 * k:55 + 6 * k)) // ';'
   enddo
   call expect(p // 'picks', t)
   if (LIBM_RECORDED) then
      call expect(p // 'picks points', digest64([(cur(56 + 6 * k:58 + 6 * k), k = 0_int32, NPICK + 1_int32)]))
   else
      call expect_skip(p // 'picks points')
   endif
   call expect(p // 'image', itoa(int(rw, int32)) // 'x' // itoa(int(rh, int32)) // ' ' // digest8(img))
   if (fr == NF(run) .and. size(img) > 0) &
      call expect_picture('run ' // itoa(run) // ': the last image', img, int(rw, int32), int(rh, int32), &
                          channels=4_int32)
   endsubroutine emit

   function itoa64(v) result(s)
   !< Integers as text, separated by blanks.
   integer(int64), intent(in)    :: v(:) !< Values.
   character(len=:), allocatable :: s    !< Text.
   character(len=24)             :: b    !< Buffer.
   integer(int32)                :: j    !< Value.

   s = ''
   do j = 1_int32, size(v, kind=int32)
      write(b, '(I0)') v(j)
      s = s // trim(b)
      if (j < size(v, kind=int32)) s = s // ' '
   enddo
   endfunction itoa64

   pure subroutine fnv_word(h, w)
   !< FNV-1a's step over a 32-bit word: h = (h xor w) * 0x100000001B3 mod 2**64, in 32-bit halves (no overflow).
   integer(int64), intent(inout) :: h(2) !< State (high, low), each in [0, 2**32).
   integer(int32), intent(in)    :: w    !< Word.
   integer(int64), parameter     :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter     :: P = 435_int64          !< 0x1B3, the prime's low part (its high part: 2**40).
   integer(int64)                :: lo, hi, plo           !< Halves, a product.

   lo = ieor(h(2), iand(int(w, int64), M32))
   hi = h(1)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   h = [hi, iand(plo, M32)]
   endsubroutine fnv_word

   function digest64(v) result(s)
   !< 64-bit words' FNV-1a digest (over their 32-bit halves), 16 hexadecimal digits.
   integer(int64), intent(in) :: v(:) !< Words.
   character(len=16)          :: s    !< Digest.
   integer(int64)             :: h(2) !< State.
   integer(int32)             :: j    !< Word.

   h = [3421674724_int64, 2216829733_int64]
   do j = 1_int32, size(v, kind=int32)
      call fnv_word(h, transfer(v(j), 0_int32))
      call fnv_word(h, transfer(ishft(v(j), -32), 0_int32))
   enddo
   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction digest64

   function digest8(v) result(s)
   !< Bytes' FNV-1a digest (a byte a step), 16 hexadecimal digits.
   integer(int8), intent(in) :: v(:) !< Bytes.
   character(len=16)         :: s    !< Digest.
   integer(int64)            :: h(2) !< State.
   integer(int64)            :: j    !< Byte.

   h = [3421674724_int64, 2216829733_int64]
   do j = 1_int64, size(v, kind=int64)
      call fnv_word(h, iand(int(v(j), int32), 255_int32))
   enddo
   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction digest8
endprogram figure_test_view3d_paths
