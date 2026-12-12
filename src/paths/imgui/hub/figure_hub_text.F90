!< figure_hub_text, the hub's text buffers on the current path: the native layer's C++ (`fig_text_*`).
module figure_hub_text
!< figure_hub_text, the hub's text buffers on the current path: the native layer's C++ (`fig_text_*`).
!<
!< The seam of the hub's text buffers (szaghi/figure#15 G3, the hub map's H4): the same names on both paths. Here they
!< are native/figure_native.cpp's text buffers (`fig_text_set`, `fig_text_get`, `fig_text_length`, `fig_text_release`)
!< and their multi-line field (`fig_widget_input_text_multiline`). src/paths/fortran/hub/figure_hub_text.F90 keeps the
!< texts in Fortran, the field drawn by figure_core_widgets' `core_input_text_multiline_owned`.
!<
!< A text buffer is an integer handle: 0 (or a handle released, or never given) is none, and a set or a field draws a
!< new, empty one first, its handle returned. Handles are never reused. Texts end at a NUL byte; CRLF is set as LF.
!< Every procedure may be called from any thread (tasks set and read texts) except `text_input_multiline`, which draws.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int64, real64
use figure_c_native, only : fig_widget_input_text_multiline

implicit none
private
public :: text_set, text_get, text_length, text_release, text_input_multiline

interface
   ! the hub's text buffers: current-path-only C entries (the Fortran path's are figure_hub_text's own)
   function fig_text_set(id, text, length) result(status) bind(C, name='fig_text_set')
   !< Set the text of a text buffer, CRLF turned into LF; `id` 0 (or unknown): a new buffer, its handle returned.
   import :: c_char, c_int, c_long_long
   implicit none
   integer(c_int),         intent(inout) :: id      !< Handle (0: new).
   character(kind=c_char), intent(in)    :: text(*) !< Text (not NUL-terminated).
   integer(c_long_long),   value         :: length  !< Its length [bytes].
   integer(c_int)                        :: status  !< Status: FIG_OK or FIG_ERR_*.
   endfunction fig_text_set

   function fig_text_get(id, buf, cap) result(length) bind(C, name='fig_text_get')
   !< Copy at most `cap` bytes of a text buffer's text; its whole length (an unknown handle: 0).
   import :: c_char, c_int, c_long_long
   implicit none
   integer(c_int),         value       :: id     !< Handle.
   character(kind=c_char), intent(out) :: buf(*) !< Buffer.
   integer(c_long_long),   value       :: cap    !< Its size [bytes].
   integer(c_long_long)                :: length !< The text's length [bytes].
   endfunction fig_text_get

   function fig_text_length(id) result(length) bind(C, name='fig_text_length')
   !< The length of a text buffer's text (an unknown handle: 0).
   import :: c_int, c_long_long
   implicit none
   integer(c_int), value :: id     !< Handle.
   integer(c_long_long)  :: length !< Length [bytes].
   endfunction fig_text_length

   subroutine fig_text_release(id) bind(C, name='fig_text_release')
   !< Forget a text buffer (an unknown handle: nothing).
   import :: c_int
   implicit none
   integer(c_int), value :: id !< Handle.
   endsubroutine fig_text_release
endinterface

contains
   recursive function text_set(id, text) result(status)
   !< The text of buffer `id` replaced by `text` (CRLF as LF, up to a NUL); `id` 0 or unknown: a new buffer, its handle
   !< returned. Status `FIG_ERR_ARGUMENT` for a text of 2 GiB or more (the buffer then exists, empty or as it was).
   integer(c_int),   intent(inout) :: id     !< Handle (0: a new buffer).
   character(len=*), intent(in)    :: text   !< Text.
   integer(c_int)                  :: status !< FIG_OK or FIG_ERR_*.

   status = fig_text_set(id, text, len(text, c_long_long))
   endfunction text_set

   recursive subroutine text_get(id, text)
   !< A copy of the text of buffer `id` ('' for an unknown handle). A subroutine, not a function: gfortran keeps the
   !< length of a deferred-length function result in static storage, which threads calling at once would share.
   integer(c_int),                intent(in)  :: id   !< Handle.
   character(len=:), allocatable, intent(out) :: text !< The text.
   integer(c_long_long)                       :: n    !< Bytes asked.
   integer(c_long_long)                       :: got  !< The text's length when copied.

   n = fig_text_length(id)
   do ! the text may change between the two calls (a task's set): copy again while it is longer than asked
      allocate(character(len=n) :: text)
      got = fig_text_get(id, text, n)
      if (got <= n) exit
      deallocate(text)
      n = got
   enddo
   if (got < n) text = text(1:got)
   endsubroutine text_get

   recursive function text_length(id) result(length)
   !< The length of the text of buffer `id` [bytes] (0 for an unknown handle).
   integer(c_int), intent(in) :: id     !< Handle.
   integer(int64)             :: length !< Length [bytes].

   length = int(fig_text_length(id), int64)
   endfunction text_length

   recursive subroutine text_release(id)
   !< Buffer `id` forgotten (an unknown handle: nothing).
   integer(c_int), intent(in) :: id !< Handle.

   call fig_text_release(id)
   endsubroutine text_release

   recursive function text_input_multiline(id, label, width, height, flags) result(edited)
   !< A multi-line text field over buffer `id` (0, or unknown: a new, empty one, its handle returned), growing as the
   !< text grows; a text set since it was drawn last reloaded while it is edited, its selection and undo kept. `width`,
   !< `height` [pixels] (0 the defaults). True when the user edited it this frame; false, `id` unchanged, without a
   !< Dear ImGui context.
   integer(c_int),   intent(inout) :: id     !< Handle.
   character(len=*), intent(in)    :: label  !< Label.
   real(real64),     intent(in)    :: width  !< Width.
   real(real64),     intent(in)    :: height !< Height.
   integer(c_int),   intent(in)    :: flags  !< ImGuiInputTextFlags.
   logical                         :: edited !< Edited this frame.

   edited = fig_widget_input_text_multiline(id, label, len(label, c_int), real(width, c_double), &
                                            real(height, c_double), flags) == 1_c_int
   endfunction text_input_multiline
endmodule figure_hub_text
