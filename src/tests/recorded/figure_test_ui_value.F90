!< figure_test_ui_value_state, figure_test_ui_value's state and checks.
module figure_test_ui_value_state
!< figure_test_ui_value_state, figure_test_ui_value's state and checks.
!<
!< szaghi/figure#15 P19, P20, P27 (K12): implementation B's value widgets (figure_ui_widgets_value), checked against
!< the values recorded from B where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs: the frames' draw
!< lists to the bit, the last picture at 0 pixels over threshold 2). A headless application gives the fonts; B's
!< context, set up as Dear ImGui's was (figure_test_b_ui), runs the frames: before each frame scripted input events are
!< queued to it, then the UI is built: a window of sliders (`SliderFloat` linear, logarithmic, across zero, without
!< rounding, read-only by flag and by item flag, mixed value; `SliderInt`, one without input and always clamped;
!< `SliderScalar` of `S64` and of `Double`, linear and logarithmic, the default format; `SliderFloat2`/`3`/`4` and
!< `SliderInt2`/`3`/`4`, colour markers on some; `SliderAngle`; `VSliderFloat`, `VSliderInt`, `VSliderScalar` linear and
!< logarithmic) and a window of drags (`DragFloat` unbounded, clamped, read-only, mixed; `DragInt`; `DragScalar` of
!< `S64` without bounds, of `Double` logarithmic, of `Float` at the default speed; `DragInt` wrapping around;
!< `DragFloat2`/`3`/`4`, `DragInt2`/`3`/`4`, `DragScalarN` of `Double`; `DragFloatRange2`, `DragIntRange2` with a second
!< format), the typed forms called with their defaults. The mouse hovers them, clicks the sliders at many positions
!< (on the grab too), drags sliders and drags by steps of various lengths, past the frames and the bounds, with Shift
!< and Alt held, cancels edits with the right button.
!<
!< Then the text input (P20, `TempInputText`, `TempInputScalar`): Ctrl+click on sliders (linear, logarithmic, `S32`,
!< `S64`, `Double`, a component of `SliderFloat3` and `SliderInt4`, `SliderAngle`, mixed, read-only by flag, where the
!< text is edited, and by item flag, where it is not, with `NoInput`, where the click is a slider's, a vertical
!< slider's, which has none, reversed bounds clamped), double clicks on drags (clamped by `AlwaysClamp`, by
!< `ClampZeroRange` alone, which does not clamp, unbounded `S64`, logarithmic, wrapping, a range's ends, a component of
!< `DragScalarN`, mixed, reversed bounds, `LiveEditOnInputScalar` on `Speed0`); numbers typed, invalid text, blanks
!< around, Enter, Escape, a click away, a click on a drag after the field and on one before it (the field's text kept by
!< the deactivation hook, `InputTextDeactivatedState`, and applied by the field as it is deactivated).
!<
!< Checked (labels `f<frame> ...`, recorded when they change): after every widget its result (`: result`), whether
!< any value of both windows changed, to the bit (`: values changed`, a digest of all), the item's status queries
!< (`IsItemHovered`, `IsItemActive`, `IsItemActivated`, `IsItemDeactivated`, `IsItemDeactivatedAfterEdit`,
!< `IsItemEdited`, `IsItemFocused`, `IsItemVisible`) and rectangle (`: item`), the active ID and the item's ID (`: ids`), whether the item owns the edit
!< state and, when it does, the state (`ImGuiInputTextState`: flags, lengths, capacity, cursor, selection, insert mode,
!< undo points; scroll, cursor blink timer, the edit and validation bits; its text and the text to revert to; digests
!< of the undo records and characters); on each frame `io.WantTextInput` and every value (`float <k>`, ...), after each
!< `Render` the draw data (`f<n> frame`); the last frame's picture. B's own checks: the counts of changes,
!< activations, hovers, text inputs, edit states, and the values typed.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings, ImGuiCond_FirstUseEver, &
                                ImGuiItemFlags_MixedValue, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Ctrl, &
                                ImGuiItemFlags_LiveEditOnInputScalar, ImGuiKey_Enter, ImGuiKey_Escape,                &
                                ImGuiKey_Backspace, ImGuiInputTextFlags_ReadOnly, ImGuiInputTextFlags_CallbackResize
use figure_cimgui_core_enums, only : ImGuiItemFlags_ReadOnly
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_layout, only : ui_same_line
use figure_ui_render, only : ui_render
use figure_ui_scalar, only : UI_SLIDER_FLAGS_LOGARITHMIC, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT, UI_SLIDER_FLAGS_NO_INPUT, &
                             UI_SLIDER_FLAGS_WRAP_AROUND, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE, UI_SLIDER_FLAGS_ALWAYS_CLAMP, &
                             UI_SLIDER_FLAGS_READ_ONLY
use figure_ui_scalar_format, only : UI_DATA_TYPE_S32, UI_DATA_TYPE_S64, UI_DATA_TYPE_FLOAT, UI_DATA_TYPE_DOUBLE
use figure_ui_textedit, only : TE_UNDO_STATE_COUNT, TE_UNDO_CHAR_COUNT
use figure_ui_widgets_text, only : ui_input_text_state_active
use figure_ui_widgets_value
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: MAXEV = 8192_int32      !< Scripted events.
integer(int32), parameter :: NV = 48_int32           !< Values of each kind.
integer(int32), parameter :: EV_POS = 1_int32, EV_DOWN = 2_int32, EV_UP = 3_int32, EV_KDOWN = 4_int32, EV_KUP = 5_int32, &
                             EV_CHAR = 6_int32 !< Event kinds: mouse move, button down, up, key down, up, a character.
integer(int32), parameter :: KEY_NONE = 0_int32      !< No modifier held in a drag.
integer(int32), parameter :: FLOG = UI_SLIDER_FLAGS_LOGARITHMIC       !< Logarithmic.
integer(int32), parameter :: FRO = UI_SLIDER_FLAGS_READ_ONLY          !< Read-only (internal flag).
integer(int32), parameter :: FCLAMP = UI_SLIDER_FLAGS_ALWAYS_CLAMP    !< Always clamp.
integer(int32), parameter :: FMARK = UI_SLIDER_FLAGS_COLOR_MARKERS    !< Colour markers.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ01234567~89 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}@$^' !< The characters the UI uses, loaded before the frames.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< The test's own failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's frame, or a group's rect).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
! the values
real(c_float),  target     :: bf(NV)            !< Floats.
integer(c_int), target     :: bi(NV)            !< Ints.
integer(int64), target     :: bl(NV)            !< S64.
real(c_double), target     :: bd(NV)            !< Doubles.
integer(int64), target     :: lo64, hi64        !< S64 bounds.
real(c_double), target     :: lod, hid          !< Double bounds.
real(c_float),  target     :: lof, hif          !< Float bounds.
! the script
integer(int32)             :: nev = 0_int32     !< Events.
integer(int32)             :: ev_f(MAXEV)       !< Their frames.
integer(int32)             :: ev_k(MAXEV)       !< Their kinds.
integer(int32)             :: ev_b(MAXEV)       !< Their button or key.
real(c_float)              :: ev_x(MAXEV), ev_y(MAXEV) !< Their positions.
integer(int32)             :: fcur = 0_int32    !< The script's next frame.
integer(int32)             :: nf = 1000000_int32 !< Frames (set when the script is built).
real(c_float)              :: px = 0.0_c_float, py = 0.0_c_float !< The script's mouse.
real(c_float)              :: lpx = -1000.0_c_float, lpy = -1000.0_c_float !< The last press's position.
integer(int32)             :: lpf = -1000_int32 !< Its frame.
! counters
integer(int32)             :: nchanged = 0_int32 !< Widgets returning true.
integer(int32)             :: nactivated = 0_int32 !< Items activated.
integer(int32)             :: ndeact_edit = 0_int32 !< Items deactivated after an edit.
integer(int32)             :: nhovered = 0_int32 !< Items hovered.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active.
integer(int32)             :: nwidgets = 0_int32 !< Widgets checked.
! the text input (P20)
integer(int32)             :: ntemp_frames = 0_int32 !< Frames with a widget's text input active.
integer(int32)             :: ntemp_open = 0_int32 !< Text inputs opened.
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: nstates = 0_int32 !< Edit states checked.
integer(int32)             :: nsel = 0_int32    !< Edit states with a selection.
integer(int32)             :: last_temp = 0_int32 !< The text input's widget last frame.
character(len=1024)        :: opened = ''       !< The widgets whose text input opened, in order.
integer(int32)             :: last_opened = 0_int32 !< The last one's ID.
integer(int64)             :: last_digest = 0_int64 !< The values' digest after the last widget.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f    !< Frame.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_value: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style: colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   call init_values()
   last_digest = values_digest()
   f = 0_int32
   do
      f = f + 1_int32
      if (f > nf) exit
      if (f == 4_int32) call build_script()
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         call check_frame(f == nf) ! (the frame after the last one is not checked: the side-by-side test's hook
                                   ! was not armed for it)
      endif
      call ui_new_frame(ctx, B_DT)
      frame_now = f
      call expect(fl() // 'io.WantTextInput', ctx%want_text_input)
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      call script()
      call frame_values()
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
      if (ctx%temp_input_id /= 0_int32) then
         ntemp_frames = ntemp_frames + 1_int32
         if (ctx%temp_input_id /= last_temp) ntemp_open = ntemp_open + 1_int32
      endif
      last_temp = ctx%temp_input_id
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   call app%destroy()
   call expect_done(ok_e)
   write(output_unit, '(A,I0)') 'figure_test_ui_value: frames checked ', nframes
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_value: events ', nev, ', widgets checked ', &
      nwidgets, ', changed ', nchanged, ', activated ', nactivated, ', deactivated after an edit ', ndeact_edit
   write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_value: items hovered ', nhovered, ', frames hovered ', &
      nhover_frames, ', frames active ', nactive_frames
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_value: text inputs opened ', ntemp_open, &
      ', frames with one ', ntemp_frames, ', wanting text ', nwant_text, ', edit states checked ', nstates
   write(output_unit, '(2A)') 'figure_test_ui_value: text inputs of:', trim(opened)
   write(output_unit, '(A,F7.3,A,I0,A,F7.3,A,I0,A,I0,A,F7.3,A,I0,A,F7.3,A,F7.3,A,F7.3)') 'figure_test_ui_value: typed: Float ', &
      bf(1), ', Int ', bi(1), ', Clamped ', bf(21), ', DragInt ', bi(20), ', DragS64 ', bl(20), ', ZeroC ', bf(44), &
      ', RevD ', bi(41), ', RevS ', bf(43), ', Speed0 ', bf(22), ', Drag ', bf(20)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= nf - 3_int32 .and. nchanged >= 120_int32 .and. &
        nactivated >= 80_int32 .and. ndeact_edit >= 40_int32 .and. nhover_frames >= 100_int32 .and. &
        ntemp_open >= 33_int32 .and. ntemp_frames >= 150_int32 .and. nstates >= 150_int32 .and. &
        bf(1) == 0.75_c_float .and. bi(1) == 15_c_int .and. bf(21) == 0.0_c_float .and. bi(20) == 77_c_int .and. &
        bl(20) == 123456789012_int64 .and. bf(44) == 0.0_c_float .and. bi(41) == 25_c_int .and. bf(43) == 0.0_c_float .and. &
        bf(20) == -4.25_c_float
   write(output_unit, '(A,I0)') 'figure_test_ui_value: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine init_values()
   !< The values at the start.
   integer(int32) :: k !< Counter.

   do k = 1_int32, NV
      bf(k) = 0.05_c_float * real(k, c_float)
      bi(k) = mod(k * 7_int32, 11_int32)
      bl(k) = int(k, int64) * 13_int64 - 40_int64
      bd(k) = 0.03_c_double * real(k, c_double)
   enddo
   bf(1) = 0.25_c_float
   bf(2) = 1.0_c_float
   bf(3) = 0.0_c_float
   bf(4) = 0.5_c_float
   bf(5) = 0.5_c_float
   bf(6) = 0.3_c_float
   bf(7) = 0.7_c_float
   bf(20) = 1.0_c_float
   bf(21) = 0.5_c_float
   bf(22) = 5.0_c_float
   bf(23) = 2.0_c_float
   bf(24) = 0.2_c_float
   bf(25) = 0.8_c_float
   bf(26) = 3.0_c_float
   bf(40) = 0.3_c_float
   bf(41) = 0.0_c_float
   bf(42) = 1.0_c_float
   bi(1) = 3_c_int
   bi(2) = 40_c_int
   bi(3) = 4_c_int
   bi(20) = 10_c_int
   bi(21) = 7_c_int
   bi(22) = 10_c_int
   bi(23) = 30_c_int
   bi(40) = 2_c_int
   bl(1) = -12_int64
   bl(20) = 1000_int64
   bd(1) = 0.5_c_double
   bd(2) = 1.0_c_double
   bd(20) = 1.0_c_double
   bd(40) = 0.0_c_double
   endsubroutine init_values

   subroutine check_frame(last)
   !< A frame's draw data checked; the last one's picture too.
   logical, intent(in) :: last !< The last frame.

   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   if (last) call b_ui_picture('last frame', bframe, W, H)
   endsubroutine check_frame


   subroutine record(label, r)
   !< Keep B's rect of an item by label.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   endsubroutine record

   ! the script: gestures expanded into one event a frame (Dear ImGui trickles its queue: one change a frame)

   subroutine add_ev(k, b, x, y)
   !< An event at the script's frame; the frame advances.
   integer(int32), intent(in) :: k    !< Kind.
   integer(int32), intent(in) :: b    !< Button or key.
   real(c_float),  intent(in) :: x, y !< Position (a move).

   if (nev >= MAXEV) error stop 'figure_test_ui_value: too many events'
   nev = nev + 1_int32
   ev_f(nev) = fcur
   ev_k(nev) = k
   ev_b(nev) = b
   ev_x(nev) = x
   ev_y(nev) = y
   fcur = fcur + 1_int32
   endsubroutine add_ev

   subroutine g_move(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x, y !< Position.

   px = x
   py = y
   call add_ev(EV_POS, 0_int32, x, y)
   endsubroutine g_move

   subroutine g_press(b)
   !< A button press at the mouse (a left press near the last one waits out the double-click time first: a double click
   !< on a drag opens Dear ImGui's text input, P20's).
   integer(int32), intent(in) :: b !< Button.

   if (b == 0_int32) then
      if (abs(px - lpx) < 8.0_c_float .and. abs(py - lpy) < 8.0_c_float .and. fcur - lpf < 24_int32) fcur = lpf + 24_int32
      lpx = px
      lpy = py
      lpf = fcur
   endif
   call add_ev(EV_DOWN, b, px, py)
   endsubroutine g_press

   subroutine g_release(b)
   !< A button release.
   integer(int32), intent(in) :: b !< Button.

   call add_ev(EV_UP, b, px, py)
   endsubroutine g_release

   subroutine g_aim(label, fx, fy)
   !< The mouse to a fraction of a recorded rect.
   character(len=*), intent(in) :: label  !< Item.
   real(c_float),    intent(in) :: fx, fy !< Fractions.
   real(c_float)                :: r(4)   !< Rect.

   r = rect_of(label)
   call g_move(r(1) + (r(3) - r(1)) * fx, r(2) + (r(4) - r(2)) * fy)
   endsubroutine g_aim

   subroutine g_click(label, fx, fy)
   !< Aim, press, release, a frame idle.
   character(len=*), intent(in)           :: label  !< Item.
   real(c_float),    intent(in)           :: fx     !< Fraction of the width.
   real(c_float),    intent(in), optional :: fy     !< Fraction of the height (default 0.5).
   real(c_float)                          :: y      !< Fraction.

   y = 0.5_c_float
   if (present(fy)) y = fy
   call g_aim(label, fx, y)
   call g_press(0_int32)
   call g_release(0_int32)
   fcur = fcur + 1_int32
   endsubroutine g_click

   subroutine g_drag(label, fx, fy, dx, dy, n, key)
   !< Aim, (a modifier down,) press, `n` moves by (dx, dy), release, (the modifier up,) a frame idle.
   character(len=*), intent(in)           :: label  !< Item.
   real(c_float),    intent(in)           :: fx, fy !< Fractions.
   real(c_float),    intent(in)           :: dx, dy !< Step [pixels].
   integer(int32),   intent(in)           :: n      !< Steps.
   integer(int32),   intent(in), optional :: key    !< Modifier held.
   integer(int32)                         :: k, m   !< Counter, modifier.

   m = KEY_NONE
   if (present(key)) m = key
   call g_aim(label, fx, fy)
   if (m /= KEY_NONE) call add_ev(EV_KDOWN, m, px, py)
   call g_press(0_int32)
   do k = 1_int32, n
      call g_move(px + dx, py + dy)
   enddo
   call g_release(0_int32)
   if (m /= KEY_NONE) call add_ev(EV_KUP, m, px, py)
   fcur = fcur + 1_int32
   endsubroutine g_drag

   subroutine g_cancel(label, fx, dx, n)
   !< Aim, press, `n` moves, the right button pressed and released (the edit cancelled), the left released.
   character(len=*), intent(in) :: label !< Item.
   real(c_float),    intent(in) :: fx    !< Fraction of the width.
   real(c_float),    intent(in) :: dx    !< Step [pixels].
   integer(int32),   intent(in) :: n     !< Steps.
   integer(int32)               :: k     !< Counter.

   call g_aim(label, fx, 0.5_c_float)
   call g_press(0_int32)
   do k = 1_int32, n
      call g_move(px + dx, py)
   enddo
   call g_press(1_int32)
   call g_release(1_int32)
   call g_move(px + dx, py)
   call g_release(0_int32)
   fcur = fcur + 1_int32
   endsubroutine g_cancel

   subroutine g_temp_edit(label, fx, how, text, done)
   !< The text input of a widget opened (`how`: `C` Ctrl+click, `D` a double click), `text` typed over its text, then
   !< `done`: Enter (`E`), Escape (`X`), a click away (`A`), or nothing (` `: the caller goes on).
   character(len=*), intent(in) :: label !< Widget.
   real(c_float),    intent(in) :: fx    !< Fraction of its width.
   character(len=1), intent(in) :: how   !< Opened by.
   character(len=*), intent(in) :: text  !< Text typed.
   character(len=1), intent(in) :: done  !< Validation.

   call g_aim(label, fx, 0.5_c_float)
   if (how == 'C') then
      call add_ev(EV_KDOWN, ImGuiMod_Ctrl, px, py)
      call g_press(0_int32)
      call g_release(0_int32)
      call add_ev(EV_KUP, ImGuiMod_Ctrl, px, py)
   else
      call g_press(0_int32)
      call g_release(0_int32)
      call add_ev(EV_DOWN, 0_int32, px, py)
      call add_ev(EV_UP, 0_int32, px, py)
      lpf = fcur
   endif
   fcur = fcur + 2_int32
   call g_type(text)
   select case (done)
   case ('E')
      call g_key(ImGuiKey_Enter)
      fcur = fcur + 3_int32
   case ('X')
      call g_key(ImGuiKey_Escape)
      fcur = fcur + 3_int32
   case ('A')
      call g_away()
   endselect
   endsubroutine g_temp_edit

   subroutine g_type(text)
   !< ASCII text typed, a character a frame.
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: i    !< Position.

   do i = 1_int32, len(text, kind=int32)
      call add_ev(EV_CHAR, iachar(text(i:i), int32), px, py)
   enddo
   endsubroutine g_type

   subroutine g_key(key)
   !< A key pressed and released.
   integer(int32), intent(in) :: key !< Key.

   call add_ev(EV_KDOWN, key, px, py)
   call add_ev(EV_KUP, key, px, py)
   endsubroutine g_key

   subroutine g_away()
   !< A click on the drags' window background below its last widget (the active field deactivated).
   real(c_float) :: r(4) !< The last drag's rect.

   r = rect_of('RevS')
   call g_move(r(1) + 4.0_c_float, r(4) + 12.0_c_float)
   call g_press(0_int32)
   call g_release(0_int32)
   fcur = fcur + 24_int32
   endsubroutine g_away

   subroutine build_script()
   !< The gestures, from the rects recorded on the first frames.
   integer(int32) :: k !< Counter.

   fcur = 5_int32
   ! sliders: hovered, clicked at many positions (on the grab too), dragged past the frame, cancelled
   call g_aim('Float', 0.3_c_float, 0.5_c_float)
   fcur = fcur + 2_int32
   do k = 0_int32, 10_int32
      call g_click('Float', 0.01_c_float + 0.097_c_float * real(k, c_float))
   enddo
   call g_click('Float', 0.999_c_float)
   call g_drag('Float', 0.975_c_float, 0.5_c_float, -7.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('Float', 0.5_c_float, 0.3_c_float, -45.0_c_float, 3.0_c_float, 8_int32)
   call g_drag('Float', 0.1_c_float, 0.6_c_float, 60.0_c_float, -2.0_c_float, 7_int32)
   call g_cancel('Float', 0.2_c_float, 9.0_c_float, 5_int32)
   do k = 0_int32, 8_int32
      call g_click('Log##f', 0.005_c_float + 0.124_c_float * real(k, c_float))
   enddo
   call g_drag('Log##f', 0.3_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 10_int32)
   call g_click('Cross##f', 0.3_c_float)
   call g_click('Cross##f', 0.48_c_float)
   call g_click('Cross##f', 0.5_c_float)
   call g_click('Cross##f', 0.53_c_float)
   call g_click('Cross##f', 0.81_c_float)
   call g_drag('Cross##f', 0.4_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 12_int32)
   do k = 0_int32, 6_int32
      call g_click('Int', 0.03_c_float + 0.155_c_float * real(k, c_float))
   enddo
   call g_drag('Int', 0.1_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 20_int32)
   call g_click('Player', 0.62_c_float)
   call g_drag('Player', 0.2_c_float, 0.5_c_float, 25.0_c_float, 0.0_c_float, 12_int32)
   call g_click('S64', 0.17_c_float)
   call g_click('S64', 0.83_c_float)
   call g_drag('S64', 0.4_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 9_int32)
   call g_click('Double', 0.33_c_float)
   call g_drag('Double', 0.33_c_float, 0.5_c_float, 1.5_c_float, 0.0_c_float, 10_int32)
   call g_click('LogD', 0.05_c_float)
   call g_click('LogD', 0.6_c_float)
   call g_click('LogD', 0.97_c_float)
   call g_click('Read-only', 0.8_c_float)
   call g_drag('Read-only', 0.3_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 6_int32)
   call g_drag('NoRound', 0.2_c_float, 0.5_c_float, 3.3_c_float, 0.0_c_float, 9_int32)
   call g_click('Float2', 0.1_c_float)
   call g_click('Float2', 0.55_c_float)
   call g_drag('Float2', 0.3_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 6_int32)
   call g_click('Float3', 0.2_c_float)
   call g_click('Float3', 0.45_c_float)
   call g_click('Float3', 0.66_c_float)
   call g_click('Float4', 0.05_c_float)
   call g_click('Float4', 0.31_c_float)
   call g_click('Float4', 0.49_c_float)
   call g_click('Float4', 0.62_c_float)
   call g_click('Int2', 0.3_c_float)
   call g_click('Int2', 0.6_c_float)
   call g_click('Int3', 0.12_c_float)
   call g_drag('Int3', 0.4_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 8_int32)
   call g_click('Int4', 0.08_c_float)
   call g_click('Int4', 0.4_c_float)
   call g_click('Int4', 0.64_c_float)
   call g_click('Angle', 0.25_c_float)
   call g_click('Angle', 0.71_c_float)
   call g_drag('Angle', 0.5_c_float, 0.5_c_float, -4.0_c_float, 0.0_c_float, 8_int32)
   call g_click('Mixed', 0.4_c_float)
   call g_click('ItemRO', 0.9_c_float)
   call g_drag('ItemRO', 0.2_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 5_int32)
   call g_click('##V1', 0.5_c_float, 0.1_c_float)
   call g_click('##V1', 0.5_c_float, 0.75_c_float)
   call g_drag('##V1', 0.5_c_float, 0.5_c_float, 0.0_c_float, -6.0_c_float, 10_int32)
   call g_click('##V2', 0.5_c_float, 0.2_c_float)
   call g_drag('##V2', 0.5_c_float, 0.9_c_float, 1.0_c_float, -9.0_c_float, 12_int32)
   call g_click('##V3', 0.4_c_float, 0.3_c_float)
   call g_drag('##V3', 0.4_c_float, 0.3_c_float, 0.0_c_float, 7.0_c_float, 10_int32)
   call g_click('V4', 0.3_c_float, 0.15_c_float)
   call g_click('V4', 0.3_c_float, 0.6_c_float)
   call g_cancel('##V1', 0.5_c_float, 2.0_c_float, 4_int32)
   ! drags: small steps (the threshold), long ones, Shift and Alt, clamps and limits, wrap-around, components, ranges
   call g_drag('Drag', 0.5_c_float, 0.5_c_float, 1.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Drag', 0.3_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('Drag', 0.6_c_float, 0.5_c_float, -3.0_c_float, 1.0_c_float, 10_int32, ImGuiMod_Shift)
   call g_drag('Drag', 0.4_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 10_int32, ImGuiMod_Alt)
   call g_click('Drag', 0.9_c_float)
   call g_drag('Clamped', 0.5_c_float, 0.5_c_float, 10.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Clamped', 0.5_c_float, 0.5_c_float, -12.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Clamped', 0.7_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 6_int32, ImGuiMod_Shift)
   call g_drag('DragInt', 0.5_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('DragInt', 0.4_c_float, 0.5_c_float, -1.0_c_float, 0.0_c_float, 9_int32)
   call g_drag('DragS64', 0.5_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('DragS64', 0.3_c_float, 0.5_c_float, -9.0_c_float, 0.0_c_float, 8_int32, ImGuiMod_Shift)
   call g_drag('DragLog', 0.5_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('DragLog', 0.6_c_float, 0.5_c_float, -11.0_c_float, 0.0_c_float, 14_int32)
   call g_drag('Speed0', 0.5_c_float, 0.5_c_float, 7.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('DragRO', 0.5_c_float, 0.5_c_float, 7.0_c_float, 0.0_c_float, 6_int32)
   call g_drag('Wrap', 0.5_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('Wrap', 0.3_c_float, 0.5_c_float, -5.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('Drag2', 0.2_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Drag2', 0.7_c_float, 0.5_c_float, -2.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Drag3', 0.5_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('Drag4', 0.6_c_float, 0.5_c_float, 1.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('DInt2', 0.2_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('DInt3', 0.15_c_float, 0.5_c_float, -4.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('DInt4', 0.55_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Range', 0.15_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, -6.0_c_float, 0.0_c_float, 22_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, 9.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('IRange', 0.2_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('IRange', 0.55_c_float, 0.5_c_float, -7.0_c_float, 0.0_c_float, 20_int32)
   ! the ranges' ends both at 0: the start's bounds meet at 0, read-only (`IRange`, without `AlwaysClamp`, would be
   ! unbounded were it not: 0 to 0 without `ClampZeroRange`), then apart again
   call g_drag('Range', 0.15_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Range', 0.15_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('IRange', 0.2_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 25_int32)
   call g_drag('IRange', 0.55_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 25_int32)
   call g_drag('IRange', 0.2_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('IRange', 0.55_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 10_int32)
   call g_cancel('Drag', 0.5_c_float, 6.0_c_float, 6_int32)
   call g_drag('DragD3', 0.1_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 7_int32)
   call g_drag('DragD3', 0.75_c_float, 0.5_c_float, -3.0_c_float, 0.0_c_float, 7_int32, ImGuiMod_Alt)
   call g_drag('MixedD', 0.5_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 6_int32)
   call g_drag('Zero', 0.5_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 6_int32)
   ! the text input (P20): Ctrl+click on sliders, double clicks on drags; typed, validated, reverted, deactivated
   call g_temp_edit('Float', 0.9_c_float, 'C', '0.75', 'E')
   call g_temp_edit('Int', 0.5_c_float, 'C', '15', 'E')
   call g_temp_edit('Player', 0.3_c_float, 'C', '', ' ')
   call g_temp_edit('Log##f', 0.4_c_float, 'C', '5e2', 'A')
   call g_temp_edit('S64', 0.5_c_float, 'C', '-999999', 'X')
   call g_temp_edit('Double', 0.5_c_float, 'C', 'abc', 'E')
   call g_temp_edit('LogD', 0.5_c_float, 'C', '  2.5  ', 'E')
   call g_temp_edit('Float3', 0.45_c_float, 'C', '0.5', 'E')
   call g_temp_edit('Int4', 0.64_c_float, 'C', '300', 'E')
   call g_temp_edit('Angle', 0.5_c_float, 'C', '45', 'E')
   call g_temp_edit('Mixed', 0.5_c_float, 'C', '0.2', 'E')
   call g_temp_edit('ItemRO', 0.5_c_float, 'C', '7', 'E')
   call g_temp_edit('Read-only', 0.5_c_float, 'C', '0.9', 'E')
   call g_temp_edit('NoRound', 0.5_c_float, 'C', '0.123456', 'A')
   call g_temp_edit('##V1', 0.5_c_float, 'C', '', ' ')
   call g_temp_edit('RevS', 0.5_c_float, 'C', '7', 'E')
   call g_temp_edit('RevS', 0.5_c_float, 'C', '-3', 'E')
   call g_temp_edit('Drag', 0.5_c_float, 'D', '1.5', 'E')
   call g_temp_edit('Clamped', 0.5_c_float, 'D', '5', 'E')
   call g_temp_edit('Clamped', 0.5_c_float, 'D', '-3', 'E')
   call g_temp_edit('DragInt', 0.5_c_float, 'D', '500', 'E')
   call g_temp_edit('DragS64', 0.5_c_float, 'D', '123456789012', 'E')
   call g_temp_edit('DragLog', 0.5_c_float, 'C', '1000', 'E')
   call g_temp_edit('Wrap', 0.5_c_float, 'D', '12', 'E')
   call g_temp_edit('Range', 0.15_c_float, 'D', '0.9', 'E')
   call g_temp_edit('IRange', 0.55_c_float, 'D', '70', 'E')
   call g_temp_edit('Zero', 0.5_c_float, 'D', '3', 'E')
   call g_temp_edit('DragD3', 0.75_c_float, 'D', '1e-5', 'E')
   call g_temp_edit('MixedD', 0.5_c_float, 'D', '2', 'E')
   call g_temp_edit('ZeroC', 0.5_c_float, 'D', '4', 'E')
   call g_temp_edit('RevD', 0.5_c_float, 'D', '25', 'E')
   call g_temp_edit('Speed0', 0.5_c_float, 'D', '0.625', ' ')
   call g_key(ImGuiKey_Backspace)
   call g_type('1')
   call g_key(ImGuiKey_Escape)
   fcur = fcur + 3_int32
   call g_temp_edit('Drag', 0.5_c_float, 'C', '-4.25', ' ')
   call g_click('Clamped', 0.5_c_float) ! (a drag after it clicked: the field deactivated, its text applied)
   call g_temp_edit('DragInt', 0.5_c_float, 'C', '77', ' ')
   call g_click('Drag', 0.5_c_float) ! (a drag above activated first: the text applied as the field is deactivated)
   call g_temp_edit('Speed0', 0.5_c_float, 'D', '', ' ')
   call g_key(ImGuiKey_Backspace)
   call g_key(ImGuiKey_Enter)
   fcur = fcur + 3_int32
   call g_move(5.0_c_float, 595.0_c_float)
   nf = fcur + 3_int32
   endsubroutine build_script

   subroutine inject(f)
   !< The events of frame `f`, queued.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: e !< Event.

   do e = 1_int32, nev
      if (ev_f(e) /= f) cycle
      select case (ev_k(e))
      case (EV_POS)
         call io_add_mouse_pos(ctx%io, ev_x(e), ev_y(e))
      case (EV_DOWN, EV_UP)
         call io_add_mouse_button(ctx%io, ev_b(e), ev_k(e) == EV_DOWN)
      case (EV_KDOWN, EV_KUP)
         call io_add_key(ctx%io, ev_b(e), ev_k(e) == EV_KDOWN)
      case (EV_CHAR)
         call io_add_char(ctx%io, ev_b(e))
      endselect
   enddo
   endsubroutine inject

   ! the UI

   subroutine script()
   !< The two windows and their widgets.
   logical :: vb !< Begin's result.

   call ui_set_next_window_pos(ctx, 10.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Sliders', ImGuiWindowFlags_NoDocking)
   call expect(fl() // 'Sliders Begin', vb)
   if (vb) call sliders()
   call ui_end(ctx)
   call ui_set_next_window_pos(ctx, 405.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Drags', ImGuiWindowFlags_NoDocking)
   call expect(fl() // 'Drags Begin', vb)
   if (vb) call drags()
   call ui_end(ctx)
   endsubroutine script

   subroutine sliders()
   !< The sliders.
   logical :: cb !< Result.

   cb = ui_slider_float(ctx, 'Float', bf(1), 0.0_c_float, 1.0_c_float)
   call post('Float', cb)
   cb = ui_slider_float(ctx, 'Log##f', bf(2), 0.001_c_float, 1000.0_c_float, '%.4f', FLOG)
   call post('Log##f', cb)
   cb = ui_slider_float(ctx, 'Cross##f', bf(3), -10.0_c_float, 10.0_c_float, '%.2f', FLOG)
   call post('Cross##f', cb)
   cb = ui_slider_int(ctx, 'Int', bi(1), 0_int32, 10_int32)
   call post('Int', cb)
   cb = ui_slider_int(ctx, 'Player', bi(2), 0_int32, 100_int32, '%d', ior(UI_SLIDER_FLAGS_NO_INPUT, FCLAMP))
   call post('Player', cb)
   lo64 = -1000_int64
   hi64 = 1000_int64
   cb = ui_slider_scalar(ctx, 'S64', bl(1), lo64, hi64)
   call post('S64', cb)
   lod = 0.0_c_double
   hid = 1.0_c_double
   cb = ui_slider_scalar(ctx, 'Double', bd(1), lod, hid, '%.6f')
   call post('Double', cb)
   lod = 0.001_c_double
   hid = 1000.0_c_double
   cb = ui_slider_scalar(ctx, 'LogD', bd(2), lod, hid, flags=FLOG)
   call post('LogD', cb)
   cb = ui_slider_float(ctx, 'Read-only', bf(4), 0.0_c_float, 1.0_c_float, flags=FRO)
   call post('Read-only', cb)
   cb = ui_slider_float(ctx, 'NoRound', bf(6), 0.0_c_float, 1.0_c_float, '%.1f', UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)
   call post('NoRound', cb)
   cb = ui_slider_float2(ctx, 'Float2', bf(8:9), 0.0_c_float, 1.0_c_float)
   call post('Float2', cb)
   cb = ui_slider_float3(ctx, 'Float3', bf(10:12), 0.0_c_float, 1.0_c_float, flags=FMARK)
   call post('Float3', cb)
   cb = ui_slider_float4(ctx, 'Float4', bf(13:16), -1.0_c_float, 1.0_c_float, '%.2f', FMARK)
   call post('Float4', cb)
   cb = ui_slider_int2(ctx, 'Int2', bi(4:5), 0_int32, 10_int32)
   call post('Int2', cb)
   cb = ui_slider_int3(ctx, 'Int3', bi(6:8), -5_int32, 5_int32, flags=FMARK)
   call post('Int3', cb)
   cb = ui_slider_int4(ctx, 'Int4', bi(9:12), 0_int32, 255_int32)
   call post('Int4', cb)
   cb = ui_slider_angle(ctx, 'Angle', bf(5))
   call post('Angle', cb)
   ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_MixedValue)
   cb = ui_slider_float(ctx, 'Mixed', bf(7), 0.0_c_float, 1.0_c_float)
   call post('Mixed', cb)
   ctx%current_item_flags = iand(ctx%current_item_flags, not(ImGuiItemFlags_MixedValue))
   ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_ReadOnly)
   cb = ui_slider_int(ctx, 'ItemRO', bi(3), 0_int32, 10_int32)
   call post('ItemRO', cb)
   ctx%current_item_flags = iand(ctx%current_item_flags, not(ImGuiItemFlags_ReadOnly))
   cb = ui_vslider_float(ctx, '##V1', 18.0_c_float, 120.0_c_float, bf(40), 0.0_c_float, 1.0_c_float)
   call post('##V1', cb)
   call ui_same_line(ctx)
   cb = ui_vslider_int(ctx, '##V2', 18.0_c_float, 120.0_c_float, bi(40), 0_int32, 5_int32)
   call post('##V2', cb)
   call ui_same_line(ctx)
   lod = -1.0_c_double
   hid = 1.0_c_double
   cb = ui_vslider_scalar(ctx, '##V3', 24.0_c_float, 120.0_c_float, bd(40), lod, hid, '%.2f')
   call post('##V3', cb)
   call ui_same_line(ctx)
   lof = 0.01_c_float
   hif = 100.0_c_float
   cb = ui_vslider_scalar(ctx, 'V4', 40.0_c_float, 120.0_c_float, bf(42), lof, hif, '%.1f', FLOG)
   call post('V4', cb)
   endsubroutine sliders

   subroutine drags()
   !< The drags.
   logical :: cb !< Result.

   cb = ui_drag_float(ctx, 'Drag', bf(20), 0.01_c_float)
   call post('Drag', cb)
   cb = ui_drag_float(ctx, 'Clamped', bf(21), 0.005_c_float, 0.0_c_float, 1.0_c_float, flags=FCLAMP)
   call post('Clamped', cb)
   cb = ui_drag_int(ctx, 'DragInt', bi(20), 0.2_c_float, 0_int32, 100_int32)
   call post('DragInt', cb)
   cb = ui_drag_scalar(ctx, 'DragS64', bl(20), 3.7_c_float)
   call post('DragS64', cb)
   lod = 0.01_c_double
   hid = 100.0_c_double
   cb = ui_drag_scalar(ctx, 'DragLog', bd(20), 0.002_c_float, lod, hid, '%.4f', ior(FLOG, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE))
   call post('DragLog', cb)
   lof = 0.0_c_float
   hif = 50.0_c_float
   call ui_push_item_flag(ctx, int(ImGuiItemFlags_LiveEditOnInputScalar, int32), .true.)
   cb = ui_drag_scalar(ctx, 'Speed0', bf(22), 0.0_c_float, lof, hif, '%.2f')
   call post('Speed0', cb)
   call ui_pop_item_flag(ctx)
   cb = ui_drag_float(ctx, 'DragRO', bf(23), 0.1_c_float, flags=FRO)
   call post('DragRO', cb)
   cb = ui_drag_int(ctx, 'Wrap', bi(21), 0.5_c_float, 0_int32, 9_int32, flags=UI_SLIDER_FLAGS_WRAP_AROUND)
   call post('Wrap', cb)
   cb = ui_drag_float2(ctx, 'Drag2', bf(27:28), 0.01_c_float)
   call post('Drag2', cb)
   cb = ui_drag_float3(ctx, 'Drag3', bf(29:31), 0.02_c_float, -1.0_c_float, 1.0_c_float, flags=FMARK)
   call post('Drag3', cb)
   cb = ui_drag_float4(ctx, 'Drag4', bf(32:35), 0.5_c_float, format='%.1f')
   call post('Drag4', cb)
   cb = ui_drag_int2(ctx, 'DInt2', bi(24:25), 0.3_c_float)
   call post('DInt2', cb)
   cb = ui_drag_int3(ctx, 'DInt3', bi(26:28), 0.5_c_float, 0_int32, 20_int32, flags=FMARK)
   call post('DInt3', cb)
   cb = ui_drag_int4(ctx, 'DInt4', bi(29:32))
   call post('DInt4', cb)
   cb = ui_drag_float_range2(ctx, 'Range', bf(24), bf(25), 0.01_c_float, 0.0_c_float, 1.0_c_float, '%.2f', flags=FCLAMP)
   call post('Range', cb)
   cb = ui_drag_int_range2(ctx, 'IRange', bi(22), bi(23), 0.25_c_float, 0_int32, 50_int32, 'Min %d', 'Max %d')
   call post('IRange', cb)
   cb = ui_drag_scalar_n(ctx, 'DragD3', bd(21:23), 0.05_c_float)
   call post('DragD3', cb)
   ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_MixedValue)
   cb = ui_drag_float(ctx, 'MixedD', bf(26), 0.1_c_float)
   call post('MixedD', cb)
   ctx%current_item_flags = iand(ctx%current_item_flags, not(ImGuiItemFlags_MixedValue))
   cb = ui_drag_float(ctx, 'Zero', bf(41), 0.1_c_float, flags=UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE)
   call post('Zero', cb)
   cb = ui_drag_float(ctx, 'ZeroC', bf(44), 0.1_c_float, flags=FCLAMP)
   call post('ZeroC', cb)
   cb = ui_drag_int(ctx, 'RevD', bi(41), 0.5_c_float, 10_int32, 0_int32, flags=FCLAMP)
   call post('RevD', cb)
   cb = ui_slider_float(ctx, 'RevS', bf(43), 1.0_c_float, 0.0_c_float, flags=FCLAMP)
   call post('RevS', cb)
   endsubroutine drags

   ! checks after a widget

   subroutine post(label, cb)
   !< After a widget: its result, whether it changed any value (a digest of all), the item's status, its rect recorded, the edit state when
   !< the item owns it.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: cb    !< Result.
   logical                      :: q(8)  !< The item's queries.
   integer(int64)               :: d     !< The values' digest.

   nwidgets = nwidgets + 1_int32
   call expect(fl() // label // ': result', cb)
   if (cb) nchanged = nchanged + 1_int32
   d = values_digest()
   call expect(fl() // label // ': values changed', d /= last_digest)
   last_digest = d
   q(1) = ui_is_item_hovered(ctx, 0_int32)
   if (q(1)) nhovered = nhovered + 1_int32
   q(2) = ui_is_item_active(ctx)
   q(3) = ui_is_item_activated(ctx)
   if (q(3)) nactivated = nactivated + 1_int32
   q(4) = ui_is_item_deactivated(ctx)
   q(5) = ui_is_item_deactivated_after_edit(ctx)
   if (q(5)) ndeact_edit = ndeact_edit + 1_int32
   q(6) = ui_is_item_edited(ctx)
   q(7) = ui_is_item_focused(ctx)
   q(8) = ui_is_item_visible(ctx)
   call expect(fl() // label // ': item', q, ctx%last_item_rect)
   call expect(fl() // label // ': ids', [ctx%active_id, ctx%last_item_id])
   call record(label, ctx%last_item_nav_rect)
   call check_state(label)
   if (ctx%temp_input_id /= 0_int32 .and. ctx%temp_input_id == ctx%last_item_id .and. ctx%temp_input_id /= last_opened) then
      opened = trim(opened) // ' ' // label
      last_opened = ctx%temp_input_id
   endif
   if (ctx%temp_input_id == 0_int32) last_opened = 0_int32
   endsubroutine post

   subroutine frame_values()
   !< Every value at the frame's end, one check each (recorded when it changes).
   integer(int32) :: k !< Value.

   do k = 1_int32, NV
      call expect(fl() // 'float ' // itoa(k), bf(k))
      call expect(fl() // 'int ' // itoa(k), bi(k))
      call expect(fl() // 'S64 ' // itoa(k), bl(k))
      call expect(fl() // 'double ' // itoa(k), bd(k))
   enddo
   endsubroutine frame_values

   function values_digest() result(d)
   !< A 64-bit digest of every value's bits (FNV-1a over 32-bit words).
   integer(int64)  :: d    !< Digest.
   integer(int64)  :: h(2) !< State (high, low).
   integer(int32)  :: k    !< Value.
   integer(int32)  :: w(2) !< Words.

   h = [3421674724_int64, 2216829733_int64]
   do k = 1_int32, NV
      call fnv_word(h, transfer(bf(k), 0_int32))
      call fnv_word(h, bi(k))
      w = transfer(bl(k), w)
      call fnv_word(h, w(1))
      call fnv_word(h, w(2))
      w = transfer(bd(k), w)
      call fnv_word(h, w(1))
      call fnv_word(h, w(2))
   enddo
   d = ior(ishft(h(1), 32), h(2))
   endfunction values_digest

   pure subroutine fnv_word(h, w)
   !< FNV-1a's step over a 32-bit word: h = (h xor w) * 0x100000001B3 mod 2**64, in 32-bit halves (no overflow).
   integer(int64), intent(inout) :: h(2) !< State (high, low), each in [0, 2**32).
   integer(int32), intent(in)    :: w    !< Word.
   integer(int64), parameter     :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter     :: P = 435_int64          !< 0x1B3, the prime's low part (its high part: 2**40).
   integer(int64)                :: lo, hi, plo           !< Halves, a product.

   lo = ieor(h(2), iand(int(w, int64), M32))
   hi = h(1)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   h = [hi, iand(plo, M32)]
   endsubroutine fnv_word

   subroutine check_state(label)
   !< Whether the last item owns the edit state; when it does, the state (`ImGuiInputTextState` and its stb state).
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: id, k, flags, cap !< Item, counter, flags, capacity.
   integer(int64)               :: hr(2), hc(2) !< Digests of the undo records and characters.
   logical                      :: owned !< The state is the item's.

   id = ctx%last_item_id
   owned = ui_input_text_state_active(ctx, id)
   call expect(fl() // label // ': edit state owned', owned)
   if (.not. owned) return
   nstates = nstates + 1_int32
   associate(st => ctx%input_text_state, u => ctx%input_text_state%undo)
   flags = st%flags
   cap = -1_int32
   if (iand(flags, int(ImGuiInputTextFlags_CallbackResize, int32)) == 0_int32) cap = st%buf_capacity
   call expect(fl() // label // ': state', [flags, st%text_len, st%revert_len, cap, st%cursor, st%select_start, &
                                           st%select_end, st%insert_mode, u%undo_point, u%redo_point, u%undo_char_point, &
                                           u%redo_char_point])
   call expect(fl() // label // ': state bits', [st%edited_before, st%edited_this_frame, st%validated_this_frame, &
                                                 st%want_reload_user_buf, st%single_line], [st%scroll(1), st%cursor_anim])
   if (iand(flags, int(ImGuiInputTextFlags_ReadOnly, int32)) == 0_int32 .and. st%text_len > 0_int32) &
      call expect(fl() // label // ': state text', st%text(1:st%text_len))
   if (st%revert_len > 0_int32) call expect(fl() // label // ': state revert', st%revert(1:st%revert_len))
   if (st%select_start /= st%select_end) nsel = nsel + 1_int32
   hr = [3421674724_int64, 2216829733_int64]
   do k = 0_int32, TE_UNDO_STATE_COUNT - 1_int32
      if (k >= u%undo_point .and. k < u%redo_point) cycle
      call fnv_word(hr, u%rec_where(k))
      call fnv_word(hr, u%rec_insert(k))
      call fnv_word(hr, u%rec_delete(k))
      call fnv_word(hr, u%rec_storage(k))
   enddo
   hc = [3421674724_int64, 2216829733_int64]
   do k = 0_int32, TE_UNDO_CHAR_COUNT - 1_int32
      if (k >= u%undo_char_point .and. k < u%redo_char_point) cycle
      call fnv_word(hc, ichar(u%chars(k + 1:k + 1), int32))
   enddo
   call expect(fl() // label // ': undo records', ior(ishft(hr(1), 32), hr(2)))
   call expect(fl() // label // ': undo characters', ior(ishft(hc(1), 32), hc(2)))
   endassociate
   endsubroutine check_state

   function rect_of(label) result(r)
   !< A recorded rect.
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) error stop 'figure_test_ui_value: the script aims at an item never recorded'
   endfunction rect_of

   ! helpers

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_value: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   function fl() result(s)
   !< The labels' prefix: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(frame_now) // ' '
   endfunction fl

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa
endmodule figure_test_ui_value_state

program figure_test_ui_value
!< figure_test_ui_value, the Fortran core's value widgets against recorded values: results, values, status, lists,
!< pictures.
!<
!< szaghi/figure#15 P19, P27 (K12): see figure_test_ui_value_state.
use figure_test_ui_value_state, only : run

implicit none

call run()
endprogram figure_test_ui_value
