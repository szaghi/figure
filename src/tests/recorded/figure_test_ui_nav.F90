!< figure_test_ui_nav_state, figure_test_ui_nav's UI, key sequences and checks.
module figure_test_ui_nav_state
!< figure_test_ui_nav_state, figure_test_ui_nav's UI, key sequences and checks.
!<
!< szaghi/figure#15 P23, P27 (K12): implementation B's keyboard navigation, checked against the values recorded from B
!< where it equalled Dear ImGui's (figure_ui_pop_harness, figure_ui_nav_harness, figure_test_expect: the frames' draw
!< lists to the bit, the last picture at 0 pixels over threshold 2). The UI: a window `Nav` (a grid of buttons, a check
!< box, radio buttons, selectables, a tree node with leaves, a slider and a drag, a text field, a bordered child window
!< with buttons); a window `Scroll` (thirty selectables in a scrolling region); a window `Other` (buttons, one taking
!< the focus by `SetKeyboardFocusHere`).
!<
!< The scripted keys: a click focuses `Nav`, Tab from nothing lands on the first item, Tab and Shift+Tab walk the items,
!< the arrows move across the grid (the scoring, the preferred position kept across rows), Space and Enter activate a
!< check box, a radio button, a selectable (held while the key is), Right and Left open and close the tree node, Space
!< activates the slider and the drag and the arrows tweak them (Ctrl ten times slower), Escape cancels,
!< Tab activates the text field, Enter enters the child window and Escape leaves it, Ctrl+Tab held shows the window list
!< (after 0.15 s) and the dim, arrows move the target, releasing Ctrl focuses it, PageDown, PageUp, Home and End walk the
!< scrolling list (scrolled into view), the arrows at its ends, `SetKeyboardFocusHere` and `SetItemDefaultFocus`.
!<
!< Checked on each frame, right after `NewFrame` and after the UI: the focused ID (`NavId`), the focused window, the layer,
!< the cursor's visibility, the item highlighted under it, the activation IDs, the item just moved to, the active ID,
!< Ctrl+Tab's target, its highlight's alpha, the dim's ratio, `io.NavActive`, `io.NavVisible`; every widget's result and
!< value, the item queries and rect after each, the windows' positions, sizes and scroll.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, output_unit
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

integer(int32), parameter :: NF = 330_int32        !< Frames.
integer(int32), parameter :: NSEL = 30_int32       !< Selectables of `Scroll`.

logical                  :: chk_b = .false.    !< The check box.
integer(int32)           :: radio = 0_int32    !< The radio buttons' value.
real(c_float)            :: sl_b = 0.5_c_float !< The slider.
real(c_float)            :: dr_b = 10.0_c_float !< The drag.
character(len=31)        :: txt_b = 'abc' // achar(0) !< The text (up to the first NUL).
logical                  :: sel_state(2) = .false. !< The selectables' states.
contains
   subroutine run()
   !< The test.
   logical            :: ok !< Passed.

   call script_keys()
   call h_run('figure_test_ui_nav', NF, inject, script)
   write(output_unit, '(2A)') 'figure_test_ui_nav: focused items in order:', trim(n_path())
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_nav: navigation states checked ', nnav_cmp, &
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
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   logical                    :: pb !< Widgets' result.
   integer(int32)             :: k      !< Counter.

   call n_cmp('NewFrame')
   ! Nav
   call h_window('Nav', 20.0_c_float, 20.0_c_float, 300.0_c_float, 470.0_c_float, vb)
   if (vb) then
      call h_window_cmp('Nav')
      call h_text('Grid')
      call grid_button('A')
      call h_same_line()
      call grid_button('B')
      call h_same_line()
      call grid_button('C')
      call grid_button('Dee')
      call h_same_line()
      call grid_button('E')
      call h_same_line()
      call grid_button('Effff')
      pb = ui_checkbox(ctx, 'Check', chk_b)
      call widget_done('Check', pb)
      call h_check_l('Check value', chk_b)
      pb = ui_radio_button(ctx, 'R1', radio == 1_int32)
      call widget_done('R1', pb)
      if (pb) radio = 1_int32
      call h_same_line()
      pb = ui_radio_button(ctx, 'R2', radio == 2_int32)
      call widget_done('R2', pb)
      if (pb) radio = 2_int32
      do k = 1_int32, 2_int32
         if (h_sel('Sel ' // achar(48 + k), sel_state(k))) sel_state(k) = .not. sel_state(k)
         call n_note('Sel ' // achar(48 + k))
      enddo
      pb = ui_tree_node(ctx, 'Tree')
      call widget_done('Tree', pb)
      if (pb) then
         call grid_button('Leaf 1')
         call grid_button('Leaf 2')
         call ui_tree_pop(ctx)
      endif
      pb = ui_slider_float(ctx, 'Slider', sl_b, 0.0_c_float, 1.0_c_float, '%.3f')
      call widget_done('Slider', pb)
      call h_check_f('Slider value', sl_b)
      pb = ui_drag_float(ctx, 'Drag', dr_b, 0.5_c_float, 0.0_c_float, 100.0_c_float, '%.2f')
      call widget_done('Drag', pb)
      call h_check_f('Drag value', dr_b)
      pb = ui_input_text(ctx, 'Text', txt_b)
      call widget_done('Text', pb)
      vb = ui_begin_child(ctx, 'Child', 0.0_c_float, 80.0_c_float, ImGuiChildFlags_Borders)
      call h_check_l('Child Begin', vb)
      call grid_button('C1')
      call h_same_line()
      call grid_button('C2')
      call grid_button('C3')
      call n_cmp('in Child')
      call ui_end_child(ctx)
      call h_status('Child')
      call n_note('Child')
   endif
   call h_end()
   ! Scroll
   call h_window('Scroll', 340.0_c_float, 20.0_c_float, 200.0_c_float, 170.0_c_float, vb)
   if (vb) then
      call h_window_cmp('Scroll')
      do k = 1_int32, NSEL
         if (h_sel('Item ' // achar(48 + k / 10) // achar(48 + mod(k, 10)))) continue
         call n_note('Item ' // achar(48 + k / 10) // achar(48 + mod(k, 10)))
      enddo
   endif
   call h_end()
   ! Other: the API's focus (SetKeyboardFocusHere on frame 300, SetItemDefaultFocus while appearing)
   call h_window('Other', 340.0_c_float, 230.0_c_float, 200.0_c_float, 140.0_c_float, vb)
   if (vb) then
      call h_window_cmp('Other')
      call grid_button('O1')
      if (f == 3_int32) call ui_set_item_default_focus(ctx)
      if (f == 300_int32) call ui_set_keyboard_focus_here(ctx, 1_int32)
      call grid_button('O2')
      call grid_button('O3')
   endif
   call h_end()
   call n_cmp('UI')
   endsubroutine script

   subroutine grid_button(label)
   !< A button, checked, its label noted.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: r     !< Pressed.

   r = h_button(label)
   call n_note(label)
   endsubroutine grid_button

   subroutine widget_done(label, pb)
   !< A widget's result and queries checked, its label noted.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: pb    !< Result.

   call h_pressed(label, pb)
   call h_status(label)
   call n_note(label)
   endsubroutine widget_done

endmodule figure_test_ui_nav_state

program figure_test_ui_nav
!< figure_test_ui_nav, the Fortran core's keyboard navigation, recorded: Tab, arrows, activation, Ctrl+Tab.
!<
!< szaghi/figure#15 P23, P27 (K12): see figure_test_ui_nav_state.
use figure_test_ui_nav_state, only : run

implicit none

call run()
endprogram figure_test_ui_nav
