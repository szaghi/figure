!< figure_test_gizmo_gradient_field, a field drawn after the gradient editor (`ig_gradient_edit`), as recorded.
program figure_test_gizmo_gradient_field
!< figure_test_gizmo_gradient_field, a field drawn after the gradient editor (`ig_gradient_edit`), as recorded.
!<
!< szaghi/figure#15 G3, P27 (K12). docs/examples/src/cb_gradient.F90's window (the editor of cool-warm, a 121 x 121
!< field drawn with it, its legend) by FIGURE's API on the Fortran path (figure_gradient_edit, figure_plot_field, the
!< Fortran plot frame), with scripted input: the middle stop dragged right, another stop selected by a click, a click
!< on the strip (nothing). Checked against the values recorded where the Fortran path equalled the former one
!< (native/figure_colormap.cpp's editor over ImGradient, native/figure_field.cpp's field, ImPlot; figure_test_expect):
!< the stops' row and the stops the input aims at; on every frame, whether the editor reported a change and the colour
!< of every value of the field (`test_field_pixel`, a digest of the 121 x 121 RGB values to the bit); the pictures of
!< four frames (|d| <= 2 on every channel, no pixel failing), the first before any input. The input must edit the map
!< and the field follow it (a test of nothing fails).
!<
!< The pictures are what the colours alone do not show: the field's texture sampled nearest (`ip_field_image`'s
!< texture is not smooth), between the sampler callbacks the plot's image item puts on the plot's draw list. The
!< editor draws its stops in a child window; the plot's first item used to put the "texture's own filter" callback on
!< that child's list (the last bound), so the field was sampled linearly after an editor (cb_gradient's recording).
!<
!< The captures are `figure_test_gizmo_gradient_field.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps
!< them).
use, intrinsic :: iso_fortran_env, only : int32, int64, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_gradient_edit, ig_same_line, ig_set_next_window, ip_begin_plot, &
                   ip_colormap, ip_colormap_legend, ip_colormap_stops, ip_end_plot, ip_field_image
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture
use figure_testing, only : test_capture, test_field_pixel, test_item_rect, test_mouse_button, test_mouse_move

implicit none
integer(int32), parameter :: N = 121_int32       !< Values a side of the field.
integer(int32), parameter :: NF = 24_int32       !< Frames.
integer(int32), parameter :: SHOTS(4) = [1_int32, 12_int32, 17_int32, 24_int32] !< Frames pictured.
type(app_object)          :: app                 !< Application.
real(real64), target      :: p(N, N)             !< cb_gradient's field, in [-1, 1].
real(real64)              :: col(3, N, N, NF)    !< The field's colours per frame [0-255].
logical                   :: edited(NF)          !< The editor reported a change, per frame.
real(real64)              :: rx, ry, rw, rh      !< The stops' row (`##points`) [pixels].
real(real64)              :: mid, other          !< The middle stop's and another stop's positions.
logical                   :: test_passed(3)      !< The input edited the map, the field followed, recorded checks.
integer(int32)            :: f, i, j, st         !< Frame, counters, status.

do j = 1_int32, N
   do i = 1_int32, N
      p(i, j) = cos(3.0_real64 * (-1.0_real64 + (i - 1) * (2.0_real64 / (N - 1)))) * &
                sin(2.0_real64 * (-1.0_real64 + (j - 1) * (2.0_real64 / (N - 1))))
   enddo
enddo
call app%init_headless(620_int32, 600_int32)
call test_mouse_move(-100.0_real64, -100.0_real64)
test_passed = .true.
edited = .false.
col = 0.0_real64
do f = 1_int32, NF
   if (.not. app%next_frame()) error stop 'figure_test_gizmo_gradient_field: next_frame returned false headless'
   call draw(f)
   if (any(SHOTS == f)) call test_capture(picture(f), st)
   call colours(f)
   if (f == 2_int32) call layout() ! the items of frame 1 (the last one drawn)
   call pointer(f)
enddo
call test_mouse_move(-100.0_real64, -100.0_real64)
do i = 1_int32, 40_int32 ! the last picture written, a double click's time past
   if (.not. app%next_frame()) error stop 'figure_test_gizmo_gradient_field: next_frame returned false headless'
enddo
if (count(edited) == 0_int32) then ! the input edited the map (no test for nothing)
   test_passed(1) = .false.
   write(output_unit, '(A)') 'the input changed nothing'
endif
if (all(col(:, :, :, SHOTS(1)) == col(:, :, :, NF))) then ! the field followed the edit
   test_passed(2) = .false.
   write(output_unit, '(A)') 'the field kept its colours through the edit'
endif
do f = 1_int32, NF
   call expect('frame '//itoa(f)//' edited', edited(f))
   call expect('frame '//itoa(f)//' colours', digest(col(:, :, :, f)))
enddo
do i = 1_int32, size(SHOTS)
   call expect_capture('picture of frame '//itoa(SHOTS(i)), picture(SHOTS(i)))
enddo
call app%destroy()
call expect_done(test_passed(3))

write(output_unit, '(A,*(L2))') 'figure_test_gizmo_gradient_field checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   function itoa(i) result(t)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Integer.
   character(len=:), allocatable :: t !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   t = trim(b)
   endfunction itoa

   function digest(x) result(h)
   !< A digest of reals' bits (each as two 32-bit words, a polynomial hash modulo 2**31 - 1, no overflow).
   real(real64),   intent(in) :: x(:,:,:) !< Values.
   integer(int64)             :: h        !< Digest.
   integer(int64)             :: bits     !< A value's bits.
   integer(int32)             :: a, b, c  !< Counters.

   h = 0_int64
   do c = 1_int32, size(x, 3, kind=int32)
      do b = 1_int32, size(x, 2, kind=int32)
         do a = 1_int32, size(x, 1, kind=int32)
            bits = transfer(x(a, b, c), 0_int64)
            h = mod(h * 1000003_int64 + iand(bits, 4294967295_int64), 2147483647_int64)
            h = mod(h * 1000003_int64 + ishft(bits, -32), 2147483647_int64)
         enddo
      enddo
   enddo
   endfunction digest

   subroutine draw(fr)
   !< cb_gradient's window on a frame: the editor, the field and its legend.
   integer(int32), intent(in) :: fr !< Frame.

   call ig_set_next_window(10.0_real64, 10.0_real64, 600.0_real64, 580.0_real64)
   if (ig_begin('Colormap##fortran')) then
      edited(fr) = ig_gradient_edit('stops', 'cool-warm', width=-90.0_real64)
      if (ip_begin_plot('pressure', width=480.0_real64, height=440.0_real64, equal=.true.)) then
         call ip_field_image('p', p, -1.0_real64, 1.0_real64, -1.0_real64, 1.0_real64, &
                             colormap=ip_colormap('cool-warm'), vmin=-1.0_real64, vmax=1.0_real64)
         call ip_end_plot()
      endif
      call ig_same_line()
      call ip_colormap_legend('p', ip_colormap('cool-warm'), -1.0_real64, 1.0_real64, height=440.0_real64)
   endif
   call ig_end()
   endsubroutine draw

   subroutine colours(fr)
   !< The colour of every value of the field as it was coloured last [0-255].
   integer(int32), intent(in) :: fr      !< Frame.
   real(real64)               :: d(4)    !< Colour.
   integer(int32)             :: a, b, s !< Counters, status.

   do b = 1_int32, N
      do a = 1_int32, N
         call test_field_pixel('p', a, b, d, s)
         if (s /= 0_int32) error stop 'figure_test_gizmo_gradient_field: no colour of the field'
         col(:, a, b, fr) = d(1:3) * 255.0_real64
      enddo
   enddo
   endsubroutine colours

   subroutine layout()
   !< The stops' row and the positions of the middle stop and of the one before it.
   real(real64), allocatable :: pos(:), rgb(:,:) !< The map's stops.
   integer(int32)            :: s                !< Status.

   if (.not. test_item_rect('##points', rx, ry, rw, rh)) error stop 'figure_test_gizmo_gradient_field: no stops row'
   call ip_colormap_stops('cool-warm', pos, rgb, s)
   if (s /= 0_int32 .or. size(pos) < 4) error stop 'figure_test_gizmo_gradient_field: no stops'
   mid = pos((size(pos) + 1) / 2)
   other = pos((size(pos) + 1) / 2 - 2)
   call expect('layout', [rx, ry, rw, rh, mid, other])
   endsubroutine layout

   pure function stop_x(t) result(x)
   !< The centre of the square of a stop at t (ImGradient's `DrawPoint`) [pixels].
   real(real64), intent(in) :: t !< Position.
   real(real64)             :: x !< Abscissa.

   x = rx + t * (rw - rh) + 0.5_real64 * rh
   endfunction stop_x

   subroutine pointer(fr)
   !< The input after frame fr.
   integer(int32), intent(in) :: fr !< Frame.
   real(real64)               :: cy !< The stops' row's middle.

   cy = ry + 0.5_real64 * rh
   select case (fr)
   case (2_int32)
      call test_mouse_move(stop_x(mid), cy)
   case (3_int32)
      call test_mouse_button(.true.)
   case (5_int32:8_int32) ! dragged right, 9 pixels a frame
      call test_mouse_move(stop_x(mid) + 9.0_real64 * real(fr - 4_int32, real64), cy)
   case (10_int32)
      call test_mouse_button(.false.)
   case (13_int32) ! another stop selected
      call test_mouse_move(stop_x(other), cy)
   case (14_int32)
      call test_mouse_button(.true.)
   case (15_int32)
      call test_mouse_button(.false.)
   case (18_int32) ! the strip: nothing
      call test_mouse_move(rx + 0.3_real64 * rw, ry - 0.5_real64 * rh)
   case (19_int32)
      call test_mouse_button(.true.)
   case (20_int32)
      call test_mouse_button(.false.)
   endselect
   endsubroutine pointer

   function picture(fr) result(name)
   !< A frame's picture.
   integer(int32), intent(in)    :: fr   !< Frame.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The frame's number.

   write(tag, '(I0)') fr
   name = 'figure_test_gizmo_gradient_field.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_gizmo_gradient_field
