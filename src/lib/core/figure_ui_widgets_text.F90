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
use figure_cimgui_enums, only : ImGuiInputTextFlags_CharsDecimal, ImGuiInputTextFlags_CharsHexadecimal,              &
                                ImGuiInputTextFlags_CharsScientific, ImGuiInputTextFlags_CharsUppercase,             &
                                ImGuiInputTextFlags_CharsNoBlank, ImGuiInputTextFlags_AllowTabInput,                 &
                                ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_EscapeClearsAll,           &
                                ImGuiInputTextFlags_CtrlEnterForNewLine, ImGuiInputTextFlags_ReadOnly,               &
                                ImGuiInputTextFlags_Password, ImGuiInputTextFlags_AlwaysOverwrite,                   &
                                ImGuiInputTextFlags_AutoSelectAll, ImGuiInputTextFlags_NoHorizontalScroll,           &
                                ImGuiInputTextFlags_NoUndoRedo, ImGuiInputTextFlags_ElideLeft,                       &
                                ImGuiInputTextFlags_CallbackCompletion, ImGuiInputTextFlags_CallbackHistory,         &
                                ImGuiInputTextFlags_CallbackAlways, ImGuiInputTextFlags_CallbackCharFilter,          &
                                ImGuiInputTextFlags_CallbackResize, ImGuiInputTextFlags_CallbackEdit,                &
                                ImGuiInputTextFlags_WordWrap, ImGuiItemFlags_MixedValue,                             &
                                ImGuiItemFlags_LiveEditOnInputText, ImGuiItemFlags_NoTabStop, ImGuiCol_FrameBg,      &
                                ImGuiCol_ChildBg, ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_TextSelectedBg,     &
                                ImGuiCol_InputTextCursor, ImGuiStyleVar_ChildRounding, ImGuiStyleVar_ChildBorderSize, &
                                ImGuiStyleVar_WindowPadding, ImGuiChildFlags_Borders, ImGuiWindowFlags_NoMove,       &
                                ImGuiMouseCursor_TextInput, ImGuiInputFlags_Repeat, ImGuiMod_Ctrl, ImGuiMod_Shift,   &
                                ImGuiMod_Alt, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_UpArrow,             &
                                ImGuiKey_DownArrow, ImGuiKey_PageUp, ImGuiKey_PageDown, ImGuiKey_Home, ImGuiKey_End, &
                                ImGuiKey_Delete, ImGuiKey_Backspace, ImGuiKey_Insert, ImGuiKey_Enter,                &
                                ImGuiKey_KeypadEnter, ImGuiKey_Escape, ImGuiKey_Tab, ImGuiKey_A, ImGuiKey_C,         &
                                ImGuiKey_V, ImGuiKey_X, ImGuiKey_Y, ImGuiKey_Z, ImGuiKey_MouseLeft,                  &
                                ImDrawFlags_StrokeInside
use figure_cimgui_core_enums, only : ImGuiItemFlags_ReadOnly, ImGuiItemFlags_Inputable, ImGuiItemFlags_NoNavDisableMouseHover
use figure_ui_atlas, only : atlas_baked, atlas_char_advance, atlas_find_glyph, ATLAS_MAX_TEXTURES, FONT_NO_LOAD_GLYPHS
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect_filled, ui_dl_add_line_v, ui_dl_prim_done
use figure_ui_font, only : text_char_from_utf8, text_render, text_size, text_wrap_position, TEXT_CPU_FINE_CLIP, &
                           TEXT_WRAP_KEEP_BLANKS
use figure_ui_idstack, only : ids_get_str
use figure_ui_keys, only : ui_is_key_pressed_ex, ui_key_set_owner, ui_shortcut
use figure_ui_layout, only : ui_begin_group, ui_end_group, ui_calc_item_width, ui_dummy, ui_set_scroll_y, ui_get_scroll_max_y
use figure_ui_render, only : ui_color_u32, ui_render_frame, ui_render_nav_cursor, ui_render_text, ui_sync_atlas
use figure_ui_stack, only : ui_push_style_color, ui_pop_style_color, ui_push_style_var, ui_pop_style_var
use figure_ui_textedit
use figure_ui_window, only : ui_begin_child, ui_end_child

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
integer(int32), parameter :: NL = 10_int32                       !< New line.
integer(int32), parameter :: TAB = 9_int32                       !< Tab.
integer(int32), parameter :: INT_MAX = huge(1_int32)             !< INT_MAX.
integer(int32), parameter :: DISPLAY_MAX_LENGTH = 2097152_int32  !< buf_display_max_length (single-line).
integer(int32), parameter :: CODEPOINT_MAX = 65535_int32         !< IM_UNICODE_CODEPOINT_MAX (16-bit ImWchar).
integer(int32), parameter :: SRC_STATE = 1_int32  !< The text shown or applied: the state's (TextA).
integer(int32), parameter :: SRC_USER = 2_int32   !< ... the caller's buffer.
integer(int32), parameter :: SRC_HINT = 3_int32   !< ... the hint.
integer(int32), parameter :: SRC_MIXED = 4_int32  !< ... the mixed value's label.
integer(int32), parameter :: SRC_REVERT = 5_int32 !< ... the text to revert to.
integer(int32), parameter :: SRC_DEACT = 6_int32  !< ... the deactivated field's text.
integer(int32), parameter :: SRC_EMPTY = 7_int32  !< ... an empty text.
character(len=*), parameter :: MIXED_VALUE_LABEL = '-' !< g.MixedValueLabel.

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

contains
   ! the forms

   function ui_input_text(ctx, label, buf, flags, callback, user_data) result(changed) ! nvf-ok: never forwarded absent (#21)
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

   if (present(callback)) then ! never forwarded absent: nvfortran (SELAH; #21)
      changed = ui_input_text_ex(ctx, label, buf=buf, flags=opt_flags(flags), callback=callback, &
                                 user_data=user_data)
   else
      changed = ui_input_text_ex(ctx, label, buf=buf, flags=opt_flags(flags), user_data=user_data)
   endif
   endfunction ui_input_text

   function ui_input_text_with_hint(ctx, label, hint, buf, flags, callback, user_data) &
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

   if (present(callback)) then ! never forwarded absent: nvfortran (SELAH; #21)
      changed = ui_input_text_ex(ctx, label, hint=hint, buf=buf, flags=opt_flags(flags), callback=callback, &
                                 user_data=user_data)
   else
      changed = ui_input_text_ex(ctx, label, hint=hint, buf=buf, flags=opt_flags(flags), user_data=user_data)
   endif
   endfunction ui_input_text_with_hint

   function ui_input_text_multiline(ctx, label, buf, size_x, size_y, flags, callback, user_data) &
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

   if (present(callback)) then ! never forwarded absent: nvfortran (SELAH; #21)
      changed = ui_input_text_ex(ctx, label, buf=buf, size_x=opt_r(size_x), size_y=opt_r(size_y), &
                                 flags=ior(opt_flags(flags), UI_ITF_MULTILINE), callback=callback, &
                                 user_data=user_data)
   else
      changed = ui_input_text_ex(ctx, label, buf=buf, size_x=opt_r(size_x), size_y=opt_r(size_y), &
                                 flags=ior(opt_flags(flags), UI_ITF_MULTILINE), user_data=user_data)
   endif
   endfunction ui_input_text_multiline

   function ui_input_text_resizable(ctx, label, text, flags, callback, user_data) &
         result(changed) ! nvf-ok: never forwarded absent (#21)
   !< `InputText` over a resizable text (`CallbackResize`): `text` is the whole text, reallocated to its new length.
   type(ui_context),              intent(inout)        :: ctx       !< Context.
   character(len=*),              intent(in)           :: label     !< Label.
   character(len=:), allocatable, intent(inout)        :: text      !< Text.
   integer(int32),                intent(in), optional :: flags     !< `ImGuiInputTextFlags`.
   procedure(ui_input_text_callback), optional         :: callback  !< Callback.
   type(c_ptr),                   intent(in), optional :: user_data !< The callback's data.
   logical                                             :: changed   !< Changed.

   if (present(callback)) then ! never forwarded absent: nvfortran (SELAH; #21)
      changed = ui_input_text_ex(ctx, label, rbuf=text, flags=opt_flags(flags), callback=callback, &
                                 user_data=user_data)
   else
      changed = ui_input_text_ex(ctx, label, rbuf=text, flags=opt_flags(flags), user_data=user_data)
   endif
   endfunction ui_input_text_resizable

   function ui_input_text_with_hint_resizable(ctx, label, hint, text, flags, callback, user_data) &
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

   if (present(callback)) then ! never forwarded absent: nvfortran (SELAH; #21)
      changed = ui_input_text_ex(ctx, label, hint=hint, rbuf=text, flags=opt_flags(flags), callback=callback, &
                                 user_data=user_data)
   else
      changed = ui_input_text_ex(ctx, label, hint=hint, rbuf=text, flags=opt_flags(flags), user_data=user_data)
   endif
   endfunction ui_input_text_with_hint_resizable

   function ui_input_text_multiline_resizable(ctx, label, text, size_x, size_y, flags, callback, user_data) &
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

   if (present(callback)) then ! never forwarded absent: nvfortran (SELAH; #21)
      changed = ui_input_text_ex(ctx, label, rbuf=text, size_x=opt_r(size_x), size_y=opt_r(size_y), &
                                 flags=ior(opt_flags(flags), UI_ITF_MULTILINE), callback=callback, &
                                 user_data=user_data)
   else
      changed = ui_input_text_ex(ctx, label, rbuf=text, size_x=opt_r(size_x), size_y=opt_r(size_y), &
                                 flags=ior(opt_flags(flags), UI_ITF_MULTILINE), user_data=user_data)
   endif
   endfunction ui_input_text_multiline_resizable

   pure function opt_flags(f) result(r)
   !< An optional flags argument, 0 when absent.
   integer(int32), intent(in), optional :: f !< Flags.
   integer(int32)                       :: r !< Flags or 0.

   r = 0_int32
   if (present(f)) r = f
   endfunction opt_flags

   pure function opt_r(v) result(r)
   !< An optional real, 0 when absent.
   real(c_float), intent(in), optional :: v !< Value.
   real(c_float)                       :: r !< Value or 0.

   r = 0.0_c_float
   if (present(v)) r = v
   endfunction opt_r

   ! the state's queries

   pure function ui_input_text_state_active(ctx, id) result(yes)
   !< `GetInputTextState(id) != NULL`: the context's edit state is the field's.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Field's ID.
   logical                      :: yes !< The state is the field's.

   yes = id /= 0_int32 .and. ctx%input_text_state%id == id
   endfunction ui_input_text_state_active

   subroutine ui_input_text_reload_select_all(ctx, id)
   !< `GetInputTextState(id)->ReloadUserBufAndSelectAll()`: the caller's text reloaded at the field's next call.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Field's ID.

   if (ui_input_text_state_active(ctx, id)) call te_reload_select_all(ctx%input_text_state)
   endsubroutine ui_input_text_reload_select_all

   subroutine ui_input_text_reload_keep_selection(ctx, id)
   !< `ReloadUserBufAndKeepSelection()`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Field's ID.

   if (ui_input_text_state_active(ctx, id)) call te_reload_keep_selection(ctx%input_text_state)
   endsubroutine ui_input_text_reload_keep_selection

   subroutine ui_input_text_reload_move_to_end(ctx, id)
   !< `ReloadUserBufAndMoveToEnd()`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Field's ID.

   if (ui_input_text_state_active(ctx, id)) call te_reload_move_to_end(ctx%input_text_state)
   endsubroutine ui_input_text_reload_move_to_end

   ! the clipboard

   subroutine ui_get_clipboard_text(ctx, text, has_text)
   !< `GetClipboardText()`: the platform's clipboard (none without `ctx%get_clipboard_text`).
   type(ui_context),              intent(inout) :: ctx      !< Context.
   character(len=:), allocatable, intent(out)   :: text     !< Text.
   logical,                       intent(out)   :: has_text !< A text was read.

   has_text = .false.
   if (associated(ctx%get_clipboard_text)) call ctx%get_clipboard_text(text, has_text)
   if (.not. has_text .and. .not. allocated(text)) allocate(character(len=0) :: text)
   endsubroutine ui_get_clipboard_text

   subroutine ui_set_clipboard_text(ctx, text)
   !< `SetClipboardText(text)` (nothing without `ctx%set_clipboard_text`).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< Text.

   if (associated(ctx%set_clipboard_text)) call ctx%set_clipboard_text(text)
   endsubroutine ui_set_clipboard_text

   ! callbacks' edits

   subroutine ui_callback_delete_chars(data, pos, n)
   !< `ImGuiInputTextCallbackData::DeleteChars(pos, bytes_count)`.
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.
   integer(int32),                    intent(in)    :: pos  !< Offset.
   integer(int32),                    intent(in)    :: n    !< Bytes.

   if (data%buf_text_len - n > pos) data%buf(pos + 1:data%buf_text_len - n) = data%buf(pos + n + 1:data%buf_text_len)
   if (data%cursor_pos >= pos + n) then
      data%cursor_pos = data%cursor_pos - n
   elseif (data%cursor_pos >= pos) then
      data%cursor_pos = pos
   endif
   data%selection_start = data%cursor_pos
   data%selection_end = data%cursor_pos
   data%buf_dirty = .true.
   data%buf_text_len = data%buf_text_len - n
   endsubroutine ui_callback_delete_chars

   subroutine ui_callback_insert_chars(data, pos, new_text)
   !< `ImGuiInputTextCallbackData::InsertChars(pos, text)`: cut at the last whole code point that fits a fixed buffer,
   !< a resizable one grown.
   type(ui_input_text_callback_data), intent(inout) :: data     !< Data.
   integer(int32),                    intent(in)    :: pos      !< Offset.
   character(len=*),                  intent(in)    :: new_text !< Text.
   integer(int32)                                   :: n, avail, new_buf_size !< Bytes, room, new size.
   logical                                          :: resizable, readonly !< Flags.
   character(len=:), allocatable                    :: g        !< Grown buffer.

   n = len(new_text, kind=int32)
   if (n == 0_int32) return
   resizable = iand(data%flags, ImGuiInputTextFlags_CallbackResize) /= 0_int32
   readonly = iand(data%flags, ImGuiInputTextFlags_ReadOnly) /= 0_int32
   avail = data%buf_size - 1_int32 - data%buf_text_len
   if (.not. resizable .and. n > avail) n = te_valid_codepoint_end(new_text, n, avail)
   if (n <= 0_int32) return
   if (n + data%buf_text_len + 1_int32 > data%text_size .and. resizable .and. .not. readonly) then
      new_buf_size = data%buf_text_len + min(max(n, 32_int32), max(256_int32, n)) + 1_int32
      data%text_size = new_buf_size + 1_int32
      data%buf_size = new_buf_size
   endif
   if (len(data%buf, kind=int32) < data%buf_text_len + n + 1_int32) then
      allocate(character(len=max(data%buf_text_len + n + 1_int32, 2_int32 * len(data%buf, kind=int32))) :: g)
      g(1:data%buf_text_len) = data%buf(1:data%buf_text_len)
      call te_move_text(g, data%buf)
   endif
   if (data%buf_text_len /= pos) data%buf(pos + n + 1:data%buf_text_len + n) = data%buf(pos + 1:data%buf_text_len)
   data%buf(pos + 1:pos + n) = new_text(1:n)
   data%buf_dirty = .true.
   data%buf_text_len = data%buf_text_len + n
   if (data%cursor_pos >= pos) data%cursor_pos = data%cursor_pos + n
   data%cursor_pos = max(0_int32, min(data%cursor_pos, data%buf_text_len))
   data%selection_start = data%cursor_pos
   data%selection_end = data%cursor_pos
   endsubroutine ui_callback_insert_chars

   pure subroutine ui_callback_select_all(data)
   !< `SelectAll()`.
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.

   data%selection_start = 0_int32
   data%cursor_pos = data%buf_text_len
   data%selection_end = data%buf_text_len
   endsubroutine ui_callback_select_all

   pure subroutine ui_callback_clear_selection(data)
   !< `ClearSelection()`.
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.

   data%selection_start = data%buf_text_len
   data%selection_end = data%buf_text_len
   endsubroutine ui_callback_clear_selection

   pure function ui_callback_has_selection(data) result(yes)
   !< `HasSelection()`.
   type(ui_input_text_callback_data), intent(in) :: data !< Data.
   logical                                       :: yes  !< A selection.

   yes = data%selection_start /= data%selection_end
   endfunction ui_callback_has_selection

   ! InputTextEx

   function ui_input_text_ex(ctx, label, hint, buf, rbuf, size_x, size_y, flags, callback, user_data) &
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
   type(password_backup) :: pwb                     !< Password font backup.
   type(ui_input_text_callback_data) :: cbd         !< Callback data.
   character(len=:), allocatable :: clip            !< Clipboard text.
   character(len=:), allocatable :: filtered        !< Clipboard filtered.
   character(len=4) :: u8                           !< A code point's bytes.
   integer(int32) :: fl, w, dw, id, label_end !< Flags, windows, ID, label end, sizes, lengths, scrollbar ID, counters, character.
   integer(int32) :: buf_size, user_len !< Flags, windows, ID, label end, sizes, lengths, scrollbar ID, counters, character.
   integer(int32) :: buf_len, scrollbar_id, k !< Flags, windows, ID, label end, sizes, lengths, scrollbar ID, counters, character.
   integer(int32) :: nb, c, n8 !< Flags, windows, ID, label end, sizes, lengths, scrollbar ID, counters, character.
   integer(int32) :: row_count_per_page !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: k_mask !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: event_flag !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: event_key !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: multiclick !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: swap_tmp !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: ap_kind !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: ap_len !< Page rows, Shift mask, callback event and key, clicks, swap, text applied.
   integer(int32) :: backup_item_id, backup_item_flags, backup_item_status !< item_data_backup.
   integer(int32) :: line_count, n0, n1, disp_kind, disp_end !< Lines, visible lines, the text shown.
   real(c_float)  :: label_size(2), frame_size(2), total_size(2), frame_bb(4), total_bb(4), inner_size(2) !< Layout.
   real(c_float) :: backup_pos(2), backup_item_rect(4) !< Positions kept, wrap width, vertical scroll, mouse in the text.
   real(c_float) :: backup_item_nav_rect(4), wrap_width, scroll_y !< Positions kept, wrap width, vertical scroll, mouse in the text.
   real(c_float) :: mouse_x, mouse_y !< Positions kept, wrap width, vertical scroll, mouse in the text.
   real(c_float)  :: tsz(2), draw_pos(2), clip_rect(4) !< Measures, drawing.
   logical :: is_multiline, hovered, is_readonly, is_password, is_undoable, is_resizable, is_mixed !< The field's kind and flags.
   logical :: is_wordwrap !< The field's kind and flags.
   logical :: user_clicked, input_requested_by_nav, input_requested_by_reactivate, input_requested_by_user !< Activation requests.
   integer(int32) :: backup_activate_id !< `NavActivateId` kept around the multi-line field's child (P23).
   logical :: user_scroll_finish, user_scroll_active !< Scrollbar use, deactivation, select all, state (re)initialisation reasons.
   logical :: clear_active_id, select_all, init_reload !< Scrollbar use, deactivation, select all, state (re)initialisation reasons.
   logical :: init_multi !< Scrollbar use, deactivation, select all, state (re)initialisation reasons.
   logical :: init_ro, init_make_active, has_state, recycle, is_osx !< Activation, the state owned, recycled, macOS, what is drawn.
   logical :: render_cursor, render_selection !< Activation, the state owned, recycled, macOS, what is drawn.
   logical :: value_changed, validated, from_state, displaying_hint !< Results, the text shown, characters ignored.
   logical :: new_displaying_hint, ignore_char_inputs !< Results, the text shown, characters ignored.
   logical :: revert_edit, is_cut, is_copy, is_paste, is_undo, is_redo, is_select_all, is_enter !< Revert and shortcuts.
   logical :: is_ctrl_enter !< Revert and shortcuts.
   logical :: is_shift_enter, is_cancel, is_wordmove_key_down, is_startend_key_down !< Shortcuts, modifiers, the child window shown.
   logical :: no_clip, child_visible !< Shortcuts, modifiers, the child window shown.
   logical :: is_bol, is_eol, is_new_line !< Line ends, new line, results, mixed value shown, clipboard read, live edit.
   logical :: ctrl_enter_for_new_line, ok !< Line ends, new line, results, mixed value shown, clipboard read, live edit.
   logical :: displaying_mixed, has_clip, live_edit !< Line ends, new line, results, mixed value shown, clipboard read, live edit.

   ret = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   fl = opt_flags(flags)
   if (present(rbuf)) fl = ior(fl, ImGuiInputTextFlags_CallbackResize)
   is_multiline = iand(fl, UI_ITF_MULTILINE) /= 0_int32
   if (present(buf)) then
      buf_size = len(buf, kind=int32)
   else
      buf_size = len(rbuf, kind=int32) + 1_int32
   endif

   if (is_multiline) call ui_begin_group(ctx)
   id = ui_get_id(ctx, label)
   label_end = ui_find_rendered_text_end(label)
   label_size = ui_calc_text_size(ctx, label(1:label_end))
   frame_size = ui_calc_item_size(ctx, opt_r(size_x), opt_r(size_y), ui_calc_item_width(ctx), &
                                  merge(ctx%font_size * 8.0_c_float, label_size(2), is_multiline) + &
                                  ctx%style%frame_padding(2) * 2.0_c_float)
   total_size = frame_size
   if (label_size(1) > 0.0_c_float) total_size(1) = frame_size(1) + (ctx%style%item_inner_spacing(1) + label_size(1))
   frame_bb = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2), &
               ctx%windows(w)%cursor_pos(1) + frame_size(1), ctx%windows(w)%cursor_pos(2) + frame_size(2)]
   total_bb = [frame_bb(1), frame_bb(2), frame_bb(1) + total_size(1), frame_bb(2) + total_size(2)]

   dw = w
   inner_size = frame_size
   backup_item_id = 0_int32
   backup_item_flags = 0_int32
   backup_item_status = 0_int32
   backup_item_rect = 0.0_c_float
   backup_item_nav_rect = 0.0_c_float
   if (is_multiline) then
      backup_pos = ctx%windows(w)%cursor_pos
      call ui_item_size(ctx, total_bb(3) - total_bb(1), total_bb(4) - total_bb(2), ctx%style%frame_padding(2))
      no_clip = ctx%input_text_deactivated%id == id .or. ctx%active_id == id .or. id == ctx%nav_activate_id ! P23
      ok = ui_item_add(ctx, total_bb, id, ImGuiItemFlags_Inputable, frame_bb)
      if (.not. ok .and. .not. no_clip) then
         call ui_end_group(ctx)
         return
      endif
      backup_item_id = ctx%last_item_id
      backup_item_flags = ctx%last_item_flags
      backup_item_status = ctx%last_item_status
      backup_item_rect = ctx%last_item_rect
      backup_item_nav_rect = ctx%last_item_nav_rect
      ctx%windows(w)%cursor_pos = backup_pos
      ! P23: Tab cycles through a field taking Tab inputs; the child not reactivated while the field is active
      if (ctx%nav_activate_id == id .and. iand(ctx%nav_activate_flags, UI_ACTIVATE_FROM_TABBING) /= 0_int32 .and. &
          iand(ctx%nav_activate_flags, UI_ACTIVATE_FROM_FOCUS_API) == 0_int32 .and. &
          iand(fl, ImGuiInputTextFlags_AllowTabInput) /= 0_int32) ctx%nav_activate_id = 0_int32
      backup_activate_id = ctx%nav_activate_id
      if (ctx%active_id == id) ctx%nav_activate_id = 0_int32
      ! alias-ok: FrameBg read, ChildBg set
      call ui_push_style_color(ctx, int(ImGuiCol_ChildBg, int32), ctx%style%colors(:, ImGuiCol_FrameBg))
      ! alias-ok: FrameRounding read, ChildRounding set
      call ui_push_style_var(ctx, int(ImGuiStyleVar_ChildRounding, int32), ctx%style%frame_rounding)
      ! alias-ok: FrameBorderSize read, ChildBorderSize set
      call ui_push_style_var(ctx, int(ImGuiStyleVar_ChildBorderSize, int32), ctx%style%frame_border_size)
      call ui_push_style_var(ctx, int(ImGuiStyleVar_WindowPadding, int32), [0.0_c_float, 0.0_c_float])
      child_visible = ui_begin_child(ctx, label, frame_bb(3) - frame_bb(1), frame_bb(4) - frame_bb(2), &
                                     int(ImGuiChildFlags_Borders, int32), int(ImGuiWindowFlags_NoMove, int32))
      ctx%nav_activate_id = backup_activate_id
      call ui_pop_style_var(ctx, 3_int32)
      call ui_pop_style_color(ctx)
      if (.not. child_visible .and. .not. no_clip) then
         call ui_end_child(ctx)
         call ui_end_group(ctx)
         return
      endif
      dw = ctx%current_window
      ctx%windows(dw)%nav_layers_active_mask_next = ior(ctx%windows(dw)%nav_layers_active_mask_next, &
                                                        ishft(1_int32, ctx%windows(dw)%nav_layer_current))
      ctx%windows(dw)%cursor_pos = ctx%windows(dw)%cursor_pos + ctx%style%frame_padding
      inner_size(1) = inner_size(1) - ctx%windows(dw)%scrollbar_sizes(1)
      ctx%last_item_id = id
      ctx%last_item_flags = backup_item_flags
      ctx%last_item_status = backup_item_status
   else
      call ui_item_size(ctx, total_bb(3) - total_bb(1), total_bb(4) - total_bb(2), ctx%style%frame_padding(2))
      if (iand(fl, UI_ITF_TEMP_INPUT) == 0_int32) then
         if (.not. ui_item_add(ctx, total_bb, id, ImGuiItemFlags_Inputable, frame_bb)) return
      endif
   endif

   hovered = ui_item_hoverable(ctx, frame_bb, id, ior(ctx%last_item_flags, ImGuiItemFlags_NoNavDisableMouseHover))
   if (hovered) call ui_set_mouse_cursor(ctx, int(ImGuiMouseCursor_TextInput, int32))
   if (hovered .and. ctx%nav_highlight_item_under_nav) hovered = .false.

   has_state = ui_input_text_state_active(ctx, id)
   if (iand(ctx%last_item_flags, ImGuiItemFlags_ReadOnly) /= 0_int32) fl = ior(fl, ImGuiInputTextFlags_ReadOnly)
   is_readonly = iand(fl, ImGuiInputTextFlags_ReadOnly) /= 0_int32
   is_password = iand(fl, ImGuiInputTextFlags_Password) /= 0_int32
   is_undoable = iand(fl, ImGuiInputTextFlags_NoUndoRedo) == 0_int32
   is_resizable = iand(fl, ImGuiInputTextFlags_CallbackResize) /= 0_int32
   is_mixed = iand(ctx%last_item_flags, ImGuiItemFlags_MixedValue) /= 0_int32

   is_wordwrap = iand(fl, ImGuiInputTextFlags_WordWrap) /= 0_int32
   wrap_width = 0.0_c_float
   if (is_wordwrap) then
      tsz = ui_get_content_region_avail(ctx)
      wrap_width = im_max(1.0_c_float, tsz(1) + merge(0.0_c_float, -ctx%style%scrollbar_size, ctx%windows(dw)%scrollbar_y))
   endif

   user_clicked = hovered .and. ctx%io%mouse_clicked(0)
   input_requested_by_nav = ctx%active_id /= id .and. ctx%nav_activate_id == id ! P23
   input_requested_by_reactivate = ctx%input_text_reactivate_id == id
   input_requested_by_user = user_clicked
   if (.not. input_requested_by_user .and. ctx%active_id == 0_int32 .and. iand(fl, UI_ITF_TEMP_INPUT) /= 0_int32) &
      input_requested_by_user = ctx%input_text_deactivated%id /= id
   scrollbar_id = 0_int32
   if (is_multiline .and. has_state) scrollbar_id = ids_get_str(ctx%windows(dw)%ids, '#SCROLLY')
   user_scroll_finish = is_multiline .and. has_state .and. ctx%active_id == 0_int32 .and. &
                        ctx%active_id_previous_frame == scrollbar_id
   user_scroll_active = is_multiline .and. has_state .and. ctx%active_id == scrollbar_id
   clear_active_id = .false.
   select_all = .false.
   scroll_y = huge(1.0_c_float)
   if (is_multiline) scroll_y = ctx%windows(dw)%scroll(2)

   init_reload = .false.
   init_multi = .false.
   init_ro = .false.
   if (has_state) then
      init_reload = ctx%input_text_state%want_reload_user_buf
      init_multi = ctx%input_text_state%single_line .eqv. is_multiline
      init_ro = iand(ieor(ctx%input_text_state%flags, fl), ImGuiInputTextFlags_ReadOnly) /= 0_int32
   endif
   init_make_active = input_requested_by_user .or. input_requested_by_nav .or. input_requested_by_reactivate .or. &
                      user_scroll_finish
   user_len = user_length()
   if (init_reload) then
      associate(st => ctx%input_text_state)
      st%want_reload_user_buf = .false.
      if (present(buf)) then
         call te_reconcile_undo(st%undo, st%text, st%text_len, buf, user_len)
      else
         call te_reconcile_undo(st%undo, st%text, st%text_len, rbuf, user_len)
      endif
      st%text_size = buf_size + 1_int32
      call te_ensure(st, st%text_size)
      st%text_len = user_len
      call copy_user_to_state()
      st%select_start = st%reload_selection_start
      st%cursor = st%reload_selection_end
      st%select_end = st%reload_selection_end
      endassociate
   elseif ((init_make_active .and. ctx%active_id /= id) .or. init_multi .or. init_ro) then
      associate(st => ctx%input_text_state)
      call te_cursor_anim_reset(st)
      if (st%id /= id .and. st%id == ctx%active_id .and. (init_make_active .and. ctx%active_id /= id)) &
         call te_deactivate_hook(st, ctx%input_text_deactivated, ctx%active_id, st%id, ctx%frame_count)
      buf_len = user_len
      if (.not. user_scroll_finish) call set_revert()
      recycle = st%id == id .and. .not. init_multi
      if (recycle .and. .not. init_ro) then
         if (st%text_len /= buf_len .or. .not. allocated(st%text)) then
            recycle = .false.
         elseif (.not. state_equals_user(buf_len)) then
            recycle = .false.
         endif
      endif
      st%id = id
      st%text_len = buf_len
      st%edited_before = .false.
      if (.not. is_readonly) then
         st%text_size = buf_size + 1_int32
         call te_ensure(st, st%text_size)
         call copy_user_to_state()
      endif
      st%scroll = 0.0_c_float
      endassociate
      if (iand(fl, ImGuiInputTextFlags_ElideLeft) /= 0_int32) then
         tsz = calc_user_text_size()
         ctx%input_text_state%scroll(1) = ctx%input_text_state%scroll(1) + &
            im_max(0.0_c_float, tsz(1) - frame_size(1) + ctx%style%frame_padding(1) * 2.0_c_float)
      endif
      associate(st => ctx%input_text_state)
      if (.not. recycle) call te_initialize(st, .not. is_multiline)
      if (.not. is_multiline) then
         if (iand(fl, ImGuiInputTextFlags_AutoSelectAll) /= 0_int32 .or. is_mixed) select_all = .true.
         if (input_requested_by_nav .and. (.not. recycle .or. & ! P23
             iand(ctx%nav_activate_flags, UI_ACTIVATE_TRY_TO_PRESERVE_STATE) == 0_int32)) select_all = .true.
         if (user_clicked .and. ctx%io%key_ctrl) select_all = .true.
      endif
      if (iand(fl, ImGuiInputTextFlags_AlwaysOverwrite) /= 0_int32) st%insert_mode = 1_int32
      endassociate
   endif
   has_state = ui_input_text_state_active(ctx, id)

   is_osx = ctx%io%config_mac_osx_behaviors
   ctx%input_text_state%osx = is_osx
   if (init_make_active .and. ctx%active_id /= id) then
      call ui_set_active_id(ctx, id, w)
      call ui_set_focus_id(ctx, id, w)
      call ui_focus_window(ctx, w)
      if (input_requested_by_nav) call ui_set_nav_cursor_visible_after_move(ctx) ! P23
   endif
   if (ctx%active_id == id) then
      call ui_key_set_owner(ctx, int(ImGuiKey_LeftArrow, int32), id)
      call ui_key_set_owner(ctx, int(ImGuiKey_RightArrow, int32), id)
      call ui_key_set_owner(ctx, int(ImGuiKey_Delete, int32), id)
      call ui_key_set_owner(ctx, int(ImGuiKey_Backspace, int32), id)
      call ui_key_set_owner(ctx, int(ImGuiKey_Home, int32), id)
      call ui_key_set_owner(ctx, int(ImGuiKey_End, int32), id)
      if (user_clicked) call ui_key_set_owner(ctx, int(ImGuiKey_MouseLeft, int32), id)
      ctx%active_id_using_nav_dir_mask = ior(ctx%active_id_using_nav_dir_mask, 3_int32) ! P23: Left, Right
      if (is_multiline .or. iand(fl, ImGuiInputTextFlags_CallbackHistory) /= 0_int32) then
         ctx%active_id_using_nav_dir_mask = ior(ctx%active_id_using_nav_dir_mask, 12_int32) ! Up, Down
         call ui_key_set_owner(ctx, int(ImGuiKey_UpArrow, int32), id)
         call ui_key_set_owner(ctx, int(ImGuiKey_DownArrow, int32), id)
      endif
      if (is_multiline) then
         call ui_key_set_owner(ctx, int(ImGuiKey_PageUp, int32), id)
         call ui_key_set_owner(ctx, int(ImGuiKey_PageDown, int32), id)
      endif
      if (is_osx) call ui_key_set_owner(ctx, int(ImGuiMod_Alt, int32), id)
      if (is_multiline .and. has_state) ctx%input_text_state%scroll(2) = ctx%windows(dw)%scroll(2)
      if (is_readonly .and. has_state) ctx%input_text_state%text_len = user_len
      if (has_state) call te_cursor_clamp(ctx%input_text_state)
   endif
   if (has_state) then
      ctx%input_text_state%src_ro = is_readonly
      if (is_readonly) call copy_user_to_ro()
   endif
   if (ctx%active_id == id .and. .not. has_state) call ui_clear_active_id(ctx)
   if (ctx%active_id == id .and. ctx%io%mouse_clicked(0) .and. .not. init_make_active) clear_active_id = .true.

   render_cursor = ctx%active_id == id .or. (has_state .and. user_scroll_active)
   render_selection = .false.
   if (has_state) render_selection = (te_has_selection(ctx%input_text_state) .or. select_all) .and. render_cursor
   value_changed = .false.
   validated = .false.

   from_state = (render_cursor .or. render_selection .or. ctx%active_id == id) .and. .not. is_readonly .and. has_state
   displaying_hint = .false.
   if (present(hint)) then
      if (from_state) then
         displaying_hint = ctx%input_text_state%text_len == 0_int32 .and. .not. is_mixed
      else
         displaying_hint = user_len == 0_int32 .and. .not. is_mixed
      endif
   endif
   if (is_password .and. .not. displaying_hint) call push_password_font(ctx, pwb)

   if (has_state) then
      associate(st => ctx%input_text_state)
      st%flags = fl
      st%edited_this_frame = .false.
      st%validated_this_frame = .false.
      if (is_wordwrap .and. st%wrap_width /= wrap_width) then
         st%cursor_center_y = .true.
         st%wrap_width = wrap_width
         render_cursor = .true.
      endif
      endassociate
   endif

   ! mouse and characters
   if (ctx%active_id == id) then
      ctx%input_text_state%buf_capacity = buf_size
      ctx%input_text_state%wrap_width = wrap_width
      ctx%active_id_allow_overlap = .not. ctx%io%mouse_down(0)
      mouse_x = (ctx%io%mouse_pos(1) - frame_bb(1) - ctx%style%frame_padding(1)) + ctx%input_text_state%scroll(1)
      if (is_multiline) then
         mouse_y = ctx%io%mouse_pos(2) - ctx%windows(dw)%cursor_pos(2)
      else
         mouse_y = ctx%font_size * 0.5_c_float
      endif
      associate(st => ctx%input_text_state)
      if (select_all) then
         call te_select_all(st)
         st%selected_all_mouse_lock = .true.
      elseif (hovered .and. ctx%io%mouse_clicked_count(0) >= 2_int32 .and. .not. ctx%io%key_shift) then
         call te_click(st, ctx%atlas, ctx%font, ctx%font_size, mouse_x, mouse_y)
         multiclick = ctx%io%mouse_clicked_count(0) - 2_int32
         if (mod(multiclick, 2_int32) == 0_int32) then
            is_bol = st%cursor == 0_int32
            if (.not. is_bol) is_bol = te_getchar(st, st%cursor - 1_int32) == NL
            if (te_has_selection(st) .or. .not. is_bol) call te_on_key_pressed(st, ctx%atlas, ctx%font, ctx%font_size, &
                                                                                TE_K_WORDLEFT)
            if (.not. te_has_selection(st)) call te_prep_selection_at_cursor(st)
            st%cursor = te_move_word_right_mac(st, st%cursor)
            st%select_end = st%cursor
            call te_clamp(st)
         else
            is_eol = te_getchar(st, st%cursor) == NL
            st%wrap_width = 0.0_c_float
            call te_on_key_pressed(st, ctx%atlas, ctx%font, ctx%font_size, TE_K_LINESTART)
            call te_on_key_pressed(st, ctx%atlas, ctx%font, ctx%font_size, ior(TE_K_LINEEND, TE_K_SHIFT))
            call te_on_key_pressed(st, ctx%atlas, ctx%font, ctx%font_size, ior(TE_K_RIGHT, TE_K_SHIFT))
            st%wrap_width = wrap_width
            if (.not. is_eol .and. is_multiline) then
               swap_tmp = st%select_start
               st%select_start = st%select_end
               st%select_end = swap_tmp
               st%cursor = st%select_end
            endif
            st%cursor_follow = .false.
         endif
         call te_cursor_anim_reset(st)
      elseif (ctx%io%mouse_clicked(0) .and. .not. st%selected_all_mouse_lock) then
         if (hovered) then
            if (ctx%io%key_shift) then
               call te_drag(st, ctx%atlas, ctx%font, ctx%font_size, mouse_x, mouse_y)
            else
               call te_click(st, ctx%atlas, ctx%font, ctx%font_size, mouse_x, mouse_y)
            endif
            call te_cursor_anim_reset(st)
         endif
      elseif (ctx%io%mouse_down(0) .and. .not. st%selected_all_mouse_lock .and. &
              (ctx%io%mouse_delta(1) /= 0.0_c_float .or. ctx%io%mouse_delta(2) /= 0.0_c_float)) then
         call te_drag(st, ctx%atlas, ctx%font, ctx%font_size, mouse_x, mouse_y)
         call te_cursor_anim_reset(st)
         st%cursor_follow = .true.
      endif
      if (st%selected_all_mouse_lock .and. .not. ctx%io%mouse_down(0)) st%selected_all_mouse_lock = .false.
      endassociate
      call ui_sync_atlas(ctx)

      if (iand(fl, ImGuiInputTextFlags_AllowTabInput) /= 0_int32 .and. .not. is_readonly) then
         if (ui_shortcut(ctx, int(ImGuiKey_Tab, int32), int(ImGuiInputFlags_Repeat, int32), id)) then
            c = TAB
            if (filter_character(c, .false.)) call te_on_char_pressed(ctx%input_text_state, c)
         endif
      endif

      ignore_char_inputs = (ctx%io%key_ctrl .and. .not. ctx%io%key_alt) .or. (is_osx .and. ctx%io%key_ctrl)
      if (ctx%io%n_chars > 0_int32) then
         if (.not. ignore_char_inputs .and. .not. is_readonly .and. .not. input_requested_by_nav) then
            do k = 1_int32, ctx%io%n_chars
               c = ctx%io%chars(k)
               if (c == TAB) cycle
               if (filter_character(c, .false.)) call te_on_char_pressed(ctx%input_text_state, c)
            enddo
         endif
         ctx%io%n_chars = 0_int32
      endif
   endif

   ! keys
   revert_edit = .false.
   if (ctx%active_id == id .and. .not. ctx%active_id_is_just_activated .and. .not. clear_active_id) then
      row_count_per_page = max(int((inner_size(2) - ctx%style%frame_padding(2)) / ctx%font_size, int32), 1_int32)
      ctx%input_text_state%row_count_per_page = row_count_per_page
      k_mask = 0_int32
      if (ctx%io%key_shift) k_mask = TE_K_SHIFT
      if (is_osx) then
         is_wordmove_key_down = ctx%io%key_alt
      else
         is_wordmove_key_down = ctx%io%key_ctrl
      endif
      is_startend_key_down = is_osx .and. ctx%io%key_ctrl .and. .not. ctx%io%key_super .and. .not. ctx%io%key_alt

      is_cut = shortcut2(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_X, int32)), &
                         ior(int(ImGuiMod_Shift, int32), int(ImGuiKey_Delete, int32)), int(ImGuiInputFlags_Repeat, int32))
      is_cut = is_cut .and. .not. is_readonly .and. .not. is_password
      if (is_cut .and. is_multiline) is_cut = te_has_selection(ctx%input_text_state)
      is_copy = shortcut2(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_C, int32)), &
                          ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_Insert, int32)), 0_int32)
      is_copy = is_copy .and. .not. is_password
      if (is_copy .and. is_multiline) is_copy = te_has_selection(ctx%input_text_state)
      is_paste = shortcut2(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_V, int32)), &
                           ior(int(ImGuiMod_Shift, int32), int(ImGuiKey_Insert, int32)), int(ImGuiInputFlags_Repeat, int32))
      is_paste = is_paste .and. .not. is_readonly
      is_undo = ui_shortcut(ctx, ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_Z, int32)), int(ImGuiInputFlags_Repeat, int32), id)
      is_undo = is_undo .and. .not. is_readonly .and. is_undoable
      is_redo = shortcut2(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_Y, int32)), &
                          ior(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiMod_Shift, int32)), int(ImGuiKey_Z, int32)), &
                          int(ImGuiInputFlags_Repeat, int32))
      is_redo = is_redo .and. .not. is_readonly .and. is_undoable
      is_select_all = ui_shortcut(ctx, ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_A, int32)), 0_int32, id)
      is_enter = shortcut2(int(ImGuiKey_Enter, int32), int(ImGuiKey_KeypadEnter, int32), int(ImGuiInputFlags_Repeat, int32))
      is_ctrl_enter = shortcut2(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_Enter, int32)), &
                                ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_KeypadEnter, int32)), &
                                int(ImGuiInputFlags_Repeat, int32))
      is_shift_enter = shortcut2(ior(int(ImGuiMod_Shift, int32), int(ImGuiKey_Enter, int32)), &
                                 ior(int(ImGuiMod_Shift, int32), int(ImGuiKey_KeypadEnter, int32)), &
                                 int(ImGuiInputFlags_Repeat, int32))
      is_cancel = ui_shortcut(ctx, int(ImGuiKey_Escape, int32), int(ImGuiInputFlags_Repeat, int32), id)

      associate(st => ctx%input_text_state)
      if (key_pressed(ImGuiKey_LeftArrow)) then
         if (is_startend_key_down) then
            call on_key(ior(TE_K_LINESTART, k_mask))
         elseif (is_wordmove_key_down) then
            call on_key(ior(TE_K_WORDLEFT, k_mask))
         else
            call on_key(ior(TE_K_LEFT, k_mask))
         endif
      elseif (key_pressed(ImGuiKey_RightArrow)) then
         if (is_startend_key_down) then
            call on_key(ior(TE_K_LINEEND, k_mask))
         elseif (is_wordmove_key_down) then
            call on_key(ior(TE_K_WORDRIGHT, k_mask))
         else
            call on_key(ior(TE_K_RIGHT, k_mask))
         endif
      elseif (key_pressed(ImGuiKey_UpArrow) .and. is_multiline) then
         if (ctx%io%key_ctrl) then
            call ui_set_scroll_y(ctx, im_max(ctx%windows(dw)%scroll(2) - ctx%font_size, 0.0_c_float))
         else
            call on_key(ior(merge(TE_K_TEXTSTART, TE_K_UP, is_startend_key_down), k_mask))
         endif
      elseif (key_pressed(ImGuiKey_DownArrow) .and. is_multiline) then
         if (ctx%io%key_ctrl) then
            call ui_set_scroll_y(ctx, im_min(ctx%windows(dw)%scroll(2) + ctx%font_size, ui_get_scroll_max_y(ctx)))
         else
            call on_key(ior(merge(TE_K_TEXTEND, TE_K_DOWN, is_startend_key_down), k_mask))
         endif
      elseif (key_pressed(ImGuiKey_PageUp) .and. is_multiline) then
         call on_key(ior(TE_K_PGUP, k_mask))
         scroll_y = scroll_y - real(row_count_per_page, c_float) * ctx%font_size
      elseif (key_pressed(ImGuiKey_PageDown) .and. is_multiline) then
         call on_key(ior(TE_K_PGDOWN, k_mask))
         scroll_y = scroll_y + real(row_count_per_page, c_float) * ctx%font_size
      elseif (key_pressed(ImGuiKey_Home)) then
         call on_key(ior(merge(TE_K_TEXTSTART, TE_K_LINESTART, ctx%io%key_ctrl), k_mask))
      elseif (key_pressed(ImGuiKey_End)) then
         call on_key(ior(merge(TE_K_TEXTEND, TE_K_LINEEND, ctx%io%key_ctrl), k_mask))
      elseif (key_pressed(ImGuiKey_Delete) .and. .not. is_readonly .and. .not. is_cut) then
         if (.not. te_has_selection(st)) then
            if (is_wordmove_key_down) call on_key(ior(TE_K_WORDRIGHT, TE_K_SHIFT))
         endif
         call on_key(ior(TE_K_DELETE, k_mask))
      elseif (key_pressed(ImGuiKey_Backspace) .and. .not. is_readonly) then
         if (.not. te_has_selection(st)) then
            if (is_wordmove_key_down) then
               call on_key(ior(TE_K_WORDLEFT, TE_K_SHIFT))
            elseif (is_osx .and. ctx%io%key_ctrl .and. .not. ctx%io%key_alt .and. .not. ctx%io%key_super) then
               call on_key(ior(TE_K_LINESTART, TE_K_SHIFT))
            endif
         endif
         call on_key(ior(TE_K_BACKSPACE, k_mask))
      elseif (is_enter .or. is_ctrl_enter .or. is_shift_enter) then
         ctrl_enter_for_new_line = iand(fl, ImGuiInputTextFlags_CtrlEnterForNewLine) /= 0_int32
         is_new_line = is_multiline .and. (is_shift_enter .or. (is_enter .and. .not. ctrl_enter_for_new_line) .or. &
                                           (is_ctrl_enter .and. ctrl_enter_for_new_line))
         if (.not. is_new_line) then
            validated = .true.
            clear_active_id = .true.
            if (ctx%config_input_text_enter_keep_active .and. .not. is_multiline .and. .not. is_ctrl_enter .and. &
                .not. is_shift_enter) then
               call te_select_all(st)
               ctx%input_text_reactivate_id = id
            endif
         elseif (.not. is_readonly) then
            c = NL
            if (filter_character(c, .false.)) call te_on_char_pressed(st, c)
         endif
      elseif (is_cancel) then
         if (iand(fl, ImGuiInputTextFlags_EscapeClearsAll) /= 0_int32) then
            if (st%text_len /= 0_int32 .and. src_first_nonzero()) then
               revert_edit = .true.
            else
               render_cursor = .false.
               render_selection = .false.
               clear_active_id = .true.
            endif
         else
            clear_active_id = .true.
            revert_edit = .true.
            render_cursor = .false.
            render_selection = .false.
         endif
      elseif (is_undo .or. is_redo) then
         call on_key(merge(TE_K_UNDO, TE_K_REDO, is_undo))
         call te_clear_selection(st)
      elseif (is_select_all) then
         call te_select_all(st)
         st%cursor_follow = .true.
      elseif (is_cut .or. is_copy) then
         if (associated(ctx%set_clipboard_text)) call copy_selection_to_clipboard()
         if (is_cut) then
            if (.not. te_has_selection(st)) call te_select_all(st)
            st%cursor_follow = .true.
            ok = te_cut(st)
         endif
      elseif (is_paste) then
         call ui_get_clipboard_text(ctx, clip, has_clip)
         if (has_clip) then
            allocate(character(len=4 * len(clip) + 1) :: filtered)
            nb = 0_int32
            k = 1_int32
            do while (k <= len(clip, kind=int32))
               if (clip(k:k) == achar(0)) exit
               n8 = text_char_from_utf8(clip, k, len(clip, kind=int32), c)
               k = k + n8
               if (.not. filter_character(c, .true.)) cycle
               call te_utf8_encode(c, u8, n8)
               filtered(nb + 1:nb + n8) = u8(1:n8)
               nb = nb + n8
            enddo
            if (nb > 0_int32) then
               ok = te_paste(st, filtered, nb)
               st%cursor_follow = .true.
            endif
         endif
      endif
      render_selection = render_selection .or. (te_has_selection(st) .and. render_cursor)
      endassociate
      call ui_sync_atlas(ctx)
   endif

   ! revert, callbacks
   ap_kind = 0_int32
   ap_len = 0_int32
   if (ctx%active_id == id) then
      associate(st => ctx%input_text_state)
      if (revert_edit .and. .not. is_readonly) then
         if (iand(fl, ImGuiInputTextFlags_EscapeClearsAll) /= 0_int32) then
            ap_kind = SRC_EMPTY
            ap_len = 0_int32
            value_changed = .true.
            call te_replace(st, '', 0_int32)
         elseif (.not. state_equals_revert()) then
            ap_kind = SRC_REVERT
            ap_len = st%revert_len
            value_changed = .true.
            call te_replace(st, st%revert, st%revert_len)
         endif
      endif
      endassociate

      if (iand(fl, ior(ior(ImGuiInputTextFlags_CallbackCompletion, ImGuiInputTextFlags_CallbackHistory), &
                       ior(ImGuiInputTextFlags_CallbackEdit, ImGuiInputTextFlags_CallbackAlways))) /= 0_int32) then
         event_flag = 0_int32
         event_key = 0_int32
         ok = .false.
         if (iand(fl, ImGuiInputTextFlags_CallbackCompletion) /= 0_int32) &
            ok = ui_shortcut(ctx, int(ImGuiKey_Tab, int32), 0_int32, id)
         if (ok) then
            event_flag = ImGuiInputTextFlags_CallbackCompletion
            event_key = ImGuiKey_Tab
         elseif (iand(fl, ImGuiInputTextFlags_CallbackHistory) /= 0_int32 .and. key_pressed(ImGuiKey_UpArrow)) then
            event_flag = ImGuiInputTextFlags_CallbackHistory
            event_key = ImGuiKey_UpArrow
         elseif (iand(fl, ImGuiInputTextFlags_CallbackHistory) /= 0_int32 .and. key_pressed(ImGuiKey_DownArrow)) then
            event_flag = ImGuiInputTextFlags_CallbackHistory
            event_key = ImGuiKey_DownArrow
         elseif (iand(fl, ImGuiInputTextFlags_CallbackEdit) /= 0_int32 .and. ctx%input_text_state%edited_this_frame) then
            event_flag = ImGuiInputTextFlags_CallbackEdit
         elseif (iand(fl, ImGuiInputTextFlags_CallbackAlways) /= 0_int32) then
            event_flag = ImGuiInputTextFlags_CallbackAlways
         endif
         if (event_flag /= 0_int32 .and. present(callback)) call run_callback(event_flag, event_key)
      endif

      if (.not. is_readonly) then
         live_edit = iand(ctx%last_item_flags, ImGuiItemFlags_LiveEditOnInputText) /= 0_int32
         if (live_edit) then
            if (.not. state_equals_user(user_len) .or. &
                (is_mixed .and. (ctx%input_text_state%edited_this_frame .or. validated))) then
               ap_kind = SRC_STATE
               ap_len = ctx%input_text_state%text_len
               value_changed = .true.
            endif
         else
            value_changed = .false.
            if (validated .or. clear_active_id .or. revert_edit) &
               value_changed = .not. state_equals_user(user_len) .or. (is_mixed .and. validated)
            ap_kind = 0_int32
            ap_len = 0_int32
            if (value_changed) then
               ap_kind = SRC_STATE
               ap_len = ctx%input_text_state%text_len
            endif
         endif
      endif
   endif

   if (ctx%input_text_deactivated%id == id) then
      ok = ctx%active_id /= id .and. ui_is_item_deactivated(ctx)
      if (.not. ok) ok = ctx%active_id == id .and. iand(fl, UI_ITF_TEMP_INPUT) /= 0_int32
      if (ok .and. .not. is_readonly) then
         if (.not. deact_equals_user(user_len)) then
            ap_kind = SRC_DEACT
            ap_len = ctx%input_text_deactivated%text_len
            value_changed = .true.
         endif
      endif
      ctx%input_text_deactivated%id = 0_int32
   endif

   if (ap_kind /= 0_int32) call apply_new_text()
   user_len = user_length()

   if (ctx%active_id == id .and. clear_active_id) then
      ctx%input_text_state%edited_before = .false.
      call ui_clear_active_id(ctx)
   endif

   ! render
   if (.not. is_multiline) then
      call ui_render_nav_cursor(ctx, frame_bb, id)
      call ui_render_frame(ctx, frame_bb(1), frame_bb(2), frame_bb(3), frame_bb(4), ui_color_u32(ctx, ImGuiCol_FrameBg), &
                           .true., ctx%style%frame_rounding)
   endif
   if (is_multiline) then
      draw_pos = ctx%windows(dw)%cursor_pos
   else
      draw_pos = [frame_bb(1) + ctx%style%frame_padding(1), frame_bb(2) + ctx%style%frame_padding(2)]
   endif
   clip_rect = [frame_bb(1), frame_bb(2), frame_bb(1) + inner_size(1), frame_bb(2) + inner_size(2)]
   if (is_multiline) call rect_clip_with(clip_rect, ctx%windows(dw)%clip_rect)

   new_displaying_hint = .false.
   if (present(hint)) then
      if (from_state) then
         new_displaying_hint = ctx%input_text_state%text_len == 0_int32 .and. .not. is_mixed
      else
         new_displaying_hint = user_len == 0_int32 .and. .not. is_mixed
      endif
   endif
   if (new_displaying_hint .neqv. displaying_hint) then
      if (is_password .and. .not. displaying_hint) call pop_password_font(ctx, pwb)
      displaying_hint = new_displaying_hint
      if (is_password .and. .not. displaying_hint) call push_password_font(ctx, pwb)
   endif
   displaying_mixed = is_mixed .and. ctx%active_id /= id .and. ap_kind == 0_int32
   if (displaying_mixed) then
      disp_kind = SRC_MIXED
      disp_end = len(MIXED_VALUE_LABEL, kind=int32)
      render_cursor = .false.
      render_selection = .false.
   elseif (displaying_hint) then
      disp_kind = SRC_HINT
      disp_end = len(hint, kind=int32)
   else
      disp_kind = merge(SRC_STATE, SRC_USER, from_state)
      if (render_cursor .or. render_selection .or. ctx%active_id == id) then
         disp_end = ctx%input_text_state%text_len
      elseif (is_multiline .and. .not. is_wordwrap) then
         disp_end = -1_int32 ! found by the line index (Dear ImGui's NULL end)
      else
         disp_end = user_len
         if (disp_kind == SRC_STATE) disp_end = ctx%input_text_state%text_len
      endif
   endif

   select case (disp_kind)
   case (SRC_MIXED)
      call render_field(MIXED_VALUE_LABEL)
   case (SRC_HINT)
      call render_field(hint)
   case (SRC_STATE) ! cut at its length: Dear ImGui's TextA ends with a NUL there, which the line index finds (the
                    ! bytes past it are a grown buffer's or an earlier text's)
      call render_field(ctx%input_text_state%text(1:min(ctx%input_text_state%text_len, &
                                                        len(ctx%input_text_state%text, kind=int32))))
   case default
      if (present(buf)) then
         call render_field(buf(1:user_len))
      else
         call render_field(rbuf)
      endif
   endselect

   if (is_password .and. .not. displaying_hint) call pop_password_font(ctx, pwb)

   if (is_multiline) then
      call ui_dummy(ctx, 0.0_c_float, real(line_count, c_float) * ctx%font_size + ctx%style%frame_padding(2))
      ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ior(ImGuiItemFlags_Inputable, ImGuiItemFlags_NoTabStop))
      call ui_end_child(ctx)
      backup_item_status = ior(backup_item_status, iand(ctx%last_item_status, UI_ISF_HOVERED_WINDOW))
      call ui_end_group(ctx)
      if (ctx%last_item_id == 0_int32 .or. ctx%last_item_id /= ids_get_str(ctx%windows(dw)%ids, '#SCROLLY')) then
         ctx%last_item_id = id
         ctx%last_item_flags = backup_item_flags
         ctx%last_item_status = backup_item_status
      endif
   endif

   if (label_size(1) > 0.0_c_float) &
      call ui_render_text(ctx, frame_bb(3) + ctx%style%item_inner_spacing(1), frame_bb(2) + ctx%style%frame_padding(2), &
                          label(1:label_end), .false.)

   if (has_state .and. validated) ctx%input_text_state%validated_this_frame = .true.
   if (value_changed) call ui_mark_item_edited(ctx, id)
   if (ctx%test_engine_hook_items) & ! G3 H8
      call ctx%item_info_hook(ctx, id, label, ior(ctx%last_item_status, UI_ISF_INPUTABLE))
   if (iand(fl, ImGuiInputTextFlags_EnterReturnsTrue) /= 0_int32) then
      ret = validated
   else
      ret = value_changed
   endif

   contains
      function user_length() result(n)
      !< The caller's text's bytes (`strlen(buf)`).
      integer(int32) :: n !< Bytes.
      integer(int32) :: j !< Byte.

      if (present(buf)) then
         n = len(buf, kind=int32) ! index(buf, achar(0)) - 1 without the library's call
         do j = 1_int32, len(buf, kind=int32)
            if (buf(j:j) == achar(0)) then
               n = j - 1_int32
               exit
            endif
         enddo
      else
         n = len(rbuf, kind=int32)
      endif
      endfunction user_length

      subroutine copy_user_to_state()
      !< The caller's text copied into the edit buffer (its length already set).
      integer(int32) :: n !< Bytes.

      n = ctx%input_text_state%text_len
      if (n <= 0_int32) return
      if (present(buf)) then
         ctx%input_text_state%text(1:n) = buf(1:n)
      else
         ctx%input_text_state%text(1:n) = rbuf(1:n)
      endif
      endsubroutine copy_user_to_state

      subroutine copy_user_to_ro()
      !< A read-only field's source set to the caller's text (TextSrc = buf), NULs past its end.
      integer(int32) :: n, m !< Bytes.

      n = user_len
      m = max(n, ctx%input_text_state%text_len)
      if (present(buf)) then
         call te_set_ro_text(ctx%input_text_state, buf, n)
      else
         call te_set_ro_text(ctx%input_text_state, rbuf, n)
      endif
      if (m > n) then
         call te_set_ro_text(ctx%input_text_state, ctx%input_text_state%ro_text(1:n) // repeat(achar(0), m - n), m)
      endif
      endsubroutine copy_user_to_ro

      subroutine set_revert()
      !< TextToRevertTo: the caller's text.
      character(len=:), allocatable :: g !< Grown buffer.

      associate(st => ctx%input_text_state)
      if (.not. allocated(st%revert)) then
         allocate(character(len=max(user_len, 64_int32)) :: st%revert)
      elseif (len(st%revert, kind=int32) < user_len) then
         allocate(character(len=max(user_len, 2_int32 * len(st%revert, kind=int32))) :: g)
         call te_move_text(g, st%revert)
      endif
      if (user_len > 0_int32) then
         if (present(buf)) then
            st%revert(1:user_len) = buf(1:user_len)
         else
            st%revert(1:user_len) = rbuf(1:user_len)
         endif
      endif
      st%revert_len = user_len
      endassociate
      endsubroutine set_revert

      function state_equals_user(n) result(yes)
      !< `strcmp(state->TextSrc, buf) == 0` (the edit buffer's text against the caller's n bytes).
      integer(int32), intent(in) :: n   !< The caller's bytes.
      logical                    :: yes !< Equal.

      yes = ctx%input_text_state%text_len == n
      if (.not. yes .or. n == 0_int32) return
      if (present(buf)) then
         yes = ctx%input_text_state%text(1:n) == buf(1:n)
      else
         yes = ctx%input_text_state%text(1:n) == rbuf(1:n)
      endif
      endfunction state_equals_user

      function deact_equals_user(n) result(yes)
      !< `strcmp(InputTextDeactivatedState.TextA, buf) == 0`.
      integer(int32), intent(in) :: n   !< The caller's bytes.
      logical                    :: yes !< Equal.

      yes = ctx%input_text_deactivated%text_len == n
      if (.not. yes .or. n == 0_int32) return
      if (present(buf)) then
         yes = ctx%input_text_deactivated%text(1:n) == buf(1:n)
      else
         yes = ctx%input_text_deactivated%text(1:n) == rbuf(1:n)
      endif
      endfunction deact_equals_user

      function state_equals_revert() result(yes)
      !< `strcmp(state->TextSrc, state->TextToRevertTo.Data) == 0`.
      logical :: yes !< Equal.
      integer(int32) :: n !< Bytes.

      n = ctx%input_text_state%revert_len
      yes = ctx%input_text_state%text_len == n
      if (.not. yes .or. n == 0_int32) return
      yes = ctx%input_text_state%text(1:n) == ctx%input_text_state%revert(1:n)
      endfunction state_equals_revert

      function src_first_nonzero() result(yes)
      !< `state->TextSrc[0] != 0`.
      logical :: yes !< The text's first byte is not a NUL.

      yes = te_getchar(ctx%input_text_state, 0_int32) /= 0_int32
      endfunction src_first_nonzero

      function calc_user_text_size() result(sz)
      !< `CalcTextSize(buf)`.
      real(c_float) :: sz(2) !< Size.

      if (present(buf)) then
         sz = ui_calc_text_size(ctx, buf(1:user_len))
      else
         sz = ui_calc_text_size(ctx, rbuf)
      endif
      endfunction calc_user_text_size

      function key_pressed(key) result(yes)
      !< `IsKeyPressed(key)` (repeating, any owner).
      integer(c_int), intent(in) :: key !< Key.
      logical                    :: yes !< Pressed.

      yes = ui_is_key_pressed_ex(ctx, int(key, int32), int(ImGuiInputFlags_Repeat, int32), UI_OWNER_ANY)
      endfunction key_pressed

      function shortcut2(chord1, chord2, sflags) result(yes)
      !< `Shortcut(chord1, flags, id) || Shortcut(chord2, flags, id)`, the second asked only when the first fails.
      integer(int32), intent(in) :: chord1 !< First chord.
      integer(int32), intent(in) :: chord2 !< Second chord.
      integer(int32), intent(in) :: sflags !< `ImGuiInputFlags`.
      logical                    :: yes    !< Pressed.

      yes = ui_shortcut(ctx, chord1, sflags, id)
      if (.not. yes) yes = ui_shortcut(ctx, chord2, sflags, id)
      endfunction shortcut2

      subroutine on_key(key)
      !< `state->OnKeyPressed(key)`.
      integer(int32), intent(in) :: key !< `TE_K_*`.

      call te_on_key_pressed(ctx%input_text_state, ctx%atlas, ctx%font, ctx%font_size, key)
      endsubroutine on_key

      function filter_character(ch, from_clipboard) result(keep)
      !< `InputTextFilterCharacter`: a character kept (and maybe changed: upper case, full-width forms, the decimal
      !< point), or dropped.
      integer(int32), intent(inout) :: ch             !< Code point.
      logical,        intent(in)    :: from_clipboard !< Pasted.
      logical                       :: keep           !< Kept.
      integer(int32)                :: sf, dp         !< The state's flags, the decimal point.
      logical                       :: pass, named    !< New line or tab allowed, named filters applied.
      type(ui_input_text_callback_data) :: d          !< CharFilter's data.

      keep = .false.
      sf = ctx%input_text_state%flags
      named = .true.
      if (ch < 32_int32) then
         pass = ch == NL .and. iand(sf, UI_ITF_MULTILINE) /= 0_int32
         if (ch == NL .and. from_clipboard .and. iand(sf, UI_ITF_MULTILINE) == 0_int32) then
            ch = 32_int32
            pass = .true.
         endif
         pass = pass .or. (ch == NL .and. iand(sf, UI_ITF_MULTILINE) /= 0_int32)
         pass = pass .or. (ch == TAB .and. iand(sf, ImGuiInputTextFlags_AllowTabInput) /= 0_int32)
         if (.not. pass) return
         named = .false.
      endif
      if (.not. from_clipboard) then
         if (ch == 127_int32) return
         if (ch >= 57344_int32 .and. ch <= 63743_int32) return
      endif
      if (ch > CODEPOINT_MAX) return
      if (named .and. iand(sf, ior(ior(ior(ImGuiInputTextFlags_CharsDecimal, ImGuiInputTextFlags_CharsHexadecimal), &
                                       ior(ImGuiInputTextFlags_CharsUppercase, ImGuiInputTextFlags_CharsNoBlank)), &
                                   ior(ImGuiInputTextFlags_CharsScientific, UI_ITF_LOCALIZE_DECIMAL_POINT))) /= 0_int32) then
         dp = ctx%locale_decimal_point
         if (iand(sf, ior(ior(ImGuiInputTextFlags_CharsDecimal, ImGuiInputTextFlags_CharsScientific), &
                          UI_ITF_LOCALIZE_DECIMAL_POINT)) /= 0_int32) then
            if (ch == 46_int32 .or. ch == 44_int32) ch = dp
         endif
         if (iand(sf, ior(ior(ImGuiInputTextFlags_CharsDecimal, ImGuiInputTextFlags_CharsScientific), &
                          ImGuiInputTextFlags_CharsHexadecimal)) /= 0_int32) then
            if (ch >= 65281_int32 .and. ch <= 65374_int32) ch = ch - 65281_int32 + 33_int32
         endif
         if (iand(sf, ImGuiInputTextFlags_CharsDecimal) /= 0_int32) then
            if (.not. (ch >= 48_int32 .and. ch <= 57_int32) .and. ch /= dp .and. ch /= 45_int32 .and. ch /= 43_int32 .and. &
                ch /= 42_int32 .and. ch /= 47_int32) return
         endif
         if (iand(sf, ImGuiInputTextFlags_CharsScientific) /= 0_int32) then
            if (.not. (ch >= 48_int32 .and. ch <= 57_int32) .and. ch /= dp .and. ch /= 45_int32 .and. ch /= 43_int32 .and. &
                ch /= 42_int32 .and. ch /= 47_int32 .and. ch /= 101_int32 .and. ch /= 69_int32) return
         endif
         if (iand(sf, ImGuiInputTextFlags_CharsHexadecimal) /= 0_int32) then
            if (.not. (ch >= 48_int32 .and. ch <= 57_int32) .and. .not. (ch >= 97_int32 .and. ch <= 102_int32) .and. &
                .not. (ch >= 65_int32 .and. ch <= 70_int32)) return
         endif
         if (iand(sf, ImGuiInputTextFlags_CharsUppercase) /= 0_int32) then
            if (ch >= 97_int32 .and. ch <= 122_int32) ch = ch - 32_int32
         endif
         if (iand(sf, ImGuiInputTextFlags_CharsNoBlank) /= 0_int32) then
            if (te_is_blank_w(ch)) return
         endif
      endif
      if (iand(sf, ImGuiInputTextFlags_CallbackCharFilter) /= 0_int32 .and. present(callback)) then
         d%id = ctx%input_text_state%id
         d%flags = sf
         d%event_flag = ImGuiInputTextFlags_CallbackCharFilter
         d%event_char = iand(ch, 65535_int32)
         d%event_activated = ctx%active_id == ctx%input_text_state%id .and. ctx%active_id_is_just_activated
         d%cursor_pos = ctx%input_text_state%cursor
         d%selection_start = ctx%input_text_state%select_start
         d%selection_end = ctx%input_text_state%select_end
         if (present(user_data)) d%user_data = user_data
         if (callback(d) /= 0_int32) return
         ch = iand(d%event_char, 65535_int32)
         if (ch == 0_int32) return
      endif
      keep = .true.
      endfunction filter_character

      subroutine copy_selection_to_clipboard()
      !< Cut and copy: the selection (or the whole text) given to the clipboard.
      integer(int32) :: ib, ie !< Range.

      associate(st => ctx%input_text_state)
      if (te_has_selection(st)) then
         ib = min(st%select_start, st%select_end)
         ie = max(st%select_start, st%select_end)
      else
         ib = 0_int32
         ie = st%text_len
      endif
      if (st%src_ro) then
         call ui_set_clipboard_text(ctx, st%ro_text(ib + 1:ie))
      else
         call ui_set_clipboard_text(ctx, st%text(ib + 1:ie))
      endif
      endassociate
      endsubroutine copy_selection_to_clipboard

      subroutine run_callback(event_flag_in, event_key_in)
      !< A callback's event: the text given to it (moved, not copied), its edits read back, an edited text reconciled
      !< into one undo record.
      integer(int32), intent(in) :: event_flag_in !< Event.
      integer(int32), intent(in) :: event_key_in  !< Key.
      integer(int32)             :: r            !< Callback's result.

      associate(st => ctx%input_text_state)
      cbd%id = id
      cbd%flags = fl
      cbd%event_flag = event_flag_in
      cbd%event_activated = ctx%active_id == st%id .and. ctx%active_id_is_just_activated
      cbd%user_data = c_null_ptr
      if (present(user_data)) cbd%user_data = user_data
      ! the backup for the undo state's reconcile
      if (.not. allocated(st%cb_backup)) then
         allocate(character(len=max(st%text_len, 64_int32)) :: st%cb_backup)
      elseif (len(st%cb_backup, kind=int32) < st%text_len) then
         deallocate(st%cb_backup)
         allocate(character(len=max(st%text_len, 2_int32 * st%text_len)) :: st%cb_backup)
      endif
      if (is_readonly) then
         if (st%text_len > 0_int32) st%cb_backup(1:st%text_len) = st%ro_text(1:st%text_len)
         call te_move_text(st%ro_text, cbd%buf)
      else
         if (st%text_len > 0_int32) st%cb_backup(1:st%text_len) = st%text(1:st%text_len)
         call te_move_text(st%text, cbd%buf)
      endif
      st%cb_backup_len = st%text_len
      cbd%event_key = event_key_in
      cbd%buf_text_len = st%text_len
      cbd%buf_size = st%buf_capacity
      cbd%text_size = st%text_size
      cbd%buf_dirty = .false.
      cbd%cursor_pos = st%cursor
      cbd%selection_start = st%select_start
      cbd%selection_end = st%select_end
      endassociate
      r = callback(cbd)
      associate(st => ctx%input_text_state)
      if (is_readonly) then
         call te_move_text(cbd%buf, st%ro_text)
      else
         call te_move_text(cbd%buf, st%text)
         st%text_size = cbd%text_size
         st%buf_capacity = cbd%buf_size
      endif
      if (cbd%buf_dirty .or. cbd%cursor_pos /= st%cursor) st%cursor_follow = .true.
      st%cursor = max(0_int32, min(cbd%cursor_pos, cbd%buf_text_len))
      st%select_start = max(0_int32, min(cbd%selection_start, cbd%buf_text_len))
      st%select_end = max(0_int32, min(cbd%selection_end, cbd%buf_text_len))
      if (cbd%buf_dirty) then
         if (is_readonly) then
            call te_reconcile_undo(st%undo, st%cb_backup, st%cb_backup_len, st%ro_text, cbd%buf_text_len)
         else
            call te_reconcile_undo(st%undo, st%cb_backup, st%cb_backup_len, st%text, cbd%buf_text_len)
         endif
         st%text_len = cbd%buf_text_len
         st%edited_before = .true.
         st%edited_this_frame = .true.
         call te_cursor_anim_reset(st)
         if (is_readonly) call write_user(st%ro_text, st%text_len)
      endif
      endassociate
      endsubroutine run_callback

      subroutine apply_new_text()
      !< The text applied to the caller's buffer (`ImStrncpy`, cut to a fixed buffer; a resizable text reallocated).
      select case (ap_kind)
      case (SRC_STATE)
         call write_user(ctx%input_text_state%text, ap_len)
      case (SRC_REVERT)
         call write_user(ctx%input_text_state%revert, ap_len)
      case (SRC_DEACT)
         call write_user(ctx%input_text_deactivated%text, ap_len)
      case default
         call write_user('', 0_int32)
      endselect
      endsubroutine apply_new_text

      subroutine write_user(src, n)
      !< n bytes written to the caller's buffer.
      character(len=*), intent(in) :: src !< Text.
      integer(int32),   intent(in) :: n   !< Its bytes.
      integer(int32)               :: m   !< Bytes copied.

      if (present(buf)) then
         m = min(n + 1_int32, buf_size)
         if (m < 1_int32) return
         if (m > 1_int32) buf(1:m - 1) = src(1:m - 1)
         buf(m:m) = achar(0)
      else
         if (len(rbuf, kind=int32) /= n) then
            deallocate(rbuf)
            allocate(character(len=n) :: rbuf)
         endif
         if (n > 0_int32) rbuf(1:n) = src(1:n)
      endif
      endsubroutine write_user

      subroutine render_field(dtext)
      !< The field's text drawn: the line index, the scroll to the cursor, the selection, the text, the cursor.
      character(len=*), intent(in) :: dtext !< The text shown (its first disp_end bytes; -1: to its first NUL).
      integer(int32)               :: dend, line_n, p, p_eol, lsb, lse, sel_b, sel_e, bk, max_out !< Offsets, ...
      real(c_float) :: cursor_offset(2), draw_scroll(2), new_scroll_y, scroll_max_y !< Cursor offset, scroll, scroll limit, sizes.
      real(c_float) :: sz(2) !< Cursor offset, scroll, scroll limit, sizes.
      real(c_float) :: rect(4), rect_width, bg_offy_up, bg_offy_dn !< Selection rectangle and its parts, cursor rectangle.
      real(c_float) :: bg_eol_width, csp(2), crect(4) !< Selection rectangle and its parts, cursor rectangle.
      real(c_float)                :: inc, visible_width, text_size_y !< Scroll steps, height.
      integer(c_int32_t)           :: text_col, bg_color !< Colours.
      logical :: will_scroll_y, p_eol_is_wrap, visible !< Scrolling expected, wrapped line end, cursor shown, the end searched.
      logical :: need_end !< Scrolling expected, wrapped line end, cursor shown, the end searched.

      dend = disp_end
      need_end = dend < 0_int32
      if (need_end) then
         dend = index(dtext, achar(0), kind=int32) - 1_int32
         if (dend < 0_int32) dend = len(dtext, kind=int32)
      endif
      n0 = 0_int32
      n1 = 1_int32
      if (is_multiline) call calc_visible_lines(clip_rect, draw_pos(2), ctx%font_size, n0, n1)
      ctx%input_text_line_index%n = 0_int32
      line_count = 1_int32
      if (is_multiline) then
         will_scroll_y = .false.
         if (has_state) will_scroll_y = (ctx%input_text_state%cursor_follow .and. render_cursor) .or. &
                                        (ctx%input_text_state%cursor_center_y .and. (render_cursor .or. render_selection))
         max_out = n1 + 1_int32
         if (will_scroll_y) max_out = INT_MAX
         line_count = line_index_build(dtext, dend, need_end, max_out)
      endif
      ctx%input_text_line_index%end_offset = dend
      n1 = min(n1, line_count)
      text_size_y = real(line_count, c_float) * ctx%font_size

      cursor_offset = 0.0_c_float
      if (render_cursor .and. has_state) cursor_offset = line_index_pos_offset(dtext, dend, ctx%input_text_state%cursor)
      draw_scroll = 0.0_c_float

      if (displaying_mixed) then
         text_col = ui_color_u32(ctx, ImGuiCol_TextDisabled)
      elseif (displaying_hint) then
         text_col = ui_color_u32(ctx, ImGuiCol_TextDisabled)
      else
         text_col = ui_color_u32(ctx, ImGuiCol_Text)
      endif
      if (render_cursor .or. render_selection) then
         associate(st => ctx%input_text_state)
         st%line_count = line_count
         new_scroll_y = scroll_y
         if (render_cursor .and. st%cursor_follow) then
            if (iand(fl, ImGuiInputTextFlags_NoHorizontalScroll) == 0_int32) then
               inc = inner_size(1) * 0.25_c_float
               visible_width = inner_size(1) - ctx%style%frame_padding(1)
               if (cursor_offset(1) < st%scroll(1)) then
                  st%scroll(1) = im_trunc(im_max(0.0_c_float, cursor_offset(1) - inc))
               elseif (cursor_offset(1) - visible_width >= st%scroll(1)) then
                  st%scroll(1) = im_trunc(cursor_offset(1) - visible_width + inc)
               endif
            else
               st%scroll(1) = 0.0_c_float
            endif
            if (is_multiline) then
               if (cursor_offset(2) - ctx%font_size < scroll_y) then
                  new_scroll_y = im_max(0.0_c_float, cursor_offset(2) - ctx%font_size)
               elseif (cursor_offset(2) - (inner_size(2) - ctx%style%frame_padding(2) * 2.0_c_float) >= scroll_y) then
                  new_scroll_y = cursor_offset(2) - inner_size(2) + ctx%style%frame_padding(2) * 2.0_c_float
               endif
            endif
            st%cursor_follow = .false.
         endif
         if (st%cursor_center_y) then
            if (is_multiline) new_scroll_y = cursor_offset(2) - ctx%font_size - &
                                             (inner_size(2) * 0.5_c_float - ctx%style%frame_padding(2))
            st%cursor_center_y = .false.
            render_cursor = .false.
         endif
         if (new_scroll_y /= scroll_y) then
            scroll_max_y = im_max((text_size_y + ctx%style%frame_padding(2) * 2.0_c_float) - inner_size(2), 0.0_c_float)
            scroll_y = im_clamp(new_scroll_y, 0.0_c_float, scroll_max_y)
            draw_pos(2) = draw_pos(2) + (ctx%windows(dw)%scroll(2) - scroll_y)
            ctx%windows(dw)%scroll(2) = scroll_y
            call calc_visible_lines(clip_rect, draw_pos(2), ctx%font_size, n0, n1)
            n1 = min(n1, line_count)
         endif
         draw_scroll(1) = st%scroll(1)
         endassociate
         if (render_selection) then
            bg_color = ui_color_u32(ctx, ImGuiCol_TextSelectedBg, merge(1.0_c_float, 0.6_c_float, render_cursor))
            bg_offy_up = merge(0.0_c_float, -1.0_c_float, is_multiline)
            bg_offy_dn = merge(0.0_c_float, 2.0_c_float, is_multiline)
            bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
            bg_eol_width = im_trunc(atlas_char_advance(ctx%atlas, bk, 32_int32) * 0.50_c_float)
            sel_b = min(ctx%input_text_state%select_start, ctx%input_text_state%select_end)
            sel_e = max(ctx%input_text_state%select_start, ctx%input_text_state%select_end)
            do line_n = n0, n1 - 1_int32
               p = te_index_line_begin(ctx%input_text_line_index, line_n)
               p_eol = te_index_line_end(ctx%input_text_line_index, line_n)
               p_eol_is_wrap = .false.
               if (p_eol < dend) p_eol_is_wrap = dtext(p_eol + 1:p_eol + 1) /= achar(NL)
               if (p_eol_is_wrap) p_eol = p_eol + 1_int32
               lsb = max(sel_b, p)
               lse = min(sel_e, p_eol)
               rect_width = 0.0_c_float
               if (lsb < lse) then
                  sz = ui_calc_text_size(ctx, dtext(lsb + 1:lse))
                  rect_width = rect_width + sz(1)
               endif
               if (sel_b <= p_eol .and. sel_e > p_eol .and. .not. p_eol_is_wrap) rect_width = rect_width + bg_eol_width
               if (rect_width == 0.0_c_float) cycle
               sz = ui_calc_text_size(ctx, dtext(p + 1:lsb))
               rect(1) = draw_pos(1) - draw_scroll(1) + sz(1)
               rect(2) = draw_pos(2) - draw_scroll(2) + real(line_n, c_float) * ctx%font_size
               rect(3) = rect(1) + rect_width
               rect(4) = rect(2) + bg_offy_dn + ctx%font_size
               rect(2) = rect(2) + bg_offy_up
               call rect_clip_with(rect, clip_rect)
               call ui_dl_add_rect_filled(ctx%windows(ctx%windows(dw)%dl_window)%draw_list, rect(1), rect(2), rect(3), &
                                          rect(4), bg_color, 0.0_c_float, 0_c_int)
            enddo
         endif
      endif

      if (ctx%active_id /= id .and. iand(fl, ImGuiInputTextFlags_ElideLeft) /= 0_int32 .and. .not. render_cursor .and. &
          .not. render_selection) then
         sz = ui_calc_text_size(ctx, dtext(1:nul_end(dtext)))
         draw_pos(1) = im_min(draw_pos(1), frame_bb(3) - sz(1) - ctx%style%frame_padding(1))
      endif

      if ((is_multiline .or. dend < DISPLAY_MAX_LENGTH) .and. iand(int(text_col, int64), 4278190080_int64) /= 0_int64 .and. &
          n0 < n1) then
         call render_text(dtext(te_index_line_begin(ctx%input_text_line_index, n0) + 1: &
                                te_index_line_end(ctx%input_text_line_index, n1 - 1_int32)), &
                          draw_pos(1) - draw_scroll(1) + 0.0_c_float, &
                          draw_pos(2) - draw_scroll(2) + real(n0, c_float) * ctx%font_size, text_col)
      endif

      if (render_cursor) then
         associate(st => ctx%input_text_state)
         st%cursor_anim = st%cursor_anim + ctx%io%delta_time
         visible = .not. ctx%config_input_text_cursor_blink .or. st%cursor_anim <= 0.0_c_float
         if (.not. visible) visible = c_fmodf(st%cursor_anim, 1.20_c_float) <= 0.80_c_float
         csp = draw_pos + cursor_offset - draw_scroll
         csp = im_trunc(csp)
         crect = [csp(1), csp(2) - ctx%font_size + 1.0_c_float, csp(1) + 1.0_c_float, csp(2) - 1.0_c_float]
         if (visible .and. rect_overlaps(crect, clip_rect)) &
            call ui_dl_add_line_v(ctx%windows(ctx%windows(dw)%dl_window)%draw_list, crect(1), crect(2), crect(4), &
                                  ui_color_u32(ctx, ImGuiCol_InputTextCursor), ctx%style%input_text_cursor_size, &
                                  ImDrawFlags_StrokeInside)
         if (.not. is_readonly .and. ctx%active_id == id) then
            ctx%ime_want_visible = .true.
            ctx%ime_want_text_input = .true.
            ctx%ime_input_pos = [csp(1) - 1.0_c_float, csp(2) - ctx%font_size]
            ctx%ime_input_line_height = ctx%font_size
         endif
         endassociate
      endif
      endsubroutine render_field

      function line_index_build(dtext, dend, need_end, max_out) result(size_)
      !< `InputTextLineIndexBuild`: the lines' starts of the text shown (wrapped with WordWrap), the first max_out + 1
      !< of them stored; the lines' count.
      character(len=*), intent(in)    :: dtext    !< Text.
      integer(int32),   intent(inout) :: dend     !< Its end (found, if need_end, at its first NUL).
      logical,          intent(in)    :: need_end !< The end not known (inactive, not wrapped).
      integer(int32),   intent(in)    :: max_out  !< Offsets stored at most (minus one).
      integer(int32)                  :: size_    !< Lines.
      integer(int32)                  :: s, k     !< Offsets.
      logical                         :: trailing !< The trailing line already counted.

      size_ = 0_int32
      trailing = .false.
      if (is_wordwrap) then
         s = 0_int32
         do while (s < dend)
            if (size_ <= max_out) call te_index_push(ctx%input_text_line_index, s)
            size_ = size_ + 1_int32
            s = text_wrap_position(ctx%atlas, ctx%font, ctx%font_size, dtext, s + 1_int32, dend, wrap_width, &
                                   TEXT_WRAP_KEEP_BLANKS) - 1_int32
            if (s < dend) then
               if (dtext(s + 1:s + 1) == achar(NL)) s = s + 1_int32
            endif
         enddo
      elseif (.not. need_end) then
         s = 0_int32
         do while (s < dend)
            if (size_ <= max_out) call te_index_push(ctx%input_text_line_index, s)
            size_ = size_ + 1_int32
            k = index(dtext(s + 1:dend), achar(NL), kind=int32)
            if (k == 0_int32) then
               s = dend
            else
               s = s + k
            endif
         enddo
      else
         s = 0_int32
         do
            if (size_ <= max_out) call te_index_push(ctx%input_text_line_index, s)
            size_ = size_ + 1_int32
            k = 0_int32
            if (s < dend) k = index(dtext(s + 1:dend), achar(NL), kind=int32)
            if (k /= 0_int32) then
               s = s + k
               cycle
            endif
            s = dend
            trailing = .true.
            exit
         enddo
         dend = s
      endif
      if (size_ == 0_int32) then
         call te_index_push(ctx%input_text_line_index, 0_int32)
         size_ = size_ + 1_int32
      endif
      if (dend > 0_int32) then
         if (dtext(dend:dend) == achar(NL) .and. .not. trailing) then
            if (size_ <= max_out) call te_index_push(ctx%input_text_line_index, dend)
            size_ = size_ + 1_int32
         endif
      endif
      call ui_sync_atlas(ctx)
      endfunction line_index_build

      function line_index_pos_offset(dtext, dend, cursor_n) result(off)
      !< `InputTextLineIndexGetPosOffset`: the cursor's offset from the text's start (x in its line, y its line's
      !< bottom).
      character(len=*), intent(in) :: dtext    !< Text.
      integer(int32),   intent(in) :: dend     !< Its end.
      integer(int32),   intent(in) :: cursor_n !< Cursor.
      real(c_float)                :: off(2)   !< Offset.
      integer(int32)               :: it, lo, hi, mid, line_no, line_start !< Lower bound search, line.
      real(c_float)                :: sz(2)    !< Size.
      logical                      :: back     !< Step back one line.

      associate(ix => ctx%input_text_line_index)
      lo = 0_int32
      hi = ix%n
      do while (lo < hi)
         mid = lo + (hi - lo) / 2_int32
         if (ix%offsets(mid + 1) < cursor_n) then
            lo = mid + 1_int32
         else
            hi = mid
         endif
      enddo
      it = lo
      if (it > 0_int32) then
         back = it == ix%n
         if (.not. back) back = ix%offsets(it + 1) /= cursor_n
         if (.not. back .and. ctx%input_text_state%wrap_width > 0.0_c_float .and. &
             ctx%input_text_state%last_move_dir == TE_DIR_RIGHT .and. cursor_n > 0_int32) then
            back = dtext(cursor_n:cursor_n) /= achar(NL) .and. dtext(cursor_n:cursor_n) /= achar(0)
         endif
         if (back) it = it - 1_int32
      endif
      line_no = it
      line_start = te_index_line_begin(ix, line_no)
      endassociate
      sz = text_size(ctx%atlas, ctx%font, ctx%font_size, huge(1.0_c_float), ctx%input_text_state%wrap_width, &
                     dtext(line_start + 1:dend), flags=TEXT_WRAP_KEEP_BLANKS, iend_display=cursor_n - line_start)
      call ui_sync_atlas(ctx)
      off(1) = sz(1)
      off(2) = real(line_no + 1_int32, c_float) * ctx%font_size
      endfunction line_index_pos_offset

      subroutine render_text(text, x, y, col)
      !< `g.Font->RenderText(draw_window->DrawList, g.FontSize, pos, col, clip_rect, text, wrap_width,
      !< WrapKeepBlanks | CpuFineClip)`, the lists moved to the atlas' new texture as figure_ui_render's text does.
      character(len=*),   intent(in) :: text !< Text.
      real(c_float),      intent(in) :: x, y !< Position [pixels].
      integer(c_int32_t), intent(in) :: col  !< Colour.
      integer(int32)                 :: lw, nb0, ni0, tr, nr, kk !< List's window, counts, textures.
      integer(int32)                 :: rt(ATLAS_MAX_TEXTURES) !< Textures after each pass drawn again.

      if (ctx%font <= 0_int32) return
      lw = ctx%windows(dw)%dl_window
      nb0 = ctx%windows(lw)%draw_list%dl%nbatch
      ni0 = ctx%windows(lw)%draw_list%dl%nidx
      call text_render(ctx%atlas, ctx%windows(lw)%draw_list%dl, ctx%font, ctx%font_size, x, y, col, clip_rect, text, &
                       wrap_width, ior(TEXT_WRAP_KEEP_BLANKS, TEXT_CPU_FINE_CLIP), tr, rt, nr)
      if (tr > 0_int32) call ui_atlas_retarget(ctx, tr, lw, ni0)
      do kk = 1_int32, min(nr, ATLAS_MAX_TEXTURES)
         call ui_atlas_retarget(ctx, rt(kk), lw, ni0, restart=.true.)
      enddo
      call ui_dl_prim_done(ctx%windows(lw)%draw_list, nb0, ni0)
      call ui_sync_atlas(ctx)
      endsubroutine render_text
   endfunction ui_input_text_ex

   ! helpers

   pure function nul_end(text) result(n)
   !< `strlen`: the bytes before the first NUL.
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: n    !< Bytes.

   n = index(text, achar(0), kind=int32) - 1_int32
   if (n < 0_int32) n = len(text, kind=int32)
   endfunction nul_end

   pure subroutine calc_visible_lines(clip, pos_y, items_height, n0, n1)
   !< `CalcClipRectVisibleItemsY(clip_rect, pos, items_height, &start, &end)`.
   real(c_float),  intent(in)  :: clip(4)      !< Clip rectangle.
   real(c_float),  intent(in)  :: pos_y        !< First item's y.
   real(c_float),  intent(in)  :: items_height !< Item height.
   integer(int32), intent(out) :: n0           !< First visible.
   integer(int32), intent(out) :: n1           !< One past the last visible.
   real(c_float)               :: t            !< Ratio.
   integer(int32)              :: k            !< Ceiling.

   n0 = max(int((clip(2) - pos_y) / items_height, int32), 0_int32)
   t = (clip(4) - pos_y) / items_height
   k = int(t, int32)
   if (real(k, c_float) < t) k = k + 1_int32
   n1 = max(k, n0)
   endsubroutine calc_visible_lines

   function c_fmodf(x, y) result(r)
   !< C's `fmodf` (`ImFmod`), exact.
   real(c_float), intent(in) :: x !< Dividend.
   real(c_float), intent(in) :: y !< Divisor.
   real(c_float)             :: r !< Remainder.
   interface
      pure function fmodf(a, b) result(res) bind(C, name='fmodf')
      !< C's fmodf.
      import :: c_float
      implicit none
      real(c_float), value :: a   !< Dividend.
      real(c_float), value :: b   !< Divisor.
      real(c_float)        :: res !< Remainder.
      endfunction fmodf
   endinterface

   r = fmodf(x, y)
   endfunction c_fmodf

   ! the password font

   subroutine push_password_font(ctx, b)
   !< `PushPasswordFont`: the current bake's lookups moved out, its fallback the `*` glyph, loading disabled: every
   !< character measures and draws as `*`.
   type(ui_context),      intent(inout) :: ctx !< Context.
   type(password_backup), intent(inout) :: b   !< Backup.
   integer(int32)                       :: bk, g, f !< Bake, glyph, font.

   if (ctx%font <= 0_int32) return
   f = ctx%font
   bk = atlas_baked(ctx%atlas, f, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, 42_int32)
   b%bk = bk
   b%font_flags = ctx%atlas%font(f)%flags
   b%fallback_glyph = ctx%atlas%baked(bk)%fallback_glyph
   b%fallback_advance = ctx%atlas%baked(bk)%fallback_advance
   b%n_index = ctx%atlas%baked(bk)%n_index
   if (allocated(ctx%atlas%baked(bk)%index_advance)) call move_alloc(ctx%atlas%baked(bk)%index_advance, b%index_advance)
   if (allocated(ctx%atlas%baked(bk)%index_lookup)) call move_alloc(ctx%atlas%baked(bk)%index_lookup, b%index_lookup)
   ctx%atlas%baked(bk)%n_index = 0_int32
   ctx%atlas%font(f)%flags = ior(ctx%atlas%font(f)%flags, FONT_NO_LOAD_GLYPHS)
   ctx%atlas%baked(bk)%fallback_glyph = g
   ctx%atlas%baked(bk)%fallback_advance = ctx%atlas%baked(bk)%g_adv(g)
   b%pushed = .true.
   call ui_sync_atlas(ctx)
   endsubroutine push_password_font

   subroutine pop_password_font(ctx, b)
   !< `PopPasswordFont`: the bake's lookups and fallback back.
   type(ui_context),      intent(inout) :: ctx !< Context.
   type(password_backup), intent(inout) :: b   !< Backup.
   integer(int32)                       :: bk  !< Bake.

   if (.not. b%pushed) return
   bk = b%bk
   ctx%atlas%font(ctx%font)%flags = b%font_flags
   ctx%atlas%baked(bk)%fallback_glyph = b%fallback_glyph
   ctx%atlas%baked(bk)%fallback_advance = b%fallback_advance
   if (allocated(b%index_advance)) call move_alloc(b%index_advance, ctx%atlas%baked(bk)%index_advance)
   if (allocated(b%index_lookup)) call move_alloc(b%index_lookup, ctx%atlas%baked(bk)%index_lookup)
   ctx%atlas%baked(bk)%n_index = b%n_index
   b%pushed = .false.
   endsubroutine pop_password_font
endmodule figure_ui_widgets_text
