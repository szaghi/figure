!< figure_core_browser, the seam of FIGURE's file browser not in figure_core*: tables, a closable modal, a text field.
module figure_core_browser
!< figure_core_browser, the seam of FIGURE's file browser not in figure_core*: tables, a closable modal, a text field.
!<
!< szaghi/figure#15 G3 H9 (S3, R3-3). src/paths/fortran/browser/figure_os_browser.F90 draws through the seam: the
!< procedures of figure_core, figure_core_app, figure_core_layout and figure_core_widgets where they exist, and these,
!< the calls it made to Dear ImGui and that no seam module had: implementation A (src/paths/core_a/, the -fortran
!< modes while they build A), thin wrappers of Dear ImGui's calls with the browser's arguments, so that its draw lists
!< stay the C++ browser's to the bit (figure_test_os_browser). Implementation B (fortran/core/seam/) has the same
!< module, names and arguments.
!<
!< - the entries' table: `cb_begin_table` (an outer size), `cb_table_setup_scroll_freeze`, `cb_table_setup_column`,
!<   `cb_table_next_row` (row flags), `cb_table_set_column_index`, `cb_table_column_header` (a header with the column's
!<   name);
!< - `cb_item_tooltip`: SetItemTooltip's behaviour (a tooltip that replaces the previous one);
!< - the browser's modal with its close button (`cb_begin_popup_modal_closable`) and its size (`cb_set_next_window_size`);
!< - `cb_input_text_hint`: a text field with a hint over a `core_text_buf` that grows with the text (Dear ImGui's resize
!<   callback), Tab completing it through a Fortran procedure (`core_complete_fn`) when one is given.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_funptr, c_int, c_int32_t, &
                                        c_loc, c_null_char, c_null_ptr, c_ptr, c_size_t
use figure_cimgui, only : im_vec2, igBeginPopupModal, igBeginTable, igEndTooltip, igIsItemHovered, &
                          igSetNextWindowSize, igTableGetColumnName_Int, igTableHeader, igTableNextRow,         &
                          igTableSetColumnIndex, igTableSetupColumn, igTableSetupScrollFreeze, igTextUnformatted
use figure_cimgui_enums, only : ImGuiHoveredFlags_ForTooltip, ImGuiInputTextFlags_CallbackCompletion, &
                                ImGuiInputTextFlags_CallbackResize

implicit none
private
public :: core_text_buf, core_complete_fn
public :: cb_begin_table, cb_table_setup_scroll_freeze, cb_table_setup_column, cb_table_next_row
public :: cb_table_set_column_index, cb_table_column_header
public :: cb_item_tooltip, cb_begin_popup_modal_closable, cb_set_next_window_size, cb_input_text_hint

integer(c_int), parameter :: TOOLTIP_OVERRIDE_PREVIOUS = 2_c_int !< ImGuiTooltipFlags_OverridePrevious.

type :: core_text_buf
   !< A text field's buffer, kept by its owner between frames (grown by the field as the text grows).
   character(kind=c_char), allocatable :: b(:) !< Bytes, the text NUL-terminated.
endtype core_text_buf

type, bind(C) :: input_callback_data
   !< ImGuiInputTextCallbackData (imgui.h, 1.93): the members read and written here, at their offsets.
   type(c_ptr)        :: ctx                    !< Ctx (offset 0).
   integer(c_int)     :: event_flag = 0_c_int   !< EventFlag (8).
   integer(c_int)     :: flags = 0_c_int        !< Flags (12).
   type(c_ptr)        :: user_data              !< UserData (16).
   integer(c_int32_t) :: pad1(4) = 0_c_int32_t  !< ID, EventActivated, EventKey, EventChar, BufDirty (24-39).
   type(c_ptr)        :: buf                    !< Buf (40).
   integer(c_int)     :: buf_text_len = 0_c_int !< BufTextLen (48).
   integer(c_int)     :: buf_size = 0_c_int     !< BufSize (52).
   integer(c_int32_t) :: pad2(4) = 0_c_int32_t  !< CursorPos, SelectionStart, SelectionEnd (56-71).
endtype input_callback_data

abstract interface
   recursive subroutine core_complete_fn(text, done)
   !< A text field's Tab completion: the text completed (`text` itself when there is nothing to complete).
   implicit none
   character(len=*),              intent(in)  :: text !< The field's text.
   character(len=:), allocatable, intent(out) :: done !< Completed.
   endsubroutine core_complete_fn
endinterface

interface
   function igInputTextWithHint(label, hint, buf, buf_size, flags, callback, user_data) result(res) &
            bind(C, name='igInputTextWithHint')
   !< ImGui::InputTextWithHint, with a callback.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< Label, NUL-terminated.
   character(kind=c_char), intent(in) :: hint(*)   !< Hint, NUL-terminated.
   type(c_ptr),            value      :: buf       !< Buffer.
   integer(c_size_t),      value      :: buf_size  !< Its size [bytes].
   integer(c_int),         value      :: flags     !< ImGuiInputTextFlags.
   type(c_funptr),         value      :: callback  !< ImGuiInputTextCallback.
   type(c_ptr),            value      :: user_data !< Its user data.
   logical(c_bool)                    :: res       !< Edited (Enter, with EnterReturnsTrue).
   endfunction igInputTextWithHint

   subroutine ImGuiInputTextCallbackData_DeleteChars(self, pos, bytes_count) &
              bind(C, name='ImGuiInputTextCallbackData_DeleteChars')
   !< Delete bytes of the field's text (in a callback).
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self        !< Callback data.
   integer(c_int), value :: pos         !< From.
   integer(c_int), value :: bytes_count !< Bytes.
   endsubroutine ImGuiInputTextCallbackData_DeleteChars

   subroutine ImGuiInputTextCallbackData_InsertChars(self, pos, text, text_end) &
              bind(C, name='ImGuiInputTextCallbackData_InsertChars')
   !< Insert text in the field (in a callback).
   import :: c_char, c_int, c_ptr
   implicit none
   type(c_ptr),            value      :: self     !< Callback data.
   integer(c_int),         value      :: pos      !< At.
   character(kind=c_char), intent(in) :: text(*)  !< Text, NUL-terminated.
   type(c_ptr),            value      :: text_end !< NULL.
   endsubroutine ImGuiInputTextCallbackData_InsertChars

   function igBeginTooltipEx(tooltip_flags, extra_window_flags) result(res) bind(C, name='igBeginTooltipEx')
   !< ImGui::BeginTooltipEx (imgui_internal.h).
   import :: c_bool, c_int
   implicit none
   integer(c_int), value :: tooltip_flags      !< ImGuiTooltipFlags.
   integer(c_int), value :: extra_window_flags !< ImGuiWindowFlags.
   logical(c_bool)       :: res                !< Shown.
   endfunction igBeginTooltipEx
endinterface

type(core_text_buf), pointer, save :: field => null() !< The field being drawn (its callbacks).
procedure(core_complete_fn), pointer, save :: completer => null() !< ... its completion (Tab), if any.

contains
   ! ---- tables --------------------------------------------------------------------------------------------------------
   recursive function cb_begin_table(id, columns, flags, outer_w, outer_h) result(open)
   !< `BeginTable(id, columns, flags, ImVec2(outer_w, outer_h), 0)`: `cl_end_table` when true.
   character(len=*), intent(in) :: id               !< ID.
   integer(c_int),   intent(in) :: columns          !< Columns.
   integer(c_int),   intent(in) :: flags            !< `ImGuiTableFlags_*`.
   real(c_float),    intent(in) :: outer_w, outer_h !< Outer size (0: automatic).
   logical                      :: open             !< Open.

   open = logical(igBeginTable(id//c_null_char, columns, flags, im_vec2(outer_w, outer_h), 0.0_c_float))
   endfunction cb_begin_table

   recursive subroutine cb_table_setup_scroll_freeze(columns, rows)
   !< `TableSetupScrollFreeze(columns, rows)`.
   integer(c_int), intent(in) :: columns !< Columns kept in view.
   integer(c_int), intent(in) :: rows    !< Rows kept in view.

   call igTableSetupScrollFreeze(columns, rows)
   endsubroutine cb_table_setup_scroll_freeze

   recursive subroutine cb_table_setup_column(label, flags, init_width, user_id)
   !< `TableSetupColumn(label, flags, init_width, user_id)`.
   character(len=*), intent(in) :: label      !< Header label.
   integer(c_int),   intent(in) :: flags      !< `ImGuiTableColumnFlags_*`.
   real(c_float),    intent(in) :: init_width !< Width or weight (0: automatic).
   integer(c_int),   intent(in) :: user_id    !< User id (the sort's column).

   call igTableSetupColumn(label//c_null_char, flags, init_width, user_id)
   endsubroutine cb_table_setup_column

   recursive subroutine cb_table_next_row(row_flags)
   !< `TableNextRow(row_flags, 0)`.
   integer(c_int), intent(in) :: row_flags !< `ImGuiTableRowFlags_*`.

   call igTableNextRow(row_flags, 0.0_c_float)
   endsubroutine cb_table_next_row

   recursive function cb_table_set_column_index(column) result(visible)
   !< `TableSetColumnIndex(column)`.
   integer(c_int), intent(in) :: column  !< Column (from 0).
   logical                    :: visible !< The column is visible.

   visible = logical(igTableSetColumnIndex(column))
   endfunction cb_table_set_column_index

   recursive subroutine cb_table_column_header(column)
   !< `TableHeader(TableGetColumnName(column))`: the header of the current column, labelled with `column`'s name.
   integer(c_int), intent(in)      :: column !< Column (from 0).
   character(kind=c_char), pointer :: c(:)   !< Its name, NUL-terminated.
   type(c_ptr)                     :: p      !< Its address.
   integer                         :: n      !< Its length.

   p = igTableGetColumnName_Int(column)
   if (.not. c_associated(p)) then
      call igTableHeader(c_null_char)
      return
   endif
   call c_f_pointer(p, c, [huge(0)])
   n = 0
   do while (c(n + 1) /= c_null_char)
      n = n + 1
   enddo
   call igTableHeader(c(1:n + 1))
   endsubroutine cb_table_column_header

   ! ---- tooltip, modal -------------------------------------------------------------------------------------------------
   recursive subroutine cb_item_tooltip(text)
   !< `SetItemTooltip("%s", text)`: on the last item hovered (`ImGuiHoveredFlags_ForTooltip`), a tooltip replacing the
   !< previous one (`BeginTooltipEx(OverridePrevious)`).
   character(len=*), intent(in) :: text !< Text.

   if (.not. igIsItemHovered(ImGuiHoveredFlags_ForTooltip)) return
   if (.not. igBeginTooltipEx(TOOLTIP_OVERRIDE_PREVIOUS, 0_c_int)) return
   call igTextUnformatted(text//c_null_char, c_null_ptr)
   call igEndTooltip()
   endsubroutine cb_item_tooltip

   recursive function cb_begin_popup_modal_closable(name, open, flags) result(shown)
   !< `BeginPopupModal(name, &open, flags)`: a modal with a close button, which sets `open` false; `core_app_end_popup`
   !< after it, when true.
   character(len=*), intent(in)    :: name  !< Popup name.
   logical,          intent(inout) :: open  !< True on entry; false once the close button is pressed.
   integer(c_int),   intent(in)    :: flags !< `ImGuiWindowFlags_*`.
   logical                         :: shown !< The modal is drawn.
   logical(c_bool), target         :: o     !< `open`, for C.

   o = logical(open, c_bool)
   shown = logical(igBeginPopupModal(name//c_null_char, c_loc(o), flags))
   open = logical(o)
   endfunction cb_begin_popup_modal_closable

   recursive subroutine cb_set_next_window_size(w, h, cond)
   !< `SetNextWindowSize(ImVec2(w, h), cond)`.
   real(c_float),  intent(in) :: w, h !< Size [pixels].
   integer(c_int), intent(in) :: cond !< `ImGuiCond_*`.

   call igSetNextWindowSize(im_vec2(w, h), cond)
   endsubroutine cb_set_next_window_size

   ! ---- text field -----------------------------------------------------------------------------------------------------
   recursive function cb_input_text_hint(label, hint, s, tb, flags, complete) result(entered)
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
   integer(c_int)                                      :: f        !< Flags with the callbacks'.
   integer                                             :: k, n     !< Byte, length.

   if (.not. allocated(s)) s = ''
   if (allocated(tb%b)) then
      if (size(tb%b) < len(s) + 1) deallocate(tb%b)
   endif
   if (.not. allocated(tb%b)) allocate(tb%b(max(16, len(s) + 1)))
   tb%b = c_null_char
   do k = 1, len(s)
      tb%b(k) = s(k:k)
   enddo
   f = ior(flags, ImGuiInputTextFlags_CallbackResize)
   completer => null()
   if (present(complete)) then
      f = ior(f, ImGuiInputTextFlags_CallbackCompletion)
      completer => complete
   endif
   field => tb
   entered = igInputTextWithHint(label//c_null_char, hint//c_null_char, c_loc(tb%b), int(size(tb%b), c_size_t), f, &
                                 c_funloc(text_callback), c_null_ptr)
   field => null()
   completer => null()
   n = 0
   do while (n < size(tb%b))
      if (tb%b(n + 1) == c_null_char) exit
      n = n + 1
   enddo
   deallocate(s)
   allocate(character(len=n) :: s)
   do k = 1, n
      s(k:k) = tb%b(k)
   enddo
   endfunction cb_input_text_hint

   recursive function text_callback(data) result(r) bind(C, name='figure_core_browser_text_callback')
   !< The text field's callback: the buffer grown on Dear ImGui's request; Tab completes through the field's function.
   type(c_ptr), value                  :: data     !< ImGuiInputTextCallbackData.
   integer(c_int)                      :: r        !< 0.
   type(input_callback_data), pointer  :: cb       !< ... its members.
   character(kind=c_char), allocatable :: grown(:) !< The buffer, grown.
   character(kind=c_char), pointer     :: raw(:)   !< The text.
   character(len=:), allocatable       :: text     !< The text.
   character(len=:), allocatable       :: done     !< ... completed.
   integer                             :: k        !< Byte.

   r = 0_c_int
   call c_f_pointer(data, cb)
   if (iand(cb%event_flag, ImGuiInputTextFlags_CallbackResize) /= 0_c_int) then
      if (.not. associated(field)) return
      allocate(grown(max(int(cb%buf_size), int(cb%buf_text_len) + 1, size(field%b))))
      grown = c_null_char
      grown(1:size(field%b)) = field%b
      call move_alloc(grown, field%b)
      cb%buf = c_loc(field%b)
      return
   endif
   if (iand(cb%event_flag, ImGuiInputTextFlags_CallbackCompletion) /= 0_c_int .and. associated(completer)) then
      allocate(character(len=max(int(cb%buf_text_len), 0)) :: text)
      if (cb%buf_text_len > 0_c_int) then
         call c_f_pointer(cb%buf, raw, [cb%buf_text_len])
         do k = 1, int(cb%buf_text_len)
            text(k:k) = raw(k)
         enddo
      endif
      call completer(text, done)
      if (done /= text .or. len(done) /= len(text)) then
         call ImGuiInputTextCallbackData_DeleteChars(data, 0_c_int, cb%buf_text_len)
         call ImGuiInputTextCallbackData_InsertChars(data, 0_c_int, done//c_null_char, c_null_ptr)
      endif
   endif
   endfunction text_callback
endmodule figure_core_browser
