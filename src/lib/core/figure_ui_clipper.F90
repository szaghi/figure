!< figure_ui_clipper, the core's list clipper: submit only the items of a list that are visible.
module figure_ui_clipper
!< figure_ui_clipper, the core's list clipper: submit only the items of a list that are visible.
!<
!< szaghi/figure#15 P19 (combos, list boxes) and P21 (the clipper), Implementation B of the core, over
!< figure_ui_context: Dear ImGui 1.93's `ImGuiListClipper` (imgui.cpp section ImGuiListClipper) for a list of items of
!< one height in the current window, with its arithmetic (the cursor seeks in double precision from the start position,
!< the position ranges converted to item ranges as Dear ImGui converts them) so that the items submitted and the
!< cursor's positions equal Dear ImGui's bit for bit:
!<
!< - `ui_clipper_begin(clip, ctx, items_count, items_height)` (`Begin`; a height <= 0: measured on the first item),
!<   `ui_clipper_include_item` and `ui_clipper_include_items` (`IncludeItemByIndex`, `IncludeItemsByIndex`: items
!<   submitted even when clipped), `ui_clipper_step` (`Step`: true while `clip%display_start` to `clip%display_end - 1`,
!<   0-based, are to be submitted; it ends the clipper when false), `ui_clipper_end` (`End`), `ui_clipper_seek`
!<   (`SeekCursorForItem`).
!<
!< The ranges are the first item (to measure the height), the items included, the focused item's (`NavId`, when it is
!< the window's last focused one), the clip rect's; sorted and fused. The data are the clipper's own (Dear ImGui keeps
!< them in a context stack for nesting: the same here as each clipper holds its own), up to `CLIPPER_RANGES` ranges.
!< In a table (P21, figure_ui_table_core): the row in progress is ended at `Begin`, at each step and when the cursor
!< seeks, the frozen rows are submitted one by one unclipped, the skip test is the table's host's, and a seek advances
!< the table's row counters (`CurrentRow`, `RowBgColorCounter`) by the rows skipped and its row's bottom.
!< A multi-selection's box-selection active in the window (P21, figure_ui_multiselect) widens the visible range by the
!< item spacing and adds the region a scrolled box leaves outside the clip rect (`UnclipRect`).
!< Not modelled: `ImGuiListClipperFlags` (`NoSetTableRowCounters`), the keyboard navigation's move and tabbing requests
!< (P23), logging.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_ui_context

implicit none
private
public :: ui_list_clipper, CLIPPER_RANGES
public :: ui_clipper_begin, ui_clipper_include_item, ui_clipper_include_items, ui_clipper_step, ui_clipper_end
public :: ui_clipper_seek

integer(int32), parameter :: CLIPPER_RANGES = 16_int32  !< Ranges a clipper holds.

type :: ui_list_clipper
   !< A list clipper (`ImGuiListClipper` with its `ImGuiListClipperData`).
   integer(int32) :: display_start = -1_int32          !< DisplayStart: first item to submit (0-based).
   integer(int32) :: display_end = 0_int32             !< DisplayEnd: one past the last item to submit.
   integer(int32) :: items_count = -1_int32            !< ItemsCount (-1: ended).
   real(c_float)  :: items_height = 0.0_c_float        !< ItemsHeight [pixels].
   real(real64)   :: start_pos_y = 0.0_real64          !< StartPosY [pixels].
   real(real64)   :: start_seek_offset_y = 0.0_real64  !< StartSeekOffsetY [pixels].
   logical        :: active = .false.                  !< Begun and not ended (`TempData` set).
   real(c_float)  :: lossyness_offset = 0.0_c_float    !< LossynessOffset: the cursor start's loss of precision.
   integer(int32) :: step_no = 0_int32                 !< StepNo.
   integer(int32) :: items_frozen = 0_int32            !< ItemsFrozen.
   integer(int32) :: n_ranges = 0_int32                !< Ranges.
   integer(int32) :: r_min(CLIPPER_RANGES) = 0_int32   !< Ranges' Min.
   integer(int32) :: r_max(CLIPPER_RANGES) = 0_int32   !< Ranges' Max.
   logical        :: r_pos(CLIPPER_RANGES) = .false.   !< Ranges' PosToIndexConvert.
   integer(int32) :: r_off_min(CLIPPER_RANGES) = 0_int32 !< Ranges' PosToIndexOffsetMin.
   integer(int32) :: r_off_max(CLIPPER_RANGES) = 0_int32 !< Ranges' PosToIndexOffsetMax.
endtype ui_list_clipper

interface
   module subroutine ui_clipper_begin(clip, ctx, items_count, items_height)
   !< `ImGuiListClipper::Begin(items_count, items_height)`.
   type(ui_list_clipper), intent(inout)        :: clip         !< Clipper.
   type(ui_context),      intent(inout)        :: ctx          !< Context.
   integer(int32),        intent(in)           :: items_count  !< Items.
   real(c_float),         intent(in), optional :: items_height !< Items' height (default -1: measured).
   endsubroutine ui_clipper_begin

   module subroutine ui_clipper_end(clip, ctx)
   !< `ImGuiListClipper::End()`: the cursor after the last item.
   type(ui_list_clipper), intent(inout) :: clip !< Clipper.
   type(ui_context),      intent(inout) :: ctx  !< Context.
   endsubroutine ui_clipper_end

   module subroutine ui_clipper_include_items(clip, item_begin, item_end)
   !< `IncludeItemsByIndex(item_begin, item_end)`: submit the items `item_begin` to `item_end - 1` (0-based) even when
   !< clipped (before the first step).
   type(ui_list_clipper), intent(inout) :: clip       !< Clipper.
   integer(int32),        intent(in)    :: item_begin !< First item.
   integer(int32),        intent(in)    :: item_end   !< One past the last.
   endsubroutine ui_clipper_include_items

   module subroutine ui_clipper_include_item(clip, item_index)
   !< `IncludeItemByIndex(item_index)`.
   type(ui_list_clipper), intent(inout) :: clip       !< Clipper.
   integer(int32),        intent(in)    :: item_index !< Item (0-based).
   endsubroutine ui_clipper_include_item

   module subroutine ui_clipper_seek(clip, ctx, item_n)
   !< `SeekCursorForItem(item_n)`: the cursor at an item (in double precision), the previous line set up as Dear ImGui
   !< does (`ImGuiListClipper_SeekCursorAndSetupPrevLine`).
   type(ui_list_clipper), intent(in)    :: clip   !< Clipper.
   type(ui_context),      intent(inout) :: ctx    !< Context.
   integer(int32),        intent(in)    :: item_n !< Item (0-based).
   endsubroutine ui_clipper_seek

   module function ui_clipper_step(clip, ctx) result(ret)
   !< `ImGuiListClipper::Step()`: the next range of items to submit, `clip%display_start` to `clip%display_end - 1`;
   !< false (the clipper ended) when none is left.
   type(ui_list_clipper), intent(inout) :: clip !< Clipper.
   type(ui_context),      intent(inout) :: ctx  !< Context.
   logical                              :: ret  !< A range to submit.
   endfunction ui_clipper_step
endinterface
endmodule figure_ui_clipper
