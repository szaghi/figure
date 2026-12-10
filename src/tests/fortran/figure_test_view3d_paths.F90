!< figure_test_view3d_paths, the 3-D view's two implementations side by side: native/figure_view3d.cpp and Fortran.
program figure_test_view3d_paths
!< figure_test_view3d_paths, the 3-D view's two implementations side by side: native/figure_view3d.cpp and Fortran.
!<
!< szaghi/figure#15 G3 (step 05). One headless program runs the same scenes, the same calls and the same synthetic
!< input through the current path's view (the native layer's `fig_view3d_*`, `figure_view3d_native_ref`) and through
!< the Fortran path's (`figure_view3d_native`, src/paths/fortran/view3d/), the C++ given the Fortran path's colormap
!< registry (`fig_view3d_colormap_hooks` with figure_view3d_raster's table), one side after the other in the same
!< window at the same place, 40 idle frames apart. Checked on every frame, to the bit: the rendered image
!< (`fig_view3d_image`'s RGBA), the render's count, size and resolution (`fig_view3d_info`), the caches' bytes
!< (`fig_view3d_cache`), the camera and the matrices, the widget's rectangle, the hovered and clicked picks and 24
!< picks across the widget (`fig_view3d_pick`: hit, mesh, element, point), the statuses; the window's draw data
!< (commands, vertices, indices: figure_test_drawdata). The runs:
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
!<    1, by both: the last images equal, and the render times printed (the speed comparison).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_funloc, c_int, c_loc, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_item_rect, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration, FIG_OK
use figure_testing, only : test_key, test_mouse_button, test_mouse_move, test_wheel
use figure_test_drawdata, only : draw_data, dd_equal, dd_snapshot
use figure_view3d_raster, only : v3_cmap_generation, v3_cmap_table
use figure_view3d_native, only : f_create => fig_view3d_create, f_destroy => fig_view3d_destroy, &
                                 f_mesh => fig_view3d_mesh, f_scalar => fig_view3d_scalar, f_style => fig_view3d_style, &
                                 f_remove => fig_view3d_remove, f_changed => fig_view3d_changed, &
                                 f_camera => fig_view3d_camera, f_fit => fig_view3d_fit, f_standard => fig_view3d_standard, &
                                 f_move => fig_view3d_move, f_clip => fig_view3d_clip, f_unclip => fig_view3d_unclip, &
                                 f_draw => fig_view3d_draw, f_pick => fig_view3d_pick, f_image => fig_view3d_image, &
                                 f_info => fig_view3d_info, f_cache => fig_view3d_cache, f_matrices => fig_view3d_matrices, &
                                 f_widget => fig_view3d_widget, f_overlay => fig_view3d_overlay
use figure_view3d_native_ref, only : c_create => fig_view3d_create, c_destroy => fig_view3d_destroy, &
                                     c_mesh => fig_view3d_mesh, c_scalar => fig_view3d_scalar, &
                                     c_style => fig_view3d_style, c_remove => fig_view3d_remove, &
                                     c_changed => fig_view3d_changed, c_camera => fig_view3d_camera, &
                                     c_fit => fig_view3d_fit, c_standard => fig_view3d_standard, &
                                     c_move => fig_view3d_move, c_clip => fig_view3d_clip, c_unclip => fig_view3d_unclip, &
                                     c_draw => fig_view3d_draw, c_pick => fig_view3d_pick, c_image => fig_view3d_image, &
                                     c_info => fig_view3d_info, c_cache => fig_view3d_cache, &
                                     c_matrices => fig_view3d_matrices, c_widget => fig_view3d_widget, &
                                     c_overlay => fig_view3d_overlay, fig_view3d_colormap_hooks

implicit none
integer(int32), parameter :: W = 640_int32       !< Display width [pixels].
integer(int32), parameter :: H = 480_int32       !< Display height [pixels].
integer(int32), parameter :: NRUN = 5_int32      !< Runs with frames.
integer(int32), parameter :: NFMAX = 64_int32    !< Frames per side at most.
integer(int32), parameter :: NF(NRUN) = [26_int32, 40_int32, 64_int32, 64_int32, 16_int32] !< Frames per run.
integer(int32), parameter :: NPICK = 24_int32    !< Picks across the widget per frame.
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
! the record of side 1, compared on side 2
integer(int64)            :: st1(NSTATE, NFMAX)               !< State per frame (bits).
integer(int8), allocatable :: img1(:,:)                       !< Image per frame.
integer(int64)            :: nimg1(NFMAX)                     !< Its bytes.
type(draw_data)           :: dd1(NFMAX), dd2                  !< Draw data per frame.
logical                   :: test_passed(NRUN + 2)            !< Per run, the refusals, the large scene.
integer(c_int)            :: hv                               !< The current side's view.
integer(c_int)            :: mid(5)                           !< The current side's meshes.
real(real64)              :: view0(2) = 0.0_real64            !< The view's corner [pixels] (side 1, frame 1).
integer(int32)            :: r, sd, f, i, nfail               !< Run, side, frame, counter, failures.
integer(c_int)            :: st(2, 40)                        !< The refusals' statuses per side.
character(len=128)        :: msg(2, 40)                       !< ... messages.
integer(int32)            :: nc                               !< ... count.

call fig_view3d_colormap_hooks(c_funloc(v3_cmap_table), c_funloc(v3_cmap_generation))
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
allocate(img1(4_int64 * int(W, int64) * int(H, int64), NFMAX)) ! a view sized from the region: at most the display
test_passed = .true.
do r = 1_int32, NRUN
   nfail = 0_int32
   do sd = 1_int32, 2_int32
      call make_data()
      call setup(r, sd)
      do f = 1_int32, NF(r)
         if (.not. app%next_frame()) error stop 'figure_test_view3d_paths: next_frame returned false headless'
         call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
         if (ig_begin('view3d', flags=ImGuiWindowFlags_NoDecoration)) call frame(r, sd, f)
         call ig_end()
         call input(r, f)
      enddo
      call test_key('shift', down=.false.) ! nothing held from a side to the next
      call test_mouse_button(.false.)
      call test_mouse_button(.false., 'right')
      call test_mouse_button(.false., 'middle')
      call test_mouse_move(-100.0_real64, -100.0_real64)
      do i = 1_int32, 40_int32
         if (.not. app%next_frame()) error stop 'figure_test_view3d_paths: next_frame returned false headless'
      enddo
      call x_destroy(sd, hv)
   enddo
   test_passed(r) = nfail == 0_int32
enddo
test_passed(NRUN + 1) = refusals()
test_passed(NRUN + 2) = large_scene()
call app%destroy()

write(output_unit, '(A,*(L2))') 'figure_test_view3d_paths checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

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

   subroutine setup(run, who)
   !< A side's view of a run, and its meshes.
   integer(int32), intent(in) :: run, who !< Run, side.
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
   s = x_create(who, threads, fast, light, pbg, hv)
   call check(s == FIG_OK, 'create')
   mid = 0_c_int
   s = x_mesh(who, hv, 0_c_int, c_loc(sph_xyz), size(sph_xyz, 2, c_long_long), c_loc(sph_tri), &
              size(sph_tri, 2, c_long_long), 0_c_int, 0_c_int, mid(1))
   s = x_scalar(who, hv, mid(1), c_loc(sph_s), size(sph_s, kind=c_long_long), 0_c_int)
   s = x_style(who, hv, mid(1), 'cool-warm', 9_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call check(s == FIG_OK, 'triangles')
   s = x_mesh(who, hv, 1_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, mid(2))
   s = x_scalar(who, hv, mid(2), c_loc(cub_s), 6_c_long_long, 1_c_int)
   ecol = [0.9_c_double, 0.9_c_double, 0.1_c_double]
   s = x_style(who, hv, mid(2), '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 1_c_int, c_loc(ecol), &
               1_c_int, -1_c_int)
   call check(s == FIG_OK, 'quads')
   s = x_mesh(who, hv, 2_c_int, c_loc(srf_xyz), int(SNI * SNJ, c_long_long), c_null_ptr, 0_c_long_long, SNI, SNJ, &
              mid(3))
   s = x_scalar(who, hv, mid(3), c_loc(srf_s), int(SNI * SNJ, c_long_long), 0_c_int)
   s = x_style(who, hv, mid(3), 'Viridis', 7_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call check(s == FIG_OK, 'surface')
   s = x_mesh(who, hv, 3_c_int, c_loc(hel_xyz), int(NHEL, c_long_long), c_null_ptr, 0_c_long_long, 0_c_int, 0_c_int, &
              mid(4))
   s = x_scalar(who, hv, mid(4), c_loc(hel_s), int(NHEL, c_long_long), 0_c_int)
   call check(s == FIG_OK, 'polyline')
   s = x_mesh(who, hv, 3_c_int, c_loc(seg_xyz), 12_c_long_long, c_loc(seg_c), 6_c_long_long, 0_c_int, 0_c_int, mid(5))
   s = x_scalar(who, hv, mid(5), c_loc(seg_s), 6_c_long_long, 1_c_int)
   col = [0.2_c_double, 0.9_c_double, 0.4_c_double]
   s = x_style(who, hv, mid(5), 'magma', 5_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_loc(col), -1_c_int, &
               c_null_ptr, -1_c_int, -1_c_int)
   call check(s == FIG_OK, 'segments')
   endsubroutine setup

   subroutine frame(run, who, fr)
   !< A frame of a side: the run's calls, the draw, the state recorded (side 1) or compared (side 2).
   integer(int32), intent(in) :: run, who, fr !< Run, side, frame.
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
         s = x_camera(who, hv, 1_c_int, 31_c_int, t, d, a, e, fv)
      case (4_int32)
         s = x_move(who, hv, 200.0_c_double, -50.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double)
      case (5_int32)
         s = x_move(who, hv, 0.0_c_double, 0.0_c_double, 0.3_c_double, -0.2_c_double, 1.0_c_double)
      case (6_int32)
         s = x_move(who, hv, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 1.7_c_double)
      case (7_int32:12_int32)
         s = x_standard(who, hv, int(fr - 7_int32, c_int))
      case (13_int32)
         s = x_move(who, hv, -33.0_c_double, 12.0_c_double, 0.0_c_double, 0.0_c_double, 0.8_c_double)
         if (s == FIG_OK) s = x_fit(who, hv)
      case (14_int32)
         n = [1.0_c_double, 0.3_c_double, 0.0_c_double]
         p = [-0.5_c_double, 0.0_c_double, 0.0_c_double]
         s = x_clip(who, hv, n, p)
      case (15_int32)
         n = [0.0_c_double, -0.2_c_double, -1.0_c_double]
         p = [0.0_c_double, 0.0_c_double, 0.4_c_double]
         s = x_clip(who, hv, n, p)
      case (16_int32)
         s = x_unclip(who, hv)
         if (s == FIG_OK) s = x_style(who, hv, mid(1), '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, &
                                      -1_c_int, c_null_ptr, -1_c_int, 0_c_int)
      case (17_int32)
         s = x_style(who, hv, mid(1), '', 0_c_int, 1_c_int, -0.5_c_double, 0.5_c_double, c_null_ptr, -1_c_int, &
                     c_null_ptr, -1_c_int, 1_c_int)
      case (18_int32)
         s = x_style(who, hv, mid(3), 'inferno_r', 9_c_int, 1_c_int, -1.0_c_double, 2.0_c_double, c_null_ptr, 0_c_int, &
                     c_null_ptr, 1_c_int, -1_c_int)
      case (19_int32)
         s = x_style(who, hv, mid(1), '', 0_c_int, 2_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, 0_c_int, &
                     c_null_ptr, 1_c_int, -1_c_int)
         if (s == FIG_OK) s = x_scalar(who, hv, mid(3), c_null_ptr, 0_c_long_long, 0_c_int)
         col = [0.7_c_double, 0.5_c_double, 0.9_c_double]
         if (s == FIG_OK) s = x_style(who, hv, mid(3), '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_loc(col), &
                                      1_c_int, c_null_ptr, 0_c_int, -1_c_int)
      case (20_int32)
         srf_xyz(3, :, :) = srf_xyz(3, :, :) * 1.5_real64 + 0.2_real64
         s = x_changed(who, hv, mid(3))
         if (s == FIG_OK) s = x_changed(who, hv, 0_c_int)
      case (21_int32)
         s = x_remove(who, hv, mid(2))
      case (22_int32)
         s = x_style(who, hv, mid(4), '', 0_c_int, 1_c_int, 2.0_c_double, 12.0_c_double, c_null_ptr, -1_c_int, &
                     c_null_ptr, -1_c_int, -1_c_int)
      case (23_int32)
         ww = 0.0_real64
         hh = -20.0_real64
      case (24_int32)
         s = x_remove(who, hv, 0_c_int)
      endselect
   elseif (run == 5_int32) then
      select case (fr)
      case (3_int32:9_int32)
         cube = [VW - 96.0_c_double, 0.0_c_double, VW, 96.0_c_double]
         s = x_overlay(who, hv, 1_c_int, cube)
      case (11_int32)
         s = x_overlay(who, hv, 2_c_int, cube)
      case (13_int32)
         s = x_overlay(who, hv, 4_c_int, cube)
      endselect
   endif
   call record(1_int32, int(s, int64))
   ds = x_draw(who, hv, 'view', 4_c_int, ww, hh)
   call record(2_int32, int(ds, int64))
   call ig_item_rect(x0, y0, x1, y1)
   if (who == 1_int32 .and. fr == 1_int32) view0 = [x0, y0]
   if (run == 5_int32 .and. fr >= 3_int32 .and. fr <= 9_int32) then ! the cube's rectangle again, after the draw
      s = x_overlay(who, hv, 1_c_int, cube)
   endif
   call state(who, fr)
   endsubroutine frame

   subroutine input(run, fr)
   !< The input after a frame, the same on both sides.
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

   subroutine state(who, fr)
   !< A frame's state of a side: kept (side 1) or compared with side 1's (side 2).
   integer(int32), intent(in) :: who, fr !< Side, frame.
   real(c_double)             :: t(3), d, a, e, fv, vm(16), pm(16), rect(4), ms, pt(3) !< Values.
   integer(c_int)             :: s, rn, rw, rh, hf, drawn, hit, msh, k !< Values.
   integer(c_long_long)       :: cb, el                        !< Cache bytes, element.
   integer(int8), allocatable, target :: img(:)                !< Image.
   real(c_double)             :: px, py                        !< A pick's pixel.
   integer(int32)             :: j                             !< The first byte differing.

   s = x_info(who, hv, rn, ms, rw, rh, hf)
   call record(3_int32, int(s, int64))
   call record(4_int32, int(rn, int64))
   call record(5_int32, int(rw, int64))
   call record(6_int32, int(rh, int64))
   call record(7_int32, int(hf, int64))
   cb = -1_c_long_long
   s = x_cache(who, hv, cb)
   call record(8_int32, int(cb, int64))
   s = x_camera(who, hv, 0_c_int, 0_c_int, t, d, a, e, fv)
   call recordr(9_int32, [t, d, a, e, fv])
   s = x_matrices(who, hv, vm, pm)
   call recordr(16_int32, vm)
   call recordr(32_int32, pm)
   drawn = -1_c_int
   s = x_widget(who, hv, drawn, rect)
   call record(48_int32, int(drawn, int64))
   call recordr(49_int32, rect)
   do k = 1_c_int, 2_c_int ! hovered, clicked
      hit = 0_c_int
      msh = 0_c_int
      el = 0_c_long_long
      pt = 0.0_c_double
      s = x_pick(who, hv, k, 0.0_c_double, 0.0_c_double, hit, msh, el, pt)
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
      s = x_pick(who, hv, 0_c_int, px, py, hit, msh, el, pt)
      call record(65_int32 + 6_int32 * k, int(hit, int64))
      call record(66_int32 + 6_int32 * k, int(msh, int64))
      call record(67_int32 + 6_int32 * k, int(el, int64))
      call recordr(68_int32 + 6_int32 * k, pt)
   enddo
   rw = 0_c_int
   rh = 0_c_int
   s = x_image(who, hv, c_null_ptr, 0_c_long_long, rw, rh)
   allocate(img(4_int64 * int(rw, int64) * int(rh, int64)))
   if (size(img) > 0) s = x_image(who, hv, c_loc(img), size(img, kind=c_long_long), rw, rh)
   if (who == 1_int32) then
      nimg1(fr) = size(img, kind=int64)
      if (size(img) > 0) img1(1:size(img), fr) = img
      call dd_snapshot(dd1(fr))
   else
      if (size(img, kind=int64) /= nimg1(fr)) then
         call differs(fr, 'image size')
      elseif (size(img) > 0) then
         if (any(img /= img1(1:size(img), fr))) then
            call differs(fr, 'image')
            do j = 1_int32, size(img, kind=int32) ! the first byte differing
               if (img(j) /= img1(j, fr)) exit
            enddo
            write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,4(1X,I0),A,4(1X,I0))') '    bytes differing: ', &
                 count(img /= img1(1:size(img), fr)), ' of ', size(img), '; the first at pixel (', &
                 mod((j - 1) / 4, int(rw)), ', ', (j - 1) / 4 / int(rw), '): native', &
                 iand(int(img1(4 * ((j - 1) / 4) + 1:4 * ((j - 1) / 4) + 4, fr)), 255), ', fortran', &
                 iand(int(img(4 * ((j - 1) / 4) + 1:4 * ((j - 1) / 4) + 4)), 255)
         endif
      endif
      call dd_snapshot(dd2)
      if (.not. dd_equal(dd1(fr), dd2, 'draw data')) call differs(fr, 'draw data')
   endif
   endsubroutine state

   subroutine record(k, val)
   !< State value k of this frame (bits).
   integer(int32), intent(in) :: k   !< Index.
   integer(int64), intent(in) :: val !< Value.

   if (sd == 1_int32) then
      st1(k, f) = val
   elseif (st1(k, f) /= val) then
      call differs(f, 'state '//itoa(k))
      write(output_unit, '(A,I0,A,I0)') '    native ', st1(k, f), ', fortran ', val
   endif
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

   subroutine differs(fr, what)
   !< A difference reported (the first 12 of a run).
   integer(int32),   intent(in) :: fr   !< Frame.
   character(len=*), intent(in) :: what !< What.

   nfail = nfail + 1_int32
   if (nfail <= 12_int32) write(output_unit, '(A,I0,A,I0,A)') 'run ', r, ', frame ', fr, ': '//what//' differs'
   endsubroutine differs

   subroutine check(ok, what)
   !< A setup step done.
   logical,          intent(in) :: ok   !< Done.
   character(len=*), intent(in) :: what !< What.

   if (ok) return
   nfail = nfail + 1_int32
   write(output_unit, '(A,I0,A,I0,A)') 'run ', r, ', side ', sd, ': '//what//' failed: '//figure_last_error()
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
   !< Every argument check's status and message, on both sides.
   logical                     :: ok    !< Equal.
   integer(c_int)              :: s, hh, m, mm, rw, rh, hit, msh, k !< Status, handles, values.
   real(c_double), target      :: n(3), p(3), t(3), d, a, e, fv, pt(3) !< Arguments.
   integer(int32), target      :: badc(3, 2) !< A connectivity out of range.
   integer(int8), target       :: small(4)  !< A small image array.
   integer(c_long_long)        :: el        !< Element.
   integer(int32)              :: who       !< Side.

   badc = reshape([1, 2, 3, 1, 9, 2], [3, 2])
   do who = 1_int32, 2_int32
      call make_data()
      nc = 0_int32
      s = x_create(who, 0_c_int, 1_c_int, 1_c_int, c_null_ptr, hh)
      call keep(who, s)
      s = x_create(who, 17_c_int, 1_c_int, 1_c_int, c_null_ptr, hh)
      call keep(who, s)
      s = x_create(who, 2_c_int, 1_c_int, 1_c_int, c_null_ptr, hh)
      call keep(who, s)
      m = 0_c_int
      s = x_mesh(who, hh, 4_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, m)
      call keep(who, s)
      s = x_mesh(who, hh, 0_c_int, c_null_ptr, 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, m)
      call keep(who, s)
      s = x_mesh(who, hh, 0_c_int, c_loc(cub_xyz), -1_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, m)
      call keep(who, s)
      s = x_mesh(who, hh, 1_c_int, c_loc(cub_xyz), 8_c_long_long, c_null_ptr, 6_c_long_long, 0_c_int, 0_c_int, m)
      call keep(who, s)
      s = x_mesh(who, hh, 2_c_int, c_loc(srf_xyz), 10_c_long_long, c_null_ptr, 0_c_long_long, 2_c_int, 4_c_int, m)
      call keep(who, s)
      s = x_mesh(who, hh, 0_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(badc), 2_c_long_long, 0_c_int, 0_c_int, m)
      call keep(who, s)
      s = x_mesh(who, hh, 0_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(badc), 1_c_long_long, 0_c_int, 0_c_int, m)
      call keep(who, s)
      s = x_scalar(who, hh, m, c_loc(cub_s), 5_c_long_long, 0_c_int)
      call keep(who, s)
      s = x_scalar(who, hh, m, c_loc(cub_s), 5_c_long_long, 1_c_int)
      call keep(who, s)
      s = x_scalar(who, hh, 99_c_int, c_loc(cub_s), 1_c_long_long, 1_c_int)
      call keep(who, s)
      s = x_style(who, hh, m, 'no-such-map', 11_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, -1_c_int, &
                  c_null_ptr, -1_c_int, -1_c_int)
      call keep(who, s)
      s = x_style(who, hh, m, '', 0_c_int, 1_c_int, 1.0_c_double, 1.0_c_double, c_null_ptr, -1_c_int, c_null_ptr, &
                  -1_c_int, -1_c_int)
      call keep(who, s)
      s = x_style(who, hh, 42_c_int, '', 0_c_int, 0_c_int, 0.0_c_double, 1.0_c_double, c_null_ptr, -1_c_int, &
                  c_null_ptr, -1_c_int, -1_c_int)
      call keep(who, s)
      s = x_remove(who, hh, 42_c_int)
      call keep(who, s)
      s = x_changed(who, hh, 42_c_int)
      call keep(who, s)
      t = 0.0_c_double
      d = -1.0_c_double
      a = 0.0_c_double
      e = 0.0_c_double
      fv = 30.0_c_double
      s = x_camera(who, hh, 1_c_int, 2_c_int, t, d, a, e, fv)
      call keep(who, s)
      fv = 180.0_c_double
      s = x_camera(who, hh, 1_c_int, 16_c_int, t, d, a, e, fv)
      call keep(who, s)
      e = 91.0_c_double
      s = x_camera(who, hh, 1_c_int, 8_c_int, t, d, a, e, fv)
      call keep(who, s)
      s = x_standard(who, hh, 6_c_int)
      call keep(who, s)
      s = x_move(who, hh, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double)
      call keep(who, s)
      n = 0.0_c_double
      p = 0.0_c_double
      s = x_clip(who, hh, n, p)
      call keep(who, s)
      n = [0.0_c_double, 0.0_c_double, 1.0_c_double]
      do k = 1_c_int, 7_c_int
         s = x_clip(who, hh, n, p)
      enddo
      call keep(who, s)
      mm = 0_c_int
      s = x_mesh(who, hh, 1_c_int, c_loc(cub_xyz), 8_c_long_long, c_loc(cub_q), 6_c_long_long, 0_c_int, 0_c_int, mm)
      call keep(who, s)
      if (.not. app%next_frame()) error stop 'figure_test_view3d_paths: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('view3d', flags=ImGuiWindowFlags_NoDecoration)) then
         s = x_draw(who, hh, 'view', 4_c_int, 64.0_c_double, 48.0_c_double)
         call keep(who, s)
      endif
      call ig_end()
      s = x_image(who, hh, c_loc(small), 4_c_long_long, rw, rh)
      call keep(who, s)
      call x_destroy(who, hh)
      s = x_fit(who, hh)
      call keep(who, s)
      s = x_pick(who, hh, 0_c_int, 1.0_c_double, 1.0_c_double, hit, msh, el, pt)
      call keep(who, s)
   enddo
   ok = .true.
   do k = 1_c_int, nc
      if (st(1, k) /= st(2, k) .or. msg(1, k) /= msg(2, k)) then
         ok = .false.
         write(output_unit, '(A,I0,A)') 'refusal ', k, ' differs:'
         write(output_unit, '(A,I0,A)') '  native  ', st(1, k), ' '//trim(msg(1, k))
         write(output_unit, '(A,I0,A)') '  fortran ', st(2, k), ' '//trim(msg(2, k))
      endif
   enddo
   if (count(st(1, 1:nc) /= FIG_OK) < 20_int32) then ! (the refusals refused)
      ok = .false.
      write(output_unit, '(A)') 'refusals: too few statuses not FIG_OK'
   endif
   endfunction refusals

   subroutine keep(who, status)
   !< A refusal's status and message kept.
   integer(int32), intent(in) :: who    !< Side.
   integer(c_int), intent(in) :: status !< Status.

   nc = nc + 1_int32
   st(who, nc) = status
   msg(who, nc) = ''
   if (status /= FIG_OK) msg(who, nc) = figure_last_error()
   endsubroutine keep

   function large_scene() result(ok)
   !< A large surface orbited over 12 frames by four views: the native and the Fortran one on 4 threads, then on 1;
   !< the last images all equal; the mean render time of each printed (the speed comparison).
   logical                         :: ok          !< Equal.
   integer(int32), parameter       :: NB = 300_int32 !< Nodes per side.
   integer(int32), parameter       :: SIDE_OF(4) = [1_int32, 2_int32, 1_int32, 2_int32] !< The passes' sides.
   integer(c_int), parameter       :: THREADS_OF(4) = [4_c_int, 4_c_int, 1_c_int, 1_c_int] !< ... threads.
   real(real64), allocatable, target :: bxyz(:,:,:), bs(:,:) !< The surface and its scalar.
   integer(int8), allocatable, target :: last(:,:) !< The last image of each pass.
   real(c_double)                  :: ms, total(4) !< Render times.
   integer(c_int)                  :: s, hh, m, rn, rw, rh, hf !< Status, view, mesh, info.
   integer(int32)                  :: ps, who, i, j, fr !< Pass, side, counters, frame.

   allocate(bxyz(3, NB, NB), bs(NB, NB))
   do j = 1_int32, NB
      do i = 1_int32, NB
         bxyz(:, i, j) = [real(i, real64) / NB - 0.5_real64, real(j, real64) / NB - 0.5_real64, 0.0_real64]
         bxyz(3, i, j) = 0.1_real64 * sin(12.0_real64 * bxyz(1, i, j)) * cos(9.0_real64 * bxyz(2, i, j))
         bs(i, j) = bxyz(3, i, j)
      enddo
   enddo
   allocate(last(4_int64 * W * H, 4))
   last = 0_int8
   total = 0.0_c_double
   ok = .true.
   do ps = 1_int32, 4_int32
      who = SIDE_OF(ps)
      s = x_create(who, THREADS_OF(ps), 0_c_int, 1_c_int, c_null_ptr, hh)
      s = x_mesh(who, hh, 2_c_int, c_loc(bxyz), int(NB, c_long_long)**2, c_null_ptr, 0_c_long_long, NB, NB, m)
      s = x_scalar(who, hh, m, c_loc(bs), int(NB, c_long_long)**2, 0_c_int)
      do fr = 1_int32, 12_int32
         if (.not. app%next_frame()) error stop 'figure_test_view3d_paths: next_frame returned false headless'
         call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
         if (ig_begin('view3d', flags=ImGuiWindowFlags_NoDecoration)) then
            s = x_move(who, hh, 3.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double)
            s = x_draw(who, hh, 'view', 4_c_int, 600.0_c_double, 440.0_c_double)
         endif
         call ig_end()
         s = x_info(who, hh, rn, ms, rw, rh, hf)
         if (fr > 2_int32) total(ps) = total(ps) + ms
      enddo
      s = x_image(who, hh, c_loc(last(1, ps)), size(last, 1, kind=c_long_long), rw, rh)
      ok = ok .and. rw == 600_c_int .and. rh == 440_c_int
      call x_destroy(who, hh)
   enddo
   do ps = 2_int32, 4_int32
      if (all(last(:, ps) == last(:, 1))) cycle
      ok = .false.
      write(output_unit, '(A,I0,A,I0,A)') 'large scene: pass ', ps, "'s last image differs from the native's on 4 "// &
                                          'threads (', count(last(:, ps) /= last(:, 1)), ' bytes)'
   enddo
   write(output_unit, '(A,I0,A)') 'large scene (', 2_int32 * (NB - 1_int32)**2, &
      ' triangles, 600 x 440), mean render [ms]:'
   write(output_unit, '(A,F0.2,A,F0.2,A,F0.2,A,F0.2)') '  native 4 threads ', total(1) / 10.0_c_double, &
      ', native 1 thread ', total(3) / 10.0_c_double, ', fortran 4 threads ', total(2) / 10.0_c_double, &
      ', fortran 1 thread ', total(4) / 10.0_c_double
   endfunction large_scene

   ! ---- one side or the other ----------------------------------------------------------------------------------------

   function x_create(who, threads, fast_moves, lighting, background, handle) result(s)
   !< `fig_view3d_create` of a side.
   integer(int32), intent(in)    :: who !< Side.
   integer(c_int), intent(in)    :: threads, fast_moves, lighting !< Arguments.
   type(c_ptr),    intent(in)    :: background !< Background.
   integer(c_int), intent(inout) :: handle !< View.
   integer(c_int)                :: s   !< Status.

   if (who == 1_int32) then
      s = c_create(threads, fast_moves, lighting, background, handle)
   else
      s = f_create(threads, fast_moves, lighting, background, handle)
   endif
   endfunction x_create

   subroutine x_destroy(who, handle)
   !< `fig_view3d_destroy` of a side.
   integer(int32), intent(in) :: who    !< Side.
   integer(c_int), intent(in) :: handle !< View.

   if (who == 1_int32) then
      call c_destroy(handle)
   else
      call f_destroy(handle)
   endif
   endsubroutine x_destroy

   function x_mesh(who, handle, kind, xyz, nv, conn, ncell, ni, nj, mesh) result(s)
   !< `fig_view3d_mesh` of a side.
   integer(int32),       intent(in)    :: who    !< Side.
   integer(c_int),       intent(in)    :: handle, kind, ni, nj !< Arguments.
   type(c_ptr),          intent(in)    :: xyz, conn !< Arrays.
   integer(c_long_long), intent(in)    :: nv, ncell !< Sizes.
   integer(c_int),       intent(inout) :: mesh   !< Mesh.
   integer(c_int)                      :: s      !< Status.

   if (who == 1_int32) then
      s = c_mesh(handle, kind, xyz, nv, conn, ncell, ni, nj, mesh)
   else
      s = f_mesh(handle, kind, xyz, nv, conn, ncell, ni, nj, mesh)
   endif
   endfunction x_mesh

   function x_scalar(who, handle, mesh, scalar, n, on_cells) result(s)
   !< `fig_view3d_scalar` of a side.
   integer(int32),       intent(in) :: who    !< Side.
   integer(c_int),       intent(in) :: handle, mesh, on_cells !< Arguments.
   type(c_ptr),          intent(in) :: scalar !< Values.
   integer(c_long_long), intent(in) :: n      !< Their number.
   integer(c_int)                   :: s      !< Status.

   if (who == 1_int32) then
      s = c_scalar(handle, mesh, scalar, n, on_cells)
   else
      s = f_scalar(handle, mesh, scalar, n, on_cells)
   endif
   endfunction x_scalar

   function x_style(who, handle, mesh, cmap, cmap_len, set_range, vmin, vmax, color, edges, edge_color, flat, &
                    visible) result(s)
   !< `fig_view3d_style` of a side.
   integer(int32),   intent(in) :: who        !< Side.
   integer(c_int),   intent(in) :: handle, mesh, cmap_len, set_range, edges, flat, visible !< Arguments.
   character(len=*), intent(in) :: cmap       !< Colormap.
   real(c_double),   intent(in) :: vmin, vmax !< Range.
   type(c_ptr),      intent(in) :: color, edge_color !< Colours.
   integer(c_int)               :: s          !< Status.

   if (who == 1_int32) then
      s = c_style(handle, mesh, cmap, cmap_len, set_range, vmin, vmax, color, edges, edge_color, flat, visible)
   else
      s = f_style(handle, mesh, cmap, cmap_len, set_range, vmin, vmax, color, edges, edge_color, flat, visible)
   endif
   endfunction x_style

   function x_remove(who, handle, mesh) result(s)
   !< `fig_view3d_remove` of a side.
   integer(int32), intent(in) :: who          !< Side.
   integer(c_int), intent(in) :: handle, mesh !< Arguments.
   integer(c_int)             :: s            !< Status.

   if (who == 1_int32) then
      s = c_remove(handle, mesh)
   else
      s = f_remove(handle, mesh)
   endif
   endfunction x_remove

   function x_changed(who, handle, mesh) result(s)
   !< `fig_view3d_changed` of a side.
   integer(int32), intent(in) :: who          !< Side.
   integer(c_int), intent(in) :: handle, mesh !< Arguments.
   integer(c_int)             :: s            !< Status.

   if (who == 1_int32) then
      s = c_changed(handle, mesh)
   else
      s = f_changed(handle, mesh)
   endif
   endfunction x_changed

   function x_camera(who, handle, set, mask, t, d, a, e, fv) result(s)
   !< `fig_view3d_camera` of a side.
   integer(int32), intent(in)    :: who               !< Side.
   integer(c_int), intent(in)    :: handle, set, mask !< Arguments.
   real(c_double), intent(inout) :: t(3), d, a, e, fv !< Camera.
   integer(c_int)                :: s                 !< Status.

   if (who == 1_int32) then
      s = c_camera(handle, set, mask, t, d, a, e, fv)
   else
      s = f_camera(handle, set, mask, t, d, a, e, fv)
   endif
   endfunction x_camera

   function x_fit(who, handle) result(s)
   !< `fig_view3d_fit` of a side.
   integer(int32), intent(in) :: who    !< Side.
   integer(c_int), intent(in) :: handle !< View.
   integer(c_int)             :: s      !< Status.

   if (who == 1_int32) then
      s = c_fit(handle)
   else
      s = f_fit(handle)
   endif
   endfunction x_fit

   function x_standard(who, handle, which) result(s)
   !< `fig_view3d_standard` of a side.
   integer(int32), intent(in) :: who           !< Side.
   integer(c_int), intent(in) :: handle, which !< Arguments.
   integer(c_int)             :: s             !< Status.

   if (who == 1_int32) then
      s = c_standard(handle, which)
   else
      s = f_standard(handle, which)
   endif
   endfunction x_standard

   function x_move(who, handle, da, de, pr, pu, z) result(s)
   !< `fig_view3d_move` of a side.
   integer(int32), intent(in) :: who            !< Side.
   integer(c_int), intent(in) :: handle         !< View.
   real(c_double), intent(in) :: da, de, pr, pu, z !< Arguments.
   integer(c_int)             :: s              !< Status.

   if (who == 1_int32) then
      s = c_move(handle, da, de, pr, pu, z)
   else
      s = f_move(handle, da, de, pr, pu, z)
   endif
   endfunction x_move

   function x_clip(who, handle, n, p) result(s)
   !< `fig_view3d_clip` of a side.
   integer(int32), intent(in) :: who        !< Side.
   integer(c_int), intent(in) :: handle     !< View.
   real(c_double), intent(in) :: n(3), p(3) !< Plane.
   integer(c_int)             :: s          !< Status.

   if (who == 1_int32) then
      s = c_clip(handle, n, p)
   else
      s = f_clip(handle, n, p)
   endif
   endfunction x_clip

   function x_unclip(who, handle) result(s)
   !< `fig_view3d_unclip` of a side.
   integer(int32), intent(in) :: who    !< Side.
   integer(c_int), intent(in) :: handle !< View.
   integer(c_int)             :: s      !< Status.

   if (who == 1_int32) then
      s = c_unclip(handle)
   else
      s = f_unclip(handle)
   endif
   endfunction x_unclip

   function x_draw(who, handle, id, id_len, ww, hh) result(s)
   !< `fig_view3d_draw` of a side.
   integer(int32),   intent(in) :: who            !< Side.
   integer(c_int),   intent(in) :: handle, id_len !< Arguments.
   character(len=*), intent(in) :: id             !< Widget ID.
   real(c_double),   intent(in) :: ww, hh         !< Size.
   integer(c_int)               :: s              !< Status.

   if (who == 1_int32) then
      s = c_draw(handle, id, id_len, ww, hh)
   else
      s = f_draw(handle, id, id_len, ww, hh)
   endif
   endfunction x_draw

   function x_pick(who, handle, what, x, y, hit, mesh, element, point) result(s)
   !< `fig_view3d_pick` of a side.
   integer(int32),       intent(in)    :: who          !< Side.
   integer(c_int),       intent(in)    :: handle, what !< Arguments.
   real(c_double),       intent(in)    :: x, y         !< Pixel.
   integer(c_int),       intent(inout) :: hit, mesh    !< Pick.
   integer(c_long_long), intent(inout) :: element      !< ...
   real(c_double),       intent(inout) :: point(3)     !< ...
   integer(c_int)                      :: s            !< Status.

   if (who == 1_int32) then
      s = c_pick(handle, what, x, y, hit, mesh, element, point)
   else
      s = f_pick(handle, what, x, y, hit, mesh, element, point)
   endif
   endfunction x_pick

   function x_image(who, handle, rgba, cap, rw, rh) result(s)
   !< `fig_view3d_image` of a side.
   integer(int32),       intent(in)    :: who    !< Side.
   integer(c_int),       intent(in)    :: handle !< View.
   type(c_ptr),          intent(in)    :: rgba   !< Pixels.
   integer(c_long_long), intent(in)    :: cap    !< Room.
   integer(c_int),       intent(inout) :: rw, rh !< Size.
   integer(c_int)                      :: s      !< Status.

   if (who == 1_int32) then
      s = c_image(handle, rgba, cap, rw, rh)
   else
      s = f_image(handle, rgba, cap, rw, rh)
   endif
   endfunction x_image

   function x_info(who, handle, rn, ms, rw, rh, hf) result(s)
   !< `fig_view3d_info` of a side.
   integer(int32), intent(in)    :: who            !< Side.
   integer(c_int), intent(in)    :: handle         !< View.
   integer(c_int), intent(inout) :: rn, rw, rh, hf !< Values.
   real(c_double), intent(inout) :: ms             !< Time.
   integer(c_int)                :: s              !< Status.

   if (who == 1_int32) then
      s = c_info(handle, rn, ms, rw, rh, hf)
   else
      s = f_info(handle, rn, ms, rw, rh, hf)
   endif
   endfunction x_info

   function x_cache(who, handle, bytes) result(s)
   !< `fig_view3d_cache` of a side.
   integer(int32),       intent(in)    :: who    !< Side.
   integer(c_int),       intent(in)    :: handle !< View.
   integer(c_long_long), intent(inout) :: bytes  !< Bytes.
   integer(c_int)                      :: s      !< Status.

   if (who == 1_int32) then
      s = c_cache(handle, bytes)
   else
      s = f_cache(handle, bytes)
   endif
   endfunction x_cache

   function x_matrices(who, handle, vm, pm) result(s)
   !< `fig_view3d_matrices` of a side.
   integer(int32), intent(in)    :: who      !< Side.
   integer(c_int), intent(in)    :: handle   !< View.
   real(c_double), intent(inout) :: vm(16), pm(16) !< Matrices.
   integer(c_int)                :: s        !< Status.

   if (who == 1_int32) then
      s = c_matrices(handle, vm, pm)
   else
      s = f_matrices(handle, vm, pm)
   endif
   endfunction x_matrices

   function x_widget(who, handle, drawn, rect) result(s)
   !< `fig_view3d_widget` of a side.
   integer(int32), intent(in)    :: who     !< Side.
   integer(c_int), intent(in)    :: handle  !< View.
   integer(c_int), intent(inout) :: drawn   !< Drawn.
   real(c_double), intent(inout) :: rect(4) !< Rectangle.
   integer(c_int)                :: s       !< Status.

   if (who == 1_int32) then
      s = c_widget(handle, drawn, rect)
   else
      s = f_widget(handle, drawn, rect)
   endif
   endfunction x_widget

   function x_overlay(who, handle, what, cube) result(s)
   !< `fig_view3d_overlay` of a side.
   integer(int32), intent(in) :: who          !< Side.
   integer(c_int), intent(in) :: handle, what !< Arguments.
   real(c_double), intent(in) :: cube(4)      !< The cube's rectangle.
   integer(c_int)             :: s            !< Status.

   if (who == 1_int32) then
      s = c_overlay(handle, what, cube)
   else
      s = f_overlay(handle, what, cube)
   endif
   endfunction x_overlay
endprogram figure_test_view3d_paths
