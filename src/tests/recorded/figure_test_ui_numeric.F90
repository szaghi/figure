!< figure_test_ui_numeric_state, figure_test_ui_numeric's state and checks.
module figure_test_ui_numeric_state
!< figure_test_ui_numeric_state, figure_test_ui_numeric's state and checks.
!<
!< szaghi/figure#15 P20, P27 (K12): implementation B's numeric fields (figure_ui_widgets_number over
!< figure_ui_widgets_text), checked against the values recorded from B where it equalled Dear ImGui's
!< (figure_test_expect, src/tests/data/sbs). A headless application gives the fonts; B's context, set up as Dear
!< ImGui's was (figure_test_b_ui), runs the frames. Before each frame scripted input events (mouse moves and buttons,
!< keys with their modifiers, characters) are queued to B's context and the UI is built: a window of fields with step
!< buttons and without (`InputInt` with its default steps and without any, `InputFloat` without a step and with one,
!< `InputDouble` with steps, `InputScalar` of `S64` with steps and of `S64` near its largest value, of `S32` near its
!< smallest (the steps saturated), of `Double` with FIGURE's `%.6g` and `EnterReturnsTrue`, of `Float` `ReadOnly` with
!< a step (its buttons disabled), `InputInt` with `CharsHexadecimal` (`%08X`) and with `EnterReturnsTrue`) and a window
!< of the multi-component forms (`InputFloat2`/`3`/`4`, `InputInt2`/`3`/`4`, `InputScalarN` of `S32` with steps as
!< FIGURE's vector fields, of `Double` with `%.6g`, of `S64`) and of the item flags `LiveEditOnInputScalar` (applied at
!< every edit) and `MixedValue`. The script clicks the fields, types numbers (signs, exponents, a comma read as the
!< decimal point, blanks around), invalid text (left as it was), an empty text, validates with Enter, reverts with
!< Escape, deactivates by clicking elsewhere and on another field (the text applied the frame after), clicks the step
!< buttons, with Ctrl held (the fast step), holds one down (the button's repeat), up to the data types' limits.
!<
!< Checked on every frame (labels `f<frame> ...`) and after every widget: its return value, the program's values to
!< the bit, the item status queries, the item's rectangle, ID and the active ID, and, when the item owns the edit
!< state, B's `ImGuiInputTextState` (the text, its length, the text to revert to, the cursor and the selection, the
!< scroll, the flags kept, the undo state); `io.WantTextInput` each frame; the style's colours once; each frame's draw
!< lists (figure_test_expect's digests, to the bit) and the last frame's picture. B's own conditions too: enough
!< changes, activations, edit states and selections, and the final values of the saturated and typed fields.
!<
!< The characters are loaded in an order (`GLYPHS`: a `~` before the `8`) that kept the digits off the left border of
!< Dear ImGui's atlas texture when the values were recorded; B's atlas layout keeps that order.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_double
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real32
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings, ImGuiCond_FirstUseEver, &
                                ImGuiCol_COUNT, ImGuiItemFlags_MixedValue, ImGuiItemFlags_LiveEditOnInputScalar,       &
                                ImGuiMod_Ctrl, ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_ReadOnly,     &
                                ImGuiInputTextFlags_CharsHexadecimal, ImGuiInputTextFlags_CallbackResize,              &
                                ImGuiKey_Enter, ImGuiKey_Escape, ImGuiKey_Backspace, ImGuiKey_LeftArrow, ImGuiKey_End, &
                                ImGuiKey_Home, ImGuiKey_A, ImGuiKey_Z
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_layout, only : ui_calc_item_width
use figure_ui_render, only : ui_render, ui_texture_of
use figure_ui_scalar_format, only : UI_DATA_TYPE_S32, UI_DATA_TYPE_S64, UI_DATA_TYPE_DOUBLE
use figure_ui_textedit, only : TE_UNDO_STATE_COUNT, TE_UNDO_CHAR_COUNT
use figure_ui_widgets_number
use figure_ui_widgets_text, only : ui_input_text_state_active
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: MAXEV = 8192_int32      !< Scripted events.
integer(int32), parameter :: NV = 24_int32           !< Values of each kind.
integer(int32), parameter :: EV_POS = 1_int32, EV_DOWN = 2_int32, EV_UP = 3_int32, EV_KDOWN = 4_int32, EV_KUP = 5_int32, &
                             EV_CHAR = 6_int32 !< Event kinds: mouse move, button down, up, key down, up, a character.
integer(int32), parameter :: P_FIELD = 0_int32, P_MINUS = 1_int32, P_PLUS = 2_int32 !< Parts of a field with steps.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ01234567~89 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}@$^' !< The characters the UI uses, loaded before the frames.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< Failures of the test's own.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
character(len=32)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (the field, or the group with steps).
real(c_float)              :: rec_iw(MAXREC)    !< Items recorded: the item width they were laid out with.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
real(c_float)              :: iw_now = 0.0_c_float !< The item width before the widget being called.
! the values
real(c_float)              :: bf(NV)            !< Floats.
integer(c_int)             :: bi(NV)            !< Ints.
integer(int64)             :: bl(NV)            !< S64.
real(c_double)             :: bd(NV)            !< Doubles.
! the script
integer(int32)             :: nev = 0_int32     !< Events.
integer(int32)             :: ev_f(MAXEV)       !< Their frames.
integer(int32)             :: ev_k(MAXEV)       !< Their kinds.
integer(int32)             :: ev_b(MAXEV)       !< Their button, key or character.
real(c_float)              :: ev_x(MAXEV), ev_y(MAXEV) !< Their positions.
integer(int32)             :: fcur = 0_int32    !< The script's next frame.
integer(int32)             :: nf = 1000000_int32 !< Frames (set when the script is built).
real(c_float)              :: px = 0.0_c_float, py = 0.0_c_float !< The script's mouse.
! counters
integer(int32)             :: nchanged = 0_int32 !< Widgets returning true.
integer(int32)             :: nactivated = 0_int32 !< Items activated.
integer(int32)             :: ndeact_edit = 0_int32 !< Items deactivated after an edit.
integer(int32)             :: nedited = 0_int32 !< Items edited.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active.
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: nwidgets = 0_int32 !< Widgets checked.
integer(int32)             :: nstates = 0_int32 !< Edit states checked.
integer(int32)             :: nsel = 0_int32    !< States with a selection.
integer(int32)             :: nvalue_changes = 0_int32 !< Values changed (a frame to the next).
real(c_float)              :: bf_prev(NV)       !< Floats last frame.
integer(c_int)             :: bi_prev(NV)       !< Ints last frame.
integer(int64)             :: bl_prev(NV)       !< S64 last frame.
real(c_double)             :: bd_prev(NV)       !< Doubles last frame.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f    !< Frame.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_numeric: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style colours', reshape(ctx%style%colors(:, 0:int(ImGuiCol_COUNT, int32) - 1_int32), &
                                        [4_int32 * int(ImGuiCol_COUNT, int32)]))
   write(output_unit, '(A,F6.2)') 'figure_test_ui_numeric: font size ', ctx%font_size
   call init_values()
   f = 0_int32
   do
      f = f + 1_int32
      if (f > nf) exit
      if (f == 4_int32) call build_script()
      call inject(f)
      if (f > 1_int32) call end_frame()
      frame_now = f
      call ui_new_frame(ctx, B_DT)
      call expect(fl() // 'io.WantTextInput', ctx%want_text_input)
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      call script()
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
      call count_changes()
   enddo
   call end_frame()
   call b_ui_picture('last frame', bframe, W, H)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_numeric: frames checked ', nframes, &
      ', events ', nev, ', widgets checked ', nwidgets, ', changed ', nchanged, ', edited ', nedited, ', activated ', nactivated
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_numeric: deactivated after an edit ', &
      ndeact_edit, ', frames hovered ', nhover_frames, ', active ', nactive_frames, ', wanting text ', nwant_text, &
      ', edit states checked ', nstates, ' (selection ', nsel, '), value changes ', nvalue_changes
   write(output_unit, '(A,I0,A,I0,A,ES24.16,A,I0)') 'figure_test_ui_numeric: final Int ', bi(1), ', S64 near the top ', &
      bl(2), ', Double ', bd(1), ', S32 near the bottom ', bi(3)
   write(output_unit, '(A,I0,A,I0,1X,I0,A,F6.3)') 'figure_test_ui_numeric: final Hex ', bi(4), ', IN##s ', bi(15), bi(16), &
      ', Fixed ', bf(3)
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= nf - 3_int32 .and. nchanged >= 40_int32 .and. &
        nactivated >= 20_int32 .and. ndeact_edit >= 15_int32 .and. nstates >= 200_int32 .and. nsel >= 20_int32 .and. &
        nvalue_changes >= 40_int32 .and. bl(2) == huge(0_int64) .and. bi(3) == -huge(0_c_int) - 1_c_int .and. &
        bi(4) == 48880_c_int .and. bi(15) == 48_c_int .and. bi(16) == 1000_c_int .and. bf(3) == 4.0_c_float
   write(output_unit, '(A,I0)') 'figure_test_ui_numeric: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine end_frame()
   !< The frame ended and rendered; its draw data checked.

   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   endsubroutine end_frame

   subroutine init_values()
   !< The values at the start.
   integer(int32) :: k !< Counter.

   do k = 1_int32, NV
      bf(k) = 0.25_c_float * real(k, c_float)
      bi(k) = k * 3_c_int
      bl(k) = int(k, int64) * 11_int64 - 7_int64
      bd(k) = 0.125_c_double * real(k, c_double)
   enddo
   bi(1) = 5_c_int
   bi(3) = -2147483600_c_int
   bi(4) = 255_c_int
   bl(1) = 1000_int64
   bl(2) = huge(0_int64) - 20_int64
   bd(1) = 1.5_c_double
   bd(2) = 0.1_c_double
   bf(1) = 2.5_c_float
   bf(3) = 4.0_c_float
   bf_prev = bf
   bi_prev = bi
   bl_prev = bl
   bd_prev = bd
   endsubroutine init_values

   subroutine count_changes()
   !< B's values changed since the last frame, counted.
   integer(int32) :: k !< Value.

   do k = 1_int32, NV
      if (transfer(bf(k), 0_int32) /= transfer(bf_prev(k), 0_int32)) nvalue_changes = nvalue_changes + 1_int32
      if (bi(k) /= bi_prev(k)) nvalue_changes = nvalue_changes + 1_int32
      if (bl(k) /= bl_prev(k)) nvalue_changes = nvalue_changes + 1_int32
      if (transfer(bd(k), 0_int64) /= transfer(bd_prev(k), 0_int64)) nvalue_changes = nvalue_changes + 1_int32
   enddo
   bf_prev = bf
   bi_prev = bi
   bl_prev = bl
   bd_prev = bd
   endsubroutine count_changes

   subroutine record(label, r, iw)
   !< Keep B's rect of an item by label, and the item width it was laid out with.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   real(c_float),    intent(in) :: iw    !< Item width.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         rec_iw(i) = iw
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   rec_iw(nrec) = iw
   endsubroutine record

   ! the script: gestures expanded into one event a frame (Dear ImGui trickles its queue: one change a frame)

   subroutine add_ev(k, b, x, y)
   !< An event at the script's frame; the frame advances.
   integer(int32), intent(in) :: k    !< Kind.
   integer(int32), intent(in) :: b    !< Button, key or character.
   real(c_float),  intent(in) :: x, y !< Position (a move).

   if (nev >= MAXEV) error stop 'figure_test_ui_numeric: too many events'
   nev = nev + 1_int32
   ev_f(nev) = fcur
   ev_k(nev) = k
   ev_b(nev) = b
   ev_x(nev) = x
   ev_y(nev) = y
   fcur = fcur + 1_int32
   endsubroutine add_ev

   subroutine g_wait(n)
   !< Frames without events.
   integer(int32), intent(in) :: n !< Frames.

   fcur = fcur + n
   endsubroutine g_wait

   subroutine g_move(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x, y !< Position.

   px = x
   py = y
   call add_ev(EV_POS, 0_int32, x, y)
   endsubroutine g_move

   subroutine g_aim(label, comp, ncomp, part, fx)
   !< The mouse on a part of a recorded field: component `comp` of `ncomp` (`PushMultiItemsWidths`' split), its text
   !< field at the fraction `fx` of its width (`P_FIELD`) or the middle of its `-` or `+` button (a field with steps:
   !< the field narrowed by two frame heights and their spacing).
   character(len=*), intent(in) :: label  !< Item.
   integer(int32),   intent(in) :: comp   !< Component (1-based).
   integer(int32),   intent(in) :: ncomp  !< Components.
   integer(int32),   intent(in) :: part   !< `P_FIELD`, `P_MINUS`, `P_PLUS`.
   real(c_float),    intent(in) :: fx     !< Fraction of the text field's width.
   real(c_float)                :: r(4), iw, iis, bs, wi, x0, wc, fw, prev, next !< Rect, widths, positions.
   integer(int32)               :: i, k   !< Counters.

   call rect_of(label, r, iw)
   iis = ctx%style%item_inner_spacing(1)
   bs = ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float
   wi = iw - iis * real(ncomp - 1_int32, c_float)
   x0 = r(1)
   prev = 0.0_c_float
   wc = iw
   do i = 1_int32, comp
      next = real(int(wi * real(i, c_float) / real(ncomp, c_float)), c_float)
      if (ncomp == 1_int32) next = iw
      wc = max(next - prev, 1.0_c_float)
      if (i < comp) x0 = x0 + wc + iis
      prev = next
   enddo
   k = part
   if (k == P_FIELD) then
      if (fx < 0.0_c_float) then ! (no steps: the whole component)
         fw = wc
      else
         fw = max(1.0_c_float, wc - (bs + iis) * 2.0_c_float)
      endif
      call g_move(real(int(x0 + fw * abs(fx)), c_float), real(int(r(2) + bs * 0.5_c_float), c_float))
   else
      fw = max(1.0_c_float, wc - (bs + iis) * 2.0_c_float)
      call g_move(real(int(x0 + fw + iis + bs * (real(k, c_float) - 0.5_c_float) + iis * real(k - 1_int32, c_float)), &
                       c_float), real(int(r(2) + bs * 0.5_c_float), c_float))
   endif
   endsubroutine g_aim

   subroutine g_click(label, comp, ncomp, part, fx, mods, wait)
   !< Aim, (modifiers down,) press, release, (modifiers up,) frames idle (default 24: past the double-click time).
   character(len=*), intent(in)           :: label  !< Item.
   integer(int32),   intent(in)           :: comp   !< Component.
   integer(int32),   intent(in)           :: ncomp  !< Components.
   integer(int32),   intent(in)           :: part   !< Part.
   real(c_float),    intent(in)           :: fx     !< Fraction (a negative one: a field without steps).
   integer(int32),   intent(in), optional :: mods   !< `ImGuiMod_Ctrl` held.
   integer(int32),   intent(in), optional :: wait   !< Frames idle after.
   integer(int32)                         :: m, n   !< Modifiers, frames.

   m = 0_int32
   if (present(mods)) m = mods
   n = 24_int32
   if (present(wait)) n = wait
   call g_aim(label, comp, ncomp, part, fx)
   if (m /= 0_int32) call add_ev(EV_KDOWN, m, px, py)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   if (m /= 0_int32) call add_ev(EV_KUP, m, px, py)
   call g_wait(n)
   endsubroutine g_click

   subroutine g_hold(label, part, frames)
   !< Aim at a step button of a one-component field, press, hold `frames` frames (the button repeats), release.
   character(len=*), intent(in) :: label  !< Item.
   integer(int32),   intent(in) :: part   !< `P_MINUS`, `P_PLUS`.
   integer(int32),   intent(in) :: frames !< Frames held.

   call g_aim(label, 1_int32, 1_int32, part, 0.5_c_float)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call g_wait(frames)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(24_int32)
   endsubroutine g_hold

   subroutine g_key(key, mods)
   !< A key pressed with modifiers (each a frame down before, up after).
   integer(c_int), intent(in)           :: key  !< Key.
   integer(int32), intent(in), optional :: mods !< `ImGuiMod_*` held.
   integer(int32)                       :: m    !< Modifiers.

   m = 0_int32
   if (present(mods)) m = mods
   if (m /= 0_int32) call add_ev(EV_KDOWN, m, px, py)
   call add_ev(EV_KDOWN, int(key, int32), px, py)
   call add_ev(EV_KUP, int(key, int32), px, py)
   if (m /= 0_int32) call add_ev(EV_KUP, m, px, py)
   endsubroutine g_key

   subroutine g_type(text)
   !< ASCII text typed, a character a frame.
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: i    !< Position.

   do i = 1_int32, len(text, kind=int32)
      call add_ev(EV_CHAR, iachar(text(i:i), int32), px, py)
   enddo
   endsubroutine g_type

   subroutine g_enter()
   !< Enter pressed (the field validated), then frames idle.
   call g_key(ImGuiKey_Enter)
   call g_wait(3_int32)
   endsubroutine g_enter

   subroutine g_away()
   !< A click on the background of the first window, below its fields (the active field deactivated).
   call g_move(30.0_c_float, 560.0_c_float)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(24_int32)
   endsubroutine g_away

   subroutine g_edit(label, comp, ncomp, fx, text, how)
   !< A field clicked (its text all selected), `text` typed over it, then validated by `how`: Enter (`E`), Escape
   !< (`X`), a click away (`A`), or nothing (` `: the caller goes on).
   character(len=*), intent(in) :: label !< Item.
   integer(int32),   intent(in) :: comp  !< Component.
   integer(int32),   intent(in) :: ncomp !< Components.
   real(c_float),    intent(in) :: fx    !< Fraction (negative: a field without steps).
   character(len=*), intent(in) :: text  !< Text typed.
   character(len=1), intent(in) :: how   !< Validation.

   call g_click(label, comp, ncomp, P_FIELD, fx, wait=3_int32)
   call g_type(text)
   select case (how)
   case ('E')
      call g_enter()
   case ('X')
      call g_key(ImGuiKey_Escape)
      call g_wait(3_int32)
   case ('A')
      call g_away()
   endselect
   endsubroutine g_edit

   subroutine build_script()
   !< The gestures, from the rects recorded on the first frames.
   integer(int32) :: ctrl !< Modifier.

   ctrl = int(ImGuiMod_Ctrl, int32)
   fcur = 5_int32
   ! Int: hovered, typed and validated, the buttons, with Ctrl, held (repeat), Escape, invalid and empty texts
   call g_aim('Int', 1_int32, 1_int32, P_FIELD, 0.3_c_float)
   call g_wait(3_int32)
   call g_edit('Int', 1_int32, 1_int32, 0.3_c_float, '42', 'E')
   call g_click('Int', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('Int', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('Int', 1_int32, 1_int32, P_MINUS, 0.5_c_float)
   call g_click('Int', 1_int32, 1_int32, P_PLUS, 0.5_c_float, ctrl)
   call g_click('Int', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_hold('Int', P_PLUS, 50_int32)
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, '999', 'X')
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, 'abc', 'E')
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, '  -17  ', 'E')
   call g_click('Int', 1_int32, 1_int32, P_FIELD, 0.2_c_float, wait=3_int32)
   call g_key(ImGuiKey_Backspace)
   call g_enter()
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, '+8x', 'E')
   ! NoStep: no buttons; typed, deactivated by a click away (applied the frame after)
   call g_edit('NoStep', 1_int32, 1_int32, -0.5_c_float, '123456', 'A')
   call g_edit('NoStep', 1_int32, 1_int32, -0.5_c_float, '99999999999', 'E')
   ! Float: a decimal, a comma as the point, an exponent, a deactivation by a click on another field
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '3.25', 'E')
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '1,5', 'E')
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '-2.5e-3', 'E')
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '7.125', ' ')
   call g_edit('NoStep', 1_int32, 1_int32, -0.5_c_float, '77', 'E')
   ! FStep: the steps (0.5, fast 5) and the format %.2f
   call g_click('FStep', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('FStep', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_edit('FStep', 1_int32, 1_int32, 0.5_c_float, '0.333333', 'E')
   call g_click('FStep', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   ! Double: steps, typed with many digits, cursor moves and a deletion in the middle
   call g_click('Double', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('Double', 1_int32, 1_int32, P_PLUS, 0.5_c_float, ctrl)
   call g_edit('Double', 1_int32, 1_int32, 0.5_c_float, '3.14159265358979', ' ')
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_LeftArrow)
   call g_key(ImGuiKey_Backspace)
   call g_enter()
   ! S64: steps, typed large; S64max: the step saturated at the largest value; IntMin: at the smallest
   call g_click('S64', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_edit('S64', 1_int32, 1_int32, 0.4_c_float, '-123456789012345', 'E')
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('IntMin', 1_int32, 1_int32, P_MINUS, 0.5_c_float)
   call g_click('IntMin', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   ! Enter##d: EnterReturnsTrue, %.6g; Fixed: read-only (selected, not edited; the buttons disabled)
   call g_edit('Enter##d', 1_int32, 1_int32, -0.3_c_float, '6.02e23', 'E')
   call g_edit('Enter##d', 1_int32, 1_int32, -0.3_c_float, '0.000123', 'A')
   call g_edit('Fixed', 1_int32, 1_int32, 0.3_c_float, '55', 'E')
   call g_click('Fixed', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   ! Hex: %08X, CharsHexadecimal
   call g_edit('Hex', 1_int32, 1_int32, 0.3_c_float, 'beefxz', 'E')
   call g_click('Hex', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   ! EnterI: EnterReturnsTrue with steps
   call g_edit('EnterI', 1_int32, 1_int32, 0.3_c_float, '31', 'E')
   call g_click('EnterI', 1_int32, 1_int32, P_MINUS, 0.5_c_float)
   call g_edit('EnterI', 1_int32, 1_int32, 0.3_c_float, '64', 'A')
   ! the second window: components (a click on the next one deactivates the last), live edit, mixed value
   call g_edit('F2', 1_int32, 2_int32, -0.5_c_float, '1.25', ' ')
   call g_edit('F2', 2_int32, 2_int32, -0.5_c_float, '-8', 'E')
   call g_edit('F3', 2_int32, 3_int32, -0.5_c_float, '0.5', 'E')
   call g_edit('F4', 4_int32, 4_int32, -0.5_c_float, '12', 'A')
   call g_edit('I2', 1_int32, 2_int32, -0.5_c_float, '-4', 'E')
   call g_edit('I3', 3_int32, 3_int32, -0.5_c_float, '300', ' ')
   call g_edit('I4', 1_int32, 4_int32, -0.5_c_float, '7', 'E')
   call g_click('IN##s', 1_int32, 2_int32, P_PLUS, 0.5_c_float)
   call g_click('IN##s', 2_int32, 2_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_edit('IN##s', 2_int32, 2_int32, 0.5_c_float, '1000', 'E')
   call g_edit('DN', 1_int32, 2_int32, -0.5_c_float, '2.5e-7', 'E')
   call g_edit('DN', 2_int32, 2_int32, -0.5_c_float, '-1e300', 'A')
   call g_edit('S64N', 2_int32, 3_int32, -0.5_c_float, '9223372036854775807', 'E')
   call g_edit('S64N', 3_int32, 3_int32, -0.5_c_float, '-5', 'E')
   call g_edit('Live', 1_int32, 1_int32, 0.4_c_float, '2.75', ' ')
   call g_key(ImGuiKey_Backspace)
   call g_type('5')
   call g_key(ImGuiKey_Escape)
   call g_wait(3_int32)
   call g_click('Live', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_edit('Mixed', 1_int32, 1_int32, 0.4_c_float, '12', 'E')
   call g_edit('Mixed', 1_int32, 1_int32, 0.4_c_float, '', 'E')
   call g_click('Mixed', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_key(ImGuiKey_A, ctrl) ! (no field active: the key reaches nothing)
   call g_move(5.0_c_float, 595.0_c_float)
   nf = fcur + 3_int32
   endsubroutine build_script


   subroutine inject(f)
   !< The events of frame `f`, queued to B's context.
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
   vb = ui_begin(ctx, 'Numbers', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call expect(fl() // 'Numbers Begin', vb)
   if (vb) call numbers()
   call ui_end(ctx)
   call ui_set_next_window_pos(ctx, 405.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Vectors', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call expect(fl() // 'Vectors Begin', vb)
   if (vb) call vectors()
   call ui_end(ctx)
   endsubroutine script

   subroutine numbers()
   !< The first window: fields of one value.
   logical :: cb !< Result.

   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int(ctx, 'Int', bi(1))
   call post('Int', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int(ctx, 'NoStep', bi(2), 0_int32, 0_int32)
   call post('NoStep', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_float(ctx, 'Float', bf(1))
   call post('Float', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_float(ctx, 'FStep', bf(2), 0.5_c_float, 5.0_c_float, '%.2f')
   call post('FStep', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_double(ctx, 'Double', bd(1), 0.25_c_double, 10.0_c_double)
   call post('Double', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar(ctx, 'S64', bl(1), 7_int64, 1000_int64)
   call post('S64', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar(ctx, 'S64max', bl(2), 7_int64, format='%lld')
   call post('S64max', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar(ctx, 'IntMin', bi(3), 30_int32, 1000_int32)
   call post('IntMin', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar(ctx, 'Enter##d', bd(2), format='%.6g', flags=int(ImGuiInputTextFlags_EnterReturnsTrue, int32))
   call post('Enter##d', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar(ctx, 'Fixed', bf(3), 1.0_real32, format='%.1f', flags=int(ImGuiInputTextFlags_ReadOnly, int32))
   call post('Fixed', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int(ctx, 'Hex', bi(4), 1_int32, 16_int32, int(ImGuiInputTextFlags_CharsHexadecimal, int32))
   call post('Hex', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int(ctx, 'EnterI', bi(5), 2_int32, 20_int32, int(ImGuiInputTextFlags_EnterReturnsTrue, int32))
   call post('EnterI', cb)
   endsubroutine numbers

   subroutine vectors()
   !< The second window: the multi-component forms, the live edit, the mixed value.
   logical :: cb !< Result.

   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_float2(ctx, 'F2', bf(4:5))
   call post('F2', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_float3(ctx, 'F3', bf(6:8), '%.2f')
   call post('F3', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_float4(ctx, 'F4', bf(9:12), '%.1f')
   call post('F4', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int2(ctx, 'I2', bi(6:7))
   call post('I2', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int3(ctx, 'I3', bi(8:10))
   call post('I3', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int4(ctx, 'I4', bi(11:14))
   call post('I4', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar_n(ctx, 'IN##s', bi(15:16), 3_int32, 30_int32, '%d')
   call post('IN##s', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar_n(ctx, 'DN', bd(3:4), format='%.6g')
   call post('DN', cb)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_scalar_n(ctx, 'S64N', bl(3:5))
   call post('S64N', cb)
   call ui_push_item_flag(ctx, int(ImGuiItemFlags_LiveEditOnInputScalar, int32), .true.)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_float(ctx, 'Live', bf(13), 0.1_c_float, 1.0_c_float)
   call post('Live', cb)
   call ui_pop_item_flag(ctx)
   call ui_push_item_flag(ctx, int(ImGuiItemFlags_MixedValue, int32), .true.)
   iw_now = ui_calc_item_width(ctx)
   cb = ui_input_int(ctx, 'Mixed', bi(17), 1_int32, 10_int32)
   call post('Mixed', cb)
   call ui_pop_item_flag(ctx)
   endsubroutine vectors

   ! checks after a widget

   subroutine post(label, cb)
   !< After a widget: its result, every value to the bit, the item's status, rect and IDs, its rect recorded, the edit
   !< state when the item owns it.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: cb    !< Result.
   logical                      :: q(8)  !< The item's queries.

   nwidgets = nwidgets + 1_int32
   call expect(fl() // label // ': result', cb)
   if (cb) nchanged = nchanged + 1_int32
   call check_values(label)
   q(1) = ui_is_item_hovered(ctx, 0_int32)
   q(2) = ui_is_item_active(ctx)
   q(3) = ui_is_item_activated(ctx)
   q(4) = ui_is_item_deactivated(ctx)
   q(5) = ui_is_item_deactivated_after_edit(ctx)
   q(6) = ui_is_item_edited(ctx)
   q(7) = ui_is_item_focused(ctx)
   q(8) = ui_is_item_visible(ctx)
   if (q(3)) nactivated = nactivated + 1_int32
   if (q(5)) ndeact_edit = ndeact_edit + 1_int32
   if (q(6)) nedited = nedited + 1_int32
   call expect(fl() // label // ': item', q, ctx%last_item_rect)
   call expect(fl() // label // ': item ID, active ID', [ctx%last_item_id, ctx%active_id])
   call record(label, ctx%last_item_rect, iw_now)
   call check_state(label)
   endsubroutine post

   subroutine check_values(label)
   !< Every value, to the bit.
   character(len=*), intent(in) :: label !< The widget just called.

   call expect(fl() // label // ': floats', bf)
   call expect(fl() // label // ': ints', bi)
   call expect(fl() // label // ': S64 (as int32 pairs)', transfer(bl, 0_int32, 2_int32 * NV))
   call expect(fl() // label // ': doubles', bd)
   endsubroutine check_values

   subroutine check_state(label)
   !< The edit state, when the last item owns it: its text, the text to revert to, flags, cursor, selection, scroll,
   !< blink timer, the frame's flags, stb's insert mode and undo state (the records and bytes outside the gap between
   !< the undo and redo points).
   character(len=*), intent(in) :: label  !< Label.
   integer(int32)               :: id, k, n !< Item, counters.
   integer(int32)               :: und(5 * TE_UNDO_STATE_COUNT) !< Undo records in use.
   integer(int32)               :: uch(TE_UNDO_CHAR_COUNT) !< Undo bytes in use.
   logical                      :: owned  !< B's state is the item's.

   id = ctx%last_item_id
   owned = ui_input_text_state_active(ctx, id)
   call expect(fl() // label // ': edit state owned', owned)
   if (.not. owned) return
   nstates = nstates + 1_int32
   associate(st => ctx%input_text_state)
   call expect(fl() // label // ': state flags, lengths, cursor, selection, insert mode', &
               [st%flags, st%text_len, st%revert_len, st%cursor, st%select_start, st%select_end, st%insert_mode])
   if (iand(st%flags, int(ImGuiInputTextFlags_ReadOnly, int32)) == 0_int32 .and. st%text_len > 0_int32) &
      call expect(fl() // label // ': state text', st%text(1:st%text_len))
   if (st%revert_len > 0_int32) call expect(fl() // label // ': text to revert to', st%revert(1:st%revert_len))
   if (iand(st%flags, int(ImGuiInputTextFlags_CallbackResize, int32)) == 0_int32) &
      call expect(fl() // label // ': buffer capacity', st%buf_capacity)
   call expect(fl() // label // ': state edited before, this frame, validated, reload, single line', &
               [st%edited_before, st%edited_this_frame, st%validated_this_frame, st%want_reload_user_buf, st%single_line], &
               [st%scroll(1), st%cursor_anim])
   if (st%select_start /= st%select_end) nsel = nsel + 1_int32
   associate(u => st%undo)
   call expect(fl() // label // ': undo points', [u%undo_point, u%redo_point, u%undo_char_point, u%redo_char_point])
   n = 0_int32
   do k = 0_int32, TE_UNDO_STATE_COUNT - 1_int32
      if (k >= u%undo_point .and. k < u%redo_point) cycle
      und(n + 1:n + 5) = [k, u%rec_where(k), u%rec_insert(k), u%rec_delete(k), u%rec_storage(k)]
      n = n + 5_int32
   enddo
   if (n > 0_int32) call expect(fl() // label // ': undo records', und(1:n))
   n = 0_int32
   do k = 0_int32, TE_UNDO_CHAR_COUNT - 1_int32
      if (k >= u%undo_char_point .and. k < u%redo_char_point) cycle
      n = n + 1_int32
      uch(n) = ichar(u%chars(k + 1:k + 1), int32)
   enddo
   if (n > 0_int32) call expect(fl() // label // ': undo bytes', uch(1:n))
   endassociate
   endassociate
   endsubroutine check_state

   subroutine rect_of(label, r, iw)
   !< A recorded rect and item width.
   character(len=*), intent(in)  :: label !< Label.
   real(c_float),    intent(out) :: r(4)  !< Rect.
   real(c_float),    intent(out) :: iw    !< Item width.
   integer(int32)                :: i     !< Counter.

   r = 0.0_c_float
   iw = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         r = rec_rect(:, i)
         iw = rec_iw(i)
      endif
   enddo
   if (all(r == 0.0_c_float)) error stop 'figure_test_ui_numeric: the script aims at an item never recorded'
   endsubroutine rect_of

   ! helpers

   subroutine fail(msg)
   !< A failure of the test's own (printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nfail <= 40_int32) write(output_unit, '(2A)') 'figure_test_ui_numeric: FAIL ', msg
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
endmodule figure_test_ui_numeric_state

program figure_test_ui_numeric
!< figure_test_ui_numeric, the Fortran core's numeric fields (`InputScalar` and its forms), recorded.
!<
!< szaghi/figure#15 P20, P27 (K12): see figure_test_ui_numeric_state.
use figure_test_ui_numeric_state, only : run

implicit none

call run()
endprogram figure_test_ui_numeric
