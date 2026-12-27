!< figure_test_plot_frame_3d_style, the Fortran 3-D frame's style: ImPlot3D's colours and variables pushed, the themes.
program figure_test_plot_frame_3d_style
!< figure_test_plot_frame_3d_style, the Fortran 3-D frame's style: ImPlot3D's colours and variables pushed, the themes.
!<
!< szaghi/figure#15 P13, the style, P27 (K12). Each case is a 3-D plot with a helix, markers and a surface, drawn on a
!< few frames by the Fortran frame (`pf3_*`, the style pushed with `pf3_push_style_*`), the cases 40 frames apart,
!< checked against the values recorded from the frame where it equalled ImPlot3D drawn through FIGURE's API (the style
!< pushed with `ip3_push_style_*`; figure_test_expect). Checked on every frame, to the bit: the corners' and two points'
!< pixels, the pointer's ray and whether it is over the plot; the last frame's picture at threshold 2 (no pixel
!< failing; the first frame's, compared with ImPlot3D's too, is not recorded: the data's size). The cases:
!<
!< 1. twelve of ImPlot3D's fourteen colours pushed (hex and components, 3 and 4 of them; the axes' hovered and active
!<    backgrounds want the pointer on an axis) and every style variable FIGURE can name (the plot's default and least
!<    sizes, paddings, the view's scale factor, the items' weight, marker size and fill alpha, the legend's paddings
!<    and spacing), popped after the plot, on FIGURE's default theme 'seal';
!< 2.-5. FIGURE's themes 'light', 'paper', 'high-contrast', 'seal-light', nothing pushed (the themes set no ImPlot3D
!<    colour: the 3-D plots follow Dear ImGui's colours, ImPlot3D's `GetAutoColor`);
!< 6. Dear ImGui's style alpha at 0.6 (the grid's and the legend's text, ImPlot3D's `ImGui::GetColorU32`, take it; the
!<    other colours, `GetStyleColorU32`, do not).
!<
!< The state is compared within 1e-9 (the pixels, single-precision values, to the bit in effect; the pointer's ray in
!< double precision differs in its last bits between gfortran, nvfortran and ifx).
!<
!< The pictures are captured as `figure_test_plot_frame_3d_style.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1
!< keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ig_push_style_var, ig_pop_style_var, &
                   ImGuiWindowFlags_NoDecoration, ImPlot3DMarker_Square
use figure_plot3d_frame, only : pf3_begin_plot, pf3_end_plot, pf3_mouse_ray, pf3_plot_to_pixels, pf3_setup_axes
use figure_plot3d_items, only : pf3_line, pf3_scatter, pf3_surface, pf3_spec
use figure_style, only : hex_color
use figure_plot3d_style, only : pf3_push_style_color, pf3_pop_style_color, pf3_push_style_var, pf3_pop_style_var
use figure_testing, only : test_capture, test_mouse_move
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32), parameter :: W = 640_int32     !< Display width [pixels].
integer(int32), parameter :: H = 480_int32     !< Display height [pixels].
integer(int32), parameter :: NCASE = 6_int32   !< Cases.
integer(int32), parameter :: NF = 3_int32      !< Frames per case.
integer(int32), parameter :: NP = 120_int32    !< Points of the helix.
integer(int32), parameter :: NSTATE = 27_int32 !< Values per frame: 8 corners (16), 2 points (4), the ray (6), over.
real(real64),   parameter :: TOL = 1.0e-9_real64 !< The state's tolerance: the ray's last bits differ by compiler.
real(real64),   parameter :: LIM1(6) = [-1.0_real64, 1.0_real64, -2.0_real64, 2.0_real64, 0.0_real64, 5.0_real64] !< Limits.
real(real64)              :: hx(NP), hy(NP), hz(NP)     !< The helix.
real(real64)              :: gx(16), gy(12), gz(16, 12) !< A surface.
real(real64)              :: plot_bg(4)                 !< A hex colour's components.
logical                   :: ok                         !< Parsed.
type(app_object)          :: app                        !< Application.
real(real64)              :: state(NSTATE, NF)       !< Per frame.
logical                   :: test_passed(NCASE)         !< Per-case outcome (the recorded checks apart).
logical                   :: ok_expect         !< The recorded checks passed.
character(len=32)         :: label             !< A check's label.
integer(int32)            :: c, f, s, i, ii, jj     !< Case, frame, status, counters.

! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_plot_frame_3d_style_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   hx(i) = 0.8_real64 * cos(real(i, real64) * 0.15_real64)
   hy(i) = 1.6_real64 * sin(real(i, real64) * 0.15_real64)
   hz(i) = real(i, real64) * 0.04_real64
enddo
do ii = 1_int32, 16_int32
   gx(ii) = -1.0_real64 + real(ii - 1_int32, real64) * (2.0_real64 / 15.0_real64)
enddo
do jj = 1_int32, 12_int32
   gy(jj) = -2.0_real64 + real(jj - 1_int32, real64) * (4.0_real64 / 11.0_real64)
   do ii = 1_int32, 16_int32
      gz(ii, jj) = 1.0_real64 + 0.6_real64 * sin(2.0_real64 * gx(ii)) * cos(gy(jj))
   enddo
enddo
call hex_color('#203040', plot_bg, ok) ! the colour ImPlot3D's side was given as hex text
if (.not. ok) error stop 'figure_test_plot_frame_3d_style: hex_color refused #203040'
do c = 1_int32, NCASE
   state = 0.0_real64
   select case (c)
   case (2_int32)
      call app%set_style('light')
   case (3_int32)
      call app%set_style('paper')
   case (4_int32)
      call app%set_style('high-contrast')
   case (5_int32)
      call app%set_style('seal-light')
   case default
      call app%set_style('seal')
   endselect
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_style: next_frame returned false headless'
      if (c == 6_int32) call ig_push_style_var('Alpha', 0.6_real64)
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame 3d style', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (c == 6_int32) call ig_pop_style_var()
      if (f == NF) call test_capture(picture(c), s)
   enddo
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_style: next_frame returned false headless'
   enddo
   do f = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', c, ' frame ', f, ' state'
      call expect(trim(label), state(:, f), tol=TOL)
   enddo
   write(label, '(A,I0,A)') 'case ', c, ' picture'
   call expect_capture(trim(label), picture(c))
   test_passed(c) = .true.
enddo
call app%destroy()
call expect_done(ok_expect)

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_3d_style checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed) .and. ok_expect
if (.not. (all(test_passed) .and. ok_expect)) error stop 1

contains
   subroutine draw_case(k, fr)
   !< A case's plot on a frame (case 1 with the style pushed, popped after the plot).
   integer(int32), intent(in) :: k, fr !< Case, frame.

   if (k == 1_int32) call push_style()
   if (pf3_begin_plot('Style', width=600.0_real64)) then
      call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=25.0_real64, azimuth=40.0_real64)
      call pf3_line('helix', hx, hy, hz)
      call pf3_scatter('points', hx(::8), hy(::8), hz(::8), spec=pf3_spec(marker=ImPlot3DMarker_Square))
      call pf3_surface('surface', gx, gy, gz)
      call measure(state(:, fr))
      call pf3_end_plot()
   endif
   if (k == 1_int32) call pop_style()
   endsubroutine draw_case

   subroutine push_style()
   !< Every colour and variable of the 3-D style pushed.

   call pf3_push_style_color('PlotBg', plot_bg)
   call pf3_push_style_color('FrameBg', [0.1_real64, 0.12_real64, 0.1_real64])
   call pf3_push_style_color('TitleText', [1.0_real64, 0.8_real64, 0.2_real64, 1.0_real64])
   call pf3_push_style_color('InlayText', [0.6_real64, 1.0_real64, 0.6_real64, 1.0_real64])
   call pf3_push_style_color('PlotBorder', [0.9_real64, 0.3_real64, 0.3_real64, 1.0_real64])
   call pf3_push_style_color('LegendBg', [0.2_real64, 0.2_real64, 0.35_real64, 0.9_real64])
   call pf3_push_style_color('LegendBorder', [0.8_real64, 0.8_real64, 0.2_real64, 1.0_real64])
   call pf3_push_style_color('LegendText', [0.7_real64, 0.9_real64, 1.0_real64, 1.0_real64])
   call pf3_push_style_color('AxisText', [1.0_real64, 0.6_real64, 0.8_real64, 1.0_real64])
   call pf3_push_style_color('AxisGrid', [0.3_real64, 0.9_real64, 0.9_real64, 0.5_real64])
   call pf3_push_style_color('AxisTick', [1.0_real64, 1.0_real64, 0.0_real64, 1.0_real64])
   call pf3_push_style_color('AxisBg', [0.3_real64, 0.3_real64, 0.6_real64, 0.3_real64])
   call pf3_push_style_var('PlotDefaultSize', [500.0_real64, 380.0_real64])
   call pf3_push_style_var('PlotMinSize', [300.0_real64, 300.0_real64])
   call pf3_push_style_var('PlotPadding', [20.0_real64, 15.0_real64])
   call pf3_push_style_var('LabelPadding', [2.0_real64, 9.0_real64])
   call pf3_push_style_var('ViewScaleFactor', 0.8_real64)
   call pf3_push_style_var('LineWeight', 2.5_real64)
   call pf3_push_style_var('MarkerSize', 6.0_real64)
   call pf3_push_style_var('FillAlpha', 0.5_real64)
   call pf3_push_style_var('LegendPadding', [4.0_real64, 6.0_real64])
   call pf3_push_style_var('LegendInnerPadding', [8.0_real64, 3.0_real64])
   call pf3_push_style_var('LegendSpacing', [2.0_real64, 4.0_real64])
   endsubroutine push_style

   subroutine pop_style()
   !< The pushes undone.

   call pf3_pop_style_color(12_int32)
   call pf3_pop_style_var(11_int32)
   endsubroutine pop_style

   subroutine measure(v)
   !< The state of the plot being declared: corners' and points' pixels, the pointer's ray.
   real(real64), intent(out) :: v(NSTATE) !< State.
   real(real64)              :: o(3), d(3) !< Ray.
   real(real64)              :: q(3)      !< A point.
   integer(int32)            :: j         !< Corner.
   logical                   :: over      !< Over the plot.

   do j = 0_int32, 7_int32 ! the box of LIM1
      q(1) = LIM1(1)
      if (iand(j, 1_int32) /= 0_int32) q(1) = LIM1(2)
      q(2) = LIM1(3)
      if (iand(j, 2_int32) /= 0_int32) q(2) = LIM1(4)
      q(3) = LIM1(5)
      if (iand(j, 4_int32) /= 0_int32) q(3) = LIM1(6)
      call to_pixels(q, v(2_int32 * j + 1_int32), v(2_int32 * j + 2_int32))
   enddo
   q(1) = 0.3_real64
   q(2) = -0.7_real64
   q(3) = 1.1_real64
   call to_pixels(q, v(17), v(18))
   q(1) = 0.25_real64
   q(2) = 0.5_real64
   q(3) = 0.75_real64
   call to_pixels(q, v(19), v(20))
   over = pf3_mouse_ray(o, d)
   v(21:23) = o
   v(24:26) = d
   v(27) = merge(1.0_real64, 0.0_real64, over)
   endsubroutine measure

   subroutine to_pixels(q, px, py)
   !< A point's pixel.
   real(real64), intent(in)  :: q(3)   !< Point.
   real(real64), intent(out) :: px, py !< Pixel.

   call pf3_plot_to_pixels(q(1), q(2), q(3), px, py)
   endsubroutine to_pixels

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_3d_style.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_3d_style
