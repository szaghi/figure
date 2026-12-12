!< figure_hub_pictures, the Fortran loop's pictures: save_image's and test_capture's requests, written from a frame.
module figure_hub_pictures
!< figure_hub_pictures, the Fortran loop's pictures: save_image's and test_capture's requests, written from a frame.
!<
!< szaghi/figure#15 G3, H5 and H6 (S0). Path-only, below the seam `figure_hub_loop` (which gives `loop_save_image`,
!< `loop_image_result` and `loop_test_capture` to src/lib), so that every mode's end of a frame writes the pictures
!< through it: headless and remote from the CPU renderer's picture (figure_hub_loop's `cpu_pictures`), a window from
!< the GPU's pixels read back (figure_hub_window). native/figure_native.cpp's `img` (`image_request_t`),
!< `test_capture_path`, `fig_save_image`, `fig_image_result`, `fig_test_capture`, `pictures_write` and `image_write`,
!< with their arguments, statuses and messages:
!<
!< - the requests (`pic_save_image`, `pic_image_result`, `pic_test_capture`), and whether one waits for this frame
!<   (`pic_due`; the capture's own frame is figure_hub_capture's `capture_due`);
!< - the frame's picture: a grow-only buffer kept between frames (`pic_buffer`: RGB, rows from the top, 3 bytes a
!<   pixel; no allocation once it is as large as the frame), which the caller fills, then the pictures asked for
!<   written from it (`pic_write`: save_image's rectangle, scaled by the frame buffer's pixels per pixel, as a PNG;
!<   test_capture's whole frame as a PNG, its failure on standard error);
!< - `pic_reset`, the session's end (`img = image_request_t{}`, `test_capture_path.clear()`; the buffer kept).
!<
!< The callers check that the Fortran loop runs (`hub_loop_active`). Main thread only; every procedure is `recursive`.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_loc, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int64
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_hub_capture, only : capture_stderr
use figure_hub_leaves, only : hub_error_get
use figure_hub_state, only : hub_frames_at_least, hub_in_frame
use figure_image_files, only : img_write
use figure_os_sdl, only : os_fail

implicit none
private
public :: pic_save_image, pic_image_result, pic_test_capture, pic_due, pic_buffer, pic_write, pic_reset

interface
   function c_remove(path) result(r) bind(C, name='remove')
   !< C's remove.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File, NUL-terminated.
   integer(c_int)                     :: r       !< 0 removed.
   endfunction c_remove
endinterface

! save_image's request (`img`), test_capture's file, the frame's picture (kept between frames)
character(len=:), allocatable,      save :: img_path
character(len=:), allocatable,      save :: img_error
real(c_float),                      save :: img_x0 = 0.0_c_float, img_y0 = 0.0_c_float
real(c_float),                      save :: img_x1 = 0.0_c_float, img_y1 = 0.0_c_float
integer(c_int),                     save :: img_state = 0_c_int !< 0 none, 1 pending, 2 written, 3 failed.
character(len=:), allocatable,      save :: test_capture_path
integer(int8), allocatable, target, save :: rgb(:)              !< The frame's picture (rgb(1:nrgb)).
integer(int64),                     save :: nrgb = 0_int64      !< Its bytes, as `pic_buffer` last gave them.

contains
   recursive function pic_save_image(path, x0, y0, x1, y1) result(status)
   !< `fig_save_image`: a rectangle of the frame [pixels] as a PNG, written when this frame is rendered.
   character(len=*), intent(in) :: path   !< File.
   real(c_double),   intent(in) :: x0, y0 !< Top left.
   real(c_double),   intent(in) :: x1, y1 !< Bottom right.
   integer(c_int)               :: status !< Status.

   if (len(path) <= 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'save_image: no file name')
      return
   endif
   if (.not. (x1 > x0) .or. .not. (y1 > y0)) then
      status = os_fail(FIG_ERR_ARGUMENT, 'save_image: an empty rectangle')
      return
   endif
   img_path = path
   img_error = ''
   img_x0 = real(x0, c_float)
   img_y0 = real(y0, c_float)
   img_x1 = real(x1, c_float)
   img_y1 = real(y1, c_float)
   img_state = 1_c_int
   call hub_frames_at_least(2_c_int) ! the frame that renders it, even in lazy mode
   status = FIG_OK
   endfunction pic_save_image

   recursive function pic_image_result(buf, state, path_len) result(status)
   !< `fig_image_result`: save_image's outcome, once: state 2 written, 3 failed (its message), 0 none yet; the path
   !< into `buf` (what fits), its length.
   character(len=*), intent(inout) :: buf      !< Path.
   integer(c_int),   intent(out)   :: state    !< 0, 2, 3.
   integer(c_int),   intent(out)   :: path_len !< The path's length.
   integer(c_int)                  :: status   !< Status.
   integer(c_int)                  :: s        !< The state reported.
   integer                         :: n        !< Copied.
   character(len=:), allocatable   :: err      !< Its message.

   state = 0_c_int
   path_len = 0_c_int
   status = FIG_OK
   if (img_state < 2_c_int) return ! none, or not rendered yet
   state = img_state
   path_len = int(len(img_path), c_int)
   n = min(len(img_path), len(buf))
   if (n > 0) buf(1:n) = img_path(1:n)
   s = img_state
   err = img_error
   img_state = 0_c_int
   img_path = ''
   img_error = ''
   if (s == 3_c_int) status = os_fail(FIG_ERR_FAILED, err)
   endfunction pic_image_result

   recursive function pic_test_capture(path) result(status)
   !< `fig_test_capture`: the whole frame as a PNG, written when this frame is rendered (a file of an earlier run
   !< removed at once).
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.
   integer(c_int)               :: r      !< remove's.

   if (.not. hub_in_frame()) then
      status = os_fail(FIG_ERR_STATE, 'test_capture: no frame open (call it between next_frame calls)')
      return
   endif
   if (len(path) <= 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_capture: no file name')
      return
   endif
   test_capture_path = path
   r = c_remove(path//c_null_char) ! a picture of an earlier run is never compared for this one
   call hub_frames_at_least(2_c_int)
   status = FIG_OK
   endfunction pic_test_capture

   recursive function pic_due() result(yes)
   !< A picture is asked for this frame: save_image's (pending) or test_capture's (`img.state == 1 ||
   !< !test_capture_path.empty()`).
   logical :: yes !< Asked.

   yes = img_state == 1_c_int .or. pending_test_capture()
   endfunction pic_due

   recursive subroutine pic_buffer(n, buf)
   !< The frame's picture, `n` bytes (3 a pixel, RGB, rows from the top), for the caller to fill: a grow-only buffer
   !< kept between frames (its contents are the last frame's; no allocation once it is as large). `buf` points into
   !< it until the next call; `pic_write` writes the pictures from its first `n` bytes.
   integer(int64),                          intent(in)  :: n   !< Bytes.
   integer(int8), pointer, contiguous,      intent(out) :: buf(:) !< The buffer, `n` bytes.

   if (.not. allocated(rgb)) allocate(rgb(max(n, 1_int64)))
   if (size(rgb, kind=int64) < n) then
      deallocate(rgb)
      allocate(rgb(n))
   endif
   nrgb = max(n, 0_int64)
   buf => rgb(1:nrgb)
   endsubroutine pic_buffer

   recursive subroutine pic_write(sx, sy, fw, fh)
   !< `pictures_write`: the pictures asked for in this frame (save_image, test_capture), from the picture of
   !< `pic_buffer` (`fw` x `fh` frame buffer pixels).
   real(c_float),  intent(in)    :: sx, sy !< Frame buffer pixels per pixel.
   integer(c_int), intent(in)    :: fw, fh !< The picture [pixels].
   character(len=:), allocatable :: p      !< test_capture's file.
   character(len=:), allocatable :: msg    !< A failure.
   type(c_ptr)                   :: px     !< The picture's first byte.

   px = c_null_ptr
   if (nrgb > 0_int64) px = c_loc(rgb(1))
   if (img_state == 1_c_int) call image_write(sx, sy, fw, fh)
   if (pending_test_capture()) then
      p = test_capture_path
      test_capture_path = ''
      if (img_write(p, px, 3_c_int, fw, fh, 0_c_int) /= FIG_OK) then
         call hub_error_get(msg)
         call capture_stderr('figure test_capture: '//msg//achar(10))
      endif
   endif
   endsubroutine pic_write

   recursive subroutine pic_reset()
   !< The session's end: no request (the buffer kept for the next session).

   img_state = 0_c_int
   img_path = ''
   img_error = ''
   test_capture_path = ''
   endsubroutine pic_reset

   ! ---- private --------------------------------------------------------------------------------------------------------
   recursive subroutine image_write(sx, sy, fw, fh)
   !< `image_write`: save_image's rectangle of the picture written as a PNG.
   real(c_float),  intent(in)         :: sx, sy !< Frame buffer pixels per pixel.
   integer(c_int), intent(in)         :: fw, fh !< The picture [pixels].
   integer(c_int)                     :: x0, x1, y0, y1, w, h !< The rectangle [frame buffer pixels].
   integer(int8), allocatable, target :: part(:) !< Its pixels.
   integer(int64)                     :: row    !< Bytes a row.
   integer(int64)                     :: y      !< Row.
   integer(int64)                     :: src    !< Its first byte in the picture.
   character(len=:), allocatable      :: msg    !< A failure.

   x0 = max(0_c_int, int(img_x0 * sx, c_int))
   x1 = min(fw, int(img_x1 * sx + 0.5_c_float, c_int))
   y0 = max(0_c_int, int(img_y0 * sy, c_int))
   y1 = min(fh, int(img_y1 * sy + 0.5_c_float, c_int))
   w = x1 - x0
   h = y1 - y0
   if (w <= 0_c_int .or. h <= 0_c_int) then
      img_state = 3_c_int
      img_error = 'save_image: the rectangle is outside the window'
      return
   endif
   row = 3_int64 * int(w, int64)
   allocate(part(row * int(h, int64)))
   do y = 0_int64, int(h, int64) - 1_int64
      src = (int(y0, int64) + y) * int(fw, int64) * 3_int64 + 3_int64 * int(x0, int64)
      part(y * row + 1_int64:(y + 1_int64) * row) = rgb(src + 1_int64:src + row)
   enddo
   if (img_write(img_path, c_loc(part), 3_c_int, w, h, 0_c_int) == FIG_OK) then
      img_state = 2_c_int
   else
      img_state = 3_c_int
      call hub_error_get(msg)
      img_error = 'save_image: '//msg
   endif
   endsubroutine image_write

   recursive function pending_test_capture() result(yes)
   !< test_capture asked for a picture of this frame.
   logical :: yes !< Asked.

   yes = .false.
   if (allocated(test_capture_path)) yes = len(test_capture_path) > 0
   endfunction pending_test_capture
endmodule figure_hub_pictures
