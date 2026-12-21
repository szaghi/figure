!< figure_ui_context, the core's context: frame state, windows by handle, IDs, items, hovering, activation, focus.
module figure_ui_context
!< figure_ui_context, the core's context: frame state, windows by handle, IDs, items, hovering, activation, focus.
!<
!< szaghi/figure#15 P17-P18, Implementation B of the core. Dear ImGui 1.93 keeps its state in one `ImGuiContext` and
!< its windows in `ImGuiWindow` objects addressed by pointer; here a `ui_context` holds the frame's state and its
!< windows in an array, `ctx%windows(1:ctx%n_windows)`, each window addressed by its index (a handle, 0: none), never
!< by a stored pointer. The arithmetic is Dear ImGui's, in `real(c_float)` and in the same order, with its
!< truncations (`ImTrunc`, `ImFloor`, `ImTrunc64`, `ImRoundPositive64`), so that positions, sizes and rectangles equal
!< Dear ImGui's bit for bit given the same input, style, font size and text measurement.
!<
!< This module holds the types, the context's per-frame bookkeeping helpers and the item logic that needs no window
!< setup: IDs (`GetID`, `PushID`), the active and hovered IDs (`SetActiveID`, `ClearActiveID`, `SetHoveredID`,
!< `KeepAliveID`), the mouse buttons' key ownership (`SetKeyOwner`, `TestKeyOwner`) and queries (`IsMouseClicked`,
!< `IsMouseDown`, `IsMouseReleased`, `IsMouseHoveringRect`, `IsMouseDragging`), the focus (`FocusWindow`, the focus and
!< display orders, the keyboard navigation's focused ID as far as mouse use reaches it: `SetFocusID`, the first item of
!< a newly focused window), the items (`ItemSize`, `ItemAdd`, `ItemHoverable`, `IsItemHovered`, `IsWindowHovered`,
!< `ButtonBehavior` with the `ImGuiButtonFlags` FIGURE uses), `CalcItemSize` and `GetContentRegionAvail`; P19 adds the
!< item flags stack (`PushItemFlag`, `PopItemFlag`, `BeginDisabled`, `EndDisabled`: the style's alpha times
!< `DisabledAlpha`), `MarkItemEdited` and the last item's queries (`IsItemClicked`, `IsItemActivated`,
!< `IsItemDeactivated`, `IsItemDeactivatedAfterEdit`, `IsItemEdited`, `IsItemToggledOpen`, `IsItemToggledSelection`,
!< `IsItemFocused`, `IsItemVisible`, `IsMouseDoubleClicked`, `IsAnyItemHovered`, `IsAnyItemActive`), each window's
!< state storage (`StateStorage`, figure_ui_storage) and tree depth (`DC.TreeDepth`), the next item's open state
!< (`SetNextItemOpen`) and storage ID (`SetNextItemStorageID`).
!< figure_ui_window adds the windows (`Begin`, `End`, children, sizes, scrolling, resizing, moving, settings) and the
!< frame (`NewFrame`, `EndFrame`); figure_ui_layout the layout calls.
!<
!< P19-P22 add the popup stacks (`open_popups`, Dear ImGui's `OpenPopupStack`; `begin_popups`, `BeginPopupStack`) and
!< closing popups (`IsPopupOpen(id)`, `ClosePopupsOverWindow`, `ClosePopupToLevel`, `CloseCurrentPopup`,
!< `GetTopMostPopupModal`): `FocusWindow` closes the popups over the window it focuses; the focused item's rect per
!< window (`NavRectRel`, relative to the cursor start) and the navigation init's result rect, as the list clipper and
!< `SetItemDefaultFocus` need them (figure_ui_popup, figure_ui_clipper).
!<
!< P22 adds the modals' blocking (`FindBlockingModal` in `FocusWindow` with `UnlessBelowModal`, the window brought right
!< below the modal; `BringWindowToDisplayBehind`, `GetTopMostAndVisiblePopupModal`), `IsItemHovered`'s delays (the
!< `ForTooltip`, `DelayShort`, `DelayNormal`, `Stationary`, `NoSharedDelay` flags, timed by `ctx%hover_item_delay_*`;
!< `GetIDFromPos`, `GetIDFromRectangle`), the tooltips' and menus' state, the drag and drop's state and payload
!< (`ctx%drag_drop_*`, `ctx%dd_payload_*`, `ClearDragDrop`) and its effects on items (`ItemHoverable`: a source is not
!< hovered; `ButtonBehavior`: no release press while dragging, `PressedOnDragDropHold` after 0.70 s,
!< `AcceptDrawAsHovered`), the last item's display and clip rects.
!<
!< P18's leftovers keep their state here too: the style and font stacks (`color_stack_*`, `var_stack_*`,
!< `font_stack_*`, figure_ui_stack's), the stacks' sizes at each `Begin` and after `NewFrame` for the error recovery
!< (`stack_sizes_in_begin`, `stack_sizes_in_new_frame`, `config_error_recovery`, `error_count`), and FIGURE's open
!< aligned groups (`align_stack`, figure_ui_widgets_figure's `ui_fig_align_*`).
!<
!< P21 adds the tables' state (figure_ui_table_data's types: `tables`, `tables_temp`, `table_settings`), each window's
!< current table (`current_table`, `DC.CurrentTableIdx`; `ui_current_table` is `g.CurrentTable`) and the content
!< region of a table's cell (`GetContentRegionAvail` from the window's work rect inside a table).
!< P21's multi-selection adds its state (figure_ui_multiselect_data's types: `ms_temp`, `ms_states`, `box_select`, the
!< next item's selection data) and the focus scopes it needs: the scopes pushed inside a window beyond the window's own
!< (`PushFocusScope`, `PopFocusScope`; `ui_current_focus_scope` is `g.CurrentFocusScopeId`), the focused scope and its
!< route (`SetNavFocusScope`, called wherever the focused ID is set, and `IsInNavFocusRoute`), the navigation init's
!< result scope and item flags (an item of a multi-selection the init moves to is auto-selected, `NavJustMovedTo*`).
!<
!< P23 adds the keyboard navigation's requests and their scoring (figure_ui_nav_update's `NavUpdate` creates them each
!< frame): the focused ID's helpers (`SetNavID`, `SetFocusID` complete, `SetNavCursorVisible(AfterMove)`,
!< `NavClearPreferredPosForAxis`, `NavHighlightActivated`, `NavRestoreLayer`, `NavRestoreLastChildNavWindow`), the move
!< requests (`NavMoveRequestSubmit`, `ResolveWithLastItem`, `ResolveWithPastTreeNode`, `Cancel`, `Forward`,
!< `TryWrapping`, `ButNoResultYet`), `ItemAdd`'s `NavProcessItem` (the init request, the directional scoring
!< `NavScoreItem` with its results local, other and visible, the tabbing's counting
!< `NavProcessItemForTabbingRequest`), `ButtonBehavior`'s keyboard activation (`NavActivateId`, held while
!< `NavActivateDownId`, the highlight of an item activated from afar), the item shortcut's hook of `ItemAdd`
!< (figure_ui_nav's `ItemHandleShortcut`) and of `ItemHoverable` (its tooltip), the focus API (`FocusItem`,
!< `ActivateItemByID`, `SetKeyboardFocusHere`), `IsActiveIdUsingNavDir` and Ctrl+Tab's state (`nav_windowing_*`).
!<
!< Not modelled (Dear ImGui's paths that FIGURE's use does not reach): docking, multi-viewports, the legacy columns,
!< the gamepad navigation, the debug tools.
!<
!< Text is measured with the context's font (`ui_calc_text_size`, `CalcTextSize`): the atlas `ctx%atlas`
!< (figure_ui_atlas) and its font `ctx%font` at `ctx%font_size`, set by figure_ui_render's `ui_set_font`; without a
!< font (0) by `ctx%calc_text_size(text, wrap_width)`, a procedure pointer the program sets (a test measures with Dear
!< ImGui's). The drawing state lives here too: each window's draw list (`draw_list`, figure_ui_drawlist) and the list it
!< draws into (`dl_window`), the lists' shared data, the main viewport's background and foreground lists. Loading
!< glyphs can make the atlas replace its texture: `ui_atlas_sync`, after every measurement or drawing that loads
!< glyphs, moves the lists to the new texture (`ui_atlas_retarget`, `ImFontAtlasUpdateDrawListsTextures`: the commands
!< written before keep the old one, kept by the atlas to the next frame) and refreshes the shared texture coordinates.
use, intrinsic :: iso_c_binding, only : c_associated, c_float, c_funptr, c_long_long, c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64
use figure_cimgui_enums, only : ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_ChildWindow,      &
                                ImGuiWindowFlags_Popup, ImGuiWindowFlags_Tooltip, ImGuiWindowFlags_Modal,                 &
                                ImGuiWindowFlags_ChildMenu, ImGuiWindowFlags_NoBringToFrontOnFocus,                       &
                                ImGuiWindowFlags_NoMouseInputs, ImGuiWindowFlags_NoNavInputs, ImGuiWindowFlags_NoSavedSettings, &
                                ImGuiChildFlags_NavFlattened, ImGuiHoveredFlags_ChildWindows, ImGuiHoveredFlags_RootWindow, &
                                ImGuiHoveredFlags_AnyWindow, ImGuiHoveredFlags_NoPopupHierarchy,                          &
                                ImGuiHoveredFlags_AllowWhenBlockedByPopup, ImGuiHoveredFlags_AllowWhenBlockedByActiveItem, &
                                ImGuiHoveredFlags_AllowWhenOverlappedByItem, ImGuiHoveredFlags_AllowWhenOverlappedByWindow, &
                                ImGuiHoveredFlags_AllowWhenDisabled, ImGuiItemFlags_NoNav, ImGuiItemFlags_NoNavDefaultFocus, &
                                ImGuiItemFlags_Disabled, ImGuiItemFlags_ButtonRepeat, ImGuiButtonFlags_MouseButtonLeft,   &
                                ImGuiButtonFlags_MouseButtonMask_, ImGuiButtonFlags_AllowOverlap, ImGuiCond_Always,       &
                                ImGuiCond_Once, ImGuiCond_FirstUseEver, ImGuiCond_Appearing, ImGuiKey_MouseLeft,         &
                                ImGuiKey_MouseWheelX, ImGuiKey_MouseWheelY, ImGuiMouseCursor_Arrow,                     &
                                ImGuiHoveredFlags_ForTooltip, ImGuiHoveredFlags_Stationary, ImGuiHoveredFlags_DelayNone,  &
                                ImGuiHoveredFlags_DelayShort, ImGuiHoveredFlags_DelayNormal,                              &
                                ImGuiHoveredFlags_NoSharedDelay, ImGuiHoveredFlags_NoNavOverride,                         &
                                ImGuiDragDropFlags_SourceNoHoldToOpenOthers, ImGuiDragDropFlags_AcceptDrawAsHovered,      &
                                ImGuiDragDropFlags_SourceNoDisableHover
use figure_cimgui_core_enums, only : ImGuiButtonFlags_PressedOnClick, ImGuiButtonFlags_PressedOnClickRelease,           &
                                     ImGuiButtonFlags_PressedOnClickReleaseAnywhere, ImGuiButtonFlags_PressedOnRelease,  &
                                     ImGuiButtonFlags_PressedOnDoubleClick, ImGuiButtonFlags_PressedOnMask_,             &
                                     ImGuiButtonFlags_PressedOnDefault_, ImGuiButtonFlags_FlattenChildren,               &
                                     ImGuiButtonFlags_NoKeyModsAllowed, ImGuiButtonFlags_NoHoldingActiveId,             &
                                     ImGuiButtonFlags_NoNavFocus, ImGuiButtonFlags_NoSetKeyOwner,                        &
                                     ImGuiButtonFlags_NoTestKeyOwner, ImGuiButtonFlags_NoFocus,                          &
                                     ImGuiItemFlags_NoWindowHoverableCheck, ImGuiItemFlags_AllowOverlap,                 &
                                     ImGuiItemFlags_NoNavDisableMouseHover, ImGuiItemFlags_NoFocus, ImGuiItemFlags_Default_, &
                                     ImGuiItemFlags_NoMarkEdited, ImGuiButtonFlags_PressedOnDragDropHold
use figure_render, only : RENDER_RESET, RENDER_SAMPLER_NEAREST
use figure_ui_hash, only : ui_hash_bytes, ui_hash_str
use figure_ui_idstack, only : id_stack, ids_get_int, ids_get_str, ids_pop, ids_push_int, ids_push_str, ids_reset, ids_top
use figure_ui_io, only : io_key_index, io_mouse_pos_valid, io_state, IO_MOUSE_BUTTONS, io_key_routing, io_keys_new_frame
use figure_ui_textedit, only : ui_text_state, ui_text_deactivated, ui_text_index, te_deactivate_hook
use figure_ui_style, only : ui_style
use figure_ui_atlas, only : font_atlas, ATLAS_NO_BAKED_LINES
use figure_ui_drawlist, only : ui_draw_list, ui_draw_shared, ui_dl_set_texture, ui_dl_add_draw_cmd, UI_TEX_LINES
use figure_ui_font, only : text_size_font => text_size
use figure_ui_storage, only : ui_storage, storage_move
use figure_ui_table_data, only : ui_table, ui_table_temp, ui_table_settings
use figure_ui_multiselect_data, only : ui_ms_temp, ui_ms_state, ui_box_select, UI_SEL_INVALID
use figure_ui_tabbar_data, only : ui_tab_bar
use figure_ui_dock_data, only : ui_dock_context
use figure_cimgui_core_enums, only : ImGuiItemFlags_HasSelectionUserData
use figure_cimgui_enums, only : ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel, ImGuiWindowFlags_MenuBar
use figure_cimgui_enums, only : ImGuiDir_None, ImGuiDir_Left, ImGuiDir_Right, ImGuiDir_Up, ImGuiDir_Down, ImGuiKey_Space, &
                                ImGuiKey_Enter, ImGuiKey_Tab, ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiItemFlags_NoTabStop, &
                                ImGuiWindowFlags_NoNavFocus
#if defined(__APPLE__)
use figure_cimgui_enums, only : ImGuiMod_Super
#endif
use figure_cimgui_core_enums, only : ImGuiButtonFlags_NoHoveredOnFocus, ImGuiItemFlags_Inputable

implicit none
private
! types
public :: ui_context, ui_window, ui_group_data, ui_calc_text_size_fn, ui_popup_data, ui_settings_hook_fn
public :: ui_item_add_hook_fn, ui_item_info_hook_fn
! constants
public :: FLT_MAX, UI_OWNER_ANY, UI_OWNER_NONE
public :: UI_ISF_HOVERED_RECT, UI_ISF_HAS_DEACTIVATED, UI_ISF_DEACTIVATED, UI_ISF_HOVERED_WINDOW, UI_ISF_VISIBLE
public :: UI_ISF_EDITED, UI_ISF_HAS_DISPLAY_RECT, UI_ISF_TOGGLED_SELECTION, UI_ISF_TOGGLED_OPEN, UI_ISF_HAS_CLIP_RECT
public :: UI_ISF_EDITED_INTERNAL, UI_NID_HAS_OPEN, UI_NID_HAS_STORAGE_ID
public :: UI_ISF_OPENABLE, UI_ISF_OPENED, UI_ISF_CHECKABLE, UI_ISF_CHECKED, UI_ISF_INPUTABLE
public :: UI_NWD_HAS_POS, UI_NWD_HAS_SIZE, UI_NWD_HAS_CONTENT_SIZE, UI_NWD_HAS_COLLAPSED, UI_NWD_HAS_SIZE_CONSTRAINT
public :: UI_NWD_HAS_FOCUS, UI_NWD_HAS_BG_ALPHA, UI_NWD_HAS_SCROLL, UI_NWD_HAS_WINDOW_FLAGS, UI_NWD_HAS_CHILD_FLAGS
public :: UI_NWD_HAS_DOCK, ui_dock_hook_fn, UI_DOCK_EV_SET_WINDOW_DOCK, UI_DOCK_EV_BEGIN_DOCKED, UI_DOCK_EV_SOURCE_TARGET
public :: UI_DOCK_EV_END, UI_DOCK_EV_NEW_FRAME_UNDOCK, UI_DOCK_EV_NEW_FRAME_DOCK, UI_DOCK_EV_END_FRAME, UI_DOCK_EV_UNHIDE_DRAG
public :: ImGuiWindowFlags_DockNodeHost
public :: UI_NID_HAS_WIDTH, UI_FOCUS_RESTORE_CHILD, UI_FOCUS_UNLESS_BELOW_MODAL, UI_SOURCE_NONE, UI_SOURCE_MOUSE
public :: UI_LAYER_MAIN, UI_LAYER_MENU, UI_LAYOUT_VERTICAL, UI_LAYOUT_HORIZONTAL, UI_SLOT_WHEEL_X, UI_SLOT_WHEEL_Y
! math
public :: im_trunc, im_trunc64, im_floor, im_round, im_round_positive64, im_max, im_min, im_clamp, im_saturate
public :: rect_overlaps, rect_contains, rect_contains_pad, rect_clip_with, rect_clip_with_full
! windows and IDs
public :: ui_find_window_by_id, ui_find_window_by_name, ui_window_rect, ui_title_bar_rect, ui_menu_bar_rect
public :: ui_viewport_update_work_rect, ui_viewport_work_rect, ui_viewport_build_work_rect
public :: ui_current_window, ui_write_window, ui_get_id, ui_get_id_int, ui_push_id, ui_push_id_int, ui_pop_id
public :: ui_window_get_id, ui_window_get_id_int, ui_mark_ini_dirty, ui_set_window_condition_allow_flags
public :: ui_window_get_id_from_pos, ui_window_get_id_from_rect
public :: ui_grow_windows, ui_init_window
! active, hovered, key owners, mouse
public :: ui_set_active_id, ui_clear_active_id, ui_set_hovered_id, ui_keep_alive_id, ui_get_hovered_id, ui_get_active_id
public :: ui_key_slot, ui_test_key_owner, ui_set_key_owner, ui_get_key_owner, ui_update_key_owners
public :: ui_is_mouse_down, ui_is_mouse_clicked, ui_is_mouse_released, ui_is_mouse_hovering_rect, ui_is_mouse_dragging
public :: ui_is_mouse_drag_past_threshold, ui_calc_typematic_repeat_amount, ui_set_mouse_cursor
! focus and navigation
public :: ui_focus_window, ui_focus_top_most_window_under_one, ui_bring_window_to_focus_front
public :: ui_bring_window_to_display_front, ui_bring_window_to_display_back, ui_find_window_display_index
public :: ui_is_window_child_of, ui_is_window_within_begin_stack_of, ui_is_window_above, ui_nav_init_window
public :: ui_set_focus_id, ui_set_nav_window, ui_nav_init_request_apply_result, ui_update_window_in_focus_order_list
public :: ui_update_window_parent_and_root_links, ui_start_mouse_moving_window, ui_stop_mouse_moving_window
! items
public :: ui_item_size, ui_item_add, ui_item_hoverable, ui_is_item_hovered, ui_is_window_hovered, ui_is_window_focused
public :: ui_is_window_content_hoverable, ui_button_behavior, ui_set_last_item_data, ui_is_clipped_ex
public :: ui_is_item_active, ui_get_item_rect_min, ui_get_item_rect_max, ui_get_item_id, ui_calc_item_size
public :: ui_get_content_region_avail, ui_find_rendered_text_end, ui_calc_text_size
public :: ui_atlas_sync, ui_atlas_retarget
public :: ui_push_item_flag, ui_pop_item_flag, ui_begin_disabled, ui_end_disabled
public :: ui_is_item_clicked, ui_is_item_toggled_open, ui_is_item_toggled_selection
public :: ui_is_mouse_double_clicked, ui_is_any_item_hovered, ui_is_any_item_active
public :: ui_mark_item_edited, ui_is_item_activated, ui_is_item_deactivated, ui_is_item_deactivated_after_edit
public :: ui_is_item_edited, ui_is_item_focused, ui_is_item_visible
! popups (the stacks and closing them: focusing a window closes the popups over it)
public :: ui_is_popup_open_id, ui_get_top_most_popup_modal, ui_close_popups_over_window, ui_close_popup_to_level
public :: ui_close_current_popup, ui_window_rect_abs_to_rel, ui_push_popup_data
! text input (P20: figure_ui_widgets_text, figure_ui_keys)
public :: ui_get_clipboard_fn, ui_set_clipboard_fn, ui_input_text_new_frame, ui_input_text_end_frame
public :: ui_open_in_shell_fn
! tables (P21, figure_ui_table)
public :: ui_current_table
public :: ui_get_top_most_and_visible_popup_modal, ui_find_blocking_modal, ui_bring_window_to_display_behind
! drag and drop (P22: the state; figure_ui_dragdrop's the calls)
public :: ui_clear_drag_drop, root_dock_tree
! focus scopes (P21: the multi-selections' scopes; figure_ui_multiselect)
public :: ui_current_focus_scope, ui_window_nav_root_focus_scope, ui_push_focus_scope, ui_pop_focus_scope
public :: ui_set_nav_focus_scope, ui_is_in_nav_focus_route
! keyboard navigation (P23: the requests and their scoring; figure_ui_nav's update of the frame)
public :: ui_nav_item, ui_item_shortcut_fn, UI_INPUT_SOURCE_KEYBOARD, UI_INPUT_SOURCE_GAMEPAD, UI_NID_HAS_SHORTCUT
public :: UI_NAV_MOVE_LOOP_X, UI_NAV_MOVE_LOOP_Y, UI_NAV_MOVE_WRAP_X, UI_NAV_MOVE_WRAP_Y, UI_NAV_MOVE_WRAP_MASK
public :: UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID, UI_NAV_MOVE_ALSO_SCORE_VISIBLE_SET, UI_NAV_MOVE_SCROLL_TO_EDGE_Y
public :: UI_NAV_MOVE_FORWARDED, UI_NAV_MOVE_FOCUS_API, UI_NAV_MOVE_IS_TABBING, UI_NAV_MOVE_IS_PAGE_MOVE
public :: UI_NAV_MOVE_ACTIVATE, UI_NAV_MOVE_NO_SELECT, UI_NAV_MOVE_NO_SET_NAV_CURSOR_VISIBLE, UI_NAV_MOVE_NO_CLEAR_ACTIVE_ID
public :: UI_ACTIVATE_PREFER_INPUT, UI_ACTIVATE_PREFER_TWEAK, UI_ACTIVATE_TRY_TO_PRESERVE_STATE, UI_ACTIVATE_FROM_TABBING
public :: UI_ACTIVATE_FROM_SHORTCUT, UI_ACTIVATE_FROM_FOCUS_API, NAV_ACTIVATE_HIGHLIGHT_TIMER
public :: ui_window_rect_rel_to_abs, ui_nav_update_any_request_flag, ui_set_nav_id, ui_nav_clear_preferred_pos_for_axis
public :: ui_set_nav_cursor_visible, ui_set_nav_cursor_visible_after_move, ui_nav_highlight_activated
public :: ui_nav_move_request_submit, ui_nav_move_request_resolve_with_last_item, ui_nav_move_request_cancel
public :: ui_nav_move_request_resolve_with_past_tree_node, ui_nav_move_request_forward, ui_nav_move_request_try_wrapping
public :: ui_nav_move_request_but_no_result_yet, ui_nav_restore_last_child_nav_window, ui_nav_restore_layer
public :: ui_nav_apply_item_to_init_result, ui_nav_item_clear, ui_focus_item, ui_activate_item_by_id
public :: ui_set_keyboard_focus_here, ui_is_active_id_using_nav_dir, ui_is_window_nav_focusable

real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float) !< FLT_MAX.
integer(int32), parameter :: UI_OWNER_ANY = 0_int32      !< ImGuiKeyOwner_Any.
integer(int32), parameter :: UI_OWNER_NONE = -1_int32    !< ImGuiKeyOwner_NoOwner.
! ImGuiItemStatusFlags_
integer(int32), parameter :: UI_ISF_HOVERED_RECT = 1_int32      !< ImGuiItemStatusFlags_HoveredRect.
integer(int32), parameter :: UI_ISF_HAS_DISPLAY_RECT = 2_int32  !< ImGuiItemStatusFlags_HasDisplayRect.
integer(int32), parameter :: UI_ISF_EDITED = 4_int32            !< ImGuiItemStatusFlags_Edited.
integer(int32), parameter :: UI_ISF_TOGGLED_SELECTION = 8_int32 !< ImGuiItemStatusFlags_ToggledSelection.
integer(int32), parameter :: UI_ISF_TOGGLED_OPEN = 16_int32     !< ImGuiItemStatusFlags_ToggledOpen.
integer(int32), parameter :: UI_ISF_HAS_DEACTIVATED = 32_int32  !< ImGuiItemStatusFlags_HasDeactivated.
integer(int32), parameter :: UI_ISF_DEACTIVATED = 64_int32      !< ImGuiItemStatusFlags_Deactivated.
integer(int32), parameter :: UI_ISF_HOVERED_WINDOW = 128_int32  !< ImGuiItemStatusFlags_HoveredWindow.
integer(int32), parameter :: UI_ISF_VISIBLE = 256_int32         !< ImGuiItemStatusFlags_Visible.
integer(int32), parameter :: UI_ISF_HAS_CLIP_RECT = 512_int32   !< ImGuiItemStatusFlags_HasClipRect.
integer(int32), parameter :: UI_ISF_EDITED_INTERNAL = 2048_int32 !< ImGuiItemStatusFlags_EditedInternal.
! the test engine's status (G3 H8): never in `last_item_status`, given with it to the item-info hook, as Dear ImGui's
! widgets give them to IMGUI_TEST_ENGINE_ITEM_INFO
integer(int32), parameter :: UI_ISF_OPENABLE = 1048576_int32   !< ImGuiItemStatusFlags_Openable (1 << 20).
integer(int32), parameter :: UI_ISF_OPENED = 2097152_int32     !< ImGuiItemStatusFlags_Opened (1 << 21).
integer(int32), parameter :: UI_ISF_CHECKABLE = 4194304_int32  !< ImGuiItemStatusFlags_Checkable (1 << 22).
integer(int32), parameter :: UI_ISF_CHECKED = 8388608_int32    !< ImGuiItemStatusFlags_Checked (1 << 23).
integer(int32), parameter :: UI_ISF_INPUTABLE = 16777216_int32 !< ImGuiItemStatusFlags_Inputable (1 << 24).
! ImGuiNextWindowDataFlags_
integer(int32), parameter :: UI_NWD_HAS_POS = 1_int32              !< ImGuiNextWindowDataFlags_HasPos.
integer(int32), parameter :: UI_NWD_HAS_SIZE = 2_int32             !< ImGuiNextWindowDataFlags_HasSize.
integer(int32), parameter :: UI_NWD_HAS_CONTENT_SIZE = 4_int32     !< ImGuiNextWindowDataFlags_HasContentSize.
integer(int32), parameter :: UI_NWD_HAS_COLLAPSED = 8_int32        !< ImGuiNextWindowDataFlags_HasCollapsed.
integer(int32), parameter :: UI_NWD_HAS_SIZE_CONSTRAINT = 16_int32 !< ImGuiNextWindowDataFlags_HasSizeConstraint.
integer(int32), parameter :: UI_NWD_HAS_FOCUS = 32_int32           !< ImGuiNextWindowDataFlags_HasFocus.
integer(int32), parameter :: UI_NWD_HAS_BG_ALPHA = 64_int32        !< ImGuiNextWindowDataFlags_HasBgAlpha.
integer(int32), parameter :: UI_NWD_HAS_SCROLL = 128_int32         !< ImGuiNextWindowDataFlags_HasScroll.
integer(int32), parameter :: UI_NWD_HAS_WINDOW_FLAGS = 256_int32   !< ImGuiNextWindowDataFlags_HasWindowFlags.
integer(int32), parameter :: UI_NWD_HAS_CHILD_FLAGS = 512_int32    !< ImGuiNextWindowDataFlags_HasChildFlags.
integer(int32), parameter :: UI_NWD_HAS_DOCK = 2048_int32          !< ImGuiNextWindowDataFlags_HasDock (P24).
integer(int32), parameter :: ImGuiWindowFlags_DockNodeHost = 8388608_int32 !< ImGuiWindowFlags_DockNodeHost (1 << 23).
! the docking's calls from the windows and the frame (P24: figure_ui_dock's `ctx%dock_hook`)
integer(int32), parameter :: UI_DOCK_EV_SET_WINDOW_DOCK = 1_int32  !< Begin: `SetWindowDock` of the next window data.
integer(int32), parameter :: UI_DOCK_EV_BEGIN_DOCKED = 2_int32     !< Begin, first of the frame: `BeginDocked`.
integer(int32), parameter :: UI_DOCK_EV_SOURCE_TARGET = 3_int32    !< Begin: the dockable drag and drop's source, target.
integer(int32), parameter :: UI_DOCK_EV_END = 4_int32              !< End: a docked window's contents size to its host.
integer(int32), parameter :: UI_DOCK_EV_NEW_FRAME_UNDOCK = 5_int32 !< NewFrame: `DockContextNewFrameUpdateUndocking`.
integer(int32), parameter :: UI_DOCK_EV_NEW_FRAME_DOCK = 6_int32   !< NewFrame: `DockContextNewFrameUpdateDocking`.
integer(int32), parameter :: UI_DOCK_EV_END_FRAME = 7_int32        !< EndFrame: `DockContextEndFrame`.
integer(int32), parameter :: UI_DOCK_EV_UNHIDE_DRAG = 8_int32      !< Begin: a hidden tab bar's triangle dragged.
integer(int32), parameter :: UI_NID_HAS_WIDTH = 1_int32            !< ImGuiNextItemDataFlags_HasWidth.
integer(int32), parameter :: UI_NID_HAS_OPEN = 2_int32             !< ImGuiNextItemDataFlags_HasOpen.
integer(int32), parameter :: UI_NID_HAS_STORAGE_ID = 16_int32      !< ImGuiNextItemDataFlags_HasStorageID.
integer(int32), parameter :: UI_FOCUS_RESTORE_CHILD = 1_int32      !< ImGuiFocusRequestFlags_RestoreFocusedChild.
integer(int32), parameter :: UI_FOCUS_UNLESS_BELOW_MODAL = 2_int32 !< ImGuiFocusRequestFlags_UnlessBelowModal.
integer(int32), parameter :: UI_SOURCE_NONE = 0_int32              !< ImGuiInputSource_None.
integer(int32), parameter :: UI_SOURCE_MOUSE = 1_int32             !< ImGuiInputSource_Mouse.
integer(int32), parameter :: UI_LAYER_MAIN = 0_int32               !< ImGuiNavLayer_Main.
integer(int32), parameter :: UI_LAYER_MENU = 1_int32               !< ImGuiNavLayer_Menu.
integer(int32), parameter :: UI_LAYOUT_HORIZONTAL = 0_int32        !< ImGuiLayoutType_Horizontal.
integer(int32), parameter :: UI_LAYOUT_VERTICAL = 1_int32          !< ImGuiLayoutType_Vertical.
integer(int32), parameter :: UI_SLOTS = 7_int32                    !< Keys with an owner: 5 mouse buttons, 2 wheels.
integer(int32), parameter :: UI_SLOT_WHEEL_X = 6_int32             !< Owner slot of ImGuiKey_MouseWheelX.
integer(int32), parameter :: UI_SLOT_WHEEL_Y = 7_int32             !< Owner slot of ImGuiKey_MouseWheelY.
integer(int32), parameter :: WINDOWS_FIRST = 16_int32              !< Windows of the first allocation.
real(c_float),  parameter :: DRAGDROP_HOLD_TO_OPEN_TIMER = 0.70_c_float !< DRAGDROP_HOLD_TO_OPEN_TIMER [s].
! keyboard navigation (P23)
integer(int32), parameter :: UI_INPUT_SOURCE_KEYBOARD = 2_int32             !< ImGuiInputSource_Keyboard.
integer(int32), parameter :: UI_INPUT_SOURCE_GAMEPAD = 3_int32              !< ImGuiInputSource_Gamepad.
integer(int32), parameter :: UI_NID_HAS_SHORTCUT = 4_int32            !< ImGuiNextItemDataFlags_HasShortcut.
integer(int32), parameter :: UI_NAV_MOVE_LOOP_X = 1_int32             !< ImGuiNavMoveFlags_LoopX.
integer(int32), parameter :: UI_NAV_MOVE_LOOP_Y = 2_int32             !< ImGuiNavMoveFlags_LoopY.
integer(int32), parameter :: UI_NAV_MOVE_WRAP_X = 4_int32             !< ImGuiNavMoveFlags_WrapX.
integer(int32), parameter :: UI_NAV_MOVE_WRAP_Y = 8_int32             !< ImGuiNavMoveFlags_WrapY.
integer(int32), parameter :: UI_NAV_MOVE_WRAP_MASK = 15_int32         !< ImGuiNavMoveFlags_WrapMask_.
integer(int32), parameter :: UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID = 16_int32 !< ImGuiNavMoveFlags_AllowCurrentNavId.
integer(int32), parameter :: UI_NAV_MOVE_ALSO_SCORE_VISIBLE_SET = 32_int32 !< ImGuiNavMoveFlags_AlsoScoreVisibleSet.
integer(int32), parameter :: UI_NAV_MOVE_SCROLL_TO_EDGE_Y = 64_int32  !< ImGuiNavMoveFlags_ScrollToEdgeY.
integer(int32), parameter :: UI_NAV_MOVE_FORWARDED = 128_int32        !< ImGuiNavMoveFlags_Forwarded.
integer(int32), parameter :: UI_NAV_MOVE_FOCUS_API = 512_int32        !< ImGuiNavMoveFlags_FocusApi.
integer(int32), parameter :: UI_NAV_MOVE_IS_TABBING = 1024_int32      !< ImGuiNavMoveFlags_IsTabbing.
integer(int32), parameter :: UI_NAV_MOVE_IS_PAGE_MOVE = 2048_int32    !< ImGuiNavMoveFlags_IsPageMove.
integer(int32), parameter :: UI_NAV_MOVE_ACTIVATE = 4096_int32        !< ImGuiNavMoveFlags_Activate.
integer(int32), parameter :: UI_NAV_MOVE_NO_SELECT = 8192_int32       !< ImGuiNavMoveFlags_NoSelect.
integer(int32), parameter :: UI_NAV_MOVE_NO_SET_NAV_CURSOR_VISIBLE = 16384_int32 !< ImGuiNavMoveFlags_NoSetNavCursorVisible.
integer(int32), parameter :: UI_NAV_MOVE_NO_CLEAR_ACTIVE_ID = 32768_int32 !< ImGuiNavMoveFlags_NoClearActiveId.
integer(int32), parameter :: UI_ACTIVATE_PREFER_INPUT = 1_int32       !< ImGuiActivateFlags_PreferInput.
integer(int32), parameter :: UI_ACTIVATE_PREFER_TWEAK = 2_int32       !< ImGuiActivateFlags_PreferTweak.
integer(int32), parameter :: UI_ACTIVATE_TRY_TO_PRESERVE_STATE = 4_int32 !< ImGuiActivateFlags_TryToPreserveState.
integer(int32), parameter :: UI_ACTIVATE_FROM_TABBING = 8_int32       !< ImGuiActivateFlags_FromTabbing.
integer(int32), parameter :: UI_ACTIVATE_FROM_SHORTCUT = 16_int32     !< ImGuiActivateFlags_FromShortcut.
integer(int32), parameter :: UI_ACTIVATE_FROM_FOCUS_API = 32_int32    !< ImGuiActivateFlags_FromFocusApi.
real(c_float),  parameter :: NAV_ACTIVATE_HIGHLIGHT_TIMER = 0.10_c_float !< NAV_ACTIVATE_HIGHLIGHT_TIMER [s].
integer(int32), parameter :: SCROLL_EDGE_X = 1_int32                  !< ImGuiScrollFlags_KeepVisibleEdgeX.
integer(int32), parameter :: SCROLL_EDGE_Y = 2_int32                  !< ImGuiScrollFlags_KeepVisibleEdgeY.
integer(int32), parameter :: SCROLL_CENTER_Y = 32_int32               !< ImGuiScrollFlags_AlwaysCenterY.

type :: ui_nav_item
   !< A navigation request's result (Dear ImGui's `ImGuiNavItemData`).
   integer(int32) :: window = 0_int32                  !< Window (0: none).
   integer(int32) :: id = 0_int32                      !< ID (0: none).
   integer(int32) :: focus_scope_id = 0_int32          !< FocusScopeId.
   real(c_float)  :: rect_rel(4) = 0.0_c_float         !< RectRel: the item's navigation rect, relative to the window.
   integer(int32) :: item_flags = 0_int32              !< ItemFlags.
   real(c_float)  :: dist_box = huge(1.0_c_float)      !< DistBox.
   real(c_float)  :: dist_center = huge(1.0_c_float)   !< DistCenter.
   real(c_float)  :: dist_axial = huge(1.0_c_float)    !< DistAxial.
   integer(int64) :: selection_user_data = -1_int64    !< SelectionUserData (ImGuiSelectionUserData_Invalid).
endtype ui_nav_item

abstract interface
   function ui_calc_text_size_fn(text, wrap_width) result(text_size)
   !< The size of a text at the current font size (Dear ImGui's `CalcTextSize(text, NULL, false, wrap_width)`).
   import :: c_float
   implicit none
   character(len=*), intent(in) :: text         !< Text (UTF-8), already cut at `##` by the caller.
   real(c_float),    intent(in) :: wrap_width   !< Wrap width (<= 0: no wrapping) [pixels].
   real(c_float)                :: text_size(2) !< Width and height [pixels].
   endfunction ui_calc_text_size_fn
endinterface

type :: ui_popup_data
   !< A popup open or begun (Dear ImGui's `ImGuiPopupData`).
   integer(int32) :: popup_id = 0_int32               !< PopupId.
   integer(int32) :: window = 0_int32                 !< Window (0: not begun yet since opened).
   integer(int32) :: restore_nav_window = 0_int32     !< RestoreNavWindow: the window focused when it opened.
   integer(int32) :: parent_nav_layer = -1_int32      !< ParentNavLayer.
   integer(int32) :: open_frame_count = -1_int32      !< OpenFrameCount.
   integer(int32) :: open_parent_id = 0_int32         !< OpenParentId: the ID stack's top where it opened.
   real(c_float)  :: open_popup_pos(2) = [0.0_c_float, 0.0_c_float] !< OpenPopupPos: where it appears (the mouse, + 1 in x).
   real(c_float)  :: open_mouse_pos(2) = [0.0_c_float, 0.0_c_float] !< OpenMousePos.
endtype ui_popup_data

type :: ui_window
   !< A window (Dear ImGui's `ImGuiWindow` with its `DC`, `ImGuiWindowTempData`), the parts the logic needs.
   character(len=:), allocatable :: name                   !< Name, as given to `Begin` (incl. `##`/`###`).
   integer(int32)  :: id = 0_int32                         !< ID: `ImHashStr(name)`.
   integer(int32)  :: flags = 0_int32                      !< ImGuiWindowFlags of this frame.
   integer(int32)  :: flags_prev = 0_int32                 !< ImGuiWindowFlags of the previous frame.
   integer(int32)  :: child_flags = 0_int32                !< ImGuiChildFlags.
   integer(int32)  :: move_id = 0_int32                    !< `GetID("#MOVE")`: the title bar's ID.
   integer(int32)  :: child_id = 0_int32                   !< ID of the child window as an item of its parent.
   real(c_float)   :: pos(2) = 0.0_c_float                 !< Position [pixels].
   real(c_float)   :: size(2) = 0.0_c_float                !< Size, collapsed or not [pixels].
   real(c_float)   :: size_full(2) = 0.0_c_float           !< Size when not collapsed [pixels].
   real(c_float)   :: content_size(2) = 0.0_c_float        !< Size of the contents, last frame [pixels].
   real(c_float)   :: content_size_ideal(2) = 0.0_c_float  !< Ideal size of the contents (auto-fit) [pixels].
   real(c_float)   :: content_size_explicit(2) = 0.0_c_float !< Contents size given by `SetNextWindowContentSize`.
   real(c_float)   :: window_padding(2) = 0.0_c_float      !< Padding locked for the frame [pixels].
   real(c_float)   :: window_rounding = 0.0_c_float        !< Rounding locked for the frame [pixels].
   real(c_float)   :: window_border_size = 0.0_c_float     !< Border size locked for the frame [pixels].
   real(c_float)   :: title_bar_height = 0.0_c_float       !< Title bar height [pixels].
   real(c_float)   :: menu_bar_height = 0.0_c_float        !< Menu bar height [pixels].
   real(c_float)   :: deco_outer_x1 = 0.0_c_float          !< DecoOuterSizeX1: decoration left of the contents.
   real(c_float)   :: deco_outer_y1 = 0.0_c_float          !< DecoOuterSizeY1: decoration above (title, menu bars).
   real(c_float)   :: deco_outer_x2 = 0.0_c_float          !< DecoOuterSizeX2: decoration right (scrollbar).
   real(c_float)   :: deco_outer_y2 = 0.0_c_float          !< DecoOuterSizeY2: decoration below (scrollbar).
   real(c_float)   :: deco_inner_x1 = 0.0_c_float          !< DecoInnerSizeX1.
   real(c_float)   :: deco_inner_y1 = 0.0_c_float          !< DecoInnerSizeY1.
   real(c_float)   :: scroll(2) = 0.0_c_float              !< Scroll [pixels].
   real(c_float)   :: scroll_max(2) = 0.0_c_float          !< Largest scroll [pixels].
   real(c_float)   :: scroll_target(2) = FLT_MAX           !< Scroll target (FLT_MAX: none).
   real(c_float)   :: scroll_target_center_ratio(2) = 0.5_c_float !< Scroll target's centre ratio.
   real(c_float)   :: scroll_target_edge_snap_dist(2) = 0.0_c_float !< Scroll target's edge snap distance.
   real(c_float)   :: scrollbar_sizes(2) = 0.0_c_float     !< Vertical scrollbar's width, horizontal one's height.
   logical         :: scrollbar_x = .false.                !< A horizontal scrollbar.
   logical         :: scrollbar_y = .false.                !< A vertical scrollbar.
   integer(int32)  :: scrollbar_x_history = 0_int32        !< ScrollbarXStabilizeToggledHistory (8 bits).
   logical         :: scrollbar_x_stabilize = .false.      !< ScrollbarXStabilizeEnabled.
   logical         :: active = .false.                     !< Begun this frame.
   logical         :: was_active = .false.                 !< Begun last frame.
   logical         :: write_accessed = .false.             !< Written to this frame (fallback window).
   logical         :: collapsed = .false.                  !< Collapsed.
   logical         :: want_collapse_toggle = .false.       !< Toggle the collapse at the next Begin.
   logical         :: skip_items = .false.                 !< Items are skipped (collapsed, hidden).
   logical         :: appearing = .false.                  !< Appearing this frame.
   logical         :: hidden = .false.                     !< Hidden this frame.
   logical         :: is_fallback_window = .false.         !< The implicit "Debug##Default" window.
   logical         :: has_close_button = .false.           !< Begun with a close flag.
   logical         :: is_explicit_child = .false.          !< IsExplicitChild (focus order bookkeeping).
   integer(int32)  :: resize_border_hovered = -1_int32     !< Border hovered (0 left .. 3 down, -1 none).
   integer(int32)  :: resize_border_held = -1_int32        !< Border held (-1 none).
   integer(int32)  :: begin_count = 0_int32                !< Begin calls this frame.
   integer(int32)  :: begin_order_within_parent = 0_int32  !< Order among its parent's children.
   integer(int32)  :: begin_order_within_context = 0_int32 !< Order among this frame's windows.
   integer(int32)  :: focus_order = -1_int32               !< Index in the focus order, 1-based (-1: none).
   integer(int32)  :: auto_fit_frames_x = -1_int32         !< Frames of auto-fit left, x.
   integer(int32)  :: auto_fit_frames_y = -1_int32         !< Frames of auto-fit left, y.
   logical         :: auto_fit_only_grows = .false.        !< Auto-fit only grows the size.
   integer(int32)  :: hidden_frames_can_skip = 0_int32     !< HiddenFramesCanSkipItems.
   integer(int32)  :: hidden_frames_cannot_skip = 0_int32  !< HiddenFramesCannotSkipItems.
   integer(int32)  :: hidden_frames_render_only = 0_int32  !< HiddenFramesForRenderOnly.
   integer(int32)  :: set_pos_allow = 0_int32              !< SetWindowPosAllowFlags (ImGuiCond).
   integer(int32)  :: set_size_allow = 0_int32             !< SetWindowSizeAllowFlags.
   integer(int32)  :: set_collapsed_allow = 0_int32        !< SetWindowCollapsedAllowFlags.
   real(c_float)   :: set_pos_val(2) = FLT_MAX             !< Position kept for a pivot.
   real(c_float)   :: set_pos_pivot(2) = FLT_MAX           !< Pivot kept.
   integer(int32)  :: last_frame_active = -1_int32         !< Last frame begun.
   integer(int32)  :: last_frame_just_focused = -1_int32   !< Last frame focused.
   real(c_float)   :: last_time_active = -1.0_c_float      !< Time last begun [s].
   real(c_float)   :: font_ref_size = 0.0_c_float          !< Font size locked at Begin [pixels].
   integer(int32)  :: parent = 0_int32                     !< Parent window (handle, 0: none).
   integer(int32)  :: parent_in_begin_stack = 0_int32      !< Window below in the Begin stack.
   integer(int32)  :: root = 0_int32                       !< RootWindow.
   integer(int32)  :: root_popup_tree = 0_int32            !< RootWindowPopupTree.
   integer(int32)  :: root_title_bar = 0_int32             !< RootWindowForTitleBarHighlight.
   integer(int32)  :: root_nav = 0_int32                   !< RootWindowForNav.
   integer(int32)  :: nav_last_child = 0_int32             !< NavLastChildNavWindow.
   integer(int32)  :: nav_last_ids(0:1) = 0_int32          !< Last focused ID per navigation layer.
   integer(int32)  :: bg_click_flags = 0_int32             !< ImGuiWindowBgClickFlags.
   integer(int32)  :: settings = 0_int32                   !< Settings entry (index, 0: none).
   real(c_float)   :: outer_rect_clipped(4) = 0.0_c_float  !< Rect clipped by the host.
   real(c_float)   :: inner_rect(4) = 0.0_c_float          !< Rect inside the decorations.
   real(c_float)   :: inner_clip_rect(4) = 0.0_c_float     !< Clip rect of the contents.
   real(c_float)   :: work_rect(4) = 0.0_c_float           !< Work rect of the contents.
   real(c_float)   :: parent_work_rect(4) = 0.0_c_float    !< Work rect of the parent (columns, tables).
   real(c_float)   :: clip_rect(4) = 0.0_c_float           !< Current clip rect (top of the clip stack).
   real(c_float)   :: content_region_rect(4) = 0.0_c_float !< Content region rect (legacy, used by avail).
   type(id_stack)  :: ids                                  !< ID stack.
   real(c_float), allocatable :: clip_stack(:,:)           !< Clip rect stack (draw list's `_ClipRectStack`).
   integer(int32)  :: n_clip = 0_int32                     !< Clip rects stacked.
   ! DC (ImGuiWindowTempData)
   real(c_float)   :: cursor_pos(2) = 0.0_c_float          !< DC.CursorPos [pixels].
   real(c_float)   :: cursor_pos_prev_line(2) = 0.0_c_float !< DC.CursorPosPrevLine.
   real(c_float)   :: cursor_start_pos(2) = 0.0_c_float    !< DC.CursorStartPos.
   real(c_float)   :: cursor_max_pos(2) = 0.0_c_float      !< DC.CursorMaxPos.
   real(c_float)   :: ideal_max_pos(2) = 0.0_c_float       !< DC.IdealMaxPos.
   real(c_float)   :: curr_line_size(2) = 0.0_c_float      !< DC.CurrLineSize.
   real(c_float)   :: prev_line_size(2) = 0.0_c_float      !< DC.PrevLineSize.
   real(c_float)   :: curr_line_text_base_offset = 0.0_c_float !< DC.CurrLineTextBaseOffset.
   real(c_float)   :: prev_line_text_base_offset = 0.0_c_float !< DC.PrevLineTextBaseOffset.
   logical         :: is_same_line = .false.               !< DC.IsSameLine.
   logical         :: is_set_pos = .false.                 !< DC.IsSetPos.
   real(c_float)   :: indent = 0.0_c_float                 !< DC.Indent.x.
   real(c_float)   :: columns_offset = 0.0_c_float         !< DC.ColumnsOffset.x.
   real(c_float)   :: group_offset = 0.0_c_float           !< DC.GroupOffset.x.
   real(c_float)   :: menu_bar_offset(2) = 0.0_c_float     !< DC.MenuBarOffset.
   logical         :: menu_bar_appending = .false.         !< DC.MenuBarAppending: between BeginMenuBar and EndMenuBar.
   integer(int32)  :: nav_layer_current = 0_int32          !< DC.NavLayerCurrent.
   integer(int32)  :: nav_layers_active_mask = 0_int32     !< DC.NavLayersActiveMask.
   integer(int32)  :: nav_layers_active_mask_next = 0_int32 !< DC.NavLayersActiveMaskNext.
   logical         :: nav_window_has_scroll_y = .false.    !< DC.NavWindowHasScrollY.
   integer(int32)  :: layout_type = UI_LAYOUT_VERTICAL     !< DC.LayoutType.
   integer(int32)  :: parent_layout_type = UI_LAYOUT_VERTICAL !< DC.ParentLayoutType.
   real(c_float)   :: item_width = 0.0_c_float             !< DC.ItemWidth.
   real(c_float)   :: item_width_default = 0.0_c_float     !< DC.ItemWidthDefault.
   real(c_float)   :: text_wrap_pos = -1.0_c_float         !< DC.TextWrapPos.
   integer(int32)  :: window_item_status_flags = 0_int32   !< DC.WindowItemStatusFlags.
   integer(int32)  :: child_item_status_flags = 0_int32    !< DC.ChildItemStatusFlags.
   integer(int32), allocatable :: child_windows(:)         !< DC.ChildWindows (handles).
   integer(int32)  :: n_child_windows = 0_int32            !< Children this frame.
   real(c_float), allocatable :: item_width_stack(:)       !< DC.ItemWidthStack.
   integer(int32)  :: n_item_width = 0_int32               !< Item widths stacked.
   real(c_float), allocatable :: text_wrap_pos_stack(:)    !< DC.TextWrapPosStack.
   integer(int32)  :: n_text_wrap_pos = 0_int32            !< Wrap positions stacked.
   integer(int32)  :: tree_depth = 0_int32                 !< DC.TreeDepth: tree nodes pushed.
   type(ui_storage) :: state_storage                       !< StateStorage: tree nodes' open states, by ID.
   integer(int32)  :: current_table = 0_int32              !< DC.CurrentTableIdx: the table it is in (handle, 0: none;
                                                           !< P21, figure_ui_table).
   ! popups (P19, P22: figure_ui_popup)
   integer(int32)  :: popup_id = 0_int32                   !< PopupId: the popup it was last begun as.
   integer(int32)  :: auto_pos_last_direction = -1_int32   !< AutoPosLastDirection (`ImGuiDir`, -1: none).
   real(c_float)   :: nav_rect_rel(4, 0:1) = 0.0_c_float   !< NavRectRel: the focused item's rect per navigation layer,
                                                           !< relative to `cursor_start_pos`.
   ! keyboard navigation (P23)
   real(c_float)   :: nav_preferred_scoring_pos_rel(2, 0:1) = huge(1.0_c_float) !< NavPreferredScoringPosRel per layer
                                                           !< (FLT_MAX: none), relative to `cursor_start_pos`.
   logical         :: nav_is_scroll_pushable_x = .true.    !< DC.NavIsScrollPushableX: not in a table's cell.
   logical         :: nav_hide_highlight_one_frame = .false. !< DC.NavHideHighlightOneFrame.
   integer(int32)  :: begin_count_previous_frame = 0_int32 !< BeginCountPreviousFrame (P23: `EndMenu`).
   ! menus and modals (P22: figure_ui_menu, figure_ui_popup)
   integer(int32)  :: menu_widths(0:3) = 0_int32           !< DC.MenuColumns.Widths: icon, label, shortcut, mark.
   integer(int32)  :: menu_offsets(0:3) = 0_int32          !< DC.MenuColumns.OffsetIcon, OffsetLabel, ... OffsetMark.
   integer(int32)  :: menu_spacing = 0_int32               !< DC.MenuColumns.Spacing.
   integer(int32)  :: menu_total_width = 0_int32           !< DC.MenuColumns.TotalWidth.
   integer(int32)  :: menu_next_total_width = 0_int32      !< DC.MenuColumns.NextTotalWidth.
   integer(int32)  :: modal_dim_bg_color = 0_int32         !< DC.ModalDimBgColor (`ImU32`).
   ! drawing
   type(ui_draw_list) :: draw_list                         !< Its draw list (`DrawListInst`).
   integer(int32)  :: dl_window = 0_int32                  !< Window whose list it draws into (`DrawList`: its own,
                                                           !< its parent's while a child's decorations are drawn there).
   ! docking (P24: figure_ui_dock, figure_ui_dock_data)
   integer(int32)  :: tab_id = 0_int32                     !< TabId: `GetID("#TAB")`.
   integer(int32)  :: dock_id = 0_int32                    !< DockId: the node it is docked in, or will be.
   integer(int32)  :: dock_order = -1_int32                !< DockOrder: its tab's order, saved (-1: none).
   integer(int32)  :: dock_node = 0_int32                  !< DockNode (handle of `ctx%dock%nodes`, 0: none).
   integer(int32)  :: dock_node_as_host = 0_int32          !< DockNodeAsHost: the node it hosts (0: none).
   logical         :: dock_is_active = .false.             !< DockIsActive: docked, in a node shown with a host.
   logical         :: dock_node_is_visible = .false.       !< DockNodeIsVisible.
   logical         :: dock_tab_is_visible = .false.        !< DockTabIsVisible: its tab selected, its contents shown.
   logical         :: dock_tab_want_close = .false.        !< DockTabWantClose.
   integer(int32)  :: set_dock_allow = 0_int32             !< SetWindowDockAllowFlags (ImGuiCond).
   integer(int32)  :: dock_style(9) = 0_int32              !< DockStyle.Colors: the tab colours kept at Begin (`ImU32`).
   integer(int32)  :: dock_tab_item_status_flags = 0_int32 !< DC.DockTabItemStatusFlags.
   real(c_float)   :: dock_tab_item_rect(4) = 0.0_c_float  !< DC.DockTabItemRect.
   integer(int32)  :: hit_test_hole_size(2) = 0_int32      !< HitTestHoleSize (`ImVec2ih`, 0: no hole).
   integer(int32)  :: hit_test_hole_offset(2) = 0_int32    !< HitTestHoleOffset (`ImVec2ih`).
endtype ui_window

type :: ui_group_data
   !< A group (Dear ImGui's `ImGuiGroupData`).
   integer(int32) :: window_id = 0_int32                        !< Window's ID.
   real(c_float)  :: backup_cursor_pos(2) = 0.0_c_float         !< Cursor.
   real(c_float)  :: backup_cursor_pos_prev_line(2) = 0.0_c_float !< Previous line's cursor.
   real(c_float)  :: backup_cursor_max_pos(2) = 0.0_c_float     !< Largest cursor.
   real(c_float)  :: backup_indent = 0.0_c_float                !< Indent.
   real(c_float)  :: backup_group_offset = 0.0_c_float          !< Group offset.
   real(c_float)  :: backup_curr_line_size(2) = 0.0_c_float     !< Line size.
   real(c_float)  :: backup_curr_line_text_base_offset = 0.0_c_float !< Line's text base offset.
   integer(int32) :: backup_active_id_is_alive = 0_int32        !< ActiveIdIsAlive.
   logical        :: backup_hovered_id_is_alive = .false.       !< HoveredId != 0.
   logical        :: backup_is_same_line = .false.              !< IsSameLine.
   logical        :: backup_any_id_edited = .false.             !< AnyIdHasBeenEditedThisFrame.
   logical        :: backup_deactivated_id_is_alive = .false.   !< DeactivatedItemData.IsAlive.
   logical        :: emit_item = .true.                         !< Emit the group as an item.
endtype ui_group_data

type :: ui_context
   !< The core's context (Dear ImGui's `ImGuiContext`, the parts P17-P18 need).
   type(io_state)  :: io                                   !< Input.
   type(ui_style)  :: style                                !< Style.
   procedure(ui_calc_text_size_fn), pointer, nopass :: calc_text_size => null() !< Text measurement (the font's).
   real(c_float)   :: font_size = 13.0_c_float             !< Current font size (`g.FontSize`) [pixels].
   real(c_float)   :: display_size(2) = [1280.0_c_float, 720.0_c_float] !< Main viewport's size [pixels].
   real(c_float)   :: work_inset_min(2) = 0.0_c_float      !< Main viewport's WorkInsetMin: locked for the frame (>= 0).
   real(c_float)   :: work_inset_max(2) = 0.0_c_float      !< Main viewport's WorkInsetMax: locked for the frame (>= 0).
   real(c_float)   :: build_work_inset_min(2) = 0.0_c_float !< BuildWorkInsetMin: this frame's side bars, next frame's.
   real(c_float)   :: build_work_inset_max(2) = 0.0_c_float !< BuildWorkInsetMax: this frame's side bars, next frame's.
   real(c_float)   :: work_pos(2) = 0.0_c_float            !< Main viewport's WorkPos [pixels].
   real(c_float)   :: work_size(2) = [1280.0_c_float, 720.0_c_float] !< Main viewport's WorkSize [pixels].
   ! configuration (ImGuiIO)
   logical         :: config_windows_resize_from_edges = .true.        !< io.ConfigWindowsResizeFromEdges.
   logical         :: config_windows_move_from_title_bar_only = .false. !< io.ConfigWindowsMoveFromTitleBarOnly.
   logical         :: config_scrollbar_scroll_by_page = .true.          !< io.ConfigScrollbarScrollByPage.
   logical         :: config_nav_cursor_visible_auto = .true.           !< io.ConfigNavCursorVisibleAuto.
   logical         :: config_nav_enabled = .true.                       !< ImGuiConfigFlags_NavEnableKeyboard set.
   real(c_float)   :: ini_saving_rate = 5.0_c_float                     !< io.IniSavingRate [s].
   ! frame
   integer(int32)  :: frame_count = 0_int32                !< Frames begun (`g.FrameCount`).
   integer(int32)  :: frame_count_ended = -1_int32         !< Last frame ended.
   logical         :: within_frame_scope = .false.         !< Between NewFrame and EndFrame.
   logical         :: within_frame_scope_with_implicit_window = .false. !< The fallback window is begun.
   integer(int32)  :: windows_active_count = 0_int32       !< Windows begun this frame.
   ! windows
   type(ui_window), allocatable :: windows(:)              !< Windows, by handle.
   integer(int32)  :: n_windows = 0_int32                  !< Windows created.
   integer(int32), allocatable :: order(:)                 !< Display order, back to front (`g.Windows`).
   integer(int32), allocatable :: focus(:)                 !< Focus order, back to front (`g.WindowsFocusOrder`).
   integer(int32)  :: n_focus = 0_int32                    !< Windows in the focus order.
   integer(int32), allocatable :: sort_buffer(:)           !< Display order being rebuilt (EndFrame).
   integer(int32), allocatable :: stack(:)                 !< Begin stack (`g.CurrentWindowStack`), windows.
   integer(int32), allocatable :: stack_item(:,:)          !< Begin stack: parent's last item (ID, item, status flags).
   real(c_float),  allocatable :: stack_item_rect(:,:)     !< Begin stack: parent's last item rect.
   real(c_float),  allocatable :: stack_reenable(:)        !< Begin stack: a tooltip's re-enabling of a disabled block
                                                           !< (`DisabledOverrideReenableAlphaBackup`; < 0: none).
   integer(int32)  :: n_stack = 0_int32                    !< Begin stack's depth.
   integer(int32)  :: current_window = 0_int32             !< Current window.
   integer(int32)  :: hovered_window = 0_int32             !< Window under the mouse.
   integer(int32)  :: hovered_window_under_moving = 0_int32 !< Window under the mouse below the moving one.
   integer(int32)  :: hovered_window_before_clear = 0_int32 !< HoveredWindowBeforeClear.
   integer(int32)  :: moving_window = 0_int32              !< Window moved by the mouse.
   integer(int32)  :: wheeling_window = 0_int32            !< Window locked for the wheel.
   integer(int32)  :: nav_window = 0_int32                 !< Focused window (`g.NavWindow`).
   ! IDs
   integer(int32)  :: active_id = 0_int32                  !< Active item.
   integer(int32)  :: active_id_is_alive = 0_int32         !< Active item seen this frame.
   integer(int32)  :: active_id_previous_frame = 0_int32   !< Active item, previous frame.
   integer(int32)  :: active_id_window = 0_int32           !< Active item's window.
   integer(int32)  :: active_id_mouse_button = -1_int32    !< Button activating it.
   integer(int32)  :: active_id_source = UI_SOURCE_NONE    !< Input activating it.
   integer(int32)  :: active_id_disabled_id = 0_int32      !< ActiveIdDisabledId.
   real(c_float)   :: active_id_click_offset(2) = 0.0_c_float !< Click position relative to the item.
   real(c_float)   :: active_id_timer = 0.0_c_float        !< Active for [s].
   logical         :: active_id_is_just_activated = .false. !< Activated this frame.
   logical         :: active_id_allow_overlap = .false.    !< ActiveIdAllowOverlap.
   logical         :: active_id_no_clear_on_focus_loss = .false. !< ActiveIdNoClearOnFocusLoss.
   logical         :: active_id_has_been_pressed_before = .false. !< ActiveIdHasBeenPressedBefore.
   logical         :: active_id_has_been_edited_before = .false. !< ActiveIdHasBeenEditedBefore.
   logical         :: active_id_has_been_edited_this_frame = .false. !< ActiveIdHasBeenEditedThisFrame.
   logical         :: active_id_from_shortcut = .false.    !< ActiveIdFromShortcut.
   logical         :: active_id_using_all_keys = .false.   !< ActiveIdUsingAllKeyboardKeys.
   logical         :: any_id_edited_this_frame = .false.   !< AnyIdHasBeenEditedThisFrame.
   integer(int32)  :: last_active_id = 0_int32             !< Last item activated.
   real(c_float)   :: last_active_id_timer = 0.0_c_float   !< Since the last activation [s].
   integer(int32)  :: deactivated_id = 0_int32             !< DeactivatedItemData.ID.
   integer(int32)  :: deactivated_elapse_frame = 0_int32   !< DeactivatedItemData.ElapseFrame.
   logical         :: deactivated_is_alive = .false.       !< DeactivatedItemData.IsAlive.
   logical         :: deactivated_edited_before = .false.  !< DeactivatedItemData.HasBeenEditedBefore.
   integer(int32)  :: hovered_id = 0_int32                 !< Hovered item.
   integer(int32)  :: hovered_id_previous_frame = 0_int32  !< Hovered item, previous frame.
   real(c_float)   :: hovered_id_timer = 0.0_c_float       !< Hovered for [s].
   real(c_float)   :: hovered_id_not_active_timer = 0.0_c_float !< Hovered not active for [s].
   logical         :: hovered_id_allow_overlap = .false.   !< HoveredIdAllowOverlap.
   logical         :: hovered_id_is_disabled = .false.     !< HoveredIdIsDisabled.
   ! last item, next item, item flags
   integer(int32)  :: last_item_id = 0_int32               !< LastItemData.ID.
   integer(int32)  :: last_item_flags = 0_int32            !< LastItemData.ItemFlags.
   integer(int32)  :: last_item_status = 0_int32           !< LastItemData.StatusFlags.
   real(c_float)   :: last_item_rect(4) = 0.0_c_float      !< LastItemData.Rect.
   real(c_float)   :: last_item_nav_rect(4) = 0.0_c_float  !< LastItemData.NavRect.
   real(c_float)   :: last_item_display_rect(4) = 0.0_c_float !< LastItemData.DisplayRect (with `UI_ISF_HAS_DISPLAY_RECT`).
   real(c_float)   :: last_item_clip_rect(4) = 0.0_c_float !< LastItemData.ClipRect (with `UI_ISF_HAS_CLIP_RECT`).
   integer(int32)  :: next_item_has = 0_int32              !< NextItemData.HasFlags.
   real(c_float)   :: next_item_width = 0.0_c_float        !< NextItemData.Width.
   integer(int32)  :: next_item_flags_set = 0_int32        !< NextItemData.ItemFlagsSet.
   integer(int32)  :: current_item_flags = ImGuiItemFlags_Default_ !< CurrentItemFlags.
   integer(int32), allocatable :: item_flags_stack(:)      !< ItemFlagsStack.
   integer(int32)  :: n_item_flags = 0_int32               !< Item flags stacked.
   integer(int32)  :: disabled_stack_size = 0_int32        !< DisabledStackSize: `BeginDisabled` calls open.
   real(c_float)   :: disabled_alpha_backup = 0.0_c_float  !< DisabledAlphaBackup: the style's alpha before them.
   logical         :: next_item_open_val = .false.         !< NextItemData.OpenVal.
   integer(int32)  :: next_item_open_cond = 0_int32        !< NextItemData.OpenCond.
   integer(int32)  :: next_item_storage_id = 0_int32       !< NextItemData.StorageId.
   ! next window data
   integer(int32)  :: nw_has = 0_int32                     !< NextWindowData.HasFlags.
   real(c_float)   :: nw_pos(2) = 0.0_c_float              !< PosVal.
   real(c_float)   :: nw_pivot(2) = 0.0_c_float            !< PosPivotVal.
   integer(int32)  :: nw_pos_cond = 0_int32                !< PosCond.
   real(c_float)   :: nw_size(2) = 0.0_c_float             !< SizeVal.
   integer(int32)  :: nw_size_cond = 0_int32               !< SizeCond.
   real(c_float)   :: nw_size_constraint(4) = 0.0_c_float  !< SizeConstraintRect (min, max).
   real(c_float)   :: nw_content_size(2) = 0.0_c_float     !< ContentSizeVal.
   real(c_float)   :: nw_scroll(2) = 0.0_c_float           !< ScrollVal.
   logical         :: nw_collapsed = .false.               !< CollapsedVal.
   integer(int32)  :: nw_collapsed_cond = 0_int32          !< CollapsedCond.
   real(c_float)   :: nw_bg_alpha = 1.0_c_float            !< BgAlphaVal.
   integer(int32)  :: nw_child_flags_set = 0_int32         !< ChildFlagsSet.
   integer(int32)  :: nw_child_flags_clear = 0_int32       !< ChildFlagsClear.
   integer(int32)  :: nw_window_flags_set = 0_int32        !< WindowFlagsSet.
   integer(int32)  :: nw_window_flags_clear = 0_int32      !< WindowFlagsClear.
   real(c_float)   :: nw_menu_bar_offset_min(2) = 0.0_c_float !< MenuBarOffsetMinVal.
   integer(int32)  :: nw_dock_id = 0_int32                 !< DockId (P24).
   logical         :: nw_pos_undock = .false.              !< PosUndock: a position set by the program undocks (P24).
   integer(int32)  :: nw_dock_cond = 0_int32               !< DockCond (P24).
   ! groups
   type(ui_group_data), allocatable :: groups(:)           !< GroupStack.
   integer(int32)  :: n_groups = 0_int32                   !< Groups open.
   ! key ownership of the mouse buttons and wheels (slots 1-5 buttons, 6-7 wheels)
   integer(int32)  :: owner_curr(UI_SLOTS) = UI_OWNER_NONE !< OwnerCurr.
   integer(int32)  :: owner_next(UI_SLOTS) = UI_OWNER_NONE !< OwnerNext.
   logical         :: lock_this_frame(UI_SLOTS) = .false.  !< LockThisFrame.
   logical         :: lock_until_release(UI_SLOTS) = .false. !< LockUntilRelease.
   logical         :: mouse_down_owned(0:IO_MOUSE_BUTTONS - 1) = .false. !< io.MouseDownOwned.
   real(c_float)   :: mouse_stationary_timer = 0.0_c_float !< MouseStationaryTimer [s].
   real(c_float)   :: mouse_last_valid_pos(2) = 0.0_c_float !< MouseLastValidPos.
   integer(int32)  :: mouse_cursor = ImGuiMouseCursor_Arrow !< Mouse cursor requested.
   logical         :: mouse_draw_cursor = .false.          !< io.MouseDrawCursor: `Render` draws the software cursor
                                                           !< (FIGURE: the recordings with an input script).
   ! navigation (the parts mouse use reaches)
   integer(int32)  :: nav_id = 0_int32                     !< Focused item (`g.NavId`).
   integer(int32)  :: nav_layer = UI_LAYER_MAIN            !< NavLayer.
   logical         :: nav_id_is_alive = .false.            !< NavIdIsAlive.
   logical         :: nav_init_request = .false.           !< NavInitRequest.
   integer(int32)  :: nav_init_result_id = 0_int32         !< NavInitResult.ID.
   logical         :: nav_any_request = .false.            !< NavAnyRequest.
   logical         :: nav_cursor_visible = .false.         !< NavCursorVisible.
   logical         :: nav_highlight_item_under_nav = .false. !< NavHighlightItemUnderNav.
   integer(int32)  :: nav_just_moved_to_id = 0_int32       !< NavJustMovedToId: the item the init just focused.
   integer(int32)  :: nav_input_source = 2_int32           !< NavInputSource (ImGuiInputSource_Keyboard at start).
   ! focus scopes and multi-selection (P21: figure_ui_multiselect_data's types, figure_ui_multiselect_item's and
   ! figure_ui_multiselect's calls)
   integer(int32), allocatable :: focus_scope_ids(:)       !< FocusScopeStack beyond each window's own scope (`Begin`'s,
                                                           !< `ui_window_nav_root_focus_scope`): the IDs pushed.
   integer(int32), allocatable :: focus_scope_windows(:)   !< ... the windows they were pushed in (`WindowID`).
   integer(int32)  :: n_focus_scopes = 0_int32             !< Focus scopes pushed.
   integer(int32)  :: nav_focus_scope_id = 0_int32         !< NavFocusScopeId.
   integer(int32)  :: nav_focus_route(16) = 0_int32        !< NavFocusRoute: the focus scopes, innermost first.
   integer(int32)  :: n_nav_focus_route = 0_int32          !< Its entries.
   integer(int32)  :: nav_init_result_focus_scope_id = 0_int32 !< NavInitResult.FocusScopeId.
   integer(int32)  :: nav_init_result_item_flags = 0_int32 !< NavInitResult.ItemFlags.
   integer(int32)  :: nav_just_moved_to_focus_scope_id = 0_int32 !< NavJustMovedToFocusScopeId.
   integer(int32)  :: nav_just_moved_from_focus_scope_id = 0_int32 !< NavJustMovedFromFocusScopeId.
   integer(int32)  :: nav_just_moved_to_key_mods = 0_int32 !< NavJustMovedToKeyMods.
   logical         :: nav_just_moved_to_is_tabbing = .false. !< NavJustMovedToIsTabbing.
   logical         :: nav_just_moved_to_has_selection_data = .false. !< NavJustMovedToHasSelectionData.
   type(ui_ms_temp), allocatable :: ms_temp(:)             !< MultiSelectTempData: the scopes open, by nesting level.
   integer(int32)  :: ms_stacked = 0_int32                 !< MultiSelectTempDataStacked (`CurrentMultiSelect`: the
                                                           !< last; 0: none).
   type(ui_ms_state), allocatable :: ms_states(:)          !< MultiSelectStorage: the scopes' persistent states.
   integer(int32)  :: n_ms_states = 0_int32                !< States.
   type(ui_box_select) :: box_select                       !< BoxSelectState.
   integer(int64)  :: next_item_selection_user_data = UI_SEL_INVALID !< NextItemData.SelectionUserData (ItemAdd does
                                                           !< not clear it).
   integer(int32)  :: next_item_focus_scope_id = 0_int32   !< NextItemData.FocusScopeId.
   ! wheel
   real(c_float)   :: wheeling_ref_mouse_pos(2) = 0.0_c_float !< WheelingWindowRefMousePos.
   real(c_float)   :: wheeling_release_timer = 0.0_c_float !< WheelingWindowReleaseTimer [s].
   integer(int32)  :: wheeling_start_frame = -1_int32      !< WheelingWindowStartFrame.
   integer(int32)  :: wheeling_scrolled_frame = -1_int32   !< WheelingWindowScrolledFrame.
   real(c_float)   :: wheeling_axis_avg(2) = 0.0_c_float   !< WheelingAxisAvg.
   real(c_float)   :: wheeling_remainder(2) = 0.0_c_float  !< WheelingWindowWheelRemainder.
   ! resizing, scrollbars
   real(c_float)   :: windows_border_hover_padding = 0.0_c_float !< WindowsBorderHoverPadding.
   real(c_float)   :: resize_border_expected_rect(4) = 0.0_c_float !< WindowResizeBorderExpectedRect.
   logical         :: resize_relative_mode = .false.       !< WindowResizeRelativeMode.
   integer(int32)  :: scrollbar_seek_mode = 0_int32        !< ScrollbarSeekMode.
   real(c_float)   :: scrollbar_click_delta = 0.0_c_float  !< ScrollbarClickDeltaToGrabCenter.
   real(c_float)   :: dim_bg_ratio = 0.0_c_float           !< DimBgRatio.
   ! settings (in memory)
   character(len=:), allocatable :: settings_name(:)       !< Settings: window names.
   integer(int32), allocatable :: settings_id(:)           !< Settings: window IDs.
   real(c_float), allocatable :: settings_pos(:,:)         !< Settings: positions (FIGURE's INI: as the windows
                                                           !< have them; Dear ImGui's text: its ImVec2ih values).
   real(c_float), allocatable :: settings_size(:,:)        !< Settings: sizes (as `settings_pos`).
   logical, allocatable :: settings_collapsed(:)           !< Settings: collapsed.
   logical, allocatable :: settings_is_child(:)            !< Settings: a child window.
   logical, allocatable :: settings_want_apply(:)          !< Settings: to apply to an existing window.
   integer(int32), allocatable :: settings_dock_id(:)      !< Settings: DockId (P24, 0: none).
   integer(int32), allocatable :: settings_dock_order(:)   !< Settings: DockOrder (P24, -1: none).
   integer(int32)  :: n_settings = 0_int32                 !< Settings entries.
   real(c_float)   :: settings_dirty_timer = 0.0_c_float   !< SettingsDirtyTimer [s].
   logical         :: want_save_ini = .false.              !< io.WantSaveIniSettings.
   character(len=:), allocatable :: settings_file          !< FIGURE's settings file (figure_ui_settings; unset:
                                                           !< none, the program told by `want_save_ini`).
   character(len=:), allocatable :: settings_extra         !< The sections and keys of the last settings loaded that
                                                           !< no handler reads, kept as INI text and saved back.
   procedure(ui_settings_hook_fn), pointer, nopass :: settings_save_hook => null() !< Saves the settings when the
                                                           !< dirty timer runs out (io.IniFilename set).
   character(len=1024) :: name_buf = ''                    !< Scratch buffer for child window names.
   ! fonts and drawing
   type(font_atlas) :: atlas                               !< Font atlas (`g.IO.Fonts`; not copied once initialised).
   integer(int32)  :: font = 0_int32                       !< Current font (`g.Font`; 0: none, the text measured by
                                                           !< `calc_text_size` and not drawn).
   type(c_ptr)     :: atlas_ref = c_null_ptr               !< The atlas' texture as the draw commands reference it
                                                           !< (`TexRef`): its current texture's record's address
                                                           !< (`font_atlas%tex_ref`, `ui_atlas_retarget`).
   integer(int64)  :: atlas_version = -1_int64             !< The atlas' texture version the shared data hold.
   type(ui_draw_shared) :: draw_shared                     !< `g.DrawListSharedData`.
   real(c_float)   :: fb_scale(2) = 1.0_c_float            !< Main viewport's framebuffer scale.
   type(ui_draw_list) :: bg_list                           !< Main viewport's background list.
   type(ui_draw_list) :: fg_list                           !< Main viewport's foreground list.
   integer(int32)  :: bg_frame = -1_int32                  !< Frame the background list was last set up.
   integer(int32)  :: fg_frame = -1_int32                  !< Frame the foreground list was last set up.
   logical         :: draw_callbacks(RENDER_RESET:RENDER_SAMPLER_NEAREST) = .false. !< The platform io's
                                                           !< `DrawCallback_ResetRenderState`, `_SetSamplerFromTex`,
                                                           !< `_SetSamplerLinear`, `_SetSamplerNearest` registered (by
                                                           !< the renderer; FIGURE's modes register them all).
   ! value widgets (P19, figure_ui_widgets_value)
   real(c_float)   :: drag_current_accum = 0.0_c_float     !< DragCurrentAccum: a drag's delta not yet applied.
   logical         :: drag_current_accum_dirty = .false.   !< DragCurrentAccumDirty.
   real(c_float)   :: drag_speed_default_ratio = 1.0_c_float / 100.0_c_float !< DragSpeedDefaultRatio.
   real(c_float)   :: slider_grab_click_offset = 0.0_c_float !< SliderGrabClickOffset [pixels].
   real(c_float)   :: slider_current_accum = 0.0_c_float   !< SliderCurrentAccum: the keyboard's steps not applied (P23).
   logical         :: slider_current_accum_dirty = .false. !< SliderCurrentAccumDirty (P23).
   integer(int64)  :: active_id_value_on_activation = 0_int64 !< ActiveIdValueOnActivation's bytes (up to 8).
   ! popups (P19, P22: figure_ui_popup)
   type(ui_popup_data), allocatable :: open_popups(:)      !< OpenPopupStack: the popups open, by level.
   integer(int32)  :: n_open_popups = 0_int32              !< Popups open.
   type(ui_popup_data), allocatable :: begin_popups(:)     !< BeginPopupStack: the popups begun, by level.
   integer(int32)  :: n_begin_popups = 0_int32             !< Popups begun.
   integer(int32)  :: begin_combo_depth = 0_int32          !< BeginComboDepth.
   real(c_float)   :: nav_init_result_rect(4) = 0.0_c_float !< NavInitResult.RectRel.
   ! hover delays, tooltips, menus (P22: figure_ui_window, figure_ui_menu)
   integer(int32)  :: hover_item_delay_id = 0_int32        !< HoverItemDelayId: the item asking for a delay this frame.
   integer(int32)  :: hover_item_delay_id_previous_frame = 0_int32 !< HoverItemDelayIdPreviousFrame.
   real(c_float)   :: hover_item_delay_timer = 0.0_c_float !< HoverItemDelayTimer [s].
   real(c_float)   :: hover_item_delay_clear_timer = 0.0_c_float !< HoverItemDelayClearTimer [s].
   integer(int32)  :: hover_item_unlocked_stationary_id = 0_int32 !< HoverItemUnlockedStationaryId.
   integer(int32)  :: hover_window_unlocked_stationary_id = 0_int32 !< HoverWindowUnlockedStationaryId.
   integer(int32)  :: tooltip_override_count = 0_int32     !< TooltipOverrideCount: tooltips replaced this frame.
   integer(int32)  :: tooltip_previous_window = 0_int32    !< TooltipPreviousWindow: the last tooltip begun (0: none).
   integer(int32)  :: begin_menu_depth = 0_int32           !< BeginMenuDepth: child menus begun, nested.
   integer(int32), allocatable :: menus_id_submitted(:)    !< MenusIdSubmittedThisFrame.
   integer(int32)  :: n_menus_id_submitted = 0_int32       !< ... count.
   ! drag and drop (P22: figure_ui_dragdrop; `ImGuiPayload` as `dd_payload_*`)
   logical         :: drag_drop_active = .false.           !< DragDropActive.
   logical         :: drag_drop_within_source = .false.    !< DragDropWithinSource.
   logical         :: drag_drop_within_target = .false.    !< DragDropWithinTarget.
   integer(int32)  :: drag_drop_source_flags = 0_int32     !< DragDropSourceFlags.
   integer(int32)  :: drag_drop_source_frame_count = -1_int32 !< DragDropSourceFrameCount.
   integer(int32)  :: drag_drop_mouse_button = -1_int32    !< DragDropMouseButton.
   real(c_float)   :: drag_drop_target_rect(4) = 0.0_c_float !< DragDropTargetRect.
   real(c_float)   :: drag_drop_target_clip_rect(4) = 0.0_c_float !< DragDropTargetClipRect.
   integer(int32)  :: drag_drop_target_id = 0_int32        !< DragDropTargetId.
   integer(int32)  :: drag_drop_accept_flags_curr = 0_int32 !< DragDropAcceptFlagsCurr.
   integer(int32)  :: drag_drop_accept_flags_prev = 0_int32 !< DragDropAcceptFlagsPrev.
   real(c_float)   :: drag_drop_accept_id_curr_rect_surface = 0.0_c_float !< DragDropAcceptIdCurrRectSurface.
   integer(int32)  :: drag_drop_accept_id_curr = 0_int32   !< DragDropAcceptIdCurr.
   integer(int32)  :: drag_drop_accept_id_prev = 0_int32   !< DragDropAcceptIdPrev.
   integer(int32)  :: drag_drop_accept_frame_count = -1_int32 !< DragDropAcceptFrameCount.
   integer(int32)  :: drag_drop_hold_just_pressed_id = 0_int32 !< DragDropHoldJustPressedId.
   integer(int32)  :: dd_payload_source_id = 0_int32       !< DragDropPayload.SourceId.
   integer(int32)  :: dd_payload_source_parent_id = 0_int32 !< DragDropPayload.SourceParentId.
   integer(int32)  :: dd_payload_data_frame_count = -1_int32 !< DragDropPayload.DataFrameCount.
   character(len=32) :: dd_payload_data_type = ''          !< DragDropPayload.DataType (at most 32 characters).
   integer(int8), allocatable :: dd_payload_data(:)        !< DragDropPayload.Data: the bytes copied (grown by doubling).
   integer(int32)  :: dd_payload_data_size = 0_int32       !< DragDropPayload.DataSize.
   logical         :: dd_payload_preview = .false.         !< DragDropPayload.Preview.
   logical         :: dd_payload_delivery = .false.        !< DragDropPayload.Delivery.
   ! text input (P20: figure_ui_widgets_text, figure_ui_textedit, figure_ui_keys)
   type(io_key_routing)      :: keys                       !< The keys' owners and the shortcuts' routes.
   type(ui_text_state)       :: input_text_state           !< InputTextState: the active text field's state.
   type(ui_text_deactivated) :: input_text_deactivated     !< InputTextDeactivatedState.
   type(ui_text_index)       :: input_text_line_index      !< InputTextLineIndex: a multi-line field's lines.
   integer(int32)  :: input_text_reactivate_id = 0_int32   !< InputTextReactivateId.
   integer(int32)  :: temp_input_id = 0_int32              !< TempInputId: a slider's or drag's text input (P20).
   logical         :: config_input_text_cursor_blink = .true. !< io.ConfigInputTextCursorBlink.
   logical         :: config_input_text_enter_keep_active = .false. !< io.ConfigInputTextEnterKeepActive.
   integer(int32)  :: locale_decimal_point = 46_int32      !< PlatformIO.Platform_LocaleDecimalPoint ('.').
   logical         :: want_text_input = .false.            !< io.WantTextInput: a text field wants text this frame.
   integer(int32)  :: want_text_input_next_frame = -1_int32 !< WantTextInputNextFrame (-1: not set).
   logical         :: ime_want_visible = .false.           !< PlatformImeData.WantVisible.
   logical         :: ime_want_text_input = .false.        !< PlatformImeData.WantTextInput.
   real(c_float)   :: ime_input_pos(2) = 0.0_c_float       !< PlatformImeData.InputPos [pixels].
   real(c_float)   :: ime_input_line_height = 0.0_c_float  !< PlatformImeData.InputLineHeight [pixels].
   logical         :: ime_prev_want_visible = .false.      !< PlatformImeDataPrev.WantVisible.
   logical         :: ime_prev_want_text_input = .false.   !< PlatformImeDataPrev.WantTextInput.
   real(c_float)   :: ime_prev_input_pos(2) = -1.0_c_float !< PlatformImeDataPrev.InputPos (initially different).
   real(c_float)   :: ime_prev_input_line_height = 0.0_c_float !< PlatformImeDataPrev.InputLineHeight.
   logical         :: ime_changed = .false.                !< EndFrame found the IME data changed: the platform is to
                                                           !< be told (`Platform_SetImeDataFn`, figure_ui_sdl3's
                                                           !< `sdl3_set_ime_data`).
   procedure(ui_get_clipboard_fn), pointer, nopass :: get_clipboard_text => null() !< Platform_GetClipboardTextFn.
   procedure(ui_set_clipboard_fn), pointer, nopass :: set_clipboard_text => null() !< Platform_SetClipboardTextFn.
   procedure(ui_open_in_shell_fn), pointer, nopass :: open_in_shell => null() !< Platform_OpenInShellFn (G3: a link's
                                                           !< URL opened, figure_ui_widgets_figure's `TextLinkOpenURL`).
   ! colour widgets (P19, figure_ui_widgets_color)
   integer(int32)  :: config_color_edit_flags = 311427072_int32 !< io.ConfigColorEditFlags (`DefaultOptions_`).
   integer(int32)  :: color_edit_current_id = 0_int32      !< ColorEditCurrentID: the outermost colour widget's.
   integer(int32)  :: color_edit_saved_id = 0_int32        !< ColorEditSavedID.
   real(c_float)   :: color_edit_saved_hue = 0.0_c_float   !< ColorEditSavedHue.
   real(c_float)   :: color_edit_saved_sat = 0.0_c_float   !< ColorEditSavedSat.
   integer(int32)  :: color_edit_saved_color = 0_int32     !< ColorEditSavedColor (its alpha 0).
   real(c_float)   :: color_picker_ref(4) = 0.0_c_float    !< ColorPickerRef: the colour when the picker opened.
   ! style and font stacks, error recovery (P18, figure_ui_stack)
   integer(int32), allocatable :: color_stack_idx(:)       !< ColorStack: the colours pushed (`ImGuiCol`).
   real(c_float),  allocatable :: color_stack_val(:,:)     !< ColorStack: their values before the push (r, g, b, a).
   integer(int32)  :: n_color_stack = 0_int32              !< Colours pushed.
   integer(int32), allocatable :: var_stack_idx(:)         !< StyleVarStack: the fields pushed (figure_ui_style's index).
   real(c_float),  allocatable :: var_stack_val(:,:)       !< StyleVarStack: their values before the push.
   integer(int32)  :: n_var_stack = 0_int32                !< Fields pushed.
   integer(int32), allocatable :: font_stack_font(:)       !< FontStack: the fonts before the push.
   real(c_float),  allocatable :: font_stack_size(:,:)     !< FontStack: their sizes before scaling and after [pixels].
   integer(int32)  :: n_font_stack = 0_int32               !< Fonts pushed.
   integer(int32), allocatable :: stack_sizes_in_begin(:,:) !< Begin stack: the stacks' sizes at each Begin
                                                           !< (`StackSizesInBegin`, figure_ui_stack's `UI_SS_*` rows).
   integer(int32)  :: stack_sizes_in_new_frame(7) = 0_int32 !< StackSizesInNewFrame.
   logical         :: config_error_recovery = .true.       !< io.ConfigErrorRecovery: End and EndFrame repair stacks.
   integer(int32)  :: error_count = 0_int32                !< Errors repaired (missing pops and ends), all frames.
   logical         :: config_error_recovery_enable_assert = .true. !< io.ConfigErrorRecoveryEnableAssert (G3 H9:
                                                           !< kept and reported, no assertion: IM_ASSERT of a release
                                                           !< build, figure_ui_stack's `ui_error_log`).
   type(c_funptr)  :: error_callback = c_null_funptr      !< g.ErrorCallback: `void (*)(ctx, user_data, msg)`, each
                                                           !< error's message (Dear ImGui's text, NUL-terminated).
   ! FIGURE's aligned groups (figure_ui_widgets_figure's `ui_fig_align_*`)
   integer(int32), allocatable :: align_stack(:,:)         !< The open aligned groups: window, key, frame.
   integer(int32)  :: n_align = 0_int32                    !< Aligned groups open.
   ! tables (P21, figure_ui_table, figure_ui_table_data)
   type(ui_table), allocatable :: tables(:)                !< Tables (`g.Tables`), by handle.
   integer(int32)  :: n_tables = 0_int32                   !< Tables created.
   type(ui_table_temp), allocatable :: tables_temp(:)      !< TablesTempData: per level of nested tables.
   integer(int32)  :: tables_temp_stacked = 0_int32        !< TablesTempDataStacked.
   type(ui_table_settings), allocatable :: table_settings(:) !< SettingsTables: the `[Table]` entries, in order.
   integer(int32)  :: n_table_settings = 0_int32           !< Entries.
   real(c_float)   :: current_dpi_scale = 1.0_c_float      !< CurrentDpiScale (the main viewport's).
   ! keyboard navigation (P23: figure_ui_nav's update of the frame, the requests scored by `ItemAdd`)
   integer(int32)  :: nav_id_item_flags = 0_int32          !< NavIdItemFlags.
   logical         :: nav_move_submitted = .false.         !< NavMoveSubmitted.
   logical         :: nav_move_scoring_items = .false.     !< NavMoveScoringItems.
   logical         :: nav_move_forward_to_next_frame = .false. !< NavMoveForwardToNextFrame.
   integer(int32)  :: nav_move_flags = 0_int32             !< NavMoveFlags (`UI_NAV_MOVE_*`).
   integer(int32)  :: nav_move_scroll_flags = 0_int32      !< NavMoveScrollFlags (`ImGuiScrollFlags`).
   integer(int32)  :: nav_move_key_mods = 0_int32          !< NavMoveKeyMods.
   integer(int32)  :: nav_move_dir = -1_int32              !< NavMoveDir (`ImGuiDir`, -1: none).
   integer(int32)  :: nav_move_clip_dir = -1_int32         !< NavMoveClipDir.
   real(c_float)   :: nav_scoring_rect(4) = 0.0_c_float    !< NavScoringRect.
   real(c_float)   :: nav_scoring_no_clip_rect(4) = 0.0_c_float !< NavScoringNoClipRect.
   integer(int32)  :: nav_tabbing_counter = 0_int32        !< NavTabbingCounter.
   integer(int32)  :: nav_tabbing_dir = 0_int32            !< NavTabbingDir.
   type(ui_nav_item) :: nav_move_result_local              !< NavMoveResultLocal.
   type(ui_nav_item) :: nav_move_result_local_visible      !< NavMoveResultLocalVisible.
   type(ui_nav_item) :: nav_move_result_other              !< NavMoveResultOther.
   type(ui_nav_item) :: nav_tabbing_result_first           !< NavTabbingResultFirst.
   integer(int64)  :: nav_init_result_selection_user_data = UI_SEL_INVALID !< NavInitResult.SelectionUserData.
   integer(int64)  :: nav_last_valid_selection_user_data = UI_SEL_INVALID !< NavLastValidSelectionUserData.
   integer(int32)  :: nav_activate_id = 0_int32            !< NavActivateId.
   integer(int32)  :: nav_activate_down_id = 0_int32       !< NavActivateDownId.
   integer(int32)  :: nav_activate_pressed_id = 0_int32    !< NavActivatePressedId.
   integer(int32)  :: nav_activate_flags = 0_int32         !< NavActivateFlags (`UI_ACTIVATE_*`).
   integer(int32)  :: nav_next_activate_id = 0_int32       !< NavNextActivateId.
   integer(int32)  :: nav_next_activate_flags = 0_int32    !< NavNextActivateFlags.
   integer(int32)  :: nav_highlight_activated_id = 0_int32 !< NavHighlightActivatedId.
   real(c_float)   :: nav_highlight_activated_timer = 0.0_c_float !< NavHighlightActivatedTimer [s].
   integer(int32)  :: nav_cursor_hide_frames = 0_int32     !< NavCursorHideFrames.
   logical         :: nav_init_request_from_move = .false. !< NavInitRequestFromMove.
   logical         :: nav_just_moved_to_is_init = .false.  !< NavJustMovedToIsInit.
   logical         :: nav_mouse_pos_dirty = .false.        !< NavMousePosDirty.
   integer(int32)  :: nav_open_context_menu_item_id = 0_int32 !< NavOpenContextMenuItemId.
   integer(int32)  :: nav_open_context_menu_window_id = 0_int32 !< NavOpenContextMenuWindowId.
   integer(int32)  :: nav_windowing_target = 0_int32       !< NavWindowingTarget (window, 0: none).
   integer(int32)  :: nav_windowing_target_anim = 0_int32  !< NavWindowingTargetAnim.
   integer(int32)  :: nav_windowing_list_window = 0_int32  !< NavWindowingListWindow.
   real(c_float)   :: nav_windowing_timer = 0.0_c_float    !< NavWindowingTimer [s].
   real(c_float)   :: nav_windowing_highlight_alpha = 0.0_c_float !< NavWindowingHighlightAlpha.
   logical         :: nav_windowing_toggle_layer = .false. !< NavWindowingToggleLayer.
   integer(int32)  :: nav_windowing_toggle_key = 0_int32   !< NavWindowingToggleKey.
   integer(int32)  :: nav_windowing_input_source = 0_int32 !< NavWindowingInputSource.
   real(c_float)   :: nav_windowing_accum_delta_pos(2) = 0.0_c_float !< NavWindowingAccumDeltaPos.
   real(c_float)   :: nav_windowing_accum_delta_size(2) = 0.0_c_float !< NavWindowingAccumDeltaSize.
   integer(int32)  :: active_id_using_nav_dir_mask = 0_int32 !< ActiveIdUsingNavDirMask (`1 << ImGuiDir`).
   logical         :: io_nav_active = .false.              !< io.NavActive.
   logical         :: io_nav_visible = .false.             !< io.NavVisible.
#if defined(__APPLE__)
   ! macOS: the platform's Ctrl+Tab, Super after the swap of the key events (io.ConfigMacOSXBehaviors' default; Dear
   ! ImGui sets these from it when the context is made, and keeps them when the flag changes later)
   integer(int32)  :: config_nav_windowing_key_next = ior(ImGuiMod_Super, ImGuiKey_Tab) !< ConfigNavWindowingKeyNext.
   integer(int32)  :: config_nav_windowing_key_prev = ior(ior(ImGuiMod_Super, ImGuiMod_Shift), ImGuiKey_Tab) !< ...Prev.
#else
   integer(int32)  :: config_nav_windowing_key_next = ior(ImGuiMod_Ctrl, ImGuiKey_Tab) !< ConfigNavWindowingKeyNext.
   integer(int32)  :: config_nav_windowing_key_prev = ior(ior(ImGuiMod_Ctrl, ImGuiMod_Shift), ImGuiKey_Tab) !< ...KeyPrev.
#endif
   logical         :: config_nav_enable_tabbing = .true.   !< ConfigNavEnableTabbing.
   logical         :: config_nav_escape_clear_focus_item = .true. !< io.ConfigNavEscapeClearFocusItem.
   logical         :: config_nav_escape_clear_focus_window = .false. !< io.ConfigNavEscapeClearFocusWindow.
   logical         :: config_nav_cursor_visible_always = .false. !< io.ConfigNavCursorVisibleAlways.
   integer(int32)  :: next_item_shortcut = 0_int32         !< NextItemData.Shortcut.
   integer(int32)  :: next_item_shortcut_flags = 0_int32   !< NextItemData.ShortcutFlags.
   integer(int32)  :: last_item_shortcut = 0_int32         !< LastItemData.Shortcut.
   procedure(ui_item_shortcut_fn), pointer, nopass :: item_shortcut_hook => null() !< ItemHandleShortcut (figure_ui_nav's,
                                                           !< set by its `SetNextItemShortcut`).
   procedure(ui_item_shortcut_fn), pointer, nopass :: item_shortcut_tooltip_hook => null() !< ItemHoverable's display of
                                                           !< the item's shortcut in a tooltip (figure_ui_nav's, set by
                                                           !< its `SetNextItemShortcut`).
   ! tab bars (P24: figure_ui_tabbar, figure_ui_tabbar_data)
   type(ui_tab_bar), allocatable :: tab_bars(:)            !< Tab bars (`g.TabBars` and the dock nodes'), by handle.
   integer(int32)  :: n_tab_bars = 0_int32                 !< Handles used (some may be free: `in_use` false).
   integer(int32), allocatable :: tab_bar_stack(:)         !< CurrentTabBarStack: the tab bars begun (handles).
   integer(int32)  :: n_tab_bar_stack = 0_int32            !< Tab bars begun.
   integer(int32)  :: current_tab_bar = 0_int32            !< CurrentTabBar (handle, 0: none).
   ! docking (P24: figure_ui_dock, figure_ui_dock_data)
   logical         :: config_docking_enable = .false.      !< io.ConfigFlags & ImGuiConfigFlags_DockingEnable (FIGURE turns
                                                           !< it on: `app%set_docking`; off here so that the steps before
                                                           !< P24 run as they were verified).
   logical         :: config_docking_with_shift = .false.  !< io.ConfigDockingWithShift.
   type(ui_dock_context) :: dock                           !< DockContext: the nodes, the requests.
   logical         :: dock_close_request = .false.         !< BeginDocked asked to close the window begun (`*p_open`).
   procedure(ui_dock_hook_fn), pointer, nopass :: dock_hook => null() !< The docking's part of Begin, End, NewFrame and
                                                           !< EndFrame (figure_ui_dock's, set by `ui_dock_enable`).
   ! the test engine's item hooks (G3 H8: figure_ui_items' table of the items drawn)
   logical         :: test_engine_hook_items = .false.     !< TestEngineHookItems: the two hooks called (both set when
                                                           !< true; off, an item costs one test).
   procedure(ui_item_add_hook_fn), pointer, nopass :: item_add_hook => null() !< ImGuiTestEngineHook_ItemAdd.
   procedure(ui_item_info_hook_fn), pointer, nopass :: item_info_hook => null() !< ImGuiTestEngineHook_ItemInfo.
endtype ui_context

abstract interface
   subroutine ui_get_clipboard_fn(text, has_text)
   !< The platform's clipboard read (`Platform_GetClipboardTextFn`): its text (UTF-8), or none (not text, empty).
   implicit none
   character(len=:), allocatable, intent(out) :: text     !< Text.
   logical,                       intent(out) :: has_text !< A text was read.
   endsubroutine ui_get_clipboard_fn

   subroutine ui_set_clipboard_fn(text)
   !< The platform's clipboard written (`Platform_SetClipboardTextFn`).
   implicit none
   character(len=*), intent(in) :: text !< Text (UTF-8).
   endsubroutine ui_set_clipboard_fn

   function ui_open_in_shell_fn(url) result(opened)
   !< The platform's opening of a path or URL (`Platform_OpenInShellFn`: FIGURE's opens it in the system's browser in
   !< window mode, records it in every mode, sends it to the page in remote mode).
   implicit none
   character(len=*), intent(in) :: url    !< Path or URL (UTF-8).
   logical                      :: opened !< Opened.
   endfunction ui_open_in_shell_fn
endinterface
abstract interface
   subroutine ui_settings_hook_fn(ctx)
   !< The settings saved when the dirty timer runs out (`UpdateSettings` with `io.IniFilename` set).
   import :: ui_context
   implicit none
   type(ui_context), intent(inout) :: ctx !< Context.
   endsubroutine ui_settings_hook_fn

   subroutine ui_item_shortcut_fn(ctx, id)
   !< An item's shortcut handled by `ItemAdd` (`ItemHandleShortcut`, figure_ui_nav's: set by `SetNextItemShortcut`).
   import :: ui_context, int32
   implicit none
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< The item's ID.
   endsubroutine ui_item_shortcut_fn

   subroutine ui_dock_hook_fn(ctx, what, w)
   !< The docking's part of Begin, End and the frame (figure_ui_dock's: `UI_DOCK_EV_*`).
   import :: ui_context, int32
   implicit none
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: what !< `UI_DOCK_EV_*`.
   integer(int32),   intent(in)    :: w    !< Window (0 for the frame's events).
   endsubroutine ui_dock_hook_fn

   subroutine ui_item_add_hook_fn(ctx, id, bb, item_data)
   !< `ImGuiTestEngineHook_ItemAdd(ctx, id, bb, item_data)`: an item registered (`IMGUI_TEST_ENGINE_ITEM_ADD`). Begin
   !< registers the window itself with its ID stack emptied and no item data.
   import :: ui_context, int32, c_float
   implicit none
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32),   intent(in)    :: id        !< The item's ID.
   real(c_float),    intent(in)    :: bb(4)     !< Its rectangle.
   logical,          intent(in)    :: item_data !< The last item's data given (`&g.LastItemData`; false: NULL).
   endsubroutine ui_item_add_hook_fn

   subroutine ui_item_info_hook_fn(ctx, id, label, flags)
   !< `ImGuiTestEngineHook_ItemInfo(ctx, id, label, flags)`: an item's label and status (`IMGUI_TEST_ENGINE_ITEM_INFO`).
   import :: ui_context, int32
   implicit none
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: id    !< The item's ID.
   character(len=*), intent(in)    :: label !< Its label (whole, `##` part included).
   integer(int32),   intent(in)    :: flags !< `ImGuiItemStatusFlags` (`UI_ISF_*`).
   endsubroutine ui_item_info_hook_fn
endinterface

contains
   ! math, Dear ImGui's helpers in single precision

   elemental function im_trunc(f) result(r)
   !< `ImTrunc`/`IM_TRUNC`: `(float)(int)f`.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Truncated.

   r = real(int(f, int32), c_float)
   endfunction im_trunc

   elemental function im_trunc64(f) result(r)
   !< `ImTrunc64`: `(float)(ImS64)f`.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Truncated.

   r = real(int(f, int64), c_float)
   endfunction im_trunc64

   elemental function im_floor(f) result(r)
   !< `ImFloor`: `(float)((f >= 0 || (float)(int)f == f) ? (int)f : (int)f - 1)`.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Floored.
   integer(int32)            :: i !< Truncated.

   i = int(f, int32)
   if (f >= 0.0_c_float .or. real(i, c_float) == f) then
      r = real(i, c_float)
   else
      r = real(i - 1_int32, c_float)
   endif
   endfunction im_floor

   elemental function im_round(f) result(r)
   !< `IM_ROUND`: `(float)(int)(f + 0.5f)`.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Rounded.

   r = real(int(f + 0.5_c_float, int32), c_float)
   endfunction im_round

   elemental function im_round_positive64(f) result(r)
   !< `ImRoundPositive64`: `(float)(ImS64)(f + 0.5f)`.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Rounded.

   r = real(int(f + 0.5_c_float, int64), c_float)
   endfunction im_round_positive64

   elemental function im_max(a, b) result(r)
   !< `ImMax`: `a >= b ? a : b`.
   real(c_float), intent(in) :: a !< First.
   real(c_float), intent(in) :: b !< Second.
   real(c_float)             :: r !< Larger.

   if (a >= b) then
      r = a
   else
      r = b
   endif
   endfunction im_max

   elemental function im_min(a, b) result(r)
   !< `ImMin`: `a < b ? a : b`.
   real(c_float), intent(in) :: a !< First.
   real(c_float), intent(in) :: b !< Second.
   real(c_float)             :: r !< Smaller.

   if (a < b) then
      r = a
   else
      r = b
   endif
   endfunction im_min

   elemental function im_clamp(v, mn, mx) result(r)
   !< `ImClamp`: `v < mn ? mn : v > mx ? mx : v`.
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
   endfunction im_clamp

   elemental function im_saturate(f) result(r)
   !< `ImSaturate`: clamp to [0, 1].
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Saturated.

   r = im_clamp(f, 0.0_c_float, 1.0_c_float)
   endfunction im_saturate

   pure function rect_overlaps(a, b) result(yes)
   !< `ImRect::Overlaps`: `a` and `b` (min x, min y, max x, max y) overlap.
   real(c_float), intent(in) :: a(4) !< Rect.
   real(c_float), intent(in) :: b(4) !< Rect.
   logical                   :: yes  !< They overlap.

   yes = b(2) < a(4) .and. b(4) > a(2) .and. b(1) < a(3) .and. b(3) > a(1)
   endfunction rect_overlaps

   pure function rect_contains(r, x, y) result(yes)
   !< `ImRect::Contains(ImVec2)`.
   real(c_float), intent(in) :: r(4) !< Rect.
   real(c_float), intent(in) :: x    !< Abscissa.
   real(c_float), intent(in) :: y    !< Ordinate.
   logical                   :: yes  !< Inside.

   yes = x >= r(1) .and. y >= r(2) .and. x < r(3) .and. y < r(4)
   endfunction rect_contains

   pure function rect_contains_pad(r, x, y, px, py) result(yes)
   !< `ImRect::ContainsWithPad`.
   real(c_float), intent(in) :: r(4) !< Rect.
   real(c_float), intent(in) :: x    !< Abscissa.
   real(c_float), intent(in) :: y    !< Ordinate.
   real(c_float), intent(in) :: px   !< Padding in x.
   real(c_float), intent(in) :: py   !< Padding in y.
   logical                   :: yes  !< Inside.

   yes = x >= r(1) - px .and. y >= r(2) - py .and. x < r(3) + px .and. y < r(4) + py
   endfunction rect_contains_pad

   pure subroutine rect_clip_with(r, c)
   !< `ImRect::ClipWith`: `Min = ImMax(Min, c.Min)`, `Max = ImMin(Max, c.Max)`.
   real(c_float), intent(inout) :: r(4) !< Rect.
   real(c_float), intent(in)    :: c(4) !< Clip.

   r(1) = im_max(r(1), c(1))
   r(2) = im_max(r(2), c(2))
   r(3) = im_min(r(3), c(3))
   r(4) = im_min(r(4), c(4))
   endsubroutine rect_clip_with

   pure subroutine rect_clip_with_full(r, c)
   !< `ImRect::ClipWithFull`: both corners clamped into `c`.
   real(c_float), intent(inout) :: r(4) !< Rect.
   real(c_float), intent(in)    :: c(4) !< Clip.

   r(1) = im_clamp(r(1), c(1), c(3))
   r(2) = im_clamp(r(2), c(2), c(4))
   r(3) = im_clamp(r(3), c(1), c(3))
   r(4) = im_clamp(r(4), c(2), c(4))
   endsubroutine rect_clip_with_full

   ! windows and IDs

   pure function ui_find_window_by_id(ctx, id) result(w)
   !< `FindWindowByID`: the window of an ID (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Window ID.
   integer(int32)               :: w   !< Window (0: none).
   integer(int32)               :: i   !< Counter.

   w = 0_int32
   do i = 1_int32, ctx%n_windows
      if (ctx%windows(i)%id == id) then
         w = i
         return
      endif
   enddo
   endfunction ui_find_window_by_id

   pure function ui_find_window_by_name(ctx, name) result(w)
   !< `FindWindowByName`: the window of a name (0: none).
   type(ui_context), intent(in) :: ctx  !< Context.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window (0: none).

   w = ui_find_window_by_id(ctx, ui_hash_str(name, 0_int32))
   endfunction ui_find_window_by_name

   pure function ui_window_rect(win) result(r)
   !< `ImGuiWindow::Rect()`.
   type(ui_window), intent(in) :: win  !< Window.
   real(c_float)               :: r(4) !< Rect.

   r = [win%pos(1), win%pos(2), win%pos(1) + win%size(1), win%pos(2) + win%size(2)]
   endfunction ui_window_rect

   pure function ui_title_bar_rect(win) result(r)
   !< `ImGuiWindow::TitleBarRect()`.
   type(ui_window), intent(in) :: win  !< Window.
   real(c_float)               :: r(4) !< Rect.

   r = [win%pos(1), win%pos(2), win%pos(1) + win%size_full(1), win%pos(2) + win%title_bar_height]
   endfunction ui_title_bar_rect

   subroutine ui_viewport_update_work_rect(ctx)
   !< `ImGuiViewportP::UpdateWorkRect()` of the main viewport (at the origin, of the display's size): `WorkPos`
   !< and `WorkSize` from the insets locked for the frame.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%work_pos = 0.0_c_float + ctx%work_inset_min
   ctx%work_size(1) = im_max(0.0_c_float, ctx%display_size(1) - ctx%work_inset_min(1) - ctx%work_inset_max(1))
   ctx%work_size(2) = im_max(0.0_c_float, ctx%display_size(2) - ctx%work_inset_min(2) - ctx%work_inset_max(2))
   endsubroutine ui_viewport_update_work_rect

   pure function ui_viewport_work_rect(ctx) result(r)
   !< `GetWorkRect()` of the main viewport: the work area locked for the frame, min and max corners.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: r(4) !< Rect.

   r = [ctx%work_pos(1), ctx%work_pos(2), ctx%work_pos(1) + ctx%work_size(1), ctx%work_pos(2) + ctx%work_size(2)]
   endfunction ui_viewport_work_rect

   pure function ui_viewport_build_work_rect(ctx) result(r)
   !< `GetBuildWorkRect()` of the main viewport: the work area left by the side bars begun so far this frame.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: r(4) !< Rect.
   real(c_float)                :: p(2) !< Position.
   real(c_float)                :: s(2) !< Size.

   p = 0.0_c_float + ctx%build_work_inset_min
   s(1) = im_max(0.0_c_float, ctx%display_size(1) - ctx%build_work_inset_min(1) - ctx%build_work_inset_max(1))
   s(2) = im_max(0.0_c_float, ctx%display_size(2) - ctx%build_work_inset_min(2) - ctx%build_work_inset_max(2))
   r = [p(1), p(2), p(1) + s(1), p(2) + s(2)]
   endfunction ui_viewport_build_work_rect

   pure function ui_menu_bar_rect(win) result(r)
   !< `ImGuiWindow::MenuBarRect()`.
   type(ui_window), intent(in) :: win  !< Window.
   real(c_float)               :: r(4) !< Rect.
   real(c_float)               :: y1   !< Top.

   y1 = win%pos(2) + win%title_bar_height
   r = [win%pos(1), y1, win%pos(1) + win%size_full(1), y1 + win%menu_bar_height]
   endfunction ui_menu_bar_rect

   pure function ui_current_window(ctx) result(w)
   !< `GetCurrentWindowRead()`: the current window (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: w   !< Window.

   w = ctx%current_window
   endfunction ui_current_window

   function ui_write_window(ctx) result(w)
   !< `GetCurrentWindow()`: the current window, marked as written to (what keeps the fallback window shown).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.

   w = ctx%current_window
   if (w > 0_int32) ctx%windows(w)%write_accessed = .true.
   endfunction ui_write_window

   pure function ui_window_get_id(win, label) result(id)
   !< `ImGuiWindow::GetID(const char*)`.
   type(ui_window),  intent(in) :: win   !< Window.
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: id    !< ID.

   id = ids_get_str(win%ids, label)
   endfunction ui_window_get_id

   pure function ui_window_get_id_int(win, n) result(id)
   !< `ImGuiWindow::GetID(int)`.
   type(ui_window), intent(in) :: win !< Window.
   integer(int32),  intent(in) :: n   !< Integer.
   integer(int32)              :: id  !< ID.

   id = ids_get_int(win%ids, n)
   endfunction ui_window_get_id_int

   function ui_get_id(ctx, label) result(id)
   !< `GetID(const char*)` in the current window.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: label !< Label.
   integer(int32)                  :: id    !< ID.

   id = ids_get_str(ctx%windows(ctx%current_window)%ids, label)
   endfunction ui_get_id

   function ui_get_id_int(ctx, n) result(id)
   !< `GetID(int)` in the current window.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Integer.
   integer(int32)                  :: id  !< ID.

   id = ids_get_int(ctx%windows(ctx%current_window)%ids, n)
   endfunction ui_get_id_int

   subroutine ui_push_id(ctx, label)
   !< `PushID(const char*)` in the current window.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: label !< Label.

   call ids_push_str(ctx%windows(ctx%current_window)%ids, label)
   endsubroutine ui_push_id

   subroutine ui_push_id_int(ctx, n)
   !< `PushID(int)` in the current window.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Integer.

   call ids_push_int(ctx%windows(ctx%current_window)%ids, n)
   endsubroutine ui_push_id_int

   subroutine ui_pop_id(ctx)
   !< `PopID()` in the current window.
   type(ui_context), intent(inout) :: ctx !< Context.

   call ids_pop(ctx%windows(ctx%current_window)%ids)
   endsubroutine ui_pop_id

   subroutine ui_mark_ini_dirty(ctx, w)
   !< `MarkIniSettingsDirty(window)`: start the save delay, unless the window keeps no settings.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.

   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoSavedSettings) == 0_int32) then
      if (ctx%settings_dirty_timer <= 0.0_c_float) ctx%settings_dirty_timer = ctx%ini_saving_rate
   endif
   endsubroutine ui_mark_ini_dirty

   subroutine ui_set_window_condition_allow_flags(win, flags, enabled)
   !< `SetWindowConditionAllowFlags`.
   type(ui_window), intent(inout) :: win     !< Window.
   integer(int32),  intent(in)    :: flags   !< ImGuiCond flags.
   logical,         intent(in)    :: enabled !< Allow (true) or forbid.

   if (enabled) then
      win%set_pos_allow = ior(win%set_pos_allow, flags)
      win%set_size_allow = ior(win%set_size_allow, flags)
      win%set_collapsed_allow = ior(win%set_collapsed_allow, flags)
      win%set_dock_allow = ior(win%set_dock_allow, flags) ! P24
   else
      win%set_pos_allow = iand(win%set_pos_allow, not(flags))
      win%set_size_allow = iand(win%set_size_allow, not(flags))
      win%set_collapsed_allow = iand(win%set_collapsed_allow, not(flags))
      win%set_dock_allow = iand(win%set_dock_allow, not(flags)) ! P24
   endif
   endsubroutine ui_set_window_condition_allow_flags

   subroutine ui_grow_windows(ctx)
   !< Make room for one more window (the arrays grown by doubling).
   type(ui_context), intent(inout) :: ctx !< Context.
   type(ui_window), allocatable    :: grown(:)  !< Windows grown.
   integer(int32), allocatable     :: grown_i(:) !< Orders grown.
   integer(int32)                  :: cap       !< New capacity.
   integer(int32)                  :: i         !< Counter.

   if (.not. allocated(ctx%windows)) then
      allocate(ctx%windows(WINDOWS_FIRST), ctx%order(WINDOWS_FIRST), ctx%focus(WINDOWS_FIRST))
      allocate(ctx%sort_buffer(WINDOWS_FIRST), ctx%stack(WINDOWS_FIRST), ctx%stack_item(3, WINDOWS_FIRST))
      allocate(ctx%stack_item_rect(4, WINDOWS_FIRST))
      return
   endif
   if (ctx%n_windows < size(ctx%windows, kind=int32)) return
   cap = 2_int32 * size(ctx%windows, kind=int32)
   allocate(grown(cap))
   do i = 1_int32, ctx%n_windows
      call move_window(ctx%windows(i), grown(i))
   enddo
   call move_alloc(grown, ctx%windows)
   allocate(grown_i(cap))
   grown_i(1:ctx%n_windows) = ctx%order(1:ctx%n_windows)
   call move_alloc(grown_i, ctx%order)
   allocate(grown_i(cap))
   grown_i(1:ctx%n_focus) = ctx%focus(1:ctx%n_focus)
   call move_alloc(grown_i, ctx%focus)
   deallocate(ctx%sort_buffer)
   allocate(ctx%sort_buffer(cap))
   endsubroutine ui_grow_windows

   subroutine move_window(from, to)
   !< Move a window's state (its arrays moved, not copied).
   type(ui_window), intent(inout) :: from !< Window moved from.
   type(ui_window), intent(inout) :: to   !< Window moved to.

   if (allocated(from%name)) then ! not move_alloc: nvfortran loses the length (#21)
      to%name = from%name
      deallocate(from%name)
   elseif (allocated(to%name)) then
      deallocate(to%name)
   endif
   call move_alloc(from%ids%ids, to%ids%ids)
   to%ids%n = from%ids%n
   if (allocated(from%clip_stack)) call move_alloc(from%clip_stack, to%clip_stack)
   if (allocated(from%child_windows)) call move_alloc(from%child_windows, to%child_windows)
   if (allocated(from%item_width_stack)) call move_alloc(from%item_width_stack, to%item_width_stack)
   if (allocated(from%text_wrap_pos_stack)) call move_alloc(from%text_wrap_pos_stack, to%text_wrap_pos_stack)
   to%id = from%id ; to%flags = from%flags ; to%flags_prev = from%flags_prev ; to%child_flags = from%child_flags
   to%move_id = from%move_id ; to%child_id = from%child_id ; to%pos = from%pos ; to%size = from%size
   to%size_full = from%size_full ; to%content_size = from%content_size ; to%content_size_ideal = from%content_size_ideal
   to%content_size_explicit = from%content_size_explicit ; to%window_padding = from%window_padding
   to%window_rounding = from%window_rounding ; to%window_border_size = from%window_border_size
   to%title_bar_height = from%title_bar_height ; to%menu_bar_height = from%menu_bar_height
   to%deco_outer_x1 = from%deco_outer_x1 ; to%deco_outer_y1 = from%deco_outer_y1 ; to%deco_outer_x2 = from%deco_outer_x2
   to%deco_outer_y2 = from%deco_outer_y2 ; to%deco_inner_x1 = from%deco_inner_x1 ; to%deco_inner_y1 = from%deco_inner_y1
   to%scroll = from%scroll ; to%scroll_max = from%scroll_max ; to%scroll_target = from%scroll_target
   to%scroll_target_center_ratio = from%scroll_target_center_ratio
   to%scroll_target_edge_snap_dist = from%scroll_target_edge_snap_dist ; to%scrollbar_sizes = from%scrollbar_sizes
   to%scrollbar_x = from%scrollbar_x ; to%scrollbar_y = from%scrollbar_y ; to%scrollbar_x_history = from%scrollbar_x_history
   to%scrollbar_x_stabilize = from%scrollbar_x_stabilize ; to%active = from%active ; to%was_active = from%was_active
   to%write_accessed = from%write_accessed ; to%collapsed = from%collapsed
   to%want_collapse_toggle = from%want_collapse_toggle ; to%skip_items = from%skip_items ; to%appearing = from%appearing
   to%hidden = from%hidden ; to%is_fallback_window = from%is_fallback_window ; to%has_close_button = from%has_close_button
   to%is_explicit_child = from%is_explicit_child ; to%resize_border_hovered = from%resize_border_hovered
   to%resize_border_held = from%resize_border_held ; to%begin_count = from%begin_count
   to%begin_order_within_parent = from%begin_order_within_parent
   to%begin_order_within_context = from%begin_order_within_context ; to%focus_order = from%focus_order
   to%auto_fit_frames_x = from%auto_fit_frames_x ; to%auto_fit_frames_y = from%auto_fit_frames_y
   to%auto_fit_only_grows = from%auto_fit_only_grows ; to%hidden_frames_can_skip = from%hidden_frames_can_skip
   to%hidden_frames_cannot_skip = from%hidden_frames_cannot_skip
   to%hidden_frames_render_only = from%hidden_frames_render_only ; to%set_pos_allow = from%set_pos_allow
   to%set_size_allow = from%set_size_allow ; to%set_collapsed_allow = from%set_collapsed_allow
   to%set_pos_val = from%set_pos_val ; to%set_pos_pivot = from%set_pos_pivot ; to%last_frame_active = from%last_frame_active
   to%last_frame_just_focused = from%last_frame_just_focused ; to%last_time_active = from%last_time_active
   to%font_ref_size = from%font_ref_size ; to%parent = from%parent ; to%parent_in_begin_stack = from%parent_in_begin_stack
   to%root = from%root ; to%root_popup_tree = from%root_popup_tree ; to%root_title_bar = from%root_title_bar
   to%root_nav = from%root_nav ; to%nav_last_child = from%nav_last_child ; to%nav_last_ids = from%nav_last_ids
   to%bg_click_flags = from%bg_click_flags ; to%settings = from%settings ; to%outer_rect_clipped = from%outer_rect_clipped
   to%inner_rect = from%inner_rect ; to%inner_clip_rect = from%inner_clip_rect ; to%work_rect = from%work_rect
   to%parent_work_rect = from%parent_work_rect ; to%clip_rect = from%clip_rect
   to%content_region_rect = from%content_region_rect ; to%n_clip = from%n_clip ; to%cursor_pos = from%cursor_pos
   to%cursor_pos_prev_line = from%cursor_pos_prev_line ; to%cursor_start_pos = from%cursor_start_pos
   to%cursor_max_pos = from%cursor_max_pos ; to%ideal_max_pos = from%ideal_max_pos ; to%curr_line_size = from%curr_line_size
   to%prev_line_size = from%prev_line_size ; to%curr_line_text_base_offset = from%curr_line_text_base_offset
   to%prev_line_text_base_offset = from%prev_line_text_base_offset ; to%is_same_line = from%is_same_line
   to%is_set_pos = from%is_set_pos ; to%indent = from%indent ; to%columns_offset = from%columns_offset
   to%group_offset = from%group_offset ; to%menu_bar_offset = from%menu_bar_offset
   to%menu_bar_appending = from%menu_bar_appending
   to%nav_layer_current = from%nav_layer_current ; to%nav_layers_active_mask = from%nav_layers_active_mask
   to%nav_layers_active_mask_next = from%nav_layers_active_mask_next
   to%nav_window_has_scroll_y = from%nav_window_has_scroll_y ; to%layout_type = from%layout_type
   to%parent_layout_type = from%parent_layout_type ; to%item_width = from%item_width
   to%item_width_default = from%item_width_default ; to%text_wrap_pos = from%text_wrap_pos
   to%window_item_status_flags = from%window_item_status_flags ; to%child_item_status_flags = from%child_item_status_flags
   to%n_child_windows = from%n_child_windows ; to%n_item_width = from%n_item_width
   to%n_text_wrap_pos = from%n_text_wrap_pos ; to%dl_window = from%dl_window
   to%draw_list = from%draw_list
   to%tree_depth = from%tree_depth
   to%popup_id = from%popup_id ; to%auto_pos_last_direction = from%auto_pos_last_direction
   to%nav_rect_rel = from%nav_rect_rel
   to%menu_widths = from%menu_widths ; to%menu_offsets = from%menu_offsets ; to%menu_spacing = from%menu_spacing
   to%menu_total_width = from%menu_total_width ; to%menu_next_total_width = from%menu_next_total_width
   to%modal_dim_bg_color = from%modal_dim_bg_color
   call storage_move(from%state_storage, to%state_storage)
   to%current_table = from%current_table
   to%nav_preferred_scoring_pos_rel = from%nav_preferred_scoring_pos_rel ! P23
   to%nav_is_scroll_pushable_x = from%nav_is_scroll_pushable_x
   to%nav_hide_highlight_one_frame = from%nav_hide_highlight_one_frame
   to%begin_count_previous_frame = from%begin_count_previous_frame
   to%tab_id = from%tab_id ; to%dock_id = from%dock_id ; to%dock_order = from%dock_order ! P24
   to%dock_node = from%dock_node ; to%dock_node_as_host = from%dock_node_as_host ; to%dock_is_active = from%dock_is_active
   to%dock_node_is_visible = from%dock_node_is_visible ; to%dock_tab_is_visible = from%dock_tab_is_visible
   to%dock_tab_want_close = from%dock_tab_want_close ; to%set_dock_allow = from%set_dock_allow
   to%dock_style = from%dock_style ; to%dock_tab_item_status_flags = from%dock_tab_item_status_flags
   to%dock_tab_item_rect = from%dock_tab_item_rect ; to%hit_test_hole_size = from%hit_test_hole_size
   to%hit_test_hole_offset = from%hit_test_hole_offset
   endsubroutine move_window

   subroutine ui_init_window(win, name)
   !< `ImGuiWindow::ImGuiWindow(ctx, name)`: a window's initial state.
   type(ui_window),  intent(inout) :: win  !< Window.
   character(len=*), intent(in)    :: name !< Name.

   win%name = name
   win%id = ui_hash_str(name, 0_int32)
   call ids_reset(win%ids, win%id)
   win%move_id = ids_get_str(win%ids, '#MOVE')
   win%tab_id = ids_get_str(win%ids, '#TAB') ! P24
   win%dock_order = -1_int32
   win%scroll_target = FLT_MAX
   win%scroll_target_center_ratio = 0.5_c_float
   win%auto_fit_frames_x = -1_int32
   win%auto_fit_frames_y = -1_int32
   win%set_pos_allow = 0_int32
   win%set_size_allow = 0_int32
   win%set_collapsed_allow = 0_int32
   win%set_pos_val = FLT_MAX
   win%set_pos_pivot = FLT_MAX
   win%last_frame_active = -1_int32
   win%last_frame_just_focused = -1_int32
   win%last_time_active = -1.0_c_float
   win%resize_border_hovered = -1_int32
   win%resize_border_held = -1_int32
   win%focus_order = -1_int32
   if (.not. allocated(win%clip_stack)) allocate(win%clip_stack(4, 8))
   if (.not. allocated(win%child_windows)) allocate(win%child_windows(8))
   if (.not. allocated(win%item_width_stack)) allocate(win%item_width_stack(8))
   if (.not. allocated(win%text_wrap_pos_stack)) allocate(win%text_wrap_pos_stack(8))
   endsubroutine ui_init_window

   ! active and hovered IDs

   subroutine ui_set_active_id(ctx, id, w)
   !< `SetActiveID(id, window)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< ID (0: clear).
   integer(int32),   intent(in)    :: w   !< Window (0: none).

   if (ctx%active_id /= 0_int32) then
      ctx%deactivated_id = ctx%active_id
      if (ctx%last_item_id == ctx%active_id) then
         ctx%deactivated_elapse_frame = ctx%frame_count
      else
         ctx%deactivated_elapse_frame = ctx%frame_count + 1_int32
      endif
      ctx%deactivated_edited_before = ctx%active_id_has_been_edited_before
      ctx%deactivated_is_alive = ctx%active_id_is_alive == ctx%active_id
      if (ctx%input_text_state%id == ctx%active_id) & ! InputTextDeactivateHook (P20)
         call te_deactivate_hook(ctx%input_text_state, ctx%input_text_deactivated, ctx%active_id, ctx%active_id, &
                                 ctx%frame_count)
      if (ctx%moving_window > 0_int32) then
         if (ctx%active_id == ctx%windows(ctx%moving_window)%move_id) call ui_stop_mouse_moving_window(ctx)
      endif
   endif
   ctx%active_id_is_just_activated = ctx%active_id /= id
   if (ctx%active_id_is_just_activated) then
      ctx%active_id_timer = 0.0_c_float
      ctx%active_id_has_been_pressed_before = .false.
      ctx%active_id_has_been_edited_before = .false.
      ctx%active_id_mouse_button = -1_int32
      if (id /= 0_int32) then
         ctx%last_active_id = id
         ctx%last_active_id_timer = 0.0_c_float
      endif
   endif
   ctx%active_id = id
   ctx%active_id_allow_overlap = .false.
   ctx%active_id_no_clear_on_focus_loss = .false.
   ctx%active_id_window = w
   ctx%active_id_has_been_edited_this_frame = .false.
   ctx%active_id_from_shortcut = .false.
   ctx%active_id_disabled_id = 0_int32
   if (id /= 0_int32) then
      ctx%active_id_is_alive = id
      ctx%active_id_source = UI_SOURCE_MOUSE
      if (ctx%nav_activate_id == id .or. ctx%nav_just_moved_to_id == id) ctx%active_id_source = ctx%nav_input_source ! P23
   endif
   ctx%active_id_using_nav_dir_mask = 0_int32 ! P23
   ctx%active_id_using_all_keys = .false.
   endsubroutine ui_set_active_id

   subroutine ui_clear_active_id(ctx)
   !< `ClearActiveID()`.
   type(ui_context), intent(inout) :: ctx !< Context.

   call ui_set_active_id(ctx, 0_int32, 0_int32)
   endsubroutine ui_clear_active_id

   subroutine ui_set_hovered_id(ctx, id)
   !< `SetHoveredID(id)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< ID.

   ctx%hovered_id = id
   ctx%hovered_id_allow_overlap = .false.
   if (id /= 0_int32 .and. ctx%hovered_id_previous_frame /= id) then
      ctx%hovered_id_timer = 0.0_c_float
      ctx%hovered_id_not_active_timer = 0.0_c_float
   endif
   endsubroutine ui_set_hovered_id

   subroutine ui_keep_alive_id(ctx, id)
   !< `KeepAliveID(id)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< ID.

   if (ctx%active_id == id) ctx%active_id_is_alive = id
   if (ctx%deactivated_id == id) ctx%deactivated_is_alive = .true.
   endsubroutine ui_keep_alive_id

   pure function ui_get_hovered_id(ctx) result(id)
   !< `GetHoveredID()`: this frame's hovered ID, else the previous frame's.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: id  !< ID.

   id = ctx%hovered_id
   if (id == 0_int32) id = ctx%hovered_id_previous_frame
   endfunction ui_get_hovered_id

   pure function ui_get_active_id(ctx) result(id)
   !< `GetActiveID()`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: id  !< ID.

   id = ctx%active_id
   endfunction ui_get_active_id

   ! key ownership (mouse buttons and wheels)

   pure function ui_key_slot(key) result(s)
   !< The owner slot of a key: 1-5 the mouse buttons, 6-7 the wheels, 0 any other key (not tracked).
   integer(int32), intent(in) :: key !< ImGuiKey.
   integer(int32)             :: s   !< Slot.

   s = 0_int32
   if (key >= ImGuiKey_MouseLeft .and. key <= ImGuiKey_MouseWheelY) s = key - ImGuiKey_MouseLeft + 1_int32
   endfunction ui_key_slot

   pure function ui_test_key_owner(ctx, slot, owner) result(ok)
   !< `TestKeyOwner(key, owner_id)` for a tracked key (`ui_key_slot`; slot 0: true).
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: slot  !< Owner slot.
   integer(int32),   intent(in) :: owner !< Owner ID (UI_OWNER_ANY, UI_OWNER_NONE or an ID).
   logical                      :: ok    !< The owner may read the key.

   ok = .true.
   if (slot < 1_int32) return
   if (owner == UI_OWNER_ANY) then
      ok = .not. ctx%lock_this_frame(slot)
      return
   endif
   if (ctx%owner_curr(slot) /= owner) then
      if (ctx%lock_this_frame(slot)) ok = .false.
      if (ctx%owner_curr(slot) /= UI_OWNER_NONE) ok = .false.
   endif
   endfunction ui_test_key_owner

   subroutine ui_set_key_owner(ctx, slot, owner)
   !< `SetKeyOwner(key, owner_id, 0)` for a tracked key.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: slot  !< Owner slot.
   integer(int32),   intent(in)    :: owner !< Owner ID.

   if (slot < 1_int32) return
   ctx%owner_curr(slot) = owner
   ctx%owner_next(slot) = owner
   ctx%lock_until_release(slot) = .false.
   ctx%lock_this_frame(slot) = .false.
   endsubroutine ui_set_key_owner

   pure function ui_get_key_owner(ctx, slot) result(owner)
   !< `GetKeyOwner(key)` for a tracked key.
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: slot  !< Owner slot.
   integer(int32)               :: owner !< Owner ID.

   owner = UI_OWNER_NONE
   if (slot > 0_int32) owner = ctx%owner_curr(slot)
   endfunction ui_get_key_owner

   subroutine ui_update_key_owners(ctx)
   !< The ownership's frame step (`UpdateKeyboardInputs`): the next owner becomes current, released keys lose it.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32)                  :: s    !< Slot.
   logical                         :: down !< Key down.

   do s = 1_int32, UI_SLOTS
      down = ctx%io%key_down(io_key_index(ImGuiKey_MouseLeft + s - 1_int32))
      ctx%owner_curr(s) = ctx%owner_next(s)
      if (.not. down) ctx%owner_next(s) = UI_OWNER_NONE
      ctx%lock_until_release(s) = ctx%lock_until_release(s) .and. down
      ctx%lock_this_frame(s) = ctx%lock_until_release(s)
   enddo
   call io_keys_new_frame(ctx%keys, ctx%io) ! the other keys' owners and the shortcuts' routes (P20)
   endsubroutine ui_update_key_owners

   ! text input's frame (P20)

   subroutine ui_input_text_new_frame(ctx)
   !< `NewFrame`'s text-input part: a slider's or drag's text input, the reactivation and the deactivated field's
   !< text forgotten when stale,
   !< `io.WantTextInput` from the last frame's request, the IME data kept as the previous and reset.
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%temp_input_id /= 0_int32 .and. ctx%active_id /= ctx%temp_input_id) ctx%temp_input_id = 0_int32
   if (ctx%input_text_reactivate_id /= 0_int32 .and. ctx%input_text_reactivate_id /= ctx%deactivated_id) &
      ctx%input_text_reactivate_id = 0_int32
   if (ctx%input_text_deactivated%elapse_frame < ctx%frame_count) ctx%input_text_deactivated%id = 0_int32
   ctx%want_text_input = .false.
   if (ctx%want_text_input_next_frame /= -1_int32) ctx%want_text_input = ctx%want_text_input_next_frame /= 0_int32
   ctx%want_text_input_next_frame = -1_int32
   ctx%ime_prev_want_visible = ctx%ime_want_visible
   ctx%ime_prev_want_text_input = ctx%ime_want_text_input
   ctx%ime_prev_input_pos = ctx%ime_input_pos
   ctx%ime_prev_input_line_height = ctx%ime_input_line_height
   ctx%ime_want_visible = .false.
   ctx%ime_want_text_input = .false.
   endsubroutine ui_input_text_new_frame

   subroutine ui_input_text_end_frame(ctx)
   !< `EndFrame`'s text-input part: the IME data compared with the previous (`ime_changed`: the platform is to be
   !< told), the text input wanted next frame.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%ime_changed = (ctx%ime_want_visible .neqv. ctx%ime_prev_want_visible) .or. &
                     (ctx%ime_want_text_input .neqv. ctx%ime_prev_want_text_input) .or. &
                     any(ctx%ime_input_pos /= ctx%ime_prev_input_pos) .or. &
                     ctx%ime_input_line_height /= ctx%ime_prev_input_line_height
   ctx%want_text_input_next_frame = merge(1_int32, 0_int32, ctx%ime_want_text_input)
   endsubroutine ui_input_text_end_frame

   ! mouse

   pure function ui_is_mouse_down(ctx, button, owner) result(down)
   !< `IsMouseDown(button[, owner_id])`.
   type(ui_context), intent(in)           :: ctx    !< Context.
   integer(int32),   intent(in)           :: button !< Button.
   integer(int32),   intent(in), optional :: owner  !< Owner ID (default UI_OWNER_ANY).
   logical                                :: down   !< Down.
   integer(int32)                         :: o      !< Owner.

   o = UI_OWNER_ANY
   if (present(owner)) o = owner
   down = ctx%io%mouse_down(button) .and. ui_test_key_owner(ctx, button + 1_int32, o)
   endfunction ui_is_mouse_down

   pure function ui_is_mouse_clicked(ctx, button, repeat, owner) result(clicked)
   !< `IsMouseClicked(button, flags, owner_id)`, `repeat` for ImGuiInputFlags_Repeat.
   type(ui_context), intent(in)           :: ctx     !< Context.
   integer(int32),   intent(in)           :: button  !< Button.
   logical,          intent(in), optional :: repeat  !< Repeat while held (default false).
   integer(int32),   intent(in), optional :: owner   !< Owner ID (default UI_OWNER_ANY).
   logical                                :: clicked !< Clicked.
   real(c_float)                          :: t       !< Down duration.
   logical                                :: rep     !< Repeat.
   integer(int32)                         :: o       !< Owner.

   clicked = .false.
   if (.not. ctx%io%mouse_down(button)) return
   t = ctx%io%mouse_down_duration(button)
   if (t < 0.0_c_float) return
   rep = .false.
   if (present(repeat)) rep = repeat
   o = UI_OWNER_ANY
   if (present(owner)) o = owner
   if (t == 0.0_c_float) then
      clicked = .true.
   elseif (rep .and. t > ctx%io%key_repeat_delay) then
      clicked = ui_calc_typematic_repeat_amount(t - ctx%io%delta_time, t, ctx%io%key_repeat_delay, &
                                                ctx%io%key_repeat_rate) > 0_int32
   endif
   if (.not. clicked) return
   clicked = ui_test_key_owner(ctx, button + 1_int32, o)
   endfunction ui_is_mouse_clicked

   pure function ui_is_mouse_released(ctx, button, owner) result(released)
   !< `IsMouseReleased(button[, owner_id])`.
   type(ui_context), intent(in)           :: ctx      !< Context.
   integer(int32),   intent(in)           :: button   !< Button.
   integer(int32),   intent(in), optional :: owner    !< Owner ID (default UI_OWNER_ANY).
   logical                                :: released !< Released this frame.
   integer(int32)                         :: o        !< Owner.

   o = UI_OWNER_ANY
   if (present(owner)) o = owner
   released = ctx%io%mouse_released(button) .and. ui_test_key_owner(ctx, button + 1_int32, o)
   endfunction ui_is_mouse_released

   pure function ui_is_mouse_drag_past_threshold(ctx, button, lock_threshold) result(past)
   !< `IsMouseDragPastThreshold(button, lock_threshold)` (< 0: io.MouseDragThreshold).
   type(ui_context), intent(in) :: ctx            !< Context.
   integer(int32),   intent(in) :: button         !< Button.
   real(c_float),    intent(in) :: lock_threshold !< Threshold [pixels].
   logical                      :: past           !< Past the threshold.
   real(c_float)                :: t              !< Threshold.

   t = lock_threshold
   if (t < 0.0_c_float) t = ctx%io%mouse_drag_threshold
   past = ctx%io%mouse_drag_max_distance_sqr(button) >= t * t
   endfunction ui_is_mouse_drag_past_threshold

   pure function ui_is_mouse_dragging(ctx, button) result(dragging)
   !< `IsMouseDragging(button, -1)`.
   type(ui_context), intent(in) :: ctx      !< Context.
   integer(int32),   intent(in) :: button   !< Button.
   logical                      :: dragging !< Down and past the drag threshold.

   dragging = .false.
   if (.not. ctx%io%mouse_down(button)) return
   dragging = ui_is_mouse_drag_past_threshold(ctx, button, -1.0_c_float)
   endfunction ui_is_mouse_dragging

   pure function ui_calc_typematic_repeat_amount(t0, t1, repeat_delay, repeat_rate) result(count)
   !< `CalcTypematicRepeatAmount`.
   real(c_float), intent(in) :: t0           !< Previous time.
   real(c_float), intent(in) :: t1           !< Current time.
   real(c_float), intent(in) :: repeat_delay !< Delay.
   real(c_float), intent(in) :: repeat_rate  !< Rate.
   integer(int32)            :: count        !< Repeats.
   integer(int32)            :: c0, c1       !< Counts at t0, t1.

   if (t1 == 0.0_c_float) then
      count = 1_int32
      return
   endif
   count = 0_int32
   if (t0 >= t1) return
   if (repeat_rate <= 0.0_c_float) then
      if (t0 < repeat_delay .and. t1 >= repeat_delay) count = 1_int32
      return
   endif
   c0 = -1_int32
   if (t0 >= repeat_delay) c0 = int((t0 - repeat_delay) / repeat_rate, int32)
   c1 = -1_int32
   if (t1 >= repeat_delay) c1 = int((t1 - repeat_delay) / repeat_rate, int32)
   count = c1 - c0
   endfunction ui_calc_typematic_repeat_amount

   pure function ui_is_mouse_hovering_rect(ctx, r_min_x, r_min_y, r_max_x, r_max_y, clip) result(hovering)
   !< `IsMouseHoveringRect(r_min, r_max, clip)`: clipped by the current window's clip rect when `clip` (default true).
   type(ui_context), intent(in)           :: ctx      !< Context.
   real(c_float),    intent(in)           :: r_min_x  !< Rect's min x.
   real(c_float),    intent(in)           :: r_min_y  !< Rect's min y.
   real(c_float),    intent(in)           :: r_max_x  !< Rect's max x.
   real(c_float),    intent(in)           :: r_max_y  !< Rect's max y.
   logical,          intent(in), optional :: clip     !< Clip by the current window's clip rect.
   logical                                :: hovering !< The mouse is in it.
   real(c_float)                          :: r(4)     !< Rect clipped.
   real(c_float)                          :: vp(4)    !< Viewport's rect.
   logical                                :: c        !< Clip.

   r = [r_min_x, r_min_y, r_max_x, r_max_y]
   c = .true.
   if (present(clip)) c = clip
   if (c) call rect_clip_with(r, ctx%windows(ctx%current_window)%clip_rect)
   hovering = rect_contains_pad(r, ctx%io%mouse_pos(1), ctx%io%mouse_pos(2), ctx%style%touch_extra_padding(1), &
                                ctx%style%touch_extra_padding(2))
   if (.not. hovering) return
   vp = [0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2)]
   hovering = rect_overlaps(vp, r)
   endfunction ui_is_mouse_hovering_rect

   subroutine ui_set_mouse_cursor(ctx, cursor)
   !< `SetMouseCursor(cursor)`.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: cursor !< ImGuiMouseCursor.

   ctx%mouse_cursor = cursor
   endsubroutine ui_set_mouse_cursor

   ! window relations, focus, display order

   pure function root_combined(ctx, w, popup_hierarchy) result(r)
   !< `GetCombinedRootWindow(window, popup_hierarchy, false)`.
   type(ui_context), intent(in) :: ctx             !< Context.
   integer(int32),   intent(in) :: w               !< Window.
   logical,          intent(in) :: popup_hierarchy !< Through popups.
   integer(int32)               :: r               !< Root.
   integer(int32)               :: last            !< Previous step.

   r = w
   last = 0_int32
   do while (last /= r)
      last = r
      r = ctx%windows(r)%root
      if (popup_hierarchy) r = ctx%windows(r)%root_popup_tree
   enddo
   endfunction root_combined

   pure function ui_is_window_child_of(ctx, w, potential_parent, popup_hierarchy) result(yes)
   !< `IsWindowChildOf(window, potential_parent, popup_hierarchy, false)`.
   type(ui_context), intent(in) :: ctx              !< Context.
   integer(int32),   intent(in) :: w                !< Window.
   integer(int32),   intent(in) :: potential_parent !< Potential parent.
   logical,          intent(in) :: popup_hierarchy  !< Through popups.
   logical                      :: yes              !< A child (or itself).
   integer(int32)               :: root             !< Root of the window.
   integer(int32)               :: x                !< Walker.

   yes = .true.
   root = root_combined(ctx, w, popup_hierarchy)
   if (root == potential_parent) return
   x = w
   do while (x /= 0_int32)
      if (x == potential_parent) return
      if (x == root) exit
      x = ctx%windows(x)%parent
   enddo
   yes = .false.
   endfunction ui_is_window_child_of

   pure function ui_is_window_within_begin_stack_of(ctx, w, potential_parent) result(yes)
   !< `IsWindowWithinBeginStackOf(window, potential_parent)`.
   type(ui_context), intent(in) :: ctx              !< Context.
   integer(int32),   intent(in) :: w                !< Window.
   integer(int32),   intent(in) :: potential_parent !< Potential parent.
   logical                      :: yes              !< Within its Begin stack.
   integer(int32)               :: x                !< Walker.

   yes = .true.
   if (ctx%windows(w)%root == potential_parent) return
   x = w
   do while (x /= 0_int32)
      if (x == potential_parent) return
      x = ctx%windows(x)%parent_in_begin_stack
   enddo
   yes = .false.
   endfunction ui_is_window_within_begin_stack_of

   pure function ui_find_window_display_index(ctx, w) result(i)
   !< `FindWindowDisplayIndex(window)`: its index in the display order (1-based, 0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   integer(int32)               :: i   !< Index.

   do i = 1_int32, ctx%n_windows
      if (ctx%order(i) == w) return
   enddo
   i = 0_int32
   endfunction ui_find_window_display_index

   pure function ui_is_window_above(ctx, above, below) result(yes)
   !< `IsWindowAbove(potential_above, potential_below)`.
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: above !< Potential above.
   integer(int32),   intent(in) :: below !< Potential below.
   logical                      :: yes   !< Above.
   integer(int32)               :: la    !< Display layer of above.
   integer(int32)               :: lb    !< Display layer of below.
   integer(int32)               :: i     !< Counter.

   la = merge(1_int32, 0_int32, iand(ctx%windows(above)%flags, ImGuiWindowFlags_Tooltip) /= 0_int32)
   lb = merge(1_int32, 0_int32, iand(ctx%windows(below)%flags, ImGuiWindowFlags_Tooltip) /= 0_int32)
   if (la /= lb) then
      yes = la > lb
      return
   endif
   yes = .false.
   do i = ctx%n_windows, 1_int32, -1_int32
      if (ctx%order(i) == above) then
         yes = .true.
         return
      endif
      if (ctx%order(i) == below) return
   enddo
   endfunction ui_is_window_above

   subroutine ui_update_window_in_focus_order_list(ctx, w, just_created, new_flags)
   !< `UpdateWindowInFocusOrderList`.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: w            !< Window.
   logical,          intent(in)    :: just_created !< Created this frame.
   integer(int32),   intent(in)    :: new_flags    !< ImGuiWindowFlags.
   logical                         :: explicit     !< An explicit child.
   logical                         :: changed      !< The child flag changed.
   integer(int32)                  :: n            !< Counter.

   explicit = iand(new_flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. &
              (iand(new_flags, ImGuiWindowFlags_Popup) == 0_int32 .or. iand(new_flags, ImGuiWindowFlags_ChildMenu) /= 0_int32)
   changed = explicit .neqv. ctx%windows(w)%is_explicit_child
   if ((just_created .or. changed) .and. .not. explicit) then
      ctx%n_focus = ctx%n_focus + 1_int32
      ctx%focus(ctx%n_focus) = w
      ctx%windows(w)%focus_order = ctx%n_focus
   elseif (.not. just_created .and. changed .and. explicit) then
      do n = ctx%windows(w)%focus_order + 1_int32, ctx%n_focus
         ctx%windows(ctx%focus(n))%focus_order = ctx%windows(ctx%focus(n))%focus_order - 1_int32
         ctx%focus(n - 1_int32) = ctx%focus(n)
      enddo
      ctx%n_focus = ctx%n_focus - 1_int32
      ctx%windows(w)%focus_order = -1_int32
   endif
   ctx%windows(w)%is_explicit_child = explicit
   endsubroutine ui_update_window_in_focus_order_list

   subroutine ui_bring_window_to_focus_front(ctx, w)
   !< `BringWindowToFocusFront(window)` (a root window).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32)                  :: cur !< Its focus order.
   integer(int32)                  :: n   !< Counter.

   cur = ctx%windows(w)%focus_order
   if (cur < 1_int32) return
   if (ctx%focus(ctx%n_focus) == w) return
   do n = cur, ctx%n_focus - 1_int32
      ctx%focus(n) = ctx%focus(n + 1_int32)
      ctx%windows(ctx%focus(n))%focus_order = ctx%windows(ctx%focus(n))%focus_order - 1_int32
   enddo
   ctx%focus(ctx%n_focus) = w
   ctx%windows(w)%focus_order = ctx%n_focus
   endsubroutine ui_bring_window_to_focus_front

   subroutine ui_bring_window_to_display_front(ctx, w)
   !< `BringWindowToDisplayFront(window)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32)                  :: i   !< Counter.
   integer(int32)                  :: k   !< Shift counter.

   if (ctx%order(ctx%n_windows) == w .or. root_dock_tree(ctx, ctx%order(ctx%n_windows)) == w) return
   do i = ctx%n_windows - 1_int32, 1_int32, -1_int32
      if (ctx%order(i) == w) then
         do k = i, ctx%n_windows - 1_int32
            ctx%order(k) = ctx%order(k + 1_int32)
         enddo
         ctx%order(ctx%n_windows) = w
         exit
      endif
   enddo
   endsubroutine ui_bring_window_to_display_front

   subroutine ui_bring_window_to_display_back(ctx, w)
   !< `BringWindowToDisplayBack(window)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32)                  :: i   !< Counter.
   integer(int32)                  :: k   !< Shift counter.

   if (ctx%order(1) == w) return
   do i = 1_int32, ctx%n_windows
      if (ctx%order(i) == w) then
         do k = i, 2_int32, -1_int32
            ctx%order(k) = ctx%order(k - 1_int32)
         enddo
         ctx%order(1) = w
         exit
      endif
   enddo
   endsubroutine ui_bring_window_to_display_back

   subroutine ui_set_nav_window(ctx, w)
   !< `SetNavWindow(window)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window (0: none).

   if (ctx%nav_window /= w) then
      ctx%nav_window = w
      ctx%nav_last_valid_selection_user_data = UI_SEL_INVALID
   endif
   ctx%nav_init_request = .false.
   ctx%nav_move_submitted = .false. ! P23
   ctx%nav_move_scoring_items = .false.
   call ui_nav_update_any_request_flag(ctx)
   endsubroutine ui_set_nav_window

   subroutine ui_set_focus_id(ctx, id, w)
   !< `SetFocusID(id, window)`.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: id    !< ID.
   integer(int32),   intent(in)    :: w     !< Window.
   integer(int32)                  :: layer !< Navigation layer.

   if (ctx%nav_window /= w) call ui_set_nav_window(ctx, w)
   layer = ctx%windows(w)%nav_layer_current
   ctx%nav_id = id
   ctx%nav_layer = layer
   call ui_set_nav_focus_scope(ctx, ui_current_focus_scope(ctx)) ! P21
   ctx%windows(w)%nav_last_ids(layer) = id
   if (ctx%last_item_id == id) ctx%windows(w)%nav_rect_rel(:, layer) = ui_window_rect_abs_to_rel(ctx%windows(w), &
                                                                                                ctx%last_item_nav_rect)
   ctx%nav_id_item_flags = 0_int32 ! P23
   if (ctx%last_item_id == id) ctx%nav_id_item_flags = ctx%last_item_flags
   if (id == ctx%active_id_is_alive) ctx%nav_id_is_alive = .true.
   if (ctx%active_id_source == UI_INPUT_SOURCE_KEYBOARD .or. ctx%active_id_source == UI_INPUT_SOURCE_GAMEPAD) then ! P23
      ctx%nav_highlight_item_under_nav = .true.
   elseif (ctx%config_nav_cursor_visible_auto) then
      ctx%nav_cursor_visible = .false.
   endif
   call ui_nav_clear_preferred_pos_for_axis(ctx, 1_int32)
   call ui_nav_clear_preferred_pos_for_axis(ctx, 2_int32)
   endsubroutine ui_set_focus_id

   ! keyboard navigation (P23): the requests, the focused ID's helpers, the focus API

   pure function ui_window_rect_rel_to_abs(win, r) result(a)
   !< `WindowRectRelToAbs(window, r)`: a rect relative to the window's `cursor_start_pos`, absolute.
   type(ui_window), intent(in) :: win  !< Window.
   real(c_float),   intent(in) :: r(4) !< Rect, relative.
   real(c_float)               :: a(4) !< Rect, absolute.

   a = [r(1) + win%cursor_start_pos(1), r(2) + win%cursor_start_pos(2), r(3) + win%cursor_start_pos(1), &
        r(4) + win%cursor_start_pos(2)]
   endfunction ui_window_rect_rel_to_abs

   subroutine ui_nav_update_any_request_flag(ctx)
   !< `NavUpdateAnyRequestFlag()`: a move or init request wants the items scored.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%nav_any_request = ctx%nav_move_scoring_items .or. ctx%nav_init_request
   endsubroutine ui_nav_update_any_request_flag

   subroutine ui_nav_item_clear(res)
   !< `ImGuiNavItemData::Clear()` (the rect kept).
   type(ui_nav_item), intent(inout) :: res !< Result.

   res%window = 0_int32
   res%id = 0_int32
   res%focus_scope_id = 0_int32
   res%item_flags = 0_int32
   res%selection_user_data = UI_SEL_INVALID
   res%dist_box = FLT_MAX
   res%dist_center = FLT_MAX
   res%dist_axial = FLT_MAX
   endsubroutine ui_nav_item_clear

   subroutine ui_nav_clear_preferred_pos_for_axis(ctx, axis)
   !< `NavClearPreferredPosForAxis(axis)`: the focused window's preferred scoring position forgotten on an axis.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: axis !< Axis (1: x, 2: y).

   if (ctx%nav_window == 0_int32) return
   ctx%windows(ctx%windows(ctx%nav_window)%root_nav)%nav_preferred_scoring_pos_rel(axis, ctx%nav_layer) = FLT_MAX
   endsubroutine ui_nav_clear_preferred_pos_for_axis

   subroutine ui_set_nav_id(ctx, id, layer, focus_scope_id, rect_rel)
   !< `SetNavID(id, nav_layer, focus_scope_id, rect_rel)`: the focused ID in the focused window.
   type(ui_context), intent(inout) :: ctx            !< Context.
   integer(int32),   intent(in)    :: id             !< ID.
   integer(int32),   intent(in)    :: layer          !< Navigation layer.
   integer(int32),   intent(in)    :: focus_scope_id !< Focus scope.
   real(c_float),    intent(in)    :: rect_rel(4)    !< The item's rect, relative to the window.

   ctx%nav_id = id
   ctx%nav_layer = layer
   call ui_set_nav_focus_scope(ctx, focus_scope_id)
   ctx%windows(ctx%nav_window)%nav_last_ids(layer) = id
   ctx%windows(ctx%nav_window)%nav_rect_rel(:, layer) = rect_rel
   call ui_nav_clear_preferred_pos_for_axis(ctx, 1_int32)
   call ui_nav_clear_preferred_pos_for_axis(ctx, 2_int32)
   endsubroutine ui_set_nav_id

   subroutine ui_set_nav_cursor_visible(ctx, visible)
   !< `SetNavCursorVisible(visible)`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   logical,          intent(in)    :: visible !< Visible.
   logical                         :: v       !< Visible, after the window's flags.

   v = visible
   if (ctx%config_nav_cursor_visible_always) v = .true.
   if (ctx%nav_window > 0_int32) then
      if (iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_NoNavInputs) /= 0_int32) v = .false.
   endif
   ctx%nav_cursor_visible = v
   endsubroutine ui_set_nav_cursor_visible

   subroutine ui_set_nav_cursor_visible_after_move(ctx)
   !< `SetNavCursorVisibleAfterMove()`: the cursor shown after a keyboard move (unless the window takes no navigation
   !< input or the keyboard navigation is off), the item under it highlighted.
   type(ui_context), intent(inout) :: ctx    !< Context.
   logical                         :: no_nav !< The focused window takes no navigation input.

   no_nav = .false.
   if (ctx%nav_window > 0_int32) no_nav = iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_NoNavInputs) /= 0_int32
   if (no_nav) then
      ctx%nav_cursor_visible = .false.
   elseif (ctx%nav_input_source == UI_INPUT_SOURCE_KEYBOARD .and. .not. ctx%config_nav_enabled) then
      ctx%nav_cursor_visible = .false.
   elseif (ctx%nav_input_source == UI_INPUT_SOURCE_GAMEPAD) then ! no gamepad navigation
      ctx%nav_cursor_visible = .false.
   elseif (ctx%config_nav_cursor_visible_auto) then
      ctx%nav_cursor_visible = .true.
   endif
   ctx%nav_highlight_item_under_nav = .true.
   ctx%nav_mouse_pos_dirty = .true.
   endsubroutine ui_set_nav_cursor_visible_after_move

   subroutine ui_nav_highlight_activated(ctx, id)
   !< `NavHighlightActivated(id)`: an item activated from afar shown hovered a short while.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Item ID.

   ctx%nav_highlight_activated_id = id
   ctx%nav_highlight_activated_timer = NAV_ACTIVATE_HIGHLIGHT_TIMER
   endsubroutine ui_nav_highlight_activated

   pure function ui_nav_move_request_but_no_result_yet(ctx) result(yes)
   !< `NavMoveRequestButNoResultYet()`.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< A move request scoring with no result yet.

   yes = ctx%nav_move_scoring_items .and. ctx%nav_move_result_local%id == 0_int32 .and. &
         ctx%nav_move_result_other%id == 0_int32
   endfunction ui_nav_move_request_but_no_result_yet

   subroutine ui_nav_move_request_submit(ctx, move_dir, clip_dir, move_flags, scroll_flags)
   !< `NavMoveRequestSubmit(move_dir, clip_dir, move_flags, scroll_flags)`: a move request scored by the items to come.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: move_dir     !< Direction (`ImGuiDir`, -1: none, tabbing).
   integer(int32),   intent(in)    :: clip_dir     !< Clipping direction.
   integer(int32),   intent(in)    :: move_flags   !< `UI_NAV_MOVE_*` flags.
   integer(int32),   intent(in)    :: scroll_flags !< `ImGuiScrollFlags`.
   integer(int32)                  :: f            !< Flags.

   f = move_flags
   if (iand(f, UI_NAV_MOVE_IS_TABBING) /= 0_int32) f = ior(f, UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID)
   ctx%nav_move_submitted = .true.
   ctx%nav_move_scoring_items = .true.
   ctx%nav_move_dir = move_dir
   ctx%nav_move_clip_dir = clip_dir
   ctx%nav_move_flags = f
   ctx%nav_move_scroll_flags = scroll_flags
   ctx%nav_move_forward_to_next_frame = .false.
   ctx%nav_move_key_mods = ctx%io%key_mods
   if (iand(f, UI_NAV_MOVE_FOCUS_API) /= 0_int32) ctx%nav_move_key_mods = 0_int32
   call ui_nav_item_clear(ctx%nav_move_result_local)
   call ui_nav_item_clear(ctx%nav_move_result_local_visible)
   call ui_nav_item_clear(ctx%nav_move_result_other)
   ctx%nav_tabbing_counter = 0_int32
   call ui_nav_item_clear(ctx%nav_tabbing_result_first)
   call ui_nav_update_any_request_flag(ctx)
   endsubroutine ui_nav_move_request_submit

   subroutine ui_nav_move_request_resolve_with_last_item(ctx)
   !< `NavMoveRequestResolveWithLastItem(&g.NavMoveResultLocal)`: the last item is the move's result.
   type(ui_context), intent(inout) :: ctx !< Context.
   type(ui_nav_item)               :: res !< Result.

   ctx%nav_move_scoring_items = .false.
   res = ctx%nav_move_result_local
   call nav_apply_item_to_result(ctx, res)
   ctx%nav_move_result_local = res
   call ui_nav_update_any_request_flag(ctx)
   endsubroutine ui_nav_move_request_resolve_with_last_item

   subroutine ui_nav_move_request_resolve_with_past_tree_node(ctx, id, item_flags, nav_rect)
   !< `NavMoveRequestResolveWithPastTreeNode(&g.NavMoveResultLocal, tree_node_data)`: a tree node pushed before is the
   !< result (`TreePop` with `NavLeftJumpsToParent`).
   type(ui_context), intent(inout) :: ctx         !< Context.
   integer(int32),   intent(in)    :: id          !< The tree node's ID.
   integer(int32),   intent(in)    :: item_flags  !< Its item flags.
   real(c_float),    intent(in)    :: nav_rect(4) !< Its navigation rect.
   type(ui_nav_item)               :: res         !< Result.

   ctx%nav_move_scoring_items = .false.
   ctx%last_item_id = id
   ctx%last_item_flags = iand(item_flags, not(int(ImGuiItemFlags_HasSelectionUserData, int32)))
   ctx%last_item_nav_rect = nav_rect
   res = ctx%nav_move_result_local
   call nav_apply_item_to_result(ctx, res)
   ctx%nav_move_result_local = res
   call ui_nav_clear_preferred_pos_for_axis(ctx, 2_int32)
   call ui_nav_update_any_request_flag(ctx)
   endsubroutine ui_nav_move_request_resolve_with_past_tree_node

   subroutine ui_nav_move_request_cancel(ctx)
   !< `NavMoveRequestCancel()`.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%nav_move_submitted = .false.
   ctx%nav_move_scoring_items = .false.
   call ui_nav_update_any_request_flag(ctx)
   endsubroutine ui_nav_move_request_cancel

   subroutine ui_nav_move_request_forward(ctx, move_dir, clip_dir, move_flags, scroll_flags)
   !< `NavMoveRequestForward(move_dir, clip_dir, move_flags, scroll_flags)`: the request cancelled and submitted again
   !< next frame (modified).
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: move_dir     !< Direction.
   integer(int32),   intent(in)    :: clip_dir     !< Clipping direction.
   integer(int32),   intent(in)    :: move_flags   !< `UI_NAV_MOVE_*` flags.
   integer(int32),   intent(in)    :: scroll_flags !< `ImGuiScrollFlags`.

   call ui_nav_move_request_cancel(ctx)
   ctx%nav_move_forward_to_next_frame = .true.
   ctx%nav_move_dir = move_dir
   ctx%nav_move_clip_dir = clip_dir
   ctx%nav_move_flags = ior(move_flags, UI_NAV_MOVE_FORWARDED)
   ctx%nav_move_scroll_flags = scroll_flags
   endsubroutine ui_nav_move_request_forward

   subroutine ui_nav_move_request_try_wrapping(ctx, w, wrap_flags)
   !< `NavMoveRequestTryWrapping(window, wrap_flags)`: a move without a result in the window wraps (at the frame's end).
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: w          !< Window.
   integer(int32),   intent(in)    :: wrap_flags !< `UI_NAV_MOVE_WRAP_X`, `_WRAP_Y`, `_LOOP_X`, `_LOOP_Y`.

   if (ctx%nav_window == w .and. ctx%nav_move_scoring_items .and. ctx%nav_layer == ctx%windows(w)%nav_layer_current) &
      ctx%nav_move_flags = ior(iand(ctx%nav_move_flags, not(UI_NAV_MOVE_WRAP_MASK)), wrap_flags)
   endsubroutine ui_nav_move_request_try_wrapping

   function ui_nav_restore_last_child_nav_window(ctx, w) result(r)
   !< `NavRestoreLastChildNavWindow(window)`: the child last focused in a window, if still active, else the window.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   integer(int32)               :: r   !< Window to focus.

   r = w
   if (ctx%windows(w)%nav_last_child > 0_int32) then
      if (ctx%windows(ctx%windows(w)%nav_last_child)%was_active) r = ctx%windows(w)%nav_last_child
   endif
   endfunction ui_nav_restore_last_child_nav_window

   subroutine ui_nav_restore_layer(ctx, layer)
   !< `NavRestoreLayer(layer)`: back to a layer's last focused item (the main layer's child last focused), else its init.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: layer !< Navigation layer.
   integer(int32)                  :: w     !< Focused window.
   real(c_float)                   :: rect(4) !< Its last rect on the layer, copied (`ui_set_nav_id` sets it).

   if (layer == UI_LAYER_MAIN) then
      ctx%nav_window = ui_nav_restore_last_child_nav_window(ctx, ctx%nav_window)
      ctx%nav_last_valid_selection_user_data = UI_SEL_INVALID
   endif
   w = ctx%nav_window
   if (ctx%windows(w)%nav_last_ids(layer) /= 0_int32) then
      rect = ctx%windows(w)%nav_rect_rel(:, layer)
      call ui_set_nav_id(ctx, (ctx%windows(w)%nav_last_ids(layer)), layer, 0_int32, rect) ! copies: it sets them
   else
      ctx%nav_layer = layer
      call ui_nav_init_window(ctx, w, .true.)
   endif
   endsubroutine ui_nav_restore_layer

   pure function ui_is_window_nav_focusable(ctx, w) result(yes)
   !< `IsWindowNavFocusable(window)`: a root window active last frame, without `NoNavFocus` (Ctrl+Tab's list).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   logical                      :: yes !< Focusable by Ctrl+Tab.

   yes = ctx%windows(w)%was_active .and. ctx%windows(w)%root == w .and. &
         iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoNavFocus) == 0_int32
   endfunction ui_is_window_nav_focusable

   pure function ui_is_active_id_using_nav_dir(ctx, dir) result(yes)
   !< `IsActiveIdUsingNavDir(dir)`: the active item reads that arrow key itself.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: dir !< Direction (`ImGuiDir`).
   logical                      :: yes !< Used.

   yes = iand(ctx%active_id_using_nav_dir_mask, ishft(1_int32, dir)) /= 0_int32
   endfunction ui_is_active_id_using_nav_dir

   subroutine ui_focus_item(ctx)
   !< `FocusItem()`: the last item focused (the cursor moved to it, scrolled into view, its window focused).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: w      !< Window.
   integer(int32)                  :: scroll !< Scroll flags.

   w = ctx%current_window
   if (ctx%drag_drop_active .or. ctx%moving_window /= 0_int32) return
   scroll = ior(SCROLL_EDGE_X, SCROLL_EDGE_Y)
   if (ctx%windows(w)%appearing) scroll = ior(SCROLL_EDGE_X, SCROLL_CENTER_Y)
   call ui_set_nav_window(ctx, w)
   call ui_nav_move_request_submit(ctx, int(ImGuiDir_None, int32), int(ImGuiDir_Up, int32), &
                                   ior(ior(UI_NAV_MOVE_IS_TABBING, UI_NAV_MOVE_FOCUS_API), &
                                       ior(UI_NAV_MOVE_NO_SET_NAV_CURSOR_VISIBLE, UI_NAV_MOVE_NO_SELECT)), scroll)
   call ui_nav_move_request_resolve_with_last_item(ctx)
   endsubroutine ui_focus_item

   subroutine ui_activate_item_by_id(ctx, id)
   !< `ActivateItemByID(id)`: an item activated next frame, as if pressed.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Item ID.

   ctx%nav_next_activate_id = id
   ctx%nav_next_activate_flags = 0_int32
   endsubroutine ui_activate_item_by_id

   subroutine ui_set_keyboard_focus_here(ctx, offset)
   !< `SetKeyboardFocusHere(offset)`: the next item (`offset` items after it, -1: the last item) focused and activated
   !< next frame (a text field takes the keyboard).
   type(ui_context), intent(inout)        :: ctx    !< Context.
   integer(int32),   intent(in), optional :: offset !< Offset (default 0; >= -1).
   integer(int32)                         :: off    !< Offset.
   integer(int32)                         :: w      !< Window.
   integer(int32)                         :: scroll !< Scroll flags.

   off = 0_int32
   if (present(offset)) off = offset
   w = ctx%current_window
   if (ctx%drag_drop_active .or. ctx%moving_window /= 0_int32) return
   call ui_set_nav_window(ctx, w)
   scroll = ior(SCROLL_EDGE_X, SCROLL_EDGE_Y)
   if (ctx%windows(w)%appearing) scroll = ior(SCROLL_EDGE_X, SCROLL_CENTER_Y)
   call ui_nav_move_request_submit(ctx, int(ImGuiDir_None, int32), merge(int(ImGuiDir_Up, int32), &
                                   int(ImGuiDir_Down, int32), off < 0_int32), &
                                   ior(ior(UI_NAV_MOVE_IS_TABBING, UI_NAV_MOVE_ACTIVATE), &
                                       ior(UI_NAV_MOVE_FOCUS_API, UI_NAV_MOVE_NO_SET_NAV_CURSOR_VISIBLE)), scroll)
   if (off == -1_int32) then
      call ui_nav_move_request_resolve_with_last_item(ctx)
   else
      ctx%nav_tabbing_dir = 1_int32
      ctx%nav_tabbing_counter = off + 1_int32
   endif
   endsubroutine ui_set_keyboard_focus_here

   ! focus scopes (P21)

   function ui_window_nav_root_focus_scope(ctx, w) result(id)
   !< `window->NavRootFocusScopeId`: the focus scope `Begin` pushes, the window's ID (a navigation-flattened child's:
   !< its parent's, as the scope current when it begins).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   integer(int32)               :: id  !< Focus scope.
   integer(int32)               :: v   !< Window walked.

   id = 0_int32
   v = w
   do while (v > 0_int32)
      if (iand(ctx%windows(v)%child_flags, ImGuiChildFlags_NavFlattened) == 0_int32 .or. ctx%windows(v)%parent == 0_int32) &
         exit
      v = ctx%windows(v)%parent
   enddo
   if (v > 0_int32) id = ctx%windows(v)%id
   endfunction ui_window_nav_root_focus_scope

   function ui_current_focus_scope(ctx) result(id)
   !< `g.CurrentFocusScopeId`: the last scope pushed in the current window (a multi-selection's), else the window's own.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: id  !< Focus scope.

   id = 0_int32
   if (ctx%current_window == 0_int32) return
   if (ctx%n_focus_scopes > 0_int32) then
      if (ctx%focus_scope_windows(ctx%n_focus_scopes) == ctx%current_window) then
         id = ctx%focus_scope_ids(ctx%n_focus_scopes)
         return
      endif
   endif
   id = ui_window_nav_root_focus_scope(ctx, ctx%current_window)
   endfunction ui_current_focus_scope

   subroutine ui_push_focus_scope(ctx, id)
   !< `PushFocusScope(id)` in the current window.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Focus scope.
   integer(int32), allocatable     :: t(:) !< Grown stack.

   if (.not. allocated(ctx%focus_scope_ids)) allocate(ctx%focus_scope_ids(8), ctx%focus_scope_windows(8))
   if (ctx%n_focus_scopes >= size(ctx%focus_scope_ids, kind=int32)) then
      allocate(t(2_int32 * size(ctx%focus_scope_ids, kind=int32)))
      t(1:ctx%n_focus_scopes) = ctx%focus_scope_ids(1:ctx%n_focus_scopes)
      call move_alloc(t, ctx%focus_scope_ids)
      allocate(t(size(ctx%focus_scope_ids, kind=int32)))
      t(1:ctx%n_focus_scopes) = ctx%focus_scope_windows(1:ctx%n_focus_scopes)
      call move_alloc(t, ctx%focus_scope_windows)
   endif
   ctx%n_focus_scopes = ctx%n_focus_scopes + 1_int32
   ctx%focus_scope_ids(ctx%n_focus_scopes) = id
   ctx%focus_scope_windows(ctx%n_focus_scopes) = ctx%current_window
   endsubroutine ui_push_focus_scope

   subroutine ui_pop_focus_scope(ctx)
   !< `PopFocusScope()`.
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%n_focus_scopes > 0_int32) ctx%n_focus_scopes = ctx%n_focus_scopes - 1_int32
   endsubroutine ui_pop_focus_scope

   subroutine ui_set_nav_focus_scope(ctx, id)
   !< `SetNavFocusScope(focus_scope_id)`: the focused scope and its route (the scopes of the current window from the
   !< innermost when it is the current one, else the focused window's own), then the parents' scopes.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Focus scope (0: none).
   integer(int32)                  :: k   !< Counter.
   integer(int32)                  :: v   !< Window walked.

   ctx%nav_focus_scope_id = id
   ctx%n_nav_focus_route = 0_int32
   if (id == 0_int32 .or. ctx%nav_window == 0_int32) return
   if (id == ui_current_focus_scope(ctx)) then
      do k = ctx%n_focus_scopes, 1_int32, -1_int32
         if (ctx%focus_scope_windows(k) /= ctx%current_window) exit
         call route_push(ctx%focus_scope_ids(k))
      enddo
      call route_push(ui_window_nav_root_focus_scope(ctx, ctx%current_window))
   elseif (id == ui_window_nav_root_focus_scope(ctx, ctx%nav_window)) then
      call route_push(id)
   else
      return
   endif
   v = ctx%nav_window
   do while (v > 0_int32) ! ParentWindowForFocusRoute: the parent in the stack of a window that is not a root
      if (ctx%windows(v)%root == v) exit
      v = ctx%windows(v)%parent
      if (v > 0_int32) call route_push(ui_window_nav_root_focus_scope(ctx, v))
   enddo
   contains
      subroutine route_push(s)
      !< A scope appended to the route (beyond its capacity dropped).
      integer(int32), intent(in) :: s !< Scope.

      if (ctx%n_nav_focus_route >= size(ctx%nav_focus_route, kind=int32)) return
      ctx%n_nav_focus_route = ctx%n_nav_focus_route + 1_int32
      ctx%nav_focus_route(ctx%n_nav_focus_route) = s
      endsubroutine route_push
   endsubroutine ui_set_nav_focus_scope

   pure function ui_is_in_nav_focus_route(ctx, id) result(yes)
   !< `IsInNavFocusRoute(focus_scope_id)`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Focus scope.
   logical                      :: yes !< In the route.

   yes = ctx%nav_focus_scope_id == id
   if (.not. yes) yes = any(ctx%nav_focus_route(1:ctx%n_nav_focus_route) == id)
   endfunction ui_is_in_nav_focus_route

   subroutine ui_nav_init_window(ctx, w, force_reinit)
   !< `NavInitWindow(window, force_reinit)`: request the first item of a focused window as the focused ID.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: w            !< Window (the focused one).
   logical,          intent(in)    :: force_reinit !< Re-initialise.
   logical                         :: init         !< Initialise.

   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoNavInputs) /= 0_int32) then
      ctx%nav_id = 0_int32
      call ui_set_nav_focus_scope(ctx, ui_window_nav_root_focus_scope(ctx, w)) ! P21
      return
   endif
   init = w == ctx%windows(w)%root .or. iand(ctx%windows(w)%flags, ImGuiWindowFlags_Popup) /= 0_int32 .or. &
          ctx%windows(w)%nav_last_ids(0) == 0_int32 .or. force_reinit
   if (init) then ! the layer as a copy: `ui_set_nav_id` sets it
      call ui_set_nav_id(ctx, 0_int32, (ctx%nav_layer), ui_window_nav_root_focus_scope(ctx, w), &
                         [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float])
      ctx%nav_init_request = .true.
      ctx%nav_init_request_from_move = .false. ! P23
      ctx%nav_init_result_id = 0_int32
      call ui_nav_update_any_request_flag(ctx)
   else
      ctx%nav_id = ctx%windows(w)%nav_last_ids(0)
      call ui_set_nav_focus_scope(ctx, ui_window_nav_root_focus_scope(ctx, w)) ! P21
   endif
   endsubroutine ui_nav_init_window

   subroutine ui_nav_init_request_apply_result(ctx)
   !< `NavInitRequestApplyResult()`: the item the init request found becomes the focused ID (and the item just moved to;
   !< figure_ui_nav's `NavUpdate` calls it with a result, then ends the request).
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%nav_window == 0_int32) return
   if (ctx%nav_id /= ctx%nav_init_result_id) then
      ctx%nav_just_moved_from_focus_scope_id = ctx%nav_focus_scope_id ! P21
      ctx%nav_just_moved_to_id = ctx%nav_init_result_id
      ctx%nav_just_moved_to_focus_scope_id = ctx%nav_init_result_focus_scope_id
      ctx%nav_just_moved_to_key_mods = 0_int32
      ctx%nav_just_moved_to_is_tabbing = .false.
      ctx%nav_just_moved_to_is_init = .true. ! P23
      ctx%nav_just_moved_to_has_selection_data = iand(ctx%nav_init_result_item_flags, &
                                                      ImGuiItemFlags_HasSelectionUserData) /= 0_int32
   endif
   call ui_set_nav_id(ctx, ctx%nav_init_result_id, (ctx%nav_layer), ctx%nav_init_result_focus_scope_id, & ! a copy
                      ctx%nav_init_result_rect)
   ctx%nav_id_is_alive = .true.
   if (ctx%nav_init_result_selection_user_data /= UI_SEL_INVALID) &
      ctx%nav_last_valid_selection_user_data = ctx%nav_init_result_selection_user_data
   if (ctx%nav_init_request_from_move) call ui_set_nav_cursor_visible_after_move(ctx)
   endsubroutine ui_nav_init_request_apply_result

   recursive subroutine ui_focus_window(ctx, w, flags)
   !< `FocusWindow(window, flags)`: focus a window (0: none), bring its root to the front, close the popups over it.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in)           :: w     !< Window (0: none).
   integer(int32),   intent(in), optional :: flags !< ImGuiFocusRequestFlags.
   integer(int32)                         :: f     !< Flags.
   integer(int32)                         :: win   !< Window focused.
   integer(int32)                         :: front !< Its root.
   integer(int32)                         :: display_front !< Its root in the dock tree (P24).
   logical                                :: host_active !< The active ID is its dock node's host's (P24).
   integer(int32)                         :: blocking !< The modal blocking it.

   f = 0_int32
   if (present(flags)) f = flags
   win = w
   ! a window below a modal is not focused (brought right under the modal); the popups over the top-most modal closed
   if (iand(f, UI_FOCUS_UNLESS_BELOW_MODAL) /= 0_int32 .and. ctx%nav_window /= win) then
      blocking = ui_find_blocking_modal(ctx, win)
      if (blocking > 0_int32) then
         if (win > 0_int32) then
            if (win == ctx%windows(win)%root .and. &
                iand(ctx%windows(win)%flags, ImGuiWindowFlags_NoBringToFrontOnFocus) == 0_int32) &
               call ui_bring_window_to_display_behind(ctx, win, blocking)
         endif
         call ui_close_popups_over_window(ctx, ui_get_top_most_popup_modal(ctx), .false.)
         return
      endif
   endif
   if (iand(f, UI_FOCUS_RESTORE_CHILD) /= 0_int32 .and. win > 0_int32) then
      if (ctx%windows(win)%nav_last_child > 0_int32) then
         if (ctx%windows(ctx%windows(win)%nav_last_child)%was_active) win = ctx%windows(win)%nav_last_child
      endif
   endif
   if (ctx%nav_window /= win) then
      call ui_set_nav_window(ctx, win)
      if (win > 0_int32 .and. ctx%nav_highlight_item_under_nav) ctx%nav_mouse_pos_dirty = .true. ! P23
      ctx%nav_id = 0_int32
      if (win > 0_int32) ctx%nav_id = ctx%windows(win)%nav_last_ids(0)
      ctx%nav_layer = UI_LAYER_MAIN
      if (win > 0_int32) then ! P21
         call ui_set_nav_focus_scope(ctx, ui_window_nav_root_focus_scope(ctx, win))
      else
         call ui_set_nav_focus_scope(ctx, 0_int32)
      endif
      ctx%nav_id_is_alive = .false.
      ctx%nav_last_valid_selection_user_data = UI_SEL_INVALID ! P23
      call ui_close_popups_over_window(ctx, win, .false.)
   endif
   front = 0_int32
   display_front = 0_int32
   host_active = .false. ! the active ID is the dock node's host's (its tabs, P24)
   if (win > 0_int32) then
      front = ctx%windows(win)%root
      display_front = root_dock_tree(ctx, win) ! RootWindowDockTree: a docked window's dock space (P24)
      if (ctx%active_id_window > 0_int32 .and. ctx%windows(win)%dock_node > 0_int32) &
         host_active = ctx%dock%nodes(ctx%windows(win)%dock_node)%host_window == ctx%active_id_window
   endif
   if (ctx%active_id /= 0_int32 .and. ctx%active_id_window > 0_int32) then
      if (ctx%windows(ctx%active_id_window)%root /= front .and. .not. ctx%active_id_no_clear_on_focus_loss .and. &
          .not. host_active) call ui_clear_active_id(ctx)
   endif
   if (win == 0_int32) return
   ctx%windows(win)%last_frame_just_focused = ctx%frame_count
   call ui_bring_window_to_focus_front(ctx, front)
   if (iand(ior(ior(ctx%windows(win)%flags, ctx%windows(front)%flags), ctx%windows(display_front)%flags), &
            ImGuiWindowFlags_NoBringToFrontOnFocus) == 0_int32) call ui_bring_window_to_display_front(ctx, display_front)
   endsubroutine ui_focus_window

   recursive subroutine ui_focus_top_most_window_under_one(ctx, under, ignore, flags)
   !< `FocusTopMostWindowUnderOne(under_this_window, ignore_window, NULL, flags)`.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: under  !< Window to start under (0: the top).
   integer(int32),   intent(in)    :: ignore !< Window to skip (0: none).
   integer(int32),   intent(in)    :: flags  !< ImGuiFocusRequestFlags.
   integer(int32)                  :: start  !< First index.
   integer(int32)                  :: offset !< Offset from `under`.
   integer(int32)                  :: u      !< Root of `under`.
   integer(int32)                  :: i      !< Counter.
   integer(int32)                  :: w      !< Candidate.
   integer(int32)                  :: both   !< NoMouseInputs | NoNavInputs.

   start = ctx%n_focus
   if (under > 0_int32) then
      offset = -1_int32
      u = under
      do while (iand(ctx%windows(u)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32)
         u = ctx%windows(u)%parent
         offset = 0_int32
      enddo
      start = ctx%windows(u)%focus_order + offset
   endif
   both = ior(ImGuiWindowFlags_NoMouseInputs, ImGuiWindowFlags_NoNavInputs)
   do i = start, 1_int32, -1_int32
      w = ctx%focus(i)
      if (w == ignore .or. .not. ctx%windows(w)%was_active) cycle
      if (iand(ctx%windows(w)%flags, both) /= both) then
         call ui_focus_window(ctx, w, flags)
         return
      endif
   enddo
   call ui_focus_window(ctx, 0_int32, flags)
   endsubroutine ui_focus_top_most_window_under_one

   subroutine ui_update_window_parent_and_root_links(ctx, w, flags, parent)
   !< `UpdateWindowParentAndRootLinks(window, flags, parent_window)` (no docking).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: w      !< Window.
   integer(int32),   intent(in)    :: flags  !< ImGuiWindowFlags.
   integer(int32),   intent(in)    :: parent !< Parent (0: none).

   ctx%windows(w)%parent = parent
   ctx%windows(w)%root = w
   ctx%windows(w)%root_popup_tree = w
   ctx%windows(w)%root_title_bar = w
   ctx%windows(w)%root_nav = w
   if (parent > 0_int32 .and. iand(flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. &
       iand(flags, ImGuiWindowFlags_Tooltip) == 0_int32) then ! a docked window is its own root (P24)
      if (.not. ctx%windows(w)%dock_is_active .and. &
          iand(ctx%windows(parent)%flags, ImGuiWindowFlags_DockNodeHost) == 0_int32) &
         ctx%windows(w)%root = ctx%windows(parent)%root
   endif
   if (parent > 0_int32 .and. iand(flags, ImGuiWindowFlags_Popup) /= 0_int32) &
      ctx%windows(w)%root_popup_tree = ctx%windows(parent)%root_popup_tree
   if (parent > 0_int32 .and. iand(flags, ImGuiWindowFlags_Modal) == 0_int32 .and. &
       iand(flags, ior(ior(ImGuiWindowFlags_ChildWindow, ImGuiWindowFlags_Popup), ImGuiWindowFlags_Tooltip)) /= 0_int32) &
      ctx%windows(w)%root_title_bar = ctx%windows(parent)%root_title_bar
   do while (iand(ctx%windows(ctx%windows(w)%root_nav)%child_flags, ImGuiChildFlags_NavFlattened) /= 0_int32)
      ctx%windows(w)%root_nav = ctx%windows(ctx%windows(w)%root_nav)%parent
   enddo
   endsubroutine ui_update_window_parent_and_root_links

   subroutine ui_start_mouse_moving_window(ctx, w)
   !< `StartMouseMovingWindow(window)`: focus it, activate its move ID, move it unless NoMove.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32)                  :: r   !< Its root (RootWindowDockTree).

   call ui_focus_window(ctx, w)
   call ui_set_active_id(ctx, ctx%windows(w)%move_id, w)
   if (ctx%config_nav_cursor_visible_auto) ctx%nav_cursor_visible = .false.
   r = root_dock_tree(ctx, w)
   ctx%active_id_click_offset(1) = ctx%io%mouse_clicked_pos(1, 0) - ctx%windows(r)%pos(1)
   ctx%active_id_click_offset(2) = ctx%io%mouse_clicked_pos(2, 0) - ctx%windows(r)%pos(2)
   ctx%active_id_no_clear_on_focus_loss = .true.
   ctx%active_id_using_all_keys = .true.
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoMove) /= 0_int32 .or. &
       iand(ctx%windows(r)%flags, ImGuiWindowFlags_NoMove) /= 0_int32) return
   ctx%moving_window = w
   endsubroutine ui_start_mouse_moving_window

   subroutine ui_stop_mouse_moving_window(ctx)
   !< `StopMouseMovingWindow()` (the active ID is kept).
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%moving_window = 0_int32
   endsubroutine ui_stop_mouse_moving_window

   pure function root_dock_tree(ctx, w) result(r)
   !< `RootWindowDockTree` without docking: the parent chain of child windows, up to a non-child.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   integer(int32)               :: r   !< Root.

   r = w
   do while (iand(ctx%windows(r)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. &
             iand(ctx%windows(r)%flags, ImGuiWindowFlags_Tooltip) == 0_int32 .and. ctx%windows(r)%parent > 0_int32)
      r = ctx%windows(r)%parent
   enddo
   endfunction root_dock_tree

   ! items

   subroutine ui_set_last_item_data(ctx, id, item_flags, status_flags, rect)
   !< `SetLastItemData(item_id, item_flags, status_flags, item_rect)`.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: id           !< Item ID.
   integer(int32),   intent(in)    :: item_flags   !< ImGuiItemFlags.
   integer(int32),   intent(in)    :: status_flags !< ImGuiItemStatusFlags.
   real(c_float),    intent(in)    :: rect(4)      !< Item rect.

   ctx%last_item_id = id
   ctx%last_item_flags = item_flags
   ctx%last_item_status = status_flags
   ctx%last_item_rect = rect
   ctx%last_item_nav_rect = rect
   endsubroutine ui_set_last_item_data

   subroutine ui_item_size(ctx, size_x, size_y, text_baseline_y)
   !< `ItemSize(size, text_baseline_y)`: advance the cursor past an item, extend the contents.
   type(ui_context), intent(inout)        :: ctx             !< Context.
   real(c_float),    intent(in)           :: size_x          !< Item width [pixels].
   real(c_float),    intent(in)           :: size_y          !< Item height [pixels].
   real(c_float),    intent(in), optional :: text_baseline_y !< Text baseline (default -1: none).
   real(c_float)                          :: baseline        !< Text baseline.
   real(c_float)                          :: offset          !< Offset to match the baseline.
   real(c_float)                          :: line_y1         !< Line top.
   real(c_float)                          :: line_height     !< Line height.
   integer(int32)                         :: w               !< Window.

   w = ctx%current_window
   associate(win => ctx%windows(w))
   if (win%skip_items) return
   baseline = -1.0_c_float
   if (present(text_baseline_y)) baseline = text_baseline_y
   offset = 0.0_c_float
   if (baseline >= 0.0_c_float) offset = im_max(0.0_c_float, win%curr_line_text_base_offset - baseline)
   if (win%is_same_line) then
      line_y1 = win%cursor_pos_prev_line(2)
   else
      line_y1 = win%cursor_pos(2)
   endif
   line_height = im_max(win%curr_line_size(2), win%cursor_pos(2) - line_y1 + size_y + offset)
   win%cursor_pos_prev_line(1) = win%cursor_pos(1) + size_x
   win%cursor_pos_prev_line(2) = line_y1
   win%cursor_pos(1) = im_trunc(win%pos(1) + win%indent + win%columns_offset)
   win%cursor_pos(2) = im_trunc(line_y1 + line_height + ctx%style%item_spacing(2))
   win%cursor_max_pos(1) = im_max(win%cursor_max_pos(1), win%cursor_pos_prev_line(1))
   win%cursor_max_pos(2) = im_max(win%cursor_max_pos(2), win%cursor_pos(2) - ctx%style%item_spacing(2))
   win%prev_line_size(2) = line_height
   win%curr_line_size(2) = 0.0_c_float
   win%prev_line_text_base_offset = im_max(win%curr_line_text_base_offset, baseline)
   win%curr_line_text_base_offset = 0.0_c_float
   win%is_same_line = .false.
   win%is_set_pos = .false.
   if (win%layout_type == UI_LAYOUT_HORIZONTAL) then ! SameLine()
      win%cursor_pos(1) = win%cursor_pos_prev_line(1) + ctx%style%item_spacing(1)
      win%cursor_pos(2) = win%cursor_pos_prev_line(2)
      win%curr_line_size = win%prev_line_size
      win%curr_line_text_base_offset = win%prev_line_text_base_offset
      win%is_same_line = .true.
   endif
   endassociate
   endsubroutine ui_item_size

   function ui_item_add(ctx, bb, id, extra_flags, nav_bb) result(visible)
   !< `ItemAdd(bb, id, nav_bb, extra_flags)`: declare an item's rect; false when clipped (not to be drawn).
   type(ui_context), intent(inout)        :: ctx         !< Context.
   real(c_float),    intent(in)           :: bb(4)       !< Item rect.
   integer(int32),   intent(in)           :: id          !< Item ID (0: none).
   integer(int32),   intent(in), optional :: extra_flags !< ImGuiItemFlags added.
   real(c_float),    intent(in), optional :: nav_bb(4)   !< Navigation rect (default `bb`).
   logical                                :: visible     !< Not clipped.
   integer(int32)                         :: w           !< Window.
   integer(int32)                         :: extra       !< Extra flags.
   logical                                :: is_visible  !< The rect overlaps the clip rect.

   w = ctx%current_window
   extra = 0_int32
   if (present(extra_flags)) extra = extra_flags
   ctx%last_item_id = id
   ctx%last_item_rect = bb
   ctx%last_item_nav_rect = bb
   if (present(nav_bb)) ctx%last_item_nav_rect = nav_bb
   ctx%last_item_flags = ior(ior(ctx%current_item_flags, ctx%next_item_flags_set), extra)
   ctx%last_item_status = 0_int32
   if (id /= 0_int32) then
      call ui_keep_alive_id(ctx, id)
      if (iand(ctx%last_item_flags, ImGuiItemFlags_NoNav) == 0_int32) then
         ctx%windows(w)%nav_layers_active_mask_next = ior(ctx%windows(w)%nav_layers_active_mask_next, &
                                                          ishft(1_int32, ctx%windows(w)%nav_layer_current))
         if (ctx%nav_id == id .or. ctx%nav_any_request) then
            if (ctx%nav_window > 0_int32) then
               if (ctx%windows(ctx%nav_window)%root_nav == ctx%windows(w)%root_nav) then
                  if (w == ctx%nav_window .or. iand(ior(ctx%windows(w)%child_flags, ctx%windows(ctx%nav_window)%child_flags), &
                                                    ImGuiChildFlags_NavFlattened) /= 0_int32) call nav_process_item(ctx)
               endif
            endif
         endif
      endif
      if (iand(ctx%next_item_has, UI_NID_HAS_SHORTCUT) /= 0_int32 .and. associated(ctx%item_shortcut_hook)) &
         call ctx%item_shortcut_hook(ctx, id) ! ItemHandleShortcut (P23)
   endif
   ctx%next_item_has = 0_int32
   ctx%next_item_flags_set = 0_int32
   if (ctx%test_engine_hook_items) then ! G3 H8
      if (id /= 0_int32) call ctx%item_add_hook(ctx, id, ctx%last_item_nav_rect, .true.)
   endif
   is_visible = rect_overlaps(bb, ctx%windows(w)%clip_rect)
   visible = .false.
   if (.not. is_visible) then
      if (id == 0_int32) return
      if (id /= ctx%active_id .and. id /= ctx%active_id_previous_frame .and. id /= ctx%nav_id .and. &
          id /= ctx%nav_activate_id) return
   endif
   if (id /= 0_int32 .and. ctx%deactivated_id == id) ctx%deactivated_elapse_frame = ctx%frame_count
   if (is_visible) ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_VISIBLE)
   if (ui_is_mouse_hovering_rect(ctx, bb(1), bb(2), bb(3), bb(4))) &
      ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HOVERED_RECT)
   visible = .true.
   endfunction ui_item_add

   subroutine nav_process_item(ctx)
   !< `NavProcessItem()`: the last item for the init request (the first item of a newly focused window), for the move
   !< request (scored for a direction, or counted for tabbing), and the focused ID's liveness, layer and rect.
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32)                  :: w         !< Window.
   integer(int32)                  :: id        !< Item ID.
   integer(int32)                  :: fl        !< Item flags.
   logical                         :: candidate !< A default-focus candidate.
   real(c_float)                   :: nav_bb(4) !< The item's navigation rect (clipped in x in a table's cell).
   real(c_float)                   :: r(4)      !< The window's inner rect.
   type(ui_nav_item)               :: res       !< A result scored.

   w = ctx%current_window
   id = ctx%last_item_id
   fl = ctx%last_item_flags
   nav_bb = ctx%last_item_nav_rect
   if (.not. ctx%windows(w)%nav_is_scroll_pushable_x) then
      nav_bb(1) = im_clamp(nav_bb(1), ctx%windows(w)%clip_rect(1), ctx%windows(w)%clip_rect(3))
      nav_bb(3) = im_clamp(nav_bb(3), ctx%windows(w)%clip_rect(1), ctx%windows(w)%clip_rect(3))
   endif
   if (ctx%nav_init_request .and. ctx%nav_layer == ctx%windows(w)%nav_layer_current .and. &
       iand(fl, ImGuiItemFlags_Disabled) == 0_int32) then
      candidate = iand(fl, ImGuiItemFlags_NoNavDefaultFocus) == 0_int32
      if (candidate .or. ctx%nav_init_result_id == 0_int32) call ui_nav_apply_item_to_init_result(ctx)
      if (candidate) then
         ctx%nav_init_request = .false.
         call ui_nav_update_any_request_flag(ctx)
      endif
   endif
   if (ctx%nav_move_scoring_items .and. iand(fl, ImGuiItemFlags_Disabled) == 0_int32) then
      if (iand(ctx%nav_move_flags, UI_NAV_MOVE_FOCUS_API) /= 0_int32 .or. &
          iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoNavInputs) == 0_int32) then
         if (iand(ctx%nav_move_flags, UI_NAV_MOVE_IS_TABBING) /= 0_int32) then
            call nav_process_item_for_tabbing_request(ctx, id, fl, ctx%nav_move_flags)
         elseif (ctx%nav_id /= id .or. iand(ctx%nav_move_flags, UI_NAV_MOVE_ALLOW_CURRENT_NAV_ID) /= 0_int32) then
            if (w == ctx%nav_window) then
               res = ctx%nav_move_result_local
               if (nav_score_item(ctx, res, nav_bb)) call nav_apply_item_to_result(ctx, res)
               ctx%nav_move_result_local = res
            else
               res = ctx%nav_move_result_other
               if (nav_score_item(ctx, res, nav_bb)) call nav_apply_item_to_result(ctx, res)
               ctx%nav_move_result_other = res
            endif
            if (iand(ctx%nav_move_flags, UI_NAV_MOVE_ALSO_SCORE_VISIBLE_SET) /= 0_int32) then ! PageUp/PageDown
               r = ctx%windows(w)%inner_rect
               if (rect_overlaps(r, nav_bb)) then
                  if (im_clamp(nav_bb(4), r(2), r(4)) - im_clamp(nav_bb(2), r(2), r(4)) >= &
                      (nav_bb(4) - nav_bb(2)) * 0.70_c_float) then
                     res = ctx%nav_move_result_local_visible
                     if (nav_score_item(ctx, res, nav_bb)) call nav_apply_item_to_result(ctx, res)
                     ctx%nav_move_result_local_visible = res
                  endif
               endif
            endif
         endif
      endif
   endif
   if (ctx%nav_id == id) then
      if (ctx%nav_window /= w) call ui_set_nav_window(ctx, w)
      ctx%nav_layer = ctx%windows(w)%nav_layer_current
      call ui_set_nav_focus_scope(ctx, ui_current_focus_scope(ctx)) ! P21
      ctx%nav_id_is_alive = .true.
      ctx%nav_id_item_flags = fl
      if (iand(fl, ImGuiItemFlags_HasSelectionUserData) /= 0_int32) &
         ctx%nav_last_valid_selection_user_data = ctx%next_item_selection_user_data
      ctx%windows(w)%nav_rect_rel(:, ctx%windows(w)%nav_layer_current) = ui_window_rect_abs_to_rel(ctx%windows(w), nav_bb)
   endif
   endsubroutine nav_process_item

   function nav_score_item(ctx, res, nav_bb) result(new_best)
   !< `NavScoreItem(result, nav_bb)`: the current item scored against the best candidate for the move's direction (from
   !< `NavScoringRect`: the distance between the boxes, then between the centres; the axial link inside a menu bar).
   type(ui_context),  intent(in)    :: ctx       !< Context.
   type(ui_nav_item), intent(inout) :: res       !< Best candidate so far.
   real(c_float),     intent(in)    :: nav_bb(4) !< The item's navigation rect.
   logical                          :: new_best  !< The item is the new best.
   integer(int32)                   :: w         !< Window.
   integer(int32)                   :: quadrant  !< The item's quadrant from the current one (`ImGuiDir`).
   integer(int32)                   :: dir       !< The move's direction.
   real(c_float)                    :: cand(4)   !< The candidate's rect.
   real(c_float)                    :: curr(4)   !< The scoring rect.
   real(c_float)                    :: dbx, dby, dist_box !< Distances between the boxes.
   real(c_float)                    :: dcx, dcy, dist_center !< Distances between the centres.
   real(c_float)                    :: dax, day, dist_axial  !< Axial distances.

   new_best = .false.
   w = ctx%current_window
   if (ctx%nav_layer /= ctx%windows(w)%nav_layer_current) return
   cand = nav_bb
   curr = ctx%nav_scoring_rect
   if (ctx%windows(w)%parent == ctx%nav_window .and. ctx%nav_window > 0_int32) then ! entering a flattened child
      if (.not. rect_overlaps(ctx%windows(w)%clip_rect, cand)) return
      call rect_clip_with_full(cand, ctx%windows(w)%clip_rect)
   endif
   dbx = dist_interval(cand(1), cand(3), curr(1), curr(3))
   dby = dist_interval(lerp(cand(2), cand(4), 0.2_c_float), lerp(cand(2), cand(4), 0.8_c_float), &
                       lerp(curr(2), curr(4), 0.2_c_float), lerp(curr(2), curr(4), 0.8_c_float))
   if (dby /= 0.0_c_float .and. dbx /= 0.0_c_float) then
      if (dbx > 0.0_c_float) then
         dbx = (dbx / 1000.0_c_float) + 1.0_c_float
      else
         dbx = (dbx / 1000.0_c_float) - 1.0_c_float
      endif
   endif
   dist_box = abs(dbx) + abs(dby)
   dcx = (cand(1) + cand(3)) - (curr(1) + curr(3))
   dcy = (cand(2) + cand(4)) - (curr(2) + curr(4))
   dist_center = abs(dcx) + abs(dcy)
   dax = 0.0_c_float
   day = 0.0_c_float
   dist_axial = 0.0_c_float
   if (dbx /= 0.0_c_float .or. dby /= 0.0_c_float) then
      dax = dbx
      day = dby
      dist_axial = dist_box
      quadrant = quadrant_from_delta(dbx, dby)
   elseif (dcx /= 0.0_c_float .or. dcy /= 0.0_c_float) then
      dax = dcx
      day = dcy
      dist_axial = dist_center
      quadrant = quadrant_from_delta(dcx, dcy)
   elseif (iand(int(ctx%last_item_id, int64), 4294967295_int64) < iand(int(ctx%nav_id, int64), 4294967295_int64)) then
      quadrant = ImGuiDir_Left ! the IDs compared unsigned
   else
      quadrant = ImGuiDir_Right
   endif
   dir = ctx%nav_move_dir
   if (quadrant == dir) then
      if (dist_box < res%dist_box) then
         res%dist_box = dist_box
         res%dist_center = dist_center
         new_best = .true.
         return
      endif
      if (dist_box == res%dist_box) then
         if (dist_center < res%dist_center) then
            res%dist_center = dist_center
            new_best = .true.
         elseif (dist_center == res%dist_center) then
            if (dir == ImGuiDir_Up .or. dir == ImGuiDir_Down) then
               if (dby < 0.0_c_float) new_best = .true.
            elseif (dbx < 0.0_c_float) then
               new_best = .true.
            endif
         endif
      endif
   endif
   if (res%dist_box == FLT_MAX .and. dist_axial < res%dist_axial) then ! the axial link, in a menu bar only
      if (ctx%nav_layer == UI_LAYER_MENU .and. iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_ChildMenu) == 0_int32) then
         if ((dir == ImGuiDir_Left .and. dax < 0.0_c_float) .or. (dir == ImGuiDir_Right .and. dax > 0.0_c_float) .or. &
             (dir == ImGuiDir_Up .and. day < 0.0_c_float) .or. (dir == ImGuiDir_Down .and. day > 0.0_c_float)) then
            res%dist_axial = dist_axial
            new_best = .true.
         endif
      endif
   endif
   contains
      pure function dist_interval(cand_min, cand_max, curr_min, curr_max) result(d)
      !< `NavScoreItemDistInterval`: the gap between two intervals (0 when they overlap).
      real(c_float), intent(in) :: cand_min, cand_max !< Candidate's interval.
      real(c_float), intent(in) :: curr_min, curr_max !< Current interval.
      real(c_float)             :: d                  !< Gap (signed).

      d = 0.0_c_float
      if (cand_max < curr_min) then
         d = cand_max - curr_min
      elseif (curr_max < cand_min) then
         d = cand_min - curr_max
      endif
      endfunction dist_interval

      pure function lerp(a, b, t) result(v)
      !< `ImLerp(a, b, t)`.
      real(c_float), intent(in) :: a, b, t !< Ends, ratio.
      real(c_float)             :: v       !< Value.

      v = a + (b - a) * t
      endfunction lerp

      pure function quadrant_from_delta(dx, dy) result(q)
      !< `ImGetDirQuadrantFromDelta(dx, dy)`.
      real(c_float), intent(in) :: dx, dy !< Delta.
      integer(int32)            :: q      !< Direction.

      if (abs(dx) > abs(dy)) then
         q = merge(ImGuiDir_Right, ImGuiDir_Left, dx > 0.0_c_float)
      else
         q = merge(ImGuiDir_Down, ImGuiDir_Up, dy > 0.0_c_float)
      endif
      endfunction quadrant_from_delta
   endfunction nav_score_item

   subroutine nav_apply_item_to_result(ctx, res)
   !< `NavApplyItemToResult(result)`: the last item as a result.
   type(ui_context),  intent(in)    :: ctx !< Context.
   type(ui_nav_item), intent(inout) :: res !< Result.

   res%window = ctx%current_window
   res%id = ctx%last_item_id
   res%focus_scope_id = ui_current_focus_scope(ctx)
   res%item_flags = ctx%last_item_flags
   res%rect_rel = ui_window_rect_abs_to_rel(ctx%windows(ctx%current_window), ctx%last_item_nav_rect)
   if (iand(res%item_flags, ImGuiItemFlags_HasSelectionUserData) /= 0_int32) &
      res%selection_user_data = ctx%next_item_selection_user_data
   endsubroutine nav_apply_item_to_result

   subroutine ui_nav_apply_item_to_init_result(ctx)
   !< `NavApplyItemToResult(&g.NavInitResult)`: the last item as the init request's result.
   type(ui_context), intent(inout) :: ctx !< Context.
   type(ui_nav_item)               :: res !< Result.

   call nav_apply_item_to_result(ctx, res)
   ctx%nav_init_result_id = res%id
   ctx%nav_init_result_rect = res%rect_rel
   ctx%nav_init_result_focus_scope_id = res%focus_scope_id ! P21
   ctx%nav_init_result_item_flags = res%item_flags
   if (res%selection_user_data /= UI_SEL_INVALID) ctx%nav_init_result_selection_user_data = res%selection_user_data
   endsubroutine ui_nav_apply_item_to_init_result

   subroutine nav_process_item_for_tabbing_request(ctx, id, item_flags, move_flags)
   !< `NavProcessItemForTabbingRequest(id, item_flags, move_flags)`: an item counted for a tabbing (or focus API)
   !< request: forward, the item after the focused one (the first when wrapping); backward, the last one before it.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: id         !< Item ID.
   integer(int32),   intent(in)    :: item_flags !< Its flags.
   integer(int32),   intent(in)    :: move_flags !< The request's flags.
   logical                         :: can_stop   !< The item can be tabbed to.
   logical                         :: elapsed    !< The forward counter elapsed on it.
   type(ui_nav_item)               :: res        !< A result.

   if (iand(move_flags, UI_NAV_MOVE_FOCUS_API) == 0_int32) then
      if (ctx%nav_layer /= ctx%windows(ctx%current_window)%nav_layer_current) return
      if (ctx%nav_focus_scope_id /= ui_current_focus_scope(ctx)) return
   endif
   if (iand(move_flags, UI_NAV_MOVE_FOCUS_API) /= 0_int32) then
      can_stop = .true.
   else
      can_stop = iand(item_flags, ImGuiItemFlags_NoTabStop) == 0_int32 .and. &
                 (ctx%config_nav_enabled .or. iand(item_flags, ImGuiItemFlags_Inputable) /= 0_int32)
   endif
   if (ctx%nav_tabbing_dir == 1_int32) then
      if (can_stop .and. ctx%nav_tabbing_result_first%id == 0_int32) then
         res = ctx%nav_tabbing_result_first
         call nav_apply_item_to_result(ctx, res)
         ctx%nav_tabbing_result_first = res
      endif
      elapsed = .false.
      if (can_stop .and. ctx%nav_tabbing_counter > 0_int32) then
         ctx%nav_tabbing_counter = ctx%nav_tabbing_counter - 1_int32
         elapsed = ctx%nav_tabbing_counter == 0_int32
      endif
      if (elapsed) then
         call ui_nav_move_request_resolve_with_last_item(ctx)
      elseif (ctx%nav_id == id) then
         ctx%nav_tabbing_counter = 1_int32
      endif
   elseif (ctx%nav_tabbing_dir == -1_int32) then
      if (ctx%nav_id == id) then
         if (ctx%nav_move_result_local%id /= 0_int32) then
            ctx%nav_move_scoring_items = .false.
            call ui_nav_update_any_request_flag(ctx)
         endif
      elseif (can_stop) then
         res = ctx%nav_move_result_local
         call nav_apply_item_to_result(ctx, res)
         ctx%nav_move_result_local = res
      endif
   elseif (ctx%nav_tabbing_dir == 0_int32) then
      if (can_stop .and. ctx%nav_id == id) call ui_nav_move_request_resolve_with_last_item(ctx)
      if (can_stop .and. ctx%nav_tabbing_result_first%id == 0_int32) then
         res = ctx%nav_tabbing_result_first
         call nav_apply_item_to_result(ctx, res)
         ctx%nav_tabbing_result_first = res
      endif
   endif
   endsubroutine nav_process_item_for_tabbing_request

   function ui_is_window_content_hoverable(ctx, w, flags) result(yes)
   !< `IsWindowContentHoverable(window, flags)`: not blocked by a focused popup or modal (none in P18).
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: w     !< Window.
   integer(int32),   intent(in)    :: flags !< ImGuiHoveredFlags.
   logical                         :: yes   !< Hoverable.
   integer(int32)                  :: fr    !< Focused root.
   logical                         :: inhibit !< Inhibited by a popup.

   yes = .true.
   if (ctx%nav_window == 0_int32) return
   fr = root_dock_tree(ctx, ctx%nav_window)
   if (.not. ctx%windows(fr)%was_active .or. fr == root_dock_tree(ctx, w)) return
   inhibit = .false.
   if (iand(ctx%windows(fr)%flags, ImGuiWindowFlags_Modal) /= 0_int32) then
      inhibit = .true.
   elseif (iand(ctx%windows(fr)%flags, ImGuiWindowFlags_Popup) /= 0_int32 .and. &
           iand(flags, ImGuiHoveredFlags_AllowWhenBlockedByPopup) == 0_int32) then
      inhibit = .true.
   endif
   if (inhibit) yes = ui_is_window_within_begin_stack_of(ctx, ctx%windows(w)%root, fr)
   endfunction ui_is_window_content_hoverable

   function ui_item_hoverable(ctx, bb, id, item_flags) result(hovered)
   !< `ItemHoverable(bb, id, item_flags)`: the item's hover test, setting the hovered ID.
   type(ui_context), intent(inout) :: ctx        !< Context.
   real(c_float),    intent(in)    :: bb(4)      !< Item rect.
   integer(int32),   intent(in)    :: id         !< Item ID.
   integer(int32),   intent(in)    :: item_flags !< ImGuiItemFlags.
   logical                         :: hovered    !< Hovered.
   integer(int32)                  :: w          !< Window.

   hovered = .false.
   w = ctx%current_window
   if (ctx%hovered_window /= w) return
   if (.not. ui_is_mouse_hovering_rect(ctx, bb(1), bb(2), bb(3), bb(4))) return
   if (ctx%hovered_id /= 0_int32 .and. ctx%hovered_id /= id .and. .not. ctx%hovered_id_allow_overlap) return
   if (ctx%active_id /= 0_int32 .and. ctx%active_id /= id .and. .not. ctx%active_id_allow_overlap) then
      if (.not. ctx%active_id_from_shortcut) return
   endif
   if (iand(item_flags, ImGuiItemFlags_NoWindowHoverableCheck) == 0_int32) then
      if (.not. ui_is_window_content_hoverable(ctx, w, 0_int32)) then
         ctx%hovered_id_is_disabled = .true.
         return
      endif
   endif
   if (id /= 0_int32) then
      if (ctx%drag_drop_active .and. ctx%dd_payload_source_id == id .and. &
          iand(ctx%drag_drop_source_flags, ImGuiDragDropFlags_SourceNoDisableHover) == 0_int32) return
      call ui_set_hovered_id(ctx, id)
      if (iand(item_flags, ImGuiItemFlags_AllowOverlap) /= 0_int32) then
         ctx%hovered_id_allow_overlap = .true.
         if (ctx%hovered_id_previous_frame /= id) return
      endif
      ! the item's shortcut displayed in a tooltip (only with the mouse): figure_ui_nav's, for an item with a shortcut
      if (id == ctx%last_item_id .and. associated(ctx%item_shortcut_tooltip_hook)) &
         call ctx%item_shortcut_tooltip_hook(ctx, id)
   endif
   if (iand(item_flags, ImGuiItemFlags_Disabled) /= 0_int32) then
      if (ctx%active_id == id .and. id /= 0_int32) call ui_clear_active_id(ctx)
      ctx%hovered_id_is_disabled = .true.
      return
   endif
   if (ctx%nav_highlight_item_under_nav .and. iand(item_flags, ImGuiItemFlags_NoNavDisableMouseHover) == 0_int32) return
   hovered = .true.
   endfunction ui_item_hoverable

   function ui_is_item_hovered(ctx, flags) result(hovered)
   !< `IsItemHovered(flags)`: the last item hovered (under the keyboard's cursor: focused), with the hover delays
   !< (`ForTooltip`: the style's `HoverFlagsForTooltipMouse` or `...Nav`; `DelayShort`, `DelayNormal`, `Stationary`,
   !< `NoSharedDelay`) timed by the frame (`ctx%hover_item_delay_*`, updated by `NewFrame`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   integer(int32),   intent(in), optional :: flags   !< ImGuiHoveredFlags.
   logical                                :: hovered !< Hovered.
   integer(int32)                         :: f       !< Flags.
   integer(int32)                         :: w       !< Window.
   integer(int32)                         :: id      !< Last item ID.
   integer(int32)                         :: delay_id !< The hover delay's ID.
   real(c_float)                          :: delay   !< Delay asked [s].
   logical                                :: cancel  !< Hover cancelled by an active item.

   f = 0_int32
   if (present(flags)) f = flags
   w = ctx%current_window
   hovered = .false.
   if (ctx%nav_highlight_item_under_nav .and. ctx%nav_cursor_visible .and. &
       iand(f, ImGuiHoveredFlags_NoNavOverride) == 0_int32) then
      if (.not. ui_is_item_focused(ctx)) return
      if (iand(ctx%last_item_flags, ImGuiItemFlags_Disabled) /= 0_int32 .and. &
          iand(f, ImGuiHoveredFlags_AllowWhenDisabled) == 0_int32) return
      if (iand(f, ImGuiHoveredFlags_ForTooltip) /= 0_int32) f = apply_hover_flags_for_tooltip(f, &
                                                                   ctx%style%hover_flags_for_tooltip_nav)
   else
      if (iand(ctx%last_item_status, UI_ISF_HOVERED_RECT) == 0_int32) return
      if (iand(f, ImGuiHoveredFlags_ForTooltip) /= 0_int32) f = apply_hover_flags_for_tooltip(f, &
                                                                   ctx%style%hover_flags_for_tooltip_mouse)
      if (ctx%hovered_window /= w .and. iand(ctx%last_item_status, UI_ISF_HOVERED_WINDOW) == 0_int32) then
         if (iand(f, ImGuiHoveredFlags_AllowWhenOverlappedByWindow) == 0_int32) return
      endif
      id = ctx%last_item_id
      if (iand(f, ImGuiHoveredFlags_AllowWhenBlockedByActiveItem) == 0_int32) then
         if (ctx%active_id /= 0_int32 .and. ctx%active_id /= id .and. .not. ctx%active_id_allow_overlap .and. &
             .not. ctx%active_id_from_shortcut) then
            cancel = .true.
            if (ctx%active_id == ctx%windows(w)%move_id .and. (id == 0_int32 .or. ctx%active_id_disabled_id == id)) &
               cancel = .false.
            if (cancel) return
         endif
      endif
      if (.not. ui_is_window_content_hoverable(ctx, w, f) .and. &
          iand(ctx%last_item_flags, ImGuiItemFlags_NoWindowHoverableCheck) == 0_int32) return
      if (iand(ctx%last_item_flags, ImGuiItemFlags_Disabled) /= 0_int32 .and. &
          iand(f, ImGuiHoveredFlags_AllowWhenDisabled) == 0_int32) return
      if (id == ctx%windows(w)%move_id .and. ctx%windows(w)%write_accessed) return
      if (iand(ctx%last_item_flags, ImGuiItemFlags_AllowOverlap) /= 0_int32 .and. id /= 0_int32) then
         if (iand(f, ImGuiHoveredFlags_AllowWhenOverlappedByItem) == 0_int32) then
            if (ctx%hovered_id_previous_frame /= ctx%last_item_id) return
         endif
      endif
   endif
   ! the hover delay
   delay = 0.0_c_float
   if (iand(f, ImGuiHoveredFlags_DelayNormal) /= 0_int32) then
      delay = ctx%style%hover_delay_normal
   elseif (iand(f, ImGuiHoveredFlags_DelayShort) /= 0_int32) then
      delay = ctx%style%hover_delay_short
   endif
   if (delay > 0.0_c_float .or. iand(f, ImGuiHoveredFlags_Stationary) /= 0_int32) then
      if (ctx%last_item_id /= 0_int32) then
         delay_id = ctx%last_item_id
      else
         delay_id = ui_window_get_id_from_pos(ctx%windows(w), ctx%last_item_rect(1:2))
      endif
      if (iand(f, ImGuiHoveredFlags_NoSharedDelay) /= 0_int32 .and. ctx%hover_item_delay_id_previous_frame /= delay_id) &
         ctx%hover_item_delay_timer = 0.0_c_float
      ctx%hover_item_delay_id = delay_id
      if (iand(f, ImGuiHoveredFlags_Stationary) /= 0_int32 .and. ctx%hover_item_unlocked_stationary_id /= delay_id) return
      if (ctx%hover_item_delay_timer < delay) return
   endif
   hovered = .true.
   endfunction ui_is_item_hovered

   pure function apply_hover_flags_for_tooltip(user_flags, shared_flags) result(f)
   !< `ApplyHoverFlagsForTooltip(user_flags, shared_flags)`: the user's delay flags override the shared ones.
   integer(int32), intent(in) :: user_flags   !< ImGuiHoveredFlags asked.
   integer(int32), intent(in) :: shared_flags !< The style's.
   integer(int32)             :: f            !< Flags.
   integer(int32)             :: delays       !< DelayNone | DelayShort | DelayNormal.
   integer(int32)             :: sh           !< Shared flags kept.

   delays = ior(ior(ImGuiHoveredFlags_DelayNone, ImGuiHoveredFlags_DelayShort), ImGuiHoveredFlags_DelayNormal)
   sh = shared_flags
   if (iand(user_flags, delays) /= 0_int32) sh = iand(sh, not(delays))
   f = ior(user_flags, sh)
   endfunction apply_hover_flags_for_tooltip

   pure function ui_window_get_id_from_pos(win, p_abs) result(id)
   !< `ImGuiWindow::GetIDFromPos(p_abs)`: the hash of a position relative to `cursor_start_pos` (its two floats' bytes)
   !< seeded by the ID stack's top.
   type(ui_window), intent(in) :: win      !< Window.
   real(c_float),   intent(in) :: p_abs(2) !< Position, absolute.
   integer(int32)              :: id       !< ID.
   real(c_float)               :: rel(2)   !< Position relative.
   integer(int8)               :: b(8)     !< Its bytes.

   rel = [p_abs(1) - win%cursor_start_pos(1), p_abs(2) - win%cursor_start_pos(2)]
   b = transfer(rel, b)
   id = ui_hash_bytes(b, ids_top(win%ids))
   endfunction ui_window_get_id_from_pos

   pure function ui_window_get_id_from_rect(win, r_abs) result(id)
   !< `ImGuiWindow::GetIDFromRectangle(r_abs)`: the hash of a rect relative to `cursor_start_pos` (its four floats'
   !< bytes) seeded by the ID stack's top.
   type(ui_window), intent(in) :: win      !< Window.
   real(c_float),   intent(in) :: r_abs(4) !< Rect, absolute.
   integer(int32)              :: id       !< ID.
   real(c_float)               :: rel(4)   !< Rect relative.
   integer(int8)               :: b(16)    !< Its bytes.

   rel = ui_window_rect_abs_to_rel(win, r_abs)
   b = transfer(rel, b)
   id = ui_hash_bytes(b, ids_top(win%ids))
   endfunction ui_window_get_id_from_rect

   function ui_is_window_hovered(ctx, flags) result(hovered)
   !< `IsWindowHovered(flags)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   integer(int32),   intent(in), optional :: flags   !< ImGuiHoveredFlags.
   logical                                :: hovered !< Hovered.
   integer(int32)                         :: f       !< Flags.
   integer(int32)                         :: ref     !< Hovered window.
   integer(int32)                         :: cur     !< Current window (or its root).
   logical                                :: popup_h !< Through popups.

   f = 0_int32
   if (present(flags)) f = flags
   hovered = .false.
   ref = ctx%hovered_window
   cur = ctx%current_window
   if (ref == 0_int32) return
   if (iand(f, ImGuiHoveredFlags_AnyWindow) == 0_int32) then
      popup_h = iand(f, ImGuiHoveredFlags_NoPopupHierarchy) == 0_int32
      if (iand(f, ImGuiHoveredFlags_RootWindow) /= 0_int32) cur = root_combined(ctx, cur, popup_h)
      if (iand(f, ImGuiHoveredFlags_ChildWindows) /= 0_int32) then
         if (.not. ui_is_window_child_of(ctx, ref, cur, popup_h)) return
      else
         if (ref /= cur) return
      endif
   endif
   if (.not. ui_is_window_content_hoverable(ctx, ref, f)) return
   if (iand(f, ImGuiHoveredFlags_AllowWhenBlockedByActiveItem) == 0_int32) then
      if (ctx%active_id /= 0_int32 .and. .not. ctx%active_id_allow_overlap .and. &
          ctx%active_id /= ctx%windows(ref)%move_id) return
   endif
   hovered = .true.
   endfunction ui_is_window_hovered

   pure function ui_is_window_focused(ctx, child_windows, root_window) result(focused)
   !< `IsWindowFocused(flags)`: ImGuiFocusedFlags_ChildWindows, _RootWindow as logicals.
   type(ui_context), intent(in)           :: ctx           !< Context.
   logical,          intent(in), optional :: child_windows !< ImGuiFocusedFlags_ChildWindows.
   logical,          intent(in), optional :: root_window   !< ImGuiFocusedFlags_RootWindow.
   logical                                :: focused       !< Focused.
   integer(int32)                         :: cur           !< Current window (or its root).

   focused = .false.
   if (ctx%nav_window == 0_int32) return
   cur = ctx%current_window
   if (present(root_window)) then
      if (root_window) cur = root_combined(ctx, cur, .true.)
   endif
   if (present(child_windows)) then
      if (child_windows) then
         focused = ui_is_window_child_of(ctx, ctx%nav_window, cur, .true.)
         return
      endif
   endif
   focused = ctx%nav_window == cur
   endfunction ui_is_window_focused

   function ui_button_behavior(ctx, bb, id, hovered, held, flags) result(pressed)
   !< `ButtonBehavior(bb, id, &hovered, &held, flags)`: the press/hold/release state machine of a button.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   real(c_float),    intent(in)           :: bb(4)     !< Button rect.
   integer(int32),   intent(in)           :: id        !< Button ID.
   logical,          intent(out)          :: hovered   !< Hovered.
   logical,          intent(out)          :: held      !< Held.
   integer(int32),   intent(in), optional :: flags     !< ImGuiButtonFlags.
   logical                                :: pressed   !< Pressed this frame.
   integer(int32)                         :: f         !< Button flags.
   integer(int32)                         :: item_flags !< Item flags.
   integer(int32)                         :: w         !< Window.
   integer(int32)                         :: backup_hovered !< Hovered window kept.
   logical                                :: flatten   !< Hover through child windows.
   integer(int32)                         :: owner     !< Owner tested.
   integer(int32)                         :: b         !< Button counter.
   integer(int32)                         :: clicked_b !< Button clicked.
   integer(int32)                         :: released_b !< Button released.
   integer(int32)                         :: mb        !< Active button.
   logical                                :: mods_ok   !< Modifiers allowed.
   logical                                :: rep_once  !< Repeated at least once.
   logical                                :: release_in !< Released inside.
   logical                                :: release_anywhere !< Released anywhere.
   logical                                :: dbl_release !< Release of a double click.
   logical                                :: avail     !< Button available or owned.
   logical                                :: by_code   !< Activated by the code (`NavActivateId`).
   logical                                :: by_inputs !< Activated by the keys (pressed, or repeating).
   real(c_float)                          :: t1        !< The activation keys' longest down duration [s].

   f = 0_int32
   if (present(flags)) f = flags
   w = ui_write_window(ctx)
   pressed = .false.
   held = .false.
   if (ctx%last_item_id == id) then
      item_flags = ctx%last_item_flags
   else
      item_flags = ctx%current_item_flags
   endif
   if (iand(f, ImGuiButtonFlags_AllowOverlap) /= 0_int32) item_flags = ior(item_flags, ImGuiItemFlags_AllowOverlap)
   if (iand(item_flags, ImGuiItemFlags_NoFocus) /= 0_int32) f = ior(f, ior(ImGuiButtonFlags_NoFocus, ImGuiButtonFlags_NoNavFocus))
   if (iand(f, ImGuiButtonFlags_MouseButtonMask_) == 0_int32) f = ior(f, ImGuiButtonFlags_MouseButtonLeft)
   if (iand(f, ImGuiButtonFlags_PressedOnMask_) == 0_int32) then
      if (iand(item_flags, ImGuiItemFlags_ButtonRepeat) /= 0_int32) then
         f = ior(f, ImGuiButtonFlags_PressedOnClick)
      else
         f = ior(f, ImGuiButtonFlags_PressedOnDefault_)
      endif
   endif
   if (ctx%test_engine_hook_items) then ! G3 H8: the registration of an item that did not call ItemAdd
      if (ctx%last_item_id /= id) call ctx%item_add_hook(ctx, id, bb, .false.)
   endif
   backup_hovered = ctx%hovered_window
   flatten = .false.
   if (iand(f, ImGuiButtonFlags_FlattenChildren) /= 0_int32 .and. ctx%hovered_window > 0_int32) &
      flatten = root_dock_tree(ctx, ctx%hovered_window) == root_dock_tree(ctx, w)
   if (flatten) ctx%hovered_window = w
   hovered = ui_item_hoverable(ctx, bb, id, item_flags)
   ! drag and drop: an openable pressed by holding a payload over it, a target accepted drawn as hovered
   if (ctx%drag_drop_active) then
      if (iand(f, ImGuiButtonFlags_PressedOnDragDropHold) /= 0_int32 .and. &
          iand(ctx%drag_drop_source_flags, ImGuiDragDropFlags_SourceNoHoldToOpenOthers) == 0_int32) then
         if (ui_is_item_hovered(ctx, ImGuiHoveredFlags_AllowWhenBlockedByActiveItem)) then
            hovered = .true.
            call ui_set_hovered_id(ctx, id)
            if (ctx%hovered_id_timer - ctx%io%delta_time <= DRAGDROP_HOLD_TO_OPEN_TIMER .and. &
                ctx%hovered_id_timer >= DRAGDROP_HOLD_TO_OPEN_TIMER) then
               pressed = .true.
               ctx%drag_drop_hold_just_pressed_id = id
               call ui_focus_window(ctx, w)
            endif
         endif
      endif
      if (ctx%drag_drop_accept_id_prev == id .and. &
          iand(ctx%drag_drop_accept_flags_prev, ImGuiDragDropFlags_AcceptDrawAsHovered) /= 0_int32) hovered = .true.
   endif
   if (flatten) ctx%hovered_window = backup_hovered
   owner = id
   if (iand(f, ImGuiButtonFlags_NoTestKeyOwner) /= 0_int32) owner = UI_OWNER_ANY
   if (hovered) then
      clicked_b = -1_int32
      released_b = -1_int32
      do b = 0_int32, 2_int32
         if (iand(f, ishft(ImGuiButtonFlags_MouseButtonLeft, b)) /= 0_int32) then
            if (clicked_b == -1_int32) then
               if (ui_is_mouse_clicked(ctx, b, owner=owner)) clicked_b = b
            endif
            if (released_b == -1_int32) then
               if (ui_is_mouse_released(ctx, b, owner)) released_b = b
            endif
         endif
      enddo
      mods_ok = iand(f, ImGuiButtonFlags_NoKeyModsAllowed) == 0_int32 .or. &
                (.not. ctx%io%key_ctrl .and. .not. ctx%io%key_shift .and. .not. ctx%io%key_alt)
      if (mods_ok) then
         if (clicked_b /= -1_int32 .and. ctx%active_id /= id) then
            if (iand(f, ImGuiButtonFlags_NoSetKeyOwner) == 0_int32) call ui_set_key_owner(ctx, clicked_b + 1_int32, id)
            if (iand(f, ior(ImGuiButtonFlags_PressedOnClickRelease, ImGuiButtonFlags_PressedOnClickReleaseAnywhere)) &
                /= 0_int32) then
               call ui_set_active_id(ctx, id, w)
               ctx%active_id_mouse_button = clicked_b
               call focus_after_press(ctx, f, id, w)
            endif
            if (iand(f, ImGuiButtonFlags_PressedOnClick) /= 0_int32 .or. &
                (iand(f, ImGuiButtonFlags_PressedOnDoubleClick) /= 0_int32 .and. &
                 ctx%io%mouse_clicked_count(clicked_b) == 2_int32)) then
               pressed = .true.
               if (iand(f, ImGuiButtonFlags_NoHoldingActiveId) /= 0_int32) then
                  call ui_clear_active_id(ctx)
               else
                  call ui_set_active_id(ctx, id, w)
               endif
               ctx%active_id_mouse_button = clicked_b
               call focus_after_press(ctx, f, id, w)
            endif
            if (iand(f, ImGuiButtonFlags_PressedOnRelease) /= 0_int32) then
               if (iand(f, ImGuiButtonFlags_NoHoldingActiveId) == 0_int32) call ui_set_active_id(ctx, id, w)
               ctx%active_id_mouse_button = clicked_b
            endif
         endif
         if (iand(f, ImGuiButtonFlags_PressedOnRelease) /= 0_int32 .and. released_b /= -1_int32) then
            rep_once = iand(item_flags, ImGuiItemFlags_ButtonRepeat) /= 0_int32 .and. &
                       ctx%io%mouse_down_duration_prev(released_b) >= ctx%io%key_repeat_delay
            if (.not. rep_once) pressed = .true.
            if (iand(f, ImGuiButtonFlags_NoNavFocus) == 0_int32) call ui_set_focus_id(ctx, id, w)
            call ui_clear_active_id(ctx)
         endif
         if (ctx%active_id == id .and. iand(item_flags, ImGuiItemFlags_ButtonRepeat) /= 0_int32) then
            mb = ctx%active_id_mouse_button
            if (ctx%io%mouse_down_duration(mb) > 0.0_c_float) then
               if (ui_is_mouse_clicked(ctx, mb, repeat=.true., owner=owner)) pressed = .true.
            endif
         endif
      endif
      if (pressed .and. ctx%config_nav_cursor_visible_auto) ctx%nav_cursor_visible = .false.
   endif
   ! keyboard navigation (P23): the focused item shown hovered, its activation pressing it (held while the key is)
   if (iand(item_flags, ImGuiItemFlags_Disabled) == 0_int32) then
      if (ctx%nav_id == id .and. ctx%nav_cursor_visible .and. ctx%nav_highlight_item_under_nav .and. &
          iand(f, ImGuiButtonFlags_NoHoveredOnFocus) == 0_int32) hovered = .true.
      if (ctx%nav_activate_down_id == id) then
         by_code = ctx%nav_activate_id == id
         by_inputs = ctx%nav_activate_pressed_id == id
         if (.not. by_inputs .and. iand(item_flags, ImGuiItemFlags_ButtonRepeat) /= 0_int32) then
            t1 = im_max(ctx%io%key_down_duration(io_key_index(int(ImGuiKey_Space, int32))), &
                        ctx%io%key_down_duration(io_key_index(int(ImGuiKey_Enter, int32))))
            t1 = im_max(t1, -1.0_c_float) ! ImGuiKey_NavGamepadActivate: no gamepad
            by_inputs = ui_calc_typematic_repeat_amount(t1 - ctx%io%delta_time, t1, ctx%io%key_repeat_delay, &
                                                        ctx%io%key_repeat_rate) > 0_int32
         endif
         if (by_code .or. by_inputs) then
            pressed = .true.
            call ui_set_active_id(ctx, id, w)
            ctx%active_id_source = ctx%nav_input_source
            if (iand(f, ImGuiButtonFlags_NoNavFocus) == 0_int32 .and. &
                iand(ctx%nav_activate_flags, UI_ACTIVATE_FROM_SHORTCUT) == 0_int32) call ui_set_focus_id(ctx, id, w)
            if (iand(ctx%nav_activate_flags, UI_ACTIVATE_FROM_SHORTCUT) /= 0_int32) ctx%active_id_from_shortcut = .true.
         endif
      endif
   endif
   if (ctx%active_id == id) then
      if (ctx%active_id_source == UI_SOURCE_MOUSE) then
         if (ctx%active_id_is_just_activated) then
            ctx%active_id_click_offset(1) = ctx%io%mouse_pos(1) - bb(1)
            ctx%active_id_click_offset(2) = ctx%io%mouse_pos(2) - bb(2)
         endif
         mb = ctx%active_id_mouse_button
         if (mb == -1_int32) then
            call ui_clear_active_id(ctx)
         elseif (ui_is_mouse_down(ctx, mb, owner)) then
            held = .true.
         else
            release_in = hovered .and. iand(f, ImGuiButtonFlags_PressedOnClickRelease) /= 0_int32
            release_anywhere = iand(f, ImGuiButtonFlags_PressedOnClickReleaseAnywhere) /= 0_int32
            if ((release_in .or. release_anywhere) .and. .not. ctx%drag_drop_active) then
               dbl_release = iand(f, ImGuiButtonFlags_PressedOnDoubleClick) /= 0_int32 .and. &
                             ctx%io%mouse_released(mb) .and. ctx%io%mouse_clicked_last_count(mb) == 2_int32
               rep_once = iand(item_flags, ImGuiItemFlags_ButtonRepeat) /= 0_int32 .and. &
                          ctx%io%mouse_down_duration_prev(mb) >= ctx%io%key_repeat_delay
               avail = ui_test_key_owner(ctx, mb + 1_int32, owner)
               if (.not. dbl_release .and. .not. rep_once .and. avail) pressed = .true.
            endif
            call ui_clear_active_id(ctx)
         endif
         if (iand(f, ImGuiButtonFlags_NoNavFocus) == 0_int32 .and. ctx%config_nav_cursor_visible_auto) &
            ctx%nav_cursor_visible = .false.
      elseif (ctx%active_id_source == UI_INPUT_SOURCE_KEYBOARD .or. ctx%active_id_source == UI_INPUT_SOURCE_GAMEPAD) then
         if (ctx%nav_activate_down_id == id) then ! held until the activation key is released (P23)
            held = .true.
         else
            call ui_clear_active_id(ctx)
         endif
      endif
      if (pressed) ctx%active_id_has_been_pressed_before = .true.
   endif
   if (ctx%nav_highlight_activated_id == id .and. iand(item_flags, ImGuiItemFlags_Disabled) == 0_int32) hovered = .true.
   endfunction ui_button_behavior

   subroutine focus_after_press(ctx, f, id, w)
   !< `ButtonBehavior`'s focus on press: the focused ID and the window, or the window alone.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: f   !< Button flags.
   integer(int32),   intent(in)    :: id  !< Button ID.
   integer(int32),   intent(in)    :: w   !< Window.

   if (iand(f, ImGuiButtonFlags_NoNavFocus) == 0_int32) then
      call ui_set_focus_id(ctx, id, w)
      call ui_focus_window(ctx, w)
   elseif (iand(f, ImGuiButtonFlags_NoFocus) == 0_int32) then
      call ui_focus_window(ctx, w, UI_FOCUS_RESTORE_CHILD)
   endif
   endsubroutine focus_after_press

   pure function ui_is_clipped_ex(ctx, bb, id) result(clipped)
   !< `IsClippedEx(bb, id)`.
   type(ui_context), intent(in) :: ctx     !< Context.
   real(c_float),    intent(in) :: bb(4)   !< Rect.
   integer(int32),   intent(in) :: id      !< Item ID.
   logical                      :: clipped !< Clipped.

   clipped = .false.
   if (rect_overlaps(bb, ctx%windows(ctx%current_window)%clip_rect)) return
   if (id == 0_int32 .or. (id /= ctx%active_id .and. id /= ctx%active_id_previous_frame .and. id /= ctx%nav_id .and. &
                           id /= ctx%nav_activate_id)) clipped = .true.
   endfunction ui_is_clipped_ex

   pure function ui_is_item_active(ctx) result(active)
   !< `IsItemActive()`.
   type(ui_context), intent(in) :: ctx    !< Context.
   logical                      :: active !< The last item is active.

   active = ctx%active_id /= 0_int32 .and. ctx%active_id == ctx%last_item_id
   endfunction ui_is_item_active

   pure function ui_get_item_rect_min(ctx) result(p)
   !< `GetItemRectMin()`.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Last item's top-left.

   p = ctx%last_item_rect(1:2)
   endfunction ui_get_item_rect_min

   pure function ui_get_item_rect_max(ctx) result(p)
   !< `GetItemRectMax()`.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Last item's bottom-right.

   p = ctx%last_item_rect(3:4)
   endfunction ui_get_item_rect_max

   pure function ui_get_item_id(ctx) result(id)
   !< `GetItemID()`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: id  !< Last item's ID.

   id = ctx%last_item_id
   endfunction ui_get_item_id

   ! item flags, disabled blocks and the last item's queries (P19)

   subroutine push_item_flags(ctx, item_flags)
   !< The item flags pushed on the stack (grown by doubling) and made current.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: item_flags !< ImGuiItemFlags.
   integer(int32), allocatable     :: grown(:)   !< The stack grown (only when full).

   if (.not. allocated(ctx%item_flags_stack)) allocate(ctx%item_flags_stack(16))
   if (ctx%n_item_flags >= size(ctx%item_flags_stack, kind=int32)) then
      allocate(grown(2_int32 * size(ctx%item_flags_stack, kind=int32)))
      grown(1:ctx%n_item_flags) = ctx%item_flags_stack(1:ctx%n_item_flags)
      call move_alloc(grown, ctx%item_flags_stack)
   endif
   ctx%current_item_flags = item_flags
   ctx%n_item_flags = ctx%n_item_flags + 1_int32
   ctx%item_flags_stack(ctx%n_item_flags) = item_flags
   endsubroutine push_item_flags

   subroutine ui_push_item_flag(ctx, option, enabled)
   !< `PushItemFlag(option, enabled)`: an item flag set or cleared for the items until `PopItemFlag`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: option  !< ImGuiItemFlags.
   logical,          intent(in)    :: enabled !< Set (true) or cleared.

   if (enabled) then
      call push_item_flags(ctx, ior(ctx%current_item_flags, option))
   else
      call push_item_flags(ctx, iand(ctx%current_item_flags, not(option)))
   endif
   endsubroutine ui_push_item_flag

   subroutine ui_pop_item_flag(ctx)
   !< `PopItemFlag()` (never below the frame's base entry).
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%n_item_flags <= 1_int32) return
   ctx%n_item_flags = ctx%n_item_flags - 1_int32
   ctx%current_item_flags = ctx%item_flags_stack(ctx%n_item_flags)
   endsubroutine ui_pop_item_flag

   subroutine ui_begin_disabled(ctx, disabled)
   !< `BeginDisabled(disabled)`: the items disabled until `EndDisabled` (`ImGuiItemFlags_Disabled`), drawn with the
   !< style's alpha times `DisabledAlpha` (once, however deep the disabled blocks nest).
   type(ui_context), intent(inout)        :: ctx      !< Context.
   logical,          intent(in), optional :: disabled !< Disabled (default true).
   logical                                :: dis      !< Disabled.
   logical                                :: was      !< Already disabled.

   dis = .true.
   if (present(disabled)) dis = disabled
   was = iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32
   if (.not. was .and. dis) then
      ctx%disabled_alpha_backup = ctx%style%alpha
      ctx%style%alpha = ctx%style%alpha * ctx%style%disabled_alpha
   endif
   if (was .or. dis) then
      call push_item_flags(ctx, ior(ctx%current_item_flags, ImGuiItemFlags_Disabled))
   else
      call push_item_flags(ctx, (ctx%current_item_flags)) ! a copy: it sets the current flags
   endif
   ctx%disabled_stack_size = ctx%disabled_stack_size + 1_int32
   endsubroutine ui_begin_disabled

   subroutine ui_end_disabled(ctx)
   !< `EndDisabled()`: the item flags before the matching `BeginDisabled`, the style's alpha restored when the
   !< outermost disabled block ends.
   type(ui_context), intent(inout) :: ctx !< Context.
   logical                         :: was !< Disabled before.

   if (ctx%disabled_stack_size <= 0_int32) return
   ctx%disabled_stack_size = ctx%disabled_stack_size - 1_int32
   was = iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32
   if (ctx%n_item_flags > 1_int32) ctx%n_item_flags = ctx%n_item_flags - 1_int32
   ctx%current_item_flags = ctx%item_flags_stack(ctx%n_item_flags)
   if (was .and. iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) == 0_int32) &
      ctx%style%alpha = ctx%disabled_alpha_backup
   endsubroutine ui_end_disabled

   function ui_is_item_clicked(ctx, button) result(clicked)
   !< `IsItemClicked(button)`: `IsMouseClicked(button) && IsItemHovered()`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   integer(int32),   intent(in), optional :: button  !< Mouse button (default 0, the left one).
   logical                                :: clicked !< Clicked on the last item.
   integer(int32)                         :: b       !< Button.

   b = 0_int32
   if (present(button)) b = button
   clicked = ui_is_mouse_clicked(ctx, b)
   if (clicked) clicked = ui_is_item_hovered(ctx)
   endfunction ui_is_item_clicked

   pure function ui_is_item_toggled_open(ctx) result(toggled)
   !< `IsItemToggledOpen()`: the last item (a tree node) toggled its open state this frame.
   type(ui_context), intent(in) :: ctx     !< Context.
   logical                      :: toggled !< Toggled.

   toggled = iand(ctx%last_item_status, UI_ISF_TOGGLED_OPEN) /= 0_int32
   endfunction ui_is_item_toggled_open

   pure function ui_is_item_toggled_selection(ctx) result(toggled)
   !< `IsItemToggledSelection()`: the last item toggled its selection (multi-selection; P21).
   type(ui_context), intent(in) :: ctx     !< Context.
   logical                      :: toggled !< Toggled.

   toggled = iand(ctx%last_item_status, UI_ISF_TOGGLED_SELECTION) /= 0_int32
   endfunction ui_is_item_toggled_selection

   pure function ui_is_mouse_double_clicked(ctx, button) result(clicked)
   !< `IsMouseDoubleClicked(button)`: the button's second click of a double click, this frame.
   type(ui_context), intent(in) :: ctx     !< Context.
   integer(int32),   intent(in) :: button  !< Mouse button.
   logical                      :: clicked !< Double-clicked.

   clicked = ctx%io%mouse_clicked_count(button) == 2_int32
   if (clicked) clicked = ui_test_key_owner(ctx, button + 1_int32, UI_OWNER_ANY)
   endfunction ui_is_mouse_double_clicked

   pure function ui_is_any_item_hovered(ctx) result(hovered)
   !< `IsAnyItemHovered()`: an item hovered this frame or the previous one.
   type(ui_context), intent(in) :: ctx     !< Context.
   logical                      :: hovered !< Hovered.

   hovered = ctx%hovered_id /= 0_int32 .or. ctx%hovered_id_previous_frame /= 0_int32
   endfunction ui_is_any_item_hovered

   pure function ui_is_any_item_active(ctx) result(active)
   !< `IsAnyItemActive()`.
   type(ui_context), intent(in) :: ctx    !< Context.
   logical                      :: active !< An item is active.

   active = ctx%active_id /= 0_int32
   endfunction ui_is_any_item_active

   pure function ui_get_content_region_avail(ctx) result(avail)
   !< `GetContentRegionAvail()`: from the cursor to the content region's corner (in a table: the work rect's, the
   !< cell's; no legacy columns).
   type(ui_context), intent(in) :: ctx      !< Context.
   real(c_float)                :: avail(2) !< Available width and height [pixels].

   associate(win => ctx%windows(ctx%current_window))
   if (win%current_table > 0_int32) then
      avail(1) = win%work_rect(3) - win%cursor_pos(1)
      avail(2) = win%work_rect(4) - win%cursor_pos(2)
   else
      avail(1) = win%content_region_rect(3) - win%cursor_pos(1)
      avail(2) = win%content_region_rect(4) - win%cursor_pos(2)
   endif
   endassociate
   endfunction ui_get_content_region_avail

   pure function ui_current_table(ctx) result(t)
   !< `g.CurrentTable`: the table the current window is in (its `DC.CurrentTableIdx`, as `SetCurrentWindow` sets
   !< it), 0: none.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: t   !< Table (handle).

   t = 0_int32
   if (ctx%current_window > 0_int32) t = ctx%windows(ctx%current_window)%current_table
   endfunction ui_current_table

   pure function ui_calc_item_size(ctx, size_x, size_y, default_w, default_h) result(s)
   !< `CalcItemSize(size, default_w, default_h)`: 0 the default, < 0 the available space plus it (at least 4).
   type(ui_context), intent(in) :: ctx       !< Context.
   real(c_float),    intent(in) :: size_x    !< Width asked.
   real(c_float),    intent(in) :: size_y    !< Height asked.
   real(c_float),    intent(in) :: default_w !< Default width.
   real(c_float),    intent(in) :: default_h !< Default height.
   real(c_float)                :: s(2)      !< Size.
   real(c_float)                :: avail(2)  !< Available space.

   avail = 0.0_c_float
   if (size_x < 0.0_c_float .or. size_y < 0.0_c_float) avail = ui_get_content_region_avail(ctx)
   s(1) = size_x
   if (size_x == 0.0_c_float) then
      s(1) = default_w
   elseif (size_x < 0.0_c_float) then
      s(1) = im_max(4.0_c_float, avail(1) + size_x)
   endif
   s(2) = size_y
   if (size_y == 0.0_c_float) then
      s(2) = default_h
   elseif (size_y < 0.0_c_float) then
      s(2) = im_max(4.0_c_float, avail(2) + size_y)
   endif
   endfunction ui_calc_item_size

   pure function ui_find_rendered_text_end(text) result(n)
   !< `FindRenderedTextEnd(text)`: the length of the text shown, up to its first `##`.
   character(len=*), intent(in) :: text !< Label.
   integer(int32)               :: n    !< Characters shown.
   integer(int32)               :: k    !< Character.

   n = len(text, kind=int32)
   do k = 1_int32, n - 1_int32 ! index(text, '##') - 1, without the library's call
      if (text(k:k) == '#') then
         if (text(k + 1_int32:k + 1_int32) == '#') then
            n = k - 1_int32
            return
         endif
      endif
   enddo
   endfunction ui_find_rendered_text_end

   recursive function ui_calc_text_size(ctx, text, hide_after_double_hash, wrap_width) result(text_size)
   !< `CalcTextSize(text, NULL, hide_text_after_double_hash, wrap_width)`: the current font's (figure_ui_font's
   !< `text_size`, the width rounded up as `ImCeilFast`), or `ctx%calc_text_size` without a font; an empty text is 0
   !< wide and a line high, as Dear ImGui's. Recursive: a `ctx%calc_text_size` may measure with another context's font
   !< (figure_test_ui_settings measures with its measuring context), which calls this again.
   type(ui_context), intent(inout)        :: ctx                    !< Context (the atlas loads glyphs).
   character(len=*), intent(in)           :: text                   !< Text.
   logical,          intent(in), optional :: hide_after_double_hash !< Cut at `##` (default false).
   real(c_float),    intent(in), optional :: wrap_width             !< Wrap width (default -1: none).
   real(c_float)                          :: text_size(2)           !< Size [pixels].
   integer(int32)                         :: n                      !< Characters measured.
   integer(int32)                         :: i                      !< Truncated width.
   real(c_float)                          :: ww                     !< Wrap width.

   n = len(text, kind=int32)
   if (present(hide_after_double_hash)) then
      if (hide_after_double_hash) n = ui_find_rendered_text_end(text)
   endif
   ww = -1.0_c_float
   if (present(wrap_width)) ww = wrap_width
   if (n == 0_int32) then
      text_size = [0.0_c_float, ctx%font_size]
      return
   endif
   if (ctx%font > 0_int32) then
      text_size = text_size_font(ctx%atlas, ctx%font, ctx%font_size, FLT_MAX, ww, text(1:n))
      call ui_atlas_sync(ctx) ! glyphs loaded may have replaced the atlas' texture
      i = int(text_size(1), int32) ! ImCeilFast
      if (text_size(1) > real(i, c_float)) i = i + 1_int32
      text_size(1) = real(i, c_float)
      return
   endif
   if (.not. associated(ctx%calc_text_size)) then
      text_size = [0.0_c_float, ctx%font_size]
      return
   endif
   text_size = ctx%calc_text_size(text(1:n), ww)
   endfunction ui_calc_text_size

   ! item status (P19)

   subroutine ui_mark_item_edited(ctx, id)
   !< `MarkItemEdited(id)`: the last item's value edited this frame (`IsItemEdited`, `IsItemDeactivatedAfterEdit`).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Item ID.

   ctx%last_item_status = ior(ctx%last_item_status, 2048_int32) ! ImGuiItemStatusFlags_EditedInternal
   if (iand(ctx%last_item_flags, ImGuiItemFlags_NoMarkEdited) /= 0_int32) return
   ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_EDITED)
   if (ctx%active_id == id .or. ctx%active_id == 0_int32) then
      ctx%any_id_edited_this_frame = .true.
      ctx%active_id_has_been_edited_this_frame = .true.
      ctx%active_id_has_been_edited_before = .true.
   endif
   if (ctx%deactivated_id == id) ctx%deactivated_edited_before = .true.
   endsubroutine ui_mark_item_edited

   pure function ui_is_item_activated(ctx) result(yes)
   !< `IsItemActivated()`: the last item became active this frame.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Activated.

   yes = ctx%active_id /= 0_int32 .and. ctx%active_id == ctx%last_item_id .and. &
         ctx%active_id_previous_frame /= ctx%last_item_id
   endfunction ui_is_item_activated

   pure function ui_is_item_deactivated(ctx) result(yes)
   !< `IsItemDeactivated()`: the last item stopped being active this frame.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Deactivated.

   if (iand(ctx%last_item_status, UI_ISF_HAS_DEACTIVATED) /= 0_int32) then
      yes = iand(ctx%last_item_status, UI_ISF_DEACTIVATED) /= 0_int32
      return
   endif
   yes = ctx%deactivated_id == ctx%last_item_id .and. ctx%last_item_id /= 0_int32 .and. &
         ctx%deactivated_elapse_frame >= ctx%frame_count
   endfunction ui_is_item_deactivated

   pure function ui_is_item_deactivated_after_edit(ctx) result(yes)
   !< `IsItemDeactivatedAfterEdit()`: deactivated, its value edited while active.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Deactivated after an edit.

   yes = ui_is_item_deactivated(ctx)
   if (yes) yes = ctx%deactivated_edited_before
   endfunction ui_is_item_deactivated_after_edit

   pure function ui_is_item_edited(ctx) result(yes)
   !< `IsItemEdited()`: the last item's value edited this frame.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Edited.

   yes = iand(ctx%last_item_status, UI_ISF_EDITED) /= 0_int32
   endfunction ui_is_item_edited

   pure function ui_is_item_focused(ctx) result(yes)
   !< `IsItemFocused()`: the last item is the focused one (not a collapsed window's title bar).
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Focused.

   yes = .false.
   if (ctx%nav_id /= ctx%last_item_id .or. ctx%nav_id == 0_int32) return
   if (ctx%current_window > 0_int32) then
      if (ctx%last_item_id == ctx%windows(ctx%current_window)%id .and. &
          ctx%windows(ctx%current_window)%write_accessed) return
   endif
   yes = .true.
   endfunction ui_is_item_focused

   pure function ui_is_item_visible(ctx) result(yes)
   !< `IsItemVisible()`: the last item not clipped.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Visible.

   yes = iand(ctx%last_item_status, UI_ISF_VISIBLE) /= 0_int32
   endfunction ui_is_item_visible

   ! popups: the stacks and closing them (P19, P22; opening and beginning them is figure_ui_popup's)

   pure function ui_window_rect_abs_to_rel(win, r) result(rel)
   !< `WindowRectAbsToRel(window, r)`: a rect relative to the window's `cursor_start_pos`.
   type(ui_window), intent(in) :: win    !< Window.
   real(c_float),   intent(in) :: r(4)   !< Rect, absolute.
   real(c_float)               :: rel(4) !< Rect, relative.

   rel = [r(1) - win%cursor_start_pos(1), r(2) - win%cursor_start_pos(2), r(3) - win%cursor_start_pos(1), &
          r(4) - win%cursor_start_pos(2)]
   endfunction ui_window_rect_abs_to_rel

   pure function ui_is_popup_open_id(ctx, id, popup_flags) result(is_open)
   !< `IsPopupOpen(id, popup_flags)`: the popup open at the current level of the begin stack (`AnyPopupLevel`: at any
   !< level; `AnyPopupId`: any popup, `id` 0).
   type(ui_context), intent(in)           :: ctx         !< Context.
   integer(int32),   intent(in)           :: id          !< Popup ID.
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags` (`AnyPopupId`, `AnyPopupLevel`).
   logical                                :: is_open     !< Open.
   integer(int32)                         :: f           !< Flags.
   integer(int32)                         :: i           !< Counter.

   f = 0_int32
   if (present(popup_flags)) f = popup_flags
   if (iand(f, ImGuiPopupFlags_AnyPopupId) /= 0_int32) then
      if (iand(f, ImGuiPopupFlags_AnyPopupLevel) /= 0_int32) then
         is_open = ctx%n_open_popups > 0_int32
      else
         is_open = ctx%n_open_popups > ctx%n_begin_popups
      endif
   elseif (iand(f, ImGuiPopupFlags_AnyPopupLevel) /= 0_int32) then
      is_open = .false.
      do i = 1_int32, ctx%n_open_popups
         if (ctx%open_popups(i)%popup_id == id) then
            is_open = .true.
            return
         endif
      enddo
   else
      is_open = .false.
      if (ctx%n_open_popups > ctx%n_begin_popups) is_open = ctx%open_popups(ctx%n_begin_popups + 1_int32)%popup_id == id
   endif
   endfunction ui_is_popup_open_id

   pure function ui_get_top_most_popup_modal(ctx) result(w)
   !< `GetTopMostPopupModal()`: the top-most modal of the open popups (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: w   !< Modal window.
   integer(int32)               :: n   !< Counter.

   do n = ctx%n_open_popups, 1_int32, -1_int32
      w = ctx%open_popups(n)%window
      if (w > 0_int32) then
         if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_Modal) /= 0_int32) return
      endif
   enddo
   w = 0_int32
   endfunction ui_get_top_most_popup_modal

   pure function ui_get_top_most_and_visible_popup_modal(ctx) result(w)
   !< `GetTopMostAndVisiblePopupModal()`: the top-most modal of the open popups active and visible (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: w   !< Modal window.
   integer(int32)               :: n   !< Level.

   do n = ctx%n_open_popups, 1_int32, -1_int32
      w = ctx%open_popups(n)%window
      if (w <= 0_int32) cycle
      if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_Modal) /= 0_int32 .and. ctx%windows(w)%active .and. &
          .not. ctx%windows(w)%hidden) return
   enddo
   w = 0_int32
   endfunction ui_get_top_most_and_visible_popup_modal

   pure function ui_find_blocking_modal(ctx, win) result(modal)
   !< `FindBlockingModal(window)`: the first open modal (active, or active last frame) the window is not within the
   !< begin stack of, the one it must stay below (0: none; `win` 0: any open modal).
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: win   !< Window (0: none).
   integer(int32)               :: modal !< Blocking modal.
   integer(int32)               :: n     !< Level.
   integer(int32)               :: pw    !< Popup's window.

   modal = 0_int32
   do n = 1_int32, ctx%n_open_popups
      pw = ctx%open_popups(n)%window
      if (pw <= 0_int32) cycle
      if (iand(ctx%windows(pw)%flags, ImGuiWindowFlags_Modal) == 0_int32) cycle
      if (.not. ctx%windows(pw)%active .and. .not. ctx%windows(pw)%was_active) cycle
      if (win == 0_int32) then
         modal = pw
         return
      endif
      if (ui_is_window_within_begin_stack_of(ctx, win, pw)) cycle
      modal = pw
      return
   enddo
   endfunction ui_find_blocking_modal

   subroutine ui_bring_window_to_display_behind(ctx, w, behind)
   !< `BringWindowToDisplayBehind(window, behind_window)`: a root window moved right below another root in the display
   !< order.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: w      !< Window.
   integer(int32),   intent(in)    :: behind !< Window to go behind.
   integer(int32)                  :: pw, pb !< Their display indexes.
   integer(int32)                  :: wr     !< Root of the window.
   integer(int32)                  :: k      !< Counter.

   wr = ctx%windows(w)%root
   pw = ui_find_window_display_index(ctx, wr)
   pb = ui_find_window_display_index(ctx, ctx%windows(behind)%root)
   if (pw == 0_int32 .or. pb == 0_int32) return
   if (pw < pb) then
      do k = pw, pb - 2_int32
         ctx%order(k) = ctx%order(k + 1_int32)
      enddo
      ctx%order(pb - 1_int32) = wr
   else
      do k = pw, pb + 1_int32, -1_int32
         ctx%order(k) = ctx%order(k - 1_int32)
      enddo
      ctx%order(pb) = wr
   endif
   endsubroutine ui_bring_window_to_display_behind

   subroutine ui_clear_drag_drop(ctx)
   !< `ClearDragDrop()`: the drag and drop ended, its payload cleared.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%drag_drop_active = .false.
   ctx%dd_payload_source_id = 0_int32
   ctx%dd_payload_source_parent_id = 0_int32
   ctx%dd_payload_data_frame_count = -1_int32
   ctx%dd_payload_data_type = ''
   ctx%dd_payload_data_size = 0_int32
   ctx%dd_payload_preview = .false.
   ctx%dd_payload_delivery = .false.
   ctx%drag_drop_accept_flags_curr = 0_int32
   ctx%drag_drop_accept_id_curr = 0_int32
   ctx%drag_drop_accept_id_prev = 0_int32
   ctx%drag_drop_accept_id_curr_rect_surface = FLT_MAX
   ctx%drag_drop_accept_frame_count = -1_int32
   if (allocated(ctx%dd_payload_data)) ctx%dd_payload_data = 0_int8
   endsubroutine ui_clear_drag_drop

   recursive subroutine ui_close_popups_over_window(ctx, ref_window, restore_focus)
   !< `ClosePopupsOverWindow(ref_window, restore_focus_to_window_under_popup)`: close the popups above the highest one
   !< `ref_window` is within the begin stack of (0: all of them).
   type(ui_context), intent(inout) :: ctx           !< Context.
   integer(int32),   intent(in)    :: ref_window    !< Reference window (0: none).
   logical,          intent(in)    :: restore_focus !< Focus the window under the closed popups.
   integer(int32)                  :: keep          !< Popups kept.
   integer(int32)                  :: n             !< Counter.
   integer(int32)                  :: pw            !< Popup window.
   logical                         :: descendant    !< The reference window is within a popup's begin stack.

   if (ctx%n_open_popups == 0_int32) return
   keep = 0_int32
   if (ref_window > 0_int32) then
      do while (keep < ctx%n_open_popups)
         if (ctx%open_popups(keep + 1_int32)%window == 0_int32) then
            keep = keep + 1_int32
            cycle
         endif
         descendant = .false.
         do n = keep + 1_int32, ctx%n_open_popups
            pw = ctx%open_popups(n)%window
            if (pw == 0_int32) cycle
            if (ui_is_window_within_begin_stack_of(ctx, ref_window, pw)) then
               descendant = .true.
               exit
            endif
         enddo
         if (.not. descendant) exit
         keep = keep + 1_int32
      enddo
   endif
   if (keep < ctx%n_open_popups) call ui_close_popup_to_level(ctx, keep, restore_focus)
   endsubroutine ui_close_popups_over_window

   recursive subroutine ui_close_popup_to_level(ctx, remaining, restore_focus)
   !< `ClosePopupToLevel(remaining, restore_focus_to_window_under_popup)`: keep the first `remaining` popups open; the
   !< focus back to the window focused when the first closed one opened (a child menu: its parent).
   type(ui_context), intent(inout) :: ctx           !< Context.
   integer(int32),   intent(in)    :: remaining     !< Popups kept open.
   logical,          intent(in)    :: restore_focus !< Restore the focus.
   integer(int32)                  :: pw            !< Window of the first popup closed.
   integer(int32)                  :: fw            !< Window to focus.

   if (remaining < 0_int32 .or. remaining >= ctx%n_open_popups) return
   pw = ctx%open_popups(remaining + 1_int32)%window
   fw = ctx%open_popups(remaining + 1_int32)%restore_nav_window
   ctx%n_open_popups = remaining
   if (.not. restore_focus .or. pw == 0_int32) return
   if (iand(ctx%windows(pw)%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32) fw = ctx%windows(pw)%parent
   if (fw > 0_int32) then
      if (.not. ctx%windows(fw)%was_active) then
         call ui_focus_top_most_window_under_one(ctx, pw, 0_int32, UI_FOCUS_RESTORE_CHILD)
         return
      endif
   endif
   if (ctx%nav_layer == UI_LAYER_MAIN) then
      call ui_focus_window(ctx, fw, UI_FOCUS_RESTORE_CHILD)
   else
      call ui_focus_window(ctx, fw, 0_int32)
   endif
   endsubroutine ui_close_popup_to_level

   subroutine ui_close_current_popup(ctx)
   !< `CloseCurrentPopup()`: close the popup begun into (a child menu closes its parent popups but a menu bar's).
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32)                  :: idx       !< Level closed (0-based).
   integer(int32)                  :: pw        !< Popup window.
   integer(int32)                  :: ppw       !< Its parent popup's window.
   logical                         :: close_parent !< Close the parent popup too.

   idx = ctx%n_begin_popups - 1_int32
   if (idx < 0_int32 .or. idx >= ctx%n_open_popups) return
   if (ctx%begin_popups(idx + 1_int32)%popup_id /= ctx%open_popups(idx + 1_int32)%popup_id) return
   do while (idx > 0_int32)
      pw = ctx%open_popups(idx + 1_int32)%window
      ppw = ctx%open_popups(idx)%window
      close_parent = .false.
      if (pw > 0_int32 .and. ppw > 0_int32) then
         if (iand(ctx%windows(pw)%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32 .and. &
             iand(ctx%windows(ppw)%flags, ImGuiWindowFlags_MenuBar) == 0_int32) close_parent = .true.
      endif
      if (.not. close_parent) exit
      idx = idx - 1_int32
   enddo
   call ui_close_popup_to_level(ctx, idx, .true.)
   if (ctx%nav_window > 0_int32) ctx%windows(ctx%nav_window)%nav_hide_highlight_one_frame = .true. ! P23
   endsubroutine ui_close_current_popup

   subroutine ui_push_popup_data(stack, n, pd)
   !< Push a popup's data on a popup stack (grown by doubling, never shrunk).
   type(ui_popup_data), allocatable, intent(inout) :: stack(:) !< Stack.
   integer(int32),                   intent(inout) :: n        !< Its depth.
   type(ui_popup_data),              intent(in)    :: pd       !< Popup's data.
   type(ui_popup_data), allocatable                :: grown(:) !< Stack grown.

   if (.not. allocated(stack)) allocate(stack(8))
   if (n >= size(stack, kind=int32)) then
      allocate(grown(2_int32 * size(stack, kind=int32)))
      grown(1:n) = stack(1:n)
      call move_alloc(grown, stack)
   endif
   n = n + 1_int32
   stack(n) = pd
   endsubroutine ui_push_popup_data

   ! the atlas' texture (P17)

   subroutine ui_atlas_sync(ctx)
   !< After glyphs were loaded (text measured or drawn): if the atlas replaced its texture (grown or repacked), what
   !< Dear ImGui does at once in the atlas: the lists moved to the new texture (`ui_atlas_retarget`), the texture
   !< coordinates of the white pixel, the lines and the corners refreshed in the shared data and in every list's copy
   !< (`ImFontAtlasUpdateDrawListsSharedData`). The vertices already written keep the old texture's coordinates: their
   !< commands keep the old texture, which the atlas keeps to the next frame.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.

   if (ctx%font <= 0_int32) return
   if (ctx%atlas%tex_version == ctx%atlas_version) return
   ctx%atlas_version = ctx%atlas%tex_version
   call ui_atlas_retarget(ctx, ctx%atlas%tex_cur)
   ctx%draw_shared%uv_white = ctx%atlas%uv_white
   ctx%draw_shared%uv_lines = ctx%atlas%uv_lines
   ctx%draw_shared%n_lines = UI_TEX_LINES
   if (iand(ctx%atlas%flags, ATLAS_NO_BAKED_LINES) /= 0_int32) ctx%draw_shared%n_lines = 0_int32
   ctx%draw_shared%uv_corners = ctx%atlas%uv_corners
   do w = 1_int32, ctx%n_windows
      call sync_list(ctx%windows(w)%draw_list, ctx%draw_shared)
   enddo
   call sync_list(ctx%bg_list, ctx%draw_shared)
   call sync_list(ctx%fg_list, ctx%draw_shared)
   endsubroutine ui_atlas_sync

   subroutine ui_atlas_retarget(ctx, slot, lw, idx_at, restart)
   !< `ImFontAtlasUpdateDrawListsTextures(old, new)`: the atlas' texture `slot` made the one the lists draw text with
   !< (`ctx%atlas_ref`, from the old one); within the frame every list whose current texture is the old one moved to it
   !< (`_SetTexture`: its open command, if it has indices, closed and a new one opened) and the old one replaced in the
   !< lists' texture stacks. The list of window `lw` has indices written past `idx_at` not counted yet (a text being
   !< drawn, figure_ui_render's `add_text`): its new command starts at `idx_at`; with `restart` (`RenderText`'s retry
   !< after the texture changed under it: the command the change opened dropped, a new one added) it is opened anyway.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   integer(int32),   intent(in)           :: slot    !< The atlas' texture (`tex_cur` or one it was).
   integer(int32),   intent(in), optional :: lw      !< The window whose list has a text being drawn.
   integer(int32),   intent(in), optional :: idx_at  !< Its index count before the text.
   logical,          intent(in), optional :: restart !< `RenderText`'s retry.
   type(c_ptr)                            :: old, new !< Textures.
   integer(int32)                         :: w, iw   !< Window, the one drawing.
   logical                                :: rs      !< Retry.

   new = ctx%atlas%tex_ref(slot)
   old = ctx%atlas_ref
   ctx%atlas_ref = new
   if (.not. c_associated(old)) return
   if (c_associated(old, new)) return
   if (.not. ctx%within_frame_scope) return
   iw = 0_int32
   if (present(lw)) iw = lw
   rs = .false.
   if (present(restart)) rs = restart
   do w = 1_int32, ctx%n_windows
      if (w == iw) then
         call retarget_list(ctx%windows(w)%draw_list, old, new, rs, idx_at)
      else
         call retarget_list(ctx%windows(w)%draw_list, old, new, .false.)
      endif
   enddo
   call retarget_list(ctx%bg_list, old, new, .false.)
   call retarget_list(ctx%fg_list, old, new, .false.)
   endsubroutine ui_atlas_retarget

   subroutine retarget_list(l, old, new, restart, idx_at)
   !< A list's texture moved from old to new (`ImFontAtlasUpdateDrawListsTextures`' loop body; see `ui_atlas_retarget`).
   type(ui_draw_list), intent(inout)        :: l        !< List.
   type(c_ptr),        intent(in)           :: old, new !< Textures.
   logical,            intent(in)           :: restart  !< `RenderText`'s retry.
   integer(int32),     intent(in), optional :: idx_at   !< A new command's index offset.
   integer(int32)                           :: k        !< Stacked texture.

   if (.not. allocated(l%ch)) return
   if (l%ch(l%cur)%cmd%n > 0_int32 .and. l%hdr_tex_id == 0_c_long_long) then
      if (c_associated(l%hdr_tex_data, old)) then
         if (restart) then
            l%hdr_tex_data = new
            if (l%ntex > 0_int32) l%tex_stack_data(l%ntex) = new
            call ui_dl_add_draw_cmd(l, idx_at)
         else
            call ui_dl_set_texture(l, new, 0_c_long_long, idx_at)
         endif
      endif
   endif
   do k = 1_int32, l%ntex
      if (l%tex_stack_id(k) /= 0_c_long_long) cycle
      if (c_associated(l%tex_stack_data(k), old)) l%tex_stack_data(k) = new
   enddo
   endsubroutine retarget_list

   subroutine sync_list(l, sh)
   !< A list's copy of the shared texture coordinates refreshed.
   type(ui_draw_list),   intent(inout) :: l  !< List.
   type(ui_draw_shared), intent(in)    :: sh !< Shared data.
   integer(int32)                      :: n  !< Lines' textures.

   l%sh%uv_white = sh%uv_white
   l%sh%uv_lines = sh%uv_lines
   l%sh%n_lines = sh%n_lines
   l%sh%uv_corners = sh%uv_corners
   l%dl%uv_white = sh%uv_white
   n = min(sh%n_lines, size(l%dl%uv_lines, 2, kind=int32))
   l%dl%n_lines = n
   if (n > 0_int32) l%dl%uv_lines(:, 1:n) = sh%uv_lines(:, 1:n)
   endsubroutine sync_list
endmodule figure_ui_context
