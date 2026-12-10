!< figure_test_ui_items_state, figure_test_ui_items's UI, events and checks.
module figure_test_ui_items_state
!< figure_test_ui_items_state, figure_test_ui_items's UI, events and checks.
!<
!< szaghi/figure#15 G3 H8, the item table of implementation B (figure_ui_items over the core's test-engine hooks)
!< against figure_items.cpp's over Dear ImGui's (figure_c_native's `fig_items_record`, `fig_item_find`,
!< `fig_item_value`, `fig_items_list`, `fig_items_name`, `fig_items_tooltip`), in one program (figure_ui_pop_harness:
!< the same UI on both sides, the frames' draw lists to the bit, the pictures at 0 pixels over threshold 2).
!<
!< The UI: a main menu bar (`File`: `New`, `Quit`); a window `Items` with a text, buttons with the same visible label
!< (`Run`, `Run##two`), a check box, two radio buttons, a selectable, a tree node (`Leaf`, `$$3/Deep` inside), a
!< collapsing header, a slider, a drag, an integer input with its step buttons, a text field, a combo and its list, a
!< tab bar, a table with its headers, an ID conflict (`Dup` twice), unnamed buttons (one with a tooltip marked, one
!< named by `fig_items_name`), a child window of rows some of them clipped, a popup with items and a sub-menu; a window
!< `Other` with another `Run` and a disabled check box. The scripted mouse opens the tree, the header, the combo (a
!< pick closes it), the popup (a click outside closes it), the menu, the second tab, and toggles the check box.
!<
!< On chosen frames every path of a list (found, several, missing, malformed; relative, absolute, `##id`, `$$n`, `*`)
!< is asked of both tables, with and without `must`: the status, the found flag, the rectangle and the point to click
!< (bits), the state and role, the full path, the message; the value each item found shows and its `equal`; the ID
!< conflicts and the unnamed items listed. Every query must agree to the byte.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_f_pointer, c_float, c_funptr, c_int, c_loc, c_null_char, &
                                        c_null_funptr, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, output_unit, real32
use figure_c_native, only : fig_item_find, fig_item_value, fig_items_list, fig_items_name, fig_items_tooltip, &
                            fig_last_error, fig_set_last_error, FIG_OK
use figure_cimgui, only : im_vec2, igCheckbox, igRadioButton_Bool, igTreeNode_Str, igTreePop, &
                          igCollapsingHeader_TreeNodeFlags, igSliderFloat, igDragInt, igInputInt, igBeginCombo, &
                          igEndCombo, &
                          igBeginTabBar, igEndTabBar, igBeginTabItem, igEndTabItem, igBeginTable, igTableSetupColumn, &
                          igTableHeadersRow, igTableNextRow, igTableNextColumn, igEndTable, igBeginChild_Str, &
                          igEndChild, &
                          igPushID_Int, igPopID, igOpenPopup_Str, igBeginPopup, igEndPopup, igBeginMainMenuBar, &
                          igEndMainMenuBar, igBeginMenu, igEndMenu, igMenuItem_Bool, igBeginDisabled, igEndDisabled, &
                          igTextUnformatted, igButton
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
use figure_ui_pop_harness

implicit none
private
public :: run

interface
   function igInputText(label, buf, buf_size, flags, callback, user_data) result(res) bind(C, name='igInputText')
   !< ImGui::InputText, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< C `const char*`.
   type(c_ptr),            value      :: buf       !< C `char*`.
   integer(c_size_t),      value      :: buf_size  !< C `size_t`.
   integer(c_int),         value      :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value      :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value      :: user_data !< C `void*`.
   logical(c_bool)                    :: res       !< C `bool`.
   endfunction igInputText
endinterface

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

logical(c_bool), target  :: wrap_g = .false.   !< Dear ImGui's check box.
logical                  :: wrap_b = .false.   !< B's.
logical(c_bool), target  :: dwrap_g = .true.   !< Dear ImGui's disabled check box.
logical                  :: dwrap_b = .true.   !< B's.
real(c_float), target    :: gain_g = 0.25_c_float !< Dear ImGui's slider.
real(real32)             :: gain_b = 0.25_real32  !< B's.
integer(c_int), target   :: count_g = 7_c_int  !< Dear ImGui's drag.
integer(int32)           :: count_b = 7_int32  !< B's.
integer(c_int), target   :: steps_g = 3_c_int  !< Dear ImGui's integer input.
integer(int32)           :: steps_b = 3_int32  !< B's.
character(kind=c_char), target :: name_g(32)   !< Dear ImGui's text.
character(len=32)        :: name_b             !< B's.
integer(int32)           :: mode = 0_int32     !< The combo's choice.
integer(int32)           :: nqueries = 0_int32       !< Queries compared.
integer(int32)           :: nfound = 0_int32   !< Items found (both agreeing).
integer(int32)           :: nseveral = 0_int32 !< Paths naming several items.
integer(int32)           :: nmissing = 0_int32 !< Paths naming none.
integer(int32)           :: nvalues = 0_int32  !< Values compared.
integer(int32)           :: nshown = 0_int32   !< Values not empty.
integer(int32)           :: nlist = 0_int32    !< List entries compared.
integer(int32)           :: nbad = 0_int32     !< Queries differing.
integer(int32)           :: nchecked = 0_int32 !< Frames checked.
integer(int32)           :: roles(0:8) = 0_int32 !< Roles found.
integer(int32)           :: outcome(3, NPATH) = 0_int32 !< Each path's outcomes: found, several, none.

contains
   subroutine run()
   !< The test.
   logical        :: ok !< Passed.
   integer(int32) :: k  !< Counter.

   name_g = c_null_char
   do k = 1_int32, 5_int32
      name_g(k) = 'hello'(k:k)
   enddo
   name_b = 'hello' // c_null_char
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
   write(output_unit, '(A,I0)') 'figure_test_ui_items: queries differing ', nbad
   ok = h_summary_line(NF) .and. nbad == 0_int32 .and. nchecked == NCHECK .and. nfound > 300_int32 .and. &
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
   !< After B's frame `f`: its items become the last frame's (Dear ImGui's at the native layer's frame begin).
   integer(int32), intent(in) :: f !< Frame.

   if (f > 0_int32) call ui_items_frame_begin(ctx, bframe, owners)
   endsubroutine rendered

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides; the queries on the frames checked.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.

   if (any(CHECK_FRAMES == f)) call check_all()
   call main_menu_bar()
   call h_both_window('Items', 10.0_c_float, 30.0_c_float, 380.0_c_float, 560.0_c_float, vg, vb)
   if (vb) call items_window()
   call h_both_end()
   call h_both_window('Other', 400.0_c_float, 30.0_c_float, 300.0_c_float, 160.0_c_float, vg, vb)
   if (vb) then
      if (h_both_button('Run')) continue
      call igBeginDisabled(.true._c_bool)
      call ui_begin_disabled(ctx, .true.)
      call check('Wrap##o', dwrap_g, dwrap_b)
      call igEndDisabled()
      call ui_end_disabled(ctx)
   endif
   call h_both_end()
   endsubroutine script

   subroutine main_menu_bar()
   !< The main menu bar: `File` (`New`, `Quit`).
   logical :: og, ob !< Results.

   og = logical(igBeginMainMenuBar())
   ob = ui_begin_main_menu_bar(ctx)
   call agree('BeginMainMenuBar', og, ob)
   if (.not. ob) return
   og = logical(igBeginMenu('File' // c_null_char, .true._c_bool))
   ob = ui_begin_menu(ctx, 'File')
   call agree('BeginMenu(File)', og, ob)
   call h_status('File')
   if (ob) then
      call item('New')
      call item('Quit')
      call igEndMenu()
      call ui_end_menu(ctx)
   endif
   call igEndMainMenuBar()
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_menu_bar

   subroutine items_window()
   !< The window `Items`.
   logical         :: og, ob !< Results.
   logical(c_bool) :: r      !< A result.
   integer(int32)  :: k      !< Counter.

   call h_both_text('Controls')
   if (h_both_button('Run')) continue
   call h_both_same_line()
   if (h_both_button('Run##two')) continue
   call check('Wrap', wrap_g, wrap_b)
   og = logical(igRadioButton_Bool('Red' // c_null_char, .true._c_bool))
   ob = ui_radio_button(ctx, 'Red', .true.)
   call h_pressed('Red', og, ob)
   call h_both_same_line()
   og = logical(igRadioButton_Bool('Blue' // c_null_char, .false._c_bool))
   ob = ui_radio_button(ctx, 'Blue', .false.)
   call h_pressed('Blue', og, ob)
   if (h_both_sel('Pick')) continue
   ! a popup with items and a sub-menu
   if (h_both_button('Open')) then
      r = igOpenPopup_Str('pop' // c_null_char, 0_c_int)
      call ui_open_popup(ctx, 'pop')
   endif
   og = logical(igBeginPopup('pop' // c_null_char, 0_c_int))
   ob = ui_begin_popup(ctx, 'pop')
   call agree('BeginPopup(pop)', og, ob)
   if (ob) then
      if (h_both_sel('Copy')) continue
      if (h_both_sel('Paste')) continue
      og = logical(igBeginMenu('More' // c_null_char, .true._c_bool))
      ob = ui_begin_menu(ctx, 'More')
      call agree('BeginMenu(More)', og, ob)
      call h_status('More')
      if (ob) then
         call item('Deep item')
         call igEndMenu()
         call ui_end_menu(ctx)
      endif
      call igEndPopup()
      call ui_end_popup(ctx)
   endif
   ! a tree node: a leaf and an item under a PushID(3)
   og = logical(igTreeNode_Str('Tree' // c_null_char))
   ob = ui_tree_node(ctx, 'Tree')
   call agree('TreeNode(Tree)', og, ob)
   call h_status('Tree')
   if (ob) then
      if (h_both_button('Leaf')) continue
      call igPushID_Int(3_c_int)
      call ui_push_id_int(ctx, 3_int32)
      if (h_both_button('Deep')) continue
      call igPopID()
      call ui_pop_id(ctx)
      call igTreePop()
      call ui_tree_pop(ctx)
   endif
   og = logical(igCollapsingHeader_TreeNodeFlags('Header' // c_null_char, 0_c_int))
   ob = ui_collapsing_header(ctx, 'Header')
   call agree('CollapsingHeader', og, ob)
   call h_status('Header')
   if (ob) then
      call h_both_text('Inside the header')
      if (h_both_sel('Inner')) continue
   endif
   ! values
   og = logical(igSliderFloat('Gain' // c_null_char, c_loc(gain_g), 0.0_c_float, 1.0_c_float, '%.3f' // c_null_char, &
                              0_c_int))
   ob = ui_slider_float(ctx, 'Gain', gain_b, 0.0_real32, 1.0_real32)
   call h_pressed('Gain', og, ob)
   call h_status('Gain')
   og = logical(igDragInt('Count' // c_null_char, c_loc(count_g), 1.0_c_float, 0_c_int, 100_c_int, &
                          '%d' // c_null_char, 0_c_int))
   ob = ui_drag_int(ctx, 'Count', count_b, 1.0_c_float, 0_int32, 100_int32)
   call h_pressed('Count', og, ob)
   og = logical(igInputInt('Steps' // c_null_char, c_loc(steps_g), 1_c_int, 100_c_int, 0_c_int))
   ob = ui_input_int(ctx, 'Steps', steps_b)
   call h_pressed('Steps', og, ob)
   call h_status('Steps')
   og = logical(igInputText('Name' // c_null_char, c_loc(name_g), size(name_g, kind=c_size_t), 0_c_int, c_null_funptr, &
                            c_null_ptr))
   ob = ui_input_text(ctx, 'Name', name_b)
   call h_pressed('Name', og, ob)
   ! a combo
   og = logical(igBeginCombo('Mode' // c_null_char, merge('Fast', 'Slow', mode == 0_int32) // c_null_char, 0_c_int))
   ob = ui_begin_combo(ctx, 'Mode', merge('Fast', 'Slow', mode == 0_int32))
   call agree('BeginCombo(Mode)', og, ob)
   call h_status('Mode')
   if (ob) then
      if (h_both_sel('Fast', mode == 0_int32)) mode = 0_int32
      if (h_both_sel('Slow', mode == 1_int32)) mode = 1_int32
      call igEndCombo()
      call ui_end_combo(ctx)
   endif
   ! a tab bar
   og = logical(igBeginTabBar('tabs' // c_null_char, 0_c_int))
   ob = ui_begin_tab_bar(ctx, 'tabs')
   call agree('BeginTabBar', og, ob)
   if (ob) then
      og = logical(igBeginTabItem('One' // c_null_char, c_null_ptr, 0_c_int))
      ob = ui_begin_tab_item(ctx, 'One')
      call agree('BeginTabItem(One)', og, ob)
      call h_status('One')
      if (ob) then
         if (h_both_button('In one')) continue
         call igEndTabItem()
         call ui_end_tab_item(ctx)
      endif
      og = logical(igBeginTabItem('Two' // c_null_char, c_null_ptr, 0_c_int))
      ob = ui_begin_tab_item(ctx, 'Two')
      call agree('BeginTabItem(Two)', og, ob)
      call h_status('Two')
      if (ob) then
         call h_both_text('In two')
         call igEndTabItem()
         call ui_end_tab_item(ctx)
      endif
      call igEndTabBar()
      call ui_end_tab_bar(ctx)
   endif
   ! a table
   og = logical(igBeginTable('grid' // c_null_char, 2_c_int, 0_c_int, im_vec2(0.0_c_float, 0.0_c_float), 0.0_c_float))
   ob = ui_begin_table(ctx, 'grid', 2_int32)
   call agree('BeginTable', og, ob)
   if (ob) then
      call igTableSetupColumn('Col A' // c_null_char, 0_c_int, 0.0_c_float, 0_c_int)
      call ui_table_setup_column(ctx, 'Col A')
      call igTableSetupColumn('Col B' // c_null_char, 0_c_int, 0.0_c_float, 0_c_int)
      call ui_table_setup_column(ctx, 'Col B')
      call igTableHeadersRow()
      call ui_table_headers_row(ctx)
      call igTableNextRow(0_c_int, 0.0_c_float)
      call ui_table_next_row(ctx)
      call next_column()
      call h_both_text('a1')
      call next_column()
      if (h_both_sel('b1')) continue
      call igTableNextRow(0_c_int, 0.0_c_float)
      call ui_table_next_row(ctx)
      call next_column()
      call h_both_text('a2')
      call next_column()
      if (h_both_button('b2')) continue
      call igEndTable()
      call ui_end_table(ctx)
   endif
   ! an ID conflict, unnamed items, a named one
   if (h_both_button('Dup')) continue
   call h_both_same_line()
   if (h_both_button('Dup')) continue
   if (h_both_button('##blank')) continue
   call h_both_same_line()
   if (h_both_button('##tipped')) continue
   call fig_items_tooltip()
   call ui_items_tooltip_last(ctx)
   call h_both_same_line()
   if (h_both_button('##named')) continue
   call fig_items_name('Named##x', 8_c_int)
   call ui_items_name(ctx, 'Named##x')
   ! a child window of rows, some clipped
   og = logical(igBeginChild_Str('Kids' // c_null_char, im_vec2(0.0_c_float, 70.0_c_float), &
                                 int(ImGuiChildFlags_Borders, c_int), 0_c_int))
   ob = ui_begin_child(ctx, 'Kids', 0.0_c_float, 70.0_c_float, int(ImGuiChildFlags_Borders, int32), 0_int32)
   call agree('BeginChild', og, ob)
   if (ob) then
      do k = 1_int32, 12_int32
         if (h_both_sel('Row ' // itoa(k))) continue
      enddo
   endif
   call igEndChild()
   call ui_end_child(ctx)
   endsubroutine items_window

   subroutine next_column()
   !< `TableNextColumn` on both sides.
   logical :: og, ob !< Results.

   og = logical(igTableNextColumn())
   ob = ui_table_next_column(ctx)
   call agree('TableNextColumn', og, ob)
   endsubroutine next_column

   subroutine check(label, vg, vb)
   !< `Checkbox(label, v)` on both sides, the values compared.
   character(len=*),        intent(in)    :: label !< Label.
   logical(c_bool), target, intent(inout) :: vg    !< Dear ImGui's value.
   logical,                 intent(inout) :: vb    !< B's.
   logical                                :: og, ob !< Results.

   og = logical(igCheckbox(label // c_null_char, c_loc(vg)))
   ob = ui_checkbox(ctx, label, vb)
   call h_pressed(label, og, ob)
   call h_status(label)
   if (logical(vg) .neqv. vb) call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': the values differ')
   endsubroutine check

   subroutine item(label)
   !< `MenuItem(label)` on both sides.
   character(len=*), intent(in) :: label  !< Label.
   logical                      :: og, ob !< Results.

   og = logical(igMenuItem_Bool(label // c_null_char, c_null_ptr, .false._c_bool, .true._c_bool))
   ob = ui_menu_item(ctx, label)
   call h_pressed(label, og, ob)
   call h_status(label)
   endsubroutine item

   subroutine agree(what, og, ob)
   !< Two Begin results compared: the run stops when they differ (the next calls would not pair).
   character(len=*), intent(in) :: what   !< What.
   logical,          intent(in) :: og, ob !< Dear ImGui's, B's.

   if (og .eqv. ob) return
   call h_fail('frame ' // itoa(frame_now) // ' ' // what // ' differs (Dear ' // merge('T', 'F', og) // ')')
   error stop 'figure_test_ui_items: the UIs diverged'
   endsubroutine agree

   ! the queries

   subroutine check_all()
   !< Every path asked of both tables (with and without `must`), the values of the items found, the lists.
   integer(int32) :: k !< Counter.

   nchecked = nchecked + 1_int32
   do k = 1_int32, NPATH
      call compare_find(trim(PATHS(k)), .false., k)
      call compare_find(trim(PATHS(k)), .true., k)
   enddo
   call compare_list(1_int32)
   call compare_list(2_int32)
   endsubroutine check_all

   subroutine compare_find(path, must, kp)
   !< One path asked of both: `fig_item_find` and `ui_item_find`; the value too when found.
   character(len=*), intent(in)  :: path  !< Path.
   logical,          intent(in)  :: must  !< No item is a failure.
   integer(int32),   intent(in)  :: kp    !< Its index in `PATHS`.
   integer(c_int)                :: sa, fa, ma, na !< Dear ImGui's status, found, state, full path's length.
   real(c_float)                 :: ra(6)  !< ... rectangle.
   character(kind=c_char)        :: buf(1024) !< ... full path.
   character(len=:), allocatable :: pa, ea !< ... full path, message.
   integer(int32)                :: sb, fb, mb !< B's status, found, state.
   real(c_float)                 :: rb(6)  !< ... rectangle.
   character(len=:), allocatable :: pb, eb !< ... full path, message.
   logical                       :: same_ !< Agreeing.

   nqueries = nqueries + 1_int32
   call fig_set_last_error('' , 0_c_int)
   sa = fig_item_find(path, len(path, c_int), merge(1_c_int, 0_c_int, must), fa, ra, ma, buf, size(buf, kind=c_int), na)
   pa = from_c(buf, int(na, int32))
   ea = last_error()
   sb = ui_item_find(ctx, path, must, fb, rb, mb, pb, eb)
   same_ = sa == sb .and. fa == fb .and. ma == mb .and. pa == pb .and. len(pa) == len(pb) .and. ea == eb .and. &
           len(ea) == len(eb)
   if (same_ .and. fa == 1_c_int) same_ = all(transfer(ra, 0_int32, 6) == transfer(rb, 0_int32, 6)) ! (else not set)
   if (.not. same_) then
      call differ('find(' // path // ', must ' // merge('T', 'F', must) // ')', &
                  'status ' // itoa(int(sa, int32)) // ' found ' // itoa(int(fa, int32)) // ' state ' // &
                  itoa(int(ma, int32)) // ' rect ' // rtoa(ra) // ' path "' // pa // '" err "' // ea // '"', &
                  'status ' // itoa(sb) // ' found ' // itoa(fb) // ' state ' // itoa(mb) // ' rect ' // rtoa(rb) // &
                  ' path "' // pb // '" err "' // eb // '"')
      return
   endif
   if (must) return
   outcome(merge(1_int32, merge(2_int32, 3_int32, fb == 2_int32), fb == 1_int32), kp) = &
      outcome(merge(1_int32, merge(2_int32, 3_int32, fb == 2_int32), fb == 1_int32), kp) + 1_int32
   select case (fb)
   case (1)
      nfound = nfound + 1_int32
      roles(min(8_int32, ishft(mb, -16))) = roles(min(8_int32, ishft(mb, -16))) + 1_int32
      call compare_value(path)
   case (2)
      nseveral = nseveral + 1_int32
   case default
      nmissing = nmissing + 1_int32
   endselect
   endsubroutine compare_find

   subroutine compare_value(path)
   !< The value an item shows, asked of both.
   character(len=*), intent(in)  :: path !< Path.
   integer(c_int)                :: sa, qa, na !< Dear ImGui's status, equal, length.
   character(kind=c_char)        :: buf(1024) !< ... text.
   character(len=:), allocatable :: va, ea, vb, eb !< Texts, messages.
   integer(int32)                :: sb  !< B's status.
   logical                       :: qb  !< ... equal.

   nvalues = nvalues + 1_int32
   call fig_set_last_error('', 0_c_int)
   sa = fig_item_value(path, len(path, c_int), 'x', 1_c_int, qa, buf, size(buf, kind=c_int), na)
   va = from_c(buf, int(na, int32))
   ea = ''
   if (sa /= FIG_OK) ea = last_error()
   sb = ui_item_value(ctx, path, 'x', qb, vb, eb)
   if (sa /= sb .or. (qa /= 0_c_int) .neqv. qb .or. va /= vb .or. len(va) /= len(vb) .or. ea /= eb .or. &
       len(ea) /= len(eb)) then
      call differ('value(' // path // ')', 'status ' // itoa(int(sa, int32)) // ' "' // va // '" err "' // ea // '"', &
                  'status ' // itoa(sb) // ' "' // vb // '" err "' // eb // '"')
      return
   endif
   if (len(vb) > 0) nshown = nshown + 1_int32
   endsubroutine compare_value

   subroutine compare_list(what)
   !< A list (1: ID conflicts, 2: unnamed items) asked of both, entry by entry.
   integer(int32), intent(in)    :: what !< Which.
   integer(c_int)                :: sa, na, ca !< Dear ImGui's status, length, count.
   character(kind=c_char)        :: buf(1024) !< ... path.
   character(len=:), allocatable :: pa, pb !< Paths.
   integer(int32)                :: cb, k !< B's count, counter.

   sa = fig_items_list(int(what, c_int), 0_c_int, buf, size(buf, kind=c_int), na, ca)
   call ui_items_list(ctx, what, 0_int32, pb, cb)
   if (sa /= FIG_OK .or. ca /= cb) then
      call differ('list ' // itoa(what), 'count ' // itoa(int(ca, int32)), 'count ' // itoa(cb))
      return
   endif
   do k = 1_int32, cb
      sa = fig_items_list(int(what, c_int), int(k, c_int), buf, size(buf, kind=c_int), na, ca)
      pa = from_c(buf, int(na, int32))
      call ui_items_list(ctx, what, k, pb, cb)
      nlist = nlist + 1_int32
      if (pa /= pb .or. len(pa) /= len(pb)) call differ('list ' // itoa(what) // ' entry ' // itoa(k), pa, pb)
   enddo
   endsubroutine compare_list

   subroutine differ(what, a, b)
   !< A query differing: counted, the first ones printed.
   character(len=*), intent(in) :: what !< Query.
   character(len=*), intent(in) :: a    !< Dear ImGui's table's answer.
   character(len=*), intent(in) :: b    !< B's.

   nbad = nbad + 1_int32
   if (nbad <= 40_int32) then
      write(output_unit, '(A,I0,3A)') 'figure_test_ui_items: frame ', frame_now, ' ', what, ' differs'
      write(output_unit, '(2A)') '   Dear ImGui: ', a
      write(output_unit, '(2A)') '   B:          ', b
   endif
   endsubroutine differ

   function from_c(buf, n) result(s)
   !< The first `n` bytes of a C buffer.
   character(kind=c_char), intent(in) :: buf(:) !< Buffer.
   integer(int32),         intent(in) :: n      !< Bytes.
   character(len=:), allocatable      :: s      !< Text.
   integer(int32)                     :: k      !< Counter.

   allocate(character(len=max(0_int32, min(n, size(buf, kind=int32)))) :: s)
   do k = 1_int32, len(s, kind=int32)
      s(k:k) = buf(k)
   enddo
   endfunction from_c

   function last_error() result(s)
   !< `fig_last_error`'s message.
   character(len=:), allocatable  :: s   !< Message.
   integer(c_int)                 :: n   !< Length.
   type(c_ptr)                    :: p   !< Its bytes.
   character(kind=c_char), pointer :: b(:) !< ...

   p = fig_last_error(n)
   if (n <= 0_c_int) then
      s = ''
      return
   endif
   call c_f_pointer(p, b, [n])
   s = from_c(b, int(n, int32))
   endfunction last_error

   function rtoa(r) result(s)
   !< A rectangle and a point as text.
   real(c_float), intent(in)     :: r(6) !< Values.
   character(len=:), allocatable :: s    !< Text.
   character(len=120)            :: b    !< Work.

   write(b, '(6(1X,G0))') r
   s = trim(b)
   endfunction rtoa
endmodule figure_test_ui_items_state

program figure_test_ui_items
!< figure_test_ui_items, the Fortran core's item table (figure_ui_items) against figure_items.cpp's over Dear ImGui.
!<
!< szaghi/figure#15 G3 H8: see figure_test_ui_items_state.
use figure_test_ui_items_state, only : run

implicit none

call run()
endprogram figure_test_ui_items
