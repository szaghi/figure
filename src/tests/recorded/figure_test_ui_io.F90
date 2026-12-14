!< figure_test_ui_io, the Fortran core's input state (figure_ui_io), frame by frame, against recorded values.
program figure_test_ui_io
!< figure_test_ui_io, the Fortran core's input state (figure_ui_io), frame by frame, against recorded values.
!<
!< szaghi/figure#15 P17, P27 (K12): implementation B's input state, checked against the values recorded from B where it
!< equalled Dear ImGui's IO bit for bit (figure_test_expect, src/tests/data/sbs). A headless application gives the
!< fonts and the time its frames reached; NF frames run; before each frame the same scripted events are queued to an
!< `io_state` (`io_add_*`) and to a B context (`ui_context`, set up as Dear ImGui's was: figure_test_b_ui) that builds
!< the UI Dear ImGui built (a window, then a text field focused by `SetKeyboardFocusHere`), whose `WantTextInput` the
!< `io_state` takes, as it took Dear ImGui's. After the context's `NewFrame`, `io_new_frame` runs with the headless time
!< step and that `WantTextInput`, and the state is checked, frame by frame (each value recorded when it changes): the
!< time, the mouse position and delta, the wheel, the mouse source (`mouse`), per button its down, clicked, released,
!< double-clicked, click count, last click count, click time, release time, click position, down durations and drag
!< distances (`button <j>`), the modifiers and the focus loss (`keys and focus`), the frame's characters (`characters`,
!< their count then the code points), and each of the 155 named keys' down state, durations and analog value
!< (`key <k>`); `WantTextInput` itself (`want text input`); once, the time the frames start from and the
!< configuration's defaults (trickling, the double click's time and distance).
!<
!< The script: moves (floored, repeated ones dropped, no mouse and back), presses and releases of the five buttons,
!< several in one frame trickled over the next frames (down and up in one frame, down-up-down-up: a double and a
!< triple click), clicks within and beyond the double-click time and distance, a drag, wheels (summed in a frame, cut
!< by a move or a button), a touch screen's button after a move; keys with the modifiers given as `ImGuiMod_*`, a key
!< pressed and released in one frame, analog values, repeated events dropped, keys and buttons mixed; UTF-8 text (two-,
!< three- and four-byte characters, invalid sequences), a code point above U+FFFF, a NUL; the focus lost (every key and
!< button released) and regained; and, with the text field active (`WantTextInput`), keys and characters typed fast,
!< interleaved as the trickle rule interleaves them.
!<
!< The script's reach is checked too (B's own checks): two more `io_state`s take the same events, one without trickling
!< (`config_input_trickle_event_queue` false), one never told of the text field (`want_text_input` absent); each must
!< differ from the first on some frame, the click count must reach 3, a double click must be seen on two frames at
!< least, and `WantTextInput` must be set on 20 frames at least.
!<
!< G3 H9: on every frame, each button's drag delta (`io_get_mouse_drag_delta`, at lock thresholds -1, 0, 3 and 40
!< pixels; `drag deltas`), some of them not zero; during the right button's drag the delta is reset
!< (`io_reset_mouse_drag_delta`), the frames after checked as before.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiKey_A, ImGuiKey_B, ImGuiKey_C, ImGuiKey_K, ImGuiKey_Z, ImGuiKey_Space, &
                                ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_Home, ImGuiKey_LeftCtrl,   &
                                ImGuiKey_LeftShift, ImGuiKey_F5, ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, &
                                ImGuiMod_Super
use figure_core_state, only : cs_ctx
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_itoa
use figure_test_expect, only : expect, expect_done
use figure_ui_context, only : ui_context, ui_set_keyboard_focus_here
use figure_ui_io, only : io_state, io_add_char, io_add_chars_utf8, io_add_focus, io_add_key, io_add_key_analog, &
                         io_add_mouse_button, io_add_mouse_pos, io_add_mouse_source, io_add_mouse_wheel,        &
                         io_end_frame, io_new_frame, IO_KEYS, IO_MOUSE_BUTTONS,                                 &
                         io_get_mouse_drag_delta, io_reset_mouse_drag_delta,                                    &
                         IO_MOUSE_SOURCE_MOUSE, IO_MOUSE_SOURCE_TOUCH
use figure_ui_render, only : ui_render
use figure_ui_widgets_text, only : ui_input_text
use figure_ui_window, only : ui_new_frame, ui_end_frame, ui_begin, ui_end, ui_set_next_window_pos

implicit none

integer(int32), parameter :: W = 640_int32              !< Display width [pixels].
integer(int32), parameter :: H = 480_int32              !< Display height [pixels].
integer(int32), parameter :: NCHARS = 64_int32          !< Characters checked per frame at most.
integer(int32), parameter :: NB = IO_MOUSE_BUTTONS      !< Buttons.
integer(int32), parameter :: NV = 90_int32 + NCHARS + 4_int32 * IO_KEYS !< Values checked per frame.
integer(int32), parameter :: NF = 180_int32             !< Frames.
integer(int32), parameter :: TEXT_ON = 118_int32        !< The frame the text field is focused.
integer(int32), parameter :: TEXT_OFF = 160_int32       !< The frame it is no longer drawn.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float) !< FLT_MAX.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ' !< The
                                                        !< characters the UI may show, loaded before the frames.
type(app_object)              :: app           !< Application (the fonts, the time).
type(ui_context), target      :: ctx           !< B's context (the window, the text field: `WantTextInput`).
type(render_frame)            :: bframe        !< Its frame.
integer(int32)                :: owners(64)    !< Its lists' windows.
type(io_state)                :: b             !< B's IO.
type(io_state)                :: b_flat        !< B's IO without trickling (the script must tell it apart).
type(io_state)                :: b_plain       !< B's IO never told of the text field (the same).
integer(int32)                :: nflat, nplain !< Frames where they differ from B's IO.
integer(int32)                :: max_count     !< Highest click count seen.
integer(int32)                :: ndouble       !< Frames with a double click.
real(real64)                  :: vb(NV), vo(NV) !< B's values, another state's, this frame.
character(len=64)             :: tbuf          !< The text field's buffer.
integer(int32)                :: f, i          !< Frame, counter.
integer(int64)                :: ncmp          !< Values checked.
integer(int32)                :: nwant         !< Frames with WantTextInput.
logical                       :: test_passed(3) !< The recorded checks, the script's reach, the drag deltas' reach.
integer(int32)                :: ndrag_cmp     !< Drag deltas checked.
integer(int32)                :: ndrag_nonzero !< Drag deltas not zero.
real(c_float), parameter      :: LOCKS(4) = [-1.0_c_float, 0.0_c_float, 3.0_c_float, 40.0_c_float] !< Thresholds.
real(c_float)                 :: dt            !< The frame's time.
logical                       :: want_text     !< WantTextInput this frame.

call app%init_headless(W, H)
do i = 1_int32, 3_int32
   if (.not. app%next_frame()) error stop 'figure_test_ui_io: next_frame returned false headless'
enddo
call b_ui_setup(ctx, W, H, GLYPHS)
call expect('config: trickle', b%config_input_trickle_event_queue)
call expect('config: double-click time and distance', [b%mouse_double_click_time, b%mouse_double_click_max_dist])
b%time = cs_ctx%io%time ! the frames before: B's time starts where the application's is
call expect('start time', b%time)
b%config_mac_osx_behaviors = .false. ! the recordings' platform's (Linux) default, on every platform
b_flat%config_mac_osx_behaviors = .false.
b_plain%config_mac_osx_behaviors = .false.
b_flat%time = b%time
b_flat%config_input_trickle_event_queue = .false.
b_plain%time = b%time
nflat = 0_int32
nplain = 0_int32
max_count = 0_int32
ndouble = 0_int32
tbuf = repeat(c_null_char, len(tbuf))
ncmp = 0_int64
nwant = 0_int32
ndrag_cmp = 0_int32
ndrag_nonzero = 0_int32
do f = 1_int32, NF
   call inject(f)
   call io_end_frame(b)
   call io_end_frame(b_flat)
   call io_end_frame(b_plain)
   if (f > 1_int32) then
      call ui_end_frame(ctx)
      call ui_render(ctx, bframe, owners)
   endif
   dt = B_DT
   call ui_new_frame(ctx, dt)
   want_text = ctx%want_text_input
   call expect('f' // b_itoa(f) // ' want text input', want_text)
   if (want_text) nwant = nwant + 1_int32
   call io_new_frame(b, dt, want_text_input=want_text)
   call io_new_frame(b_flat, dt, want_text_input=want_text)
   call io_new_frame(b_plain, dt)
   call snapshot_b(b, vb)
   call snapshot_b(b_flat, vo)
   if (any(vo /= vb)) nflat = nflat + 1_int32
   call snapshot_b(b_plain, vo)
   if (any(vo /= vb)) nplain = nplain + 1_int32
   max_count = max(max_count, maxval(b%mouse_clicked_count))
   if (any(b%mouse_double_clicked)) ndouble = ndouble + 1_int32
   call state_checks(f, vb)
   ncmp = ncmp + int(NV, int64)
   call drag_deltas_cmp(f)
   if (f == 32_int32) then ! the right button's drag: its delta reset on both
      call io_reset_mouse_drag_delta(ctx%io, 1_int32)
      call io_reset_mouse_drag_delta(b, 1_int32)
   endif
   call ui_set_next_window_pos(ctx, 400.0_c_float, 300.0_c_float, 0_int32)
   if (ui_begin(ctx, 'io window')) then
      if (f >= TEXT_ON .and. f < TEXT_OFF) then
         if (f == TEXT_ON) call ui_set_keyboard_focus_here(ctx, 0_int32)
         if (ui_input_text(ctx, 'text', tbuf)) continue
      endif
   endif
   call ui_end(ctx)
enddo
call ui_end_frame(ctx)
call ui_render(ctx, bframe, owners)
call app%destroy()
call expect_done(test_passed(1))
test_passed(2) = nwant >= 20_int32 .and. nflat > 0_int32 .and. nplain > 0_int32 .and. max_count >= 3_int32 .and. &
                 ndouble >= 2_int32
test_passed(3) = ndrag_nonzero > 0_int32

write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_io: frames ', NF, ', values checked ', ncmp, &
                                      ', frames wanting text ', nwant
write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_io: frames differing without trickling ', nflat, &
                                            ', without the text field ', nplain, '; highest click count ', max_count, &
                                            ', frames with a double click ', ndouble
write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_io: drag deltas checked ', ndrag_cmp, ', not zero ', ndrag_nonzero
write(output_unit, '(A,*(L2))') 'figure_test_ui_io checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine drag_deltas_cmp(f)
   !< Each button's drag delta at each lock threshold, checked to the bit (`f<f> drag deltas`).
   integer(int32), intent(in) :: f       !< Frame.
   real(c_float)              :: db(2)   !< A drag delta.
   real(c_float)              :: all_d(2 * NB * size(LOCKS)) !< The frame's drag deltas.
   integer(int32)             :: j, t, n !< Button, threshold, counter.

   n = 0_int32
   do j = 0_int32, NB - 1_int32
      do t = 1_int32, size(LOCKS, kind=int32)
         db = io_get_mouse_drag_delta(b, j, LOCKS(t))
         ndrag_cmp = ndrag_cmp + 1_int32
         if (db(1) /= 0.0_c_float .or. db(2) /= 0.0_c_float) ndrag_nonzero = ndrag_nonzero + 1_int32
         all_d(n + 1:n + 2) = db
         n = n + 2_int32
      enddo
   enddo
   call expect('f' // b_itoa(f) // ' drag deltas', all_d)
   endsubroutine drag_deltas_cmp

   subroutine state_checks(f, v)
   !< The frame's state checked, in groups (each recorded when it changes).
   integer(int32), intent(in) :: f    !< Frame.
   real(real64),   intent(in) :: v(NV) !< Values (`snapshot_b`).
   character(len=:), allocatable :: fl !< The labels' prefix.
   integer(int32)             :: j, k !< Button, key.

   fl = 'f' // b_itoa(f) // ' '
   call expect(fl // 'time', v(1))
   call expect(fl // 'mouse', v(2:8))
   do j = 0_int32, NB - 1_int32
      call expect(fl // 'button ' // b_itoa(j), [v(9 + j), v(14 + j), v(19 + j), v(24 + j), v(29 + j), v(34 + j), &
                                                 v(39 + j), v(44 + j), v(49 + 2 * j), v(50 + 2 * j), v(59 + j), &
                                                 v(64 + j), v(69 + 2 * j), v(70 + 2 * j), v(79 + j)])
   enddo
   call expect(fl // 'keys and focus', v(84:89))
   call expect(fl // 'characters', v(90:90 + NCHARS))
   do k = 0_int32, IO_KEYS - 1_int32
      j = 90_int32 + NCHARS + 4_int32 * k
      call expect(fl // 'key ' // b_itoa(k), v(j + 1:j + 4))
   enddo
   endsubroutine state_checks

   ! the script

   subroutine inject(f)
   !< The events queued before frame `f`, to the four states.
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
   !< A move, to the four states.
   real(c_float), intent(in) :: x, y !< Position [pixels].

   call io_add_mouse_pos(ctx%io, x, y)
   call io_add_mouse_pos(b, x, y)
   call io_add_mouse_pos(b_flat, x, y)
   call io_add_mouse_pos(b_plain, x, y)
   endsubroutine e_pos

   subroutine e_btn(button, down)
   !< A button, to the four states.
   integer,       intent(in) :: button !< Button.
   logical,       intent(in) :: down   !< Pressed.

   call io_add_mouse_button(ctx%io, int(button, int32), down)
   call io_add_mouse_button(b, int(button, int32), down)
   call io_add_mouse_button(b_flat, int(button, int32), down)
   call io_add_mouse_button(b_plain, int(button, int32), down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel, to the four states.
   real(c_float), intent(in) :: x, y !< Steps.

   call io_add_mouse_wheel(ctx%io, x, y)
   call io_add_mouse_wheel(b, x, y)
   call io_add_mouse_wheel(b_flat, x, y)
   call io_add_mouse_wheel(b_plain, x, y)
   endsubroutine e_wheel

   subroutine e_source(source)
   !< The mouse source, to the four states.
   integer(int32), intent(in) :: source !< Source.

   call io_add_mouse_source(ctx%io, source)
   call io_add_mouse_source(b, source)
   call io_add_mouse_source(b_flat, source)
   call io_add_mouse_source(b_plain, source)
   endsubroutine e_source

   subroutine e_key(key, down)
   !< A key, to the four states.
   integer(c_int), intent(in) :: key  !< Key.
   logical,        intent(in) :: down !< Pressed.

   call io_add_key(ctx%io, int(key, int32), down)
   call io_add_key(b, int(key, int32), down)
   call io_add_key(b_flat, int(key, int32), down)
   call io_add_key(b_plain, int(key, int32), down)
   endsubroutine e_key

   subroutine e_key_analog(key, down, v)
   !< A key's analog value, to the four states.
   integer(c_int), intent(in) :: key  !< Key.
   logical,        intent(in) :: down !< Pressed.
   real(c_float),  intent(in) :: v    !< Value.

   call io_add_key_analog(ctx%io, int(key, int32), down, v)
   call io_add_key_analog(b, int(key, int32), down, v)
   call io_add_key_analog(b_flat, int(key, int32), down, v)
   call io_add_key_analog(b_plain, int(key, int32), down, v)
   endsubroutine e_key_analog

   subroutine e_char(c)
   !< A character, to the four states.
   integer, intent(in) :: c !< Code point.

   call io_add_char(ctx%io, int(c, int32))
   call io_add_char(b, int(c, int32))
   call io_add_char(b_flat, int(c, int32))
   call io_add_char(b_plain, int(c, int32))
   endsubroutine e_char

   subroutine e_utf8(s)
   !< UTF-8 text, to the four states.
   character(len=*), intent(in) :: s !< Text.

   call io_add_chars_utf8(ctx%io, s)
   call io_add_chars_utf8(b, s)
   call io_add_chars_utf8(b_flat, s)
   call io_add_chars_utf8(b_plain, s)
   endsubroutine e_utf8

   subroutine e_focus(focused)
   !< The focus, to the four states.
   logical, intent(in) :: focused !< Focused.

   call io_add_focus(ctx%io, focused)
   call io_add_focus(b, focused)
   call io_add_focus(b_flat, focused)
   call io_add_focus(b_plain, focused)
   endsubroutine e_focus
   ! the states

   subroutine snapshot_b(b, v)
   !< B's values.
   type(io_state), intent(in)  :: b      !< B's IO.
   real(real64),   intent(out) :: v(NV)  !< Values.
   integer(int32)              :: j, k   !< Counters.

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

   pure function b2r(l) result(r)
   !< A logical as 1 or 0.
   logical, intent(in) :: l !< Logical.
   real(real64)        :: r !< 1 or 0.

   r = merge(1.0_real64, 0.0_real64, l)
   endfunction b2r
endprogram figure_test_ui_io
