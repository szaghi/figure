!< figure_core_menu, implementation B of the seam: menu bars, menus, menu items, modal and context popups, key chords.
module figure_core_menu
!< figure_core_menu, implementation B of the seam: menu bars, menus, menu items, modal and context popups, key chords.
!<
!< szaghi/figure#15 G3 H9 (K11): the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_menu.F90), each procedure Dear ImGui's call of A as implementation B's procedure
!< of the same name over the seam's context (figure_core_state's `cs_ctx`): figure_ui_window's menu bar,
!< figure_ui_menu's menus and items, figure_ui_popup's modal and context popups, figure_ui_keys' key chords. Labels and
!< ids are passed as Fortran strings (no NUL-terminated copies, no allocation).
use, intrinsic :: iso_fortran_env, only : int32
use figure_core_state, only : cs_ctx
use figure_ui_keys, only : ui_is_key_chord_pressed
use figure_ui_menu, only : ui_begin_menu, ui_menu_item, ui_menu_item_toggle
use figure_ui_popup, only : ui_begin_popup_context_item, ui_begin_popup_context_void, ui_begin_popup_context_window, &
                            ui_begin_popup_modal, ui_is_popup_open
use figure_ui_window, only : ui_begin_menu_bar, ui_end_menu_bar

implicit none
private
public :: core_menu_bar_begin, core_menu_bar_end, core_begin_menu, core_menu_item_ex, core_menu_entry
public :: core_begin_popup_modal, core_begin_popup_context_item, core_begin_popup_context_window
public :: core_begin_popup_context_void, core_is_popup_open, core_key_chord_pressed

contains
   recursive function core_menu_bar_begin() result(visible)
   !< `BeginMenuBar`: the current window's menu bar; `core_menu_bar_end` after it, when true.
   logical :: visible !< Drawn.

   visible = ui_begin_menu_bar(cs_ctx)
   endfunction core_menu_bar_begin

   recursive subroutine core_menu_bar_end()
   !< `EndMenuBar`.

   call ui_end_menu_bar(cs_ctx)
   endsubroutine core_menu_bar_end

   recursive function core_begin_menu(label, enabled) result(open)
   !< `BeginMenu(label, enabled)`; figure_core_app's `core_app_end_menu` after it, when true.
   character(len=*), intent(in)          :: label   !< Label (also its id).
   logical,          intent(in)          :: enabled !< The menu can be opened.
   logical                               :: open    !< Open.

   open = ui_begin_menu(cs_ctx, label, enabled)
   endfunction core_begin_menu

   recursive function core_menu_item_ex(label, shortcut, enabled, selected) result(picked)
   !< `MenuItem(label, shortcut, p_selected, enabled)`: a menu item with a shortcut text ('': none) and, with
   !< `selected`, a check mark that a pick toggles.
   character(len=*), intent(in)              :: label    !< Label (also its id).
   character(len=*), intent(in)              :: shortcut !< Shortcut text ('': none).
   logical,          intent(in)              :: enabled  !< The item can be picked.
   logical,          intent(inout), optional :: selected !< Check mark, toggled by a pick.
   logical                                   :: picked   !< Picked this frame.

   if (present(selected)) then
      picked = ui_menu_item_toggle(cs_ctx, label, shortcut, selected, enabled)
   else
      picked = ui_menu_item(cs_ctx, label, shortcut, enabled=enabled)
   endif
   endfunction core_menu_item_ex

   recursive function core_menu_entry(label, selected, enabled) result(picked)
   !< `MenuItem(label, NULL, selected, enabled)`: a menu item showing a check mark when `selected` (not changed).
   character(len=*), intent(in) :: label    !< Label (also its id).
   logical,          intent(in) :: selected !< Check mark.
   logical,          intent(in) :: enabled  !< The item can be picked.
   logical                      :: picked   !< Picked this frame.

   picked = ui_menu_item(cs_ctx, label, selected=selected, enabled=enabled)
   endfunction core_menu_entry

   recursive function core_begin_popup_modal(title, flags, open) result(shown)
   !< `BeginPopupModal(title, p_open, flags)`: with `open`, a close button that sets it false; figure_core_app's
   !< `core_app_end_popup` after it, when true.
   character(len=*), intent(in)              :: title !< Title and id.
   integer(int32),   intent(in)              :: flags !< `ImGuiWindowFlags`.
   logical,          intent(inout), optional :: open  !< Close button.
   logical                                   :: shown !< Open.

   shown = ui_begin_popup_modal(cs_ctx, title, flags, open)
   endfunction core_begin_popup_modal

   recursive function core_begin_popup_context_item(id, flags) result(open)
   !< `BeginPopupContextItem(id, flags)`: the context menu of the last item.
   character(len=*), intent(in) :: id    !< Menu id.
   integer(int32),   intent(in) :: flags !< `ImGuiPopupFlags`.
   logical                      :: open  !< Open.

   open = ui_begin_popup_context_item(cs_ctx, id, flags)
   endfunction core_begin_popup_context_item

   recursive function core_begin_popup_context_window(flags, id) result(open)
   !< `BeginPopupContextWindow(id, flags)`: the context menu of the current window (`id` absent: NULL, Dear ImGui's
   !< "window_context").
   integer(int32),   intent(in)           :: flags !< `ImGuiPopupFlags`.
   character(len=*), intent(in), optional :: id    !< Menu id.
   logical                                :: open  !< Open.

   open = ui_begin_popup_context_window(cs_ctx, id, flags)
   endfunction core_begin_popup_context_window

   recursive function core_begin_popup_context_void(id, flags) result(open)
   !< `BeginPopupContextVoid(id, flags)`: the context menu of the display's background.
   character(len=*), intent(in) :: id    !< Menu id.
   integer(int32),   intent(in) :: flags !< `ImGuiPopupFlags`.
   logical                      :: open  !< Open.

   open = ui_begin_popup_context_void(cs_ctx, id, flags)
   endfunction core_begin_popup_context_void

   recursive function core_is_popup_open(name, flags) result(open)
   !< `IsPopupOpen(name, flags)` (`name` '' with `ImGuiPopupFlags_AnyPopup`: any popup).
   character(len=*), intent(in) :: name  !< Popup name.
   integer(int32),   intent(in) :: flags !< `ImGuiPopupFlags`.
   logical                      :: open  !< Open.

   open = ui_is_popup_open(cs_ctx, name, flags)
   endfunction core_is_popup_open

   recursive function core_key_chord_pressed(chord) result(yes)
   !< `IsKeyChordPressed(chord)`.
   integer(int32), intent(in) :: chord !< `ImGuiKeyChord` (`ImGuiKey_*` with `ImGuiMod_*`).
   logical                    :: yes   !< Pressed this frame.

   yes = ui_is_key_chord_pressed(cs_ctx, chord)
   endfunction core_key_chord_pressed
endmodule figure_core_menu
