!< figure_core_layout, the inner seam's layout and widgets for the Markdown renderer (implementation B: the Fortran core).
module figure_core_layout
!< figure_core_layout, the inner seam's layout and widgets for the Markdown renderer (implementation B: the Fortran core).
!<
!< szaghi/figure#15 G3 H9: the same names and interfaces as implementation A (src/paths/imgui/core/figure_core_layout.F90,
!< over Dear ImGui), over B's context (figure_core_state's `cs_ctx`) and B's procedures (src/paths/fortran/core/): the
!< layout calls, the window's draw list (`GetWindowDrawList`: the current window's, marked as written to), the items,
!< the input, popups, tables, tab bars, combos. A's reads of Dear ImGui's internals (native/figure_markdown.cpp's
!< `fig_core_*`) are figure_ui_glue's `ui_fig_core_*`; `IsRectVisible` is figure_ui_layout's `ui_is_rect_visible`.
!<
!< Texts given as a pointer and a length (a run of the client's buffer) are copied into a string of that length (no
!< NUL needed); a font (`ImFont*` on A) is B's font handle in a `c_ptr` (figure_core_state's `core_font_ptr`,
!< `core_font_index`; null: the current font), as figure_core_fonts hands it out. The client's splitter of the
!< window's list (`cl_splitter_*`) is a `ui_draw_splitter` of this module.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_f_pointer, c_float, c_int, c_intptr_t, &
                                         c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiFocusedFlags_ChildWindows, ImGuiFocusedFlags_RootWindow, ImGuiInputFlags_Repeat
use figure_core_state, only : core_font_index, core_font_ptr, cs_ctx
use figure_ui_context
use figure_ui_drawlist, only : ui_draw_splitter, ui_dl_add_circle, ui_dl_add_circle_filled, ui_dl_add_line, ui_dl_add_rect, &
                               ui_dl_add_rect_filled, ui_dl_channels_merge, ui_dl_channels_set_current,                   &
                               ui_dl_channels_split, ui_dl_pop_clip_rect, ui_dl_push_clip_rect, ui_splitter_merge,       &
                               ui_splitter_set_current, ui_splitter_split
use figure_ui_font, only : text_char_from_utf8, text_size, text_wrap_position
use figure_ui_glue, only : ui_fig_core_find_field, ui_fig_core_font_scale, ui_fig_core_io_state, ui_fig_core_line_open, &
                           ui_fig_core_scrollbar_rect, ui_fig_core_style, ui_fig_core_vtx_count, ui_fig_core_vtx_shift, &
                           ui_fig_core_window_state
use figure_ui_hash, only : ui_hash_str_len
use figure_ui_idstack, only : ids_push_str_len
use figure_ui_io, only : io_mouse_pos_valid
use figure_ui_keys, only : ui_is_key_chord_pressed, ui_is_key_pressed_ex, ui_shortcut
use figure_ui_layout, only : ui_align_text_to_frame_padding, ui_begin_group, ui_dummy, ui_end_group, ui_get_cursor_pos,   &
                             ui_get_cursor_screen_pos, ui_get_frame_height, ui_get_frame_height_with_spacing,            &
                             ui_get_scroll_y, ui_get_text_line_height, ui_get_window_pos, ui_indent, ui_invisible_button, &
                             ui_is_rect_visible, ui_new_line, ui_same_line, ui_set_cursor_pos, ui_set_cursor_pos_x,      &
                             ui_set_cursor_pos_y, ui_set_cursor_screen_pos, ui_set_next_item_width, ui_set_scroll_here_y, &
                             ui_set_scroll_y, ui_unindent
use figure_ui_menu, only : ui_menu_item
use figure_ui_popup, only : ui_begin_popup, ui_end_popup, ui_open_popup
use figure_ui_render, only : ui_add_text, ui_color_convert_u32, ui_color_u32, ui_color_vec_u32
use figure_ui_stack, only : ui_pop_font, ui_pop_style_color, ui_push_font, ui_push_style_color
use figure_ui_storage, only : storage_get_int, storage_set_int
use figure_ui_tabbar, only : ui_begin_tab_bar, ui_begin_tab_item, ui_end_tab_bar, ui_end_tab_item
use figure_ui_table, only : ui_begin_table, ui_end_table, ui_table_next_column, ui_table_next_row
use figure_ui_widgets, only : ui_arrow_button, ui_bullet, ui_button, ui_separator, ui_small_button, ui_text
use figure_ui_widgets_basic, only : ui_checkbox, ui_collapsing_header, ui_color_convert_hsv_to_rgb, ui_image, ui_selectable, &
                                    ui_set_next_item_open
use figure_ui_widgets_color, only : ui_color_convert_rgb_to_hsv
use figure_ui_widgets_combo, only : ui_begin_combo, ui_end_combo
use figure_ui_widgets_text, only : ui_set_clipboard_text
use figure_ui_window, only : ui_begin_child, ui_begin_tooltip, ui_end_child, ui_end_tooltip, ui_set_next_window_focus, &
                             ui_set_next_window_pos, ui_set_tooltip

implicit none
private
public :: cl_line_open, cl_new_line, cl_same_line, cl_dummy, cl_indent, cl_unindent, cl_separator, cl_bullet
public :: cl_text, cl_text_str, cl_text_width, cl_text_width_str, cl_word_wrap, cl_font_size, cl_text_line_height
public :: cl_frame_height, cl_frame_height_with_spacing
public :: cl_cursor_pos, cl_set_cursor_pos, cl_set_cursor_pos_x, cl_set_cursor_pos_y, cl_cursor_screen_pos
public :: cl_content_avail, cl_item_rect_min, cl_item_rect_max, cl_item_rect_size, cl_item_id
public :: cl_push_font, cl_pop_font, cl_font, cl_font_scale
public :: cl_push_style_color, cl_pop_style_color, cl_style_color, cl_color_u32, cl_color_u32_rgba, cl_style
public :: cl_rgb_to_hsv, cl_hsv_to_rgb
public :: cl_draw_line, cl_draw_rect, cl_draw_rect_filled, cl_channels_split, cl_channels_set, cl_channels_merge
public :: cl_vtx_count, cl_vtx_shift
public :: cl_item_hovered, cl_set_mouse_cursor, cl_tooltip, cl_mouse_clicked, cl_mouse_released, cl_mouse_drag_past
public :: cl_image
public :: cl_begin_table, cl_end_table, cl_table_next_row, cl_table_next_column
public :: cl_push_id_int, cl_push_id, cl_pop_id, cl_get_id
public :: cl_begin_group, cl_end_group
public :: cl_collapsing_header, cl_set_next_item_open, cl_window_pos, cl_scroll_y, cl_set_scroll_y, cl_window_state
public :: cl_storage_get_int, cl_storage_set_int
public :: cl_begin_child, cl_end_child, cl_small_button, cl_set_clipboard
public :: cl_ptr_add, cl_ptr_diff
public :: cl_mouse_pos, cl_mouse_down, cl_mouse_pos_valid, cl_mouse_clicked_count, cl_window_hovered, cl_window_focused
public :: cl_any_item_hovered, cl_active_id, cl_set_active_id, cl_keep_alive, cl_clear_active_id, cl_key_chord_pressed
public :: cl_open_popup, cl_begin_popup, cl_end_popup, cl_menu_item, cl_separator_item, cl_rect_visible, cl_hash_str
public :: cl_splitter_split, cl_splitter_set, cl_splitter_merge, cl_float4_to_u32, cl_io_state
public :: cl_font_text_width, cl_utf8_length, cl_frame_count
public :: cl_set_next_window_focus, cl_button, cl_arrow_button, cl_find_field, cl_item_active, cl_item_deactivated
public :: cl_key_pressed, cl_align_text_to_frame_padding, cl_checkbox, cl_selectable, cl_set_scroll_here_y
public :: cl_window_appearing, cl_draw_text, cl_draw_circle, cl_begin_tooltip, cl_end_tooltip, cl_set_next_window_pos
public :: cl_scrollbar_rect, cl_push_clip_rect, cl_pop_clip_rect, cl_mouse_hovering_rect, cl_close_current_popup
public :: cl_begin_tab_bar, cl_end_tab_bar, cl_begin_tab_item, cl_end_tab_item, cl_begin_combo, cl_end_combo
public :: cl_set_next_item_width, cl_shortcut, cl_invisible_button, cl_window_height, cl_set_keyboard_focus_here
public :: cl_item_visible, cl_time, cl_set_cursor_screen_pos

type(ui_draw_splitter), save :: splitter !< The client's splitter of the window's list.

contains
   ! ---- helpers ------------------------------------------------------------------------------------------------------
   function wl() result(lw)
   !< The window whose list the current window draws into (`GetWindowDrawList()`: the current window written to).
   integer(int32) :: lw !< Window.

   lw = cs_ctx%windows(ui_write_window(cs_ctx))%dl_window
   endfunction wl

   subroutine span(p, n, t)
   !< The n bytes at p into t (`len(t)` = n).
   type(c_ptr),      intent(in)  :: p !< Text.
   integer(c_int),   intent(in)  :: n !< Bytes.
   character(len=*), intent(out) :: t !< Copy.
   character(kind=c_char), pointer :: s(:) !< The bytes.
   integer(int32)                  :: k    !< Byte.

   if (n <= 0_c_int) return
   call c_f_pointer(p, s, [n])
   do k = 1_int32, n
      t(k:k) = s(k)
   enddo
   endsubroutine span

   ! ---- pointers into a client's buffer ------------------------------------------------------------------------------
   function cl_ptr_add(p, n) result(q)
   !< The pointer `n` bytes after `p`.
   type(c_ptr),     intent(in) :: p !< Pointer.
   integer(c_int),  intent(in) :: n !< Bytes.
   type(c_ptr)                  :: q !< `p + n`.
   integer(c_intptr_t)          :: a !< Address.

   a = transfer(p, a)
   q = transfer(a + int(n, c_intptr_t), q)
   endfunction cl_ptr_add

   function cl_ptr_diff(p, base) result(n)
   !< The bytes from `base` to `p`.
   type(c_ptr), intent(in) :: p, base !< Pointers.
   integer(c_int)          :: n       !< `p - base`.

   n = int(transfer(p, 0_c_intptr_t) - transfer(base, 0_c_intptr_t), c_int)
   endfunction cl_ptr_diff

   ! ---- the line and the cursor --------------------------------------------------------------------------------------
   function cl_line_open() result(yes)
   !< Whether the line is open: the last item ended with `SameLine` (imgui_rich_md's `line_is_open`).
   logical :: yes !< Open.

   yes = ui_fig_core_line_open(cs_ctx)
   endfunction cl_line_open

   subroutine cl_new_line()
   !< `NewLine`.
   call ui_new_line(cs_ctx)
   endsubroutine cl_new_line

   subroutine cl_same_line(offset, spacing)
   !< `SameLine(offset, spacing)` (defaults 0 and -1).
   real(c_float), intent(in), optional :: offset  !< Offset from the start.
   real(c_float), intent(in), optional :: spacing !< Spacing (-1: the style's).

   call ui_same_line(cs_ctx, offset, spacing)
   endsubroutine cl_same_line

   subroutine cl_dummy(w, h)
   !< `Dummy(ImVec2(w, h))`.
   real(c_float), intent(in) :: w, h !< Size.

   call ui_dummy(cs_ctx, w, h)
   endsubroutine cl_dummy

   subroutine cl_indent(w)
   !< `Indent(w)` (default 0: the style's IndentSpacing).
   real(c_float), intent(in), optional :: w !< Width.

   call ui_indent(cs_ctx, w)
   endsubroutine cl_indent

   subroutine cl_unindent(w)
   !< `Unindent(w)` (default 0: the style's IndentSpacing).
   real(c_float), intent(in), optional :: w !< Width.

   call ui_unindent(cs_ctx, w)
   endsubroutine cl_unindent

   subroutine cl_separator()
   !< `Separator`.
   call ui_separator(cs_ctx)
   endsubroutine cl_separator

   subroutine cl_bullet()
   !< `Bullet`.
   call ui_bullet(cs_ctx)
   endsubroutine cl_bullet

   subroutine cl_cursor_pos(x, y)
   !< `GetCursorPos`.
   real(c_float), intent(out) :: x, y !< Position, in the window.
   real(c_float)              :: v(2) !< Value.

   v = ui_get_cursor_pos(cs_ctx)
   x = v(1)
   y = v(2)
   endsubroutine cl_cursor_pos

   subroutine cl_set_cursor_pos(x, y)
   !< `SetCursorPos`.
   real(c_float), intent(in) :: x, y !< Position, in the window.

   call ui_set_cursor_pos(cs_ctx, x, y)
   endsubroutine cl_set_cursor_pos

   subroutine cl_set_cursor_pos_x(x)
   !< `SetCursorPosX`.
   real(c_float), intent(in) :: x !< Abscissa, in the window.

   call ui_set_cursor_pos_x(cs_ctx, x)
   endsubroutine cl_set_cursor_pos_x

   subroutine cl_set_cursor_pos_y(y)
   !< `SetCursorPosY`.
   real(c_float), intent(in) :: y !< Ordinate, in the window.

   call ui_set_cursor_pos_y(cs_ctx, y)
   endsubroutine cl_set_cursor_pos_y

   subroutine cl_cursor_screen_pos(x, y)
   !< `GetCursorScreenPos`.
   real(c_float), intent(out) :: x, y !< Position, on the screen.
   real(c_float)              :: v(2) !< Value.

   v = ui_get_cursor_screen_pos(cs_ctx)
   x = v(1)
   y = v(2)
   endsubroutine cl_cursor_screen_pos

   subroutine cl_content_avail(x, y)
   !< `GetContentRegionAvail`.
   real(c_float), intent(out) :: x, y !< Room.
   real(c_float)              :: v(2) !< Value.

   v = ui_get_content_region_avail(cs_ctx)
   x = v(1)
   y = v(2)
   endsubroutine cl_content_avail

   subroutine cl_item_rect_min(x, y)
   !< `GetItemRectMin`.
   real(c_float), intent(out) :: x, y !< Corner.

   x = cs_ctx%last_item_rect(1)
   y = cs_ctx%last_item_rect(2)
   endsubroutine cl_item_rect_min

   subroutine cl_item_rect_max(x, y)
   !< `GetItemRectMax`.
   real(c_float), intent(out) :: x, y !< Corner.

   x = cs_ctx%last_item_rect(3)
   y = cs_ctx%last_item_rect(4)
   endsubroutine cl_item_rect_max

   subroutine cl_item_rect_size(x, y)
   !< `GetItemRectSize`.
   real(c_float), intent(out) :: x, y !< Size.

   x = cs_ctx%last_item_rect(3) - cs_ctx%last_item_rect(1)
   y = cs_ctx%last_item_rect(4) - cs_ctx%last_item_rect(2)
   endsubroutine cl_item_rect_size

   function cl_item_id() result(id)
   !< `GetItemID`.
   integer(c_int) :: id !< ID.

   id = ui_get_item_id(cs_ctx)
   endfunction cl_item_id

   ! ---- text ---------------------------------------------------------------------------------------------------------
   subroutine cl_text(p, n)
   !< `TextUnformatted(p, p + n)`.
   type(c_ptr),    intent(in) :: p !< Text.
   integer(c_int), intent(in) :: n !< Bytes.
   character(len=max(n, 0_c_int)) :: t !< The text.

   call span(p, n, t)
   call ui_text(cs_ctx, t)
   endsubroutine cl_text

   subroutine cl_text_str(text)
   !< `TextUnformatted(text)`.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(cs_ctx, text)
   endsubroutine cl_text_str

   function cl_text_width(p, n) result(w)
   !< `CalcTextSize(p, p + n).x`.
   type(c_ptr),    intent(in) :: p !< Text.
   integer(c_int), intent(in) :: n !< Bytes.
   real(c_float)              :: w !< Width.
   character(len=max(n, 0_c_int)) :: t    !< The text.
   real(c_float)                  :: v(2) !< Size.

   w = 0.0_c_float
   if (n <= 0_c_int) return
   call span(p, n, t)
   v = ui_calc_text_size(cs_ctx, t)
   w = v(1)
   endfunction cl_text_width

   function cl_text_width_str(text) result(w)
   !< `CalcTextSize(text).x`.
   character(len=*), intent(in) :: text !< Text.
   real(c_float)                :: w    !< Width.
   real(c_float)                :: v(2) !< Size.

   w = 0.0_c_float
   if (len(text) == 0) return
   v = ui_calc_text_size(cs_ctx, text)
   w = v(1)
   endfunction cl_text_width_str

   function cl_word_wrap(size, p, n, width) result(k)
   !< `GetFont()->CalcWordWrapPosition(size, p, p + n, width)`: the bytes from `p` of the first line.
   real(c_float),  intent(in) :: size  !< Font size.
   type(c_ptr),    intent(in) :: p     !< Text.
   integer(c_int), intent(in) :: n     !< Bytes.
   real(c_float),  intent(in) :: width !< Wrap width.
   integer(c_int)             :: k     !< Bytes of the line.
   character(len=max(n, 0_c_int)) :: t !< The text.

   k = 0_c_int
   if (n <= 0_c_int) return
   call span(p, n, t)
   k = text_wrap_position(cs_ctx%atlas, cs_ctx%font, size, t, 1_int32, n, width) - 1_int32
   endfunction cl_word_wrap

   function cl_font_size() result(s)
   !< `GetFontSize`.
   real(c_float) :: s !< Size.

   s = cs_ctx%font_size
   endfunction cl_font_size

   function cl_text_line_height() result(h)
   !< `GetTextLineHeight`.
   real(c_float) :: h !< Height.

   h = ui_get_text_line_height(cs_ctx)
   endfunction cl_text_line_height

   function cl_frame_height() result(h)
   !< `GetFrameHeight`.
   real(c_float) :: h !< Height.

   h = ui_get_frame_height(cs_ctx)
   endfunction cl_frame_height

   function cl_frame_height_with_spacing() result(h)
   !< `GetFrameHeightWithSpacing`.
   real(c_float) :: h !< Height.

   h = ui_get_frame_height_with_spacing(cs_ctx)
   endfunction cl_frame_height_with_spacing

   ! ---- fonts and style ------------------------------------------------------------------------------------------------
   subroutine cl_push_font(font, size)
   !< `PushFont(font, size)`.
   type(c_ptr),   intent(in) :: font !< Font (B's handle; null: the current one).
   real(c_float), intent(in) :: size !< Size (0: the current one).

   call ui_push_font(cs_ctx, core_font_index(font), size)
   endsubroutine cl_push_font

   subroutine cl_pop_font()
   !< `PopFont`.
   call ui_pop_font(cs_ctx)
   endsubroutine cl_pop_font

   function cl_font() result(font)
   !< `GetFont`.
   type(c_ptr) :: font !< Font (B's handle).

   font = core_font_ptr(cs_ctx%font)
   endfunction cl_font

   function cl_font_scale() result(s)
   !< The scale of a size pushed with `PushFont(NULL, size)`, relative to the frame's base size (imgui_rich_md's
   !< `_FontScale`, outside a render).
   real(c_float) :: s !< Scale.

   s = ui_fig_core_font_scale(cs_ctx)
   endfunction cl_font_scale

   subroutine cl_push_style_color(idx, rgba)
   !< `PushStyleColor(idx, ImVec4(rgba))`.
   integer(c_int), intent(in) :: idx     !< `ImGuiCol_*`.
   real(c_float),  intent(in) :: rgba(4) !< Colour.

   call ui_push_style_color(cs_ctx, idx, rgba)
   endsubroutine cl_push_style_color

   subroutine cl_pop_style_color(count)
   !< `PopStyleColor(count)` (default 1).
   integer(c_int), intent(in), optional :: count !< Colours.

   call ui_pop_style_color(cs_ctx, count)
   endsubroutine cl_pop_style_color

   subroutine cl_style_color(idx, rgba)
   !< `GetStyle().Colors[idx]`, as stored.
   integer(c_int), intent(in)  :: idx     !< `ImGuiCol_*`.
   real(c_float),  intent(out) :: rgba(4) !< Colour.

   rgba = cs_ctx%style%colors(:, idx)
   endsubroutine cl_style_color

   function cl_color_u32(idx, alpha_mul) result(col)
   !< `GetColorU32(idx, alpha_mul)` (default 1).
   integer(c_int), intent(in)           :: idx       !< `ImGuiCol_*`.
   real(c_float),  intent(in), optional :: alpha_mul !< Alpha factor.
   integer(c_int)                       :: col       !< Packed colour.

   col = ui_color_u32(cs_ctx, idx, alpha_mul)
   endfunction cl_color_u32

   function cl_color_u32_rgba(rgba) result(col)
   !< `GetColorU32(ImVec4(rgba))` (the style's Alpha applied).
   real(c_float), intent(in) :: rgba(4) !< Colour.
   integer(c_int)            :: col     !< Packed colour.

   col = ui_color_vec_u32(cs_ctx, rgba)
   endfunction cl_color_u32_rgba

   subroutine cl_style(s)
   !< The style's values: FramePadding (1, 2), IndentSpacing (3), ItemSpacing (4, 5), WindowPadding (6, 7),
   !< ItemInnerSpacing (8, 9), ScrollbarSize (10), FontScaleMain (11), FontScaleDpi (12).
   real(c_float), intent(out) :: s(12) !< Values.

   call ui_fig_core_style(cs_ctx, s)
   endsubroutine cl_style

   subroutine cl_rgb_to_hsv(r, g, b, h, s, v)
   !< `ColorConvertRGBtoHSV`.
   real(c_float), intent(in)          :: r, g, b !< RGB.
   real(c_float), intent(out), target :: h, s, v !< HSV.

   call ui_color_convert_rgb_to_hsv(r, g, b, h, s, v)
   endsubroutine cl_rgb_to_hsv

   subroutine cl_hsv_to_rgb(h, s, v, r, g, b)
   !< `ColorConvertHSVtoRGB`.
   real(c_float), intent(in)          :: h, s, v !< HSV.
   real(c_float), intent(out), target :: r, g, b !< RGB.

   call ui_color_convert_hsv_to_rgb(h, s, v, r, g, b)
   endsubroutine cl_hsv_to_rgb

   ! ---- the window's draw list ---------------------------------------------------------------------------------------
   subroutine cl_draw_line(x1, y1, x2, y2, col, thickness)
   !< `GetWindowDrawList()->AddLine`.
   real(c_float),  intent(in) :: x1, y1, x2, y2 !< Ends.
   integer(c_int), intent(in) :: col            !< Colour.
   real(c_float),  intent(in) :: thickness      !< Thickness.
   integer(int32)             :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_add_line(cs_ctx%windows(lw)%draw_list, x1, y1, x2, y2, col, thickness, 0_c_int)
   endsubroutine cl_draw_line

   subroutine cl_draw_rect(x0, y0, x1, y1, col, rounding, thickness)
   !< `GetWindowDrawList()->AddRect` (no corner flags).
   real(c_float),  intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int), intent(in) :: col            !< Colour.
   real(c_float),  intent(in) :: rounding       !< Rounding.
   real(c_float),  intent(in) :: thickness      !< Thickness.
   integer(int32)             :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_add_rect(cs_ctx%windows(lw)%draw_list, x0, y0, x1, y1, col, rounding, thickness, 0_c_int)
   endsubroutine cl_draw_rect

   subroutine cl_draw_rect_filled(x0, y0, x1, y1, col, rounding)
   !< `GetWindowDrawList()->AddRectFilled` (no corner flags).
   real(c_float),  intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int), intent(in) :: col            !< Colour.
   real(c_float),  intent(in) :: rounding       !< Rounding.
   integer(int32)             :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_add_rect_filled(cs_ctx%windows(lw)%draw_list, x0, y0, x1, y1, col, rounding, 0_c_int)
   endsubroutine cl_draw_rect_filled

   subroutine cl_channels_split(n)
   !< `GetWindowDrawList()->ChannelsSplit(n)`.
   integer(c_int), intent(in) :: n  !< Channels.
   integer(int32)             :: lw !< Window whose list.

   lw = wl()
   call ui_dl_channels_split(cs_ctx%windows(lw)%draw_list, n)
   endsubroutine cl_channels_split

   subroutine cl_channels_set(k)
   !< `GetWindowDrawList()->ChannelsSetCurrent(k)`.
   integer(c_int), intent(in) :: k  !< Channel, 0-based.
   integer(int32)             :: lw !< Window whose list.

   lw = wl()
   call ui_dl_channels_set_current(cs_ctx%windows(lw)%draw_list, k)
   endsubroutine cl_channels_set

   subroutine cl_channels_merge()
   !< `GetWindowDrawList()->ChannelsMerge()`.
   integer(int32) :: lw !< Window whose list.

   lw = wl()
   call ui_dl_channels_merge(cs_ctx%windows(lw)%draw_list)
   endsubroutine cl_channels_merge

   function cl_vtx_count() result(n)
   !< The vertices of the window's draw list (`VtxBuffer.Size`).
   integer(c_int) :: n !< Vertices.

   n = ui_fig_core_vtx_count(cs_ctx)
   endfunction cl_vtx_count

   subroutine cl_vtx_shift(start, dx)
   !< The vertices of the window's draw list from `start` (0-based) moved right by dx.
   integer(c_int), intent(in) :: start !< First vertex.
   real(c_float),  intent(in) :: dx    !< Shift.

   call ui_fig_core_vtx_shift(cs_ctx, start, dx)
   endsubroutine cl_vtx_shift

   ! ---- items and input ----------------------------------------------------------------------------------------------
   function cl_item_hovered(flags) result(yes)
   !< `IsItemHovered(flags)` (default 0).
   integer(c_int), intent(in), optional :: flags !< `ImGuiHoveredFlags_*`.
   logical                              :: yes   !< Hovered.

   yes = ui_is_item_hovered(cs_ctx, flags)
   endfunction cl_item_hovered

   subroutine cl_set_mouse_cursor(cursor)
   !< `SetMouseCursor`.
   integer(c_int), intent(in) :: cursor !< `ImGuiMouseCursor_*`.

   call ui_set_mouse_cursor(cs_ctx, cursor)
   endsubroutine cl_set_mouse_cursor

   subroutine cl_tooltip(p, n)
   !< `SetTooltip("%s", text)`, the text of n bytes at p.
   type(c_ptr),    intent(in) :: p !< Text.
   integer(c_int), intent(in) :: n !< Bytes.
   character(len=max(n, 0_c_int)) :: t !< The text.

   call span(p, n, t)
   call ui_set_tooltip(cs_ctx, t)
   endsubroutine cl_tooltip

   function cl_mouse_clicked(button) result(yes)
   !< `IsMouseClicked(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Clicked.

   yes = ui_is_mouse_clicked(cs_ctx, button)
   endfunction cl_mouse_clicked

   function cl_mouse_released(button) result(yes)
   !< `IsMouseReleased(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Released.

   yes = ui_is_mouse_released(cs_ctx, button)
   endfunction cl_mouse_released

   function cl_mouse_drag_past(button) result(yes)
   !< `IsMouseDragPastThreshold(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Dragged past the threshold.

   yes = ui_is_mouse_drag_past_threshold(cs_ctx, button, -1.0_c_float)
   endfunction cl_mouse_drag_past

   subroutine cl_image(tex_id, w, h, u0, v0, u1, v1)
   !< `Image(ImTextureRef(tex_id), ImVec2(w, h), ImVec2(u0, v0), ImVec2(u1, v1))`.
   integer(c_long_long), intent(in) :: tex_id         !< A texture's id.
   real(c_float),        intent(in) :: w, h           !< Size.
   real(c_float),        intent(in) :: u0, v0, u1, v1 !< Texture coordinates.

   call ui_image(cs_ctx, c_null_ptr, tex_id, w, h, [u0, v0], [u1, v1])
   endsubroutine cl_image

   ! ---- tables, IDs, groups ------------------------------------------------------------------------------------------
   function cl_begin_table(id, columns, flags) result(open)
   !< `BeginTable(id, columns, flags)`.
   character(len=*), intent(in) :: id      !< ID.
   integer(c_int),   intent(in) :: columns !< Columns.
   integer(c_int),   intent(in) :: flags   !< `ImGuiTableFlags_*`.
   logical                      :: open    !< Open (then `cl_end_table`).

   open = ui_begin_table(cs_ctx, id, columns, flags, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   endfunction cl_begin_table

   subroutine cl_end_table()
   !< `EndTable`.
   call ui_end_table(cs_ctx)
   endsubroutine cl_end_table

   subroutine cl_table_next_row()
   !< `TableNextRow`.
   call ui_table_next_row(cs_ctx, 0_int32, 0.0_c_float)
   endsubroutine cl_table_next_row

   subroutine cl_table_next_column()
   !< `TableNextColumn`.
   if (ui_table_next_column(cs_ctx)) continue
   endsubroutine cl_table_next_column

   subroutine cl_push_id_int(i)
   !< `PushID(int)`.
   integer(c_int), intent(in) :: i !< ID.

   call ui_push_id_int(cs_ctx, i)
   endsubroutine cl_push_id_int

   subroutine cl_push_id(p, n)
   !< `PushID(p, p + n)`.
   type(c_ptr),    intent(in) :: p !< Text.
   integer(c_int), intent(in) :: n !< Bytes.
   character(len=max(n, 0_c_int)) :: t !< The text.

   call span(p, n, t)
   call ids_push_str_len(cs_ctx%windows(cs_ctx%current_window)%ids, t)
   endsubroutine cl_push_id

   subroutine cl_pop_id()
   !< `PopID`.
   call ui_pop_id(cs_ctx)
   endsubroutine cl_pop_id

   function cl_get_id(label) result(id)
   !< `GetID(label)`.
   character(len=*), intent(in) :: label !< Label.
   integer(c_int)               :: id    !< ID.

   id = ui_get_id(cs_ctx, label)
   endfunction cl_get_id

   subroutine cl_begin_group()
   !< `BeginGroup`.
   call ui_begin_group(cs_ctx)
   endsubroutine cl_begin_group

   subroutine cl_end_group()
   !< `EndGroup`.
   call ui_end_group(cs_ctx)
   endsubroutine cl_end_group

   ! ---- collapsing headers, the window, its storage --------------------------------------------------------------------
   function cl_collapsing_header(label) result(open)
   !< `CollapsingHeader(label)`.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: open  !< Open.

   open = ui_collapsing_header(cs_ctx, label, 0_int32)
   endfunction cl_collapsing_header

   subroutine cl_set_next_item_open(open, cond)
   !< `SetNextItemOpen(open, cond)`.
   logical,        intent(in) :: open !< Open.
   integer(c_int), intent(in) :: cond !< `ImGuiCond_*`.

   call ui_set_next_item_open(cs_ctx, open, cond)
   endsubroutine cl_set_next_item_open

   subroutine cl_window_pos(x, y)
   !< `GetWindowPos`.
   real(c_float), intent(out) :: x, y !< Position.
   real(c_float)              :: v(2) !< Value.

   v = ui_get_window_pos(cs_ctx)
   x = v(1)
   y = v(2)
   endsubroutine cl_window_pos

   function cl_scroll_y() result(y)
   !< `GetScrollY`.
   real(c_float) :: y !< Scroll.

   y = ui_get_scroll_y(cs_ctx)
   endfunction cl_scroll_y

   subroutine cl_set_scroll_y(y)
   !< `SetScrollY(y)`.
   real(c_float), intent(in) :: y !< Scroll.

   call ui_set_scroll_y(cs_ctx, y)
   endsubroutine cl_set_scroll_y

   subroutine cl_window_state(s)
   !< The current window's state: position (1, 2), scroll (3, 4), largest scroll (5, 6), the decorations above its
   !< content (7: DecoOuterSizeY1, 8: DecoInnerSizeY1), its work rectangle's right edge (9), size (10, 11), a vertical
   !< scrollbar (12: 0 or 1), its content's start in the window (13, 14).
   real(c_float), intent(out) :: s(14) !< State.

   call ui_fig_core_window_state(cs_ctx, s)
   endsubroutine cl_window_state

   function cl_storage_get_int(id, default) result(v)
   !< `GetStateStorage()->GetInt(id, default)`.
   integer(c_int), intent(in) :: id      !< Key.
   integer(c_int), intent(in) :: default !< Default.
   integer(c_int)             :: v       !< Value.

   v = storage_get_int(cs_ctx%windows(cs_ctx%current_window)%state_storage, id, default)
   endfunction cl_storage_get_int

   subroutine cl_storage_set_int(id, v)
   !< `GetStateStorage()->SetInt(id, v)`.
   integer(c_int), intent(in) :: id !< Key.
   integer(c_int), intent(in) :: v  !< Value.

   call storage_set_int(cs_ctx%windows(cs_ctx%current_window)%state_storage, id, v)
   endsubroutine cl_storage_set_int

   ! ---- child windows and buttons ------------------------------------------------------------------------------------
   function cl_begin_child(id, w, h, child_flags, window_flags) result(open)
   !< `BeginChild(id, ImVec2(w, h), child_flags, window_flags)`: end it with `cl_end_child`, open or not.
   character(len=*), intent(in) :: id           !< ID.
   real(c_float),    intent(in) :: w, h         !< Size.
   integer(c_int),   intent(in) :: child_flags  !< `ImGuiChildFlags_*`.
   integer(c_int),   intent(in) :: window_flags !< `ImGuiWindowFlags_*`.
   logical                      :: open         !< Open.

   open = ui_begin_child(cs_ctx, id, w, h, child_flags, window_flags)
   endfunction cl_begin_child

   subroutine cl_end_child()
   !< `EndChild`.
   call ui_end_child(cs_ctx)
   endsubroutine cl_end_child

   function cl_small_button(label) result(pressed)
   !< `SmallButton(label)`.
   character(len=*), intent(in) :: label   !< Label.
   logical                      :: pressed !< Pressed.

   pressed = ui_small_button(cs_ctx, label)
   endfunction cl_small_button

   subroutine cl_set_clipboard(p, n)
   !< `SetClipboardText`, the text of n bytes at p.
   type(c_ptr),    intent(in) :: p !< Text.
   integer(c_int), intent(in) :: n !< Bytes.
   character(len=max(n, 0_c_int)) :: t !< The text.

   call span(p, n, t)
   call ui_set_clipboard_text(cs_ctx, t)
   endsubroutine cl_set_clipboard
   ! ---- the mouse, the keys, the active item (a text selection) -------------------------------------------------------
   subroutine cl_mouse_pos(x, y)
   !< `GetMousePos`.
   real(c_float), intent(out) :: x, y !< Position.

   x = cs_ctx%io%mouse_pos(1)
   y = cs_ctx%io%mouse_pos(2)
   endsubroutine cl_mouse_pos

   function cl_mouse_down(button) result(yes)
   !< `IsMouseDown(button)`.
   integer(c_int), intent(in) :: button !< Button.
   logical                    :: yes    !< Down.

   yes = ui_is_mouse_down(cs_ctx, button)
   endfunction cl_mouse_down

   function cl_mouse_pos_valid() result(yes)
   !< `IsMousePosValid()`.
   logical :: yes !< Valid.

   yes = io_mouse_pos_valid(cs_ctx%io%mouse_pos(1), cs_ctx%io%mouse_pos(2))
   endfunction cl_mouse_pos_valid

   function cl_mouse_clicked_count(button) result(n)
   !< `GetMouseClickedCount(button)`.
   integer(c_int), intent(in) :: button !< Button.
   integer(c_int)             :: n      !< Clicks.

   n = cs_ctx%io%mouse_clicked_count(button)
   endfunction cl_mouse_clicked_count

   function cl_window_hovered(flags) result(yes)
   !< `IsWindowHovered(flags)`.
   integer(c_int), intent(in) :: flags !< `ImGuiHoveredFlags_*`.
   logical                    :: yes   !< Hovered.

   yes = ui_is_window_hovered(cs_ctx, flags)
   endfunction cl_window_hovered

   function cl_window_focused(flags) result(yes)
   !< `IsWindowFocused(flags)` (`ChildWindows`, `RootWindow`).
   integer(c_int), intent(in) :: flags !< `ImGuiFocusedFlags_*`.
   logical                    :: yes   !< Focused.

   yes = ui_is_window_focused(cs_ctx, iand(flags, ImGuiFocusedFlags_ChildWindows) /= 0_c_int, &
                              iand(flags, ImGuiFocusedFlags_RootWindow) /= 0_c_int)
   endfunction cl_window_focused

   function cl_any_item_hovered() result(yes)
   !< `IsAnyItemHovered`.
   logical :: yes !< Hovered.

   yes = ui_is_any_item_hovered(cs_ctx)
   endfunction cl_any_item_hovered

   function cl_active_id() result(id)
   !< `GImGui->ActiveId`.
   integer(c_int) :: id !< ID.

   id = ui_get_active_id(cs_ctx)
   endfunction cl_active_id

   subroutine cl_set_active_id(id, focus)
   !< `SetActiveID(id, GImGui->CurrentWindow)`, and with `focus` `FocusWindow(GImGui->CurrentWindow)`.
   integer(c_int), intent(in) :: id    !< ID.
   logical,        intent(in) :: focus !< Focus the window too.
   integer(int32)             :: w     !< Window.

   w = ui_write_window(cs_ctx)
   call ui_set_active_id(cs_ctx, id, w)
   if (focus) call ui_focus_window(cs_ctx, ui_write_window(cs_ctx), 0_int32)
   endsubroutine cl_set_active_id

   subroutine cl_keep_alive(id)
   !< `KeepAliveID`.
   integer(c_int), intent(in) :: id !< ID.

   call ui_keep_alive_id(cs_ctx, id)
   endsubroutine cl_keep_alive

   subroutine cl_clear_active_id()
   !< `ClearActiveID`.
   call ui_clear_active_id(cs_ctx)
   endsubroutine cl_clear_active_id

   function cl_key_chord_pressed(chord) result(yes)
   !< `IsKeyChordPressed(chord, ImGuiInputFlags_None)` (imgui_internal.h's, owner 0: any).
   integer(c_int), intent(in) :: chord !< `ImGuiKey_*` with `ImGuiMod_*`.
   logical                    :: yes   !< Pressed.

   yes = ui_is_key_chord_pressed(cs_ctx, chord, 0_int32, UI_OWNER_ANY)
   endfunction cl_key_chord_pressed

   subroutine cl_io_state(clicked_x, clicked_y, wheel, delta_x, mac, want_text, touch, shift, chars, slash)
   !< The input state no C API function gives: where the last left click was (`io.MouseClickedPos[0]`), the wheel, the
   !< mouse's move in x, macOS behaviours, a text field wanting the keys (`io.WantTextInput`), a touch screen, shift
   !< held, the characters typed this frame and a slash among them.
   real(c_float),  intent(out) :: clicked_x, clicked_y, wheel, delta_x !< Values.
   logical,        intent(out) :: mac, want_text, touch, shift, slash  !< Flags.
   integer(c_int), intent(out) :: chars                                 !< Characters typed.
   real(c_float)               :: f(4) !< Values.
   integer(c_int)              :: i(6) !< Flags.

   call ui_fig_core_io_state(cs_ctx, f, i)
   clicked_x = f(1)
   clicked_y = f(2)
   wheel = f(3)
   delta_x = f(4)
   mac = i(1) /= 0_c_int
   want_text = i(2) /= 0_c_int
   touch = i(3) /= 0_c_int
   shift = i(4) /= 0_c_int
   chars = i(5)
   slash = i(6) /= 0_c_int
   endsubroutine cl_io_state

   ! ---- popups and menus ---------------------------------------------------------------------------------------------
   subroutine cl_open_popup(id)
   !< `OpenPopup(id)`.
   character(len=*), intent(in) :: id !< Popup.

   call ui_open_popup(cs_ctx, id, 0_int32)
   endsubroutine cl_open_popup

   function cl_begin_popup(id) result(open)
   !< `BeginPopup(id)`: `cl_end_popup` when true.
   character(len=*), intent(in) :: id   !< Popup.
   logical                      :: open !< Open.

   open = ui_begin_popup(cs_ctx, id, 0_int32)
   endfunction cl_begin_popup

   subroutine cl_end_popup()
   !< `EndPopup`.
   call ui_end_popup(cs_ctx)
   endsubroutine cl_end_popup

   function cl_menu_item(label, shortcut, selected, enabled) result(pressed)
   !< `MenuItem(label, shortcut, selected, enabled)` (`shortcut` '': none).
   character(len=*), intent(in) :: label    !< Label.
   character(len=*), intent(in) :: shortcut !< Shortcut shown.
   logical,          intent(in) :: selected !< Checked.
   logical,          intent(in) :: enabled  !< Enabled.
   logical                      :: pressed  !< Chosen.

   if (len(shortcut) == 0) then
      pressed = ui_menu_item(cs_ctx, label, selected=selected, enabled=enabled)
   else
      pressed = ui_menu_item(cs_ctx, label, shortcut, selected, enabled)
   endif
   endfunction cl_menu_item

   subroutine cl_separator_item()
   !< `Separator`, in a menu.
   call ui_separator(cs_ctx)
   endsubroutine cl_separator_item

   function cl_rect_visible(x0, y0, x1, y1) result(yes)
   !< `IsRectVisible(ImVec2(x0, y0), ImVec2(x1, y1))`.
   real(c_float), intent(in) :: x0, y0, x1, y1 !< Rectangle.
   logical                   :: yes            !< Visible.

   yes = ui_is_rect_visible(cs_ctx, x0, y0, x1, y1)
   endfunction cl_rect_visible

   function cl_hash_str(p, n) result(h)
   !< `ImHashStr(p, n)`.
   type(c_ptr),    intent(in) :: p !< Text.
   integer(c_int), intent(in) :: n !< Bytes.
   integer(c_int)             :: h !< Hash.
   character(len=max(n, 0_c_int)) :: t !< The text.

   call span(p, n, t)
   h = ui_hash_str_len(t, 0_int32)
   endfunction cl_hash_str

   function cl_float4_to_u32(rgba) result(col)
   !< `ColorConvertFloat4ToU32` (an `ImColor` drawn: no style Alpha).
   real(c_float), intent(in) :: rgba(4) !< Colour.
   integer(c_int)            :: col     !< Packed.

   col = ui_color_convert_u32(rgba)
   endfunction cl_float4_to_u32

   function cl_font_text_width(font, size, p, n) result(w)
   !< `font->CalcTextSizeA(size, FLT_MAX, 0, p, p + n).x`.
   type(c_ptr),    intent(in) :: font !< Font (B's handle; null: the current one).
   real(c_float),  intent(in) :: size !< Size.
   type(c_ptr),    intent(in) :: p    !< Text.
   integer(c_int), intent(in) :: n    !< Bytes.
   real(c_float)              :: w    !< Width.
   character(len=max(n, 0_c_int)) :: t    !< The text.
   real(c_float)                  :: v(2) !< Size.
   integer(int32)                 :: f    !< Font.

   w = 0.0_c_float
   if (n <= 0_c_int) return
   call span(p, n, t)
   f = core_font_index(font)
   if (f <= 0_int32) f = cs_ctx%font
   v = text_size(cs_ctx%atlas, f, size, huge(1.0_c_float), 0.0_c_float, t)
   w = v(1)
   endfunction cl_font_text_width

   function cl_utf8_length(p, n) result(k)
   !< The bytes of the character at p (`ImTextCharFromUtf8`, at most n).
   type(c_ptr),    intent(in) :: p !< Text.
   integer(c_int), intent(in) :: n !< Bytes left.
   integer(c_int)             :: k !< Bytes of the character.
   character(len=max(n, 1_c_int)) :: t !< The text.
   integer(int32)                 :: c !< The character.

   if (n <= 0_c_int) then
      k = 1_c_int
      return
   endif
   call span(p, n, t)
   k = text_char_from_utf8(t, 1_int32, n, c)
   endfunction cl_utf8_length

   function cl_frame_count() result(n)
   !< `GetFrameCount`.
   integer(c_int) :: n !< Frames.

   n = cs_ctx%frame_count
   endfunction cl_frame_count

   ! ---- a splitter of the window's draw list -------------------------------------------------------------------------
   subroutine cl_splitter_split(n)
   !< The client's splitter: `Split(GetWindowDrawList(), n)`.
   integer(c_int), intent(in) :: n  !< Channels.
   integer(int32)             :: lw !< Window whose list.

   lw = wl()
   call ui_splitter_split(splitter, cs_ctx%windows(lw)%draw_list, n)
   endsubroutine cl_splitter_split

   subroutine cl_splitter_set(k)
   !< The client's splitter: `SetCurrentChannel(GetWindowDrawList(), k)`.
   integer(c_int), intent(in) :: k  !< Channel, 0-based.
   integer(int32)             :: lw !< Window whose list.

   lw = wl()
   call ui_splitter_set_current(splitter, cs_ctx%windows(lw)%draw_list, k)
   endsubroutine cl_splitter_set

   subroutine cl_splitter_merge()
   !< The client's splitter: `Merge(GetWindowDrawList())`.
   integer(int32) :: lw !< Window whose list.

   lw = wl()
   call ui_splitter_merge(splitter, cs_ctx%windows(lw)%draw_list)
   endsubroutine cl_splitter_merge
   ! ---- the documents' widgets (#15 P15, step 71) ------------------------------------------------------------------------
   subroutine cl_set_next_window_focus()
   !< `SetNextWindowFocus`.
   call ui_set_next_window_focus(cs_ctx)
   endsubroutine cl_set_next_window_focus

   function cl_button(label, w, h) result(pressed)
   !< `Button(label, ImVec2(w, h))`.
   character(len=*), intent(in) :: label   !< Label.
   real(c_float),    intent(in) :: w, h    !< Size.
   logical                      :: pressed !< Pressed.

   pressed = ui_button(cs_ctx, label, w, h)
   endfunction cl_button

   function cl_arrow_button(id, dir) result(pressed)
   !< `ArrowButton(id, dir)`.
   character(len=*), intent(in) :: id      !< ID.
   integer(c_int),   intent(in) :: dir     !< `ImGuiDir_*`.
   logical                      :: pressed !< Pressed.

   pressed = ui_arrow_button(cs_ctx, id, dir)
   endfunction cl_arrow_button

   function cl_find_field(label, hint, buf, step, dropdown, select_query) result(changed)
   !< imgui_rich_md's find field: `InputTextWithHint(label, hint, buf, size(buf), CallbackHistory | CallbackAlways)`
   !< with its callback: the up and down arrows set `step` (-1, 1), the down arrow opens the list (`dropdown`), the
   !< text is selected at the first callback while `select_query`.
   character(len=*),               intent(in)            :: label        !< Label.
   character(len=*),               intent(in)            :: hint         !< Hint.
   character(kind=c_char), target, intent(inout)         :: buf(:)       !< The text, NUL-terminated.
   integer(c_int),                 intent(inout)         :: step         !< Step.
   logical,                        intent(inout)         :: dropdown     !< The list asked.
   logical,                        intent(inout)         :: select_query !< Select the text.
   logical                                               :: changed      !< The text changed.
   character(len=size(buf))                              :: t            !< The text, as a string.
   integer(int32)                                        :: k            !< Byte.

   do k = 1_int32, size(buf, kind=int32)
      t(k:k) = buf(k)
   enddo
   changed = ui_fig_core_find_field(cs_ctx, label, hint, t, step, dropdown, select_query)
   do k = 1_int32, size(buf, kind=int32)
      buf(k) = t(k:k)
   enddo
   endfunction cl_find_field

   function cl_item_active() result(yes)
   !< `IsItemActive`.
   logical :: yes !< Active.

   yes = ui_is_item_active(cs_ctx)
   endfunction cl_item_active

   function cl_item_deactivated() result(yes)
   !< `IsItemDeactivated`.
   logical :: yes !< Deactivated.

   yes = ui_is_item_deactivated(cs_ctx)
   endfunction cl_item_deactivated

   function cl_key_pressed(key) result(yes)
   !< `IsKeyPressed(key)` (repeating).
   integer(c_int), intent(in) :: key !< `ImGuiKey_*`.
   logical                    :: yes !< Pressed.

   yes = ui_is_key_pressed_ex(cs_ctx, key, ImGuiInputFlags_Repeat)
   endfunction cl_key_pressed

   subroutine cl_align_text_to_frame_padding()
   !< `AlignTextToFramePadding`.
   call ui_align_text_to_frame_padding(cs_ctx)
   endsubroutine cl_align_text_to_frame_padding

   function cl_checkbox(label, v) result(changed)
   !< `Checkbox(label, &v)`.
   character(len=*), intent(in)    :: label   !< Label.
   logical,          intent(inout) :: v       !< Value.
   logical                         :: changed !< Changed.

   changed = ui_checkbox(cs_ctx, label, v)
   endfunction cl_checkbox

   function cl_selectable(label, selected, flags, w, h) result(pressed)
   !< `Selectable(label, selected, flags, ImVec2(w, h))`.
   character(len=*), intent(in) :: label    !< Label.
   logical,          intent(in) :: selected !< Selected.
   integer(c_int),   intent(in) :: flags    !< `ImGuiSelectableFlags_*`.
   real(c_float),    intent(in) :: w, h     !< Size.
   logical                      :: pressed  !< Pressed.

   pressed = ui_selectable(cs_ctx, label, selected, flags, w, h)
   endfunction cl_selectable

   subroutine cl_set_scroll_here_y(ratio)
   !< `SetScrollHereY(ratio)`.
   real(c_float), intent(in) :: ratio !< Where.

   call ui_set_scroll_here_y(cs_ctx, ratio)
   endsubroutine cl_set_scroll_here_y

   function cl_window_appearing() result(yes)
   !< `IsWindowAppearing`.
   logical :: yes !< Appearing.

   yes = cs_ctx%windows(cs_ctx%current_window)%appearing
   endfunction cl_window_appearing

   subroutine cl_draw_text(x, y, col, text)
   !< `GetWindowDrawList()->AddText(ImVec2(x, y), col, text)`.
   real(c_float),    intent(in) :: x, y !< Position.
   integer(c_int),   intent(in) :: col  !< Colour.
   character(len=*), intent(in) :: text !< Text.

   if (len(text) == 0) return
   if (ui_write_window(cs_ctx) > 0_int32) call ui_add_text(cs_ctx, x, y, col, text)
   endsubroutine cl_draw_text

   subroutine cl_draw_circle(x, y, radius, col, filled, thickness)
   !< `GetWindowDrawList()->AddCircle(ImVec2(x, y), radius, col, 0, thickness)` or `AddCircleFilled`.
   real(c_float),  intent(in) :: x, y, radius !< Circle.
   integer(c_int), intent(in) :: col          !< Colour.
   logical,        intent(in) :: filled       !< Filled.
   real(c_float),  intent(in) :: thickness    !< Thickness (outline).
   integer(int32)             :: lw           !< Window whose list.

   lw = wl()
   if (filled) then
      call ui_dl_add_circle_filled(cs_ctx%windows(lw)%draw_list, x, y, radius, col, 0_int32)
   else
      call ui_dl_add_circle(cs_ctx%windows(lw)%draw_list, x, y, radius, col, 0_int32, thickness, 0_c_int)
   endif
   endsubroutine cl_draw_circle

   function cl_begin_tooltip() result(open)
   !< `BeginTooltip`: `cl_end_tooltip` when true.
   logical :: open !< Open.

   open = ui_begin_tooltip(cs_ctx)
   endfunction cl_begin_tooltip

   subroutine cl_end_tooltip()
   !< `EndTooltip`.
   call ui_end_tooltip(cs_ctx)
   endsubroutine cl_end_tooltip

   subroutine cl_set_next_window_pos(x, y, cond, px, py)
   !< `SetNextWindowPos(ImVec2(x, y), cond, ImVec2(px, py))`.
   real(c_float),  intent(in) :: x, y   !< Position.
   integer(c_int), intent(in) :: cond   !< `ImGuiCond_*`.
   real(c_float),  intent(in) :: px, py !< Pivot.

   call ui_set_next_window_pos(cs_ctx, x, y, cond, px, py)
   endsubroutine cl_set_next_window_pos

   subroutine cl_scrollbar_rect(x0, y0, x1, y1)
   !< The current window's vertical scrollbar (`GetWindowScrollbarRect(window, ImGuiAxis_Y)`).
   real(c_float), intent(out) :: x0, y0, x1, y1 !< Rectangle.
   real(c_float)              :: r(4)           !< Values.

   call ui_fig_core_scrollbar_rect(cs_ctx, r)
   x0 = r(1)
   y0 = r(2)
   x1 = r(3)
   y1 = r(4)
   endsubroutine cl_scrollbar_rect

   subroutine cl_push_clip_rect(x0, y0, x1, y1)
   !< `GetWindowDrawList()->PushClipRect(ImVec2(x0, y0), ImVec2(x1, y1))` (not intersected).
   real(c_float), intent(in) :: x0, y0, x1, y1 !< Rectangle.
   integer(int32)            :: lw             !< Window whose list.

   lw = wl()
   call ui_dl_push_clip_rect(cs_ctx%windows(lw)%draw_list, x0, y0, x1, y1, .false.)
   endsubroutine cl_push_clip_rect

   subroutine cl_pop_clip_rect()
   !< `GetWindowDrawList()->PopClipRect()`.
   integer(int32) :: lw !< Window whose list.

   lw = wl()
   call ui_dl_pop_clip_rect(cs_ctx%windows(lw)%draw_list)
   endsubroutine cl_pop_clip_rect

   function cl_mouse_hovering_rect(x0, y0, x1, y1, clip) result(yes)
   !< `IsMouseHoveringRect(ImVec2(x0, y0), ImVec2(x1, y1), clip)`.
   real(c_float), intent(in) :: x0, y0, x1, y1 !< Rectangle.
   logical,       intent(in) :: clip           !< Clipped by the window.
   logical                   :: yes            !< Hovered.

   yes = ui_is_mouse_hovering_rect(cs_ctx, x0, y0, x1, y1, clip)
   endfunction cl_mouse_hovering_rect

   subroutine cl_close_current_popup()
   !< `CloseCurrentPopup`.
   call ui_close_current_popup(cs_ctx)
   endsubroutine cl_close_current_popup

   function cl_begin_tab_bar(id) result(open)
   !< `BeginTabBar(id)`: `cl_end_tab_bar` when true.
   character(len=*), intent(in) :: id   !< ID.
   logical                      :: open !< Open.

   open = ui_begin_tab_bar(cs_ctx, id, 0_int32)
   endfunction cl_begin_tab_bar

   subroutine cl_end_tab_bar()
   !< `EndTabBar`.
   call ui_end_tab_bar(cs_ctx)
   endsubroutine cl_end_tab_bar

   function cl_begin_tab_item(label) result(open)
   !< `BeginTabItem(label)`: `cl_end_tab_item` when true.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: open  !< Selected.

   open = ui_begin_tab_item(cs_ctx, label, flags=0_int32)
   endfunction cl_begin_tab_item

   subroutine cl_end_tab_item()
   !< `EndTabItem`.
   call ui_end_tab_item(cs_ctx)
   endsubroutine cl_end_tab_item

   function cl_begin_combo(label, preview, flags) result(open)
   !< `BeginCombo(label, preview, flags)`: `cl_end_combo` when true.
   character(len=*), intent(in) :: label   !< Label.
   character(len=*), intent(in) :: preview !< Preview.
   integer(c_int),   intent(in) :: flags   !< `ImGuiComboFlags_*`.
   logical                      :: open    !< Open.

   open = ui_begin_combo(cs_ctx, label, preview, flags)
   endfunction cl_begin_combo

   subroutine cl_end_combo()
   !< `EndCombo`.
   call ui_end_combo(cs_ctx)
   endsubroutine cl_end_combo

   subroutine cl_set_next_item_width(w)
   !< `SetNextItemWidth(w)`.
   real(c_float), intent(in) :: w !< Width.

   call ui_set_next_item_width(cs_ctx, w)
   endsubroutine cl_set_next_item_width

   function cl_shortcut(chord) result(yes)
   !< `Shortcut(chord)`: routed to the focused window and its parents.
   integer(c_int), intent(in) :: chord !< Key chord.
   logical                    :: yes   !< Pressed.

   yes = ui_shortcut(cs_ctx, chord, 0_int32)
   endfunction cl_shortcut

   function cl_invisible_button(id, w, h) result(pressed)
   !< `InvisibleButton(id, ImVec2(w, h))`.
   character(len=*), intent(in) :: id      !< ID.
   real(c_float),    intent(in) :: w, h    !< Size.
   logical                      :: pressed !< Pressed.

   pressed = ui_invisible_button(cs_ctx, id, w, h, 0_int32)
   endfunction cl_invisible_button

   function cl_window_height() result(h)
   !< `GetWindowHeight`.
   real(c_float) :: h !< Height.

   h = cs_ctx%windows(cs_ctx%current_window)%size(2)
   endfunction cl_window_height

   subroutine cl_set_keyboard_focus_here()
   !< `SetKeyboardFocusHere()`.
   call ui_set_keyboard_focus_here(cs_ctx, 0_int32)
   endsubroutine cl_set_keyboard_focus_here

   function cl_item_visible() result(yes)
   !< `IsItemVisible`.
   logical :: yes !< Visible.

   yes = ui_is_item_visible(cs_ctx)
   endfunction cl_item_visible

   subroutine cl_set_cursor_screen_pos(x, y)
   !< `SetCursorScreenPos`.
   real(c_float), intent(in) :: x, y !< Position, on the screen.

   call ui_set_cursor_screen_pos(cs_ctx, x, y)
   endsubroutine cl_set_cursor_screen_pos

   function cl_time() result(t)
   !< `GetTime`.
   real(c_double) :: t !< Seconds.

   t = cs_ctx%io%time
   endfunction cl_time
endmodule figure_core_layout
