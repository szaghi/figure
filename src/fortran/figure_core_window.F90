!< figure_core_window, implementation B of the seam: windows, scrolling, focus, layout steps and the last item's geometry.
module figure_core_window
!< figure_core_window, implementation B of the seam: windows, scrolling, focus, layout steps and the last item's geometry.
!<
!< szaghi/figure#15 G3 H9 (K11): the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_window.F90), each procedure Dear ImGui's call of A as implementation B's procedure of
!< the same name over the seam's context (figure_core_state's `cs_ctx`): figure_ui_window's `ui_begin`,
!< `ui_set_next_window_*`; figure_ui_dock's `ui_set_next_window_dock_id`; figure_ui_layout's scrolling, cursor, width,
!< indent and line steps; figure_ui_context's focus and last-item queries; figure_ui_popup's
!< `ui_set_item_default_focus`; figure_ui_stack's colour stack; figure_ui_style's colour names. Two of src/lib's calls
!< have no B procedure of their own:
!<
!< - `SetWindowFocus(name)` (`core_window_focus`): Dear ImGui's own body (`FindWindowByName`, then `FocusWindow`) over
!<   B's `ui_find_window_by_name` and `ui_focus_window`;
!< - `ShowDemoWindow` (`core_show_demo_window`): Dear ImGui's demo is not part of B (h9-design.md, decision 4): a window
!<   with the demo's title, place and size ("Dear ImGui Demo", at the work area's (650, 20), 550 x 680, first use)
!<   and a one-line notice, its close button the caller's `open`.
!<
!< Sizes and positions are `real(real64)` [pixels], given to B in single precision (Dear ImGui's own).
use, intrinsic :: iso_c_binding, only : c_bool, c_float, c_ptr, c_associated, c_f_pointer
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_MenuBar
use figure_core_state, only : cs_ctx
use figure_ui_context, only : ui_find_window_by_name, ui_focus_window, ui_get_item_rect_min, ui_is_item_clicked, &
                              ui_is_item_hovered, ui_is_item_toggled_open, ui_set_keyboard_focus_here
use figure_ui_dock, only : ui_set_next_window_dock_id
use figure_ui_layout, only : ui_align_text_to_frame_padding, ui_calc_item_width, ui_get_cursor_start_pos,     &
                             ui_get_frame_height_with_spacing, ui_get_scroll_max_x, ui_get_scroll_max_y,      &
                             ui_get_scroll_x, ui_get_scroll_y, ui_get_text_line_height,                       &
                             ui_get_text_line_height_with_spacing, ui_indent, ui_new_line, ui_pop_item_width, &
                             ui_same_line, ui_set_next_item_width, ui_set_scroll_from_pos_x,                 &
                             ui_set_scroll_from_pos_y, ui_set_scroll_here_x, ui_set_scroll_here_y,           &
                             ui_set_scroll_x, ui_set_scroll_y, ui_unindent
use figure_ui_popup, only : ui_set_item_default_focus
use figure_ui_stack, only : ui_pop_style_color, ui_push_style_color
use figure_ui_style, only : style_color_name
use figure_ui_widgets, only : ui_text_wrapped
use figure_ui_window, only : ui_begin, ui_end, ui_set_next_window_collapsed, ui_set_next_window_pos, &
                             ui_set_next_window_size

implicit none
private
public :: core_window_begin, core_window_focus, core_next_window_size, core_next_window_collapsed, core_next_window_dock
public :: core_show_demo_window
public :: core_scroll_x, core_scroll_y, core_scroll_max_x, core_scroll_max_y, core_set_scroll_x, core_set_scroll_y
public :: core_set_scroll_here_x, core_set_scroll_here_y, core_set_scroll_from_pos_x, core_set_scroll_from_pos_y
public :: core_cursor_start_pos, core_set_keyboard_focus_here, core_set_item_default_focus
public :: core_set_next_item_width, core_item_width_pop, core_calc_item_width, core_align_text_to_frame_padding
public :: core_new_line, core_indent, core_unindent, core_same_line_ex
public :: core_text_line_height, core_text_line_height_with_spacing, core_frame_height_with_spacing
public :: core_item_rect_min, core_item_hovered_ex, core_item_clicked, core_item_toggled_open
public :: core_push_style_color, core_pop_style_color, core_style_color_name

character(len=*), parameter :: DEMO_TITLE = 'Dear ImGui Demo' !< ShowDemoWindow's window.
character(len=*), parameter :: DEMO_NOTICE = &
   "Dear ImGui's demo is not part of FIGURE's own core: this window stands in for it." !< The demo's stand-in text.

contains
   ! ---- windows ------------------------------------------------------------------------------------------------------
   recursive function core_window_begin(name, open_flag, flags) result(visible)
   !< `Begin(name, p_open, flags)`: a window, with a close button when `open_flag` is a C `bool*` (the caller's copy
   !< of its flag, or a registered window's), none when it is null. End it with figure_core's `core_end_window`,
   !< whatever the result.
   character(len=*), intent(in) :: name      !< Title (and ID).
   type(c_ptr),      intent(in) :: open_flag !< C `bool*` of the close button, or null.
   integer(int32),   intent(in) :: flags     !< `ImGuiWindowFlags`.
   logical                      :: visible   !< Not collapsed nor clipped: its items are to be drawn.
   logical(c_bool), pointer     :: f         !< The flag.
   logical                      :: o         !< Its value.

   if (c_associated(open_flag)) then
      call c_f_pointer(open_flag, f)
      o = logical(f)
      visible = ui_begin(cs_ctx, name, flags, o)
      f = logical(o, c_bool)
   else
      visible = ui_begin(cs_ctx, name, flags)
   endif
   endfunction core_window_begin

   recursive subroutine core_window_focus(name)
   !< `SetWindowFocus(name)`: the window `name` brought forward and given the keyboard. B: Dear ImGui's body
   !< (`FindWindowByName`, `FocusWindow`); nothing for a window not created yet.
   character(len=*), intent(in) :: name !< Window name.
   integer(int32)               :: w    !< The window.

   w = ui_find_window_by_name(cs_ctx, name)
   if (w /= 0_int32) call ui_focus_window(cs_ctx, w)
   endsubroutine core_window_focus

   recursive subroutine core_next_window_size(w, h, cond)
   !< `SetNextWindowSize(ImVec2(w, h), cond)`.
   real(real64),   intent(in) :: w, h !< Size [pixels].
   integer(int32), intent(in) :: cond !< `ImGuiCond`.

   call ui_set_next_window_size(cs_ctx, real(w, c_float), real(h, c_float), cond)
   endsubroutine core_next_window_size

   recursive subroutine core_next_window_collapsed(collapsed, cond)
   !< `SetNextWindowCollapsed(collapsed, cond)`.
   logical,        intent(in) :: collapsed !< Collapsed.
   integer(int32), intent(in) :: cond      !< `ImGuiCond`.

   call ui_set_next_window_collapsed(cs_ctx, collapsed, cond)
   endsubroutine core_next_window_collapsed

   recursive subroutine core_next_window_dock(id, cond)
   !< `SetNextWindowDockID(id, cond)`: the next window docked into the node `id`.
   integer(int32), intent(in) :: id   !< Dock node (ImGuiID's bits).
   integer(int32), intent(in) :: cond !< `ImGuiCond`.

   call ui_set_next_window_dock_id(cs_ctx, id, cond)
   endsubroutine core_next_window_dock

   recursive subroutine core_show_demo_window(open)
   !< `ShowDemoWindow(p_open)`: Dear ImGui's demo window; with `open`, a close button that sets it false. B: a window
   !< with the demo's title, place and size, and a notice (Dear ImGui's demo is not B's).
   logical, intent(inout), optional :: open !< Open.

   call ui_set_next_window_pos(cs_ctx, cs_ctx%work_pos(1) + 650.0_c_float, cs_ctx%work_pos(2) + 20.0_c_float, &
                               int(ImGuiCond_FirstUseEver, int32))
   call ui_set_next_window_size(cs_ctx, 550.0_c_float, 680.0_c_float, int(ImGuiCond_FirstUseEver, int32))
   if (present(open)) then
      if (ui_begin(cs_ctx, DEMO_TITLE, int(ImGuiWindowFlags_MenuBar, int32), open)) &
         call ui_text_wrapped(cs_ctx, DEMO_NOTICE)
   else
      if (ui_begin(cs_ctx, DEMO_TITLE, int(ImGuiWindowFlags_MenuBar, int32))) call ui_text_wrapped(cs_ctx, DEMO_NOTICE)
   endif
   call ui_end(cs_ctx)
   endsubroutine core_show_demo_window

   ! ---- scrolling ----------------------------------------------------------------------------------------------------
   recursive function core_scroll_x() result(x)
   !< `GetScrollX` [pixels].
   real(real64) :: x !< Horizontal scroll.

   x = real(ui_get_scroll_x(cs_ctx), real64)
   endfunction core_scroll_x

   recursive function core_scroll_y() result(y)
   !< `GetScrollY` [pixels].
   real(real64) :: y !< Vertical scroll.

   y = real(ui_get_scroll_y(cs_ctx), real64)
   endfunction core_scroll_y

   recursive function core_scroll_max_x() result(x)
   !< `GetScrollMaxX` [pixels].
   real(real64) :: x !< Largest horizontal scroll.

   x = real(ui_get_scroll_max_x(cs_ctx), real64)
   endfunction core_scroll_max_x

   recursive function core_scroll_max_y() result(y)
   !< `GetScrollMaxY` [pixels].
   real(real64) :: y !< Largest vertical scroll.

   y = real(ui_get_scroll_max_y(cs_ctx), real64)
   endfunction core_scroll_max_y

   recursive subroutine core_set_scroll_x(x)
   !< `SetScrollX(x)`.
   real(real64), intent(in) :: x !< Horizontal scroll [pixels].

   call ui_set_scroll_x(cs_ctx, real(x, c_float))
   endsubroutine core_set_scroll_x

   recursive subroutine core_set_scroll_y(y)
   !< `SetScrollY(y)`.
   real(real64), intent(in) :: y !< Vertical scroll [pixels].

   call ui_set_scroll_y(cs_ctx, real(y, c_float))
   endsubroutine core_set_scroll_y

   recursive subroutine core_set_scroll_here_x(ratio)
   !< `SetScrollHereX(ratio)`.
   real(real64), intent(in) :: ratio !< Where the last item goes, in [0, 1] of the visible width.

   call ui_set_scroll_here_x(cs_ctx, real(ratio, c_float))
   endsubroutine core_set_scroll_here_x

   recursive subroutine core_set_scroll_here_y(ratio)
   !< `SetScrollHereY(ratio)`.
   real(real64), intent(in) :: ratio !< Where the last item goes, in [0, 1] of the visible height.

   call ui_set_scroll_here_y(cs_ctx, real(ratio, c_float))
   endsubroutine core_set_scroll_here_y

   recursive subroutine core_set_scroll_from_pos_x(local_x, ratio)
   !< `SetScrollFromPosX(local_x, ratio)`.
   real(real64), intent(in) :: local_x !< Point, in window coordinates [pixels].
   real(real64), intent(in) :: ratio   !< Where it goes, in [0, 1] of the visible width.

   call ui_set_scroll_from_pos_x(cs_ctx, real(local_x, c_float), real(ratio, c_float))
   endsubroutine core_set_scroll_from_pos_x

   recursive subroutine core_set_scroll_from_pos_y(local_y, ratio)
   !< `SetScrollFromPosY(local_y, ratio)`.
   real(real64), intent(in) :: local_y !< Point, in window coordinates [pixels].
   real(real64), intent(in) :: ratio   !< Where it goes, in [0, 1] of the visible height.

   call ui_set_scroll_from_pos_y(cs_ctx, real(local_y, c_float), real(ratio, c_float))
   endsubroutine core_set_scroll_from_pos_y

   recursive subroutine core_cursor_start_pos(x, y)
   !< `GetCursorStartPos`: where the content starts, in window coordinates [pixels] (it moves with the scroll).
   real(real64), intent(out) :: x, y !< Position.
   real(c_float)             :: p(2) !< B's value.

   p = ui_get_cursor_start_pos(cs_ctx)
   x = real(p(1), real64)
   y = real(p(2), real64)
   endsubroutine core_cursor_start_pos

   ! ---- focus --------------------------------------------------------------------------------------------------------
   recursive subroutine core_set_keyboard_focus_here(offset)
   !< `SetKeyboardFocusHere(offset)`.
   integer(int32), intent(in) :: offset !< 0 the next item, 1 the one after, -1 the last.

   call ui_set_keyboard_focus_here(cs_ctx, offset)
   endsubroutine core_set_keyboard_focus_here

   recursive subroutine core_set_item_default_focus()
   !< `SetItemDefaultFocus`.

   call ui_set_item_default_focus(cs_ctx)
   endsubroutine core_set_item_default_focus

   ! ---- layout -------------------------------------------------------------------------------------------------------
   recursive subroutine core_set_next_item_width(width)
   !< `SetNextItemWidth(width)`.
   real(real64), intent(in) :: width !< Width [pixels]; < 0: up to that distance from the right edge.

   call ui_set_next_item_width(cs_ctx, real(width, c_float))
   endsubroutine core_set_next_item_width

   recursive subroutine core_item_width_pop()
   !< `PopItemWidth` (after figure_core's `core_push_item_width`).

   call ui_pop_item_width(cs_ctx)
   endsubroutine core_item_width_pop

   recursive function core_calc_item_width() result(w)
   !< `CalcItemWidth` [pixels]: the width of the next item.
   real(real64) :: w !< Width.

   w = real(ui_calc_item_width(cs_ctx), real64)
   endfunction core_calc_item_width

   recursive subroutine core_align_text_to_frame_padding()
   !< `AlignTextToFramePadding`.

   call ui_align_text_to_frame_padding(cs_ctx)
   endsubroutine core_align_text_to_frame_padding

   recursive subroutine core_new_line()
   !< `NewLine`.

   call ui_new_line(cs_ctx)
   endsubroutine core_new_line

   recursive subroutine core_indent(width)
   !< `Indent(width)`.
   real(real64), intent(in) :: width !< Indent [pixels] (0: the style's indent spacing).

   call ui_indent(cs_ctx, real(width, c_float))
   endsubroutine core_indent

   recursive subroutine core_unindent(width)
   !< `Unindent(width)`.
   real(real64), intent(in) :: width !< Indent removed [pixels] (0: the style's indent spacing).

   call ui_unindent(cs_ctx, real(width, c_float))
   endsubroutine core_unindent

   recursive subroutine core_same_line_ex(offset, spacing)
   !< `SameLine(offset, spacing)`.
   real(real64), intent(in) :: offset  !< Distance from the window's left edge [pixels] (0: after the last item).
   real(real64), intent(in) :: spacing !< Spacing [pixels] (< 0: the style's).

   call ui_same_line(cs_ctx, real(offset, c_float), real(spacing, c_float))
   endsubroutine core_same_line_ex

   recursive function core_text_line_height() result(h)
   !< `GetTextLineHeight` [pixels].
   real(real64) :: h !< Height.

   h = real(ui_get_text_line_height(cs_ctx), real64)
   endfunction core_text_line_height

   recursive function core_text_line_height_with_spacing() result(h)
   !< `GetTextLineHeightWithSpacing` [pixels].
   real(real64) :: h !< Height.

   h = real(ui_get_text_line_height_with_spacing(cs_ctx), real64)
   endfunction core_text_line_height_with_spacing

   recursive function core_frame_height_with_spacing() result(h)
   !< `GetFrameHeightWithSpacing` [pixels].
   real(real64) :: h !< Height.

   h = real(ui_get_frame_height_with_spacing(cs_ctx), real64)
   endfunction core_frame_height_with_spacing

   ! ---- the last item ------------------------------------------------------------------------------------------------
   recursive subroutine core_item_rect_min(x, y)
   !< `GetItemRectMin`: the last item's top-left corner [screen pixels].
   real(real64), intent(out) :: x, y !< Corner.
   real(c_float)             :: p(2) !< B's value.

   p = ui_get_item_rect_min(cs_ctx)
   x = real(p(1), real64)
   y = real(p(2), real64)
   endsubroutine core_item_rect_min

   recursive function core_item_hovered_ex(flags) result(yes)
   !< `IsItemHovered(flags)`.
   integer(int32), intent(in) :: flags !< `ImGuiHoveredFlags`.
   logical                    :: yes   !< Hovered.

   yes = ui_is_item_hovered(cs_ctx, flags)
   endfunction core_item_hovered_ex

   recursive function core_item_clicked(button) result(yes)
   !< `IsItemClicked(button)`.
   integer(int32), intent(in) :: button !< `ImGuiMouseButton`.
   logical                    :: yes    !< Clicked this frame.

   yes = ui_is_item_clicked(cs_ctx, button)
   endfunction core_item_clicked

   recursive function core_item_toggled_open() result(yes)
   !< `IsItemToggledOpen`.
   logical :: yes !< Opened or closed this frame.

   yes = ui_is_item_toggled_open(cs_ctx)
   endfunction core_item_toggled_open

   ! ---- style colours ------------------------------------------------------------------------------------------------
   recursive subroutine core_push_style_color(idx, rgba)
   !< `PushStyleColor(idx, ImVec4(rgba))`.
   integer(int32), intent(in) :: idx     !< `ImGuiCol_*`.
   real(real64),   intent(in) :: rgba(4) !< Colour, in [0, 1].
   real(c_float)              :: c(4)    !< Single precision.

   c = real(rgba, c_float)
   call ui_push_style_color(cs_ctx, idx, c)
   endsubroutine core_push_style_color

   recursive subroutine core_pop_style_color(count)
   !< `PopStyleColor(count)`.
   integer(int32), intent(in) :: count !< Colours.

   call ui_pop_style_color(cs_ctx, count)
   endsubroutine core_pop_style_color

   recursive function core_style_color_name(idx) result(name)
   !< `GetStyleColorName(idx)`: Dear ImGui's name of a style colour ('' for an unknown index).
   integer(int32), intent(in)    :: idx  !< `ImGuiCol_*`.
   character(len=:), allocatable :: name !< Its name.

   name = trim(style_color_name(idx))
   endfunction core_style_color_name
endmodule figure_core_window
