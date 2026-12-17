!< figure_ui_widgets_color, the core's colour widgets: the colour picker, the colour edit's row, swatch and popup.
module figure_ui_widgets_color
!< figure_ui_widgets_color, the core's colour widgets: the colour picker, the colour edit's row, swatch and popup.
!<
!< szaghi/figure#15 P19, Implementation B of the core, over figure_ui_layout, figure_ui_render, figure_ui_popup and
!< figure_ui_widgets_basic: Dear ImGui 1.93's imgui_widgets.cpp section ColorEdit, ColorPicker, laid out (`ItemSize`,
!< `ItemAdd`), driven (`InvisibleButton`, `ButtonBehavior`) and drawn as Dear ImGui does, its arithmetic in
!< `real(c_float)` in the same order (C's `cosf`, `sinf`, `atan2f`, `fmodf` for `ImCos`, `ImSin`, `ImAtan2`, `ImFmod`):
!<
!< - `ui_color_picker4` (`ColorPicker4(label, col, flags, ref_col)`), `ui_color_picker3` (`ColorPicker3`), drawn in
!<   place: the saturation-value square with the hue bar (`ImGuiColorEditFlags_PickerHueBar`), or the hue wheel around
!<   the saturation-value triangle (`PickerHueWheel`, rotated with the hue unless `PickerNoRotate`), dragged by the
!<   left button (the wheel's or the triangle's drag chosen where the click was, the triangle's position clamped to
!<   its closest point), the alpha bar (`AlphaBar`, unless `NoAlpha`) over a checkerboard, the arrows and the cursors;
!<   the side preview (unless `NoSidePreview`: the label or `Current`, the colour's swatch, and with a reference colour
!<   `Original` and its swatch, a click on which restores it), the label beside (`NoLabel` hides it); the colour in
!<   RGB (`InputRGB`, the hue and saturation kept across grey and black as `ColorEditRestoreH/HS` do) or in HSV
!<   (`InputHSV`); the right click's options popup (`ColorPickerOptionsPopup`, unless `NoOptions`: the two forms
!<   previewed, the one clicked kept in `io.ConfigColorEditFlags`, `ctx%config_color_edit_flags`, or the `Alpha Bar`
!<   check box); the result true when the colour's bytes changed (`MarkItemEdited`);
!< - `ui_color_edit4` (`ColorEdit4(label, col, flags)`), `ui_color_edit3` (`ColorEdit3`): the input row (the display
!<   of the flags or of `ctx%config_color_edit_flags`: with `DisplayRGB` or `DisplayHSV` a drag per component,
!<   figure_ui_widgets_value's `ui_drag_scalar_marked` (`DragInt` 0 to 255 at speed 1 with `Uint8`, `DragFloat` 0 to
!<   1 at speed 1/255 with `Float`, unbounded with `HDR`), the item width split as Dear ImGui's, the formats `%3d` or
!<   `%0.3f` with the component's letter (`R:`, `H:`, ...) when the drags are wide enough, the R/G/B/A colour markers
!<   (`ColorMarkers`) on the RGB drags unless `NoColorMarkers`; the edit converted back as Dear ImGui's, through the
!<   integers unless `Float`, to HSV or RGB as the input and the display differ, the hue and saturation saved), the
!<   swatch (`ColorButton`; `NoSmallPreview` hides it), a click on which opens the popup `picker` below it (unless
!<   `NoPicker`) with the label and a picker of 12 frame heights (`##picker`, the colour at the opening its reference),
!<   the label beside (`NoLabel` hides it); the right click's options popup (`ColorEditOptionsPopup`, unless `NoOptions`
!<   or `NoInputs`: the display (`RGB`, `HSV`, `Hex`) and data type (`0..255`, `0.00..1.00`) kept in
!<   `ctx%config_color_edit_flags`, the `Copy as..` popup of the colour's texts), on the swatch and on each drag;
!< - `ui_color_convert_rgb_to_hsv` (`ColorConvertRGBtoHSV`; the inverse is figure_ui_widgets_basic's
!<   `ui_color_convert_hsv_to_rgb`).
!<
!< A picker without `NoInputs` puts below it its rows as Dear ImGui's: `ColorEdit4` of the colour (`##rgb`, `##hsv`,
!< `##hex`, as `DisplayRGB`, `DisplayHSV`, `DisplayHex` choose, all three without a display flag) with `NoPicker`,
!< `NoSmallPreview` and the picker's data type, input, alpha and options flags; after an RGB drag's edit the hue wrap
!< is cancelled (`value_changed_fix_hue_wrap`: an edit to black or grey that would turn a positive hue to 0 keeps the
!< hue, halving the value or the saturation instead).
!<
!< The hexadecimal row (P20): `DisplayHex` shows the colour as `#RRGGBB` (`#RRGGBBAA` with an alpha; the components
!< clamped to 0..255, `%02X`) in an `InputText` (`##Text`, figure_ui_widgets_text) with `CharsUppercase`, the item
!< width of the row; an edit (applied live, the field's default) reads the text back as Dear ImGui's `sscanf` with
!< `%02X%02X%02X(%02X)` (`scan_hex_row`: after `#` and blanks, each component two hexadecimal characters at most
!< after blanks, a sign and a `0X` prefix within them as `strtoul` reads; the components not read are 0, the alpha
!< 255), and the right click opens the options popup. FIGURE shows it in every picker with inputs (`ig_color_picker`
!< with `inputs`, a colour edit's popup picker: `DisplayMask_`, all three rows) and in a colour edit whose stored
!< display is `Hex` (its options popup).
!<
!< The swatches' tooltip (`ColorTooltip`) and their drag and drop source are figure_ui_widgets_basic's (`ColorButton`,
!< P22); a colour edit is a drop target of colours (`_COL3F`, `_COL4F`; unless `NoDragDrop` or read-only).
!<
!< The drags' text input (Ctrl+click or a double click on a drag) is figure_ui_widgets_value's (P20).
!<
!< Not modelled: the clipboard (the `Copy as..` items are drawn and close the popups, nothing is copied), keyboard and
!< gamepad navigation (P23), `HDR` beyond passing it on.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_cimgui_enums, only : ImGuiColorEditFlags_NoAlpha, ImGuiColorEditFlags_NoPicker, ImGuiColorEditFlags_NoOptions, &
                                ImGuiColorEditFlags_NoSmallPreview, ImGuiColorEditFlags_NoInputs,                       &
                                ImGuiColorEditFlags_NoTooltip, ImGuiColorEditFlags_NoLabel,                             &
                                ImGuiColorEditFlags_NoSidePreview, ImGuiColorEditFlags_AlphaPreviewHalf,                &
                                ImGuiColorEditFlags_NoColorMarkers,                                                     &
                                ImGuiColorEditFlags_AlphaBar, ImGuiColorEditFlags_HDR, ImGuiColorEditFlags_DisplayRGB,  &
                                ImGuiColorEditFlags_DisplayHSV, ImGuiColorEditFlags_DisplayHex,                         &
                                ImGuiColorEditFlags_Uint8, ImGuiColorEditFlags_Float, ImGuiColorEditFlags_PickerHueBar, &
                                ImGuiColorEditFlags_PickerHueWheel, ImGuiColorEditFlags_PickerNoRotate,                 &
                                ImGuiColorEditFlags_InputRGB, ImGuiColorEditFlags_InputHSV,                             &
                                ImGuiColorEditFlags_DefaultOptions_, ImGuiColorEditFlags_AlphaMask_,                    &
                                ImGuiColorEditFlags_DisplayMask_, ImGuiColorEditFlags_DataTypeMask_,                    &
                                ImGuiColorEditFlags_PickerMask_, ImGuiColorEditFlags_InputMask_,                        &
                                ImGuiItemFlags_NoNav, ImGuiItemFlags_NoNavDefaultFocus, ImGuiItemFlags_MixedValue,      &
                                ImGuiItemFlags_Disabled, ImGuiPopupFlags_MouseButtonRight, ImGuiDir_Left,              &
                                ImGuiColorEditFlags_NoDragDrop, ImGuiInputTextFlags_CharsUppercase
use figure_cimgui_core_enums, only : ImGuiItemFlags_ReadOnly, ImGuiItemFlags_NoMarkEdited
use figure_plot_format, only : plot_format, fmt_parse, fmt_real
use figure_drawlist, only : dl_reserve
use figure_ui_context
use figure_ui_drawlist, only : ui_draw_list, ui_dl_add_rect_filled_multicolor, ui_dl_add_triangle, &
                               ui_dl_add_triangle_filled, ui_dl_add_circle, ui_dl_add_circle_filled, &
                               ui_dl_calc_circle_auto_segment_count, ui_dl_path_arc_to, ui_dl_path_stroke, ui_dl_prim_done
use figure_ui_idstack, only : ids_top
use figure_ui_layout, only : ui_begin_group, ui_end_group, ui_calc_item_width, ui_get_frame_height, ui_same_line, &
                             ui_spacing, ui_set_cursor_screen_pos, ui_get_cursor_screen_pos, ui_push_item_width, &
                             ui_pop_item_width, ui_set_next_item_width, ui_invisible_button, ui_text_item
use figure_ui_popup, only : ui_open_popup, ui_begin_popup, ui_end_popup, ui_open_popup_on_item_click
use figure_ui_render, only : ui_color_convert_u32, ui_render_frame_border, ui_render_color_rect_with_alpha_checkerboard
use figure_ui_widgets, only : ui_separator, ui_button
use figure_ui_widgets_basic, only : ui_color_button, ui_color_convert_hsv_to_rgb, ui_selectable, ui_checkbox_flags, &
                                    ui_radio_button
use figure_ui_widgets_value, only : ui_drag_scalar_marked, UI_SLIDER_FLAGS_COLOR_MARKERS, UI_DEFAULT_RGBA_COLOR_MARKERS
use figure_ui_window, only : ui_set_next_window_pos
use figure_ui_dragdrop, only : ui_begin_drag_drop_target, ui_accept_drag_drop_payload, ui_end_drag_drop_target
use figure_ui_widgets_text, only : ui_input_text

implicit none
private
public :: ui_color_picker4, ui_color_picker3, ui_color_edit4, ui_color_edit3, ui_color_convert_rgb_to_hsv

real(c_float),  parameter :: IM_PI = 3.14159265358979323846_c_float !< `IM_PI`.
integer(int32), parameter :: A_MASK = -16777216_int32 !< `IM_COL32_A_MASK` (0xFF000000).
integer(int32), parameter :: RGB_MASK = 16777215_int32 !< `~IM_COL32_A_MASK`.


interface
   pure function c_cosf(x) result(r) bind(C, name='cosf')
   !< C's `cosf` (`ImCos`).
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle [radians].
   real(c_float)        :: r !< Cosine.
   endfunction c_cosf

   pure function c_sinf(x) result(r) bind(C, name='sinf')
   !< C's `sinf` (`ImSin`).
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle [radians].
   real(c_float)        :: r !< Sine.
   endfunction c_sinf

   pure function c_atan2f(y, x) result(r) bind(C, name='atan2f')
   !< C's `atan2f` (`ImAtan2`).
   import :: c_float
   implicit none
   real(c_float), value :: y !< Ordinate.
   real(c_float), value :: x !< Abscissa.
   real(c_float)        :: r !< Angle [radians].
   endfunction c_atan2f
endinterface

contains
   ! colour conversions

   pure subroutine ui_color_convert_rgb_to_hsv(r_in, g_in, b_in, h, s, v)
   !< `ColorConvertRGBtoHSV(r, g, b, h, s, v)`: red, green and blue in [0, 1] to hue, saturation and value (Foley & van
   !< Dam, as Dear ImGui's optimised form).
   real(c_float), intent(in)  :: r_in    !< Red.
   real(c_float), intent(in)  :: g_in    !< Green.
   real(c_float), intent(in)  :: b_in    !< Blue.
   real(c_float), intent(out) :: h, s, v !< Hue, saturation, value.
   real(c_float)              :: r, g, b !< Components, swapped.
   real(c_float)              :: k       !< Hue offset.
   real(c_float)              :: t       !< Swap.
   real(c_float)              :: chroma  !< Chroma.

   r = r_in
   g = g_in
   b = b_in
   k = 0.0_c_float
   if (g < b) then
      t = g ; g = b ; b = t
      k = -1.0_c_float
   endif
   if (r < g) then
      t = r ; r = g ; g = t
      k = -2.0_c_float / 6.0_c_float - k
   endif
   if (g < b) then
      chroma = r - g
   else
      chroma = r - b
   endif
   h = abs(k + (g - b) / (6.0_c_float * chroma + 1.0e-20_c_float))
   s = chroma / (r + 1.0e-20_c_float)
   v = r
   endsubroutine ui_color_convert_rgb_to_hsv

   pure function col32(r, g, b, a) result(col)
   !< `IM_COL32(r, g, b, a)`: the bits of the packed colour in an `int32`.
   integer(int32), intent(in) :: r, g, b, a !< Components, 0 to 255.
   integer(c_int32_t)         :: col        !< Packed colour.

   col = ior(ior(ior(r, ishft(g, 8)), ishft(b, 16)), ishft(a, 24))
   endfunction col32

   pure function f32_to_int8_sat(v) result(i)
   !< `IM_F32_TO_INT8_SAT`: saturated, times 255 plus a half, truncated.
   real(c_float), intent(in) :: v !< Value.
   integer(int32)            :: i !< 0 to 255.

   i = int(im_saturate(v) * 255.0_c_float + 0.5_c_float, int32)
   endfunction f32_to_int8_sat

   pure function f32_to_int8_unbound(v) result(i)
   !< `IM_F32_TO_INT8_UNBOUND`: times 255, rounded half away from zero, not saturated. Where C's `(int)` is out of range
   !< (a NaN, an infinity, |v * 255 +- 0.5| >= 2**31) the result is x86's integer indefinite, INT_MIN, as Dear ImGui's
   !< conversion instruction gives it, without converting (an out-of-range conversion signals invalid) and without
   !< v * 255 overflowing: no exception raised.
   real(c_float), intent(in)  :: v !< Value.
   integer(int32)             :: i !< Integer.
   real(c_float),  parameter  :: BIG = 16777216.0_c_float   !< 2**24: from it on, |v * 255| > 2**31 (and no overflow).
   real(c_float),  parameter  :: I31 = 2147483648.0_c_float !< 2**31.
   real(c_float)              :: r !< v * 255 +- 0.5.

   i = -huge(i) - 1_int32
   if (v /= v) return ! a NaN (quiet test: an ordered comparison signals invalid on it)
   if (.not. (abs(v) < BIG)) return
   if (v >= 0.0_c_float) then
      r = v * 255.0_c_float + 0.5_c_float
   else
      r = v * 255.0_c_float - 0.5_c_float
   endif
   if (abs(r) < I31) i = int(r, int32)
   endfunction f32_to_int8_unbound

   pure function same_bytes(a, b, n) result(same)
   !< `memcmp(a, b, n * sizeof(float)) == 0`: the first n floats equal bit for bit.
   real(c_float),  intent(in) :: a(4) !< First.
   real(c_float),  intent(in) :: b(4) !< Second.
   integer(int32), intent(in) :: n    !< Floats compared.
   logical                    :: same !< Equal bytes.
   integer(int32)             :: k    !< Counter.

   same = .true.
   do k = 1_int32, n
      if (transfer(a(k), 0_int32) /= transfer(b(k), 0_int32)) then
         same = .false.
         return
      endif
   enddo
   endfunction same_bytes

   ! the hue and saturation kept across lossy conversions

   subroutine restore_h(ctx, col, h)
   !< `ColorEditRestoreH`: the hue saved for this widget's colour, when the colour is the one saved.
   type(ui_context), intent(in)    :: ctx    !< Context.
   real(c_float),    intent(in)    :: col(4) !< Colour.
   real(c_float),    intent(inout) :: h      !< Hue.

   if (ctx%color_edit_saved_id /= ctx%color_edit_current_id .or. &
       ctx%color_edit_saved_color /= ui_color_convert_u32([col(1), col(2), col(3), 0.0_c_float])) return
   h = ctx%color_edit_saved_hue
   endsubroutine restore_h

   subroutine restore_hs(ctx, col, h, s, v)
   !< `ColorEditRestoreHS`: the hue (grey, or a hue of 0 wrapped from 1) and the saturation (black) saved for this
   !< widget's colour, when the colour is the one saved.
   type(ui_context), intent(in)    :: ctx    !< Context.
   real(c_float),    intent(in)    :: col(4) !< Colour.
   real(c_float),    intent(inout) :: h      !< Hue.
   real(c_float),    intent(inout) :: s      !< Saturation.
   real(c_float),    intent(in)    :: v      !< Value.

   if (ctx%color_edit_saved_id /= ctx%color_edit_current_id .or. &
       ctx%color_edit_saved_color /= ui_color_convert_u32([col(1), col(2), col(3), 0.0_c_float])) return
   if (s == 0.0_c_float .or. (h == 0.0_c_float .and. ctx%color_edit_saved_hue == 1.0_c_float)) h = ctx%color_edit_saved_hue
   if (v == 0.0_c_float) s = ctx%color_edit_saved_sat
   endsubroutine restore_hs

   ! the picker

   recursive function ui_color_picker3(ctx, label, col, flags) result(value_changed)
   !< `ColorPicker3(label, col, flags)`: `ui_color_picker4` of the colour with `NoAlpha`.
   type(ui_context), intent(inout)        :: ctx           !< Context.
   character(len=*), intent(in)           :: label         !< Label (shown up to `##`, hashed whole).
   real(c_float),    intent(inout)        :: col(3)        !< Colour, r, g, b (h, s, v with `InputHSV`).
   integer(int32),   intent(in), optional :: flags         !< `ImGuiColorEditFlags` (default 0).
   logical                                :: value_changed !< Changed this frame.
   real(c_float)                          :: c4(4)         !< The colour with an alpha.
   integer(int32)                         :: f             !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   c4 = [col(1), col(2), col(3), 1.0_c_float]
   value_changed = ui_color_picker4(ctx, label, c4, ior(f, ImGuiColorEditFlags_NoAlpha))
   if (.not. value_changed) return
   col = c4(1:3)
   endfunction ui_color_picker3

   recursive function ui_color_picker4(ctx, label, col, flags, ref_col) result(value_changed)
   !< `ColorPicker4(label, col, flags, ref_col)`: the picker drawn in place (the module's description). Only the first
   !< three components are read and written with `NoAlpha`.
   type(ui_context),   intent(inout)           :: ctx           !< Context.
   character(len=*),   intent(in)              :: label         !< Label (shown up to `##`, hashed whole).
   real(c_float),      intent(inout)           :: col(4)        !< Colour, r, g, b, a (h, s, v, a with `InputHSV`).
   integer(int32),     intent(in),    optional :: flags         !< `ImGuiColorEditFlags` (default 0).
   real(c_float),      intent(in),    optional :: ref_col(4)    !< Reference colour (`Original`; default none).
   logical                                     :: value_changed !< The colour changed this frame.
   integer(int32)            :: f              !< Flags.
   integer(int32)            :: w              !< Window.
   integer(int32)            :: lw             !< Window drawn into.
   integer(int32)            :: components     !< Components.
   integer(int32)            :: n              !< Counter.
   integer(int32)            :: segs           !< Circle segments.
   integer(int32)            :: seg_per_arc    !< Wheel arc segments.
   integer(int32)            :: vs, ve         !< Vertices before and after a wheel arc.
   integer(int32)            :: alpha8         !< The style's alpha, 0 to 255.
   integer(int32)            :: sub            !< Flags passed on.
   integer(int32)            :: le             !< Label's shown length.
   integer(c_int32_t)        :: col_black, col_white, col_midgrey !< Colours.
   integer(c_int32_t)        :: col_hues(0:6)  !< The hues' colours.
   integer(c_int32_t)        :: hue_color32    !< The hue's colour.
   integer(c_int32_t)        :: user_col32     !< The colour without its alpha (the style's).
   real(c_float)             :: width          !< Item width.
   real(c_float)             :: backup_alpha   !< The style's alpha kept.
   real(c_float)             :: picker_pos(2)  !< Picker's position.
   real(c_float)             :: square_sz      !< Frame height.
   real(c_float)             :: bars_width     !< Bars' width.
   real(c_float)             :: sv_picker_size !< Saturation-value square's side.
   real(c_float)             :: bar0_pos_x     !< Hue bar's abscissa.
   real(c_float)             :: bar1_pos_x     !< Alpha bar's abscissa.
   real(c_float)             :: bars_tri_half  !< Arrows' half size.
   real(c_float)             :: backup_col(4)  !< The colour on entry.
   real(c_float)             :: wheel_thickness, wheel_r_outer, wheel_r_inner !< Wheel.
   real(c_float)             :: wheel_center(2) !< Wheel's centre.
   real(c_float)             :: triangle_r     !< Triangle's radius.
   real(c_float)             :: tpa(2), tpb(2), tpc(2) !< Triangle's hue, black and white points.
   real(c_float)             :: hh, ss, vv     !< Hue, saturation, value.
   real(c_float)             :: rr, gg, bb     !< Red, green, blue.
   real(c_float)             :: ioff(2), coff(2), cur(2) !< Initial and current offsets, the current one unrotated.
   real(c_float)             :: d2             !< Squared distance.
   real(c_float)             :: cos_h, sin_h   !< Hue angle's cosine and sine.
   real(c_float)             :: bu, bv, bw     !< Barycentric coordinates.
   real(c_float)             :: cv(4)          !< A colour as floats.
   real(c_float)             :: a0, a1, aeps   !< Arc's angles, half a pixel's angle.
   real(c_float)             :: gp0(2), gp1(2) !< Gradient's ends.
   real(c_float)             :: cpos(2)        !< Cursor's centre.
   real(c_float)             :: rad            !< Cursor's radius.
   real(c_float)             :: tra(2), trb(2), trc(2) !< Triangle's corners.
   real(c_float)             :: sv_cursor(2)   !< Saturation-value cursor.
   real(c_float)             :: line_y         !< Arrows' ordinate.
   real(c_float)             :: alpha          !< Alpha, saturated.
   real(c_float)             :: rows_w         !< The rows' width.
   real(c_float)             :: p1(2), p2(2)   !< Lerp points.
   logical                   :: is_readonly, is_disabled, alpha_bar, rotate !< States.
   logical                   :: set_id         !< This widget set the colour widgets' ID.
   logical                   :: changed_h, changed_sv, r !< Hue or saturation-value changed, a result.
   logical                   :: fix_hue_wrap   !< An RGB row's drag edited the colour (its hue wrap cancelled).
   real(c_float)             :: new_h, new_s, new_v !< The edited colour's hue, saturation, value.

   value_changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   width = ui_calc_item_width(ctx)
   is_readonly = iand(ior(ctx%next_item_flags_set, ctx%current_item_flags), ImGuiItemFlags_ReadOnly) /= 0_int32
   ctx%next_item_has = 0_int32
   ctx%next_item_flags_set = 0_int32
   backup_alpha = ctx%style%alpha
   is_disabled = iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32 .and. ctx%disabled_stack_size > 0_int32
   if (is_disabled) ctx%style%alpha = ctx%disabled_alpha_backup
   call ui_push_id(ctx, label)
   set_id = ctx%color_edit_current_id == 0_int32
   if (set_id) ctx%color_edit_current_id = ids_top(ctx%windows(w)%ids)
   call ui_begin_group(ctx)
   if (iand(f, ImGuiColorEditFlags_NoSidePreview) == 0_int32) f = ior(f, ImGuiColorEditFlags_NoSmallPreview)
   if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) call picker_options_popup(ctx, col, f)
   if (iand(f, ImGuiColorEditFlags_PickerMask_) == 0_int32) then
      if (iand(ctx%config_color_edit_flags, ImGuiColorEditFlags_PickerMask_) /= 0_int32) then
         f = ior(f, iand(ctx%config_color_edit_flags, ImGuiColorEditFlags_PickerMask_))
      else
         f = ior(f, iand(ImGuiColorEditFlags_DefaultOptions_, ImGuiColorEditFlags_PickerMask_))
      endif
   endif
   if (iand(f, ImGuiColorEditFlags_InputMask_) == 0_int32) then
      if (iand(ctx%config_color_edit_flags, ImGuiColorEditFlags_InputMask_) /= 0_int32) then
         f = ior(f, iand(ctx%config_color_edit_flags, ImGuiColorEditFlags_InputMask_))
      else
         f = ior(f, iand(ImGuiColorEditFlags_DefaultOptions_, ImGuiColorEditFlags_InputMask_))
      endif
   endif
   if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) &
      f = ior(f, iand(ctx%config_color_edit_flags, ImGuiColorEditFlags_AlphaBar))

   ! setup
   components = 4_int32
   if (iand(f, ImGuiColorEditFlags_NoAlpha) /= 0_int32) components = 3_int32
   alpha_bar = iand(f, ImGuiColorEditFlags_AlphaBar) /= 0_int32 .and. iand(f, ImGuiColorEditFlags_NoAlpha) == 0_int32
   picker_pos = ctx%windows(w)%cursor_pos
   square_sz = ui_get_frame_height(ctx)
   bars_width = square_sz
   sv_picker_size = im_max(bars_width * 1.0_c_float, width - real(merge(2_int32, 1_int32, alpha_bar), c_float) * &
                                                    (bars_width + ctx%style%item_inner_spacing(1)))
   bar0_pos_x = picker_pos(1) + sv_picker_size + ctx%style%item_inner_spacing(1)
   bar1_pos_x = bar0_pos_x + bars_width + ctx%style%item_inner_spacing(1)
   bars_tri_half = im_trunc(bars_width * 0.20_c_float)
   backup_col = col
   wheel_thickness = sv_picker_size * 0.08_c_float
   wheel_r_outer = sv_picker_size * 0.50_c_float
   wheel_r_inner = wheel_r_outer - wheel_thickness
   wheel_center(1) = picker_pos(1) + (sv_picker_size + bars_width) * 0.5_c_float
   wheel_center(2) = picker_pos(2) + sv_picker_size * 0.5_c_float
   rotate = iand(f, ImGuiColorEditFlags_PickerNoRotate) == 0_int32
   triangle_r = wheel_r_inner - real(int(sv_picker_size * 0.027_c_float, int32), c_float)
   if (rotate) then
      tpa = [triangle_r, 0.0_c_float]
      tpb = [triangle_r * (-0.5_c_float), triangle_r * (-0.866_c_float)]
      tpc = [triangle_r * (-0.5_c_float), triangle_r * 0.866_c_float]
   else
      tpa = [triangle_r * 0.866_c_float, triangle_r * 0.5_c_float]
      tpb = [0.0_c_float, -triangle_r]
      tpc = [triangle_r * (-0.866_c_float), triangle_r * 0.5_c_float]
   endif
   hh = col(1) ; ss = col(2) ; vv = col(3)
   rr = col(1) ; gg = col(2) ; bb = col(3)
   if (iand(f, ImGuiColorEditFlags_InputRGB) /= 0_int32) then
      call ui_color_convert_rgb_to_hsv(rr, gg, bb, hh, ss, vv)
      call restore_hs(ctx, col, hh, ss, vv)
   elseif (iand(f, ImGuiColorEditFlags_InputHSV) /= 0_int32) then
      call ui_color_convert_hsv_to_rgb(hh, ss, vv, rr, gg, bb)
   endif
   changed_h = .false.
   changed_sv = .false.

   ! the interactions
   call ui_push_item_flag(ctx, ImGuiItemFlags_NoNav, .true.)
   if (iand(f, ImGuiColorEditFlags_PickerHueWheel) /= 0_int32) then
      r = ui_invisible_button(ctx, 'hsv', sv_picker_size + ctx%style%item_inner_spacing(1) + bars_width, sv_picker_size)
      if (ui_is_item_active(ctx) .and. .not. is_readonly) then
         ioff(1) = ctx%io%mouse_clicked_pos(1, 0) - wheel_center(1)
         ioff(2) = ctx%io%mouse_clicked_pos(2, 0) - wheel_center(2)
         coff(1) = ctx%io%mouse_pos(1) - wheel_center(1)
         coff(2) = ctx%io%mouse_pos(2) - wheel_center(2)
         d2 = ioff(1) * ioff(1) + ioff(2) * ioff(2)
         if (d2 >= (wheel_r_inner - 1.0_c_float) * (wheel_r_inner - 1.0_c_float) .and. &
             d2 <= (wheel_r_outer + 1.0_c_float) * (wheel_r_outer + 1.0_c_float)) then
            hh = c_atan2f(coff(2), coff(1)) / IM_PI * 0.5_c_float
            if (hh < 0.0_c_float) hh = hh + 1.0_c_float
            value_changed = .true.
            changed_h = .true.
         endif
         if (rotate) then
            cos_h = c_cosf(-hh * 2.0_c_float * IM_PI)
            sin_h = c_sinf(-hh * 2.0_c_float * IM_PI)
         else
            cos_h = 1.0_c_float
            sin_h = 0.0_c_float
         endif
         call im_rotate(ioff, cos_h, sin_h, p1)
         if (triangle_contains_point(tpa, tpb, tpc, p1)) then
            call im_rotate(coff, cos_h, sin_h, cur)
            if (.not. triangle_contains_point(tpa, tpb, tpc, cur)) then
               p2 = cur
               call triangle_closest_point(tpa, tpb, tpc, p2, cur)
            endif
            call triangle_barycentric_coords(tpa, tpb, tpc, cur, bu, bv, bw)
            vv = im_clamp(1.0_c_float - bv, 0.0001_c_float, 1.0_c_float)
            ss = im_clamp(bu / vv, 0.0001_c_float, 1.0_c_float)
            value_changed = .true.
            changed_sv = .true.
         endif
      endif
      if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) &
         r = ui_open_popup_on_item_click(ctx, 'context', ImGuiPopupFlags_MouseButtonRight)
   elseif (iand(f, ImGuiColorEditFlags_PickerHueBar) /= 0_int32) then
      r = ui_invisible_button(ctx, 'sv', sv_picker_size, sv_picker_size)
      if (ui_is_item_active(ctx) .and. .not. is_readonly) then
         ss = im_saturate((ctx%io%mouse_pos(1) - picker_pos(1)) / (sv_picker_size - 1.0_c_float))
         vv = 1.0_c_float - im_saturate((ctx%io%mouse_pos(2) - picker_pos(2)) / (sv_picker_size - 1.0_c_float))
         call restore_h(ctx, col, hh)
         value_changed = .true.
         changed_sv = .true.
      endif
      if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) &
         r = ui_open_popup_on_item_click(ctx, 'context', ImGuiPopupFlags_MouseButtonRight)
      call ui_set_cursor_screen_pos(ctx, bar0_pos_x, picker_pos(2))
      r = ui_invisible_button(ctx, 'hue', bars_width, sv_picker_size)
      if (ui_is_item_active(ctx) .and. .not. is_readonly) then
         hh = im_saturate((ctx%io%mouse_pos(2) - picker_pos(2)) / (sv_picker_size - 1.0_c_float))
         value_changed = .true.
         changed_h = .true.
      endif
   endif
   if (alpha_bar) then
      call ui_set_cursor_screen_pos(ctx, bar1_pos_x, picker_pos(2))
      r = ui_invisible_button(ctx, 'alpha', bars_width, sv_picker_size)
      if (ui_is_item_active(ctx)) then
         col(4) = 1.0_c_float - im_saturate((ctx%io%mouse_pos(2) - picker_pos(2)) / (sv_picker_size - 1.0_c_float))
         value_changed = .true.
      endif
   endif
   call ui_pop_item_flag(ctx)

   ! the side preview and the label
   if (iand(f, ImGuiColorEditFlags_NoSidePreview) == 0_int32) then
      call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
      call ui_begin_group(ctx)
   endif
   if (iand(f, ImGuiColorEditFlags_NoLabel) == 0_int32) then
      le = ui_find_rendered_text_end(label)
      if (le > 0_int32) then
         if (iand(f, ImGuiColorEditFlags_NoSidePreview) /= 0_int32) &
            call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
         call ui_text_item(ctx, label(1:le))
      endif
   endif
   if (iand(f, ImGuiColorEditFlags_NoSidePreview) == 0_int32) then
      call ui_push_item_flag(ctx, ImGuiItemFlags_NoNavDefaultFocus, .true.)
      call ui_push_item_flag(ctx, ImGuiItemFlags_MixedValue, .false.)
      cv = col
      if (iand(f, ImGuiColorEditFlags_NoAlpha) /= 0_int32) cv(4) = 1.0_c_float
      if (iand(f, ImGuiColorEditFlags_NoLabel) /= 0_int32) call ui_text_item(ctx, 'Current')
      sub = ior(ior(ior(ImGuiColorEditFlags_InputMask_, ImGuiColorEditFlags_HDR), ImGuiColorEditFlags_AlphaMask_), &
                ImGuiColorEditFlags_NoTooltip)
      r = ui_color_button(ctx, '##current', cv, iand(f, sub), square_sz * 3.0_c_float, square_sz * 2.0_c_float)
      if (present(ref_col)) then
         call ui_text_item(ctx, 'Original')
         cv = ref_col
         if (iand(f, ImGuiColorEditFlags_NoAlpha) /= 0_int32) cv(4) = 1.0_c_float
         if (ui_color_button(ctx, '##original', cv, iand(f, sub), square_sz * 3.0_c_float, square_sz * 2.0_c_float)) then
            col(1:components) = ref_col(1:components)
            value_changed = .true.
         endif
      endif
      call ui_pop_item_flag(ctx)
      call ui_pop_item_flag(ctx)
      call ui_end_group(ctx)
   endif

   ! the colour back to RGB
   if (changed_h .or. changed_sv) then
      if (iand(f, ImGuiColorEditFlags_InputRGB) /= 0_int32) then
         call ui_color_convert_hsv_to_rgb(hh, ss, vv, col(1), col(2), col(3))
         ctx%color_edit_saved_hue = hh
         ctx%color_edit_saved_sat = ss
         ctx%color_edit_saved_id = ctx%color_edit_current_id
         ctx%color_edit_saved_color = ui_color_convert_u32([col(1), col(2), col(3), 0.0_c_float])
      elseif (iand(f, ImGuiColorEditFlags_InputHSV) /= 0_int32) then
         col(1) = hh
         col(2) = ss
         col(3) = vv
      endif
   endif

   ! the input rows: the RGB and HSV rows of drags, the hexadecimal row
   fix_hue_wrap = .false.
   if (iand(f, ImGuiColorEditFlags_NoInputs) == 0_int32) then
      if (alpha_bar) then
         rows_w = bar1_pos_x + bars_width - picker_pos(1)
      else
         rows_w = bar0_pos_x + bars_width - picker_pos(1)
      endif
      call ui_push_item_width(ctx, rows_w)
      sub = ior(ior(ior(ior(ior(ior(ImGuiColorEditFlags_DataTypeMask_, ImGuiColorEditFlags_InputMask_), &
                ImGuiColorEditFlags_HDR), ImGuiColorEditFlags_AlphaMask_), ImGuiColorEditFlags_NoOptions), &
                ImGuiColorEditFlags_NoTooltip), ImGuiColorEditFlags_NoSmallPreview)
      sub = ior(iand(f, sub), ImGuiColorEditFlags_NoPicker)
      if (iand(f, ImGuiColorEditFlags_DisplayRGB) /= 0_int32 .or. iand(f, ImGuiColorEditFlags_DisplayMask_) == 0_int32) then
         if (ui_color_edit4(ctx, '##rgb', col, ior(sub, ImGuiColorEditFlags_DisplayRGB))) then
            ! a drag's edit (not the text field's): the hue wrap is cancelled below
            fix_hue_wrap = ctx%active_id /= 0_int32 .and. .not. ctx%active_id_allow_overlap
            value_changed = .true.
         endif
      endif
      if (iand(f, ImGuiColorEditFlags_DisplayHSV) /= 0_int32 .or. iand(f, ImGuiColorEditFlags_DisplayMask_) == 0_int32) then
         r = ui_color_edit4(ctx, '##hsv', col, ior(sub, ImGuiColorEditFlags_DisplayHSV))
         value_changed = value_changed .or. r
      endif
      if (iand(f, ImGuiColorEditFlags_DisplayHex) /= 0_int32 .or. iand(f, ImGuiColorEditFlags_DisplayMask_) == 0_int32) then
         r = ui_color_edit4(ctx, '##hex', col, ior(sub, ImGuiColorEditFlags_DisplayHex))
         value_changed = value_changed .or. r
      endif
      call ui_pop_item_width(ctx)
   endif
   ! the hue wrap cancelled after an RGB row's edit: a hue of 0 from a positive one, at black or grey, kept
   if (fix_hue_wrap .and. iand(f, ImGuiColorEditFlags_InputRGB) /= 0_int32) then
      call ui_color_convert_rgb_to_hsv(col(1), col(2), col(3), new_h, new_s, new_v)
      if (new_h <= 0.0_c_float .and. hh > 0.0_c_float) then
         if (new_v <= 0.0_c_float .and. vv /= new_v) then
            call ui_color_convert_hsv_to_rgb(hh, ss, vv * 0.5_c_float, col(1), col(2), col(3))
         elseif (new_s <= 0.0_c_float) then
            call ui_color_convert_hsv_to_rgb(hh, ss * 0.5_c_float, new_v, col(1), col(2), col(3))
         endif
      endif
   endif
   if (value_changed) then
      if (iand(f, ImGuiColorEditFlags_InputRGB) /= 0_int32) then
         rr = col(1) ; gg = col(2) ; bb = col(3)
         call ui_color_convert_rgb_to_hsv(rr, gg, bb, hh, ss, vv)
         call restore_hs(ctx, col, hh, ss, vv)
      elseif (iand(f, ImGuiColorEditFlags_InputHSV) /= 0_int32) then
         hh = col(1) ; ss = col(2) ; vv = col(3)
         call ui_color_convert_hsv_to_rgb(hh, ss, vv, rr, gg, bb)
      endif
   endif

   ! the drawing
   alpha8 = f32_to_int8_sat(ctx%style%alpha)
   col_black = col32(0_int32, 0_int32, 0_int32, alpha8)
   col_white = col32(255_int32, 255_int32, 255_int32, alpha8)
   col_midgrey = col32(128_int32, 128_int32, 128_int32, alpha8)
   col_hues(0) = col32(255_int32, 0_int32, 0_int32, alpha8)
   col_hues(1) = col32(255_int32, 255_int32, 0_int32, alpha8)
   col_hues(2) = col32(0_int32, 255_int32, 0_int32, alpha8)
   col_hues(3) = col32(0_int32, 255_int32, 255_int32, alpha8)
   col_hues(4) = col32(0_int32, 0_int32, 255_int32, alpha8)
   col_hues(5) = col32(255_int32, 0_int32, 255_int32, alpha8)
   col_hues(6) = col32(255_int32, 0_int32, 0_int32, alpha8)
   cv = [1.0_c_float, 1.0_c_float, 1.0_c_float, ctx%style%alpha]
   call ui_color_convert_hsv_to_rgb(hh, 1.0_c_float, 1.0_c_float, cv(1), cv(2), cv(3))
   hue_color32 = ui_color_convert_u32(cv)
   cv = [rr, gg, bb, ctx%style%alpha]
   user_col32 = ui_color_convert_u32(cv)
   lw = ctx%windows(w)%dl_window
   if (iand(f, ImGuiColorEditFlags_PickerHueWheel) /= 0_int32) then
      ! the hue wheel: six arcs, their vertices shaded from hue to hue
      aeps = 0.5_c_float / wheel_r_outer
      seg_per_arc = max(4_int32, int(wheel_r_outer, int32) / 12_int32)
      do n = 0_int32, 5_int32
         a0 = real(n, c_float) / 6.0_c_float * 2.0_c_float * IM_PI - aeps
         a1 = (real(n, c_float) + 1.0_c_float) / 6.0_c_float * 2.0_c_float * IM_PI + aeps
         vs = ctx%windows(lw)%draw_list%dl%nvtx
         call ui_dl_path_arc_to(ctx%windows(lw)%draw_list, wheel_center(1), wheel_center(2), &
                                (wheel_r_inner + wheel_r_outer) * 0.5_c_float, a0, a1, seg_per_arc)
         call ui_dl_path_stroke(ctx%windows(lw)%draw_list, col_white, wheel_thickness, 0_c_int)
         ve = ctx%windows(lw)%draw_list%dl%nvtx
         gp0(1) = wheel_center(1) + c_cosf(a0) * wheel_r_inner
         gp0(2) = wheel_center(2) + c_sinf(a0) * wheel_r_inner
         gp1(1) = wheel_center(1) + c_cosf(a1) * wheel_r_inner
         gp1(2) = wheel_center(2) + c_sinf(a1) * wheel_r_inner
         call shade_verts_linear_color_gradient_keep_alpha(ctx%windows(lw)%draw_list, vs, ve, gp0, gp1, col_hues(n), &
                                                           col_hues(n + 1_int32))
      enddo
      ! its cursor
      cos_h = c_cosf(hh * 2.0_c_float * IM_PI)
      sin_h = c_sinf(hh * 2.0_c_float * IM_PI)
      cpos(1) = wheel_center(1) + cos_h * (wheel_r_inner + wheel_r_outer) * 0.5_c_float
      cpos(2) = wheel_center(2) + sin_h * (wheel_r_inner + wheel_r_outer) * 0.5_c_float
      if (changed_h) then
         rad = wheel_thickness * 0.65_c_float
      else
         rad = wheel_thickness * 0.55_c_float
      endif
      segs = ui_dl_calc_circle_auto_segment_count(ctx%windows(lw)%draw_list, rad)
      call ui_dl_add_circle_filled(ctx%windows(lw)%draw_list, cpos(1), cpos(2), rad, hue_color32, segs)
      call ui_dl_add_circle(ctx%windows(lw)%draw_list, cpos(1), cpos(2), rad + 1.0_c_float, col_midgrey, segs, &
                            1.0_c_float, 0_c_int)
      call ui_dl_add_circle(ctx%windows(lw)%draw_list, cpos(1), cpos(2), rad, col_white, segs, 1.0_c_float, 0_c_int)
      if (.not. rotate) then
         cos_h = 1.0_c_float
         sin_h = 0.0_c_float
      endif
      ! the saturation-value triangle, rotated with the hue
      call im_rotate(tpa, cos_h, sin_h, tra)
      call im_rotate(tpb, cos_h, sin_h, trb)
      call im_rotate(tpc, cos_h, sin_h, trc)
      tra = wheel_center + tra
      trb = wheel_center + trb
      trc = wheel_center + trc
      call prim_triangle(ctx%windows(lw)%draw_list, tra, trb, trc, hue_color32, col_black, col_white)
      call ui_dl_add_triangle(ctx%windows(lw)%draw_list, tra(1), tra(2), trb(1), trb(2), trc(1), trc(2), col_midgrey, &
                              1.5_c_float, 0_c_int)
      p1(1) = trc(1) + (tra(1) - trc(1)) * im_saturate(ss)
      p1(2) = trc(2) + (tra(2) - trc(2)) * im_saturate(ss)
      sv_cursor(1) = p1(1) + (trb(1) - p1(1)) * im_saturate(1.0_c_float - vv)
      sv_cursor(2) = p1(2) + (trb(2) - p1(2)) * im_saturate(1.0_c_float - vv)
   elseif (iand(f, ImGuiColorEditFlags_PickerHueBar) /= 0_int32) then
      ! the saturation-value square
      call ui_dl_add_rect_filled_multicolor(ctx%windows(lw)%draw_list, picker_pos(1), picker_pos(2), &
                                            picker_pos(1) + sv_picker_size, picker_pos(2) + sv_picker_size, col_white, &
                                            hue_color32, hue_color32, col_white)
      call ui_dl_add_rect_filled_multicolor(ctx%windows(lw)%draw_list, picker_pos(1), picker_pos(2), &
                                            picker_pos(1) + sv_picker_size, picker_pos(2) + sv_picker_size, 0_c_int32_t, &
                                            0_c_int32_t, col_black, col_black)
      call ui_render_frame_border(ctx, picker_pos(1), picker_pos(2), picker_pos(1) + sv_picker_size, &
                                  picker_pos(2) + sv_picker_size, 0.0_c_float)
      sv_cursor(1) = im_clamp(im_round(picker_pos(1) + im_saturate(ss) * sv_picker_size), picker_pos(1) + 2.0_c_float, &
                              picker_pos(1) + sv_picker_size - 2.0_c_float)
      sv_cursor(2) = im_clamp(im_round(picker_pos(2) + im_saturate(1.0_c_float - vv) * sv_picker_size), &
                              picker_pos(2) + 2.0_c_float, picker_pos(2) + sv_picker_size - 2.0_c_float)
      ! the hue bar
      do n = 0_int32, 5_int32
         call ui_dl_add_rect_filled_multicolor(ctx%windows(lw)%draw_list, bar0_pos_x, &
                                               picker_pos(2) + real(n, c_float) * (sv_picker_size / 6.0_c_float), &
                                               bar0_pos_x + bars_width, &
                                               picker_pos(2) + real(n + 1_int32, c_float) * (sv_picker_size / 6.0_c_float), &
                                               col_hues(n), col_hues(n), col_hues(n + 1_int32), col_hues(n + 1_int32))
      enddo
      line_y = im_round(picker_pos(2) + hh * sv_picker_size)
      call ui_render_frame_border(ctx, bar0_pos_x, picker_pos(2), bar0_pos_x + bars_width, picker_pos(2) + sv_picker_size, &
                                  0.0_c_float)
      call render_arrows_for_vertical_bar(ctx%windows(lw)%draw_list, bar0_pos_x - 1.0_c_float, line_y, &
                                          bars_tri_half + 1.0_c_float, bars_tri_half, bars_width + 2.0_c_float, &
                                          ctx%style%alpha)
   endif
   ! the saturation-value cursor
   if (changed_sv) then
      rad = wheel_thickness * 0.55_c_float
   else
      rad = wheel_thickness * 0.40_c_float
   endif
   segs = ui_dl_calc_circle_auto_segment_count(ctx%windows(lw)%draw_list, rad)
   call ui_dl_add_circle_filled(ctx%windows(lw)%draw_list, sv_cursor(1), sv_cursor(2), rad, user_col32, segs)
   call ui_dl_add_circle(ctx%windows(lw)%draw_list, sv_cursor(1), sv_cursor(2), rad + 1.0_c_float, col_midgrey, segs, &
                         1.0_c_float, 0_c_int)
   call ui_dl_add_circle(ctx%windows(lw)%draw_list, sv_cursor(1), sv_cursor(2), rad, col_white, segs, 1.0_c_float, 0_c_int)
   ! the alpha bar
   if (alpha_bar) then
      alpha = im_saturate(col(4))
      call ui_render_color_rect_with_alpha_checkerboard(ctx, [bar1_pos_x, picker_pos(2)], &
                                                        [bar1_pos_x + bars_width, picker_pos(2) + sv_picker_size], &
                                                        0_c_int32_t, ctx%style%alpha, &
                                                        (bar1_pos_x + bars_width - bar1_pos_x) / 2.0_c_float, &
                                                        [0.0_c_float, 0.0_c_float], 0.0_c_float, 0_c_int)
      call ui_dl_add_rect_filled_multicolor(ctx%windows(lw)%draw_list, bar1_pos_x, picker_pos(2), bar1_pos_x + bars_width, &
                                            picker_pos(2) + sv_picker_size, user_col32, user_col32, &
                                            iand(user_col32, RGB_MASK), iand(user_col32, RGB_MASK))
      line_y = im_round(picker_pos(2) + (1.0_c_float - alpha) * sv_picker_size)
      call ui_render_frame_border(ctx, bar1_pos_x, picker_pos(2), bar1_pos_x + bars_width, picker_pos(2) + sv_picker_size, &
                                  0.0_c_float)
      call render_arrows_for_vertical_bar(ctx%windows(lw)%draw_list, bar1_pos_x - 1.0_c_float, line_y, &
                                          bars_tri_half + 1.0_c_float, bars_tri_half, bars_width + 2.0_c_float, &
                                          ctx%style%alpha)
   endif
   call ui_end_group(ctx)
   if (value_changed .and. same_bytes(backup_col, col, components)) value_changed = .false.
   if (value_changed .and. ctx%last_item_id /= 0_int32) call ui_mark_item_edited(ctx, ctx%last_item_id)
   if (set_id) ctx%color_edit_current_id = 0_int32
   call ui_pop_id(ctx)
   if (is_disabled) ctx%style%alpha = backup_alpha
   endfunction ui_color_picker4

   ! the colour edit

   recursive function ui_color_edit3(ctx, label, col, flags) result(value_changed)
   !< `ColorEdit3(label, col, flags)`: `ui_color_edit4` of the colour with `NoAlpha`.
   type(ui_context),   intent(inout)           :: ctx           !< Context.
   character(len=*),   intent(in)              :: label         !< Label (shown up to `##`, hashed whole).
   real(c_float),      intent(inout)           :: col(3)        !< Colour, r, g, b (h, s, v with `InputHSV`).
   integer(int32),     intent(in),    optional :: flags         !< `ImGuiColorEditFlags` (default 0).
   logical                                     :: value_changed !< Changed this frame.
   real(c_float)                               :: c4(4)         !< The colour with an alpha (not read).
   integer(int32)                              :: f             !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   c4 = [col(1), col(2), col(3), 1.0_c_float]
   value_changed = ui_color_edit4(ctx, label, c4, ior(f, ImGuiColorEditFlags_NoAlpha))
   col = c4(1:3)
   endfunction ui_color_edit3

   recursive function ui_color_edit4(ctx, label, col, flags) result(value_changed)
   !< `ColorEdit4(label, col, flags)`: the colour's input row, its swatch, its picker popup, its label (the module's
   !< description). Only the first three components are read and written with `NoAlpha`.
   type(ui_context),   intent(inout)           :: ctx           !< Context.
   character(len=*),   intent(in)              :: label         !< Label (shown up to `##`, hashed whole).
   real(c_float),      intent(inout)           :: col(4)        !< Colour, r, g, b, a (h, s, v, a with `InputHSV`).
   integer(int32),     intent(in),    optional :: flags         !< `ImGuiColorEditFlags` (default 0).
   logical                                     :: value_changed !< The colour changed this frame.
   character(len=3), parameter :: IDS(4) = ['##X', '##Y', '##Z', '##W'] !< The drags' IDs.
   integer(int32)            :: f              !< Flags.
   integer(int32)            :: f_untouched    !< Flags as given.
   integer(int32)            :: w              !< Window.
   integer(int32)            :: le             !< Label's shown length.
   integer(int32)            :: components     !< Components.
   integer(int32)            :: picker_window  !< The picker popup's window when begun (0: none).
   integer(int32)            :: pf             !< The picker's flags.
   integer(int32)            :: cfg            !< Stored options.
   integer(int32)            :: iv(4)          !< Components as integers.
   real(c_float)             :: square_sz      !< Frame height.
   real(c_float)             :: w_full         !< Item width.
   real(c_float)             :: w_button       !< The swatch's width and spacing.
   real(c_float)             :: w_inputs       !< The rows' width.
   real(c_float)             :: fv(4)          !< Components shown.
   real(c_float)             :: pos(2)         !< Position.
   real(c_float)             :: off_x          !< An offset.
   real(c_float)             :: cv(4)          !< Swatch's colour.
   real(c_float)             :: ref(4)         !< Picker's reference colour.
   real(c_float)             :: t1, t2, t3     !< Conversion results.
   real(c_float)             :: w_items        !< The drags' widths.
   real(c_float)             :: w_per_component !< A drag's width.
   real(c_float)             :: prev, next     !< Splits.
   real(c_float)             :: ts(2)          !< A text's size.
   integer(c_int32_t)        :: marker         !< A component's marker colour (0: none).
   integer(int32)            :: drag_flags     !< The drags' slider flags.
   integer(int32)            :: n              !< Component.
   integer(int32)            :: nf             !< Format's length.
   character(len=8)          :: fmt            !< A drag's format.
   character(len=64)         :: hex            !< The hexadecimal field's buffer.
   logical                   :: draw_color_marker !< The R/G/B/A markers drawn.
   logical                   :: hide_prefix    !< The formats without the component's letter.
   logical                   :: hdr            !< `HDR`: the components not bounded.
   logical                   :: value_changed_as_float !< The row edited the floats (`Float`).
   logical                   :: alpha          !< With an alpha.
   logical                   :: dropped        !< A colour dropped on it.
   logical                   :: set_id         !< This widget set the colour widgets' ID.
   logical                   :: r              !< A result.

   value_changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   square_sz = ui_get_frame_height(ctx)
   le = ui_find_rendered_text_end(label)
   w_full = ui_calc_item_width(ctx)
   ctx%next_item_has = 0_int32
   ctx%next_item_flags_set = 0_int32
   call ui_begin_group(ctx)
   call ui_push_id(ctx, label)
   set_id = ctx%color_edit_current_id == 0_int32
   if (set_id) ctx%color_edit_current_id = ids_top(ctx%windows(w)%ids)
   f_untouched = f
   if (iand(f, ImGuiColorEditFlags_NoInputs) /= 0_int32) &
      f = ior(ior(iand(f, not(ImGuiColorEditFlags_DisplayMask_)), ImGuiColorEditFlags_DisplayRGB), &
              ImGuiColorEditFlags_NoOptions)
   if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) call edit_options_popup(ctx, col, f)
   cfg = ctx%config_color_edit_flags
   if (iand(f, ImGuiColorEditFlags_DisplayMask_) == 0_int32) f = ior(f, iand(cfg, ImGuiColorEditFlags_DisplayMask_))
   if (iand(f, ImGuiColorEditFlags_DataTypeMask_) == 0_int32) f = ior(f, iand(cfg, ImGuiColorEditFlags_DataTypeMask_))
   if (iand(f, ImGuiColorEditFlags_PickerMask_) == 0_int32) f = ior(f, iand(cfg, ImGuiColorEditFlags_PickerMask_))
   if (iand(f, ImGuiColorEditFlags_InputMask_) == 0_int32) f = ior(f, iand(cfg, ImGuiColorEditFlags_InputMask_))
   f = ior(f, iand(cfg, not(ior(ior(ior(ImGuiColorEditFlags_DisplayMask_, ImGuiColorEditFlags_DataTypeMask_), &
                                    ImGuiColorEditFlags_PickerMask_), ImGuiColorEditFlags_InputMask_))))
   alpha = iand(f, ImGuiColorEditFlags_NoAlpha) == 0_int32
   components = merge(4_int32, 3_int32, alpha)
   if (iand(f, ImGuiColorEditFlags_NoSmallPreview) /= 0_int32) then
      w_button = 0.0_c_float
   else
      w_button = square_sz + ctx%style%item_inner_spacing(1)
   endif
   w_inputs = im_max(w_full - w_button, 1.0_c_float)
   w_full = w_inputs + w_button

   ! the components as the rows show them
   fv = [col(1), col(2), col(3), merge(col(4), 1.0_c_float, alpha)]
   if (iand(f, ImGuiColorEditFlags_InputHSV) /= 0_int32 .and. iand(f, ImGuiColorEditFlags_DisplayRGB) /= 0_int32) then
      call ui_color_convert_hsv_to_rgb(fv(1), fv(2), fv(3), t1, t2, t3)
      fv(1:3) = [t1, t2, t3]
   elseif (iand(f, ImGuiColorEditFlags_InputRGB) /= 0_int32 .and. iand(f, ImGuiColorEditFlags_DisplayHSV) /= 0_int32) then
      call ui_color_convert_rgb_to_hsv(fv(1), fv(2), fv(3), t1, t2, t3)
      fv(1:3) = [t1, t2, t3]
      call restore_hs(ctx, col, fv(1), fv(2), fv(3))
   endif
   iv(1) = f32_to_int8_unbound(fv(1))
   iv(2) = f32_to_int8_unbound(fv(2))
   iv(3) = f32_to_int8_unbound(fv(3))
   iv(4) = f32_to_int8_unbound(fv(4))
   value_changed_as_float = .false.
   pos = ctx%windows(w)%cursor_pos
   off_x = 0.0_c_float
   if (ctx%style%color_button_position == int(ImGuiDir_Left, int32)) off_x = w_button
   ctx%windows(w)%cursor_pos(1) = pos(1) + off_x

   ! the input row: a drag per component (RGB, HSV), or the hexadecimal field
   if (iand(f, ior(ImGuiColorEditFlags_DisplayRGB, ImGuiColorEditFlags_DisplayHSV)) /= 0_int32 .and. &
       iand(f, ImGuiColorEditFlags_NoInputs) == 0_int32) then
      w_items = w_inputs - ctx%style%item_inner_spacing(1) * real(components - 1_int32, c_float)
      w_per_component = im_trunc(w_items / real(components, c_float))
      draw_color_marker = iand(f, ior(ImGuiColorEditFlags_DisplayHSV, ImGuiColorEditFlags_NoColorMarkers)) == 0_int32
      hide_prefix = draw_color_marker
      if (.not. hide_prefix) then
         if (iand(f, ImGuiColorEditFlags_Float) /= 0_int32) then
            ts = ui_calc_text_size(ctx, 'M:0.000')
         else
            ts = ui_calc_text_size(ctx, 'M:000')
         endif
         hide_prefix = w_per_component <= ts(1)
      endif
      drag_flags = 0_int32
      if (draw_color_marker) drag_flags = UI_SLIDER_FLAGS_COLOR_MARKERS
      hdr = iand(f, ImGuiColorEditFlags_HDR) /= 0_int32
      prev = 0.0_c_float
      do n = 1_int32, components
         if (n > 1_int32) call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
         next = im_trunc(w_items * real(n, c_float) / real(components, c_float))
         call ui_set_next_item_width(ctx, im_max(next - prev, 1.0_c_float))
         prev = next
         marker = 0_c_int32_t
         if (draw_color_marker) marker = UI_DEFAULT_RGBA_COLOR_MARKERS(n)
         call row_format(f, hide_prefix, n, fmt, nf)
         if (iand(f, ImGuiColorEditFlags_Float) /= 0_int32) then
            r = ui_drag_scalar_marked(ctx, IDS(n), fv(n), 1.0_c_float / 255.0_c_float, 0.0_c_float, &
                                      merge(0.0_c_float, 1.0_c_float, hdr), fmt(1:nf), drag_flags, marker)
            value_changed = value_changed .or. r
            value_changed_as_float = value_changed_as_float .or. value_changed
         else
            r = ui_drag_scalar_marked(ctx, IDS(n), iv(n), 1.0_c_float, 0_int32, merge(0_int32, 255_int32, hdr), &
                                      fmt(1:nf), drag_flags, marker)
            value_changed = value_changed .or. r
         endif
         if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) &
            r = ui_open_popup_on_item_click(ctx, 'context', ImGuiPopupFlags_MouseButtonRight)
      enddo
   elseif (iand(f, ImGuiColorEditFlags_DisplayHex) /= 0_int32 .and. iand(f, ImGuiColorEditFlags_NoInputs) == 0_int32) then
      call hex_row_text(iv, alpha, hex)
      call ui_set_next_item_width(ctx, w_inputs)
      if (ui_input_text(ctx, '##Text', hex, int(ImGuiInputTextFlags_CharsUppercase, int32))) then
         value_changed = .true.
         call scan_hex_row(hex, alpha, iv)
      endif
      if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) &
         r = ui_open_popup_on_item_click(ctx, 'context', ImGuiPopupFlags_MouseButtonRight)
   endif

   ! the swatch and its picker popup
   picker_window = 0_int32
   if (iand(f, ImGuiColorEditFlags_NoSmallPreview) == 0_int32) then
      off_x = w_inputs + ctx%style%item_inner_spacing(1)
      if (iand(f, ImGuiColorEditFlags_NoInputs) /= 0_int32 .or. &
          ctx%style%color_button_position == int(ImGuiDir_Left, int32)) off_x = 0.0_c_float
      ctx%windows(w)%cursor_pos = [pos(1) + off_x, pos(2)]
      cv = [col(1), col(2), col(3), merge(col(4), 1.0_c_float, alpha)]
      if (ui_color_button(ctx, '##ColorButton', cv, f)) then
         if (iand(f, ImGuiColorEditFlags_NoPicker) == 0_int32) then
            ctx%color_picker_ref = cv
            call ui_open_popup(ctx, 'picker')
            call ui_set_next_window_pos(ctx, ctx%last_item_rect(1), ctx%last_item_rect(4) + ctx%style%item_spacing(2))
         endif
      endif
      if (iand(f, ImGuiColorEditFlags_NoOptions) == 0_int32) &
         r = ui_open_popup_on_item_click(ctx, 'context', ImGuiPopupFlags_MouseButtonRight)
      if (ui_begin_popup(ctx, 'picker')) then
         if (ctx%windows(ctx%current_window)%begin_count == 1_int32) then
            picker_window = ctx%current_window
            if (le > 0_int32) then
               call ui_text_item(ctx, label(1:le))
               call ui_spacing(ctx)
            endif
            pf = ior(ior(ior(ior(ior(ImGuiColorEditFlags_DataTypeMask_, ImGuiColorEditFlags_PickerMask_), &
                     ImGuiColorEditFlags_InputMask_), ImGuiColorEditFlags_HDR), ImGuiColorEditFlags_NoAlpha), &
                     ImGuiColorEditFlags_AlphaBar)
            pf = ior(ior(ior(iand(f_untouched, pf), ImGuiColorEditFlags_DisplayMask_), ImGuiColorEditFlags_NoLabel), &
                     ImGuiColorEditFlags_AlphaPreviewHalf)
            call ui_set_next_item_width(ctx, square_sz * 12.0_c_float)
            call ui_push_item_flag(ctx, ImGuiItemFlags_MixedValue, .false.)
            ref = ctx%color_picker_ref
            r = ui_color_picker4(ctx, '##picker', col, pf, ref)
            value_changed = value_changed .or. r
            call ui_pop_item_flag(ctx)
         endif
         call ui_end_popup(ctx)
      endif
   endif

   ! the label
   if (le > 0_int32 .and. iand(f, ImGuiColorEditFlags_NoLabel) == 0_int32) then
      call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
      if (iand(f, ImGuiColorEditFlags_NoInputs) /= 0_int32) then
         ctx%windows(w)%cursor_pos(1) = pos(1) + w_button
      else
         ctx%windows(w)%cursor_pos(1) = pos(1) + (w_full + ctx%style%item_inner_spacing(1))
      endif
      call ui_text_item(ctx, label(1:le))
   endif

   ! the row's edit back
   if (value_changed .and. picker_window == 0_int32) then
      if (.not. value_changed_as_float) fv = real(iv, c_float) / 255.0_c_float
      if (iand(f, ImGuiColorEditFlags_DisplayHSV) /= 0_int32 .and. iand(f, ImGuiColorEditFlags_InputRGB) /= 0_int32) then
         ctx%color_edit_saved_hue = fv(1)
         ctx%color_edit_saved_sat = fv(2)
         call ui_color_convert_hsv_to_rgb(fv(1), fv(2), fv(3), t1, t2, t3)
         fv(1:3) = [t1, t2, t3]
         ctx%color_edit_saved_id = ctx%color_edit_current_id
         ctx%color_edit_saved_color = ui_color_convert_u32([fv(1), fv(2), fv(3), 0.0_c_float])
      endif
      if (iand(f, ImGuiColorEditFlags_DisplayRGB) /= 0_int32 .and. iand(f, ImGuiColorEditFlags_InputHSV) /= 0_int32) then
         call ui_color_convert_rgb_to_hsv(fv(1), fv(2), fv(3), t1, t2, t3)
         fv(1:3) = [t1, t2, t3]
      endif
      col(1:3) = fv(1:3)
      if (alpha) col(4) = fv(4)
   endif
   if (set_id) ctx%color_edit_current_id = 0_int32
   call ui_pop_id(ctx)
   call ui_end_group(ctx)
   ! a drop target of colours (P22): `_COL3F` keeps the alpha, `_COL4F` sets as many components as the edit has
   if (iand(ctx%last_item_status, UI_ISF_HOVERED_RECT) /= 0_int32 .and. &
       iand(ctx%last_item_flags, ImGuiItemFlags_ReadOnly) == 0_int32 .and. &
       iand(f, ImGuiColorEditFlags_NoDragDrop) == 0_int32) then
      if (ui_begin_drag_drop_target(ctx)) then
         dropped = .false.
         if (ui_accept_drag_drop_payload(ctx, '_COL3F')) then
            col(1:3) = transfer(ctx%dd_payload_data(1:12), col(1:3))
            value_changed = .true.
            dropped = .true.
         endif
         if (ui_accept_drag_drop_payload(ctx, '_COL4F')) then
            if (alpha) then
               col(1:4) = transfer(ctx%dd_payload_data(1:16), col(1:4))
            else
               col(1:3) = transfer(ctx%dd_payload_data(1:12), col(1:3))
            endif
            value_changed = .true.
            dropped = .true.
         endif
         if (dropped .and. iand(f, ImGuiColorEditFlags_InputHSV) /= 0_int32) then
            call ui_color_convert_rgb_to_hsv(col(1), col(2), col(3), t1, t2, t3)
            col(1:3) = [t1, t2, t3]
         endif
         call ui_end_drag_drop_target(ctx)
      endif
   endif
   if (picker_window /= 0_int32 .and. ctx%active_id /= 0_int32 .and. ctx%active_id_window == picker_window) &
      ctx%last_item_id = ctx%active_id
   if (value_changed .and. ctx%last_item_id /= 0_int32) call ui_mark_item_edited(ctx, ctx%last_item_id)
   endfunction ui_color_edit4

   ! the input rows: the drags' formats, the hexadecimal field's text

   pure subroutine row_format(flags, hide_prefix, n, fmt, nf)
   !< A row's drag format (`ColorEdit4`'s `fmt_table_int`, `fmt_table_float`): `%3d` or `%0.3f`, with the component's
   !< letter before (`R:`, `G:`, `B:`, `A:`; `H:`, `S:`, `V:`, `A:` with `DisplayHSV`) unless hidden.
   integer(int32),   intent(in)  :: flags       !< Flags (`Float`, `DisplayHSV`).
   logical,          intent(in)  :: hide_prefix !< Without the letter.
   integer(int32),   intent(in)  :: n           !< Component, 1-based.
   character(len=*), intent(out) :: fmt         !< Format (8 characters at least).
   integer(int32),   intent(out) :: nf          !< Its length.
   character(len=4), parameter   :: RGBA = 'RGBA' !< Letters, RGB.
   character(len=4), parameter   :: HSVA = 'HSVA' !< Letters, HSV.

   fmt = ''
   nf = 0_int32
   if (.not. hide_prefix) then
      if (iand(flags, ImGuiColorEditFlags_DisplayHSV) /= 0_int32) then
         fmt(1:1) = HSVA(n:n)
      else
         fmt(1:1) = RGBA(n:n)
      endif
      fmt(2:2) = ':'
      nf = 2_int32
   endif
   if (iand(flags, ImGuiColorEditFlags_Float) /= 0_int32) then
      fmt(nf + 1_int32:nf + 5_int32) = '%0.3f'
      nf = nf + 5_int32
   else
      fmt(nf + 1_int32:nf + 3_int32) = '%3d'
      nf = nf + 3_int32
   endif
   endsubroutine row_format

   pure subroutine hex_row_text(iv, alpha, buf)
   !< The hexadecimal field's text, `#%02X%02X%02X` (`%02X` more with an alpha) of the components clamped to 0..255,
   !< in a 64-byte C buffer (NUL-terminated).
   integer(int32),   intent(in)  :: iv(4) !< Components.
   logical,          intent(in)  :: alpha !< With the alpha.
   character(len=*), intent(out) :: buf   !< Buffer (64 characters).
   character(len=16), parameter  :: HEX = '0123456789ABCDEF' !< Digits.
   integer(int32)                :: k, c, n !< Component, its clamped value, text length.

   buf = repeat(achar(0), len(buf))
   buf(1:1) = '#'
   n = 1_int32
   do k = 1_int32, merge(4_int32, 3_int32, alpha)
      c = max(0_int32, min(255_int32, iv(k)))
      buf(n + 1_int32:n + 1_int32) = HEX(c / 16_int32 + 1_int32:c / 16_int32 + 1_int32)
      buf(n + 2_int32:n + 2_int32) = HEX(mod(c, 16_int32) + 1_int32:mod(c, 16_int32) + 1_int32)
      n = n + 2_int32
   enddo
   endsubroutine hex_row_text

   pure subroutine scan_hex_row(buf, alpha, iv)
   !< The hexadecimal field's text read back as `ColorEdit4`'s: `#` and blanks skipped, the components zeroed (the
   !< alpha 255), then `sscanf(p, "%02X%02X%02X%02X")` (three without an alpha): each conversion skips white space,
   !< then reads at most two characters, the longest prefix of `strtoul`'s subject sequence in base 16 (a sign, a
   !< `0X` prefix, digits), stored as an `unsigned int` (a minus sign negates modulo 2**32); the first one that reads no
   !< digit stops the scan (ISO C's rule: a `0X` without a digit after it within the width is no number).
   character(len=*), intent(in)    :: buf   !< Text (to its first NUL).
   logical,          intent(in)    :: alpha !< With the alpha.
   integer(int32),   intent(inout) :: iv(4) !< Components.
   integer(int32)                  :: m, p, k, q, d, v, used !< Text end, position, component, item end, digit, value, width used.
   logical                         :: neg, any_digit !< A minus sign, a digit read.
   character(len=1)                :: c     !< A character.

   m = index(buf, achar(0)) - 1_int32
   if (m < 0_int32) m = len(buf, kind=int32)
   p = 1_int32
   do while (p <= m)
      if (buf(p:p) /= '#' .and. buf(p:p) /= ' ' .and. buf(p:p) /= achar(9)) exit
      p = p + 1_int32
   enddo
   iv = [0_int32, 0_int32, 0_int32, 255_int32]
   do k = 1_int32, merge(4_int32, 3_int32, alpha)
      do while (p <= m) ! isspace
         c = buf(p:p)
         if (c /= ' ' .and. (iachar(c) < 9 .or. iachar(c) > 13)) exit
         p = p + 1_int32
      enddo
      if (p > m) return
      q = min(m, p + 1_int32) ! the width: two characters
      neg = .false.
      used = p
      if (buf(used:used) == '+' .or. buf(used:used) == '-') then
         neg = buf(used:used) == '-'
         used = used + 1_int32
      endif
      if (used + 1_int32 <= q) then ! a `0X` prefix within the width (then no digit fits)
         if (buf(used:used) == '0' .and. (buf(used + 1_int32:used + 1_int32) == 'X' .or. &
                                          buf(used + 1_int32:used + 1_int32) == 'x')) return
      endif
      v = 0_int32
      any_digit = .false.
      do while (used <= q)
         d = hex_digit_value(buf(used:used))
         if (d < 0_int32) exit
         v = v * 16_int32 + d
         any_digit = .true.
         used = used + 1_int32
      enddo
      if (.not. any_digit) return
      if (neg) v = -v
      iv(k) = v
      p = used
   enddo
   endsubroutine scan_hex_row

   pure function hex_digit_value(c) result(d)
   !< A hexadecimal digit's value (-1: none).
   character(len=1), intent(in) :: c !< Character.
   integer(int32)               :: d !< Value.

   select case (c)
   case ('0':'9')
      d = iachar(c) - 48_int32
   case ('A':'F')
      d = iachar(c) - 55_int32
   case ('a':'f')
      d = iachar(c) - 87_int32
   case default
      d = -1_int32
   endselect
   endfunction hex_digit_value

   ! the options popups

   recursive subroutine picker_options_popup(ctx, ref_col, flags)
   !< `ColorPickerOptionsPopup(ref_col, flags)`: the `context` popup, when open: the two forms previewed over
   !< selectables (the one clicked stored), or the `Alpha Bar` check box of the stored options.
   type(ui_context), intent(inout) :: ctx        !< Context.
   real(c_float),    intent(in)    :: ref_col(4) !< The picker's colour.
   integer(int32),   intent(in)    :: flags      !< The picker's flags.
   real(c_float)                   :: psz(2)     !< Previews' size.
   real(c_float)                   :: back(2)    !< Cursor kept.
   real(c_float)                   :: prev(4)    !< The colour previewed.
   integer(int32)                  :: t          !< Form.
   integer(int32)                  :: pf         !< Preview's flags.
   integer(int32)                  :: opts       !< Stored options.
   logical                         :: allow_picker, allow_alpha_bar, r !< Options shown, a result.

   allow_picker = iand(flags, ImGuiColorEditFlags_PickerMask_) == 0_int32
   allow_alpha_bar = iand(flags, ImGuiColorEditFlags_NoAlpha) == 0_int32 .and. &
                     iand(flags, ImGuiColorEditFlags_AlphaBar) == 0_int32
   if (.not. allow_picker .and. .not. allow_alpha_bar) return
   if (.not. ui_begin_popup(ctx, 'context')) return
   call ui_push_item_flag(ctx, ImGuiItemFlags_NoMarkEdited, .true.)
   if (allow_picker) then
      psz(1) = ctx%font_size * 8.0_c_float
      psz(2) = im_max(ctx%font_size * 8.0_c_float - (ui_get_frame_height(ctx) + ctx%style%item_inner_spacing(1)), &
                      1.0_c_float)
      call ui_push_item_width(ctx, psz(1))
      do t = 0_int32, 1_int32
         if (t > 0_int32) call ui_separator(ctx)
         call ui_push_id_int(ctx, t)
         pf = ior(ior(ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoOptions), ImGuiColorEditFlags_NoLabel), &
                  ImGuiColorEditFlags_NoSidePreview), iand(flags, ImGuiColorEditFlags_NoAlpha))
         if (t == 0_int32) pf = ior(pf, ImGuiColorEditFlags_PickerHueBar)
         if (t == 1_int32) pf = ior(pf, ImGuiColorEditFlags_PickerHueWheel)
         back = ui_get_cursor_screen_pos(ctx)
         if (ui_selectable(ctx, '##selectable', .false., 0_int32, psz(1), psz(2))) &
            ctx%config_color_edit_flags = ior(iand(ctx%config_color_edit_flags, not(ImGuiColorEditFlags_PickerMask_)), &
                                              iand(pf, ImGuiColorEditFlags_PickerMask_))
         call ui_set_cursor_screen_pos(ctx, back(1), back(2))
         prev = 0.0_c_float
         if (iand(pf, ImGuiColorEditFlags_NoAlpha) /= 0_int32) then
            prev(1:3) = ref_col(1:3)
         else
            prev = ref_col
         endif
         r = ui_color_picker4(ctx, '##previewing_picker', prev, pf)
         call ui_pop_id(ctx)
      enddo
      call ui_pop_item_width(ctx)
   endif
   if (allow_alpha_bar) then
      if (allow_picker) call ui_separator(ctx)
      opts = ctx%config_color_edit_flags
      r = ui_checkbox_flags(ctx, 'Alpha Bar', opts, int(ImGuiColorEditFlags_AlphaBar, int32))
      ctx%config_color_edit_flags = opts
   endif
   call ui_pop_item_flag(ctx)
   call ui_end_popup(ctx)
   endsubroutine picker_options_popup

   subroutine edit_options_popup(ctx, col, flags)
   !< `ColorEditOptionsPopup(col, flags)`: the `context` popup, when open: the display and data type radio buttons of
   !< the stored options, the `Copy as..` button and its popup of the colour's texts (nothing copied: no clipboard).
   type(ui_context), intent(inout) :: ctx      !< Context.
   real(c_float),    intent(in)    :: col(4)   !< Colour.
   integer(int32),   intent(in)    :: flags    !< The edit's flags.
   character(len=64)               :: buf      !< A text.
   integer(int32)                  :: opts     !< Options.
   integer(int32)                  :: cr, cg, cb, ca !< Components, 0 to 255.
   integer(int32)                  :: nb       !< Characters in `buf`.
   logical                         :: allow_inputs, allow_datatype, r !< Options shown, a result.

   allow_inputs = iand(flags, ImGuiColorEditFlags_DisplayMask_) == 0_int32
   allow_datatype = iand(flags, ImGuiColorEditFlags_DataTypeMask_) == 0_int32
   if (.not. allow_inputs .and. .not. allow_datatype) return
   if (.not. ui_begin_popup(ctx, 'context')) return
   call ui_push_item_flag(ctx, ImGuiItemFlags_NoMarkEdited, .true.)
   opts = ctx%config_color_edit_flags
   if (allow_inputs) then
      if (ui_radio_button(ctx, 'RGB', iand(opts, ImGuiColorEditFlags_DisplayRGB) /= 0_int32)) &
         opts = ior(iand(opts, not(ImGuiColorEditFlags_DisplayMask_)), ImGuiColorEditFlags_DisplayRGB)
      if (ui_radio_button(ctx, 'HSV', iand(opts, ImGuiColorEditFlags_DisplayHSV) /= 0_int32)) &
         opts = ior(iand(opts, not(ImGuiColorEditFlags_DisplayMask_)), ImGuiColorEditFlags_DisplayHSV)
      if (ui_radio_button(ctx, 'Hex', iand(opts, ImGuiColorEditFlags_DisplayHex) /= 0_int32)) &
         opts = ior(iand(opts, not(ImGuiColorEditFlags_DisplayMask_)), ImGuiColorEditFlags_DisplayHex)
   endif
   if (allow_datatype) then
      if (allow_inputs) call ui_separator(ctx)
      if (ui_radio_button(ctx, '0..255', iand(opts, ImGuiColorEditFlags_Uint8) /= 0_int32)) &
         opts = ior(iand(opts, not(ImGuiColorEditFlags_DataTypeMask_)), ImGuiColorEditFlags_Uint8)
      if (ui_radio_button(ctx, '0.00..1.00', iand(opts, ImGuiColorEditFlags_Float) /= 0_int32)) &
         opts = ior(iand(opts, not(ImGuiColorEditFlags_DataTypeMask_)), ImGuiColorEditFlags_Float)
   endif
   if (allow_inputs .or. allow_datatype) call ui_separator(ctx)
   if (ui_button(ctx, 'Copy as..', -1.0_c_float, 0.0_c_float)) call ui_open_popup(ctx, 'Copy')
   if (ui_begin_popup(ctx, 'Copy')) then
      cr = f32_to_int8_sat(col(1))
      cg = f32_to_int8_sat(col(2))
      cb = f32_to_int8_sat(col(3))
      ca = 255_int32
      if (iand(flags, ImGuiColorEditFlags_NoAlpha) == 0_int32) ca = f32_to_int8_sat(col(4))
      nb = 0_int32
      buf = ''
      call put_text(buf, nb, '(')
      call put_f3(buf, nb, col(1))
      call put_text(buf, nb, 'f, ')
      call put_f3(buf, nb, col(2))
      call put_text(buf, nb, 'f, ')
      call put_f3(buf, nb, col(3))
      call put_text(buf, nb, 'f, ')
      if (iand(flags, ImGuiColorEditFlags_NoAlpha) /= 0_int32) then
         call put_f3(buf, nb, 1.0_c_float)
      else
         call put_f3(buf, nb, col(4))
      endif
      call put_text(buf, nb, 'f)')
      r = ui_selectable(ctx, buf(1:nb))
      write(buf, '(A,I0,A,I0,A,I0,A,I0,A)') '(', cr, ',', cg, ',', cb, ',', ca, ')'
      r = ui_selectable(ctx, trim(buf))
      write(buf, '(A,3Z2.2)') '#', cr, cg, cb
      r = ui_selectable(ctx, trim(buf))
      if (iand(flags, ImGuiColorEditFlags_NoAlpha) == 0_int32) then
         write(buf, '(A,4Z2.2)') '#', cr, cg, cb, ca
         r = ui_selectable(ctx, trim(buf))
      endif
      call ui_end_popup(ctx)
   endif
   ctx%config_color_edit_flags = opts
   call ui_pop_item_flag(ctx)
   call ui_end_popup(ctx)
   endsubroutine edit_options_popup

   pure subroutine put_text(buf, n, s)
   !< A text appended.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(int32),   intent(inout) :: n   !< Characters in use.
   character(len=*), intent(in)    :: s   !< Text.

   buf(n + 1:n + len(s)) = s
   n = n + len(s, kind=int32)
   endsubroutine put_text

   subroutine put_f3(buf, n, v)
   !< A float appended as C's `%.3f` (of its double).
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(int32),   intent(inout) :: n   !< Characters in use.
   real(c_float),    intent(in)    :: v   !< Value.
   type(plot_format)               :: pf  !< Format.

   call fmt_parse('%.3f', pf)
   call fmt_real(buf, n, pf, real(v, real64))
   endsubroutine put_f3

   ! drawing helpers

   subroutine prim_triangle(l, pa, pb, pc, ca, cb, cc)
   !< `PrimReserve(3, 3)` and three `PrimVtx` at the white pixel: a triangle of a colour per corner.
   type(ui_draw_list), intent(inout) :: l          !< List.
   real(c_float),      intent(in)    :: pa(2), pb(2), pc(2) !< Corners [pixels].
   integer(c_int32_t), intent(in)    :: ca, cb, cc !< Their colours.
   integer(int32)                    :: nb, ni, b, kv, ki !< Batches and indices before, first vertex, places.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_reserve(l%dl, 3_int32, 3_int32, b)
   kv = l%dl%nvtx - 2_int32
   ki = l%dl%nidx - 2_int32
   l%dl%idx(ki) = b
   l%dl%idx(ki + 1_int32) = b + 1_int32
   l%dl%idx(ki + 2_int32) = b + 2_int32
   l%dl%vtx(kv)%x = pa(1)
   l%dl%vtx(kv)%y = pa(2)
   l%dl%vtx(kv)%u = l%dl%uv_white(1)
   l%dl%vtx(kv)%v = l%dl%uv_white(2)
   l%dl%vtx(kv)%col = ca
   l%dl%vtx(kv + 1_int32)%x = pb(1)
   l%dl%vtx(kv + 1_int32)%y = pb(2)
   l%dl%vtx(kv + 1_int32)%u = l%dl%uv_white(1)
   l%dl%vtx(kv + 1_int32)%v = l%dl%uv_white(2)
   l%dl%vtx(kv + 1_int32)%col = cb
   l%dl%vtx(kv + 2_int32)%x = pc(1)
   l%dl%vtx(kv + 2_int32)%y = pc(2)
   l%dl%vtx(kv + 2_int32)%u = l%dl%uv_white(1)
   l%dl%vtx(kv + 2_int32)%v = l%dl%uv_white(2)
   l%dl%vtx(kv + 2_int32)%col = cc
   call ui_dl_prim_done(l, nb, ni)
   endsubroutine prim_triangle

   subroutine shade_verts_linear_color_gradient_keep_alpha(l, vs, ve, gp0, gp1, col0, col1)
   !< `ShadeVertsLinearColorGradientKeepAlpha`: the vertices vs+1 to ve recoloured along the gradient from gp0 (col0)
   !< to gp1 (col1), their alpha kept.
   type(ui_draw_list), intent(inout) :: l          !< List.
   integer(int32),     intent(in)    :: vs         !< Vertices before.
   integer(int32),     intent(in)    :: ve         !< Last vertex.
   real(c_float),      intent(in)    :: gp0(2)     !< Gradient's start [pixels].
   real(c_float),      intent(in)    :: gp1(2)     !< Gradient's end [pixels].
   integer(c_int32_t), intent(in)    :: col0, col1 !< Colours at its ends.
   real(c_float)                     :: ex, ey     !< Gradient's extent.
   real(c_float)                     :: inv_len2   !< Its inverse squared length.
   real(c_float)                     :: d, t       !< Projection, its fraction.
   integer(int32)                    :: r0, g0, b0, dr, dg, db !< Start colour, deltas.
   integer(int32)                    :: r, g, b, k !< Colour, vertex.

   ex = gp1(1) - gp0(1)
   ey = gp1(2) - gp0(2)
   inv_len2 = 1.0_c_float / (ex * ex + ey * ey)
   r0 = iand(col0, 255_int32)
   g0 = iand(ishft(col0, -8), 255_int32)
   b0 = iand(ishft(col0, -16), 255_int32)
   dr = iand(col1, 255_int32) - r0
   dg = iand(ishft(col1, -8), 255_int32) - g0
   db = iand(ishft(col1, -16), 255_int32) - b0
   do k = vs + 1_int32, ve
      d = (l%dl%vtx(k)%x - gp0(1)) * ex + (l%dl%vtx(k)%y - gp0(2)) * ey
      t = im_clamp(d * inv_len2, 0.0_c_float, 1.0_c_float)
      r = int(real(r0, c_float) + real(dr, c_float) * t, int32)
      g = int(real(g0, c_float) + real(dg, c_float) * t, int32)
      b = int(real(b0, c_float) + real(db, c_float) * t, int32)
      l%dl%vtx(k)%col = ior(ior(ior(r, ishft(g, 8)), ishft(b, 16)), iand(l%dl%vtx(k)%col, A_MASK))
   enddo
   endsubroutine shade_verts_linear_color_gradient_keep_alpha

   subroutine render_arrows_for_vertical_bar(l, px, py, hx, hy, bar_w, alpha)
   !< `RenderArrowsForVerticalBar`: a black-outlined white arrow on each side of a bar, pointing at an ordinate.
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: px, py !< The bar's left, the ordinate [pixels].
   real(c_float),      intent(in)    :: hx, hy !< Arrows' half size (base to tip, each side).
   real(c_float),      intent(in)    :: bar_w  !< Bar's width [pixels].
   real(c_float),      intent(in)    :: alpha  !< Alpha.
   integer(int32)                    :: a8     !< Alpha, 0 to 255.
   integer(c_int32_t)                :: black, white !< Colours.

   a8 = f32_to_int8_sat(alpha)
   black = col32(0_int32, 0_int32, 0_int32, a8)
   white = col32(255_int32, 255_int32, 255_int32, a8)
   call arrow_right(l, px + hx + 1.0_c_float, py, hx + 2.0_c_float, hy + 1.0_c_float, black)
   call arrow_right(l, px + hx, py, hx, hy, white)
   call arrow_left(l, px + bar_w - hx - 1.0_c_float, py, hx + 2.0_c_float, hy + 1.0_c_float, black)
   call arrow_left(l, px + bar_w - hx, py, hx, hy, white)
   endsubroutine render_arrows_for_vertical_bar

   subroutine arrow_left(l, px, py, hx, hy, col)
   !< `RenderArrowPointingAt(..., ImGuiDir_Left, ...)`: a triangle whose tip is the point.
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: px, py !< Tip [pixels].
   real(c_float),      intent(in)    :: hx, hy !< Half size.
   integer(c_int32_t), intent(in)    :: col    !< Colour.

   call ui_dl_add_triangle_filled(l, px + hx, py - hy, px + hx, py + hy, px, py, col)
   endsubroutine arrow_left

   subroutine arrow_right(l, px, py, hx, hy, col)
   !< `RenderArrowPointingAt(..., ImGuiDir_Right, ...)`: a triangle whose tip is the point.
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: px, py !< Tip [pixels].
   real(c_float),      intent(in)    :: hx, hy !< Half size.
   integer(c_int32_t), intent(in)    :: col    !< Colour.

   call ui_dl_add_triangle_filled(l, px - hx, py + hy, px - hx, py - hy, px, py, col)
   endsubroutine arrow_right

   ! geometry (imgui.cpp's helpers)

   pure subroutine im_rotate(v, cos_a, sin_a, r)
   !< `ImRotate(v, cos_a, sin_a)`.
   real(c_float), intent(in)  :: v(2)  !< Vector.
   real(c_float), intent(in)  :: cos_a !< Cosine.
   real(c_float), intent(in)  :: sin_a !< Sine.
   real(c_float), intent(out) :: r(2)  !< Rotated.

   r(1) = v(1) * cos_a - v(2) * sin_a
   r(2) = v(1) * sin_a + v(2) * cos_a
   endsubroutine im_rotate

   pure function triangle_contains_point(a, b, c, p) result(inside)
   !< `ImTriangleContainsPoint`.
   real(c_float), intent(in) :: a(2), b(2), c(2) !< Corners.
   real(c_float), intent(in) :: p(2)             !< Point.
   logical                   :: inside           !< Inside.
   logical                   :: b1, b2, b3       !< Sides.

   b1 = ((p(1) - b(1)) * (a(2) - b(2)) - (p(2) - b(2)) * (a(1) - b(1))) < 0.0_c_float
   b2 = ((p(1) - c(1)) * (b(2) - c(2)) - (p(2) - c(2)) * (b(1) - c(1))) < 0.0_c_float
   b3 = ((p(1) - a(1)) * (c(2) - a(2)) - (p(2) - a(2)) * (c(1) - a(1))) < 0.0_c_float
   inside = (b1 .eqv. b2) .and. (b2 .eqv. b3)
   endfunction triangle_contains_point

   pure subroutine triangle_barycentric_coords(a, b, c, p, out_u, out_v, out_w)
   !< `ImTriangleBarycentricCoords`.
   real(c_float), intent(in)  :: a(2), b(2), c(2) !< Corners.
   real(c_float), intent(in)  :: p(2)             !< Point.
   real(c_float), intent(out) :: out_u, out_v, out_w !< Coordinates.
   real(c_float)              :: v0(2), v1(2), v2(2) !< Edges.
   real(c_float)              :: denom            !< Denominator.

   v0 = b - a
   v1 = c - a
   v2 = p - a
   denom = v0(1) * v1(2) - v1(1) * v0(2)
   out_v = (v2(1) * v1(2) - v1(1) * v2(2)) / denom
   out_w = (v0(1) * v2(2) - v2(1) * v0(2)) / denom
   out_u = 1.0_c_float - out_v - out_w
   endsubroutine triangle_barycentric_coords

   pure subroutine line_closest_point(a, b, p, r)
   !< `ImLineClosestPoint`.
   real(c_float), intent(in)  :: a(2), b(2) !< Segment.
   real(c_float), intent(in)  :: p(2)       !< Point.
   real(c_float), intent(out) :: r(2)       !< Closest point.
   real(c_float)              :: ap(2), ab(2) !< Vectors.
   real(c_float)              :: dot, len2  !< Projection, squared length.

   ap = p - a
   ab = b - a
   dot = ap(1) * ab(1) + ap(2) * ab(2)
   if (dot < 0.0_c_float) then
      r = a
      return
   endif
   len2 = ab(1) * ab(1) + ab(2) * ab(2)
   if (dot > len2) then
      r = b
      return
   endif
   r(1) = a(1) + ab(1) * dot / len2
   r(2) = a(2) + ab(2) * dot / len2
   endsubroutine line_closest_point

   pure subroutine triangle_closest_point(a, b, c, p, r)
   !< `ImTriangleClosestPoint`.
   real(c_float), intent(in)  :: a(2), b(2), c(2) !< Corners.
   real(c_float), intent(in)  :: p(2)             !< Point.
   real(c_float), intent(out) :: r(2)             !< Closest point.
   real(c_float)              :: pab(2), pbc(2), pca(2) !< Projections.
   real(c_float)              :: dab, dbc, dca, m !< Squared distances, least.

   call line_closest_point(a, b, p, pab)
   call line_closest_point(b, c, p, pbc)
   call line_closest_point(c, a, p, pca)
   dab = (p(1) - pab(1)) * (p(1) - pab(1)) + (p(2) - pab(2)) * (p(2) - pab(2))
   dbc = (p(1) - pbc(1)) * (p(1) - pbc(1)) + (p(2) - pbc(2)) * (p(2) - pbc(2))
   dca = (p(1) - pca(1)) * (p(1) - pca(1)) + (p(2) - pca(2)) * (p(2) - pca(2))
   m = im_min(dab, im_min(dbc, dca))
   if (m == dab) then
      r = pab
   elseif (m == dbc) then
      r = pbc
   else
      r = pca
   endif
   endsubroutine triangle_closest_point
endmodule figure_ui_widgets_color
