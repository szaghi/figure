!< figure_ui_glue, the Markdown renderer's and the code editor's reads of the core: native glue as B's procedures.
module figure_ui_glue
!< figure_ui_glue, the Markdown renderer's and the code editor's reads of the core: native glue as B's procedures.
!<
!< szaghi/figure#15 G3 H9, implementation B of the core: the C++ glue that implementation A of the seam calls where no C
!< API function of Dear ImGui gives what the Fortran Markdown renderer (src/paths/fortran/markdown/, through
!< figure_core_layout) and the Fortran code editor (src/paths/fortran/editor/, through figure_core_text) read or do,
!< the same over B's context, so that B's seam modules of those names (src/paths/fortran/core/seam/) are thin:
!<
!< - native/figure_markdown.cpp's `fig_core_*`: the scale of a size pushed with `PushFont(NULL, size)` against the
!<   frame's base size (`ui_fig_core_font_scale`), the window's line left open by `SameLine` (`DC.IsSameLine`,
!<   `ui_fig_core_line_open`), the window's state (position, scroll, decorations, work rect, size, scroll bar, contents'
!<   start: `ui_fig_core_window_state`), the input state (the last left click's place, the wheels, the mouse's move,
!<   the macOS behaviours, a text field wanting the keys, a touch screen, shift, the characters typed and a slash among
!<   them: `ui_fig_core_io_state`), the window's list's vertices counted and shifted in x (`ui_fig_core_vtx_count`,
!<   `ui_fig_core_vtx_shift`: an aligned table cell), the style's values the renderer reads (`ui_fig_core_style`), the
!<   window's vertical scroll bar's rect (`ui_fig_core_scrollbar_rect`), imgui_rich_md's find field
!<   (`ui_fig_core_find_field`: `InputTextWithHint` and its callback: the arrows step, the down arrow opens the list,
!<   the text selected at the first callback when asked); `fig_core_tooltip` is `ui_set_tooltip`;
!< - native/figure_core_text.cpp's `fig_core_text_*`: the window's, the style's and io's values the editor reads
!<   (`ui_fig_core_text_state`), the characters typed this frame, taken (`ui_fig_core_text_chars`), a run of glyphs
!<   (`ui_fig_core_text_glyphs`: `RenderChar` of the current font, the window's list and the font size taken once), the
!<   input method's place (`ui_fig_core_text_ime`), the fork's navigation cursor of a child window
!<   (`ui_fig_core_text_nav`), TextDiff's horizontal scroll bar at the window's bottom (`ui_fig_core_text_hscroll`:
!<   figure_ui_window's `ui_scrollbar_ex`), the window's vertical one and its wheel (`ui_fig_core_text_vscroll`);
!<   `fig_core_text_input` is `ui_input_text`, `fig_core_text_front` `ui_bring_window_to_display_front`.
!<
!< Each takes B's context; the windows are the current one as the C++ reads it (`GetCurrentWindowRead`, or
!< `GetCurrentWindow` where the C++ draws or asks an ID: the window marked as written to). Values in the C++ order, to
!< the bit: side by side with the C++ on Dear ImGui in src/tests/recorded/figure_test_ui_glue.F90.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiCol_NavCursor, ImGuiConfigFlags_DockingEnable, ImGuiConfigFlags_NavEnableKeyboard, &
                                ImGuiInputTextFlags_CallbackAlways, ImGuiInputTextFlags_CallbackHistory,               &
                                ImGuiKey_DownArrow, ImGuiKey_UpArrow
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect
use figure_ui_layout, only : ui_get_scroll_max_y
use figure_ui_render, only : ui_calc_rounding_flags_for_rect_in_rect, ui_color_u32, ui_render_chars
use figure_ui_stack, only : ui_font_size_base
use figure_ui_widgets_text, only : ui_callback_select_all, ui_input_text_callback_data, ui_input_text_with_hint
use figure_ui_window, only : ui_scrollbar_ex, ui_window_scrollbar_rect

implicit none
private
public :: ui_fig_core_font_scale, ui_fig_core_line_open, ui_fig_core_window_state, ui_fig_core_io_state
public :: ui_fig_core_vtx_count, ui_fig_core_vtx_shift, ui_fig_core_style, ui_fig_core_scrollbar_rect
public :: ui_fig_core_find_field
public :: ui_fig_core_text_state, ui_fig_core_text_chars, ui_fig_core_text_glyphs, ui_fig_core_text_ime
public :: ui_fig_core_text_nav, ui_fig_core_text_hscroll, ui_fig_core_text_vscroll

integer(int32), save :: find_step = 0_int32     !< The find field's step, while its callback runs.
logical,        save :: find_dropdown = .false. !< ... the list asked.
logical,        save :: find_select = .false.   !< ... the text to select at the first callback.

contains
   ! ---- native/figure_markdown.cpp ---------------------------------------------------------------------------------
   pure function ui_fig_core_font_scale(ctx) result(s)
   !< `fig_core_font_scale`: the current base size over the frame's (`g.FontSizeBase / g.FontStack[0]
   !< .FontSizeBeforeScaling`; B's stack holds the pushes only, its first entry the frame's size), 1 without a size.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: s    !< Scale.
   real(c_float)                :: base !< The frame's base size [pixels].

   base = ui_font_size_base(ctx)
   if (ctx%n_font_stack > 0_int32) base = ctx%font_stack_size(1, 1)
   s = 1.0_c_float
   if (.not. ctx%within_frame_scope .or. base <= 0.0_c_float) return
   s = ui_font_size_base(ctx) / base
   endfunction ui_fig_core_font_scale

   pure function ui_fig_core_line_open(ctx) result(open)
   !< `fig_core_line_open`: the current window's line left open (`DC.IsSameLine`); false without a window.
   type(ui_context), intent(in) :: ctx  !< Context.
   logical                      :: open !< Open.

   open = .false.
   if (ctx%current_window > 0_int32) open = ctx%windows(ctx%current_window)%is_same_line
   endfunction ui_fig_core_line_open

   pure subroutine ui_fig_core_window_state(ctx, s)
   !< `fig_core_window_state`: the current window's position (1, 2), scroll (3, 4), largest scroll (5, 6),
   !< `DecoOuterSizeY1` (7), `DecoInnerSizeY1` (8), work rect's right edge (9), size (10, 11), a vertical scroll bar (12:
   !< 0 or 1), contents' start in the window (13, 14: `DC.CursorStartPos - Pos`).
   type(ui_context), intent(in)  :: ctx   !< Context.
   real(c_float),    intent(out) :: s(14) !< State.

   associate(w => ctx%windows(ctx%current_window))
   s(1:2) = w%pos
   s(3:4) = w%scroll
   s(5:6) = w%scroll_max
   s(7) = w%deco_outer_y1
   s(8) = w%deco_inner_y1
   s(9) = w%work_rect(3)
   s(10:11) = w%size
   s(12) = merge(1.0_c_float, 0.0_c_float, w%scrollbar_y)
   s(13) = w%cursor_start_pos(1) - w%pos(1)
   s(14) = w%cursor_start_pos(2) - w%pos(2)
   endassociate
   endsubroutine ui_fig_core_window_state

   pure subroutine ui_fig_core_io_state(ctx, f, i)
   !< `fig_core_io_state`: the last left click's place (f 1, 2), the wheel (3), the mouse's move in x (4); the macOS
   !< behaviours (i 1), a text field wanting the keys (2), a touch screen (3: never on B), shift (4), the characters
   !< typed this frame (5), a slash among them (6).
   type(ui_context), intent(in)  :: ctx  !< Context.
   real(c_float),    intent(out) :: f(4) !< Values.
   integer(c_int),   intent(out) :: i(6) !< Flags.
   integer(int32)                :: k    !< Character.

   f(1:2) = ctx%io%mouse_clicked_pos(:, 0)
   f(3) = ctx%io%mouse_wheel
   f(4) = ctx%io%mouse_delta(1)
   i(1) = merge(1_c_int, 0_c_int, ctx%io%config_mac_osx_behaviors)
   i(2) = merge(1_c_int, 0_c_int, ctx%want_text_input)
   i(3) = 0_c_int
   i(4) = merge(1_c_int, 0_c_int, ctx%io%key_shift)
   i(5) = int(ctx%io%n_chars, c_int)
   i(6) = 0_c_int
   do k = 1_int32, ctx%io%n_chars
      if (ctx%io%chars(k) == 47_int32) i(6) = 1_c_int
   enddo
   endsubroutine ui_fig_core_io_state

   function ui_fig_core_vtx_count(ctx) result(n)
   !< `fig_core_vtx_count`: the vertices of the current window's list (`GetWindowDrawList()->VtxBuffer.Size`).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: n   !< Vertices.

   n = ctx%windows(ctx%windows(ui_write_window(ctx))%dl_window)%draw_list%dl%nvtx
   endfunction ui_fig_core_vtx_count

   subroutine ui_fig_core_vtx_shift(ctx, start, dx)
   !< `fig_core_vtx_shift`: the vertices of the current window's list from `start` (0-based) moved right by dx.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: start !< First vertex, 0-based.
   real(c_float),    intent(in)    :: dx    !< Shift [pixels].
   integer(int32)                  :: lw    !< Window whose list.
   integer(int32)                  :: k     !< Vertex.

   lw = ctx%windows(ui_write_window(ctx))%dl_window
   associate(dl => ctx%windows(lw)%draw_list%dl)
   do k = max(start, 0_int32) + 1_int32, dl%nvtx
      dl%vtx(k)%x = dl%vtx(k)%x + dx
   enddo
   endassociate
   endsubroutine ui_fig_core_vtx_shift

   pure subroutine ui_fig_core_style(ctx, s)
   !< `fig_core_style`: FramePadding (1, 2), IndentSpacing (3), ItemSpacing (4, 5), WindowPadding (6, 7),
   !< ItemInnerSpacing (8, 9), ScrollbarSize (10), FontScaleMain (11), FontScaleDpi (12).
   type(ui_context), intent(in)  :: ctx   !< Context.
   real(c_float),    intent(out) :: s(12) !< Values.

   s(1:2) = ctx%style%frame_padding
   s(3) = ctx%style%indent_spacing
   s(4:5) = ctx%style%item_spacing
   s(6:7) = ctx%style%window_padding
   s(8:9) = ctx%style%item_inner_spacing
   s(10) = ctx%style%scrollbar_size
   s(11) = ctx%style%font_scale_main
   s(12) = ctx%style%font_scale_dpi
   endsubroutine ui_fig_core_style

   subroutine ui_fig_core_scrollbar_rect(ctx, r)
   !< `fig_core_scrollbar_rect`: the current window's vertical scroll bar (`GetWindowScrollbarRect(window, Y)`).
   type(ui_context), intent(inout) :: ctx  !< Context.
   real(c_float),    intent(out)   :: r(4) !< x0, y0, x1, y1.

   r = ui_window_scrollbar_rect(ctx, ui_write_window(ctx), 2_int32)
   endsubroutine ui_fig_core_scrollbar_rect

   function ui_fig_core_find_field(ctx, label, hint, buf, step, dropdown, select_query) result(changed)
   !< `fig_core_find_field`: imgui_rich_md's find field, `InputTextWithHint(label, hint, buf, CallbackHistory |
   !< CallbackAlways)` with its callback: the up and down arrows set `step` (-1, 1), the down arrow opens the list
   !< (`dropdown`), the text is selected at the first callback while `select_query` (then cleared).
   type(ui_context), intent(inout) :: ctx          !< Context.
   character(len=*), intent(in)    :: label        !< Label.
   character(len=*), intent(in)    :: hint         !< Hint.
   character(len=*), intent(inout) :: buf          !< The text, to its first NUL (`len(buf)`: the room with the NUL).
   integer(int32),   intent(inout) :: step         !< Step.
   logical,          intent(inout) :: dropdown     !< The list asked.
   logical,          intent(inout) :: select_query !< Select the text.
   logical                         :: changed      !< The text changed.

   find_step = step
   find_dropdown = dropdown
   find_select = select_query
   changed = ui_input_text_with_hint(ctx, label, hint, buf, &
                                     ior(ImGuiInputTextFlags_CallbackHistory, ImGuiInputTextFlags_CallbackAlways), &
                                     find_callback)
   step = find_step
   dropdown = find_dropdown
   select_query = find_select
   endfunction ui_fig_core_find_field

   function find_callback(data) result(r)
   !< The find field's callback (rich_md.cpp's `_DrawFindBar` lambda).
   type(ui_input_text_callback_data), intent(inout) :: data !< Event and text.
   integer(int32)                                   :: r    !< 0.

   r = 0_int32
   if (data%event_flag == ImGuiInputTextFlags_CallbackHistory) then
      find_step = merge(-1_int32, 1_int32, data%event_key == ImGuiKey_UpArrow)
      if (data%event_key == ImGuiKey_DownArrow) find_dropdown = .true.
   elseif (find_select) then
      call ui_callback_select_all(data)
      find_select = .false.
   endif
   endfunction find_callback

   ! ---- native/figure_core_text.cpp --------------------------------------------------------------------------------
   pure subroutine ui_fig_core_text_state(ctx, f, i)
   !< `fig_core_text_state`. f: the current window's InnerRect size (1, 2); the style's FontScaleDpi (3),
   !< InputTextCursorSize (4), Alpha (5); io's DeltaTime (6), MouseDoubleClickTime (7); the style's ScrollbarSize (8),
   !< ChildBorderSize (9), WindowPadding (10, 11), ItemSpacing (12, 13), FramePadding (14, 15); the window's width (16).
   !< i: the window's ScrollbarY (1), ConfigInputTextCursorBlink (2), ConfigMacOSXBehaviors (3), io's ConfigFlags as B
   !< keeps them (4: NavEnableKeyboard, DockingEnable), the window has a parent (5).
   type(ui_context), intent(in)  :: ctx   !< Context.
   real(c_float),    intent(out) :: f(16) !< Values.
   integer(c_int),   intent(out) :: i(5)  !< Flags.

   associate(w => ctx%windows(ctx%current_window), st => ctx%style)
   f(1) = w%inner_rect(3) - w%inner_rect(1)
   f(2) = w%inner_rect(4) - w%inner_rect(2)
   f(3) = st%font_scale_dpi
   f(4) = st%input_text_cursor_size
   f(5) = st%alpha
   f(6) = ctx%io%delta_time
   f(7) = ctx%io%mouse_double_click_time
   f(8) = st%scrollbar_size
   f(9) = st%child_border_size
   f(10:11) = st%window_padding
   f(12:13) = st%item_spacing
   f(14:15) = st%frame_padding
   f(16) = w%size(1)
   i(1) = merge(1_c_int, 0_c_int, w%scrollbar_y)
   i(2) = merge(1_c_int, 0_c_int, ctx%config_input_text_cursor_blink)
   i(3) = merge(1_c_int, 0_c_int, ctx%io%config_mac_osx_behaviors)
   i(4) = 0_c_int
   if (ctx%config_nav_enabled) i(4) = ior(i(4), ImGuiConfigFlags_NavEnableKeyboard)
   if (ctx%config_docking_enable) i(4) = ior(i(4), ImGuiConfigFlags_DockingEnable)
   i(5) = merge(1_c_int, 0_c_int, w%parent > 0_int32)
   endassociate
   endsubroutine ui_fig_core_text_state

   function ui_fig_core_text_chars(ctx, out, take) result(n)
   !< `fig_core_text_chars`: the characters typed this frame (`io.InputQueueCharacters`, up to size(out)) and their
   !< number; with `take`, the queue emptied.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(c_int),   intent(inout) :: out(:) !< Characters.
   logical,          intent(in)    :: take   !< Empty the queue.
   integer(c_int)                  :: n      !< Characters typed (may exceed size(out)).
   integer(int32)                  :: k      !< Character.

   n = int(ctx%io%n_chars, c_int)
   do k = 1_int32, min(ctx%io%n_chars, size(out, kind=int32))
      out(k) = int(ctx%io%chars(k), c_int)
   enddo
   if (take) ctx%io%n_chars = 0_int32
   endfunction ui_fig_core_text_chars

   subroutine ui_fig_core_text_glyphs(ctx, n, x, y, col, cp)
   !< `fig_core_text_glyphs`: n glyphs of one row at y, each `RenderChar(drawList, fontSize, (x(k), y), col(k), cp(k))`
   !< of the current font, the window's list and the font size taken once.
   type(ui_context),   intent(inout) :: ctx    !< Context.
   integer(int32),     intent(in)    :: n      !< Glyphs.
   real(c_float),      intent(in)    :: x(*)   !< Their x [pixels].
   real(c_float),      intent(in)    :: y      !< The row's y [pixels].
   integer(c_int32_t), intent(in)    :: col(*) !< Their colours.
   integer(int32),     intent(in)    :: cp(*)  !< Their code points.
   integer(int32)                    :: lw     !< Window whose list.

   lw = ctx%windows(ui_write_window(ctx))%dl_window
   call ui_render_chars(ctx, lw, ctx%font_size, n, x, y, col, cp)
   endsubroutine ui_fig_core_text_glyphs

   subroutine ui_fig_core_text_ime(ctx, x, y, h)
   !< `fig_core_text_ime`: the input method shown, for text, at (x, y), a line of height h (`PlatformImeData`).
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(c_float),    intent(in)    :: x, y, h !< Position, line height [pixels].

   ctx%ime_want_visible = .true.
   ctx%ime_want_text_input = .true.
   ctx%ime_input_pos = [x, y]
   ctx%ime_input_line_height = h
   endsubroutine ui_fig_core_text_ime

   subroutine ui_fig_core_text_nav(ctx, scale)
   !< `fig_core_text_nav`, TextEditor::render's navigation cursor of a child window: with the keyboard navigation on, a
   !< focused window without a vertical scroll bar shows the cursor around it (2 pixels out, the frame's rounding, `scale`
   !< thick, into the parent's list) while it is visible; an unfocused one keeps its layer active next frame.
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(c_float),    intent(in)    :: scale !< Thickness (the style's FontScaleDpi).
   integer(int32)                  :: w, lw !< Window, the parent's list's window.
   real(c_float)                   :: bb(4) !< The cursor's rect.

   if (.not. ctx%config_nav_enabled) return
   w = ui_write_window(ctx)
   if (ui_is_window_focused(ctx)) then
      if (ctx%nav_cursor_visible .and. .not. ctx%windows(w)%scrollbar_y) then
         bb(1:2) = ctx%windows(w)%pos
         bb(3:4) = ctx%windows(w)%pos + ctx%windows(w)%size
         bb(1:2) = bb(1:2) - 2.0_c_float
         bb(3:4) = bb(3:4) + 2.0_c_float
         lw = ctx%windows(ctx%windows(w)%parent)%dl_window
         call ui_dl_add_rect(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), ui_color_u32(ctx, ImGuiCol_NavCursor), &
                             ctx%style%frame_rounding, scale, 0_c_int)
      endif
   else
      ctx%windows(w)%nav_layers_active_mask_next = ior(ctx%windows(w)%nav_layers_active_mask_next, &
                                                       ishft(1_int32, ctx%windows(w)%nav_layer_current))
   endif
   endsubroutine ui_fig_core_text_nav

   function ui_fig_core_text_hscroll(ctx, x0, x1, id, scroll, visible, total) result(held)
   !< `fig_core_text_hscroll`, TextDiff's horizontal scroll bar over [x0, x1]: the frame at the current window's bottom
   !< (inside half its border, rounded as `std::round`; the style's ScrollbarSize high), its corners rounded where they
   !< touch the window's, `ui_scrollbar_ex` by `GetID(id)`; `scroll` whole pixels, read and written. True when held.
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(c_float),    intent(in)    :: x0, x1  !< Ends [pixels].
   character(len=*), intent(in)    :: id      !< ID's label.
   integer(int64),   intent(inout) :: scroll  !< Scroll [pixels].
   real(c_float),    intent(in)    :: visible !< Visible width [pixels].
   real(c_float),    intent(in)    :: total   !< Total width [pixels].
   logical                         :: held    !< Held.
   real(c_float)                   :: o(4)    !< The window's rect.
   real(c_float)                   :: frame(4) !< The bar's frame.
   real(c_float)                   :: bs, ss, top !< Border, bar size, the bar's top.
   integer(int32)                  :: w       !< Window.
   integer(c_int)                  :: corners !< Rounded corners.

   w = ui_write_window(ctx)
   o = ui_window_rect(ctx%windows(w))
   bs = anint(ctx%windows(w)%window_border_size * 0.5_c_float)
   ss = ctx%style%scrollbar_size
   top = max(o(2) + bs, o(4) - bs - ss)
   frame = [x0, top, x1, top + ss]
   corners = ui_calc_rounding_flags_for_rect_in_rect(frame, o, ctx%style%window_border_size)
   held = ui_scrollbar_ex(ctx, frame, ui_get_id(ctx, id), 1_int32, scroll, int(visible, int64), int(total, int64), corners)
   endfunction ui_fig_core_text_hscroll

   function ui_fig_core_text_vscroll(ctx, r) result(has)
   !< `fig_core_text_vscroll`: the current window's vertical scroll bar (r 1-4, `GetWindowScrollbarRect`; untouched
   !< without one), its border size (5), `GetScrollMaxY` (6), io.MouseWheelH (7); true when it has the bar.
   type(ui_context), intent(inout) :: ctx  !< Context.
   real(c_float),    intent(inout) :: r(7) !< Values.
   logical                         :: has  !< A vertical scroll bar.
   integer(int32)                  :: w    !< Window.

   w = ui_write_window(ctx)
   r(5) = ctx%windows(w)%window_border_size
   r(6) = ui_get_scroll_max_y(ctx)
   r(7) = ctx%io%mouse_wheel_h
   has = ctx%windows(w)%scrollbar_y
   if (has) r(1:4) = ui_window_scrollbar_rect(ctx, w, 2_int32)
   endfunction ui_fig_core_text_vscroll
endmodule figure_ui_glue
