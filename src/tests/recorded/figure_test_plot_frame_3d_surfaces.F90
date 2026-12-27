!< figure_test_plot_frame_3d_surfaces, the Fortran 3-D frame's triangles, quads, surfaces, meshes, images, texts, as
!< recorded.
program figure_test_plot_frame_3d_surfaces
!< figure_test_plot_frame_3d_surfaces, the Fortran 3-D frame's triangles, quads, surfaces, meshes, images, texts, as
!< recorded.
!<
!< szaghi/figure#15 P13, step 5, P27 (K12). Each case is a 3-D plot drawn by the Fortran frame (`pf3_*`,
!< figure_plot3d_items) on a few frames, then 40 frames apart. Checked against the values recorded from the frame where
!< it equalled ImPlot3D's (figure_test_expect), on every frame, to the bit: the corners' and two points' pixels (the
!< ranges after the fit), the pointer's ray and whether it is over the plot; the pictures of the last and first frames
!< (|d| <= 2, no pixel failing); every frame's draw data (figure_test_drawdata: the window's draw commands, vertices and
!< indices, and each command's offsets and count: the batching, which the pictures do not see, szaghi/figure#16 S2).
!< The cases:
!<
!< 1. triangles and quads crossing each other (the depth sort), their edges in a line colour, markers on the quads;
!< 2. a surface over a rectilinear grid (Viridis, the data's range), a surface over a polar grid (Plasma, a given
!<    scale, a fill alpha of 0.7, its grid lines), a flat surface (the widened range);
!< 3. a mesh (an octahedron) with a fill and a line colour, a mesh with the colormap's colour (no edges: automatic
!<    line colour), single precision;
!< 4. an image on the floor and one standing (a 4 x 4 texture, a tint), texts (an angle, an offset, one outside the
!<    box: not drawn), the first frame's fit to the images' corners.
!<
!< The captures are `figure_test_plot_frame_3d_surfaces.*.png.tmp`, removed once checked
!< (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int8, int32, real32, real64
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, texture_object, ImGuiWindowFlags_NoDecoration
use figure_plot3d_frame, only : pf3_begin_plot, pf3_end_plot, pf3_mouse_ray, pf3_plot_to_pixels, pf3_setup_axes
use figure_plot3d_items, only : pf3_triangles, pf3_quads, pf3_surface, pf3_mesh, pf3_image, pf3_text, pf3_spec
use figure_test_drawdata, only : dd_snapshot, draw_data, expect_dd
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32     !< Display width [pixels].
integer(int32), parameter :: H = 480_int32     !< Display height [pixels].
integer(int32), parameter :: NCASE = 4_int32   !< Cases.
integer(int32), parameter :: NF = 3_int32      !< Frames of a case.
integer(int32), parameter :: MK_DIAMOND = 2_int32 !< ImPlot3DMarker_Diamond.
integer(int32), parameter :: CM_PLASMA = 5_int32  !< ImPlotColormap_Plasma.
integer(int32), parameter :: NP = 120_int32    !< Points of the helix.
integer(int32), parameter :: NSTATE = 27_int32 !< Values per frame: 8 corners (16), 2 points (4), the ray (6), over.
real(real64),   parameter :: LIM1(6) = [-1.0_real64, 1.0_real64, -2.0_real64, 2.0_real64, 0.0_real64, 5.0_real64] !< Limits.
real(real64),   parameter :: RED(4) = [0.9_real64, 0.2_real64, 0.15_real64, 1.0_real64]  !< A colour.
real(real64),   parameter :: BLUE(4) = [0.2_real64, 0.4_real64, 0.95_real64, 1.0_real64] !< Another.
real(real64)              :: hx(NP), hy(NP), hz(NP) !< The helix.
real(real32)              :: sx(NP), sy(NP), sz(NP) !< The helix, single precision.
real(real64)              :: cols(4, NP)            !< Per-point colours.
real(real64)              :: sizes(NP)              !< Per-point sizes.
real(real64)              :: nx(12), ny(12), nz(12) !< A line with NaNs.
real(real64)              :: tx(9), ty(9), tz(9), qx(8), qy(8), qz(8) !< Triangles, quads.
real(real64)              :: gx(24), gy(20), gz(24, 20)  !< A rectilinear surface.
real(real64)              :: px(16, 12), py(16, 12), pz(16, 12), fz(6, 5) !< A polar one, a flat one.
real(real64)              :: ox(6), oy(6), oz(6)         !< An octahedron.
real(real32)              :: sox(6), soy(6), soz(6)      !< ... single precision.
integer(int32)            :: otri(3, 8)                  !< Its faces.
real(real64)              :: floor(3, 4), wall(3, 4)     !< Images' corners.
type(texture_object)      :: tex                         !< The image.
integer(int32)            :: ii, jj                      !< Counters.
type(draw_data)           :: dd(NF)            !< Each frame's draw data.
type(app_object)          :: app               !< Application.
real(real64)              :: state(NSTATE, NF) !< Per frame.
integer(int32)            :: c, f, s, i        !< Case, frame, status, counter.

! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_plot_frame_3d_surfaces_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
call make_texture()
do i = 1_int32, NP
   hx(i) = 0.8_real64 * cos(real(i, real64) * 0.15_real64)
   hy(i) = 1.6_real64 * sin(real(i, real64) * 0.15_real64)
   hz(i) = real(i, real64) * 0.04_real64
   cols(:, i) = [real(i, real64) / real(NP, real64), 0.5_real64, 1.0_real64 - real(i, real64) / real(NP, real64), &
                 1.0_real64]
   sizes(i) = 2.0_real64 + mod(real(i, real64), 5.0_real64)
enddo
sx = real(hx, real32)
sy = real(hy, real32)
sz = real(hz * 2.0_real64, real32)
do i = 1_int32, 12_int32
   nx(i) = -0.9_real64 + real(i, real64) * 0.15_real64
   ny(i) = 1.5_real64 * sin(real(i, real64))
   nz(i) = 2.5_real64 + cos(real(i, real64))
enddo
nx(5) = ieee_value(1.0_real64, ieee_quiet_nan)
nz(9) = ieee_value(1.0_real64, ieee_quiet_nan)
tx = [-0.8_real64, 0.8_real64, 0.0_real64, -0.6_real64, 0.6_real64, 0.1_real64, -1.0_real64, 0.2_real64, 0.9_real64]
ty = [-1.5_real64, -1.0_real64, 1.6_real64, 1.2_real64, 1.4_real64, -1.8_real64, 0.0_real64, -0.4_real64, 1.0_real64]
tz = [0.5_real64, 4.0_real64, 2.0_real64, 3.5_real64, 0.8_real64, 2.2_real64, 1.0_real64, 4.6_real64, 2.8_real64]
qx = [-0.9_real64, 0.9_real64, 0.9_real64, -0.9_real64, -0.5_real64, -0.5_real64, 0.5_real64, 0.5_real64]
qy = [0.2_real64, 0.2_real64, 0.2_real64, 0.2_real64, -1.8_real64, 1.8_real64, 1.8_real64, -1.8_real64]
qz = [0.5_real64, 0.5_real64, 4.5_real64, 4.5_real64, 2.5_real64, 2.5_real64, 2.5_real64, 2.5_real64]
do ii = 1_int32, 24_int32
   gx(ii) = -1.0_real64 + real(ii - 1_int32, real64) * (2.0_real64 / 23.0_real64)
enddo
do jj = 1_int32, 20_int32
   gy(jj) = -2.0_real64 + real(jj - 1_int32, real64) * (4.0_real64 / 19.0_real64)
   do ii = 1_int32, 24_int32
      gz(ii, jj) = 2.5_real64 + 2.0_real64 * sin(2.5_real64 * gx(ii)) * cos(1.2_real64 * gy(jj))
   enddo
enddo
do jj = 1_int32, 12_int32
   do ii = 1_int32, 16_int32
      px(ii, jj) = (0.15_real64 + 0.05_real64 * real(jj, real64)) * cos(real(ii, real64) * 0.4_real64)
      py(ii, jj) = 2.0_real64 * (0.15_real64 + 0.05_real64 * real(jj, real64)) * sin(real(ii, real64) * 0.4_real64)
      pz(ii, jj) = 1.0_real64 + 0.3_real64 * real(jj, real64)
   enddo
enddo
fz = 3.0_real64
ox = [1.0_real64, -1.0_real64, 0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64]
oy = [0.0_real64, 0.0_real64, 1.5_real64, -1.5_real64, 0.0_real64, 0.0_real64]
oz = [2.5_real64, 2.5_real64, 2.5_real64, 2.5_real64, 4.5_real64, 0.5_real64]
sox = real(ox * 0.5_real64, real32)
soy = real(oy * 0.5_real64, real32)
soz = real(oz, real32)
otri = reshape([1, 3, 5, 3, 2, 5, 2, 4, 5, 4, 1, 5, 3, 1, 6, 2, 3, 6, 4, 2, 6, 1, 4, 6], [3, 8])
floor = reshape([-0.8_real64, -1.5_real64, 0.2_real64, 0.8_real64, -1.5_real64, 0.2_real64, 0.8_real64, 1.5_real64, &
                 0.2_real64, -0.8_real64, 1.5_real64, 0.2_real64], [3, 4])
wall = reshape([-0.8_real64, 1.0_real64, 0.5_real64, 0.8_real64, 1.0_real64, 0.5_real64, 0.8_real64, 1.0_real64, &
                3.5_real64, -0.8_real64, 1.0_real64, 3.5_real64], [3, 4])
do c = 1_int32, NCASE
   state = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_surfaces: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame 3d surfaces', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call dd_snapshot(dd(f))
      call ig_end()
      if (f == NF) call test_capture(picture(c), s)
      if (f == 1_int32) call test_capture(picture(10_int32 + c), s)
   enddo
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_surfaces: next_frame returned false headless'
   enddo
   call expect_case(c)
enddo
call app%destroy()
call expect_done()

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's state, the last and first pictures, each frame's draw data.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' state'
      call expect_close(trim(label), state(:, fr))
   enddo
   write(label, '(A,I0,A)') 'case ', k, ' picture 1'
   call expect_capture(trim(label), picture(k))
   write(label, '(A,I0,A)') 'case ', k, ' picture 2'
   call expect_capture(trim(label), picture(10_int32 + k))
   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' draw data'
      call expect_dd(trim(label), dd(fr))
   enddo
   endsubroutine expect_case

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   associate(v => state(:, fr))
      select case (k)
      case (1_int32)
         if (.not. pf3_begin_plot('Polygons', width=600.0_real64, height=440.0_real64)) return
         call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=25.0_real64, azimuth=35.0_real64)
         call pf3_triangles('triangles', tx, ty, tz, spec=pf3_spec(line_color=RED, line_weight=2.0_real64))
         call pf3_quads('quads', qx, qy, qz, spec=pf3_spec(fill_alpha=0.8_real64, marker=MK_DIAMOND))
      case (2_int32)
         if (.not. pf3_begin_plot('Surfaces', width=600.0_real64, height=440.0_real64)) return
         call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=30.0_real64, azimuth=-55.0_real64)
         call pf3_surface('rectilinear', gx, gy, gz)
         call pf3_surface('polar', px, py, pz, colormap=CM_PLASMA, scale_min=1.0_real64, &
                          scale_max=5.0_real64, spec=pf3_spec(fill_alpha=0.7_real64, line_color=BLUE))
         call pf3_surface('flat', gx(1:6), gy(1:5), fz)
      case (3_int32)
         if (.not. pf3_begin_plot('Meshes', width=600.0_real64, height=440.0_real64)) return
         call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=20.0_real64, azimuth=60.0_real64)
         call pf3_mesh('octahedron', ox, oy, oz, otri, spec=pf3_spec(fill_color=BLUE, line_color=RED))
         call pf3_mesh('small', sox, soy, soz, otri)
      case default
         if (.not. pf3_begin_plot('Images', width=600.0_real64, height=440.0_real64)) return
         call pf3_setup_axes('x', 'y', 'z', elevation=25.0_real64, azimuth=-30.0_real64)
         call pf3_image('floor', tex, floor)
         call pf3_image('wall', tex, wall, tint=[1.0_real64, 0.8_real64, 0.6_real64, 0.9_real64])
         call pf3_text('origin', 0.0_real64, 0.0_real64, 0.2_real64)
         call pf3_text('turned', 0.5_real64, 1.0_real64, 2.0_real64, angle=0.6_real64, offset=[10.0_real64, -4.0_real64])
         call pf3_text('outside', 9.0_real64, 0.0_real64, 2.0_real64)
      endselect
      call measure(v)
      call pf3_end_plot()
   endassociate
   endsubroutine draw_case

   subroutine make_texture()
   !< A 4 x 4 checker of two colours (bytes below 128: int8).
   integer(int8)  :: rgba(4, 4, 4) !< Pixels.
   integer(int32) :: i, j, st      !< Pixel, status.

   call tex%init(4_int32, 4_int32, smooth=.false.)
   do j = 1_int32, 4_int32
      do i = 1_int32, 4_int32
         if (mod(i + j, 2_int32) == 0_int32) then
            rgba(1, i, j) = 120_int8
            rgba(2, i, j) = 30_int8
            rgba(3, i, j) = 20_int8
         else
            rgba(1, i, j) = 20_int8
            rgba(2, i, j) = 45_int8
            rgba(3, i, j) = 110_int8
         endif
         rgba(4, i, j) = 127_int8
      enddo
   enddo
   call tex%update(rgba, stat=st)
   endsubroutine make_texture

   subroutine measure(v)
   !< The state of the plot being declared: corners' and points' pixels, the pointer's ray.
   real(real64), intent(out) :: v(NSTATE) !< State.
   real(real64)              :: o(3), d(3) !< Ray.
   real(real64)              :: q(3)      !< A point.
   integer(int32)            :: j         !< Corner.
   logical                   :: over      !< Over the plot.

   do j = 0_int32, 7_int32 ! the box of LIM1 (the ranges of cases 1-4, a point of the others')
      q(1) = LIM1(1)
      if (iand(j, 1_int32) /= 0_int32) q(1) = LIM1(2)
      q(2) = LIM1(3)
      if (iand(j, 2_int32) /= 0_int32) q(2) = LIM1(4)
      q(3) = LIM1(5)
      if (iand(j, 4_int32) /= 0_int32) q(3) = LIM1(6)
      call to_pixels(q, v(2_int32 * j + 1_int32), v(2_int32 * j + 2_int32))
   enddo
   q(1) = 0.3_real64
   q(2) = -0.7_real64
   q(3) = 1.1_real64
   call to_pixels(q, v(17), v(18))
   q(1) = 0.25_real64
   q(2) = 0.5_real64
   q(3) = 0.75_real64
   call to_pixels(q, v(19), v(20))
   over = pf3_mouse_ray(o, d)
   v(21:23) = o
   v(24:26) = d
   v(27) = merge(1.0_real64, 0.0_real64, over)
   endsubroutine measure

   subroutine to_pixels(q, px, py)
   !< A point's pixel.
   real(real64), intent(in)  :: q(3)   !< Point.
   real(real64), intent(out) :: px, py !< Pixel.

   call pf3_plot_to_pixels(q(1), q(2), q(3), px, py)
   endsubroutine to_pixels

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_3d_surfaces.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_3d_surfaces
