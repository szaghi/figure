!< figure_test_plot_frame_style, the Fortran plot frame's ImPlot style (themes, variables, colours, Dear ImGui's Alpha).
program figure_test_plot_frame_style
!< figure_test_plot_frame_style, the Fortran plot frame's ImPlot style (themes, variables, colours, Dear ImGui's
!< Alpha).
!<
!< szaghi/figure#15 P10 (what P10-P12 left, night 2026-11-23 step 09), P27 (K12). Each case sets a style with FIGURE's
!< API (a theme, `ip_set_style_var`, `ip_set_style_color`, `ig_set_style_var('Alpha')`), takes it into the frame's
!< style (`ps_sync`: figure_plot_style), then draws a plot with the frame (`pf_*`) on a few frames, then 40 frames
!< apart: a title, axis labels, two lines and their legend, a tag, an annotation, a drag line, the pointer on the plot
!< from the second frame (the mouse text), a colour bar beside it. Checked against the values recorded from the frame
!< where it equalled ImPlot's (figure_test_expect): the ranges of X1, Y1 and the plot area on every frame, to the bit,
!< the picture of the last frame (|d| <= 2 on every channel, no pixel failing). The cases:
!<
!< 1. the theme 'paper' ([implot.colors]: FrameBg, PlotBg, borders, texts, AxisGrid with its alpha; MinorAlpha 0.5);
!< 2. the look 'adwaita' (PlotPadding 12, no PlotBorder);
!< 3. variables (LabelPadding, MajorTickLen, LegendSpacing, MinorAlpha, FitPadding: the fit padded) and colours
!<    (AxisGrid, LegendBg, PlotBorder, InlayText) set by name;
!< 4. Dear ImGui's style Alpha at 0.6: as ImPlot, applied to the grid, the legend's text, the tag's and the
!<    annotation's boxes and the items (`ImGui::GetColorU32`), not to the frame, the backgrounds, the borders, the
!<    axes' text or the drag line (`GetStyleColorU32`, `ColorConvertFloat4ToU32`).
!<
!< The captures are `figure_test_plot_frame_style.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_end, ig_same_line, ig_set_next_window, &
                   ig_set_style_var, ip_set_style_color, ip_set_style_var, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_annotation, pf_begin_plot, pf_colormap_scale, pf_end_plot, pf_plot_limits, &
                              pf_plot_to_pixels, pf_setup_axes, pf_setup_legend, pf_tag
use figure_plot_items, only : pf_line, pf_spec
use figure_plot_style, only : ps_reset, ps_sync
use figure_plot_tools, only : pf_drag_line_x
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 4_int32    !< Cases.
integer(int32), parameter :: NF = 4_int32       !< Frames of a case.
integer(int32), parameter :: NP = 201_int32     !< Points of a line.
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64] !< Another.
real(real64),   parameter :: BOX(4) = [0.2_real64, 0.3_real64, 0.7_real64, 0.9_real64]   !< An annotation's box.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, 2)  !< The lines.
real(real64)              :: state(8, NF)       !< Per frame.
real(real64)              :: xl                 !< The drag line.
logical                   :: moved              !< The drag line moved.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.05_real64
   ys(i, 1) = sin(xs(i))
   ys(i, 2) = 0.7_real64 * cos(1.3_real64 * xs(i))
enddo
do c = 1_int32, NCASE
   call set_case(c)
   state = 0.0_real64
   xl = 6.5_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_style: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame style', flags=ImGuiWindowFlags_NoDecoration)) call draw(state(:, f))
      call ig_end()
      if (f == NF) call test_capture(picture(c), s)
      if (f == 1_int32) call test_mouse_move(260.0_real64, 220.0_real64)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_style: next_frame returned false headless'
   enddo
   call expect_case(c)
enddo
call ig_set_style_var('Alpha', 1.0_real64)
call app%destroy()
call expect_done()

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges, the picture.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), state(:, fr))
   enddo
   write(label, '(A,I0,A)') 'case ', k, ' picture'
   call expect_capture(trim(label), picture(k))
   endsubroutine expect_case

   subroutine set_case(k)
   !< A case's style, set with FIGURE's API, then taken into the frame's.
   integer(int32), intent(in) :: k !< Case.

   call ps_reset()
   select case (k)
   case (1_int32)
      call app%set_style('paper')
   case (2_int32)
      call app%set_style('seal', look='adwaita')
   case (3_int32)
      call app%set_style('seal')
      call ip_set_style_var('LabelPadding', [8.0_real64, 3.0_real64])
      call ip_set_style_var('MajorTickLen', [6.0_real64, 14.0_real64])
      call ip_set_style_var('LegendSpacing', [8.0_real64, 2.0_real64])
      call ip_set_style_var('MinorAlpha', 0.6_real64)
      call ip_set_style_var('FitPadding', [0.1_real64, 0.2_real64])
      call ip_set_style_color('AxisGrid', [0.2_real64, 0.8_real64, 0.3_real64, 0.5_real64])
      call ip_set_style_color('LegendBg', '#203040')
      call ip_set_style_color('PlotBorder', [0.9_real64, 0.6_real64, 0.1_real64, 1.0_real64])
      call ip_set_style_color('InlayText', '#80ff80')
   case default
      call app%set_style('seal')
      call ig_set_style_var('Alpha', 0.6_real64)
   endselect
   call ps_sync()
   endsubroutine set_case

   subroutine draw(v)
   !< The plot and the colour bar.
   real(real64), intent(inout) :: v(:) !< State.

   if (pf_begin_plot('Styled##st', width=480.0_real64, height=400.0_real64)) then
      call pf_setup_axes('x [m]', 'y [V]')
      call pf_setup_legend('ne')
      call pf_line('sine', xs, ys(:, 1), spec=pf_spec(line_color=C1))
      call pf_line('cosine', xs, ys(:, 2), spec=pf_spec(line_color=C2))
      call pf_tag('y1', 0.5_real64)
      call pf_annotation(3.0_real64, 0.2_real64, 'a note', color=BOX, offset=[20.0_real64, -20.0_real64])
      moved = pf_drag_line_x(1_int32, xl, thickness=2.0_real64)
      call pf_plot_limits(v(1), v(2), v(3), v(4), 'x1', 'y1')
      call pf_plot_to_pixels(v(1), v(4), v(5), v(6), 'x1', 'y1')
      call pf_plot_to_pixels(v(2), v(3), v(7), v(8), 'x1', 'y1')
      call pf_end_plot()
   endif
   call ig_same_line()
   call pf_colormap_scale('scale', -1.0_real64, 1.0_real64, height=400.0_real64)
   endsubroutine draw

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_style.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_style
