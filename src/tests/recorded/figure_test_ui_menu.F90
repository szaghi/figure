!< figure_test_ui_menu_state, figure_test_ui_menu's UI, events and checks.
module figure_test_ui_menu_state
!< figure_test_ui_menu_state, figure_test_ui_menu's UI, events and checks.
!<
!< szaghi/figure#15 P22, P27 (K12): implementation B's menus, checked against the values recorded from B where it
!< equalled Dear ImGui's (figure_ui_pop_harness, figure_test_expect: the frames' draw lists to the bit, the last
!< picture at 0 pixels over threshold 2). The UI: the main menu bar
!< (`BeginMainMenuBar`) with the menus `File` (items with shortcuts, a disabled one, a separator, the sub-menu `Recent`
!< and its sub-menu `More`), `Edit` (a disabled item, a toggled one) and `View` (toggled items through `MenuItem`'s
!< `p_selected`, a disabled menu, the sub-menu `Panels`); a window with a menu bar (`ImGuiWindowFlags_MenuBar`,
!< `BeginMenuBar`: the menu `Tools` with the sub-menu `Options`, the menu item `Run` in the bar itself); a popup opened by
!< a button holding items and the sub-menu `Send to` (menus inside a popup).
!<
!< The scripted mouse opens a menu of the bar by a click, moves across the bar (the others open while one is open),
!< opens sub-menus by hovering, crosses an item toward an open sub-menu (the hover-intent triangle), picks items of
!< sub-sub-menus (all the menus closing), closes a menu by clicking it again, toggles items, clicks disabled ones,
!< presses on a menu and releases on an item of it (the press dragged off the menu), clicks outside to close.
!<
!< Checked on each frame: every `BeginMenu` and `MenuItem` result and the toggled values, the item queries and rect
!< after each, the menus' windows (position, size, scroll, `Appearing`), `IsPopupOpen` (any); the picks are logged and
!< checked against the scenario.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_cimgui_enums, only : ImGuiWindowFlags_MenuBar
use figure_ui_menu, only : ui_begin_menu, ui_end_menu, ui_menu_item, ui_menu_item_toggle
use figure_ui_popup, only : ui_open_popup, ui_begin_popup, ui_end_popup
use figure_ui_window, only : ui_begin_main_menu_bar, ui_end_main_menu_bar, ui_begin_menu_bar, ui_end_menu_bar
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 150_int32 !< Frames.
integer(int32), parameter :: NTRANS_EXPECTED = 34_int32 !< Openings and closings of the scenario.
integer(int32), parameter :: TRANS_EXPECTED(2 * NTRANS_EXPECTED) = [5, 1, 10, -1, 10, 2, 13, -2, 13, 3, 15, -3, 16, 1, &
   18, 4, 27, -4, 28, 4, 30, 5, 35, -1, 35, -4, 35, -5, 39, 1, 42, -1, 47, 2, 53, -2, 56, 2, 65, -2, 69, 3, 75, -3, 79, 3, &
   85, 7, 91, -3, 91, -7, 95, 8, 99, 9, 105, -8, 105, -9, 117, 10, 123, -10, 135, 8, 143, -8] !< (frame, menu: + opened).
character(len=*), parameter :: PICKS_EXPECTED = '34:c.txt 52:Wrap 74:Grid 90:Left 104:Safe 109:Run 122:Mail 131:Cut' !< ..
integer(int32), parameter :: NTOG = 6_int32 !< Toggled items.
character(len=*), parameter :: TOG_NAME(NTOG) = [character(len=8) :: 'Wrap', 'Grid', 'Axes', 'Left', 'Bottom', 'Safe'] !< ..
logical                 :: tog_b(NTOG) = [.false., .true., .false., .false., .true., .false.] !< The toggles.
integer(int32)          :: npick = 0_int32          !< Picks logged.
integer(int32)          :: pick_frame(64) = 0_int32 !< Picks: frame.
character(len=16)       :: pick_label(64) = ''      !< Picks: item.
integer(int32)          :: nmenu_open = 0_int32     !< Menus begun open, all frames.
integer(int32)          :: nbar = 0_int32           !< Menu bars begun.
integer(int32), parameter :: NMENU = 10_int32       !< Menus tracked.
character(len=*), parameter :: MENU_NAME(NMENU) = [character(len=8) :: 'File', 'Edit', 'View', 'Recent', 'More', 'Zoom', &
                                                  'Panels', 'Tools', 'Options', 'Send to'] !< Their labels.
logical                 :: open_now(NMENU) = .false.  !< Open this frame.
logical                 :: open_prev(NMENU) = .false. !< Open last frame.
integer(int32)          :: open_frames(NMENU) = 0_int32 !< Frames open.
integer(int32)          :: ntrans = 0_int32          !< Openings and closings logged.
integer(int32)          :: trans_frame(128) = 0_int32 !< ... frame.
integer(int32)          :: trans_menu(128) = 0_int32 !< ... menu (negative: closed).

contains
   subroutine run()
   !< The test.
   logical        :: ok !< Passed.
   integer(int32) :: k  !< Counter.
   character(len=256) :: picks !< The picks as text.

   call h_run('figure_test_ui_menu', NF, inject, script)
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_menu: menus begun open ', nmenu_open, ', menu bars ', nbar
   write(output_unit, '(A,6(1X,L1))') 'figure_test_ui_menu: toggles', tog_b
   picks = ''
   do k = 1_int32, npick
      picks = trim(picks) // ' ' // itoa(pick_frame(k)) // ':' // trim(pick_label(k))
   enddo
   write(output_unit, '(2A)') 'figure_test_ui_menu: picks (frame:item)', trim(picks)
   write(output_unit, '(A)', advance='no') 'figure_test_ui_menu: menus opened (+) and closed (-) (frame:menu)'
   do k = 1_int32, ntrans
      write(output_unit, '(1X,I0,":",A,A)', advance='no') trans_frame(k), merge('+', '-', trans_menu(k) > 0_int32), &
         trim(MENU_NAME(abs(trans_menu(k))))
   enddo
   write(output_unit, '(A)') ''
   write(output_unit, '(A,10(1X,I0))') 'figure_test_ui_menu: frames open per menu', open_frames
   ok = h_summary_line(NF) .and. nmenu_open > 60_int32 .and. nwin_cmp > 60_int32 .and. nappearing >= 10_int32
   ok = ok .and. trim(adjustl(picks)) == PICKS_EXPECTED .and. ntrans == NTRANS_EXPECTED
   if (ok) ok = all(reshape(transpose(reshape([trans_frame(1:ntrans), trans_menu(1:ntrans)], [ntrans, 2])), &
                            [2 * ntrans]) == TRANS_EXPECTED)
   ok = ok .and. all(tog_b .eqv. [.true., .false., .false., .true., .true., .true.])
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
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (4, 15, 38)
      call h_aim('File')
   case (9)
      call h_aim('Edit')
   case (12)
      call h_aim('View')
   case (18, 26, 28)
      call h_aim('Recent')
   case (27)
      call h_aim('Open') ! away from the open sub-menu: it closes
   case (22)
      call h_aim('Save', fx=0.95_c_float) ! across an item toward the open sub-menu
   case (30)
      call h_aim('More')
   case (32)
      call h_aim('c.txt')
   case (46, 55)
      call h_aim('Edit')
   case (50)
      call h_aim('Wrap')
   case (59)
      call h_aim('Redo')
   case (63, 141)
      call h_pos(600.0_c_float, 500.0_c_float) ! the void: the menus close
   case (68, 78)
      call h_aim('View')
   case (71)
      call h_aim('Grid') ! the press on View dragged to an item
   case (82)
      call h_aim('Zoom')
   case (85)
      call h_aim('Panels')
   case (88)
      call h_aim('Left')
   case (94, 134)
      call h_aim('Tools')
   case (99)
      call h_aim('Options')
   case (102)
      call h_aim('Safe')
   case (107, 138)
      call h_aim('Run')
   case (112, 125)
      call h_aim('Actions')
   case (117)
      call h_aim('Send to')
   case (120)
      call h_aim('Mail')
   case (129)
      call h_aim('Cut')
   endselect
   call click(f, 5_int32)
   call click(f, 33_int32)
   call click(f, 39_int32)
   call click(f, 42_int32)
   call click(f, 47_int32)
   call click(f, 51_int32)
   call click(f, 56_int32)
   call click(f, 60_int32)
   call click(f, 64_int32)
   if (f == 69_int32) call h_btn(0_int32, .true.)
   if (f == 74_int32) call h_btn(0_int32, .false.)
   call click(f, 79_int32)
   call click(f, 89_int32)
   call click(f, 95_int32)
   call click(f, 103_int32)
   call click(f, 108_int32)
   call click(f, 113_int32)
   call click(f, 121_int32)
   call click(f, 126_int32)
   call click(f, 130_int32)
   call click(f, 135_int32)
   call click(f, 142_int32)
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   logical                    :: ob !< BeginPopup's result.
   integer(int32)             :: k  !< Counter.

   open_now = .false.
   call main_menu_bar()
   call h_window('Menus', 10.0_c_float, 40.0_c_float, 380.0_c_float, 300.0_c_float, vb, ImGuiWindowFlags_MenuBar)
   if (vb) then
      call window_menu_bar()
      call h_text('Body text')
      if (h_button('Actions')) call ui_open_popup(ctx, 'actions')
      ob = ui_begin_popup(ctx, 'actions')
      call h_check_l('BeginPopup(actions)', ob)
      if (ob) then
         call h_window_cmp('actions popup')
         if (item('Cut', 'Ctrl+X')) call log_pick('Cut')
         if (item('Paste', 'Ctrl+V')) call log_pick('Paste')
         if (menu('Send to')) then
            if (item('Desktop')) call log_pick('Desktop')
            if (item('Mail')) call log_pick('Mail')
            call end_menu()
         endif
         call ui_end_popup(ctx)
      endif
   endif
   call h_end()
   call h_check_any_popup('end', .true.)
   do k = 1_int32, NMENU
      if (open_now(k)) open_frames(k) = open_frames(k) + 1_int32
      if ((open_now(k) .neqv. open_prev(k)) .and. ntrans < size(trans_frame, kind=int32)) then
         ntrans = ntrans + 1_int32
         trans_frame(ntrans) = f
         trans_menu(ntrans) = merge(k, -k, open_now(k))
      endif
   enddo
   open_prev = open_now
   endsubroutine script

   subroutine main_menu_bar()
   !< The main menu bar and its menus.
   logical :: ob !< Result.

   ob = ui_begin_main_menu_bar(ctx)
   call h_check_l('BeginMainMenuBar', ob)
   if (.not. ob) return
   nbar = nbar + 1_int32
   if (menu('File')) then
      if (item('New', 'Ctrl+N')) call log_pick('New')
      if (item('Open', 'Ctrl+O')) call log_pick('Open')
      call h_separator()
      if (menu('Recent')) then
         if (item('a.txt')) call log_pick('a.txt')
         if (item('b.txt')) call log_pick('b.txt')
         if (menu('More')) then
            if (item('c.txt')) call log_pick('c.txt')
            if (item('d.txt')) call log_pick('d.txt')
            call end_menu()
         endif
         call end_menu()
      endif
      if (item('Save', 'Ctrl+S', enabled=.false.)) call log_pick('Save')
      if (item('Quit', 'Alt+F4')) call log_pick('Quit')
      call end_menu()
   endif
   if (menu('Edit')) then
      if (item('Undo', 'Ctrl+Z')) call log_pick('Undo')
      if (item('Redo', 'Ctrl+Y', enabled=.false.)) call log_pick('Redo')
      call h_separator()
      if (toggle(1_int32, 'Ctrl+W')) call log_pick('Wrap')
      if (item('Copy', 'Ctrl+C')) call log_pick('Copy')
      call end_menu()
   endif
   if (menu('View')) then
      if (toggle(2_int32, '')) call log_pick('Grid')
      if (toggle(3_int32, '')) call log_pick('Axes')
      if (menu('Zoom', enabled=.false.)) then
         if (item('In')) call log_pick('In')
         call end_menu()
      endif
      if (menu('Panels')) then
         if (toggle(4_int32, '')) call log_pick('Left')
         if (toggle(5_int32, '')) call log_pick('Bottom')
         call end_menu()
      endif
      call end_menu()
   endif
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_menu_bar

   subroutine window_menu_bar()
   !< The window's menu bar: a menu, a menu item in the bar.
   logical :: ob !< Result.

   ob = ui_begin_menu_bar(ctx)
   call h_check_l('BeginMenuBar', ob)
   if (.not. ob) return
   nbar = nbar + 1_int32
   if (menu('Tools')) then
      if (item('Format', 'F2')) call log_pick('Format')
      if (item('Lint')) call log_pick('Lint')
      if (menu('Options')) then
         if (item('Fast')) call log_pick('Fast')
         if (toggle(6_int32, '')) call log_pick('Safe')
         call end_menu()
      endif
      call end_menu()
   endif
   if (item('Run')) call log_pick('Run')
   call ui_end_menu_bar(ctx)
   endsubroutine window_menu_bar

   ! the calls checked

   function menu(label, enabled) result(open)
   !< `BeginMenu(label, enabled)`, checked; the menu's window checked when open.
   character(len=*), intent(in)           :: label   !< Label.
   logical,          intent(in), optional :: enabled !< Enabled.
   logical                                :: open    !< Open.
   logical                                :: ob      !< Result.
   logical                                :: en      !< Enabled.

   en = .true.
   if (present(enabled)) en = enabled
   ob = ui_begin_menu(ctx, label, en)
   call h_check_l('BeginMenu(' // label // ')', ob)
   call h_status(label)
   open = ob
   if (ob) then
      nmenu_open = nmenu_open + 1_int32
      call h_window_cmp(label // ' menu')
      where (MENU_NAME == label) open_now = .true.
   endif
   endfunction menu

   subroutine end_menu()
   !< `EndMenu`.

   call ui_end_menu(ctx)
   endsubroutine end_menu

   function item(label, shortcut, enabled) result(res)
   !< `MenuItem(label, shortcut, false, enabled)`, checked.
   character(len=*), intent(in)           :: label    !< Label.
   character(len=*), intent(in), optional :: shortcut !< Shortcut's text.
   logical,          intent(in), optional :: enabled  !< Enabled.
   logical                                :: res      !< Picked.
   logical                                :: en       !< Enabled.

   en = .true.
   if (present(enabled)) en = enabled
   if (present(shortcut)) then
      res = ui_menu_item(ctx, label, shortcut, .false., en)
   else
      res = ui_menu_item(ctx, label, enabled=en)
   endif
   call h_pressed(label, res)
   call h_status(label)
   endfunction item

   function toggle(k, shortcut) result(res)
   !< `MenuItem(label, shortcut, &selected)`, checked with the value toggled.
   integer(int32),   intent(in) :: k        !< Which toggle.
   character(len=*), intent(in) :: shortcut !< Shortcut's text.
   logical                      :: res      !< Picked.

   res = ui_menu_item_toggle(ctx, trim(TOG_NAME(k)), shortcut, tog_b(k))
   call h_pressed(trim(TOG_NAME(k)), res)
   call h_status(trim(TOG_NAME(k)))
   call h_check_l(trim(TOG_NAME(k)) // ': toggled', tog_b(k))
   endfunction toggle

   subroutine log_pick(label)
   !< A pick logged.
   character(len=*), intent(in) :: label !< Item.

   if (npick >= size(pick_frame, kind=int32)) return
   npick = npick + 1_int32
   pick_frame(npick) = frame_now
   pick_label(npick) = label
   endsubroutine log_pick
endmodule figure_test_ui_menu_state

program figure_test_ui_menu
!< figure_test_ui_menu, the Fortran core's menus, recorded: menu bars, menus, sub-menus, items.
!<
!< szaghi/figure#15 P22, P27 (K12): see figure_test_ui_menu_state.
use figure_test_ui_menu_state, only : run

implicit none

call run()
endprogram figure_test_ui_menu
