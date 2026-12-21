!< figure_ui_table, the core's tables: BeginTable/EndTable, columns, layout, sizing, resizing, reordering, sorting, freezing.
module figure_ui_table
!< figure_ui_table, the core's tables: BeginTable/EndTable, columns, layout, sizing, resizing, reordering, sorting, freezing.
!<
!< szaghi/figure#15 P21, Implementation B of the core, over figure_ui_context, figure_ui_window and figure_ui_table_core:
!< Dear ImGui 1.93's tables (imgui_tables.cpp), with FIGURE's patch for #11 (ocornut/imgui#8718,
!< `native/patches/imgui-0001-stretch-weight-zero-sum.patch`: a stretched column's first weight under
!< `SizingStretchProp` is 1 when the stretched columns' auto widths sum to 0, where Dear ImGui divides by that sum),
!< which is what `lib/libfigure_native.a` holds. The arithmetic is Dear ImGui's in `real(c_float)` and in the same order
!< (`ImTrunc`, `ImCeil`, the stretched widths' `+ 0.01f`, the remainder given right to left), so that the columns'
!< positions, widths and clip rects, the rows' heights, the cursor and the draw lists equal Dear ImGui's bit for bit.
!<
!< - Tables: `ui_begin_table(ctx, str_id, columns_count, flags, outer_size_x, outer_size_y, inner_width)`
!<   (`BeginTable`, `BeginTableEx`: the flags fixed as `TableFixFlags`, a scrolling table's inner child window, the
!<   instances of a table begun twice in a frame, the settings loaded) and `ui_end_table` (`EndTable`: the height
!<   finalised, the borders drawn, the draw channels merged as `TableMergeDrawChannels` arranges them, the column being
!<   resized given its new width, the host's layout, the settings saved).
!< - Columns: `ui_table_setup_column` (`TableSetupColumn`, its reconcile path when a column's ID or the columns' count
!<   change between frames), `ui_table_setup_scroll_freeze`, `ui_table_get_column_count`, `ui_table_get_column_name`,
!<   `ui_table_get_column_flags`, `ui_table_set_column_enabled`, `ui_table_get_hovered_column`,
!<   `ui_table_get_hovered_row`, `ui_table_get_row_index`, `ui_table_get_column_index`, `ui_table_set_column_width`,
!<   `ui_table_set_bg_color` (figure_ui_table_core's).
!< - Rows and cells: `ui_table_next_row` (`TableNextRow`, the layout on the first row: `TableUpdateLayout` with the
!<   sizing policies `SizingFixedFit`, `SizingFixedSame`, `SizingStretchProp`, `SizingStretchSame`, auto-fit, minimum
!<   and maximum widths, hidden columns, the hovered column, the resize borders' hit testing), `ui_table_next_column`,
!<   `ui_table_set_column_index`.
!< - Headers: `ui_table_headers_row` (`TableHeadersRow`), `ui_table_header` (`TableHeader`: highlight, the sort arrow
!<   and order, a click sorting, a drag reordering, the label clipped with an ellipsis), `ui_table_get_header_row_height`.
!< - Interaction: a border dragged resizes a column (`TableUpdateBorders`, `TableSetColumnWidth` with Dear ImGui's
!<   rules for fixed and stretched neighbours), double-clicked auto-fits it (`TableSetColumnWidthAutoSingle`); a header
!<   dragged reorders the columns (`TableQueueSetColumnDisplayOrder`, frozen columns and `NoReorder` respected); a
!<   header clicked sorts (`TableSetColumnSortDirection`, single, multi with Shift, tristate); hidden columns
!<   (`TableSetColumnEnabled` from the program); rows and columns frozen in a scrolling table.
!< - Sorting: `ui_table_get_sort_specs` (`TableGetSortSpecs`: the table's handle, its specs in `spec_column`,
!<   `spec_direction`, `spec_order`, `spec_user_id` for `specs_count` keys, `specs_dirty` to be cleared by the program).
!< - Settings: the tables' saved state (`TableSaveSettings`, `TableLoadSettings`, `TableLoadSettingsForColumns`,
!<   `TableFixDisplayOrder`, `TableResetSettings`) in figure_ui_table_core's entries.
!< - The context menu: `ui_table_open_context_menu` (`TableOpenContextMenu`, a right click on a header or past the
!<   last column) and its popup (`TableBeginContextMenuPopup`, `TableDrawDefaultContextMenu`: the sizing items, the
!<   "Reset" menu, the columns' visibility items with their drag to reorder, `MenuItemForColumnReorder`), drawn with
!<   figure_ui_menu's menu items (P22's `MenuItem`, `BeginMenu`).
!<
!< Not modelled (FIGURE does not reach them): angled headers (`TableAngledHeadersRow`), the keyboard navigation's
!< parts (P23: the navigation layer of frozen rows is kept, `NavUpdateCurrentWindowIsScrollPushableX` is not), drag
!< and drop, the box selection's unclip rect (P21's multi-selection), logging, the error recovery's EndTable of a table
!< left open, the garbage collection of idle tables.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiTableFlags_Resizable, ImGuiTableFlags_Reorderable, ImGuiTableFlags_Hideable,      &
                                ImGuiTableFlags_Sortable, ImGuiTableFlags_NoSavedSettings,                            &
                                ImGuiTableFlags_ContextMenuInBody, ImGuiTableFlags_BordersInnerH,                     &
                                ImGuiTableFlags_BordersOuterH, ImGuiTableFlags_BordersInnerV,                         &
                                ImGuiTableFlags_BordersOuterV, ImGuiTableFlags_BordersOuter, ImGuiTableFlags_Borders, &
                                ImGuiTableFlags_NoBordersInBody, ImGuiTableFlags_NoBordersInBodyUntilResize,          &
                                ImGuiTableFlags_SizingFixedFit, ImGuiTableFlags_SizingFixedSame,                      &
                                ImGuiTableFlags_SizingStretchProp, ImGuiTableFlags_SizingStretchSame,                 &
                                ImGuiTableFlags_NoHostExtendX, ImGuiTableFlags_NoHostExtendY,                         &
                                ImGuiTableFlags_NoKeepColumnsVisible, ImGuiTableFlags_PreciseWidths,                  &
                                ImGuiTableFlags_NoClip, ImGuiTableFlags_PadOuterX, ImGuiTableFlags_NoPadOuterX,       &
                                ImGuiTableFlags_NoPadInnerX, ImGuiTableFlags_ScrollX, ImGuiTableFlags_ScrollY,        &
                                ImGuiTableFlags_SortMulti, ImGuiTableFlags_SortTristate,                              &
                                ImGuiTableFlags_HighlightHoveredColumn, ImGuiTableFlags_SizingMask_
use figure_cimgui_enums, only : ImGuiTableColumnFlags_None, ImGuiTableColumnFlags_Disabled,                            &
                                ImGuiTableColumnFlags_DefaultHide, ImGuiTableColumnFlags_DefaultSort,                 &
                                ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_WidthFixed,                 &
                                ImGuiTableColumnFlags_NoResize, ImGuiTableColumnFlags_NoReorder,                      &
                                ImGuiTableColumnFlags_NoHide, ImGuiTableColumnFlags_NoClip,                           &
                                ImGuiTableColumnFlags_NoSort, ImGuiTableColumnFlags_NoSortAscending,                  &
                                ImGuiTableColumnFlags_NoSortDescending, ImGuiTableColumnFlags_NoHeaderLabel,          &
                                ImGuiTableColumnFlags_NoHeaderWidth, ImGuiTableColumnFlags_PreferSortAscending,       &
                                ImGuiTableColumnFlags_PreferSortDescending, ImGuiTableColumnFlags_IndentEnable,       &
                                ImGuiTableColumnFlags_IndentDisable, ImGuiTableColumnFlags_AngledHeader,              &
                                ImGuiTableColumnFlags_IsEnabled, ImGuiTableColumnFlags_IsVisible,                     &
                                ImGuiTableColumnFlags_IsSorted, ImGuiTableColumnFlags_IsHovered,                      &
                                ImGuiTableColumnFlags_WidthMask_, ImGuiTableColumnFlags_IndentMask_,                  &
                                ImGuiTableColumnFlags_StatusMask_, ImGuiTableColumnFlags_NoDirectResize_,             &
                                ImGuiTableRowFlags_Headers, ImGuiTableBgTarget_CellBg, ImGuiSortDirection_None,       &
                                ImGuiSortDirection_Ascending, ImGuiSortDirection_Descending
use figure_cimgui_enums, only : ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings,                   &
                                ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoTitleBar,                    &
                                ImGuiCol_TableBorderStrong, ImGuiCol_TableBorderLight, ImGuiCol_TableHeaderBg,       &
                                ImGuiCol_Header, ImGuiCol_HeaderHovered, ImGuiCol_HeaderActive, ImGuiCol_Text,       &
                                ImGuiCol_SeparatorActive, ImGuiCol_SeparatorHovered, ImGuiMouseCursor_ResizeEW,      &
                                ImGuiItemFlags_NoNav, ImGuiButtonFlags_AllowOverlap, ImGuiDir_Up, ImGuiDir_Down,      &
                                ImGuiHoveredFlags_AllowWhenBlockedByPopup, ImGuiPopupFlags_None,                     &
                                ImGuiSelectableFlags_Highlight, ImGuiItemFlags_AutoClosePopups
use figure_cimgui_core_enums, only : ImGuiButtonFlags_FlattenChildren, ImGuiButtonFlags_PressedOnClick,               &
                                     ImGuiButtonFlags_PressedOnDoubleClick, ImGuiButtonFlags_NoNavFocus
use figure_render, only : RENDER_DRAW
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_push_clip_rect, ui_dl_pop_clip_rect, ui_dl_add_rect, ui_dl_add_line_v,            &
                               ui_dl_add_line_h, ui_splitter_clear, ui_splitter_split, ui_splitter_merge,             &
                               ui_splitter_reorder
use figure_ui_hash, only : ui_hash_str, ui_hash_int
use figure_ui_idstack, only : ids_push_override, ids_pop
use figure_ui_layout, only : ui_set_scroll_from_pos_x
use figure_ui_popup, only : ui_open_popup_ex, ui_begin_popup_ex, ui_end_popup
use figure_ui_render, only : ui_color_u32, ui_render_nav_cursor, ui_render_text, ui_render_arrow,                     &
                             ui_render_text_ellipsis, ui_render_check_mark, UI_NAV_CURSOR_COMPACT
use figure_ui_stack, only : ui_push_style_color, ui_pop_style_color
use figure_ui_table_core
use figure_ui_table_data
use figure_ui_menu, only : ui_menu_item, ui_begin_menu, ui_end_menu
use figure_ui_widgets, only : ui_separator
use figure_ui_widgets_basic, only : ui_selectable, UI_SELECTABLE_SELECT_ON_RELEASE, UI_SELECTABLE_SPAN_AVAIL_WIDTH
use figure_ui_window, only : ui_begin_child_ex, ui_end_child, ui_set_next_window_content_size, ui_set_next_window_scroll, &
                             ui_menu_columns_decl, ui_set_item_tooltip

implicit none
private
public :: ui_begin_table, ui_end_table, ui_table_setup_column, ui_table_setup_scroll_freeze
public :: ui_table_next_row, ui_table_next_column, ui_table_set_column_index
public :: ui_table_headers_row, ui_table_header, ui_table_get_header_row_height
public :: ui_table_get_column_count, ui_table_get_column_name, ui_table_get_column_flags, ui_table_set_column_enabled
public :: ui_table_get_hovered_column, ui_table_get_hovered_row, ui_table_get_row_index, ui_table_get_column_index
public :: ui_table_set_column_width, ui_table_get_sort_specs, ui_table_open_context_menu, ui_table_find_by_id
public :: ui_table_set_bg_color
public :: ui_table_update_layout

integer(int32), parameter :: TABLE_DRAW_CHANNEL_BG0 = 0_int32        !< TABLE_DRAW_CHANNEL_BG0.
integer(int32), parameter :: TABLE_DRAW_CHANNEL_BG2_FROZEN = 1_int32 !< TABLE_DRAW_CHANNEL_BG2_FROZEN.
integer(int32), parameter :: TABLE_DRAW_CHANNEL_NOCLIP = 2_int32     !< TABLE_DRAW_CHANNEL_NOCLIP.
real(c_float),  parameter :: TABLE_BORDER_SIZE = 1.0_c_float         !< TABLE_BORDER_SIZE.
real(c_float),  parameter :: TABLE_RESIZE_SEPARATOR_HALF_THICKNESS = 4.0_c_float !< ... [pixels].
real(c_float),  parameter :: TABLE_RESIZE_SEPARATOR_FEEDBACK_TIMER = 0.06_c_float !< ... [s].
real(c_float),  parameter :: WINDOW_HARD_MIN_SIZE = 4.0_c_float      !< IMGUI_WINDOW_HARD_MIN_SIZE.
real(c_float),  parameter :: FLT_MIN = tiny(1.0_c_float)             !< FLT_MIN.
real(c_float),  parameter :: ARROW_SCALE = 0.65_c_float              !< TableHeader's sort arrow's scale.
integer(int32), parameter :: TABLES_FIRST = 4_int32                  !< Tables of the first allocation.

contains
   ! helpers

   pure function wrap_id(v) result(id)
   !< An `ImGuiID` sum wrapped to 32 bits (unsigned arithmetic, two's complement bits).
   integer(int64), intent(in) :: v  !< Sum.
   integer(int32)             :: id !< Its low 32 bits.

   id = int(iand(v, 4294967295_int64) - merge(4294967296_int64, 0_int64, iand(v, 4294967295_int64) > 2147483647_int64), &
            int32)
   endfunction wrap_id

   pure function table_get_column_resize_id(tb, column_n, instance_no) result(id)
   !< `TableGetColumnResizeID(table, column_n, instance_no)`: the instance's ID + 1 + the column.
   type(ui_table), intent(in) :: tb          !< Table.
   integer(int32), intent(in) :: column_n    !< Column.
   integer(int32), intent(in) :: instance_no !< Instance.
   integer(int32)             :: id          !< ID.

   id = wrap_id(int(tb%instances(instance_no)%table_instance_id, int64) + 1_int64 + int(column_n, int64))
   endfunction table_get_column_resize_id

   pure function table_fix_flags(ctx, flags_in, outer_window) result(flags)
   !< `TableFixFlags(flags, outer_window)`.
   type(ui_context), intent(in) :: ctx          !< Context.
   integer(int32),   intent(in) :: flags_in     !< Flags given.
   integer(int32),   intent(in) :: outer_window !< Outer window.
   integer(int32)               :: flags        !< Flags fixed.

   flags = flags_in
   if (iand(flags, ImGuiTableFlags_SizingMask_) == 0_int32) then
      if (iand(flags, ImGuiTableFlags_ScrollX) /= 0_int32 .or. &
          iand(ctx%windows(outer_window)%flags, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32) then
         flags = ior(flags, ImGuiTableFlags_SizingFixedFit)
      else
         flags = ior(flags, ImGuiTableFlags_SizingStretchSame)
      endif
   endif
   if (iand(flags, ImGuiTableFlags_SizingMask_) == ImGuiTableFlags_SizingFixedSame) &
      flags = ior(flags, ImGuiTableFlags_NoKeepColumnsVisible)
   if (iand(flags, ImGuiTableFlags_Resizable) /= 0_int32) flags = ior(flags, ImGuiTableFlags_BordersInnerV)
   if (iand(flags, ior(ImGuiTableFlags_ScrollX, ImGuiTableFlags_ScrollY)) /= 0_int32) &
      flags = iand(flags, not(ior(ImGuiTableFlags_NoHostExtendX, ImGuiTableFlags_NoHostExtendY)))
   if (iand(flags, ImGuiTableFlags_NoBordersInBodyUntilResize) /= 0_int32) &
      flags = iand(flags, not(ImGuiTableFlags_NoBordersInBody))
   if (iand(flags, ior(ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_Hideable), &
                       ior(ImGuiTableFlags_Reorderable, ImGuiTableFlags_Sortable))) == 0_int32) &
      flags = ior(flags, ImGuiTableFlags_NoSavedSettings)
   if (iand(ctx%windows(ctx%windows(outer_window)%root)%flags, ImGuiWindowFlags_NoSavedSettings) /= 0_int32) &
      flags = ior(flags, ImGuiTableFlags_NoSavedSettings)
   endfunction table_fix_flags

   pure function ui_table_find_by_id(ctx, id) result(t)
   !< `TableFindByID(id)`: the table of an ID (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Table ID.
   integer(int32)               :: t   !< Table (handle).

   do t = 1_int32, ctx%n_tables
      if (ctx%tables(t)%id == id .and. allocated(ctx%tables(t)%instances)) return
   enddo
   t = 0_int32
   endfunction ui_table_find_by_id

   function table_get_or_add(ctx, id) result(t)
   !< `g.Tables.GetOrAddByKey(id)`: the table of an ID, created (constructed) if new.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: id   !< Table ID.
   integer(int32)                  :: t    !< Table (handle).
   type(ui_table), allocatable     :: grown(:) !< Tables grown.
   type(ui_table), save            :: fresh    !< A table as its defaults make it (never written).

   t = ui_table_find_by_id(ctx, id)
   if (t > 0_int32) return
   if (.not. allocated(ctx%tables)) allocate(ctx%tables(TABLES_FIRST))
   if (ctx%n_tables >= size(ctx%tables, kind=int32)) then
      allocate(grown(2_int32 * size(ctx%tables, kind=int32)))
      grown(1:ctx%n_tables) = ctx%tables(1:ctx%n_tables)
      if (allocated(ctx%tables)) deallocate(ctx%tables) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(grown, ctx%tables)
   endif
   ctx%n_tables = ctx%n_tables + 1_int32
   t = ctx%n_tables
   ctx%tables(t) = fresh ! not ui_table(): nvfortran resets only the first element of an array component with a scalar
                         ! default (row_bg_color), and ifx stops on a 0-based one with an array default (#21)
   ctx%tables(t)%id = id
   allocate(ctx%tables(t)%instances(0:3))
   ctx%tables(t)%instances(0) = ui_table_instance(hovered_row_last=0_int32, hovered_row_next=0_int32) ! memset 0
   allocate(character(len=256) :: ctx%tables(t)%names)
   endfunction table_get_or_add

   subroutine table_get_temp(ctx, t)
   !< The temporary data of the next nesting level (`g.TablesTempData`, grown as tables nest), bound to the table.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   type(ui_table_temp), allocatable :: grown(:) !< Levels grown.
   integer(int32)                  :: k   !< Level.

   if (.not. allocated(ctx%tables_temp)) allocate(ctx%tables_temp(4))
   ctx%tables_temp_stacked = ctx%tables_temp_stacked + 1_int32
   if (ctx%tables_temp_stacked > size(ctx%tables_temp, kind=int32)) then
      allocate(grown(2_int32 * size(ctx%tables_temp, kind=int32)))
      do k = 1_int32, size(ctx%tables_temp, kind=int32)
         grown(k) = ctx%tables_temp(k)
      enddo
      if (allocated(ctx%tables_temp)) deallocate(ctx%tables_temp) ! nvfortran's move_alloc leaks its elements' parts (#21)
      call move_alloc(grown, ctx%tables_temp)
   endif
   k = ctx%tables_temp_stacked
   ctx%tables(t)%temp = k
   ctx%tables_temp(k)%table_index = t
   ctx%tables_temp(k)%n_reconcile = 0_int32
   call ui_splitter_clear(ctx%tables_temp(k)%draw_splitter)
   endsubroutine table_get_temp

   ! begin, end

   function ui_begin_table(ctx, str_id, columns_count, flags, outer_size_x, outer_size_y, inner_width) result(visible)
   !< `BeginTable(str_id, columns_count, flags, outer_size, inner_width)`: true when the table is to be filled (then
   !< `ui_end_table`).
   type(ui_context), intent(inout)        :: ctx           !< Context.
   character(len=*), intent(in)           :: str_id        !< Table's ID label.
   integer(int32),   intent(in)           :: columns_count !< Columns (1 to 511).
   integer(int32),   intent(in), optional :: flags         !< `ImGuiTableFlags` (default 0).
   real(c_float),    intent(in), optional :: outer_size_x  !< Outer width (default 0: the width available).
   real(c_float),    intent(in), optional :: outer_size_y  !< Outer height (default 0: the rows'; scrolling: available).
   real(c_float),    intent(in), optional :: inner_width   !< Inner width with ScrollX (default 0).
   logical                                :: visible       !< Begun.
   integer(int32)                         :: f             !< Flags.
   real(c_float)                          :: os(2)         !< Outer size.
   real(c_float)                          :: iw            !< Inner width.

   f = 0_int32
   if (present(flags)) f = flags
   os = 0.0_c_float
   if (present(outer_size_x)) os(1) = outer_size_x
   if (present(outer_size_y)) os(2) = outer_size_y
   iw = 0.0_c_float
   if (present(inner_width)) iw = inner_width
   visible = ui_begin_table_ex(ctx, str_id, ui_get_id(ctx, str_id), columns_count, f, os, iw)
   endfunction ui_begin_table

   function ui_begin_table_ex(ctx, name, id, columns_count, flags_in, outer_size, inner_width) result(visible)
   !< `BeginTableEx(name, id, columns_count, flags, outer_size, inner_width)`.
   type(ui_context), intent(inout) :: ctx           !< Context.
   character(len=*), intent(in)    :: name          !< Name (the inner child window's).
   integer(int32),   intent(in)    :: id            !< Table ID.
   integer(int32),   intent(in)    :: columns_count !< Columns.
   integer(int32),   intent(in)    :: flags_in      !< `ImGuiTableFlags`.
   real(c_float),    intent(in)    :: outer_size(2) !< Outer size.
   real(c_float),    intent(in)    :: inner_width   !< Inner width.
   logical                         :: visible       !< Begun.
   integer(int32)                  :: outer, inner  !< Windows.
   integer(int32)                  :: t, k          !< Table, temporary data's level.
   integer(int32)                  :: flags         !< Flags.
   integer(int32)                  :: previous_frame_active, instance_no, previous_flags !< Previous state.
   integer(int32)                  :: instance_id   !< Instance's ID.
   integer(int32)                  :: n             !< Column.
   integer(int32)                  :: old_columns_count !< Columns of the previous frame.
   real(c_float)                   :: avail(2)      !< Space available.
   real(c_float)                   :: actual(2)     !< Outer size.
   real(c_float)                   :: outer_rect(4) !< Outer rect.
   real(c_float)                   :: ocs(2)        !< Override content size.
   real(c_float)                   :: border_size   !< Border size.
   real(c_float)                   :: inner_spacing_for_border, inner_spacing_explicit, inner_padding_explicit !< Paddings.
   real(c_float)                   :: outer_padding_for_border, outer_padding_explicit !< Outer paddings.
   real(c_float)                   :: width_auto    !< A column's auto width kept.
   logical                         :: use_child_window, measuring, pad_outer_x, pad_inner_x, ok !< Conditions.
   type(ui_table_instance), allocatable :: grown(:) !< Instances grown.

   visible = .false.
   outer = ui_write_window(ctx)
   if (ctx%windows(outer)%skip_items) return
   use_child_window = iand(flags_in, ior(ImGuiTableFlags_ScrollX, ImGuiTableFlags_ScrollY)) /= 0_int32
   avail = ui_get_content_region_avail(ctx)
   actual = ui_calc_item_size(ctx, outer_size(1), outer_size(2), im_max(avail(1), WINDOW_HARD_MIN_SIZE), &
                              merge(im_max(avail(2), WINDOW_HARD_MIN_SIZE), 0.0_c_float, use_child_window))
   actual = im_trunc(actual)
   outer_rect = [ctx%windows(outer)%cursor_pos(1), ctx%windows(outer)%cursor_pos(2), &
                 ctx%windows(outer)%cursor_pos(1) + actual(1), ctx%windows(outer)%cursor_pos(2) + actual(2)]
   measuring = ctx%windows(outer)%auto_fit_frames_x > 0_int32 .or. ctx%windows(outer)%auto_fit_frames_y > 0_int32
   if (use_child_window .and. ui_is_clipped_ex(ctx, outer_rect, 0_int32) .and. .not. measuring) then
      call ui_item_size(ctx, outer_rect(3) - outer_rect(1), outer_rect(4) - outer_rect(2))
      ok = ui_item_add(ctx, outer_rect, id)
      ctx%nw_has = 0_int32
      return
   endif
   ! storage, temporary data
   t = table_get_or_add(ctx, id)
   call table_get_temp(ctx, t)
   k = ctx%tables(t)%temp
   ctx%tables(t)%is_default_sizing_policy = iand(flags_in, ImGuiTableFlags_SizingMask_) == 0_int32
   flags = table_fix_flags(ctx, flags_in, outer)
   ! initialise
   previous_frame_active = ctx%tables(t)%last_frame_active
   if (previous_frame_active /= ctx%frame_count) then
      instance_no = 0_int32
   else
      instance_no = ctx%tables(t)%instance_current + 1_int32
   endif
   previous_flags = ctx%tables(t)%flags
   associate(tb => ctx%tables(t))
   tb%id = id
   tb%flags = flags
   tb%last_frame_active = ctx%frame_count
   tb%outer_window = outer
   tb%inner_window = outer
   tb%columns_count = columns_count
   tb%is_layout_locked = .false.
   tb%inner_width = inner_width
   tb%nav_layer = ctx%windows(outer)%nav_layer_current
   tb%is_new_table = previous_frame_active == -1_int32
   ctx%tables_temp(k)%user_outer_size = outer_size
   tb%instance_current = instance_no
   if (instance_no > 0_int32) then
      if (tb%n_instances_extra < instance_no) then
         if (ubound(tb%instances, 1) < instance_no) then
            allocate(grown(0:2_int32 * ubound(tb%instances, 1) + 1_int32))
            grown(0:ubound(tb%instances, 1)) = tb%instances
            call move_alloc(grown, tb%instances)
         endif
         tb%n_instances_extra = tb%n_instances_extra + 1_int32
         tb%instances(tb%n_instances_extra) = ui_table_instance()
      endif
      instance_id = ui_hash_int(instance_no, ui_hash_str('##Instances', id))
   else
      instance_id = id
   endif
   tb%instances(instance_no)%table_instance_id = instance_id
   endassociate
   ! the inner window: a child window when scrolling
   if (use_child_window) then
      ocs = [FLT_MAX, FLT_MAX]
      if (iand(flags, ImGuiTableFlags_ScrollX) /= 0_int32 .and. iand(flags, ImGuiTableFlags_ScrollY) == 0_int32) &
         ocs(2) = FLT_MIN
      if (iand(flags, ImGuiTableFlags_ScrollX) /= 0_int32 .and. inner_width > 0.0_c_float) ocs(1) = inner_width
      if (ocs(1) /= FLT_MAX .or. ocs(2) /= FLT_MAX) &
         call ui_set_next_window_content_size(ctx, merge(ocs(1), 0.0_c_float, ocs(1) /= FLT_MAX), &
                                              merge(ocs(2), 0.0_c_float, ocs(2) /= FLT_MAX))
      if (iand(previous_flags, ior(ImGuiTableFlags_ScrollX, ImGuiTableFlags_ScrollY)) == 0_int32) then
         if (iand(ctx%nw_has, UI_NWD_HAS_SCROLL) == 0_int32) call ui_set_next_window_scroll(ctx, 0.0_c_float, 0.0_c_float)
      endif
      ok = ui_begin_child_ex(ctx, name, .true., instance_id, outer_rect(3) - outer_rect(1), outer_rect(4) - outer_rect(2), &
                             0_int32, merge(ImGuiWindowFlags_HorizontalScrollbar, 0_int32, &
                                            iand(flags, ImGuiTableFlags_ScrollX) /= 0_int32))
      inner = ctx%current_window
      associate(tb => ctx%tables(t), win => ctx%windows(inner))
      tb%inner_window = inner
      tb%work_rect = win%work_rect
      tb%outer_rect = ui_window_rect(win)
      tb%inner_rect = win%inner_rect
      if (win%skip_items .and. measuring) win%skip_items = .false.
      if (instance_no == 0_int32) then
         tb%has_scrollbar_y_prev = tb%has_scrollbar_y_curr
         tb%has_scrollbar_y_curr = .false.
      endif
      tb%has_scrollbar_y_curr = tb%has_scrollbar_y_curr .or. win%scrollbar_y
      endassociate
   else
      inner = outer
      associate(tb => ctx%tables(t))
      tb%work_rect = outer_rect
      tb%outer_rect = outer_rect
      tb%inner_rect = outer_rect
      tb%has_scrollbar_y_prev = .false.
      tb%has_scrollbar_y_curr = .false.
      endassociate
      ctx%windows(inner)%tree_depth = ctx%windows(inner)%tree_depth + 1_int32
   endif
   ! a standard ID for both
   call ids_push_override(ctx%windows(inner)%ids, id)
   if (instance_no > 0_int32) call ids_push_override(ctx%windows(inner)%ids, instance_id)
   ! the host's data kept
   associate(tb => ctx%tables(t), td => ctx%tables_temp(k), iwin => ctx%windows(inner), owin => ctx%windows(outer), &
             st => ctx%style)
   tb%host_indent_x = iwin%indent
   tb%host_clip_rect = iwin%clip_rect
   tb%host_skip_items = iwin%skip_items
   td%window_id = iwin%id
   td%host_backup_work_rect = iwin%work_rect
   td%host_backup_parent_work_rect = iwin%parent_work_rect
   td%host_backup_columns_offset = owin%columns_offset
   td%host_backup_prev_line_size = iwin%prev_line_size
   td%host_backup_curr_line_size = iwin%curr_line_size
   td%host_backup_cursor_max_pos = iwin%cursor_max_pos
   td%host_backup_item_width = owin%item_width
   td%host_backup_item_width_stack_size = owin%n_item_width
   iwin%prev_line_size = 0.0_c_float
   iwin%curr_line_size = 0.0_c_float
   ! borders, padding, spacing
   tb%border_size = TABLE_BORDER_SIZE
   border_size = tb%border_size
   td%border_outer_sizes = 0.0_c_float
   if (iand(flags, ImGuiTableFlags_BordersOuterV) /= 0_int32) td%border_outer_sizes(1) = border_size
   if (iand(flags, ImGuiTableFlags_BordersOuterH) /= 0_int32) td%border_outer_sizes(2) = border_size
   if (iand(flags, ImGuiTableFlags_BordersOuterV) /= 0_int32 .and. (inner == outer .or. iwin%deco_outer_x2 == 0.0_c_float)) &
      td%border_outer_sizes(3) = border_size
   if (iand(flags, ImGuiTableFlags_BordersOuterH) /= 0_int32 .and. (inner == outer .or. iwin%deco_outer_y2 == 0.0_c_float)) &
      td%border_outer_sizes(4) = border_size
   if (inner /= outer) call shrink_clamp(tb%host_clip_rect, td%border_outer_sizes)
   if (iand(flags, ImGuiTableFlags_NoPadOuterX) /= 0_int32) then
      pad_outer_x = .false.
   elseif (iand(flags, ImGuiTableFlags_PadOuterX) /= 0_int32) then
      pad_outer_x = .true.
   else
      pad_outer_x = iand(flags, ImGuiTableFlags_BordersOuterV) /= 0_int32
   endif
   pad_inner_x = iand(flags, ImGuiTableFlags_NoPadInnerX) == 0_int32
   inner_spacing_for_border = merge(border_size, 0.0_c_float, iand(flags, ImGuiTableFlags_BordersInnerV) /= 0_int32)
   inner_spacing_explicit = 0.0_c_float
   if (pad_inner_x .and. iand(flags, ImGuiTableFlags_BordersInnerV) == 0_int32) inner_spacing_explicit = st%cell_padding(1)
   inner_padding_explicit = 0.0_c_float
   if (pad_inner_x .and. iand(flags, ImGuiTableFlags_BordersInnerV) /= 0_int32) inner_padding_explicit = st%cell_padding(1)
   tb%cell_spacing_x1 = inner_spacing_explicit + inner_spacing_for_border
   tb%cell_spacing_x2 = inner_spacing_explicit
   tb%cell_padding_x = inner_padding_explicit
   outer_padding_for_border = merge(border_size, 0.0_c_float, iand(flags, ImGuiTableFlags_BordersOuterV) /= 0_int32)
   outer_padding_explicit = merge(st%cell_padding(1), 0.0_c_float, pad_outer_x)
   tb%outer_padding_x = (outer_padding_for_border + outer_padding_explicit) - tb%cell_padding_x
   tb%row_pos_y1 = tb%work_rect(2)
   tb%row_pos_y2 = tb%work_rect(2)
   tb%row_text_baseline = 0.0_c_float
   tb%row_cell_padding_y = 0.0_c_float
   tb%row_bg_color_counter = 0_int32
   tb%last_row_flags = 0_int32
   tb%freeze_rows_request = 0_int32
   tb%freeze_rows_count = 0_int32
   tb%freeze_columns_request = 0_int32
   tb%freeze_columns_count = 0_int32
   tb%is_unfrozen_rows = .true.
   tb%decl_columns_count = 0_int32
   tb%angled_headers_count = 0_int32
   if (previous_frame_active + 1_int32 < ctx%frame_count) tb%is_active_id_in_table = .false.
   tb%angled_headers_height = 0.0_c_float
   td%angled_headers_extra_width = 0.0_c_float
   tb%current_column = -1_int32
   tb%current_row = -1_int32
   if (inner == outer) then
      tb%inner_clip_rect = tb%work_rect
      call shrink_clamp(tb%inner_clip_rect, td%border_outer_sizes)
   else
      tb%inner_clip_rect = iwin%clip_rect
   endif
   call rect_clip_with(tb%inner_clip_rect, tb%work_rect)
   call rect_clip_with_full(tb%inner_clip_rect, tb%host_clip_rect)
   if (iand(flags, ImGuiTableFlags_NoHostExtendY) == 0_int32) tb%inner_clip_rect(4) = tb%host_clip_rect(4)
   endassociate
   ctx%tables(t)%border_color_strong = ui_color_u32(ctx, ImGuiCol_TableBorderStrong)
   ctx%tables(t)%border_color_light = ui_color_u32(ctx, ImGuiCol_TableBorderLight)
   ! the table current
   ctx%windows(inner)%nav_is_scroll_pushable_x = .false. ! P23: no horizontal scroll by the arrows in a cell
   ctx%windows(outer)%current_table = t
   if (inner /= outer) ctx%windows(inner)%current_table = t
   if (iand(previous_flags, ImGuiTableFlags_Reorderable) /= 0_int32 .and. iand(flags, ImGuiTableFlags_Reorderable) == 0_int32) &
      ctx%tables(t)%is_reset_display_order_request = .true.
   ctx%tables(t)%memory_compacted = .false.
   ! the columns' storage (cleared when the count changed: the old columns kept to reconcile)
   old_columns_count = 0_int32
   if (allocated(ctx%tables(t)%columns)) old_columns_count = size(ctx%tables(t)%columns, kind=int32)
   if (old_columns_count /= 0_int32 .and. old_columns_count /= columns_count) then
      associate(td => ctx%tables_temp(k))
      if (allocated(td%old_columns)) deallocate(td%old_columns)
      call move_alloc(ctx%tables(t)%columns, td%old_columns)
      td%has_old_columns = .true.
      do n = 0_int32, old_columns_count - 1_int32
         td%old_columns(n)%is_need_reconcile_src = .true.
      enddo
      endassociate
   endif
   if (.not. allocated(ctx%tables(t)%columns)) then
      call table_begin_init_memory(ctx, t, columns_count)
      ctx%tables(t)%is_initializing = .true.
   endif
   if (ctx%tables(t)%is_reset_all_request) call table_reset_settings(ctx, t)
   if (ctx%tables(t)%is_initializing) then
      associate(tb => ctx%tables(t), td => ctx%tables_temp(k))
      if (tb%is_new_table) then
         tb%settings_offset = -1_int32
         tb%is_settings_request_load = .true.
      endif
      tb%is_sort_specs_dirty = .true.
      tb%is_settings_dirty = .true.
      tb%is_reconcile_mode = .false.
      tb%instance_interacted = -1_int32
      tb%context_popup_column = -1_int32
      tb%reorder_column = -1_int32
      tb%reorder_column_dst_order = -1_int32
      tb%resized_column = -1_int32
      tb%last_resized_column = -1_int32
      tb%auto_fit_single_column = -1_int32
      tb%hovered_column_body = -1_int32
      tb%hovered_column_border = -1_int32
      do n = 0_int32, columns_count - 1_int32
         if (td%has_old_columns .and. n < old_columns_count) then
            tb%columns(n) = td%old_columns(n)
         else
            width_auto = tb%columns(n)%width_auto
            tb%columns(n) = ui_table_column()
            tb%columns(n)%width_auto = width_auto
            tb%columns(n)%is_preserve_width_auto = .true.
            tb%columns(n)%is_enabled = .true.
            tb%columns(n)%is_user_enabled = .true.
            tb%columns(n)%is_user_enabled_next_frame = .true.
            tb%columns(n)%display_order = n
         endif
         tb%display_order_to_index(n) = tb%columns(n)%display_order
      enddo
      endassociate
   endif
   if (ctx%tables(t)%is_settings_request_load) call table_load_settings(ctx, t)
   ctx%windows(inner)%skip_items = .true.
   ctx%tables(t)%names_len = 0_int32
   visible = .true.
   endfunction ui_begin_table_ex

   pure subroutine shrink_clamp(r, inset)
   !< `ImRect::ShrinkClamp(inset_min, inset_max)`.
   real(c_float), intent(inout) :: r(4)     !< Rect.
   real(c_float), intent(in)    :: inset(4) !< Insets: min x, min y, max x, max y.

   r(1) = im_min(r(1) + inset(1), r(3))
   r(2) = im_min(r(2) + inset(2), r(4))
   r(3) = im_max(r(3) - inset(3), r(1))
   r(4) = im_max(r(4) - inset(4), r(2))
   endsubroutine shrink_clamp

   subroutine table_begin_init_memory(ctx, t, columns_count)
   !< `TableBeginInitMemory(table, columns_count)`: the columns' arrays, zeroed (a column all zeros, not constructed).
   type(ui_context), intent(inout) :: ctx           !< Context.
   integer(int32),   intent(in)    :: t             !< Table.
   integer(int32),   intent(in)    :: columns_count !< Columns.
   integer(int32)                  :: n             !< Column.

   associate(tb => ctx%tables(t))
   if (allocated(tb%display_order_to_index)) deallocate(tb%display_order_to_index, tb%cell_bg_color, tb%cell_column, &
      tb%enabled_mask_by_display_order, tb%enabled_mask_by_index, tb%visible_mask_by_index, tb%spec_user_id, &
      tb%spec_column, tb%spec_order, tb%spec_direction)
   allocate(tb%columns(0:columns_count - 1_int32), tb%display_order_to_index(0:columns_count - 1_int32), &
            tb%cell_bg_color(0:columns_count - 1_int32), tb%cell_column(0:columns_count - 1_int32), &
            tb%enabled_mask_by_display_order(0:columns_count - 1_int32), tb%enabled_mask_by_index(0:columns_count - 1_int32), &
            tb%visible_mask_by_index(0:columns_count - 1_int32), tb%spec_user_id(0:columns_count - 1_int32), &
            tb%spec_column(0:columns_count - 1_int32), tb%spec_order(0:columns_count - 1_int32), &
            tb%spec_direction(0:columns_count - 1_int32))
   do n = 0_int32, columns_count - 1_int32 ! memset 0
      tb%columns(n) = ui_table_column(width_request=0.0_c_float, stretch_weight=0.0_c_float, name_offset=0_int32, &
                                      display_order=0_int32, index_within_enabled_set=0_int32, prev_enabled_column=0_int32, &
                                      next_enabled_column=0_int32, sort_order=0_int32, draw_channel_current=0_int32, &
                                      draw_channel_frozen=0_int32, draw_channel_unfrozen=0_int32, is_just_created=.false.)
   enddo
   tb%display_order_to_index = 0_int32
   tb%cell_bg_color = 0_int32
   tb%cell_column = 0_int32
   tb%enabled_mask_by_display_order = .false.
   tb%enabled_mask_by_index = .false.
   tb%visible_mask_by_index = .false.
   tb%spec_user_id = 0_int32
   tb%spec_column = 0_int32
   tb%spec_order = 0_int32
   tb%spec_direction = 0_int32
   endassociate
   endsubroutine table_begin_init_memory

   subroutine table_apply_queued_requests(ctx, t)
   !< `TableApplyQueuedRequests(table)`: the resize, auto-fit, reorder and reset requests of the previous frame.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: n   !< Column.

   if (ctx%tables(t)%instance_current == 0_int32) then
      if (ctx%tables(t)%resized_column /= -1_int32 .and. ctx%tables(t)%resized_column_next_width /= FLT_MAX) &
         call table_set_column_width(ctx, t, ctx%tables(t)%resized_column, ctx%tables(t)%resized_column_next_width)
      ctx%tables(t)%last_resized_column = ctx%tables(t)%resized_column
      ctx%tables(t)%resized_column_next_width = FLT_MAX
      ctx%tables(t)%resized_column = -1_int32
      if (ctx%tables(t)%auto_fit_single_column /= -1_int32) then
         call table_set_column_width(ctx, t, ctx%tables(t)%auto_fit_single_column, &
                                     ctx%tables(t)%columns(ctx%tables(t)%auto_fit_single_column)%width_auto)
         ctx%tables(t)%auto_fit_single_column = -1_int32
      endif
   endif
   associate(tb => ctx%tables(t))
   if (tb%instance_current == 0_int32) then
      tb%last_held_header_column = tb%held_header_column
      tb%held_header_column = -1_int32
      if (tb%reorder_column /= -1_int32 .and. tb%reorder_column_dst_order /= -1_int32) then
         call table_set_column_display_order(tb, tb%reorder_column, tb%reorder_column_dst_order)
         tb%reorder_column_dst_order = -1_int32
      endif
      if (ctx%active_id == 0_int32) tb%reorder_column = -1_int32
   endif
   if (tb%is_reset_display_order_request) then
      do n = 0_int32, tb%columns_count - 1_int32
         tb%columns(n)%display_order = n
         tb%display_order_to_index(n) = n
      enddo
      tb%is_reset_display_order_request = .false.
      tb%is_settings_dirty = .true.
   endif
   if (tb%is_reset_visibility_request) then
      do n = 0_int32, tb%columns_count - 1_int32
         tb%columns(n)%is_user_enabled = iand(tb%columns(n)%flags, ImGuiTableColumnFlags_DefaultHide) == 0_int32
         tb%columns(n)%is_user_enabled_next_frame = tb%columns(n)%is_user_enabled
      enddo
      tb%is_reset_visibility_request = .false.
      tb%is_settings_dirty = .true.
   endif
   endassociate
   endsubroutine table_apply_queued_requests

   pure subroutine table_set_column_display_order(tb, column_n, dst_order)
   !< `TableSetColumnDisplayOrder(table, column_n, dst_order)`: a column moved, the ones between shifted.
   type(ui_table), intent(inout) :: tb        !< Table.
   integer(int32), intent(in)    :: column_n  !< Column.
   integer(int32), intent(in)    :: dst_order !< Its new display order.
   integer(int32)                :: src_order, reorder_dir, order_n, n !< Orders, direction, counters.

   src_order = tb%columns(column_n)%display_order
   if (src_order == dst_order) return
   reorder_dir = merge(-1_int32, 1_int32, dst_order < src_order)
   tb%columns(column_n)%display_order = dst_order
   order_n = src_order + reorder_dir
   do while (order_n /= dst_order + reorder_dir)
      tb%columns(tb%display_order_to_index(order_n))%display_order = &
         tb%columns(tb%display_order_to_index(order_n))%display_order - reorder_dir
      order_n = order_n + reorder_dir
   enddo
   do n = 0_int32, tb%columns_count - 1_int32
      tb%display_order_to_index(tb%columns(n)%display_order) = n
   enddo
   tb%is_settings_dirty = .true.
   endsubroutine table_set_column_display_order

   pure function table_get_max_display_order_allowed(tb, src_order, dst_order_in) result(dst_order)
   !< `TableGetMaxDisplayOrderAllowed(table, src_order, dst_order)`: the frozen columns' limit and the `NoReorder`
   !< columns not crossed.
   type(ui_table), intent(in) :: tb           !< Table.
   integer(int32), intent(in) :: src_order    !< Source order.
   integer(int32), intent(in) :: dst_order_in !< Order asked.
   integer(int32)             :: dst_order    !< Order allowed.
   integer(int32)             :: reorder_dir, order_n !< Direction, counter.

   dst_order = min(max(dst_order_in, 0_int32), tb%columns_count - 1_int32)
   if (src_order == dst_order) return
   if (tb%freeze_columns_request > 0_int32) then
      if (src_order < tb%freeze_columns_request) then
         dst_order = min(dst_order, tb%freeze_columns_request - 1_int32)
      else
         dst_order = max(dst_order, tb%freeze_columns_request)
      endif
   endif
   reorder_dir = merge(1_int32, -1_int32, src_order < dst_order)
   order_n = src_order
   do while ((src_order < dst_order .and. order_n <= dst_order) .or. (dst_order < src_order .and. order_n >= dst_order))
      if (iand(tb%columns(tb%display_order_to_index(order_n))%flags, ImGuiTableColumnFlags_NoReorder) /= 0_int32) then
         if (order_n == src_order) then
            dst_order = src_order
         else
            dst_order = order_n - reorder_dir
         endif
         exit
      endif
      order_n = order_n + reorder_dir
   enddo
   endfunction table_get_max_display_order_allowed

   pure subroutine table_queue_set_column_display_order(tb, column_n, dst_order_in)
   !< `TableQueueSetColumnDisplayOrder(table, column_n, dst_order)`: a reorder asked by the user, applied next frame.
   type(ui_table), intent(inout) :: tb           !< Table.
   integer(int32), intent(in)    :: column_n     !< Column.
   integer(int32), intent(in)    :: dst_order_in !< Order asked.
   integer(int32)                :: src_order, dst_order !< Orders.

   src_order = tb%columns(column_n)%display_order
   tb%reorder_column = column_n
   tb%reorder_column_dst_order = -1_int32
   dst_order = table_get_max_display_order_allowed(tb, src_order, dst_order_in)
   if (tb%is_layout_locked .and. dst_order == src_order) return
   tb%reorder_column_dst_order = dst_order
   endsubroutine table_queue_set_column_display_order

   subroutine table_setup_column_flags(tb, column_n, flags_in)
   !< `TableSetupColumnFlags(table, column, flags)`: the sizing policy's default, NoResize, NoSort, the indentation,
   !< the status flags kept, the ordered list of the sort directions available.
   type(ui_table), intent(inout) :: tb       !< Table.
   integer(int32), intent(in)    :: column_n !< Column.
   integer(int32), intent(in)    :: flags_in !< Flags given.
   integer(int32)                :: flags, policy, count, mask, list !< Flags, policy, sort directions.

   flags = flags_in
   if (iand(flags, ImGuiTableColumnFlags_WidthMask_) == 0_int32) then
      policy = iand(tb%flags, ImGuiTableFlags_SizingMask_)
      if (policy == ImGuiTableFlags_SizingFixedFit .or. policy == ImGuiTableFlags_SizingFixedSame) then
         flags = ior(flags, ImGuiTableColumnFlags_WidthFixed)
      else
         flags = ior(flags, ImGuiTableColumnFlags_WidthStretch)
      endif
   endif
   if (iand(tb%flags, ImGuiTableFlags_Resizable) == 0_int32) flags = ior(flags, ImGuiTableColumnFlags_NoResize)
   if (iand(flags, ImGuiTableColumnFlags_NoSortAscending) /= 0_int32 .and. &
       iand(flags, ImGuiTableColumnFlags_NoSortDescending) /= 0_int32) flags = ior(flags, ImGuiTableColumnFlags_NoSort)
   if (iand(flags, ImGuiTableColumnFlags_IndentMask_) == 0_int32) &
      flags = ior(flags, merge(ImGuiTableColumnFlags_IndentEnable, ImGuiTableColumnFlags_IndentDisable, column_n == 0_int32))
   associate(col => tb%columns(column_n))
   col%flags = ior(flags, iand(col%flags, ImGuiTableColumnFlags_StatusMask_))
   col%sort_directions_avail_count = 0_int32
   col%sort_directions_avail_mask = 0_int32
   col%sort_directions_avail_list = 0_int32
   if (iand(tb%flags, ImGuiTableFlags_Sortable) /= 0_int32) then
      count = 0_int32
      mask = 0_int32
      list = 0_int32
      if (iand(flags, ImGuiTableColumnFlags_PreferSortAscending) /= 0_int32 .and. &
          iand(flags, ImGuiTableColumnFlags_NoSortAscending) == 0_int32) &
         call push_dir(ImGuiSortDirection_Ascending)
      if (iand(flags, ImGuiTableColumnFlags_PreferSortDescending) /= 0_int32 .and. &
          iand(flags, ImGuiTableColumnFlags_NoSortDescending) == 0_int32) &
         call push_dir(ImGuiSortDirection_Descending)
      if (iand(flags, ImGuiTableColumnFlags_PreferSortAscending) == 0_int32 .and. &
          iand(flags, ImGuiTableColumnFlags_NoSortAscending) == 0_int32) &
         call push_dir(ImGuiSortDirection_Ascending)
      if (iand(flags, ImGuiTableColumnFlags_PreferSortDescending) == 0_int32 .and. &
          iand(flags, ImGuiTableColumnFlags_NoSortDescending) == 0_int32) &
         call push_dir(ImGuiSortDirection_Descending)
      if (iand(tb%flags, ImGuiTableFlags_SortTristate) /= 0_int32 .or. count == 0_int32) then
         mask = ior(mask, ishft(1_int32, ImGuiSortDirection_None))
         count = count + 1_int32
      endif
      col%sort_directions_avail_list = iand(list, 255_int32)
      col%sort_directions_avail_mask = iand(mask, 15_int32)
      col%sort_directions_avail_count = iand(count, 3_int32)
      call table_fix_column_sort_direction(tb, column_n)
   endif
   endassociate

   contains
      subroutine push_dir(dir)
      !< A direction appended to the list.
      integer(int32), intent(in) :: dir !< `ImGuiSortDirection`.

      mask = ior(mask, ishft(1_int32, dir))
      list = ior(list, ishft(dir, ishft(count, 1)))
      count = count + 1_int32
      endsubroutine push_dir
   endsubroutine table_setup_column_flags

   ! layout

   subroutine ui_table_update_layout(ctx, t)
   !< `TableUpdateLayout(table)` for the callers above the tables (`BeginMultiSelect`, P21's figure_ui_multiselect).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.

   call table_update_layout(ctx, t)
   endsubroutine ui_table_update_layout

   subroutine table_update_layout(ctx, t)
   !< `TableUpdateLayout(table)`: the columns' enabled states, orders, widths, positions, clip rects and draw channels
   !< locked for the frame; the hovered column, the borders' hit testing, the context menu, the sort specs.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: k, inst, inner, n, order_n, column_n, policy !< Level, instance, window, counters.
   integer(int32)                  :: count_fixed, count_stretch, prev_visible_column_idx !< Counters.
   integer(int32)                  :: backup_active_id !< ActiveId kept.
   real(c_float)                   :: stretch_sum_width_auto, fixed_max_width_auto, sum_width_requests !< Sums.
   real(c_float)                   :: stretch_sum_weights, width_auto, width_spacings, width_removed, width_avail !< Widths.
   real(c_float)                   :: width_avail_for_stretched_columns, width_remaining_for_stretched_columns !< Widths.
   real(c_float)                   :: weight_ratio, mouse_skewed_x, offset_x, unused_x1, border_size_outer_w !< Layout.
   real(c_float)                   :: previous_instance_work_min_x, offset_from_previous_instance !< Instances.
   real(c_float)                   :: window_content_max_y, new_ref_scale_unit, scale_factor !< Window, scale.
   real(c_float)                   :: work_rect(4), mouse_hit_rect(4), host_clip_rect(4) !< Rects.
   integer(int32)                  :: init_flags      !< Fields initialised.
   logical                         :: has_auto_fit_request, has_resizable, start_auto_fit, column_is_resizable !< Flags.
   logical                         :: is_hovering_table, offset_x_frozen, has_at_least_one_column_requesting_output !< ...
   logical                         :: is_visible      !< A column visible.

   k = ctx%tables(t)%temp
   inner = ctx%tables(t)%inner_window
   ! reconcile moved columns
   if (ctx%tables_temp(k)%n_reconcile > 0_int32) call table_reconcile_columns(ctx, t)
   if (ctx%tables_temp(k)%has_old_columns) then
      deallocate(ctx%tables_temp(k)%old_columns)
      ctx%tables_temp(k)%has_old_columns = .false.
   endif
   ! the columns' settings
   if (ctx%tables(t)%is_settings_request_load) call table_load_settings_for_columns(ctx, t)
   associate(tb => ctx%tables(t))
   if (tb%is_initializing .or. tb%is_settings_request_load) then
      do n = 0_int32, tb%columns_count - 1_int32
         if (tb%is_settings_request_load) then
            init_flags = merge(not(tb%settings_loaded_flags), not(0_int32), tb%columns(n)%is_loaded_settings)
         else
            init_flags = merge(not(0_int32), 0_int32, tb%columns(n)%is_just_created)
         endif
         call table_init_column_defaults(tb, n, init_flags)
      enddo
      call table_fix_display_order(tb)
      tb%is_settings_request_load = .false.
   endif
   endassociate
   call table_apply_queued_requests(ctx, t)
   associate(tb => ctx%tables(t))
   new_ref_scale_unit = ctx%font_size
   if (tb%ref_scale /= 0.0_c_float .and. tb%ref_scale /= new_ref_scale_unit) then
      scale_factor = new_ref_scale_unit / tb%ref_scale
      do n = 0_int32, tb%columns_count - 1_int32
         tb%columns(n)%width_request = tb%columns(n)%width_request * scale_factor
      enddo
   endif
   tb%ref_scale = new_ref_scale_unit
   policy = iand(tb%flags, ImGuiTableFlags_SizingMask_)
   tb%is_default_display_order = .true.
   tb%is_default_visibility = .true.
   tb%columns_enabled_count = 0_int32
   tb%enabled_mask_by_index = .false.
   tb%enabled_mask_by_display_order = .false.
   tb%left_most_enabled_column = -1_int32
   tb%min_column_width = im_max(1.0_c_float, ctx%style%frame_padding(1) * 1.0_c_float)
   ! [Part 1] enabled states and orders, auto widths, fixed and stretched columns counted
   count_fixed = 0_int32
   count_stretch = 0_int32
   prev_visible_column_idx = -1_int32
   has_auto_fit_request = .false.
   has_resizable = .false.
   stretch_sum_width_auto = 0.0_c_float
   fixed_max_width_auto = 0.0_c_float
   do order_n = 0_int32, tb%columns_count - 1_int32
      column_n = tb%display_order_to_index(order_n)
      if (tb%decl_columns_count <= column_n) then
         call table_setup_column_flags(tb, column_n, ImGuiTableColumnFlags_None)
         tb%columns(column_n)%name_offset = -1_int32
         tb%columns(column_n)%name_len = 0_int32
         tb%columns(column_n)%id = 0_int32
         tb%columns(column_n)%user_data = 0_int32
         tb%columns(column_n)%init_stretch_weight_or_width = -1.0_c_float
      endif
      associate(col => tb%columns(column_n))
      if (iand(tb%flags, ImGuiTableFlags_Hideable) == 0_int32 .or. iand(col%flags, ImGuiTableColumnFlags_NoHide) /= 0_int32) &
         col%is_user_enabled_next_frame = .true.
      if (col%is_user_enabled .neqv. col%is_user_enabled_next_frame) then
         col%is_user_enabled = col%is_user_enabled_next_frame
         tb%is_settings_dirty = .true.
      endif
      col%is_enabled = col%is_user_enabled .and. iand(col%flags, ImGuiTableColumnFlags_Disabled) == 0_int32
      col%is_just_created = .false.
      if (col%is_enabled .neqv. (iand(col%flags, ImGuiTableColumnFlags_DefaultHide) == 0_int32)) &
         tb%is_default_visibility = .false.
      if (column_n /= order_n) tb%is_default_display_order = .false.
      if (col%sort_order /= -1_int32 .and. .not. col%is_enabled) tb%is_sort_specs_dirty = .true.
      if (col%sort_order > 0_int32 .and. iand(tb%flags, ImGuiTableFlags_SortMulti) == 0_int32) tb%is_sort_specs_dirty = .true.
      if (iand(col%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32) then
         start_auto_fit = col%width_request < 0.0_c_float
      else
         start_auto_fit = col%stretch_weight < 0.0_c_float
      endif
      if (start_auto_fit) then
         col%auto_fit_queue = 7_int32
         col%cannot_skip_items_queue = 7_int32
      endif
      if (.not. col%is_enabled) then
         col%index_within_enabled_set = -1_int32
         cycle
      endif
      col%prev_enabled_column = prev_visible_column_idx
      col%next_enabled_column = -1_int32
      if (prev_visible_column_idx /= -1_int32) then
         tb%columns(prev_visible_column_idx)%next_enabled_column = column_n
      else
         tb%left_most_enabled_column = column_n
      endif
      col%index_within_enabled_set = tb%columns_enabled_count
      tb%columns_enabled_count = tb%columns_enabled_count + 1_int32
      tb%enabled_mask_by_index(column_n) = .true.
      tb%enabled_mask_by_display_order(col%display_order) = .true.
      prev_visible_column_idx = column_n
      if (.not. col%is_preserve_width_auto .and. tb%instance_current == 0_int32) &
         col%width_auto = table_get_column_width_auto(tb, column_n)
      column_is_resizable = iand(col%flags, ImGuiTableColumnFlags_NoResize) == 0_int32
      if (column_is_resizable) has_resizable = .true.
      if (iand(col%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32 .and. col%init_stretch_weight_or_width > 0.0_c_float &
          .and. .not. column_is_resizable) col%width_auto = col%init_stretch_weight_or_width
      if (col%auto_fit_queue /= 0_int32) has_auto_fit_request = .true.
      if (iand(col%flags, ImGuiTableColumnFlags_WidthStretch) /= 0_int32) then
         stretch_sum_width_auto = stretch_sum_width_auto + col%width_auto
         count_stretch = count_stretch + 1_int32
      else
         fixed_max_width_auto = im_max(fixed_max_width_auto, col%width_auto)
         count_fixed = count_fixed + 1_int32
      endif
      endassociate
   enddo
   if (iand(tb%flags, ImGuiTableFlags_Sortable) /= 0_int32 .and. tb%sort_specs_count == 0_int32 .and. &
       iand(tb%flags, ImGuiTableFlags_SortTristate) == 0_int32) tb%is_sort_specs_dirty = .true.
   tb%right_most_enabled_column = prev_visible_column_idx
   ! [Part 2] the child window's clipping off while fitting
   if (has_auto_fit_request .and. tb%outer_window /= tb%inner_window) ctx%windows(inner)%skip_items = .false.
   if (has_auto_fit_request) tb%is_settings_dirty = .true.
   ! [Part 3] widths asked, weights
   sum_width_requests = 0.0_c_float
   stretch_sum_weights = 0.0_c_float
   tb%left_most_stretched_column = -1_int32
   tb%right_most_stretched_column = -1_int32
   do column_n = 0_int32, tb%columns_count - 1_int32
      if (.not. tb%enabled_mask_by_index(column_n)) cycle
      associate(col => tb%columns(column_n))
      column_is_resizable = iand(col%flags, ImGuiTableColumnFlags_NoResize) == 0_int32
      if (iand(col%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32) then
         width_auto = col%width_auto
         if (policy == ImGuiTableFlags_SizingFixedSame .and. (col%auto_fit_queue /= 0_int32 .or. .not. column_is_resizable)) &
            width_auto = fixed_max_width_auto
         if (col%auto_fit_queue /= 0_int32) then
            col%width_request = width_auto
         elseif (iand(col%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32 .and. .not. column_is_resizable .and. &
                 col%is_request_output) then
            col%width_request = width_auto
         endif
         if (col%auto_fit_queue > 1_int32 .and. tb%is_initializing .and. .not. col%is_preserve_width_auto) &
            col%width_request = im_max(col%width_request, tb%min_column_width * 4.0_c_float)
         sum_width_requests = sum_width_requests + col%width_request
      else
         if (col%auto_fit_queue /= 0_int32 .or. col%stretch_weight < 0.0_c_float .or. .not. column_is_resizable) then
            if (col%init_stretch_weight_or_width > 0.0_c_float) then
               col%stretch_weight = col%init_stretch_weight_or_width
            elseif (policy == ImGuiTableFlags_SizingStretchProp) then
               ! FIGURE's patch (#11, ocornut/imgui#8718): weight 1 when the auto widths sum to 0
               if (stretch_sum_width_auto > 0.0_c_float) then
                  col%stretch_weight = (col%width_auto / stretch_sum_width_auto) * real(count_stretch, c_float)
               else
                  col%stretch_weight = 1.0_c_float
               endif
            else
               col%stretch_weight = 1.0_c_float
            endif
         endif
         stretch_sum_weights = stretch_sum_weights + col%stretch_weight
         if (tb%left_most_stretched_column == -1_int32) then
            tb%left_most_stretched_column = column_n
         elseif (tb%columns(tb%left_most_stretched_column)%display_order > col%display_order) then
            tb%left_most_stretched_column = column_n
         endif
         if (tb%right_most_stretched_column == -1_int32) then
            tb%right_most_stretched_column = column_n
         elseif (tb%columns(tb%right_most_stretched_column)%display_order < col%display_order) then
            tb%right_most_stretched_column = column_n
         endif
      endif
      col%is_preserve_width_auto = .false.
      sum_width_requests = sum_width_requests + tb%cell_padding_x * 2.0_c_float
      endassociate
   enddo
   tb%columns_enabled_fixed_count = count_fixed
   tb%columns_stretch_sum_weights = stretch_sum_weights
   ! [Part 4] final widths
   work_rect = tb%work_rect
   width_spacings = (tb%outer_padding_x * 2.0_c_float) + (tb%cell_spacing_x1 + tb%cell_spacing_x2) * &
                    real(tb%columns_enabled_count - 1_int32, c_float)
   width_removed = 0.0_c_float
   if (tb%has_scrollbar_y_prev .and. .not. ctx%windows(inner)%scrollbar_y) width_removed = ctx%style%scrollbar_size
   if (iand(tb%flags, ImGuiTableFlags_ScrollX) /= 0_int32 .and. tb%inner_width == 0.0_c_float) then
      width_avail = im_max(1.0_c_float, (tb%inner_clip_rect(3) - tb%inner_clip_rect(1)) - width_removed)
   else
      width_avail = im_max(1.0_c_float, (work_rect(3) - work_rect(1)) - width_removed)
   endif
   width_avail_for_stretched_columns = width_avail - width_spacings - sum_width_requests
   width_remaining_for_stretched_columns = width_avail_for_stretched_columns
   tb%columns_given_width = width_spacings + (tb%cell_padding_x * 2.0_c_float) * real(tb%columns_enabled_count, c_float)
   do column_n = 0_int32, tb%columns_count - 1_int32
      if (.not. tb%enabled_mask_by_index(column_n)) cycle
      associate(col => tb%columns(column_n))
      if (iand(col%flags, ImGuiTableColumnFlags_WidthStretch) /= 0_int32) then
         weight_ratio = col%stretch_weight / stretch_sum_weights
         col%width_request = im_trunc(im_max(width_avail_for_stretched_columns * weight_ratio, tb%min_column_width) + &
                                      0.01_c_float)
         width_remaining_for_stretched_columns = width_remaining_for_stretched_columns - col%width_request
      endif
      if (col%next_enabled_column == -1_int32 .and. tb%left_most_stretched_column /= -1_int32) &
         col%flags = ior(col%flags, ImGuiTableColumnFlags_NoDirectResize_)
      col%width_given = im_trunc(im_max(col%width_request, tb%min_column_width))
      tb%columns_given_width = tb%columns_given_width + col%width_given
      endassociate
   enddo
   ! [Part 5] the stretched columns' rounding remainder, right to left
   if (width_remaining_for_stretched_columns >= 1.0_c_float .and. iand(tb%flags, ImGuiTableFlags_PreciseWidths) == 0_int32) then
      order_n = tb%columns_count - 1_int32
      do while (stretch_sum_weights > 0.0_c_float .and. width_remaining_for_stretched_columns >= 1.0_c_float .and. &
                order_n >= 0_int32)
         if (tb%enabled_mask_by_display_order(order_n)) then
            associate(col => tb%columns(tb%display_order_to_index(order_n)))
            if (iand(col%flags, ImGuiTableColumnFlags_WidthStretch) /= 0_int32) then
               col%width_request = col%width_request + 1.0_c_float
               col%width_given = col%width_given + 1.0_c_float
               width_remaining_for_stretched_columns = width_remaining_for_stretched_columns - 1.0_c_float
            endif
            endassociate
         endif
         order_n = order_n - 1_int32
      enddo
   endif
   ! the table hovered (ActiveId cleared for the test)
   inst = tb%instance_current
   tb%instances(inst)%hovered_row_last = tb%instances(inst)%hovered_row_next
   tb%instances(inst)%hovered_row_next = -1_int32
   tb%hovered_column_body = -1_int32
   tb%hovered_column_border = -1_int32
   mouse_hit_rect = [tb%outer_rect(1), tb%outer_rect(2), tb%outer_rect(3), &
                     im_max(tb%outer_rect(4), tb%outer_rect(2) + tb%instances(inst)%last_outer_height)]
   endassociate
   backup_active_id = ctx%active_id
   ctx%active_id = 0_int32
   is_hovering_table = ui_item_hoverable(ctx, mouse_hit_rect, 0_int32, 0_int32)
   ctx%active_id = backup_active_id
   mouse_skewed_x = ctx%io%mouse_pos(1)
   ! [Part 6] positions, clip rects, visibility, the hovered column
   associate(tb => ctx%tables(t))
   has_at_least_one_column_requesting_output = .false.
   offset_x_frozen = tb%freeze_columns_count > 0_int32
   if (tb%freeze_columns_count > 0_int32) then
      offset_x = tb%outer_rect(1) + tb%outer_padding_x - tb%cell_spacing_x1
   else
      offset_x = work_rect(1) + tb%outer_padding_x - tb%cell_spacing_x1
   endif
   host_clip_rect = tb%inner_clip_rect
   tb%visible_mask_by_index = .false.
   do order_n = 0_int32, tb%columns_count - 1_int32
      column_n = tb%display_order_to_index(order_n)
      associate(col => tb%columns(column_n))
      if (tb%freeze_rows_count > 0_int32) then
         col%nav_layer_current = UI_LAYER_MENU
      else
         col%nav_layer_current = tb%nav_layer
      endif
      if (offset_x_frozen .and. tb%freeze_columns_count == order_n) then
         offset_x = offset_x + (work_rect(1) - tb%outer_rect(1))
         offset_x_frozen = .false.
      endif
      col%flags = iand(col%flags, not(ImGuiTableColumnFlags_StatusMask_))
      if (.not. tb%enabled_mask_by_display_order(order_n)) then
         col%min_x = offset_x
         col%max_x = offset_x
         col%work_min_x = offset_x
         col%clip_rect(1) = offset_x
         col%clip_rect(3) = offset_x
         col%width_given = 0.0_c_float
         col%clip_rect(2) = work_rect(2)
         col%clip_rect(4) = FLT_MAX
         call rect_clip_with_full(col%clip_rect, host_clip_rect)
         col%is_visible_x = .false.
         col%is_visible_y = .false.
         col%is_request_output = .false.
         col%is_skip_items = .true.
         col%item_width = 1.0_c_float
         cycle
      endif
      col%min_x = offset_x
      col%width_max = table_calc_max_column_width(tb, column_n)
      col%width_given = im_min(col%width_given, col%width_max)
      col%width_given = im_max(col%width_given, im_min(col%width_request, tb%min_column_width))
      col%max_x = offset_x + col%width_given + tb%cell_spacing_x1 + tb%cell_spacing_x2 + tb%cell_padding_x * 2.0_c_float
      previous_instance_work_min_x = col%work_min_x
      col%work_min_x = col%min_x + tb%cell_padding_x + tb%cell_spacing_x1
      col%work_max_x = col%max_x - tb%cell_padding_x - tb%cell_spacing_x2
      col%item_width = im_trunc(col%width_given * 0.65_c_float)
      col%clip_rect(1) = col%min_x
      col%clip_rect(2) = work_rect(2)
      col%clip_rect(3) = col%max_x
      col%clip_rect(4) = FLT_MAX
      call rect_clip_with_full(col%clip_rect, host_clip_rect)
      col%is_visible_x = col%clip_rect(3) > col%clip_rect(1)
      col%is_visible_y = .true.
      is_visible = col%is_visible_x
      if (is_visible) tb%visible_mask_by_index(column_n) = .true.
      col%is_request_output = is_visible .or. col%auto_fit_queue /= 0_int32 .or. col%cannot_skip_items_queue /= 0_int32
      col%is_skip_items = .not. col%is_enabled .or. tb%host_skip_items
      if (col%is_request_output .and. .not. col%is_skip_items) has_at_least_one_column_requesting_output = .true.
      col%flags = ior(col%flags, ImGuiTableColumnFlags_IsEnabled)
      if (is_visible) col%flags = ior(col%flags, ImGuiTableColumnFlags_IsVisible)
      if (col%sort_order /= -1_int32) col%flags = ior(col%flags, ImGuiTableColumnFlags_IsSorted)
      if (is_hovering_table .and. mouse_skewed_x >= col%clip_rect(1) .and. mouse_skewed_x < col%clip_rect(3)) then
         col%flags = ior(col%flags, ImGuiTableColumnFlags_IsHovered)
         tb%hovered_column_body = column_n
      endif
      if (tb%instance_current == 0_int32) then
         col%content_max_x_frozen = col%work_min_x
         col%content_max_x_unfrozen = col%work_min_x
         col%content_max_x_headers_used = col%work_min_x
         col%content_max_x_headers_ideal = col%work_min_x
      else
         offset_from_previous_instance = col%work_min_x - previous_instance_work_min_x
         col%content_max_x_frozen = col%content_max_x_frozen + offset_from_previous_instance
         col%content_max_x_unfrozen = col%content_max_x_unfrozen + offset_from_previous_instance
         col%content_max_x_headers_used = col%content_max_x_headers_used + offset_from_previous_instance
         col%content_max_x_headers_ideal = col%content_max_x_headers_ideal + offset_from_previous_instance
      endif
      if (.not. tb%host_skip_items .and. tb%instance_current == 0_int32) then
         col%auto_fit_queue = ishft(col%auto_fit_queue, -1)
         col%cannot_skip_items_queue = ishft(col%cannot_skip_items_queue, -1)
      endif
      if (order_n < tb%freeze_columns_count) &
         host_clip_rect(1) = im_clamp(col%max_x + tb%border_size, host_clip_rect(1), host_clip_rect(3))
      offset_x = offset_x + (col%width_given + tb%cell_spacing_x1 + tb%cell_spacing_x2 + tb%cell_padding_x * 2.0_c_float)
      endassociate
   enddo
   if (.not. has_at_least_one_column_requesting_output) then
      tb%columns(tb%left_most_enabled_column)%is_request_output = .true.
      tb%columns(tb%left_most_enabled_column)%is_skip_items = .false.
   endif
   ! [Part 7] the space past the last column hovered; Resizable cleared when no column resizes
   unused_x1 = im_max(tb%work_rect(1), tb%columns(tb%right_most_enabled_column)%clip_rect(3))
   if (is_hovering_table .and. tb%hovered_column_body == -1_int32) then
      if (mouse_skewed_x >= unused_x1) tb%hovered_column_body = tb%columns_count
   endif
   if (.not. has_resizable .and. iand(tb%flags, ImGuiTableFlags_Resizable) /= 0_int32) &
      tb%flags = iand(tb%flags, not(ImGuiTableFlags_Resizable))
   tb%is_active_id_alive_before_table = ctx%active_id_is_alive /= 0_int32
   ! [Part 8] the outer rect's right side locked
   if (tb%right_most_stretched_column /= -1_int32) tb%flags = iand(tb%flags, not(ImGuiTableFlags_NoHostExtendX))
   if (iand(tb%flags, ImGuiTableFlags_NoHostExtendX) /= 0_int32) then
      border_size_outer_w = merge(tb%border_size, 0.0_c_float, iand(tb%flags, ImGuiTableFlags_BordersOuterV) /= 0_int32)
      tb%outer_rect(3) = im_min(tb%outer_rect(3), unused_x1 + border_size_outer_w)
      tb%work_rect(3) = tb%outer_rect(3)
      tb%inner_clip_rect(3) = im_clamp(tb%outer_rect(3) - border_size_outer_w, tb%inner_clip_rect(1), tb%inner_clip_rect(3))
   endif
   ctx%windows(inner)%parent_work_rect = tb%work_rect
   call shrink_clamp(ctx%windows(inner)%parent_work_rect, ctx%tables_temp(k)%border_outer_sizes)
   tb%border_x1 = tb%inner_clip_rect(1)
   tb%border_x2 = tb%inner_clip_rect(3)
   if (iand(tb%flags, ImGuiTableFlags_NoHostExtendY) /= 0_int32) then
      window_content_max_y = tb%outer_rect(4)
   else
      window_content_max_y = im_max(ctx%windows(inner)%content_region_rect(4), &
                                    merge(0.0_c_float, tb%outer_rect(4), iand(tb%flags, ImGuiTableFlags_ScrollY) /= 0_int32))
   endif
   ctx%windows(inner)%work_rect(4) = im_clamp(window_content_max_y - ctx%style%cell_padding(2), &
                                              ctx%windows(inner)%work_rect(2), ctx%windows(inner)%work_rect(4))
   endassociate
   ! [Part 9] draw channels; [Part 10] the borders' hit testing
   call table_setup_draw_channels(ctx, t)
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_Resizable) /= 0_int32) call table_update_borders(ctx, t)
   associate(tb => ctx%tables(t))
   tb%instances(inst)%last_top_headers_row_height = 0.0_c_float
   tb%is_layout_locked = .true.
   tb%is_using_headers = .false.
   tb%highlight_column_header = -1_int32
   if (tb%is_context_popup_open .and. tb%context_popup_column /= -1_int32 .and. &
       tb%instance_interacted == tb%instance_current) then
      tb%highlight_column_header = tb%context_popup_column
   elseif (iand(tb%flags, ImGuiTableFlags_HighlightHoveredColumn) /= 0_int32 .and. tb%hovered_column_body /= -1_int32 .and. &
           tb%hovered_column_body /= tb%columns_count .and. tb%hovered_column_border == -1_int32) then
      if (ctx%active_id == 0_int32 .or. tb%is_active_id_in_table) tb%highlight_column_header = tb%hovered_column_body
   endif
   endassociate
   ! [Part 11] the default context menu
   if (.not. ctx%tables(t)%disable_default_context_menu) then
      if (table_begin_context_menu_popup(ctx, t)) then
         call table_draw_default_context_menu(ctx, t, ctx%tables(t)%flags)
         call ui_end_popup(ctx)
      endif
   endif
   ! [Part 12] the sort specs
   if (ctx%tables(t)%is_sort_specs_dirty .and. iand(ctx%tables(t)%flags, ImGuiTableFlags_Sortable) /= 0_int32) &
      call table_sort_specs_build(ctx%tables(t))
   ! [Part 13] the inner window's decoration for the frozen rows and columns
   associate(tb => ctx%tables(t), iwin => ctx%windows(inner))
   if (tb%freeze_columns_request > 0_int32) &
      iwin%deco_inner_x1 = tb%columns(tb%display_order_to_index(tb%freeze_columns_request - 1_int32))%max_x - tb%outer_rect(1)
   if (tb%freeze_rows_request > 0_int32) iwin%deco_inner_y1 = tb%instances(inst)%last_frozen_height
   tb%instances(inst)%last_frozen_height = 0.0_c_float
   endassociate
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoClip) /= 0_int32) then
      call ui_table_set_channel(ctx, t, TABLE_DRAW_CHANNEL_NOCLIP)
   else
      call push_draw_list_clip_rect(ctx, inner, ctx%windows(inner)%inner_clip_rect)
   endif
   endsubroutine table_update_layout

   subroutine push_draw_list_clip_rect(ctx, w, r)
   !< `window->DrawList->PushClipRect(r.Min, r.Max, false)`: the list's stack (and B's mirror of it), not the window's
   !< clip rect.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: w        !< Window.
   real(c_float),    intent(in)    :: r(4)     !< Clip rect.
   real(c_float)                   :: cr(4)    !< Clip rect pushed.
   real(c_float), allocatable      :: grown(:,:) !< Stack grown.

   cr = r
   cr(3) = im_max(cr(1), cr(3))
   cr(4) = im_max(cr(2), cr(4))
   associate(win => ctx%windows(w))
   if (win%n_clip >= size(win%clip_stack, 2, kind=int32)) then
      allocate(grown(4, 2_int32 * size(win%clip_stack, 2, kind=int32)))
      grown(:, 1:win%n_clip) = win%clip_stack(:, 1:win%n_clip)
      call move_alloc(grown, win%clip_stack)
   endif
   win%n_clip = win%n_clip + 1_int32
   win%clip_stack(:, win%n_clip) = cr
   call ui_dl_push_clip_rect(win%draw_list, cr(1), cr(2), cr(3), cr(4), .false.)
   endassociate
   endsubroutine push_draw_list_clip_rect

   subroutine pop_draw_list_clip_rect(ctx, w)
   !< `window->DrawList->PopClipRect(); window->ClipRect = window->DrawList->_ClipRectStack.back()`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.

   associate(win => ctx%windows(w))
   if (win%n_clip > 0_int32) win%n_clip = win%n_clip - 1_int32
   call ui_dl_pop_clip_rect(win%draw_list)
   win%clip_rect = win%draw_list%hdr_clip
   if (win%draw_list%nclip > 0_int32) win%clip_rect = win%draw_list%clip_stack(:, win%draw_list%nclip)
   endassociate
   endsubroutine pop_draw_list_clip_rect

   subroutine table_update_borders(ctx, t)
   !< `TableUpdateBorders(table)`: the resize borders hit-tested (a drag resizes, a double click auto-fits), the border
   !< hovered after a short delay.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: inst, order_n, column_n, column_id !< Instance, counters, ID.
   real(c_float)                   :: hit_half_width, hit_y1, hit_y2_body, hit_y2_head, border_y2_hit !< Geometry.
   real(c_float)                   :: hit_rect(4) !< Hit rect.
   logical                         :: hovered, held, pressed, vis !< Button state.

   associate(tb => ctx%tables(t))
   inst = tb%instance_current
   hit_half_width = im_trunc(TABLE_RESIZE_SEPARATOR_HALF_THICKNESS * ctx%current_dpi_scale)
   hit_y1 = merge(tb%outer_rect(2), tb%work_rect(2), tb%freeze_rows_count >= 1_int32) + tb%angled_headers_height
   hit_y2_body = im_max(tb%outer_rect(4), hit_y1 + tb%instances(inst)%last_outer_height - tb%angled_headers_height)
   hit_y2_head = hit_y1 + tb%instances(inst)%last_top_headers_row_height
   endassociate
   do order_n = 0_int32, ctx%tables(t)%columns_count - 1_int32
      if (.not. ctx%tables(t)%enabled_mask_by_display_order(order_n)) cycle
      column_n = ctx%tables(t)%display_order_to_index(order_n)
      if (iand(ctx%tables(t)%columns(column_n)%flags, &
               ior(ImGuiTableColumnFlags_NoResize, ImGuiTableColumnFlags_NoDirectResize_)) /= 0_int32) cycle
      border_y2_hit = merge(hit_y2_head, hit_y2_body, iand(ctx%tables(t)%flags, ImGuiTableFlags_NoBordersInBody) /= 0_int32)
      if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoBordersInBody) /= 0_int32 .and. .not. ctx%tables(t)%is_using_headers) &
         cycle
      if (.not. ctx%tables(t)%columns(column_n)%is_visible_x .and. ctx%tables(t)%last_resized_column /= column_n) cycle
      column_id = table_get_column_resize_id(ctx%tables(t), column_n, ctx%tables(t)%instance_current)
      hit_rect = [ctx%tables(t)%columns(column_n)%max_x - hit_half_width, hit_y1, &
                  ctx%tables(t)%columns(column_n)%max_x + hit_half_width, border_y2_hit]
      vis = ui_item_add(ctx, hit_rect, column_id, ImGuiItemFlags_NoNav)
      pressed = ui_button_behavior(ctx, hit_rect, column_id, hovered, held, &
                                   ior(ior(ImGuiButtonFlags_FlattenChildren, ImGuiButtonFlags_PressedOnClick), &
                                       ior(ImGuiButtonFlags_PressedOnDoubleClick, ImGuiButtonFlags_NoNavFocus)))
      if (pressed) then
         if (ui_is_mouse_double_clicked(ctx, 0_int32)) then
            call table_set_column_width_auto_single(ctx%tables(t), column_n)
            call ui_clear_active_id(ctx)
            held = .false.
         endif
      endif
      if (held) then
         if (ctx%tables(t)%last_resized_column == -1_int32) then
            if (ctx%tables(t)%right_most_enabled_column /= -1_int32) then
               ctx%tables(t)%resize_lock_min_contents_x2 = &
                  ctx%tables(t)%columns(ctx%tables(t)%right_most_enabled_column)%max_x
            else
               ctx%tables(t)%resize_lock_min_contents_x2 = -FLT_MAX
            endif
         endif
         ctx%tables(t)%resized_column = column_n
         ctx%tables(t)%instance_interacted = ctx%tables(t)%instance_current
      endif
      if ((hovered .and. ctx%hovered_id_timer > TABLE_RESIZE_SEPARATOR_FEEDBACK_TIMER) .or. held) then
         ctx%tables(t)%hovered_column_border = column_n
         call ui_set_mouse_cursor(ctx, ImGuiMouseCursor_ResizeEW)
      endif
   enddo
   endsubroutine table_update_borders

   subroutine ui_end_table(ctx)
   !< `EndTable()`: the table finished, drawn, merged, laid out in its host.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: t, k, inst, inner, outer, column_n !< Table, level, instance, windows, column.
   integer(int32)                  :: backup_nav_layers_active_mask !< Kept.
   real(c_float)                   :: inner_content_max_y, border_size_outer_w, max_pos_x !< Layout.
   real(c_float)                   :: auto_fit_width_for_fixed, auto_fit_width_for_stretched !< Auto-fit sums.
   real(c_float)                   :: auto_fit_width_for_stretched_min, column_width_request, width_spacings !< ...
   real(c_float)                   :: neighbor_width_to_keep_visible, new_x2, new_width !< Resizing.
   real(c_float)                   :: backup_outer_max_pos(2), outer_content_max_x, decoration_size !< Host layout.
   real(c_float)                   :: outer_content_size_y, outer_content_max_y !< Host layout.
   integer(int32)                  :: flags           !< Flags.
   logical                         :: ok              !< ItemAdd's result.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (.not. ctx%tables(t)%is_layout_locked) call table_update_layout(ctx, t)
   flags = ctx%tables(t)%flags
   inner = ctx%tables(t)%inner_window
   outer = ctx%tables(t)%outer_window
   k = ctx%tables(t)%temp
   if (ctx%tables(t)%is_inside_row) call ui_table_end_row(ctx, t)
   ! the context menu over the columns' body
   if (iand(flags, ImGuiTableFlags_ContextMenuInBody) /= 0_int32) then
      if (ctx%tables(t)%hovered_column_body /= -1_int32 .and. .not. ui_is_any_item_hovered(ctx) .and. &
          ui_is_mouse_released(ctx, 1_int32)) call ui_table_open_context_menu(ctx, ctx%tables(t)%hovered_column_body)
   endif
   ! the table's height
   inst = ctx%tables(t)%instance_current
   associate(tb => ctx%tables(t), td => ctx%tables_temp(k), iwin => ctx%windows(inner))
   iwin%prev_line_size = td%host_backup_prev_line_size
   iwin%curr_line_size = td%host_backup_curr_line_size
   iwin%cursor_max_pos = td%host_backup_cursor_max_pos
   inner_content_max_y = ceiling_f(tb%row_pos_y2)
   if (inner /= outer) then
      iwin%cursor_max_pos(2) = inner_content_max_y
   elseif (iand(flags, ImGuiTableFlags_NoHostExtendY) == 0_int32) then
      tb%outer_rect(4) = im_max(tb%outer_rect(4), inner_content_max_y)
      tb%inner_rect(4) = tb%outer_rect(4)
   endif
   tb%work_rect(4) = im_max(tb%work_rect(4), tb%outer_rect(4))
   tb%instances(inst)%last_outer_height = tb%outer_rect(4) - tb%outer_rect(2)
   if (iand(tb%flags, ImGuiTableFlags_ScrollX) /= 0_int32) then
      border_size_outer_w = merge(tb%border_size, 0.0_c_float, iand(tb%flags, ImGuiTableFlags_BordersOuterV) /= 0_int32)
      max_pos_x = iwin%cursor_max_pos(1)
      if (tb%right_most_enabled_column /= -1_int32) &
         max_pos_x = im_max(max_pos_x, tb%columns(tb%right_most_enabled_column)%work_max_x + tb%cell_padding_x + &
                                       tb%outer_padding_x - border_size_outer_w)
      if (tb%resized_column /= -1_int32) max_pos_x = im_max(max_pos_x, tb%resize_lock_min_contents_x2)
      iwin%cursor_max_pos(1) = max_pos_x + td%angled_headers_extra_width
   endif
   endassociate
   ! the clip rect popped, the borders drawn, the channels merged
   if (iand(flags, ImGuiTableFlags_NoClip) == 0_int32) then
      call pop_draw_list_clip_rect(ctx, inner)
   else
      ctx%windows(inner)%clip_rect = ctx%windows(inner)%draw_list%hdr_clip
      if (ctx%windows(inner)%draw_list%nclip > 0_int32) &
         ctx%windows(inner)%clip_rect = ctx%windows(inner)%draw_list%clip_stack(:, ctx%windows(inner)%draw_list%nclip)
   endif
   if (iand(flags, ImGuiTableFlags_Borders) /= 0_int32) call table_draw_borders(ctx, t)
   call ui_table_set_channel(ctx, t, 0_int32)
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoClip) == 0_int32) call table_merge_draw_channels(ctx, t)
   call ui_splitter_merge(ctx%tables_temp(k)%draw_splitter, ctx%windows(inner)%draw_list)
   ! the auto-fit width, ahead of the next Begin
   associate(tb => ctx%tables(t))
   auto_fit_width_for_fixed = 0.0_c_float
   auto_fit_width_for_stretched = 0.0_c_float
   auto_fit_width_for_stretched_min = 0.0_c_float
   do column_n = 0_int32, tb%columns_count - 1_int32
      if (.not. tb%enabled_mask_by_index(column_n)) cycle
      associate(col => tb%columns(column_n))
      if (iand(col%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32 .and. &
          iand(col%flags, ImGuiTableColumnFlags_NoResize) == 0_int32) then
         column_width_request = col%width_request
      else
         column_width_request = table_get_column_width_auto(tb, column_n)
      endif
      if (iand(col%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32) then
         auto_fit_width_for_fixed = auto_fit_width_for_fixed + column_width_request
      else
         auto_fit_width_for_stretched = auto_fit_width_for_stretched + column_width_request
      endif
      if (iand(col%flags, ImGuiTableColumnFlags_WidthStretch) /= 0_int32 .and. &
          iand(col%flags, ImGuiTableColumnFlags_NoResize) /= 0_int32) &
         auto_fit_width_for_stretched_min = im_max(auto_fit_width_for_stretched_min, &
                                                   column_width_request / (col%stretch_weight / &
                                                                           tb%columns_stretch_sum_weights))
      endassociate
   enddo
   width_spacings = (tb%outer_padding_x * 2.0_c_float) + (tb%cell_spacing_x1 + tb%cell_spacing_x2) * &
                    real(tb%columns_enabled_count - 1_int32, c_float)
   tb%columns_auto_fit_width = width_spacings + (tb%cell_padding_x * 2.0_c_float) * real(tb%columns_enabled_count, c_float) + &
                               auto_fit_width_for_fixed + im_max(auto_fit_width_for_stretched, auto_fit_width_for_stretched_min)
   endassociate
   ! the scroll
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_ScrollX) == 0_int32 .and. inner /= outer) then
      ctx%windows(inner)%scroll(1) = 0.0_c_float
   elseif (ctx%tables(t)%last_resized_column /= -1_int32 .and. ctx%tables(t)%resized_column == -1_int32 .and. &
           ctx%windows(inner)%scrollbar_x .and. ctx%tables(t)%instance_interacted == ctx%tables(t)%instance_current) then
      neighbor_width_to_keep_visible = ctx%tables(t)%min_column_width + ctx%tables(t)%cell_padding_x * 2.0_c_float
      associate(col => ctx%tables(t)%columns(ctx%tables(t)%last_resized_column))
      if (col%max_x < ctx%tables(t)%inner_clip_rect(1)) then
         call ui_set_scroll_from_pos_x(ctx, col%max_x - ctx%windows(inner)%pos(1) - neighbor_width_to_keep_visible, &
                                       1.0_c_float)
      elseif (col%max_x > ctx%tables(t)%inner_clip_rect(3)) then
         call ui_set_scroll_from_pos_x(ctx, col%max_x - ctx%windows(inner)%pos(1) + neighbor_width_to_keep_visible, &
                                       1.0_c_float)
      endif
      endassociate
   endif
   ! the column being resized: its width next frame
   if (ctx%tables(t)%resized_column /= -1_int32 .and. ctx%tables(t)%instance_current == ctx%tables(t)%instance_interacted) then
      associate(tb => ctx%tables(t), col => ctx%tables(t)%columns(ctx%tables(t)%resized_column))
      new_x2 = ctx%io%mouse_pos(1) - ctx%active_id_click_offset(1) + &
               im_trunc(TABLE_RESIZE_SEPARATOR_HALF_THICKNESS * ctx%current_dpi_scale)
      new_width = im_trunc(new_x2 - col%min_x - tb%cell_spacing_x1 - tb%cell_padding_x * 2.0_c_float)
      tb%resized_column_next_width = new_width
      endassociate
   endif
   ctx%tables(t)%is_active_id_in_table = ctx%active_id_is_alive /= 0_int32 .and. &
                                         .not. ctx%tables(t)%is_active_id_alive_before_table
   ! the ID stack popped, the window's data restored
   if (ctx%tables(t)%instance_current > 0_int32) call ids_pop(ctx%windows(inner)%ids)
   call ids_pop(ctx%windows(inner)%ids)
   backup_outer_max_pos = ctx%windows(outer)%cursor_max_pos
   associate(tb => ctx%tables(t), td => ctx%tables_temp(k))
   ctx%windows(inner)%work_rect = td%host_backup_work_rect
   ctx%windows(inner)%parent_work_rect = td%host_backup_parent_work_rect
   ctx%windows(inner)%skip_items = tb%host_skip_items
   ctx%windows(outer)%cursor_pos = tb%outer_rect(1:2)
   ctx%windows(outer)%item_width = td%host_backup_item_width
   ctx%windows(outer)%n_item_width = td%host_backup_item_width_stack_size
   ctx%windows(outer)%columns_offset = td%host_backup_columns_offset
   endassociate
   ! the layout in the outer window
   if (inner /= outer) then
      backup_nav_layers_active_mask = ctx%windows(inner)%nav_layers_active_mask
      ctx%windows(inner)%nav_layers_active_mask = ior(ctx%windows(inner)%nav_layers_active_mask, &
                                                      ishft(1_int32, ctx%tables(t)%nav_layer))
      ctx%windows(inner)%current_table = 0_int32
      call ui_end_child(ctx)
      ctx%windows(inner)%nav_layers_active_mask = backup_nav_layers_active_mask
   else
      ctx%windows(inner)%tree_depth = ctx%windows(inner)%tree_depth - 1_int32
      call ui_item_size(ctx, ctx%tables(t)%outer_rect(3) - ctx%tables(t)%outer_rect(1), &
                        ctx%tables(t)%outer_rect(4) - ctx%tables(t)%outer_rect(2))
      ok = ui_item_add(ctx, ctx%tables(t)%outer_rect, 0_int32)
   endif
   associate(tb => ctx%tables(t), td => ctx%tables_temp(k), owin => ctx%windows(outer), iwin => ctx%windows(inner))
   if (iand(tb%flags, ImGuiTableFlags_NoHostExtendX) /= 0_int32) then
      owin%cursor_max_pos(1) = im_max(backup_outer_max_pos(1), tb%outer_rect(1) + tb%columns_auto_fit_width)
   elseif (td%user_outer_size(1) <= 0.0_c_float) then
      outer_content_max_x = tb%outer_rect(1) + tb%columns_auto_fit_width
      decoration_size = td%angled_headers_extra_width + merge(iwin%scrollbar_sizes(1), 0.0_c_float, inner /= outer)
      owin%ideal_max_pos(1) = im_max(owin%ideal_max_pos(1), outer_content_max_x + decoration_size - td%user_outer_size(1))
      owin%cursor_max_pos(1) = im_max(backup_outer_max_pos(1), im_min(tb%outer_rect(3), outer_content_max_x + decoration_size))
   else
      owin%cursor_max_pos(1) = im_max(backup_outer_max_pos(1), tb%outer_rect(3))
   endif
   if (td%user_outer_size(2) <= 0.0_c_float) then
      if (inner == outer) then
         outer_content_size_y = inner_content_max_y - tb%inner_rect(2)
      else
         outer_content_size_y = inner_content_max_y - iwin%cursor_start_pos(2)
      endif
      outer_content_max_y = tb%outer_rect(2) + outer_content_size_y
      decoration_size = merge(iwin%scrollbar_sizes(2), 0.0_c_float, inner /= outer)
      owin%ideal_max_pos(2) = im_max(owin%ideal_max_pos(2), outer_content_max_y + decoration_size - td%user_outer_size(2))
      owin%cursor_max_pos(2) = im_max(backup_outer_max_pos(2), im_min(tb%outer_rect(4), outer_content_max_y + decoration_size))
   else
      owin%cursor_max_pos(2) = im_max(backup_outer_max_pos(2), tb%outer_rect(4))
   endif
   endassociate
   if (ctx%tables(t)%is_settings_dirty) call table_save_settings(ctx, t)
   ctx%tables(t)%is_initializing = .false.
   ! the table below, if any, current again
   ctx%tables_temp_stacked = ctx%tables_temp_stacked - 1_int32
   ctx%windows(outer)%current_table = 0_int32
   if (ctx%tables_temp_stacked > 0_int32) then
      k = ctx%tables_temp_stacked
      if (ctx%tables_temp(k)%window_id == ctx%windows(outer)%id) then
         ctx%windows(outer)%current_table = ctx%tables_temp(k)%table_index
         ctx%tables(ctx%tables_temp(k)%table_index)%temp = k
      endif
   endif
   ctx%windows(ctx%current_window)%nav_is_scroll_pushable_x = ui_current_table(ctx) == 0_int32 ! P23
   endsubroutine ui_end_table

   elemental function ceiling_f(f) result(r)
   !< `ImCeil` (`ceilf`).
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Rounded up.

   r = real(aint(f), c_float)
   if (r < f) r = r + 1.0_c_float
   endfunction ceiling_f

   ! columns

   subroutine table_init_column_defaults(tb, column_n, init_mask)
   !< `TableInitColumnDefaults(table, column, init_mask)`: width or weight, order, visibility, sort, as asked.
   type(ui_table), intent(inout) :: tb        !< Table.
   integer(int32), intent(in)    :: column_n  !< Column.
   integer(int32), intent(in)    :: init_mask !< Fields initialised (`ImGuiTableFlags` Resizable, Reorderable, ...).
   integer(int32)                :: flags     !< Column's flags.
   real(c_float)                 :: init_width_or_weight !< Width or weight given.

   associate(col => tb%columns(column_n))
   flags = col%flags
   if (iand(init_mask, ImGuiTableFlags_Resizable) /= 0_int32) then
      init_width_or_weight = col%init_stretch_weight_or_width
      if (iand(flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32 .and. init_width_or_weight > 0.0_c_float) then
         col%width_request = init_width_or_weight
      else
         col%width_request = -1.0_c_float
      endif
      if (init_width_or_weight > 0.0_c_float .and. iand(flags, ImGuiTableColumnFlags_WidthStretch) /= 0_int32) then
         col%stretch_weight = init_width_or_weight
      else
         col%stretch_weight = -1.0_c_float
      endif
      if (init_width_or_weight > 0.0_c_float) col%auto_fit_queue = 0_int32
   endif
   if (iand(init_mask, ImGuiTableFlags_Reorderable) /= 0_int32) &
      col%display_order = merge(-1_int32, column_n, iand(tb%flags, ImGuiTableFlags_Reorderable) /= 0_int32)
   if (iand(init_mask, ImGuiTableFlags_Hideable) /= 0_int32) then
      col%is_user_enabled = iand(flags, ImGuiTableColumnFlags_DefaultHide) == 0_int32
      col%is_user_enabled_next_frame = col%is_user_enabled
   endif
   if (iand(init_mask, ImGuiTableFlags_Sortable) /= 0_int32) then
      if (iand(flags, ImGuiTableColumnFlags_DefaultSort) /= 0_int32) then
         col%sort_order = 0_int32
         col%sort_direction = merge(ImGuiSortDirection_Descending, ImGuiSortDirection_Ascending, &
                                    iand(flags, ImGuiTableColumnFlags_PreferSortDescending) /= 0_int32)
      else
         col%sort_order = -1_int32
         col%sort_direction = ImGuiSortDirection_None
      endif
   endif
   endassociate
   endsubroutine table_init_column_defaults

   subroutine table_setup_column_apply(tb, idx, id, name_offset, name_len, flags_in, init_width_or_weight, user_data)
   !< `TableSetupColumnApply(table, idx, id, name_offset, flags, init_width_or_weight, user_data)`.
   type(ui_table), intent(inout) :: tb                   !< Table.
   integer(int32), intent(in)    :: idx                  !< Column.
   integer(int32), intent(in)    :: id                   !< Its ID.
   integer(int32), intent(in)    :: name_offset          !< Its name's offset (-1: none).
   integer(int32), intent(in)    :: name_len             !< Its name's length.
   integer(int32), intent(in)    :: flags_in             !< Flags given.
   real(c_float),  intent(in)    :: init_width_or_weight !< Width or weight given.
   integer(int32), intent(in)    :: user_data            !< User data.
   integer(int32)                :: flags                !< Flags.

   flags = flags_in
   if (tb%is_default_sizing_policy .and. iand(flags, ImGuiTableColumnFlags_WidthMask_) == 0_int32 .and. &
       iand(flags, ImGuiTableFlags_ScrollX) == 0_int32) then
      if (init_width_or_weight > 0.0_c_float) return ! Dear ImGui's usage error: a width or weight needs a policy
   endif
   if (iand(flags, ImGuiTableColumnFlags_WidthMask_) == 0_int32 .and. init_width_or_weight > 0.0_c_float) then
      if (iand(tb%flags, ImGuiTableFlags_SizingMask_) == ImGuiTableFlags_SizingFixedFit .or. &
          iand(tb%flags, ImGuiTableFlags_SizingMask_) == ImGuiTableFlags_SizingFixedSame) &
         flags = ior(flags, ImGuiTableColumnFlags_WidthFixed)
   endif
   if (iand(flags, ImGuiTableColumnFlags_AngledHeader) /= 0_int32) then
      flags = ior(flags, ImGuiTableColumnFlags_NoHeaderLabel)
      tb%angled_headers_count = tb%angled_headers_count + 1_int32
   endif
   call table_setup_column_flags(tb, idx, flags)
   tb%columns(idx)%id = id
   tb%columns(idx)%user_data = user_data
   tb%columns(idx)%name_offset = name_offset
   tb%columns(idx)%name_len = name_len
   tb%columns(idx)%init_stretch_weight_or_width = init_width_or_weight
   endsubroutine table_setup_column_apply

   subroutine ui_table_setup_column(ctx, label, flags, init_width_or_weight, user_id)
   !< `TableSetupColumn(label, flags, init_width_or_weight, user_id)`: the next column declared (before the first row).
   type(ui_context), intent(inout)        :: ctx                  !< Context.
   character(len=*), intent(in)           :: label                !< Label (its ID: the label hashed whole).
   integer(int32),   intent(in), optional :: flags                !< `ImGuiTableColumnFlags` (default 0).
   real(c_float),    intent(in), optional :: init_width_or_weight !< Width or weight (default 0: none).
   integer(int32),   intent(in), optional :: user_id              !< User data (default 0).
   integer(int32)                         :: t, k, f, ud          !< Table, level, flags, user data.
   integer(int32)                         :: name_offset, name_len, column_id, column_idx !< Name, ID, column.
   real(c_float)                          :: iw                   !< Width or weight.
   character(len=:), allocatable          :: grown                !< Names grown.
   type(ui_table_reconcile), allocatable  :: more(:)              !< Requests grown.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (ctx%tables(t)%decl_columns_count >= ctx%tables(t)%columns_count) return
   if (ctx%tables(t)%is_layout_locked) return
   f = 0_int32
   if (present(flags)) f = flags
   iw = 0.0_c_float
   if (present(init_width_or_weight)) iw = init_width_or_weight
   ud = 0_int32
   if (present(user_id)) ud = user_id
   k = ctx%tables(t)%temp
   associate(tb => ctx%tables(t))
   name_offset = -1_int32
   name_len = 0_int32
   column_id = 0_int32
   if (len(label) > 0) then
      if (label(1:1) /= char(0)) then
         name_len = len(label, kind=int32)
         if (index(label, char(0)) > 0) name_len = index(label, char(0), kind=int32) - 1_int32
         if (tb%names_len + name_len > len(tb%names, kind=int32)) then
            allocate(character(len=max(2_int32 * len(tb%names, kind=int32), tb%names_len + name_len)) :: grown)
            grown(1:tb%names_len) = tb%names(1:tb%names_len)
            tb%names = grown ! not move_alloc: nvfortran loses the length (#21)
            deallocate(grown)
         endif
         name_offset = tb%names_len
         tb%names(tb%names_len + 1_int32:tb%names_len + name_len) = label(1:name_len)
         tb%names_len = tb%names_len + name_len
         column_id = ui_hash_str(label, 0_int32)
      endif
   endif
   column_idx = tb%decl_columns_count
   tb%decl_columns_count = tb%decl_columns_count + 1_int32
   if (.not. tb%is_reconcile_mode .and. tb%columns(column_idx)%id /= column_id .and. .not. tb%is_new_table) &
      tb%is_reconcile_mode = .true.
   if (.not. tb%is_reconcile_mode) then
      call table_setup_column_apply(tb, column_idx, column_id, name_offset, name_len, f, iw, ud)
      tb%columns(column_idx)%is_need_reconcile_src = .false.
      tb%columns(column_idx)%is_need_reconcile_dst = .false.
      if (ctx%tables_temp(k)%has_old_columns) then
         if (column_idx <= ubound(ctx%tables_temp(k)%old_columns, 1)) &
            ctx%tables_temp(k)%old_columns(column_idx)%is_need_reconcile_src = .false.
      endif
      return
   endif
   endassociate
   associate(td => ctx%tables_temp(k))
   if (.not. allocated(td%reconcile)) allocate(td%reconcile(max(4_int32, ctx%tables(t)%columns_count)))
   if (td%n_reconcile >= size(td%reconcile, kind=int32)) then
      allocate(more(2_int32 * size(td%reconcile, kind=int32)))
      more(1:td%n_reconcile) = td%reconcile(1:td%n_reconcile)
      call move_alloc(more, td%reconcile)
   endif
   td%n_reconcile = td%n_reconcile + 1_int32
   td%reconcile(td%n_reconcile) = ui_table_reconcile(id=column_id, name_offset=name_offset, name_len=name_len, flags=f, &
                                                     init_width_or_weight=iw, user_data=ud, column_new_idx=column_idx, &
                                                     column_old_idx=-1_int32)
   endassociate
   ctx%tables(t)%columns(column_idx)%name_offset = name_offset
   ctx%tables(t)%columns(column_idx)%name_len = name_len
   ctx%tables(t)%columns(column_idx)%is_need_reconcile_src = .true.
   ctx%tables(t)%columns(column_idx)%is_need_reconcile_dst = .true.
   endsubroutine ui_table_setup_column

   subroutine table_reconcile_columns(ctx, t)
   !< `TableReconcileColumns(table)`: the columns declared matched with the previous frame's, by ID then in order.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: t      !< Table.
   integer(int32)                  :: k, r, s, dst_idx, matches, lo, hi !< Level, request, source, counters, bounds.
   logical                         :: use_old !< The sources are the old columns (the count changed).

   k = ctx%tables(t)%temp
   use_old = ctx%tables_temp(k)%has_old_columns
   associate(td => ctx%tables_temp(k), tb => ctx%tables(t))
   if (use_old) then
      lo = lbound(td%old_columns, 1)
      hi = ubound(td%old_columns, 1)
   else
      lo = 0_int32
      hi = tb%columns_count - 1_int32
   endif
   matches = 0_int32
   do r = 1_int32, td%n_reconcile
      if (td%reconcile(r)%id == 0_int32) cycle
      do s = lo, hi
         if (src_id(s) == td%reconcile(r)%id .and. src_need(s)) then
            call set_src_need(s, .false.)
            tb%columns(td%reconcile(r)%column_new_idx)%is_need_reconcile_dst = .false.
            td%reconcile(r)%column_old_idx = s
            td%reconcile(r)%column_old_data = src_col(s)
            matches = matches + 1_int32
            exit
         endif
      enddo
   enddo
   dst_idx = 1_int32
   if (matches /= td%n_reconcile) then
      do s = lo, hi
         if (.not. src_need(s)) cycle
         do while (dst_idx <= td%n_reconcile)
            if (td%reconcile(dst_idx)%column_old_idx == -1_int32) exit
            dst_idx = dst_idx + 1_int32
         enddo
         if (dst_idx > td%n_reconcile) exit
         call set_src_need(s, .false.)
         tb%columns(td%reconcile(dst_idx)%column_new_idx)%is_need_reconcile_dst = .false.
         td%reconcile(dst_idx)%column_old_idx = s
         td%reconcile(dst_idx)%column_old_data = src_col(s)
      enddo
   endif
   do r = 1_int32, td%n_reconcile
      if (td%reconcile(r)%column_old_idx == -1_int32) then
         tb%columns(td%reconcile(r)%column_new_idx) = ui_table_column()
      else
         tb%columns(td%reconcile(r)%column_new_idx) = td%reconcile(r)%column_old_data
      endif
      call table_setup_column_apply(tb, td%reconcile(r)%column_new_idx, td%reconcile(r)%id, td%reconcile(r)%name_offset, &
                                    td%reconcile(r)%name_len, td%reconcile(r)%flags, td%reconcile(r)%init_width_or_weight, &
                                    td%reconcile(r)%user_data)
   enddo
   call table_fix_display_order(tb)
   tb%is_settings_dirty = .true.
   tb%is_reconcile_mode = .false.
   td%n_reconcile = 0_int32
   endassociate

   contains
      function src_id(s) result(id)
      !< The source column's ID.
      integer(int32), intent(in) :: s  !< Source.
      integer(int32)             :: id !< ID.

      if (use_old) then
         id = ctx%tables_temp(k)%old_columns(s)%id
      else
         id = ctx%tables(t)%columns(s)%id
      endif
      endfunction src_id

      function src_need(s) result(need)
      !< The source column still to match.
      integer(int32), intent(in) :: s    !< Source.
      logical                    :: need !< To match.

      if (use_old) then
         need = ctx%tables_temp(k)%old_columns(s)%is_need_reconcile_src
      else
         need = ctx%tables(t)%columns(s)%is_need_reconcile_src
      endif
      endfunction src_need

      subroutine set_src_need(s, need)
      !< The source column's state set.
      integer(int32), intent(in) :: s    !< Source.
      logical,        intent(in) :: need !< To match.

      if (use_old) then
         ctx%tables_temp(k)%old_columns(s)%is_need_reconcile_src = need
      else
         ctx%tables(t)%columns(s)%is_need_reconcile_src = need
      endif
      endsubroutine set_src_need

      function src_col(s) result(col)
      !< The source column.
      integer(int32), intent(in) :: s   !< Source.
      type(ui_table_column)      :: col !< Column.

      if (use_old) then
         col = ctx%tables_temp(k)%old_columns(s)
      else
         col = ctx%tables(t)%columns(s)
      endif
      endfunction src_col
   endsubroutine table_reconcile_columns

   subroutine ui_table_setup_scroll_freeze(ctx, columns, rows)
   !< `TableSetupScrollFreeze(columns, rows)`: the columns (with ScrollX) and rows (with ScrollY) kept in view.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: columns !< Columns frozen at the left.
   integer(int32),   intent(in)    :: rows    !< Rows frozen at the top (0 to 127).
   integer(int32)                  :: t       !< Table.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   associate(tb => ctx%tables(t), iwin => ctx%windows(ctx%tables(t)%inner_window))
   tb%freeze_columns_request = 0_int32
   if (iand(tb%flags, ImGuiTableFlags_ScrollX) /= 0_int32) tb%freeze_columns_request = min(columns, tb%columns_count)
   tb%freeze_columns_count = merge(tb%freeze_columns_request, 0_int32, iwin%scroll(1) /= 0.0_c_float)
   tb%freeze_rows_request = merge(rows, 0_int32, iand(tb%flags, ImGuiTableFlags_ScrollY) /= 0_int32)
   tb%freeze_rows_count = merge(tb%freeze_rows_request, 0_int32, iwin%scroll(2) /= 0.0_c_float)
   tb%is_unfrozen_rows = tb%freeze_rows_count == 0_int32
   endassociate
   endsubroutine ui_table_setup_scroll_freeze

   ! accessors

   pure function ui_table_get_column_count(ctx) result(n)
   !< `TableGetColumnCount()` (0 outside a table).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: n   !< Columns.
   integer(int32)               :: t   !< Table.

   n = 0_int32
   t = ui_current_table(ctx)
   if (t > 0_int32) n = ctx%tables(t)%columns_count
   endfunction ui_table_get_column_count

   function ui_table_get_column_name(ctx, column_n) result(name)
   !< `TableGetColumnName(column_n)`: the label declared (the current column for -1; empty: none).
   type(ui_context), intent(in)  :: ctx      !< Context.
   integer(int32),   intent(in)  :: column_n !< Column (-1: the current one).
   character(len=:), allocatable :: name     !< Its label.
   integer(int32)                :: t, c, a, b !< Table, column, name's bounds.

   name = ''
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   c = column_n
   if (c < 0_int32) c = ctx%tables(t)%current_column
   call column_name_bounds(ctx%tables(t), c, a, b)
   if (b >= a) name = ctx%tables(t)%names(a:b)
   endfunction ui_table_get_column_name

   pure subroutine column_name_bounds(tb, column_n, a, b)
   !< `TableGetColumnName(table, column_n)`: the name's place in the table's names (`b < a`: empty).
   type(ui_table), intent(in)  :: tb       !< Table.
   integer(int32), intent(in)  :: column_n !< Column.
   integer(int32), intent(out) :: a, b     !< First and last characters.

   a = 1_int32
   b = 0_int32
   if (.not. tb%is_layout_locked .and. column_n >= tb%decl_columns_count) return
   if (tb%columns(column_n)%name_offset == -1_int32) return
   a = tb%columns(column_n)%name_offset + 1_int32
   b = tb%columns(column_n)%name_offset + tb%columns(column_n)%name_len
   endsubroutine column_name_bounds

   subroutine ui_table_set_column_enabled(ctx, column_n, enabled)
   !< `TableSetColumnEnabled(column_n, enabled)`: a column shown or hidden from the next frame (a hideable table).
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: column_n !< Column (-1: the current one).
   logical,          intent(in)    :: enabled  !< Shown.
   integer(int32)                  :: t, c     !< Table, column.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   c = column_n
   if (c < 0_int32) c = ctx%tables(t)%current_column
   ctx%tables(t)%columns(c)%is_user_enabled_next_frame = enabled
   endsubroutine ui_table_set_column_enabled

   pure function ui_table_get_column_flags(ctx, column_n) result(flags)
   !< `TableGetColumnFlags(column_n)`: the column's flags with its status (the current column for -1; the count: the
   !< space past the last column, hovered or not).
   type(ui_context), intent(in) :: ctx      !< Context.
   integer(int32),   intent(in) :: column_n !< Column.
   integer(int32)               :: flags    !< Flags.
   integer(int32)               :: t, c     !< Table, column.

   flags = ImGuiTableColumnFlags_None
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   c = column_n
   if (c < 0_int32) c = ctx%tables(t)%current_column
   if (c == ctx%tables(t)%columns_count) then
      if (ctx%tables(t)%hovered_column_body == c) flags = ImGuiTableColumnFlags_IsHovered
      return
   endif
   flags = ctx%tables(t)%columns(c)%flags
   endfunction ui_table_get_column_flags

   pure function ui_table_get_hovered_column(ctx) result(c)
   !< `TableGetHoveredColumn()`: -1 not over the table, the count past the last column.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: c   !< Column.
   integer(int32)               :: t   !< Table.

   c = -1_int32
   t = ui_current_table(ctx)
   if (t > 0_int32) c = ctx%tables(t)%hovered_column_body
   endfunction ui_table_get_hovered_column

   pure function ui_table_get_hovered_row(ctx) result(r)
   !< `TableGetHoveredRow()`: the row hovered last frame (-1: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: r   !< Row.
   integer(int32)               :: t   !< Table.

   r = -1_int32
   t = ui_current_table(ctx)
   if (t > 0_int32) r = ctx%tables(t)%instances(ctx%tables(t)%instance_current)%hovered_row_last
   endfunction ui_table_get_hovered_row

   pure function ui_table_get_row_index(ctx) result(r)
   !< `TableGetRowIndex()`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: r   !< Row.
   integer(int32)               :: t   !< Table.

   r = 0_int32
   t = ui_current_table(ctx)
   if (t > 0_int32) r = ctx%tables(t)%current_row
   endfunction ui_table_get_row_index

   pure function ui_table_get_column_index(ctx) result(c)
   !< `TableGetColumnIndex()`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: c   !< Column.
   integer(int32)               :: t   !< Table.

   c = 0_int32
   t = ui_current_table(ctx)
   if (t > 0_int32) c = ctx%tables(t)%current_column
   endfunction ui_table_get_column_index

   ! rows and columns

   subroutine ui_table_next_row(ctx, row_flags, row_min_height)
   !< `TableNextRow(row_flags, row_min_height)`: a new row (the layout on the first one).
   type(ui_context), intent(inout)        :: ctx            !< Context.
   integer(int32),   intent(in), optional :: row_flags      !< `ImGuiTableRowFlags` (default 0).
   real(c_float),    intent(in), optional :: row_min_height !< Minimum height (default 0).
   integer(int32)                         :: t              !< Table.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (.not. ctx%tables(t)%is_layout_locked) call table_update_layout(ctx, t)
   if (ctx%tables(t)%is_inside_row) call ui_table_end_row(ctx, t)
   associate(tb => ctx%tables(t))
   tb%last_row_flags = tb%row_flags
   tb%row_flags = 0_int32
   if (present(row_flags)) tb%row_flags = row_flags
   tb%row_cell_padding_y = ctx%style%cell_padding(2)
   tb%row_min_height = 0.0_c_float
   if (present(row_min_height)) tb%row_min_height = row_min_height
   endassociate
   call ui_table_begin_row(ctx, t)
   associate(tb => ctx%tables(t))
   tb%row_pos_y2 = tb%row_pos_y2 + tb%row_cell_padding_y * 2.0_c_float
   tb%row_pos_y2 = im_max(tb%row_pos_y2, tb%row_pos_y1 + tb%row_min_height)
   ctx%windows(tb%inner_window)%skip_items = .true.
   endassociate
   endsubroutine ui_table_next_row

   function ui_table_set_column_index(ctx, column_n) result(visible)
   !< `TableSetColumnIndex(column_n)`: into a cell of the current row; true when its contents are wanted.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: column_n !< Column (0-based).
   logical                         :: visible  !< The column requests output.
   integer(int32)                  :: t        !< Table.

   visible = .false.
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (ctx%tables(t)%current_column /= column_n) then
      if (ctx%tables(t)%current_column /= -1_int32) call ui_table_end_cell(ctx, t)
      if (column_n < 0_int32 .or. column_n >= ctx%tables(t)%columns_count) return
      call ui_table_begin_cell(ctx, t, column_n)
   endif
   visible = ctx%tables(t)%columns(column_n)%is_request_output
   endfunction ui_table_set_column_index

   function ui_table_next_column(ctx) result(visible)
   !< `TableNextColumn()`: into the next cell (a new row past the last one); true when its contents are wanted.
   type(ui_context), intent(inout) :: ctx     !< Context.
   logical                         :: visible !< The column requests output.
   integer(int32)                  :: t       !< Table.

   visible = .false.
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (ctx%tables(t)%is_inside_row .and. ctx%tables(t)%current_column + 1_int32 < ctx%tables(t)%columns_count) then
      if (ctx%tables(t)%current_column /= -1_int32) call ui_table_end_cell(ctx, t)
      call ui_table_begin_cell(ctx, t, ctx%tables(t)%current_column + 1_int32)
   else
      call ui_table_next_row(ctx)
      call ui_table_begin_cell(ctx, t, 0_int32)
   endif
   visible = ctx%tables(t)%columns(ctx%tables(t)%current_column)%is_request_output
   endfunction ui_table_next_column

   ! widths

   pure function table_calc_max_column_width(tb, column_n) result(max_width)
   !< `TableCalcMaxColumnWidth(table, column_n)`: the widest the column can be at its place.
   type(ui_table), intent(in) :: tb        !< Table.
   integer(int32), intent(in) :: column_n  !< Column.
   real(c_float)              :: max_width !< Width.
   real(c_float)              :: min_column_distance !< A column's least width with its spacing.

   max_width = FLT_MAX
   min_column_distance = tb%min_column_width + tb%cell_padding_x * 2.0_c_float + tb%cell_spacing_x1 + tb%cell_spacing_x2
   associate(col => tb%columns(column_n))
   if (iand(tb%flags, ImGuiTableFlags_ScrollX) /= 0_int32) then
      if (col%display_order < tb%freeze_columns_request) then
         max_width = (tb%inner_clip_rect(3) - real(tb%freeze_columns_request - col%display_order, c_float) * &
                      min_column_distance) - col%min_x
         max_width = max_width - tb%outer_padding_x - tb%cell_padding_x - tb%cell_spacing_x2
      endif
   elseif (iand(tb%flags, ImGuiTableFlags_NoKeepColumnsVisible) == 0_int32) then
      max_width = tb%work_rect(3) - real(tb%columns_enabled_count - col%index_within_enabled_set - 1_int32, c_float) * &
                  min_column_distance - col%min_x
      max_width = max_width - tb%cell_spacing_x2
      max_width = max_width - tb%cell_padding_x * 2.0_c_float
      max_width = max_width - tb%outer_padding_x
   endif
   endassociate
   endfunction table_calc_max_column_width

   pure function table_get_column_width_auto(tb, column_n) result(width_auto)
   !< `TableGetColumnWidthAuto(table, column)`: the width that shows the column's contents whole (and its header's).
   type(ui_table), intent(in) :: tb         !< Table.
   integer(int32), intent(in) :: column_n   !< Column.
   real(c_float)              :: width_auto !< Width.
   real(c_float)              :: content_width_body, content_width_headers !< Contents' widths.

   associate(col => tb%columns(column_n))
   content_width_body = im_max(col%content_max_x_frozen, col%content_max_x_unfrozen) - col%work_min_x
   content_width_headers = col%content_max_x_headers_ideal - col%work_min_x
   width_auto = content_width_body
   if (iand(col%flags, ImGuiTableColumnFlags_NoHeaderWidth) == 0_int32) width_auto = im_max(width_auto, content_width_headers)
   if (iand(col%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32 .and. col%init_stretch_weight_or_width > 0.0_c_float) then
      if (iand(tb%flags, ImGuiTableFlags_Resizable) == 0_int32 .or. iand(col%flags, ImGuiTableColumnFlags_NoResize) /= 0_int32) &
         width_auto = col%init_stretch_weight_or_width
   endif
   width_auto = im_max(width_auto, tb%min_column_width)
   endassociate
   endfunction table_get_column_width_auto

   subroutine ui_table_set_column_width(ctx, column_n, width)
   !< `TableSetColumnWidth(column_n, width)`: a column's inner width (before the layout).
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: column_n !< Column.
   real(c_float),    intent(in)    :: width    !< Width [pixels].
   integer(int32)                  :: t        !< Table.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (ctx%tables(t)%is_layout_locked) return
   call table_set_column_width(ctx, t, column_n, width)
   endsubroutine ui_table_set_column_width

   subroutine table_set_column_width(ctx, t, column_n, width)
   !< `TableSetColumnWidth` on a table: Dear ImGui's resize rules between fixed and stretched neighbours.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: t        !< Table.
   integer(int32),   intent(in)    :: column_n !< Column.
   real(c_float),    intent(in)    :: width    !< Width [pixels].
   integer(int32)                  :: c1       !< The neighbour (-1: none).
   real(c_float)                   :: column_0_width, column_1_width, min_width, max_width !< Widths.

   associate(tb => ctx%tables(t), col0 => ctx%tables(t)%columns(column_n))
   column_0_width = width
   min_width = tb%min_column_width
   max_width = im_max(min_width, col0%width_max)
   column_0_width = im_clamp(column_0_width, min_width, max_width)
   if (col0%width_given == column_0_width .or. col0%width_request == column_0_width) return
   c1 = col0%next_enabled_column
   if (iand(col0%flags, ImGuiTableColumnFlags_WidthFixed) /= 0_int32) then
      if (c1 == -1_int32) then
         col0%width_request = column_0_width
         tb%is_settings_dirty = .true.
         return
      elseif (tb%left_most_stretched_column == -1_int32) then
         col0%width_request = column_0_width
         tb%is_settings_dirty = .true.
         return
      elseif (tb%columns(tb%left_most_stretched_column)%display_order >= col0%display_order) then
         col0%width_request = column_0_width
         tb%is_settings_dirty = .true.
         return
      endif
   endif
   if (c1 == -1_int32) c1 = col0%prev_enabled_column
   if (c1 == -1_int32) return
   column_1_width = im_max(tb%columns(c1)%width_request - (column_0_width - col0%width_request), min_width)
   column_0_width = col0%width_request + tb%columns(c1)%width_request - column_1_width
   col0%width_request = column_0_width
   tb%columns(c1)%width_request = column_1_width
   if (iand(ior(col0%flags, tb%columns(c1)%flags), ImGuiTableColumnFlags_WidthStretch) /= 0_int32) &
      call table_update_columns_weight_from_width(tb)
   tb%is_settings_dirty = .true.
   endassociate
   endsubroutine table_set_column_width

   pure subroutine table_set_column_width_auto_single(tb, column_n)
   !< `TableSetColumnWidthAutoSingle(table, column_n)`: the column auto-fit (on the next two frames).
   type(ui_table), intent(inout) :: tb       !< Table.
   integer(int32), intent(in)    :: column_n !< Column.

   if (.not. tb%columns(column_n)%is_enabled) return
   tb%columns(column_n)%cannot_skip_items_queue = 1_int32
   tb%auto_fit_single_column = column_n
   endsubroutine table_set_column_width_auto_single

   pure subroutine table_set_column_width_auto_all(tb)
   !< `TableSetColumnWidthAutoAll(table)`: every column auto-fit.
   type(ui_table), intent(inout) :: tb !< Table.
   integer(int32)                :: n  !< Column.

   do n = 0_int32, tb%columns_count - 1_int32
      if (.not. tb%columns(n)%is_enabled .and. iand(tb%columns(n)%flags, ImGuiTableColumnFlags_WidthStretch) == 0_int32) cycle
      tb%columns(n)%cannot_skip_items_queue = 1_int32
      tb%columns(n)%auto_fit_queue = 2_int32
   enddo
   endsubroutine table_set_column_width_auto_all

   pure subroutine table_update_columns_weight_from_width(tb)
   !< `TableUpdateColumnsWeightFromWidth(table)`: the stretched columns' weights from their widths.
   type(ui_table), intent(inout) :: tb !< Table.
   real(c_float)                 :: visible_weight, visible_width !< Sums.
   integer(int32)                :: n  !< Column.

   visible_weight = 0.0_c_float
   visible_width = 0.0_c_float
   do n = 0_int32, tb%columns_count - 1_int32
      if (.not. tb%columns(n)%is_enabled .or. iand(tb%columns(n)%flags, ImGuiTableColumnFlags_WidthStretch) == 0_int32) cycle
      visible_weight = visible_weight + tb%columns(n)%stretch_weight
      visible_width = visible_width + tb%columns(n)%width_request
   enddo
   do n = 0_int32, tb%columns_count - 1_int32
      if (.not. tb%columns(n)%is_enabled .or. iand(tb%columns(n)%flags, ImGuiTableColumnFlags_WidthStretch) == 0_int32) cycle
      tb%columns(n)%stretch_weight = (tb%columns(n)%width_request / visible_width) * visible_weight
   enddo
   endsubroutine table_update_columns_weight_from_width

   ! drawing

   subroutine table_setup_draw_channels(ctx, t)
   !< `TableSetupDrawChannels(table)`: the splitter's channels (backgrounds, a column's frozen and unfrozen ones, the
   !< dummy one of hidden columns), the background clip rects.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: freeze_row_multiplier, channels_for_row, channels_for_bg, channels_for_dummy !< ...
   integer(int32)                  :: channels_total, draw_channel_current, column_n !< Channels, column.
   logical                         :: masks_differ !< The visible and enabled masks differ.

   associate(tb => ctx%tables(t))
   freeze_row_multiplier = merge(2_int32, 1_int32, tb%freeze_rows_count > 0_int32)
   channels_for_row = merge(1_int32, tb%columns_enabled_count, iand(tb%flags, ImGuiTableFlags_NoClip) /= 0_int32)
   channels_for_bg = 1_int32 + 1_int32 * freeze_row_multiplier
   masks_differ = any(tb%visible_mask_by_index .neqv. tb%enabled_mask_by_index)
   channels_for_dummy = merge(1_int32, 0_int32, tb%columns_enabled_count < tb%columns_count .or. masks_differ)
   channels_total = channels_for_bg + (channels_for_row * freeze_row_multiplier) + channels_for_dummy
   call ui_splitter_split(ctx%tables_temp(tb%temp)%draw_splitter, ctx%windows(tb%inner_window)%draw_list, &
                          channels_total)
   tb%dummy_draw_channel = merge(channels_total - 1_int32, -1_int32, channels_for_dummy > 0_int32)
   tb%bg2_draw_channel_current = TABLE_DRAW_CHANNEL_BG2_FROZEN
   tb%bg2_draw_channel_unfrozen = merge(2_int32 + channels_for_row, TABLE_DRAW_CHANNEL_BG2_FROZEN, &
                                        tb%freeze_rows_count > 0_int32)
   draw_channel_current = 2_int32
   do column_n = 0_int32, tb%columns_count - 1_int32
      associate(col => tb%columns(column_n))
      if (col%is_visible_x .and. col%is_visible_y) then
         col%draw_channel_frozen = draw_channel_current
         col%draw_channel_unfrozen = draw_channel_current + merge(channels_for_row + 1_int32, 0_int32, &
                                                                  tb%freeze_rows_count > 0_int32)
         if (iand(tb%flags, ImGuiTableFlags_NoClip) == 0_int32) draw_channel_current = draw_channel_current + 1_int32
      else
         col%draw_channel_frozen = tb%dummy_draw_channel
         col%draw_channel_unfrozen = tb%dummy_draw_channel
      endif
      col%draw_channel_current = col%draw_channel_frozen
      endassociate
   enddo
   tb%bg_clip_rect = tb%inner_clip_rect
   tb%bg0_clip_rect_for_draw_cmd = ctx%windows(tb%outer_window)%clip_rect
   tb%bg2_clip_rect_for_draw_cmd = tb%host_clip_rect
   if (iand(tb%flags, ImGuiTableFlags_NoHostExtendX) /= 0_int32) &
      tb%bg2_clip_rect_for_draw_cmd(3) = im_min(tb%bg2_clip_rect_for_draw_cmd(3), tb%bg_clip_rect(3))
   if (iand(tb%flags, ImGuiTableFlags_NoHostExtendY) /= 0_int32) &
      tb%bg2_clip_rect_for_draw_cmd(4) = im_min(tb%bg2_clip_rect_for_draw_cmd(4), tb%bg_clip_rect(4))
   endassociate
   endsubroutine table_setup_draw_channels

   subroutine table_merge_draw_channels(ctx, t)
   !< `TableMergeDrawChannels(table)`: the channels of the columns whose contents stayed in their clip rect grouped (up
   !< to four groups: frozen or not, by rows and by columns), each group's channels given one clip rect and put next
   !< to each other, so that the splitter's merge fuses their commands.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32), parameter       :: LEADING_DRAW_CHANNELS = 2_int32 !< Channels 0 and 1 stay.
   real(c_float)                   :: group_clip(4, 0:3)       !< The groups' clip rects.
   integer(int32)                  :: group_count(0:3)         !< The groups' channels.
   logical, allocatable            :: group_mask(:,:)          !< The groups' channels (0:channels - 1, 0:3).
   logical, allocatable            :: remaining_mask(:)        !< The channels not grouped.
   integer(int32), allocatable     :: order(:)                 !< The channels' new order (places).
   integer(int32)                  :: merge_group_mask, column_n, sub_n, sub_count, channel_no, merge_group_n !< ...
   integer(int32)                  :: k, nch, n, cnt, remaining_count, no !< Level, channels, counters.
   real(c_float)                   :: content_max_x, merge_clip_rect(4), host_rect(4) !< Geometry.
   logical                         :: has_freeze_v, has_freeze_h !< Frozen rows, columns.

   k = ctx%tables(t)%temp
   has_freeze_v = ctx%tables(t)%freeze_rows_count > 0_int32
   has_freeze_h = ctx%tables(t)%freeze_columns_count > 0_int32
   nch = ctx%tables_temp(k)%draw_splitter%nch
   allocate(group_mask(0:nch - 1_int32, 0:3), remaining_mask(0:nch - 1_int32), order(max(1_int32, nch - 2_int32)))
   group_mask = .false.
   remaining_mask = .false.
   group_count = 0_int32
   group_clip = 0.0_c_float
   merge_group_mask = 0_int32
   ! 1. the channels that can be merged
   associate(tb => ctx%tables(t), sp => ctx%tables_temp(k)%draw_splitter, &
             l => ctx%windows(ctx%tables(t)%inner_window)%draw_list)
   do column_n = 0_int32, tb%columns_count - 1_int32
      if (.not. tb%visible_mask_by_index(column_n)) cycle
      associate(col => tb%columns(column_n))
      sub_count = merge(2_int32, 1_int32, has_freeze_v)
      do sub_n = 0_int32, sub_count - 1_int32
         channel_no = merge(col%draw_channel_frozen, col%draw_channel_unfrozen, sub_n == 0_int32)
         associate(c => l%ch(sp%map(channel_no + 1_int32))%cmd)
         if (c%n > 0_int32) then
            if (c%count(c%n) == 0_int32 .and. c%callback(c%n) == RENDER_DRAW) c%n = c%n - 1_int32
         endif
         if (c%n /= 1_int32) cycle
         if (iand(col%flags, ImGuiTableColumnFlags_NoClip) == 0_int32) then
            if (.not. has_freeze_v) then
               content_max_x = im_max(col%content_max_x_unfrozen, col%content_max_x_headers_used)
            elseif (sub_n == 0_int32) then
               content_max_x = im_max(col%content_max_x_frozen, col%content_max_x_headers_used)
            else
               content_max_x = col%content_max_x_unfrozen
            endif
            if (content_max_x > col%clip_rect(3)) cycle
         endif
         merge_group_n = merge(0_int32, 1_int32, has_freeze_h .and. column_n < tb%freeze_columns_count) + &
                         merge(0_int32, 2_int32, has_freeze_v .and. sub_n == 0_int32)
         if (group_count(merge_group_n) == 0_int32) group_clip(:, merge_group_n) = [FLT_MAX, FLT_MAX, -FLT_MAX, -FLT_MAX]
         group_mask(channel_no, merge_group_n) = .true.
         group_count(merge_group_n) = group_count(merge_group_n) + 1_int32
         if (group_clip(1, merge_group_n) > c%clip(1, 1)) group_clip(1, merge_group_n) = c%clip(1, 1)
         if (group_clip(2, merge_group_n) > c%clip(2, 1)) group_clip(2, merge_group_n) = c%clip(2, 1)
         if (group_clip(3, merge_group_n) < c%clip(3, 1)) group_clip(3, merge_group_n) = c%clip(3, 1)
         if (group_clip(4, merge_group_n) < c%clip(4, 1)) group_clip(4, merge_group_n) = c%clip(4, 1)
         merge_group_mask = ior(merge_group_mask, ishft(1_int32, merge_group_n))
         endassociate
      enddo
      col%draw_channel_current = -1_int32
      endassociate
   enddo
   ! 2. the channels rewritten in order
   if (merge_group_mask /= 0_int32) then
      remaining_mask(LEADING_DRAW_CHANNELS:sp%nch - 1_int32) = .true.
      remaining_mask(tb%bg2_draw_channel_unfrozen) = .false.
      remaining_count = sp%nch - merge(LEADING_DRAW_CHANNELS + 1_int32, LEADING_DRAW_CHANNELS, has_freeze_v)
      host_rect = tb%host_clip_rect
      no = 0_int32
      do merge_group_n = 0_int32, 3_int32
         cnt = group_count(merge_group_n)
         if (cnt /= 0_int32) then
            merge_clip_rect = group_clip(:, merge_group_n)
            if (iand(merge_group_n, 1_int32) == 0_int32 .or. .not. has_freeze_h) &
               merge_clip_rect(1) = im_min(merge_clip_rect(1), host_rect(1))
            if (iand(merge_group_n, 2_int32) == 0_int32 .or. .not. has_freeze_v) &
               merge_clip_rect(2) = im_min(merge_clip_rect(2), host_rect(2))
            if (iand(merge_group_n, 1_int32) /= 0_int32 .and. iand(tb%flags, ImGuiTableFlags_NoHostExtendX) == 0_int32) &
               merge_clip_rect(3) = im_max(merge_clip_rect(3), host_rect(3))
            if (iand(merge_group_n, 2_int32) /= 0_int32 .and. iand(tb%flags, ImGuiTableFlags_NoHostExtendY) == 0_int32) &
               merge_clip_rect(4) = im_max(merge_clip_rect(4), host_rect(4))
            remaining_count = remaining_count - cnt
            do n = 0_int32, sp%nch - 1_int32
               if (group_mask(n, merge_group_n)) remaining_mask(n) = .false.
            enddo
            n = 0_int32
            do while (n < sp%nch .and. cnt /= 0_int32)
               if (group_mask(n, merge_group_n)) then
                  group_mask(n, merge_group_n) = .false.
                  cnt = cnt - 1_int32
                  l%ch(sp%map(n + 1_int32))%cmd%clip(:, 1) = merge_clip_rect
                  no = no + 1_int32
                  order(no) = n + 1_int32
               endif
               n = n + 1_int32
            enddo
         endif
         if (merge_group_n == 1_int32 .and. has_freeze_v) then
            no = no + 1_int32
            order(no) = tb%bg2_draw_channel_unfrozen + 1_int32
         endif
      enddo
      n = 0_int32
      do while (n < sp%nch .and. remaining_count /= 0_int32)
         if (remaining_mask(n)) then
            no = no + 1_int32
            order(no) = n + 1_int32
            remaining_count = remaining_count - 1_int32
         endif
         n = n + 1_int32
      enddo
      call ui_splitter_reorder(sp, LEADING_DRAW_CHANNELS + 1_int32, order(1:no))
   endif
   endassociate
   endsubroutine table_merge_draw_channels

   function table_get_column_border_col(ctx, t, order_n, column_n) result(col)
   !< `TableGetColumnBorderCol(table, order_n, column_n)`: a vertical border's colour.
   type(ui_context), intent(in) :: ctx      !< Context.
   integer(int32),   intent(in) :: t        !< Table.
   integer(int32),   intent(in) :: order_n  !< Display order.
   integer(int32),   intent(in) :: column_n !< Column.
   integer(c_int32_t)           :: col      !< Colour.
   logical                      :: is_hovered, is_resized, is_frozen_separator !< States.

   associate(tb => ctx%tables(t))
   is_hovered = tb%hovered_column_border == column_n
   is_resized = tb%resized_column == column_n .and. tb%instance_interacted == tb%instance_current
   is_frozen_separator = tb%freeze_columns_count == order_n + 1_int32
   if (is_resized .or. is_hovered) then
      col = ui_color_u32(ctx, merge(ImGuiCol_SeparatorActive, ImGuiCol_SeparatorHovered, is_resized))
   elseif (is_frozen_separator .or. &
           iand(tb%flags, ior(ImGuiTableFlags_NoBordersInBody, ImGuiTableFlags_NoBordersInBodyUntilResize)) /= 0_int32) then
      col = tb%border_color_strong
   else
      col = tb%border_color_light
   endif
   endassociate
   endfunction table_get_column_border_col

   subroutine table_draw_borders(ctx, t)
   !< `TableDrawBorders(table)`: the outer border and the inner vertical ones (the resize feedback), the last row's
   !< bottom border, into the background channel.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: inner, outer, inst, order_n, column_n !< Windows, instance, counters.
   real(c_float)                   :: border_size_outer_w, border_size_outer_h, border_size_inner, draw_y2_limit !< ...
   real(c_float)                   :: outer_border(4), draw_y1, draw_y2_body, draw_y2_head, draw_x2, draw_y2, border_y !< ...
   real(c_float)                   :: oc(4) !< The outer window's clip rect.
   integer(c_int32_t)              :: outer_col !< Colour.
   logical                         :: is_hovered, is_resized, is_resizable, is_frozen_separator !< States.

   inner = ctx%tables(t)%inner_window
   outer = ctx%tables(t)%outer_window
   oc = ctx%windows(outer)%clip_rect
   if (.not. rect_overlaps(oc, ctx%tables(t)%outer_rect)) return
   call ui_table_set_channel(ctx, t, TABLE_DRAW_CHANNEL_BG0)
   call ui_dl_push_clip_rect(ctx%windows(inner)%draw_list, oc(1), oc(2), oc(3), oc(4), .false.)
   associate(tb => ctx%tables(t), l => ctx%windows(inner)%draw_list)
   border_size_outer_w = merge(tb%border_size, 0.0_c_float, iand(tb%flags, ImGuiTableFlags_BordersOuterV) /= 0_int32)
   border_size_outer_h = merge(tb%border_size, 0.0_c_float, iand(tb%flags, ImGuiTableFlags_BordersOuterH) /= 0_int32)
   border_size_inner = tb%border_size
   draw_y2_limit = oc(4) + (2.0_c_float * im_max(border_size_outer_h, l%dl%fringe))
   if (iand(tb%flags, ImGuiTableFlags_BordersOuter) /= 0_int32) then
      outer_border = tb%outer_rect
      outer_border(4) = im_min(outer_border(4), draw_y2_limit)
      outer_col = tb%border_color_strong
      if (iand(tb%flags, ImGuiTableFlags_BordersOuter) == ImGuiTableFlags_BordersOuter) then
         call ui_dl_add_rect(l, outer_border(1), outer_border(2), outer_border(3), outer_border(4), outer_col, 0.0_c_float, &
                             border_size_outer_w, 0_c_int)
      elseif (iand(tb%flags, ImGuiTableFlags_BordersOuterV) /= 0_int32) then
         call ui_dl_add_line_v(l, outer_border(1), outer_border(2), outer_border(4), outer_col, border_size_outer_w, 0_c_int)
         call ui_dl_add_line_v(l, outer_border(3) - border_size_outer_w, outer_border(2), outer_border(4), outer_col, &
                               border_size_outer_w, 0_c_int)
      elseif (iand(tb%flags, ImGuiTableFlags_BordersOuterH) /= 0_int32) then
         call ui_dl_add_line_h(l, outer_border(1), outer_border(3), outer_border(2), outer_col, border_size_outer_h, 0_c_int)
         call ui_dl_add_line_h(l, outer_border(1), outer_border(3), outer_border(4) - border_size_outer_h, outer_col, &
                               border_size_outer_h, 0_c_int)
      endif
   endif
   inst = tb%instance_current
   draw_y1 = im_max(tb%inner_rect(2), merge(tb%inner_rect(2), tb%work_rect(2), tb%freeze_rows_count >= 1_int32) + &
                                      tb%angled_headers_height) + &
             merge(border_size_outer_h, 0.0_c_float, iand(tb%flags, ImGuiTableFlags_BordersOuterH) /= 0_int32)
   draw_y2_body = im_min(tb%inner_rect(4) - border_size_outer_h, draw_y2_limit)
   if (tb%is_using_headers) then
      draw_y2_head = im_min(draw_y2_body, merge(tb%inner_rect(2), tb%work_rect(2), tb%freeze_rows_count >= 1_int32) + &
                                          tb%instances(inst)%last_top_headers_row_height)
   else
      draw_y2_head = draw_y1
   endif
   endassociate
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_BordersInnerV) /= 0_int32) then
      do order_n = 0_int32, ctx%tables(t)%columns_count - 1_int32
         if (.not. ctx%tables(t)%enabled_mask_by_display_order(order_n)) cycle
         associate(tb => ctx%tables(t))
         column_n = tb%display_order_to_index(order_n)
         is_hovered = tb%hovered_column_border == column_n
         is_resized = tb%resized_column == column_n .and. tb%instance_interacted == tb%instance_current
         is_resizable = iand(tb%columns(column_n)%flags, &
                             ior(ImGuiTableColumnFlags_NoResize, ImGuiTableColumnFlags_NoDirectResize_)) == 0_int32
         is_frozen_separator = tb%freeze_columns_count == order_n + 1_int32
         draw_x2 = tb%columns(column_n)%max_x
         endassociate
         if (draw_x2 >= ctx%tables(t)%inner_clip_rect(3) .and. draw_x2 - 1.0_c_float <= ctx%tables(t)%inner_clip_rect(3)) &
            draw_x2 = ctx%tables(t)%inner_clip_rect(3)
         if (draw_x2 >= ctx%tables(t)%inner_clip_rect(3) .and. .not. is_resized .and. .not. is_hovered) cycle
         if (ctx%tables(t)%columns(column_n)%next_enabled_column == -1_int32 .and. .not. is_resizable) then
            if (iand(ctx%tables(t)%flags, ImGuiTableFlags_SizingMask_) /= ImGuiTableFlags_SizingFixedSame .or. &
                iand(ctx%tables(t)%flags, ImGuiTableFlags_NoHostExtendX) /= 0_int32) cycle
         endif
         if (draw_x2 <= ctx%tables(t)%columns(column_n)%clip_rect(1)) cycle
         draw_y2 = draw_y2_head
         if (is_frozen_separator) then
            draw_y2 = draw_y2_body
         elseif (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoBordersInBodyUntilResize) /= 0_int32 .and. &
                 (is_hovered .or. is_resized)) then
            draw_y2 = draw_y2_body
         elseif (iand(ctx%tables(t)%flags, &
                      ior(ImGuiTableFlags_NoBordersInBodyUntilResize, ImGuiTableFlags_NoBordersInBody)) == 0_int32) then
            draw_y2 = draw_y2_body
         endif
         if (draw_y2 > draw_y1) call ui_dl_add_line_v(ctx%windows(inner)%draw_list, draw_x2, draw_y1, draw_y2, &
                                                     table_get_column_border_col(ctx, t, order_n, column_n), &
                                                     border_size_inner, 0_c_int)
      enddo
   endif
   associate(tb => ctx%tables(t), l => ctx%windows(inner)%draw_list)
   if (iand(tb%flags, ImGuiTableFlags_BordersInnerH) /= 0_int32 .and. tb%row_pos_y2 < tb%outer_rect(4)) then
      border_y = tb%row_pos_y2
      if (border_y >= tb%bg_clip_rect(2) .and. border_y < tb%bg_clip_rect(4)) &
         call ui_dl_add_line_h(l, tb%border_x1, tb%border_x2, border_y, tb%border_color_light, border_size_inner, 0_c_int)
   endif
   call ui_dl_pop_clip_rect(l)
   endassociate
   endsubroutine table_draw_borders

   ! sorting

   function ui_table_get_sort_specs(ctx) result(t)
   !< `TableGetSortSpecs()`: the current table (0: none, or not sortable) with its sort specs built: its
   !< `specs_count` keys in `spec_column`, `spec_direction`, `spec_order`, `spec_user_id` (0-based), `specs_dirty` true
   !< when they changed (the program sorts, then sets it false).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: t   !< Table (0: no sort specs).

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_Sortable) == 0_int32) then
      t = 0_int32
      return
   endif
   if (.not. ctx%tables(t)%is_layout_locked) call table_update_layout(ctx, t)
   call table_sort_specs_build(ctx%tables(t))
   endfunction ui_table_get_sort_specs

   pure function table_get_column_avail_sort_direction(col, n) result(dir)
   !< `TableGetColumnAvailSortDirection(column, n)`: the n-th direction of the column's list.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: n   !< Place in the list.
   integer(int32)                    :: dir !< `ImGuiSortDirection`.

   dir = iand(ishft(col%sort_directions_avail_list, -ishft(n, 1)), 3_int32)
   endfunction table_get_column_avail_sort_direction

   pure subroutine table_fix_column_sort_direction(tb, column_n)
   !< `TableFixColumnSortDirection(table, column)`: a direction no longer available replaced by the first one.
   type(ui_table), intent(inout) :: tb       !< Table.
   integer(int32), intent(in)    :: column_n !< Column.

   associate(col => tb%columns(column_n))
   if (col%sort_order == -1_int32) return
   if (iand(col%sort_directions_avail_mask, ishft(1_int32, col%sort_direction)) /= 0_int32) return
   col%sort_direction = table_get_column_avail_sort_direction(col, 0_int32)
   tb%is_sort_specs_dirty = .true.
   endassociate
   endsubroutine table_fix_column_sort_direction

   pure function table_get_column_next_sort_direction(col) result(dir)
   !< `TableGetColumnNextSortDirection(column)`: the direction a click on its header sets.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32)                    :: dir !< `ImGuiSortDirection`.
   integer(int32)                    :: n   !< Place in the list.

   if (col%sort_order == -1_int32) then
      dir = table_get_column_avail_sort_direction(col, 0_int32)
      return
   endif
   do n = 0_int32, 2_int32
      if (col%sort_direction == table_get_column_avail_sort_direction(col, n)) then
         dir = table_get_column_avail_sort_direction(col, mod(n + 1_int32, col%sort_directions_avail_count))
         return
      endif
   enddo
   dir = ImGuiSortDirection_None
   endfunction table_get_column_next_sort_direction

   pure subroutine table_set_column_sort_direction(tb, column_n, sort_direction, append_in)
   !< `TableSetColumnSortDirection(column_n, sort_direction, append_to_sort_specs)`.
   type(ui_table), intent(inout) :: tb             !< Table.
   integer(int32), intent(in)    :: column_n       !< Column.
   integer(int32), intent(in)    :: sort_direction !< `ImGuiSortDirection`.
   logical,        intent(in)    :: append_in      !< Appended to the specs (multi-sort, Shift held).
   integer(int32)                :: sort_order_max, n !< Largest order, column.
   logical                       :: append         !< Appended.

   append = append_in
   if (iand(tb%flags, ImGuiTableFlags_SortMulti) == 0_int32) append = .false.
   sort_order_max = 0_int32
   if (append) then
      do n = 0_int32, tb%columns_count - 1_int32
         sort_order_max = max(sort_order_max, tb%columns(n)%sort_order)
      enddo
   endif
   associate(col => tb%columns(column_n))
   col%sort_direction = sort_direction
   if (col%sort_direction == ImGuiSortDirection_None) then
      col%sort_order = -1_int32
   elseif (col%sort_order == -1_int32 .or. .not. append) then
      col%sort_order = merge(sort_order_max + 1_int32, 0_int32, append)
   endif
   endassociate
   do n = 0_int32, tb%columns_count - 1_int32
      if (n /= column_n .and. .not. append) tb%columns(n)%sort_order = -1_int32
      call table_fix_column_sort_direction(tb, n)
   enddo
   tb%is_settings_dirty = .true.
   tb%is_sort_specs_dirty = .true.
   endsubroutine table_set_column_sort_direction

   pure subroutine table_sort_specs_sanitize(tb)
   !< `TableSortSpecsSanitize(table)`: hidden columns unsorted, the orders compacted, one key without SortMulti, the
   !< first sortable column the default key.
   type(ui_table), intent(inout) :: tb !< Table.
   integer(int32)                :: sort_order_count, column_n, sort_n, smallest !< Counters.
   integer(int64)                :: sort_order_mask, fixed_mask !< Masks.
   logical                       :: need_fix_linearize, need_fix_single_sort_order !< Fixes needed.

   sort_order_count = 0_int32
   sort_order_mask = 0_int64
   do column_n = 0_int32, tb%columns_count - 1_int32
      associate(col => tb%columns(column_n))
      if (col%sort_order /= -1_int32 .and. .not. col%is_enabled) col%sort_order = -1_int32
      if (col%sort_order == -1_int32) cycle
      sort_order_count = sort_order_count + 1_int32
      sort_order_mask = ior(sort_order_mask, ishft(1_int64, col%sort_order))
      endassociate
   enddo
   need_fix_linearize = ishft(1_int64, sort_order_count) /= sort_order_mask + 1_int64
   need_fix_single_sort_order = sort_order_count > 1_int32 .and. iand(tb%flags, ImGuiTableFlags_SortMulti) == 0_int32
   if (need_fix_linearize .or. need_fix_single_sort_order) then
      fixed_mask = 0_int64
      do sort_n = 0_int32, sort_order_count - 1_int32
         smallest = -1_int32
         do column_n = 0_int32, tb%columns_count - 1_int32
            if (iand(fixed_mask, ishft(1_int64, column_n)) == 0_int64 .and. tb%columns(column_n)%sort_order /= -1_int32) then
               if (smallest == -1_int32) then
                  smallest = column_n
               elseif (tb%columns(column_n)%sort_order < tb%columns(smallest)%sort_order) then
                  smallest = column_n
               endif
            endif
         enddo
         fixed_mask = ior(fixed_mask, ishft(1_int64, smallest))
         tb%columns(smallest)%sort_order = sort_n
         if (need_fix_single_sort_order) then
            sort_order_count = 1_int32
            do column_n = 0_int32, tb%columns_count - 1_int32
               if (column_n /= smallest) tb%columns(column_n)%sort_order = -1_int32
            enddo
            exit
         endif
      enddo
   endif
   if (sort_order_count == 0_int32 .and. iand(tb%flags, ImGuiTableFlags_SortTristate) == 0_int32) then
      do column_n = 0_int32, tb%columns_count - 1_int32
         associate(col => tb%columns(column_n))
         if (col%is_enabled .and. iand(col%flags, ImGuiTableColumnFlags_NoSort) == 0_int32) then
            sort_order_count = 1_int32
            col%sort_order = 0_int32
            col%sort_direction = table_get_column_avail_sort_direction(col, 0_int32)
            exit
         endif
         endassociate
      enddo
   endif
   tb%sort_specs_count = sort_order_count
   endsubroutine table_sort_specs_sanitize

   pure subroutine table_sort_specs_build(tb)
   !< `TableSortSpecsBuild(table)`: the specs rebuilt when dirty (marked dirty for the program).
   type(ui_table), intent(inout) :: tb    !< Table.
   integer(int32)                :: column_n, so !< Column, its sort order.
   logical                       :: dirty !< Rebuilt.

   dirty = tb%is_sort_specs_dirty
   if (dirty) then
      call table_sort_specs_sanitize(tb)
      tb%specs_dirty = .true.
      tb%is_sort_specs_dirty = .false.
   endif
   if (dirty .and. tb%sort_specs_count > 0_int32) then
      do column_n = 0_int32, tb%columns_count - 1_int32
         so = tb%columns(column_n)%sort_order
         if (so == -1_int32) cycle
         tb%spec_user_id(so) = tb%columns(column_n)%user_data
         tb%spec_column(so) = column_n
         tb%spec_order(so) = so
         tb%spec_direction(so) = tb%columns(column_n)%sort_direction
      enddo
   endif
   tb%specs_count = tb%sort_specs_count
   endsubroutine table_sort_specs_build

   ! headers

   function ui_table_get_header_row_height(ctx) result(row_height)
   !< `TableGetHeaderRowHeight()`: the tallest label of the enabled columns, with the cell padding.
   type(ui_context), intent(inout) :: ctx        !< Context.
   real(c_float)                   :: row_height !< Height [pixels].
   integer(int32)                  :: t, column_n, a, b !< Table, column, name's bounds.
   real(c_float)                   :: ts(2)      !< A label's size.

   t = ui_current_table(ctx)
   row_height = ctx%font_size
   do column_n = 0_int32, ctx%tables(t)%columns_count - 1_int32
      if (.not. ctx%tables(t)%enabled_mask_by_index(column_n)) cycle
      if (iand(ctx%tables(t)%columns(column_n)%flags, ImGuiTableColumnFlags_NoHeaderLabel) /= 0_int32) cycle
      call column_name_bounds(ctx%tables(t), column_n, a, b)
      ts = ui_calc_text_size(ctx, ctx%tables(t)%names(a:b))
      row_height = im_max(row_height, ts(2))
   enddo
   row_height = row_height + ctx%style%cell_padding(2) * 2.0_c_float
   endfunction ui_table_get_header_row_height

   subroutine ui_table_headers_row(ctx)
   !< `TableHeadersRow()`: a headers row of the declared labels (a right click past the last column opens the menu).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: t, columns_count, column_n, a, b !< Table, columns, column, name's bounds.
   real(c_float)                   :: row_height, row_y1 !< Row.
   logical                         :: vis    !< The column requests output.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   if (.not. ctx%tables(t)%is_layout_locked) call table_update_layout(ctx, t)
   row_height = ui_table_get_header_row_height(ctx)
   call ui_table_next_row(ctx, ImGuiTableRowFlags_Headers, row_height)
   row_y1 = ctx%windows(ctx%current_window)%cursor_pos(2)
   if (ctx%tables(t)%host_skip_items) return
   columns_count = ui_table_get_column_count(ctx)
   do column_n = 0_int32, columns_count - 1_int32
      vis = ui_table_set_column_index(ctx, column_n)
      if (.not. vis .and. ctx%tables(t)%last_held_header_column /= column_n) cycle
      call ui_push_id_int(ctx, column_n)
      if (iand(ui_table_get_column_flags(ctx, column_n), ImGuiTableColumnFlags_NoHeaderLabel) /= 0_int32) then
         call ui_table_header(ctx, '')
      else
         call column_name_bounds(ctx%tables(t), column_n, a, b)
         call ui_table_header(ctx, ctx%tables(t)%names(a:b))
      endif
      call ui_pop_id(ctx)
   enddo
   if (ui_is_mouse_released(ctx, 1_int32) .and. ui_table_get_hovered_column(ctx) == columns_count) then
      if (ctx%io%mouse_pos(2) >= row_y1 .and. ctx%io%mouse_pos(2) < row_y1 + row_height) &
         call ui_table_open_context_menu(ctx, columns_count)
   endif
   endsubroutine ui_table_headers_row

   subroutine ui_table_header(ctx, label)
   !< `TableHeader(label)`: a column's header in the current cell: its background when hovered or held, the sort arrow
   !< and order, a click sorting, a drag reordering, the label clipped with an ellipsis, a right click opening the menu.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: label !< Label (shown up to `##`).
   integer(int32)                  :: w, t, column_n, id, n, ns, dir, prev, next !< Window, table, column, ID, lengths.
   real(c_float)                   :: label_size(2), label_pos(2), cell_r(4), label_height, w_arrow, w_sort_text !< ...
   real(c_float)                   :: max_pos_x, bb(4), ellipsis_max, x, y, ts(2) !< Geometry.
   character(len=4)                :: sort_order_suf !< The sort order's text.
   integer(c_int32_t)              :: col          !< Colour.
   logical                         :: sort_arrow, highlight, hovered, held, pressed, vis, sortable !< States.

   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   column_n = ctx%tables(t)%current_column
   n = ui_find_rendered_text_end(label)
   label_size = ui_calc_text_size(ctx, label(1:n))
   label_pos = ctx%windows(w)%cursor_pos
   cell_r = ui_table_get_cell_bg_rect(ctx, t, column_n)
   label_height = im_max(label_size(2), ctx%tables(t)%row_min_height - ctx%tables(t)%row_cell_padding_y * 2.0_c_float)
   w_arrow = 0.0_c_float
   w_sort_text = 0.0_c_float
   sort_arrow = .false.
   sort_order_suf = ''
   ns = 0_int32
   sortable = iand(ctx%tables(t)%flags, ImGuiTableFlags_Sortable) /= 0_int32 .and. &
              iand(ctx%tables(t)%columns(column_n)%flags, ImGuiTableColumnFlags_NoSort) == 0_int32
   if (sortable) then
      w_arrow = im_trunc(ctx%font_size * ARROW_SCALE + ctx%style%frame_padding(1))
      if (ctx%tables(t)%columns(column_n)%sort_order /= -1_int32) sort_arrow = .true.
      if (ctx%tables(t)%columns(column_n)%sort_order > 0_int32) then
         write(sort_order_suf, '(I0)') ctx%tables(t)%columns(column_n)%sort_order + 1_int32
         ns = min(len_trim(sort_order_suf, kind=int32), 3_int32)
         ts = ui_calc_text_size(ctx, sort_order_suf(1:ns))
         w_sort_text = ctx%style%item_inner_spacing(1) + ts(1)
      endif
   endif
   max_pos_x = label_pos(1) + label_size(1) + w_sort_text + w_arrow
   associate(c => ctx%tables(t)%columns(column_n))
   if (sort_arrow) then
      c%content_max_x_headers_used = im_max(c%content_max_x_headers_used, cell_r(3))
   else
      c%content_max_x_headers_used = im_max(c%content_max_x_headers_used, im_min(max_pos_x, cell_r(3)))
   endif
   c%content_max_x_headers_ideal = im_max(c%content_max_x_headers_ideal, max_pos_x)
   endassociate
   id = ui_window_get_id(ctx%windows(w), label)
   bb = [cell_r(1), cell_r(2), cell_r(3), im_max(cell_r(4), cell_r(2) + label_height + ctx%style%cell_padding(2) * 2.0_c_float)]
   call ui_item_size(ctx, 0.0_c_float, label_height)
   vis = ui_item_add(ctx, bb, id)
   if (.not. vis) return
   highlight = ctx%tables(t)%highlight_column_header == column_n
   pressed = ui_button_behavior(ctx, bb, id, hovered, held, ImGuiButtonFlags_AllowOverlap)
   if (held .or. hovered .or. highlight) then
      if (held) then
         col = ui_color_u32(ctx, ImGuiCol_HeaderActive)
      elseif (hovered) then
         col = ui_color_u32(ctx, ImGuiCol_HeaderHovered)
      else
         col = ui_color_u32(ctx, ImGuiCol_Header)
      endif
      call ui_table_set_bg_color(ctx, ImGuiTableBgTarget_CellBg, col, ctx%tables(t)%current_column)
   elseif (iand(ctx%tables(t)%row_flags, ImGuiTableRowFlags_Headers) == 0_int32) then
      call ui_table_set_bg_color(ctx, ImGuiTableBgTarget_CellBg, ui_color_u32(ctx, ImGuiCol_TableHeaderBg), &
                                 ctx%tables(t)%current_column)
   endif
   call ui_render_nav_cursor(ctx, bb, id, UI_NAV_CURSOR_COMPACT, 0.0_c_float)
   if (held) ctx%tables(t)%held_header_column = column_n
   ctx%windows(w)%cursor_pos(2) = ctx%windows(w)%cursor_pos(2) - ctx%style%item_spacing(2) * 0.5_c_float
   ! a drag reorders
   if (held .and. iand(ctx%tables(t)%flags, ImGuiTableFlags_Reorderable) /= 0_int32 .and. &
       ui_is_mouse_dragging(ctx, 0_int32)) then
      associate(tb => ctx%tables(t))
      tb%instance_interacted = tb%instance_current
      prev = tb%columns(column_n)%prev_enabled_column
      next = tb%columns(column_n)%next_enabled_column
      if (ctx%io%mouse_delta(1) < 0.0_c_float .and. ctx%io%mouse_pos(1) < cell_r(1)) then
         if (prev /= -1_int32) call table_queue_set_column_display_order(tb, column_n, tb%columns(prev)%display_order)
      endif
      if (ctx%io%mouse_delta(1) > 0.0_c_float .and. ctx%io%mouse_pos(1) > cell_r(3)) then
         if (next /= -1_int32) call table_queue_set_column_display_order(tb, column_n, tb%columns(next)%display_order)
      endif
      endassociate
   endif
   ! the sort arrow; a click sorts
   if (sort_arrow) then
      ellipsis_max = im_max(cell_r(3) - (w_arrow + w_sort_text), label_pos(1))
   else
      ellipsis_max = im_max(cell_r(3) - 0.0_c_float, label_pos(1))
   endif
   if (sortable) then
      if (ctx%tables(t)%columns(column_n)%sort_order /= -1_int32) then
         x = im_max(cell_r(1), cell_r(3) - w_arrow - w_sort_text)
         y = label_pos(2)
         if (ctx%tables(t)%columns(column_n)%sort_order > 0_int32) then
            call ui_push_style_color(ctx, ImGuiCol_Text, ui_color_u32(ctx, ImGuiCol_Text, 0.70_c_float))
            call ui_render_text(ctx, x + ctx%style%item_inner_spacing(1), y, sort_order_suf(1:ns))
            call ui_pop_style_color(ctx)
            x = x + w_sort_text
         endif
         dir = merge(ImGuiDir_Up, ImGuiDir_Down, &
                     ctx%tables(t)%columns(column_n)%sort_direction == ImGuiSortDirection_Ascending)
         call ui_render_arrow(ctx, x + (ctx%font_size * (1.0_c_float - ARROW_SCALE) * 0.5_c_float), y, &
                              ui_color_u32(ctx, ImGuiCol_Text), dir, ARROW_SCALE)
      endif
      if (pressed .and. ctx%tables(t)%reorder_column /= column_n) then
         dir = table_get_column_next_sort_direction(ctx%tables(t)%columns(column_n))
         call table_set_column_sort_direction(ctx%tables(t), column_n, dir, ctx%io%key_shift)
      endif
   endif
   call ui_render_text_ellipsis(ctx, label_pos, [ellipsis_max, bb(4)], ellipsis_max, label(1:n), label_size)
   if (label_size(1) > (ellipsis_max - label_pos(1)) .and. hovered .and. ctx%active_id == 0_int32) &
      call ui_set_item_tooltip(ctx, label(1:n)) ! a clipped label in full (P22's tooltips)
   if (ui_is_mouse_released(ctx, 1_int32, id)) then
      if (ui_is_item_hovered(ctx, ImGuiHoveredFlags_AllowWhenBlockedByPopup)) call ui_table_open_context_menu(ctx, column_n)
   endif
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, ctx%last_item_status) ! G3 H8
   endsubroutine ui_table_header

   ! the context menu

   subroutine ui_table_open_context_menu(ctx, column_n_in)
   !< `TableOpenContextMenu(column_n)`: the table's context menu opened (-1 or the count: not a column's).
   type(ui_context), intent(inout)        :: ctx         !< Context.
   integer(int32),   intent(in), optional :: column_n_in !< Column (default -1).
   integer(int32)                         :: t, column_n !< Table, column.
   logical                                :: opened      !< Opened.

   t = ui_current_table(ctx)
   if (t == 0_int32) return
   column_n = -1_int32
   if (present(column_n_in)) column_n = column_n_in
   if (column_n == -1_int32 .and. ctx%tables(t)%current_column /= -1_int32) column_n = ctx%tables(t)%current_column
   if (column_n == ctx%tables(t)%columns_count) column_n = -1_int32
   if (iand(ctx%tables(t)%flags, ior(ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_Reorderable), &
                                     ImGuiTableFlags_Hideable)) /= 0_int32) then
      ctx%tables(t)%is_context_popup_open = .true.
      ctx%tables(t)%context_popup_column = column_n
      ctx%tables(t)%instance_interacted = ctx%tables(t)%instance_current
      opened = ui_open_popup_ex(ctx, ui_hash_str('##ContextMenu', ctx%tables(t)%id), ImGuiPopupFlags_None)
   endif
   endsubroutine ui_table_open_context_menu

   function table_begin_context_menu_popup(ctx, t) result(is_open)
   !< `TableBeginContextMenuPopup(table)`: the context menu's popup begun when open for this instance.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: t       !< Table.
   logical                         :: is_open !< Begun (then `ui_end_popup`).

   is_open = .false.
   if (.not. ctx%tables(t)%is_context_popup_open .or. &
       ctx%tables(t)%instance_current /= ctx%tables(t)%instance_interacted) return
   is_open = ui_begin_popup_ex(ctx, ui_hash_str('##ContextMenu', ctx%tables(t)%id), &
                               ior(ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoTitleBar), &
                                   ImGuiWindowFlags_NoSavedSettings))
   if (.not. is_open) ctx%tables(t)%is_context_popup_open = .false.
   endfunction table_begin_context_menu_popup

   function menu_item_for_column_reorder(ctx, label, selected, enabled) result(ret)
   !< `MenuItemForColumnReorder(label, selected, enabled)`: a menu item picked on the release, held highlighted while
   !< dragged (a drag reorders), not picked once moved.
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: label    !< Label.
   logical,          intent(in)    :: selected !< Check mark shown.
   logical,          intent(in)    :: enabled  !< Can be picked.
   logical                         :: ret      !< Picked.
   integer(int32)                  :: w, id, flags !< Window, ID, selectable flags.
   real(c_float)                   :: label_size(2), checkmark_w, min_w, stretch_w, text_pos(2), avail(2) !< Layout.
   logical                         :: has_been_moved, picked !< States.

   w = ctx%current_window
   label_size = ui_calc_text_size(ctx, label, hide_after_double_hash=.true.)
   checkmark_w = im_trunc(ctx%font_size * 1.20_c_float)
   min_w = ui_menu_columns_decl(ctx%windows(w), 0.0_c_float, label_size(1), 0.0_c_float, checkmark_w)
   avail = ui_get_content_region_avail(ctx)
   stretch_w = im_max(0.0_c_float, avail(1) - min_w)
   text_pos = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2) + ctx%windows(w)%curr_line_text_base_offset]
   id = ui_get_id(ctx, label)
   flags = ior(UI_SELECTABLE_SELECT_ON_RELEASE, UI_SELECTABLE_SPAN_AVAIL_WIDTH)
   if (ctx%active_id == id) flags = ior(flags, ImGuiSelectableFlags_Highlight)
   has_been_moved = ctx%active_id == id .and. ctx%active_id_has_been_edited_before
   call ui_begin_disabled(ctx, .not. enabled)
   picked = ui_selectable(ctx, label, .false., flags, min_w, label_size(2))
   ret = picked .and. .not. has_been_moved
   if (iand(ctx%last_item_status, UI_ISF_VISIBLE) /= 0_int32 .and. selected) &
      call ui_render_check_mark(ctx, text_pos(1) + (real(ctx%windows(w)%menu_offsets(3), c_float) + stretch_w + &
                                ctx%font_size * 0.40_c_float), text_pos(2) + ctx%font_size * 0.134_c_float * 0.5_c_float, &
                                ui_color_u32(ctx, ImGuiCol_Text), ctx%font_size * 0.866_c_float)
   call ui_end_disabled(ctx)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, ctx%last_item_id, label, & ! G3 H8
      ior(ior(ctx%last_item_status, UI_ISF_CHECKABLE), merge(UI_ISF_CHECKED, 0_int32, selected)))
   endfunction menu_item_for_column_reorder

   subroutine table_draw_default_context_menu(ctx, t, flags_for_section_to_display)
   !< `TableDrawDefaultContextMenu(table, flags)`: the sizing items, the "Reset" menu (order, visibility), the columns'
   !< visibility items (a drag on one reorders), through figure_ui_menu's menu items (P22).
   type(ui_context), intent(inout) :: ctx                          !< Context.
   integer(int32),   intent(in)    :: t                            !< Table.
   integer(int32),   intent(in)    :: flags_for_section_to_display !< Sections (`ImGuiTableFlags`).
   integer(int32)                  :: context_column_n, order_n, column_n, a, b, dst_order, reorder_dir !< Columns.
   integer(int32)                  :: reorder_src_order, reorder_min_order, reorder_max_order !< Reorder's range.
   real(c_float)                   :: reorder_amount, r(4) !< Reorder's estimate.
   logical                         :: want_separator, can_resize, is_reordering, menu_item_enabled !< States.

   if (ctx%windows(ctx%current_window)%skip_items) return
   want_separator = .false.
   context_column_n = -1_int32
   if (ctx%tables(t)%context_popup_column >= 0_int32 .and. &
       ctx%tables(t)%context_popup_column < ctx%tables(t)%columns_count) context_column_n = ctx%tables(t)%context_popup_column
   if (iand(flags_for_section_to_display, ImGuiTableFlags_Resizable) /= 0_int32) then
      if (context_column_n /= -1_int32) then
         can_resize = iand(ctx%tables(t)%columns(context_column_n)%flags, ImGuiTableColumnFlags_NoResize) == 0_int32 .and. &
                      ctx%tables(t)%columns(context_column_n)%is_enabled
         if (ui_menu_item(ctx, 'Size column to fit###SizeOne', selected=.false., enabled=can_resize)) &
            call table_set_column_width_auto_single(ctx%tables(t), context_column_n)
      endif
      if (ctx%tables(t)%columns_enabled_fixed_count == ctx%tables(t)%columns_enabled_count .and. &
          iand(ctx%tables(t)%flags, ImGuiTableFlags_SizingMask_) /= ImGuiTableFlags_SizingFixedSame) then
         if (ui_menu_item(ctx, 'Size all columns to fit###SizeAll')) call table_set_column_width_auto_all(ctx%tables(t))
      else
         if (ui_menu_item(ctx, 'Size all columns to default###SizeAll')) call table_set_column_width_auto_all(ctx%tables(t))
      endif
      want_separator = .true.
   endif
   if (iand(flags_for_section_to_display, ior(ImGuiTableFlags_Reorderable, ImGuiTableFlags_Hideable)) /= 0_int32) then
      if (ui_begin_menu(ctx, 'Reset')) then
         if (iand(flags_for_section_to_display, ImGuiTableFlags_Reorderable) /= 0_int32) then
            if (ui_menu_item(ctx, 'Reset order###ResetOrder', selected=.false., &
                             enabled=.not. ctx%tables(t)%is_default_display_order)) &
               ctx%tables(t)%is_reset_display_order_request = .true.
         endif
         if (iand(flags_for_section_to_display, ImGuiTableFlags_Hideable) /= 0_int32) then
            if (ui_menu_item(ctx, 'Reset visibility###ResetVisibility', selected=.false., &
                             enabled=.not. ctx%tables(t)%is_default_visibility)) &
               ctx%tables(t)%is_reset_visibility_request = .true.
         endif
         call ui_end_menu(ctx)
      endif
   endif
   if (iand(flags_for_section_to_display, ImGuiTableFlags_Hideable) /= 0_int32) then
      if (want_separator) call ui_separator(ctx)
      want_separator = .true.
      is_reordering = ctx%active_id /= 0_int32 .and. ctx%active_id_window == ctx%current_window .and. &
                      ctx%tables(t)%reorder_column /= -1_int32 .and. ctx%active_id_has_been_edited_before
      reorder_src_order = -1_int32
      reorder_min_order = 0_int32
      reorder_max_order = ctx%tables(t)%columns_count - 1_int32
      if (is_reordering) then
         reorder_src_order = ctx%tables(t)%columns(ctx%tables(t)%reorder_column)%display_order
         reorder_min_order = table_get_max_display_order_allowed(ctx%tables(t), reorder_src_order, 0_int32)
         reorder_max_order = table_get_max_display_order_allowed(ctx%tables(t), reorder_src_order, &
                                                                 ctx%tables(t)%columns_count - 1_int32)
      endif
      call ui_push_item_flag(ctx, ImGuiItemFlags_AutoClosePopups, .false.)
      do order_n = 0_int32, ctx%tables(t)%columns_count - 1_int32
         column_n = ctx%tables(t)%display_order_to_index(order_n)
         if (iand(ctx%tables(t)%columns(column_n)%flags, ImGuiTableColumnFlags_Disabled) /= 0_int32) cycle
         call column_name_bounds(ctx%tables(t), column_n, a, b)
         menu_item_enabled = iand(ctx%tables(t)%columns(column_n)%flags, ImGuiTableColumnFlags_NoHide) == 0_int32
         if (ctx%tables(t)%columns(column_n)%is_user_enabled .and. ctx%tables(t)%columns_enabled_count <= 1_int32) &
            menu_item_enabled = .false.
         if (is_reordering) then
            if (ctx%tables(t)%columns(column_n)%display_order < reorder_min_order .or. &
                ctx%tables(t)%columns(column_n)%display_order > reorder_max_order) menu_item_enabled = .false.
         endif
         if (b >= a) then
            if (menu_item_for_column_reorder(ctx, ctx%tables(t)%names(a:b), ctx%tables(t)%columns(column_n)%is_user_enabled, &
                                             menu_item_enabled)) &
               ctx%tables(t)%columns(column_n)%is_user_enabled_next_frame = .not. ctx%tables(t)%columns(column_n)%is_user_enabled
         else
            if (menu_item_for_column_reorder(ctx, '<Unknown>', ctx%tables(t)%columns(column_n)%is_user_enabled, &
                                             menu_item_enabled)) &
               ctx%tables(t)%columns(column_n)%is_user_enabled_next_frame = .not. ctx%tables(t)%columns(column_n)%is_user_enabled
         endif
         if (ui_is_item_active(ctx) .and. ui_is_mouse_dragging(ctx, 0_int32) .and. ctx%active_id_source == UI_SOURCE_MOUSE &
             .and. iand(ctx%tables(t)%flags, ImGuiTableFlags_Reorderable) /= 0_int32) then
            ctx%active_id_has_been_edited_before = .true.
            ctx%tables(t)%reorder_column = column_n
            if (.not. ui_is_item_hovered(ctx)) then
               r = ctx%last_item_rect
               reorder_dir = merge(-1_int32, 1_int32, ctx%io%mouse_pos(2) < (r(2) + r(4)) * 0.5_c_float)
               if (reorder_dir < 0_int32) then
                  reorder_amount = (r(2) - ctx%io%mouse_pos(2)) / (r(4) - r(2))
               else
                  reorder_amount = (ctx%io%mouse_pos(2) - r(4)) / (r(4) - r(2))
               endif
               dst_order = ctx%tables(t)%columns(column_n)%display_order + int(ceiling_f(reorder_amount), int32) * reorder_dir
               call table_queue_set_column_display_order(ctx%tables(t), column_n, dst_order)
            endif
         endif
      enddo
      call ui_pop_item_flag(ctx)
   endif
   endsubroutine table_draw_default_context_menu

   ! settings

   subroutine table_reset_settings(ctx, t)
   !< `TableResetSettings(table)`: the table reinitialised, nothing loaded.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.

   ctx%tables(t)%is_initializing = .true.
   ctx%tables(t)%is_settings_dirty = .true.
   ctx%tables(t)%is_reset_all_request = .false.
   ctx%tables(t)%is_settings_request_load = .false.
   ctx%tables(t)%settings_loaded_flags = 0_int32
   endsubroutine table_reset_settings

   pure function table_get_bound_settings(ctx, t) result(s)
   !< `TableGetBoundSettings(table)`: the table's entry (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: t   !< Table.
   integer(int32)               :: s   !< Entry.

   s = max(ctx%tables(t)%settings_offset, 0_int32)
   endfunction table_get_bound_settings

   subroutine table_save_settings(ctx, t)
   !< `TableSaveSettings(table)`: the table's state into its entry (created or recycled), the flags of what differs from
   !< the defaults, the settings marked dirty.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: s, n !< Entry, column.
   real(c_float)                   :: width_or_weight !< Width or weight.
   logical                         :: save_ref_scale  !< RefScale saved.

   ctx%tables(t)%is_settings_dirty = .false.
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoSavedSettings) /= 0_int32) return
   s = table_get_bound_settings(ctx, t)
   if (s > 0_int32) then
      if (ctx%tables(t)%columns_count > ctx%table_settings(s)%columns_count_max) then
         ctx%table_settings(s)%id = 0_int32
         s = 0_int32
      endif
   endif
   if (s == 0_int32) then
      s = ui_table_settings_create(ctx, ctx%tables(t)%id, ctx%tables(t)%columns_count)
      ctx%tables(t)%settings_offset = s
   endif
   associate(tb => ctx%tables(t), st => ctx%table_settings(s))
   st%columns_count = tb%columns_count
   save_ref_scale = .false.
   st%save_flags = 0_int32
   do n = 0_int32, tb%columns_count - 1_int32
      associate(col => tb%columns(n))
      if (iand(col%flags, ImGuiTableColumnFlags_WidthStretch) /= 0_int32) then
         width_or_weight = col%stretch_weight
      else
         width_or_weight = col%width_request
      endif
      st%col_id(n) = col%id
      st%width_or_weight(n) = width_or_weight
      st%col_index(n) = n
      st%display_order(n) = col%display_order
      st%sort_order(n) = col%sort_order
      st%sort_direction(n) = col%sort_direction
      st%is_enabled(n) = merge(1_int32, 0_int32, col%is_user_enabled)
      st%is_stretch(n) = iand(col%flags, ImGuiTableColumnFlags_WidthStretch) /= 0_int32
      if (iand(col%flags, ImGuiTableColumnFlags_WidthStretch) == 0_int32) save_ref_scale = .true.
      if (width_or_weight /= col%init_stretch_weight_or_width) st%save_flags = ior(st%save_flags, ImGuiTableFlags_Resizable)
      if (col%display_order /= n) st%save_flags = ior(st%save_flags, ImGuiTableFlags_Reorderable)
      if (col%sort_order /= -1_int32) &
         st%save_flags = ior(st%save_flags, ior(ImGuiTableFlags_Sortable, ImGuiTableFlags_Reorderable))
      if (col%is_user_enabled .neqv. (iand(col%flags, ImGuiTableColumnFlags_DefaultHide) == 0_int32)) &
         st%save_flags = ior(st%save_flags, ImGuiTableFlags_Hideable)
      endassociate
   enddo
   st%save_flags = iand(st%save_flags, tb%flags)
   st%ref_scale = merge(tb%ref_scale, 0.0_c_float, save_ref_scale)
   endassociate
   if (ctx%settings_dirty_timer <= 0.0_c_float) ctx%settings_dirty_timer = ctx%ini_saving_rate ! MarkIniSettingsDirty
   endsubroutine table_save_settings

   subroutine table_load_settings(ctx, t)
   !< `TableLoadSettings(table)`: the table bound to its entry, the flags of what was saved and the reference scale
   !< read (the columns' values are applied by the layout).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: s   !< Entry.

   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_NoSavedSettings) /= 0_int32) then
      ctx%tables(t)%is_settings_request_load = .false.
      return
   endif
   if (ctx%tables(t)%settings_offset <= 0_int32) then
      s = ui_table_settings_find(ctx, ctx%tables(t)%id)
      if (s == 0_int32) return
      if (ctx%table_settings(s)%columns_count /= ctx%tables(t)%columns_count) ctx%tables(t)%is_settings_dirty = .true.
      ctx%tables(t)%settings_offset = s
   else
      s = ctx%tables(t)%settings_offset
   endif
   ctx%tables(t)%settings_loaded_flags = ctx%table_settings(s)%save_flags
   ctx%tables(t)%ref_scale = ctx%table_settings(s)%ref_scale
   endsubroutine table_load_settings

   subroutine table_load_settings_for_columns(ctx, t)
   !< `TableLoadSettingsForColumns(table)`: the entry's columns applied, in order then by ID then in sequence.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: t   !< Table.
   integer(int32)                  :: s, n, c, matches, settings_start_n, dst_idx !< Entry, counters.

   do n = 0_int32, ctx%tables(t)%columns_count - 1_int32
      ctx%tables(t)%columns(n)%is_loaded_settings = .false.
   enddo
   s = table_get_bound_settings(ctx, t)
   if (s == 0_int32) return
   ctx%tables(t)%settings_loaded_flags = ior(ctx%tables(t)%settings_loaded_flags, ImGuiTableFlags_Reorderable)
   associate(tb => ctx%tables(t), st => ctx%table_settings(s))
   matches = 0_int32
   do n = 0_int32, tb%columns_count - 1_int32
      if (n >= st%columns_count) exit
      if (st%col_id(n) /= tb%columns(n)%id) exit
      call table_load_settings_for_column(tb%columns(n), st, n, st%save_flags)
      matches = matches + 1_int32
   enddo
   if (matches == st%columns_count) return
   settings_start_n = matches
   do n = settings_start_n, st%columns_count - 1_int32
      st%is_loaded(n) = .false.
   enddo
   do c = 0_int32, tb%columns_count - 1_int32
      if (tb%columns(c)%id == 0_int32 .or. tb%columns(c)%is_loaded_settings) cycle
      do n = settings_start_n, st%columns_count - 1_int32
         if (st%col_id(n) == tb%columns(c)%id .and. .not. st%is_loaded(n)) then
            call table_load_settings_for_column(tb%columns(c), st, n, st%save_flags)
            matches = matches + 1_int32
            exit
         endif
      enddo
   enddo
   dst_idx = 0_int32
   do n = settings_start_n, st%columns_count - 1_int32
      if (st%is_loaded(n)) cycle
      do while (dst_idx < tb%columns_count)
         if (.not. tb%columns(dst_idx)%is_loaded_settings) exit
         dst_idx = dst_idx + 1_int32
      enddo
      if (dst_idx >= tb%columns_count) exit
      call table_load_settings_for_column(tb%columns(dst_idx), st, n, st%save_flags)
      dst_idx = dst_idx + 1_int32
   enddo
   endassociate
   endsubroutine table_load_settings_for_columns

   subroutine table_load_settings_for_column(col, st, n, load_flags)
   !< `TableLoadSettingsForColumn(column, column_settings, load_flags)`.
   type(ui_table_column),   intent(inout) :: col        !< Column.
   type(ui_table_settings), intent(inout) :: st         !< Entry.
   integer(int32),          intent(in)    :: n          !< The entry's column.
   integer(int32),          intent(in)    :: load_flags !< What was saved.

   col%is_loaded_settings = .true.
   st%is_loaded(n) = .true.
   if (iand(load_flags, ImGuiTableFlags_Resizable) /= 0_int32) then
      if (st%is_stretch(n)) then
         col%stretch_weight = st%width_or_weight(n)
      else
         col%width_request = st%width_or_weight(n)
      endif
      col%auto_fit_queue = 0_int32
   endif
   if (iand(load_flags, ImGuiTableFlags_Reorderable) /= 0_int32) then
      col%display_order = st%display_order(n)
   else
      col%display_order = st%col_index(n)
   endif
   if (iand(load_flags, ImGuiTableFlags_Hideable) /= 0_int32 .and. st%is_enabled(n) /= -1_int32) then
      col%is_user_enabled = st%is_enabled(n) == 1_int32
      col%is_user_enabled_next_frame = col%is_user_enabled
   endif
   col%sort_order = st%sort_order(n)
   col%sort_direction = st%sort_direction(n)
   endsubroutine table_load_settings_for_column

   pure subroutine table_fix_display_order(tb)
   !< `TableFixDisplayOrder(table)`: the display orders compacted, their relative order kept, duplicates separated
   !< (sorted by order, unset orders last, then by index); in index order when not reorderable.
   type(ui_table), intent(inout) :: tb  !< Table.
   integer(int32)                :: n, i, j, key_i !< Counters.
   integer(int32)                :: idx(0:tb%columns_count - 1) !< Columns, sorted.

   if (iand(tb%flags, ImGuiTableFlags_Reorderable) == 0_int32) then
      do n = 0_int32, tb%columns_count - 1_int32
         tb%columns(n)%display_order = n
         tb%display_order_to_index(n) = n
      enddo
      return
   endif
   do n = 0_int32, tb%columns_count - 1_int32
      idx(n) = n
   enddo
   do i = 1_int32, tb%columns_count - 1_int32 ! insertion sort with TableFixDisplayOrderComparer
      key_i = idx(i)
      j = i - 1_int32
      do while (j >= 0_int32)
         if (.not. order_after(idx(j), key_i)) exit
         idx(j + 1_int32) = idx(j)
         j = j - 1_int32
      enddo
      idx(j + 1_int32) = key_i
   enddo
   do n = 0_int32, tb%columns_count - 1_int32
      tb%columns(idx(n))%display_order = n
   enddo
   do n = 0_int32, tb%columns_count - 1_int32
      tb%display_order_to_index(tb%columns(n)%display_order) = n
   enddo

   contains
      pure function order_after(a, b) result(after)
      !< Column a sorts after b: its display order as an unsigned short, then its index.
      integer(int32), intent(in) :: a, b  !< Columns.
      logical                    :: after !< a after b.
      integer(int32)             :: oa, ob !< Orders as unsigned shorts.

      oa = iand(tb%columns(a)%display_order, 65535_int32)
      ob = iand(tb%columns(b)%display_order, 65535_int32)
      if (oa /= ob) then
         after = oa > ob
      else
         after = a > b
      endif
      endfunction order_after
   endsubroutine table_fix_display_order
endmodule figure_ui_table
