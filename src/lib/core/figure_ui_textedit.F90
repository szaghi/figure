!< figure_ui_textedit, the text input's editing state machine: stb_textedit's behaviour over a UTF-8 byte buffer.
module figure_ui_textedit
!< figure_ui_textedit, the text input's editing state machine: stb_textedit's behaviour over a UTF-8 byte buffer.
!<
!< szaghi/figure#15 P20, Implementation B of the core. Dear ImGui 1.93's `ImGuiInputTextState` and its copy of
!< stb_textedit (imstb_textedit.h with Dear ImGui's changes, the wrapper functions of imgui_widgets.cpp), ported to
!< the same numbers:
!<
!< - `ui_text_state`: the edited text (`TextA`, a byte buffer: a `character` scalar grown by doubling and kept, its
!<   first `text_len` bytes the text; positions are 0-based byte offsets, as Dear ImGui's), the text to revert to,
!<   the field's scroll, cursor animation and flags, and stb's state: the cursor, the selection's two ends (start may
!<   be after end), the insert mode, the preferred x of vertical moves, and the undo state (`ui_text_undo`, stb's
!<   `StbUndoState` with its limits: 99 records, 999 bytes, the undo records growing from the front and the redo ones
!<   from the back of the same arrays);
!< - the keys (`te_key`, `stb_textedit_key`): moves by character, word (Dear ImGui's `is_word_boundary_from_right`
!<   and `..._from_left` on code points: blanks and its separator list; Windows' word right, or macOS' with `osx`),
!<   line (the start and end of the line, or of the wrapped line when the text wraps), page and text, each with Shift
!<   selecting; delete and backspace of a code point or the selection; undo and redo; `te_text` inserts typed text
!<   (over the selection, or over a character in insert mode); `te_click` and `te_drag` place the cursor at a point
!<   (`stb_text_locate_coord`), `te_paste`, `te_cut`, `te_replace` (`stb_textedit_replace`: the whole text in one undo
!<   record);
!< - the buffer's edits (`STB_TEXTEDIT_DELETECHARS`, `STB_TEXTEDIT_INSERTCHARS`): an insertion beyond the capacity of
!<   a fixed buffer cut at the last whole code point, a resizable buffer grown as Dear ImGui grows it;
!< - `te_reconcile_undo` (`InputTextReconcileUndoState`: one undo record for a text changed from outside),
!<   `te_deactivate_hook` (`InputTextDeactivateHook`: the text kept for the frame after a deactivation);
!< - `ui_text_index` (`ImGuiTextIndex`, the lines' starts of a multi-line field, kept and grown).
!<
!< The text is measured with the font of the field (`at`, `fnt`, `fsize`: the atlas, the font and its size, as
!< `g.Font`, `g.FontSize`): a character's advance (`STB_TEXTEDIT_GETWIDTH`), a row's layout
!< (`STB_TEXTEDIT_LAYOUTROW`, wrapped at the state's `wrap_width`) and the wrap positions through figure_ui_font, in
!< `real(c_float)` and Dear ImGui's order. A read-only field reads the caller's text (`TextSrc`): its copy is kept in
!< `ro_text` and `src_ro` selects it, so the edit buffer (`TextA`) is left as Dear ImGui leaves it.
!<
!< The texts (`character(len=:)` scalars) are moved by `te_move_text`, not by `move_alloc`: with nvfortran 26.9 a
!< deferred-length character scalar allocated by a typed ALLOCATE (`allocate(character(len=n) :: g)`) and then moved
!< by `move_alloc(g, to)` gives `to` a wrong length (its old one, 0, or garbage; -O0 and -O2), so a buffer grown that
!< way kept its old length and the next growth copied only that many bytes, the text past them uninitialised
!< (figure_test_hub_text_paths' second typing past the capacity, the draw lists and the text differing run to run).
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiInputTextFlags_Password, ImGuiInputTextFlags_CallbackResize, &
                                ImGuiInputTextFlags_ReadOnly
use figure_ui_atlas, only : font_atlas, atlas_baked, atlas_char_advance
use figure_ui_font, only : text_char_from_utf8, text_size, text_wrap_position, TEXT_WRAP_KEEP_BLANKS, TEXT_STOP_ON_NEW_LINE

implicit none
private
public :: ui_text_state, ui_text_undo, ui_text_deactivated, ui_text_index
public :: te_initialize, te_clear_state, te_key, te_text, te_click, te_drag, te_cut, te_paste, te_replace, te_clamp
public :: te_on_key_pressed, te_on_char_pressed, te_cursor_anim_reset, te_cursor_clamp, te_has_selection
public :: te_clear_selection, te_select_all, te_set_selection, te_prep_selection_at_cursor, te_move_word_right_mac
public :: te_reconcile_undo, te_deactivate_hook, te_getchar, te_strlen, te_ensure, te_set_text, te_set_ro_text
public :: te_move_text
public :: te_insert_chars, te_delete_chars, te_create_undo, te_reload_select_all, te_reload_keep_selection
public :: te_reload_move_to_end, te_index_push, te_index_line_begin, te_index_line_end
public :: te_utf8_encode, te_prev_codepoint, te_valid_codepoint_end, te_is_blank_w
public :: TE_K_LEFT, TE_K_RIGHT, TE_K_UP, TE_K_DOWN, TE_K_LINESTART, TE_K_LINEEND, TE_K_TEXTSTART, TE_K_TEXTEND
public :: TE_K_DELETE, TE_K_BACKSPACE, TE_K_UNDO, TE_K_REDO, TE_K_WORDLEFT, TE_K_WORDRIGHT, TE_K_PGUP, TE_K_PGDOWN
public :: TE_K_SHIFT, TE_UNDO_STATE_COUNT, TE_UNDO_CHAR_COUNT, TE_DIR_LEFT, TE_DIR_RIGHT

integer(int32), parameter :: TE_K_LEFT = 2097152_int32      !< STB_TEXTEDIT_K_LEFT (0x200000).
integer(int32), parameter :: TE_K_RIGHT = 2097153_int32     !< STB_TEXTEDIT_K_RIGHT.
integer(int32), parameter :: TE_K_UP = 2097154_int32        !< STB_TEXTEDIT_K_UP.
integer(int32), parameter :: TE_K_DOWN = 2097155_int32      !< STB_TEXTEDIT_K_DOWN.
integer(int32), parameter :: TE_K_LINESTART = 2097156_int32 !< STB_TEXTEDIT_K_LINESTART.
integer(int32), parameter :: TE_K_LINEEND = 2097157_int32   !< STB_TEXTEDIT_K_LINEEND.
integer(int32), parameter :: TE_K_TEXTSTART = 2097158_int32 !< STB_TEXTEDIT_K_TEXTSTART.
integer(int32), parameter :: TE_K_TEXTEND = 2097159_int32   !< STB_TEXTEDIT_K_TEXTEND.
integer(int32), parameter :: TE_K_DELETE = 2097160_int32    !< STB_TEXTEDIT_K_DELETE.
integer(int32), parameter :: TE_K_BACKSPACE = 2097161_int32 !< STB_TEXTEDIT_K_BACKSPACE.
integer(int32), parameter :: TE_K_UNDO = 2097162_int32      !< STB_TEXTEDIT_K_UNDO.
integer(int32), parameter :: TE_K_REDO = 2097163_int32      !< STB_TEXTEDIT_K_REDO.
integer(int32), parameter :: TE_K_WORDLEFT = 2097164_int32  !< STB_TEXTEDIT_K_WORDLEFT.
integer(int32), parameter :: TE_K_WORDRIGHT = 2097165_int32 !< STB_TEXTEDIT_K_WORDRIGHT.
integer(int32), parameter :: TE_K_PGUP = 2097166_int32      !< STB_TEXTEDIT_K_PGUP.
integer(int32), parameter :: TE_K_PGDOWN = 2097167_int32    !< STB_TEXTEDIT_K_PGDOWN.
integer(int32), parameter :: TE_K_SHIFT = 4194304_int32     !< STB_TEXTEDIT_K_SHIFT (0x400000).
integer(int32), parameter :: TE_UNDO_STATE_COUNT = 99_int32 !< IMSTB_TEXTEDIT_UNDOSTATECOUNT.
integer(int32), parameter :: TE_UNDO_CHAR_COUNT = 999_int32 !< IMSTB_TEXTEDIT_UNDOCHARCOUNT.
integer(int32), parameter :: TE_DIR_LEFT = 0_int32          !< ImGuiDir_Left.
integer(int32), parameter :: TE_DIR_RIGHT = 1_int32         !< ImGuiDir_Right.
integer(int32), parameter :: NL = 10_int32                  !< New line.
integer(int32), parameter :: INVALID_CP = 65533_int32       !< IM_UNICODE_CODEPOINT_INVALID.
integer(int32), parameter :: INT_MAX = huge(1_int32)        !< INT_MAX.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float)    !< FLT_MAX.
real(c_float),  parameter :: WIDTH_NEWLINE = -1.0_c_float   !< IMSTB_TEXTEDIT_GETWIDTH_NEWLINE.
integer(c_int), parameter :: ROW_FLAGS = ior(TEXT_STOP_ON_NEW_LINE, TEXT_WRAP_KEEP_BLANKS) !< A row's layout flags.

type :: ui_text_undo
   !< stb's undo state (`StbUndoState`): records 0 to undo_point - 1 are undos, redo_point to 98 redos; their bytes in
   !< `chars`, the undos' from the front (0 to undo_char_point - 1), the redos' from the back (redo_char_point to 998).
   integer(int32)              :: rec_where(0:TE_UNDO_STATE_COUNT - 1) = 0_int32   !< A record's position.
   integer(int32)              :: rec_insert(0:TE_UNDO_STATE_COUNT - 1) = 0_int32  !< ... bytes it inserts.
   integer(int32)              :: rec_delete(0:TE_UNDO_STATE_COUNT - 1) = 0_int32  !< ... bytes it deletes.
   integer(int32)              :: rec_storage(0:TE_UNDO_STATE_COUNT - 1) = 0_int32 !< ... its bytes' offset (-1: none).
   character(len=TE_UNDO_CHAR_COUNT) :: chars = ''        !< The bytes (`undo_char`).
   integer(int32)              :: undo_point = 0_int32      !< Undo records.
   integer(int32)              :: redo_point = 0_int32      !< The first redo record.
   integer(int32)              :: undo_char_point = 0_int32 !< Undo bytes.
   integer(int32)              :: redo_char_point = 0_int32 !< The first redo byte.
endtype ui_text_undo

type :: ui_text_state
   !< A text field's edit state (`ImGuiInputTextState` with its `STB_TexteditState`): one per context, owned by the
   !< active text field.
   integer(int32)                :: id = 0_int32            !< ID of the field owning it.
   integer(int32)                :: flags = 0_int32         !< The field's `ImGuiInputTextFlags`.
   integer(int32)                :: text_len = 0_int32      !< TextLen: bytes of the text.
   integer(int32)                :: text_size = 0_int32     !< TextA.Size: the buffer's size (text, NUL, room).
   character(len=:), allocatable :: text                   !< TextA: the text in its first text_len bytes.
   character(len=:), allocatable :: ro_text                !< A read-only field's text (TextSrc), text_len bytes.
   logical                       :: src_ro = .false.        !< The source is ro_text (a read-only field).
   character(len=:), allocatable :: revert                 !< TextToRevertTo: the text when activated.
   integer(int32)                :: revert_len = 0_int32    !< ... its bytes (TextToRevertTo.Size - 1).
   character(len=:), allocatable :: cb_backup              !< CallbackTextBackup.
   integer(int32)                :: cb_backup_len = 0_int32 !< ... its bytes.
   integer(int32)                :: buf_capacity = 0_int32  !< BufCapacity: the caller's buffer size (with its NUL).
   real(c_float)                 :: scroll(2) = 0.0_c_float !< Scroll: x managed here, y the child window's [pixels].
   integer(int32)                :: line_count = 0_int32    !< LineCount.
   real(c_float)                 :: wrap_width = 0.0_c_float !< WrapWidth [pixels] (0: no wrapping).
   real(c_float)                 :: cursor_anim = 0.0_c_float !< CursorAnim: the blink's timer [s].
   logical                       :: cursor_follow = .false.  !< CursorFollow: scroll to the cursor.
   logical                       :: cursor_center_y = .false. !< CursorCenterY.
   logical                       :: selected_all_mouse_lock = .false. !< SelectedAllMouseLock.
   logical                       :: edited_before = .false.  !< EditedBefore: edited since activated.
   logical                       :: edited_this_frame = .false. !< EditedThisFrame.
   logical                       :: validated_this_frame = .false. !< ValidatedThisFrame.
   logical                       :: want_reload_user_buf = .false. !< WantReloadUserBuf.
   integer(int32)                :: last_move_dir = TE_DIR_LEFT !< LastMoveDirectionLR (`ImGuiDir`).
   integer(int32)                :: reload_selection_start = 0_int32 !< ReloadSelectionStart.
   integer(int32)                :: reload_selection_end = 0_int32 !< ReloadSelectionEnd.
   logical                       :: osx = .false.           !< io.ConfigMacOSXBehaviors (word moves).
   ! stb
   integer(int32)                :: cursor = 0_int32         !< cursor.
   integer(int32)                :: select_start = 0_int32   !< select_start.
   integer(int32)                :: select_end = 0_int32     !< select_end.
   integer(int32)                :: insert_mode = 0_int32    !< insert_mode (overwrite).
   integer(int32)                :: row_count_per_page = 0_int32 !< row_count_per_page.
   logical                       :: initialized = .false.    !< initialized.
   logical                       :: has_preferred_x = .false. !< has_preferred_x.
   logical                       :: single_line = .false.    !< single_line.
   real(c_float)                 :: preferred_x = 0.0_c_float !< preferred_x [pixels].
   type(ui_text_undo)            :: undo                     !< undostate.
endtype ui_text_state

type :: ui_text_deactivated
   !< `ImGuiInputTextDeactivatedState`: a field's text kept for the frame after it lost the active ID with edits.
   integer(int32)                :: id = 0_int32          !< ID (0: none).
   integer(int32)                :: elapse_frame = 0_int32 !< ElapseFrame.
   character(len=:), allocatable :: text                 !< TextA.
   integer(int32)                :: text_len = 0_int32    !< ... its bytes.
endtype ui_text_deactivated

type :: ui_text_index
   !< `ImGuiTextIndex`: the 0-based offsets of the lines' starts, `offsets(1:n)`, and the text's end.
   integer(int32), allocatable :: offsets(:)          !< Offsets.
   integer(int32)              :: n = 0_int32          !< Offsets.Size.
   integer(int32)              :: end_offset = 0_int32 !< EndOffset.
endtype ui_text_index

type :: te_row
   !< `StbTexteditRow`.
   real(c_float)  :: x0 = 0.0_c_float, x1 = 0.0_c_float !< Start and end x.
   real(c_float)  :: baseline_y_delta = 0.0_c_float     !< Baseline from the previous row's.
   real(c_float)  :: ymin = 0.0_c_float, ymax = 0.0_c_float !< Height above and below the baseline.
   integer(int32) :: num_chars = 0_int32                !< Bytes.
endtype te_row

type :: te_find
   !< `StbFindState`.
   real(c_float)  :: x = 0.0_c_float, y = 0.0_c_float !< Position of the character.
   real(c_float)  :: height = 0.0_c_float            !< Line's height.
   integer(int32) :: first_char = 0_int32             !< Row's first byte.
   integer(int32) :: length = 0_int32                 !< Row's bytes.
   integer(int32) :: prev_first = 0_int32             !< Previous row's first byte.
endtype te_find

contains
   ! the buffer

   subroutine te_ensure(st, n)
   !< The edit buffer able to hold n bytes (grown by doubling, its bytes kept). The whole old buffer is copied, as
   !< `ImVector::resize` copies its own size: `text_len` may exceed it (a read-only field sets it to the caller's
   !< length, its text staying in the caller's buffer), and copying `text_len` bytes ran past both buffers.
   type(ui_text_state), intent(inout) :: st !< State.
   integer(int32),      intent(in)    :: n  !< Bytes needed.
   character(len=:), allocatable      :: g  !< Grown buffer.
   integer(int32)                     :: c  !< New capacity.

   if (allocated(st%text)) then
      if (len(st%text, kind=int32) >= n) return
      c = max(n, 2_int32 * len(st%text, kind=int32))
      allocate(character(len=c) :: g)
      g(1:len(st%text)) = st%text
      call te_move_text(g, st%text)
   else
      allocate(character(len=max(n, 64_int32)) :: st%text)
   endif
   endsubroutine te_ensure

   subroutine te_move_text(from, to)
   !< `move_alloc(from, to)` of a text: `to` the allocation (and length) `from` had, `from` deallocated. With nvfortran a
   !< copy (its `move_alloc` can give `to` a wrong length, the module's header says when): one allocation and copy, as
   !< the buffers grow by doubling or move once per callback event.
   character(len=:), allocatable, intent(inout) :: from !< Moved from.
   character(len=:), allocatable, intent(inout) :: to   !< Moved to.

#if defined(__NVCOMPILER)
   if (allocated(to)) deallocate(to)
   if (.not. allocated(from)) return
   allocate(character(len=len(from)) :: to)
   to = from
   deallocate(from)
#else
   call move_alloc(from, to) ! nvf-ok: not nvfortran (the #else of __NVCOMPILER)
#endif
   endsubroutine te_move_text

   subroutine te_set_text(st, text, n)
   !< The edit buffer set to a text (its size `TextA.resize(n + 1)` kept by the caller).
   type(ui_text_state), intent(inout) :: st   !< State.
   character(len=*),    intent(in)    :: text !< Text.
   integer(int32),      intent(in)    :: n    !< Its bytes.

   call te_ensure(st, n + 1_int32)
   st%text(1:n) = text(1:n)
   st%text_len = n
   endsubroutine te_set_text

   subroutine te_set_ro_text(st, text, n)
   !< A read-only field's text set as the source (TextSrc = buf).
   type(ui_text_state), intent(inout) :: st   !< State.
   character(len=*),    intent(in)    :: text !< Text.
   integer(int32),      intent(in)    :: n    !< Its bytes.
   character(len=:), allocatable      :: g    !< Grown buffer.

   if (.not. allocated(st%ro_text)) then
      allocate(character(len=max(n, 64_int32)) :: st%ro_text)
   elseif (len(st%ro_text, kind=int32) < n) then
      allocate(character(len=max(n, 2_int32 * len(st%ro_text, kind=int32))) :: g)
      call te_move_text(g, st%ro_text)
   endif
   st%ro_text(1:n) = text(1:n)
   endsubroutine te_set_ro_text

   pure function te_strlen(st) result(n)
   !< `STB_TEXTEDIT_STRINGLEN`.
   type(ui_text_state), intent(in) :: st !< State.
   integer(int32)                  :: n  !< Bytes.

   n = st%text_len
   endfunction te_strlen

   pure function te_getchar(st, i) result(c)
   !< `STB_TEXTEDIT_GETCHAR`: the source's byte at offset i (0-255), 0 (its NUL) at and after the end.
   type(ui_text_state), intent(in) :: st !< State.
   integer(int32),      intent(in) :: i  !< Offset (0-based).
   integer(int32)                  :: c  !< Byte.

   c = 0_int32
   if (i < 0_int32 .or. i >= st%text_len) return
   if (st%src_ro) then
      c = iand(ichar(st%ro_text(i + 1:i + 1), int32), 255_int32)
   else
      c = iand(ichar(st%text(i + 1:i + 1), int32), 255_int32)
   endif
   endfunction te_getchar

   function src_decode(st, i, c) result(n)
   !< The source's code point at offset i (`ImTextCharFromUtf8` with the text's end): its bytes.
   type(ui_text_state), intent(in)  :: st !< State.
   integer(int32),      intent(in)  :: i  !< Offset (0-based).
   integer(int32),      intent(out) :: c  !< Code point.
   integer(int32)                   :: n  !< Bytes.

   if (st%src_ro) then
      n = text_char_from_utf8(st%ro_text, i + 1_int32, st%text_len, c)
   else
      n = text_char_from_utf8(st%text, i + 1_int32, st%text_len, c)
   endif
   endfunction src_decode

   function src_size(st, at, fnt, fsize, i0, i1, wrap_width, flags, remaining) result(sz)
   !< `ImFontCalcTextSizeEx` of the source from offset i0, measured to offset i1 (excluded), the text's end being its
   !< whole length: the size, and the first offset not measured (`out_remaining`).
   type(ui_text_state), intent(in)            :: st         !< State.
   type(font_atlas),    intent(inout)         :: at         !< Atlas.
   integer(int32),      intent(in)            :: fnt        !< Font.
   real(c_float),       intent(in)            :: fsize      !< Font size [pixels].
   integer(int32),      intent(in)            :: i0         !< First offset.
   integer(int32),      intent(in)            :: i1         !< Offset where the measure stops.
   real(c_float),       intent(in)            :: wrap_width !< Wrap width (0: none).
   integer(c_int),      intent(in)            :: flags      !< `TEXT_*` flags.
   integer(int32),      intent(out), optional :: remaining  !< First offset not measured.
   real(c_float)                              :: sz(2)      !< Size.
   integer(int32)                             :: r          !< Remaining, relative.

   if (st%src_ro) then
      sz = text_size(at, fnt, fsize, FLT_MAX, wrap_width, st%ro_text(i0 + 1:st%text_len), r, flags, i1 - i0)
   else
      sz = text_size(at, fnt, fsize, FLT_MAX, wrap_width, st%text(i0 + 1:st%text_len), r, flags, i1 - i0)
   endif
   if (present(remaining)) remaining = i0 + r - 1_int32
   endfunction src_size

   function src_wrap(st, at, fnt, fsize, p) result(eol)
   !< `ImFontCalcWordWrapPositionEx(font, size, p, text_end, WrapWidth, WrapKeepBlanks)` on the source: the offset
   !< where the line from offset p wraps.
   type(ui_text_state), intent(in)    :: st    !< State.
   type(font_atlas),    intent(inout) :: at    !< Atlas.
   integer(int32),      intent(in)    :: fnt   !< Font.
   real(c_float),       intent(in)    :: fsize !< Font size [pixels].
   integer(int32),      intent(in)    :: p     !< Offset.
   integer(int32)                     :: eol   !< Wrap offset.

   if (st%src_ro) then
      eol = text_wrap_position(at, fnt, fsize, st%ro_text, p + 1_int32, st%text_len, st%wrap_width, TEXT_WRAP_KEEP_BLANKS)
   else
      eol = text_wrap_position(at, fnt, fsize, st%text, p + 1_int32, st%text_len, st%wrap_width, TEXT_WRAP_KEEP_BLANKS)
   endif
   eol = eol - 1_int32
   endfunction src_wrap

   function getwidth(st, at, fnt, fsize, line_start, char_idx) result(w)
   !< `STB_TEXTEDIT_GETWIDTH`: the advance of the code point at line_start + char_idx (-1 for a new line).
   type(ui_text_state), intent(in)    :: st         !< State.
   type(font_atlas),    intent(inout) :: at         !< Atlas.
   integer(int32),      intent(in)    :: fnt        !< Font.
   real(c_float),       intent(in)    :: fsize      !< Font size [pixels].
   integer(int32),      intent(in)    :: line_start !< Row's first offset.
   integer(int32),      intent(in)    :: char_idx   !< Offset in the row.
   real(c_float)                      :: w          !< Width [pixels].
   integer(int32)                     :: c, n, bk   !< Code point, bytes, bake.

   n = src_decode(st, line_start + char_idx, c)
   if (iand(c, 65535_int32) == NL) then
      w = WIDTH_NEWLINE
      return
   endif
   bk = atlas_baked(at, fnt, fsize)
   w = atlas_char_advance(at, bk, iand(c, 65535_int32)) * (fsize / at%baked(bk)%size)
   endfunction getwidth

   subroutine layout_row(st, at, fnt, fsize, line_start, r)
   !< `STB_TEXTEDIT_LAYOUTROW`: the row starting at line_start (to its new line or wrap).
   type(ui_text_state), intent(in)    :: st         !< State.
   type(font_atlas),    intent(inout) :: at         !< Atlas.
   integer(int32),      intent(in)    :: fnt        !< Font.
   real(c_float),       intent(in)    :: fsize      !< Font size [pixels].
   integer(int32),      intent(in)    :: line_start !< Row's first offset.
   type(te_row),        intent(out)   :: r          !< Row.
   real(c_float)                      :: sz(2)      !< Size.
   integer(int32)                     :: rem        !< First offset after the row.

   sz = src_size(st, at, fnt, fsize, line_start, st%text_len, st%wrap_width, ROW_FLAGS, rem)
   r%x0 = 0.0_c_float
   r%x1 = sz(1)
   r%baseline_y_delta = sz(2)
   r%ymin = 0.0_c_float
   r%ymax = sz(2)
   r%num_chars = rem - line_start
   endsubroutine layout_row

   function next_index(st, i) result(j)
   !< `IMSTB_TEXTEDIT_GETNEXTCHARINDEX`: the next code point's offset (text_len + 1 past the end).
   type(ui_text_state), intent(in) :: st !< State.
   integer(int32),      intent(in) :: i  !< Offset.
   integer(int32)                  :: j  !< Next offset.
   integer(int32)                  :: c  !< Code point.

   if (i >= st%text_len) then
      j = st%text_len + 1_int32
      return
   endif
   j = i + src_decode(st, i, c)
   endfunction next_index

   pure function prev_index(st, i) result(j)
   !< `IMSTB_TEXTEDIT_GETPREVCHARINDEX`: the previous code point's offset (-1 before the start).
   type(ui_text_state), intent(in) :: st !< State.
   integer(int32),      intent(in) :: i  !< Offset.
   integer(int32)                  :: j  !< Previous offset.

   if (i <= 0_int32) then
      j = -1_int32
      return
   endif
   j = i
   do while (j > 0_int32)
      j = j - 1_int32
      if (iand(te_getchar(st, j), 192_int32) /= 128_int32) return
   enddo
   j = 0_int32
   endfunction prev_index

   ! UTF-8 helpers

   pure function te_prev_codepoint(text, i) result(j)
   !< `ImTextFindPreviousUtf8Codepoint(text, text + i)`: the offset of the code point before offset i (0 at the start).
   character(len=*), intent(in) :: text !< Text.
   integer(int32),   intent(in) :: i    !< Offset (0-based).
   integer(int32)               :: j    !< Offset.

   j = i
   do while (j > 0_int32)
      j = j - 1_int32
      if (iand(ichar(text(j + 1:j + 1), int32), 192_int32) /= 128_int32) return
   enddo
   j = 0_int32
   endfunction te_prev_codepoint

   function te_valid_codepoint_end(text, n, p) result(q)
   !< `ImTextFindValidUtf8CodepointEnd(text, text + n, text + p)`: p, or the start of the code point it cuts.
   character(len=*), intent(in) :: text !< Text.
   integer(int32),   intent(in) :: n    !< Its bytes.
   integer(int32),   intent(in) :: p    !< Offset (0-based).
   integer(int32)               :: q    !< Offset.
   integer(int32)               :: prev, c, k !< Previous code point, its value, its bytes.

   if (p <= 0_int32) then
      q = 0_int32
      return
   endif
   prev = te_prev_codepoint(text, p)
   k = text_char_from_utf8(text, prev + 1_int32, n, c)
   if (c /= INVALID_CP .and. k <= p - prev) then
      q = p
   else
      q = prev
   endif
   endfunction te_valid_codepoint_end

   pure subroutine te_utf8_encode(c, buf, n)
   !< `ImTextCharToUtf8`: a code point's UTF-8 bytes (none above U+10FFFF).
   integer(int32),   intent(in)  :: c   !< Code point.
   character(len=4), intent(out) :: buf !< Bytes.
   integer(int32),   intent(out) :: n   !< Bytes written.

   buf = ''
   if (c < 128_int32) then
      buf(1:1) = achar(c)
      n = 1_int32
   elseif (c < 2048_int32) then
      buf(1:1) = achar(192_int32 + ishft(c, -6))
      buf(2:2) = achar(128_int32 + iand(c, 63_int32))
      n = 2_int32
   elseif (c < 65536_int32) then
      buf(1:1) = achar(224_int32 + ishft(c, -12))
      buf(2:2) = achar(128_int32 + iand(ishft(c, -6), 63_int32))
      buf(3:3) = achar(128_int32 + iand(c, 63_int32))
      n = 3_int32
   elseif (c <= 1114111_int32) then
      buf(1:1) = achar(240_int32 + ishft(c, -18))
      buf(2:2) = achar(128_int32 + iand(ishft(c, -12), 63_int32))
      buf(3:3) = achar(128_int32 + iand(ishft(c, -6), 63_int32))
      buf(4:4) = achar(128_int32 + iand(c, 63_int32))
      n = 4_int32
   else
      n = 0_int32
   endif
   endsubroutine te_utf8_encode

   elemental function te_is_blank_w(c) result(yes)
   !< `ImCharIsBlankW`: space, tab, U+3000.
   integer(int32), intent(in) :: c   !< Code point.
   logical                    :: yes !< Blank.

   yes = c == 32_int32 .or. c == 9_int32 .or. c == 12288_int32
   endfunction te_is_blank_w

   elemental function is_separator_w(c) result(yes)
   !< `ImCharIsSeparatorW`: Dear ImGui's word separators (ASCII punctuation and their CJK and full-width forms, new
   !< lines).
   integer(int32), intent(in) :: c   !< Code point.
   logical                    :: yes !< Separator.
   integer(int32), parameter  :: SEP(27) = [44, 12289, 46, 12290, 59, 65307, 40, 65288, 41, 65289, 123, 65371, 125, &
                                            65373, 91, 12300, 93, 12301, 124, 65372, 33, 65281, 92, 65509, 47, 12539, &
                                            65295] !< The list (`separator_list` without its new lines).

   yes = any(SEP == c) .or. c == 10_int32 .or. c == 13_int32
   endfunction is_separator_w

   ! words and lines

   function word_boundary_from_right(st, idx) result(yes)
   !< `is_word_boundary_from_right`: a word starts at idx (never in a password field).
   type(ui_text_state), intent(in) :: st  !< State.
   integer(int32),      intent(in) :: idx !< Offset.
   logical                         :: yes !< Boundary.
   integer(int32)                  :: pc, cc, n !< Previous and current code points, bytes.
   logical                         :: pw, ps, cw, cs !< Classes.

   yes = .false.
   if (iand(st%flags, ImGuiInputTextFlags_Password) /= 0_int32 .or. idx <= 0_int32) return
   n = src_decode(st, idx, cc)
   n = src_decode(st, prev_index(st, idx), pc)
   pw = te_is_blank_w(pc)
   ps = is_separator_w(pc)
   cw = te_is_blank_w(cc)
   cs = is_separator_w(cc)
   yes = ((pw .or. ps) .and. .not. (cs .or. cw)) .or. (cs .and. .not. ps)
   endfunction word_boundary_from_right

   function word_boundary_from_left(st, idx) result(yes)
   !< `is_word_boundary_from_left`: a word ends at idx (never in a password field).
   type(ui_text_state), intent(in) :: st  !< State.
   integer(int32),      intent(in) :: idx !< Offset.
   logical                         :: yes !< Boundary.
   integer(int32)                  :: pc, cc, n !< Code points (as Dear ImGui names them), bytes.
   logical                         :: pw, ps, cw, cs !< Classes.

   yes = .false.
   if (iand(st%flags, ImGuiInputTextFlags_Password) /= 0_int32 .or. idx <= 0_int32) return
   n = src_decode(st, idx, pc)
   n = src_decode(st, prev_index(st, idx), cc)
   pw = te_is_blank_w(pc)
   ps = is_separator_w(pc)
   cw = te_is_blank_w(cc)
   cs = is_separator_w(cc)
   yes = (pw .and. .not. (cs .or. cw)) .or. (cs .and. .not. ps)
   endfunction word_boundary_from_left

   function move_word_left(st, idx_in) result(idx)
   !< `STB_TEXTEDIT_MOVEWORDLEFT_IMPL`.
   type(ui_text_state), intent(in) :: st     !< State.
   integer(int32),      intent(in) :: idx_in !< Offset.
   integer(int32)                  :: idx    !< New offset.

   idx = prev_index(st, idx_in)
   do while (idx >= 0_int32)
      if (word_boundary_from_right(st, idx)) exit
      idx = prev_index(st, idx)
   enddo
   if (idx < 0_int32) idx = 0_int32
   endfunction move_word_left

   function te_move_word_right_mac(st, idx_in) result(idx)
   !< `STB_TEXTEDIT_MOVEWORDRIGHT_MAC` (a double click's word end too).
   type(ui_text_state), intent(in) :: st     !< State.
   integer(int32),      intent(in) :: idx_in !< Offset.
   integer(int32)                  :: idx    !< New offset.

   idx = next_index(st, idx_in)
   do while (idx < st%text_len)
      if (word_boundary_from_left(st, idx)) exit
      idx = next_index(st, idx)
   enddo
   if (idx > st%text_len) idx = st%text_len
   endfunction te_move_word_right_mac

   function move_word_right(st, idx_in) result(idx)
   !< `STB_TEXTEDIT_MOVEWORDRIGHT_IMPL`: macOS' or Windows' (`STB_TEXTEDIT_MOVEWORDRIGHT_WIN`).
   type(ui_text_state), intent(in) :: st     !< State.
   integer(int32),      intent(in) :: idx_in !< Offset.
   integer(int32)                  :: idx    !< New offset.

   if (st%osx) then
      idx = te_move_word_right_mac(st, idx_in)
      return
   endif
   idx = next_index(st, idx_in)
   do while (idx < st%text_len)
      if (word_boundary_from_right(st, idx)) exit
      idx = next_index(st, idx)
   enddo
   if (idx > st%text_len) idx = st%text_len
   endfunction move_word_right

   function move_line_start(st, at, fnt, fsize, cursor_in) result(cursor)
   !< `STB_TEXTEDIT_MOVELINESTART_IMPL`: the start of the line, or of the wrapped line, of an offset.
   type(ui_text_state), intent(in)    :: st        !< State.
   type(font_atlas),    intent(inout) :: at        !< Atlas.
   integer(int32),      intent(in)    :: fnt       !< Font.
   real(c_float),       intent(in)    :: fsize     !< Font size [pixels].
   integer(int32),      intent(in)    :: cursor_in !< Offset.
   integer(int32)                     :: cursor    !< Line start.
   integer(int32)                     :: p, p_bol, p_eol, prev !< Offsets.

   cursor = 0_int32
   if (st%single_line) return
   cursor = cursor_in
   if (st%wrap_width > 0.0_c_float) then
      p_bol = cursor
      do while (p_bol > 0_int32)
         if (te_getchar(st, p_bol - 1_int32) == NL) exit
         p_bol = p_bol - 1_int32
      enddo
      p = p_bol
      do while (p >= p_bol)
         p_eol = src_wrap(st, at, fnt, fsize, p)
         if (p == cursor_in) then
            cursor = p_bol
            return
         endif
         if (p_eol == cursor_in .and. te_getchar(st, cursor_in) /= NL .and. st%last_move_dir == TE_DIR_LEFT) then
            cursor = p_bol
            return
         endif
         if (p_eol >= cursor_in) then
            cursor = p
            return
         endif
         if (te_getchar(st, p_eol) == NL) then
            p = p_eol + 1_int32
         else
            p = p_eol
         endif
      enddo
   endif
   do while (cursor > 0_int32)
      prev = prev_index(st, cursor)
      if (te_getchar(st, prev) == NL) exit
      cursor = prev
   enddo
   endfunction move_line_start

   function move_line_end(st, at, fnt, fsize, cursor_in) result(cursor)
   !< `STB_TEXTEDIT_MOVELINEEND_IMPL`: the end of the line, or of the wrapped line, of an offset.
   type(ui_text_state), intent(in)    :: st        !< State.
   type(font_atlas),    intent(inout) :: at        !< Atlas.
   integer(int32),      intent(in)    :: fnt       !< Font.
   real(c_float),       intent(in)    :: fsize     !< Font size [pixels].
   integer(int32),      intent(in)    :: cursor_in !< Offset.
   integer(int32)                     :: cursor    !< Line end.
   integer(int32)                     :: n, p, p_eol !< Length, offsets.

   n = st%text_len
   cursor = n
   if (st%single_line) return
   cursor = cursor_in
   if (st%wrap_width > 0.0_c_float) then
      p = cursor_in
      do while (p > 0_int32)
         if (te_getchar(st, p - 1_int32) == NL) exit
         p = p - 1_int32
      enddo
      do while (p < n)
         p_eol = src_wrap(st, at, fnt, fsize, p)
         cursor = p_eol
         if (p_eol == cursor_in .and. st%last_move_dir /= TE_DIR_LEFT) exit
         if (p_eol > cursor_in) return
         if (te_getchar(st, p_eol) == NL) then
            p = p_eol + 1_int32
         else
            p = p_eol
         endif
      enddo
   endif
   do while (cursor < n)
      if (te_getchar(st, cursor) == NL) exit
      cursor = next_index(st, cursor)
   enddo
   endfunction move_line_end

   ! the buffer's edits

   subroutine te_delete_chars(st, pos, n)
   !< `STB_TEXTEDIT_DELETECHARS`: n bytes removed at pos.
   type(ui_text_state), intent(inout) :: st  !< State.
   integer(int32),      intent(in)    :: pos !< Offset.
   integer(int32),      intent(in)    :: n   !< Bytes.

   if (st%text_len - n > pos) st%text(pos + 1:st%text_len - n) = st%text(pos + n + 1:st%text_len)
   st%edited_before = .true.
   st%edited_this_frame = .true.
   st%text_len = st%text_len - n
   endsubroutine te_delete_chars

   function te_insert_chars(st, pos, new_text, new_len_in) result(new_len)
   !< `STB_TEXTEDIT_INSERTCHARS`: bytes inserted at pos, cut at the last whole code point that fits a fixed buffer
   !< (its capacity `buf_capacity` - 1), a resizable buffer grown as Dear ImGui grows its `TextA`.
   type(ui_text_state), intent(inout) :: st         !< State.
   integer(int32),      intent(in)    :: pos        !< Offset.
   character(len=*),    intent(in)    :: new_text   !< Bytes.
   integer(int32),      intent(in)    :: new_len_in !< Their count.
   integer(int32)                     :: new_len    !< Bytes inserted.
   integer(int32)                     :: avail      !< Room.
   logical                            :: resizable  !< Resizable buffer.

   resizable = iand(st%flags, ImGuiInputTextFlags_CallbackResize) /= 0_int32
   new_len = new_len_in
   avail = st%buf_capacity - 1_int32 - st%text_len
   if (.not. resizable .and. new_len > avail) new_len = te_valid_codepoint_end(new_text, new_len, avail)
   if (new_len <= 0_int32) then
      new_len = 0_int32
      return
   endif
   if (st%text_len + new_len + 1_int32 > st%text_size .and. resizable) &
      st%text_size = st%text_len + min(max(new_len, 32_int32), max(256_int32, new_len)) + 1_int32
   call te_ensure(st, max(st%text_size, st%text_len + new_len + 1_int32))
   if (pos /= st%text_len) st%text(pos + new_len + 1:st%text_len + new_len) = st%text(pos + 1:st%text_len)
   st%text(pos + 1:pos + new_len) = new_text(1:new_len)
   st%edited_before = .true.
   st%edited_this_frame = .true.
   st%text_len = st%text_len + new_len
   endfunction te_insert_chars

   ! undo

   subroutine flush_redo(u)
   !< `stb_textedit_flush_redo`.
   type(ui_text_undo), intent(inout) :: u !< Undo state.

   u%redo_point = TE_UNDO_STATE_COUNT
   u%redo_char_point = TE_UNDO_CHAR_COUNT
   endsubroutine flush_redo

   subroutine discard_undo(u)
   !< `stb_textedit_discard_undo`: the oldest undo record dropped.
   type(ui_text_undo), intent(inout) :: u !< Undo state.
   integer(int32)                    :: n, i !< Bytes, counter.

   if (u%undo_point <= 0_int32) return
   if (u%rec_storage(0) >= 0_int32) then
      n = u%rec_insert(0)
      u%undo_char_point = u%undo_char_point - n
      if (u%undo_char_point > 0_int32) u%chars(1:u%undo_char_point) = u%chars(n + 1:n + u%undo_char_point)
      do i = 0_int32, u%undo_point - 1_int32
         if (u%rec_storage(i) >= 0_int32) u%rec_storage(i) = u%rec_storage(i) - n
      enddo
   endif
   u%undo_point = u%undo_point - 1_int32
   do i = 0_int32, u%undo_point - 1_int32 ! the records moved down by one (memmove)
      u%rec_where(i) = u%rec_where(i + 1)
      u%rec_insert(i) = u%rec_insert(i + 1)
      u%rec_delete(i) = u%rec_delete(i + 1)
      u%rec_storage(i) = u%rec_storage(i + 1)
   enddo
   endsubroutine discard_undo

   subroutine discard_redo(u)
   !< `stb_textedit_discard_redo`: the oldest redo record dropped.
   type(ui_text_undo), intent(inout) :: u !< Undo state.
   integer(int32)                    :: k, n, i, m, old !< Last record, bytes, counter, records moved, old point.

   k = TE_UNDO_STATE_COUNT - 1_int32
   if (u%redo_point > k) return
   if (u%rec_storage(k) >= 0_int32) then
      n = u%rec_insert(k)
      old = u%redo_char_point
      u%redo_char_point = u%redo_char_point + n
      if (TE_UNDO_CHAR_COUNT - u%redo_char_point > 0_int32) &
         u%chars(u%redo_char_point + 1:TE_UNDO_CHAR_COUNT) = u%chars(old + 1:old + TE_UNDO_CHAR_COUNT - u%redo_char_point)
      do i = u%redo_point, k - 1_int32
         if (u%rec_storage(i) >= 0_int32) u%rec_storage(i) = u%rec_storage(i) + n
      enddo
   endif
   m = TE_UNDO_STATE_COUNT - u%redo_point - 1_int32
   do i = u%redo_point + m, u%redo_point + 1_int32, -1_int32 ! the records moved up by one (memmove), backward
      u%rec_where(i) = u%rec_where(i - 1)
      u%rec_insert(i) = u%rec_insert(i - 1)
      u%rec_delete(i) = u%rec_delete(i - 1)
      u%rec_storage(i) = u%rec_storage(i - 1)
   enddo
   u%redo_point = u%redo_point + 1_int32
   endsubroutine discard_redo

   function create_undo_record(u, numchars) result(r)
   !< `stb_text_create_undo_record`: a new undo record (-1: none, the bytes cannot fit), the redos flushed.
   type(ui_text_undo), intent(inout) :: u        !< Undo state.
   integer(int32),     intent(in)    :: numchars !< Bytes to store.
   integer(int32)                    :: r        !< Record.

   call flush_redo(u)
   if (u%undo_point == TE_UNDO_STATE_COUNT) call discard_undo(u)
   if (numchars > TE_UNDO_CHAR_COUNT) then
      u%undo_point = 0_int32
      u%undo_char_point = 0_int32
      r = -1_int32
      return
   endif
   do while (u%undo_char_point + numchars > TE_UNDO_CHAR_COUNT)
      call discard_undo(u)
   enddo
   r = u%undo_point
   u%undo_point = u%undo_point + 1_int32
   endfunction create_undo_record

   function te_create_undo(u, pos, insert_len, delete_len) result(p)
   !< `stb_text_createundo`: a record undoing an edit at pos (insert_len bytes to put back, delete_len to remove); the
   !< offset of its bytes' storage (-1: none to store or no record).
   type(ui_text_undo), intent(inout) :: u          !< Undo state.
   integer(int32),     intent(in)    :: pos        !< Offset.
   integer(int32),     intent(in)    :: insert_len !< Bytes the undo inserts.
   integer(int32),     intent(in)    :: delete_len !< Bytes the undo deletes.
   integer(int32)                    :: p          !< Storage offset.
   integer(int32)                    :: r          !< Record.

   p = -1_int32
   r = create_undo_record(u, insert_len)
   if (r < 0_int32) return
   u%rec_where(r) = pos
   u%rec_insert(r) = insert_len
   u%rec_delete(r) = delete_len
   if (insert_len == 0_int32) then
      u%rec_storage(r) = -1_int32
   else
      u%rec_storage(r) = u%undo_char_point
      u%undo_char_point = u%undo_char_point + insert_len
      p = u%rec_storage(r)
   endif
   endfunction te_create_undo

   subroutine makeundo_insert(st, where, length)
   !< `stb_text_makeundo_insert`.
   type(ui_text_state), intent(inout) :: st     !< State.
   integer(int32),      intent(in)    :: where  !< Offset.
   integer(int32),      intent(in)    :: length !< Bytes inserted.
   integer(int32)                     :: p      !< Storage.

   p = te_create_undo(st%undo, where, 0_int32, length)
   endsubroutine makeundo_insert

   subroutine makeundo_delete(st, where, length)
   !< `stb_text_makeundo_delete`: the bytes about to be deleted stored.
   type(ui_text_state), intent(inout) :: st     !< State.
   integer(int32),      intent(in)    :: where  !< Offset.
   integer(int32),      intent(in)    :: length !< Bytes deleted.
   integer(int32)                     :: p, i   !< Storage, counter.

   p = te_create_undo(st%undo, where, length, 0_int32)
   if (p < 0_int32) return
   do i = 0_int32, length - 1_int32
      st%undo%chars(p + i + 1:p + i + 1) = achar(te_getchar(st, where + i))
   enddo
   endsubroutine makeundo_delete

   subroutine makeundo_replace(st, where, old_length, new_length)
   !< `stb_text_makeundo_replace`: the bytes about to be replaced stored.
   type(ui_text_state), intent(inout) :: st         !< State.
   integer(int32),      intent(in)    :: where      !< Offset.
   integer(int32),      intent(in)    :: old_length !< Bytes replaced.
   integer(int32),      intent(in)    :: new_length !< Bytes replacing them.
   integer(int32)                     :: p, i       !< Storage, counter.

   p = te_create_undo(st%undo, where, old_length, new_length)
   if (p < 0_int32) return
   do i = 0_int32, old_length - 1_int32
      st%undo%chars(p + i + 1:p + i + 1) = achar(te_getchar(st, where + i))
   enddo
   endsubroutine makeundo_replace

   subroutine text_undo(st)
   !< `stb_text_undo`: the last edit undone, a redo record made.
   type(ui_text_state), intent(inout) :: st !< State.
   integer(int32)                     :: uw, ui, ud, us !< The undo record.
   integer(int32)                     :: r, i, n !< Redo record, counter, bytes inserted.

   if (st%undo%undo_point == 0_int32) return
   associate(s => st%undo)
   uw = s%rec_where(s%undo_point - 1)
   ui = s%rec_insert(s%undo_point - 1)
   ud = s%rec_delete(s%undo_point - 1)
   us = s%rec_storage(s%undo_point - 1)
   r = s%redo_point - 1_int32
   s%rec_storage(r) = -1_int32
   s%rec_insert(r) = ud
   s%rec_delete(r) = ui
   s%rec_where(r) = uw
   endassociate
   if (ud /= 0_int32) then
      if (st%undo%undo_char_point + ud >= TE_UNDO_CHAR_COUNT) then
         st%undo%rec_insert(r) = 0_int32
      else
         do while (st%undo%undo_char_point + ud > st%undo%redo_char_point)
            if (st%undo%redo_point == TE_UNDO_STATE_COUNT) return
            call discard_redo(st%undo)
         enddo
         r = st%undo%redo_point - 1_int32
         st%undo%rec_storage(r) = st%undo%redo_char_point - ud
         st%undo%redo_char_point = st%undo%redo_char_point - ud
         do i = 0_int32, ud - 1_int32
            st%undo%chars(st%undo%rec_storage(r) + i + 1:st%undo%rec_storage(r) + i + 1) = achar(te_getchar(st, uw + i))
         enddo
      endif
      call te_delete_chars(st, uw, ud)
   endif
   if (ui /= 0_int32) then
      n = te_insert_chars(st, uw, st%undo%chars(us + 1:us + ui), ui)
      ui = n
      st%undo%undo_char_point = st%undo%undo_char_point - ui
   endif
   st%cursor = uw + ui
   st%undo%undo_point = st%undo%undo_point - 1_int32
   st%undo%redo_point = st%undo%redo_point - 1_int32
   endsubroutine text_undo

   subroutine text_redo(st)
   !< `stb_text_redo`: the last undo redone, an undo record made.
   type(ui_text_state), intent(inout) :: st !< State.
   integer(int32)                     :: rw, ri, rd, rs !< The redo record.
   integer(int32)                     :: u, i, n !< Undo record, counter, bytes inserted.

   if (st%undo%redo_point == TE_UNDO_STATE_COUNT) return
   associate(s => st%undo)
   u = s%undo_point
   rw = s%rec_where(s%redo_point)
   ri = s%rec_insert(s%redo_point)
   rd = s%rec_delete(s%redo_point)
   rs = s%rec_storage(s%redo_point)
   s%rec_delete(u) = ri
   s%rec_insert(u) = rd
   s%rec_where(u) = rw
   s%rec_storage(u) = -1_int32
   endassociate
   if (rd /= 0_int32) then
      if (st%undo%undo_char_point + st%undo%rec_insert(u) > st%undo%redo_char_point) then
         st%undo%rec_insert(u) = 0_int32
         st%undo%rec_delete(u) = 0_int32
      else
         st%undo%rec_storage(u) = st%undo%undo_char_point
         st%undo%undo_char_point = st%undo%undo_char_point + st%undo%rec_insert(u)
         do i = 0_int32, st%undo%rec_insert(u) - 1_int32
            st%undo%chars(st%undo%rec_storage(u) + i + 1:st%undo%rec_storage(u) + i + 1) = &
               achar(te_getchar(st, st%undo%rec_where(u) + i))
         enddo
      endif
      call te_delete_chars(st, rw, rd)
   endif
   if (ri /= 0_int32) then
      n = te_insert_chars(st, rw, st%undo%chars(rs + 1:rs + ri), ri)
      ri = n
      st%undo%redo_char_point = st%undo%redo_char_point + ri
   endif
   st%cursor = rw + ri
   st%undo%undo_point = st%undo%undo_point + 1_int32
   st%undo%redo_point = st%undo%redo_point + 1_int32
   endsubroutine text_redo

   subroutine te_reconcile_undo(u, old, old_len, new, new_len)
   !< `InputTextReconcileUndoState`: one undo record for the shortest single replacement turning old into new.
   type(ui_text_undo), intent(inout) :: u       !< Undo state.
   character(len=*),   intent(in)    :: old     !< Old text.
   integer(int32),     intent(in)    :: old_len !< Its bytes.
   character(len=*),   intent(in)    :: new     !< New text.
   integer(int32),     intent(in)    :: new_len !< Its bytes.
   integer(int32)                    :: shorter, first_diff, old_last, new_last, ins, del, p, i !< Offsets, counts.

   shorter = min(old_len, new_len)
   first_diff = 0_int32
   do while (first_diff < shorter)
      if (old(first_diff + 1:first_diff + 1) /= new(first_diff + 1:first_diff + 1)) exit
      first_diff = first_diff + 1_int32
   enddo
   if (first_diff == old_len .and. first_diff == new_len) return
   old_last = old_len - 1_int32
   new_last = new_len - 1_int32
   do while (old_last >= first_diff .and. new_last >= first_diff)
      if (old(old_last + 1:old_last + 1) /= new(new_last + 1:new_last + 1)) exit
      old_last = old_last - 1_int32
      new_last = new_last - 1_int32
   enddo
   ins = new_last - first_diff + 1_int32
   del = old_last - first_diff + 1_int32
   if (ins > 0_int32 .or. del > 0_int32) then
      p = te_create_undo(u, first_diff, del, ins)
      if (p >= 0_int32) then
         do i = 0_int32, del - 1_int32
            u%chars(p + i + 1:p + i + 1) = old(first_diff + i + 1:first_diff + i + 1)
         enddo
      endif
   endif
   endsubroutine te_reconcile_undo

   ! state

   subroutine te_clear_state(st, is_single_line)
   !< `stb_textedit_clear_state`.
   type(ui_text_state), intent(inout) :: st             !< State.
   logical,             intent(in)    :: is_single_line !< Single line.

   st%undo%undo_point = 0_int32
   st%undo%undo_char_point = 0_int32
   st%undo%redo_point = TE_UNDO_STATE_COUNT
   st%undo%redo_char_point = TE_UNDO_CHAR_COUNT
   st%select_end = 0_int32
   st%select_start = 0_int32
   st%cursor = 0_int32
   st%has_preferred_x = .false.
   st%preferred_x = 0.0_c_float
   st%initialized = .true.
   st%single_line = is_single_line
   st%insert_mode = 0_int32
   st%row_count_per_page = 0_int32
   endsubroutine te_clear_state

   subroutine te_initialize(st, is_single_line)
   !< `stb_textedit_initialize_state`.
   type(ui_text_state), intent(inout) :: st             !< State.
   logical,             intent(in)    :: is_single_line !< Single line.

   call te_clear_state(st, is_single_line)
   endsubroutine te_initialize

   pure function te_has_selection(st) result(yes)
   !< `STB_TEXT_HAS_SELECTION`, `HasSelection()`.
   type(ui_text_state), intent(in) :: st  !< State.
   logical                         :: yes !< A selection.

   yes = st%select_start /= st%select_end
   endfunction te_has_selection

   subroutine te_clamp(st)
   !< `stb_textedit_clamp`: the selection and the cursor within the text.
   type(ui_text_state), intent(inout) :: st !< State.
   integer(int32)                     :: n  !< Length.

   n = st%text_len
   if (te_has_selection(st)) then
      if (st%select_start > n) st%select_start = n
      if (st%select_end > n) st%select_end = n
      if (st%select_start == st%select_end) st%cursor = st%select_start
   endif
   if (st%cursor > n) st%cursor = n
   endsubroutine te_clamp

   subroutine te_delete(st, where, length)
   !< `stb_textedit_delete`: bytes deleted, the undo record made.
   type(ui_text_state), intent(inout) :: st     !< State.
   integer(int32),      intent(in)    :: where  !< Offset.
   integer(int32),      intent(in)    :: length !< Bytes.

   call makeundo_delete(st, where, length)
   call te_delete_chars(st, where, length)
   st%has_preferred_x = .false.
   endsubroutine te_delete

   subroutine delete_selection(st)
   !< `stb_textedit_delete_selection`.
   type(ui_text_state), intent(inout) :: st !< State.

   call te_clamp(st)
   if (.not. te_has_selection(st)) return
   if (st%select_start < st%select_end) then
      call te_delete(st, st%select_start, st%select_end - st%select_start)
      st%select_end = st%select_start
      st%cursor = st%select_start
   else
      call te_delete(st, st%select_end, st%select_start - st%select_end)
      st%select_start = st%select_end
      st%cursor = st%select_end
   endif
   st%has_preferred_x = .false.
   endsubroutine delete_selection

   subroutine sort_selection(st)
   !< `stb_textedit_sortselection`.
   type(ui_text_state), intent(inout) :: st !< State.
   integer(int32)                     :: t  !< Swap.

   if (st%select_end < st%select_start) then
      t = st%select_end
      st%select_end = st%select_start
      st%select_start = t
   endif
   endsubroutine sort_selection

   subroutine move_to_first(st)
   !< `stb_textedit_move_to_first`.
   type(ui_text_state), intent(inout) :: st !< State.

   if (.not. te_has_selection(st)) return
   call sort_selection(st)
   st%cursor = st%select_start
   st%select_end = st%select_start
   st%has_preferred_x = .false.
   endsubroutine move_to_first

   subroutine move_to_last(st)
   !< `stb_textedit_move_to_last`.
   type(ui_text_state), intent(inout) :: st !< State.

   if (.not. te_has_selection(st)) return
   call sort_selection(st)
   call te_clamp(st)
   st%cursor = st%select_end
   st%select_start = st%select_end
   st%has_preferred_x = .false.
   endsubroutine move_to_last

   subroutine te_prep_selection_at_cursor(st)
   !< `stb_textedit_prep_selection_at_cursor`.
   type(ui_text_state), intent(inout) :: st !< State.

   if (.not. te_has_selection(st)) then
      st%select_start = st%cursor
      st%select_end = st%cursor
   else
      st%cursor = st%select_end
   endif
   endsubroutine te_prep_selection_at_cursor

   function te_cut(st) result(done)
   !< `stb_textedit_cut`: the selection deleted.
   type(ui_text_state), intent(inout) :: st   !< State.
   logical                            :: done !< Something deleted.

   done = .false.
   if (.not. te_has_selection(st)) return
   call delete_selection(st)
   st%has_preferred_x = .false.
   done = .true.
   endfunction te_cut

   function te_paste(st, text, n) result(done)
   !< `stb_textedit_paste`: the selection replaced by the text (two undo records).
   type(ui_text_state), intent(inout) :: st   !< State.
   character(len=*),    intent(in)    :: text !< Text.
   integer(int32),      intent(in)    :: n    !< Its bytes.
   logical                            :: done !< Inserted.
   integer(int32)                     :: k    !< Bytes inserted.

   call te_clamp(st)
   call delete_selection(st)
   k = te_insert_chars(st, st%cursor, text, n)
   done = k /= 0_int32
   if (.not. done) return
   call makeundo_insert(st, st%cursor, k)
   st%cursor = st%cursor + k
   st%has_preferred_x = .false.
   endfunction te_paste

   subroutine te_text(st, text, n_in)
   !< `stb_textedit_text`: typed text inserted (over the selection, or over a character in insert mode); a new line
   !< is refused by a single-line field.
   type(ui_text_state), intent(inout) :: st   !< State.
   character(len=*),    intent(in)    :: text !< Text.
   integer(int32),      intent(in)    :: n_in !< Its bytes.
   integer(int32)                     :: n    !< Bytes inserted.

   if (text(1:1) == achar(NL) .and. st%single_line) return
   if (st%insert_mode /= 0_int32 .and. .not. te_has_selection(st) .and. st%cursor < st%text_len) then
      call makeundo_replace(st, st%cursor, 1_int32, 1_int32)
      call te_delete_chars(st, st%cursor, 1_int32)
      n = te_insert_chars(st, st%cursor, text, n_in)
      if (n /= 0_int32) then
         st%cursor = st%cursor + n
         st%has_preferred_x = .false.
      endif
   else
      call delete_selection(st)
      n = te_insert_chars(st, st%cursor, text, n_in)
      if (n /= 0_int32) then
         call makeundo_insert(st, st%cursor, n)
         st%cursor = st%cursor + n
         st%has_preferred_x = .false.
      endif
   endif
   endsubroutine te_text

   subroutine te_replace(st, text, n)
   !< `stb_textedit_replace`: the whole text replaced, in one undo record.
   type(ui_text_state), intent(inout) :: st   !< State.
   character(len=*),    intent(in)    :: text !< Text.
   integer(int32),      intent(in)    :: n    !< Its bytes.
   integer(int32)                     :: k    !< Bytes inserted.

   call makeundo_replace(st, 0_int32, st%text_len, n)
   call te_delete_chars(st, 0_int32, (st%text_len)) ! a copy: the deletion sets the length
   st%cursor = 0_int32
   st%select_start = 0_int32
   st%select_end = 0_int32
   if (n <= 0_int32) return
   k = te_insert_chars(st, 0_int32, text, n)
   if (k > 0_int32) then
      st%cursor = n
      st%select_start = n
      st%select_end = n
      st%has_preferred_x = .false.
   endif
   endsubroutine te_replace

   ! mouse

   function locate_coord(st, at, fnt, fsize, x, y, side_on_line) result(p)
   !< `stb_text_locate_coord`: the offset nearest a point of the text's layout; side_on_line 1 when after a character.
   type(ui_text_state), intent(in)    :: st           !< State.
   type(font_atlas),    intent(inout) :: at           !< Atlas.
   integer(int32),      intent(in)    :: fnt          !< Font.
   real(c_float),       intent(in)    :: fsize        !< Font size [pixels].
   real(c_float),       intent(in)    :: x, y         !< Point, relative to the text [pixels].
   integer(int32),      intent(out)   :: side_on_line !< Side.
   integer(int32)                     :: p            !< Offset.
   type(te_row)                       :: r            !< Row.
   integer(int32)                     :: n, i, k      !< Length, row start, offset in the row.
   real(c_float)                      :: base_y, prev_x, w !< Positions.

   n = st%text_len
   base_y = 0.0_c_float
   i = 0_int32
   side_on_line = 0_int32
   do while (i < n)
      call layout_row(st, at, fnt, fsize, i, r)
      if (r%num_chars <= 0_int32) then
         p = n
         return
      endif
      if (i == 0_int32 .and. y < base_y + r%ymin) then
         p = 0_int32
         return
      endif
      if (y < base_y + r%ymax) exit
      i = i + r%num_chars
      base_y = base_y + r%baseline_y_delta
   enddo
   if (i >= n) then
      side_on_line = 1_int32
      p = n
      return
   endif
   if (x < r%x0) then
      p = i
      return
   endif
   if (x < r%x1) then
      prev_x = r%x0
      k = 0_int32
      do while (k < r%num_chars)
         w = getwidth(st, at, fnt, fsize, i, k)
         if (x < prev_x + w) then
            side_on_line = merge(0_int32, 1_int32, k == 0_int32)
            if (x < prev_x + w / 2.0_c_float) then
               p = k + i
            else
               p = next_index(st, i + k)
            endif
            return
         endif
         prev_x = prev_x + w
         k = next_index(st, i + k) - i
      enddo
   endif
   side_on_line = 1_int32
   if (te_getchar(st, i + r%num_chars - 1_int32) == NL) then
      p = i + r%num_chars - 1_int32
   else
      p = i + r%num_chars
   endif
   endfunction locate_coord

   subroutine te_click(st, at, fnt, fsize, x, y_in)
   !< `stb_textedit_click`: the cursor placed at a point, the selection cleared.
   type(ui_text_state), intent(inout) :: st    !< State.
   type(font_atlas),    intent(inout) :: at    !< Atlas.
   integer(int32),      intent(in)    :: fnt   !< Font.
   real(c_float),       intent(in)    :: fsize !< Font size [pixels].
   real(c_float),       intent(in)    :: x     !< Point, relative to the text [pixels].
   real(c_float),       intent(in)    :: y_in  !< Point's y.
   type(te_row)                       :: r     !< First row.
   real(c_float)                      :: y     !< y used.
   integer(int32)                     :: side  !< Side on the line.

   y = y_in
   if (st%single_line) then
      call layout_row(st, at, fnt, fsize, 0_int32, r)
      y = r%ymin
   endif
   st%cursor = locate_coord(st, at, fnt, fsize, x, y, side)
   st%select_start = st%cursor
   st%select_end = st%cursor
   st%has_preferred_x = .false.
   st%last_move_dir = merge(TE_DIR_RIGHT, TE_DIR_LEFT, side /= 0_int32)
   endsubroutine te_click

   subroutine te_drag(st, at, fnt, fsize, x, y_in)
   !< `stb_textedit_drag`: the cursor and the selection's end moved to a point.
   type(ui_text_state), intent(inout) :: st    !< State.
   type(font_atlas),    intent(inout) :: at    !< Atlas.
   integer(int32),      intent(in)    :: fnt   !< Font.
   real(c_float),       intent(in)    :: fsize !< Font size [pixels].
   real(c_float),       intent(in)    :: x     !< Point, relative to the text [pixels].
   real(c_float),       intent(in)    :: y_in  !< Point's y.
   type(te_row)                       :: r     !< First row.
   real(c_float)                      :: y     !< y used.
   integer(int32)                     :: side, p !< Side on the line, offset.

   y = y_in
   if (st%single_line) then
      call layout_row(st, at, fnt, fsize, 0_int32, r)
      y = r%ymin
   endif
   if (st%select_start == st%select_end) st%select_start = st%cursor
   p = locate_coord(st, at, fnt, fsize, x, y, side)
   st%cursor = p
   st%select_end = p
   st%last_move_dir = merge(TE_DIR_RIGHT, TE_DIR_LEFT, side /= 0_int32)
   endsubroutine te_drag

   ! keys

   subroutine find_charpos(st, at, fnt, fsize, find, n, single_line)
   !< `stb_textedit_find_charpos`: the row and x of offset n, and the previous row's start.
   type(ui_text_state), intent(in)    :: st          !< State.
   type(font_atlas),    intent(inout) :: at          !< Atlas.
   integer(int32),      intent(in)    :: fnt         !< Font.
   real(c_float),       intent(in)    :: fsize       !< Font size [pixels].
   type(te_find),       intent(out)   :: find        !< Result.
   integer(int32),      intent(in)    :: n           !< Offset.
   logical,             intent(in)    :: single_line !< Single line.
   type(te_row)                       :: r           !< Row.
   integer(int32)                     :: prev_start, z, i, first !< Offsets.

   z = st%text_len
   if (n == z .and. single_line) then
      call layout_row(st, at, fnt, fsize, 0_int32, r)
      find%y = 0.0_c_float
      find%first_char = 0_int32
      find%length = z
      find%height = r%ymax - r%ymin
      find%x = r%x1
      return
   endif
   prev_start = 0_int32
   i = 0_int32
   find%y = 0.0_c_float
   do
      call layout_row(st, at, fnt, fsize, i, r)
      if (n < i + r%num_chars) exit
      if (st%last_move_dir == TE_DIR_RIGHT .and. st%cursor > 0_int32 .and. st%cursor == i + r%num_chars) then
         if (te_getchar(st, i + r%num_chars - 1_int32) /= NL) exit
      endif
      if (i + r%num_chars == z .and. z > 0_int32) then
         if (te_getchar(st, z - 1_int32) /= NL) exit
      endif
      prev_start = i
      i = i + r%num_chars
      find%y = find%y + r%baseline_y_delta
      if (i == z) then
         r%num_chars = 0_int32
         exit
      endif
   enddo
   first = i
   find%first_char = i
   find%length = r%num_chars
   find%height = r%ymax - r%ymin
   find%prev_first = prev_start
   find%x = r%x0
   i = 0_int32
   do while (first + i < n)
      find%x = find%x + getwidth(st, at, fnt, fsize, first, i)
      i = next_index(st, first + i) - first
   enddo
   endsubroutine find_charpos

   recursive subroutine te_key(st, at, fnt, fsize, key)
   !< `stb_textedit_key`: a key's edit or move.
   type(ui_text_state), intent(inout) :: st    !< State.
   type(font_atlas),    intent(inout) :: at    !< Atlas.
   integer(int32),      intent(in)    :: fnt   !< Font.
   real(c_float),       intent(in)    :: fsize !< Font size [pixels].
   integer(int32),      intent(in)    :: key   !< `TE_K_*`, with `TE_K_SHIFT`.
   type(te_find)                      :: find  !< Cursor's row.
   type(te_row)                       :: row   !< A row.
   integer(int32)                     :: i, j, row_count, start, nxt, prev_scan, prev, n !< Counters, offsets.
   logical                            :: sel, is_page !< Selecting, by page.
   real(c_float)                      :: x, goal_x, dx !< Positions.

   select case (key)
   case (TE_K_UNDO)
      call text_undo(st)
      st%has_preferred_x = .false.
   case (TE_K_REDO)
      call text_redo(st)
      st%has_preferred_x = .false.
   case (TE_K_LEFT)
      if (te_has_selection(st)) then
         call move_to_first(st)
      elseif (st%cursor > 0_int32) then
         st%cursor = prev_index(st, st%cursor)
      endif
      st%has_preferred_x = .false.
   case (TE_K_RIGHT)
      if (te_has_selection(st)) then
         call move_to_last(st)
      else
         st%cursor = next_index(st, st%cursor)
      endif
      call te_clamp(st)
      st%has_preferred_x = .false.
   case (ior(TE_K_LEFT, TE_K_SHIFT))
      call te_clamp(st)
      call te_prep_selection_at_cursor(st)
      if (st%select_end > 0_int32) st%select_end = prev_index(st, st%select_end)
      st%cursor = st%select_end
      st%has_preferred_x = .false.
   case (TE_K_WORDLEFT)
      if (te_has_selection(st)) then
         call move_to_first(st)
      else
         st%cursor = move_word_left(st, st%cursor)
         call te_clamp(st)
      endif
   case (ior(TE_K_WORDLEFT, TE_K_SHIFT))
      if (.not. te_has_selection(st)) call te_prep_selection_at_cursor(st)
      st%cursor = move_word_left(st, st%cursor)
      st%select_end = st%cursor
      call te_clamp(st)
   case (TE_K_WORDRIGHT)
      if (te_has_selection(st)) then
         call move_to_last(st)
      else
         st%cursor = move_word_right(st, st%cursor)
         call te_clamp(st)
      endif
   case (ior(TE_K_WORDRIGHT, TE_K_SHIFT))
      if (.not. te_has_selection(st)) call te_prep_selection_at_cursor(st)
      st%cursor = move_word_right(st, st%cursor)
      st%select_end = st%cursor
      call te_clamp(st)
   case (ior(TE_K_RIGHT, TE_K_SHIFT))
      call te_prep_selection_at_cursor(st)
      st%select_end = next_index(st, st%select_end)
      call te_clamp(st)
      st%cursor = st%select_end
      st%has_preferred_x = .false.
   case (TE_K_DOWN, ior(TE_K_DOWN, TE_K_SHIFT), TE_K_PGDOWN, ior(TE_K_PGDOWN, TE_K_SHIFT))
      sel = iand(key, TE_K_SHIFT) /= 0_int32
      is_page = iand(key, not(TE_K_SHIFT)) == TE_K_PGDOWN
      row_count = 1_int32
      if (is_page) row_count = st%row_count_per_page
      if (.not. is_page .and. st%single_line) then
         call te_key(st, at, fnt, fsize, ior(TE_K_RIGHT, iand(key, TE_K_SHIFT)))
         return
      endif
      if (sel) then
         call te_prep_selection_at_cursor(st)
      elseif (te_has_selection(st)) then
         call move_to_last(st)
      endif
      call te_clamp(st)
      call find_charpos(st, at, fnt, fsize, find, st%cursor, st%single_line)
      do j = 0_int32, row_count - 1_int32
         goal_x = find%x
         if (st%has_preferred_x) goal_x = st%preferred_x
         start = find%first_char + find%length
         if (find%length == 0_int32) exit
         st%cursor = start
         call layout_row(st, at, fnt, fsize, st%cursor, row)
         x = row%x0
         i = 0_int32
         do while (i < row%num_chars)
            dx = getwidth(st, at, fnt, fsize, start, i)
            nxt = next_index(st, st%cursor)
            if (dx == WIDTH_NEWLINE) exit
            x = x + dx
            if (x > goal_x) exit
            i = i + (nxt - st%cursor)
            st%cursor = nxt
         enddo
         call te_clamp(st)
         if (st%cursor == find%first_char + find%length) st%last_move_dir = TE_DIR_LEFT
         st%has_preferred_x = .true.
         st%preferred_x = goal_x
         if (sel) st%select_end = st%cursor
         find%first_char = find%first_char + find%length
         find%length = row%num_chars
      enddo
   case (TE_K_UP, ior(TE_K_UP, TE_K_SHIFT), TE_K_PGUP, ior(TE_K_PGUP, TE_K_SHIFT))
      sel = iand(key, TE_K_SHIFT) /= 0_int32
      is_page = iand(key, not(TE_K_SHIFT)) == TE_K_PGUP
      row_count = 1_int32
      if (is_page) row_count = st%row_count_per_page
      if (.not. is_page .and. st%single_line) then
         call te_key(st, at, fnt, fsize, ior(TE_K_LEFT, iand(key, TE_K_SHIFT)))
         return
      endif
      if (sel) then
         call te_prep_selection_at_cursor(st)
      elseif (te_has_selection(st)) then
         call move_to_first(st)
      endif
      call te_clamp(st)
      call find_charpos(st, at, fnt, fsize, find, st%cursor, st%single_line)
      do j = 0_int32, row_count - 1_int32
         goal_x = find%x
         if (st%has_preferred_x) goal_x = st%preferred_x
         if (find%prev_first == find%first_char) exit
         st%cursor = find%prev_first
         call layout_row(st, at, fnt, fsize, st%cursor, row)
         x = row%x0
         i = 0_int32
         do while (i < row%num_chars)
            dx = getwidth(st, at, fnt, fsize, find%prev_first, i)
            nxt = next_index(st, st%cursor)
            if (dx == WIDTH_NEWLINE) exit
            x = x + dx
            if (x > goal_x) exit
            i = i + (nxt - st%cursor)
            st%cursor = nxt
         enddo
         call te_clamp(st)
         if (st%cursor == find%first_char) then
            st%last_move_dir = TE_DIR_RIGHT
         elseif (st%cursor == find%prev_first) then
            st%last_move_dir = TE_DIR_LEFT
         endif
         st%has_preferred_x = .true.
         st%preferred_x = goal_x
         if (sel) st%select_end = st%cursor
         prev_scan = 0_int32
         if (find%prev_first > 0_int32) prev_scan = find%prev_first - 1_int32
         do while (prev_scan > 0_int32)
            prev = prev_index(st, prev_scan)
            if (te_getchar(st, prev) == NL) exit
            prev_scan = prev
         enddo
         find%first_char = find%prev_first
         find%prev_first = move_line_start(st, at, fnt, fsize, prev_scan)
      enddo
   case (TE_K_DELETE, ior(TE_K_DELETE, TE_K_SHIFT))
      if (te_has_selection(st)) then
         call delete_selection(st)
      else
         n = st%text_len
         if (st%cursor < n) call te_delete(st, st%cursor, next_index(st, st%cursor) - st%cursor)
      endif
      st%has_preferred_x = .false.
   case (TE_K_BACKSPACE, ior(TE_K_BACKSPACE, TE_K_SHIFT))
      if (te_has_selection(st)) then
         call delete_selection(st)
      else
         call te_clamp(st)
         if (st%cursor > 0_int32) then
            prev = prev_index(st, st%cursor)
            call te_delete(st, prev, st%cursor - prev)
            st%cursor = prev
         endif
      endif
      st%has_preferred_x = .false.
   case (TE_K_TEXTSTART)
      st%cursor = 0_int32
      st%select_start = 0_int32
      st%select_end = 0_int32
      st%has_preferred_x = .false.
   case (TE_K_TEXTEND)
      st%cursor = st%text_len
      st%select_start = 0_int32
      st%select_end = 0_int32
      st%has_preferred_x = .false.
   case (ior(TE_K_TEXTSTART, TE_K_SHIFT))
      call te_prep_selection_at_cursor(st)
      st%cursor = 0_int32
      st%select_end = 0_int32
      st%has_preferred_x = .false.
   case (ior(TE_K_TEXTEND, TE_K_SHIFT))
      call te_prep_selection_at_cursor(st)
      st%cursor = st%text_len
      st%select_end = st%text_len
      st%has_preferred_x = .false.
   case (TE_K_LINESTART)
      call te_clamp(st)
      call move_to_first(st)
      st%cursor = move_line_start(st, at, fnt, fsize, st%cursor)
      st%has_preferred_x = .false.
   case (TE_K_LINEEND)
      call te_clamp(st)
      call move_to_last(st)
      st%cursor = move_line_end(st, at, fnt, fsize, st%cursor)
      st%has_preferred_x = .false.
   case (ior(TE_K_LINESTART, TE_K_SHIFT))
      call te_clamp(st)
      call te_prep_selection_at_cursor(st)
      st%cursor = move_line_start(st, at, fnt, fsize, st%cursor)
      st%select_end = st%cursor
      st%has_preferred_x = .false.
   case (ior(TE_K_LINEEND, TE_K_SHIFT))
      call te_clamp(st)
      call te_prep_selection_at_cursor(st)
      st%cursor = move_line_end(st, at, fnt, fsize, st%cursor)
      st%select_end = st%cursor
      st%has_preferred_x = .false.
   endselect
   endsubroutine te_key

   ! ImGuiInputTextState's methods

   subroutine te_on_key_pressed(st, at, fnt, fsize, key)
   !< `ImGuiInputTextState::OnKeyPressed`: the key applied, the cursor followed, its blink restarted, the direction
   !< of the move kept.
   type(ui_text_state), intent(inout) :: st    !< State.
   type(font_atlas),    intent(inout) :: at    !< Atlas.
   integer(int32),      intent(in)    :: fnt   !< Font.
   real(c_float),       intent(in)    :: fsize !< Font size [pixels].
   integer(int32),      intent(in)    :: key   !< `TE_K_*`.
   integer(int32)                     :: ku    !< Key without Shift.

   call te_key(st, at, fnt, fsize, key)
   st%cursor_follow = .true.
   call te_cursor_anim_reset(st)
   ku = iand(key, not(TE_K_SHIFT))
   if (ku == TE_K_LEFT .or. ku == TE_K_LINESTART .or. ku == TE_K_TEXTSTART .or. ku == TE_K_BACKSPACE .or. &
       ku == TE_K_WORDLEFT) then
      st%last_move_dir = TE_DIR_LEFT
   elseif (ku == TE_K_RIGHT .or. ku == TE_K_LINEEND .or. ku == TE_K_TEXTEND .or. ku == TE_K_DELETE .or. &
           ku == TE_K_WORDRIGHT) then
      st%last_move_dir = TE_DIR_RIGHT
   endif
   endsubroutine te_on_key_pressed

   subroutine te_on_char_pressed(st, c)
   !< `ImGuiInputTextState::OnCharPressed`: a character inserted as UTF-8.
   type(ui_text_state), intent(inout) :: st  !< State.
   integer(int32),      intent(in)    :: c   !< Code point.
   character(len=4)                   :: buf !< Its bytes.
   integer(int32)                     :: n   !< Their count.

   call te_utf8_encode(c, buf, n)
   call te_text(st, buf, n)
   st%cursor_follow = .true.
   call te_cursor_anim_reset(st)
   endsubroutine te_on_char_pressed

   pure subroutine te_cursor_anim_reset(st)
   !< `CursorAnimReset`: the cursor shown for a while without blinking.
   type(ui_text_state), intent(inout) :: st !< State.

   st%cursor_anim = -0.30_c_float
   endsubroutine te_cursor_anim_reset

   pure subroutine te_cursor_clamp(st)
   !< `CursorClamp`.
   type(ui_text_state), intent(inout) :: st !< State.

   st%cursor = min(st%cursor, st%text_len)
   st%select_start = min(st%select_start, st%text_len)
   st%select_end = min(st%select_end, st%text_len)
   endsubroutine te_cursor_clamp

   pure subroutine te_clear_selection(st)
   !< `ClearSelection`.
   type(ui_text_state), intent(inout) :: st !< State.

   st%select_start = st%cursor
   st%select_end = st%cursor
   endsubroutine te_clear_selection

   pure subroutine te_select_all(st)
   !< `SelectAll`.
   type(ui_text_state), intent(inout) :: st !< State.

   st%select_start = 0_int32
   st%cursor = st%text_len
   st%select_end = st%text_len
   st%has_preferred_x = .false.
   endsubroutine te_select_all

   pure subroutine te_set_selection(st, start, end)
   !< `SetSelection(start, end)`.
   type(ui_text_state), intent(inout) :: st    !< State.
   integer(int32),      intent(in)    :: start !< Start.
   integer(int32),      intent(in)    :: end   !< End (the cursor).

   st%select_start = start
   st%cursor = end
   st%select_end = end
   endsubroutine te_set_selection

   pure subroutine te_reload_select_all(st)
   !< `ReloadUserBufAndSelectAll`.
   type(ui_text_state), intent(inout) :: st !< State.

   st%want_reload_user_buf = .true.
   st%reload_selection_start = 0_int32
   st%reload_selection_end = INT_MAX
   endsubroutine te_reload_select_all

   pure subroutine te_reload_keep_selection(st)
   !< `ReloadUserBufAndKeepSelection`.
   type(ui_text_state), intent(inout) :: st !< State.

   st%want_reload_user_buf = .true.
   st%reload_selection_start = st%select_start
   st%reload_selection_end = st%select_end
   endsubroutine te_reload_keep_selection

   pure subroutine te_reload_move_to_end(st)
   !< `ReloadUserBufAndMoveToEnd`.
   type(ui_text_state), intent(inout) :: st !< State.

   st%want_reload_user_buf = .true.
   st%reload_selection_start = INT_MAX
   st%reload_selection_end = INT_MAX
   endsubroutine te_reload_move_to_end

   subroutine te_deactivate_hook(st, deact, active_id, id, frame_count)
   !< `InputTextDeactivateHook(id)`: an edited field losing the active ID keeps its text for the next frame.
   type(ui_text_state),       intent(inout) :: st          !< State.
   type(ui_text_deactivated), intent(inout) :: deact       !< Deactivated state.
   integer(int32),            intent(in)    :: active_id   !< The active ID.
   integer(int32),            intent(in)    :: id          !< The field.
   integer(int32),            intent(in)    :: frame_count !< The frame.
   character(len=:), allocatable            :: g           !< Grown buffer.

   if (id == 0_int32 .or. st%id /= id .or. active_id /= id) return
   if (.not. st%edited_before) return
   st%edited_before = .false.
   deact%id = st%id
   deact%elapse_frame = frame_count + 1_int32
   if (iand(st%flags, ImGuiInputTextFlags_ReadOnly) /= 0_int32) then
      deact%text_len = 0_int32
   else
      if (.not. allocated(deact%text)) then
         allocate(character(len=max(st%text_len, 64_int32)) :: deact%text)
      elseif (len(deact%text, kind=int32) < st%text_len) then
         allocate(character(len=max(st%text_len, 2_int32 * len(deact%text, kind=int32))) :: g)
         call te_move_text(g, deact%text)
      endif
      deact%text(1:st%text_len) = st%text(1:st%text_len)
      deact%text_len = st%text_len
   endif
   endsubroutine te_deactivate_hook

   ! line index

   subroutine te_index_push(ix, offset)
   !< `Offsets.push_back(offset)`.
   type(ui_text_index), intent(inout) :: ix     !< Index.
   integer(int32),      intent(in)    :: offset !< Offset.
   integer(int32), allocatable        :: g(:)   !< Grown offsets.

   if (.not. allocated(ix%offsets)) allocate(ix%offsets(64))
   if (ix%n >= size(ix%offsets, kind=int32)) then
      allocate(g(2_int32 * ix%n))
      g(1:ix%n) = ix%offsets(1:ix%n)
      call move_alloc(g, ix%offsets)
   endif
   ix%n = ix%n + 1_int32
   ix%offsets(ix%n) = offset
   endsubroutine te_index_push

   pure function te_index_line_begin(ix, line) result(p)
   !< `get_line_begin(base, line)` as an offset (line 0-based).
   type(ui_text_index), intent(in) :: ix   !< Index.
   integer(int32),      intent(in) :: line !< Line.
   integer(int32)                  :: p    !< Offset.

   p = 0_int32
   if (ix%n /= 0_int32) p = ix%offsets(line + 1)
   endfunction te_index_line_begin

   pure function te_index_line_end(ix, line) result(p)
   !< `get_line_end(base, line)` as an offset (line 0-based).
   type(ui_text_index), intent(in) :: ix   !< Index.
   integer(int32),      intent(in) :: line !< Line.
   integer(int32)                  :: p    !< Offset.

   if (line + 1_int32 < ix%n) then
      p = ix%offsets(line + 2) - 1_int32
   else
      p = ix%end_offset
   endif
   endfunction te_index_line_end
endmodule figure_ui_textedit
