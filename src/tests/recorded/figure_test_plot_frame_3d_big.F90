!< figure_test_plot_frame_3d_big, a 256 x 256 surface on the Fortran 3-D frame: past 65535 vertices, the time.
program figure_test_plot_frame_3d_big
!< figure_test_plot_frame_3d_big, a 256 x 256 surface on the Fortran 3-D frame: past 65535 vertices, the time.
!<
!< szaghi/figure#15 P13, step 8, P27 (K12). The bench scene `surface256` (figure_bench_scenes: 256 x 256 heights
!< changing every frame) drawn by the Fortran frame (`pf3_surface`) for NF frames, checked against the values recorded
!< from the frame where it equalled ImPlot3D drawn through FIGURE's API (figure_test_expect). A surface spends 4
!< vertices per cell: its 255 x 255 = 65025 cells take 260100, past the 65535 that 16-bit indices address. The frame
!< moves its 3-D list to the window's list as runs of sorted triangles, three vertices each, a new draw command
!< (`VtxOffset`) when 65535 would pass, as ImPlot3D (FIGURE's patch 0002: 32-bit indices). Checks:
!<
!< 1. the last frame's picture as recorded (threshold 2, no pixel failing): every cell and the colours;
!< 2. the box's corners' pixels on the last frame, to the bit;
!< 3. the frame's 3-D list holds, before its end, every cell's two triangles and every grid segment's two (130050 and
!<    2 x 2 x 256 x 255 = 261120): none dropped.
!<
!< Reported, not checked: the median frame time over the NF frames (the headless CPU renderer's included).
!< The picture is captured as `figure_test_plot_frame_3d_big.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps
!< it).
use, intrinsic :: iso_fortran_env, only : int32, int64, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot3d_frame, only : pf3_begin_plot, pf3_end_plot, pf3_plot_to_pixels, pf3_setup_axes
use figure_plot3d_items, only : pf3_surface
use figure_plot3d_drawlist, only : d3_tri_count
use figure_testing, only : test_capture, test_mouse_move
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32),   parameter :: W = 640_int32  !< Display width [pixels].
integer(int32),   parameter :: H = 480_int32  !< Display height [pixels].
integer(int32),   parameter :: N = 256_int32  !< Grid points per side.
integer(int32),   parameter :: NF = 20_int32  !< Frames.
character(len=*), parameter :: PICTURE = 'figure_test_plot_frame_3d_big.png.tmp' !< The last frame's capture.
real(real64)                :: x(N), y(N), z(N, N) !< The surface.
real(real64)                :: corners(16)    !< The last frame's corners' pixels.
real(real64)                :: times(NF)      !< Frame times [ms].
type(app_object)            :: app            !< Application.
logical                     :: test_passed(2) !< Per-check outcome (the recorded checks, the triangles).
integer(int32)              :: ntri = 0_int32 !< The frame's triangles before its end, the last frame.
integer(int32)              :: f, s, i, j     !< Frame, status, counters.
integer(int64)              :: t0, t1, rate   !< Clock.

! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_plot_frame_3d_big_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, N
   x(i) = -1.0_real64 + 2.0_real64 * real(i - 1_int32, real64) / real(N - 1_int32, real64)
   y(i) = x(i)
enddo
do f = 1_int32, NF
   do j = 1_int32, N
      do i = 1_int32, N
         z(i, j) = sin(3.0_real64 * x(i) + 0.1_real64 * real(f, real64)) * cos(2.0_real64 * y(j))
      enddo
   enddo
   call system_clock(t0, rate)
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_big: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('plot frame 3d big', flags=ImGuiWindowFlags_NoDecoration)) call draw(corners)
   call ig_end()
   call system_clock(t1)
   times(f) = 1000.0_real64 * real(t1 - t0, real64) / real(rate, real64)
   if (f == NF) call test_capture(PICTURE, s)
enddo
do i = 1_int32, 40_int32 ! the capture written
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_3d_big: next_frame returned false headless'
enddo
call app%destroy()
call expect_capture('last frame', PICTURE)
call expect('last frame corners', corners)
call expect_done(test_passed(1))
test_passed(2) = ntri == 2_int32 * (N - 1_int32)**2 + 4_int32 * N * (N - 1_int32)
if (.not. test_passed(2)) write(output_unit, '(A,I0)') 'the frame drew triangles: ', ntri
write(output_unit, '(A,F8.2,A)') 'figure_test_plot_frame_3d_big: median frame time ', median(times), &
   ' ms (reported, not checked)'

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_3d_big checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine draw(c)
   !< The surface; the box's corners' pixels.
   real(real64), intent(out) :: c(16) !< Corners' pixels.
   integer(int32)            :: k     !< Corner.
   real(real64)              :: q(3)  !< A corner.

   if (.not. pf3_begin_plot('Big', width=600.0_real64, height=440.0_real64)) return
   call pf3_setup_axes('x', 'y', 'z', limits=[-1.0_real64, 1.0_real64, -1.0_real64, 1.0_real64, -1.0_real64, &
                       1.0_real64], elevation=30.0_real64, azimuth=40.0_real64)
   call pf3_surface('surface', x, y, z)
   ntri = d3_tri_count()
   do k = 0_int32, 7_int32
      q(1) = merge(1.0_real64, -1.0_real64, iand(k, 1_int32) /= 0_int32)
      q(2) = merge(1.0_real64, -1.0_real64, iand(k, 2_int32) /= 0_int32)
      q(3) = merge(1.0_real64, -1.0_real64, iand(k, 4_int32) /= 0_int32)
      call pf3_plot_to_pixels(q(1), q(2), q(3), c(2_int32 * k + 1_int32), c(2_int32 * k + 2_int32))
   enddo
   call pf3_end_plot()
   endsubroutine draw

   function median(t) result(m)
   !< The median of a few values (insertion sort of a copy).
   real(real64), intent(in) :: t(:) !< Values.
   real(real64)             :: m    !< Median.
   real(real64)             :: a(size(t)), v !< Sorted copy, a value.
   integer(int32)           :: i, j !< Counters.

   a = t
   do i = 2_int32, size(a, kind=int32)
      v = a(i)
      j = i - 1_int32
      do while (j >= 1_int32)
         if (a(j) <= v) exit
         a(j + 1_int32) = a(j)
         j = j - 1_int32
      enddo
      a(j + 1_int32) = v
   enddo
   m = a((size(a) + 1) / 2)
   endfunction median
endprogram figure_test_plot_frame_3d_big
