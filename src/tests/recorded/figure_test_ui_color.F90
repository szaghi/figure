!< figure_test_ui_color_state, figure_test_ui_color's state and checks.
module figure_test_ui_color_state
!< figure_test_ui_color_state, figure_test_ui_color's state and checks.
!<
!< szaghi/figure#15 P19 (the colour widgets), P27 (K12): implementation B's colour pickers and colour edits, checked
!< against the values recorded from B where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs: each
!< frame's draw lists to the bit, the last frame's picture at 0 pixels over threshold 2). A headless application gives
!< the fonts; B's context, set up as Dear ImGui's was (figure_test_b_ui), runs NF frames; before each frame scripted
!< mouse and keyboard events (moves, left and right presses and releases, keys, characters) are queued to B's context,
!< then the UI is built in three windows: colour pickers drawn in place (`ColorPicker4`, `ColorPicker3`) with the
!< `ImGuiColorEditFlags` sets `NoInputs | AlphaBar` (hue bar, alpha bar, side preview, label), `NoInputs |
!< PickerHueWheel` through `ColorPicker3` (`NoAlpha`), `NoInputs | AlphaBar | NoSidePreview | PickerHueWheel | Float`,
!< `NoInputs | NoAlpha` (no picker form: the right click's options popup, its two previews, the wheel picked there and
!< stored), `NoInputs | InputHSV | AlphaBar | PickerHueBar | NoLabel` with a reference colour (`Current`, `Original`, a
!< click on the original restoring it), `NoInputs | NoAlpha | PickerHueWheel | PickerNoRotate | AlphaPreviewHalf`,
!< `AlphaBar` with its three input rows (RGB, HSV, hexadecimal) and `Float | NoAlpha | PickerHueBar | DisplayRGB |
!< DisplayHSV` with two (P11, from pure green); colour edits as FIGURE builds them (`ColorEdit3(NoInputs | NoLabel)`,
!< the gradient editor's; `ColorEdit4(NoInputs | AlphaBar)`; `ColorEdit4(AlphaBar)`, `ig_color_edit`'s, with its input
!< row), their swatches clicked to open the picker popup (its picker, with the three rows, dragged, the popup closed by
!< a click outside), the last one's options popup (HSV picked for the stored display, `Copy as..` and its popup). The
!< mouse drags the saturation-value squares and triangles (inside, then outside: clamped, the closest point), the hue
!< bars and wheels, the alpha bars, through grey and black (the hue and saturation kept); then the rows' drags: P11's
!< HSV row (`DragFloat`, `%0.3f`), its value; its RGB row (`DragFloat`, the R/G/B markers), green dragged past 0, where
!< the colour would turn black and lose its hue (`value_changed_fix_hue_wrap` keeps the hue and halves the value: P11
!< must never be black); P5's RGB row (`DragInt`, `%3d`, the markers), green; its HSV row, the hue; the last edit's HSV
!< row (`DragInt`, `H:%3d`, the letters), the saturation; a right click on a drag of P5 (the row's own options popup:
!< the data type, `Copy as..`), closed by a click outside.
!<
!< The hexadecimal rows (P20: an `InputText` with `CharsUppercase`): P5's is clicked, its text selected (Ctrl+A) and
!< typed over in lower case (`#ff8000c0`: each character applied as typed, the colour read back with `%02X`), a partial
!< text (`12 34 zz`: the components not read 0, the alpha 255), signs (`-1+2`), Escape (the text reverted); a double
!< click on P5's red drag types 128 (the drags' text input). The characters are loaded in an order (`GLYPHS`: a `~`
!< before the `8`) that kept the digits off the left border of Dear ImGui's atlas texture.
!<
!< Checked on each frame (labels `f<frame> ...`, recorded when they change): every widget's result (`: pressed`) and its
!< colour within 1e-6 (`: colour`), the stored options (`io.ConfigColorEditFlags`), `io.WantTextInput`, `IsPopupOpen`
!< (any), the windows' `Begin`, the last item's queries and rect after each widget (`: item`) and the style's alpha;
!< each frame's draw data (`f<frame> frame`); the last frame's picture; at the start the style's colours and the glyphs'
!< text size. The test's own conditions: frames wanting text, P5 changed by its hexadecimal field, every widget
!< changed, frames with a popup open, the stored options changed, the hue wrap cancelled (P11 never black).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking,                                   &
                                ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel, ImGuiColorEditFlags_NoAlpha,  &
                                ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoLabel,                              &
                                ImGuiColorEditFlags_NoSidePreview, ImGuiColorEditFlags_AlphaPreviewHalf,                &
                                ImGuiColorEditFlags_AlphaBar, ImGuiColorEditFlags_Float, ImGuiColorEditFlags_PickerHueBar, &
                                ImGuiColorEditFlags_PickerHueWheel, ImGuiColorEditFlags_PickerNoRotate,                 &
                                ImGuiColorEditFlags_InputHSV, ImGuiColorEditFlags_DefaultOptions_,                      &
                                ImGuiColorEditFlags_DisplayRGB, ImGuiColorEditFlags_DisplayHSV, ImGuiMod_Ctrl,          &
                                ImGuiKey_A, ImGuiKey_Enter, ImGuiKey_Escape
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_layout, only : ui_same_line, ui_set_next_item_width
use figure_ui_popup, only : ui_is_popup_open
use figure_ui_render, only : ui_render, ui_texture_of
use figure_ui_widgets_color
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 760_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 330_int32          !< Frames.
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NW = 11_int32           !< Colour widgets.
integer(int32), parameter :: NQ = 10_int32           !< Item queries checked.
integer(int32), parameter :: ANY_POPUP = ior(ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel) !< Any popup.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ01234567~89 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.
character(len=*), parameter :: LABELS(NW) = [character(len=12) :: 'Bar##p1', 'Wheel##p2', '##p3', 'Opt##p4', 'In##p5', &
                                             '##p6', 'Rot##p7', 'Stop##e1', 'Edit4##e2', 'Full##e3', 'Wrap##p11'] !< Labels.
integer(int32), parameter :: FLAGS(NW) = [ &
   ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_AlphaBar), ImGuiColorEditFlags_PickerHueBar), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_PickerHueWheel), &
   ior(ior(ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_AlphaBar), ImGuiColorEditFlags_NoSidePreview), &
       ImGuiColorEditFlags_PickerHueWheel), ImGuiColorEditFlags_Float), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoAlpha), &
   ImGuiColorEditFlags_AlphaBar, &
   ior(ior(ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_InputHSV), ImGuiColorEditFlags_AlphaBar), &
       ImGuiColorEditFlags_PickerHueBar), ImGuiColorEditFlags_NoLabel), &
   ior(ior(ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoAlpha), ImGuiColorEditFlags_PickerHueWheel), &
       ImGuiColorEditFlags_PickerNoRotate), ImGuiColorEditFlags_AlphaPreviewHalf), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoLabel), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_AlphaBar), &
   ImGuiColorEditFlags_AlphaBar, &
   ior(ior(ior(ior(ImGuiColorEditFlags_Float, ImGuiColorEditFlags_NoAlpha), ImGuiColorEditFlags_PickerHueBar), &
       ImGuiColorEditFlags_DisplayRGB), ImGuiColorEditFlags_DisplayHSV)] !< Widgets' flags.
real(c_float), parameter :: WIDTHS(NW) = [200.0_c_float, 170.0_c_float, 170.0_c_float, 170.0_c_float, 130.0_c_float, &
                                          170.0_c_float, 140.0_c_float, 0.0_c_float, 0.0_c_float, 260.0_c_float, &
                                          140.0_c_float] !< Widths.
logical, parameter :: ABAR(NW) = [.true., .false., .true., .false., .true., .true., .false., .false., .true., .false., &
                                  .false.] !< Alpha bars.
real(c_float), parameter :: COL0(4, NW) = reshape([ &
   0.8_c_float, 0.3_c_float, 0.2_c_float, 0.7_c_float, 0.2_c_float, 0.6_c_float, 0.9_c_float, 1.0_c_float, &
   0.5_c_float, 0.5_c_float, 0.1_c_float, 0.4_c_float, 0.1_c_float, 0.9_c_float, 0.4_c_float, 1.0_c_float, &
   0.6_c_float, 0.2_c_float, 0.8_c_float, 0.5_c_float, 0.3_c_float, 0.7_c_float, 0.8_c_float, 0.9_c_float, &
   0.9_c_float, 0.9_c_float, 0.2_c_float, 1.0_c_float, 0.25_c_float, 0.5_c_float, 0.75_c_float, 1.0_c_float, &
   0.9_c_float, 0.1_c_float, 0.5_c_float, 0.6_c_float, 0.3_c_float, 0.7_c_float, 0.3_c_float, 0.7_c_float, &
   0.0_c_float, 0.4_c_float, 0.0_c_float, 1.0_c_float], [4, 11]) !< Start.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< Failures of the test's own.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: nhex_changed = 0_int32 !< Frames P5 changed while its hexadecimal field was active.
logical                    :: hex_changed = .false. !< P5 changed this frame.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were checked.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true.
integer(int32)             :: npressed = 0_int32 !< Widgets returning true.
integer(int32)             :: nchanged(NW) = 0_int32 !< Frames each widget changed its colour.
integer(int32)             :: nopen_frames = 0_int32 !< Frames with a popup open.
integer(int32)             :: ncfg_changes = 0_int32 !< Frames the stored options changed.
integer(int32)             :: last_cfg = 0_int32 !< The stored options, last frame.
real(c_float)              :: geo(2, NW) = 0.0_c_float !< Each widget's top-left, from its item rect.
logical                    :: p11_black = .false. !< P11 black during or after its green's drag (the hue wrap not cancelled).
real(c_float)              :: col_b(4, NW)      !< The colours.
real(c_float)              :: ref_b(4) = [0.6_c_float, 0.4_c_float, 0.5_c_float, 0.25_c_float] !< The reference colour.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s    !< Frame, counter.
   logical        :: ok      !< Passed.
   logical        :: ok_e    !< The recorded checks passed.
   logical        :: wrapped !< P11's hue wrap cancelled.

   col_b = COL0
   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_color: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style: colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   if (ctx%config_color_edit_flags /= ImGuiColorEditFlags_DefaultOptions_) call fail('B''s stored options differ at start')
   last_cfg = ctx%config_color_edit_flags
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => ui_texture_of
         nframes = nframes + 1_int32
         call b_ui_drawdata(nframes, bframe)
      endif
      call ui_new_frame(ctx, B_DT)
      call expect('f' // itoa(f) // ' want text input', ctx%want_text_input)
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   call b_ui_picture('last frame', bframe, W, H)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_color: frames checked ', nframes, ', frames wanting text ', &
      nwant_text
   write(output_unit, '(A,I0)') 'figure_test_ui_color: P5 changed by its hexadecimal field ', nhex_changed
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_color: items queried ', nitems, ', pressed ', npressed, &
      ', frames with a popup open ', nopen_frames, ', stored options changed ', ncfg_changes
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_color: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   write(output_unit, '(A,11(1X,I0))') 'figure_test_ui_color: frames changed per widget', nchanged
   do s = 1_int32, NW
      write(output_unit, '(3A,4(1X,Z8.8))') 'figure_test_ui_color: final ', trim(LABELS(s)), ':', &
         transfer(col_b(:, s), [0_int32, 0_int32, 0_int32, 0_int32])
   enddo
   ! the hue wrap: P11's green (its only component) dragged past 0 never made it black (the hue kept, the value halved)
   wrapped = .not. p11_black .and. transfer(col_b(1, 11), 0_int32) == 0_int32 .and. &
             transfer(col_b(3, 11), 0_int32) == 0_int32 .and. col_b(2, 11) > 0.0_c_float
   write(output_unit, '(A,L1)') 'figure_test_ui_color: the hue wrap cancelled (P11 not black) ', wrapped
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. nwant_text >= 40_int32 .and. &
        nhex_changed >= 10_int32 .and. all(nchanged /= 0_int32) .and. nopen_frames > 20_int32 .and. &
        ncfg_changes >= 2_int32 .and. wrapped
   write(output_unit, '(A,I0)') 'figure_test_ui_color: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine e_key(key, down)
   !< A key event.
   integer(int32), intent(in) :: key  !< Key (`ImGuiKey_*`, `ImGuiMod_*`).
   logical,        intent(in) :: down !< Pressed.

   call io_add_key(ctx%io, key, down)
   endsubroutine e_key

   subroutine e_char(c)
   !< A character typed.
   character(len=1), intent(in) :: c !< Character (ASCII).

   call io_add_char(ctx%io, int(iachar(c), int32))
   endsubroutine e_char

   subroutine e_btn(button, down)
   !< A button event (0 left, 1 right).
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn

   pure function sq() result(s)
   !< The frame height (a swatch's, a bar's width).
   real(c_float) :: s !< Height [pixels].

   s = ctx%font_size + 2.0_c_float * ctx%style%frame_padding(2)
   endfunction sq

   pure function svs(k) result(s)
   !< A picker's saturation-value side (as `ColorPicker4`), the edits' popup pickers 12 frame heights wide.
   integer(int32), intent(in) :: k !< Widget.
   real(c_float)              :: s !< Side [pixels].
   real(c_float)              :: wd !< Width.

   wd = WIDTHS(k)
   if (k == 8_int32 .or. k == 9_int32) wd = sq() * 12.0_c_float
   s = max(sq(), wd - merge(2.0_c_float, 1.0_c_float, ABAR(k)) * (sq() + ctx%style%item_inner_spacing(1)))
   endfunction svs

   subroutine popup_origin(k)
   !< The top popup's picker origin for an edit's popup (its window's contents start, its label's line and the spacing
   !< below).
   integer(int32), intent(in) :: k  !< Widget (8, 9).
   integer(int32)             :: pw !< Popup window.

   if (ctx%n_open_popups < 1_int32) then
      call fail('frame ' // itoa(frame_now) // ': the script aims at a popup not open')
      return
   endif
   pw = ctx%open_popups(ctx%n_open_popups)%window
   if (pw < 1_int32) return
   geo(1, k) = ctx%windows(pw)%cursor_start_pos(1)
   geo(2, k) = ctx%windows(pw)%cursor_start_pos(2) + ctx%font_size + 2.0_c_float * ctx%style%item_spacing(2)
   endsubroutine popup_origin

   function popup_start() result(p)
   !< The top popup window's contents start.
   real(c_float)  :: p(2) !< Start [pixels].
   integer(int32) :: pw   !< Popup window.

   p = 0.0_c_float
   if (ctx%n_open_popups < 1_int32) then
      call fail('frame ' // itoa(frame_now) // ': the script aims at a popup not open')
      return
   endif
   pw = ctx%open_popups(ctx%n_open_popups)%window
   if (pw > 0_int32) p = ctx%windows(pw)%cursor_start_pos
   endfunction popup_start

   subroutine at_sv(k, fx, fy)
   !< The mouse at fractions of a picker's saturation-value square.
   integer(int32), intent(in) :: k      !< Widget.
   real(c_float),  intent(in) :: fx, fy !< Fractions.

   call e_pos(geo(1, k) + svs(k) * fx, geo(2, k) + svs(k) * fy)
   endsubroutine at_sv

   subroutine at_hue(k, fy)
   !< The mouse on a picker's hue bar.
   integer(int32), intent(in) :: k  !< Widget.
   real(c_float),  intent(in) :: fy !< Fraction of its height.

   call e_pos(geo(1, k) + svs(k) + ctx%style%item_inner_spacing(1) + sq() * 0.5_c_float, geo(2, k) + svs(k) * fy)
   endsubroutine at_hue

   subroutine at_alpha(k, fy)
   !< The mouse on a picker's alpha bar.
   integer(int32), intent(in) :: k  !< Widget.
   real(c_float),  intent(in) :: fy !< Fraction of its height.

   call e_pos(geo(1, k) + svs(k) + 2.0_c_float * ctx%style%item_inner_spacing(1) + sq() * 1.5_c_float, &
              geo(2, k) + svs(k) * fy)
   endsubroutine at_alpha

   subroutine at_wheel(k, deg, dx, dy)
   !< The mouse on a picker's hue wheel (an angle, in the middle of the ring) or off its centre.
   integer(int32), intent(in)           :: k      !< Widget.
   real(c_float),  intent(in)           :: deg    !< Angle [degrees] (ignored with dx, dy).
   real(c_float),  intent(in), optional :: dx, dy !< Offset from the centre instead [pixels].
   real(c_float)                        :: cx, cy, r !< Centre, ring's middle radius.

   cx = geo(1, k) + (svs(k) + sq()) * 0.5_c_float
   cy = geo(2, k) + svs(k) * 0.5_c_float
   r = svs(k) * 0.46_c_float
   if (present(dx)) then
      call e_pos(cx + dx, cy + dy)
   else
      call e_pos(cx + r * cos(deg * 0.017453292_c_float), cy + r * sin(deg * 0.017453292_c_float))
   endif
   endsubroutine at_wheel

   subroutine at_row(k, row, n, dx)
   !< The mouse on a component's drag of an input row (the middle of its frame, moved by `dx`): a picker's row below its
   !< saturation-value square (0 the first, RGB, 1 the second, HSV), or E3's row (`k` 10, `row` 0).
   integer(int32), intent(in) :: k   !< Widget (a picker, or 10).
   integer(int32), intent(in) :: row !< Row.
   integer(int32), intent(in) :: n   !< Component, 1-based.
   real(c_float),  intent(in) :: dx  !< Offset [pixels].
   real(c_float)              :: rw, wi, x0, x1, y !< The row's width, the drags' widths, the drag's ends, the ordinate.
   integer(int32)             :: c   !< Components.

   c = merge(3_int32, 4_int32, iand(FLAGS(k), ImGuiColorEditFlags_NoAlpha) /= 0_int32)
   if (k == 10_int32) then
      rw = WIDTHS(k) - sq() - ctx%style%item_inner_spacing(1)
      y = geo(2, k) + 0.5_c_float * sq()
   else
      rw = WIDTHS(k)
      y = geo(2, k) + svs(k) + ctx%style%item_spacing(2) + real(row, c_float) * (sq() + ctx%style%item_spacing(2)) + &
          0.5_c_float * sq()
   endif
   wi = rw - ctx%style%item_inner_spacing(1) * real(c - 1_int32, c_float)
   x0 = geo(1, k) + aint(wi * real(n - 1_int32, c_float) / real(c, c_float)) + &
        real(n - 1_int32, c_float) * ctx%style%item_inner_spacing(1)
   x1 = geo(1, k) + aint(wi * real(n, c_float) / real(c, c_float)) + real(n - 1_int32, c_float) * ctx%style%item_inner_spacing(1)
   call e_pos(0.5_c_float * (x0 + x1) + dx, y)
   endsubroutine at_row

   subroutine e_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.
   real(c_float)              :: p(2), x, y !< A popup's start, a point.

   select case (f)
   ! P1: the square (out of it: clamped), the hue bar, the alpha bar
   case (4)
      call at_sv(1_int32, 0.3_c_float, 0.3_c_float)
   case (6)
      call at_sv(1_int32, 0.6_c_float, 0.5_c_float)
   case (7)
      call at_sv(1_int32, 1.3_c_float, -0.2_c_float)
   case (8)
      call at_sv(1_int32, 0.9_c_float, 0.95_c_float)
   case (11)
      call at_hue(1_int32, 0.2_c_float)
   case (13)
      call at_hue(1_int32, 0.7_c_float)
   case (14)
      call at_hue(1_int32, 1.5_c_float)
   case (15)
      call at_hue(1_int32, 0.4_c_float)
   case (18)
      call at_alpha(1_int32, 0.5_c_float)
   case (20)
      call at_alpha(1_int32, 0.1_c_float)
   case (21)
      call at_alpha(1_int32, -0.3_c_float)
   ! P2 (ColorPicker3): the wheel, then the triangle (out of it: its closest point)
   case (24)
      call at_wheel(2_int32, 30.0_c_float)
   case (26)
      call at_wheel(2_int32, 120.0_c_float)
   case (27)
      call at_wheel(2_int32, 250.0_c_float)
   case (28)
      call at_wheel(2_int32, 340.0_c_float)
   case (31)
      call at_wheel(2_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (33)
      call at_wheel(2_int32, 0.0_c_float, 10.0_c_float, 5.0_c_float)
   case (34)
      call at_wheel(2_int32, 0.0_c_float, 0.0_c_float, -svs(2_int32) * 0.38_c_float)
   case (35)
      call at_wheel(2_int32, 0.0_c_float, -svs(2_int32) * 0.9_c_float, 7.0_c_float)
   ! P3: its wheel, its alpha bar, its triangle
   case (38)
      call at_wheel(3_int32, 200.0_c_float)
   case (40)
      call at_wheel(3_int32, 210.0_c_float)
   case (43)
      call at_alpha(3_int32, 0.3_c_float)
   case (45)
      call at_alpha(3_int32, 0.8_c_float)
   case (48)
      call at_wheel(3_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (50)
      call at_wheel(3_int32, 0.0_c_float, 5.0_c_float, -8.0_c_float)
   ! P6 (InputHSV): the square through grey and black, the hue bar to 1, the original swatch
   case (53)
      call at_sv(6_int32, 0.2_c_float, 0.8_c_float)
   case (55)
      call at_sv(6_int32, 0.0_c_float, 0.0_c_float)
   case (56)
      call at_sv(6_int32, 0.5_c_float, 1.0_c_float)
   case (59)
      call at_hue(6_int32, 0.9_c_float)
   case (61)
      call at_hue(6_int32, 1.0_c_float)
   case (64)
      x = geo(1, 6) + svs(6_int32) + 3.0_c_float * ctx%style%item_inner_spacing(1) + 2.0_c_float * sq()
      y = geo(2, 6) + 2.0_c_float * (ctx%font_size + ctx%style%item_spacing(2)) + 2.0_c_float * sq() + &
          ctx%style%item_spacing(2)
      call e_pos(x + 1.5_c_float * sq(), y + sq())
   case (67)
      call at_sv(6_int32, 0.5_c_float, 0.5_c_float)
   ! P7 (not rotated): its wheel, its triangle
   case (69)
      call at_wheel(7_int32, 45.0_c_float)
   case (71)
      call at_wheel(7_int32, 135.0_c_float)
   case (74)
      call at_wheel(7_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (76)
      call at_wheel(7_int32, 0.0_c_float, 3.0_c_float, 3.0_c_float)
   ! P4: the options popup by a right click, its second form (the wheel) picked and stored, the wheel dragged
   case (80)
      call at_sv(4_int32, 0.5_c_float, 0.5_c_float)
   case (86)
      p = popup_start()
      call e_pos(p(1) + 40.0_c_float, p(2) + ctx%font_size * 8.0_c_float - sq() + 2.0_c_float * ctx%style%item_spacing(2) + &
                 40.0_c_float)
   case (90)
      call at_wheel(4_int32, 60.0_c_float)
   case (92)
      call at_wheel(4_int32, 200.0_c_float)
   ! E1: its swatch opens the picker popup (a wheel now), the wheel and the triangle dragged, a click outside closes it
   case (95)
      call e_pos(geo(1, 8) + 0.5_c_float * sq(), geo(2, 8) + 0.5_c_float * sq())
   case (100)
      call popup_origin(8_int32)
      call at_wheel(8_int32, 90.0_c_float)
   case (102)
      call at_wheel(8_int32, 180.0_c_float)
   case (105)
      call at_wheel(8_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (107)
      call at_wheel(8_int32, 0.0_c_float, 5.0_c_float, 5.0_c_float)
   case (110, 125, 160)
      call e_pos(600.0_c_float, 700.0_c_float) ! the void
   ! E2: its swatch opens the picker popup, its alpha bar dragged, a click outside closes it
   case (115)
      call e_pos(geo(1, 9) + 0.5_c_float * sq(), geo(2, 9) + 0.5_c_float * sq())
   case (120)
      call popup_origin(9_int32)
      call at_alpha(9_int32, 0.3_c_float)
   case (122)
      call at_alpha(9_int32, 0.7_c_float)
   ! P5 (its three input rows; a wheel since the options popup stored it): the wheel, the triangle
   case (130)
      call at_wheel(5_int32, 30.0_c_float)
   case (132)
      call at_wheel(5_int32, 100.0_c_float)
   case (135)
      call at_wheel(5_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (137)
      call at_wheel(5_int32, 0.0_c_float, 4.0_c_float, -4.0_c_float)
   ! E3: its swatch's options popup by a right click, HSV picked, `Copy as..` and an item of its popup
   case (140)
      call e_pos(geo(1, 10) + WIDTHS(10) - 0.5_c_float * sq(), geo(2, 10) + 0.5_c_float * sq())
   case (145)
      p = popup_start()
      call e_pos(p(1) + 0.5_c_float * sq(), p(2) + sq() + ctx%style%item_spacing(2) + 0.5_c_float * sq())
   case (150)
      p = popup_start()
      call e_pos(p(1) + 30.0_c_float, p(2) + 5.0_c_float * (sq() + ctx%style%item_spacing(2)) + &
                 2.0_c_float * ctx%style%item_spacing(2) + 0.5_c_float * sq())
   case (155)
      p = popup_start()
      call e_pos(p(1) + 20.0_c_float, p(2) + 0.5_c_float * ctx%font_size)
   ! P1 again: to black and back (the saved hue), to grey and back (the saved saturation)
   case (170)
      call at_sv(1_int32, 0.5_c_float, 0.5_c_float)
   case (172)
      call at_sv(1_int32, 0.5_c_float, 1.2_c_float)
   case (173)
      call at_sv(1_int32, 0.5_c_float, 0.3_c_float)
   case (176)
      call at_sv(1_int32, 0.6_c_float, 0.5_c_float)
   case (178)
      call at_sv(1_int32, -0.5_c_float, 0.5_c_float)
   case (179)
      call at_sv(1_int32, 0.6_c_float, 0.4_c_float)
   case (182)
      call e_pos(600.0_c_float, 700.0_c_float)
   ! the input rows' drags: P11's HSV row (`Float`), its value; its RGB row (`Float`), green dragged past 0 to black (the
   ! hue wrap cancelled); P5's RGB row (`Uint8`, the markers), green; its HSV row, the hue; E3's HSV row (`Uint8`, the
   ! letters), the saturation; a right click on P5's red (the row's options popup), closed by a click outside
   case (185)
      call at_row(11_int32, 1_int32, 3_int32, 0.0_c_float)
   case (187)
      call at_row(11_int32, 1_int32, 3_int32, 12.0_c_float)
   case (188)
      call at_row(11_int32, 1_int32, 3_int32, 24.0_c_float)
   case (192)
      call at_row(11_int32, 0_int32, 2_int32, 0.0_c_float)
   case (194)
      call at_row(11_int32, 0_int32, 2_int32, -40.0_c_float)
   case (195)
      call at_row(11_int32, 0_int32, 2_int32, -90.0_c_float)
   case (196)
      call at_row(11_int32, 0_int32, 2_int32, -160.0_c_float)
   case (200)
      call at_row(5_int32, 0_int32, 2_int32, 0.0_c_float)
   case (202)
      call at_row(5_int32, 0_int32, 2_int32, 10.0_c_float)
   case (203)
      call at_row(5_int32, 0_int32, 2_int32, 25.0_c_float)
   case (207)
      call at_row(5_int32, 1_int32, 1_int32, 0.0_c_float)
   case (209)
      call at_row(5_int32, 1_int32, 1_int32, -8.0_c_float)
   case (210)
      call at_row(5_int32, 1_int32, 1_int32, -15.0_c_float)
   case (214)
      call at_row(10_int32, 0_int32, 2_int32, 0.0_c_float)
   case (216)
      call at_row(10_int32, 0_int32, 2_int32, -20.0_c_float)
   case (217)
      call at_row(10_int32, 0_int32, 2_int32, -30.0_c_float)
   case (221)
      call at_row(5_int32, 0_int32, 1_int32, 0.0_c_float)
   case (228)
      call e_pos(600.0_c_float, 700.0_c_float)
   ! P5's hexadecimal row (P20): clicked, its text selected and typed over (each character applied), a partial text,
   ! signs, Escape; a double click on P5's red drag types 128; a click outside ends each
   case (236)
      call at_row(5_int32, 2_int32, 1_int32, 0.0_c_float)
   case (240, 260, 280)
      call e_key(int(ImGuiMod_Ctrl, int32), .true.)
   case (241, 261, 281)
      call e_key(int(ImGuiKey_A, int32), .true.)
   case (242, 262, 282)
      call e_key(int(ImGuiKey_A, int32), .false.)
   case (243, 263, 283)
      call e_key(int(ImGuiMod_Ctrl, int32), .false.)
   case (244:252)
      call e_char('#ff8000c0'(f - 243:f - 243))
   case (264:271)
      call e_char('12 34 zz'(f - 263:f - 263))
   case (284:288)
      call e_char('#-1+2'(f - 283:f - 283))
   case (293)
      call e_char('7')
   case (295)
      call e_key(int(ImGuiKey_Escape, int32), .true.)
   case (296)
      call e_key(int(ImGuiKey_Escape, int32), .false.)
   case (298)
      call e_pos(600.0_c_float, 700.0_c_float)
   case (305)
      call at_row(5_int32, 0_int32, 1_int32, 0.0_c_float)
   case (310:312)
      call e_char('128'(f - 309:f - 309))
   case (314)
      call e_key(int(ImGuiKey_Enter, int32), .true.)
   case (315)
      call e_key(int(ImGuiKey_Enter, int32), .false.)
   case (318)
      call e_pos(600.0_c_float, 700.0_c_float)
   endselect
   select case (f)
   case (5, 12, 19, 25, 32, 39, 44, 49, 54, 60, 65, 70, 75, 87, 91, 96, 101, 106, 111, 116, 121, 126, 131, 136, 146, 151, &
         156, 161, 171, 177, 186, 193, 201, 208, 215, 229, 237, 299, 306, 308, 319)
      call e_btn(0_int32, .true.)
   case (9, 16, 22, 29, 36, 41, 46, 51, 57, 62, 66, 72, 77, 88, 93, 97, 103, 108, 112, 117, 123, 127, 133, 138, 147, 152, &
         157, 162, 174, 180, 189, 197, 204, 211, 218, 230, 238, 300, 307, 309, 320)
      call e_btn(0_int32, .false.)
   case (81, 141, 222)
      call e_btn(1_int32, .true.)
   case (82, 142, 223)
      call e_btn(1_int32, .false.)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and widgets of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   call b_window('Edits', 10.0_c_float, 10.0_c_float, 780.0_c_float, 90.0_c_float, vb)
   if (vb) then
      call b_edit(8_int32)
      call ui_same_line(ctx)
      call b_edit(9_int32)
      call ui_same_line(ctx)
      call b_edit(10_int32)
   endif
   call ui_end(ctx)
   call b_window('Pickers', 10.0_c_float, 110.0_c_float, 780.0_c_float, 400.0_c_float, vb)
   if (vb) then
      call b_picker(1_int32)
      call ui_same_line(ctx)
      call b_picker(2_int32)
      call ui_same_line(ctx)
      call b_picker(3_int32)
      call b_picker(4_int32)
      call ui_same_line(ctx)
      call b_picker(6_int32)
      call ui_same_line(ctx)
      call b_picker(7_int32)
   endif
   call ui_end(ctx)
   call b_window('Inputs', 10.0_c_float, 520.0_c_float, 580.0_c_float, 230.0_c_float, vb)
   if (vb) then
      call b_picker(5_int32)
      call ui_same_line(ctx)
      call b_picker(11_int32)
   endif
   call ui_end(ctx)
   call check_any_popup()
   call expect(fl() // 'stored options', ctx%config_color_edit_flags)
   if (f >= 244_int32 .and. f <= 297_int32 .and. ctx%want_text_input .and. hex_changed) nhex_changed = nhex_changed + 1_int32
   if (ctx%config_color_edit_flags /= last_cfg) then
      ncfg_changes = ncfg_changes + 1_int32
      last_cfg = ctx%config_color_edit_flags
   endif
   endsubroutine script

   ! the calls checked

   subroutine b_window(name, x, y, sx, sy, vb)
   !< `Begin` of a window placed and sized once, its result checked.
   character(len=*), intent(in)  :: name   !< Name.
   real(c_float),    intent(in)  :: x, y   !< Position.
   real(c_float),    intent(in)  :: sx, sy !< Size.
   logical,          intent(out) :: vb     !< Result.

   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, name, ImGuiWindowFlags_NoDocking)
   call expect(fl() // name // ' Begin', vb)
   endsubroutine b_window

   subroutine check_any_popup()
   !< `IsPopupOpen("", AnyPopupId | AnyPopupLevel)` checked.
   logical :: pb !< Result.

   pb = ui_is_popup_open(ctx, '', ANY_POPUP)
   call expect(fl() // 'any popup', pb)
   if (pb) nopen_frames = nopen_frames + 1_int32
   endsubroutine check_any_popup

   subroutine b_picker(k)
   !< A colour picker (`ColorPicker4`, `ColorPicker3` for the second, the reference colour for the sixth).
   integer(int32), intent(in)    :: k   !< Widget.
   character(len=:), allocatable :: lab !< Label.
   logical                       :: rb  !< Result.

   lab = trim(LABELS(k))
   call ui_set_next_item_width(ctx, WIDTHS(k))
   select case (k)
   case (2)
      rb = ui_color_picker3(ctx, lab, col_b(1:3, k), FLAGS(k))
   case (6)
      rb = ui_color_picker4(ctx, lab, col_b(:, k), FLAGS(k), ref_b)
   case default
      rb = ui_color_picker4(ctx, lab, col_b(:, k), FLAGS(k))
   endselect
   call widget_done(k, lab, rb)
   geo(:, k) = ctx%last_item_rect(1:2)
   endsubroutine b_picker

   subroutine b_edit(k)
   !< A colour edit (`ColorEdit3` for the first, `ColorEdit4`).
   integer(int32), intent(in)    :: k   !< Widget.
   character(len=:), allocatable :: lab !< Label.
   logical                       :: rb  !< Result.

   lab = trim(LABELS(k))
   if (WIDTHS(k) > 0.0_c_float) call ui_set_next_item_width(ctx, WIDTHS(k))
   if (k == 8_int32) then
      rb = ui_color_edit3(ctx, lab, col_b(1:3, k), FLAGS(k))
   else
      rb = ui_color_edit4(ctx, lab, col_b(:, k), FLAGS(k))
   endif
   call widget_done(k, lab, rb)
   if (ctx%n_open_popups == 0_int32 .or. k == 10_int32) geo(:, k) = ctx%last_item_rect(1:2)
   endsubroutine b_edit

   subroutine widget_done(k, lab, rb)
   !< A colour widget's result, colour (within 1e-6) and last item checked.
   integer(int32),   intent(in) :: k   !< Widget.
   character(len=*), intent(in) :: lab !< Label.
   logical,          intent(in) :: rb  !< Result.

   call pressed(lab, rb)
   if (rb) nchanged(k) = nchanged(k) + 1_int32
   if (k == 5_int32) hex_changed = rb
   if (k == 11_int32 .and. frame_now >= 192_int32 .and. all(col_b(1:3, k) == 0.0_c_float)) p11_black = .true.
   ! within 1e-6 on every compiler: a colour the pickers compute through the math library may differ from the
   ! recording's by a few ulps: Intel's with ifx, whose last bit differs from glibc's for some arguments, and glibc's
   ! own from one version to another (CI's runners: f131 `In##p5: colour`, 4.97448772E-01 against 4.97448832E-01)
   call expect(fl() // lab // ': colour', col_b(:, k), 1.0e-6_c_float)
   call status(lab)
   endsubroutine widget_done

   subroutine status(label)
   !< The last item's queries and rect checked; the rect recorded for the script; the style's alpha checked.
   character(len=*), intent(in) :: label  !< The item.
   logical                      :: qb(NQ) !< Answers.
   integer(int32)               :: k      !< Query.

   qb(1) = ui_is_item_hovered(ctx)
   qb(2) = ui_is_item_active(ctx)
   qb(3) = ui_is_item_activated(ctx)
   qb(4) = ui_is_item_deactivated(ctx)
   qb(5) = ui_is_item_deactivated_after_edit(ctx)
   qb(6) = ui_is_item_edited(ctx)
   qb(7) = ui_is_item_toggled_open(ctx)
   qb(8) = ui_is_item_clicked(ctx, 0_int32)
   qb(9) = ui_is_item_visible(ctx)
   qb(10) = ui_is_item_focused(ctx)
   nitems = nitems + 1_int64
   do k = 1_int32, NQ
      if (qb(k)) qtrue(k) = qtrue(k) + 1_int32
   enddo
   call expect(fl() // label // ': item', qb, ctx%last_item_rect)
   call record(label, ctx%last_item_rect)
   call expect(fl() // label // ': style alpha', ctx%style%alpha)
   endsubroutine status

   subroutine pressed(label, pb)
   !< A widget's result checked; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pb    !< Result.

   call expect(fl() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   endsubroutine pressed

   subroutine record(label, r)
   !< Keep an item's rect by label.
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

   ! helpers

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_color: FAIL ', msg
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
endmodule figure_test_ui_color_state

program figure_test_ui_color
!< figure_test_ui_color, the Fortran core's colour pickers and colour edits, checked against the values recorded from B
!< where it equalled Dear ImGui's: results, colours, stored options, item queries, draw data, the last picture.
!<
!< szaghi/figure#15 P19, P27 (K12): see figure_test_ui_color_state.
use figure_test_ui_color_state, only : run

implicit none

call run()
endprogram figure_test_ui_color
