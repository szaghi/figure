!< figure_test_plot_frame_ticks, the Fortran plot frame's tick formats and ticks given, as recorded.
program figure_test_plot_frame_ticks
!< figure_test_plot_frame_ticks, the Fortran plot frame's tick formats and ticks given, as recorded.
!<
!< szaghi/figure#15 P10 (what P10-P12 left, night 2026-11-23 step 01), P27 (K12). Each case is a plot of the Fortran
!< frame (`pf_setup_axes`' `xformat`/`yformat`, `pf_setup_axis`' `format`, `pf_setup_axis_ticks`) drawn on a few
!< frames, 40 frames apart, the pointer resting on the plot from the second frame (the mouse text labels the values in
!< the axes' formats). Checked against the values recorded where the frame equalled ImPlot's `SetupAxisFormat` and
!< `SetupAxisTicks` (figure_test_expect): on every frame the ranges of X1 and Y1 (and Y2), the plot area's corners,
!< to the bit; pictures of the first frame and the last (|d| <= 2 on every channel, no pixel failing). The cases:
!<
!< 1. formats on linear axes: X1 `%.2f s`, Y1 `%+.1e`, an X2 whose format is longer than ImPlot's `FormatSpec[16]`
!<    (`%.1f metres per s`, kept whole: native/patches/implot-0003), a Y2 in `%.1a`; tags without text follow the
!<    formats;
!< 2. formats on a symlog X1 (`%.1f`) and a log Y1 (`%.0e`), a tag; a Y2 in `%.105f` (a precision of three digits,
!<    the labels cut at ImPlot's 31 characters);
!< 3. ticks given: X1's labelled in two calls (they add up: a label longer than ImPlot's 32-byte buffer, taken whole,
!<    one with trailing blanks, an empty one, a value out of the range, one at 1e30), Y1's labelled by its format
!<    (`value now is %.3f`: its conversion past ImPlot's 15 characters),
!<    Y2's labelled "%g" (given before its format) while its tag and mouse text take the format set after;
!< 4. a time X1 with ticks given (labelled by its format, `%.0f`, not as dates), the mouse text and a tag still dates.
!<
!< The captures are `figure_test_plot_frame_ticks.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_plot_limits, pf_plot_to_pixels, pf_set_axes, &
                              pf_setup_axes, pf_setup_axes_limits, pf_setup_axis, pf_setup_axis_limits,   &
                              pf_setup_axis_ticks, pf_tag
use figure_plot_items, only : pf_line, pf_spec
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 4_int32    !< Cases.
integer(int32), parameter :: NFMAX = 4_int32    !< Frames of a case.
integer(int32), parameter :: NP = 201_int32     !< Points of a line.
integer(int32), parameter :: NSTATE = 10_int32  !< Values checked per frame: X1, Y1 ranges, plot area, Y2's range.
real(real64),   parameter :: T0 = 1.6e9_real64  !< The time axis's start [s since the epoch].
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64] !< Another.
real(real64),   parameter :: XT(6) = [1.0_real64, 2.5_real64, 4.0_real64, 6.0_real64, 20.0_real64, 1.0e30_real64] !< X1's
                                                                                                        !< ticks.
real(real64),   parameter :: YT(4) = [-1.25_real64, -0.5_real64, 0.125_real64, 1.0_real64] !< Y1's ticks.
real(real64),   parameter :: Y2T(3) = [-1.0_real64, 0.0_real64, 1.0_real64] !< Y2's ticks.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, 3), ts(NP), ss(NP), ls(NP) !< The lines.
real(real64)              :: tt(5)              !< The time axis's ticks.
character(len=48)         :: xl(6)              !< X1's tick labels.
real(real64)              :: state(NSTATE, NFMAX) !< Per frame.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.05_real64
   ts(i) = T0 + real(i - 1_int32, real64) * 1800.0_real64
   ss(i) = (xs(i) - 5.0_real64) * 20.0_real64
   ls(i) = 10.0_real64**((xs(i) - 5.0_real64) * 0.5_real64)
   ys(i, 1) = sin(xs(i))
   ys(i, 2) = 100.0_real64 * cos(0.5_real64 * xs(i))
   ys(i, 3) = 0.8_real64 * cos(1.7_real64 * xs(i))
enddo
do i = 1_int32, 5_int32
   tt(i) = T0 + real(i - 1_int32, real64) * 80000.0_real64
enddo
xl(1) = 'one'
xl(2) = 'two and a half   '
xl(3) = 'a label longer than thirty-one characters, whole'
xl(4) = ''
xl(5) = 'out of range'
xl(6) = 'far'
do c = 1_int32, NCASE
   state = 0.0_real64
   do f = 1_int32, NFMAX
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_ticks: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame ticks', flags=ImGuiWindowFlags_NoDecoration)) call draw_fortran(c, state(:, f))
      call ig_end()
      if (captured(f) > 0_int32) call test_capture(picture(c, captured(f)), s)
      if (f == 1_int32) call test_mouse_move(330.0_real64, 230.0_real64) ! resting on the plot from frame 2
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_ticks: next_frame returned false headless'
   enddo
   call expect_case(c)
enddo
call app%destroy()
call expect_done()

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges, the pictures.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr, n !< Frame, picture.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NFMAX
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), state(:, fr))
   enddo
   do n = 1_int32, 2_int32
      write(label, '(A,I0,A,I0)') 'case ', k, ' picture ', n
      call expect_capture(trim(label), picture(k, n))
   enddo
   endsubroutine expect_case

   pure function captured(fr) result(n)
   !< The picture taken on a frame (0: none, 1: the last frame's, 2: the first's).
   integer(int32), intent(in) :: fr !< Frame.
   integer(int32)             :: n  !< Picture.

   n = 0_int32
   if (fr == NFMAX) n = 1_int32
   if (fr == 1_int32) n = 2_int32
   endfunction captured

   subroutine draw_fortran(k, v)
   !< A case's plot by the Fortran frame.
   integer(int32), intent(in)    :: k    !< Case.
   real(real64),   intent(inout) :: v(:) !< State.
   real(real64)                  :: d1, d2 !< An unused range.

   if (.not. pf_begin_plot(title(k), width=600.0_real64, height=400.0_real64)) return
   select case (k)
   case (1_int32)
      call pf_setup_axes('time', 'value', xformat='%.2f s', yformat='%+.1e')
      call pf_setup_axis('x2', format='%.1f metres per s')
      call pf_setup_axis('y2', format='%.1a')
      call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call pf_setup_axis_limits('x2', 0.0_real64, 20.0_real64)
      call pf_setup_axis_limits('y2', -50.0_real64, 150.0_real64)
      call pf_line('##sine', xs, ys(:, 1), spec=pf_spec(line_color=C1))
      call pf_tag('x1', 2.5_real64)
      call pf_tag('y1', 0.4_real64)
      call pf_set_axes('x2', 'y2')
      call pf_line('##cos', xs, ys(:, 2), spec=pf_spec(line_color=C2))
      call pf_tag('y2', 50.0_real64)
      call pf_plot_limits(d1, d2, v(9), v(10), 'x2', 'y2')
   case (2_int32)
      call pf_setup_axes('', '', xscale='symlog', yscale='log', xformat='%.1f', yformat='%.0e')
      call pf_setup_axis('y2', format='%.105f')
      call pf_setup_axes_limits(-100.0_real64, 100.0_real64, 1.0e-3_real64, 1.0e3_real64)
      call pf_line('##exp', ss, ls, spec=pf_spec(line_color=C1))
      call pf_tag('y1', 2.0_real64)
   case (3_int32)
      call pf_setup_axes('', '', yformat='value now is %.3f')
      call pf_setup_axis('y2')
      call pf_setup_axis_ticks('y2', Y2T)
      call pf_setup_axis('y2', format='%.2e')
      call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      call pf_setup_axis_limits('y2', -1.5_real64, 1.5_real64)
      call pf_setup_axis_ticks('x1', XT(1:3), xl(1:3))
      call pf_setup_axis_ticks('x1', XT(4:6), xl(4:6))
      call pf_setup_axis_ticks('y1', YT)
      call pf_line('##sine', xs, ys(:, 1), spec=pf_spec(line_color=C1))
      call pf_set_axes('x1', 'y2')
      call pf_line('##cos', xs, ys(:, 3), spec=pf_spec(line_color=C2))
      call pf_tag('y2', 0.3_real64)
      call pf_tag('x1', 7.0_real64)
      call pf_plot_limits(d1, d2, v(9), v(10), 'x1', 'y2')
   case default
      call pf_setup_axes('', '', xscale='time', xformat='%.0f', yformat='%.2f')
      call pf_setup_axes_limits(T0, ts(NP), -1.5_real64, 1.5_real64)
      call pf_setup_axis_ticks('x1', tt)
      call pf_line('##sine', ts, ys(:, 1), spec=pf_spec(line_color=C1))
      call pf_tag('x1', T0 + 129600.0_real64)
      call pf_tag('y1', 0.25_real64)
   endselect
   call pf_plot_limits(v(1), v(2), v(3), v(4), 'x1', 'y1')
   call pf_plot_to_pixels(v(1), v(4), v(5), v(6), 'x1', 'y1')
   call pf_plot_to_pixels(v(2), v(3), v(7), v(8), 'x1', 'y1')
   call pf_end_plot()
   endsubroutine draw_fortran

   pure function title(k) result(t)
   !< A case's plot title (its ID).
   integer(int32), intent(in) :: k !< Case.
   character(len=5)           :: t !< Title.

   t = '##tk'//achar(iachar('0') + k)
   endfunction title

   function picture(k, n) result(name)
   !< A case's n-th picture.
   integer(int32), intent(in)    :: k, n !< Case, picture.
   character(len=:), allocatable :: name !< File name.
   character(len=16)             :: tag  !< The case's and picture's numbers.

   write(tag, '(I0,A,I0)') k, '.', n
   name = 'figure_test_plot_frame_ticks.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_ticks
