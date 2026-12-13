!< figure_core_app, implementation B of the seam: the View menu's items, message boxes, the splitter, over B's core.
module figure_core_app
!< figure_core_app, implementation B of the seam: the View menu's items, message boxes, the splitter, over B's core.
!<
!< szaghi/figure#15 G3 H9: the same module name and public interface as implementation A
!< (src/paths/imgui/core/figure_core_app.F90), each procedure over implementation B's core (src/paths/fortran/core/)
!< on the seam's one context (figure_core_state's `cs_ctx`): Dear ImGui's call of A as B's procedure of the same name
!< (`BeginMenu` as `ui_begin_menu`, ...), a member of Dear ImGui's context as the field of B's (the root popup's ID,
!< the main viewport's work area, the window appearing, the font size, the time). Two differ from A by design:
!< `core_app_ini_text` is FIGURE's own INI (figure_ui_settings, K8), not Dear ImGui's ini text, and `core_splitter`
!< is figure_ui_widgets_figure's `ui_fig_splitter` with the test engine's item information of its label. Labels and
!< names are passed as Fortran strings (no NUL-terminated copies, no allocation).
use, intrinsic :: iso_c_binding, only : c_bool, c_f_pointer, c_float, c_int, c_associated, c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_cimgui_enums, only : ImGuiFocusedFlags_ChildWindows, ImGuiFocusedFlags_RootWindow
use figure_core_state, only : cs_ctx
use figure_ui_context, only : ui_calc_text_size, ui_close_current_popup, ui_get_id, ui_is_window_focused, ui_write_window
use figure_ui_keys, only : ui_is_key_pressed_ex
use figure_ui_layout, only : ui_get_cursor_pos, ui_pop_text_wrap_pos, ui_push_text_wrap_pos, ui_same_line, ui_spacing
use figure_ui_menu, only : ui_begin_menu, ui_end_menu, ui_menu_item, ui_menu_item_toggle
use figure_ui_popup, only : ui_begin_popup_modal, ui_end_popup, ui_is_popup_open, ui_open_popup
use figure_ui_settings, only : ui_settings_save_string
use figure_ui_widgets, only : ui_button, ui_separator, ui_text
use figure_ui_widgets_figure, only : ui_fig_splitter
use figure_ui_window, only : ui_set_next_window_pos

implicit none
private
public :: core_app_begin_menu, core_app_end_menu, core_app_menu_check, core_app_menu_item, core_app_separator
public :: core_app_popup_open, core_app_open_popup, core_app_root_popup, core_app_close_current_popup
public :: core_app_work_rect, core_app_next_window_pos, core_app_begin_popup_modal, core_app_end_popup
public :: core_app_push_text_wrap_pos, core_app_pop_text_wrap_pos, core_app_cursor_pos_x, core_app_text
public :: core_app_spacing, core_app_same_line, core_app_text_width, core_app_button, core_app_frame_padding_x
public :: core_app_window_appearing, core_app_window_focused, core_app_key_pressed, core_app_id, core_app_font_size
public :: core_app_time, core_app_has_context, core_app_ini_text, core_splitter

contains
   ! ---- menus --------------------------------------------------------------------------------------------------------
   recursive function core_app_begin_menu(label) result(open)
   !< `BeginMenu(label, true)`; `core_app_end_menu` after it, when true.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: open  !< Open.

   open = ui_begin_menu(cs_ctx, label, .true.)
   endfunction core_app_begin_menu

   recursive subroutine core_app_end_menu()
   !< `EndMenu`.

   call ui_end_menu(cs_ctx)
   endsubroutine core_app_end_menu

   recursive function core_app_menu_check(label, flag) result(clicked)
   !< `MenuItem(label, NULL, flag)`: a check item toggling the C bool at `flag`.
   character(len=*), intent(in) :: label   !< Label.
   type(c_ptr),      intent(in) :: flag    !< C `bool*`.
   logical                      :: clicked !< Clicked (the flag toggled).
   logical(c_bool), pointer     :: f       !< The flag.
   logical                      :: v       !< Its value.

   if (.not. c_associated(flag)) then
      clicked = ui_menu_item(cs_ctx, label, enabled=.true.)
      return
   endif
   call c_f_pointer(flag, f)
   v = logical(f)
   clicked = ui_menu_item_toggle(cs_ctx, label, '', v, .true.)
   f = logical(v, c_bool)
   endfunction core_app_menu_check

   recursive function core_app_menu_item(label, selected) result(clicked)
   !< `MenuItem(label, NULL, selected)`.
   character(len=*), intent(in) :: label    !< Label.
   logical,          intent(in) :: selected !< Checked.
   logical                      :: clicked  !< Clicked.

   clicked = ui_menu_item(cs_ctx, label, selected=selected, enabled=.true.)
   endfunction core_app_menu_item

   recursive subroutine core_app_separator()
   !< `Separator`.

   call ui_separator(cs_ctx)
   endsubroutine core_app_separator

   ! ---- popups -------------------------------------------------------------------------------------------------------
   recursive function core_app_popup_open(name) result(open)
   !< `IsPopupOpen(name)`.
   character(len=*), intent(in) :: name !< Popup name.
   logical                      :: open !< Open.

   open = ui_is_popup_open(cs_ctx, name, 0_int32)
   endfunction core_app_popup_open

   recursive subroutine core_app_open_popup(name)
   !< `OpenPopup(name)`.
   character(len=*), intent(in) :: name !< Popup name.

   call ui_open_popup(cs_ctx, name, 0_int32)
   endsubroutine core_app_open_popup

   recursive function core_app_root_popup(id) result(open)
   !< The popup open at the root of the popup stack (g.OpenPopupStack[0].PopupId): true and its id, false when none.
   integer(int32), intent(out) :: id   !< Its id (ImGuiID's bits).
   logical                     :: open !< A popup is open.

   open = cs_ctx%n_open_popups > 0_int32
   id = 0_int32
   if (open) id = cs_ctx%open_popups(1)%popup_id
   endfunction core_app_root_popup

   recursive subroutine core_app_close_current_popup()
   !< `CloseCurrentPopup`.

   call ui_close_current_popup(cs_ctx)
   endsubroutine core_app_close_current_popup

   recursive subroutine core_app_work_rect(x, y, w, h)
   !< The main viewport's work area (WorkPos, WorkSize) [pixels].
   real(c_float), intent(out) :: x, y !< WorkPos.
   real(c_float), intent(out) :: w, h !< WorkSize.

   x = cs_ctx%work_pos(1)
   y = cs_ctx%work_pos(2)
   w = cs_ctx%work_size(1)
   h = cs_ctx%work_size(2)
   endsubroutine core_app_work_rect

   recursive subroutine core_app_next_window_pos(x, y, cond, pivot_x, pivot_y)
   !< `SetNextWindowPos(ImVec2(x, y), cond, ImVec2(pivot_x, pivot_y))`.
   real(c_float),  intent(in) :: x, y             !< Position [pixels].
   integer(c_int), intent(in) :: cond             !< ImGuiCond.
   real(c_float),  intent(in) :: pivot_x, pivot_y !< Pivot.

   call ui_set_next_window_pos(cs_ctx, x, y, int(cond, int32), pivot_x, pivot_y)
   endsubroutine core_app_next_window_pos

   recursive function core_app_begin_popup_modal(name, flags) result(open)
   !< `BeginPopupModal(name, NULL, flags)`; `core_app_end_popup` after it, when true.
   character(len=*), intent(in) :: name  !< Popup name.
   integer(c_int),   intent(in) :: flags !< ImGuiWindowFlags.
   logical                      :: open  !< Open.

   open = ui_begin_popup_modal(cs_ctx, name, int(flags, int32))
   endfunction core_app_begin_popup_modal

   recursive subroutine core_app_end_popup()
   !< `EndPopup`.

   call ui_end_popup(cs_ctx)
   endsubroutine core_app_end_popup

   ! ---- text and buttons ---------------------------------------------------------------------------------------------
   recursive subroutine core_app_push_text_wrap_pos(x)
   !< `PushTextWrapPos(x)`.
   real(c_float), intent(in) :: x !< Wrap position (window coordinates) [pixels].

   call ui_push_text_wrap_pos(cs_ctx, x)
   endsubroutine core_app_push_text_wrap_pos

   recursive subroutine core_app_pop_text_wrap_pos()
   !< `PopTextWrapPos`.

   call ui_pop_text_wrap_pos(cs_ctx)
   endsubroutine core_app_pop_text_wrap_pos

   recursive function core_app_cursor_pos_x() result(x)
   !< `GetCursorPosX` [pixels].
   real(c_float) :: x    !< Abscissa.
   real(c_float) :: p(2) !< Cursor.

   p = ui_get_cursor_pos(cs_ctx)
   x = p(1)
   endfunction core_app_cursor_pos_x

   recursive subroutine core_app_text(text)
   !< `TextUnformatted(text)` (up to a NUL byte, as the C string).
   character(len=*), intent(in) :: text !< Text (UTF-8).
   integer                      :: z    !< A NUL byte.

   z = index(text, c_null_char)
   if (z > 0) then
      call ui_text(cs_ctx, text(1:z - 1))
   else
      call ui_text(cs_ctx, text)
   endif
   endsubroutine core_app_text

   recursive subroutine core_app_spacing()
   !< `Spacing`.

   call ui_spacing(cs_ctx)
   endsubroutine core_app_spacing

   recursive subroutine core_app_same_line()
   !< `SameLine()`.

   call ui_same_line(cs_ctx, 0.0_c_float, -1.0_c_float)
   endsubroutine core_app_same_line

   recursive function core_app_text_width(label) result(w)
   !< `CalcTextSize(label, NULL, true).x`: a label's width, its `##` part hidden [pixels].
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: w     !< Width.
   real(c_float)                :: s(2)  !< Size.

   s = ui_calc_text_size(cs_ctx, label, .true., -1.0_c_float)
   w = s(1)
   endfunction core_app_text_width

   recursive function core_app_button(label, w, h) result(pressed)
   !< `Button(label, ImVec2(w, h))`.
   character(len=*), intent(in) :: label   !< Label.
   real(c_float),    intent(in) :: w, h    !< Size [pixels] (0: its text's).
   logical                      :: pressed !< Pressed.

   pressed = ui_button(cs_ctx, label, w, h)
   endfunction core_app_button

   recursive function core_app_frame_padding_x() result(x)
   !< The style's FramePadding.x [pixels].
   real(c_float) :: x !< Padding.

   x = cs_ctx%style%frame_padding(1)
   endfunction core_app_frame_padding_x

   ! ---- windows, keys, ids, time -------------------------------------------------------------------------------------
   recursive function core_app_window_appearing() result(yes)
   !< `IsWindowAppearing`.
   logical        :: yes !< Appearing.
   integer(int32) :: w   !< Current window.

   yes = .false.
   w = ui_write_window(cs_ctx)
   if (w > 0_int32) yes = cs_ctx%windows(w)%appearing
   endfunction core_app_window_appearing

   recursive function core_app_window_focused(flags) result(yes)
   !< `IsWindowFocused(flags)`. B: `ChildWindows` and `RootWindow` (FIGURE's `RootAndChildWindows`); the other
   !< ImGuiFocusedFlags are not B's.
   integer(c_int), intent(in) :: flags !< ImGuiFocusedFlags.
   logical                    :: yes   !< Focused.

   yes = ui_is_window_focused(cs_ctx, child_windows=iand(flags, ImGuiFocusedFlags_ChildWindows) /= 0_c_int, &
                              root_window=iand(flags, ImGuiFocusedFlags_RootWindow) /= 0_c_int)
   endfunction core_app_window_focused

   recursive function core_app_key_pressed(key) result(yes)
   !< `IsKeyPressed(key, false)`: pressed this frame, repeats not counted.
   integer(c_int), intent(in) :: key !< ImGuiKey.
   logical                    :: yes !< Pressed.

   yes = ui_is_key_pressed_ex(cs_ctx, int(key, int32))
   endfunction core_app_key_pressed

   recursive function core_app_id(label) result(id)
   !< `GetID(label)` in the current ID stack (its bits).
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: id    !< ID.

   id = ui_get_id(cs_ctx, label)
   endfunction core_app_id

   recursive function core_app_font_size() result(s)
   !< `GetFontSize` [pixels].
   real(c_float) :: s !< Size.

   s = cs_ctx%font_size
   endfunction core_app_font_size

   recursive function core_app_time() result(t)
   !< `GetTime` [s].
   real(real64) :: t !< Time.

   t = cs_ctx%io%time
   endfunction core_app_time

   recursive function core_app_has_context() result(yes)
   !< A Dear ImGui context exists. B: the seam's context (`core_context_create` made it).
   logical :: yes !< It does.

   yes = allocated(cs_ctx)
   endfunction core_app_has_context

   recursive function core_app_ini_text() result(text)
   !< Dear ImGui's settings as text (`SaveIniSettingsToMemory`): '' when none. B: FIGURE's own INI (K8,
   !< `ui_settings_save_string`), which the B `core_load_layout`/`core_apply_layout` read back.
   character(len=:), allocatable :: text !< Settings.

   if (.not. allocated(cs_ctx)) then
      text = ''
      return
   endif
   call ui_settings_save_string(cs_ctx, text)
   if (.not. allocated(text)) text = ''
   endfunction core_app_ini_text

   ! ---- the splitter -------------------------------------------------------------------------------------------------
   recursive subroutine core_splitter(id, vertical, sizes, min_size, changed)
   !< FIGURE's splitter (native/figure_app.cpp's fig_splitter): a bar of the item spacing's thickness (at least 2
   !< pixels) across the space left, dragged by `SplitterBehavior` between two panes of `sizes`, none below `min_size`
   !< (< 0: the frame height); the test engine's item information given (label `id`). Nothing in a window that skips
   !< its items. B: `ui_fig_splitter`, then the item information hook (`IMGUI_TEST_ENGINE_ITEM_INFO`).
   character(len=*), intent(in)    :: id       !< Id, unique in the window.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sizes(2) !< The panes' sizes [pixels].
   real(real64),     intent(in)    :: min_size !< A pane's least size [pixels] (< 0: the frame height).
   logical,          intent(out)   :: changed  !< The sizes changed.
   integer(int32)                  :: w        !< Current window.

   changed = .false.
   w = ui_write_window(cs_ctx)
   if (w <= 0_int32) return
   if (cs_ctx%windows(w)%skip_items) return
   changed = ui_fig_splitter(cs_ctx, id, vertical, sizes, min_size)
   if (cs_ctx%test_engine_hook_items) call cs_ctx%item_info_hook(cs_ctx, cs_ctx%last_item_id, id, cs_ctx%last_item_status)
   endsubroutine core_splitter
endmodule figure_core_app
