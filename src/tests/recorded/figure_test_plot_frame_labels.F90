!< figure_test_plot_frame_labels, the Fortran plot frame's titles, axis labels, extra axes and legend, as recorded.
program figure_test_plot_frame_labels
!< figure_test_plot_frame_labels, the Fortran plot frame's titles, axis labels, extra axes and legend, as recorded.
!<
!< szaghi/figure#15 P10, steps 3 (title, axis labels, the axes X2, X3, Y2, Y3) and 4 (the legend), P27 (K12). Each case
!< is a few frames of a plot drawn by the Fortran frame (`pf_begin_plot`, `pf_setup_axes`, `pf_setup_axis`,
!< `pf_setup_axes_limits`, `pf_setup_axis_limits`, `pf_setup_legend`, `pf_set_axes`, `pf_hide_next_item`, `pf_line`,
!< `pf_legend_hovered`, `pf_plot_limits`, `pf_end_plot`) in one headless window, with synthetic pointer moves and
!< clicks (figure_testing); one plot ID per case. Checked against the values recorded from the frame where it equalled
!< ImPlot's (figure_test_expect): the ranges of two axis pairs on every frame (to the bit), `pf_legend_hovered` on every
!< frame, and the picture of the last frame (|d| <= 2 on every channel, no pixel failing); case 12's entry hovered on
!< its last frame. The lines have given colours. The cases:
!<
!< 1. a title; 2. a title with a hidden part (`##`); 3. x and y labels (the y label with a non-ASCII character, drawn
!< glyph by glyph); 4. a y label longer than the plot is tall; 5. a second y axis (right) with its label, its own line
!< (`pf_set_axes`) and range fit to it; 6. a second x axis (top, inverted) and a third y axis on the left, labelled,
!< each with a line; 7. the legend of three lines, one without a legend entry (`##`), at its default place (north-west,
!< inside); 8. the legend south-east, horizontal; 9. outside, east (the plot area shrinks from the second frame, as in
!< ImPlot); 10. outside, north, horizontal; 11. clicks on legend entries (north-east, inside): an item hidden by
!< `hide_next_item` on its first frame, a click hides another and a click shows it again; 12. the pointer resting on
!< the legend entry (outside, east) of a line on the second y axis: the entry highlighted, the line twice as thick, the
!< axis highlighted in its colour, `legend_hovered` true.
!<
!< The captures are `figure_test_plot_frame_labels.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_core, only : core_cursor_screen_pos, core_font_size, core_text_size
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_hide_next_item, pf_legend_hovered,       &
                              pf_plot_limits, pf_set_axes, pf_setup_axes, pf_setup_axes_limits, pf_setup_axis, &
                              pf_setup_axis_limits, pf_setup_legend
use figure_plot_items, only : pf_line, pf_spec
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_click, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 12_int32   !< Cases.
integer(int32), parameter :: NFMAX = 16_int32   !< Frames of a case at most.
integer(int32), parameter :: NP = 101_int32     !< Points of a line.
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64] !< Another.
real(real64),   parameter :: C3(4) = [0.55_real64, 0.75_real64, 0.35_real64, 1.0_real64] !< A third.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, 4)  !< The lines: abscissae, ordinates.
real(real64)              :: lims(4, 2, NFMAX)  !< Ranges drawn: (xmin, xmax, ymin, ymax), pair, frame.
logical                   :: hov(NFMAX)         !< `legend_hovered` of the case's item, per frame.
real(real64)              :: origin(2)          !< The plot frame's top-left corner [pixels].
logical                   :: hovered_last       !< Case 12's entry hovered on its last frame.
logical                   :: ok                 !< The recorded checks passed.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.1_real64
   ys(i, 1) = sin(xs(i))
   ys(i, 2) = 0.8_real64 * cos(xs(i))
   ys(i, 3) = 0.5_real64 * sin(2.0_real64 * xs(i))
   ys(i, 4) = 50.0_real64 + 30.0_real64 * sin(0.5_real64 * xs(i))
enddo
hovered_last = .false.
do c = 1_int32, NCASE
   lims = 0.0_real64
   hov = .false.
   do f = 1_int32, nframes(c)
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_labels: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame labels', flags=ImGuiWindowFlags_NoDecoration)) then
         call core_cursor_screen_pos(origin(1), origin(2))
         call draw_case(c, f)
         call pointer(c, f)
      endif
      call ig_end()
      if (f == nframes(c)) call test_capture(picture(c), s)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_labels: next_frame returned false headless'
   call expect_case(c)
   if (c == 12_int32) then
      hovered_last = hov(nframes(c))
      if (.not. hovered_last) write(output_unit, '(A)') &
         'case 12: the entry is not hovered on the last frame (the pointer missed it)'
   endif
enddo
call app%destroy()
call expect_done(ok)
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok .and. hovered_last
if (.not. (ok .and. hovered_last)) error stop 1

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges and `legend_hovered`, the last frame's picture.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, nframes(k)
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), reshape(lims(:, :, fr), [8]))
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' legend hovered'
      call expect(trim(label), hov(fr))
   enddo
   write(label, '(A,I0,A)') 'case ', k, ' picture'
   call expect_capture(trim(label), picture(k))
   endsubroutine expect_case

   pure function nframes(k) result(n)
   !< A case's frames.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: n !< Frames.

   select case (k)
   case (11_int32)
      n = 16_int32
   case (12_int32)
      n = 9_int32
   case default
      n = 3_int32
   endselect
   endfunction nframes

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k  !< Case.
   integer(int32), intent(in) :: fr !< Frame.

   select case (k)
   case (1_int32, 2_int32)
      if (begin(merge('Pressure (kPa)         ', 'Shown part##hidden part', k == 1_int32))) then
         call limits()
         call line('##sine', 1_int32, C1)
         call finish(fr)
      endif
   case (3_int32, 4_int32)
      if (begin(plot_id(k))) then
         if (k == 3_int32) then
            call pf_setup_axes('time [s]', 'temperature (°C)')
         else
            call pf_setup_axes('x', 'a deliberately long label for the vertical axis, longer than the plot is tall')
         endif
         call limits()
         call line('##sine', 1_int32, C1)
         call finish(fr)
      endif
   case (5_int32)
      if (begin(plot_id(k))) then
         call pf_setup_axis('y2', label='speed [m/s]')
         call limits()
         call line('##sine', 1_int32, C1)
         call pf_set_axes('x1', 'y2')
         call line('##speed', 4_int32, C2)
         call finish(fr)
      endif
   case (6_int32)
      if (begin(plot_id(k))) then
         call pf_setup_axis('x2', label='x2 (inverted)', invert=.true.)
         call pf_setup_axis('y3', label='y3 left', opposite=.false.)
         call limits()
         call pf_setup_axis_limits('x2', 0.0_real64, 5.0_real64, always=.true.)
         call pf_setup_axis_limits('y3', -2.0_real64, 2.0_real64, always=.true.)
         call line('##sine', 1_int32, C1)
         call pf_set_axes('x2', 'y3')
         call line('##cosine', 2_int32, C2)
         call finish(fr)
      endif
   case (7_int32, 8_int32, 9_int32, 10_int32)
      if (begin(plot_id(k))) then
         select case (k)
         case (8_int32)
            call pf_setup_legend('se', outside=.false., horizontal=.true.)
         case (9_int32)
            call pf_setup_legend('e', outside=.true., horizontal=.false.)
         case (10_int32)
            call pf_setup_legend('n', outside=.true., horizontal=.true.)
         case default
         endselect
         call limits()
         call line('sine', 1_int32, C1)
         call line('cosine##c', 2_int32, C2)
         call line('##no entry', 3_int32, C3)
         call finish(fr)
      endif
   case (11_int32)
      if (begin(plot_id(k))) then
         call pf_setup_legend('ne', outside=.false., horizontal=.false.)
         call limits()
         call line('a', 1_int32, C1)
         call line('b', 2_int32, C2)
         call pf_hide_next_item()
         call line('c', 3_int32, C3)
         call finish(fr)
      endif
   case default
      if (begin(plot_id(k))) then
         call pf_setup_legend('e', outside=.true., horizontal=.false.)
         call pf_setup_axis('y2', label='speed')
         call limits()
         call pf_setup_axis_limits('y2', 0.0_real64, 100.0_real64, always=.true.)
         call line('sine', 1_int32, C1)
         call pf_set_axes('x1', 'y2')
         call line('speed', 4_int32, C2)
         hov(fr) = pf_legend_hovered('speed')
         call finish(fr)
      endif
   endselect
   endsubroutine draw_case

   subroutine pointer(k, fr)
   !< A case's pointer moves and clicks on a frame.
   integer(int32), intent(in) :: k  !< Case.
   integer(int32), intent(in) :: fr !< Frame.

   select case (k)
   case (11_int32) ! legend north-east inside: click b (hide it), then c (show it)
      if (fr == 3_int32) call entry_click(2_int32)
      if (fr == 8_int32) call entry_click(3_int32)
      if (fr == 13_int32) call test_mouse_move(-100.0_real64, -100.0_real64)
   case (12_int32) ! legend outside east: rest on the second entry
      if (fr == 3_int32) call test_mouse_move(entry_x_outside(), entry_y_outside(2_int32))
   case default
   endselect
   endsubroutine pointer

   subroutine entry_click(e)
   !< Click the e-th entry of case 11's legend (north-east inside the plot area, no title, no right axis).
   integer(int32), intent(in) :: e      !< Entry.
   real(real64)                :: t      !< Text height.
   real(real64)                :: lw     !< The legend's width.
   real(real64)                :: lx, ly !< Its top-left corner.
   real(real64)                :: ww, hh !< A label's size.

   t = core_font_size()
   call core_text_size('a', ww, hh)
   lw = ww
   call core_text_size('b', ww, hh)
   lw = max(lw, ww)
   call core_text_size('c', ww, hh)
   lw = max(lw, ww)
   lw = 10.0_real64 + t + lw
   lx = real(nint(origin(1) + 600.0_real64 - 10.0_real64 - 10.0_real64 - lw), real64)
   ly = origin(2) + 10.0_real64 + 10.0_real64
   call test_click(lx + 5.0_real64 + 0.5_real64 * t, ly + 5.0_real64 + (real(e, real64) - 0.5_real64) * t)
   endsubroutine entry_click

   function entry_x_outside() result(x)
   !< The middle of an entry's icon in case 12's legend (outside, east, labels 'sine' and 'speed').
   real(real64) :: x      !< Abscissa [pixels].
   real(real64) :: t, lw  !< Text height, the legend's width.
   real(real64) :: ww, hh !< A label's size.

   t = core_font_size()
   call core_text_size('sine', ww, hh)
   lw = ww
   call core_text_size('speed', ww, hh)
   lw = 10.0_real64 + t + max(lw, ww)
   x = real(nint(origin(1) + 600.0_real64 - 10.0_real64 - lw), real64) + 5.0_real64 + 0.5_real64 * t
   endfunction entry_x_outside

   function entry_y_outside(e) result(y)
   !< The middle of the e-th entry of case 12's legend.
   integer(int32), intent(in) :: e      !< Entry.
   real(real64)               :: y      !< Ordinate [pixels].
   real(real64)               :: t, lh  !< Text height, the legend's height.

   t = core_font_size()
   lh = 10.0_real64 + 2.0_real64 * t
   y = real(nint(origin(2) + 200.0_real64 - 0.5_real64 * lh), real64) + 5.0_real64 + (real(e, real64) - 0.5_real64) * t
   endfunction entry_y_outside

   function begin(id) result(visible)
   !< `pf_begin_plot`, 600 x 400.
   character(len=*), intent(in) :: id      !< Plot's title and ID.
   logical                      :: visible !< Plot visible.

   visible = pf_begin_plot(trim(id), width=600.0_real64, height=400.0_real64)
   endfunction begin

   subroutine limits()
   !< X1 and Y1 on [0, 10] x [-1.2, 1.2], every frame.

   call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.2_real64, 1.2_real64, always=.true.)
   endsubroutine limits

   subroutine line(label, j, col)
   !< `pf_line` of the j-th line, of the colour `col`.
   character(len=*), intent(in) :: label  !< Label.
   integer(int32),   intent(in) :: j      !< Line.
   real(real64),     intent(in) :: col(4) !< Colour.

   call pf_line(label, xs, ys(:, j), spec=pf_spec(line_color=col))
   endsubroutine line

   subroutine finish(fr)
   !< The ranges of the pairs X1-Y1 and the current axes on the frame fr kept, and the plot ended.
   integer(int32), intent(in) :: fr !< Frame.

   call pf_plot_limits(lims(1, 1, fr), lims(2, 1, fr), lims(3, 1, fr), lims(4, 1, fr), 'x1', 'y1')
   call pf_plot_limits(lims(1, 2, fr), lims(2, 2, fr), lims(3, 2, fr), lims(4, 2, fr))
   call pf_end_plot()
   endsubroutine finish

   function plot_id(k) result(id)
   !< A case's plot ID.
   integer(int32), intent(in)    :: k   !< Case.
   character(len=:), allocatable :: id  !< ID.
   character(len=8)              :: tag !< The case's number.

   write(tag, '(I0)') k
   id = '##l'//trim(tag)
   endfunction plot_id

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_labels.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_labels
