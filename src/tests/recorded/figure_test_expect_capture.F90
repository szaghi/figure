!< figure_test_expect_capture, a frame captured by `test_capture` checked as a recorded picture (figure_test_expect).
module figure_test_expect_capture
!< figure_test_expect_capture, a frame captured by `test_capture` checked as a recorded picture (figure_test_expect).
!<
!< szaghi/figure#15 P27 (K12). The recorded tests driven by an application (`app%next_frame`) capture their frames with
!< figure_testing's `test_capture`, a PNG file written when the frame is rendered. `expect_capture(label, path)` reads
!< that file once it is written and hands its pixels to figure_test_expect's `expect_picture`, RGB (a headless frame is
!< opaque: its alpha is 255 everywhere, so the recording keeps three channels); the file is then removed, unless the
!< environment variable FIGURE_TEST_KEEP is set. A capture that cannot be read is a failure of the check.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_int, c_int8_t, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure_base, only : figure_last_error
use figure_image_files, only : img_free, img_read
use figure_test_expect, only : expect, expect_picture

implicit none
private
public :: expect_capture

contains
   subroutine expect_capture(label, path, threshold)
   !< The picture `path` (a `test_capture`, already written) checked by `expect_picture(label, ...)`, then removed.
   character(len=*), intent(in)           :: label     !< Label.
   character(len=*), intent(in)           :: path      !< The capture (PNG).
   integer(int32),   intent(in), optional :: threshold !< Largest channel difference that passes (default 2).
   type(c_ptr)                            :: rgba      !< The decoder's pixels.
   integer(c_int)                         :: w, h, st  !< Size, status.
   integer(c_int8_t),         pointer     :: px(:)     !< The pixels, RGBA.
   integer(int8),             allocatable :: rgb(:)    !< The pixels, RGB.
   integer(int64)                         :: n, k      !< Pixels, pixel.
   integer(int32)                         :: u, ios    !< Unit, I/O status.
   character(len=16)                      :: keep      !< FIGURE_TEST_KEEP.

   st = img_read(path, rgba, w, h)
   if (st /= 0_c_int .or. .not. c_associated(rgba)) then
      write(output_unit, '(4A)') 'figure_test_expect_capture: cannot read ', path, ': ', figure_last_error()
      call expect(label // ' (capture read)', .false.)
      return
   endif
   n = int(w, int64) * int(h, int64)
   call c_f_pointer(rgba, px, [4_int64 * n])
   allocate(rgb(3_int64 * n))
   do k = 0_int64, n - 1_int64
      rgb(3_int64 * k + 1_int64:3_int64 * k + 3_int64) = px(4_int64 * k + 1_int64:4_int64 * k + 3_int64)
   enddo
   call img_free(rgba)
   call expect_picture(label, rgb, int(w, int32), int(h, int32), 3_int32, threshold)
   call get_environment_variable('FIGURE_TEST_KEEP', keep)
   if (len_trim(keep) > 0) return
   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete', iostat=ios)
   endsubroutine expect_capture
endmodule figure_test_expect_capture
