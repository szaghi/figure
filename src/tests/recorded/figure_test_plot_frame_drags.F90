!< figure_test_plot_frame_drags, the Fortran plot frame's drag tools (figure_plot_tools), as recorded.
program figure_test_plot_frame_drags
!< figure_test_plot_frame_drags, the Fortran plot frame's drag tools (figure_plot_tools), as recorded.
!<
!< szaghi/figure#15 P12, step 3, P27 (K12). Each case is a plot with a vertical and a horizontal drag line, a drag point
!< and a drag rectangle (`pf_drag_line_x`, `pf_drag_line_y`, `pf_drag_point`, `pf_drag_rect`), drawn by the Fortran
!< frame on a few frames with synthetic input (its targets from the plot's state on that frame), then 40 frames apart.
!< Checked against the values recorded from the frame where it equalled ImPlot's (figure_test_expect): on every frame
!< the plot's ranges and plot area, the tools' values and what each returned (moved), to the bit; two pictures a case
!< (|d| <= 2 on every channel, no pixel failing). Also checked: the tools moved in cases 2 and 3; case 4's plot fitted
!< to the tools and not panned by the drag. The cases:
!<
!< 1. the tools drawn (the text colour, given colours, a 3-pixel line, a 6-pixel point) over a line;
!< 2. the vertical line, the horizontal line and the point dragged in turn;
!< 3. the rectangle moved by its centre (its grab circles pictured while the pointer rests in it), resized by a
!<    corner, its top edge dragged past its bottom (unordered while held, in order once released), its left edge
!<    double-clicked (to the plot's limit);
!< 4. a plot with only the tools: its first frame's fit takes their extent; a drag of the vertical line does not pan
!<    the plot.
!<
!< The captures are `figure_test_plot_frame_drags.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_plot_limits, pf_plot_to_pixels, pf_setup_axes_limits
use figure_plot_items, only : pf_line, pf_spec
use figure_plot_tools, only : pf_drag_line_x, pf_drag_line_y, pf_drag_point, pf_drag_rect
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_drag, test_mouse_button, test_mouse_move, test_next_frame

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 4_int32    !< Cases.
integer(int32), parameter :: NFMAX = 26_int32   !< Frames of a case at most.
integer(int32), parameter :: NP = 201_int32     !< Points of a line.
integer(int32), parameter :: NSTATE = 20_int32  !< Values checked per frame: ranges (4), plot area (4), the lines (2),
                                                !< the point (2), the rectangle (4), moved (4).
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: RED(4) = [1.0_real64, 0.15_real64, 0.1_real64, 1.0_real64]  !< The horizontal line's.
real(real64),   parameter :: GREEN(4) = [0.2_real64, 0.85_real64, 0.35_real64, 1.0_real64] !< The rectangle's.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP)     !< The line.
real(real64)              :: state(NSTATE, NFMAX) !< Per frame.
real(real64)              :: vx, vy, ptx, pty, rx0, rx1, ry0, ry1 !< The tools' values.
logical                   :: test_passed(NCASE) !< Per-case outcome of the checks not recorded.
logical                   :: ok                 !< The recorded checks passed.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.05_real64
   ys(i) = sin(xs(i))
enddo
do c = 1_int32, NCASE
   state = 0.0_real64
   vx = 3.0_real64
   vy = 0.5_real64
   ptx = 7.0_real64
   pty = -0.8_real64
   rx0 = 5.5_real64
   rx1 = 8.5_real64
   ry0 = 0.2_real64
   ry1 = 1.0_real64
   do f = 1_int32, nframes(c)
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_drags: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame drags', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (captured(c, f) > 0_int32) call test_capture(picture(c, captured(c, f)), s)
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! past Dear ImGui's double-click time: the next case's clicks are not a pair
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_drags: next_frame returned false headless'
   enddo
   select case (c)
   case (2_int32, 3_int32) ! the tools moved
      test_passed(c) = any(state(17:20, 1:nframes(c)) > 0.5_real64)
   case (4_int32) ! fitted to the tools, then not panned by the drag
      test_passed(c) = state(1, 2) == 3.0_real64 .and. state(2, 2) == 8.5_real64 .and. &
                       all(state(1:4, nframes(c)) == state(1:4, 2)) .and. state(9, nframes(c)) /= 3.0_real64
   case default
      test_passed(c) = .true.
   endselect
   call expect_case(c)
enddo
call app%destroy()
call expect_done(ok)
write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_drags checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok .and. all(test_passed)
if (.not. (ok .and. all(test_passed))) error stop 1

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
   case (1_int32)
      n = 3_int32
   case (2_int32)
      n = 20_int32
   case (3_int32)
      n = 26_int32
   case default
      n = 10_int32
   endselect
   endfunction nframes

   pure function captured(k, fr) result(n)
   !< The picture taken on a frame (0: none, 1: the last frame's, 2: another).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: n     !< Picture.

   n = 0_int32
   if (fr == nframes(k)) n = 1_int32
   select case (k)
   case (1_int32, 4_int32)
      if (fr == 1_int32) n = 2_int32
   case (2_int32)
      if (fr == 6_int32) n = 2_int32
   case (3_int32)
      if (fr == 4_int32) n = 2_int32
   endselect
   endfunction captured

   function px(v, fr) result(p)
   !< The pixel (rounded) of the abscissa v in the plot on frame fr.
   real(real64),   intent(in) :: v  !< Abscissa.
   integer(int32), intent(in) :: fr !< Frame.
   real(real64)               :: p  !< Pixel.

   associate(st => state(:, fr))
      p = real(nint(st(5) + (v - st(1)) / (st(2) - st(1)) * (st(7) - st(5))), real64)
   endassociate
   endfunction px

   function py(v, fr) result(p)
   !< The pixel (rounded) of the ordinate v in the plot on frame fr.
   real(real64),   intent(in) :: v  !< Ordinate.
   integer(int32), intent(in) :: fr !< Frame.
   real(real64)               :: p  !< Pixel.

   associate(st => state(:, fr))
      p = real(nint(st(6) + (st(4) - v) / (st(4) - st(3)) * (st(8) - st(6))), real64)
   endassociate
   endfunction py

   subroutine pointer(k, fr)
   !< A case's input on a frame (the targets from the plot's state on that frame).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: x, y  !< A target.
   integer(int32)             :: j     !< Counter.

   associate(st => state(:, fr))
      select case (k)
      case (2_int32)
         if (fr == 2_int32) then ! the vertical line
            x = px(st(9), fr)
            y = py(-1.2_real64, fr)
            call test_drag(x, y, x + 60.0_real64, y)
         elseif (fr == 8_int32) then ! the horizontal line
            x = px(1.0_real64, fr)
            y = py(st(10), fr)
            call test_drag(x, y, x, y + 40.0_real64)
         elseif (fr == 14_int32) then ! the point
            x = px(st(11), fr)
            y = py(st(12), fr)
            call test_drag(x, y, x - 50.0_real64, y - 30.0_real64)
         elseif (fr == 19_int32) then
            call away()
         endif
      case (3_int32)
         if (fr == 2_int32) then ! the centre
            x = px(0.5_real64 * (st(13) + st(14)), fr)
            y = py(0.5_real64 * (st(15) + st(16)), fr)
            call test_drag(x, y, x + 40.0_real64, y + 20.0_real64)
         elseif (fr == 8_int32) then ! the corner (x max, y max)
            x = px(st(14), fr)
            y = py(st(16), fr)
            call test_drag(x, y, x + 30.0_real64, y - 25.0_real64)
         elseif (fr == 14_int32) then ! the top edge, past the bottom
            x = px(0.5_real64 * (st(13) + st(14)), fr)
            y = py(st(16), fr)
            call test_drag(x, y, x, py(st(15), fr) + 30.0_real64)
         elseif (fr == 20_int32) then ! a double click on the left edge
            x = px(st(13), fr)
            y = py(0.5_real64 * (st(15) + st(16)), fr)
            call test_mouse_move(x, y)
            do j = 1_int32, 2_int32
               call test_next_frame()
               call test_mouse_button(.true.)
               call test_next_frame()
               call test_mouse_button(.false.)
            enddo
         elseif (fr == 25_int32) then
            call away()
         endif
      case (4_int32)
         if (fr == 3_int32) then
            x = px(st(9), fr)
            y = real(nint(0.5_real64 * (st(6) + st(8))), real64)
            call test_drag(x, y, x + 50.0_real64, y + 10.0_real64)
         elseif (fr == 9_int32) then
            call away()
         endif
      case default
      endselect
   endassociate
   endsubroutine pointer

   subroutine away()
   !< The pointer away from the window.

   call test_mouse_move(-100.0_real64, -100.0_real64)
   endsubroutine away

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.
   character(len=8)           :: id    !< Plot's ID.

   write(id, '(A,I0)') '##dr', k
   associate(v => state(:, fr))
      if (.not. pf_begin_plot(trim(id), width=600.0_real64, height=400.0_real64)) return
      if (k /= 4_int32) then
         call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
         call pf_line('##sine', xs, ys, spec=pf_spec(line_color=C1))
      endif
      v(17) = merge(1.0_real64, 0.0_real64, pf_drag_line_x(1_int32, vx))
      v(18) = merge(1.0_real64, 0.0_real64, pf_drag_line_y(2_int32, vy, color=RED, thickness=3.0_real64))
      v(19) = merge(1.0_real64, 0.0_real64, pf_drag_point(3_int32, ptx, pty, radius=6.0_real64))
      v(20) = merge(1.0_real64, 0.0_real64, pf_drag_rect(4_int32, rx0, rx1, ry0, ry1, color=GREEN))
      call pf_plot_limits(v(1), v(2), v(3), v(4))
      call pf_plot_to_pixels(v(1), v(4), v(5), v(6))
      call pf_plot_to_pixels(v(2), v(3), v(7), v(8))
      call pf_end_plot()
      v(9) = vx
      v(10) = vy
      v(11) = ptx
      v(12) = pty
      v(13) = rx0
      v(14) = rx1
      v(15) = ry0
      v(16) = ry1
   endassociate
   endsubroutine draw_case

   function picture(k, n) result(name)
   !< A case's n-th picture.
   integer(int32), intent(in)    :: k, n !< Case, picture.
   character(len=:), allocatable :: name !< File name.
   character(len=16)             :: tag  !< The case's and picture's numbers.

   write(tag, '(I0,A,I0)') k, '.', n
   name = 'figure_test_plot_frame_drags.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_drags
