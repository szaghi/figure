!< figure_test_plot_frame_dnd, the Fortran plot frame's drop targets (`pf_drop_target`), as recorded.
program figure_test_plot_frame_dnd
!< figure_test_plot_frame_dnd, the Fortran plot frame's drop targets (`pf_drop_target`), as recorded.
!<
!< szaghi/figure#15 P10 (what P10-P12 left, night 2026-11-23 step 10), P27 (K12). A tree's leaf is a drag source
!< (`ig_drag_source`, type 'case'); beside it a plot of the Fortran frame with three drop targets (`pf_drop_target`):
!< its area (the drop's point in plot units), its x axis, its legend; three drags (to the area, the x axis's labels,
!< the legend). Checked against the values recorded where the frame equalled ImPlot through FIGURE's API
!< (`ip_drop_target`: `fig_dnd_plot_target` over ImPlot's `BeginDragDropTargetPlot`, `...Axis`, `...Legend`;
!< figure_test_expect): the targets' points; on every frame each target's drop (and its payload, its point); the
!< pictures with the payload over the area (the target's highlight) and at the end (|d| <= 2 on every channel, no pixel
!< failing). Each target's drop is seen once.
!<
!< The captures are `figure_test_plot_frame_dnd.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_drag_source, ig_end, ig_item_rect, ig_set_next_window, ig_tree_node, &
                   ig_tree_pop, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_drop_target, pf_end_plot, pf_plot_to_pixels, pf_setup_axes_limits
use figure_plot_items, only : pf_line
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_button, test_mouse_move, test_next_frame

implicit none
integer(int32), parameter :: W = 700_int32      !< Display width [pixels].
integer(int32), parameter :: H = 460_int32      !< Display height [pixels].
integer(int32), parameter :: NF = 44_int32      !< Frames.
type(app_object)          :: app                !< Application.
real(real64)              :: state(8, NF)       !< Per frame: drops (area, axis, legend), lengths, x, y.
real(real64)              :: leaf(4), area(2), xaxis(2), lg(2) !< The source, the targets' points.
character(len=:), allocatable :: payload        !< A payload.
logical                   :: ok(2)              !< Each drop once, the recorded checks.
integer(int32)            :: f, s, i            !< Frame, status, counter.
character(len=16)         :: tag                !< A frame's number.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
state = 0.0_real64
do f = 1_int32, NF
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_dnd: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('plot frame dnd', flags=ImGuiWindowFlags_NoDecoration)) call draw(state(:, f), f)
   call ig_end()
   if (f == 9_int32) call test_capture(picture(1_int32), s)
   if (f == NF) call test_capture(picture(2_int32), s)
   select case (f)
   case (3_int32)
      call drag(leaf, area)
   case (16_int32)
      call drag(leaf, xaxis)
   case (29_int32)
      call drag(leaf, lg)
   case default
   endselect
enddo
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, 40_int32
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_dnd: next_frame returned false headless'
enddo
ok(1) = sum(state(1, :)) == 1.0_real64 .and. sum(state(2, :)) == 1.0_real64 .and. &
        sum(state(3, :)) == 1.0_real64 ! each target's drop once
if (.not. ok(1)) write(output_unit, '(A,3F5.1)') 'drops: ', sum(state(1, :)), sum(state(2, :)), sum(state(3, :))
call expect('target points', [area, xaxis, lg])
do f = 1_int32, NF
   write(tag, '(I0)') f
   call expect_close('frame '//trim(tag)//' state', state(:, f))
enddo
call expect_capture('picture 1', picture(1_int32))
call expect_capture('picture 2', picture(2_int32))
call app%destroy()
call expect_done(ok(2))

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_dnd checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine draw(v, fr)
   !< The source and the plot.
   real(real64),   intent(inout) :: v(:) !< State.
   integer(int32), intent(in)    :: fr   !< Frame.
   real(real64)                  :: x, y !< A drop's point.
   real(real64)                  :: lx(2) = [0.0_real64, 4.0_real64], ly(2) = [0.0_real64, 1.0_real64] !< A line.

   if (ig_tree_node('mesh-A', leaf=.true.)) call ig_tree_pop()
   call ig_item_rect(leaf(1), leaf(2), leaf(3), leaf(4))
   if (ig_drag_source('case', 'mesh-A', preview='case mesh-A')) continue
   x = -1.0_real64
   y = -1.0_real64
   if (pf_begin_plot('Drop here##dnd', width=560.0_real64, height=380.0_real64)) then
      call pf_setup_axes_limits(0.0_real64, 4.0_real64, 0.0_real64, 1.0_real64)
      call pf_line('line', lx, ly)
      if (fr == 1_int32) then ! the targets' points
         call pf_plot_to_pixels(2.7_real64, 0.4_real64, area(1), area(2))
         call pf_plot_to_pixels(1.0_real64, 0.0_real64, xaxis(1), xaxis(2))
         xaxis(2) = xaxis(2) + 12.0_real64 ! below the plot area: the tick labels
         call pf_plot_to_pixels(0.0_real64, 1.0_real64, lg(1), lg(2))
         lg = lg + [30.0_real64, 18.0_real64] ! the legend, north-west inside
      endif
      if (pf_drop_target('case', payload, x=x, y=y)) call drop(v, 1_int32, x, y)
      if (pf_drop_target('case', payload, axis='x1')) call drop(v, 2_int32, x, y)
      if (pf_drop_target('case', payload, legend=.true.)) call drop(v, 3_int32, x, y)
      call pf_end_plot()
   endif
   endsubroutine draw

   subroutine drop(v, k, x, y)
   !< A drop on the target k: seen, its payload's length (negative if not 'mesh-A'), the area's point.
   real(real64),   intent(inout) :: v(:) !< State.
   integer(int32), intent(in)    :: k    !< Target.
   real(real64),   intent(in)    :: x, y !< The drop's point.

   v(k) = 1.0_real64
   v(3 + k) = real(len(payload), real64)
   if (payload /= 'mesh-A') v(3 + k) = -v(3 + k)
   if (k == 1_int32) then
      v(7) = x
      v(8) = y
   endif
   endsubroutine drop

   subroutine drag(from, to)
   !< A drag with the left button from the centre of `from` to `to`, as figure_test_dnd's (two moves, a pause, the
   !< release).
   real(real64), intent(in) :: from(4) !< Source rectangle [pixels].
   real(real64), intent(in) :: to(2)   !< Target point [pixels].
   real(real64)             :: c(2)    !< Source centre.

   c = [0.5_real64 * (from(1) + from(3)), 0.5_real64 * (from(2) + from(4))]
   call test_mouse_move(c(1), c(2))
   call test_next_frame()
   call test_next_frame()
   call test_mouse_button(.true.)
   call test_next_frame()
   call test_mouse_move(c(1) + 20.0_real64, c(2) + 10.0_real64)
   call test_next_frame()
   call test_mouse_move(to(1), to(2))
   call test_next_frame()
   call test_next_frame()
   call test_mouse_button(.false.)
   call test_next_frame()
   call test_mouse_move(-100.0_real64, -100.0_real64)
   endsubroutine drag

   function picture(k) result(name)
   !< The k-th picture.
   integer(int32), intent(in)    :: k    !< Picture.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: t    !< Its number.

   write(t, '(I0)') k
   name = 'figure_test_plot_frame_dnd.'//trim(t)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_dnd
