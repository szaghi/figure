!< figure_test_plot_frame_collapsed, the Fortran plot frame in a collapsed window (`SkipItems`), as recorded.
program figure_test_plot_frame_collapsed
!< figure_test_plot_frame_collapsed, the Fortran plot frame in a collapsed window (`SkipItems`), as recorded.
!<
!< szaghi/figure#15 P12 (what P10-P12 left, night 2026-11-23 step 11), P27 (K12). A window collapsed on its first four
!< frames, then opened, holding a plot, a 1 x 2 subplot, two aligned plots, a colour bar and a colour-scale legend,
!< drawn by the Fortran frame (`pf_*`: figure_core's `core_window_collapsed`) on every frame whatever its begin returned
!< (a program may). Checked against the values recorded from the frame where it equalled ImPlot's (figure_test_expect;
!< ImPlot's `BeginPlot`, `BeginSubplots`, `BeginAlignedPlots`, `ColormapScale` and FIGURE's legend return false or
!< draw nothing while the window's items are skipped): what each begin returned on every frame; the pictures collapsed
!< and opened (the plots' first fit made on the first frame they are drawn), |d| <= 2, no pixel failing. Checked as
!< such: the begins false while collapsed, true once opened.
!<
!< The captures are `figure_test_plot_frame_collapsed.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_same_line, ig_set_next_window
use figure_cimgui_enums, only : ImGuiCond_Always
use figure_core_window, only : core_next_window_collapsed
use figure_plot_colorbar, only : pf_colormap_legend
use figure_plot_colormaps, only : cm_colormap
use figure_plot_frame, only : pf_begin_aligned, pf_begin_plot, pf_begin_subplots, pf_colormap_scale, pf_end_aligned, &
                              pf_end_plot, pf_end_subplots
use figure_plot_items, only : pf_line, pf_spec
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 700_int32      !< Display width [pixels].
integer(int32), parameter :: H = 560_int32      !< Display height [pixels].
integer(int32), parameter :: NF = 8_int32       !< Frames.
integer(int32), parameter :: NP = 101_int32     !< Points of a line.
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP)     !< A line.
logical                   :: got(5, NF)         !< What each begin returned, per frame.
logical                   :: ok(2)              !< The checks: the recorded ones, the begins' values.
integer(int32)            :: f, s, i            !< Frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.1_real64
   ys(i) = sin(xs(i))
enddo
got = .false.
do f = 1_int32, NF
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_collapsed: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (f == 1_int32) call core_next_window_collapsed(.true., ImGuiCond_Always)
   if (f == 5_int32) call core_next_window_collapsed(.false., ImGuiCond_Always)
   if (ig_begin('collapsible')) continue
   call draw(got(:, f)) ! whatever ig_begin returned
   call ig_end()
   if (f == 4_int32) call test_capture(picture(1_int32), s)
   if (f == NF) call test_capture(picture(2_int32), s)
enddo
do i = 1_int32, 40_int32
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_collapsed: next_frame returned false headless'
enddo
call expect_checks()
ok(2) = .not. any(got(1:3, 1:4)) .and. all(got(1:3, 5:NF)) ! false collapsed, true opened
if (.not. ok(2)) write(output_unit, '(A)') 'the begins are not false collapsed and true opened'
call app%destroy()
call expect_done(ok(1))

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_collapsed checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine expect_checks()
   !< The checks: what each begin returned on every frame, the pictures collapsed and opened.
   integer(int32)    :: fr    !< Frame.
   character(len=48) :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A)') 'frame ', fr, ' begins'
      call expect(trim(label), got(:, fr))
   enddo
   call expect_capture('picture collapsed', picture(1_int32))
   call expect_capture('picture opened', picture(2_int32))
   endsubroutine expect_checks

   subroutine draw(v)
   !< The window's content: v what the plot's, the subplot's and the aligned group's begins
   !< returned.
   logical, intent(inout) :: v(:) !< Begins.
   integer(int32)         :: k    !< Cell, plot.

   v(1) = pf_begin_plot('Plot##cl', width=420.0_real64, height=200.0_real64)
   if (v(1)) then
      call pf_line('sine', xs, ys, spec=pf_spec(line_color=C1))
      call pf_end_plot()
   endif
   call ig_same_line()
   call pf_colormap_scale('bar', -1.0_real64, 1.0_real64, height=200.0_real64)
   call ig_same_line()
   call pf_colormap_legend('##leg', cm_colormap('Viridis'), 0.0_real64, 1.0_real64, height=200.0_real64)
   v(2) = pf_begin_subplots('Cells##cl', 1_int32, 2_int32, height=140.0_real64)
   if (v(2)) then
      do k = 1_int32, 2_int32
         if (pf_begin_plot(merge('##c1', '##c2', k == 1_int32))) then
            call pf_line('##s', xs, ys, spec=pf_spec(line_color=C1))
            call pf_end_plot()
         endif
      enddo
      call pf_end_subplots()
   endif
   v(3) = pf_begin_aligned('pair##cl', horizontal=.true.)
   if (v(3)) then
      do k = 1_int32, 2_int32
         if (k == 2_int32) call ig_same_line()
         if (pf_begin_plot(merge('##a1', '##a2', k == 1_int32), width=300.0_real64, height=140.0_real64)) then
            call pf_line('##s', xs, ys, spec=pf_spec(line_color=C1))
            call pf_end_plot()
         endif
      enddo
      call pf_end_aligned()
   endif
   endsubroutine draw

   function picture(k) result(name)
   !< The k-th picture.
   integer(int32), intent(in)    :: k    !< Picture.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< Its number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_collapsed.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_collapsed
