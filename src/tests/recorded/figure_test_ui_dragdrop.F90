!< figure_test_ui_dragdrop_state, figure_test_ui_dragdrop's UI, events and checks.
module figure_test_ui_dragdrop_state
!< figure_test_ui_dragdrop_state, figure_test_ui_dragdrop's UI, events and checks.
!<
!< szaghi/figure#15 P22, P27 (K12): implementation B's drag and drop, checked against the values recorded from B where it
!< equalled Dear ImGui's (figure_ui_pop_harness, figure_test_expect: the frames' draw lists to the bit, the last picture
!< at 0 pixels over threshold 2). The UI: in one window the
!< sources, a button (`BeginDragDropSource(0)`, a payload of four integers, a text preview), a text without an ID
!< (`SourceAllowNullID`, FIGURE's `ig_drag_source`: the payload's text as its preview), colour buttons (`ColorButton`'s
!< own source: `_COL4F`, `_COL3F` with `NoAlpha`); in another the targets (FIGURE's `ig_drop_target`: `BeginDragDropTarget`
!< + `AcceptDragDropPayload(type)` + `EndDragDropTarget`), a button of the integers' type, a selectable of the text's,
!< a colour edit (`ColorEdit4`'s own target), a tree node opened by holding a payload over it (`PressedOnDragDropHold`,
!< 0.70 s) with a target inside, a text without an ID.
!<
!< The scripted mouse presses on a source, drags it past the threshold (the preview's tooltip `##Tooltip_DragDrop_00`
!< following the mouse), over a target (its highlight drawn from the second frame), releases (the payload delivered and
!< cleared); drags onto a target of another type (no highlight, no delivery), into the void, onto a colour edit (its
!< colour set, the alpha kept for `_COL3F`), holds over a closed tree node until it opens.
!<
!< Checked on each frame: every source's and target's begin result, each `AcceptDragDropPayload` (delivered or not,
!< the bytes delivered), `GetDragDropPayload` (active, type, size, bytes, source ID, data frame, preview, delivery),
!< the item queries and rect, the preview's window, the colour edit's colour, `IsPopupOpen` (any).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int8, int32, output_unit
use figure_cimgui_enums, only : ImGuiDragDropFlags_SourceAllowNullID, ImGuiColorEditFlags_NoAlpha
use figure_ui_dragdrop, only : ui_begin_drag_drop_source, ui_set_drag_drop_payload, ui_end_drag_drop_source, &
                               ui_begin_drag_drop_target, ui_accept_drag_drop_payload, ui_end_drag_drop_target, &
                               ui_get_drag_drop_payload
use figure_ui_widgets, only : ui_text
use figure_ui_widgets_basic, only : ui_color_button, ui_tree_node, ui_tree_pop
use figure_ui_widgets_color, only : ui_color_edit4
use figure_ui_pop_harness
use figure_test_expect, only : expect

implicit none
private
public :: run

integer(int32), parameter :: NF = 180_int32 !< Frames.
integer(int32), target    :: nums(4) = [3, 1, 4, 1] !< The integers' payload.
character(len=*), parameter :: PLAIN = 'Plain words' !< The text source (its payload).
real(c_float)             :: col_b(4) = [0.2_c_float, 0.3_c_float, 0.4_c_float, 0.5_c_float] !< The edit's colour.
integer(int32)            :: npayload = 0_int32 !< Frames with a payload.
integer(int32)            :: npreview = 0_int32 !< Frames with a target's preview.
integer(int32)            :: nsource = 0_int32  !< Sources begun.
integer(int32)            :: ntarget = 0_int32  !< Targets begun.
integer(int32)            :: nlog = 0_int32     !< Deliveries logged.
character(len=24)         :: ev_label(32) = ''  !< Deliveries: target.
integer(int32)            :: ev_frame(32) = 0_int32 !< Deliveries: frame.

contains
   subroutine run()
   !< The test.
   logical            :: ok  !< Passed.
   integer(int32)     :: k   !< Counter.
   character(len=512) :: evs !< The deliveries as text.

   call h_run('figure_test_ui_dragdrop', NF, inject, script)
   evs = ''
   do k = 1_int32, nlog
      evs = trim(evs) // ' ' // itoa(ev_frame(k)) // ':' // trim(ev_label(k))
   enddo
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_dragdrop: sources begun ', nsource, ', targets begun ', &
      ntarget, ', frames with a payload ', npayload, ', with a preview ', npreview
   write(output_unit, '(A,4F9.5)') 'figure_test_ui_dragdrop: the edit''s colour', col_b
   write(output_unit, '(2A)') 'figure_test_ui_dragdrop: deliveries (frame:target)', trim(evs)
   ok = h_summary_line(NF) .and. nsource > 20_int32 .and. ntarget > 20_int32 .and. npreview > 10_int32
   ok = ok .and. trim(adjustl(evs)) == '15:Drop numbers 30:Drop words 45:Color 60:Color 128:Inside 170:Any' .and. &
        all(col_b == [0.1_c_float, 0.6_c_float, 0.3_c_float, 0.6_c_float])
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine drag(f, f0, from, to, n, hold)
   !< A drag: pressed on `from` at `f0`, moved to `to` in `n` steps, held `hold` frames, released.
   integer(int32),   intent(in) :: f    !< Frame.
   integer(int32),   intent(in) :: f0   !< Press frame.
   character(len=*), intent(in) :: from !< Source item.
   character(len=*), intent(in) :: to   !< Target item ('': the void).
   integer(int32),   intent(in) :: n    !< Steps.
   integer(int32),   intent(in) :: hold !< Frames held over the target.
   real(c_float)                :: a(4), b(4), p0(2), p1(2), t !< Rects, points, fraction.

   if (f < f0 - 1_int32 .or. f > f0 + n + hold + 1_int32) return
   a = h_rect(from)
   p0 = [a(1) + 0.5_c_float * (a(3) - a(1)), a(2) + 0.5_c_float * (a(4) - a(2))]
   if (len(to) > 0) then
      b = h_rect(to)
      p1 = [b(1) + 0.5_c_float * (b(3) - b(1)), b(2) + 0.5_c_float * (b(4) - b(2))]
   else
      p1 = [600.0_c_float, 560.0_c_float]
   endif
   if (f == f0 - 1_int32) call h_pos(p0(1), p0(2))
   if (f == f0) call h_btn(0_int32, .true.)
   if (f > f0 .and. f <= f0 + n) then
      t = real(f - f0, c_float) / real(n, c_float)
      call h_pos(p0(1) + t * (p1(1) - p0(1)), p0(2) + t * (p1(2) - p0(2)))
   endif
   if (f == f0 + n + hold + 1_int32) call h_btn(0_int32, .false.)
   endsubroutine drag

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   call drag(f, 5_int32, 'Drag me', 'Drop numbers', 6_int32, 3_int32)
   call drag(f, 20_int32, 'Plain words', 'Drop words', 6_int32, 3_int32)
   call drag(f, 35_int32, 'Paint##src', 'Color##dst', 6_int32, 3_int32)
   call drag(f, 50_int32, 'Flat##src', 'Color##dst', 6_int32, 3_int32)
   call drag(f, 65_int32, 'Drag me', 'Folder', 6_int32, 56_int32) ! held: the node opens, the payload moved inside
   if (f == 118_int32) call h_aim('Inside')
   call drag(f, 132_int32, 'Drag me', '', 6_int32, 3_int32) ! released in the void
   call drag(f, 146_int32, 'Drag me', 'Drop words', 6_int32, 3_int32) ! a target of another type
   call drag(f, 160_int32, 'Plain words', 'Any', 6_int32, 3_int32) ! a target without an ID
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   logical                    :: pb !< Result.
   real(c_float), parameter   :: PAINT(4) = [0.9_c_float, 0.2_c_float, 0.1_c_float, 0.6_c_float] !< Colours.
   real(c_float), parameter   :: FLAT(4) = [0.1_c_float, 0.6_c_float, 0.3_c_float, 1.0_c_float]  !< ...
   integer(int8)              :: bytes(16) !< The integers' bytes.

   call h_window('Sources', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vb)
   if (vb) then
      if (h_button('Drag me')) continue
      bytes = transfer(nums, bytes)
      call source('Drag me', 0_int32, 'NUMS', bytes, 'Four numbers')
      call h_text(PLAIN)
      call source(PLAIN, ImGuiDragDropFlags_SourceAllowNullID, 'TEXT', transfer(PLAIN, bytes(1:1), len(PLAIN)), PLAIN)
      call swatch('Paint##src', PAINT, 0_int32)
      call swatch('Flat##src', FLAT, ImGuiColorEditFlags_NoAlpha)
   endif
   call h_end()
   call h_window('Targets', 400.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vb)
   if (vb) then
      if (h_button('Drop numbers')) continue
      call target('Drop numbers', 'NUMS')
      if (h_sel('Drop words')) continue
      call target('Drop words', 'TEXT')
      pb = ui_color_edit4(ctx, 'Color##dst', col_b)
      call h_pressed('Color##dst', pb)
      call h_status('Color##dst')
      call expect(fl() // 'the edit''s colour', col_b)
      if (pb) call log_event('Color')
      pb = ui_tree_node(ctx, 'Folder')
      call h_check_l('TreeNode(Folder)', pb)
      call h_status('Folder')
      if (pb) then
         if (h_button('Inside')) continue
         call target('Inside', 'NUMS')
         call ui_tree_pop(ctx)
      endif
      call h_text('Any')
      call target('Any', 'TEXT')
   endif
   call h_end()
   call payload_cmp()
   call h_check_any_popup('end', .true.)
   if (f == NF) continue
   endsubroutine script

   subroutine source(label, flags, data_type, data, preview)
   !< The last item as a drag and drop source: its payload, its preview's text.
   character(len=*), intent(in) :: label     !< The item.
   integer(int32),   intent(in) :: flags     !< `ImGuiDragDropFlags`.
   character(len=*), intent(in) :: data_type !< Payload's type.
   integer(int8),    intent(in) :: data(:)   !< Payload's bytes.
   character(len=*), intent(in) :: preview   !< Preview's text.
   logical                      :: sb        !< Result.
   logical                      :: ab        !< SetDragDropPayload's result.

   sb = ui_begin_drag_drop_source(ctx, flags)
   call h_check_l('BeginDragDropSource(' // label // ')', sb)
   if (.not. sb) return
   nsource = nsource + 1_int32
   ab = ui_set_drag_drop_payload(ctx, data_type, data)
   call h_check_l('SetDragDropPayload(' // label // ')', ab)
   call h_window_cmp('preview')
   call ui_text(ctx, preview)
   call ui_end_drag_drop_source(ctx)
   endsubroutine source

   subroutine target(label, data_type)
   !< The last item as a drop target of a type (FIGURE's `ig_drop_target`); a delivery checked and logged.
   character(len=*), intent(in) :: label     !< The item.
   character(len=*), intent(in) :: data_type !< Type accepted.
   logical                      :: tb        !< Result.
   logical                      :: ab        !< Acceptance.

   tb = ui_begin_drag_drop_target(ctx)
   call h_check_l('BeginDragDropTarget(' // label // ')', tb)
   if (.not. tb) return
   ntarget = ntarget + 1_int32
   ab = ui_accept_drag_drop_payload(ctx, data_type)
   call h_check_l('AcceptDragDropPayload(' // label // ')', ab)
   if (ab) then
      call h_check_i(label // ' delivered size', ctx%dd_payload_data_size)
      call expect(fl() // label // ' delivered bytes', int(ctx%dd_payload_data(1:ctx%dd_payload_data_size), int32))
      call log_event(label)
   endif
   call ui_end_drag_drop_target(ctx)
   endsubroutine target

   subroutine swatch(label, col, flags)
   !< `ColorButton(label, col, flags)` (a source of its colour when dragged).
   character(len=*), intent(in) :: label  !< Label.
   real(c_float),    intent(in) :: col(4) !< Colour.
   integer(int32),   intent(in) :: flags  !< `ImGuiColorEditFlags`.
   logical                      :: pb     !< Result.

   pb = ui_color_button(ctx, label, col, flags)
   call h_pressed(label, pb)
   call h_status(label)
   endsubroutine swatch

   subroutine payload_cmp()
   !< `GetDragDropPayload()` checked: active, type, size, bytes, source ID, data frame, preview, delivery.
   logical :: pb !< Active.

   pb = ui_get_drag_drop_payload(ctx)
   call h_check_l('GetDragDropPayload', pb)
   if (.not. pb) return
   npayload = npayload + 1_int32
   call expect(fl() // 'payload type', ctx%dd_payload_data_type)
   call h_check_i('payload size', ctx%dd_payload_data_size)
   call h_check_i('payload source', ctx%dd_payload_source_id)
   call h_check_i('payload frame (from the frame)', ctx%dd_payload_data_frame_count - ctx%frame_count)
   call h_check_l('payload preview', ctx%dd_payload_preview)
   call h_check_l('payload delivery', ctx%dd_payload_delivery)
   if (ctx%dd_payload_preview) npreview = npreview + 1_int32
   if (ctx%dd_payload_data_size > 0_int32) &
      call expect(fl() // 'payload bytes', int(ctx%dd_payload_data(1:ctx%dd_payload_data_size), int32))
   endsubroutine payload_cmp

   subroutine log_event(what)
   !< A delivery logged.
   character(len=*), intent(in) :: what !< Target.

   if (nlog >= size(ev_frame, kind=int32)) return
   nlog = nlog + 1_int32
   ev_frame(nlog) = frame_now
   ev_label(nlog) = what
   endsubroutine log_event
endmodule figure_test_ui_dragdrop_state

program figure_test_ui_dragdrop
!< figure_test_ui_dragdrop, the Fortran core's drag and drop, recorded: sources, payloads, targets.
!<
!< szaghi/figure#15 P22, P27 (K12): see figure_test_ui_dragdrop_state.
use figure_test_ui_dragdrop_state, only : run

implicit none

call run()
endprogram figure_test_ui_dragdrop
