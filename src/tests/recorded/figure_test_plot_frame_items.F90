!< figure_test_plot_frame_items, the Fortran plot frame's lines, markers, scatter, stairs, stems, shaded areas, as
!< recorded.
program figure_test_plot_frame_items
!< figure_test_plot_frame_items, the Fortran plot frame's lines, markers, scatter, stairs, stems, shaded areas, as
!< recorded.
!<
!< szaghi/figure#15 P11, group (a), P27 (K12). Each case is a plot drawn by the Fortran frame (`pf_*` of
!< figure_plot_items, styles by `pf_spec`) on NF frames in one headless window, then 40 frames apart. Checked against
!< the values recorded from the frame where it equalled ImPlot's (figure_test_expect): the ranges of X1-Y1 on every
!< frame, to the bit; the last picture (|d| <= 2 on every channel, no pixel failing); every frame's draw data
!< (figure_test_drawdata: the window's draw commands, vertices and indices, and each command's offsets and count: the
!< batching, which the pictures do not see, szaghi/figure#16 S2). The cases:
!<
!< 1. lines with markers (circle, square, filled at FillAlpha 0.5, weight 2), given colours;
!< 2. a line's flags: Segments, Loop, SkipNaN (a NaN in the data), Shaded (to y = 0, FillAlpha 0.4);
!< 3. the twelve marker shapes, filled and outlined (scatter), and outlined only (MarkerFillColor transparent);
!< 4. scatter with automatic markers and colours (style 'dark': NextMarker, the colormap), one NoClip at the edges;
!< 5. stairs post and pre step, shaded stairs, stairs with markers (the clip expanded);
!< 6. stems from a reference, horizontal stems;
!< 7. shaded between two crossing curves, against a reference, against -inf and +inf (the plot's edges);
!< 8. the kinds: real32 lines, int32 and int64 abscissae, strided sections (every second element, reversed), values
!<    with xscale and xstart, a matrix's row;
!< 9. the fit of every item (no limits: the plot fits on its first frame), items NoFit and NoLegend;
!< 10. the decimation: a line and a shaded area of 400 000 points (M4 per pixel column), on a linear and a log x axis;
!< 11. a log y axis with markers and stairs;
!< 12. a hovered legend entry: the item's line twice as thick, its markers 1.25 times larger;
!< 13. past 16-bit indices (#16 S2): 30 000 filled and outlined circle markers and 30 000 segments, a third of the
!<     markers and half the segments outside the plot (culled), about a million vertices a frame: the draw commands
!<     split where ImPlot's `RenderPrimitivesEx` split them.
!<
!< The data given to the items are arrays or array sections, never elemental expressions of strided sections:
!< nvfortran 26.9 gives `xs(1::4) * 0.25` the extent of `xs` (41 for 11, the rest garbage), as an actual argument and
!< in an assignment to an allocatable (`af` builds them element by element).
!<
!< The captures are `figure_test_plot_frame_items.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: ieee_arithmetic, only : ieee_negative_inf, ieee_positive_inf, ieee_quiet_nan, ieee_value
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_plot_limits, pf_setup_axes, pf_setup_axes_limits
use figure_plot_items, only : pf_line, pf_scatter, pf_shaded, pf_spec, pf_stairs, pf_stems
use figure_test_drawdata, only : dd_snapshot, draw_data, expect_dd
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 13_int32   !< Cases.
integer(int32), parameter :: NF = 3_int32       !< Frames per case.
integer(int32), parameter :: NP = 41_int32      !< Points of a series.
integer(int32), parameter :: NBIG = 400000_int32 !< Points of a decimated series.
integer(int32), parameter :: NMANY = 30000_int32 !< Markers (and segments) of case 13.
! ImPlotMarker, ImPlot*Flags (implot.h): the integers figure_plot_items takes
integer(int32), parameter :: MK_AUTO = -1_int32, MK_CIRCLE = 0_int32, MK_SQUARE = 1_int32 !< Markers.
integer(int32), parameter :: FL_NO_LEGEND = 1_int32, FL_NO_FIT = 2_int32 !< ImPlotItemFlags.
integer(int32), parameter :: FL_SEGMENTS = 1024_int32, FL_LOOP = 2048_int32, FL_SKIP_NAN = 4096_int32 !< Line flags.
integer(int32), parameter :: FL_NO_CLIP = 8192_int32, FL_SHADED = 16384_int32 !< ...
integer(int32), parameter :: FL_SCATTER_NO_CLIP = 1024_int32 !< ImPlotScatterFlags_NoClip.
integer(int32), parameter :: FL_PRE_STEP = 1024_int32, FL_STAIRS_SHADED = 2048_int32 !< ImPlotStairsFlags.
integer(int32), parameter :: FL_HORIZONTAL = 1024_int32 !< ImPlotStemsFlags_Horizontal.
real(real64),   parameter :: C(4, 6) = reshape([0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64,  &
                                                0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64,  &
                                                0.35_real64, 0.75_real64, 0.40_real64, 1.0_real64,  &
                                                0.80_real64, 0.60_real64, 0.20_real64, 1.0_real64,  &
                                                0.55_real64, 0.35_real64, 0.75_real64, 1.0_real64,  &
                                                0.20_real64, 0.20_real64, 0.20_real64, 1.0_real64], [4, 6]) !< Colours.
real(real64),   parameter :: LEG_X = 90.0_real64  !< The pointer over case 12's first legend entry [pixels].
real(real64),   parameter :: LEG_Y = 40.0_real64  !< ...
real(real64),   parameter :: CLEAR(4) = [0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64] !< Transparent.
type(draw_data)           :: dd(NF)             !< Each frame's draw data.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, 4)  !< Series.
real(real32)              :: xs32(NP), ys32(NP) !< Single precision.
integer(int32)            :: xi32(NP)           !< int32 abscissae.
integer(int64)            :: xi64(NP)           !< int64 abscissae.
real(real64)              :: mat(3, NP)         !< A matrix (rows).
real(real64), allocatable :: xb(:), yb(:), yb2(:) !< The decimated series.
real(real64), allocatable :: xm(:), ym(:), xg(:), yg(:) !< Case 13's markers and segments.
real(real64)              :: yh(NP), xr(NP), yr(NP), yv(NP) !< Case 8's series (named: see the header on nvfortran).
real(real32)              :: y32s(NP), x32s(NP), y32b(NP) !< ...
real(real64)              :: lim(4, NF)         !< Ranges per frame.
integer(int32)            :: cs, f, s, i        !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.25_real64
   ys(i, 1) = sin(xs(i))
   ys(i, 2) = 0.6_real64 * cos(1.3_real64 * xs(i))
   ys(i, 3) = 0.3_real64 + 0.5_real64 * sin(0.7_real64 * xs(i) + 1.0_real64)
   ys(i, 4) = exp(0.25_real64 * xs(i))
   xs32(i) = real(xs(i), real32)
   ys32(i) = real(ys(i, 2), real32)
   xi32(i) = i - 1_int32
   xi64(i) = int(3_int32 * i, int64)
   mat(:, i) = [ys(i, 1), ys(i, 2), ys(i, 3)]
   yh(i) = ys(i, 1) * 0.5_real64
   xr(i) = xs(i) * 4.0_real64
   yr(i) = ys(i, 2) + 0.7_real64
   yv(i) = ys(i, 3) - 1.0_real64
   y32s(i) = ys32(i) - 0.5_real32
   x32s(i) = xs32(i) + 20.0_real32
   y32b(i) = ys32(i) - 0.3_real32
enddo
allocate(xm(NMANY), ym(NMANY), xg(2 * NMANY), yg(2 * NMANY))
do i = 1_int32, NMANY
   xm(i) = real(i - 1_int32, real64) * (3.0_real64 / real(NMANY, real64)) ! 0 to 3: the plot shows 0 to 2
   ym(i) = sin(xm(i) * 7.0_real64) + 0.2_real64 * cos(xm(i) * 131.0_real64)
   xg(2 * i - 1) = real(i - 1_int32, real64) * (4.0_real64 / real(NMANY, real64)) ! 0 to 4
   yg(2 * i - 1) = -1.0_real64
   xg(2 * i) = xg(2 * i - 1) + 0.01_real64
   yg(2 * i) = 0.5_real64 * sin(xg(2 * i) * 11.0_real64)
enddo
allocate(xb(NBIG), yb(NBIG), yb2(NBIG))
do i = 1_int32, NBIG
   xb(i) = 1.0_real64 + real(i - 1_int32, real64) * 1.0e-4_real64
   yb(i) = sin(xb(i) * 3.0_real64) + 0.3_real64 * sin(xb(i) * 401.0_real64)
   yb2(i) = yb(i) - 0.4_real64 - 0.2_real64 * cos(xb(i) * 57.0_real64)
enddo
do cs = 1_int32, NCASE
   if (cs == 4_int32) call app%set_style('dark')
   if (cs == 5_int32) call app%set_style('seal')
   lim = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_items: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame items', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(cs, f)
      call dd_snapshot(dd(f))
      call ig_end()
      if (f == NF) call test_capture(picture(cs), s)
      if (cs == 12_int32 .and. f == 1_int32) call test_mouse_move(LEG_X, LEG_Y)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_items: next_frame returned false headless'
   enddo
   call expect_case(cs)
enddo
call app%destroy()
call expect_done()

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges, the last picture, each frame's draw data.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), lim(:, fr))
   enddo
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
   real(real64)               :: nan, ninf, pinf !< Specials.
   real(real64)               :: yn(NP)  !< A series with a NaN.
   integer(int32)             :: m       !< Counter.
   character(len=12)          :: tag     !< A label.

   if (.not. begin(k)) return
   select case (k)
   case (1_int32)
      call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call line('circles', xs, ys(:, 1), lc=C(:, 1), lw=2.0_real64, mk=MK_CIRCLE, &
                ms=5.0_real64, fa=0.5_real64)
      call line('squares', xs, ys(:, 2), lc=C(:, 2), mk=MK_SQUARE, mfc=C(:, 3))
   case (2_int32)
      nan = ieee_value(nan, ieee_quiet_nan)
      yn = ys(:, 3)
      yn(17) = nan
      call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call line('segments', xs, ys(:, 1), lc=C(:, 1), fl=FL_SEGMENTS)
      call line('loop', af(xs(1:12), 0.5_real64, 2.0_real64), ys(1:12, 2), lc=C(:, 2), fl=FL_LOOP)
      call line('skip nan', xs, yn, lc=C(:, 3), fl=FL_SKIP_NAN)
      call line('nan', xs, af(yn, 1.0_real64, -0.6_real64), lc=C(:, 5))
      call line('shaded', xs, af(ys(:, 2), 0.5_real64, 0.0_real64), lc=C(:, 4), fa=0.4_real64, fl=FL_SHADED)
   case (3_int32)
      call limits(-1.0_real64, 12.0_real64, -1.0_real64, 2.5_real64)
      do m = 0_int32, 11_int32
         write(tag, '(A,I0)') 'm', m
         call scatter(trim(tag), [real(m, real64)], [1.5_real64], lc=C(:, 1 + mod(m, 6)), mk=m, ms=7.0_real64, &
                      mfc=C(:, 1 + mod(m + 3, 6)), lw=1.5_real64)
         write(tag, '(A,I0)') 'o', m
         call scatter(trim(tag), [real(m, real64)], [0.0_real64], lc=C(:, 1 + mod(m, 6)), mk=m, ms=6.0_real64, &
                      mfc=CLEAR)
      enddo
   case (4_int32)
      call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      do m = 1_int32, 4_int32
         write(tag, '(A,I0)') 'auto ', m
         call scatter(trim(tag), xs(m::4), af(ys(m::4, 1 + mod(m, 3)), 1.0_real64, 0.1_real64 * real(m, real64)), &
                      mk=MK_AUTO)
      enddo
      call scatter('no clip', [0.0_real64, 10.0_real64, 5.0_real64], [0.0_real64, 1.5_real64, -1.5_real64], &
                   ms=8.0_real64, fl=FL_SCATTER_NO_CLIP)
   case (5_int32)
      call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call stairs('post', xs(::4), ys(::4, 1), lc=C(:, 1), lw=2.0_real64)
      call stairs('pre', xs(::4), ys(::4, 2), lc=C(:, 2), fl=FL_PRE_STEP)
      call stairs('shaded', xs(::4), af(ys(::4, 3), 0.5_real64, 0.0_real64), lc=C(:, 3), fa=0.3_real64, &
                  fl=FL_STAIRS_SHADED)
      call stairs('marked', xs(::5), af(ys(::5, 1), 1.0_real64, -0.5_real64), lc=C(:, 4), mk=MK_CIRCLE, ms=4.0_real64)
   case (6_int32)
      call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call stems('stems', xs(::3), ys(::3, 1), ref=-0.25_real64, lc=C(:, 1), mk=MK_CIRCLE)
      call stems('horizontal', af(ys(::4, 2), 3.0_real64, 5.0_real64), af(xs(::4), 0.25_real64, -1.2_real64), &
                 ref=5.0_real64, lc=C(:, 2), mk=MK_SQUARE, fl=FL_HORIZONTAL)
   case (7_int32)
      ninf = ieee_value(ninf, ieee_negative_inf)
      pinf = ieee_value(pinf, ieee_positive_inf)
      call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call shaded2('between', xs, ys(:, 1), ys(:, 2), fc=C(:, 1), fa=0.5_real64)
      call shaded1('ref', xs(1:20), af(ys(1:20, 3), 1.0_real64, 0.4_real64), 0.6_real64, fc=C(:, 2), fa=0.5_real64)
      call shaded1('to bottom', xs(21:), af(ys(21:, 3), 1.0_real64, -0.6_real64), ninf, fc=C(:, 3), fa=0.4_real64)
      call shaded1('to top', xs(21:), af(ys(21:, 3), 1.0_real64, 0.6_real64), pinf, fc=C(:, 4), fa=0.4_real64)
   case (8_int32)
      call limits(0.0_real64, 40.0_real64, -1.5_real64, 1.5_real64)
      call kinds()
   case (9_int32)
      call line('fit line', af(xs, 2.0_real64, 0.0_real64), ys(:, 1), lc=C(:, 1), mk=MK_CIRCLE)
      call stems('fit stems', xs(::4), af(ys(::4, 2), 1.0_real64, 2.0_real64), ref=-3.0_real64, lc=C(:, 2))
      call shaded1('fit shaded', xs, ys(:, 3), 4.0_real64, fc=C(:, 3), fa=0.3_real64)
      call line('no fit', af(xs, 10.0_real64, 0.0_real64), af(ys(:, 4), 10.0_real64, 0.0_real64), lc=C(:, 4), &
                fl=FL_NO_FIT)
      call line('no legend', xs, af(ys(:, 2), 1.0_real64, -1.0_real64), lc=C(:, 5), fl=FL_NO_LEGEND)
   case (10_int32)
      call limits(1.0_real64, 41.0_real64, -2.0_real64, 2.0_real64)
      call line('decimated', xb, yb, lc=C(:, 1))
      call shaded2('decimated area', xb, yb, yb2, fc=C(:, 2), fa=0.4_real64)
   case (11_int32)
      call axes_log()
      call limits(0.0_real64, 10.0_real64, 0.5_real64, 20.0_real64)
      call line('exp', xs, ys(:, 4), lc=C(:, 1), mk=MK_CIRCLE, ms=3.0_real64)
      call stairs('steps', xs(::4), af(ys(::4, 4), 0.5_real64, 0.0_real64), lc=C(:, 2), fl=FL_STAIRS_SHADED, &
                  fa=0.3_real64)
   case (13_int32)
      call limits(0.0_real64, 2.0_real64, -1.5_real64, 1.5_real64)
      call scatter('many', xm, ym, lc=C(:, 1), mk=MK_CIRCLE, ms=2.0_real64, mfc=C(:, 2))
      call line('segments', xg, yg, lc=C(:, 3), fl=FL_SEGMENTS)
   case default
      call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call line('hovered', xs, ys(:, 1), lc=C(:, 1), mk=MK_SQUARE, ms=4.0_real64)
      call line('other', xs, ys(:, 2), lc=C(:, 2))
   endselect
   call finish(k, fr)
   endsubroutine draw_case

   subroutine kinds()
   !< Case 8: every kind of data.

   call pf_line('r32', xs32, ys32, spec=pf_spec(line_color=C(:, 1)))
   call pf_line('i32', xi32, yh, spec=pf_spec(line_color=C(:, 2)))
   call pf_scatter('i64', xi64(::2), ys(::2, 3), spec=pf_spec(marker_line_color=C(:, 3), marker=MK_CIRCLE))
   call pf_stairs('i32 r32', xi32(::3), y32s(::3), spec=pf_spec(line_color=C(:, 4)))
   call pf_line('reversed', xr(NP:1:-1), yr(NP:1:-1), &
                spec=pf_spec(line_color=C(:, 5)))
   call pf_line('values', yv, xscale=0.75_real64, xstart=2.0_real64, &
                spec=pf_spec(line_color=C(:, 6)))
   call pf_line('row', mat, 2_int32, xscale=0.5_real64, xstart=10.0_real64, spec=pf_spec(line_color=C(:, 1)))
   call pf_stems('stems i64', xi64(::4), ys(::4, 1), spec=pf_spec(line_color=C(:, 2), marker=MK_SQUARE))
   call pf_shaded('shaded r32', x32s, ys32, y32b, spec=pf_spec(fill_color=C(:, 3)))
   endsubroutine kinds

   function af(a, sc, off) result(r)
   !< a sc + off, element by element (an array, not an expression, given to the items: nvfortran 26.9 sizes an
   !< elemental expression of a strided section as its parent, see the header).
   real(real64), intent(in)  :: a(:)    !< Values.
   real(real64), intent(in)  :: sc, off !< Scale, offset.
   real(real64), allocatable :: r(:)    !< Result.
   integer(int32)            :: j       !< Counter.

   allocate(r(size(a)))
   do j = 1_int32, int(size(a), int32)
      r(j) = a(j) * sc + off
   enddo
   endfunction af

   function begin(k) result(visible)
   !< `pf_begin_plot`, 600 x 400, one ID per case.
   integer(int32), intent(in) :: k       !< Case.
   logical                    :: visible !< Plot visible.
   character(len=8)           :: tag     !< The case's number.

   write(tag, '(A,I0)') '##it', k
   visible = pf_begin_plot(trim(tag), width=600.0_real64, height=400.0_real64)
   endfunction begin

   subroutine axes_log()
   !< A log y axis.

   call pf_setup_axes('', '', yscale='log')
   endsubroutine axes_log

   subroutine limits(xmin, xmax, ymin, ymax)
   !< X1 and Y1's ranges, every frame.
   real(real64), intent(in) :: xmin, xmax, ymin, ymax !< Ranges.

   call pf_setup_axes_limits(xmin, xmax, ymin, ymax, always=.true.)
   endsubroutine limits

   subroutine line(label, x, y, lc, lw, fc, fa, mk, ms, mlc, mfc, fl)
   !< `pf_line` with a style.
   character(len=*), intent(in)           :: label    !< Label.
   real(real64),     intent(in)           :: x(:)     !< Abscissae.
   real(real64),     intent(in)           :: y(:)     !< Ordinates.
   real(real64),     intent(in), optional :: lc(4)    !< Line colour.
   real(real64),     intent(in), optional :: lw       !< Line weight.
   real(real64),     intent(in), optional :: fc(4)    !< Fill colour.
   real(real64),     intent(in), optional :: fa       !< Fill alpha.
   integer(int32),   intent(in), optional :: mk       !< Marker.
   real(real64),     intent(in), optional :: ms       !< Marker size.
   real(real64),     intent(in), optional :: mlc(4)   !< Markers' outline colour.
   real(real64),     intent(in), optional :: mfc(4)   !< Markers' fill colour.
   integer(int32),   intent(in), optional :: fl       !< Flags.

   call pf_line(label, x, y, spec=pf_spec(line_color=lc, line_weight=lw, fill_color=fc, fill_alpha=fa, marker=mk, &
                                          marker_size=ms, marker_line_color=mlc, marker_fill_color=mfc, flags=fl))
   endsubroutine line

   subroutine scatter(label, x, y, lc, lw, mk, ms, mfc, fl)
   !< `pf_scatter` with a style (the markers' outline colour `lc`).
   character(len=*), intent(in)           :: label  !< Label.
   real(real64),     intent(in)           :: x(:)   !< Abscissae.
   real(real64),     intent(in)           :: y(:)   !< Ordinates.
   real(real64),     intent(in), optional :: lc(4)  !< Markers' outline colour.
   real(real64),     intent(in), optional :: lw     !< Line weight.
   integer(int32),   intent(in), optional :: mk     !< Marker.
   real(real64),     intent(in), optional :: ms     !< Marker size.
   real(real64),     intent(in), optional :: mfc(4) !< Markers' fill colour.
   integer(int32),   intent(in), optional :: fl     !< Flags.

   call pf_scatter(label, x, y, spec=pf_spec(marker_line_color=lc, line_weight=lw, marker=mk, marker_size=ms, &
                                             marker_fill_color=mfc, flags=fl))
   endsubroutine scatter

   subroutine stairs(label, x, y, lc, lw, fa, mk, ms, fl)
   !< `pf_stairs` with a style.
   character(len=*), intent(in)           :: label !< Label.
   real(real64),     intent(in)           :: x(:)  !< Abscissae.
   real(real64),     intent(in)           :: y(:)  !< Ordinates.
   real(real64),     intent(in), optional :: lc(4) !< Line colour.
   real(real64),     intent(in), optional :: lw    !< Line weight.
   real(real64),     intent(in), optional :: fa    !< Fill alpha.
   integer(int32),   intent(in), optional :: mk    !< Marker.
   real(real64),     intent(in), optional :: ms    !< Marker size.
   integer(int32),   intent(in), optional :: fl    !< Flags.

   call pf_stairs(label, x, y, spec=pf_spec(line_color=lc, line_weight=lw, fill_alpha=fa, marker=mk, &
                                            marker_size=ms, flags=fl))
   endsubroutine stairs

   subroutine stems(label, x, y, ref, lc, mk, fl)
   !< `pf_stems` with a style.
   character(len=*), intent(in)           :: label !< Label.
   real(real64),     intent(in)           :: x(:)  !< Abscissae.
   real(real64),     intent(in)           :: y(:)  !< Ordinates.
   real(real64),     intent(in), optional :: ref   !< Base.
   real(real64),     intent(in), optional :: lc(4) !< Line colour.
   integer(int32),   intent(in), optional :: mk    !< Marker.
   integer(int32),   intent(in), optional :: fl    !< Flags.

   call pf_stems(label, x, y, ref=ref, spec=pf_spec(line_color=lc, marker=mk, flags=fl))
   endsubroutine stems

   subroutine shaded2(label, x, y1, y2, fc, fa)
   !< `pf_shaded` between two curves.
   character(len=*), intent(in)           :: label  !< Label.
   real(real64),     intent(in)           :: x(:)   !< Abscissae.
   real(real64),     intent(in)           :: y1(:)  !< First curve.
   real(real64),     intent(in)           :: y2(:)  !< Second curve.
   real(real64),     intent(in), optional :: fc(4)  !< Fill colour.
   real(real64),     intent(in), optional :: fa     !< Fill alpha.

   call pf_shaded(label, x, y1, y2, spec=pf_spec(fill_color=fc, fill_alpha=fa))
   endsubroutine shaded2

   subroutine shaded1(label, x, y, yref, fc, fa)
   !< `pf_shaded` against a reference line.
   character(len=*), intent(in)           :: label  !< Label.
   real(real64),     intent(in)           :: x(:)   !< Abscissae.
   real(real64),     intent(in)           :: y(:)   !< Curve.
   real(real64),     intent(in)           :: yref   !< Reference.
   real(real64),     intent(in), optional :: fc(4)  !< Fill colour.
   real(real64),     intent(in), optional :: fa     !< Fill alpha.

   call pf_shaded(label, x, y, yref, spec=pf_spec(fill_color=fc, fill_alpha=fa))
   endsubroutine shaded1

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
   name = 'figure_test_plot_frame_items.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_items
