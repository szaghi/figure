!< figure_ui_tabbar, the core's tab bars: tab bars, tabs, tab buttons, their layout, selection, closing and reordering.
module figure_ui_tabbar
!< figure_ui_tabbar, the core's tab bars: tab bars, tabs, tab buttons, their layout, selection, closing and reordering.
!<
!< szaghi/figure#15 P24, Implementation B of the core, over figure_ui_context, figure_ui_window and the widgets: Dear
!< ImGui 1.93's imgui_widgets.cpp sections BeginTabBar, EndTabBar and BeginTabItem, EndTabItem, with its arithmetic in
!< `real(c_float)` in the same order. The tab bars live in the context by integer handle (figure_ui_tabbar_data's
!< `ui_tab_bar`, `ctx%tab_bars`); the explicit ones are found by their ID (`g.TabBars`), a dock node's is allocated by
!< handle (`ui_tab_bar_new`) and owned by its node.
!<
!< The public calls (FIGURE's `igBeginTabBar`, `igEndTabBar`, `igBeginTabItem`, `igEndTabItem`, `igTabItemButton`,
!< `igSetTabItemClosed`):
!< - `ui_begin_tab_bar` (`BeginTabBar(str_id, flags)`), `ui_end_tab_bar` (`EndTabBar`): a bar a frame high spanning
!<   the work rect, its ID pushed between them; begun twice in a frame it appends (`BeginCount`);
!< - `ui_begin_tab_item` (`BeginTabItem(label, p_open, flags)`: true when the tab's contents are visible, its ID
!<   pushed until `ui_end_tab_item`, `EndTabItem`), `ui_tab_item_button` (`TabItemButton(label, flags)`: a tab that
!<   acts as a button, true when clicked), `ui_set_tab_item_closed` (`SetTabItemClosed(label)`: a tab closed by the
!<   program, removed by the next layout without a frame of lag).
!<
!< The behaviour behind them: the layout once a frame (`TabBarLayout`, run by the first tab of the frame so that
!< `SetTabItemClosed` can come first): the tabs not submitted last frame or closed are removed, the sections (leading,
!< central, trailing: `ImGuiTabItemFlags_Leading`, `_Trailing`) sorted, the widths (the label's, a close button's or
!< the unsaved marker's room, at most 20 font sizes, `SetNextItemWidth`'s) shrunk when they do not fit
!< (`ShrinkWidths`: the widest first, to `style.TabMinWidthShrink` with `FittingPolicyMixed`, to 1 with
!< `FittingPolicyShrink`; rounded down, the remainder given back one pixel at a time), the central section scrolled
!< otherwise (`FittingPolicyScroll`, and `Mixed` past the shrink: the scroll arrows `##<` `##>` at the right end,
!< repeating, selecting the previous or next tab; the wheel over the bar; the scrolling animated to its target at a
!< speed that reaches it in 0.3 s, teleporting when far), the list popup `##v` at the left end
!< (`TabListPopupButton`: a combo of the tabs as selectables), the selected tab followed when the bar narrows or a tab
!< is selected, the selection kept across frames (`SelectedTabId`; lost, the most recently selected tab; a new tab
!< selected with `AutoSelectNewTabs`, `SetSelected`; the first tab's contents shown on the bar's first frame);
!< selection by a click (on the press; a tab button on the release), by a right click, by the keyboard (a tab is a
!< navigation item: the arrows move along the bar, Space or Enter selects, the bar scrolls to the tab moved to); the
!< close button (`p_open`; always on the selected tab, on hover on the others, as `style.TabCloseButtonMinWidth*`;
!< the middle button too unless `NoCloseWithMiddleMouseButton`) and the unsaved marker (`UnsavedDocument`: a bullet
!< in the close button's place, the button shown on hover; such a tab is only selected by a close, the program
!< deciding); reordering by dragging (`Reorderable`: the tab dragged past its neighbours' edges moves across them,
!< within its section, not across a `NoReorder` tab); the tooltip of a clipped label; the draw (the tab's shape, its
!< top corners rounded by `style.TabRounding`, its border by `style.TabBorderSize`, the bar's separator, the selected
!< tab's overline with `DrawSelectedOverline`, the label clipped with an ellipsis, the colours by state: hovered,
!< selected, the bar focused or dimmed).
!<
!< The internal entry points, for the dock nodes' tab bars (P24's docking, K2):
!< - `ui_tab_bar_new` (a tab bar owned by the caller, `IM_NEW(ImGuiTabBar)`), `ui_tab_bar_get_or_add`,
!<   `ui_tab_bar_find_by_id` (the explicit bars' pool), `ui_tab_bar_remove` (`TabBarRemove`, or a node's bar freed);
!< - `ui_begin_tab_bar_ex(ctx, b, bb, flags)` (`BeginTabBarEx`: the caller sets the bar's `id` and its separator's
!<   `separator_min_x`, `separator_max_x`; with `UI_TAB_BAR_DOCK_NODE` no ID is pushed), then `ui_end_tab_bar`;
!< - `ui_tab_item_ex(ctx, b, label, flags, p_open, docked_window, tab_id, can_undock, undock)` (`TabItemEx`): a tab
!<   by label, or a docked window's tab (`docked_window` its handle, `tab_id` its `TabId`, the label its name): its
!<   ID is `tab_id`, its close button's seeded by the window's ID; dragged vertically out of the bar, or past either
!<   end, with `can_undock` (the window movable, the node undockable), the window becomes the moving window, its
!<   title bar active, and `undock` is set for the caller to queue the undocking (`DockContextQueueUndockWindow`);
!< - `ui_tab_bar_add_tab` (`TabBarAddTab`: a docked window's tab registered before it is submitted, its width known
!<   to the next layout), `ui_tab_bar_remove_tab` (`TabBarRemoveTab`), `ui_tab_bar_close_tab` (`TabBarCloseTab`),
!<   `ui_tab_bar_queue_focus` (`TabBarQueueFocus`), `ui_tab_bar_queue_reorder` (`TabBarQueueReorder`),
!<   `ui_tab_bar_queue_reorder_from_mouse_pos`, `ui_tab_bar_process_reorder`;
!< - the queries: `ui_tab_bar_find_tab_by_id` (the tab's index, 0: none; its order is the index minus one),
!<   `ui_tab_bar_get_tab_name` (the tab's name: its window's, or its label), `ui_tab_bar_get_tab_pos`
!<   (`TabBarGetTabPos`), `ui_tab_bar_get_current_tab`, `ui_tab_bar_find_most_recently_selected_tab_for_active_window`,
!<   `ui_tab_bar_tab_at` (the tab under a point, as laid out this frame: the hit test of a drop on a node's tabs),
!<   `ui_tab_bar_dragged_tab` (the tab held and dragged past the threshold, 0: none), `ui_tab_item_calc_size`,
!<   `ui_tab_item_background`, `ui_tab_item_label_and_close_button`.
!< A tab's index is a handle valid until the next layout or reorder (the tabs move), its ID is stable.
!<
!< The sorts (by section, by submission order, the shrink buffer's widest first) are insertion sorts, stable: Dear
!< ImGui's `ImQsort` is not, but its comparators order every pair the layout meets (the sections by a tab's index, the
!< shrink buffer by width then index; a tie of submission orders, after toggling `Reorderable`, keeps B's order where
!< the C library's quick sort may not). The shrink buffer's comparator truncates the width difference to an integer
!< (Dear ImGui's): widths less than a pixel apart are ordered by index; the order is the same as Dear ImGui's whenever
!< that comparison is transitive (the tabs' natural widths are, being whole pixels with a pixel-snapped font).
!<
!< Not modelled (Dear ImGui's paths FIGURE does not reach): the error recovery of a missing `EndTabBar` (as tables'),
!< `TabItemSpacing`, Ctrl+Tab's preview of a docked window's tab (`NavWindowingTarget`'s node), a single floating
!< window node moved by its tab (K2 has none), logging.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiTabBarFlags_Reorderable, ImGuiTabBarFlags_AutoSelectNewTabs,                  &
                                ImGuiTabBarFlags_TabListPopupButton, ImGuiTabBarFlags_NoCloseWithMiddleMouseButton, &
                                ImGuiTabBarFlags_NoTabListScrollingButtons, ImGuiTabBarFlags_NoTooltip,             &
                                ImGuiTabBarFlags_DrawSelectedOverline, ImGuiTabBarFlags_FittingPolicyMixed,         &
                                ImGuiTabBarFlags_FittingPolicyShrink, ImGuiTabBarFlags_FittingPolicyScroll,         &
                                ImGuiTabBarFlags_FittingPolicyMask_, ImGuiTabBarFlags_FittingPolicyDefault_,        &
                                ImGuiTabItemFlags_UnsavedDocument, ImGuiTabItemFlags_SetSelected,                   &
                                ImGuiTabItemFlags_NoCloseWithMiddleMouseButton, ImGuiTabItemFlags_NoPushId,         &
                                ImGuiTabItemFlags_NoTooltip, ImGuiTabItemFlags_NoReorder, ImGuiTabItemFlags_Leading, &
                                ImGuiTabItemFlags_Trailing, ImGuiTabItemFlags_NoAssumedClosure, ImGuiCol_Text,      &
                                ImGuiCol_Button, ImGuiCol_Tab, ImGuiCol_TabHovered, ImGuiCol_TabSelected,           &
                                ImGuiCol_TabDimmed, ImGuiCol_TabDimmedSelected, ImGuiCol_TabSelectedOverline,       &
                                ImGuiCol_TabDimmedSelectedOverline, ImGuiCol_UnsavedMarker, ImGuiCol_Border,        &
                                ImGuiDir_Left, ImGuiDir_Right, ImDrawFlags_RoundTop, ImDrawFlags_StrokeCenterBiased, &
                                ImGuiComboFlags_NoPreview, ImGuiComboFlags_HeightLargest, ImGuiItemFlags_NoNav,      &
                                ImGuiItemFlags_ButtonRepeat, ImGuiHoveredFlags_AllowWhenBlockedByPopup,             &
                                ImGuiButtonFlags_AllowOverlap
use figure_cimgui_core_enums, only : ImGuiButtonFlags_PressedOnClick, ImGuiButtonFlags_PressedOnClickRelease, &
                                     ImGuiButtonFlags_PressedOnDragDropHold
use figure_ui_context
use figure_ui_hash, only : ui_hash_str
use figure_ui_idstack, only : ids_push_override, ids_pop
use figure_ui_tabbar_data
use figure_ui_drawlist, only : ui_dl_add_rect_filled, ui_dl_path_line_to, ui_dl_path_arc_to_fast, ui_dl_path_stroke, &
                               ui_dl_add_line
use figure_ui_render, only : ui_color_u32, ui_render_text_ellipsis, ui_render_bullet, ui_render_nav_cursor
use figure_ui_stack, only : ui_error_log, ui_push_style_color, ui_pop_style_color
use figure_ui_widgets, only : ui_arrow_button
use figure_ui_widgets_basic, only : ui_close_button, ui_selectable
use figure_ui_widgets_combo, only : ui_begin_combo, ui_end_combo
use figure_ui_window, only : ui_push_clip_rect, ui_pop_clip_rect, ui_set_item_tooltip

implicit none
private
! the public calls
public :: ui_begin_tab_bar, ui_end_tab_bar, ui_begin_tab_item, ui_end_tab_item, ui_tab_item_button
public :: ui_set_tab_item_closed, ui_current_tab_bar
! the internal entry points (dock nodes)
public :: ui_tab_bar_new, ui_tab_bar_get_or_add, ui_tab_bar_find_by_id, ui_tab_bar_remove, ui_begin_tab_bar_ex
public :: ui_tab_item_ex, ui_tab_bar_add_tab, ui_tab_bar_remove_tab, ui_tab_bar_close_tab, ui_tab_bar_queue_focus
public :: ui_tab_bar_queue_reorder, ui_tab_bar_queue_reorder_from_mouse_pos, ui_tab_bar_process_reorder
public :: ui_tab_bar_find_tab_by_id, ui_tab_bar_get_tab_name, ui_tab_bar_get_tab_pos, ui_tab_bar_get_current_tab
public :: ui_tab_bar_find_most_recently_selected_tab_for_active_window, ui_tab_bar_tab_at, ui_tab_bar_dragged_tab
public :: ui_tab_item_calc_size, ui_tab_item_background, ui_tab_item_label_and_close_button

character(len=*), parameter :: PAYLOAD_TYPE_WINDOW = '_IMWINDOW' !< IMGUI_PAYLOAD_TYPE_WINDOW.
integer(int32),   parameter :: NAME_BUF = 512_int32         !< Longest tab name measured or listed [bytes].

contains
   ! the tab bars' storage

   function ui_tab_bar_new(ctx) result(b)
   !< A new tab bar (`IM_NEW(ImGuiTabBar)`): constructed, not found by ID (a dock node's); freed by `ui_tab_bar_remove`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: b   !< Handle.
   type(ui_tab_bar)                :: blank !< A constructed tab bar.
   type(ui_tab_bar), allocatable   :: grown(:) !< Bars grown.
   integer(int32)                  :: k   !< Counter.

   if (.not. allocated(ctx%tab_bars)) allocate(ctx%tab_bars(8))
   b = 0_int32
   do k = 1_int32, ctx%n_tab_bars
      if (.not. ctx%tab_bars(k)%in_use) then
         b = k
         exit
      endif
   enddo
   if (b == 0_int32) then
      if (ctx%n_tab_bars >= size(ctx%tab_bars, kind=int32)) then
         allocate(grown(2_int32 * ctx%n_tab_bars))
         do k = 1_int32, ctx%n_tab_bars
            call move_bar(ctx%tab_bars(k), grown(k))
         enddo
         call move_alloc(grown, ctx%tab_bars)
      endif
      ctx%n_tab_bars = ctx%n_tab_bars + 1_int32
      b = ctx%n_tab_bars
   endif
   ctx%tab_bars(b) = blank
   ctx%tab_bars(b)%in_use = .true.
   allocate(ctx%tab_bars(b)%tabs(8), ctx%tab_bars(b)%shrink_index(8), ctx%tab_bars(b)%shrink_width(8), &
            ctx%tab_bars(b)%shrink_initial(8))
   allocate(character(len=256) :: ctx%tab_bars(b)%names)
   endfunction ui_tab_bar_new

   subroutine move_bar(from, to)
   !< A tab bar moved to another slot, its arrays moved (not copied).
   type(ui_tab_bar), intent(inout) :: from !< Source (left without its arrays).
   type(ui_tab_bar), intent(inout) :: to   !< Destination.

   to%in_use = from%in_use
   to%keyed = from%keyed
   to%window = from%window
   to%n_tabs = from%n_tabs
   to%flags = from%flags
   to%id = from%id
   to%selected_tab_id = from%selected_tab_id
   to%next_selected_tab_id = from%next_selected_tab_id
   to%next_scroll_to_tab_id = from%next_scroll_to_tab_id
   to%visible_tab_contents_id = from%visible_tab_contents_id
   to%curr_frame_visible = from%curr_frame_visible
   to%prev_frame_visible = from%prev_frame_visible
   to%bar_rect = from%bar_rect
   to%bar_rect_prev_width = from%bar_rect_prev_width
   to%curr_tabs_contents_height = from%curr_tabs_contents_height
   to%prev_tabs_contents_height = from%prev_tabs_contents_height
   to%width_all_tabs = from%width_all_tabs
   to%width_all_tabs_ideal = from%width_all_tabs_ideal
   to%scrolling_anim = from%scrolling_anim
   to%scrolling_target = from%scrolling_target
   to%scrolling_target_dist_to_visibility = from%scrolling_target_dist_to_visibility
   to%scrolling_speed = from%scrolling_speed
   to%scrolling_rect_min_x = from%scrolling_rect_min_x
   to%scrolling_rect_max_x = from%scrolling_rect_max_x
   to%separator_min_x = from%separator_min_x
   to%separator_max_x = from%separator_max_x
   to%reorder_request_tab_id = from%reorder_request_tab_id
   to%reorder_request_offset = from%reorder_request_offset
   to%begin_count = from%begin_count
   to%want_layout = from%want_layout
   to%visible_tab_was_submitted = from%visible_tab_was_submitted
   to%last_tab_item_contents_appearing = from%last_tab_item_contents_appearing
   to%tabs_added_new = from%tabs_added_new
   to%scroll_button_enabled = from%scroll_button_enabled
   to%tabs_active_count = from%tabs_active_count
   to%last_tab_item_idx = from%last_tab_item_idx
   to%item_spacing_y = from%item_spacing_y
   to%frame_padding = from%frame_padding
   to%backup_cursor_pos = from%backup_cursor_pos
   to%names_len = from%names_len
   if (allocated(from%tabs)) call move_alloc(from%tabs, to%tabs)
   if (allocated(from%names)) then ! not move_alloc: nvfortran loses the length (#21)
      to%names = from%names
      deallocate(from%names)
   endif
   if (allocated(from%shrink_index)) call move_alloc(from%shrink_index, to%shrink_index)
   if (allocated(from%shrink_width)) call move_alloc(from%shrink_width, to%shrink_width)
   if (allocated(from%shrink_initial)) call move_alloc(from%shrink_initial, to%shrink_initial)
   endsubroutine move_bar

   pure function ui_tab_bar_find_by_id(ctx, id) result(b)
   !< `TabBarFindByID(id)`: the explicit tab bar of an ID (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< ID.
   integer(int32)               :: b   !< Handle (0: none).
   integer(int32)               :: k   !< Counter.

   b = 0_int32
   do k = 1_int32, ctx%n_tab_bars
      if (ctx%tab_bars(k)%in_use .and. ctx%tab_bars(k)%keyed .and. ctx%tab_bars(k)%id == id) then
         b = k
         return
      endif
   enddo
   endfunction ui_tab_bar_find_by_id

   function ui_tab_bar_get_or_add(ctx, id) result(b)
   !< `g.TabBars.GetOrAddByKey(id)`: the explicit tab bar of an ID, constructed the first time.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< ID.
   integer(int32)                  :: b   !< Handle.

   b = ui_tab_bar_find_by_id(ctx, id)
   if (b > 0_int32) return
   b = ui_tab_bar_new(ctx)
   ctx%tab_bars(b)%keyed = .true.
   ctx%tab_bars(b)%id = id
   endfunction ui_tab_bar_get_or_add

   subroutine ui_tab_bar_remove(ctx, b)
   !< `TabBarRemove(tab_bar)` (or a dock node's bar deleted): the handle freed for reuse.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: b   !< Handle.

   if (b < 1_int32 .or. b > ctx%n_tab_bars) return
   ctx%tab_bars(b)%in_use = .false.
   ctx%tab_bars(b)%keyed = .false.
   ctx%tab_bars(b)%n_tabs = 0_int32
   endsubroutine ui_tab_bar_remove

   pure function ui_current_tab_bar(ctx) result(b)
   !< `g.CurrentTabBar` (handle, 0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: b   !< Handle.

   b = ctx%current_tab_bar
   endfunction ui_current_tab_bar

   subroutine push_tab(tb, t)
   !< A constructed tab appended to a bar (`Tabs.push_back(ImGuiTabItem())`).
   type(ui_tab_bar), intent(inout) :: tb    !< Bar.
   integer(int32),   intent(out)   :: t     !< The new tab's index.
   type(ui_tab_item), allocatable  :: grown(:) !< Tabs grown.
   type(ui_tab_item)               :: blank !< A constructed tab.

   if (.not. allocated(tb%tabs)) allocate(tb%tabs(8))
   if (tb%n_tabs >= size(tb%tabs, kind=int32)) then
      allocate(grown(2_int32 * tb%n_tabs))
      grown(1:tb%n_tabs) = tb%tabs(1:tb%n_tabs)
      call move_alloc(grown, tb%tabs)
   endif
   tb%n_tabs = tb%n_tabs + 1_int32
   t = tb%n_tabs
   tb%tabs(t) = blank
   endsubroutine push_tab

   subroutine append_name(tb, label, offset)
   !< A name appended to the bar's names with its zero byte (`TabsNames.append(label, label + strlen + 1)`).
   type(ui_tab_bar), intent(inout) :: tb     !< Bar.
   character(len=*), intent(in)    :: label  !< Name.
   integer(int32),   intent(out)   :: offset !< Its 0-based offset.
   character(len=:), allocatable   :: grown  !< Buffer grown.
   integer(int32)                  :: need   !< Bytes needed.
   integer(int32)                  :: cap    !< New capacity.

   if (.not. allocated(tb%names)) allocate(character(len=256) :: tb%names)
   need = tb%names_len + len(label, kind=int32) + 1_int32
   if (need > len(tb%names, kind=int32)) then
      cap = 2_int32 * len(tb%names, kind=int32)
      do while (cap < need)
         cap = 2_int32 * cap
      enddo
      allocate(character(len=cap) :: grown)
      grown(1:tb%names_len) = tb%names(1:tb%names_len)
      tb%names = grown ! not move_alloc: nvfortran loses the length (#21)
      deallocate(grown)
   endif
   offset = tb%names_len
   tb%names(offset + 1_int32:offset + len(label, kind=int32)) = label
   tb%names(need:need) = char(0)
   tb%names_len = need
   endsubroutine append_name

   ! queries

   pure function ui_tab_bar_find_tab_by_id(tb, tab_id) result(t)
   !< `TabBarFindTabByID(tab_bar, tab_id)`: the tab's index (its order plus one; 0: none).
   type(ui_tab_bar), intent(in) :: tb     !< Bar.
   integer(int32),   intent(in) :: tab_id !< Tab ID (0: none).
   integer(int32)               :: t      !< Index (0: none).
   integer(int32)               :: k      !< Counter.

   t = 0_int32
   if (tab_id == 0_int32) return
   do k = 1_int32, tb%n_tabs
      if (tb%tabs(k)%id == tab_id) then
         t = k
         return
      endif
   enddo
   endfunction ui_tab_bar_find_tab_by_id

   pure function ui_tab_bar_get_current_tab(tb) result(t)
   !< `TabBarGetCurrentTab(tab_bar)`: the last tab submitted (`LastTabItemIdx`; 0: none).
   type(ui_tab_bar), intent(in) :: tb !< Bar.
   integer(int32)               :: t  !< Index (0: none).

   t = tb%last_tab_item_idx
   if (t < 1_int32 .or. t > tb%n_tabs) t = 0_int32
   endfunction ui_tab_bar_get_current_tab

   pure function ui_tab_bar_find_most_recently_selected_tab_for_active_window(ctx, b) result(t)
   !< `TabBarFindMostRecentlySelectedTabForActiveWindow(tab_bar)`: of the tabs whose window was active, the one selected
   !< last (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: b   !< Bar.
   integer(int32)               :: t   !< Index (0: none).
   integer(int32)               :: k   !< Counter.

   t = 0_int32
   do k = 1_int32, ctx%tab_bars(b)%n_tabs
      associate(tab => ctx%tab_bars(b)%tabs(k))
      if (t == 0_int32) then
         if (tab%window > 0_int32) then
            if (ctx%windows(tab%window)%was_active) t = k
         endif
      elseif (ctx%tab_bars(b)%tabs(t)%last_frame_selected < tab%last_frame_selected) then
         if (tab%window > 0_int32) then
            if (ctx%windows(tab%window)%was_active) t = k
         endif
      endif
      endassociate
   enddo
   endfunction ui_tab_bar_find_most_recently_selected_tab_for_active_window

   pure subroutine ui_tab_bar_get_tab_name(ctx, b, t, i0, i1, from_window)
   !< `TabBarGetTabName(tab_bar, tab)`: where the tab's name is: its window's name (`from_window`), else
   !< `ctx%tab_bars(b)%names(i0:i1)` (`i0 > i1` and `from_window` false: "N/A", no name this frame).
   type(ui_context), intent(in)  :: ctx         !< Context.
   integer(int32),   intent(in)  :: b           !< Bar.
   integer(int32),   intent(in)  :: t           !< Tab.
   integer(int32),   intent(out) :: i0, i1      !< The name's bytes in the bar's names.
   logical,          intent(out) :: from_window !< The name is `ctx%windows(tabs(t)%window)%name`.

   i0 = 1_int32
   i1 = 0_int32
   from_window = ctx%tab_bars(b)%tabs(t)%window > 0_int32
   if (from_window) return
   if (ctx%tab_bars(b)%tabs(t)%name_offset < 0_int32) return
   i0 = ctx%tab_bars(b)%tabs(t)%name_offset + 1_int32
   i1 = ctx%tab_bars(b)%tabs(t)%name_offset + ctx%tab_bars(b)%tabs(t)%name_len
   endsubroutine ui_tab_bar_get_tab_name

   subroutine copy_tab_name(ctx, b, t, buf, n)
   !< A tab's name (`TabBarGetTabName`) copied into a buffer (at most its length; "N/A" without a name this frame).
   type(ui_context), intent(in)  :: ctx !< Context.
   integer(int32),   intent(in)  :: b   !< Bar.
   integer(int32),   intent(in)  :: t   !< Tab.
   character(len=*), intent(out) :: buf !< Name.
   integer(int32),   intent(out) :: n   !< Its length.
   integer(int32)                :: i0, i1, tw !< Bytes, window.
   logical                       :: from_window !< Its window's name.

   call ui_tab_bar_get_tab_name(ctx, b, t, i0, i1, from_window)
   if (from_window) then
      tw = ctx%tab_bars(b)%tabs(t)%window
      n = min(len(ctx%windows(tw)%name, kind=int32), len(buf, kind=int32))
      buf(1:n) = ctx%windows(tw)%name(1:n)
   elseif (i0 > i1) then
      n = 3_int32
      buf(1:3) = 'N/A'
   else
      n = min(i1 - i0 + 1_int32, len(buf, kind=int32))
      buf(1:n) = ctx%tab_bars(b)%names(i0:i0 + n - 1_int32)
   endif
   endsubroutine copy_tab_name

   pure function ui_tab_bar_get_tab_pos(ctx, b, t) result(pos)
   !< `TabBarGetTabPos(tab_bar, tab)`: the tab's upper-left corner (a central tab scrolled, truncated).
   type(ui_context), intent(in) :: ctx    !< Context.
   integer(int32),   intent(in) :: b      !< Bar.
   integer(int32),   intent(in) :: t      !< Tab.
   real(c_float)                :: pos(2) !< Position [pixels].

   associate(tb => ctx%tab_bars(b))
   if (iand(tb%tabs(t)%flags, UI_TAB_ITEM_SECTION_MASK) == 0_int32) then
      pos = [tb%bar_rect(1) + im_trunc(tb%tabs(t)%offset - tb%scrolling_anim), tb%bar_rect(2) + 0.0_c_float]
   else
      pos = [tb%bar_rect(1) + tb%tabs(t)%offset, tb%bar_rect(2) + 0.0_c_float]
   endif
   endassociate
   endfunction ui_tab_bar_get_tab_pos

   pure function ui_tab_bar_tab_at(ctx, b, x, y) result(t)
   !< The tab under a point as laid out this frame (its displayed rect, the bar's height; a central tab only inside
   !< the scrolling rect), for a drop on a node's tabs (0: none).
   type(ui_context), intent(in) :: ctx  !< Context.
   integer(int32),   intent(in) :: b    !< Bar.
   real(c_float),    intent(in) :: x, y !< Point [pixels].
   integer(int32)               :: t    !< Index (0: none).
   integer(int32)               :: k    !< Counter.
   real(c_float)                :: p(2) !< A tab's position.

   t = 0_int32
   associate(tb => ctx%tab_bars(b))
   if (y < tb%bar_rect(2) .or. y >= tb%bar_rect(4)) return
   do k = 1_int32, tb%n_tabs
      if (iand(tb%tabs(k)%flags, UI_TAB_ITEM_SECTION_MASK) == 0_int32) then
         if (x < tb%scrolling_rect_min_x .or. x >= tb%scrolling_rect_max_x) cycle
      endif
      p = ui_tab_bar_get_tab_pos(ctx, b, k)
      if (x >= p(1) .and. x < p(1) + tb%tabs(k)%width) then
         t = k
         return
      endif
   enddo
   endassociate
   endfunction ui_tab_bar_tab_at

   pure function ui_tab_bar_dragged_tab(ctx, b) result(t)
   !< The tab held (the active item) with the left button dragged past the threshold (0: none): a tab being reordered
   !< or pulled out of its bar.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: b   !< Bar.
   integer(int32)               :: t   !< Index (0: none).

   t = 0_int32
   if (ctx%active_id == 0_int32) return
   if (.not. ui_is_mouse_dragging(ctx, 0_int32)) return
   t = ui_tab_bar_find_tab_by_id(ctx%tab_bars(b), ctx%active_id)
   endfunction ui_tab_bar_dragged_tab

   ! the public calls

   function ui_begin_tab_bar(ctx, str_id, flags) result(visible)
   !< `BeginTabBar(str_id, flags)`: a tab bar; true when begun (its tabs, then `ui_end_tab_bar`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: str_id  !< Identifier.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiTabBarFlags`.
   logical                                :: visible !< Begun.
   integer(int32)                         :: w       !< Window.
   integer(int32)                         :: id      !< ID.
   integer(int32)                         :: b       !< Bar.
   integer(int32)                         :: f       !< Flags.
   real(c_float)                          :: bb(4)   !< Bar's rect.

   visible = .false.
   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   id = ui_window_get_id(ctx%windows(w), str_id)
   b = ui_tab_bar_get_or_add(ctx, id)
   associate(win => ctx%windows(w))
   bb = [win%cursor_pos(1), win%cursor_pos(2), win%work_rect(3), &
         (win%cursor_pos(2) + ctx%font_size) + ctx%style%frame_padding(2) * 2.0_c_float]
   ctx%tab_bars(b)%id = id
   ctx%tab_bars(b)%separator_min_x = bb(1) - im_trunc(win%window_padding(1) * 0.5_c_float)
   ctx%tab_bars(b)%separator_max_x = bb(3) + im_trunc(win%window_padding(1) * 0.5_c_float)
   endassociate
   f = ior(f, UI_TAB_BAR_IS_FOCUSED)
   visible = ui_begin_tab_bar_ex(ctx, b, bb, f)
   endfunction ui_begin_tab_bar

   function ui_begin_tab_bar_ex(ctx, b, bb, flags_in) result(visible)
   !< `BeginTabBarEx(tab_bar, tab_bar_bb, flags)`: a tab bar of a handle in a rect (the caller set its `id` and its
   !< separator's extent); begun a second time in a frame, it appends.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: b        !< Bar.
   real(c_float),    intent(in)    :: bb(4)    !< Bar's rect [pixels].
   integer(int32),   intent(in)    :: flags_in !< `ImGuiTabBarFlags` (private ones included).
   logical                         :: visible  !< Begun.
   integer(int32)                  :: w        !< Window.
   integer(int32)                  :: lw       !< Window drawn into.
   integer(int32)                  :: flags    !< Flags.
   integer(int32), allocatable     :: grown(:) !< Stack grown.
   integer(c_int32_t)              :: col      !< Separator's colour.
   real(c_float)                   :: y        !< Separator's bottom.

   visible = .false.
   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   flags = flags_in
   if (iand(flags, UI_TAB_BAR_DOCK_NODE) == 0_int32) call ids_push_override(ctx%windows(w)%ids, ctx%tab_bars(b)%id)
   if (.not. allocated(ctx%tab_bar_stack)) allocate(ctx%tab_bar_stack(8))
   if (ctx%n_tab_bar_stack >= size(ctx%tab_bar_stack, kind=int32)) then
      allocate(grown(2_int32 * ctx%n_tab_bar_stack))
      grown(1:ctx%n_tab_bar_stack) = ctx%tab_bar_stack(1:ctx%n_tab_bar_stack)
      call move_alloc(grown, ctx%tab_bar_stack)
   endif
   ctx%n_tab_bar_stack = ctx%n_tab_bar_stack + 1_int32
   ctx%tab_bar_stack(ctx%n_tab_bar_stack) = b
   ctx%current_tab_bar = b
   visible = .true.
   associate(tb => ctx%tab_bars(b), win => ctx%windows(w))
   tb%window = w
   tb%backup_cursor_pos = win%cursor_pos
   if (tb%curr_frame_visible == ctx%frame_count) then
      win%cursor_pos = [tb%bar_rect(1), tb%bar_rect(4) + tb%item_spacing_y]
      tb%begin_count = tb%begin_count + 1_int32
   else
      if (iand(flags, ImGuiTabBarFlags_Reorderable) /= iand(tb%flags, ImGuiTabBarFlags_Reorderable) .or. &
          (tb%tabs_added_new .and. iand(flags, ImGuiTabBarFlags_Reorderable) == 0_int32)) then
         if (iand(flags, UI_TAB_BAR_DOCK_NODE) == 0_int32) call sort_by_begin_order(tb)
      endif
      tb%tabs_added_new = .false.
      if (iand(flags, ImGuiTabBarFlags_FittingPolicyMask_) == 0_int32) &
         flags = ior(flags, ImGuiTabBarFlags_FittingPolicyDefault_)
      tb%flags = flags
      tb%bar_rect = bb
      tb%want_layout = .true.
      tb%prev_frame_visible = tb%curr_frame_visible
      tb%curr_frame_visible = ctx%frame_count
      tb%prev_tabs_contents_height = tb%curr_tabs_contents_height
      tb%curr_tabs_contents_height = 0.0_c_float
      tb%item_spacing_y = ctx%style%item_spacing(2)
      tb%frame_padding = ctx%style%frame_padding
      tb%tabs_active_count = 0_int32
      tb%last_tab_item_idx = 0_int32
      tb%begin_count = 1_int32
      win%cursor_pos = [tb%bar_rect(1), tb%bar_rect(4) + tb%item_spacing_y]
      if (iand(flags, UI_TAB_BAR_IS_FOCUSED) /= 0_int32) then
         col = ui_color_u32(ctx, ImGuiCol_TabSelected)
      else
         col = ui_color_u32(ctx, ImGuiCol_TabDimmedSelected)
      endif
      if (ctx%style%tab_bar_border_size > 0.0_c_float) then
         y = tb%bar_rect(4)
         lw = win%dl_window
         call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, tb%separator_min_x, y - ctx%style%tab_bar_border_size, &
                                    tb%separator_max_x, y, col, 0.0_c_float, 0_c_int)
      endif
   endif
   endassociate
   endfunction ui_begin_tab_bar_ex

   subroutine ui_end_tab_bar(ctx)
   !< `EndTabBar()`: the bar laid out if no tab was submitted, the cursor below the tallest contents (the last visible
   !< height kept when the visible tab was not submitted), the ID popped.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.
   integer(int32)                  :: b   !< Bar.
   logical                         :: tab_bar_appearing !< First frame of the bar.

   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   b = ctx%current_tab_bar
   if (b == 0_int32) then
      call ui_error_log(ctx, 'Mismatched BeginTabBar()/EndTabBar()!')
      return
   endif
   if (ctx%tab_bars(b)%want_layout) call tab_bar_layout(ctx, b)
   associate(tb => ctx%tab_bars(b), win => ctx%windows(w))
   tab_bar_appearing = (tb%prev_frame_visible + 1_int32 < ctx%frame_count)
   if (tb%visible_tab_was_submitted .or. tb%visible_tab_contents_id == 0_int32 .or. tab_bar_appearing) then
      tb%curr_tabs_contents_height = max(win%cursor_pos(2) - tb%bar_rect(4), tb%curr_tabs_contents_height)
      win%cursor_pos(2) = tb%bar_rect(4) + tb%curr_tabs_contents_height
   else
      win%cursor_pos(2) = tb%bar_rect(4) + tb%prev_tabs_contents_height
   endif
   if (tb%begin_count > 1_int32) win%cursor_pos = tb%backup_cursor_pos
   tb%last_tab_item_idx = 0_int32
   if (iand(tb%flags, UI_TAB_BAR_DOCK_NODE) == 0_int32) call ids_pop(win%ids)
   endassociate
   ctx%n_tab_bar_stack = ctx%n_tab_bar_stack - 1_int32
   ctx%current_tab_bar = 0_int32
   if (ctx%n_tab_bar_stack > 0_int32) ctx%current_tab_bar = ctx%tab_bar_stack(ctx%n_tab_bar_stack)
   endsubroutine ui_end_tab_bar

   function ui_begin_tab_item(ctx, label, p_open, flags) result(selected)
   !< `BeginTabItem(label, p_open, flags)`: a tab of the current bar; true when its contents are visible (then the
   !< contents and `ui_end_tab_item`). With `p_open` the tab has a close button that sets it false; a tab whose
   !< `p_open` is false is not shown.
   type(ui_context), intent(inout)           :: ctx      !< Context.
   character(len=*), intent(in)              :: label    !< Label (shown up to `##`, hashed whole).
   logical,          intent(inout), optional :: p_open   !< Open (the close button clears it).
   integer(int32),   intent(in),    optional :: flags    !< `ImGuiTabItemFlags`.
   logical                                   :: selected !< Contents visible.
   integer(int32)                            :: w, b, f  !< Window, bar, flags.

   selected = .false.
   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   b = ctx%current_tab_bar
   if (b == 0_int32) then
      call ui_error_log(ctx, 'Needs to be called between BeginTabBar() and EndTabBar()!')
      return
   endif
   f = 0_int32
   if (present(flags)) f = flags
   selected = ui_tab_item_ex(ctx, b, label, f, p_open)
   if (selected .and. iand(f, ImGuiTabItemFlags_NoPushId) == 0_int32) &
      call ids_push_override(ctx%windows(w)%ids, ctx%tab_bars(b)%tabs(ctx%tab_bars(b)%last_tab_item_idx)%id)
   endfunction ui_begin_tab_item

   subroutine ui_end_tab_item(ctx)
   !< `EndTabItem()`: the tab's ID popped.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w, b, t !< Window, bar, tab.

   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   b = ctx%current_tab_bar
   if (b == 0_int32) then
      call ui_error_log(ctx, 'Needs to be called between BeginTabBar() and EndTabBar()!')
      return
   endif
   t = ctx%tab_bars(b)%last_tab_item_idx
   if (t < 1_int32) return
   if (iand(ctx%tab_bars(b)%tabs(t)%flags, ImGuiTabItemFlags_NoPushId) == 0_int32) call ids_pop(ctx%windows(w)%ids)
   endsubroutine ui_end_tab_item

   function ui_tab_item_button(ctx, label, flags) result(pressed)
   !< `TabItemButton(label, flags)`: a tab behaving as a button (never selected, not reorderable); true when clicked.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiTabItemFlags`.
   logical                                :: pressed !< Clicked.
   integer(int32)                         :: w, b, f !< Window, bar, flags.

   pressed = .false.
   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   b = ctx%current_tab_bar
   if (b == 0_int32) then
      call ui_error_log(ctx, 'Needs to be called between BeginTabBar() and EndTabBar()!')
      return
   endif
   f = 0_int32
   if (present(flags)) f = flags
   pressed = ui_tab_item_ex(ctx, b, label, ior(ior(f, UI_TAB_ITEM_FLAGS_BUTTON), ImGuiTabItemFlags_NoReorder))
   endfunction ui_tab_item_button

   subroutine ui_set_tab_item_closed(ctx, label)
   !< `SetTabItemClosed(label)`: in an explicit tab bar, the tab of the label closed (removed by the next layout, with
   !< no frame of lag). A docked window's tab (outside an explicit bar) is the docking's.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: label !< Label.
   integer(int32)                  :: b, t  !< Bar, tab.

   b = ctx%current_tab_bar
   if (b == 0_int32) return
   if (iand(ctx%tab_bars(b)%flags, UI_TAB_BAR_DOCK_NODE) /= 0_int32) return
   t = ui_tab_bar_find_tab_by_id(ctx%tab_bars(b), tab_bar_calc_tab_id(ctx, label, 0_int32, 0_int32))
   if (t > 0_int32) ctx%tab_bars(b)%tabs(t)%want_close = .true.
   endsubroutine ui_set_tab_item_closed

   ! tabs

   function tab_bar_calc_tab_id(ctx, label, docked_window, tab_id) result(id)
   !< `TabBarCalcTabID(tab_bar, label, docked_window)`: a docked window's tab ID (kept alive), else the label's in
   !< the current window.
   type(ui_context), intent(inout) :: ctx           !< Context.
   character(len=*), intent(in)    :: label         !< Label.
   integer(int32),   intent(in)    :: docked_window !< Docked window (0: none).
   integer(int32),   intent(in)    :: tab_id        !< Its tab ID.
   integer(int32)                  :: id            !< ID.

   if (docked_window > 0_int32) then
      id = tab_id
      call ui_keep_alive_id(ctx, id)
   else
      id = ui_window_get_id(ctx%windows(ctx%current_window), label)
   endif
   endfunction tab_bar_calc_tab_id

   function ui_tab_item_ex(ctx, b, label, flags_in, p_open, docked_window, tab_id, can_undock, undock) result(ret)
   !< `TabItemEx(tab_bar, label, p_open, flags, docked_window)`: a tab (or a tab button) of a bar: the bar laid out on
   !< the first tab of the frame, the tab found or added, selected, laid out, clicked, dragged, drawn; true when its
   !< contents are visible (a tab button: when pressed).
   type(ui_context), intent(inout)           :: ctx           !< Context.
   integer(int32),   intent(in)              :: b             !< Bar.
   character(len=*), intent(in)              :: label         !< Label (a docked window's: its name).
   integer(int32),   intent(in)              :: flags_in      !< `ImGuiTabItemFlags` (private ones included).
   logical,          intent(inout), optional :: p_open        !< Open (absent: no close button).
   integer(int32),   intent(in),    optional :: docked_window !< A docked window's handle (absent, 0: none).
   integer(int32),   intent(in),    optional :: tab_id        !< Its tab ID (`window->TabId`).
   logical,          intent(in),    optional :: can_undock    !< The window can be pulled out (default false).
   logical,          intent(out),   optional :: undock        !< Pulled out this frame: queue the undocking.
   logical                                   :: ret           !< Contents visible (a button: pressed).
   integer(int32)  :: dw, tid, w, lw, id, t, flags, close_button_id, button_flags, drag_dir, seed !< ...
   integer(int32)  :: nid_has, nid_flags, nid_open_cond, nid_storage, nid_scope, nid_shortcut, nid_shortcut_flags !< Next
                                                                                                       !< item data kept.
   integer(int64)  :: nid_sel           !< ... its selection data.
   real(c_float)   :: nid_width         !< ... its width.
   logical         :: nid_open_val      !< ... its open value.
   logical         :: has_open          !< A close button.
   logical         :: tab_is_new, tab_bar_appearing, tab_bar_focused, tab_appearing, tab_just_unsaved !< States.
   logical         :: is_tab_button, tab_contents_visible, is_central_section, want_clip_rect, is_visible !< ...
   logical         :: hovered, held, pressed, hovered_unblocked, just_closed, text_clipped, undocking_tab !< ...
   real(c_float)   :: sz(2), pos(2), bb(4), backup_main_cursor_pos(2), backup_cursor_max_pos(2) !< Layout.
   real(c_float)   :: drag_distance_from_edge_x, threshold_base, threshold_x, threshold_y, distance_from_edge_y !< Drag.
   real(c_float)   :: tl(2), tr(2), rounding, zero(4) !< Overline, empty rect.
   real(c_float)   :: pad(2)            !< The bar's frame padding, copied (not part of `ctx` while it may change).
   integer(int32)  :: name_offset       !< The name's offset (set apart from the bar `append_name` changes).
   integer(c_int32_t) :: tab_col, overline_col !< Colours.

   ret = .false.
   if (present(undock)) undock = .false.
   dw = 0_int32
   if (present(docked_window)) dw = docked_window
   tid = 0_int32
   if (present(tab_id)) tid = tab_id
   zero = 0.0_c_float
   if (ctx%tab_bars(b)%want_layout) then
      nid_has = ctx%next_item_has
      nid_width = ctx%next_item_width
      nid_flags = ctx%next_item_flags_set
      nid_open_val = ctx%next_item_open_val
      nid_open_cond = ctx%next_item_open_cond
      nid_storage = ctx%next_item_storage_id
      nid_sel = ctx%next_item_selection_user_data
      nid_scope = ctx%next_item_focus_scope_id
      nid_shortcut = ctx%next_item_shortcut
      nid_shortcut_flags = ctx%next_item_shortcut_flags
      call tab_bar_layout(ctx, b)
      ctx%next_item_has = nid_has
      ctx%next_item_width = nid_width
      ctx%next_item_flags_set = nid_flags
      ctx%next_item_open_val = nid_open_val
      ctx%next_item_open_cond = nid_open_cond
      ctx%next_item_storage_id = nid_storage
      ctx%next_item_selection_user_data = nid_sel
      ctx%next_item_focus_scope_id = nid_scope
      ctx%next_item_shortcut = nid_shortcut
      ctx%next_item_shortcut_flags = nid_shortcut_flags
   endif
   w = ctx%current_window
   if (ctx%windows(w)%skip_items) return
   id = tab_bar_calc_tab_id(ctx, label, dw, tid)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, ctx%last_item_status) ! G3 H8: before ItemAdd
   has_open = present(p_open)
   if (has_open) then
      if (.not. p_open) then
         if (ui_item_add(ctx, zero, id, ImGuiItemFlags_NoNav)) continue
         return
      endif
   endif
   flags = flags_in
   if (iand(flags, UI_TAB_ITEM_NO_CLOSE_BUTTON) /= 0_int32) then
      has_open = .false.
   elseif (.not. has_open) then
      flags = ior(flags, UI_TAB_ITEM_NO_CLOSE_BUTTON)
   endif

   ! acquire the tab
   t = ui_tab_bar_find_tab_by_id(ctx%tab_bars(b), id)
   tab_is_new = .false.
   if (t == 0_int32) then
      call push_tab(ctx%tab_bars(b), t)
      ctx%tab_bars(b)%tabs(t)%id = id
      ctx%tab_bars(b)%tabs_added_new = .true.
      tab_is_new = .true.
   endif
   ctx%tab_bars(b)%last_tab_item_idx = t

   ! the tab's contents size
   sz = ui_tab_item_calc_size(ctx, label, has_open .or. iand(flags, ImGuiTabItemFlags_UnsavedDocument) /= 0_int32)
   associate(tb => ctx%tab_bars(b), tab => ctx%tab_bars(b)%tabs(t))
   tab%requested_width = -1.0_c_float
   if (iand(ctx%next_item_has, UI_NID_HAS_WIDTH) /= 0_int32) then
      sz(1) = ctx%next_item_width
      tab%requested_width = ctx%next_item_width
   endif
   if (tab_is_new) tab%width = max(1.0_c_float, sz(1))
   tab%content_width = sz(1)
   tab%begin_order = tb%tabs_active_count
   tb%tabs_active_count = tb%tabs_active_count + 1_int32

   tab_bar_appearing = (tb%prev_frame_visible + 1_int32 < ctx%frame_count)
   tab_bar_focused = iand(tb%flags, UI_TAB_BAR_IS_FOCUSED) /= 0_int32
   tab_appearing = (tab%last_frame_visible + 1_int32 < ctx%frame_count)
   tab_just_unsaved = iand(flags, ImGuiTabItemFlags_UnsavedDocument) /= 0_int32 .and. &
                      iand(tab%flags, ImGuiTabItemFlags_UnsavedDocument) == 0_int32
   is_tab_button = iand(flags, UI_TAB_ITEM_FLAGS_BUTTON) /= 0_int32
   tab%last_frame_visible = ctx%frame_count
   tab%flags = flags
   tab%window = dw
   endassociate

   ! the name, with its zero byte (a docked window's tab is named by its window)
   if (dw > 0_int32) then
      ctx%tab_bars(b)%tabs(t)%name_offset = -1_int32
   else
      call append_name(ctx%tab_bars(b), label, name_offset)
      ctx%tab_bars(b)%tabs(t)%name_offset = name_offset
      ctx%tab_bars(b)%tabs(t)%name_len = len(label, kind=int32)
   endif

   associate(tb => ctx%tab_bars(b), tab => ctx%tab_bars(b)%tabs(t))
   ! the selection
   if (.not. is_tab_button) then
      if (tab_appearing .and. iand(tb%flags, ImGuiTabBarFlags_AutoSelectNewTabs) /= 0_int32 .and. &
          tb%next_selected_tab_id == 0_int32) then
         if (.not. tab_bar_appearing .or. tb%selected_tab_id == 0_int32) tb%next_selected_tab_id = tab%id
      endif
      if (iand(flags, ImGuiTabItemFlags_SetSelected) /= 0_int32 .and. tb%selected_tab_id /= id) &
         tb%next_selected_tab_id = tab%id
   endif
   if (tb%visible_tab_contents_id == 0_int32 .and. tb%selected_tab_id == 0_int32 .and. tab_bar_appearing .and. &
       dw == 0_int32) then
      if (tb%n_tabs == 1_int32 .and. iand(tb%flags, ImGuiTabBarFlags_AutoSelectNewTabs) == 0_int32) &
         tb%visible_tab_contents_id = id
   endif
   tab_contents_visible = (tb%visible_tab_contents_id == id)
   if (tab_contents_visible) tb%visible_tab_was_submitted = .true.
   tb%last_tab_item_contents_appearing = tab_contents_visible .and. .not. tab%contents_is_visible
   tab%contents_is_visible = tab_contents_visible
   endassociate

   ! an appearing tab is not drawn
   if (tab_appearing .and. (.not. tab_bar_appearing .or. tab_is_new)) then
      if (ui_item_add(ctx, zero, id, ImGuiItemFlags_NoNav)) continue
      if (.not. is_tab_button) ret = tab_contents_visible
      return
   endif
   if (ctx%tab_bars(b)%selected_tab_id == id) ctx%tab_bars(b)%tabs(t)%last_frame_selected = ctx%frame_count

   ! the layout
   backup_main_cursor_pos = ctx%windows(w)%cursor_pos
   is_central_section = iand(ctx%tab_bars(b)%tabs(t)%flags, UI_TAB_ITEM_SECTION_MASK) == 0_int32
   sz(1) = ctx%tab_bars(b)%tabs(t)%width
   pos = ui_tab_bar_get_tab_pos(ctx, b, t)
   ctx%windows(w)%cursor_pos = pos
   bb = [pos(1), pos(2), pos(1) + sz(1), pos(2) + sz(2)]
   associate(tb => ctx%tab_bars(b))
   want_clip_rect = is_central_section .and. (bb(1) < tb%scrolling_rect_min_x .or. bb(3) > tb%scrolling_rect_max_x)
   if (want_clip_rect) call ui_push_clip_rect(ctx, im_clamp(bb(1), tb%scrolling_rect_min_x, tb%scrolling_rect_max_x), &
                                              bb(2) - 1.0_c_float, tb%scrolling_rect_max_x, bb(4), .true.)
   endassociate
   backup_cursor_max_pos = ctx%windows(w)%cursor_max_pos
   call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2), ctx%style%frame_padding(2))
   ctx%windows(w)%cursor_max_pos = backup_cursor_max_pos
   if (.not. ui_item_add(ctx, bb, id)) then
      if (want_clip_rect) call ui_pop_clip_rect(ctx)
      ctx%windows(w)%cursor_pos = backup_main_cursor_pos
      ret = tab_contents_visible
      return
   endif

   ! click to select
   if (is_tab_button) then
      button_flags = ior(ImGuiButtonFlags_PressedOnClickRelease, ImGuiButtonFlags_AllowOverlap)
   else
      button_flags = ior(ImGuiButtonFlags_PressedOnClick, ImGuiButtonFlags_AllowOverlap)
   endif
   if (ctx%drag_drop_active) then
      if (trim(ctx%dd_payload_data_type) /= PAYLOAD_TYPE_WINDOW) &
         button_flags = ior(button_flags, ImGuiButtonFlags_PressedOnDragDropHold)
   endif
   if (iand(flags, UI_TAB_ITEM_INVISIBLE) /= 0_int32) then
      hovered = .false.
      held = .false.
      pressed = .false.
   else
      pressed = ui_button_behavior(ctx, bb, id, hovered, held, button_flags)
   endif
   if (pressed .and. .not. is_tab_button) ctx%tab_bars(b)%next_selected_tab_id = id
   if (held .and. dw > 0_int32 .and. ctx%active_id == id .and. ctx%active_id_is_just_activated) ctx%active_id_window = dw

   ! drag: reorder, or pull a docked window's tab out
   if (held .and. .not. tab_appearing .and. ui_is_mouse_dragging(ctx, 0_int32)) then
      drag_dir = 0_int32
      drag_distance_from_edge_x = 0.0_c_float
      if (.not. ctx%drag_drop_active .and. (iand(ctx%tab_bars(b)%flags, ImGuiTabBarFlags_Reorderable) /= 0_int32 .or. &
                                            dw > 0_int32)) then
         if (ctx%io%mouse_delta(1) < 0.0_c_float .and. ctx%io%mouse_pos(1) < bb(1)) then
            drag_dir = -1_int32
            drag_distance_from_edge_x = bb(1) - ctx%io%mouse_pos(1)
            call ui_tab_bar_queue_reorder_from_mouse_pos(ctx, b, t, ctx%io%mouse_pos(1))
         elseif (ctx%io%mouse_delta(1) > 0.0_c_float .and. ctx%io%mouse_pos(1) > bb(3)) then
            drag_dir = 1_int32
            drag_distance_from_edge_x = ctx%io%mouse_pos(1) - bb(3)
            call ui_tab_bar_queue_reorder_from_mouse_pos(ctx, b, t, ctx%io%mouse_pos(1))
         endif
      endif
      undocking_tab = .false.
      if (dw > 0_int32 .and. present(can_undock)) undocking_tab = can_undock
      if (undocking_tab) then
         undocking_tab = ctx%drag_drop_active .and. ctx%dd_payload_source_id == id
         if (.not. undocking_tab) then
            threshold_base = ctx%font_size
            threshold_x = threshold_base * 2.2_c_float
            threshold_y = threshold_base * 1.5_c_float + &
                          im_clamp((abs(ctx%io%mouse_drag_max_distance_abs(1, 0)) - threshold_base * 2.0_c_float) * &
                                   0.20_c_float, 0.0_c_float, threshold_base * 4.0_c_float)
            distance_from_edge_y = max(bb(2) - ctx%io%mouse_pos(2), ctx%io%mouse_pos(2) - bb(4))
            if (distance_from_edge_y >= threshold_y) undocking_tab = .true.
            if (drag_distance_from_edge_x > threshold_x) then
               if ((drag_dir < 0_int32 .and. t == 1_int32) .or. (drag_dir > 0_int32 .and. t == ctx%tab_bars(b)%n_tabs)) &
                  undocking_tab = .true.
            endif
         endif
         if (undocking_tab) then
            if (present(undock)) undock = .true.
            ctx%moving_window = dw
            call ui_set_active_id(ctx, ctx%windows(dw)%move_id, dw)
            ctx%active_id_click_offset = ctx%active_id_click_offset - (ctx%windows(dw)%pos - bb(1:2))
            ctx%active_id_no_clear_on_focus_loss = .true.
            ctx%active_id_using_nav_dir_mask = 15_int32 ! (1 << ImGuiDir_COUNT) - 1
            ctx%active_id_using_all_keys = .true.
            call ui_nav_move_request_cancel(ctx)
         endif
      endif
   endif

   ! the tab's shape, label, close button
   is_visible = iand(ctx%last_item_status, UI_ISF_VISIBLE) /= 0_int32 .and. iand(flags, UI_TAB_ITEM_INVISIBLE) == 0_int32
   if (is_visible) then
      lw = ctx%windows(w)%dl_window
      tab_bar_focused = iand(ctx%tab_bars(b)%flags, UI_TAB_BAR_IS_FOCUSED) /= 0_int32
      if (held .or. hovered) then
         tab_col = ui_color_u32(ctx, ImGuiCol_TabHovered)
      elseif (tab_contents_visible) then
         if (tab_bar_focused) then
            tab_col = ui_color_u32(ctx, ImGuiCol_TabSelected)
         else
            tab_col = ui_color_u32(ctx, ImGuiCol_TabDimmedSelected)
         endif
      elseif (tab_bar_focused) then
         tab_col = ui_color_u32(ctx, ImGuiCol_Tab)
      else
         tab_col = ui_color_u32(ctx, ImGuiCol_TabDimmed)
      endif
      call ui_tab_item_background(ctx, bb, flags, tab_col)
      if (tab_contents_visible .and. iand(ctx%tab_bars(b)%flags, ImGuiTabBarFlags_DrawSelectedOverline) /= 0_int32 .and. &
          ctx%style%tab_bar_overline_size > 0.0_c_float) then
         tl = [bb(1) + 0.0_c_float, bb(2) + ctx%style%tab_bar_overline_size * 0.5_c_float]
         tr = [bb(3) + 0.0_c_float, bb(2) + ctx%style%tab_bar_overline_size * 0.5_c_float]
         if (tab_bar_focused) then
            overline_col = ui_color_u32(ctx, ImGuiCol_TabSelectedOverline)
         else
            overline_col = ui_color_u32(ctx, ImGuiCol_TabDimmedSelectedOverline)
         endif
         if (ctx%style%tab_rounding > 0.0_c_float) then
            rounding = ctx%style%tab_rounding
            call ui_dl_path_arc_to_fast(ctx%windows(lw)%draw_list, tl(1) + rounding, tl(2) + rounding, rounding, 7_int32, &
                                        9_int32)
            call ui_dl_path_arc_to_fast(ctx%windows(lw)%draw_list, tr(1) - rounding, tr(2) + rounding, rounding, 9_int32, &
                                        11_int32)
            call ui_dl_path_stroke(ctx%windows(lw)%draw_list, overline_col, ctx%style%tab_bar_overline_size, 0_c_int)
         else
            call ui_dl_add_line(ctx%windows(lw)%draw_list, tl(1), tl(2), tr(1), tr(2), overline_col, &
                                ctx%style%tab_bar_overline_size, 0_c_int)
         endif
      endif
      call ui_render_nav_cursor(ctx, bb, id)

      ! a right click selects (the context menu's idiom)
      hovered_unblocked = ui_is_item_hovered(ctx, ImGuiHoveredFlags_AllowWhenBlockedByPopup)
      if (ctx%tab_bars(b)%selected_tab_id /= ctx%tab_bars(b)%tabs(t)%id .and. hovered_unblocked .and. &
          .not. is_tab_button) then
         if (ui_is_mouse_clicked(ctx, 1_int32) .or. ui_is_mouse_released(ctx, 1_int32)) &
            ctx%tab_bars(b)%next_selected_tab_id = id
      endif
      if (iand(ctx%tab_bars(b)%flags, ImGuiTabBarFlags_NoCloseWithMiddleMouseButton) /= 0_int32) &
         flags = ior(flags, ImGuiTabItemFlags_NoCloseWithMiddleMouseButton)

      ! the label, the close button
      close_button_id = 0_int32
      if (has_open) then
         seed = id
         if (dw > 0_int32) seed = ctx%windows(dw)%id
         close_button_id = ui_hash_str('#CLOSE', seed)
      endif
      pad = ctx%tab_bars(b)%frame_padding
      if (tab_just_unsaved) then
         call ui_tab_item_label_and_close_button(ctx, bb, iand(flags, not(ImGuiTabItemFlags_UnsavedDocument)), pad, &
                                                 label, id, close_button_id, tab_contents_visible, just_closed, &
                                                 text_clipped)
      else
         call ui_tab_item_label_and_close_button(ctx, bb, flags, pad, label, id, close_button_id, &
                                                 tab_contents_visible, just_closed, text_clipped)
      endif
      if (just_closed .and. has_open) then
         p_open = .false.
         call ui_tab_bar_close_tab(ctx, b, t)
      endif
      if (dw > 0_int32 .and. (hovered .or. ctx%hovered_id == close_button_id)) &
         ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HOVERED_WINDOW)

      ! the tooltip of a clipped label
      if (text_clipped .and. ctx%hovered_id == id .and. .not. held) then
         if (iand(ctx%tab_bars(b)%flags, ImGuiTabBarFlags_NoTooltip) == 0_int32 .and. &
             iand(ctx%tab_bars(b)%tabs(t)%flags, ImGuiTabItemFlags_NoTooltip) == 0_int32) &
            call ui_set_item_tooltip(ctx, label(1:ui_find_rendered_text_end(label)))
      endif
   endif

   if (want_clip_rect) call ui_pop_clip_rect(ctx)
   ctx%windows(w)%cursor_pos = backup_main_cursor_pos
   if (is_tab_button) then
      ret = pressed
   else
      ret = tab_contents_visible
   endif
   endfunction ui_tab_item_ex

   subroutine ui_tab_bar_add_tab(ctx, b, tab_flags, window, tab_id, has_close_button)
   !< `TabBarAddTab(tab_bar, tab_flags, window)`: a docked window's tab registered before it is submitted (not while
   !< the bar is begun), so that the bar's order and the window's width are known to the next layout.
   type(ui_context), intent(inout) :: ctx              !< Context.
   integer(int32),   intent(in)    :: b                !< Bar.
   integer(int32),   intent(in)    :: tab_flags        !< `ImGuiTabItemFlags`.
   integer(int32),   intent(in)    :: window           !< The window (handle).
   integer(int32),   intent(in)    :: tab_id           !< Its tab ID.
   logical,          intent(in)    :: has_close_button !< The window has a close button.
   integer(int32)                  :: t                !< New tab.

   call push_tab(ctx%tab_bars(b), t)
   associate(tab => ctx%tab_bars(b)%tabs(t))
   tab%id = tab_id
   tab%flags = tab_flags
   if (.not. has_close_button) tab%flags = ior(tab%flags, UI_TAB_ITEM_NO_CLOSE_BUTTON)
   tab%last_frame_visible = ctx%tab_bars(b)%curr_frame_visible
   if (tab%last_frame_visible == -1_int32) tab%last_frame_visible = ctx%frame_count - 1_int32
   tab%window = window
   endassociate
   endsubroutine ui_tab_bar_add_tab

   subroutine ui_tab_bar_remove_tab(ctx, b, tab_id)
   !< `TabBarRemoveTab(tab_bar, tab_id)`: the tab removed, the selection's references to it cleared.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: b      !< Bar.
   integer(int32),   intent(in)    :: tab_id !< Tab ID.
   integer(int32)                  :: t, k   !< Tab, counter.

   associate(tb => ctx%tab_bars(b))
   t = ui_tab_bar_find_tab_by_id(tb, tab_id)
   if (t > 0_int32) then
      do k = t, tb%n_tabs - 1_int32
         tb%tabs(k) = tb%tabs(k + 1_int32)
      enddo
      tb%n_tabs = tb%n_tabs - 1_int32
   endif
   if (tb%visible_tab_contents_id == tab_id) tb%visible_tab_contents_id = 0_int32
   if (tb%selected_tab_id == tab_id) tb%selected_tab_id = 0_int32
   if (tb%next_selected_tab_id == tab_id) tb%next_selected_tab_id = 0_int32
   endassociate
   endsubroutine ui_tab_bar_remove_tab

   subroutine ui_tab_bar_close_tab(ctx, b, t)
   !< `TabBarCloseTab(tab_bar, tab)`: a close asked by the user. A plain tab is closed at once (no frame of lag); an
   !< unsaved document's (or `NoAssumedClosure`) is only selected, the program deciding.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: b   !< Bar.
   integer(int32),   intent(in)    :: t   !< Tab.

   associate(tb => ctx%tab_bars(b), tab => ctx%tab_bars(b)%tabs(t))
   if (iand(tab%flags, UI_TAB_ITEM_FLAGS_BUTTON) /= 0_int32) return
   if (iand(tab%flags, ior(ImGuiTabItemFlags_UnsavedDocument, ImGuiTabItemFlags_NoAssumedClosure)) == 0_int32) then
      tab%want_close = .true.
      if (tb%visible_tab_contents_id == tab%id) then
         tab%last_frame_visible = -1_int32
         tb%selected_tab_id = 0_int32
         tb%next_selected_tab_id = 0_int32
      endif
   else
      if (tb%visible_tab_contents_id /= tab%id) tb%next_selected_tab_id = tab%id
   endif
   endassociate
   endsubroutine ui_tab_bar_close_tab

   subroutine ui_tab_bar_queue_focus(ctx, b, t)
   !< `TabBarQueueFocus(tab_bar, tab)`: the tab selected by the next layout.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: b   !< Bar.
   integer(int32),   intent(in)    :: t   !< Tab.

   ctx%tab_bars(b)%next_selected_tab_id = ctx%tab_bars(b)%tabs(t)%id
   endsubroutine ui_tab_bar_queue_focus

   subroutine ui_tab_bar_queue_reorder(ctx, b, t, offset)
   !< `TabBarQueueReorder(tab_bar, tab, offset)`: the tab moved by `offset` places by the next layout.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: b      !< Bar.
   integer(int32),   intent(in)    :: t      !< Tab.
   integer(int32),   intent(in)    :: offset !< Places (non-zero).

   ctx%tab_bars(b)%reorder_request_tab_id = ctx%tab_bars(b)%tabs(t)%id
   ctx%tab_bars(b)%reorder_request_offset = offset
   endsubroutine ui_tab_bar_queue_reorder

   subroutine ui_tab_bar_queue_reorder_from_mouse_pos(ctx, b, t, mouse_x)
   !< `TabBarQueueReorderFromMousePos(tab_bar, src_tab, mouse_pos)`: the tab dragged to the mouse moved across the
   !< tabs it passes (their spacing included), within its section, stopped by a `NoReorder` tab (`Reorderable` bars).
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: b       !< Bar.
   integer(int32),   intent(in)    :: t       !< The tab dragged.
   real(c_float),    intent(in)    :: mouse_x !< Mouse abscissa [pixels].
   real(c_float)                   :: tab_spacing, bar_offset, x1, x2 !< Geometry.
   integer(int32)                  :: dir, dst_idx, i, sect !< Direction, destination, counter, section.

   associate(tb => ctx%tab_bars(b))
   if (iand(tb%flags, ImGuiTabBarFlags_Reorderable) == 0_int32) return
   tab_spacing = ctx%style%item_inner_spacing(1)
   sect = iand(tb%tabs(t)%flags, UI_TAB_ITEM_SECTION_MASK)
   if (sect == 0_int32) then
      bar_offset = tb%bar_rect(1) - tb%scrolling_target
   else
      bar_offset = tb%bar_rect(1) - 0.0_c_float
   endif
   dir = 1_int32
   if ((bar_offset + tb%tabs(t)%offset) > mouse_x) dir = -1_int32
   dst_idx = t
   i = t
   do while (i >= 1_int32 .and. i <= tb%n_tabs)
      if (iand(tb%tabs(i)%flags, ImGuiTabItemFlags_NoReorder) /= 0_int32) exit
      if (iand(tb%tabs(i)%flags, UI_TAB_ITEM_SECTION_MASK) /= sect) exit
      dst_idx = i
      x1 = (bar_offset + tb%tabs(i)%offset) - tab_spacing
      x2 = ((bar_offset + tb%tabs(i)%offset) + tb%tabs(i)%width) + tab_spacing
      if ((dir < 0_int32 .and. mouse_x > x1) .or. (dir > 0_int32 .and. mouse_x < x2)) exit
      i = i + dir
   enddo
   endassociate
   if (dst_idx /= t) call ui_tab_bar_queue_reorder(ctx, b, t, dst_idx - t)
   endsubroutine ui_tab_bar_queue_reorder_from_mouse_pos

   function ui_tab_bar_process_reorder(ctx, b) result(done)
   !< `TabBarProcessReorder(tab_bar)`: the queued move applied (the tabs between shifted by one), unless the tab or its
   !< destination is `NoReorder` or in another section.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: b    !< Bar.
   logical                         :: done !< Moved.
   integer(int32)                  :: t1, t2, k !< Tabs, counter.
   type(ui_tab_item)               :: item_tmp  !< The tab moved.

   done = .false.
   associate(tb => ctx%tab_bars(b))
   t1 = ui_tab_bar_find_tab_by_id(tb, tb%reorder_request_tab_id)
   if (t1 == 0_int32) return
   if (iand(tb%tabs(t1)%flags, ImGuiTabItemFlags_NoReorder) /= 0_int32) return
   t2 = t1 + tb%reorder_request_offset
   if (t2 < 1_int32 .or. t2 > tb%n_tabs) return
   if (iand(tb%tabs(t2)%flags, ImGuiTabItemFlags_NoReorder) /= 0_int32) return
   if (iand(tb%tabs(t1)%flags, UI_TAB_ITEM_SECTION_MASK) /= iand(tb%tabs(t2)%flags, UI_TAB_ITEM_SECTION_MASK)) return
   item_tmp = tb%tabs(t1)
   if (tb%reorder_request_offset > 0_int32) then
      do k = t1, t2 - 1_int32
         tb%tabs(k) = tb%tabs(k + 1_int32)
      enddo
   else
      do k = t1, t2 + 1_int32, -1_int32
         tb%tabs(k) = tb%tabs(k - 1_int32)
      enddo
   endif
   tb%tabs(t2) = item_tmp
   if (iand(tb%flags, UI_TAB_BAR_SAVE_SETTINGS) /= 0_int32) then
      if (ctx%settings_dirty_timer <= 0.0_c_float) ctx%settings_dirty_timer = ctx%ini_saving_rate
   endif
   endassociate
   done = .true.
   endfunction ui_tab_bar_process_reorder

   ! the layout

   pure function section_of(flags) result(s)
   !< `TabItemGetSectionIdx`: 0 leading, 1 central, 2 trailing.
   integer(int32), intent(in) :: flags !< Tab's flags.
   integer(int32)             :: s     !< Section.

   if (iand(flags, ImGuiTabItemFlags_Leading) /= 0_int32) then
      s = 0_int32
   elseif (iand(flags, ImGuiTabItemFlags_Trailing) /= 0_int32) then
      s = 2_int32
   else
      s = 1_int32
   endif
   endfunction section_of

   subroutine sort_by_begin_order(tb)
   !< The tabs sorted by submission order (`TabItemComparerByBeginOrder`), stable.
   type(ui_tab_bar), intent(inout) :: tb  !< Bar.
   type(ui_tab_item)               :: key !< Tab inserted.
   integer(int32)                  :: i, j !< Counters.

   do i = 2_int32, tb%n_tabs
      key = tb%tabs(i)
      j = i - 1_int32
      do while (j >= 1_int32)
         if (tb%tabs(j)%begin_order <= key%begin_order) exit
         tb%tabs(j + 1_int32) = tb%tabs(j)
         j = j - 1_int32
      enddo
      tb%tabs(j + 1_int32) = key
   enddo
   endsubroutine sort_by_begin_order

   subroutine sort_by_section(tb)
   !< The tabs sorted by section, then by their index during the layout (`TabItemComparerBySection`).
   type(ui_tab_bar), intent(inout) :: tb   !< Bar.
   type(ui_tab_item)               :: key  !< Tab inserted.
   integer(int32)                  :: i, j !< Counters.
   integer(int32)                  :: ks   !< Its section.

   do i = 2_int32, tb%n_tabs
      key = tb%tabs(i)
      ks = section_of(key%flags)
      j = i - 1_int32
      do while (j >= 1_int32)
         if (section_of(tb%tabs(j)%flags) < ks) exit
         if (section_of(tb%tabs(j)%flags) == ks .and. tb%tabs(j)%index_during_layout <= key%index_during_layout) exit
         tb%tabs(j + 1_int32) = tb%tabs(j)
         j = j - 1_int32
      enddo
      tb%tabs(j + 1_int32) = key
   enddo
   endsubroutine sort_by_section

   pure function shrink_precedes(wa, ia, wb, ib) result(yes)
   !< `ShrinkWidthItemComparer(a, b) < 0`: a before b (the widest first, the width difference truncated, then the larger
   !< index first).
   real(c_float),  intent(in) :: wa, wb !< Widths.
   integer(int32), intent(in) :: ia, ib !< Indices.
   logical                    :: yes    !< a before b.
   integer(int32)             :: d      !< Difference.

   d = int(wb - wa, int32)
   if (d /= 0_int32) then
      yes = d < 0_int32
   else
      yes = (ib - ia) < 0_int32
   endif
   endfunction shrink_precedes

   subroutine shrink_widths(tb, first, count, width_excess_in, width_min)
   !< `ShrinkWidths(items, count, width_excess, width_min)` on the bar's shrink buffer `first + 1 .. first + count`: the
   !< widest items shrunk first to the next width, down to `width_min`; the widths then rounded down and the remainder
   !< given back a pixel at a time.
   type(ui_tab_bar), intent(inout) :: tb              !< Bar.
   integer(int32),   intent(in)    :: first           !< Offset in the buffer.
   integer(int32),   intent(in)    :: count           !< Items.
   real(c_float),    intent(in)    :: width_excess_in !< Width to remove [pixels].
   real(c_float),    intent(in)    :: width_min       !< Smallest width [pixels].
   real(c_float)                   :: width_excess    !< Width left to remove.
   real(c_float)                   :: max_w, base_w, w_this, w_rounded, w_add !< Widths.
   real(c_float)                   :: kw, ki0         !< Item inserted (width, initial width).
   integer(int32)                  :: ki              !< ... its index.
   integer(int32)                  :: i, j, n, count_same_width !< Counters.

   width_excess = width_excess_in
   if (count == 1_int32) then
      if (tb%shrink_width(first + 1_int32) >= 0.0_c_float) &
         tb%shrink_width(first + 1_int32) = max(tb%shrink_width(first + 1_int32) - width_excess, width_min)
      return
   endif
   do i = first + 2_int32, first + count
      kw = tb%shrink_width(i)
      ki0 = tb%shrink_initial(i)
      ki = tb%shrink_index(i)
      j = i - 1_int32
      do while (j >= first + 1_int32)
         if (.not. shrink_precedes(kw, ki, tb%shrink_width(j), tb%shrink_index(j))) exit
         tb%shrink_width(j + 1_int32) = tb%shrink_width(j)
         tb%shrink_initial(j + 1_int32) = tb%shrink_initial(j)
         tb%shrink_index(j + 1_int32) = tb%shrink_index(j)
         j = j - 1_int32
      enddo
      tb%shrink_width(j + 1_int32) = kw
      tb%shrink_initial(j + 1_int32) = ki0
      tb%shrink_index(j + 1_int32) = ki
   enddo
   associate(wd => tb%shrink_width)
   count_same_width = 1_int32
   do while (width_excess > 0.001_c_float .and. count_same_width < count)
      do while (count_same_width < count)
         if (.not. (wd(first + 1_int32) <= wd(first + count_same_width + 1_int32))) exit
         count_same_width = count_same_width + 1_int32
      enddo
      max_w = wd(first + 1_int32) - 1.0_c_float
      if (count_same_width < count) then
         if (wd(first + count_same_width + 1_int32) >= 0.0_c_float) &
            max_w = wd(first + 1_int32) - wd(first + count_same_width + 1_int32)
      endif
      max_w = min(wd(first + 1_int32) - width_min, max_w)
      if (max_w <= 0.0_c_float) exit
      base_w = min(width_excess / real(count_same_width, c_float), max_w)
      do n = 1_int32, count_same_width
         w_this = min(base_w, wd(first + n) - width_min)
         wd(first + n) = wd(first + n) - w_this
         width_excess = width_excess - w_this
      enddo
   enddo
   width_excess = 0.0_c_float
   do n = 1_int32, count
      w_rounded = im_trunc(wd(first + n))
      width_excess = width_excess + (wd(first + n) - w_rounded)
      wd(first + n) = w_rounded
   enddo
   do while (width_excess > 0.0_c_float)
      do n = 1_int32, count
         if (.not. (width_excess > 0.0_c_float)) exit
         w_add = min(tb%shrink_initial(first + n) - wd(first + n), 1.0_c_float)
         wd(first + n) = wd(first + n) + w_add
         width_excess = width_excess - w_add
      enddo
   enddo
   endassociate
   endsubroutine shrink_widths

   subroutine tab_bar_layout(ctx, b)
   !< `TabBarLayout(tab_bar)`: once a frame, by the first tab (or by `EndTabBar`): the tabs gone removed, the sections
   !< sorted, the requests (selection, reorder, the list popup, the scroll arrows, the wheel) applied, the widths
   !< computed and shrunk, the offsets laid out, the scrolling updated, the bar's item size declared.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: b   !< Bar.
   integer(int32)  :: tab_dst_n, tab_src_n, tab_n, section_n, curr_section_n, curr_tab_section_n, prev_tab_section_n !< ..
   integer(int32)  :: scroll_to_tab_id, most_recently_selected_tab, tab_to_select, scroll_and_select_tab !< Tabs, IDs.
   integer(int32)  :: shrink_buffer_indexes(0:2), shrink_data_count, shrink_data_offset, section_tab_index, k, w !< ...
   integer(int32)  :: sec_count(0:2) !< Sections' tab counts.
   integer(int32)  :: wheel_slot     !< The wheel's owner slot.
   real(c_float)   :: sec_width(0:2), sec_wasm(0:2), sec_spacing(0:2) !< Sections' widths (after shrinking, after the
                                                                       !< minimum shrink width) and spacings.
   real(c_float)   :: tab_spacing, shrink_min_width, width_all_tabs_after_min_width_shrink, width_to_use !< Widths.
   real(c_float)   :: section_0_w, section_1_w, section_2_w, width_excess, shrinked_width, tab_offset, wheel !< ...
   real(c_float)   :: scroll_step, cw(2) !< Wheel step, content size.
   logical         :: scroll_to_selected_tab, need_sort_by_section, found_selected_tab_id, can_scroll, can_shrink !< ..
   logical         :: central_section_is_visible, tab_bar_appearing, has_close_or_unsaved, teleport !< ...
   character(len=NAME_BUF) :: nbuf   !< A tab's name (copied: not passed as a part of the context).
   integer(int32)  :: nlen           !< Its length.

   ctx%tab_bars(b)%want_layout = .false.
   associate(tb => ctx%tab_bars(b))
   scroll_to_selected_tab = (tb%bar_rect_prev_width > (tb%bar_rect(3) - tb%bar_rect(1)))
   tb%bar_rect_prev_width = tb%bar_rect(3) - tb%bar_rect(1)

   ! garbage collect by compacting the list; detect a tab that changed section
   tab_dst_n = 0_int32
   need_sort_by_section = .false.
   sec_count = 0_int32
   sec_width = 0.0_c_float
   sec_wasm = 0.0_c_float
   sec_spacing = 0.0_c_float
   do tab_src_n = 1_int32, tb%n_tabs
      if (tb%tabs(tab_src_n)%last_frame_visible < tb%prev_frame_visible .or. tb%tabs(tab_src_n)%want_close) then
         if (tb%visible_tab_contents_id == tb%tabs(tab_src_n)%id) tb%visible_tab_contents_id = 0_int32
         if (tb%selected_tab_id == tb%tabs(tab_src_n)%id) tb%selected_tab_id = 0_int32
         if (tb%next_selected_tab_id == tb%tabs(tab_src_n)%id) tb%next_selected_tab_id = 0_int32
         cycle
      endif
      tab_dst_n = tab_dst_n + 1_int32
      if (tab_dst_n /= tab_src_n) tb%tabs(tab_dst_n) = tb%tabs(tab_src_n)
      tb%tabs(tab_dst_n)%index_during_layout = tab_dst_n - 1_int32
      curr_tab_section_n = section_of(tb%tabs(tab_dst_n)%flags)
      if (tab_dst_n > 1_int32) then
         prev_tab_section_n = section_of(tb%tabs(tab_dst_n - 1_int32)%flags)
         if (curr_tab_section_n == 0_int32 .and. prev_tab_section_n /= 0_int32) need_sort_by_section = .true.
         if (prev_tab_section_n == 2_int32 .and. curr_tab_section_n /= 2_int32) need_sort_by_section = .true.
      endif
      sec_count(curr_tab_section_n) = sec_count(curr_tab_section_n) + 1_int32
   enddo
   tb%n_tabs = tab_dst_n
   if (need_sort_by_section) call sort_by_section(tb)

   ! spacing between sections
   tab_spacing = ctx%style%item_inner_spacing(1)
   if (sec_count(0) > 0_int32 .and. (sec_count(1) + sec_count(2)) > 0_int32) sec_spacing(0) = tab_spacing
   if (sec_count(1) > 0_int32 .and. sec_count(2) > 0_int32) sec_spacing(1) = tab_spacing

   ! the next selected tab
   scroll_to_tab_id = 0_int32
   if (tb%next_scroll_to_tab_id /= 0_int32) then
      scroll_to_tab_id = tb%next_scroll_to_tab_id
      tb%next_scroll_to_tab_id = 0_int32
   endif
   if (tb%next_selected_tab_id /= 0_int32) then
      tb%selected_tab_id = tb%next_selected_tab_id
      tb%next_selected_tab_id = 0_int32
      scroll_to_tab_id = tb%selected_tab_id
   endif
   endassociate

   ! the reorder request
   if (ctx%tab_bars(b)%reorder_request_tab_id /= 0_int32) then
      if (ui_tab_bar_process_reorder(ctx, b)) then
         if (ctx%tab_bars(b)%reorder_request_tab_id == ctx%tab_bars(b)%selected_tab_id) &
            scroll_to_tab_id = ctx%tab_bars(b)%reorder_request_tab_id
      endif
      ctx%tab_bars(b)%reorder_request_tab_id = 0_int32
   endif

   ! the list popup (it moves the bar's left edge)
   if (iand(ctx%tab_bars(b)%flags, ImGuiTabBarFlags_TabListPopupButton) /= 0_int32) then
      tab_to_select = tab_bar_tab_list_popup_button(ctx, b)
      if (tab_to_select > 0_int32) then
         ctx%tab_bars(b)%selected_tab_id = ctx%tab_bars(b)%tabs(tab_to_select)%id
         scroll_to_tab_id = ctx%tab_bars(b)%selected_tab_id
      endif
   endif

   ! the shrink buffer, laid out as leading, trailing, central
   shrink_buffer_indexes = [0_int32, sec_count(0) + sec_count(2), sec_count(0)]
   call grow_shrink_buffer(ctx%tab_bars(b))
   if (iand(ctx%tab_bars(b)%flags, ImGuiTabBarFlags_FittingPolicyMixed) /= 0_int32) then
      shrink_min_width = ctx%style%tab_min_width_shrink
   else
      shrink_min_width = 1.0_c_float
   endif

   ! the tabs' ideal widths
   most_recently_selected_tab = 0_int32
   curr_section_n = -1_int32
   found_selected_tab_id = .false.
   do tab_n = 1_int32, ctx%tab_bars(b)%n_tabs
      associate(tb => ctx%tab_bars(b))
      if (iand(tb%tabs(tab_n)%flags, UI_TAB_ITEM_FLAGS_BUTTON) == 0_int32) then
         if (most_recently_selected_tab == 0_int32) then
            most_recently_selected_tab = tab_n
         elseif (tb%tabs(most_recently_selected_tab)%last_frame_selected < tb%tabs(tab_n)%last_frame_selected) then
            most_recently_selected_tab = tab_n
         endif
      endif
      if (tb%tabs(tab_n)%id == tb%selected_tab_id) found_selected_tab_id = .true.
      if (scroll_to_tab_id == 0_int32 .and. ctx%nav_just_moved_to_id == tb%tabs(tab_n)%id) scroll_to_tab_id = tb%tabs(tab_n)%id
      has_close_or_unsaved = iand(tb%tabs(tab_n)%flags, UI_TAB_ITEM_NO_CLOSE_BUTTON) == 0_int32 .or. &
                             iand(tb%tabs(tab_n)%flags, ImGuiTabItemFlags_UnsavedDocument) /= 0_int32
      endassociate
      if (ctx%tab_bars(b)%tabs(tab_n)%requested_width >= 0.0_c_float) then
         ctx%tab_bars(b)%tabs(tab_n)%content_width = ctx%tab_bars(b)%tabs(tab_n)%requested_width
      else
         call copy_tab_name(ctx, b, tab_n, nbuf, nlen)
         cw = ui_tab_item_calc_size(ctx, nbuf(1:nlen), has_close_or_unsaved)
         ctx%tab_bars(b)%tabs(tab_n)%content_width = cw(1)
      endif
      associate(tb => ctx%tab_bars(b), tab => ctx%tab_bars(b)%tabs(tab_n))
      if (iand(tab%flags, UI_TAB_ITEM_FLAGS_BUTTON) == 0_int32) tab%content_width = max(tab%content_width, &
                                                                                   ctx%style%tab_min_width_base)
      section_n = section_of(tab%flags)
      if (section_n == curr_section_n) then
         sec_width(section_n) = sec_width(section_n) + (tab%content_width + tab_spacing)
         sec_wasm(section_n) = sec_wasm(section_n) + (min(tab%content_width, shrink_min_width) + tab_spacing)
      else
         sec_width(section_n) = sec_width(section_n) + (tab%content_width + 0.0_c_float)
         sec_wasm(section_n) = sec_wasm(section_n) + (min(tab%content_width, shrink_min_width) + 0.0_c_float)
      endif
      curr_section_n = section_n
      k = shrink_buffer_indexes(section_n) + 1_int32
      shrink_buffer_indexes(section_n) = k
      tb%shrink_index(k) = tab_n - 1_int32
      tb%shrink_width(k) = tab%content_width
      tb%shrink_initial(k) = tab%content_width
      tab%width = max(tab%content_width, 1.0_c_float)
      endassociate
   enddo

   associate(tb => ctx%tab_bars(b))
   ! the total ideal width
   width_all_tabs_after_min_width_shrink = 0.0_c_float
   tb%width_all_tabs_ideal = 0.0_c_float
   do section_n = 0_int32, 2_int32
      tb%width_all_tabs_ideal = tb%width_all_tabs_ideal + (sec_width(section_n) + sec_spacing(section_n))
      width_all_tabs_after_min_width_shrink = width_all_tabs_after_min_width_shrink + &
                                              (sec_wasm(section_n) + sec_spacing(section_n))
   enddo

   ! the scroll arrows (they move the bar's right edge)
   can_scroll = iand(tb%flags, ior(ImGuiTabBarFlags_FittingPolicyScroll, ImGuiTabBarFlags_FittingPolicyMixed)) /= 0_int32
   if (iand(tb%flags, ImGuiTabBarFlags_FittingPolicyScroll) /= 0_int32) then
      width_to_use = tb%width_all_tabs
   else
      width_to_use = width_all_tabs_after_min_width_shrink
   endif
   tb%scroll_button_enabled = (width_to_use > (tb%bar_rect(3) - tb%bar_rect(1)) .and. tb%n_tabs > 1_int32) .and. &
                              iand(tb%flags, ImGuiTabBarFlags_NoTabListScrollingButtons) == 0_int32 .and. can_scroll
   endassociate
   if (ctx%tab_bars(b)%scroll_button_enabled) then
      scroll_and_select_tab = tab_bar_scrolling_buttons(ctx, b)
      if (scroll_and_select_tab > 0_int32) then
         if (iand(ctx%tab_bars(b)%tabs(scroll_and_select_tab)%flags, UI_TAB_ITEM_FLAGS_BUTTON) == 0_int32) &
            ctx%tab_bars(b)%selected_tab_id = ctx%tab_bars(b)%tabs(scroll_and_select_tab)%id
         scroll_to_tab_id = ctx%tab_bars(b)%tabs(scroll_and_select_tab)%id
      endif
   endif

   associate(tb => ctx%tab_bars(b))
   if (scroll_to_tab_id == 0_int32 .and. scroll_to_selected_tab) scroll_to_tab_id = tb%selected_tab_id

   ! shrink the widths when the tabs do not fit
   section_0_w = sec_width(0) + sec_spacing(0)
   section_1_w = sec_width(1) + sec_spacing(1)
   section_2_w = sec_width(2) + sec_spacing(2)
   central_section_is_visible = (section_0_w + section_2_w) < (tb%bar_rect(3) - tb%bar_rect(1))
   if (central_section_is_visible) then
      width_excess = max(section_1_w - (((tb%bar_rect(3) - tb%bar_rect(1)) - section_0_w) - section_2_w), 0.0_c_float)
   else
      width_excess = (section_0_w + section_2_w) - (tb%bar_rect(3) - tb%bar_rect(1))
   endif
   can_shrink = iand(tb%flags, ior(ImGuiTabBarFlags_FittingPolicyShrink, ImGuiTabBarFlags_FittingPolicyMixed)) /= 0_int32
   if (width_excess >= 1.0_c_float .and. (can_shrink .or. .not. central_section_is_visible)) then
      if (central_section_is_visible) then
         shrink_data_count = sec_count(1)
         shrink_data_offset = sec_count(0) + sec_count(2)
      else
         shrink_data_count = sec_count(0) + sec_count(2)
         shrink_data_offset = 0_int32
      endif
      call shrink_widths(tb, shrink_data_offset, shrink_data_count, width_excess, shrink_min_width)
      do tab_n = shrink_data_offset + 1_int32, shrink_data_offset + shrink_data_count
         k = tb%shrink_index(tab_n) + 1_int32
         shrinked_width = im_trunc(tb%shrink_width(tab_n))
         if (shrinked_width < 0.0_c_float) cycle
         shrinked_width = max(1.0_c_float, shrinked_width)
         section_n = section_of(tb%tabs(k)%flags)
         sec_width(section_n) = sec_width(section_n) - (tb%tabs(k)%width - shrinked_width)
         tb%tabs(k)%width = shrinked_width
      enddo
   endif

   ! lay out the tabs
   section_tab_index = 0_int32
   tab_offset = 0.0_c_float
   tb%width_all_tabs = 0.0_c_float
   do section_n = 0_int32, 2_int32
      if (section_n == 2_int32) tab_offset = min(max(0.0_c_float, (tb%bar_rect(3) - tb%bar_rect(1)) - sec_width(2)), &
                                                 tab_offset)
      do tab_n = 1_int32, sec_count(section_n)
         k = section_tab_index + tab_n
         tb%tabs(k)%offset = tab_offset
         tb%tabs(k)%name_offset = -1_int32
         if (tab_n < sec_count(section_n)) then
            tab_offset = tab_offset + (tb%tabs(k)%width + ctx%style%item_inner_spacing(1))
         else
            tab_offset = tab_offset + (tb%tabs(k)%width + 0.0_c_float)
         endif
      enddo
      tb%width_all_tabs = tb%width_all_tabs + max(sec_width(section_n) + sec_spacing(section_n), 0.0_c_float)
      tab_offset = tab_offset + sec_spacing(section_n)
      section_tab_index = section_tab_index + sec_count(section_n)
   enddo

   ! the names cleared (this frame's tabs append theirs)
   tb%names_len = 0_int32

   ! the selected tab lost: the most recently selected one
   tab_bar_appearing = (tb%prev_frame_visible + 1_int32 < ctx%frame_count)
   if (.not. found_selected_tab_id .and. .not. tab_bar_appearing) tb%selected_tab_id = 0_int32
   if (tb%selected_tab_id == 0_int32 .and. tb%next_selected_tab_id == 0_int32 .and. most_recently_selected_tab > 0_int32) &
      then
      tb%selected_tab_id = tb%tabs(most_recently_selected_tab)%id
      scroll_to_tab_id = tb%selected_tab_id
   endif

   ! lock the visible tab
   tb%visible_tab_contents_id = tb%selected_tab_id
   tb%visible_tab_was_submitted = .false.
   tb%last_tab_item_contents_appearing = .false.
   endassociate

   ! the scroll requests
   if (scroll_to_tab_id /= 0_int32) then
      call tab_bar_scroll_to_tab(ctx, b, scroll_to_tab_id, sec_count, sec_width, sec_spacing)
   elseif (ctx%tab_bars(b)%scroll_button_enabled) then
      if (ui_is_mouse_hovering_rect(ctx, ctx%tab_bars(b)%bar_rect(1), ctx%tab_bars(b)%bar_rect(2), &
                                    ctx%tab_bars(b)%bar_rect(3), ctx%tab_bars(b)%bar_rect(4), .true.)) then
         if (ui_is_window_content_hoverable(ctx, ctx%current_window, 0_int32)) then
            if (ctx%io%mouse_wheel_request_axis_swap) then
               wheel = ctx%io%mouse_wheel
               wheel_slot = UI_SLOT_WHEEL_Y
            else
               wheel = ctx%io%mouse_wheel_h
               wheel_slot = UI_SLOT_WHEEL_X
            endif
            associate(tb => ctx%tab_bars(b))
            if (ui_test_key_owner(ctx, wheel_slot, tb%id) .and. wheel /= 0.0_c_float) then
               scroll_step = (wheel * scrollable_width(tb, sec_width, sec_spacing)) / 3.0_c_float
               tb%scrolling_target_dist_to_visibility = 0.0_c_float
               tb%scrolling_target = scroll_clamp(tb, tb%scrolling_target - scroll_step)
            endif
            endassociate
            call ui_set_key_owner(ctx, wheel_slot, ctx%tab_bars(b)%id)
         endif
      endif
   endif

   ! the scrolling
   associate(tb => ctx%tab_bars(b))
   tb%scrolling_anim = scroll_clamp(tb, tb%scrolling_anim)
   tb%scrolling_target = scroll_clamp(tb, tb%scrolling_target)
   if (tb%scrolling_anim /= tb%scrolling_target) then
      tb%scrolling_speed = max(tb%scrolling_speed, 70.0_c_float * ctx%font_size)
      tb%scrolling_speed = max(tb%scrolling_speed, abs(tb%scrolling_target - tb%scrolling_anim) / 0.3_c_float)
      teleport = (tb%prev_frame_visible + 1_int32 < ctx%frame_count) .or. &
                 (tb%scrolling_target_dist_to_visibility > 10.0_c_float * ctx%font_size)
      if (teleport) then
         tb%scrolling_anim = tb%scrolling_target
      else
         tb%scrolling_anim = linear_sweep(tb%scrolling_anim, tb%scrolling_target, ctx%io%delta_time * tb%scrolling_speed)
      endif
   else
      tb%scrolling_speed = 0.0_c_float
   endif
   tb%scrolling_rect_min_x = (tb%bar_rect(1) + sec_width(0)) + sec_spacing(0)
   tb%scrolling_rect_max_x = (tb%bar_rect(3) - sec_width(2)) - sec_spacing(1)
   endassociate

   ! the bar laid out in its window
   w = ctx%current_window
   ctx%windows(w)%cursor_pos = ctx%tab_bars(b)%bar_rect(1:2)
   call ui_item_size(ctx, ctx%tab_bars(b)%width_all_tabs, ctx%tab_bars(b)%bar_rect(4) - ctx%tab_bars(b)%bar_rect(2), &
                     ctx%tab_bars(b)%frame_padding(2))
   ctx%windows(w)%ideal_max_pos(1) = max(ctx%windows(w)%ideal_max_pos(1), &
                                         ctx%tab_bars(b)%bar_rect(1) + ctx%tab_bars(b)%width_all_tabs_ideal)
   endsubroutine tab_bar_layout

   subroutine grow_shrink_buffer(tb)
   !< The shrink buffer at least as long as the tabs.
   type(ui_tab_bar), intent(inout) :: tb !< Bar.
   integer(int32)                  :: n  !< Capacity.

   if (allocated(tb%shrink_index)) then
      if (size(tb%shrink_index, kind=int32) >= tb%n_tabs) return
      deallocate(tb%shrink_index, tb%shrink_width, tb%shrink_initial)
   endif
   n = max(8_int32, 2_int32 * tb%n_tabs)
   allocate(tb%shrink_index(n), tb%shrink_width(n), tb%shrink_initial(n))
   endsubroutine grow_shrink_buffer

   pure function linear_sweep(current, target, speed) result(v)
   !< `ImLinearSweep(current, target, speed)`.
   real(c_float), intent(in) :: current, target, speed !< From, to, step.
   real(c_float)             :: v                      !< Value.

   if (current < target) then
      v = min(current + speed, target)
   elseif (current > target) then
      v = max(current - speed, target)
   else
      v = current
   endif
   endfunction linear_sweep

   pure function scrollable_width(tb, sec_width, sec_spacing) result(v)
   !< `TabBarCalcScrollableWidth`: the bar's width but the leading and trailing sections'.
   type(ui_tab_bar), intent(in) :: tb               !< Bar.
   real(c_float),    intent(in) :: sec_width(0:2)   !< Sections' widths.
   real(c_float),    intent(in) :: sec_spacing(0:2) !< Sections' spacings.
   real(c_float)                :: v                !< Width [pixels].

   v = (((tb%bar_rect(3) - tb%bar_rect(1)) - sec_width(0)) - sec_width(2)) - sec_spacing(1)
   endfunction scrollable_width

   pure function scroll_clamp(tb, scrolling) result(v)
   !< `TabBarScrollClamp`: a scroll within [0, all tabs' width minus the bar's].
   type(ui_tab_bar), intent(in) :: tb        !< Bar.
   real(c_float),    intent(in) :: scrolling !< Scroll [pixels].
   real(c_float)                :: v         !< Clamped.

   v = min(scrolling, tb%width_all_tabs - (tb%bar_rect(3) - tb%bar_rect(1)))
   v = max(v, 0.0_c_float)
   endfunction scroll_clamp

   subroutine tab_bar_scroll_to_tab(ctx, b, tab_id, sec_count, sec_width, sec_spacing)
   !< `TabBarScrollToTab(tab_bar, tab_id, sections)`: the scroll target moved to show the tab (a bit of its neighbour
   !< too, a margin suggesting more), toward the left or the right; leading and trailing tabs clamp to the central
   !< section's ends.
   type(ui_context), intent(inout) :: ctx              !< Context.
   integer(int32),   intent(in)    :: b                !< Bar.
   integer(int32),   intent(in)    :: tab_id           !< Tab ID.
   integer(int32),   intent(in)    :: sec_count(0:2)   !< Sections' counts.
   real(c_float),    intent(in)    :: sec_width(0:2)   !< Sections' widths.
   real(c_float),    intent(in)    :: sec_spacing(0:2) !< Sections' spacings.
   integer(int32)                  :: t                !< Tab.
   real(c_float)                   :: margin, sw, tab_x1, tab_x2 !< Geometry.

   associate(tb => ctx%tab_bars(b))
   t = ui_tab_bar_find_tab_by_id(tb, tab_id)
   if (t == 0_int32) return
   if (iand(tb%tabs(t)%flags, ImGuiTabItemFlags_Leading) /= 0_int32) then
      t = sec_count(0) + 1_int32
   elseif (iand(tb%tabs(t)%flags, ImGuiTabItemFlags_Trailing) /= 0_int32) then
      t = sec_count(0) + sec_count(1) + 1_int32
   endif
   if (t > tb%n_tabs) return
   if (iand(tb%tabs(t)%flags, UI_TAB_ITEM_SECTION_MASK) /= 0_int32) return
   margin = im_clamp((tb%scrolling_rect_max_x - tb%scrolling_rect_min_x) - tb%tabs(t)%width, &
                     ctx%style%item_inner_spacing(1), ctx%font_size * 1.0_c_float)
   sw = scrollable_width(tb, sec_width, sec_spacing)
   if (t - 1_int32 > sec_count(0) - 1_int32) then
      tab_x1 = (tb%tabs(t)%offset - sec_width(0)) + (-margin)
   else
      tab_x1 = (tb%tabs(t)%offset - sec_width(0)) + 0.0_c_float
   endif
   if (t < tb%n_tabs - sec_count(2)) then
      tab_x2 = ((tb%tabs(t)%offset - sec_width(0)) + tb%tabs(t)%width) + margin
   else
      tab_x2 = ((tb%tabs(t)%offset - sec_width(0)) + tb%tabs(t)%width) + 1.0_c_float
   endif
   tb%scrolling_target_dist_to_visibility = 0.0_c_float
   if (tb%scrolling_target > tab_x1 .or. (tab_x2 - tab_x1 >= sw)) then
      tb%scrolling_target_dist_to_visibility = max(tb%scrolling_anim - tab_x2, 0.0_c_float)
      tb%scrolling_target = tab_x1
   elseif (tb%scrolling_target < tab_x2 - sw) then
      tb%scrolling_target_dist_to_visibility = max((tab_x1 - sw) - tb%scrolling_anim, 0.0_c_float)
      tb%scrolling_target = tab_x2 - sw
   endif
   endassociate
   endsubroutine tab_bar_scroll_to_tab

   function tab_bar_scrolling_buttons(ctx, b) result(tab_to_scroll_to)
   !< `TabBarScrollingButtons(tab_bar)`: the arrows `##<` and `##>` at the bar's right end (repeating, every 0.2 s after
   !< 0.25 s, out of the navigation), the bar's right edge moved left of them; an arrow selects the previous or next tab
   !< (crossing tab buttons), the one to scroll to (0: none).
   type(ui_context), intent(inout) :: ctx              !< Context.
   integer(int32),   intent(in)    :: b                !< Bar.
   integer(int32)                  :: tab_to_scroll_to !< Tab (0: none).
   real(c_float)                   :: arrow_button_size(2), scrolling_buttons_width, backup_cursor_pos(2), x !< Layout.
   real(c_float)                   :: arrow_col(4), backup_repeat_delay, backup_repeat_rate !< Kept.
   integer(int32)                  :: w, select_dir, t, selected_order, target_order, k !< ...

   w = ctx%current_window
   arrow_button_size = [ctx%font_size - 2.0_c_float, ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float]
   scrolling_buttons_width = arrow_button_size(1) * 2.0_c_float
   backup_cursor_pos = ctx%windows(w)%cursor_pos
   select_dir = 0_int32
   arrow_col = ctx%style%colors(:, ImGuiCol_Text)
   arrow_col(4) = arrow_col(4) * 0.5_c_float
   call ui_push_style_color(ctx, ImGuiCol_Text, arrow_col)
   call ui_push_style_color(ctx, ImGuiCol_Button, [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float])
   call ui_push_item_flag(ctx, ior(ImGuiItemFlags_ButtonRepeat, ImGuiItemFlags_NoNav), .true.)
   backup_repeat_delay = ctx%io%key_repeat_delay
   backup_repeat_rate = ctx%io%key_repeat_rate
   ctx%io%key_repeat_delay = 0.250_c_float
   ctx%io%key_repeat_rate = 0.200_c_float
   x = max(ctx%tab_bars(b)%bar_rect(1), ctx%tab_bars(b)%bar_rect(3) - scrolling_buttons_width)
   ctx%windows(w)%cursor_pos = [x, ctx%tab_bars(b)%bar_rect(2)]
   if (ui_arrow_button(ctx, '##<', ImGuiDir_Left, arrow_button_size(1), arrow_button_size(2), &
                       ImGuiButtonFlags_PressedOnClick)) select_dir = -1_int32
   ctx%windows(w)%cursor_pos = [x + arrow_button_size(1), ctx%tab_bars(b)%bar_rect(2)]
   if (ui_arrow_button(ctx, '##>', ImGuiDir_Right, arrow_button_size(1), arrow_button_size(2), &
                       ImGuiButtonFlags_PressedOnClick)) select_dir = 1_int32
   call ui_pop_item_flag(ctx)
   call ui_pop_style_color(ctx, 2_int32)
   ctx%io%key_repeat_rate = backup_repeat_rate
   ctx%io%key_repeat_delay = backup_repeat_delay

   tab_to_scroll_to = 0_int32
   associate(tb => ctx%tab_bars(b))
   if (select_dir /= 0_int32) then
      t = ui_tab_bar_find_tab_by_id(tb, tb%selected_tab_id)
      if (t > 0_int32) then
         selected_order = t - 1_int32
         target_order = selected_order + select_dir
         do while (tab_to_scroll_to == 0_int32)
            if (target_order >= 0_int32 .and. target_order < tb%n_tabs) then
               k = target_order + 1_int32
            else
               k = selected_order + 1_int32
            endif
            tab_to_scroll_to = k
            if (iand(tb%tabs(k)%flags, UI_TAB_ITEM_FLAGS_BUTTON) /= 0_int32) then
               target_order = target_order + select_dir
               selected_order = selected_order + select_dir
               if (.not. (target_order < 0_int32 .or. target_order >= tb%n_tabs)) tab_to_scroll_to = 0_int32
            endif
         enddo
      endif
   endif
   ctx%windows(w)%cursor_pos = backup_cursor_pos
   tb%bar_rect(3) = tb%bar_rect(3) - (scrolling_buttons_width + 1.0_c_float)
   endassociate
   endfunction tab_bar_scrolling_buttons

   function tab_bar_tab_list_popup_button(ctx, b) result(tab_to_select)
   !< `TabBarTabListPopupButton(tab_bar)`: the combo `##v` at the bar's left end (no preview, as tall as needed), the
   !< bar's left edge moved right of it; its popup lists the tabs (not the buttons) as selectables, the selected one
   !< highlighted; the tab picked (0: none).
   type(ui_context), intent(inout) :: ctx           !< Context.
   integer(int32),   intent(in)    :: b             !< Bar.
   integer(int32)                  :: tab_to_select !< Tab (0: none).
   real(c_float)                   :: tab_list_popup_button_width, backup_cursor_pos(2), arrow_col(4) !< Layout, colour.
   integer(int32)                  :: w, t, nlen    !< Window, tab, name's length.
   logical                         :: open, sel     !< Popup open, selected.
   character(len=NAME_BUF)         :: nbuf          !< A tab's name (copied: not passed as a part of the context).

   w = ctx%current_window
   tab_list_popup_button_width = ctx%font_size + ctx%style%frame_padding(2)
   backup_cursor_pos = ctx%windows(w)%cursor_pos
   ctx%windows(w)%cursor_pos = [ctx%tab_bars(b)%bar_rect(1) - ctx%style%frame_padding(2), ctx%tab_bars(b)%bar_rect(2)]
   ctx%tab_bars(b)%bar_rect(1) = ctx%tab_bars(b)%bar_rect(1) + tab_list_popup_button_width
   arrow_col = ctx%style%colors(:, ImGuiCol_Text)
   arrow_col(4) = arrow_col(4) * 0.5_c_float
   call ui_push_style_color(ctx, ImGuiCol_Text, arrow_col)
   call ui_push_style_color(ctx, ImGuiCol_Button, [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float])
   open = ui_begin_combo(ctx, '##v', flags=ior(ImGuiComboFlags_NoPreview, ImGuiComboFlags_HeightLargest))
   call ui_pop_style_color(ctx, 2_int32)
   tab_to_select = 0_int32
   if (open) then
      do t = 1_int32, ctx%tab_bars(b)%n_tabs
         if (iand(ctx%tab_bars(b)%tabs(t)%flags, UI_TAB_ITEM_FLAGS_BUTTON) /= 0_int32) cycle
         sel = ctx%tab_bars(b)%selected_tab_id == ctx%tab_bars(b)%tabs(t)%id
         call copy_tab_name(ctx, b, t, nbuf, nlen)
         if (ui_selectable(ctx, nbuf(1:nlen), sel)) tab_to_select = t
      enddo
      call ui_end_combo(ctx)
   endif
   ctx%windows(w)%cursor_pos = backup_cursor_pos
   endfunction tab_bar_tab_list_popup_button

   ! the tab's size and draw

   function ui_tab_item_calc_size(ctx, label, has_close_button_or_unsaved_marker) result(sz)
   !< `TabItemCalcSize(label, has_close_button_or_unsaved_marker)`: the label (to `##`) and its padding, room for the
   !< close button or the unsaved marker, at most 20 font sizes wide; a frame high.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: label  !< Label.
   logical,          intent(in)    :: has_close_button_or_unsaved_marker !< Room for the button or the marker.
   real(c_float)                   :: sz(2)  !< Size [pixels].
   real(c_float)                   :: ls(2)  !< Label's size.

   ls = ui_calc_text_size(ctx, label, .true.)
   sz = [ls(1) + ctx%style%frame_padding(1), ls(2) + ctx%style%frame_padding(2) * 2.0_c_float]
   if (has_close_button_or_unsaved_marker) then
      sz(1) = sz(1) + (ctx%style%frame_padding(1) + (ctx%style%item_inner_spacing(1) + ctx%font_size))
   else
      sz(1) = sz(1) + (ctx%style%frame_padding(1) + 1.0_c_float)
   endif
   sz(1) = min(sz(1), ctx%font_size * 20.0_c_float)
   endfunction ui_tab_item_calc_size

   subroutine ui_tab_item_background(ctx, bb, flags, col)
   !< `TabItemBackground(draw_list, bb, flags, col)` into the current window's list: the tab's shape (a pixel off its
   !< top, the bar's border off its bottom, its top corners rounded), its border when `style.TabBorderSize` > 0.
   type(ui_context),   intent(inout) :: ctx   !< Context.
   real(c_float),      intent(in)    :: bb(4) !< Tab's rect [pixels].
   integer(int32),     intent(in)    :: flags !< `ImGuiTabItemFlags`.
   integer(c_int32_t), intent(in)    :: col   !< Colour.
   real(c_float)                     :: width, rounding, y1, y2 !< Geometry.
   integer(int32)                    :: lw    !< Window drawn into.

   lw = ctx%windows(ctx%current_window)%dl_window
   width = bb(3) - bb(1)
   if (iand(flags, UI_TAB_ITEM_FLAGS_BUTTON) /= 0_int32) then
      rounding = max(0.0_c_float, min(ctx%style%frame_rounding, width * 0.5_c_float - 1.0_c_float))
   else
      rounding = max(0.0_c_float, min(ctx%style%tab_rounding, width * 0.5_c_float - 1.0_c_float))
   endif
   y1 = bb(2) + 1.0_c_float
   y2 = bb(4) - ctx%style%tab_bar_border_size
   call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), y1, bb(3), y2, col, rounding, ImDrawFlags_RoundTop)
   if (ctx%style%tab_border_size > 0.0_c_float) then
      call ui_dl_path_line_to(ctx%windows(lw)%draw_list, bb(1), y2)
      call ui_dl_path_arc_to_fast(ctx%windows(lw)%draw_list, bb(1) + rounding, y1 + rounding, rounding, 6_int32, 9_int32)
      call ui_dl_path_arc_to_fast(ctx%windows(lw)%draw_list, bb(3) - rounding, y1 + rounding, rounding, 9_int32, 12_int32)
      call ui_dl_path_line_to(ctx%windows(lw)%draw_list, bb(3), y2)
      call ui_dl_path_stroke(ctx%windows(lw)%draw_list, ui_color_u32(ctx, ImGuiCol_Border), ctx%style%tab_border_size, &
                             ImDrawFlags_StrokeCenterBiased)
   endif
   endsubroutine ui_tab_item_background

   subroutine ui_tab_item_label_and_close_button(ctx, bb, flags, frame_padding, label, tab_id, close_button_id, &
                                                 is_contents_visible, out_just_closed, out_text_clipped)
   !< `TabItemLabelAndCloseButton(...)`: the label clipped with an ellipsis, the unsaved marker (a bullet in the close
   !< button's place, unless the button shows on hover), the close button (always on the visible tab, on hover on the
   !< others, by the style's minimum widths), the middle click closing a hovered tab.
   type(ui_context), intent(inout) :: ctx                 !< Context.
   real(c_float),    intent(in)    :: bb(4)               !< Tab's rect [pixels].
   integer(int32),   intent(in)    :: flags               !< `ImGuiTabItemFlags`.
   real(c_float),    intent(in)    :: frame_padding(2)    !< The bar's frame padding.
   character(len=*), intent(in)    :: label               !< Label.
   integer(int32),   intent(in)    :: tab_id              !< Tab ID.
   integer(int32),   intent(in)    :: close_button_id     !< Close button's ID (0: none).
   logical,          intent(in)    :: is_contents_visible !< The tab's contents are visible.
   logical,          intent(out)   :: out_just_closed     !< Closed this frame.
   logical,          intent(out)   :: out_text_clipped    !< The label does not fit (the close button ignored).
   real(c_float)   :: label_size(2), tcb(4), button_sz, button_pos(2), ellipsis_max_x !< Geometry.
   real(c_float)   :: bk_rect(4), bk_nav(4), bk_display(4), bk_clip(4) !< The last item's rects kept.
   integer(int32)  :: n, bk_id, bk_flags, bk_status, bk_shortcut !< Label shown, the last item's data kept.
   logical         :: close_button_pressed, close_button_visible, is_hovered, unsaved_marker_visible !< States.
   logical         :: visible_without_hover !< The marker or the button shown without hovering.
   real(c_float)   :: min_w   !< The style's minimum width for the close button.

   n = ui_find_rendered_text_end(label)
   label_size = ui_calc_text_size(ctx, label(1:n), .false.)
   out_just_closed = .false.
   out_text_clipped = .false.
   if ((bb(3) - bb(1)) <= 1.0_c_float) return
   tcb = [bb(1) + frame_padding(1), bb(2) + frame_padding(2), bb(3) - frame_padding(1), bb(4)]
   out_text_clipped = (tcb(1) + label_size(1)) > tcb(3)
   button_sz = ctx%font_size
   button_pos = [max(bb(1), (bb(3) - frame_padding(1)) - button_sz), bb(2) + frame_padding(2)]
   close_button_pressed = .false.
   close_button_visible = .false.
   is_hovered = ctx%hovered_id == tab_id .or. ctx%hovered_id == close_button_id .or. ctx%active_id == tab_id .or. &
                ctx%active_id == close_button_id
   if (is_contents_visible) then
      min_w = ctx%style%tab_close_button_min_width_selected
   else
      min_w = ctx%style%tab_close_button_min_width_unselected
   endif
   if (close_button_id /= 0_int32) then
      if (min_w < 0.0_c_float) then
         close_button_visible = .true.
      else
         close_button_visible = is_hovered .and. (bb(3) - bb(1)) >= max(button_sz, min_w)
      endif
   endif
   unsaved_marker_visible = iand(flags, ImGuiTabItemFlags_UnsavedDocument) /= 0_int32 .and. &
                            (button_pos(1) + button_sz <= bb(3)) .and. (.not. close_button_visible .or. .not. is_hovered)
   if (unsaved_marker_visible) then
      call ui_render_bullet(ctx, button_pos(1) + button_sz * 0.5_c_float, button_pos(2) + button_sz * 0.5_c_float, &
                            ui_color_u32(ctx, ImGuiCol_UnsavedMarker))
   elseif (close_button_visible) then
      bk_id = ctx%last_item_id
      bk_flags = ctx%last_item_flags
      bk_status = ctx%last_item_status
      bk_rect = ctx%last_item_rect
      bk_nav = ctx%last_item_nav_rect
      bk_display = ctx%last_item_display_rect
      bk_clip = ctx%last_item_clip_rect
      bk_shortcut = ctx%last_item_shortcut
      if (ui_close_button(ctx, close_button_id, button_pos(1), button_pos(2))) close_button_pressed = .true.
      ctx%last_item_id = bk_id
      ctx%last_item_flags = bk_flags
      ctx%last_item_status = bk_status
      ctx%last_item_rect = bk_rect
      ctx%last_item_nav_rect = bk_nav
      ctx%last_item_display_rect = bk_display
      ctx%last_item_clip_rect = bk_clip
      ctx%last_item_shortcut = bk_shortcut
      if (is_hovered .and. iand(flags, ImGuiTabItemFlags_NoCloseWithMiddleMouseButton) == 0_int32) then
         if (ui_is_mouse_clicked(ctx, 2_int32)) close_button_pressed = .true.
      endif
   endif
   ellipsis_max_x = tcb(3)
   if (close_button_visible .or. unsaved_marker_visible) then
      visible_without_hover = unsaved_marker_visible .or. min_w < 0.0_c_float
      if (visible_without_hover) then
         tcb(3) = tcb(3) - button_sz * 0.90_c_float
         ellipsis_max_x = ellipsis_max_x - button_sz * 0.90_c_float
      else
         tcb(3) = tcb(3) - button_sz * 1.00_c_float
      endif
   endif
   call ui_render_text_ellipsis(ctx, tcb(1:2), tcb(3:4), ellipsis_max_x, label(1:n), label_size)
   out_just_closed = close_button_pressed
   endsubroutine ui_tab_item_label_and_close_button
endmodule figure_ui_tabbar
