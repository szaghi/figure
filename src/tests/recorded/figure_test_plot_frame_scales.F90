!< figure_test_plot_frame_scales, the Fortran plot frame's log10, symlog and time axes, as recorded.
program figure_test_plot_frame_scales
!< figure_test_plot_frame_scales, the Fortran plot frame's log10, symlog and time axes, as recorded.
!<
!< szaghi/figure#15 P10, step 5, P27 (K12). Each case is a few frames of a plot drawn by the Fortran frame in one
!< headless window (`pf_setup_axes(..., xscale=, yscale=)`, `pf_setup_axis(..., scale=)`, `pf_setup_axes_limits`,
!< `pf_set_axes`, `pf_line`, `pf_plot_limits`; its ticks from figure_plot_locators), one plot ID per case. Checked
!< against the values recorded from the frame where it equalled ImPlot's (figure_test_expect): the ranges of X1-Y1
!< and of the current axes on every frame, to the bit (the fit is ImPlot's, on the raw values within the scale's
!< constraint), and the picture of the last frame (|d| <= 2 on every channel, no pixel failing). Lines of given
!< colours (FIGURE's style seal). The cases:
!<
!< 1. log y over five decades, fit; 2. log x over five decades (limits), y fit; 3. symlog y crossing zero (+-8000),
!< fit; 4. a time x axis over three hours (limits); 5. a time x axis over four months, fit; 6. log y with values <= 0
!< in the data (left out of the fit, the line through them clipped); 7. symlog within [-1, 1] (the linear ticks);
!< 8. a log y2 axis beside a linear y1 (`set_axes`); 9. a time x axis over thirty years.
!<
!< The captures are `figure_test_plot_frame_scales.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_plot_limits, pf_set_axes, pf_setup_axes, &
                              pf_setup_axis, pf_setup_axis_limits
use figure_plot_items, only : pf_line, pf_spec
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 9_int32    !< Cases.
integer(int32), parameter :: NF = 3_int32       !< Frames of a case.
integer(int32), parameter :: NP = 121_int32     !< Points of a line.
real(real64),   parameter :: T0 = 1700000000.0_real64 !< 2023-11-14 22:13:20 UTC [s].
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64] !< Another.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP, 2), ys(NP, 2) !< Two lines.
real(real64)              :: lims(4, 2, NF)     !< Ranges drawn: (xmin, xmax, ymin, ymax), pair, frame.
integer(int32)            :: c, f, s            !< Case, frame, status.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do c = 1_int32, NCASE
   call case_data(c)
   lims = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_scales: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame scales', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (f == NF) call test_capture(picture(c), s)
   enddo
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_scales: next_frame returned false headless' ! renders
   call expect_case(c)
enddo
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
      call expect_close(trim(label), [lims(:, 1, fr), lims(:, 2, fr)])
   enddo
   write(label, '(A,I0,A)') 'case ', k, ' picture'
   call expect_capture(trim(label), picture(k))
   endsubroutine expect_case

   subroutine case_data(k)
   !< A case's lines.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: i !< Counter.
   real(real64)               :: u !< Parameter in [0, 1].

   do i = 1_int32, NP
      u = real(i - 1_int32, real64) / real(NP - 1_int32, real64)
      select case (k)
      case (1_int32)
         xs(i, 1) = 10.0_real64 * u
         ys(i, 1) = 10.0_real64**(0.5_real64 * xs(i, 1)) * (1.0_real64 + 0.3_real64 * sin(3.0_real64 * xs(i, 1)))
      case (2_int32)
         xs(i, 1) = 10.0_real64**(-2.0_real64 + 5.0_real64 * u)
         ys(i, 1) = log10(xs(i, 1))**2
      case (3_int32)
         xs(i, 1) = -20.0_real64 + 40.0_real64 * u
         ys(i, 1) = xs(i, 1)**3
      case (4_int32)
         xs(i, 1) = T0 + 3.0_real64 * 3600.0_real64 * u
         ys(i, 1) = sin(12.0_real64 * u)
      case (5_int32)
         xs(i, 1) = T0 + 120.0_real64 * 86400.0_real64 * u
         ys(i, 1) = 20.0_real64 + 8.0_real64 * sin(6.0_real64 * u)
      case (6_int32)
         xs(i, 1) = 10.0_real64 * u
         ys(i, 1) = (xs(i, 1) - 2.0_real64)**3
      case (7_int32)
         xs(i, 1) = 10.0_real64 * u
         ys(i, 1) = 0.8_real64 * sin(xs(i, 1))
      case (8_int32)
         xs(i, 1) = 10.0_real64 * u
         ys(i, 1) = sin(xs(i, 1))
         xs(i, 2) = xs(i, 1)
         ys(i, 2) = 10.0_real64**(0.4_real64 * xs(i, 1))
      case default
         xs(i, 1) = T0 + 30.0_real64 * 365.25_real64 * 86400.0_real64 * u
         ys(i, 1) = cos(9.0_real64 * u)
      endselect
   enddo
   endsubroutine case_data

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k  !< Case.
   integer(int32), intent(in) :: fr !< Frame.

   if (.not. pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64)) return
   select case (k)
   case (1_int32, 6_int32)
      call pf_setup_axes('', '', yscale='log')
   case (2_int32)
      call pf_setup_axes('', '', xscale='log')
      call pf_setup_axis_limits('x1', 0.01_real64, 1000.0_real64, always=.true.)
   case (3_int32, 7_int32)
      call pf_setup_axes('', '', yscale='symlog')
   case (4_int32)
      call pf_setup_axes('', '', xscale='time')
      call pf_setup_axis_limits('x1', T0, T0 + 3.0_real64 * 3600.0_real64, always=.true.)
      call pf_setup_axis_limits('y1', -1.2_real64, 1.2_real64, always=.true.)
   case (5_int32, 9_int32)
      call pf_setup_axes('', '', xscale='time')
   case default
      call pf_setup_axis('y2', scale='log')
      call pf_setup_axis_limits('x1', 0.0_real64, 10.0_real64, always=.true.)
      call pf_setup_axis_limits('y1', -1.2_real64, 1.2_real64, always=.true.)
   endselect
   call pf_line('##a', xs(:, 1), ys(:, 1), spec=pf_spec(line_color=C1))
   if (k == 8_int32) then
      call pf_set_axes('x1', 'y2')
      call pf_line('##b', xs(:, 2), ys(:, 2), spec=pf_spec(line_color=C2))
   endif
   call pf_plot_limits(lims(1, 1, fr), lims(2, 1, fr), lims(3, 1, fr), lims(4, 1, fr), 'x1', 'y1')
   call pf_plot_limits(lims(1, 2, fr), lims(2, 2, fr), lims(3, 2, fr), lims(4, 2, fr))
   call pf_end_plot()
   endsubroutine draw_case

   function plot_id(k) result(id)
   !< A case's plot ID.
   integer(int32), intent(in)    :: k   !< Case.
   character(len=:), allocatable :: id  !< ID.
   character(len=8)              :: tag !< The case's number.

   write(tag, '(I0)') k
   id = '##sc'//trim(tag)
   endfunction plot_id

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_scales.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_scales
