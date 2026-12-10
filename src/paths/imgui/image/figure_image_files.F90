!< figure_image_files, PNG and JPEG files read and written on the current path: native/figure_image.cpp.
module figure_image_files
!< figure_image_files, PNG and JPEG files read and written on the current path: native/figure_image.cpp.
!<
!< The seam of `figure_texture` (`fig_read_image`, `tex%load`) and of figure_testing's pictures (szaghi/figure#15 §2,
!< G3): the same names on both paths. Here they are the native layer's C++ (`fig_image_read`, `fig_image_free`,
!< `fig_image_write` of figure_c_native), with the file name as a Fortran string; src/paths/fortran/image/ implements
!< them in Fortran over SDL3's C API and stb_image, stb_image_write (C, K1).
use, intrinsic :: iso_c_binding, only : c_int, c_ptr
use figure_c_native, only : fig_image_free, fig_image_read, fig_image_write

implicit none
private
public :: img_read, img_free, img_write

contains
   recursive function img_read(path, rgba, width, height) result(status)
   !< A PNG or JPEG file decoded to RGBA pixels, rows of `width` pixels from the top row down (`fig_image_read`; any
   !< thread): FIG_OK, FIG_ERR_FAILED (unreadable file, out of memory) or FIG_ERR_ARGUMENT (no name, another format,
   !< corrupt data), the message in the native layer's last error.
   character(len=*), intent(in)  :: path   !< File name (UTF-8).
   type(c_ptr),      intent(out) :: rgba   !< The decoder's pixels (NULL on a failure), released with `img_free`.
   integer(c_int),   intent(out) :: width  !< Width [pixels] (0 on a failure).
   integer(c_int),   intent(out) :: height !< Height [pixels] (0 on a failure).
   integer(c_int)                :: status !< Status: FIG_OK or FIG_ERR_*.

   status = fig_image_read(path, len(path, c_int), rgba, width, height)
   endfunction img_read

   recursive subroutine img_free(rgba)
   !< Release the pixels of `img_read` (`fig_image_free`).
   type(c_ptr), intent(in) :: rgba !< The pixels.

   call fig_image_free(rgba)
   endsubroutine img_free

   recursive function img_write(path, pixels, channels, width, height, quality) result(status)
   !< Pixels written as a PNG (`quality` 0) or a JPEG (`quality` 1-100), rows of `width` pixels from the top
   !< (`fig_image_write`; any thread): FIG_OK, FIG_ERR_ARGUMENT (no name, bad sizes) or FIG_ERR_FAILED.
   character(len=*), intent(in) :: path     !< File name (UTF-8).
   type(c_ptr),      intent(in) :: pixels   !< First byte of the pixels.
   integer(c_int),   intent(in) :: channels !< Bytes a pixel: 1 grey, 2 grey + alpha, 3 RGB, 4 RGBA.
   integer(c_int),   intent(in) :: width    !< Width [pixels].
   integer(c_int),   intent(in) :: height   !< Height [pixels].
   integer(c_int),   intent(in) :: quality  !< 0: PNG; 1-100: JPEG of that quality.
   integer(c_int)               :: status   !< Status: FIG_OK or FIG_ERR_*.

   status = fig_image_write(path, len(path, c_int), pixels, channels, width, height, quality)
   endfunction img_write
endmodule figure_image_files
