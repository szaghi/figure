!< figure_test_ui_dragdrop_state, figure_test_ui_dragdrop's UI, events and checks.
module figure_test_ui_dragdrop_state
!< figure_test_ui_dragdrop_state, figure_test_ui_dragdrop's UI, events and checks.
!<
!< szaghi/figure#15 P22, Implementation B's drag and drop against Dear ImGui's (figure_ui_pop_harness: the same UI on
!< both sides, the frames' draw lists to the bit, the pictures at 0 pixels over threshold 2). The UI: in one window the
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
!< Compared on each frame: every source's and target's begin result, each `AcceptDragDropPayload` (delivered or not,
!< the bytes delivered), `GetDragDropPayload` (active, type, size, bytes, source ID, data frame, preview, delivery),
!< the item queries and rect, the preview's window, the colour edit's colour, `IsPopupOpen` (any).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_loc, c_null_char, &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, output_unit
use figure_cimgui, only : im_vec2, im_vec4, igBeginDragDropSource, igSetDragDropPayload, igEndDragDropSource,           &
                          igBeginDragDropTarget, igAcceptDragDropPayload, igEndDragDropTarget, igGetDragDropPayload,  &
                          igColorButton, igColorEdit4, igTreeNode_Str, igTreePop, igTextUnformatted, igGetFrameCount
use figure_cimgui_enums, only : ImGuiDragDropFlags_SourceAllowNullID, ImGuiColorEditFlags_NoAlpha
use figure_ui_dragdrop, only : ui_begin_drag_drop_source, ui_set_drag_drop_payload, ui_end_drag_drop_source, &
                               ui_begin_drag_drop_target, ui_accept_drag_drop_payload, ui_end_drag_drop_target, &
                               ui_get_drag_drop_payload
use figure_ui_widgets, only : ui_text
use figure_ui_widgets_basic, only : ui_color_button, ui_tree_node, ui_tree_pop
use figure_ui_widgets_color, only : ui_color_edit4
use figure_ui_pop_harness

implicit none
private
public :: run

type, bind(C) :: dear_payload
   !< `ImGuiPayload`.
   type(c_ptr)            :: data             !< Data.
   integer(c_int)         :: data_size        !< DataSize.
   integer(c_int)         :: source_id        !< SourceId.
   integer(c_int)         :: source_parent_id !< SourceParentId.
   integer(c_int)         :: data_frame_count !< DataFrameCount.
   character(kind=c_char) :: data_type(33)    !< DataType.
   logical(c_bool)        :: preview          !< Preview.
   logical(c_bool)        :: delivery         !< Delivery.
endtype dear_payload

integer(int32), parameter :: NF = 180_int32 !< Frames.
integer(int32), target    :: nums(4) = [3, 1, 4, 1] !< The integers' payload.
character(len=*), parameter :: PLAIN = 'Plain words' !< The text source (its payload).
real(c_float), target     :: col_g(4) = [0.2_c_float, 0.3_c_float, 0.4_c_float, 0.5_c_float] !< Dear ImGui's edit's colour.
real(c_float)             :: col_b(4) = [0.2_c_float, 0.3_c_float, 0.4_c_float, 0.5_c_float] !< B's.
integer(int32)            :: npayload = 0_int32 !< Frames with a payload (both agreeing).
integer(int32)            :: npreview = 0_int32 !< Frames with a target's preview (both agreeing).
integer(int32)            :: nsource = 0_int32  !< Sources begun (both agreeing).
integer(int32)            :: ntarget = 0_int32  !< Targets begun (both agreeing).
integer(int32)            :: nlog = 0_int32     !< Deliveries logged.
character(len=24)         :: ev_label(32) = ''  !< Deliveries: target.
integer(int32)            :: ev_frame(32) = 0_int32 !< Deliveries: frame.
character(kind=c_char), target :: plain_c(len(PLAIN)) !< The text's bytes for Dear ImGui.

contains
   subroutine run()
   !< The test.
   logical            :: ok  !< Passed.
   integer(int32)     :: k   !< Counter.
   character(len=512) :: evs !< The deliveries as text.

   do k = 1_int32, len(PLAIN, kind=int32)
      plain_c(k) = PLAIN(k:k)
   enddo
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
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vg, vb !< Begin's results.
   logical                    :: pg, pb !< Results.
   real(c_float), parameter   :: PAINT(4) = [0.9_c_float, 0.2_c_float, 0.1_c_float, 0.6_c_float] !< Colours.
   real(c_float), parameter   :: FLAT(4) = [0.1_c_float, 0.6_c_float, 0.3_c_float, 1.0_c_float]  !< ...
   integer(int8)              :: bytes(16) !< The integers' bytes.

   call h_both_window('Sources', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vg, vb)
   if (vb) then
      if (h_both_button('Drag me')) continue
      bytes = transfer(nums, bytes)
      call source('Drag me', 0_int32, 'NUMS', bytes, 'Four numbers')
      call h_both_text(PLAIN)
      call source(PLAIN, ImGuiDragDropFlags_SourceAllowNullID, 'TEXT', transfer(PLAIN, bytes(1:1), len(PLAIN)), PLAIN)
      call swatch('Paint##src', PAINT, 0_int32)
      call swatch('Flat##src', FLAT, ImGuiColorEditFlags_NoAlpha)
   endif
   call h_both_end()
   call h_both_window('Targets', 400.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vg, vb)
   if (vb) then
      if (h_both_button('Drop numbers')) continue
      call target('Drop numbers', 'NUMS')
      if (h_both_sel('Drop words')) continue
      call target('Drop words', 'TEXT')
      pg = logical(igColorEdit4('Color##dst' // c_null_char, c_loc(col_g), 0_c_int))
      pb = ui_color_edit4(ctx, 'Color##dst', col_b)
      call h_pressed('Color##dst', pg, pb)
      call h_status('Color##dst')
      if (any(col_g /= col_b)) then
         call h_fail('frame ' // itoa(frame_now) // ': the edit''s colour differs')
         col_b = col_g
      endif
      if (pb) call log_event('Color')
      pg = logical(igTreeNode_Str('Folder' // c_null_char))
      pb = ui_tree_node(ctx, 'Folder')
      call h_check_l('TreeNode(Folder)', pg, pb)
      call h_status('Folder')
      if (pg .neqv. pb) error stop 'figure_test_ui_dragdrop: the trees diverged'
      if (pb) then
         if (h_both_button('Inside')) continue
         call target('Inside', 'NUMS')
         call igTreePop()
         call ui_tree_pop(ctx)
      endif
      call h_both_text('Any')
      call target('Any', 'TEXT')
   endif
   call h_both_end()
   call payload_cmp()
   call h_check_any_popup('end', .true.)
   if (f == NF) continue
   endsubroutine script

   subroutine source(label, flags, data_type, data, preview)
   !< The last item as a drag and drop source on both sides: its payload, its preview's text.
   character(len=*), intent(in) :: label     !< The item.
   integer(int32),   intent(in) :: flags     !< `ImGuiDragDropFlags`.
   character(len=*), intent(in) :: data_type !< Payload's type.
   integer(int8),    intent(in), target :: data(:) !< Payload's bytes.
   character(len=*), intent(in) :: preview   !< Preview's text.
   logical                      :: sg, sb    !< Results.
   logical                      :: ag, ab    !< SetDragDropPayload's results.

   sg = logical(igBeginDragDropSource(int(flags, c_int)))
   sb = ui_begin_drag_drop_source(ctx, flags)
   call h_check_l('BeginDragDropSource(' // label // ')', sg, sb)
   if (sg .neqv. sb) error stop 'figure_test_ui_dragdrop: the sources diverged'
   if (.not. sb) return
   nsource = nsource + 1_int32
   ag = logical(igSetDragDropPayload(data_type // c_null_char, c_loc(data), int(size(data), c_size_t), 0_c_int))
   ab = ui_set_drag_drop_payload(ctx, data_type, data)
   call h_check_l('SetDragDropPayload(' // label // ')', ag, ab)
   call h_window_cmp('preview')
   call igTextUnformatted(preview // c_null_char, c_null_ptr)
   call ui_text(ctx, preview)
   call igEndDragDropSource()
   call ui_end_drag_drop_source(ctx)
   endsubroutine source

   subroutine target(label, data_type)
   !< The last item as a drop target of a type on both sides (FIGURE's `ig_drop_target`); a delivery compared and logged.
   character(len=*), intent(in) :: label     !< The item.
   character(len=*), intent(in) :: data_type !< Type accepted.
   logical                      :: tg, tb    !< Results.
   type(c_ptr)                  :: p         !< Dear ImGui's payload.
   type(dear_payload), pointer  :: dp        !< ... mapped.
   integer(int8), pointer       :: bytes(:)  !< Its bytes.
   logical                      :: ab        !< B's acceptance.

   tg = logical(igBeginDragDropTarget())
   tb = ui_begin_drag_drop_target(ctx)
   call h_check_l('BeginDragDropTarget(' // label // ')', tg, tb)
   if (tg .neqv. tb) error stop 'figure_test_ui_dragdrop: the targets diverged'
   if (.not. tb) return
   ntarget = ntarget + 1_int32
   p = igAcceptDragDropPayload(data_type // c_null_char, 0_c_int)
   ab = ui_accept_drag_drop_payload(ctx, data_type)
   call h_check_l('AcceptDragDropPayload(' // label // ')', c_associated(p), ab)
   if (c_associated(p) .and. ab) then
      call c_f_pointer(p, dp)
      call c_f_pointer(dp%data, bytes, [dp%data_size])
      call h_check_i(label // ' delivered size', int(dp%data_size, int32), ctx%dd_payload_data_size)
      if (int(dp%data_size, int32) == ctx%dd_payload_data_size) then
         if (any(bytes /= ctx%dd_payload_data(1:ctx%dd_payload_data_size))) &
            call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': the bytes delivered differ')
      endif
      call log_event(label)
   endif
   call igEndDragDropTarget()
   call ui_end_drag_drop_target(ctx)
   endsubroutine target

   subroutine swatch(label, col, flags)
   !< `ColorButton(label, col, flags)` on both sides (a source of its colour when dragged).
   character(len=*), intent(in) :: label  !< Label.
   real(c_float),    intent(in) :: col(4) !< Colour.
   integer(int32),   intent(in) :: flags  !< `ImGuiColorEditFlags`.
   logical                      :: pg, pb !< Results.

   pg = logical(igColorButton(label // c_null_char, im_vec4(col(1), col(2), col(3), col(4)), int(flags, c_int), &
                              im_vec2(0.0_c_float, 0.0_c_float)))
   pb = ui_color_button(ctx, label, col, flags)
   call h_pressed(label, pg, pb)
   call h_status(label)
   endsubroutine swatch

   subroutine payload_cmp()
   !< `GetDragDropPayload()` on both sides: active, type, size, bytes, source ID, data frame, preview, delivery.
   type(c_ptr)                 :: p       !< Dear ImGui's payload.
   type(dear_payload), pointer :: dp      !< ... mapped.
   integer(int8),      pointer :: bytes(:) !< Its bytes.
   character(len=32)           :: dtype   !< Its type.
   integer(int32)              :: k       !< Counter.
   logical                     :: pb      !< B's.

   p = igGetDragDropPayload()
   pb = ui_get_drag_drop_payload(ctx)
   call h_check_l('GetDragDropPayload', c_associated(p), pb)
   if (.not. (c_associated(p) .and. pb)) return
   npayload = npayload + 1_int32
   call c_f_pointer(p, dp)
   dtype = ''
   do k = 1_int32, 32_int32
      if (dp%data_type(k) == c_null_char) exit
      dtype(k:k) = dp%data_type(k)
   enddo
   if (dtype /= ctx%dd_payload_data_type) call h_fail('frame ' // itoa(frame_now) // ': the payload''s type differs')
   call h_check_i('payload size', int(dp%data_size, int32), ctx%dd_payload_data_size)
   call h_check_i('payload source', int(dp%source_id, int32), ctx%dd_payload_source_id)
   call h_check_i('payload frame (from the frame)', int(dp%data_frame_count - igGetFrameCount(), int32), &
                  ctx%dd_payload_data_frame_count - ctx%frame_count)
   call h_check_l('payload preview', logical(dp%preview), ctx%dd_payload_preview)
   call h_check_l('payload delivery', logical(dp%delivery), ctx%dd_payload_delivery)
   if (ctx%dd_payload_preview) npreview = npreview + 1_int32
   if (int(dp%data_size, int32) == ctx%dd_payload_data_size .and. dp%data_size > 0) then
      call c_f_pointer(dp%data, bytes, [dp%data_size])
      if (any(bytes /= ctx%dd_payload_data(1:ctx%dd_payload_data_size))) &
         call h_fail('frame ' // itoa(frame_now) // ': the payload''s bytes differ')
   endif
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
!< figure_test_ui_dragdrop, the Fortran core's drag and drop against Dear ImGui's: sources, payloads, targets.
!<
!< szaghi/figure#15 P22: see figure_test_ui_dragdrop_state.
use figure_test_ui_dragdrop_state, only : run

implicit none

call run()
endprogram figure_test_ui_dragdrop
