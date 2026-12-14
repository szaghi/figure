!< figure_ui_nav_update, the core's keyboard navigation of a frame: NavUpdate, NavEndFrame (a submodule of figure_ui_window).
submodule (figure_ui_window) figure_ui_nav_update
!< figure_ui_nav_update, the core's keyboard navigation of a frame: NavUpdate, NavEndFrame (a submodule of figure_ui_window).
!<
!< szaghi/figure#15 P23, Implementation B of the core: Dear ImGui 1.93's keyboard navigation (imgui.cpp, section
!< KEYBOARD/GAMEPAD NAVIGATION), the keyboard's paths (`ImGuiConfigFlags_NavEnableKeyboard`, `ctx%config_nav_enabled`;
!< no gamepad navigation). `NewFrame` calls `ui_nav_update` (`NavUpdate`) and `EndFrame` calls `ui_nav_end_frame`
!< (`NavEndFrame`); they live in this submodule of figure_ui_window because they need what is built over the windows
!< (figure_ui_popup's `ScrollToRectEx`, figure_ui_widgets_basic's `Selectable` for the Ctrl+Tab list) while the frame
!< is figure_ui_window's.
!<
!< - `NavUpdate`: the input source, the init request's result applied (`NavInitRequestApplyResult`, figure_ui_context),
!<   the move request's result applied (`NavMoveRequestApplyResult`: the best of the local and other results, the
!<   tabbing's first item when wrapping, PageUp/PageDown's visible one; scrolled into view, the focused ID and its
!<   preferred scoring position, the activation of a text field reached by tabbing), the windowing (`NavUpdateWindowing`:
!<   Ctrl+Tab and Ctrl+Shift+Tab cycling the windows focusable by keyboard, held to show the list and the dim, arrows
!<   moving the target, released to focus it; Alt pressed and released toggling the menu layer), Escape
!<   (`NavUpdateCancelRequest`: the active item cleared, the menu layer left, a child window left to its parent, the top
!<   popup closed, the focused item forgotten), the context menu key (`NavUpdateContextMenuRequest`), the activation
!<   keys (Space: `NavActivateId` with `PreferTweak`, held as `NavActivateDownId`; Enter: `PreferInput`), the next
!<   activation asked by the API, the arrows (`NavUpdateCreateMoveRequest`, with the navigation's repeat rate), Home,
!<   End, PageUp, PageDown (`NavUpdatePageUpPageDown`), Tab and Shift+Tab (`NavUpdateCreateTabbingRequest`), the
!<   scrolling of a window without items by the arrows.
!< - `NavEndFrame`: the Ctrl+Tab window list (`NavUpdateWindowingOverlay`, `##NavWindowingOverlay`: a selectable per
!<   window, the target selected), the wrapping of a move that found nothing (`NavUpdateCreateWrappingRequest`: forwarded
!<   to the next frame from the other side).
!<
!< The items are scored as they are submitted by figure_ui_context's `ItemAdd` (`NavProcessItem`, `NavScoreItem`,
!< `NavProcessItemForTabbingRequest`); the widgets read `NavActivateId` and friends (`ButtonBehavior`, figure_ui_nav's
!< `GetNavTweakPressedAmount` for sliders and drags). Not modelled: the gamepad, `io.ConfigNavMoveSetMousePos` (the
!< mouse is not moved), the docking's parts.
use figure_cimgui_enums, only : ImGuiKey_Space, ImGuiKey_Enter, ImGuiKey_KeypadEnter, ImGuiKey_Tab, ImGuiKey_LeftArrow,  &
                                ImGuiKey_RightArrow, ImGuiKey_UpArrow, ImGuiKey_DownArrow, ImGuiKey_PageUp,          &
                                ImGuiKey_PageDown, ImGuiKey_Home, ImGuiKey_End, ImGuiKey_LeftAlt, ImGuiKey_RightAlt, &
                                ImGuiKey_Menu, ImGuiKey_F10, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Mask_,           &
                                ImGuiInputFlags_Repeat, ImGuiInputFlags_RouteAlways, ImGuiWindowFlags_NoNavInputs,   &
                                ImGuiStyleVar_WindowPadding
use figure_cimgui_core_enums, only : ImGuiItemFlags_Inputable, ImGuiItemFlags_HasSelectionUserData
use figure_ui_io, only : io_key_index
use figure_ui_multiselect_data, only : UI_SEL_INVALID
use figure_ui_keys, only : ui_is_key_down_ex, ui_is_key_pressed_ex, ui_is_key_released_ex, ui_key_test_owner,      &
                           ui_key_set_owners_for_chord, UI_INPUT_REPEAT_RATE_NAV_MOVE
use figure_ui_popup, only : ui_scroll_to_rect_ex, UI_SCROLL_KEEP_VISIBLE_EDGE_X, UI_SCROLL_KEEP_VISIBLE_EDGE_Y,     &
                            UI_SCROLL_ALWAYS_CENTER_Y
use figure_ui_stack, only : ui_push_style_var, ui_pop_style_var
use figure_ui_widgets_basic, only : ui_selectable

implicit none

real(c_float), parameter :: NAV_WINDOWING_HIGHLIGHT_DELAY = 0.20_c_float   !< NAV_WINDOWING_HIGHLIGHT_DELAY [s].
real(c_float), parameter :: NAV_WINDOWING_LIST_APPEAR_DELAY = 0.15_c_float !< NAV_WINDOWING_LIST_APPEAR_DELAY [s].

contains
   module subroutine ui_nav_update(ctx)
   !< `NavUpdate()`: the frame's keyboard navigation (see the module's documentation), before the windows are begun.
   type(ui_context), intent(inout) :: ctx       !< Context.
   logical                         :: keyboard  !< `ImGuiConfigFlags_NavEnableKeyboard`.
   logical                         :: down      !< Space down.
   logical                         :: pressed   !< Space pressed.
   logical                         :: enter     !< Enter pressed.
   integer(int32)                  :: w         !< Focused window.
   integer(int32)                  :: k         !< Counter.
   integer(int32)                  :: dir       !< The move's direction.
   real(c_float)                   :: speed     !< Scrolling speed [pixels].
   integer(int32), parameter       :: SOURCE_KEYS(7) = [ImGuiKey_Space, ImGuiKey_Enter, ImGuiKey_Escape,             &
                                                        ImGuiKey_RightArrow, ImGuiKey_LeftArrow, ImGuiKey_UpArrow, &
                                                        ImGuiKey_DownArrow] !< Keys making the keyboard the source.

   keyboard = ctx%config_nav_enabled
   if (keyboard .and. ctx%nav_input_source /= UI_INPUT_SOURCE_KEYBOARD) then
      do k = 1_int32, size(SOURCE_KEYS, kind=int32)
         if (ui_is_key_down_ex(ctx, SOURCE_KEYS(k))) ctx%nav_input_source = UI_INPUT_SOURCE_KEYBOARD
      enddo
   endif
   ! the init request's result, then the move request's
   ctx%nav_just_moved_to_id = 0_int32
   ctx%nav_just_moved_to_focus_scope_id = 0_int32
   ctx%nav_just_moved_from_focus_scope_id = 0_int32
   if (ctx%nav_init_result_id /= 0_int32) call ui_nav_init_request_apply_result(ctx)
   ctx%nav_init_request = .false.
   ctx%nav_init_request_from_move = .false.
   ctx%nav_init_result_id = 0_int32
   ctx%nav_init_result_selection_user_data = UI_SEL_INVALID
   if (ctx%nav_move_submitted) call nav_move_request_apply_result(ctx)
   ctx%nav_tabbing_counter = 0_int32
   ctx%nav_move_submitted = .false.
   ctx%nav_move_scoring_items = .false.
   if (ctx%nav_cursor_hide_frames > 0_int32) then
      ctx%nav_cursor_hide_frames = ctx%nav_cursor_hide_frames - 1_int32
      if (ctx%nav_cursor_hide_frames == 0_int32) ctx%nav_cursor_visible = .true.
   endif
   ctx%nav_mouse_pos_dirty = .false. ! io.ConfigNavMoveSetMousePos off: the mouse is never moved
   ! the window to return to from the menu layer
   if (ctx%nav_window > 0_int32) call nav_save_last_child(ctx, ctx%nav_window)
   if (ctx%nav_window > 0_int32) then
      if (ctx%windows(ctx%nav_window)%nav_last_child /= 0_int32 .and. ctx%nav_layer == UI_LAYER_MAIN) &
         ctx%windows(ctx%nav_window)%nav_last_child = 0_int32
   endif
   call nav_update_windowing(ctx)
   ctx%io_nav_active = .false.
   if (keyboard .and. ctx%nav_window > 0_int32) &
      ctx%io_nav_active = iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_NoNavInputs) == 0_int32
   ctx%io_nav_visible = (ctx%io_nav_active .and. ctx%nav_id /= 0_int32 .and. ctx%nav_cursor_visible) .or. &
                        ctx%nav_windowing_target /= 0_int32
   call nav_update_cancel_request(ctx)
   call nav_update_context_menu_request(ctx)
   ! the activation keys
   ctx%nav_activate_id = 0_int32
   ctx%nav_activate_down_id = 0_int32
   ctx%nav_activate_pressed_id = 0_int32
   ctx%nav_activate_flags = 0_int32
   if (ctx%nav_id /= 0_int32 .and. ctx%nav_cursor_visible .and. ctx%nav_windowing_target == 0_int32 .and. &
       ctx%nav_window > 0_int32) then
      if (iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_NoNavInputs) == 0_int32) then
         down = .false.
         if (keyboard) down = ui_is_key_down_ex(ctx, int(ImGuiKey_Space, int32), UI_OWNER_NONE)
         pressed = .false.
         if (down) pressed = ui_is_key_pressed_ex(ctx, int(ImGuiKey_Space, int32), 0_int32, UI_OWNER_NONE)
         enter = .false.
         if (keyboard) then
            enter = ui_is_key_pressed_ex(ctx, int(ImGuiKey_Enter, int32), 0_int32, UI_OWNER_NONE)
            if (.not. enter) enter = ui_is_key_pressed_ex(ctx, int(ImGuiKey_KeypadEnter, int32), 0_int32, UI_OWNER_NONE)
         endif
         if (ctx%active_id == 0_int32 .and. pressed) then
            ctx%nav_activate_id = ctx%nav_id
            ctx%nav_activate_flags = UI_ACTIVATE_PREFER_TWEAK
         endif
         if ((ctx%active_id == 0_int32 .or. ctx%active_id == ctx%nav_id) .and. enter) then
            ctx%nav_activate_id = ctx%nav_id
            ctx%nav_activate_flags = UI_ACTIVATE_PREFER_INPUT
         endif
         if ((ctx%active_id == 0_int32 .or. ctx%active_id == ctx%nav_id) .and. (down .or. enter)) &
            ctx%nav_activate_down_id = ctx%nav_id
         if ((ctx%active_id == 0_int32 .or. ctx%active_id == ctx%nav_id) .and. (pressed .or. enter)) then
            ctx%nav_activate_pressed_id = ctx%nav_id
            call ui_nav_highlight_activated(ctx, ctx%nav_id)
         endif
      endif
   endif
   if (ctx%nav_window > 0_int32) then
      if (iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_NoNavInputs) /= 0_int32) then
         ctx%nav_cursor_visible = .false.
      elseif (ctx%config_nav_cursor_visible_always .and. ctx%nav_cursor_hide_frames == 0_int32) then
         ctx%nav_cursor_visible = .true.
      endif
   elseif (ctx%config_nav_cursor_visible_always .and. ctx%nav_cursor_hide_frames == 0_int32) then
      ctx%nav_cursor_visible = .true.
   endif
   if (ctx%nav_highlight_activated_timer > 0.0_c_float) &
      ctx%nav_highlight_activated_timer = im_max(0.0_c_float, ctx%nav_highlight_activated_timer - ctx%io%delta_time)
   if (ctx%nav_highlight_activated_timer == 0.0_c_float) ctx%nav_highlight_activated_id = 0_int32
   ! the activation asked by the API
   if (ctx%nav_next_activate_id /= 0_int32) then
      ctx%nav_activate_id = ctx%nav_next_activate_id
      ctx%nav_activate_down_id = ctx%nav_next_activate_id
      ctx%nav_activate_pressed_id = ctx%nav_next_activate_id
      ctx%nav_activate_flags = ctx%nav_next_activate_flags
   endif
   ctx%nav_next_activate_id = 0_int32
   ! the move requests
   call nav_update_create_move_request(ctx)
   if (ctx%nav_move_dir == ImGuiDir_None) call nav_update_create_tabbing_request(ctx)
   call ui_nav_update_any_request_flag(ctx)
   ctx%nav_id_is_alive = .false.
   ! a window without navigable items scrolled by the arrows
   if (ctx%nav_window > 0_int32 .and. ctx%nav_windowing_target == 0_int32) then
      w = ctx%nav_window
      if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoNavInputs) == 0_int32) then
         speed = im_round(ctx%windows(w)%font_ref_size * 100.0_c_float * ctx%io%delta_time)
         dir = ctx%nav_move_dir
         if (ctx%windows(w)%nav_layers_active_mask == 0_int32 .and. ctx%windows(w)%nav_window_has_scroll_y .and. &
             dir /= ImGuiDir_None) then
            if (dir == ImGuiDir_Left) call set_scroll(ctx%windows(w), 1_int32, &
                                                      im_trunc(ctx%windows(w)%scroll(1) - speed))
            if (dir == ImGuiDir_Right) call set_scroll(ctx%windows(w), 1_int32, &
                                                       im_trunc(ctx%windows(w)%scroll(1) + speed))
            if (dir == ImGuiDir_Up) call set_scroll(ctx%windows(w), 2_int32, im_trunc(ctx%windows(w)%scroll(2) - speed))
            if (dir == ImGuiDir_Down) call set_scroll(ctx%windows(w), 2_int32, &
                                                      im_trunc(ctx%windows(w)%scroll(2) + speed))
         endif
      endif
   endif
   if (.not. keyboard) then ! the mouse's highlight only
      ctx%nav_cursor_visible = .false.
      ctx%nav_highlight_item_under_nav = .false.
   endif
   endsubroutine ui_nav_update

   module subroutine ui_nav_end_frame(ctx)
   !< `NavEndFrame()`: Ctrl+Tab's window list, then the wrapping of a move that found nothing (forwarded to next frame).
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%nav_windowing_target /= 0_int32) call nav_update_windowing_overlay(ctx)
   if (ctx%nav_window > 0_int32 .and. ui_nav_move_request_but_no_result_yet(ctx) .and. &
       iand(ctx%nav_move_flags, UI_NAV_MOVE_WRAP_MASK) /= 0_int32 .and. &
       iand(ctx%nav_move_flags, UI_NAV_MOVE_FORWARDED) == 0_int32) call nav_update_create_wrapping_request(ctx)
   endsubroutine ui_nav_end_frame

   ! helpers

   pure subroutine set_scroll(win, axis, v)
   !< `SetScrollX/Y(window, v)`: a window's scroll target on an axis.
   type(ui_window), intent(inout) :: win  !< Window.
   integer(int32),  intent(in)    :: axis !< Axis (1: x, 2: y).
   real(c_float),   intent(in)    :: v    !< Scroll [pixels].

   win%scroll_target(axis) = v
   win%scroll_target_center_ratio(axis) = 0.0_c_float
   win%scroll_target_edge_snap_dist(axis) = 0.0_c_float
   endsubroutine set_scroll

   pure function rect_is_inverted(r) result(yes)
   !< `ImRect::IsInverted()`.
   real(c_float), intent(in) :: r(4) !< Rect.
   logical                   :: yes  !< Inverted.

   yes = r(1) > r(3) .or. r(2) > r(4)
   endfunction rect_is_inverted

   pure function rect_contains_rect(r, b) result(yes)
   !< `ImRect::Contains(ImRect)`.
   real(c_float), intent(in) :: r(4) !< Rect.
   real(c_float), intent(in) :: b(4) !< Rect contained.
   logical                   :: yes  !< Contained.

   yes = b(1) >= r(1) .and. b(2) >= r(2) .and. b(3) <= r(3) .and. b(4) <= r(4)
   endfunction rect_contains_rect

   function nav_result(ctx, sel) result(res)
   !< A result by its selector (1: local, 2: other, 3: the tabbing's first, 4: local visible).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: sel !< Selector.
   type(ui_nav_item)            :: res !< Result.

   select case (sel)
   case (1_int32)
      res = ctx%nav_move_result_local
   case (2_int32)
      res = ctx%nav_move_result_other
   case (3_int32)
      res = ctx%nav_tabbing_result_first
   case default
      res = ctx%nav_move_result_local_visible
   endselect
   endfunction nav_result

   ! the move request's result

   subroutine nav_move_request_apply_result(ctx)
   !< `NavMoveRequestApplyResult()`: the previous frame's move request applied (see the module's documentation).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32)                  :: sel  !< Result selected (0: none; `nav_result`'s selectors).
   integer(int32)                  :: axis !< The move's axis (1: x, 2: y).
   integer(int32)                  :: rw   !< The focused window's navigation root.
   type(ui_nav_item)               :: res  !< Result.
   type(ui_nav_item)               :: oth  !< The other result.
   real(c_float)                   :: d(2) !< Scroll's change.
   real(c_float)                   :: pref(2) !< Preferred scoring position.

   sel = 0_int32
   if (ctx%nav_move_result_local%id /= 0_int32) then
      sel = 1_int32
   elseif (ctx%nav_move_result_other%id /= 0_int32) then
      sel = 2_int32
   endif
   if (iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_TABBING) /= 0_int32 .and. sel == 0_int32) then
      if ((ctx%nav_tabbing_counter == 1_int32 .or. ctx%nav_tabbing_dir == 0_int32) .and. &
          ctx%nav_tabbing_result_first%id /= 0_int32) sel = 3_int32
   endif
   axis = 1_int32
   if (ctx%nav_move_dir == ImGuiDir_Up .or. ctx%nav_move_dir == ImGuiDir_Down) axis = 2_int32
   if (sel == 0_int32) then
      if (iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_TABBING) /= 0_int32) &
         ctx%nav_move_flags = ior(ctx%nav_move_flags, UI_NAV_MOVE_NO_SET_NAV_CURSOR_VISIBLE)
      if (ctx%nav_id /= 0_int32 .and. iand(ctx%nav_move_flags, UI_NAV_MOVE_NO_SET_NAV_CURSOR_VISIBLE) == 0_int32) &
         call ui_set_nav_cursor_visible_after_move(ctx)
      call ui_nav_clear_preferred_pos_for_axis(ctx, axis)
      return
   endif
   if (iand(ctx%nav_move_flags, UI_NAV_MOVE_ALSO_SCORE_VISIBLE_SET) /= 0_int32) then
      if (ctx%nav_move_result_local_visible%id /= 0_int32 .and. ctx%nav_move_result_local_visible%id /= ctx%nav_id) &
         sel = 4_int32
   endif
   res = nav_result(ctx, sel)
   oth = ctx%nav_move_result_other
   if (sel /= 2_int32 .and. oth%id /= 0_int32) then ! entering a flattened child from outside: the better of the two
      if (ctx%windows(oth%window)%parent == ctx%nav_window) then
         if (oth%dist_box < res%dist_box .or. (oth%dist_box == res%dist_box .and. oth%dist_center < res%dist_center)) &
            res = oth
      endif
   endif
   if (ctx%nav_layer == UI_LAYER_MAIN) then
      d = ui_scroll_to_rect_ex(ctx, res%window, ui_window_rect_rel_to_abs(ctx%windows(res%window), res%rect_rel), &
                               ctx%nav_move_scroll_flags)
      if (iand(ctx%nav_move_flags, UI_NAV_MOVE_SCROLL_TO_EDGE_Y) /= 0_int32) then
         if (ctx%nav_move_dir == ImGuiDir_Up) then
            call set_scroll(ctx%windows(res%window), 2_int32, ctx%windows(res%window)%scroll_max(2))
         else
            call set_scroll(ctx%windows(res%window), 2_int32, 0.0_c_float)
         endif
      endif
   endif
   if (ctx%nav_window /= res%window) then
      ctx%nav_window = res%window
      ctx%nav_last_valid_selection_user_data = UI_SEL_INVALID
   endif
   if (ctx%active_id /= res%id .and. iand(ctx%nav_move_flags, UI_NAV_MOVE_NO_CLEAR_ACTIVE_ID) == 0_int32) &
      call ui_clear_active_id(ctx)
   if ((ctx%nav_id /= res%id .or. iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_PAGE_MOVE) /= 0_int32) .and. &
       iand(ctx%nav_move_flags, UI_NAV_MOVE_NO_SELECT) == 0_int32) then
      ctx%nav_just_moved_from_focus_scope_id = ctx%nav_focus_scope_id
      ctx%nav_just_moved_to_id = res%id
      ctx%nav_just_moved_to_focus_scope_id = res%focus_scope_id
      ctx%nav_just_moved_to_key_mods = ctx%nav_move_key_mods
      ctx%nav_just_moved_to_is_tabbing = iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_TABBING) /= 0_int32
      ctx%nav_just_moved_to_is_init = .false.
      ctx%nav_just_moved_to_has_selection_data = iand(res%item_flags, ImGuiItemFlags_HasSelectionUserData) /= 0_int32
   endif
   rw = ctx%windows(ctx%nav_window)%root_nav
   pref = ctx%windows(rw)%nav_preferred_scoring_pos_rel(:, ctx%nav_layer)
   call ui_set_nav_id(ctx, res%id, (ctx%nav_layer), res%focus_scope_id, res%rect_rel) ! a copy: it sets the layer
   if (res%selection_user_data /= UI_SEL_INVALID) ctx%nav_last_valid_selection_user_data = res%selection_user_data
   if (iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_TABBING) == 0_int32) then ! the preferred position kept for the axis
      pref(axis) = (res%rect_rel(axis) + res%rect_rel(axis + 2_int32)) * 0.5_c_float
      ctx%windows(rw)%nav_preferred_scoring_pos_rel(:, ctx%nav_layer) = pref
   endif
   if (iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_TABBING) /= 0_int32 .and. &
       iand(res%item_flags, ImGuiItemFlags_Inputable) == 0_int32) &
      ctx%nav_move_flags = iand(ctx%nav_move_flags, not(UI_NAV_MOVE_ACTIVATE))
   if (iand(ctx%nav_move_flags, UI_NAV_MOVE_ACTIVATE) /= 0_int32) then
      ctx%nav_next_activate_id = res%id
      ctx%nav_next_activate_flags = 0_int32
      if (iand(ctx%nav_move_flags, UI_NAV_MOVE_FOCUS_API) /= 0_int32) &
         ctx%nav_next_activate_flags = ior(ctx%nav_next_activate_flags, UI_ACTIVATE_FROM_FOCUS_API)
      if (iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_TABBING) /= 0_int32) &
         ctx%nav_next_activate_flags = ior(ctx%nav_next_activate_flags, ior(ior(UI_ACTIVATE_PREFER_INPUT, &
                                           UI_ACTIVATE_TRY_TO_PRESERVE_STATE), UI_ACTIVATE_FROM_TABBING))
   endif
   if (iand(ctx%nav_move_flags, UI_NAV_MOVE_NO_SET_NAV_CURSOR_VISIBLE) == 0_int32) &
      call ui_set_nav_cursor_visible_after_move(ctx)
   endsubroutine nav_move_request_apply_result

   ! the move and tabbing requests

   subroutine nav_update_create_move_request(ctx)
   !< `NavUpdateCreateMoveRequest()`: the arrows (or a forwarded request, or PageUp/PageDown/Home/End) as a move request,
   !< its scoring rect (the focused item's, biased toward the preferred position on the other axis).
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32)                  :: w        !< Focused window.
   integer(int32)                  :: rep      !< Repeat flags.
   real(c_float)                   :: page_y   !< PageUp/PageDown's offset of the scoring rect [pixels].
   real(c_float)                   :: sr(4)    !< Scoring rect.
   real(c_float)                   :: rel(4)   !< The focused item's rect, relative.
   real(c_float)                   :: pref(2)  !< Preferred scoring position.
   integer(int32)                  :: rw       !< The focused window's navigation root.

   w = ctx%nav_window
   if (.not. (ctx%nav_move_forward_to_next_frame .and. w > 0_int32)) then
      ctx%nav_move_dir = ImGuiDir_None
      ctx%nav_move_flags = 0_int32
      ctx%nav_move_scroll_flags = 0_int32
      if (w > 0_int32 .and. ctx%nav_windowing_target == 0_int32) then
         if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoNavInputs) == 0_int32 .and. ctx%config_nav_enabled) then
            rep = ior(int(ImGuiInputFlags_Repeat, int32), UI_INPUT_REPEAT_RATE_NAV_MOVE)
            if (.not. ui_is_active_id_using_nav_dir(ctx, int(ImGuiDir_Left, int32))) then
               if (ui_is_key_pressed_ex(ctx, int(ImGuiKey_LeftArrow, int32), rep, UI_OWNER_NONE)) &
                  ctx%nav_move_dir = ImGuiDir_Left
            endif
            if (.not. ui_is_active_id_using_nav_dir(ctx, int(ImGuiDir_Right, int32))) then
               if (ui_is_key_pressed_ex(ctx, int(ImGuiKey_RightArrow, int32), rep, UI_OWNER_NONE)) &
                  ctx%nav_move_dir = ImGuiDir_Right
            endif
            if (.not. ui_is_active_id_using_nav_dir(ctx, int(ImGuiDir_Up, int32))) then
               if (ui_is_key_pressed_ex(ctx, int(ImGuiKey_UpArrow, int32), rep, UI_OWNER_NONE)) &
                  ctx%nav_move_dir = ImGuiDir_Up
            endif
            if (.not. ui_is_active_id_using_nav_dir(ctx, int(ImGuiDir_Down, int32))) then
               if (ui_is_key_pressed_ex(ctx, int(ImGuiKey_DownArrow, int32), rep, UI_OWNER_NONE)) &
                  ctx%nav_move_dir = ImGuiDir_Down
            endif
         endif
      endif
      ctx%nav_move_clip_dir = ctx%nav_move_dir
      ctx%nav_scoring_no_clip_rect = [FLT_MAX, FLT_MAX, -FLT_MAX, -FLT_MAX]
   endif
   page_y = 0.0_c_float
   if (w > 0_int32 .and. ctx%nav_move_dir == ImGuiDir_None .and. ctx%config_nav_enabled) &
      page_y = nav_update_page_up_page_down(ctx)
   ctx%nav_move_forward_to_next_frame = .false.
   if (ctx%nav_move_dir /= ImGuiDir_None) & ! copies: the request is set from them
      call ui_nav_move_request_submit(ctx, (ctx%nav_move_dir), (ctx%nav_move_clip_dir), (ctx%nav_move_flags), &
                                      (ctx%nav_move_scroll_flags))
   if (ctx%nav_move_submitted .and. ctx%nav_id == 0_int32) then ! a move from nothing: the init request as a fallback
      ctx%nav_init_request = .true.
      ctx%nav_init_request_from_move = .true.
      ctx%nav_init_result_id = 0_int32
      if (ctx%config_nav_cursor_visible_auto) ctx%nav_cursor_visible = .true.
   endif
   sr = 0.0_c_float
   if (w > 0_int32) then
      rel = ctx%windows(w)%nav_rect_rel(:, ctx%nav_layer)
      if (rect_is_inverted(rel)) rel = 0.0_c_float
      sr = ui_window_rect_rel_to_abs(ctx%windows(w), rel)
      if (iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_PAGE_MOVE) /= 0_int32) then
         if (rect_contains_rect(ctx%windows(w)%inner_rect, sr)) &
            ctx%nav_move_flags = ior(ctx%nav_move_flags, UI_NAV_MOVE_ALSO_SCORE_VISIBLE_SET)
         ctx%nav_scoring_no_clip_rect = sr
         sr(2) = sr(2) + page_y
         sr(4) = sr(4) + page_y
         ctx%nav_scoring_no_clip_rect(1:2) = min(ctx%nav_scoring_no_clip_rect(1:2), sr(1:2))
         ctx%nav_scoring_no_clip_rect(3:4) = max(ctx%nav_scoring_no_clip_rect(3:4), sr(3:4))
      endif
      if (ctx%nav_move_submitted) then
         rw = ctx%windows(w)%root_nav
         pref = ctx%windows(rw)%nav_preferred_scoring_pos_rel(:, ctx%nav_layer)
         call nav_bias_scoring_rect(ctx, sr, pref, ctx%nav_move_dir, ctx%nav_move_flags)
         ctx%windows(rw)%nav_preferred_scoring_pos_rel(:, ctx%nav_layer) = pref
      endif
   endif
   ctx%nav_scoring_rect = sr
   endsubroutine nav_update_create_move_request

   subroutine nav_bias_scoring_rect(ctx, r, pref, move_dir, move_flags)
   !< `NavBiasScoringRect(r, preferred_pos_rel, move_dir, move_flags)`: the preferred position set on departure (left,
   !< and the centre in y) when missing; the scoring rect flattened onto it on the axis across the move.
   type(ui_context), intent(in)    :: ctx        !< Context.
   real(c_float),    intent(inout) :: r(4)       !< Scoring rect.
   real(c_float),    intent(inout) :: pref(2)    !< Preferred position, relative.
   integer(int32),   intent(in)    :: move_dir   !< Direction.
   integer(int32),   intent(in)    :: move_flags !< `UI_NAV_MOVE_*` flags.
   real(c_float)                   :: off(2)     !< Relative to absolute.

   off = ctx%windows(ctx%nav_window)%cursor_start_pos
   if (iand(move_flags, UI_NAV_MOVE_FORWARDED) == 0_int32) then
      if (pref(1) == FLT_MAX) pref(1) = im_min(r(1) + 1.0_c_float, r(3)) - off(1)
      if (pref(2) == FLT_MAX) pref(2) = (r(2) + r(4)) * 0.5_c_float - off(2)
   endif
   if ((move_dir == ImGuiDir_Up .or. move_dir == ImGuiDir_Down) .and. pref(1) /= FLT_MAX) then
      r(1) = pref(1) + off(1)
      r(3) = r(1)
   elseif ((move_dir == ImGuiDir_Left .or. move_dir == ImGuiDir_Right) .and. pref(2) /= FLT_MAX) then
      r(2) = pref(2) + off(2)
      r(4) = r(2)
   endif
   endsubroutine nav_bias_scoring_rect

   subroutine nav_update_create_tabbing_request(ctx)
   !< `NavUpdateCreateTabbingRequest()`: Tab (forward, or from nothing to the first item) and Shift+Tab (backward).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: w      !< Focused window.
   integer(int32)                  :: scroll !< Scroll flags.
   integer(int32)                  :: clip   !< Clipping direction.

   w = ctx%nav_window
   if (w == 0_int32 .or. ctx%nav_windowing_target /= 0_int32 .or. .not. ctx%config_nav_enable_tabbing) return
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoNavInputs) /= 0_int32) return
   if (.not. ui_is_key_pressed_ex(ctx, int(ImGuiKey_Tab, int32), int(ImGuiInputFlags_Repeat, int32), UI_OWNER_NONE)) return
   if (ctx%io%key_ctrl .or. ctx%io%key_alt) return
   if (ctx%io%key_shift) then
      ctx%nav_tabbing_dir = -1_int32
   elseif (ctx%config_nav_enabled) then
      ctx%nav_tabbing_dir = merge(0_int32, 1_int32, .not. ctx%nav_cursor_visible .and. ctx%active_id == 0_int32)
   else
      ctx%nav_tabbing_dir = merge(0_int32, 1_int32, ctx%active_id == 0_int32)
   endif
   scroll = ior(UI_SCROLL_KEEP_VISIBLE_EDGE_X, UI_SCROLL_KEEP_VISIBLE_EDGE_Y)
   if (ctx%windows(w)%appearing) scroll = ior(UI_SCROLL_KEEP_VISIBLE_EDGE_X, UI_SCROLL_ALWAYS_CENTER_Y)
   clip = ImGuiDir_Down
   if (ctx%nav_tabbing_dir < 0_int32) clip = ImGuiDir_Up
   call ui_nav_move_request_submit(ctx, int(ImGuiDir_None, int32), clip, ior(UI_NAV_MOVE_IS_TABBING, UI_NAV_MOVE_ACTIVATE), &
                                   scroll)
   ctx%nav_tabbing_counter = -1_int32
   endsubroutine nav_update_create_tabbing_request

   function nav_update_page_up_page_down(ctx) result(offset_y)
   !< `NavUpdatePageUpPageDown()`: PageUp/PageDown as a move from the focused item offset by a page (the last item
   !< landed on), Home/End as a move from the contents' top/bottom; a window without items scrolled instead.
   type(ui_context), intent(inout) :: ctx      !< Context.
   real(c_float)                   :: offset_y !< The scoring rect's offset [pixels].
   integer(int32)                  :: w        !< Focused window.
   logical                         :: up, dn   !< PageUp, PageDown held.
   logical                         :: home, en !< Home, End pressed.
   real(c_float)                   :: page     !< A page [pixels].
   integer(int32)                  :: rep      !< Repeat flags.
   real(c_float)                   :: r(4)     !< The focused item's rect, relative.
   real(c_float)                   :: inner_h  !< The window's inner height [pixels].

   offset_y = 0.0_c_float
   w = ctx%nav_window
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoNavInputs) /= 0_int32 .or. ctx%nav_windowing_target /= 0_int32) return
   rep = int(ImGuiInputFlags_Repeat, int32)
   up = ui_is_key_down_ex(ctx, int(ImGuiKey_PageUp, int32), UI_OWNER_NONE)
   dn = ui_is_key_down_ex(ctx, int(ImGuiKey_PageDown, int32), UI_OWNER_NONE)
   home = ui_is_key_pressed_ex(ctx, int(ImGuiKey_Home, int32), rep, UI_OWNER_NONE)
   en = ui_is_key_pressed_ex(ctx, int(ImGuiKey_End, int32), rep, UI_OWNER_NONE)
   if ((up .eqv. dn) .and. (home .eqv. en)) return
   if (ctx%nav_layer /= UI_LAYER_MAIN) call ui_nav_restore_layer(ctx, UI_LAYER_MAIN)
   if (iand(ctx%windows(w)%nav_layers_active_mask, ishft(1_int32, UI_LAYER_MAIN)) == 0_int32 .and. &
       ctx%windows(w)%nav_window_has_scroll_y) then ! a window without items: scrolled
      inner_h = ctx%windows(w)%inner_rect(4) - ctx%windows(w)%inner_rect(2)
      if (ui_is_key_pressed_ex(ctx, int(ImGuiKey_PageUp, int32), rep, UI_OWNER_NONE)) then
         call set_scroll(ctx%windows(w), 2_int32, ctx%windows(w)%scroll(2) - inner_h)
      elseif (ui_is_key_pressed_ex(ctx, int(ImGuiKey_PageDown, int32), rep, UI_OWNER_NONE)) then
         call set_scroll(ctx%windows(w), 2_int32, ctx%windows(w)%scroll(2) + inner_h)
      elseif (home) then
         call set_scroll(ctx%windows(w), 2_int32, 0.0_c_float)
      elseif (en) then
         call set_scroll(ctx%windows(w), 2_int32, ctx%windows(w)%scroll_max(2))
      endif
   else
      r = ctx%windows(w)%nav_rect_rel(:, ctx%nav_layer)
      page = im_max(0.0_c_float, (ctx%windows(w)%inner_rect(4) - ctx%windows(w)%inner_rect(2)) - &
                    ctx%windows(w)%font_ref_size * 1.0_c_float + (r(4) - r(2)))
      if (ui_is_key_pressed_ex(ctx, int(ImGuiKey_PageUp, int32), rep)) then
         offset_y = -page
         ctx%nav_move_dir = ImGuiDir_Down ! the scoring rect offset up, moving down (landing on the last item)
         ctx%nav_move_clip_dir = ImGuiDir_Up
         ctx%nav_move_flags = ior(UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID, UI_NAV_MOVE_IS_PAGE_MOVE)
      elseif (ui_is_key_pressed_ex(ctx, int(ImGuiKey_PageDown, int32), rep)) then
         offset_y = page
         ctx%nav_move_dir = ImGuiDir_Up
         ctx%nav_move_clip_dir = ImGuiDir_Down
         ctx%nav_move_flags = ior(UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID, UI_NAV_MOVE_IS_PAGE_MOVE)
      elseif (home) then
         r(2) = 0.0_c_float
         r(4) = 0.0_c_float
         if (rect_is_inverted(r)) then
            r(1) = 0.0_c_float
            r(3) = 0.0_c_float
         endif
         ctx%nav_move_dir = ImGuiDir_Down
         ctx%nav_move_flags = ior(UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID, UI_NAV_MOVE_SCROLL_TO_EDGE_Y)
      elseif (en) then
         r(2) = ctx%windows(w)%content_size(2)
         r(4) = ctx%windows(w)%content_size(2)
         if (rect_is_inverted(r)) then
            r(1) = 0.0_c_float
            r(3) = 0.0_c_float
         endif
         ctx%nav_move_dir = ImGuiDir_Up
         ctx%nav_move_flags = ior(UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID, UI_NAV_MOVE_SCROLL_TO_EDGE_Y)
      endif
      ctx%windows(w)%nav_rect_rel(:, ctx%nav_layer) = r
   endif
   endfunction nav_update_page_up_page_down

   subroutine nav_update_create_wrapping_request(ctx)
   !< `NavUpdateCreateWrappingRequest()`: a move that found nothing restarted next frame from the window's other side
   !< (Loop), on the previous or next row or column (Wrap).
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32)                  :: w        !< Focused window.
   integer(int32)                  :: clip     !< Clipping direction.
   integer(int32)                  :: f        !< The move's flags.
   real(c_float)                   :: bb(4)    !< The focused item's rect, relative.
   real(c_float)                   :: wrap(2)  !< The size wrapped around.
   real(c_float)                   :: h        !< Its height or width.
   logical                         :: forward  !< Forwarded.

   w = ctx%nav_window
   forward = .false.
   bb = ctx%windows(w)%nav_rect_rel(:, ctx%nav_layer)
   clip = ctx%nav_move_dir
   f = ctx%nav_move_flags
   if (ctx%nav_layer == UI_LAYER_MENU) then
      wrap = ctx%windows(w)%size
   else
      wrap = ctx%windows(w)%content_size + ctx%windows(w)%window_padding
   endif
   if (ctx%nav_move_dir == ImGuiDir_Left .and. iand(f, ior(UI_NAV_MOVE_WRAP_X, UI_NAV_MOVE_LOOP_X)) /= 0_int32) then
      bb(1) = wrap(1)
      bb(3) = wrap(1)
      if (iand(f, UI_NAV_MOVE_WRAP_X) /= 0_int32) then ! the previous row
         h = bb(4) - bb(2)
         bb(2) = bb(2) - h
         bb(4) = bb(4) - h
         clip = ImGuiDir_Up
      endif
      forward = .true.
   endif
   if (ctx%nav_move_dir == ImGuiDir_Right .and. iand(f, ior(UI_NAV_MOVE_WRAP_X, UI_NAV_MOVE_LOOP_X)) /= 0_int32) then
      bb(1) = -ctx%windows(w)%window_padding(1)
      bb(3) = bb(1)
      if (iand(f, UI_NAV_MOVE_WRAP_X) /= 0_int32) then ! the next row
         h = bb(4) - bb(2)
         bb(2) = bb(2) + h
         bb(4) = bb(4) + h
         clip = ImGuiDir_Down
      endif
      forward = .true.
   endif
   if (ctx%nav_move_dir == ImGuiDir_Up .and. iand(f, ior(UI_NAV_MOVE_WRAP_Y, UI_NAV_MOVE_LOOP_Y)) /= 0_int32) then
      bb(2) = wrap(2)
      bb(4) = wrap(2)
      if (iand(f, UI_NAV_MOVE_WRAP_Y) /= 0_int32) then ! the previous column
         h = bb(3) - bb(1)
         bb(1) = bb(1) - h
         bb(3) = bb(3) - h
         clip = ImGuiDir_Left
      endif
      forward = .true.
   endif
   if (ctx%nav_move_dir == ImGuiDir_Down .and. iand(f, ior(UI_NAV_MOVE_WRAP_Y, UI_NAV_MOVE_LOOP_Y)) /= 0_int32) then
      bb(2) = -ctx%windows(w)%window_padding(2)
      bb(4) = bb(2)
      if (iand(f, UI_NAV_MOVE_WRAP_Y) /= 0_int32) then ! the next column
         h = bb(3) - bb(1)
         bb(1) = bb(1) + h
         bb(3) = bb(3) + h
         clip = ImGuiDir_Right
      endif
      forward = .true.
   endif
   if (.not. forward) return
   ctx%windows(w)%nav_rect_rel(:, ctx%nav_layer) = bb
   call ui_nav_clear_preferred_pos_for_axis(ctx, 1_int32)
   call ui_nav_clear_preferred_pos_for_axis(ctx, 2_int32)
   call ui_nav_move_request_forward(ctx, (ctx%nav_move_dir), clip, f, (ctx%nav_move_scroll_flags)) ! copies: it sets
   endsubroutine nav_update_create_wrapping_request

   ! Escape, the context menu key

   subroutine nav_update_cancel_request(ctx)
   !< `NavUpdateCancelRequest()`: Escape clears the active item, else leaves the menu layer, else leaves a child window
   !< to its parent, else closes the top popup (not a modal), else forgets the focused item.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: child  !< Child window left.
   integer(int32)                  :: parent !< Its parent.
   integer(int32)                  :: nw     !< Focused window.
   integer(int32)                  :: top    !< The top popup's window.

   if (.not. ctx%config_nav_enabled) return
   if (.not. ui_is_key_pressed_ex(ctx, int(ImGuiKey_Escape, int32), 0_int32, UI_OWNER_NONE)) return
   nw = ctx%nav_window
   if (ctx%active_id /= 0_int32) then
      call ui_clear_active_id(ctx)
      return
   endif
   if (ctx%nav_layer /= UI_LAYER_MAIN) then
      call ui_nav_restore_layer(ctx, UI_LAYER_MAIN)
      call ui_set_nav_cursor_visible_after_move(ctx)
      return
   endif
   if (nw > 0_int32) then
      child = ctx%windows(nw)%root_nav
      if (nw /= ctx%windows(nw)%root .and. iand(ctx%windows(child)%flags, ImGuiWindowFlags_Popup) == 0_int32 .and. &
          ctx%windows(child)%parent > 0_int32) then
         parent = ctx%windows(child)%parent
         call ui_focus_window(ctx, parent)
         call ui_set_nav_id(ctx, ctx%windows(child)%child_id, UI_LAYER_MAIN, 0_int32, &
                            ui_window_rect_abs_to_rel(ctx%windows(parent), ui_window_rect(ctx%windows(child))))
         call ui_set_nav_cursor_visible_after_move(ctx)
         return
      endif
   endif
   if (ctx%n_open_popups > 0_int32) then
      top = ctx%open_popups(ctx%n_open_popups)%window
      if (top > 0_int32) then
         if (iand(ctx%windows(top)%flags, ImGuiWindowFlags_Modal) == 0_int32) then
            call ui_close_popup_to_level(ctx, ctx%n_open_popups - 1_int32, .true.)
            return
         endif
      endif
   endif
   if (ctx%config_nav_escape_clear_focus_item .or. ctx%config_nav_escape_clear_focus_window) then
      if (nw > 0_int32) then
         if (iand(ctx%windows(nw)%flags, ImGuiWindowFlags_Popup) /= 0_int32) ctx%windows(nw)%nav_last_ids(0) = 0_int32
      endif
      ctx%nav_id = 0_int32
   endif
   if (ctx%config_nav_escape_clear_focus_window) call ui_focus_window(ctx, 0_int32)
   endsubroutine nav_update_cancel_request

   subroutine nav_update_context_menu_request(ctx)
   !< `NavUpdateContextMenuRequest()`: the Menu key (released) or Shift+F10 asks the focused item (or window) for its
   !< context menu.
   type(ui_context), intent(inout) :: ctx     !< Context.
   logical                         :: request !< Asked.

   ctx%nav_open_context_menu_item_id = 0_int32
   ctx%nav_open_context_menu_window_id = 0_int32
   if (.not. ctx%config_nav_enabled .or. ctx%nav_window == 0_int32) return
   request = ui_is_key_released_ex(ctx, int(ImGuiKey_Menu, int32), UI_OWNER_NONE)
   if (.not. request) request = ui_is_key_pressed_ex(ctx, int(ImGuiKey_F10, int32), 0_int32, UI_OWNER_NONE) .and. &
                                ctx%io%key_mods == ImGuiMod_Shift
   if (.not. request) return
   ctx%nav_open_context_menu_item_id = ctx%nav_id
   ctx%nav_open_context_menu_window_id = ctx%windows(ctx%nav_window)%id
   if (ctx%nav_id == ui_window_get_id(ctx%windows(ctx%nav_window), '#CLOSE') .or. &
       ctx%nav_id == ui_window_get_id(ctx%windows(ctx%nav_window), '#COLLAPSE')) &
      ctx%nav_open_context_menu_item_id = ctx%windows(ctx%nav_window)%move_id
   ctx%nav_input_source = UI_INPUT_SOURCE_KEYBOARD
   call ui_set_nav_cursor_visible_after_move(ctx)
   endsubroutine nav_update_context_menu_request

   ! Ctrl+Tab, Alt

   function find_window_nav_focusable(ctx, i_start, i_stop, dir) result(w)
   !< `FindWindowNavFocusable(i_start, i_stop, dir)` over the focus order (1-based indices; 0: none).
   type(ui_context), intent(in) :: ctx     !< Context.
   integer(int32),   intent(in) :: i_start !< First index.
   integer(int32),   intent(in) :: i_stop  !< Index not reached.
   integer(int32),   intent(in) :: dir     !< Step (+1, -1).
   integer(int32)               :: w       !< Window found.
   integer(int32)               :: i       !< Index.

   w = 0_int32
   i = i_start
   do while (i >= 1_int32 .and. i <= ctx%n_focus .and. i /= i_stop)
      if (ui_is_window_nav_focusable(ctx, ctx%focus(i))) then
         w = ctx%focus(i)
         return
      endif
      i = i + dir
   enddo
   endfunction find_window_nav_focusable

   subroutine nav_update_windowing_target(ctx, focus_change_dir)
   !< `NavUpdateWindowingTarget(focus_change_dir)`: Ctrl+Tab's target moved along the focus order, wrapping.
   type(ui_context), intent(inout) :: ctx              !< Context.
   integer(int32),   intent(in)    :: focus_change_dir !< Step (+1, -1).
   integer(int32)                  :: cur              !< The target's index.
   integer(int32)                  :: t                !< New target.

   if (iand(ctx%windows(ctx%nav_windowing_target)%flags, ImGuiWindowFlags_Modal) /= 0_int32) return
   cur = ctx%windows(ctx%nav_windowing_target)%focus_order
   t = find_window_nav_focusable(ctx, cur + focus_change_dir, -huge(1_int32), focus_change_dir)
   if (t == 0_int32) then
      if (focus_change_dir < 0_int32) then
         t = find_window_nav_focusable(ctx, ctx%n_focus, cur, focus_change_dir)
      else
         t = find_window_nav_focusable(ctx, 1_int32, cur, focus_change_dir)
      endif
   endif
   if (t /= 0_int32) then
      ctx%nav_windowing_target = t
      ctx%nav_windowing_target_anim = t
      ctx%nav_windowing_accum_delta_pos = 0.0_c_float
      ctx%nav_windowing_accum_delta_size = 0.0_c_float
   endif
   ctx%nav_windowing_toggle_layer = .false.
   endsubroutine nav_update_windowing_target

   subroutine nav_update_windowing_apply_focus(ctx, apply_w)
   !< `NavUpdateWindowingApplyFocus(apply_focus_window)`: Ctrl+Tab's target focused (its child last focused), the list
   !< closed.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: apply_w !< Window to focus.
   integer(int32)                  :: w       !< Window focused.
   logical                         :: same    !< Already the focused root.

   same = .false.
   if (ctx%nav_window > 0_int32) same = apply_w == ctx%windows(ctx%nav_window)%root
   if (.not. same) then
      call ui_clear_active_id(ctx)
      call ui_set_nav_cursor_visible_after_move(ctx)
      call ui_close_popups_over_window(ctx, apply_w, .false.)
      call ui_focus_window(ctx, apply_w, UI_FOCUS_RESTORE_CHILD)
      w = ctx%nav_window
      if (ctx%windows(w)%nav_last_ids(0) == 0_int32) call ui_nav_init_window(ctx, w, .false.)
      if (ctx%windows(w)%nav_layers_active_mask_next == ishft(1_int32, UI_LAYER_MENU)) ctx%nav_layer = UI_LAYER_MENU
   endif
   ctx%nav_windowing_target = 0_int32
   endsubroutine nav_update_windowing_apply_focus

   subroutine nav_update_windowing(ctx)
   !< `NavUpdateWindowing()`, the keyboard's: Ctrl+Tab (Ctrl+Shift+Tab) starts or steps the window list, releasing Ctrl
   !< focuses the target, arrows move it; Alt pressed then released toggles the menu layer.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32)                  :: apply_w    !< Window to focus.
   logical                         :: toggle     !< Toggle the layer.
   logical                         :: allow      !< No modal open.
   integer(int32)                  :: owner      !< `##NavUpdateWindowing`.
   logical                         :: next, prev !< Ctrl+Tab, Ctrl+Shift+Tab.
   logical                         :: start      !< Start the list.
   logical                         :: from_null  !< Started without a focused window.
   logical                         :: layer_start !< Alt pressed this frame.
   integer(int32)                  :: shared     !< The modifiers both chords hold.
   integer(int32)                  :: w, nnw, old !< Windows.
   integer(int32)                  :: new_layer  !< Layer toggled to.
   integer(int32)                  :: k          !< Counter.
   integer(int32)                  :: toggle_keys(2) !< Alt keys.
   integer(int32)                  :: flags      !< Shortcut flags.
   real(c_float)                   :: mv(2)      !< Arrows' magnitude.
   real(c_float)                   :: step       !< Move step [pixels].
   real(c_float)                   :: acc(2)     !< Accumulated move, truncated.

   apply_w = 0_int32
   toggle = .false.
   allow = ui_get_top_most_popup_modal(ctx) == 0_int32
   if (.not. allow) ctx%nav_windowing_target = 0_int32
   if (ctx%nav_windowing_target_anim /= 0_int32 .and. ctx%nav_windowing_target == 0_int32) then ! fade out
      ctx%nav_windowing_highlight_alpha = im_max(ctx%nav_windowing_highlight_alpha - ctx%io%delta_time * 10.0_c_float, &
                                                 0.0_c_float)
      if (ctx%dim_bg_ratio <= 0.0_c_float .and. ctx%nav_windowing_highlight_alpha <= 0.0_c_float) &
         ctx%nav_windowing_target_anim = 0_int32
   endif
   owner = ui_hash_str('##NavUpdateWindowing', 0_int32)
   flags = ior(int(ImGuiInputFlags_Repeat, int32), int(ImGuiInputFlags_RouteAlways, int32))
   next = .false.
   prev = .false.
   if (allow .and. ctx%config_nav_windowing_key_next /= 0_int32) &
      next = ui_shortcut(ctx, ctx%config_nav_windowing_key_next, flags, owner)
   if (allow .and. ctx%config_nav_windowing_key_prev /= 0_int32) &
      prev = ui_shortcut(ctx, ctx%config_nav_windowing_key_prev, flags, owner)
   start = allow .and. ctx%nav_windowing_target == 0_int32 .and. (next .or. prev)
   from_null = .false.
   if (start) then
      w = 0_int32
      if (ctx%nav_window > 0_int32) then
         if (ui_is_window_nav_focusable(ctx, ctx%nav_window)) w = ctx%nav_window
      endif
      if (w == 0_int32) w = find_window_nav_focusable(ctx, ctx%n_focus, -huge(1_int32), -1_int32)
      if (w > 0_int32) then
         ctx%nav_windowing_target = ctx%windows(w)%root
         ctx%nav_windowing_target_anim = ctx%windows(w)%root
         ctx%nav_windowing_timer = 0.0_c_float
         ctx%nav_windowing_highlight_alpha = 0.0_c_float
         ctx%nav_windowing_accum_delta_pos = 0.0_c_float
         ctx%nav_windowing_accum_delta_size = 0.0_c_float
         ctx%nav_windowing_input_source = UI_INPUT_SOURCE_KEYBOARD
         ctx%nav_input_source = UI_INPUT_SOURCE_KEYBOARD
         if (ctx%nav_window == 0_int32) from_null = .true.
         call ui_key_set_owners_for_chord(ctx, iand(ior(ctx%config_nav_windowing_key_next, &
                                                        ctx%config_nav_windowing_key_prev), int(ImGuiMod_Mask_, int32)), owner)
      endif
   endif
   ! keyboard: focus
   if (ctx%nav_windowing_target /= 0_int32 .and. ctx%nav_windowing_input_source == UI_INPUT_SOURCE_KEYBOARD) then
      shared = iand(iand(merge(ctx%config_nav_windowing_key_next, int(ImGuiMod_Mask_, int32), &
                               ctx%config_nav_windowing_key_next /= 0_int32), &
                         merge(ctx%config_nav_windowing_key_prev, int(ImGuiMod_Mask_, int32), &
                               ctx%config_nav_windowing_key_prev /= 0_int32)), int(ImGuiMod_Mask_, int32))
      ctx%nav_windowing_timer = ctx%nav_windowing_timer + ctx%io%delta_time
      ctx%nav_windowing_highlight_alpha = im_max(ctx%nav_windowing_highlight_alpha, &
         im_saturate((ctx%nav_windowing_timer - NAV_WINDOWING_HIGHLIGHT_DELAY) / 0.05_c_float))
      if ((next .or. prev) .and. .not. from_null) then
         call nav_update_windowing_target(ctx, merge(-1_int32, 1_int32, next))
      elseif (iand(ctx%io%key_mods, shared) /= shared) then
         apply_w = ctx%nav_windowing_target
      endif
   endif
   ! keyboard: Alt pressed and released toggles the menu layer
   toggle_keys = [int(ImGuiKey_LeftAlt, int32), int(ImGuiKey_RightAlt, int32)]
   layer_start = .false.
   if (ctx%nav_window > 0_int32 .and. ctx%config_nav_enabled) then
      if (iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_NoNavInputs) == 0_int32) then
         do k = 1_int32, 2_int32
            if (ui_is_key_pressed_ex(ctx, toggle_keys(k), 0_int32, UI_OWNER_NONE)) then
               layer_start = .true.
               ctx%nav_windowing_toggle_layer = .true.
               ctx%nav_windowing_toggle_key = toggle_keys(k)
               ctx%nav_windowing_input_source = UI_INPUT_SOURCE_KEYBOARD
               ctx%nav_input_source = UI_INPUT_SOURCE_KEYBOARD
               exit
            endif
         enddo
      endif
   endif
   if (ctx%nav_windowing_toggle_layer .and. ctx%nav_windowing_input_source == UI_INPUT_SOURCE_KEYBOARD) then
      if (ctx%io%n_chars > 0_int32 .or. ctx%io%key_ctrl .or. ctx%io%key_shift .or. ctx%io%key_super) then
         ctx%nav_windowing_toggle_layer = .false.
      elseif (.not. layer_start .and. ctx%keys%last_keyboard_key_press_time == ctx%io%time) then
         ctx%nav_windowing_toggle_layer = .false.
      elseif (.not. ui_key_test_owner(ctx, ctx%nav_windowing_toggle_key, UI_OWNER_NONE) .or. &
              .not. ui_key_test_owner(ctx, int(ImGuiMod_Alt, int32), UI_OWNER_NONE)) then
         ctx%nav_windowing_toggle_layer = .false.
      endif
      if (ui_is_key_released_ex(ctx, ctx%nav_windowing_toggle_key) .and. ctx%nav_windowing_toggle_layer) then
         if (ctx%active_id == 0_int32 .or. ctx%active_id_allow_overlap) then
            if (io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2)) .eqv. &
                io_mouse_pos_valid(ctx%io%mouse_pos_prev(1), ctx%io%mouse_pos_prev(2))) toggle = .true.
         endif
      endif
      if (.not. ui_is_key_down_ex(ctx, ctx%nav_windowing_toggle_key)) ctx%nav_windowing_toggle_layer = .false.
   endif
   ! the target moved by the arrows
   if (ctx%nav_windowing_target /= 0_int32) then
      if (iand(ctx%windows(ctx%nav_windowing_target)%flags, ImGuiWindowFlags_NoMove) == 0_int32) then
         mv = 0.0_c_float
         if (ctx%nav_input_source == UI_INPUT_SOURCE_KEYBOARD .and. .not. ctx%io%key_shift) &
            mv = [ctx%io%key_analog(io_key_index(int(ImGuiKey_RightArrow, int32))) - &
                  ctx%io%key_analog(io_key_index(int(ImGuiKey_LeftArrow, int32))), &
                  ctx%io%key_analog(io_key_index(int(ImGuiKey_DownArrow, int32))) - &
                  ctx%io%key_analog(io_key_index(int(ImGuiKey_UpArrow, int32)))]
         if (mv(1) /= 0.0_c_float .or. mv(2) /= 0.0_c_float) then
            step = 800.0_c_float * ctx%io%delta_time * ctx%style%main_scale
            ctx%nav_windowing_accum_delta_pos = ctx%nav_windowing_accum_delta_pos + mv * step
            ctx%nav_highlight_item_under_nav = .true.
            acc = im_trunc(ctx%nav_windowing_accum_delta_pos)
            if (acc(1) /= 0.0_c_float .or. acc(2) /= 0.0_c_float) then
               w = root_dock_tree(ctx, ctx%nav_windowing_target)
               call ui_set_window_pos(ctx, w, ctx%windows(w)%pos(1) + acc(1), ctx%windows(w)%pos(2) + acc(2), &
                                      int(ImGuiCond_Always, int32))
               ctx%nav_windowing_accum_delta_pos = ctx%nav_windowing_accum_delta_pos - acc
            endif
         endif
      endif
   endif
   if (apply_w /= 0_int32) call nav_update_windowing_apply_focus(ctx, apply_w)
   ! the menu layer toggled
   if (toggle .and. ctx%nav_window > 0_int32) then
      call ui_clear_active_id(ctx)
      nnw = ctx%nav_window
      do while (ctx%windows(nnw)%parent > 0_int32)
         if (iand(ctx%windows(nnw)%nav_layers_active_mask, ishft(1_int32, UI_LAYER_MENU)) /= 0_int32) exit
         if (iand(ctx%windows(nnw)%flags, ImGuiWindowFlags_ChildWindow) == 0_int32) exit
         if (iand(ctx%windows(nnw)%flags, ior(ImGuiWindowFlags_Popup, ImGuiWindowFlags_ChildMenu)) /= 0_int32) exit
         nnw = ctx%windows(nnw)%parent
      enddo
      if (nnw /= ctx%nav_window) then
         old = ctx%nav_window
         call ui_focus_window(ctx, nnw)
         ctx%windows(nnw)%nav_last_child = old
      endif
      new_layer = UI_LAYER_MAIN
      if (iand(ctx%windows(ctx%nav_window)%nav_layers_active_mask, ishft(1_int32, UI_LAYER_MENU)) /= 0_int32) &
         new_layer = ieor(ctx%nav_layer, 1_int32)
      if (new_layer /= ctx%nav_layer) then
         if (new_layer == UI_LAYER_MENU) ctx%windows(ctx%nav_window)%nav_last_ids(new_layer) = 0_int32
         call ui_nav_restore_layer(ctx, new_layer)
         call ui_set_nav_cursor_visible_after_move(ctx)
      endif
   endif
   endsubroutine nav_update_windowing

   subroutine nav_update_windowing_overlay(ctx)
   !< `NavUpdateWindowingOverlay()`: the Ctrl+Tab list, after a short delay: a window centred on the viewport, a
   !< selectable per window focusable by Ctrl+Tab (front first), the target's selected.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: n, w   !< Counter, window.
   integer(int32)                  :: f      !< Window flags.
   logical                         :: vis    !< Begin's result.
   logical                         :: picked !< Selectable's result.

   if (ctx%nav_windowing_timer < NAV_WINDOWING_LIST_APPEAR_DELAY) return
   call ui_set_next_window_size_constraints(ctx, ctx%display_size(1) * 0.20_c_float, ctx%display_size(2) * 0.20_c_float, &
                                            FLT_MAX, FLT_MAX)
   call ui_set_next_window_pos(ctx, ctx%display_size(1) * 0.5_c_float, ctx%display_size(2) * 0.5_c_float, &
                               int(ImGuiCond_Always, int32), 0.5_c_float, 0.5_c_float)
   call ui_push_style_var(ctx, int(ImGuiStyleVar_WindowPadding, int32), ctx%style%window_padding * 2.0_c_float)
   f = ior(ior(ior(int(ImGuiWindowFlags_NoTitleBar, int32), int(ImGuiWindowFlags_NoFocusOnAppearing, int32)), &
               ior(int(ImGuiWindowFlags_NoResize, int32), int(ImGuiWindowFlags_NoMove, int32))), &
           ior(ior(int(ImGuiWindowFlags_NoInputs, int32), int(ImGuiWindowFlags_AlwaysAutoResize, int32)), &
               int(ImGuiWindowFlags_NoSavedSettings, int32)))
   vis = ui_begin(ctx, '##NavWindowingOverlay', f)
   ctx%nav_windowing_list_window = ctx%current_window
   do n = ctx%n_focus, 1_int32, -1_int32
      w = ctx%focus(n)
      if (.not. ui_is_window_nav_focusable(ctx, w)) cycle
      if (ui_find_rendered_text_end(ctx%windows(w)%name) == 0_int32) then ! no visible title
         if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_Popup) /= 0_int32) then
            picked = ui_selectable(ctx, '(Popup)', ctx%nav_windowing_target == w)
         elseif (iand(ctx%windows(w)%flags, ImGuiWindowFlags_MenuBar) /= 0_int32 .and. &
                 ctx%windows(w)%name == '##MainMenuBar') then
            picked = ui_selectable(ctx, '(Main menu bar)', ctx%nav_windowing_target == w)
         else
            picked = ui_selectable(ctx, '(Untitled)', ctx%nav_windowing_target == w)
         endif
      else
         ! alias-ok: the name only moves (move_alloc) if a window is made meanwhile
         picked = ui_selectable(ctx, ctx%windows(w)%name, ctx%nav_windowing_target == w)
      endif
   enddo
   call ui_end(ctx)
   call ui_pop_style_var(ctx)
   endsubroutine nav_update_windowing_overlay

   subroutine nav_save_last_child(ctx, nav_window)
   !< `NavSaveLastChildNavWindowIntoParent(nav_window)`. Here, not in figure_ui_window: only this submodule calls it,
   !< and older gfortran releases (the CI runners') emit no symbol for a private module procedure the module itself never
   !< calls, so a submodule's call to it did not link.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: nav_window !< Focused window.
   integer(int32)                  :: p          !< Parent walker.

   p = nav_window
   do while (p /= 0_int32)
      if (ctx%windows(p)%root == p) exit
      if (iand(ctx%windows(p)%flags, ior(ImGuiWindowFlags_Popup, ImGuiWindowFlags_ChildMenu)) /= 0_int32) exit
      p = ctx%windows(p)%parent
   enddo
   if (p /= 0_int32 .and. p /= nav_window) ctx%windows(p)%nav_last_child = nav_window
   endsubroutine nav_save_last_child
endsubmodule figure_ui_nav_update
