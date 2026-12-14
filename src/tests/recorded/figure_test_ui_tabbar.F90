!< figure_test_ui_tabbar_state, figure_test_ui_tabbar's UI, events and checks.
module figure_test_ui_tabbar_state
!< figure_test_ui_tabbar_state, figure_test_ui_tabbar's UI, events and checks.
!<
!< szaghi/figure#15 P24, P27 (K12): implementation B's tab bars (figure_ui_tabbar), checked against the values recorded
!< from B where it equalled Dear ImGui's (figure_ui_pop_harness and figure_ui_nav_harness, figure_test_expect: the
!< frames' draw lists to the bit, the last picture at 0 pixels over threshold 2). The UI: a window `Docs` with the tab
!< bar `docs` (`Reorderable`, `TabListPopupButton`, `FittingPolicyScroll`): the tab button `?` (leading), the tabs
!< `Alpha`, `Beta` and `Gamma` with close buttons (`Gamma` an unsaved document), `Delta` without, the files `File
!< 1`...`File 9` added one per frame, the tab button `+` (trailing) adding a file; a window `Shrink` with the bars
!< `shrink` (`FittingPolicyShrink`, `DrawSelectedOverline`, `AutoSelectNewTabs`, a tab of a width set by
!< `SetNextItemWidth`, a tab selected by `SetSelected`) and `mixed` (the default fitting,
!< `NoCloseWithMiddleMouseButton`, `NoTooltip` on one tab, a second `BeginTabBar` of the same bar appending to it).
!<
!< The scripted input: clicks select tabs (on the press), a close button closes a tab (`p_open` cleared; the unsaved
!< document's only selects it and the program keeps it), the middle button closes a hovered tab, a closed tab reopened
!< comes back last, a drag reorders `Delta` across two tabs (then a slow one, two pixels a frame, across its
!< neighbour's spacing), the files overflow the bar (the scroll arrows; `##>` clicked,
!< then held), the wheel scrolls the bar, the list popup `##v` selects a tab, a right click selects, the keyboard (a
!< click focuses a tab, the arrows move along the bar, Space and Enter select), `SetTabItemClosed` removes a file the
!< program stops submitting, the tab button `+` adds one, the tooltip of a clipped label, the bars shrunk and scrolled.
!<
!< Checked on each frame: every `BeginTabItem` and `TabItemButton` result and `p_open`, the item queries and rect after
!< each, the bars' stored state after each `EndTabBar` (the fields Dear ImGui's `ImGuiTabBar` and its `ImGuiTabItem`s
!< were compared on: the selected, next selected, visible tab IDs, the frames seen, the bar's rect, the widths, the
!< scrolling's animation, target and speed, the scrolling rect, the separator, the reorder request, the flags; per tab
!< in order its ID, flags, offset, width, content and requested widths, frames, orders, name offset, close and
!< visibility states), the navigation state (figure_ui_nav_harness's `n_cmp`).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_cimgui_enums, only : ImGuiTabBarFlags_Reorderable, ImGuiTabBarFlags_TabListPopupButton,                    &
                                ImGuiTabBarFlags_FittingPolicyScroll, ImGuiTabBarFlags_FittingPolicyShrink,           &
                                ImGuiTabBarFlags_DrawSelectedOverline, ImGuiTabBarFlags_AutoSelectNewTabs,            &
                                ImGuiTabBarFlags_NoCloseWithMiddleMouseButton, ImGuiTabItemFlags_UnsavedDocument,     &
                                ImGuiTabItemFlags_Leading, ImGuiTabItemFlags_Trailing, ImGuiTabItemFlags_SetSelected, &
                                ImGuiTabItemFlags_NoTooltip, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_Space,  &
                                ImGuiKey_Enter
use figure_ui_context, only : ui_get_id
use figure_ui_layout, only : ui_set_next_item_width
use figure_ui_tabbar, only : ui_begin_tab_bar, ui_end_tab_bar, ui_begin_tab_item, ui_end_tab_item, ui_tab_item_button, &
                             ui_set_tab_item_closed, ui_tab_bar_find_by_id
use figure_ui_tabbar_data, only : ui_tab_bar
use figure_ui_nav_harness
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 230_int32 !< Frames.
integer(int32), parameter :: NFILES = 12_int32 !< Files at most.
character(len=*), parameter :: SEL_EXPECTED = ' 2:Alpha 6:Beta 11:Gamma 33:Delta 70:Gamma 76:Alpha 106:File 1 ' // &
                                              '114:Alpha 148:Delta 159:Alpha 167:Gamma 186:Delta' !< `docs`' selections (frame:tab).
character(len=*), parameter :: ORDER_EXPECTED = '?GDAFFFFFFFFF+' !< `docs`' tabs at the end (initials).
character(len=*), parameter :: DOC_NAME(4) = [character(len=5) :: 'Alpha', 'Beta', 'Gamma', 'Delta'] !< Documents.
character(len=*), parameter :: SH_NAME(5) = [character(len=16) :: 'First tab', 'Second', 'Third tab long', 'Fourth', &
                                              'Fifth one'] !< `shrink`'s tabs.
character(len=*), parameter :: MX_NAME(6) = [character(len=12) :: 'Mixed one', 'Mixed two', 'Mixed three', &
                                              'Mixed four', 'Mixed five', 'Mixed six'] !< `mixed`'s tabs.
logical                 :: doc_open_b(4) = .true. !< `p_open` of the documents.
logical                 :: file_open_b(NFILES) = .true. !< `p_open` of the files.
integer(int32)          :: nfiles_shown = 0_int32  !< Files submitted.
logical                 :: file_dropped(NFILES) = .false. !< Files the program stopped submitting.
integer(int32)          :: ntab_true = 0_int32     !< Tabs returning true.
integer(int32)          :: nbar_cmp = 0_int32      !< Bar states checked.
integer(int32)          :: ntab_cmp = 0_int32      !< Tab states checked.
integer(int32)          :: nscroll_frames = 0_int32 !< Frames with the `docs` bar scrolled.
integer(int32)          :: nshrunk = 0_int32       !< Tab widths below their content width.
integer(int32)          :: nclosed = 0_int32       !< Closes by a button.
integer(int32)          :: nplus = 0_int32         !< Presses of `+`.
integer(int32)          :: nunsaved_kept = 0_int32 !< Closes of the unsaved document refused by the program.
integer(int32)          :: sel_log_n = 0_int32     !< Selection changes logged.
integer(int32)          :: sel_log_frame(64) = 0_int32 !< ... frame.
character(len=16)       :: sel_log_label(64) = ''  !< ... the tab selected.
integer(int32)          :: last_sel_docs = 0_int32 !< `docs`' selected tab ID last frame.
character(len=16)       :: last_visible_docs = ''  !< `docs`' tab whose contents were visible.
character(len=64)       :: order_log = ''          !< `docs`' tab order at the end (labels' first letters).
real(c_float)           :: drag_x0 = 0.0_c_float   !< Where the drag of Delta starts.
real(c_float)           :: drag_y0 = 0.0_c_float   !< ...

contains
   subroutine run()
   !< The test.
   logical        :: ok !< Passed.
   integer(int32) :: k  !< Counter.
   character(len=512) :: sel_text !< The selections as text.

   call script_keys()
   call h_run('figure_test_ui_tabbar', NF, inject, script)
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_tabbar: tabs visible ', ntab_true, ', bar states checked ', &
      nbar_cmp, ', tab states checked ', ntab_cmp, ', navigation states checked ', nnav_cmp
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_tabbar: frames scrolled ', nscroll_frames, &
      ', tabs shrunk ', nshrunk, ', closed by a button ', nclosed, ', unsaved closes refused ', nunsaved_kept, &
      ', presses of + ', nplus
   sel_text = ''
   do k = 1_int32, sel_log_n
      sel_text = trim(sel_text) // ' ' // itoa(sel_log_frame(k)) // ':' // trim(sel_log_label(k))
   enddo
   write(output_unit, '(2A)') 'figure_test_ui_tabbar: docs selected (frame:tab)', trim(sel_text)
   write(output_unit, '(3A)') 'figure_test_ui_tabbar: docs order at the end ', trim(order_log), &
      ' (initials, Leading and Trailing included)'
   write(output_unit, '(2A)') 'figure_test_ui_tabbar: focused items in order:', trim(n_path())
   write(output_unit, '(A,4(1X,L1))') 'figure_test_ui_tabbar: documents open', doc_open_b
   ok = h_summary_line(NF) .and. nbar_cmp >= 3_int32 * (NF - 2_int32) .and. ntab_cmp > 2000_int32
   ok = ok .and. nscroll_frames > 20_int32 .and. nshrunk > 100_int32 .and. nclosed >= 2_int32 .and. nplus == 1_int32
   ok = ok .and. nunsaved_kept == 1_int32 .and. nfocus_changes >= 3_int32 .and. nactivate >= 2_int32
   ok = ok .and. trim(sel_text) == SEL_EXPECTED .and. trim(order_log) == ORDER_EXPECTED
   ok = ok .and. all(doc_open_b .eqv. [.true., .false., .true., .true.])
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine script_keys()
   !< The keys: Right twice along the bar, Space selects, Left, Enter selects.

   call n_tap(150_int32, ImGuiKey_RightArrow)
   call n_tap(154_int32, ImGuiKey_RightArrow)
   call n_tap(158_int32, ImGuiKey_Space)
   call n_tap(162_int32, ImGuiKey_LeftArrow)
   call n_tap(166_int32, ImGuiKey_Enter)
   endsubroutine script_keys

   subroutine click(f, f0, button)
   !< A click: pressed at `f0`, released at `f0 + 1`.
   integer(int32), intent(in)           :: f      !< Frame.
   integer(int32), intent(in)           :: f0     !< Press frame.
   integer(int32), intent(in), optional :: button !< Button (default 0, left).
   integer(int32)                       :: bt     !< Button.

   bt = 0_int32
   if (present(button)) bt = button
   if (f == f0) call h_btn(bt, .true.)
   if (f == f0 + 1_int32) call h_btn(bt, .false.)
   endsubroutine click

   subroutine aim_close(label)
   !< The mouse on a tab's close button (its right end).
   character(len=*), intent(in) :: label !< Tab.
   real(c_float)                :: r(4)  !< Its rect.

   r = h_rect(label)
   call h_pos(r(3) - ctx%style%frame_padding(1) - ctx%font_size * 0.5_c_float, &
              r(2) + ctx%style%frame_padding(2) + ctx%font_size * 0.5_c_float)
   endsubroutine aim_close

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   integer(int32)             :: b, k !< B's bar, counter.
   real(c_float)              :: r(4), x, y !< Rect, position.

   select case (f)
   case (4)
      call h_aim('Beta')
   case (9)
      call h_aim('Gamma')
   case (14)
      call h_aim('Beta') ! hovered: its close button appears
   case (16)
      call aim_close('Beta')
   case (21)
      call aim_close('Gamma') ! the unsaved document's close: selects it (already), the program keeps it
   case (26)
      call h_aim('Alpha')
   case (31)
      call h_aim('Delta')
      r = h_rect('Delta')
      drag_x0 = r(1) + 0.5_c_float * (r(3) - r(1))
      drag_y0 = r(2) + 0.5_c_float * (r(4) - r(2))
   case (33:41)
      call h_pos(drag_x0 - 12.0_c_float * real(f - 32_int32, c_float), drag_y0)
   case (44)
      call h_pos(600.0_c_float, 560.0_c_float)
   case (70, 76)
      b = docs_bar()
      call h_pos(ctx%tab_bars(b)%bar_rect(3) + 1.0_c_float + 1.5_c_float * (ctx%font_size - 2.0_c_float), &
                 ctx%tab_bars(b)%bar_rect(2) + 8.0_c_float) ! `##>`
   case (94)
      b = docs_bar()
      call h_pos(ctx%tab_bars(b)%bar_rect(1) + 40.0_c_float, ctx%tab_bars(b)%bar_rect(2) + 8.0_c_float)
   case (100)
      b = docs_bar() ! `##v`, left of the bar
      call h_pos(ctx%tab_bars(b)%bar_rect(1) - 0.5_c_float * ctx%font_size - ctx%style%frame_padding(2), &
                 ctx%tab_bars(b)%bar_rect(2) + 8.0_c_float)
   case (104)
      k = h_wnd('##Combo_00')
      if (k > 0_int32) then
         x = ctx%windows(k)%pos(1) + 30.0_c_float
         y = ctx%windows(k)%cursor_start_pos(2) + 3.5_c_float * (ctx%font_size + ctx%style%item_spacing(2))
         call h_pos(x, y)
      else
         call h_fail('the list popup is not open')
      endif
   case (112)
      call h_aim('Alpha')
   case (120)
      call h_aim('+')
   case (128)
      call h_aim('Second')
   case (134)
      call h_aim('Mixed two')
   case (140)
      call h_aim('Mixed one', fx=0.3_c_float)
   case (146)
      call h_aim('Delta')
   case (149)
      call h_pos(600.0_c_float, 560.0_c_float)
   case (172)
      call h_aim('Third tab long', fx=0.3_c_float) ! a clipped label hovered: its tooltip
   case (184)
      call h_aim('Delta')
      r = h_rect('Delta')
      drag_x0 = r(1) + 0.5_c_float * (r(3) - r(1))
      drag_y0 = r(2) + 0.5_c_float * (r(4) - r(2))
   case (186:199)
      call h_pos(drag_x0 + 2.0_c_float * real(f - 185_int32, c_float), drag_y0) ! slowly: past its edge, then its spacing
   case (205)
      call h_aim('Fifth one')
   case (215)
      call h_pos(600.0_c_float, 560.0_c_float)
   endselect
   call click(f, 5_int32)
   call click(f, 10_int32)
   call click(f, 17_int32)
   call click(f, 22_int32)
   call click(f, 27_int32, 2_int32) ! the middle button closes Alpha
   if (f == 32_int32) call h_btn(0_int32, .true.) ! Delta dragged left
   if (f == 42_int32) call h_btn(0_int32, .false.)
   if (f == 70_int32) call h_btn(0_int32, .true.) ! `##>` held: its repeat
   if (f == 74_int32) call h_btn(0_int32, .false.)
   if (f == 76_int32) call h_btn(0_int32, .true.)
   if (f == 93_int32) call h_btn(0_int32, .false.) ! held 17 frames
   if (f == 95_int32) call h_wheel(-1.0_c_float, 0.0_c_float)
   if (f == 98_int32) call h_wheel(1.0_c_float, 0.0_c_float)
   call click(f, 101_int32)
   call click(f, 105_int32)
   call click(f, 113_int32, 1_int32) ! a right click selects
   call click(f, 121_int32)
   call click(f, 129_int32)
   call click(f, 135_int32)
   call click(f, 141_int32, 2_int32) ! a middle click on `mixed` (NoCloseWithMiddleMouseButton)
   call click(f, 147_int32) ! Delta focused by the click
   if (f == 185_int32) call h_btn(0_int32, .true.) ! Delta dragged right by 2 pixels a frame
   if (f == 200_int32) call h_btn(0_int32, .false.)
   call click(f, 206_int32)
   call n_inject_keys(f)
   endsubroutine inject

   function docs_bar() result(b)
   !< B's `docs` bar.
   integer(int32) :: b !< Handle.
   integer(int32) :: w !< Window.

   w = h_wnd('Docs')
   b = ui_tab_bar_find_by_id(ctx, ids_hash_in(w, 'docs'))
   if (b == 0_int32) error stop 'figure_test_ui_tabbar: the docs bar is not found'
   endfunction docs_bar

   function ids_hash_in(w, s) result(id)
   !< The ID of a label in a window's root ID scope.
   use figure_ui_hash, only : ui_hash_str
   integer(int32),   intent(in) :: w  !< Window.
   character(len=*), intent(in) :: s  !< Label.
   integer(int32)               :: id !< ID.

   id = ui_hash_str(s, ctx%windows(w)%id)
   endfunction ids_hash_in

   ! the UI

   subroutine script(f)
   !< The windows and tab bars of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   call n_cmp('NewFrame')
   if (f == 50_int32 .or. (f > 50_int32 .and. f <= 58_int32)) nfiles_shown = min(nfiles_shown + 1_int32, 9_int32)
   call h_window('Docs', 10.0_c_float, 40.0_c_float, 330.0_c_float, 200.0_c_float, vb)
   if (vb) call docs_window(f)
   call h_end()
   call h_window('Shrink', 360.0_c_float, 40.0_c_float, 250.0_c_float, 260.0_c_float, vb)
   if (vb) call shrink_window(f)
   call h_end()
   call n_cmp('UI')
   endsubroutine script

   subroutine docs_window(f)
   !< The `docs` bar.
   integer(int32), intent(in) :: f       !< Frame.
   integer(int32)             :: idg, idb, k, b !< IDs (`GetID`, the bar's), counter, the bar.
   logical                    :: ob      !< BeginTabBar's result.
   character(len=8)           :: lab     !< A file's label.
   character(len=32)          :: initial !< A tab's label (its initial logged).

   call h_window_cmp('Docs')
   idg = ui_get_id(ctx, 'docs')
   ob = ui_begin_tab_bar(ctx, 'docs', ior(ior(ImGuiTabBarFlags_Reorderable, ImGuiTabBarFlags_TabListPopupButton), &
                                          ImGuiTabBarFlags_FittingPolicyScroll))
   call h_check_l('BeginTabBar(docs)', ob)
   if (.not. ob) return
   ! the program stops submitting File 2 at frame 180, closing it first
   if (f == 180_int32 .and. nfiles_shown >= 2_int32) then
      call ui_set_tab_item_closed(ctx, 'File 2')
      file_dropped(2) = .true.
   endif
   if (tab_button('?', ImGuiTabItemFlags_Leading)) continue
   do k = 1_int32, 4_int32
      if (f == 36_int32 .and. k == 1_int32) then ! Alpha reopened (it comes back last)
         doc_open_b(1) = .true.
      endif
      if (k == 4_int32) then
         call tab_plain(trim(DOC_NAME(k)), 0_int32)
      elseif (k == 3_int32) then
         call tab_closable_doc(k, ImGuiTabItemFlags_UnsavedDocument)
      else
         call tab_closable_doc(k, 0_int32)
      endif
   enddo
   do k = 1_int32, nfiles_shown
      if (file_dropped(k)) cycle
      write(lab, '(A,I0)') 'File ', k
      call tab_closable_file(k, trim(lab))
   enddo
   if (tab_button('+', ImGuiTabItemFlags_Trailing)) then
      nplus = nplus + 1_int32
      nfiles_shown = min(nfiles_shown + 1_int32, NFILES)
   endif
   call ui_end_tab_bar(ctx)
   b = ui_tab_bar_find_by_id(ctx, idg)
   idb = 0_int32
   if (b > 0_int32) idb = ctx%tab_bars(b)%id
   call h_check_i('docs bar ID', idb)
   call cmp_bar('docs', b)
   if (b > 0_int32) then
      if (ctx%tab_bars(b)%scrolling_anim > 0.0_c_float) nscroll_frames = nscroll_frames + 1_int32
      if (ctx%tab_bars(b)%selected_tab_id /= last_sel_docs) then
         if (sel_log_n < size(sel_log_frame, kind=int32)) then
            sel_log_n = sel_log_n + 1_int32
            sel_log_frame(sel_log_n) = f
            sel_log_label(sel_log_n) = n_label_of(ctx%tab_bars(b)%selected_tab_id)
         endif
         last_sel_docs = ctx%tab_bars(b)%selected_tab_id
      endif
      order_log = ''
      do k = 1_int32, min(ctx%tab_bars(b)%n_tabs, len(order_log, kind=int32))
         initial = n_label_of(ctx%tab_bars(b)%tabs(k)%id)
         order_log(k:k) = initial(1:1)
      enddo
   endif
   endsubroutine docs_window

   subroutine shrink_window(f)
   !< The `shrink` and `mixed` bars (`mixed` begun twice: the second call appends).
   integer(int32), intent(in) :: f      !< Frame.
   integer(int32)             :: idg, k, b, flags, n !< ID, counter, the bar, flags, tabs.
   logical                    :: ob     !< BeginTabBar's result.

   flags = ior(ior(ImGuiTabBarFlags_FittingPolicyShrink, ImGuiTabBarFlags_DrawSelectedOverline), &
               ImGuiTabBarFlags_AutoSelectNewTabs)
   idg = ui_get_id(ctx, 'shrink')
   ob = ui_begin_tab_bar(ctx, 'shrink', flags)
   call h_check_l('BeginTabBar(shrink)', ob)
   if (ob) then
      n = 4_int32
      if (f >= 60_int32) n = 5_int32 ! a tab appearing: auto-selected
      do k = 1_int32, n
         if (k == 4_int32) then
            call ui_set_next_item_width(ctx, 60.0_c_float)
         endif
         if (k == 2_int32 .and. f == 100_int32) then
            call tab_plain(trim(SH_NAME(k)), ImGuiTabItemFlags_SetSelected)
         else
            call tab_plain(trim(SH_NAME(k)), 0_int32)
         endif
      enddo
      call ui_end_tab_bar(ctx)
      b = ui_tab_bar_find_by_id(ctx, idg)
      call cmp_bar('shrink', b)
   endif
   call h_text('Below shrink')
   flags = ImGuiTabBarFlags_NoCloseWithMiddleMouseButton
   idg = ui_get_id(ctx, 'mixed')
   do k = 0_int32, 1_int32
      ob = ui_begin_tab_bar(ctx, 'mixed', flags)
      call h_check_l('BeginTabBar(mixed)', ob)
      if (.not. ob) exit
      if (k == 0_int32) then
         call tab_plain(trim(MX_NAME(1)), ImGuiTabItemFlags_NoTooltip)
         call tab_plain(trim(MX_NAME(2)), 0_int32)
         call tab_plain(trim(MX_NAME(3)), 0_int32)
      else
         call tab_plain(trim(MX_NAME(4)), 0_int32)
         call tab_plain(trim(MX_NAME(5)), 0_int32)
         call tab_plain(trim(MX_NAME(6)), 0_int32)
      endif
      call ui_end_tab_bar(ctx)
      call h_text('After mixed ' // achar(48 + k))
   enddo
   b = ui_tab_bar_find_by_id(ctx, idg)
   call cmp_bar('mixed', b)
   endsubroutine shrink_window

   ! the calls checked

   subroutine tab_plain(label, flags)
   !< `BeginTabItem(label, NULL, flags)`, checked; its contents when visible.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: flags !< Flags.
   logical                      :: rb    !< Result.

   rb = ui_begin_tab_item(ctx, label, flags=flags)
   call after_tab(label, rb)
   endsubroutine tab_plain

   subroutine tab_closable_doc(k, flags)
   !< A document's `BeginTabItem(label, &open, flags)`, checked.
   integer(int32), intent(in) :: k     !< Document.
   integer(int32), intent(in) :: flags !< Flags.
   logical                    :: rb    !< Result.
   logical                    :: was   !< Open before.

   was = doc_open_b(k)
   rb = ui_begin_tab_item(ctx, trim(DOC_NAME(k)), doc_open_b(k), flags)
   call h_check_l(trim(DOC_NAME(k)) // ' open', doc_open_b(k))
   if (was .and. .not. doc_open_b(k)) then
      nclosed = nclosed + 1_int32
      if (iand(flags, ImGuiTabItemFlags_UnsavedDocument) /= 0_int32) then ! the program keeps it (a dialog would ask)
         nunsaved_kept = nunsaved_kept + 1_int32
         doc_open_b(k) = .true.
      endif
   endif
   call after_tab(trim(DOC_NAME(k)), rb)
   endsubroutine tab_closable_doc

   subroutine tab_closable_file(k, label)
   !< A file's `BeginTabItem(label, &open)`, checked.
   integer(int32),   intent(in) :: k     !< File.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: rb    !< Result.
   logical                      :: was   !< Open before.

   was = file_open_b(k)
   rb = ui_begin_tab_item(ctx, label, file_open_b(k))
   call h_check_l(label // ' open', file_open_b(k))
   if (was .and. .not. file_open_b(k)) nclosed = nclosed + 1_int32
   call after_tab(label, rb)
   endsubroutine tab_closable_file

   subroutine after_tab(label, rb)
   !< A tab's result checked, its queries and rect; its contents and `EndTabItem` when visible.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: rb    !< Result.

   call h_check_l('BeginTabItem(' // label // ')', rb)
   call h_status(label)
   call n_note(label)
   if (rb) then
      ntab_true = ntab_true + 1_int32
      call h_text('Contents of ' // label)
      call ui_end_tab_item(ctx)
   endif
   endsubroutine after_tab

   function tab_button(label, flags) result(res)
   !< `TabItemButton(label, flags)`, checked.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: flags !< Flags.
   logical                      :: res   !< Pressed.

   res = ui_tab_item_button(ctx, label, flags)
   call h_pressed(label, res)
   call h_status(label)
   call n_note(label)
   endfunction tab_button

   ! the bars' stored state

   subroutine cmp_bar(name, b)
   !< A bar's stored state checked: the bar's fields and each tab's, in order.
   character(len=*), intent(in) :: name !< Bar.
   integer(int32),   intent(in) :: b    !< The bar (0: none).
   integer(int32)               :: k    !< Counter.
   character(len=48)            :: p    !< Prefix.

   if (b == 0_int32) then
      call h_fail('frame ' // itoa(frame_now) // ' ' // name // ': a bar is missing')
      return
   endif
   nbar_cmp = nbar_cmp + 1_int32
   associate(tb => ctx%tab_bars(b))
   p = name // ' bar'
   call h_check_i(trim(p) // ' flags', tb%flags)
   call h_check_i(trim(p) // ' tabs', tb%n_tabs)
   call h_check_i(trim(p) // ' SelectedTabId', tb%selected_tab_id)
   call h_check_i(trim(p) // ' NextSelectedTabId', tb%next_selected_tab_id)
   call h_check_i(trim(p) // ' NextScrollToTabId', tb%next_scroll_to_tab_id)
   call h_check_i(trim(p) // ' VisibleTabContentsId', tb%visible_tab_contents_id)
   call h_check_i(trim(p) // ' CurrFrameVisible', tb%curr_frame_visible)
   call h_check_i(trim(p) // ' PrevFrameVisible', tb%prev_frame_visible)
   do k = 1_int32, 4_int32
      call h_check_f(trim(p) // ' BarRect', tb%bar_rect(k))
   enddo
   call h_check_f(trim(p) // ' BarRectPrevWidth', tb%bar_rect_prev_width)
   call h_check_f(trim(p) // ' CurrTabsContentsHeight', tb%curr_tabs_contents_height)
   call h_check_f(trim(p) // ' PrevTabsContentsHeight', tb%prev_tabs_contents_height)
   call h_check_f(trim(p) // ' WidthAllTabs', tb%width_all_tabs)
   call h_check_f(trim(p) // ' WidthAllTabsIdeal', tb%width_all_tabs_ideal)
   call h_check_f(trim(p) // ' ScrollingAnim', tb%scrolling_anim)
   call h_check_f(trim(p) // ' ScrollingTarget', tb%scrolling_target)
   call h_check_f(trim(p) // ' ScrollingTargetDistToVisibility', tb%scrolling_target_dist_to_visibility)
   call h_check_f(trim(p) // ' ScrollingSpeed', tb%scrolling_speed)
   call h_check_f(trim(p) // ' ScrollingRectMinX', tb%scrolling_rect_min_x)
   call h_check_f(trim(p) // ' ScrollingRectMaxX', tb%scrolling_rect_max_x)
   call h_check_f(trim(p) // ' SeparatorMinX', tb%separator_min_x)
   call h_check_f(trim(p) // ' SeparatorMaxX', tb%separator_max_x)
   call h_check_i(trim(p) // ' ReorderRequestTabId', tb%reorder_request_tab_id)
   call h_check_i(trim(p) // ' BeginCount', tb%begin_count)
   call h_check_l(trim(p) // ' WantLayout', tb%want_layout)
   call h_check_l(trim(p) // ' VisibleTabWasSubmitted', tb%visible_tab_was_submitted)
   call h_check_l(trim(p) // ' TabsAddedNew', tb%tabs_added_new)
   call h_check_l(trim(p) // ' ScrollButtonEnabled', tb%scroll_button_enabled)
   call h_check_i(trim(p) // ' TabsActiveCount', tb%tabs_active_count)
   call h_check_i(trim(p) // ' LastTabItemIdx', tb%last_tab_item_idx - 1_int32)
   call h_check_f(trim(p) // ' ItemSpacingY', tb%item_spacing_y)
   call h_check_f(trim(p) // ' BackupCursorPos.x', tb%backup_cursor_pos(1))
   call h_check_f(trim(p) // ' BackupCursorPos.y', tb%backup_cursor_pos(2))
   call h_check_i(trim(p) // ' TabsNames size', tb%names_len) ! size()
   do k = 1_int32, tb%n_tabs
      ntab_cmp = ntab_cmp + 1_int32
      write(p, '(2A,I0)') name, ' tab ', k
      associate(t => tb%tabs(k))
      call h_check_i(trim(p) // ' ID', t%id)
      call h_check_i(trim(p) // ' Flags', t%flags)
      call h_check_i(trim(p) // ' LastFrameVisible', t%last_frame_visible)
      call h_check_i(trim(p) // ' LastFrameSelected', t%last_frame_selected)
      call h_check_f(trim(p) // ' Offset', t%offset)
      call h_check_f(trim(p) // ' Width', t%width)
      call h_check_f(trim(p) // ' ContentWidth', t%content_width)
      call h_check_f(trim(p) // ' RequestedWidth', t%requested_width)
      call h_check_i(trim(p) // ' NameOffset', t%name_offset)
      call h_check_i(trim(p) // ' BeginOrder', t%begin_order)
      call h_check_i(trim(p) // ' IndexDuringLayout', t%index_during_layout)
      call h_check_l(trim(p) // ' WantClose', t%want_close)
      call h_check_l(trim(p) // ' ContentsIsVisible', t%contents_is_visible)
      if (t%width < t%content_width) nshrunk = nshrunk + 1_int32
      endassociate
   enddo
   endassociate
   endsubroutine cmp_bar
endmodule figure_test_ui_tabbar_state

program figure_test_ui_tabbar
!< figure_test_ui_tabbar, the Fortran core's tab bars, recorded: tabs, tab buttons, closing, reordering, fitting,
!< scrolling, the list popup, the keyboard.
!<
!< szaghi/figure#15 P24, P27 (K12): see figure_test_ui_tabbar_state.
use figure_test_ui_tabbar_state, only : run

implicit none

call run()
endprogram figure_test_ui_tabbar
