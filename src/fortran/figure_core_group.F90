!< figure_core_group, implementation B of the seam: child regions, trees, tab bars, tables and multi-selections.
module figure_core_group
!< figure_core_group, implementation B of the seam: child regions, trees, tab bars, tables and multi-selections.
!<
!< szaghi/figure#15 G3 H9 (K11): the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_group.F90), each procedure Dear ImGui's call of A as implementation B's procedure
!< of the same name over the seam's context (figure_core_state's `cs_ctx`): figure_ui_window's `ui_begin_child`;
!< figure_ui_widgets_basic's headers and trees; figure_ui_tabbar's bars and tabs; figure_ui_table's tables; and the
!< multi-selection of native/figure_select.cpp as figure_ui_multiselect's glue (`ui_fig_multi_select_begin`, `_end`,
!< `_item`: the same statuses). Labels are passed as Fortran strings (no NUL-terminated copies, no allocation).
use, intrinsic :: iso_c_binding, only : c_bool, c_float
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_core_state, only : cs_ctx
use figure_ui_multiselect, only : ui_fig_multi_select_begin, ui_fig_multi_select_end, ui_fig_multi_select_item
use figure_ui_table, only : ui_begin_table, ui_end_table, ui_table_get_column_count, ui_table_headers_row, &
                            ui_table_next_column, ui_table_next_row, ui_table_set_column_index, ui_table_setup_column, &
                            ui_table_setup_scroll_freeze
use figure_ui_tabbar, only : ui_begin_tab_bar, ui_begin_tab_item, ui_end_tab_bar, ui_end_tab_item
use figure_ui_widgets_basic, only : ui_collapsing_header, ui_set_next_item_open, ui_tree_node_ex, ui_tree_pop
use figure_ui_window, only : ui_begin_child

implicit none
private
public :: core_begin_child_str, core_collapsing_header, core_tree_node_ex, core_tree_node_pop, core_set_next_item_open
public :: core_tab_bar_begin, core_tab_bar_end, core_tab_item_begin, core_tab_item_end
public :: core_table_begin, core_table_end, core_table_setup_scroll_freeze, core_table_setup_column
public :: core_table_headers_row, core_table_next_row, core_table_next_column, core_table_set_column_index
public :: core_table_column_count
public :: core_multi_select_begin, core_multi_select_end, core_multi_select_item

contains
   recursive function core_begin_child_str(id, w, h, child_flags, window_flags) result(visible)
   !< `BeginChild(id, ImVec2(w, h), child_flags, window_flags)`: a child region named `id`; figure_core's
   !< `core_end_child` after it, whatever the result.
   character(len=*), intent(in) :: id           !< Id of the region.
   real(real64),     intent(in) :: w, h         !< Size [pixels] (0: fill; < 0: leave that much).
   integer(int32),   intent(in) :: child_flags  !< `ImGuiChildFlags`.
   integer(int32),   intent(in) :: window_flags !< `ImGuiWindowFlags`.
   logical                      :: visible      !< Not clipped.

   visible = ui_begin_child(cs_ctx, id, real(w, c_float), real(h, c_float), child_flags, window_flags)
   endfunction core_begin_child_str

   recursive function core_collapsing_header(label, flags) result(open)
   !< `CollapsingHeader(label, flags)`.
   character(len=*), intent(in) :: label !< Label (also its id).
   integer(int32),   intent(in) :: flags !< `ImGuiTreeNodeFlags`.
   logical                      :: open  !< Open.

   open = ui_collapsing_header(cs_ctx, label, flags)
   endfunction core_collapsing_header

   recursive function core_tree_node_ex(label, flags) result(open)
   !< `TreeNodeEx(label, flags)`; `core_tree_node_pop` after it, when true.
   character(len=*), intent(in) :: label !< Label (also its id).
   integer(int32),   intent(in) :: flags !< `ImGuiTreeNodeFlags`.
   logical                      :: open  !< Open.

   open = ui_tree_node_ex(cs_ctx, label, flags)
   endfunction core_tree_node_ex

   recursive subroutine core_tree_node_pop()
   !< `TreePop`.

   call ui_tree_pop(cs_ctx)
   endsubroutine core_tree_node_pop

   recursive subroutine core_set_next_item_open(open, cond)
   !< `SetNextItemOpen(open, cond)`.
   logical,        intent(in) :: open !< Open.
   integer(int32), intent(in) :: cond !< `ImGuiCond`.

   call ui_set_next_item_open(cs_ctx, open, cond)
   endsubroutine core_set_next_item_open

   recursive function core_tab_bar_begin(id, flags) result(visible)
   !< `BeginTabBar(id, flags)`; `core_tab_bar_end` after it, when true.
   character(len=*), intent(in) :: id      !< Id of the bar.
   integer(int32),   intent(in) :: flags   !< `ImGuiTabBarFlags`.
   logical                      :: visible !< Drawn.

   visible = ui_begin_tab_bar(cs_ctx, id, flags)
   endfunction core_tab_bar_begin

   recursive subroutine core_tab_bar_end()
   !< `EndTabBar`.

   call ui_end_tab_bar(cs_ctx)
   endsubroutine core_tab_bar_end

   recursive function core_tab_item_begin(label, flags, open) result(selected)
   !< `BeginTabItem(label, p_open, flags)`: with `open`, a close button that sets it false; `core_tab_item_end` after
   !< it, when true.
   character(len=*), intent(in)              :: label    !< Label (also its id).
   integer(int32),   intent(in)              :: flags    !< `ImGuiTabItemFlags`.
   logical,          intent(inout), optional :: open     !< Open.
   logical                                   :: selected !< The selected tab.

   if (present(open)) then
      selected = ui_begin_tab_item(cs_ctx, label, open, flags)
   else
      selected = ui_begin_tab_item(cs_ctx, label, flags=flags)
   endif
   endfunction core_tab_item_begin

   recursive subroutine core_tab_item_end()
   !< `EndTabItem`.

   call ui_end_tab_item(cs_ctx)
   endsubroutine core_tab_item_end

   recursive function core_table_begin(id, columns, flags, outer_w, outer_h, inner_width) result(visible)
   !< `BeginTable(id, columns, flags, ImVec2(outer_w, outer_h), inner_width)`; `core_table_end` after it, when true.
   character(len=*), intent(in) :: id               !< Id of the table.
   integer(int32),   intent(in) :: columns          !< Columns.
   integer(int32),   intent(in) :: flags            !< `ImGuiTableFlags`.
   real(real64),     intent(in) :: outer_w, outer_h !< Outer size [pixels].
   real(real64),     intent(in) :: inner_width      !< Inner width [pixels].
   logical                      :: visible          !< Drawn.

   visible = ui_begin_table(cs_ctx, id, columns, flags, real(outer_w, c_float), real(outer_h, c_float), &
                            real(inner_width, c_float))
   endfunction core_table_begin

   recursive subroutine core_table_end()
   !< `EndTable`.

   call ui_end_table(cs_ctx)
   endsubroutine core_table_end

   recursive subroutine core_table_setup_scroll_freeze(cols, rows)
   !< `TableSetupScrollFreeze(cols, rows)`.
   integer(int32), intent(in) :: cols, rows !< Columns and rows kept in view.

   call ui_table_setup_scroll_freeze(cs_ctx, cols, rows)
   endsubroutine core_table_setup_scroll_freeze

   recursive subroutine core_table_setup_column(label, flags, init_width, user_id)
   !< `TableSetupColumn(label, flags, init_width, user_id)`.
   character(len=*), intent(in) :: label      !< Header label.
   integer(int32),   intent(in) :: flags      !< `ImGuiTableColumnFlags`.
   real(real64),     intent(in) :: init_width !< Width [pixels] or weight.
   integer(int32),   intent(in) :: user_id    !< User ID.

   call ui_table_setup_column(cs_ctx, label, flags, real(init_width, c_float), user_id)
   endsubroutine core_table_setup_column

   recursive subroutine core_table_headers_row()
   !< `TableHeadersRow`.

   call ui_table_headers_row(cs_ctx)
   endsubroutine core_table_headers_row

   recursive subroutine core_table_next_row(row_flags, min_height)
   !< `TableNextRow(row_flags, min_height)`.
   integer(int32), intent(in) :: row_flags  !< `ImGuiTableRowFlags`.
   real(real64),   intent(in) :: min_height !< Least height [pixels].

   call ui_table_next_row(cs_ctx, row_flags, real(min_height, c_float))
   endsubroutine core_table_next_row

   recursive function core_table_next_column() result(visible)
   !< `TableNextColumn`.
   logical :: visible !< The cell is visible.

   visible = ui_table_next_column(cs_ctx)
   endfunction core_table_next_column

   recursive function core_table_set_column_index(column) result(visible)
   !< `TableSetColumnIndex(column)`.
   integer(int32), intent(in) :: column  !< Column, 0-based.
   logical                    :: visible !< The cell is visible.

   visible = ui_table_set_column_index(cs_ctx, column)
   endfunction core_table_set_column_index

   recursive function core_table_column_count() result(n)
   !< `TableGetColumnCount`.
   integer(int32) :: n !< Columns of the current table.

   n = ui_table_get_column_count(cs_ctx)
   endfunction core_table_column_count

   recursive function core_multi_select_begin(ms_flags, flags, range_source) result(status)
   !< Begin a multi-selection over the items of `flags` (native fig_multi_select_begin), their flags updated by the
   !< begin's requests; `FIG_ERR_STATE` inside another.
   integer(int32),  intent(in)    :: ms_flags     !< `ImGuiMultiSelectFlags`.
   logical(c_bool), intent(inout), contiguous :: flags(:) !< One per item: selected.
   integer(int32),  intent(out)   :: range_source !< The item a shift+click extends from (0-based), -1 none.
   integer(int32)                 :: status       !< Status.

   status = ui_fig_multi_select_begin(cs_ctx, ms_flags, flags, size(flags, kind=int32), range_source)
   endfunction core_multi_select_begin

   recursive subroutine core_multi_select_end(flags)
   !< End the multi-selection (native fig_multi_select_end), its flags updated by the end's requests.
   logical(c_bool), intent(inout), contiguous :: flags(:) !< One per item: selected.

   call ui_fig_multi_select_end(cs_ctx, flags, size(flags, kind=int32))
   endsubroutine core_multi_select_end

   recursive function core_multi_select_item(index, count) result(status)
   !< The next item's index (0-based) in the multi-selection open (native fig_multi_select_item): `FIG_ERR_STATE` none
   !< open, `FIG_ERR_ARGUMENT` out of range; `count` the selection's items.
   integer(int32), intent(in)  :: index  !< 0-based.
   integer(int32), intent(out) :: count  !< Items of the selection open (-1: none).
   integer(int32)              :: status !< Status.

   status = ui_fig_multi_select_item(cs_ctx, index, count)
   endfunction core_multi_select_item
endmodule figure_core_group
