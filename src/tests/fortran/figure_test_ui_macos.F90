!< figure_test_ui_macos_state, figure_test_ui_macos's UI, events and checks.
module figure_test_ui_macos_state
!< figure_test_ui_macos_state, figure_test_ui_macos's UI, events and checks.
!<
!< szaghi/figure#15 G3, Implementation B's macOS behaviours (`io%config_mac_osx_behaviors`, figure_ui_io, figure_ui_keys,
!< figure_ui_widgets_text, figure_ui_window) against Dear ImGui's `io.ConfigMacOSXBehaviors` (figure_ui_pop_harness:
!< the same UI on both sides, the frames' draw lists to the bit, the pictures at 0 pixels over threshold 2). The flag is
!< `defined(__APPLE__)` by default on both sides; it is a run-time field on both, set true here on both before the
!< first frame, so that the macOS behaviours are compared on any platform.
!<
!< The scripted keyboard sends the physical keys as the SDL3 backend sends them, a modifier and its left (or right)
!< key: Cmd (`ImGuiMod_Super`, `ImGuiKey_LeftSuper`), Ctrl (`ImGuiMod_Ctrl`, `ImGuiKey_LeftCtrl`), Alt, Shift; both
!< sides swap Cmd and Ctrl as the events arrive. In a single-line field: Alt+arrows (word moves, the macOS word end),
!< Cmd+arrows (line start and end), Cmd+C, Cmd+V, Cmd+X, Cmd+A, Cmd+Z, Cmd+Shift+Z, Ctrl+A (no select-all on macOS),
!< characters typed with Alt (typed), with Ctrl (typed: Ctrl is Super) and with Cmd+Alt (dropped on macOS, AltGr
!< elsewhere), Alt+Backspace and Cmd+Backspace, a double click selecting a word; in a multi-line field Cmd+Down (a
!< scroll), Cmd+Shift+Right, Alt+Shift+Left, Cmd+Home, Ctrl+Right, Enter. In a multi-selection list (FIGURE's glue):
!< a click, a Cmd+click (adds), a Shift+click, a Ctrl+click (a right click on macOS, its release after Ctrl's), a
!< Cmd+Shift+click. Shortcuts asked every frame with `RouteGlobal`: Ctrl+S (Cmd+S), Super+S (Ctrl+S), Ctrl+Alt+S
!< (Cmd+Alt+S, granted to a global route while a text field is active on macOS only: no AltGr there). In a scrolled
!< window: Shift+wheel (vertical on macOS: no axis swap), wheels on both axes.
!<
!< Compared on every frame, besides the harness's draw lists and pictures: every named key's down state, the
!< modifiers, each mouse button's down and clicked states, the three shortcuts, the fields' buffers byte by byte and
!< return values, the clipboards (Dear ImGui's, FIGURE's headless one, against B's), the list's selection, the windows'
!< scrolls on both axes.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, c_loc, c_null_char, &
                                        c_null_funptr, c_null_ptr, c_ptr, c_size_t, c_funptr, c_associated
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_c_native, only : fig_multi_select_begin, fig_multi_select_end, fig_multi_select_item
use figure_cimgui, only : im_vec2, igBeginChild_Str, igEndChild, igSelectable_Bool, igTextUnformatted, igIsKeyDown_Nil, &
                          igIsMouseDown_Nil, igIsMouseClicked_Bool, igShortcut_Nil, igGetClipboardText,               &
                          igSetClipboardText, igGetScrollX, igIsItemToggledSelection
use figure_cimgui_enums, only : ImGuiWindowFlags_NoMove, ImGuiWindowFlags_HorizontalScrollbar, ImGuiChildFlags_Borders, &
                                ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Super, ImGuiKey_LeftCtrl,       &
                                ImGuiKey_RightCtrl, ImGuiKey_LeftSuper, ImGuiKey_RightSuper, ImGuiKey_LeftAlt,         &
                                ImGuiKey_LeftShift, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_UpArrow,        &
                                ImGuiKey_DownArrow, ImGuiKey_Home, ImGuiKey_Backspace, ImGuiKey_Enter, ImGuiKey_A,    &
                                ImGuiKey_C, ImGuiKey_S, ImGuiKey_V, ImGuiKey_X, ImGuiKey_Z,                           &
                                ImGuiKey_NamedKey_BEGIN, ImGuiKey_NamedKey_END, ImGuiInputFlags_RouteGlobal
use figure_ui_context, only : ui_is_item_toggled_selection
use figure_ui_io, only : io_add_key, io_add_char, io_key_index
use figure_ui_keys, only : ui_shortcut
use figure_ui_layout, only : ui_get_scroll_x
use figure_ui_multiselect, only : ui_fig_multi_select_begin, ui_fig_multi_select_end, ui_fig_multi_select_item
use figure_ui_widgets, only : ui_text
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_widgets_text, only : ui_input_text, ui_input_text_multiline
use figure_ui_window, only : ui_begin_child, ui_end_child
use figure_ui_pop_harness

implicit none
private
public :: run

interface
   subroutine ImGuiIO_AddKeyEvent(self, key, down) bind(C, name='ImGuiIO_AddKeyEvent')
   !< ImGuiIO::AddKeyEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   endsubroutine ImGuiIO_AddKeyEvent

   subroutine ImGuiIO_AddInputCharacter(self, c) bind(C, name='ImGuiIO_AddInputCharacter')
   !< ImGuiIO::AddInputCharacter, imgui.h.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< C `ImGuiIO*`.
   integer(c_int), value :: c    !< C `unsigned int`.
   endsubroutine ImGuiIO_AddInputCharacter

   function igInputText(label, buf, buf_size, flags, callback, user_data) result(res) bind(C, name='igInputText')
   !< ImGui::InputText, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< C `const char*`.
   type(c_ptr),            value      :: buf       !< C `char*`.
   integer(c_size_t),      value      :: buf_size  !< C `size_t`.
   integer(c_int),         value      :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value      :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value      :: user_data !< C `void*`.
   logical(c_bool)                    :: res       !< C `bool`.
   endfunction igInputText

   function igInputTextMultiline(label, buf, buf_size, size, flags, callback, user_data) result(res) &
      bind(C, name='igInputTextMultiline')
   !< ImGui::InputTextMultiline, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t, im_vec2
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< C `const char*`.
   type(c_ptr),            value      :: buf       !< C `char*`.
   integer(c_size_t),      value      :: buf_size  !< C `size_t`.
   type(im_vec2),          value      :: size      !< C `ImVec2`.
   integer(c_int),         value      :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value      :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value      :: user_data !< C `void*`.
   logical(c_bool)                    :: res       !< C `bool`.
   endfunction igInputTextMultiline
endinterface

integer(int32), parameter :: NF = 172_int32      !< Frames.
integer(int32), parameter :: NI = 6_int32        !< The list's items.
integer(int32), parameter :: NLINE = 64_int32    !< The single-line field's capacity.
integer(int32), parameter :: NLINES = 256_int32  !< The multi-line field's capacity.
integer(int32), parameter :: OI_MACOSX = 92_int32 !< ImGuiIO::ConfigMacOSXBehaviors' offset (1.93, x86-64).
integer(int32), parameter :: IO_SIZE = 3080_int32 !< sizeof(ImGuiIO).
integer(int32), parameter :: CMD = 1_int32, CTL = 2_int32, ALT = 4_int32, SHF = 8_int32 !< The physical modifiers.
integer(int32), parameter :: RIGHT_KEYS = 16_int32 !< The right Cmd and Ctrl keys instead of the left ones.
character(len=*), parameter :: LINE0 = 'alpha beta gamma delta' !< The single-line field's text.
character(len=*), parameter :: LINES0 = 'first line here' // achar(10) // 'second line' // achar(10) // &
                                        'third line of text' !< The multi-line field's text.
character(kind=c_char), target :: line_g(NLINE)   !< Dear ImGui's single-line buffer.
character(len=NLINE)           :: line_b          !< B's.
character(kind=c_char), target :: lines_g(NLINES) !< Dear ImGui's multi-line buffer.
character(len=NLINES)          :: lines_b         !< B's.
character(len=:), allocatable  :: bclip           !< B's clipboard.
logical(c_bool)                :: sel_d(NI) = .false., sel_b(NI) = .false. !< The list's selection (Dear, B).
integer(int32)                 :: nswap = 0_int32  !< Frames with Ctrl down from Cmd's events (both agreeing).
integer(int32)                 :: nsuper = 0_int32 !< Frames with Super down from Ctrl's events.
integer(int32)                 :: nright = 0_int32 !< Frames with the right button down (Ctrl+click).
integer(int32)                 :: nleft = 0_int32  !< Frames with the left button down.
integer(int32)                 :: nshort(3) = 0_int32 !< Shortcuts fired: Ctrl+S, Super+S, Ctrl+Alt+S.
integer(int32)                 :: nchanged = 0_int32 !< Fields returning true.
integer(int32)                 :: nclip = 0_int32  !< Clipboard changes.
integer(int32)                 :: nscroll(2) = 0_int32 !< Frames the scrolled window moved (x, y).
integer(int32)                 :: nkeys = 0_int32  !< Key states compared.
integer(int32)                 :: ntoggled = 0_int32 !< Items toggling their selection.
real(c_float)                  :: last_scroll(2) = 0.0_c_float !< The scrolled window's scroll, last frame.
character(len=NLINES)          :: last_clip = ''   !< The clipboard, last frame.
character(len=NLINE)           :: copied(4) = ''   !< The clipboard at frames 21, 46, 78, 96.

contains
   subroutine run()
   !< The test.
   logical :: ok !< Passed.

   line_g = c_null_char
   line_g(1:len(LINE0)) = transfer(LINE0, line_g(1:len(LINE0)))
   line_b = LINE0 // c_null_char
   lines_g = c_null_char
   lines_g(1:len(LINES0)) = transfer(LINES0, lines_g(1:len(LINES0)))
   lines_b = LINES0 // c_null_char
   allocate(character(len=0) :: bclip)
   call h_run('figure_test_ui_macos', NF, inject, script)
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_macos: key states compared ', nkeys, &
      ', frames with Ctrl from Cmd ', nswap, ', with Super from Ctrl ', nsuper, ', with the right button (Ctrl+click) ', &
      nright, ', the left ', nleft
   write(output_unit, '(A,3(1X,I0),A,I0,A,I0,A,I0)') 'figure_test_ui_macos: shortcuts Ctrl+S, Super+S, Ctrl+Alt+S', &
      nshort, ', fields changed ', nchanged, ', clipboard changes ', nclip, ', items toggled ', ntoggled
   write(output_unit, '(A,2(1X,I0))') 'figure_test_ui_macos: frames scrolled (x, y)', nscroll
   write(output_unit, '(9A)') 'figure_test_ui_macos: copied "', trim(copied(1)), '" "', trim(copied(2)), '" "', &
      trim(copied(3)), '" "', trim(copied(4)), '"'
   write(output_unit, '(3A)') 'figure_test_ui_macos: line "', line_b(1:index(line_b, c_null_char) - 1), '"'
   write(output_unit, '(A,6L1)') 'figure_test_ui_macos: selection ', logical(sel_b)
   ! the macOS meanings, checked on B (Dear ImGui agreeing frame by frame): Cmd+C copied the word Alt+Shift+Right
   ! selected up to its end (macOS' word end: no blank after it) and the word a double click selected, Cmd+Shift+Right
   ! selected to the line's end, Ctrl+click was a right click, Cmd+S fired Ctrl+S, Ctrl+S Super+S
   ok = h_summary_line(NF) .and. nkeys > 0_int32 .and. nswap > 20_int32 .and. nsuper > 4_int32 .and.            &
        nright > 0_int32 .and. all(nshort > 0_int32) .and. nchanged > 5_int32 .and. nclip >= 3_int32 .and.     &
        nscroll(1) > 0_int32 .and. nscroll(2) > 0_int32 .and. ntoggled > 0_int32 .and. copied(1) == 'gamma' .and. &
        copied(3) == 'gamma' .and. len_trim(copied(4)) > 0
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine key(k, down)
   !< A key or modifier event to both.
   integer(int32), intent(in) :: k    !< `ImGuiKey` or `ImGuiMod_*`.
   logical,        intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(io_ptr, int(k, c_int), logical(down, c_bool))
   call io_add_key(ctx%io, k, down)
   endsubroutine key

   subroutine chr(c)
   !< A character typed, to both.
   character(len=1), intent(in) :: c !< Character.

   call ImGuiIO_AddInputCharacter(io_ptr, int(iachar(c), c_int))
   call io_add_char(ctx%io, int(iachar(c), int32))
   endsubroutine chr

   subroutine mods(m, down)
   !< The physical modifiers of a mask pressed or released, each as SDL3's backend sends it: the modifier, then its key.
   integer(int32), intent(in) :: m    !< `CMD`, `CTL`, `ALT`, `SHF` mask (`RIGHT_KEYS`: the right Cmd and Ctrl keys).
   logical,        intent(in) :: down !< Pressed.
   logical                    :: r    !< The right keys.

   r = iand(m, RIGHT_KEYS) /= 0_int32
   if (iand(m, CMD) /= 0_int32) then
      call key(int(ImGuiMod_Super, int32), down)
      call key(int(merge(ImGuiKey_RightSuper, ImGuiKey_LeftSuper, r), int32), down)
   endif
   if (iand(m, CTL) /= 0_int32) then
      call key(int(ImGuiMod_Ctrl, int32), down)
      call key(int(merge(ImGuiKey_RightCtrl, ImGuiKey_LeftCtrl, r), int32), down)
   endif
   if (iand(m, ALT) /= 0_int32) then
      call key(int(ImGuiMod_Alt, int32), down)
      call key(int(ImGuiKey_LeftAlt, int32), down)
   endif
   if (iand(m, SHF) /= 0_int32) then
      call key(int(ImGuiMod_Shift, int32), down)
      call key(int(ImGuiKey_LeftShift, int32), down)
   endif
   endsubroutine mods

   subroutine combo(f, f0, m, k)
   !< The modifiers `m` and key `k` pressed at frame `f0`, released the next.
   integer(int32), intent(in) :: f  !< Frame.
   integer(int32), intent(in) :: f0 !< Press frame.
   integer(int32), intent(in) :: m  !< Modifiers.
   integer(int32), intent(in) :: k  !< Key.

   if (f == f0) then
      call mods(m, .true.)
      call key(k, .true.)
   endif
   if (f == f0 + 1_int32) then
      call key(k, .false.)
      call mods(m, .false.)
   endif
   endsubroutine combo

   subroutine typed(f, f0, m, c)
   !< Character `c` typed at frame `f0` with the modifiers `m` held (the key and the character in one frame).
   integer(int32),   intent(in) :: f  !< Frame.
   integer(int32),   intent(in) :: f0 !< Frame.
   integer(int32),   intent(in) :: m  !< Modifiers.
   character(len=1), intent(in) :: c  !< Character (a lowercase letter).

   if (f == f0) then
      call mods(m, .true.)
      call key(int(ImGuiKey_A, int32) + iachar(c) - iachar('a'), .true.)
      call chr(c)
   endif
   if (f == f0 + 1_int32) then
      call key(int(ImGuiKey_A, int32) + iachar(c) - iachar('a'), .false.)
      call mods(m, .false.)
   endif
   endsubroutine typed

   subroutine click(f, f0, label, m, fx, fy, late_mods)
   !< A click on a recorded item at frame `f0` (aimed and the modifiers `m` pressed the frame before); with
   !< `late_mods` the modifiers are released before the button.
   integer(int32),   intent(in)           :: f         !< Frame.
   integer(int32),   intent(in)           :: f0        !< Press frame.
   character(len=*), intent(in)           :: label     !< Item.
   integer(int32),   intent(in)           :: m         !< Modifiers.
   real(c_float),    intent(in), optional :: fx        !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy        !< Fraction of the height (default 0.5).
   logical,          intent(in), optional :: late_mods !< The modifiers released before the button.
   logical                                :: early     !< Modifiers released first.

   early = .false.
   if (present(late_mods)) early = late_mods
   if (f == f0 - 1_int32) then
      call h_aim(label, fx=fx, fy=fy)
      call mods(m, .true.)
   endif
   if (f == f0) call h_btn(0_int32, .true.)
   if (early .and. f == f0 + 1_int32) call mods(m, .false.)
   if (f == f0 + 2_int32) call h_btn(0_int32, .false.)
   if (.not. early .and. f == f0 + 3_int32) call mods(m, .false.)
   endsubroutine click

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.
   integer(c_int8_t), pointer :: raw(:) !< Dear ImGui's IO bytes.
   real(c_float)              :: r(4)   !< A rect.

   if (f == 1_int32) then
      ! macOS' behaviours on both sides; the clipboards: FIGURE's headless one (Dear ImGui's) and B's own
      call c_f_pointer(io_ptr, raw, [IO_SIZE])
      raw(OI_MACOSX + 1_int32) = 1_c_int8_t
      ctx%io%config_mac_osx_behaviors = .true.
      ctx%get_clipboard_text => b_get_clipboard
      ctx%set_clipboard_text => b_set_clipboard
      call igSetClipboardText(c_null_char)
   endif
   ! the single-line field
   call click(f, 6_int32, 'Line', 0_int32, fx=0.6_c_float)                    ! in the frame, after the text
   call combo(f, 10_int32, ALT, int(ImGuiKey_LeftArrow, int32))               ! a word left
   call combo(f, 13_int32, ALT, int(ImGuiKey_LeftArrow, int32))               ! another
   call combo(f, 16_int32, ior(ALT, SHF), int(ImGuiKey_RightArrow, int32))    ! select to the word's end (macOS)
   call combo(f, 19_int32, CMD, int(ImGuiKey_C, int32))                       ! copy
   call combo(f, 22_int32, CMD, int(ImGuiKey_RightArrow, int32))              ! the line's end
   call combo(f, 25_int32, CMD, int(ImGuiKey_V, int32))                       ! paste
   call combo(f, 28_int32, ior(CMD, RIGHT_KEYS), int(ImGuiKey_LeftArrow, int32)) ! the line's start (right Cmd key)
   call combo(f, 31_int32, CTL, int(ImGuiKey_A, int32))                       ! Ctrl+A: Super+A, nothing
   call combo(f, 34_int32, CMD, int(ImGuiKey_A, int32))                       ! select all
   call combo(f, 37_int32, CMD, int(ImGuiKey_X, int32))                       ! cut
   call combo(f, 40_int32, CMD, int(ImGuiKey_Z, int32))                       ! undo
   call typed(f, 43_int32, ALT, 'z')                                          ! typed (Alt alone)
   call combo(f, 45_int32, CMD, int(ImGuiKey_C, int32))                       ! copy (no selection: the text)
   call typed(f, 48_int32, ior(CTL, RIGHT_KEYS), 'q')                         ! typed (Ctrl is Super)
   call typed(f, 51_int32, ior(CMD, ALT), 'w')                                ! dropped on macOS (no AltGr)
   call combo(f, 54_int32, ALT, int(ImGuiKey_Backspace, int32))               ! a word deleted
   call combo(f, 57_int32, ior(CMD, ALT), int(ImGuiKey_S, int32))             ! Ctrl+Alt+S, a global route
   call combo(f, 59_int32, ALT, int(ImGuiKey_LeftArrow, int32))               ! a word left
   call combo(f, 61_int32, CMD, int(ImGuiKey_Backspace, int32))               ! to the line's start deleted
   call combo(f, 63_int32, ior(CMD, SHF), int(ImGuiKey_Z, int32))             ! redo
   call combo(f, 66_int32, 0_int32, int(ImGuiKey_Enter, int32))               ! validated
   ! a double click on a word, copied
   if (f == 69_int32) call h_aim('Line', dx=20.0_c_float)
   if (f == 70_int32 .or. f == 72_int32) call h_btn(0_int32, .true.)
   if (f == 71_int32 .or. f == 73_int32) call h_btn(0_int32, .false.)
   call combo(f, 76_int32, CMD, int(ImGuiKey_C, int32))
   call combo(f, 79_int32, 0_int32, int(ImGuiKey_Enter, int32))
   ! the multi-line field
   call click(f, 83_int32, 'Lines', 0_int32, fx=0.1_c_float, fy=0.2_c_float)
   call combo(f, 87_int32, CMD, int(ImGuiKey_DownArrow, int32))               ! Cmd+Down: a scroll
   call combo(f, 90_int32, ior(CMD, SHF), int(ImGuiKey_RightArrow, int32))    ! select to the line's end
   call combo(f, 93_int32, CMD, int(ImGuiKey_C, int32))                       ! copy
   call combo(f, 97_int32, ALT, int(ImGuiKey_RightArrow, int32))              ! a word right
   call combo(f, 100_int32, ior(ALT, SHF), int(ImGuiKey_LeftArrow, int32))    ! select a word left
   call combo(f, 103_int32, CMD, int(ImGuiKey_UpArrow, int32))                ! Cmd+Up: a scroll
   call combo(f, 106_int32, CMD, int(ImGuiKey_Home, int32))                   ! the text's start
   call combo(f, 109_int32, CTL, int(ImGuiKey_RightArrow, int32))             ! Ctrl (Super)+Right: one right
   call combo(f, 112_int32, 0_int32, int(ImGuiKey_Enter, int32))              ! a new line
   ! the list (a click elsewhere ends the edit)
   call click(f, 117_int32, 'item 2', 0_int32)
   call click(f, 123_int32, 'item 4', CMD)                                    ! adds
   call click(f, 129_int32, 'item 6', SHF)                                    ! a range
   call click(f, 135_int32, 'item 1', CTL, late_mods=.true.)                  ! a right click, Ctrl up first
   call click(f, 141_int32, 'item 3', ior(CMD, SHF))
   ! shortcuts, no field active
   call combo(f, 147_int32, CMD, int(ImGuiKey_S, int32))                      ! Ctrl+S
   call combo(f, 150_int32, CTL, int(ImGuiKey_S, int32))                      ! Super+S
   ! the scrolled window: Shift+wheel, then both wheels
   if (f == 154_int32) then
      r = h_rect('Scroll')
      call h_pos(r(1) + 60.0_c_float, r(2) + 60.0_c_float)
   endif
   if (f == 155_int32) call mods(SHF, .true.)
   if (f == 156_int32) call h_wheel(0.0_c_float, -1.0_c_float)
   if (f == 158_int32) call mods(SHF, .false.)
   if (f == 161_int32) call h_wheel(-1.0_c_float, 0.0_c_float)
   if (f == 165_int32) call h_wheel(0.0_c_float, -1.0_c_float)
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides, and the frame's checks.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.
   integer(int32)             :: i      !< Counter.

   call io_cmp()
   call h_both_window('Mac', 10.0_c_float, 10.0_c_float, 380.0_c_float, 420.0_c_float, vg, vb, ImGuiWindowFlags_NoMove)
   if (vb) then
      call shortcuts()
      call fields()
      call child_begin('list', 140.0_c_float)
      call list()
      call child_end()
   endif
   call h_both_end()
   call h_both_window('Scroll', 400.0_c_float, 10.0_c_float, 380.0_c_float, 200.0_c_float, vg, vb, &
                      ior(ImGuiWindowFlags_NoMove, ImGuiWindowFlags_HorizontalScrollbar))
   if (vb) then
      call h_window_cmp('Scroll')
      call h_check_f('Scroll scroll x', igGetScrollX(), ui_get_scroll_x(ctx))
      if (ui_get_scroll_x(ctx) /= last_scroll(1)) nscroll(1) = nscroll(1) + 1_int32
      if (ctx%windows(ctx%current_window)%scroll(2) /= last_scroll(2)) nscroll(2) = nscroll(2) + 1_int32
      last_scroll = [ui_get_scroll_x(ctx), ctx%windows(ctx%current_window)%scroll(2)]
      do i = 1_int32, 30_int32
         call both_text('row ' // itoa(i) // ': a line of text long enough to scroll the window sideways, ' // &
                        'with more words after the window''s right border')
      enddo
   endif
   call h_both_end()
   call clip_cmp(f)
   endsubroutine script

   subroutine fields()
   !< The two fields on both sides, compared.
   logical :: pg, pb !< Results.

   pg = logical(igInputText('Line' // c_null_char, c_loc(line_g), int(NLINE, c_size_t), 0_c_int, c_null_funptr, &
                            c_null_ptr))
   pb = ui_input_text(ctx, 'Line', line_b)
   call h_pressed('Line', pg, pb)
   call h_status('Line')
   if (pb) nchanged = nchanged + 1_int32
   call buf_cmp('Line', line_g, line_b)
   pg = logical(igInputTextMultiline('Lines' // c_null_char, c_loc(lines_g), int(NLINES, c_size_t), &
                                     im_vec2(340.0_c_float, 70.0_c_float), 0_c_int, c_null_funptr, c_null_ptr))
   pb = ui_input_text_multiline(ctx, 'Lines', lines_b, 340.0_c_float, 70.0_c_float)
   call h_pressed('Lines', pg, pb)
   call h_status('Lines')
   if (pb) nchanged = nchanged + 1_int32
   call buf_cmp('Lines', lines_g, lines_b)
   endsubroutine fields

   subroutine list()
   !< The multi-selection list through FIGURE's glue on both sides, compared.
   integer(c_int) :: srcd, sd, nd !< Range source, status, count (Dear).
   integer(int32) :: srcb, sb, nb !< ... (B).
   integer(int32) :: i            !< Item.
   logical        :: pg, pb       !< Results.

   sd = fig_multi_select_begin(0_c_int, sel_d, int(NI, c_int), srcd)
   sb = ui_fig_multi_select_begin(ctx, 0_int32, sel_b, NI, srcb)
   call h_check_i('list begin status', int(sd, int32), sb)
   call h_check_i('list range source', int(srcd, int32), srcb)
   do i = 1_int32, NI
      sd = fig_multi_select_item(int(i - 1_int32, c_int), nd)
      sb = ui_fig_multi_select_item(ctx, i - 1_int32, nb)
      call h_check_i('list item status', int(sd, int32), sb)
      pg = logical(igSelectable_Bool('item ' // itoa(i) // c_null_char, sel_d(i), 0_c_int, &
                                     im_vec2(0.0_c_float, 0.0_c_float)))
      pb = ui_selectable(ctx, 'item ' // itoa(i), logical(sel_b(i)))
      call h_pressed('item ' // itoa(i), pg, pb)
      call h_status('item ' // itoa(i))
      pg = logical(igIsItemToggledSelection())
      pb = ui_is_item_toggled_selection(ctx)
      call h_check_l('item ' // itoa(i) // ' IsItemToggledSelection', pg, pb)
      if (pb) ntoggled = ntoggled + 1_int32
   enddo
   call fig_multi_select_end(sel_d, int(NI, c_int))
   call ui_fig_multi_select_end(ctx, sel_b, NI)
   do i = 1_int32, NI
      call h_check_l('item ' // itoa(i) // ' selected', logical(sel_d(i)), logical(sel_b(i)))
   enddo
   endsubroutine list

   subroutine child_begin(id, height)
   !< A bordered child on both sides, compared.
   character(len=*), intent(in) :: id     !< Child.
   real(c_float),    intent(in) :: height !< Height.
   logical                      :: vg, vb !< Results.

   vg = logical(igBeginChild_Str(id // c_null_char, im_vec2(0.0_c_float, height), ImGuiChildFlags_Borders, 0_c_int))
   vb = ui_begin_child(ctx, id, 0.0_c_float, height, ImGuiChildFlags_Borders)
   call h_check_l('BeginChild(' // id // ')', vg, vb)
   call h_window_cmp(id)
   endsubroutine child_begin

   subroutine child_end()
   !< `EndChild` on both sides.

   call igEndChild()
   call ui_end_child(ctx)
   endsubroutine child_end

   subroutine both_text(text)
   !< `TextUnformatted(text)` on both sides.
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   endsubroutine both_text

   ! checks

   subroutine io_cmp()
   !< Every named key's down state, the modifiers and the mouse buttons, Dear ImGui's against B's.
   integer(int32) :: k  !< Key, button.
   logical        :: g  !< Dear ImGui's state.

   do k = int(ImGuiKey_NamedKey_BEGIN, int32), int(ImGuiKey_NamedKey_END, int32) - 1_int32
      g = logical(igIsKeyDown_Nil(int(k, c_int)))
      if (g .neqv. ctx%io%key_down(io_key_index(k))) call h_fail('frame ' // itoa(frame_now) // ': key ' // itoa(k) // &
                                                                ' down differs (Dear ' // merge('T', 'F', g) // ')')
      nkeys = nkeys + 1_int32
   enddo
   call h_check_l('Ctrl', logical(igIsKeyDown_Nil(ImGuiMod_Ctrl)), ctx%io%key_ctrl)
   call h_check_l('Shift', logical(igIsKeyDown_Nil(ImGuiMod_Shift)), ctx%io%key_shift)
   call h_check_l('Alt', logical(igIsKeyDown_Nil(ImGuiMod_Alt)), ctx%io%key_alt)
   call h_check_l('Super', logical(igIsKeyDown_Nil(ImGuiMod_Super)), ctx%io%key_super)
   if (ctx%io%key_ctrl .and. ctx%io%key_down(io_key_index(int(ImGuiKey_LeftCtrl, int32)))) nswap = nswap + 1_int32
   if (ctx%io%key_ctrl .and. ctx%io%key_down(io_key_index(int(ImGuiKey_RightCtrl, int32)))) nswap = nswap + 1_int32
   if (ctx%io%key_super) nsuper = nsuper + 1_int32
   do k = 0_int32, 4_int32
      call h_check_l('mouse ' // itoa(k) // ' down', logical(igIsMouseDown_Nil(int(k, c_int))), ctx%io%mouse_down(k))
      call h_check_l('mouse ' // itoa(k) // ' clicked', logical(igIsMouseClicked_Bool(int(k, c_int), .false._c_bool)), &
                     ctx%io%mouse_clicked(k))
   enddo
   if (ctx%io%mouse_down(1)) nright = nright + 1_int32
   if (ctx%io%mouse_down(0)) nleft = nleft + 1_int32
   endsubroutine io_cmp

   subroutine shortcuts()
   !< Three chords asked with a global route on both sides, compared.
   integer(int32), parameter :: CHORD(3) = [ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_S, int32)),            &
                                            ior(int(ImGuiMod_Super, int32), int(ImGuiKey_S, int32)),           &
                                            ior(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiMod_Alt, int32)),      &
                                                int(ImGuiKey_S, int32))] !< Ctrl+S, Super+S, Ctrl+Alt+S.
   integer(int32) :: i      !< Chord.
   logical        :: pg, pb !< Results.

   do i = 1_int32, 3_int32
      pg = logical(igShortcut_Nil(int(CHORD(i), c_int), ImGuiInputFlags_RouteGlobal))
      pb = ui_shortcut(ctx, CHORD(i), int(ImGuiInputFlags_RouteGlobal, int32))
      call h_check_l('shortcut ' // itoa(i), pg, pb)
      if (pb) nshort(i) = nshort(i) + 1_int32
   enddo
   endsubroutine shortcuts

   subroutine buf_cmp(label, g, b)
   !< A field's buffers, Dear ImGui's and B's, to their first NUL.
   character(len=*),       intent(in) :: label !< Field.
   character(kind=c_char), intent(in) :: g(:)  !< Dear ImGui's.
   character(len=*),       intent(in) :: b     !< B's.
   integer(int32)                     :: n, i  !< Length, counter.

   n = index(b, c_null_char) - 1_int32
   if (n < 0_int32) n = len(b, kind=int32)
   do i = 1_int32, n
      if (g(i) /= b(i:i)) exit
   enddo
   if (i <= n .or. g(min(n + 1_int32, size(g, kind=int32))) /= c_null_char) &
      call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': the buffers differ, B "' // b(1:n) // '"')
   endsubroutine buf_cmp

   subroutine clip_cmp(f)
   !< The clipboards, Dear ImGui's (FIGURE's headless one) and B's.
   integer(int32), intent(in) :: f    !< Frame.
   character(len=NLINES)      :: g    !< Dear ImGui's.
   character(kind=c_char), pointer :: p(:) !< Its characters.
   type(c_ptr)                :: cp   !< Its C string.
   integer(int32)             :: i    !< Counter.

   g = ''
   cp = igGetClipboardText()
   if (c_associated(cp)) then
      call c_f_pointer(cp, p, [NLINES])
      do i = 1_int32, NLINES
         if (p(i) == c_null_char) exit
         g(i:i) = p(i)
      enddo
   endif
   if (g /= bclip) call h_fail('frame ' // itoa(f) // ': the clipboards differ, Dear "' // trim(g) // '", B "' // &
                               bclip // '"')
   if (g /= last_clip) nclip = nclip + 1_int32
   last_clip = g
   if (f == 21_int32) copied(1) = g
   if (f == 46_int32) copied(2) = g
   if (f == 78_int32) copied(3) = g
   if (f == 96_int32) copied(4) = g
   endsubroutine clip_cmp

   ! B's clipboard

   subroutine b_get_clipboard(text, has_text)
   !< B's `get_clipboard_text`: its own clipboard.
   character(len=:), allocatable, intent(out) :: text     !< Text.
   logical,                       intent(out) :: has_text !< A text.

   text = bclip
   has_text = .true.
   endsubroutine b_get_clipboard

   subroutine b_set_clipboard(text)
   !< B's `set_clipboard_text`: its own clipboard set.
   character(len=*), intent(in) :: text !< Text.

   bclip = text
   endsubroutine b_set_clipboard
endmodule figure_test_ui_macos_state

program figure_test_ui_macos
!< figure_test_ui_macos, the Fortran core's macOS behaviours against Dear ImGui's (io.ConfigMacOSXBehaviors set on
!< both): Cmd and Ctrl swapped, Alt's word moves, Cmd's line ends and shortcuts, Ctrl+click as a right click.
!<
!< szaghi/figure#15 G3: see figure_test_ui_macos_state.
use figure_test_ui_macos_state, only : run

implicit none

call run()
endprogram figure_test_ui_macos
