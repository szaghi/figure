!< figure_core_menu, the core's menu bars, menus, menu items, modal and context popups, and key chords.
module figure_core_menu
!< figure_core_menu, the core's menu bars, menus, menu items, modal and context popups, and key chords.
!<
!< szaghi/figure#15 G3 H9 (K11), implementation A (over Dear ImGui, through cimgui, with no behaviour of its own): what
!< src/lib's figure_menu, figure_imgui and figure_process ask of the core about menus and popups, each procedure the one
!< Dear ImGui call src/lib made before, with the same arguments: a window's menu bar (`core_menu_bar_begin`,
!< `core_menu_bar_end`), a menu that can be disabled (`core_begin_menu`), menu items with a shortcut text and a check
!< mark (`core_menu_item_ex`: `MenuItem(label, shortcut, bool*, enabled)`; `core_menu_entry`: `MenuItem(label, NULL,
!< selected, enabled)`), a modal with a close button (`core_begin_popup_modal`), the three context popups
!< (`core_begin_popup_context_item`, `_window`, `_void`), a popup open by name and flags (`core_is_popup_open`) and a
!< key chord pressed (`core_key_chord_pressed`).
!<
!< Menus are drawn open on every frame: their labels and shortcut texts go to Dear ImGui through fixed buffers
!< (figure_base's `cstr_fix`, no allocation) up to `CSTR_ROOM` characters, as src/lib did. Kept beside figure_core (one
!< module per subject, as figure_core_scope): implementation B of the core provides the same names
!< (src/paths/fortran/core/seam/figure_core_menu.F90) when the Fortran path moves to it.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_int, c_loc, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_base, only : cstr, cstr_fix, CSTR_ROOM
use figure_cimgui, only : igBeginMenu, igBeginMenuBar, igBeginPopupContextItem, igBeginPopupContextVoid,             &
                          igBeginPopupContextWindow, igBeginPopupModal, igEndMenuBar, igIsKeyChordPressed_Nil,      &
                          igIsPopupOpen_Str, igMenuItem_Bool, igMenuItem_BoolPtr

implicit none
private
public :: core_menu_bar_begin, core_menu_bar_end, core_begin_menu, core_menu_item_ex, core_menu_entry
public :: core_begin_popup_modal, core_begin_popup_context_item, core_begin_popup_context_window
public :: core_begin_popup_context_void, core_is_popup_open, core_key_chord_pressed

contains
   ! ---- menus --------------------------------------------------------------------------------------------------------
   recursive function core_menu_bar_begin() result(visible)
   !< `BeginMenuBar`: the current window's menu bar; `core_menu_bar_end` after it, when true.
   logical :: visible !< Drawn.

   visible = logical(igBeginMenuBar())
   endfunction core_menu_bar_begin

   recursive subroutine core_menu_bar_end()
   !< `EndMenuBar`.

   call igEndMenuBar()
   endsubroutine core_menu_bar_end

   recursive function core_begin_menu(label, enabled) result(open)
   !< `BeginMenu(label, enabled)`; figure_core_app's `core_app_end_menu` after it, when true.
   character(len=*), intent(in)          :: label   !< Label (also its id).
   logical,          intent(in)          :: enabled !< The menu can be opened.
   logical                               :: open    !< Open.
   character(kind=c_char, len=CSTR_ROOM) :: cl      !< `label` NUL-terminated (no allocation).

   if (len(label) < CSTR_ROOM) then
      call cstr_fix(label, cl)
      open = logical(igBeginMenu(cl, logical(enabled, c_bool)))
   else
      open = logical(igBeginMenu(cstr(label), logical(enabled, c_bool)))
   endif
   endfunction core_begin_menu

   recursive function core_menu_item_ex(label, shortcut, enabled, selected) result(picked)
   !< `MenuItem(label, shortcut, p_selected, enabled)`: a menu item with a shortcut text ('': none) and, with
   !< `selected`, a check mark that a pick toggles.
   character(len=*), intent(in)              :: label    !< Label (also its id).
   character(len=*), intent(in)              :: shortcut !< Shortcut text ('': none).
   logical,          intent(in)              :: enabled  !< The item can be picked.
   logical,          intent(inout), optional :: selected !< Check mark, toggled by a pick.
   logical                                   :: picked   !< Picked this frame.
   logical(c_bool), target                   :: s        !< C copy of `selected`.
   type(c_ptr)                               :: ps       !< `selected`'s C copy, or none.
   character(kind=c_char, len=CSTR_ROOM)     :: cl       !< `label` NUL-terminated (no allocation).
   character(kind=c_char, len=CSTR_ROOM)     :: ck       !< `shortcut` NUL-terminated (no allocation).

   ps = c_null_ptr
   if (present(selected)) then
      s = logical(selected, c_bool)
      ps = c_loc(s)
   endif
   if (len(label) < CSTR_ROOM .and. len(shortcut) < CSTR_ROOM) then
      call cstr_fix(label, cl)
      call cstr_fix(shortcut, ck)
      picked = logical(igMenuItem_BoolPtr(cl, ck, ps, logical(enabled, c_bool)))
   else
      picked = logical(igMenuItem_BoolPtr(cstr(label), cstr(shortcut), ps, logical(enabled, c_bool)))
   endif
   if (present(selected)) selected = logical(s)
   endfunction core_menu_item_ex

   recursive function core_menu_entry(label, selected, enabled) result(picked)
   !< `MenuItem(label, NULL, selected, enabled)`: a menu item showing a check mark when `selected` (not changed).
   character(len=*), intent(in) :: label    !< Label (also its id).
   logical,          intent(in) :: selected !< Check mark.
   logical,          intent(in) :: enabled  !< The item can be picked.
   logical                      :: picked   !< Picked this frame.

   picked = logical(igMenuItem_Bool(cstr(label), c_null_ptr, logical(selected, c_bool), logical(enabled, c_bool)))
   endfunction core_menu_entry

   ! ---- popups -------------------------------------------------------------------------------------------------------
   recursive function core_begin_popup_modal(title, flags, open) result(shown)
   !< `BeginPopupModal(title, p_open, flags)`: with `open`, a close button that sets it false; figure_core_app's
   !< `core_app_end_popup` after it, when true.
   character(len=*), intent(in)              :: title !< Title and id.
   integer(int32),   intent(in)              :: flags !< `ImGuiWindowFlags`.
   logical,          intent(inout), optional :: open  !< Close button.
   logical                                   :: shown !< Open.
   logical(c_bool), target                   :: o     !< C copy of `open`.

   if (present(open)) then
      o = logical(open, c_bool)
      shown = logical(igBeginPopupModal(cstr(title), c_loc(o), int(flags, c_int)))
      open = logical(o)
   else
      shown = logical(igBeginPopupModal(cstr(title), c_null_ptr, int(flags, c_int)))
   endif
   endfunction core_begin_popup_modal

   recursive function core_begin_popup_context_item(id, flags) result(open)
   !< `BeginPopupContextItem(id, flags)`: the context menu of the last item.
   character(len=*), intent(in) :: id    !< Menu id.
   integer(int32),   intent(in) :: flags !< `ImGuiPopupFlags`.
   logical                      :: open  !< Open.
   character(kind=c_char, len=1), allocatable, target :: cid(:) !< `id`, NUL-terminated.

   call c_id(id, cid)
   open = logical(igBeginPopupContextItem(c_loc(cid), int(flags, c_int)))
   endfunction core_begin_popup_context_item

   recursive function core_begin_popup_context_window(flags, id) result(open)
   !< `BeginPopupContextWindow(id, flags)`: the context menu of the current window (`id` absent: NULL, Dear ImGui's
   !< "window_context").
   integer(int32),   intent(in)           :: flags !< `ImGuiPopupFlags`.
   character(len=*), intent(in), optional :: id    !< Menu id.
   logical                                :: open  !< Open.
   character(kind=c_char, len=1), allocatable, target :: cid(:) !< `id`, NUL-terminated.

   if (present(id)) then
      call c_id(id, cid)
      open = logical(igBeginPopupContextWindow(c_loc(cid), int(flags, c_int)))
   else
      open = logical(igBeginPopupContextWindow(c_null_ptr, int(flags, c_int)))
   endif
   endfunction core_begin_popup_context_window

   recursive function core_begin_popup_context_void(id, flags) result(open)
   !< `BeginPopupContextVoid(id, flags)`: the context menu of the display's background.
   character(len=*), intent(in) :: id    !< Menu id.
   integer(int32),   intent(in) :: flags !< `ImGuiPopupFlags`.
   logical                      :: open  !< Open.
   character(kind=c_char, len=1), allocatable, target :: cid(:) !< `id`, NUL-terminated.

   call c_id(id, cid)
   open = logical(igBeginPopupContextVoid(c_loc(cid), int(flags, c_int)))
   endfunction core_begin_popup_context_void

   recursive function core_is_popup_open(name, flags) result(open)
   !< `IsPopupOpen(name, flags)` (`name` '' with `ImGuiPopupFlags_AnyPopup`: any popup).
   character(len=*), intent(in) :: name  !< Popup name.
   integer(int32),   intent(in) :: flags !< `ImGuiPopupFlags`.
   logical                      :: open  !< Open.

   open = logical(igIsPopupOpen_Str(cstr(name), int(flags, c_int)))
   endfunction core_is_popup_open

   ! ---- keys ---------------------------------------------------------------------------------------------------------
   recursive function core_key_chord_pressed(chord) result(yes)
   !< `IsKeyChordPressed(chord)`.
   integer(int32), intent(in) :: chord !< `ImGuiKeyChord` (`ImGuiKey_*` with `ImGuiMod_*`).
   logical                    :: yes   !< Pressed this frame.

   yes = logical(igIsKeyChordPressed_Nil(int(chord, c_int)))
   endfunction core_key_chord_pressed

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive subroutine c_id(id, cid)
   !< `id` as a NUL-terminated array of characters (a C string passed as `const char*`).
   character(len=*),                           intent(in)  :: id     !< Id.
   character(kind=c_char, len=1), allocatable, intent(out) :: cid(:) !< `id`, NUL-terminated.
   integer                                                 :: i      !< Character.

   allocate(cid(len(id) + 1))
   do i = 1, len(id)
      cid(i) = id(i:i)
   enddo
   cid(len(id) + 1) = c_null_char
   endsubroutine c_id
endmodule figure_core_menu
