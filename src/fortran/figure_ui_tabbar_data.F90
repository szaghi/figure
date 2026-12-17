!< figure_ui_tabbar_data, the core's tab bars' data: tab bars, their tabs, the private flags.
module figure_ui_tabbar_data
!< figure_ui_tabbar_data, the core's tab bars' data: tab bars, their tabs, the private flags.
!<
!< szaghi/figure#15 P24, Implementation B of the core. The types of Dear ImGui 1.93's tab bars (imgui_internal.h,
!< section "Tab bar, Tab item support"): a `ui_tab_bar` is an `ImGuiTabBar`, its tabs `ui_tab_item`s
!< (`ImGuiTabItem`) in visible order in `tabs(1:n_tabs)` (Dear ImGui's `Tabs[0:Size-1]`: a tab's index here is its
!< order plus one). The context (figure_ui_context) holds the tab bars by integer handle (`ctx%tab_bars(1:n)`, 0:
!< none), the explicit ones (`BeginTabBar`) found by their ID as Dear ImGui's `g.TabBars` pool, the dock nodes' ones
!< (`ImGuiTabBarFlags_DockNode`, owned by a node) allocated by handle and never looked up by ID; the stack of the tab
!< bars begun (`g.CurrentTabBarStack`) holds handles too.
!<
!< The tabs are an array of derived type (as the context's windows and the tables' columns): a bar has a handful of
!< tabs, its loops run a few times per frame, and the reordering and the sorts move whole tabs as Dear ImGui's
!< `memmove` and `ImQsort` do. The names of the tabs submitted in a frame are appended to one byte buffer per bar
!< (`names`, Dear ImGui's `TabsNames`), grown by doubling and cleared by the layout, so that a frame allocates nothing
!< once the buffer is large enough; a docked window's tab is named by its window. The shrink buffer of the layout
!< (`g.ShrinkWidthBuffer`) is kept by each bar, grown with its tabs. Defaults are Dear ImGui's constructors'
!< (`LastFrameVisible`, `LastFrameSelected` -1, `RequestedWidth` -1, `NameOffset` -1, a bar's frames -1 and its
!< `LastTabItemIdx` none).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32

implicit none
private
public :: ui_tab_item, ui_tab_bar
public :: UI_TAB_BAR_DOCK_NODE, UI_TAB_BAR_IS_FOCUSED, UI_TAB_BAR_SAVE_SETTINGS
public :: UI_TAB_ITEM_SECTION_MASK, UI_TAB_ITEM_NO_CLOSE_BUTTON, UI_TAB_ITEM_FLAGS_BUTTON, UI_TAB_ITEM_INVISIBLE
public :: UI_TAB_ITEM_UNSORTED

integer(int32), parameter :: UI_TAB_BAR_DOCK_NODE = 1048576_int32     !< ImGuiTabBarFlags_DockNode (1 << 20).
integer(int32), parameter :: UI_TAB_BAR_IS_FOCUSED = 2097152_int32    !< ImGuiTabBarFlags_IsFocused (1 << 21).
integer(int32), parameter :: UI_TAB_BAR_SAVE_SETTINGS = 4194304_int32 !< ImGuiTabBarFlags_SaveSettings (1 << 22).
integer(int32), parameter :: UI_TAB_ITEM_SECTION_MASK = 192_int32     !< ImGuiTabItemFlags_SectionMask_ (Leading |
                                                                       !< Trailing).
integer(int32), parameter :: UI_TAB_ITEM_NO_CLOSE_BUTTON = 1048576_int32 !< ImGuiTabItemFlags_NoCloseButton (1 << 20).
integer(int32), parameter :: UI_TAB_ITEM_FLAGS_BUTTON = 2097152_int32       !< ImGuiTabItemFlags_Button (1 << 21).
integer(int32), parameter :: UI_TAB_ITEM_INVISIBLE = 4194304_int32    !< ImGuiTabItemFlags_Invisible (1 << 22).
integer(int32), parameter :: UI_TAB_ITEM_UNSORTED = 8388608_int32     !< ImGuiTabItemFlags_Unsorted (1 << 23).

type :: ui_tab_item
   !< A tab of a tab bar (`ImGuiTabItem`).
   integer(int32) :: id = 0_int32                       !< ID.
   integer(int32) :: flags = 0_int32                    !< Flags (ImGuiTabItemFlags, the private ones included).
   integer(int32) :: window = 0_int32                   !< Window of a dock node's tab (handle, 0: none).
   integer(int32) :: last_frame_visible = -1_int32      !< LastFrameVisible: the tab submitted.
   integer(int32) :: last_frame_selected = -1_int32     !< LastFrameSelected.
   real(c_float)  :: offset = 0.0_c_float               !< Offset: from the bar's left [pixels].
   real(c_float)  :: width = 0.0_c_float                !< Width displayed [pixels].
   real(c_float)  :: content_width = 0.0_c_float        !< ContentWidth: label and padding [pixels].
   real(c_float)  :: requested_width = -1.0_c_float     !< RequestedWidth (-1: none) [pixels].
   integer(int32) :: name_offset = -1_int32             !< NameOffset: 0-based offset in the bar's names (-1: none).
   integer(int32) :: name_len = 0_int32                 !< The name's length [bytes] (Dear ImGui's terminating zero).
   integer(int32) :: begin_order = -1_int32             !< BeginOrder: submission order this frame.
   integer(int32) :: index_during_layout = -1_int32     !< IndexDuringLayout (0-based).
   logical        :: want_close = .false.               !< WantClose: closed by `SetTabItemClosed` or its button.
   logical        :: contents_is_visible = .false.      !< ContentsIsVisible.
endtype ui_tab_item

type :: ui_tab_bar
   !< A tab bar (`ImGuiTabBar`).
   logical        :: in_use = .false.                       !< The handle holds a bar.
   logical        :: keyed = .false.                        !< Found by its ID (`g.TabBars`), else a dock node's.
   integer(int32) :: window = 0_int32                       !< Window it was last begun in (handle).
   type(ui_tab_item), allocatable :: tabs(:)                !< Tabs, in visible order.
   integer(int32) :: n_tabs = 0_int32                       !< Tabs.
   integer(int32) :: flags = 0_int32                        !< Flags (ImGuiTabBarFlags, the private ones included).
   integer(int32) :: id = 0_int32                           !< ID.
   integer(int32) :: selected_tab_id = 0_int32              !< SelectedTabId.
   integer(int32) :: next_selected_tab_id = 0_int32         !< NextSelectedTabId.
   integer(int32) :: next_scroll_to_tab_id = 0_int32        !< NextScrollToTabId.
   integer(int32) :: visible_tab_contents_id = 0_int32      !< VisibleTabContentsId.
   integer(int32) :: curr_frame_visible = -1_int32          !< CurrFrameVisible.
   integer(int32) :: prev_frame_visible = -1_int32          !< PrevFrameVisible.
   real(c_float)  :: bar_rect(4) = 0.0_c_float              !< BarRect [pixels].
   real(c_float)  :: bar_rect_prev_width = 0.0_c_float      !< BarRectPrevWidth.
   real(c_float)  :: curr_tabs_contents_height = 0.0_c_float !< CurrTabsContentsHeight.
   real(c_float)  :: prev_tabs_contents_height = 0.0_c_float !< PrevTabsContentsHeight.
   real(c_float)  :: width_all_tabs = 0.0_c_float           !< WidthAllTabs.
   real(c_float)  :: width_all_tabs_ideal = 0.0_c_float     !< WidthAllTabsIdeal.
   real(c_float)  :: scrolling_anim = 0.0_c_float           !< ScrollingAnim.
   real(c_float)  :: scrolling_target = 0.0_c_float         !< ScrollingTarget.
   real(c_float)  :: scrolling_target_dist_to_visibility = 0.0_c_float !< ScrollingTargetDistToVisibility.
   real(c_float)  :: scrolling_speed = 0.0_c_float          !< ScrollingSpeed.
   real(c_float)  :: scrolling_rect_min_x = 0.0_c_float     !< ScrollingRectMinX.
   real(c_float)  :: scrolling_rect_max_x = 0.0_c_float     !< ScrollingRectMaxX.
   real(c_float)  :: separator_min_x = 0.0_c_float          !< SeparatorMinX.
   real(c_float)  :: separator_max_x = 0.0_c_float          !< SeparatorMaxX.
   integer(int32) :: reorder_request_tab_id = 0_int32       !< ReorderRequestTabId.
   integer(int32) :: reorder_request_offset = 0_int32       !< ReorderRequestOffset.
   integer(int32) :: begin_count = 0_int32                  !< BeginCount.
   logical        :: want_layout = .false.                  !< WantLayout.
   logical        :: visible_tab_was_submitted = .false.    !< VisibleTabWasSubmitted.
   logical        :: last_tab_item_contents_appearing = .false. !< LastTabItemContentsAppearing.
   logical        :: tabs_added_new = .false.               !< TabsAddedNew.
   logical        :: scroll_button_enabled = .false.        !< ScrollButtonEnabled.
   integer(int32) :: tabs_active_count = 0_int32            !< TabsActiveCount.
   integer(int32) :: last_tab_item_idx = 0_int32            !< LastTabItemIdx + 1 (0: none).
   real(c_float)  :: item_spacing_y = 0.0_c_float           !< ItemSpacingY.
   real(c_float)  :: frame_padding(2) = 0.0_c_float         !< FramePadding locked at Begin.
   real(c_float)  :: backup_cursor_pos(2) = 0.0_c_float     !< BackupCursorPos.
   character(len=:), allocatable :: names                   !< TabsNames: the names of this frame, each followed by a
                                                            !< zero byte.
   integer(int32) :: names_len = 0_int32                    !< Bytes used in `names`.
   integer(int32), allocatable :: shrink_index(:)           !< ShrinkWidthBuffer: the tabs' indices (0-based).
   real(c_float),  allocatable :: shrink_width(:)           !< ... their widths.
   real(c_float),  allocatable :: shrink_initial(:)         !< ... their initial widths.
endtype ui_tab_bar
endmodule figure_ui_tabbar_data
