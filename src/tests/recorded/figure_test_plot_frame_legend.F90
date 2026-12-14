!< figure_test_plot_frame_legend, the Fortran plot frame's legend popups, scrolling, sorting and context menu.
program figure_test_plot_frame_legend
!< figure_test_plot_frame_legend, the Fortran plot frame's legend popups, scrolling, sorting and context menu.
!<
!< szaghi/figure#15 P10 (what P10-P12 left, night 2026-11-23 step 03), P27 (K12). Each case is a plot drawn by the
!< Fortran frame (`pf_*`) with scripted input (figure_testing), then 40 frames apart. Checked against the values
!< recorded from the frame where it equalled ImPlot's (figure_test_expect): on every frame the ranges of X1 and Y1, the
!< plot area's corners, the first entry's `legend_hovered` and the popup's `begin_legend_popup`, to the bit; pictures on
!< two frames (|d| <= 2, no pixel failing); in case 1, the entry hovered and its popup opened, then closed. The cases:
!<
!< 1. a legend entry's popup (`pf_begin_legend_popup`): the pointer on the entry, a right click opens it (a text in
!<    it), a click away closes it;
!< 2. a legend of 40 entries taller than the plot (clamped: scrollable), the wheel over it down three steps, up one;
!< 3. a horizontal legend outside, south, wider than the frame: the wheel scrolls it sideways;
!< 4. the legend sorted by label (ImPlot's `ImPlotLegendFlags_Sort`: `strcmp`, upper case first, a hidden `##` part
!<    counted);
!< 5. sorted and reversed (`ImPlotLegendFlags_Reverse`), horizontal;
!< 6. the legend's context menu (a right click on the legend off its entries): its picture, then 'SE' and 'H'
!<    clicked (the legend moves south-east, in a row), a click away closes it.
!<
!< The captures are `figure_test_plot_frame_legend.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ig_text, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_plot_limits, pf_plot_to_pixels, pf_setup_axes_limits, &
                              pf_setup_legend, pf_legend_hovered, pf_begin_legend_popup, pf_end_legend_popup
use figure_plot_items, only : pf_line, pf_spec
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_click, test_item_click, test_mouse_button, test_mouse_move, test_wheel

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 6_int32    !< Cases.
integer(int32), parameter :: NFMAX = 20_int32   !< Frames of a case at most.
integer(int32), parameter :: NP = 101_int32     !< Points of a line.
integer(int32), parameter :: NL = 40_int32      !< Lines.
integer(int32), parameter :: NSTATE = 10_int32  !< Values checked per frame.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, NL) !< The lines.
real(real64)              :: col(4, NL)         !< Their colours.
character(len=40)         :: lab(NL)            !< Their labels.
real(real64)              :: state(NSTATE, NFMAX) !< Per frame.
real(real64)              :: rx0, ry0           !< The plot area's top-left corner on case 1's first frame [pixels].
logical                   :: popup              !< Case 1's entry hovered and its popup opened, then closed.
logical                   :: ok                 !< The recorded checks passed.
integer(int32)            :: c, f, s, i, k      !< Case, frame, status, counters.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do k = 1_int32, NL
   do i = 1_int32, NP
      xs(i) = real(i - 1_int32, real64) * 0.1_real64
      ys(i, k) = sin(xs(i) + 0.15_real64 * real(k, real64)) * (1.0_real64 - 0.02_real64 * real(k, real64))
   enddo
   col(:, k) = [0.2_real64 + 0.6_real64 * modulo(0.37_real64 * real(k, real64), 1.0_real64), &
                0.3_real64 + 0.5_real64 * modulo(0.61_real64 * real(k, real64), 1.0_real64), &
                0.9_real64 - 0.6_real64 * modulo(0.23_real64 * real(k, real64), 1.0_real64), 1.0_real64]
enddo
rx0 = 0.0_real64
ry0 = 0.0_real64
popup = .false.
do c = 1_int32, NCASE
   state = 0.0_real64
   call labels(c)
   do f = 1_int32, nframes(c)
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_legend: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame legend', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (captured(c, f) > 0_int32) call test_capture(picture(c, captured(c, f)), s)
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_legend: next_frame returned false headless'
   enddo
   if (c == 1_int32) then ! the popup opened, the entry hovered, the popup closed at the end
      popup = any(state(10, :) > 0.5_real64) .and. any(state(9, :) > 0.5_real64) .and. state(10, NFMAX) < 0.5_real64
      if (.not. popup) write(output_unit, '(A)') 'case 1: the entry''s popup did not open and close'
   endif
   call expect_case(c)
enddo
call app%destroy()
call expect_done(ok)
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok .and. popup
if (.not. (ok .and. popup)) error stop 1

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
   case (1_int32, 2_int32, 3_int32)
      n = 14_int32
   case (6_int32)
      n = NFMAX
   case default
      n = 3_int32
   endselect
   endfunction nframes

   pure function captured(k, fr) result(n)
   !< The picture taken on a frame (0: none, 1: the last frame's, 2: a middle one's).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: n     !< Picture.

   n = 0_int32
   if (fr == nframes(k)) n = 1_int32
   select case (k)
   case (1_int32, 2_int32, 3_int32)
      if (fr == 8_int32) n = 2_int32
   case (6_int32)
      if (fr == 6_int32) n = 2_int32
   case default
      if (fr == 1_int32) n = 2_int32
   endselect
   endfunction captured

   subroutine labels(k)
   !< A case's labels.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: j !< Counter.

   do j = 1_int32, NL
      write(lab(j), '(A,I2.2)') 'series ', j
   enddo
   select case (k)
   case (1_int32)
      lab(1) = 'sine'
      lab(2) = 'shifted'
      lab(3) = 'third'
   case (3_int32)
      do j = 1_int32, 12_int32
         write(lab(j), '(A,I2.2,A)') 'a long label number ', j, ' here'
      enddo
   case (4_int32, 5_int32)
      lab(1) = 'delta'
      lab(2) = 'alpha'
      lab(3) = 'Charlie'
      lab(4) = 'bravo'
      lab(5) = 'alpha##2'
      lab(6) = 'echo'
   case (6_int32)
      lab(1) = 'b'
      lab(2) = 'a long label here'
   case default
   endselect
   endsubroutine labels

   pure function nlines(k) result(n)
   !< A case's lines.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: n !< Lines.

   select case (k)
   case (1_int32)
      n = 3_int32
   case (2_int32)
      n = NL
   case (3_int32)
      n = 12_int32
   case (6_int32)
      n = 2_int32
   case default
      n = 6_int32
   endselect
   endfunction nlines

   subroutine pointer(k, fr)
   !< A case's input after a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   select case (k)
   case (1_int32) ! the popup
      if (fr == 1_int32) call test_mouse_move(rx0 + 35.0_real64, ry0 + 21.0_real64)
      if (fr == 3_int32) call test_mouse_button(.true., 'right')
      if (fr == 4_int32) call test_mouse_button(.false., 'right')
      if (fr == 9_int32) call test_click(620.0_real64, 428.0_real64)
   case (2_int32) ! scrolling down a column
      if (fr == 1_int32) call test_mouse_move(rx0 + 40.0_real64, ry0 + 80.0_real64)
      if (fr == 3_int32 .or. fr == 5_int32 .or. fr == 7_int32) call test_wheel(-1.0_real64)
      if (fr == 10_int32) call test_wheel(1.0_real64)
   case (3_int32) ! scrolling a row sideways
      if (fr == 1_int32) call test_mouse_move(320.0_real64, 386.0_real64)
      if (fr == 3_int32 .or. fr == 5_int32 .or. fr == 7_int32) call test_wheel(-1.0_real64)
      if (fr == 10_int32) call test_wheel(1.0_real64)
   case (6_int32) ! the legend's context menu
      if (fr == 1_int32) call test_mouse_move(rx0 + 90.0_real64, ry0 + 20.0_real64)
      if (fr == 2_int32) call test_mouse_button(.true., 'right')
      if (fr == 3_int32) call test_mouse_button(.false., 'right')
      if (fr == 7_int32) call test_item_click('SE')
      if (fr == 12_int32) call test_item_click('H')
      if (fr == 16_int32) call test_click(620.0_real64, 428.0_real64)
   case default
   endselect
   endsubroutine pointer

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr  !< Case, frame.
   integer(int32)             :: j      !< Line.
   real(real64)               :: x0, y0 !< The plot area's corner.

   associate(v => state(:, fr))
      if (.not. pf_begin_plot(title(k), width=600.0_real64, height=merge(300.0_real64, 400.0_real64, &
                                                                          k == 2_int32))) return
      call pf_setup_axes_limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
      select case (k)
      case (3_int32)
         call pf_setup_legend('s', outside=.true., horizontal=.true.)
      case (4_int32)
         call pf_setup_legend(sort=.true.)
      case (5_int32)
         call pf_setup_legend(horizontal=.true., sort=.true., reverse=.true.)
      case default
      endselect
      do j = 1_int32, nlines(k)
         call pf_line(trim(lab(j)), xs, ys(:, j), spec=pf_spec(line_color=col(:, j)))
      enddo
      v(9) = merge(1.0_real64, 0.0_real64, pf_legend_hovered(trim(lab(1))))
      if (pf_begin_legend_popup(trim(lab(1)))) then
         v(10) = 1.0_real64
         call ig_text('the first line')
         call pf_end_legend_popup()
      endif
      call pf_plot_limits(v(1), v(2), v(3), v(4), 'x1', 'y1')
      call pf_plot_to_pixels(v(1), v(4), v(5), v(6), 'x1', 'y1')
      call pf_plot_to_pixels(v(2), v(3), v(7), v(8), 'x1', 'y1')
      if (fr == 1_int32 .and. k == 1_int32) then ! the plot area's corner, for the pointer's targets
         call pf_plot_to_pixels(0.0_real64, 1.5_real64, x0, y0, 'x1', 'y1')
         rx0 = x0
         ry0 = y0
      endif
      call pf_end_plot()
   endassociate
   endsubroutine draw_case

   pure function title(k) result(t)
   !< A case's plot title (its ID).
   integer(int32), intent(in) :: k !< Case.
   character(len=5)           :: t !< Title.

   t = '##lg'//achar(iachar('0') + k)
   endfunction title

   function picture(k, n) result(name)
   !< A case's n-th picture.
   integer(int32), intent(in)    :: k, n !< Case, picture.
   character(len=:), allocatable :: name !< File name.
   character(len=16)             :: tag  !< The case's and picture's numbers.

   write(tag, '(I0,A,I0)') k, '.', n
   name = 'figure_test_plot_frame_legend.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_legend
