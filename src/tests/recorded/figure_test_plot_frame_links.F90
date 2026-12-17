!< figure_test_plot_frame_links, the Fortran plot frame's axes linked across plots (`pf_link_axis`), as recorded.
program figure_test_plot_frame_links
!< figure_test_plot_frame_links, the Fortran plot frame's axes linked across plots (`pf_link_axis`), as recorded.
!<
!< szaghi/figure#15 P12, step 2, P27 (K12). Each case is drawn by the Fortran frame (`pf_link_axis`, ImPlot's
!< `SetupAxisLinks` behaviour) on a few frames, with synthetic input at given frames (its targets from the plots'
!< corners on the case's first frame), then 40 frames apart. Checked against the values recorded from the frame where
!< it equalled ImPlot's (figure_test_expect): on every frame each plot's X1, Y1 (and Y2) ranges and the pixels of its
!< plot area's corners, to the bit; the pictures of the first frame and the last (|d| <= 2, no pixel failing). The
!< cases:
!<
!< 1. three stacked plots, x linked in one group, their data of different extents: on the first frame each fits its
!<    own, then the three share the first plot's range; the wheel over the third zooms the three;
!< 2. two plots' Y2 linked (their X1 not): a drag over the second plot's Y2 labels pans both Y2;
!< 3. a group whose first plot is drawn on the first frame only: the second plot takes its range on the next frame;
!< 4. two plots linked on X1 and Y2 for four frames, then no longer linked, a pan in the second: X1 apart at once, Y2
!<    still pushing its range to the group (ImPlot keeps an X2..Y3 link: the Dear ImGui build's behaviour, mirrored).
!<
!< The captures are `figure_test_plot_frame_links.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_link_axis, pf_plot_limits, pf_plot_to_pixels, &
                              pf_set_axes, pf_setup_axis
use figure_plot_items, only : pf_line, pf_spec
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_drag, test_mouse_move, test_wheel

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 640_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 4_int32    !< Cases.
integer(int32), parameter :: NFMAX = 12_int32   !< Frames of a case at most.
integer(int32), parameter :: NP = 201_int32     !< Points of a line.
integer(int32), parameter :: NPLOT = 3_int32    !< Plots of a case at most.
integer(int32), parameter :: NV = 10_int32      !< Values per plot: X1, Y1 ranges, corners, Y2's range.
integer(int32), parameter :: NSTATE = NV * NPLOT !< Values checked per frame.
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64] !< Another.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, 4)  !< The lines.
real(real64)              :: state(NSTATE, NFMAX) !< Per frame.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.05_real64
   ys(i, 1) = sin(xs(i))
   ys(i, 2) = 10.0_real64**(0.6_real64 * xs(i))
   ys(i, 3) = 0.6_real64 * cos(1.3_real64 * xs(i))
   ys(i, 4) = 100.0_real64 * sin(0.5_real64 * xs(i))
enddo
do c = 1_int32, NCASE
   state = 0.0_real64
   do f = 1_int32, nframes(c)
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_links: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame links', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (captured(c, f) > 0_int32) call test_capture(picture(c, captured(c, f)), s)
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! past Dear ImGui's double-click time: the next case's clicks are not a pair
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_links: next_frame returned false headless'
   enddo
   call expect_case(c)
enddo
call app%destroy()
call expect_done()

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's state, the pictures.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr, n !< Frame, picture.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, nframes(k)
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' state'
      call expect_close(trim(label), state(:, fr))
   enddo
   do n = 1_int32, 2_int32
      write(label, '(A,I0,A,I0)') 'case ', k, ' picture ', n
      call expect_capture(trim(label), picture(k, n))
   enddo
   endsubroutine expect_case

   pure function nframes(k) result(n)
   !< A case's frames.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: n !< Frames.

   select case (k)
   case (3_int32)
      n = 6_int32
   case (1_int32)
      n = 10_int32
   case default
      n = 12_int32
   endselect
   endfunction nframes

   pure function captured(k, fr) result(n)
   !< The picture taken on a frame (0: none, 1: the last frame's, 2: the first frame's).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: n     !< Picture.

   n = 0_int32
   if (fr == nframes(k)) n = 1_int32
   if (fr == 1_int32) n = 2_int32
   endfunction captured

   function pix(k, j, fr) result(v)
   !< A pixel of the plot k on frame fr: j 1, 2 the corner (x min, y max), 3, 4 the corner (x max, y min).
   integer(int32), intent(in) :: k, j, fr !< Plot, coordinate, frame.
   real(real64)               :: v        !< Pixel.

   v = state(NV * (k - 1_int32) + 4_int32 + j, fr)
   endfunction pix

   subroutine pointer(k, fr)
   !< A case's input on a frame (the targets from the case's first frame).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: x, y  !< A target.

   select case (k)
   case (1_int32) ! the wheel over the third plot
      x = real(nint(0.5_real64 * (pix(3, 1, 1) + pix(3, 3, 1))), real64)
      y = real(nint(0.5_real64 * (pix(3, 2, 1) + pix(3, 4, 1))), real64)
      if (fr == 4_int32) call test_mouse_move(x, y)
      if (fr == 5_int32 .or. fr == 7_int32) call test_wheel(1.0_real64)
      if (fr == 8_int32) call away()
   case (2_int32) ! a drag over the second plot's Y2 labels
      x = real(nint(pix(2, 3, 1) + 20.0_real64), real64)
      y = real(nint(0.5_real64 * (pix(2, 2, 1) + pix(2, 4, 1))), real64)
      if (fr == 3_int32) call test_drag(x, y, x, y + 50.0_real64)
      if (fr == 10_int32) call away()
   case (4_int32) ! a pan in the second plot, after the links stopped
      x = real(nint(0.5_real64 * (pix(2, 1, 1) + pix(2, 3, 1))), real64)
      y = real(nint(0.5_real64 * (pix(2, 2, 1) + pix(2, 4, 1))), real64)
      if (fr == 5_int32) call test_drag(x, y, x - 70.0_real64, y + 30.0_real64)
      if (fr == 11_int32) call away()
   case default
   endselect
   endsubroutine pointer

   subroutine away()
   !< The pointer away from the window.

   call test_mouse_move(-100.0_real64, -100.0_real64)
   endsubroutine away

   subroutine draw_case(k, fr)
   !< A case's plots on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: j     !< Plot.

   select case (k)
   case (1_int32)
      do j = 1_int32, 3_int32
         if (pbegin(j, 'it', 190.0_real64)) then
            call pf_link_axis('x1', 'it')
            call line(min(100_int32 * j, NP), merge(1_int32, j + 1_int32, j == 1_int32))
            call pend(j, fr, .false.)
         endif
      enddo
   case (2_int32)
      do j = 1_int32, 2_int32
         if (pbegin(j, 'y2', 280.0_real64)) then
            call pf_setup_axis('y2')
            call pf_link_axis('y2', 'y2 group')
            call line(NP, 1_int32)
            call pf_set_axes('x1', 'y2')
            call line(NP, merge(2_int32, 4_int32, j == 1_int32))
            call pend(j, fr, .true.)
         endif
      enddo
   case (3_int32)
      do j = 1_int32, 2_int32
         if (j == 1_int32 .and. fr > 1_int32) cycle
         if (pbegin(j, 'gone', 280.0_real64)) then
            call pf_link_axis('x1', 'gone')
            call line(100_int32 * j, 3_int32)
            call pend(j, fr, .false.)
         endif
      enddo
   case default
      do j = 1_int32, 2_int32
         if (pbegin(j, 'u3', 280.0_real64)) then
            call pf_setup_axis('y2')
            if (fr <= 4_int32) then
               call pf_link_axis('x1', 'u3x')
               call pf_link_axis('y2', 'u3y')
            endif
            call line(80_int32 * j, 1_int32)
            call pf_set_axes('x1', 'y2')
            call line(80_int32 * j, 4_int32)
            call pend(j, fr, .true.)
         endif
      enddo
   endselect
   endsubroutine draw_case

   function pbegin(j, prefix, height) result(visible)
   !< `pf_begin_plot` of a case's j-th plot, 600 pixels wide.
   integer(int32),   intent(in) :: j       !< Plot.
   character(len=*), intent(in) :: prefix  !< The case's prefix.
   real(real64),     intent(in) :: height  !< Height.
   logical                      :: visible !< Plot visible.

   visible = pf_begin_plot('##'//prefix//achar(48_int32 + j), width=600.0_real64, height=height)
   endfunction pbegin

   subroutine line(n, j)
   !< `pf_line` of the first n points of the j-th line.
   integer(int32), intent(in) :: n !< Points.
   integer(int32), intent(in) :: j !< Line.

   call pf_line('##l', xs(1:n), ys(1:n, j), spec=pf_spec(line_color=merge(C1, C2, j /= 4_int32)))
   endsubroutine line

   subroutine pend(j, fr, y2)
   !< The j-th plot's ranges (X1, Y1, and Y2 if set up) and the pixels of its corners kept, the plot ended.
   integer(int32), intent(in) :: j, fr  !< Plot, frame.
   logical,        intent(in) :: y2     !< Y2 set up.
   integer(int32)             :: o      !< Offset.
   real(real64)               :: d1, d2 !< Unused x range.

   o = NV * (j - 1_int32)
   associate(v => state(o + 1_int32:o + NV, fr))
      call pf_plot_limits(v(1), v(2), v(3), v(4), 'x1', 'y1')
      call pf_plot_to_pixels(v(1), v(4), v(5), v(6), 'x1', 'y1')
      call pf_plot_to_pixels(v(2), v(3), v(7), v(8), 'x1', 'y1')
      if (y2) call pf_plot_limits(d1, d2, v(9), v(10), 'x1', 'y2')
      call pf_end_plot()
   endassociate
   endsubroutine pend

   function picture(k, n) result(name)
   !< A case's n-th picture.
   integer(int32), intent(in)    :: k, n !< Case, picture.
   character(len=:), allocatable :: name !< File name.
   character(len=16)             :: tag  !< The case's and picture's numbers.

   write(tag, '(I0,A,I0)') k, '.', n
   name = 'figure_test_plot_frame_links.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_links
