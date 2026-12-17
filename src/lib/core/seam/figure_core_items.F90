!< figure_core_items, the core's records of items for the tests and the drag and drop of text payloads.
module figure_core_items
!< figure_core_items, the core's records of items for the tests and the drag and drop of text payloads.
!<
!< szaghi/figure#15 G3 H9 (K11), implementation B (the same names and interface as implementation A,
!< v0.9.0's src/paths/imgui/core/figure_core_items.F90), over the Fortran core and the seam's context (figure_core_state's
!< `cs_ctx`): what src/lib's figure_imgui and figure_testing ask of the core beyond figure_core_loop's
!< `core_items_record` and `core_item_find`, with the native entries' statuses and messages (set as the calling
!< thread's last error on a failure, figure_hub_error):
!<
!< - the items of the last frame (figure_ui_items, native/figure_items.cpp's port): the last item marked as having a
!<   tooltip (`core_items_tooltip`: `ui_items_tooltip_last`), the text an item shows (`core_item_value`:
!<   `ui_item_value`), the id conflicts and unnamed items (`core_items_list`: `ui_items_list`);
!< - drag and drop of a text payload under a type (figure_ui_widgets_figure's port of native/figure_dnd.cpp over
!<   figure_ui_dragdrop: `core_dnd_source`, `core_dnd_target`, `core_dnd_payload`, `core_dnd_dragging`): the type
!<   checked, the payload kept until it is read, a preview text under the pointer.
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : int32
use figure_core_state, only : cs_ctx
use figure_hub_error, only : hub_last_error_set
use figure_status, only : FIG_ERR_STATE, FIG_OK
use figure_ui_items, only : ui_item_value, ui_items_list, ui_items_tooltip_last
use figure_ui_widgets_figure, only : ui_fig_dnd_dragging, ui_fig_dnd_payload, ui_fig_dnd_source, ui_fig_dnd_target, &
                                     ui_fig_dnd_type_error

implicit none
private
public :: core_items_tooltip, core_item_value, core_items_list
public :: core_dnd_source, core_dnd_target, core_dnd_payload, core_dnd_dragging

contains
   ! ---- the items of the last frame ----------------------------------------------------------------------------------
   recursive subroutine core_items_tooltip()
   !< The last item has a tooltip (the record of the unnamed items), hovered or not.

   if (.not. allocated(cs_ctx)) return
   call ui_items_tooltip_last(cs_ctx)
   endsubroutine core_items_tooltip

   recursive function core_item_value(path, text, equal, buf, n) result(status)
   !< The text the item `path` names showed in the last frame, its label taken out, its first `len(buf)` bytes in
   !< `buf` (`n` its whole length); `equal` 1 when it is `text`. Recording is turned on if it was off.
   character(len=*), intent(in)  :: path   !< Path.
   character(len=*), intent(in)  :: text   !< The text expected.
   integer(int32),   intent(out) :: equal  !< 1: `text` is shown.
   character(len=*), intent(out) :: buf    !< The text shown.
   integer(int32),   intent(out) :: n      !< Its length [bytes].
   integer(int32)                :: status !< Status.
   character(len=:), allocatable :: shown  !< The text shown.
   character(len=:), allocatable :: err    !< The message.
   logical                       :: eq     !< Shown.

   equal = 0_int32
   n = 0_int32
   if (.not. allocated(cs_ctx)) then
      status = FIG_ERR_STATE
      call hub_last_error_set('figure is not initialized')
      return
   endif
   status = ui_item_value(cs_ctx, path, text, eq, shown, err)
   if (status /= FIG_OK) then
      call hub_last_error_set(err)
      return
   endif
   if (eq) equal = 1_int32
   call copy_out(shown, buf, n)
   endfunction core_item_value

   recursive function core_items_list(what, index, buf, n, count) result(status)
   !< The id conflicts (`what` 1) or the unnamed items (2) of the last frame: `index` 0 lists them (`count`), from 1
   !< reads the path of one into `buf` (`n` its whole length).
   integer(int32),   intent(in)  :: what   !< 1 conflicts, 2 unnamed.
   integer(int32),   intent(in)  :: index  !< 0: list them; from 1: one of them.
   character(len=*), intent(out) :: buf    !< Its path.
   integer(int32),   intent(out) :: n      !< Its length [bytes].
   integer(int32),   intent(out) :: count  !< How many.
   integer(int32)                :: status !< Status.
   character(len=:), allocatable :: path   !< The path read.

   n = 0_int32
   count = 0_int32
   status = FIG_OK
   if (.not. allocated(cs_ctx)) return
   call ui_items_list(cs_ctx, what, index, path, count)
   if (index >= 1_int32 .and. index <= count) call copy_out(path, buf, n)
   endfunction core_items_list

   ! ---- drag and drop ------------------------------------------------------------------------------------------------
   recursive function core_dnd_source(type, payload, dragging, preview) result(status)
   !< The last item as a drag source of the text `payload` under `type`, shown under the pointer as `preview` (absent:
   !< the payload); `dragging` while it is dragged.
   character(len=*), intent(in)           :: type     !< Type of the payload.
   character(len=*), intent(in)           :: payload  !< Payload.
   logical,          intent(out)          :: dragging !< Dragged this frame.
   character(len=*), intent(in), optional :: preview  !< Text under the pointer.
   integer(int32)                         :: status   !< Status.

   status = ui_fig_dnd_source(cs_ctx, type, payload, dragging, preview)
   if (status /= FIG_OK) call hub_last_error_set(ui_fig_dnd_type_error(type, 'ig_drag_source'))
   endfunction core_dnd_source

   recursive function core_dnd_target(type, n) result(status)
   !< The last item as a drop target of payloads of `type`: `n` the length of a payload delivered this frame (read it
   !< with `core_dnd_payload`), -1 when none is.
   character(len=*), intent(in)  :: type   !< Type accepted.
   integer(int32),   intent(out) :: n      !< Payload length, -1 when nothing is delivered.
   integer(int32)                :: status !< Status.

   status = ui_fig_dnd_target(cs_ctx, type, n)
   if (status /= FIG_OK) call hub_last_error_set(ui_fig_dnd_type_error(type, 'ig_drop_target'))
   endfunction core_dnd_target

   recursive subroutine core_dnd_payload(payload)
   !< The payload delivered last, `len(payload)` bytes of it, copied into `payload`, and forgotten.
   character(len=*), intent(inout) :: payload !< Payload.

   call ui_fig_dnd_payload(payload)
   endsubroutine core_dnd_payload

   recursive function core_dnd_dragging(type) result(dragging)
   !< A payload of `type` is being dragged (anywhere).
   character(len=*), intent(in) :: type     !< Type.
   logical                      :: dragging !< Dragged.

   dragging = ui_fig_dnd_dragging(cs_ctx, type)
   endfunction core_dnd_dragging

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive subroutine copy_out(s, buf, n)
   !< The native layer's `copy_out`: `n` the whole length of `s`, its first `len(buf)` bytes into `buf`.
   character(len=*), intent(in)  :: s   !< Text.
   character(len=*), intent(out) :: buf !< Buffer.
   integer(int32),   intent(out) :: n   !< Its length [bytes].
   integer(int32)                :: k   !< Byte.

   n = len(s, kind=int32)
   do k = 1_int32, min(n, len(buf, kind=int32))
      buf(k:k) = s(k:k)
   enddo
   endsubroutine copy_out
endmodule figure_core_items
