!< figure_test_plot_frame_subplots, the Fortran plot frame's subplots and aligned plots, as recorded.
program figure_test_plot_frame_subplots
!< figure_test_plot_frame_subplots, the Fortran plot frame's subplots and aligned plots, as recorded.
!<
!< szaghi/figure#15 P12, step 1, P27 (K12). Each case is drawn by the Fortran frame (`pf_begin_subplots`,
!< `pf_begin_aligned`, ...) on a few frames, with synthetic input (figure_testing) at given frames, then 40 frames apart
!< (no double click across the cases). Checked against the values recorded from the frame where it equalled ImPlot's
!< (figure_test_expect): on every frame each plot's X1-Y1 ranges and the pixels of their corners (the plot area), to the
!< bit; the pictures (|d| <= 2 on every channel, no pixel failing). The cases:
!<
!< 1. a titled 2 x 2 subplot, its cells' y tick labels of different widths, axis labels, an outside legend: the first
!<    frames' fit (FIGURE's first-draw fit) and the rows' and columns' alignment;
!< 2. a 1 x 3 subplot without a title, x linked, its cells' data of different extents: the last cell's range shared,
!<    then the wheel over the middle cell zooms the three;
!< 3. a 2 x 2 subplot, x and y linked: a pan in its last cell moves all;
!< 4. a row splitter hovered (its feedback line, after Dear ImGui's hover time), dragged and released (the rows' room);
!< 5. a subplot whose rows and columns change (2 x 1, then 1 x 2): the ratios and links reset;
!< 6. a cell's context menu, its Subplots > Linking > Link Rows (pictured open, then the rows linked);
!< 7. three plots stacked in an aligned group (y tick labels 1 to 1e6, 0 to 1, -100 to 100) and two side by side in
!<    another (one with an x label): the plot areas' edges as ImPlot's.
!<
!< The captures are `figure_test_plot_frame_subplots.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_end, ig_same_line, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_aligned, pf_begin_plot, pf_begin_subplots, pf_end_aligned, pf_end_plot,  &
                              pf_end_subplots, pf_plot_limits, pf_plot_to_pixels, pf_setup_axes, pf_setup_axes_limits, &
                              pf_setup_legend
use figure_plot_items, only : pf_line, pf_spec
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_drag, test_item_click, test_mouse_button, test_mouse_move, test_wheel

implicit none
integer(int32), parameter :: W = 800_int32      !< Display width [pixels].
integer(int32), parameter :: H = 640_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 7_int32    !< Cases.
integer(int32), parameter :: NFMAX = 20_int32   !< Frames of a case at most.
integer(int32), parameter :: NP = 201_int32     !< Points of a line.
integer(int32), parameter :: NPLOT = 5_int32    !< Plots of a case at most.
integer(int32), parameter :: NSTATE = 8_int32 * NPLOT !< Values checked per frame: per plot, X1-Y1 ranges and corners.
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 1.0_real64] !< Another.
type(app_object)          :: app                !< Application.
real(real64)              :: xs(NP), ys(NP, 4)  !< The lines.
real(real64)              :: state(NSTATE, NFMAX) !< Per frame.
integer(int32)            :: c, f, s, i         !< Case, frame, status, counter.
integer(int32)            :: np_                !< The plot being recorded.

! the data recorded again (2026-12-25) once every plot's menu ends with Save as SVG, PDF, LaTeX (szaghi/figure#17 3.3):
! the pictures of an open plot menu differ; a new name, the old data removed (none overwritten)
call expect_init('figure_test_plot_frame_subplots_save')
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
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_subplots: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame subplots', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (captured(c, f) > 0_int32) call test_capture(picture(c, captured(c, f)), s)
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! past Dear ImGui's double-click time: the next case's clicks are not a pair with these
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_subplots: next_frame returned false headless'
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
      if (.not. any(captured_frames(k) == n)) cycle
      write(label, '(A,I0,A,I0)') 'case ', k, ' picture ', n
      call expect_capture(trim(label), picture(k, n))
   enddo
   endsubroutine expect_case

   pure function nframes(k) result(n)
   !< A case's frames.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: n !< Frames.

   select case (k)
   case (1_int32, 7_int32)
      n = 5_int32
   case (2_int32)
      n = 10_int32
   case (3_int32)
      n = 12_int32
   case (4_int32)
      n = 16_int32
   case (5_int32)
      n = 7_int32
   case default
      n = 20_int32
   endselect
   endfunction nframes

   pure function captured(k, fr) result(n)
   !< The picture taken on a frame (0: none, 1: the first, 2: the second).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   integer(int32)             :: n     !< Picture.

   n = 0_int32
   if (fr == nframes(k)) n = 1_int32
   select case (k)
   case (1_int32, 2_int32, 7_int32)
      if (fr == 1_int32) n = 2_int32
   case (4_int32)
      if (fr == 8_int32) n = 2_int32
   case (6_int32)
      if (fr == 14_int32) n = 2_int32
   endselect
   endfunction captured

   pure function captured_frames(k) result(n)
   !< The pictures a case takes.
   integer(int32), intent(in) :: k    !< Case.
   integer(int32)             :: n(2) !< Pictures (0: none).

   n = [1_int32, 0_int32]
   if (k == 1_int32 .or. k == 2_int32 .or. k == 4_int32 .or. k == 6_int32 .or. k == 7_int32) n(2) = 2_int32
   endfunction captured_frames

   function pix(k, j, fr) result(v)
   !< A pixel of plot k on frame fr: j 1, 2 the corner (x min, y max), 3, 4 the corner (x max, y min).
   integer(int32), intent(in) :: k, j, fr !< Plot, coordinate, frame.
   real(real64)               :: v        !< Pixel.

   v = state(8_int32 * (k - 1_int32) + 4_int32 + j, fr)
   endfunction pix

   subroutine pointer(k, fr)
   !< A case's input on a frame (the targets from the case's first frame).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64)               :: x, y  !< A target.

   select case (k)
   case (2_int32) ! the wheel over the middle cell
      x = 0.5_real64 * (pix(2, 1, 1) + pix(2, 3, 1))
      y = 0.5_real64 * (pix(2, 2, 1) + pix(2, 4, 1))
      if (fr == 4_int32) call test_mouse_move(real(nint(x), real64), real(nint(y), real64))
      if (fr == 5_int32 .or. fr == 7_int32) call test_wheel(1.0_real64)
      if (fr == 8_int32) call away()
   case (3_int32) ! a pan in the last cell
      x = real(nint(0.5_real64 * (pix(4, 1, 1) + pix(4, 3, 1))), real64)
      y = real(nint(0.5_real64 * (pix(4, 2, 1) + pix(4, 4, 1))), real64)
      if (fr == 3_int32) call test_drag(x, y, x - 80.0_real64, y + 40.0_real64)
      if (fr == 10_int32) call away()
   case (4_int32) ! the row splitter: just above the third cell's frame (its plot area's top less half the padding)
      x = real(nint(0.5_real64 * (pix(1, 1, 1) + pix(1, 3, 1))), real64)
      y = real(nint(pix(3, 2, 1) - 5.0_real64), real64)
      if (fr == 2_int32) call test_mouse_move(x, y)
      if (fr == 9_int32) call test_mouse_button(.true.)
      if (fr == 10_int32) call test_mouse_move(x, y + 20.0_real64)
      if (fr == 11_int32) call test_mouse_move(x, y + 45.0_real64)
      if (fr == 12_int32) call test_mouse_button(.false.)
      if (fr == 13_int32) call away()
   case (6_int32) ! a cell's context menu
      x = real(nint(0.5_real64 * (pix(1, 1, 1) + pix(1, 3, 1))), real64)
      y = real(nint(0.5_real64 * (pix(1, 2, 1) + pix(1, 4, 1))), real64)
      if (fr == 2_int32) call test_mouse_move(x, y)
      if (fr == 3_int32) call test_mouse_button(.true., 'right')
      if (fr == 4_int32) call test_mouse_button(.false., 'right')
      if (fr == 7_int32) call test_item_click('Subplots')
      if (fr == 11_int32) call test_item_click('Linking')
      if (fr == 15_int32) call test_item_click('Link Rows')
      if (fr == 17_int32) call away()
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

   np_ = 0_int32
   select case (k)
   case (1_int32)
      if (.not. sbegin('Grid of four', 2_int32, 2_int32, 520.0_real64, .false., .false.)) return
      if (pbegin('##g1')) then
         call axes('', 'sine')
         call line('##a', NP, 1_int32, C1)
         call pend(fr)
      endif
      if (pbegin('##g2')) then
         call legend_out()
         call line('growth', NP, 2_int32, C2)
         call pend(fr)
      endif
      if (pbegin('##g3')) then
         call axes('time', '')
         call line('##c', NP, 3_int32, C1)
         call pend(fr)
      endif
      if (pbegin('##g4')) then
         call line('##d', NP, 4_int32, C2)
         call pend(fr)
      endif
      call send()
   case (2_int32)
      if (.not. sbegin('##linked x', 1_int32, 3_int32, 0.0_real64, .true., .false.)) return
      do i = 1_int32, 3_int32
         if (pbegin(cell_id('##lx', i))) then
            call line('##l', 60_int32 * i, i, C1)
            call pend(fr)
         endif
      enddo
      call send()
   case (3_int32)
      if (.not. sbegin('##linked xy', 2_int32, 2_int32, 480.0_real64, .true., .true.)) return
      do i = 1_int32, 4_int32
         if (pbegin(cell_id('##lxy', i))) then
            call line('##l', 50_int32 * i, i, C2)
            call pend(fr)
         endif
      enddo
      call send()
   case (4_int32)
      if (.not. sbegin('Resizable', 2_int32, 2_int32, 520.0_real64, .false., .false.)) return
      do i = 1_int32, 4_int32
         if (pbegin(cell_id('##rs', i))) then
            call limits(0.0_real64, 10.0_real64, -1.5_real64, 1.5_real64)
            call line('##l', NP, 1_int32, C1)
            call pend(fr)
         endif
      enddo
      call send()
   case (5_int32)
      if (fr <= 3_int32) then
         if (.not. sbegin('##reshaped', 2_int32, 1_int32, 440.0_real64, .true., .false.)) return
      else
         if (.not. sbegin('##reshaped', 1_int32, 2_int32, 440.0_real64, .true., .false.)) return
      endif
      do i = 1_int32, 2_int32
         if (pbegin(cell_id('##rh', i))) then
            call line('##l', 80_int32 * i, i + 2_int32, C1)
            call pend(fr)
         endif
      enddo
      call send()
   case (6_int32)
      if (.not. sbegin('Menu', 2_int32, 2_int32, 520.0_real64, .false., .false.)) return
      do i = 1_int32, 4_int32
         if (pbegin(cell_id('##mn', i))) then
            call line('##l', NP, i, C2)
            call pend(fr)
         endif
      enddo
      call send()
   case default
      if (abegin('stack', .false.)) then
         do i = 1_int32, 3_int32
            if (pbegin(cell_id('##st', i), 560.0_real64, 150.0_real64)) then
               call line('##l', NP, merge(2_int32, merge(1_int32, 4_int32, i == 2_int32), i == 1_int32), C1)
               call pend(fr)
            endif
         enddo
         call aend()
      endif
      if (abegin('side', .true.)) then
         if (pbegin('##sd1', 300.0_real64, 160.0_real64)) then
            call axes('time', '')
            call line('##l', NP, 3_int32, C2)
            call pend(fr)
         endif
         call ig_same_line()
         if (pbegin('##sd2', 300.0_real64, 160.0_real64)) then
            call line('##l', NP, 1_int32, C2)
            call pend(fr)
         endif
         call aend()
      endif
   endselect
   endsubroutine draw_case

   function cell_id(prefix, k) result(id)
   !< A cell's plot ID: prefix and its number.
   character(len=*), intent(in)  :: prefix !< Prefix.
   integer(int32),   intent(in)  :: k      !< Number.
   character(len=:), allocatable :: id     !< ID.
   character(len=1)              :: digit  !< The number's digit (through a fixed-length variable: szaghi/figure#4,
                                           !< nvfortran gives `prefix//achar(n)` the length `len(prefix) + n`).

   digit = achar(48_int32 + k)
   id = prefix//digit
   endfunction cell_id

   function sbegin(title, rows, cols, height, lx, ly) result(visible)
   !< `pf_begin_subplots` (`height` 0: the default).
   character(len=*), intent(in) :: title      !< Title.
   integer(int32),   intent(in) :: rows, cols !< Grid.
   real(real64),     intent(in) :: height     !< Height.
   logical,          intent(in) :: lx, ly     !< Links.
   logical                      :: visible    !< Drawn.

   if (height > 0.0_real64) then
      visible = pf_begin_subplots(title, rows, cols, height=height, link_x=lx, link_y=ly)
   else
      visible = pf_begin_subplots(title, rows, cols, link_x=lx, link_y=ly)
   endif
   endfunction sbegin

   subroutine send()
   !< `pf_end_subplots`.

   call pf_end_subplots()
   endsubroutine send

   function abegin(group, horizontal) result(open)
   !< `pf_begin_aligned`.
   character(len=*), intent(in) :: group      !< Group.
   logical,          intent(in) :: horizontal !< Side by side.
   logical                      :: open       !< Open.

   open = pf_begin_aligned(group, horizontal=horizontal)
   endfunction abegin

   subroutine aend()
   !< `pf_end_aligned`.

   call pf_end_aligned()
   endsubroutine aend

   function pbegin(id, width, height) result(visible)
   !< `pf_begin_plot` (a cell's size is its own).
   character(len=*), intent(in)           :: id      !< Plot's ID.
   real(real64),     intent(in), optional :: width   !< Width.
   real(real64),     intent(in), optional :: height  !< Height.
   logical                                :: visible !< Plot visible.

   visible = pf_begin_plot(id, width=width, height=height)
   endfunction pbegin

   subroutine axes(xlabel, ylabel)
   !< `pf_setup_axes`.
   character(len=*), intent(in) :: xlabel, ylabel !< Labels.

   call pf_setup_axes(xlabel, ylabel)
   endsubroutine axes

   subroutine legend_out()
   !< The legend outside the plot area, east.

   call pf_setup_legend('e', outside=.true.)
   endsubroutine legend_out

   subroutine limits(xmin, xmax, ymin, ymax)
   !< X1 and Y1's ranges, every frame.
   real(real64), intent(in) :: xmin, xmax, ymin, ymax !< Ranges.

   call pf_setup_axes_limits(xmin, xmax, ymin, ymax, always=.true.)
   endsubroutine limits

   subroutine line(label, n, j, col)
   !< `pf_line` of the first n points of the j-th line.
   character(len=*), intent(in) :: label  !< Label.
   integer(int32),   intent(in) :: n      !< Points.
   integer(int32),   intent(in) :: j      !< Line.
   real(real64),     intent(in) :: col(4) !< Colour.

   call pf_line(label, xs(1:n), ys(1:n, j), spec=pf_spec(line_color=col))
   endsubroutine line

   subroutine pend(fr)
   !< The plot's ranges and the pixels of their corners kept, the plot ended.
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
   name = 'figure_test_plot_frame_subplots.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_subplots
