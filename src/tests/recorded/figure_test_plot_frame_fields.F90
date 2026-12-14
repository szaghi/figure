!< figure_test_plot_frame_fields, the Fortran plot frame's heatmaps and histograms (1-D, 2-D), as recorded.
program figure_test_plot_frame_fields
!< figure_test_plot_frame_fields, the Fortran plot frame's heatmaps and histograms (1-D, 2-D), as recorded.
!<
!< szaghi/figure#15 P11, group (d), P27 (K12). Each case is a plot drawn by the Fortran frame (`pf_heatmap`,
!< `pf_histogram`, `pf_histogram2d` of figure_plot_items) on NF frames in one headless window, then 40 frames apart.
!< Checked against the values recorded from the frame where it equalled ImPlot's (figure_test_expect): the ranges of
!< X1-Y1 on every frame, to the bit; the histograms' `max_count`; the last picture (|d| <= 2 on every channel, no pixel
!< failing); every frame's draw data (figure_test_drawdata: the window's draw commands, vertices and indices, and each
!< command's offsets and count: the batching, which the pictures do not see, szaghi/figure#16 S2). The cases:
!<
!< 1. a heatmap, its scale from the data, Viridis, its values printed ('%.1f');
!< 2. a heatmap with a given scale in Jet, single precision;
!< 3. a constant heatmap (one rectangle of the map's first colour), beside a column-major one;
!< 4. a histogram, Sturges' bins over the values' range;
!< 5. a histogram of 20 bins over a given range, cumulative and density, horizontal;
!< 6. a histogram with NaN values, Scott's rule, bars 0.8 of a bin, NoOutliers and density;
!< 7. a 2-D histogram, default bins and range;
!< 8. a 2-D histogram of given bins and range, density, in Hot;
!< 9. the fit (no limits): a heatmap and a histogram;
!< 10. single precision histograms, 1-D and 2-D.
!<
!< The captures are `figure_test_plot_frame_fields.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use, intrinsic :: iso_fortran_env, only : int32, real32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_colormap, pf_end_plot, pf_plot_limits, pf_setup_axes_limits
use figure_plot_items, only : pf_heatmap, pf_histogram, pf_histogram2d, pf_spec
use figure_test_drawdata, only : dd_snapshot, draw_data, expect_dd
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 10_int32   !< Cases.
integer(int32), parameter :: NF = 3_int32       !< Frames per case.
integer(int32), parameter :: NV = 500_int32     !< Histogram values.
integer(int32), parameter :: FL_HORIZONTAL = 1024_int32, FL_CUMULATIVE = 2048_int32, FL_DENSITY = 4096_int32 !<
                                                                                        !< ImPlotHistogramFlags.
integer(int32), parameter :: FL_NO_OUTLIERS = 8192_int32 !< ImPlotHistogramFlags_NoOutliers.
integer(int32), parameter :: FL_HEAT_COL_MAJOR = 1024_int32 !< ImPlotHeatmapFlags_ColMajor.
integer(int32), parameter :: BIN_SCOTT = -4_int32 !< ImPlotBin_Scott.
type(draw_data)           :: dd(NF)             !< Each frame's draw data.
type(app_object)          :: app                !< Application.
real(real64)              :: field(6, 4), flat(3, 2) !< Heatmaps.
real(real32)              :: field32(5, 7)      !< ... single precision.
real(real64)              :: vals(NV), vx(NV), vy(NV) !< Histograms' values, points.
real(real32)              :: vals32(NV), vx32(NV), vy32(NV) !< ... single precision.
real(real64)              :: tops               !< The histogram's max_count (the last frame's).
real(real64)              :: lim(4, NF)         !< Ranges per frame.
integer(int32)            :: cs, f, s, i, j     !< Case, frame, status, counters.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do j = 1_int32, 4_int32
   do i = 1_int32, 6_int32
      field(i, j) = sin(0.7_real64 * real(i, real64)) * cos(0.5_real64 * real(j, real64)) * 10.0_real64
   enddo
enddo
flat = 2.5_real64
do j = 1_int32, 7_int32
   do i = 1_int32, 5_int32
      field32(i, j) = real(i * j, real32) * 0.1_real32
   enddo
enddo
do i = 1_int32, NV ! deterministic, spread values
   vals(i) = sin(real(i, real64) * 0.37_real64) * 3.0_real64 + cos(real(i, real64) * 0.11_real64)
   vx(i) = cos(real(i, real64) * 0.23_real64) * 2.0_real64 + 0.3_real64 * sin(real(i, real64) * 1.7_real64)
   vy(i) = sin(real(i, real64) * 0.19_real64) * 1.5_real64 + 0.2_real64 * cos(real(i, real64) * 2.3_real64)
enddo
vals32 = real(vals, real32)
vx32 = real(vx, real32)
vy32 = real(vy, real32)
do cs = 1_int32, NCASE
   lim = 0.0_real64
   tops = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_fields: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame fields', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(cs, f)
      call dd_snapshot(dd(f))
      call ig_end()
      if (f == NF) call test_capture(picture(cs), s)
   enddo
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_fields: next_frame returned false headless'
   enddo
   call expect_case(cs)
enddo
call app%destroy()
call expect_done()

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges, the max_count, the last picture, each frame's draw data.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), lim(:, fr))
   enddo
   write(label, '(A,I0,A)') 'case ', k, ' max_count'
   call expect(trim(label), tops)
   write(label, '(A,I0,A)') 'case ', k, ' picture'
   call expect_capture(trim(label), picture(k))
   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' draw data'
      call expect_dd(trim(label), dd(fr))
   enddo
   endsubroutine expect_case

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: nan, top !< A NaN, a max_count.
   real(real64)               :: vn(NV)   !< Values with NaNs.

   if (.not. begin(k)) return
   top = 0.0_real64
   select case (k)
   case (1_int32)
      call limits(0.0_real64, 6.0_real64, 0.0_real64, 4.0_real64)
      call pf_heatmap('field', field, 0.0_real64, 6.0_real64, 0.0_real64, 4.0_real64, label_format='%.1f')
   case (2_int32)
      call limits(-1.0_real64, 6.0_real64, -1.0_real64, 8.0_real64)
      call pf_heatmap('jet', field32, 0.0_real64, 5.0_real64, 0.0_real64, 7.0_real64, scale_min=0.5_real64, &
                      scale_max=3.0_real64, colormap=pf_colormap('Jet'))
   case (3_int32)
      call limits(0.0_real64, 8.0_real64, 0.0_real64, 4.0_real64)
      call pf_heatmap('flat', flat, 0.0_real64, 3.0_real64, 0.0_real64, 2.0_real64)
      call pf_heatmap('col major', field, 4.0_real64, 8.0_real64, 0.0_real64, 4.0_real64, &
                      spec=pf_spec(flags=FL_HEAT_COL_MAJOR))
   case (4_int32)
      call limits(-5.0_real64, 5.0_real64, 0.0_real64, 120.0_real64)
      call pf_histogram('sturges', vals, max_count=top)
   case (5_int32)
      call limits(0.0_real64, 1.2_real64, -5.0_real64, 5.0_real64)
      call pf_histogram('cumulative', vals, bins=20_int32, vmin=-4.0_real64, vmax=4.0_real64, max_count=top, &
                        spec=pf_spec(flags=ior(ior(FL_CUMULATIVE, FL_DENSITY), FL_HORIZONTAL)))
   case (6_int32)
      nan = ieee_value(nan, ieee_quiet_nan)
      vn = vals
      vn(::7) = nan
      call limits(-5.0_real64, 5.0_real64, 0.0_real64, 0.5_real64)
      call pf_histogram('scott', vn, bins=BIN_SCOTT, bar_scale=0.8_real64, max_count=top, vmin=-3.0_real64, &
                        vmax=3.0_real64, spec=pf_spec(flags=ior(FL_NO_OUTLIERS, FL_DENSITY)))
   case (7_int32)
      call limits(-3.0_real64, 3.0_real64, -2.0_real64, 2.0_real64)
      call pf_histogram2d('points', vx, vy, max_count=top)
   case (8_int32)
      call limits(-3.0_real64, 3.0_real64, -2.0_real64, 2.0_real64)
      call pf_histogram2d('hot', vx, vy, xbins=12_int32, ybins=8_int32, xmin=-2.5_real64, xmax=2.5_real64, &
                          ymin=-1.5_real64, ymax=1.5_real64, colormap=pf_colormap('Hot'), max_count=top, &
                          spec=pf_spec(flags=FL_DENSITY))
   case (9_int32)
      call pf_heatmap('fit field', field, -2.0_real64, 4.0_real64, 1.0_real64, 3.0_real64)
      call pf_histogram('fit histogram', vals, max_count=top)
   case default
      call limits(-5.0_real64, 5.0_real64, -3.0_real64, 120.0_real64)
      call pf_histogram('single', vals32, max_count=top)
      call pf_histogram2d('single 2d', vx32, vy32, colormap=pf_colormap('Viridis'))
   endselect
   tops = top
   call finish(k, fr)
   endsubroutine draw_case

   function begin(k) result(visible)
   !< `pf_begin_plot`, 600 x 400, one ID per case.
   integer(int32), intent(in) :: k       !< Case.
   logical                    :: visible !< Plot visible.
   character(len=8)           :: tag     !< The case's number.

   write(tag, '(A,I0)') '##fi', k
   visible = pf_begin_plot(trim(tag), width=600.0_real64, height=400.0_real64)
   endfunction begin

   subroutine limits(xmin, xmax, ymin, ymax)
   !< X1 and Y1's ranges, every frame.
   real(real64), intent(in) :: xmin, xmax, ymin, ymax !< Ranges.

   call pf_setup_axes_limits(xmin, xmax, ymin, ymax, always=.true.)
   endsubroutine limits

   subroutine finish(k, fr)
   !< The frame's ranges kept and the plot ended.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   if (k < 0_int32) return
   associate(v => lim(:, fr))
      call pf_plot_limits(v(1), v(2), v(3), v(4), 'x1', 'y1')
      call pf_end_plot()
   endassociate
   endsubroutine finish

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_fields.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_fields
