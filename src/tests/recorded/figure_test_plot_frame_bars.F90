!< figure_test_plot_frame_bars, the Fortran plot frame's bars, bar groups, error bars and infinite lines, as recorded.
program figure_test_plot_frame_bars
!< figure_test_plot_frame_bars, the Fortran plot frame's bars, bar groups, error bars and infinite lines, as recorded.
!<
!< szaghi/figure#15 P11, group (b), P27 (K12). Each case is a plot drawn by the Fortran frame (`pf_*` of
!< figure_plot_items, styles by `pf_spec`) on NF frames in one headless window, then 40 frames apart. Checked against
!< the values recorded from the frame where it equalled ImPlot's (figure_test_expect): the ranges of X1-Y1 on every
!< frame, to the bit; the last picture (|d| <= 2 on every channel, no pixel failing); every frame's draw data
!< (figure_test_drawdata: the window's draw commands, vertices and indices, and each command's offsets and count: the
!< batching, which the pictures do not see, szaghi/figure#16 S2). The cases:
!<
!< 1. bars with a fill and an outline of another colour (weight 2), and automatic bars (fill and outline one colour:
!<    no outline);
!< 2. horizontal bars (`ImPlotBarsFlags_Horizontal`), FillAlpha 0.5;
!< 3. bars narrower than a pixel (widened to one);
!< 4. bar groups side by side, the plot's colours; then with the colormap Viridis;
!< 5. stacked bar groups with negative values, vertical and horizontal;
!< 6. stacked bar groups with the first item hidden (`hide_next_item`: `IsItemHidden` skips its values);
!< 7. error bars, symmetric and asymmetric, the text colour; horizontal ones of a given colour, weight 2, whiskers 8;
!< 8. infinite lines, vertical (real64) and horizontal (int32);
!< 9. the fit (no limits): bars (their half widths), error bars (their ends), infinite lines (x only);
!< 10. the kinds: real32 bars, int32 and int64 positions, real32 bar groups, int64 error bars' abscissae.
!<
!< The data given to the items are arrays or array sections, never elemental expressions of strided sections
!< (nvfortran 26.9 sizes those as their parent: figure_test_plot_frame_items' header).
!<
!< The captures are `figure_test_plot_frame_bars.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_colormap, pf_end_plot, pf_hide_next_item, pf_plot_limits, &
                              pf_setup_axes_limits
use figure_plot_items, only : pf_bar_groups, pf_bars, pf_error_bars, pf_inf_lines, pf_spec
use figure_test_drawdata, only : dd_snapshot, draw_data, expect_dd
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 10_int32   !< Cases.
integer(int32), parameter :: NF = 3_int32       !< Frames per case.
integer(int32), parameter :: NB = 8_int32       !< Bars.
integer(int32), parameter :: FL_HORIZONTAL = 1024_int32 !< ImPlotBarsFlags_Horizontal (ImPlotErrorBarsFlags_...).
real(real64),   parameter :: C(4, 4) = reshape([0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64,  &
                                                0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64,  &
                                                0.35_real64, 0.75_real64, 0.40_real64, 1.0_real64,  &
                                                0.20_real64, 0.20_real64, 0.20_real64, 1.0_real64], [4, 4]) !< Colours.
type(draw_data)           :: dd(NF)             !< Each frame's draw data.
type(app_object)          :: app                !< Application.
real(real64)              :: bx(NB), by(NB), by2(NB), err(NB), errh(NB) !< Bars, errors.
real(real32)              :: bx32(NB), by32(NB) !< Single precision.
integer(int32)            :: bxi32(NB)          !< int32 positions.
integer(int64)            :: bxi64(NB)          !< int64 positions.
real(real64)              :: groups(4, 3)       !< values(group, item).
real(real64)              :: signed(4, 3)       !< ... with negatives.
real(real32)              :: groups32(4, 3)     !< ... single precision.
real(real64)              :: vlines(3), tiny_x(NB) !< Infinite lines' positions, narrow bars' positions.
integer(int32)            :: hlines(2)          !< ... horizontal, integer.
character(len=8)          :: names(3)           !< Bar groups' labels.
real(real64)              :: lim(4, NF)         !< Ranges per frame.
integer(int32)            :: cs, f, s, i        !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NB
   bx(i) = real(i, real64)
   by(i) = 1.5_real64 + sin(real(i, real64))
   by2(i) = 0.5_real64 * cos(real(i, real64))
   err(i) = 0.1_real64 + 0.05_real64 * real(i, real64)
   errh(i) = 0.3_real64 - 0.02_real64 * real(i, real64)
   bx32(i) = real(bx(i), real32)
   by32(i) = real(by(i), real32)
   bxi32(i) = 2_int32 * i
   bxi64(i) = int(i, int64)
   tiny_x(i) = 1.0_real64 + 0.01_real64 * real(i, real64)
enddo
groups = reshape([1.0_real64, 2.0_real64, 3.0_real64, 2.5_real64, 0.5_real64, 1.5_real64, 2.0_real64, 1.0_real64, &
                  2.0_real64, 1.0_real64, 0.5_real64, 3.0_real64], [4, 3])
signed = reshape([1.0_real64, -2.0_real64, 3.0_real64, -0.5_real64, 0.5_real64, 1.5_real64, -2.0_real64, 1.0_real64, &
                  -1.0_real64, 1.0_real64, 0.5_real64, -3.0_real64], [4, 3])
groups32 = real(groups, real32) * 0.5_real32
names = ['alpha', 'beta ', 'gamma']
vlines = [2.5_real64, 4.0_real64, 6.25_real64]
hlines = [1_int32, 2_int32]
do cs = 1_int32, NCASE
   lim = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_bars: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame bars', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(cs, f)
      call dd_snapshot(dd(f))
      call ig_end()
      if (f == NF) call test_capture(picture(cs), s)
   enddo
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_bars: next_frame returned false headless'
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

   if (.not. begin(k)) return
   select case (k)
   case (1_int32)
      call limits(0.0_real64, 9.0_real64, -1.0_real64, 3.0_real64)
      call bars('outlined', bx, by, 0.6_real64, fc=C(:, 1), lc=C(:, 4), lw=2.0_real64)
      call bars('auto', bx, by2, 0.3_real64)
   case (2_int32)
      call limits(-1.0_real64, 3.0_real64, 0.0_real64, 9.0_real64)
      call bars('horizontal', by, bx, 0.5_real64, fc=C(:, 2), fa=0.5_real64, fl=FL_HORIZONTAL)
   case (3_int32)
      call limits(0.0_real64, 9.0_real64, -1.0_real64, 3.0_real64)
      call bars('narrow', tiny_x, by, 0.001_real64, fc=C(:, 3))
      call bars('wide', bx(5:), by(5:), 0.9_real64, fc=C(:, 1), lc=C(:, 2))
   case (4_int32)
      call limits(-0.5_real64, 3.5_real64, 0.0_real64, 3.5_real64)
      call groups_(names, groups, gs=0.5_real64)
      call groups_(['v1', 'v2', 'v3'], groups, gs=0.8_real64, sh=0.1_real64, viridis=.true.)
   case (5_int32)
      call limits(-1.0_real64, 4.0_real64, -4.0_real64, 5.0_real64)
      call groups_(names, signed, stacked=.true.)
      call groups_(['h1', 'h2', 'h3'], signed, stacked=.true., horizontal=.true., gs=0.4_real64, sh=0.2_real64)
   case (6_int32)
      call limits(-1.0_real64, 4.0_real64, 0.0_real64, 7.0_real64)
      call hide()
      call groups_(names, groups, stacked=.true.)
   case (7_int32)
      call limits(0.0_real64, 9.0_real64, -1.0_real64, 3.5_real64)
      call bars('bars', bx, by, 0.5_real64, fc=C(:, 3), fa=0.4_real64)
      call errors('symmetric', bx, by, err)
      call errors('asymmetric', bx, by2, err, high=errh, lc=C(:, 1))
      call errors('horizontal', bx, by, errh, lc=C(:, 2), lw=2.0_real64, sz=8.0_real64, horizontal=.true.)
   case (8_int32)
      call limits(0.0_real64, 9.0_real64, -1.0_real64, 3.0_real64)
      call inf_v('vertical', vlines)
      call inf_h('horizontal', hlines)
   case (9_int32)
      call bars('fit bars', bx, by, 0.7_real64, fc=C(:, 1))
      call errors('fit errors', bx, by, err)
      call inf_v('fit lines', [-2.0_real64, 12.0_real64])
   case default
      call limits(0.0_real64, 17.0_real64, -1.0_real64, 3.0_real64)
      call kinds()
   endselect
   call finish(k, fr)
   endsubroutine draw_case

   subroutine kinds()
   !< Case 10: every kind of data.

   call pf_bars('r32', bx32, by32, 0.4_real64, spec=pf_spec(fill_color=C(:, 1)))
   call pf_bars('i32', bxi32, by2, 0.4_real64, spec=pf_spec(fill_color=C(:, 2)))
   call pf_bars('i64', bxi64, by2, 0.2_real64, spec=pf_spec(fill_color=C(:, 3)))
   call pf_error_bars('errors i64', bxi64, by, err, spec=pf_spec(line_color=C(:, 4)))
   call pf_bar_groups(names, groups32, shift=10.0_real64)
   call pf_inf_lines('i64 lines', bxi64(::3))
   endsubroutine kinds

   function begin(k) result(visible)
   !< `pf_begin_plot`, 600 x 400, one ID per case.
   integer(int32), intent(in) :: k       !< Case.
   logical                    :: visible !< Plot visible.
   character(len=8)           :: tag     !< The case's number.

   write(tag, '(A,I0)') '##ba', k
   visible = pf_begin_plot(trim(tag), width=600.0_real64, height=400.0_real64)
   endfunction begin

   subroutine limits(xmin, xmax, ymin, ymax)
   !< X1 and Y1's ranges, every frame.
   real(real64), intent(in) :: xmin, xmax, ymin, ymax !< Ranges.

   call pf_setup_axes_limits(xmin, xmax, ymin, ymax, always=.true.)
   endsubroutine limits

   subroutine hide()
   !< `pf_hide_next_item`.

   call pf_hide_next_item()
   endsubroutine hide

   subroutine bars(label, x, y, bar_size, fc, lc, lw, fa, fl)
   !< `pf_bars` with a style.
   character(len=*), intent(in)           :: label    !< Label.
   real(real64),     intent(in)           :: x(:)     !< Positions.
   real(real64),     intent(in)           :: y(:)     !< Heights.
   real(real64),     intent(in)           :: bar_size !< Width.
   real(real64),     intent(in), optional :: fc(4)    !< Fill colour.
   real(real64),     intent(in), optional :: lc(4)    !< Line colour.
   real(real64),     intent(in), optional :: lw       !< Line weight.
   real(real64),     intent(in), optional :: fa       !< Fill alpha.
   integer(int32),   intent(in), optional :: fl       !< Flags.

   call pf_bars(label, x, y, bar_size, spec=pf_spec(fill_color=fc, line_color=lc, line_weight=lw, fill_alpha=fa, &
                                                    flags=fl))
   endsubroutine bars

   subroutine groups_(labels, values, gs, sh, stacked, horizontal, viridis)
   !< `pf_bar_groups`.
   character(len=*), intent(in)           :: labels(:)    !< Labels.
   real(real64),     intent(in)           :: values(:, :) !< Values.
   real(real64),     intent(in), optional :: gs           !< Group size.
   real(real64),     intent(in), optional :: sh           !< Shift.
   logical,          intent(in), optional :: stacked      !< Stacked.
   logical,          intent(in), optional :: horizontal   !< Horizontal.
   logical,          intent(in), optional :: viridis      !< The colormap Viridis.
   logical                                :: v            !< Viridis.

   v = .false.
   if (present(viridis)) v = viridis
   if (v) then
      call pf_bar_groups(labels, values, group_size=gs, shift=sh, stacked=stacked, horizontal=horizontal, &
                         colormap=pf_colormap('Viridis'))
   else
      call pf_bar_groups(labels, values, group_size=gs, shift=sh, stacked=stacked, horizontal=horizontal)
   endif
   endsubroutine groups_

   subroutine errors(label, x, y, e, high, lc, lw, sz, horizontal)
   !< `pf_error_bars` with a style.
   character(len=*), intent(in)           :: label      !< Label.
   real(real64),     intent(in)           :: x(:), y(:) !< Points.
   real(real64),     intent(in)           :: e(:)       !< Errors.
   real(real64),     intent(in), optional :: high(:)    !< Errors above.
   real(real64),     intent(in), optional :: lc(4)      !< Line colour.
   real(real64),     intent(in), optional :: lw         !< Line weight.
   real(real64),     intent(in), optional :: sz         !< Whiskers' size.
   logical,          intent(in), optional :: horizontal !< Along x.

   if (present(high)) then
      call pf_error_bars(label, x, y, e, high, spec=pf_spec(line_color=lc, line_weight=lw, size=sz), &
                         horizontal=horizontal)
   else
      call pf_error_bars(label, x, y, e, spec=pf_spec(line_color=lc, line_weight=lw, size=sz), horizontal=horizontal)
   endif
   endsubroutine errors

   subroutine inf_v(label, v)
   !< `pf_inf_lines`, vertical.
   character(len=*), intent(in) :: label !< Label.
   real(real64),     intent(in) :: v(:)  !< Positions.

   call pf_inf_lines(label, v, spec=pf_spec(line_color=C(:, 1), line_weight=2.0_real64))
   endsubroutine inf_v

   subroutine inf_h(label, v)
   !< `pf_inf_lines`, horizontal, integer positions.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: v(:)  !< Positions.

   call pf_inf_lines(label, v, horizontal=.true.)
   endsubroutine inf_h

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
   name = 'figure_test_plot_frame_bars.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_bars
