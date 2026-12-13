!< figure_core_group, the core's child regions by name, headers, trees, tab bars, tables and multi-selections.
module figure_core_group
!< figure_core_group, the core's child regions by name, headers, trees, tab bars, tables and multi-selections.
!<
!< szaghi/figure#15 G3 H9 (K11), implementation A (over Dear ImGui, through cimgui and the native layer's entries of
!< native/figure_select.cpp, with no behaviour of its own): what src/lib's figure_group, figure_imgui and figure_process
!< ask of the core about the containers of items, each procedure the one call src/lib made before, with the same
!< arguments:
!<
!< - a child region named by a string (`core_begin_child_str`; figure_core's `core_begin_child` takes an ID), a
!<   collapsing header (`core_collapsing_header`), a tree node and its pop (`core_tree_node_ex`, `core_tree_node_pop`),
!<   the next node opened or closed (`core_set_next_item_open`);
!< - tab bars and tabs (`core_tab_bar_begin`, `core_tab_bar_end`, `core_tab_item_begin`, `core_tab_item_end`);
!< - tables: begin and end (`core_table_begin`, `core_table_end`), frozen rows and columns
!<   (`core_table_setup_scroll_freeze`), columns declared (`core_table_setup_column`), the headers row
!<   (`core_table_headers_row`), rows and cells (`core_table_next_row`, `core_table_next_column`,
!<   `core_table_set_column_index`), the number of columns (`core_table_column_count`);
!< - the multi-selection of the native layer (figure_select.cpp: `core_multi_select_begin`, `core_multi_select_end`,
!<   `core_multi_select_item`), its statuses the native layer's (`FIG_OK`, `FIG_ERR_*`).
!<
!< Sizes are `real(real64)` [pixels], given to Dear ImGui in single precision. Kept beside figure_core (one module per
!< subject, as figure_core_scope): implementation B of the core provides the same names
!< (src/paths/fortran/core/seam/figure_core_group.F90) when the Fortran path moves to it.
use, intrinsic :: iso_c_binding, only : c_bool, c_float, c_int, c_loc, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_base, only : cstr
use figure_c_native, only : fig_multi_select_begin, fig_multi_select_end, fig_multi_select_item
use figure_cimgui, only : im_vec2, igBeginChild_Str, igBeginTabBar, igBeginTabItem, igBeginTable,                     &
                          igCollapsingHeader_TreeNodeFlags, igEndTabBar, igEndTabItem, igEndTable, igSetNextItemOpen, &
                          igTableGetColumnCount, igTableHeadersRow, igTableNextColumn, igTableNextRow,                &
                          igTableSetColumnIndex, igTableSetupColumn, igTableSetupScrollFreeze, igTreeNodeEx_Str,      &
                          igTreePop

implicit none
private
public :: core_begin_child_str, core_collapsing_header, core_tree_node_ex, core_tree_node_pop, core_set_next_item_open
public :: core_tab_bar_begin, core_tab_bar_end, core_tab_item_begin, core_tab_item_end
public :: core_table_begin, core_table_end, core_table_setup_scroll_freeze, core_table_setup_column
public :: core_table_headers_row, core_table_next_row, core_table_next_column, core_table_set_column_index
public :: core_table_column_count
public :: core_multi_select_begin, core_multi_select_end, core_multi_select_item

contains
   ! ---- child regions, headers, trees --------------------------------------------------------------------------------
   recursive function core_begin_child_str(id, w, h, child_flags, window_flags) result(visible)
   !< `BeginChild(id, ImVec2(w, h), child_flags, window_flags)`: a child region named `id`; figure_core's
   !< `core_end_child` after it, whatever the result.
   character(len=*), intent(in) :: id           !< Id of the region.
   real(real64),     intent(in) :: w, h         !< Size [pixels] (0: fill; < 0: leave that much).
   integer(int32),   intent(in) :: child_flags  !< `ImGuiChildFlags`.
   integer(int32),   intent(in) :: window_flags !< `ImGuiWindowFlags`.
   logical                      :: visible      !< Not clipped.

   visible = logical(igBeginChild_Str(cstr(id), im_vec2(real(w, c_float), real(h, c_float)), int(child_flags, c_int), &
                                      int(window_flags, c_int)))
   endfunction core_begin_child_str

   recursive function core_collapsing_header(label, flags) result(open)
   !< `CollapsingHeader(label, flags)`.
   character(len=*), intent(in) :: label !< Label (also its id).
   integer(int32),   intent(in) :: flags !< `ImGuiTreeNodeFlags`.
   logical                      :: open  !< Open.

   open = logical(igCollapsingHeader_TreeNodeFlags(cstr(label), int(flags, c_int)))
   endfunction core_collapsing_header

   recursive function core_tree_node_ex(label, flags) result(open)
   !< `TreeNodeEx(label, flags)`; `core_tree_node_pop` after it, when true.
   character(len=*), intent(in) :: label !< Label (also its id).
   integer(int32),   intent(in) :: flags !< `ImGuiTreeNodeFlags`.
   logical                      :: open  !< Open.

   open = logical(igTreeNodeEx_Str(cstr(label), int(flags, c_int)))
   endfunction core_tree_node_ex

   recursive subroutine core_tree_node_pop()
   !< `TreePop`.

   call igTreePop()
   endsubroutine core_tree_node_pop

   recursive subroutine core_set_next_item_open(open, cond)
   !< `SetNextItemOpen(open, cond)`.
   logical,        intent(in) :: open !< Open.
   integer(int32), intent(in) :: cond !< `ImGuiCond`.

   call igSetNextItemOpen(logical(open, c_bool), int(cond, c_int))
   endsubroutine core_set_next_item_open

   ! ---- tab bars -----------------------------------------------------------------------------------------------------
   recursive function core_tab_bar_begin(id, flags) result(visible)
   !< `BeginTabBar(id, flags)`; `core_tab_bar_end` after it, when true.
   character(len=*), intent(in) :: id      !< Id of the bar.
   integer(int32),   intent(in) :: flags   !< `ImGuiTabBarFlags`.
   logical                      :: visible !< Drawn.

   visible = logical(igBeginTabBar(cstr(id), int(flags, c_int)))
   endfunction core_tab_bar_begin

   recursive subroutine core_tab_bar_end()
   !< `EndTabBar`.

   call igEndTabBar()
   endsubroutine core_tab_bar_end

   recursive function core_tab_item_begin(label, flags, open) result(selected)
   !< `BeginTabItem(label, p_open, flags)`: with `open`, a close button that sets it false; `core_tab_item_end` after
   !< it, when true.
   character(len=*), intent(in)              :: label    !< Label (also its id).
   integer(int32),   intent(in)              :: flags    !< `ImGuiTabItemFlags`.
   logical,          intent(inout), optional :: open     !< Open.
   logical                                   :: selected !< The selected tab.
   logical(c_bool), target                   :: o        !< C copy of `open`.
   type(c_ptr)                               :: p        !< bool* or null.

   p = c_null_ptr
   if (present(open)) then
      o = logical(open, c_bool)
      p = c_loc(o)
   endif
   selected = logical(igBeginTabItem(cstr(label), p, int(flags, c_int)))
   if (present(open)) open = logical(o)
   endfunction core_tab_item_begin

   recursive subroutine core_tab_item_end()
   !< `EndTabItem`.

   call igEndTabItem()
   endsubroutine core_tab_item_end

   ! ---- tables -------------------------------------------------------------------------------------------------------
   recursive function core_table_begin(id, columns, flags, outer_w, outer_h, inner_width) result(visible)
   !< `BeginTable(id, columns, flags, ImVec2(outer_w, outer_h), inner_width)`; `core_table_end` after it, when true.
   character(len=*), intent(in) :: id               !< Id of the table.
   integer(int32),   intent(in) :: columns          !< Columns.
   integer(int32),   intent(in) :: flags            !< `ImGuiTableFlags`.
   real(real64),     intent(in) :: outer_w, outer_h !< Outer size [pixels].
   real(real64),     intent(in) :: inner_width      !< Inner width [pixels].
   logical                      :: visible          !< Drawn.

   visible = logical(igBeginTable(cstr(id), int(columns, c_int), int(flags, c_int), &
                                  im_vec2(real(outer_w, c_float), real(outer_h, c_float)), real(inner_width, c_float)))
   endfunction core_table_begin

   recursive subroutine core_table_end()
   !< `EndTable`.

   call igEndTable()
   endsubroutine core_table_end

   recursive subroutine core_table_setup_scroll_freeze(cols, rows)
   !< `TableSetupScrollFreeze(cols, rows)`.
   integer(int32), intent(in) :: cols, rows !< Columns and rows kept in view.

   call igTableSetupScrollFreeze(int(cols, c_int), int(rows, c_int))
   endsubroutine core_table_setup_scroll_freeze

   recursive subroutine core_table_setup_column(label, flags, init_width, user_id)
   !< `TableSetupColumn(label, flags, init_width, user_id)`.
   character(len=*), intent(in) :: label      !< Header label.
   integer(int32),   intent(in) :: flags      !< `ImGuiTableColumnFlags`.
   real(real64),     intent(in) :: init_width !< Width [pixels] or weight.
   integer(int32),   intent(in) :: user_id    !< User ID.

   call igTableSetupColumn(cstr(label), int(flags, c_int), real(init_width, c_float), int(user_id, c_int))
   endsubroutine core_table_setup_column

   recursive subroutine core_table_headers_row()
   !< `TableHeadersRow`.

   call igTableHeadersRow()
   endsubroutine core_table_headers_row

   recursive subroutine core_table_next_row(row_flags, min_height)
   !< `TableNextRow(row_flags, min_height)`.
   integer(int32), intent(in) :: row_flags  !< `ImGuiTableRowFlags`.
   real(real64),   intent(in) :: min_height !< Least height [pixels].

   call igTableNextRow(int(row_flags, c_int), real(min_height, c_float))
   endsubroutine core_table_next_row

   recursive function core_table_next_column() result(visible)
   !< `TableNextColumn`.
   logical :: visible !< The cell is visible.

   visible = logical(igTableNextColumn())
   endfunction core_table_next_column

   recursive function core_table_set_column_index(column) result(visible)
   !< `TableSetColumnIndex(column)`.
   integer(int32), intent(in) :: column  !< Column, 0-based.
   logical                    :: visible !< The cell is visible.

   visible = logical(igTableSetColumnIndex(int(column, c_int)))
   endfunction core_table_set_column_index

   recursive function core_table_column_count() result(n)
   !< `TableGetColumnCount`.
   integer(int32) :: n !< Columns of the current table.

   n = int(igTableGetColumnCount(), int32)
   endfunction core_table_column_count

   ! ---- multi-selection ----------------------------------------------------------------------------------------------
   recursive function core_multi_select_begin(ms_flags, flags, range_source) result(status)
   !< Begin a multi-selection over the items of `flags` (native fig_multi_select_begin), their flags updated by the
   !< begin's requests; `FIG_ERR_STATE` inside another.
   integer(int32),  intent(in)    :: ms_flags     !< `ImGuiMultiSelectFlags`.
   logical(c_bool), intent(inout), contiguous :: flags(:) !< One per item: selected.
   integer(int32),  intent(out)   :: range_source !< The item a shift+click extends from (0-based), -1 none.
   integer(int32)                 :: status       !< Status.
   integer(c_int)                 :: src          !< C copy of `range_source`.

   status = int(fig_multi_select_begin(int(ms_flags, c_int), flags, int(size(flags), c_int), src), int32)
   range_source = int(src, int32)
   endfunction core_multi_select_begin

   recursive subroutine core_multi_select_end(flags)
   !< End the multi-selection (native fig_multi_select_end), its flags updated by the end's requests.
   logical(c_bool), intent(inout), contiguous :: flags(:) !< One per item: selected.

   call fig_multi_select_end(flags, int(size(flags), c_int))
   endsubroutine core_multi_select_end

   recursive function core_multi_select_item(index, count) result(status)
   !< The next item's index (0-based) in the multi-selection open (native fig_multi_select_item): `FIG_ERR_STATE` none
   !< open, `FIG_ERR_ARGUMENT` out of range; `count` the selection's items.
   integer(int32), intent(in)  :: index  !< 0-based.
   integer(int32), intent(out) :: count  !< Items of the selection open (-1: none).
   integer(int32)              :: status !< Status.
   integer(c_int)              :: n      !< C copy of `count`.

   status = int(fig_multi_select_item(int(index, c_int), n), int32)
   count = int(n, int32)
   endfunction core_multi_select_item
endmodule figure_core_group
