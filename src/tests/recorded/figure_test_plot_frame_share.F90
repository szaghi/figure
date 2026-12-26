!< figure_test_plot_frame_share, the Fortran plot frame's subplot items shared (ShareItems), as recorded.
program figure_test_plot_frame_share
!< figure_test_plot_frame_share, the Fortran plot frame's subplot items shared (ShareItems), as recorded.
!<
!< szaghi/figure#15 P12 (what P10-P12 left, night 2026-11-23 step 12), P27 (K12). A 2 x 2 subplot is drawn by the
!< Fortran frame (`pf_*`) on a few frames, with synthetic input (figure_testing) at given frames, then 40 frames
!< apart. Its cells draw lines of automatic colours, two of them sharing a label ('sin' in the first and second cell,
!< 'cos' in the first and third); the first cell sets its legend up (north, outside, in a row: its own legend's, or the
!< shared one's while the items are shared). Checked against the values recorded from the frame where it equalled
!< ImPlot's (figure_test_expect): on every frame each cell's X1-Y1 ranges and the pixels of their corners, and the
!< first cell's `legend_hovered('sin')`, to the bit; the pictures (|d| <= 2 on every channel, no pixel failing). The
!< cases, one after the other on the same subplot (its state goes on from case to case):
!<
!< 1. the first cell's context menu, Subplots > Settings > Share Items (pictured open): the cells' items one group,
!<    one legend in the subplot's frame (north, in a row), the grid shrunk for it from the frame after;
!< 2. the shared legend's 'sin' entry hovered (the line highlighted in both cells), then clicked: hidden in both;
!< 3. a right click on the shared legend off its entries: its context menu (no Outside: the legend cannot go inside),
!<    'S' and 'V' clicked (the legend south, in a column: the grid's bottom shrunk), a click away;
!< 4. Share Items clicked again (pictured checked): the cells' own items and legends back;
!< 5. another 1 x 2 subplot sharing its items from its first frame: `pf_begin_subplots(share_items=.true.)`, recorded
!<    where it equalled cimplot's `BeginSubplots` with `ImPlotSubplotFlags_ShareItems` (its cells asked to fit on
!<    their first draw, as FIGURE's `ip_begin_subplots` does).
!<
!< The captures are `figure_test_plot_frame_share.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ig_text_size, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_begin_subplots, pf_end_plot, pf_end_subplots, pf_legend_hovered, &
                              pf_plot_limits, pf_plot_to_pixels, pf_setup_legend
use figure_plot_items, only : pf_line
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_click, test_item_click, test_mouse_button, test_mouse_move

implicit none
integer(int32), parameter :: W = 800_int32      !< Display width [pixels].
integer(int32), parameter :: H = 600_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 5_int32    !< Cases.
integer(int32), parameter :: NFMAX = 20_int32   !< Frames of a case at most.
integer(int32), parameter :: NP = 201_int32     !< Points of a line.
integer(int32), parameter :: NPLOT = 4_int32    !< Cells.
integer(int32), parameter :: NSTATE = 8_int32 * NPLOT + 1_int32 !< Values checked per frame: per cell, X1-Y1 ranges and
                                                                !< corners; the first cell's 'sin' entry hovered.
real(real64),   parameter :: TOP = 18.0_real64  !< The shared legend's top, north: the window's padding (8) and the
                                                !< style's PlotPadding (10) [pixels].
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, 5)  !< The lines.
real(real64)              :: state(NSTATE, NFMAX) !< Per frame.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.
integer(int32)            :: np_                !< The cell being recorded.
real(real64)              :: txt_h = 0.0_real64 !< The font's line height [pixels].
real(real64)              :: lab_w(4) = 0.0_real64 !< The shared legend's labels' widths [pixels].

! the data recorded again (2026-12-25) once every plot's menu ends with Save as SVG, PDF, LaTeX (szaghi/figure#17 3.3):
! the pictures of an open plot menu differ; a new name, the old data removed (none overwritten)
call expect_init('figure_test_plot_frame_share_save')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   xs(i) = real(i - 1_int32, real64) * 0.05_real64
   ys(i, 1) = sin(xs(i))
   ys(i, 2) = 0.6_real64 * cos(1.3_real64 * xs(i))
   ys(i, 3) = 0.5_real64 * sin(xs(i)) + 0.2_real64
   ys(i, 4) = exp(-0.3_real64 * xs(i)) * cos(3.0_real64 * xs(i))
   ys(i, 5) = 10.0_real64**(0.3_real64 * xs(i))
enddo
do c = 1_int32, NCASE
   state = 0.0_real64
   do f = 1_int32, nframes(c)
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_share: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame share', flags=ImGuiWindowFlags_NoDecoration)) then
         if (txt_h == 0.0_real64) call measure()
         call draw_case(c, f)
      endif
      call ig_end()
      if (captured(c, f) > 0_int32) call test_capture(picture(c, captured(c, f)), s)
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! past Dear ImGui's double-click time: the next case's clicks are not a pair with these
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_share: next_frame returned false headless'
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
   case (2_int32)
      n = 14_int32
   case (5_int32)
      n = 6_int32
   case default
      n = 20_int32
   endselect
   endfunction nframes

   pure function captured(k, fr) result(n)
   !< The picture taken on a frame (0: none, 1: the first, 2: the second).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: n     !< Picture.

   n = 0_int32
   if (fr == nframes(k)) n = 2_int32
   select case (k)
   case (1_int32, 4_int32)
      if (fr == 14_int32) n = 1_int32
   case (2_int32)
      if (fr == 5_int32) n = 1_int32
   case (5_int32)
      if (fr == 1_int32) n = 1_int32
   case default
      if (fr == 7_int32) n = 1_int32
   endselect
   endfunction captured

   subroutine measure()
   !< The font's line height and the shared legend's labels' widths.
   real(real64) :: e(2) !< A text's extent.

   e = ig_text_size('sin')
   lab_w(1) = e(1)
   txt_h = e(2)
   e = ig_text_size('cos')
   lab_w(2) = e(1)
   e = ig_text_size('damped')
   lab_w(3) = e(1)
   e = ig_text_size('growth')
   lab_w(4) = e(1)
   endsubroutine measure

   function pix(k, j) result(v)
   !< A pixel of cell k on the case's first frame: j 1, 2 the corner (x min, y max), 3, 4 (x max, y min).
   integer(int32), intent(in) :: k, j !< Cell, coordinate.
   real(real64)               :: v    !< Pixel.

   v = state(8_int32 * (k - 1_int32) + 4_int32 + j, 1)
   endfunction pix

   subroutine pointer(k, fr)
   !< A case's input after a frame (the cells' targets from the case's first frame; the shared legend's from the
   !< font: north, in a row, centred in the subplot's frame, 8 to W - 8).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: x, y  !< A target.
   real(real64)               :: lw    !< The shared legend's width.

   lw = (5.0_real64 * 2.0_real64 + txt_h * 4.0_real64 + sum(lab_w)) + 3.0_real64 * 5.0_real64
   select case (k)
   case (1_int32, 4_int32) ! the first cell's context menu: Subplots > Settings > Share Items
      x = real(nint(0.5_real64 * (pix(1, 1) + pix(1, 3))), real64)
      y = real(nint(0.5_real64 * (pix(1, 2) + pix(1, 4))), real64)
      if (fr == 2_int32) call test_mouse_move(x, y)
      if (fr == 3_int32) call test_mouse_button(.true., 'right')
      if (fr == 4_int32) call test_mouse_button(.false., 'right')
      if (fr == 7_int32) call test_item_click('Subplots')
      if (fr == 11_int32) call test_item_click('Subplots/Settings')
      if (fr == 15_int32) call test_item_click('Share Items')
      if (fr == 17_int32) call away()
   case (2_int32) ! the 'sin' entry: hovered, then clicked
      x = real(nint(0.5_real64 * real(W, real64) - 0.5_real64 * lw + 5.0_real64 + txt_h + 0.5_real64 * lab_w(1)), &
               real64)
      y = real(nint(TOP + 5.0_real64 + 0.5_real64 * txt_h), real64)
      if (fr == 2_int32) call test_mouse_move(x, y)
      if (fr == 6_int32) call test_mouse_button(.true.)
      if (fr == 7_int32) call test_mouse_button(.false.)
      if (fr == 9_int32) call away()
   case (3_int32) ! the shared legend's context menu: below its entries, inside its padding
      x = 0.5_real64 * real(W, real64)
      y = real(nint(TOP + 5.0_real64 + txt_h + 2.0_real64), real64)
      if (fr == 2_int32) call test_mouse_move(x, y)
      if (fr == 3_int32) call test_mouse_button(.true., 'right')
      if (fr == 4_int32) call test_mouse_button(.false., 'right')
      if (fr == 8_int32) call test_item_click('S')
      if (fr == 12_int32) call test_item_click('V')
      if (fr == 16_int32) call test_click(real(W, real64) - 6.0_real64, real(H, real64) - 6.0_real64)
   case default
   endselect
   endsubroutine pointer

   subroutine away()
   !< The pointer away from the window.

   call test_mouse_move(-100.0_real64, -100.0_real64)
   endsubroutine away

   subroutine draw_case(k, fr)
   !< The subplot on a frame (the same in the first four cases: the input differs).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: i     !< Cell.

   np_ = 0_int32
   if (k == 5_int32) then ! sharing from the first frame
      if (.not. pf_begin_subplots('##api', 1_int32, 2_int32, height=300.0_real64, share_items=.true.)) return
      do i = 1_int32, 2_int32
         if (pf_begin_plot(merge('##a1', '##a2', i == 1_int32))) then
            call pf_line('sin', xs, ys(:, i))
            if (i == 1_int32) then
               call pf_line('cos', xs, ys(:, 2))
            else
               call pf_line('growth', xs, ys(:, 5))
            endif
            call pend(fr)
         endif
      enddo
      call pf_end_subplots()
      return
   endif
   if (.not. pf_begin_subplots('##shared', 2_int32, 2_int32, height=520.0_real64)) return
   if (pf_begin_plot('##c1')) then
      call pf_setup_legend('n', outside=.true., horizontal=.true.)
      call pf_line('sin', xs, ys(:, 1))
      call pf_line('cos', xs, ys(:, 2))
      state(NSTATE, fr) = merge(1.0_real64, 0.0_real64, pf_legend_hovered('sin'))
      call pend(fr)
   endif
   if (pf_begin_plot('##c2')) then
      call pf_line('sin', xs, ys(:, 3))
      call pf_line('damped', xs, ys(:, 4))
      call pend(fr)
   endif
   if (pf_begin_plot('##c3')) then
      call pf_line('cos', xs, ys(:, 4))
      call pend(fr)
   endif
   if (pf_begin_plot('##c4')) then
      call pf_line('growth', xs, ys(:, 5))
      call pend(fr)
   endif
   call pf_end_subplots()
   endsubroutine draw_case

   subroutine pend(fr)
   !< The cell's ranges and the pixels of their corners kept, the plot ended.
   integer(int32), intent(in) :: fr !< Frame.
   integer(int32)             :: o  !< Offset.

   np_ = np_ + 1_int32
   o = 8_int32 * (np_ - 1_int32)
   associate(v => state(o + 1_int32:o + 8_int32, fr))
      call pf_plot_limits(v(1), v(2), v(3), v(4), 'x1', 'y1')
      call pf_plot_to_pixels(v(1), v(4), v(5), v(6), 'x1', 'y1')
      call pf_plot_to_pixels(v(2), v(3), v(7), v(8), 'x1', 'y1')
      call pf_end_plot()
   endassociate
   endsubroutine pend

   function picture(k, n) result(name)
   !< A case's n-th picture.
   integer(int32), intent(in)    :: k, n !< Case, picture.
   character(len=:), allocatable :: name !< File name.
   character(len=16)             :: tag  !< The case's and picture's numbers.

   write(tag, '(I0,A,I0)') k, '.', n
   name = 'figure_test_plot_frame_share.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_share
