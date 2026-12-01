!< figure_ui_multiselect_item, the core's multi-selection on the items' side: the item's selection data, the header and
!< footer a selectable or a tree node runs inside a multi-selection, the requests.
module figure_ui_multiselect_item
!< figure_ui_multiselect_item, the core's multi-selection on the items' side: the item's selection data, the header and
!< footer a selectable or a tree node runs inside a multi-selection, the requests.
!<
!< szaghi/figure#15 P21, Implementation B of the core, over figure_ui_context and figure_ui_multiselect_data: Dear ImGui
!< 1.93's imgui_widgets.cpp section "Widgets: Multi-Select support", the parts an item calls (figure_ui_widgets_basic's
!< `ui_selectable` and `ui_tree_node_behavior`), below the widgets; the scope's Begin and End and the box-selection's
!< are figure_ui_multiselect's, above the tables.
!<
!< - `ui_set_next_item_selection_user_data` (`SetNextItemSelectionUserData`): the next item's selection data (an
!<   index for FIGURE), its focus scope, and inside a scope the item flags `HasSelectionUserData | IsMultiSelect`; the
!<   range source passed by;
!< - `ui_multi_select_item_header` (`MultiSelectItemHeader`): a select-all or clear asked by the scope's Begin applied
!<   to the item's shown state (when the scope is focused), the Shift+arrow range (P23's keyboard), the button's flags
!<   for a press on click (an item not selected) or on release (a selected one, so that it can be dragged);
!< - `ui_multi_select_item_footer` (`MultiSelectItemFooter`): the requests of a click (clear and select one), a
!<   Ctrl+click (toggle one), a Shift+click (the range from the source), a right click (select an item not selected),
!<   an item crossed by the box-selection's rectangle (toggled), the box-selection's start on a click, the range
!<   source's and the focused item's states;
!< - `ui_ms_add_set_all`, `ui_ms_add_set_range` (`MultiSelectAddSetAll`, `MultiSelectAddSetRange`);
!< - `ui_box_select_pre_start_drag` (`BoxSelectPreStartDrag`), `ui_get_box_select_active` (`GetBoxSelectState`),
!<   `ui_box_select_unclipped` (a clipped item still processed while a scrolled box-selection needs it).
!<
!< The keyboard paths are written as Dear ImGui's (an item the navigation just moved to is auto-selected; the
!< navigation's init does move to the first item of a newly focused window) but only the init and the mouse reach them
!< until P23's moves (arrows, Shift+arrows, Space, Enter, `NavActivateId`).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiHoveredFlags_AllowWhenBlockedByPopup,          &
                                ImGuiMultiSelectFlags_SingleSelect, ImGuiMultiSelectFlags_NoAutoSelect,           &
                                ImGuiMultiSelectFlags_NoAutoClear, ImGuiMultiSelectFlags_NoAutoClearOnReselect,   &
                                ImGuiMultiSelectFlags_BoxSelect1d, ImGuiMultiSelectFlags_BoxSelect2d,             &
                                ImGuiMultiSelectFlags_SelectOnClickAlways, ImGuiMultiSelectFlags_SelectOnClickRelease, &
                                ImGuiMultiSelectFlags_NoSelectOnRightClick, ImGuiMultiSelectFlags_CheckboxMode_
use figure_cimgui_core_enums, only : ImGuiButtonFlags_PressedOnClick, ImGuiButtonFlags_PressedOnClickRelease,       &
                                     ImGuiButtonFlags_NoHoveredOnFocus, ImGuiItemFlags_HasSelectionUserData,        &
                                     ImGuiItemFlags_IsMultiSelect
use figure_ui_context
use figure_ui_multiselect_data

implicit none
private
public :: ui_set_next_item_selection_user_data, ui_multi_select_item_header, ui_multi_select_item_footer
public :: ui_ms_add_set_all, ui_ms_add_set_range, ui_box_select_pre_start_drag, ui_get_box_select_active
public :: ui_box_select_unclipped, ui_is_multi_select_item
public :: UI_SOURCE_KEYBOARD, UI_SOURCE_GAMEPAD

integer(int32), parameter :: UI_SOURCE_KEYBOARD = 2_int32   !< ImGuiInputSource_Keyboard.
integer(int32), parameter :: UI_SOURCE_GAMEPAD = 3_int32    !< ImGuiInputSource_Gamepad.
integer(int32), parameter :: ISF_HAS_CLIP_RECT_AS_ITEM_FLAG = 512_int32 !< `ImGuiItemStatusFlags_HasClipRect` as Dear
                                                                        !< ImGui 1.93's footer tests it: against the
                                                                        !< item flags (there `MixedValue`).

contains
   subroutine ui_set_next_item_selection_user_data(ctx, data)
   !< `SetNextItemSelectionUserData(selection_user_data)`.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int64),   intent(in)    :: data !< The item's selection data (FIGURE: its index from 0).

   ctx%next_item_selection_user_data = data
   ctx%next_item_focus_scope_id = ui_current_focus_scope(ctx)
   if (ctx%ms_stacked > 0_int32) then
      ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ior(ImGuiItemFlags_HasSelectionUserData, &
                                                                 ImGuiItemFlags_IsMultiSelect))
      if (ctx%ms_temp(ctx%ms_stacked)%range_src_item == data) ctx%ms_temp(ctx%ms_stacked)%range_src_passed_by = .true.
   else
      ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ImGuiItemFlags_HasSelectionUserData)
   endif
   endsubroutine ui_set_next_item_selection_user_data

   pure function ui_is_multi_select_item(ctx) result(yes)
   !< The last item is an item of a multi-selection (`ImGuiItemFlags_IsMultiSelect`).
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< A multi-selection's item.

   yes = iand(ctx%last_item_flags, ImGuiItemFlags_IsMultiSelect) /= 0_int32
   endfunction ui_is_multi_select_item

   pure function ui_box_select_unclipped(ctx, bb) result(yes)
   !< A clipped multi-selection item still processed: the box-selection is in its unclipped mode over `bb`.
   type(ui_context), intent(in) :: ctx   !< Context.
   real(c_float),    intent(in) :: bb(4) !< Item rect.
   logical                      :: yes   !< Process it.

   yes = .false.
   if (.not. ui_is_multi_select_item(ctx)) return
   if (.not. ctx%box_select%unclip_mode) return
   yes = rect_overlaps(ctx%box_select%unclip_rect, bb)
   endfunction ui_box_select_unclipped

   pure function ui_get_box_select_active(ctx, id) result(yes)
   !< `GetBoxSelectState(id) != NULL`: the box-selection of `id` is active.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Box-selection's ID.
   logical                      :: yes !< Active.

   yes = id /= 0_int32 .and. ctx%box_select%id == id .and. ctx%box_select%is_active
   endfunction ui_get_box_select_active

   subroutine ui_box_select_pre_start_drag(ctx, id, clicked_item)
   !< `BoxSelectPreStartDrag(id, clicked_item)`: a click that may start a box-selection (from the void: `clicked_item`
   !< invalid), its position kept in the window's contents' space.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: id           !< Box-selection's ID.
   integer(int64),   intent(in)    :: clicked_item !< The item clicked (`UI_SEL_INVALID`: none).
   integer(int32)                  :: w            !< Window.

   w = ctx%current_window
   ctx%box_select%id = id
   ctx%box_select%is_starting = .true.
   ctx%box_select%is_started_from_void = clicked_item == UI_SEL_INVALID
   ctx%box_select%is_started_set_nav_id_once = ctx%box_select%is_started_from_void
   ctx%box_select%key_mods = ctx%io%key_mods
   ctx%box_select%start_pos_rel = ctx%io%mouse_pos - ctx%windows(w)%cursor_start_pos
   ctx%box_select%end_pos_rel = ctx%box_select%start_pos_rel
   ctx%box_select%scroll_accum = 0.0_c_float
   endsubroutine ui_box_select_pre_start_drag

   pure subroutine ui_ms_add_set_all(ms, selected)
   !< `MultiSelectAddSetAll(ms, selected)`: the requests replaced by one select-all or clear.
   type(ui_ms_temp), intent(inout) :: ms       !< Scope.
   logical,          intent(in)    :: selected !< Select all (true) or clear.

   ms%n_req = 0_int32
   call ms_add_request(ms, UI_SEL_REQ_SET_ALL, selected, 0_int32, UI_SEL_INVALID, UI_SEL_INVALID)
   endsubroutine ui_ms_add_set_all

   pure subroutine ui_ms_add_set_range(ms, selected, range_dir, first_item, last_item)
   !< `MultiSelectAddSetRange(ms, selected, range_dir, first_item, last_item)`: a range request appended (first and
   !< last ordered by the direction; Dear ImGui 1.93 merges no spans).
   type(ui_ms_temp), intent(inout) :: ms         !< Scope.
   logical,          intent(in)    :: selected   !< Select (true) or deselect.
   integer(int32),   intent(in)    :: range_dir  !< +1: first before last; -1: after.
   integer(int64),   intent(in)    :: first_item !< First item.
   integer(int64),   intent(in)    :: last_item  !< Last item.

   if (range_dir > 0_int32) then
      call ms_add_request(ms, UI_SEL_REQ_SET_RANGE, selected, range_dir, first_item, last_item)
   else
      call ms_add_request(ms, UI_SEL_REQ_SET_RANGE, selected, range_dir, last_item, first_item)
   endif
   endsubroutine ui_ms_add_set_range

   subroutine ui_multi_select_item_header(ctx, id, selected, button_flags)
   !< `MultiSelectItemHeader(id, &selected, &button_flags)`: the item's shown state under a select-all or clear (scope
   !< focused), the button flags for a multi-selection's item.
   type(ui_context), intent(inout)                 :: ctx          !< Context.
   integer(int32),   intent(in)                    :: id           !< Item ID.
   logical,          intent(inout)                 :: selected     !< Selected (updated).
   integer(int32),   intent(inout),       optional :: button_flags !< ImGuiButtonFlags (updated).
   integer(int64)                                  :: item_data    !< The item's selection data.
   integer(int32)                                  :: m            !< Scope.
   integer(int32)                                  :: st           !< Its state.
   integer(int32)                                  :: bf           !< Button flags.
   logical                                         :: sel          !< Selected.
   logical                                         :: is_dst       !< The range's destination.
   logical                                         :: is_src       !< The range's source.

   m = ctx%ms_stacked
   sel = selected
   if (ctx%ms_temp(m)%is_focused) then
      st = ctx%ms_temp(m)%storage
      item_data = ctx%next_item_selection_user_data
      if (ctx%ms_temp(m)%loop_request_set_all /= -1_int32) sel = ctx%ms_temp(m)%loop_request_set_all == 1_int32
      if (ctx%ms_temp(m)%is_keyboard_set_range) then ! Shift+arrows (P23): the range shown without a frame of lag
         is_dst = .not. ctx%ms_temp(m)%range_dst_passed_by .and. ctx%nav_just_moved_to_id == id
         if (is_dst) ctx%ms_temp(m)%range_dst_passed_by = .true.
         if (is_dst .and. ctx%ms_states(st)%range_src_item == UI_SEL_INVALID) then
            ctx%ms_states(st)%range_src_item = item_data
            ctx%ms_states(st)%range_selected = merge(1_int32, 0_int32, sel)
         endif
         is_src = ctx%ms_states(st)%range_src_item == item_data
         if (is_src .or. is_dst .or. (ctx%ms_temp(m)%range_src_passed_by .neqv. ctx%ms_temp(m)%range_dst_passed_by)) then
            sel = ctx%ms_states(st)%range_selected /= 0_int32
         elseif (iand(ctx%ms_temp(m)%key_mods, ImGuiMod_Ctrl) == 0_int32 .and. &
                 iand(ctx%ms_temp(m)%flags, ImGuiMultiSelectFlags_NoAutoClear) == 0_int32) then
            sel = .false.
         endif
      endif
      selected = sel
   endif
   if (present(button_flags)) then
      bf = button_flags
      bf = ior(bf, ImGuiButtonFlags_NoHoveredOnFocus)
      bf = iand(bf, not(ior(ImGuiButtonFlags_PressedOnClick, ImGuiButtonFlags_PressedOnClickRelease)))
      if (iand(ctx%ms_temp(m)%flags, ImGuiMultiSelectFlags_SelectOnClickAlways) /= 0_int32) then
         bf = ior(bf, ImGuiButtonFlags_PressedOnClick)
      elseif (iand(ctx%ms_temp(m)%flags, ImGuiMultiSelectFlags_SelectOnClickRelease) /= 0_int32) then
         bf = ior(bf, ImGuiButtonFlags_PressedOnClickRelease)
      elseif (.not. sel) then
         bf = ior(bf, ImGuiButtonFlags_PressedOnClick)
      elseif (ctx%active_id == id .and. ctx%active_id_has_been_pressed_before) then
         bf = ior(bf, ImGuiButtonFlags_PressedOnClick)
      else
         bf = ior(bf, ImGuiButtonFlags_PressedOnClickRelease)
      endif
      button_flags = bf
   endif
   endsubroutine ui_multi_select_item_header

   subroutine ui_multi_select_item_footer(ctx, id, selected, pressed, extra_flags)
   !< `MultiSelectItemFooter(id, &selected, &pressed, extra_flags)`: the item's requests from the mouse (and the
   !< navigation's moves), the box-selection's toggles, the range source's and focused item's states.
   type(ui_context), intent(inout)        :: ctx         !< Context.
   integer(int32),   intent(in)           :: id          !< Item ID.
   logical,          intent(inout)        :: selected    !< Selected (updated).
   logical,          intent(inout)        :: pressed     !< Pressed (updated).
   integer(int32),   intent(in), optional :: extra_flags !< ImGuiMultiSelectFlags added (`CheckboxMode_`).
   integer(int64)                         :: item_data   !< The item's selection data.
   integer(int32)                         :: m           !< Scope.
   integer(int32)                         :: st          !< Its state.
   integer(int32)                         :: w           !< Window.
   integer(int32)                         :: t           !< Table.
   integer(int32)                         :: c           !< Table column.
   integer(int32)                         :: flags       !< Flags.
   integer(int32)                         :: source      !< Input source.
   integer(int32)                         :: range_dir   !< Range direction.
   real(c_float)                          :: ir(4)       !< Item rect for the box.
   real(c_float)                          :: cx(2)       !< Clip's x range.
   logical                                :: sel, prs    !< Selected, pressed.
   logical                                :: hovered     !< Hovered.
   logical                                :: single      !< Single selection.
   logical                                :: is_ctrl, is_shift !< Modifiers.
   logical                                :: to_src      !< Apply to the range source.
   logical                                :: ov_curr, ov_prev !< The box over the item, this and the last frame.
   logical                                :: req_clear   !< Clear.
   logical                                :: range_sel   !< Range selected.
   logical                                :: enter_pressed !< Pressed by Enter.

   m = ctx%ms_stacked
   st = ctx%ms_temp(m)%storage
   w = ctx%current_window
   sel = selected
   prs = pressed
   if (prs) ctx%ms_temp(m)%is_focused = .true.
   hovered = .false.
   if (iand(ctx%last_item_status, UI_ISF_HOVERED_RECT) /= 0_int32) &
      hovered = ui_is_item_hovered(ctx, ImGuiHoveredFlags_AllowWhenBlockedByPopup)
   if (.not. ctx%ms_temp(m)%is_focused .and. .not. hovered) return
   item_data = ctx%next_item_selection_user_data
   flags = ctx%ms_temp(m)%flags
   if (present(extra_flags)) flags = ior(flags, extra_flags)
   single = iand(flags, ImGuiMultiSelectFlags_SingleSelect) /= 0_int32
   is_ctrl = iand(ctx%ms_temp(m)%key_mods, ImGuiMod_Ctrl) /= 0_int32
   is_shift = iand(ctx%ms_temp(m)%key_mods, ImGuiMod_Shift) /= 0_int32
   to_src = .false.
   if (ctx%nav_id == id .and. ctx%ms_states(st)%range_src_item == UI_SEL_INVALID) to_src = .true.
   if (.not. ctx%ms_temp(m)%is_end_io) then
      ctx%ms_temp(m)%n_req = 0_int32
      ctx%ms_temp(m)%is_end_io = .true.
   endif
   ! auto-select as the navigation moves (P23's moves; the init's move reaches it)
   if (ctx%nav_just_moved_to_id == id) then
      if (iand(flags, ImGuiMultiSelectFlags_NoAutoSelect) == 0_int32) then
         if (is_ctrl .and. is_shift) then
            prs = .true.
         elseif (.not. is_ctrl) then
            sel = .true.
            prs = .true.
         endif
      else
         if (is_shift) then
            prs = .true.
         elseif (.not. is_ctrl) then
            to_src = .true.
         endif
      endif
   endif
   if (to_src) then
      ctx%ms_states(st)%range_src_item = item_data
      ctx%ms_states(st)%range_selected = merge(1_int32, 0_int32, sel)
   endif
   ! box-selection: an item the rectangle starts or stops covering is toggled
   if (ctx%ms_temp(m)%box_select_id /= 0_int32) then
      if (ui_get_box_select_active(ctx, ctx%ms_temp(m)%box_select_id)) then
         ir = ctx%last_item_rect
         t = 0_int32
         if (.not. ctx%windows(w)%nav_is_scroll_pushable_x) t = ui_current_table(ctx) ! DC.NavIsScrollPushableX (P23)
         if (t > 0_int32) then
            c = ctx%tables(t)%current_column
            if (c /= -1_int32) then
               if (iand(ctx%last_item_flags, ISF_HAS_CLIP_RECT_AS_ITEM_FLAG) /= 0_int32) then
                  cx = [ctx%last_item_clip_rect(1), ctx%last_item_clip_rect(3)]
               else
                  cx = [ctx%windows(w)%clip_rect(1), ctx%windows(w)%clip_rect(3)]
               endif
               if (cx(1) /= cx(2)) then
                  ir(1) = im_max(ir(1), im_min(ctx%tables(t)%columns(c)%min_x, cx(1)))
                  ir(3) = im_min(ir(3), im_max(ctx%tables(t)%columns(c)%max_x, cx(2)))
               else
                  ir(1) = im_max(ir(1), ctx%tables(t)%columns(c)%min_x)
                  ir(3) = im_min(ir(3), ctx%tables(t)%columns(c)%max_x)
               endif
            endif
         endif
         ov_curr = rect_overlaps(ctx%box_select%rect_curr, ir)
         ov_prev = rect_overlaps(ctx%box_select%rect_prev, ir)
         if ((ov_curr .and. .not. ov_prev .and. .not. sel) .or. (ov_prev .and. .not. ov_curr)) then
            if (ctx%ms_states(st)%last_selection_size <= 0_int32 .and. ctx%box_select%is_started_set_nav_id_once) then
               prs = .true. ! the first item acts as pressed: the requests below, the focused ID
               ctx%box_select%is_started_set_nav_id_once = .false.
            else
               sel = .not. sel
               call ui_ms_add_set_range(ctx%ms_temp(m), sel, 1_int32, item_data, item_data)
            endif
            ctx%ms_states(st)%last_selection_size = max(ctx%ms_states(st)%last_selection_size + 1_int32, 1_int32)
         endif
      endif
   endif
   ! right click: an item not selected is selected
   if (hovered .and. ui_is_mouse_clicked(ctx, 1_int32) .and. &
       iand(flags, ior(ImGuiMultiSelectFlags_NoAutoSelect, ImGuiMultiSelectFlags_NoSelectOnRightClick)) == 0_int32) then
      if (ctx%active_id /= 0_int32 .and. ctx%active_id /= id) call ui_clear_active_id(ctx)
      call ui_set_focus_id(ctx, id, w)
      if (.not. prs .and. .not. sel) then
         prs = .true.
         is_ctrl = .false.
         is_shift = .false.
      endif
   endif
   enter_pressed = .false. ! pressed by Enter: `NavActivateId` (P23)
   if (prs .and. (.not. enter_pressed .or. .not. sel)) then
      source = UI_SOURCE_MOUSE
      if (ctx%nav_just_moved_to_id == id) source = ctx%nav_input_source
      if (iand(flags, ior(ImGuiMultiSelectFlags_BoxSelect1d, ImGuiMultiSelectFlags_BoxSelect2d)) /= 0_int32) then
         if (.not. ctx%box_select%is_active .and. .not. ctx%box_select%is_starting .and. source == UI_SOURCE_MOUSE .and. &
             ctx%io%mouse_clicked_count(0) == 1_int32) &
            call ui_box_select_pre_start_drag(ctx, ctx%ms_temp(m)%box_select_id, item_data)
      endif
      if (iand(flags, ImGuiMultiSelectFlags_NoAutoClear) == 0_int32) then
         req_clear = .false.
         if (single) then
            req_clear = .true.
         elseif (source == UI_SOURCE_MOUSE .and. .not. is_ctrl) then
            if (iand(flags, ImGuiMultiSelectFlags_NoAutoClearOnReselect) /= 0_int32) then
               req_clear = .not. sel
            else
               req_clear = .true.
            endif
         elseif ((source == UI_SOURCE_KEYBOARD .or. source == UI_SOURCE_GAMEPAD) .and. is_shift .and. .not. is_ctrl) then
            req_clear = .true.
         endif
         if (req_clear) call ui_ms_add_set_all(ctx%ms_temp(m), .false.)
      endif
      if (is_shift .and. .not. single) then
         if (ctx%ms_states(st)%range_src_item == UI_SEL_INVALID) ctx%ms_states(st)%range_src_item = item_data
         if (iand(flags, ImGuiMultiSelectFlags_CheckboxMode_) == 0_int32) then
            if (is_ctrl .and. ctx%ms_states(st)%range_selected /= -1_int32) then
               range_sel = ctx%ms_states(st)%range_selected /= 0_int32
            else
               range_sel = .true.
            endif
         elseif (ctx%ms_temp(m)%is_keyboard_set_range) then
            if (ctx%ms_states(st)%range_selected /= -1_int32) then
               range_sel = ctx%ms_states(st)%range_selected /= 0_int32
            else
               range_sel = .true.
            endif
         else
            range_sel = .not. sel
         endif
         range_dir = merge(1_int32, -1_int32, ctx%ms_temp(m)%range_src_passed_by)
      else
         if (iand(flags, ImGuiMultiSelectFlags_CheckboxMode_) == 0_int32) then
            if (is_ctrl) then
               sel = .not. sel
            else
               sel = .true.
            endif
         else
            sel = .not. sel
         endif
         ctx%ms_states(st)%range_src_item = item_data
         range_sel = sel
         range_dir = 1_int32
      endif
      call ui_ms_add_set_range(ctx%ms_temp(m), range_sel, range_dir, ctx%ms_states(st)%range_src_item, item_data)
   endif
   ! the range source's and the focused item's states
   if (ctx%ms_states(st)%range_src_item == item_data) ctx%ms_states(st)%range_selected = merge(1_int32, 0_int32, sel)
   if (ctx%nav_id == id) then
      ctx%ms_states(st)%nav_id_item = item_data
      ctx%ms_states(st)%nav_id_selected = merge(1_int32, 0_int32, sel)
   endif
   if (ctx%ms_states(st)%nav_id_item == item_data) ctx%ms_temp(m)%nav_id_passed_by = .true.
   selected = sel
   pressed = prs
   endsubroutine ui_multi_select_item_footer
endmodule figure_ui_multiselect_item
