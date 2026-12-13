!< figure_core_text, the inner seam's calls for the code editor (implementation B: the Fortran core).
module figure_core_text
!< figure_core_text, the inner seam's calls for the code editor (implementation B: the Fortran core).
!<
!< szaghi/figure#15 G3 H9: the same names and interfaces as implementation A (src/paths/imgui/core/figure_core_text.F90,
!< over Dear ImGui), over B's context (figure_core_state's `cs_ctx`) and B's procedures (src/paths/fortran/core/): the
!< child window the editor draws in, its scroll, focus and style, the window's draw list (`GetWindowDrawList`: the
!< current window's, marked as written to), the keys, the characters typed, the mouse, tooltips and popups. A's reads of
!< Dear ImGui's state (native/figure_core_text.cpp's `fig_core_text_*`) are figure_ui_glue's `ui_fig_core_text_*`; the
!< scroll bar of TextDiff is figure_ui_window's `ui_scrollbar_ex` on its frame. `GetMouseDragDelta`,
!< `ResetMouseDragDelta` and `GetColorU32(ImU32)` are this module's, over the context's IO and style.
!<
!< The find and replace fields edit a buffer of the module (1023 bytes and a NUL), as A's.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int, c_int32_t, c_long_long, c_null_char
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiInputFlags_Repeat
use figure_core_state, only : cs_ctx
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_circle_filled, ui_dl_add_line, ui_dl_add_rect, ui_dl_add_rect_filled, &
                               ui_dl_pop_clip_rect, ui_dl_push_clip_rect
use figure_ui_glue, only : ui_fig_core_text_chars, ui_fig_core_text_glyphs, ui_fig_core_text_hscroll, ui_fig_core_text_ime, &
                           ui_fig_core_text_nav, ui_fig_core_text_state, ui_fig_core_text_vscroll
use figure_ui_io, only : io_mouse_pos_valid
use figure_ui_keys, only : ui_is_key_chord_pressed, ui_is_key_down_ex, ui_is_key_pressed_ex, ui_shortcut
use figure_ui_layout, only : ui_get_frame_height, ui_get_frame_height_with_spacing, ui_get_cursor_screen_pos,              &
                             ui_get_scroll_x, ui_get_scroll_y, ui_get_text_line_height_with_spacing, ui_get_window_pos,    &
                             ui_get_window_size, ui_invisible_button, ui_same_line, ui_set_cursor_screen_pos,             &
                             ui_set_next_item_width, ui_set_scroll_here_y, ui_set_scroll_x, ui_set_scroll_y
use figure_ui_popup, only : ui_begin_popup, ui_end_popup, ui_is_popup_open, ui_open_popup
use figure_ui_render, only : ui_add_text, ui_color_convert_u32, ui_color_u32, ui_render_char
use figure_ui_stack, only : ui_pop_style_color, ui_pop_style_var, ui_push_style_color, ui_push_style_var
use figure_ui_widgets, only : ui_button, ui_text
use figure_ui_widgets_text, only : ui_get_clipboard_text, ui_input_text, ui_set_clipboard_text
use figure_ui_window, only : ui_begin_child, ui_begin_tooltip, ui_end_child, ui_end_tooltip, ui_set_next_window_bg_alpha, &
                             ui_set_next_window_content_size, ui_set_next_window_focus, ui_set_next_window_pos,          &
                             ui_set_next_window_size

implicit none
private
public :: ct_state, ct_chars, ct_ime, ct_nav
public :: ct_begin_child, ct_end_child, ct_set_next_window_content_size, ct_set_next_window_focus
public :: ct_push_style_var_vec2, ct_pop_style_var, ct_push_style_color_u32, ct_pop_style_color
public :: ct_scroll, ct_set_scroll_x, ct_set_scroll_y, ct_cursor_screen_pos, ct_set_cursor_screen_pos, ct_window_pos
public :: ct_font_size, ct_line_height_with_spacing, ct_text_width, ct_color_u32, ct_style_color, ct_float4_to_u32
public :: ct_rect_filled, ct_rect, ct_line, ct_circle_filled, ct_text, ct_char, ct_push_clip, ct_pop_clip, ct_clip_rect
public :: ct_hovering_rect, ct_begin_tooltip, ct_end_tooltip, ct_text_unformatted
public :: ct_begin_popup, ct_end_popup, ct_popup_open, ct_window_focused, ct_window_hovered, ct_item_rect
public :: ct_push_id_int, ct_pop_id
public :: ct_shortcut, ct_key_pressed, ct_key_down, ct_want_keyboard, ct_mouse_pos, ct_mouse_down, ct_mouse_clicked
public :: ct_mouse_double_clicked, ct_mouse_released, ct_mouse_dragging, ct_mouse_drag_delta, ct_reset_mouse_drag_delta
public :: ct_set_mouse_cursor, ct_time, ct_window_size, ct_open_popup, ct_set_clipboard, ct_clipboard
public :: ct_style_u32, ct_frame_height, ct_frame_height_with_spacing, ct_invisible_button, ct_button, ct_content_avail
public :: ct_set_next_window_pos, ct_set_next_window_size, ct_set_next_window_bg_alpha, ct_set_next_item_width
public :: ct_set_keyboard_focus_here, ct_item_deactivated, ct_item_clicked, ct_begin_disabled, ct_end_disabled
public :: ct_same_line, ct_push_style_color_vec4, ct_key_chord_pressed, ct_clear_window_focus, ct_window_appearing
public :: ct_close_current_popup, ct_set_scroll_here_y, ct_bring_to_front, ct_input_text
public :: ct_hscroll, ct_vscroll, ct_get_id, ct_frame_count
public :: ct_glyphs

integer(int32), parameter :: INPUT_LEN = 1024_int32 !< The find and replace fields' buffer [bytes].
character(len=INPUT_LEN), save :: input !< The field being edited.

contains
   ! ---- helpers ------------------------------------------------------------------------------------------------------
   function wl() result(lw)
   !< The window whose list the current window draws into (`GetWindowDrawList()`: the current window written to).
   integer(int32) :: lw !< Window.

   lw = cs_ctx%windows(ui_write_window(cs_ctx))%dl_window
   endfunction wl

   ! ---- native/figure_core_text.cpp ----------------------------------------------------------------------------------
   subroutine ct_state(f, i)
   !< f: the window's InnerRect size (1, 2); the style's FontScaleDpi (3), InputTextCursorSize (4), Alpha (5); io's
   !< DeltaTime (6), MouseDoubleClickTime (7); the style's ScrollbarSize (8), ChildBorderSize (9), WindowPadding (10, 11),
   !< ItemSpacing (12, 13), FramePadding (14, 15); the window's width (16). i: the window's ScrollbarY (1), io's
   !< ConfigInputTextCursorBlink (2), ConfigMacOSXBehaviors (3), ConfigFlags (4); the window has a parent (5).
   real(c_float),  intent(out) :: f(16) !< Values.
   integer(c_int), intent(out) :: i(5)  !< Flags.

   call ui_fig_core_text_state(cs_ctx, f, i)
   endsubroutine ct_state

   function ct_chars(out, take) result(n)
   !< The characters typed this frame (`io.InputQueueCharacters`, up to size(out)); with `take`, the queue emptied.
   integer(c_int), intent(inout) :: out(:) !< Characters.
   logical,        intent(in)    :: take   !< Empty the queue.
   integer(c_int)                :: n      !< Characters typed (may exceed size(out)).

   n = ui_fig_core_text_chars(cs_ctx, out, take)
   endfunction ct_chars

   subroutine ct_ime(x, y, h)
   !< The input method shown at (x, y), a line of height h (`PlatformImeData`).
   real(c_float), intent(in) :: x, y, h !< Position, line height.

   call ui_fig_core_text_ime(cs_ctx, x, y, h)
   endsubroutine ct_ime

   subroutine ct_nav(scale)
   !< The fork's navigation-cursor workaround of the current child window.
   real(c_float), intent(in) :: scale !< The style's FontScaleDpi.

   call ui_fig_core_text_nav(cs_ctx, scale)
   endsubroutine ct_nav

   ! ---- windows, style -----------------------------------------------------------------------------------------------
   function ct_begin_child(id, w, h, child_flags, window_flags) result(open)
   !< `BeginChild(id, ImVec2(w, h), child_flags, window_flags)`: end it with `ct_end_child`, open or not.
   character(len=*), intent(in) :: id           !< ID.
   real(c_float),    intent(in) :: w, h         !< Size.
   integer(c_int),   intent(in) :: child_flags  !< `ImGuiChildFlags_*`.
   integer(c_int),   intent(in) :: window_flags !< `ImGuiWindowFlags_*`.
   logical                      :: open         !< Open.

   open = ui_begin_child(cs_ctx, id, w, h, child_flags, window_flags)
   endfunction ct_begin_child

   subroutine ct_end_child()
   !< `EndChild`.
   call ui_end_child(cs_ctx)
   endsubroutine ct_end_child

   subroutine ct_set_next_window_content_size(w, h)
   !< `SetNextWindowContentSize`.
   real(c_float), intent(in) :: w, h !< Size.

   call ui_set_next_window_content_size(cs_ctx, w, h)
   endsubroutine ct_set_next_window_content_size

   subroutine ct_set_next_window_focus()
   !< `SetNextWindowFocus`.
   call ui_set_next_window_focus(cs_ctx)
   endsubroutine ct_set_next_window_focus

   subroutine ct_push_style_var_vec2(idx, x, y)
   !< `PushStyleVar(idx, ImVec2(x, y))`.
   integer(c_int), intent(in) :: idx  !< `ImGuiStyleVar_*`.
   real(c_float),  intent(in) :: x, y !< Value.

   call ui_push_style_var(cs_ctx, idx, [x, y])
   endsubroutine ct_push_style_var_vec2

   subroutine ct_pop_style_var(n)
   !< `PopStyleVar(n)`.
   integer(c_int), intent(in) :: n !< Variables.

   call ui_pop_style_var(cs_ctx, n)
   endsubroutine ct_pop_style_var

   subroutine ct_push_style_color_u32(idx, col)
   !< `PushStyleColor(idx, col)`.
   integer(c_int), intent(in) :: idx !< `ImGuiCol_*`.
   integer(c_int), intent(in) :: col !< Packed colour.

   call ui_push_style_color(cs_ctx, idx, int(col, c_int32_t))
   endsubroutine ct_push_style_color_u32

   subroutine ct_pop_style_color(n)
   !< `PopStyleColor(n)`.
   integer(c_int), intent(in) :: n !< Colours.

   call ui_pop_style_color(cs_ctx, n)
   endsubroutine ct_pop_style_color

   subroutine ct_scroll(x, y)
   !< `GetScrollX`, `GetScrollY`.
   real(c_float), intent(out) :: x, y !< Scroll.

   x = ui_get_scroll_x(cs_ctx)
   y = ui_get_scroll_y(cs_ctx)
   endsubroutine ct_scroll

   subroutine ct_set_scroll_x(x)
   !< `SetScrollX`.
   real(c_float), intent(in) :: x !< Scroll.

   call ui_set_scroll_x(cs_ctx, x)
   endsubroutine ct_set_scroll_x

   subroutine ct_set_scroll_y(y)
   !< `SetScrollY`.
   real(c_float), intent(in) :: y !< Scroll.

   call ui_set_scroll_y(cs_ctx, y)
   endsubroutine ct_set_scroll_y

   subroutine ct_cursor_screen_pos(x, y)
   !< `GetCursorScreenPos`.
   real(c_float), intent(out) :: x, y !< Position.
   real(c_float)              :: p(2) !< Position.

   p = ui_get_cursor_screen_pos(cs_ctx)
   x = p(1)
   y = p(2)
   endsubroutine ct_cursor_screen_pos

   subroutine ct_set_cursor_screen_pos(x, y)
   !< `SetCursorScreenPos`.
   real(c_float), intent(in) :: x, y !< Position.

   call ui_set_cursor_screen_pos(cs_ctx, x, y)
   endsubroutine ct_set_cursor_screen_pos

   subroutine ct_window_pos(x, y)
   !< `GetWindowPos`.
   real(c_float), intent(out) :: x, y !< Position.
   real(c_float)              :: p(2) !< Position.

   p = ui_get_window_pos(cs_ctx)
   x = p(1)
   y = p(2)
   endsubroutine ct_window_pos

   function ct_font_size() result(s)
   !< `GetFontSize`.
   real(c_float) :: s !< Size.

   s = cs_ctx%font_size
   endfunction ct_font_size

   function ct_line_height_with_spacing() result(h)
   !< `GetTextLineHeightWithSpacing`.
   real(c_float) :: h !< Height.

   h = ui_get_text_line_height_with_spacing(cs_ctx)
   endfunction ct_line_height_with_spacing

   function ct_text_width(text) result(w)
   !< `CalcTextSize(text).x`.
   character(len=*), intent(in) :: text !< Text.
   real(c_float)                :: w    !< Width.
   real(c_float)                :: s(2) !< Size.

   s = ui_calc_text_size(cs_ctx, text)
   w = s(1)
   endfunction ct_text_width

   function ct_color_u32(col) result(c)
   !< `GetColorU32(col)` (the style's Alpha applied: the alpha byte scaled, truncated, unless the style's alpha is 1).
   integer(c_int), intent(in) :: col !< Packed colour.
   integer(c_int)             :: c   !< Packed colour.
   integer(int64)             :: u   !< Unsigned colour.
   integer(int64)             :: a   !< Alpha byte.

   c = col
   if (cs_ctx%style%alpha >= 1.0_c_float) return
   u = iand(int(col, int64), 4294967295_int64)
   a = int(real(ishft(u, -24), c_float) * cs_ctx%style%alpha, int64)
   u = ior(iand(u, 16777215_int64), ishft(a, 24))
   if (u > 2147483647_int64) u = u - 4294967296_int64
   c = int(u, c_int)
   endfunction ct_color_u32

   subroutine ct_style_color(idx, rgba)
   !< `GetStyle().Colors[idx]`.
   integer(c_int), intent(in)  :: idx     !< `ImGuiCol_*`.
   real(c_float),  intent(out) :: rgba(4) !< Colour.

   rgba = cs_ctx%style%colors(:, idx)
   endsubroutine ct_style_color

   function ct_float4_to_u32(rgba) result(c)
   !< `ColorConvertFloat4ToU32`.
   real(c_float), intent(in) :: rgba(4) !< Colour.
   integer(c_int)            :: c       !< Packed colour.

   c = ui_color_convert_u32(rgba)
   endfunction ct_float4_to_u32

   ! ---- the window's draw list ---------------------------------------------------------------------------------------
   subroutine ct_rect_filled(x0, y0, x1, y1, col)
   !< The window's `AddRectFilled` (no rounding).
   real(c_float),  intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int), intent(in) :: col            !< Colour.
   integer(int32)             :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_add_rect_filled(cs_ctx%windows(lw)%draw_list, x0, y0, x1, y1, col, 0.0_c_float, 0_c_int)
   endsubroutine ct_rect_filled

   subroutine ct_rect(x0, y0, x1, y1, col)
   !< The window's `AddRect` (no rounding, thickness 1).
   real(c_float),  intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int), intent(in) :: col            !< Colour.
   integer(int32)             :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_add_rect(cs_ctx%windows(lw)%draw_list, x0, y0, x1, y1, col, 0.0_c_float, 1.0_c_float, 0_c_int)
   endsubroutine ct_rect

   subroutine ct_line(x1, y1, x2, y2, col)
   !< The window's `AddLine` (thickness 1).
   real(c_float),  intent(in) :: x1, y1, x2, y2 !< Ends.
   integer(c_int), intent(in) :: col            !< Colour.
   integer(int32)             :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_add_line(cs_ctx%windows(lw)%draw_list, x1, y1, x2, y2, col, 1.0_c_float, 0_c_int)
   endsubroutine ct_line

   subroutine ct_circle_filled(x, y, radius, col, segments)
   !< The window's `AddCircleFilled`.
   real(c_float),  intent(in) :: x, y, radius !< Centre, radius.
   integer(c_int), intent(in) :: col          !< Colour.
   integer(c_int), intent(in) :: segments     !< Segments.
   integer(int32)             :: lw           !< Window whose list.

   lw = wl()
   call ui_dl_add_circle_filled(cs_ctx%windows(lw)%draw_list, x, y, radius, col, segments)
   endsubroutine ct_circle_filled

   subroutine ct_text(x, y, col, text)
   !< The window's `AddText` (the current font).
   real(c_float),    intent(in) :: x, y !< Position.
   integer(c_int),   intent(in) :: col  !< Colour.
   character(len=*), intent(in) :: text !< Text (UTF-8).

   if (ui_write_window(cs_ctx) > 0_int32) call ui_add_text(cs_ctx, x, y, col, text)
   endsubroutine ct_text

   subroutine ct_char(x, y, col, cp)
   !< `GetFont()->RenderChar(GetWindowDrawList(), GetFontSize(), ImVec2(x, y), col, cp)`.
   real(c_float),  intent(in) :: x, y !< Position.
   integer(c_int), intent(in) :: col  !< Colour.
   integer(c_int), intent(in) :: cp   !< Code point.

   call ui_render_char(cs_ctx, wl(), cs_ctx%font_size, x, y, col, cp)
   endsubroutine ct_char

   subroutine ct_glyphs(n, x, y, col, cp)
   !< n glyphs of one row at y, in order, each as `ct_char` draws it (`font->RenderChar(drawList, fontSize, ImVec2(x(k),
   !< y), col(k), cp(k))`), the font, the list and the size taken once (szaghi/figure#16 S10: the fork's `renderText`
   !< keeps them; one call a run).
   integer(c_int), intent(in) :: n      !< Glyphs.
   real(c_float),  intent(in) :: x(*)   !< Their x.
   real(c_float),  intent(in) :: y      !< The row's y.
   integer(c_int), intent(in) :: col(*) !< Their colours.
   integer(c_int), intent(in) :: cp(*)  !< Their code points.

   if (n > 0_c_int) call ui_fig_core_text_glyphs(cs_ctx, n, x, y, col, cp)
   endsubroutine ct_glyphs

   subroutine ct_push_clip(x0, y0, x1, y1, intersect)
   !< The window's draw list's `PushClipRect`.
   real(c_float), intent(in) :: x0, y0, x1, y1 !< Corners.
   logical,       intent(in) :: intersect      !< With the current one.
   integer(int32)            :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_push_clip_rect(cs_ctx%windows(lw)%draw_list, x0, y0, x1, y1, intersect)
   endsubroutine ct_push_clip

   subroutine ct_pop_clip()
   !< The window's draw list's `PopClipRect`.
   integer(int32) :: lw !< Window whose list.

   lw = wl()
   call ui_dl_pop_clip_rect(cs_ctx%windows(lw)%draw_list)
   endsubroutine ct_pop_clip

   subroutine ct_clip_rect(x0, y0, x1, y1)
   !< The window's draw list's `GetClipRectMin`, `GetClipRectMax` (the top of its clip stack).
   real(c_float), intent(out) :: x0, y0, x1, y1 !< Corners.
   integer(int32)             :: lw             !< Window whose list.

   lw = wl()
   associate(l => cs_ctx%windows(lw)%draw_list)
   x0 = l%hdr_clip(1)
   y0 = l%hdr_clip(2)
   x1 = l%hdr_clip(3)
   y1 = l%hdr_clip(4)
   endassociate
   endsubroutine ct_clip_rect

   ! ---- items, popups ------------------------------------------------------------------------------------------------
   function ct_hovering_rect(x0, y0, x1, y1) result(yes)
   !< `IsMouseHoveringRect` (clipped).
   real(c_float), intent(in) :: x0, y0, x1, y1 !< Corners.
   logical                   :: yes            !< Hovered.

   yes = ui_is_mouse_hovering_rect(cs_ctx, x0, y0, x1, y1, .true.)
   endfunction ct_hovering_rect

   function ct_begin_tooltip() result(open)
   !< `BeginTooltip`.
   logical :: open !< Open (end it with `ct_end_tooltip`).

   open = ui_begin_tooltip(cs_ctx)
   endfunction ct_begin_tooltip

   subroutine ct_end_tooltip()
   !< `EndTooltip`.
   call ui_end_tooltip(cs_ctx)
   endsubroutine ct_end_tooltip

   subroutine ct_text_unformatted(text)
   !< `TextUnformatted`.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(cs_ctx, text)
   endsubroutine ct_text_unformatted

   function ct_begin_popup(id, flags) result(open)
   !< `BeginPopup(id, flags)`.
   character(len=*), intent(in) :: id    !< Popup.
   integer(c_int),   intent(in) :: flags !< `ImGuiWindowFlags_*`.
   logical                      :: open  !< Open (end it with `ct_end_popup`).

   open = ui_begin_popup(cs_ctx, id, flags)
   endfunction ct_begin_popup

   subroutine ct_end_popup()
   !< `EndPopup`.
   call ui_end_popup(cs_ctx)
   endsubroutine ct_end_popup

   function ct_popup_open(id) result(open)
   !< `IsPopupOpen(id)`.
   character(len=*), intent(in) :: id   !< Popup.
   logical                      :: open !< Open.

   open = ui_is_popup_open(cs_ctx, id, 0_int32)
   endfunction ct_popup_open

   function ct_window_focused() result(yes)
   !< `IsWindowFocused()`.
   logical :: yes !< Focused.

   yes = ui_is_window_focused(cs_ctx)
   endfunction ct_window_focused

   function ct_window_hovered() result(yes)
   !< `IsWindowHovered()`.
   logical :: yes !< Hovered.

   yes = ui_is_window_hovered(cs_ctx, 0_int32)
   endfunction ct_window_hovered

   subroutine ct_item_rect(x0, y0, x1, y1)
   !< `GetItemRectMin`, `GetItemRectMax`.
   real(c_float), intent(out) :: x0, y0, x1, y1 !< Corners.

   x0 = cs_ctx%last_item_rect(1)
   y0 = cs_ctx%last_item_rect(2)
   x1 = cs_ctx%last_item_rect(3)
   y1 = cs_ctx%last_item_rect(4)
   endsubroutine ct_item_rect

   subroutine ct_push_id_int(i)
   !< `PushID(int)`.
   integer(c_int), intent(in) :: i !< ID.

   call ui_push_id_int(cs_ctx, i)
   endsubroutine ct_push_id_int

   subroutine ct_pop_id()
   !< `PopID`.
   call ui_pop_id(cs_ctx)
   endsubroutine ct_pop_id

   ! ---- keys and mouse -----------------------------------------------------------------------------------------------
   function ct_shortcut(chord, flags) result(yes)
   !< `Shortcut(chord, flags)`.
   integer(c_int), intent(in) :: chord !< `ImGuiKey_*` with `ImGuiMod_*`.
   integer(c_int), intent(in) :: flags !< `ImGuiInputFlags_*`.
   logical                    :: yes   !< Pressed (routed to the window).

   yes = ui_shortcut(cs_ctx, chord, flags)
   endfunction ct_shortcut

   function ct_key_pressed(key) result(yes)
   !< `IsKeyPressed(key)` (repeating).
   integer(c_int), intent(in) :: key !< `ImGuiKey_*`.
   logical                    :: yes !< Pressed.

   yes = ui_is_key_pressed_ex(cs_ctx, key, ImGuiInputFlags_Repeat)
   endfunction ct_key_pressed

   function ct_key_down(key) result(yes)
   !< `IsKeyDown(key)` (a key or an `ImGuiMod_*`).
   integer(c_int), intent(in) :: key !< Key.
   logical                    :: yes !< Down.

   yes = ui_is_key_down_ex(cs_ctx, key)
   endfunction ct_key_down

   subroutine ct_want_keyboard()
   !< `SetNextFrameWantCaptureKeyboard(true)`: nothing on B (no capture flags; the platform reads none on the path).
   endsubroutine ct_want_keyboard

   subroutine ct_mouse_pos(x, y)
   !< `GetMousePos`.
   real(c_float), intent(out) :: x, y !< Position.

   x = cs_ctx%io%mouse_pos(1)
   y = cs_ctx%io%mouse_pos(2)
   endsubroutine ct_mouse_pos

   function ct_mouse_down(button) result(yes)
   !< `IsMouseDown(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Down.

   yes = ui_is_mouse_down(cs_ctx, button)
   endfunction ct_mouse_down

   function ct_mouse_clicked(button) result(yes)
   !< `IsMouseClicked(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Clicked.

   yes = ui_is_mouse_clicked(cs_ctx, button)
   endfunction ct_mouse_clicked

   function ct_mouse_double_clicked(button) result(yes)
   !< `IsMouseDoubleClicked(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Double clicked.

   yes = ui_is_mouse_double_clicked(cs_ctx, button)
   endfunction ct_mouse_double_clicked

   function ct_mouse_released(button) result(yes)
   !< `IsMouseReleased(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Released.

   yes = ui_is_mouse_released(cs_ctx, button)
   endfunction ct_mouse_released

   function ct_mouse_dragging(button) result(yes)
   !< `IsMouseDragging(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Dragging.

   yes = ui_is_mouse_dragging(cs_ctx, button)
   endfunction ct_mouse_dragging

   subroutine ct_mouse_drag_delta(button, dx, dy)
   !< `GetMouseDragDelta(button)`: from where the button went down to the mouse, while it is down or released this
   !< frame and once dragged past io's threshold (both positions valid); 0 otherwise.
   integer(c_int), intent(in)  :: button !< Button.
   real(c_float),  intent(out) :: dx, dy !< Delta.
   real(c_float)               :: t      !< Threshold.

   dx = 0.0_c_float
   dy = 0.0_c_float
   associate(io => cs_ctx%io)
   t = io%mouse_drag_threshold
   if (.not. (io%mouse_down(button) .or. io%mouse_released(button))) return
   if (io%mouse_drag_max_distance_sqr(button) < t * t) return
   if (.not. (io_mouse_pos_valid(io%mouse_pos(1), io%mouse_pos(2)) .and. &
              io_mouse_pos_valid(io%mouse_clicked_pos(1, button), io%mouse_clicked_pos(2, button)))) return
   dx = io%mouse_pos(1) - io%mouse_clicked_pos(1, button)
   dy = io%mouse_pos(2) - io%mouse_clicked_pos(2, button)
   endassociate
   endsubroutine ct_mouse_drag_delta

   subroutine ct_reset_mouse_drag_delta(button)
   !< `ResetMouseDragDelta(button)`: the button's click place moved to the mouse.
   integer(c_int), intent(in) :: button !< Button.

   cs_ctx%io%mouse_clicked_pos(:, button) = cs_ctx%io%mouse_pos
   endsubroutine ct_reset_mouse_drag_delta

   subroutine ct_set_mouse_cursor(cursor)
   !< `SetMouseCursor`.
   integer(c_int), intent(in) :: cursor !< `ImGuiMouseCursor_*`.

   call ui_set_mouse_cursor(cs_ctx, cursor)
   endsubroutine ct_set_mouse_cursor

   function ct_time() result(t)
   !< `GetTime`.
   real(c_double) :: t !< Time [s].

   t = cs_ctx%io%time
   endfunction ct_time

   subroutine ct_window_size(w, h)
   !< `GetWindowSize`.
   real(c_float), intent(out) :: w, h !< Size.
   real(c_float)              :: s(2) !< Size.

   s = ui_get_window_size(cs_ctx)
   w = s(1)
   h = s(2)
   endsubroutine ct_window_size

   subroutine ct_open_popup(id)
   !< `OpenPopup(id)`.
   character(len=*), intent(in) :: id !< Popup.

   call ui_open_popup(cs_ctx, id, 0_int32)
   endsubroutine ct_open_popup

   subroutine ct_set_clipboard(text)
   !< `SetClipboardText`.
   character(len=*), intent(in) :: text !< Text (UTF-8).

   call ui_set_clipboard_text(cs_ctx, text)
   endsubroutine ct_set_clipboard

   function ct_clipboard(text) result(got)
   !< `GetClipboardText`: false for no text (NULL).
   character(len=:), allocatable, intent(out) :: text !< Text.
   logical                                    :: got  !< Text there.

   call ui_get_clipboard_text(cs_ctx, text, got)
   if (.not. allocated(text)) text = ''
   endfunction ct_clipboard

   ! ---- widgets ------------------------------------------------------------------------------------------------------
   function ct_style_u32(idx) result(c)
   !< `GetColorU32(idx)`.
   integer(c_int), intent(in) :: idx !< `ImGuiCol_*`.
   integer(c_int)             :: c   !< Packed colour.

   c = ui_color_u32(cs_ctx, idx)
   endfunction ct_style_u32

   function ct_frame_height() result(h)
   !< `GetFrameHeight`.
   real(c_float) :: h !< Height.

   h = ui_get_frame_height(cs_ctx)
   endfunction ct_frame_height

   function ct_frame_height_with_spacing() result(h)
   !< `GetFrameHeightWithSpacing`.
   real(c_float) :: h !< Height.

   h = ui_get_frame_height_with_spacing(cs_ctx)
   endfunction ct_frame_height_with_spacing

   function ct_invisible_button(id, w, h) result(pressed)
   !< `InvisibleButton(id, ImVec2(w, h))`.
   character(len=*), intent(in) :: id      !< ID.
   real(c_float),    intent(in) :: w, h    !< Size.
   logical                      :: pressed !< Pressed.

   pressed = ui_invisible_button(cs_ctx, id, w, h, 0_int32)
   endfunction ct_invisible_button

   function ct_button(label, w, h) result(pressed)
   !< `Button(label, ImVec2(w, h))`.
   character(len=*), intent(in) :: label   !< Label.
   real(c_float),    intent(in) :: w, h    !< Size.
   logical                      :: pressed !< Pressed.

   pressed = ui_button(cs_ctx, label, w, h)
   endfunction ct_button

   subroutine ct_content_avail(w, h)
   !< `GetContentRegionAvail`.
   real(c_float), intent(out) :: w, h !< Size.
   real(c_float)              :: s(2) !< Size.

   s = ui_get_content_region_avail(cs_ctx)
   w = s(1)
   h = s(2)
   endsubroutine ct_content_avail

   subroutine ct_set_next_window_pos(x, y)
   !< `SetNextWindowPos(ImVec2(x, y))`.
   real(c_float), intent(in) :: x, y !< Position.

   call ui_set_next_window_pos(cs_ctx, x, y, 0_int32, 0.0_c_float, 0.0_c_float)
   endsubroutine ct_set_next_window_pos

   subroutine ct_set_next_window_size(w, h)
   !< `SetNextWindowSize(ImVec2(w, h))`.
   real(c_float), intent(in) :: w, h !< Size.

   call ui_set_next_window_size(cs_ctx, w, h, 0_int32)
   endsubroutine ct_set_next_window_size

   subroutine ct_set_next_window_bg_alpha(a)
   !< `SetNextWindowBgAlpha`.
   real(c_float), intent(in) :: a !< Alpha.

   call ui_set_next_window_bg_alpha(cs_ctx, a)
   endsubroutine ct_set_next_window_bg_alpha

   subroutine ct_set_next_item_width(w)
   !< `SetNextItemWidth`.
   real(c_float), intent(in) :: w !< Width.

   call ui_set_next_item_width(cs_ctx, w)
   endsubroutine ct_set_next_item_width

   subroutine ct_set_keyboard_focus_here()
   !< `SetKeyboardFocusHere()`.
   call ui_set_keyboard_focus_here(cs_ctx, 0_int32)
   endsubroutine ct_set_keyboard_focus_here

   function ct_item_deactivated() result(yes)
   !< `IsItemDeactivated`.
   logical :: yes !< Deactivated.

   yes = ui_is_item_deactivated(cs_ctx)
   endfunction ct_item_deactivated

   function ct_item_clicked() result(yes)
   !< `IsItemClicked(ImGuiMouseButton_Left)`.
   logical :: yes !< Clicked.

   yes = ui_is_item_clicked(cs_ctx, 0_int32)
   endfunction ct_item_clicked

   subroutine ct_begin_disabled()
   !< `BeginDisabled()`.
   call ui_begin_disabled(cs_ctx, .true.)
   endsubroutine ct_begin_disabled

   subroutine ct_end_disabled()
   !< `EndDisabled`.
   call ui_end_disabled(cs_ctx)
   endsubroutine ct_end_disabled

   subroutine ct_same_line()
   !< `SameLine()`.
   call ui_same_line(cs_ctx, 0.0_c_float, -1.0_c_float)
   endsubroutine ct_same_line

   subroutine ct_push_style_color_vec4(idx, rgba)
   !< `PushStyleColor(idx, ImVec4(rgba))`.
   integer(c_int), intent(in) :: idx     !< `ImGuiCol_*`.
   real(c_float),  intent(in) :: rgba(4) !< Colour.

   call ui_push_style_color(cs_ctx, idx, rgba)
   endsubroutine ct_push_style_color_vec4

   function ct_key_chord_pressed(chord) result(yes)
   !< `IsKeyChordPressed(chord)`.
   integer(c_int), intent(in) :: chord !< Key chord.
   logical                    :: yes   !< Pressed.

   yes = ui_is_key_chord_pressed(cs_ctx, chord)
   endfunction ct_key_chord_pressed

   subroutine ct_clear_window_focus()
   !< `SetWindowFocus(nullptr)`.
   call ui_focus_window(cs_ctx, 0_int32)
   endsubroutine ct_clear_window_focus

   function ct_window_appearing() result(yes)
   !< `IsWindowAppearing`.
   logical :: yes !< Appearing.

   yes = cs_ctx%windows(cs_ctx%current_window)%appearing
   endfunction ct_window_appearing

   subroutine ct_close_current_popup()
   !< `CloseCurrentPopup`.
   call ui_close_current_popup(cs_ctx)
   endsubroutine ct_close_current_popup

   subroutine ct_set_scroll_here_y(ratio)
   !< `SetScrollHereY`.
   real(c_float), intent(in) :: ratio !< Ratio.

   call ui_set_scroll_here_y(cs_ctx, ratio)
   endsubroutine ct_set_scroll_here_y

   subroutine ct_bring_to_front()
   !< `BringWindowToDisplayFront(GetCurrentWindow())`.
   call ui_bring_window_to_display_front(cs_ctx, ui_write_window(cs_ctx))
   endsubroutine ct_bring_to_front

   function ct_input_text(label, value, flags) result(changed)
   !< `InputText(label, buffer, flags)` on `value` (a buffer of the module: up to 1023 bytes).
   character(len=*),              intent(in)    :: label   !< Label.
   character(len=:), allocatable, intent(inout) :: value   !< Text.
   integer(c_int),                intent(in)    :: flags   !< `ImGuiInputTextFlags_*`.
   logical                                      :: changed !< Edited.
   integer(int32)                               :: n, k    !< Lengths.

   n = min(len(value, int32), INPUT_LEN - 1_int32)
   input(1:n) = value(1:n)
   input(n + 1:n + 1) = c_null_char
   changed = ui_input_text(cs_ctx, label, input, flags)
   k = index(input, c_null_char) - 1_int32
   if (k < 0_int32) k = INPUT_LEN
   if (k /= len(value, int32)) then
      value = input(1:k)
   elseif (value /= input(1:k)) then
      value = input(1:k)
   endif
   endfunction ct_input_text

   function ct_hscroll(x0, x1, id, scroll, visible, total) result(held)
   !< TextDiff's horizontal scroll bar over [x0, x1] at the window's bottom (`ScrollbarEx`, by id); `scroll` whole pixels.
   real(c_float),        intent(in)    :: x0, x1  !< Ends.
   character(len=*),     intent(in)    :: id      !< ID.
   integer(c_long_long), intent(inout) :: scroll  !< Scroll [pixels].
   real(c_float),        intent(in)    :: visible !< Visible width.
   real(c_float),        intent(in)    :: total   !< Total width.
   logical                             :: held    !< Held.
   integer(int64)                      :: s       !< Scroll.

   s = int(scroll, int64)
   held = ui_fig_core_text_hscroll(cs_ctx, x0, x1, id, s, visible, total)
   scroll = int(s, c_long_long)
   endfunction ct_hscroll

   function ct_vscroll(r) result(has)
   !< The window's vertical scroll bar (`r(1:4)`: `GetWindowScrollbarRect`), its border size (5), `GetScrollMaxY` (6),
   !< io.MouseWheelH (7); true when it has the bar.
   real(c_float), intent(out) :: r(7) !< Values.
   logical                    :: has  !< A vertical scroll bar.

   r = 0.0_c_float
   has = ui_fig_core_text_vscroll(cs_ctx, r)
   endfunction ct_vscroll

   function ct_get_id(label) result(id)
   !< `GetID(label)`.
   character(len=*), intent(in) :: label !< Label.
   integer(c_int)               :: id    !< ID.

   id = ui_get_id(cs_ctx, label)
   endfunction ct_get_id

   function ct_frame_count() result(n)
   !< `GetFrameCount`.
   integer(c_int) :: n !< Frame.

   n = cs_ctx%frame_count
   endfunction ct_frame_count
endmodule figure_core_text
