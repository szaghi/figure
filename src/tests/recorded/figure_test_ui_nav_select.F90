!< figure_test_ui_nav_select_state, figure_test_ui_nav_select's UI, key sequences and checks.
module figure_test_ui_nav_select_state
!< figure_test_ui_nav_select_state, figure_test_ui_nav_select's UI, key sequences and checks.
!<
!< szaghi/figure#15 P23, P27 (K12): implementation B's keyboard navigation of multi-selections, checked against the
!< values recorded from B where it equalled Dear ImGui's (figure_ui_pop_harness, figure_test_expect: the frames' draw
!< lists to the bit, the last picture at 0 pixels over threshold 2; figure_ui_nav_harness: the navigation's state). Two
!< windows, each a multi-selection through FIGURE's glue (figure_ui_multiselect's `ui_fig_multi_select_*`, the port of
!< native/figure_select.cpp's `fig_multi_select_begin`, `_item`, `_end`): `List`, ten selectables (`ClearOnEscape`);
!< `Grid`, twelve selectables four per row (`NavWrapX`).
!<
!< The scripted keys: Down from nothing (the first item selected), Down (the selection follows the focus), Shift+Down
!< twice (a range from the source), Ctrl+Down (the focus moves, the selection kept), Space (the focused item alone),
!< Ctrl+Space (toggled), Shift+Up, Ctrl+A (all), Escape (cleared), Enter, Home and End with Shift; in the grid Right
!< across a row's end (wrapping to the next row), Shift+Right, Left at a row's start (back to the previous row), Down,
!< Ctrl+A.
!<
!< Checked on each frame: the navigation's state, the glue's statuses and range sources, the selection flags after
!< Begin and after End, every selectable's result, queries and rect.
use, intrinsic :: iso_c_binding, only : c_bool, c_float
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_cimgui_enums, only : ImGuiKey_Space, ImGuiKey_Enter, ImGuiKey_Escape, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, &
                                ImGuiKey_UpArrow, ImGuiKey_DownArrow, ImGuiKey_Home, ImGuiKey_End, ImGuiKey_LeftCtrl,   &
                                ImGuiKey_LeftShift, ImGuiKey_A, ImGuiMod_Ctrl, ImGuiMod_Shift,                          &
                                ImGuiMultiSelectFlags_ClearOnEscape, ImGuiMultiSelectFlags_NavWrapX
use figure_test_expect, only : expect
use figure_ui_multiselect, only : ui_fig_multi_select_begin, ui_fig_multi_select_end, ui_fig_multi_select_item
use figure_ui_nav_harness
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 200_int32  !< Frames.
integer(int32), parameter :: NL = 10_int32   !< The list's items.
integer(int32), parameter :: NG = 12_int32   !< The grid's items.
logical(c_bool)          :: lb(NL) = .false. !< The list's selection.
logical(c_bool)          :: gb(NG) = .false. !< The grid's selection.
integer(int32)           :: nsel_frames = 0_int32 !< Frames with items selected.
integer(int32)           :: max_sel = 0_int32 !< Most items selected at once.
character(len=2048)      :: history = ''     !< The list's selection after each change (frame:items, A the first).

contains
   subroutine run()
   !< The test.
   logical :: ok !< Passed.

   call script_keys()
   call h_run('figure_test_ui_nav_select', NF, inject, script)
   write(output_unit, '(2A)') 'figure_test_ui_nav_select: focused items in order:', trim(n_path())
   write(output_unit, '(2A)') 'figure_test_ui_nav_select: selections (frame:items):', trim(history)
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_nav_select: navigation states checked ', nnav_cmp, &
      ', frames with the cursor ', ncursor, ', with items selected ', nsel_frames, ', most selected ', max_sel
   ok = h_summary_line(NF) .and. nnav_cmp >= 2_int32 * (NF - 2_int32) .and. ncursor > 80_int32 .and. &
        nsel_frames > 60_int32 .and. max_sel >= NL .and. nfocus_changes >= 15_int32
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine script_keys()
   !< The key sequences (see the module's documentation).

   call n_tap(8_int32, ImGuiKey_DownArrow)
   call n_tap(12_int32, ImGuiKey_DownArrow)
   call n_mod_tap(16_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_DownArrow)
   call n_mod_tap(22_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_DownArrow)
   call n_mod_tap(28_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_DownArrow)
   call n_tap(34_int32, ImGuiKey_Space)
   call n_mod_tap(38_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_DownArrow)
   call n_mod_tap(44_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_Space)
   call n_mod_tap(50_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_UpArrow)
   call n_mod_tap(56_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_A)
   call n_tap(62_int32, ImGuiKey_Escape)
   call n_tap(66_int32, ImGuiKey_Enter)
   call n_mod_tap(70_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_End)
   call n_mod_tap(76_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_Home)
   call n_tap(82_int32, ImGuiKey_End)
   ! the grid (focused by a click at frame 90)
   call n_tap(96_int32, ImGuiKey_RightArrow)
   call n_tap(100_int32, ImGuiKey_RightArrow)
   call n_tap(104_int32, ImGuiKey_RightArrow)
   call n_tap(108_int32, ImGuiKey_RightArrow)
   call n_mod_tap(112_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_RightArrow)
   call n_tap(118_int32, ImGuiKey_LeftArrow)
   call n_tap(122_int32, ImGuiKey_LeftArrow)
   call n_tap(126_int32, ImGuiKey_DownArrow)
   call n_mod_tap(130_int32, ImGuiKey_LeftShift, ImGuiMod_Shift, ImGuiKey_LeftArrow)
   call n_mod_tap(136_int32, ImGuiKey_LeftCtrl, ImGuiMod_Ctrl, ImGuiKey_A)
   call n_tap(142_int32, ImGuiKey_UpArrow)
   call n_tap(146_int32, ImGuiKey_Space)
   call n_tap(150_int32, ImGuiKey_Escape)
   call n_tap(156_int32, ImGuiKey_Escape)
   endsubroutine script_keys

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   if (f == 4_int32) call h_aim('List text', fx=2.0_c_float) ! the window's void: List focused
   if (f == 90_int32) call h_aim('Grid text', fx=2.0_c_float) ! Grid focused
   if (f == 4_int32 .or. f == 90_int32) call h_btn(0_int32, .true.)
   if (f == 5_int32 .or. f == 91_int32) call h_btn(0_int32, .false.)
   if (f == 6_int32 .or. f == 92_int32) call h_pos(780.0_c_float, 590.0_c_float) ! the mouse away
   call n_inject_keys(f)
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vb     !< Begin's result.
   integer(int32)             :: i      !< Item.
   integer(int32)             :: srcb   !< Range source.
   logical(c_bool)            :: before(NL) !< The list's selection before the frame.
   character(len=64)          :: s      !< Selection as text.

   call n_cmp('NewFrame')
   before = lb
   call h_window('List', 20.0_c_float, 20.0_c_float, 220.0_c_float, 300.0_c_float, vb)
   if (vb) then
      call h_text('List text')
      call glue_begin('list', int(ImGuiMultiSelectFlags_ClearOnEscape, int32), lb, NL, srcb)
      do i = 1_int32, NL
         call glue_item('list', i, NL)
         call selectable('line ' // itoa(i), lb(i), 0.0_c_float)
      enddo
      call glue_end('list', lb, NL)
   endif
   call h_end()
   call h_window('Grid', 260.0_c_float, 20.0_c_float, 300.0_c_float, 200.0_c_float, vb)
   if (vb) then
      call h_text('Grid text')
      call glue_begin('grid', int(ImGuiMultiSelectFlags_NavWrapX, int32), gb, NG, srcb)
      do i = 1_int32, NG
         call glue_item('grid', i, NG)
         if (mod(i - 1_int32, 4_int32) /= 0_int32) call h_same_line()
         call selectable('c' // itoa(i), gb(i), 50.0_c_float)
      enddo
      call glue_end('grid', gb, NG)
   endif
   call h_end()
   call n_cmp('UI')
   if (any(lb) .or. any(gb)) nsel_frames = nsel_frames + 1_int32
   max_sel = max(max_sel, count(logical(lb)), count(logical(gb)))
   if (any(before .neqv. lb) .and. len_trim(history) < 1900) then
      s = ''
      do i = 1_int32, NL
         if (lb(i)) s = trim(s) // achar(64 + i)
      enddo
      history = trim(history) // ' ' // itoa(f) // ':' // trim(s)
      if (len_trim(s) == 0) history = trim(history) // '-'
   endif
   endsubroutine script

   subroutine selectable(label, fb, w)
   !< `Selectable(label, selected, 0, (w, 0))` of a multi-selection's item, checked; its label noted.
   character(len=*), intent(in) :: label !< Label.
   logical(c_bool),  intent(in) :: fb    !< Selected.
   real(c_float),    intent(in) :: w     !< Width (0: the available).
   logical                      :: pb    !< Result.

   pb = ui_selectable(ctx, label, logical(fb), size_x=w)
   call h_pressed(label, pb)
   call h_status(label)
   call n_note(label)
   endsubroutine selectable

   subroutine glue_begin(what, ms_flags, fb, n, srcb)
   !< FIGURE's `fig_multi_select_begin` (B's), checked: status, range source, flags.
   character(len=*), intent(in)    :: what     !< Scope.
   integer(int32),   intent(in)    :: ms_flags !< ImGuiMultiSelectFlags.
   logical(c_bool),  intent(inout) :: fb(:)    !< Flags.
   integer(int32),   intent(in)    :: n        !< Items.
   integer(int32),   intent(out)   :: srcb     !< Range source.
   integer(int32)                  :: sb       !< Status.

   sb = ui_fig_multi_select_begin(ctx, ms_flags, fb, n, srcb)
   call h_check_i(what // ' fig_multi_select_begin status', sb)
   call h_check_i(what // ' range source', srcb)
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
   !< FIGURE's `fig_multi_select_end` (B's), checked: the flags.
   character(len=*), intent(in)    :: what  !< Scope.
   logical(c_bool),  intent(inout) :: fb(:) !< Flags.
   integer(int32),   intent(in)    :: n     !< Items.

   call ui_fig_multi_select_end(ctx, fb, n)
   call flags_cmp(what // ' End', fb)
   endsubroutine glue_end

   subroutine flags_cmp(where, fb)
   !< The selection flags checked.
   character(len=*), intent(in) :: where !< Where.
   logical(c_bool),  intent(in) :: fb(:) !< Flags.

   call expect(fl() // where // ': selection', logical(fb))
   endsubroutine flags_cmp
endmodule figure_test_ui_nav_select_state

program figure_test_ui_nav_select
!< figure_test_ui_nav_select, the Fortran core's keyboard navigation of multi-selections, recorded.
!<
!< szaghi/figure#15 P23, P27 (K12): see figure_test_ui_nav_select_state.
use figure_test_ui_nav_select_state, only : run

implicit none

call run()
endprogram figure_test_ui_nav_select
