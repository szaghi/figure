!< figure_test_plot_frame_colorbar, the Fortran plot frame's colour-scale legend (`pf_colormap_legend`), as recorded.
program figure_test_plot_frame_colorbar
!< figure_test_plot_frame_colorbar, the Fortran plot frame's colour-scale legend (`pf_colormap_legend`), as recorded.
!<
!< szaghi/figure#15 P10 (what P10-P12 left, night 2026-11-23 step 07), P27 (K12). Each case draws legends with the
!< Fortran frame (`pf_colormap_legend`, `pf_colormap_legend_edit`) on NF frames, then 40 frames apart, with scripted
!< input. Checked against the values recorded from the frame where it equalled FIGURE's `ip_colormap_legend`
!< (native/figure_colormap.cpp over ImPlot; figure_test_expect): the picture of the last frame (|d| <= 2, no pixel
!< failing) and, for the edited legend, its range on every frame, to the bit; checked as such: the edit moved the
!< range. The cases:
!<
!< 1. vertical, continuous, linear, the default size and "%g"; beside it 8 levels labelled '%.0f' (the edges' digits
!<    raised: 12.5, 37.5), a given width and height;
!< 2. horizontal on a log scale, the room left (width < 0), continuous, and 5 levels of a reversed range;
!< 3. symlog continuous, ticks thinned to their labels' room; a text format; '%+.2e' edges;
!< 4. the edited legend: a drag along the bar (the range moves), the wheel over it (zoomed about the pointer), on a log
!<    scale.
!<
!< The captures are `figure_test_plot_frame_colorbar.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_same_line, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_colorbar, only : pf_colormap_legend, pf_colormap_legend_edit
use figure_plot_colormaps, only : cm_colormap
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_drag, test_mouse_move, test_wheel

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 4_int32    !< Cases.
integer(int32), parameter :: NF = 16_int32      !< Frames per case.
type(app_object)          :: app                !< Application.
real(real64)              :: state(2, NF)       !< The edited range per frame.
real(real64)              :: rng(2)             !< The edited range.
logical                   :: ok(2)              !< The checks: the recorded ones, the edit moved the range.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
ok(2) = .false.
do c = 1_int32, NCASE
   state = 0.0_real64
   rng = [1.0e-2_real64, 1.0e3_real64]
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_colorbar: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame colorbar', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c)
      call ig_end()
      state(:, f) = rng
      if (f == NF) call test_capture(picture(c), s)
      if (c == 4_int32) call pointer(f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_colorbar: next_frame returned false headless'
   enddo
   call expect_case(c)
   if (c == 4_int32) then
      ok(2) = any(state(:, NF) /= [1.0e-2_real64, 1.0e3_real64])
      if (.not. ok(2)) write(output_unit, '(A)') 'case 4: the edited range did not move'
   endif
enddo
call app%destroy()
call expect_done(ok(1))

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_colorbar checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine expect_case(k)
   !< A case's checks: the last picture; for the edited legend its range on every frame.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   write(label, '(A,I0,A)') 'case ', k, ' picture'
   call expect_capture(trim(label), picture(k))
   if (k /= 4_int32) return
   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' range'
      call expect_close(trim(label), state(:, fr))
   enddo
   endsubroutine expect_case

   subroutine pointer(fr)
   !< Case 4's input after a frame: a drag along the bar, then the wheel over it.
   integer(int32), intent(in) :: fr !< Frame.

   if (fr == 2_int32) call test_drag(16.0_real64, 200.0_real64, 16.0_real64, 140.0_real64)
   if (fr == 8_int32) call test_mouse_move(16.0_real64, 100.0_real64)
   if (fr == 10_int32 .or. fr == 11_int32) call test_wheel(1.0_real64)
   if (fr == 13_int32) call test_wheel(-2.0_real64)
   endsubroutine pointer

   subroutine draw_case(k)
   !< A case's legends.
   integer(int32), intent(in) :: k !< Case.
   logical                    :: moved !< The edited range changed.

   select case (k)
   case (1_int32)
      call pf_colormap_legend('##l1', cm_colormap('Viridis'), -3.7_real64, 12.2_real64)
      call ig_same_line()
      call pf_colormap_legend('##l2', cm_colormap('turbo', 8_int32), 0.0_real64, 100.0_real64, levels=8_int32, &
                              width=90.0_real64, height=380.0_real64, label_format='%.0f')
   case (2_int32)
      call pf_colormap_legend('##l3', cm_colormap('Plasma'), 1.0e-3_real64, 1.0e4_real64, horizontal=.true., &
                              width=-1.0_real64, scale='log')
      call pf_colormap_legend('##l4', cm_colormap('balance_r', 5_int32), 2.5_real64, -2.5_real64, levels=5_int32, &
                              horizontal=.true., width=500.0_real64, label_format='%g units')
   case (3_int32)
      call pf_colormap_legend('##l5', cm_colormap('RdBu'), -1000.0_real64, 1000.0_real64, height=260.0_real64, &
                              scale='symlog')
      call ig_same_line()
      call pf_colormap_legend('##l6', cm_colormap('cividis'), 0.0_real64, 1.0_real64, label_format='text')
      call ig_same_line()
      call pf_colormap_legend('##l7', cm_colormap('vik', 6_int32), -1.0_real64, 2.0_real64, levels=6_int32, &
                              label_format='%+.2e')
   case default
      moved = pf_colormap_legend_edit('##l8', cm_colormap('Viridis'), rng(1), rng(2), height=380.0_real64, &
                                      scale='log')
   endselect
   endsubroutine draw_case

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_colorbar.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_colorbar
