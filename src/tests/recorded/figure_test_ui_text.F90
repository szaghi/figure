!< figure_test_ui_text_state, figure_test_ui_text's state and checks.
module figure_test_ui_text_state
!< figure_test_ui_text_state, figure_test_ui_text's state and checks.
!<
!< szaghi/figure#15 P20, P27 (K12): implementation B's text fields (figure_ui_widgets_text over figure_ui_textedit and
!< figure_ui_keys) checked against the values recorded from B where it equalled Dear ImGui's (figure_test_expect,
!< src/tests/data/sbs). A headless application gives the fonts; B's context, set up as Dear ImGui's was
!< (figure_test_b_ui), runs frames; before each frame the scripted input events (mouse moves and buttons, keys with
!< their modifiers, characters, the clipboard's contents) are queued to it, and the UI is built: a window of
!< single-line fields (`InputText` typed in ASCII and multi-byte UTF-8, with a hint, `CharsDecimal`,
!< `CharsHexadecimal | CharsUppercase`, `CharsNoBlank`, `EnterReturnsTrue | AutoSelectAll`, `Password`, `ReadOnly` by
!< flag and by item flag, a buffer of 8 bytes, a resizable text with a hint, `ElideLeft`, `EnterReturnsTrue` and a
!< completion callback as FIGURE's file dialog's path, `CallbackHistory | CallbackAlways` as the Markdown find bar's,
!< `EscapeClearsAll`, a character filter callback, `AlwaysOverwrite`, `NoUndoRedo | NoHorizontalScroll`, a mixed value)
!< and a window of multi-line ones (`AllowTabInput` with a long text scrolled both ways, a resizable `WordWrap` one as
!< FIGURE's text buffers, `CtrlEnterForNewLine`, a read-only one). The context's clipboard functions are a fake
!< clipboard the script fills.
!<
!< Checked on every frame (labels `f<frame> ...`) and after every field: the return value, the buffer (the whole fixed
!< buffer, NULs after the text included, by a 64-bit digest, and the text's length), the callbacks' effects, the item
!< status queries and the item's rectangle, its ID and the active ID, and, when the field owns the edit state, the
!< cursor and the selection and the whole state by a digest (`figure_test_ui_text_state`'s `x_state`); per frame
!< `io.WantTextInput`, the mouse cursor, the IME requests (`ime_changed` and the data) and the clipboard; each frame's
!< draw data (`f<n> frame`); the last frame's picture drawn by figure_render_cpu.
!<
!< Keys are pressed only while a field is active and two frames after its activation, and Tab only in the field that
!< takes it (the script kept as the side-by-side test had it: Dear ImGui's navigation must not have seen a key no field
!< owned).
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings, ImGuiCond_FirstUseEver, &
                                ImGuiCol_COUNT, ImGuiItemFlags_MixedValue, ImGuiMod_Shift, ImGuiMod_Ctrl,              &
                                ImGuiInputTextFlags_CharsDecimal, ImGuiInputTextFlags_CharsHexadecimal,               &
                                ImGuiInputTextFlags_CharsUppercase, ImGuiInputTextFlags_CharsNoBlank,                 &
                                ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_AutoSelectAll,              &
                                ImGuiInputTextFlags_Password, ImGuiInputTextFlags_ReadOnly,                           &
                                ImGuiInputTextFlags_CallbackCompletion, ImGuiInputTextFlags_CallbackHistory,          &
                                ImGuiInputTextFlags_CallbackAlways, ImGuiInputTextFlags_CallbackCharFilter,           &
                                ImGuiInputTextFlags_CallbackResize, ImGuiInputTextFlags_EscapeClearsAll,              &
                                ImGuiInputTextFlags_AlwaysOverwrite, ImGuiInputTextFlags_NoUndoRedo,                  &
                                ImGuiInputTextFlags_NoHorizontalScroll, ImGuiInputTextFlags_ElideLeft,                &
                                ImGuiInputTextFlags_AllowTabInput, ImGuiInputTextFlags_WordWrap,                      &
                                ImGuiInputTextFlags_CtrlEnterForNewLine, ImGuiKey_LeftArrow, ImGuiKey_RightArrow,     &
                                ImGuiKey_UpArrow, ImGuiKey_DownArrow, ImGuiKey_PageUp, ImGuiKey_PageDown,             &
                                ImGuiKey_Home, ImGuiKey_End, ImGuiKey_Delete, ImGuiKey_Backspace, ImGuiKey_Enter,     &
                                ImGuiKey_Escape, ImGuiKey_Tab, ImGuiKey_A, ImGuiKey_C, ImGuiKey_V, ImGuiKey_X,        &
                                ImGuiKey_Y, ImGuiKey_Z, ImGuiKey_Insert
use figure_cimgui_core_enums, only : ImGuiItemFlags_ReadOnly
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_render, only : ui_render
use figure_ui_textedit, only : TE_UNDO_STATE_COUNT, TE_UNDO_CHAR_COUNT
use figure_ui_widgets_text
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXEV = 8192_int32      !< Scripted events.
integer(int32), parameter :: NFIELD = 21_int32       !< Fields.
integer(int32), parameter :: NBUF = 2048_int32       !< The largest fixed buffer.
integer(int32), parameter :: EV_POS = 1_int32, EV_DOWN = 2_int32, EV_UP = 3_int32, EV_KDOWN = 4_int32, EV_KUP = 5_int32, &
                             EV_CHAR = 6_int32, EV_CLIP = 7_int32, EV_QUERY = 8_int32 !< Event kinds: mouse move, button
                             !< down, up, key down, up, a character, the clipboard set, the find bar's selection asked.
integer(int32), parameter :: K_SINGLE = 1_int32, K_HINT = 2_int32, K_MULTI = 3_int32 !< Field kinds.
integer(int32), parameter :: F_PATH = 10_int32, F_FIND = 11_int32, F_FILTER = 13_int32, F_MIXED = 16_int32, &
                             F_ITEMRO = 17_int32, F_WRAP = 19_int32 !< Fields with special handling.
character(len=*), parameter :: GLYPHS = '9!sþïÞEc+jëæ^''*~mÌ6ÐöÖ}[àÃð<$èÒ7Â/ÚpãäiíB' // &
                                        'órÆ"ûL=VZbüâ)ôhG4PýÙ3ËÁguÿSOwÏ€NÍyÅtñÛÔY ' // &
                                        'FØkøXò8,%ù:0vßÀfê5HDa&(Üì—Õ._eÊJzáQlnKÄÝåq' // &
                                        'õÓ@xo]É{È1-|TA2Ç>W;dú#çîÎéCU?IMR�' !< The characters
   !< loaded before the frames (some never shown), in the order whose atlas layout the recordings keep (the side-by-side
   !< test's: the ones shown off x = 0 in both atlases).

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(64)        !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< The test's own failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being run.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
! the fields
character(len=16)          :: flabel(NFIELD)    !< Labels.
integer(int32)             :: fkind(NFIELD)     !< Kinds (`K_*`).
integer(int32)             :: fcap(NFIELD)      !< Fixed buffers' capacities (0: resizable).
integer(int32)             :: fflags(NFIELD)    !< Flags.
real(c_float)              :: fsize(2, NFIELD)  !< Multi-line sizes.
character(len=NBUF)        :: bbuf(NFIELD)      !< Fixed buffers.
character(len=:), allocatable :: bres_path      !< The resizable path.
character(len=:), allocatable :: bres_wrap      !< The resizable wrapped text.
! the callbacks' state
integer(int32)             :: b_step = 0_int32  !< The find bar's step.
logical                    :: b_dropdown = .false. !< The find bar's list asked.
logical                    :: b_query = .false. !< The find bar's text to be selected.
integer(int32)             :: b_ncb = 0_int32   !< Callbacks called.
! the clipboard and the IME
character(len=:), allocatable :: bclip          !< The clipboard.
integer(int32)             :: nime = 0_int32    !< IME data changes seen.
integer(int32)             :: nclip_set = 0_int32 !< Clipboard writes.
integer(int32)             :: nclip_get = 0_int32 !< Clipboard reads.
character(len=128)         :: clip_texts(8)     !< The script's clipboard contents.
! the script
integer(int32)             :: nev = 0_int32     !< Events.
integer(int32)             :: ev_f(MAXEV)       !< Their frames.
integer(int32)             :: ev_k(MAXEV)       !< Their kinds.
integer(int32)             :: ev_b(MAXEV)       !< Their button, key, character or clipboard text.
real(c_float)              :: ev_x(MAXEV), ev_y(MAXEV) !< Their positions.
integer(int32)             :: fcur = 0_int32    !< The script's next frame.
integer(int32)             :: nf = 1000000_int32 !< Frames (set when the script is built).
real(c_float)              :: px = 0.0_c_float, py = 0.0_c_float !< The script's mouse.
! counters
integer(int32)             :: nchanged = 0_int32 !< Fields returning true.
integer(int32)             :: nactivated = 0_int32 !< Fields activated.
integer(int32)             :: ndeact_edit = 0_int32 !< Fields deactivated after an edit.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with a field hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with a field active.
integer(int32)             :: nwidgets = 0_int32 !< Fields checked.
integer(int32)             :: nstates = 0_int32 !< Edit states checked.
integer(int32)             :: nsel = 0_int32    !< States with a selection.
integer(int32)             :: nundo = 0_int32   !< States with undo records.
integer(int32)             :: nredo = 0_int32   !< States with redo records.
integer(int32)             :: nfull_undo = 0_int32 !< States with the undo records' arrays full (or one short).
integer(int32)             :: nscroll = 0_int32 !< States scrolled (x or y).
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: max_len = 0_int32 !< Longest text edited.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f    !< Frame.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_text: next_frame returned false headless'
   enddo
   ctx%get_clipboard_text => b_get_clipboard
   ctx%set_clipboard_text => b_set_clipboard
   allocate(character(len=0) :: bclip)
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   call init_fields()
   f = 0_int32
   do
      f = f + 1_int32
      if (f > nf) exit
      frame_now = f
      if (f == 4_int32) call build_script()
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         nframes = nframes + 1_int32
         call b_ui_drawdata(nframes, bframe)
         call check_frame_end()
      endif
      call ui_new_frame(ctx, B_DT)
      call expect(fl() // 'want text input', ctx%want_text_input)
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      call script()
      call expect(fl() // 'mouse cursor', ctx%mouse_cursor)
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   call b_ui_picture('last frame', bframe, W, H)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: frames checked ', nframes, ', events ', &
      nev, ', fields checked ', nwidgets, ', changed ', nchanged, ', activated ', nactivated, &
      ', deactivated after an edit ', ndeact_edit
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: edit states checked ', nstates, &
      ' (selection ', nsel, ', undo ', nundo, ', redo ', nredo, ', scrolled ', nscroll, ', undo full ', nfull_undo, &
      '), longest text ', max_len
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: frames hovered ', nhover_frames, &
      ', active ', nactive_frames, ', wanting text ', nwant_text, ', IME changes ', nime, ', clipboard writes ', &
      nclip_set, ', reads ', nclip_get
   write(output_unit, '(A,I0)') 'figure_test_ui_text: callbacks ', b_ncb
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= nf - 3_int32 .and. nchanged >= 40_int32 .and. &
        nactivated >= 20_int32 .and. ndeact_edit >= 8_int32 .and. nstates >= 500_int32 .and. nsel >= 50_int32 .and. &
        nundo >= 100_int32 .and. nredo >= 10_int32 .and. nfull_undo > 0_int32 .and. nscroll >= 50_int32 .and. &
        nime >= 10_int32 .and. nclip_set >= 3_int32 .and. nclip_get >= 3_int32 .and. b_ncb > 10_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_text: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! fields

   subroutine def(k, label, kind, cap, flags, text, sx, sy)
   !< A field: its label, kind, capacity, flags, initial text, size.
   integer(int32),   intent(in)           :: k      !< Field.
   character(len=*), intent(in)           :: label  !< Label.
   integer(int32),   intent(in)           :: kind   !< Kind.
   integer(int32),   intent(in)           :: cap    !< Capacity (0: resizable).
   integer(int32),   intent(in)           :: flags  !< Flags.
   character(len=*), intent(in)           :: text   !< Initial text.
   real(c_float),    intent(in), optional :: sx, sy !< Size.

   flabel(k) = label
   fkind(k) = kind
   fcap(k) = cap
   fflags(k) = flags
   fsize(:, k) = 0.0_c_float
   if (present(sx)) fsize(1, k) = sx
   if (present(sy)) fsize(2, k) = sy
   bbuf(k) = repeat(achar(0), NBUF)
   if (len(text) > 0) bbuf(k)(1:len(text)) = text
   endsubroutine def

   subroutine init_fields()
   !< The fields and their initial texts.
   character(len=*), parameter :: LINES = 'The first line of the multi-line field, long enough to scroll it sideways ' // &
      'when the cursor goes to its end.' // achar(10) // 'second line' // achar(10) // 'third: ünïcödé €uro' // achar(10) // &
      'fourth' // achar(10) // 'fifth line' // achar(10) // achar(10) // 'seventh after an empty one' // achar(10) // &
      'eighth' // achar(10) // 'ninth' // achar(10) // 'tenth line' // achar(10) // 'eleventh' // achar(10) // &
      'twelfth' // achar(10) // 'thirteenth, the last' !< The multi-line field's text.
   character(len=*), parameter :: PARA = 'Word wrapping keeps the words whole: this paragraph is wrapped at the ' // &
      'field''s width, a verylongwordthatcannotfitonasinglelineofthefieldisthencut, then more words.' // achar(10) // &
      'A second paragraph after a new line.' !< The wrapped field's text.
   character(len=*), parameter :: RO = 'Read-only lines' // achar(10) // 'can be selected' // achar(10) // &
      'and copied' // achar(10) // 'but not changed' // achar(10) // 'line five' // achar(10) // 'line six' // &
      achar(10) // 'line seven' // achar(10) // 'line eight' !< The read-only multi-line field's text.

   call def(1, 'Name', K_SINGLE, 64, 0, 'Hello world, ünïcode!')
   call def(2, 'Hint##h', K_HINT, 32, 0, '')
   call def(3, 'Decimal', K_SINGLE, 16, int(ImGuiInputTextFlags_CharsDecimal), '3.14')
   call def(4, 'Hex', K_SINGLE, 16, int(ior(ImGuiInputTextFlags_CharsHexadecimal, ImGuiInputTextFlags_CharsUppercase)), 'BEEF')
   call def(5, 'NoBlank', K_SINGLE, 16, int(ImGuiInputTextFlags_CharsNoBlank), 'ab')
   call def(6, 'Enter', K_SINGLE, 32, int(ior(ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_AutoSelectAll)), &
            'press enter')
   call def(7, 'Password', K_SINGLE, 32, int(ImGuiInputTextFlags_Password), 'secret')
   call def(8, 'ReadOnly', K_SINGLE, 64, int(ImGuiInputTextFlags_ReadOnly), 'read only text, select me')
   call def(9, 'Tiny', K_SINGLE, 8, 0, 'abc')
   call def(F_PATH, 'Path', K_HINT, 0, int(ior(ior(ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_ElideLeft), &
            ImGuiInputTextFlags_CallbackCompletion)), '/home/user/projects/figure/src/very/long/path')
   call def(F_FIND, 'Find', K_HINT, 64, int(ior(ImGuiInputTextFlags_CallbackHistory, ImGuiInputTextFlags_CallbackAlways)), '')
   call def(12, 'Escape', K_SINGLE, 32, int(ImGuiInputTextFlags_EscapeClearsAll), 'clear me')
   call def(F_FILTER, 'Filter', K_SINGLE, 32, int(ImGuiInputTextFlags_CallbackCharFilter), '')
   call def(14, 'Overwrite', K_SINGLE, 32, int(ImGuiInputTextFlags_AlwaysOverwrite), 'overwrite')
   call def(15, 'NoUndo', K_SINGLE, 96, int(ior(ImGuiInputTextFlags_NoUndoRedo, ImGuiInputTextFlags_NoHorizontalScroll)), &
            'no undo')
   call def(F_MIXED, 'Mixed', K_SINGLE, 32, 0, 'mixed')
   call def(F_ITEMRO, 'ItemRO', K_SINGLE, 32, 0, 'item read-only')
   call def(18, 'Multi', K_MULTI, NBUF, int(ImGuiInputTextFlags_AllowTabInput), LINES, 360.0_c_float, 150.0_c_float)
   call def(F_WRAP, 'Wrap', K_MULTI, 0, int(ImGuiInputTextFlags_WordWrap), '', 360.0_c_float, 120.0_c_float)
   call def(20, 'CtrlNL', K_MULTI, 256, int(ImGuiInputTextFlags_CtrlEnterForNewLine), 'line1', 360.0_c_float, 60.0_c_float)
   call def(21, 'MultiRO', K_MULTI, 512, int(ImGuiInputTextFlags_ReadOnly), RO, 360.0_c_float, 80.0_c_float)
   bres_path = '/home/user/projects/figure/src/very/long/path'
   bres_wrap = PARA
   clip_texts(1) = 'pasted'
   clip_texts(2) = 'ünï€—' // char(240) // char(159) // char(152) // char(128) // 'x'
   clip_texts(3) = 'two' // achar(10) // 'lines'
   clip_texts(4) = '12a,5e-3'
   clip_texts(5) = 'a b c'
   clip_texts(6) = ''
   clip_texts(7) = 'tab' // achar(9) // 'in'
   clip_texts(8) = 'üüüü'
   endsubroutine init_fields

   ! the frame's end: the IME requests and the clipboard

   subroutine check_frame_end()
   !< After a frame ended: the IME requests (the data, on the frames B found it changed) and the clipboard.

   call expect(fl() // 'IME changed', ctx%ime_changed)
   if (ctx%ime_changed) call expect(fl() // 'IME data', [ctx%ime_want_visible, ctx%ime_want_text_input], &
                                    [ctx%ime_input_pos, ctx%ime_input_line_height])
   call expect(fl() // 'clipboard', bclip)
   call expect(fl() // 'clipboard length', len(bclip, kind=int32))
   if (ctx%ime_changed) nime = nime + 1_int32
   endsubroutine check_frame_end

   subroutine record(label, r)
   !< Keep B's rect of an item by label.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   endsubroutine record

   function rect_of(label) result(r)
   !< A recorded rect.
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) error stop 'figure_test_ui_text: the script aims at an item never recorded'
   endfunction rect_of


   ! the platform's functions: the clipboard

   subroutine b_get_clipboard(text, has_text)
   !< The context's `get_clipboard_text`: the fake clipboard.
   character(len=:), allocatable, intent(out) :: text     !< Text.
   logical,                       intent(out) :: has_text !< A text.

   text = bclip
   has_text = .true.
   nclip_get = nclip_get + 1_int32
   endsubroutine b_get_clipboard

   subroutine b_set_clipboard(text)
   !< The context's `set_clipboard_text`: the fake clipboard set.
   character(len=*), intent(in) :: text !< Text.

   bclip = text
   nclip_set = nclip_set + 1_int32
   endsubroutine b_set_clipboard

   ! the callback

   function b_cb(data) result(r)
   !< The callback of the path, find and filter fields (by event): the path completed, the find bar's step and
   !< selection, the filter's characters ('x' dropped, 'q' made 'Q').
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.
   integer(int32)                                   :: r    !< Result.

   r = 0_int32
   b_ncb = b_ncb + 1_int32
   if (data%event_flag == ImGuiInputTextFlags_CallbackCompletion) then
      call ui_callback_delete_chars(data, 0_int32, data%buf_text_len)
      call ui_callback_insert_chars(data, 0_int32, '/home/user/completed/')
   elseif (data%event_flag == ImGuiInputTextFlags_CallbackHistory) then
      b_step = merge(-1_int32, 1_int32, data%event_key == ImGuiKey_UpArrow)
      if (data%event_key == ImGuiKey_DownArrow) b_dropdown = .true.
   elseif (data%event_flag == ImGuiInputTextFlags_CallbackAlways) then
      if (b_query) then
         call ui_callback_select_all(data)
         b_query = .false.
      endif
   elseif (data%event_flag == ImGuiInputTextFlags_CallbackCharFilter) then
      if (data%event_char == ichar('x')) then
         r = 1_int32
      elseif (data%event_char == ichar('q')) then
         data%event_char = ichar('Q')
      endif
   endif
   endfunction b_cb

   ! the script: gestures expanded into one event a frame

   subroutine add_ev(k, b, x, y)
   !< An event at the script's frame; the frame advances.
   integer(int32), intent(in) :: k    !< Kind.
   integer(int32), intent(in) :: b    !< Button, key, character, clipboard text.
   real(c_float),  intent(in) :: x, y !< Position (a move).

   if (nev >= MAXEV) error stop 'figure_test_ui_text: too many events'
   nev = nev + 1_int32
   ev_f(nev) = fcur
   ev_k(nev) = k
   ev_b(nev) = b
   ev_x(nev) = x
   ev_y(nev) = y
   fcur = fcur + 1_int32
   endsubroutine add_ev

   subroutine g_wait(n)
   !< Frames without events.
   integer(int32), intent(in) :: n !< Frames.

   fcur = fcur + n
   endsubroutine g_wait

   subroutine g_move(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x, y !< Position.

   px = x
   py = y
   call add_ev(EV_POS, 0_int32, x, y)
   endsubroutine g_move

   subroutine g_aim(label, fx, fy)
   !< The mouse to a fraction of a recorded rect.
   character(len=*), intent(in) :: label  !< Item.
   real(c_float),    intent(in) :: fx, fy !< Fractions.
   real(c_float)                :: r(4)   !< Rect.

   r = rect_of(label)
   call g_move(real(int(r(1) + (r(3) - r(1)) * fx), c_float), real(int(r(2) + (r(4) - r(2)) * fy), c_float))
   endsubroutine g_aim

   subroutine g_click(label, fx, fy, wait)
   !< Aim, press, release (then frames idle, default 3: the double-click time out of the way is the caller's).
   character(len=*), intent(in)           :: label !< Item.
   real(c_float),    intent(in)           :: fx    !< Fraction of the width.
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   integer(int32),   intent(in), optional :: wait  !< Frames idle after.
   real(c_float)                          :: y     !< Fraction.
   integer(int32)                         :: n     !< Frames idle.

   y = 0.5_c_float
   if (present(fy)) y = fy
   n = 3_int32
   if (present(wait)) n = wait
   call g_aim(label, fx, y)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(n)
   endsubroutine g_click

   subroutine g_multi_click(label, fx, n, fy)
   !< n clicks at the same point, one frame apart (a double or triple click), then a pause beyond the double-click
   !< time.
   character(len=*), intent(in)           :: label !< Item.
   real(c_float),    intent(in)           :: fx    !< Fraction of the width.
   integer(int32),   intent(in)           :: n     !< Clicks.
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height.
   integer(int32)                         :: k     !< Counter.
   real(c_float)                          :: y     !< Fraction.

   y = 0.5_c_float
   if (present(fy)) y = fy
   call g_aim(label, fx, y)
   do k = 1_int32, n
      call add_ev(EV_DOWN, 0_int32, px, py)
      call add_ev(EV_UP, 0_int32, px, py)
   enddo
   call g_wait(24_int32)
   endsubroutine g_multi_click

   subroutine g_drag(label, fx, fy, dx, dy, n, shift)
   !< Aim, (Shift down,) press, n moves by (dx, dy), release, (Shift up,) frames idle beyond the double-click time.
   character(len=*), intent(in)           :: label  !< Item.
   real(c_float),    intent(in)           :: fx, fy !< Fractions.
   real(c_float),    intent(in)           :: dx, dy !< Step [pixels].
   integer(int32),   intent(in)           :: n      !< Steps.
   logical,          intent(in), optional :: shift  !< Shift held.
   integer(int32)                         :: k      !< Counter.
   logical                                :: s      !< Shift.

   s = .false.
   if (present(shift)) s = shift
   call g_aim(label, fx, fy)
   if (s) call add_ev(EV_KDOWN, int(ImGuiMod_Shift, int32), px, py)
   call add_ev(EV_DOWN, 0_int32, px, py)
   do k = 1_int32, n
      call g_move(px + dx, py + dy)
   enddo
   call add_ev(EV_UP, 0_int32, px, py)
   if (s) call add_ev(EV_KUP, int(ImGuiMod_Shift, int32), px, py)
   call g_wait(24_int32)
   endsubroutine g_drag

   subroutine g_key(key, mods, hold)
   !< A key pressed with modifiers (each a frame down before, up after), held `hold` frames (default 1).
   integer(c_int), intent(in)           :: key  !< Key.
   integer(int32), intent(in), optional :: mods !< `ImGuiMod_*` held.
   integer(int32), intent(in), optional :: hold !< Frames held.
   integer(int32)                       :: m, h !< Modifiers, frames.

   m = 0_int32
   if (present(mods)) m = mods
   h = 1_int32
   if (present(hold)) h = hold
   if (iand(m, int(ImGuiMod_Ctrl, int32)) /= 0_int32) call add_ev(EV_KDOWN, int(ImGuiMod_Ctrl, int32), px, py)
   if (iand(m, int(ImGuiMod_Shift, int32)) /= 0_int32) call add_ev(EV_KDOWN, int(ImGuiMod_Shift, int32), px, py)
   call add_ev(EV_KDOWN, int(key, int32), px, py)
   if (h > 1_int32) call g_wait(h - 1_int32)
   call add_ev(EV_KUP, int(key, int32), px, py)
   if (iand(m, int(ImGuiMod_Shift, int32)) /= 0_int32) call add_ev(EV_KUP, int(ImGuiMod_Shift, int32), px, py)
   if (iand(m, int(ImGuiMod_Ctrl, int32)) /= 0_int32) call add_ev(EV_KUP, int(ImGuiMod_Ctrl, int32), px, py)
   endsubroutine g_key

   subroutine g_keys(key, n, mods)
   !< A key pressed n times.
   integer(c_int), intent(in)           :: key  !< Key.
   integer(int32), intent(in)           :: n    !< Times.
   integer(int32), intent(in), optional :: mods !< Modifiers.
   integer(int32)                       :: k    !< Counter.

   do k = 1_int32, n
      if (present(mods)) then
         call g_key(key, mods)
      else
         call g_key(key)
      endif
   enddo
   endsubroutine g_keys

   subroutine g_type(text)
   !< UTF-8 text typed, a character a frame (its code points as a backend sends them).
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: i, c, n !< Position, code point, bytes.

   i = 1_int32
   do while (i <= len(text, kind=int32))
      call utf8_next(text, i, c, n)
      i = i + n
      call add_ev(EV_CHAR, c, px, py)
   enddo
   endsubroutine g_type

   subroutine g_clip(k)
   !< The clipboard set to the script's text k.
   integer(int32), intent(in) :: k !< Text.

   call add_ev(EV_CLIP, k, px, py)
   endsubroutine g_clip

   subroutine g_away()
   !< A click on the background of the first window (the active field loses the focus).
   real(c_float) :: r(4) !< The last field's rect.

   r = rect_of('ItemRO')
   call g_move(r(1) + 4.0_c_float, r(4) + 40.0_c_float)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(24_int32)
   endsubroutine g_away

   subroutine build_script()
   !< The gestures, from the rects recorded on the first frames.
   integer(int32) :: ctrl, shift, cs !< Modifiers.

   ctrl = int(ImGuiMod_Ctrl, int32)
   shift = int(ImGuiMod_Shift, int32)
   cs = ior(ctrl, shift)
   fcur = 5_int32
   ! Name: hovered, activated, typed in ASCII and UTF-8, moved by characters, words, ends; selections; deletions;
   ! undo and redo; key repeats; clipboard round trips; double and triple clicks; drags; horizontal scrolling
   call g_aim('Name', 0.2_c_float, 0.5_c_float)
   call g_wait(3_int32)
   call g_click('Name', 0.3_c_float)
   call g_type('abc')
   call g_type('é€—' // char(240) // char(159) // char(152) // char(128))
   call g_keys(ImGuiKey_LeftArrow, 3_int32)
   call g_keys(ImGuiKey_LeftArrow, 2_int32, shift)
   call g_key(ImGuiKey_RightArrow)
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_End)
   call g_keys(ImGuiKey_LeftArrow, 2_int32, ctrl)
   call g_key(ImGuiKey_RightArrow, ctrl)
   call g_key(ImGuiKey_Home, shift)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Y, ctrl)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Z, cs)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Backspace, hold=30_int32)
   call g_type('again, words here')
   call g_key(ImGuiKey_Backspace, ctrl)
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_Delete, ctrl)
   call g_key(ImGuiKey_RightArrow, hold=25_int32)
   call g_key(ImGuiKey_LeftArrow, shift, hold=20_int32)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_C, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_Home)
   call g_keys(ImGuiKey_RightArrow, 4_int32, shift)
   call g_key(ImGuiKey_X, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_V, ctrl)
   call g_keys(ImGuiKey_Z, 12_int32, ctrl)
   call g_keys(ImGuiKey_Y, 4_int32, ctrl)
   call g_clip(2_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_clip(3_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_Insert, shift)
   call g_key(ImGuiKey_Home, shift)
   call g_key(ImGuiKey_Insert, ctrl)
   call g_key(ImGuiKey_Delete, shift)
   call g_keys(ImGuiKey_Z, 3_int32, ctrl)
   call g_multi_click('Name', 0.35_c_float, 2_int32)
   call g_multi_click('Name', 0.2_c_float, 3_int32)
   call g_drag('Name', 0.1_c_float, 0.5_c_float, 9.0_c_float, 0.0_c_float, 10_int32)
   call g_click('Name', 0.9_c_float, wait=24_int32)
   call g_aim('Name', 0.15_c_float, 0.5_c_float)
   call add_ev(EV_KDOWN, shift, px, py)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call add_ev(EV_KUP, shift, px, py)
   call g_wait(24_int32)
   call g_drag('Name', 0.6_c_float, 0.5_c_float, 30.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('Name', 0.5_c_float, 0.5_c_float, -40.0_c_float, 3.0_c_float, 10_int32)
   call g_key(ImGuiKey_End)
   call g_type(' and a long tail typed past the width of the field')
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_End, shift)
   call g_key(ImGuiKey_LeftArrow)
   call g_key(ImGuiKey_RightArrow, ctrl, hold=24_int32)
   call g_key(ImGuiKey_Escape)
   call g_wait(4_int32)
   ! Name again then straight to the hint field (the deactivated field's text kept a frame)
   call g_click('Name', 0.5_c_float)
   call g_type('x')
   call g_wait(2_int32)
   call g_click('Hint##h', 0.5_c_float)
   call g_type('hi')
   call g_keys(ImGuiKey_Backspace, 2_int32)
   call g_wait(40_int32)
   call g_type('end')
   call g_away()
   ! the filters
   call g_click('Decimal', 0.9_c_float)
   call g_key(ImGuiKey_End)
   call g_type('1a2,5x-' // char(239) // char(188) // char(147))
   call g_clip(4_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_Enter)
   call g_click('Hex', 0.9_c_float)
   call g_key(ImGuiKey_End)
   call g_type('deadbeefg' // char(239) // char(188) // char(161))
   call g_key(ImGuiKey_Enter)
   call g_click('NoBlank', 0.9_c_float)
   call g_key(ImGuiKey_End)
   call g_type('a b' // achar(9) // 'c' // char(227) // char(128) // char(128) // 'd')
   call g_clip(5_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_away()
   ! Enter returns true, all selected at activation
   call g_click('Enter', 0.5_c_float)
   call g_type('new')
   call g_key(ImGuiKey_Enter)
   call g_click('Enter', 0.2_c_float, wait=4_int32)
   call g_key(ImGuiKey_Enter)
   ! password: no word moves, no copy
   call g_click('Password', 0.5_c_float)
   call g_type('pw word')
   call g_key(ImGuiKey_LeftArrow, ctrl)
   call g_key(ImGuiKey_RightArrow, ctrl)
   call g_key(ImGuiKey_Home, shift)
   call g_key(ImGuiKey_C, ctrl)
   call g_key(ImGuiKey_X, ctrl)
   call g_key(ImGuiKey_Delete)
   call g_type('s3cr3t')
   call g_multi_click('Password', 0.4_c_float, 2_int32)
   call g_away()
   ! read-only: selected, copied, not changed
   call g_click('ReadOnly', 0.3_c_float)
   call g_drag('ReadOnly', 0.1_c_float, 0.5_c_float, 8.0_c_float, 0.0_c_float, 8_int32)
   call g_key(ImGuiKey_C, ctrl)
   call g_type('zz')
   call g_key(ImGuiKey_Backspace)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_C, ctrl)
   call g_keys(ImGuiKey_RightArrow, 3_int32, ctrl)
   call g_multi_click('ReadOnly', 0.5_c_float, 2_int32)
   call g_away()
   ! a buffer of 8 bytes: typing and pasting cut at its capacity, at a whole code point
   call g_click('Tiny', 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_type('defghij')
   call g_keys(ImGuiKey_Backspace, 3_int32)
   call g_clip(8_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_away()
   ! the path field: elided while inactive, completed by Tab, validated by Enter
   call g_aim('Path', 0.5_c_float, 0.5_c_float)
   call g_wait(2_int32)
   call g_click('Path', 0.5_c_float)
   call g_key(ImGuiKey_Tab)
   call g_type('sub/dir')
   call g_key(ImGuiKey_Tab)
   call g_type('more')
   call g_key(ImGuiKey_Enter)
   call g_click('Path', 0.8_c_float)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_Delete)
   call g_wait(3_int32)
   call g_type('/short')
   call g_away()
   ! the find bar: its text selected by the callback, the arrows' history steps
   call add_ev(EV_QUERY, 0_int32, px, py)
   call g_click('Find', 0.5_c_float)
   call g_type('query')
   call add_ev(EV_QUERY, 0_int32, px, py)
   call g_wait(2_int32)
   call g_key(ImGuiKey_UpArrow)
   call g_key(ImGuiKey_DownArrow)
   call g_key(ImGuiKey_DownArrow, hold=24_int32)
   call g_key(ImGuiKey_Escape)
   call g_wait(3_int32)
   ! Escape clears all, then deactivates
   call g_click('Escape', 0.5_c_float)
   call g_type('x')
   call g_key(ImGuiKey_Escape)
   call g_key(ImGuiKey_Escape)
   call g_wait(3_int32)
   ! the character filter callback
   call g_click('Filter', 0.5_c_float)
   call g_type('axqzxq')
   call g_clip(1_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_away()
   ! overwrite mode
   call g_click('Overwrite', 0.25_c_float)
   call g_type('XY')
   call g_key(ImGuiKey_End)
   call g_type('Z')
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Z, ctrl)
   call g_away()
   ! no undo, no horizontal scroll
   call g_click('NoUndo', 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_type(' and a text longer than the field is wide, never scrolled')
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_End)
   call g_away()
   ! the mixed value: '-' shown while inactive, all selected at activation
   call g_click('Mixed', 0.5_c_float)
   call g_type('m')
   call g_key(ImGuiKey_Enter)
   call g_wait(3_int32)
   ! the item read-only flag
   call g_click('ItemRO', 0.5_c_float)
   call g_keys(ImGuiKey_RightArrow, 3_int32, shift)
   call g_key(ImGuiKey_C, ctrl)
   call g_type('no')
   call g_away()
   ! the multi-line field: Tab, Enter, pages, lines, scrolling, mouse across lines
   call g_click('Multi', 0.3_c_float, 0.2_c_float)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Tab)
   call g_type('tabbed')
   call g_key(ImGuiKey_Enter)
   call g_type('new line')
   call g_type(repeat('ab', 53)) ! more edits than stb's 99 undo records: the oldest dropped
   call g_keys(ImGuiKey_Z, 3_int32, ctrl)
   call g_key(ImGuiKey_Y, ctrl)
   call g_key(ImGuiKey_End, ctrl)
   call g_key(ImGuiKey_PageUp)
   call g_key(ImGuiKey_PageDown)
   call g_keys(ImGuiKey_UpArrow, 4_int32)
   call g_keys(ImGuiKey_DownArrow, 2_int32, shift)
   call g_key(ImGuiKey_PageUp, shift)
   call g_key(ImGuiKey_RightArrow)
   call g_key(ImGuiKey_DownArrow, ctrl)
   call g_key(ImGuiKey_DownArrow, ctrl)
   call g_key(ImGuiKey_UpArrow, ctrl)
   call g_key(ImGuiKey_Home, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_DownArrow, hold=30_int32)
   call g_key(ImGuiKey_Backspace, hold=20_int32)
   call g_drag('Multi', 0.2_c_float, 0.3_c_float, 6.0_c_float, 9.0_c_float, 8_int32)
   call g_multi_click('Multi', 0.4_c_float, 2_int32, 0.5_c_float)
   call g_multi_click('Multi', 0.4_c_float, 3_int32, 0.5_c_float)
   call g_key(ImGuiKey_C, ctrl)
   call g_key(ImGuiKey_End, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_clip(7_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_keys(ImGuiKey_Z, 6_int32, ctrl)
   call g_key(ImGuiKey_Home, cs)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_Z, ctrl)
   call g_away()
   ! the wrapped field: moves across wrapped lines, ends of wrapped lines, a word cut
   call g_click('Wrap', 0.5_c_float, 0.2_c_float)
   call g_keys(ImGuiKey_DownArrow, 2_int32)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Home)
   call g_keys(ImGuiKey_RightArrow, 3_int32, ctrl)
   call g_key(ImGuiKey_End, shift)
   call g_keys(ImGuiKey_DownArrow, 3_int32)
   call g_key(ImGuiKey_UpArrow)
   call g_type(' inserted words to rewrap the paragraph')
   call g_key(ImGuiKey_Enter)
   call g_type('and a new line')
   call g_drag('Wrap', 0.3_c_float, 0.3_c_float, 10.0_c_float, 6.0_c_float, 8_int32)
   call g_multi_click('Wrap', 0.6_c_float, 3_int32, 0.4_c_float)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_End, ctrl)
   call g_away()
   ! Ctrl+Enter for a new line: Enter validates
   call g_click('CtrlNL', 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Enter, ctrl)
   call g_type('line2')
   call g_key(ImGuiKey_Enter, shift)
   call g_type('line3')
   call g_key(ImGuiKey_Enter)
   call g_wait(3_int32)
   ! the read-only multi-line field
   call g_click('MultiRO', 0.5_c_float, 0.3_c_float)
   call g_key(ImGuiKey_PageDown)
   call g_key(ImGuiKey_End, ctrl)
   call g_key(ImGuiKey_PageUp, shift)
   call g_key(ImGuiKey_C, ctrl)
   call g_type('no')
   call g_drag('MultiRO', 0.2_c_float, 0.2_c_float, 5.0_c_float, 7.0_c_float, 9_int32)
   call g_away()
   ! back to the first field, focus lost by a click elsewhere after an edit
   call g_click('Name', 0.5_c_float)
   call g_type(' bye')
   call g_click('Multi', 0.5_c_float, 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_away()
   call g_move(5.0_c_float, 595.0_c_float)
   nf = fcur + 4_int32
   endsubroutine build_script

   subroutine inject(f)
   !< The events of frame `f`, queued to the context.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: e, n !< Event, length.

   do e = 1_int32, nev
      if (ev_f(e) /= f) cycle
      select case (ev_k(e))
      case (EV_POS)
         call io_add_mouse_pos(ctx%io, ev_x(e), ev_y(e))
      case (EV_DOWN, EV_UP)
         call io_add_mouse_button(ctx%io, ev_b(e), ev_k(e) == EV_DOWN)
      case (EV_KDOWN, EV_KUP)
         call io_add_key(ctx%io, ev_b(e), ev_k(e) == EV_KDOWN)
      case (EV_CHAR)
         call io_add_char(ctx%io, ev_b(e))
      case (EV_CLIP)
         n = len_trim(clip_texts(ev_b(e)), kind=int32)
         bclip = clip_texts(ev_b(e))(1:n)
      case (EV_QUERY)
         b_query = .true.
      endselect
   enddo
   endsubroutine inject

   ! the UI

   subroutine script()
   !< The two windows and their fields.
   logical         :: vb !< Begin's result.
   integer(int32)  :: k  !< Field.

   call ui_set_next_window_pos(ctx, 10.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Single', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call expect(fl() // 'Single Begin', vb)
   if (vb) then
      do k = 1_int32, 17_int32
         call field(k)
      enddo
   endif
   call ui_end(ctx)
   call ui_set_next_window_pos(ctx, 405.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Multi-line', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call expect(fl() // 'Multi-line Begin', vb)
   if (vb) then
      do k = 18_int32, NFIELD
         call field(k)
      enddo
   endif
   call ui_end(ctx)
   endsubroutine script

   subroutine field(k)
   !< A field, then the checks.
   integer(int32), intent(in) :: k  !< Field.
   logical                    :: cb !< Result.
   character(len=:), allocatable :: lab !< Label.
   integer(int32)             :: fl_ !< Flags.

   lab = trim(flabel(k))
   fl_ = fflags(k)
   if (k == F_MIXED) then
      call ui_push_item_flag(ctx, int(ImGuiItemFlags_MixedValue, int32), .true.)
   elseif (k == F_ITEMRO) then
      call ui_push_item_flag(ctx, int(ImGuiItemFlags_ReadOnly, int32), .true.)
   endif
   select case (k)
   case (F_PATH)
      cb = ui_input_text_with_hint_resizable(ctx, lab, 'folder', bres_path, fl_, b_cb)
   case (F_WRAP)
      cb = ui_input_text_multiline_resizable(ctx, lab, bres_wrap, fsize(1, k), fsize(2, k), fl_, b_cb)
   case default
      select case (fkind(k))
      case (K_SINGLE)
         cb = ui_input_text(ctx, lab, bbuf(k)(1:fcap(k)), fl_, b_cb)
      case (K_HINT)
         cb = ui_input_text_with_hint(ctx, lab, hint_of(k), bbuf(k)(1:fcap(k)), fl_, b_cb)
      case default
         cb = ui_input_text_multiline(ctx, lab, bbuf(k)(1:fcap(k)), fsize(1, k), fsize(2, k), fl_, b_cb)
      endselect
   endselect
   call post(k, lab, cb)
   if (k == F_MIXED .or. k == F_ITEMRO) call ui_pop_item_flag(ctx)
   endsubroutine field

   function hint_of(k) result(h)
   !< A field's hint.
   integer(int32), intent(in)    :: k !< Field.
   character(len=:), allocatable :: h !< Hint.

   if (k == F_FIND) then
      h = 'find'
   else
      h = 'type here...'
   endif
   endfunction hint_of

   ! checks after a field

   subroutine post(k, label, cb)
   !< After a field: its result, its buffer, the callbacks' effects, the item's status, rect and IDs; its rect recorded,
   !< the edit state when the field owns it.
   integer(int32),   intent(in) :: k     !< Field.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: cb    !< Result.
   logical                      :: qb(8) !< Item queries.
   integer(int32)               :: n     !< A text's length.

   nwidgets = nwidgets + 1_int32
   call expect(fl() // label // ': result', cb)
   if (cb) nchanged = nchanged + 1_int32
   call x_buffer(k, label)
   if (k == F_PATH) then
      n = len(bres_path, kind=int32)
   elseif (k == F_WRAP) then
      n = len(bres_wrap, kind=int32)
   else
      n = index(bbuf(k)(1:fcap(k)), achar(0), kind=int32) - 1_int32
      if (n < 0_int32) n = fcap(k)
   endif
   max_len = max(max_len, n)
   call expect(fl() // label // ': callback effects', [b_step, merge(1_int32, 0_int32, b_dropdown), &
                                                       merge(1_int32, 0_int32, b_query)])
   qb(1) = ui_is_item_hovered(ctx, 0_int32)
   qb(2) = ui_is_item_active(ctx)
   qb(3) = ui_is_item_activated(ctx)
   if (qb(3)) nactivated = nactivated + 1_int32
   qb(4) = ui_is_item_deactivated(ctx)
   qb(5) = ui_is_item_deactivated_after_edit(ctx)
   if (qb(5)) ndeact_edit = ndeact_edit + 1_int32
   qb(6) = ui_is_item_edited(ctx)
   qb(7) = ui_is_item_focused(ctx)
   qb(8) = ui_is_item_visible(ctx)
   call expect(fl() // label // ': item', qb, ctx%last_item_rect)
   call expect(fl() // label // ': ids', [ctx%last_item_id, ctx%active_id])
   call record(label, ctx%last_item_nav_rect) ! the frame (the label beside it is not the field's)
   call check_state(label)
   endsubroutine post

   subroutine check_state(label)
   !< The edit state, when the last item owns it (`x_state`); its counters.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: owned !< The state is the item's.

   owned = ui_input_text_state_active(ctx, ctx%last_item_id)
   call x_state(label, owned)
   if (.not. owned) return
   nstates = nstates + 1_int32
   associate(st => ctx%input_text_state, u => ctx%input_text_state%undo)
   if (st%select_start /= st%select_end) nsel = nsel + 1_int32
   if (st%scroll(1) /= 0.0_c_float .or. st%scroll(2) /= 0.0_c_float) nscroll = nscroll + 1_int32
   if (u%undo_point > 0_int32) nundo = nundo + 1_int32
   if (u%undo_point + TE_UNDO_STATE_COUNT - u%redo_point >= TE_UNDO_STATE_COUNT - 1_int32) nfull_undo = nfull_undo + 1_int32
   if (u%redo_point < TE_UNDO_STATE_COUNT) nredo = nredo + 1_int32
   endassociate
   endsubroutine check_state

   ! helpers

   subroutine utf8_next(text, i, c, n)
   !< The code point at byte i of UTF-8 text and its bytes (well-formed text).
   character(len=*), intent(in)  :: text !< Text.
   integer(int32),   intent(in)  :: i    !< Byte.
   integer(int32),   intent(out) :: c    !< Code point.
   integer(int32),   intent(out) :: n    !< Bytes.
   integer(int32)                :: b, k !< Lead byte, counter.

   b = ichar(text(i:i), int32)
   if (b < 128_int32) then
      c = b
      n = 1_int32
      return
   elseif (b < 224_int32) then
      c = iand(b, 31_int32)
      n = 2_int32
   elseif (b < 240_int32) then
      c = iand(b, 15_int32)
      n = 3_int32
   else
      c = iand(b, 7_int32)
      n = 4_int32
   endif
   do k = 1_int32, n - 1_int32
      c = ior(ishft(c, 6), iand(ichar(text(i + k:i + k), int32), 63_int32))
   enddo
   endsubroutine utf8_next

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 60_int32) write(output_unit, '(2A)') 'figure_test_ui_text: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   ! the recorded checks' helpers

   function fl() result(s)
   !< The labels' prefix of the frame being run: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(frame_now) // ' '
   endfunction fl

   subroutine dg_word(h, w)
   !< FNV-1a's step over a 32-bit word: h = (h xor w) * 0x100000001B3 mod 2**64, in 32-bit halves (no overflow).
   integer(int64), intent(inout) :: h(2) !< State (high, low).
   integer(int32), intent(in)    :: w    !< Word.
   integer(int64), parameter     :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter     :: P = 435_int64          !< The FNV prime's low part (its high part: 2**40).
   integer(int64)                :: lo, hi, plo            !< Halves, a product.

   lo = ieor(h(2), iand(int(w, int64), M32))
   hi = h(1)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   h = [hi, iand(plo, M32)]
   endsubroutine dg_word

   subroutine dg_text(h, s)
   !< FNV-1a's steps over a text's bytes (one word each), after its length.
   integer(int64),   intent(inout) :: h(2) !< State.
   character(len=*), intent(in)    :: s    !< Text.
   integer(int32)                  :: i    !< Byte.

   call dg_word(h, len(s, kind=int32))
   do i = 1_int32, len(s, kind=int32)
      call dg_word(h, ichar(s(i:i), int32))
   enddo
   endsubroutine dg_text

   function dg_hex(h) result(s)
   !< A digest as 16 hexadecimal digits.
   integer(int64), intent(in) :: h(2) !< State.
   character(len=16)          :: s    !< Digits.

   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction dg_hex

   subroutine x_buffer(k, label)
   !< B's buffer of field k checked: a fixed buffer's every byte (NULs after the text included), a resizable one's text,
   !< by a 64-bit digest (`<label>: buffer`), and the text's length.
   integer(int32),   intent(in) :: k     !< Field.
   character(len=*), intent(in) :: label !< Label.
   integer(int64)               :: h(2)  !< Digest.
   integer(int32)               :: n     !< Text's length.

   h = [3421674724_int64, 2216829733_int64]
   if (k == F_PATH) then
      call dg_text(h, bres_path)
      n = len(bres_path, kind=int32)
   elseif (k == F_WRAP) then
      call dg_text(h, bres_wrap)
      n = len(bres_wrap, kind=int32)
   else
      call dg_text(h, bbuf(k)(1:fcap(k)))
      n = index(bbuf(k)(1:fcap(k)), achar(0), kind=int32) - 1_int32
      if (n < 0_int32) n = fcap(k)
   endif
   call expect(fl() // label // ': buffer', dg_hex(h))
   call expect(fl() // label // ': text length', n)
   endsubroutine x_buffer

   subroutine x_state(label, owned)
   !< B's edit state checked when the last item owns it (`<label>: state owned`): the cursor and the selection, then
   !< the whole state by a 64-bit digest (`<label>: state`): the flags, the text (unless read-only), its length, the text
   !< to revert to, the buffer's capacity (unless resizable), the scroll, the line count, the wrap width, the cursor's
   !< blink timer, the flags kept, the last move, stb's insert mode, rows per page, preferred x, and the undo records and
   !< bytes in use with the undo and redo points.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: owned !< B's state is the item's.
   integer(int64)               :: h(2)  !< Digest.
   integer(int32)               :: k     !< Counter.

   call expect(fl() // label // ': state owned', owned)
   if (.not. owned) return
   associate(st => ctx%input_text_state, u => ctx%input_text_state%undo)
   call expect(fl() // label // ': cursor, selection', [st%cursor, st%select_start, st%select_end])
   h = [3421674724_int64, 2216829733_int64]
   call dg_word(h, st%flags)
   call dg_word(h, st%text_len)
   if (iand(st%flags, int(ImGuiInputTextFlags_ReadOnly, int32)) == 0_int32 .and. st%text_len > 0_int32) &
      call dg_text(h, st%text(1:st%text_len))
   call dg_word(h, st%revert_len)
   if (st%revert_len > 0_int32) call dg_text(h, st%revert(1:st%revert_len))
   if (iand(st%flags, int(ImGuiInputTextFlags_CallbackResize, int32)) == 0_int32) call dg_word(h, st%buf_capacity)
   call dg_word(h, transfer(st%scroll(1), 0_int32))
   call dg_word(h, transfer(st%scroll(2), 0_int32))
   call dg_word(h, st%line_count)
   call dg_word(h, transfer(st%wrap_width, 0_int32))
   call dg_word(h, transfer(st%cursor_anim, 0_int32))
   call dg_word(h, merge(1_int32, 0_int32, st%cursor_follow))
   call dg_word(h, merge(1_int32, 0_int32, st%cursor_center_y))
   call dg_word(h, merge(1_int32, 0_int32, st%selected_all_mouse_lock))
   call dg_word(h, merge(1_int32, 0_int32, st%edited_before))
   call dg_word(h, merge(1_int32, 0_int32, st%edited_this_frame))
   call dg_word(h, merge(1_int32, 0_int32, st%validated_this_frame))
   call dg_word(h, merge(1_int32, 0_int32, st%want_reload_user_buf))
   call dg_word(h, st%last_move_dir)
   call dg_word(h, st%insert_mode)
   call dg_word(h, st%row_count_per_page)
   call dg_word(h, merge(1_int32, 0_int32, st%has_preferred_x))
   call dg_word(h, merge(1_int32, 0_int32, st%single_line))
   call dg_word(h, transfer(st%preferred_x, 0_int32))
   call dg_word(h, u%undo_point)
   call dg_word(h, u%redo_point)
   call dg_word(h, u%undo_char_point)
   call dg_word(h, u%redo_char_point)
   do k = 0_int32, TE_UNDO_STATE_COUNT - 1_int32
      if (k >= u%undo_point .and. k < u%redo_point) cycle
      call dg_word(h, u%rec_where(k))
      call dg_word(h, u%rec_insert(k))
      call dg_word(h, u%rec_delete(k))
      call dg_word(h, u%rec_storage(k))
   enddo
   do k = 0_int32, TE_UNDO_CHAR_COUNT - 1_int32
      if (k >= u%undo_char_point .and. k < u%redo_char_point) cycle
      call dg_word(h, ichar(u%chars(k + 1:k + 1), int32))
   enddo
   endassociate
   call expect(fl() // label // ': state', dg_hex(h))
   endsubroutine x_state
endmodule figure_test_ui_text_state

program figure_test_ui_text
!< figure_test_ui_text, the Fortran core's text fields, recorded: editing, behaviour and pictures.
!<
!< szaghi/figure#15 P20, P27 (K12): see figure_test_ui_text_state.
use figure_test_ui_text_state, only : run

implicit none

call run()
endprogram figure_test_ui_text
