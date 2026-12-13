!< figure_ui_io, the input state and its event queue, as Dear ImGui's IO: events queued, trickled into a new frame.
module figure_ui_io
!< figure_ui_io, the input state and its event queue, as Dear ImGui's IO: events queued, trickled into a new frame.
!<
!< szaghi/figure#15 P17, Implementation B of the core. Dear ImGui 1.93 takes its input as events queued by the backend
!< (`ImGuiIO::AddMousePosEvent`, `AddMouseButtonEvent`, `AddMouseWheelEvent`, `AddKeyEvent`, `AddInputCharacter`,
!< `AddInputCharactersUTF8`, `AddFocusEvent`) and turns them into the frame's state at `NewFrame` (imgui.cpp:
!< `UpdateInputEvents`, `UpdateKeyboardInputs`, `UpdateMouseInputs`); `EndFrame` clears what lasts one frame. An
!< `io_state` is that IO, the events taken in the same form (an SDL3 translation is a later step: the window loop is
!< native today):
!<
!< - the events, `io_add_mouse_pos`, `io_add_mouse_button`, `io_add_mouse_wheel`, `io_add_mouse_source`, `io_add_key`,
!<   `io_add_key_analog`, `io_add_char`, `io_add_chars_utf8`, `io_add_focus`, are queued with Dear ImGui's filters: a
!<   position floored and dropped when it equals the latest one (queued, or the state's), a button or a key dropped
!<   when it does not change the latest state, a zero wheel dropped, a NUL character dropped; a modifier key
!<   (`ImGuiMod_Ctrl`, ...) is kept in its reserved key (`ImGuiKey_ReservedForModCtrl`, ...); keys are Dear ImGui's
!<   `ImGuiKey` values (figure_cimgui_enums);
!< - `io_new_frame(io, dt, want_text_input)` adds `dt` to the time and processes the queue with the trickle rule
!<   (`ConfigInputTrickleEventQueue`, true by default): it stops at the first event that would lose another one in the
!<   same frame (a second change of the same button or key, a move after a button change, a wheel after a move or a
!<   button, a character after the mouse; with `want_text_input`, the frame after a text field asked for text, keys
!<   and characters interleaved as `UpdateInputEvents` interleaves them), the rest waiting for the next frame; then it
!<   derives the frame's state as `UpdateKeyboardInputs` and `UpdateMouseInputs` do: the mouse buttons and the wheel
!<   as alias keys, the modifiers (`key_ctrl`, ..., `key_mods`), each key's down duration, the mouse delta, clicked,
!<   released, the click count (a click within `mouse_double_click_time` and `mouse_double_click_max_dist` of the
!<   previous one counts up), double-clicked, the down durations and the drag distances;
!< - `io_end_frame(io)` keeps the position for the next delta, clears the wheel, the characters and the focus loss, as
!<   `EndFrame` does;
!< - `io_get_mouse_drag_delta(io, button, lock_threshold)` and `io_reset_mouse_drag_delta(io, button)`:
!<   `GetMouseDragDelta` (the travel since the click while the button is down or on its release frame, once the drag
!<   passed the threshold) and `ResetMouseDragDelta` (the click position moved to the pointer).
!<
!< Arithmetic in `real(c_float)` as Dear ImGui's (the durations add the frame's `dt` in single precision) and the time
!< in `real(real64)`, as `g.Time`: the state equals Dear ImGui's bit for bit given the same events and `dt`. The
!< characters are Dear ImGui's `ImWchar` of FIGURE's build, 16 bits: a code point above U+FFFF becomes U+FFFD.
!<
!< macOS's behaviours (`config_mac_osx_behaviors`, `io.ConfigMacOSXBehaviors`: true when built for Apple, `__APPLE__`,
!< as Dear ImGui's default, false elsewhere; a run-time field, as Dear ImGui's): a key event swaps Cmd (Super) and
!< Ctrl as it arrives (`ImGuiMod_Super` and `ImGuiMod_Ctrl`, the left and right keys of each), so that Ctrl means the
!< platform's shortcut key everywhere after the queue; a left press while Super (the physical Ctrl) is down becomes a
!< right press, released as a right one (`MouseCtrlLeftAsRightClick`); a chord with Ctrl types no character, Alt or
!< not; shift and the vertical wheel scroll vertically (`mouse_wheel_request_axis_swap` false: the system swaps).
!< Not here: gamepads (their keys are cleared every frame, as without `ImGuiBackendFlags_HasGamepad`),
!< multi-viewports, `WantSetMousePos`.
!<
!< The queue and the characters are arrays grown by doubling and never shrunk: no allocation per event or frame once
!< they have grown to the busiest frame.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_cimgui_enums, only : ImGuiKey_LeftCtrl, ImGuiKey_RightCtrl, ImGuiKey_LeftSuper, ImGuiKey_RightSuper, &
                                ImGuiKey_None, ImGuiKey_NamedKey_BEGIN, ImGuiKey_NamedKey_END, ImGuiKey_NamedKey_COUNT, &
                                ImGuiKey_MouseLeft, ImGuiKey_MouseWheelX, ImGuiKey_MouseWheelY,                       &
                                ImGuiKey_GamepadStart, ImGuiKey_GamepadRStickDown, ImGuiKey_ReservedForModCtrl,       &
                                ImGuiKey_ReservedForModShift, ImGuiKey_ReservedForModAlt, ImGuiKey_ReservedForModSuper, &
                                ImGuiKey_0, ImGuiKey_9, ImGuiKey_A, ImGuiKey_Z, ImGuiKey_Keypad0, ImGuiKey_Keypad9,   &
                                ImGuiKey_Tab, ImGuiKey_Space, ImGuiKey_Apostrophe, ImGuiKey_Comma, ImGuiKey_Minus,    &
                                ImGuiKey_Period, ImGuiKey_Slash, ImGuiKey_Semicolon, ImGuiKey_Equal,                  &
                                ImGuiKey_LeftBracket, ImGuiKey_RightBracket, ImGuiKey_GraveAccent,                    &
                                ImGuiKey_KeypadDecimal, ImGuiKey_KeypadDivide, ImGuiKey_KeypadMultiply,               &
                                ImGuiKey_KeypadSubtract, ImGuiKey_KeypadAdd, ImGuiKey_KeypadEqual,                    &
                                ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Super, ImGuiMod_Mask_

implicit none
private
public :: io_state, io_key_routing
public :: io_keys_new_frame, io_keys_route
public :: io_add_mouse_pos, io_add_mouse_button, io_add_mouse_wheel, io_add_mouse_source, io_add_key, io_add_key_analog
public :: io_add_char, io_add_chars_utf8, io_add_focus, io_clear_events, io_clear_input_keys, io_clear_input_mouse
public :: io_new_frame, io_end_frame, io_key_index, io_mouse_pos_valid, io_utf8_decode
public :: io_get_mouse_drag_delta, io_reset_mouse_drag_delta
public :: IO_MOUSE_BUTTONS, IO_KEYS, IO_MOUSE_SOURCE_MOUSE, IO_MOUSE_SOURCE_TOUCH, IO_MOUSE_SOURCE_PEN
public :: IO_CODEPOINT_MAX, IO_CODEPOINT_INVALID

integer(int32), parameter :: IO_MOUSE_BUTTONS = 5_int32              !< ImGuiMouseButton_COUNT.
integer(int32), parameter :: IO_KEYS = int(ImGuiKey_NamedKey_COUNT, int32) !< Named keys (ImGuiKey_NamedKey_COUNT).
integer(int32), parameter :: IO_MOUSE_SOURCE_MOUSE = 0_int32         !< ImGuiMouseSource_Mouse.
integer(int32), parameter :: IO_MOUSE_SOURCE_TOUCH = 1_int32         !< ImGuiMouseSource_TouchScreen.
integer(int32), parameter :: IO_MOUSE_SOURCE_PEN = 2_int32           !< ImGuiMouseSource_Pen.
integer(int32), parameter :: IO_CODEPOINT_MAX = 65535_int32          !< IM_UNICODE_CODEPOINT_MAX (16-bit ImWchar).
integer(int32), parameter :: IO_CODEPOINT_INVALID = 65533_int32      !< IM_UNICODE_CODEPOINT_INVALID, U+FFFD.
integer(int32), parameter :: EV_MOUSE_POS = 1_int32    !< ImGuiInputEventType_MousePos.
integer(int32), parameter :: EV_MOUSE_WHEEL = 2_int32  !< ImGuiInputEventType_MouseWheel.
integer(int32), parameter :: EV_MOUSE_BUTTON = 3_int32 !< ImGuiInputEventType_MouseButton.
integer(int32), parameter :: EV_KEY = 5_int32          !< ImGuiInputEventType_Key.
integer(int32), parameter :: EV_TEXT = 6_int32         !< ImGuiInputEventType_Text.
integer(int32), parameter :: EV_FOCUS = 7_int32        !< ImGuiInputEventType_Focus.
integer(int32), parameter :: QUEUE_FIRST = 64_int32    !< Events of the queue's first allocation.
integer(int32), parameter :: KEY0 = int(ImGuiKey_NamedKey_BEGIN, int32) !< The first named key.
real(c_float),  parameter :: MOUSE_INVALID = -256000.0_c_float !< Below it a position is invalid (IsMousePosValid).
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float)       !< FLT_MAX.
#if defined(__APPLE__)
logical,        parameter :: MACOS_DEFAULT = .true.  !< io.ConfigMacOSXBehaviors' default: `defined(__APPLE__)`.
#else
logical,        parameter :: MACOS_DEFAULT = .false. !< io.ConfigMacOSXBehaviors' default: `defined(__APPLE__)`.
#endif

type :: io_state
   !< The input state (Dear ImGui's `ImGuiIO`, the input part) and its event queue.
   ! configuration
   real(c_float)  :: mouse_double_click_time = 0.30_c_float    !< MouseDoubleClickTime [s].
   real(c_float)  :: mouse_double_click_max_dist = 6.0_c_float !< MouseDoubleClickMaxDist [pixels].
   real(c_float)  :: mouse_drag_threshold = 6.0_c_float        !< MouseDragThreshold [pixels].
   real(c_float)  :: key_repeat_delay = 0.275_c_float          !< KeyRepeatDelay [s].
   real(c_float)  :: key_repeat_rate = 0.050_c_float           !< KeyRepeatRate [s].
   logical        :: config_input_trickle_event_queue = .true. !< ConfigInputTrickleEventQueue.
   logical        :: app_accepting_events = .true.             !< AppAcceptingEvents: events dropped when false.
   logical        :: config_mac_osx_behaviors = MACOS_DEFAULT  !< ConfigMacOSXBehaviors: macOS's behaviours.
   ! time
   real(c_float)  :: delta_time = 1.0_c_float / 60.0_c_float !< DeltaTime: the last frame's [s].
   real(real64)   :: time = 0.0_real64                       !< g.Time: the frames' times summed [s].
   ! mouse
   real(c_float)  :: mouse_pos(2) = -FLT_MAX               !< MousePos [pixels] (-FLT_MAX: none).
   real(c_float)  :: mouse_pos_prev(2) = -FLT_MAX          !< MousePosPrev: the previous frame's.
   real(c_float)  :: mouse_delta(2) = 0.0_c_float          !< MouseDelta [pixels].
   real(c_float)  :: mouse_wheel = 0.0_c_float             !< MouseWheel: vertical steps this frame.
   real(c_float)  :: mouse_wheel_h = 0.0_c_float           !< MouseWheelH: horizontal steps this frame.
   logical        :: mouse_wheel_request_axis_swap = .false. !< MouseWheelRequestAxisSwap: shift, off macOS.
   logical        :: mouse_ctrl_left_as_right_click = .false. !< MouseCtrlLeftAsRightClick (macOS): the current click
                                                              !< is a Ctrl+left click turned into a right click.
   integer(int32) :: mouse_source = IO_MOUSE_SOURCE_MOUSE  !< MouseSource.
   logical        :: mouse_down(0:IO_MOUSE_BUTTONS - 1) = .false.           !< MouseDown.
   logical        :: mouse_clicked(0:IO_MOUSE_BUTTONS - 1) = .false.        !< MouseClicked: went down this frame.
   logical        :: mouse_released(0:IO_MOUSE_BUTTONS - 1) = .false.       !< MouseReleased: went up this frame.
   logical        :: mouse_double_clicked(0:IO_MOUSE_BUTTONS - 1) = .false. !< MouseDoubleClicked: click count 2.
   integer(int32) :: mouse_clicked_count(0:IO_MOUSE_BUTTONS - 1) = 0_int32  !< MouseClickedCount (0: no click).
   integer(int32) :: mouse_clicked_last_count(0:IO_MOUSE_BUTTONS - 1) = 0_int32 !< MouseClickedLastCount.
   real(real64)   :: mouse_clicked_time(0:IO_MOUSE_BUTTONS - 1) = 0.0_real64    !< MouseClickedTime [s].
   real(real64)   :: mouse_released_time(0:IO_MOUSE_BUTTONS - 1) = 0.0_real64   !< MouseReleasedTime [s].
   real(c_float)  :: mouse_clicked_pos(2, 0:IO_MOUSE_BUTTONS - 1) = 0.0_c_float !< MouseClickedPos [pixels].
   real(c_float)  :: mouse_down_duration(0:IO_MOUSE_BUTTONS - 1) = -1.0_c_float      !< MouseDownDuration [s].
   real(c_float)  :: mouse_down_duration_prev(0:IO_MOUSE_BUTTONS - 1) = -1.0_c_float !< MouseDownDurationPrev.
   real(c_float)  :: mouse_drag_max_distance_abs(2, 0:IO_MOUSE_BUTTONS - 1) = 0.0_c_float !< MouseDragMaxDistanceAbs.
   real(c_float)  :: mouse_drag_max_distance_sqr(0:IO_MOUSE_BUTTONS - 1) = 0.0_c_float    !< MouseDragMaxDistanceSqr.
   ! keys: index `io_key_index(key)`, 0 for ImGuiKey_NamedKey_BEGIN
   logical        :: key_ctrl = .false.  !< KeyCtrl.
   logical        :: key_shift = .false. !< KeyShift.
   logical        :: key_alt = .false.   !< KeyAlt.
   logical        :: key_super = .false. !< KeySuper.
   integer(int32) :: key_mods = 0_int32  !< KeyMods: `ImGuiMod_*` flags.
   logical        :: key_down(0:IO_KEYS - 1) = .false.                  !< KeysData(:).Down.
   real(c_float)  :: key_down_duration(0:IO_KEYS - 1) = -1.0_c_float      !< KeysData(:).DownDuration [s].
   real(c_float)  :: key_down_duration_prev(0:IO_KEYS - 1) = -1.0_c_float !< KeysData(:).DownDurationPrev [s].
   real(c_float)  :: key_analog(0:IO_KEYS - 1) = 0.0_c_float              !< KeysData(:).AnalogValue.
   ! characters and focus
   integer(int32), allocatable :: chars(:)        !< InputQueueCharacters(1:n_chars): code points this frame.
   integer(int32)              :: n_chars = 0_int32 !< Characters this frame.
   logical                     :: app_focus_lost = .false. !< AppFocusLost: the application lost the focus this frame.
   ! the event queue, a structure of arrays
   integer(int32), allocatable :: ev_type(:)       !< Event type (`EV_*`, ImGuiInputEventType).
   integer(int32), allocatable :: ev_arg(:)        !< Button, key, character, or focused (1) / not (0).
   integer(int32), allocatable :: ev_source(:)     !< Mouse source of a mouse event.
   logical,        allocatable :: ev_down(:)       !< Button or key down.
   real(c_float),  allocatable :: ev_x(:)          !< Position or wheel abscissa, or a key's analog value.
   real(c_float),  allocatable :: ev_y(:)          !< Position or wheel ordinate.
   integer(int32)              :: n_events = 0_int32 !< Events queued.
   integer(int32)              :: next_mouse_source = IO_MOUSE_SOURCE_MOUSE !< The source of the next mouse events.
endtype io_state

type :: io_key_routing
   !< The keys' owners and the shortcuts' routes (Dear ImGui's `g.KeysOwnerData` and `g.KeysRoutingTable`, P20): every
   !< named key's owner (index `io_key_index(key)`; a context keeps the mouse keys' in its own slots), and the routing
   !< table, one entry per key and modifiers asked for (`ImGuiKeyRoutingData`), a structure of arrays grown by
   !< doubling, the entries no route asked for in a frame dropped at the next (`UpdateKeyRoutingTable`).
   integer(int32) :: owner_curr(0:IO_KEYS - 1) = -1_int32     !< OwnerCurr (-1: ImGuiKeyOwner_NoOwner).
   integer(int32) :: owner_next(0:IO_KEYS - 1) = -1_int32     !< OwnerNext.
   logical        :: lock_this_frame(0:IO_KEYS - 1) = .false. !< LockThisFrame.
   logical        :: lock_until_release(0:IO_KEYS - 1) = .false. !< LockUntilRelease.
   integer(int32), allocatable :: rt_key(:)        !< An entry's key (a named key's index, `io_key_index`).
   integer(int32), allocatable :: rt_mods(:)       !< Its modifiers (`ImGuiMod_*`).
   integer(int32), allocatable :: rt_curr(:)       !< RoutingCurr: the owner routed this frame (-1: none).
   integer(int32), allocatable :: rt_next(:)       !< RoutingNext: the best owner asking for the next frame.
   integer(int32), allocatable :: rt_score_curr(:) !< RoutingCurrScore.
   integer(int32), allocatable :: rt_score_next(:) !< RoutingNextScore.
   integer(int32)              :: n_routes = 0_int32 !< Entries.
   integer(int32)              :: last_mods = 0_int32 !< The modifiers of the previous frame (`KeyMods` before update).
   real(real64)   :: last_mods_change_time = -1.0_real64           !< LastKeyModsChangeTime [s].
   real(real64)   :: last_mods_change_from_none_time = -1.0_real64 !< LastKeyModsChangeFromNoneTime [s].
   real(real64)   :: last_keyboard_key_press_time = -1.0_real64    !< LastKeyboardKeyPressTime [s].
endtype io_key_routing

contains
   ! keys' owners and routes (P20)

   subroutine io_keys_new_frame(k, io)
   !< `UpdateKeyboardInputs`' owners and routes, after `io_new_frame`: the time of the modifiers' last change and of
   !< the last keyboard key pressed; each key's next owner made current (released keys lose theirs), the locks kept
   !< while the key is down; the routes asked for last frame made current, each one that matches the modifiers held
   !< giving its key to its owner when the key has none (`UpdateKeyRoutingTable`), the entries no route asked for
   !< dropped.
   type(io_key_routing), intent(inout) :: k  !< Owners and routes.
   type(io_state),       intent(in)    :: io !< IO, its frame begun.
   integer(int32)                      :: i  !< Key's index, entry.
   integer(int32)                      :: m  !< Entries kept.

   if (k%last_mods /= io%key_mods) k%last_mods_change_time = io%time
   if (k%last_mods /= io%key_mods .and. k%last_mods == 0_int32) k%last_mods_change_from_none_time = io%time
   k%last_mods = io%key_mods
   do i = 0_int32, IO_KEYS - 1_int32
      if (io%key_down_duration(i) /= 0.0_c_float) cycle
      if (i < int(ImGuiKey_GamepadStart, int32) - KEY0) then
         k%last_keyboard_key_press_time = io%time
      elseif (i >= int(ImGuiKey_ReservedForModCtrl, int32) - KEY0 .and. &
              i <= int(ImGuiKey_ReservedForModSuper, int32) - KEY0) then
         k%last_keyboard_key_press_time = io%time
      endif
   enddo
   do i = 0_int32, IO_KEYS - 1_int32
      k%owner_curr(i) = k%owner_next(i)
      if (.not. io%key_down(i)) k%owner_next(i) = -1_int32
      k%lock_until_release(i) = k%lock_until_release(i) .and. io%key_down(i)
      k%lock_this_frame(i) = k%lock_until_release(i)
   enddo
   m = 0_int32
   do i = 1_int32, k%n_routes
      k%rt_score_curr(i) = k%rt_score_next(i)
      k%rt_curr(i) = k%rt_next(i)
      k%rt_next(i) = -1_int32
      k%rt_score_next(i) = 0_int32
      if (k%rt_curr(i) == -1_int32) cycle
      if (k%rt_mods(i) == io%key_mods) then
         if (k%owner_curr(k%rt_key(i)) == -1_int32) k%owner_curr(k%rt_key(i)) = k%rt_curr(i)
      endif
      m = m + 1_int32
      k%rt_key(m) = k%rt_key(i)
      k%rt_mods(m) = k%rt_mods(i)
      k%rt_curr(m) = k%rt_curr(i)
      k%rt_next(m) = k%rt_next(i)
      k%rt_score_curr(m) = k%rt_score_curr(i)
      k%rt_score_next(m) = k%rt_score_next(i)
   enddo
   k%n_routes = m
   endsubroutine io_keys_new_frame

   function io_keys_route(k, key_index, mods) result(e)
   !< `GetShortcutRoutingData(key_chord)`: the routing entry of a key (its index) and modifiers, added if new.
   type(io_key_routing), intent(inout) :: k         !< Owners and routes.
   integer(int32),       intent(in)    :: key_index !< Key's index (`io_key_index`).
   integer(int32),       intent(in)    :: mods      !< Modifiers (`ImGuiMod_*`).
   integer(int32)                      :: e         !< Entry.
   integer(int32)                      :: cap       !< Capacity.

   do e = 1_int32, k%n_routes
      if (k%rt_key(e) == key_index .and. k%rt_mods(e) == mods) return
   enddo
   if (.not. allocated(k%rt_key)) then
      allocate(k%rt_key(16), k%rt_mods(16), k%rt_curr(16), k%rt_next(16), k%rt_score_curr(16), k%rt_score_next(16))
   endif
   cap = size(k%rt_key, kind=int32)
   if (k%n_routes >= cap) then
      call grow(k%rt_key)
      call grow(k%rt_mods)
      call grow(k%rt_curr)
      call grow(k%rt_next)
      call grow(k%rt_score_curr)
      call grow(k%rt_score_next)
   endif
   k%n_routes = k%n_routes + 1_int32
   e = k%n_routes
   k%rt_key(e) = key_index
   k%rt_mods(e) = mods
   k%rt_curr(e) = -1_int32
   k%rt_next(e) = -1_int32
   k%rt_score_curr(e) = 0_int32
   k%rt_score_next(e) = 0_int32
   contains
      subroutine grow(a)
      !< An array's size doubled, its values kept.
      integer(int32), allocatable, intent(inout) :: a(:) !< Array.
      integer(int32), allocatable                :: g(:) !< Grown.

      allocate(g(2_int32 * size(a, kind=int32)))
      g(1:size(a, kind=int32)) = a
      call move_alloc(g, a)
      endsubroutine grow
   endfunction io_keys_route

   ! events

   subroutine io_add_mouse_pos(io, x, y)
   !< `AddMousePosEvent`: queue a move of the mouse to (x, y), floored; -FLT_MAX: no mouse.
   type(io_state), intent(inout) :: io  !< IO.
   real(c_float),  intent(in)    :: x   !< Abscissa [pixels].
   real(c_float),  intent(in)    :: y   !< Ordinate [pixels].
   real(c_float)                 :: px  !< Abscissa floored.
   real(c_float)                 :: py  !< Ordinate floored.
   real(c_float)                 :: lx  !< Latest abscissa.
   real(c_float)                 :: ly  !< Latest ordinate.
   integer(int32)                :: e   !< Latest position event.

   if (.not. io%app_accepting_events) return
   px = x
   py = y
   if (x > -FLT_MAX) px = im_floor(x)
   if (y > -FLT_MAX) py = im_floor(y)
   e = latest_event(io, EV_MOUSE_POS, -1_int32)
   if (e > 0_int32) then
      lx = io%ev_x(e)
      ly = io%ev_y(e)
   else
      lx = io%mouse_pos(1)
      ly = io%mouse_pos(2)
   endif
   if (lx == px .and. ly == py) return
   e = push_event(io, EV_MOUSE_POS)
   io%ev_x(e) = px
   io%ev_y(e) = py
   io%ev_source(e) = io%next_mouse_source
   endsubroutine io_add_mouse_pos

   recursive subroutine io_add_mouse_button(io, button, down)
   !< `AddMouseButtonEvent`: queue a press or a release of a button (0 left, 1 right, 2 middle, 3 and 4 extra). With
   !< macOS's behaviours a left press while Super (the physical Ctrl key, swapped) is down is queued as a right press,
   !< and the left release that ends it as a right release.
   type(io_state), intent(inout) :: io     !< IO.
   integer(int32), intent(in)    :: button !< Button, 0 to 4 (others dropped).
   logical,        intent(in)    :: down   !< Pressed.
   logical                       :: latest !< Latest state of the button (then of Super).
   integer(int32)                :: b      !< Button queued.
   integer(int32)                :: e      !< Latest event of the button (then of Super), then the new one.

   if (button < 0_int32 .or. button >= IO_MOUSE_BUTTONS) return
   if (.not. io%app_accepting_events) return
   b = button
   if (io%config_mac_osx_behaviors .and. b == 0_int32 .and. io%mouse_ctrl_left_as_right_click) then
      b = 1_int32
      if (.not. down) io%mouse_ctrl_left_as_right_click = .false.
   endif
   e = latest_event(io, EV_MOUSE_BUTTON, b)
   if (e > 0_int32) then
      latest = io%ev_down(e)
   else
      latest = io%mouse_down(b)
   endif
   if (latest .eqv. down) return
   if (io%config_mac_osx_behaviors .and. b == 0_int32 .and. down) then
      e = latest_event(io, EV_KEY, int(ImGuiMod_Super, int32))
      if (e > 0_int32) then
         latest = io%ev_down(e)
      else
         latest = io%key_super
      endif
      if (latest) then
         io%mouse_ctrl_left_as_right_click = .true.
         call io_add_mouse_button(io, 1_int32, .true.)
         return
      endif
   endif
   e = push_event(io, EV_MOUSE_BUTTON)
   io%ev_arg(e) = b
   io%ev_down(e) = down
   io%ev_source(e) = io%next_mouse_source
   endsubroutine io_add_mouse_button

   subroutine io_add_mouse_wheel(io, wheel_x, wheel_y)
   !< `AddMouseWheelEvent`: queue a turn of the wheel (steps; a zero turn is dropped).
   type(io_state), intent(inout) :: io      !< IO.
   real(c_float),  intent(in)    :: wheel_x !< Horizontal steps.
   real(c_float),  intent(in)    :: wheel_y !< Vertical steps.
   integer(int32)                :: e       !< New event.

   if (.not. io%app_accepting_events .or. (wheel_x == 0.0_c_float .and. wheel_y == 0.0_c_float)) return
   e = push_event(io, EV_MOUSE_WHEEL)
   io%ev_x(e) = wheel_x
   io%ev_y(e) = wheel_y
   io%ev_source(e) = io%next_mouse_source
   endsubroutine io_add_mouse_wheel

   subroutine io_add_mouse_source(io, source)
   !< `AddMouseSourceEvent`: the source of the next mouse events (`IO_MOUSE_SOURCE_*`), latched, not an event.
   type(io_state), intent(inout) :: io     !< IO.
   integer(int32), intent(in)    :: source !< Source.

   io%next_mouse_source = source
   endsubroutine io_add_mouse_source

   subroutine io_add_key(io, key, down)
   !< `AddKeyEvent`: queue a press or a release of a key (an `ImGuiKey`, or a modifier `ImGuiMod_Ctrl`, ...).
   type(io_state), intent(inout) :: io   !< IO.
   integer(int32), intent(in)    :: key  !< Key.
   logical,        intent(in)    :: down !< Pressed.

   if (.not. io%app_accepting_events) return
   call io_add_key_analog(io, key, down, merge(1.0_c_float, 0.0_c_float, down))
   endsubroutine io_add_key

   subroutine io_add_key_analog(io, key_in, down, analog)
   !< `AddKeyAnalogEvent`: queue a key's state and analog value; a mouse alias key or an unknown value is dropped.
   !< With macOS's behaviours Cmd (Super) and Ctrl are swapped first, the modifiers and the left and right keys.
   type(io_state), intent(inout) :: io     !< IO.
   integer(int32), intent(in)    :: key_in !< Key.
   logical,        intent(in)    :: down   !< Pressed.
   real(c_float),  intent(in)    :: analog !< Analog value, 0 to 1.
   integer(int32)                :: key    !< Key queued.
   integer(int32)                :: k      !< Key's index.
   integer(int32)                :: e      !< Latest event of the key, then the new one.
   logical                       :: ldown  !< Latest state.
   real(c_float)                 :: lvalue !< Latest analog value.

   if (key_in == int(ImGuiKey_None, int32) .or. .not. io%app_accepting_events) return
   key = key_in
   if (io%config_mac_osx_behaviors) then
      if (key == int(ImGuiMod_Super, int32)) then
         key = int(ImGuiMod_Ctrl, int32)
      elseif (key == int(ImGuiMod_Ctrl, int32)) then
         key = int(ImGuiMod_Super, int32)
      elseif (key == int(ImGuiKey_LeftSuper, int32)) then
         key = int(ImGuiKey_LeftCtrl, int32)
      elseif (key == int(ImGuiKey_RightSuper, int32)) then
         key = int(ImGuiKey_RightCtrl, int32)
      elseif (key == int(ImGuiKey_LeftCtrl, int32)) then
         key = int(ImGuiKey_LeftSuper, int32)
      elseif (key == int(ImGuiKey_RightCtrl, int32)) then
         key = int(ImGuiKey_RightSuper, int32)
      endif
   endif
   k = io_key_index(key)
   if (k < 0_int32) return
   if (k + KEY0 >= int(ImGuiKey_MouseLeft, int32) .and. k + KEY0 <= int(ImGuiKey_MouseWheelY, int32)) return
   e = latest_event(io, EV_KEY, key)
   if (e > 0_int32) then
      ldown = io%ev_down(e)
      lvalue = io%ev_x(e)
   else
      ldown = io%key_down(k)
      lvalue = io%key_analog(k)
   endif
   if ((ldown .eqv. down) .and. lvalue == analog) return
   e = push_event(io, EV_KEY)
   io%ev_arg(e) = key
   io%ev_down(e) = down
   io%ev_x(e) = analog
   endsubroutine io_add_key_analog

   subroutine io_add_char(io, c)
   !< `AddInputCharacter`: queue a character (a code point; 0 is dropped).
   type(io_state), intent(inout) :: io !< IO.
   integer(int32), intent(in)    :: c  !< Code point.
   integer(int32)                :: e  !< New event.

   if (c == 0_int32 .or. .not. io%app_accepting_events) return
   e = push_event(io, EV_TEXT)
   io%ev_arg(e) = c
   endsubroutine io_add_char

   subroutine io_add_chars_utf8(io, text)
   !< `AddInputCharactersUTF8`: queue the characters of UTF-8 text (up to its first NUL or its end), decoded as
   !< Dear ImGui's `ImTextCharFromUtf8` decodes them (an invalid sequence gives U+FFFD).
   type(io_state),   intent(inout) :: io   !< IO.
   character(len=*), intent(in)    :: text !< UTF-8 text.
   integer(int32)                  :: i    !< Position.
   integer(int32)                  :: n    !< Length (to the first NUL).
   integer(int32)                  :: c    !< Code point.
   integer(int32)                  :: used !< Bytes read.

   if (.not. io%app_accepting_events) return
   n = int(index(text, achar(0)), int32) - 1_int32
   if (n < 0_int32) n = len(text, kind=int32)
   i = 1_int32
   do while (i <= n)
      call io_utf8_decode(text, i, n, c, used)
      i = i + used
      call io_add_char(io, c)
   enddo
   endsubroutine io_add_chars_utf8

   subroutine io_add_focus(io, focused)
   !< `AddFocusEvent`: queue the application's gain or loss of the focus (a loss releases every key and button).
   type(io_state), intent(inout) :: io      !< IO.
   logical,        intent(in)    :: focused !< Focused.
   logical                       :: latest  !< Latest state.
   integer(int32)                :: e       !< Latest focus event, then the new one.

   e = latest_event(io, EV_FOCUS, -1_int32)
   if (e > 0_int32) then
      latest = io%ev_arg(e) /= 0_int32
   else
      latest = .not. io%app_focus_lost
   endif
   if (latest .eqv. focused) return
   e = push_event(io, EV_FOCUS)
   io%ev_arg(e) = merge(1_int32, 0_int32, focused)
   endsubroutine io_add_focus

   subroutine io_clear_events(io)
   !< `ClearEventsQueue`: drop the queued events.
   type(io_state), intent(inout) :: io !< IO.

   io%n_events = 0_int32
   endsubroutine io_clear_events

   subroutine io_clear_input_keys(io)
   !< `ClearInputKeys`: release every key (not the mouse's aliases), clear the modifiers and the frame's characters.
   type(io_state), intent(inout) :: io !< IO.
   integer(int32)                :: k  !< Key's index.

   do k = 0_int32, IO_KEYS - 1_int32
      if (k + KEY0 >= int(ImGuiKey_MouseLeft, int32) .and. k + KEY0 <= int(ImGuiKey_MouseWheelY, int32)) cycle
      io%key_down(k) = .false.
      io%key_down_duration(k) = -1.0_c_float
      io%key_down_duration_prev(k) = -1.0_c_float
   enddo
   io%key_ctrl = .false.
   io%key_shift = .false.
   io%key_alt = .false.
   io%key_super = .false.
   io%key_mods = 0_int32
   io%n_chars = 0_int32
   endsubroutine io_clear_input_keys

   subroutine io_clear_input_mouse(io)
   !< `ClearInputMouse`: release every button, no position, no wheel.
   type(io_state), intent(inout) :: io !< IO.
   integer(int32)                :: k  !< Key's index, button.

   do k = int(ImGuiKey_MouseLeft, int32) - KEY0, int(ImGuiKey_MouseWheelY, int32) - KEY0
      io%key_down(k) = .false.
      io%key_down_duration(k) = -1.0_c_float
      io%key_down_duration_prev(k) = -1.0_c_float
   enddo
   io%mouse_pos = -FLT_MAX
   do k = 0_int32, IO_MOUSE_BUTTONS - 1_int32
      io%mouse_down(k) = .false.
      io%mouse_down_duration(k) = -1.0_c_float
      io%mouse_down_duration_prev(k) = -1.0_c_float
   enddo
   io%mouse_wheel = 0.0_c_float
   io%mouse_wheel_h = 0.0_c_float
   endsubroutine io_clear_input_mouse

   ! frames

   subroutine io_new_frame(io, dt, want_text_input)
   !< `NewFrame`'s input part: the time advanced by `dt`, the queue processed (trickled), the frame's state derived.
   type(io_state), intent(inout)        :: io              !< IO.
   real(c_float),  intent(in)           :: dt              !< The frame's time [s] (DeltaTime).
   logical,        intent(in), optional :: want_text_input !< A text field asked for text in the previous frame
                                                           !< (`WantTextInput`): keys and characters interleaved.

   io%delta_time = dt
   io%time = io%time + real(dt, real64)
   call update_input_events(io, io%config_input_trickle_event_queue, &
                            io%config_input_trickle_event_queue .and. opt_true(want_text_input))
   call update_keyboard(io)
   call update_mouse(io)
   endsubroutine io_new_frame

   subroutine io_end_frame(io)
   !< `EndFrame`'s input part: the position kept for the next delta; the wheel, the characters, the focus loss cleared.
   type(io_state), intent(inout) :: io !< IO.

   io%mouse_pos_prev = io%mouse_pos
   io%app_focus_lost = .false.
   io%mouse_wheel = 0.0_c_float
   io%mouse_wheel_h = 0.0_c_float
   io%n_chars = 0_int32
   endsubroutine io_end_frame

   ! queries

   pure function io_key_index(key) result(k)
   !< The index of a key's data (`key_down(k)`, ...): `key - ImGuiKey_NamedKey_BEGIN`, a modifier `ImGuiMod_*` at its
   !< reserved key's; -1 for a value that is neither a named key nor a single modifier.
   integer(int32), intent(in) :: key !< Key.
   integer(int32)             :: k   !< Index, 0 to IO_KEYS - 1, or -1.

   if (key == int(ImGuiMod_Ctrl, int32)) then
      k = int(ImGuiKey_ReservedForModCtrl, int32) - KEY0
   elseif (key == int(ImGuiMod_Shift, int32)) then
      k = int(ImGuiKey_ReservedForModShift, int32) - KEY0
   elseif (key == int(ImGuiMod_Alt, int32)) then
      k = int(ImGuiKey_ReservedForModAlt, int32) - KEY0
   elseif (key == int(ImGuiMod_Super, int32)) then
      k = int(ImGuiKey_ReservedForModSuper, int32) - KEY0
   elseif (key >= KEY0 .and. key < int(ImGuiKey_NamedKey_END, int32)) then
      k = key - KEY0
   else
      k = -1_int32
   endif
   endfunction io_key_index

   elemental function io_mouse_pos_valid(x, y) result(valid)
   !< `IsMousePosValid`: a position is a mouse's (both coordinates at -256000 or above).
   real(c_float), intent(in) :: x     !< Abscissa [pixels].
   real(c_float), intent(in) :: y     !< Ordinate [pixels].
   logical                   :: valid !< Valid.

   valid = x >= MOUSE_INVALID .and. y >= MOUSE_INVALID
   endfunction io_mouse_pos_valid

   pure function io_get_mouse_drag_delta(io, button, lock_threshold) result(d)
   !< `GetMouseDragDelta(button, lock_threshold)`: the pointer's travel since the button was clicked, while it is down
   !< or on its release frame, once its largest travel reached `lock_threshold` pixels (negative or absent: the
   !< drag threshold, `MouseDragThreshold`); (0, 0) otherwise or when either position is not a mouse's.
   type(io_state), intent(in)           :: io             !< IO.
   integer(int32), intent(in)           :: button         !< Button (0 to IO_MOUSE_BUTTONS - 1).
   real(c_float),  intent(in), optional :: lock_threshold !< Lock threshold [pixels].
   real(c_float)                        :: d(2)           !< Travel [pixels].
   real(c_float)                        :: t              !< Threshold.

   d = 0.0_c_float
   t = -1.0_c_float
   if (present(lock_threshold)) t = lock_threshold
   if (t < 0.0_c_float) t = io%mouse_drag_threshold
   if (.not. (io%mouse_down(button) .or. io%mouse_released(button))) return
   if (.not. io%mouse_drag_max_distance_sqr(button) >= t * t) return
   if (.not. (io_mouse_pos_valid(io%mouse_pos(1), io%mouse_pos(2)) .and. &
              io_mouse_pos_valid(io%mouse_clicked_pos(1, button), io%mouse_clicked_pos(2, button)))) return
   d(1) = io%mouse_pos(1) - io%mouse_clicked_pos(1, button)
   d(2) = io%mouse_pos(2) - io%mouse_clicked_pos(2, button)
   endfunction io_get_mouse_drag_delta

   pure subroutine io_reset_mouse_drag_delta(io, button)
   !< `ResetMouseDragDelta(button)`: the button's click position moved to the pointer (its largest travel kept).
   type(io_state), intent(inout) :: io     !< IO.
   integer(int32), intent(in)    :: button !< Button (0 to IO_MOUSE_BUTTONS - 1).

   io%mouse_clicked_pos(:, button) = io%mouse_pos
   endsubroutine io_reset_mouse_drag_delta

   pure subroutine io_utf8_decode(text, i, n, c, used)
   !< `ImTextCharFromUtf8`: the code point at `text(i:)`, the text ending at `n`; an invalid or incomplete sequence, or
   !< a code point above IO_CODEPOINT_MAX, gives U+FFFD and the bytes Dear ImGui skips (at least one).
   character(len=*), intent(in)  :: text !< Text.
   integer(int32),   intent(in)  :: i    !< Position of the first byte.
   integer(int32),   intent(in)  :: n    !< Last position of the text.
   integer(int32),   intent(out) :: c    !< Code point.
   integer(int32),   intent(out) :: used !< Bytes read (0 at the end of the text).
   integer(int32), parameter :: LENGTHS(0:31) = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, &
                                                 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2, 3, 3, 4, 0] !< By the top 5 bits.
   integer(int32), parameter :: MASKS(0:4) = [0, 127, 31, 15, 7]             !< The first byte's payload.
   integer(int32), parameter :: MINS(0:4) = [4194304, 0, 128, 2048, 65536]   !< Smallest canonical code point.
   integer(int32), parameter :: SHIFTC(0:4) = [0, 18, 12, 6, 0]              !< Payload shift.
   integer(int32), parameter :: SHIFTE(0:4) = [0, 6, 4, 2, 0]                !< Error bits shift.
   integer(int32)            :: s(0:3)  !< The bytes (0 past the end).
   integer(int32)            :: l       !< Sequence length.
   integer(int32)            :: wanted  !< Bytes to consume.
   integer(int32)            :: e       !< Error bits.
   integer(int32)            :: j       !< Byte.

   do j = 0_int32, 3_int32
      s(j) = 0_int32
      if (i + j <= n) s(j) = iand(int(ichar(text(i + j:i + j)), int32), 255_int32)
   enddo
   l = LENGTHS(ishft(s(0), -3))
   wanted = l
   if (l == 0_int32) wanted = 1_int32
   c = ishft(iand(s(0), MASKS(l)), 18)
   c = ior(c, ishft(iand(s(1), 63_int32), 12))
   c = ior(c, ishft(iand(s(2), 63_int32), 6))
   c = ior(c, iand(s(3), 63_int32))
   c = ishft(c, -SHIFTC(l))
   e = 0_int32
   if (c < MINS(l)) e = 64_int32
   if (ishft(c, -11) == 27_int32) e = ior(e, 128_int32)
   if (c > IO_CODEPOINT_MAX) e = ior(e, 256_int32)
   e = ior(e, ishft(iand(s(1), 192_int32), -2))
   e = ior(e, ishft(iand(s(2), 192_int32), -4))
   e = ior(e, ishft(s(3), -6))
   e = ieor(e, 42_int32)
   e = ishft(e, -SHIFTE(l))
   if (e /= 0_int32) then
      used = 0_int32
      do j = 0_int32, 3_int32
         if (s(j) /= 0_int32) used = used + 1_int32
      enddo
      wanted = min(wanted, used)
      c = IO_CODEPOINT_INVALID
   endif
   used = wanted
   endsubroutine io_utf8_decode

   ! private

   subroutine update_input_events(io, trickle, interleave)
   !< `UpdateInputEvents`: process the queued events into the state, as many as the trickle rule lets this frame.
   type(io_state), intent(inout) :: io         !< IO.
   logical,        intent(in)    :: trickle    !< Trickle (ConfigInputTrickleEventQueue).
   logical,        intent(in)    :: interleave !< Keys and characters interleaved (a text field wants text).
   logical        :: mouse_moved, mouse_wheeled, key_changed, key_changed_nonchar, text_inputted !< This frame's.
   integer(int32) :: buttons_changed !< Bits of the buttons changed this frame.
   logical        :: key_changed_mask(0:IO_KEYS - 1) !< Keys changed this frame.
   logical        :: char_key   !< The key event may be a character's.
   integer(int32) :: e, k, m    !< Event, key's index, events left.

   mouse_moved = .false.
   mouse_wheeled = .false.
   key_changed = .false.
   key_changed_nonchar = .false.
   text_inputted = .false.
   buttons_changed = 0_int32
   key_changed_mask = .false.
   e = 0_int32
   do while (e < io%n_events)
      e = e + 1_int32
      select case (io%ev_type(e))
      case (EV_MOUSE_POS)
         if (trickle .and. (buttons_changed /= 0_int32 .or. mouse_wheeled .or. key_changed .or. text_inputted)) then
            e = e - 1_int32
            exit
         endif
         io%mouse_pos(1) = io%ev_x(e)
         io%mouse_pos(2) = io%ev_y(e)
         io%mouse_source = io%ev_source(e)
         mouse_moved = .true.
      case (EV_MOUSE_BUTTON)
         if (trickle .and. (btest(buttons_changed, io%ev_arg(e)) .or. mouse_wheeled)) then
            e = e - 1_int32
            exit
         endif
         if (trickle .and. io%ev_source(e) == IO_MOUSE_SOURCE_TOUCH .and. mouse_moved) then
            e = e - 1_int32
            exit
         endif
         io%mouse_down(io%ev_arg(e)) = io%ev_down(e)
         io%mouse_source = io%ev_source(e)
         buttons_changed = ibset(buttons_changed, io%ev_arg(e))
      case (EV_MOUSE_WHEEL)
         if (trickle .and. (mouse_moved .or. buttons_changed /= 0_int32)) then
            e = e - 1_int32
            exit
         endif
         io%mouse_wheel_h = io%mouse_wheel_h + io%ev_x(e)
         io%mouse_wheel = io%mouse_wheel + io%ev_y(e)
         io%mouse_source = io%ev_source(e)
         mouse_wheeled = .true.
      case (EV_KEY)
         k = io_key_index(io%ev_arg(e))
         if (trickle .and. (io%key_down(k) .neqv. io%ev_down(e)) .and. &
             (key_changed_mask(k) .or. buttons_changed /= 0_int32)) then
            e = e - 1_int32
            exit
         endif
         char_key = potentially_char_input(ior(merged_mods(io), io%ev_arg(e)), io%config_mac_osx_behaviors)
         if (interleave .and. text_inputted .and. .not. char_key) then
            e = e - 1_int32
            exit
         endif
         if (io%key_down(k) .neqv. io%ev_down(e)) then
            key_changed = .true.
            key_changed_mask(k) = .true.
            if (interleave .and. .not. char_key) key_changed_nonchar = .true.
         endif
         io%key_down(k) = io%ev_down(e)
         io%key_analog(k) = io%ev_x(e)
      case (EV_TEXT)
         if (trickle .and. (buttons_changed /= 0_int32 .or. mouse_moved .or. mouse_wheeled)) then
            e = e - 1_int32
            exit
         endif
         if (interleave .and. key_changed_nonchar) then
            e = e - 1_int32
            exit
         endif
         if (io%ev_arg(e) <= IO_CODEPOINT_MAX .and. io%ev_arg(e) >= 0_int32) then
            call push_char(io, io%ev_arg(e))
         else
            call push_char(io, IO_CODEPOINT_INVALID)
         endif
         if (interleave) text_inputted = .true.
      case (EV_FOCUS)
         io%app_focus_lost = io%ev_arg(e) == 0_int32
      endselect
   enddo
   ! the events left wait for the next frame, moved to the front (one by one: no overlapping section copy)
   m = io%n_events - e
   do k = 1_int32, m
      io%ev_type(k) = io%ev_type(e + k)
      io%ev_arg(k) = io%ev_arg(e + k)
      io%ev_source(k) = io%ev_source(e + k)
      io%ev_down(k) = io%ev_down(e + k)
      io%ev_x(k) = io%ev_x(e + k)
      io%ev_y(k) = io%ev_y(e + k)
   enddo
   io%n_events = m
   if (io%app_focus_lost) then
      call io_clear_input_keys(io)
      call io_clear_input_mouse(io)
   endif
   endsubroutine update_input_events

   subroutine update_keyboard(io)
   !< `UpdateKeyboardInputs`: the mouse's alias keys, the modifiers, the gamepad cleared, each key's durations.
   type(io_state), intent(inout) :: io !< IO.
   integer(int32)                :: k  !< Key's index, button.

   do k = 0_int32, IO_MOUSE_BUTTONS - 1_int32
      call set_alias(io, int(ImGuiKey_MouseLeft, int32) + k, io%mouse_down(k), &
                     merge(1.0_c_float, 0.0_c_float, io%mouse_down(k)))
   enddo
   call set_alias(io, int(ImGuiKey_MouseWheelX, int32), io%mouse_wheel_h /= 0.0_c_float, io%mouse_wheel_h)
   call set_alias(io, int(ImGuiKey_MouseWheelY, int32), io%mouse_wheel /= 0.0_c_float, io%mouse_wheel)
   io%key_mods = merged_mods(io)
   io%key_ctrl = iand(io%key_mods, int(ImGuiMod_Ctrl, int32)) /= 0_int32
   io%key_shift = iand(io%key_mods, int(ImGuiMod_Shift, int32)) /= 0_int32
   io%key_alt = iand(io%key_mods, int(ImGuiMod_Alt, int32)) /= 0_int32
   io%key_super = iand(io%key_mods, int(ImGuiMod_Super, int32)) /= 0_int32
   do k = int(ImGuiKey_GamepadStart, int32) - KEY0, int(ImGuiKey_GamepadRStickDown, int32) - KEY0
      io%key_down(k) = .false.
      io%key_analog(k) = 0.0_c_float
   enddo
   do k = 0_int32, IO_KEYS - 1_int32
      io%key_down_duration_prev(k) = io%key_down_duration(k)
      if (io%key_down(k)) then
         if (io%key_down_duration(k) < 0.0_c_float) then
            io%key_down_duration(k) = 0.0_c_float
         else
            io%key_down_duration(k) = io%key_down_duration(k) + io%delta_time
         endif
      else
         io%key_down_duration(k) = -1.0_c_float
      endif
   enddo
   endsubroutine update_keyboard

   subroutine update_mouse(io)
   !< `UpdateMouseInputs`: the wheel's axis swap (shift, off macOS), the position floored, the delta, each button's
   !< clicked, released, count and durations.
   type(io_state), intent(inout) :: io       !< IO.
   real(c_float)                 :: dx, dy   !< Distance from the click [pixels].
   logical                       :: repeated !< A click within the double-click's time and distance.
   integer(int32)                :: b        !< Button.

   io%mouse_wheel_request_axis_swap = io%key_shift .and. .not. io%config_mac_osx_behaviors
   if (io_mouse_pos_valid(io%mouse_pos(1), io%mouse_pos(2))) then
      io%mouse_pos(1) = im_floor(io%mouse_pos(1))
      io%mouse_pos(2) = im_floor(io%mouse_pos(2))
   endif
   if (io_mouse_pos_valid(io%mouse_pos(1), io%mouse_pos(2)) .and. &
       io_mouse_pos_valid(io%mouse_pos_prev(1), io%mouse_pos_prev(2))) then
      io%mouse_delta(1) = io%mouse_pos(1) - io%mouse_pos_prev(1)
      io%mouse_delta(2) = io%mouse_pos(2) - io%mouse_pos_prev(2)
   else
      io%mouse_delta = 0.0_c_float
   endif
   do b = 0_int32, IO_MOUSE_BUTTONS - 1_int32
      io%mouse_clicked(b) = io%mouse_down(b) .and. io%mouse_down_duration(b) < 0.0_c_float
      io%mouse_clicked_count(b) = 0_int32
      io%mouse_released(b) = .not. io%mouse_down(b) .and. io%mouse_down_duration(b) >= 0.0_c_float
      if (io%mouse_released(b)) io%mouse_released_time(b) = io%time
      io%mouse_down_duration_prev(b) = io%mouse_down_duration(b)
      if (io%mouse_down(b)) then
         if (io%mouse_down_duration(b) < 0.0_c_float) then
            io%mouse_down_duration(b) = 0.0_c_float
         else
            io%mouse_down_duration(b) = io%mouse_down_duration(b) + io%delta_time
         endif
      else
         io%mouse_down_duration(b) = -1.0_c_float
      endif
      call click_distance(io, b, dx, dy)
      if (io%mouse_clicked(b)) then
         repeated = .false.
         if (real(io%time - io%mouse_clicked_time(b), c_float) < io%mouse_double_click_time) then
            if (dx * dx + dy * dy < io%mouse_double_click_max_dist * io%mouse_double_click_max_dist) repeated = .true.
         endif
         if (repeated) then
            io%mouse_clicked_last_count(b) = iand(io%mouse_clicked_last_count(b) + 1_int32, 65535_int32) ! ImU16
         else
            io%mouse_clicked_last_count(b) = 1_int32
         endif
         io%mouse_clicked_time(b) = io%time
         io%mouse_clicked_pos(1, b) = io%mouse_pos(1)
         io%mouse_clicked_pos(2, b) = io%mouse_pos(2)
         io%mouse_clicked_count(b) = io%mouse_clicked_last_count(b)
         io%mouse_drag_max_distance_abs(1, b) = 0.0_c_float
         io%mouse_drag_max_distance_abs(2, b) = 0.0_c_float
         io%mouse_drag_max_distance_sqr(b) = 0.0_c_float
      elseif (io%mouse_down(b)) then
         io%mouse_drag_max_distance_sqr(b) = max(io%mouse_drag_max_distance_sqr(b), dx * dx + dy * dy)
         io%mouse_drag_max_distance_abs(1, b) = max(io%mouse_drag_max_distance_abs(1, b), abs(dx))
         io%mouse_drag_max_distance_abs(2, b) = max(io%mouse_drag_max_distance_abs(2, b), abs(dy))
      endif
      io%mouse_double_clicked(b) = io%mouse_clicked_count(b) == 2_int32
   enddo
   endsubroutine update_mouse

   subroutine click_distance(io, b, dx, dy)
   !< The position's distance from a button's last click (0 without a valid position), before a new click is taken.
   type(io_state), intent(in)  :: io !< IO.
   integer(int32), intent(in)  :: b  !< Button.
   real(c_float),  intent(out) :: dx !< Abscissa distance [pixels].
   real(c_float),  intent(out) :: dy !< Ordinate distance [pixels].

   if (io_mouse_pos_valid(io%mouse_pos(1), io%mouse_pos(2))) then
      dx = io%mouse_pos(1) - io%mouse_clicked_pos(1, b)
      dy = io%mouse_pos(2) - io%mouse_clicked_pos(2, b)
   else
      dx = 0.0_c_float
      dy = 0.0_c_float
   endif
   endsubroutine click_distance

   subroutine set_alias(io, key, down, analog)
   !< `UpdateAliasKey`: a mouse alias key's state.
   type(io_state), intent(inout) :: io     !< IO.
   integer(int32), intent(in)    :: key    !< Alias key.
   logical,        intent(in)    :: down   !< Down.
   real(c_float),  intent(in)    :: analog !< Analog value.

   io%key_down(key - KEY0) = down
   io%key_analog(key - KEY0) = analog
   endsubroutine set_alias

   pure function merged_mods(io) result(mods)
   !< `GetMergedModsFromKeys`: the modifiers down, from their reserved keys.
   type(io_state), intent(in) :: io   !< IO.
   integer(int32)             :: mods !< `ImGuiMod_*` flags.

   mods = 0_int32
   if (io%key_down(int(ImGuiKey_ReservedForModCtrl, int32) - KEY0)) mods = ior(mods, int(ImGuiMod_Ctrl, int32))
   if (io%key_down(int(ImGuiKey_ReservedForModShift, int32) - KEY0)) mods = ior(mods, int(ImGuiMod_Shift, int32))
   if (io%key_down(int(ImGuiKey_ReservedForModAlt, int32) - KEY0)) mods = ior(mods, int(ImGuiMod_Alt, int32))
   if (io%key_down(int(ImGuiKey_ReservedForModSuper, int32) - KEY0)) mods = ior(mods, int(ImGuiMod_Super, int32))
   endfunction merged_mods

   pure function potentially_char_input(chord, mac) result(yes)
   !< `IsKeyChordPotentiallyCharInput`: not with Ctrl without Alt (with macOS's behaviours, not with Ctrl); the keys
   !< that type a character.
   integer(int32), intent(in) :: chord !< Key and `ImGuiMod_*` flags.
   logical,        intent(in) :: mac   !< macOS's behaviours.
   logical                    :: yes   !< The chord may type a character.
   integer(int32)             :: mods  !< Its modifiers.
   integer(int32)             :: key   !< Its key.

   yes = .false.
   mods = iand(chord, int(ImGuiMod_Mask_, int32))
   if (iand(mods, int(ImGuiMod_Ctrl, int32)) /= 0_int32 .and. iand(mods, int(ImGuiMod_Alt, int32)) == 0_int32) return
   if (mac .and. iand(mods, int(ImGuiMod_Ctrl, int32)) /= 0_int32) return
   key = iand(chord, not(int(ImGuiMod_Mask_, int32)))
   if (key == int(ImGuiKey_None, int32)) return
   yes = (key >= ImGuiKey_0 .and. key <= ImGuiKey_9) .or. (key >= ImGuiKey_A .and. key <= ImGuiKey_Z) .or.          &
         (key >= ImGuiKey_Keypad0 .and. key <= ImGuiKey_Keypad9) .or. key == ImGuiKey_Tab .or.                       &
         key == ImGuiKey_Space .or. key == ImGuiKey_Apostrophe .or. key == ImGuiKey_Comma .or.                       &
         key == ImGuiKey_Minus .or. key == ImGuiKey_Period .or. key == ImGuiKey_Slash .or.                           &
         key == ImGuiKey_Semicolon .or. key == ImGuiKey_Equal .or. key == ImGuiKey_LeftBracket .or.                  &
         key == ImGuiKey_RightBracket .or. key == ImGuiKey_GraveAccent .or. key == ImGuiKey_KeypadDecimal .or.       &
         key == ImGuiKey_KeypadDivide .or. key == ImGuiKey_KeypadMultiply .or. key == ImGuiKey_KeypadSubtract .or.   &
         key == ImGuiKey_KeypadAdd .or. key == ImGuiKey_KeypadEqual
   endfunction potentially_char_input

   pure function latest_event(io, kind, arg) result(e)
   !< `FindLatestInputEvent`: the latest queued event of a type (of a button or a key with `arg` >= 0); 0 if none.
   type(io_state), intent(in) :: io   !< IO.
   integer(int32), intent(in) :: kind !< Event type.
   integer(int32), intent(in) :: arg  !< Button or key, or -1.
   integer(int32)             :: e    !< Event, or 0.

   do e = io%n_events, 1_int32, -1_int32
      if (io%ev_type(e) /= kind) cycle
      if ((kind == EV_KEY .or. kind == EV_MOUSE_BUTTON) .and. io%ev_arg(e) /= arg) cycle
      return
   enddo
   e = 0_int32
   endfunction latest_event

   function push_event(io, kind) result(e)
   !< A new event at the end of the queue (the queue grown when full).
   type(io_state), intent(inout) :: io   !< IO.
   integer(int32), intent(in)    :: kind !< Event type.
   integer(int32)                :: e    !< The event.
   integer(int32)                :: cap  !< Capacity.

   if (.not. allocated(io%ev_type)) then
      allocate(io%ev_type(QUEUE_FIRST), io%ev_arg(QUEUE_FIRST), io%ev_source(QUEUE_FIRST), io%ev_down(QUEUE_FIRST), &
               io%ev_x(QUEUE_FIRST), io%ev_y(QUEUE_FIRST))
   elseif (io%n_events >= size(io%ev_type, kind=int32)) then
      cap = 2_int32 * size(io%ev_type, kind=int32)
      call grow_int(io%ev_type, io%n_events, cap)
      call grow_int(io%ev_arg, io%n_events, cap)
      call grow_int(io%ev_source, io%n_events, cap)
      call grow_logical(io%ev_down, io%n_events, cap)
      call grow_real(io%ev_x, io%n_events, cap)
      call grow_real(io%ev_y, io%n_events, cap)
   endif
   io%n_events = io%n_events + 1_int32
   e = io%n_events
   io%ev_type(e) = kind
   io%ev_arg(e) = 0_int32
   io%ev_source(e) = IO_MOUSE_SOURCE_MOUSE
   io%ev_down(e) = .false.
   io%ev_x(e) = 0.0_c_float
   io%ev_y(e) = 0.0_c_float
   endfunction push_event

   subroutine push_char(io, c)
   !< A character appended to the frame's (`InputQueueCharacters`), the array grown when full.
   type(io_state), intent(inout) :: io !< IO.
   integer(int32), intent(in)    :: c  !< Code point.

   if (.not. allocated(io%chars)) then
      allocate(io%chars(QUEUE_FIRST))
   elseif (io%n_chars >= size(io%chars, kind=int32)) then
      call grow_int(io%chars, io%n_chars, 2_int32 * size(io%chars, kind=int32))
   endif
   io%n_chars = io%n_chars + 1_int32
   io%chars(io%n_chars) = c
   endsubroutine push_char

   subroutine grow_int(a, n, cap)
   !< An integer array grown to `cap`, its first `n` entries kept.
   integer(int32), allocatable, intent(inout) :: a(:)   !< Array.
   integer(int32),              intent(in)    :: n      !< Entries kept.
   integer(int32),              intent(in)    :: cap    !< New size.
   integer(int32), allocatable                :: tmp(:) !< Grown copy.
   integer(int32)                             :: k      !< Entry.

   allocate(tmp(cap))
   do k = 1_int32, n
      tmp(k) = a(k)
   enddo
   call move_alloc(tmp, a)
   endsubroutine grow_int

   subroutine grow_logical(a, n, cap)
   !< A logical array grown to `cap`, its first `n` entries kept.
   logical,        allocatable, intent(inout) :: a(:)   !< Array.
   integer(int32),              intent(in)    :: n      !< Entries kept.
   integer(int32),              intent(in)    :: cap    !< New size.
   logical,        allocatable                :: tmp(:) !< Grown copy.
   integer(int32)                             :: k      !< Entry.

   allocate(tmp(cap))
   do k = 1_int32, n
      tmp(k) = a(k)
   enddo
   call move_alloc(tmp, a)
   endsubroutine grow_logical

   subroutine grow_real(a, n, cap)
   !< A real array grown to `cap`, its first `n` entries kept.
   real(c_float),  allocatable, intent(inout) :: a(:)   !< Array.
   integer(int32),              intent(in)    :: n      !< Entries kept.
   integer(int32),              intent(in)    :: cap    !< New size.
   real(c_float),  allocatable                :: tmp(:) !< Grown copy.
   integer(int32)                             :: k      !< Entry.

   allocate(tmp(cap))
   do k = 1_int32, n
      tmp(k) = a(k)
   enddo
   call move_alloc(tmp, a)
   endsubroutine grow_real

   elemental function im_floor(f) result(r)
   !< `ImFloor(float)`: toward minus infinity through an `int`, as Dear ImGui's.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Floored.
   integer(int32)            :: t !< Truncated.

   t = int(f, int32)
   if (f >= 0.0_c_float .or. real(t, c_float) == f) then
      r = real(t, c_float)
   else
      r = real(t - 1_int32, c_float)
   endif
   endfunction im_floor

   pure function opt_true(flag) result(yes)
   !< An optional flag's value, false when absent.
   logical, intent(in), optional :: flag !< Flag.
   logical                       :: yes  !< Value.

   yes = .false.
   if (present(flag)) yes = flag
   endfunction opt_true
endmodule figure_ui_io
