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
use figure_ui_context

implicit none
private
public :: ui_set_next_item_shortcut, ui_get_nav_tweak_pressed_amount, ui_get_key_pressed_amount
public :: ui_fig_parse_chord, ui_fig_shortcut, ui_fig_set_next_item_shortcut
public :: ui_get_key_chord_name
public :: UI_ISF_HAS_SHORTCUT

integer(int32), parameter :: UI_ISF_HAS_SHORTCUT = 1024_int32     !< ImGuiItemStatusFlags_HasShortcut.
! `GKeyNames`: the named keys' names, from ImGuiKey_NamedKey_BEGIN

interface
   module subroutine ui_set_next_item_shortcut(ctx, chord, flags)
   !< `SetNextItemShortcut(key_chord, flags)`: the next item owns a key chord (pressing it activates the item).
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in)           :: chord !< Key chord.
   integer(int32),   intent(in), optional :: flags !< `ImGuiInputFlags` (routes, repeat, `Tooltip`; default none).
   endsubroutine ui_set_next_item_shortcut

   module pure function ui_get_key_chord_name(chord_in) result(name)
   !< `GetKeyChordName(key_chord)`: the modifiers' names joined by `+`, then the key's (`GetKeyName`); a left or right
   !< modifier key without its own modifier ("Ctrl+LeftShift"); a chord of modifiers only without the trailing `+`.
   integer(int32), intent(in)    :: chord_in !< Key chord.
   character(len=:), allocatable :: name     !< Its name.
   endfunction ui_get_key_chord_name

   module function ui_get_key_pressed_amount(ctx, key, repeat_delay, repeat_rate) result(amount)
   !< `GetKeyPressedAmount(key, repeat_delay, repeat_rate)`: the key's presses this frame (repeats included).
   type(ui_context), intent(in) :: ctx          !< Context.
   integer(int32),   intent(in) :: key          !< Key.
   real(c_float),    intent(in) :: repeat_delay !< Repeat delay [s].
   real(c_float),    intent(in) :: repeat_rate  !< Repeat rate [s].
   integer(int32)               :: amount       !< Presses.
   endfunction ui_get_key_pressed_amount

   module function ui_get_nav_tweak_pressed_amount(ctx, axis) result(amount)
   !< `GetNavTweakPressedAmount(axis)`: the arrows' presses on an axis (more minus less, 0 with both held) at the
   !< navigation's tweak repeat rate (`RepeatRateNavTweak`: the delay times 0.72, the rate times 0.30).
   type(ui_context), intent(in) :: ctx    !< Context.
   integer(int32),   intent(in) :: axis   !< Axis (0: x, 1: y; `ImGuiAxis`).
   real(c_float)                :: amount !< Presses.
   endfunction ui_get_nav_tweak_pressed_amount

   module function ui_fig_parse_chord(s, chord) result(ok)
   !< `parse_chord`: a key chord from its name, modifiers and one key joined by `+` (`'ctrl+s'`, `'escape'`).
   character(len=*), intent(in)  :: s     !< Name.
   integer(int32),   intent(out) :: chord !< Key chord.
   logical                       :: ok    !< Read (false: an unknown key, more than one key, or no key).
   endfunction ui_fig_parse_chord

   module function ui_fig_shortcut(ctx, keys, scope, repeat, ok) result(pressed)
   !< `fig_shortcut` (figure_menu's `ig_shortcut`): the chord pressed through its scope's route ('always': not routed,
   !< every call fires, not inside a disabled block; 'item': routed to the last item; a 'focused' chord a text field
   !< being edited keeps is not delivered).
   type(ui_context), intent(inout)         :: ctx     !< Context.
   character(len=*), intent(in)            :: keys    !< Chord's name (`'ctrl+s'`).
   character(len=*), intent(in), optional  :: scope   !< Scope (default 'focused').
   logical,          intent(in), optional  :: repeat  !< Repeat while held (default false).
   logical,          intent(out), optional :: ok      !< The chord and the scope were read.
   logical                                 :: pressed !< Pressed this frame.
   endfunction ui_fig_shortcut

   module subroutine ui_fig_set_next_item_shortcut(ctx, keys, scope, ok)
   !< `fig_set_next_item_shortcut` (figure_menu's `ig_set_next_item_shortcut`): the next item owns the chord through its
   !< scope's route ('focused' or 'global'), its tooltip showing it.
   type(ui_context), intent(inout)         :: ctx   !< Context.
   character(len=*), intent(in)            :: keys  !< Chord's name.
   character(len=*), intent(in), optional  :: scope !< Scope (default 'focused').
   logical,          intent(out), optional :: ok    !< The chord and the scope were read.
   endsubroutine ui_fig_set_next_item_shortcut
endinterface
endmodule figure_ui_nav
