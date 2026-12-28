!< figure_test_foresight_thin, a long series of a foresight page thinned to the display's columns (szaghi/figure#17 2.4).
program figure_test_foresight_thin
!< figure_test_foresight_thin, a long series of a foresight page thinned to the display's columns (szaghi/figure#17 2.4).
!<
!< Two foresight devices draw the same page, headless: series of 12000 points across 100 pixels (120 a column), a
!< noisy decay as a solver's residual 1 pixel wide, a smooth one 2 pixels wide (both drawn as strips of segments), the
!< noisy one 2 pixels wide (drawn with AddPolyline's joins) and the noisy one 1 pixel wide drawn right to left
!< (foresight draws some lines so). One device thins what it draws and keeps (`thin`, the default), the other draws
!< every point (`thin = .false.`). Checked: the thinning one keeps at most 64 points a column of each strip, either way
!< (figure_decimate's rule), fewer than the other, and every point of the joined series (a join's miter depends on its
!< neighbours); the two copies of each series are equal but for at most 60 pixels more than 2 apart in a channel (what
!< figure_decimate's own measure of a dense series allows: 54 for cb_long_series); a short series (2000 points, 20 a
!< column) is not thinned. Each series is drawn on a frame of its own and each device in a window of its own, a draw
!< list under 65535 vertices (past them, the reference's long joined polylines lose segments: a defect of their own).
!< The frames are captured by the CPU renderer.
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_foresight_device, only : foresight_device
use figure_testing, only : test_capture
use figure_texture, only : fig_read_image
use foresight, only : R8P

implicit none
character(len=*), parameter :: PNG = 'figure_test_foresight_thin.png.tmp' !< The captured frame.
integer(int32),   parameter :: N = 12000_int32                            !< Points of the long series.
integer(int32),   parameter :: NSHORT = 2000_int32                        !< Points of the short one (20 a column).
real(R8P),        parameter :: X0 = 10.0_R8P                              !< The series' first abscissa [page px].
real(R8P),        parameter :: SPAN = 100.0_R8P                           !< Their width [page px].
real(R8P),        parameter :: GAP = 320.0_R8P                            !< The second page's offset [px].
type(app_object)            :: app          !< Application.
type(foresight_device)      :: thin         !< The device thinning.
type(foresight_device)      :: full         !< The device drawing every point.
type(foresight_device)      :: short        !< A device given a short series.
real(R8P), allocatable      :: x(:), y(:)   !< The series [page px].
real(R8P), allocatable      :: xs(:), ys(:) !< The short series.
real(R8P), allocatable      :: smooth(:)    !< The smooth series [page px].
real(R8P), allocatable      :: xr(:), yr(:) !< The noisy series right to left.
integer(int8), allocatable  :: frame(:,:,:) !< The captured frame.
integer(int32), allocatable :: kept_thin(:) !< Points the thinning device keeps, per polyline.
integer(int32), allocatable :: kept_full(:) !< ... the other one.
integer(int32), allocatable :: kept_short(:) !< ... of the short series.
integer(int32)              :: unlike       !< Pixels apart.
integer(int32)              :: apart(4) = -1_int32 !< ... per series.
integer(int32)              :: f, i, j, k, s !< Frame, pixel, series, status.
logical                     :: ok(3)        !< Per check.

ok = .false.
allocate(x(N), y(N), smooth(N))
do i = 1_int32, N
   x(i) = X0 + SPAN * real(i - 1_int32, R8P) / real(N - 1_int32, R8P)
   y(i) = 40.0_R8P + 40.0_R8P * (1.0_R8P - exp(-real(i, R8P) / 2000.0_R8P)) + 12.0_R8P * noise(i)
   smooth(i) = 40.0_R8P + 40.0_R8P * (1.0_R8P - exp(-real(i, R8P) / 2000.0_R8P))
enddo
xs = x(1:N:N / NSHORT) ! named, then shifted: nvfortran gives an operation on a strided section the parent's extent
ys = y(1:N:N / NSHORT)
ys = ys - 40.0_R8P
xr = x(N:1:-1)
yr = y(N:1:-1)
call app%init_headless(640_int32, 360_int32)
allocate(kept_thin(0), kept_full(0))
unlike = 0_int32
do k = 1_int32, 4_int32 ! a series a frame, each device in a window of its own: a draw list under 65535 vertices
   do f = 1_int32, 2_int32
      if (.not. app%next_frame()) error stop 'figure_test_foresight_thin: next_frame returned false'
      call ig_set_next_window(0.0_real64, 0.0_real64, GAP, 360.0_real64, always=.true.)
      if (ig_begin('thin', flags=ImGuiWindowFlags_NoDecoration)) then
         call page(thin, [0.0_R8P, 20.0_R8P], k)
         if (k == 1_int32) then
            short%recording = .true.
            short%origin = [0.0_R8P, 290.0_R8P]
            call short%begin_page('', 300.0_R8P, 60.0_R8P, 12.0_R8P)
            call short%polyline(xs, ys, '#000000', 1.0_R8P, '')
            call short%end_page()
         endif
      endif
      call ig_end()
      call ig_set_next_window(GAP, 0.0_real64, GAP, 360.0_real64, always=.true.)
      if (ig_begin('full', flags=ImGuiWindowFlags_NoDecoration)) then
         full%thin = .false.
         call page(full, [GAP, 20.0_R8P], k)
      endif
      call ig_end()
      if (f == 2_int32) call test_capture(PNG, s)
   enddo
   if (.not. app%next_frame()) error stop 'figure_test_foresight_thin: next_frame returned false'
   kept_thin = [kept_thin, polyline_points(thin)]
   kept_full = [kept_full, polyline_points(full)]
   if (k == 1_int32) kept_short = polyline_points(short)
   call fig_read_image(PNG, frame, s)
   if (s /= 0_int32) then
      unlike = huge(unlike)
      cycle
   endif
   apart(k) = 0_int32
   do j = 21_int32, 260_int32
      do i = 1_int32, int(GAP, int32)
         if (maxval(abs(byte(frame(1:3, i, j)) - byte(frame(1:3, i + int(GAP, int32), j)))) > 2_int32) &
            apart(k) = apart(k) + 1_int32
      enddo
   enddo
   unlike = unlike + apart(k)
enddo
! the two strips at most 64 points a column over the span and the margins figure_decimate adds (a few columns)
ok(1) = size(kept_thin) == 4 .and. size(kept_full) == 4
if (ok(1)) ok(1) = all(kept_thin([1, 2, 4]) <= 64_int32 * (int(SPAN, int32) + 10_int32)) .and. &
                   all(kept_thin([1, 2, 4]) < N) .and. kept_thin(3) == N .and. all(kept_full == N)
ok(2) = all(apart >= 0_int32) .and. all(apart <= 60_int32)
ok(3) = size(kept_short) == 1
if (ok(3)) ok(3) = kept_short(1) == NSHORT
call thin%release()
call full%release()
call short%release()
call app%destroy()
open(newunit=i, file=PNG)
close(i, status='delete')

write(output_unit, '(A,*(1X,I0))') 'points kept, thinning device:', kept_thin
write(output_unit, '(A,*(1X,I0))') 'points kept, every point:', kept_full
write(output_unit, '(A,*(1X,I0))') 'points kept, short series:', kept_short
write(output_unit, '(A,I0,A,4(1X,I0),A)') 'pixels more than 2 apart: ', unlike, ' (', apart, ')'
write(output_unit, '(A,3L2)') 'figure_test_foresight_thin checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine page(dev, origin, which)
   !< The page of series `which`: 1 the noisy one 1 pixel wide, 2 the smooth one 2 pixels wide, 3 the noisy one 2
   !< pixels wide, 4 the noisy one 1 pixel wide drawn right to left, kept to be drawn again.
   type(foresight_device), intent(inout) :: dev       !< Device.
   real(R8P),              intent(in)    :: origin(2) !< The page's top-left [screen pixels].
   integer(int32),         intent(in)    :: which     !< Series.

   dev%recording = .true.
   dev%origin = origin
   dev%zoom = 1.0_R8P
   call dev%begin_page('', 300.0_R8P, 200.0_R8P, 12.0_R8P)
   select case (which)
   case (1_int32)
      call dev%polyline(x, y, '#000000', 1.0_R8P, '')
   case (2_int32)
      call dev%polyline(x, smooth, '#0000ff', 2.0_R8P, '')
   case (3_int32)
      call dev%polyline(x, y, '#ff0000', 2.0_R8P, '')
   case default
      call dev%polyline(xr, yr, '#00a000', 1.0_R8P, '')
   endselect
   call dev%end_page()
   endsubroutine page

   function polyline_points(dev) result(m)
   !< The points of each polyline a device's page kept (a polyline's numbers: its abscissae, ordinates, thickness).
   type(foresight_device), intent(in) :: dev  !< Device.
   integer(int32), allocatable        :: m(:) !< Points per polyline.
   integer(int32)                     :: k    !< Call.

   allocate(m(0))
   do k = 1_int32, dev%tape%nop
      if (dev%tape%op(1, k) == 1_int32) m = [m, (dev%tape%op(3, k) - 1_int32) / 2_int32] ! OP_POLYLINE
   enddo
   endfunction polyline_points

   pure function noise(i) result(v)
   !< A deterministic noise in [-1, 1] (a linear congruential sequence of the index).
   integer(int32), intent(in) :: i !< Index.
   real(R8P)                  :: v !< Value.

   v = real(modulo(1103515245_int64 * int(i, int64) + 12345_int64, 2147483648_int64), R8P) / 1073741824.0_R8P &
       - 1.0_R8P
   endfunction noise

   elemental function byte(b) result(v)
   !< A byte's value, 0..255.
   integer(int8), intent(in) :: b !< Byte.
   integer(int32)            :: v !< Value.

   v = int(b, int32)
   if (v < 0_int32) v = v + 256_int32
   endfunction byte
endprogram figure_test_foresight_thin
