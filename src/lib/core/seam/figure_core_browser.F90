!< figure_core_browser, implementation B of the seam of FIGURE's file browser: tables, a closable modal, a text field.
module figure_core_browser
!< figure_core_browser, implementation B of the seam of FIGURE's file browser: tables, a closable modal, a text field.
!<
!< szaghi/figure#15 G3 H9: the same module name and public interface as implementation A
!< (v0.9.0's src/paths/core_a/figure_core_browser.F90, the file browser's tables, closable modal, tooltip and text field), each
!< procedure Dear ImGui's call of A as implementation B's procedure of the same name over the seam's context
!< (figure_core_state's `cs_ctx`): figure_ui_table's tables and headers, figure_ui_window's `ui_set_item_tooltip` and
!< `ui_set_next_window_size`, figure_ui_popup's `ui_begin_popup_modal`, figure_ui_widgets_text's
!< `ui_input_text_with_hint_resizable`. A column's header copies the column's name out of the table into a fixed buffer
!< (no allocation, no alias of the context). The text field grows its text itself (B's resizable text: the buffer `tb`
!< of A's resize callback is not used); Tab's completion is B's completion callback over the field's text.
use, intrinsic :: iso_c_binding, only : c_char, c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiInputTextFlags_CallbackCompletion
use figure_core_state, only : cs_ctx
use figure_ui_context, only : ui_current_table
use figure_ui_popup, only : ui_begin_popup_modal
use figure_ui_table, only : ui_begin_table, ui_table_header, ui_table_next_row, ui_table_set_column_index, &
                            ui_table_setup_column, ui_table_setup_scroll_freeze
use figure_ui_widgets_text, only : ui_callback_delete_chars, ui_callback_insert_chars, ui_input_text_callback_data, &
                                   ui_input_text_with_hint_resizable
use figure_ui_window, only : ui_set_item_tooltip, ui_set_next_window_size

implicit none
private
public :: core_text_buf, core_complete_fn
public :: cb_begin_table, cb_table_setup_scroll_freeze, cb_table_setup_column, cb_table_next_row
public :: cb_table_set_column_index, cb_table_column_header
public :: cb_item_tooltip, cb_begin_popup_modal_closable, cb_set_next_window_size, cb_input_text_hint

type :: core_text_buf
   !< A text field's buffer, kept by its owner between frames (grown by the field as the text grows).
   character(kind=c_char), allocatable :: b(:) !< Bytes, the text NUL-terminated.
endtype core_text_buf

abstract interface
   recursive subroutine core_complete_fn(text, done)
   !< A text field's Tab completion: the text completed (`text` itself when there is nothing to complete).
   implicit none
   character(len=*),              intent(in)  :: text !< The field's text.
   character(len=:), allocatable, intent(out) :: done !< Completed.
   endsubroutine core_complete_fn
endinterface

integer, parameter :: NAME_LEN = 256 !< A column's name, at most (longer: cut).

procedure(core_complete_fn), pointer, save :: completer => null() !< The text field's completion, while it is drawn.

contains
   ! ---- tables --------------------------------------------------------------------------------------------------------
   recursive function cb_begin_table(id, columns, flags, outer_w, outer_h) result(open)
   !< `BeginTable(id, columns, flags, ImVec2(outer_w, outer_h), 0)`: `cl_end_table` when true.
   character(len=*), intent(in) :: id               !< ID.
   integer(c_int),   intent(in) :: columns          !< Columns.
   integer(c_int),   intent(in) :: flags            !< `ImGuiTableFlags_*`.
   real(c_float),    intent(in) :: outer_w, outer_h !< Outer size (0: automatic).
   logical                      :: open             !< Open.

   open = ui_begin_table(cs_ctx, id, columns, flags, outer_w, outer_h, 0.0_c_float)
   endfunction cb_begin_table

   recursive subroutine cb_table_setup_scroll_freeze(columns, rows)
   !< `TableSetupScrollFreeze(columns, rows)`.
   integer(c_int), intent(in) :: columns !< Columns kept in view.
   integer(c_int), intent(in) :: rows    !< Rows kept in view.

   call ui_table_setup_scroll_freeze(cs_ctx, columns, rows)
   endsubroutine cb_table_setup_scroll_freeze

   recursive subroutine cb_table_setup_column(label, flags, init_width, user_id)
   !< `TableSetupColumn(label, flags, init_width, user_id)`.
   character(len=*), intent(in) :: label      !< Header label.
   integer(c_int),   intent(in) :: flags      !< `ImGuiTableColumnFlags_*`.
   real(c_float),    intent(in) :: init_width !< Width or weight (0: automatic).
   integer(c_int),   intent(in) :: user_id    !< User id (the sort's column).

   call ui_table_setup_column(cs_ctx, label, flags, init_width, user_id)
   endsubroutine cb_table_setup_column

   recursive subroutine cb_table_next_row(row_flags)
   !< `TableNextRow(row_flags, 0)`.
   integer(c_int), intent(in) :: row_flags !< `ImGuiTableRowFlags_*`.

   call ui_table_next_row(cs_ctx, row_flags, 0.0_c_float)
   endsubroutine cb_table_next_row

   recursive function cb_table_set_column_index(column) result(visible)
   !< `TableSetColumnIndex(column)`.
   integer(c_int), intent(in) :: column  !< Column (from 0).
   logical                    :: visible !< The column is visible.

   visible = ui_table_set_column_index(cs_ctx, column)
   endfunction cb_table_set_column_index

   recursive subroutine cb_table_column_header(column)
   !< `TableHeader(TableGetColumnName(column))`: the header of the current column, labelled with `column`'s name.
   integer(c_int), intent(in) :: column !< Column (from 0).
   character(len=NAME_LEN)    :: name   !< Its name.
   integer                    :: n      !< Its length.
   integer(int32)             :: t      !< The current table.

   n = 0
   t = ui_current_table(cs_ctx)
   if (t /= 0_int32) then
      associate(tb => cs_ctx%tables(t))
      if (column >= 0_c_int .and. (tb%is_layout_locked .or. column < tb%decl_columns_count)) then
         if (tb%columns(column)%name_offset /= -1_int32) then
            n = min(NAME_LEN, int(tb%columns(column)%name_len))
            if (n > 0) name(1:n) = tb%names(tb%columns(column)%name_offset + 1:tb%columns(column)%name_offset + n)
         endif
      endif
      endassociate
   endif
   call ui_table_header(cs_ctx, name(1:n))
   endsubroutine cb_table_column_header

   ! ---- tooltip, modal -------------------------------------------------------------------------------------------------
   recursive subroutine cb_item_tooltip(text)
   !< `SetItemTooltip("%s", text)`: on the last item hovered (`ImGuiHoveredFlags_ForTooltip`), a tooltip replacing the
   !< previous one (`BeginTooltipEx(OverridePrevious)`).
   character(len=*), intent(in) :: text !< Text.

   call ui_set_item_tooltip(cs_ctx, text)
   endsubroutine cb_item_tooltip

   recursive function cb_begin_popup_modal_closable(name, open, flags) result(shown)
   !< `BeginPopupModal(name, &open, flags)`: a modal with a close button, which sets `open` false; `core_app_end_popup`
   !< after it, when true.
   character(len=*), intent(in)    :: name  !< Popup name.
   logical,          intent(inout) :: open  !< True on entry; false once the close button is pressed.
   integer(c_int),   intent(in)    :: flags !< `ImGuiWindowFlags_*`.
   logical                         :: shown !< The modal is drawn.

   shown = ui_begin_popup_modal(cs_ctx, name, flags, open)
   endfunction cb_begin_popup_modal_closable

   recursive subroutine cb_set_next_window_size(w, h, cond)
   !< `SetNextWindowSize(ImVec2(w, h), cond)`.
   real(c_float),  intent(in) :: w, h !< Size [pixels].
   integer(c_int), intent(in) :: cond !< `ImGuiCond_*`.

   call ui_set_next_window_size(cs_ctx, w, h, cond)
   endsubroutine cb_set_next_window_size

   ! ---- text field -----------------------------------------------------------------------------------------------------
   recursive function cb_input_text_hint(label, hint, s, tb, flags, complete) result(entered) ! nvf-ok: never forwarded absent (#21)
   !< `InputTextWithHint(label, hint, ...)` over `s`, through its buffer `tb` (grown by Dear ImGui's resize callback);
   !< Tab completes the text through `complete` when it is given (the completion callback). `entered`: the field's
   !< answer (Enter, with `ImGuiInputTextFlags_EnterReturnsTrue`).
   character(len=*),              intent(in)           :: label    !< Label.
   character(len=*),              intent(in)           :: hint     !< Hint.
   character(len=:), allocatable, intent(inout)        :: s        !< Text.
   type(core_text_buf), target,   intent(inout)        :: tb       !< Its buffer.
   integer(c_int),                intent(in)           :: flags    !< `ImGuiInputTextFlags_*`.
   procedure(core_complete_fn),             optional   :: complete !< Tab's completion.
   logical                                             :: entered  !< Answered.

   if (.not. allocated(s)) s = ''
   if (present(complete)) then
      completer => complete
      entered = ui_input_text_with_hint_resizable(cs_ctx, label, hint, s, ior(flags, ImGuiInputTextFlags_CallbackCompletion), &
                                                  text_callback)
   else
      completer => null()
      entered = ui_input_text_with_hint_resizable(cs_ctx, label, hint, s, flags)
   endif
   completer => null()
   endfunction cb_input_text_hint
   recursive function text_callback(data) result(r)
   !< The text field's completion (`ImGuiInputTextFlags_CallbackCompletion`): its text replaced by the completed one.
   type(ui_input_text_callback_data), intent(inout) :: data !< Event and text.
   integer(int32)                                   :: r    !< 0.
   character(len=:), allocatable                    :: done !< The text completed.

   r = 0_int32
   if (iand(data%event_flag, ImGuiInputTextFlags_CallbackCompletion) == 0_int32) return
   if (.not. associated(completer)) return
   call completer(data%buf(1:data%buf_text_len), done)
   if (done == data%buf(1:data%buf_text_len) .and. len(done) == data%buf_text_len) return
   call ui_callback_delete_chars(data, 0_int32, (data%buf_text_len)) ! a copy: the deletion sets the length
   call ui_callback_insert_chars(data, 0_int32, done)
   endfunction text_callback
endmodule figure_core_browser
