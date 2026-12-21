!< figure_ui_dock_data, the core's docking types: the tiling tree's nodes, the dock requests, the dock context.
module figure_ui_dock_data
!< figure_ui_dock_data, the core's docking types: the tiling tree's nodes, the dock requests, the dock context.
!<
!< szaghi/figure#15 P24 (K2), Implementation B of the core. Dear ImGui's `ImGuiDockNode`, `ImGuiDockRequest` and
!< `ImGuiDockContext` (imgui_internal.h, 1.93 docking), the parts K2's tiling tree needs: a node is a split node (two
!< children along an axis) or a leaf (the windows docked in it, their tabs); the root of a tree is a dock space. The
!< context holds the nodes in an array, by integer handle (#15 §5: no stored pointers into growable arrays); a node's
!< `id` is Dear ImGui's `ImGuiID`, the key the saved layout stores and the windows' `DockId` refer to. A deleted node's
!< slot is reused; Dear ImGui's `ImGuiStorage` keeps its nodes sorted by ID, so the walks that depend on the order
!< (`DockContextEndFrame`) go through `ui_dock_sorted`, the handles ordered by unsigned ID.
!<
!< A leaf's tab bar is a handle of the context's tab bars (figure_ui_tabbar_data, `ctx%tab_bars`), 0 for none.
!< Floating dock nodes are not modelled (K2: a window dragged out becomes an ordinary floating window).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64

implicit none
private
public :: ui_dock_node, ui_dock_request, ui_dock_context, ui_dock_node_settings
public :: ui_dock_find_node, ui_dock_add_node_slot, ui_dock_delete_node_slot, ui_dock_sorted, ui_dock_gen_node_id
public :: ui_dock_is_root, ui_dock_is_dock_space, ui_dock_is_floating, ui_dock_is_central, ui_dock_is_hidden_tab_bar
public :: ui_dock_is_no_tab_bar, ui_dock_is_split, ui_dock_is_leaf, ui_dock_is_empty, ui_dock_rect
public :: ui_dock_set_local_flags, ui_dock_update_merged_flags, ui_dock_root, ui_dock_ult
public :: ui_dock_queue_request, ui_dock_queue_undock_window
public :: UI_DNF_KEEP_ALIVE_ONLY, UI_DNF_NO_DOCKING_OVER_CENTRAL, UI_DNF_PASSTHRU_CENTRAL, UI_DNF_NO_DOCKING_SPLIT
public :: UI_DNF_NO_RESIZE, UI_DNF_AUTO_HIDE_TAB_BAR, UI_DNF_NO_UNDOCKING, UI_DNF_DOCK_SPACE, UI_DNF_CENTRAL_NODE
public :: UI_DNF_NO_TAB_BAR, UI_DNF_HIDDEN_TAB_BAR, UI_DNF_NO_WINDOW_MENU_BUTTON, UI_DNF_NO_CLOSE_BUTTON
public :: UI_DNF_NO_RESIZE_X, UI_DNF_NO_RESIZE_Y, UI_DNF_DOCKED_WINDOWS_IN_FOCUS_ROUTE, UI_DNF_NO_DOCKING_SPLIT_OTHER
public :: UI_DNF_NO_DOCKING_OVER_ME, UI_DNF_NO_DOCKING_OVER_OTHER, UI_DNF_NO_DOCKING_OVER_EMPTY
public :: UI_DNF_LOCAL_TRANSFER_MASK, UI_DNF_SAVED_MASK
public :: UI_AUTH_AUTO, UI_AUTH_DOCK_NODE, UI_AUTH_WINDOW
public :: UI_DNS_UNKNOWN, UI_DNS_HIDDEN_SINGLE_WINDOW, UI_DNS_HIDDEN_RESIZING, UI_DNS_VISIBLE
public :: UI_DREQ_NONE, UI_DREQ_DOCK, UI_DREQ_UNDOCK, UI_DREQ_SPLIT

! ImGuiDockNodeFlags (imgui.h, imgui_internal.h)
integer(int32), parameter :: UI_DNF_KEEP_ALIVE_ONLY = 1_int32               !< KeepAliveOnly.
integer(int32), parameter :: UI_DNF_NO_DOCKING_OVER_CENTRAL = 4_int32       !< NoDockingOverCentralNode.
integer(int32), parameter :: UI_DNF_PASSTHRU_CENTRAL = 8_int32              !< PassthruCentralNode.
integer(int32), parameter :: UI_DNF_NO_DOCKING_SPLIT = 16_int32             !< NoDockingSplit.
integer(int32), parameter :: UI_DNF_NO_RESIZE = 32_int32                    !< NoResize.
integer(int32), parameter :: UI_DNF_AUTO_HIDE_TAB_BAR = 64_int32            !< AutoHideTabBar.
integer(int32), parameter :: UI_DNF_NO_UNDOCKING = 128_int32                !< NoUndocking.
integer(int32), parameter :: UI_DNF_DOCK_SPACE = 1024_int32                 !< DockSpace (a local flag).
integer(int32), parameter :: UI_DNF_CENTRAL_NODE = 2048_int32               !< CentralNode (a local flag).
integer(int32), parameter :: UI_DNF_NO_TAB_BAR = 4096_int32                 !< NoTabBar.
integer(int32), parameter :: UI_DNF_HIDDEN_TAB_BAR = 8192_int32             !< HiddenTabBar.
integer(int32), parameter :: UI_DNF_NO_WINDOW_MENU_BUTTON = 16384_int32     !< NoWindowMenuButton.
integer(int32), parameter :: UI_DNF_NO_CLOSE_BUTTON = 32768_int32           !< NoCloseButton.
integer(int32), parameter :: UI_DNF_NO_RESIZE_X = 65536_int32               !< NoResizeX.
integer(int32), parameter :: UI_DNF_NO_RESIZE_Y = 131072_int32              !< NoResizeY.
integer(int32), parameter :: UI_DNF_DOCKED_WINDOWS_IN_FOCUS_ROUTE = 262144_int32 !< DockedWindowsInFocusRoute.
integer(int32), parameter :: UI_DNF_NO_DOCKING_SPLIT_OTHER = 524288_int32   !< NoDockingSplitOther.
integer(int32), parameter :: UI_DNF_NO_DOCKING_OVER_ME = 1048576_int32      !< NoDockingOverMe.
integer(int32), parameter :: UI_DNF_NO_DOCKING_OVER_OTHER = 2097152_int32   !< NoDockingOverOther.
integer(int32), parameter :: UI_DNF_NO_DOCKING_OVER_EMPTY = 4194304_int32   !< NoDockingOverEmpty.
integer(int32), parameter :: UI_DNF_LOCAL_TRANSFER_MASK = ior(ior(ior(ior(ior(ior(ior(ior(ior(ior( &
   UI_DNF_NO_DOCKING_SPLIT, UI_DNF_NO_RESIZE), UI_DNF_NO_RESIZE_X), UI_DNF_NO_RESIZE_Y), UI_DNF_AUTO_HIDE_TAB_BAR), &
   UI_DNF_CENTRAL_NODE), UI_DNF_NO_TAB_BAR), UI_DNF_HIDDEN_TAB_BAR), UI_DNF_NO_WINDOW_MENU_BUTTON), &
   UI_DNF_NO_CLOSE_BUTTON), 0_int32) !< LocalFlagsTransferMask_.
integer(int32), parameter :: UI_DNF_SAVED_MASK = ior(ior(ior(ior(ior(ior(ior(ior(ior( &
   UI_DNF_NO_RESIZE, UI_DNF_NO_RESIZE_X), UI_DNF_NO_RESIZE_Y), UI_DNF_DOCK_SPACE), UI_DNF_CENTRAL_NODE), &
   UI_DNF_NO_TAB_BAR), UI_DNF_HIDDEN_TAB_BAR), UI_DNF_NO_WINDOW_MENU_BUTTON), UI_DNF_NO_CLOSE_BUTTON), 0_int32) !< SavedFlagsMask_.
! ImGuiDataAuthority
integer(int32), parameter :: UI_AUTH_AUTO = 0_int32      !< ImGuiDataAuthority_Auto.
integer(int32), parameter :: UI_AUTH_DOCK_NODE = 1_int32 !< ImGuiDataAuthority_DockNode.
integer(int32), parameter :: UI_AUTH_WINDOW = 2_int32    !< ImGuiDataAuthority_Window.
! ImGuiDockNodeState
integer(int32), parameter :: UI_DNS_UNKNOWN = 0_int32              !< ImGuiDockNodeState_Unknown.
integer(int32), parameter :: UI_DNS_HIDDEN_SINGLE_WINDOW = 1_int32 !< HostWindowHiddenBecauseSingleWindow.
integer(int32), parameter :: UI_DNS_HIDDEN_RESIZING = 2_int32      !< HostWindowHiddenBecauseWindowsAreResizing.
integer(int32), parameter :: UI_DNS_VISIBLE = 3_int32              !< HostWindowVisible.
! ImGuiDockRequestType
integer(int32), parameter :: UI_DREQ_NONE = 0_int32   !< None.
integer(int32), parameter :: UI_DREQ_DOCK = 1_int32   !< Dock.
integer(int32), parameter :: UI_DREQ_UNDOCK = 2_int32 !< Undock.
integer(int32), parameter :: UI_DREQ_SPLIT = 3_int32  !< Split (the dock builder's, processed at once).

type :: ui_dock_node
   !< A dock node (`ImGuiDockNode`): a split node or a leaf of the tiling tree. Handles are 1-based slots of
   !< `ui_dock_context%nodes`, 0 for none.
   logical         :: in_use = .false.                   !< The slot holds a node.
   integer(int32)  :: id = 0_int32                       !< ID (`ImGuiID`).
   integer(int32)  :: shared_flags = 0_int32             !< SharedFlags (inherited from the root).
   integer(int32)  :: local_flags = 0_int32              !< LocalFlags.
   integer(int32)  :: local_flags_in_windows = 0_int32   !< LocalFlagsInWindows.
   integer(int32)  :: merged_flags = 0_int32             !< MergedFlags.
   integer(int32)  :: state = UI_DNS_UNKNOWN             !< State (`ImGuiDockNodeState`).
   integer(int32)  :: parent = 0_int32                   !< ParentNode.
   integer(int32)  :: child(2) = 0_int32                 !< ChildNodes (left/up, right/down).
   integer(int32), allocatable :: windows(:)             !< Windows docked (handles, unordered: the tabs give the order).
   integer(int32)  :: n_windows = 0_int32                !< Windows.Size.
   real(c_float)   :: pos(2) = 0.0_c_float               !< Pos [pixels].
   real(c_float)   :: size(2) = 0.0_c_float              !< Size [pixels].
   real(c_float)   :: size_ref(2) = 0.0_c_float          !< SizeRef: last size written explicitly [pixels].
   integer(int32)  :: split_axis = -1_int32              !< SplitAxis (0 x, 1 y, -1 none).
   integer(int32)  :: last_bg_color = -1_int32           !< LastBgColor (`ImU32`, IM_COL32_WHITE at first).
   integer(int32)  :: host_window = 0_int32              !< HostWindow.
   integer(int32)  :: visible_window = 0_int32           !< VisibleWindow.
   integer(int32)  :: central_node = 0_int32             !< CentralNode (a root's).
   integer(int32)  :: only_node_with_windows = 0_int32   !< OnlyNodeWithWindows (a root's).
   integer(int32)  :: count_node_with_windows = 0_int32  !< CountNodeWithWindows (a root's).
   integer(int32)  :: last_frame_alive = -1_int32        !< LastFrameAlive.
   integer(int32)  :: last_frame_active = -1_int32       !< LastFrameActive.
   integer(int32)  :: last_frame_focused = -1_int32      !< LastFrameFocused.
   integer(int32)  :: last_focused_node_id = 0_int32     !< LastFocusedNodeId (a root's).
   integer(int32)  :: selected_tab_id = 0_int32          !< SelectedTabId (a leaf's).
   integer(int32)  :: want_close_tab_id = 0_int32        !< WantCloseTabId.
   integer(int32)  :: authority_for_pos = UI_AUTH_DOCK_NODE  !< AuthorityForPos.
   integer(int32)  :: authority_for_size = UI_AUTH_DOCK_NODE !< AuthorityForSize.
   integer(int32)  :: authority_for_viewport = UI_AUTH_AUTO  !< AuthorityForViewport.
   logical         :: is_visible = .true.                !< IsVisible.
   logical         :: is_focused = .false.               !< IsFocused.
   logical         :: is_bg_drawn_this_frame = .false.   !< IsBgDrawnThisFrame.
   logical         :: has_close_button = .false.         !< HasCloseButton.
   logical         :: has_window_menu_button = .false.   !< HasWindowMenuButton.
   logical         :: has_central_node_child = .false.   !< HasCentralNodeChild.
   logical         :: want_close_all = .false.           !< WantCloseAll.
   logical         :: want_lock_size_once = .false.      !< WantLockSizeOnce.
   logical         :: want_mouse_move = .false.          !< WantMouseMove.
   logical         :: want_hidden_tab_bar_update = .false. !< WantHiddenTabBarUpdate.
   logical         :: want_hidden_tab_bar_toggle = .false. !< WantHiddenTabBarToggle.
   integer(int32)  :: tab_bar = 0_int32                  !< TabBar: its tab bar (a handle of `ctx%tab_bars`, 0: none).
endtype ui_dock_node

type :: ui_dock_request
   !< A dock request (`ImGuiDockRequest`), queued by a drop or an undock and processed by the next `NewFrame`.
   integer(int32) :: kind = UI_DREQ_NONE          !< Type.
   integer(int32) :: target_window = 0_int32      !< DockTargetWindow.
   integer(int32) :: target_node = 0_int32        !< DockTargetNode (handle).
   integer(int32) :: payload_window = 0_int32     !< DockPayload.
   integer(int32) :: split_dir = -1_int32         !< DockSplitDir (`ImGuiDir`).
   real(c_float)  :: split_ratio = 0.5_c_float    !< DockSplitRatio.
   logical        :: split_outer = .false.        !< DockSplitOuter.
   integer(int32) :: undock_window = 0_int32      !< UndockTargetWindow.
   integer(int32) :: undock_node = 0_int32        !< UndockTargetNode (handle).
endtype ui_dock_request

type :: ui_dock_node_settings
   !< A node of the saved layout (`ImGuiDockNodeSettings`), as FIGURE's INI keeps it (figure_ui_settings, K8).
   integer(int32) :: id = 0_int32               !< ID.
   integer(int32) :: parent_id = 0_int32        !< ParentNodeId (0: a root).
   integer(int32) :: selected_tab_id = 0_int32  !< SelectedTabId.
   integer(int32) :: split_axis = -1_int32      !< SplitAxis (0 x, 1 y, -1 none).
   integer(int32) :: depth = 0_int32            !< Depth (0: a root).
   integer(int32) :: flags = 0_int32            !< Flags (the saved local flags).
   real(c_float)  :: pos(2) = [0.0_c_float, 0.0_c_float] !< Pos [pixels].
   real(c_float)  :: size(2) = [0.0_c_float, 0.0_c_float] !< Size [pixels].
   real(c_float)  :: size_ref(2) = [0.0_c_float, 0.0_c_float] !< SizeRef [pixels].
endtype ui_dock_node_settings

type :: ui_dock_context
   !< The docking's state (`ImGuiDockContext`): the nodes and the queued requests.
   type(ui_dock_node), allocatable :: nodes(:)     !< Nodes, by handle (a slot `in_use` or free).
   integer(int32)  :: n_nodes = 0_int32            !< Slots used so far (the high-water mark).
   type(ui_dock_request), allocatable :: requests(:) !< Requests queued.
   integer(int32)  :: n_requests = 0_int32         !< Requests.Size.
   integer(int32), allocatable :: sorted(:)        !< Work: handles sorted by unsigned ID (`ui_dock_sorted`).
   logical         :: want_full_rebuild = .false.  !< WantFullRebuild.
   type(ui_dock_node_settings), allocatable :: node_settings(:) !< NodesSettings: the nodes read, built when applied.
   integer(int32)  :: n_node_settings = 0_int32    !< NodesSettings.Size.
endtype ui_dock_context

contains
   subroutine ui_dock_queue_request(dc, req)
   !< A request queued (`Requests.push_back`), the queue grown by doubling.
   type(ui_dock_context), intent(inout) :: dc  !< Dock context.
   type(ui_dock_request), intent(in)    :: req !< Request.
   type(ui_dock_request), allocatable   :: grown(:) !< Queue grown.

   if (.not. allocated(dc%requests)) allocate(dc%requests(4))
   if (dc%n_requests >= size(dc%requests, kind=int32)) then
      allocate(grown(2_int32 * size(dc%requests, kind=int32)))
      grown(1:dc%n_requests) = dc%requests(1:dc%n_requests)
      call move_alloc(grown, dc%requests)
   endif
   dc%n_requests = dc%n_requests + 1_int32
   dc%requests(dc%n_requests) = req
   endsubroutine ui_dock_queue_request

   subroutine ui_dock_queue_undock_window(dc, w)
   !< `DockContextQueueUndockWindow(ctx, window)`: the window undocked by the next `NewFrame` (a docked window's tab
   !< dragged out of its tab bar: figure_ui_tabbar's `TabItemEx`).
   type(ui_dock_context), intent(inout) :: dc  !< Dock context.
   integer(int32),        intent(in)    :: w   !< Window.
   type(ui_dock_request)                :: req !< Request.

   req%kind = UI_DREQ_UNDOCK
   req%undock_window = w
   call ui_dock_queue_request(dc, req)
   endsubroutine ui_dock_queue_undock_window

   pure function ui_dock_ult(a, b) result(lt)
   !< `a < b` as unsigned 32-bit integers (`ImGuiID`s compared as `ImGuiStorage` sorts them).
   integer(int32), intent(in) :: a  !< Left.
   integer(int32), intent(in) :: b  !< Right.
   logical                    :: lt !< a < b, unsigned.

   lt = iand(int(a, int64), 4294967295_int64) < iand(int(b, int64), 4294967295_int64)
   endfunction ui_dock_ult

   pure function ui_dock_find_node(dc, id) result(n)
   !< `DockContextFindNodeByID(id)`: the node of an ID (0: none, or `id` 0).
   type(ui_dock_context), intent(in) :: dc !< Dock context.
   integer(int32),        intent(in) :: id !< Node ID.
   integer(int32)                    :: n  !< Node.

   if (id /= 0_int32) then
      do n = 1_int32, dc%n_nodes
         if (dc%nodes(n)%in_use .and. dc%nodes(n)%id == id) return
      enddo
   endif
   n = 0_int32
   endfunction ui_dock_find_node

   pure function ui_dock_gen_node_id(dc) result(id)
   !< `DockContextGenNodeID()`: the smallest ID from 1 that no node has.
   type(ui_dock_context), intent(in) :: dc !< Dock context.
   integer(int32)                    :: id !< ID.

   id = 1_int32
   do while (ui_dock_find_node(dc, id) /= 0_int32)
      id = id + 1_int32
   enddo
   endfunction ui_dock_gen_node_id

   function ui_dock_add_node_slot(dc, id) result(n)
   !< A node of the ID in a free slot, as `ImGuiDockNode(id)` constructs it (the slots grown by doubling).
   type(ui_dock_context), intent(inout) :: dc !< Dock context.
   integer(int32),        intent(in)    :: id !< Node ID (not 0).
   integer(int32)                       :: n  !< Node.
   type(ui_dock_node), allocatable      :: grown(:) !< Slots grown.

   if (.not. allocated(dc%nodes)) allocate(dc%nodes(8))
   do n = 1_int32, dc%n_nodes
      if (.not. dc%nodes(n)%in_use) exit
   enddo
   if (n > dc%n_nodes) then
      if (dc%n_nodes >= size(dc%nodes, kind=int32)) then
         allocate(grown(2_int32 * size(dc%nodes, kind=int32)))
         grown(1:dc%n_nodes) = dc%nodes(1:dc%n_nodes)
         if (allocated(dc%nodes)) deallocate(dc%nodes) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
         call move_alloc(grown, dc%nodes)
      endif
      dc%n_nodes = dc%n_nodes + 1_int32
      n = dc%n_nodes
   endif
   call reset_node(dc%nodes(n))
   dc%nodes(n)%in_use = .true.
   dc%nodes(n)%id = id
   endfunction ui_dock_add_node_slot

   subroutine ui_dock_delete_node_slot(dc, n)
   !< The slot of a node freed (`IM_DELETE(node)`).
   type(ui_dock_context), intent(inout) :: dc !< Dock context.
   integer(int32),        intent(in)    :: n  !< Node.

   call reset_node(dc%nodes(n))
   dc%nodes(n)%in_use = .false.
   endsubroutine ui_dock_delete_node_slot

   subroutine reset_node(node)
   !< A node's values as `ImGuiDockNode`'s constructor sets them (its arrays kept for reuse).
   type(ui_dock_node), intent(inout) :: node !< Node.

   node%id = 0_int32
   node%shared_flags = 0_int32
   node%local_flags = 0_int32
   node%local_flags_in_windows = 0_int32
   node%merged_flags = 0_int32
   node%state = UI_DNS_UNKNOWN
   node%parent = 0_int32
   node%child = 0_int32
   node%n_windows = 0_int32
   node%pos = 0.0_c_float
   node%size = 0.0_c_float
   node%size_ref = 0.0_c_float
   node%split_axis = -1_int32
   node%last_bg_color = -1_int32
   node%host_window = 0_int32
   node%visible_window = 0_int32
   node%central_node = 0_int32
   node%only_node_with_windows = 0_int32
   node%count_node_with_windows = 0_int32
   node%last_frame_alive = -1_int32
   node%last_frame_active = -1_int32
   node%last_frame_focused = -1_int32
   node%last_focused_node_id = 0_int32
   node%selected_tab_id = 0_int32
   node%want_close_tab_id = 0_int32
   node%authority_for_pos = UI_AUTH_DOCK_NODE
   node%authority_for_size = UI_AUTH_DOCK_NODE
   node%authority_for_viewport = UI_AUTH_AUTO
   node%is_visible = .true.
   node%is_focused = .false.
   node%is_bg_drawn_this_frame = .false.
   node%has_close_button = .false.
   node%has_window_menu_button = .false.
   node%has_central_node_child = .false.
   node%want_close_all = .false.
   node%want_lock_size_once = .false.
   node%want_mouse_move = .false.
   node%want_hidden_tab_bar_update = .false.
   node%want_hidden_tab_bar_toggle = .false.
   node%tab_bar = 0_int32
   endsubroutine reset_node

   subroutine ui_dock_sorted(dc, count)
   !< `dc%sorted(1:count)`: the nodes' handles in the order of their unsigned IDs (`ImGuiStorage`'s order).
   type(ui_dock_context), intent(inout) :: dc    !< Dock context.
   integer(int32),        intent(out)   :: count !< Nodes.
   integer(int32)                       :: n     !< Node.
   integer(int32)                       :: k     !< Position.
   integer(int32)                       :: h     !< Handle moved.

   if (.not. allocated(dc%sorted)) allocate(dc%sorted(8))
   if (size(dc%sorted, kind=int32) < dc%n_nodes) then
      deallocate(dc%sorted)
      allocate(dc%sorted(size(dc%nodes)))
   endif
   count = 0_int32
   do n = 1_int32, dc%n_nodes
      if (.not. dc%nodes(n)%in_use) cycle
      count = count + 1_int32
      dc%sorted(count) = n
   enddo
   do n = 2_int32, count ! insertion sort: a handful of nodes
      h = dc%sorted(n)
      k = n - 1_int32
      do while (k >= 1_int32)
         if (.not. ui_dock_ult(dc%nodes(h)%id, dc%nodes(dc%sorted(k))%id)) exit
         dc%sorted(k + 1_int32) = dc%sorted(k)
         k = k - 1_int32
      enddo
      dc%sorted(k + 1_int32) = h
   enddo
   endsubroutine ui_dock_sorted

   pure function ui_dock_root(dc, n) result(r)
   !< `DockNodeGetRootNode(node)`.
   type(ui_dock_context), intent(in) :: dc !< Dock context.
   integer(int32),        intent(in) :: n  !< Node.
   integer(int32)                    :: r  !< Root.

   r = n
   do while (dc%nodes(r)%parent /= 0_int32)
      r = dc%nodes(r)%parent
   enddo
   endfunction ui_dock_root

   elemental function ui_dock_is_root(node) result(yes)
   !< `IsRootNode()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< No parent.

   yes = node%parent == 0_int32
   endfunction ui_dock_is_root

   elemental function ui_dock_is_dock_space(node) result(yes)
   !< `IsDockSpace()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< A dock space.

   yes = iand(node%merged_flags, UI_DNF_DOCK_SPACE) /= 0_int32
   endfunction ui_dock_is_dock_space

   elemental function ui_dock_is_floating(node) result(yes)
   !< `IsFloatingNode()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< A root that is not a dock space.

   yes = node%parent == 0_int32 .and. iand(node%merged_flags, UI_DNF_DOCK_SPACE) == 0_int32
   endfunction ui_dock_is_floating

   elemental function ui_dock_is_central(node) result(yes)
   !< `IsCentralNode()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< The central node.

   yes = iand(node%merged_flags, UI_DNF_CENTRAL_NODE) /= 0_int32
   endfunction ui_dock_is_central

   elemental function ui_dock_is_hidden_tab_bar(node) result(yes)
   !< `IsHiddenTabBar()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< Tab bar hidden.

   yes = iand(node%merged_flags, UI_DNF_HIDDEN_TAB_BAR) /= 0_int32
   endfunction ui_dock_is_hidden_tab_bar

   elemental function ui_dock_is_no_tab_bar(node) result(yes)
   !< `IsNoTabBar()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< No tab bar.

   yes = iand(node%merged_flags, UI_DNF_NO_TAB_BAR) /= 0_int32
   endfunction ui_dock_is_no_tab_bar

   elemental function ui_dock_is_split(node) result(yes)
   !< `IsSplitNode()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< Split.

   yes = node%child(1) /= 0_int32
   endfunction ui_dock_is_split

   elemental function ui_dock_is_leaf(node) result(yes)
   !< `IsLeafNode()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< A leaf.

   yes = node%child(1) == 0_int32
   endfunction ui_dock_is_leaf

   elemental function ui_dock_is_empty(node) result(yes)
   !< `IsEmpty()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   logical                        :: yes  !< A leaf without windows.

   yes = node%child(1) == 0_int32 .and. node%n_windows == 0_int32
   endfunction ui_dock_is_empty

   pure function ui_dock_rect(node) result(r)
   !< `Rect()`.
   type(ui_dock_node), intent(in) :: node !< Node.
   real(c_float)                  :: r(4) !< Min, max.

   r = [node%pos(1), node%pos(2), node%pos(1) + node%size(1), node%pos(2) + node%size(2)]
   endfunction ui_dock_rect

   elemental subroutine ui_dock_update_merged_flags(node)
   !< `UpdateMergedFlags()`.
   type(ui_dock_node), intent(inout) :: node !< Node.

   node%merged_flags = ior(ior(node%shared_flags, node%local_flags), node%local_flags_in_windows)
   endsubroutine ui_dock_update_merged_flags

   elemental subroutine ui_dock_set_local_flags(node, flags)
   !< `SetLocalFlags(flags)`.
   type(ui_dock_node), intent(inout) :: node  !< Node.
   integer(int32),     intent(in)    :: flags !< Local flags.

   node%local_flags = flags
   call ui_dock_update_merged_flags(node)
   endsubroutine ui_dock_set_local_flags
endmodule figure_ui_dock_data
