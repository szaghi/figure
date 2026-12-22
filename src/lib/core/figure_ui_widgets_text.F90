!< figure_ui_widgets_text, the core's text fields: single-line, with a hint, multi-line, laid out, edited and drawn.
module figure_ui_widgets_text
!< figure_ui_widgets_text, the core's text fields: single-line, with a hint, multi-line, laid out, edited and drawn.
!<
!< szaghi/figure#15 P20, Implementation B of the core: Dear ImGui 1.93's `InputTextEx` (imgui_widgets.cpp) and its
!< forms, over figure_ui_textedit's editing state (the context's `input_text_state`, owned by the active field) and
!< figure_ui_keys' shortcuts, with Dear ImGui's arithmetic in `real(c_float)` in the same order:
!<
!< - `ui_input_text`, `ui_input_text_with_hint`, `ui_input_text_multiline` over a fixed buffer (a C buffer: the text
!<   up to its first NUL, the buffer's length its capacity with the NUL, as Dear ImGui's `buf`, `buf_size`), and
!<   their `_resizable` forms over a deferred-length text grown and shrunk to the text (Dear ImGui's
!<   `ImGuiInputTextFlags_CallbackResize` with a resizing callback, done here); `ui_input_text_ex` (`InputTextEx`)
!<   takes either, a hint, a size and Dear ImGui's internal `UI_ITF_MULTILINE` and `UI_ITF_TEMP_INPUT`;
!< - the flags: `CharsDecimal`, `CharsHexadecimal`, `CharsScientific`, `CharsUppercase`, `CharsNoBlank` (the
!<   character filter, `InputTextFilterCharacter`, full-width forms and the locale's decimal point included),
!<   `AllowTabInput`, `EnterReturnsTrue`, `EscapeClearsAll`, `CtrlEnterForNewLine`, `ReadOnly` (also by item flag),
!<   `Password` (drawn and measured with `*` for every character, as `PushPasswordFont`), `AlwaysOverwrite`,
!<   `AutoSelectAll`, `NoHorizontalScroll`, `NoUndoRedo`, `ElideLeft`, `WordWrap` (multi-line), and the callbacks
!<   (`CallbackCompletion`, `CallbackHistory`, `CallbackEdit`, `CallbackAlways`, `CallbackCharFilter`: a Fortran
!<   function of `ui_input_text_callback_data`, with `ui_callback_insert_chars`, `ui_callback_delete_chars`,
!<   `ui_callback_select_all`, ...); the mixed value (`ImGuiItemFlags_MixedValue`) and the live edit item flag
!<   (`ImGuiItemFlags_LiveEditOnInputText`);
!< - the input: activation by a click (Ctrl+click selects all), a double click selecting a word, a triple click the
!<   line, drags selecting, the keys through figure_ui_keys (moves by character, word, line, page and text, with
!<   Shift selecting; Delete and Backspace, with Ctrl a word; Ctrl+A, Ctrl+C, Ctrl+X, Ctrl+V and their Insert and
!<   Delete forms, Ctrl+Z, Ctrl+Y and Ctrl+Shift+Z, Enter, Escape), the characters typed (`io%chars`), the clipboard
!<   through the context's platform functions (`ctx%get_clipboard_text`, `ctx%set_clipboard_text`: `ui_get_clipboard_text`,
!<   `ui_set_clipboard_text`), the text input and IME position asked of the platform (`ctx%ime_*`, the context's
!<   `PlatformImeData`, turned into `io.WantTextInput` the next frame);
!< - the drawing: the frame, the text (the visible lines only, clipped exactly to the field), the selection, the
!<   blinking cursor, the horizontal scroll by quarters of the width, a multi-line field in a child window scrolled to
!<   the cursor, the hint, the label.
!<
!< Not here: keyboard navigation's activation and tabbing (P23: `NavActivateId` is never set, Tab moves no focus),
!< logging, the debug tools.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_ui_context
use figure_ui_textedit

implicit none
private
public :: ui_input_text, ui_input_text_with_hint, ui_input_text_multiline, ui_input_text_ex
public :: ui_input_text_resizable, ui_input_text_with_hint_resizable, ui_input_text_multiline_resizable
public :: ui_input_text_callback_data, ui_input_text_callback
public :: ui_callback_delete_chars, ui_callback_insert_chars, ui_callback_select_all, ui_callback_clear_selection
public :: ui_callback_has_selection
public :: ui_get_clipboard_text, ui_set_clipboard_text, ui_input_text_state_active
public :: ui_input_text_reload_select_all, ui_input_text_reload_keep_selection, ui_input_text_reload_move_to_end
public :: UI_ITF_MULTILINE, UI_ITF_TEMP_INPUT, UI_ITF_LOCALIZE_DECIMAL_POINT

integer(int32), parameter :: UI_ITF_MULTILINE = 67108864_int32  !< ImGuiInputTextFlags_Multiline (internal).
integer(int32), parameter :: UI_ITF_TEMP_INPUT = 134217728_int32 !< ImGuiInputTextFlags_TempInput (internal).
integer(int32), parameter :: UI_ITF_LOCALIZE_DECIMAL_POINT = 268435456_int32 !< ...LocalizeDecimalPoint (internal).

type :: ui_input_text_callback_data
   !< `ImGuiInputTextCallbackData`: what a callback sees and may change (the text in `buf(1:buf_text_len)`).
   integer(int32)                :: id = 0_int32              !< ID of the field.
   integer(int32)                :: flags = 0_int32           !< The field's flags.
   integer(int32)                :: event_flag = 0_int32      !< The callback's reason (`ImGuiInputTextFlags_Callback*`).
   integer(int32)                :: event_char = 0_int32      !< CharFilter: the character (0: dropped).
   integer(int32)                :: event_key = 0_int32       !< Completion, History: the key (`ImGuiKey`).
   logical                       :: event_activated = .false. !< The field was activated this frame.
   type(c_ptr)                   :: user_data = c_null_ptr    !< The caller's data.
   character(len=:), allocatable :: buf                       !< The text (its first buf_text_len bytes).
   integer(int32)                :: buf_text_len = 0_int32    !< Its bytes.
   integer(int32)                :: buf_size = 0_int32        !< The capacity, with a NUL (BufSize).
   logical                       :: buf_dirty = .false.       !< The text was changed (set by the edits below).
   integer(int32)                :: cursor_pos = 0_int32      !< Cursor (0-based byte offset).
   integer(int32)                :: selection_start = 0_int32 !< Selection's start.
   integer(int32)                :: selection_end = 0_int32   !< Selection's end.
   integer(int32)                :: text_size = 0_int32       !< The edit buffer's size (TextA.Size, for growth).
endtype ui_input_text_callback_data

abstract interface
   function ui_input_text_callback(data) result(r)
   !< `ImGuiInputTextCallback`: an event of a text field (a CharFilter callback returning non-zero drops the
   !< character).
   import :: int32, ui_input_text_callback_data
   implicit none
   type(ui_input_text_callback_data), intent(inout) :: data !< Event and text.
   integer(int32)                                   :: r    !< Result.
   endfunction ui_input_text_callback
endinterface

type :: password_backup
   !< `InputTextPasswordFontBackupBaked`: the font's lookups moved out while every character shows as `*`.
   real(c_float),  allocatable :: index_advance(:) !< IndexAdvanceX.
   integer(int32), allocatable :: index_lookup(:)  !< IndexLookup.
   integer(int32)              :: n_index = 0_int32 !< Code points indexed.
   integer(int32)              :: fallback_glyph = 0_int32 !< FallbackGlyphIndex.
   real(c_float)               :: fallback_advance = 0.0_c_float !< FallbackAdvanceX.
   integer(int32)              :: font_flags = 0_int32 !< The font's flags.
   integer(int32)              :: bk = 0_int32      !< The baked size changed.
   logical                     :: pushed = .false.  !< Pushed.
endtype password_backup

interface
   module function ui_input_text(ctx, label, buf, flags, callback, user_data) result(changed) ! nvf-ok: never forwarded absent (#21)
   !< `InputText(label, buf, buf_size, flags, callback, user_data)`: a single-line field over a C buffer (the text to
   !< its first NUL; `len(buf)` its capacity with the NUL); true when the text changed (validated with
   !< `EnterReturnsTrue`).
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`).
   character(len=*), intent(inout)        :: buf       !< Buffer.
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback), optional :: callback !< Callback.
   type(c_ptr),      intent(in), optional :: user_data !< The callback's data.
   logical                                :: changed   !< Changed.
   endfunction ui_input_text

   module function ui_input_text_with_hint(ctx, label, hint, buf, flags, callback, user_data) &
         result(changed) ! nvf-ok: never forwarded absent (#21)
   !< `InputTextWithHint(label, hint, buf, buf_size, flags, callback, user_data)`: the hint shown while the text is
   !< empty.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label.
   character(len=*), intent(in)           :: hint      !< Hint.
   character(len=*), intent(inout)        :: buf       !< Buffer.
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback), optional :: callback !< Callback.
   type(c_ptr),      intent(in), optional :: user_data !< The callback's data.
   logical                                :: changed   !< Changed.
   endfunction ui_input_text_with_hint

   module function ui_input_text_multiline(ctx, label, buf, size_x, size_y, flags, callback, user_data) &
         result(changed) ! nvf-ok: never forwarded absent (#21)
   !< `InputTextMultiline(label, buf, buf_size, size, flags, callback, user_data)` (size 0: the item width, 8 lines).
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label.
   character(len=*), intent(inout)        :: buf       !< Buffer.
   real(c_float),    intent(in), optional :: size_x    !< Width.
   real(c_float),    intent(in), optional :: size_y    !< Height.
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback), optional :: callback !< Callback.
   type(c_ptr),      intent(in), optional :: user_data !< The callback's data.
   logical                                :: changed   !< Changed.
   endfunction ui_input_text_multiline

   module function ui_input_text_resizable(ctx, label, text, flags, callback, user_data) &
         result(changed) ! nvf-ok: never forwarded absent (#21)
   !< `InputText` over a resizable text (`CallbackResize`): `text` is the whole text, reallocated to its new length.
   type(ui_context),              intent(inout)        :: ctx       !< Context.
   character(len=*),              intent(in)           :: label     !< Label.
   character(len=:), allocatable, intent(inout)        :: text      !< Text.
   integer(int32),                intent(in), optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback), optional         :: callback  !< Callback.
   type(c_ptr),                   intent(in), optional :: user_data !< The callback's data.
   logical                                             :: changed   !< Changed.
   endfunction ui_input_text_resizable

   module function ui_input_text_with_hint_resizable(ctx, label, hint, text, flags, callback, user_data) &
         result(changed) ! nvf-ok: never forwarded absent (#21)
   !< `InputTextWithHint` over a resizable text.
   type(ui_context),              intent(inout)        :: ctx       !< Context.
   character(len=*),              intent(in)           :: label     !< Label.
   character(len=*),              intent(in)           :: hint      !< Hint.
   character(len=:), allocatable, intent(inout)        :: text      !< Text.
   integer(int32),                intent(in), optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback), optional         :: callback  !< Callback.
   type(c_ptr),                   intent(in), optional :: user_data !< The callback's data.
   logical                                             :: changed   !< Changed.
   endfunction ui_input_text_with_hint_resizable

   module function ui_input_text_multiline_resizable(ctx, label, text, size_x, size_y, flags, callback, user_data) &
         result(changed) ! nvf-ok: never forwarded absent (#21)
   !< `InputTextMultiline` over a resizable text.
   type(ui_context),              intent(inout)        :: ctx       !< Context.
   character(len=*),              intent(in)           :: label     !< Label.
   character(len=:), allocatable, intent(inout)        :: text      !< Text.
   real(c_float),                 intent(in), optional :: size_x    !< Width.
   real(c_float),                 intent(in), optional :: size_y    !< Height.
   integer(int32),                intent(in), optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback), optional         :: callback  !< Callback.
   type(c_ptr),                   intent(in), optional :: user_data !< The callback's data.
   logical                                             :: changed   !< Changed.
   endfunction ui_input_text_multiline_resizable

   module pure function ui_input_text_state_active(ctx, id) result(yes)
   !< `GetInputTextState(id) != NULL`: the context's edit state is the field's.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Field's ID.
   logical                      :: yes !< The state is the field's.
   endfunction ui_input_text_state_active

   module subroutine ui_input_text_reload_select_all(ctx, id)
   !< `GetInputTextState(id)->ReloadUserBufAndSelectAll()`: the caller's text reloaded at the field's next call.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Field's ID.
   endsubroutine ui_input_text_reload_select_all

   module subroutine ui_input_text_reload_keep_selection(ctx, id)
   !< `ReloadUserBufAndKeepSelection()`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Field's ID.
   endsubroutine ui_input_text_reload_keep_selection

   module subroutine ui_input_text_reload_move_to_end(ctx, id)
   !< `ReloadUserBufAndMoveToEnd()`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Field's ID.
   endsubroutine ui_input_text_reload_move_to_end

   module subroutine ui_get_clipboard_text(ctx, text, has_text)
   !< `GetClipboardText()`: the platform's clipboard (none without `ctx%get_clipboard_text`).
   type(ui_context),              intent(inout) :: ctx      !< Context.
   character(len=:), allocatable, intent(out)   :: text     !< Text.
   logical,                       intent(out)   :: has_text !< A text was read.
   endsubroutine ui_get_clipboard_text

   module subroutine ui_set_clipboard_text(ctx, text)
   !< `SetClipboardText(text)` (nothing without `ctx%set_clipboard_text`).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< Text.
   endsubroutine ui_set_clipboard_text

   module subroutine ui_callback_delete_chars(data, pos, n)
   !< `ImGuiInputTextCallbackData::DeleteChars(pos, bytes_count)`.
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.
   integer(int32),                    intent(in)    :: pos  !< Offset.
   integer(int32),                    intent(in)    :: n    !< Bytes.
   endsubroutine ui_callback_delete_chars

   module subroutine ui_callback_insert_chars(data, pos, new_text)
   !< `ImGuiInputTextCallbackData::InsertChars(pos, text)`: cut at the last whole code point that fits a fixed buffer,
   !< a resizable one grown.
   type(ui_input_text_callback_data), intent(inout) :: data     !< Data.
   integer(int32),                    intent(in)    :: pos      !< Offset.
   character(len=*),                  intent(in)    :: new_text !< Text.
   endsubroutine ui_callback_insert_chars

   module pure subroutine ui_callback_select_all(data)
   !< `SelectAll()`.
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.
   endsubroutine ui_callback_select_all

   module pure subroutine ui_callback_clear_selection(data)
   !< `ClearSelection()`.
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.
   endsubroutine ui_callback_clear_selection

   module pure function ui_callback_has_selection(data) result(yes)
   !< `HasSelection()`.
   type(ui_input_text_callback_data), intent(in) :: data !< Data.
   logical                                       :: yes  !< A selection.
   endfunction ui_callback_has_selection

   module function ui_input_text_ex(ctx, label, hint, buf, rbuf, size_x, size_y, flags, callback, user_data) &
         result(ret) ! nvf-ok: host-optional (#21)
   !< `InputTextEx(label, hint, buf, buf_size, size_arg, flags, callback, user_data)` over a fixed buffer (`buf`) or a
   !< resizable text (`rbuf`, one of the two given).
   type(ui_context),              intent(inout)           :: ctx       !< Context.
   character(len=*),              intent(in)              :: label     !< Label.
   character(len=*),              intent(in),    optional :: hint      !< Hint.
   character(len=*),              intent(inout), optional :: buf       !< Fixed buffer.
   character(len=:), allocatable, intent(inout), optional :: rbuf      !< Resizable text.
   real(c_float),                 intent(in),    optional :: size_x    !< Width (0: the item width).
   real(c_float),                 intent(in),    optional :: size_y    !< Height (0: a line, or 8 multi-line).
   integer(int32),                intent(in),    optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback),            optional :: callback  !< Callback.
   type(c_ptr),                   intent(in),    optional :: user_data !< The callback's data.
   logical                                                :: ret       !< Changed (validated with EnterReturnsTrue).
   endfunction ui_input_text_ex
endinterface
endmodule figure_ui_widgets_text
