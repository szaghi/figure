!< figure_ui_table_data, the core's tables' data: tables, columns, instances, temporary data and saved settings.
module figure_ui_table_data
!< figure_ui_table_data, the core's tables' data: tables, columns, instances, temporary data and saved settings.
!<
!< szaghi/figure#15 P21, Implementation B of the core. The types of Dear ImGui 1.93's tables (imgui_internal.h,
!< section "Table support"): a `ui_table` is an `ImGuiTable`, its columns `ui_table_column`s (`ImGuiTableColumn`) in
!< an array indexed from 0 as Dear ImGui's `Columns[]` (a column's index is the one the program declares, its place on
!< screen is its display order), the per-instance data of a table begun more than once in a frame `ui_table_instance`
!< (`ImGuiTableInstanceData`), the data a table needs only between its Begin and its End `ui_table_temp`
!< (`ImGuiTableTempData`, one per level of nested tables, with the table's draw splitter), the saved settings of a table
!< `ui_table_settings` (`ImGuiTableSettings` with its `ImGuiTableColumnSettings`, the columns' settings as arrays).
!< The context (figure_ui_context) holds the tables by integer handle (`ctx%tables(1:ctx%n_tables)`, 0: none), the
!< temporary data by nesting level and the settings entries in the order Dear ImGui keeps them (`g.SettingsTables`),
!< so that the `[Table]` sections of the ini text come out in the same order; each window keeps the table it is in
!< (`DC.CurrentTableIdx`), from which `ui_current_table` gives Dear ImGui's `g.CurrentTable`.
!<
!< The columns are an array of derived type (as the context's windows): a table has a handful of columns and its loops
!< over them run once or twice per frame and row, not per vertex. Defaults are Dear ImGui's constructors' (a column's
!< widths and weights -1, its links -1, `IsJustCreated`; a table all zeros but `LastFrameActive` -1), so that a
!< default-initialised value is a constructed one. Not modelled: the angled headers' data (`AngledHeadersRequests`,
!< FIGURE uses no angled header), the legacy columns (`ImGuiOldColumns`).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32
use figure_ui_drawlist, only : ui_draw_splitter

implicit none
private
public :: ui_table_column, ui_table_instance, ui_table, ui_table_temp, ui_table_settings, ui_table_reconcile
public :: TABLE_MAX_COLUMNS, TABLE_COL32_DISABLE

integer(int32), parameter :: TABLE_MAX_COLUMNS = 512_int32     !< IMGUI_TABLE_MAX_COLUMNS.
real(c_float),  parameter :: ZERO_RECT(4) = 0.0_c_float        !< A rectangle's default (a named array: HDFor#3 B8, #21).
integer(int32), parameter :: TABLE_COL32_DISABLE = 16777216_int32 !< IM_COL32_DISABLE: IM_COL32(0, 0, 0, 1).

type :: ui_table_column
   !< A table's column (`ImGuiTableColumn`).
   integer(int32) :: flags = 0_int32                          !< Flags (ImGuiTableColumnFlags, status flags included).
   real(c_float)  :: width_given = 0.0_c_float                !< WidthGiven: the width locked by the layout.
   real(c_float)  :: min_x = 0.0_c_float                      !< MinX [pixels].
   real(c_float)  :: max_x = 0.0_c_float                      !< MaxX [pixels].
   real(c_float)  :: width_request = -1.0_c_float             !< WidthRequest.
   real(c_float)  :: width_auto = 0.0_c_float                 !< WidthAuto.
   real(c_float)  :: width_max = 0.0_c_float                  !< WidthMax.
   real(c_float)  :: stretch_weight = -1.0_c_float            !< StretchWeight.
   real(c_float)  :: init_stretch_weight_or_width = 0.0_c_float !< InitStretchWeightOrWidth (TableSetupColumn's).
   real(c_float)  :: clip_rect(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< ClipRect.
   integer(int32) :: id = 0_int32                             !< ID: the label's hash (0: no label).
   integer(int32) :: user_data = 0_int32                      !< UserData.
   real(c_float)  :: work_min_x = 0.0_c_float                 !< WorkMinX.
   real(c_float)  :: work_max_x = 0.0_c_float                 !< WorkMaxX.
   real(c_float)  :: item_width = 0.0_c_float                 !< ItemWidth.
   real(c_float)  :: content_max_x_frozen = 0.0_c_float       !< ContentMaxXFrozen.
   real(c_float)  :: content_max_x_unfrozen = 0.0_c_float     !< ContentMaxXUnfrozen.
   real(c_float)  :: content_max_x_headers_used = 0.0_c_float !< ContentMaxXHeadersUsed.
   real(c_float)  :: content_max_x_headers_ideal = 0.0_c_float !< ContentMaxXHeadersIdeal.
   integer(int32) :: name_offset = -1_int32                   !< NameOffset: 0-based place in the table's names (-1:
                                                              !< none).
   integer(int32) :: name_len = 0_int32                       !< The name's length (Dear ImGui's is zero-terminated).
   integer(int32) :: display_order = -1_int32                 !< DisplayOrder.
   integer(int32) :: index_within_enabled_set = -1_int32      !< IndexWithinEnabledSet.
   integer(int32) :: prev_enabled_column = -1_int32           !< PrevEnabledColumn.
   integer(int32) :: next_enabled_column = -1_int32           !< NextEnabledColumn.
   integer(int32) :: sort_order = -1_int32                    !< SortOrder.
   integer(int32) :: draw_channel_current = -1_int32          !< DrawChannelCurrent.
   integer(int32) :: draw_channel_frozen = -1_int32           !< DrawChannelFrozen.
   integer(int32) :: draw_channel_unfrozen = -1_int32         !< DrawChannelUnfrozen.
   logical        :: is_enabled = .false.                     !< IsEnabled.
   logical        :: is_user_enabled = .false.                !< IsUserEnabled.
   logical        :: is_user_enabled_next_frame = .false.     !< IsUserEnabledNextFrame.
   logical        :: is_visible_x = .false.                   !< IsVisibleX.
   logical        :: is_visible_y = .false.                   !< IsVisibleY.
   logical        :: is_request_output = .false.              !< IsRequestOutput.
   logical        :: is_skip_items = .false.                  !< IsSkipItems.
   logical        :: is_preserve_width_auto = .false.         !< IsPreserveWidthAuto.
   logical        :: is_just_created = .true.                 !< IsJustCreated.
   logical        :: is_loaded_settings = .false.             !< IsLoadedSettings.
   logical        :: is_need_reconcile_src = .false.          !< IsNeedReconcileSrc.
   logical        :: is_need_reconcile_dst = .false.          !< IsNeedReconcileDst.
   integer(int32) :: nav_layer_current = 0_int32              !< NavLayerCurrent.
   integer(int32) :: auto_fit_queue = 0_int32                 !< AutoFitQueue (4 bits).
   integer(int32) :: cannot_skip_items_queue = 0_int32        !< CannotSkipItemsQueue (4 bits).
   integer(int32) :: sort_direction = 0_int32                 !< SortDirection (ImGuiSortDirection).
   integer(int32) :: sort_directions_avail_count = 0_int32    !< SortDirectionsAvailCount.
   integer(int32) :: sort_directions_avail_mask = 0_int32     !< SortDirectionsAvailMask.
   integer(int32) :: sort_directions_avail_list = 0_int32     !< SortDirectionsAvailList (2 bits each).
endtype ui_table_column

type :: ui_table_instance
   !< One instance of a table begun more than once in a frame (`ImGuiTableInstanceData`).
   integer(int32) :: table_instance_id = 0_int32              !< TableInstanceID.
   real(c_float)  :: last_outer_height = 0.0_c_float          !< LastOuterHeight.
   real(c_float)  :: last_top_headers_row_height = 0.0_c_float !< LastTopHeadersRowHeight.
   real(c_float)  :: last_frozen_height = 0.0_c_float         !< LastFrozenHeight.
   integer(int32) :: hovered_row_last = -1_int32              !< HoveredRowLast.
   integer(int32) :: hovered_row_next = -1_int32              !< HoveredRowNext.
endtype ui_table_instance

type :: ui_table_reconcile
   !< A column declared while the table reconciles its columns (`ImGuiTableReconcileColumnData`).
   integer(int32)        :: id = 0_int32                    !< ID.
   integer(int32)        :: name_offset = -1_int32          !< NameOffset.
   integer(int32)        :: name_len = 0_int32              !< The name's length.
   integer(int32)        :: flags = 0_int32                 !< Flags.
   real(c_float)         :: init_width_or_weight = 0.0_c_float !< InitWidthOrWeight.
   integer(int32)        :: user_data = 0_int32             !< UserData.
   integer(int32)        :: column_new_idx = -1_int32       !< ColumnNewIdx.
   integer(int32)        :: column_old_idx = -1_int32       !< ColumnOldIdx.
   type(ui_table_column) :: column_old_data                 !< ColumnOldData.
endtype ui_table_reconcile

type :: ui_table
   !< A table (`ImGuiTable`).
   integer(int32) :: id = 0_int32                            !< ID.
   integer(int32) :: flags = 0_int32                         !< Flags (ImGuiTableFlags, fixed by `TableFixFlags`).
   integer(int32) :: temp = 0_int32                          !< TempData: its level in the context's temporary data.
   type(ui_table_column), allocatable :: columns(:)          !< Columns(0:count - 1).
   integer(int32), allocatable :: display_order_to_index(:)  !< DisplayOrderToIndex(0:count - 1).
   integer(int32), allocatable :: cell_bg_color(:)           !< RowCellData's BgColor (0:count - 1).
   integer(int32), allocatable :: cell_column(:)             !< RowCellData's Column (0:count - 1).
   logical, allocatable :: enabled_mask_by_display_order(:)  !< EnabledMaskByDisplayOrder (0:count - 1).
   logical, allocatable :: enabled_mask_by_index(:)          !< EnabledMaskByIndex (0:count - 1).
   logical, allocatable :: visible_mask_by_index(:)          !< VisibleMaskByIndex (0:count - 1).
   integer(int32) :: settings_loaded_flags = 0_int32         !< SettingsLoadedFlags.
   integer(int32) :: settings_offset = 0_int32               !< SettingsOffset: its settings entry (-1 or 0: none).
   integer(int32) :: last_frame_active = -1_int32            !< LastFrameActive.
   integer(int32) :: columns_count = 0_int32                 !< ColumnsCount.
   integer(int32) :: current_row = 0_int32                   !< CurrentRow.
   integer(int32) :: current_column = 0_int32                !< CurrentColumn.
   integer(int32) :: instance_current = 0_int32              !< InstanceCurrent.
   integer(int32) :: instance_interacted = 0_int32           !< InstanceInteracted.
   real(c_float)  :: row_pos_y1 = 0.0_c_float                !< RowPosY1.
   real(c_float)  :: row_pos_y2 = 0.0_c_float                !< RowPosY2.
   real(c_float)  :: row_min_height = 0.0_c_float            !< RowMinHeight.
   real(c_float)  :: row_cell_padding_y = 0.0_c_float        !< RowCellPaddingY.
   real(c_float)  :: row_text_baseline = 0.0_c_float         !< RowTextBaseline.
   real(c_float)  :: row_indent_offset_x = 0.0_c_float       !< RowIndentOffsetX.
   integer(int32) :: row_flags = 0_int32                     !< RowFlags.
   integer(int32) :: last_row_flags = 0_int32                !< LastRowFlags.
   integer(int32) :: row_bg_color_counter = 0_int32          !< RowBgColorCounter.
   integer(int32) :: row_bg_color(0:1) = 0_int32             !< RowBgColor.
   integer(int32) :: border_color_strong = 0_int32           !< BorderColorStrong.
   integer(int32) :: border_color_light = 0_int32            !< BorderColorLight.
   real(c_float)  :: border_x1 = 0.0_c_float                 !< BorderX1.
   real(c_float)  :: border_x2 = 0.0_c_float                 !< BorderX2.
   real(c_float)  :: border_size = 0.0_c_float               !< BorderSize.
   real(c_float)  :: host_indent_x = 0.0_c_float             !< HostIndentX.
   real(c_float)  :: min_column_width = 0.0_c_float          !< MinColumnWidth.
   real(c_float)  :: outer_padding_x = 0.0_c_float           !< OuterPaddingX.
   real(c_float)  :: cell_padding_x = 0.0_c_float            !< CellPaddingX.
   real(c_float)  :: cell_spacing_x1 = 0.0_c_float           !< CellSpacingX1.
   real(c_float)  :: cell_spacing_x2 = 0.0_c_float           !< CellSpacingX2.
   real(c_float)  :: inner_width = 0.0_c_float               !< InnerWidth.
   real(c_float)  :: columns_given_width = 0.0_c_float       !< ColumnsGivenWidth.
   real(c_float)  :: columns_auto_fit_width = 0.0_c_float    !< ColumnsAutoFitWidth.
   real(c_float)  :: columns_stretch_sum_weights = 0.0_c_float !< ColumnsStretchSumWeights.
   real(c_float)  :: resized_column_next_width = 0.0_c_float !< ResizedColumnNextWidth.
   real(c_float)  :: resize_lock_min_contents_x2 = 0.0_c_float !< ResizeLockMinContentsX2.
   real(c_float)  :: ref_scale = 0.0_c_float                 !< RefScale.
   real(c_float)  :: angled_headers_height = 0.0_c_float     !< AngledHeadersHeight (no angled headers: 0).
   real(c_float)  :: angled_headers_slope = 0.0_c_float      !< AngledHeadersSlope.
   real(c_float)  :: outer_rect(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< OuterRect.
   real(c_float)  :: inner_rect(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< InnerRect.
   real(c_float)  :: work_rect(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< WorkRect.
   real(c_float)  :: inner_clip_rect(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< InnerClipRect.
   real(c_float)  :: bg_clip_rect(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< BgClipRect.
   real(c_float)  :: bg0_clip_rect_for_draw_cmd(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< Bg0ClipRectForDrawCmd.
   real(c_float)  :: bg2_clip_rect_for_draw_cmd(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< Bg2ClipRectForDrawCmd.
   real(c_float)  :: host_clip_rect(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float] !< HostClipRect.
   real(c_float)  :: host_backup_inner_clip_rect(4) = ZERO_RECT !< HostBackupInnerClipRect.
   integer(int32) :: outer_window = 0_int32                  !< OuterWindow (handle).
   integer(int32) :: inner_window = 0_int32                  !< InnerWindow (handle).
   character(len=:), allocatable :: names                    !< ColumnsNames: the labels one after the other.
   integer(int32) :: names_len = 0_int32                     !< ... characters used.
   type(ui_table_instance), allocatable :: instances(:)      !< InstanceDataFirst (0) and InstanceDataExtra (1:).
   integer(int32) :: n_instances_extra = 0_int32             !< InstanceDataExtra.Size.
   integer(int32), allocatable :: spec_user_id(:)            !< SortSpecs' ColumnUserID, by sort order (0:count - 1).
   integer(int32), allocatable :: spec_column(:)             !< SortSpecs' ColumnIndex.
   integer(int32), allocatable :: spec_order(:)              !< SortSpecs' SortOrder.
   integer(int32), allocatable :: spec_direction(:)          !< SortSpecs' SortDirection.
   integer(int32) :: specs_count = 0_int32                   !< SortSpecs.SpecsCount.
   logical        :: specs_dirty = .false.                   !< SortSpecs.SpecsDirty.
   integer(int32) :: sort_specs_count = 0_int32              !< SortSpecsCount.
   integer(int32) :: columns_enabled_count = 0_int32         !< ColumnsEnabledCount.
   integer(int32) :: columns_enabled_fixed_count = 0_int32   !< ColumnsEnabledFixedCount.
   integer(int32) :: decl_columns_count = 0_int32            !< DeclColumnsCount.
   integer(int32) :: angled_headers_count = 0_int32          !< AngledHeadersCount.
   integer(int32) :: hovered_column_body = 0_int32           !< HoveredColumnBody.
   integer(int32) :: hovered_column_border = 0_int32         !< HoveredColumnBorder.
   integer(int32) :: highlight_column_header = 0_int32       !< HighlightColumnHeader.
   integer(int32) :: auto_fit_single_column = 0_int32        !< AutoFitSingleColumn.
   integer(int32) :: resized_column = 0_int32                !< ResizedColumn.
   integer(int32) :: last_resized_column = 0_int32           !< LastResizedColumn.
   integer(int32) :: held_header_column = 0_int32            !< HeldHeaderColumn.
   integer(int32) :: last_held_header_column = 0_int32       !< LastHeldHeaderColumn.
   integer(int32) :: reorder_column = 0_int32                !< ReorderColumn.
   integer(int32) :: reorder_column_dst_order = 0_int32      !< ReorderColumnDstOrder.
   integer(int32) :: left_most_enabled_column = 0_int32      !< LeftMostEnabledColumn.
   integer(int32) :: right_most_enabled_column = 0_int32     !< RightMostEnabledColumn.
   integer(int32) :: left_most_stretched_column = 0_int32    !< LeftMostStretchedColumn.
   integer(int32) :: right_most_stretched_column = 0_int32   !< RightMostStretchedColumn.
   integer(int32) :: context_popup_column = 0_int32          !< ContextPopupColumn.
   integer(int32) :: freeze_rows_request = 0_int32           !< FreezeRowsRequest.
   integer(int32) :: freeze_rows_count = 0_int32             !< FreezeRowsCount.
   integer(int32) :: freeze_columns_request = 0_int32        !< FreezeColumnsRequest.
   integer(int32) :: freeze_columns_count = 0_int32          !< FreezeColumnsCount.
   integer(int32) :: row_cell_data_current = 0_int32         !< RowCellDataCurrent.
   integer(int32) :: dummy_draw_channel = 0_int32            !< DummyDrawChannel.
   integer(int32) :: bg2_draw_channel_current = 0_int32      !< Bg2DrawChannelCurrent.
   integer(int32) :: bg2_draw_channel_unfrozen = 0_int32     !< Bg2DrawChannelUnfrozen.
   integer(int32) :: nav_layer = 0_int32                     !< NavLayer.
   logical        :: is_layout_locked = .false.              !< IsLayoutLocked.
   logical        :: is_inside_row = .false.                 !< IsInsideRow.
   logical        :: is_new_table = .false.                  !< IsNewTable.
   logical        :: is_initializing = .false.               !< IsInitializing.
   logical        :: is_reconcile_mode = .false.             !< IsReconcileMode.
   logical        :: is_sort_specs_dirty = .false.           !< IsSortSpecsDirty.
   logical        :: is_using_headers = .false.              !< IsUsingHeaders.
   logical        :: is_context_popup_open = .false.         !< IsContextPopupOpen.
   logical        :: disable_default_context_menu = .false.  !< DisableDefaultContextMenu.
   logical        :: is_settings_request_load = .false.      !< IsSettingsRequestLoad.
   logical        :: is_settings_dirty = .false.             !< IsSettingsDirty.
   logical        :: is_default_display_order = .false.      !< IsDefaultDisplayOrder.
   logical        :: is_default_visibility = .false.         !< IsDefaultVisibility.
   logical        :: is_reset_all_request = .false.          !< IsResetAllRequest.
   logical        :: is_reset_display_order_request = .false. !< IsResetDisplayOrderRequest.
   logical        :: is_reset_visibility_request = .false.   !< IsResetVisibilityRequest.
   logical        :: is_unfrozen_rows = .false.              !< IsUnfrozenRows.
   logical        :: is_default_sizing_policy = .false.      !< IsDefaultSizingPolicy.
   logical        :: is_active_id_alive_before_table = .false. !< IsActiveIdAliveBeforeTable.
   logical        :: is_active_id_in_table = .false.         !< IsActiveIdInTable.
   logical        :: has_scrollbar_y_curr = .false.          !< HasScrollbarYCurr.
   logical        :: has_scrollbar_y_prev = .false.          !< HasScrollbarYPrev.
   logical        :: memory_compacted = .false.              !< MemoryCompacted.
   logical        :: host_skip_items = .false.               !< HostSkipItems.
endtype ui_table

type :: ui_table_temp
   !< A table's data between its Begin and its End, one per level of nested tables (`ImGuiTableTempData`).
   integer(int32) :: window_id = 0_int32                     !< WindowID: the inner window's ID.
   integer(int32) :: table_index = 0_int32                   !< TableIndex: the table's handle.
   real(c_float)  :: angled_headers_extra_width = 0.0_c_float !< AngledHeadersExtraWidth.
   real(c_float)  :: border_outer_sizes(4) = 0.0_c_float     !< BorderOuterSizes.
   type(ui_table_reconcile), allocatable :: reconcile(:)     !< ReconcileColumnsRequests.
   integer(int32) :: n_reconcile = 0_int32                   !< ... used.
   type(ui_table_column), allocatable :: old_columns(:)      !< OldColumnsData (0:old count - 1), when the count changed.
   logical        :: has_old_columns = .false.               !< OldColumnsRawData set.
   real(c_float)  :: user_outer_size(2) = 0.0_c_float        !< UserOuterSize.
   type(ui_draw_splitter) :: draw_splitter                   !< DrawSplitter.
   real(c_float)  :: host_backup_work_rect(4) = 0.0_c_float  !< HostBackupWorkRect.
   real(c_float)  :: host_backup_parent_work_rect(4) = 0.0_c_float !< HostBackupParentWorkRect.
   real(c_float)  :: host_backup_prev_line_size(2) = 0.0_c_float !< HostBackupPrevLineSize.
   real(c_float)  :: host_backup_curr_line_size(2) = 0.0_c_float !< HostBackupCurrLineSize.
   real(c_float)  :: host_backup_cursor_max_pos(2) = 0.0_c_float !< HostBackupCursorMaxPos.
   real(c_float)  :: host_backup_columns_offset = 0.0_c_float !< HostBackupColumnsOffset.
   real(c_float)  :: host_backup_item_width = 0.0_c_float   !< HostBackupItemWidth.
   integer(int32) :: host_backup_item_width_stack_size = 0_int32 !< HostBackupItemWidthStackSize.
endtype ui_table_temp

type :: ui_table_settings
   !< A table's saved settings (`ImGuiTableSettings` and its columns' `ImGuiTableColumnSettings`, as arrays).
   integer(int32) :: id = 0_int32                            !< ID (0: discarded).
   integer(int32) :: save_flags = 0_int32                    !< SaveFlags.
   real(c_float)  :: ref_scale = 0.0_c_float                 !< RefScale.
   integer(int32) :: columns_count = 0_int32                 !< ColumnsCount.
   integer(int32) :: columns_count_max = 0_int32             !< ColumnsCountMax.
   integer(int32) :: last_used_date = 0_int32                !< LastUsedDate (packed; 0: none).
   logical        :: want_apply = .false.                    !< WantApply.
   real(c_float),  allocatable :: width_or_weight(:)         !< Columns' WidthOrWeight (0:max - 1).
   integer(int32), allocatable :: col_id(:)                  !< Columns' ID.
   integer(int32), allocatable :: col_index(:)               !< Columns' Index.
   integer(int32), allocatable :: display_order(:)           !< Columns' DisplayOrder.
   integer(int32), allocatable :: sort_order(:)              !< Columns' SortOrder.
   integer(int32), allocatable :: sort_direction(:)          !< Columns' SortDirection.
   integer(int32), allocatable :: is_enabled(:)              !< Columns' IsEnabled (-1: not saved, 0, 1).
   logical,        allocatable :: is_stretch(:)              !< Columns' IsStretch.
   logical,        allocatable :: is_loaded(:)               !< Columns' IsLoaded.
endtype ui_table_settings
endmodule figure_ui_table_data
