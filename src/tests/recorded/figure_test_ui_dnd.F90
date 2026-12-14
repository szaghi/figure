!< figure_test_ui_dnd_state, figure_test_ui_dnd's UI, events and checks.
module figure_test_ui_dnd_state
!< figure_test_ui_dnd_state, figure_test_ui_dnd's UI, events and checks.
!<
!< szaghi/figure#15 G3 H9, FIGURE's drag and drop of text payloads on implementation B (figure_ui_widgets_figure's
!< `ui_fig_dnd_source`, `ui_fig_dnd_target`, `ui_fig_dnd_payload`, `ui_fig_dnd_dragging`, the port of
!< native/figure_dnd.cpp over figure_ui_dragdrop), szaghi/figure#15 P27 (K12): checked against the values recorded from
!< B where it equalled the native layer's on Dear ImGui (`fig_dnd_source`, `fig_dnd_target`, `fig_dnd_payload`,
!< `fig_dnd_dragging`), through figure_ui_pop_harness and figure_test_expect: the frames' draw lists to the bit, the last
!< picture at 0 pixels over threshold 2. The UI: in one window the
!< sources, a button (a text payload of type `NUMS`, a preview text) and a text without an ID (`SourceAllowNullID`:
!< its payload, of type `TEXT`, shown as the preview); in another the targets, a button of `NUMS`, a selectable and a
!< text without an ID of `TEXT`.
!<
!< The scripted mouse drags each source onto a target of its type (delivered), one onto a target of another type (not
!< delivered) and one into the void. Checked on each frame: the statuses, each source's `dragging`, each target's
!< delivered length, the payload read (all of it, then the second read empty), the dragging of both types; on the
!< first frame the statuses of the types refused (none, more than 32 characters, starting with `_`).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_test_expect, only : expect
use figure_ui_widgets_figure, only : ui_fig_dnd_dragging, ui_fig_dnd_payload, ui_fig_dnd_source, ui_fig_dnd_target, &
                                     ui_fig_dnd_type_error
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32),   parameter :: NF = 80_int32                 !< Frames.
character(len=*), parameter :: PLAIN = 'Plain words'         !< The text source (its payload).
character(len=*), parameter :: NUMS = 'three one four one'   !< The button's payload.
integer(int32)              :: nsource = 0_int32 !< Frames a source was dragged.
integer(int32)              :: ndragging = 0_int32 !< Frames a type was being dragged.
integer(int32)              :: nlog = 0_int32    !< Deliveries logged.
character(len=24)           :: ev_label(16) = '' !< Deliveries: target.
integer(int32)              :: ev_frame(16) = 0_int32 !< Deliveries: frame.
logical                     :: types_ok = .false. !< The refused types refused.

contains
   subroutine run()
   !< The test.
   logical            :: ok  !< Passed.
   integer(int32)     :: k   !< Counter.
   character(len=256) :: evs !< The deliveries as text.

   call h_run('figure_test_ui_dnd', NF, inject, script)
   evs = ''
   do k = 1_int32, nlog
      evs = trim(evs) // ' ' // itoa(ev_frame(k)) // ':' // trim(ev_label(k))
   enddo
   write(output_unit, '(A,I0,A,I0,A,L1)') 'figure_test_ui_dnd: frames with a source dragged ', nsource, &
      ', with a type dragged ', ndragging, ', types refused ', types_ok
   write(output_unit, '(2A)') 'figure_test_ui_dnd: deliveries (frame:target)', trim(evs)
   ok = h_summary_line(NF) .and. nsource > 10_int32 .and. ndragging > 10_int32 .and. types_ok .and. nlog == 3_int32
   ok = ok .and. ev_label(1) == 'Drop numbers' .and. ev_label(2) == 'Drop words' .and. ev_label(3) == 'Any'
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
   real(c_float)              :: a(4), b(4), p0(2), p1(2), t !< Rects, points, fraction.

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
   call drag(f, 20_int32, PLAIN, 'Drop words', 6_int32, 3_int32)
   call drag(f, 35_int32, 'Drag me', 'Drop words', 6_int32, 3_int32) ! a target of another type
   call drag(f, 50_int32, 'Drag me', '', 6_int32, 3_int32)            ! released in the void
   call drag(f, 62_int32, PLAIN, 'Any', 6_int32, 3_int32)            ! a target without an ID
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   if (f == 1_int32) call refused_types()
   call h_window('Sources', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vb)
   if (vb) then
      if (h_button('Drag me')) continue
      call source('Drag me', 'NUMS', NUMS, 'Four numbers')
      call h_text(PLAIN)
      call source(PLAIN, 'TEXT', PLAIN)
   endif
   call h_end()
   call h_window('Targets', 400.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vb)
   if (vb) then
      if (h_button('Drop numbers')) continue
      call target('Drop numbers', 'NUMS')
      if (h_sel('Drop words')) continue
      call target('Drop words', 'TEXT')
      call h_text('Any')
      call target('Any', 'TEXT')
   endif
   call h_end()
   call dragging_cmp('NUMS')
   call dragging_cmp('TEXT')
   endsubroutine script

   subroutine refused_types()
   !< The types the native layer refuses, refused (status 2), nothing begun.
   character(len=*), parameter :: LONG = 'abcdefghijklmnopqrstuvwxyz0123456' !< 33 characters.
   integer(int32)              :: sb, n !< Status, length.
   logical                     :: db    !< Dragging.

   types_ok = .true.
   sb = ui_fig_dnd_source(ctx, '', 'x', db)
   types_ok = types_ok .and. sb == 2_int32 .and. len(ui_fig_dnd_type_error('', 'ig_drag_source')) > 0
   sb = ui_fig_dnd_source(ctx, LONG, 'x', db)
   types_ok = types_ok .and. sb == 2_int32
   sb = ui_fig_dnd_target(ctx, '_COL4F', n)
   types_ok = types_ok .and. sb == 2_int32 .and. n == -1_int32
   types_ok = types_ok .and. len(ui_fig_dnd_type_error('NUMS', 'ig_drop_target')) == 0
   endsubroutine refused_types

   subroutine source(label, type, payload, preview)
   !< The last item as a source of a text payload (FIGURE's `ig_drag_source`), checked.
   character(len=*), intent(in)           :: label   !< The item.
   character(len=*), intent(in)           :: type    !< Payload's type.
   character(len=*), intent(in)           :: payload !< Payload.
   character(len=*), intent(in), optional :: preview !< Preview's text.
   integer(int32)                         :: sb      !< Status.
   logical                                :: db      !< Dragging.

   if (present(preview)) then
      sb = ui_fig_dnd_source(ctx, type, payload, db, preview)
   else
      sb = ui_fig_dnd_source(ctx, type, payload, db)
   endif
   call h_check_i('fig_dnd_source(' // label // ') status', sb)
   call h_check_l('fig_dnd_source(' // label // ') dragging', db)
   if (db) nsource = nsource + 1_int32
   endsubroutine source

   subroutine target(label, type)
   !< The last item as a drop target of a type (FIGURE's `ig_drop_target`), checked; a delivery's payload read, checked
   !< and logged.
   character(len=*), intent(in) :: label  !< The item.
   character(len=*), intent(in) :: type   !< Type accepted.
   integer(int32)               :: sb, nb !< Status, length.
   character(len=64)            :: pb     !< Payload read.

   sb = ui_fig_dnd_target(ctx, type, nb)
   call h_check_i('fig_dnd_target(' // label // ') status', sb)
   call h_check_i('fig_dnd_target(' // label // ') length', nb)
   if (nb < 0_int32) return
   pb = ' '
   call ui_fig_dnd_payload(pb(1:min(nb, 64_int32)))
   call expect(fl() // label // ': payload read', pb(1:min(nb, 64_int32)))
   pb = repeat('#', 64) ! read again: forgotten, nothing copied
   call ui_fig_dnd_payload(pb)
   if (pb /= repeat('#', 64)) &
      call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': a payload read twice')
   if (nlog >= size(ev_frame, kind=int32)) return
   nlog = nlog + 1_int32
   ev_frame(nlog) = frame_now
   ev_label(nlog) = label
   endsubroutine target

   subroutine dragging_cmp(type)
   !< `fig_dnd_dragging(type)`, checked.
   character(len=*), intent(in) :: type !< Type.
   logical                      :: db   !< Result.

   db = ui_fig_dnd_dragging(ctx, type)
   call h_check_l('fig_dnd_dragging(' // type // ')', db)
   if (db) ndragging = ndragging + 1_int32
   endsubroutine dragging_cmp
endmodule figure_test_ui_dnd_state

program figure_test_ui_dnd
!< figure_test_ui_dnd, FIGURE's drag and drop of text payloads (native/figure_dnd.cpp) on the Fortran core, recorded.
!<
!< szaghi/figure#15 G3 H9, P27 (K12): see figure_test_ui_dnd_state.
use figure_test_ui_dnd_state, only : run

implicit none

call run()
endprogram figure_test_ui_dnd
