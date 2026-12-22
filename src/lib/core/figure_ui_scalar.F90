!< figure_ui_scalar, the numeric core of the drag and slider widgets: Dear ImGui's scalar behaviours, bit for bit.
module figure_ui_scalar
!< figure_ui_scalar, the numeric core of the drag and slider widgets: Dear ImGui's scalar behaviours, bit for bit.
!<
!< szaghi/figure#15 P19, Implementation B of the core: what Dear ImGui 1.93 (imgui_widgets.cpp) computes for a
!< `DragScalar` and a `SliderScalar` of the data types FIGURE uses (`S32`, `S64`, `Float`, `Double`: `int32`, `int64`,
!< `real32`, `real64` here, the data type given by the kind of the value). Each procedure is generic over the four:
!<
!< - `ui_data_type_clamp`, `ui_data_type_apply_op`, `ui_data_type_compare`: `DataTypeClamp` (both bounds optional),
!<   `DataTypeApplyOp` (`+`, `-`, integers clamped instead of overflowing), `DataTypeCompare`;
!< - `ui_scale_ratio_from_value`, `ui_scale_value_from_ratio`: `ScaleRatioFromValueT` and `ScaleValueFromRatioT`,
!<   linear and logarithmic (the logarithmic zero epsilon `ui_log_zero_epsilon`, `0.1**precision` of the format; the
!<   dead zone of a range crossing zero), with the template's arithmetic: `float` for `S32` and `Float`, `double` for
!<   `S64` and `Double`, the logarithm and the power the C library's (`logf`, `log`, `powf`, `pow`, bound here, as the
!<   compilers' own differ in the last bit), a linear `Double` slider interpolated in single precision as `ImLerp`;
!< - `ui_drag_behavior`: `DragBehaviorT`'s value update on a frame with the mouse: the delta (`io.MouseDelta` on the
!<   drag's axis, slowed by Alt and sped up by Shift unless `NoSpeedTweaks`) times the speed (the range over 100 if
!<   0), the accumulator `ui_drag_state` (reset on activation and when pushing past a bound, flushed into the value as
!<   it makes a difference after the format's rounding, the remainder kept), logarithmic, the clamps
!<   (`ClampZeroRange`, the integers' overflow), `WrapAround`, `ReadOnly`;
!< - `ui_slider_behavior`: `SliderBehaviorT` on a frame: the grab's size (one unit of an integer range, at least
!<   `GrabMinSize`, 2 pixels of padding), the value under the mouse (the grab's click offset kept from the activation
!<   frame in `ui_slider_state`; logarithmic, `ReadOnly`, rounding to the format) and the grab's rectangle.
!<
!< What Dear ImGui reads from its context comes in `ui_drag_input` and `ui_slider_input` (the widget's state from frame
!< to frame in `ui_drag_state`, `ui_slider_state`): the activation, the mouse, the style's `GrabMinSize` and
!< `LogSliderDeadzone`, the keyboard's tweaks (P23: the arrows' presses, the slow and fast keys; the slider's step
!< accumulator `SliderCurrentAccum`, the drag's speed at least the format's smallest step). Integer arithmetic that Dear
!< ImGui lets wrap (a full-range drag's `v_max - v_min`) wraps here explicitly; every float expression is written in
!< C's order of evaluation, parenthesised, with the folds g++ makes where they decide a NaN's sign (`-a / -b` is
!< `a / b`, `-(-a * b)` is `a * b`: equal values, and the NaN of a degenerate logarithmic range keeps Dear ImGui's
!< bits).
use, intrinsic :: ieee_arithmetic, only : ieee_is_nan
use, intrinsic :: iso_c_binding, only : c_double, c_float
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_ui_scalar_format, only : ui_parse_format_precision, ui_round_scalar_with_format

implicit none
private
public :: UI_SLIDER_FLAGS_NONE, UI_SLIDER_FLAGS_LOGARITHMIC, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT
public :: UI_SLIDER_FLAGS_NO_INPUT, UI_SLIDER_FLAGS_WRAP_AROUND, UI_SLIDER_FLAGS_CLAMP_ON_INPUT
public :: UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE, UI_SLIDER_FLAGS_NO_SPEED_TWEAKS, UI_SLIDER_FLAGS_ALWAYS_CLAMP
public :: UI_SLIDER_FLAGS_VERTICAL, UI_SLIDER_FLAGS_READ_ONLY
public :: ui_drag_input, ui_drag_state, ui_slider_input, ui_slider_state
public :: ui_data_type_clamp, ui_data_type_apply_op, ui_data_type_compare
public :: ui_scale_ratio_from_value, ui_scale_value_from_ratio, ui_log_zero_epsilon
public :: ui_drag_behavior, ui_slider_behavior

integer(int32), parameter :: UI_SLIDER_FLAGS_NONE = 0_int32                  !< `ImGuiSliderFlags_None`.
integer(int32), parameter :: UI_SLIDER_FLAGS_LOGARITHMIC = 32_int32          !< `ImGuiSliderFlags_Logarithmic`.
integer(int32), parameter :: UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT = 64_int32   !< `ImGuiSliderFlags_NoRoundToFormat`.
integer(int32), parameter :: UI_SLIDER_FLAGS_NO_INPUT = 128_int32            !< `ImGuiSliderFlags_NoInput`.
integer(int32), parameter :: UI_SLIDER_FLAGS_WRAP_AROUND = 256_int32         !< `ImGuiSliderFlags_WrapAround`.
integer(int32), parameter :: UI_SLIDER_FLAGS_CLAMP_ON_INPUT = 512_int32      !< `ImGuiSliderFlags_ClampOnInput`.
integer(int32), parameter :: UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE = 1024_int32   !< `ImGuiSliderFlags_ClampZeroRange`.
integer(int32), parameter :: UI_SLIDER_FLAGS_NO_SPEED_TWEAKS = 2048_int32    !< `ImGuiSliderFlags_NoSpeedTweaks`.
integer(int32), parameter :: UI_SLIDER_FLAGS_ALWAYS_CLAMP = 1536_int32       !< `ImGuiSliderFlags_AlwaysClamp`.
integer(int32), parameter :: UI_SLIDER_FLAGS_VERTICAL = 1048576_int32        !< `ImGuiSliderFlags_Vertical` (internal).
integer(int32), parameter :: UI_SLIDER_FLAGS_READ_ONLY = 2097152_int32       !< `ImGuiSliderFlags_ReadOnly` (internal).
real(real32),   parameter :: FLT_MAX = huge(1.0_real32)                      !< C's `FLT_MAX`.
real(real32),   parameter :: GRAB_PADDING = 2.0_real32                       !< `SliderBehaviorT`'s grab padding.

type :: ui_drag_input
   !< What `DragBehaviorT` reads from Dear ImGui's context on a frame (the drag active, by the mouse).
   real(real32) :: mouse_delta(2) = [0.0_real32, 0.0_real32] !< `io.MouseDelta`.
   logical      :: dragging = .false.            !< The mouse valid and dragged past half `io.MouseDragThreshold`.
   logical      :: key_alt = .false.             !< `io.KeyAlt`: a hundred times slower.
   logical      :: key_shift = .false.           !< `io.KeyShift`: ten times faster.
   logical      :: just_activated = .false.      !< `g.ActiveIdIsJustActivated`: the frame of the click.
   real(real32) :: speed_default_ratio = 1.0_real32 / 100.0_real32 !< `g.DragSpeedDefaultRatio`.
   logical      :: keyboard = .false.            !< Active by the keyboard (P23: the arrows tweak it).
   real(real32) :: nav_amount(2) = [0.0_real32, 0.0_real32] !< `GetNavTweakPressedAmount(axis)`: the arrows' presses (x, y).
   logical      :: tweak_slow = .false.          !< `ImGuiKey_NavKeyboardTweakSlow` (Ctrl) down: ten times slower.
   logical      :: tweak_fast = .false.          !< `ImGuiKey_NavKeyboardTweakFast` (Shift) down: ten times faster.
endtype ui_drag_input

type :: ui_drag_state
   !< `g.DragCurrentAccum`, `g.DragCurrentAccumDirty`: the drag's delta not yet applied.
   real(real32) :: accum = 0.0_real32   !< Accumulated delta.
   logical      :: dirty = .false.      !< Not yet applied.
endtype ui_drag_state

type :: ui_slider_input
   !< What `SliderBehaviorT` reads from Dear ImGui's context on a frame.
   logical      :: active = .false.                   !< The slider active, by the mouse (`g.ActiveId == id`).
   logical      :: just_activated = .false.           !< `g.ActiveIdIsJustActivated`: the frame of the click.
   real(real32) :: mouse_pos(2) = 0.0_real32          !< `io.MousePos`.
   real(real32) :: grab_min_size = 12.0_real32        !< `style.GrabMinSize`.
   real(real32) :: log_slider_deadzone = 4.0_real32   !< `style.LogSliderDeadzone`.
   logical      :: keyboard = .false.                 !< Active by the keyboard (P23: the arrows tweak it).
   real(real32) :: nav_amount(2) = 0.0_real32         !< `GetNavTweakPressedAmount(axis)`: the arrows' presses (x, y).
   logical      :: tweak_slow = .false.               !< `ImGuiKey_NavKeyboardTweakSlow` down: ten times slower.
   logical      :: tweak_fast = .false.               !< `ImGuiKey_NavKeyboardTweakFast` down: ten times faster.
endtype ui_slider_input

type :: ui_slider_state
   !< `g.SliderGrabClickOffset`: where on the grab the click fell (a real slider clicked on its grab).
   real(real32) :: grab_click_offset = 0.0_real32 !< Offset [pixels].
   real(real32) :: accum = 0.0_real32             !< `g.SliderCurrentAccum`: the keyboard's steps not yet applied (P23).
   logical      :: accum_dirty = .false.          !< `g.SliderCurrentAccumDirty`.
endtype ui_slider_state

interface
   pure function c_logf(x) result(r) bind(C, name='logf')
   !< C's `logf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Argument.
   real(c_float)        :: r !< Natural logarithm.
   endfunction c_logf

   pure function c_log(x) result(r) bind(C, name='log')
   !< C's `log`.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Natural logarithm.
   endfunction c_log

   pure function c_powf(x, y) result(r) bind(C, name='powf')
   !< C's `powf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Base.
   real(c_float), value :: y !< Exponent.
   real(c_float)        :: r !< Power.
   endfunction c_powf

   pure function c_pow(x, y) result(r) bind(C, name='pow')
   !< C's `pow`.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Base.
   real(c_double), value :: y !< Exponent.
   real(c_double)        :: r !< Power.
   endfunction c_pow

   pure function c_fmodf(x, y) result(r) bind(C, name='fmodf')
   !< C's `fmodf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Dividend.
   real(c_float), value :: y !< Divisor.
   real(c_float)        :: r !< Remainder.
   endfunction c_fmodf
endinterface

interface ui_data_type_clamp
   !< `DataTypeClamp`: the value clamped to the bounds given (each optional); `changed` if it was outside.
   module procedure clamp_i32, clamp_i64, clamp_r32, clamp_r64
endinterface ui_data_type_clamp

interface ui_data_type_apply_op
   !< `DataTypeApplyOp`: `a + b` or `a - b` (`op`), integers clamped to their range instead of overflowing.
   module procedure op_i32, op_i64, op_r32, op_r64
endinterface ui_data_type_apply_op

interface ui_data_type_compare
   !< `DataTypeCompare`: -1, 0 or 1.
   module procedure compare_i32, compare_i64, compare_r32, compare_r64
endinterface ui_data_type_compare

interface ui_scale_ratio_from_value
   !< `ScaleRatioFromValueT`: the slider position (0 to 1) of a value.
   module procedure ratio_i32, ratio_i64, ratio_r32, ratio_r64
endinterface ui_scale_ratio_from_value

interface ui_scale_value_from_ratio
   !< `ScaleValueFromRatioT`: the value at a slider position (0 to 1).
   module procedure value_i32, value_i64, value_r32, value_r64
endinterface ui_scale_value_from_ratio

interface ui_drag_behavior
   !< `DragBehaviorT` on a frame of a drag held by the mouse: the value updated, `changed` if it changed.
   module procedure drag_i32, drag_i64, drag_r32, drag_r64
endinterface ui_drag_behavior

interface ui_slider_behavior
   !< `SliderBehaviorT` on a frame: the value under the mouse when active, the grab's rectangle.
   module procedure slider_i32, slider_i64, slider_r32, slider_r64
endinterface ui_slider_behavior

contains
   ! helpers

   pure function nan_r32(x) result(yes)
   !< `x` is a NaN, by its bits: no exception raised, not even on a signaling NaN (any comparison signals invalid on a
   !< signaling NaN, an ordered one on any NaN, and gfortran's `ieee_is_nan` is a comparison).
   real(real32), intent(in) :: x   !< Value.
   logical                  :: yes !< A NaN.

   yes = iand(transfer(x, 0_int32), huge(0_int32)) > 2139095040_int32
   endfunction nan_r32

   pure function nan_r64(x) result(yes)
   !< `x` is a NaN, by its bits (as `nan_r32`).
   real(real64), intent(in) :: x   !< Value.
   logical                  :: yes !< A NaN.

   yes = iand(transfer(x, 0_int64), huge(0_int64)) > 9218868437227405312_int64
   endfunction nan_r64

   pure function lt_r32(a, b) result(yes)
   !< C's `a < b`: false on a NaN, which is tested first, by its bits (the comparison signals invalid on it).
   real(real32), intent(in) :: a   !< First operand.
   real(real32), intent(in) :: b   !< Second operand.
   logical                  :: yes !< Less.

   yes = .false.
   if (nan_r32(a) .or. nan_r32(b)) return
   yes = a < b
   endfunction lt_r32

   pure function lt_r64(a, b) result(yes)
   !< C's `a < b` (as `lt_r32`).
   real(real64), intent(in) :: a   !< First operand.
   real(real64), intent(in) :: b   !< Second operand.
   logical                  :: yes !< Less.

   yes = .false.
   if (nan_r64(a) .or. nan_r64(b)) return
   yes = a < b
   endfunction lt_r64

   pure function sum_r32(a, b, minus) result(r)
   !< C's `a + b` (`a - b` with `minus`) of numbers (not NaNs) without raising overflow or invalid: +-Inf where the
   !< result overflows (the halves' sum, exact, says whether it does); infinities of opposite effect give x86's default
   !< NaN (`addsd`'s: the sign set).
   real(real32), intent(in) :: a     !< First operand (not a NaN).
   real(real32), intent(in) :: b     !< Second operand (not a NaN).
   logical,      intent(in) :: minus !< Subtract.
   real(real32)             :: r     !< Result.
   real(real32), parameter  :: INF = transfer(2139095040_int32, 1.0_real32) !< +Inf.
   real(real32)             :: c     !< `b`, or `-b` with `minus`.
   real(real32)             :: h     !< Half the result.

   c = b
   if (minus) c = -b
   if (abs(a) == INF .and. abs(c) == INF) then ! (quiet comparisons: no NaN here)
      r = a
      if (a /= c) r = transfer(-4194304_int32, r)
      return
   endif
   if (abs(a) /= INF .and. abs(c) /= INF) then
      h = 0.5_real32 * a + 0.5_real32 * c
      if (abs(h) > 0.5_real32 * huge(h)) then
         r = sign(INF, h)
         return
      endif
   endif
   if (minus) then
      r = a - b
   else
      r = a + b
   endif
   endfunction sum_r32

   pure function sum_r64(a, b, minus) result(r)
   !< C's `a + b` (`a - b` with `minus`) of numbers (not NaNs) without raising overflow or invalid: +-Inf where the
   !< result overflows (the halves' sum, exact, says whether it does); infinities of opposite effect give x86's default
   !< NaN (`addsd`'s: the sign set).
   real(real64), intent(in) :: a     !< First operand (not a NaN).
   real(real64), intent(in) :: b     !< Second operand (not a NaN).
   logical,      intent(in) :: minus !< Subtract.
   real(real64)             :: r     !< Result.
   real(real64), parameter  :: INF = transfer(9218868437227405312_int64, 1.0_real64) !< +Inf.
   real(real64)             :: c     !< `b`, or `-b` with `minus`.
   real(real64)             :: h     !< Half the result.

   c = b
   if (minus) c = -b
   if (abs(a) == INF .and. abs(c) == INF) then ! (quiet comparisons: no NaN here)
      r = a
      if (a /= c) r = transfer(-2251799813685248_int64, r)
      return
   endif
   if (abs(a) /= INF .and. abs(c) /= INF) then
      h = 0.5_real64 * a + 0.5_real64 * c
      if (abs(h) > 0.5_real64 * huge(h)) then
         r = sign(INF, h)
         return
      endif
   endif
   if (minus) then
      r = a - b
   else
      r = a + b
   endif
   endfunction sum_r64

   pure function flag(flags, f) result(on)
   !< A flag set.
   integer(int32), intent(in) :: flags !< Flags.
   integer(int32), intent(in) :: f     !< Flag.
   logical                    :: on    !< Set.

   on = iand(flags, f) /= 0_int32
   endfunction flag

   pure function fmin_f(a, b) result(r)
   !< `ImMin(float, float)`: `a < b ? a : b`.
   real(real32), intent(in) :: a !< First.
   real(real32), intent(in) :: b !< Second.
   real(real32)             :: r !< Minimum.

   r = b
   if (a < b) r = a
   endfunction fmin_f

   pure function fmax_f(a, b) result(r)
   !< `ImMax(float, float)`: `a >= b ? a : b`.
   real(real32), intent(in) :: a !< First.
   real(real32), intent(in) :: b !< Second.
   real(real32)             :: r !< Maximum.

   r = b
   if (a >= b) r = a
   endfunction fmax_f

   pure function saturate(f) result(r)
   !< `ImSaturate`: clamped to 0..1 (a NaN kept).
   real(real32), intent(in) :: f !< Value.
   real(real32)             :: r !< Saturated.

   r = f
   if (f < 0.0_real32) then
      r = 0.0_real32
   elseif (f > 1.0_real32) then
      r = 1.0_real32
   endif
   endfunction saturate

   pure function lerp_f(a, b, t) result(r)
   !< `ImLerp(float, float, float)`: `a + (b - a) t`.
   real(real32), intent(in) :: a !< Start.
   real(real32), intent(in) :: b !< End.
   real(real32), intent(in) :: t !< Parameter.
   real(real32)             :: r !< Interpolated.
   real(real32)             :: d !< `b - a`.

   d = b - a
   d = d * t
   r = a + d
   endfunction lerp_f

   pure function wadd32(a, b) result(r)
   !< `a + b` wrapped to 32 bits, as C's `int` arithmetic on x86-64.
   integer(int32), intent(in) :: a !< First.
   integer(int32), intent(in) :: b !< Second.
   integer(int32)             :: r !< Sum.
   integer(int64)             :: s !< Exact sum.

   s = int(a, int64) + int(b, int64)
   if (s > 2147483647_int64) s = s - 4294967296_int64
   if (s < -2147483648_int64) s = s + 4294967296_int64
   r = int(s, int32)
   endfunction wadd32

   pure function wsub32(a, b) result(r)
   !< `a - b` wrapped to 32 bits.
   integer(int32), intent(in) :: a !< Minuend.
   integer(int32), intent(in) :: b !< Subtrahend.
   integer(int32)             :: r !< Difference.
   integer(int64)             :: s !< Exact difference.

   s = int(a, int64) - int(b, int64)
   if (s > 2147483647_int64) s = s - 4294967296_int64
   if (s < -2147483648_int64) s = s + 4294967296_int64
   r = int(s, int32)
   endfunction wsub32

   pure function wadd64(a, b) result(r)
   !< `a + b` wrapped to 64 bits (no intermediate overflows).
   integer(int64), intent(in) :: a !< First.
   integer(int64), intent(in) :: b !< Second.
   integer(int64)             :: r !< Sum.
   integer(int64), parameter  :: LO = -huge(1_int64) - 1_int64 !< -2**63.

   if (b > 0_int64 .and. a > huge(a) - b) then
      r = (a + LO) + (b + LO)
   elseif (b < 0_int64 .and. a < LO - b) then
      r = ((a + huge(a)) + 1_int64) + ((b + huge(b)) + 1_int64)
   else
      r = a + b
   endif
   endfunction wadd64

   pure function wsub64(a, b) result(r)
   !< `a - b` wrapped to 64 bits.
   integer(int64), intent(in) :: a !< Minuend.
   integer(int64), intent(in) :: b !< Subtrahend.
   integer(int64)             :: r !< Difference.
   integer(int64), parameter  :: LO = -huge(1_int64) - 1_int64 !< -2**63.

   if (b == LO) then
      if (a >= 0_int64) then
         r = a + LO
      else
         r = (a + huge(a)) + 1_int64
      endif
   else
      r = wadd64(a, -b)
   endif
   endfunction wsub64

   pure function ui_log_zero_epsilon(format, floating) result(eps)
   !< The logarithmic zero epsilon of a drag or a slider: `powf(0.1f, precision)`, the format's precision for a real
   !< (`ImParseFormatPrecision(format, 3)`), 1 for an integer.
   character(len=*), intent(in) :: format   !< The widget's format.
   logical,          intent(in) :: floating !< A real data type.
   real(real32)                 :: eps      !< Epsilon.
   integer(int32)               :: p        !< Precision.

   p = 1_int32
   if (floating) p = ui_parse_format_precision(format, 3_int32)
   eps = c_powf(0.1_real32, real(p, real32))
   endfunction ui_log_zero_epsilon

   ! DataTypeClamp, DataTypeApplyOp, DataTypeCompare

   pure subroutine clamp_i32(v, changed, v_min, v_max)
   !< `DataTypeClamp` of an `S32`.
   integer(int32), intent(inout)        :: v       !< Value.
   logical,        intent(out)          :: changed !< Clamped.
   integer(int32), intent(in), optional :: v_min   !< Lower bound.
   integer(int32), intent(in), optional :: v_max   !< Upper bound.

   changed = .true.
   if (present(v_min)) then
      if (v < v_min) then
         v = v_min
         return
      endif
   endif
   if (present(v_max)) then
      if (v > v_max) then
         v = v_max
         return
      endif
   endif
   changed = .false.
   endsubroutine clamp_i32

   pure subroutine clamp_i64(v, changed, v_min, v_max)
   !< `DataTypeClamp` of an `S64`.
   integer(int64), intent(inout)        :: v       !< Value.
   logical,        intent(out)          :: changed !< Clamped.
   integer(int64), intent(in), optional :: v_min   !< Lower bound.
   integer(int64), intent(in), optional :: v_max   !< Upper bound.

   changed = .true.
   if (present(v_min)) then
      if (v < v_min) then
         v = v_min
         return
      endif
   endif
   if (present(v_max)) then
      if (v > v_max) then
         v = v_max
         return
      endif
   endif
   changed = .false.
   endsubroutine clamp_i64

   pure subroutine clamp_r32(v, changed, v_min, v_max)
   !< `DataTypeClamp` of a `Float` (a NaN is kept).
   real(real32), intent(inout)        :: v       !< Value.
   logical,      intent(out)          :: changed !< Clamped.
   real(real32), intent(in), optional :: v_min   !< Lower bound.
   real(real32), intent(in), optional :: v_max   !< Upper bound.

   changed = .true.
   if (present(v_min)) then
      if (lt_r32(v, v_min)) then
         v = v_min
         return
      endif
   endif
   if (present(v_max)) then
      if (lt_r32(v_max, v)) then
         v = v_max
         return
      endif
   endif
   changed = .false.
   endsubroutine clamp_r32

   pure subroutine clamp_r64(v, changed, v_min, v_max)
   !< `DataTypeClamp` of a `Double` (a NaN is kept).
   real(real64), intent(inout)        :: v       !< Value.
   logical,      intent(out)          :: changed !< Clamped.
   real(real64), intent(in), optional :: v_min   !< Lower bound.
   real(real64), intent(in), optional :: v_max   !< Upper bound.

   changed = .true.
   if (present(v_min)) then
      if (lt_r64(v, v_min)) then
         v = v_min
         return
      endif
   endif
   if (present(v_max)) then
      if (lt_r64(v_max, v)) then
         v = v_max
         return
      endif
   endif
   changed = .false.
   endsubroutine clamp_r64

   pure function op_i32(op, a, b) result(r)
   !< `DataTypeApplyOp` of an `S32`: `ImAddClampOverflow`, `ImSubClampOverflow` on the `int` range.
   character(len=1), intent(in) :: op !< `+` or `-`.
   integer(int32),   intent(in) :: a  !< First operand.
   integer(int32),   intent(in) :: b  !< Second operand.
   integer(int32)               :: r  !< Result.

   r = int(max(-2147483648_int64, min(2147483647_int64, &
           merge(int(a, int64) + int(b, int64), int(a, int64) - int(b, int64), op == '+'))), int32)
   endfunction op_i32

   pure function op_i64(op, a, b) result(r)
   !< `DataTypeApplyOp` of an `S64`: `ImAddClampOverflow`, `ImSubClampOverflow` on the `long long` range.
   character(len=1), intent(in) :: op !< `+` or `-`.
   integer(int64),   intent(in) :: a  !< First operand.
   integer(int64),   intent(in) :: b  !< Second operand.
   integer(int64)               :: r  !< Result.
   integer(int64), parameter    :: MN = -huge(1_int64) - 1_int64 !< `IM_S64_MIN`.
   integer(int64), parameter    :: MX = huge(1_int64)            !< `IM_S64_MAX`.

   if (op == '+') then
      if (b < 0_int64 .and. a < MN - b) then
         r = MN
      elseif (b > 0_int64 .and. a > MX - b) then
         r = MX
      else
         r = a + b
      endif
   else
      if (b > 0_int64 .and. a < MN + b) then
         r = MN
      elseif (b < 0_int64 .and. a > MX + b) then
         r = MX
      else
         r = a - b
      endif
   endif
   endfunction op_i64

   pure function op_r32(op, a, b) result(r)
   !< `DataTypeApplyOp` of a `Float`. A NaN operand gives the NaN x86-64's `addss`/`subss` give: the first NaN operand,
   !< quiet (ifx's default floating-point model would rewrite `a - b` as `a + (-b)` and flip a NaN's sign).
   character(len=1), intent(in) :: op !< `+` or `-`.
   real(real32),     intent(in) :: a  !< First operand.
   real(real32),     intent(in) :: b  !< Second operand.
   real(real32)                 :: r  !< Result.

   if (nan_r32(a)) then
      r = transfer(ibset(transfer(a, 0_int32), 22), r)
   elseif (nan_r32(b)) then
      r = transfer(ibset(transfer(b, 0_int32), 22), r)
   else
      r = sum_r32(a, b, op /= '+')
   endif
   endfunction op_r32

   pure function op_r64(op, a, b) result(r)
   !< `DataTypeApplyOp` of a `Double` (a NaN operand as `op_r32`'s).
   character(len=1), intent(in) :: op !< `+` or `-`.
   real(real64),     intent(in) :: a  !< First operand.
   real(real64),     intent(in) :: b  !< Second operand.
   real(real64)                 :: r  !< Result.

   if (nan_r64(a)) then
      r = transfer(ibset(transfer(a, 0_int64), 51), r)
   elseif (nan_r64(b)) then
      r = transfer(ibset(transfer(b, 0_int64), 51), r)
   else
      r = sum_r64(a, b, op /= '+')
   endif
   endfunction op_r64

   pure function range_r32(v_min, v_max) result(r)
   !< C's `v_max - v_min` of floats, +-Inf where the difference overflows (an unbounded drag's `-FLT_MAX`, `FLT_MAX`),
   !< without raising overflow (`sum_r32`; a NaN bound gives C's NaN).
   real(real32), intent(in) :: v_min !< Lower bound.
   real(real32), intent(in) :: v_max !< Upper bound.
   real(real32)             :: r     !< Range.

   if (nan_r32(v_min) .or. nan_r32(v_max)) then
      r = v_max - v_min
   else
      r = sum_r32(v_max, v_min, .true.)
   endif
   endfunction range_r32

   pure function range_r64(v_min, v_max) result(r)
   !< C's `v_max - v_min` of doubles, +-Inf where the difference overflows (an unbounded drag's `-DBL_MAX`,
   !< `DBL_MAX`), without raising overflow (`sum_r64`; a NaN bound gives C's NaN).
   real(real64), intent(in) :: v_min !< Lower bound.
   real(real64), intent(in) :: v_max !< Upper bound.
   real(real64)             :: r     !< Range.

   if (nan_r64(v_min) .or. nan_r64(v_max)) then
      r = v_max - v_min
   else
      r = sum_r64(v_max, v_min, .true.)
   endif
   endfunction range_r64

   pure function compare_i32(a, b) result(c)
   !< `DataTypeCompare` of `S32`s.
   integer(int32), intent(in) :: a !< First.
   integer(int32), intent(in) :: b !< Second.
   integer(int32)             :: c !< -1, 0, 1.

   c = 0_int32
   if (a < b) then
      c = -1_int32
   elseif (a > b) then
      c = 1_int32
   endif
   endfunction compare_i32

   pure function compare_i64(a, b) result(c)
   !< `DataTypeCompare` of `S64`s.
   integer(int64), intent(in) :: a !< First.
   integer(int64), intent(in) :: b !< Second.
   integer(int32)             :: c !< -1, 0, 1.

   c = 0_int32
   if (a < b) then
      c = -1_int32
   elseif (a > b) then
      c = 1_int32
   endif
   endfunction compare_i64

   pure function compare_r32(a, b) result(c)
   !< `DataTypeCompare` of `Float`s (0 when unordered).
   real(real32), intent(in) :: a !< First.
   real(real32), intent(in) :: b !< Second.
   integer(int32)           :: c !< -1, 0, 1.

   c = 0_int32
   if (lt_r32(a, b)) then
      c = -1_int32
   elseif (lt_r32(b, a)) then
      c = 1_int32
   endif
   endfunction compare_r32

   pure function compare_r64(a, b) result(c)
   !< `DataTypeCompare` of `Double`s (0 when unordered).
   real(real64), intent(in) :: a !< First.
   real(real64), intent(in) :: b !< Second.
   integer(int32)           :: c !< -1, 0, 1.

   c = 0_int32
   if (lt_r64(a, b)) then
      c = -1_int32
   elseif (lt_r64(b, a)) then
      c = 1_int32
   endif
   endfunction compare_r64

   ! ScaleRatioFromValueT

   pure function log_ratio_f(num, den) result(l)
   !< `logf(num / den)` for `num`, `den` of one sign; in double precision when the quotient overflows single precision (an
   !< epsilon near 1e-40, a `%.40f` format: Dear ImGui's `ScaleRatioFromValueT` takes Inf / Inf there). Tested before
   !< dividing: no overflow is raised. Every other case keeps `logf`'s bits (szaghi/figure#20).
   real(real32), intent(in) :: num !< Numerator.
   real(real32), intent(in) :: den !< Denominator.
   real(real32)             :: l   !< The logarithm of their quotient.

   if (abs(den) < 1.0_real32 .and. abs(num) > huge(num) * abs(den)) then
      l = real(c_log(real(num, real64) / real(den, real64)), real32)
   else
      l = c_logf(num / den)
   endif
   endfunction log_ratio_f

   pure function ratio_i32(v, v_min0, v_max0, eps, deadzone) result(r)
   !< `ScaleRatioFromValueT<int, int, float>`.
   integer(int32), intent(in) :: v        !< Value.
   integer(int32), intent(in) :: v_min0   !< Range start.
   integer(int32), intent(in) :: v_max0   !< Range end.
   real(real32),   intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32),   intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   real(real32)               :: r        !< Position, 0 to 1.
   integer(int32)             :: v_min, v_max, vc, sw !< Range (swapped if backwards), clamped value, swap.
   real(real32)               :: fmin, fmax, fvc, zc, zl, zr, a, b !< Fudged range, value, zero point, logarithms.
   logical                    :: flipped  !< Range backwards.

   r = 0.0_real32
   v_min = v_min0
   v_max = v_max0
   if (v_min == v_max) return
   if (v_min < v_max) then
      vc = max(v_min, min(v, v_max))
   else
      vc = max(v_max, min(v, v_min))
   endif
   if (eps > 0.0_real32) then
      flipped = v_max < v_min
      if (flipped) then
         sw = v_min
         v_min = v_max
         v_max = sw
      endif
      fmin = real(v_min, real32)
      if (abs(real(v_min, real32)) < eps) fmin = merge(-eps, eps, v_min < 0_int32)
      fmax = real(v_max, real32)
      if (abs(real(v_max, real32)) < eps) fmax = merge(-eps, eps, v_max < 0_int32)
      if (v_min == 0_int32 .and. v_max < 0_int32) then
         fmin = -eps
      elseif (v_max == 0_int32 .and. v_min < 0_int32) then
         fmax = -eps
      endif
      fvc = real(vc, real32)
      if (fvc <= fmin) then
         r = 0.0_real32
      elseif (fvc >= fmax) then
         r = 1.0_real32
      elseif (real(v_min, real32) * real(v_max, real32) < 0.0_real32) then
         zc = (-real(v_min, real32)) / (real(v_max, real32) - real(v_min, real32))
         zl = zc - deadzone
         zr = zc + deadzone
         if (v == 0_int32) then
            r = zc
         elseif (v < 0_int32) then
            a = log_ratio_f((-fvc), eps)
            b = log_ratio_f((-fmin), eps)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zl
            else
               r = (1.0_real32 - (a / b)) * zl
            endif
         else
            a = log_ratio_f(fvc, eps)
            b = log_ratio_f(fmax, eps)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zr
            else
               r = zr + ((a / b) * (1.0_real32 - zr))
            endif
         endif
      elseif (v_min < 0_int32 .or. v_max < 0_int32) then
         a = log_ratio_f(fvc, fmax)
         b = log_ratio_f(fmin, fmax)
         r = 1.0_real32 - (a / b)
      else
         a = log_ratio_f(fvc, fmin)
         b = log_ratio_f(fmax, fmin)
         r = a / b
      endif
      if (flipped) r = 1.0_real32 - r
   else
      r = real(wsub32(vc, v_min), real32) / real(wsub32(v_max, v_min), real32)
   endif
   endfunction ratio_i32

   pure function ratio_i64(v, v_min0, v_max0, eps, deadzone) result(r)
   !< `ScaleRatioFromValueT<long long, long long, double>`.
   integer(int64), intent(in) :: v        !< Value.
   integer(int64), intent(in) :: v_min0   !< Range start.
   integer(int64), intent(in) :: v_max0   !< Range end.
   real(real32),   intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32),   intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   real(real32)               :: r        !< Position, 0 to 1.
   integer(int64)             :: v_min, v_max, vc, sw !< Range (swapped if backwards), clamped value, swap.
   real(real64)               :: fmin, fmax, fvc, e, a, b !< Fudged range, value, epsilon, logarithms.
   real(real32)               :: zc, zl, zr !< Zero point.
   logical                    :: flipped  !< Range backwards.

   r = 0.0_real32
   v_min = v_min0
   v_max = v_max0
   if (v_min == v_max) return
   if (v_min < v_max) then
      vc = max(v_min, min(v, v_max))
   else
      vc = max(v_max, min(v, v_min))
   endif
   if (eps > 0.0_real32) then
      e = real(eps, real64)
      flipped = v_max < v_min
      if (flipped) then
         sw = v_min
         v_min = v_max
         v_max = sw
      endif
      fmin = real(v_min, real64)
      if (abs(real(v_min, real64)) < e) fmin = real(merge(-eps, eps, v_min < 0_int64), real64)
      fmax = real(v_max, real64)
      if (abs(real(v_max, real64)) < e) fmax = real(merge(-eps, eps, v_max < 0_int64), real64)
      if (v_min == 0_int64 .and. v_max < 0_int64) then
         fmin = real(-eps, real64)
      elseif (v_max == 0_int64 .and. v_min < 0_int64) then
         fmax = real(-eps, real64)
      endif
      fvc = real(vc, real64)
      if (fvc <= fmin) then
         r = 0.0_real32
      elseif (fvc >= fmax) then
         r = 1.0_real32
      elseif (real(v_min, real64) * real(v_max, real64) < 0.0_real64) then
         zc = (-real(v_min, real32)) / (real(v_max, real32) - real(v_min, real32))
         zl = zc - deadzone
         zr = zc + deadzone
         if (v == 0_int64) then
            r = zc
         elseif (v < 0_int64) then
            a = c_log((-fvc) / e)
            b = c_log((-fmin) / e)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zl
            else
               r = (1.0_real32 - real(a / b, real32)) * zl
            endif
         else
            a = c_log(fvc / e)
            b = c_log(fmax / e)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zr
            else
               r = zr + (real(a / b, real32) * (1.0_real32 - zr))
            endif
         endif
      elseif (v_min < 0_int64 .or. v_max < 0_int64) then
         a = c_log(fvc / fmax)
         b = c_log(fmin / fmax)
         r = 1.0_real32 - real(a / b, real32)
      else
         a = c_log(fvc / fmin)
         b = c_log(fmax / fmin)
         r = real(a / b, real32)
      endif
      if (flipped) r = 1.0_real32 - r
   else
      r = real(real(wsub64(vc, v_min), real64) / real(wsub64(v_max, v_min), real64), real32)
   endif
   endfunction ratio_i64

   pure function ratio_r32(v, v_min0, v_max0, eps, deadzone) result(r)
   !< `ScaleRatioFromValueT<float, float, float>`.
   real(real32), intent(in) :: v        !< Value.
   real(real32), intent(in) :: v_min0   !< Range start.
   real(real32), intent(in) :: v_max0   !< Range end.
   real(real32), intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32), intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   real(real32)             :: r        !< Position, 0 to 1.
   real(real32)             :: v_min, v_max, vc, sw !< Range (swapped if backwards), clamped value, swap.
   real(real32)             :: fmin, fmax, zc, zl, zr, a, b !< Fudged range, zero point, logarithms.
   logical                  :: flipped  !< Range backwards.

   r = 0.0_real32
   v_min = v_min0
   v_max = v_max0
   if (v_min == v_max) return
   if (v_min < v_max) then
      vc = clamp_f(v, v_min, v_max)
   else
      vc = clamp_f(v, v_max, v_min)
   endif
   if (eps > 0.0_real32) then
      flipped = v_max < v_min
      if (flipped) then
         sw = v_min
         v_min = v_max
         v_max = sw
      endif
      fmin = v_min
      if (abs(v_min) < eps) fmin = merge(-eps, eps, v_min < 0.0_real32)
      fmax = v_max
      if (abs(v_max) < eps) fmax = merge(-eps, eps, v_max < 0.0_real32)
      if (v_min == 0.0_real32 .and. v_max < 0.0_real32) then
         fmin = -eps
      elseif (v_max == 0.0_real32 .and. v_min < 0.0_real32) then
         fmax = -eps
      endif
      if (vc <= fmin) then
         r = 0.0_real32
      elseif (vc >= fmax) then
         r = 1.0_real32
      elseif (v_min * v_max < 0.0_real32) then
         zc = (-v_min) / (v_max - v_min)
         zl = zc - deadzone
         zr = zc + deadzone
         if (v == 0.0_real32) then
            r = zc
         elseif (v < 0.0_real32) then
            a = log_ratio_f((-vc), eps)
            b = log_ratio_f((-fmin), eps)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zl
            else
               r = (1.0_real32 - (a / b)) * zl
            endif
         else
            a = log_ratio_f(vc, eps)
            b = log_ratio_f(fmax, eps)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zr
            else
               r = zr + ((a / b) * (1.0_real32 - zr))
            endif
         endif
      elseif (v_min < 0.0_real32 .or. v_max < 0.0_real32) then
         a = log_ratio_f(vc, fmax)
         b = log_ratio_f(fmin, fmax)
         r = 1.0_real32 - (a / b)
      else
         a = log_ratio_f(vc, fmin)
         b = log_ratio_f(fmax, fmin)
         r = a / b
      endif
      if (flipped) r = 1.0_real32 - r
   else
      r = (vc - v_min) / (v_max - v_min)
   endif
   endfunction ratio_r32

   pure function ratio_r64(v, v_min0, v_max0, eps, deadzone) result(r)
   !< `ScaleRatioFromValueT<double, double, double>`.
   real(real64), intent(in) :: v        !< Value.
   real(real64), intent(in) :: v_min0   !< Range start.
   real(real64), intent(in) :: v_max0   !< Range end.
   real(real32), intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32), intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   real(real32)             :: r        !< Position, 0 to 1.
   real(real64)             :: v_min, v_max, vc, sw !< Range (swapped if backwards), clamped value, swap.
   real(real64)             :: fmin, fmax, e, a, b !< Fudged range, epsilon, logarithms.
   real(real32)             :: zc, zl, zr !< Zero point.
   logical                  :: flipped  !< Range backwards.

   r = 0.0_real32
   v_min = v_min0
   v_max = v_max0
   if (v_min == v_max) return
   if (v_min < v_max) then
      vc = clamp_d(v, v_min, v_max)
   else
      vc = clamp_d(v, v_max, v_min)
   endif
   if (eps > 0.0_real32) then
      e = real(eps, real64)
      flipped = v_max < v_min
      if (flipped) then
         sw = v_min
         v_min = v_max
         v_max = sw
      endif
      fmin = v_min
      if (abs(v_min) < e) fmin = real(merge(-eps, eps, v_min < 0.0_real64), real64)
      fmax = v_max
      if (abs(v_max) < e) fmax = real(merge(-eps, eps, v_max < 0.0_real64), real64)
      if (v_min == 0.0_real64 .and. v_max < 0.0_real64) then
         fmin = real(-eps, real64)
      elseif (v_max == 0.0_real64 .and. v_min < 0.0_real64) then
         fmax = real(-eps, real64)
      endif
      if (vc <= fmin) then
         r = 0.0_real32
      elseif (vc >= fmax) then
         r = 1.0_real32
      elseif (v_min * v_max < 0.0_real64) then
         zc = (-real(v_min, real32)) / (real(v_max, real32) - real(v_min, real32))
         zl = zc - deadzone
         zr = zc + deadzone
         if (v == 0.0_real64) then
            r = zc
         elseif (v < 0.0_real64) then
            a = c_log((-vc) / e)
            b = c_log((-fmin) / e)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zl
            else
               r = (1.0_real32 - real(a / b, real32)) * zl
            endif
         else
            a = c_log(vc / e)
            b = c_log(fmax / e)
            if (b == 0) then ! the side collapsed to the epsilon (no logarithmic span): the value counts as 0
               r = zr
            else
               r = zr + (real(a / b, real32) * (1.0_real32 - zr))
            endif
         endif
      elseif (v_min < 0.0_real64 .or. v_max < 0.0_real64) then
         a = c_log(vc / fmax)
         b = c_log(fmin / fmax)
         r = 1.0_real32 - real(a / b, real32)
      else
         a = c_log(vc / fmin)
         b = c_log(fmax / fmin)
         r = real(a / b, real32)
      endif
      if (flipped) r = 1.0_real32 - r
   else
      r = real((vc - v_min) / (v_max - v_min), real32)
   endif
   endfunction ratio_r64

   pure function clamp_f(v, mn, mx) result(r)
   !< `ImClamp(float)`: `v < mn ? mn : v > mx ? mx : v`.
   real(real32), intent(in) :: v  !< Value.
   real(real32), intent(in) :: mn !< Lower bound.
   real(real32), intent(in) :: mx !< Upper bound.
   real(real32)             :: r  !< Clamped.

   r = v
   if (lt_r32(v, mn)) then
      r = mn
   elseif (lt_r32(mx, v)) then
      r = mx
   endif
   endfunction clamp_f

   pure function clamp_d(v, mn, mx) result(r)
   !< `ImClamp<double>`: `v < mn ? mn : v > mx ? mx : v`.
   real(real64), intent(in) :: v  !< Value.
   real(real64), intent(in) :: mn !< Lower bound.
   real(real64), intent(in) :: mx !< Upper bound.
   real(real64)             :: r  !< Clamped.

   r = v
   if (lt_r64(v, mn)) then
      r = mn
   elseif (lt_r64(mx, v)) then
      r = mx
   endif
   endfunction clamp_d

   ! ScaleValueFromRatioT
   !
   ! Not Dear ImGui's on one point: a logarithmic range from 0 to a negative end, written backwards ((0 .. -16)), ends
   ! at -epsilon as the same range written forwards ((-16 .. 0)) does. Dear ImGui tests only the forward form: the
   ! backward one kept +epsilon after the swap, and the power of a negative base gave NaN (an integer slider then took
   ! INT of NaN, a value the standard leaves undefined). The ratios (ScaleRatioFromValueT) swap the range first and
   ! were right. Reported on szaghi/figure#20.

   pure function value_i32(t, v_min, v_max, eps, deadzone) result(r)
   !< `ScaleValueFromRatioT<int, int, float>`.
   real(real32),   intent(in) :: t        !< Position, 0 to 1.
   integer(int32), intent(in) :: v_min    !< Range start.
   integer(int32), intent(in) :: v_max    !< Range end.
   real(real32),   intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32),   intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   integer(int32)             :: r        !< Value.
   real(real32)               :: fmin, fmax, sw, tf, zc, zl, zr, p, x !< Fudged range, swap, t flipped, zero point.
   logical                    :: flipped  !< Range backwards.

   r = v_min
   if (t <= 0.0_real32 .or. v_min == v_max) return
   r = v_max
   if (t >= 1.0_real32) return
   r = 0_int32
   if (eps > 0.0_real32) then
      fmin = real(v_min, real32)
      if (abs(real(v_min, real32)) < eps) fmin = merge(-eps, eps, v_min < 0_int32)
      fmax = real(v_max, real32)
      if (abs(real(v_max, real32)) < eps) fmax = merge(-eps, eps, v_max < 0_int32)
      flipped = v_max < v_min
      if (flipped) then
         sw = fmin
         fmin = fmax
         fmax = sw
      endif
      if ((v_max == 0_int32 .and. v_min < 0_int32) .or. (v_min == 0_int32 .and. v_max < 0_int32)) fmax = -eps
      tf = t
      if (flipped) tf = 1.0_real32 - t
      if (real(v_min, real32) * real(v_max, real32) < 0.0_real32) then
         zc = (-real(min(v_min, v_max), real32)) / abs(real(v_max, real32) - real(v_min, real32))
         zl = zc - deadzone
         zr = zc + deadzone
         if (tf >= zl .and. tf <= zr) then
            r = 0_int32
         elseif (tf < zc) then
            x = 1.0_real32 - (tf / zl)
            p = c_powf((-fmin) / eps, x)
            r = int(-(eps * p), int32)
         else
            x = (tf - zr) / (1.0_real32 - zr)
            p = c_powf(fmax / eps, x)
            r = int(eps * p, int32)
         endif
      elseif (v_min < 0_int32 .or. v_max < 0_int32) then
         p = c_powf(fmin / fmax, 1.0_real32 - tf)
         r = int(-((-fmax) * p), int32)
      else
         p = c_powf(fmax / fmin, tf)
         r = int(fmin * p, int32)
      endif
   else ! the off by half a unit so that the click matches the grab
      x = real(wsub32(v_max, v_min), real32) * t
      x = x + merge(-0.5_real32, 0.5_real32, v_min > v_max)
      r = wadd32(v_min, int(x, int32))
   endif
   endfunction value_i32

   pure function value_i64(t, v_min, v_max, eps, deadzone) result(r)
   !< `ScaleValueFromRatioT<long long, long long, double>`.
   real(real32),   intent(in) :: t        !< Position, 0 to 1.
   integer(int64), intent(in) :: v_min    !< Range start.
   integer(int64), intent(in) :: v_max    !< Range end.
   real(real32),   intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32),   intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   integer(int64)             :: r        !< Value.
   real(real64)               :: fmin, fmax, sw, e, p, x !< Fudged range, swap, epsilon, power.
   real(real32)               :: tf, zc, zl, zr, y !< t flipped, zero point, exponent.
   logical                    :: flipped  !< Range backwards.

   r = v_min
   if (t <= 0.0_real32 .or. v_min == v_max) return
   r = v_max
   if (t >= 1.0_real32) return
   r = 0_int64
   if (eps > 0.0_real32) then
      e = real(eps, real64)
      fmin = real(v_min, real64)
      if (abs(real(v_min, real64)) < e) fmin = real(merge(-eps, eps, v_min < 0_int64), real64)
      fmax = real(v_max, real64)
      if (abs(real(v_max, real64)) < e) fmax = real(merge(-eps, eps, v_max < 0_int64), real64)
      flipped = v_max < v_min
      if (flipped) then
         sw = fmin
         fmin = fmax
         fmax = sw
      endif
      if ((v_max == 0_int64 .and. v_min < 0_int64) .or. (v_min == 0_int64 .and. v_max < 0_int64)) &
         fmax = real(-eps, real64)
      tf = t
      if (flipped) tf = 1.0_real32 - t
      if (real(v_min, real64) * real(v_max, real64) < 0.0_real64) then
         zc = (-real(min(v_min, v_max), real32)) / abs(real(v_max, real32) - real(v_min, real32))
         zl = zc - deadzone
         zr = zc + deadzone
         if (tf >= zl .and. tf <= zr) then
            r = 0_int64
         elseif (tf < zc) then
            y = 1.0_real32 - (tf / zl)
            p = c_pow((-fmin) / e, real(y, real64))
            r = int(-(e * p), int64)
         else
            y = (tf - zr) / (1.0_real32 - zr)
            p = c_pow(fmax / e, real(y, real64))
            r = int(e * p, int64)
         endif
      elseif (v_min < 0_int64 .or. v_max < 0_int64) then
         y = 1.0_real32 - tf
         p = c_pow(fmin / fmax, real(y, real64))
         r = int(-((-fmax) * p), int64)
      else
         p = c_pow(fmax / fmin, real(tf, real64))
         r = int(fmin * p, int64)
      endif
   else
      x = real(wsub64(v_max, v_min), real64) * real(t, real64)
      x = x + merge(-0.5_real64, 0.5_real64, v_min > v_max)
      r = wadd64(v_min, int(x, int64))
   endif
   endfunction value_i64

   pure function value_r32(t, v_min, v_max, eps, deadzone) result(r)
   !< `ScaleValueFromRatioT<float, float, float>`.
   real(real32), intent(in) :: t        !< Position, 0 to 1.
   real(real32), intent(in) :: v_min    !< Range start.
   real(real32), intent(in) :: v_max    !< Range end.
   real(real32), intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32), intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   real(real32)             :: r        !< Value.
   real(real32)             :: fmin, fmax, sw, tf, zc, zl, zr, p, x !< Fudged range, swap, t flipped, zero point.
   logical                  :: flipped  !< Range backwards.

   r = v_min
   if (t <= 0.0_real32 .or. v_min == v_max) return
   r = v_max
   if (t >= 1.0_real32) return
   r = 0.0_real32
   if (eps > 0.0_real32) then
      fmin = v_min
      if (abs(v_min) < eps) fmin = merge(-eps, eps, v_min < 0.0_real32)
      fmax = v_max
      if (abs(v_max) < eps) fmax = merge(-eps, eps, v_max < 0.0_real32)
      flipped = v_max < v_min
      if (flipped) then
         sw = fmin
         fmin = fmax
         fmax = sw
      endif
      if ((v_max == 0.0_real32 .and. v_min < 0.0_real32) .or. (v_min == 0.0_real32 .and. v_max < 0.0_real32)) &
         fmax = -eps
      tf = t
      if (flipped) tf = 1.0_real32 - t
      if (v_min * v_max < 0.0_real32) then
         zc = (-fmin_f(v_min, v_max)) / abs(v_max - v_min)
         zl = zc - deadzone
         zr = zc + deadzone
         if (tf >= zl .and. tf <= zr) then
            r = 0.0_real32
         elseif (tf < zc) then
            x = 1.0_real32 - (tf / zl)
            p = c_powf((-fmin) / eps, x)
            r = -(eps * p)
         else
            x = (tf - zr) / (1.0_real32 - zr)
            p = c_powf(fmax / eps, x)
            r = eps * p
         endif
      elseif (v_min < 0.0_real32 .or. v_max < 0.0_real32) then
         p = c_powf(fmin / fmax, 1.0_real32 - tf)
         r = fmax * p ! (C's `-(-v_max_fudged * pow)`, as g++ folds it: a NaN keeps the sign `pow` gave it)
      else
         p = c_powf(fmax / fmin, tf)
         r = fmin * p
      endif
   else
      r = lerp_f(v_min, v_max, t)
   endif
   endfunction value_r32

   pure function value_r64(t, v_min, v_max, eps, deadzone) result(r)
   !< `ScaleValueFromRatioT<double, double, double>`: linear in single precision (`ImLerp<double>` of a float `t` is
   !< `(float)a + (float)(b - a) * t`).
   real(real32), intent(in) :: t        !< Position, 0 to 1.
   real(real64), intent(in) :: v_min    !< Range start.
   real(real64), intent(in) :: v_max    !< Range end.
   real(real32), intent(in) :: eps      !< Logarithmic zero epsilon (0: linear).
   real(real32), intent(in) :: deadzone !< Half the dead zone around zero (parametric).
   real(real64)             :: r        !< Value.
   real(real64)             :: fmin, fmax, sw, e, p !< Fudged range, swap, epsilon, power.
   real(real32)             :: tf, zc, zl, zr, y !< t flipped, zero point, exponent.
   logical                  :: flipped  !< Range backwards.

   r = v_min
   if (t <= 0.0_real32 .or. v_min == v_max) return
   r = v_max
   if (t >= 1.0_real32) return
   r = 0.0_real64
   if (eps > 0.0_real32) then
      e = real(eps, real64)
      fmin = v_min
      if (abs(v_min) < e) fmin = real(merge(-eps, eps, v_min < 0.0_real64), real64)
      fmax = v_max
      if (abs(v_max) < e) fmax = real(merge(-eps, eps, v_max < 0.0_real64), real64)
      flipped = v_max < v_min
      if (flipped) then
         sw = fmin
         fmin = fmax
         fmax = sw
      endif
      if ((v_max == 0.0_real64 .and. v_min < 0.0_real64) .or. (v_min == 0.0_real64 .and. v_max < 0.0_real64)) &
         fmax = real(-eps, real64)
      tf = t
      if (flipped) tf = 1.0_real32 - t
      if (v_min * v_max < 0.0_real64) then
         zc = (-real(min(v_min, v_max), real32)) / abs(real(v_max, real32) - real(v_min, real32))
         zl = zc - deadzone
         zr = zc + deadzone
         if (tf >= zl .and. tf <= zr) then
            r = 0.0_real64
         elseif (tf < zc) then
            y = 1.0_real32 - (tf / zl)
            p = c_pow((-fmin) / e, real(y, real64))
            r = -(e * p)
         else
            y = (tf - zr) / (1.0_real32 - zr)
            p = c_pow(fmax / e, real(y, real64))
            r = e * p
         endif
      elseif (v_min < 0.0_real64 .or. v_max < 0.0_real64) then
         y = 1.0_real32 - tf
         p = c_pow(fmin / fmax, real(y, real64))
         r = fmax * p ! (C's `-(-v_max_fudged * pow)`, as g++ folds it: a NaN keeps the sign `pow` gave it)
      else
         p = c_pow(fmax / fmin, real(tf, real64))
         r = fmin * p
      endif
   else
      y = real(v_max - v_min, real32)
      y = y * t
      y = real(v_min, real32) + y
      r = real(y, real64)
   endif
   endfunction value_r64

   ! DragBehaviorT

   pure subroutine drag_delta(flags, v_speed0, input, adjust, format, floating)
   !< The drag's delta on this frame before the logarithmic scaling: the mouse delta on the axis (Alt slower, Shift
   !< faster, unless `NoSpeedTweaks`), or the arrows' presses (P23: Ctrl slower, Shift faster; the speed at least the
   !< format's smallest step), times the speed, negated on a vertical drag (up is more).
   integer(int32),      intent(in)  :: flags    !< Slider flags.
   real(real32),        intent(in)  :: v_speed0 !< Speed.
   type(ui_drag_input), intent(in)  :: input    !< The frame's input.
   real(real32),        intent(out) :: adjust   !< Delta.
   character(len=*),    intent(in)  :: format   !< The widget's format.
   logical,             intent(in)  :: floating !< A real data type.
   integer(int32)                   :: axis     !< 1 (x) or 2 (y).
   integer(int32)                   :: dp       !< Decimal precision.
   real(real32)                     :: v_speed  !< Speed.
   real(real32)                     :: factor   !< Tweak factor.

   axis = merge(2_int32, 1_int32, flag(flags, UI_SLIDER_FLAGS_VERTICAL))
   v_speed = v_speed0
   adjust = 0.0_real32
   if (input%dragging) then
      adjust = input%mouse_delta(axis)
      if (input%key_alt .and. .not. flag(flags, UI_SLIDER_FLAGS_NO_SPEED_TWEAKS)) &
         adjust = adjust * (1.0_real32 / 100.0_real32)
      if (input%key_shift .and. .not. flag(flags, UI_SLIDER_FLAGS_NO_SPEED_TWEAKS)) adjust = adjust * 10.0_real32
   elseif (input%keyboard) then
      dp = 0_int32
      if (floating) dp = ui_parse_format_precision(format, 3_int32)
      factor = 1.0_real32
      if (.not. flag(flags, UI_SLIDER_FLAGS_NO_SPEED_TWEAKS)) then
         if (input%tweak_slow) then
            factor = 1.0_real32 / 10.0_real32
         elseif (input%tweak_fast) then
            factor = 10.0_real32
         endif
      endif
      adjust = input%nav_amount(axis) * factor
      v_speed = fmax_f(v_speed, minimum_step(dp))
   endif
   adjust = adjust * v_speed
   if (axis == 2_int32) adjust = -adjust
   endsubroutine drag_delta

   pure subroutine drag_accumulate(input, past, adjust, state)
   !< The accumulator on this frame: reset on activation or when pushing past a bound, else the delta added.
   type(ui_drag_input), intent(in)    :: input  !< The frame's input.
   logical,             intent(in)    :: past   !< Already past a bound and pushing outward.
   real(real32),        intent(in)    :: adjust !< Delta.
   type(ui_drag_state), intent(inout) :: state  !< Accumulator.

   if (input%just_activated .or. past) then
      state%accum = 0.0_real32
      state%dirty = .false.
   elseif (adjust /= 0.0_real32) then
      state%accum = state%accum + adjust
      state%dirty = .true.
   endif
   endsubroutine drag_accumulate

   pure subroutine drag_i32(v, v_speed0, v_min, v_max, format, flags, input, state, changed)
   !< `DragBehaviorT<int, int, float>` on a frame (`IM_S32_MIN`, `IM_S32_MAX` for an unbounded drag).
   integer(int32),      intent(inout) :: v        !< Value.
   real(real32),        intent(in)    :: v_speed0 !< Speed (0: the range over 100).
   integer(int32),      intent(in)    :: v_min    !< Lower bound.
   integer(int32),      intent(in)    :: v_max    !< Upper bound.
   character(len=*),    intent(in)    :: format   !< The widget's format.
   integer(int32),      intent(in)    :: flags    !< Slider flags.
   type(ui_drag_input), intent(in)    :: input    !< The frame's input.
   type(ui_drag_state), intent(inout) :: state    !< Accumulator.
   logical,             intent(out)   :: changed  !< The value changed.
   logical                            :: bounded, wrapped, logarithmic, past !< Range kinds, pushing outward.
   real(real32)                       :: v_speed, adjust, eps, p_old, p_new, range_f !< Speed, delta, epsilon.
   integer(int32)                     :: v_cur, rng, off !< New value, wrap range, offset.

   changed = .false.
   if (flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) return
   bounded = v_min < v_max .or. (v_min == v_max .and. (v_min /= 0_int32 .or. flag(flags, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE)))
   wrapped = bounded .and. flag(flags, UI_SLIDER_FLAGS_WRAP_AROUND)
   logarithmic = flag(flags, UI_SLIDER_FLAGS_LOGARITHMIC)
   range_f = real(wsub32(v_max, v_min), real32)
   v_speed = v_speed0
   if (v_speed == 0.0_real32 .and. bounded .and. range_f < FLT_MAX) v_speed = range_f * input%speed_default_ratio
   call drag_delta(flags, v_speed, input, adjust, format, .false.)
   if (logarithmic .and. range_f < FLT_MAX .and. range_f > 0.000001_real32) adjust = adjust / range_f
   past = bounded .and. .not. wrapped .and. ((v >= v_max .and. adjust > 0.0_real32) .or. &
                                             (v <= v_min .and. adjust < 0.0_real32))
   call drag_accumulate(input, past, adjust, state)
   if (.not. state%dirty) return
   v_cur = v
   p_old = 0.0_real32
   eps = 0.0_real32
   if (logarithmic) then
      eps = ui_log_zero_epsilon(format, .false.)
      p_old = ratio_i32(v_cur, v_min, v_max, eps, 0.0_real32)
      p_new = p_old + state%accum
      v_cur = value_i32(p_new, v_min, v_max, eps, 0.0_real32)
   else
      v_cur = wadd32(v_cur, int(state%accum, int32))
   endif
   state%dirty = .false.
   if (logarithmic) then
      p_new = ratio_i32(v_cur, v_min, v_max, eps, 0.0_real32)
      state%accum = state%accum - (p_new - p_old)
   else
      state%accum = state%accum - real(wsub32(v_cur, v), real32)
   endif
   if (v /= v_cur .and. bounded) then
      if (wrapped) then
         rng = wadd32(wsub32(v_max, v_min), 1_int32)
         off = mod(wsub32(v_cur, v_min), rng)
         if (off < 0_int32) off = wadd32(off, rng)
         v_cur = wadd32(v_min, off)
      else
         if (v_cur < v_min .or. (v_cur > v .and. adjust < 0.0_real32)) v_cur = v_min
         if (v_cur > v_max .or. (v_cur < v .and. adjust > 0.0_real32)) v_cur = v_max
      endif
   endif
   if (v == v_cur) return
   v = v_cur
   changed = .true.
   endsubroutine drag_i32

   pure subroutine drag_i64(v, v_speed0, v_min, v_max, format, flags, input, state, changed)
   !< `DragBehaviorT<long long, long long, double>` on a frame (`IM_S64_MIN`, `IM_S64_MAX` for an unbounded drag).
   integer(int64),      intent(inout) :: v        !< Value.
   real(real32),        intent(in)    :: v_speed0 !< Speed (0: the range over 100).
   integer(int64),      intent(in)    :: v_min    !< Lower bound.
   integer(int64),      intent(in)    :: v_max    !< Upper bound.
   character(len=*),    intent(in)    :: format   !< The widget's format.
   integer(int32),      intent(in)    :: flags    !< Slider flags.
   type(ui_drag_input), intent(in)    :: input    !< The frame's input.
   type(ui_drag_state), intent(inout) :: state    !< Accumulator.
   logical,             intent(out)   :: changed  !< The value changed.
   logical                            :: bounded, wrapped, logarithmic, past !< Range kinds, pushing outward.
   real(real32)                       :: v_speed, adjust, eps, p_new, range_f !< Speed, delta, epsilon.
   real(real64)                       :: p_old    !< The old position (FLOATTYPE).
   integer(int64)                     :: v_cur, rng, off !< New value, wrap range, offset.

   changed = .false.
   if (flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) return
   bounded = v_min < v_max .or. (v_min == v_max .and. (v_min /= 0_int64 .or. flag(flags, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE)))
   wrapped = bounded .and. flag(flags, UI_SLIDER_FLAGS_WRAP_AROUND)
   logarithmic = flag(flags, UI_SLIDER_FLAGS_LOGARITHMIC)
   range_f = real(wsub64(v_max, v_min), real32)
   v_speed = v_speed0
   if (v_speed == 0.0_real32 .and. bounded .and. range_f < FLT_MAX) v_speed = range_f * input%speed_default_ratio
   call drag_delta(flags, v_speed, input, adjust, format, .false.)
   if (logarithmic .and. range_f < FLT_MAX .and. range_f > 0.000001_real32) adjust = adjust / range_f
   past = bounded .and. .not. wrapped .and. ((v >= v_max .and. adjust > 0.0_real32) .or. &
                                             (v <= v_min .and. adjust < 0.0_real32))
   call drag_accumulate(input, past, adjust, state)
   if (.not. state%dirty) return
   v_cur = v
   p_old = 0.0_real64
   eps = 0.0_real32
   if (logarithmic) then
      eps = ui_log_zero_epsilon(format, .false.)
      p_new = ratio_i64(v_cur, v_min, v_max, eps, 0.0_real32)
      p_old = real(p_new, real64)
      p_new = p_new + state%accum
      v_cur = value_i64(p_new, v_min, v_max, eps, 0.0_real32)
   else
      v_cur = wadd64(v_cur, int(state%accum, int64))
   endif
   state%dirty = .false.
   if (logarithmic) then
      p_new = ratio_i64(v_cur, v_min, v_max, eps, 0.0_real32)
      state%accum = state%accum - real(real(p_new, real64) - p_old, real32)
   else
      state%accum = state%accum - real(wsub64(v_cur, v), real32)
   endif
   if (v /= v_cur .and. bounded) then
      if (wrapped) then
         rng = wadd64(wsub64(v_max, v_min), 1_int64)
         off = mod(wsub64(v_cur, v_min), rng)
         if (off < 0_int64) off = wadd64(off, rng)
         v_cur = wadd64(v_min, off)
      else
         if (v_cur < v_min .or. (v_cur > v .and. adjust < 0.0_real32)) v_cur = v_min
         if (v_cur > v_max .or. (v_cur < v .and. adjust > 0.0_real32)) v_cur = v_max
      endif
   endif
   if (v == v_cur) return
   v = v_cur
   changed = .true.
   endsubroutine drag_i64

   pure subroutine drag_r32(v, v_speed0, v_min, v_max, format, flags, input, state, changed)
   !< `DragBehaviorT<float, float, float>` on a frame (`-FLT_MAX`, `FLT_MAX` for an unbounded drag).
   real(real32),        intent(inout) :: v        !< Value.
   real(real32),        intent(in)    :: v_speed0 !< Speed (0: the range over 100).
   real(real32),        intent(in)    :: v_min    !< Lower bound.
   real(real32),        intent(in)    :: v_max    !< Upper bound.
   character(len=*),    intent(in)    :: format   !< The widget's format.
   integer(int32),      intent(in)    :: flags    !< Slider flags.
   type(ui_drag_input), intent(in)    :: input    !< The frame's input.
   type(ui_drag_state), intent(inout) :: state    !< Accumulator.
   logical,             intent(out)   :: changed  !< The value changed.
   logical                            :: bounded, wrapped, logarithmic, past !< Range kinds, pushing outward.
   real(real32)                       :: v_speed, adjust, eps, p_old, p_new, range_f !< Speed, delta, epsilon.
   real(real32)                       :: v_cur, rng, off !< New value, wrap range, offset.

   changed = .false.
   if (flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) return
   bounded = v_min < v_max .or. (v_min == v_max .and. (v_min /= 0.0_real32 .or. &
                                                       flag(flags, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE)))
   wrapped = bounded .and. flag(flags, UI_SLIDER_FLAGS_WRAP_AROUND)
   logarithmic = flag(flags, UI_SLIDER_FLAGS_LOGARITHMIC)
   range_f = range_r32(v_min, v_max)
   v_speed = v_speed0
   if (v_speed == 0.0_real32 .and. bounded .and. range_f < FLT_MAX) v_speed = range_f * input%speed_default_ratio
   call drag_delta(flags, v_speed, input, adjust, format, .true.)
   if (logarithmic .and. range_f < FLT_MAX .and. range_f > 0.000001_real32) adjust = adjust / range_f
   past = bounded .and. .not. wrapped .and. ((v >= v_max .and. adjust > 0.0_real32) .or. &
                                             (v <= v_min .and. adjust < 0.0_real32))
   call drag_accumulate(input, past, adjust, state)
   if (.not. state%dirty) return
   v_cur = v
   p_old = 0.0_real32
   eps = 0.0_real32
   if (logarithmic) then
      eps = ui_log_zero_epsilon(format, .true.)
      p_old = ratio_r32(v_cur, v_min, v_max, eps, 0.0_real32)
      p_new = p_old + state%accum
      v_cur = value_r32(p_new, v_min, v_max, eps, 0.0_real32)
   else
      v_cur = v_cur + state%accum
   endif
   if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_cur = ui_round_scalar_with_format(format, v_cur)
   state%dirty = .false.
   if (logarithmic) then
      p_new = ratio_r32(v_cur, v_min, v_max, eps, 0.0_real32)
      state%accum = state%accum - (p_new - p_old)
   else
      state%accum = state%accum - (v_cur - v)
   endif
   if (v_cur == 0.0_real32) v_cur = transfer(0_int32, v_cur) ! the sign of a zero lost (bits: no signed-zero folding)
   if (v /= v_cur .and. bounded) then
      if (wrapped) then
         rng = range_r32(v_min, v_max)
         off = c_fmodf(v_cur - v_min, rng)
         if (off < 0.0_real32) off = off + rng
         v_cur = v_min + off
      elseif (.not. ieee_is_nan(v_cur)) then ! (a NaN fails both tests in C; nvfortran 26.9 -O2 makes the two a max
         if (v_cur < v_min) v_cur = v_min    ! and a min that return the bound for a NaN)
         if (v_cur > v_max) v_cur = v_max
      endif
   endif
   if (v == v_cur) return
   v = v_cur
   changed = .true.
   endsubroutine drag_r32

   pure subroutine drag_r64(v, v_speed0, v_min, v_max, format, flags, input, state, changed)
   !< `DragBehaviorT<double, double, double>` on a frame (`-DBL_MAX`, `DBL_MAX` for an unbounded drag).
   real(real64),        intent(inout) :: v        !< Value.
   real(real32),        intent(in)    :: v_speed0 !< Speed (0: the range over 100).
   real(real64),        intent(in)    :: v_min    !< Lower bound.
   real(real64),        intent(in)    :: v_max    !< Upper bound.
   character(len=*),    intent(in)    :: format   !< The widget's format.
   integer(int32),      intent(in)    :: flags    !< Slider flags.
   type(ui_drag_input), intent(in)    :: input    !< The frame's input.
   type(ui_drag_state), intent(inout) :: state    !< Accumulator.
   logical,             intent(out)   :: changed  !< The value changed.
   logical                            :: bounded, wrapped, logarithmic, past !< Range kinds, pushing outward.
   real(real32)                       :: v_speed, adjust, eps, p_new !< Speed, delta, epsilon, new position.
   real(real64)                       :: p_old, range_d !< The old position (FLOATTYPE), the range.
   real(real64)                       :: v_cur, rng, off !< New value, wrap range, offset.

   changed = .false.
   if (flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) return
   bounded = v_min < v_max .or. (v_min == v_max .and. (v_min /= 0.0_real64 .or. &
                                                       flag(flags, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE)))
   wrapped = bounded .and. flag(flags, UI_SLIDER_FLAGS_WRAP_AROUND)
   logarithmic = flag(flags, UI_SLIDER_FLAGS_LOGARITHMIC)
   range_d = range_r64(v_min, v_max)
   v_speed = v_speed0
   if (v_speed == 0.0_real32 .and. bounded .and. range_d < real(FLT_MAX, real64)) &
      v_speed = real(range_d * real(input%speed_default_ratio, real64), real32)
   call drag_delta(flags, v_speed, input, adjust, format, .true.)
   if (logarithmic .and. range_d < real(FLT_MAX, real64) .and. range_d > real(0.000001_real32, real64)) &
      adjust = adjust / real(range_d, real32)
   past = bounded .and. .not. wrapped .and. ((v >= v_max .and. adjust > 0.0_real32) .or. &
                                             (v <= v_min .and. adjust < 0.0_real32))
   call drag_accumulate(input, past, adjust, state)
   if (.not. state%dirty) return
   v_cur = v
   p_old = 0.0_real64
   eps = 0.0_real32
   if (logarithmic) then
      eps = ui_log_zero_epsilon(format, .true.)
      p_new = ratio_r64(v_cur, v_min, v_max, eps, 0.0_real32)
      p_old = real(p_new, real64)
      p_new = p_new + state%accum
      v_cur = value_r64(p_new, v_min, v_max, eps, 0.0_real32)
   else
      v_cur = v_cur + real(state%accum, real64)
   endif
   if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_cur = ui_round_scalar_with_format(format, v_cur)
   state%dirty = .false.
   if (logarithmic) then
      p_new = ratio_r64(v_cur, v_min, v_max, eps, 0.0_real32)
      state%accum = state%accum - real(real(p_new, real64) - p_old, real32)
   else
      state%accum = state%accum - real(v_cur - v, real32)
   endif
   if (v_cur == 0.0_real64) v_cur = transfer(0_int64, v_cur) ! the sign of a zero lost (bits: no signed-zero folding)
   if (v /= v_cur .and. bounded) then
      if (wrapped) then ! ImMod(double, double) is fmodf of the floats
         rng = range_r64(v_min, v_max)
         off = real(c_fmodf(real(v_cur - v_min, real32), real(rng, real32)), real64)
         if (off < 0.0_real64) off = off + rng
         v_cur = v_min + off
      elseif (.not. ieee_is_nan(v_cur)) then ! (a NaN fails both tests in C; nvfortran 26.9 -O2 makes the two a max
         if (v_cur < v_min) v_cur = v_min    ! and a min that return the bound for a NaN)
         if (v_cur > v_max) v_cur = v_max
      endif
   endif
   if (v == v_cur) return
   v = v_cur
   changed = .true.
   endsubroutine drag_r64

   ! SliderBehaviorT

   pure subroutine slider_geometry(bb, axis, range_f, integer_range, input, flags, format, floating, slider_sz, grab_sz, &
                                   usable_sz, pos_min, pos_max, eps, deadzone)
   !< The slider's geometry on its axis: the grab's size, the usable length and its ends; the logarithmic epsilon and
   !< dead zone.
   real(real32),          intent(in)  :: bb(4)         !< Frame: min x, min y, max x, max y.
   integer(int32),        intent(in)  :: axis          !< 1 (x) or 2 (y).
   real(real32),          intent(in)  :: range_f       !< `v_range_f`: the range's length as a float.
   logical,               intent(in)  :: integer_range !< An integer data type.
   type(ui_slider_input), intent(in)  :: input         !< The frame's input (the style).
   integer(int32),        intent(in)  :: flags         !< Slider flags.
   character(len=*),      intent(in)  :: format        !< The widget's format.
   logical,               intent(in)  :: floating      !< A real data type.
   real(real32),          intent(out) :: slider_sz     !< Length less the padding.
   real(real32),          intent(out) :: grab_sz       !< Grab size.
   real(real32),          intent(out) :: usable_sz     !< Length the grab's centre travels.
   real(real32),          intent(out) :: pos_min       !< Its start.
   real(real32),          intent(out) :: pos_max       !< Its end.
   real(real32),          intent(out) :: eps           !< Logarithmic zero epsilon (0: linear).
   real(real32),          intent(out) :: deadzone      !< Half the dead zone (parametric).
   real(real32)                       :: h             !< Half the grab.

   slider_sz = (bb(axis + 2) - bb(axis)) - GRAB_PADDING * 2.0_real32
   grab_sz = input%grab_min_size
   if (integer_range .and. range_f >= 0.0_real32) grab_sz = fmax_f(slider_sz / (range_f + 1.0_real32), input%grab_min_size)
   grab_sz = fmin_f(grab_sz, slider_sz)
   usable_sz = slider_sz - grab_sz
   h = grab_sz * 0.5_real32
   pos_min = (bb(axis) + GRAB_PADDING) + h
   pos_max = (bb(axis + 2) - GRAB_PADDING) - h
   eps = 0.0_real32
   deadzone = 0.0_real32
   if (flag(flags, UI_SLIDER_FLAGS_LOGARITHMIC)) then
      eps = ui_log_zero_epsilon(format, floating)
      deadzone = (input%log_slider_deadzone * 0.5_real32) / fmax_f(usable_sz, 1.0_real32)
   endif
   endsubroutine slider_geometry

   pure subroutine slider_mouse(axis, grab_t, floating, grab_sz, usable_sz, pos_min, pos_max, input, state, clicked_t)
   !< The position under the mouse: on the activation frame the click's offset from the grab (a real slider clicked on
   !< its grab keeps it), then the mouse less that offset along the usable length, saturated.
   integer(int32),        intent(in)    :: axis      !< 1 (x) or 2 (y).
   real(real32),          intent(in)    :: grab_t    !< The value's position (before the click).
   logical,               intent(in)    :: floating  !< A real data type.
   real(real32),          intent(in)    :: grab_sz   !< Grab size.
   real(real32),          intent(in)    :: usable_sz !< Usable length.
   real(real32),          intent(in)    :: pos_min   !< Its start.
   real(real32),          intent(in)    :: pos_max   !< Its end.
   type(ui_slider_input), intent(in)    :: input     !< The frame's input.
   type(ui_slider_state), intent(inout) :: state     !< The click's offset.
   real(real32),          intent(out)   :: clicked_t !< Position under the mouse, 0 to 1.
   real(real32)                         :: mouse, t, grab_pos, h, d !< Mouse, flipped t, grab centre, half grab.
   logical                              :: around    !< Clicked on the grab.

   mouse = input%mouse_pos(axis)
   if (input%just_activated) then
      t = grab_t
      if (axis == 2_int32) t = 1.0_real32 - t
      grab_pos = lerp_f(pos_min, pos_max, t)
      h = grab_sz * 0.5_real32
      around = (mouse >= (grab_pos - h) - 1.0_real32) .and. (mouse <= (grab_pos + h) + 1.0_real32)
      state%grab_click_offset = 0.0_real32
      if (around .and. floating) state%grab_click_offset = mouse - grab_pos
   endif
   clicked_t = 0.0_real32
   if (usable_sz > 0.0_real32) then
      d = (mouse - state%grab_click_offset) - pos_min
      clicked_t = saturate(d / usable_sz)
   endif
   if (axis == 2_int32) clicked_t = 1.0_real32 - clicked_t
   endsubroutine slider_mouse

   pure subroutine slider_nav_accumulate(axis, range_f, dp, input, state)
   !< `SliderBehaviorT`'s keyboard step (P23): the arrows' presses in hundredths of the range (a tenth of that with the
   !< slow key; an integer slider of a range within 100, or slowed, by one unit), ten times with the fast key, added to
   !< the accumulator.
   integer(int32),        intent(in)    :: axis    !< 1 (x) or 2 (y).
   real(real32),          intent(in)    :: range_f !< The range's length.
   integer(int32),        intent(in)    :: dp      !< Decimal precision (0 for an integer type).
   type(ui_slider_input), intent(in)    :: input   !< The frame's input.
   type(ui_slider_state), intent(inout) :: state   !< Accumulator.
   real(real32)                         :: d       !< Step.

   d = input%nav_amount(axis)
   if (axis /= 1_int32) d = -d
   if (d == 0.0_real32) return
   if (dp > 0_int32) then
      d = d / 100.0_real32
      if (input%tweak_slow) d = d / 10.0_real32
   else
      if ((range_f >= -100.0_real32 .and. range_f <= 100.0_real32 .and. range_f /= 0.0_real32) .or. input%tweak_slow) then
         if (d < 0.0_real32) then
            d = -1.0_real32 / range_f
         else
            d = 1.0_real32 / range_f
         endif
      else
         d = d / 100.0_real32
      endif
   endif
   if (input%tweak_fast) d = d * 10.0_real32
   state%accum = state%accum + d
   state%accum_dirty = .true.
   endsubroutine slider_nav_accumulate

   pure function minimum_step(dp) result(step)
   !< `GetMinimumStepAtDecimalPrecision(decimal_precision)`.
   integer(int32), intent(in) :: dp   !< Decimal precision.
   real(real32)               :: step !< Smallest step.
   real(real32), parameter    :: STEPS(0:9) = [1.0_real32, 0.1_real32, 0.01_real32, 0.001_real32, 0.0001_real32, &
                                               0.00001_real32, 0.000001_real32, 0.0000001_real32, 0.00000001_real32, &
                                               0.000000001_real32] !< `min_steps`.

   if (dp < 0_int32) then
      step = tiny(1.0_real32)
   elseif (dp <= 9_int32) then
      step = STEPS(dp)
   else
      step = c_powf(10.0_real32, real(-dp, real32))
   endif
   endfunction minimum_step

   pure subroutine slider_grab(bb, axis, grab_t0, slider_sz, grab_sz, pos_min, pos_max, grab_bb)
   !< The grab's rectangle at a position (empty, at the frame's corner, when the slider is shorter than a pixel).
   real(real32),   intent(in)  :: bb(4)      !< Frame: min x, min y, max x, max y.
   integer(int32), intent(in)  :: axis       !< 1 (x) or 2 (y).
   real(real32),   intent(in)  :: grab_t0    !< The value's position.
   real(real32),   intent(in)  :: slider_sz  !< Length less the padding.
   real(real32),   intent(in)  :: grab_sz    !< Grab size.
   real(real32),   intent(in)  :: pos_min    !< Usable start.
   real(real32),   intent(in)  :: pos_max    !< Usable end.
   real(real32),   intent(out) :: grab_bb(4) !< Grab: min x, min y, max x, max y.
   real(real32)                :: t, grab_pos, h !< Flipped position, grab centre, half grab.

   if (slider_sz < 1.0_real32) then
      grab_bb = [bb(1), bb(2), bb(1), bb(2)]
      return
   endif
   t = grab_t0
   if (axis == 2_int32) t = 1.0_real32 - t
   grab_pos = lerp_f(pos_min, pos_max, t)
   h = grab_sz * 0.5_real32
   if (axis == 1_int32) then
      grab_bb = [grab_pos - h, bb(2) + GRAB_PADDING, grab_pos + h, bb(4) - GRAB_PADDING]
   else
      grab_bb = [bb(1) + GRAB_PADDING, grab_pos - h, bb(3) - GRAB_PADDING, grab_pos + h]
   endif
   endsubroutine slider_grab

   pure subroutine slider_i32(bb, v, v_min, v_max, format, flags, input, state, grab_bb, changed)
   !< `SliderBehaviorT<int, int, float>` on a frame.
   real(real32),          intent(in)    :: bb(4)      !< Frame: min x, min y, max x, max y.
   integer(int32),        intent(inout) :: v          !< Value.
   integer(int32),        intent(in)    :: v_min      !< Range start.
   integer(int32),        intent(in)    :: v_max      !< Range end.
   character(len=*),      intent(in)    :: format     !< The widget's format.
   integer(int32),        intent(in)    :: flags      !< Slider flags.
   type(ui_slider_input), intent(in)    :: input      !< The frame's input.
   type(ui_slider_state), intent(inout) :: state      !< The click's offset.
   real(real32),          intent(out)   :: grab_bb(4) !< Grab: min x, min y, max x, max y.
   logical,               intent(out)   :: changed    !< The value changed.
   integer(int32)                       :: axis, v_new !< Axis, new value.
   real(real32)                         :: range_f, slider_sz, grab_sz, usable_sz, pos_min, pos_max, eps, dz, t !< Geometry.
   real(real32)                         :: delta, t_old, t_new !< The keyboard's step, the positions (P23).
   logical                              :: set   !< A new value from the keyboard (P23).

   axis = merge(2_int32, 1_int32, flag(flags, UI_SLIDER_FLAGS_VERTICAL))
   range_f = real(merge(wsub32(v_max, v_min), wsub32(v_min, v_max), v_min < v_max), real32)
   call slider_geometry(bb, axis, range_f, .true., input, flags, format, .false., slider_sz, grab_sz, usable_sz, &
                        pos_min, pos_max, eps, dz)
   changed = .false.
   if (input%active) then
      call slider_mouse(axis, ratio_i32(v, v_min, v_max, eps, dz), .false., grab_sz, usable_sz, pos_min, pos_max, &
                        input, state, t)
      if (.not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_i32(t, v_min, v_max, eps, dz)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   elseif (input%keyboard) then ! P23: the arrows' steps accumulated, applied as far as the value moves
      call slider_nav_accumulate(axis, range_f, 0_int32, input, state)
      set = .false.
      if (state%accum_dirty) then
         t = ratio_i32(v, v_min, v_max, eps, dz)
         delta = state%accum
         if ((t >= 1.0_real32 .and. delta > 0.0_real32) .or. (t <= 0.0_real32 .and. delta < 0.0_real32)) then
            state%accum = 0.0_real32
         else
            set = .true.
            t_old = t
            t = saturate(t + delta)
            v_new = value_i32(t, v_min, v_max, eps, dz)
            t_new = ratio_i32(v_new, v_min, v_max, eps, dz)
            if (delta > 0.0_real32) then
               state%accum = state%accum - fmin_f(t_new - t_old, delta)
            else
               state%accum = state%accum - fmax_f(t_new - t_old, delta)
            endif
         endif
         state%accum_dirty = .false.
      endif
      if (set .and. .not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_i32(t, v_min, v_max, eps, dz)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   endif
   call slider_grab(bb, axis, ratio_i32(v, v_min, v_max, eps, dz), slider_sz, grab_sz, pos_min, pos_max, grab_bb)
   endsubroutine slider_i32

   pure subroutine slider_i64(bb, v, v_min, v_max, format, flags, input, state, grab_bb, changed)
   !< `SliderBehaviorT<long long, long long, double>` on a frame.
   real(real32),          intent(in)    :: bb(4)      !< Frame: min x, min y, max x, max y.
   integer(int64),        intent(inout) :: v          !< Value.
   integer(int64),        intent(in)    :: v_min      !< Range start.
   integer(int64),        intent(in)    :: v_max      !< Range end.
   character(len=*),      intent(in)    :: format     !< The widget's format.
   integer(int32),        intent(in)    :: flags      !< Slider flags.
   type(ui_slider_input), intent(in)    :: input      !< The frame's input.
   type(ui_slider_state), intent(inout) :: state      !< The click's offset.
   real(real32),          intent(out)   :: grab_bb(4) !< Grab: min x, min y, max x, max y.
   logical,               intent(out)   :: changed    !< The value changed.
   integer(int32)                       :: axis       !< Axis.
   integer(int64)                       :: v_new      !< New value.
   real(real32)                         :: range_f, slider_sz, grab_sz, usable_sz, pos_min, pos_max, eps, dz, t !< Geometry.
   real(real32)                         :: delta, t_old, t_new !< The keyboard's step, the positions (P23).
   logical                              :: set   !< A new value from the keyboard (P23).

   axis = merge(2_int32, 1_int32, flag(flags, UI_SLIDER_FLAGS_VERTICAL))
   range_f = real(merge(wsub64(v_max, v_min), wsub64(v_min, v_max), v_min < v_max), real32)
   call slider_geometry(bb, axis, range_f, .true., input, flags, format, .false., slider_sz, grab_sz, usable_sz, &
                        pos_min, pos_max, eps, dz)
   changed = .false.
   if (input%active) then
      call slider_mouse(axis, ratio_i64(v, v_min, v_max, eps, dz), .false., grab_sz, usable_sz, pos_min, pos_max, &
                        input, state, t)
      if (.not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_i64(t, v_min, v_max, eps, dz)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   elseif (input%keyboard) then ! P23: the arrows' steps accumulated, applied as far as the value moves
      call slider_nav_accumulate(axis, range_f, 0_int32, input, state)
      set = .false.
      if (state%accum_dirty) then
         t = ratio_i64(v, v_min, v_max, eps, dz)
         delta = state%accum
         if ((t >= 1.0_real32 .and. delta > 0.0_real32) .or. (t <= 0.0_real32 .and. delta < 0.0_real32)) then
            state%accum = 0.0_real32
         else
            set = .true.
            t_old = t
            t = saturate(t + delta)
            v_new = value_i64(t, v_min, v_max, eps, dz)
            t_new = ratio_i64(v_new, v_min, v_max, eps, dz)
            if (delta > 0.0_real32) then
               state%accum = state%accum - fmin_f(t_new - t_old, delta)
            else
               state%accum = state%accum - fmax_f(t_new - t_old, delta)
            endif
         endif
         state%accum_dirty = .false.
      endif
      if (set .and. .not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_i64(t, v_min, v_max, eps, dz)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   endif
   call slider_grab(bb, axis, ratio_i64(v, v_min, v_max, eps, dz), slider_sz, grab_sz, pos_min, pos_max, grab_bb)
   endsubroutine slider_i64

   pure subroutine slider_r32(bb, v, v_min, v_max, format, flags, input, state, grab_bb, changed)
   !< `SliderBehaviorT<float, float, float>` on a frame.
   real(real32),          intent(in)    :: bb(4)      !< Frame: min x, min y, max x, max y.
   real(real32),          intent(inout) :: v          !< Value.
   real(real32),          intent(in)    :: v_min      !< Range start.
   real(real32),          intent(in)    :: v_max      !< Range end.
   character(len=*),      intent(in)    :: format     !< The widget's format.
   integer(int32),        intent(in)    :: flags      !< Slider flags.
   type(ui_slider_input), intent(in)    :: input      !< The frame's input.
   type(ui_slider_state), intent(inout) :: state      !< The click's offset.
   real(real32),          intent(out)   :: grab_bb(4) !< Grab: min x, min y, max x, max y.
   logical,               intent(out)   :: changed    !< The value changed.
   integer(int32)                       :: axis       !< Axis.
   real(real32)                         :: v_new      !< New value.
   real(real32)                         :: range_f, slider_sz, grab_sz, usable_sz, pos_min, pos_max, eps, dz, t !< Geometry.
   real(real32)                         :: delta, t_old, t_new !< The keyboard's step, the positions (P23).
   logical                              :: set   !< A new value from the keyboard (P23).

   axis = merge(2_int32, 1_int32, flag(flags, UI_SLIDER_FLAGS_VERTICAL))
   if (v_min < v_max) then
      range_f = v_max - v_min
   else
      range_f = v_min - v_max
   endif
   call slider_geometry(bb, axis, range_f, .false., input, flags, format, .true., slider_sz, grab_sz, usable_sz, &
                        pos_min, pos_max, eps, dz)
   changed = .false.
   if (input%active) then
      call slider_mouse(axis, ratio_r32(v, v_min, v_max, eps, dz), .true., grab_sz, usable_sz, pos_min, pos_max, &
                        input, state, t)
      if (.not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_r32(t, v_min, v_max, eps, dz)
         if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_new = ui_round_scalar_with_format(format, v_new)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   elseif (input%keyboard) then ! P23: the arrows' steps accumulated, applied as far as the value moves
      call slider_nav_accumulate(axis, range_f, ui_parse_format_precision(format, 3_int32), input, state)
      set = .false.
      if (state%accum_dirty) then
         t = ratio_r32(v, v_min, v_max, eps, dz)
         delta = state%accum
         if ((t >= 1.0_real32 .and. delta > 0.0_real32) .or. (t <= 0.0_real32 .and. delta < 0.0_real32)) then
            state%accum = 0.0_real32
         else
            set = .true.
            t_old = t
            t = saturate(t + delta)
            v_new = value_r32(t, v_min, v_max, eps, dz)
            if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_new = ui_round_scalar_with_format(format, v_new)
            t_new = ratio_r32(v_new, v_min, v_max, eps, dz)
            if (delta > 0.0_real32) then
               state%accum = state%accum - fmin_f(t_new - t_old, delta)
            else
               state%accum = state%accum - fmax_f(t_new - t_old, delta)
            endif
         endif
         state%accum_dirty = .false.
      endif
      if (set .and. .not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_r32(t, v_min, v_max, eps, dz)
         if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_new = ui_round_scalar_with_format(format, v_new)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   endif
   call slider_grab(bb, axis, ratio_r32(v, v_min, v_max, eps, dz), slider_sz, grab_sz, pos_min, pos_max, grab_bb)
   endsubroutine slider_r32

   pure subroutine slider_r64(bb, v, v_min, v_max, format, flags, input, state, grab_bb, changed)
   !< `SliderBehaviorT<double, double, double>` on a frame.
   real(real32),          intent(in)    :: bb(4)      !< Frame: min x, min y, max x, max y.
   real(real64),          intent(inout) :: v          !< Value.
   real(real64),          intent(in)    :: v_min      !< Range start.
   real(real64),          intent(in)    :: v_max      !< Range end.
   character(len=*),      intent(in)    :: format     !< The widget's format.
   integer(int32),        intent(in)    :: flags      !< Slider flags.
   type(ui_slider_input), intent(in)    :: input      !< The frame's input.
   type(ui_slider_state), intent(inout) :: state      !< The click's offset.
   real(real32),          intent(out)   :: grab_bb(4) !< Grab: min x, min y, max x, max y.
   logical,               intent(out)   :: changed    !< The value changed.
   integer(int32)                       :: axis       !< Axis.
   real(real64)                         :: v_new      !< New value.
   real(real32)                         :: range_f, slider_sz, grab_sz, usable_sz, pos_min, pos_max, eps, dz, t !< Geometry.
   real(real32)                         :: delta, t_old, t_new !< The keyboard's step, the positions (P23).
   logical                              :: set   !< A new value from the keyboard (P23).

   axis = merge(2_int32, 1_int32, flag(flags, UI_SLIDER_FLAGS_VERTICAL))
   if (v_min < v_max) then
      range_f = real(v_max - v_min, real32)
   else
      range_f = real(v_min - v_max, real32)
   endif
   call slider_geometry(bb, axis, range_f, .false., input, flags, format, .true., slider_sz, grab_sz, usable_sz, &
                        pos_min, pos_max, eps, dz)
   changed = .false.
   if (input%active) then
      call slider_mouse(axis, ratio_r64(v, v_min, v_max, eps, dz), .true., grab_sz, usable_sz, pos_min, pos_max, &
                        input, state, t)
      if (.not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_r64(t, v_min, v_max, eps, dz)
         if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_new = ui_round_scalar_with_format(format, v_new)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   elseif (input%keyboard) then ! P23: the arrows' steps accumulated, applied as far as the value moves
      call slider_nav_accumulate(axis, range_f, ui_parse_format_precision(format, 3_int32), input, state)
      set = .false.
      if (state%accum_dirty) then
         t = ratio_r64(v, v_min, v_max, eps, dz)
         delta = state%accum
         if ((t >= 1.0_real32 .and. delta > 0.0_real32) .or. (t <= 0.0_real32 .and. delta < 0.0_real32)) then
            state%accum = 0.0_real32
         else
            set = .true.
            t_old = t
            t = saturate(t + delta)
            v_new = value_r64(t, v_min, v_max, eps, dz)
            if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_new = ui_round_scalar_with_format(format, v_new)
            t_new = ratio_r64(v_new, v_min, v_max, eps, dz)
            if (delta > 0.0_real32) then
               state%accum = state%accum - fmin_f(t_new - t_old, delta)
            else
               state%accum = state%accum - fmax_f(t_new - t_old, delta)
            endif
         endif
         state%accum_dirty = .false.
      endif
      if (set .and. .not. flag(flags, UI_SLIDER_FLAGS_READ_ONLY)) then
         v_new = value_r64(t, v_min, v_max, eps, dz)
         if (.not. flag(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)) v_new = ui_round_scalar_with_format(format, v_new)
         if (v /= v_new) then
            v = v_new
            changed = .true.
         endif
      endif
   endif
   call slider_grab(bb, axis, ratio_r64(v, v_min, v_max, eps, dz), slider_sz, grab_sz, pos_min, pos_max, grab_bb)
   endsubroutine slider_r64
endmodule figure_ui_scalar
