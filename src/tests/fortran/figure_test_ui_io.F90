!< figure_test_ui_io, the Fortran core's input state (figure_ui_io) against Dear ImGui's IO, frame by frame.
program figure_test_ui_io
!< figure_test_ui_io, the Fortran core's input state (figure_ui_io) against Dear ImGui's IO, frame by frame.
!<
!< szaghi/figure#15 P17, Implementation B. A headless application runs NF frames; before each frame the same scripted
!< events are queued to Dear ImGui's IO (cimgui's `ImGuiIO_Add*Event`, `AddInputCharacter`, `AddInputCharactersUTF8`)
!< and to an `io_state` (`io_add_*`); after Dear ImGui's `NewFrame`, `io_new_frame` runs with the frame's `DeltaTime`
!< and `WantTextInput` read from Dear ImGui's IO, and the two states are compared, every value equal bit for bit:
!< the time, the mouse position and delta, the wheel, the mouse source, each button's down, clicked, released,
!< double-clicked, click count, last click count, click time, release time, click position, down durations and drag
!< distances, the modifiers, the focus loss, the frame's characters, and each of the 155 named keys' down state,
!< durations and analog value (Dear ImGui's IO read at the offsets of its `ImGuiIO`, 1.93, checked at run time against
!< `GetMousePos`, `IsMouseDown`, `GetMouseClickedCount`, `IsKeyDown` and the configuration's defaults).
!<
!< The script: moves (floored, repeated ones dropped, no mouse and back), presses and releases of the five buttons,
!< several in one frame trickled over the next frames (down and up in one frame, down-up-down-up: a double and a
!< triple click), clicks within and beyond the double-click time and distance, a drag, wheels (summed in a frame, cut
!< by a move or a button), a touch screen's button after a move; keys with the modifiers given as `ImGuiMod_*`, a key
!< pressed and released in one frame, analog values, repeated events dropped, keys and buttons mixed; UTF-8 text (two-,
!< three- and four-byte characters, invalid sequences), a code point above U+FFFF, a NUL; the focus lost (every key and
!< button released) and regained; and, with a text field active in Dear ImGui's window (`WantTextInput`), keys and
!< characters typed fast, interleaved as Dear ImGui's trickle rule interleaves them.
!<
!< The script's reach is checked too: two more `io_state`s take the same events, one without trickling
!< (`config_input_trickle_event_queue` false), one never told of the text field (`want_text_input` absent); each must
!< differ from Dear ImGui's on some frame, the click count must reach 3, a double click must be seen on two frames
!< at least, and `WantTextInput` must be set on 20 frames at least.
!<
!< G3 H9: on every frame, each button's drag delta (`GetMouseDragDelta` against `io_get_mouse_drag_delta`, at lock
!< thresholds -1, 0, 3 and 40 pixels) to the bit, some of them not zero; during the right button's drag the delta is
!< reset (`ResetMouseDragDelta` against `io_reset_mouse_drag_delta`), the frames after compared as before.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_f_pointer, c_float, c_funptr, c_int, c_int16_t, &
                                        c_int8_t, c_null_char, c_null_funptr, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object
use figure_cimgui, only : im_vec2, igBegin, igEnd, igGetIO_Nil, igGetMouseClickedCount, igGetMousePos, igGetTime, &
                          igGetMouseDragDelta, igResetMouseDragDelta, &
                          igIsKeyDown_Nil, igIsMouseDown_Nil, igSetKeyboardFocusHere, igSetNextWindowPos
use figure_cimgui_enums, only : ImGuiKey_A, ImGuiKey_B, ImGuiKey_C, ImGuiKey_K, ImGuiKey_Z, ImGuiKey_Space, &
                                ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_Home, ImGuiKey_LeftCtrl,   &
                                ImGuiKey_LeftShift, ImGuiKey_F5, ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, &
                                ImGuiMod_Super, ImGuiKey_MouseLeft
use figure_ui_io, only : io_state, io_add_char, io_add_chars_utf8, io_add_focus, io_add_key, io_add_key_analog, &
                         io_add_mouse_button, io_add_mouse_pos, io_add_mouse_source, io_add_mouse_wheel,        &
                         io_end_frame, io_new_frame, io_key_index, IO_KEYS, IO_MOUSE_BUTTONS,                   &
                         io_get_mouse_drag_delta, io_reset_mouse_drag_delta,                                    &
                         IO_MOUSE_SOURCE_MOUSE, IO_MOUSE_SOURCE_TOUCH

implicit none

interface
   subroutine ImGuiIO_AddMousePosEvent(self, x, y) bind(C, name='ImGuiIO_AddMousePosEvent')
   !< ImGuiIO::AddMousePosEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self !< C `ImGuiIO*`.
   real(c_float), value :: x    !< C `float`.
   real(c_float), value :: y    !< C `float`.
   endsubroutine ImGuiIO_AddMousePosEvent

   subroutine ImGuiIO_AddMouseButtonEvent(self, button, down) bind(C, name='ImGuiIO_AddMouseButtonEvent')
   !< ImGuiIO::AddMouseButtonEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self   !< C `ImGuiIO*`.
   integer(c_int),  value :: button !< C `int`.
   logical(c_bool), value :: down   !< C `bool`.
   endsubroutine ImGuiIO_AddMouseButtonEvent

   subroutine ImGuiIO_AddMouseWheelEvent(self, wheel_x, wheel_y) bind(C, name='ImGuiIO_AddMouseWheelEvent')
   !< ImGuiIO::AddMouseWheelEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self    !< C `ImGuiIO*`.
   real(c_float), value :: wheel_x !< C `float`.
   real(c_float), value :: wheel_y !< C `float`.
   endsubroutine ImGuiIO_AddMouseWheelEvent

   subroutine ImGuiIO_AddMouseSourceEvent(self, source) bind(C, name='ImGuiIO_AddMouseSourceEvent')
   !< ImGuiIO::AddMouseSourceEvent, imgui.h.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self   !< C `ImGuiIO*`.
   integer(c_int), value :: source !< C `ImGuiMouseSource`.
   endsubroutine ImGuiIO_AddMouseSourceEvent

   subroutine ImGuiIO_AddKeyEvent(self, key, down) bind(C, name='ImGuiIO_AddKeyEvent')
   !< ImGuiIO::AddKeyEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   endsubroutine ImGuiIO_AddKeyEvent

   subroutine ImGuiIO_AddKeyAnalogEvent(self, key, down, v) bind(C, name='ImGuiIO_AddKeyAnalogEvent')
   !< ImGuiIO::AddKeyAnalogEvent, imgui.h.
   import :: c_bool, c_float, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   real(c_float),   value :: v    !< C `float`.
   endsubroutine ImGuiIO_AddKeyAnalogEvent

   subroutine ImGuiIO_AddFocusEvent(self, focused) bind(C, name='ImGuiIO_AddFocusEvent')
   !< ImGuiIO::AddFocusEvent, imgui.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr),     value :: self    !< C `ImGuiIO*`.
   logical(c_bool), value :: focused !< C `bool`.
   endsubroutine ImGuiIO_AddFocusEvent

   subroutine ImGuiIO_AddInputCharacter(self, c) bind(C, name='ImGuiIO_AddInputCharacter')
   !< ImGuiIO::AddInputCharacter, imgui.h.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< C `ImGuiIO*`.
   integer(c_int), value :: c    !< C `unsigned int`.
   endsubroutine ImGuiIO_AddInputCharacter

   subroutine ImGuiIO_AddInputCharactersUTF8(self, str) bind(C, name='ImGuiIO_AddInputCharactersUTF8')
   !< ImGuiIO::AddInputCharactersUTF8, imgui.h.
   import :: c_char, c_ptr
   implicit none
   type(c_ptr),            value      :: self   !< C `ImGuiIO*`.
   character(kind=c_char), intent(in) :: str(*) !< C `const char*`.
   endsubroutine ImGuiIO_AddInputCharactersUTF8

   function igInputText(label, buf, buf_size, flags, callback, user_data) result(res) bind(C, name='igInputText')
   !< ImGui::InputText, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in)    :: label(*)  !< C `const char*`.
   character(kind=c_char), intent(inout) :: buf(*)    !< C `char*`.
   integer(c_size_t),      value         :: buf_size  !< C `size_t`.
   integer(c_int),         value         :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value         :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value         :: user_data !< C `void*`.
   logical(c_bool)                       :: res       !< Result, C `bool`.
   endfunction igInputText
endinterface

! ImGuiIO's members read (imgui.h 1.93, FIGURE's build: offsetof with the library's definitions, x86-64 and aarch64)
integer(int32), parameter :: IO_SIZE = 3080_int32       !< sizeof(ImGuiIO).
integer(int32), parameter :: O_DELTA_TIME = 24_int32    !< DeltaTime.
integer(int32), parameter :: O_TRICKLE = 93_int32       !< ConfigInputTrickleEventQueue.
integer(int32), parameter :: O_DBL_TIME = 120_int32     !< MouseDoubleClickTime.
integer(int32), parameter :: O_DBL_DIST = 124_int32     !< MouseDoubleClickMaxDist.
integer(int32), parameter :: O_WANT_TEXT = 202_int32    !< WantTextInput.
integer(int32), parameter :: O_WANT_SET_POS = 203_int32 !< WantSetMousePos.
integer(int32), parameter :: O_MOUSE_DELTA = 228_int32  !< MouseDelta.
integer(int32), parameter :: O_MOUSE_POS = 248_int32    !< MousePos.
integer(int32), parameter :: O_MOUSE_DOWN = 256_int32   !< MouseDown[5].
integer(int32), parameter :: O_WHEEL = 264_int32        !< MouseWheel.
integer(int32), parameter :: O_WHEEL_H = 268_int32      !< MouseWheelH.
integer(int32), parameter :: O_SOURCE = 272_int32       !< MouseSource.
integer(int32), parameter :: O_KEY_CTRL = 280_int32     !< KeyCtrl, KeyShift, KeyAlt, KeySuper.
integer(int32), parameter :: O_KEY_MODS = 284_int32     !< KeyMods.
integer(int32), parameter :: O_KEYS = 288_int32         !< KeysData[155], 16 bytes each.
integer(int32), parameter :: O_CLICKED_POS = 2780_int32 !< MouseClickedPos[5].
integer(int32), parameter :: O_CLICKED_TIME = 2824_int32 !< MouseClickedTime[5] (double).
integer(int32), parameter :: O_CLICKED = 2864_int32     !< MouseClicked[5].
integer(int32), parameter :: O_DBL_CLICKED = 2869_int32 !< MouseDoubleClicked[5].
integer(int32), parameter :: O_COUNT = 2874_int32       !< MouseClickedCount[5] (ImU16).
integer(int32), parameter :: O_LAST_COUNT = 2884_int32  !< MouseClickedLastCount[5] (ImU16).
integer(int32), parameter :: O_RELEASED = 2894_int32    !< MouseReleased[5].
integer(int32), parameter :: O_RELEASED_TIME = 2904_int32 !< MouseReleasedTime[5] (double).
integer(int32), parameter :: O_DURATION = 2956_int32    !< MouseDownDuration[5].
integer(int32), parameter :: O_DURATION_PREV = 2976_int32 !< MouseDownDurationPrev[5].
integer(int32), parameter :: O_DRAG_ABS = 2996_int32    !< MouseDragMaxDistanceAbs[5].
integer(int32), parameter :: O_DRAG_SQR = 3036_int32    !< MouseDragMaxDistanceSqr[5].
integer(int32), parameter :: O_FOCUS_LOST = 3060_int32  !< AppFocusLost.
integer(int32), parameter :: O_CHARS = 3064_int32       !< InputQueueCharacters (ImVector of 16-bit ImWchar).
integer(int32), parameter :: NCHARS = 64_int32          !< Characters compared per frame at most.
integer(int32), parameter :: NB = IO_MOUSE_BUTTONS      !< Buttons.
integer(int32), parameter :: NV = 90_int32 + NCHARS + 4_int32 * IO_KEYS !< Values compared per frame.
integer(int32), parameter :: NF = 180_int32             !< Frames.
integer(int32), parameter :: TEXT_ON = 118_int32        !< The frame the text field is focused.
integer(int32), parameter :: TEXT_OFF = 160_int32       !< The frame it is no longer drawn.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float) !< FLT_MAX.
type(app_object)              :: app           !< Application.
type(io_state)                :: b             !< B's IO.
type(io_state)                :: b_flat        !< B's IO without trickling (the script must tell it apart).
type(io_state)                :: b_plain       !< B's IO never told of the text field (the same).
integer(int32)                :: nflat, nplain !< Frames where they differ from Dear ImGui's.
integer(int32)                :: max_count     !< Highest click count seen.
integer(int32)                :: ndouble       !< Frames with a double click.
type(c_ptr)                   :: io_ptr        !< Dear ImGui's IO.
integer(c_int8_t), pointer    :: raw(:)        !< Its bytes.
real(real64)                  :: va(NV), vb(NV) !< Dear ImGui's values, B's, this frame.
character(len=32)             :: vname(NV)     !< Each value's name.
character(kind=c_char)        :: tbuf(64)      !< The text field's buffer.
integer(int32)                :: f, i          !< Frame, counter.
integer(int32)                :: nbad          !< Values differing (all frames).
integer(int64)                :: ncmp          !< Values compared.
integer(int32)                :: nwant         !< Frames with WantTextInput.
logical                       :: offsets_ok    !< The offsets read what Dear ImGui's API returns.
logical                       :: test_passed(4) !< Offsets, states, the script's reach, the drag deltas.
integer(int32)                :: ndrag_bad     !< Drag deltas differing (all frames).
integer(int32)                :: ndrag_cmp     !< Drag deltas compared.
integer(int32)                :: ndrag_nonzero !< Drag deltas not zero.
real(c_float), parameter      :: LOCKS(4) = [-1.0_c_float, 0.0_c_float, 3.0_c_float, 40.0_c_float] !< Thresholds.
type(im_vec2)                 :: mp            !< Dear ImGui's mouse position.
real(c_float)                 :: dt            !< The frame's time.
logical                       :: want_text     !< WantTextInput this frame.

call app%init_headless(640_int32, 480_int32)
do i = 1_int32, 3_int32
   if (.not. app%next_frame()) error stop 'figure_test_ui_io: next_frame returned false headless'
enddo
io_ptr = igGetIO_Nil()
call c_f_pointer(io_ptr, raw, [IO_SIZE])
call names()
offsets_ok = rd_bool(O_TRICKLE) .and. rd_f32(O_DBL_TIME) == b%mouse_double_click_time .and. &
             rd_f32(O_DBL_DIST) == b%mouse_double_click_max_dist
if (.not. offsets_ok) write(output_unit, '(A)') 'figure_test_ui_io: the configuration read differs from the defaults'
b%time = igGetTime() ! the frames before: B's time starts where Dear ImGui's is
b_flat%time = b%time
b_flat%config_input_trickle_event_queue = .false.
b_plain%time = b%time
nflat = 0_int32
nplain = 0_int32
max_count = 0_int32
ndouble = 0_int32
tbuf = c_null_char
nbad = 0_int32
ncmp = 0_int64
nwant = 0_int32
ndrag_bad = 0_int32
ndrag_cmp = 0_int32
ndrag_nonzero = 0_int32
do f = 1_int32, NF
   call inject(f)
   call io_end_frame(b)
   call io_end_frame(b_flat)
   call io_end_frame(b_plain)
   if (.not. app%next_frame()) error stop 'figure_test_ui_io: next_frame returned false headless'
   dt = rd_f32(O_DELTA_TIME)
   want_text = rd_bool(O_WANT_TEXT)
   if (want_text) nwant = nwant + 1_int32
   if (rd_bool(O_WANT_SET_POS)) offsets_ok = .false.
   call io_new_frame(b, dt, want_text_input=want_text)
   call io_new_frame(b_flat, dt, want_text_input=want_text)
   call io_new_frame(b_plain, dt)
   call snapshot_imgui(va)
   call snapshot_b(b_flat, vb)
   if (any(va /= vb)) nflat = nflat + 1_int32
   call snapshot_b(b_plain, vb)
   if (any(va /= vb)) nplain = nplain + 1_int32
   call snapshot_b(b, vb)
   max_count = max(max_count, maxval(b%mouse_clicked_count))
   if (any(b%mouse_double_clicked)) ndouble = ndouble + 1_int32
   call check_offsets()
   do i = 1_int32, NV
      ncmp = ncmp + 1_int64
      if (va(i) == vb(i)) cycle
      nbad = nbad + 1_int32
      if (nbad <= 20_int32) write(output_unit, '(A,I0,A,A,A,ES24.16,A,ES24.16)') 'frame ', f, ': ', trim(vname(i)), &
                                                                                ' Dear ImGui', va(i), ', B', vb(i)
   enddo
   call drag_deltas_cmp(f)
   if (f == 32_int32) then ! the right button's drag: its delta reset on both
      call igResetMouseDragDelta(1_c_int)
      call io_reset_mouse_drag_delta(b, 1_int32)
   endif
   call igSetNextWindowPos(im_vec2(400.0_c_float, 300.0_c_float), 0_c_int, im_vec2(0.0_c_float, 0.0_c_float))
   if (igBegin('io window' // c_null_char, c_null_ptr, 0_c_int)) then
      if (f >= TEXT_ON .and. f < TEXT_OFF) then
         if (f == TEXT_ON) call igSetKeyboardFocusHere(0_c_int)
         if (igInputText('text' // c_null_char, tbuf, int(size(tbuf), c_size_t), 0_c_int, c_null_funptr, &
                         c_null_ptr)) continue
      endif
   endif
   call igEnd()
enddo
call app%destroy()
test_passed(1) = offsets_ok
test_passed(2) = nbad == 0_int32
test_passed(3) = nwant >= 20_int32 .and. nflat > 0_int32 .and. nplain > 0_int32 .and. max_count >= 3_int32 .and. &
                 ndouble >= 2_int32
test_passed(4) = ndrag_bad == 0_int32 .and. ndrag_nonzero > 0_int32

write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_io: frames ', NF, ', values compared ', ncmp, &
                                            ', differing ', nbad, ', frames wanting text ', nwant
write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_io: frames differing without trickling ', nflat, &
                                            ', without the text field ', nplain, '; highest click count ', max_count, &
                                            ', frames with a double click ', ndouble
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_io: drag deltas compared ', ndrag_cmp, ', not zero ', &
                                      ndrag_nonzero, ', differing ', ndrag_bad
write(output_unit, '(A,*(L2))') 'figure_test_ui_io checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine drag_deltas_cmp(f)
   !< Each button's drag delta on both sides at each lock threshold, compared to the bit (the values in locals of a
   !< procedure: nvfortran 26.9 loses the `GetMouseDragDelta` result kept in a main program's variable).
   integer(int32), intent(in) :: f     !< Frame.
   type(im_vec2)              :: dd    !< Dear ImGui's drag delta.
   real(c_float)              :: db(2) !< B's.
   integer(int32)             :: j, t  !< Button, threshold.

   do j = 0_int32, NB - 1_int32 ! the drag deltas
      do t = 1_int32, size(LOCKS, kind=int32)
         dd = igGetMouseDragDelta(int(j, c_int), LOCKS(t))
         db = io_get_mouse_drag_delta(b, j, LOCKS(t))
         ndrag_cmp = ndrag_cmp + 1_int32
         if (dd%x /= 0.0_c_float .or. dd%y /= 0.0_c_float) ndrag_nonzero = ndrag_nonzero + 1_int32
         if (dd%x == db(1) .and. dd%y == db(2)) cycle
         ndrag_bad = ndrag_bad + 1_int32
         if (ndrag_bad <= 20_int32) write(output_unit, '(A,I0,A,I0,A,F7.1,A,2ES16.8,A,2ES16.8)') 'frame ', f, &
            ': drag delta of button ', j, ' lock', LOCKS(t), ' Dear ImGui', dd%x, dd%y, ', B', db
      enddo
   enddo
   endsubroutine drag_deltas_cmp

   ! the script

   subroutine inject(f)
   !< The events queued before frame `f`, to both sides.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   ! the mouse
   case (1)
      call e_pos(100.7_c_float, 50.2_c_float)
   case (2)
      call e_pos(100.2_c_float, 50.9_c_float) ! floored to the same: dropped
   case (3)
      call e_btn(0, .true.)
   case (5)
      call e_btn(0, .false.)
   case (7)
      call e_btn(0, .true.) ! down and up in one frame: up trickled to the next
      call e_btn(0, .false.)
   case (12)
      call e_btn(0, .true.) ! down, up, down, up: four frames, a triple click
      call e_btn(0, .false.)
      call e_btn(0, .true.)
      call e_btn(0, .false.)
   case (20)
      call e_pos(120.0_c_float, 60.0_c_float) ! a move, a press, a move (cut), a wheel
      call e_btn(0, .true.)
      call e_pos(125.5_c_float, 61.0_c_float)
      call e_wheel(0.0_c_float, 1.0_c_float)
   case (25)
      call e_wheel(0.0_c_float, 1.0_c_float) ! two wheels summed, a release (cut)
      call e_wheel(0.5_c_float, -2.25_c_float)
      call e_btn(0, .false.)
      call e_wheel(0.0_c_float, 0.0_c_float) ! dropped
   case (30)
      call e_btn(1, .true.) ! a drag with the right button
   case (31)
      call e_pos(200.0_c_float, 210.0_c_float)
   case (32)
      call e_pos(190.0_c_float, 230.0_c_float)
   case (33)
      call e_btn(1, .false.)
      call e_btn(1, .true.) ! a second press at once: the next frame
   case (34)
      call e_btn(1, .false.)
   case (40)
      call e_pos(-FLT_MAX, -FLT_MAX) ! no mouse
   case (42)
      call e_pos(5.0_c_float, 5.0_c_float)
   case (45)
      call e_btn(0, .true.)
   case (46)
      call e_btn(0, .false.)
   case (58)
      call e_pos(9.0_c_float, 8.0_c_float) ! within the double-click's distance and time
      call e_btn(0, .true.)
   case (59)
      call e_btn(0, .false.)
   case (62)
      call e_pos(40.0_c_float, 40.0_c_float) ! beyond the distance
   case (63)
      call e_btn(0, .true.)
      call e_btn(0, .false.)
   case (85)
      call e_btn(0, .true.) ! beyond the time (22 frames)
      call e_btn(0, .false.)
   case (70)
      call e_btn(2, .true.) ! the middle and the extra buttons
      call e_btn(3, .true.)
      call e_btn(4, .true.)
   case (72)
      call e_btn(2, .false.)
      call e_btn(3, .false.)
      call e_btn(4, .false.)
   case (75)
      call e_source(IO_MOUSE_SOURCE_TOUCH) ! a touch: a press after a move waits a frame
      call e_pos(60.0_c_float, 70.0_c_float)
      call e_btn(0, .true.)
   case (77)
      call e_btn(0, .false.)
      call e_source(IO_MOUSE_SOURCE_MOUSE)
      call e_pos(61.0_c_float, 70.0_c_float)
   ! the keys
   case (80)
      call e_key(ImGuiKey_A, .true.)
      call e_char(97)
   case (81)
      call e_key(ImGuiKey_A, .false.)
   case (82)
      call e_key(ImGuiMod_Ctrl, .true.) ! ctrl+c, the c pressed and released in one frame
      call e_key(ImGuiKey_LeftCtrl, .true.)
      call e_key(ImGuiKey_C, .true.)
      call e_key(ImGuiKey_C, .false.)
   case (84)
      call e_key(ImGuiMod_Ctrl, .false.)
      call e_key(ImGuiKey_LeftCtrl, .false.)
      call e_key(ImGuiMod_Shift, .true.)
      call e_key(ImGuiKey_LeftShift, .true.)
      call e_key(ImGuiKey_Z, .true.) ! down, up, down: three frames
      call e_key(ImGuiKey_Z, .false.)
      call e_key(ImGuiKey_Z, .true.)
   case (88)
      call e_key(ImGuiKey_Z, .false.)
      call e_key(ImGuiMod_Shift, .false.)
      call e_key(ImGuiKey_LeftShift, .false.)
      call e_key(ImGuiMod_Alt, .true.)
      call e_key(ImGuiMod_Super, .true.)
   case (90)
      call e_key(ImGuiMod_Alt, .false.)
      call e_key(ImGuiMod_Super, .false.)
      call e_key_analog(ImGuiKey_Space, .true., 0.5_c_float) ! analog values
   case (91)
      call e_key_analog(ImGuiKey_Space, .true., 0.75_c_float)
      call e_key_analog(ImGuiKey_Space, .true., 0.75_c_float) ! dropped
   case (92)
      call e_key(ImGuiKey_Space, .false.)
      call e_key(ImGuiKey_F5, .true.)
      call e_key(ImGuiKey_F5, .true.) ! dropped
      call e_pos(61.0_c_float, 70.0_c_float) ! dropped (the same)
      call e_btn(0, .false.) ! dropped (already up)
   case (93)
      call e_key(ImGuiKey_F5, .false.)
      call e_key(ImGuiKey_B, .true.) ! a key, a button, the key again: the last waits
      call e_btn(0, .true.)
      call e_key(ImGuiKey_B, .false.)
   case (95)
      call e_btn(0, .false.)
   ! text
   case (100)
      call e_utf8('h' // achar(195) // achar(169) // 'llo ' // achar(226) // achar(130) // achar(172) // &
                  achar(240) // achar(159) // achar(152) // achar(128) // achar(195) // 'x' // achar(128) // &
                  achar(237) // achar(160) // achar(128) // achar(224) // achar(129) // achar(129) // achar(226) // &
                  achar(130))
      call e_char(128512) ! above U+FFFF
      call e_char(0)      ! dropped
   case (101)
      call e_char(49) ! a character, a move (cuts), a character
      call e_pos(62.0_c_float, 71.0_c_float)
      call e_char(50)
   case (103)
      call e_wheel(1.0_c_float, 0.0_c_float) ! a wheel then a character
      call e_char(51)
   ! the focus
   case (108)
      call e_key(ImGuiKey_K, .true.)
      call e_btn(1, .true.)
   case (110)
      call e_focus(.false.) ! every key and button released
   case (111)
      call e_focus(.false.) ! dropped
   case (112)
      call e_focus(.true.)
      call e_focus(.false.)
      call e_focus(.true.)
   case (113)
      call e_key(ImGuiKey_K, .false.)
      call e_btn(1, .false.)
   ! a text field active: keys and characters interleaved
   case (125)
      call e_key(ImGuiKey_A, .true.)
      call e_char(97)
      call e_key(ImGuiKey_A, .false.)
      call e_key(ImGuiKey_B, .true.)
      call e_char(98)
      call e_key(ImGuiKey_B, .false.)
   case (130)
      call e_char(120) ! a character, then a key typing none (cut)
      call e_key(ImGuiKey_LeftArrow, .true.)
      call e_key(ImGuiKey_LeftArrow, .false.)
      call e_char(121)
   case (135)
      call e_key(ImGuiKey_RightArrow, .true.) ! a key typing none, then a character (cut)
      call e_char(122)
      call e_key(ImGuiKey_RightArrow, .false.)
   case (140)
      call e_key(ImGuiMod_Ctrl, .true.) ! ctrl+k types none
      call e_key(ImGuiKey_LeftCtrl, .true.)
      call e_char(107)
      call e_key(ImGuiKey_K, .true.)
      call e_key(ImGuiKey_K, .false.)
      call e_char(108)
   case (142)
      call e_key(ImGuiMod_Ctrl, .false.)
      call e_key(ImGuiKey_LeftCtrl, .false.)
   case (145)
      call e_char(65) ! characters and keys typing them, fast
      call e_key(ImGuiKey_Home, .true.)
      call e_key(ImGuiKey_Home, .false.)
      call e_key(ImGuiKey_Z, .true.)
      call e_char(122)
      call e_key(ImGuiKey_Z, .false.)
      call e_char(66)
   case (150)
      call e_key(ImGuiMod_Shift, .true.)
      call e_key(ImGuiKey_A, .true.)
      call e_char(65)
      call e_key(ImGuiKey_A, .false.)
      call e_key(ImGuiMod_Shift, .false.)
   case default
   endselect
   endsubroutine inject

   subroutine e_pos(x, y)
   !< A move, to both sides.
   real(c_float), intent(in) :: x, y !< Position [pixels].

   call ImGuiIO_AddMousePosEvent(io_ptr, x, y)
   call io_add_mouse_pos(b, x, y)
   call io_add_mouse_pos(b_flat, x, y)
   call io_add_mouse_pos(b_plain, x, y)
   endsubroutine e_pos

   subroutine e_btn(button, down)
   !< A button, to both sides.
   integer,       intent(in) :: button !< Button.
   logical,       intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(button, c_int), logical(down, c_bool))
   call io_add_mouse_button(b, int(button, int32), down)
   call io_add_mouse_button(b_flat, int(button, int32), down)
   call io_add_mouse_button(b_plain, int(button, int32), down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel, to both sides.
   real(c_float), intent(in) :: x, y !< Steps.

   call ImGuiIO_AddMouseWheelEvent(io_ptr, x, y)
   call io_add_mouse_wheel(b, x, y)
   call io_add_mouse_wheel(b_flat, x, y)
   call io_add_mouse_wheel(b_plain, x, y)
   endsubroutine e_wheel

   subroutine e_source(source)
   !< The mouse source, to both sides.
   integer(int32), intent(in) :: source !< Source.

   call ImGuiIO_AddMouseSourceEvent(io_ptr, int(source, c_int))
   call io_add_mouse_source(b, source)
   call io_add_mouse_source(b_flat, source)
   call io_add_mouse_source(b_plain, source)
   endsubroutine e_source

   subroutine e_key(key, down)
   !< A key, to both sides.
   integer(c_int), intent(in) :: key  !< Key.
   logical,        intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(io_ptr, key, logical(down, c_bool))
   call io_add_key(b, int(key, int32), down)
   call io_add_key(b_flat, int(key, int32), down)
   call io_add_key(b_plain, int(key, int32), down)
   endsubroutine e_key

   subroutine e_key_analog(key, down, v)
   !< A key's analog value, to both sides.
   integer(c_int), intent(in) :: key  !< Key.
   logical,        intent(in) :: down !< Pressed.
   real(c_float),  intent(in) :: v    !< Value.

   call ImGuiIO_AddKeyAnalogEvent(io_ptr, key, logical(down, c_bool), v)
   call io_add_key_analog(b, int(key, int32), down, v)
   call io_add_key_analog(b_flat, int(key, int32), down, v)
   call io_add_key_analog(b_plain, int(key, int32), down, v)
   endsubroutine e_key_analog

   subroutine e_char(c)
   !< A character, to both sides.
   integer, intent(in) :: c !< Code point.

   call ImGuiIO_AddInputCharacter(io_ptr, int(c, c_int))
   call io_add_char(b, int(c, int32))
   call io_add_char(b_flat, int(c, int32))
   call io_add_char(b_plain, int(c, int32))
   endsubroutine e_char

   subroutine e_utf8(s)
   !< UTF-8 text, to both sides.
   character(len=*), intent(in) :: s !< Text.

   call ImGuiIO_AddInputCharactersUTF8(io_ptr, s // c_null_char)
   call io_add_chars_utf8(b, s)
   call io_add_chars_utf8(b_flat, s)
   call io_add_chars_utf8(b_plain, s)
   endsubroutine e_utf8

   subroutine e_focus(focused)
   !< The focus, to both sides.
   logical, intent(in) :: focused !< Focused.

   call ImGuiIO_AddFocusEvent(io_ptr, logical(focused, c_bool))
   call io_add_focus(b, focused)
   call io_add_focus(b_flat, focused)
   call io_add_focus(b_plain, focused)
   endsubroutine e_focus

   ! the states

   subroutine names()
   !< Each compared value's name.
   integer(int32) :: k, j !< Counters.

   vname(1) = 'time'
   vname(2:3) = ['MousePos.x', 'MousePos.y']
   vname(4:5) = ['MouseDelta.x', 'MouseDelta.y']
   vname(6:8) = [character(len=32) :: 'MouseWheel', 'MouseWheelH', 'MouseSource']
   do j = 0_int32, NB - 1_int32
      write(vname(9 + j), '(A,I0,A)') 'MouseDown[', j, ']'
      write(vname(14 + j), '(A,I0,A)') 'MouseClicked[', j, ']'
      write(vname(19 + j), '(A,I0,A)') 'MouseReleased[', j, ']'
      write(vname(24 + j), '(A,I0,A)') 'MouseDoubleClicked[', j, ']'
      write(vname(29 + j), '(A,I0,A)') 'MouseClickedCount[', j, ']'
      write(vname(34 + j), '(A,I0,A)') 'MouseClickedLastCount[', j, ']'
      write(vname(39 + j), '(A,I0,A)') 'MouseClickedTime[', j, ']'
      write(vname(44 + j), '(A,I0,A)') 'MouseReleasedTime[', j, ']'
      write(vname(49 + 2 * j), '(A,I0,A)') 'MouseClickedPos[', j, '].x'
      write(vname(50 + 2 * j), '(A,I0,A)') 'MouseClickedPos[', j, '].y'
      write(vname(59 + j), '(A,I0,A)') 'MouseDownDuration[', j, ']'
      write(vname(64 + j), '(A,I0,A)') 'MouseDownDurationPrev[', j, ']'
      write(vname(69 + 2 * j), '(A,I0,A)') 'MouseDragMaxDistanceAbs[', j, '].x'
      write(vname(70 + 2 * j), '(A,I0,A)') 'MouseDragMaxDistanceAbs[', j, '].y'
      write(vname(79 + j), '(A,I0,A)') 'MouseDragMaxDistanceSqr[', j, ']'
   enddo
   vname(84:90) = [character(len=32) :: 'KeyCtrl', 'KeyShift', 'KeyAlt', 'KeySuper', 'KeyMods', 'AppFocusLost', &
                   'InputQueueCharacters.Size']
   do j = 1_int32, NCHARS
      write(vname(90 + j), '(A,I0,A)') 'InputQueueCharacters[', j - 1_int32, ']'
   enddo
   do k = 0_int32, IO_KEYS - 1_int32
      j = 90_int32 + NCHARS + 4_int32 * k
      write(vname(j + 1), '(A,I0,A)') 'KeysData[', k, '].Down'
      write(vname(j + 2), '(A,I0,A)') 'KeysData[', k, '].DownDuration'
      write(vname(j + 3), '(A,I0,A)') 'KeysData[', k, '].DownDurationPrev'
      write(vname(j + 4), '(A,I0,A)') 'KeysData[', k, '].AnalogValue'
   enddo
   endsubroutine names

   subroutine snapshot_imgui(v)
   !< Dear ImGui's values, from its IO's bytes.
   real(real64), intent(out)       :: v(NV) !< Values.
   integer(c_int16_t), pointer     :: wc(:) !< The characters.
   type(c_ptr)                     :: p     !< Their data.
   integer(int32)                  :: j, k, n !< Counters, characters.

   v = 0.0_real64
   v(1) = igGetTime()
   v(2) = rd_f32(O_MOUSE_POS)
   v(3) = rd_f32(O_MOUSE_POS + 4_int32)
   v(4) = rd_f32(O_MOUSE_DELTA)
   v(5) = rd_f32(O_MOUSE_DELTA + 4_int32)
   v(6) = rd_f32(O_WHEEL)
   v(7) = rd_f32(O_WHEEL_H)
   v(8) = rd_i32(O_SOURCE)
   do j = 0_int32, NB - 1_int32
      v(9 + j) = b2r(rd_bool(O_MOUSE_DOWN + j))
      v(14 + j) = b2r(rd_bool(O_CLICKED + j))
      v(19 + j) = b2r(rd_bool(O_RELEASED + j))
      v(24 + j) = b2r(rd_bool(O_DBL_CLICKED + j))
      v(29 + j) = rd_u16(O_COUNT + 2_int32 * j)
      v(34 + j) = rd_u16(O_LAST_COUNT + 2_int32 * j)
      v(39 + j) = rd_f64(O_CLICKED_TIME + 8_int32 * j)
      v(44 + j) = rd_f64(O_RELEASED_TIME + 8_int32 * j)
      v(49 + 2 * j) = rd_f32(O_CLICKED_POS + 8_int32 * j)
      v(50 + 2 * j) = rd_f32(O_CLICKED_POS + 8_int32 * j + 4_int32)
      v(59 + j) = rd_f32(O_DURATION + 4_int32 * j)
      v(64 + j) = rd_f32(O_DURATION_PREV + 4_int32 * j)
      v(69 + 2 * j) = rd_f32(O_DRAG_ABS + 8_int32 * j)
      v(70 + 2 * j) = rd_f32(O_DRAG_ABS + 8_int32 * j + 4_int32)
      v(79 + j) = rd_f32(O_DRAG_SQR + 4_int32 * j)
   enddo
   do j = 0_int32, 3_int32
      v(84 + j) = b2r(rd_bool(O_KEY_CTRL + j))
   enddo
   v(88) = rd_i32(O_KEY_MODS)
   v(89) = b2r(rd_bool(O_FOCUS_LOST))
   n = rd_i32(O_CHARS)
   v(90) = n
   if (n > 0_int32) then
      p = transfer(raw(O_CHARS + 9:O_CHARS + 16), p)
      call c_f_pointer(p, wc, [n])
      do j = 1_int32, min(n, NCHARS)
         v(90 + j) = iand(int(wc(j), int32), 65535_int32)
      enddo
   endif
   do k = 0_int32, IO_KEYS - 1_int32
      j = 90_int32 + NCHARS + 4_int32 * k
      v(j + 1) = b2r(rd_bool(O_KEYS + 16_int32 * k))
      v(j + 2) = rd_f32(O_KEYS + 16_int32 * k + 4_int32)
      v(j + 3) = rd_f32(O_KEYS + 16_int32 * k + 8_int32)
      v(j + 4) = rd_f32(O_KEYS + 16_int32 * k + 12_int32)
   enddo
   endsubroutine snapshot_imgui

   subroutine snapshot_b(b, v)
   !< B's values.
   type(io_state), intent(in) :: b      !< B's IO.
   real(real64),   intent(out) :: v(NV) !< Values.
   integer(int32)            :: j, k   !< Counters.

   v = 0.0_real64
   v(1) = b%time
   v(2) = b%mouse_pos(1)
   v(3) = b%mouse_pos(2)
   v(4) = b%mouse_delta(1)
   v(5) = b%mouse_delta(2)
   v(6) = b%mouse_wheel
   v(7) = b%mouse_wheel_h
   v(8) = b%mouse_source
   do j = 0_int32, NB - 1_int32
      v(9 + j) = b2r(b%mouse_down(j))
      v(14 + j) = b2r(b%mouse_clicked(j))
      v(19 + j) = b2r(b%mouse_released(j))
      v(24 + j) = b2r(b%mouse_double_clicked(j))
      v(29 + j) = b%mouse_clicked_count(j)
      v(34 + j) = b%mouse_clicked_last_count(j)
      v(39 + j) = b%mouse_clicked_time(j)
      v(44 + j) = b%mouse_released_time(j)
      v(49 + 2 * j) = b%mouse_clicked_pos(1, j)
      v(50 + 2 * j) = b%mouse_clicked_pos(2, j)
      v(59 + j) = b%mouse_down_duration(j)
      v(64 + j) = b%mouse_down_duration_prev(j)
      v(69 + 2 * j) = b%mouse_drag_max_distance_abs(1, j)
      v(70 + 2 * j) = b%mouse_drag_max_distance_abs(2, j)
      v(79 + j) = b%mouse_drag_max_distance_sqr(j)
   enddo
   v(84) = b2r(b%key_ctrl)
   v(85) = b2r(b%key_shift)
   v(86) = b2r(b%key_alt)
   v(87) = b2r(b%key_super)
   v(88) = b%key_mods
   v(89) = b2r(b%app_focus_lost)
   v(90) = b%n_chars
   do j = 1_int32, min(b%n_chars, NCHARS)
      v(90 + j) = b%chars(j)
   enddo
   do k = 0_int32, IO_KEYS - 1_int32
      j = 90_int32 + NCHARS + 4_int32 * k
      v(j + 1) = b2r(b%key_down(k))
      v(j + 2) = b%key_down_duration(k)
      v(j + 3) = b%key_down_duration_prev(k)
      v(j + 4) = b%key_analog(k)
   enddo
   endsubroutine snapshot_b

   subroutine check_offsets()
   !< The offsets read what Dear ImGui's API returns (position, buttons, click counts, keys).
   integer(int32) :: j !< Button, key.

   mp = igGetMousePos()
   if (mp%x /= rd_f32(O_MOUSE_POS) .or. mp%y /= rd_f32(O_MOUSE_POS + 4_int32)) offsets_ok = .false.
   do j = 0_int32, NB - 1_int32
      if (logical(igIsMouseDown_Nil(int(j, c_int))) .neqv. rd_bool(O_MOUSE_DOWN + j)) offsets_ok = .false.
      if (int(igGetMouseClickedCount(int(j, c_int)), int32) /= int(rd_u16(O_COUNT + 2_int32 * j), int32)) &
         offsets_ok = .false.
      if (rd_f32(O_DURATION + 4_int32 * j) /= rd_f32(O_KEYS + 16_int32 * (ImGuiKey_MouseLeft - 512 + j) + 4_int32)) &
         offsets_ok = .false.
   enddo
   do j = 0_int32, 4_int32 ! not with the text field active: it may own the keys (IsKeyDown then false)
      if (f >= TEXT_ON) exit
      if (logical(igIsKeyDown_Nil(int(ImGuiKey_A + j, c_int))) .neqv. &
          rd_bool(O_KEYS + 16_int32 * (io_key_index(int(ImGuiKey_A, int32) + j)))) offsets_ok = .false.
   enddo
   if (.not. offsets_ok .and. f <= 2_int32) write(output_unit, '(A,I0)') 'figure_test_ui_io: offsets wrong at frame ', f
   endsubroutine check_offsets

   pure function b2r(l) result(r)
   !< A logical as 1 or 0.
   logical, intent(in) :: l !< Logical.
   real(real64)        :: r !< 1 or 0.

   r = merge(1.0_real64, 0.0_real64, l)
   endfunction b2r

   function rd_f32(off) result(r)
   !< A `float` of the IO at a byte offset.
   integer(int32), intent(in) :: off !< Offset.
   real(c_float)              :: r   !< Value.

   r = transfer(raw(off + 1:off + 4), r)
   endfunction rd_f32

   function rd_f64(off) result(r)
   !< A `double` of the IO at a byte offset.
   integer(int32), intent(in) :: off !< Offset.
   real(c_double)             :: r   !< Value.

   r = transfer(raw(off + 1:off + 8), r)
   endfunction rd_f64

   function rd_i32(off) result(r)
   !< An `int` of the IO at a byte offset.
   integer(int32), intent(in) :: off !< Offset.
   integer(int32)             :: r   !< Value.

   r = transfer(raw(off + 1:off + 4), r)
   endfunction rd_i32

   function rd_u16(off) result(r)
   !< An `ImU16` of the IO at a byte offset.
   integer(int32), intent(in) :: off !< Offset.
   real(real64)               :: r   !< Value.
   integer(c_int16_t)         :: h   !< Bits.

   h = transfer(raw(off + 1:off + 2), h)
   r = real(iand(int(h, int32), 65535_int32), real64)
   endfunction rd_u16

   function rd_bool(off) result(r)
   !< A `bool` of the IO at a byte offset.
   integer(int32), intent(in) :: off !< Offset.
   logical                    :: r   !< Value.

   r = raw(off + 1) /= 0_c_int8_t
   endfunction rd_bool
endprogram figure_test_ui_io
