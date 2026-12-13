!< figure_test_ui_nav_menu_state, figure_test_ui_nav_menu's UI, key sequences and checks.
module figure_test_ui_nav_menu_state
!< figure_test_ui_nav_menu_state, figure_test_ui_nav_menu's UI, key sequences and checks.
!<
!< szaghi/figure#15 P23, Implementation B's keyboard navigation of menus, popups, modals, combos, tables and shortcuts
!< against Dear ImGui's (figure_ui_pop_harness: the same UI on both sides, `ImGuiConfigFlags_NavEnableKeyboard` on both,
!< the frames' draw lists to the bit, the pictures at 0 pixels over threshold 2; figure_ui_nav_harness: the navigation's
!< state). The UI: the main menu bar (`File` with a sub-menu `Recent`, `Edit`); a window `Body` with a menu bar (`Tools`,
!< `Help`), buttons opening a popup and a modal, a combo, a button owning Ctrl+R (`SetNextItemShortcut`, FIGURE's
!< `ig_set_next_item_shortcut`), FIGURE's shortcut Ctrl+S (`ig_shortcut`, the 'focused' scope) and Ctrl+Q ('global', and
!< 'always': not routed), a table of selectables.
!<
!< The scripted keys: Alt pressed and released enters the window's menu layer, Right walks the bar (wrapping), Down opens
!< a menu (its first item focused), Down and Up walk it (looping), Right in a menu without a sub-menu moves to the next
!< menu of the bar, Enter picks, Escape closes a menu and leaves the menu layer; Enter opens the popup (its items
!< walked, looping, Enter picks), the arrows reach the modal's button, Enter opens the modal (Escape does not close it but
!< forgets the focused item, Down finds its first item again, Enter on a button closes it) and the combo (Down, Enter
!< picks); Ctrl+R presses the button that owns it, Ctrl+S and
!< Ctrl+Q fire FIGURE's shortcuts; the arrows walk the table's cells; the mouse opens the main menu bar's `File`, then
!< the keys walk it, Right opens `Recent`, Left closes it, Escape closes the menus; at the end the mouse rests on the
!< button owning Ctrl+R: its shortcut shown in a tooltip after the hover delay (`ItemHoverable`'s, `GetKeyChordName`).
!<
!< Compared on each frame: the navigation's state (figure_ui_nav_harness), every widget's and menu's result, the item
!< queries and rect after each, the windows' positions, sizes and scroll, `IsPopupOpen` (any); the picks are logged.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_float, c_int, c_null_char, c_null_ptr
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_c_native, only : fig_shortcut, fig_set_next_item_shortcut
use figure_cimgui, only : im_vec2, igBeginMainMenuBar, igEndMainMenuBar, igBeginMenuBar, igEndMenuBar, igBeginMenu,   &
                          igEndMenu, igMenuItem_Bool, igOpenPopup_Str, igBeginPopup, igEndPopup, igBeginPopupModal,  &
                          igCloseCurrentPopup, igBeginCombo, igEndCombo, igBeginTable, igEndTable, igTableNextRow,   &
                          igTableNextColumn
use figure_cimgui_enums, only : ImGuiWindowFlags_MenuBar, ImGuiKey_Tab, ImGuiKey_Enter, ImGuiKey_Escape,             &
                                ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_UpArrow, ImGuiKey_DownArrow,       &
                                ImGuiKey_LeftAlt, ImGuiKey_LeftCtrl, ImGuiKey_R, ImGuiKey_S, ImGuiKey_Q, ImGuiMod_Alt, &
                                ImGuiMod_Ctrl, ImGuiTableFlags_Borders
use figure_ui_menu, only : ui_begin_menu, ui_end_menu, ui_menu_item
use figure_ui_nav, only : ui_fig_shortcut, ui_fig_set_next_item_shortcut
use figure_ui_nav_harness
use figure_ui_popup, only : ui_open_popup, ui_begin_popup, ui_end_popup, ui_begin_popup_modal
use figure_ui_table, only : ui_begin_table, ui_end_table, ui_table_next_row, ui_table_next_column
use figure_ui_widgets_combo, only : ui_begin_combo, ui_end_combo
use figure_ui_window, only : ui_begin_main_menu_bar, ui_end_main_menu_bar, ui_begin_menu_bar, ui_end_menu_bar
use figure_ui_context, only : ui_close_current_popup
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 360_int32 !< Frames.
character(len=5), parameter :: COMBO_ITEMS(3) = ['one  ', 'two  ', 'three'] !< The combo's items.
integer(int32)          :: npick = 0_int32          !< Picks logged.
character(len=24)       :: picks(64) = ''           !< Picks: frame:item.
integer(int32)          :: combo_cur = 0_int32      !< The combo's item (0-based, both agreeing).
integer(int32)          :: nshortcut = 0_int32      !< FIGURE's shortcuts fired (both agreeing).
integer(int32)          :: ntooltip = 0_int32       !< Frames with B's shortcut tooltip shown (the lists agreeing).

contains
   subroutine run()
   !< The test.
   logical            :: ok !< Passed.
   integer(int32)     :: k  !< Counter.
   character(len=1024) :: s !< Picks.

   call script_keys()
   call h_run('figure_test_ui_nav_menu', NF, inject, script)
   s = ''
   do k = 1_int32, npick
      s = trim(s) // ' ' // trim(picks(k))
   enddo
   write(output_unit, '(2A)') 'figure_test_ui_nav_menu: focused items in order:', trim(n_path())
   write(output_unit, '(2A)') 'figure_test_ui_nav_menu: picks (frame:item):', trim(s)
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_nav_menu: navigation states compared ', &
      nnav_cmp, ', frames with the cursor ', ncursor, ', on the menu layer ', nmenu_layer, ', with an activation ', &
      nactivate, ', focus changes ', nfocus_changes, ', shortcuts fired ', nshortcut, ', frames with the shortcut''s tooltip ', &
      ntooltip
   ok = h_summary_line(NF) .and. nnav_cmp >= 2_int32 * (NF - 2_int32) .and. ncursor > 100_int32 .and. &
        nmenu_layer >= 10_int32 .and. nactivate >= 8_int32 .and. nfocus_changes >= 25_int32 .and. npick >= 4_int32 .and. &
        nshortcut >= 3_int32 .and. ntooltip >= 10_int32
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine script_keys()
   !< The key sequences (see the module's documentation).

   ! the window's menu bar: Alt, Right, Right (wrap), Down opens, Down, Down (loop), Right (the next menu), Down, Enter
   call n_ev(8_int32, ImGuiKey_LeftAlt, .true.)
   call n_ev(8_int32, ImGuiMod_Alt, .true.)
   call n_ev(10_int32, ImGuiKey_LeftAlt, .false.)
   call n_ev(10_int32, ImGuiMod_Alt, .false.)
   call n_tap(14_int32, ImGuiKey_RightArrow)
   call n_tap(18_int32, ImGuiKey_RightArrow)
   call n_tap(22_int32, ImGuiKey_DownArrow)
   call n_tap(26_int32, ImGuiKey_DownArrow)
   call n_tap(30_int32, ImGuiKey_DownArrow)
   call n_tap(34_int32, ImGuiKey_RightArrow)
   call n_tap(40_int32, ImGuiKey_DownArrow)
   call n_tap(44_int32, ImGuiKey_Enter)
   ! the buttons: the popup (Enter, Down, Up, Up, Enter), the modal (Right, Enter, Escape: the focus forgotten, Down: its
   ! first item again, Right, Enter)
   call n_tap(56_int32, ImGuiKey_Enter)
   call n_tap(62_int32, ImGuiKey_DownArrow)
   call n_tap(66_int32, ImGuiKey_UpArrow)
   call n_tap(70_int32, ImGuiKey_UpArrow)
   call n_tap(74_int32, ImGuiKey_Enter)
   call n_tap(80_int32, ImGuiKey_RightArrow)
   call n_tap(84_int32, ImGuiKey_Enter)
   call n_tap(90_int32, ImGuiKey_Escape)
   call n_tap(94_int32, ImGuiKey_DownArrow)
   call n_tap(98_int32, ImGuiKey_RightArrow)
   call n_tap(102_int32, ImGuiKey_Enter)
   ! the combo: Down, Enter opens, Down, Down, Enter picks
   call n_tap(108_int32, ImGuiKey_DownArrow)
   call n_tap(112_int32, ImGuiKey_Enter)
   call n_tap(118_int32, ImGuiKey_DownArrow)
   call n_tap(122_int32, ImGuiKey_DownArrow)
   call n_tap(126_int32, ImGuiKey_Enter)
   ! the shortcuts: Ctrl+R (the button owning it), Ctrl+S ('focused'), Ctrl+Q ('global')
   call n_mod_tap(132_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_R)
   call n_mod_tap(138_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_S)
   call n_mod_tap(144_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_Q)
   ! the table: Down into it, Right, Down, Left, Down, Up
   call n_tap(150_int32, ImGuiKey_DownArrow)
   call n_tap(154_int32, ImGuiKey_DownArrow)
   call n_tap(158_int32, ImGuiKey_RightArrow)
   call n_tap(162_int32, ImGuiKey_DownArrow)
   call n_tap(166_int32, ImGuiKey_LeftArrow)
   call n_tap(170_int32, ImGuiKey_DownArrow)
   call n_tap(174_int32, ImGuiKey_Enter)
   ! the main menu bar opened by the mouse (frame 180), then Down, Down, Right (Recent opens), Down, Left (it closes),
   ! Right (again), Escape, Escape, Escape
   call n_tap(186_int32, ImGuiKey_DownArrow)
   call n_tap(190_int32, ImGuiKey_DownArrow)
   call n_tap(198_int32, ImGuiKey_RightArrow)
   call n_tap(204_int32, ImGuiKey_DownArrow)
   call n_tap(208_int32, ImGuiKey_LeftArrow)
   call n_tap(212_int32, ImGuiKey_RightArrow)
   call n_tap(218_int32, ImGuiKey_Escape)
   call n_tap(222_int32, ImGuiKey_Escape)
   call n_tap(228_int32, ImGuiKey_Escape)
   ! back in Body: Alt, Down (Tools opens), Escape, Escape, Escape
   call n_ev(240_int32, ImGuiKey_LeftAlt, .true.)
   call n_ev(240_int32, ImGuiMod_Alt, .true.)
   call n_ev(241_int32, ImGuiKey_LeftAlt, .false.)
   call n_ev(241_int32, ImGuiMod_Alt, .false.)
   call n_tap(246_int32, ImGuiKey_DownArrow)
   call n_tap(252_int32, ImGuiKey_Escape)
   call n_tap(258_int32, ImGuiKey_Escape)
   call n_tap(264_int32, ImGuiKey_Escape)
   call n_tap(270_int32, ImGuiKey_Tab)
   call n_tap(276_int32, ImGuiKey_Escape)
   endsubroutine script_keys

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   if (f == 4_int32) call h_aim('Body text', fx=2.0_c_float) ! the window's void, right of the text: Body focused
   if (f == 4_int32) call h_btn(0_int32, .true.)
   if (f == 5_int32) call h_btn(0_int32, .false.)
   if (f == 6_int32) call h_pos(780.0_c_float, 590.0_c_float) ! the mouse away
   if (f == 180_int32) call h_aim('File')
   if (f == 181_int32) call h_btn(0_int32, .true.)
   if (f == 182_int32) call h_btn(0_int32, .false.)
   if (f == 183_int32) call h_pos(780.0_c_float, 590.0_c_float)
   if (f == 284_int32) call h_aim('Run') ! resting on the button owning Ctrl+R: its tooltip after the hover delay
   if (f == 344_int32) call h_pos(780.0_c_float, 590.0_c_float)
   call n_inject_keys(f)
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.
   logical                    :: og, ob !< BeginPopup's results.
   logical                    :: pg, pb !< Results.
   logical(c_bool)            :: r      !< OpenPopup's result.
   integer(c_int)             :: st, fired !< Native status, fired.
   integer(int32)             :: k, row, col !< Counters.

   call n_cmp('NewFrame')
   call main_menu_bar()
   call h_both_window('Body', 20.0_c_float, 40.0_c_float, 360.0_c_float, 440.0_c_float, vg, vb, ImGuiWindowFlags_MenuBar)
   if (vb) then
      call h_window_cmp('Body')
      call window_menu_bar()
      call h_both_text('Body text')
      if (h_both_button('Popup')) then
         r = igOpenPopup_Str('pop' // c_null_char, 0_c_int)
         call ui_open_popup(ctx, 'pop')
      endif
      call n_note('Popup')
      call h_both_same_line()
      if (h_both_button('Modal')) then
         r = igOpenPopup_Str('Dialog' // c_null_char, 0_c_int)
         call ui_open_popup(ctx, 'Dialog')
      endif
      call n_note('Modal')
      ! the popup
      og = logical(igBeginPopup('pop' // c_null_char, 0_c_int))
      ob = ui_begin_popup(ctx, 'pop')
      call h_check_l('BeginPopup(pop)', og, ob)
      if (ob) then
         call h_window_cmp('pop')
         do k = 1_int32, 3_int32
            if (h_both_sel('P' // achar(48 + k))) call pick('P' // achar(48 + k))
            call n_note('P' // achar(48 + k))
         enddo
         call igEndPopup()
         call ui_end_popup(ctx)
      endif
      ! the modal
      og = logical(igBeginPopupModal('Dialog' // c_null_char, c_null_ptr, 0_c_int))
      ob = ui_begin_popup_modal(ctx, 'Dialog')
      call h_check_l('BeginPopupModal(Dialog)', og, ob)
      if (ob) then
         call h_window_cmp('Dialog')
         call h_both_text('A modal')
         if (h_both_button('OK')) then
            call pick('OK')
            call igCloseCurrentPopup()
            call ui_close_current_popup(ctx)
         endif
         call n_note('OK')
         call h_both_same_line()
         if (h_both_button('Cancel')) then
            call pick('Cancel')
            call igCloseCurrentPopup()
            call ui_close_current_popup(ctx)
         endif
         call n_note('Cancel')
         call igEndPopup()
         call ui_end_popup(ctx)
      endif
      ! the combo
      og = logical(igBeginCombo('Combo' // c_null_char, trim(COMBO_ITEMS(combo_cur + 1)) // c_null_char, 0_c_int))
      ob = ui_begin_combo(ctx, 'Combo', trim(COMBO_ITEMS(combo_cur + 1)))
      call h_check_l('BeginCombo', og, ob)
      call n_note('Combo')
      if (ob) then
         do k = 1_int32, 3_int32
            if (h_both_sel(trim(COMBO_ITEMS(k)), combo_cur == k - 1_int32)) then
               combo_cur = k - 1_int32
               call pick(trim(COMBO_ITEMS(k)))
            endif
            call n_note(trim(COMBO_ITEMS(k)))
         enddo
         call igEndCombo()
         call ui_end_combo(ctx)
      endif
      ! the shortcuts
      st = fig_set_next_item_shortcut('ctrl+r', 6_c_int, 'focused', 7_c_int)
      call ui_fig_set_next_item_shortcut(ctx, 'ctrl+r', 'focused')
      if (h_both_button('Run')) call pick('Run')
      call n_note('Run')
      st = fig_shortcut('ctrl+s', 6_c_int, 'focused', 7_c_int, 0_c_int, fired)
      pb = ui_fig_shortcut(ctx, 'ctrl+s', 'focused')
      call shortcut_done('ctrl+s', fired /= 0_c_int, pb)
      st = fig_shortcut('ctrl+q', 6_c_int, 'global', 6_c_int, 0_c_int, fired)
      pb = ui_fig_shortcut(ctx, 'ctrl+q', 'global')
      call shortcut_done('ctrl+q', fired /= 0_c_int, pb)
      st = fig_shortcut('ctrl+q', 6_c_int, 'always', 6_c_int, 0_c_int, fired)
      pb = ui_fig_shortcut(ctx, 'ctrl+q', 'always')
      call shortcut_done('ctrl+q always', fired /= 0_c_int, pb)
      ! the table
      og = logical(igBeginTable('T' // c_null_char, 3_c_int, int(ImGuiTableFlags_Borders, c_int), &
                                im_vec2(0.0_c_float, 0.0_c_float), 0.0_c_float))
      ob = ui_begin_table(ctx, 'T', 3_int32, ImGuiTableFlags_Borders)
      call h_check_l('BeginTable', og, ob)
      if (ob) then
         do row = 0_int32, 2_int32
            call igTableNextRow(0_c_int, 0.0_c_float)
            call ui_table_next_row(ctx)
            do col = 0_int32, 2_int32
               pg = logical(igTableNextColumn())
               pb = ui_table_next_column(ctx)
               call h_check_l('TableNextColumn', pg, pb)
               if (h_both_sel('r' // achar(48 + row) // 'c' // achar(48 + col))) &
                  call pick('r' // achar(48 + row) // 'c' // achar(48 + col))
               call n_note('r' // achar(48 + row) // 'c' // achar(48 + col))
            enddo
         enddo
         call igEndTable()
         call ui_end_table(ctx)
      endif
   endif
   call h_both_end()
   call h_check_any_popup('end', .true.)
   call n_cmp('UI')
   k = h_wnd('##Tooltip_00')
   if (k > 0_int32) then
      if (ctx%windows(k)%active) ntooltip = ntooltip + 1_int32
   endif
   if (f < 0_int32) write(output_unit, *) f
   endsubroutine script

   subroutine main_menu_bar()
   !< The main menu bar and its menus.
   logical :: og, ob !< Results.

   og = logical(igBeginMainMenuBar())
   ob = ui_begin_main_menu_bar(ctx)
   call h_check_l('BeginMainMenuBar', og, ob)
   if (.not. ob) return
   if (menu('File')) then
      if (item('New')) call pick('New')
      if (item('Open')) call pick('Open')
      if (menu('Recent')) then
         if (item('a.txt')) call pick('a.txt')
         if (item('b.txt')) call pick('b.txt')
         call end_menu()
      endif
      if (item('Quit')) call pick('Quit')
      call end_menu()
   endif
   if (menu('Edit')) then
      if (item('Undo')) call pick('Undo')
      if (item('Redo')) call pick('Redo')
      call end_menu()
   endif
   call igEndMainMenuBar()
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_menu_bar

   subroutine window_menu_bar()
   !< The window's menu bar.
   logical :: og, ob !< Results.

   og = logical(igBeginMenuBar())
   ob = ui_begin_menu_bar(ctx)
   call h_check_l('BeginMenuBar', og, ob)
   if (.not. ob) return
   if (menu('Tools')) then
      if (item('Format')) call pick('Format')
      if (item('Lint')) call pick('Lint')
      call end_menu()
   endif
   if (menu('Help')) then
      if (item('About')) call pick('About')
      if (item('Docs')) call pick('Docs')
      call end_menu()
   endif
   call igEndMenuBar()
   call ui_end_menu_bar(ctx)
   endsubroutine window_menu_bar

   function menu(label) result(open)
   !< `BeginMenu(label)` on both sides, compared; the menu's window compared when open.
   character(len=*), intent(in) :: label  !< Label.
   logical                      :: open   !< Open (both).
   logical                      :: og, ob !< Results.

   og = logical(igBeginMenu(label // c_null_char, .true._c_bool))
   ob = ui_begin_menu(ctx, label)
   call h_check_l('BeginMenu(' // label // ')', og, ob)
   call h_status(label)
   call n_note(label)
   open = og .and. ob
   if (ob .and. .not. og) then
      call ui_end_menu(ctx)
   elseif (og .and. .not. ob) then
      call igEndMenu()
   endif
   if (open) call h_window_cmp(label // ' menu')
   endfunction menu

   subroutine end_menu()
   !< `EndMenu` on both sides.

   call igEndMenu()
   call ui_end_menu(ctx)
   endsubroutine end_menu

   function item(label) result(picked)
   !< `MenuItem(label)` on both sides, compared.
   character(len=*), intent(in) :: label  !< Label.
   logical                      :: picked !< Picked (both).
   logical                      :: pg, pb !< Results.

   pg = logical(igMenuItem_Bool(label // c_null_char, c_null_ptr, .false._c_bool, .true._c_bool))
   pb = ui_menu_item(ctx, label)
   call h_pressed(label, pg, pb)
   call h_status(label)
   call n_note(label)
   picked = pg .and. pb
   endfunction item

   subroutine pick(label)
   !< A pick logged.
   character(len=*), intent(in) :: label !< Item.

   if (npick >= size(picks, kind=int32)) return
   npick = npick + 1_int32
   picks(npick) = itoa(frame_now) // ':' // label
   endsubroutine pick

   subroutine shortcut_done(label, pg, pb)
   !< A shortcut's results compared, counted when fired.
   character(len=*), intent(in) :: label  !< Chord.
   logical,          intent(in) :: pg, pb !< Results.

   call h_pressed(label, pg, pb)
   if (pg .and. pb) then
      nshortcut = nshortcut + 1_int32
      call pick(label)
   endif
   endsubroutine shortcut_done
endmodule figure_test_ui_nav_menu_state

program figure_test_ui_nav_menu
!< figure_test_ui_nav_menu, the Fortran core's keyboard navigation of menus, popups, combos, tables and shortcuts.
!<
!< szaghi/figure#15 P23: see figure_test_ui_nav_menu_state.
use figure_test_ui_nav_menu_state, only : run

implicit none

call run()
endprogram figure_test_ui_nav_menu
