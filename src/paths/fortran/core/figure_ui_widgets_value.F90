!< figure_ui_widgets_value, the core's value widgets: sliders and drags of `S32`, `S64`, `Float` and `Double` values.
module figure_ui_widgets_value
!< figure_ui_widgets_value, the core's value widgets: sliders and drags of `S32`, `S64`, `Float` and `Double` values.
!<
!< szaghi/figure#15 P19, Implementation B of the core, over figure_ui_layout, figure_ui_render and figure_ui_scalar:
!< Dear ImGui 1.93's imgui_widgets.cpp value widgets, laid out, activated, driven by the mouse and drawn as Dear ImGui
!< does, its arithmetic in `real(c_float)` in the same order:
!<
!< - `ui_slider_scalar` (`SliderScalar`), `ui_slider_scalar_n` (`SliderScalarN`), `ui_vslider_scalar`
!<   (`VSliderScalar`), generic over the data type, the value's kind: `int32` (`S32`), `int64` (`S64`), `real32`
!<   (`Float`), `real64` (`Double`); the typed forms `ui_slider_float`, `ui_slider_float2`/`3`/`4`, `ui_slider_int`,
!<   `ui_slider_int2`/`3`/`4`, `ui_slider_angle`, `ui_vslider_float`, `ui_vslider_int`;
!< - `ui_drag_scalar` (`DragScalar`), `ui_drag_scalar_n` (`DragScalarN`), generic as the sliders; the typed forms
!<   `ui_drag_float`, `ui_drag_float2`/`3`/`4`, `ui_drag_int`, `ui_drag_int2`/`3`/`4`, `ui_drag_float_range2`,
!<   `ui_drag_int_range2`; `ui_drag_scalar_marked` (`SetNextItemColorMarker` then `DragScalar`, `S32` or `Float`, the
!<   bounds and format given: `ColorEdit4`'s rows, figure_ui_widgets_color).
!<
!< Each widget hashes its label (`GetID`), measures it, lays out its frame (the item width, or the given size of a
!< vertical slider) and its label after it (`ItemSize`, `ItemAdd` with `ImGuiItemFlags_Inputable` unless `NoInput`),
!< tests the hover (`ItemHoverable`), and on a click (a double click too on a drag) takes the left button
!< (`SetKeyOwner`), keeps the value's bytes (`ActiveIdValueOnActivation`; a vertical slider does not, as Dear ImGui's),
!< becomes the active item and the focused one and focuses its window (`SetActiveID`, `SetFocusID`, `FocusWindow`).
!< It draws its frame in the `FrameBg`, `FrameBgHovered` or `FrameBgActive` colour (the navigation cursor first; a
!< horizontal widget's border apart, after the R/G/B/A marker of a `ColorMarkers` component), then runs its behaviour:
!< the active item is released when the left button is up, a right button released over it while active cancels it
!< (the value's bytes back, the item released: `ShortcutsForCancel`'s mouse part), else the slider's value follows the
!< mouse (figure_ui_scalar's `ui_slider_behavior`, the grab's click offset kept in the context) and the drag's moves by
!< the mouse's delta past half the drag threshold (`ui_drag_behavior`, its accumulator kept in the context), read-only
!< (`ReadOnly`, or the item flag `ImGuiItemFlags_ReadOnly`) leaving the value as it is. An edit marks the item edited
!< (`MarkItemEdited`: `IsItemEdited`, `IsItemDeactivatedAfterEdit`). A slider then draws its grab (`SliderGrab`, or
!< `SliderGrabActive` while active, `GrabRounding`), and every widget the value printed with its format (`DataTypeFormatString`,
!< figure_ui_scalar_format; `-` in the `TextDisabled` colour for an `ImGuiItemFlags_MixedValue` item) centred in its
!< frame (a vertical slider's at the top, below the frame padding), and its label (up to `##`) after the frame.
!< The multi-component forms group the components (`BeginGroup`), push the label's ID and each component's index,
!< split the item width (`PushMultiItemsWidths`) and put the label (`TextEx`) after the last one; the range drags
!< bound each end by the other, read-only where the two bounds meet.
!<
!< The format defaults to the data type's (`%d`, `%lld`, `%.3f`, `%f`; `%.0f deg` for `ui_slider_angle`); a drag
!< without bounds (`ui_drag_scalar`'s optional `v_min`, `v_max` absent, Dear ImGui's `NULL`) is bounded by the data
!< type's extremes, while the typed drags' bounds default to 0 as Dear ImGui's (no clamp unless `ClampZeroRange`).
!<
!< The text input (P20, `TempInputText`, `TempInputScalar`): Ctrl+click on a slider or a drag, or a double click on a
!< drag (not on a vertical slider, nor with `NoInput`), takes the left button, keeps the value's bytes and turns the
!< widget into a text field over its frame (figure_ui_widgets_text's `InputTextEx` with `TempInput`: the widget's ID,
!< no item of its own, the whole text selected, the context's `temp_input_id` set) holding the value printed with its
!< format's conversion alone (`ImParseFormatTrimDecorations`; the data type's `%d`-like format without one) and blanks
!< trimmed. The field stays while it is active (or its text was just deactivated: `TempInputIsActive`); its text is
!< read back (`DataTypeApplyFromText`, figure_ui_scalar_format) when Enter validates it or it is deactivated (Escape
!< reverts it: nothing changes), live only with the item flag `ImGuiItemFlags_LiveEditOnInputScalar`; a slider
!< clamps the value read to its range with `ClampOnInput` (`AlwaysClamp`), a drag also when its bounds are in order
!< (`TempInputIsClampEnabled`: equal ones at 0 need `ClampZeroRange`); the item is marked edited when the value's
!< bits changed. A drag without bounds (`NULL` in Dear ImGui, the data type's extremes here) clamps a typed infinity
!< to the largest finite value with `ClampOnInput`, where Dear ImGui's does not clamp.
!<
!< The keyboard's paths (P23): activated by the keyboard (`NavActivateId`: Space tweaks by the arrows, which the widget
!< then owns; Enter, or Tab to a slider or a drag, opens its text input), released by the activation key again, Escape
!< cancelling the edit (`ShortcutsForCancel`).
!<
!< Not modelled: `io.ConfigDragClickToInputText` (false by default); the gamepad; the log output
!< (`LogSetNextTextDecoration`).
use, intrinsic :: iso_c_binding, only : c_float, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_cimgui_enums, only : ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_FrameBg, ImGuiCol_FrameBgHovered,     &
                                ImGuiCol_FrameBgActive, ImGuiCol_SliderGrab, ImGuiCol_SliderGrabActive,             &
                                ImGuiItemFlags_MixedValue, ImGuiKey_MouseLeft, ImGuiKey_MouseRight,                 &
                                ImGuiItemFlags_AllowDuplicateId, ImGuiItemFlags_LiveEditOnInputText,                &
                                ImGuiItemFlags_LiveEditOnInputScalar, ImGuiInputTextFlags_AutoSelectAll
use figure_cimgui_core_enums, only : ImGuiItemFlags_ReadOnly, ImGuiItemFlags_Inputable, ImGuiItemFlags_NoMarkEdited
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect_filled
use figure_ui_io, only : io_mouse_pos_valid
use figure_ui_layout, only : ui_begin_group, ui_end_group, ui_calc_item_width, ui_pop_item_width, &
                             ui_push_multi_items_widths, ui_same_line, ui_text_item
use figure_ui_render, only : ui_color_u32, ui_render_frame, ui_render_frame_border, ui_render_nav_cursor, &
                             ui_render_rect_filled_in_range_h, ui_render_text, ui_render_text_clipped
use figure_ui_scalar, only : ui_drag_behavior, ui_drag_input, ui_drag_state, ui_slider_behavior, ui_slider_input, &
                             ui_slider_state, UI_SLIDER_FLAGS_NO_INPUT, UI_SLIDER_FLAGS_READ_ONLY, UI_SLIDER_FLAGS_VERTICAL, &
                             UI_SLIDER_FLAGS_CLAMP_ON_INPUT, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE
use figure_ui_scalar_format, only : ui_data_type_format_string, UI_PRINT_FORMAT_S32, UI_PRINT_FORMAT_S64, &
                                    UI_PRINT_FORMAT_FLOAT, UI_PRINT_FORMAT_DOUBLE, UI_DATA_TYPE_S32, UI_DATA_TYPE_S64, &
                                    UI_DATA_TYPE_FLOAT, UI_DATA_TYPE_DOUBLE, ui_parse_format_trim_decorations, &
                                    ui_data_type_print_format, ui_data_type_format_bits, &
                                    ui_data_type_apply_from_text_bits, ui_data_type_compare_bits, ui_data_type_clamp_bits
use figure_ui_widgets_text, only : ui_input_text_ex, ui_input_text_state_active, UI_ITF_TEMP_INPUT, &
                                   UI_ITF_LOCALIZE_DECIMAL_POINT
use figure_ui_keys, only : ui_shortcut, ui_is_key_down_ex
use figure_ui_nav, only : ui_get_nav_tweak_pressed_amount
use figure_cimgui_enums, only : ImGuiKey_Escape, ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiDir_Left, ImGuiDir_Right, ImGuiDir_Up, &
                                ImGuiDir_Down

implicit none
private
public :: ui_slider_scalar, ui_slider_scalar_n, ui_vslider_scalar
public :: ui_slider_float, ui_slider_float2, ui_slider_float3, ui_slider_float4
public :: ui_slider_int, ui_slider_int2, ui_slider_int3, ui_slider_int4, ui_slider_angle, ui_vslider_float, ui_vslider_int
public :: ui_drag_scalar, ui_drag_scalar_n
public :: ui_drag_float, ui_drag_float2, ui_drag_float3, ui_drag_float4
public :: ui_drag_int, ui_drag_int2, ui_drag_int3, ui_drag_int4, ui_drag_float_range2, ui_drag_int_range2
public :: ui_drag_scalar_marked
public :: UI_SLIDER_FLAGS_COLOR_MARKERS, UI_DEFAULT_RGBA_COLOR_MARKERS

integer(int32),   parameter :: UI_SLIDER_FLAGS_COLOR_MARKERS = 4096_int32 !< `ImGuiSliderFlags_ColorMarkers`.
integer(int32),   parameter :: MODE_SLIDER = 1_int32                      !< A horizontal slider.
integer(int32),   parameter :: MODE_DRAG = 2_int32                        !< A drag.
integer(int32),   parameter :: MODE_VSLIDER = 3_int32                     !< A vertical slider.
integer(int32),   parameter :: VALUE_LEN = 63_int32                       !< `value_buf[64]`, its NUL apart.
integer(int64),   parameter :: LO32 = 4294967295_int64                    !< The low 32 bits.
integer(int64),   parameter :: HI32 = -4294967296_int64                   !< The high 32 bits.
real(c_float),    parameter :: DRAG_MOUSE_THRESHOLD_FACTOR = 0.5_c_float  !< `DRAG_MOUSE_THRESHOLD_FACTOR`.
real(real32),     parameter :: IM_PI = 3.14159265358979323846_real32      !< `IM_PI` (a float).
real(real32),     parameter :: TWO_PI = 2.0_real32 * IM_PI                !< `2 * IM_PI`, as C folds it.
character(len=*), parameter :: MIXED_VALUE_LABEL = '-'                    !< `g.MixedValueLabel`.
character(len=*), parameter :: ANGLE_FORMAT = '%.0f deg'                  !< `SliderAngle`'s default format.
integer(c_int32_t), parameter :: UI_DEFAULT_RGBA_COLOR_MARKERS(4) = &
   [-15461136_c_int32_t, -15405036_c_int32_t, -1043436_c_int32_t, -7566196_c_int32_t] !< `GDefaultRgbaColorMarkers` (R, G, B, A).

interface ui_slider_scalar
   !< `SliderScalar(label, data_type, p_data, p_min, p_max, format, flags)`: a slider; true when the value changed.
   module procedure slider_scalar_i32, slider_scalar_i64, slider_scalar_r32, slider_scalar_r64
endinterface ui_slider_scalar

interface ui_slider_scalar_n
   !< `SliderScalarN`: a slider per component, on a line, the label after them; true when a value changed.
   module procedure slider_scalar_n_i32, slider_scalar_n_i64, slider_scalar_n_r32, slider_scalar_n_r64
endinterface ui_slider_scalar_n

interface ui_vslider_scalar
   !< `VSliderScalar(label, size, data_type, p_data, p_min, p_max, format, flags)`: a vertical slider of a size.
   module procedure vslider_scalar_i32, vslider_scalar_i64, vslider_scalar_r32, vslider_scalar_r64
endinterface ui_vslider_scalar

interface ui_drag_scalar
   !< `DragScalar(label, data_type, p_data, v_speed, p_min, p_max, format, flags)`: a drag; true when the value changed.
   module procedure drag_scalar_i32, drag_scalar_i64, drag_scalar_r32, drag_scalar_r64
endinterface ui_drag_scalar

interface ui_drag_scalar_marked
   !< `SetNextItemColorMarker(marker)` then `DragScalar(label, data_type, p_data, v_speed, p_min, p_max, format, flags)`
   !< of an `S32` or a `Float` value, its bounds and format given: the frame's component marker in the colour `marker`
   !< (0: none), as `ColorEdit4`'s rows draw it.
   module procedure drag_impl_i32, drag_impl_r32
endinterface ui_drag_scalar_marked

interface ui_drag_scalar_n
   !< `DragScalarN`: a drag per component, on a line, the label after them; true when a value changed.
   module procedure drag_scalar_n_i32, drag_scalar_n_i64, drag_scalar_n_r32, drag_scalar_n_r64
endinterface ui_drag_scalar_n

contains
   ! the widgets' common steps

   subroutine item_begin(ctx, label, mode, flags, size, bits, nbytes, w, id, fb, ls, n, hovered, ok, temp)
   !< The widget's start: its ID, label size, frame and item (`ItemSize`, `ItemAdd`), hover, and activation on a click
   !< (a double click too on a drag): the left button owned, the value's bytes kept, the item active and focused; or
   !< its text input (`temp`: already active, `TempInputIsActive`, or opened by Ctrl+click or a drag's double click,
   !< unless `NoInput` or a vertical slider).
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(in)    :: mode    !< `MODE_SLIDER`, `MODE_DRAG` or `MODE_VSLIDER`.
   integer(int32),   intent(in)    :: flags   !< Slider flags.
   real(c_float),    intent(in)    :: size(2) !< A vertical slider's frame size [pixels].
   integer(int64),   intent(in)    :: bits    !< The value's bytes (`value_bits_*`).
   integer(int32),   intent(in)    :: nbytes  !< Their number (4 or 8; 0: not kept).
   integer(int32),   intent(out)   :: w       !< Window.
   integer(int32),   intent(out)   :: id      !< ID.
   real(c_float),    intent(out)   :: fb(4)   !< Frame.
   real(c_float),    intent(out)   :: ls(2)   !< Label size.
   integer(int32),   intent(out)   :: n       !< Label shown.
   logical,          intent(out)   :: hovered !< Frame hovered.
   logical,          intent(out)   :: ok      !< The item is to be drawn.
   logical,          intent(out)   :: temp    !< The widget is its text input this frame (`TempInputScalar`).
   real(c_float)                   :: iw      !< Item width.
   real(c_float)                   :: cp(2)   !< Cursor.
   real(c_float)                   :: tb(4)   !< Whole item.
   integer(int32)                  :: extra   !< Item flags added.
   logical                         :: clicked !< Clicked (left).
   logical                         :: dclick  !< Double-clicked (left, a drag).
   logical                         :: allowed !< The text input allowed.
   logical                         :: nav     !< Activated by the keyboard (`NavActivateId`, P23).

   ok = .false.
   temp = .false.
   hovered = .false.
   id = 0_int32
   n = 0_int32
   fb = 0.0_c_float
   ls = 0.0_c_float
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_window_get_id(ctx%windows(w), label)
   iw = 0.0_c_float
   if (mode /= MODE_VSLIDER) iw = ui_calc_item_width(ctx)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   cp = ctx%windows(w)%cursor_pos
   if (mode == MODE_VSLIDER) then
      fb = [cp(1), cp(2), cp(1) + size(1), cp(2) + size(2)]
   else
      fb = [cp(1), cp(2), cp(1) + iw, cp(2) + (ls(2) + ctx%style%frame_padding(2) * 2.0_c_float)]
   endif
   tb = fb
   if (ls(1) > 0.0_c_float) tb(3) = fb(3) + (ctx%style%item_inner_spacing(1) + ls(1))
   call ui_item_size(ctx, tb(3) - tb(1), tb(4) - tb(2), ctx%style%frame_padding(2))
   if (mode == MODE_VSLIDER) then
      if (.not. ui_item_add(ctx, fb, id)) return
   else
      extra = 0_int32
      if (iand(flags, UI_SLIDER_FLAGS_NO_INPUT) == 0_int32) extra = ImGuiItemFlags_Inputable
      if (.not. ui_item_add(ctx, tb, id, extra, fb)) return
   endif
   ok = .true.
   hovered = ui_item_hoverable(ctx, fb, id, (ctx%last_item_flags)) ! a copy: the hover's tooltip can set it
   allowed = mode /= MODE_VSLIDER .and. iand(flags, UI_SLIDER_FLAGS_NO_INPUT) == 0_int32
   if (allowed) temp = temp_input_is_active(ctx, id)
   if (temp) return
   clicked = .false.
   if (hovered) clicked = ui_is_mouse_clicked(ctx, 0_int32, .false., id)
   dclick = .false.
   if (hovered .and. mode == MODE_DRAG) dclick = ctx%io%mouse_clicked_count(0) == 2_int32 .and. &
                                                 ui_test_key_owner(ctx, ui_key_slot(ImGuiKey_MouseLeft), id)
   nav = ctx%nav_activate_id == id ! P23: activated by the keyboard (Enter: its text input)
   if (.not. (clicked .or. dclick .or. nav)) return
   if (clicked .or. dclick) call ui_set_key_owner(ctx, ui_key_slot(ImGuiKey_MouseLeft), id)
   temp = allowed .and. ((clicked .and. ctx%io%key_ctrl) .or. dclick .or. &
                         (nav .and. iand(ctx%nav_activate_flags, UI_ACTIVATE_PREFER_INPUT) /= 0_int32))
   if (nbytes == 4_int32) then
      ctx%active_id_value_on_activation = ior(iand(ctx%active_id_value_on_activation, HI32), bits)
   elseif (nbytes == 8_int32) then
      ctx%active_id_value_on_activation = bits
   endif
   if (temp) return
   call ui_set_active_id(ctx, id, w)
   call ui_set_focus_id(ctx, id, w)
   call ui_focus_window(ctx, w)
   if (mode == MODE_VSLIDER) then ! the arrows of its axis are the widget's (P23)
      ctx%active_id_using_nav_dir_mask = ior(ctx%active_id_using_nav_dir_mask, &
                                             ior(ishft(1_int32, ImGuiDir_Up), ishft(1_int32, ImGuiDir_Down)))
   elseif (mode == MODE_DRAG) then
      ctx%active_id_using_nav_dir_mask = ior(ishft(1_int32, ImGuiDir_Left), ishft(1_int32, ImGuiDir_Right))
   else
      ctx%active_id_using_nav_dir_mask = ior(ctx%active_id_using_nav_dir_mask, &
                                             ior(ishft(1_int32, ImGuiDir_Left), ishft(1_int32, ImGuiDir_Right)))
   endif
   endsubroutine item_begin

   pure function temp_input_is_active(ctx, id) result(yes)
   !< `TempInputIsActive(id)`: the widget is its text input (active as such, or its text just deactivated).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< ID.
   logical                      :: yes !< Active.

   yes = (ctx%temp_input_id == id .and. ctx%active_id == id) .or. ctx%input_text_deactivated%id == id
   endfunction temp_input_is_active

   function temp_input_text(ctx, bb, id, label, buf, flags) result(changed)
   !< `TempInputText(bb, id, label, buf, buf_size, flags)`: a text field over the widget's frame, the widget's item
   !< (`InputTextEx` with `TempInput`: no item added), taking the active ID on its first frame.
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(c_float),    intent(in)    :: bb(4)   !< The widget's frame.
   integer(int32),   intent(in)    :: id      !< The widget's ID.
   character(len=*), intent(in)    :: label   !< The widget's label.
   character(len=*), intent(inout) :: buf     !< Text (a C buffer: to its first NUL).
   integer(int32),   intent(in)    :: flags   !< `ImGuiInputTextFlags`.
   logical                         :: changed !< The text was validated or applied.
   real(c_float)                   :: back(2) !< Cursor kept.
   integer(int32)                  :: w       !< Window.
   logical                         :: is_active, is_deactivated !< Already the text input; its text just deactivated.

   is_deactivated = ctx%input_text_deactivated%id == id
   is_active = ctx%temp_input_id == id
   if (.not. is_active .and. .not. is_deactivated) call ui_clear_active_id(ctx)
   w = ctx%current_window
   back = ctx%windows(w)%cursor_pos
   ctx%windows(w)%cursor_pos = bb(1:2)
   ctx%last_item_flags = ior(ctx%last_item_flags, ImGuiItemFlags_AllowDuplicateId)
   changed = ui_input_text_ex(ctx, label, buf=buf, size_x=bb(3) - bb(1), size_y=bb(4) - bb(2), &
                              flags=ior(ior(flags, UI_ITF_TEMP_INPUT), ImGuiInputTextFlags_AutoSelectAll))
   call ui_keep_alive_id(ctx, id)
   if (.not. is_active .and. .not. is_deactivated) ctx%temp_input_id = ctx%active_id
   if (is_active .and. ctx%active_id /= id) ctx%temp_input_id = 0_int32
   ctx%windows(w)%cursor_pos = back
   endfunction temp_input_text

   function temp_input_scalar(ctx, bb, id, label, data_type, bits, format, clamp, lo, hi) result(changed)
   !< `TempInputScalar(bb, id, label, data_type, p_data, format, p_clamp_min, p_clamp_max)`: the value printed with its
   !< format's conversion (`%d`-like without one) into a 32-byte text, edited in place; on Enter or deactivation read
   !< back (`DataTypeApplyFromText`, the operators of Dear ImGui's not being read), clamped when asked (the bounds
   !< swapped if reversed); the item marked edited when the value's bits changed.
   type(ui_context), intent(inout) :: ctx       !< Context.
   real(c_float),    intent(in)    :: bb(4)     !< The widget's frame.
   integer(int32),   intent(in)    :: id        !< The widget's ID.
   character(len=*), intent(in)    :: label     !< The widget's label.
   integer(int32),   intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64),   intent(inout) :: bits      !< The value's bits.
   character(len=*), intent(in)    :: format    !< The widget's format.
   logical,          intent(in)    :: clamp     !< Clamped to the bounds.
   integer(int64),   intent(in)    :: lo, hi    !< Bounds' bits.
   logical                         :: changed   !< The value changed.
   character(len=31)               :: data      !< `data_buf[32]`, its NUL apart.
   character(len=32)               :: buf       !< The field's text, NUL-terminated.
   character(len=4)                :: dflt      !< The data type's format.
   integer(int64)                  :: backup    !< The value's bits before.
   integer(int64)                  :: a, b      !< Bounds' bits (swapped if reversed).
   integer(int32)                  :: first, last, n, i, j !< Format's conversion, text length, its trimmed ends.
   logical                         :: edited    !< `DataTypeApplyFromText`'s result (unused, as Dear ImGui's).

   changed = .false.
   call ui_parse_format_trim_decorations(format, 32_int32, first, last)
   if (last < first) then
      dflt = ui_data_type_print_format(data_type)
      call ui_data_type_format_bits(data, n, data_type, bits, trim(dflt))
   else
      call ui_data_type_format_bits(data, n, data_type, bits, format(first:last))
   endif
   i = 1_int32 ! ImStrTrimBlanks
   do while (i <= n)
      if (data(i:i) /= ' ' .and. data(i:i) /= achar(9)) exit
      i = i + 1_int32
   enddo
   j = n
   do while (j >= i)
      if (data(j:j) /= ' ' .and. data(j:j) /= achar(9)) exit
      j = j - 1_int32
   enddo
   buf = repeat(achar(0), len(buf))
   if (j >= i) buf(1:j - i + 1_int32) = data(i:j)
   ctx%last_item_flags = ior(ctx%last_item_flags, ImGuiItemFlags_NoMarkEdited)
   if (iand(ctx%last_item_flags, ImGuiItemFlags_LiveEditOnInputScalar) /= 0_int32) then
      ctx%last_item_flags = ior(ctx%last_item_flags, ImGuiItemFlags_LiveEditOnInputText)
   else
      ctx%last_item_flags = iand(ctx%last_item_flags, not(ImGuiItemFlags_LiveEditOnInputText))
   endif
   if (.not. temp_input_text(ctx, bb, id, label, buf, &
                             ior(ImGuiInputTextFlags_AutoSelectAll, UI_ITF_LOCALIZE_DECIMAL_POINT))) return
   backup = bits
   if (last < first) then
      call ui_data_type_apply_from_text_bits(buf, data_type, bits, trim(dflt), edited)
   else
      call ui_data_type_apply_from_text_bits(buf, data_type, bits, format(first:last), edited)
   endif
   if (clamp) then
      a = lo
      b = hi
      if (ui_data_type_compare_bits(data_type, a, b) > 0_int32) then
         a = hi
         b = lo
      endif
      call ui_data_type_clamp_bits(data_type, bits, a, b, .true., .true.)
   endif
   ctx%last_item_flags = iand(ctx%last_item_flags, not(ImGuiItemFlags_NoMarkEdited))
   changed = bits /= backup
   if (is_mixed(ctx)) then
      if (ui_input_text_state_active(ctx, ctx%last_item_id)) then
         if (iand(ctx%last_item_flags, ImGuiItemFlags_LiveEditOnInputScalar) /= 0_int32) then
            changed = changed .or. ctx%input_text_state%edited_this_frame .or. ctx%input_text_state%validated_this_frame
         else
            changed = changed .or. ctx%input_text_state%validated_this_frame
         endif
      endif
   endif
   if (changed) call ui_mark_item_edited(ctx, id)
   endfunction temp_input_scalar

   pure function drag_clamp_enabled(flags, data_type, lo, hi) result(yes)
   !< `TempInputIsClampEnabled(flags, data_type, p_min, p_max)` of a drag with both bounds: `ClampOnInput` and the
   !< bounds in order, or equal and not zero (zero too with `ClampZeroRange`).
   integer(int32), intent(in) :: flags     !< Slider flags.
   integer(int32), intent(in) :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64), intent(in) :: lo, hi    !< Bounds' bits.
   logical                    :: yes       !< Clamped.
   integer(int32)             :: dir       !< Their order.

   yes = .false.
   if (iand(flags, UI_SLIDER_FLAGS_CLAMP_ON_INPUT) == 0_int32) return
   dir = ui_data_type_compare_bits(data_type, lo, hi)
   if (dir < 0_int32) then
      yes = .true.
   elseif (dir == 0_int32) then
      yes = ui_data_type_compare_bits(data_type, lo, 0_int64) /= 0_int32
      if (.not. yes) yes = iand(flags, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE) /= 0_int32
   endif
   endfunction drag_clamp_enabled

   subroutine draw_frame(ctx, mode, id, fb, hovered, marker)
   !< The frame: the navigation cursor, the fill in the frame colour of the state; a vertical slider's with its border,
   !< a horizontal widget's then its component marker (`ColorMarkers`) and its border.
   type(ui_context),   intent(inout) :: ctx     !< Context.
   integer(int32),     intent(in)    :: mode    !< `MODE_SLIDER`, `MODE_DRAG` or `MODE_VSLIDER`.
   integer(int32),     intent(in)    :: id      !< ID.
   real(c_float),      intent(in)    :: fb(4)   !< Frame.
   logical,            intent(in)    :: hovered !< Hovered.
   integer(c_int32_t), intent(in)    :: marker  !< Component marker colour (0: none).
   integer(c_int32_t)                :: col     !< Fill colour.

   if (ctx%active_id == id) then
      col = ui_color_u32(ctx, ImGuiCol_FrameBgActive)
   elseif (hovered) then
      col = ui_color_u32(ctx, ImGuiCol_FrameBgHovered)
   else
      col = ui_color_u32(ctx, ImGuiCol_FrameBg)
   endif
   call ui_render_nav_cursor(ctx, fb, id)
   if (mode == MODE_VSLIDER) then
      call ui_render_frame(ctx, fb(1), fb(2), fb(3), fb(4), col, .true., ctx%style%frame_rounding)
      return
   endif
   call ui_render_frame(ctx, fb(1), fb(2), fb(3), fb(4), col, .false., ctx%style%frame_rounding)
   if (marker /= 0_c_int32_t .and. ctx%style%color_marker_size > 0.0_c_float) then
      if (fb(1) + 1.0_c_float < fb(3)) &
         call ui_render_rect_filled_in_range_h(ctx, fb, color_alpha(ctx, marker), fb(1), &
                                               im_min(fb(1) + ctx%style%color_marker_size, fb(3)), ctx%style%frame_rounding)
   endif
   call ui_render_frame_border(ctx, fb(1), fb(2), fb(3), fb(4), ctx%style%frame_rounding)
   endsubroutine draw_frame

   pure function color_alpha(ctx, col) result(c)
   !< `GetColorU32(ImU32 col)`: a packed colour, its alpha times the style's alpha (unchanged at full alpha).
   type(ui_context),   intent(in) :: ctx !< Context.
   integer(c_int32_t), intent(in) :: col !< Packed colour.
   integer(c_int32_t)             :: c   !< Result.
   integer(int64)                 :: u   !< Unsigned colour.
   integer(int64)                 :: a   !< Alpha byte.

   c = col
   if (ctx%style%alpha >= 1.0_c_float) return
   u = iand(int(col, int64), LO32)
   a = int(real(ishft(u, -24), c_float) * ctx%style%alpha, int64)
   u = ior(iand(u, 16777215_int64), ishft(a, 24))
   if (u > 2147483647_int64) u = u - 4294967296_int64
   c = int(u, c_int32_t)
   endfunction color_alpha

   function behavior_cancel(ctx, id, slider) result(cancel)
   !< `SliderBehavior`'s and `DragBehavior`'s start on the active item: released with the left button up, or by the
   !< activation key pressed again when active by the keyboard (P23); Escape or a right button released over it
   !< (`ShortcutsForCancel`: the button then owned) cancels the edit.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: id       !< ID.
   logical,          intent(in)    :: slider   !< A slider (its keyboard steps reset on activation).
   logical                         :: cancel   !< Cancel: the value's bytes back, the item released.
   logical                         :: keyboard !< Active by the keyboard.
   logical                         :: esc      !< Escape pressed through the item's route.

   cancel = .false.
   if (ctx%active_id /= id) return
   keyboard = ctx%active_id_source == UI_INPUT_SOURCE_KEYBOARD .or. ctx%active_id_source == UI_INPUT_SOURCE_GAMEPAD
   if (ctx%active_id_source == UI_SOURCE_MOUSE .and. .not. ctx%io%mouse_down(0)) then
      call ui_clear_active_id(ctx)
   elseif (keyboard) then ! P23: a slider's keyboard steps reset on activation; the activation key again releases it
      if (slider .and. ctx%active_id_is_just_activated) then
         ctx%slider_current_accum = 0.0_c_float
         ctx%slider_current_accum_dirty = .false.
      endif
      if (ctx%nav_activate_pressed_id == id .and. .not. ctx%active_id_is_just_activated) call ui_clear_active_id(ctx)
   endif
   esc = ui_shortcut(ctx, int(ImGuiKey_Escape, int32), 0_int32, id) ! ShortcutsForCancel: Escape (P23), the right button
   if (ui_is_mouse_released(ctx, 1_int32, id)) then
      call ui_set_key_owner(ctx, ui_key_slot(ImGuiKey_MouseRight), id)
      cancel = ctx%active_id == id
   endif
   if (esc) cancel = ctx%active_id == id
   endfunction behavior_cancel

   function slider_input(ctx, id) result(input)
   !< What `SliderBehaviorT` reads from the context.
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: id    !< ID.
   type(ui_slider_input)        :: input !< Input.

   input%active = ctx%active_id == id .and. ctx%active_id_source == UI_SOURCE_MOUSE
   input%just_activated = ctx%active_id_is_just_activated
   input%mouse_pos = ctx%io%mouse_pos
   input%grab_min_size = ctx%style%grab_min_size
   input%log_slider_deadzone = ctx%style%log_slider_deadzone
   input%keyboard = ctx%active_id == id .and. (ctx%active_id_source == UI_INPUT_SOURCE_KEYBOARD .or. & ! P23
                                               ctx%active_id_source == UI_INPUT_SOURCE_GAMEPAD)
   if (input%keyboard) call nav_tweak(ctx, input%nav_amount, input%tweak_slow, input%tweak_fast)
   endfunction slider_input

   function drag_input(ctx) result(input)
   !< What `DragBehaviorT` reads from the context.
   type(ui_context), intent(in) :: ctx   !< Context.
   type(ui_drag_input)          :: input !< Input.

   input%mouse_delta = ctx%io%mouse_delta
   input%dragging = ctx%active_id_source == UI_SOURCE_MOUSE .and. &
                    io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2)) .and. &
                    ui_is_mouse_drag_past_threshold(ctx, 0_int32, ctx%io%mouse_drag_threshold * DRAG_MOUSE_THRESHOLD_FACTOR)
   input%key_alt = ctx%io%key_alt
   input%key_shift = ctx%io%key_shift
   input%just_activated = ctx%active_id_is_just_activated
   input%speed_default_ratio = ctx%drag_speed_default_ratio
   input%keyboard = ctx%active_id_source == UI_INPUT_SOURCE_KEYBOARD .or. ctx%active_id_source == UI_INPUT_SOURCE_GAMEPAD
   if (input%keyboard) call nav_tweak(ctx, input%nav_amount, input%tweak_slow, input%tweak_fast) ! P23
   endfunction drag_input

   subroutine nav_tweak(ctx, amount, slow, fast)
   !< The keyboard's tweak of an active slider or drag (P23): the arrows' presses on both axes
   !< (`GetNavTweakPressedAmount`), the slow and fast keys (`ImGuiKey_NavKeyboardTweakSlow`: Ctrl, `_Fast`: Shift).
   type(ui_context), intent(in)  :: ctx       !< Context.
   real(c_float),    intent(out) :: amount(2) !< Presses on x and on y.
   logical,          intent(out) :: slow      !< Slower.
   logical,          intent(out) :: fast      !< Faster.

   amount(1) = ui_get_nav_tweak_pressed_amount(ctx, 0_int32)
   amount(2) = ui_get_nav_tweak_pressed_amount(ctx, 1_int32)
   slow = ui_is_key_down_ex(ctx, int(ImGuiMod_Ctrl, int32))
   fast = ui_is_key_down_ex(ctx, int(ImGuiMod_Shift, int32))
   endsubroutine nav_tweak

   pure function read_only(ctx, flags) result(f)
   !< The slider flags with `ReadOnly` added for an `ImGuiItemFlags_ReadOnly` item.
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: flags !< Slider flags.
   integer(int32)               :: f     !< Flags.

   f = flags
   if (iand(ctx%last_item_flags, ImGuiItemFlags_ReadOnly) /= 0_int32) f = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   endfunction read_only

   pure function is_mixed(ctx) result(mixed)
   !< The last item shows a mixed value (`ImGuiItemFlags_MixedValue`).
   type(ui_context), intent(in) :: ctx   !< Context.
   logical                      :: mixed !< Mixed.

   mixed = iand(ctx%last_item_flags, ImGuiItemFlags_MixedValue) /= 0_int32
   endfunction is_mixed

   subroutine draw_value(ctx, mode, w, id, fb, grab, text, label, n, ls, changed)
   !< The widget's end: the edit marked, a slider's grab, the value's text in the frame, the label after it.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: mode    !< `MODE_SLIDER`, `MODE_DRAG` or `MODE_VSLIDER`.
   integer(int32),   intent(in)    :: w       !< Window.
   integer(int32),   intent(in)    :: id      !< ID.
   real(c_float),    intent(in)    :: fb(4)   !< Frame.
   real(c_float),    intent(in)    :: grab(4) !< A slider's grab.
   character(len=*), intent(in)    :: text    !< The value's text.
   character(len=*), intent(in)    :: label   !< Label.
   integer(int32),   intent(in)    :: n       !< Label shown.
   real(c_float),    intent(in)    :: ls(2)   !< Label size.
   logical,          intent(in)    :: changed !< The value changed.
   integer(c_int32_t)              :: col     !< Grab colour.
   real(c_float)                   :: kept(4) !< The `Text` colour kept.
   logical                         :: drawn   !< The grab has a size.
   logical                         :: mixed   !< A mixed value.

   if (changed) call ui_mark_item_edited(ctx, id)
   if (mode /= MODE_DRAG) then
      if (mode == MODE_VSLIDER) then
         drawn = grab(4) > grab(2)
      else
         drawn = grab(3) > grab(1)
      endif
      if (drawn) then
         if (ctx%active_id == id) then
            col = ui_color_u32(ctx, ImGuiCol_SliderGrabActive)
         else
            col = ui_color_u32(ctx, ImGuiCol_SliderGrab)
         endif
         call ui_dl_add_rect_filled(ctx%windows(ctx%windows(w)%dl_window)%draw_list, grab(1), grab(2), grab(3), grab(4), &
                                    col, ctx%style%grab_rounding, 0_int32)
      endif
   endif
   mixed = is_mixed(ctx)
   if (mixed) then
      kept = ctx%style%colors(:, ImGuiCol_Text)
      ctx%style%colors(:, ImGuiCol_Text) = ctx%style%colors(:, ImGuiCol_TextDisabled)
   endif
   if (mode == MODE_VSLIDER) then
      call ui_render_text_clipped(ctx, [fb(1), fb(2) + ctx%style%frame_padding(2)], fb(3:4), text, &
                                  align=[0.5_c_float, 0.0_c_float])
   else
      call ui_render_text_clipped(ctx, fb(1:2), fb(3:4), text, align=[0.5_c_float, 0.5_c_float])
   endif
   if (mixed) ctx%style%colors(:, ImGuiCol_Text) = kept
   if (ls(1) > 0.0_c_float) call ui_render_text(ctx, fb(3) + ctx%style%item_inner_spacing(1), &
                                                fb(2) + ctx%style%frame_padding(2), label(1:n), .false.)
   if (ctx%test_engine_hook_items) then ! G3 H8: a slider's or a drag's text input allowed (`NoInput` off), inputable
      if (mode /= MODE_VSLIDER .and. iand(ctx%last_item_flags, ImGuiItemFlags_Inputable) /= 0_int32) then
         call ctx%item_info_hook(ctx, id, label, ior(ctx%last_item_status, UI_ISF_INPUTABLE))
      else
         call ctx%item_info_hook(ctx, id, label, ctx%last_item_status)
      endif
   endif
   endsubroutine draw_value

   subroutine group_begin(ctx, label, components)
   !< `SliderScalarN`'s and `DragScalarN`'s start: a group, the label's ID, the item width split.
   type(ui_context), intent(inout) :: ctx        !< Context.
   character(len=*), intent(in)    :: label      !< Label.
   integer(int32),   intent(in)    :: components !< Components.

   call ui_begin_group(ctx)
   call ui_push_id(ctx, label)
   call ui_push_multi_items_widths(ctx, components, ui_calc_item_width(ctx))
   endsubroutine group_begin

   subroutine component_begin(ctx, i, flags, marker)
   !< A component's start: its index's ID, on the line after the previous one; its marker colour.
   type(ui_context),   intent(inout) :: ctx    !< Context.
   integer(int32),     intent(in)    :: i      !< Component, 1-based.
   integer(int32),     intent(in)    :: flags  !< Slider flags.
   integer(c_int32_t), intent(out)   :: marker !< Marker colour (0: none).

   call ui_push_id_int(ctx, i - 1_int32)
   if (i > 1_int32) call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
   marker = 0_c_int32_t
   if (iand(flags, UI_SLIDER_FLAGS_COLOR_MARKERS) /= 0_int32) marker = UI_DEFAULT_RGBA_COLOR_MARKERS(min(i, 4_int32))
   endsubroutine component_begin

   subroutine component_end(ctx)
   !< A component's end: its ID and width popped.
   type(ui_context), intent(inout) :: ctx !< Context.

   call ui_pop_id(ctx)
   call ui_pop_item_width(ctx)
   endsubroutine component_end

   subroutine group_end(ctx, label)
   !< `SliderScalarN`'s and `DragScalarN`'s end: the label (if shown) after the components, the group closed.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: label !< Label.
   integer(int32)                  :: n     !< Label shown.

   call ui_pop_id(ctx)
   n = ui_find_rendered_text_end(label)
   if (n > 0_int32) then
      call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
      call ui_text_item(ctx, label(1:n))
   endif
   call ui_end_group(ctx)
   endsubroutine group_end

   ! the value's bytes

   pure function value_bits_i32(v) result(b)
   !< An `S32`'s 4 bytes (the low 32 bits).
   integer(int32), intent(in) :: v !< Value.
   integer(int64)             :: b !< Bytes.

   b = iand(int(v, int64), LO32)
   endfunction value_bits_i32

   pure function value_bits_i64(v) result(b)
   !< An `S64`'s 8 bytes.
   integer(int64), intent(in) :: v !< Value.
   integer(int64)             :: b !< Bytes.

   b = v
   endfunction value_bits_i64

   pure function value_bits_r32(v) result(b)
   !< A `Float`'s 4 bytes (the low 32 bits).
   real(real32), intent(in) :: v !< Value.
   integer(int64)           :: b !< Bytes.

   b = iand(int(transfer(v, 0_int32), int64), LO32)
   endfunction value_bits_r32

   pure function value_bits_r64(v) result(b)
   !< A `Double`'s 8 bytes.
   real(real64), intent(in) :: v !< Value.
   integer(int64)           :: b !< Bytes.

   b = transfer(v, 0_int64)
   endfunction value_bits_r64

   pure function low_int32(b) result(i)
   !< The low 32 bits of bytes as an `int32`.
   integer(int64), intent(in) :: b !< Bytes.
   integer(int32)             :: i !< Value.
   integer(int64)             :: u !< Low bits, unsigned.

   u = iand(b, LO32)
   if (u > 2147483647_int64) u = u - 4294967296_int64
   i = int(u, int32)
   endfunction low_int32

   pure subroutine set_bits_i32(b, v)
   !< An `S32` from its bits.
   integer(int64), intent(in)  :: b !< Bits.
   integer(int32), intent(out) :: v !< Value.

   v = low_int32(b)
   endsubroutine set_bits_i32

   pure subroutine set_bits_i64(b, v)
   !< An `S64` from its bits.
   integer(int64), intent(in)  :: b !< Bits.
   integer(int64), intent(out) :: v !< Value.

   v = b
   endsubroutine set_bits_i64

   pure subroutine set_bits_r32(b, v)
   !< A `Float` from its bits.
   integer(int64), intent(in)  :: b !< Bits.
   real(real32),   intent(out) :: v !< Value.

   v = transfer(low_int32(b), 0.0_real32)
   endsubroutine set_bits_r32

   pure subroutine set_bits_r64(b, v)
   !< A `Double` from its bits.
   integer(int64), intent(in)  :: b !< Bits.
   real(real64),   intent(out) :: v !< Value.

   v = transfer(b, 0.0_real64)
   endsubroutine set_bits_r64

   subroutine cancel_i32(ctx, v, changed)
   !< The edit cancelled: the value's bytes on activation back (`memcpy`), changed if they differ, the item released.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(inout) :: v       !< Value.
   logical,          intent(out)   :: changed !< The value changed.

   changed = value_bits_i32(v) /= iand(ctx%active_id_value_on_activation, LO32)
   v = low_int32(ctx%active_id_value_on_activation)
   call ui_clear_active_id(ctx)
   endsubroutine cancel_i32

   subroutine cancel_i64(ctx, v, changed)
   !< The edit cancelled: the value's bytes on activation back (`memcpy`), changed if they differ, the item released.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int64),   intent(inout) :: v       !< Value.
   logical,          intent(out)   :: changed !< The value changed.

   changed = v /= ctx%active_id_value_on_activation
   v = ctx%active_id_value_on_activation
   call ui_clear_active_id(ctx)
   endsubroutine cancel_i64

   subroutine cancel_r32(ctx, v, changed)
   !< The edit cancelled: the value's bytes on activation back (`memcpy`), changed if they differ, the item released.
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(real32),     intent(inout) :: v       !< Value.
   logical,          intent(out)   :: changed !< The value changed.

   changed = value_bits_r32(v) /= iand(ctx%active_id_value_on_activation, LO32)
   v = transfer(low_int32(ctx%active_id_value_on_activation), 0.0_real32)
   call ui_clear_active_id(ctx)
   endsubroutine cancel_r32

   subroutine cancel_r64(ctx, v, changed)
   !< The edit cancelled: the value's bytes on activation back (`memcpy`), changed if they differ, the item released.
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(real64),     intent(inout) :: v       !< Value.
   logical,          intent(out)   :: changed !< The value changed.

   changed = value_bits_r64(v) /= ctx%active_id_value_on_activation
   v = transfer(ctx%active_id_value_on_activation, 0.0_real64)
   call ui_clear_active_id(ctx)
   endsubroutine cancel_r64

   ! `S32` (`int32`)

   function slider_impl_i32(ctx, label, v, v_min, v_max, format, flags, mode, size, marker) result(changed)
   !< `SliderScalar` (`VSliderScalar` for `MODE_VSLIDER`) of an `S32` (`int32`) value, its format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   integer(int32)    , intent(inout) :: v        !< Value.
   integer(int32)    , intent(in)    :: v_min    !< Range start.
   integer(int32)    , intent(in)    :: v_max    !< Range end.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(int32),     intent(in)    :: mode     !< `MODE_SLIDER` or `MODE_VSLIDER`.
   real(c_float),      intent(in)    :: size(2)  !< A vertical slider's size [pixels].
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_slider_state)             :: state    !< The grab's click offset.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: grab(4)  !< Grab.
   integer(int32)                    :: w, id, n, nb, f, nbytes !< Window, ID, label shown, text length, flags, bytes kept.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   nbytes = 4_int32
   if (mode == MODE_VSLIDER) nbytes = 0_int32
   call item_begin(ctx, label, mode, flags, size, value_bits_i32(v), nbytes, w, id, fb, ls, n, hovered, ok, temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped by `ClampOnInput` alone
      bits = value_bits_i32(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_S32, bits, format, &
                                  iand(flags, UI_SLIDER_FLAGS_CLAMP_ON_INPUT) /= 0_int32, value_bits_i32(v_min), &
                                  value_bits_i32(v_max))
      call set_bits_i32(bits, v)
      return
   endif
   call draw_frame(ctx, mode, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (mode == MODE_VSLIDER) f = ior(f, UI_SLIDER_FLAGS_VERTICAL)
   grab = 0.0_c_float
   if (behavior_cancel(ctx, id, .true.)) then
      call cancel_i32(ctx, v, changed)
   else
      state%grab_click_offset = ctx%slider_grab_click_offset
      state%accum = ctx%slider_current_accum ! P23
      state%accum_dirty = ctx%slider_current_accum_dirty
      call ui_slider_behavior(fb, v, v_min, v_max, format, f, slider_input(ctx, id), state, grab, changed)
      ctx%slider_grab_click_offset = state%grab_click_offset
      ctx%slider_current_accum = state%accum ! P23
      ctx%slider_current_accum_dirty = state%accum_dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, mode, w, id, fb, grab, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction slider_impl_i32

   function drag_impl_i32(ctx, label, v, v_speed, v_min, v_max, format, flags, marker) result(changed)
   !< `DragScalar` of an `S32` (`int32`) value, its bounds and format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   integer(int32)    , intent(inout) :: v        !< Value.
   real(c_float),      intent(in)    :: v_speed  !< Speed [units per pixel] (0: the range over 100).
   integer(int32)    , intent(in)    :: v_min    !< Lower bound.
   integer(int32)    , intent(in)    :: v_max    !< Upper bound.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_drag_state)               :: state    !< The accumulator.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: size(2)  !< (Unused.)
   integer(int32)                    :: w, id, n, nb, f !< Window, ID, label shown, text length, flags.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   size = 0.0_c_float
   call item_begin(ctx, label, MODE_DRAG, flags, size, value_bits_i32(v), 4_int32, w, id, fb, ls, n, hovered, ok, &
                   temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped as `TempInputIsClampEnabled` says
      bits = value_bits_i32(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_S32, bits, format, &
                                  drag_clamp_enabled(flags, UI_DATA_TYPE_S32, value_bits_i32(v_min), value_bits_i32(v_max)), &
                                  value_bits_i32(v_min), value_bits_i32(v_max))
      call set_bits_i32(bits, v)
      return
   endif
   call draw_frame(ctx, MODE_DRAG, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (behavior_cancel(ctx, id, .false.)) then
      call cancel_i32(ctx, v, changed)
   elseif (ctx%active_id == id .and. iand(f, UI_SLIDER_FLAGS_READ_ONLY) == 0_int32) then
      state%accum = ctx%drag_current_accum
      state%dirty = ctx%drag_current_accum_dirty
      call ui_drag_behavior(v, v_speed, v_min, v_max, format, f, drag_input(ctx), state, changed)
      ctx%drag_current_accum = state%accum
      ctx%drag_current_accum_dirty = state%dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, MODE_DRAG, w, id, fb, fb, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction drag_impl_i32

   function slider_scalar_i32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `S32` (`int32`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32)  , intent(inout)        :: v       !< Value.
   integer(int32)  , intent(in)           :: v_min   !< Range start.
   integer(int32)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   real(c_float)                          :: size(2) !< (Unused.)
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   size = 0.0_c_float
   if (present(format)) then
      changed = slider_impl_i32(ctx, label, v, v_min, v_max, format, f, MODE_SLIDER, size, 0_c_int32_t)
   else
      changed = slider_impl_i32(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_S32, f, MODE_SLIDER, size, 0_c_int32_t)
   endif
   endfunction slider_scalar_i32

   function vslider_scalar_i32(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
   !< `VSliderScalar` of an `S32` (`int32`) value: a vertical slider of a size, up is more.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(c_float),    intent(in)           :: size_x  !< Width [pixels].
   real(c_float),    intent(in)           :: size_y  !< Height [pixels].
   integer(int32)  , intent(inout)        :: v       !< Value.
   integer(int32)  , intent(in)           :: v_min   !< Range start (bottom).
   integer(int32)  , intent(in)           :: v_max   !< Range end (top).
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = slider_impl_i32(ctx, label, v, v_min, v_max, format, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   else
      changed = slider_impl_i32(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_S32, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   endif
   endfunction vslider_scalar_i32

   function slider_scalar_n_i32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `S32` (`int32`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32)  , intent(inout)        :: v(:)    !< Values.
   integer(int32)  , intent(in)           :: v_min   !< Range start.
   integer(int32)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   real(c_float)                          :: sz(2)   !< (Unused.)
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   sz = 0.0_c_float
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (slider_impl_i32(ctx, '', v(i), v_min, v_max, format, f, MODE_SLIDER, sz, marker)) changed = .true.
      else
         if (slider_impl_i32(ctx, '', v(i), v_min, v_max, UI_PRINT_FORMAT_S32, f, MODE_SLIDER, sz, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction slider_scalar_n_i32

   function drag_scalar_i32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalar` of an `S32` (`int32`) value (without a bound: the data type's extreme, Dear ImGui's `NULL`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32)  , intent(inout)        :: v       !< Value.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   integer(int32)  , intent(in), optional :: v_min   !< Lower bound.
   integer(int32)  , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   integer(int32)                         :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(int32)                         :: f       !< Flags.

   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0_int32) - 1_int32
   if (present(v_min)) lo = v_min
   hi = huge(0_int32)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = drag_impl_i32(ctx, label, v, sp, lo, hi, format, f, 0_c_int32_t)
   else
      changed = drag_impl_i32(ctx, label, v, sp, lo, hi, UI_PRINT_FORMAT_S32, f, 0_c_int32_t)
   endif
   endfunction drag_scalar_i32

   function drag_scalar_n_i32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalarN` of `S32` (`int32`) values: a drag per component (without a bound: the data type's extreme).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32)  , intent(inout)        :: v(:)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   integer(int32)  , intent(in), optional :: v_min   !< Lower bound.
   integer(int32)  , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   integer(int32)                         :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0_int32) - 1_int32
   if (present(v_min)) lo = v_min
   hi = huge(0_int32)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (drag_impl_i32(ctx, '', v(i), sp, lo, hi, format, f, marker)) changed = .true.
      else
         if (drag_impl_i32(ctx, '', v(i), sp, lo, hi, UI_PRINT_FORMAT_S32, f, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction drag_scalar_n_i32

   ! `S64` (`int64`)

   function slider_impl_i64(ctx, label, v, v_min, v_max, format, flags, mode, size, marker) result(changed)
   !< `SliderScalar` (`VSliderScalar` for `MODE_VSLIDER`) of an `S64` (`int64`) value, its format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   integer(int64)    , intent(inout) :: v        !< Value.
   integer(int64)    , intent(in)    :: v_min    !< Range start.
   integer(int64)    , intent(in)    :: v_max    !< Range end.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(int32),     intent(in)    :: mode     !< `MODE_SLIDER` or `MODE_VSLIDER`.
   real(c_float),      intent(in)    :: size(2)  !< A vertical slider's size [pixels].
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_slider_state)             :: state    !< The grab's click offset.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: grab(4)  !< Grab.
   integer(int32)                    :: w, id, n, nb, f, nbytes !< Window, ID, label shown, text length, flags, bytes kept.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   nbytes = 8_int32
   if (mode == MODE_VSLIDER) nbytes = 0_int32
   call item_begin(ctx, label, mode, flags, size, value_bits_i64(v), nbytes, w, id, fb, ls, n, hovered, ok, temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped by `ClampOnInput` alone
      bits = value_bits_i64(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_S64, bits, format, &
                                  iand(flags, UI_SLIDER_FLAGS_CLAMP_ON_INPUT) /= 0_int32, value_bits_i64(v_min), &
                                  value_bits_i64(v_max))
      call set_bits_i64(bits, v)
      return
   endif
   call draw_frame(ctx, mode, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (mode == MODE_VSLIDER) f = ior(f, UI_SLIDER_FLAGS_VERTICAL)
   grab = 0.0_c_float
   if (behavior_cancel(ctx, id, .true.)) then
      call cancel_i64(ctx, v, changed)
   else
      state%grab_click_offset = ctx%slider_grab_click_offset
      state%accum = ctx%slider_current_accum ! P23
      state%accum_dirty = ctx%slider_current_accum_dirty
      call ui_slider_behavior(fb, v, v_min, v_max, format, f, slider_input(ctx, id), state, grab, changed)
      ctx%slider_grab_click_offset = state%grab_click_offset
      ctx%slider_current_accum = state%accum ! P23
      ctx%slider_current_accum_dirty = state%accum_dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, mode, w, id, fb, grab, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction slider_impl_i64

   function drag_impl_i64(ctx, label, v, v_speed, v_min, v_max, format, flags, marker) result(changed)
   !< `DragScalar` of an `S64` (`int64`) value, its bounds and format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   integer(int64)    , intent(inout) :: v        !< Value.
   real(c_float),      intent(in)    :: v_speed  !< Speed [units per pixel] (0: the range over 100).
   integer(int64)    , intent(in)    :: v_min    !< Lower bound.
   integer(int64)    , intent(in)    :: v_max    !< Upper bound.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_drag_state)               :: state    !< The accumulator.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: size(2)  !< (Unused.)
   integer(int32)                    :: w, id, n, nb, f !< Window, ID, label shown, text length, flags.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   size = 0.0_c_float
   call item_begin(ctx, label, MODE_DRAG, flags, size, value_bits_i64(v), 8_int32, w, id, fb, ls, n, hovered, ok, &
                   temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped as `TempInputIsClampEnabled` says
      bits = value_bits_i64(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_S64, bits, format, &
                                  drag_clamp_enabled(flags, UI_DATA_TYPE_S64, value_bits_i64(v_min), value_bits_i64(v_max)), &
                                  value_bits_i64(v_min), value_bits_i64(v_max))
      call set_bits_i64(bits, v)
      return
   endif
   call draw_frame(ctx, MODE_DRAG, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (behavior_cancel(ctx, id, .false.)) then
      call cancel_i64(ctx, v, changed)
   elseif (ctx%active_id == id .and. iand(f, UI_SLIDER_FLAGS_READ_ONLY) == 0_int32) then
      state%accum = ctx%drag_current_accum
      state%dirty = ctx%drag_current_accum_dirty
      call ui_drag_behavior(v, v_speed, v_min, v_max, format, f, drag_input(ctx), state, changed)
      ctx%drag_current_accum = state%accum
      ctx%drag_current_accum_dirty = state%dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, MODE_DRAG, w, id, fb, fb, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction drag_impl_i64

   function slider_scalar_i64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `S64` (`int64`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int64)  , intent(inout)        :: v       !< Value.
   integer(int64)  , intent(in)           :: v_min   !< Range start.
   integer(int64)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   real(c_float)                          :: size(2) !< (Unused.)
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   size = 0.0_c_float
   if (present(format)) then
      changed = slider_impl_i64(ctx, label, v, v_min, v_max, format, f, MODE_SLIDER, size, 0_c_int32_t)
   else
      changed = slider_impl_i64(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_S64, f, MODE_SLIDER, size, 0_c_int32_t)
   endif
   endfunction slider_scalar_i64

   function vslider_scalar_i64(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
   !< `VSliderScalar` of an `S64` (`int64`) value: a vertical slider of a size, up is more.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(c_float),    intent(in)           :: size_x  !< Width [pixels].
   real(c_float),    intent(in)           :: size_y  !< Height [pixels].
   integer(int64)  , intent(inout)        :: v       !< Value.
   integer(int64)  , intent(in)           :: v_min   !< Range start (bottom).
   integer(int64)  , intent(in)           :: v_max   !< Range end (top).
   character(len=*), intent(in), optional :: format  !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = slider_impl_i64(ctx, label, v, v_min, v_max, format, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   else
      changed = slider_impl_i64(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_S64, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   endif
   endfunction vslider_scalar_i64

   function slider_scalar_n_i64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `S64` (`int64`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int64)  , intent(inout)        :: v(:)    !< Values.
   integer(int64)  , intent(in)           :: v_min   !< Range start.
   integer(int64)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   real(c_float)                          :: sz(2)   !< (Unused.)
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   sz = 0.0_c_float
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (slider_impl_i64(ctx, '', v(i), v_min, v_max, format, f, MODE_SLIDER, sz, marker)) changed = .true.
      else
         if (slider_impl_i64(ctx, '', v(i), v_min, v_max, UI_PRINT_FORMAT_S64, f, MODE_SLIDER, sz, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction slider_scalar_n_i64

   function drag_scalar_i64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalar` of an `S64` (`int64`) value (without a bound: the data type's extreme, Dear ImGui's `NULL`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int64)  , intent(inout)        :: v       !< Value.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   integer(int64)  , intent(in), optional :: v_min   !< Lower bound.
   integer(int64)  , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   integer(int64)                         :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(int32)                         :: f       !< Flags.

   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0_int64) - 1_int64
   if (present(v_min)) lo = v_min
   hi = huge(0_int64)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = drag_impl_i64(ctx, label, v, sp, lo, hi, format, f, 0_c_int32_t)
   else
      changed = drag_impl_i64(ctx, label, v, sp, lo, hi, UI_PRINT_FORMAT_S64, f, 0_c_int32_t)
   endif
   endfunction drag_scalar_i64

   function drag_scalar_n_i64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalarN` of `S64` (`int64`) values: a drag per component (without a bound: the data type's extreme).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int64)  , intent(inout)        :: v(:)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   integer(int64)  , intent(in), optional :: v_min   !< Lower bound.
   integer(int64)  , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   integer(int64)                         :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0_int64) - 1_int64
   if (present(v_min)) lo = v_min
   hi = huge(0_int64)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (drag_impl_i64(ctx, '', v(i), sp, lo, hi, format, f, marker)) changed = .true.
      else
         if (drag_impl_i64(ctx, '', v(i), sp, lo, hi, UI_PRINT_FORMAT_S64, f, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction drag_scalar_n_i64

   ! `Float` (`real32`)

   function slider_impl_r32(ctx, label, v, v_min, v_max, format, flags, mode, size, marker) result(changed)
   !< `SliderScalar` (`VSliderScalar` for `MODE_VSLIDER`) of an `Float` (`real32`) value, its format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   real(real32)      , intent(inout) :: v        !< Value.
   real(real32)      , intent(in)    :: v_min    !< Range start.
   real(real32)      , intent(in)    :: v_max    !< Range end.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(int32),     intent(in)    :: mode     !< `MODE_SLIDER` or `MODE_VSLIDER`.
   real(c_float),      intent(in)    :: size(2)  !< A vertical slider's size [pixels].
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_slider_state)             :: state    !< The grab's click offset.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: grab(4)  !< Grab.
   integer(int32)                    :: w, id, n, nb, f, nbytes !< Window, ID, label shown, text length, flags, bytes kept.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   nbytes = 4_int32
   if (mode == MODE_VSLIDER) nbytes = 0_int32
   call item_begin(ctx, label, mode, flags, size, value_bits_r32(v), nbytes, w, id, fb, ls, n, hovered, ok, temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped by `ClampOnInput` alone
      bits = value_bits_r32(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_FLOAT, bits, format, &
                                  iand(flags, UI_SLIDER_FLAGS_CLAMP_ON_INPUT) /= 0_int32, value_bits_r32(v_min), &
                                  value_bits_r32(v_max))
      call set_bits_r32(bits, v)
      return
   endif
   call draw_frame(ctx, mode, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (mode == MODE_VSLIDER) f = ior(f, UI_SLIDER_FLAGS_VERTICAL)
   grab = 0.0_c_float
   if (behavior_cancel(ctx, id, .true.)) then
      call cancel_r32(ctx, v, changed)
   else
      state%grab_click_offset = ctx%slider_grab_click_offset
      state%accum = ctx%slider_current_accum ! P23
      state%accum_dirty = ctx%slider_current_accum_dirty
      call ui_slider_behavior(fb, v, v_min, v_max, format, f, slider_input(ctx, id), state, grab, changed)
      ctx%slider_grab_click_offset = state%grab_click_offset
      ctx%slider_current_accum = state%accum ! P23
      ctx%slider_current_accum_dirty = state%accum_dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, mode, w, id, fb, grab, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction slider_impl_r32

   function drag_impl_r32(ctx, label, v, v_speed, v_min, v_max, format, flags, marker) result(changed)
   !< `DragScalar` of an `Float` (`real32`) value, its bounds and format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   real(real32)      , intent(inout) :: v        !< Value.
   real(c_float),      intent(in)    :: v_speed  !< Speed [units per pixel] (0: the range over 100).
   real(real32)      , intent(in)    :: v_min    !< Lower bound.
   real(real32)      , intent(in)    :: v_max    !< Upper bound.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_drag_state)               :: state    !< The accumulator.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: size(2)  !< (Unused.)
   integer(int32)                    :: w, id, n, nb, f !< Window, ID, label shown, text length, flags.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   size = 0.0_c_float
   call item_begin(ctx, label, MODE_DRAG, flags, size, value_bits_r32(v), 4_int32, w, id, fb, ls, n, hovered, ok, &
                   temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped as `TempInputIsClampEnabled` says
      bits = value_bits_r32(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_FLOAT, bits, format, &
                                  drag_clamp_enabled(flags, UI_DATA_TYPE_FLOAT, value_bits_r32(v_min), value_bits_r32(v_max)), &
                                  value_bits_r32(v_min), value_bits_r32(v_max))
      call set_bits_r32(bits, v)
      return
   endif
   call draw_frame(ctx, MODE_DRAG, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (behavior_cancel(ctx, id, .false.)) then
      call cancel_r32(ctx, v, changed)
   elseif (ctx%active_id == id .and. iand(f, UI_SLIDER_FLAGS_READ_ONLY) == 0_int32) then
      state%accum = ctx%drag_current_accum
      state%dirty = ctx%drag_current_accum_dirty
      call ui_drag_behavior(v, v_speed, v_min, v_max, format, f, drag_input(ctx), state, changed)
      ctx%drag_current_accum = state%accum
      ctx%drag_current_accum_dirty = state%dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, MODE_DRAG, w, id, fb, fb, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction drag_impl_r32

   function slider_scalar_r32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `Float` (`real32`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real32)    , intent(inout)        :: v       !< Value.
   real(real32)    , intent(in)           :: v_min   !< Range start.
   real(real32)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   real(c_float)                          :: size(2) !< (Unused.)
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   size = 0.0_c_float
   if (present(format)) then
      changed = slider_impl_r32(ctx, label, v, v_min, v_max, format, f, MODE_SLIDER, size, 0_c_int32_t)
   else
      changed = slider_impl_r32(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_FLOAT, f, MODE_SLIDER, size, 0_c_int32_t)
   endif
   endfunction slider_scalar_r32

   function vslider_scalar_r32(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
   !< `VSliderScalar` of an `Float` (`real32`) value: a vertical slider of a size, up is more.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(c_float),    intent(in)           :: size_x  !< Width [pixels].
   real(c_float),    intent(in)           :: size_y  !< Height [pixels].
   real(real32)    , intent(inout)        :: v       !< Value.
   real(real32)    , intent(in)           :: v_min   !< Range start (bottom).
   real(real32)    , intent(in)           :: v_max   !< Range end (top).
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = slider_impl_r32(ctx, label, v, v_min, v_max, format, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   else
      changed = slider_impl_r32(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_FLOAT, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   endif
   endfunction vslider_scalar_r32

   function slider_scalar_n_r32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `Float` (`real32`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real32)    , intent(inout)        :: v(:)    !< Values.
   real(real32)    , intent(in)           :: v_min   !< Range start.
   real(real32)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   real(c_float)                          :: sz(2)   !< (Unused.)
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   sz = 0.0_c_float
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (slider_impl_r32(ctx, '', v(i), v_min, v_max, format, f, MODE_SLIDER, sz, marker)) changed = .true.
      else
         if (slider_impl_r32(ctx, '', v(i), v_min, v_max, UI_PRINT_FORMAT_FLOAT, f, MODE_SLIDER, sz, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction slider_scalar_n_r32

   function drag_scalar_r32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalar` of an `Float` (`real32`) value (without a bound: the data type's extreme, Dear ImGui's `NULL`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real32)    , intent(inout)        :: v       !< Value.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   real(real32)    , intent(in), optional :: v_min   !< Lower bound.
   real(real32)    , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   real(real32)                           :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(int32)                         :: f       !< Flags.

   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0.0_real32)
   if (present(v_min)) lo = v_min
   hi = huge(0.0_real32)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = drag_impl_r32(ctx, label, v, sp, lo, hi, format, f, 0_c_int32_t)
   else
      changed = drag_impl_r32(ctx, label, v, sp, lo, hi, UI_PRINT_FORMAT_FLOAT, f, 0_c_int32_t)
   endif
   endfunction drag_scalar_r32

   function drag_scalar_n_r32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalarN` of `Float` (`real32`) values: a drag per component (without a bound: the data type's extreme).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real32)    , intent(inout)        :: v(:)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   real(real32)    , intent(in), optional :: v_min   !< Lower bound.
   real(real32)    , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   real(real32)                           :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0.0_real32)
   if (present(v_min)) lo = v_min
   hi = huge(0.0_real32)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (drag_impl_r32(ctx, '', v(i), sp, lo, hi, format, f, marker)) changed = .true.
      else
         if (drag_impl_r32(ctx, '', v(i), sp, lo, hi, UI_PRINT_FORMAT_FLOAT, f, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction drag_scalar_n_r32

   ! `Double` (`real64`)

   function slider_impl_r64(ctx, label, v, v_min, v_max, format, flags, mode, size, marker) result(changed)
   !< `SliderScalar` (`VSliderScalar` for `MODE_VSLIDER`) of an `Double` (`real64`) value, its format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   real(real64)      , intent(inout) :: v        !< Value.
   real(real64)      , intent(in)    :: v_min    !< Range start.
   real(real64)      , intent(in)    :: v_max    !< Range end.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(int32),     intent(in)    :: mode     !< `MODE_SLIDER` or `MODE_VSLIDER`.
   real(c_float),      intent(in)    :: size(2)  !< A vertical slider's size [pixels].
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_slider_state)             :: state    !< The grab's click offset.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: grab(4)  !< Grab.
   integer(int32)                    :: w, id, n, nb, f, nbytes !< Window, ID, label shown, text length, flags, bytes kept.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   nbytes = 8_int32
   if (mode == MODE_VSLIDER) nbytes = 0_int32
   call item_begin(ctx, label, mode, flags, size, value_bits_r64(v), nbytes, w, id, fb, ls, n, hovered, ok, temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped by `ClampOnInput` alone
      bits = value_bits_r64(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_DOUBLE, bits, format, &
                                  iand(flags, UI_SLIDER_FLAGS_CLAMP_ON_INPUT) /= 0_int32, value_bits_r64(v_min), &
                                  value_bits_r64(v_max))
      call set_bits_r64(bits, v)
      return
   endif
   call draw_frame(ctx, mode, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (mode == MODE_VSLIDER) f = ior(f, UI_SLIDER_FLAGS_VERTICAL)
   grab = 0.0_c_float
   if (behavior_cancel(ctx, id, .true.)) then
      call cancel_r64(ctx, v, changed)
   else
      state%grab_click_offset = ctx%slider_grab_click_offset
      state%accum = ctx%slider_current_accum ! P23
      state%accum_dirty = ctx%slider_current_accum_dirty
      call ui_slider_behavior(fb, v, v_min, v_max, format, f, slider_input(ctx, id), state, grab, changed)
      ctx%slider_grab_click_offset = state%grab_click_offset
      ctx%slider_current_accum = state%accum ! P23
      ctx%slider_current_accum_dirty = state%accum_dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, mode, w, id, fb, grab, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction slider_impl_r64

   function drag_impl_r64(ctx, label, v, v_speed, v_min, v_max, format, flags, marker) result(changed)
   !< `DragScalar` of an `Double` (`real64`) value, its bounds and format given.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   character(len=*),   intent(in)    :: label    !< Label.
   real(real64)      , intent(inout) :: v        !< Value.
   real(c_float),      intent(in)    :: v_speed  !< Speed [units per pixel] (0: the range over 100).
   real(real64)      , intent(in)    :: v_min    !< Lower bound.
   real(real64)      , intent(in)    :: v_max    !< Upper bound.
   character(len=*),   intent(in)    :: format   !< printf format.
   integer(int32),     intent(in)    :: flags    !< Slider flags.
   integer(c_int32_t), intent(in)    :: marker   !< Component marker colour (0: none).
   logical                           :: changed  !< The value changed.
   character(len=VALUE_LEN)          :: buf      !< The value's text.
   type(ui_drag_state)               :: state    !< The accumulator.
   real(c_float)                     :: fb(4)    !< Frame.
   real(c_float)                     :: ls(2)    !< Label size.
   real(c_float)                     :: size(2)  !< (Unused.)
   integer(int32)                    :: w, id, n, nb, f !< Window, ID, label shown, text length, flags.
   logical                           :: hovered, ok, temp !< Hovered, drawn, the text input.
   integer(int64)                    :: bits     !< The value's bits (the text input).

   changed = .false.
   size = 0.0_c_float
   call item_begin(ctx, label, MODE_DRAG, flags, size, value_bits_r64(v), 8_int32, w, id, fb, ls, n, hovered, ok, &
                   temp)
   if (.not. ok) return
   if (temp) then ! the text input, clamped as `TempInputIsClampEnabled` says
      bits = value_bits_r64(v)
      changed = temp_input_scalar(ctx, fb, id, label, UI_DATA_TYPE_DOUBLE, bits, format, &
                                  drag_clamp_enabled(flags, UI_DATA_TYPE_DOUBLE, value_bits_r64(v_min), value_bits_r64(v_max)), &
                                  value_bits_r64(v_min), value_bits_r64(v_max))
      call set_bits_r64(bits, v)
      return
   endif
   call draw_frame(ctx, MODE_DRAG, id, fb, hovered, marker)
   f = read_only(ctx, flags)
   if (behavior_cancel(ctx, id, .false.)) then
      call cancel_r64(ctx, v, changed)
   elseif (ctx%active_id == id .and. iand(f, UI_SLIDER_FLAGS_READ_ONLY) == 0_int32) then
      state%accum = ctx%drag_current_accum
      state%dirty = ctx%drag_current_accum_dirty
      call ui_drag_behavior(v, v_speed, v_min, v_max, format, f, drag_input(ctx), state, changed)
      ctx%drag_current_accum = state%accum
      ctx%drag_current_accum_dirty = state%dirty
   endif
   if (is_mixed(ctx)) then
      call ui_data_type_format_string(buf, nb, v, MIXED_VALUE_LABEL)
   else
      call ui_data_type_format_string(buf, nb, v, format)
   endif
   call draw_value(ctx, MODE_DRAG, w, id, fb, fb, buf(1:min(nb, VALUE_LEN)), label, n, ls, changed)
   endfunction drag_impl_r64

   function slider_scalar_r64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `Double` (`real64`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real64)    , intent(inout)        :: v       !< Value.
   real(real64)    , intent(in)           :: v_min   !< Range start.
   real(real64)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   real(c_float)                          :: size(2) !< (Unused.)
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   size = 0.0_c_float
   if (present(format)) then
      changed = slider_impl_r64(ctx, label, v, v_min, v_max, format, f, MODE_SLIDER, size, 0_c_int32_t)
   else
      changed = slider_impl_r64(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_DOUBLE, f, MODE_SLIDER, size, 0_c_int32_t)
   endif
   endfunction slider_scalar_r64

   function vslider_scalar_r64(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
   !< `VSliderScalar` of an `Double` (`real64`) value: a vertical slider of a size, up is more.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(c_float),    intent(in)           :: size_x  !< Width [pixels].
   real(c_float),    intent(in)           :: size_y  !< Height [pixels].
   real(real64)    , intent(inout)        :: v       !< Value.
   real(real64)    , intent(in)           :: v_min   !< Range start (bottom).
   real(real64)    , intent(in)           :: v_max   !< Range end (top).
   character(len=*), intent(in), optional :: format  !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = slider_impl_r64(ctx, label, v, v_min, v_max, format, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   else
      changed = slider_impl_r64(ctx, label, v, v_min, v_max, UI_PRINT_FORMAT_DOUBLE, f, MODE_VSLIDER, [size_x, size_y], 0_c_int32_t)
   endif
   endfunction vslider_scalar_r64

   function slider_scalar_n_r64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `Double` (`real64`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real64)    , intent(inout)        :: v(:)    !< Values.
   real(real64)    , intent(in)           :: v_min   !< Range start.
   real(real64)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   real(c_float)                          :: sz(2)   !< (Unused.)
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   sz = 0.0_c_float
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (slider_impl_r64(ctx, '', v(i), v_min, v_max, format, f, MODE_SLIDER, sz, marker)) changed = .true.
      else
         if (slider_impl_r64(ctx, '', v(i), v_min, v_max, UI_PRINT_FORMAT_DOUBLE, f, MODE_SLIDER, sz, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction slider_scalar_n_r64

   function drag_scalar_r64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalar` of an `Double` (`real64`) value (without a bound: the data type's extreme, Dear ImGui's `NULL`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real64)    , intent(inout)        :: v       !< Value.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   real(real64)    , intent(in), optional :: v_min   !< Lower bound.
   real(real64)    , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   real(real64)                           :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(int32)                         :: f       !< Flags.

   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0.0_real64)
   if (present(v_min)) lo = v_min
   hi = huge(0.0_real64)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   if (present(format)) then
      changed = drag_impl_r64(ctx, label, v, sp, lo, hi, format, f, 0_c_int32_t)
   else
      changed = drag_impl_r64(ctx, label, v, sp, lo, hi, UI_PRINT_FORMAT_DOUBLE, f, 0_c_int32_t)
   endif
   endfunction drag_scalar_r64

   function drag_scalar_n_r64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragScalarN` of `Double` (`real64`) values: a drag per component (without a bound: the data type's extreme).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real64)    , intent(inout)        :: v(:)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1; 0: the range over 100).
   real(real64)    , intent(in), optional :: v_min   !< Lower bound.
   real(real64)    , intent(in), optional :: v_max   !< Upper bound.
   character(len=*), intent(in), optional :: format  !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   real(real64)                           :: lo, hi  !< Bounds.
   real(c_float)                          :: sp      !< Speed.
   integer(c_int32_t)                     :: marker  !< Component marker colour.
   integer(int32)                         :: f, i, w !< Flags, component, window.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = -huge(0.0_real64)
   if (present(v_min)) lo = v_min
   hi = huge(0.0_real64)
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   call group_begin(ctx, label, size(v, kind=int32))
   do i = 1_int32, size(v, kind=int32)
      call component_begin(ctx, i, f, marker)
      if (present(format)) then
         if (drag_impl_r64(ctx, '', v(i), sp, lo, hi, format, f, marker)) changed = .true.
      else
         if (drag_impl_r64(ctx, '', v(i), sp, lo, hi, UI_PRINT_FORMAT_DOUBLE, f, marker)) changed = .true.
      endif
      call component_end(ctx)
   enddo
   call group_end(ctx, label)
   endfunction drag_scalar_n_r64

   ! the typed forms

   function ui_slider_float(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat(label, v, v_min, v_max, format = "%.3f", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v       !< Value.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.

   changed = slider_scalar_r32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_float

   function ui_slider_float2(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat2`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(2)    !< Values.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.

   changed = slider_scalar_n_r32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_float2

   function ui_slider_float3(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat3`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(3)    !< Values.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.

   changed = slider_scalar_n_r32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_float3

   function ui_slider_float4(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat4`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(4)    !< Values.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.

   changed = slider_scalar_n_r32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_float4

   function ui_slider_int(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt(label, v, v_min, v_max, format = "%d", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v       !< Value.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.

   changed = slider_scalar_i32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_int

   function ui_slider_int2(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt2`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(2)    !< Values.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.

   changed = slider_scalar_n_i32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_int2

   function ui_slider_int3(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt3`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(3)    !< Values.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.

   changed = slider_scalar_n_i32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_int3

   function ui_slider_int4(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt4`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(4)    !< Values.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.

   changed = slider_scalar_n_i32(ctx, label, v, v_min, v_max, format, flags)
   endfunction ui_slider_int4

   function ui_slider_angle(ctx, label, v_rad, v_degrees_min, v_degrees_max, format, flags) result(changed)
   !< `SliderAngle(label, v_rad, v_degrees_min = -360, v_degrees_max = +360, format = "%.0f deg", flags = 0)`: an
   !< angle in radians shown and slid in degrees.
   type(ui_context), intent(inout)        :: ctx           !< Context.
   character(len=*), intent(in)           :: label         !< Label.
   real(real32),     intent(inout)        :: v_rad         !< Angle [radians].
   real(real32),     intent(in), optional :: v_degrees_min !< Range start [degrees] (default -360).
   real(real32),     intent(in), optional :: v_degrees_max !< Range end [degrees] (default +360).
   character(len=*), intent(in), optional :: format        !< printf format (default `%.0f deg`).
   integer(int32),   intent(in), optional :: flags         !< Slider flags (default 0).
   logical                                :: changed       !< The angle changed.
   real(real32)                           :: v_deg         !< Angle [degrees].
   real(real32)                           :: lo, hi        !< Range [degrees].
   real(real32)                           :: t             !< Product.

   lo = -360.0_real32
   if (present(v_degrees_min)) lo = v_degrees_min
   hi = 360.0_real32
   if (present(v_degrees_max)) hi = v_degrees_max
   t = v_rad * 360.0_real32
   v_deg = t / TWO_PI
   if (present(format)) then
      changed = slider_scalar_r32(ctx, label, v_deg, lo, hi, format, flags)
   else
      changed = slider_scalar_r32(ctx, label, v_deg, lo, hi, ANGLE_FORMAT, flags)
   endif
   if (.not. changed) return
   t = v_deg * TWO_PI
   v_rad = t / 360.0_real32
   endfunction ui_slider_angle

   function ui_vslider_float(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
   !< `VSliderFloat(label, size, v, v_min, v_max, format = "%.3f", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(c_float),    intent(in)           :: size_x  !< Width [pixels].
   real(c_float),    intent(in)           :: size_y  !< Height [pixels].
   real(real32),     intent(inout)        :: v       !< Value.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.

   changed = vslider_scalar_r32(ctx, label, size_x, size_y, v, v_min, v_max, format, flags)
   endfunction ui_vslider_float

   function ui_vslider_int(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
   !< `VSliderInt(label, size, v, v_min, v_max, format = "%d", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(c_float),    intent(in)           :: size_x  !< Width [pixels].
   real(c_float),    intent(in)           :: size_y  !< Height [pixels].
   integer(int32),   intent(inout)        :: v       !< Value.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.

   changed = vslider_scalar_i32(ctx, label, size_x, size_y, v, v_min, v_max, format, flags)
   endfunction ui_vslider_int

   function ui_drag_float(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragFloat(label, v, v_speed = 1, v_min = 0, v_max = 0, format = "%.3f", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32)    , intent(inout)        :: v       !< Value.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   real(real32)    , intent(in), optional :: v_min   !< Lower bound (default 0).
   real(real32)    , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   real(real32)                           :: lo, hi  !< Bounds.

   lo = 0.0_real32
   if (present(v_min)) lo = v_min
   hi = 0.0_real32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_r32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_float

   function ui_drag_float2(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragFloat2`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32)    , intent(inout)        :: v(2)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   real(real32)    , intent(in), optional :: v_min   !< Lower bound (default 0).
   real(real32)    , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   real(real32)                           :: lo, hi  !< Bounds.

   lo = 0.0_real32
   if (present(v_min)) lo = v_min
   hi = 0.0_real32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_n_r32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_float2

   function ui_drag_float3(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragFloat3`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32)    , intent(inout)        :: v(3)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   real(real32)    , intent(in), optional :: v_min   !< Lower bound (default 0).
   real(real32)    , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   real(real32)                           :: lo, hi  !< Bounds.

   lo = 0.0_real32
   if (present(v_min)) lo = v_min
   hi = 0.0_real32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_n_r32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_float3

   function ui_drag_float4(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragFloat4`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32)    , intent(inout)        :: v(4)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   real(real32)    , intent(in), optional :: v_min   !< Lower bound (default 0).
   real(real32)    , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   real(real32)                           :: lo, hi  !< Bounds.

   lo = 0.0_real32
   if (present(v_min)) lo = v_min
   hi = 0.0_real32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_n_r32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_float4

   function ui_drag_int(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragInt(label, v, v_speed = 1, v_min = 0, v_max = 0, format = "%d", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32)  , intent(inout)        :: v       !< Value.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   integer(int32)  , intent(in), optional :: v_min   !< Lower bound (default 0).
   integer(int32)  , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   integer(int32)                         :: lo, hi  !< Bounds.

   lo = 0_int32
   if (present(v_min)) lo = v_min
   hi = 0_int32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_i32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_int

   function ui_drag_int2(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragInt2`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32)  , intent(inout)        :: v(2)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   integer(int32)  , intent(in), optional :: v_min   !< Lower bound (default 0).
   integer(int32)  , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   integer(int32)                         :: lo, hi  !< Bounds.

   lo = 0_int32
   if (present(v_min)) lo = v_min
   hi = 0_int32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_n_i32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_int2

   function ui_drag_int3(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragInt3`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32)  , intent(inout)        :: v(3)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   integer(int32)  , intent(in), optional :: v_min   !< Lower bound (default 0).
   integer(int32)  , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   integer(int32)                         :: lo, hi  !< Bounds.

   lo = 0_int32
   if (present(v_min)) lo = v_min
   hi = 0_int32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_n_i32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_int3

   function ui_drag_int4(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
   !< `DragInt4`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32)  , intent(inout)        :: v(4)    !< Values.
   real(c_float),    intent(in), optional :: v_speed !< Speed [units per pixel] (default 1).
   integer(int32)  , intent(in), optional :: v_min   !< Lower bound (default 0).
   integer(int32)  , intent(in), optional :: v_max   !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   integer(int32)                         :: lo, hi  !< Bounds.

   lo = 0_int32
   if (present(v_min)) lo = v_min
   hi = 0_int32
   if (present(v_max)) hi = v_max
   changed = drag_scalar_n_i32(ctx, label, v, v_speed, lo, hi, format, flags)
   endfunction ui_drag_int4

   function ui_drag_float_range2(ctx, label, v_current_min, v_current_max, v_speed, v_min, v_max, format, format_max, &
                                 flags) result(changed)
   !< `DragFloatRange2(label, v_current_min, v_current_max, v_speed = 1, v_min = 0, v_max = 0, format = "%.3f",
   !< format_max = NULL, flags = 0)`: two drags, the range's ends, each bounded by the other (read-only where its two
   !< bounds meet), the label after them.
   type(ui_context), intent(inout)        :: ctx           !< Context.
   character(len=*), intent(in)           :: label         !< Label (shown up to `##`, hashed whole).
   real(real32),     intent(inout)        :: v_current_min !< Range start.
   real(real32),     intent(inout)        :: v_current_max !< Range end.
   real(c_float),    intent(in), optional :: v_speed       !< Speed [units per pixel] (default 1).
   real(real32),     intent(in), optional :: v_min         !< Lower bound (default 0).
   real(real32),     intent(in), optional :: v_max         !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format        !< printf format of the start (default `%.3f`).
   character(len=*), intent(in), optional :: format_max    !< ... of the end (default: `format`).
   integer(int32),   intent(in), optional :: flags         !< Slider flags (default 0).
   logical                                :: changed       !< An end changed.
   real(real32)                           :: lo, hi        !< Bounds.
   real(real32)                           :: min_min, min_max, max_min, max_max !< The ends' bounds.
   real(c_float)                          :: sp            !< Speed.
   integer(int32)                         :: f, fe, w      !< Flags, an end's flags, window.
   logical                                :: c2            !< The end changed.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = 0.0_real32
   if (present(v_min)) lo = v_min
   hi = 0.0_real32
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   call ui_push_id(ctx, label)
   call ui_begin_group(ctx)
   call ui_push_multi_items_widths(ctx, 2_int32, ui_calc_item_width(ctx))
   if (lo >= hi) then
      min_min = -huge(0.0_real32)
      min_max = v_current_max
   else
      min_min = lo
      min_max = v_current_max
      if (hi < v_current_max) min_max = hi
   endif
   fe = f
   if (min_min == min_max) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (present(format)) then
      changed = drag_impl_r32(ctx, '##min', v_current_min, sp, min_min, min_max, format, fe, 0_c_int32_t)
   else
      changed = drag_impl_r32(ctx, '##min', v_current_min, sp, min_min, min_max, UI_PRINT_FORMAT_FLOAT, fe, 0_c_int32_t)
   endif
   call ui_pop_item_width(ctx)
   call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
   if (lo >= hi) then
      max_min = v_current_min
      max_max = huge(0.0_real32)
   else
      max_min = v_current_min
      if (lo >= v_current_min) max_min = lo
      max_max = hi
   endif
   fe = f
   if (max_min == max_max) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (present(format_max)) then
      c2 = drag_impl_r32(ctx, '##max', v_current_max, sp, max_min, max_max, format_max, fe, 0_c_int32_t)
   elseif (present(format)) then
      c2 = drag_impl_r32(ctx, '##max', v_current_max, sp, max_min, max_max, format, fe, 0_c_int32_t)
   else
      c2 = drag_impl_r32(ctx, '##max', v_current_max, sp, max_min, max_max, UI_PRINT_FORMAT_FLOAT, fe, 0_c_int32_t)
   endif
   changed = changed .or. c2
   call ui_pop_item_width(ctx)
   call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
   call ui_text_item(ctx, label(1:ui_find_rendered_text_end(label)))
   call ui_end_group(ctx)
   call ui_pop_id(ctx)
   endfunction ui_drag_float_range2

   function ui_drag_int_range2(ctx, label, v_current_min, v_current_max, v_speed, v_min, v_max, format, format_max, &
                               flags) result(changed)
   !< `DragIntRange2(label, v_current_min, v_current_max, v_speed = 1, v_min = 0, v_max = 0, format = "%d",
   !< format_max = NULL, flags = 0)`: two drags, the range's ends, each bounded by the other (read-only where its two
   !< bounds meet), the label after them.
   type(ui_context), intent(inout)        :: ctx           !< Context.
   character(len=*), intent(in)           :: label         !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(inout)        :: v_current_min !< Range start.
   integer(int32),   intent(inout)        :: v_current_max !< Range end.
   real(c_float),    intent(in), optional :: v_speed       !< Speed [units per pixel] (default 1).
   integer(int32),   intent(in), optional :: v_min         !< Lower bound (default 0).
   integer(int32),   intent(in), optional :: v_max         !< Upper bound (default 0).
   character(len=*), intent(in), optional :: format        !< printf format of the start (default `%d`).
   character(len=*), intent(in), optional :: format_max    !< ... of the end (default: `format`).
   integer(int32),   intent(in), optional :: flags         !< Slider flags (default 0).
   logical                                :: changed       !< An end changed.
   integer(int32)                         :: lo, hi        !< Bounds.
   integer(int32)                         :: min_min, min_max, max_min, max_max !< The ends' bounds.
   real(c_float)                          :: sp            !< Speed.
   integer(int32)                         :: f, fe, w      !< Flags, an end's flags, window.
   logical                                :: c2            !< The end changed.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sp = 1.0_c_float
   if (present(v_speed)) sp = v_speed
   lo = 0_int32
   if (present(v_min)) lo = v_min
   hi = 0_int32
   if (present(v_max)) hi = v_max
   f = 0_int32
   if (present(flags)) f = flags
   call ui_push_id(ctx, label)
   call ui_begin_group(ctx)
   call ui_push_multi_items_widths(ctx, 2_int32, ui_calc_item_width(ctx))
   if (lo >= hi) then
      min_min = -huge(0_int32) - 1_int32
      min_max = v_current_max
   else
      min_min = lo
      min_max = min(hi, v_current_max)
   endif
   fe = f
   if (min_min == min_max) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (present(format)) then
      changed = drag_impl_i32(ctx, '##min', v_current_min, sp, min_min, min_max, format, fe, 0_c_int32_t)
   else
      changed = drag_impl_i32(ctx, '##min', v_current_min, sp, min_min, min_max, UI_PRINT_FORMAT_S32, fe, 0_c_int32_t)
   endif
   call ui_pop_item_width(ctx)
   call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
   if (lo >= hi) then
      max_min = v_current_min
      max_max = huge(0_int32)
   else
      max_min = max(lo, v_current_min)
      max_max = hi
   endif
   fe = f
   if (max_min == max_max) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (present(format_max)) then
      c2 = drag_impl_i32(ctx, '##max', v_current_max, sp, max_min, max_max, format_max, fe, 0_c_int32_t)
   elseif (present(format)) then
      c2 = drag_impl_i32(ctx, '##max', v_current_max, sp, max_min, max_max, format, fe, 0_c_int32_t)
   else
      c2 = drag_impl_i32(ctx, '##max', v_current_max, sp, max_min, max_max, UI_PRINT_FORMAT_S32, fe, 0_c_int32_t)
   endif
   changed = changed .or. c2
   call ui_pop_item_width(ctx)
   call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
   call ui_text_item(ctx, label(1:ui_find_rendered_text_end(label)))
   call ui_end_group(ctx)
   call ui_pop_id(ctx)
   endfunction ui_drag_int_range2
endmodule figure_ui_widgets_value
