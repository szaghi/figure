!< figure_ui_keys, the core's keyboard queries: keys pressed with repeat, their owners, shortcuts and their routes.
module figure_ui_keys
!< figure_ui_keys, the core's keyboard queries: keys pressed with repeat, their owners, shortcuts and their routes.
!<
!< szaghi/figure#15 P20, Implementation B of the core: Dear ImGui 1.93's keyboard queries (imgui.cpp, section
!< INPUTS), over the context's IO (`ctx%io`, figure_ui_io) and its keys' owners and routes (`ctx%keys`, an
!< `io_key_routing` updated by `NewFrame`):
!<
!< - `ui_is_key_down_ex`, `ui_is_key_pressed_ex`, `ui_is_key_released_ex` (`IsKeyDown`, `IsKeyPressed`,
!<   `IsKeyReleased` with an owner): a key pressed this frame, or repeating (`ImGuiInputFlags_Repeat`: the typematic
!<   delay and rate of the IO, or the navigation's rates; `RepeatUntil*`: the repeat stopped when the modifiers changed
!<   or another key was pressed since);
!< - `ui_key_test_owner`, `ui_key_set_owner`, `ui_key_get_owner`, `ui_key_set_owners_for_chord` (`TestKeyOwner`,
!<   `SetKeyOwner` with the lock flags, `GetKeyOwner`, `SetKeyOwnersForKeyChord`): the mouse buttons and wheels through
!<   the context's slots (figure_ui_context), the other named keys and the modifiers through `ctx%keys`;
!< - `ui_shortcut` (`Shortcut(key_chord, flags, owner_id)`) and `ui_set_shortcut_routing` (`SetShortcutRouting`):
!<   the route asked for the next frame with its score (`CalcRoutingScore`), the route of this frame tested, the key
!<   chord pressed (`ui_is_key_chord_pressed`, `IsKeyChordPressed`: the modifiers exactly), the modifiers then owned;
!<   a key that types a character is not a shortcut of another item while a text field is active
!<   (`IsKeyChordPotentiallyCharInput`).
!<
!< The routes' focus scopes are figure_ui_context's (`g.CurrentFocusScopeId`: each window its own scope, as `Begin`'s
!< `PushFocusScope`, and the scopes pushed inside it, a multi-selection's), scored along the focused scope's route
!< (`NavFocusRoute`: its scopes in the focused window, then its parents' for focus routes, P23). The text input (figure_ui_widgets_text) asks its shortcuts for the
!< active item, which scores above any focus route.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_cimgui_enums, only : ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Super, ImGuiMod_Mask_,              &
                                ImGuiKey_LeftCtrl, ImGuiKey_LeftShift, ImGuiKey_LeftAlt, ImGuiKey_LeftSuper,             &
                                ImGuiKey_RightCtrl, ImGuiKey_RightShift, ImGuiKey_RightAlt, ImGuiKey_RightSuper,         &
                                ImGuiKey_None, ImGuiKey_NamedKey_END, ImGuiKey_GamepadStart, ImGuiKey_Tab,               &
                                ImGuiKey_Space, ImGuiKey_Apostrophe, ImGuiKey_Comma, ImGuiKey_Minus, ImGuiKey_Period,    &
                                ImGuiKey_Slash, ImGuiKey_Semicolon, ImGuiKey_Equal, ImGuiKey_LeftBracket,                &
                                ImGuiKey_RightBracket, ImGuiKey_GraveAccent, ImGuiKey_KeypadDecimal,                     &
                                ImGuiKey_KeypadDivide, ImGuiKey_KeypadMultiply, ImGuiKey_KeypadSubtract,                 &
                                ImGuiKey_KeypadAdd, ImGuiKey_KeypadEqual, ImGuiKey_0, ImGuiKey_9, ImGuiKey_A, ImGuiKey_Z, &
                                ImGuiKey_Keypad0, ImGuiKey_Keypad9, ImGuiItemFlags_Disabled, ImGuiChildFlags_NavFlattened, &
                                ImGuiWindowFlags_ChildWindow, ImGuiInputFlags_Repeat, ImGuiInputFlags_RouteFocused,     &
                                ImGuiInputFlags_RouteGlobal, ImGuiInputFlags_RouteActive, ImGuiInputFlags_RouteAlways,   &
                                ImGuiInputFlags_RouteOverFocused, ImGuiInputFlags_RouteOverActive,                       &
                                ImGuiInputFlags_RouteUnlessBgFocused, ImGuiInputFlags_RouteFromRootWindow
use figure_ui_context
use figure_ui_io, only : io_key_index, io_keys_route

implicit none
private
public :: ui_is_key_down_ex, ui_is_key_pressed_ex, ui_is_key_released_ex, ui_is_key_chord_pressed
public :: ui_key_test_owner, ui_key_set_owner, ui_key_get_owner, ui_key_set_owners_for_chord
public :: ui_shortcut, ui_set_shortcut_routing, ui_key_may_be_char_input
public :: UI_INPUT_REPEAT_RATE_DEFAULT, UI_INPUT_REPEAT_RATE_NAV_MOVE, UI_INPUT_REPEAT_RATE_NAV_TWEAK
public :: UI_INPUT_REPEAT_UNTIL_RELEASE, UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE
public :: UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE_FROM_NONE, UI_INPUT_REPEAT_UNTIL_OTHER_KEY_PRESS
public :: UI_INPUT_LOCK_THIS_FRAME, UI_INPUT_LOCK_UNTIL_RELEASE

integer(int32), parameter :: UI_INPUT_REPEAT_RATE_DEFAULT = 2_int32      !< ImGuiInputFlags_RepeatRateDefault.
integer(int32), parameter :: UI_INPUT_REPEAT_RATE_NAV_MOVE = 4_int32     !< ImGuiInputFlags_RepeatRateNavMove.
integer(int32), parameter :: UI_INPUT_REPEAT_RATE_NAV_TWEAK = 8_int32    !< ImGuiInputFlags_RepeatRateNavTweak.
integer(int32), parameter :: UI_INPUT_REPEAT_UNTIL_RELEASE = 16_int32    !< ImGuiInputFlags_RepeatUntilRelease.
integer(int32), parameter :: UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE = 32_int32 !< ImGuiInputFlags_RepeatUntilKeyModsChange.
integer(int32), parameter :: UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE_FROM_NONE = 64_int32 !< ...KeyModsChangeFromNone.
integer(int32), parameter :: UI_INPUT_REPEAT_UNTIL_OTHER_KEY_PRESS = 128_int32 !< ImGuiInputFlags_RepeatUntilOtherKeyPress.
integer(int32), parameter :: UI_INPUT_LOCK_THIS_FRAME = 1048576_int32    !< ImGuiInputFlags_LockThisFrame.
integer(int32), parameter :: UI_INPUT_LOCK_UNTIL_RELEASE = 2097152_int32 !< ImGuiInputFlags_LockUntilRelease.
integer(int32), parameter :: REPEAT_RATE_MASK = 14_int32   !< ImGuiInputFlags_RepeatRateMask_.
integer(int32), parameter :: REPEAT_UNTIL_MASK = 240_int32 !< ImGuiInputFlags_RepeatUntilMask_.
integer(int32), parameter :: REPEAT_MASK = 255_int32       !< ImGuiInputFlags_RepeatMask_.
integer(int32), parameter :: ROUTE_TYPE_MASK = 15360_int32 !< ImGuiInputFlags_RouteTypeMask_ (Active, Focused, Global, Always).

contains
   ! keys

   pure function key_of_chord(chord) result(key)
   !< The key of a chord (a single modifier's reserved key when there is no key).
   integer(int32), intent(in) :: chord !< Key chord.
   integer(int32)             :: key   !< Key.

   key = iand(chord, not(int(ImGuiMod_Mask_, int32)))
   if (key == int(ImGuiKey_None, int32)) key = iand(chord, int(ImGuiMod_Mask_, int32))
   endfunction key_of_chord

   pure function fixup_key_chord(chord) result(c)
   !< `FixupKeyChord`: the modifier of a left or right modifier key added.
   integer(int32), intent(in) :: chord !< Key chord.
   integer(int32)             :: c     !< Chord.
   integer(int32)             :: key   !< Key.

   c = chord
   key = iand(chord, not(int(ImGuiMod_Mask_, int32)))
   if (key == ImGuiKey_LeftCtrl .or. key == ImGuiKey_RightCtrl) c = ior(c, int(ImGuiMod_Ctrl, int32))
   if (key == ImGuiKey_LeftShift .or. key == ImGuiKey_RightShift) c = ior(c, int(ImGuiMod_Shift, int32))
   if (key == ImGuiKey_LeftAlt .or. key == ImGuiKey_RightAlt) c = ior(c, int(ImGuiMod_Alt, int32))
   if (key == ImGuiKey_LeftSuper .or. key == ImGuiKey_RightSuper) c = ior(c, int(ImGuiMod_Super, int32))
   endfunction fixup_key_chord

   pure function is_keyboard_key(k) result(yes)
   !< `IsKeyboardKey` of a key's index (keyboard keys come before the gamepad's).
   integer(int32), intent(in) :: k   !< Key's index (`io_key_index`).
   logical                    :: yes !< A keyboard key.

   yes = k >= 0_int32 .and. k < int(ImGuiKey_GamepadStart, int32) - 512_int32
   endfunction is_keyboard_key

   pure function ui_key_may_be_char_input(key) result(yes)
   !< `KeysMayBeCharInput`: the keys that also type a character (digits, letters, the keypad's, punctuation, space,
   !< tab).
   integer(int32), intent(in) :: key !< Key.
   logical                    :: yes !< May type a character.

   yes = (key >= ImGuiKey_0 .and. key <= ImGuiKey_9) .or. (key >= ImGuiKey_A .and. key <= ImGuiKey_Z) .or. &
         (key >= ImGuiKey_Keypad0 .and. key <= ImGuiKey_Keypad9) .or. key == ImGuiKey_Tab .or. key == ImGuiKey_Space .or. &
         key == ImGuiKey_Apostrophe .or. key == ImGuiKey_Comma .or. key == ImGuiKey_Minus .or. key == ImGuiKey_Period .or. &
         key == ImGuiKey_Slash .or. key == ImGuiKey_Semicolon .or. key == ImGuiKey_Equal .or. &
         key == ImGuiKey_LeftBracket .or. key == ImGuiKey_RightBracket .or. key == ImGuiKey_GraveAccent .or. &
         key == ImGuiKey_KeypadDecimal .or. key == ImGuiKey_KeypadDivide .or. key == ImGuiKey_KeypadMultiply .or. &
         key == ImGuiKey_KeypadSubtract .or. key == ImGuiKey_KeypadAdd .or. key == ImGuiKey_KeypadEqual
   endfunction ui_key_may_be_char_input

   ! owners

   function ui_key_test_owner(ctx, key, owner) result(ok)
   !< `TestKeyOwner(key, owner_id)`: the owner may read the key (UI_OWNER_ANY: unless locked; UI_OWNER_NONE: no one
   !< owns it; an ID: it owns it or no one does).
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: key   !< Key or single modifier.
   integer(int32),   intent(in) :: owner !< Owner.
   logical                      :: ok    !< Readable.
   integer(int32)               :: k     !< Key's index.

   ok = .true.
   if (ui_key_slot(key) > 0_int32) then
      ok = ui_test_key_owner(ctx, ui_key_slot(key), owner)
      return
   endif
   k = io_key_index(key)
   if (k < 0_int32) return
   if (ctx%active_id_using_all_keys .and. owner /= ctx%active_id .and. owner /= UI_OWNER_ANY .and. is_keyboard_key(k)) then
      ok = .false.
      return
   endif
   if (owner == UI_OWNER_ANY) then
      ok = .not. ctx%keys%lock_this_frame(k)
      return
   endif
   if (ctx%keys%owner_curr(k) /= owner) then
      if (ctx%keys%lock_this_frame(k)) ok = .false.
      if (ctx%keys%owner_curr(k) /= UI_OWNER_NONE) ok = .false.
   endif
   endfunction ui_key_test_owner

   subroutine ui_key_set_owner(ctx, key, owner, flags)
   !< `SetKeyOwner(key, owner_id, flags)` (`UI_INPUT_LOCK_THIS_FRAME`, `UI_INPUT_LOCK_UNTIL_RELEASE`).
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in)           :: key   !< Key or single modifier.
   integer(int32),   intent(in)           :: owner !< Owner.
   integer(int32),   intent(in), optional :: flags !< Lock flags.
   integer(int32)                         :: k, f  !< Key's index, flags.

   f = 0_int32
   if (present(flags)) f = flags
   if (ui_key_slot(key) > 0_int32) then
      call ui_set_key_owner(ctx, ui_key_slot(key), owner)
      return
   endif
   k = io_key_index(key)
   if (k < 0_int32) return
   ctx%keys%owner_curr(k) = owner
   ctx%keys%owner_next(k) = owner
   ctx%keys%lock_until_release(k) = iand(f, UI_INPUT_LOCK_UNTIL_RELEASE) /= 0_int32
   ctx%keys%lock_this_frame(k) = iand(f, UI_INPUT_LOCK_THIS_FRAME) /= 0_int32 .or. ctx%keys%lock_until_release(k)
   endsubroutine ui_key_set_owner

   function ui_key_get_owner(ctx, key) result(owner)
   !< `GetKeyOwner(key)`.
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: key   !< Key or single modifier.
   integer(int32)               :: owner !< Owner (UI_OWNER_NONE: none).
   integer(int32)               :: k     !< Key's index.

   owner = UI_OWNER_NONE
   if (ui_key_slot(key) > 0_int32) then
      owner = ui_get_key_owner(ctx, ui_key_slot(key))
      return
   endif
   k = io_key_index(key)
   if (k < 0_int32) return
   owner = ctx%keys%owner_curr(k)
   if (ctx%active_id_using_all_keys .and. owner /= ctx%active_id .and. owner /= UI_OWNER_ANY .and. is_keyboard_key(k)) &
      owner = UI_OWNER_NONE
   endfunction ui_key_get_owner

   subroutine ui_key_set_owners_for_chord(ctx, chord, owner, flags)
   !< `SetKeyOwnersForKeyChord(key_chord, owner_id, flags)`: the chord's modifiers and key owned.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in)           :: chord !< Key chord.
   integer(int32),   intent(in)           :: owner !< Owner.
   integer(int32),   intent(in), optional :: flags !< Lock flags.
   integer(int32)                         :: f     !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   if (iand(chord, int(ImGuiMod_Ctrl, int32)) /= 0_int32) call ui_key_set_owner(ctx, int(ImGuiMod_Ctrl, int32), owner, f)
   if (iand(chord, int(ImGuiMod_Shift, int32)) /= 0_int32) call ui_key_set_owner(ctx, int(ImGuiMod_Shift, int32), owner, f)
   if (iand(chord, int(ImGuiMod_Alt, int32)) /= 0_int32) call ui_key_set_owner(ctx, int(ImGuiMod_Alt, int32), owner, f)
   if (iand(chord, int(ImGuiMod_Super, int32)) /= 0_int32) call ui_key_set_owner(ctx, int(ImGuiMod_Super, int32), owner, f)
   if (iand(chord, not(int(ImGuiMod_Mask_, int32))) /= 0_int32) &
      call ui_key_set_owner(ctx, iand(chord, not(int(ImGuiMod_Mask_, int32))), owner, f)
   endsubroutine ui_key_set_owners_for_chord

   ! queries

   function ui_is_key_down_ex(ctx, key, owner) result(down)
   !< `IsKeyDown(key, owner_id)`.
   type(ui_context), intent(in)           :: ctx   !< Context.
   integer(int32),   intent(in)           :: key   !< Key or single modifier.
   integer(int32),   intent(in), optional :: owner !< Owner (default UI_OWNER_ANY).
   logical                                :: down  !< Down.
   integer(int32)                         :: k, o  !< Key's index, owner.

   o = UI_OWNER_ANY
   if (present(owner)) o = owner
   down = .false.
   k = io_key_index(key)
   if (k < 0_int32) return
   if (.not. ctx%io%key_down(k)) return
   down = ui_key_test_owner(ctx, key, o)
   endfunction ui_is_key_down_ex

   function ui_is_key_released_ex(ctx, key, owner) result(released)
   !< `IsKeyReleased(key, owner_id)`.
   type(ui_context), intent(in)           :: ctx      !< Context.
   integer(int32),   intent(in)           :: key      !< Key or single modifier.
   integer(int32),   intent(in), optional :: owner    !< Owner (default UI_OWNER_ANY).
   logical                                :: released !< Released this frame.
   integer(int32)                         :: k, o     !< Key's index, owner.

   o = UI_OWNER_ANY
   if (present(owner)) o = owner
   released = .false.
   k = io_key_index(key)
   if (k < 0_int32) return
   if (ctx%io%key_down_duration_prev(k) < 0.0_c_float .or. ctx%io%key_down(k)) return
   released = ui_key_test_owner(ctx, key, o)
   endfunction ui_is_key_released_ex

   function ui_is_key_pressed_ex(ctx, key, flags_in, owner) result(pressed)
   !< `IsKeyPressed(key, flags, owner_id)`: pressed this frame, or repeating with `ImGuiInputFlags_Repeat`.
   type(ui_context), intent(in)           :: ctx      !< Context.
   integer(int32),   intent(in)           :: key      !< Key or single modifier.
   integer(int32),   intent(in), optional :: flags_in !< `ImGuiInputFlags` (repeat ones; default none).
   integer(int32),   intent(in), optional :: owner    !< Owner (default UI_OWNER_ANY).
   logical                                :: pressed  !< Pressed.
   integer(int32)                         :: k, o, f  !< Key's index, owner, flags.
   real(c_float)                          :: t, delay, rate !< Duration, repeat delay and rate.
   real(real64)                           :: key_pressed_time !< When the key was pressed [s].

   o = UI_OWNER_ANY
   if (present(owner)) o = owner
   f = 0_int32
   if (present(flags_in)) f = flags_in
   pressed = .false.
   k = io_key_index(key)
   if (k < 0_int32) return
   if (.not. ctx%io%key_down(k)) return
   t = ctx%io%key_down_duration(k)
   if (t < 0.0_c_float) return
   if (iand(f, ior(REPEAT_RATE_MASK, REPEAT_UNTIL_MASK)) /= 0_int32) f = ior(f, int(ImGuiInputFlags_Repeat, int32))
   pressed = t == 0.0_c_float
   if (.not. pressed .and. iand(f, int(ImGuiInputFlags_Repeat, int32)) /= 0_int32) then
      select case (iand(f, REPEAT_RATE_MASK))
      case (UI_INPUT_REPEAT_RATE_NAV_MOVE)
         delay = ctx%io%key_repeat_delay * 0.72_c_float
         rate = ctx%io%key_repeat_rate * 0.80_c_float
      case (UI_INPUT_REPEAT_RATE_NAV_TWEAK)
         delay = ctx%io%key_repeat_delay * 0.72_c_float
         rate = ctx%io%key_repeat_rate * 0.30_c_float
      case default
         delay = ctx%io%key_repeat_delay * 1.00_c_float
         rate = ctx%io%key_repeat_rate * 1.00_c_float
      endselect
      pressed = t > delay
      if (pressed) pressed = ui_calc_typematic_repeat_amount(t - ctx%io%delta_time, t, delay, rate) > 0_int32
      if (pressed .and. iand(f, REPEAT_UNTIL_MASK) /= 0_int32) then
         key_pressed_time = ctx%io%time - real(t, real64) + real(0.00001_c_float, real64)
         if (iand(f, UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE) /= 0_int32 .and. &
             ctx%keys%last_mods_change_time > key_pressed_time) pressed = .false.
         if (iand(f, UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE_FROM_NONE) /= 0_int32 .and. &
             ctx%keys%last_mods_change_from_none_time > key_pressed_time) pressed = .false.
         if (iand(f, UI_INPUT_REPEAT_UNTIL_OTHER_KEY_PRESS) /= 0_int32 .and. &
             ctx%keys%last_keyboard_key_press_time > key_pressed_time) pressed = .false.
      endif
   endif
   if (.not. pressed) return
   pressed = ui_key_test_owner(ctx, key, o)
   endfunction ui_is_key_pressed_ex

   function ui_is_key_chord_pressed(ctx, chord_in, flags, owner) result(pressed)
   !< `IsKeyChordPressed(key_chord, flags, owner_id)`: the chord's modifiers held exactly, its key pressed.
   type(ui_context), intent(in)           :: ctx      !< Context.
   integer(int32),   intent(in)           :: chord_in !< Key chord.
   integer(int32),   intent(in), optional :: flags    !< `ImGuiInputFlags` (repeat ones).
   integer(int32),   intent(in), optional :: owner    !< Owner (default UI_OWNER_ANY).
   logical                                :: pressed  !< Pressed.
   integer(int32)                         :: chord, f, o !< Chord, flags, owner.

   f = 0_int32
   if (present(flags)) f = flags
   o = UI_OWNER_ANY
   if (present(owner)) o = owner
   pressed = .false.
   chord = fixup_key_chord(chord_in)
   if (ctx%io%key_mods /= iand(chord, int(ImGuiMod_Mask_, int32))) return
   pressed = ui_is_key_pressed_ex(ctx, key_of_chord(chord), iand(f, REPEAT_MASK), o)
   endfunction ui_is_key_chord_pressed

   ! shortcuts

   function focus_scope(ctx) result(id)
   !< `g.CurrentFocusScopeId`: the last scope pushed in the current window (a multi-selection's), else the window's own
   !< (its ID, its parent's for a navigation-flattened child): figure_ui_context's `ui_current_focus_scope` (P23).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: id  !< Focus scope.

   id = ui_current_focus_scope(ctx)
   endfunction focus_scope

   function routing_score(ctx, scope, owner, flags) result(score)
   !< `CalcRoutingScore(focus_scope_id, owner_id, flags)`: 0 never; 1 global; 100-199 focused (by the distance of the
   !< scope from the focused window); 200 global over focused; 300 the active item; 400 global over active; 500-599
   !< focused over active.
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: scope !< Focus scope.
   integer(int32),   intent(in) :: owner !< Owner.
   integer(int32),   intent(in) :: flags !< `ImGuiInputFlags`.
   integer(int32)               :: score !< Score.
   integer(int32)               :: k     !< Index in the focus route.

   score = 0_int32
   if (iand(flags, int(ImGuiInputFlags_RouteFocused, int32)) /= 0_int32) then
      if (owner /= 0_int32 .and. ctx%active_id == owner) then
         score = 300_int32
         return
      endif
      if (scope == 0_int32) return
      do k = 1_int32, ctx%n_nav_focus_route ! the focused scope's route, innermost first (P23: `NavFocusRoute`)
         if (ctx%nav_focus_route(k) == scope) then
            if (iand(flags, int(ImGuiInputFlags_RouteOverActive, int32)) /= 0_int32) then
               score = 599_int32 - (k - 1_int32)
            else
               score = 199_int32 - (k - 1_int32)
            endif
            return
         endif
      enddo
   elseif (iand(flags, int(ImGuiInputFlags_RouteActive, int32)) /= 0_int32) then
      if (owner /= 0_int32 .and. ctx%active_id == owner) score = 300_int32
   elseif (iand(flags, int(ImGuiInputFlags_RouteGlobal, int32)) /= 0_int32) then
      if (iand(flags, int(ImGuiInputFlags_RouteOverActive, int32)) /= 0_int32) then
         score = 400_int32
      elseif (owner /= 0_int32 .and. ctx%active_id == owner) then
         score = 300_int32
      elseif (iand(flags, int(ImGuiInputFlags_RouteOverFocused, int32)) /= 0_int32) then
         score = 200_int32
      else
         score = 1_int32
      endif
   endif
   endfunction routing_score

   function ui_set_shortcut_routing(ctx, chord_in, flags_in, owner) result(granted)
   !< `SetShortcutRouting(key_chord, flags, owner_id)`: the route asked for the next frame (when the score beats the
   !< others'), true when the route is this owner's this frame.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: chord_in !< Key chord.
   integer(int32),   intent(in)    :: flags_in !< `ImGuiInputFlags`.
   integer(int32),   intent(in)    :: owner    !< Owner (an ID).
   logical                         :: granted  !< Routed to the owner this frame.
   integer(int32)                  :: chord, flags, key, k, e, score, scope !< Chord, flags, key, index, entry, ...

   granted = .false.
   flags = flags_in
   if (iand(flags, ROUTE_TYPE_MASK) == 0_int32) flags = ior(flags, ior(ior(int(ImGuiInputFlags_RouteGlobal, int32), &
                                                       int(ImGuiInputFlags_RouteOverFocused, int32)), &
                                                       int(ImGuiInputFlags_RouteOverActive, int32)))
   chord = fixup_key_chord(chord_in)
   if (iand(flags, int(ImGuiInputFlags_RouteUnlessBgFocused, int32)) /= 0_int32 .and. ctx%nav_window == 0_int32) return
   if (iand(flags, int(ImGuiInputFlags_RouteAlways, int32)) /= 0_int32) then
      granted = .true.
      return
   endif
   key = key_of_chord(chord)
   if (ctx%active_id /= 0_int32 .and. ctx%active_id /= owner) then
      if (iand(flags, int(ImGuiInputFlags_RouteActive, int32)) /= 0_int32) return
      if (ctx%want_text_input .and. chord_may_be_char_input(chord, ctx%io%config_mac_osx_behaviors)) return
      if (iand(flags, int(ImGuiInputFlags_RouteOverActive, int32)) == 0_int32 .and. ctx%active_id_using_all_keys) then
         if (is_keyboard_key(io_key_index(key))) return
      endif
   endif
   scope = focus_scope(ctx)
   if (iand(flags, int(ImGuiInputFlags_RouteFromRootWindow, int32)) /= 0_int32 .and. ctx%current_window > 0_int32) &
      scope = ctx%windows(ctx%windows(ctx%current_window)%root)%id
   score = routing_score(ctx, scope, owner, flags)
   if (score == 0_int32) return
   k = io_key_index(key)
   if (k < 0_int32) return
   e = io_keys_route(ctx%keys, k, iand(chord, int(ImGuiMod_Mask_, int32)))
   if (score > ctx%keys%rt_score_next(e)) then
      ctx%keys%rt_next(e) = owner
      ctx%keys%rt_score_next(e) = score
   endif
   granted = ctx%keys%rt_curr(e) == owner
   endfunction ui_set_shortcut_routing

   function chord_may_be_char_input(chord, mac) result(yes)
   !< `IsKeyChordPotentiallyCharInput`: a chord without Ctrl (or with Ctrl and Alt, AltGr, but not with macOS's
   !< behaviours) whose key types a character.
   integer(int32), intent(in) :: chord !< Key chord.
   logical,        intent(in) :: mac   !< macOS's behaviours (`io%config_mac_osx_behaviors`).
   logical                    :: yes   !< May type a character.
   integer(int32)             :: mods  !< Modifiers.

   yes = .false.
   mods = iand(chord, int(ImGuiMod_Mask_, int32))
   if (iand(mods, int(ImGuiMod_Ctrl, int32)) /= 0_int32 .and. iand(mods, int(ImGuiMod_Alt, int32)) == 0_int32) return
   if (mac .and. iand(mods, int(ImGuiMod_Ctrl, int32)) /= 0_int32) return
   if (iand(chord, not(int(ImGuiMod_Mask_, int32))) == int(ImGuiKey_None, int32)) return
   yes = ui_key_may_be_char_input(iand(chord, not(int(ImGuiMod_Mask_, int32))))
   endfunction chord_may_be_char_input

   function ui_shortcut(ctx, chord, flags_in, owner_in) result(pressed)
   !< `Shortcut(key_chord, flags, owner_id)`: the chord's route asked (`RouteFocused` by default), and true when it is
   !< this owner's this frame and the chord is pressed (repeating with `ImGuiInputFlags_Repeat`, until the modifiers
   !< change); the chord's modifiers are then owned.
   type(ui_context), intent(inout)        :: ctx      !< Context.
   integer(int32),   intent(in)           :: chord    !< Key chord.
   integer(int32),   intent(in), optional :: flags_in !< `ImGuiInputFlags` (default none).
   integer(int32),   intent(in), optional :: owner_in !< Owner (default UI_OWNER_ANY: the current focus scope).
   logical                                :: pressed  !< Pressed.
   integer(int32)                         :: flags, owner !< Flags, owner.

   pressed = .false.
   flags = 0_int32
   if (present(flags_in)) flags = flags_in
   owner = UI_OWNER_ANY
   if (present(owner_in)) owner = owner_in
   if (iand(flags, ROUTE_TYPE_MASK) == 0_int32) flags = ior(flags, int(ImGuiInputFlags_RouteFocused, int32))
   if (owner == UI_OWNER_ANY .or. owner == UI_OWNER_NONE) owner = focus_scope(ctx)
   if (iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32) return
   if (.not. ui_set_shortcut_routing(ctx, chord, flags, owner)) return
   if (iand(flags, int(ImGuiInputFlags_Repeat, int32)) /= 0_int32 .and. iand(flags, REPEAT_UNTIL_MASK) == 0_int32) &
      flags = ior(flags, UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE)
   if (.not. ui_is_key_chord_pressed(ctx, chord, flags, owner)) return
   call ui_key_set_owners_for_chord(ctx, iand(chord, int(ImGuiMod_Mask_, int32)), owner)
   pressed = .true.
   endfunction ui_shortcut
endmodule figure_ui_keys
