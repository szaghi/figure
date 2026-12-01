!< figure_test_ui_modal_state, figure_test_ui_modal's UI, events and checks.
module figure_test_ui_modal_state
!< figure_test_ui_modal_state, figure_test_ui_modal's UI, events and checks.
!<
!< szaghi/figure#15 P22, Implementation B's modals against Dear ImGui's (figure_ui_pop_harness: the same UI on both
!< sides, the frames' draw lists to the bit, the pictures at 0 pixels over threshold 2). The UI: two windows, one with
!< the buttons opening the modals, the other a button behind them; `BeginPopupModal` as FIGURE's native layer uses it:
!< a question (`AlwaysAutoResize`, centred on the display the first time) holding a nested modal, a dialog with a close
!< button in its title bar (`p_open`), a message box placed by `SetNextWindowPos(Appearing, pivot 0.5)` with wrapped
!< text and buttons (native/figure_app.cpp's).
!<
!< The scripted mouse opens a modal (the display dimmed behind it, the dim fading in at 6 per second and out at 10:
!< `DimBgRatio`, drawn first in the modal's list), clicks a button of the window below (blocked: not hovered, not
!< pressed), clicks the void and right-clicks it (the modal kept, the focus not moved), opens the nested modal over it
!< and closes it, closes the modal by its buttons, moves a modal by its title bar, closes a dialog by its close button.
!<
!< Compared on each frame: every `BeginPopupModal` result and `p_open`, the buttons' results, the item queries and rect,
!< the modals' windows (position, size, scroll, `Appearing`), `IsPopupOpen` (any), `IsWindowFocused` in each window.
use, intrinsic :: iso_c_binding, only : c_bool, c_float, c_int, c_loc, c_null_char, c_null_ptr
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_cimgui, only : im_vec2, igBeginPopupModal, igEndPopup, igOpenPopup_Str, igCloseCurrentPopup, igIsWindowFocused, &
                          igSetNextWindowPos, igPushTextWrapPos, igPopTextWrapPos, igGetCursorPosX
use figure_cimgui_enums, only : ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings, &
                                ImGuiWindowFlags_NoCollapse, ImGuiCond_Appearing
use figure_ui_context, only : ui_is_window_focused, ui_close_current_popup
use figure_ui_layout, only : ui_push_text_wrap_pos, ui_pop_text_wrap_pos, ui_get_cursor_pos
use figure_ui_popup, only : ui_open_popup, ui_begin_popup_modal, ui_end_popup
use figure_ui_window, only : ui_set_next_window_pos
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 120_int32 !< Frames.
logical(c_bool), target   :: open_g = .true. !< The dialog's close flag (Dear ImGui's).
logical                   :: open_b = .true. !< ... B's.
integer(int32)            :: nmodal(4) = 0_int32 !< Frames each modal was begun: question, nested, dialog, box.
integer(int32)            :: npoke = 0_int32 !< `Poke` pressed.
integer(int32)            :: nfocus = 0_int32 !< Focus queries compared.
integer(int32)            :: nlog = 0_int32  !< Events logged.
character(len=24)         :: ev_label(64) = '' !< Events: what.
integer(int32)            :: ev_frame(64) = 0_int32 !< Events: frame.

contains
   subroutine run()
   !< The test.
   logical        :: ok    !< Passed.
   integer(int32) :: k     !< Counter.
   character(len=512) :: evs !< The events as text.

   call h_run('figure_test_ui_modal', NF, inject, script)
   evs = ''
   do k = 1_int32, nlog
      evs = trim(evs) // ' ' // itoa(ev_frame(k)) // ':' // trim(ev_label(k))
   enddo
   write(output_unit, '(A,4(1X,I0))') 'figure_test_ui_modal: frames begun (question, nested, dialog, box)', nmodal
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_modal: Poke pressed ', npoke, ', focus queries ', nfocus
   write(output_unit, '(2A)') 'figure_test_ui_modal: events (frame:what)', trim(evs)
   ok = h_summary_line(NF) .and. npoke == 0_int32 .and. all(nmodal == [37, 8, 17, 9]) .and. nwin_cmp > 40_int32
   ok = ok .and. trim(adjustl(evs)) == '6:open Question 23:open Nested 30:Done 35:Yes 42:open Settings###dlg 66:Poke ' // &
                                       '72:open Message###box 80:Cancel 88:open Question 94:No'
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine click(f, f0, button)
   !< A click: pressed at `f0`, released at `f0 + 1`.
   integer(int32), intent(in)           :: f      !< Frame.
   integer(int32), intent(in)           :: f0     !< Press frame.
   integer(int32), intent(in), optional :: button !< Button (default 0, left).
   integer(int32)                       :: b      !< Button.

   b = 0_int32
   if (present(button)) b = button
   if (f == f0) call h_btn(b, .true.)
   if (f == f0 + 1_int32) call h_btn(b, .false.)
   endsubroutine click

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: r(4) !< A window's rect.

   select case (f)
   case (4)
      call h_aim('Ask')
   case (12)
      call h_aim('Poke') ! behind the modal
   case (16)
      call h_pos(700.0_c_float, 560.0_c_float) ! the void
   case (21)
      call h_aim('More')
   case (28)
      call h_aim('Done')
   case (33)
      call h_aim('Yes')
   case (40)
      call h_aim('Dialog')
   case (45)
      r = h_rect('dialog') ! the title bar, then dragged
      call h_pos(r(1) + 30.0_c_float, r(2) + 8.0_c_float)
   case (47:52)
      r = h_rect('dialog')
      call h_pos(r(1) + 30.0_c_float + 6.0_c_float, r(2) + 8.0_c_float + 4.0_c_float)
   case (57)
      r = h_rect('dialog') ! its close button
      call h_pos(r(3) - 12.0_c_float, r(2) + 9.0_c_float)
   case (64)
      call h_aim('Poke') ! no modal: pressed
   case (70)
      call h_aim('Box')
   case (78)
      call h_aim('Cancel')
   case (86)
      call h_aim('Ask')
   case (92)
      call h_aim('No')
   endselect
   call click(f, 5_int32)
   call click(f, 13_int32)
   call click(f, 17_int32)
   call click(f, 19_int32, 1_int32)
   call click(f, 22_int32)
   call click(f, 29_int32)
   call click(f, 34_int32)
   call click(f, 41_int32)
   if (f == 46_int32) call h_btn(0_int32, .true.)
   if (f == 53_int32) call h_btn(0_int32, .false.)
   call click(f, 58_int32)
   call click(f, 65_int32)
   call click(f, 71_int32)
   call click(f, 79_int32)
   call click(f, 87_int32)
   call click(f, 93_int32)
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vg, vb !< Begin's results.

   call h_both_window('Main', 10.0_c_float, 10.0_c_float, 380.0_c_float, 300.0_c_float, vg, vb)
   call focus('Main')
   if (vb) then
      if (h_both_button('Ask')) call both_open('Question')
      if (h_both_button('Dialog')) then
         call both_open('Settings###dlg')
         open_g = .true.
         open_b = .true.
      endif
      if (h_both_button('Box')) call both_open('Message###box')
      call question()
      call dialog()
      call box()
   endif
   call h_both_end()
   call h_both_window('Other', 400.0_c_float, 10.0_c_float, 380.0_c_float, 300.0_c_float, vg, vb)
   call focus('Other')
   if (vb) then
      if (h_both_button('Poke')) then
         npoke = npoke + 1_int32
         call log_event('Poke')
      endif
      call h_both_text('Behind any modal')
   endif
   call h_both_end()
   call h_check_any_popup('end', .true.)
   if (f == NF) npoke = npoke - 1_int32 ! the press with no modal open (frame 65) is expected
   endsubroutine script

   subroutine question()
   !< A modal of auto-resized size holding a nested modal.
   logical :: og, ob !< Results.

   og = logical(igBeginPopupModal('Question' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_AlwaysAutoResize, c_int)))
   ob = ui_begin_popup_modal(ctx, 'Question', ImGuiWindowFlags_AlwaysAutoResize)
   call diverged('BeginPopupModal(Question)', og, ob)
   if (.not. ob) return
   nmodal(1) = nmodal(1) + 1_int32
   call h_window_cmp('question')
   call focus('Question')
   call h_both_text('Do you agree?')
   if (h_both_button('Yes')) call close('Yes')
   call h_both_same_line()
   if (h_both_button('No')) call close('No')
   call h_both_same_line()
   if (h_both_button('More')) call both_open('Nested')
   og = logical(igBeginPopupModal('Nested' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_AlwaysAutoResize, c_int)))
   ob = ui_begin_popup_modal(ctx, 'Nested', ImGuiWindowFlags_AlwaysAutoResize)
   call diverged('BeginPopupModal(Nested)', og, ob)
   if (ob) then
      nmodal(2) = nmodal(2) + 1_int32
      call h_window_cmp('nested')
      call focus('Nested')
      call h_both_text('A modal over a modal')
      if (h_both_button('Done')) call close('Done')
      call end_popup()
   endif
   call end_popup()
   endsubroutine question

   subroutine dialog()
   !< A modal with a close button (`p_open`), FIGURE's file browser's flags.
   logical :: og, ob !< Results.

   og = logical(igBeginPopupModal('Settings###dlg' // c_null_char, c_loc(open_g), &
                                  int(ImGuiWindowFlags_NoSavedSettings, c_int)))
   ob = ui_begin_popup_modal(ctx, 'Settings###dlg', ImGuiWindowFlags_NoSavedSettings, open_b)
   call diverged('BeginPopupModal(Settings)', og, ob)
   call h_check_l('p_open', logical(open_g), open_b)
   if (.not. ob) return
   nmodal(3) = nmodal(3) + 1_int32
   call h_window_cmp('dialog')
   call h_both_text('Options of the run')
   if (h_both_sel('Faster')) call log_event('Faster')
   if (h_both_sel('Safer')) call log_event('Safer')
   call end_popup()
   endsubroutine dialog

   subroutine box()
   !< FIGURE's message box (native/figure_app.cpp): placed at the work area's centre when appearing, wrapped text.
   logical       :: og, ob !< Results.
   real(c_float) :: cp(2)  !< B's cursor.
   integer(int32), parameter :: FL = ior(ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings), &
                                         ImGuiWindowFlags_NoCollapse) !< Flags.

   call igSetNextWindowPos(im_vec2(400.0_c_float, 300.0_c_float), ImGuiCond_Appearing, im_vec2(0.5_c_float, 0.5_c_float))
   call ui_set_next_window_pos(ctx, 400.0_c_float, 300.0_c_float, ImGuiCond_Appearing, 0.5_c_float, 0.5_c_float)
   og = logical(igBeginPopupModal('Message###box' // c_null_char, c_null_ptr, int(FL, c_int)))
   ob = ui_begin_popup_modal(ctx, 'Message###box', FL)
   call diverged('BeginPopupModal(Message)', og, ob)
   if (.not. ob) return
   nmodal(4) = nmodal(4) + 1_int32
   call h_window_cmp('box')
   cp = ui_get_cursor_pos(ctx)
   call h_check_f('cursor x', igGetCursorPosX(), cp(1))
   call igPushTextWrapPos(igGetCursorPosX() + 28.0_c_float * ctx%font_size)
   call ui_push_text_wrap_pos(ctx, cp(1) + 28.0_c_float * ctx%font_size)
   call h_both_text('A long message wrapped at twenty-eight font sizes, as FIGURE''s message boxes are, over a few lines.')
   call igPopTextWrapPos()
   call ui_pop_text_wrap_pos(ctx)
   if (h_both_button('Accept')) call close('Accept')
   call h_both_same_line()
   if (h_both_button('Cancel')) call close('Cancel')
   call end_popup()
   endsubroutine box

   ! the same calls on both sides

   subroutine both_open(str_id)
   !< `OpenPopup(str_id)` on both sides.
   character(len=*), intent(in) :: str_id !< Identifier.
   logical(c_bool)              :: r      !< Dear ImGui's result.

   r = igOpenPopup_Str(str_id // c_null_char, 0_c_int)
   call ui_open_popup(ctx, str_id)
   call log_event('open ' // str_id)
   endsubroutine both_open

   subroutine close(what)
   !< `CloseCurrentPopup()` on both sides.
   character(len=*), intent(in) :: what !< The button.

   call igCloseCurrentPopup()
   call ui_close_current_popup(ctx)
   call log_event(what)
   endsubroutine close

   subroutine end_popup()
   !< `EndPopup()` on both sides.

   call igEndPopup()
   call ui_end_popup(ctx)
   endsubroutine end_popup

   subroutine focus(where)
   !< `IsWindowFocused()` of the current window on both sides.
   character(len=*), intent(in) :: where !< Window.

   nfocus = nfocus + 1_int32
   call h_check_l(where // ' IsWindowFocused', logical(igIsWindowFocused(0_c_int)), ui_is_window_focused(ctx))
   endsubroutine focus

   subroutine diverged(what, og, ob)
   !< Two Begin results compared: the run stops when they differ (the next calls would not pair).
   character(len=*), intent(in) :: what   !< What.
   logical,          intent(in) :: og, ob !< Dear ImGui's, B's.

   if (og .eqv. ob) return
   call h_fail('frame ' // itoa(frame_now) // ' ' // what // ' differs (Dear ' // merge('T', 'F', og) // ')')
   error stop 'figure_test_ui_modal: the modals diverged'
   endsubroutine diverged

   subroutine log_event(what)
   !< An event logged.
   character(len=*), intent(in) :: what !< What.

   if (nlog >= size(ev_frame, kind=int32)) return
   nlog = nlog + 1_int32
   ev_frame(nlog) = frame_now
   ev_label(nlog) = what
   endsubroutine log_event
endmodule figure_test_ui_modal_state

program figure_test_ui_modal
!< figure_test_ui_modal, the Fortran core's modals against Dear ImGui's: blocking, dims, focus, nesting, closing.
!<
!< szaghi/figure#15 P22: see figure_test_ui_modal_state.
use figure_test_ui_modal_state, only : run

implicit none

call run()
endprogram figure_test_ui_modal
