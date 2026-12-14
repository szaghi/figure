!< figure_test_plot_frame_3d_alloc, the Fortran 3-D frame draws a frame without a heap allocation.
program figure_test_plot_frame_3d_alloc
!< figure_test_plot_frame_3d_alloc, the Fortran 3-D frame draws a frame without a heap allocation.
!<
!< szaghi/figure#15 P13, P27 (K12) (ADR 0001: no allocation per item per frame in the plot frame), as figure_test_plot_frame_alloc
!< for the 2-D frame, its counter (figure_test_alloc_counter) reused. A 3-D plot with every per-frame string of
!< the frame so far: a title with a hidden part, three axis labels, the ticks' labels of three axes, an inverted axis,
!< a scaled box, a rotation; (step 4) a line with per-point colours, a scatter with per-point colours and sizes, a line
!< with markers, their legend; (step 5) a surface, a mesh, triangles, quads, an image, a text. Drawn by the Fortran frame (`pf3_*`) for NF frames: the last
!< NCOUNT frames are counted, from `pf3_begin_plot` to `pf3_end_plot`, and must make none. Checks:
!<
!< 1. no allocation on the counted frames (the stacks of the first ones are printed on standard error);
!< 2. the counter sees allocations: an ALLOCATE and a character concatenation of run-time length, counted (Linux with
!<    glibc only: elsewhere the counter counts nothing and 1 and 2 pass, figure_test_alloc_counter);
!< 3. the last frame's picture as recorded from the frame where it equalled ImPlot3D's drawn through FIGURE's API
!<    (figure_test_expect: threshold 2, no pixel failing).
!<
!< The picture is captured as `figure_test_plot_frame_3d_alloc.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1
!< keeps it).
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, texture_object, ImGuiWindowFlags_NoDecoration
use figure_plot3d_frame, only : pf3_begin_plot, pf3_end_plot, pf3_setup_axes, pf3_setup_axis, pf3_setup_box
use figure_plot3d_items, only : pf3_line, pf3_scatter, pf3_spec, pf3_surface, pf3_mesh, pf3_triangles, pf3_quads, &
                                pf3_image, pf3_text
use figure_testing, only : test_capture, test_mouse_move
use figure_test_alloc_counter, only : ALLOC_COUNTED, alloc_arm, alloc_count, alloc_disarm
use figure_test_expect, only : expect_done
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 480_int32      !< Display height [pixels].
integer(int32), parameter :: NF = 20_int32      !< Frames.
integer(int32), parameter :: NCOUNT = 10_int32  !< The last frames counted.
real(real64),   parameter :: LIM(6) = [-3.0_real64, 3.0_real64, 0.0_real64, 100.0_real64, -1.0_real64, 1.0_real64] !<
                                                !< Limits.
real(real64),   parameter :: BOX(3) = [1.0_real64, 1.5_real64, 0.75_real64] !< Box scale.
integer(int32), parameter :: NP = 60_int32      !< Points.
type(app_object)          :: app                !< Application.
type(texture_object)      :: tex                !< An image.
real(real64)              :: gx(12), gy(10), gz(12, 10) !< A surface.
real(real64)              :: ox(6), oy(6), oz(6), corners(3, 4) !< A mesh, an image's corners.
integer(int32)            :: otri(3, 8)         !< The mesh's faces.
integer(int8)             :: rgba(4, 2, 2)      !< The image's pixels.
real(real64)              :: x(NP), y(NP), z(NP), zh(NP), xh(NP), cols(4, NP), sizes(NP) !< The items (named
                                                !< arrays: nvfortran allocates an expression's temporary).
integer(int64)            :: counted            !< Allocations on the counted frames.
integer(int64)            :: control            !< Allocations of the control.
logical                   :: test_passed(3)     !< Per-check outcome.
integer(int32)            :: f, s, i            !< Frame, status, counter.
character(len=*), parameter :: PICTURE = 'figure_test_plot_frame_3d_alloc.png.tmp' !< The last frame's capture.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, NP
   x(i) = 2.5_real64 * cos(real(i, real64) * 0.2_real64)
   y(i) = 50.0_real64 + 40.0_real64 * sin(real(i, real64) * 0.2_real64)
   z(i) = -1.0_real64 + real(i, real64) / real(NP, real64) * 2.0_real64
   zh(i) = z(i) * 0.5_real64
   xh(i) = x(i) * 0.5_real64
   cols(1, i) = real(i, real64) / real(NP, real64)
   cols(2, i) = 0.6_real64
   cols(3, i) = 0.3_real64
   cols(4, i) = 1.0_real64
   sizes(i) = 2.0_real64 + mod(real(i, real64), 4.0_real64)
enddo
do i = 1_int32, 12_int32
   gx(i) = -2.5_real64 + real(i, real64) * 0.4_real64
enddo
do i = 1_int32, 10_int32
   gy(i) = real(i, real64) * 9.0_real64
enddo
do i = 1_int32, 10_int32
   gz(:, i) = 0.5_real64 * sin(gx) * cos(0.05_real64 * gy(i))
enddo
ox = [1.0_real64, -1.0_real64, 0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64]
oy = [50.0_real64, 50.0_real64, 80.0_real64, 20.0_real64, 50.0_real64, 50.0_real64]
oz = [0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64, 0.8_real64, -0.8_real64]
otri = reshape([1, 3, 5, 3, 2, 5, 2, 4, 5, 4, 1, 5, 3, 1, 6, 2, 3, 6, 4, 2, 6, 1, 4, 6], [3, 8])
corners = reshape([-2.0_real64, 10.0_real64, -0.9_real64, 2.0_real64, 10.0_real64, -0.9_real64, 2.0_real64, &
                   90.0_real64, -0.9_real64, -2.0_real64, 90.0_real64, -0.9_real64], [3, 4])
rgba = 100_int8
rgba(4, :, :) = 127_int8
call tex%init(2_int32, 2_int32)
call tex%update(rgba)
counted = 0_int64
do f = 1_int32, NF
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_alloc: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('plot frame 3d alloc', flags=ImGuiWindowFlags_NoDecoration)) call draw(f > NF - NCOUNT)
   call ig_end()
   if (f == NF) call test_capture(PICTURE, s)
enddo
do i = 1_int32, 40_int32 ! the capture written
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_alloc: next_frame returned false headless'
enddo
control = control_count()
call app%destroy()
test_passed(1) = counted == 0_int64
test_passed(2) = control > 0_int64 .or. .not. ALLOC_COUNTED ! no count without glibc (macOS, Windows)
call expect_capture('last frame', PICTURE)
call expect_done(test_passed(3))
if (.not. test_passed(1)) write(output_unit, '(A,I0,A,I0,A)') 'allocations on the ', NCOUNT, ' counted frames: ', &
                                                             counted, ' (stacks on standard error)'
if (.not. test_passed(2)) write(output_unit, '(A)') 'the counter saw no allocation of the control'
if (.not. ALLOC_COUNTED) write(output_unit, '(A)') 'figure_test_plot_frame_3d_alloc: allocations not counted on this ' // &
                                                   'platform'

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_3d_alloc checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine draw(count)
   !< The 3-D plot; `count`: the frame's allocations counted.
   logical, intent(in) :: count !< Count.

   if (count) call alloc_arm()
   if (pf3_begin_plot('Allocations##alloc3', width=600.0_real64, height=440.0_real64)) then
      call pf3_setup_axes('x', 'y', 'z', limits=LIM, elevation=25.0_real64, azimuth=-40.0_real64)
      call pf3_setup_axis('y', label='y (inverted)', invert=.true.)
      call pf3_setup_box(scale=BOX)
      call pf3_line('wave', x, y, z, colors=cols)
      call pf3_scatter('dots', x(::3), y(::3), zh(::3), colors=cols(:, ::3), sizes=sizes(::3))
      call pf3_line('marked', xh(1:20), y(1:20), z(1:20), spec=pf3_spec(marker=2_int32))
      call pf3_surface('surface', gx, gy, gz)
      call pf3_mesh('mesh', ox, oy, oz, otri)
      call pf3_triangles('triangles', ox(1:3), oy(1:3), oz(1:3))
      call pf3_quads('quads', ox(1:4), oy(1:4), oz(1:4))
      call pf3_image('image', tex, corners)
      call pf3_text('text', 0.0_real64, 50.0_real64, 0.5_real64)
      call pf3_end_plot()
   endif
   if (count) then
      call alloc_disarm()
      counted = counted + alloc_count()
   endif
   endsubroutine draw

   function control_count() result(n)
   !< The allocations the counter sees of an ALLOCATE and of a concatenation of run-time length.
   integer(int64)                :: n    !< Allocations.
   real(real64),     allocatable :: a(:) !< An array.
   character(len=:), allocatable :: t    !< A text.
   integer(int32)                :: k    !< Its length.

   k = 200_int32 + int(LIM(2), int32) ! run-time enough
   call alloc_arm()
   allocate(a(k))
   a = 1.0_real64
   t = repeat('x', k)//'y'
   call alloc_disarm()
   n = alloc_count()
   if (len(t) /= k + 1_int32 .or. a(k) /= 1.0_real64) n = -1_int64 ! used: not optimised away
   endfunction control_count
endprogram figure_test_plot_frame_3d_alloc
