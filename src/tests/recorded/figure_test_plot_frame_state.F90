!< figure_test_plot_frame_state, the Fortran plot frame keeps its plots between frames and fits them, as recorded.
program figure_test_plot_frame_state
!< figure_test_plot_frame_state, the Fortran plot frame keeps its plots between frames and fits them, as recorded.
!<
!< szaghi/figure#15 P10, steps 1 (per-plot state) and 2 (auto-fit, limits' conditions), P27 (K12). Each case is a few
!< frames of plots drawn by the Fortran frame (`pf_*`) in one headless window, one set of plot IDs per case. Checked
!< against the values recorded from the frame where it equalled ImPlot's (`BeginPlot`, `SetupAxes`, `SetupAxesLimits`,
!< `SetupAxisLimits`, `SetNextAxesToFit`, `SetNextAxisToFit`, `PlotLine`, `GetPlotLimits`; figure_test_expect): the
!< ranges each plot is drawn with on each frame, to the bit, and the pictures of the frames listed (the last one at
!< least; |d| <= 2 on every channel, no pixel failing). The cases:
!<
!< 1. two plots one after the other in a frame, different IDs and data: one with limits `once`, one fit to its data on
!<    its first frame;
!< 2. a plot with no limits: [0, 1] on its first frame, fit to the data from its second (ImPlot's one-frame lag; the
!<    first and last frames pictured);
!< 3. a degenerate range: y constant, fit to [y - 0.5, y + 0.5];
!< 4. limits `once` that change after the first frame, the data changing: the first limits kept;
!< 5. x limits `always` that change, y fit on the first frame only while the data grow: x follows, y stays;
!< 6. both axes `auto_fit`, the data growing every frame: each frame shows the fit of the frame before;
!< 7. `pf_set_next_axis_to_fit('y1')` on frame 2, `pf_set_next_axes_to_fit` on frame 3 (limits `once` on frame 1);
!< 8. `equal`: the same units per pixel on x and y, fit on the first frame;
!< 9. in the style 'dark' (ImPlot's colormap Deep), three items: automatic, given, automatic on frame 1, then in the
!<    reverse order and the given one automatic: each keeps the colour it was created with (Deep's first and second,
!<    the given one);
!< 10. IDs: figure_plot_hash's hashes as recorded (where they equalled Dear ImGui's) and equal to the core's
!<     (`core_get_id`); the frame holds the plots of the cases.
!<
!< The captures are `figure_test_plot_frame_state.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_core, only : core_get_id
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_plot_count, pf_plot_limits, pf_setup_axes, &
                              pf_setup_axes_limits, pf_setup_axis_limits, pf_set_next_axes_to_fit,             &
                              pf_set_next_axis_to_fit
use figure_plot_items, only : pf_line, pf_spec
use figure_plot_hash, only : plot_hash
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 10_int32   !< Cases.
integer(int32), parameter :: NF = 4_int32       !< Frames of a case.
integer(int32), parameter :: NPMAX = 200_int32  !< Points of a line at most.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NPMAX, 3)       !< Lines' abscissae (a line per column).
real(real64)              :: ys(NPMAX, 3)       !< ... ordinates.
integer(int32)            :: ns(3)              !< ... points.
real(real64)              :: lims(4, 2, NF)     !< Ranges drawn: (xmin, xmax, ymin, ymax), plot, frame.
logical                   :: ids                !< Case 10's checks of the core's hash and the plots held.
logical                   :: ok                 !< The recorded checks passed.
integer(int32)            :: c, f, s            !< Case, frame, status.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do c = 1_int32, NCASE - 1_int32
   if (c == 9_int32) call app%set_style('dark') ! ImPlot's own line colours (the automatic colour: Deep)
   lims = 0.0_real64
   do f = 1_int32, NF
      call case_data(c, f)
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_state: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame state', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (captured(c, f)) call test_capture(picture(c, f), s)
   enddo
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_state: next_frame returned false headless' ! renders
   call expect_case(c)
enddo
ids = ids_ok()
call app%destroy()
call expect_done(ok)
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok .and. ids
if (.not. (ok .and. ids)) error stop 1

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges, the pictures.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), [lims(:, 1, fr), lims(:, 2, fr)])
   enddo
   do fr = 1_int32, NF
      if (.not. captured(k, fr)) cycle
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' picture'
      call expect_capture(trim(label), picture(k, fr))
   enddo
   endsubroutine expect_case

   subroutine case_data(k, fr)
   !< The lines of a case on a frame.
   integer(int32), intent(in) :: k  !< Case.
   integer(int32), intent(in) :: fr !< Frame (1..NF).
   integer(int32)             :: i  !< Counter.
   real(real64)               :: t  !< Parameter.

   ns = 0_int32
   select case (k)
   case (1_int32) ! a sine; a parabola
      ns(1:2) = 101_int32
      do i = 1_int32, ns(1)
         xs(i, 1) = real(i - 1_int32, real64) * 0.1_real64
         ys(i, 1) = sin(xs(i, 1))
         xs(i, 2) = -1.0_real64 + real(i - 1_int32, real64) * 0.06_real64
         ys(i, 2) = xs(i, 2) * xs(i, 2) - 3.0_real64
      enddo
   case (2_int32) ! a bump
      ns(1) = 121_int32
      do i = 1_int32, ns(1)
         xs(i, 1) = -3.2_real64 + real(i - 1_int32, real64) * 0.085_real64
         ys(i, 1) = 2.5_real64 * exp(-xs(i, 1)**2 / 4.0_real64) - 0.4_real64
      enddo
   case (3_int32) ! y constant
      ns(1) = 31_int32
      do i = 1_int32, ns(1)
         xs(i, 1) = 2.0_real64 + real(i - 1_int32, real64) * 0.2_real64
         ys(i, 1) = 0.7_real64
      enddo
   case (4_int32) ! a sine moving
      ns(1) = 101_int32
      do i = 1_int32, ns(1)
         xs(i, 1) = real(i - 1_int32, real64) * 0.1_real64
         ys(i, 1) = sin(xs(i, 1) + real(fr, real64))
      enddo
   case (5_int32) ! a sine growing
      ns(1) = 101_int32
      do i = 1_int32, ns(1)
         xs(i, 1) = real(i - 1_int32, real64) * 0.1_real64
         ys(i, 1) = real(fr, real64) * sin(xs(i, 1))
      enddo
   case (6_int32) ! more points every frame
      ns(1) = 30_int32 * fr + 5_int32
      do i = 1_int32, ns(1)
         xs(i, 1) = real(i - 1_int32, real64) * 0.25_real64
         ys(i, 1) = sqrt(xs(i, 1)) * sin(xs(i, 1))
      enddo
   case (7_int32) ! a cosine scaled and moved every frame
      ns(1) = 81_int32
      do i = 1_int32, ns(1)
         xs(i, 1) = real(fr, real64) + real(i - 1_int32, real64) * 0.07_real64
         ys(i, 1) = 0.5_real64 * real(fr, real64) * cos(xs(i, 1)) + 0.3_real64 * real(fr, real64)
      enddo
   case (8_int32) ! a circle
      ns(1) = 121_int32
      do i = 1_int32, ns(1)
         t = 2.0_real64 * acos(-1.0_real64) * real(i - 1_int32, real64) / real(ns(1) - 1_int32, real64)
         xs(i, 1) = 1.0_real64 + 2.0_real64 * cos(t)
         ys(i, 1) = 0.5_real64 + 2.0_real64 * sin(t)
      enddo
   case default ! three sines
      ns = 101_int32
      do i = 1_int32, ns(1)
         xs(i, 1:3) = real(i - 1_int32, real64) * 0.1_real64
         ys(i, 1) = sin(xs(i, 1))
         ys(i, 2) = 0.8_real64 * cos(xs(i, 2))
         ys(i, 3) = 0.5_real64 * sin(2.0_real64 * xs(i, 3))
      enddo
   endselect
   endsubroutine case_data

   subroutine draw_case(k, fr)
   !< A case's plots on a frame.
   integer(int32), intent(in) :: k  !< Case.
   integer(int32), intent(in) :: fr !< Frame (1..NF).
   real(real64), parameter    :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
   real(real64), parameter    :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64] !< Another.

   select case (k)
   case (1_int32)
      if (pf_begin_plot('##s1a', width=600.0_real64, height=200.0_real64)) then
         call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.2_real64, 1.2_real64, always=.false.)
         call line('##sine', 1_int32, C1)
         call finish(1_int32, fr)
      endif
      if (pf_begin_plot('##s1b', width=600.0_real64, height=200.0_real64)) then
         call line('##parabola', 2_int32, C2)
         call finish(2_int32, fr)
      endif
   case (2_int32, 3_int32)
      if (pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64)) then
         call line('##line', 1_int32, C1)
         call finish(1_int32, fr)
      endif
   case (4_int32)
      if (pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64)) then
         if (fr == 1_int32) then
            call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64, always=.false.)
         else
            call pf_setup_axes_limits(2.0_real64, 5.0_real64, -0.5_real64, 0.5_real64, always=.false.)
         endif
         call line('##line', 1_int32, C1)
         call finish(1_int32, fr)
      endif
   case (5_int32)
      if (pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64)) then
         if (fr == 1_int32) then
            call pf_setup_axis_limits('x1', 0.0_real64, 10.0_real64, always=.true.)
         else
            call pf_setup_axis_limits('x1', 2.0_real64, 6.0_real64, always=.true.)
         endif
         call line('##line', 1_int32, C1)
         call finish(1_int32, fr)
      endif
   case (6_int32)
      if (pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64)) then
         call pf_setup_axes('', '', auto_fit=.true.)
         call line('##line', 1_int32, C2)
         call finish(1_int32, fr)
      endif
   case (7_int32)
      if (fr == 2_int32) call pf_set_next_axis_to_fit('y1')
      if (fr == 3_int32) call pf_set_next_axes_to_fit()
      if (pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64)) then
         if (fr == 1_int32) call pf_setup_axes_limits(0.0_real64, 1.0_real64, 0.0_real64, 1.0_real64, always=.false.)
         call line('##line', 1_int32, C1)
         call finish(1_int32, fr)
      endif
   case (8_int32)
      if (pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64, equal=.true.)) then
         call line('##circle', 1_int32, C2)
         call finish(1_int32, fr)
      endif
   case default
      if (pf_begin_plot(plot_id(k), width=600.0_real64, height=400.0_real64)) then
         call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.2_real64, 1.2_real64, always=.true.)
         if (fr == 1_int32) then
            call line('##a', 1_int32)
            call line('##b', 2_int32, C1)
            call line('##c', 3_int32)
         else
            call line('##c', 3_int32)
            call line('##b', 2_int32)
            call line('##a', 1_int32)
         endif
         call finish(1_int32, fr)
      endif
   endselect
   endsubroutine draw_case

   subroutine line(label, j, col)
   !< `pf_line` of the j-th line, of the colour `col` or the automatic one.
   character(len=*), intent(in)           :: label  !< Label.
   integer(int32),   intent(in)           :: j      !< Line.
   real(real64),     intent(in), optional :: col(4) !< Colour.

   call pf_line(label, xs(1:ns(j), j), ys(1:ns(j), j), spec=pf_spec(line_color=col))
   endsubroutine line

   subroutine finish(j, fr)
   !< The ranges the j-th plot is drawn with on the frame fr kept, and the plot ended.
   integer(int32), intent(in) :: j  !< Plot.
   integer(int32), intent(in) :: fr !< Frame.

   call pf_plot_limits(lims(1, j, fr), lims(2, j, fr), lims(3, j, fr), lims(4, j, fr))
   call pf_end_plot()
   endsubroutine finish

   function ids_ok() result(ok)
   !< figure_plot_hash's hashes (seeded with the window's ID: `core_get_id('')`) as recorded and equal to the core's,
   !< and the frame holds the plots the cases drew (10: two in case 1).
   logical        :: ok   !< All right.
   integer(int32) :: seed !< The window's ID.

   ok = .true.
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_state: next_frame returned false headless'
   if (ig_begin('plot frame state')) then
      seed = core_get_id('')
      ok = same_id('##line', seed) .and. same_id('line', seed) .and. same_id('a###b', seed) .and. &
           same_id('Temperature (K)', seed) .and. same_id('x##1', seed) .and. same_id('##', seed) .and. &
           same_id('###', seed) .and. same_id('a##', seed)
      call expect('ids', [plot_hash('##line', seed), plot_hash('line', seed), plot_hash('a###b', seed), &
                          plot_hash('Temperature (K)', seed), plot_hash('x##1', seed), plot_hash('##', seed), &
                          plot_hash('###', seed), plot_hash('a##', seed)])
   endif
   call ig_end()
   if (pf_plot_count() /= 10_int32) then
      write(output_unit, '(A,I0)') 'plots held by the frame: ', pf_plot_count()
      ok = .false.
   endif
   endfunction ids_ok

   function same_id(label, seed) result(same)
   !< A label's ID by figure_plot_hash and by the core equal.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: seed  !< The ID stack's top.
   logical                      :: same  !< Equal.

   same = plot_hash(label, seed) == core_get_id(label)
   if (.not. same) write(output_unit, '(A,A,A,2I12)') 'ID of "', label, '": ', plot_hash(label, seed), &
                                                      core_get_id(label)
   endfunction same_id

   pure function captured(k, fr) result(yes)
   !< The frames whose pictures are compared: the last, and the first of case 2 (before the fit).
   integer(int32), intent(in) :: k   !< Case.
   integer(int32), intent(in) :: fr  !< Frame.
   logical                    :: yes !< Captured.

   yes = fr == NF .or. (k == 2_int32 .and. fr == 1_int32)
   endfunction captured

   function plot_id(k) result(id)
   !< A case's plot ID.
   integer(int32), intent(in)    :: k   !< Case.
   character(len=:), allocatable :: id  !< ID.
   character(len=8)              :: tag !< The case's number.

   write(tag, '(I0)') k
   id = '##s'//trim(tag)
   endfunction plot_id

   function picture(k, fr) result(name)
   !< A case's picture of a frame.
   integer(int32), intent(in)    :: k    !< Case.
   integer(int32), intent(in)    :: fr   !< Frame.
   character(len=:), allocatable :: name !< File name.
   character(len=16)             :: tag  !< The case's and frame's numbers.

   write(tag, '(I0,A,I0)') k, '.', fr
   name = 'figure_test_plot_frame_state.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_state
