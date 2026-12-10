!< figure_core_app, the core's part of the application layer: the View menu's items, message boxes, the splitter.
module figure_core_app
!< figure_core_app, the core's part of the application layer: the View menu's items, message boxes, the splitter.
!<
!< szaghi/figure#15 G3, implementation A (over Dear ImGui, through cimgui and the generated glue): what the Fortran
!< path's application layer (src/paths/fortran/app/) asks of the core, as native/figure_app.cpp asks it of Dear ImGui.
!< Menus and their items, a modal popup with its text and buttons, the main viewport's work area, the window's focus
!< and appearance, a key pressed, the popup at the root of the stack, Dear ImGui's settings text, and FIGURE's
!< splitter (`core_splitter`: native/figure_app.cpp's fig_splitter, as implementation B's `ui_fig_splitter`). Sizes and
!< positions are single precision, as Dear ImGui computes them. Kept beside figure_core (one module per subject, as
!< figure_core_scope): implementation B of the core provides the same names when the Fortran path moves to it.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_loc, &
                                        c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_cimgui, only : im_rect, im_vec2, igBeginMenu, igBeginPopupModal, igButton, igCalcTextSize, &
                          igCloseCurrentPopup, igEndMenu, igEndPopup, igGetCurrentContext, igGetCursorPosX, &
                          igGetFontSize, igGetID_Str, igGetMainViewport, igGetTime, igIsKeyPressed_Bool, &
                          igIsPopupOpen_Str, igIsWindowAppearing, igIsWindowFocused, igMenuItem_Bool, &
                          igMenuItem_BoolPtr, igOpenPopup_Str, igPopTextWrapPos, igPushTextWrapPos, &
                          igSaveIniSettingsToMemory, igSameLine, igSeparator, igSetNextWindowPos, igSpacing, &
                          igTextUnformatted
use figure_cimgui_core, only : figure_app_item_info, figure_app_root_popup, igSplitterBehavior
use figure_cimgui_enums, only : ImGuiStyleVar_FramePadding, ImGuiStyleVar_ItemSpacing
use figure_core, only : core_content_region_avail, core_cursor_screen_pos, core_frame_height, core_item_size, &
                        core_style_vec2, core_window_skip_items

implicit none
private
public :: core_app_begin_menu, core_app_end_menu, core_app_menu_check, core_app_menu_item, core_app_separator
public :: core_app_popup_open, core_app_open_popup, core_app_root_popup, core_app_close_current_popup
public :: core_app_work_rect, core_app_next_window_pos, core_app_begin_popup_modal, core_app_end_popup
public :: core_app_push_text_wrap_pos, core_app_pop_text_wrap_pos, core_app_cursor_pos_x, core_app_text
public :: core_app_spacing, core_app_same_line, core_app_text_width, core_app_button, core_app_frame_padding_x
public :: core_app_window_appearing, core_app_window_focused, core_app_key_pressed, core_app_id, core_app_font_size
public :: core_app_time, core_app_has_context, core_app_ini_text, core_splitter

type, bind(C) :: viewport_head
   !< ImGuiViewport's first members (imgui.h, 1.93), up to WorkSize.
   integer(c_int) :: id                    !< ID.
   integer(c_int) :: flags                 !< Flags.
   type(im_vec2)  :: pos                   !< Pos.
   type(im_vec2)  :: size                  !< Size.
   type(im_vec2)  :: framebuffer_scale     !< FramebufferScale.
   type(im_vec2)  :: work_pos              !< WorkPos.
   type(im_vec2)  :: work_size             !< WorkSize.
endtype viewport_head

contains
   ! ---- menus --------------------------------------------------------------------------------------------------------
   recursive function core_app_begin_menu(label) result(open)
   !< `BeginMenu(label, true)`; `core_app_end_menu` after it, when true.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: open  !< Open.

   open = logical(igBeginMenu(label//c_null_char, .true._c_bool))
   endfunction core_app_begin_menu

   recursive subroutine core_app_end_menu()
   !< `EndMenu`.

   call igEndMenu()
   endsubroutine core_app_end_menu

   recursive function core_app_menu_check(label, flag) result(clicked)
   !< `MenuItem(label, NULL, flag)`: a check item toggling the C bool at `flag`.
   character(len=*), intent(in) :: label   !< Label.
   type(c_ptr),      intent(in) :: flag    !< C `bool*`.
   logical                      :: clicked !< Clicked (the flag toggled).

   clicked = logical(igMenuItem_BoolPtr(label//c_null_char, c_null_char, flag, .true._c_bool))
   endfunction core_app_menu_check

   recursive function core_app_menu_item(label, selected) result(clicked)
   !< `MenuItem(label, NULL, selected)`.
   character(len=*), intent(in) :: label    !< Label.
   logical,          intent(in) :: selected !< Checked.
   logical                      :: clicked  !< Clicked.

   clicked = logical(igMenuItem_Bool(label//c_null_char, c_null_ptr, logical(selected, c_bool), .true._c_bool))
   endfunction core_app_menu_item

   recursive subroutine core_app_separator()
   !< `Separator`.

   call igSeparator()
   endsubroutine core_app_separator

   ! ---- popups -------------------------------------------------------------------------------------------------------
   recursive function core_app_popup_open(name) result(open)
   !< `IsPopupOpen(name)`.
   character(len=*), intent(in) :: name !< Popup name.
   logical                      :: open !< Open.

   open = logical(igIsPopupOpen_Str(name//c_null_char, 0_c_int))
   endfunction core_app_popup_open

   recursive subroutine core_app_open_popup(name)
   !< `OpenPopup(name)`.
   character(len=*), intent(in) :: name !< Popup name.

   if (igOpenPopup_Str(name//c_null_char, 0_c_int)) continue
   endsubroutine core_app_open_popup

   recursive function core_app_root_popup(id) result(open)
   !< The popup open at the root of the popup stack (g.OpenPopupStack[0].PopupId): true and its id, false when none.
   integer(int32), intent(out) :: id   !< Its id (ImGuiID's bits).
   logical                     :: open !< A popup is open.
   integer(c_int)              :: i    !< C copy.

   open = figure_app_root_popup(i) /= 0_c_int
   id = int(i, int32)
   endfunction core_app_root_popup

   recursive subroutine core_app_close_current_popup()
   !< `CloseCurrentPopup`.

   call igCloseCurrentPopup()
   endsubroutine core_app_close_current_popup

   recursive subroutine core_app_work_rect(x, y, w, h)
   !< The main viewport's work area (WorkPos, WorkSize) [pixels].
   real(c_float), intent(out)    :: x, y !< WorkPos.
   real(c_float), intent(out)    :: w, h !< WorkSize.
   type(viewport_head), pointer  :: vp   !< The viewport.

   call c_f_pointer(igGetMainViewport(), vp)
   x = vp%work_pos%x
   y = vp%work_pos%y
   w = vp%work_size%x
   h = vp%work_size%y
   endsubroutine core_app_work_rect

   recursive subroutine core_app_next_window_pos(x, y, cond, pivot_x, pivot_y)
   !< `SetNextWindowPos(ImVec2(x, y), cond, ImVec2(pivot_x, pivot_y))`.
   real(c_float),  intent(in) :: x, y             !< Position [pixels].
   integer(c_int), intent(in) :: cond             !< ImGuiCond.
   real(c_float),  intent(in) :: pivot_x, pivot_y !< Pivot.

   call igSetNextWindowPos(im_vec2(x, y), cond, im_vec2(pivot_x, pivot_y))
   endsubroutine core_app_next_window_pos

   recursive function core_app_begin_popup_modal(name, flags) result(open)
   !< `BeginPopupModal(name, NULL, flags)`; `core_app_end_popup` after it, when true.
   character(len=*), intent(in) :: name  !< Popup name.
   integer(c_int),   intent(in) :: flags !< ImGuiWindowFlags.
   logical                      :: open  !< Open.

   open = logical(igBeginPopupModal(name//c_null_char, c_null_ptr, flags))
   endfunction core_app_begin_popup_modal

   recursive subroutine core_app_end_popup()
   !< `EndPopup`.

   call igEndPopup()
   endsubroutine core_app_end_popup

   ! ---- text and buttons ---------------------------------------------------------------------------------------------
   recursive subroutine core_app_push_text_wrap_pos(x)
   !< `PushTextWrapPos(x)`.
   real(c_float), intent(in) :: x !< Wrap position (window coordinates) [pixels].

   call igPushTextWrapPos(x)
   endsubroutine core_app_push_text_wrap_pos

   recursive subroutine core_app_pop_text_wrap_pos()
   !< `PopTextWrapPos`.

   call igPopTextWrapPos()
   endsubroutine core_app_pop_text_wrap_pos

   recursive function core_app_cursor_pos_x() result(x)
   !< `GetCursorPosX` [pixels].
   real(c_float) :: x !< Abscissa.

   x = igGetCursorPosX()
   endfunction core_app_cursor_pos_x

   recursive subroutine core_app_text(text)
   !< `TextUnformatted(text)` (up to a NUL byte, as the C string).
   character(len=*), intent(in) :: text !< Text (UTF-8).

   call igTextUnformatted(text//c_null_char, c_null_ptr)
   endsubroutine core_app_text

   recursive subroutine core_app_spacing()
   !< `Spacing`.

   call igSpacing()
   endsubroutine core_app_spacing

   recursive subroutine core_app_same_line()
   !< `SameLine()`.

   call igSameLine(0.0_c_float, -1.0_c_float)
   endsubroutine core_app_same_line

   recursive function core_app_text_width(label) result(w)
   !< `CalcTextSize(label, NULL, true).x`: a label's width, its `##` part hidden [pixels].
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: w     !< Width.
   type(im_vec2)                :: s     !< Size.

   s = igCalcTextSize(label//c_null_char, c_null_ptr, .true._c_bool, -1.0_c_float)
   w = s%x
   endfunction core_app_text_width

   recursive function core_app_button(label, w, h) result(pressed)
   !< `Button(label, ImVec2(w, h))`.
   character(len=*), intent(in) :: label   !< Label.
   real(c_float),    intent(in) :: w, h    !< Size [pixels] (0: its text's).
   logical                      :: pressed !< Pressed.

   pressed = logical(igButton(label//c_null_char, im_vec2(w, h)))
   endfunction core_app_button

   recursive function core_app_frame_padding_x() result(x)
   !< The style's FramePadding.x [pixels].
   real(c_float) :: x    !< Padding.
   real(real64)  :: a, b !< The pair.

   call core_style_vec2(int(ImGuiStyleVar_FramePadding, int32), a, b)
   x = real(a, c_float)
   endfunction core_app_frame_padding_x

   ! ---- windows, keys, ids, time -------------------------------------------------------------------------------------
   recursive function core_app_window_appearing() result(yes)
   !< `IsWindowAppearing`.
   logical :: yes !< Appearing.

   yes = logical(igIsWindowAppearing())
   endfunction core_app_window_appearing

   recursive function core_app_window_focused(flags) result(yes)
   !< `IsWindowFocused(flags)`.
   integer(c_int), intent(in) :: flags !< ImGuiFocusedFlags.
   logical                    :: yes   !< Focused.

   yes = logical(igIsWindowFocused(flags))
   endfunction core_app_window_focused

   recursive function core_app_key_pressed(key) result(yes)
   !< `IsKeyPressed(key, false)`: pressed this frame, repeats not counted.
   integer(c_int), intent(in) :: key !< ImGuiKey.
   logical                    :: yes !< Pressed.

   yes = logical(igIsKeyPressed_Bool(key, .false._c_bool))
   endfunction core_app_key_pressed

   recursive function core_app_id(label) result(id)
   !< `GetID(label)` in the current ID stack (its bits).
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: id    !< ID.

   id = int(igGetID_Str(label//c_null_char), int32)
   endfunction core_app_id

   recursive function core_app_font_size() result(s)
   !< `GetFontSize` [pixels].
   real(c_float) :: s !< Size.

   s = igGetFontSize()
   endfunction core_app_font_size

   recursive function core_app_time() result(t)
   !< `GetTime` [s].
   real(real64) :: t !< Time.

   t = real(igGetTime(), real64)
   endfunction core_app_time

   recursive function core_app_has_context() result(yes)
   !< A Dear ImGui context exists.
   logical :: yes !< It does.

   yes = c_associated(igGetCurrentContext())
   endfunction core_app_has_context

   recursive function core_app_ini_text() result(text)
   !< Dear ImGui's settings as text (`SaveIniSettingsToMemory`): '' when none.
   character(len=:), allocatable           :: text  !< Settings.
   integer(c_size_t), target               :: n     !< Its length [bytes].
   type(c_ptr)                             :: p     !< Its bytes.
   character(kind=c_char), pointer         :: b(:)  !< The same.
   integer                                 :: i     !< Byte.

   n = 0_c_size_t
   p = igSaveIniSettingsToMemory(c_loc(n))
   if (.not. c_associated(p) .or. n <= 0_c_size_t) then
      text = ''
      return
   endif
   call c_f_pointer(p, b, [n])
   allocate(character(len=int(n)) :: text)
   do i = 1, int(n)
      text(i:i) = b(i)
   enddo
   endfunction core_app_ini_text

   ! ---- the splitter -------------------------------------------------------------------------------------------------
   recursive subroutine core_splitter(id, vertical, sizes, min_size, changed)
   !< FIGURE's splitter (native/figure_app.cpp's fig_splitter): a bar of the item spacing's thickness (at least 2
   !< pixels) across the space left, dragged by `SplitterBehavior` between two panes of `sizes`, none below `min_size`
   !< (< 0: the frame height); the test engine's item information given (label `id`). Nothing in a window that skips
   !< its items.
   character(len=*), intent(in)    :: id       !< Id, unique in the window.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sizes(2) !< The panes' sizes [pixels].
   real(real64),     intent(in)    :: min_size !< A pane's least size [pixels] (< 0: the frame height).
   logical,          intent(out)   :: changed  !< The sizes changed.
   integer(c_int)                  :: iid      !< Its ID.
   real(real64)                    :: sx, sy   !< Item spacing.
   real(real64)                    :: px, py   !< Cursor (screen).
   real(real64)                    :: aw, ah   !< Space left.
   real(c_float)                   :: t        !< The bar's thickness.
   real(c_float)                   :: m        !< Least size.
   real(c_float), target           :: a, b     !< The sizes, as Dear ImGui moves them.
   type(im_rect)                   :: bb       !< The bar.
   logical(c_bool)                 :: held     !< Not used.

   changed = .false.
   if (core_window_skip_items()) return
   iid = int(igGetID_Str(id//c_null_char), c_int)
   call core_style_vec2(int(ImGuiStyleVar_ItemSpacing, int32), sx, sy)
   call core_cursor_screen_pos(px, py)
   call core_content_region_avail(aw, ah)
   if (vertical) then
      t = max(2.0_c_float, real(sy, c_float))
   else
      t = max(2.0_c_float, real(sx, c_float))
   endif
   bb%Min = im_vec2(real(px, c_float), real(py, c_float))
   if (vertical) then
      bb%Max = im_vec2(bb%Min%x + real(aw, c_float), bb%Min%y + t)
   else
      bb%Max = im_vec2(bb%Min%x + t, bb%Min%y + max(real(ah, c_float), t))
   endif
   call core_item_size(real(bb%Max%x - bb%Min%x, real64), real(bb%Max%y - bb%Min%y, real64), 0.0_real64)
   a = real(sizes(1), c_float)
   b = real(sizes(2), c_float)
   if (min_size >= 0.0_real64) then
      m = real(min_size, c_float)
   else
      m = real(core_frame_height(), c_float)
   endif
   held = igSplitterBehavior(bb, iid, merge(1_c_int, 0_c_int, vertical), c_loc(a), c_loc(b), m, m, 4.0_c_float, &
                             0.04_c_float, 0_c_int) ! (ImGuiAxis_Y 1, ImGuiAxis_X 0)
   call figure_app_item_info(iid, id//c_null_char)
   if (a /= real(sizes(1), c_float) .or. b /= real(sizes(2), c_float)) then
      sizes(1) = real(a, real64)
      sizes(2) = real(b, real64)
      changed = .true.
   endif
   endsubroutine core_splitter
endmodule figure_core_app
