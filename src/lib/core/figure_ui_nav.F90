!< figure_ui_nav, the core's keyboard navigation calls of the widgets and the program: item shortcuts, arrow tweaks.
module figure_ui_nav
!< figure_ui_nav, the core's keyboard navigation calls of the widgets and the program: item shortcuts, arrow tweaks.
!<
!< szaghi/figure#15 P23, Implementation B of the core. The frame's navigation (`NavUpdate`, `NavEndFrame`) is
!< figure_ui_nav_update's, the requests and their scoring figure_ui_context's (`ItemAdd`'s `NavProcessItem`, the focus
!< API: `SetKeyboardFocusHere`, `FocusItem`, `ActivateItemByID`); this module holds what the widgets and the program
!< call over figure_ui_keys:
!<
!< - `ui_set_next_item_shortcut` (`SetNextItemShortcut(key_chord, flags)`): the next item owns a key chord through a
!<   route; `ItemAdd` calls `item_handle_shortcut` (`ItemHandleShortcut`, through the context's hook): the chord pressed
!<   activates the item (`NavActivateId` with `FromShortcut`, the item highlighted a short while), its tooltip may show it.
!< - `ui_get_nav_tweak_pressed_amount` (`GetNavTweakPressedAmount(axis)`): the arrows' presses with the navigation's
!<   tweak repeat rate, the sliders' and drags' keyboard steps; `ui_get_key_pressed_amount` (`GetKeyPressedAmount`).
!< - FIGURE's glue of `native/figure_native.cpp` for figure_menu's keyboard shortcuts: `ui_fig_parse_chord` (a chord
!<   from its name, `'ctrl+s'`, `'ctrl+shift+f5'`: `parse_chord`, `key_by_name`), `ui_fig_shortcut` (`fig_shortcut`:
!<   the scopes 'focused', 'global', 'item', 'always'; a text field being edited keeps the plain keys of a 'focused'
!<   chord) and `ui_fig_set_next_item_shortcut` (`fig_set_next_item_shortcut`, with the tooltip flag).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_UpArrow, ImGuiKey_DownArrow,         &
                                ImGuiKey_A, ImGuiKey_0, ImGuiKey_F1, ImGuiKey_F24, ImGuiKey_Enter,       &
                                ImGuiKey_Tab, ImGuiKey_Backspace, ImGuiKey_Delete, ImGuiKey_Escape, ImGuiKey_Space,   &
                                ImGuiKey_Home, ImGuiKey_End, ImGuiKey_PageUp, ImGuiKey_PageDown, ImGuiKey_None,       &
                                ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Super, ImGuiMod_Mask_,         &
                                ImGuiInputFlags_Tooltip, ImGuiInputFlags_Repeat, ImGuiInputFlags_RouteGlobal,        &
                                ImGuiInputFlags_RouteOverFocused, ImGuiInputFlags_RouteActive,                       &
                                ImGuiInputFlags_RouteFocused,                                                         &
                                ImGuiItemFlags_Disabled
use figure_cimgui_enums, only : ImGuiHoveredFlags_DelayNormal, ImGuiHoveredFlags_ForTooltip, ImGuiKey_LeftAlt,        &
                                ImGuiKey_LeftCtrl, ImGuiKey_LeftShift, ImGuiKey_LeftSuper, ImGuiKey_NamedKey_BEGIN,      &
                                ImGuiKey_NamedKey_END, ImGuiKey_ReservedForModAlt, ImGuiKey_ReservedForModCtrl,         &
                                ImGuiKey_ReservedForModShift, ImGuiKey_ReservedForModSuper, ImGuiKey_RightAlt,          &
                                ImGuiKey_RightCtrl, ImGuiKey_RightShift, ImGuiKey_RightSuper
use figure_ui_context
use figure_ui_io, only : io_key_index
use figure_ui_keys, only : ui_shortcut, ui_is_key_down_ex, ui_is_key_chord_pressed, UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE
use figure_ui_window, only : ui_set_tooltip

implicit none
private
public :: ui_set_next_item_shortcut, ui_get_nav_tweak_pressed_amount, ui_get_key_pressed_amount
public :: ui_fig_parse_chord, ui_fig_shortcut, ui_fig_set_next_item_shortcut
public :: ui_get_key_chord_name
public :: UI_ISF_HAS_SHORTCUT

integer(int32), parameter :: UI_ISF_HAS_SHORTCUT = 1024_int32     !< ImGuiItemStatusFlags_HasShortcut.
integer(int32), parameter :: SUPPORTED_BY_SHORTCUT = 261375_int32 !< ImGuiInputFlags_SupportedByShortcut (the repeats'
                                                                 !< and the routes' bits).
! `GKeyNames`: the named keys' names, from ImGuiKey_NamedKey_BEGIN
character(len=18), parameter :: KEY_NAMES(0:154) = [character(len=18) :: &
   'Tab', 'LeftArrow', 'RightArrow', 'UpArrow', 'DownArrow', 'PageUp', 'PageDown', 'Home', 'End', 'Insert', &
   'Delete', 'Backspace', 'Space', 'Enter', 'Escape', 'LeftCtrl', 'LeftShift', 'LeftAlt', 'LeftSuper', &
   'RightCtrl', 'RightShift', 'RightAlt', 'RightSuper', 'Menu', '0', '1', '2', '3', '4', '5', '6', '7', '8', &
   '9', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S', 'T', &
   'U', 'V', 'W', 'X', 'Y', 'Z', 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11', 'F12', &
   'F13', 'F14', 'F15', 'F16', 'F17', 'F18', 'F19', 'F20', 'F21', 'F22', 'F23', 'F24', 'Apostrophe', 'Comma', &
   'Minus', 'Period', 'Slash', 'Semicolon', 'Equal', 'LeftBracket', 'Backslash', 'RightBracket', &
   'GraveAccent', 'CapsLock', 'ScrollLock', 'NumLock', 'PrintScreen', 'Pause', 'Keypad0', 'Keypad1', &
   'Keypad2', 'Keypad3', 'Keypad4', 'Keypad5', 'Keypad6', 'Keypad7', 'Keypad8', 'Keypad9', 'KeypadDecimal', &
   'KeypadDivide', 'KeypadMultiply', 'KeypadSubtract', 'KeypadAdd', 'KeypadEnter', 'KeypadEqual', 'AppBack', &
   'AppForward', 'Oem102', 'GamepadStart', 'GamepadBack', 'GamepadFaceLeft', 'GamepadFaceRight', &
   'GamepadFaceUp', 'GamepadFaceDown', 'GamepadDpadLeft', 'GamepadDpadRight', 'GamepadDpadUp', &
   'GamepadDpadDown', 'GamepadL1', 'GamepadR1', 'GamepadL2', 'GamepadR2', 'GamepadL3', 'GamepadR3', &
   'GamepadLStickLeft', 'GamepadLStickRight', 'GamepadLStickUp', 'GamepadLStickDown', 'GamepadRStickLeft', &
   'GamepadRStickRight', 'GamepadRStickUp', 'GamepadRStickDown', 'MouseLeft', 'MouseRight', 'MouseMiddle', &
   'MouseX1', 'MouseX2', 'MouseWheelX', 'MouseWheelY', 'ModCtrl', 'ModShift', 'ModAlt', 'ModSuper']

contains
   ! item shortcuts

   subroutine ui_set_next_item_shortcut(ctx, chord, flags)
   !< `SetNextItemShortcut(key_chord, flags)`: the next item owns a key chord (pressing it activates the item).
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in)           :: chord !< Key chord.
   integer(int32),   intent(in), optional :: flags !< `ImGuiInputFlags` (routes, repeat, `Tooltip`; default none).

   ctx%next_item_has = ior(ctx%next_item_has, UI_NID_HAS_SHORTCUT)
   ctx%next_item_shortcut = chord
   ctx%next_item_shortcut_flags = 0_int32
   if (present(flags)) ctx%next_item_shortcut_flags = flags
   ctx%item_shortcut_hook => item_handle_shortcut
   ctx%item_shortcut_tooltip_hook => item_shortcut_tooltip
   endsubroutine ui_set_next_item_shortcut

   subroutine item_handle_shortcut(ctx, id)
   !< `ItemHandleShortcut(id)`, called by `ItemAdd`: the chord routed to the item and pressed activates it (as a
   !< keyboard activation from afar: `NavActivateId`, `PreferInput`, `FromShortcut`; highlighted a short while).
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: id    !< Item ID.
   integer(int32)                  :: flags !< Shortcut flags.

   flags = ctx%next_item_shortcut_flags
   if (iand(ctx%last_item_flags, ImGuiItemFlags_Disabled) /= 0_int32) return
   if (iand(flags, int(ImGuiInputFlags_Tooltip, int32)) /= 0_int32) then
      ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HAS_SHORTCUT)
      ctx%last_item_shortcut = ctx%next_item_shortcut
   endif
   if (.not. ui_shortcut(ctx, ctx%next_item_shortcut, iand(flags, SUPPORTED_BY_SHORTCUT), id)) return
   if (ctx%nav_activate_id /= 0_int32) return
   ctx%nav_activate_id = id
   ctx%nav_activate_flags = ior(UI_ACTIVATE_PREFER_INPUT, UI_ACTIVATE_FROM_SHORTCUT)
   ctx%nav_activate_down_id = id
   ctx%nav_activate_pressed_id = id
   call ui_nav_highlight_activated(ctx, id)
   endsubroutine item_handle_shortcut

   subroutine item_shortcut_tooltip(ctx, id)
   !< `ItemHoverable(bb, id, item_flags)`'s display of the shortcut (only with the mouse), called for the last item: an
   !< item whose shortcut asked for a tooltip (`HasShortcut`), not active, hovered for a tooltip after the normal delay
   !< shows its chord's name (`SetTooltip("%s", GetKeyChordName(LastItemData.Shortcut))`).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Item ID.

   if (id /= ctx%last_item_id .or. iand(ctx%last_item_status, UI_ISF_HAS_SHORTCUT) == 0_int32) return
   if (ctx%active_id == id) return
   if (ui_is_item_hovered(ctx, ior(int(ImGuiHoveredFlags_ForTooltip, int32), int(ImGuiHoveredFlags_DelayNormal, int32)))) &
      call ui_set_tooltip(ctx, ui_get_key_chord_name(ctx%last_item_shortcut))
   endsubroutine item_shortcut_tooltip

   pure function ui_get_key_chord_name(chord_in) result(name)
   !< `GetKeyChordName(key_chord)`: the modifiers' names joined by `+`, then the key's (`GetKeyName`); a left or right
   !< modifier key without its own modifier ("Ctrl+LeftShift"); a chord of modifiers only without the trailing `+`.
   integer(int32), intent(in)    :: chord_in !< Key chord.
   character(len=:), allocatable :: name     !< Its name.
   character(len=64)             :: buf      !< The name being built.
   integer(int32)                :: n        !< Its length.
   integer(int32)                :: chord    !< The chord, a left or right modifier key's own modifier removed.
   integer(int32)                :: key      !< Its key.

   chord = chord_in
   key = iand(chord, not(int(ImGuiMod_Mask_, int32)))
   if (key >= ImGuiKey_LeftCtrl .and. key <= ImGuiKey_RightSuper) chord = iand(chord, not(mod_for_lr_mod_key(key)))
   buf = ''
   n = 0_int32
   if (iand(chord, int(ImGuiMod_Ctrl, int32)) /= 0_int32) call put(buf, n, 'Ctrl+')
   if (iand(chord, int(ImGuiMod_Shift, int32)) /= 0_int32) call put(buf, n, 'Shift+')
   if (iand(chord, int(ImGuiMod_Alt, int32)) /= 0_int32) call put(buf, n, 'Alt+')
   if (iand(chord, int(ImGuiMod_Super, int32)) /= 0_int32) call put(buf, n, 'Super+')
   if (key /= ImGuiKey_None .or. chord == ImGuiKey_None) call put(buf, n, trim(key_name(key)))
   if (key == ImGuiKey_None .and. chord /= 0_int32 .and. n > 0_int32) n = n - 1_int32 ! the trailing '+'
   name = buf(1:n)
   contains
      pure subroutine put(b, m, text)
      !< `text` appended to the name `b(1:m)`.
      character(len=*), intent(inout) :: b    !< The name being built.
      integer(int32),   intent(inout) :: m    !< Its length.
      character(len=*), intent(in)    :: text !< Text.

      b(m + 1_int32:m + len(text, int32)) = text
      m = m + len(text, int32)
      endsubroutine put
   endfunction ui_get_key_chord_name

   pure function key_name(key_in) result(name)
   !< `GetKeyName(key)`: "None", a named key's (a modifier flag as its reserved key), else "Unknown".
   integer(int32), intent(in) :: key_in !< Key.
   character(len=18)          :: name   !< Its name.
   integer(int32)             :: key    !< The key, a modifier flag converted (`ConvertSingleModFlagToKey`).

   key = key_in
   if (key == ImGuiKey_None) then
      name = 'None'
      return
   endif
   if (key == ImGuiMod_Ctrl) key = ImGuiKey_ReservedForModCtrl
   if (key == ImGuiMod_Shift) key = ImGuiKey_ReservedForModShift
   if (key == ImGuiMod_Alt) key = ImGuiKey_ReservedForModAlt
   if (key == ImGuiMod_Super) key = ImGuiKey_ReservedForModSuper
   if (key < ImGuiKey_NamedKey_BEGIN .or. key >= ImGuiKey_NamedKey_END) then
      name = 'Unknown'
   else
      name = KEY_NAMES(key - ImGuiKey_NamedKey_BEGIN)
   endif
   endfunction key_name

   pure function mod_for_lr_mod_key(key) result(m)
   !< `GetModForLRModKey(key)`: the modifier of a left or right modifier key (`ImGuiMod_None` for another key).
   integer(int32), intent(in) :: key !< Key.
   integer(int32)             :: m   !< Modifier.

   m = 0_int32
   if (key == ImGuiKey_LeftCtrl .or. key == ImGuiKey_RightCtrl) m = ImGuiMod_Ctrl
   if (key == ImGuiKey_LeftShift .or. key == ImGuiKey_RightShift) m = ImGuiMod_Shift
   if (key == ImGuiKey_LeftAlt .or. key == ImGuiKey_RightAlt) m = ImGuiMod_Alt
   if (key == ImGuiKey_LeftSuper .or. key == ImGuiKey_RightSuper) m = ImGuiMod_Super
   endfunction mod_for_lr_mod_key

   ! arrow tweaks

   function ui_get_key_pressed_amount(ctx, key, repeat_delay, repeat_rate) result(amount)
   !< `GetKeyPressedAmount(key, repeat_delay, repeat_rate)`: the key's presses this frame (repeats included).
   type(ui_context), intent(in) :: ctx          !< Context.
   integer(int32),   intent(in) :: key          !< Key.
   real(c_float),    intent(in) :: repeat_delay !< Repeat delay [s].
   real(c_float),    intent(in) :: repeat_rate  !< Repeat rate [s].
   integer(int32)               :: amount       !< Presses.
   integer(int32)               :: k            !< Key's index.
   real(c_float)                :: t            !< Down duration [s].

   amount = 0_int32
   k = io_key_index(key)
   if (k < 0_int32) return
   if (.not. ctx%io%key_down(k)) return
   t = ctx%io%key_down_duration(k)
   amount = ui_calc_typematic_repeat_amount(t - ctx%io%delta_time, t, repeat_delay, repeat_rate)
   endfunction ui_get_key_pressed_amount

   function ui_get_nav_tweak_pressed_amount(ctx, axis) result(amount)
   !< `GetNavTweakPressedAmount(axis)`: the arrows' presses on an axis (more minus less, 0 with both held) at the
   !< navigation's tweak repeat rate (`RepeatRateNavTweak`: the delay times 0.72, the rate times 0.30).
   type(ui_context), intent(in) :: ctx    !< Context.
   integer(int32),   intent(in) :: axis   !< Axis (0: x, 1: y; `ImGuiAxis`).
   real(c_float)                :: amount !< Presses.
   real(c_float)                :: delay  !< Repeat delay [s].
   real(c_float)                :: rate   !< Repeat rate [s].
   integer(int32)               :: less   !< Key toward less.
   integer(int32)               :: more   !< Key toward more.

   delay = ctx%io%key_repeat_delay * 0.72_c_float
   rate = ctx%io%key_repeat_rate * 0.30_c_float
   if (axis == 0_int32) then
      less = ImGuiKey_LeftArrow
      more = ImGuiKey_RightArrow
   else
      less = ImGuiKey_UpArrow
      more = ImGuiKey_DownArrow
   endif
   amount = real(ui_get_key_pressed_amount(ctx, more, delay, rate), c_float) - &
            real(ui_get_key_pressed_amount(ctx, less, delay, rate), c_float)
   if (amount /= 0.0_c_float .and. ui_is_key_down_ex(ctx, less) .and. ui_is_key_down_ex(ctx, more)) amount = 0.0_c_float
   endfunction ui_get_nav_tweak_pressed_amount

   ! FIGURE's glue (native/figure_native.cpp)

   function key_by_name(n) result(key)
   !< `key_by_name`: a key or a modifier by FIGURE's name (`a`-`z`, `0`-`9`, `f1`-`f12`, `enter`, `tab`, `backspace`,
   !< `delete`, `escape`, `space`, `left`, `right`, `up`, `down`, `home`, `end`, `pageup`, `pagedown`, `ctrl`, `shift`,
   !< `alt`, `super`); `ImGuiKey_None` when unknown.
   character(len=*), intent(in) :: n   !< Name.
   integer(int32)               :: key !< Key.
   integer(int32)               :: c   !< A character's code.
   integer(int32)               :: k   !< Function key's number.
   integer(int32)               :: ios !< Read status.

   key = ImGuiKey_None
   if (len(n) == 1) then
      c = iachar(n(1:1))
      if (c >= iachar('a') .and. c <= iachar('z')) key = ImGuiKey_A + (c - iachar('a'))
      if (c >= iachar('0') .and. c <= iachar('9')) key = ImGuiKey_0 + (c - iachar('0'))
      if (key /= ImGuiKey_None) return
   endif
   if (len(n) >= 2 .and. len(n) <= 3) then
      if (n(1:1) == 'f' .and. verify(n(2:), '0123456789') == 0) then
         read(n(2:), *, iostat=ios) k
         if (ios == 0 .and. k >= 1_int32 .and. k <= 12_int32) then
            key = ImGuiKey_F1 + (k - 1_int32)
            return
         endif
      endif
   endif
   select case (n)
   case ('enter') ; key = ImGuiKey_Enter
   case ('tab') ; key = ImGuiKey_Tab
   case ('backspace') ; key = ImGuiKey_Backspace
   case ('delete') ; key = ImGuiKey_Delete
   case ('escape') ; key = ImGuiKey_Escape
   case ('space') ; key = ImGuiKey_Space
   case ('left') ; key = ImGuiKey_LeftArrow
   case ('right') ; key = ImGuiKey_RightArrow
   case ('up') ; key = ImGuiKey_UpArrow
   case ('down') ; key = ImGuiKey_DownArrow
   case ('home') ; key = ImGuiKey_Home
   case ('end') ; key = ImGuiKey_End
   case ('pageup') ; key = ImGuiKey_PageUp
   case ('pagedown') ; key = ImGuiKey_PageDown
   case ('ctrl') ; key = ImGuiMod_Ctrl
   case ('shift') ; key = ImGuiMod_Shift
   case ('alt') ; key = ImGuiMod_Alt
   case ('super') ; key = ImGuiMod_Super
   endselect
   endfunction key_by_name

   function ui_fig_parse_chord(s, chord) result(ok)
   !< `parse_chord`: a key chord from its name, modifiers and one key joined by `+` (`'ctrl+s'`, `'escape'`).
   character(len=*), intent(in)  :: s     !< Name.
   integer(int32),   intent(out) :: chord !< Key chord.
   logical                       :: ok    !< Read (false: an unknown key, more than one key, or no key).
   integer(int32)                :: mods  !< Modifiers.
   integer(int32)                :: key   !< Key.
   integer(int32)                :: k     !< A part's key.
   integer(int32)                :: a, b  !< A part's bounds.

   ok = .false.
   chord = 0_int32
   mods = 0_int32
   key = ImGuiKey_None
   a = 1_int32
   do
      b = index(s(a:), '+', kind=int32)
      if (b == 0_int32) then
         b = len(s, kind=int32) + 1_int32
      else
         b = a + b - 1_int32
      endif
      k = key_by_name(s(a:b - 1_int32))
      if (k == ImGuiKey_None) return
      if (iand(k, int(ImGuiMod_Mask_, int32)) /= 0_int32) then
         mods = ior(mods, k)
      else
         if (key /= ImGuiKey_None) return
         key = k
      endif
      a = b + 1_int32
      if (a > len(s, kind=int32) + 1_int32) exit
      if (b > len(s, kind=int32)) exit
   enddo
   if (key == ImGuiKey_None) return
   chord = ior(mods, key)
   ok = .true.
   endfunction ui_fig_parse_chord

   function shortcut_route(ctx, scope) result(flags)
   !< `shortcut_route`: a scope's routing flags ('focused': the focus route, or the global route of lowest priority
   !< outside every window; 'global': over the focused ones; 'item': the active item's).
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: scope !< Scope (0 focused, 1 global, 2 item).
   integer(int32)               :: flags !< `ImGuiInputFlags`.
   logical                      :: fallback !< In the fallback window.

   if (scope == 1_int32) then
      flags = ior(int(ImGuiInputFlags_RouteGlobal, int32), int(ImGuiInputFlags_RouteOverFocused, int32))
      return
   endif
   if (scope == 2_int32) then
      flags = ImGuiInputFlags_RouteActive
      return
   endif
   fallback = .false.
   if (ctx%current_window > 0_int32) fallback = ctx%windows(ctx%current_window)%is_fallback_window
   flags = ImGuiInputFlags_RouteFocused
   if (fallback) flags = ImGuiInputFlags_RouteGlobal
   endfunction shortcut_route

   pure function shortcut_held_by_text(ctx, chord) result(held)
   !< `shortcut_held_by_text`: while a text field is edited, a 'focused' chord of a key alone or with Shift (not F1-F24).
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: chord !< Key chord.
   logical                      :: held  !< Kept by the text field.
   integer(int32)               :: key   !< Key.

   held = .false.
   if (.not. ctx%want_text_input) return
   if (iand(chord, ior(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiMod_Alt, int32)), int(ImGuiMod_Super, int32))) /= 0_int32) &
      return
   key = iand(chord, not(int(ImGuiMod_Mask_, int32)))
   held = .not. (key >= ImGuiKey_F1 .and. key <= ImGuiKey_F24)
   endfunction shortcut_held_by_text

   function scope_of(scope, routed_only) result(sc)
   !< `parse_shortcut_scope`: 0 'focused', 1 'global', 2 'item', 3 'always' (-1: unknown; 'item' and 'always' only for a
   !< shortcut call).
   character(len=*), intent(in) :: scope       !< Scope's name.
   logical,          intent(in) :: routed_only !< Only the routed scopes.
   integer(int32)               :: sc          !< Scope.

   select case (scope)
   case ('focused') ; sc = 0_int32
   case ('global') ; sc = 1_int32
   case ('item') ; sc = 2_int32
   case ('always') ; sc = 3_int32
   case default ; sc = -1_int32
   endselect
   if (routed_only .and. sc >= 2_int32) sc = -1_int32
   endfunction scope_of

   function ui_fig_shortcut(ctx, keys, scope, repeat, ok) result(pressed)
   !< `fig_shortcut` (figure_menu's `ig_shortcut`): the chord pressed through its scope's route ('always': not routed,
   !< every call fires, not inside a disabled block; 'item': routed to the last item; a 'focused' chord a text field
   !< being edited keeps is not delivered).
   type(ui_context), intent(inout)         :: ctx     !< Context.
   character(len=*), intent(in)            :: keys    !< Chord's name (`'ctrl+s'`).
   character(len=*), intent(in), optional  :: scope   !< Scope (default 'focused').
   logical,          intent(in), optional  :: repeat  !< Repeat while held (default false).
   logical,          intent(out), optional :: ok      !< The chord and the scope were read.
   logical                                 :: pressed !< Pressed this frame.
   integer(int32)                          :: chord   !< Key chord.
   integer(int32)                          :: sc      !< Scope.
   integer(int32)                          :: flags   !< Flags.
   integer(int32)                          :: owner   !< Owner.
   logical                                 :: rep     !< Repeat.

   pressed = .false.
   if (present(ok)) ok = .false.
   if (.not. ui_fig_parse_chord(keys, chord)) return
   sc = 0_int32
   if (present(scope)) sc = scope_of(scope, .false.)
   if (sc < 0_int32) return
   if (present(ok)) ok = .true.
   rep = .false.
   if (present(repeat)) rep = repeat
   if (sc == 3_int32) then
      if (iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32) return
      flags = 0_int32
      if (rep) flags = ior(int(ImGuiInputFlags_Repeat, int32), UI_INPUT_REPEAT_UNTIL_KEY_MODS_CHANGE)
      pressed = ui_is_key_chord_pressed(ctx, chord, flags, UI_OWNER_ANY)
      return
   endif
   if (sc == 0_int32 .and. shortcut_held_by_text(ctx, chord)) return
   flags = shortcut_route(ctx, sc)
   if (rep) flags = ior(flags, int(ImGuiInputFlags_Repeat, int32))
   owner = 0_int32
   if (sc == 2_int32) then
      owner = ctx%last_item_id
      if (owner == 0_int32) return
   endif
   pressed = ui_shortcut(ctx, chord, flags, owner)
   endfunction ui_fig_shortcut

   subroutine ui_fig_set_next_item_shortcut(ctx, keys, scope, ok)
   !< `fig_set_next_item_shortcut` (figure_menu's `ig_set_next_item_shortcut`): the next item owns the chord through its
   !< scope's route ('focused' or 'global'), its tooltip showing it.
   type(ui_context), intent(inout)         :: ctx   !< Context.
   character(len=*), intent(in)            :: keys  !< Chord's name.
   character(len=*), intent(in), optional  :: scope !< Scope (default 'focused').
   logical,          intent(out), optional :: ok    !< The chord and the scope were read.
   integer(int32)                          :: chord !< Key chord.
   integer(int32)                          :: sc    !< Scope.

   if (present(ok)) ok = .false.
   if (.not. ui_fig_parse_chord(keys, chord)) return
   sc = 0_int32
   if (present(scope)) sc = scope_of(scope, .true.)
   if (sc < 0_int32) return
   if (present(ok)) ok = .true.
   if (sc == 0_int32 .and. shortcut_held_by_text(ctx, chord)) return
   call ui_set_next_item_shortcut(ctx, chord, ior(shortcut_route(ctx, sc), int(ImGuiInputFlags_Tooltip, int32)))
   endsubroutine ui_fig_set_next_item_shortcut
endmodule figure_ui_nav
