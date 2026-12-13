!< figure_test_ui_multiselect_state, figure_test_ui_multiselect's UI, events and checks.
module figure_test_ui_multiselect_state
!< figure_test_ui_multiselect_state, figure_test_ui_multiselect's UI, events and checks.
!<
!< szaghi/figure#15 P21, Implementation B's multi-selection (figure_ui_multiselect, figure_ui_multiselect_item) against
!< Dear ImGui's (figure_ui_pop_harness: the same UI on both sides, the frames' draw lists to the bit, the pictures at 0
!< pixels over threshold 2). Two windows:
!<
!< - "Table": a scrolling table (`ScrollY | RowBg | BordersOuter | BordersV`, the headers row frozen) whose 24 rows go
!<   through a list clipper (the range source included, `IncludeItemByIndex`), a multi-selection begun after the
!<   headers row (`BeginMultiSelect` ending the header's cell) and ended inside the table (ending the last row), its
!<   items selectables (flags 0, as `ig_selectable`) and every sixth a tree node spanning the columns
!<   (`ig_tree_node`'s `OpenOnArrow | OpenOnDoubleClick | SpanAllColumns`, every twelfth a leaf); here Dear ImGui is
!<   called directly (`BeginMultiSelect`, `SetNextItemSelectionUserData`, `EndMultiSelect`) and its requests applied
!<   as FIGURE's glue applies them;
!< - "Lists", through FIGURE's own glue on Dear ImGui's side (native/figure_select.cpp: `fig_multi_select_begin`,
!<   `fig_multi_select_item`, `fig_multi_select_end`; figure_native.cpp's clipper with `fig_clipper_include`) and
!<   figure_ui_multiselect's `ui_fig_multi_select_*` on B's: a long list of 40 lines in a child, clipped, with
!<   `ClearOnEscape | BoxSelect1d` (FIGURE's cb_select); a short list of 5 items in a tall child with `BoxSelect1d`; a
!<   tree of 5 nodes (`ig_tree_node`'s flags, a child node inside the first); a single-selection list (`SingleSelect`,
!<   its items under `PushID`). The tree and the single list share the window's scope ID (as in FIGURE's
!<   figure_test_select), hence one persistent state.
!<
!< The scripted mouse: clicks, Shift+clicks, Ctrl+clicks, a Ctrl+Shift+click, a right click on an item not selected,
!< the wheel scrolling the range source out of view then a Shift+click (the source forgotten by `EndMultiSelect`, the
!< next range from the focused item), a box-selection dragged from the void of the short list, one dragged from an item
!< of the long list past its child's bottom (the child scrolled by the box, the clipper submitting the box's rows), the
!< tree nodes opened by their arrow and by a double click, Ctrl+A and Escape (the scope's shortcuts; P23 owns the
!< keyboard's navigation).
!<
!< Compared on each frame: the statuses and range sources of the glue (its refusals too, around the single list: a
!< second begin, an item past the last, an item with none open), each scope's requests as Begin and End return
!< them (count, types, selected, directions, first and last items, the `IO`'s range source, focused item, items count),
!< the selection flags after Begin and after End, each scope's persistent state (`GetMultiSelectState`: range source,
!< its selected state, focused item and its state, last selection size), the box-selection's state while active
!< (`GetBoxSelectState`: start and end in the contents' space, the rectangles of the last and this frame, the unclipped
!< region), the clippers' steps, every item's queries, rect and `IsItemToggledSelection`, the tree nodes' open states,
!< the child windows' positions, sizes and scrolling.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_int, c_int64_t, &
                                        c_int8_t, c_long_long, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure_c_native, only : fig_multi_select_begin, fig_multi_select_end, fig_multi_select_item, fig_clipper_include, &
                            fig_clipper_new, fig_clipper_begin, fig_clipper_step, fig_clipper_delete
use figure_cimgui, only : im_vec2, igBeginChild_Str, igEndChild, igBeginMultiSelect, igEndMultiSelect,             &
                          igSetNextItemSelectionUserData, igSelectable_Bool, igTreeNodeEx_Str, igTreePop,         &
                          igIsItemToggledSelection, igBeginTable, igEndTable, igTableSetupColumn,                 &
                          igTableSetupScrollFreeze, igTableHeadersRow, igTableNextRow, igTableNextColumn,          &
                          igTextUnformatted, igPushID_Int, igPopID
use figure_cimgui_enums, only : ImGuiWindowFlags_NoMove, ImGuiChildFlags_Borders, ImGuiMod_Ctrl, ImGuiMod_Shift,     &
                                ImGuiKey_A, ImGuiKey_Escape,                                                          &
                                ImGuiMultiSelectFlags_ClearOnEscape, ImGuiMultiSelectFlags_BoxSelect1d,               &
                                ImGuiMultiSelectFlags_SingleSelect, ImGuiTreeNodeFlags_OpenOnArrow,                   &
                                ImGuiTreeNodeFlags_OpenOnDoubleClick, ImGuiTreeNodeFlags_SpanAllColumns,              &
                                ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_Selected, ImGuiTableFlags_ScrollY,        &
                                ImGuiTableFlags_RowBg, ImGuiTableFlags_BordersOuter, ImGuiTableFlags_BordersV,        &
                                ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_WidthFixed
use figure_ui_clipper, only : ui_list_clipper, ui_clipper_begin, ui_clipper_include_item, ui_clipper_step
use figure_ui_context, only : ui_push_id_int, ui_pop_id, ui_is_item_toggled_selection
use figure_ui_io, only : io_add_key
use figure_ui_multiselect, only : ui_begin_multi_select, ui_end_multi_select, ui_selection_apply_requests, &
                                  ui_fig_multi_select_begin, ui_fig_multi_select_end, ui_fig_multi_select_item
use figure_ui_multiselect_data, only : UI_SEL_INVALID
use figure_ui_multiselect_item, only : ui_set_next_item_selection_user_data
use figure_ui_table, only : ui_begin_table, ui_end_table, ui_table_setup_column, ui_table_setup_scroll_freeze, &
                            ui_table_headers_row, ui_table_next_row, ui_table_next_column
use figure_ui_widgets, only : ui_text
use figure_ui_widgets_basic, only : ui_selectable, ui_tree_node_ex, ui_tree_pop
use figure_ui_window, only : ui_begin_child, ui_end_child
use figure_ui_pop_harness

implicit none
private
public :: run

type, bind(C) :: dear_ms_io
   !< `ImGuiMultiSelectIO`.
   integer(c_int)     :: size, capacity               !< Requests.Size, Capacity.
   type(c_ptr)        :: data                         !< Requests.Data.
   integer(c_int64_t) :: range_src_item, nav_id_item  !< RangeSrcItem, NavIdItem.
   logical(c_bool)    :: nav_id_selected, range_src_reset !< NavIdSelected, RangeSrcReset.
   integer(c_int)     :: items_count                  !< ItemsCount.
endtype dear_ms_io

type, bind(C) :: dear_request
   !< `ImGuiSelectionRequest`.
   integer(c_int)     :: rtype           !< Type.
   logical(c_bool)    :: selected        !< Selected.
   integer(c_int8_t)  :: direction       !< RangeDirection.
   integer(c_int64_t) :: first, last     !< RangeFirstItem, RangeLastItem.
endtype dear_request

type, bind(C) :: dear_ms_state
   !< `ImGuiMultiSelectState`.
   type(c_ptr)        :: window                          !< Window.
   integer(c_int)     :: id, last_frame_active, last_size !< ID, LastFrameActive, LastSelectionSize.
   integer(c_int8_t)  :: range_selected, nav_id_selected !< RangeSelected, NavIdSelected.
   integer(c_int64_t) :: range_src_item, nav_id_item     !< RangeSrcItem, NavIdItem.
endtype dear_ms_state

type, bind(C) :: dear_box
   !< `ImGuiBoxSelectState` (its `KeyMods : 16` bit-field in bytes 9 and 10).
   integer(c_int)    :: id                                       !< ID.
   logical(c_bool)   :: is_active, is_starting, from_void, set_nav_once, request_clear !< States.
   integer(c_int8_t) :: key_mods(3)                              !< KeyMods, padding.
   real(c_float)     :: start_rel(2), end_rel(2), accum(2)       !< StartPosRel, EndPosRel, ScrollAccum.
   type(c_ptr)       :: window                                   !< Window.
   logical(c_bool)   :: unclip_mode                              !< UnclipMode.
   real(c_float)     :: unclip_rect(4), unclip_rects(8)          !< UnclipRect, UnclipRects[2].
   real(c_float)     :: rect_prev(4), rect_curr(4)               !< BoxSelectRectPrev, BoxSelectRectCurr.
endtype dear_box

interface
   subroutine ImGuiIO_AddKeyEvent(self, key, down) bind(C, name='ImGuiIO_AddKeyEvent')
   !< ImGuiIO::AddKeyEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   endsubroutine ImGuiIO_AddKeyEvent

   function igGetMultiSelectState(id) result(res) bind(C, name='igGetMultiSelectState')
   !< `ImGui::GetMultiSelectState(id)`, imgui_internal.h.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: id  !< Scope's ID.
   type(c_ptr)           :: res !< `ImGuiMultiSelectState*` (null: none).
   endfunction igGetMultiSelectState

   function igGetBoxSelectState(id) result(res) bind(C, name='igGetBoxSelectState')
   !< `ImGui::GetBoxSelectState(id)`, imgui_internal.h: the box-selection of `id` when active.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: id  !< Box-selection's ID.
   type(c_ptr)           :: res !< `ImGuiBoxSelectState*` (null: none active).
   endfunction igGetBoxSelectState

   function ImGuiListClipper_ImGuiListClipper() result(res) bind(C, name='ImGuiListClipper_ImGuiListClipper')
   !< `ImGuiListClipper::ImGuiListClipper()`.
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< Clipper.
   endfunction ImGuiListClipper_ImGuiListClipper

   subroutine ImGuiListClipper_destroy(self) bind(C, name='ImGuiListClipper_destroy')
   !< `ImGuiListClipper::~ImGuiListClipper()`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< Clipper.
   endsubroutine ImGuiListClipper_destroy

   subroutine ImGuiListClipper_Begin(self, items_count, items_height) bind(C, name='ImGuiListClipper_Begin')
   !< `ImGuiListClipper::Begin`.
   import :: c_float, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self         !< Clipper.
   integer(c_int), value :: items_count  !< Items.
   real(c_float),  value :: items_height !< Height.
   endsubroutine ImGuiListClipper_Begin

   subroutine ImGuiListClipper_IncludeItemByIndex(self, item_index) bind(C, name='ImGuiListClipper_IncludeItemByIndex')
   !< `ImGuiListClipper::IncludeItemByIndex`.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self       !< Clipper.
   integer(c_int), value :: item_index !< Item.
   endsubroutine ImGuiListClipper_IncludeItemByIndex

   function ImGuiListClipper_Step(self) result(res) bind(C, name='ImGuiListClipper_Step')
   !< `ImGuiListClipper::Step`.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: self !< Clipper.
   logical(c_bool)    :: res  !< A range.
   endfunction ImGuiListClipper_Step
endinterface

type, bind(C) :: dear_clipper
   !< `ImGuiListClipper`'s first members.
   integer(c_int) :: display_start !< DisplayStart.
   integer(c_int) :: display_end   !< DisplayEnd.
endtype dear_clipper

integer(int32), parameter :: NF = 215_int32  !< Frames.
integer(int32), parameter :: NL = 40_int32   !< Lines of the long list.
integer(int32), parameter :: NS = 5_int32    !< Items of the short list.
integer(int32), parameter :: NT = 24_int32   !< Rows of the table.
integer(int32), parameter :: NTR = 5_int32   !< Nodes of the tree.
integer(int32), parameter :: N1 = 3_int32    !< Items of the single-selection list.
integer(int32), parameter :: CTRL = 1_int32  !< Modifier: Ctrl.
integer(int32), parameter :: SHIFT = 2_int32 !< Modifier: Shift.
integer(int32), parameter :: MS_LONG = int(ior(ImGuiMultiSelectFlags_ClearOnEscape, ImGuiMultiSelectFlags_BoxSelect1d), &
                                           int32) !< The long list's flags (FIGURE's cb_select).
integer(int32), parameter :: TREE_FLAGS = int(ior(ImGuiTreeNodeFlags_OpenOnArrow, ImGuiTreeNodeFlags_OpenOnDoubleClick), &
                                              int32) !< `ig_tree_node`'s flags.
logical(c_bool)           :: lf_d(NL) = .false., lf_b(NL) = .false.   !< The long list's flags (Dear, B).
logical(c_bool)           :: sf_d(NS) = .false., sf_b(NS) = .false.   !< The short list's.
logical(c_bool)           :: tf_d(NT) = .false., tf_b(NT) = .false.   !< The table's.
logical(c_bool)           :: rf_d(NTR) = .false., rf_b(NTR) = .false. !< The tree's.
logical(c_bool)           :: of_d(N1) = .false., of_b(N1) = .false.   !< The single list's.
type(c_ptr)               :: io_cap = c_null_ptr !< Dear ImGui's first scope's IO (MultiSelectTempData[0]).
integer(int32)            :: view(2) = [1_int32, 8_int32] !< The long list's lines in view (its clipper's last range).
integer(int32)            :: tview(2) = [1_int32, 8_int32] !< The table's rows in view.
integer(int32)            :: nreq = 0_int32      !< Requests compared.
integer(int32)            :: nreq_type(2) = 0_int32 !< ... set-all, set-range.
integer(int32)            :: nscope = 0_int32    !< Scopes compared (Begin and End).
integer(int32)            :: nstate = 0_int32    !< Persistent states compared.
integer(int32)            :: nbox = 0_int32      !< Frames with an active box-selection compared.
integer(int32)            :: nunclip = 0_int32   !< ... in the unclipped mode.
integer(int32)            :: ntoggled = 0_int32  !< Items toggling their selection (both agreeing).
integer(int32)            :: nclip = 0_int32     !< Clipper steps compared.
integer(int32)            :: nopen = 0_int32     !< Tree nodes open (both agreeing).
integer(int32)            :: nscrolled = 0_int32 !< Frames the long list was scrolled (both agreeing).
real(c_float)             :: long_scroll = 0.0_c_float !< The long list's scroll, last frame.
logical                   :: trace = .false.     !< Print the requests (FIGURE_TEST_UI_MS_TRACE set).

contains
   subroutine run()
   !< The test.
   logical        :: ok     !< Passed.
   character(len=NL) :: sl  !< The long list's selection as text.
   integer(int32) :: k      !< Counter.

   call get_environment_variable('FIGURE_TEST_UI_MS_TRACE', length=k)
   trace = k > 0_int32
   call h_run('figure_test_ui_multiselect', NF, inject, script)
   sl = ''
   do k = 1_int32, NL
      sl(k:k) = merge('x', '.', logical(lf_b(k)))
   enddo
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_multiselect: scopes compared ', nscope, &
      ', requests ', nreq, ' (set-all ', nreq_type(1), ', set-range ', nreq_type(2), '), persistent states ', nstate, &
      ', clipper steps ', nclip
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_multiselect: box-selection frames ', nbox, &
      ' (unclipped ', nunclip, '), items toggling their selection ', ntoggled, ', tree nodes open ', nopen, &
      ', frames scrolled by the box ', nscrolled
   write(output_unit, '(2A)') 'figure_test_ui_multiselect: the long list at the end ', sl
   write(output_unit, '(A,5L1,A,3L1,A,5L1)') 'figure_test_ui_multiselect: tree ', logical(rf_b), ', single ', &
      logical(of_b), ', short ', logical(sf_b)
   ok = h_summary_line(NF) .and. nreq > 60_int32 .and. all(nreq_type > 0_int32) .and. nbox > 10_int32 .and. &
        nunclip > 0_int32 .and. ntoggled > 20_int32 .and. nopen > 0_int32 .and. nscrolled > 0_int32
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine key(k, down)
   !< A key or modifier event to both.
   integer(int32), intent(in) :: k    !< `ImGuiKey` or `ImGuiMod_*`.
   logical,        intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(io_ptr, int(k, c_int), logical(down, c_bool))
   call io_add_key(ctx%io, k, down)
   endsubroutine key

   subroutine mods(m, down)
   !< The modifiers of a mask pressed or released.
   integer(int32), intent(in) :: m    !< `CTRL`, `SHIFT` mask.
   logical,        intent(in) :: down !< Pressed.

   if (iand(m, CTRL) /= 0_int32) call key(int(ImGuiMod_Ctrl, int32), down)
   if (iand(m, SHIFT) /= 0_int32) call key(int(ImGuiMod_Shift, int32), down)
   endsubroutine mods

   subroutine click(f, f0, label, m, fx, button, double)
   !< A click on a recorded item at frame `f0` (aimed the frame before), with modifiers `m`; a double click with
   !< `double`.
   integer(int32),   intent(in)           :: f      !< Frame.
   integer(int32),   intent(in)           :: f0     !< Press frame.
   character(len=*), intent(in)           :: label  !< Item.
   integer(int32),   intent(in)           :: m      !< Modifiers.
   real(c_float),    intent(in), optional :: fx     !< Fraction of the width (default 0.5).
   integer(int32),   intent(in), optional :: button !< Button (default 0).
   logical,          intent(in), optional :: double !< A double click.
   integer(int32)                         :: b      !< Button.
   logical                                :: dbl    !< Double.

   b = 0_int32
   if (present(button)) b = button
   dbl = .false.
   if (present(double)) dbl = double
   if (f == f0 - 1_int32) then
      call h_aim(label, fx=fx)
      call mods(m, .true.)
   endif
   if (f == f0) call h_btn(b, .true.)
   if (f == f0 + 1_int32) call h_btn(b, .false.)
   if (dbl .and. f == f0 + 2_int32) call h_btn(b, .true.)
   if (dbl .and. f == f0 + 3_int32) call h_btn(b, .false.)
   if (f == f0 + 4_int32) call mods(m, .false.)
   endsubroutine click

   subroutine chord(f, f0, k)
   !< Ctrl+`k` at frame `f0`.
   integer(int32), intent(in) :: f  !< Frame.
   integer(int32), intent(in) :: f0 !< Press frame.
   integer(int32), intent(in) :: k  !< Key.

   if (f == f0) then
      call key(int(ImGuiMod_Ctrl, int32), .true.)
      call key(k, .true.)
   endif
   if (f == f0 + 1_int32) then
      call key(k, .false.)
      call key(int(ImGuiMod_Ctrl, int32), .false.)
   endif
   endsubroutine chord

   subroutine tap(f, f0, k)
   !< Key `k` pressed at frame `f0`, released the next.
   integer(int32), intent(in) :: f  !< Frame.
   integer(int32), intent(in) :: f0 !< Press frame.
   integer(int32), intent(in) :: k  !< Key.

   if (f == f0) call key(k, .true.)
   if (f == f0 + 1_int32) call key(k, .false.)
   endsubroutine tap

   subroutine drag(f, f0, p0, p1, n, hold)
   !< A drag: pressed at `p0` at `f0`, moved to `p1` in `n` frames, held `hold` frames, released.
   integer(int32), intent(in) :: f      !< Frame.
   integer(int32), intent(in) :: f0     !< Press frame.
   real(c_float),  intent(in) :: p0(2)  !< Start.
   real(c_float),  intent(in) :: p1(2)  !< End.
   integer(int32), intent(in) :: n      !< Frames moving.
   integer(int32), intent(in) :: hold   !< Frames held at the end.
   real(c_float)              :: t      !< Fraction.

   if (f == f0 - 1_int32) call h_pos(p0(1), p0(2))
   if (f == f0) call h_btn(0_int32, .true.)
   if (f > f0 .and. f <= f0 + n) then
      t = real(f - f0, c_float) / real(n, c_float)
      call h_pos(p0(1) + t * (p1(1) - p0(1)), p0(2) + t * (p1(2) - p0(2)))
   endif
   if (f == f0 + n + hold + 1_int32) call h_btn(0_int32, .false.)
   endsubroutine drag

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: r(4), q(4) !< Rects.

   ! the long list (FIGURE's glue)
   call click(f, 5_int32, 'line 3', 0_int32)
   call click(f, 11_int32, 'line 7', SHIFT)
   call click(f, 17_int32, 'line 8', CTRL)
   call click(f, 23_int32, 'line 5', CTRL)
   call click(f, 29_int32, 'line 2', ior(CTRL, SHIFT))
   call chord(f, 36_int32, int(ImGuiKey_A, int32))
   call tap(f, 41_int32, int(ImGuiKey_Escape, int32))
   call click(f, 46_int32, 'line 2', 0_int32)
   if (f == 52_int32) then
      r = h_rect('long')
      call h_pos(r(1) + 40.0_c_float, r(2) + 40.0_c_float)
   endif
   if (f == 53_int32) call h_wheel(0.0_c_float, -2.0_c_float)
   if (f == 58_int32) call h_aim('line ' // itoa(view(2) - 1_int32))
   if (f == 58_int32) call mods(SHIFT, .true.)
   if (f == 59_int32) call h_btn(0_int32, .true.)
   if (f == 60_int32) call h_btn(0_int32, .false.)
   if (f == 62_int32) call mods(SHIFT, .false.)
   ! a box from the void of the short list up to its second item
   if (f >= 65_int32 .and. f <= 80_int32) then
      r = h_rect('item 5')
      q = h_rect('item 2')
      call drag(f, 66_int32, [r(1) + 0.5_c_float * (r(3) - r(1)), r(4) + 10.0_c_float], &
                [q(1) + 0.3_c_float * (q(3) - q(1)), q(2) + 0.5_c_float * (q(4) - q(2))], 6_int32, 3_int32)
   endif
   ! a box from a line of the long list past its child's bottom: the child scrolls
   call click(f, 78_int32, 'line ' // itoa(view(1) + 1_int32), 0_int32) ! one line selected, the next not
   if (f >= 83_int32 .and. f <= 120_int32) then
      if (f == 83_int32) q = h_rect('line ' // itoa(view(1) + 2_int32))
      if (f == 83_int32) call h_pos(q(1) + 0.5_c_float * (q(3) - q(1)), q(2) + 0.5_c_float * (q(4) - q(2)))
      if (f == 84_int32) call h_btn(0_int32, .true.)
      r = h_rect('long')
      if (f > 84_int32 .and. f <= 90_int32) call h_pos(r(1) + 80.0_c_float, r(4) - 40.0_c_float + &
                                                       real(f - 84_int32, c_float) * 12.0_c_float)
      if (f == 115_int32) call h_pos(r(1) + 80.0_c_float, r(4) - 30.0_c_float)
      if (f == 118_int32) call h_btn(0_int32, .false.)
   endif
   call click(f, 124_int32, 'line ' // itoa(NL), 0_int32, button=1_int32) ! a right click on a line not selected
   ! the table (Dear ImGui's calls)
   call click(f, 130_int32, 'file 2', 0_int32)
   call click(f, 136_int32, 'file 4', SHIFT)
   call click(f, 142_int32, 'folder 6', CTRL)
   call click(f, 148_int32, 'folder 6', 0_int32, fx=0.02_c_float) ! the arrow: opens, no selection
   call click(f, 154_int32, 'folder 6', 0_int32, double=.true.)   ! a double click: closes
   if (f == 160_int32) then
      r = h_rect('file 3')
      call h_pos(r(1) + 40.0_c_float, r(2) + 4.0_c_float)
   endif
   if (f == 161_int32) call h_wheel(0.0_c_float, -2.0_c_float)
   call click(f, 166_int32, 'file ' // itoa(tview(2) - 2_int32), SHIFT)
   ! the tree and the single-selection list (FIGURE's glue)
   call click(f, 172_int32, 'node 2', 0_int32)
   call click(f, 178_int32, 'node 4', SHIFT)
   call click(f, 184_int32, 'node 1', 0_int32, fx=0.02_c_float)
   call click(f, 190_int32, 'node 1a', CTRL)
   call click(f, 196_int32, 'one 1', 0_int32)
   call click(f, 202_int32, 'one 3', CTRL)
   call click(f, 208_int32, 'item 4', 0_int32)
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.

   call h_both_window('Table', 10.0_c_float, 10.0_c_float, 380.0_c_float, 300.0_c_float, vg, vb, ImGuiWindowFlags_NoMove)
   if (vb) call table_ui()
   call h_both_end()
   call h_both_window('Lists', 400.0_c_float, 10.0_c_float, 390.0_c_float, 580.0_c_float, vg, vb, ImGuiWindowFlags_NoMove)
   if (vb) then
      call child_begin('long', 150.0_c_float)
      call long_list()
      call child_end()
      call child_begin('short', 120.0_c_float)
      call short_list()
      call child_end()
      call tree()
      call single_list()
   endif
   call h_both_end()
   if (f == NF) continue
   endsubroutine script

   subroutine child_begin(id, height)
   !< A bordered child on both sides (`ig_begin_child(id, height=, border=.true.)`), compared.
   character(len=*), intent(in) :: id     !< Child.
   real(c_float),    intent(in) :: height !< Height.
   logical                      :: vg, vb !< Results.

   vg = logical(igBeginChild_Str(id // c_null_char, im_vec2(0.0_c_float, height), ImGuiChildFlags_Borders, 0_c_int))
   vb = ui_begin_child(ctx, id, 0.0_c_float, height, ImGuiChildFlags_Borders)
   call h_check_l('BeginChild(' // id // ')', vg, vb)
   call h_window_cmp(id)
   endsubroutine child_begin

   subroutine child_end()
   !< `EndChild` on both sides.

   call igEndChild()
   call ui_end_child(ctx)
   endsubroutine child_end

   subroutine long_list()
   !< The long list through FIGURE's glue: the selection, the clipper keeping the range source.
   type(c_ptr)           :: cp         !< Dear ImGui's clipper (FIGURE's `fig_clipper_*`).
   type(ui_list_clipper) :: clip       !< B's.
   integer(c_int)        :: srcd       !< Range source (Dear).
   integer(int32)        :: srcb       !< ... (B).
   integer(c_int)        :: fd, ld     !< Dear's step.
   real(c_double)        :: hd         !< Its row height.
   logical               :: sg, sb     !< Steps.
   integer(int32)        :: i          !< Line.

   call glue_begin('long', MS_LONG, lf_d, lf_b, NL, srcd, srcb)
   cp = fig_clipper_new()
   call fig_clipper_begin(cp, int(NL, c_int), -1.0_c_double)
   if (srcd >= 0_c_int .and. srcd < int(NL, c_int)) call fig_clipper_include(cp, srcd)
   call ui_clipper_begin(clip, ctx, NL)
   if (srcb >= 0_int32 .and. srcb < NL) call ui_clipper_include_item(clip, srcb)
   do
      sg = fig_clipper_step(cp, fd, ld, hd) == 1_c_int
      sb = ui_clipper_step(clip, ctx)
      call clip_cmp('long', sg, sb, int(fd, int32) - 1_int32, int(ld, int32), clip)
      if (.not. sb) exit
      view = [clip%display_start + 1_int32, clip%display_end]
      do i = clip%display_start + 1_int32, clip%display_end
         call glue_item('long', i, NL)
         call both_selectable('line ' // itoa(i), lf_d(i), lf_b(i))
      enddo
   enddo
   call fig_clipper_delete(cp)
   call glue_end('long', lf_d, lf_b, NL)
   if (frame_now > 84_int32 .and. frame_now < 120_int32 .and. ctx%windows(ctx%current_window)%scroll(2) /= long_scroll) &
      nscrolled = nscrolled + 1_int32
   long_scroll = ctx%windows(ctx%current_window)%scroll(2)
   endsubroutine long_list

   subroutine short_list()
   !< The short list through FIGURE's glue (a box-selection from its void).
   integer(c_int) :: srcd !< Range source (Dear).
   integer(int32) :: srcb !< ... (B).
   integer(int32) :: i    !< Item.

   call glue_begin('short', int(ImGuiMultiSelectFlags_BoxSelect1d, int32), sf_d, sf_b, NS, srcd, srcb)
   do i = 1_int32, NS
      call glue_item('short', i, NS)
      call both_selectable('item ' // itoa(i), sf_d(i), sf_b(i))
   enddo
   call glue_end('short', sf_d, sf_b, NS)
   endsubroutine short_list

   subroutine tree()
   !< A tree through FIGURE's glue: nodes 1 and 3 open by their arrow, node 1a inside node 1.
   integer(c_int) :: srcd !< Range source (Dear).
   integer(int32) :: srcb !< ... (B).
   logical        :: o    !< Open.

   call glue_begin('tree', 0_int32, rf_d, rf_b, NTR, srcd, srcb)
   o = node('node 1', 1_int32, .false.)
   if (o) then
      if (node('node 1a', 5_int32, .true.)) call both_tree_pop()
      call both_tree_pop()
   endif
   if (node('node 2', 2_int32, .true.)) call both_tree_pop()
   if (node('node 3', 3_int32, .false.)) call both_tree_pop()
   if (node('node 4', 4_int32, .true.)) call both_tree_pop()
   call glue_end('tree', rf_d, rf_b, NTR)
   endsubroutine tree

   function node(label, i, leaf) result(open)
   !< A tree node of the tree (`ig_tree_node(label, leaf=, selected=, index=i)`), compared.
   character(len=*), intent(in) :: label  !< Label.
   integer(int32),   intent(in) :: i      !< Index (from 1).
   logical,          intent(in) :: leaf   !< A leaf.
   logical                      :: open   !< Open (both).
   integer(int32)               :: fl     !< Flags.
   logical                      :: og, ob !< Results.

   call glue_item('tree', i, NTR)
   fl = TREE_FLAGS
   if (leaf) fl = ior(fl, ImGuiTreeNodeFlags_Leaf)
   if (rf_d(i)) fl = ior(fl, ImGuiTreeNodeFlags_Selected)
   og = logical(igTreeNodeEx_Str(label // c_null_char, int(fl, c_int)))
   fl = TREE_FLAGS
   if (leaf) fl = ior(fl, ImGuiTreeNodeFlags_Leaf)
   if (rf_b(i)) fl = ior(fl, ImGuiTreeNodeFlags_Selected)
   ob = ui_tree_node_ex(ctx, label, fl)
   call h_check_l('TreeNodeEx(' // label // ')', og, ob)
   call h_status(label)
   call toggled_cmp(label)
   if (og .neqv. ob) error stop 'figure_test_ui_multiselect: the trees diverged'
   open = ob
   if (open .and. .not. leaf) nopen = nopen + 1_int32
   endfunction node

   subroutine both_tree_pop()
   !< `TreePop` on both sides.

   call igTreePop()
   call ui_tree_pop(ctx)
   endsubroutine both_tree_pop

   subroutine single_list()
   !< The single-selection list through FIGURE's glue, its items under `PushID`.
   integer(c_int) :: srcd !< Range source (Dear).
   integer(int32) :: srcb !< ... (B).
   integer(int32) :: i    !< Item.
   logical        :: pg, pb !< Results.

   call glue_begin('single', int(ImGuiMultiSelectFlags_SingleSelect, int32), of_d, of_b, N1, srcd, srcb)
   do i = 1_int32, N1
      call igPushID_Int(int(i, c_int))
      call ui_push_id_int(ctx, i)
      call glue_item('single', i, N1)
      pg = logical(igSelectable_Bool('one of three' // c_null_char, of_d(i), 0_c_int, im_vec2(0.0_c_float, 0.0_c_float)))
      pb = ui_selectable(ctx, 'one of three', logical(of_b(i)))
      call h_pressed('one ' // itoa(i), pg, pb)
      call h_status('one ' // itoa(i))
      call toggled_cmp('one ' // itoa(i))
      call igPopID()
      call ui_pop_id(ctx)
   enddo
   call glue_refusals('single', N1, .true.)
   call glue_end('single', of_d, of_b, N1)
   call glue_refusals('single', N1, .false.)
   endsubroutine single_list

   subroutine glue_refusals(what, n, open)
   !< FIGURE's glue refusing, Dear ImGui's and B's statuses compared (FIG_ERR_STATE, FIG_ERR_ARGUMENT): with the scope
   !< `what` of `n` items open, a second begin and an item past the last; with none open, an item.
   character(len=*), intent(in) :: what !< Scope.
   integer(int32),   intent(in) :: n    !< Its items.
   logical,          intent(in) :: open !< It is open.
   integer(c_int)               :: sd, nd !< Status, count or range source (Dear).
   integer(int32)               :: sb, nb !< Status, count or range source (B).

   if (open) then
      sd = fig_multi_select_begin(int(ImGuiMultiSelectFlags_SingleSelect, c_int), of_d, int(n, c_int), nd)
      sb = ui_fig_multi_select_begin(ctx, int(ImGuiMultiSelectFlags_SingleSelect, int32), of_b, n, nb)
      call h_check_i(what // ' a second fig_multi_select_begin status', int(sd, int32), sb)
      call h_check_i(what // ' a second fig_multi_select_begin range source', int(nd, int32), nb)
      sd = fig_multi_select_item(int(n, c_int), nd)
      sb = ui_fig_multi_select_item(ctx, n, nb)
      call h_check_i(what // ' fig_multi_select_item past the last status', int(sd, int32), sb)
      call h_check_i(what // ' fig_multi_select_item past the last count', int(nd, int32), nb)
   else
      sd = fig_multi_select_item(0_c_int, nd)
      sb = ui_fig_multi_select_item(ctx, 0_int32, nb)
      call h_check_i(what // ' fig_multi_select_item with none open status', int(sd, int32), sb)
      call h_check_i(what // ' fig_multi_select_item with none open count', int(nd, int32), nb)
   endif
   endsubroutine glue_refusals

   subroutine table_ui()
   !< The table: Dear ImGui's multi-selection called directly, B's figure_ui_multiselect; its rows through clippers.
   type(c_ptr)                 :: iod    !< Dear ImGui's IO.
   type(c_ptr)                 :: cp     !< Dear ImGui's clipper.
   type(dear_clipper), pointer :: dc     !< ... its range.
   type(dear_ms_io), pointer   :: io     !< Dear ImGui's IO mapped.
   type(ui_list_clipper)       :: clip   !< B's clipper.
   integer(int32)              :: m      !< B's scope.
   integer(int32)              :: i, fl  !< Row, flags.
   integer(int32)              :: flags  !< Table flags.
   logical                     :: tg, tb, sg, sb, og, ob, cg, cb !< Results.

   flags = int(ior(ior(ImGuiTableFlags_ScrollY, ImGuiTableFlags_RowBg), ior(ImGuiTableFlags_BordersOuter, &
               ImGuiTableFlags_BordersV)), int32)
   tg = logical(igBeginTable('files' // c_null_char, 3_c_int, int(flags, c_int), im_vec2(0.0_c_float, 230.0_c_float), &
                             0.0_c_float))
   tb = ui_begin_table(ctx, 'files', 3_int32, flags, 0.0_c_float, 230.0_c_float)
   call h_check_l('BeginTable', tg, tb)
   if (tg .neqv. tb) error stop 'figure_test_ui_multiselect: the tables diverged'
   if (.not. tb) return
   call igTableSetupScrollFreeze(0_c_int, 1_c_int)
   call ui_table_setup_scroll_freeze(ctx, 0_int32, 1_int32)
   call igTableSetupColumn('Name' // c_null_char, ImGuiTableColumnFlags_WidthStretch, 0.0_c_float, 0_c_int)
   call ui_table_setup_column(ctx, 'Name', ImGuiTableColumnFlags_WidthStretch)
   call igTableSetupColumn('Size' // c_null_char, ImGuiTableColumnFlags_WidthFixed, 60.0_c_float, 0_c_int)
   call ui_table_setup_column(ctx, 'Size', ImGuiTableColumnFlags_WidthFixed, 60.0_c_float)
   call igTableSetupColumn('Kind' // c_null_char, ImGuiTableColumnFlags_WidthFixed, 70.0_c_float, 0_c_int)
   call ui_table_setup_column(ctx, 'Kind', ImGuiTableColumnFlags_WidthFixed, 70.0_c_float)
   call igTableHeadersRow()
   call ui_table_headers_row(ctx)
   ! Begin: in a table whose header's cell is open
   iod = igBeginMultiSelect(0_c_int, int(count(tf_d), c_int), int(NT, c_int))
   if (.not. c_associated(io_cap)) io_cap = iod
   if (.not. c_associated(iod, io_cap)) error stop 'figure_test_ui_multiselect: Dear ImGui''s IO moved'
   m = ui_begin_multi_select(ctx, 0_int32, int(count(tf_b), int32), NT)
   call io_cmp('table Begin', m)
   call apply_dear(tf_d, NT)
   call ui_selection_apply_requests(ctx, m, tf_b, NT)
   call flags_cmp('table Begin', tf_d, tf_b)
   call c_f_pointer(iod, io)
   cp = ImGuiListClipper_ImGuiListClipper()
   call c_f_pointer(cp, dc)
   call ImGuiListClipper_Begin(cp, int(NT, c_int), -1.0_c_float)
   if (io%range_src_item >= 0_c_int64_t) call ImGuiListClipper_IncludeItemByIndex(cp, int(io%range_src_item, c_int))
   call ui_clipper_begin(clip, ctx, NT)
   if (ctx%ms_temp(m)%range_src_item >= 0_int64) call ui_clipper_include_item(clip, int(ctx%ms_temp(m)%range_src_item, &
                                                                                         int32))
   do
      sg = logical(ImGuiListClipper_Step(cp))
      sb = ui_clipper_step(clip, ctx)
      call clip_cmp('table', sg, sb, int(dc%display_start, int32), int(dc%display_end, int32), clip)
      if (.not. sb) exit
      tview = [clip%display_start + 1_int32, clip%display_end]
      do i = clip%display_start + 1_int32, clip%display_end
         call igTableNextRow(0_c_int, 0.0_c_float)
         call ui_table_next_row(ctx)
         cg = logical(igTableNextColumn())
         cb = ui_table_next_column(ctx)
         call h_check_l('TableNextColumn', cg, cb)
         call igSetNextItemSelectionUserData(int(i - 1_int32, c_long_long))
         call ui_set_next_item_selection_user_data(ctx, int(i - 1_int32, int64))
         if (mod(i, 6_int32) == 0_int32) then
            fl = ior(TREE_FLAGS, ImGuiTreeNodeFlags_SpanAllColumns)
            if (mod(i, 12_int32) == 0_int32) fl = ior(fl, ImGuiTreeNodeFlags_Leaf)
            og = logical(igTreeNodeEx_Str('folder ' // itoa(i) // c_null_char, &
                                          int(merge(ior(fl, ImGuiTreeNodeFlags_Selected), fl, logical(tf_d(i))), c_int)))
            ob = ui_tree_node_ex(ctx, 'folder ' // itoa(i), merge(ior(fl, ImGuiTreeNodeFlags_Selected), fl, logical(tf_b(i))))
            call h_check_l('TreeNodeEx(folder ' // itoa(i) // ')', og, ob)
            call h_status('folder ' // itoa(i))
            call toggled_cmp('folder ' // itoa(i))
            if (og .neqv. ob) error stop 'figure_test_ui_multiselect: the table''s trees diverged'
            if (ob .and. iand(fl, ImGuiTreeNodeFlags_Leaf) == 0_int32) nopen = nopen + 1_int32
            if (ob) call both_tree_pop()
         else
            call both_selectable('file ' // itoa(i), tf_d(i), tf_b(i))
         endif
         cg = logical(igTableNextColumn())
         cb = ui_table_next_column(ctx)
         call h_check_l('TableNextColumn', cg, cb)
         call both_text(itoa(i * 7_int32) // ' kB')
         cg = logical(igTableNextColumn())
         cb = ui_table_next_column(ctx)
         call h_check_l('TableNextColumn', cg, cb)
         call both_text(merge('dir ', 'text', mod(i, 6_int32) == 0_int32))
      enddo
   enddo
   call ImGuiListClipper_destroy(cp)
   ! End: inside the table's last row
   iod = igEndMultiSelect()
   if (.not. c_associated(iod, io_cap)) error stop 'figure_test_ui_multiselect: Dear ImGui''s IO moved'
   m = ui_end_multi_select(ctx)
   call io_cmp('table End', m)
   call apply_dear(tf_d, NT)
   call ui_selection_apply_requests(ctx, m, tf_b, NT)
   call flags_cmp('table End', tf_d, tf_b)
   call state_cmp('table', m)
   call igEndTable()
   call ui_end_table(ctx)
   endsubroutine table_ui

   ! the same calls on both sides

   subroutine both_selectable(label, fd, fb)
   !< `Selectable(label, selected)` of a multi-selection's item (its selection data given), compared.
   character(len=*), intent(in) :: label  !< Label.
   logical(c_bool),  intent(in) :: fd     !< Selected (Dear).
   logical(c_bool),  intent(in) :: fb     !< Selected (B).
   logical                      :: pg, pb !< Results.

   pg = logical(igSelectable_Bool(label // c_null_char, fd, 0_c_int, im_vec2(0.0_c_float, 0.0_c_float)))
   pb = ui_selectable(ctx, label, logical(fb))
   call h_pressed(label, pg, pb)
   call h_status(label)
   call toggled_cmp(label)
   endsubroutine both_selectable

   subroutine both_text(text)
   !< `TextUnformatted(text)` on both sides.
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   endsubroutine both_text

   subroutine glue_begin(what, ms_flags, fd, fb, n, srcd, srcb)
   !< FIGURE's `fig_multi_select_begin` and B's, compared: statuses, range sources, requests, flags.
   character(len=*), intent(in)    :: what     !< Scope.
   integer(int32),   intent(in)    :: ms_flags !< ImGuiMultiSelectFlags.
   logical(c_bool),  intent(inout) :: fd(:)    !< Flags (Dear).
   logical(c_bool),  intent(inout) :: fb(:)    !< Flags (B).
   integer(int32),   intent(in)    :: n        !< Items.
   integer(c_int),   intent(out)   :: srcd     !< Range source (Dear).
   integer(int32),   intent(out)   :: srcb     !< Range source (B).
   integer(c_int)                  :: sd       !< Status (Dear).
   integer(int32)                  :: sb       !< Status (B).

   sd = fig_multi_select_begin(int(ms_flags, c_int), fd, int(n, c_int), srcd)
   sb = ui_fig_multi_select_begin(ctx, ms_flags, fb, n, srcb)
   call h_check_i(what // ' fig_multi_select_begin status', int(sd, int32), sb)
   call h_check_i(what // ' range source', int(srcd, int32), srcb)
   if (c_associated(io_cap)) call io_cmp(what // ' Begin', ctx%ms_stacked)
   call flags_cmp(what // ' Begin', fd, fb)
   endsubroutine glue_begin

   subroutine glue_item(what, i, n)
   !< FIGURE's `fig_multi_select_item` and B's for item `i` (from 1), compared.
   character(len=*), intent(in) :: what !< Scope.
   integer(int32),   intent(in) :: i    !< Item.
   integer(int32),   intent(in) :: n    !< Items.
   integer(c_int)               :: sd, nd !< Status, count (Dear).
   integer(int32)               :: sb, nb !< Status, count (B).

   sd = fig_multi_select_item(int(i - 1_int32, c_int), nd)
   sb = ui_fig_multi_select_item(ctx, i - 1_int32, nb)
   call h_check_i(what // ' fig_multi_select_item status', int(sd, int32), sb)
   call h_check_i(what // ' fig_multi_select_item count', int(nd, int32), nb)
   if (nb /= n) call h_fail('frame ' // itoa(frame_now) // ' ' // what // ': the items count differs')
   endsubroutine glue_item

   subroutine glue_end(what, fd, fb, n)
   !< FIGURE's `fig_multi_select_end` and B's, compared: requests, flags, the persistent state, the box-selection.
   character(len=*), intent(in)    :: what  !< Scope.
   logical(c_bool),  intent(inout) :: fd(:) !< Flags (Dear).
   logical(c_bool),  intent(inout) :: fb(:) !< Flags (B).
   integer(int32),   intent(in)    :: n     !< Items.
   integer(int32)                  :: m     !< B's scope.

   m = ctx%ms_stacked
   call fig_multi_select_end(fd, int(n, c_int))
   call ui_fig_multi_select_end(ctx, fb, n)
   if (c_associated(io_cap)) call io_cmp(what // ' End', m)
   call flags_cmp(what // ' End', fd, fb)
   call state_cmp(what, m)
   call box_cmp(what, m)
   endsubroutine glue_end

   ! checks

   subroutine io_cmp(where, m)
   !< Dear ImGui's IO (its first scope's) against B's scope `m`: the requests, range source, focused item, count.
   character(len=*), intent(in) :: where !< Where.
   integer(int32),   intent(in) :: m     !< B's scope.
   type(dear_ms_io),   pointer   :: io   !< Dear ImGui's.
   type(dear_request), pointer   :: rq(:) !< Its requests.
   integer(int32)                :: r    !< Request.
   character(len=:), allocatable :: w    !< Message's prefix.

   w = 'frame ' // itoa(frame_now) // ' ' // where
   call c_f_pointer(io_cap, io)
   nscope = nscope + 1_int32
   associate(ms => ctx%ms_temp(m))
   if (int(io%size, int32) /= ms%n_req) then
      call h_fail(w // ': requests (Dear, B) ' // itoa(int(io%size, int32)) // ' ' // itoa(ms%n_req))
      return
   endif
   if (io%range_src_item /= ms%range_src_item .or. io%nav_id_item /= ms%nav_id_item .or. &
       (logical(io%nav_id_selected) .neqv. ms%nav_id_selected) .or. int(io%items_count, int32) /= ms%items_count) &
      call h_fail(w // ': the IO differs (range source, focused item) ' // itoa(int(io%range_src_item, int32)) // ' ' // &
                  itoa(int(ms%range_src_item, int32)) // ' ' // itoa(int(io%nav_id_item, int32)) // ' ' // &
                  itoa(int(ms%nav_id_item, int32)))
   if (io%size == 0_c_int) return
   call c_f_pointer(io%data, rq, [io%size])
   do r = 1_int32, ms%n_req
      if (trace) write(output_unit, '(A,I0,A,I0,1X,L1,1X,I0,1X,I0,A,I0)') trim(w) // ' request ', r, ': ', &
         ms%req_type(r), ms%req_selected(r), ms%req_direction(r), ms%req_first(r), '..', ms%req_last(r)
      nreq = nreq + 1_int32
      if (int(rq(r)%rtype, int32) /= ms%req_type(r) .or. (logical(rq(r)%selected) .neqv. ms%req_selected(r)) .or. &
          int(rq(r)%direction, int32) /= ms%req_direction(r) .or. rq(r)%first /= ms%req_first(r) .or. &
          rq(r)%last /= ms%req_last(r)) then
         call h_fail(w // ': request ' // itoa(r) // ' differs (Dear) ' // itoa(int(rq(r)%rtype, int32)) // ' ' // &
                     merge('T', 'F', logical(rq(r)%selected)) // ' ' // itoa(int(rq(r)%direction, int32)) // ' ' // &
                     itoa(int(rq(r)%first, int32)) // '..' // itoa(int(rq(r)%last, int32)) // ' (B) ' // &
                     itoa(ms%req_type(r)) // ' ' // merge('T', 'F', ms%req_selected(r)) // ' ' // &
                     itoa(ms%req_direction(r)) // ' ' // itoa(int(ms%req_first(r), int32)) // '..' // &
                     itoa(int(ms%req_last(r), int32)))
      elseif (ms%req_type(r) >= 1_int32 .and. ms%req_type(r) <= 2_int32) then
         nreq_type(ms%req_type(r)) = nreq_type(ms%req_type(r)) + 1_int32
      endif
   enddo
   endassociate
   endsubroutine io_cmp

   subroutine apply_dear(fd, n)
   !< Dear ImGui's requests applied as FIGURE's glue applies them (ranges clamped to the items, in place).
   logical(c_bool), intent(inout) :: fd(:) !< Flags.
   integer(int32),  intent(in)    :: n     !< Items.
   type(dear_ms_io),   pointer     :: io   !< IO.
   type(dear_request), pointer     :: rq(:) !< Requests.
   integer(int32)                  :: r    !< Request.
   integer(int64)                  :: k    !< Item.

   call c_f_pointer(io_cap, io)
   if (io%size == 0_c_int) return
   call c_f_pointer(io%data, rq, [io%size])
   do r = 1_int32, int(io%size, int32)
      if (rq(r)%rtype == 2_c_int) then
         if (rq(r)%first < 0_c_int64_t) rq(r)%first = 0_c_int64_t
         if (rq(r)%last >= int(n, c_int64_t)) rq(r)%last = int(n, c_int64_t) - 1_c_int64_t
      endif
   enddo
   do r = 1_int32, int(io%size, int32)
      if (rq(r)%rtype == 1_c_int) then
         do k = 1_int64, int(io%items_count, int64)
            fd(k) = rq(r)%selected
         enddo
      elseif (rq(r)%rtype == 2_c_int) then
         do k = rq(r)%first, rq(r)%last
            fd(k + 1_int64) = rq(r)%selected
         enddo
      endif
   enddo
   endsubroutine apply_dear

   subroutine flags_cmp(where, fd, fb)
   !< Both sides' selection flags.
   character(len=*), intent(in) :: where !< Where.
   logical(c_bool),  intent(in) :: fd(:) !< Dear's.
   logical(c_bool),  intent(in) :: fb(:) !< B's.
   integer(int32)               :: k     !< Item.

   do k = 1_int32, size(fd, kind=int32)
      if (fd(k) .neqv. fb(k)) then
         call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': the selection differs at item ' // itoa(k))
         return
      endif
   enddo
   endsubroutine flags_cmp

   subroutine state_cmp(where, m)
   !< Dear ImGui's persistent state of B's scope `m`'s ID against B's.
   character(len=*), intent(in) :: where !< Where.
   integer(int32),   intent(in) :: m     !< B's scope.
   type(c_ptr)                  :: p     !< Dear ImGui's state.
   type(dear_ms_state), pointer :: s     !< ... mapped.
   integer(int32)               :: st    !< B's.

   st = ctx%ms_temp(m)%storage
   p = igGetMultiSelectState(int(ctx%ms_states(st)%id, c_int))
   if (.not. c_associated(p)) then
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': Dear ImGui has no state of the scope''s ID')
      return
   endif
   call c_f_pointer(p, s)
   nstate = nstate + 1_int32
   associate(b => ctx%ms_states(st))
   if (s%range_src_item /= b%range_src_item .or. int(s%range_selected, int32) /= b%range_selected .or. &
       s%nav_id_item /= b%nav_id_item .or. int(s%nav_id_selected, int32) /= b%nav_id_selected .or. &
       int(s%last_size, int32) /= b%last_selection_size) &
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': the state differs (Dear) ' // &
                  itoa(int(s%range_src_item, int32)) // ' ' // itoa(int(s%range_selected, int32)) // ' ' // &
                  itoa(int(s%nav_id_item, int32)) // ' ' // itoa(int(s%nav_id_selected, int32)) // ' ' // &
                  itoa(int(s%last_size, int32)) // ' (B) ' // itoa(int(b%range_src_item, int32)) // ' ' // &
                  itoa(b%range_selected) // ' ' // itoa(int(b%nav_id_item, int32)) // ' ' // itoa(b%nav_id_selected) // &
                  ' ' // itoa(b%last_selection_size))
   endassociate
   endsubroutine state_cmp

   subroutine box_cmp(where, m)
   !< The box-selection of B's scope `m`, when active on either side, against Dear ImGui's.
   character(len=*), intent(in) :: where !< Where.
   integer(int32),   intent(in) :: m     !< B's scope.
   type(c_ptr)                  :: p     !< Dear ImGui's.
   type(dear_box), pointer      :: d     !< ... mapped.
   integer(int32)               :: id    !< The scope's box-selection ID.
   logical                      :: ab    !< Active in B.

   id = ctx%ms_temp(m)%box_select_id
   if (id == 0_int32) return
   p = igGetBoxSelectState(int(id, c_int))
   ab = ctx%box_select%id == id .and. ctx%box_select%is_active
   call h_check_l(where // ' box-selection active', c_associated(p), ab)
   if (.not. (c_associated(p) .and. ab)) return
   call c_f_pointer(p, d)
   nbox = nbox + 1_int32
   associate(b => ctx%box_select)
   if (any(d%start_rel /= b%start_pos_rel) .or. any(d%end_rel /= b%end_pos_rel) .or. any(d%accum /= b%scroll_accum) &
       .or. any(d%rect_prev /= b%rect_prev) .or. any(d%rect_curr /= b%rect_curr)) &
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': the box differs (Dear) ' // ftoa(d%rect_curr(1)) // &
                  ' ' // ftoa(d%rect_curr(2)) // ' ' // ftoa(d%rect_curr(3)) // ' ' // ftoa(d%rect_curr(4)) // ' (B) ' // &
                  ftoa(b%rect_curr(1)) // ' ' // ftoa(b%rect_curr(2)) // ' ' // ftoa(b%rect_curr(3)) // ' ' // &
                  ftoa(b%rect_curr(4)))
   if (any(d%unclip_rect /= b%unclip_rect)) call h_fail('frame ' // itoa(frame_now) // ' ' // where // &
                                                        ': the box''s unclipped region differs')
   if (logical(d%from_void) .neqv. b%is_started_from_void) call h_fail('frame ' // itoa(frame_now) // ' ' // where // &
                                                                     ': the box''s start differs')
   if (b%unclip_rect(1) <= b%unclip_rect(3) .and. b%unclip_rect(2) <= b%unclip_rect(4)) then ! the unclipped mode's test
      if (.not. rect_in(ctx%windows(ctx%current_window)%clip_rect, b%unclip_rect)) nunclip = nunclip + 1_int32
   endif
   endassociate
   endsubroutine box_cmp

   pure function rect_in(c, r) result(yes)
   !< Both corners of `r` inside `c` (`ImRect::Contains(ImVec2)` of each).
   real(c_float), intent(in) :: c(4) !< Clip rect.
   real(c_float), intent(in) :: r(4) !< Rect.
   logical                   :: yes  !< Inside.

   yes = r(1) >= c(1) .and. r(2) >= c(2) .and. r(1) < c(3) .and. r(2) < c(4) .and. &
         r(3) >= c(1) .and. r(4) >= c(2) .and. r(3) < c(3) .and. r(4) < c(4)
   endfunction rect_in

   subroutine clip_cmp(where, sg, sb, dstart, dend, clip)
   !< A clipper's step on both sides.
   character(len=*),      intent(in) :: where  !< Where.
   logical,               intent(in) :: sg     !< Dear ImGui's step.
   logical,               intent(in) :: sb     !< B's.
   integer(int32),        intent(in) :: dstart !< Dear ImGui's DisplayStart.
   integer(int32),        intent(in) :: dend   !< Its DisplayEnd.
   type(ui_list_clipper), intent(in) :: clip   !< B's clipper.

   if ((sg .neqv. sb) .or. (sb .and. (dstart /= clip%display_start .or. dend /= clip%display_end))) then
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': the clipper''s step differs (Dear) ' // itoa(dstart) // &
                  ' ' // itoa(dend) // ' (B) ' // itoa(clip%display_start) // ' ' // itoa(clip%display_end))
      error stop 'figure_test_ui_multiselect: the clippers diverged'
   endif
   if (sb) nclip = nclip + 1_int32
   endsubroutine clip_cmp

   subroutine toggled_cmp(label)
   !< `IsItemToggledSelection()` on both sides.
   character(len=*), intent(in) :: label !< The item.
   logical                      :: tg, tb !< Results.

   tg = logical(igIsItemToggledSelection())
   tb = ui_is_item_toggled_selection(ctx)
   call h_check_l(label // ' IsItemToggledSelection', tg, tb)
   if (tg .and. tb) ntoggled = ntoggled + 1_int32
   endsubroutine toggled_cmp
endmodule figure_test_ui_multiselect_state

program figure_test_ui_multiselect
!< figure_test_ui_multiselect, the Fortran core's multi-selection against Dear ImGui's: clicks, Ctrl and Shift clicks,
!< box-selection, a clipped list, a table, trees, FIGURE's glue.
!<
!< szaghi/figure#15 P21: see figure_test_ui_multiselect_state.
use figure_test_ui_multiselect_state, only : run

implicit none

call run()
endprogram figure_test_ui_multiselect
