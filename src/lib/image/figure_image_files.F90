!< figure_image_files, PNG and JPEG files read and written on the Fortran path: SDL3 and stb_image, stb_image_write.
module figure_image_files
!< figure_image_files, PNG and JPEG files read and written on the Fortran path: SDL3 and stb_image, stb_image_write.
!<
!< The seam of `figure_texture` (`fig_read_image`, `tex%load`) and of figure_testing's pictures (szaghi/figure#15 §2,
!< G3): the same names, arguments, statuses and messages as v0.9.0's src/paths/imgui/image/ (native/figure_image.cpp's
!< `fig_image_read`, `fig_image_free`, `fig_image_write`), here in Fortran. The file is read whole with SDL_LoadFile
!< (UTF-8 names on every platform) and written with SDL_SaveFile, its format checked by its first bytes; the pixels are
!< decoded and encoded by the same leaves as the C++, stb_image (native/figure_stb_image.c) and stb_image_write
!< (native/figure_stb_image_write.c), C libraries of K1 compiled with figure_image.cpp's configuration, their own
!< static copies. Nothing is shared between calls: stb_image keeps its failure reason per thread and SDL its error,
!< the encoder's bytes go to a buffer of the call, so a task may decode or encode while the main thread does; every
!< procedure is `recursive` (ifx keeps a non-recursive procedure's locals in static memory, shared by the threads), and
!< none calls a function with a deferred-length result (gfortran keeps that length in a `static` variable of the
!< calling procedure, shared by the threads: figure_os_sdl's `os_c_text`): the C strings are fixed-length locals, the
!< format a code, SDL's error and stb_image's reason subroutines' allocatable arguments.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_funloc, c_funptr, c_int, c_loc, &
                                        c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int64
use figure_os_sdl, only : SDL_free, os_c_text, os_fail, os_sdl_error_text
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_OK

implicit none
private
public :: img_read, img_free, img_write

type :: image_bytes
   !< The encoder's output, grown as its pieces come (the context of `image_bytes_append`).
   character(kind=c_char), allocatable :: b(:)               !< Bytes (b(1:n) used).
   integer(int64)                      :: n = 0_int64        !< Bytes used.
   logical                             :: failed = .false.   !< An allocation failed.
endtype image_bytes

integer(int8), parameter :: PNG_SIGNATURE(8) = int([-119, 80, 78, 71, 13, 10, 26, 10], int8) !< 89 'PNG' 0D 0A 1A 0A.
integer(int8), parameter :: JPEG_SIGNATURE(3) = int([-1, -40, -1], int8)                     !< FF D8 FF.
integer,       parameter :: FORMAT_NONE = 0 !< Neither format (`signature`).
integer,       parameter :: FORMAT_PNG  = 1 !< A PNG.
integer,       parameter :: FORMAT_JPEG = 2 !< A JPEG.
character(len=4), parameter :: FORMAT_NAME(FORMAT_PNG:FORMAT_JPEG) = ['PNG ', 'JPEG'] !< Their names (trimmed).

interface
   ! ---- SDL: whole files ---------------------------------------------------------------------------------------------
   function SDL_LoadFile(file, datasize) result(data) bind(C, name='SDL_LoadFile')
   !< A whole file (SDL_free it); NULL on failure.
   import :: c_char, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in)  :: file(*)  !< File, NUL-terminated.
   integer(c_size_t),      intent(out) :: datasize !< Its size [bytes].
   type(c_ptr)                         :: data     !< Its bytes.
   endfunction SDL_LoadFile

   function SDL_SaveFile(file, data, datasize) result(ok) bind(C, name='SDL_SaveFile')
   !< Write a whole file.
   import :: c_bool, c_char, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: file(*)  !< File, NUL-terminated.
   character(kind=c_char), intent(in) :: data(*)  !< Bytes.
   integer(c_size_t),      value      :: datasize !< Their count.
   logical(c_bool)                    :: ok       !< Success.
   endfunction SDL_SaveFile

   ! ---- stb_image (native/figure_stb_image.c) ------------------------------------------------------------------------
   function fig_stbi_load(data, size, width, height, channels, desired) result(pixels) bind(C, name='fig_stbi_load')
   !< A PNG or JPEG in memory decoded to `desired` channels (stbi_load_from_memory): NULL if it cannot be decoded.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value       :: data     !< Its bytes.
   integer(c_int), value       :: size     !< Their count.
   integer(c_int), intent(out) :: width    !< Width [pixels].
   integer(c_int), intent(out) :: height   !< Height [pixels].
   integer(c_int), intent(out) :: channels !< The file's channels.
   integer(c_int), value       :: desired  !< Channels wanted (0: the file's).
   type(c_ptr)                 :: pixels   !< Pixels, rows from the top (fig_stbi_free them).
   endfunction fig_stbi_load

   function fig_stbi_failure_reason() result(reason) bind(C, name='fig_stbi_failure_reason')
   !< The calling thread's last failure reason of stb_image (static text), or NULL.
   import :: c_ptr
   implicit none
   type(c_ptr) :: reason !< Its text.
   endfunction fig_stbi_failure_reason

   subroutine fig_stbi_free(pixels) bind(C, name='fig_stbi_free')
   !< Release the pixels of fig_stbi_load.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: pixels !< Pixels.
   endsubroutine fig_stbi_free

   ! ---- stb_image_write (native/figure_stb_image_write.c) ------------------------------------------------------------
   function fig_stbiw_png(write, context, width, height, comp, pixels) result(ok) bind(C, name='fig_stbiw_png')
   !< stb_image_write's PNG of the pixels (rows of width * comp bytes), through `write`: 1, 0 on failure.
   import :: c_funptr, c_int, c_ptr
   implicit none
   type(c_funptr), value :: write   !< Writer.
   type(c_ptr),    value :: context !< Its context.
   integer(c_int), value :: width   !< Width [pixels].
   integer(c_int), value :: height  !< Height [pixels].
   integer(c_int), value :: comp    !< Channels.
   type(c_ptr),    value :: pixels  !< Pixels.
   integer(c_int)        :: ok      !< 1 encoded.
   endfunction fig_stbiw_png

   function fig_stbiw_jpg(write, context, width, height, comp, pixels, quality) result(ok) bind(C, name='fig_stbiw_jpg')
   !< stb_image_write's JPEG of the pixels, through `write`: 1, 0 on failure.
   import :: c_funptr, c_int, c_ptr
   implicit none
   type(c_funptr), value :: write   !< Writer.
   type(c_ptr),    value :: context !< Its context.
   integer(c_int), value :: width   !< Width [pixels].
   integer(c_int), value :: height  !< Height [pixels].
   integer(c_int), value :: comp    !< Channels.
   type(c_ptr),    value :: pixels  !< Pixels.
   integer(c_int), value :: quality !< Quality, 1 to 100.
   integer(c_int)        :: ok      !< 1 encoded.
   endfunction fig_stbiw_jpg
endinterface

contains
   recursive function img_read(path, rgba, width, height) result(status)
   !< A PNG or JPEG file decoded to RGBA pixels, rows of `width` pixels from the top row down (any thread): FIG_OK,
   !< FIG_ERR_FAILED (unreadable file, out of memory) or FIG_ERR_ARGUMENT (no name, another format, corrupt data), the
   !< message in the native layer's last error (fig_image_read's, word for word).
   character(len=*), intent(in)  :: path     !< File name (UTF-8).
   type(c_ptr),      intent(out) :: rgba     !< The decoder's pixels (NULL on a failure), released with `img_free`.
   integer(c_int),   intent(out) :: width    !< Width [pixels] (0 on a failure).
   integer(c_int),   intent(out) :: height   !< Height [pixels] (0 on a failure).
   integer(c_int)                :: status   !< Status: FIG_OK or FIG_ERR_*.
   type(c_ptr)                   :: data     !< The file's bytes (SDL's).
   integer(c_size_t)             :: n        !< Their count.
   character(kind=c_char, len=len(path) + 1) :: cpath !< The name, NUL-terminated.
   integer                       :: form     !< FORMAT_*.
   character(len=:), allocatable :: reason   !< stb_image's failure reason, or SDL's error.
   type(c_ptr)                   :: why      !< Its C string.
   type(c_ptr)                   :: pixels   !< Decoded pixels.
   integer(c_int)                :: w        !< Width [pixels].
   integer(c_int)                :: h        !< Height [pixels].
   integer(c_int)                :: channels !< The file's channels.

   rgba = c_null_ptr
   width = 0_c_int
   height = 0_c_int
   if (len(path) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'no file name')
      return
   endif
   n = 0_c_size_t
   cpath = path//c_null_char
   data = SDL_LoadFile(cpath, n)
   if (.not. c_associated(data)) then
      call os_sdl_error_text(reason)
      status = os_fail(FIG_ERR_FAILED, "'"//path//"' cannot be read: "//reason)
      return
   endif
   form = signature(data, n)
   if (form == FORMAT_NONE) then
      call SDL_free(data)
      status = os_fail(FIG_ERR_ARGUMENT, "'"//path//"' is not a PNG or JPEG file (the formats FIGURE reads)")
      return
   endif
   if (n > int(huge(0_c_int), c_size_t)) then
      call SDL_free(data)
      status = os_fail(FIG_ERR_ARGUMENT, "'"//path//"' is 2 GiB or more")
      return
   endif
   w = 0_c_int
   h = 0_c_int
   channels = 0_c_int
   pixels = fig_stbi_load(data, int(n, c_int), w, h, channels, 4_c_int)
   call SDL_free(data)
   if (.not. c_associated(pixels)) then
      why = fig_stbi_failure_reason()
      if (c_associated(why)) then
         call os_c_text(why, reason)
      else
         reason = 'unknown reason'
      endif
      if (reason == 'Out of memory') then
         status = os_fail(FIG_ERR_FAILED, "'"//path//"': out of memory")
      else
         status = os_fail(FIG_ERR_ARGUMENT, "'"//path//"' is a "//trim(FORMAT_NAME(form))// &
                          " file that cannot be decoded: "//reason)
      endif
      return
   endif
   rgba = pixels
   width = w
   height = h
   status = FIG_OK
   endfunction img_read

   recursive subroutine img_free(rgba)
   !< Release the pixels of `img_read`.
   type(c_ptr), intent(in) :: rgba !< The pixels.

   call fig_stbi_free(rgba)
   endsubroutine img_free

   recursive function img_write(path, pixels, channels, width, height, quality) result(status)
   !< Pixels written as a PNG (`quality` 0) or a JPEG (`quality` 1-100), rows of `width` pixels from the top (any
   !< thread): FIG_OK, FIG_ERR_ARGUMENT (no name, bad sizes) or FIG_ERR_FAILED (the encoder, out of memory, the file
   !< not written), the message in the native layer's last error (fig_image_write's, word for word).
   character(len=*), intent(in) :: path     !< File name (UTF-8).
   type(c_ptr),      intent(in) :: pixels   !< First byte of the pixels.
   integer(c_int),   intent(in) :: channels !< Bytes a pixel: 1 grey, 2 grey + alpha, 3 RGB, 4 RGBA.
   integer(c_int),   intent(in) :: width    !< Width [pixels].
   integer(c_int),   intent(in) :: height   !< Height [pixels].
   integer(c_int),   intent(in) :: quality  !< 0: PNG; 1-100: JPEG of that quality.
   integer(c_int)               :: status   !< Status: FIG_OK or FIG_ERR_*.
   type(image_bytes), target    :: out      !< The encoded file.
   integer(c_int)               :: ok       !< The encoder's outcome.
   character(kind=c_char, len=len(path) + 1) :: cpath !< The name, NUL-terminated.
   character(len=:), allocatable :: why     !< SDL's error.

   if (len(path) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'no file name')
      return
   endif
   if (channels < 1_c_int .or. channels > 4_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, '1 to 4 channels a pixel')
      return
   endif
   if (width <= 0_c_int .or. height <= 0_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'an image size must be positive')
      return
   endif
   if (quality < 0_c_int .or. quality > 100_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'a JPEG quality from 1 to 100 (0: PNG)')
      return
   endif
   if (int(width, int64) * int(channels, int64) > int(huge(0_c_int), int64)) then
      status = os_fail(FIG_ERR_ARGUMENT, 'a row of 2 GiB or more')
      return
   endif
   if (quality == 0_c_int) then
      ok = fig_stbiw_png(c_funloc(image_bytes_append), c_loc(out), width, height, channels, pixels)
   else
      ok = fig_stbiw_jpg(c_funloc(image_bytes_append), c_loc(out), width, height, channels, pixels, quality)
   endif
   if (out%failed) then
      status = os_fail(FIG_ERR_FAILED, "'"//path//"': out of memory")
      return
   endif
   if (ok == 0_c_int .or. out%n == 0_int64) then
      status = os_fail(FIG_ERR_FAILED, "'"//path//"': the encoder failed")
      return
   endif
   cpath = path//c_null_char
   if (.not. SDL_SaveFile(cpath, out%b, int(out%n, c_size_t))) then
      call os_sdl_error_text(why)
      status = os_fail(FIG_ERR_FAILED, "'"//path//"' cannot be written: "//why)
      return
   endif
   status = FIG_OK
   endfunction img_write

   ! ---- private ------------------------------------------------------------------------------------------------------
   recursive function signature(data, n) result(fmt)
   !< The format a file's first bytes announce: FORMAT_PNG, FORMAT_JPEG or FORMAT_NONE (neither).
   type(c_ptr),       intent(in)  :: data     !< The file's bytes.
   integer(c_size_t), intent(in)  :: n        !< Their count.
   integer                        :: fmt      !< Its format.
   integer(int8), pointer         :: bytes(:) !< The bytes.

   fmt = FORMAT_NONE
   if (n < 3_c_size_t) return
   call c_f_pointer(data, bytes, [min(n, 8_c_size_t)])
   if (n >= 8_c_size_t) then
      if (all(bytes(1:8) == PNG_SIGNATURE)) then
         fmt = FORMAT_PNG
         return
      endif
   endif
   if (all(bytes(1:3) == JPEG_SIGNATURE)) fmt = FORMAT_JPEG
   endfunction signature

   recursive subroutine image_bytes_append(context, data, size) bind(C)
   !< stb_image_write's writer: `size` bytes at `data` appended to the image_bytes at `context` (grown by doubling).
   type(c_ptr),    value                :: context  !< The image_bytes.
   type(c_ptr),    value                :: data     !< Bytes.
   integer(c_int), value                :: size     !< Their count.
   type(image_bytes), pointer           :: out      !< The image_bytes.
   character(kind=c_char), pointer      :: piece(:) !< The bytes.
   character(kind=c_char), allocatable  :: grown(:) !< A larger buffer.
   integer(int64)                       :: need     !< Bytes needed.
   integer(int64)                       :: cap      !< Its capacity [bytes].
   integer                              :: ierr     !< Allocation status.

   call c_f_pointer(context, out)
   if (out%failed .or. size <= 0_c_int) return
   call c_f_pointer(data, piece, [int(size, int64)])
   need = out%n + int(size, int64)
   cap = 0_int64
   if (allocated(out%b)) cap = int(ubound(out%b, 1), int64)
   if (need > cap) then
      allocate(grown(max(need, 2_int64 * cap, 4096_int64)), stat=ierr)
      if (ierr /= 0) then
         out%failed = .true.
         return
      endif
      if (out%n > 0_int64) grown(1:out%n) = out%b(1:out%n)
      call move_alloc(grown, out%b)
   endif
   out%b(out%n + 1_int64:need) = piece
   out%n = need
   endsubroutine image_bytes_append
endmodule figure_image_files
