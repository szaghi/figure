!< figure_test_plot_frame_3d_axes, the Fortran 3-D frame's axes: scales, custom ticks, formats, flags, as recorded.
program figure_test_plot_frame_3d_axes
!< figure_test_plot_frame_3d_axes, the Fortran 3-D frame's axes: scales, custom ticks, formats, flags, as recorded.
!<
!< szaghi/figure#15 P13, step 3, P27 (K12). Each case is an empty 3-D plot drawn by the Fortran frame (`pf3_*`) on a few
!< frames, the cases 40 frames apart, checked against the values recorded from the frame where it equalled ImPlot3D
!< drawn through FIGURE's API (figure_test_expect). Checked on every frame, to the bit: the eight corners' and two inner
!< points' pixels, the pointer's ray in plot coordinates and whether it is over the plot; the last frame's picture at
!< threshold 2 (no pixel failing). The cases:
!<
!< 1. a log10 z axis set up after the limits (FIGURE's ImPlot3D patch 0003: the scaled range cached again when the
!<    scale is set; upstream mapped against the linear range cached by the limits until the range changed, the
!<    pointer's ray infinite or NaN), its decades and unlabelled minors; the ray finite on every frame;
!< 2. symlog x across zero ([-1000, 50]: the decades) and symlog y within [-1, 1] (the default ticks), set up after the
!<    limits;
!< 3. custom ticks: x with labels (trailing blanks not shown), y through a format ('%.1f m'), z's format '%.0e' on its
!<    default ticks;
!< 4. the flags: x locked, y without grid, z auto-fitting (no data: nothing to fit), a log10 y over [0.01, 1e5] (set up
!<    after the limits too: the ray finite on every frame).
!<
!< The state is compared within 1e-9 (the pixels, single-precision values, to the bit in effect; the pointer's ray in
!< double precision differs in its last bits between gfortran, nvfortran and ifx).
!<
!< The pictures are captured as `figure_test_plot_frame_3d_axes.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1
!< keeps them).
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot3d_frame, only : pf3_begin_plot, pf3_end_plot, pf3_mouse_ray, pf3_plot_to_pixels, pf3_setup_axes, &
                                pf3_setup_axis, pf3_setup_axis_ticks
use figure_testing, only : test_capture, test_mouse_move
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32), parameter :: W = 640_int32     !< Display width [pixels].
integer(int32), parameter :: H = 480_int32     !< Display height [pixels].
integer(int32), parameter :: NCASE = 4_int32   !< Cases.
integer(int32), parameter :: NF = 3_int32      !< Frames per case.
integer(int32), parameter :: NSTATE = 27_int32 !< Values per frame: 8 corners (16), 2 points (4), the ray (6), over.
real(real64),   parameter :: TOL = 1.0e-9_real64 !< The state's tolerance: the ray's last bits differ by compiler.
real(real64),   parameter :: LIM1(6) = [-1.0_real64, 1.0_real64, -2.0_real64, 2.0_real64, 0.0_real64, 5.0_real64] !< Limits.
real(real64),   parameter :: LIMLOG(6) = [-1.0_real64, 1.0_real64, -1.0_real64, 1.0_real64, 1.0_real64, 100.0_real64] !<
                                                !< Case 1's limits.
real(real64),   parameter :: LIMSYM(6) = [-1000.0_real64, 50.0_real64, -0.8_real64, 0.6_real64, 0.0_real64, 1.0_real64] !<
                                                !< Case 2's.
real(real64),   parameter :: LIMFLG(6) = [0.0_real64, 4.0_real64, 0.01_real64, 1.0e5_real64, -2.0_real64, 2.0_real64] !<
                                                !< Case 4's.
real(real64),   parameter :: XT(4) = [-0.75_real64, -0.1_real64, 0.2_real64, 0.9_real64] !< Case 3's x ticks.
real(real64),   parameter :: YT(3) = [-1.5_real64, 0.0_real64, 1.25_real64]               !< ... y ticks.
character(len=6), parameter :: XL(4) = ['left  ', 'near  ', 'mid   ', 'right '] !< ... x labels.
type(app_object)          :: app               !< Application.
real(real64)              :: state(NSTATE, NF) !< Per frame.
logical                   :: test_passed(NCASE) !< Per-case outcome (the ray finite).
integer(int32)            :: c, f, s, i        !< Case, frame, status, counter.
character(len=32)         :: label             !< A check's label.

! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_plot_frame_3d_axes_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
test_passed = .true.
do c = 1_int32, NCASE
   state = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_axes: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame 3d axes', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (f == NF) call test_capture(picture(c), s)
   enddo
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_axes: next_frame returned false headless'
   enddo
   do f = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', c, ' frame ', f, ' state'
      call expect(trim(label), state(:, f), tol=TOL)
   enddo
   write(label, '(A,I0,A)') 'case ', c, ' picture'
   call expect_capture(trim(label), picture(c))
   if (c == 1_int32 .or. c == NCASE) then ! a log axis set up after the limits: the pointer's ray finite
      if (.not. all(ieee_is_finite(state(21:26, :)))) then
         test_passed(c) = .false.
         write(output_unit, '(A,I0,A)') 'case ', c, ': the pointer''s ray is not finite'
      endif
   endif
enddo
call app%destroy()
call expect_done()

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_3d_axes checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   select case (k)
   case (1_int32)
      if (.not. pf3_begin_plot('Log z', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIMLOG, elevation=20.0_real64, azimuth=30.0_real64)
      call pf3_setup_axis('z', label='z (log)', scale='log')
   case (2_int32)
      if (.not. pf3_begin_plot('Symlog', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIMSYM, elevation=30.0_real64, azimuth=-50.0_real64)
      call pf3_setup_axis('x', label='x (symlog)', scale='symlog')
      call pf3_setup_axis('y', label='y (symlog)', scale='symlog')
   case (3_int32)
      if (.not. pf3_begin_plot('Ticks', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=25.0_real64, azimuth=40.0_real64)
      call pf3_setup_axis('y', label='y', format='%.1f m')
      call pf3_setup_axis('z', label='z', format='%.0e')
      call pf3_setup_axis_ticks('x', XT, labels=XL)
      call pf3_setup_axis_ticks('y', YT)
   case default
      if (.not. pf3_begin_plot('Flags', width=600.0_real64, height=440.0_real64)) return
      call pf3_setup_axes('x', 'y', 'z', limits=LIMFLG, elevation=15.0_real64, azimuth=60.0_real64)
      call pf3_setup_axis('x', label='locked', lock=.true.)
      call pf3_setup_axis('y', label='no grid, log', scale='log', no_grid=.true.)
      call pf3_setup_axis('z', label='auto fit', auto_fit=.true.)
   endselect
   call measure(state(:, fr))
   call pf3_end_plot()
   endsubroutine draw_case

   subroutine measure(v)
   !< The state of the plot being declared: corners' and points' pixels, the pointer's ray.
   real(real64), intent(out) :: v(NSTATE) !< State.
   real(real64)              :: o(3), d(3) !< Ray.
   real(real64)              :: q(3)      !< A point.
   integer(int32)            :: j         !< Corner.
   logical                   :: over      !< Over the plot.

   do j = 0_int32, 7_int32 ! the box of LIM1 (the ranges of cases 1-4, a point of the others')
      q(1) = LIM1(1)
      if (iand(j, 1_int32) /= 0_int32) q(1) = LIM1(2)
      q(2) = LIM1(3)
      if (iand(j, 2_int32) /= 0_int32) q(2) = LIM1(4)
      q(3) = LIM1(5)
      if (iand(j, 4_int32) /= 0_int32) q(3) = LIM1(6)
      call pf3_plot_to_pixels(q(1), q(2), q(3), v(2_int32 * j + 1_int32), v(2_int32 * j + 2_int32))
   enddo
   call pf3_plot_to_pixels(0.3_real64, -0.7_real64, 1.1_real64, v(17), v(18))
   call pf3_plot_to_pixels(0.25_real64, 0.5_real64, 0.75_real64, v(19), v(20))
   over = pf3_mouse_ray(o, d)
   v(21:23) = o
   v(24:26) = d
   v(27) = merge(1.0_real64, 0.0_real64, over)
   endsubroutine measure

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_3d_axes.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_3d_axes
