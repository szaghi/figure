!< figure_core_items, the core's records of items for the tests and the drag and drop of text payloads.
module figure_core_items
!< figure_core_items, the core's records of items for the tests and the drag and drop of text payloads.
!<
!< szaghi/figure#15 G3 H9 (K11), implementation A (over Dear ImGui, through the native layer's entries of
!< native/figure_items.cpp and native/figure_dnd.cpp, with no behaviour of its own): what src/lib's figure_imgui and
!< figure_testing ask of the core beyond figure_core_loop's `core_items_record` and `core_item_find`, each procedure the
!< one native call src/lib made before, with the same arguments:
!<
!< - the items of the last frame: the last item marked as having a tooltip (`core_items_tooltip`), the text an item
!<   shows (`core_item_value`), the id conflicts and unnamed items (`core_items_list`);
!< - drag and drop of a text payload under a type (`core_dnd_source`, `core_dnd_target`, `core_dnd_payload`,
!<   `core_dnd_dragging`): the type checked, the payload kept until it is read, a preview text under the pointer.
!<
!< Statuses are the native layer's (`FIG_OK`, `FIG_ERR_*`). Kept beside figure_core (one module per subject, as
!< figure_core_scope): implementation B of the core provides the same names (fortran/core/seam/figure_core_items.F90)
!< when the Fortran path moves to it.
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : int32
use figure_c_native, only : fig_dnd_dragging, fig_dnd_payload, fig_dnd_source, fig_dnd_target, fig_item_value, &
                            fig_items_list, fig_items_tooltip

implicit none
private
public :: core_items_tooltip, core_item_value, core_items_list
public :: core_dnd_source, core_dnd_target, core_dnd_payload, core_dnd_dragging

contains
   ! ---- the items of the last frame ----------------------------------------------------------------------------------
   recursive subroutine core_items_tooltip()
   !< The last item has a tooltip (the record of the unnamed items), hovered or not.

   call fig_items_tooltip()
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
   integer(c_int)                :: e      !< C copy of `equal`.
   integer(c_int)                :: m      !< C copy of `n`.

   e = 0_c_int
   m = 0_c_int
   status = int(fig_item_value(path, len(path, c_int), text, len(text, c_int), e, buf, len(buf, c_int), m), int32)
   equal = int(e, int32)
   n = int(m, int32)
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
   integer(c_int)                :: m      !< C copy of `n`.
   integer(c_int)                :: c      !< C copy of `count`.

   m = 0_c_int
   c = 0_c_int
   status = int(fig_items_list(int(what, c_int), int(index, c_int), buf, len(buf, c_int), m, c), int32)
   n = int(m, int32)
   count = int(c, int32)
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
   integer(c_int)                         :: d        !< 1 while dragged.

   d = 0_c_int
   if (present(preview)) then
      status = int(fig_dnd_source(type, len(type, c_int), payload, len(payload, c_int), preview, len(preview, c_int), &
                                  d), int32)
   else
      status = int(fig_dnd_source(type, len(type, c_int), payload, len(payload, c_int), '', -1_c_int, d), int32)
   endif
   dragging = d /= 0_c_int
   endfunction core_dnd_source

   recursive function core_dnd_target(type, n) result(status)
   !< The last item as a drop target of payloads of `type`: `n` the length of a payload delivered this frame (read it
   !< with `core_dnd_payload`), -1 when none is.
   character(len=*), intent(in)  :: type   !< Type accepted.
   integer(int32),   intent(out) :: n      !< Payload length, -1 when nothing is delivered.
   integer(int32)                :: status !< Status.
   integer(c_int)                :: m      !< C copy of `n`.

   m = -1_c_int
   status = int(fig_dnd_target(type, len(type, c_int), m), int32)
   n = int(m, int32)
   endfunction core_dnd_target

   recursive subroutine core_dnd_payload(payload)
   !< The payload delivered last, `len(payload)` bytes of it, copied into `payload`, and forgotten.
   character(len=*), intent(inout) :: payload !< Payload.

   call fig_dnd_payload(payload, len(payload, c_int))
   endsubroutine core_dnd_payload

   recursive function core_dnd_dragging(type) result(dragging)
   !< A payload of `type` is being dragged (anywhere).
   character(len=*), intent(in) :: type     !< Type.
   logical                      :: dragging !< Dragged.

   dragging = fig_dnd_dragging(type, len(type, c_int)) /= 0_c_int
   endfunction core_dnd_dragging
endmodule figure_core_items
