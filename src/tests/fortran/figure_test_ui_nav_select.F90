!< figure_test_ui_nav_select_state, figure_test_ui_nav_select's UI, key sequences and checks.
module figure_test_ui_nav_select_state
!< figure_test_ui_nav_select_state, figure_test_ui_nav_select's UI, key sequences and checks.
!<
!< szaghi/figure#15 P23, Implementation B's keyboard navigation of multi-selections against Dear ImGui's
!< (figure_ui_pop_harness: the same UI on both sides, `ImGuiConfigFlags_NavEnableKeyboard` on both, the frames' draw lists
!< to the bit, the pictures at 0 pixels over threshold 2; figure_ui_nav_harness: the navigation's state). Two windows,
!< each a multi-selection through FIGURE's glue (native/figure_select.cpp's `fig_multi_select_begin`, `_item`, `_end` on
!< Dear ImGui's side, figure_ui_multiselect's `ui_fig_multi_select_*` on B's): `List`, ten selectables
!< (`ClearOnEscape`); `Grid`, twelve selectables four per row (`NavWrapX`).
!<
!< The scripted keys: Down from nothing (the first item selected), Down (the selection follows the focus), Shift+Down
!< twice (a range from the source), Ctrl+Down (the focus moves, the selection kept), Space (the focused item alone),
!< Ctrl+Space (toggled), Shift+Up, Ctrl+A (all), Escape (cleared), Enter, Home and End with Shift; in the grid Right
!< across a row's end (wrapping to the next row), Shift+Right, Left at a row's start (back to the previous row), Down,
!< Ctrl+A.
!<
!< Compared on each frame: the navigation's state, the glue's statuses and range sources, the selection flags after
!< Begin and after End, every selectable's result, queries and rect.
use, intrinsic :: iso_c_binding, only : c_bool, c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_c_native, only : fig_multi_select_begin, fig_multi_select_end, fig_multi_select_item
use figure_cimgui, only : im_vec2, igSelectable_Bool
use figure_cimgui_enums, only : ImGuiKey_Space, ImGuiKey_Enter, ImGuiKey_Escape, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, &
                                ImGuiKey_UpArrow, ImGuiKey_DownArrow, ImGuiKey_Home, ImGuiKey_End, ImGuiKey_LeftCtrl,   &
                                ImGuiKey_LeftShift, ImGuiKey_A, ImGuiMod_Ctrl, ImGuiMod_Shift,                          &
                                ImGuiMultiSelectFlags_ClearOnEscape, ImGuiMultiSelectFlags_NavWrapX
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
logical(c_bool)          :: ld(NL) = .false. !< The list's selection (Dear).
logical(c_bool)          :: lb(NL) = .false. !< ... (B).
logical(c_bool)          :: gd(NG) = .false. !< The grid's selection (Dear).
logical(c_bool)          :: gb(NG) = .false. !< ... (B).
integer(int32)           :: nsel_frames = 0_int32 !< Frames with items selected (both agreeing).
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
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_nav_select: navigation states compared ', nnav_cmp, &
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
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.
   integer(int32)             :: i      !< Item.
   integer(c_int)             :: srcd   !< Range source (Dear).
   integer(int32)             :: srcb   !< ... (B).
   logical(c_bool)            :: before(NL) !< The list's selection before the frame.
   character(len=64)          :: s      !< Selection as text.

   call n_cmp('NewFrame')
   before = lb
   call h_both_window('List', 20.0_c_float, 20.0_c_float, 220.0_c_float, 300.0_c_float, vg, vb)
   if (vb) then
      call h_both_text('List text')
      call glue_begin('list', int(ImGuiMultiSelectFlags_ClearOnEscape, int32), ld, lb, NL, srcd, srcb)
      do i = 1_int32, NL
         call glue_item('list', i, NL)
         call both_selectable('line ' // itoa(i), ld(i), lb(i), 0.0_c_float)
      enddo
      call glue_end('list', ld, lb, NL)
   endif
   call h_both_end()
   call h_both_window('Grid', 260.0_c_float, 20.0_c_float, 300.0_c_float, 200.0_c_float, vg, vb)
   if (vb) then
      call h_both_text('Grid text')
      call glue_begin('grid', int(ImGuiMultiSelectFlags_NavWrapX, int32), gd, gb, NG, srcd, srcb)
      do i = 1_int32, NG
         call glue_item('grid', i, NG)
         if (mod(i - 1_int32, 4_int32) /= 0_int32) call h_both_same_line()
         call both_selectable('c' // itoa(i), gd(i), gb(i), 50.0_c_float)
      enddo
      call glue_end('grid', gd, gb, NG)
   endif
   call h_both_end()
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

   subroutine both_selectable(label, fd, fb, w)
   !< `Selectable(label, selected, 0, (w, 0))` of a multi-selection's item, compared; its label noted.
   character(len=*), intent(in) :: label  !< Label.
   logical(c_bool),  intent(in) :: fd     !< Selected (Dear).
   logical(c_bool),  intent(in) :: fb     !< Selected (B).
   real(c_float),    intent(in) :: w      !< Width (0: the available).
   logical                      :: pg, pb !< Results.

   pg = logical(igSelectable_Bool(label // c_null_char, fd, 0_c_int, im_vec2(w, 0.0_c_float)))
   pb = ui_selectable(ctx, label, logical(fb), size_x=w)
   call h_pressed(label, pg, pb)
   call h_status(label)
   call n_note(label)
   endsubroutine both_selectable

   subroutine glue_begin(what, ms_flags, fd, fb, n, srcd, srcb)
   !< FIGURE's `fig_multi_select_begin` and B's, compared: statuses, range sources, flags.
   character(len=*), intent(in)    :: what     !< Scope.
   integer(int32),   intent(in)    :: ms_flags !< ImGuiMultiSelectFlags.
   logical(c_bool),  intent(inout) :: fd(:)    !< Flags (Dear).
   logical(c_bool),  intent(inout) :: fb(:)    !< Flags (B).
   integer(int32),   intent(in)    :: n        !< Items.
   integer(c_int),   intent(out)   :: srcd     !< Range source (Dear).
   integer(int32),   intent(out)   :: srcb     !< Range source (B).
   integer(c_int)                  :: sd       !< Status (Dear).
   integer(int32)                  :: sb       !< Status (B).

   sd = fig_multi_select_begin(int(ms_flags, c_int), fd, int(n, c_int), srcd)
   sb = ui_fig_multi_select_begin(ctx, ms_flags, fb, n, srcb)
   call h_check_i(what // ' fig_multi_select_begin status', int(sd, int32), sb)
   call h_check_i(what // ' range source', int(srcd, int32), srcb)
   call flags_cmp(what // ' Begin', fd, fb)
   endsubroutine glue_begin

   subroutine glue_item(what, i, n)
   !< FIGURE's `fig_multi_select_item` and B's for item `i` (from 1), compared.
   character(len=*), intent(in) :: what !< Scope.
   integer(int32),   intent(in) :: i    !< Item.
   integer(int32),   intent(in) :: n    !< Items.
   integer(c_int)               :: sd, nd !< Status, count (Dear).
   integer(int32)               :: sb, nb !< Status, count (B).

   sd = fig_multi_select_item(int(i - 1_int32, c_int), nd)
   sb = ui_fig_multi_select_item(ctx, i - 1_int32, nb)
   call h_check_i(what // ' fig_multi_select_item status', int(sd, int32), sb)
   call h_check_i(what // ' fig_multi_select_item count', int(nd, int32), nb)
   if (nb /= n) call h_fail('frame ' // itoa(frame_now) // ' ' // what // ': the items count differs')
   endsubroutine glue_item

   subroutine glue_end(what, fd, fb, n)
   !< FIGURE's `fig_multi_select_end` and B's, compared: the flags.
   character(len=*), intent(in)    :: what  !< Scope.
   logical(c_bool),  intent(inout) :: fd(:) !< Flags (Dear).
   logical(c_bool),  intent(inout) :: fb(:) !< Flags (B).
   integer(int32),   intent(in)    :: n     !< Items.

   call fig_multi_select_end(fd, int(n, c_int))
   call ui_fig_multi_select_end(ctx, fb, n)
   call flags_cmp(what // ' End', fd, fb)
   endsubroutine glue_end

   subroutine flags_cmp(where, fd, fb)
   !< Both sides' selection flags.
   character(len=*), intent(in) :: where !< Where.
   logical(c_bool),  intent(in) :: fd(:) !< Dear's.
   logical(c_bool),  intent(in) :: fb(:) !< B's.
   integer(int32)               :: k     !< Item.

   do k = 1_int32, size(fd, kind=int32)
      if (fd(k) .neqv. fb(k)) then
         call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': the selection differs at item ' // itoa(k))
         return
      endif
   enddo
   endsubroutine flags_cmp
endmodule figure_test_ui_nav_select_state

program figure_test_ui_nav_select
!< figure_test_ui_nav_select, the Fortran core's keyboard navigation of multi-selections against Dear ImGui's.
!<
!< szaghi/figure#15 P23: see figure_test_ui_nav_select_state.
use figure_test_ui_nav_select_state, only : run

implicit none

call run()
endprogram figure_test_ui_nav_select
