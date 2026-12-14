!< figure_test_ui_multiselect_state, figure_test_ui_multiselect's UI, events and checks.
module figure_test_ui_multiselect_state
!< figure_test_ui_multiselect_state, figure_test_ui_multiselect's UI, events and checks.
!<
!< szaghi/figure#15 P21, P27 (K12): implementation B's multi-selection (figure_ui_multiselect,
!< figure_ui_multiselect_item), checked against the values recorded from B where it equalled Dear ImGui's
!< (figure_ui_pop_harness, figure_test_expect: the frames' draw lists to the bit, the last picture at 0 pixels over
!< threshold 2). Two windows:
!<
!< - "Table": a scrolling table (`ScrollY | RowBg | BordersOuter | BordersV`, the headers row frozen) whose 24 rows go
!<   through a list clipper (the range source included, `IncludeItemByIndex`), a multi-selection begun after the
!<   headers row (`BeginMultiSelect` ending the header's cell) and ended inside the table (ending the last row), its
!<   items selectables (flags 0, as `ig_selectable`) and every sixth a tree node spanning the columns
!<   (`ig_tree_node`'s `OpenOnArrow | OpenOnDoubleClick | SpanAllColumns`, every twelfth a leaf); here
!<   figure_ui_multiselect is called directly (`ui_begin_multi_select`, `ui_set_next_item_selection_user_data`,
!<   `ui_end_multi_select`) and its requests applied as FIGURE's glue applies them;
!< - "Lists", through FIGURE's own glue (figure_ui_multiselect's `ui_fig_multi_select_*`, the port of
!<   native/figure_select.cpp's `fig_multi_select_begin`, `_item`, `_end`; figure_ui_clipper's clipper with the range
!<   source included): a long list of 40 lines in a child, clipped, with `ClearOnEscape | BoxSelect1d` (FIGURE's
!<   cb_select); a short list of 5 items in a tall child with `BoxSelect1d`; a tree of 5 nodes (`ig_tree_node`'s flags,
!<   a child node inside the first); a single-selection list (`SingleSelect`, its items under `PushID`). The tree and
!<   the single list share the window's scope ID (as in FIGURE's figure_test_select), hence one persistent state.
!<
!< The scripted mouse: clicks, Shift+clicks, Ctrl+clicks, a Ctrl+Shift+click, a right click on an item not selected,
!< the wheel scrolling the range source out of view then a Shift+click (the source forgotten by `EndMultiSelect`, the
!< next range from the focused item), a box-selection dragged from the void of the short list, one dragged from an item
!< of the long list past its child's bottom (the child scrolled by the box, the clipper submitting the box's rows), the
!< tree nodes opened by their arrow and by a double click, Ctrl+A and Escape (the scope's shortcuts; P23 owns the
!< keyboard's navigation).
!<
!< Checked on each frame: the statuses and range sources of the glue (its refusals too, around the single list: a
!< second begin, an item past the last, an item with none open), each scope's requests as Begin and End return
!< them (count, types, selected, directions, first and last items, the `IO`'s range source, focused item, items count),
!< the selection flags after Begin and after End, each scope's persistent state (range source, its selected state,
!< focused item and its state, last selection size), the box-selection's state while active (start and end in the
!< contents' space, the scroll's accumulator, the rectangles of the last and this frame, the unclipped region), the
!< clippers' steps, every item's queries, rect and `IsItemToggledSelection`, the tree nodes' open states, the child
!< windows' positions, sizes and scrolling.
use, intrinsic :: iso_c_binding, only : c_bool, c_float
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure_cimgui_enums, only : ImGuiWindowFlags_NoMove, ImGuiChildFlags_Borders, ImGuiMod_Ctrl, ImGuiMod_Shift,     &
                                ImGuiKey_A, ImGuiKey_Escape,                                                          &
                                ImGuiMultiSelectFlags_ClearOnEscape, ImGuiMultiSelectFlags_BoxSelect1d,               &
                                ImGuiMultiSelectFlags_SingleSelect, ImGuiTreeNodeFlags_OpenOnArrow,                   &
                                ImGuiTreeNodeFlags_OpenOnDoubleClick, ImGuiTreeNodeFlags_SpanAllColumns,              &
                                ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_Selected, ImGuiTableFlags_ScrollY,        &
                                ImGuiTableFlags_RowBg, ImGuiTableFlags_BordersOuter, ImGuiTableFlags_BordersV,        &
                                ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_WidthFixed
use figure_test_expect, only : expect
use figure_ui_clipper, only : ui_list_clipper, ui_clipper_begin, ui_clipper_include_item, ui_clipper_step
use figure_ui_context, only : ui_push_id_int, ui_pop_id, ui_is_item_toggled_selection
use figure_ui_io, only : io_add_key
use figure_ui_multiselect, only : ui_begin_multi_select, ui_end_multi_select, ui_selection_apply_requests, &
                                  ui_fig_multi_select_begin, ui_fig_multi_select_end, ui_fig_multi_select_item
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
logical(c_bool)           :: lf_b(NL) = .false.  !< The long list's flags.
logical(c_bool)           :: sf_b(NS) = .false.  !< The short list's.
logical(c_bool)           :: tf_b(NT) = .false.  !< The table's.
logical(c_bool)           :: rf_b(NTR) = .false. !< The tree's.
logical(c_bool)           :: of_b(N1) = .false.  !< The single list's.
logical                   :: table_begun = .false. !< The table's scope begun once (the glue's IO checked from then on,
                                                   !< as the side-by-side test compared Dear ImGui's first scope's IO).
integer(int32)            :: view(2) = [1_int32, 8_int32] !< The long list's lines in view (its clipper's last range).
integer(int32)            :: tview(2) = [1_int32, 8_int32] !< The table's rows in view.
integer(int32)            :: nreq = 0_int32      !< Requests checked.
integer(int32)            :: nreq_type(2) = 0_int32 !< ... set-all, set-range.
integer(int32)            :: nscope = 0_int32    !< Scopes checked (Begin and End).
integer(int32)            :: nstate = 0_int32    !< Persistent states checked.
integer(int32)            :: nbox = 0_int32      !< Frames with an active box-selection checked.
integer(int32)            :: nunclip = 0_int32   !< ... in the unclipped mode.
integer(int32)            :: ntoggled = 0_int32  !< Items toggling their selection.
integer(int32)            :: nclip = 0_int32     !< Clipper steps checked.
integer(int32)            :: nopen = 0_int32     !< Tree nodes open.
integer(int32)            :: nscrolled = 0_int32 !< Frames the long list was scrolled.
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
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_multiselect: scopes checked ', nscope, &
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
   !< A key or modifier event.
   integer(int32), intent(in) :: k    !< `ImGuiKey` or `ImGuiMod_*`.
   logical,        intent(in) :: down !< Pressed.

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
   ! the table (figure_ui_multiselect called directly)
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
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   call h_window('Table', 10.0_c_float, 10.0_c_float, 380.0_c_float, 300.0_c_float, vb, ImGuiWindowFlags_NoMove)
   if (vb) call table_ui()
   call h_end()
   call h_window('Lists', 400.0_c_float, 10.0_c_float, 390.0_c_float, 580.0_c_float, vb, ImGuiWindowFlags_NoMove)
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
   call h_end()
   if (f == NF) continue
   endsubroutine script

   subroutine child_begin(id, height)
   !< A bordered child (`ig_begin_child(id, height=, border=.true.)`), checked.
   character(len=*), intent(in) :: id     !< Child.
   real(c_float),    intent(in) :: height !< Height.
   logical                      :: vb     !< Result.

   vb = ui_begin_child(ctx, id, 0.0_c_float, height, ImGuiChildFlags_Borders)
   call h_check_l('BeginChild(' // id // ')', vb)
   call h_window_cmp(id)
   endsubroutine child_begin

   subroutine child_end()
   !< `EndChild`.

   call ui_end_child(ctx)
   endsubroutine child_end

   subroutine long_list()
   !< The long list through FIGURE's glue: the selection, the clipper keeping the range source.
   type(ui_list_clipper) :: clip !< Clipper.
   integer(int32)        :: srcb !< Range source.
   logical               :: sb   !< Step.
   integer(int32)        :: i    !< Line.

   call glue_begin('long', MS_LONG, lf_b, NL, srcb)
   call ui_clipper_begin(clip, ctx, NL)
   if (srcb >= 0_int32 .and. srcb < NL) call ui_clipper_include_item(clip, srcb)
   do
      sb = ui_clipper_step(clip, ctx)
      call clip_cmp('long', sb, clip)
      if (.not. sb) exit
      view = [clip%display_start + 1_int32, clip%display_end]
      do i = clip%display_start + 1_int32, clip%display_end
         call glue_item('long', i, NL)
         call selectable('line ' // itoa(i), lf_b(i))
      enddo
   enddo
   call glue_end('long', lf_b, NL)
   if (frame_now > 84_int32 .and. frame_now < 120_int32 .and. ctx%windows(ctx%current_window)%scroll(2) /= long_scroll) &
      nscrolled = nscrolled + 1_int32
   long_scroll = ctx%windows(ctx%current_window)%scroll(2)
   endsubroutine long_list

   subroutine short_list()
   !< The short list through FIGURE's glue (a box-selection from its void).
   integer(int32) :: srcb !< Range source.
   integer(int32) :: i    !< Item.

   call glue_begin('short', int(ImGuiMultiSelectFlags_BoxSelect1d, int32), sf_b, NS, srcb)
   do i = 1_int32, NS
      call glue_item('short', i, NS)
      call selectable('item ' // itoa(i), sf_b(i))
   enddo
   call glue_end('short', sf_b, NS)
   endsubroutine short_list

   subroutine tree()
   !< A tree through FIGURE's glue: nodes 1 and 3 open by their arrow, node 1a inside node 1.
   integer(int32) :: srcb !< Range source.
   logical        :: o    !< Open.

   call glue_begin('tree', 0_int32, rf_b, NTR, srcb)
   o = node('node 1', 1_int32, .false.)
   if (o) then
      if (node('node 1a', 5_int32, .true.)) call ui_tree_pop(ctx)
      call ui_tree_pop(ctx)
   endif
   if (node('node 2', 2_int32, .true.)) call ui_tree_pop(ctx)
   if (node('node 3', 3_int32, .false.)) call ui_tree_pop(ctx)
   if (node('node 4', 4_int32, .true.)) call ui_tree_pop(ctx)
   call glue_end('tree', rf_b, NTR)
   endsubroutine tree

   function node(label, i, leaf) result(open)
   !< A tree node of the tree (`ig_tree_node(label, leaf=, selected=, index=i)`), checked.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: i     !< Index (from 1).
   logical,          intent(in) :: leaf  !< A leaf.
   logical                      :: open  !< Open.
   integer(int32)               :: tfl   !< Flags.

   call glue_item('tree', i, NTR)
   tfl = TREE_FLAGS
   if (leaf) tfl = ior(tfl, ImGuiTreeNodeFlags_Leaf)
   if (rf_b(i)) tfl = ior(tfl, ImGuiTreeNodeFlags_Selected)
   open = ui_tree_node_ex(ctx, label, tfl)
   call h_check_l('TreeNodeEx(' // label // ')', open)
   call h_status(label)
   call toggled_cmp(label)
   if (open .and. .not. leaf) nopen = nopen + 1_int32
   endfunction node

   subroutine single_list()
   !< The single-selection list through FIGURE's glue, its items under `PushID`.
   integer(int32) :: srcb !< Range source.
   integer(int32) :: i    !< Item.
   logical        :: pb   !< Result.

   call glue_begin('single', int(ImGuiMultiSelectFlags_SingleSelect, int32), of_b, N1, srcb)
   do i = 1_int32, N1
      call ui_push_id_int(ctx, i)
      call glue_item('single', i, N1)
      pb = ui_selectable(ctx, 'one of three', logical(of_b(i)))
      call h_pressed('one ' // itoa(i), pb)
      call h_status('one ' // itoa(i))
      call toggled_cmp('one ' // itoa(i))
      call ui_pop_id(ctx)
   enddo
   call glue_refusals('single', N1, .true.)
   call glue_end('single', of_b, N1)
   call glue_refusals('single', N1, .false.)
   endsubroutine single_list

   subroutine glue_refusals(what, n, open)
   !< FIGURE's glue refusing (FIG_ERR_STATE, FIG_ERR_ARGUMENT), its statuses checked: with the scope `what` of `n` items
   !< open, a second begin and an item past the last; with none open, an item.
   character(len=*), intent(in) :: what !< Scope.
   integer(int32),   intent(in) :: n    !< Its items.
   logical,          intent(in) :: open !< It is open.
   integer(int32)               :: sb, nb !< Status, count or range source.

   if (open) then
      sb = ui_fig_multi_select_begin(ctx, int(ImGuiMultiSelectFlags_SingleSelect, int32), of_b, n, nb)
      call h_check_i(what // ' a second fig_multi_select_begin status', sb)
      call h_check_i(what // ' a second fig_multi_select_begin range source', nb)
      sb = ui_fig_multi_select_item(ctx, n, nb)
      call h_check_i(what // ' fig_multi_select_item past the last status', sb)
      call h_check_i(what // ' fig_multi_select_item past the last count', nb)
   else
      sb = ui_fig_multi_select_item(ctx, 0_int32, nb)
      call h_check_i(what // ' fig_multi_select_item with none open status', sb)
      call h_check_i(what // ' fig_multi_select_item with none open count', nb)
   endif
   endsubroutine glue_refusals

   subroutine table_ui()
   !< The table: figure_ui_multiselect called directly; its rows through a clipper.
   type(ui_list_clipper) :: clip  !< Clipper.
   integer(int32)        :: m     !< Scope.
   integer(int32)        :: i, tfl !< Row, flags.
   integer(int32)        :: flags !< Table flags.
   logical               :: tb, sb, ob, cb !< Results.

   flags = int(ior(ior(ImGuiTableFlags_ScrollY, ImGuiTableFlags_RowBg), ior(ImGuiTableFlags_BordersOuter, &
               ImGuiTableFlags_BordersV)), int32)
   tb = ui_begin_table(ctx, 'files', 3_int32, flags, 0.0_c_float, 230.0_c_float)
   call h_check_l('BeginTable', tb)
   if (.not. tb) return
   call ui_table_setup_scroll_freeze(ctx, 0_int32, 1_int32)
   call ui_table_setup_column(ctx, 'Name', ImGuiTableColumnFlags_WidthStretch)
   call ui_table_setup_column(ctx, 'Size', ImGuiTableColumnFlags_WidthFixed, 60.0_c_float)
   call ui_table_setup_column(ctx, 'Kind', ImGuiTableColumnFlags_WidthFixed, 70.0_c_float)
   call ui_table_headers_row(ctx)
   ! Begin: in a table whose header's cell is open
   table_begun = .true.
   m = ui_begin_multi_select(ctx, 0_int32, int(count(tf_b), int32), NT)
   call io_cmp('table Begin', m)
   call ui_selection_apply_requests(ctx, m, tf_b, NT)
   call flags_cmp('table Begin', tf_b)
   call ui_clipper_begin(clip, ctx, NT)
   if (ctx%ms_temp(m)%range_src_item >= 0_int64) call ui_clipper_include_item(clip, int(ctx%ms_temp(m)%range_src_item, &
                                                                                         int32))
   do
      sb = ui_clipper_step(clip, ctx)
      call clip_cmp('table', sb, clip)
      if (.not. sb) exit
      tview = [clip%display_start + 1_int32, clip%display_end]
      do i = clip%display_start + 1_int32, clip%display_end
         call ui_table_next_row(ctx)
         cb = ui_table_next_column(ctx)
         call h_check_l('TableNextColumn', cb)
         call ui_set_next_item_selection_user_data(ctx, int(i - 1_int32, int64))
         if (mod(i, 6_int32) == 0_int32) then
            tfl = ior(TREE_FLAGS, ImGuiTreeNodeFlags_SpanAllColumns)
            if (mod(i, 12_int32) == 0_int32) tfl = ior(tfl, ImGuiTreeNodeFlags_Leaf)
            ob = ui_tree_node_ex(ctx, 'folder ' // itoa(i), merge(ior(tfl, ImGuiTreeNodeFlags_Selected), tfl, &
                                                                  logical(tf_b(i))))
            call h_check_l('TreeNodeEx(folder ' // itoa(i) // ')', ob)
            call h_status('folder ' // itoa(i))
            call toggled_cmp('folder ' // itoa(i))
            if (ob .and. iand(tfl, ImGuiTreeNodeFlags_Leaf) == 0_int32) nopen = nopen + 1_int32
            if (ob) call ui_tree_pop(ctx)
         else
            call selectable('file ' // itoa(i), tf_b(i))
         endif
         cb = ui_table_next_column(ctx)
         call h_check_l('TableNextColumn', cb)
         call ui_text(ctx, itoa(i * 7_int32) // ' kB')
         cb = ui_table_next_column(ctx)
         call h_check_l('TableNextColumn', cb)
         call ui_text(ctx, merge('dir ', 'text', mod(i, 6_int32) == 0_int32))
      enddo
   enddo
   ! End: inside the table's last row
   m = ui_end_multi_select(ctx)
   call io_cmp('table End', m)
   call ui_selection_apply_requests(ctx, m, tf_b, NT)
   call flags_cmp('table End', tf_b)
   call state_cmp('table', m)
   call ui_end_table(ctx)
   endsubroutine table_ui

   ! the calls checked

   subroutine selectable(label, fb)
   !< `Selectable(label, selected)` of a multi-selection's item (its selection data given), checked.
   character(len=*), intent(in) :: label !< Label.
   logical(c_bool),  intent(in) :: fb    !< Selected.
   logical                      :: pb    !< Result.

   pb = ui_selectable(ctx, label, logical(fb))
   call h_pressed(label, pb)
   call h_status(label)
   call toggled_cmp(label)
   endsubroutine selectable

   subroutine glue_begin(what, ms_flags, fb, n, srcb)
   !< FIGURE's `fig_multi_select_begin` (B's), checked: status, range source, requests, flags.
   character(len=*), intent(in)    :: what     !< Scope.
   integer(int32),   intent(in)    :: ms_flags !< ImGuiMultiSelectFlags.
   logical(c_bool),  intent(inout) :: fb(:)    !< Flags.
   integer(int32),   intent(in)    :: n        !< Items.
   integer(int32),   intent(out)   :: srcb     !< Range source.
   integer(int32)                  :: sb       !< Status.

   sb = ui_fig_multi_select_begin(ctx, ms_flags, fb, n, srcb)
   call h_check_i(what // ' fig_multi_select_begin status', sb)
   call h_check_i(what // ' range source', srcb)
   if (table_begun) call io_cmp(what // ' Begin', ctx%ms_stacked)
   call flags_cmp(what // ' Begin', fb)
   endsubroutine glue_begin

   subroutine glue_item(what, i, n)
   !< FIGURE's `fig_multi_select_item` (B's) for item `i` (from 1), checked.
   character(len=*), intent(in) :: what !< Scope.
   integer(int32),   intent(in) :: i    !< Item.
   integer(int32),   intent(in) :: n    !< Items.
   integer(int32)               :: sb, nb !< Status, count.

   sb = ui_fig_multi_select_item(ctx, i - 1_int32, nb)
   call h_check_i(what // ' fig_multi_select_item status', sb)
   call h_check_i(what // ' fig_multi_select_item count', nb)
   if (nb /= n) call h_fail('frame ' // itoa(frame_now) // ' ' // what // ': the items count differs')
   endsubroutine glue_item

   subroutine glue_end(what, fb, n)
   !< FIGURE's `fig_multi_select_end` (B's), checked: requests, flags, the persistent state, the box-selection.
   character(len=*), intent(in)    :: what  !< Scope.
   logical(c_bool),  intent(inout) :: fb(:) !< Flags.
   integer(int32),   intent(in)    :: n     !< Items.
   integer(int32)                  :: m     !< Scope.

   m = ctx%ms_stacked
   call ui_fig_multi_select_end(ctx, fb, n)
   if (table_begun) call io_cmp(what // ' End', m)
   call flags_cmp(what // ' End', fb)
   call state_cmp(what, m)
   call box_cmp(what, m)
   endsubroutine glue_end

   ! checks

   subroutine io_cmp(where, m)
   !< Scope `m`'s IO checked: the requests (type, selected, direction, first..last), the range source, the focused item
   !< and its state, the items count.
   character(len=*), intent(in)  :: where !< Where.
   integer(int32),   intent(in)  :: m     !< Scope.
   integer(int32)                :: r     !< Request.
   character(len=:), allocatable :: w     !< Message's prefix.
   character(len=:), allocatable :: t     !< The requests as text.

   w = 'frame ' // itoa(frame_now) // ' ' // where
   nscope = nscope + 1_int32
   associate(ms => ctx%ms_temp(m))
   call expect(fl() // where // ': io', i8toa(ms%range_src_item) // ' ' // i8toa(ms%nav_id_item) // ' ' // &
               merge('T', 'F', ms%nav_id_selected) // ' ' // itoa(ms%items_count) // ' requests ' // itoa(ms%n_req))
   t = ''
   do r = 1_int32, ms%n_req
      if (trace) write(output_unit, '(A,I0,A,I0,1X,L1,1X,I0,1X,I0,A,I0)') trim(w) // ' request ', r, ': ', &
         ms%req_type(r), ms%req_selected(r), ms%req_direction(r), ms%req_first(r), '..', ms%req_last(r)
      nreq = nreq + 1_int32
      if (r > 1_int32) t = t // '; '
      t = t // itoa(ms%req_type(r)) // ' ' // merge('T', 'F', ms%req_selected(r)) // ' ' // itoa(ms%req_direction(r)) // &
          ' ' // i8toa(ms%req_first(r)) // '..' // i8toa(ms%req_last(r))
      if (ms%req_type(r) >= 1_int32 .and. ms%req_type(r) <= 2_int32) &
         nreq_type(ms%req_type(r)) = nreq_type(ms%req_type(r)) + 1_int32
   enddo
   if (ms%n_req > 0_int32) call expect(fl() // where // ': requests', t)
   endassociate
   endsubroutine io_cmp

   subroutine flags_cmp(where, fb)
   !< The selection flags checked.
   character(len=*), intent(in) :: where !< Where.
   logical(c_bool),  intent(in) :: fb(:) !< Flags.

   call expect(fl() // where // ': selection', logical(fb))
   endsubroutine flags_cmp

   subroutine state_cmp(where, m)
   !< The persistent state of scope `m`'s ID checked.
   character(len=*), intent(in) :: where !< Where.
   integer(int32),   intent(in) :: m     !< Scope.
   integer(int32)               :: st    !< State.

   st = ctx%ms_temp(m)%storage
   nstate = nstate + 1_int32
   associate(b => ctx%ms_states(st))
   call expect(fl() // where // ': state', i8toa(b%range_src_item) // ' ' // itoa(b%range_selected) // ' ' // &
               i8toa(b%nav_id_item) // ' ' // itoa(b%nav_id_selected) // ' ' // itoa(b%last_selection_size))
   endassociate
   endsubroutine state_cmp

   subroutine box_cmp(where, m)
   !< The box-selection of scope `m`, when active, checked.
   character(len=*), intent(in) :: where !< Where.
   integer(int32),   intent(in) :: m     !< Scope.
   integer(int32)               :: id    !< The scope's box-selection ID.
   logical                      :: ab    !< Active.

   id = ctx%ms_temp(m)%box_select_id
   if (id == 0_int32) return
   ab = ctx%box_select%id == id .and. ctx%box_select%is_active
   call h_check_l(where // ' box-selection active', ab)
   if (.not. ab) return
   nbox = nbox + 1_int32
   associate(b => ctx%box_select)
   call expect(fl() // where // ': box', [b%is_started_from_void], [b%start_pos_rel, b%end_pos_rel, b%scroll_accum, &
               b%rect_prev, b%rect_curr, b%unclip_rect])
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

   subroutine clip_cmp(where, sb, clip)
   !< A clipper's step checked (its range when it steps).
   character(len=*),      intent(in) :: where !< Where.
   logical,               intent(in) :: sb    !< Stepped.
   type(ui_list_clipper), intent(in) :: clip  !< Clipper.

   if (sb) then
      call expect(fl() // where // ': clipper step', [clip%display_start, clip%display_end])
      nclip = nclip + 1_int32
   else
      call expect(fl() // where // ': clipper step', [-1_int32])
   endif
   endsubroutine clip_cmp

   subroutine toggled_cmp(label)
   !< `IsItemToggledSelection()` checked.
   character(len=*), intent(in) :: label !< The item.
   logical                      :: tb    !< Result.

   tb = ui_is_item_toggled_selection(ctx)
   call h_check_l(label // ' IsItemToggledSelection', tb)
   if (tb) ntoggled = ntoggled + 1_int32
   endsubroutine toggled_cmp

   pure function i8toa(i) result(s)
   !< An int64 as text.
   integer(int64), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=24)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction i8toa
endmodule figure_test_ui_multiselect_state

program figure_test_ui_multiselect
!< figure_test_ui_multiselect, the Fortran core's multi-selection, recorded: clicks, Ctrl and Shift clicks,
!< box-selection, a clipped list, a table, trees, FIGURE's glue.
!<
!< szaghi/figure#15 P21, P27 (K12): see figure_test_ui_multiselect_state.
use figure_test_ui_multiselect_state, only : run

implicit none

call run()
endprogram figure_test_ui_multiselect
