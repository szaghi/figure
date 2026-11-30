!< figure_test_ui_scalar, the Fortran core's scalar widgets' numbers (figure_ui_scalar*) against Dear ImGui's.
program figure_test_ui_scalar
!< figure_test_ui_scalar, the Fortran core's scalar widgets' numbers (figure_ui_scalar*) against Dear ImGui's.
!<
!< szaghi/figure#15 P19, Implementation B. Checked, each result equal bit for bit (texts character for character) to
!< Dear ImGui's in the same program, for the data types FIGURE uses (S32, S64, Float, Double):
!<
!< 1. `ImParseFormatFindStart`, `...FindEnd`, `...TrimDecorations` (32-byte buffer), `...SanitizeForPrinting`,
!<    `...SanitizeForScanning`, `...Precision` (cimgui's `igImParseFormat*`) on NF formats: FIGURE's, flags, widths,
!<    precisions, length modifiers, text and `%%` around, malformed ones;
!< 2. `DataTypeFormatString` (`igDataTypeFormatString`, glibc's `vsnprintf` into 64 bytes) for every format of the
!<    four tables below: NBIG values for each format FIGURE uses (`%d`, `%lld`, `%.3f`, `%f`, `%.6g`, `%g`, `%e`,
!<    `%.0f deg`), NSMALL for the others (flags, widths, `%a`, `%#g`, long precisions cut at 63 characters, text and
!<    `%%` around); values: random bits (subnormals, NaNs with payloads and signs, infinities, signed zeros),
!<    decimal-like values, ties at the precision (binary ties such as 0.125, near-decimal ones), extremes;
!< 3. `RoundScalarWithFormatT` (not exported: composed from `igImParseFormatFindStart`,
!<    `igImParseFormatSanitizeForPrinting`, `igDataTypeFormatString` and the C library's `atof`, as the template
!<    does) on the same real formats and values, Float and Double;
!< 4. text to numbers: `ui_strtod`, `ui_strtof` against the C library's `strtod`, `strtof` (value and characters read)
!<    and `DataTypeApplyFromText` (`igDataTypeApplyFromText`, with and without the empty text's value) for the four
!<    data types and integer formats (`%d`, `%i`, `%u`, `%x`, `%lld`, `%llu`, `%d` of an S64, a format with text
!<    before it, `%-5d` that glibc refuses), on NSTR strings: edge cases (hexadecimal floats, `inf`/`infinity`
!<    prefixes, `nan(...)`, `0x` alone, exponents without digits, overflow, underflow, subnormal boundaries), values
!<    printed in many formats, exact float halfway points and their neighbours, random digit strings up to 800
!<    digits, random characters. `sscanf`'s result for a few classes of texts changed across glibc versions, as glibc
!<    moved to ISO C's rule (figure_ui_scalar_text's notes): an exponent without digits (`1e`, `0x1p-`), `0x.`,
!<    `nan(` (with `%f`), a prefix `0x` or `0b` without digits (with `%x`, `%i`). B reads them as ISO C (glibc 2.43):
!<    a text of these classes (`real_class`, `integer_prefix`) is checked against ISO C's result (a matching failure,
!<    or `strtod`'s NaN for `nan(n-char-sequence)`), Dear ImGui's (the C library's) only counted; every other text
!<    against Dear ImGui's to the bit;
!< 5. `DataTypeClamp` (each bound optional), `DataTypeApplyOp` (+, -, near the integer limits) and `DataTypeCompare`;
!< 6. `ScaleValueFromRatioT` (the template instances Dear ImGui exports as weak symbols, called by their C++ names):
!<    NSCALE positions for each type, linear and logarithmic, ranges crossing zero, negative, backwards, dead zones;
!< 7. `SliderBehaviorT`'s grab rectangle (`igSliderBehavior` on an inactive id, which also checks
!<    `ScaleRatioFromValueT`, not exported) for NGRAB frames, sizes, values, flags (logarithmic, vertical) and styles
!<    (`GrabMinSize`, `LogSliderDeadzone`);
!< 8. real widgets driven headless: NWIDGET `SliderScalar`s and `DragScalar`s, each pressed, moved by scripted
!<    mouse steps (Shift and Alt held on some), released; on every frame Dear ImGui's value equal to the one the
!<    Fortran behaviour (`ui_slider_behavior`, `ui_drag_behavior`) computes from the same geometry and input (a
!<    frame where both are NaN, after Dear ImGui made a NaN of a degenerate range, `WrapAround` on an empty range or
!<    a logarithmic range from 0 to a negative end, counts as equal: the NaN's sign through later arithmetic depends
!<    on the compiler's floating-point model, ifx's default rewriting `a - b` as `a + (-b)`).
!<
!< The values come from a fixed xorshift sequence; FIGURE_TEST_SEED=n runs another one, FIGURE_TEST_QUICK=1 a tenth.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_f_pointer, c_float, c_int, c_intptr_t, c_loc, &
                                       c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_get_style_var, ig_set_next_window, ig_set_style_var, &
                   ImGuiWindowFlags_NoDecoration
use figure_cimgui, only : igDragScalar, igGetItemRectMax, igGetItemRectMin, igSetNextItemWidth, igSliderScalar, im_vec2
use figure_cimgui_core, only : igGetActiveID
use figure_testing, only : test_key, test_mouse_button, test_mouse_move
use figure_ui_scalar, only : ui_data_type_apply_op, ui_data_type_clamp, ui_data_type_compare, ui_drag_behavior, &
                             ui_drag_input, ui_drag_state, ui_scale_value_from_ratio, ui_slider_behavior, &
                             ui_slider_input, ui_slider_state, UI_SLIDER_FLAGS_ALWAYS_CLAMP, &
                             UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE, UI_SLIDER_FLAGS_LOGARITHMIC, &
                             UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT, UI_SLIDER_FLAGS_READ_ONLY, UI_SLIDER_FLAGS_VERTICAL, &
                             UI_SLIDER_FLAGS_WRAP_AROUND
use figure_ui_scalar_format, only : ui_data_type_apply_from_text, ui_data_type_format_string, &
                                    ui_parse_format_find_end, ui_parse_format_find_start, ui_parse_format_precision, &
                                    ui_parse_format_sanitize_for_printing, ui_parse_format_sanitize_for_scanning, &
                                    ui_parse_format_trim_decorations, ui_round_scalar_with_format, UI_DATA_TYPE_DOUBLE, &
                                    UI_DATA_TYPE_FLOAT, UI_DATA_TYPE_S32, UI_DATA_TYPE_S64
use figure_ui_scalar_text, only : ui_strtod, ui_strtof

implicit none

type, bind(C) :: im_rect
   !< ImRect: two corners.
   real(c_float) :: x0 = 0.0_c_float !< Min x.
   real(c_float) :: y0 = 0.0_c_float !< Min y.
   real(c_float) :: x1 = 0.0_c_float !< Max x.
   real(c_float) :: y1 = 0.0_c_float !< Max y.
endtype im_rect

interface
   function ig_find_start(fmt) result(p) bind(C, name='igImParseFormatFindStart')
   !< ImParseFormatFindStart(const char*).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: fmt !< Format.
   type(c_ptr)        :: p   !< Conversion's `%`.
   endfunction ig_find_start

   function ig_find_end(fmt) result(p) bind(C, name='igImParseFormatFindEnd')
   !< ImParseFormatFindEnd(const char*).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: fmt !< Format (at the `%`).
   type(c_ptr)        :: p   !< Past the conversion.
   endfunction ig_find_end

   function ig_trim(fmt, buf, size) result(p) bind(C, name='igImParseFormatTrimDecorations')
   !< ImParseFormatTrimDecorations(const char*, char*, size_t).
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: fmt  !< Format.
   type(c_ptr),       value :: buf  !< Buffer.
   integer(c_size_t), value :: size !< Its size.
   type(c_ptr)              :: p    !< Trimmed format.
   endfunction ig_trim

   subroutine ig_sanitize_print(fmt_in, fmt_out, size) bind(C, name='igImParseFormatSanitizeForPrinting')
   !< ImParseFormatSanitizeForPrinting(const char*, char*, size_t).
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: fmt_in  !< Format.
   type(c_ptr),       value :: fmt_out !< Sanitized.
   integer(c_size_t), value :: size    !< Its size.
   endsubroutine ig_sanitize_print

   function ig_sanitize_scan(fmt_in, fmt_out, size) result(p) bind(C, name='igImParseFormatSanitizeForScanning')
   !< ImParseFormatSanitizeForScanning(const char*, char*, size_t).
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: fmt_in  !< Format.
   type(c_ptr),       value :: fmt_out !< Sanitized.
   integer(c_size_t), value :: size    !< Its size.
   type(c_ptr)              :: p       !< `fmt_out`.
   endfunction ig_sanitize_scan

   function ig_precision(fmt, default_precision) result(p) bind(C, name='igImParseFormatPrecision')
   !< ImParseFormatPrecision(const char*, int).
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: fmt               !< Format.
   integer(c_int), value :: default_precision !< Default.
   integer(c_int)        :: p                 !< Precision.
   endfunction ig_precision

   function ig_format_string(buf, buf_size, data_type, p_data, format) result(n) bind(C, name='igDataTypeFormatString')
   !< DataTypeFormatString(char*, int, ImGuiDataType, const void*, const char*).
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: buf       !< Buffer.
   integer(c_int), value :: buf_size  !< Its size.
   integer(c_int), value :: data_type !< Data type.
   type(c_ptr),    value :: p_data    !< Value.
   type(c_ptr),    value :: format    !< Format.
   integer(c_int)        :: n         !< Characters written.
   endfunction ig_format_string

   function ig_apply_text(buf, data_type, p_data, format, p_empty) result(r) bind(C, name='igDataTypeApplyFromText')
   !< DataTypeApplyFromText(const char*, ImGuiDataType, void*, const char*, void*).
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: buf       !< Text.
   integer(c_int), value :: data_type !< Data type.
   type(c_ptr),    value :: p_data    !< Value.
   type(c_ptr),    value :: format    !< Format.
   type(c_ptr),    value :: p_empty   !< Value of an empty text, or NULL.
   logical(c_bool)       :: r         !< Changed.
   endfunction ig_apply_text

   function ig_clamp(data_type, p_data, p_min, p_max) result(r) bind(C, name='igDataTypeClamp')
   !< DataTypeClamp(ImGuiDataType, void*, const void*, const void*).
   import :: c_bool, c_int, c_ptr
   implicit none
   integer(c_int), value :: data_type !< Data type.
   type(c_ptr),    value :: p_data    !< Value.
   type(c_ptr),    value :: p_min     !< Lower bound or NULL.
   type(c_ptr),    value :: p_max     !< Upper bound or NULL.
   logical(c_bool)       :: r         !< Clamped.
   endfunction ig_clamp

   subroutine ig_apply_op(data_type, op, output, arg1, arg2) bind(C, name='igDataTypeApplyOp')
   !< DataTypeApplyOp(ImGuiDataType, int, void*, const void*, const void*).
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: data_type !< Data type.
   integer(c_int), value :: op        !< '+' or '-'.
   type(c_ptr),    value :: output    !< Result.
   type(c_ptr),    value :: arg1      !< First operand.
   type(c_ptr),    value :: arg2      !< Second operand.
   endsubroutine ig_apply_op

   function ig_compare(data_type, arg1, arg2) result(r) bind(C, name='igDataTypeCompare')
   !< DataTypeCompare(ImGuiDataType, const void*, const void*).
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: data_type !< Data type.
   type(c_ptr),    value :: arg1      !< First.
   type(c_ptr),    value :: arg2      !< Second.
   integer(c_int)        :: r         !< -1, 0, 1.
   endfunction ig_compare

   function ig_slider_behavior(bb, id, data_type, p_v, p_min, p_max, format, flags, out_grab_bb) result(r) &
      bind(C, name='igSliderBehavior')
   !< SliderBehavior(const ImRect, ImGuiID, ImGuiDataType, void*, const void*, const void*, const char*, flags, ImRect*).
   import :: c_bool, c_int, c_ptr, im_rect
   implicit none
   type(im_rect),  value :: bb          !< Frame.
   integer(c_int), value :: id          !< Item id.
   integer(c_int), value :: data_type   !< Data type.
   type(c_ptr),    value :: p_v         !< Value.
   type(c_ptr),    value :: p_min       !< Range start.
   type(c_ptr),    value :: p_max       !< Range end.
   type(c_ptr),    value :: format      !< Format.
   integer(c_int), value :: flags       !< Slider flags.
   type(im_rect)         :: out_grab_bb !< Grab.
   logical(c_bool)       :: r           !< Changed.
   endfunction ig_slider_behavior

   function svr_float(data_type, t, v_min, v_max, eps, dz) result(r) &
      bind(C, name='_ZN5ImGui20ScaleValueFromRatioTIfffEET_ifS1_S1_ff')
   !< ImGui::ScaleValueFromRatioT<float, float, float>.
   import :: c_float, c_int
   implicit none
   integer(c_int), value :: data_type    !< Data type.
   real(c_float),  value :: t            !< Position.
   real(c_float),  value :: v_min, v_max !< Range.
   real(c_float),  value :: eps, dz      !< Epsilon, dead zone.
   real(c_float)         :: r            !< Value.
   endfunction svr_float

   function svr_double(data_type, t, v_min, v_max, eps, dz) result(r) &
      bind(C, name='_ZN5ImGui20ScaleValueFromRatioTIdddEET_ifS1_S1_ff')
   !< ImGui::ScaleValueFromRatioT<double, double, double>.
   import :: c_double, c_float, c_int
   implicit none
   integer(c_int), value :: data_type    !< Data type.
   real(c_float),  value :: t            !< Position.
   real(c_double), value :: v_min, v_max !< Range.
   real(c_float),  value :: eps, dz      !< Epsilon, dead zone.
   real(c_double)        :: r            !< Value.
   endfunction svr_double

   function svr_int(data_type, t, v_min, v_max, eps, dz) result(r) &
      bind(C, name='_ZN5ImGui20ScaleValueFromRatioTIiifEET_ifS1_S1_ff')
   !< ImGui::ScaleValueFromRatioT<int, int, float>.
   import :: c_float, c_int
   implicit none
   integer(c_int), value :: data_type    !< Data type.
   real(c_float),  value :: t            !< Position.
   integer(c_int), value :: v_min, v_max !< Range.
   real(c_float),  value :: eps, dz      !< Epsilon, dead zone.
   integer(c_int)        :: r            !< Value.
   endfunction svr_int

   function svr_s64(data_type, t, v_min, v_max, eps, dz) result(r) &
      bind(C, name='_ZN5ImGui20ScaleValueFromRatioTIxxdEET_ifS1_S1_ff')
   !< ImGui::ScaleValueFromRatioT<long long, long long, double>.
   import :: c_float, c_int, int64
   implicit none
   integer(c_int), value :: data_type    !< Data type.
   real(c_float),  value :: t            !< Position.
   integer(int64), value :: v_min, v_max !< Range.
   real(c_float),  value :: eps, dz      !< Epsilon, dead zone.
   integer(int64)        :: r            !< Value.
   endfunction svr_s64

   function c_atof(s) result(r) bind(C, name='atof')
   !< C's `atof`.
   import :: c_double, c_ptr
   implicit none
   type(c_ptr), value :: s !< Text.
   real(c_double)     :: r !< Value.
   endfunction c_atof

   function c_strtod(s, endp) result(r) bind(C, name='strtod')
   !< C's `strtod`.
   import :: c_double, c_ptr
   implicit none
   type(c_ptr), value :: s    !< Text.
   type(c_ptr)        :: endp !< End of the number.
   real(c_double)     :: r    !< Value.
   endfunction c_strtod

   function c_strtof(s, endp) result(r) bind(C, name='strtof')
   !< C's `strtof`.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr), value :: s    !< Text.
   type(c_ptr)        :: endp !< End of the number.
   real(c_float)      :: r    !< Value.
   endfunction c_strtof
endinterface

integer(int32), parameter :: NBIG = 20000_int32    !< Values of each format FIGURE uses.
integer(int32), parameter :: NSMALL = 2500_int32   !< Values of each other format.
integer(int32), parameter :: NSCALE = 20000_int32  !< Positions per type (ScaleValueFromRatioT).
integer(int32), parameter :: NGRAB = 20000_int32   !< Grab rectangles per type.
integer(int32), parameter :: NWIDGET = 240_int32   !< Widgets driven.
integer(int32), parameter :: NSTR_MAX = 60000_int32 !< Strings read, at most.
integer(int32), parameter :: SLEN = 900_int32      !< A string's room.
integer(int32), parameter :: W = 900_int32         !< Display width [pixels].
integer(int32), parameter :: H = 300_int32         !< Display height [pixels].
character(len=24), parameter :: FMT_PARSE(*) = [character(len=24) :: '%d', '%5d', '%-5d', '%05d', '%+d', '% d', &
   '%.3d', '%i', '%u', 'x=%d px', '%d%%', '%%%d', '%lld', '%llu', '%.3f', '%f', '%.6g', '%g', '%e', '%E', '%G', &
   '%.0f deg', '%10.4f', '%-10.2e', '%+.3g', '%#.0f', '%a', '%.3a', '%A', '%F', '%#g', '%010.3f', '%.15g', '%.17g', &
   '%.20f', '%.0e', '% .2f', '%%%.1f%%', 'v=%.2f%%', 'none', '', '%', '%%', 'abc%', '%.f', '%.-3f', '%.+3f', &
   '%.100f', '%.99f', '%3.f', '%+.2f', '%I64d', "%'d", '%$d', '%_5.2f', '%07I64d', '%hd', '%Lf', '%.3f%d', '%5', &
   '%.3', 'hello %.3f', '%.3f hello', '%-+ #012.4f', '%.9999999999f', '%.4294967298f', '%.g', '%.2g', '%5g', &
   '%.2e', '%w32d', '%zd', '%jd', '%hhd', '%lf', '%10.3G', '%.x', '%.3E%%'] !< Formats parsed.
character(len=24), parameter :: FMT_S32(*) = [character(len=24) :: '%d', '%5d', '%-5d|', '%05d', '%+d', '% d', &
   '%.3d', '%i', '%u', 'x=%d px', '%d%%', '%08.3d', '%-+8d|', '%#d', '%.0d', '%x', '%#X', '%o', '%#o', '%hd', &
   '%hhu', '%lld'] !< Formats of an S32 (the first one NBIG values).
character(len=24), parameter :: FMT_S64(*) = [character(len=24) :: '%lld', '%lli', '%llu', '%+20lld', '%-22lld|', &
   '%020lld', '%d', '%u', '%.25lld', '%llx', '%#llo', '% lld'] !< Formats of an S64 (the first one NBIG values).
character(len=24), parameter :: FMT_REAL(*) = [character(len=24) :: '%.3f', '%f', '%.6g', '%g', '%e', '%.0f deg', &
   '%10.4f', '%-10.2e|', '%+.3g', '%#.0f', '%a', '%.3a', '%A', '%G', '%E', '%F', '%#g', '%010.3f', '%.15g', '%.17g', &
   '%.20f', '%.0e', '% .2f', '%%%.1f%%', 'v=%.2f%%', '%.40f', '%.2f', '%.1e', 'none', '%#.3e', '%-+12.5g|', &
   '%.0f', '%.1f', '%.9g', '%.30e', '%#a', '%.0a', '%5.1A'] !< Formats of a real (the first six NBIG values).
character(len=8), parameter :: FMT_SCAN_S32(*) = [character(len=8) :: '%d', '%i', '%u', '%x', '%5d', 'x=%d', &
   '%-5d', '%+d', '%hd'] !< Integer formats for reading an S32.
character(len=8), parameter :: FMT_SCAN_S64(*) = [character(len=8) :: '%lld', '%lli', '%llu', '%d', '%llx', &
   'v=%lld', '%+05lld'] !< Integer formats for reading an S64.
integer(int32), parameter :: NBIG_S32 = 1_int32  !< Formats of an S32 with NBIG values.
integer(int32), parameter :: NBIG_S64 = 1_int32  !< Formats of an S64 with NBIG values.
integer(int32), parameter :: NBIG_REAL = 6_int32 !< Formats of a real with NBIG values.

type(app_object)                    :: app            !< Application.
integer(int64)                      :: seed = 88172645463325252_int64 !< Generator state.
logical                             :: test_passed(8) !< Per-section outcome.
integer(int64)                      :: checks(8)      !< Comparisons per section.
integer(int64)                      :: fails(8)       !< Differences per section.
integer(int64)                      :: dep_count(4) = 0_int64 !< Section 4's libc-dependent texts, per class.
integer(int64)                      :: dep_checks = 0_int64   !< Their checks.
integer(int64)                      :: dep_same = 0_int64     !< Of them, the C library's result equal to B's.
character(len=SLEN), allocatable    :: strs(:)        !< Strings read (section 4).
integer(int32),      allocatable    :: strl(:)        !< Their lengths.
integer(int32)                      :: nstr           !< Strings.
integer(int32)                      :: s              !< Section.
character(len=16)                   :: quick          !< FIGURE_TEST_QUICK: fewer values.
character(len=24)                   :: seed_text      !< FIGURE_TEST_SEED: another sequence of values.
integer(int64)                      :: seed_add       !< Its number.
real(real64)                        :: style_v(2)     !< A style variable.
integer(int32)                      :: style_n        !< Its arity.
real(real64)                        :: grab0, dead0   !< The style's GrabMinSize, LogSliderDeadzone.

checks = 0_int64
fails = 0_int64
call get_environment_variable('FIGURE_TEST_QUICK', quick)
call get_environment_variable('FIGURE_TEST_SEED', seed_text) ! another generator state (the default when unset)
if (len_trim(seed_text) > 0) then
   read(seed_text, *) seed_add
   seed = ieor(seed, seed_add * 2654435761_int64)
   if (seed == 0_int64) seed = 1_int64
endif
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
if (.not. app%next_frame()) error stop 'figure_test_ui_scalar: next_frame returned false headless'
call ig_get_style_var('GrabMinSize', style_v, style_n)
grab0 = style_v(1)
call ig_get_style_var('LogSliderDeadzone', style_v, style_n)
dead0 = style_v(1)

call section_parse()
call section_format()
call section_round()
call build_strings()
call section_text()
call section_ops()
call section_scale()
call section_grab()
call section_widgets()

call app%destroy()
do s = 1_int32, 8_int32
   test_passed(s) = fails(s) == 0_int64 .and. checks(s) > 0_int64
   write(output_unit, '(A,I0,A,I0,A,I0)') 'section ', s, ': checks ', checks(s), ', differences ', fails(s)
enddo
write(output_unit, '(A,4(I0,A),I0,A,I0,A)') 'section 4, libc-dependent texts (checked against ISO C): exponent '// &
   'without digits ', dep_count(1), ', 0x. ', dep_count(2), ', nan( ', dep_count(3), ', integer prefix ', &
   dep_count(4), '; the C library equal to ISO C on ', dep_same, ' of ', dep_checks, ' checks'
write(output_unit, '(A,*(L2))') 'figure_test_ui_scalar checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! the generator (xorshift64: shifts and exclusive ors, no overflow)

   function rnd() result(x)
   !< 64 random bits.
   integer(int64) :: x !< Bits.

   seed = ieor(seed, ishft(seed, 13))
   seed = ieor(seed, ishft(seed, -7))
   seed = ieor(seed, ishft(seed, 17))
   x = seed
   endfunction rnd

   function rnd_unit() result(u)
   !< A uniform real in [0, 1).
   real(real64) :: u !< Value.

   u = real(ishft(rnd(), -11), real64) * 2.0_real64**(-53)
   endfunction rnd_unit

   function rnd_int(lo, hi) result(k)
   !< A uniform integer in [lo, hi].
   integer(int32), intent(in) :: lo !< Lower bound.
   integer(int32), intent(in) :: hi !< Upper bound.
   integer(int32)             :: k  !< Value.

   k = lo + int(rnd_unit() * real(int(hi, int64) - lo + 1_int64, real64), int32)
   k = min(hi, k)
   endfunction rnd_int

   function gen_double(i) result(v)
   !< The i-th test double: random bits, decimal-like, ties at a precision, binary ties, extremes, specials.
   integer(int32), intent(in) :: i !< Index.
   real(real64)               :: v !< Value.
   integer(int64)             :: b !< Bits.
   integer(int32)             :: p !< A precision.

   select case (modulo(i, 10_int32))
   case (0, 1) ! any bits
      v = transfer(rnd(), v)
   case (2) ! subnormal, tiny or huge exponents
      b = iand(rnd(), not(ishft(2047_int64, 52)))
      select case (rnd_int(0_int32, 3_int32))
      case (0)
         continue ! subnormal (or zero)
      case (1)
         b = ior(b, ishft(int(rnd_int(1_int32, 60_int32), int64), 52))
      case (2)
         b = ior(b, ishft(int(rnd_int(1980_int32, 2046_int32), int64), 52))
      case default
         b = ior(b, ishft(int(rnd_int(1000_int32, 1100_int32), int64), 52))
      endselect
      v = transfer(b, v)
   case (3, 4) ! decimal-like m 10**-k
      p = rnd_int(0_int32, 12_int32)
      v = real(rnd_int(0_int32, 100000000_int32), real64) / 10.0_real64**p
      if (rnd_int(0_int32, 1_int32) == 1_int32) v = -v
   case (5) ! near decimal ties: (m + 1/2) 10**-p
      p = rnd_int(0_int32, 8_int32)
      v = (real(rnd_int(0_int32, 1000000_int32), real64) + 0.5_real64) / 10.0_real64**p
      if (rnd_int(0_int32, 1_int32) == 1_int32) v = -v
   case (6) ! binary ties: m / 2**k
      v = real(rnd_int(-100000_int32, 100000_int32), real64) / 2.0_real64**rnd_int(0_int32, 12_int32)
   case (7) ! moderate values
      v = (rnd_unit() - 0.5_real64) * 10.0_real64**rnd_int(-8_int32, 12_int32)
   case (8) ! integers and halves
      v = real(rnd_int(-2000000_int32, 2000000_int32), real64) * 0.5_real64
   case default ! specials
      select case (rnd_int(0_int32, 11_int32))
      case (0)
         v = 0.0_real64
      case (1)
         v = transfer(ishft(1_int64, 63), v) ! -0
      case (2)
         v = transfer(ishft(2047_int64, 52), v) ! +inf
      case (3)
         v = transfer(ior(ishft(1_int64, 63), ishft(2047_int64, 52)), v) ! -inf
      case (4)
         v = transfer(ior(ishft(2047_int64, 52), ishft(1_int64, 51)), v) ! NaN
      case (5)
         v = transfer(ior(ior(ishft(1_int64, 63), ishft(2047_int64, 52)), ishft(1_int64, 51)), v) ! -NaN
      case (6)
         v = huge(v)
      case (7)
         v = tiny(v)
      case (8)
         v = transfer(1_int64, v) ! the least subnormal
      case (9)
         v = 0.5_real64
      case (10)
         v = 2.5_real64
      case default
         v = 999999.5_real64
      endselect
   endselect
   endfunction gen_double

   function gen_float(i) result(v)
   !< The i-th test float: random bits on a third of them, else a test double rounded.
   integer(int32), intent(in) :: i !< Index.
   real(real32)               :: v !< Value.
   real(real64)               :: d !< A double.

   if (modulo(i, 3_int32) == 0_int32) then
      v = transfer(int(rnd(), int32), v)
   else
      d = gen_double(i)
      if (abs(d) > real(huge(v), real64) .and. d == d) then ! (out of a float's range: its bits instead)
         v = transfer(int(ishft(rnd(), -32), int32), v)
      else
         v = real(d, real32)
      endif
   endif
   endfunction gen_float

   function gen_int64(i) result(k)
   !< The i-th test 64-bit integer: random, small, around the 32- and 64-bit limits.
   integer(int32), intent(in) :: i !< Index.
   integer(int64)             :: k !< Value.

   select case (modulo(i, 6_int32))
   case (0, 1)
      k = rnd()
   case (2)
      k = int(rnd_int(-1000_int32, 1000_int32), int64)
   case (3)
      k = int(rnd_int(-5_int32, 5_int32), int64) + merge(2147483647_int64, -2147483648_int64, rnd_int(0_int32, 1_int32) == 0)
   case (4)
      k = huge(k) - int(rnd_int(0_int32, 5_int32), int64)
      if (rnd_int(0_int32, 1_int32) == 1_int32) k = -k - 1_int64
   case default
      k = ishft(rnd(), -rnd_int(1_int32, 62_int32))
      if (rnd_int(0_int32, 1_int32) == 1_int32) k = -k
   endselect
   endfunction gen_int64

   ! C strings

   function c_text(p) result(t)
   !< The zero-terminated C string at `p` (4096 characters at most).
   type(c_ptr), intent(in)         :: p !< Pointer.
   character(len=:), allocatable   :: t !< Text.
   character(kind=c_char), pointer :: a(:) !< Characters.
   integer(int32)                  :: k    !< Length.

   call c_f_pointer(p, a, [4096])
   k = 0_int32
   do while (k < 4096_int32)
      if (a(k + 1_int32) == c_null_char) exit
      k = k + 1_int32
   enddo
   allocate(character(len=k) :: t)
   if (k > 0_int32) t = transfer(a(1:k), t)
   endfunction c_text

   subroutine to_c(text, buf)
   !< `text` into a zero-terminated buffer.
   character(len=*),               intent(in)  :: text   !< Text.
   character(kind=c_char), target, intent(out) :: buf(:) !< Buffer.
   integer(int32)                              :: k      !< Character.

   do k = 1_int32, len(text, kind=int32)
      buf(k) = text(k:k)
   enddo
   buf(len(text, kind=int32) + 1_int32) = c_null_char
   endsubroutine to_c

   function offset(p, base) result(k)
   !< The 1-based position of pointer `p` in the buffer starting at `base`.
   type(c_ptr), intent(in) :: p    !< Pointer.
   type(c_ptr), intent(in) :: base !< Buffer start.
   integer(int32)          :: k    !< Position.

   k = int(transfer(p, 0_c_intptr_t) - transfer(base, 0_c_intptr_t), int32) + 1_int32
   endfunction offset

   subroutine tally(sec, ok, what)
   !< One comparison of a section; the first differences printed.
   integer(int32),   intent(in) :: sec  !< Section.
   logical,          intent(in) :: ok   !< Equal.
   character(len=*), intent(in) :: what !< What, printed when different.

   checks(sec) = checks(sec) + 1_int64
   if (ok) return
   fails(sec) = fails(sec) + 1_int64
   if (fails(sec) <= 12_int64) write(output_unit, '(A,I0,A)') '  section ', sec, ' differs: '//what
   endsubroutine tally

   function hex64(b) result(t)
   !< 16 hexadecimal digits.
   integer(int64), intent(in) :: b !< Bits.
   character(len=16)          :: t !< Text.

   write(t, '(Z16.16)') b
   endfunction hex64

   function count_of(n) result(k)
   !< A count, cut tenfold under FIGURE_TEST_QUICK.
   integer(int32), intent(in) :: n !< Count.
   integer(int32)             :: k !< Count used.

   k = n
   if (len_trim(quick) > 0) k = max(1_int32, n / 10_int32)
   endfunction count_of

   ! 1. ImParseFormat*

   subroutine section_parse()
   !< `ImParseFormat*` on FMT_PARSE.
   character(kind=c_char), target :: fbuf(64), obuf(64), tbuf(32) !< Format, sanitized, trimmed.
   character(len=64)              :: b                !< Fortran output.
   character(len=:), allocatable  :: f, ct            !< Format, C text.
   integer(int32)                 :: i, k, n, cs, ce, bs, be, first, last, d !< Counters, positions.
   integer(int32), parameter      :: DEFAULTS(3) = [3_int32, 0_int32, -7_int32] !< Default precisions.
   type(c_ptr)                    :: p                !< C result.

   do i = 1_int32, size(FMT_PARSE, kind=int32)
      f = trim(FMT_PARSE(i))
      call to_c(f, fbuf)
      cs = offset(ig_find_start(c_loc(fbuf)), c_loc(fbuf))
      bs = ui_parse_format_find_start(f)
      call tally(1_int32, cs == bs, 'find_start "'//f//'"')
      if (cs <= len(f)) then
         ce = offset(ig_find_end(c_loc(fbuf(cs))), c_loc(fbuf))
         be = ui_parse_format_find_end(f, bs)
         call tally(1_int32, ce == be, 'find_end "'//f//'"')
      endif
      p = ig_trim(c_loc(fbuf), c_loc(tbuf), 32_c_size_t)
      ct = c_text(p)
      call ui_parse_format_trim_decorations(f, 32_int32, first, last)
      call tally(1_int32, ct == f(first:last), 'trim "'//f//'" C "'//ct//'" B "'//f(first:last)//'"')
      if (cs <= len(f)) then
         call ig_sanitize_print(c_loc(fbuf(cs)), c_loc(obuf), 64_c_size_t)
         ct = c_text(c_loc(obuf))
         call ui_parse_format_sanitize_for_printing(f(cs:), b, n)
         call tally(1_int32, ct == b(1:n), 'sanitize print "'//f//'" C "'//ct//'" B "'//b(1:n)//'"')
      endif
      p = ig_sanitize_scan(c_loc(fbuf), c_loc(obuf), 64_c_size_t)
      ct = c_text(p)
      call ui_parse_format_sanitize_for_scanning(f, b, n)
      call tally(1_int32, ct == b(1:n), 'sanitize scan "'//f//'" C "'//ct//'" B "'//b(1:n)//'"')
      do k = 1_int32, 3_int32
         d = DEFAULTS(k)
         call tally(1_int32, ig_precision(c_loc(fbuf), d) == ui_parse_format_precision(f, d), 'precision "'//f//'"')
      enddo
   enddo
   endsubroutine section_parse

   ! 2. DataTypeFormatString

   subroutine section_format()
   !< `DataTypeFormatString` of the four data types on their format tables.
   integer(int32)                 :: i, j, nv     !< Format, value, values.
   integer(int32),  target        :: v32          !< An S32.
   integer(int64),  target        :: v64          !< An S64.
   real(real32),    target        :: f32          !< A Float.
   real(real64),    target        :: f64          !< A Double.

   do i = 1_int32, size(FMT_S32, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_S32))
      do j = 1_int32, nv
         if (modulo(j, 6_int32) < 2_int32) then
            v32 = transfer(gen_int64(j), 0_int32)
         else
            v32 = int(max(-2147483648_int64, min(2147483647_int64, gen_int64(j))), int32)
         endif
         call compare_text(UI_DATA_TYPE_S32, c_loc(v32), trim(FMT_S32(i)), i32=v32)
      enddo
   enddo
   do i = 1_int32, size(FMT_S64, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_S64))
      do j = 1_int32, nv
         v64 = gen_int64(j)
         call compare_text(UI_DATA_TYPE_S64, c_loc(v64), trim(FMT_S64(i)), i64=v64)
      enddo
   enddo
   do i = 1_int32, size(FMT_REAL, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_REAL))
      do j = 1_int32, nv
         f64 = gen_double(j)
         call compare_text(UI_DATA_TYPE_DOUBLE, c_loc(f64), trim(FMT_REAL(i)), r64=f64)
         f32 = gen_float(j)
         call compare_text(UI_DATA_TYPE_FLOAT, c_loc(f32), trim(FMT_REAL(i)), r32=f32)
      enddo
   enddo
   endsubroutine section_format

   subroutine compare_text(dt, p, fmt, i32, i64, r32, r64)
   !< One value printed by Dear ImGui (64 bytes) and by B (63 characters).
   integer(int32),   intent(in)           :: dt  !< Data type.
   type(c_ptr),      intent(in)           :: p   !< The value, for C.
   character(len=*), intent(in)           :: fmt !< Format.
   integer(int32),   intent(in), optional :: i32 !< An S32.
   integer(int64),   intent(in), optional :: i64 !< An S64.
   real(real32),     intent(in), optional :: r32 !< A Float.
   real(real64),     intent(in), optional :: r64 !< A Double.
   character(kind=c_char), target         :: cbuf(64), fbuf(64) !< C buffer, format.
   character(len=63)                      :: b   !< B's text.
   character(len=:), allocatable          :: ct  !< C's text.
   integer(int32)                         :: nc, nb !< Lengths.
   character(len=16)                      :: bits !< The value's bits.

   call to_c(fmt, fbuf)
   nc = ig_format_string(c_loc(cbuf), 64_c_int, dt, p, c_loc(fbuf))
   ct = c_text(c_loc(cbuf))
   if (present(i32)) then
      call ui_data_type_format_string(b, nb, i32, fmt)
      bits = hex64(int(i32, int64))
   elseif (present(i64)) then
      call ui_data_type_format_string(b, nb, i64, fmt)
      bits = hex64(i64)
   elseif (present(r32)) then
      call ui_data_type_format_string(b, nb, r32, fmt)
      bits = hex64(int(transfer(r32, 0_int32), int64))
   else
      call ui_data_type_format_string(b, nb, r64, fmt)
      bits = hex64(transfer(r64, 0_int64))
   endif
   call tally(2_int32, nc == nb .and. ct == b(1:nb), 'format "'//fmt//'" of '//bits//' C "'//ct//'" B "'//b(1:nb)//'"')
   endsubroutine compare_text

   ! 3. RoundScalarWithFormatT

   subroutine section_round()
   !< `RoundScalarWithFormatT` of Floats and Doubles on the real formats.
   integer(int32)       :: i, j, nv !< Format, value, values.
   real(real64), target :: f64      !< A Double.
   real(real32), target :: f32      !< A Float.
   real(real64)         :: rd       !< Dear ImGui's double.
   real(real32)         :: rf       !< Dear ImGui's float.

   do i = 1_int32, size(FMT_REAL, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_REAL))
      do j = 1_int32, nv
         f64 = gen_double(j)
         rd = c_round(trim(FMT_REAL(i)), UI_DATA_TYPE_DOUBLE, c_loc(f64), f64)
         call tally(3_int32, transfer(rd, 0_int64) == transfer(ui_round_scalar_with_format(trim(FMT_REAL(i)), f64), &
                    0_int64), 'round "'//trim(FMT_REAL(i))//'" of double '//hex64(transfer(f64, 0_int64)))
         f32 = gen_float(j)
         rd = c_round(trim(FMT_REAL(i)), UI_DATA_TYPE_FLOAT, c_loc(f32), real(f32, real64))
         rf = real(rd, real32) ! ((float)atof: C's conversion)
         if (ig_find_start_pos(trim(FMT_REAL(i))) > len_trim(FMT_REAL(i))) rf = f32 ! (no conversion: the value)
         call tally(3_int32, transfer(rf, 0_int32) == transfer(ui_round_scalar_with_format(trim(FMT_REAL(i)), f32), &
                    0_int32), 'round "'//trim(FMT_REAL(i))//'" of float '//hex64(int(transfer(f32, 0_int32), int64)))
      enddo
   enddo
   endsubroutine section_round

   function ig_find_start_pos(fmt) result(k)
   !< Dear ImGui's `ImParseFormatFindStart` as a position.
   character(len=*), intent(in)   :: fmt      !< Format.
   integer(int32)                 :: k        !< Position.
   character(kind=c_char), target :: fbuf(64) !< Format.

   call to_c(fmt, fbuf)
   k = offset(ig_find_start(c_loc(fbuf)), c_loc(fbuf))
   endfunction ig_find_start_pos

   function c_round(fmt, dt, p, v) result(r)
   !< `RoundScalarWithFormatT` composed from Dear ImGui's exported pieces: the conversion found and sanitized, the value
   !< printed into 64 bytes, its leading blanks skipped, `atof`. The value itself (as a double) if no conversion.
   character(len=*), intent(in)   :: fmt  !< Format.
   integer(int32),   intent(in)   :: dt   !< Data type.
   type(c_ptr),      intent(in)   :: p    !< The value, for C.
   real(real64),     intent(in)   :: v    !< The value.
   real(real64)                   :: r    !< Value read back.
   character(kind=c_char), target :: fbuf(64), sbuf(64), vbuf(64) !< Format, sanitized, printed.
   integer(int32)                 :: s, n, k !< Start, length, blank.

   call to_c(fmt, fbuf)
   s = offset(ig_find_start(c_loc(fbuf)), c_loc(fbuf))
   r = v
   if (s > len(fmt)) return
   call ig_sanitize_print(c_loc(fbuf(s)), c_loc(sbuf), 64_c_size_t)
   n = ig_format_string(c_loc(vbuf), 64_c_int, dt, p, c_loc(sbuf))
   k = 1_int32
   do while (vbuf(k) == ' ')
      k = k + 1_int32
   enddo
   r = c_atof(c_loc(vbuf(k)))
   endfunction c_round

   ! 4. text to numbers

   subroutine add_string(t)
   !< A string to read.
   character(len=*), intent(in) :: t !< Text.

   if (nstr >= NSTR_MAX) return
   nstr = nstr + 1_int32
   strs(nstr) = t
   strl(nstr) = min(len(t, kind=int32), SLEN - 1_int32)
   endsubroutine add_string

   subroutine build_strings()
   !< The strings of section 4.
   character(len=*), parameter :: FIXED(*) = [character(len=72) :: '1e', '1e+', '1e+5x', '1ex', '0x', '0x.', &
      '0x.p', '0x1p', '0x1p+', '0x1.8p1', 'infin', 'inf', 'infinity', 'infinityx', 'nan', 'nan(', 'nan(12)', &
      'nan(1 2)', 'nanx', '-', '.', '-.', '+.5', '.e5', '1.5.3', '  12', '0x1g', '1,5', '1e400', '1e-400', '-0', &
      '00x1', '0xg', '1 2', '1d5', '1e5e', '+-1', '1e-', '1e-x', '4.9406564584124654e-324', &
      '2.4703282292062327e-324', '2.4703282292062328e-324', 'INF', 'NaN', '0X1P-1074', '0x1p-1075', &
      '0x1.0000000000000000001p-1075', '0xp', '0x.g', '0xP1', 'infi', 'infinit', 'infix', '-0x', '+0x', '0X', &
      '0x1.', '0x.8', 'nan(abc', 'na', 'n', 'i', 'in', '-inf', '-nan', '+nan', 'nan()', 'nan(_a9)', 'nan(-)', &
      'nan(0x123)', 'nan(123)', '-nan(7)', 'nan(0x)', '1e+0x', '0x1p-', '0x1.fffffffffffff8p1023', &
      '0x1.fffffffffffff7ffp1023', '1.7976931348623158e308', '1.7976931348623159e308', '3.4028235677973366e38', &
      '3.40282357e38', '1e-46', '7.0064923216240862e-46', '7.006492321624087e-46', '1.4012984643248171e-45', &
      '-0x0.0p0', '0x00000000000000000000001p0', '1E5', '.5e', '5.e2', '5.', '12', '-12', '+12', '4294967297', &
      '99999999999999999999', '-99999999999999999999', '2147483648', '-2147483649', '0x1A', '017', '-0x10', '08', &
      '- 1', '1e3', '   -0', '9223372036854775807', '9223372036854775808', '18446744073709551615', &
      '18446744073709551616', '-1', '-9223372036854775808', '-9223372036854775809', '0x7fffffff', '0xFFFFFFFFFFFFFFFF', &
      '0x10000000000000000', '0777', '-0777', '1e99999', '1e-99999', '0x1p99999', '0x1p-99999', '1.17549435e-38', &
      '1.1754942e-38', '2.2250738585072011e-308', '2.2250738585072014e-308', ' ', '', '+', '0', '0.0', '-0.0e-5', &
      '1e1000000000000', '0.000000000000000000000000000000001e33', '9.999999999999999e22', '1e23', '8.5e-1', &
      '0x.000000000000000000000000000000000000000000000000000000001p0', '3.14 deg', '  +7.5e-3  ', &
      'abc', '12abc', '0x1.ffffffp127', '0x1.fffffefp127', '0x1.ffffff00000000001p127', '6.1e', '1.0e+', &
      '-1.5E-3', '1_000', '1000000000000000000000000', '0b101', '0b', '0b2', '-0b11', '0B1', '00b1', '0bz', &
      '0b11111111111111111111111111111111111', 'nan(0b101)', 'nan(012)', '0b1e3'] !< Edge cases.
   character(len=*), parameter :: HEXD = '0123456789abcdef' !< Hexadecimal digits.
   character(len=*), parameter :: ALPHA = ' 	+-0123456789.eEpPxXaAbBcCfFnNiItTyY()_,%' !< Random characters.
   character(len=12), parameter :: PRINTED(*) = [character(len=12) :: '%.17g', '%.9g', '%a', '%.3f', '%e', '%.40e', &
      '%.0f', '%g', '%.13a', '%.25e', '%.6g', '%f'] !< Formats printing values to read back.
   character(len=SLEN)  :: t      !< A string.
   character(len=63)    :: b      !< A value printed.
   integer(int32)       :: i, j, k, n, nb !< Counters, lengths.
   real(real64)         :: d, mid !< A double, a float midpoint.
   real(real32)         :: f      !< A float.
   integer(int32)       :: bits32 !< A float's bits.

   allocate(strs(NSTR_MAX), strl(NSTR_MAX))
   nstr = 0_int32
   do i = 1_int32, size(FIXED, kind=int32)
      call add_string(trim(FIXED(i)))
   enddo
   call add_string('12'//achar(0)//'34')
   call add_string('  '//achar(9)//'-3.5')
   call add_string(achar(10)//'7') ! (a newline: blank for sscanf, not for ImGui's blank skip)
   do i = 1_int32, count_of(6000_int32) ! values printed in many formats, ints printed
      d = gen_double(i)
      call ui_data_type_format_string(b, nb, d, trim(PRINTED(modulo(i, size(PRINTED, kind=int32)) + 1_int32)))
      call add_string(b(1:nb))
      call ui_data_type_format_string(b, nb, gen_int64(i), '%lld')
      call add_string(b(1:nb))
   enddo
   do i = 1_int32, count_of(4000_int32) ! float halfway points (exact doubles) and their neighbours
      bits32 = int(ishft(rnd(), -33), int32) ! a positive float
      f = transfer(bits32, f)
      if (.not. (f < huge(f))) cycle
      mid = (real(f, real64) + real(transfer(bits32 + 1_int32, f), real64)) * 0.5_real64
      if (bits32 < 8388608_int32) mid = real(bits32, real64) * 2.0_real64**(-149) + 2.0_real64**(-150) ! (subnormal)
      call ui_data_type_format_string(b, nb, mid, '%.60e')
      call add_string(b(1:nb))
      k = index(b(1:nb), 'e')
      call add_string(b(1:k - 1_int32)//'1'//b(k:nb))       ! a hair above
      j = k - 1_int32                                        ! a hair below: the last nonzero digit lowered
      do while (j > 1_int32)
         if (b(j:j) /= '0' .and. b(j:j) /= '.') exit
         j = j - 1_int32
      enddo
      if (b(j:j) >= '1' .and. b(j:j) <= '9') then
         t = b(1:nb)
         t(j:j) = achar(iachar(b(j:j)) - 1)
         call add_string(t(1:k - 1_int32)//'9999'//b(k:nb))
      endif
   enddo
   do i = 1_int32, count_of(3000_int32) ! random digit strings, up to 800 digits, with a point and an exponent
      n = rnd_int(1_int32, merge(800_int32, 40_int32, modulo(i, 4_int32) == 0_int32))
      t = ''
      do j = 1_int32, n
         t(j:j) = achar(48 + rnd_int(0_int32, 9_int32))
      enddo
      k = n
      if (rnd_int(0_int32, 1_int32) == 1_int32) then
         j = rnd_int(1_int32, n)
         t = t(1:j)//'.'//t(j + 1_int32:n)
         k = n + 1_int32
      endif
      if (rnd_int(0_int32, 1_int32) == 1_int32) then
         write(b, '(I0)') rnd_int(-400_int32, 400_int32) - merge(n, 0_int32, rnd_int(0_int32, 1_int32) == 1_int32)
         t = t(1:k)//'e'//trim(b)
         k = len_trim(t, kind=int32)
      endif
      if (rnd_int(0_int32, 3_int32) == 0_int32) then
         t = '-'//t(1:k)
         k = k + 1_int32
      endif
      call add_string(t(1:k))
   enddo
   do i = 1_int32, count_of(2000_int32) ! random hexadecimal floats
      n = rnd_int(1_int32, 30_int32)
      t = '0x'
      do j = 1_int32, n
         k = rnd_int(1_int32, 16_int32)
         t(2 + j:2 + j) = HEXD(k:k)
      enddo
      write(b, '(I0)') rnd_int(-1200_int32, 1100_int32)
      t = trim(t)//'p'//trim(b)
      call add_string(trim(t))
   enddo
   do i = 1_int32, count_of(6000_int32) ! random characters
      n = rnd_int(0_int32, 24_int32)
      t = ''
      do j = 1_int32, n
         k = rnd_int(1_int32, len(ALPHA, kind=int32))
         t(j:j) = ALPHA(k:k)
      enddo
      call add_string(t(1:n))
   enddo
   endsubroutine build_strings

   subroutine section_text()
   !< `strtod`, `strtof` and `DataTypeApplyFromText` on the strings.
   character(kind=c_char), target :: cs(SLEN + 1), fbuf(16) !< The string, a format.
   type(c_ptr)                    :: endp          !< `strtod`'s end.
   real(real64)                   :: dc, db        !< Doubles read.
   real(real32)                   :: fc, fb        !< Floats read.
   integer(int32)                 :: i, k, used    !< String, format, characters read.
   integer(int32), target         :: i32c, i32b, e32 !< S32s.
   integer(int64), target         :: i64c, i64b, e64 !< S64s.
   real(real32),   target         :: f32c, f32b, ef  !< Floats.
   real(real64),   target         :: f64c, f64b, ed  !< Doubles.
   logical                        :: chc, chb      !< Changed.
   character(len=:), allocatable  :: t             !< The string.
   integer(int32)                 :: dep           !< Its libc-dependent class for `%f` (0: none).
   logical                        :: closed        !< `nan(` closed by `)`.
   integer(int64)                 :: old64         !< A value's bits before reading.
   integer(int32)                 :: old32         !< A float's bits before reading.

   do i = 1_int32, nstr
      t = strs(i)(1:strl(i))
      call to_c(t, cs)
      dc = c_strtod(c_loc(cs), endp)
      call ui_strtod(t, db, used)
      call tally(4_int32, transfer(dc, 0_int64) == transfer(db, 0_int64) .and. &
                 offset(endp, c_loc(cs)) - 1_int32 == used, 'strtod "'//t//'" C '//hex64(transfer(dc, 0_int64))// &
                 ' B '//hex64(transfer(db, 0_int64)))
      fc = c_strtof(c_loc(cs), endp)
      call ui_strtof(t, fb, used)
      call tally(4_int32, transfer(fc, 0_int32) == transfer(fb, 0_int32) .and. &
                 offset(endp, c_loc(cs)) - 1_int32 == used, 'strtof "'//t//'"')
      if (strl(i) > 600_int32) cycle ! (InputScalar's texts are short; long ones only for strtod)
      ! floats and doubles, with and without the empty text's value; a text of a libc-dependent class checked against
      ! ISO C's result, the C library's only counted
      dep = real_class(t, closed)
      if (dep > 0_int32) dep_count(dep) = dep_count(dep) + 1_int64
      f64c = gen_double(i)
      f64b = f64c
      old64 = transfer(f64c, 0_int64)
      ed = gen_double(i + 7_int32)
      call to_c('%f', fbuf)
      if (modulo(i, 2_int32) == 0_int32) then
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_DOUBLE, c_loc(f64c), c_loc(fbuf), c_null_ptr))
         call ui_data_type_apply_from_text(t, f64b, '%f', chb)
      else
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_DOUBLE, c_loc(f64c), c_loc(fbuf), c_loc(ed)))
         call ui_data_type_apply_from_text(t, f64b, '%f', chb, ed)
      endif
      if (dep == 0_int32) then
         call tally(4_int32, (chc .eqv. chb) .and. transfer(f64c, 0_int64) == transfer(f64b, 0_int64), &
                    'apply double "'//t//'"')
      else ! ISO C: a matching failure, but for `nan(n-char-sequence)`, strtod's NaN
         if (closed) then
            call tally(4_int32, (chb .eqv. transfer(dc, 0_int64) /= old64) .and. &
                       transfer(f64b, 0_int64) == transfer(dc, 0_int64), 'apply double (ISO C) "'//t//'"')
         else
            call tally(4_int32, (.not. chb) .and. transfer(f64b, 0_int64) == old64, 'apply double (ISO C) "'//t//'"')
         endif
         call count_libc((chc .eqv. chb) .and. transfer(f64c, 0_int64) == transfer(f64b, 0_int64))
      endif
      f32c = gen_float(i)
      f32b = f32c
      old32 = transfer(f32c, 0_int32)
      ef = gen_float(i + 7_int32)
      if (modulo(i, 2_int32) == 0_int32) then
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_FLOAT, c_loc(f32c), c_loc(fbuf), c_null_ptr))
         call ui_data_type_apply_from_text(t, f32b, '%f', chb)
      else
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_FLOAT, c_loc(f32c), c_loc(fbuf), c_loc(ef)))
         call ui_data_type_apply_from_text(t, f32b, '%f', chb, ef)
      endif
      if (dep == 0_int32) then
         call tally(4_int32, (chc .eqv. chb) .and. transfer(f32c, 0_int32) == transfer(f32b, 0_int32), &
                    'apply float "'//t//'"')
      else
         if (closed) then
            call tally(4_int32, (chb .eqv. transfer(fc, 0_int32) /= old32) .and. &
                       transfer(f32b, 0_int32) == transfer(fc, 0_int32), 'apply float (ISO C) "'//t//'"')
         else
            call tally(4_int32, (.not. chb) .and. transfer(f32b, 0_int32) == old32, 'apply float (ISO C) "'//t//'"')
         endif
         call count_libc((chc .eqv. chb) .and. transfer(f32c, 0_int32) == transfer(f32b, 0_int32))
      endif
      ! integers, each format in turn
      k = modulo(i, size(FMT_SCAN_S32, kind=int32)) + 1_int32
      call to_c(trim(FMT_SCAN_S32(k)), fbuf)
      i32c = int(rnd(), int32)
      i32b = i32c
      old32 = i32c
      e32 = int(rnd_int(-1000_int32, 1000_int32), int32)
      if (modulo(i, 3_int32) == 0_int32) then
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_S32, c_loc(i32c), c_loc(fbuf), c_loc(e32)))
         call ui_data_type_apply_from_text(t, i32b, trim(FMT_SCAN_S32(k)), chb, e32)
      else
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_S32, c_loc(i32c), c_loc(fbuf), c_null_ptr))
         call ui_data_type_apply_from_text(t, i32b, trim(FMT_SCAN_S32(k)), chb)
      endif
      if (integer_prefix(t, trim(FMT_SCAN_S32(k)))) then ! ISO C: a matching failure
         dep_count(4) = dep_count(4) + 1_int64
         call tally(4_int32, (.not. chb) .and. i32b == old32, &
                    'apply S32 (ISO C) "'//t//'" format '//trim(FMT_SCAN_S32(k)))
         call count_libc((chc .eqv. chb) .and. i32c == i32b)
      else
         call tally(4_int32, (chc .eqv. chb) .and. i32c == i32b, 'apply S32 "'//t//'" format '//trim(FMT_SCAN_S32(k)))
      endif
      k = modulo(i, size(FMT_SCAN_S64, kind=int32)) + 1_int32
      call to_c(trim(FMT_SCAN_S64(k)), fbuf)
      i64c = rnd()
      i64b = i64c
      old64 = i64c
      e64 = rnd()
      if (modulo(i, 3_int32) == 1_int32) then
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_S64, c_loc(i64c), c_loc(fbuf), c_loc(e64)))
         call ui_data_type_apply_from_text(t, i64b, trim(FMT_SCAN_S64(k)), chb, e64)
      else
         chc = logical(ig_apply_text(c_loc(cs), UI_DATA_TYPE_S64, c_loc(i64c), c_loc(fbuf), c_null_ptr))
         call ui_data_type_apply_from_text(t, i64b, trim(FMT_SCAN_S64(k)), chb)
      endif
      if (integer_prefix(t, trim(FMT_SCAN_S64(k)))) then
         dep_count(4) = dep_count(4) + 1_int64
         call tally(4_int32, (.not. chb) .and. i64b == old64, &
                    'apply S64 (ISO C) "'//t//'" format '//trim(FMT_SCAN_S64(k)))
         call count_libc((chc .eqv. chb) .and. i64c == i64b)
      else
         call tally(4_int32, (chc .eqv. chb) .and. i64c == i64b, 'apply S64 "'//t//'" format '//trim(FMT_SCAN_S64(k)))
      endif
   enddo
   endsubroutine section_text

   subroutine count_libc(same)
   !< A libc-dependent check: the C library's result counted, as the same as ISO C's (B's) or not.
   logical, intent(in) :: same !< Dear ImGui's result (through the C library's `sscanf`) equal to B's.

   dep_checks = dep_checks + 1_int64
   if (same) dep_same = dep_same + 1_int64
   endsubroutine count_libc

   function c_space(c) result(yes)
   !< C's `isspace` in the C locale.
   character(len=1), intent(in) :: c   !< Character.
   logical                      :: yes !< Blank, tab, newline, vertical tab, form feed or carriage return.

   yes = c == ' ' .or. (iachar(c) >= 9 .and. iachar(c) <= 13)
   endfunction c_space

   function lc(c) result(l)
   !< A letter in lower case.
   character(len=1), intent(in) :: c !< Character.
   character(len=1)             :: l !< Lower case.

   l = c
   if (c >= 'A' .and. c <= 'Z') l = achar(iachar(c) + 32)
   endfunction lc

   function is_digit(c, radix) result(yes)
   !< A digit of radix 2, 10 or 16.
   character(len=1), intent(in) :: c     !< Character.
   integer(int32),   intent(in) :: radix !< Radix.
   logical                      :: yes   !< A digit.

   select case (radix)
   case (2)
      yes = c == '0' .or. c == '1'
   case (16)
      yes = index('0123456789abcdef', lc(c)) > 0
   case default
      yes = c >= '0' .and. c <= '9'
   endselect
   endfunction is_digit

   function number_start(t, n) result(i)
   !< The position past the white space (C's `isspace`) and the sign of a text's first `n` characters.
   character(len=*), intent(in) :: t !< Text.
   integer(int32),   intent(in) :: n !< Its length (to the first NUL).
   integer(int32)               :: i !< Position (`n + 1`: none).

   i = 1_int32
   do while (i <= n)
      if (.not. c_space(t(i:i))) exit
      i = i + 1_int32
   enddo
   if (i <= n) then
      if (t(i:i) == '+' .or. t(i:i) == '-') i = i + 1_int32
   endif
   endfunction number_start

   function real_class(t, closed) result(k)
   !< The libc-dependent class of a text read by `%f`/`%lf` (0: none): the texts whose `sscanf` result changed across
   !< glibc versions on the way to ISO C's rule (figure_ui_scalar_text's notes), each of which B reads as ISO C does.
   !< 1, a number's significand (at least one digit) and its exponent marker (`e`, or `p` after `0x`), with an optional
   !< sign and no digit after it (glibc 2.42, bug 12701): ISO C, a matching failure; glibc before, the significand read.
   !< 2, the hexadecimal prefix and a point, `0x.`, with no hexadecimal digit after it (glibc 2.43, bug 12701): ISO C,
   !< a matching failure; glibc before, 0. 3, `nan(` (glibc 2.41, bug 30647): ISO C, the NaN of strtod when an
   !< n-char-sequence and `)` follow (`closed`), else a matching failure; glibc before, `nan` read, its payload dropped.
   !< Every other text's result is the same in glibc 2.39, 2.41, 2.42 and 2.43 (checked on 110067 texts).
   character(len=*), intent(in)  :: t      !< Text.
   logical,          intent(out) :: closed !< Class 3, a closed n-char-sequence.
   integer(int32)                :: k      !< Class.
   integer(int32)                :: n, i   !< Length, position.
   integer(int32)                :: radix  !< 10, or 16 after `0x`.
   integer(int32)                :: digits !< Digits of the significand.
   logical                       :: point  !< A point read.
   character(len=1)              :: c      !< A character.

   k = 0_int32
   closed = .false.
   n = index(t, achar(0)) - 1_int32
   if (n < 0_int32) n = len(t, kind=int32)
   i = number_start(t, n)
   if (i + 3_int32 <= n) then
      if (lc(t(i:i))//lc(t(i + 1_int32:i + 1_int32))//lc(t(i + 2_int32:i + 2_int32)) == 'nan' .and. &
          t(i + 3_int32:i + 3_int32) == '(') then
         k = 3_int32
         i = i + 4_int32
         do while (i <= n)
            c = lc(t(i:i))
            if (.not. (is_digit(c, 10_int32) .or. c == '_' .or. (c >= 'a' .and. c <= 'z'))) exit
            i = i + 1_int32
         enddo
         if (i <= n) closed = t(i:i) == ')'
         return
      endif
   endif
   radix = 10_int32
   if (i + 1_int32 <= n) then
      if (t(i:i) == '0' .and. lc(t(i + 1_int32:i + 1_int32)) == 'x') then
         radix = 16_int32
         i = i + 2_int32
         if (i <= n) then
            if (t(i:i) == '.') then
               if (i == n) then
                  k = 2_int32
               elseif (.not. is_digit(t(i + 1_int32:i + 1_int32), 16_int32)) then
                  k = 2_int32
               endif
               if (k > 0_int32) return
            endif
         endif
      endif
   endif
   digits = 0_int32
   point = .false.
   do while (i <= n)
      if (is_digit(t(i:i), radix)) then
         digits = digits + 1_int32
      elseif (t(i:i) == '.' .and. .not. point) then
         point = .true.
      else
         exit
      endif
      i = i + 1_int32
   enddo
   if (digits == 0_int32 .or. i > n) return
   if (lc(t(i:i)) /= merge('p', 'e', radix == 16_int32)) return
   i = i + 1_int32
   if (i <= n) then
      if (t(i:i) == '+' .or. t(i:i) == '-') i = i + 1_int32
   endif
   if (i > n) then
      k = 1_int32
   elseif (.not. is_digit(t(i:i), 10_int32)) then
      k = 1_int32
   endif
   endfunction real_class

   function integer_prefix(t, format) result(yes)
   !< The libc-dependent class of a text read by an integer format (glibc 2.42, bug 12701): a prefix `0x` (`%x`, `%i`)
   !< or `0b` (`%i`) with no digit of its radix after it. ISO C: a matching failure; glibc before, 0 read. Every other
   !< text's result is the same in glibc 2.39, 2.41, 2.42 and 2.43 (checked on 110067 texts, nine formats).
   character(len=*), intent(in) :: t      !< Text.
   character(len=*), intent(in) :: format !< The integer format (its conversion last).
   logical                      :: yes    !< Of the class.
   integer(int32)               :: n, i   !< Length, position.
   character(len=1)             :: conv   !< The conversion.

   yes = .false.
   conv = format(len(format):len(format))
   if (.not. (conv == 'x' .or. conv == 'X' .or. conv == 'i')) return
   n = index(t, achar(0)) - 1_int32
   if (n < 0_int32) n = len(t, kind=int32)
   i = number_start(t, n)
   if (i + 1_int32 > n) return
   if (t(i:i) /= '0') return
   if (lc(t(i + 1_int32:i + 1_int32)) == 'x') then
      yes = i + 2_int32 > n
      if (.not. yes) yes = .not. is_digit(t(i + 2_int32:i + 2_int32), 16_int32)
   elseif (conv == 'i' .and. lc(t(i + 1_int32:i + 1_int32)) == 'b') then
      yes = i + 2_int32 > n
      if (.not. yes) yes = .not. is_digit(t(i + 2_int32:i + 2_int32), 2_int32)
   endif
   endfunction integer_prefix

   ! 5. DataTypeClamp, DataTypeApplyOp, DataTypeCompare

   subroutine section_ops()
   !< `DataTypeClamp`, `DataTypeApplyOp`, `DataTypeCompare` of the four data types.
   integer(int32)         :: i, mode       !< Counter, which bounds.
   integer(int32), target :: a32, b32, c32, l32, h32, o32 !< S32s.
   integer(int64), target :: a64, b64, c64, l64, h64, o64 !< S64s.
   real(real32),   target :: af, bf, cf, lf, hf, of       !< Floats.
   real(real64),   target :: ad, bd, cd, ld, hd, od       !< Doubles.
   type(c_ptr)            :: pl, ph        !< Bounds, for C.
   logical                :: chc, chb      !< Clamped.
   character(len=1)       :: op            !< Operation.

   do i = 1_int32, count_of(40000_int32)
      mode = modulo(i, 4_int32) ! 0 both bounds, 1 min only, 2 max only, 3 none
      op = merge('+', '-', modulo(i, 2_int32) == 0_int32)
      ! S32
      a32 = int(max(-2147483648_int64, min(2147483647_int64, gen_int64(i))), int32)
      b32 = int(max(-2147483648_int64, min(2147483647_int64, gen_int64(i + 3_int32))), int32)
      l32 = min(a32, b32) / 2_int32 + rnd_int(-9_int32, 9_int32)
      h32 = max(a32, b32) / 2_int32 + rnd_int(-9_int32, 9_int32)
      c32 = a32
      call bounds(mode, c_loc(l32), c_loc(h32), pl, ph)
      chc = logical(ig_clamp(UI_DATA_TYPE_S32, c_loc(c32), pl, ph))
      o32 = a32
      select case (mode)
      case (0)
         call ui_data_type_clamp(o32, chb, l32, h32)
      case (1)
         call ui_data_type_clamp(o32, chb, v_min=l32)
      case (2)
         call ui_data_type_clamp(o32, chb, v_max=h32)
      case default
         call ui_data_type_clamp(o32, chb)
      endselect
      call tally(5_int32, (chc .eqv. chb) .and. c32 == o32, 'clamp S32')
      call ig_apply_op(UI_DATA_TYPE_S32, iachar(op), c_loc(c32), c_loc(a32), c_loc(b32))
      call tally(5_int32, c32 == ui_data_type_apply_op(op, a32, b32), 'op S32')
      call tally(5_int32, ig_compare(UI_DATA_TYPE_S32, c_loc(a32), c_loc(b32)) == ui_data_type_compare(a32, b32), &
                 'compare S32')
      ! S64
      a64 = gen_int64(i)
      b64 = gen_int64(i + 3_int32)
      l64 = min(a64, b64) / 2_int64
      h64 = max(a64, b64) / 2_int64
      c64 = a64
      call bounds(mode, c_loc(l64), c_loc(h64), pl, ph)
      chc = logical(ig_clamp(UI_DATA_TYPE_S64, c_loc(c64), pl, ph))
      o64 = a64
      select case (mode)
      case (0)
         call ui_data_type_clamp(o64, chb, l64, h64)
      case (1)
         call ui_data_type_clamp(o64, chb, v_min=l64)
      case (2)
         call ui_data_type_clamp(o64, chb, v_max=h64)
      case default
         call ui_data_type_clamp(o64, chb)
      endselect
      call tally(5_int32, (chc .eqv. chb) .and. c64 == o64, 'clamp S64')
      call ig_apply_op(UI_DATA_TYPE_S64, iachar(op), c_loc(c64), c_loc(a64), c_loc(b64))
      call tally(5_int32, c64 == ui_data_type_apply_op(op, a64, b64), 'op S64 '//hex64(a64)//' '//op//' '//hex64(b64))
      call tally(5_int32, ig_compare(UI_DATA_TYPE_S64, c_loc(a64), c_loc(b64)) == ui_data_type_compare(a64, b64), &
                 'compare S64')
      ! Float
      af = gen_float(i)
      bf = gen_float(i + 3_int32)
      lf = gen_float(i + 5_int32)
      hf = gen_float(i + 6_int32)
      cf = af
      call bounds(mode, c_loc(lf), c_loc(hf), pl, ph)
      chc = logical(ig_clamp(UI_DATA_TYPE_FLOAT, c_loc(cf), pl, ph))
      of = af
      select case (mode)
      case (0)
         call ui_data_type_clamp(of, chb, lf, hf)
      case (1)
         call ui_data_type_clamp(of, chb, v_min=lf)
      case (2)
         call ui_data_type_clamp(of, chb, v_max=hf)
      case default
         call ui_data_type_clamp(of, chb)
      endselect
      call tally(5_int32, (chc .eqv. chb) .and. transfer(cf, 0_int32) == transfer(of, 0_int32), 'clamp Float')
      call ig_apply_op(UI_DATA_TYPE_FLOAT, iachar(op), c_loc(cf), c_loc(af), c_loc(bf))
      call tally(5_int32, transfer(cf, 0_int32) == transfer(ui_data_type_apply_op(op, af, bf), 0_int32), 'op Float '// &
                 hex64(int(transfer(af, 0_int32), int64))//' '//op//' '//hex64(int(transfer(bf, 0_int32), int64))// &
                 ' C '//hex64(int(transfer(cf, 0_int32), int64))//' B '// &
                 hex64(int(transfer(ui_data_type_apply_op(op, af, bf), 0_int32), int64)))
      call tally(5_int32, ig_compare(UI_DATA_TYPE_FLOAT, c_loc(af), c_loc(bf)) == ui_data_type_compare(af, bf), &
                 'compare Float')
      ! Double
      ad = gen_double(i)
      bd = gen_double(i + 3_int32)
      ld = gen_double(i + 5_int32)
      hd = gen_double(i + 6_int32)
      cd = ad
      call bounds(mode, c_loc(ld), c_loc(hd), pl, ph)
      chc = logical(ig_clamp(UI_DATA_TYPE_DOUBLE, c_loc(cd), pl, ph))
      od = ad
      select case (mode)
      case (0)
         call ui_data_type_clamp(od, chb, ld, hd)
      case (1)
         call ui_data_type_clamp(od, chb, v_min=ld)
      case (2)
         call ui_data_type_clamp(od, chb, v_max=hd)
      case default
         call ui_data_type_clamp(od, chb)
      endselect
      call tally(5_int32, (chc .eqv. chb) .and. transfer(cd, 0_int64) == transfer(od, 0_int64), 'clamp Double')
      call ig_apply_op(UI_DATA_TYPE_DOUBLE, iachar(op), c_loc(cd), c_loc(ad), c_loc(bd))
      call tally(5_int32, transfer(cd, 0_int64) == transfer(ui_data_type_apply_op(op, ad, bd), 0_int64), 'op Double '// &
                 hex64(transfer(ad, 0_int64))//' '//op//' '//hex64(transfer(bd, 0_int64))//' C '// &
                 hex64(transfer(cd, 0_int64))//' B '//hex64(transfer(ui_data_type_apply_op(op, ad, bd), 0_int64)))
      call tally(5_int32, ig_compare(UI_DATA_TYPE_DOUBLE, c_loc(ad), c_loc(bd)) == ui_data_type_compare(ad, bd), &
                 'compare Double')
   enddo
   endsubroutine section_ops

   subroutine bounds(mode, lo, hi, pl, ph)
   !< The bound pointers of a clamp: both, the lower only, the upper only, none.
   integer(int32), intent(in)  :: mode !< 0, 1, 2, 3.
   type(c_ptr),    intent(in)  :: lo   !< Lower bound.
   type(c_ptr),    intent(in)  :: hi   !< Upper bound.
   type(c_ptr),    intent(out) :: pl   !< Lower bound or NULL.
   type(c_ptr),    intent(out) :: ph   !< Upper bound or NULL.

   pl = c_null_ptr
   ph = c_null_ptr
   if (mode == 0_int32 .or. mode == 1_int32) pl = lo
   if (mode == 0_int32 .or. mode == 2_int32) ph = hi
   endsubroutine bounds

   ! 6. ScaleValueFromRatioT

   subroutine random_range(kind, lo, hi)
   !< A test range (as doubles): small, large, crossing zero, negative, positive, backwards, degenerate.
   integer(int32), intent(in)  :: kind !< 1 S32, 2 S64, 3 Float, 4 Double.
   real(real64),   intent(out) :: lo   !< Start.
   real(real64),   intent(out) :: hi   !< End.
   real(real64)                :: m    !< Magnitude.

   m = 10.0_real64**rnd_int(0_int32, merge(8_int32, 12_int32, kind == 1_int32))
   select case (rnd_int(0_int32, 6_int32))
   case (0) ! crossing zero
      lo = -rnd_unit() * m
      hi = rnd_unit() * m
   case (1) ! negative
      lo = -rnd_unit() * m
      hi = lo * rnd_unit()
   case (2) ! positive
      lo = rnd_unit() * m * 0.01_real64
      hi = lo + rnd_unit() * m
   case (3) ! from zero
      lo = 0.0_real64
      hi = merge(1.0_real64, -1.0_real64, rnd_int(0_int32, 1_int32) == 0) * rnd_unit() * m
   case (4) ! backwards
      hi = -rnd_unit() * m
      lo = rnd_unit() * m
   case (5) ! tiny around zero
      lo = -rnd_unit() * 0.01_real64
      hi = rnd_unit() * 0.01_real64
   case default ! degenerate or a small integer range
      lo = real(rnd_int(-5_int32, 5_int32), real64)
      hi = lo + real(rnd_int(0_int32, 3_int32), real64)
   endselect
   if (kind <= 2_int32) then
      lo = anint(lo)
      hi = anint(hi)
   endif
   endsubroutine random_range

   function random_eps() result(e)
   !< A logarithmic zero epsilon (0: linear), as `powf(0.1f, precision)` gives them.
   real(real32) :: e !< Epsilon.

   select case (rnd_int(0_int32, 8_int32))
   case (0, 1, 2)
      e = 0.0_real32
   case (3)
      e = 1.0_real32
   case (4)
      e = 0.1_real32
   case (5)
      e = 0.001_real32
   case (6)
      e = 1.0e-6_real32
   case (7)
      e = 10.0_real32
   case default
      e = 0.01_real32
   endselect
   endfunction random_eps

   function random_t() result(t)
   !< A slider position: uniform, the ends, outside, near the zero point.
   real(real32) :: t !< Position.

   select case (rnd_int(0_int32, 9_int32))
   case (0)
      t = 0.0_real32
   case (1)
      t = 1.0_real32
   case (2)
      t = real(rnd_unit() * 1.4_real64 - 0.2_real64, real32)
   case (3)
      t = real(rnd_int(0_int32, 1000_int32), real32) / 1000.0_real32
   case default
      t = real(rnd_unit(), real32)
   endselect
   endfunction random_t

   subroutine section_scale()
   !< `ScaleValueFromRatioT` of the four types.
   integer(int32) :: i            !< Counter.
   real(real64)   :: lo, hi       !< Range.
   real(real32)   :: t, eps, dz   !< Position, epsilon, dead zone.
   real(real32)   :: rf           !< A float.
   real(real64)   :: rd           !< A double.
   integer(int32) :: ri           !< An int.
   integer(int64) :: rl           !< A long long.
   character(len=160) :: what     !< A case, printed.
   real(real32)   :: bf           !< B's float.
   real(real64)   :: bd           !< B's double.
   integer(int32) :: nan_both     !< Cases where both are NaN.
   integer(int32) :: nan_same     !< ... of which with the same bits.

   nan_both = 0_int32
   nan_same = 0_int32
   do i = 1_int32, count_of(NSCALE)
      t = random_t()
      eps = random_eps()
      dz = 0.0_real32
      if (rnd_int(0_int32, 1_int32) == 1_int32) dz = real(rnd_unit() * 0.05_real64, real32)
      call random_range(1_int32, lo, hi)
      ri = svr_int(UI_DATA_TYPE_S32, t, int(lo, c_int), int(hi, c_int), eps, dz)
      call tally(6_int32, ri == ui_scale_value_from_ratio(t, int(lo, int32), int(hi, int32), eps, dz), 'S32')
      call random_range(2_int32, lo, hi)
      rl = svr_s64(UI_DATA_TYPE_S64, t, int(lo, int64), int(hi, int64), eps, dz)
      call tally(6_int32, rl == ui_scale_value_from_ratio(t, int(lo, int64), int(hi, int64), eps, dz), 'S64')
      call random_range(3_int32, lo, hi)
      rf = svr_float(UI_DATA_TYPE_FLOAT, t, real(lo, c_float), real(hi, c_float), eps, dz)
      bf = ui_scale_value_from_ratio(t, real(lo, real32), real(hi, real32), eps, dz)
      write(what, '(6(ES16.8E3,1X),Z8.8,1X,Z8.8)') t, real(lo, real32), real(hi, real32), eps, dz, rf, &
         transfer(rf, 0_int32), transfer(bf, 0_int32)
      if (rf /= rf .and. bf /= bf) nan_both = nan_both + 1_int32
      if (rf /= rf .and. transfer(rf, 0_int32) == transfer(bf, 0_int32)) nan_same = nan_same + 1_int32
      call tally(6_int32, transfer(rf, 0_int32) == transfer(bf, 0_int32), 'Float '//trim(what))
      call random_range(4_int32, lo, hi)
      rd = svr_double(UI_DATA_TYPE_DOUBLE, t, lo, hi, eps, dz)
      bd = ui_scale_value_from_ratio(t, lo, hi, eps, dz)
      write(what, '(6(ES24.16E3,1X))') real(t, real64), lo, hi, real(eps, real64), real(dz, real64), rd
      if (rd /= rd .and. bd /= bd) nan_both = nan_both + 1_int32
      if (rd /= rd .and. transfer(rd, 0_int64) == transfer(bd, 0_int64)) nan_same = nan_same + 1_int32
      call tally(6_int32, transfer(rd, 0_int64) == transfer(bd, 0_int64), 'Double '//trim(what))
   enddo
   write(output_unit, '(A,I0,A,I0,A)') 'section 6: ', nan_both, ' values NaN on both sides (a logarithmic range from &
      &0 to a negative end: pow of a negative base), ', nan_same, ' of them with the same bits'
   endsubroutine section_scale

   ! 7. the grab of an inactive slider

   subroutine section_grab()
   !< `SliderBehavior`'s grab rectangle on an inactive id, against `ui_slider_behavior`.
   integer(int32)          :: i, k, flags       !< Counter, type, flags.
   type(im_rect)           :: bb, gc            !< Frame, Dear ImGui's grab.
   real(real32)            :: fbb(4), gb(4)     !< Frame, B's grab.
   type(ui_slider_input)   :: input             !< B's input.
   type(ui_slider_state)   :: state             !< B's state.
   real(real64)            :: lo, hi            !< Range.
   integer(int32), target  :: v32, l32, h32     !< S32.
   integer(int64), target  :: v64, l64, h64     !< S64.
   real(real32),   target  :: vf, lf, hf        !< Float.
   real(real64),   target  :: vd, ld, hd        !< Double.
   integer(int32)          :: b32               !< B's S32.
   integer(int64)          :: b64               !< B's S64.
   real(real32)            :: bf                !< B's Float.
   real(real64)            :: bd                !< B's Double.
   logical                 :: chc, chb          !< Changed.
   character(len=24)       :: fmt               !< Format.
   character(kind=c_char), target :: fbuf(32)   !< Format, for C.
   real(real32), parameter :: GRABS(5) = [12.0_real32, 1.0_real32, 30.0_real32, 0.0_real32, 7.5_real32] !< GrabMinSize.
   real(real32), parameter :: DEADS(3) = [4.0_real32, 0.0_real32, 9.5_real32] !< LogSliderDeadzone.

   if (.not. app%next_frame()) error stop 'figure_test_ui_scalar: next_frame returned false headless'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('grabs', flags=ImGuiWindowFlags_NoDecoration)) then
      do i = 1_int32, count_of(NGRAB)
         input%grab_min_size = GRABS(rnd_int(1_int32, 5_int32))
         input%log_slider_deadzone = DEADS(rnd_int(1_int32, 3_int32))
         call ig_set_style_var('GrabMinSize', real(input%grab_min_size, real64))
         call ig_set_style_var('LogSliderDeadzone', real(input%log_slider_deadzone, real64))
         fbb(1) = real(rnd_int(0_int32, 4000_int32), real32) / 8.0_real32
         fbb(2) = real(rnd_int(0_int32, 4000_int32), real32) / 8.0_real32
         fbb(3) = fbb(1) + real(rnd_int(0_int32, 4800_int32), real32) / 8.0_real32
         fbb(4) = fbb(2) + real(rnd_int(0_int32, 2400_int32), real32) / 8.0_real32
         if (rnd_int(0_int32, 9_int32) == 0_int32) fbb(3) = fbb(1) + real(rnd_int(0_int32, 6_int32), real32) ! very short
         bb = im_rect(fbb(1), fbb(2), fbb(3), fbb(4))
         flags = 0_int32
         if (rnd_int(0_int32, 2_int32) == 0_int32) flags = ior(flags, UI_SLIDER_FLAGS_LOGARITHMIC)
         if (rnd_int(0_int32, 3_int32) == 0_int32) flags = ior(flags, UI_SLIDER_FLAGS_VERTICAL)
         fmt = FMT_REAL(rnd_int(1_int32, size(FMT_REAL, kind=int32)))
         k = modulo(i, 4_int32) + 1_int32
         call random_range(k, lo, hi)
         select case (k)
         case (1)
            fmt = '%d'
            l32 = int(lo, int32)
            h32 = int(hi, int32)
            v32 = int(lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64), int32)
            call to_c(trim(fmt), fbuf)
            chc = logical(ig_slider_behavior(bb, 12345_c_int, UI_DATA_TYPE_S32, c_loc(v32), c_loc(l32), c_loc(h32), &
                                             c_loc(fbuf), flags, gc))
            b32 = v32
            call ui_slider_behavior(fbb, b32, l32, h32, trim(fmt), flags, input, state, gb, chb)
         case (2)
            fmt = '%lld'
            l64 = int(lo, int64)
            h64 = int(hi, int64)
            v64 = int(lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64), int64)
            call to_c(trim(fmt), fbuf)
            chc = logical(ig_slider_behavior(bb, 12345_c_int, UI_DATA_TYPE_S64, c_loc(v64), c_loc(l64), c_loc(h64), &
                                             c_loc(fbuf), flags, gc))
            b64 = v64
            call ui_slider_behavior(fbb, b64, l64, h64, trim(fmt), flags, input, state, gb, chb)
         case (3)
            lf = real(lo, real32)
            hf = real(hi, real32)
            vf = real(lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64), real32)
            call to_c(trim(fmt), fbuf)
            chc = logical(ig_slider_behavior(bb, 12345_c_int, UI_DATA_TYPE_FLOAT, c_loc(vf), c_loc(lf), c_loc(hf), &
                                             c_loc(fbuf), flags, gc))
            bf = vf
            call ui_slider_behavior(fbb, bf, lf, hf, trim(fmt), flags, input, state, gb, chb)
         case default
            ld = lo
            hd = hi
            vd = lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64)
            call to_c(trim(fmt), fbuf)
            chc = logical(ig_slider_behavior(bb, 12345_c_int, UI_DATA_TYPE_DOUBLE, c_loc(vd), c_loc(ld), c_loc(hd), &
                                             c_loc(fbuf), flags, gc))
            bd = vd
            call ui_slider_behavior(fbb, bd, ld, hd, trim(fmt), flags, input, state, gb, chb)
         endselect
         call tally(7_int32, (chc .eqv. chb) .and. all(transfer([gc%x0, gc%y0, gc%x1, gc%y1], [0_int32]) == &
                    transfer(gb, [0_int32])), 'grab, type '//achar(48 + k)//' format '//trim(fmt))
      enddo
   endif
   call ig_end()
   call ig_set_style_var('GrabMinSize', grab0)
   call ig_set_style_var('LogSliderDeadzone', dead0)
   endsubroutine section_grab

   ! 8. real widgets

   subroutine section_widgets()
   !< NWIDGET sliders and drags pressed, moved and released with the mouse, Dear ImGui's value against B's every frame.
   integer(int32)          :: c, k, f, nmove, flags, x, y, xprev, yprev, xclick, yclick, wid, lastx !< Case parameters.
   logical                 :: slider, unbounded, down, shift, alt, ok_case !< Case kinds, input state.
   real(real64)            :: lo, hi            !< Range.
   real(real32)            :: speed, fbb(4), d2, maxd2, dx, dy !< Drag speed, frame, threshold distance.
   integer(int32), target  :: v32, l32, h32     !< S32 (Dear ImGui's).
   integer(int64), target  :: v64, l64, h64     !< S64.
   real(real32),   target  :: vf, lf, hf        !< Float.
   real(real64),   target  :: vd, ld, hd        !< Double.
   integer(int32)          :: b32               !< B's values.
   integer(int64)          :: b64               !< ...
   real(real32)            :: bf                !< ...
   real(real64)            :: bd                !< ...
   character(len=24)       :: fmt               !< Format.
   character(kind=c_char), target :: fbuf(32), label(8) !< Format and label, for C.
   type(ui_slider_input)   :: sin               !< B's slider input.
   type(ui_slider_state)   :: sst               !< B's slider state.
   type(ui_drag_input)     :: din               !< B's drag input.
   type(ui_drag_state)     :: dst               !< B's drag state.
   real(real32)            :: gb(4)             !< B's grab.
   logical                 :: chb, active, pressed, changed_c !< Changed, the widget held, the press frame.
   type(c_ptr)             :: pmin, pmax        !< Bounds for C.
   type(im_vec2)           :: rmin, rmax        !< Item rectangle.
   character(len=48)       :: what              !< Case description.
   integer(int32)          :: moved             !< Frames where Dear ImGui changed the value.
   integer(int32)          :: nan_frames        !< Frames where both values are NaN.
   integer(int32)          :: nan_diff          !< ... with different bits.
   real(real32), parameter :: SPEEDS(6) = [0.0_real32, 1.0_real32, 0.1_real32, 0.01_real32, 7.25_real32, 0.001_real32] !< Speeds.
   real(real32), parameter :: GRABS(3) = [12.0_real32, 1.0_real32, 30.0_real32] !< GrabMinSize.
   real(real32), parameter :: DEADS(3) = [4.0_real32, 0.0_real32, 9.5_real32] !< LogSliderDeadzone.

   call to_c('##w', label)
   lastx = -1000_int32
   moved = 0_int32
   nan_frames = 0_int32
   nan_diff = 0_int32
   do c = 1_int32, count_of(NWIDGET)
      k = modulo(c, 4_int32) + 1_int32
      slider = modulo(c / 4_int32, 2_int32) == 0_int32
      flags = 0_int32
      if (rnd_int(0_int32, 2_int32) == 0_int32) flags = ior(flags, UI_SLIDER_FLAGS_LOGARITHMIC)
      if (slider) then
         if (rnd_int(0_int32, 2_int32) == 0_int32) flags = ior(flags, UI_SLIDER_FLAGS_ALWAYS_CLAMP)
      else
         flags = ior(flags, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE) ! (FIGURE's drags)
      endif
      if (rnd_int(0_int32, 11_int32) == 0_int32) flags = ior(flags, UI_SLIDER_FLAGS_READ_ONLY)
      if (rnd_int(0_int32, 11_int32) == 0_int32) flags = ior(flags, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)
      unbounded = (.not. slider) .and. rnd_int(0_int32, 3_int32) == 0_int32
      if (.not. slider .and. .not. unbounded .and. rnd_int(0_int32, 9_int32) == 0_int32) &
         flags = ior(flags, UI_SLIDER_FLAGS_WRAP_AROUND)
      speed = SPEEDS(rnd_int(1_int32, 6_int32))
      call random_range(k, lo, hi)
      if (slider .or. .not. unbounded) then
         if (k == 1_int32) then ! sliders: half the int range at most
            lo = max(-1.0e9_real64, min(1.0e9_real64, lo))
            hi = max(-1.0e9_real64, min(1.0e9_real64, hi))
         endif
      endif
      fmt = trim(FMT_REAL(rnd_int(1_int32, NBIG_REAL)))
      if (rnd_int(0_int32, 4_int32) == 0_int32) fmt = trim(FMT_REAL(rnd_int(1_int32, size(FMT_REAL, kind=int32))))
      if (k == 1_int32) fmt = '%d'
      if (k == 2_int32) fmt = '%lld'
      call to_c(trim(fmt), fbuf)
      wid = rnd_int(60_int32, 800_int32)
      sin%grab_min_size = GRABS(rnd_int(1_int32, 3_int32))
      sin%log_slider_deadzone = DEADS(rnd_int(1_int32, 3_int32))
      sst = ui_slider_state()
      dst = ui_drag_state()
      din = ui_drag_input()
      select case (k)
      case (1)
         l32 = int(lo, int32)
         h32 = int(hi, int32)
         v32 = int(lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64), int32)
         if (unbounded) then
            l32 = -huge(l32) - 1_int32
            h32 = huge(h32)
         endif
         b32 = v32
      case (2)
         l64 = int(lo, int64)
         h64 = int(hi, int64)
         v64 = int(lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64), int64)
         if (unbounded) then
            l64 = -huge(l64) - 1_int64
            h64 = huge(h64)
         endif
         b64 = v64
      case (3)
         lf = real(lo, real32)
         hf = real(hi, real32)
         vf = real(lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64), real32)
         if (unbounded) then
            lf = -huge(lf)
            hf = huge(hf)
         endif
         bf = vf
      case default
         ld = lo
         hd = hi
         vd = lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64)
         if (unbounded) then
            ld = -huge(ld)
            hd = huge(hd)
         endif
         bd = vd
      endselect
      nmove = rnd_int(4_int32, 30_int32)
      down = .false.
      shift = .false.
      alt = .false.
      active = .false.
      ok_case = .true.
      write(what, '(A,I0,A,I0,A,I0)') merge('slider', 'drag  ', slider)//' type ', k, ' flags ', flags, ' case ', c
      x = -100_int32
      y = -100_int32
      xprev = x
      yprev = y
      maxd2 = 0.0_real32
      xclick = 0_int32
      yclick = 0_int32
      call ig_set_style_var('GrabMinSize', real(sin%grab_min_size, real64))
      call ig_set_style_var('LogSliderDeadzone', real(sin%log_slider_deadzone, real64))
      do f = 0_int32, nmove + 4_int32
         ! the input of this frame, queued before it
         pressed = .false.
         if (f == 1_int32) then ! rest over the widget: a point at least 7 pixels from the last click
            x = rnd_int(int(fbb(1)) + 2_int32, int(fbb(3)) - 3_int32)
            if (abs(x - lastx) < 7_int32) x = merge(x + 7_int32, x - 7_int32, x < lastx)
            x = max(int(fbb(1)) + 2_int32, min(int(fbb(3)) - 3_int32, x))
            if (abs(x - lastx) < 7_int32) x = merge(int(fbb(1)) + 2_int32, int(fbb(3)) - 3_int32, lastx > int(fbb(1)) + 9_int32)
            y = int((fbb(2) + fbb(4)) * 0.5_real32)
            call test_mouse_move(real(x, real64), real(y, real64))
         elseif (f == 2_int32) then
            call test_mouse_button(.true.)
            down = .true.
            pressed = .true.
            xclick = x
            yclick = y
            lastx = x
            maxd2 = 0.0_real32
         elseif (f >= 3_int32 .and. f < nmove + 3_int32) then
            if (slider) then
               x = rnd_int(int(fbb(1)) - 40_int32, int(fbb(3)) + 40_int32)
            else
               x = x + rnd_int(-6_int32, 6_int32) * merge(1_int32, 7_int32, rnd_int(0_int32, 3_int32) > 0_int32)
            endif
            y = y + rnd_int(-2_int32, 2_int32)
            call test_mouse_move(real(x, real64), real(y, real64))
            if (.not. slider .and. rnd_int(0_int32, 7_int32) == 0_int32) then
               shift = .not. shift
               call test_key('shift', down=shift)
            elseif (.not. slider .and. rnd_int(0_int32, 9_int32) == 0_int32) then
               alt = .not. alt
               call test_key('alt', down=alt)
            endif
         elseif (f == nmove + 3_int32) then
            call test_mouse_button(.false.)
            down = .false.
            if (shift) call test_key('shift', down=.false.)
            if (alt) call test_key('alt', down=.false.)
            shift = .false.
            alt = .false.
         elseif (f == nmove + 4_int32) then
            call test_mouse_move(-100.0_real64, -100.0_real64)
         endif
         if (.not. app%next_frame()) error stop 'figure_test_ui_scalar: next_frame returned false headless'
         ! Dear ImGui's widget
         call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
         if (ig_begin('widgets', flags=ImGuiWindowFlags_NoDecoration)) then
            call igSetNextItemWidth(real(wid, c_float))
            pmin = c_null_ptr
            pmax = c_null_ptr
            select case (k)
            case (1)
               if (.not. unbounded) pmin = c_loc(l32)
               if (.not. unbounded) pmax = c_loc(h32)
               if (slider) then
                  changed_c = logical(igSliderScalar(label, UI_DATA_TYPE_S32, c_loc(v32), c_loc(l32), c_loc(h32), &
                                                     c_loc(fbuf), flags))
               else
                  changed_c = logical(igDragScalar(label, UI_DATA_TYPE_S32, c_loc(v32), speed, pmin, pmax, &
                                                   c_loc(fbuf), flags))
               endif
            case (2)
               if (.not. unbounded) pmin = c_loc(l64)
               if (.not. unbounded) pmax = c_loc(h64)
               if (slider) then
                  changed_c = logical(igSliderScalar(label, UI_DATA_TYPE_S64, c_loc(v64), c_loc(l64), c_loc(h64), &
                                                     c_loc(fbuf), flags))
               else
                  changed_c = logical(igDragScalar(label, UI_DATA_TYPE_S64, c_loc(v64), speed, pmin, pmax, &
                                                   c_loc(fbuf), flags))
               endif
            case (3)
               if (.not. unbounded) pmin = c_loc(lf)
               if (.not. unbounded) pmax = c_loc(hf)
               if (slider) then
                  changed_c = logical(igSliderScalar(label, UI_DATA_TYPE_FLOAT, c_loc(vf), c_loc(lf), c_loc(hf), &
                                                     c_loc(fbuf), flags))
               else
                  changed_c = logical(igDragScalar(label, UI_DATA_TYPE_FLOAT, c_loc(vf), speed, pmin, pmax, &
                                                   c_loc(fbuf), flags))
               endif
            case default
               if (.not. unbounded) pmin = c_loc(ld)
               if (.not. unbounded) pmax = c_loc(hd)
               if (slider) then
                  changed_c = logical(igSliderScalar(label, UI_DATA_TYPE_DOUBLE, c_loc(vd), c_loc(ld), c_loc(hd), &
                                                     c_loc(fbuf), flags))
               else
                  changed_c = logical(igDragScalar(label, UI_DATA_TYPE_DOUBLE, c_loc(vd), speed, pmin, pmax, &
                                                   c_loc(fbuf), flags))
               endif
            endselect
            rmin = igGetItemRectMin()
            rmax = igGetItemRectMax()
            fbb = [rmin%x, rmin%y, rmax%x, rmax%y]
            if (pressed) then
               active = igGetActiveID() /= 0_c_int
               if (.not. active) ok_case = .false.
            endif
         endif
         call ig_end()
         if (.not. down) active = .false.
         ! B, on the same geometry and input
         if (slider) then
            sin%active = active
            sin%just_activated = pressed
            sin%mouse_pos = [real(x, real32), real(y, real32)]
            select case (k)
            case (1)
               call ui_slider_behavior(fbb, b32, l32, h32, trim(fmt), flags, sin, sst, gb, chb)
            case (2)
               call ui_slider_behavior(fbb, b64, l64, h64, trim(fmt), flags, sin, sst, gb, chb)
            case (3)
               call ui_slider_behavior(fbb, bf, lf, hf, trim(fmt), flags, sin, sst, gb, chb)
            case default
               call ui_slider_behavior(fbb, bd, ld, hd, trim(fmt), flags, sin, sst, gb, chb)
            endselect
         elseif (active) then
            dx = real(x, real32) - real(xprev, real32)
            dy = real(y, real32) - real(yprev, real32)
            din%mouse_delta = [dx, dy]
            if (.not. pressed) then
               dx = real(x, real32) - real(xclick, real32)
               dy = real(y, real32) - real(yclick, real32)
               d2 = (dx * dx) + (dy * dy)
               if (.not. (maxd2 >= d2)) maxd2 = d2
            endif
            din%dragging = maxd2 >= 9.0_real32
            din%just_activated = pressed
            din%key_shift = shift
            din%key_alt = alt
            select case (k)
            case (1)
               call ui_drag_behavior(b32, speed, l32, h32, trim(fmt), flags, din, dst, chb)
            case (2)
               call ui_drag_behavior(b64, speed, l64, h64, trim(fmt), flags, din, dst, chb)
            case (3)
               call ui_drag_behavior(bf, speed, lf, hf, trim(fmt), flags, din, dst, chb)
            case default
               call ui_drag_behavior(bd, speed, ld, hd, trim(fmt), flags, din, dst, chb)
            endselect
         endif
         xprev = x
         yprev = y
         if (f == 0_int32) cycle ! (the geometry only)
         if (changed_c) moved = moved + 1_int32
         select case (k)
         case (1)
            call tally(8_int32, v32 == b32, trim(what)//' S32 C '//hex64(int(v32, int64))//' B '//hex64(int(b32, int64)))
         case (2)
            call tally(8_int32, v64 == b64, trim(what)//' S64 C '//hex64(v64)//' B '//hex64(b64))
         case (3)
            if (vf /= vf .and. bf /= bf) nan_frames = nan_frames + 1_int32
            if (vf /= vf .and. bf /= bf .and. transfer(vf, 0_int32) /= transfer(bf, 0_int32)) nan_diff = nan_diff + 1_int32
            call tally(8_int32, transfer(vf, 0_int32) == transfer(bf, 0_int32) .or. (vf /= vf .and. bf /= bf), &
                       trim(what)//' Float C '// &
                       hex64(int(transfer(vf, 0_int32), int64))//' B '//hex64(int(transfer(bf, 0_int32), int64))// &
                       ' format '//trim(fmt))
         case default
            if (vd /= vd .and. bd /= bd) nan_frames = nan_frames + 1_int32
            if (vd /= vd .and. bd /= bd .and. transfer(vd, 0_int64) /= transfer(bd, 0_int64)) nan_diff = nan_diff + 1_int32
            call tally(8_int32, transfer(vd, 0_int64) == transfer(bd, 0_int64) .or. (vd /= vd .and. bd /= bd), &
                       trim(what)//' Double C '// &
                       hex64(transfer(vd, 0_int64))//' B '//hex64(transfer(bd, 0_int64))//' format '//trim(fmt))
         endselect
      enddo
      call tally(8_int32, ok_case, trim(what)//': not activated by the press')
   enddo
   write(output_unit, '(A,I0,A,I0,A,I0,A)') 'section 8: ', moved, ' frames where Dear ImGui changed the value, ', &
      nan_frames, ' where both values are NaN (a degenerate range), ', nan_diff, ' of them with other bits'
   call ig_set_style_var('GrabMinSize', grab0)
   call ig_set_style_var('LogSliderDeadzone', dead0)
   endsubroutine section_widgets
endprogram figure_test_ui_scalar
