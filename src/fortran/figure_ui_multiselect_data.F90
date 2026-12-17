!< figure_ui_multiselect_data, the core's multi-selection data: the scopes being submitted, their persistent states, the
!< box-selection.
module figure_ui_multiselect_data
!< figure_ui_multiselect_data, the core's multi-selection data: the scopes being submitted, their persistent states, the
!< box-selection.
!<
!< szaghi/figure#15 P21, Implementation B of the core. The types of Dear ImGui 1.93's multi-selection (imgui.h's
!< `ImGuiMultiSelectIO` and `ImGuiSelectionRequest`, imgui_internal.h section "Multi-select support"):
!<
!< - `ui_ms_temp` (`ImGuiMultiSelectTempData` with its `ImGuiMultiSelectIO`): a multi-selection scope between
!<   `BeginMultiSelect` and `EndMultiSelect`, one per nesting level (the context's `ms_temp(1:ms_stacked)`, Dear
!<   ImGui's `MultiSelectTempData[]` and `CurrentMultiSelect` its last one); its requests (`ImGuiSelectionRequest`:
!<   `SetAll`, `SetRange`) as arrays, grown by doubling and kept from frame to frame (Dear ImGui keeps the vector's
!<   buffer), the range source and the focused item as `ImGuiSelectionUserData` (64-bit, -1 invalid);
!< - `ui_ms_state` (`ImGuiMultiSelectState`): what a scope keeps between frames, found by the scope's ID (the context's
!<   `ms_states(1:n_ms_states)`, Dear ImGui's `MultiSelectStorage` pool): the range source, its selected state, the
!<   focused item, the last selection size given to Begin;
!< - `ui_box_select` (`ImGuiBoxSelectState`): the one box-selection of the context, its start and end in the window's
!<   contents' space (so that scrolling keeps them), its rectangles of the previous and current frames, the unclipped
!<   region a scrolled box needs submitted.
!<
!< Rectangles are `(x0, y0, x1, y1)`, Dear ImGui's `ImRect` Min and Max.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64

implicit none
private
public :: ui_ms_temp, ui_ms_state, ui_box_select, ms_temp_clear, ms_add_request
public :: UI_SEL_INVALID, UI_SEL_REQ_NONE, UI_SEL_REQ_SET_ALL, UI_SEL_REQ_SET_RANGE

integer(int64), parameter :: UI_SEL_INVALID = -1_int64     !< ImGuiSelectionUserData_Invalid.
integer(int32), parameter :: UI_SEL_REQ_NONE = 0_int32      !< ImGuiSelectionRequestType_None.
integer(int32), parameter :: UI_SEL_REQ_SET_ALL = 1_int32   !< ImGuiSelectionRequestType_SetAll.
integer(int32), parameter :: UI_SEL_REQ_SET_RANGE = 2_int32 !< ImGuiSelectionRequestType_SetRange.

type :: ui_ms_temp
   !< A multi-selection scope being submitted (`ImGuiMultiSelectTempData` and its `IO`).
   ! IO (ImGuiMultiSelectIO)
   integer(int32), allocatable :: req_type(:)              !< Requests[].Type.
   logical,        allocatable :: req_selected(:)          !< Requests[].Selected.
   integer(int32), allocatable :: req_direction(:)         !< Requests[].RangeDirection (+1, -1).
   integer(int64), allocatable :: req_first(:)             !< Requests[].RangeFirstItem.
   integer(int64), allocatable :: req_last(:)              !< Requests[].RangeLastItem (inclusive).
   integer(int32) :: n_req = 0_int32                       !< Requests.Size.
   integer(int64) :: range_src_item = UI_SEL_INVALID       !< IO.RangeSrcItem.
   integer(int64) :: nav_id_item = UI_SEL_INVALID          !< IO.NavIdItem.
   logical        :: nav_id_selected = .false.             !< IO.NavIdSelected.
   logical        :: range_src_reset = .false.             !< IO.RangeSrcReset.
   integer(int32) :: items_count = 0_int32                 !< IO.ItemsCount.
   ! the scope
   integer(int32) :: storage = 0_int32                     !< Storage: the persistent state (context's `ms_states`).
   integer(int32) :: window = 0_int32                      !< Storage->Window: the window it is submitted in.
   integer(int32) :: focus_scope_id = 0_int32              !< FocusScopeId.
   integer(int32) :: flags = 0_int32                       !< Flags (ImGuiMultiSelectFlags).
   real(c_float)  :: scope_rect_min(2) = 0.0_c_float       !< ScopeRectMin.
   real(c_float)  :: backup_cursor_max_pos(2) = 0.0_c_float !< BackupCursorMaxPos.
   integer(int32) :: box_select_id = 0_int32               !< BoxSelectId.
   integer(int32) :: key_mods = 0_int32                    !< KeyMods.
   integer(int32) :: loop_request_set_all = -1_int32       !< LoopRequestSetAll: -1 none, 0 clear, 1 select all.
   logical        :: is_end_io = .false.                   !< IsEndIO.
   logical        :: is_focused = .false.                  !< IsFocused.
   logical        :: is_keyboard_set_range = .false.       !< IsKeyboardSetRange.
   logical        :: nav_id_passed_by = .false.            !< NavIdPassedBy.
   logical        :: range_src_passed_by = .false.         !< RangeSrcPassedBy.
   logical        :: range_dst_passed_by = .false.         !< RangeDstPassedBy.
   logical        :: is_sole_or_unknown_selection_size = .false. !< IsSoleOrUnknownSelectionSize.
endtype ui_ms_temp

type :: ui_ms_state
   !< A multi-selection scope's persistent state (`ImGuiMultiSelectState`).
   integer(int32) :: window = 0_int32                  !< Window.
   integer(int32) :: id = 0_int32                      !< ID.
   integer(int32) :: last_frame_active = 0_int32       !< LastFrameActive.
   integer(int32) :: last_selection_size = 0_int32     !< LastSelectionSize (-1: unknown).
   integer(int32) :: range_selected = -1_int32         !< RangeSelected: -1 none, 0, 1.
   integer(int32) :: nav_id_selected = -1_int32        !< NavIdSelected: -1 none, 0, 1.
   integer(int64) :: range_src_item = UI_SEL_INVALID   !< RangeSrcItem.
   integer(int64) :: nav_id_item = UI_SEL_INVALID      !< NavIdItem.
endtype ui_ms_state

type :: ui_box_select
   !< The box-selection (`ImGuiBoxSelectState`).
   integer(int32) :: id = 0_int32                          !< ID.
   logical        :: is_active = .false.                   !< IsActive.
   logical        :: is_starting = .false.                 !< IsStarting.
   logical        :: is_started_from_void = .false.        !< IsStartedFromVoid.
   logical        :: is_started_set_nav_id_once = .false.  !< IsStartedSetNavIdOnce.
   logical        :: request_clear = .false.               !< RequestClear.
   integer(int32) :: key_mods = 0_int32                    !< KeyMods.
   real(c_float)  :: start_pos_rel(2) = 0.0_c_float        !< StartPosRel.
   real(c_float)  :: end_pos_rel(2) = 0.0_c_float          !< EndPosRel.
   real(c_float)  :: scroll_accum(2) = 0.0_c_float         !< ScrollAccum.
   integer(int32) :: window = 0_int32                      !< Window.
   logical        :: unclip_mode = .false.                 !< UnclipMode.
   real(c_float)  :: unclip_rect(4) = 0.0_c_float          !< UnclipRect.
   real(c_float)  :: unclip_rects(4, 2) = 0.0_c_float      !< UnclipRects[2].
   real(c_float)  :: rect_prev(4) = 0.0_c_float            !< BoxSelectRectPrev.
   real(c_float)  :: rect_curr(4) = 0.0_c_float            !< BoxSelectRectCurr.
endtype ui_box_select

contains
   pure subroutine ms_temp_clear(ms)
   !< `ImGuiMultiSelectTempData::Clear()`: every field zeroed but the requests' buffers (emptied), the IO's items
   !< invalid.
   type(ui_ms_temp), intent(inout) :: ms !< Scope.

   ms%n_req = 0_int32
   ms%range_src_item = UI_SEL_INVALID
   ms%nav_id_item = UI_SEL_INVALID
   ms%nav_id_selected = .false.
   ms%range_src_reset = .false.
   ms%items_count = 0_int32
   ms%storage = 0_int32
   ms%window = 0_int32
   ms%focus_scope_id = 0_int32
   ms%flags = 0_int32
   ms%scope_rect_min = 0.0_c_float
   ms%backup_cursor_max_pos = 0.0_c_float
   ms%box_select_id = 0_int32
   ms%key_mods = 0_int32
   ms%loop_request_set_all = 0_int32
   ms%is_end_io = .false.
   ms%is_focused = .false.
   ms%is_keyboard_set_range = .false.
   ms%nav_id_passed_by = .false.
   ms%range_src_passed_by = .false.
   ms%range_dst_passed_by = .false.
   ms%is_sole_or_unknown_selection_size = .false.
   endsubroutine ms_temp_clear

   pure subroutine ms_add_request(ms, rtype, selected, direction, first, last)
   !< A request appended (`Requests.push_back`), the arrays grown by doubling.
   type(ui_ms_temp), intent(inout) :: ms        !< Scope.
   integer(int32),   intent(in)    :: rtype     !< Type.
   logical,          intent(in)    :: selected  !< Selected.
   integer(int32),   intent(in)    :: direction !< Range direction.
   integer(int64),   intent(in)    :: first     !< First item.
   integer(int64),   intent(in)    :: last      !< Last item.
   integer(int32),   allocatable   :: ti(:)     !< Grown integers.
   logical,          allocatable   :: tl(:)     !< Grown logicals.
   integer(int64),   allocatable   :: tk(:)     !< Grown items.
   integer(int32)                  :: cap       !< Capacity.

   if (.not. allocated(ms%req_type)) then
      allocate(ms%req_type(4), ms%req_selected(4), ms%req_direction(4), ms%req_first(4), ms%req_last(4))
   endif
   cap = size(ms%req_type, kind=int32)
   if (ms%n_req >= cap) then
      allocate(ti(2_int32 * cap))
      ti(1:cap) = ms%req_type
      call move_alloc(ti, ms%req_type)
      allocate(tl(2_int32 * cap))
      tl(1:cap) = ms%req_selected
      call move_alloc(tl, ms%req_selected)
      allocate(ti(2_int32 * cap))
      ti(1:cap) = ms%req_direction
      call move_alloc(ti, ms%req_direction)
      allocate(tk(2_int32 * cap))
      tk(1:cap) = ms%req_first
      call move_alloc(tk, ms%req_first)
      allocate(tk(2_int32 * cap))
      tk(1:cap) = ms%req_last
      call move_alloc(tk, ms%req_last)
   endif
   ms%n_req = ms%n_req + 1_int32
   ms%req_type(ms%n_req) = rtype
   ms%req_selected(ms%n_req) = selected
   ms%req_direction(ms%n_req) = direction
   ms%req_first(ms%n_req) = first
   ms%req_last(ms%n_req) = last
   endsubroutine ms_add_request
endmodule figure_ui_multiselect_data
