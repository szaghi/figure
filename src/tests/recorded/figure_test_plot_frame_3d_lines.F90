!< figure_test_plot_frame_3d_lines, the Fortran 3-D frame's lines and markers (figure_plot3d_items), as recorded.
program figure_test_plot_frame_3d_lines
!< figure_test_plot_frame_3d_lines, the Fortran 3-D frame's lines and markers (figure_plot3d_items), as recorded.
!<
!< szaghi/figure#15 P13, step 4, P27 (K12). Each case is a 3-D plot with lines and markers drawn by the Fortran frame
!< (`pf3_*`, figure_plot3d_items) on a few frames, the cases 40 frames apart, checked against the values recorded from
!< the frame where it equalled ImPlot3D drawn through FIGURE's API (figure_test_expect). Checked on every frame, to the
!< bit: the corners' and two points' pixels (the ranges after the fit), the pointer's ray and whether it is over the
!< plot; the last frame's picture at threshold 2 (no pixel failing; the first frame's, compared with ImPlot3D's too,
!< is not recorded: the data's size): the triangles depth-sorted as ImPlot3D sorts them, the legend. The cases:
!<
!< 1. a helix (a line, automatic colour) and markers on it (a scatter, automatic: circles), limits given;
!< 2. lines with flags: segments, a loop, a line skipping NaNs and one not (its segments at a NaN point give 8 triangles
!<    with a NaN depth, left out of the sort, as by FIGURE's ImPlot3D patch 0004), a line leaving the box
!<    (clipped), per-point colours, a thick line, a line with square markers;
!< 3. every marker shape (a scatter each), a fill alpha of 0.5, per-point colours and sizes;
!< 4. the first frame's fit to the data (no limits), single precision arrays, `equal`;
!< 5. hidden labels ('##'), an item without legend (NoLegend), the legend horizontal at the south-east.
!<
!< The state is compared within 1e-9 (the pixels, single-precision values, to the bit in effect; the pointer's ray in
!< double precision differs in its last bits between gfortran, nvfortran and ifx).
!<
!< The pictures are captured as `figure_test_plot_frame_3d_lines.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1
!< keeps them).
!<
!< szaghi/figure#16 S2: every frame's draw data are checked too (`figure_test_drawdata`: the window's draw commands,
!< vertices and indices, and each command's offsets and count): the batching, which the pictures do not see.
use, intrinsic :: iso_fortran_env, only : int32, real32, real64
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration, &
                   ImPlot3DItemFlags_NoLegend, ImPlot3DLineFlags_Loop, ImPlot3DLineFlags_Segments, &
                   ImPlot3DLineFlags_SkipNaN, ImPlot3DMarker_Square
use figure_plot3d_frame, only : pf3_begin_plot, pf3_end_plot, pf3_mouse_ray, pf3_plot_to_pixels, pf3_setup_axes, &
                                pf3_setup_legend
use figure_plot3d_items, only : pf3_line, pf3_scatter, pf3_spec
use figure_testing, only : test_capture, test_mouse_move
use figure_test_drawdata, only : dd_snapshot, draw_data, expect_dd
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32), parameter :: W = 640_int32     !< Display width [pixels].
integer(int32), parameter :: H = 480_int32     !< Display height [pixels].
integer(int32), parameter :: NCASE = 5_int32   !< Cases.
integer(int32), parameter :: NF = 3_int32      !< Frames per case.
integer(int32), parameter :: NP = 120_int32    !< Points of the helix.
integer(int32), parameter :: NSTATE = 27_int32 !< Values per frame: 8 corners (16), 2 points (4), the ray (6), over.
real(real64),   parameter :: TOL = 1.0e-9_real64 !< The state's tolerance: the ray's last bits differ by compiler.
real(real64),   parameter :: LIM1(6) = [-1.0_real64, 1.0_real64, -2.0_real64, 2.0_real64, 0.0_real64, 5.0_real64] !< Limits.
real(real64),   parameter :: RED(4) = [0.9_real64, 0.2_real64, 0.15_real64, 1.0_real64]  !< A colour.
real(real64),   parameter :: BLUE(4) = [0.2_real64, 0.4_real64, 0.95_real64, 1.0_real64] !< Another.
real(real64)              :: hx(NP), hy(NP), hz(NP) !< The helix.
real(real32)              :: sx(NP), sy(NP), sz(NP) !< The helix, single precision.
real(real64)              :: cols(4, NP)            !< Per-point colours.
real(real64)              :: sizes(NP)              !< Per-point sizes.
real(real64)              :: nx(12), ny(12), nz(12) !< A line with NaNs.
type(draw_data)           :: dd(NF)            !< Each frame's draw data.
type(app_object)          :: app               !< Application.
real(real64)              :: state(NSTATE, NF) !< Per frame.
integer(int32)            :: c, f, s, i        !< Case, frame, status, counter.
character(len=32)         :: label             !< A check's label.

! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_plot_frame_3d_lines_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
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
do c = 1_int32, NCASE
   state = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_lines: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame 3d lines', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call dd_snapshot(dd(f))
      call ig_end()
      if (f == NF) call test_capture(picture(c), s)
   enddo
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_lines: next_frame returned false headless'
   enddo
   do f = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', c, ' frame ', f, ' state'
      call expect(trim(label), state(:, f), tol=TOL)
   enddo
   write(label, '(A,I0,A)') 'case ', c, ' picture'
   call expect_capture(trim(label), picture(c))
   do f = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', c, ' frame ', f, ' draw data'
      call expect_dd(trim(label), dd(f))
   enddo
enddo
call app%destroy()
call expect_done()

contains
   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: j     !< Marker.
   character(len=8)           :: lab   !< A label.

   select case (k)
   case (1_int32)
      if (.not. pf3_begin_plot('Helix', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=20.0_real64, azimuth=30.0_real64)
      call pf3_line('helix', hx, hy, hz)
      call pf3_scatter('points', hx(::6), hy(::6), hz(::6))
   case (2_int32)
      if (.not. pf3_begin_plot('Flags', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=35.0_real64, azimuth=-40.0_real64)
      call pf3_line('segments', hx(1:40), hy(1:40), hz(1:40), spec=pf3_spec(flags=ImPlot3DLineFlags_Segments))
      call pf3_line('loop', hx(41:60), hy(41:60), hz(41:60) + 1.0_real64, &
                    spec=pf3_spec(flags=ImPlot3DLineFlags_Loop, line_color=RED))
      call pf3_line('skip', nx, ny, nz, spec=pf3_spec(flags=ImPlot3DLineFlags_SkipNaN, line_weight=3.0_real64))
      call pf3_line('nan', nx, ny + 0.3_real64, nz, spec=pf3_spec(line_color=BLUE))
      call pf3_line('out', 1.5_real64 * hx(61:100), hy(61:100), hz(61:100) - 1.5_real64, colors=cols(:, 61:100))
      call pf3_line('squares', hx(101:), hy(101:), hz(101:) - 4.0_real64, &
                    spec=pf3_spec(marker=ImPlot3DMarker_Square, marker_size=5.0_real64))
   case (3_int32)
      if (.not. pf3_begin_plot('Markers', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=25.0_real64, azimuth=50.0_real64)
      do j = 0_int32, 9_int32
         write(lab, '(A,I0)') 'm', j
         call pf3_scatter(trim(lab), hx(j * 10 + 1:j * 10 + 3), hy(j * 10 + 1:j * 10 + 3), &
                          hz(j * 10 + 1:j * 10 + 3), spec=pf3_spec(marker=j, marker_size=6.0_real64, &
                          fill_alpha=0.5_real64))
      enddo
      call pf3_scatter('colours', hx(101:), hy(101:), hz(101:) - 4.0_real64, colors=cols(:, 101:), &
                       sizes=sizes(101:))
   case (4_int32)
      if (.not. pf3_begin_plot('Fit', width=600.0_real64, height=440.0_real64, equal=.true.)) return
      call pf3_setup_axes('x', 'y', 'z', elevation=15.0_real64, azimuth=-70.0_real64)
      call pf3_line('single', sx, sy, sz)
   case default
      if (.not. pf3_begin_plot('##legend', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=20.0_real64, azimuth=30.0_real64)
      call pf3_setup_legend(location='se', horizontal=.true.)
      call pf3_line('##hidden', hx(1:40), hy(1:40), hz(1:40))
      call pf3_line('shown##1', hx(41:80), hy(41:80), hz(41:80))
      call pf3_line('none', hx(81:), hy(81:), hz(81:), spec=pf3_spec(flags=ImPlot3DItemFlags_NoLegend))
      call pf3_scatter('dots', hx(::10), hy(::10), hz(::10))
   endselect
   call measure(state(:, fr))
   call pf3_end_plot()
   endsubroutine draw_case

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
   name = 'figure_test_plot_frame_3d_lines.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_3d_lines
