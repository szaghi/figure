!< figure_test_plot_frame_3d_input, the Fortran 3-D frame's input: rotation, pan, zoom, fit, animation, hover, recorded.
program figure_test_plot_frame_3d_input
!< figure_test_plot_frame_3d_input, the Fortran 3-D frame's input: rotation, pan, zoom, fit, animation, hover, recorded.
!<
!< szaghi/figure#15 P13, step 6, P27 (K12). Each case is a 3-D plot with a helix drawn by the Fortran frame (`pf3_*`),
!< driven by synthetic input at given frames, the cases 40 frames apart, checked against the values recorded from the
!< frame where it equalled ImPlot3D driven by the same input through FIGURE's API (figure_test_expect). Checked on every
!< frame, to the bit: the corners' and two points' pixels (rotation, ranges), the pointer's ray and whether it is over
!< the plot; the last frame's picture at threshold 2 (no pixel failing; a middle frame's, compared with ImPlot3D's
!< too, is not recorded: the data's size); the input moved the box. The cases:
!<
!< 1. a right drag on the box: the rotation (about z, then x), the drag axis kept for the drag;
!< 2. a left drag off the box: the whole box panned through the inverse rotation;
!< 3. a left drag on a face: the face's two axes panned through its plane; the face lit while hovered and held;
!< 4. the wheel on a face and off the box, then a middle drag: zoom about the pointer and about the centre;
!< 5. a zoom, then a left double click (the hovered axes fitted to the helix), then a right double click (the animated
!<    turn back to the initial rotation, frame by frame);
!< 6. `equal`, the wheel and a pan: the other axes kept at the same aspect.
!<
!< The state is compared within 1e-9 (the pixels, single-precision values, to the bit in effect; the pointer's ray in
!< double precision differs in its last bits between gfortran, nvfortran and ifx).
!<
!< The pictures are captured as `figure_test_plot_frame_3d_input.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1
!< keeps them).
use, intrinsic :: iso_fortran_env, only : int32, real32, real64, output_unit
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot3d_frame, only : pf3_begin_plot, pf3_end_plot, pf3_mouse_ray, pf3_plot_to_pixels, pf3_setup_axes
use figure_plot3d_items, only : pf3_line
use figure_testing, only : test_capture, test_mouse_move, test_mouse_button, test_wheel, &
                           test_next_frame
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32), parameter :: W = 640_int32     !< Display width [pixels].
integer(int32), parameter :: H = 480_int32     !< Display height [pixels].
integer(int32), parameter :: NCASE = 6_int32   !< Cases.
integer(int32), parameter :: NF = 30_int32     !< Frames per case.
integer(int32), parameter :: NP = 120_int32    !< Points of the helix.
integer(int32), parameter :: NSTATE = 27_int32 !< Values per frame: 8 corners (16), 2 points (4), the ray (6), over.
real(real64),   parameter :: TOL = 1.0e-9_real64 !< The state's tolerance: the ray's last bits differ by compiler.
real(real64),   parameter :: LIM1(6) = [-1.0_real64, 1.0_real64, -2.0_real64, 2.0_real64, 0.0_real64, 5.0_real64] !< Limits.
real(real64),   parameter :: RED(4) = [0.9_real64, 0.2_real64, 0.15_real64, 1.0_real64]  !< A colour.
real(real64),   parameter :: BLUE(4) = [0.2_real64, 0.4_real64, 0.95_real64, 1.0_real64] !< Another.
real(real64)              :: hx(NP), hy(NP), hz(NP) !< The helix.
real(real32)              :: sx(NP), sy(NP), sz(NP) !< The helix, single precision.
real(real64)              :: cols(4, NP)            !< Per-point colours.
real(real64)              :: sizes(NP)              !< Per-point sizes.
real(real64)              :: nx(12), ny(12), nz(12) !< A line with NaNs.
type(app_object)          :: app               !< Application.
real(real64)              :: state(NSTATE, NF) !< Per frame.
logical                   :: test_passed(NCASE) !< Per-case outcome (the recorded checks apart).
logical                   :: ok_expect         !< The recorded checks passed.
character(len=32)         :: label             !< A check's label.
integer(int32)            :: c, f, s, i    !< Case, frame, status, counter.

! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_plot_frame_3d_input_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   hx(i) = 0.8_real64 * cos(real(i, real64) * 0.15_real64)
   hy(i) = 1.6_real64 * sin(real(i, real64) * 0.15_real64)
   hz(i) = real(i, real64) * 0.04_real64
   cols(:, i) = [real(i, real64) / real(NP, real64), 0.5_real64, 1.0_real64 - real(i, real64) / real(NP, real64), &
                 1.0_real64]
   sizes(i) = 2.0_real64 + mod(real(i, real64), 5.0_real64)
enddo
sx = real(hx, real32)
sy = real(hy, real32)
sz = real(hz * 2.0_real64, real32)
do i = 1_int32, 12_int32
   nx(i) = -0.9_real64 + real(i, real64) * 0.15_real64
   ny(i) = 1.5_real64 * sin(real(i, real64))
   nz(i) = 2.5_real64 + cos(real(i, real64))
enddo
nx(5) = ieee_value(1.0_real64, ieee_quiet_nan)
nz(9) = ieee_value(1.0_real64, ieee_quiet_nan)
do c = 1_int32, NCASE
   state = 0.0_real64
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_input: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame 3d input', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(c, f)
      call ig_end()
      if (f == NF) call test_capture(picture(c), s)
      call pointer(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_input: next_frame returned false headless'
   enddo
   do f = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', c, ' frame ', f, ' state'
      call expect(trim(label), state(:, f), tol=TOL)
   enddo
   write(label, '(A,I0,A)') 'case ', c, ' picture'
   call expect_capture(trim(label), picture(c))
   test_passed(c) = .true.
   if (all(state(1:20, NF) == state(1:20, 1))) then ! the input moved the box (no test for nothing)
      write(output_unit, '(A,I0,A)') 'case ', c, ': the input changed nothing'
      test_passed(c) = .false.
   endif
enddo
call app%destroy()
call expect_done(ok_expect)

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_3d_input checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed) .and. ok_expect
if (.not. (all(test_passed) .and. ok_expect)) error stop 1

contains
   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   if (.not. pf3_begin_plot('Input', width=600.0_real64, height=440.0_real64, equal=k == 6_int32)) return
   call pf3_setup_axes('x', 'y', 'z', limits=LIM1, elevation=20.0_real64, azimuth=30.0_real64)
   call pf3_line('helix', hx, hy, hz)
   call measure(state(:, fr))
   call pf3_end_plot()
   endsubroutine draw_case

   subroutine pointer(k, fr)
   !< A case's input after frame fr (fixed pixels).
   integer(int32), intent(in) :: k, fr !< Case, frame.
   real(real64), parameter    :: BX = 300.0_real64, BY = 240.0_real64 !< On the box's back faces.
   real(real64), parameter    :: OX = 40.0_real64, OY = 80.0_real64   !< In the plot, off the box.
   integer(int32)             :: j     !< Counter.

   select case (k)
   case (1_int32) ! rotate
      if (fr == 1_int32) call test_mouse_move(BX, BY)
      if (fr == 2_int32) call test_mouse_button(.true., 'right')
      if (fr >= 3_int32 .and. fr <= 9_int32) call test_mouse_move(BX + 7.0_real64 * real(fr - 2, real64), &
                                                                  BY + 3.0_real64 * real(fr - 2, real64))
      if (fr == 10_int32) call test_mouse_button(.false., 'right')
   case (2_int32, 3_int32) ! pan off the box, on a face
      if (fr == 1_int32) then
         if (k == 2_int32) then
            call test_mouse_move(OX, OY)
         else
            call test_mouse_move(BX, BY)
         endif
      endif
      if (fr == 2_int32) call test_mouse_button(.true.)
      if (fr >= 3_int32 .and. fr <= 8_int32) then
         if (k == 2_int32) then
            call test_mouse_move(OX + 6.0_real64 * real(fr - 2, real64), OY + 4.0_real64 * real(fr - 2, real64))
         else
            call test_mouse_move(BX + 6.0_real64 * real(fr - 2, real64), BY - 4.0_real64 * real(fr - 2, real64))
         endif
      endif
      if (fr == 14_int32) call test_mouse_button(.false.)
   case (4_int32) ! zoom
      if (fr == 1_int32) call test_mouse_move(BX, BY)
      if (fr == 3_int32) call test_wheel(1.0_real64)
      if (fr == 5_int32) call test_wheel(-2.0_real64)
      if (fr == 7_int32) call test_mouse_move(OX, OY)
      if (fr == 9_int32) call test_wheel(1.0_real64)
      if (fr == 15_int32) call test_mouse_button(.true., 'middle')
      if (fr >= 16_int32 .and. fr <= 19_int32) call test_mouse_move(OX, OY + 5.0_real64 * real(fr - 15, real64))
      if (fr == 20_int32) call test_mouse_button(.false., 'middle')
   case (5_int32) ! zoom, fit, animated turn
      if (fr == 1_int32) call test_mouse_move(BX, BY)
      if (fr == 2_int32) call test_wheel(2.0_real64)
      if (fr == 4_int32) call test_mouse_move(OX, OY)
      if (fr == 5_int32) then
         do j = 1_int32, 2_int32
            call test_mouse_button(.true.)
            call test_next_frame()
            call test_mouse_button(.false.)
            if (j == 1_int32) call test_next_frame()
         enddo
      endif
      if (fr == 9_int32) call test_mouse_move(BX + 100.0_real64, BY)
      if (fr == 10_int32) call test_mouse_button(.true., 'right')
      if (fr >= 11_int32 .and. fr <= 13_int32) call test_mouse_move(BX + 100.0_real64 + 8.0_real64 * real(fr - 10, real64), BY)
      if (fr == 14_int32) call test_mouse_button(.false., 'right')
      if (fr == 16_int32) call test_mouse_move(OX, OY)
      if (fr == 17_int32) then
         do j = 1_int32, 2_int32
            call test_mouse_button(.true., 'right')
            call test_next_frame()
            call test_mouse_button(.false., 'right')
            if (j == 1_int32) call test_next_frame()
         enddo
      endif
   case default ! equal: wheel, pan
      if (fr == 1_int32) call test_mouse_move(BX, BY)
      if (fr == 3_int32) call test_wheel(1.0_real64)
      if (fr == 5_int32) call test_mouse_button(.true.)
      if (fr >= 6_int32 .and. fr <= 9_int32) call test_mouse_move(BX - 5.0_real64 * real(fr - 5, real64), BY)
      if (fr == 10_int32) call test_mouse_button(.false.)
   endselect
   endsubroutine pointer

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
   name = 'figure_test_plot_frame_3d_input.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_3d_input
