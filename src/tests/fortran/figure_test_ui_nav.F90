!< figure_test_ui_nav_state, figure_test_ui_nav's UI, key sequences and checks.
module figure_test_ui_nav_state
!< figure_test_ui_nav_state, figure_test_ui_nav's UI, key sequences and checks.
!<
!< szaghi/figure#15 P23, Implementation B's keyboard navigation against Dear ImGui's (figure_ui_pop_harness: the same
!< UI on both sides, `ImGuiConfigFlags_NavEnableKeyboard` on both, the frames' draw lists to the bit, the pictures at 0
!< pixels over threshold 2). The UI: a window `Nav` (a grid of buttons, a check box, radio buttons, selectables, a tree
!< node with leaves, a slider and a drag, a text field, a bordered child window with buttons); a window `Scroll` (thirty
!< selectables in a scrolling region); a window `Other` (buttons, one taking the focus by `SetKeyboardFocusHere`).
!<
!< The scripted keys: a click focuses `Nav`, Tab from nothing lands on the first item, Tab and Shift+Tab walk the items,
!< the arrows move across the grid (the scoring, the preferred position kept across rows), Space and Enter activate a
!< check box, a radio button, a selectable (held while the key is), Right and Left open and close the tree node, Space
!< activates the slider and the drag and the arrows tweak them (Ctrl ten times slower), Escape cancels,
!< Tab activates the text field, Enter enters the child window and Escape leaves it, Ctrl+Tab held shows the window list
!< (after 0.15 s) and the dim, arrows move the target, releasing Ctrl focuses it, PageDown, PageUp, Home and End walk the
!< scrolling list (scrolled into view), the arrows at its ends, `SetKeyboardFocusHere` and `SetItemDefaultFocus`.
!<
!< Compared on each frame, right after `NewFrame` and after the UI: the focused ID (`NavId`, `GetFocusID`), the focused
!< window, the layer, the cursor's visibility, the item highlighted under it, the activation IDs, the item just moved to,
!< the active ID, Ctrl+Tab's target, its highlight's alpha, the dim's ratio, `io.NavActive`, `io.NavVisible` (Dear
!< ImGui's read from its context at the offsets of 1.93's `ImGuiContext`, checked against its getters); every widget's
!< result and value, the item queries and rect after each, the windows' positions, sizes and scroll.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_float, c_funptr, c_int, c_loc, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_cimgui, only : im_vec2, igBeginChild_Str, igEndChild, igCheckbox, igRadioButton_Bool, igTreeNode_Str,     &
                          igTreePop, igSliderFloat, igDragFloat, igSetKeyboardFocusHere, igSetItemDefaultFocus
use figure_cimgui_enums, only : ImGuiChildFlags_Borders, ImGuiKey_Tab, ImGuiKey_Space, ImGuiKey_Enter, ImGuiKey_Escape, &
                                ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_UpArrow, ImGuiKey_DownArrow,       &
                                ImGuiKey_PageUp, ImGuiKey_PageDown, ImGuiKey_Home, ImGuiKey_End, ImGuiKey_LeftCtrl,  &
                                ImGuiKey_LeftShift, ImGuiMod_Ctrl, ImGuiMod_Shift
use figure_ui_context, only : ui_set_keyboard_focus_here
use figure_ui_nav_harness
use figure_ui_popup, only : ui_set_item_default_focus
use figure_ui_widgets_basic, only : ui_checkbox, ui_radio_button, ui_tree_node, ui_tree_pop
use figure_ui_widgets_text, only : ui_input_text
use figure_ui_widgets_value, only : ui_slider_float, ui_drag_float
use figure_ui_window, only : ui_begin_child, ui_end_child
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

integer(int32), parameter :: NF = 330_int32        !< Frames.
integer(int32), parameter :: NSEL = 30_int32       !< Selectables of `Scroll`.

logical(c_bool), target  :: chk_g = .false.    !< Dear ImGui's check box.
logical                  :: chk_b = .false.    !< B's.
integer(int32)           :: radio = 0_int32    !< The radio buttons' value (both agreeing).
real(c_float), target    :: sl_g = 0.5_c_float !< Dear ImGui's slider.
real(c_float)            :: sl_b = 0.5_c_float !< B's.
real(c_float), target    :: dr_g = 10.0_c_float !< Dear ImGui's drag.
real(c_float)            :: dr_b = 10.0_c_float !< B's.
character(kind=c_char), target :: txt_g(32)    !< Dear ImGui's text.
character(len=31)        :: txt_b = 'abc' // achar(0) !< B's (its text up to the first NUL).
logical                  :: sel_state(2) = .false. !< The selectables' states (both agreeing).
contains
   subroutine run()
   !< The test.
   logical            :: ok !< Passed.

   txt_g = c_null_char
   txt_g(1:3) = ['a', 'b', 'c']
   call script_keys()
   call h_run('figure_test_ui_nav', NF, inject, script)
   write(output_unit, '(2A)') 'figure_test_ui_nav: focused items in order:', trim(n_path())
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_nav: navigation states compared ', nnav_cmp, &
      ', frames with the cursor ', ncursor, ', with an activation ', nactivate, ', with a Ctrl+Tab target ', nwindowing, &
      ', focus changes ', nfocus_changes
   write(output_unit, '(A,L1,A,I0,A,2F10.4,2A)') 'figure_test_ui_nav: check box ', chk_b, ', radio ', radio, &
      ', slider and drag', sl_b, dr_b, ', text ', txt_b(1:index(txt_b, achar(0)) - 1)
   ok = h_summary_line(NF) .and. nnav_cmp >= 2_int32 * (NF - 2_int32) .and. ncursor > 100_int32 .and. &
        nactivate >= 8_int32 .and. nwindowing >= 20_int32 .and. nfocus_changes >= 30_int32
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine script_keys()
   !< The key sequences (see the module's documentation).
   integer(int32) :: f !< Frame.

   ! Tab from nothing, Tab, Shift+Tab, the arrows across the grid
   call n_tap(8_int32, ImGuiKey_Tab)
   call n_tap(12_int32, ImGuiKey_Tab)
   call n_tap(16_int32, ImGuiKey_Tab)
   call n_mod_tap(20_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_Tab)
   call n_tap(26_int32, ImGuiKey_DownArrow)
   call n_tap(30_int32, ImGuiKey_RightArrow)
   call n_tap(34_int32, ImGuiKey_RightArrow)
   call n_tap(38_int32, ImGuiKey_UpArrow)
   call n_tap(42_int32, ImGuiKey_LeftArrow)
   call n_tap(46_int32, ImGuiKey_DownArrow)
   call n_tap(50_int32, ImGuiKey_DownArrow)
   ! the check box (Space), the radio buttons (Enter), the selectables (Space held 3 frames)
   call n_tap(54_int32, ImGuiKey_Space)
   call n_tap(58_int32, ImGuiKey_DownArrow)
   call n_tap(62_int32, ImGuiKey_RightArrow)
   call n_tap(66_int32, ImGuiKey_Enter)
   call n_tap(70_int32, ImGuiKey_DownArrow)
   call n_ev(74_int32, ImGuiKey_Space, .true.)
   call n_ev(77_int32, ImGuiKey_Space, .false.)
   call n_tap(80_int32, ImGuiKey_DownArrow)
   call n_tap(84_int32, ImGuiKey_Enter)
   ! the tree node: Right opens, Down into the leaves, Up back, Left closes
   call n_tap(88_int32, ImGuiKey_DownArrow)
   call n_tap(92_int32, ImGuiKey_RightArrow)
   call n_tap(96_int32, ImGuiKey_DownArrow)
   call n_tap(100_int32, ImGuiKey_DownArrow)
   call n_tap(104_int32, ImGuiKey_UpArrow)
   call n_tap(108_int32, ImGuiKey_UpArrow)
   call n_tap(112_int32, ImGuiKey_LeftArrow)
   ! the slider and the drag: Space activates, the arrows tweak (Ctrl slower), Space ends, Escape cancels
   call n_tap(116_int32, ImGuiKey_DownArrow)
   call n_tap(120_int32, ImGuiKey_Space)
   call n_tap(124_int32, ImGuiKey_RightArrow)
   call n_tap(127_int32, ImGuiKey_RightArrow)
   call n_mod_tap(130_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_LeftArrow)
   call n_tap(136_int32, ImGuiKey_Space)
   call n_tap(140_int32, ImGuiKey_DownArrow)
   call n_tap(144_int32, ImGuiKey_Space)
   call n_ev(148_int32, ImGuiKey_RightArrow, .true.) ! held: the repeat
   call n_ev(172_int32, ImGuiKey_RightArrow, .false.)
   call n_tap(176_int32, ImGuiKey_Escape)
   ! Tab into the text field (activated), Escape, Down to the child, Enter into it, Down, Escape out
   call n_tap(180_int32, ImGuiKey_Tab)
   call n_tap(184_int32, ImGuiKey_Escape)
   call n_tap(188_int32, ImGuiKey_DownArrow)
   call n_tap(192_int32, ImGuiKey_Enter)
   call n_tap(196_int32, ImGuiKey_DownArrow)
   call n_tap(200_int32, ImGuiKey_RightArrow)
   call n_tap(204_int32, ImGuiKey_Escape)
   ! Ctrl+Tab held: the list and the dim, Tab again, an arrow moving the target, Ctrl released
   call n_ev(208_int32, ImGuiKey_LeftCtrl, .true.)
   call n_ev(208_int32, ImGuiMod_Ctrl, .true.)
   call n_tap(209_int32, ImGuiKey_Tab)
   call n_tap(222_int32, ImGuiKey_Tab)
   call n_tap(230_int32, ImGuiKey_DownArrow)
   call n_ev(236_int32, ImGuiKey_LeftCtrl, .false.)
   call n_ev(236_int32, ImGuiMod_Ctrl, .false.)
   ! the scrolling list: Down, PageDown, PageDown, End, Up, Home, PageUp
   call n_tap(244_int32, ImGuiKey_DownArrow)
   call n_tap(248_int32, ImGuiKey_PageDown)
   call n_tap(254_int32, ImGuiKey_PageDown)
   call n_tap(260_int32, ImGuiKey_End)
   call n_tap(266_int32, ImGuiKey_UpArrow)
   call n_tap(272_int32, ImGuiKey_Home)
   call n_tap(278_int32, ImGuiKey_PageUp)
   call n_tap(284_int32, ImGuiKey_UpArrow)
   ! Ctrl+Tab to the next window quickly (no list), then the focus asked by the API (frame 300)
   f = 290_int32
   call n_mod_tap(f, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_Tab)
   call n_tap(304_int32, ImGuiKey_Space)
   call n_tap(310_int32, ImGuiKey_DownArrow)
   call n_tap(314_int32, ImGuiKey_Escape)
   call n_tap(318_int32, ImGuiKey_DownArrow)
   endsubroutine script_keys

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   if (f == 4_int32) call h_aim('Grid', fx=2.0_c_float) ! the window's void, right of the text: Nav focused
   if (f == 4_int32) call h_btn(0_int32, .true.)
   if (f == 5_int32) call h_btn(0_int32, .false.)
   if (f == 6_int32) call h_pos(780.0_c_float, 590.0_c_float) ! the mouse away
   call n_inject_keys(f)
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.
   logical                    :: pg, pb !< Widgets' results.
   integer(int32)             :: k      !< Counter.

   call n_cmp('NewFrame')
   ! Nav
   call h_both_window('Nav', 20.0_c_float, 20.0_c_float, 300.0_c_float, 470.0_c_float, vg, vb)
   if (vb) then
      call h_window_cmp('Nav')
      call h_both_text('Grid')
      call grid_button('A')
      call h_both_same_line()
      call grid_button('B')
      call h_both_same_line()
      call grid_button('C')
      call grid_button('Dee')
      call h_both_same_line()
      call grid_button('E')
      call h_both_same_line()
      call grid_button('Effff')
      pg = logical(igCheckbox('Check' // c_null_char, c_loc(chk_g)))
      pb = ui_checkbox(ctx, 'Check', chk_b)
      call widget_done('Check', pg, pb)
      call h_check_l('Check value', logical(chk_g), chk_b)
      pg = logical(igRadioButton_Bool('R1' // c_null_char, logical(radio == 1_int32, c_bool)))
      pb = ui_radio_button(ctx, 'R1', radio == 1_int32)
      call widget_done('R1', pg, pb)
      if (pg .and. pb) radio = 1_int32
      call h_both_same_line()
      pg = logical(igRadioButton_Bool('R2' // c_null_char, logical(radio == 2_int32, c_bool)))
      pb = ui_radio_button(ctx, 'R2', radio == 2_int32)
      call widget_done('R2', pg, pb)
      if (pg .and. pb) radio = 2_int32
      do k = 1_int32, 2_int32
         if (h_both_sel('Sel ' // achar(48 + k), sel_state(k))) sel_state(k) = .not. sel_state(k)
         call n_note('Sel ' // achar(48 + k))
      enddo
      pg = logical(igTreeNode_Str('Tree' // c_null_char))
      pb = ui_tree_node(ctx, 'Tree')
      call widget_done('Tree', pg, pb)
      if (pg .and. pb) then
         call grid_button('Leaf 1')
         call grid_button('Leaf 2')
         call igTreePop()
         call ui_tree_pop(ctx)
      endif
      pg = logical(igSliderFloat('Slider' // c_null_char, c_loc(sl_g), 0.0_c_float, 1.0_c_float, '%.3f' // c_null_char, &
                                 0_c_int))
      pb = ui_slider_float(ctx, 'Slider', sl_b, 0.0_c_float, 1.0_c_float, '%.3f')
      call widget_done('Slider', pg, pb)
      call h_check_f('Slider value', sl_g, sl_b)
      pg = logical(igDragFloat('Drag' // c_null_char, c_loc(dr_g), 0.5_c_float, 0.0_c_float, 100.0_c_float, &
                               '%.2f' // c_null_char, 0_c_int))
      pb = ui_drag_float(ctx, 'Drag', dr_b, 0.5_c_float, 0.0_c_float, 100.0_c_float, '%.2f')
      call widget_done('Drag', pg, pb)
      call h_check_f('Drag value', dr_g, dr_b)
      pg = logical(igInputText('Text' // c_null_char, c_loc(txt_g), int(size(txt_g), c_size_t), 0_c_int, c_null_funptr, &
                               c_null_ptr))
      pb = ui_input_text(ctx, 'Text', txt_b)
      call widget_done('Text', pg, pb)
      vg = logical(igBeginChild_Str('Child' // c_null_char, im_vec2(0.0_c_float, 80.0_c_float), &
                                    int(ImGuiChildFlags_Borders, c_int), 0_c_int))
      vb = ui_begin_child(ctx, 'Child', 0.0_c_float, 80.0_c_float, ImGuiChildFlags_Borders)
      call h_check_l('Child Begin', vg, vb)
      call grid_button('C1')
      call h_both_same_line()
      call grid_button('C2')
      call grid_button('C3')
      call n_cmp('in Child')
      call igEndChild()
      call ui_end_child(ctx)
      call h_status('Child')
      call n_note('Child')
   endif
   call h_both_end()
   ! Scroll
   call h_both_window('Scroll', 340.0_c_float, 20.0_c_float, 200.0_c_float, 170.0_c_float, vg, vb)
   if (vb) then
      call h_window_cmp('Scroll')
      do k = 1_int32, NSEL
         if (h_both_sel('Item ' // achar(48 + k / 10) // achar(48 + mod(k, 10)))) continue
         call n_note('Item ' // achar(48 + k / 10) // achar(48 + mod(k, 10)))
      enddo
   endif
   call h_both_end()
   ! Other: the API's focus (SetKeyboardFocusHere on frame 300, SetItemDefaultFocus while appearing)
   call h_both_window('Other', 340.0_c_float, 230.0_c_float, 200.0_c_float, 140.0_c_float, vg, vb)
   if (vb) then
      call h_window_cmp('Other')
      call grid_button('O1')
      if (f == 3_int32) then
         call igSetItemDefaultFocus()
         call ui_set_item_default_focus(ctx)
      endif
      if (f == 300_int32) then
         call igSetKeyboardFocusHere(1_c_int)
         call ui_set_keyboard_focus_here(ctx, 1_int32)
      endif
      call grid_button('O2')
      call grid_button('O3')
   endif
   call h_both_end()
   call n_cmp('UI')
   endsubroutine script

   subroutine grid_button(label)
   !< A button, compared, its label noted.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: r     !< Pressed.

   r = h_both_button(label)
   call n_note(label)
   endsubroutine grid_button

   subroutine widget_done(label, pg, pb)
   !< A widget's result and queries compared, its label noted.
   character(len=*), intent(in) :: label  !< Label.
   logical,          intent(in) :: pg, pb !< Results.

   call h_pressed(label, pg, pb)
   call h_status(label)
   call n_note(label)
   endsubroutine widget_done

endmodule figure_test_ui_nav_state

program figure_test_ui_nav
!< figure_test_ui_nav, the Fortran core's keyboard navigation against Dear ImGui's: Tab, arrows, activation, Ctrl+Tab.
!<
!< szaghi/figure#15 P23: see figure_test_ui_nav_state.
use figure_test_ui_nav_state, only : run

implicit none

call run()
endprogram figure_test_ui_nav
