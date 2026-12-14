!< figure_ui_dock, the core's docking: K2's tiling tree, the dock spaces, the dock builder, the drops and the splitters.
module figure_ui_dock
!< figure_ui_dock, the core's docking: K2's tiling tree, the dock spaces, the dock builder, the drops and the splitters.
!<
!< szaghi/figure#15 P24 (K2), Implementation B of the core, over figure_ui_context, figure_ui_window and the types of
!< figure_ui_dock_data. Dear ImGui 1.93's docking (imgui.cpp, section DOCKING) with its arithmetic in `real(c_float)` in
!< the same order, for what K2 keeps: a tiling tree rooted at a dock space.
!<
!< - The dock spaces: `ui_dock_space` (`DockSpace`: a child window hosting the tree, `.../DockSpace_XXXXXXXX`, drawn on
!<   two channels: the nodes' backgrounds behind the rest) and `ui_dock_space_over_viewport` (`DockSpaceOverViewport`:
!<   a window over the main viewport's work area, `WindowOverViewport_11111111`, hosting one); FIGURE's glue
!<   `ui_fig_dock_space`, `ui_fig_dock_layout_begin` (`fig_dock_space`, `fig_dock_layout_begin` of
!<   `native/figure_native.cpp`).
!< - The dock builder: `ui_dock_builder_add_node`, `_remove_node`, `_remove_node_child_nodes`,
!<   `_remove_node_docked_windows`, `_set_node_pos`, `_set_node_size`, `_split_node` (`DockBuilderSplitNode`: new nodes
!<   take the smallest free IDs from 1, as Dear ImGui's `DockContextGenNodeID`), `_dock_window` (a window not created
!<   yet: its settings entry), `_finish`, `_get_node`.
!< - The nodes' update (`DockNodeUpdate`, run by the dock space every frame): the windows that stopped being submitted
!<   taken out, the visibility, the central node, the positions and sizes down the tree (`DockNodeTreeUpdatePosSize`:
!<   Dear ImGui's size policies, the central node taking what is left), the splitters between two nodes
!<   (`DockNodeTreeUpdateSplitter` over figure_ui_widgets_figure's `SplitterBehavior`: the nodes touching the splitter
!<   limit it, the nodes beyond them keep their size), the empty central node's background, a pass-through dock
!<   space's background around its empty central node and its hit-test hole (the windows behind are hovered there).
!< - The windows docked: `ui_set_next_window_dock_id` (`SetNextWindowDockID`), figure_ui_window's `Begin` calling
!<   `BeginDocked` through `ctx%dock_hook` (`ui_dock_enable` sets it): the window becomes a child of its node's host
!<   window, at the node's position and size, its title bar replaced by the node's tab bar (its height kept so that the
!<   window's layout is the same docked or not), its background drawn into the host's background channel; a window
!<   whose tab is not the node's selected one is hidden.
!< - The drops (`BeginDockableDragDropSource`, `BeginDockableDragDropTarget`, `DockNodePreviewDockSetup`,
!<   `DockNodePreviewDockRender`): a window moved by its title bar is a drag and drop source of type `_IMWINDOW` (its
!<   handle as the payload); a dock space is a target: over a node, the drop rectangles (centre: into its tabs; sides:
!<   a split) are drawn on the foreground list, the area to be taken previewed, and the release queues the dock
!<   (`DockContextQueueDock`), done by the next `NewFrame` (`DockContextProcessDock`: `DockNodeTreeSplit`, the window
!<   added to the node). A window undocked (`DockContextProcessUndockWindow`: a tab dragged out of its tab bar) becomes
!<   an ordinary floating window, no longer a child, its size kept within 90% of the work area.
!<
!< K2, by design not Dear ImGui's: no floating dock nodes. A window dropped onto another floating window stays floating
!< (Dear ImGui would make a floating node with both as tabs); a node is never undocked whole (`DockContextProcessUndock-
!< Node`: its windows are undocked one by one); a window whose dock ID names no node floats (Dear ImGui would make a
!< floating node for it); the window classes (`SetNextWindowClass`) and multi-viewports are not modelled. The saved
!< layout is FIGURE's own INI (K8, figure_ui_settings' `[dock.XXXXXXXX]` sections: `ui_dock_settings_*` here), not Dear
!< ImGui's `[Docking]` text.
!<
!< The tab bar of a node with tabs (`DockNodeUpdateTabBar`'s full path: the title bar, the window menu button, the tabs,
!< the close button) is drawn by figure_ui_tabbar (P24's tab bars); the nodes' tab bars' data (their tabs, the selected
!< tab) are kept here (`TabBarAddTab`, `TabBarRemoveTab`), in the context's tab bars (`ctx%tab_bars`), so that the order
!< and the selection follow Dear ImGui's. A node with `NoTabBar` or a hidden tab bar shows its first window.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use figure_cimgui_enums, only : ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoResize,   &
                                ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoBringToFrontOnFocus, &
                                ImGuiWindowFlags_NoNavFocus, ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoMouseInputs, &
                                ImGuiWindowFlags_ChildWindow, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoScrollbar,&
                                ImGuiWindowFlags_NoScrollWithMouse, ImGuiWindowFlags_ChildMenu,                             &
                                ImGuiChildFlags_AlwaysUseWindowPadding,                                                     &
                                ImGuiCond_Always, ImGuiCond_Once, ImGuiCond_FirstUseEver, ImGuiCond_Appearing,              &
                                ImGuiDir_None, ImGuiDir_Left, ImGuiDir_Right, ImGuiDir_Up, ImGuiDir_Down,                   &
                                ImGuiStyleVar_WindowRounding, ImGuiStyleVar_WindowBorderSize, ImGuiStyleVar_WindowPadding,  &
                                ImGuiStyleVar_ChildBorderSize, ImGuiCol_Separator, ImGuiCol_SeparatorActive,                &
                                ImGuiCol_SeparatorHovered, ImGuiCol_Border, ImGuiCol_ResizeGripActive,                      &
                                ImGuiCol_ResizeGripHovered, ImGuiCol_WindowBg, ImGuiCol_DockingEmptyBg,                     &
                                ImGuiCol_DockingPreview, ImGuiCol_NavWindowingHighlight, ImGuiCol_Text, ImGuiCol_TabHovered, &
                                ImGuiCol_Tab, ImGuiCol_TabSelected, ImGuiCol_TabSelectedOverline, ImGuiCol_TabDimmed,       &
                                ImGuiCol_TabDimmedSelected, ImGuiCol_TabDimmedSelectedOverline, ImGuiCol_UnsavedMarker,     &
                                ImDrawFlags_RoundTopLeft, ImDrawFlags_RoundTopRight, ImDrawFlags_RoundBottomLeft,          &
                                ImDrawFlags_RoundBottomRight, ImDrawFlags_RoundNone, ImGuiItemFlags_NoNav,                  &
                                ImGuiDragDropFlags_SourceNoPreviewTooltip, ImGuiDragDropFlags_SourceNoHoldToOpenOthers,     &
                                ImGuiDragDropFlags_PayloadAutoExpire, ImGuiDragDropFlags_PayloadNoCrossContext,             &
                                ImGuiDragDropFlags_PayloadNoCrossProcess, ImGuiDragDropFlags_AcceptBeforeDelivery,          &
                                ImGuiDragDropFlags_AcceptNoDrawDefaultRect
use figure_ui_context
use figure_ui_dock_data
use figure_ui_tabbar_data, only : ui_tab_bar, ui_tab_item, UI_TAB_ITEM_UNSORTED, UI_TAB_ITEM_NO_CLOSE_BUTTON, &
                                  UI_TAB_BAR_DOCK_NODE, UI_TAB_BAR_IS_FOCUSED, UI_TAB_BAR_SAVE_SETTINGS, UI_TAB_ITEM_FLAGS_BUTTON
use figure_ui_tabbar, only : ui_tab_bar_new, ui_tab_bar_remove, ui_tab_bar_add_tab, ui_tab_bar_remove_tab, &
                             ui_tab_bar_find_tab_by_id, ui_begin_tab_bar_ex, ui_end_tab_bar, ui_tab_item_ex, &
                             ui_tab_bar_close_tab
use figure_ui_widgets_basic, only : ui_close_button
use figure_ui_popup, only : ui_is_popup_open, ui_open_popup, ui_begin_popup, ui_end_popup
use figure_ui_menu, only : ui_menu_item
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_layout, only : ui_same_line
use figure_ui_widgets, only : ui_text
use figure_ui_tabbar, only : ui_tab_bar_queue_focus

use figure_ui_drawlist, only : ui_dl_add_triangle_filled
use figure_ui_idstack, only : ids_push_override
use figure_ui_render, only : ui_render_nav_cursor, UI_NAV_CURSOR_COMPACT, ui_sync_atlas
use figure_ui_font, only : text_add
use figure_ui_tabbar, only : ui_tab_item_calc_size
use figure_ui_drawlist, only : ui_dl_push_clip_rect, ui_dl_pop_clip_rect, ui_dl_prim_done, ui_dl_path_line_to, &
                               ui_dl_path_arc_to_fast, ui_dl_path_stroke
use figure_cimgui_enums, only : ImDrawFlags_RoundTop, ImDrawFlags_StrokeCenterBiased
use figure_cimgui_enums, only : ImGuiCol_TitleBg, ImGuiCol_TitleBgActive, ImGuiCol_TitleBgCollapsed, ImGuiCol_Button, &
                                ImGuiCol_ButtonHovered, ImGuiCol_ButtonActive, ImGuiTabBarFlags_Reorderable,          &
                                ImGuiTabBarFlags_AutoSelectNewTabs, ImGuiTabBarFlags_FittingPolicyMixed,              &
                                ImGuiTabBarFlags_DrawSelectedOverline, ImGuiTabBarFlags_NoCloseWithMiddleMouseButton, &
                                ImGuiTabItemFlags_UnsavedDocument, ImGuiTabItemFlags_NoCloseWithMiddleMouseButton,    &
                                ImGuiWindowFlags_UnsavedDocument, ImGuiButtonFlags_AllowOverlap,                      &
                                ImGuiHoveredFlags_ForTooltip, ImGuiHoveredFlags_DelayNormal, ImGuiItemFlags_Disabled
use figure_ui_drawlist, only : ui_dl_add_rect_filled, ui_dl_add_rect, ui_dl_add_line_h, ui_dl_add_line_v, &
                               ui_dl_channels_set_current
use figure_ui_dragdrop, only : ui_begin_drag_drop_source, ui_set_drag_drop_payload, ui_end_drag_drop_source, &
                               ui_begin_drag_drop_target_custom, ui_accept_drag_drop_payload, ui_end_drag_drop_target
use figure_ui_hash, only : ui_hash_str
use figure_ui_idstack, only : ids_get_str
use figure_ui_render, only : ui_color_u32, ui_color_convert_u32, ui_calc_rounding_flags_for_rect_in_rect, &
                             ui_foreground_draw_list
use figure_ui_stack, only : ui_push_style_var, ui_pop_style_var, ui_push_style_color, ui_pop_style_color
use figure_ui_widgets_figure, only : ui_splitter_behavior
use figure_ui_window, only : ui_begin, ui_end, ui_set_next_window_pos, ui_set_next_window_size, ui_set_window_pos, &
                             ui_set_window_size, ui_find_window_settings, ui_create_window_settings,               &
                             ui_render_window_outer_borders, ui_set_tooltip

implicit none
private
public :: ui_dock_enable, ui_set_next_window_dock_id, ui_dock_space, ui_dock_space_over_viewport
public :: ui_dock_builder_dock_window, ui_dock_builder_get_node, ui_dock_builder_set_node_pos, ui_dock_builder_set_node_size
public :: ui_dock_builder_add_node, ui_dock_builder_remove_node, ui_dock_builder_remove_node_child_nodes
public :: ui_dock_builder_remove_node_docked_windows, ui_dock_builder_split_node, ui_dock_builder_finish
public :: ui_get_window_dock_id, ui_is_window_docked, ui_dock_calc_drop_pos
public :: ui_fig_dock_space, ui_fig_dock_layout_begin
public :: ui_dock_settings_count, ui_dock_settings_get, ui_dock_settings_clear, ui_dock_settings_add, ui_dock_settings_apply
public :: UI_DOCK_VIEWPORT_ID

integer(int32), parameter :: UI_DOCK_VIEWPORT_ID = 286331153_int32 !< IMGUI_VIEWPORT_DEFAULT_ID (0x11111111).
integer(int32), parameter :: CH_BG = 0_int32                       !< DOCKING_HOST_DRAW_CHANNEL_BG.
integer(int32), parameter :: CH_FG = 1_int32                       !< DOCKING_HOST_DRAW_CHANNEL_FG.
real(c_float),  parameter :: RESIZE_FEEDBACK_TIMER = 0.04_c_float  !< WINDOWS_RESIZE_FROM_EDGES_FEEDBACK_TIMER [s].
character(len=*), parameter :: PAYLOAD_WINDOW = '_IMWINDOW'        !< IMGUI_PAYLOAD_TYPE_WINDOW.
integer(int32), parameter :: DOCK_STYLE_COLS(9) = [ImGuiCol_Text, ImGuiCol_TabHovered, ImGuiCol_Tab, ImGuiCol_TabSelected, &
                                                   ImGuiCol_TabSelectedOverline, ImGuiCol_TabDimmed, &
                                                   ImGuiCol_TabDimmedSelected, ImGuiCol_TabDimmedSelectedOverline, &
                                                   ImGuiCol_UnsavedMarker] !< GWindowDockStyleColors.

type :: preview_data
   !< `ImGuiDockPreviewData`: a drop's preview over a node (`FutureNode` as its rect and buttons).
   logical        :: is_drop_allowed = .false.              !< IsDropAllowed.
   logical        :: is_center_available = .false.          !< IsCenterAvailable.
   logical        :: is_sides_available = .false.           !< IsSidesAvailable.
   logical        :: is_split_dir_explicit = .false.        !< IsSplitDirExplicit.
   integer(int32) :: split_node = 0_int32                   !< SplitNode.
   integer(int32) :: split_dir = -1_int32                   !< SplitDir (ImGuiDir_None).
   real(c_float)  :: split_ratio = 0.0_c_float              !< SplitRatio.
   real(c_float)  :: drop_rects(4, 5) = reshape([huge(1.0_c_float), huge(1.0_c_float), -huge(1.0_c_float), &
      -huge(1.0_c_float), huge(1.0_c_float), huge(1.0_c_float), -huge(1.0_c_float), -huge(1.0_c_float), &
      huge(1.0_c_float), huge(1.0_c_float), -huge(1.0_c_float), -huge(1.0_c_float), huge(1.0_c_float), &
      huge(1.0_c_float), -huge(1.0_c_float), -huge(1.0_c_float), huge(1.0_c_float), huge(1.0_c_float), &
      -huge(1.0_c_float), -huge(1.0_c_float)], [4, 5]) !< DropRectsDraw, by ImGuiDir + 2 (inverted: none).
   real(c_float)  :: future_pos(2) = 0.0_c_float            !< FutureNode.Pos.
   real(c_float)  :: future_size(2) = 0.0_c_float           !< FutureNode.Size.
   logical        :: future_has_close_button = .false.      !< FutureNode.HasCloseButton.
   logical        :: future_has_window_menu_button = .false. !< FutureNode.HasWindowMenuButton.
endtype preview_data


contains
   ! the hook: Begin, End and the frame

   subroutine ui_dock_enable(ctx, enabled)
   !< `io.ConfigFlags |= ImGuiConfigFlags_DockingEnable` (or `&= ~`): the docking on or off, and its part of Begin, End
   !< and the frame (`ctx%dock_hook`) in place. Turned off, the next frame clears the nodes (as Dear ImGui's).
   type(ui_context), intent(inout) :: ctx     !< Context.
   logical,          intent(in)    :: enabled !< On.

   ctx%config_docking_enable = enabled
   ctx%dock_hook => dock_hook
   endsubroutine ui_dock_enable

   subroutine dock_hook(ctx, what, w)
   !< The docking's part of Begin, End and the frame (`ctx%dock_hook`).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: what !< `UI_DOCK_EV_*`.
   integer(int32),   intent(in)    :: w    !< Window (0 for the frame's events).

   select case (what)
   case (UI_DOCK_EV_SET_WINDOW_DOCK)
      call set_window_dock(ctx, w, (ctx%nw_dock_id), (ctx%nw_dock_cond))
   case (UI_DOCK_EV_BEGIN_DOCKED)
      call begin_docked(ctx, w)
   case (UI_DOCK_EV_SOURCE_TARGET)
      if (ctx%moving_window == w .and. iand(ctx%windows(root_dock_tree(ctx, w))%flags, ImGuiWindowFlags_NoDocking) == 0_int32) &
         call begin_dockable_drag_drop_source(ctx, w)
      ! K2: a floating window is not a target (Dear ImGui's BeginDockableDragDropTarget on it makes a floating node)
   case (UI_DOCK_EV_END)
      call end_docked(ctx, w)
   case (UI_DOCK_EV_NEW_FRAME_UNDOCK)
      call new_frame_update_undocking(ctx)
   case (UI_DOCK_EV_NEW_FRAME_DOCK)
      call new_frame_update_docking(ctx)
   case (UI_DOCK_EV_END_FRAME)
      call dock_context_end_frame(ctx)
   case (UI_DOCK_EV_UNHIDE_DRAG)
      call start_mouse_moving_window_or_node(ctx, w, (ctx%windows(w)%dock_node), .true.)
   endselect
   endsubroutine dock_hook

   subroutine new_frame_update_undocking(ctx)
   !< `DockContextNewFrameUpdateUndocking`: the nodes cleared when the docking is off; the undock requests processed.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: r   !< Request.

   if (.not. ctx%config_docking_enable) then
      if (count_nodes(ctx) > 0_int32 .or. ctx%dock%n_requests > 0_int32) call dock_context_clear_nodes(ctx, 0_int32, .true.)
      return
   endif
   do r = 1_int32, ctx%dock%n_requests
      if (ctx%dock%requests(r)%kind /= UI_DREQ_UNDOCK) cycle
      if (ctx%dock%requests(r)%undock_window /= 0_int32) then
         call process_undock_window(ctx, (ctx%dock%requests(r)%undock_window), .true.)
      elseif (ctx%dock%requests(r)%undock_node /= 0_int32) then
         call process_undock_node(ctx, (ctx%dock%requests(r)%undock_node))
      endif
   enddo
   endsubroutine new_frame_update_undocking

   subroutine new_frame_update_docking(ctx)
   !< `DockContextNewFrameUpdateDocking`: the dock requests processed, the queue emptied (no floating node to update).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: r   !< Request.

   if (.not. ctx%config_docking_enable) return
   do r = 1_int32, ctx%dock%n_requests
      if (ctx%dock%requests(r)%kind == UI_DREQ_DOCK) call process_dock(ctx, (ctx%dock%requests(r)))
   enddo
   ctx%dock%n_requests = 0_int32
   endsubroutine new_frame_update_docking

   subroutine dock_context_end_frame(ctx)
   !< `DockContextEndFrame`: the background of the leaves shown whose window drew none, in the order of their IDs.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32)                  :: k    !< Position.
   integer(int32)                  :: n    !< Node.
   integer(int32)                  :: cnt  !< Nodes.
   integer(int32)                  :: h    !< Host window.
   real(c_float)                   :: bg(4) !< Background rect.
   integer(c_int)                  :: rf   !< Rounding flags.

   if (count_nodes(ctx) == 0_int32) return
   call ui_dock_sorted(ctx%dock, cnt)
   do k = 1_int32, cnt
      n = ctx%dock%sorted(k)
      associate(node => ctx%dock%nodes(n))
      if (node%last_frame_active /= ctx%frame_count .or. .not. node%is_visible .or. node%host_window == 0_int32 .or. &
          .not. ui_dock_is_leaf(node) .or. node%is_bg_drawn_this_frame) cycle
      h = node%host_window
      bg = [node%pos(1), node%pos(2) + frame_height(ctx), node%pos(1) + node%size(1), node%pos(2) + node%size(2)]
      rf = ui_calc_rounding_flags_for_rect_in_rect(bg, ui_window_rect(ctx%windows(h)), ctx%style%docking_separator_size)
      call ui_dl_channels_set_current(ctx%windows(h)%draw_list, CH_BG)
      call ui_dl_add_rect_filled(ctx%windows(h)%draw_list, bg(1), bg(2), bg(3), bg(4), int(node%last_bg_color, c_int32_t), &
                                 ctx%windows(h)%window_rounding, rf)
      endassociate
   enddo
   endsubroutine dock_context_end_frame

   ! public: the windows

   subroutine ui_set_next_window_dock_id(ctx, dock_id, cond)
   !< `SetNextWindowDockID(dock_id, cond)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   integer(int32),   intent(in)           :: dock_id !< Node ID.
   integer(int32),   intent(in), optional :: cond    !< ImGuiCond (default 0: Always).

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_DOCK)
   ctx%nw_dock_cond = ImGuiCond_Always
   if (present(cond)) then
      if (cond /= 0_int32) ctx%nw_dock_cond = cond
   endif
   ctx%nw_dock_id = dock_id
   endsubroutine ui_set_next_window_dock_id

   pure function ui_get_window_dock_id(ctx) result(id)
   !< `GetWindowDockID()`: the current window's dock ID.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: id  !< Node ID (0: none).

   id = ctx%windows(ctx%current_window)%dock_id
   endfunction ui_get_window_dock_id

   pure function ui_is_window_docked(ctx) result(yes)
   !< `IsWindowDocked()`: the current window is docked (shown in a node with its host).
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Docked.

   yes = ctx%windows(ctx%current_window)%dock_is_active
   endfunction ui_is_window_docked

   ! public: the dock spaces

   function ui_dock_space_over_viewport(ctx, dockspace_id, flags) result(id)
   !< `DockSpaceOverViewport(dockspace_id, GetMainViewport(), flags)`: a window over the main viewport's work area
   !< (no title bar, no move, no resize, behind the others; no background with `PassthruCentralNode`) hosting a dock
   !< space.
   type(ui_context), intent(inout)        :: ctx          !< Context.
   integer(int32),   intent(in)           :: dockspace_id !< Dock space ID (0: `GetID("DockSpace")` in that window).
   integer(int32),   intent(in), optional :: flags        !< ImGuiDockNodeFlags.
   integer(int32)                         :: id           !< Dock space ID.
   integer(int32)                         :: f            !< Flags.
   integer(int32)                         :: hf           !< The host's window flags.
   character(len=27)                      :: label        !< `WindowOverViewport_11111111`.
   logical                                :: visible      !< Begin's result.

   f = 0_int32
   if (present(flags)) f = flags
   call ui_set_next_window_pos(ctx, (ctx%work_pos(1)), (ctx%work_pos(2)))
   call ui_set_next_window_size(ctx, (ctx%work_size(1)), (ctx%work_size(2)))
   hf = ior(ior(ior(ior(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoCollapse), ImGuiWindowFlags_NoResize), &
                ImGuiWindowFlags_NoMove), ImGuiWindowFlags_NoDocking)
   hf = ior(hf, ior(ImGuiWindowFlags_NoBringToFrontOnFocus, ImGuiWindowFlags_NoNavFocus))
   if (iand(f, UI_DNF_PASSTHRU_CENTRAL) /= 0_int32) hf = ior(hf, ImGuiWindowFlags_NoBackground)
   if (iand(f, UI_DNF_KEEP_ALIVE_ONLY) /= 0_int32) hf = ior(hf, ImGuiWindowFlags_NoMouseInputs)
   write(label, '(A,Z8.8)') 'WindowOverViewport_', UI_DOCK_VIEWPORT_ID
   call ui_push_style_var(ctx, ImGuiStyleVar_WindowRounding, 0.0_c_float)
   call ui_push_style_var(ctx, ImGuiStyleVar_WindowBorderSize, 0.0_c_float)
   call ui_push_style_var(ctx, ImGuiStyleVar_WindowPadding, [0.0_c_float, 0.0_c_float])
   visible = ui_begin(ctx, label, hf)
   call ui_pop_style_var(ctx, 3_int32)
   id = dockspace_id
   if (id == 0_int32) id = ui_get_id(ctx, 'DockSpace')
   id = ui_dock_space(ctx, id, 0.0_c_float, 0.0_c_float, f)
   call ui_end(ctx)
   endfunction ui_dock_space_over_viewport

   function ui_dock_space(ctx, dockspace_id, size_x, size_y, flags) result(id)
   !< `DockSpace(dockspace_id, size, flags)`: the dock space's node (created with the central node), a child window
   !< hosting its tree at the cursor (`size` <= 0 on an axis: the space available plus it, at least 4), the tree
   !< updated (`DockNodeUpdate`), an item of the size. `KeepAliveOnly`: the node kept alive, nothing submitted.
   type(ui_context), intent(inout)        :: ctx          !< Context.
   integer(int32),   intent(in)           :: dockspace_id !< Dock space ID (not 0).
   real(c_float),    intent(in)           :: size_x       !< Width (<= 0: the space available plus it) [pixels].
   real(c_float),    intent(in)           :: size_y       !< Height [pixels].
   integer(int32),   intent(in), optional :: flags        !< ImGuiDockNodeFlags.
   integer(int32)                         :: id           !< Dock space ID (0: docking off).
   integer(int32)                         :: f            !< Flags.
   integer(int32)                         :: w            !< Current window.
   integer(int32)                         :: n            !< Node.
   integer(int32)                         :: host         !< Host window.
   integer(int32)                         :: wf           !< Host's window flags.
   real(c_float)                          :: sz(2)        !< Size.
   real(c_float)                          :: avail(2)     !< Space available.
   real(c_float)                          :: bb(4)        !< Item rect.
   character(len=:), allocatable          :: title        !< Host's name.
   character(len=8)                       :: hex          !< ID in hexadecimal.
   logical                                :: visible      !< Begin's result.

   id = 0_int32
   if (.not. ctx%config_docking_enable) return
   f = 0_int32
   if (present(flags)) f = flags
   w = ctx%current_window
   if (ctx%windows(w)%skip_items) f = ior(f, UI_DNF_KEEP_ALIVE_ONLY)
   if (iand(f, UI_DNF_KEEP_ALIVE_ONLY) == 0_int32) ctx%windows(w)%write_accessed = .true.
   id = dockspace_id
   n = ui_dock_find_node(ctx%dock, id)
   if (n == 0_int32) then
      n = dock_context_add_node(ctx, id)
      call ui_dock_set_local_flags(ctx%dock%nodes(n), UI_DNF_CENTRAL_NODE)
   endif
   ctx%dock%nodes(n)%shared_flags = f
   if (ctx%dock%nodes(n)%last_frame_active == ctx%frame_count .and. iand(f, UI_DNF_KEEP_ALIVE_ONLY) == 0_int32) then
      call ui_dock_set_local_flags(ctx%dock%nodes(n), ior(ctx%dock%nodes(n)%local_flags, UI_DNF_DOCK_SPACE))
      return
   endif
   call ui_dock_set_local_flags(ctx%dock%nodes(n), ior(ctx%dock%nodes(n)%local_flags, UI_DNF_DOCK_SPACE))
   if (iand(f, UI_DNF_KEEP_ALIVE_ONLY) /= 0_int32) then
      ctx%dock%nodes(n)%last_frame_alive = ctx%frame_count
      return
   endif
   avail = ui_get_content_region_avail(ctx)
   sz = im_trunc([size_x, size_y])
   if (sz(1) <= 0.0_c_float) sz(1) = im_max(avail(1) + sz(1), 4.0_c_float)
   if (sz(2) <= 0.0_c_float) sz(2) = im_max(avail(2) + sz(2), 4.0_c_float)
   ctx%dock%nodes(n)%pos = ctx%windows(w)%cursor_pos
   ctx%dock%nodes(n)%size = sz
   ctx%dock%nodes(n)%size_ref = sz
   call ui_set_next_window_pos(ctx, (ctx%dock%nodes(n)%pos(1)), (ctx%dock%nodes(n)%pos(2)))
   call ui_set_next_window_size(ctx, sz(1), sz(2))
   ctx%nw_pos_undock = .false.
   wf = ior(ImGuiWindowFlags_ChildWindow, ImGuiWindowFlags_DockNodeHost)
   wf = ior(wf, ior(ior(ior(ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoResize), ImGuiWindowFlags_NoCollapse), &
                    ImGuiWindowFlags_NoTitleBar))
   wf = ior(wf, ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoScrollWithMouse))
   wf = ior(wf, ImGuiWindowFlags_NoBackground)
   write(hex, '(Z8.8)') iand(int(id, int64), 4294967295_int64)
   title = ctx%windows(w)%name // '/DockSpace_' // hex
   call ui_push_style_var(ctx, ImGuiStyleVar_ChildBorderSize, 0.0_c_float)
   visible = ui_begin(ctx, title, wf)
   call ui_pop_style_var(ctx, 1_int32)
   host = ctx%current_window
   call setup_host_window(ctx, n, host)
   ctx%windows(host)%child_id = ui_window_get_id(ctx%windows(w), title)
   ctx%dock%nodes(n)%only_node_with_windows = 0_int32
   if (ui_dock_is_leaf(ctx%dock%nodes(n)) .and. .not. ui_dock_is_central(ctx%dock%nodes(n))) &
      call ui_dock_set_local_flags(ctx%dock%nodes(n), ior(ctx%dock%nodes(n)%local_flags, UI_DNF_CENTRAL_NODE))
   call dock_node_update(ctx, n)
   call ui_end(ctx)
   bb = [ctx%dock%nodes(n)%pos(1), ctx%dock%nodes(n)%pos(2), ctx%dock%nodes(n)%pos(1) + sz(1), &
         ctx%dock%nodes(n)%pos(2) + sz(2)]
   call ui_item_size(ctx, sz(1), sz(2))
   visible = ui_item_add(ctx, bb, id, ImGuiItemFlags_NoNav)
   if (iand(ctx%last_item_status, UI_ISF_HOVERED_RECT) /= 0_int32 .and. ctx%hovered_window /= 0_int32) then
      if (is_window_child_of_dock(ctx, ctx%hovered_window, host)) &
         ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HOVERED_WINDOW)
   endif
   endfunction ui_dock_space

   subroutine ui_fig_dock_space(ctx, id, flags)
   !< FIGURE's `fig_dock_space(id, flags)`: a dock space over the main viewport, its central node passing through.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: id    !< Dock space ID.
   integer(int32),   intent(in)    :: flags !< ImGuiDockNodeFlags.
   integer(int32)                  :: r     !< Result.

   r = ui_dock_space_over_viewport(ctx, id, ior(flags, UI_DNF_PASSTHRU_CENTRAL))
   endsubroutine ui_fig_dock_space

   function ui_fig_dock_layout_begin(ctx, id, again) result(needed)
   !< FIGURE's `fig_dock_layout_begin(id, &needed)`: true when the dock space has no node yet (or `again`: laid out
   !< again), then made anew as a dock space node over the main viewport's work area, to be split and filled with
   !< `ui_dock_builder_*` and finished with `ui_dock_builder_finish`.
   type(ui_context), intent(inout)        :: ctx    !< Context.
   integer(int32),   intent(in)           :: id     !< Dock space ID.
   logical,          intent(in), optional :: again  !< Lay it out again (`switch_layout`, `reset_layout`).
   logical                                :: needed !< Build the layout now.
   logical                                :: a      !< Again.
   integer(int32)                         :: r      !< Node ID.

   needed = .false.
   if (.not. ctx%config_docking_enable) return
   a = .false.
   if (present(again)) a = again
   if (.not. a .and. ui_dock_find_node(ctx%dock, id) /= 0_int32) return
   call ui_dock_builder_remove_node(ctx, id)
   r = ui_dock_builder_add_node(ctx, id, UI_DNF_DOCK_SPACE)
   call ui_dock_builder_set_node_pos(ctx, id, (ctx%work_pos(1)), (ctx%work_pos(2)))
   call ui_dock_builder_set_node_size(ctx, id, (ctx%work_size(1)), (ctx%work_size(2)))
   needed = .true.
   endfunction ui_fig_dock_layout_begin

   ! public: the dock builder

   subroutine ui_dock_builder_dock_window(ctx, window_name, node_id)
   !< `DockBuilderDockWindow(window_name, node_id)`: a window docked into a node (a window not created yet: its settings
   !< entry, read when it is created).
   type(ui_context), intent(inout) :: ctx         !< Context.
   character(len=*), intent(in)    :: window_name !< Window name.
   integer(int32),   intent(in)    :: node_id     !< Node ID.
   integer(int32)                  :: wid         !< Window ID.
   integer(int32)                  :: w           !< Window.
   integer(int32)                  :: s           !< Settings entry.
   integer(int32)                  :: prev        !< Previous dock ID.

   wid = ui_hash_str(window_name, 0_int32)
   w = ui_find_window_by_id(ctx, wid)
   if (w /= 0_int32) then
      prev = ctx%windows(w)%dock_id
      call set_window_dock(ctx, w, node_id, ImGuiCond_Always)
      if (ctx%windows(w)%dock_id /= prev) ctx%windows(w)%dock_order = -1_int32
   else
      s = ui_find_window_settings(ctx, wid)
      if (s == 0_int32) s = ui_create_window_settings(ctx, window_name)
      if (ctx%settings_dock_id(s) /= node_id) ctx%settings_dock_order(s) = -1_int32
      ctx%settings_dock_id(s) = node_id
   endif
   endsubroutine ui_dock_builder_dock_window

   pure function ui_dock_builder_get_node(ctx, node_id) result(n)
   !< `DockBuilderGetNode(node_id)`: the node's handle (0: none).
   type(ui_context), intent(in) :: ctx     !< Context.
   integer(int32),   intent(in) :: node_id !< Node ID.
   integer(int32)               :: n       !< Node.

   n = ui_dock_find_node(ctx%dock, node_id)
   endfunction ui_dock_builder_get_node

   subroutine ui_dock_builder_set_node_pos(ctx, node_id, x, y)
   !< `DockBuilderSetNodePos(node_id, pos)`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: node_id !< Node ID.
   real(c_float),    intent(in)    :: x       !< Abscissa [pixels].
   real(c_float),    intent(in)    :: y       !< Ordinate [pixels].
   integer(int32)                  :: n       !< Node.

   n = ui_dock_find_node(ctx%dock, node_id)
   if (n == 0_int32) return
   ctx%dock%nodes(n)%pos = [x, y]
   ctx%dock%nodes(n)%authority_for_pos = UI_AUTH_DOCK_NODE
   endsubroutine ui_dock_builder_set_node_pos

   subroutine ui_dock_builder_set_node_size(ctx, node_id, sx, sy)
   !< `DockBuilderSetNodeSize(node_id, size)`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: node_id !< Node ID.
   real(c_float),    intent(in)    :: sx      !< Width [pixels].
   real(c_float),    intent(in)    :: sy      !< Height [pixels].
   integer(int32)                  :: n       !< Node.

   n = ui_dock_find_node(ctx%dock, node_id)
   if (n == 0_int32) return
   ctx%dock%nodes(n)%size = [sx, sy]
   ctx%dock%nodes(n)%size_ref = [sx, sy]
   ctx%dock%nodes(n)%authority_for_size = UI_AUTH_DOCK_NODE
   endsubroutine ui_dock_builder_set_node_size

   function ui_dock_builder_add_node(ctx, node_id, flags) result(id)
   !< `DockBuilderAddNode(node_id, flags)`: a node (with `DockSpace`: a dock space kept alive, as `DockSpace` with
   !< `KeepAliveOnly` makes it); an existing node of the ID removed first. K2: a node without `DockSpace` is a root
   !< that is not drawn (no floating nodes).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   integer(int32),   intent(in)           :: node_id !< Node ID (0: a free one).
   integer(int32),   intent(in), optional :: flags   !< ImGuiDockNodeFlags.
   integer(int32)                         :: id      !< The node's ID.
   integer(int32)                         :: f       !< Flags.
   integer(int32)                         :: n       !< Node.
   integer(int32)                         :: r       !< DockSpace's result.

   f = 0_int32
   if (present(flags)) f = flags
   if (node_id /= 0_int32) call ui_dock_builder_remove_node(ctx, node_id)
   if (iand(f, UI_DNF_DOCK_SPACE) /= 0_int32) then
      r = ui_dock_space(ctx, node_id, 0.0_c_float, 0.0_c_float, &
                        ior(iand(f, not(UI_DNF_DOCK_SPACE)), UI_DNF_KEEP_ALIVE_ONLY))
      n = ui_dock_find_node(ctx%dock, node_id)
   else
      n = dock_context_add_node(ctx, node_id)
      call ui_dock_set_local_flags(ctx%dock%nodes(n), f)
   endif
   id = 0_int32
   if (n == 0_int32) return
   ctx%dock%nodes(n)%last_frame_alive = ctx%frame_count
   id = ctx%dock%nodes(n)%id
   endfunction ui_dock_builder_add_node

   subroutine ui_dock_builder_remove_node(ctx, node_id)
   !< `DockBuilderRemoveNode(node_id)`: a node, its children and its windows' docking removed.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: node_id !< Node ID.
   integer(int32)                  :: n       !< Node.
   integer(int32)                  :: p       !< Parent.

   n = ui_dock_find_node(ctx%dock, node_id)
   if (n == 0_int32) return
   call ui_dock_builder_remove_node_docked_windows(ctx, node_id, .true.)
   call ui_dock_builder_remove_node_child_nodes(ctx, node_id)
   n = ui_dock_find_node(ctx%dock, node_id)
   if (n == 0_int32) return
   p = ctx%dock%nodes(n)%parent
   if (ui_dock_is_central(ctx%dock%nodes(n)) .and. p /= 0_int32) &
      call ui_dock_set_local_flags(ctx%dock%nodes(p), ior(ctx%dock%nodes(p)%local_flags, UI_DNF_CENTRAL_NODE))
   call dock_context_remove_node(ctx, n, .true.)
   endsubroutine ui_dock_builder_remove_node

   subroutine ui_dock_builder_remove_node_child_nodes(ctx, root_id)
   !< `DockBuilderRemoveNodeChildNodes(root_id)`: the nodes under a root removed, their windows moved into it (root 0:
   !< every node removed).
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: root_id !< Root ID (0: all).
   integer(int32)                  :: root    !< Root node.
   integer(int32)                  :: k, n, j !< Counters, node.
   integer(int32)                  :: cnt     !< Nodes.
   integer(int32)                  :: nrem    !< Nodes to remove.
   integer(int32)                  :: s       !< Settings entry.
   integer(int32)                  :: auth(2) !< The root's authorities kept.
   integer(int32), allocatable     :: rem(:)  !< Nodes to remove.
   integer(int32), allocatable     :: depth(:) !< Their depths.
   integer(int32)                  :: t       !< Swap.
   logical                         :: has_central !< A central node removed.
   logical                         :: want    !< To remove.

   root = 0_int32
   if (root_id /= 0_int32) then
      root = ui_dock_find_node(ctx%dock, root_id)
      if (root == 0_int32) return
   endif
   has_central = .false.
   auth = [UI_AUTH_AUTO, UI_AUTH_AUTO]
   if (root /= 0_int32) auth = [ctx%dock%nodes(root)%authority_for_pos, ctx%dock%nodes(root)%authority_for_size]
   call ui_dock_sorted(ctx%dock, cnt)
   allocate(rem(max(cnt, 1_int32)), depth(max(cnt, 1_int32)))
   nrem = 0_int32
   do k = 1_int32, cnt
      n = ctx%dock%sorted(k)
      want = root_id == 0_int32
      if (.not. want) want = ctx%dock%nodes(n)%id /= root_id .and. &
                             ctx%dock%nodes(ui_dock_root(ctx%dock, n))%id == root_id
      if (.not. want) cycle
      if (ui_dock_is_central(ctx%dock%nodes(n))) has_central = .true.
      if (root_id /= 0_int32) call queue_notify_removed_node(ctx, n)
      if (root /= 0_int32) then
         call dock_node_move_windows(ctx, root, n)
         call settings_rename_node_references(ctx, (ctx%dock%nodes(n)%id), (ctx%dock%nodes(root)%id))
      endif
      nrem = nrem + 1_int32
      rem(nrem) = n
   enddo
   if (root /= 0_int32) then
      ctx%dock%nodes(root)%authority_for_pos = auth(1)
      ctx%dock%nodes(root)%authority_for_size = auth(2)
   endif
   do s = 1_int32, ctx%n_settings
      if (ctx%settings_dock_id(s) == 0_int32) cycle
      do k = 1_int32, nrem
         if (ctx%dock%nodes(rem(k))%id == ctx%settings_dock_id(s)) then
            ctx%settings_dock_id(s) = root_id
            exit
         endif
      enddo
   enddo
   ! the deepest first (DockNodeComparerDepthMostFirst: a stable order is not needed, the depths differ along a path)
   do k = 1_int32, nrem
      depth(k) = node_depth(ctx, rem(k))
   enddo
   do k = 2_int32, nrem
      j = k
      do while (j > 1_int32)
         if (depth(j - 1_int32) >= depth(j)) exit
         t = depth(j) ; depth(j) = depth(j - 1_int32) ; depth(j - 1_int32) = t
         t = rem(j) ; rem(j) = rem(j - 1_int32) ; rem(j - 1_int32) = t
         j = j - 1_int32
      enddo
   enddo
   do k = 1_int32, nrem
      call dock_context_remove_node(ctx, rem(k), .false.)
   enddo
   if (root_id == 0_int32) then
      do n = 1_int32, ctx%dock%n_nodes
         if (ctx%dock%nodes(n)%in_use) call dock_context_delete_node(ctx, n)
      enddo
      ctx%dock%n_requests = 0_int32
   elseif (has_central) then
      ctx%dock%nodes(root)%central_node = root
      call ui_dock_set_local_flags(ctx%dock%nodes(root), ior(ctx%dock%nodes(root)%local_flags, UI_DNF_CENTRAL_NODE))
   endif
   endsubroutine ui_dock_builder_remove_node_child_nodes

   subroutine ui_dock_builder_remove_node_docked_windows(ctx, root_id, clear_settings_refs)
   !< `DockBuilderRemoveNodeDockedWindows(root_id, clear_settings_refs)`: the windows docked under a root undocked
   !< (root 0: all), the settings' references cleared.
   type(ui_context), intent(inout) :: ctx                 !< Context.
   integer(int32),   intent(in)    :: root_id             !< Root ID (0: all).
   logical,          intent(in)    :: clear_settings_refs !< The settings' dock IDs cleared too.
   integer(int32)                  :: s, i, w, n          !< Entry, counter, window, node.
   logical                         :: want                !< To remove.

   if (clear_settings_refs) then
      do s = 1_int32, ctx%n_settings
         want = root_id == 0_int32 .or. ctx%settings_dock_id(s) == root_id
         if (.not. want .and. ctx%settings_dock_id(s) /= 0_int32) then
            n = ui_dock_find_node(ctx%dock, ctx%settings_dock_id(s))
            if (n /= 0_int32) want = ctx%dock%nodes(ui_dock_root(ctx%dock, n))%id == root_id
         endif
         if (want) ctx%settings_dock_id(s) = 0_int32
      enddo
   endif
   do i = 1_int32, ctx%n_windows
      w = ctx%order(i)
      want = root_id == 0_int32
      if (.not. want .and. ctx%windows(w)%dock_node /= 0_int32) &
         want = ctx%dock%nodes(ui_dock_root(ctx%dock, ctx%windows(w)%dock_node))%id == root_id
      if (.not. want .and. ctx%windows(w)%dock_node_as_host /= 0_int32) &
         want = ctx%dock%nodes(ctx%windows(w)%dock_node_as_host)%id == root_id
      if (want) call process_undock_window(ctx, w, clear_settings_refs)
   enddo
   endsubroutine ui_dock_builder_remove_node_docked_windows

   function ui_dock_builder_split_node(ctx, id, split_dir, size_ratio_for_node_at_dir, id_at_dir, id_at_opposite_dir) &
      result(at_dir)
   !< `DockBuilderSplitNode(id, split_dir, size_ratio_for_node_at_dir, &id_at_dir, &id_at_opposite_dir)`: the node
   !< split in two along `split_dir`'s axis, `size_ratio_for_node_at_dir` of it to the new node on that side.
   type(ui_context), intent(inout)         :: ctx                        !< Context.
   integer(int32),   intent(in)            :: id                         !< Node ID.
   integer(int32),   intent(in)            :: split_dir                  !< ImGuiDir (not None).
   real(c_float),    intent(in)            :: size_ratio_for_node_at_dir !< Part of the node at `split_dir`.
   integer(int32),   intent(out), optional :: id_at_dir                  !< The node at `split_dir`.
   integer(int32),   intent(out), optional :: id_at_opposite_dir         !< The node on the other side.
   integer(int32)                          :: at_dir                     !< The node at `split_dir`.
   integer(int32)                          :: n                          !< Node.
   integer(int32)                          :: c                          !< Child index of `split_dir`'s side.
   type(ui_dock_request)                   :: req                        !< The split, as a request.

   at_dir = 0_int32
   n = ui_dock_find_node(ctx%dock, id)
   if (n == 0_int32) return
   req%kind = UI_DREQ_SPLIT
   req%target_window = 0_int32
   req%target_node = n
   req%payload_window = 0_int32
   req%split_dir = split_dir
   if (split_dir == ImGuiDir_Left .or. split_dir == ImGuiDir_Up) then
      req%split_ratio = im_saturate(size_ratio_for_node_at_dir)
   else
      req%split_ratio = im_saturate(1.0_c_float - size_ratio_for_node_at_dir)
   endif
   req%split_outer = .false.
   call process_dock(ctx, req)
   c = merge(1_int32, 2_int32, split_dir == ImGuiDir_Left .or. split_dir == ImGuiDir_Up)
   at_dir = ctx%dock%nodes(ctx%dock%nodes(n)%child(c))%id
   if (present(id_at_dir)) id_at_dir = at_dir
   if (present(id_at_opposite_dir)) id_at_opposite_dir = ctx%dock%nodes(ctx%dock%nodes(n)%child(3_int32 - c))%id
   endfunction ui_dock_builder_split_node

   subroutine ui_dock_builder_finish(ctx, root_id)
   !< `DockBuilderFinish(root_id)`: the windows begun last frame that name a node of the root added to it
   !< (`DockContextBuildAddWindowsToNodes`).
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: root_id !< Root ID (0: all).

   call build_add_windows_to_nodes(ctx, root_id)
   endsubroutine ui_dock_builder_finish

   subroutine build_add_windows_to_nodes(ctx, root_id)
   !< `DockContextBuildAddWindowsToNodes(ctx, root_id)`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: root_id !< Root ID (0: all).
   integer(int32)                  :: i, w, n !< Counter, window, node.

   do i = 1_int32, ctx%n_windows
      w = ctx%order(i)
      if (ctx%windows(w)%dock_id == 0_int32 .or. ctx%windows(w)%last_frame_active < ctx%frame_count - 1_int32) cycle
      if (ctx%windows(w)%dock_node /= 0_int32) cycle
      n = ui_dock_find_node(ctx%dock, ctx%windows(w)%dock_id)
      if (n == 0_int32) cycle
      if (root_id == 0_int32 .or. ctx%dock%nodes(ui_dock_root(ctx%dock, n))%id == root_id) &
         call dock_node_add_window(ctx, n, w, .true.)
   enddo
   endsubroutine build_add_windows_to_nodes

   function ui_dock_calc_drop_pos(ctx, target_node_id, payload_window, split_dir, split_outer, pos) result(found)
   !< `DockContextCalcDropPosForDocking(NULL, target_node, payload_window, NULL, split_dir, split_outer, &pos)`: where
   !< to release a window dragged over a node of a dock space to dock it on `split_dir` (`ImGuiDir_None`: into its
   !< tabs); false when that drop is not offered.
   type(ui_context), intent(inout) :: ctx            !< Context.
   integer(int32),   intent(in)    :: target_node_id !< Node ID.
   integer(int32),   intent(in)    :: payload_window !< Window dragged.
   integer(int32),   intent(in)    :: split_dir      !< ImGuiDir.
   logical,          intent(in)    :: split_outer    !< The root's outer drop.
   real(c_float),    intent(out)   :: pos(2)         !< Mouse position [pixels].
   logical                         :: found          !< Offered.
   integer(int32)                  :: n              !< Node.
   logical                         :: outer          !< Outer.
   type(preview_data)              :: pd             !< Preview.

   found = .false.
   pos = 0.0_c_float
   n = ui_dock_find_node(ctx%dock, target_node_id)
   if (n == 0_int32) return
   outer = split_outer
   if (ctx%dock%nodes(n)%parent == 0_int32 .and. ui_dock_is_central(ctx%dock%nodes(n)) .and. split_dir /= ImGuiDir_None) &
      outer = .true.
   call preview_dock_setup(ctx, (ctx%dock%nodes(n)%host_window), n, payload_window, pd, .false., outer)
   if (inverted(pd%drop_rects(:, split_dir + 2_int32))) return
   pos = [(pd%drop_rects(1, split_dir + 2_int32) + pd%drop_rects(3, split_dir + 2_int32)) * 0.5_c_float, &
          (pd%drop_rects(2, split_dir + 2_int32) + pd%drop_rects(4, split_dir + 2_int32)) * 0.5_c_float]
   found = .true.
   endfunction ui_dock_calc_drop_pos

   ! the dock context: nodes

   pure function count_nodes(ctx) result(cnt)
   !< `DockContext.Nodes.Data.Size` as the docking tests it (nodes in use).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: cnt !< Nodes.
   integer(int32)               :: n   !< Node.

   cnt = 0_int32
   do n = 1_int32, ctx%dock%n_nodes
      if (ctx%dock%nodes(n)%in_use) cnt = cnt + 1_int32
   enddo
   endfunction count_nodes

   function dock_context_add_node(ctx, id) result(n)
   !< `DockContextAddNode(ctx, id)`: a node of the ID (0: `DockContextGenNodeID`).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< ID.
   integer(int32)                  :: n   !< Node.
   integer(int32)                  :: i   !< ID used.

   i = id
   if (i == 0_int32) i = ui_dock_gen_node_id(ctx%dock)
   n = ui_dock_add_node_slot(ctx%dock, i)
   endfunction dock_context_add_node

   recursive subroutine dock_context_remove_node(ctx, n, merge_sibling)
   !< `DockContextRemoveNode(ctx, node, merge_sibling_into_parent_node)`.
   type(ui_context), intent(inout) :: ctx           !< Context.
   integer(int32),   intent(in)    :: n             !< Node.
   logical,          intent(in)    :: merge_sibling !< Merge its sibling into its parent.
   integer(int32)                  :: p             !< Parent.
   integer(int32)                  :: sib           !< Sibling.
   integer(int32)                  :: k             !< Child index.

   if (ctx%dock%nodes(n)%host_window /= 0_int32) ctx%windows(ctx%dock%nodes(n)%host_window)%dock_node_as_host = 0_int32
   p = ctx%dock%nodes(n)%parent
   if (merge_sibling .and. p /= 0_int32) then
      sib = ctx%dock%nodes(p)%child(1)
      if (sib == n) sib = ctx%dock%nodes(p)%child(2)
      call dock_node_tree_merge(ctx, p, sib)
   else
      if (p /= 0_int32) then
         do k = 1_int32, 2_int32
            if (ctx%dock%nodes(p)%child(k) == n) ctx%dock%nodes(p)%child(k) = 0_int32
         enddo
      endif
      call dock_context_delete_node(ctx, n)
   endif
   endsubroutine dock_context_remove_node

   subroutine dock_context_delete_node(ctx, n)
   !< `DockContextDeleteNode(ctx, node)`: its tab bar deleted, its slot freed.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.

   if (ctx%dock%nodes(n)%tab_bar /= 0_int32) call remove_tab_bar(ctx, n)
   call ui_dock_delete_node_slot(ctx%dock, n)
   endsubroutine dock_context_delete_node

   subroutine dock_context_clear_nodes(ctx, root_id, clear_settings_refs)
   !< `DockContextClearNodes(ctx, root_id, clear_settings_refs)`.
   type(ui_context), intent(inout) :: ctx                 !< Context.
   integer(int32),   intent(in)    :: root_id             !< Root ID (0: all).
   logical,          intent(in)    :: clear_settings_refs !< The settings' references cleared too.

   call ui_dock_builder_remove_node_docked_windows(ctx, root_id, clear_settings_refs)
   call ui_dock_builder_remove_node_child_nodes(ctx, root_id)
   endsubroutine dock_context_clear_nodes

   subroutine queue_notify_removed_node(ctx, n)
   !< `DockContextQueueNotifyRemovedNode(ctx, node)`: the requests on the node voided.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.
   integer(int32)                  :: r   !< Request.

   do r = 1_int32, ctx%dock%n_requests
      if (ctx%dock%requests(r)%target_node == n) ctx%dock%requests(r)%kind = UI_DREQ_NONE
   enddo
   endsubroutine queue_notify_removed_node

   pure function node_depth(ctx, n) result(d)
   !< `DockNodeGetDepth(node)`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: n   !< Node.
   integer(int32)               :: d   !< Depth (0: a root).
   integer(int32)               :: p   !< Walker.

   d = 0_int32
   p = ctx%dock%nodes(n)%parent
   do while (p /= 0_int32)
      d = d + 1_int32
      p = ctx%dock%nodes(p)%parent
   enddo
   endfunction node_depth

   pure function node_is_in_hierarchy_of(ctx, n, parent) result(yes)
   !< `DockNodeIsInHierarchyOf(node, parent)`.
   type(ui_context), intent(in) :: ctx    !< Context.
   integer(int32),   intent(in) :: n      !< Node.
   integer(int32),   intent(in) :: parent !< Candidate ancestor.
   logical                      :: yes    !< `n` is `parent` or under it.
   integer(int32)               :: p      !< Walker.

   yes = .false.
   if (parent == 0_int32) return
   p = n
   do while (p /= 0_int32)
      if (p == parent) then
         yes = .true.
         return
      endif
      p = ctx%dock%nodes(p)%parent
   enddo
   endfunction node_is_in_hierarchy_of

   subroutine mark_ini_dirty(ctx)
   !< `MarkIniSettingsDirty()`: the settings to be saved after `io.IniSavingRate` seconds.
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%settings_dirty_timer <= 0.0_c_float) ctx%settings_dirty_timer = ctx%ini_saving_rate
   endsubroutine mark_ini_dirty

   subroutine settings_rename_node_references(ctx, old_id, new_id)
   !< `DockSettingsRenameNodeReferences(old_node_id, new_node_id)`: the windows (not bound to a node) and the settings
   !< naming the old node name the new one.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: old_id !< Old node ID.
   integer(int32),   intent(in)    :: new_id !< New node ID.
   integer(int32)                  :: w, s   !< Window, entry.

   do w = 1_int32, ctx%n_windows
      if (ctx%windows(w)%dock_id == old_id .and. ctx%windows(w)%dock_node == 0_int32) ctx%windows(w)%dock_id = new_id
   enddo
   do s = 1_int32, ctx%n_settings
      if (ctx%settings_dock_id(s) == old_id) ctx%settings_dock_id(s) = new_id
   enddo
   endsubroutine settings_rename_node_references

   ! the nodes' tab bars (the context's tab bars of `ImGuiTabBarFlags_DockNode`, by handle)

   subroutine add_tab_bar(ctx, n)
   !< `DockNodeAddTabBar(node)`: a tab bar for the node (figure_ui_tabbar's `ui_tab_bar_new`).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.
   integer(int32)                  :: h   !< Tab bar.

   h = ui_tab_bar_new(ctx)
   ctx%dock%nodes(n)%tab_bar = h
   endsubroutine add_tab_bar

   subroutine remove_tab_bar(ctx, n)
   !< `DockNodeRemoveTabBar(node)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.
   integer(int32)                  :: h   !< Tab bar.

   h = ctx%dock%nodes(n)%tab_bar
   if (h == 0_int32) return
   call ui_tab_bar_remove(ctx, h)
   ctx%dock%nodes(n)%tab_bar = 0_int32
   endsubroutine remove_tab_bar

   pure function tab_find(tb, tab_id) result(k)
   !< `TabBarFindTabByID(tab_bar, tab_id)`: the tab's index (0: none).
   type(ui_tab_bar), intent(in) :: tb     !< Tab bar.
   integer(int32),   intent(in) :: tab_id !< Tab ID.
   integer(int32)               :: k      !< Tab.

   k = ui_tab_bar_find_tab_by_id(tb, tab_id)
   endfunction tab_find

   subroutine tab_add(ctx, h, flags, w)
   !< `TabBarAddTab(tab_bar, tab_flags, window)`: a docked window's tab appended (figure_ui_tabbar's).
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: h     !< Tab bar.
   integer(int32),   intent(in)    :: flags !< ImGuiTabItemFlags.
   integer(int32),   intent(in)    :: w     !< Window.

   call ui_tab_bar_add_tab(ctx, h, flags, w, (ctx%windows(w)%tab_id), (ctx%windows(w)%has_close_button))
   endsubroutine tab_add

   subroutine tab_remove(ctx, h, tab_id)
   !< `TabBarRemoveTab(tab_bar, tab_id)` (figure_ui_tabbar's).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: h      !< Tab bar.
   integer(int32),   intent(in)    :: tab_id !< Tab ID.

   call ui_tab_bar_remove_tab(ctx, h, tab_id)
   endsubroutine tab_remove

   ! the nodes: windows

   subroutine dock_node_add_window(ctx, n, w, add_to_tab_bar)
   !< `DockNodeAddWindow(node, window, add_to_tab_bar)`.
   type(ui_context), intent(inout) :: ctx            !< Context.
   integer(int32),   intent(in)    :: n              !< Node.
   integer(int32),   intent(in)    :: w              !< Window.
   logical,          intent(in)    :: add_to_tab_bar !< Its tab added.
   integer(int32), allocatable     :: grown(:)       !< Windows grown.
   integer(int32)                  :: k              !< Counter.

   if (ctx%windows(w)%dock_node /= 0_int32) call dock_node_remove_window(ctx, (ctx%windows(w)%dock_node), w, 0_int32)
   associate(node => ctx%dock%nodes(n))
   if (node%host_window == 0_int32 .and. node%n_windows == 1_int32) then
      if (.not. ctx%windows(node%windows(1))%was_active) call hide_window_during_host_creation(ctx, node%windows(1))
   endif
   if (.not. allocated(node%windows)) allocate(node%windows(4))
   if (node%n_windows >= size(node%windows, kind=int32)) then
      allocate(grown(2_int32 * size(node%windows, kind=int32)))
      grown(1:node%n_windows) = node%windows(1:node%n_windows)
      call move_alloc(grown, node%windows)
   endif
   node%n_windows = node%n_windows + 1_int32
   node%windows(node%n_windows) = w
   node%want_hidden_tab_bar_update = .true.
   ctx%windows(w)%dock_node = n
   ctx%windows(w)%dock_id = node%id
   ctx%windows(w)%dock_is_active = node%n_windows > 1_int32
   ctx%windows(w)%dock_tab_want_close = .false.
   if (node%host_window == 0_int32 .and. ui_dock_is_floating(node)) then
      if (node%authority_for_pos == UI_AUTH_AUTO) node%authority_for_pos = UI_AUTH_WINDOW
      if (node%authority_for_size == UI_AUTH_AUTO) node%authority_for_size = UI_AUTH_WINDOW
      if (node%authority_for_viewport == UI_AUTH_AUTO) node%authority_for_viewport = UI_AUTH_WINDOW
   endif
   endassociate
   if (add_to_tab_bar) then
      if (ctx%dock%nodes(n)%tab_bar == 0_int32) then
         call add_tab_bar(ctx, n)
         ctx%tab_bars(ctx%dock%nodes(n)%tab_bar)%selected_tab_id = ctx%dock%nodes(n)%selected_tab_id
         ctx%tab_bars(ctx%dock%nodes(n)%tab_bar)%next_selected_tab_id = ctx%dock%nodes(n)%selected_tab_id
         do k = 1_int32, ctx%dock%nodes(n)%n_windows - 1_int32
            call tab_add(ctx, (ctx%dock%nodes(n)%tab_bar), 0_int32, (ctx%dock%nodes(n)%windows(k)))
         enddo
      endif
      call tab_add(ctx, (ctx%dock%nodes(n)%tab_bar), UI_TAB_ITEM_UNSORTED, w)
   endif
   call update_visible_flag(ctx, n)
   if (ctx%dock%nodes(n)%host_window /= 0_int32) &
      call ui_update_window_parent_and_root_links(ctx, w, ior(ctx%windows(w)%flags, ImGuiWindowFlags_ChildWindow), &
                                                  (ctx%dock%nodes(n)%host_window))
   endsubroutine dock_node_add_window

   recursive subroutine dock_node_remove_window(ctx, n, w, save_dock_id)
   !< `DockNodeRemoveWindow(node, window, save_dock_id)`: the window taken out of the node (no longer a child), its
   !< tab removed; a node left empty that is neither central nor a dock space removed, its sibling merged up.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: n            !< Node.
   integer(int32),   intent(in)    :: w            !< Window.
   integer(int32),   intent(in)    :: save_dock_id !< Its dock ID kept (0: cleared).
   integer(int32)                  :: k, j         !< Counters.
   integer(int32)                  :: threshold    !< Tabs under which the tab bar goes.

   ctx%windows(w)%dock_node = 0_int32
   ctx%windows(w)%dock_is_active = .false.
   ctx%windows(w)%dock_tab_want_close = .false.
   ctx%windows(w)%dock_id = save_dock_id
   ctx%windows(w)%flags = iand(ctx%windows(w)%flags, not(ImGuiWindowFlags_ChildWindow))
   if (ctx%windows(w)%parent /= 0_int32) call child_find_erase(ctx, (ctx%windows(w)%parent), w)
   call ui_update_window_parent_and_root_links(ctx, w, (ctx%windows(w)%flags), 0_int32)
   associate(node => ctx%dock%nodes(n))
   do k = 1_int32, node%n_windows
      if (node%windows(k) == w) then
         do j = k, node%n_windows - 1_int32 ! erase: the rest moved down (a loop: nvfortran's overlapping sections)
            node%windows(j) = node%windows(j + 1_int32)
         enddo
         node%n_windows = node%n_windows - 1_int32
         exit
      endif
   enddo
   if (node%visible_window == w) node%visible_window = 0_int32
   node%want_hidden_tab_bar_update = .true.
   endassociate
   if (ctx%dock%nodes(n)%tab_bar /= 0_int32) then
      call tab_remove(ctx, (ctx%dock%nodes(n)%tab_bar), (ctx%windows(w)%tab_id))
      threshold = merge(1_int32, 2_int32, ui_dock_is_central(ctx%dock%nodes(n)))
      if (ctx%dock%nodes(n)%n_windows < threshold) call remove_tab_bar(ctx, n)
   endif
   if (ctx%dock%nodes(n)%n_windows == 0_int32 .and. .not. ui_dock_is_central(ctx%dock%nodes(n)) .and. &
       .not. ui_dock_is_dock_space(ctx%dock%nodes(n)) .and. ctx%windows(w)%dock_id /= ctx%dock%nodes(n)%id) then
      call dock_context_remove_node(ctx, n, .true.)
      return
   endif
   if (ctx%dock%nodes(n)%n_windows == 1_int32 .and. .not. ui_dock_is_central(ctx%dock%nodes(n)) .and. &
       ctx%dock%nodes(n)%host_window /= 0_int32) &
      ctx%windows(ctx%dock%nodes(n)%windows(1))%collapsed = ctx%windows(ctx%dock%nodes(n)%host_window)%collapsed
   call update_visible_flag(ctx, n)
   endsubroutine dock_node_remove_window

   subroutine child_find_erase(ctx, parent, w)
   !< `parent->DC.ChildWindows.find_erase(window)`.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: parent !< Parent window.
   integer(int32),   intent(in)    :: w      !< Child.
   integer(int32)                  :: k, j   !< Counters.

   associate(p => ctx%windows(parent))
   do k = 1_int32, p%n_child_windows
      if (p%child_windows(k) == w) then
         do j = k, p%n_child_windows - 1_int32 ! erase (a loop: nvfortran's overlapping sections)
            p%child_windows(j) = p%child_windows(j + 1_int32)
         enddo
         p%n_child_windows = p%n_child_windows - 1_int32
         return
      endif
   enddo
   endassociate
   endsubroutine child_find_erase

   subroutine hide_window_during_host_creation(ctx, w)
   !< `DockNodeHideWindowDuringHostWindowCreation(window)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.

   ctx%windows(w)%hidden = .true.
   ctx%windows(w)%hidden_frames_can_skip = merge(1_int32, 2_int32, ctx%windows(w)%active)
   endsubroutine hide_window_during_host_creation

   subroutine dock_node_move_child_nodes(ctx, dst, src)
   !< `DockNodeMoveChildNodes(dst_node, src_node)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: dst !< Destination node.
   integer(int32),   intent(in)    :: src !< Source node.

   ctx%dock%nodes(dst)%child = ctx%dock%nodes(src)%child
   if (ctx%dock%nodes(dst)%child(1) /= 0_int32) ctx%dock%nodes(ctx%dock%nodes(dst)%child(1))%parent = dst
   if (ctx%dock%nodes(dst)%child(2) /= 0_int32) ctx%dock%nodes(ctx%dock%nodes(dst)%child(2))%parent = dst
   ctx%dock%nodes(dst)%split_axis = ctx%dock%nodes(src)%split_axis
   ctx%dock%nodes(dst)%size_ref = ctx%dock%nodes(src)%size_ref
   ctx%dock%nodes(src)%child = 0_int32
   endsubroutine dock_node_move_child_nodes

   subroutine dock_node_move_windows(ctx, dst, src)
   !< `DockNodeMoveWindows(dst_node, src_node)`: the windows (and the tab bar, when the destination has none) moved.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: dst    !< Destination node.
   integer(int32),   intent(in)    :: src    !< Source node.
   integer(int32), allocatable     :: ws(:)  !< The source's windows.
   integer(int32)                  :: k      !< Counter.
   integer(int32)                  :: nw     !< Windows.
   logical                         :: move_tab_bar !< The tab bar moved whole.

   move_tab_bar = ctx%dock%nodes(src)%tab_bar /= 0_int32 .and. ctx%dock%nodes(dst)%tab_bar == 0_int32
   if (move_tab_bar) then
      ctx%dock%nodes(dst)%tab_bar = ctx%dock%nodes(src)%tab_bar
      ctx%dock%nodes(src)%tab_bar = 0_int32
   endif
   nw = ctx%dock%nodes(src)%n_windows
   if (nw > 0_int32) then
      allocate(ws(nw))
      ws = ctx%dock%nodes(src)%windows(1:nw)
      do k = 1_int32, nw
         ctx%windows(ws(k))%dock_node = 0_int32
         ctx%windows(ws(k))%dock_is_active = .false.
         call dock_node_add_window(ctx, dst, ws(k), .not. move_tab_bar)
      enddo
   endif
   ctx%dock%nodes(src)%n_windows = 0_int32
   if (.not. move_tab_bar .and. ctx%dock%nodes(src)%tab_bar /= 0_int32) then
      if (ctx%dock%nodes(dst)%tab_bar /= 0_int32) ctx%tab_bars(ctx%dock%nodes(dst)%tab_bar)%selected_tab_id = &
         ctx%tab_bars(ctx%dock%nodes(src)%tab_bar)%selected_tab_id
      call remove_tab_bar(ctx, src)
   endif
   endsubroutine dock_node_move_windows

   subroutine dock_node_apply_pos_size_to_windows(ctx, n)
   !< `DockNodeApplyPosSizeToWindows(node)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.
   integer(int32)                  :: k   !< Counter.
   integer(int32)                  :: w   !< Window.

   do k = 1_int32, ctx%dock%nodes(n)%n_windows
      w = ctx%dock%nodes(n)%windows(k)
      call ui_set_window_pos(ctx, w, (ctx%dock%nodes(n)%pos(1)), (ctx%dock%nodes(n)%pos(2)), ImGuiCond_Always)
      call ui_set_window_size(ctx, w, (ctx%dock%nodes(n)%size(1)), (ctx%dock%nodes(n)%size(2)), ImGuiCond_Always)
   enddo
   endsubroutine dock_node_apply_pos_size_to_windows

   subroutine dock_node_hide_host_window(ctx, n)
   !< `DockNodeHideHostWindow(node)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.

   associate(node => ctx%dock%nodes(n))
   if (node%host_window /= 0_int32) then
      if (ctx%windows(node%host_window)%dock_node_as_host == n) ctx%windows(node%host_window)%dock_node_as_host = 0_int32
      node%host_window = 0_int32
   endif
   if (node%n_windows == 1_int32) then
      node%visible_window = node%windows(1)
      ctx%windows(node%windows(1))%dock_is_active = .false.
   endif
   endassociate
   if (ctx%dock%nodes(n)%tab_bar /= 0_int32) call remove_tab_bar(ctx, n)
   endsubroutine dock_node_hide_host_window

   ! the nodes: the tree's flags, visibility, central node

   recursive subroutine find_info(ctx, n, central, first_with_windows, count_with_windows)
   !< `DockNodeFindInfo(node, info)`.
   type(ui_context), intent(in)    :: ctx                !< Context.
   integer(int32),   intent(in)    :: n                  !< Node.
   integer(int32),   intent(inout) :: central            !< CentralNode.
   integer(int32),   intent(inout) :: first_with_windows !< FirstNodeWithWindows.
   integer(int32),   intent(inout) :: count_with_windows !< CountNodesWithWindows.

   if (ctx%dock%nodes(n)%n_windows > 0_int32) then
      if (first_with_windows == 0_int32) first_with_windows = n
      count_with_windows = count_with_windows + 1_int32
   endif
   if (ui_dock_is_central(ctx%dock%nodes(n))) central = n
   if (count_with_windows > 1_int32 .and. central /= 0_int32) return
   if (ctx%dock%nodes(n)%child(1) /= 0_int32) &
      call find_info(ctx, (ctx%dock%nodes(n)%child(1)), central, first_with_windows, count_with_windows)
   if (ctx%dock%nodes(n)%child(2) /= 0_int32) &
      call find_info(ctx, (ctx%dock%nodes(n)%child(2)), central, first_with_windows, count_with_windows)
   endsubroutine find_info

   recursive subroutine update_flags_and_collapse(ctx, n)
   !< `DockNodeUpdateFlagsAndCollapse(node)`: the flags inherited, the windows no longer submitted (or closed) taken out,
   !< the tab bar hidden or shown, the visibility.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: n    !< Node.
   integer(int32)                  :: k    !< Counter.
   integer(int32)                  :: w    !< Window.
   integer(int32)                  :: prev !< Local flags before.
   logical                         :: was_active !< The node was updated last frame.
   logical                         :: remove     !< Take the window out.

   if (ctx%dock%nodes(n)%parent /= 0_int32) &
      ctx%dock%nodes(n)%shared_flags = ctx%dock%nodes(ctx%dock%nodes(n)%parent)%shared_flags
   ctx%dock%nodes(n)%has_central_node_child = .false.
   if (ctx%dock%nodes(n)%child(1) /= 0_int32) call update_flags_and_collapse(ctx, (ctx%dock%nodes(n)%child(1)))
   if (ctx%dock%nodes(n)%child(2) /= 0_int32) call update_flags_and_collapse(ctx, (ctx%dock%nodes(n)%child(2)))
   ctx%dock%nodes(n)%local_flags_in_windows = 0_int32
   k = 1_int32
   do while (k <= ctx%dock%nodes(n)%n_windows)
      w = ctx%dock%nodes(n)%windows(k)
      was_active = ctx%dock%nodes(n)%last_frame_active + 1_int32 == ctx%frame_count
      remove = was_active .and. .not. ctx%windows(w)%was_active
      if (was_active .and. (ctx%dock%nodes(n)%want_close_all .or. ctx%dock%nodes(n)%want_close_tab_id == ctx%windows(w)%tab_id) &
          .and. ctx%windows(w)%has_close_button) remove = .true.
      remove = remove .or. ctx%windows(w)%dock_tab_want_close
      if (remove) then
         ctx%windows(w)%dock_tab_want_close = .false.
         if (ctx%dock%nodes(n)%n_windows == 1_int32 .and. .not. ui_dock_is_central(ctx%dock%nodes(n))) then
            call dock_node_hide_host_window(ctx, n)
            ctx%dock%nodes(n)%state = UI_DNS_HIDDEN_SINGLE_WINDOW
            call dock_node_remove_window(ctx, n, w, (ctx%dock%nodes(n)%id))
            return
         endif
         call dock_node_remove_window(ctx, n, w, (ctx%dock%nodes(n)%id))
         cycle
      endif
      k = k + 1_int32
   enddo
   call ui_dock_update_merged_flags(ctx%dock%nodes(n))
   associate(node => ctx%dock%nodes(n))
   if (node%want_hidden_tab_bar_update .and. node%n_windows == 1_int32 .and. &
       iand(node%merged_flags, UI_DNF_AUTO_HIDE_TAB_BAR) /= 0_int32 .and. .not. ui_dock_is_hidden_tab_bar(node)) &
      node%want_hidden_tab_bar_toggle = .true.
   node%want_hidden_tab_bar_update = .false.
   prev = node%local_flags
   if (node%n_windows > 1_int32) then
      call ui_dock_set_local_flags(node, iand(node%local_flags, not(UI_DNF_HIDDEN_TAB_BAR)))
   elseif (node%want_hidden_tab_bar_toggle) then
      call ui_dock_set_local_flags(node, ieor(node%local_flags, UI_DNF_HIDDEN_TAB_BAR))
   endif
   if (iand(ieor(node%local_flags, prev), UI_DNF_SAVED_MASK) /= 0_int32) call mark_ini_dirty(ctx)
   node%want_hidden_tab_bar_toggle = .false.
   endassociate
   call update_visible_flag(ctx, n)
   endsubroutine update_flags_and_collapse

   recursive subroutine update_has_central_node_child(ctx, n)
   !< `DockNodeUpdateHasCentralNodeChild(node)`.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: n    !< Node.
   integer(int32)                  :: m    !< Walker.

   ctx%dock%nodes(n)%has_central_node_child = .false.
   if (ctx%dock%nodes(n)%child(1) /= 0_int32) call update_has_central_node_child(ctx, (ctx%dock%nodes(n)%child(1)))
   if (ctx%dock%nodes(n)%child(2) /= 0_int32) call update_has_central_node_child(ctx, (ctx%dock%nodes(n)%child(2)))
   if (ctx%dock%nodes(n)%parent == 0_int32) then
      m = ctx%dock%nodes(n)%central_node
      do while (m /= 0_int32)
         ctx%dock%nodes(m)%has_central_node_child = .true.
         m = ctx%dock%nodes(m)%parent
      enddo
   endif
   endsubroutine update_has_central_node_child

   subroutine update_visible_flag(ctx, n)
   !< `DockNodeUpdateVisibleFlag(node)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.
   logical                         :: v   !< Visible.

   associate(node => ctx%dock%nodes(n))
   if (node%parent == 0_int32) then
      v = ui_dock_is_dock_space(node)
   else
      v = ui_dock_is_central(node)
   endif
   v = v .or. node%n_windows > 0_int32
   if (node%child(1) /= 0_int32) v = v .or. ctx%dock%nodes(node%child(1))%is_visible
   if (node%child(2) /= 0_int32) v = v .or. ctx%dock%nodes(node%child(2))%is_visible
   node%is_visible = v
   endassociate
   endsubroutine update_visible_flag

   subroutine update_for_root_node(ctx, n)
   !< `DockNodeUpdateForRootNode(node)`: the tree's flags and collapse, its central node, its only node with windows,
   !< the nodes above the central node marked.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: n       !< Root node.
   integer(int32)                  :: central !< CentralNode.
   integer(int32)                  :: first   !< FirstNodeWithWindows.
   integer(int32)                  :: cnt     !< CountNodesWithWindows.
   integer(int32)                  :: m       !< Walker.

   call update_flags_and_collapse(ctx, n)
   central = 0_int32
   first = 0_int32
   cnt = 0_int32
   call find_info(ctx, n, central, first, cnt)
   ctx%dock%nodes(n)%central_node = central
   ctx%dock%nodes(n)%only_node_with_windows = 0_int32
   if (cnt == 1_int32) ctx%dock%nodes(n)%only_node_with_windows = first
   ctx%dock%nodes(n)%count_node_with_windows = cnt
   if (ctx%dock%nodes(n)%last_focused_node_id == 0_int32 .and. first /= 0_int32) &
      ctx%dock%nodes(n)%last_focused_node_id = ctx%dock%nodes(first)%id
   m = central
   do while (m /= 0_int32)
      ctx%dock%nodes(m)%has_central_node_child = .true.
      m = ctx%dock%nodes(m)%parent
   enddo
   endsubroutine update_for_root_node

   subroutine setup_host_window(ctx, n, host)
   !< `DockNodeSetupHostWindow(node, host_window)`.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: n    !< Node.
   integer(int32),   intent(in)    :: host !< Host window.
   integer(int32)                  :: old  !< Previous host.

   old = ctx%dock%nodes(n)%host_window
   if (old /= 0_int32 .and. old /= host) then
      if (ctx%windows(old)%dock_node_as_host == n) ctx%windows(old)%dock_node_as_host = 0_int32
   endif
   ctx%windows(host)%dock_node_as_host = n
   ctx%dock%nodes(n)%host_window = host
   endsubroutine setup_host_window

   ! the nodes: the update

   recursive subroutine dock_node_update(ctx, n)
   !< `DockNodeUpdate(node)` for a dock space's tree (no floating nodes, K2).
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: n        !< Node.
   integer(int32)                  :: host     !< Host window.
   integer(int32)                  :: central  !< The root's central node.
   integer(int32)                  :: k        !< Counter.
   integer(int32)                  :: pw       !< Window walker.
   integer(int32)                  :: pn       !< Node walker.
   integer(int32)                  :: nf       !< Merged flags.
   integer(int32)                  :: col      !< Colour.
   integer(int32)                  :: rr       !< Root node.
   real(c_float)                   :: root_r(4) !< The root's rect.
   real(c_float)                   :: hole(4)  !< The hole's rect.
   logical                         :: hole_on  !< The central node's hole.
   logical                         :: hole_reg !< Its hit-test hole registered.

   ctx%dock%nodes(n)%last_frame_alive = ctx%frame_count
   ctx%dock%nodes(n)%is_bg_drawn_this_frame = .false.
   ctx%dock%nodes(n)%central_node = 0_int32
   ctx%dock%nodes(n)%only_node_with_windows = 0_int32
   if (ctx%dock%nodes(n)%parent == 0_int32) call update_for_root_node(ctx, n)
   if (ctx%dock%nodes(n)%tab_bar /= 0_int32 .and. ui_dock_is_no_tab_bar(ctx%dock%nodes(n))) call remove_tab_bar(ctx, n)
   nf = ctx%dock%nodes(n)%merged_flags
   ! the window menu and close buttons
   associate(node => ctx%dock%nodes(n))
   node%has_window_menu_button = node%n_windows > 0_int32 .and. iand(nf, UI_DNF_NO_WINDOW_MENU_BUTTON) == 0_int32
   node%has_close_button = .false.
   do k = 1_int32, node%n_windows
      node%has_close_button = node%has_close_button .or. ctx%windows(node%windows(k))%has_close_button
      ctx%windows(node%windows(k))%dock_is_active = node%n_windows > 1_int32
   enddo
   if (iand(nf, UI_DNF_NO_CLOSE_BUTTON) /= 0_int32 .or. .not. ctx%style%docking_node_has_close_button) &
      node%has_close_button = .false.
   endassociate
   ! the host window: the dock space's, or its parent's
   host = 0_int32
   if (ui_dock_is_dock_space(ctx%dock%nodes(n))) then
      host = ctx%dock%nodes(n)%host_window
   elseif (ctx%dock%nodes(n)%parent /= 0_int32) then
      host = ctx%dock%nodes(ctx%dock%nodes(n)%parent)%host_window
      ctx%dock%nodes(n)%host_window = host
      ctx%dock%nodes(n)%authority_for_pos = UI_AUTH_AUTO
      ctx%dock%nodes(n)%authority_for_size = UI_AUTH_AUTO
      ctx%dock%nodes(n)%authority_for_viewport = UI_AUTH_AUTO
   endif
   ! the node focused in the tree (its title bar highlighted)
   if (ctx%dock%nodes(n)%parent == 0_int32 .and. ctx%nav_window /= 0_int32) then
      pw = ctx%windows(ctx%nav_window)%root
      do while (pw /= 0_int32)
         if (ctx%windows(pw)%dock_node == 0_int32) exit
         pn = ui_dock_root(ctx%dock, ctx%windows(pw)%dock_node)
         if (pn == n) then
            ctx%dock%nodes(n)%last_focused_node_id = ctx%dock%nodes(ctx%windows(pw)%dock_node)%id
            exit
         endif
         if (ctx%dock%nodes(pn)%host_window == 0_int32) then
            pw = 0_int32
         else
            pw = ctx%windows(ctx%dock%nodes(pn)%host_window)%root
         endif
      enddo
   endif
   ! the hit-test hole of an empty central node passing through
   central = ctx%dock%nodes(n)%central_node
   hole_on = ctx%dock%nodes(n)%parent == 0_int32 .and. host /= 0_int32 .and. iand(nf, UI_DNF_PASSTHRU_CENTRAL) /= 0_int32 &
             .and. central /= 0_int32
   if (hole_on) hole_on = ui_dock_is_empty(ctx%dock%nodes(central))
   hole_reg = hole_on
   if (hole_on .and. ctx%drag_drop_active) then
      if (payload_window_of(ctx) /= 0_int32) then
         if (is_drop_allowed(ctx, host, payload_window_of(ctx))) hole_reg = .false.
      endif
   endif
   if (hole_reg) then
      rr = ui_dock_root(ctx%dock, central)
      root_r = ui_dock_rect(ctx%dock%nodes(rr))
      hole = ui_dock_rect(ctx%dock%nodes(central))
      if (hole(1) > root_r(1)) hole(1) = hole(1) + ctx%windows_border_hover_padding
      if (hole(3) < root_r(3)) hole(3) = hole(3) - ctx%windows_border_hover_padding
      if (hole(2) > root_r(2)) hole(2) = hole(2) + ctx%windows_border_hover_padding
      if (hole(4) < root_r(4)) hole(4) = hole(4) - ctx%windows_border_hover_padding
      if (hole_on .and. .not. (hole(1) > hole(3) .or. hole(2) > hole(4))) then
         call set_window_hit_test_hole(ctx, host, hole)
         if (ctx%windows(host)%parent /= 0_int32) call set_window_hit_test_hole(ctx, (ctx%windows(host)%parent), hole)
      endif
   endif
   ! positions, sizes, the splitters
   if (ctx%dock%nodes(n)%parent == 0_int32 .and. host /= 0_int32) then
      call dock_node_tree_update_pos_size(ctx, n, (ctx%windows(host)%pos), (ctx%windows(host)%size), 0_int32)
      ! alias-ok: Border read, Separator set
      call ui_push_style_color(ctx, ImGuiCol_Separator, ctx%style%colors(:, ImGuiCol_Border))
      ! alias-ok: ResizeGripActive read, SeparatorActive set
      call ui_push_style_color(ctx, ImGuiCol_SeparatorActive, ctx%style%colors(:, ImGuiCol_ResizeGripActive))
      ! alias-ok: ResizeGripHovered read, SeparatorHovered set
      call ui_push_style_color(ctx, ImGuiCol_SeparatorHovered, ctx%style%colors(:, ImGuiCol_ResizeGripHovered))
      call dock_node_tree_update_splitter(ctx, n)
      call ui_pop_style_color(ctx, 3_int32)
   endif
   ! the background of an empty node (the central one)
   if (host /= 0_int32 .and. ui_dock_is_empty(ctx%dock%nodes(n)) .and. ctx%dock%nodes(n)%is_visible) then
      call ui_dl_channels_set_current(ctx%windows(host)%draw_list, CH_BG)
      if (iand(nf, UI_DNF_PASSTHRU_CENTRAL) /= 0_int32) then
         ctx%dock%nodes(n)%last_bg_color = 0_int32
      else
         ctx%dock%nodes(n)%last_bg_color = ui_color_u32(ctx, ImGuiCol_DockingEmptyBg)
      endif
      col = ctx%dock%nodes(n)%last_bg_color
      if (col /= 0_int32) call ui_dl_add_rect_filled(ctx%windows(host)%draw_list, ctx%dock%nodes(n)%pos(1), &
                                                     ctx%dock%nodes(n)%pos(2), &
                                                     ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1), &
                                                     ctx%dock%nodes(n)%pos(2) + ctx%dock%nodes(n)%size(2), &
                                                     col, 0.0_c_float, 0_c_int)
      ctx%dock%nodes(n)%is_bg_drawn_this_frame = .true.
   endif
   ! the whole dock space's background, a pass-through central node left out
   if (ctx%dock%nodes(n)%parent == 0_int32 .and. host /= 0_int32 .and. iand(nf, UI_DNF_PASSTHRU_CENTRAL) /= 0_int32 .and. &
       ctx%dock%nodes(n)%is_visible) then
      call ui_dl_channels_set_current(ctx%windows(host)%draw_list, CH_BG)
      if (hole_on) then
         call rect_filled_with_hole(ctx, host, ui_dock_rect(ctx%dock%nodes(n)), ui_dock_rect(ctx%dock%nodes(central)), &
                                    ui_color_u32(ctx, ImGuiCol_WindowBg), 0.0_c_float)
      else
         call ui_dl_add_rect_filled(ctx%windows(host)%draw_list, ctx%dock%nodes(n)%pos(1), ctx%dock%nodes(n)%pos(2), &
                                    ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1), &
                                    ctx%dock%nodes(n)%pos(2) + ctx%dock%nodes(n)%size(2), &
                                    ui_color_u32(ctx, ImGuiCol_WindowBg), 0.0_c_float, 0_c_int)
      endif
   endif
   ! the tab bar
   if (host /= 0_int32) call ui_dl_channels_set_current(ctx%windows(host)%draw_list, CH_FG)
   if (host /= 0_int32 .and. ctx%dock%nodes(n)%n_windows > 0_int32) then
      call dock_node_update_tab_bar(ctx, n, host)
   else
      ctx%dock%nodes(n)%want_close_all = .false.
      ctx%dock%nodes(n)%want_close_tab_id = 0_int32
      ctx%dock%nodes(n)%is_focused = .false.
   endif
   if (ctx%dock%nodes(n)%tab_bar /= 0_int32) then
      if (ctx%tab_bars(ctx%dock%nodes(n)%tab_bar)%selected_tab_id /= 0_int32) then
         ctx%dock%nodes(n)%selected_tab_id = ctx%tab_bars(ctx%dock%nodes(n)%tab_bar)%selected_tab_id
      elseif (ctx%dock%nodes(n)%n_windows > 0_int32) then
         ctx%dock%nodes(n)%selected_tab_id = ctx%windows(ctx%dock%nodes(n)%windows(1))%tab_id
      endif
   elseif (ctx%dock%nodes(n)%n_windows > 0_int32) then
      ctx%dock%nodes(n)%selected_tab_id = ctx%windows(ctx%dock%nodes(n)%windows(1))%tab_id
   endif
   ! the drop target
   if (host /= 0_int32 .and. ctx%dock%nodes(n)%is_visible .and. ctx%dock%nodes(n)%parent == 0_int32) then
      if (ctx%moving_window == 0_int32) then
         call begin_dockable_drag_drop_target(ctx, host)
      elseif (root_dock_tree(ctx, ctx%moving_window) /= host) then
         call begin_dockable_drag_drop_target(ctx, host)
      endif
   endif
   ctx%dock%nodes(n)%last_frame_active = ctx%frame_count
   ! the children, then the outer borders
   if (host /= 0_int32) then
      if (ctx%dock%nodes(n)%child(1) /= 0_int32) call dock_node_update(ctx, (ctx%dock%nodes(n)%child(1)))
      if (ctx%dock%nodes(n)%child(2) /= 0_int32) call dock_node_update(ctx, (ctx%dock%nodes(n)%child(2)))
      if (ctx%dock%nodes(n)%parent == 0_int32) call ui_render_window_outer_borders(ctx, host)
   endif
   endsubroutine dock_node_update

   subroutine set_window_hit_test_hole(ctx, w, r)
   !< `SetWindowHitTestHole(window, pos, size)`: the hole kept as 16-bit integers (`ImVec2ih`).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window.
   real(c_float),    intent(in)    :: r(4) !< Hole rect.

   ctx%windows(w)%hit_test_hole_size = [short_of(r(3) - r(1)), short_of(r(4) - r(2))]
   ctx%windows(w)%hit_test_hole_offset = [short_of(r(1) - ctx%windows(w)%pos(1)), short_of(r(2) - ctx%windows(w)%pos(2))]
   endsubroutine set_window_hit_test_hole

   elemental function short_of(v) result(i)
   !< `(short)v`: a float truncated to a 16-bit integer, wrapped.
   real(c_float), intent(in) :: v !< Value.
   integer(int32)            :: i !< Truncated.

   i = int(max(min(v, 2147483520.0_c_float), -2147483648.0_c_float), int32)
   i = iand(i, 65535_int32)
   if (i > 32767_int32) i = i - 65536_int32
   endfunction short_of

   subroutine rect_filled_with_hole(ctx, w, outer, inner, col, rounding)
   !< `RenderRectFilledWithHole(draw_list, outer, inner, col, rounding)` into a window's list.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   integer(int32),     intent(in)    :: w        !< Window.
   real(c_float),      intent(in)    :: outer(4) !< Outer rect.
   real(c_float),      intent(in)    :: inner(4) !< Hole.
   integer(c_int32_t), intent(in)    :: col      !< Colour.
   real(c_float),      intent(in)    :: rounding !< Rounding.
   logical                           :: fl, fr, fu, fd !< Fill left, right, up, down.

   fl = inner(1) > outer(1)
   fr = inner(3) < outer(3)
   fu = inner(2) > outer(2)
   fd = inner(4) < outer(4)
   associate(l => ctx%windows(w)%draw_list)
   if (fl) call ui_dl_add_rect_filled(l, outer(1), inner(2), inner(1), inner(4), col, rounding, &
                                      ior(ior(ImDrawFlags_RoundNone, merge(0_c_int, ImDrawFlags_RoundTopLeft, fu)), &
                                          merge(0_c_int, ImDrawFlags_RoundBottomLeft, fd)))
   if (fr) call ui_dl_add_rect_filled(l, inner(3), inner(2), outer(3), inner(4), col, rounding, &
                                      ior(ior(ImDrawFlags_RoundNone, merge(0_c_int, ImDrawFlags_RoundTopRight, fu)), &
                                          merge(0_c_int, ImDrawFlags_RoundBottomRight, fd)))
   if (fu) call ui_dl_add_rect_filled(l, inner(1), outer(2), inner(3), inner(2), col, rounding, &
                                      ior(ior(ImDrawFlags_RoundNone, merge(0_c_int, ImDrawFlags_RoundTopLeft, fl)), &
                                          merge(0_c_int, ImDrawFlags_RoundTopRight, fr)))
   if (fd) call ui_dl_add_rect_filled(l, inner(1), inner(4), inner(3), outer(4), col, rounding, &
                                      ior(ior(ImDrawFlags_RoundNone, merge(0_c_int, ImDrawFlags_RoundBottomLeft, fl)), &
                                          merge(0_c_int, ImDrawFlags_RoundBottomRight, fr)))
   if (fl .and. fu) call ui_dl_add_rect_filled(l, outer(1), outer(2), inner(1), inner(2), col, rounding, &
                                               ImDrawFlags_RoundTopLeft)
   if (fr .and. fu) call ui_dl_add_rect_filled(l, inner(3), outer(2), outer(3), inner(2), col, rounding, &
                                               ImDrawFlags_RoundTopRight)
   if (fl .and. fd) call ui_dl_add_rect_filled(l, outer(1), inner(4), inner(1), outer(4), col, rounding, &
                                               ImDrawFlags_RoundBottomLeft)
   if (fr .and. fd) call ui_dl_add_rect_filled(l, inner(3), inner(4), outer(3), outer(4), col, rounding, &
                                               ImDrawFlags_RoundBottomRight)
   endassociate
   endsubroutine rect_filled_with_hole

   function is_title_bar_highlighted(ctx, n, root) result(yes)
   !< `IsDockNodeTitleBarHighlighted(node, root_node)`.
   type(ui_context), intent(in) :: ctx  !< Context.
   integer(int32),   intent(in) :: n    !< Node.
   integer(int32),   intent(in) :: root !< Its root.
   logical                      :: yes  !< Highlighted.
   integer(int32)               :: pw   !< Window walker.
   integer(int32)               :: pn   !< Node walker.

   yes = .false.
   if (ctx%nav_windowing_target /= 0_int32) then
      yes = ctx%windows(ctx%nav_windowing_target)%dock_node == n
      return
   endif
   if (ctx%nav_window == 0_int32) return
   if (ctx%dock%nodes(root)%last_focused_node_id /= ctx%dock%nodes(n)%id) return
   pw = ctx%windows(ctx%nav_window)%root
   do while (iand(ctx%windows(pw)%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32)
      pw = ctx%windows(ctx%windows(pw)%parent)%root
   enddo
   pn = ctx%windows(pw)%dock_node_as_host
   if (pn == 0_int32) pn = ctx%windows(pw)%dock_node
   do while (pn /= 0_int32)
      pn = ui_dock_root(ctx%dock, pn)
      if (pn == root) then
         yes = .true.
         return
      endif
      if (ctx%dock%nodes(pn)%host_window == 0_int32) exit
      pn = ctx%windows(ctx%windows(ctx%dock%nodes(pn)%host_window)%root)%dock_node
   enddo
   endfunction is_title_bar_highlighted

   subroutine dock_node_update_tab_bar(ctx, n, host)
   !< `DockNodeUpdateTabBar(node, host_window)`: a node without a tab bar (`NoTabBar`, hidden) shows its first window;
   !< else its title bar, the window menu button, the tabs (figure_ui_tabbar's `BeginTabBarEx`, `TabItemEx` of each docked
   !< window, sorted by their dock order when several appear together), the close button, the title bar's empty part
   !< (a click focuses the selected tab), the focus of the tab clicked.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: n        !< Node.
   integer(int32),   intent(in)    :: host     !< Host window (the current one).
   integer(int32)                  :: root     !< Root node.
   integer(int32)                  :: h        !< Tab bar.
   integer(int32)                  :: k, j, t  !< Counters, tab.
   integer(int32)                  :: w        !< Window.
   integer(int32)                  :: tabs_old !< Tabs before.
   integer(int32)                  :: unsorted !< First unsorted tab.
   integer(int32)                  :: focus_tab_id !< Tab to focus.
   integer(int32)                  :: bar_flags, item_flags !< Flags.
   integer(int32)                  :: title_bar_id !< ID.
   integer(int32)                  :: nsel     !< NextSelectedTabId before the window menu.
   integer(int32)                  :: nf       !< Node's merged flags.
   integer(c_int)                  :: rf       !< Rounding flags.
   integer(c_int32_t)              :: col      !< Colour.
   real(c_float)                   :: title_r(4), bar_r(4), menu_pos(2), close_pos(2) !< Layout.
   real(c_float)                   :: backup_cols(4, 9) !< Style colours kept.
   logical                         :: focused  !< The node's title bar highlighted.
   logical                         :: recreated !< The tab bar just made.
   logical                         :: was_active !< The node was updated last frame.
   logical                         :: backup_skip !< Host's SkipItems kept.
   logical                         :: has_menu  !< A window menu button.
   logical                         :: tab_open  !< The tab still open.
   logical                         :: undock    !< The tab pulled out of the bar.
   logical                         :: hovered, held, pressed, enabled !< Buttons.
   type(ui_tab_item)               :: tt        !< Swap.

   was_active = ctx%dock%nodes(n)%last_frame_active + 1_int32 == ctx%frame_count
   ctx%dock%nodes(n)%want_close_all = .false.
   ctx%dock%nodes(n)%want_close_tab_id = 0_int32
   root = ui_dock_root(ctx%dock, n)
   focused = is_title_bar_highlighted(ctx, n, root)
   if (ui_dock_is_hidden_tab_bar(ctx%dock%nodes(n)) .or. ui_dock_is_no_tab_bar(ctx%dock%nodes(n))) then
      associate(node => ctx%dock%nodes(n))
      node%visible_window = 0_int32
      if (node%n_windows > 0_int32) node%visible_window = node%windows(1)
      node%is_focused = focused
      if (focused) node%last_frame_focused = ctx%frame_count
      if (node%visible_window /= 0_int32) then
         if (focused .or. ctx%dock%nodes(root)%visible_window == 0_int32) &
            ctx%dock%nodes(root)%visible_window = node%visible_window
         if (node%tab_bar /= 0_int32) ctx%tab_bars(node%tab_bar)%visible_tab_contents_id = &
            ctx%windows(node%visible_window)%tab_id
      endif
      endassociate
      return
   endif
   backup_skip = ctx%windows(host)%skip_items
   if (.not. ui_dock_is_dock_space(ctx%dock%nodes(n))) then
      ctx%windows(host)%skip_items = .false.
      ctx%windows(host)%nav_layer_current = UI_LAYER_MENU
   endif
   call ids_push_override(ctx%windows(host)%ids, (ctx%dock%nodes(n)%id))
   recreated = ctx%dock%nodes(n)%tab_bar == 0_int32
   if (recreated) call add_tab_bar(ctx, n)
   h = ctx%dock%nodes(n)%tab_bar
   focus_tab_id = 0_int32
   ctx%dock%nodes(n)%is_focused = focused
   nf = ctx%dock%nodes(n)%merged_flags
   has_menu = iand(nf, UI_DNF_NO_WINDOW_MENU_BUTTON) == 0_int32 .and. ctx%style%window_menu_button_position /= ImGuiDir_None
   if (has_menu) then ! the window menu open: its pick selects a tab
      if (ui_is_popup_open(ctx, '#WindowMenu')) then
         nsel = ctx%tab_bars(h)%next_selected_tab_id
         call window_menu_update(ctx, n, h)
         if (ctx%tab_bars(h)%next_selected_tab_id /= 0_int32 .and. ctx%tab_bars(h)%next_selected_tab_id /= nsel) &
            focus_tab_id = ctx%tab_bars(h)%next_selected_tab_id
         focused = focused .or. ctx%dock%nodes(n)%is_focused
      endif
   endif
   call calc_tab_bar_layout(ctx, ctx%dock%nodes(n)%pos, ctx%dock%nodes(n)%size, ctx%dock%nodes(n)%has_close_button, &
                            ctx%dock%nodes(n)%has_window_menu_button, title_r, bar_r, menu_pos, close_pos)
   tabs_old = ctx%tab_bars(h)%n_tabs
   do k = 1_int32, ctx%dock%nodes(n)%n_windows
      w = ctx%dock%nodes(n)%windows(k)
      if (tab_find(ctx%tab_bars(h), ctx%windows(w)%tab_id) == 0_int32) call tab_add(ctx, h, UI_TAB_ITEM_UNSORTED, w)
   enddo
   ! the title bar
   if (focused) ctx%dock%nodes(n)%last_frame_focused = ctx%frame_count
   if (ctx%windows(host)%collapsed) then
      col = ui_color_u32(ctx, ImGuiCol_TitleBgCollapsed)
   elseif (focused) then
      col = ui_color_u32(ctx, ImGuiCol_TitleBgActive)
   else
      col = ui_color_u32(ctx, ImGuiCol_TitleBg)
   endif
   rf = ui_calc_rounding_flags_for_rect_in_rect(title_r, ui_window_rect(ctx%windows(host)), ctx%style%docking_separator_size)
   call ui_dl_add_rect_filled(ctx%windows(ctx%windows(host)%dl_window)%draw_list, title_r(1), title_r(2), title_r(3), &
                              title_r(4), col, ctx%windows(host)%window_rounding, rf)
   ! the window menu button (the collapse button's place)
   if (has_menu) then
      if (collapse_button(ctx, ui_get_id(ctx, '#COLLAPSE'), menu_pos, n)) call ui_open_popup(ctx, '#WindowMenu')
      if (ctx%active_id /= 0_int32 .and. ctx%active_id == ctx%last_item_id) focus_tab_id = ctx%tab_bars(h)%selected_tab_id
      if (ui_is_item_hovered(ctx, ior(ImGuiHoveredFlags_ForTooltip, ImGuiHoveredFlags_DelayNormal)) .and. &
          ctx%hovered_id_timer > 0.5_c_float) call ui_set_tooltip(ctx, 'Click and drag to move or undock whole node.')
   endif
   ! new tabs sorted by their dock order
   associate(tb => ctx%tab_bars(h))
   unsorted = tb%n_tabs + 1_int32
   do k = tb%n_tabs, 1_int32, -1_int32
      if (iand(tb%tabs(k)%flags, UI_TAB_ITEM_UNSORTED) == 0_int32) exit
      tb%tabs(k)%flags = iand(tb%tabs(k)%flags, not(UI_TAB_ITEM_UNSORTED))
      unsorted = k
   enddo
   do k = unsorted + 1_int32, tb%n_tabs ! TabItemComparerByDockOrder (insertion sort: stable where qsort's ties are)
      tt = tb%tabs(k)
      j = k - 1_int32
      do while (j >= unsorted)
         if (dock_order_cmp(ctx, tb%tabs(j)%window, tt%window) <= 0_int32) exit
         tb%tabs(j + 1_int32) = tb%tabs(j)
         j = j - 1_int32
      enddo
      tb%tabs(j + 1_int32) = tt
   enddo
   if (ctx%nav_window /= 0_int32) then
      if (ctx%windows(ctx%windows(ctx%nav_window)%root)%dock_node == n) &
         tb%selected_tab_id = ctx%windows(ctx%windows(ctx%nav_window)%root)%tab_id
   endif
   if (recreated .and. tab_find(tb, ctx%dock%nodes(n)%selected_tab_id) /= 0_int32) then
      tb%selected_tab_id = ctx%dock%nodes(n)%selected_tab_id
      tb%next_selected_tab_id = ctx%dock%nodes(n)%selected_tab_id
   elseif (tb%n_tabs > tabs_old) then
      tb%selected_tab_id = ctx%windows(tb%tabs(tb%n_tabs)%window)%tab_id
      tb%next_selected_tab_id = tb%selected_tab_id
   endif
   endassociate
   ! the tab bar
   bar_flags = ior(ior(ImGuiTabBarFlags_Reorderable, ImGuiTabBarFlags_AutoSelectNewTabs), &
                   ior(UI_TAB_BAR_SAVE_SETTINGS, UI_TAB_BAR_DOCK_NODE))
   bar_flags = ior(bar_flags, ior(ImGuiTabBarFlags_FittingPolicyMixed, ImGuiTabBarFlags_DrawSelectedOverline))
   if (.not. ctx%windows(host)%collapsed .and. focused) bar_flags = ior(bar_flags, UI_TAB_BAR_IS_FOCUSED)
   ctx%tab_bars(h)%id = ctx%dock%nodes(n)%id
   ctx%tab_bars(h)%separator_min_x = ctx%dock%nodes(n)%pos(1) + ctx%windows(host)%window_border_size
   ctx%tab_bars(h)%separator_max_x = ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1) - &
                                     ctx%windows(host)%window_border_size
   pressed = ui_begin_tab_bar_ex(ctx, h, bar_r, bar_flags)
   do k = 1_int32, 9_int32
      backup_cols(:, k) = ctx%style%colors(:, DOCK_STYLE_COLS(k))
   enddo
   ctx%dock%nodes(n)%visible_window = 0_int32
   do k = 1_int32, ctx%dock%nodes(n)%n_windows
      w = ctx%dock%nodes(n)%windows(k)
      if (ctx%windows(w)%last_frame_active + 1_int32 < ctx%frame_count .and. was_active) cycle
      item_flags = 0_int32
      if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_UnsavedDocument) /= 0_int32) &
         item_flags = ior(item_flags, ImGuiTabItemFlags_UnsavedDocument)
      if (iand(ctx%tab_bars(h)%flags, ImGuiTabBarFlags_NoCloseWithMiddleMouseButton) /= 0_int32) &
         item_flags = ior(item_flags, ImGuiTabItemFlags_NoCloseWithMiddleMouseButton)
      do j = 1_int32, 9_int32
         ctx%style%colors(:, DOCK_STYLE_COLS(j)) = color_u32_to_float4(ctx%windows(w)%dock_style(j))
      enddo
      tab_open = .true.
      undock = .false.
      if (ctx%windows(w)%has_close_button) then
         ! alias-ok: the name only moves (move_alloc) if a window is made meanwhile
         pressed = ui_tab_item_ex(ctx, h, ctx%windows(w)%name, item_flags, p_open=tab_open, docked_window=w, &
                                  tab_id=(ctx%windows(w)%tab_id), can_undock=can_undock(ctx, w, n), undock=undock)
      else
         ! alias-ok: the name only moves (move_alloc) if a window is made meanwhile
         pressed = ui_tab_item_ex(ctx, h, ctx%windows(w)%name, item_flags, docked_window=w, &
                                  tab_id=(ctx%windows(w)%tab_id), can_undock=can_undock(ctx, w, n), undock=undock)
      endif
      if (undock) call ui_dock_queue_undock_window(ctx%dock, w)
      if (.not. tab_open) ctx%dock%nodes(n)%want_close_tab_id = ctx%windows(w)%tab_id
      if (ctx%tab_bars(h)%visible_tab_contents_id == ctx%windows(w)%tab_id) ctx%dock%nodes(n)%visible_window = w
      ctx%windows(w)%dock_tab_item_status_flags = ctx%last_item_status
      ctx%windows(w)%dock_tab_item_rect = ctx%last_item_rect
      if (ctx%nav_window /= 0_int32) then
         if (ctx%windows(ctx%nav_window)%root == w .and. &
             iand(ctx%windows(w)%nav_layers_active_mask, 2_int32) == 0_int32) &
            ctx%windows(host)%nav_last_ids(1) = ctx%windows(w)%tab_id
      endif
   enddo
   do k = 1_int32, 9_int32
      ctx%style%colors(:, DOCK_STYLE_COLS(k)) = backup_cols(:, k)
   enddo
   if (ctx%dock%nodes(n)%visible_window /= 0_int32) then
      if (focused .or. ctx%dock%nodes(root)%visible_window == 0_int32) &
         ctx%dock%nodes(root)%visible_window = ctx%dock%nodes(n)%visible_window
   endif
   ! the close button (of the window shown)
   if (ctx%dock%nodes(n)%has_close_button) then
      enabled = .false.
      if (ctx%dock%nodes(n)%visible_window /= 0_int32) enabled = ctx%windows(ctx%dock%nodes(n)%visible_window)%has_close_button
      if (.not. enabled) then
         call ui_push_item_flag(ctx, ImGuiItemFlags_Disabled, .true.)
         call ui_push_style_color(ctx, ImGuiCol_Text, ctx%style%colors(:, ImGuiCol_Text) * &
                                  [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.4_c_float])
      endif
      if (ui_close_button(ctx, ui_get_id(ctx, '#CLOSE'), close_pos(1), close_pos(2))) then
         ctx%dock%nodes(n)%want_close_all = .true.
         do t = 1_int32, ctx%tab_bars(h)%n_tabs
            call ui_tab_bar_close_tab(ctx, h, t)
         enddo
      endif
      if (.not. enabled) then
         call ui_pop_style_color(ctx, 1_int32)
         call ui_pop_item_flag(ctx)
      endif
   endif
   ! the title bar's empty part: a click focuses the selected tab (a drag would move its window: not a docked one)
   title_bar_id = ui_get_id(ctx, '#TITLEBAR')
   if (ctx%hovered_id == 0_int32 .or. ctx%hovered_id == title_bar_id .or. ctx%active_id == title_bar_id) then
      call ui_keep_alive_id(ctx, title_bar_id)
      pressed = ui_button_behavior(ctx, title_r, title_bar_id, hovered, held, ImGuiButtonFlags_AllowOverlap)
      if (ctx%hovered_id == title_bar_id) ctx%last_item_id = title_bar_id
      if (held) then
         if (ui_is_mouse_clicked(ctx, 0_int32)) focus_tab_id = ctx%tab_bars(h)%selected_tab_id
         t = tab_find(ctx%tab_bars(h), ctx%tab_bars(h)%selected_tab_id)
         if (t /= 0_int32) then
            w = ctx%tab_bars(h)%tabs(t)%window
            if (w == 0_int32) w = host
            call start_mouse_moving_window_or_node(ctx, w, n, .false.)
         endif
      endif
   endif
   if (ctx%tab_bars(h)%next_selected_tab_id /= 0_int32) focus_tab_id = ctx%tab_bars(h)%next_selected_tab_id
   if (focus_tab_id /= 0_int32) then
      t = tab_find(ctx%tab_bars(h), focus_tab_id)
      if (t /= 0_int32) then
         w = ctx%tab_bars(h)%tabs(t)%window
         if (w /= 0_int32) then
            call ui_focus_window(ctx, w)
            if (ctx%nav_id == 0_int32) call ui_nav_init_window(ctx, w, .false.)
         endif
      endif
   endif
   call ui_end_tab_bar(ctx)
   call ui_pop_id(ctx)
   if (.not. ui_dock_is_dock_space(ctx%dock%nodes(n))) then
      ctx%windows(host)%nav_layer_current = UI_LAYER_MAIN
      ctx%windows(host)%skip_items = backup_skip
   endif
   endsubroutine dock_node_update_tab_bar

   subroutine window_menu_update(ctx, n, h)
   !< `DockNodeWindowMenuUpdate(node, tab_bar)` with `DockNodeWindowMenuHandler_Default`: the window menu below the node's
   !< title bar: with one tab, "Hide tab bar" (a check); with more, the tabs' windows as selectables (a pick selects it).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.
   integer(int32),   intent(in)    :: h   !< Its tab bar.
   integer(int32)                  :: t   !< Tab.
   integer(int32)                  :: w   !< Its window.

   if (ctx%style%window_menu_button_position == ImGuiDir_Left) then
      call ui_set_next_window_pos(ctx, (ctx%dock%nodes(n)%pos(1)), ctx%dock%nodes(n)%pos(2) + frame_height(ctx), &
                                  ImGuiCond_Always, 0.0_c_float, 0.0_c_float)
   else
      call ui_set_next_window_pos(ctx, ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1), &
                                  ctx%dock%nodes(n)%pos(2) + frame_height(ctx), ImGuiCond_Always, 1.0_c_float, 0.0_c_float)
   endif
   if (.not. ui_begin_popup(ctx, '#WindowMenu')) return
   ctx%dock%nodes(n)%is_focused = .true.
   if (ctx%tab_bars(h)%n_tabs == 1_int32) then
      if (ui_menu_item(ctx, 'Hide tab bar###HideTabBar', selected=ui_dock_is_hidden_tab_bar(ctx%dock%nodes(n)))) &
         ctx%dock%nodes(n)%want_hidden_tab_bar_toggle = .true.
   else
      do t = 1_int32, ctx%tab_bars(h)%n_tabs
         if (iand(ctx%tab_bars(h)%tabs(t)%flags, UI_TAB_ITEM_FLAGS_BUTTON) /= 0_int32) cycle
         w = ctx%tab_bars(h)%tabs(t)%window
         if (w == 0_int32) cycle ! (a node's tab bar holds its windows' tabs only)
         ! alias-ok: the name only moves (move_alloc) if a window is made meanwhile
         if (ui_selectable(ctx, ctx%windows(w)%name, selected=ctx%tab_bars(h)%tabs(t)%id == ctx%tab_bars(h)%selected_tab_id)) &
            call ui_tab_bar_queue_focus(ctx, h, t)
         call ui_same_line(ctx)
         call ui_text(ctx, '   ')
      enddo
   endif
   call ui_end_popup(ctx)
   endsubroutine window_menu_update

   function can_undock(ctx, w, n) result(yes)
   !< A docked window's tab can be pulled out: the window movable, the node not `NoUndocking`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   integer(int32),   intent(in) :: n   !< Its node.
   logical                      :: yes !< Undockable.

   yes = iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoMove) == 0_int32 .and. &
         iand(ctx%dock%nodes(n)%merged_flags, UI_DNF_NO_UNDOCKING) == 0_int32
   endfunction can_undock

   pure function color_u32_to_float4(c) result(v)
   !< `ColorConvertU32ToFloat4(in)`.
   integer(int32), intent(in) :: c    !< Packed colour (`ImU32`).
   real(c_float)              :: v(4) !< r, g, b, a.
   real(c_float)              :: s    !< 1/255.

   s = 1.0_c_float / 255.0_c_float
   v(1) = real(iand(c, 255_int32), c_float) * s
   v(2) = real(iand(ishft(c, -8), 255_int32), c_float) * s
   v(3) = real(iand(ishft(c, -16), 255_int32), c_float) * s
   v(4) = real(iand(ishft(c, -24), 255_int32), c_float) * s
   endfunction color_u32_to_float4

   subroutine calc_tab_bar_layout(ctx, pos, size, has_close, has_menu, title_r, bar_r, menu_pos, close_pos)
   !< `DockNodeCalcTabBarLayout(node, &title_rect, &tab_bar_rect, &window_menu_button_pos, &close_button_pos)`.
   type(ui_context), intent(in)  :: ctx          !< Context.
   real(c_float),    intent(in)  :: pos(2)       !< Node's position [pixels].
   real(c_float),    intent(in)  :: size(2)      !< Node's size [pixels].
   logical,          intent(in)  :: has_close    !< HasCloseButton.
   logical,          intent(in)  :: has_menu     !< HasWindowMenuButton.
   real(c_float),    intent(out) :: title_r(4)   !< Title bar.
   real(c_float),    intent(out) :: bar_r(4)     !< Tab bar.
   real(c_float),    intent(out) :: menu_pos(2)  !< Window menu button.
   real(c_float),    intent(out) :: close_pos(2) !< Close button.
   real(c_float)                 :: r(4), bsz    !< Rect, button size.

   r = [pos(1), pos(2), pos(1) + size(1), pos(2) + ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float]
   title_r = r
   r(1) = r(1) + ctx%style%window_border_size
   r(3) = r(3) - ctx%style%window_border_size
   bsz = ctx%font_size
   r(1) = r(1) + ctx%style%frame_padding(1)
   r(3) = r(3) - ctx%style%frame_padding(1)
   menu_pos = [r(1), r(2) + ctx%style%frame_padding(2)]
   close_pos = 0.0_c_float
   if (has_close) then
      close_pos = [r(3) - bsz, r(2) + ctx%style%frame_padding(2)]
      r(3) = r(3) - (bsz + ctx%style%item_inner_spacing(1))
   endif
   if (has_menu .and. ctx%style%window_menu_button_position == ImGuiDir_Left) then
      r(1) = r(1) + (bsz + ctx%style%item_inner_spacing(1))
   elseif (has_menu .and. ctx%style%window_menu_button_position == ImGuiDir_Right) then
      menu_pos = [r(3) - bsz, r(2) + ctx%style%frame_padding(2)]
      r(3) = r(3) - (bsz + ctx%style%item_inner_spacing(1))
   endif
   bar_r = r
   endsubroutine calc_tab_bar_layout

   function collapse_button(ctx, id, pos, n) result(pressed)
   !< `CollapseButton(id, pos, dock_node)`: a dock node's window menu button (the dock menu's arrow); dragged, it pulls
   !< the node's window out (`StartMouseMovingWindowOrNode`, undocking).
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: id      !< ID.
   real(c_float),    intent(in)    :: pos(2)  !< Position [pixels].
   integer(int32),   intent(in)    :: n       !< Node.
   logical                         :: pressed !< Clicked.
   real(c_float)                   :: bb(4), sz !< Rect, size.
   logical                         :: hovered, held, clipped !< State.
   integer(c_int32_t)              :: bg, tc  !< Colours.
   integer(int32)                  :: w, lw   !< Window, list's window.

   w = ctx%current_window
   sz = ctx%font_size
   bb = [pos(1), pos(2), pos(1) + sz, pos(2) + sz]
   clipped = .not. ui_item_add(ctx, bb, id)
   pressed = ui_button_behavior(ctx, bb, id, hovered, held)
   if (clipped) return
   if (held .and. hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_ButtonActive)
   elseif (hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
   else
      bg = ui_color_u32(ctx, ImGuiCol_Button)
   endif
   tc = ui_color_u32(ctx, ImGuiCol_Text)
   lw = ctx%windows(w)%dl_window
   if (hovered .or. held) call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), bg, &
                                                     0.0_c_float, 0_c_int)
   call ui_render_nav_cursor(ctx, bb, id, UI_NAV_CURSOR_COMPACT)
   call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1) + sz * 0.20_c_float, bb(2) + sz * 0.15_c_float, &
                              bb(1) + sz * 0.80_c_float, bb(2) + sz * 0.30_c_float, tc, 0.0_c_float, 0_c_int)
   call ui_dl_add_triangle_filled(ctx%windows(lw)%draw_list, bb(1) + sz * 0.20_c_float, bb(2) + sz * 0.45_c_float, &
                                  bb(1) + sz * 0.80_c_float, bb(2) + sz * 0.45_c_float, bb(1) + sz * 0.50_c_float, &
                                  bb(2) + sz * 0.85_c_float, tc)
   if (ctx%active_id == ctx%last_item_id .and. ctx%active_id /= 0_int32 .and. ui_is_mouse_dragging(ctx, 0_int32)) &
      call start_mouse_moving_window_or_node(ctx, w, n, .true.)
   endfunction collapse_button

   subroutine start_mouse_moving_window_or_node(ctx, w, n, undock)
   !< `StartMouseMovingWindowOrNode(window, node, undock)`. K2: a node is not undocked whole: its window shown is pulled
   !< out instead (it becomes the moving window, undocked by the next frame, as a tab dragged out of the bar).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: w      !< Window.
   integer(int32),   intent(in)    :: n      !< Node (0: none).
   logical,          intent(in)    :: undock !< Pull the node out.
   integer(int32)                  :: vw     !< The node's window shown.
   integer(int32)                  :: root   !< Root node.
   logical                         :: can_undock_node !< The node can be pulled out.

   can_undock_node = .false.
   vw = 0_int32
   if (undock .and. n /= 0_int32) then
      vw = ctx%dock%nodes(n)%visible_window
      if (vw /= 0_int32) then
         if (iand(ctx%windows(vw)%flags, ImGuiWindowFlags_NoMove) == 0_int32 .and. &
             iand(ctx%dock%nodes(n)%merged_flags, UI_DNF_NO_UNDOCKING) == 0_int32) then
            root = ui_dock_root(ctx%dock, n)
            can_undock_node = ctx%dock%nodes(root)%only_node_with_windows /= n .or. ctx%dock%nodes(root)%central_node /= 0_int32
         endif
      endif
   endif
   if (can_undock_node .and. ui_is_mouse_dragging(ctx, 0_int32)) then
      call ui_dock_queue_undock_window(ctx%dock, vw) ! K2: its window, not the node
      ctx%moving_window = vw
      call ui_set_active_id(ctx, (ctx%windows(vw)%move_id), vw)
      ctx%active_id_no_clear_on_focus_loss = .true.
      ctx%active_id_using_all_keys = .true.
   elseif (.not. can_undock_node .and. (ui_is_mouse_clicked(ctx, 0_int32) .or. ui_is_mouse_dragging(ctx, 0_int32)) .and. &
           ctx%moving_window /= w) then
      call ui_start_mouse_moving_window(ctx, w)
   endif
   endsubroutine start_mouse_moving_window_or_node

   pure function dock_order_cmp(ctx, a, b) result(d)
   !< `TabItemComparerByDockOrder`: by dock order (-1 last), then by Begin order.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: a   !< Window of the left tab.
   integer(int32),   intent(in) :: b   !< Window of the right tab.
   integer(int32)               :: d   !< Sign.
   integer(int32)               :: oa  !< Order of a.
   integer(int32)               :: ob  !< Order of b.

   oa = ctx%windows(a)%dock_order
   ob = ctx%windows(b)%dock_order
   if (oa == -1_int32) oa = huge(1_int32)
   if (ob == -1_int32) ob = huge(1_int32)
   d = 0_int32
   if (oa /= ob) then
      d = merge(-1_int32, 1_int32, oa < ob)
      return
   endif
   d = ctx%windows(a)%begin_order_within_context - ctx%windows(b)%begin_order_within_context
   endfunction dock_order_cmp

   ! the tree: split, merge, positions and sizes, splitters

   subroutine dock_node_tree_split(ctx, parent, axis, inheritor, ratio, new_node)
   !< `DockNodeTreeSplit(ctx, parent_node, split_axis, split_inheritor_child_idx, split_ratio, new_node)`: the parent
   !< becomes a split node of two children; the inheritor (child `inheritor`, 0 or 1) takes its windows and flags.
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32),   intent(in)    :: parent    !< Node split.
   integer(int32),   intent(in)    :: axis      !< 0 x, 1 y.
   integer(int32),   intent(in)    :: inheritor !< The child that inherits (0 or 1).
   real(c_float),    intent(in)    :: ratio     !< Part of the first child.
   integer(int32),   intent(in)    :: new_node  !< A node to use as the other child (0: new).
   integer(int32)                  :: c0, c1    !< Children.
   integer(int32)                  :: ci        !< Inheritor.
   real(c_float)                   :: avail     !< Size available along the axis.
   integer(int32)                  :: k         !< Axis index.

   if (new_node /= 0_int32 .and. inheritor /= 0_int32) then
      c0 = new_node
   else
      c0 = dock_context_add_node(ctx, 0_int32)
   endif
   ctx%dock%nodes(c0)%parent = parent
   if (new_node /= 0_int32 .and. inheritor /= 1_int32) then
      c1 = new_node
   else
      c1 = dock_context_add_node(ctx, 0_int32)
   endif
   ctx%dock%nodes(c1)%parent = parent
   ci = merge(c0, c1, inheritor == 0_int32)
   call dock_node_move_child_nodes(ctx, ci, parent)
   ctx%dock%nodes(parent)%child = [c0, c1]
   ctx%dock%nodes(ctx%dock%nodes(parent)%child(inheritor + 1_int32))%visible_window = ctx%dock%nodes(parent)%visible_window
   ctx%dock%nodes(parent)%split_axis = axis
   ctx%dock%nodes(parent)%visible_window = 0_int32
   ctx%dock%nodes(parent)%authority_for_pos = UI_AUTH_DOCK_NODE
   ctx%dock%nodes(parent)%authority_for_size = UI_AUTH_DOCK_NODE
   k = axis + 1_int32
   avail = ctx%dock%nodes(parent)%size(k) - ctx%style%docking_separator_size
   avail = im_max(avail, ctx%style%window_min_size(k) * 2.0_c_float)
   ctx%dock%nodes(c0)%size_ref = ctx%dock%nodes(parent)%size
   ctx%dock%nodes(c1)%size_ref = ctx%dock%nodes(parent)%size
   ctx%dock%nodes(c0)%size_ref(k) = im_trunc(avail * ratio)
   ctx%dock%nodes(c1)%size_ref(k) = im_trunc(avail - ctx%dock%nodes(c0)%size_ref(k))
   call dock_node_move_windows(ctx, (ctx%dock%nodes(parent)%child(inheritor + 1_int32)), parent)
   call settings_rename_node_references(ctx, (ctx%dock%nodes(parent)%id), &
                                        (ctx%dock%nodes(ctx%dock%nodes(parent)%child(inheritor + 1_int32))%id))
   call update_has_central_node_child(ctx, ui_dock_root(ctx%dock, parent))
   call dock_node_tree_update_pos_size(ctx, parent, (ctx%dock%nodes(parent)%pos), (ctx%dock%nodes(parent)%size), 0_int32)
   ctx%dock%nodes(c0)%shared_flags = ctx%dock%nodes(parent)%shared_flags
   ctx%dock%nodes(c1)%shared_flags = ctx%dock%nodes(parent)%shared_flags
   ctx%dock%nodes(ci)%local_flags = iand(ctx%dock%nodes(parent)%local_flags, UI_DNF_LOCAL_TRANSFER_MASK)
   ctx%dock%nodes(parent)%local_flags = iand(ctx%dock%nodes(parent)%local_flags, not(UI_DNF_LOCAL_TRANSFER_MASK))
   call ui_dock_update_merged_flags(ctx%dock%nodes(c0))
   call ui_dock_update_merged_flags(ctx%dock%nodes(c1))
   call ui_dock_update_merged_flags(ctx%dock%nodes(parent))
   if (ui_dock_is_central(ctx%dock%nodes(ci))) ctx%dock%nodes(ui_dock_root(ctx%dock, parent))%central_node = ci
   endsubroutine dock_node_tree_split

   subroutine dock_node_tree_merge(ctx, parent, lead)
   !< `DockNodeTreeMerge(ctx, parent_node, merge_lead_child)`: the two children merged back into the parent.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: parent !< Split node.
   integer(int32),   intent(in)    :: lead   !< The child whose children (if split) the parent takes.
   integer(int32)                  :: c0, c1 !< Children.
   real(c_float)                   :: backup(2) !< SizeRef kept.
   integer(int32)                  :: lf     !< Local flags.

   c0 = ctx%dock%nodes(parent)%child(1)
   c1 = ctx%dock%nodes(parent)%child(2)
   backup = ctx%dock%nodes(parent)%size_ref
   call dock_node_move_child_nodes(ctx, parent, lead)
   if (c0 /= 0_int32) then
      call dock_node_move_windows(ctx, parent, c0)
      call settings_rename_node_references(ctx, (ctx%dock%nodes(c0)%id), (ctx%dock%nodes(parent)%id))
   endif
   if (c1 /= 0_int32) then
      call dock_node_move_windows(ctx, parent, c1)
      call settings_rename_node_references(ctx, (ctx%dock%nodes(c1)%id), (ctx%dock%nodes(parent)%id))
   endif
   call dock_node_apply_pos_size_to_windows(ctx, parent)
   ctx%dock%nodes(parent)%authority_for_pos = UI_AUTH_AUTO
   ctx%dock%nodes(parent)%authority_for_size = UI_AUTH_AUTO
   ctx%dock%nodes(parent)%authority_for_viewport = UI_AUTH_AUTO
   ctx%dock%nodes(parent)%visible_window = ctx%dock%nodes(lead)%visible_window
   ctx%dock%nodes(parent)%size_ref = backup
   lf = iand(ctx%dock%nodes(parent)%local_flags, not(UI_DNF_LOCAL_TRANSFER_MASK))
   if (c0 /= 0_int32) lf = ior(lf, iand(ctx%dock%nodes(c0)%local_flags, UI_DNF_LOCAL_TRANSFER_MASK))
   if (c1 /= 0_int32) lf = ior(lf, iand(ctx%dock%nodes(c1)%local_flags, UI_DNF_LOCAL_TRANSFER_MASK))
   ctx%dock%nodes(parent)%local_flags = lf
   ctx%dock%nodes(parent)%local_flags_in_windows = 0_int32
   if (c0 /= 0_int32) ctx%dock%nodes(parent)%local_flags_in_windows = ctx%dock%nodes(c0)%local_flags_in_windows
   if (c1 /= 0_int32) ctx%dock%nodes(parent)%local_flags_in_windows = &
      ior(ctx%dock%nodes(parent)%local_flags_in_windows, ctx%dock%nodes(c1)%local_flags_in_windows)
   call ui_dock_update_merged_flags(ctx%dock%nodes(parent))
   if (c0 /= 0_int32) call dock_context_delete_node(ctx, c0)
   if (c1 /= 0_int32) call dock_context_delete_node(ctx, c1)
   endsubroutine dock_node_tree_merge

   recursive subroutine dock_node_tree_update_pos_size(ctx, n, pos, size, only)
   !< `DockNodeTreeUpdatePosSize(node, pos, size, only_write_to_single_node)`: the positions and sizes down the tree
   !< (depth first): the first `WindowMinSize` shared evenly, a size locked by a splitter kept, a node with the central
   !< node taking what the other's `SizeRef` leaves, else the `SizeRef`s' ratio.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: n       !< Node.
   real(c_float),    intent(in)    :: pos(2)  !< Position [pixels].
   real(c_float),    intent(in)    :: size(2) !< Size [pixels].
   integer(int32),   intent(in)    :: only    !< Write to this node only (0: all).
   integer(int32)                  :: c0, c1  !< Children.
   integer(int32)                  :: k       !< Axis index.
   real(c_float)                   :: p0(2), p1(2), s0(2), s1(2) !< Children's positions, sizes.
   real(c_float)                   :: spacing, avail, min_each, ratio !< Size allocation.
   logical                         :: t0, t1, v0, v1 !< Toward the single node, visible.

   if (only == 0_int32 .or. only == n) then
      ctx%dock%nodes(n)%pos = pos
      ctx%dock%nodes(n)%size = size
   endif
   if (ui_dock_is_leaf(ctx%dock%nodes(n))) return
   c0 = ctx%dock%nodes(n)%child(1)
   c1 = ctx%dock%nodes(n)%child(2)
   p0 = pos
   p1 = pos
   s0 = size
   s1 = size
   t0 = .false.
   t1 = .false.
   if (only /= 0_int32) then
      t0 = node_is_in_hierarchy_of(ctx, only, c0)
      t1 = node_is_in_hierarchy_of(ctx, only, c1)
   endif
   v0 = ctx%dock%nodes(c0)%is_visible .or. t0
   v1 = ctx%dock%nodes(c1)%is_visible .or. t1
   if (v0 .and. v1) then
      spacing = ctx%style%docking_separator_size
      k = ctx%dock%nodes(n)%split_axis + 1_int32
      avail = im_max(size(k) - spacing, 0.0_c_float)
      min_each = im_trunc(im_min(avail, ctx%style%window_min_size(k) * 2.0_c_float) * 0.5_c_float)
      associate(n0 => ctx%dock%nodes(c0), n1 => ctx%dock%nodes(c1))
      if (n0%want_lock_size_once .and. .not. n1%want_lock_size_once) then
         s0(k) = im_min(avail - 1.0_c_float, n0%size(k))
         n0%size_ref(k) = s0(k)
         s1(k) = avail - s0(k)
         n1%size_ref(k) = s1(k)
      elseif (n1%want_lock_size_once .and. .not. n0%want_lock_size_once) then
         s1(k) = im_min(avail - 1.0_c_float, n1%size(k))
         n1%size_ref(k) = s1(k)
         s0(k) = avail - s1(k)
         n0%size_ref(k) = s0(k)
      elseif (n0%want_lock_size_once .and. n1%want_lock_size_once) then
         ratio = s0(k) / (s0(k) + s1(k))
         s0(k) = im_trunc(avail * ratio)
         n0%size_ref(k) = s0(k)
         s1(k) = avail - s0(k)
         n1%size_ref(k) = s1(k)
      elseif (n0%size_ref(k) /= 0.0_c_float .and. n1%has_central_node_child) then
         s0(k) = im_min(avail - min_each, n0%size_ref(k))
         s1(k) = avail - s0(k)
      elseif (n1%size_ref(k) /= 0.0_c_float .and. n0%has_central_node_child) then
         s1(k) = im_min(avail - min_each, n1%size_ref(k))
         s0(k) = avail - s1(k)
      else
         ratio = n0%size_ref(k) / (n0%size_ref(k) + n1%size_ref(k))
         s0(k) = im_max(min_each, im_trunc(avail * ratio + 0.5_c_float))
         s1(k) = avail - s0(k)
      endif
      endassociate
      p1(k) = p1(k) + (spacing + s0(k))
   endif
   if (only == 0_int32) then
      ctx%dock%nodes(c0)%want_lock_size_once = .false.
      ctx%dock%nodes(c1)%want_lock_size_once = .false.
   endif
   if (only /= 0_int32) then
      if (t0) call dock_node_tree_update_pos_size(ctx, c0, p0, s0, only)
      if (t1) call dock_node_tree_update_pos_size(ctx, c1, p1, s1, only)
   else
      if (ctx%dock%nodes(c0)%is_visible) call dock_node_tree_update_pos_size(ctx, c0, p0, s0, 0_int32)
      if (ctx%dock%nodes(c1)%is_visible) call dock_node_tree_update_pos_size(ctx, c1, p1, s1, 0_int32)
   endif
   endsubroutine dock_node_tree_update_pos_size

   recursive subroutine find_touching(ctx, n, axis, side, list, cnt)
   !< `DockNodeTreeUpdateSplitterFindTouchingNode(node, axis, side, &touching_nodes)`.
   type(ui_context), intent(in)    :: ctx     !< Context.
   integer(int32),   intent(in)    :: n       !< Node.
   integer(int32),   intent(in)    :: axis    !< 0 x, 1 y.
   integer(int32),   intent(in)    :: side    !< 0 or 1.
   integer(int32),   intent(inout) :: list(:) !< Leaves touching.
   integer(int32),   intent(inout) :: cnt     !< Leaves.
   integer(int32)                  :: c0, c1  !< Children.

   if (ui_dock_is_leaf(ctx%dock%nodes(n))) then
      if (cnt < size(list, kind=int32)) then
         cnt = cnt + 1_int32
         list(cnt) = n
      endif
      return
   endif
   c0 = ctx%dock%nodes(n)%child(1)
   c1 = ctx%dock%nodes(n)%child(2)
   if (ctx%dock%nodes(c0)%is_visible) then
      if (ctx%dock%nodes(n)%split_axis /= axis .or. side == 0_int32 .or. .not. ctx%dock%nodes(c1)%is_visible) &
         call find_touching(ctx, c0, axis, side, list, cnt)
   endif
   if (ctx%dock%nodes(c1)%is_visible) then
      if (ctx%dock%nodes(n)%split_axis /= axis .or. side == 1_int32 .or. .not. ctx%dock%nodes(c0)%is_visible) &
         call find_touching(ctx, c1, axis, side, list, cnt)
   endif
   endsubroutine find_touching

   recursive subroutine dock_node_tree_update_splitter(ctx, n)
   !< `DockNodeTreeUpdateSplitter(node)`: the splitter between two visible children (`SplitterBehavior`, its limits
   !< from the leaves touching it), the nodes beyond them locked to their size; depth first.
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32),   intent(in)    :: n         !< Node.
   integer(int32)                  :: c0, c1    !< Children.
   integer(int32)                  :: axis, k   !< Axis, its index.
   integer(int32)                  :: mf        !< Both children's merged flags.
   integer(int32)                  :: no_resize !< NoResizeX or NoResizeY.
   integer(int32)                  :: sid       !< Splitter ID.
   integer(int32)                  :: side, j   !< Side, counter.
   integer(int32)                  :: tn, ptn   !< Touching node, walker.
   integer(int32)                  :: touch(64, 2) !< Leaves touching each side.
   integer(int32)                  :: ntouch(2) !< Their counts.
   real(c_float)                   :: bb(4)     !< Splitter rect.
   real(c_float)                   :: min_size, lim(2), cur0, cur1, min0, min1 !< Limits, sizes.
   real(c_float)                   :: r(4)      !< A node's rect.
   logical                         :: held      !< Splitter held.

   if (ui_dock_is_leaf(ctx%dock%nodes(n))) return
   c0 = ctx%dock%nodes(n)%child(1)
   c1 = ctx%dock%nodes(n)%child(2)
   if (ctx%dock%nodes(c0)%is_visible .and. ctx%dock%nodes(c1)%is_visible) then
      axis = ctx%dock%nodes(n)%split_axis
      k = axis + 1_int32
      bb(1:2) = ctx%dock%nodes(c0)%pos
      bb(3:4) = ctx%dock%nodes(c1)%pos
      bb(k) = bb(k) + ctx%dock%nodes(c0)%size(k)
      bb(2_int32 + 3_int32 - k) = bb(2_int32 + 3_int32 - k) + ctx%dock%nodes(c1)%size(3_int32 - k)
      mf = ior(ctx%dock%nodes(c0)%merged_flags, ctx%dock%nodes(c1)%merged_flags)
      no_resize = merge(UI_DNF_NO_RESIZE_X, UI_DNF_NO_RESIZE_Y, axis == 0_int32)
      if (iand(mf, UI_DNF_NO_RESIZE) /= 0_int32 .or. iand(mf, no_resize) /= 0_int32) then
         call ui_dl_add_rect_filled(ctx%windows(ctx%current_window)%draw_list, bb(1), bb(2), bb(3), bb(4), &
                                    ui_color_u32(ctx, ImGuiCol_Separator), ctx%style%frame_rounding, 0_c_int)
      else
         call ui_push_id_int(ctx, (ctx%dock%nodes(n)%id))
         ntouch = 0_int32
         min_size = ctx%style%window_min_size(k)
         lim(1) = ctx%dock%nodes(c0)%pos(k) + min_size
         lim(2) = ctx%dock%nodes(c1)%pos(k) + ctx%dock%nodes(c1)%size(k) - min_size
         sid = ui_get_id(ctx, '##Splitter')
         if (ctx%active_id == sid) then
            call find_touching(ctx, c0, axis, 1_int32, touch(:, 1), ntouch(1))
            call find_touching(ctx, c1, axis, 0_int32, touch(:, 2), ntouch(2))
            do j = 1_int32, ntouch(1)
               r = ui_dock_rect(ctx%dock%nodes(touch(j, 1)))
               lim(1) = im_max(lim(1), r(k) + min_size)
            enddo
            do j = 1_int32, ntouch(2)
               r = ui_dock_rect(ctx%dock%nodes(touch(j, 2)))
               lim(2) = im_min(lim(2), r(k + 2_int32) - min_size)
            enddo
         endif
         cur0 = ctx%dock%nodes(c0)%size(k)
         cur1 = ctx%dock%nodes(c1)%size(k)
         min0 = lim(1) - ctx%dock%nodes(c0)%pos(k)
         min1 = ctx%dock%nodes(c1)%pos(k) + ctx%dock%nodes(c1)%size(k) - lim(2)
         held = ui_splitter_behavior(ctx, bb, ui_get_id(ctx, '##Splitter'), axis, cur0, cur1, min0, min1, &
                                     ctx%windows_border_hover_padding, RESIZE_FEEDBACK_TIMER, &
                                     ui_color_u32(ctx, ImGuiCol_WindowBg))
         if (held) then
            if (ntouch(1) > 0_int32 .and. ntouch(2) > 0_int32) then
               ctx%dock%nodes(c0)%size(k) = cur0
               ctx%dock%nodes(c0)%size_ref(k) = cur0
               ctx%dock%nodes(c1)%pos(k) = ctx%dock%nodes(c1)%pos(k) - (cur1 - ctx%dock%nodes(c1)%size(k))
               ctx%dock%nodes(c1)%size(k) = cur1
               ctx%dock%nodes(c1)%size_ref(k) = cur1
               do side = 1_int32, 2_int32
                  do j = 1_int32, ntouch(side)
                     tn = touch(j, side)
                     do while (ctx%dock%nodes(tn)%parent /= n)
                        ptn = ctx%dock%nodes(tn)%parent
                        if (ctx%dock%nodes(ptn)%split_axis == axis) &
                           ctx%dock%nodes(ctx%dock%nodes(ptn)%child(side))%want_lock_size_once = .true.
                        tn = ptn
                     enddo
                  enddo
               enddo
               call dock_node_tree_update_pos_size(ctx, c0, (ctx%dock%nodes(c0)%pos), (ctx%dock%nodes(c0)%size), 0_int32)
               call dock_node_tree_update_pos_size(ctx, c1, (ctx%dock%nodes(c1)%pos), (ctx%dock%nodes(c1)%size), 0_int32)
               call mark_ini_dirty(ctx)
            endif
         endif
         call ui_pop_id(ctx)
      endif
   endif
   if (ctx%dock%nodes(c0)%is_visible) call dock_node_tree_update_splitter(ctx, c0)
   if (ctx%dock%nodes(c1)%is_visible) call dock_node_tree_update_splitter(ctx, c1)
   endsubroutine dock_node_tree_update_splitter

   recursive function find_fallback_leaf(ctx, n) result(leaf)
   !< `DockNodeTreeFindFallbackLeafNode(node)`.
   type(ui_context), intent(in) :: ctx  !< Context.
   integer(int32),   intent(in) :: n    !< Node.
   integer(int32)               :: leaf !< Leaf (0: none).

   if (ui_dock_is_leaf(ctx%dock%nodes(n))) then
      leaf = n
      return
   endif
   leaf = find_fallback_leaf(ctx, (ctx%dock%nodes(n)%child(1)))
   if (leaf /= 0_int32) return
   leaf = find_fallback_leaf(ctx, (ctx%dock%nodes(n)%child(2)))
   endfunction find_fallback_leaf

   recursive function find_visible_node_by_pos(ctx, n, x, y) result(found)
   !< `DockNodeTreeFindVisibleNodeByPos(node, pos)`: the leaf shown under a point (a split node: its splitter).
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: n     !< Node.
   real(c_float),    intent(in) :: x     !< Abscissa.
   real(c_float),    intent(in) :: y     !< Ordinate.
   integer(int32)               :: found !< Node (0: none).

   found = 0_int32
   if (.not. ctx%dock%nodes(n)%is_visible) return
   if (.not. rect_contains(ui_dock_rect(ctx%dock%nodes(n)), x, y)) return
   if (ui_dock_is_leaf(ctx%dock%nodes(n))) then
      found = n
      return
   endif
   found = find_visible_node_by_pos(ctx, (ctx%dock%nodes(n)%child(1)), x, y)
   if (found /= 0_int32) return
   found = find_visible_node_by_pos(ctx, (ctx%dock%nodes(n)%child(2)), x, y)
   if (found /= 0_int32) return
   found = n
   endfunction find_visible_node_by_pos

   ! the windows docked

   subroutine set_window_dock(ctx, w, dock_id, cond)
   !< `SetWindowDock(window, dock_id, cond)`: a split node's ID sends the window to its root's central (or last focused)
   !< node.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: w       !< Window.
   integer(int32),   intent(in)    :: dock_id !< Node ID.
   integer(int32),   intent(in)    :: cond    !< ImGuiCond.
   integer(int32)                  :: id      !< ID used.
   integer(int32)                  :: n       !< Node.

   if (cond /= 0_int32 .and. iand(ctx%windows(w)%set_dock_allow, cond) == 0_int32) return
   ctx%windows(w)%set_dock_allow = iand(ctx%windows(w)%set_dock_allow, &
                                        not(ior(ior(ImGuiCond_Once, ImGuiCond_FirstUseEver), ImGuiCond_Appearing)))
   if (ctx%windows(w)%dock_id == dock_id) return
   id = dock_id
   n = ui_dock_find_node(ctx%dock, id)
   if (n /= 0_int32) then
      if (ui_dock_is_split(ctx%dock%nodes(n))) then
         n = ui_dock_root(ctx%dock, n)
         if (ctx%dock%nodes(n)%central_node /= 0_int32) then
            id = ctx%dock%nodes(ctx%dock%nodes(n)%central_node)%id
         else
            id = ctx%dock%nodes(n)%last_focused_node_id
         endif
      endif
   endif
   if (ctx%windows(w)%dock_id == id) return
   if (ctx%windows(w)%dock_node /= 0_int32) call dock_node_remove_window(ctx, (ctx%windows(w)%dock_node), w, 0_int32)
   ctx%windows(w)%dock_id = id
   endsubroutine set_window_dock

   function bind_node_to_window(ctx, w) result(n)
   !< `DockContextBindNodeToWindow(ctx, window)`: the window added to the node of its dock ID (a node hidden so far
   !< given its position and size from its first visible ancestor). K2: no node of that ID: the window floats (Dear
   !< ImGui makes a floating node).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32)                  :: n   !< Node (0: none).
   integer(int32)                  :: a   !< Ancestor.
   logical                         :: was_visible !< The node was visible.

   n = ui_dock_find_node(ctx%dock, ctx%windows(w)%dock_id)
   if (n /= 0_int32) then
      if (ui_dock_is_split(ctx%dock%nodes(n))) then
         call process_undock_window(ctx, w, .true.)
         n = 0_int32
         return
      endif
   endif
   if (n == 0_int32) then ! K2
      ctx%windows(w)%dock_id = 0_int32
      return
   endif
   if (.not. ctx%dock%nodes(n)%is_visible) then
      a = n
      do while (.not. ctx%dock%nodes(a)%is_visible .and. ctx%dock%nodes(a)%parent /= 0_int32)
         a = ctx%dock%nodes(a)%parent
      enddo
      call update_has_central_node_child(ctx, ui_dock_root(ctx%dock, a))
      call dock_node_tree_update_pos_size(ctx, a, (ctx%dock%nodes(a)%pos), (ctx%dock%nodes(a)%size), n)
   endif
   was_visible = ctx%dock%nodes(n)%is_visible
   call dock_node_add_window(ctx, n, w, .true.)
   ctx%dock%nodes(n)%is_visible = was_visible
   endfunction bind_node_to_window

   subroutine begin_docked(ctx, w)
   !< `BeginDocked(window, p_open)`: the window bound to its node; shown in it when the node's host is up (its flags a
   !< child's without resize, its title bar height kept, its node's position and size as the next window's), else
   !< undocked when its dock space is gone or was begun after it.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window.
   integer(int32)                  :: n    !< Node.
   logical                         :: want_undock !< Undock it.

   if (ctx%windows(w)%is_fallback_window .and. .not. ctx%windows(w)%was_active) then
      call hide_window_during_host_creation(ctx, w)
      return
   endif
   want_undock = iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoDocking) /= 0_int32
   if (iand(ctx%nw_has, UI_NWD_HAS_POS) /= 0_int32 .and. iand(ctx%windows(w)%set_pos_allow, ctx%nw_pos_cond) /= 0_int32 &
       .and. ctx%nw_pos_undock) want_undock = .true.
   if (want_undock) then
      call process_undock_window(ctx, w, .true.)
      return
   endif
   n = ctx%windows(w)%dock_node
   if (ctx%windows(w)%dock_id /= 0_int32 .and. n == 0_int32) then
      n = bind_node_to_window(ctx, w)
      if (n == 0_int32) return
   endif
   if (ctx%dock%nodes(n)%last_frame_alive < ctx%frame_count) then
      if (ctx%dock%nodes(ui_dock_root(ctx%dock, n))%last_frame_alive < ctx%frame_count) then
         call process_undock_window(ctx, w, .true.)
      else
         ctx%windows(w)%dock_is_active = .true.
      endif
      return
   endif
   call store_dock_style(ctx, w)
   if (ctx%dock%nodes(n)%host_window == 0_int32) then
      if (ctx%dock%nodes(n)%state == UI_DNS_HIDDEN_RESIZING) ctx%windows(w)%dock_is_active = .true.
      if (ctx%dock%nodes(n)%n_windows > 1_int32 .and. ctx%windows(w)%appearing) &
         call hide_window_during_host_creation(ctx, w)
      return
   endif
   ctx%dock%nodes(n)%state = UI_DNS_VISIBLE
   if (iand(ctx%dock%nodes(n)%merged_flags, UI_DNF_KEEP_ALIVE_ONLY) == 0_int32 .and. &
       ctx%windows(w)%begin_order_within_context < &
       ctx%windows(ctx%dock%nodes(n)%host_window)%begin_order_within_context) then
      call process_undock_window(ctx, w, .true.)
      return
   endif
   call ui_set_next_window_pos(ctx, (ctx%dock%nodes(n)%pos(1)), (ctx%dock%nodes(n)%pos(2)))
   call ui_set_next_window_size(ctx, (ctx%dock%nodes(n)%size(1)), (ctx%dock%nodes(n)%size(2)))
   ctx%nw_pos_undock = .false.
   ctx%windows(w)%dock_is_active = .true.
   ctx%windows(w)%dock_node_is_visible = .true.
   ctx%windows(w)%dock_tab_is_visible = .false.
   if (iand(ctx%dock%nodes(n)%merged_flags, UI_DNF_KEEP_ALIVE_ONLY) /= 0_int32) return
   if (ctx%dock%nodes(n)%visible_window == w) ctx%windows(w)%dock_tab_is_visible = .true.
   ctx%windows(w)%flags = ior(ctx%windows(w)%flags, ior(ImGuiWindowFlags_ChildWindow, ImGuiWindowFlags_NoResize))
   ctx%windows(w)%child_flags = ior(ctx%windows(w)%child_flags, ImGuiChildFlags_AlwaysUseWindowPadding)
   if (ui_dock_is_hidden_tab_bar(ctx%dock%nodes(n)) .or. ui_dock_is_no_tab_bar(ctx%dock%nodes(n))) then
      ctx%windows(w)%flags = ior(ctx%windows(w)%flags, ImGuiWindowFlags_NoTitleBar)
   else
      ctx%windows(w)%flags = iand(ctx%windows(w)%flags, not(ImGuiWindowFlags_NoTitleBar))
   endif
   if (ctx%dock%nodes(n)%tab_bar /= 0_int32 .and. ctx%windows(w)%was_active) &
      ctx%windows(w)%dock_order = tab_order(ctx, w)
   if (ctx%dock%nodes(n)%want_close_all .or. ctx%dock%nodes(n)%want_close_tab_id == ctx%windows(w)%tab_id) &
      ctx%dock_close_request = .true.
   ctx%windows(w)%child_id = ui_window_get_id(ctx%windows(ctx%dock%nodes(n)%host_window), ctx%windows(w)%name)
   endsubroutine begin_docked

   pure function tab_order(ctx, w) result(order)
   !< `DockNodeGetTabOrder(window)`: its tab's index in its node's tab bar (0-based, -1: none).
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: w     !< Window.
   integer(int32)               :: order !< Order.
   integer(int32)               :: h     !< Tab bar.

   order = -1_int32
   h = ctx%dock%nodes(ctx%windows(w)%dock_node)%tab_bar
   if (h == 0_int32) return
   order = tab_find(ctx%tab_bars(h), ctx%windows(w)%tab_id) - 1_int32
   endfunction tab_order

   subroutine end_docked(ctx, w)
   !< `End()`'s docking part: a docked window's contents reported to its host (for its auto-resize).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window.
   integer(int32)                  :: host !< Host window.

   host = ctx%dock%nodes(ctx%windows(w)%dock_node)%host_window
   if (host == 0_int32) return
   ctx%windows(host)%cursor_max_pos = ctx%windows(w)%cursor_max_pos + ctx%windows(w)%window_padding - &
                                      ctx%windows(host)%window_padding
   endsubroutine end_docked

   ! the drops

   subroutine begin_dockable_drag_drop_source(ctx, w)
   !< `BeginDockableDragDropSource(window)`: the window moved by its title bar (the click within the frame height of its
   !< top) a drag and drop source of type `_IMWINDOW`, its handle the payload.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window moved (the current one).
   integer(int32)                  :: r    !< Its root in the dock tree.
   integer(int32)                  :: f    !< Flags.
   logical                         :: is_drag_docking !< Dragged by its title bar.
   logical                         :: ok   !< Payload accepted.

   if (ctx%config_docking_with_shift .neqv. ctx%io%key_shift) return
   ctx%last_item_id = ctx%windows(w)%move_id
   r = root_dock_tree(ctx, w)
   is_drag_docking = ctx%config_docking_with_shift
   if (.not. is_drag_docking) is_drag_docking = ctx%active_id_click_offset(1) >= 0.0_c_float .and. &
      ctx%active_id_click_offset(2) >= 0.0_c_float .and. ctx%active_id_click_offset(1) < ctx%windows(r)%size_full(1) .and. &
      ctx%active_id_click_offset(2) < frame_height(ctx)
   f = ior(ior(ior(ior(ImGuiDragDropFlags_SourceNoPreviewTooltip, ImGuiDragDropFlags_SourceNoHoldToOpenOthers), &
                   ImGuiDragDropFlags_PayloadAutoExpire), ImGuiDragDropFlags_PayloadNoCrossContext), &
           ImGuiDragDropFlags_PayloadNoCrossProcess)
   if (.not. is_drag_docking) return
   if (.not. ui_begin_drag_drop_source(ctx, f)) return
   ok = ui_set_drag_drop_payload(ctx, PAYLOAD_WINDOW, transfer(r, [0_int8]))
   call ui_end_drag_drop_source(ctx)
   call store_dock_style(ctx, r) ! the docking preview draws its tab in its colours
   endsubroutine begin_dockable_drag_drop_source

   subroutine store_dock_style(ctx, w)
   !< `StoreDockStyleForWindow(window)`: the tab colours of the style kept with the window.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32)                  :: k   !< Colour.

   do k = 1_int32, 9_int32
      ctx%windows(w)%dock_style(k) = ui_color_convert_u32(ctx%style%colors(:, DOCK_STYLE_COLS(k)))
   enddo
   endsubroutine store_dock_style

   pure function payload_window_of(ctx) result(w)
   !< The window of the payload dragged (`*(ImGuiWindow**)payload->Data`), 0 when it is not a window's.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32)               :: w   !< Window.

   w = 0_int32
   if (ctx%dd_payload_data_frame_count == -1_int32) return
   if (trim(ctx%dd_payload_data_type) /= PAYLOAD_WINDOW) return
   if (ctx%dd_payload_data_size /= 4_int32) return
   w = transfer(ctx%dd_payload_data(1:4), w)
   endfunction payload_window_of

   function is_drop_allowed(ctx, host, payload) result(yes)
   !< `DockNodeIsDropAllowed(host_window, root_payload)` for a window (no window classes): not into a dock space begun
   !< after the window, nor a window begun inside a popup.
   type(ui_context), intent(in) :: ctx     !< Context.
   integer(int32),   intent(in) :: host    !< Host window.
   integer(int32),   intent(in) :: payload !< Window dragged.
   logical                      :: yes     !< Allowed.
   integer(int32)               :: i       !< Popup.

   yes = .false.
   if (ctx%windows(host)%dock_node_as_host /= 0_int32) then
      if (ui_dock_is_dock_space(ctx%dock%nodes(ctx%windows(host)%dock_node_as_host)) .and. &
          ctx%windows(payload)%begin_order_within_context < ctx%windows(host)%begin_order_within_context) return
   endif
   do i = ctx%n_open_popups, 1_int32, -1_int32
      if (ctx%open_popups(i)%window /= 0_int32) then
         if (ui_is_window_within_begin_stack_of(ctx, payload, ctx%open_popups(i)%window)) return
      endif
   enddo
   yes = .true.
   endfunction is_drop_allowed

   subroutine begin_dockable_drag_drop_target(ctx, host)
   !< `BeginDockableDragDropTarget(host_window)` for a dock space's host: the node under the mouse, its drop rectangles
   !< (and the root's outer ones) drawn, the dock queued on the release over one.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: host  !< Host window (the current one).
   integer(int32)                  :: payload !< Window dragged.
   integer(int32)                  :: n     !< Node under the mouse.
   integer(int32)                  :: rr    !< Its root.
   real(c_float)                   :: er(4) !< Explicit target rect.
   logical                         :: explicit !< The mouse over the explicit target.
   logical                         :: use_outer !< The outer data chosen.
   type(preview_data)              :: inner, outer !< Previews.
   type(ui_dock_request)           :: req   !< Dock request.

   if (.not. ctx%drag_drop_active) return
   if (.not. ui_begin_drag_drop_target_custom(ctx, ui_window_rect(ctx%windows(host)), ctx%windows(host)%id)) return
   payload = payload_window_of(ctx)
   if (payload == 0_int32) then
      call ui_end_drag_drop_target(ctx)
      return
   endif
   if (.not. is_drop_allowed(ctx, host, payload)) then
      call ui_end_drag_drop_target(ctx)
      return
   endif
   if (ui_accept_drag_drop_payload(ctx, PAYLOAD_WINDOW, ior(ImGuiDragDropFlags_AcceptBeforeDelivery, &
                                                           ImGuiDragDropFlags_AcceptNoDrawDefaultRect))) then
      n = 0_int32
      if (ctx%windows(host)%dock_node_as_host /= 0_int32) then
         n = find_visible_node_by_pos(ctx, (ctx%windows(host)%dock_node_as_host), (ctx%io%mouse_pos(1)), (ctx%io%mouse_pos(2)))
         if (n /= 0_int32) then
            if (ui_dock_is_dock_space(ctx%dock%nodes(n)) .and. ctx%dock%nodes(n)%parent == 0_int32) then
               if (ctx%dock%nodes(n)%central_node /= 0_int32 .and. ui_dock_is_leaf(ctx%dock%nodes(n))) then
                  n = ctx%dock%nodes(n)%central_node
               else
                  n = find_fallback_leaf(ctx, n)
               endif
            endif
         endif
      endif
      er = [ctx%windows(host)%pos(1), ctx%windows(host)%pos(2), ctx%windows(host)%pos(1) + ctx%windows(host)%size(1), &
            ctx%windows(host)%pos(2) + frame_height(ctx)]
      if (n /= 0_int32) then
         if (ctx%dock%nodes(n)%tab_bar /= 0_int32 .and. .not. ui_dock_is_hidden_tab_bar(ctx%dock%nodes(n)) .and. &
             .not. ui_dock_is_no_tab_bar(ctx%dock%nodes(n))) er = ctx%tab_bars(ctx%dock%nodes(n)%tab_bar)%bar_rect
      endif
      explicit = ctx%config_docking_with_shift .or. ui_is_mouse_hovering_rect(ctx, er(1), er(2), er(3), er(4))
      if ((ctx%dd_payload_preview .or. ctx%dd_payload_delivery) .and. n /= 0_int32) then
         use_outer = .false.
         if (ctx%dock%nodes(n)%parent /= 0_int32 .or. ui_dock_is_central(ctx%dock%nodes(n)) .or. &
             .not. ui_dock_is_leaf(ctx%dock%nodes(n))) then
            rr = ui_dock_root(ctx%dock, n)
            call preview_dock_setup(ctx, host, rr, payload, outer, explicit, .true.)
            if (outer%is_split_dir_explicit) use_outer = .true.
         endif
         if (ui_dock_is_leaf(ctx%dock%nodes(n))) call preview_dock_setup(ctx, host, n, payload, inner, explicit, .false.)
         if (use_outer) inner%is_drop_allowed = .false.
         call preview_dock_render(ctx, host, n, payload, inner)
         call preview_dock_render(ctx, host, n, payload, outer)
         if (use_outer) then
            if (outer%is_drop_allowed .and. ctx%dd_payload_delivery) then
               req%kind = UI_DREQ_DOCK
               req%target_window = host
               req%target_node = outer%split_node
               req%payload_window = payload
               req%split_dir = outer%split_dir
               req%split_ratio = outer%split_ratio
               req%split_outer = .true.
               call ui_dock_queue_request(ctx%dock, req)
            endif
         elseif (inner%is_drop_allowed .and. ctx%dd_payload_delivery) then
            req%kind = UI_DREQ_DOCK
            req%target_window = host
            req%target_node = inner%split_node
            req%payload_window = payload
            req%split_dir = inner%split_dir
            req%split_ratio = inner%split_ratio
            req%split_outer = .false.
            call ui_dock_queue_request(ctx%dock, req)
         endif
      endif
   endif
   call ui_end_drag_drop_target(ctx)
   endsubroutine begin_dockable_drag_drop_target

   pure function inverted(r) result(yes)
   !< `ImRect::IsInverted()`.
   real(c_float), intent(in) :: r(4) !< Rect.
   logical                   :: yes  !< Min beyond max.

   yes = r(1) > r(3) .or. r(2) > r(4)
   endfunction inverted

   pure function frame_height(ctx) result(h)
   !< `GetFrameHeight()`.
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: h   !< Height [pixels].

   h = ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float
   endfunction frame_height

   function calc_drop_rect(ctx, parent, dir, out_r, outer_docking, test, mx, my) result(hit)
   !< `DockNodeCalcDropRectsAndTestMousePos(parent, dir, out_r, outer_docking, test_mouse_pos)`.
   type(ui_context), intent(in)  :: ctx           !< Context.
   real(c_float),    intent(in)  :: parent(4)     !< Node rect.
   integer(int32),   intent(in)  :: dir           !< ImGuiDir (None: the centre).
   real(c_float),    intent(out) :: out_r(4)      !< Drop rect.
   logical,          intent(in)  :: outer_docking !< The root's outer drops.
   logical,          intent(in)  :: test          !< Test the mouse.
   real(c_float),    intent(in)  :: mx            !< Mouse abscissa.
   real(c_float),    intent(in)  :: my            !< Mouse ordinate.
   logical                       :: hit           !< The mouse on it.
   real(c_float)                 :: smaller, hs_c, hs_w, hs_h, off(2), c(2), hit_r(4), d(2), len2, rc, rs, e !< Geometry.
   integer(int32)                :: q             !< Quadrant.

   smaller = im_min(parent(3) - parent(1), parent(4) - parent(2))
   hs_c = im_min(ctx%font_size * 1.5_c_float, im_max(ctx%font_size * 0.5_c_float, smaller / 8.0_c_float))
   if (outer_docking) then
      hs_w = im_trunc(hs_c * 1.50_c_float)
      hs_h = im_trunc(hs_c * 0.80_c_float)
      off = im_trunc([(parent(3) - parent(1)) * 0.5_c_float - hs_h, (parent(4) - parent(2)) * 0.5_c_float - hs_h])
   else
      hs_w = im_trunc(hs_c)
      hs_h = im_trunc(hs_c * 0.90_c_float)
      off = im_trunc([hs_w * 2.40_c_float, hs_w * 2.40_c_float])
   endif
   c = im_trunc([(parent(1) + parent(3)) * 0.5_c_float, (parent(2) + parent(4)) * 0.5_c_float])
   select case (dir)
   case (ImGuiDir_None)
      out_r = [c(1) - hs_w, c(2) - hs_w, c(1) + hs_w, c(2) + hs_w]
   case (ImGuiDir_Up)
      out_r = [c(1) - hs_w, c(2) - off(2) - hs_h, c(1) + hs_w, c(2) - off(2) + hs_h]
   case (ImGuiDir_Down)
      out_r = [c(1) - hs_w, c(2) + off(2) - hs_h, c(1) + hs_w, c(2) + off(2) + hs_h]
   case (ImGuiDir_Left)
      out_r = [c(1) - off(1) - hs_h, c(2) - hs_w, c(1) - off(1) + hs_h, c(2) + hs_w]
   case default
      out_r = [c(1) + off(1) - hs_h, c(2) - hs_w, c(1) + off(1) + hs_h, c(2) + hs_w]
   endselect
   hit = .false.
   if (.not. test) return
   hit_r = out_r
   if (.not. outer_docking) then
      e = im_trunc(hs_w * 0.30_c_float)
      hit_r = [hit_r(1) - e, hit_r(2) - e, hit_r(3) + e, hit_r(4) + e]
      d = [mx - c(1), my - c(2)]
      len2 = d(1) * d(1) + d(2) * d(2)
      rc = hs_w * 1.4_c_float
      rs = hs_w * (1.4_c_float + 1.2_c_float)
      if (len2 < rc * rc) then
         hit = dir == ImGuiDir_None
         return
      endif
      if (len2 < rs * rs) then
         if (abs(d(1)) > abs(d(2))) then
            q = merge(ImGuiDir_Right, ImGuiDir_Left, d(1) > 0.0_c_float)
         else
            q = merge(ImGuiDir_Down, ImGuiDir_Up, d(2) > 0.0_c_float)
         endif
         hit = dir == q
         return
      endif
   endif
   hit = mx >= hit_r(1) .and. my >= hit_r(2) .and. mx < hit_r(3) .and. my < hit_r(4)
   endfunction calc_drop_rect

   subroutine calc_split_rects(ctx, pos_old, size_old, pos_new, size_new, dir, desired)
   !< `DockNodeCalcSplitRects(pos_old, size_old, pos_new, size_new, dir, size_new_desired)`.
   type(ui_context), intent(in)    :: ctx         !< Context.
   real(c_float),    intent(inout) :: pos_old(2)  !< The node kept: position.
   real(c_float),    intent(inout) :: size_old(2) !< ... size.
   real(c_float),    intent(out)   :: pos_new(2)  !< The new node: position.
   real(c_float),    intent(out)   :: size_new(2) !< ... size.
   integer(int32),   intent(in)    :: dir         !< ImGuiDir.
   real(c_float),    intent(in)    :: desired(2)  !< Size desired for the new node.
   real(c_float)                   :: spacing     !< Spacing.
   real(c_float)                   :: avail       !< Space.
   integer(int32)                  :: k, o        !< Axis index, other.

   spacing = ctx%style%item_inner_spacing(1)
   k = merge(1_int32, 2_int32, dir == ImGuiDir_Left .or. dir == ImGuiDir_Right)
   o = 3_int32 - k
   pos_new(o) = pos_old(o)
   size_new(o) = size_old(o)
   avail = size_old(k) - spacing
   if (desired(k) > 0.0_c_float .and. desired(k) <= avail * 0.5_c_float) then
      size_new(k) = desired(k)
      size_old(k) = im_trunc(avail - size_new(k))
   else
      size_new(k) = im_trunc(avail * 0.5_c_float)
      size_old(k) = im_trunc(avail - size_new(k))
   endif
   pos_new(k) = 0.0_c_float
   if (dir == ImGuiDir_Right .or. dir == ImGuiDir_Down) then
      pos_new(k) = pos_old(k) + size_old(k) + spacing
   else
      pos_new(k) = pos_old(k)
      pos_old(k) = pos_new(k) + size_new(k) + spacing
   endif
   endsubroutine calc_split_rects

   subroutine preview_dock_setup(ctx, host, node, payload, d, explicit, outer)
   !< `DockNodePreviewDockSetup(host_window, host_node, payload_window, NULL, data, is_explicit_target,
   !< is_outer_docking)`: where the drop is offered and which one the mouse is on, the area it would take.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   integer(int32),     intent(in)    :: host     !< Host window.
   integer(int32),     intent(in)    :: node     !< Host node (0: none).
   integer(int32),     intent(in)    :: payload  !< Window dragged.
   type(preview_data), intent(out)   :: d        !< Preview.
   logical,            intent(in)    :: explicit !< The mouse over the explicit target.
   logical,            intent(in)    :: outer    !< The root's outer drops.
   integer(int32)                    :: ref      !< Node giving the rect.
   integer(int32)                    :: dst      !< Destination's flags.
   integer(int32)                    :: dir, k   !< Direction, axis index.
   real(c_float)                     :: pos_old(2), size_old(2), pos_new(2), size_new(2), ratio !< Split.

   ref = node
   if (node /= 0_int32) then
      if (.not. ctx%dock%nodes(node)%is_visible) ref = ui_dock_root(ctx%dock, node)
   endif
   dst = 0_int32
   if (node /= 0_int32) dst = ctx%dock%nodes(node)%merged_flags
   d%is_center_available = .true.
   if (outer) then
      d%is_center_available = .false.
   elseif (iand(dst, UI_DNF_NO_DOCKING_OVER_ME) /= 0_int32) then
      d%is_center_available = .false.
   elseif (node /= 0_int32 .and. iand(dst, UI_DNF_NO_DOCKING_OVER_CENTRAL) /= 0_int32) then
      if (ui_dock_is_central(ctx%dock%nodes(node))) d%is_center_available = .false.
   endif
   d%is_sides_available = .true.
   if (iand(dst, UI_DNF_NO_DOCKING_SPLIT) /= 0_int32) then
      d%is_sides_available = .false.
   elseif (.not. outer .and. node /= 0_int32) then
      if (ctx%dock%nodes(node)%parent == 0_int32 .and. ui_dock_is_central(ctx%dock%nodes(node))) &
         d%is_sides_available = .false.
   endif
   if (node /= 0_int32) then
      d%future_has_close_button = ctx%dock%nodes(node)%has_close_button .or. ctx%windows(payload)%has_close_button
      d%future_has_window_menu_button = .true.
   else
      d%future_has_close_button = ctx%windows(host)%has_close_button .or. ctx%windows(payload)%has_close_button
      d%future_has_window_menu_button = iand(ctx%windows(host)%flags, ImGuiWindowFlags_NoCollapse) == 0_int32
   endif
   if (ref /= 0_int32) then
      d%future_pos = ctx%dock%nodes(ref)%pos
      d%future_size = ctx%dock%nodes(ref)%size
   else
      d%future_pos = ctx%windows(host)%pos
      d%future_size = ctx%windows(host)%size
   endif
   d%split_node = node
   d%split_dir = ImGuiDir_None
   d%is_split_dir_explicit = .false.
   if (.not. ctx%windows(host)%collapsed) then
      do dir = ImGuiDir_None, ImGuiDir_Down
         if (dir == ImGuiDir_None .and. .not. d%is_center_available) cycle
         if (dir /= ImGuiDir_None .and. .not. d%is_sides_available) cycle
         if (calc_drop_rect(ctx, [d%future_pos, d%future_pos + d%future_size], dir, d%drop_rects(:, dir + 2_int32), outer, &
                            .true., ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) then
            d%split_dir = dir
            d%is_split_dir_explicit = .true.
         endif
      enddo
   endif
   d%is_drop_allowed = d%split_dir /= ImGuiDir_None .or. d%is_center_available
   if (.not. explicit .and. .not. d%is_split_dir_explicit .and. .not. ctx%config_docking_with_shift) &
      d%is_drop_allowed = .false.
   d%split_ratio = 0.0_c_float
   if (d%split_dir /= ImGuiDir_None) then
      k = merge(1_int32, 2_int32, d%split_dir == ImGuiDir_Left .or. d%split_dir == ImGuiDir_Right)
      pos_old = d%future_pos
      size_old = d%future_size
      call calc_split_rects(ctx, pos_old, size_old, pos_new, size_new, d%split_dir, ctx%windows(payload)%size)
      ratio = im_saturate(size_new(k) / d%future_size(k))
      d%future_pos = pos_new
      d%future_size = size_new
      if (d%split_dir == ImGuiDir_Right .or. d%split_dir == ImGuiDir_Down) then
         d%split_ratio = 1.0_c_float - ratio
      else
         d%split_ratio = ratio
      endif
   endif
   endsubroutine preview_dock_setup

   subroutine preview_dock_render(ctx, host, node, payload, d)
   !< `DockNodePreviewDockRender(host_window, host_node, root_payload, data)` on the foreground list: the area the drop
   !< would take, the payload's tab after the node's tabs (a drop into them), the drop rectangles (the one under the
   !< mouse highlighted).
   type(ui_context),   intent(inout) :: ctx     !< Context.
   integer(int32),     intent(in)    :: host    !< Host window.
   integer(int32),     intent(in)    :: node    !< Host node.
   integer(int32),     intent(in)    :: payload !< Window dragged.
   type(preview_data), intent(in)    :: d       !< Preview.
   integer(c_int32_t)                :: col_main, col_drop, col_hover, col_lines, col !< Colours.
   real(c_float)                     :: r(4), rin(4), cx, cy, rounding, thickness, shrink !< Geometry.
   integer(int32)                    :: dir     !< Direction.

   call ui_foreground_draw_list(ctx)
   col_main = ui_color_u32(ctx, ImGuiCol_DockingPreview, 0.40_c_float)
   col_drop = ui_color_u32(ctx, ImGuiCol_DockingPreview, 0.70_c_float)
   col_hover = ui_color_u32(ctx, ImGuiCol_DockingPreview, 1.00_c_float)
   col_lines = ui_color_u32(ctx, ImGuiCol_NavWindowingHighlight, 0.60_c_float)
   if (d%is_drop_allowed) then
      r = [d%future_pos, d%future_pos + d%future_size]
      if (d%split_dir == ImGuiDir_None) r(2) = r(2) + frame_height(ctx)
      if (d%split_dir /= ImGuiDir_None .or. d%is_center_available) &
         call ui_dl_add_rect_filled(ctx%fg_list, r(1), r(2), r(3), r(4), col_main, ctx%windows(host)%window_rounding, &
                                    ui_calc_rounding_flags_for_rect_in_rect(r, ui_window_rect(ctx%windows(host)), &
                                                                           ctx%style%docking_separator_size))
   endif
   if (d%is_drop_allowed .and. d%split_dir == ImGuiDir_None .and. d%is_center_available) &
      call preview_tabs(ctx, host, node, payload, d) ! can_preview_tabs: the payload is a window
   rounding = im_max(real(int(3.0_c_float * ctx%style%main_scale), c_float), ctx%style%frame_rounding)
   shrink = real(int(-2.0_c_float * ctx%style%main_scale), c_float)
   thickness = real(int(1.0_c_float * ctx%style%main_scale), c_float)
   do dir = ImGuiDir_None, ImGuiDir_Down
      if (.not. inverted(d%drop_rects(:, dir + 2_int32))) then
         r = d%drop_rects(:, dir + 2_int32)
         rin = [r(1) - shrink, r(2) - shrink, r(3) + shrink, r(4) + shrink]
         col = col_drop
         if (d%split_dir == dir .and. d%is_split_dir_explicit) col = col_hover
         cx = im_floor((rin(1) + rin(3)) * 0.5_c_float)
         cy = im_floor((rin(2) + rin(4)) * 0.5_c_float)
         call ui_dl_add_rect_filled(ctx%fg_list, r(1), r(2), r(3), r(4), col, rounding, 0_c_int)
         call ui_dl_add_rect(ctx%fg_list, rin(1), rin(2), rin(3), rin(4), col_lines, rounding, thickness, 0_c_int)
         if (dir == ImGuiDir_Left .or. dir == ImGuiDir_Right) &
            call ui_dl_add_line_v(ctx%fg_list, cx, rin(2), rin(4), col_lines, thickness, 0_c_int)
         if (dir == ImGuiDir_Up .or. dir == ImGuiDir_Down) &
            call ui_dl_add_line_h(ctx%fg_list, rin(1), rin(3), cy, col_lines, thickness, 0_c_int)
      endif
      if (node /= 0_int32) then
         if (iand(ctx%dock%nodes(node)%merged_flags, UI_DNF_NO_DOCKING_SPLIT) /= 0_int32) return
      endif
   enddo
   endsubroutine preview_dock_render

   subroutine preview_tabs(ctx, host, node, payload, d)
   !< The tab the payload would get (`DockNodePreviewDockRender`'s tab preview of a drop into a node's tabs), after the
   !< node's tabs on the foreground list: its shape (`TabItemBackground`) and its label (`TabItemLabelAndCloseButton`
   !< without a close button) in the payload window's tab colours.
   type(ui_context),   intent(inout) :: ctx     !< Context.
   integer(int32),     intent(in)    :: host    !< Host window.
   integer(int32),     intent(in)    :: node    !< Host node (0: none).
   integer(int32),     intent(in)    :: payload !< Window dragged.
   type(preview_data), intent(in)    :: d       !< Preview.
   real(c_float)                     :: title_r(4), bar_r(4), mp(2), cp(2), tab_pos(2), ts(2), bb(4), ls(2) !< Geometry.
   real(c_float)                     :: clip(4), fine(4), width, rounding, y1, y2 !< Label's clip, the shape.
   integer(c_int32_t)                :: col_text, col_tabs, col_unsaved !< Colours.
   integer(int32)                    :: w0, ke !< The node's first window, the label's end.
   logical                           :: inside !< The tab within the tab bar.

   call calc_tab_bar_layout(ctx, d%future_pos, d%future_size, d%future_has_close_button, d%future_has_window_menu_button, &
                            title_r, bar_r, mp, cp)
   tab_pos = bar_r(1:2)
   if (node /= 0_int32) then
      if (ctx%dock%nodes(node)%tab_bar /= 0_int32) then
         if (.not. ui_dock_is_hidden_tab_bar(ctx%dock%nodes(node)) .and. .not. ui_dock_is_no_tab_bar(ctx%dock%nodes(node))) then
            tab_pos(1) = tab_pos(1) + ctx%tab_bars(ctx%dock%nodes(node)%tab_bar)%width_all_tabs + &
                         ctx%style%item_inner_spacing(1)
         else
            w0 = ctx%dock%nodes(node)%windows(1)
            ts = ui_tab_item_calc_size(ctx, ctx%windows(w0)%name, ctx%windows(w0)%has_close_button .or. &
                                       iand(ctx%windows(w0)%flags, ImGuiWindowFlags_UnsavedDocument) /= 0_int32)
            tab_pos(1) = tab_pos(1) + (ctx%style%item_inner_spacing(1) + ts(1))
         endif
      endif
   endif
   if (.not. is_drop_allowed(ctx, host, payload)) return
   ts = ui_tab_item_calc_size(ctx, ctx%windows(payload)%name, ctx%windows(payload)%has_close_button .or. &
                              iand(ctx%windows(payload)%flags, ImGuiWindowFlags_UnsavedDocument) /= 0_int32)
   bb = [tab_pos(1), tab_pos(2), tab_pos(1) + ts(1), tab_pos(2) + ts(2)]
   col_text = color_u32_alpha(ctx, ctx%windows(payload)%dock_style(1))
   col_tabs = color_u32_alpha(ctx, ctx%windows(payload)%dock_style(4))
   col_unsaved = color_u32_alpha(ctx, ctx%windows(payload)%dock_style(9))
   call ui_push_style_color(ctx, ImGuiCol_Text, color_u32_to_float4(col_text))
   call ui_push_style_color(ctx, ImGuiCol_UnsavedMarker, color_u32_to_float4(col_unsaved))
   inside = bb(1) >= bar_r(1) .and. bb(2) >= bar_r(2) .and. bb(3) <= bar_r(3) .and. bb(4) <= bar_r(4)
   if (.not. inside) call ui_dl_push_clip_rect(ctx%fg_list, bar_r(1), bar_r(2), bar_r(3), bar_r(4), .false.)
   ! TabItemBackground
   width = bb(3) - bb(1)
   rounding = im_max(0.0_c_float, im_min(ctx%style%tab_rounding, width * 0.5_c_float - 1.0_c_float))
   y1 = bb(2) + 1.0_c_float
   y2 = bb(4) - ctx%style%tab_bar_border_size
   call ui_dl_add_rect_filled(ctx%fg_list, bb(1), y1, bb(3), y2, col_tabs, rounding, ImDrawFlags_RoundTop)
   if (ctx%style%tab_border_size > 0.0_c_float) then
      call ui_dl_path_line_to(ctx%fg_list, bb(1), y2)
      call ui_dl_path_arc_to_fast(ctx%fg_list, bb(1) + rounding, y1 + rounding, rounding, 6_int32, 9_int32)
      call ui_dl_path_arc_to_fast(ctx%fg_list, bb(3) - rounding, y1 + rounding, rounding, 9_int32, 12_int32)
      call ui_dl_path_line_to(ctx%fg_list, bb(3), y2)
      call ui_dl_path_stroke(ctx%fg_list, ui_color_u32(ctx, ImGuiCol_Border), ctx%style%tab_border_size, &
                             ImDrawFlags_StrokeCenterBiased)
   endif
   ! TabItemLabelAndCloseButton (no close button: the label clipped, RenderTextEllipsis's fitting path)
   ke = index(ctx%windows(payload)%name, '##') - 1
   if (ke < 0) ke = len(ctx%windows(payload)%name)
   ls = ui_calc_text_size(ctx, ctx%windows(payload)%name(1:ke), wrap_width=0.0_c_float)
   if (width > 1.0_c_float) then
      clip = [bb(1) + ctx%style%frame_padding(1), bb(2) + ctx%style%frame_padding(2), &
              bb(3) - ctx%style%frame_padding(1), bb(4)]
      if (clip(1) + ls(1) >= clip(3) .or. clip(2) + ls(2) >= clip(4)) then
         fine = clip
         call fg_add_text(ctx, clip(1), clip(2), ui_color_u32(ctx, ImGuiCol_Text), ctx%windows(payload)%name(1:ke), fine)
      else
         call fg_add_text(ctx, clip(1), clip(2), ui_color_u32(ctx, ImGuiCol_Text), ctx%windows(payload)%name(1:ke))
      endif
   endif
   if (.not. inside) call ui_dl_pop_clip_rect(ctx%fg_list)
   call ui_pop_style_color(ctx, 2_int32)
   endsubroutine preview_tabs

   subroutine fg_add_text(ctx, x, y, col, text, fine_clip)
   !< `ImDrawList::AddText(font, size, pos, col, text, ...)` into the foreground list (figure_ui_render's `add_text` for
   !< a viewport's list: a texture replaced while the text is drawn moves every list, this one as an ordinary list).
   type(ui_context),   intent(inout)        :: ctx          !< Context.
   real(c_float),      intent(in)           :: x, y         !< Position [pixels].
   integer(c_int32_t), intent(in)           :: col          !< Colour.
   character(len=*),   intent(in)           :: text         !< Text.
   real(c_float),      intent(in), optional :: fine_clip(4) !< CPU fine clip rectangle.
   integer(int32)                           :: nb, ni, tr, nr, k !< Batches, indices before, textures, passes.
   integer(int32)                           :: rt(8)        !< The texture after each pass drawn again.

   if (ctx%font <= 0_int32) return
   nb = ctx%fg_list%dl%nbatch
   ni = ctx%fg_list%dl%nidx
   if (present(fine_clip)) then
      call text_add(ctx%atlas, ctx%fg_list%dl, ctx%font, ctx%font_size, x, y, col, text, ctx%fg_list%hdr_clip, &
                    0.0_c_float, fine_clip, tex_at_reserve=tr, restart_tex=rt, n_restart=nr)
   else
      call text_add(ctx%atlas, ctx%fg_list%dl, ctx%font, ctx%font_size, x, y, col, text, ctx%fg_list%hdr_clip, &
                    0.0_c_float, tex_at_reserve=tr, restart_tex=rt, n_restart=nr)
   endif
   if (tr > 0_int32) call ui_atlas_retarget(ctx, tr)
   do k = 1_int32, min(nr, 8_int32)
      call ui_atlas_retarget(ctx, rt(k))
   enddo
   call ui_dl_prim_done(ctx%fg_list, nb, ni)
   call ui_sync_atlas(ctx)
   endsubroutine fg_add_text

   pure function color_u32_alpha(ctx, col) result(c)
   !< `GetColorU32(ImU32 col, 1.0f)`: a packed colour, its alpha times the style's.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: col !< Packed colour.
   integer(c_int32_t)           :: c   !< Packed colour.
   real(c_float)                :: am  !< Alpha factor.
   integer(int32)               :: a   !< Alpha.

   am = 1.0_c_float * ctx%style%alpha
   c = int(col, c_int32_t)
   if (am >= 1.0_c_float) return
   a = iand(ishft(col, -24), 255_int32)
   a = int(real(a, c_float) * am, int32)
   c = int(ior(iand(col, int(z'00FFFFFF', int32)), ishft(a, 24)), c_int32_t)
   endfunction color_u32_alpha

   ! requests

   subroutine process_dock(ctx, req)
   !< `DockContextProcessDock(ctx, req)`: a split (the builder's or a drop's: `DockNodeTreeSplit`, the payload in the new
   !< node) or a drop into a node's tabs; the tab of the payload selected.
   type(ui_context),      intent(inout) :: ctx !< Context.
   type(ui_dock_request), intent(in)    :: req !< Request.
   integer(int32)                       :: payload, target, node !< Window, target window, node.
   integer(int32)                       :: next_selected !< Tab to select.
   integer(int32)                       :: axis, inheritor, nn, k, pid !< Split.

   payload = req%payload_window
   target = req%target_window
   node = req%target_node
   next_selected = 0_int32
   if (payload /= 0_int32) then
      ctx%windows(payload)%dock_node_as_host = 0_int32
      next_selected = ctx%windows(payload)%tab_id
   endif
   if (node == 0_int32) return ! K2: no floating node made for a window dropped onto a floating window
   if (req%split_dir /= ImGuiDir_None) then
      axis = merge(0_int32, 1_int32, req%split_dir == ImGuiDir_Left .or. req%split_dir == ImGuiDir_Right)
      inheritor = merge(1_int32, 0_int32, req%split_dir == ImGuiDir_Left .or. req%split_dir == ImGuiDir_Up)
      call dock_node_tree_split(ctx, node, axis, inheritor, req%split_ratio, 0_int32)
      nn = ctx%dock%nodes(node)%child(ieor(inheritor, 1_int32) + 1_int32)
      ctx%dock%nodes(nn)%host_window = ctx%dock%nodes(node)%host_window
      node = nn
   endif
   call ui_dock_set_local_flags(ctx%dock%nodes(node), iand(ctx%dock%nodes(node)%local_flags, not(UI_DNF_HIDDEN_TAB_BAR)))
   if (ctx%dock%nodes(node)%n_windows > 0_int32 .and. ctx%dock%nodes(node)%tab_bar == 0_int32) then
      call add_tab_bar(ctx, node)
      do k = 1_int32, ctx%dock%nodes(node)%n_windows
         call tab_add(ctx, (ctx%dock%nodes(node)%tab_bar), 0_int32, (ctx%dock%nodes(node)%windows(k)))
      enddo
   endif
   if (payload /= 0_int32) then
      pid = ctx%windows(payload)%dock_id
      ctx%dock%nodes(node)%visible_window = payload
      call dock_node_add_window(ctx, node, payload, .true.)
      if (pid /= 0_int32) call settings_rename_node_references(ctx, pid, (ctx%dock%nodes(node)%id))
   endif
   if (ctx%dock%nodes(node)%tab_bar /= 0_int32) ctx%tab_bars(ctx%dock%nodes(node)%tab_bar)%next_selected_tab_id = &
      next_selected
   call mark_ini_dirty(ctx)
   if (target < 0_int32) return
   endsubroutine process_dock

   subroutine process_undock_window(ctx, w, clear_persistent)
   !< `DockContextProcessUndockWindow(ctx, window, clear_persistent_docking_ref)`: an ordinary floating window again,
   !< expanded, its size kept within 90% of the work area.
   type(ui_context), intent(inout) :: ctx              !< Context.
   integer(int32),   intent(in)    :: w                !< Window.
   logical,          intent(in)    :: clear_persistent !< Its dock ID cleared too.
   real(c_float)                   :: mx(2)            !< Largest size.

   if (ctx%windows(w)%dock_node /= 0_int32) then
      call dock_node_remove_window(ctx, (ctx%windows(w)%dock_node), w, merge(0_int32, ctx%windows(w)%dock_id, clear_persistent))
   else
      ctx%windows(w)%dock_id = 0_int32
   endif
   ctx%windows(w)%collapsed = .false.
   ctx%windows(w)%dock_is_active = .false.
   ctx%windows(w)%dock_node_is_visible = .false.
   ctx%windows(w)%dock_tab_is_visible = .false.
   mx = im_trunc(ctx%work_size * 0.90_c_float)
   ctx%windows(w)%size_full = [im_min(ctx%windows(w)%size_full(1), mx(1)), im_min(ctx%windows(w)%size_full(2), mx(2))]
   ctx%windows(w)%size = ctx%windows(w)%size_full
   call mark_ini_dirty(ctx)
   endsubroutine process_undock_window

   subroutine process_undock_node(ctx, n)
   !< K2: `DockContextProcessUndockNode` undocks the node's windows one by one (no floating node).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: n   !< Node.

   do while (ctx%dock%nodes(n)%in_use .and. ctx%dock%nodes(n)%n_windows > 0_int32)
      call process_undock_window(ctx, (ctx%dock%nodes(n)%windows(1)), .true.)
   enddo
   endsubroutine process_undock_node

   ! helpers

   function is_window_child_of_dock(ctx, w, parent) result(yes)
   !< `IsWindowChildOf(window, potential_parent, false, true)`: up the parents to the dock tree's root.
   type(ui_context), intent(in) :: ctx    !< Context.
   integer(int32),   intent(in) :: w      !< Window.
   integer(int32),   intent(in) :: parent !< Potential parent.
   logical                      :: yes    !< A child (or itself).
   integer(int32)               :: x      !< Walker.
   integer(int32)               :: r      !< Root.

   yes = .true.
   r = root_dock_tree(ctx, w)
   if (r == parent) return
   x = w
   do while (x /= 0_int32)
      if (x == parent) return
      if (x == r) exit
      x = ctx%windows(x)%parent
   enddo
   yes = .false.
   endfunction is_window_child_of_dock

   ! the saved layout (figure_ui_settings, K8)

   function ui_dock_settings_count(ctx) result(cnt)
   !< The nodes of the saved layout: every node of every tree (`DockSettingsHandler_DockNodeToSettings` without its
   !< pruning of single floating windows: K2 has none), in the order `ui_dock_settings_get` gives them.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: cnt !< Nodes.

   cnt = count_nodes(ctx)
   endfunction ui_dock_settings_count

   function ui_dock_settings_get(ctx, k) result(rec)
   !< The `k`-th node of the saved layout: the roots in the order of their IDs, each tree depth first (a parent before
   !< its children, as `DockSettingsHandler_WriteAll` writes them).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: k   !< Index (1-based).
   type(ui_dock_node_settings)   :: rec !< Node.
   integer(int32)                  :: cnt, i, pos !< Nodes, counter, position reached.
   integer(int32), allocatable     :: roots(:) !< Roots in ID order.
   integer(int32)                  :: nroots   !< Roots.
   integer(int32)                  :: found    !< Node found.

   call ui_dock_sorted(ctx%dock, cnt)
   allocate(roots(max(cnt, 1_int32)))
   nroots = 0_int32
   do i = 1_int32, cnt
      if (ctx%dock%nodes(ctx%dock%sorted(i))%parent == 0_int32) then
         nroots = nroots + 1_int32
         roots(nroots) = ctx%dock%sorted(i)
      endif
   enddo
   pos = 0_int32
   found = 0_int32
   do i = 1_int32, nroots
      call walk(roots(i), 0_int32)
      if (found /= 0_int32) exit
   enddo
   rec = ui_dock_node_settings()
   if (found == 0_int32) return
   associate(node => ctx%dock%nodes(found))
   rec%id = node%id
   rec%parent_id = 0_int32
   if (node%parent /= 0_int32) rec%parent_id = ctx%dock%nodes(node%parent)%id
   rec%selected_tab_id = node%selected_tab_id
   rec%split_axis = node%split_axis
   rec%depth = node_depth(ctx, found)
   rec%flags = iand(node%local_flags, UI_DNF_SAVED_MASK)
   rec%pos = node%pos
   rec%size = node%size
   rec%size_ref = node%size_ref
   endassociate

   contains
      recursive subroutine walk(n, d)
      !< Depth first, counting the nodes until the `k`-th.
      integer(int32), intent(in) :: n !< Node.
      integer(int32), intent(in) :: d !< Depth.

      if (found /= 0_int32) return
      pos = pos + 1_int32
      if (pos == k) then
         found = n
         return
      endif
      if (ctx%dock%nodes(n)%child(1) /= 0_int32) call walk(ctx%dock%nodes(n)%child(1), d + 1_int32)
      if (ctx%dock%nodes(n)%child(2) /= 0_int32) call walk(ctx%dock%nodes(n)%child(2), d + 1_int32)
      endsubroutine walk
   endfunction ui_dock_settings_get

   subroutine ui_dock_settings_clear(ctx)
   !< `DockSettingsHandler_ClearAll` (the docking handler's `ClearAllFn` and `ReadInitFn`: a read starts anew): the
   !< nodes read so far forgotten, and the nodes themselves (`DockContextClearNodes(0, true)`: the docked windows
   !< undocked, the windows' and the settings' dock IDs cleared), before the windows' entries read set them again.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%dock%n_node_settings = 0_int32
   call dock_context_clear_nodes(ctx, 0_int32, .true.)
   endsubroutine ui_dock_settings_clear

   subroutine ui_dock_settings_add(ctx, rec)
   !< `DockSettingsHandler_ReadLine`: a node read from the saved layout, kept until `ui_dock_settings_apply`.
   type(ui_context),              intent(inout) :: ctx !< Context.
   type(ui_dock_node_settings), intent(in)    :: rec !< Node.
   type(ui_dock_node_settings), allocatable   :: grown(:) !< Grown.

   associate(dc => ctx%dock)
   if (.not. allocated(dc%node_settings)) allocate(dc%node_settings(8))
   if (dc%n_node_settings >= size(dc%node_settings, kind=int32)) then
      allocate(grown(2_int32 * size(dc%node_settings, kind=int32)))
      grown(1:dc%n_node_settings) = dc%node_settings(1:dc%n_node_settings)
      call move_alloc(grown, dc%node_settings)
   endif
   dc%n_node_settings = dc%n_node_settings + 1_int32
   dc%node_settings(dc%n_node_settings) = rec
   endassociate
   endsubroutine ui_dock_settings_add

   subroutine ui_dock_settings_apply(ctx)
   !< `DockSettingsHandler_ApplyAll`: the nodes rebuilt from the layout read (`DockContextBuildNodesFromSettings`,
   !< `DockContextBuildAddWindowsToNodes(0)`, the nodes cleared when the read began: `ui_dock_settings_clear`): the
   !< windows that exist docked where their dock IDs (their entries applied) name.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: k   !< Node read.
   integer(int32)                  :: n   !< Node.
   integer(int32)                  :: p   !< Parent.

   if (ctx%dock%n_node_settings == 0_int32) return
   do k = 1_int32, ctx%dock%n_node_settings
      if (ctx%dock%node_settings(k)%id == 0_int32) cycle
      if (ui_dock_find_node(ctx%dock, ctx%dock%node_settings(k)%id) /= 0_int32) cycle
      n = dock_context_add_node(ctx, ctx%dock%node_settings(k)%id)
      p = 0_int32
      if (ctx%dock%node_settings(k)%parent_id /= 0_int32) p = ui_dock_find_node(ctx%dock, ctx%dock%node_settings(k)%parent_id)
      ctx%dock%nodes(n)%parent = p
      ctx%dock%nodes(n)%pos = ctx%dock%node_settings(k)%pos
      ctx%dock%nodes(n)%size = ctx%dock%node_settings(k)%size
      ctx%dock%nodes(n)%size_ref = ctx%dock%node_settings(k)%size_ref
      ctx%dock%nodes(n)%authority_for_pos = UI_AUTH_DOCK_NODE
      ctx%dock%nodes(n)%authority_for_size = UI_AUTH_DOCK_NODE
      ctx%dock%nodes(n)%authority_for_viewport = UI_AUTH_DOCK_NODE
      if (p /= 0_int32) then
         if (ctx%dock%nodes(p)%child(1) == 0_int32) then
            ctx%dock%nodes(p)%child(1) = n
         elseif (ctx%dock%nodes(p)%child(2) == 0_int32) then
            ctx%dock%nodes(p)%child(2) = n
         endif
      endif
      ctx%dock%nodes(n)%selected_tab_id = ctx%dock%node_settings(k)%selected_tab_id
      ctx%dock%nodes(n)%split_axis = ctx%dock%node_settings(k)%split_axis
      call ui_dock_set_local_flags(ctx%dock%nodes(n), iand(ctx%dock%node_settings(k)%flags, UI_DNF_SAVED_MASK))
   enddo
   ctx%dock%n_node_settings = 0_int32
   call build_add_windows_to_nodes(ctx, 0_int32)
   endsubroutine ui_dock_settings_apply
endmodule figure_ui_dock
