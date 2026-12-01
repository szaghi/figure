!< figure_test_ui_tabbar_state, figure_test_ui_tabbar's UI, events and checks.
module figure_test_ui_tabbar_state
!< figure_test_ui_tabbar_state, figure_test_ui_tabbar's UI, events and checks.
!<
!< szaghi/figure#15 P24, Implementation B's tab bars (figure_ui_tabbar) against Dear ImGui's (figure_ui_pop_harness and
!< figure_ui_nav_harness: the same UI on both sides, the frames' draw lists to the bit, the pictures at 0 pixels over
!< threshold 2). The UI: a window `Docs` with the tab bar `docs` (`Reorderable`, `TabListPopupButton`,
!< `FittingPolicyScroll`): the tab button `?` (leading), the tabs `Alpha`, `Beta` and `Gamma` with close buttons
!< (`Gamma` an unsaved document), `Delta` without, the files `File 1`...`File 9` added one per frame, the tab button `+`
!< (trailing) adding a file; a window `Shrink` with the bars `shrink` (`FittingPolicyShrink`, `DrawSelectedOverline`,
!< `AutoSelectNewTabs`, a tab of a width set by `SetNextItemWidth`, a tab selected by `SetSelected`) and `mixed` (the
!< default fitting, `NoCloseWithMiddleMouseButton`, `NoTooltip` on one tab, a second `BeginTabBar` of the same bar
!< appending to it).
!<
!< The scripted input: clicks select tabs (on the press), a close button closes a tab (`p_open` cleared; the unsaved
!< document's only selects it and the program keeps it), the middle button closes a hovered tab, a closed tab reopened
!< comes back last, a drag reorders `Delta` across two tabs (then a slow one, two pixels a frame, across its
!< neighbour's spacing), the files overflow the bar (the scroll arrows; `##>` clicked,
!< then held), the wheel scrolls the bar, the list popup `##v` selects a tab, a right click selects, the keyboard (a
!< click focuses a tab, the arrows move along the bar, Space and Enter select), `SetTabItemClosed` removes a file the
!< program stops submitting, the tab button `+` adds one, the tooltip of a clipped label, the bars shrunk and scrolled.
!<
!< Compared on each frame: every `BeginTabItem` and `TabItemButton` result and `p_open`, the item queries and rect after
!< each, the bars' stored state after each `EndTabBar` (Dear ImGui's `ImGuiTabBar` and its `ImGuiTabItem`s read through
!< bind(C) types of imgui_internal.h's layout: the selected, next selected, visible tab IDs, the frames seen, the bar's
!< rect, the widths, the scrolling's animation, target and speed, the scrolling rect, the separator, the reorder
!< request, the flags; per tab in order its ID, flags, offset, width, content and requested widths, frames, orders,
!< name offset, close and visibility states), the navigation state (figure_ui_nav_harness's `n_cmp`).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, c_int16_t, &
                                        c_int32_t, c_loc, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_cimgui, only : igBeginTabBar, igEndTabBar, igBeginTabItem, igEndTabItem, igTabItemButton, igSetTabItemClosed, &
                          igSetNextItemWidth, igGetID_Str, igGetFrameCount
use figure_cimgui_enums, only : ImGuiTabBarFlags_Reorderable, ImGuiTabBarFlags_TabListPopupButton,                    &
                                ImGuiTabBarFlags_FittingPolicyScroll, ImGuiTabBarFlags_FittingPolicyShrink,           &
                                ImGuiTabBarFlags_DrawSelectedOverline, ImGuiTabBarFlags_AutoSelectNewTabs,            &
                                ImGuiTabBarFlags_NoCloseWithMiddleMouseButton, ImGuiTabItemFlags_UnsavedDocument,     &
                                ImGuiTabItemFlags_Leading, ImGuiTabItemFlags_Trailing, ImGuiTabItemFlags_SetSelected, &
                                ImGuiTabItemFlags_NoTooltip, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_Space,  &
                                ImGuiKey_Enter
use figure_ui_layout, only : ui_set_next_item_width
use figure_ui_tabbar, only : ui_begin_tab_bar, ui_end_tab_bar, ui_begin_tab_item, ui_end_tab_item, ui_tab_item_button, &
                             ui_set_tab_item_closed, ui_tab_bar_find_by_id
use figure_ui_tabbar_data, only : ui_tab_bar
use figure_ui_nav_harness
use figure_ui_pop_harness

implicit none
private
public :: run

type, bind(C) :: dear_tab_item
   !< `ImGuiTabItem` (imgui_internal.h, 1.93).
   integer(c_int32_t) :: id, flags                        !< ID, Flags.
   type(c_ptr)        :: window                           !< Window.
   integer(c_int)     :: last_frame_visible, last_frame_selected !< LastFrameVisible, LastFrameSelected.
   real(c_float)      :: offset, width, content_width, requested_width !< Offset, Width, ContentWidth, RequestedWidth.
   integer(c_int32_t) :: name_offset                      !< NameOffset.
   integer(c_int16_t) :: begin_order, index_during_layout !< BeginOrder, IndexDuringLayout.
   logical(c_bool)    :: want_close, contents_is_visible  !< WantClose, ContentsIsVisible.
endtype dear_tab_item

type, bind(C) :: dear_tab_bar
   !< `ImGuiTabBar` (imgui_internal.h, 1.93).
   type(c_ptr)        :: window                           !< Window.
   integer(c_int)     :: tabs_size, tabs_capacity         !< Tabs (ImVector).
   type(c_ptr)        :: tabs_data                        !< ...
   integer(c_int)     :: flags                            !< Flags.
   integer(c_int32_t) :: id, selected_tab_id, next_selected_tab_id, next_scroll_to_tab_id, visible_tab_contents_id !< ..
   integer(c_int)     :: curr_frame_visible, prev_frame_visible !< CurrFrameVisible, PrevFrameVisible.
   real(c_float)      :: bar_rect(4), bar_rect_prev_width, curr_tabs_contents_height, prev_tabs_contents_height !< ...
   real(c_float)      :: width_all_tabs, width_all_tabs_ideal, scrolling_anim, scrolling_target !< ...
   real(c_float)      :: scrolling_target_dist_to_visibility, scrolling_speed, scrolling_rect_min_x !< ...
   real(c_float)      :: scrolling_rect_max_x, separator_min_x, separator_max_x !< ...
   integer(c_int32_t) :: reorder_request_tab_id           !< ReorderRequestTabId.
   integer(c_int16_t) :: reorder_request_offset           !< ReorderRequestOffset.
   integer(c_int8_t)  :: begin_count                      !< BeginCount.
   logical(c_bool)    :: want_layout, visible_tab_was_submitted, last_tab_item_contents_appearing, tabs_added_new !< ...
   logical(c_bool)    :: scroll_button_enabled            !< ScrollButtonEnabled.
   integer(c_int16_t) :: tabs_active_count, last_tab_item_idx !< TabsActiveCount, LastTabItemIdx.
   real(c_float)      :: item_spacing_y, frame_padding(2), backup_cursor_pos(2) !< ...
   integer(c_int)     :: names_size, names_capacity       !< TabsNames (ImVector<char>).
   type(c_ptr)        :: names_data                       !< ...
endtype dear_tab_bar

interface
   function igTabBarFindByID(id) result(res) bind(C, name='igTabBarFindByID')
   !< ImGui::TabBarFindByID(ImGuiID), imgui_internal.h.
   import :: c_int32_t, c_ptr
   implicit none
   integer(c_int32_t), value :: id  !< ID.
   type(c_ptr)               :: res !< `ImGuiTabBar*`.
   endfunction igTabBarFindByID
endinterface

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
logical(c_bool), target :: doc_open_g(4) = .true. !< Dear ImGui's `p_open` of the documents.
logical                 :: doc_open_b(4) = .true. !< B's.
logical(c_bool), target :: file_open_g(NFILES) = .true. !< Dear ImGui's `p_open` of the files.
logical                 :: file_open_b(NFILES) = .true. !< B's.
integer(int32)          :: nfiles_shown = 0_int32  !< Files submitted (both).
logical                 :: file_dropped(NFILES) = .false. !< Files the program stopped submitting.
integer(int32)          :: ntab_true = 0_int32     !< Tabs returning true (both agreeing).
integer(int32)          :: nbar_cmp = 0_int32      !< Bar states compared.
integer(int32)          :: ntab_cmp = 0_int32      !< Tab states compared.
integer(int32)          :: nscroll_frames = 0_int32 !< Frames with the `docs` bar scrolled (both agreeing).
integer(int32)          :: nshrunk = 0_int32       !< Tab widths below their content width (both agreeing).
integer(int32)          :: nclosed = 0_int32       !< Closes by a button (both agreeing).
integer(int32)          :: nplus = 0_int32         !< Presses of `+` (both agreeing).
integer(int32)          :: nunsaved_kept = 0_int32 !< Closes of the unsaved document refused by the program.
integer(int32)          :: sel_log_n = 0_int32     !< Selection changes logged.
integer(int32)          :: sel_log_frame(64) = 0_int32 !< ... frame.
character(len=16)       :: sel_log_label(64) = ''  !< ... the tab selected.
integer(int32)          :: last_sel_docs = 0_int32 !< `docs`' selected tab ID last frame.
character(len=16)       :: last_visible_docs = ''  !< `docs`' tab whose contents were visible.
character(len=64)       :: order_log = ''          !< `docs`' tab order at the end (labels' first letters).
integer(int32)          :: dear_frame0 = 0_int32   !< Dear ImGui's frame count minus B's.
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
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_tabbar: tabs visible ', ntab_true, ', bar states compared ', &
      nbar_cmp, ', tab states compared ', ntab_cmp, ', navigation states compared ', nnav_cmp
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
   !< The windows and tab bars of frame `f`, on both sides.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.

   dear_frame0 = int(igGetFrameCount(), int32) - ctx%frame_count
   call n_cmp('NewFrame')
   if (f == 50_int32 .or. (f > 50_int32 .and. f <= 58_int32)) nfiles_shown = min(nfiles_shown + 1_int32, 9_int32)
   call h_both_window('Docs', 10.0_c_float, 40.0_c_float, 330.0_c_float, 200.0_c_float, vg, vb)
   if (vb) call docs_window(f)
   call h_both_end()
   call h_both_window('Shrink', 360.0_c_float, 40.0_c_float, 250.0_c_float, 260.0_c_float, vg, vb)
   if (vb) call shrink_window(f)
   call h_both_end()
   call n_cmp('UI')
   endsubroutine script

   subroutine docs_window(f)
   !< The `docs` bar.
   integer(int32), intent(in) :: f       !< Frame.
   integer(int32)             :: idg, idb, k, b !< IDs, counter, B's bar.
   logical                    :: og, ob  !< BeginTabBar's results.
   character(len=8)           :: lab     !< A file's label.
   character(len=32)          :: initial !< A tab's label (its initial logged).
   type(c_ptr)                :: pbar    !< Dear ImGui's bar.

   call h_window_cmp('Docs')
   idg = int(igGetID_Str('docs' // c_null_char), int32)
   og = logical(igBeginTabBar('docs' // c_null_char, int(ior(ior(ImGuiTabBarFlags_Reorderable, &
                ImGuiTabBarFlags_TabListPopupButton), ImGuiTabBarFlags_FittingPolicyScroll), c_int)))
   ob = ui_begin_tab_bar(ctx, 'docs', ior(ior(ImGuiTabBarFlags_Reorderable, ImGuiTabBarFlags_TabListPopupButton), &
                                          ImGuiTabBarFlags_FittingPolicyScroll))
   call diverged('BeginTabBar(docs)', og, ob)
   if (.not. ob) return
   ! the program stops submitting File 2 at frame 180, closing it first
   if (f == 180_int32 .and. nfiles_shown >= 2_int32) then
      call igSetTabItemClosed('File 2' // c_null_char)
      call ui_set_tab_item_closed(ctx, 'File 2')
      file_dropped(2) = .true.
   endif
   if (tab_button('?', ImGuiTabItemFlags_Leading)) continue
   do k = 1_int32, 4_int32
      if (f == 36_int32 .and. k == 1_int32) then ! Alpha reopened (it comes back last)
         doc_open_g(1) = .true.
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
   call igEndTabBar()
   call ui_end_tab_bar(ctx)
   b = ui_tab_bar_find_by_id(ctx, int(idg, int32))
   idb = 0_int32
   if (b > 0_int32) idb = ctx%tab_bars(b)%id
   call h_check_i('docs bar ID', idg, idb)
   pbar = igTabBarFindByID(int(idg, c_int32_t))
   call cmp_bar('docs', pbar, b)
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
   integer(int32)             :: idg, k, b, flags, n !< ID, counter, B's bar, flags, tabs.
   logical                    :: og, ob !< BeginTabBar's results.

   flags = ior(ior(ImGuiTabBarFlags_FittingPolicyShrink, ImGuiTabBarFlags_DrawSelectedOverline), &
               ImGuiTabBarFlags_AutoSelectNewTabs)
   idg = int(igGetID_Str('shrink' // c_null_char), int32)
   og = logical(igBeginTabBar('shrink' // c_null_char, int(flags, c_int)))
   ob = ui_begin_tab_bar(ctx, 'shrink', flags)
   call diverged('BeginTabBar(shrink)', og, ob)
   if (ob) then
      n = 4_int32
      if (f >= 60_int32) n = 5_int32 ! a tab appearing: auto-selected
      do k = 1_int32, n
         if (k == 4_int32) then
            call igSetNextItemWidth(60.0_c_float)
            call ui_set_next_item_width(ctx, 60.0_c_float)
         endif
         if (k == 2_int32 .and. f == 100_int32) then
            call tab_plain(trim(SH_NAME(k)), ImGuiTabItemFlags_SetSelected)
         else
            call tab_plain(trim(SH_NAME(k)), 0_int32)
         endif
      enddo
      call igEndTabBar()
      call ui_end_tab_bar(ctx)
      b = ui_tab_bar_find_by_id(ctx, idg)
      call cmp_bar('shrink', igTabBarFindByID(int(idg, c_int32_t)), b)
   endif
   call h_both_text('Below shrink')
   flags = ImGuiTabBarFlags_NoCloseWithMiddleMouseButton
   idg = int(igGetID_Str('mixed' // c_null_char), int32)
   do k = 0_int32, 1_int32
      og = logical(igBeginTabBar('mixed' // c_null_char, int(flags, c_int)))
      ob = ui_begin_tab_bar(ctx, 'mixed', flags)
      call diverged('BeginTabBar(mixed)', og, ob)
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
      call igEndTabBar()
      call ui_end_tab_bar(ctx)
      call h_both_text('After mixed ' // achar(48 + k))
   enddo
   b = ui_tab_bar_find_by_id(ctx, idg)
   call cmp_bar('mixed', igTabBarFindByID(int(idg, c_int32_t)), b)
   endsubroutine shrink_window

   ! the same calls on both sides

   subroutine tab_plain(label, flags)
   !< `BeginTabItem(label, NULL, flags)` on both sides, compared; its contents when visible.
   character(len=*), intent(in) :: label  !< Label.
   integer(int32),   intent(in) :: flags  !< Flags.
   logical                      :: rg, rb !< Results.

   rg = logical(igBeginTabItem(label // c_null_char, c_null_ptr, int(flags, c_int)))
   rb = ui_begin_tab_item(ctx, label, flags=flags)
   call after_tab(label, rg, rb)
   endsubroutine tab_plain

   subroutine tab_closable_doc(k, flags)
   !< A document's `BeginTabItem(label, &open, flags)` on both sides, compared.
   integer(int32), intent(in) :: k      !< Document.
   integer(int32), intent(in) :: flags  !< Flags.
   logical                    :: rg, rb !< Results.
   logical                    :: was    !< Open before.

   was = doc_open_b(k)
   rg = logical(igBeginTabItem(trim(DOC_NAME(k)) // c_null_char, c_loc(doc_open_g(k)), int(flags, c_int)))
   rb = ui_begin_tab_item(ctx, trim(DOC_NAME(k)), doc_open_b(k), flags)
   call h_check_l(trim(DOC_NAME(k)) // ' open', logical(doc_open_g(k)), doc_open_b(k))
   if (was .and. .not. doc_open_b(k) .and. .not. logical(doc_open_g(k))) then
      nclosed = nclosed + 1_int32
      if (iand(flags, ImGuiTabItemFlags_UnsavedDocument) /= 0_int32) then ! the program keeps it (a dialog would ask)
         nunsaved_kept = nunsaved_kept + 1_int32
         doc_open_g(k) = .true.
         doc_open_b(k) = .true.
      endif
   endif
   doc_open_b(k) = logical(doc_open_g(k))
   call after_tab(trim(DOC_NAME(k)), rg, rb)
   endsubroutine tab_closable_doc

   subroutine tab_closable_file(k, label)
   !< A file's `BeginTabItem(label, &open)` on both sides, compared.
   integer(int32),   intent(in) :: k      !< File.
   character(len=*), intent(in) :: label  !< Label.
   logical                      :: rg, rb !< Results.
   logical                      :: was    !< Open before.

   was = file_open_b(k)
   rg = logical(igBeginTabItem(label // c_null_char, c_loc(file_open_g(k)), 0_c_int))
   rb = ui_begin_tab_item(ctx, label, file_open_b(k))
   call h_check_l(label // ' open', logical(file_open_g(k)), file_open_b(k))
   if (was .and. .not. file_open_b(k)) nclosed = nclosed + 1_int32
   file_open_b(k) = logical(file_open_g(k))
   call after_tab(label, rg, rb)
   endsubroutine tab_closable_file

   subroutine after_tab(label, rg, rb)
   !< A tab's results compared, its queries and rect; its contents and `EndTabItem` when visible.
   character(len=*), intent(in) :: label  !< Label.
   logical,          intent(in) :: rg, rb !< Results.

   call diverged('BeginTabItem(' // label // ')', rg, rb)
   call h_status(label)
   call n_note(label)
   if (rb) then
      ntab_true = ntab_true + 1_int32
      call h_both_text('Contents of ' // label)
      call igEndTabItem()
      call ui_end_tab_item(ctx)
   endif
   endsubroutine after_tab

   function tab_button(label, flags) result(res)
   !< `TabItemButton(label, flags)` on both sides, compared.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: flags !< Flags.
   logical                      :: res   !< Pressed (both).
   logical                      :: pg, pb !< Results.

   pg = logical(igTabItemButton(label // c_null_char, int(flags, c_int)))
   pb = ui_tab_item_button(ctx, label, flags)
   call h_pressed(label, pg, pb)
   call h_status(label)
   call n_note(label)
   res = pg .and. pb
   endfunction tab_button

   subroutine diverged(what, og, ob)
   !< Two Begin results compared: the run stops when they differ (the next calls would not pair).
   character(len=*), intent(in) :: what   !< What.
   logical,          intent(in) :: og, ob !< Dear ImGui's, B's.

   if (og .eqv. ob) return
   call h_fail('frame ' // itoa(frame_now) // ' ' // what // ' differs (Dear ' // merge('T', 'F', og) // ')')
   error stop 'figure_test_ui_tabbar: the tab bars diverged'
   endsubroutine diverged

   ! the bars' stored state

   subroutine cmp_bar(name, pbar, b)
   !< Dear ImGui's `ImGuiTabBar` against B's bar: the bar's fields and each tab's, in order.
   character(len=*), intent(in) :: name !< Bar.
   type(c_ptr),      intent(in) :: pbar !< Dear ImGui's bar.
   integer(int32),   intent(in) :: b    !< B's bar (0: none).
   type(dear_tab_bar),  pointer :: g    !< Dear ImGui's bar.
   type(dear_tab_item), pointer :: gt(:) !< Its tabs.
   integer(int32)               :: k    !< Counter.
   character(len=48)            :: p    !< Prefix.

   if (.not. c_associated(pbar) .or. b == 0_int32) then
      call h_fail('frame ' // itoa(frame_now) // ' ' // name // ': a bar is missing')
      return
   endif
   call c_f_pointer(pbar, g)
   nbar_cmp = nbar_cmp + 1_int32
   associate(tb => ctx%tab_bars(b))
   p = name // ' bar'
   call h_check_i(trim(p) // ' flags', int(g%flags, int32), tb%flags)
   call h_check_i(trim(p) // ' tabs', int(g%tabs_size, int32), tb%n_tabs)
   call h_check_i(trim(p) // ' SelectedTabId', int(g%selected_tab_id, int32), tb%selected_tab_id)
   call h_check_i(trim(p) // ' NextSelectedTabId', int(g%next_selected_tab_id, int32), tb%next_selected_tab_id)
   call h_check_i(trim(p) // ' NextScrollToTabId', int(g%next_scroll_to_tab_id, int32), tb%next_scroll_to_tab_id)
   call h_check_i(trim(p) // ' VisibleTabContentsId', int(g%visible_tab_contents_id, int32), tb%visible_tab_contents_id)
   call h_check_i(trim(p) // ' CurrFrameVisible', rel(int(g%curr_frame_visible, int32)), tb%curr_frame_visible)
   call h_check_i(trim(p) // ' PrevFrameVisible', rel(int(g%prev_frame_visible, int32)), tb%prev_frame_visible)
   do k = 1_int32, 4_int32
      call h_check_f(trim(p) // ' BarRect', g%bar_rect(k), tb%bar_rect(k))
   enddo
   call h_check_f(trim(p) // ' BarRectPrevWidth', g%bar_rect_prev_width, tb%bar_rect_prev_width)
   call h_check_f(trim(p) // ' CurrTabsContentsHeight', g%curr_tabs_contents_height, tb%curr_tabs_contents_height)
   call h_check_f(trim(p) // ' PrevTabsContentsHeight', g%prev_tabs_contents_height, tb%prev_tabs_contents_height)
   call h_check_f(trim(p) // ' WidthAllTabs', g%width_all_tabs, tb%width_all_tabs)
   call h_check_f(trim(p) // ' WidthAllTabsIdeal', g%width_all_tabs_ideal, tb%width_all_tabs_ideal)
   call h_check_f(trim(p) // ' ScrollingAnim', g%scrolling_anim, tb%scrolling_anim)
   call h_check_f(trim(p) // ' ScrollingTarget', g%scrolling_target, tb%scrolling_target)
   call h_check_f(trim(p) // ' ScrollingTargetDistToVisibility', g%scrolling_target_dist_to_visibility, &
                  tb%scrolling_target_dist_to_visibility)
   call h_check_f(trim(p) // ' ScrollingSpeed', g%scrolling_speed, tb%scrolling_speed)
   call h_check_f(trim(p) // ' ScrollingRectMinX', g%scrolling_rect_min_x, tb%scrolling_rect_min_x)
   call h_check_f(trim(p) // ' ScrollingRectMaxX', g%scrolling_rect_max_x, tb%scrolling_rect_max_x)
   call h_check_f(trim(p) // ' SeparatorMinX', g%separator_min_x, tb%separator_min_x)
   call h_check_f(trim(p) // ' SeparatorMaxX', g%separator_max_x, tb%separator_max_x)
   call h_check_i(trim(p) // ' ReorderRequestTabId', int(g%reorder_request_tab_id, int32), tb%reorder_request_tab_id)
   call h_check_i(trim(p) // ' BeginCount', int(g%begin_count, int32), tb%begin_count)
   call h_check_l(trim(p) // ' WantLayout', logical(g%want_layout), tb%want_layout)
   call h_check_l(trim(p) // ' VisibleTabWasSubmitted', logical(g%visible_tab_was_submitted), tb%visible_tab_was_submitted)
   call h_check_l(trim(p) // ' TabsAddedNew', logical(g%tabs_added_new), tb%tabs_added_new)
   call h_check_l(trim(p) // ' ScrollButtonEnabled', logical(g%scroll_button_enabled), tb%scroll_button_enabled)
   call h_check_i(trim(p) // ' TabsActiveCount', int(g%tabs_active_count, int32), tb%tabs_active_count)
   call h_check_i(trim(p) // ' LastTabItemIdx', int(g%last_tab_item_idx, int32), tb%last_tab_item_idx - 1_int32)
   call h_check_f(trim(p) // ' ItemSpacingY', g%item_spacing_y, tb%item_spacing_y)
   call h_check_f(trim(p) // ' BackupCursorPos.x', g%backup_cursor_pos(1), tb%backup_cursor_pos(1))
   call h_check_f(trim(p) // ' BackupCursorPos.y', g%backup_cursor_pos(2), tb%backup_cursor_pos(2))
   call h_check_i(trim(p) // ' TabsNames size', max(int(g%names_size, int32) - 1_int32, 0_int32), tb%names_len) ! size()
   if (g%tabs_size /= tb%n_tabs) then
      call dump_tabs(name, g, b)
   else
      call c_f_pointer(g%tabs_data, gt, [g%tabs_size])
      do k = 1_int32, tb%n_tabs
         ntab_cmp = ntab_cmp + 1_int32
         write(p, '(2A,I0)') name, ' tab ', k
         associate(t => tb%tabs(k))
         call h_check_i(trim(p) // ' ID', int(gt(k)%id, int32), t%id)
         call h_check_i(trim(p) // ' Flags', int(gt(k)%flags, int32), t%flags)
         call h_check_i(trim(p) // ' LastFrameVisible', rel(int(gt(k)%last_frame_visible, int32)), t%last_frame_visible)
         call h_check_i(trim(p) // ' LastFrameSelected', rel(int(gt(k)%last_frame_selected, int32)), t%last_frame_selected)
         call h_check_f(trim(p) // ' Offset', gt(k)%offset, t%offset)
         call h_check_f(trim(p) // ' Width', gt(k)%width, t%width)
         call h_check_f(trim(p) // ' ContentWidth', gt(k)%content_width, t%content_width)
         call h_check_f(trim(p) // ' RequestedWidth', gt(k)%requested_width, t%requested_width)
         call h_check_i(trim(p) // ' NameOffset', int(gt(k)%name_offset, int32), t%name_offset)
         call h_check_i(trim(p) // ' BeginOrder', int(gt(k)%begin_order, int32), t%begin_order)
         call h_check_i(trim(p) // ' IndexDuringLayout', int(gt(k)%index_during_layout, int32), t%index_during_layout)
         call h_check_l(trim(p) // ' WantClose', logical(gt(k)%want_close), t%want_close)
         call h_check_l(trim(p) // ' ContentsIsVisible', logical(gt(k)%contents_is_visible), t%contents_is_visible)
         if (t%width < t%content_width) nshrunk = nshrunk + 1_int32
         endassociate
      enddo
   endif
   endassociate
   endsubroutine cmp_bar

   subroutine dump_tabs(name, g, b)
   !< The tabs' IDs of both bars printed (their counts differ).
   character(len=*),   intent(in) :: name !< Bar.
   type(dear_tab_bar), intent(in) :: g    !< Dear ImGui's bar.
   integer(int32),     intent(in) :: b    !< B's bar.
   type(dear_tab_item), pointer   :: gt(:) !< Its tabs.
   integer(int32)                 :: k    !< Counter.

   call c_f_pointer(g%tabs_data, gt, [g%tabs_size])
   write(output_unit, '(3A)', advance='no') '   ', name, ' Dear tabs:'
   do k = 1_int32, int(g%tabs_size, int32)
      write(output_unit, '(1X,A)', advance='no') trim(n_label_of(int(gt(k)%id, int32)))
   enddo
   write(output_unit, '(A)', advance='no') '; B tabs:'
   do k = 1_int32, ctx%tab_bars(b)%n_tabs
      write(output_unit, '(1X,A)', advance='no') trim(n_label_of(ctx%tab_bars(b)%tabs(k)%id))
   enddo
   write(output_unit, '(A)') ''
   endsubroutine dump_tabs

   pure function rel(dear_frame) result(v)
   !< A frame number of Dear ImGui's as B's (Dear ImGui ran frames before B's first; -1 kept).
   integer(int32), intent(in) :: dear_frame !< Dear ImGui's frame.
   integer(int32)             :: v          !< B's.

   v = dear_frame
   if (dear_frame >= 0_int32) v = dear_frame - dear_frame0
   endfunction rel
endmodule figure_test_ui_tabbar_state

program figure_test_ui_tabbar
!< figure_test_ui_tabbar, the Fortran core's tab bars against Dear ImGui's: tabs, tab buttons, closing, reordering,
!< fitting, scrolling, the list popup, the keyboard.
!<
!< szaghi/figure#15 P24: see figure_test_ui_tabbar_state.
use figure_test_ui_tabbar_state, only : run

implicit none

call run()
endprogram figure_test_ui_tabbar
