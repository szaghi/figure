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
use figure_ui_context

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
real(real32),     parameter :: IM_PI = 3.14159265358979323846_real32      !< `IM_PI` (a float).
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

interface
   module function drag_impl_i32(ctx, label, v, v_speed, v_min, v_max, format, flags, marker) result(changed)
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
   endfunction drag_impl_i32

   module function slider_scalar_i32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `S32` (`int32`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32)  , intent(inout)        :: v       !< Value.
   integer(int32)  , intent(in)           :: v_min   !< Range start.
   integer(int32)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   endfunction slider_scalar_i32

   module function vslider_scalar_i32(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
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
   endfunction vslider_scalar_i32

   module function slider_scalar_n_i32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `S32` (`int32`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32)  , intent(inout)        :: v(:)    !< Values.
   integer(int32)  , intent(in)           :: v_min   !< Range start.
   integer(int32)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   endfunction slider_scalar_n_i32

   module function drag_scalar_i32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_i32

   module function drag_scalar_n_i32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_n_i32

   module function slider_scalar_i64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `S64` (`int64`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int64)  , intent(inout)        :: v       !< Value.
   integer(int64)  , intent(in)           :: v_min   !< Range start.
   integer(int64)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   endfunction slider_scalar_i64

   module function vslider_scalar_i64(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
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
   endfunction vslider_scalar_i64

   module function slider_scalar_n_i64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `S64` (`int64`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int64)  , intent(inout)        :: v(:)    !< Values.
   integer(int64)  , intent(in)           :: v_min   !< Range start.
   integer(int64)  , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   endfunction slider_scalar_n_i64

   module function drag_scalar_i64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_i64

   module function drag_scalar_n_i64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_n_i64

   module function drag_impl_r32(ctx, label, v, v_speed, v_min, v_max, format, flags, marker) result(changed)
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
   endfunction drag_impl_r32

   module function slider_scalar_r32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `Float` (`real32`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real32)    , intent(inout)        :: v       !< Value.
   real(real32)    , intent(in)           :: v_min   !< Range start.
   real(real32)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   endfunction slider_scalar_r32

   module function vslider_scalar_r32(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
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
   endfunction vslider_scalar_r32

   module function slider_scalar_n_r32(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `Float` (`real32`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real32)    , intent(inout)        :: v(:)    !< Values.
   real(real32)    , intent(in)           :: v_min   !< Range start.
   real(real32)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   endfunction slider_scalar_n_r32

   module function drag_scalar_r32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_r32

   module function drag_scalar_n_r32(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_n_r32

   module function slider_scalar_r64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalar` of an `Double` (`real64`) value.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real64)    , intent(inout)        :: v       !< Value.
   real(real64)    , intent(in)           :: v_min   !< Range start.
   real(real64)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   endfunction slider_scalar_r64

   module function vslider_scalar_r64(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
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
   endfunction vslider_scalar_r64

   module function slider_scalar_n_r64(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderScalarN` of `Double` (`real64`) values: a slider per component.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real64)    , intent(inout)        :: v(:)    !< Values.
   real(real64)    , intent(in)           :: v_min   !< Range start.
   real(real64)    , intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0, `UI_SLIDER_FLAGS_COLOR_MARKERS`).
   logical                                :: changed !< A value changed.
   endfunction slider_scalar_n_r64

   module function drag_scalar_r64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_r64

   module function drag_scalar_n_r64(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction drag_scalar_n_r64

   module function ui_slider_float(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat(label, v, v_min, v_max, format = "%.3f", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v       !< Value.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   endfunction ui_slider_float

   module function ui_slider_float2(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat2`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(2)    !< Values.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   endfunction ui_slider_float2

   module function ui_slider_float3(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat3`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(3)    !< Values.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   endfunction ui_slider_float3

   module function ui_slider_float4(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderFloat4`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(4)    !< Values.
   real(real32),     intent(in)           :: v_min   !< Range start.
   real(real32),     intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   endfunction ui_slider_float4

   module function ui_slider_int(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt(label, v, v_min, v_max, format = "%d", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v       !< Value.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< The value changed.
   endfunction ui_slider_int

   module function ui_slider_int2(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt2`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(2)    !< Values.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   endfunction ui_slider_int2

   module function ui_slider_int3(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt3`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(3)    !< Values.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   endfunction ui_slider_int3

   module function ui_slider_int4(ctx, label, v, v_min, v_max, format, flags) result(changed)
   !< `SliderInt4`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(4)    !< Values.
   integer(int32),   intent(in)           :: v_min   !< Range start.
   integer(int32),   intent(in)           :: v_max   !< Range end.
   character(len=*), intent(in), optional :: format  !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< A value changed.
   endfunction ui_slider_int4

   module function ui_slider_angle(ctx, label, v_rad, v_degrees_min, v_degrees_max, format, flags) result(changed)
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
   endfunction ui_slider_angle

   module function ui_vslider_float(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_vslider_float

   module function ui_vslider_int(ctx, label, size_x, size_y, v, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_vslider_int

   module function ui_drag_float(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_float

   module function ui_drag_float2(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_float2

   module function ui_drag_float3(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_float3

   module function ui_drag_float4(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_float4

   module function ui_drag_int(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_int

   module function ui_drag_int2(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_int2

   module function ui_drag_int3(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_int3

   module function ui_drag_int4(ctx, label, v, v_speed, v_min, v_max, format, flags) result(changed)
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
   endfunction ui_drag_int4

   module function ui_drag_float_range2(ctx, label, v_current_min, v_current_max, v_speed, v_min, v_max, format, format_max, &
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
   endfunction ui_drag_float_range2

   module function ui_drag_int_range2(ctx, label, v_current_min, v_current_max, v_speed, v_min, v_max, format, format_max, &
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
   endfunction ui_drag_int_range2
endinterface
endmodule figure_ui_widgets_value
