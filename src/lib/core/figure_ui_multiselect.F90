!< figure_ui_multiselect, the core's multi-selection: the scopes' Begin and End, the box-selection, the requests applied.
module figure_ui_multiselect
!< figure_ui_multiselect, the core's multi-selection: the scopes' Begin and End, the box-selection, the requests applied.
!<
!< szaghi/figure#15 P21, Implementation B of the core: Dear ImGui 1.93's imgui_widgets.cpp sections "Widgets: Box-Select
!< support", "Widgets: Multi-Select support" and "Widgets: Multi-Select helpers" (`ImGuiSelectionExternalStorage`),
!< with FIGURE's glue of `native/figure_select.cpp` (`fig_multi_select_begin`, `fig_multi_select_end`,
!< `fig_multi_select_item`, `fig_clipper_include`: the selection kept as one flag per item, owned by the program):
!<
!< - `ui_begin_multi_select` (`BeginMultiSelect(flags, selection_size, items_count)`): a scope of items selected as in
!<   a file manager, its focus scope (the ID stack's top) pushed, the scope's state found or created by that ID, the
!<   modifiers latched, the requests at the start (a clear when the navigation moves into or out of the scope, a clear
!<   by Escape with `ClearOnEscape`, a select-all by Ctrl+A unless `SingleSelect` or `NoSelectAll`, a clear by a
!<   box-selection started from the void), the box-selection's frame (`BeginBoxSelect`); in a table its layout locked
!<   first, or its cell ended. The result is the scope's handle (`ctx%ms_temp(m)`, its `IO` the requests);
!< - `ui_end_multi_select` (`EndMultiSelect()`): the range source forgotten when it was not submitted (a clipper that
!<   skipped it), the box-selection drawn and scrolling its window near the scope's edges (`EndBoxSelect`), a click in
!<   the scope's void starting a box-selection (`BoxSelect1d`, `BoxSelect2d`) or clearing (`ClearOnClickVoid`), the
!<   table's row ended, the focus scope popped; the result is the same handle, its requests those of the items;
!< - `ui_selection_apply_requests` (`ImGuiSelectionExternalStorage::ApplyRequests` over a `logical(c_bool)` flag per
!<   item, as `fig_multi_select_begin` and `fig_multi_select_end` apply them: the ranges clamped to the items first);
!< - FIGURE's glue: `ui_fig_multi_select_begin`, `ui_fig_multi_select_end`, `ui_fig_multi_select_item` (one scope
!<   at a time, its items' indices from 0 given to `SetNextItemSelectionUserData`, `FIG_ERR_STATE` and
!<   `FIG_ERR_ARGUMENT` as the native layer's); `fig_clipper_include` is figure_ui_clipper's `ui_clipper_include_item`.
!<
!< The items' side (`SetNextItemSelectionUserData`, the header and footer of a selectable or a tree node) is
!< figure_ui_multiselect_item's; the box-selection's rows submitted by a clipper (its range padded by the item spacing,
!< the unclipped region of a scrolled box) are figure_ui_clipper's. The focus scopes and the route of the focused one
!< (`PushFocusScope`, `SetNavFocusScope`, `IsInNavFocusRoute`) are figure_ui_context's.
!<
!< The keyboard's paths (P23: the arrows moving the selection, Shift+arrows a range, Ctrl+arrows the focus alone, Space,
!< Ctrl+A, Escape, `ImGuiMultiSelectFlags_NavWrapX`) run with figure_ui_nav_update's moves (figure_test_ui_nav_select).
!<
!< Not modelled: `ImGuiSelectionBasicStorage`
!< (FIGURE keeps flags), a box-selection's unclipped columns of a table (`TableApplyExternalUnclipRect`, the box never
!< leaves a table's clip rect in FIGURE's use), the error recovery's `EndMultiSelect` (FIGURE's scope recovery calls it).
use, intrinsic :: iso_c_binding, only : c_bool, c_float, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiKey_Escape, ImGuiKey_A, ImGuiCol_SeparatorHovered,  &
                                ImGuiCol_NavCursor, ImGuiHoveredFlags_ChildWindows,                                  &
                                ImGuiMultiSelectFlags_SingleSelect, ImGuiMultiSelectFlags_NoSelectAll,              &
                                ImGuiMultiSelectFlags_NoRangeSelect, ImGuiMultiSelectFlags_NoAutoSelect,            &
                                ImGuiMultiSelectFlags_NoAutoClear, ImGuiMultiSelectFlags_BoxSelect1d,               &
                                ImGuiMultiSelectFlags_BoxSelect2d, ImGuiMultiSelectFlags_BoxSelectNoScroll,         &
                                ImGuiMultiSelectFlags_ClearOnEscape, ImGuiMultiSelectFlags_ClearOnClickVoid,        &
                                ImGuiMultiSelectFlags_ScopeWindow, ImGuiMultiSelectFlags_ScopeRect, &
                                ImGuiMultiSelectFlags_NavWrapX
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect, ui_dl_add_rect_filled
use figure_ui_idstack, only : ids_top
use figure_ui_keys, only : ui_shortcut
use figure_ui_layout, only : ui_set_scroll_x, ui_set_scroll_y
use figure_ui_multiselect_data
use figure_ui_multiselect_item, only : ui_ms_add_set_all, ui_box_select_pre_start_drag, ui_get_box_select_active, &
                                       ui_set_next_item_selection_user_data
use figure_ui_render, only : ui_color_u32
use figure_ui_table, only : ui_table_update_layout
use figure_ui_table_core, only : ui_table_end_cell, ui_table_end_row

implicit none
private
public :: ui_begin_multi_select, ui_end_multi_select, ui_selection_apply_requests
public :: ui_fig_multi_select_begin, ui_fig_multi_select_end, ui_fig_multi_select_item
public :: ui_box_select_deactivate_drag, ui_find_front_most_visible_child_window

integer(int32), parameter :: FIG_OK = 0_int32           !< FIGURE's status: success (figure_base's FIG_OK).
integer(int32), parameter :: FIG_ERR_STATE = 1_int32    !< FIGURE's status: a call out of place (FIG_ERR_STATE).
integer(int32), parameter :: FIG_ERR_ARGUMENT = 2_int32 !< FIGURE's status: a bad argument (FIG_ERR_ARGUMENT).
integer(int32), parameter :: BOX_FLAGS = int(ior(ImGuiMultiSelectFlags_BoxSelect1d, ImGuiMultiSelectFlags_BoxSelect2d), &
                                             int32) !< Either box-selection.

contains
   ! box-selection

   subroutine box_select_activate_drag(ctx, w)
   !< `BoxSelectActivateDrag(bs, window)`: the box-selection active, its ID the active one (owning all the keys); a box
   !< started from the void without Ctrl or Shift clears the selection.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.

   ctx%box_select%is_active = .true.
   ctx%box_select%window = w
   ctx%box_select%is_starting = .false.
   call ui_set_active_id(ctx, ctx%box_select%id, w)
   ctx%active_id_using_all_keys = .true.
   if (ctx%box_select%is_started_from_void .and. &
       iand(ctx%box_select%key_mods, ior(ImGuiMod_Ctrl, ImGuiMod_Shift)) == 0_int32) ctx%box_select%request_clear = .true.
   endsubroutine box_select_activate_drag

   subroutine ui_box_select_deactivate_drag(ctx)
   !< `BoxSelectDeactivateDrag(bs)`: the box-selection over, its active ID cleared.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%box_select%is_active = .false.
   ctx%box_select%is_starting = .false.
   if (ctx%active_id == ctx%box_select%id) call ui_clear_active_id(ctx)
   ctx%box_select%id = 0_int32
   endsubroutine ui_box_select_deactivate_drag

   subroutine box_select_scroll_with_mouse_drag(ctx, w, inner_r)
   !< `BoxSelectScrollWithMouseDrag(bs, window, inner_r)`: the window scrolled towards the mouse outside `inner_r`, one
   !< to four times faster with the distance, in whole pixels accumulated over the frames.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: w          !< Window.
   real(c_float),    intent(in)    :: inner_r(4) !< Rect the mouse scrolls outside of.
   real(c_float)                   :: mp, dist   !< Mouse position, distance.
   real(c_float)                   :: cur        !< Scroll.
   real(c_float)                   :: speed      !< Speed multiplier.
   real(c_float)                   :: step, step_i !< Step, whole step.
   real(c_float)                   :: sgn        !< Sign of the distance.
   integer(int32)                  :: n          !< Axis.

   do n = 1_int32, 2_int32
      mp = ctx%io%mouse_pos(n)
      if (mp > inner_r(n + 2_int32)) then
         dist = mp - inner_r(n + 2_int32)
      elseif (mp < inner_r(n)) then
         dist = mp - inner_r(n)
      else
         dist = 0.0_c_float
      endif
      cur = ctx%windows(w)%scroll(n)
      if (dist == 0.0_c_float .or. (dist < 0.0_c_float .and. cur < 0.0_c_float) .or. &
          (dist > 0.0_c_float .and. cur >= ctx%windows(w)%scroll_max(n))) cycle
      speed = im_saturate((abs(dist) - ctx%font_size) / (ctx%font_size * 5.0_c_float - ctx%font_size)) * &
              (4.0_c_float - 1.0_c_float) + 1.0_c_float
      sgn = 0.0_c_float
      if (dist < 0.0_c_float) sgn = -1.0_c_float
      if (dist > 0.0_c_float) sgn = 1.0_c_float
      step = ctx%font_size * 35.0_c_float * speed * sgn * ctx%io%delta_time
      ctx%box_select%scroll_accum(n) = ctx%box_select%scroll_accum(n) + step
      step_i = im_floor(ctx%box_select%scroll_accum(n))
      if (step_i == 0.0_c_float) cycle
      if (n == 1_int32) then
         call ui_set_scroll_x(ctx, cur + step_i)
      else
         call ui_set_scroll_y(ctx, cur + step_i)
      endif
      ctx%box_select%scroll_accum(n) = ctx%box_select%scroll_accum(n) - step_i
   enddo
   endsubroutine box_select_scroll_with_mouse_drag

   function begin_box_select(ctx, scope_rect, w, box_select_id, ms_flags) result(active)
   !< `BeginBoxSelect(scope_rect, window, box_select_id, ms_flags)`: the box-selection of the scope started by a drag
   !< past the threshold or ended by the release; when active, its rectangles of the last and this frame (from the
   !< positions kept in the contents' space, the end clamped to the scope) and the region they differ in, which the
   !< clipper submits unclipped when it leaves the window's clip rect.
   type(ui_context), intent(inout) :: ctx           !< Context.
   real(c_float),    intent(in)    :: scope_rect(4) !< Scope's rect.
   integer(int32),   intent(in)    :: w             !< Window.
   integer(int32),   intent(in)    :: box_select_id !< Box-selection's ID.
   integer(int32),   intent(in)    :: ms_flags      !< ImGuiMultiSelectFlags.
   logical                         :: active        !< Active this frame.
   real(c_float)                   :: s(2), pe(2), ce(2) !< Start, previous and current ends [pixels].
   real(c_float)                   :: dmin(2), dmax(2)   !< A side's difference.
   real(c_float)                   :: inter(4)      !< Union of the rectangles.
   integer(int32)                  :: side          !< Side.

   active = .false.
   call ui_keep_alive_id(ctx, box_select_id)
   if (ctx%box_select%id /= box_select_id) return
   ctx%box_select%unclip_mode = .false.
   ctx%box_select%request_clear = .false.
   if (ctx%box_select%is_starting .and. ui_is_mouse_drag_past_threshold(ctx, 0_int32, -1.0_c_float)) then
      call box_select_activate_drag(ctx, w)
   elseif ((ctx%box_select%is_starting .or. ctx%box_select%is_active) .and. .not. ctx%io%mouse_down(0)) then
      call ui_box_select_deactivate_drag(ctx)
   endif
   if (.not. ctx%box_select%is_active) return
   associate(bs => ctx%box_select)
   s = bs%start_pos_rel + ctx%windows(w)%cursor_start_pos
   pe = bs%end_pos_rel + ctx%windows(w)%cursor_start_pos
   ce = ctx%io%mouse_pos
   if (iand(ms_flags, ImGuiMultiSelectFlags_ScopeWindow) /= 0_int32) then
      ce(1) = clampf(ce(1), scope_rect(1), scope_rect(3))
      ce(2) = clampf(ce(2), scope_rect(2), scope_rect(4))
   endif
   bs%rect_prev = [min(s(1), pe(1)), min(s(2), pe(2)), max(s(1), pe(1)), max(s(2), pe(2))]
   bs%rect_curr = [min(s(1), ce(1)), min(s(2), ce(2)), max(s(1), ce(1)), max(s(2), ce(2))]
   if (iand(ms_flags, BOX_FLAGS) /= 0_int32) then
      bs%unclip_rects(:, 1) = [FLT_MAX, FLT_MAX, -FLT_MAX, -FLT_MAX]
      bs%unclip_rects(:, 2) = [FLT_MAX, FLT_MAX, -FLT_MAX, -FLT_MAX]
      do side = 0_int32, 1_int32
         if (side == 0_int32) then
            dmin = [min(bs%rect_curr(1), bs%rect_prev(1)), min(bs%rect_curr(2), bs%rect_prev(2))]
            dmax = [max(bs%rect_curr(1), bs%rect_prev(1)), max(bs%rect_curr(2), bs%rect_prev(2))]
         else
            dmin = [min(bs%rect_curr(3), bs%rect_prev(3)), min(bs%rect_curr(4), bs%rect_prev(4))]
            dmax = [max(bs%rect_curr(3), bs%rect_prev(3)), max(bs%rect_curr(4), bs%rect_prev(4))]
         endif
         if (dmin(1) /= dmax(1)) then
            call add_x(bs%unclip_rects(:, 1), dmin(1))
            call add_x(bs%unclip_rects(:, 1), dmax(1))
         endif
         if (dmin(2) /= dmax(2)) then
            call add_y(bs%unclip_rects(:, 2), dmin(2))
            call add_y(bs%unclip_rects(:, 2), dmax(2))
         endif
      enddo
      inter = bs%rect_prev
      call add_rect(inter, bs%rect_curr)
      if (iand(ms_flags, ImGuiMultiSelectFlags_BoxSelect2d) /= 0_int32) then
         if (bs%rect_prev(1) /= bs%rect_curr(1) .or. bs%rect_prev(3) /= bs%rect_curr(3)) then
            call add_y(bs%unclip_rects(:, 1), inter(2))
            call add_y(bs%unclip_rects(:, 1), inter(4))
         endif
      endif
      if (bs%rect_prev(2) /= bs%rect_curr(2) .or. bs%rect_prev(4) /= bs%rect_curr(4)) then
         call add_x(bs%unclip_rects(:, 2), inter(1))
         call add_x(bs%unclip_rects(:, 2), inter(3))
      endif
      bs%unclip_rect = bs%unclip_rects(:, 1)
      call add_rect(bs%unclip_rect, bs%unclip_rects(:, 2))
      if (.not. (bs%unclip_rect(1) > bs%unclip_rect(3) .or. bs%unclip_rect(2) > bs%unclip_rect(4))) then
         if (.not. rect_contains(ctx%windows(w)%clip_rect, bs%unclip_rect(1), bs%unclip_rect(2)) .or. &
             .not. rect_contains(ctx%windows(w)%clip_rect, bs%unclip_rect(3), bs%unclip_rect(4))) bs%unclip_mode = .true.
      endif
   endif
   endassociate
   active = .true.
   endfunction begin_box_select

   subroutine end_box_select(ctx, scope_rect, ms_flags)
   !< `EndBoxSelect(scope_rect, ms_flags)`: the end kept in the contents' space (clamped to the scope), the rectangle
   !< drawn in the front-most child (filled with `SeparatorHovered` at 30 %, outlined with `NavCursor`), the window
   !< scrolled when the mouse is within a font size of the scope's edges (`ScopeWindow`, not `BoxSelectNoScroll`).
   type(ui_context), intent(inout) :: ctx           !< Context.
   real(c_float),    intent(in)    :: scope_rect(4) !< Scope's rect.
   integer(int32),   intent(in)    :: ms_flags      !< ImGuiMultiSelectFlags.
   real(c_float)                   :: r(4)          !< Rectangle drawn.
   real(c_float)                   :: sr(4)         !< Scrolling's inner rect.
   real(c_float)                   :: p(2)          !< Mouse clamped.
   integer(int32)                  :: w             !< Window.
   integer(int32)                  :: dw            !< Window drawn into.

   w = ctx%current_window
   ctx%box_select%unclip_mode = .false.
   p = [clampf(ctx%io%mouse_pos(1), scope_rect(1), scope_rect(3)), clampf(ctx%io%mouse_pos(2), scope_rect(2), scope_rect(4))]
   ctx%box_select%end_pos_rel = p - ctx%windows(w)%cursor_start_pos
   r = ctx%box_select%rect_curr
   r(1:2) = max(r(1:2), scope_rect(1:2))
   r(3:4) = min(r(3:4), scope_rect(3:4))
   dw = ui_find_front_most_visible_child_window(ctx, w)
   call ui_dl_add_rect_filled(ctx%windows(dw)%draw_list, r(1), r(2), r(3), r(4), &
                              ui_color_u32(ctx, ImGuiCol_SeparatorHovered, 0.30_c_float), 0.0_c_float, 0)
   call ui_dl_add_rect(ctx%windows(dw)%draw_list, r(1), r(2), r(3), r(4), ui_color_u32(ctx, ImGuiCol_NavCursor), &
                       0.0_c_float, 1.0_c_float, 0)
   call ui_atlas_sync(ctx)
   if (iand(ms_flags, ImGuiMultiSelectFlags_ScopeWindow) /= 0_int32 .and. &
       iand(ms_flags, ImGuiMultiSelectFlags_BoxSelectNoScroll) == 0_int32) then
      sr = [scope_rect(1) + ctx%font_size, scope_rect(2) + ctx%font_size, scope_rect(3) - ctx%font_size, &
            scope_rect(4) - ctx%font_size]
      if (.not. rect_contains(sr, ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) &
         call box_select_scroll_with_mouse_drag(ctx, w, sr)
   endif
   endsubroutine end_box_select

   recursive function ui_find_front_most_visible_child_window(ctx, w) result(f)
   !< `FindFrontMostVisibleChildWindow(window)`: the last child begun this frame and shown, recursively.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   integer(int32)               :: f   !< Front-most visible child (or `w`).
   integer(int32)               :: n   !< Child.
   integer(int32)               :: c   !< Its window.

   f = w
   do n = ctx%windows(w)%n_child_windows, 1_int32, -1_int32
      c = ctx%windows(w)%child_windows(n)
      if (ctx%windows(c)%active .and. .not. ctx%windows(c)%hidden) then
         f = ui_find_front_most_visible_child_window(ctx, c)
         return
      endif
   enddo
   endfunction ui_find_front_most_visible_child_window

   ! multi-selection

   pure function calc_scope_rect(ctx, m, w) result(r)
   !< `CalcScopeRect(ms, window)`: `ScopeRect`'s from its start to the cursor's largest position, else the window's
   !< inner clip rect less its inner decorations (a table's frozen rows and columns).
   type(ui_context), intent(in) :: ctx  !< Context.
   integer(int32),   intent(in) :: m    !< Scope.
   integer(int32),   intent(in) :: w    !< Window.
   real(c_float)                :: r(4) !< Scope's rect.

   if (iand(ctx%ms_temp(m)%flags, ImGuiMultiSelectFlags_ScopeRect) /= 0_int32) then
      r(1:2) = ctx%ms_temp(m)%scope_rect_min
      r(3:4) = max(ctx%windows(w)%cursor_max_pos, ctx%ms_temp(m)%scope_rect_min)
   else
      r = ctx%windows(w)%inner_clip_rect
      r(1) = min(r(1) + ctx%windows(w)%deco_inner_x1, r(3))
      r(2) = min(r(2) + ctx%windows(w)%deco_inner_y1, r(4))
   endif
   endfunction calc_scope_rect

   function ms_storage(ctx, id) result(st)
   !< `MultiSelectStorage.GetOrAddByKey(id)`: the scope's persistent state, created at its first Begin.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Scope's ID.
   integer(int32)                  :: st  !< State.
   type(ui_ms_state), allocatable  :: t(:) !< Grown states.

   do st = 1_int32, ctx%n_ms_states
      if (ctx%ms_states(st)%id == id) return
   enddo
   if (.not. allocated(ctx%ms_states)) allocate(ctx%ms_states(4))
   if (ctx%n_ms_states >= size(ctx%ms_states, kind=int32)) then
      allocate(t(2_int32 * size(ctx%ms_states, kind=int32)))
      t(1:ctx%n_ms_states) = ctx%ms_states(1:ctx%n_ms_states)
      call move_alloc(t, ctx%ms_states)
   endif
   ctx%n_ms_states = ctx%n_ms_states + 1_int32
   st = ctx%n_ms_states
   ctx%ms_states(st) = ui_ms_state()
   endfunction ms_storage

   function ui_begin_multi_select(ctx, flags_in, selection_size, items_count) result(m)
   !< `BeginMultiSelect(flags, selection_size, items_count)`: a multi-selection scope opened in the current window;
   !< the result is its handle (`ctx%ms_temp(m)`, its requests to apply now: the `IO` Begin returns).
   type(ui_context), intent(inout) :: ctx            !< Context.
   integer(int32),   intent(in)    :: flags_in       !< ImGuiMultiSelectFlags.
   integer(int32),   intent(in)    :: selection_size !< Items selected (-1: unknown).
   integer(int32),   intent(in)    :: items_count    !< Items (-1: unknown).
   integer(int32)                  :: m              !< Scope.
   type(ui_ms_temp), allocatable   :: grown(:)       !< Grown scopes.
   integer(int32)                  :: w              !< Window.
   integer(int32)                  :: t              !< Table.
   integer(int32)                  :: id             !< Scope's ID.
   integer(int32)                  :: st             !< Its state.
   integer(int32)                  :: flags          !< Flags.
   integer(int32)                  :: k              !< Counter.
   logical                         :: req_clear      !< Clear.
   logical                         :: req_all        !< Select all.
   logical                         :: hit            !< A shortcut pressed.

   w = ctx%current_window
   if (.not. allocated(ctx%ms_temp)) allocate(ctx%ms_temp(2))
   ctx%ms_stacked = ctx%ms_stacked + 1_int32
   if (ctx%ms_stacked > size(ctx%ms_temp, kind=int32)) then
      allocate(grown(2_int32 * size(ctx%ms_temp, kind=int32)))
      do k = 1_int32, size(ctx%ms_temp, kind=int32)
         grown(k) = ctx%ms_temp(k)
      enddo
      if (allocated(ctx%ms_temp)) deallocate(ctx%ms_temp) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(grown, ctx%ms_temp)
   endif
   m = ctx%ms_stacked
   flags = flags_in
   if (iand(flags, ior(ImGuiMultiSelectFlags_ScopeWindow, ImGuiMultiSelectFlags_ScopeRect)) == 0_int32) &
      flags = ior(flags, ImGuiMultiSelectFlags_ScopeWindow)
   if (iand(flags, ImGuiMultiSelectFlags_SingleSelect) /= 0_int32) flags = iand(flags, not(BOX_FLAGS))
   if (iand(flags, ImGuiMultiSelectFlags_BoxSelect2d) /= 0_int32) flags = iand(flags, not(ImGuiMultiSelectFlags_BoxSelect1d))
   t = ui_current_table(ctx)
   if (t > 0_int32) then ! the measures kept: the layout locked, or the cell ended
      if (.not. ctx%tables(t)%is_layout_locked) then
         call ui_table_update_layout(ctx, t)
      elseif (ctx%tables(t)%current_column /= -1_int32) then
         call ui_table_end_cell(ctx, t)
      endif
   endif
   id = ids_top(ctx%windows(w)%ids)
   call ms_temp_clear(ctx%ms_temp(m))
   associate(ms => ctx%ms_temp(m))
   ms%focus_scope_id = id
   ms%flags = flags
   ms%backup_cursor_max_pos = ctx%windows(w)%cursor_max_pos
   ms%scope_rect_min = ctx%windows(w)%cursor_pos
   if (iand(flags, ImGuiMultiSelectFlags_ScopeRect) /= 0_int32) ctx%windows(w)%cursor_max_pos = ms%scope_rect_min
   call ui_push_focus_scope(ctx, id)
   ms%is_focused = ui_is_in_nav_focus_route(ctx, ui_current_focus_scope(ctx))
   if (iand(flags, ImGuiMultiSelectFlags_ScopeWindow) /= 0_int32) &
      ctx%windows(w)%nav_layers_active_mask = ior(ctx%windows(w)%nav_layers_active_mask, 1_int32)
   if (ctx%nav_just_moved_to_id /= 0_int32) then
      ms%key_mods = 0_int32
      if (.not. ctx%nav_just_moved_to_is_tabbing) ms%key_mods = ctx%nav_just_moved_to_key_mods
   else
      ms%key_mods = ctx%io%key_mods
   endif
   if (iand(flags, ImGuiMultiSelectFlags_NoRangeSelect) /= 0_int32) ms%key_mods = iand(ms%key_mods, not(ImGuiMod_Shift))
   st = ms_storage(ctx, id)
   ctx%ms_states(st)%id = id
   ctx%ms_states(st)%last_frame_active = ctx%frame_count
   ctx%ms_states(st)%last_selection_size = selection_size
   ctx%ms_states(st)%window = w
   ms%storage = st
   ms%window = w
   ms%n_req = 0_int32
   ms%range_src_item = ctx%ms_states(st)%range_src_item
   ms%nav_id_item = ctx%ms_states(st)%nav_id_item
   ms%nav_id_selected = ctx%ms_states(st)%nav_id_selected == 1_int32
   ms%items_count = items_count
   ! a clear when the navigation moves into the scope (or out of it)
   req_clear = .false.
   req_all = .false.
   if (ctx%nav_just_moved_to_id /= 0_int32 .and. ctx%nav_just_moved_to_focus_scope_id == ms%focus_scope_id .and. &
       ctx%nav_just_moved_to_has_selection_data) then
      if (iand(ms%key_mods, ImGuiMod_Shift) /= 0_int32) ms%is_keyboard_set_range = .true.
      if (iand(ms%key_mods, ior(ImGuiMod_Ctrl, ImGuiMod_Shift)) == 0_int32 .and. &
          iand(flags, ior(ImGuiMultiSelectFlags_NoAutoClear, ImGuiMultiSelectFlags_NoAutoSelect)) == 0_int32) &
         req_clear = .true.
   elseif (ctx%nav_just_moved_from_focus_scope_id == ms%focus_scope_id) then
      if (iand(ms%key_mods, ior(ImGuiMod_Ctrl, ImGuiMod_Shift)) == 0_int32 .and. &
          iand(flags, ior(ImGuiMultiSelectFlags_NoAutoClear, ImGuiMultiSelectFlags_NoAutoSelect)) == 0_int32) &
         req_clear = .true.
   endif
   endassociate
   ! the box-selection's frame
   if (iand(flags, BOX_FLAGS) /= 0_int32) then
      ctx%ms_temp(m)%box_select_id = ui_window_get_id(ctx%windows(w), '##BoxSelect')
      if (begin_box_select(ctx, calc_scope_rect(ctx, m, w), w, ctx%ms_temp(m)%box_select_id, flags)) &
         req_clear = req_clear .or. ctx%box_select%request_clear
   endif
   ! the shortcuts of a focused scope (P23's keyboard: Escape, Ctrl+A)
   if (ctx%ms_temp(m)%is_focused) then
      if (iand(flags, ImGuiMultiSelectFlags_ClearOnEscape) /= 0_int32) then
         if (selection_size /= 0_int32 .or. ctx%box_select%is_active) then
            if (ctx%box_select%is_active) then
               hit = ui_shortcut(ctx, int(ImGuiKey_Escape, int32), 0_int32, ctx%box_select%id)
            else
               hit = ui_shortcut(ctx, int(ImGuiKey_Escape, int32), 0_int32, 0_int32)
            endif
            if (hit) then
               req_clear = .true.
               if (ctx%box_select%is_active) call ui_box_select_deactivate_drag(ctx)
            endif
         endif
      endif
      if (iand(flags, ImGuiMultiSelectFlags_SingleSelect) == 0_int32 .and. &
          iand(flags, ImGuiMultiSelectFlags_NoSelectAll) == 0_int32) then
         if (ui_shortcut(ctx, int(ior(ImGuiMod_Ctrl, ImGuiKey_A), int32))) req_all = .true.
      endif
   endif
   if (req_clear .or. req_all) then
      call ui_ms_add_set_all(ctx%ms_temp(m), req_all)
      if (.not. req_all) ctx%ms_states(st)%last_selection_size = 0_int32
   endif
   if (req_all) then
      ctx%ms_temp(m)%loop_request_set_all = 1_int32
   elseif (req_clear) then
      ctx%ms_temp(m)%loop_request_set_all = 0_int32
   else
      ctx%ms_temp(m)%loop_request_set_all = -1_int32
   endif
   ctx%ms_temp(m)%is_sole_or_unknown_selection_size = ctx%ms_states(st)%last_selection_size == 1_int32 .or. &
                                                      ctx%ms_states(st)%last_selection_size == -1_int32
   endfunction ui_begin_multi_select

   function ui_end_multi_select(ctx) result(m)
   !< `EndMultiSelect()`: the scope closed; the result is its handle (`ctx%ms_temp(m)`, its requests the items' to
   !< apply now: the `IO` End returns, valid until the next Begin).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: m      !< Scope.
   integer(int32)                  :: st     !< Its state.
   integer(int32)                  :: w      !< Window.
   integer(int32)                  :: t      !< Table.
   real(c_float)                   :: sr(4)  !< Scope's rect.
   logical                         :: hov    !< The scope hovered.

   m = ctx%ms_stacked
   st = ctx%ms_temp(m)%storage
   w = ctx%current_window
   sr = calc_scope_rect(ctx, m, w)
   associate(ms => ctx%ms_temp(m))
   if (ms%is_focused) then
      if (ms%range_src_reset .or. (.not. ms%range_src_passed_by .and. ms%range_src_item /= UI_SEL_INVALID)) &
         ctx%ms_states(st)%range_src_item = UI_SEL_INVALID ! not submitted: forgotten (the next range from NavId)
      if (.not. ms%nav_id_passed_by .and. ctx%ms_states(st)%nav_id_item /= UI_SEL_INVALID) then
         ctx%ms_states(st)%nav_id_item = UI_SEL_INVALID
         ctx%ms_states(st)%nav_id_selected = -1_int32
      endif
      if (iand(ms%flags, BOX_FLAGS) /= 0_int32 .and. ui_get_box_select_active(ctx, ms%box_select_id)) &
         call end_box_select(ctx, sr, ms%flags)
   endif
   if (.not. ms%is_end_io) ms%n_req = 0_int32
   ! a click in the scope's void: a box-selection may start, or the selection is cleared
   hov = rect_contains(ctx%windows(w)%inner_rect, ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))
   if (hov) hov = ui_is_window_hovered(ctx, ImGuiHoveredFlags_ChildWindows)
   if (hov .and. iand(ms%flags, ImGuiMultiSelectFlags_ScopeRect) /= 0_int32) &
      hov = rect_contains(sr, ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))
   if (hov .and. ctx%hovered_id == 0_int32 .and. ctx%active_id == 0_int32) then
      if (iand(ms%flags, BOX_FLAGS) /= 0_int32) then
         if (.not. ctx%box_select%is_active .and. .not. ctx%box_select%is_starting .and. &
             ctx%io%mouse_clicked_count(0) == 1_int32) then
            call ui_box_select_pre_start_drag(ctx, ms%box_select_id, UI_SEL_INVALID)
            call ui_focus_window(ctx, w, UI_FOCUS_UNLESS_BELOW_MODAL)
            call ui_set_hovered_id(ctx, ms%box_select_id)
            if (iand(ms%flags, ImGuiMultiSelectFlags_ScopeRect) /= 0_int32) then ! SetNavID(0, Main, scope, mouse)
               ctx%nav_id = 0_int32
               ctx%nav_layer = UI_LAYER_MAIN
               call ui_set_nav_focus_scope(ctx, ms%focus_scope_id)
               if (ctx%nav_window > 0_int32) then
                  ctx%windows(ctx%nav_window)%nav_last_ids(UI_LAYER_MAIN) = 0_int32
                  ctx%windows(ctx%nav_window)%nav_rect_rel(:, UI_LAYER_MAIN) = &
                     ui_window_rect_abs_to_rel(ctx%windows(w), [ctx%io%mouse_pos, ctx%io%mouse_pos])
               endif
            endif
         endif
      endif
      if (iand(ms%flags, ImGuiMultiSelectFlags_ClearOnClickVoid) /= 0_int32) then
         if (ui_is_mouse_released(ctx, 0_int32) .and. .not. ui_is_mouse_drag_past_threshold(ctx, 0_int32, -1.0_c_float) &
             .and. ctx%io%key_mods == 0_int32) call ui_ms_add_set_all(ms, .false.)
      endif
   endif
   if (iand(ms%flags, ImGuiMultiSelectFlags_NavWrapX) /= 0_int32) & ! P23: the courtesy wrapping in x
      call ui_nav_move_request_try_wrapping(ctx, ctx%current_window, UI_NAV_MOVE_WRAP_X)
   ! unwind
   t = ui_current_table(ctx)
   if (t > 0_int32) then
      if (ctx%tables(t)%is_inside_row) call ui_table_end_row(ctx, t)
   endif
   ctx%windows(w)%cursor_max_pos = max(ms%backup_cursor_max_pos, ctx%windows(w)%cursor_max_pos)
   call ui_pop_focus_scope(ctx)
   ms%focus_scope_id = 0_int32
   ms%flags = 0_int32
   endassociate
   ctx%ms_stacked = ctx%ms_stacked - 1_int32
   endfunction ui_end_multi_select

   subroutine ui_selection_apply_requests(ctx, m, flags, count)
   !< `ImGuiSelectionExternalStorage::ApplyRequests(ms_io)` over one flag per item, as FIGURE's glue applies them: a
   !< range is first clamped to the items (`[0, count)`, in the requests themselves), a select-all or clear sets the
   !< `IO`'s items count of flags.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: m        !< Scope (`ui_begin_multi_select`'s or `ui_end_multi_select`'s).
   logical(c_bool),  intent(inout) :: flags(:) !< One per item (item `i` from 0 at `flags(i + 1)`).
   integer(int32),   intent(in)    :: count    !< Items.
   integer(int32)                  :: r        !< Request.
   integer(int64)                  :: idx      !< Item.

   associate(ms => ctx%ms_temp(m))
   do r = 1_int32, ms%n_req
      if (ms%req_type(r) == UI_SEL_REQ_SET_RANGE) then
         if (ms%req_first(r) < 0_int64) ms%req_first(r) = 0_int64
         if (ms%req_last(r) >= int(count, int64)) ms%req_last(r) = int(count, int64) - 1_int64
      endif
   enddo
   do r = 1_int32, ms%n_req
      if (ms%req_type(r) == UI_SEL_REQ_SET_ALL) then
         do idx = 0_int64, int(ms%items_count, int64) - 1_int64
            flags(idx + 1_int64) = logical(ms%req_selected(r), c_bool)
         enddo
      endif
      if (ms%req_type(r) == UI_SEL_REQ_SET_RANGE) then
         do idx = ms%req_first(r), ms%req_last(r)
            flags(idx + 1_int64) = logical(ms%req_selected(r), c_bool)
         enddo
      endif
   enddo
   endassociate
   endsubroutine ui_selection_apply_requests

   ! FIGURE's glue (native/figure_select.cpp)

   function ui_fig_multi_select_begin(ctx, ms_flags, flags, count, range_source) result(status)
   !< `fig_multi_select_begin`: a multi-selection over `count` items whose flags are `flags`, the Begin's requests
   !< applied; `range_source` the item (from 0) a Shift+click extends from (to keep drawn by a clipper), -1 none.
   !< `FIG_ERR_STATE` when one is open already.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: ms_flags     !< ImGuiMultiSelectFlags.
   logical(c_bool),  intent(inout) :: flags(:)     !< One per item: selected.
   integer(int32),   intent(in)    :: count        !< Items.
   integer(int32),   intent(out)   :: range_source !< Range source (from 0; -1 none).
   integer(int32)                  :: status       !< Status.
   integer(int32)                  :: m            !< Scope.
   integer(int32)                  :: i            !< Item.
   integer(int32)                  :: selected     !< Items selected.

   range_source = -1_int32
   status = FIG_ERR_STATE
   if (ctx%ms_stacked > 0_int32) return
   selected = 0_int32
   do i = 1_int32, count
      if (flags(i)) selected = selected + 1_int32
   enddo
   m = ui_begin_multi_select(ctx, ms_flags, selected, count)
   call ui_selection_apply_requests(ctx, m, flags, count)
   range_source = int(ctx%ms_temp(m)%range_src_item, int32)
   status = FIG_OK
   endfunction ui_fig_multi_select_begin

   subroutine ui_fig_multi_select_end(ctx, flags, count)
   !< `fig_multi_select_end`: the multi-selection ended, its End's requests applied to the same flags.
   type(ui_context), intent(inout) :: ctx      !< Context.
   logical(c_bool),  intent(inout) :: flags(:) !< One per item: selected.
   integer(int32),   intent(in)    :: count    !< Items.
   integer(int32)                  :: m        !< Scope.

   if (ctx%ms_stacked <= 0_int32) return
   m = ui_end_multi_select(ctx)
   call ui_selection_apply_requests(ctx, m, flags, count)
   endsubroutine ui_fig_multi_select_end

   function ui_fig_multi_select_item(ctx, index, count) result(status)
   !< `fig_multi_select_item`: the next item's index (from 0) in the multi-selection open; `FIG_ERR_STATE` none open,
   !< `FIG_ERR_ARGUMENT` outside `[0, count)`; `count` the selection's items (-1: none open).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: index  !< Item, from 0.
   integer(int32),   intent(out)   :: count  !< Items of the selection open (-1: none).
   integer(int32)                  :: status !< Status.

   count = -1_int32
   status = FIG_ERR_STATE
   if (ctx%ms_stacked <= 0_int32) return
   count = ctx%ms_temp(ctx%ms_stacked)%items_count
   status = FIG_ERR_ARGUMENT
   if (index < 0_int32 .or. index >= count) return
   call ui_set_next_item_selection_user_data(ctx, int(index, int64))
   status = FIG_OK
   endfunction ui_fig_multi_select_item

   ! helpers

   pure function clampf(v, mn, mx) result(r)
   !< `ImClamp` of a float: `(v < mn) ? mn : (v > mx) ? mx : v`.
   real(c_float), intent(in) :: v  !< Value.
   real(c_float), intent(in) :: mn !< Lower bound.
   real(c_float), intent(in) :: mx !< Upper bound.
   real(c_float)             :: r  !< Clamped.

   if (v < mn) then
      r = mn
   elseif (v > mx) then
      r = mx
   else
      r = v
   endif
   endfunction clampf

   pure subroutine add_x(r, x)
   !< `ImRect::AddX(x)`.
   real(c_float), intent(inout) :: r(4) !< Rect.
   real(c_float), intent(in)    :: x    !< Abscissa.

   if (r(1) > x) r(1) = x
   if (r(3) < x) r(3) = x
   endsubroutine add_x

   pure subroutine add_y(r, y)
   !< `ImRect::AddY(y)`.
   real(c_float), intent(inout) :: r(4) !< Rect.
   real(c_float), intent(in)    :: y    !< Ordinate.

   if (r(2) > y) r(2) = y
   if (r(4) < y) r(4) = y
   endsubroutine add_y

   pure subroutine add_rect(r, o)
   !< `ImRect::Add(const ImRect&)`.
   real(c_float), intent(inout) :: r(4) !< Rect.
   real(c_float), intent(in)    :: o(4) !< Rect added.

   if (r(1) > o(1)) r(1) = o(1)
   if (r(2) > o(2)) r(2) = o(2)
   if (r(3) < o(3)) r(3) = o(3)
   if (r(4) < o(4)) r(4) = o(4)
   endsubroutine add_rect
endmodule figure_ui_multiselect
