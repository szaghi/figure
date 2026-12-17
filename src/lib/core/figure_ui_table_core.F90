!< figure_ui_table_core, the core's tables' rows, cells, backgrounds, draw channels and saved settings' text.
module figure_ui_table_core
!< figure_ui_table_core, the core's tables' rows, cells, backgrounds, draw channels and saved settings' text.
!<
!< szaghi/figure#15 P21, Implementation B of the core, over figure_ui_context and figure_ui_table_data: the parts of
!< Dear ImGui 1.93's tables (imgui_tables.cpp) that the modules below figure_ui_table need, so that the list clipper
!< (figure_ui_clipper: a row ended before it seeks), the selectables spanning a table's columns (figure_ui_widgets_basic:
!< the background channel) and the windows' settings text (figure_ui_window, figure_ui_settings) reach them without a
!< dependency cycle:
!<
!< - rows and cells: `ui_table_begin_row` (`TableBeginRow`), `ui_table_end_row` (`TableEndRow`: the row's
!<   background, its cells' backgrounds, its top border and the frozen rows' bottom one, drawn in the background
!<   channel and clipped on the CPU; past the frozen rows the cursor jumps to the scrolled body), `ui_table_begin_cell`
!<   (`TableBeginCell`: the cursor, the work rect, the clip rect and the channel of the column), `ui_table_end_cell`
!<   (`TableEndCell`: the content's width and the row's height), `ui_table_set_bg_color` (`TableSetBgColor`),
!<   `ui_table_get_cell_bg_rect` (`TableGetCellBgRect`);
!< - draw channels: `ui_table_set_channel` (the table's splitter, `DrawSplitter->SetCurrentChannel`),
!<   `ui_set_window_clip_rect_before_set_channel` (`SetWindowClipRectBeforeSetChannel`),
!<   `ui_table_push_background_channel` / `ui_table_pop_background_channel` (`TablePushBackgroundChannel`, what a
!<   selectable spanning all columns draws into), `ui_table_push_column_channel` / `ui_table_pop_column_channel`;
!< - saved settings: `ui_table_settings_create`, `ui_table_settings_find` (`TableSettingsCreate`,
!<   `TableSettingsFindByID`: entries recycled when their columns fit, else discarded and a new one appended, as
!<   Dear ImGui's chunk stream), and Dear ImGui's ini text: `ui_table_settings_write` (`TableSettingsHandler_WriteAll`,
!<   `[Table][0x%08X,%d]` sections, `RefScale=%g`, `Column %-2d` with `Weight=%.4f`, `Width=%d`, `Visible=`, `Order=`,
!<   `Sort=` and `ID=0x%08X`, glibc's digits through figure_ui_scalar_format), `ui_table_settings_read_open` /
!<   `ui_table_settings_read_line` (`ReadOpen`, `ReadLine`), `ui_table_settings_apply_all` (`ApplyAll`: every table
!<   reloads its settings), `ui_table_settings_clear_all` (`ClearAll`).
!<
!< The session date of the entries (`LastUsed=`, `io.ConfigIniSettingsSaveLastUsedDate`) is read and kept, not
!< written: B has no session date (a side-by-side test compares the text without that line).
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real32
use figure_cimgui_enums, only : ImGuiTableFlags_RowBg, ImGuiTableFlags_BordersInnerH, ImGuiTableFlags_NoClip,          &
                                ImGuiTableRowFlags_Headers, ImGuiTableColumnFlags_IndentEnable, ImGuiCol_TableRowBg,    &
                                ImGuiCol_TableRowBgAlt, ImGuiCol_TableHeaderBg, ImGuiTableBgTarget_CellBg,             &
                                ImGuiTableBgTarget_RowBg0, ImGuiTableBgTarget_RowBg1, ImDrawFlags_StrokeCenterBiased,  &
                                ImGuiTableFlags_Resizable, ImGuiTableFlags_Hideable, ImGuiTableFlags_Reorderable,       &
                                ImGuiTableFlags_Sortable, ImGuiSortDirection_Ascending, ImGuiSortDirection_Descending,  &
                                ImGuiSortDirection_None
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect_filled, ui_dl_add_line_h, ui_splitter_set_current
use figure_ui_render, only : ui_color_u32
use figure_ui_scalar_format, only : ui_data_type_format_string
use figure_ui_scalar_text, only : ui_scan_real32
use figure_ui_table_data

implicit none
private
public :: ui_table_begin_row, ui_table_end_row, ui_table_begin_cell, ui_table_end_cell, ui_table_set_bg_color
public :: ui_table_get_cell_bg_rect, ui_table_set_channel, ui_set_window_clip_rect_before_set_channel
public :: ui_table_push_background_channel, ui_table_pop_background_channel
public :: ui_table_push_column_channel, ui_table_pop_column_channel
public :: ui_table_settings_create, ui_table_settings_find, ui_table_settings_write, ui_table_settings_read_open
public :: ui_table_settings_read_line, ui_table_settings_apply_all, ui_table_settings_clear_all

contains
   ! draw channels

   subroutine ui_set_window_clip_rect_before_set_channel(ctx, w, r)
   !< `SetWindowClipRectBeforeSetChannel(window, clip_rect)`: the window's clip rect, its list's header and the top of
   !< both clip stacks overwritten (no command made: the next channel set compares the header).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window.
   real(c_float),    intent(in)    :: r(4) !< Clip rect.
   integer(int32)                  :: k    !< Side.

   associate(win => ctx%windows(w))
   do k = 1_int32, 4_int32 ! element by element (nvfortran calls its runtime for each 4-element array copy)
      win%clip_rect(k) = r(k)
      win%draw_list%hdr_clip(k) = r(k)
   enddo
   ! the stacks' tops through an explicit-shape dummy: one address (nvfortran reloads an allocatable component's
   ! descriptor after every store into it)
   if (win%n_clip > 0_int32) call put_rect(r, win%clip_stack(1, win%n_clip))
   if (win%draw_list%nclip > 0_int32) call put_rect(r, win%draw_list%clip_stack(1, win%draw_list%nclip))
   endassociate
   endsubroutine ui_set_window_clip_rect_before_set_channel

   pure subroutine put_rect(r, dst)
   !< A rectangle copied into a stack's column.
   real(c_float), intent(in)    :: r(4)   !< Rectangle.
   real(c_float), intent(inout) :: dst(4) !< Column.

   dst(1) = r(1)
   dst(2) = r(2)
   dst(3) = r(3)
   dst(4) = r(4)
   endsubroutine put_rect

   subroutine ui_table_set_channel(ctx, t, channel)
   !< `table->DrawSplitter->SetCurrentChannel(inner_window->DrawList, channel)`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: t       !< Table.
   integer(int32),   intent(in)    :: channel !< Channel (0-based).
   integer(int32)                  :: w       !< Inner window.
   integer(int32)                  :: k       !< Temporary data's level.

   w = ctx%tables(t)%inner_window
   k = ctx%tables(t)%temp
   call ui_splitter_set_current(ctx%tables_temp(k)%draw_splitter, ctx%windows(w)%draw_list, channel)
   endsubroutine ui_table_set_channel

   subroutine ui_table_push_background_channel(ctx)
   !< `TablePushBackgroundChannel()`: the current table's background channel (Bg2) and its clip rect, the window's clip
   !< rect kept.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: t   !< Table.
   integer(int32)                  :: w   !< Window.

   t = ui_current_table(ctx)
   w = ctx%current_window
   ctx%tables(t)%host_backup_inner_clip_rect = ctx%windows(w)%clip_rect
   call ui_set_window_clip_rect_before_set_channel(ctx, w, ctx%tables(t)%bg2_clip_rect_for_draw_cmd)
   call ui_table_set_channel(ctx, t, ctx%tables(t)%bg2_draw_channel_current)
   endsubroutine ui_table_push_background_channel

   subroutine ui_table_pop_background_channel(ctx)
   !< `TablePopBackgroundChannel()`: back to the current column's channel and the kept clip rect.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: t   !< Table.
   integer(int32)                  :: w   !< Window.

   t = ui_current_table(ctx)
   w = ctx%current_window
   call ui_set_window_clip_rect_before_set_channel(ctx, w, ctx%tables(t)%host_backup_inner_clip_rect)
   call ui_table_set_channel(ctx, t, ctx%tables(t)%columns(ctx%tables(t)%current_column)%draw_channel_current)
   endsubroutine ui_table_pop_background_channel

   subroutine ui_table_push_column_channel(ctx, column_n)
   !< `TablePushColumnChannel(column_n)`: a column's channel and clip rect (nothing with NoClip).
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: column_n !< Column (0-based).
   integer(int32)                  :: t        !< Table.

   t = ui_current_table(ctx)
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoClip) /= 0_int32) return
   call ui_set_window_clip_rect_before_set_channel(ctx, ctx%current_window, ctx%tables(t)%columns(column_n)%clip_rect)
   call ui_table_set_channel(ctx, t, ctx%tables(t)%columns(column_n)%draw_channel_current)
   endsubroutine ui_table_push_column_channel

   subroutine ui_table_pop_column_channel(ctx)
   !< `TablePopColumnChannel()`: back to the current column's channel (nothing with NoClip or outside a cell).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: t   !< Table.
   integer(int32)                  :: c   !< Column.

   t = ui_current_table(ctx)
   c = ctx%tables(t)%current_column
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoClip) /= 0_int32 .or. c == -1_int32) return
   call ui_set_window_clip_rect_before_set_channel(ctx, ctx%current_window, ctx%tables(t)%columns(c)%clip_rect)
   call ui_table_set_channel(ctx, t, ctx%tables(t)%columns(c)%draw_channel_current)
   endsubroutine ui_table_pop_column_channel

   ! backgrounds

   pure function ui_table_get_cell_bg_rect(ctx, t, column_n) result(r)
   !< `TableGetCellBgRect(table, column_n)`: the cell's rect at the row's known height, within the work rect.
   type(ui_context), intent(in) :: ctx      !< Context.
   integer(int32),   intent(in) :: t        !< Table.
   integer(int32),   intent(in) :: column_n !< Column (0-based).
   real(c_float)                :: r(4)     !< Rect.

   associate(tb => ctx%tables(t))
   r(1) = im_max(tb%columns(column_n)%min_x, tb%work_rect(1))
   r(3) = im_min(tb%columns(column_n)%max_x, tb%work_rect(3))
   r(2) = tb%row_pos_y1
   r(4) = tb%row_pos_y2
   endassociate
   endfunction ui_table_get_cell_bg_rect

   subroutine ui_table_set_bg_color(ctx, target, color, column_n)
   !< `TableSetBgColor(target, color, column_n)`: a row's background (RowBg0, RowBg1) or a cell's (CellBg, the current
   !< column for -1), drawn when the row ends; ignored below the visible rows.
   type(ui_context),   intent(inout)        :: ctx      !< Context.
   integer(int32),     intent(in)           :: target   !< `ImGuiTableBgTarget`.
   integer(c_int32_t), intent(in)           :: color    !< Colour (IM_COL32_DISABLE: none).
   integer(int32),     intent(in), optional :: column_n !< Column (default -1: the current one).
   integer(int32)                           :: t        !< Table.
   integer(int32)                           :: c        !< Column.
   integer(c_int32_t)                       :: col      !< Colour.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   col = color
   if (col == TABLE_COL32_DISABLE) col = 0_c_int32_t
   c = -1_int32
   if (present(column_n)) c = column_n
   associate(tb => ctx%tables(t))
   select case (target)
   case (ImGuiTableBgTarget_CellBg)
      if (tb%row_pos_y1 > tb%inner_clip_rect(4)) return
      if (c == -1_int32) c = tb%current_column
      if (.not. tb%visible_mask_by_index(c)) return
      if (tb%row_cell_data_current < 0_int32) then
         tb%row_cell_data_current = tb%row_cell_data_current + 1_int32
      elseif (tb%cell_column(tb%row_cell_data_current) /= c) then
         tb%row_cell_data_current = tb%row_cell_data_current + 1_int32
      endif
      tb%cell_bg_color(tb%row_cell_data_current) = col
      tb%cell_column(tb%row_cell_data_current) = c
   case (ImGuiTableBgTarget_RowBg0, ImGuiTableBgTarget_RowBg1)
      if (tb%row_pos_y1 > tb%inner_clip_rect(4)) return
      tb%row_bg_color(merge(1_int32, 0_int32, target == ImGuiTableBgTarget_RowBg1)) = col
   endselect
   endassociate
   endsubroutine ui_table_set_bg_color

   ! rows

   subroutine ui_table_begin_row(ctx, t)
   !< `TableBeginRow(table)`: a new row from the previous one's bottom (the top of the table for the first frozen row).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: t      !< Table.
   integer(int32)                  :: w      !< Inner window.
   real(c_float)                   :: next_y1 !< Row's top.

   w = ctx%tables(t)%inner_window
   associate(tb => ctx%tables(t), win => ctx%windows(w))
   tb%current_row = tb%current_row + 1_int32
   tb%current_column = -1_int32
   tb%row_bg_color = TABLE_COL32_DISABLE
   tb%row_cell_data_current = -1_int32
   tb%is_inside_row = .true.
   next_y1 = tb%row_pos_y2
   if (tb%current_row == 0_int32 .and. tb%freeze_rows_count > 0_int32) then
      win%cursor_pos(2) = tb%outer_rect(2)
      next_y1 = win%cursor_pos(2)
   endif
   tb%row_pos_y1 = next_y1
   tb%row_pos_y2 = next_y1
   tb%row_text_baseline = 0.0_c_float
   tb%row_indent_offset_x = win%indent - tb%host_indent_x
   win%prev_line_text_base_offset = 0.0_c_float
   win%cursor_pos_prev_line = [win%cursor_pos(1), win%cursor_pos(2) + tb%row_cell_padding_y]
   win%prev_line_size = 0.0_c_float
   win%curr_line_size = 0.0_c_float
   win%is_same_line = .false.
   win%is_set_pos = .false.
   win%cursor_max_pos(2) = next_y1
   endassociate
   if (iand(ctx%tables(t)%row_flags, ImGuiTableRowFlags_Headers) /= 0_int32) then
      call ui_table_set_bg_color(ctx, ImGuiTableBgTarget_RowBg0, ui_color_u32(ctx, ImGuiCol_TableHeaderBg))
      if (ctx%tables(t)%current_row == 0_int32) ctx%tables(t)%is_using_headers = .true.
   endif
   endsubroutine ui_table_begin_row

   subroutine ui_table_end_row(ctx, t)
   !< `TableEndRow(table)`: the cell ended, the cursor at the row's bottom, the row's backgrounds and borders drawn
   !< into the background channel (clipped on the CPU), the frozen rows ended.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: t        !< Table.
   integer(int32)                  :: w        !< Inner window.
   integer(int32)                  :: inst     !< Instance.
   integer(int32)                  :: i        !< Cell, column.
   real(c_float)                   :: bg_y1, bg_y2 !< Row's top and bottom.
   real(c_float)                   :: row_rect(4), cell_rect(4) !< Rects.
   real(c_float)                   :: y0       !< Frozen rows' bottom.
   real(c_float)                   :: row_height !< Row's height.
   integer(c_int32_t)              :: bg_col0, bg_col1, top_border_col !< Colours.
   logical                         :: unfreeze_rows_actual, unfreeze_rows_request !< The frozen rows end.
   logical                         :: is_visible, draw_cell_bg_color, draw_strong_bottom_border !< What is drawn.

   w = ctx%current_window
   if (ctx%tables(t)%current_column /= -1_int32) then
      call ui_table_end_cell(ctx, t)
      ctx%tables(t)%current_column = -1_int32
   endif
   ctx%windows(w)%cursor_pos(2) = ctx%tables(t)%row_pos_y2
   bg_y1 = ctx%tables(t)%row_pos_y1
   bg_y2 = ctx%tables(t)%row_pos_y2
   unfreeze_rows_actual = ctx%tables(t)%current_row + 1_int32 == ctx%tables(t)%freeze_rows_count
   unfreeze_rows_request = ctx%tables(t)%current_row + 1_int32 == ctx%tables(t)%freeze_rows_request
   inst = ctx%tables(t)%instance_current
   if (iand(ctx%tables(t)%row_flags, ImGuiTableRowFlags_Headers) /= 0_int32 .and. &
       (ctx%tables(t)%current_row == 0_int32 .or. iand(ctx%tables(t)%last_row_flags, ImGuiTableRowFlags_Headers) /= 0_int32)) &
      ctx%tables(t)%instances(inst)%last_top_headers_row_height = &
         ctx%tables(t)%instances(inst)%last_top_headers_row_height + (bg_y2 - bg_y1)
   is_visible = bg_y2 >= ctx%tables(t)%inner_clip_rect(2) .and. bg_y1 <= ctx%tables(t)%inner_clip_rect(4)
   if (is_visible) then
      associate(tb => ctx%tables(t))
      if (tb%hovered_column_body /= -1_int32 .and. ctx%io%mouse_pos(2) >= bg_y1 .and. ctx%io%mouse_pos(2) < bg_y2 .and. &
          tb%instances(inst)%hovered_row_next < 0_int32) tb%instances(inst)%hovered_row_next = tb%current_row
      bg_col0 = 0_c_int32_t
      bg_col1 = 0_c_int32_t
      if (tb%row_bg_color(0) /= TABLE_COL32_DISABLE) then
         bg_col0 = tb%row_bg_color(0)
      elseif (iand(tb%flags, ImGuiTableFlags_RowBg) /= 0_int32) then
         if (iand(tb%row_bg_color_counter, 1_int32) /= 0_int32) then
            bg_col0 = ui_color_u32(ctx, ImGuiCol_TableRowBgAlt)
         else
            bg_col0 = ui_color_u32(ctx, ImGuiCol_TableRowBg)
         endif
      endif
      if (tb%row_bg_color(1) /= TABLE_COL32_DISABLE) bg_col1 = tb%row_bg_color(1)
      top_border_col = 0_c_int32_t
      if (tb%current_row > 0_int32 .and. iand(tb%flags, ImGuiTableFlags_BordersInnerH) /= 0_int32) then
         if (iand(tb%last_row_flags, ImGuiTableRowFlags_Headers) /= 0_int32) then
            top_border_col = tb%border_color_strong
         else
            top_border_col = tb%border_color_light
         endif
      endif
      draw_cell_bg_color = tb%row_cell_data_current >= 0_int32
      draw_strong_bottom_border = unfreeze_rows_actual
      endassociate
      if (ior(ior(bg_col0, bg_col1), top_border_col) /= 0_c_int32_t .or. draw_strong_bottom_border .or. &
          draw_cell_bg_color) then
         if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoClip) == 0_int32) &
            ctx%windows(w)%draw_list%hdr_clip = ctx%tables(t)%bg0_clip_rect_for_draw_cmd
         call ui_table_set_channel(ctx, t, 0_int32)
      endif
      associate(tb => ctx%tables(t), l => ctx%windows(w)%draw_list)
      if (bg_col0 /= 0_c_int32_t .or. bg_col1 /= 0_c_int32_t) then
         row_rect = [tb%work_rect(1), bg_y1, tb%work_rect(3), bg_y2]
         call rect_clip_with(row_rect, tb%bg_clip_rect)
         if (bg_col0 /= 0_c_int32_t .and. row_rect(2) < row_rect(4)) &
            call ui_dl_add_rect_filled(l, row_rect(1), row_rect(2), row_rect(3), row_rect(4), bg_col0, 0.0_c_float, 0_c_int)
         if (bg_col1 /= 0_c_int32_t .and. row_rect(2) < row_rect(4)) &
            call ui_dl_add_rect_filled(l, row_rect(1), row_rect(2), row_rect(3), row_rect(4), bg_col1, 0.0_c_float, 0_c_int)
      endif
      if (draw_cell_bg_color) then
         do i = 0_int32, tb%row_cell_data_current
            cell_rect = ui_table_get_cell_bg_rect(ctx, t, tb%cell_column(i))
            call rect_clip_with(cell_rect, tb%bg_clip_rect)
            cell_rect(1) = im_max(cell_rect(1), tb%columns(tb%cell_column(i))%clip_rect(1))
            cell_rect(3) = im_min(cell_rect(3), tb%columns(tb%cell_column(i))%max_x)
            if (cell_rect(2) < cell_rect(4)) call ui_dl_add_rect_filled(l, cell_rect(1), cell_rect(2), cell_rect(3), &
                                                                        cell_rect(4), tb%cell_bg_color(i), 0.0_c_float, 0_c_int)
         enddo
      endif
      if (top_border_col /= 0_c_int32_t .and. bg_y1 >= tb%bg_clip_rect(2) .and. bg_y1 < tb%bg_clip_rect(4)) &
         call ui_dl_add_line_h(l, tb%border_x1, tb%border_x2, bg_y1, top_border_col, tb%border_size, &
                               ImDrawFlags_StrokeCenterBiased)
      if (draw_strong_bottom_border .and. bg_y2 >= tb%bg_clip_rect(2) .and. bg_y2 < tb%bg_clip_rect(4)) &
         call ui_dl_add_line_h(l, tb%border_x1, tb%border_x2, bg_y2, tb%border_color_strong, tb%border_size, &
                               ImDrawFlags_StrokeCenterBiased)
      endassociate
   endif
   ! the frozen rows end: the cursor jumps to the scrolled body, the clip rects and channels change
   if (unfreeze_rows_request) then
      associate(tb => ctx%tables(t))
      do i = 0_int32, tb%columns_count - 1_int32
         tb%columns(i)%nav_layer_current = tb%nav_layer
      enddo
      y0 = im_max(tb%row_pos_y2 + 1.0_c_float, tb%inner_clip_rect(2))
      tb%instances(inst)%last_frozen_height = y0 - tb%outer_rect(2)
      endassociate
      if (unfreeze_rows_actual) then
         associate(tb => ctx%tables(t))
         tb%is_unfrozen_rows = .true.
         tb%bg_clip_rect(2) = im_min(y0, tb%inner_clip_rect(4))
         tb%bg2_clip_rect_for_draw_cmd(2) = tb%bg_clip_rect(2)
         tb%bg_clip_rect(4) = tb%inner_clip_rect(4)
         tb%bg2_clip_rect_for_draw_cmd(4) = tb%bg_clip_rect(4)
         tb%bg2_draw_channel_current = tb%bg2_draw_channel_unfrozen
         row_height = tb%row_pos_y2 - tb%row_pos_y1
         tb%row_pos_y2 = tb%work_rect(2) + tb%row_pos_y2 - tb%outer_rect(2)
         ctx%windows(w)%cursor_pos(2) = tb%row_pos_y2
         tb%row_pos_y1 = tb%row_pos_y2 - row_height
         do i = 0_int32, tb%columns_count - 1_int32
            tb%columns(i)%draw_channel_current = tb%columns(i)%draw_channel_unfrozen
            tb%columns(i)%clip_rect(2) = tb%bg2_clip_rect_for_draw_cmd(2)
         enddo
         endassociate
         call ui_set_window_clip_rect_before_set_channel(ctx, w, ctx%tables(t)%columns(0)%clip_rect)
         call ui_table_set_channel(ctx, t, ctx%tables(t)%columns(0)%draw_channel_current)
      endif
   endif
   if (iand(ctx%tables(t)%row_flags, ImGuiTableRowFlags_Headers) == 0_int32) &
      ctx%tables(t)%row_bg_color_counter = ctx%tables(t)%row_bg_color_counter + 1_int32
   ctx%tables(t)%is_inside_row = .false.
   endsubroutine ui_table_end_row

   ! cells

   subroutine ui_table_begin_cell(ctx, t, column_n)
   !< `TableBeginCell(table, column_n)`: the cursor at the cell's start, the window's work rect, item width, skip
   !< state, clip rect and channel the column's.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: t        !< Table.
   integer(int32),   intent(in)    :: column_n !< Column (0-based).
   integer(int32)                  :: w        !< Inner window.
   real(c_float)                   :: start_x  !< Cell's start.

   w = ctx%tables(t)%inner_window
   associate(tb => ctx%tables(t), col => ctx%tables(t)%columns(column_n), win => ctx%windows(w))
   tb%current_column = column_n
   start_x = col%work_min_x
   if (iand(col%flags, ImGuiTableColumnFlags_IndentEnable) /= 0_int32) start_x = start_x + tb%row_indent_offset_x
   win%cursor_pos(1) = start_x
   win%cursor_pos(2) = tb%row_pos_y1 + tb%row_cell_padding_y
   win%cursor_max_pos(1) = win%cursor_pos(1)
   win%columns_offset = start_x - win%pos(1) - win%indent
   win%cursor_pos_prev_line(1) = win%cursor_pos(1)
   win%curr_line_text_base_offset = tb%row_text_baseline
   win%nav_layer_current = col%nav_layer_current
   win%work_rect(2) = win%cursor_pos(2)
   win%work_rect(1) = col%work_min_x
   win%work_rect(3) = col%work_max_x
   win%item_width = col%item_width
   win%skip_items = col%is_skip_items
   if (col%is_skip_items) then
      ctx%last_item_id = 0_int32
      ctx%last_item_status = 0_int32
   endif
   endassociate
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoClip) /= 0_int32) then
      call ui_table_set_channel(ctx, t, 2_int32)
   else
      call ui_set_window_clip_rect_before_set_channel(ctx, w, ctx%tables(t)%columns(column_n)%clip_rect)
      call ui_table_set_channel(ctx, t, ctx%tables(t)%columns(column_n)%draw_channel_current)
   endif
   endsubroutine ui_table_begin_cell

   subroutine ui_table_end_cell(ctx, t)
   !< `TableEndCell(table)`: the cell's content width reported to its column, the row's height and text baseline.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: w   !< Inner window.

   w = ctx%tables(t)%inner_window
   associate(tb => ctx%tables(t), col => ctx%tables(t)%columns(ctx%tables(t)%current_column), win => ctx%windows(w))
   ! ImMax(a, b) (`a >= b ? a : b`) written out: no call a cell
   if (iand(tb%row_flags, ImGuiTableRowFlags_Headers) /= 0_int32) then
      if (.not. col%content_max_x_headers_used >= win%cursor_max_pos(1)) &
         col%content_max_x_headers_used = win%cursor_max_pos(1)
   elseif (tb%is_unfrozen_rows) then
      if (.not. col%content_max_x_unfrozen >= win%cursor_max_pos(1)) col%content_max_x_unfrozen = win%cursor_max_pos(1)
   else
      if (.not. col%content_max_x_frozen >= win%cursor_max_pos(1)) col%content_max_x_frozen = win%cursor_max_pos(1)
   endif
   if (col%is_enabled) then
      if (.not. tb%row_pos_y2 >= win%cursor_max_pos(2) + tb%row_cell_padding_y) &
         tb%row_pos_y2 = win%cursor_max_pos(2) + tb%row_cell_padding_y
   endif
   col%item_width = win%item_width
   if (.not. tb%row_text_baseline >= win%prev_line_text_base_offset) tb%row_text_baseline = win%prev_line_text_base_offset
   endassociate
   endsubroutine ui_table_end_cell

   ! saved settings

   pure function ui_table_settings_find(ctx, id) result(s)
   !< `TableSettingsFindByID(id)`: the entry of a table ID (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Table ID.
   integer(int32)               :: s   !< Entry.

   do s = 1_int32, ctx%n_table_settings
      if (ctx%table_settings(s)%id == id) return
   enddo
   s = 0_int32
   endfunction ui_table_settings_find

   function ui_table_settings_create(ctx, id, columns_count) result(s)
   !< `TableSettingsCreate(id, columns_count)`: the entry of a table ID recycled when its columns fit, else discarded
   !< and a new one appended; initialised (`TableSettingsInit`: no column saved, to be applied).
   type(ui_context), intent(inout) :: ctx           !< Context.
   integer(int32),   intent(in)    :: id            !< Table ID.
   integer(int32),   intent(in)    :: columns_count !< Columns.
   integer(int32)                  :: s             !< Entry.
   type(ui_table_settings), allocatable :: grown(:) !< Entries grown.
   integer(int32)                  :: k             !< Entry.

   s = ui_table_settings_find(ctx, id)
   if (s > 0_int32) then
      if (ctx%table_settings(s)%columns_count_max >= columns_count) then
         call settings_init(ctx%table_settings(s), id, columns_count, &
                            (ctx%table_settings(s)%columns_count_max)) ! a copy: the entry's initialisation sets it
         return
      endif
      ctx%table_settings(s)%id = 0_int32
   endif
   if (.not. allocated(ctx%table_settings)) allocate(ctx%table_settings(4))
   if (ctx%n_table_settings >= size(ctx%table_settings, kind=int32)) then
      allocate(grown(2_int32 * size(ctx%table_settings, kind=int32)))
      do k = 1_int32, ctx%n_table_settings
         call move_settings(ctx%table_settings(k), grown(k))
      enddo
      call move_alloc(grown, ctx%table_settings)
   endif
   ctx%n_table_settings = ctx%n_table_settings + 1_int32
   s = ctx%n_table_settings
   call settings_init(ctx%table_settings(s), id, columns_count, columns_count)
   endfunction ui_table_settings_create

   subroutine settings_init(st, id, columns_count, columns_count_max)
   !< `TableSettingsInit`: an entry cleared, its columns' settings the constructor's.
   type(ui_table_settings), intent(inout) :: st                !< Entry.
   integer(int32),          intent(in)    :: id                !< Table ID.
   integer(int32),          intent(in)    :: columns_count     !< Columns.
   integer(int32),          intent(in)    :: columns_count_max !< Columns it can hold.

   if (allocated(st%col_id)) then
      if (size(st%col_id, kind=int32) < columns_count_max) &
         deallocate(st%width_or_weight, st%col_id, st%col_index, st%display_order, st%sort_order, st%sort_direction, &
                    st%is_enabled, st%is_stretch, st%is_loaded)
   endif
   if (.not. allocated(st%col_id)) &
      allocate(st%width_or_weight(0:columns_count_max - 1_int32), st%col_id(0:columns_count_max - 1_int32), &
               st%col_index(0:columns_count_max - 1_int32), st%display_order(0:columns_count_max - 1_int32), &
               st%sort_order(0:columns_count_max - 1_int32), st%sort_direction(0:columns_count_max - 1_int32), &
               st%is_enabled(0:columns_count_max - 1_int32), st%is_stretch(0:columns_count_max - 1_int32), &
               st%is_loaded(0:columns_count_max - 1_int32))
   st%width_or_weight = 0.0_c_float
   st%col_id = 0_int32
   st%col_index = -1_int32
   st%display_order = -1_int32
   st%sort_order = -1_int32
   st%sort_direction = ImGuiSortDirection_None
   st%is_enabled = -1_int32
   st%is_stretch = .false.
   st%is_loaded = .false.
   st%id = id
   st%save_flags = 0_int32
   st%ref_scale = 0.0_c_float
   st%columns_count = columns_count
   st%columns_count_max = columns_count_max
   st%last_used_date = 0_int32
   st%want_apply = .true.
   endsubroutine settings_init

   subroutine move_settings(a, b)
   !< An entry moved (its arrays moved, not copied).
   type(ui_table_settings), intent(inout) :: a !< From.
   type(ui_table_settings), intent(inout) :: b !< To.

   b%id = a%id
   b%save_flags = a%save_flags
   b%ref_scale = a%ref_scale
   b%columns_count = a%columns_count
   b%columns_count_max = a%columns_count_max
   b%last_used_date = a%last_used_date
   b%want_apply = a%want_apply
   if (allocated(a%col_id)) then
      call move_alloc(a%width_or_weight, b%width_or_weight)
      call move_alloc(a%col_id, b%col_id)
      call move_alloc(a%col_index, b%col_index)
      call move_alloc(a%display_order, b%display_order)
      call move_alloc(a%sort_order, b%sort_order)
      call move_alloc(a%sort_direction, b%sort_direction)
      call move_alloc(a%is_enabled, b%is_enabled)
      call move_alloc(a%is_stretch, b%is_stretch)
      call move_alloc(a%is_loaded, b%is_loaded)
   endif
   endsubroutine move_settings

   subroutine ui_table_settings_clear_all(ctx)
   !< `TableSettingsHandler_ClearAll`: no table bound to an entry, the entries gone.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: t   !< Table.

   do t = 1_int32, ctx%n_tables
      ctx%tables(t)%settings_offset = -1_int32
   enddo
   ctx%n_table_settings = 0_int32
   endsubroutine ui_table_settings_clear_all

   subroutine ui_table_settings_apply_all(ctx)
   !< `TableSettingsHandler_ApplyAll`: every table reloads its settings at its next Begin.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: t   !< Table.

   do t = 1_int32, ctx%n_tables
      ctx%tables(t)%is_settings_request_load = .true.
      ctx%tables(t)%settings_offset = -1_int32
   enddo
   endsubroutine ui_table_settings_apply_all

   function ui_table_settings_read_open(ctx, name) result(s)
   !< `TableSettingsHandler_ReadOpen(name)`: the entry of a `[Table][0x%08X,%d]` section (0: a malformed name, or a
   !< columns count out of 1 to 511).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< The section's name: "0x%08X,%d".
   integer(int32)                  :: s    !< Entry (0: none).
   integer(int64)                  :: id   !< Table ID read.
   integer(int32)                  :: n    !< Columns read.
   integer(int32)                  :: k    !< Comma.
   integer(int32)                  :: ios  !< Read status.

   s = 0_int32
   k = index(name, ',', kind=int32)
   if (len(name) < 4 .or. k < 4_int32) return
   if (name(1:2) /= '0x') return
   read(name(3:k - 1_int32), '(Z16)', iostat=ios) id
   if (ios /= 0_int32) return
   read(name(k + 1_int32:), *, iostat=ios) n
   if (ios /= 0_int32) return
   if (n <= 0_int32 .or. n >= TABLE_MAX_COLUMNS) return
   s = ui_table_settings_create(ctx, int(iand(id, 4294967295_int64) - merge(4294967296_int64, 0_int64, &
                                                                         iand(id, 4294967295_int64) > 2147483647_int64), &
                                         int32), n)
   endfunction ui_table_settings_read_open

   subroutine ui_table_settings_read_line(ctx, s, line)
   !< `TableSettingsHandler_ReadLine(entry, line)`: `RefScale=`, `LastUsed=`, or a column's line (`Column N` and its
   !< `UserID=`, `Width=`, `Weight=`, `Visible=`, `Order=`, `Sort=`, `ID=` fields, in that order, each optional).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: s    !< Entry.
   character(len=*), intent(in)    :: line !< Line (no newline).
   integer(int32)                  :: n    !< Line length.
   integer(int32)                  :: p    !< Position.
   integer(int32)                  :: q    !< Token's end.
   integer(int32)                  :: c    !< Column.
   integer(int32)                  :: v    !< An integer read.
   integer(int32)                  :: ios  !< Read status.
   integer(int64)                  :: h    !< A hexadecimal read.
   real(real32)                    :: f    !< A float read.
   logical                         :: ok   !< Read.

   n = len(line, kind=int32)
   associate(st => ctx%table_settings(s))
   if (n > 9_int32) then
      if (line(1:9) == 'RefScale=') then
         f = 0.0_real32
         call ui_scan_real32(line(10:n), f, ok)
         if (ok) st%ref_scale = f
         return
      endif
   endif
   if (n > 9_int32) then
      if (line(1:9) == 'LastUsed=') then
         read(line(10:n), *, iostat=ios) v
         if (ios == 0_int32) st%last_used_date = v
         return
      endif
   endif
   if (n < 8_int32) return
   if (line(1:7) /= 'Column ') return
   p = 8_int32
   q = token_end(line, p)
   read(line(p:q), *, iostat=ios) c
   if (ios /= 0_int32) return
   if (c < 0_int32 .or. c >= st%columns_count) return
   st%col_index(c) = c
   p = skip_blank(line, q + 1_int32)
   if (starts(line, p, 'UserID=0x')) p = skip_blank(line, token_end(line, p) + 1_int32)
   if (starts(line, p, 'Width=')) then
      q = token_end(line, p)
      read(line(p + 6_int32:q), *, iostat=ios) v
      if (ios == 0_int32) then
         st%width_or_weight(c) = real(v, c_float)
         st%is_stretch(c) = .false.
         st%save_flags = ior(st%save_flags, ImGuiTableFlags_Resizable)
         p = skip_blank(line, q + 1_int32)
      endif
   endif
   if (starts(line, p, 'Weight=')) then
      q = token_end(line, p)
      call ui_scan_real32(line(p + 7_int32:q), f, ok)
      if (ok) then
         st%width_or_weight(c) = f
         st%is_stretch(c) = .true.
         st%save_flags = ior(st%save_flags, ImGuiTableFlags_Resizable)
         p = skip_blank(line, q + 1_int32)
      endif
   endif
   if (starts(line, p, 'Visible=')) then
      q = token_end(line, p)
      read(line(p + 8_int32:q), *, iostat=ios) v
      if (ios == 0_int32) then
         st%is_enabled(c) = signed2(v)
         st%save_flags = ior(st%save_flags, ImGuiTableFlags_Hideable)
         p = skip_blank(line, q + 1_int32)
      endif
   endif
   if (starts(line, p, 'Order=')) then
      q = token_end(line, p)
      read(line(p + 6_int32:q), *, iostat=ios) v
      if (ios == 0_int32) then
         st%display_order(c) = v
         st%save_flags = ior(st%save_flags, ImGuiTableFlags_Reorderable)
         p = skip_blank(line, q + 1_int32)
      endif
   endif
   if (starts(line, p, 'Sort=')) then
      q = token_end(line, p)
      if (q > p + 5_int32) then
         read(line(p + 5_int32:q - 1_int32), *, iostat=ios) v
         if (ios == 0_int32) then
            st%sort_order(c) = v
            st%sort_direction(c) = merge(ImGuiSortDirection_Descending, ImGuiSortDirection_Ascending, line(q:q) == '^')
            st%save_flags = ior(st%save_flags, ImGuiTableFlags_Sortable)
            p = skip_blank(line, q + 1_int32)
         endif
      endif
   endif
   if (starts(line, p, 'ID=0x')) then
      q = token_end(line, p)
      read(line(p + 5_int32:q), '(Z16)', iostat=ios) h
      if (ios == 0_int32) then
         h = iand(h, 4294967295_int64)
         if (h > 2147483647_int64) h = h - 4294967296_int64
         st%col_id(c) = int(h, int32)
      endif
   endif
   endassociate
   endsubroutine ui_table_settings_read_line

   subroutine ui_table_settings_write(ctx, text)
   !< `TableSettingsHandler_WriteAll`: the entries (not discarded) appended to `text` as `[Table]` sections, without
   !< the session date (`LastUsed=`).
   type(ui_context),              intent(in)    :: ctx  !< Context.
   character(len=:), allocatable, intent(inout) :: text !< Ini text.
   character(len=64)                            :: buf  !< A number.
   character(len=16)                            :: hex  !< An ID.
   integer(int32)                               :: s    !< Entry.
   integer(int32)                               :: c    !< Column.
   integer(int32)                               :: n    !< Characters.
   logical                                      :: save_size, save_visible, save_order, save_sort !< Saved fields.

   if (.not. allocated(text)) text = ''
   do s = 1_int32, ctx%n_table_settings
      associate(st => ctx%table_settings(s))
      if (st%id == 0_int32) cycle
      save_size = iand(st%save_flags, ImGuiTableFlags_Resizable) /= 0_int32
      save_visible = iand(st%save_flags, ImGuiTableFlags_Hideable) /= 0_int32
      save_order = iand(st%save_flags, ImGuiTableFlags_Reorderable) /= 0_int32
      save_sort = iand(st%save_flags, ImGuiTableFlags_Sortable) /= 0_int32
      write(hex, '(Z8.8)') iand(int(st%id, int64), 4294967295_int64)
      write(buf, '(I0)') st%columns_count
      text = text // '[Table][0x' // trim(hex) // ',' // trim(buf) // ']' // new_line('a')
      if (st%ref_scale /= 0.0_c_float) then
         call ui_data_type_format_string(buf, n, real(st%ref_scale, real32), '%g')
         text = text // 'RefScale=' // buf(1:n) // new_line('a')
      endif
      do c = 0_int32, st%columns_count - 1_int32
         if (.not. (save_size .or. save_visible .or. save_order .or. (save_sort .and. st%sort_order(c) /= -1_int32))) cycle
         write(buf, '(I0)') c
         text = text // 'Column ' // trim(buf)
         if (c < 10_int32 .and. c >= 0_int32) text = text // ' ' ! %-2d
         if (save_size .and. st%is_stretch(c)) then
            call ui_data_type_format_string(buf, n, real(st%width_or_weight(c), real32), '%.4f')
            text = text // ' Weight=' // buf(1:n)
         endif
         if (save_size .and. .not. st%is_stretch(c)) then
            write(buf, '(I0)') c_int_trunc(st%width_or_weight(c))
            text = text // ' Width=' // trim(buf)
         endif
         if (save_visible) then
            write(buf, '(I0)') st%is_enabled(c)
            text = text // ' Visible=' // trim(buf)
         endif
         if (save_order) then
            write(buf, '(I0)') st%display_order(c)
            text = text // ' Order=' // trim(buf)
         endif
         if (save_sort .and. st%sort_order(c) /= -1_int32) then
            write(buf, '(I0)') st%sort_order(c)
            text = text // ' Sort=' // trim(buf) // merge('v', '^', st%sort_direction(c) == ImGuiSortDirection_Ascending)
         endif
         if (st%col_id(c) /= 0_int32) then
            write(hex, '(Z8.8)') iand(int(st%col_id(c), int64), 4294967295_int64)
            text = text // ' ID=0x' // trim(hex)
         endif
         text = text // new_line('a')
      enddo
      text = text // new_line('a')
      endassociate
   enddo
   endsubroutine ui_table_settings_write

   ! text helpers

   pure function c_int_trunc(v) result(i)
   !< `(int)v`: a float truncated toward zero (clamped to the 32-bit range first: C leaves beyond it undefined).
   real(c_float), intent(in) :: v !< Value.
   integer(int32)            :: i !< Truncated.

   i = int(max(min(v, 2147483520.0_c_float), -2147483648.0_c_float), int32)
   endfunction c_int_trunc

   pure function signed2(v) result(r)
   !< A value stored into a 2-bit signed bit field (`ImS8 IsEnabled : 2`): its low 2 bits, two's complement.
   integer(int32), intent(in) :: v !< Value.
   integer(int32)             :: r !< Stored value (-2 to 1).

   r = iand(v, 3_int32)
   if (r > 1_int32) r = r - 4_int32
   endfunction signed2

   pure function token_end(line, p) result(q)
   !< The last character of the token starting at `p` (up to a blank or the line's end).
   character(len=*), intent(in) :: line !< Line.
   integer(int32),   intent(in) :: p    !< Token's start.
   integer(int32)               :: q    !< Token's end.

   q = p
   do while (q < len(line, kind=int32))
      if (line(q + 1_int32:q + 1_int32) == ' ' .or. line(q + 1_int32:q + 1_int32) == char(9)) exit
      q = q + 1_int32
   enddo
   endfunction token_end

   pure function skip_blank(line, p) result(q)
   !< `ImStrSkipBlank`: the first character from `p` that is not a blank.
   character(len=*), intent(in) :: line !< Line.
   integer(int32),   intent(in) :: p    !< Start.
   integer(int32)               :: q    !< First non-blank (past the end: `len + 1`).

   q = p
   do while (q <= len(line, kind=int32))
      if (line(q:q) /= ' ' .and. line(q:q) /= char(9)) exit
      q = q + 1_int32
   enddo
   endfunction skip_blank

   pure function starts(line, p, key) result(yes)
   !< The line holds `key` at `p`.
   character(len=*), intent(in) :: line !< Line.
   integer(int32),   intent(in) :: p    !< Position.
   character(len=*), intent(in) :: key  !< Key.
   logical                      :: yes  !< Found.

   yes = .false.
   if (p < 1_int32 .or. p + len(key, kind=int32) - 1_int32 > len(line, kind=int32)) return
   yes = line(p:p + len(key, kind=int32) - 1_int32) == key
   endfunction starts
endmodule figure_ui_table_core
