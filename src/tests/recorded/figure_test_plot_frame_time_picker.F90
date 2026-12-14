!< figure_test_plot_frame_time_picker, a time axis's date and time pickers in the Fortran frame's axis menu, as
!< recorded.
program figure_test_plot_frame_time_picker
!< figure_test_plot_frame_time_picker, a time axis's date and time pickers in the Fortran frame's axis menu, as
!< recorded.
!<
!< szaghi/figure#15, figure_plot_time_picker, P27 (K12). One plot with a time x axis (ten days from 2020-01-01 00:00
!< UTC), drawn by the Fortran frame on NF frames and driven by scripted input: a right click on the x axis opens its
!< menu; "Min Time" opened (a time picker over a month of days); its hour combo opened, 05 picked; the month's button
!< (the year's months), March picked (March's days), the 20th picked; then "Max Time" opened (March: the range's max
!< was moved past its new min), its month's button, its year browsed back with the arrow, the year's button (twenty
!< years). Checked against the values recorded from the frame where it equalled ImPlot's (figure_test_expect): the
!< pictures of six moments (|d| <= 2, no pixel failing) and the axes' ranges of every frame, to the bit (the picks set
!< the range: 05:00, then March 20th, 05:00); checked as such: the range moved, every scripted click found its item.
!< The input is spaced seven frames apart: a click takes its frames (move, press, release), a popup one more to show,
!< and the item recorder answers from the frames before (five frames apart was too close).
!<
!< The captures are `figure_test_plot_frame_time_picker.*.png.tmp`, removed once checked
!< (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_plot_limits, pf_setup_axes, pf_setup_axes_limits
use figure_plot_items, only : pf_line
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_click, test_item_click, test_mouse_button, test_mouse_move, &
                          test_popup_rect

implicit none
integer(int32), parameter :: W = 900_int32      !< Display width [pixels].
integer(int32), parameter :: H = 640_int32      !< Display height [pixels].
integer(int32), parameter :: NF = 80_int32      !< Frames.
integer(int32), parameter :: NPIC = 6_int32     !< Pictures.
integer(int32), parameter :: SHOTS(NPIC) = [15_int32, 22_int32, 36_int32, 43_int32, 71_int32, 79_int32] !< When.
real(real64),   parameter :: T0 = 1577836800.0_real64 !< 2020-01-01 00:00 UTC.
type(app_object)          :: app               !< Application.
real(real64)              :: tx(11), ty(11)    !< A line.
real(real64)              :: lim(4, NF)        !< The ranges per frame.
logical                   :: ok(2)             !< The checks: the recorded ones, the range moved and no click
                                               !< missed.
logical                   :: missed = .false.  !< A scripted click found no item.
integer(int32)            :: f, s, i, k        !< Frame, status, counters.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, 11_int32
   tx(i) = T0 + real(i - 1_int32, real64) * 86400.0_real64
   ty(i) = sin(real(i, real64))
enddo
lim = 0.0_real64
do f = 1_int32, NF
   call pointer(f)
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_time_picker: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('plot frame time picker', flags=ImGuiWindowFlags_NoDecoration)) call draw(lim(:, f))
   call ig_end()
   do k = 1_int32, NPIC
      if (f == SHOTS(k)) call test_capture(picture(k), s)
   enddo
enddo
call test_mouse_move(880.0_real64, 630.0_real64) ! the menus closed by a click outside them
do i = 1_int32, 40_int32
   if (i == 2_int32) call test_mouse_button(.true.)
   if (i == 3_int32) call test_mouse_button(.false.)
   if (i == 4_int32) call test_mouse_move(-100.0_real64, -100.0_real64)
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_time_picker: next_frame returned false headless'
enddo
call app%destroy()
call expect_checks()
ok(2) = lim(1, NF) /= T0 .and. .not. missed
if (lim(1, NF) == T0) write(output_unit, '(A,4ES24.16)') 'the range did not move, last frame: ', lim(:, NF)
call expect_done(ok(1))

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_time_picker checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine expect_checks()
   !< The checks: the pictures of the six moments, the ranges of every frame.
   integer(int32)    :: fr, n !< Frame, picture.
   character(len=48) :: label !< Label.

   do n = 1_int32, NPIC
      write(label, '(A,I0)') 'picture ', n
      call expect_capture(trim(label), picture(n))
   enddo
   do fr = 1_int32, NF
      write(label, '(A,I0,A)') 'f', fr, ' ranges'
      call expect_close(trim(label), lim(:, fr))
   enddo
   endsubroutine expect_checks

   subroutine pointer(fr)
   !< The input queued before a frame.
   integer(int32), intent(in) :: fr !< Frame.

   select case (fr)
   case (2_int32)
      call test_mouse_move(300.0_real64, 352.0_real64) ! over the x axis's tick labels
   case (3_int32)
      call test_mouse_button(.true., 'right')
   case (4_int32)
      call test_mouse_button(.false., 'right')
   case (9_int32)
      call click('Min Time')
   case (16_int32) ! the hour combo, the menu's first item (a combo is recorded without its label)
      call click_at(18.0_real64, 17.0_real64)
   case (23_int32)
      call click('05')
   case (30_int32)
      call click('January 2020')
   case (37_int32)
      call click('Mar')
   case (44_int32)
      call click('20')
   case (51_int32)
      call click('Max Time')
   case (58_int32)
      call click('March 2020')
   case (65_int32)
      call click('##Up')
   case (72_int32)
      call click('2019')
   case default
   endselect
   endsubroutine pointer

   subroutine click_at(dx, dy)
   !< A click at a point of the innermost popup open in the last frame, from its top-left corner (a combo, which the
   !< item recorder keeps without its label).
   real(real64), intent(in) :: dx, dy         !< Offset [pixels].
   real(real64)             :: x0, y0, x1, y1 !< The popup.
   logical                  :: found          !< A popup open.

   call test_popup_rect(x0, y0, x1, y1, found)
   if (.not. found) then
      missed = .true.
      write(output_unit, '(A)') 'not clicked: no popup open'
      return
   endif
   call test_click(x0 + dx, y0 + dy)
   endsubroutine click_at

   subroutine click(path)
   !< A click on an item of the last frame; a missing item recorded (the check of the ranges fails).
   character(len=*), intent(in) :: path !< Item.
   integer(int32)               :: st   !< Status.

   call test_item_click(path, stat=st)
   if (st /= 0_int32) then
      missed = .true.
      write(output_unit, '(A,A)') 'not clicked: ', trim(figure_last_error())
   endif
   endsubroutine click

   subroutine draw(v)
   !< The plot; its ranges.
   real(real64), intent(out) :: v(4) !< X1's and Y1's ranges.

   v = 0.0_real64
   if (pf_begin_plot('Time picker', width=600.0_real64, height=360.0_real64)) then
      call pf_setup_axes('date', 'y', xscale='time')
      call pf_setup_axes_limits(T0, T0 + 10.0_real64 * 86400.0_real64, -1.5_real64, 1.5_real64)
      call pf_line('y', tx, ty)
      call pf_plot_limits(v(1), v(2), v(3), v(4))
      call pf_end_plot()
   endif
   endsubroutine draw

   function picture(k) result(name)
   !< A moment's picture.
   integer(int32), intent(in)    :: k    !< Picture.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< Its number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_time_picker.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_time_picker
