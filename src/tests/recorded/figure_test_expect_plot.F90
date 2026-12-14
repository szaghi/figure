!< figure_test_expect_plot, the recorded plot tests' checks: captured frames as pictures, plot ranges across compilers.
module figure_test_expect_plot
!< figure_test_expect_plot, the recorded plot tests' checks: captured frames as pictures, plot ranges across compilers.
!<
!< szaghi/figure#15 P27 (K12), over figure_test_expect.
!<
!< - `expect_capture(label, path [, threshold])`: the plot tests capture the application's frames with figure_testing's
!<   `test_capture`, which writes a PNG when the frame is rendered (at the next `app%next_frame`); this reads that file,
!<   checks its pixels with `expect_picture` (RGBA, threshold 2 by default: no channel differing by more), then removes
!<   it (FIGURE_TEST_KEEP=1 keeps it). A capture that cannot be read stops the program: the frame was not rendered, or
!<   its file not written.
!< - `expect_close(label, values)`: a plot's ranges, pixel positions and queried state (real64), within
!<   `CLOSE_RTOL` times the largest magnitude among them (at least 1). The side-by-side tests compared them to the bit
!<   in one program; a recording made with one compiler is replayed by the others, whose libm's `sin`, `cos`, `exp` and
!<   `log10` (the tests' data, the log and time axes) differ from glibc's in the last bit (nvfortran's, ifx's), and a
!<   range fitted to such data with them. With gfortran on Linux the values are those recorded, to the bit.
use, intrinsic :: iso_c_binding, only : c_f_pointer, c_int, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, real64, output_unit
use figure_base, only : figure_last_error
use figure_image_files, only : img_free, img_read
use figure_test_expect, only : expect, expect_picture

implicit none
private
public :: expect_capture, expect_close, CLOSE_RTOL

real(real64), parameter :: CLOSE_RTOL = 1.0e-12_real64 !< `expect_close`'s tolerance, relative to the largest magnitude.

contains
   subroutine expect_capture(label, path, threshold)
   !< The picture `path` (a `test_capture`) checked as `label`, then removed.
   character(len=*), intent(in)           :: label     !< Label.
   character(len=*), intent(in)           :: path      !< PNG file.
   integer(int32),   intent(in), optional :: threshold !< Largest channel difference that passes (default 2).
   type(c_ptr)                            :: rgba      !< Decoded pixels.
   integer(c_int)                         :: w, h, st  !< Width, height [pixels], status.
   integer(int8), pointer                 :: px(:)     !< The pixels as bytes.
   integer(int32)                         :: u, ios    !< Unit, I/O status.
   character(len=16)                      :: keep      !< FIGURE_TEST_KEEP.

   st = img_read(path, rgba, w, h)
   if (st /= 0_c_int) then
      write(output_unit, '(4A)') 'figure_test_expect_plot: cannot read ', path, ': ', figure_last_error()
      error stop 'figure_test_expect_plot: a capture not read'
   endif
   call c_f_pointer(rgba, px, [4_int32 * int(w, int32) * int(h, int32)])
   call expect_picture(label, px, int(w, int32), int(h, int32), channels=4_int32, threshold=threshold)
   call img_free(rgba)
   call get_environment_variable('FIGURE_TEST_KEEP', keep)
   if (len_trim(keep) > 0) return
   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete', iostat=ios)
   endsubroutine expect_capture

   subroutine expect_close(label, values)
   !< Values checked as `label` within `CLOSE_RTOL` times the largest magnitude among them (at least 1).
   character(len=*), intent(in) :: label     !< Label.
   real(real64),     intent(in) :: values(:) !< Values.

   call expect(label, values, tol=CLOSE_RTOL * max(maxval(abs(values), mask=abs(values) <= huge(1.0_real64)), &
                                                   1.0_real64))
   endsubroutine expect_close
endmodule figure_test_expect_plot
