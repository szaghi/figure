!< figure_ui_layout, the core's layout calls: cursor, lines, groups, indentation, item widths, wrapping, scrolling.
module figure_ui_layout
!< figure_ui_layout, the core's layout calls: cursor, lines, groups, indentation, item widths, wrapping, scrolling.
!<
!< szaghi/figure#15 P18, Implementation B of the core, over figure_ui_context: Dear ImGui 1.93's layout section
!< (imgui.cpp `SameLine`, `Get/SetCursorPos*`, `GetCursorStartPos`, `Indent`, `Unindent`, `SetNextItemWidth`,
!< `PushItemWidth`, `PushMultiItemsWidths`, `PopItemWidth`, `CalcItemWidth`, `GetTextLineHeight*`, `GetFrameHeight*`,
!< `BeginGroup`, `EndGroup`, `PushTextWrapPos`, `PopTextWrapPos`, `CalcWrapWidthForPos`, `IsRectVisible`), the scrolling API
!< (`GetScrollX/Y`, `GetScrollMaxX/Y`, `SetScrollX/Y`, `SetScrollFromPosX/Y`, `SetScrollHereX/Y`), the item-only
!< widgets (imgui_widgets.cpp `Spacing`, `Dummy`, `NewLine`, `AlignTextToFramePadding`, `InvisibleButton`) and a text
!< item (`TextEx`: `ui_text_item`, laid out and drawn with figure_ui_render; a text over 2000 bytes not wrapped drawn
!< line by line, the lines outside the window's clip rect skipped and counted), with Dear ImGui's arithmetic in
!< `real(c_float)` in the same order. All act on the context's current window.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiItemFlags_NoNav, ImGuiItemFlags_NoTabStop, ImGuiButtonFlags_EnableNav
use figure_ui_context
use figure_ui_render, only : ui_render_nav_cursor, ui_render_text_wrapped, ui_render_text

implicit none
private
public :: ui_same_line, ui_new_line, ui_spacing, ui_dummy, ui_indent, ui_unindent, ui_align_text_to_frame_padding
public :: ui_get_cursor_pos, ui_get_cursor_screen_pos, ui_get_cursor_start_pos, ui_set_cursor_pos, ui_set_cursor_pos_x
public :: ui_set_cursor_pos_y, ui_set_cursor_screen_pos
public :: ui_set_next_item_width, ui_push_item_width, ui_push_multi_items_widths, ui_pop_item_width, ui_calc_item_width
public :: ui_get_text_line_height, ui_get_text_line_height_with_spacing, ui_get_frame_height
public :: ui_get_frame_height_with_spacing, ui_begin_group, ui_end_group, ui_push_text_wrap_pos, ui_pop_text_wrap_pos
public :: ui_calc_wrap_width_for_pos, ui_invisible_button, ui_text_item
public :: ui_get_scroll_x, ui_get_scroll_y, ui_get_scroll_max_x, ui_get_scroll_max_y, ui_set_scroll_x, ui_set_scroll_y
public :: ui_set_scroll_from_pos_x, ui_set_scroll_from_pos_y, ui_set_scroll_here_x, ui_set_scroll_here_y
public :: ui_get_window_pos, ui_get_window_size, ui_is_rect_visible
public :: UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT

integer(int32), parameter :: UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT = 1_int32 !< ImGuiTextFlags_NoWidthForLargeClippedText.

contains
   ! lines and cursor

   subroutine ui_same_line(ctx, offset_from_start_x, spacing_w)
   !< `SameLine(offset_from_start_x, spacing_w)`: back to the previous line, after its item or at an offset.
   type(ui_context), intent(inout)        :: ctx                 !< Context.
   real(c_float),    intent(in), optional :: offset_from_start_x !< Offset from the window's left (default 0: after).
   real(c_float),    intent(in), optional :: spacing_w           !< Spacing (default -1: ItemSpacing.x or none).
   real(c_float)                          :: off                 !< Offset.
   real(c_float)                          :: sp                  !< Spacing.

   associate(win => ctx%windows(ctx%current_window))
   if (win%skip_items) return
   off = 0.0_c_float
   if (present(offset_from_start_x)) off = offset_from_start_x
   sp = -1.0_c_float
   if (present(spacing_w)) sp = spacing_w
   if (off /= 0.0_c_float) then
      if (sp < 0.0_c_float) sp = 0.0_c_float
      win%cursor_pos(1) = win%pos(1) - win%scroll(1) + off + sp + win%group_offset + win%columns_offset
      win%cursor_pos(2) = win%cursor_pos_prev_line(2)
   else
      if (sp < 0.0_c_float) sp = ctx%style%item_spacing(1)
      win%cursor_pos(1) = win%cursor_pos_prev_line(1) + sp
      win%cursor_pos(2) = win%cursor_pos_prev_line(2)
   endif
   win%curr_line_size = win%prev_line_size
   win%curr_line_text_base_offset = win%prev_line_text_base_offset
   win%is_same_line = .true.
   endassociate
   endsubroutine ui_same_line

   subroutine ui_new_line(ctx)
   !< `NewLine()`: end the line (a line of the font's height when empty).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: w      !< Window.
   integer(int32)                  :: backup !< Layout kept.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   backup = ctx%windows(w)%layout_type
   ctx%windows(w)%layout_type = UI_LAYOUT_VERTICAL
   ctx%windows(w)%is_same_line = .false.
   if (ctx%windows(w)%curr_line_size(2) > 0.0_c_float) then
      call ui_item_size(ctx, 0.0_c_float, 0.0_c_float)
   else
      call ui_item_size(ctx, 0.0_c_float, ctx%font_size)
   endif
   ctx%windows(w)%layout_type = backup
   endsubroutine ui_new_line

   subroutine ui_spacing(ctx)
   !< `Spacing()`: an empty item.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   call ui_item_size(ctx, 0.0_c_float, 0.0_c_float)
   endsubroutine ui_spacing

   subroutine ui_dummy(ctx, size_x, size_y)
   !< `Dummy(size)`: an item of a size, nothing in it.
   type(ui_context), intent(inout) :: ctx    !< Context.
   real(c_float),    intent(in)    :: size_x !< Width.
   real(c_float),    intent(in)    :: size_y !< Height.
   integer(int32)                  :: w      !< Window.
   real(c_float)                   :: bb(4)  !< Item rect.
   logical                         :: vis    !< ItemAdd's result.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   bb = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2), &
         ctx%windows(w)%cursor_pos(1) + size_x, ctx%windows(w)%cursor_pos(2) + size_y]
   call ui_item_size(ctx, size_x, size_y)
   vis = ui_item_add(ctx, bb, 0_int32)
   endsubroutine ui_dummy

   subroutine ui_indent(ctx, indent_w)
   !< `Indent(indent_w)` (0: IndentSpacing).
   type(ui_context), intent(inout)        :: ctx      !< Context.
   real(c_float),    intent(in), optional :: indent_w !< Indentation [pixels].
   integer(int32)                         :: w        !< Window.
   real(c_float)                          :: d        !< Indentation.

   w = ui_write_window(ctx)
   d = 0.0_c_float
   if (present(indent_w)) d = indent_w
   if (d == 0.0_c_float) d = ctx%style%indent_spacing
   associate(win => ctx%windows(w))
   win%indent = win%indent + d
   win%cursor_pos(1) = win%pos(1) + win%indent + win%columns_offset
   endassociate
   endsubroutine ui_indent

   subroutine ui_unindent(ctx, indent_w)
   !< `Unindent(indent_w)` (0: IndentSpacing).
   type(ui_context), intent(inout)        :: ctx      !< Context.
   real(c_float),    intent(in), optional :: indent_w !< Indentation [pixels].
   integer(int32)                         :: w        !< Window.
   real(c_float)                          :: d        !< Indentation.

   w = ui_write_window(ctx)
   d = 0.0_c_float
   if (present(indent_w)) d = indent_w
   if (d == 0.0_c_float) d = ctx%style%indent_spacing
   associate(win => ctx%windows(w))
   win%indent = win%indent - d
   win%cursor_pos(1) = win%pos(1) + win%indent + win%columns_offset
   endassociate
   endsubroutine ui_unindent

   subroutine ui_align_text_to_frame_padding(ctx)
   !< `AlignTextToFramePadding()`: the line's height and text baseline those of a framed widget.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.

   w = ui_write_window(ctx)
   associate(win => ctx%windows(w))
   if (win%skip_items) return
   win%curr_line_size(2) = im_max(win%curr_line_size(2), ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float)
   win%curr_line_text_base_offset = im_max(win%curr_line_text_base_offset, ctx%style%frame_padding(2))
   endassociate
   endsubroutine ui_align_text_to_frame_padding

   pure function ui_get_cursor_pos(ctx) result(p)
   !< `GetCursorPos()`: the cursor in window coordinates.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Cursor.

   associate(win => ctx%windows(ctx%current_window))
   p = win%cursor_pos - win%pos + win%scroll
   endassociate
   endfunction ui_get_cursor_pos

   pure function ui_get_cursor_screen_pos(ctx) result(p)
   !< `GetCursorScreenPos()`.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Cursor.

   p = ctx%windows(ctx%current_window)%cursor_pos
   endfunction ui_get_cursor_screen_pos

   pure function ui_get_cursor_start_pos(ctx) result(p)
   !< `GetCursorStartPos()`: the contents' start in window coordinates.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Start.

   associate(win => ctx%windows(ctx%current_window))
   p = win%cursor_start_pos - win%pos
   endassociate
   endfunction ui_get_cursor_start_pos

   subroutine ui_set_cursor_pos(ctx, x, y)
   !< `SetCursorPos(local_pos)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: x   !< Abscissa in window coordinates.
   real(c_float),    intent(in)    :: y   !< Ordinate in window coordinates.
   integer(int32)                  :: w   !< Window.

   w = ui_write_window(ctx)
   associate(win => ctx%windows(w))
   win%cursor_pos(1) = win%pos(1) - win%scroll(1) + x
   win%cursor_pos(2) = win%pos(2) - win%scroll(2) + y
   win%is_set_pos = .true.
   endassociate
   endsubroutine ui_set_cursor_pos

   subroutine ui_set_cursor_pos_x(ctx, x)
   !< `SetCursorPosX(x)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: x   !< Abscissa in window coordinates.
   integer(int32)                  :: w   !< Window.

   w = ui_write_window(ctx)
   associate(win => ctx%windows(w))
   win%cursor_pos(1) = win%pos(1) - win%scroll(1) + x
   win%is_set_pos = .true.
   endassociate
   endsubroutine ui_set_cursor_pos_x

   subroutine ui_set_cursor_pos_y(ctx, y)
   !< `SetCursorPosY(y)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: y   !< Ordinate in window coordinates.
   integer(int32)                  :: w   !< Window.

   w = ui_write_window(ctx)
   associate(win => ctx%windows(w))
   win%cursor_pos(2) = win%pos(2) - win%scroll(2) + y
   win%is_set_pos = .true.
   endassociate
   endsubroutine ui_set_cursor_pos_y

   subroutine ui_set_cursor_screen_pos(ctx, x, y)
   !< `SetCursorScreenPos(pos)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: x   !< Abscissa [pixels].
   real(c_float),    intent(in)    :: y   !< Ordinate [pixels].
   integer(int32)                  :: w   !< Window.

   w = ui_write_window(ctx)
   ctx%windows(w)%cursor_pos = [x, y]
   ctx%windows(w)%is_set_pos = .true.
   endsubroutine ui_set_cursor_screen_pos

   pure function ui_get_window_pos(ctx) result(p)
   !< `GetWindowPos()`.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Position.

   p = ctx%windows(ctx%current_window)%pos
   endfunction ui_get_window_pos

   pure function ui_get_window_size(ctx) result(s)
   !< `GetWindowSize()`.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: s(2) !< Size.

   s = ctx%windows(ctx%current_window)%size
   endfunction ui_get_window_size

   pure function ui_is_rect_visible(ctx, x0, y0, x1, y1) result(visible)
   !< `IsRectVisible(rect_min, rect_max)`: the rectangle overlaps the current window's clip rect (an empty one does not).
   type(ui_context), intent(in) :: ctx     !< Context.
   real(c_float),    intent(in) :: x0, y0  !< Upper-left corner [pixels].
   real(c_float),    intent(in) :: x1, y1  !< Lower-right corner [pixels].
   logical                      :: visible !< Visible.

   visible = rect_overlaps(ctx%windows(ctx%current_window)%clip_rect, [x0, y0, x1, y1])
   endfunction ui_is_rect_visible

   ! item widths, heights

   subroutine ui_set_next_item_width(ctx, item_width)
   !< `SetNextItemWidth(item_width)`.
   type(ui_context), intent(inout) :: ctx        !< Context.
   real(c_float),    intent(in)    :: item_width !< Width (< 0: the available width less it).

   ctx%next_item_has = ior(ctx%next_item_has, UI_NID_HAS_WIDTH)
   ctx%next_item_width = item_width
   endsubroutine ui_set_next_item_width

   subroutine push_width(win, v)
   !< Push an item width on a window's stack.
   type(ui_window), intent(inout) :: win      !< Window.
   real(c_float),   intent(in)    :: v        !< Width.
   real(c_float), allocatable     :: grown(:) !< Stack grown.

   if (win%n_item_width >= size(win%item_width_stack, kind=int32)) then
      allocate(grown(2_int32 * size(win%item_width_stack, kind=int32)))
      grown(1:win%n_item_width) = win%item_width_stack(1:win%n_item_width)
      call move_alloc(grown, win%item_width_stack)
   endif
   win%n_item_width = win%n_item_width + 1_int32
   win%item_width_stack(win%n_item_width) = v
   endsubroutine push_width

   subroutine ui_push_item_width(ctx, item_width)
   !< `PushItemWidth(item_width)` (0: the default).
   type(ui_context), intent(inout) :: ctx        !< Context.
   real(c_float),    intent(in)    :: item_width !< Width.

   associate(win => ctx%windows(ctx%current_window))
   call push_width(win, win%item_width)
   if (item_width == 0.0_c_float) then
      win%item_width = win%item_width_default
   else
      win%item_width = item_width
   endif
   endassociate
   ctx%next_item_has = iand(ctx%next_item_has, not(UI_NID_HAS_WIDTH))
   endsubroutine ui_push_item_width

   subroutine ui_push_multi_items_widths(ctx, components, w_full)
   !< `PushMultiItemsWidths(components, w_full)`.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: components !< Items.
   real(c_float),    intent(in)    :: w_full     !< Whole width.
   real(c_float)                   :: w_items    !< Width of the items.
   real(c_float)                   :: prev       !< Previous split.
   real(c_float)                   :: next       !< Next split.
   integer(int32)                  :: i          !< Counter.

   associate(win => ctx%windows(ctx%current_window))
   call push_width(win, win%item_width)
   w_items = w_full - ctx%style%item_inner_spacing(1) * real(components - 1_int32, c_float)
   prev = w_items
   do i = components - 1_int32, 1_int32, -1_int32
      next = im_trunc(w_items * real(i, c_float) / real(components, c_float))
      call push_width(win, im_max(prev - next, 1.0_c_float))
      prev = next
   enddo
   win%item_width = im_max(prev, 1.0_c_float)
   endassociate
   ctx%next_item_has = iand(ctx%next_item_has, not(UI_NID_HAS_WIDTH))
   endsubroutine ui_push_multi_items_widths

   subroutine ui_pop_item_width(ctx)
   !< `PopItemWidth()`.
   type(ui_context), intent(inout) :: ctx !< Context.

   associate(win => ctx%windows(ctx%current_window))
   if (win%n_item_width <= 0_int32) return
   win%item_width = win%item_width_stack(win%n_item_width)
   win%n_item_width = win%n_item_width - 1_int32
   endassociate
   endsubroutine ui_pop_item_width

   pure function ui_calc_item_width(ctx) result(w)
   !< `CalcItemWidth()`.
   type(ui_context), intent(in) :: ctx      !< Context.
   real(c_float)                :: w        !< Item width.
   real(c_float)                :: avail(2) !< Space available.

   if (iand(ctx%next_item_has, UI_NID_HAS_WIDTH) /= 0_int32) then
      w = ctx%next_item_width
   else
      w = ctx%windows(ctx%current_window)%item_width
   endif
   if (w < 0.0_c_float) then
      avail = ui_get_content_region_avail(ctx)
      w = im_max(1.0_c_float, avail(1) + w)
   endif
   w = im_trunc(w)
   endfunction ui_calc_item_width

   pure function ui_get_text_line_height(ctx) result(h)
   !< `GetTextLineHeight()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: h   !< Height.

   h = ctx%font_size
   endfunction ui_get_text_line_height

   pure function ui_get_text_line_height_with_spacing(ctx) result(h)
   !< `GetTextLineHeightWithSpacing()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: h   !< Height.

   h = ctx%font_size + ctx%style%item_spacing(2)
   endfunction ui_get_text_line_height_with_spacing

   pure function ui_get_frame_height(ctx) result(h)
   !< `GetFrameHeight()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: h   !< Height.

   h = ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float
   endfunction ui_get_frame_height

   pure function ui_get_frame_height_with_spacing(ctx) result(h)
   !< `GetFrameHeightWithSpacing()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: h   !< Height.

   h = ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float + ctx%style%item_spacing(2)
   endfunction ui_get_frame_height_with_spacing

   ! groups

   subroutine ui_begin_group(ctx)
   !< `BeginGroup()`: lock the horizontal start, gather the items into one.
   type(ui_context), intent(inout) :: ctx      !< Context.
   type(ui_group_data), allocatable :: grown(:) !< Stack grown.
   integer(int32)                  :: w        !< Window.

   w = ctx%current_window
   if (.not. allocated(ctx%groups)) allocate(ctx%groups(8))
   if (ctx%n_groups >= size(ctx%groups, kind=int32)) then
      allocate(grown(2_int32 * size(ctx%groups, kind=int32)))
      grown(1:ctx%n_groups) = ctx%groups(1:ctx%n_groups)
      call move_alloc(grown, ctx%groups)
   endif
   ctx%n_groups = ctx%n_groups + 1_int32
   associate(gd => ctx%groups(ctx%n_groups), win => ctx%windows(w))
   gd%window_id = win%id
   gd%backup_cursor_pos = win%cursor_pos
   gd%backup_cursor_pos_prev_line = win%cursor_pos_prev_line
   gd%backup_cursor_max_pos = win%cursor_max_pos
   gd%backup_indent = win%indent
   gd%backup_group_offset = win%group_offset
   gd%backup_curr_line_size = win%curr_line_size
   gd%backup_curr_line_text_base_offset = win%curr_line_text_base_offset
   gd%backup_active_id_is_alive = ctx%active_id_is_alive
   gd%backup_hovered_id_is_alive = ctx%hovered_id /= 0_int32
   gd%backup_is_same_line = win%is_same_line
   gd%backup_any_id_edited = ctx%any_id_edited_this_frame
   gd%backup_deactivated_id_is_alive = ctx%deactivated_is_alive
   gd%emit_item = .true.
   win%group_offset = win%cursor_pos(1) - win%pos(1) - win%columns_offset
   win%indent = win%group_offset
   win%cursor_max_pos = win%cursor_pos
   win%curr_line_size = 0.0_c_float
   endassociate
   endsubroutine ui_begin_group

   subroutine ui_end_group(ctx)
   !< `EndGroup()`: the group as one item (its rect, the active and hovered state of the items in it).
   type(ui_context), intent(inout) :: ctx          !< Context.
   type(ui_group_data)             :: gd           !< Group.
   integer(int32)                  :: w            !< Window.
   real(c_float)                   :: bb(4)        !< Group rect.
   logical                         :: vis          !< ItemAdd's result.
   logical                         :: has_active   !< The active item is in the group.
   logical                         :: has_deactive !< An item of the group was deactivated.

   w = ctx%current_window
   gd = ctx%groups(ctx%n_groups)
   associate(win => ctx%windows(w))
   bb(1:2) = gd%backup_cursor_pos
   bb(3) = im_max(im_max(win%cursor_max_pos(1), ctx%last_item_rect(3)), gd%backup_cursor_pos(1))
   bb(4) = im_max(im_max(win%cursor_max_pos(2), ctx%last_item_rect(4)), gd%backup_cursor_pos(2))
   win%cursor_pos = gd%backup_cursor_pos
   win%cursor_pos_prev_line = gd%backup_cursor_pos_prev_line
   win%cursor_max_pos(1) = im_max(gd%backup_cursor_max_pos(1), bb(3))
   win%cursor_max_pos(2) = im_max(gd%backup_cursor_max_pos(2), bb(4))
   win%indent = gd%backup_indent
   win%group_offset = gd%backup_group_offset
   win%curr_line_size = gd%backup_curr_line_size
   win%curr_line_text_base_offset = gd%backup_curr_line_text_base_offset
   win%is_same_line = gd%backup_is_same_line
   endassociate
   if (.not. gd%emit_item) then
      ctx%n_groups = ctx%n_groups - 1_int32
      return
   endif
   ctx%windows(w)%curr_line_text_base_offset = im_max(ctx%windows(w)%prev_line_text_base_offset, &
                                                      gd%backup_curr_line_text_base_offset)
   call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2))
   vis = ui_item_add(ctx, bb, 0_int32, ImGuiItemFlags_NoTabStop)
   has_active = gd%backup_active_id_is_alive /= ctx%active_id .and. ctx%active_id_is_alive == ctx%active_id .and. &
                ctx%active_id /= 0_int32
   has_deactive = .not. gd%backup_deactivated_id_is_alive .and. ctx%deactivated_is_alive
   if (has_active) then
      ctx%last_item_id = ctx%active_id
   elseif (has_deactive) then
      ctx%last_item_id = ctx%deactivated_id
   endif
   ctx%last_item_rect = bb
   if (.not. gd%backup_hovered_id_is_alive .and. ctx%hovered_id /= 0_int32) &
      ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HOVERED_WINDOW)
   if (ctx%any_id_edited_this_frame .and. .not. gd%backup_any_id_edited) &
      ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_EDITED)
   ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HAS_DEACTIVATED)
   if (has_deactive) ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_DEACTIVATED)
   ctx%n_groups = ctx%n_groups - 1_int32
   endsubroutine ui_end_group

   ! text wrapping

   subroutine ui_push_text_wrap_pos(ctx, wrap_local_pos_x)
   !< `PushTextWrapPos(wrap_local_pos_x)` (< 0 none, 0 the window's right, > 0 a window-local position).
   type(ui_context), intent(inout) :: ctx              !< Context.
   real(c_float),    intent(in)    :: wrap_local_pos_x !< Wrap position.
   real(c_float), allocatable      :: grown(:)         !< Stack grown.

   associate(win => ctx%windows(ctx%current_window))
   if (win%n_text_wrap_pos >= size(win%text_wrap_pos_stack, kind=int32)) then
      allocate(grown(2_int32 * size(win%text_wrap_pos_stack, kind=int32)))
      grown(1:win%n_text_wrap_pos) = win%text_wrap_pos_stack(1:win%n_text_wrap_pos)
      call move_alloc(grown, win%text_wrap_pos_stack)
   endif
   win%n_text_wrap_pos = win%n_text_wrap_pos + 1_int32
   win%text_wrap_pos_stack(win%n_text_wrap_pos) = win%text_wrap_pos
   win%text_wrap_pos = wrap_local_pos_x
   endassociate
   endsubroutine ui_push_text_wrap_pos

   subroutine ui_pop_text_wrap_pos(ctx)
   !< `PopTextWrapPos()`.
   type(ui_context), intent(inout) :: ctx !< Context.

   associate(win => ctx%windows(ctx%current_window))
   if (win%n_text_wrap_pos <= 0_int32) return
   win%text_wrap_pos = win%text_wrap_pos_stack(win%n_text_wrap_pos)
   win%n_text_wrap_pos = win%n_text_wrap_pos - 1_int32
   endassociate
   endsubroutine ui_pop_text_wrap_pos

   pure function ui_calc_wrap_width_for_pos(ctx, pos_x, wrap_pos_x) result(width)
   !< `CalcWrapWidthForPos(pos, wrap_pos_x)`.
   type(ui_context), intent(in) :: ctx        !< Context.
   real(c_float),    intent(in) :: pos_x      !< Text's left [pixels].
   real(c_float),    intent(in) :: wrap_pos_x !< Wrap position (window-local).
   real(c_float)                :: width      !< Wrap width (0: none).
   real(c_float)                :: x          !< Wrap position [pixels].

   width = 0.0_c_float
   if (wrap_pos_x < 0.0_c_float) return
   associate(win => ctx%windows(ctx%current_window))
   if (wrap_pos_x == 0.0_c_float) then
      x = win%work_rect(3)
   else
      x = wrap_pos_x + win%pos(1) - win%scroll(1)
   endif
   endassociate
   width = im_max(x - pos_x, 1.0_c_float)
   endfunction ui_calc_wrap_width_for_pos

   ! item-only widgets

   function ui_invisible_button(ctx, str_id, size_x, size_y, flags) result(pressed)
   !< `InvisibleButton(str_id, size, flags)`: a button's behaviour, nothing drawn but the navigation cursor.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: str_id  !< Identifier.
   real(c_float),    intent(in)           :: size_x  !< Width (0: the available).
   real(c_float),    intent(in)           :: size_y  !< Height (0: the available).
   integer(int32),   intent(in), optional :: flags   !< ImGuiButtonFlags.
   logical                                :: pressed !< Pressed.
   real(c_float), parameter               :: FLT_MIN = tiny(1.0_c_float) !< FLT_MIN.
   real(c_float)                          :: sz(2)   !< Size.
   real(c_float)                          :: bb(4)   !< Rect.
   integer(int32)                         :: w       !< Window.
   integer(int32)                         :: id      !< ID.
   integer(int32)                         :: f       !< Flags.
   logical                                :: hovered !< Hovered.
   logical                                :: held    !< Held.

   pressed = .false.
   f = 0_int32
   if (present(flags)) f = flags
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sz = ui_calc_item_size(ctx, merge(size_x, -FLT_MIN, size_x /= 0.0_c_float), &
                          merge(size_y, -FLT_MIN, size_y /= 0.0_c_float), 0.0_c_float, 0.0_c_float)
   id = ui_window_get_id(ctx%windows(w), str_id)
   bb = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2), &
         ctx%windows(w)%cursor_pos(1) + sz(1), ctx%windows(w)%cursor_pos(2) + sz(2)]
   call ui_item_size(ctx, sz(1), sz(2))
   if (.not. ui_item_add(ctx, bb, id, merge(0_int32, ImGuiItemFlags_NoNav, iand(f, ImGuiButtonFlags_EnableNav) /= 0_int32))) &
      return
   pressed = ui_button_behavior(ctx, bb, id, hovered, held, f)
   call ui_render_nav_cursor(ctx, bb, id)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, str_id, ctx%last_item_status) ! G3 H8
   endfunction ui_invisible_button

   subroutine ui_text_item(ctx, text, flags)
   !< `TextEx(text, NULL, flags)`: the text's size measured, its item added, the text drawn (wrapped at the wrap
   !< position if one is pushed); a text over 2000 bytes not wrapped takes the long-text path (`ui_text_item_long`).
   type(ui_context), intent(inout)        :: ctx   !< Context.
   character(len=*), intent(in)           :: text  !< Text.
   integer(int32),   intent(in), optional :: flags !< ImGuiTextFlags (`UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT`).
   integer(int32)                         :: w     !< Window.
   real(c_float)                          :: ww    !< Wrap width.
   real(c_float)                          :: ts(2) !< Text size.
   real(c_float)                          :: p(2)  !< Text position.
   real(c_float)                          :: bb(4) !< Rect.
   logical                                :: vis   !< ItemAdd's result.
   logical                                :: wrap  !< A wrap position is pushed.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   associate(win => ctx%windows(w))
   p = [win%cursor_pos(1), win%cursor_pos(2) + win%curr_line_text_base_offset]
   wrap = win%text_wrap_pos >= 0.0_c_float
   endassociate
   if (len(text) > 2000 .and. .not. wrap) then
      call ui_text_item_long(ctx, text, p, flags)
      return
   endif
   ww = 0.0_c_float
   if (wrap) ww = ui_calc_wrap_width_for_pos(ctx, ctx%windows(w)%cursor_pos(1), ctx%windows(w)%text_wrap_pos)
   ts = ui_calc_text_size(ctx, text, wrap_width=ww)
   bb = [p(1), p(2), p(1) + ts(1), p(2) + ts(2)]
   call ui_item_size(ctx, ts(1), ts(2), 0.0_c_float)
   vis = ui_item_add(ctx, bb, 0_int32)
   if (vis) call ui_render_text_wrapped(ctx, bb(1), bb(2), text, ww)
   endsubroutine ui_text_item

   subroutine ui_text_item_long(ctx, text, p, flags)
   !< `TextEx`'s long-text path (a text over 2000 bytes, not wrapped): drawn line by line, the lines above and below
   !< the window's clip rect skipped and counted (their widths measured unless `UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT`),
   !< the item's height the lines' count times the line height, accumulated as Dear ImGui does.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: text      !< Text.
   real(c_float),    intent(in)           :: p(2)      !< Text position (the cursor, at the line's text base offset).
   integer(int32),   intent(in), optional :: flags     !< ImGuiTextFlags.
   real(c_float)                          :: lh        !< Line height.
   real(c_float)                          :: ts(2)     !< Text size.
   real(c_float)                          :: pos(2)    !< Current line's position.
   real(c_float)                          :: lr(4)     !< Current line's rect.
   real(c_float)                          :: ls(2)     !< A line's size.
   real(c_float)                          :: bb(4)     !< Item rect.
   integer(int32)                         :: n         !< Text length.
   integer(int32)                         :: line      !< Line's first byte.
   integer(int32)                         :: le        !< Line's end (its newline, or n + 1).
   integer(int32)                         :: skippable !< Lines above the clip rect.
   integer(int32)                         :: skipped   !< Lines skipped.
   logical                                :: widths    !< Measure the clipped lines.
   logical                                :: vis       !< ItemAdd's result.

   widths = .true.
   if (present(flags)) widths = iand(flags, UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT) == 0_int32
   n = len(text, kind=int32)
   lh = ui_get_text_line_height(ctx)
   ts = 0.0_c_float
   pos = p
   line = 1_int32
   ! lines to skip
   skippable = int((ctx%windows(ctx%current_window)%clip_rect(2) - p(2)) / lh, int32)
   if (skippable > 0_int32) then
      skipped = 0_int32
      do while (line <= n .and. skipped < skippable)
         le = line_end(text, line, n)
         if (widths) then
            ls = ui_calc_text_size(ctx, text(line:le - 1_int32))
            ts(1) = im_max(ts(1), ls(1))
         endif
         line = le + 1_int32
         skipped = skipped + 1_int32
      enddo
      pos(2) = pos(2) + real(skipped, c_float) * lh
   endif
   ! lines to render
   if (line <= n) then
      lr = [pos(1), pos(2), pos(1) + FLT_MAX, pos(2) + lh]
      do while (line <= n)
         if (ui_is_clipped_ex(ctx, lr, 0_int32)) exit
         le = line_end(text, line, n)
         ls = ui_calc_text_size(ctx, text(line:le - 1_int32))
         ts(1) = im_max(ts(1), ls(1))
         call ui_render_text(ctx, pos(1), pos(2), text(line:le - 1_int32), .false.)
         line = le + 1_int32
         lr(2) = lr(2) + lh
         lr(4) = lr(4) + lh
         pos(2) = pos(2) + lh
      enddo
      ! lines remaining
      skipped = 0_int32
      do while (line <= n)
         le = line_end(text, line, n)
         if (widths) then
            ls = ui_calc_text_size(ctx, text(line:le - 1_int32))
            ts(1) = im_max(ts(1), ls(1))
         endif
         line = le + 1_int32
         skipped = skipped + 1_int32
      enddo
      pos(2) = pos(2) + real(skipped, c_float) * lh
   endif
   ts(2) = pos(2) - p(2)
   bb = [p(1), p(2), p(1) + ts(1), p(2) + ts(2)]
   call ui_item_size(ctx, ts(1), ts(2), 0.0_c_float)
   vis = ui_item_add(ctx, bb, 0_int32)
   endsubroutine ui_text_item_long

   pure function line_end(text, line, n) result(le)
   !< `ImMemchr(line, '\n', text_end - line)`: the line's newline, or the text's end (n + 1).
   character(len=*), intent(in) :: text !< Text.
   integer(int32),   intent(in) :: line !< Line's first byte.
   integer(int32),   intent(in) :: n    !< Text length.
   integer(int32)               :: le   !< Line's end.
   integer(int32)               :: k    !< Newline's offset in the line.

   k = index(text(line:n), achar(10))
   if (k == 0) then
      le = n + 1_int32
   else
      le = line + k - 1_int32
   endif
   endfunction line_end

   ! scrolling

   pure function ui_get_scroll_x(ctx) result(v)
   !< `GetScrollX()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: v   !< Scroll.

   v = ctx%windows(ctx%current_window)%scroll(1)
   endfunction ui_get_scroll_x

   pure function ui_get_scroll_y(ctx) result(v)
   !< `GetScrollY()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: v   !< Scroll.

   v = ctx%windows(ctx%current_window)%scroll(2)
   endfunction ui_get_scroll_y

   pure function ui_get_scroll_max_x(ctx) result(v)
   !< `GetScrollMaxX()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: v   !< Largest scroll.

   v = ctx%windows(ctx%current_window)%scroll_max(1)
   endfunction ui_get_scroll_max_x

   pure function ui_get_scroll_max_y(ctx) result(v)
   !< `GetScrollMaxY()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: v   !< Largest scroll.

   v = ctx%windows(ctx%current_window)%scroll_max(2)
   endfunction ui_get_scroll_max_y

   subroutine ui_set_scroll_x(ctx, v)
   !< `SetScrollX(scroll_x)`: applied at the window's next Begin.
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: v   !< Scroll.

   associate(win => ctx%windows(ctx%current_window))
   win%scroll_target(1) = v
   win%scroll_target_center_ratio(1) = 0.0_c_float
   win%scroll_target_edge_snap_dist(1) = 0.0_c_float
   endassociate
   endsubroutine ui_set_scroll_x

   subroutine ui_set_scroll_y(ctx, v)
   !< `SetScrollY(scroll_y)`: applied at the window's next Begin.
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: v   !< Scroll.

   associate(win => ctx%windows(ctx%current_window))
   win%scroll_target(2) = v
   win%scroll_target_center_ratio(2) = 0.0_c_float
   win%scroll_target_edge_snap_dist(2) = 0.0_c_float
   endassociate
   endsubroutine ui_set_scroll_y

   subroutine ui_set_scroll_from_pos_x(ctx, local_x, center_x_ratio)
   !< `SetScrollFromPosX(local_x, center_x_ratio)`.
   type(ui_context), intent(inout) :: ctx            !< Context.
   real(c_float),    intent(in)    :: local_x        !< Position in window coordinates.
   real(c_float),    intent(in)    :: center_x_ratio !< 0 left, 0.5 centre, 1 right.

   associate(win => ctx%windows(ctx%current_window))
   win%scroll_target(1) = im_trunc(local_x - win%deco_outer_x1 - win%deco_inner_x1 + win%scroll(1))
   win%scroll_target_center_ratio(1) = center_x_ratio
   win%scroll_target_edge_snap_dist(1) = 0.0_c_float
   endassociate
   endsubroutine ui_set_scroll_from_pos_x

   subroutine ui_set_scroll_from_pos_y(ctx, local_y, center_y_ratio)
   !< `SetScrollFromPosY(local_y, center_y_ratio)`.
   type(ui_context), intent(inout) :: ctx            !< Context.
   real(c_float),    intent(in)    :: local_y        !< Position in window coordinates.
   real(c_float),    intent(in)    :: center_y_ratio !< 0 top, 0.5 centre, 1 bottom.

   associate(win => ctx%windows(ctx%current_window))
   win%scroll_target(2) = im_trunc(local_y - win%deco_outer_y1 - win%deco_inner_y1 + win%scroll(2))
   win%scroll_target_center_ratio(2) = center_y_ratio
   win%scroll_target_edge_snap_dist(2) = 0.0_c_float
   endassociate
   endsubroutine ui_set_scroll_from_pos_y

   subroutine ui_set_scroll_here_x(ctx, center_x_ratio)
   !< `SetScrollHereX(center_x_ratio)`: scroll to the last item.
   type(ui_context), intent(inout) :: ctx            !< Context.
   real(c_float),    intent(in)    :: center_x_ratio !< 0 left, 0.5 centre, 1 right of the item.
   real(c_float)                   :: sp             !< Spacing.
   real(c_float)                   :: a              !< Lerp's start.
   real(c_float)                   :: b              !< Lerp's end.
   real(c_float)                   :: t              !< Target.

   associate(win => ctx%windows(ctx%current_window))
   sp = im_max(win%window_padding(1), ctx%style%item_spacing(1))
   a = ctx%last_item_rect(1) - sp
   b = ctx%last_item_rect(3) + sp
   t = a + (b - a) * center_x_ratio
   endassociate
   call ui_set_scroll_from_pos_x(ctx, t - ctx%windows(ctx%current_window)%pos(1), center_x_ratio)
   associate(win => ctx%windows(ctx%current_window))
   win%scroll_target_edge_snap_dist(1) = im_max(0.0_c_float, win%window_padding(1) - sp)
   endassociate
   endsubroutine ui_set_scroll_here_x

   subroutine ui_set_scroll_here_y(ctx, center_y_ratio)
   !< `SetScrollHereY(center_y_ratio)`: scroll to the last line.
   type(ui_context), intent(inout) :: ctx            !< Context.
   real(c_float),    intent(in)    :: center_y_ratio !< 0 top, 0.5 centre, 1 bottom of the line.
   real(c_float)                   :: sp             !< Spacing.
   real(c_float)                   :: a              !< Lerp's start.
   real(c_float)                   :: b              !< Lerp's end.
   real(c_float)                   :: t              !< Target.

   associate(win => ctx%windows(ctx%current_window))
   sp = im_max(win%window_padding(2), ctx%style%item_spacing(2))
   a = win%cursor_pos_prev_line(2) - sp
   b = win%cursor_pos_prev_line(2) + win%prev_line_size(2) + sp
   t = a + (b - a) * center_y_ratio
   endassociate
   call ui_set_scroll_from_pos_y(ctx, t - ctx%windows(ctx%current_window)%pos(2), center_y_ratio)
   associate(win => ctx%windows(ctx%current_window))
   win%scroll_target_edge_snap_dist(2) = im_max(0.0_c_float, win%window_padding(2) - sp)
   endassociate
   endsubroutine ui_set_scroll_here_y
endmodule figure_ui_layout
