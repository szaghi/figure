!< figure_test_ui_items_state, figure_test_ui_items's UI, events and checks.
module figure_test_ui_items_state
!< figure_test_ui_items_state, figure_test_ui_items's UI, events and checks.
!<
!< szaghi/figure#15 G3 H8, P27 (K12): the item table of implementation B (figure_ui_items over the core's test-engine
!< hooks), checked against the values recorded from B where it equalled figure_items.cpp's over Dear ImGui's
!< (figure_ui_pop_harness, figure_test_expect: the frames' draw lists to the bit, the last picture at 0 pixels over
!< threshold 2).
!<
!< The UI: a main menu bar (`File`: `New`, `Quit`); a window `Items` with a text, buttons with the same visible label
!< (`Run`, `Run##two`), a check box, two radio buttons, a selectable, a tree node (`Leaf`, `$$3/Deep` inside), a
!< collapsing header, a slider, a drag, an integer input with its step buttons, a text field, a combo and its list, a
!< tab bar, a table with its headers, an ID conflict (`Dup` twice), unnamed buttons (one with a tooltip marked, one
!< named by `ui_items_name`), a child window of rows some of them clipped, a popup with items and a sub-menu; a window
!< `Other` with another `Run` and a disabled check box. The scripted mouse opens the tree, the header, the combo (a
!< pick closes it), the popup (a click outside closes it), the menu, the second tab, and toggles the check box.
!<
!< On chosen frames every path of a list (found, several, missing, malformed; relative, absolute, `##id`, `$$n`, `*`)
!< is asked of the table, with and without `must`: the status, the found flag, the state and role, the full path, the
!< message (`find(<path>, must <T|F>)`), the rectangle and the point to click (bits, `... rect`, when found); the value
!< each item found shows and its `equal` (`value(<path>)`); the ID conflicts and the unnamed items listed (`list <n>`).
!< Every answer is checked to the byte.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, output_unit, real32
use figure_cimgui_enums, only : ImGuiChildFlags_Borders
use figure_ui_context, only : ui_push_id_int, ui_pop_id, ui_begin_disabled, ui_end_disabled
use figure_ui_items
use figure_ui_layout, only : ui_set_next_item_width
use figure_ui_menu, only : ui_begin_menu, ui_end_menu, ui_menu_item
use figure_ui_widgets_number, only : ui_input_int
use figure_ui_popup, only : ui_open_popup, ui_begin_popup, ui_end_popup
use figure_ui_table, only : ui_begin_table, ui_table_setup_column, ui_table_headers_row, ui_table_next_row, &
                            ui_table_next_column, ui_end_table
use figure_ui_tabbar, only : ui_begin_tab_bar, ui_end_tab_bar, ui_begin_tab_item, ui_end_tab_item
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_basic, only : ui_checkbox, ui_radio_button, ui_tree_node, ui_tree_pop, ui_collapsing_header
use figure_ui_widgets_combo, only : ui_begin_combo, ui_end_combo
use figure_ui_widgets_text, only : ui_input_text
use figure_ui_widgets_value, only : ui_slider_float, ui_drag_int
use figure_ui_window, only : ui_begin_child, ui_end_child, ui_begin_main_menu_bar, ui_end_main_menu_bar
use figure_test_expect, only : expect
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 64_int32 !< Frames.
integer(int32), parameter :: NPATH = 74_int32 !< Paths asked.
character(len=*), parameter :: PATHS(NPATH) = [character(len=40) :: &
   '//Items', 'Items', 'Items/Run', 'Run', 'Items/Run##two', 'Items/##two', 'Items/Wrap', 'Other/Wrap', 'Wrap', &
   'Items/Red', 'Items/Blue', 'Items/Pick', 'Items/Tree', 'Items/Tree/Leaf', 'Items/Tree/Deep', 'Items/Tree/$$3/Deep', &
   'Items/Tree/$$4/Deep', 'Items/Header', 'Items/Inner', 'Items/Gain', 'Items/Count', 'Items/Steps', 'Items/Steps/+', &
   'Items/Steps/-', 'Items/Name', 'Items/Mode', 'Items/Mode/Slow', 'Items/Mode/Fast', 'Mode/Slow', 'Items/tabs/One', &
   'Items/One', 'Items/Two', 'Items/In one', 'Items/Col A', 'Items/grid/Col A', 'Items/grid/Col B', 'Items/a1', &
   'Items/b1', 'Items/b2', 'Items/Dup', 'Dup', 'Items/##blank', 'Items/##tipped', 'Items/Named', 'Items/##named', &
   'Items/Kids', 'Items/Kids/Row 1', 'Items/Kids/Row 12', 'Kids/Row 5', 'Row 9', 'Items/Open', 'Items/Open/Copy', &
   'Items/Open/More', 'Items/Open/More/Deep item', 'Copy', 'File', '//##MainMenuBar', '//##MainMenuBar/File', &
   'File/New', 'File/Quit', 'Items/*', 'Items/Tree/*', '*', 'Items/Nope', 'Itemz/Run', '//Itemz', 'Items//Run', &
   '/Items', 'Items/Tree/Leaf/x', 'Debug##Default', 'Debug', 'Items/Run/More', 'Other', 'Other/Run'] !< The paths.
integer(int32), parameter :: NCHECK = 11_int32 !< Frames checked.
integer(int32), parameter :: CHECK_FRAMES(NCHECK) = [5, 13, 17, 21, 27, 29, 35, 38, 47, 52, 63] !< ...

logical                  :: wrap_b = .false.   !< The check box.
logical                  :: dwrap_b = .true.   !< The disabled check box.
real(real32)             :: gain_b = 0.25_real32  !< The slider.
integer(int32)           :: count_b = 7_int32  !< The drag.
integer(int32)           :: steps_b = 3_int32  !< The integer input.
character(len=32)        :: name_b             !< The text.
integer(int32)           :: mode = 0_int32     !< The combo's choice.
integer(int32)           :: nqueries = 0_int32       !< Queries checked.
integer(int32)           :: nfound = 0_int32   !< Items found.
integer(int32)           :: nseveral = 0_int32 !< Paths naming several items.
integer(int32)           :: nmissing = 0_int32 !< Paths naming none.
integer(int32)           :: nvalues = 0_int32  !< Values checked.
integer(int32)           :: nshown = 0_int32   !< Values not empty.
integer(int32)           :: nlist = 0_int32    !< List entries checked.
integer(int32)           :: nchecked = 0_int32 !< Frames checked.
integer(int32)           :: roles(0:8) = 0_int32 !< Roles found.
integer(int32)           :: outcome(3, NPATH) = 0_int32 !< Each path's outcomes: found, several, none.

contains
   subroutine run()
   !< The test.
   logical        :: ok !< Passed.
   integer(int32) :: k  !< Counter.

   name_b = 'hello' // achar(0)
   call h_run('figure_test_ui_items', NF, inject, script, rendered)
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_items: frames checked ', nchecked, &
      ', queries ', nqueries, &
      ', found ', nfound, ', several ', nseveral, ', missing ', nmissing
   write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_items: values ', nvalues, ' (not empty ', nshown, &
      '), list entries ', nlist
   write(output_unit, '(A,9(1X,I0))') 'figure_test_ui_items: roles found (other .. input)', roles
   write(output_unit, '(A)') 'figure_test_ui_items: paths (frames found, several, none):'
   do k = 1_int32, NPATH
      write(output_unit, '(3A,3(1X,I0))') '   "', trim(PATHS(k)), '"', outcome(:, k)
   enddo
   ok = h_summary_line(NF) .and. nchecked == NCHECK .and. nfound > 300_int32 .and. &
        nseveral > 10_int32 .and. nmissing > 50_int32 .and. nshown > 40_int32 .and. nlist > 10_int32 .and. &
        all(roles(1:8) > 0_int32)
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine click(f, f0)
   !< A left click: pressed at `f0`, released at `f0 + 1`.
   integer(int32), intent(in) :: f  !< Frame.
   integer(int32), intent(in) :: f0 !< Press frame.

   if (f == f0) call h_btn(0_int32, .true.)
   if (f == f0 + 1_int32) call h_btn(0_int32, .false.)
   endsubroutine click

   subroutine inject(f)
   !< The events queued before frame `f`; B's items recorded from the first frame.
   integer(int32), intent(in) :: f !< Frame.

   if (f == 1_int32) call ui_items_record(ctx, .true.)
   select case (f)
   case (8)
      call h_aim('Tree', fx=0.05_c_float)
   case (12)
      call h_aim('Header')
   case (16)
      call h_aim('Mode')
   case (20)
      call h_aim('Slow')
   case (24)
      call h_aim('Open')
   case (30)
      call h_aim('File')
   case (27)
      call h_aim('More')
   case (36)
      call h_pos(700.0_c_float, 560.0_c_float)
   case (42)
      call h_aim('Two')
   case (45)
      call h_aim('Wrap')
   case (50)
      call h_aim('Steps')
   endselect
   call click(f, 9_int32)
   call click(f, 13_int32)
   call click(f, 17_int32)
   call click(f, 21_int32)
   call click(f, 25_int32)
   call click(f, 31_int32) ! the popup closed
   call click(f, 33_int32) ! the menu opened
   call click(f, 37_int32)
   call click(f, 43_int32)
   call click(f, 46_int32)
   endsubroutine inject

   subroutine rendered(f)
   !< After B's frame `f`: its items become the last frame's (as Dear ImGui's at the native layer's frame begin).
   integer(int32), intent(in) :: f !< Frame.

   if (f > 0_int32) call ui_items_frame_begin(ctx, bframe, owners)
   endsubroutine rendered

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`; the queries on the frames checked.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   if (any(CHECK_FRAMES == f)) call check_all()
   call main_menu_bar()
   call h_window('Items', 10.0_c_float, 30.0_c_float, 380.0_c_float, 560.0_c_float, vb)
   if (vb) call items_window()
   call h_end()
   call h_window('Other', 400.0_c_float, 30.0_c_float, 300.0_c_float, 160.0_c_float, vb)
   if (vb) then
      if (h_button('Run')) continue
      call ui_begin_disabled(ctx, .true.)
      call check('Wrap##o', dwrap_b)
      call ui_end_disabled(ctx)
   endif
   call h_end()
   endsubroutine script

   subroutine main_menu_bar()
   !< The main menu bar: `File` (`New`, `Quit`).
   logical :: ob !< Result.

   ob = ui_begin_main_menu_bar(ctx)
   call h_check_l('BeginMainMenuBar', ob)
   if (.not. ob) return
   ob = ui_begin_menu(ctx, 'File')
   call h_check_l('BeginMenu(File)', ob)
   call h_status('File')
   if (ob) then
      call item('New')
      call item('Quit')
      call ui_end_menu(ctx)
   endif
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_menu_bar

   subroutine items_window()
   !< The window `Items`.
   logical         :: ob !< Result.
   integer(int32)  :: k  !< Counter.

   call h_text('Controls')
   if (h_button('Run')) continue
   call h_same_line()
   if (h_button('Run##two')) continue
   call check('Wrap', wrap_b)
   ob = ui_radio_button(ctx, 'Red', .true.)
   call h_pressed('Red', ob)
   call h_same_line()
   ob = ui_radio_button(ctx, 'Blue', .false.)
   call h_pressed('Blue', ob)
   if (h_sel('Pick')) continue
   ! a popup with items and a sub-menu
   if (h_button('Open')) then
      call ui_open_popup(ctx, 'pop')
   endif
   ob = ui_begin_popup(ctx, 'pop')
   call h_check_l('BeginPopup(pop)', ob)
   if (ob) then
      if (h_sel('Copy')) continue
      if (h_sel('Paste')) continue
      ob = ui_begin_menu(ctx, 'More')
      call h_check_l('BeginMenu(More)', ob)
      call h_status('More')
      if (ob) then
         call item('Deep item')
         call ui_end_menu(ctx)
      endif
      call ui_end_popup(ctx)
   endif
   ! a tree node: a leaf and an item under a PushID(3)
   ob = ui_tree_node(ctx, 'Tree')
   call h_check_l('TreeNode(Tree)', ob)
   call h_status('Tree')
   if (ob) then
      if (h_button('Leaf')) continue
      call ui_push_id_int(ctx, 3_int32)
      if (h_button('Deep')) continue
      call ui_pop_id(ctx)
      call ui_tree_pop(ctx)
   endif
   ob = ui_collapsing_header(ctx, 'Header')
   call h_check_l('CollapsingHeader', ob)
   call h_status('Header')
   if (ob) then
      call h_text('Inside the header')
      if (h_sel('Inner')) continue
   endif
   ! values
   ob = ui_slider_float(ctx, 'Gain', gain_b, 0.0_real32, 1.0_real32)
   call h_pressed('Gain', ob)
   call h_status('Gain')
   ob = ui_drag_int(ctx, 'Count', count_b, 1.0_c_float, 0_int32, 100_int32)
   call h_pressed('Count', ob)
   ob = ui_input_int(ctx, 'Steps', steps_b)
   call h_pressed('Steps', ob)
   call h_status('Steps')
   ob = ui_input_text(ctx, 'Name', name_b)
   call h_pressed('Name', ob)
   ! a combo
   ob = ui_begin_combo(ctx, 'Mode', merge('Fast', 'Slow', mode == 0_int32))
   call h_check_l('BeginCombo(Mode)', ob)
   call h_status('Mode')
   if (ob) then
      if (h_sel('Fast', mode == 0_int32)) mode = 0_int32
      if (h_sel('Slow', mode == 1_int32)) mode = 1_int32
      call ui_end_combo(ctx)
   endif
   ! a tab bar
   ob = ui_begin_tab_bar(ctx, 'tabs')
   call h_check_l('BeginTabBar', ob)
   if (ob) then
      ob = ui_begin_tab_item(ctx, 'One')
      call h_check_l('BeginTabItem(One)', ob)
      call h_status('One')
      if (ob) then
         if (h_button('In one')) continue
         call ui_end_tab_item(ctx)
      endif
      ob = ui_begin_tab_item(ctx, 'Two')
      call h_check_l('BeginTabItem(Two)', ob)
      call h_status('Two')
      if (ob) then
         call h_text('In two')
         call ui_end_tab_item(ctx)
      endif
      call ui_end_tab_bar(ctx)
   endif
   ! a table
   ob = ui_begin_table(ctx, 'grid', 2_int32)
   call h_check_l('BeginTable', ob)
   if (ob) then
      call ui_table_setup_column(ctx, 'Col A')
      call ui_table_setup_column(ctx, 'Col B')
      call ui_table_headers_row(ctx)
      call ui_table_next_row(ctx)
      call next_column()
      call h_text('a1')
      call next_column()
      if (h_sel('b1')) continue
      call ui_table_next_row(ctx)
      call next_column()
      call h_text('a2')
      call next_column()
      if (h_button('b2')) continue
      call ui_end_table(ctx)
   endif
   ! an ID conflict, unnamed items, a named one
   if (h_button('Dup')) continue
   call h_same_line()
   if (h_button('Dup')) continue
   if (h_button('##blank')) continue
   call h_same_line()
   if (h_button('##tipped')) continue
   call ui_items_tooltip_last(ctx)
   call h_same_line()
   if (h_button('##named')) continue
   call ui_items_name(ctx, 'Named##x')
   ! a child window of rows, some clipped
   ob = ui_begin_child(ctx, 'Kids', 0.0_c_float, 70.0_c_float, int(ImGuiChildFlags_Borders, int32), 0_int32)
   call h_check_l('BeginChild', ob)
   if (ob) then
      do k = 1_int32, 12_int32
         if (h_sel('Row ' // itoa(k))) continue
      enddo
   endif
   call ui_end_child(ctx)
   endsubroutine items_window

   subroutine next_column()
   !< `TableNextColumn`, checked.
   logical :: ob !< Result.

   ob = ui_table_next_column(ctx)
   call h_check_l('TableNextColumn', ob)
   endsubroutine next_column

   subroutine check(label, vb)
   !< `Checkbox(label, v)`, checked with the value.
   character(len=*), intent(in)    :: label !< Label.
   logical,          intent(inout) :: vb    !< Value.
   logical                         :: ob    !< Result.

   ob = ui_checkbox(ctx, label, vb)
   call h_pressed(label, ob)
   call h_status(label)
   call h_check_l(label // ': checked', vb)
   endsubroutine check

   subroutine item(label)
   !< `MenuItem(label)`, checked.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: ob    !< Result.

   ob = ui_menu_item(ctx, label)
   call h_pressed(label, ob)
   call h_status(label)
   endsubroutine item

   ! the queries

   subroutine check_all()
   !< Every path asked of the table (with and without `must`), the values of the items found, the lists.
   integer(int32) :: k !< Counter.

   nchecked = nchecked + 1_int32
   do k = 1_int32, NPATH
      call check_find(trim(PATHS(k)), .false., k)
      call check_find(trim(PATHS(k)), .true., k)
   enddo
   call check_list(1_int32)
   call check_list(2_int32)
   endsubroutine check_all

   subroutine check_find(path, must, kp)
   !< One path asked (`ui_item_find`), its answer checked; the value too when found.
   character(len=*), intent(in)  :: path  !< Path.
   logical,          intent(in)  :: must  !< No item is a failure.
   integer(int32),   intent(in)  :: kp    !< Its index in `PATHS`.
   integer(int32)                :: sb, fb, mb !< Status, found, state.
   real(c_float)                 :: rb(6)  !< Rectangle and point to click.
   character(len=:), allocatable :: pb, eb !< Full path, message.
   character(len=:), allocatable :: what   !< The query's label.

   nqueries = nqueries + 1_int32
   sb = ui_item_find(ctx, path, must, fb, rb, mb, pb, eb)
   what = fl() // 'find(' // path // ', must ' // merge('T', 'F', must) // ')'
   call expect(what, 'status ' // itoa(sb) // ' found ' // itoa(fb) // ' state ' // itoa(mb) // ' path "' // pb // &
               '" err "' // eb // '"')
   if (fb == 1_int32) call expect(what // ' rect', rb) ! (else not set)
   if (must) return
   outcome(merge(1_int32, merge(2_int32, 3_int32, fb == 2_int32), fb == 1_int32), kp) = &
      outcome(merge(1_int32, merge(2_int32, 3_int32, fb == 2_int32), fb == 1_int32), kp) + 1_int32
   select case (fb)
   case (1)
      nfound = nfound + 1_int32
      roles(min(8_int32, ishft(mb, -16))) = roles(min(8_int32, ishft(mb, -16))) + 1_int32
      call check_value(path)
   case (2)
      nseveral = nseveral + 1_int32
   case default
      nmissing = nmissing + 1_int32
   endselect
   endsubroutine check_find

   subroutine check_value(path)
   !< The value an item shows (`ui_item_value`), checked.
   character(len=*), intent(in)  :: path   !< Path.
   character(len=:), allocatable :: vb, eb !< Text, message.
   integer(int32)                :: sb     !< Status.
   logical                       :: qb     !< Equal.

   nvalues = nvalues + 1_int32
   sb = ui_item_value(ctx, path, 'x', qb, vb, eb)
   call expect(fl() // 'value(' // path // ')', 'status ' // itoa(sb) // ' equal ' // merge('T', 'F', qb) // ' "' // vb // &
               '" err "' // eb // '"')
   if (len(vb) > 0) nshown = nshown + 1_int32
   endsubroutine check_value

   subroutine check_list(what)
   !< A list (1: ID conflicts, 2: unnamed items) asked (`ui_items_list`), entry by entry, checked.
   integer(int32), intent(in)    :: what !< Which.
   character(len=:), allocatable :: pb   !< Path.
   integer(int32)                :: cb, k !< Count, counter.

   call ui_items_list(ctx, what, 0_int32, pb, cb)
   call expect(fl() // 'list ' // itoa(what) // ' count', cb)
   do k = 1_int32, cb
      call ui_items_list(ctx, what, k, pb, cb)
      nlist = nlist + 1_int32
      call expect(fl() // 'list ' // itoa(what) // ' entry ' // itoa(k), pb)
   enddo
   endsubroutine check_list
endmodule figure_test_ui_items_state

program figure_test_ui_items
!< figure_test_ui_items, the Fortran core's item table (figure_ui_items), recorded.
!<
!< szaghi/figure#15 G3 H8, P27 (K12): see figure_test_ui_items_state.
use figure_test_ui_items_state, only : run

implicit none

call run()
endprogram figure_test_ui_items
