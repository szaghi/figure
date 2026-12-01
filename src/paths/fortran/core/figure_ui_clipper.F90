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
use figure_ui_table_core, only : ui_table_end_row

implicit none
private
public :: ui_list_clipper, CLIPPER_RANGES
public :: ui_clipper_begin, ui_clipper_include_item, ui_clipper_include_items, ui_clipper_step, ui_clipper_end
public :: ui_clipper_seek

integer(int32), parameter :: CLIPPER_RANGES = 16_int32  !< Ranges a clipper holds.
integer(int32), parameter :: INT_MAX = huge(1_int32)     !< INT_MAX.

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

contains
   subroutine ui_clipper_begin(clip, ctx, items_count, items_height)
   !< `ImGuiListClipper::Begin(items_count, items_height)`.
   type(ui_list_clipper), intent(inout)        :: clip         !< Clipper.
   type(ui_context),      intent(inout)        :: ctx          !< Context.
   integer(int32),        intent(in)           :: items_count  !< Items.
   real(c_float),         intent(in), optional :: items_height !< Items' height (default -1: measured).
   real(real64)                                :: hy           !< The window's cursor start in double.
   integer(int32)                              :: t            !< Table.

   t = ui_current_table(ctx)
   if (t > 0_int32) then
      if (ctx%tables(t)%is_inside_row) call ui_table_end_row(ctx, t)
   endif
   associate(win => ctx%windows(ctx%current_window))
   clip%start_pos_y = real(win%cursor_pos(2), real64)
   clip%items_height = -1.0_c_float
   if (present(items_height)) clip%items_height = items_height
   clip%items_count = items_count
   clip%display_start = -1_int32
   clip%display_end = 0_int32
   clip%step_no = 0_int32
   clip%items_frozen = 0_int32
   clip%n_ranges = 0_int32
   ! DC.CursorStartPosLossyness.y, as Begin computes it
   hy = real(win%pos(2), real64) + real(win%window_padding(2), real64) - real(win%scroll(2), real64) + &
        real(win%deco_outer_y1, real64)
   clip%lossyness_offset = real(hy - real(win%cursor_start_pos(2), real64), c_float)
   clip%start_seek_offset_y = real(clip%lossyness_offset, real64)
   clip%active = .true.
   endassociate
   endsubroutine ui_clipper_begin

   subroutine ui_clipper_end(clip, ctx)
   !< `ImGuiListClipper::End()`: the cursor after the last item.
   type(ui_list_clipper), intent(inout) :: clip !< Clipper.
   type(ui_context),      intent(inout) :: ctx  !< Context.

   if (clip%active) then
      if (clip%items_count >= 0_int32 .and. clip%items_count < INT_MAX .and. clip%display_start >= 0_int32) &
         call ui_clipper_seek(clip, ctx, clip%items_count)
      clip%step_no = clip%n_ranges
      clip%active = .false.
   endif
   clip%display_start = clip%items_count
   clip%display_end = clip%items_count
   clip%items_count = -1_int32
   endsubroutine ui_clipper_end

   subroutine ui_clipper_include_items(clip, item_begin, item_end)
   !< `IncludeItemsByIndex(item_begin, item_end)`: submit the items `item_begin` to `item_end - 1` (0-based) even when
   !< clipped (before the first step).
   type(ui_list_clipper), intent(inout) :: clip       !< Clipper.
   integer(int32),        intent(in)    :: item_begin !< First item.
   integer(int32),        intent(in)    :: item_end   !< One past the last.

   if (item_begin < item_end) call push_range(clip, item_begin, item_end, .false., 0_int32, 0_int32)
   endsubroutine ui_clipper_include_items

   subroutine ui_clipper_include_item(clip, item_index)
   !< `IncludeItemByIndex(item_index)`.
   type(ui_list_clipper), intent(inout) :: clip       !< Clipper.
   integer(int32),        intent(in)    :: item_index !< Item (0-based).

   call ui_clipper_include_items(clip, item_index, item_index + 1_int32)
   endsubroutine ui_clipper_include_item

   subroutine ui_clipper_seek(clip, ctx, item_n)
   !< `SeekCursorForItem(item_n)`: the cursor at an item (in double precision), the previous line set up as Dear ImGui
   !< does (`ImGuiListClipper_SeekCursorAndSetupPrevLine`).
   type(ui_list_clipper), intent(in)    :: clip   !< Clipper.
   type(ui_context),      intent(inout) :: ctx    !< Context.
   integer(int32),        intent(in)    :: item_n !< Item (0-based).
   real(c_float)                        :: pos_y  !< Its position.
   real(c_float)                        :: off_y  !< The seek's distance.
   integer(int32)                       :: t      !< Table.
   integer(int32)                       :: row_increase !< Rows skipped.

   pos_y = real(clip%start_pos_y + clip%start_seek_offset_y + real(item_n, real64) * real(clip%items_height, real64), &
                c_float)
   associate(win => ctx%windows(ctx%current_window))
   off_y = pos_y - win%cursor_pos(2)
   win%cursor_pos(2) = pos_y
   win%cursor_max_pos(2) = im_max(win%cursor_max_pos(2), pos_y - ctx%style%item_spacing(2))
   win%cursor_pos_prev_line(2) = win%cursor_pos(2) - clip%items_height
   win%prev_line_size(2) = clip%items_height - ctx%style%item_spacing(2)
   endassociate
   t = ui_current_table(ctx)
   if (t > 0_int32) then
      if (ctx%tables(t)%is_inside_row) call ui_table_end_row(ctx, t)
      row_increase = int((off_y / clip%items_height) + 0.5_c_float, int32)
      if (row_increase > 0_int32) then
         ctx%tables(t)%current_row = ctx%tables(t)%current_row + row_increase
         ctx%tables(t)%row_bg_color_counter = ctx%tables(t)%row_bg_color_counter + row_increase
      endif
      ctx%tables(t)%row_pos_y2 = ctx%windows(ctx%current_window)%cursor_pos(2)
   endif
   endsubroutine ui_clipper_seek

   function ui_clipper_step(clip, ctx) result(ret)
   !< `ImGuiListClipper::Step()`: the next range of items to submit, `clip%display_start` to `clip%display_end - 1`;
   !< false (the clipper ended) when none is left.
   type(ui_list_clipper), intent(inout) :: clip !< Clipper.
   type(ui_context),      intent(inout) :: ctx  !< Context.
   logical                              :: ret  !< A range to submit.

   ret = step_internal(clip, ctx)
   if (ret .and. clip%display_start >= clip%display_end) ret = .false.
   if (.not. ret) call ui_clipper_end(clip, ctx)
   endfunction ui_clipper_step

   function step_internal(clip, ctx) result(ret)
   !< `ImGuiListClipper_StepInternal`.
   type(ui_list_clipper), intent(inout) :: clip    !< Clipper.
   type(ui_context),      intent(inout) :: ctx     !< Context.
   logical                              :: ret     !< A range to submit.
   integer(int32)                       :: w       !< Window.
   integer(int32)                       :: already !< Items submitted.
   integer(int32)                       :: k       !< Range.
   integer(int32)                       :: m1, m2  !< Item offsets of a range's positions.
   real(c_float)                        :: nav(4)  !< The focused item's rect.
   logical                              :: calc    !< Compute the ranges.
   integer(int32)                       :: t       !< Table.
   real(c_float)                        :: min_y, max_y, pad_y !< The visible range [pixels], the box's padding.

   ret = .false.
   if (.not. clip%active) return
   w = ctx%current_window
   t = ui_current_table(ctx)
   if (t > 0_int32) then
      if (ctx%tables(t)%is_inside_row) call ui_table_end_row(ctx, t)
   endif
   if (clip%items_count == 0_int32) return
   if (t > 0_int32) then ! GetSkipItemForListClipping
      if (ctx%tables(t)%host_skip_items) return
   elseif (ctx%windows(w)%skip_items) then
      return
   endif
   ! in a table's frozen rows: the items one by one, unclipped
   if (clip%step_no == 0_int32 .and. t > 0_int32) then
      if (.not. ctx%tables(t)%is_unfrozen_rows) then
         clip%display_start = clip%items_frozen
         clip%display_end = min(clip%items_frozen + 1_int32, clip%items_count)
         if (clip%display_start < clip%display_end) clip%items_frozen = clip%items_frozen + 1_int32
         ret = .true.
         return
      endif
   endif
   calc = .false.
   ! step 0: the first item submitted to measure the height
   if (clip%step_no == 0_int32) then
      clip%start_pos_y = real(ctx%windows(w)%cursor_pos(2), real64)
      if (clip%items_height <= 0.0_c_float) then
         call push_front_range(clip, clip%items_frozen, clip%items_frozen + 1_int32)
         clip%display_start = max(clip%r_min(1), clip%items_frozen)
         clip%display_end = min(clip%r_max(1), clip%items_count)
         clip%step_no = 1_int32
         ret = .true.
         return
      endif
      calc = .true.
   endif
   ! step 1: the height from the first range
   if (clip%items_height <= 0.0_c_float) then
      if (above_integer_precision(real(clip%start_pos_y, c_float)) .or. &
          above_integer_precision(ctx%windows(w)%cursor_pos(2))) then
         clip%items_height = ctx%windows(w)%prev_line_size(2) + ctx%style%item_spacing(2)
         ctx%windows(w)%cursor_pos(2) = real(clip%start_pos_y + real(clip%items_height, real64), c_float)
      else
         clip%items_height = real(real(ctx%windows(w)%cursor_pos(2), real64) - clip%start_pos_y, c_float) / &
                             real(clip%display_end - clip%display_start, c_float)
      endif
      if (clip%items_height == 0.0_c_float .and. clip%items_count == INT_MAX) return
      if (clip%items_height <= 0.0_c_float) return
      calc = .true.
   endif
   ! steps 0 or 1: the ranges of the visible items
   already = clip%display_end
   if (calc) then
      clip%start_seek_offset_y = real(clip%lossyness_offset, real64) - &
                                 real(clip%items_frozen, real64) * real(clip%items_height, real64)
      associate(win => ctx%windows(w))
      if (ctx%nav_id /= 0_int32 .and. win%nav_last_ids(0) == ctx%nav_id) then
         nav = win%nav_rect_rel(:, 0)
         nav = [nav(1) + win%cursor_start_pos(1), nav(2) + win%cursor_start_pos(2), nav(3) + win%cursor_start_pos(1), &
                nav(4) + win%cursor_start_pos(2)]
         call push_range(clip, int(nav(2), int32), int(nav(4), int32), .true., 0_int32, 0_int32)
      endif
      min_y = win%clip_rect(2)
      max_y = win%clip_rect(4)
      if (ctx%box_select%is_active .and. ctx%box_select%window == w) then ! P21: a box-selection's rows
         pad_y = ctx%style%item_spacing(2)
         min_y = min_y - pad_y
         max_y = max_y + pad_y
         if (ctx%box_select%unclip_mode) call push_range(clip, int(ctx%box_select%unclip_rect(2) - pad_y, int32), &
                                                         int(ctx%box_select%unclip_rect(4) + pad_y, int32), .true., &
                                                         0_int32, 0_int32)
      endif
      call push_range(clip, int(min_y, int32), int(max_y, int32), .true., 0_int32, 0_int32)
      do k = 1_int32, clip%n_ranges
         if (.not. clip%r_pos(k)) cycle
         m1 = int((real(clip%r_min(k), real64) - real(win%cursor_pos(2), real64) - real(clip%lossyness_offset, real64)) / &
                  real(clip%items_height, real64), int32)
         m2 = int(((real(clip%r_max(k), real64) - real(win%cursor_pos(2), real64) - real(clip%lossyness_offset, real64)) / &
                   real(clip%items_height, real64)) + real(0.999999_c_float, real64), int32)
         clip%r_min(k) = clamp_i(already + m1 + clip%r_off_min(k), already, clip%items_count - 1_int32)
         clip%r_max(k) = clamp_i(already + m2 + clip%r_off_max(k), clip%r_min(k) + 1_int32, clip%items_count)
         clip%r_pos(k) = .false.
      enddo
      endassociate
      call sort_and_fuse_ranges(clip, clip%step_no)
   endif
   ! steps 0+ (known height) or 1+: the next range
   do while (clip%step_no < clip%n_ranges)
      clip%display_start = max(clip%r_min(clip%step_no + 1_int32), already)
      clip%display_end = min(clip%r_max(clip%step_no + 1_int32), clip%items_count)
      clip%step_no = clip%step_no + 1_int32
      if (clip%display_start >= clip%display_end) cycle
      if (clip%display_start > already) call ui_clipper_seek(clip, ctx, clip%display_start)
      ret = .true.
      return
   enddo
   ! after the last step: the cursor at the end of the list
   if (clip%items_count < INT_MAX) call ui_clipper_seek(clip, ctx, clip%items_count)
   endfunction step_internal

   pure function above_integer_precision(f) result(yes)
   !< `ImIsFloatAboveGuaranteedIntegerPrecision(f)`.
   real(c_float), intent(in) :: f   !< Value.
   logical                   :: yes !< Beyond 2^24 in magnitude.

   yes = f <= -16777216.0_c_float .or. f >= 16777216.0_c_float
   endfunction above_integer_precision

   pure function clamp_i(v, mn, mx) result(r)
   !< `ImClamp` of integers.
   integer(int32), intent(in) :: v  !< Value.
   integer(int32), intent(in) :: mn !< Lower bound.
   integer(int32), intent(in) :: mx !< Upper bound.
   integer(int32)             :: r  !< Clamped.

   if (v < mn) then
      r = mn
   elseif (v > mx) then
      r = mx
   else
      r = v
   endif
   endfunction clamp_i

   subroutine push_range(clip, rmin, rmax, pos, off_min, off_max)
   !< A range appended (`Ranges.push_back`; beyond `CLIPPER_RANGES` the range is dropped).
   type(ui_list_clipper), intent(inout) :: clip    !< Clipper.
   integer(int32),        intent(in)    :: rmin    !< Min.
   integer(int32),        intent(in)    :: rmax    !< Max.
   logical,               intent(in)    :: pos     !< Positions to convert to indices.
   integer(int32),        intent(in)    :: off_min !< Offset added to Min once converted.
   integer(int32),        intent(in)    :: off_max !< Offset added to Max once converted.

   if (clip%n_ranges >= CLIPPER_RANGES) return
   clip%n_ranges = clip%n_ranges + 1_int32
   clip%r_min(clip%n_ranges) = rmin
   clip%r_max(clip%n_ranges) = rmax
   clip%r_pos(clip%n_ranges) = pos
   clip%r_off_min(clip%n_ranges) = off_min
   clip%r_off_max(clip%n_ranges) = off_max
   endsubroutine push_range

   subroutine push_front_range(clip, rmin, rmax)
   !< A range of indices inserted first (`Ranges.push_front`).
   type(ui_list_clipper), intent(inout) :: clip !< Clipper.
   integer(int32),        intent(in)    :: rmin !< Min.
   integer(int32),        intent(in)    :: rmax !< Max.
   integer(int32)                       :: k    !< Counter.

   if (clip%n_ranges >= CLIPPER_RANGES) clip%n_ranges = CLIPPER_RANGES - 1_int32
   do k = clip%n_ranges, 1_int32, -1_int32
      clip%r_min(k + 1_int32) = clip%r_min(k)
      clip%r_max(k + 1_int32) = clip%r_max(k)
      clip%r_pos(k + 1_int32) = clip%r_pos(k)
      clip%r_off_min(k + 1_int32) = clip%r_off_min(k)
      clip%r_off_max(k + 1_int32) = clip%r_off_max(k)
   enddo
   clip%n_ranges = clip%n_ranges + 1_int32
   clip%r_min(1) = rmin
   clip%r_max(1) = rmax
   clip%r_pos(1) = .false.
   clip%r_off_min(1) = 0_int32
   clip%r_off_max(1) = 0_int32
   endsubroutine push_front_range

   subroutine sort_and_fuse_ranges(clip, offset)
   !< `ImGuiListClipper_SortAndFuseRanges(ranges, offset)`: the ranges from `offset` (0-based) sorted by Min (a bubble
   !< sort, as Dear ImGui's) and the overlapping or touching ones fused.
   type(ui_list_clipper), intent(inout) :: clip     !< Clipper.
   integer(int32),        intent(in)    :: offset   !< First range sorted (0-based).
   integer(int32)                       :: sort_end !< Bubble's end.
   integer(int32)                       :: i        !< Range (0-based).
   integer(int32)                       :: k        !< Counter.
   integer(int32)                       :: t        !< Swap.
   logical                              :: tl       !< Swap.

   if (clip%n_ranges - offset <= 1_int32) return
   do sort_end = clip%n_ranges - offset - 1_int32, 1_int32, -1_int32
      do i = offset, sort_end + offset - 1_int32
         if (clip%r_min(i + 1_int32) > clip%r_min(i + 2_int32)) then
            t = clip%r_min(i + 1_int32) ; clip%r_min(i + 1_int32) = clip%r_min(i + 2_int32) ; clip%r_min(i + 2_int32) = t
            t = clip%r_max(i + 1_int32) ; clip%r_max(i + 1_int32) = clip%r_max(i + 2_int32) ; clip%r_max(i + 2_int32) = t
            tl = clip%r_pos(i + 1_int32) ; clip%r_pos(i + 1_int32) = clip%r_pos(i + 2_int32) ; clip%r_pos(i + 2_int32) = tl
            t = clip%r_off_min(i + 1_int32)
            clip%r_off_min(i + 1_int32) = clip%r_off_min(i + 2_int32)
            clip%r_off_min(i + 2_int32) = t
            t = clip%r_off_max(i + 1_int32)
            clip%r_off_max(i + 1_int32) = clip%r_off_max(i + 2_int32)
            clip%r_off_max(i + 2_int32) = t
         endif
      enddo
   enddo
   i = 1_int32 + offset
   do while (i < clip%n_ranges)
      if (clip%r_max(i) < clip%r_min(i + 1_int32)) then
         i = i + 1_int32
         cycle
      endif
      clip%r_min(i) = min(clip%r_min(i), clip%r_min(i + 1_int32))
      clip%r_max(i) = max(clip%r_max(i), clip%r_max(i + 1_int32))
      do k = i + 1_int32, clip%n_ranges - 1_int32
         clip%r_min(k) = clip%r_min(k + 1_int32)
         clip%r_max(k) = clip%r_max(k + 1_int32)
         clip%r_pos(k) = clip%r_pos(k + 1_int32)
         clip%r_off_min(k) = clip%r_off_min(k + 1_int32)
         clip%r_off_max(k) = clip%r_off_max(k + 1_int32)
      enddo
      clip%n_ranges = clip%n_ranges - 1_int32
   enddo
   endsubroutine sort_and_fuse_ranges
endmodule figure_ui_clipper
