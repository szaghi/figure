!< figure_test_ui_scalar, the Fortran core's scalar widgets' numbers (figure_ui_scalar*), checked against values recorded.
program figure_test_ui_scalar
!< figure_test_ui_scalar, the Fortran core's scalar widgets' numbers (figure_ui_scalar*), checked against values recorded.
!<
!< szaghi/figure#15 P19, P27 (K12): implementation B's results, checked against the values recorded from B where each
!< equalled Dear ImGui's bit for bit (texts character for character) in the side-by-side test (figure_test_expect,
!< src/tests/data/sbs), for the data types FIGURE uses (S32, S64, Float, Double). Long series are checked as 64-bit
!< digests (FNV-1a) of every result, per format or per block of cases:
!<
!< 1. `ui_parse_format_find_start`, `...find_end`, `...trim_decorations` (32-byte buffer), `...sanitize_for_printing`,
!<    `...sanitize_for_scanning`, `...precision` on the formats of FMT_PARSE (FIGURE's, flags, widths, precisions,
!<    length modifiers, text and `%%` around, malformed ones): one text per format (`parse "<format>"`);
!< 2. `ui_data_type_format_string` (as `DataTypeFormatString`, glibc's `vsnprintf` into 64 bytes) for every format of
!<    the four tables: NBIG values for each format FIGURE uses (`%d`, `%lld`, `%.3f`, `%f`, `%.6g`, `%g`, `%e`,
!<    `%.0f deg`), NSMALL for the others (flags, widths, `%a`, `%#g`, long precisions cut at 63 characters, text and
!<    `%%` around); values: random bits (subnormals, NaNs with payloads and signs, infinities, signed zeros),
!<    decimal-like values, ties at the precision (binary ties such as 0.125, near-decimal ones), extremes (a digest per
!<    format and type, `format <type> "<format>"`);
!< 3. `ui_round_scalar_with_format` (as `RoundScalarWithFormatT`) on the same real formats and values, Float and
!<    Double (`round "<format>"`);
!< 4. text to numbers: `ui_strtod`, `ui_strtof` (value and characters read; on Linux also against the C library's
!<    `strtod`, `strtof`, glibc, an oracle kept) and `ui_data_type_apply_from_text` (with and without the empty text's
!<    value) for the four data types and integer formats (`%d`, `%i`, `%u`, `%x`, `%lld`, `%llu`, `%d` of an S64, a
!<    format with text before it, `%-5d` that glibc refuses), on NSTR strings: edge cases (hexadecimal floats,
!<    `inf`/`infinity` prefixes, `nan(...)`, `0x` alone, exponents without digits, overflow, underflow, subnormal
!<    boundaries), values printed in many formats, exact float halfway points and their neighbours, random digit
!<    strings up to 800 digits, random characters (`text strings <first>-<last>`). The texts whose `sscanf` result
!<    changed across glibc versions (figure_ui_scalar_text's notes: an exponent without digits, `0x.`, `nan(` with
!<    `%f`, a prefix `0x` or `0b` without digits with `%x`, `%i`; `real_class`, `integer_prefix`) are also checked
!<    against ISO C's result (a matching failure, or `strtod`'s NaN for `nan(n-char-sequence)`);
!< 5. `ui_data_type_clamp` (each bound optional), `ui_data_type_apply_op` (+, -, near the integer limits) and
!<    `ui_data_type_compare` (`ops <first>-<last>`);
!< 6. `ui_scale_value_from_ratio` (as `ScaleValueFromRatioT`): NSCALE positions for each type, linear and
!<    logarithmic, ranges crossing zero, negative, backwards, dead zones (`scale <first>-<last>`), no value NaN; and,
!<    not as Dear ImGui (NaN there: figure_ui_scalar's note), a logarithmic range from 0 to a negative end written
!<    backwards equal to the same range written forwards at the opposite position (checks of the test's own). The
!<    `scale` digests were recorded again with that fix (szaghi/figure#20);
!< 7. `ui_slider_behavior`'s grab rectangle on an inactive slider (as `SliderBehaviorT`, `ScaleRatioFromValueT`) for
!<    NGRAB frames, sizes, values, flags (logarithmic, vertical) and styles (`GrabMinSize`, `LogSliderDeadzone`)
!<    (`grab <first>-<last>`), every coordinate finite (checks of the test's own). Where a logarithmic range's side
!<    collapses to the epsilon, or a single-precision quotient overflows (an epsilon near 1e-40), Dear ImGui's ratio is
!<    ±Inf or NaN: B gives the dead zone's edge, or takes that logarithm in double precision (Seth's two cases checked
!<    exactly). The `grab` digests were recorded again with that fix (szaghi/figure#20);
!< 8. NWIDGET sliders and drags, each pressed, moved by scripted mouse steps (Shift and Alt held on some), released: the
!<    values `ui_slider_behavior` and `ui_drag_behavior` compute on every frame from the widget's geometry (a framed
!<    item of the case's width, laid out by the headless application: `widget <case>: frame`) and the input
!<    (`widget <case>`; a NaN counted as one value whatever its bits: its sign through later arithmetic depends on the
!<    compiler's floating-point model, ifx's default rewriting `a - b` as `a + (-b)`).
!<
!< The values come from a fixed xorshift sequence (the recordings are of it); FIGURE_TEST_SEED=n runs another one and
!< FIGURE_TEST_QUICK=1 a tenth (neither has a recording: the replay then fails).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_intptr_t, c_loc, c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64, output_unit
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite, ieee_set_underflow_mode, ieee_support_underflow_control
use, intrinsic :: ieee_exceptions, only : ieee_all, ieee_get_status, ieee_invalid, ieee_set_flag, &
                                          ieee_set_halting_mode, ieee_set_status, ieee_status_type, ieee_support_halting
use figure, only : app_object, ig_begin, ig_dummy, ig_end, ig_frame_height, ig_item_rect, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration
use figure_test_expect, only : expect, expect_done, expect_skip, LIBM_RECORDED
use figure_ui_scalar, only : ui_data_type_apply_op, ui_data_type_clamp, ui_data_type_compare, ui_drag_behavior, &
                             ui_drag_input, ui_drag_state, ui_scale_ratio_from_value, ui_scale_value_from_ratio, &
                             ui_slider_behavior, &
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

interface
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
character(len=SLEN), allocatable    :: strs(:)        !< Strings read (section 4).
integer(int32),      allocatable    :: strl(:)        !< Their lengths.
integer(int32)                      :: nstr           !< Strings.
integer(int32)                      :: s              !< Section.
character(len=16)                   :: quick          !< FIGURE_TEST_QUICK: fewer values.
character(len=24)                   :: seed_text      !< FIGURE_TEST_SEED: another sequence of values.
integer(int64)                      :: seed_add       !< Its number.
integer(int64)                      :: dh(2)          !< The digest being made.
integer(int64)                      :: dn             !< ... its values.
logical                             :: ok_e           !< The recorded checks passed.

! Gradual underflow: nvfortran's main program starts with subnormal operands taken as zero (DAZ), which turns a
! subnormal Float into 0 when it becomes a Double; the recorded values keep it (as gfortran's default does).
if (ieee_support_underflow_control()) call ieee_set_underflow_mode(.true.)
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
if (.not. app%next_frame()) error stop 'figure_test_ui_scalar: next_frame returned false headless'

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
call expect_done(ok_e)
do s = 1_int32, 8_int32
   test_passed(s) = fails(s) == 0_int64
   write(output_unit, '(A,I0,A,I0,A,I0)') 'section ', s, ': checks of its own ', checks(s), ', differences ', fails(s)
enddo
write(output_unit, '(A,4(I0,A),I0)') 'section 4, libc-dependent texts (checked against ISO C): exponent '// &
   'without digits ', dep_count(1), ', 0x. ', dep_count(2), ', nan( ', dep_count(3), ', integer prefix ', dep_count(4)
write(output_unit, '(A,*(L2))') 'figure_test_ui_scalar checks:', test_passed, ok_e
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed) .and. ok_e
if (.not. (all(test_passed) .and. ok_e)) error stop 1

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

   pure function low32(x) result(w)
   !< The low 32 bits of x as an int32 (two's complement): `int(x, int32)` of a value out of the int32 range is the
   !< compiler's choice (gfortran wraps, the recording's values; nvfortran need not).
   integer(int64), intent(in) :: x !< Value.
   integer(int32)             :: w !< Its low 32 bits.
   integer(int64)             :: u !< They, unsigned.

   u = iand(x, 4294967295_int64)
   if (u > 2147483647_int64) u = u - 4294967296_int64
   w = int(u, int32)
   endfunction low32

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
      p = rnd_int(-100000_int32, 100000_int32) ! (the draws sequenced: their order in one expression is the compiler's)
      v = real(p, real64) / 2.0_real64**rnd_int(0_int32, 12_int32)
   case (7) ! moderate values
      v = rnd_unit() - 0.5_real64
      v = v * 10.0_real64**rnd_int(-8_int32, 12_int32)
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
   type(ieee_status_type)     :: env !< The floating-point environment.

   if (modulo(i, 3_int32) == 0_int32) then
      v = transfer(low32(rnd()), v)
   else
      d = gen_double(i)
      if (iand(transfer(d, 0_int64), huge(0_int64)) > int(z'7FF0000000000000', int64)) then
         ! a NaN of any bits (tested by its bits: a comparison signals invalid on a signaling NaN, an ordered one on any
         ! NaN), converted as C's (float) converts it: invalid raised on a signaling one, on purpose, with invalid's
         ! halting off (a debug build halts on it), the flags quiet before ieee_support_halting (nvfortran's probe
         ! halts on a flag raised), the environment restored after
         call ieee_get_status(env)
         call ieee_set_flag(ieee_all, .false.)
         if (ieee_support_halting(ieee_invalid)) call ieee_set_halting_mode(ieee_invalid, .false.)
         v = real(d, real32)
         call ieee_set_status(env)
      elseif (abs(d) > real(huge(v), real64)) then ! (out of a float's range: its bits instead)
         v = transfer(low32(ishft(rnd(), -32)), v)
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
      k = merge(2147483647_int64, -2147483648_int64, rnd_int(0_int32, 1_int32) == 0) ! (the recording's order: first)
      k = int(rnd_int(-5_int32, 5_int32), int64) + k
   case (4)
      k = huge(k) - int(rnd_int(0_int32, 5_int32), int64)
      if (rnd_int(0_int32, 1_int32) == 1_int32) k = -k - 1_int64
   case default
      k = rnd()
      k = ishft(k, -rnd_int(1_int32, 62_int32))
      if (rnd_int(0_int32, 1_int32) == 1_int32) k = -k
   endselect
   endfunction gen_int64

   ! C strings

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
   !< One check of the test's own; the first differences printed.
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

   ! digests of the results (FNV-1a, 64 bits)

   subroutine dg_start()
   !< A digest started.

   dh = [3421674724_int64, 2216829733_int64] ! 0xCBF29CE4, 0x84222325
   dn = 0_int64
   endsubroutine dg_start

   subroutine dg_word(w)
   !< A 32-bit word folded in: h = (h xor w) * 0x100000001B3 mod 2**64, in 32-bit halves (no overflow).
   integer(int32), intent(in) :: w   !< Word.
   integer(int64), parameter  :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter  :: P = 435_int64          !< 0x1B3, the prime's low part (its high part: 2**40).
   integer(int64)             :: lo, hi, plo           !< Halves, a product.

   lo = ieor(dh(2), iand(int(w, int64), M32))
   hi = dh(1)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   dh = [hi, iand(plo, M32)]
   endsubroutine dg_word

   subroutine dg_i8(v)
   !< An int64 folded in (one value).
   integer(int64), intent(in) :: v !< Value.

   call dg_word(int(iand(v, 4294967295_int64), int32))
   call dg_word(int(ishft(v, -32), int32))
   dn = dn + 1_int64
   endsubroutine dg_i8

   subroutine dg_i4(v)
   !< An int32 folded in (one value).
   integer(int32), intent(in) :: v !< Value.

   call dg_word(v)
   dn = dn + 1_int64
   endsubroutine dg_i4

   subroutine dg_l(v)
   !< A logical folded in (one value).
   logical, intent(in) :: v !< Value.

   call dg_word(merge(1_int32, 0_int32, v))
   dn = dn + 1_int64
   endsubroutine dg_l

   subroutine dg_text(t)
   !< A text folded in (one value): its length, its characters.
   character(len=*), intent(in) :: t !< Text.
   integer(int32)               :: k !< Character.

   call dg_word(len(t, kind=int32))
   do k = 1_int32, len(t, kind=int32)
      call dg_word(iachar(t(k:k), kind=int32))
   enddo
   dn = dn + 1_int64
   endsubroutine dg_text

   subroutine dg_emit(label)
   !< The digest checked: `n <values> <16 hexadecimal digits>`.
   character(len=*), intent(in) :: label !< Label.
   character(len=48)            :: t     !< Text.

   write(t, '(A,I0,1X,Z8.8,Z8.8)') 'n ', dn, dh(1), dh(2)
   call expect(label, trim(t))
   endsubroutine dg_emit

   subroutine dg_emit_math(label)
   !< The digest of results computed with the math library's `log` and `pow` (sections 6, 7) checked where the math
   !< library is the recordings' (LIBM_RECORDED), skipped elsewhere: Intel's (ifx), Apple's and MinGW's last bit
   !< differs from glibc's for some arguments, and the recording holds gfortran's (glibc's) results, as bits (a digest:
   !< no tolerance applies).
   character(len=*), intent(in) :: label !< Label.

   if (LIBM_RECORDED) then
      call dg_emit(label)
   else
      call expect_skip(label)
   endif
   endsubroutine dg_emit_math

   pure function blk(i, n) result(t)
   !< The block label of the cases up to `i` (blocks of `n`): `<first>-<last>`.
   integer(int32), intent(in) :: i !< Last case.
   integer(int32), intent(in) :: n !< Cases a block.
   character(len=24)          :: t !< Text.

   write(t, '(I0,A,I0)') ((i - 1_int32) / n) * n + 1_int32, '-', i
   endfunction blk

   ! 1. ImParseFormat*

   subroutine section_parse()
   !< The format parsing on FMT_PARSE: one text per format, B's results.
   character(len=64)              :: b                !< A result.
   character(len=:), allocatable  :: f                !< Format.
   integer(int32)                 :: i, k, n, bs, be, first, last !< Counters, positions.
   integer(int32), parameter      :: DEFAULTS(3) = [3_int32, 0_int32, -7_int32] !< Default precisions.
   character(len=512)             :: t                !< The results.

   do i = 1_int32, size(FMT_PARSE, kind=int32)
      f = trim(FMT_PARSE(i))
      bs = ui_parse_format_find_start(f)
      write(t, '(A,I0)') 'start ', bs
      if (bs <= len(f)) then
         be = ui_parse_format_find_end(f, bs)
         write(t, '(A,A,I0)') trim(t), ' end ', be
      endif
      call ui_parse_format_trim_decorations(f, 32_int32, first, last)
      t = trim(t) // ' trim "' // f(first:last) // '"'
      if (bs <= len(f)) then
         call ui_parse_format_sanitize_for_printing(f(bs:), b, n)
         t = trim(t) // ' print "' // b(1:n) // '"'
      endif
      call ui_parse_format_sanitize_for_scanning(f, b, n)
      t = trim(t) // ' scan "' // b(1:n) // '"'
      do k = 1_int32, 3_int32
         write(t, '(A,A,I0)') trim(t), ' precision ', ui_parse_format_precision(f, DEFAULTS(k))
      enddo
      call expect('parse "' // f // '"', trim(t))
   enddo
   endsubroutine section_parse

   ! 2. DataTypeFormatString

   subroutine section_format()
   !< `ui_data_type_format_string` of the four data types on their format tables: a digest per format and type.
   integer(int32)    :: i, j, nv, nb  !< Format, value, values, length.
   integer(int32)    :: v32           !< An S32.
   integer(int64)    :: v64           !< An S64.
   real(real32)      :: f32           !< A Float.
   real(real64)      :: f64           !< A Double.
   character(len=63) :: b             !< B's text.
   integer(int64)    :: hd(2), nd     !< The Double's digest (the Float's being made).

   do i = 1_int32, size(FMT_S32, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_S32))
      call dg_start()
      do j = 1_int32, nv
         if (modulo(j, 6_int32) < 2_int32) then
            v32 = transfer(gen_int64(j), 0_int32)
         else
            v32 = int(max(-2147483648_int64, min(2147483647_int64, gen_int64(j))), int32)
         endif
         call ui_data_type_format_string(b, nb, v32, trim(FMT_S32(i)))
         call dg_text(b(1:nb))
      enddo
      call dg_emit('format S32 "' // trim(FMT_S32(i)) // '"')
   enddo
   do i = 1_int32, size(FMT_S64, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_S64))
      call dg_start()
      do j = 1_int32, nv
         v64 = gen_int64(j)
         call ui_data_type_format_string(b, nb, v64, trim(FMT_S64(i)))
         call dg_text(b(1:nb))
      enddo
      call dg_emit('format S64 "' // trim(FMT_S64(i)) // '"')
   enddo
   do i = 1_int32, size(FMT_REAL, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_REAL))
      call dg_start()
      hd = dh
      nd = dn
      do j = 1_int32, nv
         f64 = gen_double(j)
         call ui_data_type_format_string(b, nb, f64, trim(FMT_REAL(i)))
         call dg_swap(hd, nd)
         call dg_text(b(1:nb))
         call dg_swap(hd, nd)
         f32 = gen_float(j)
         call ui_data_type_format_string(b, nb, f32, trim(FMT_REAL(i)))
         call dg_text(b(1:nb))
      enddo
      call dg_emit('format Float "' // trim(FMT_REAL(i)) // '"')
      call dg_swap(hd, nd)
      call dg_emit('format Double "' // trim(FMT_REAL(i)) // '"')
   enddo
   endsubroutine section_format

   subroutine dg_swap(h, n)
   !< The digest being made swapped with another (two series made side by side).
   integer(int64), intent(inout) :: h(2) !< The other's state.
   integer(int64), intent(inout) :: n    !< ... its values.
   integer(int64)                :: t(2), m !< Swap.

   t = dh
   m = dn
   dh = h
   dn = n
   h = t
   n = m
   endsubroutine dg_swap

   ! 3. RoundScalarWithFormatT

   subroutine section_round()
   !< `ui_round_scalar_with_format` of Floats and Doubles on the real formats: a digest per format.
   integer(int32) :: i, j, nv !< Format, value, values.
   real(real64)   :: f64      !< A Double.
   real(real32)   :: f32      !< A Float.

   do i = 1_int32, size(FMT_REAL, kind=int32)
      nv = count_of(merge(NBIG, NSMALL, i <= NBIG_REAL))
      call dg_start()
      do j = 1_int32, nv
         f64 = gen_double(j)
         call dg_i8(transfer(ui_round_scalar_with_format(trim(FMT_REAL(i)), f64), 0_int64))
         f32 = gen_float(j)
         call dg_i4(transfer(ui_round_scalar_with_format(trim(FMT_REAL(i)), f32), 0_int32))
      enddo
      call dg_emit('round "' // trim(FMT_REAL(i)) // '"')
   enddo
   endsubroutine section_round

   ! 4. text to numbers

   subroutine section_text()
   !< `ui_strtod`, `ui_strtof` and `ui_data_type_apply_from_text` on the strings: a digest per block of 1000 strings;
   !< on Linux `ui_strtod` and `ui_strtof` against glibc's `strtod`, `strtof`; the libc-dependent texts against ISO C.
   integer(int32), parameter      :: NB = 1000_int32 !< Strings a block.
   character(kind=c_char), target :: cs(SLEN + 1)  !< The string, for C.
   real(real64)                   :: db            !< Double read.
   real(real32)                   :: fb            !< Float read.
   integer(int32)                 :: i, k, used    !< String, format, characters read.
   integer(int32)                 :: i32b, e32     !< S32s.
   integer(int64)                 :: i64b, e64     !< S64s.
   real(real32)                   :: f32b, ef      !< Floats.
   real(real64)                   :: f64b, ed      !< Doubles.
   logical                        :: chb           !< Changed.
   character(len=:), allocatable  :: t             !< The string.
   integer(int32)                 :: dep           !< Its libc-dependent class for `%f` (0: none).
   logical                        :: closed        !< `nan(` closed by `)`.
   integer(int64)                 :: old64         !< A value's bits before reading.
   integer(int32)                 :: old32         !< A float's bits before reading.

   call dg_start()
   do i = 1_int32, nstr
      t = strs(i)(1:strl(i))
      call to_c(t, cs)
      call ui_strtod(t, db, used)
      call dg_i8(transfer(db, 0_int64))
      call dg_i4(used)
      call libc_strtod(cs, t, db, used)
      call ui_strtof(t, fb, used)
      call dg_i4(transfer(fb, 0_int32))
      call dg_i4(used)
      call libc_strtof(cs, t, fb, used)
      if (strl(i) <= 600_int32) then ! (InputScalar's texts are short; long ones only for strtod)
         ! floats and doubles, with and without the empty text's value; a text of a libc-dependent class checked
         ! against ISO C's result too
         dep = real_class(t, closed)
         if (dep > 0_int32) dep_count(dep) = dep_count(dep) + 1_int64
         f64b = gen_double(i)
         old64 = transfer(f64b, 0_int64)
         ed = gen_double(i + 7_int32)
         if (modulo(i, 2_int32) == 0_int32) then
            call ui_data_type_apply_from_text(t, f64b, '%f', chb)
         else
            call ui_data_type_apply_from_text(t, f64b, '%f', chb, ed)
         endif
         call dg_l(chb)
         call dg_i8(transfer(f64b, 0_int64))
         if (dep > 0_int32) then ! ISO C: a matching failure, but for `nan(n-char-sequence)`, strtod's NaN
            if (closed) then
               call tally(4_int32, (chb .eqv. transfer(db, 0_int64) /= old64) .and. &
                          transfer(f64b, 0_int64) == transfer(db, 0_int64), 'apply double (ISO C) "'//t//'"')
            else
               call tally(4_int32, (.not. chb) .and. transfer(f64b, 0_int64) == old64, 'apply double (ISO C) "'//t//'"')
            endif
         endif
         f32b = gen_float(i)
         old32 = transfer(f32b, 0_int32)
         ef = gen_float(i + 7_int32)
         if (modulo(i, 2_int32) == 0_int32) then
            call ui_data_type_apply_from_text(t, f32b, '%f', chb)
         else
            call ui_data_type_apply_from_text(t, f32b, '%f', chb, ef)
         endif
         call dg_l(chb)
         call dg_i4(transfer(f32b, 0_int32))
         if (dep > 0_int32) then
            if (closed) then
               call tally(4_int32, (chb .eqv. transfer(fb, 0_int32) /= old32) .and. &
                          transfer(f32b, 0_int32) == transfer(fb, 0_int32), 'apply float (ISO C) "'//t//'"')
            else
               call tally(4_int32, (.not. chb) .and. transfer(f32b, 0_int32) == old32, 'apply float (ISO C) "'//t//'"')
            endif
         endif
         ! integers, each format in turn
         k = modulo(i, size(FMT_SCAN_S32, kind=int32)) + 1_int32
         i32b = low32(rnd())
         old32 = i32b
         e32 = int(rnd_int(-1000_int32, 1000_int32), int32)
         if (modulo(i, 3_int32) == 0_int32) then
            call ui_data_type_apply_from_text(t, i32b, trim(FMT_SCAN_S32(k)), chb, e32)
         else
            call ui_data_type_apply_from_text(t, i32b, trim(FMT_SCAN_S32(k)), chb)
         endif
         call dg_l(chb)
         call dg_i4(i32b)
         if (integer_prefix(t, trim(FMT_SCAN_S32(k)))) then ! ISO C: a matching failure
            dep_count(4) = dep_count(4) + 1_int64
            call tally(4_int32, (.not. chb) .and. i32b == old32, &
                       'apply S32 (ISO C) "'//t//'" format '//trim(FMT_SCAN_S32(k)))
         endif
         k = modulo(i, size(FMT_SCAN_S64, kind=int32)) + 1_int32
         i64b = rnd()
         old64 = i64b
         e64 = rnd()
         if (modulo(i, 3_int32) == 1_int32) then
            call ui_data_type_apply_from_text(t, i64b, trim(FMT_SCAN_S64(k)), chb, e64)
         else
            call ui_data_type_apply_from_text(t, i64b, trim(FMT_SCAN_S64(k)), chb)
         endif
         call dg_l(chb)
         call dg_i8(i64b)
         if (integer_prefix(t, trim(FMT_SCAN_S64(k)))) then
            dep_count(4) = dep_count(4) + 1_int64
            call tally(4_int32, (.not. chb) .and. i64b == old64, &
                       'apply S64 (ISO C) "'//t//'" format '//trim(FMT_SCAN_S64(k)))
         endif
      endif
      if (modulo(i, NB) == 0_int32 .or. i == nstr) then
         call dg_emit('text strings ' // trim(blk(i, NB)))
         call dg_start()
      endif
   enddo
   endsubroutine section_text

   subroutine libc_strtod(cs, t, db, used)
   !< On Linux, glibc's `strtod` against B's (value and characters read): an oracle kept.
   character(kind=c_char), target, intent(in) :: cs(SLEN + 1) !< The string, for C.
   character(len=*),               intent(in) :: t     !< The string.
   real(real64),                   intent(in) :: db    !< B's value.
   integer(int32),                 intent(in) :: used  !< B's characters read.
#if defined(__linux__)
   type(c_ptr)                                :: endp  !< `strtod`'s end.
   real(real64)                               :: dc    !< C's value.

   dc = c_strtod(c_loc(cs), endp)
   call tally(4_int32, transfer(dc, 0_int64) == transfer(db, 0_int64) .and. offset(endp, c_loc(cs)) - 1_int32 == used, &
              'strtod "'//t//'" C '//hex64(transfer(dc, 0_int64))//' B '//hex64(transfer(db, 0_int64)))
#else
   if (len(t) < 0 .or. size(cs) < 0 .or. used < 0 .or. db /= db) continue
#endif
   endsubroutine libc_strtod

   subroutine libc_strtof(cs, t, fb, used)
   !< On Linux, glibc's `strtof` against B's (value and characters read): an oracle kept.
   character(kind=c_char), target, intent(in) :: cs(SLEN + 1) !< The string, for C.
   character(len=*),               intent(in) :: t     !< The string.
   real(real32),                   intent(in) :: fb    !< B's value.
   integer(int32),                 intent(in) :: used  !< B's characters read.
#if defined(__linux__)
   type(c_ptr)                                :: endp  !< `strtof`'s end.
   real(real32)                               :: fc    !< C's value.

   fc = c_strtof(c_loc(cs), endp)
   call tally(4_int32, transfer(fc, 0_int32) == transfer(fb, 0_int32) .and. offset(endp, c_loc(cs)) - 1_int32 == used, &
              'strtof "'//t//'"')
#else
   if (len(t) < 0 .or. size(cs) < 0 .or. used < 0 .or. fb /= fb) continue
#endif
   endsubroutine libc_strtof

   ! 5. DataTypeClamp, DataTypeApplyOp, DataTypeCompare

   subroutine section_ops()
   !< `ui_data_type_clamp`, `ui_data_type_apply_op`, `ui_data_type_compare` of the four data types: a digest per block
   !< of 1000 cases.
   integer(int32), parameter :: NB = 1000_int32 !< Cases a block.
   integer(int32) :: i, mode, n   !< Counter, which bounds, cases.
   integer(int32) :: a32, b32, l32, h32, o32 !< S32s.
   integer(int64) :: a64, b64, l64, h64, o64 !< S64s.
   real(real32)   :: af, bf, lf, hf, of      !< Floats.
   real(real64)   :: ad, bd, ld, hd, od      !< Doubles.
   logical        :: chb         !< Clamped.
   character(len=1) :: op        !< Operation.

   n = count_of(40000_int32)
   call dg_start()
   do i = 1_int32, n
      mode = modulo(i, 4_int32) ! 0 both bounds, 1 min only, 2 max only, 3 none
      op = merge('+', '-', modulo(i, 2_int32) == 0_int32)
      ! S32
      a32 = int(max(-2147483648_int64, min(2147483647_int64, gen_int64(i))), int32)
      b32 = int(max(-2147483648_int64, min(2147483647_int64, gen_int64(i + 3_int32))), int32)
      l32 = min(a32, b32) / 2_int32 + rnd_int(-9_int32, 9_int32)
      h32 = max(a32, b32) / 2_int32 + rnd_int(-9_int32, 9_int32)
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
      call dg_l(chb)
      call dg_i4(o32)
      call dg_i4(ui_data_type_apply_op(op, a32, b32))
      call dg_i4(ui_data_type_compare(a32, b32))
      ! S64
      a64 = gen_int64(i)
      b64 = gen_int64(i + 3_int32)
      l64 = min(a64, b64) / 2_int64
      h64 = max(a64, b64) / 2_int64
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
      call dg_l(chb)
      call dg_i8(o64)
      call dg_i8(ui_data_type_apply_op(op, a64, b64))
      call dg_i4(ui_data_type_compare(a64, b64))
      ! Float
      af = gen_float(i)
      bf = gen_float(i + 3_int32)
      lf = gen_float(i + 5_int32)
      hf = gen_float(i + 6_int32)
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
      call dg_l(chb)
      call dg_i4(transfer(of, 0_int32))
      call dg_i4(transfer(ui_data_type_apply_op(op, af, bf), 0_int32))
      call dg_i4(ui_data_type_compare(af, bf))
      ! Double
      ad = gen_double(i)
      bd = gen_double(i + 3_int32)
      ld = gen_double(i + 5_int32)
      hd = gen_double(i + 6_int32)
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
      call dg_l(chb)
      call dg_i8(transfer(od, 0_int64))
      call dg_i8(transfer(ui_data_type_apply_op(op, ad, bd), 0_int64))
      call dg_i4(ui_data_type_compare(ad, bd))
      if (modulo(i, NB) == 0_int32 .or. i == n) then
         call dg_emit('ops ' // trim(blk(i, NB)))
         call dg_start()
      endif
   enddo
   endsubroutine section_ops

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
      if (bits32 >= int(z'7F7FFFFF', int32)) cycle ! f < huge(f), by the bits (a positive float's order): the
      f = transfer(bits32, f)                     ! comparison signals invalid on the NaNs among them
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
         j = merge(n, 0_int32, rnd_int(0_int32, 1_int32) == 1_int32) ! (the recording's order: this draw first)
         write(b, '(I0)') rnd_int(-400_int32, 400_int32) - j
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
      hi = merge(1.0_real64, -1.0_real64, rnd_int(0_int32, 1_int32) == 0) ! (the recording's order: this draw first)
      hi = hi * rnd_unit() * m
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

   ! 6. ScaleValueFromRatioT

   subroutine section_scale()
   !< `ui_scale_value_from_ratio` of the four types: a digest per block of 1000 cases.
   integer(int32), parameter :: NB = 1000_int32 !< Cases a block.
   integer(int32) :: i, n         !< Counter, cases.
   real(real64)   :: lo, hi       !< Range.
   real(real32)   :: t, eps, dz   !< Position, epsilon, dead zone.
   real(real32)   :: bf           !< B's float.
   real(real64)   :: bd           !< B's double.
   integer(int32) :: nan_b        !< NaN values.
   integer                 :: k_hold            !< Exception.
   type(ieee_status_type)  :: env               !< The floating-point environment.

   ! the ranges include degenerate ones (a zero logarithm's quotient): B computes them as Dear ImGui does, with the
   ! IEEE exceptions C raises (divide by zero, invalid, overflow), on purpose: their halting off for the section (a
   ! debug build halts on them), the flags quiet before ieee_support_halting (nvfortran's probe halts on a flag
   ! raised), the environment restored after
   call ieee_get_status(env)
   call ieee_set_flag(ieee_all, .false.)
   do k_hold = 1, size(ieee_all)
      if (ieee_support_halting(ieee_all(k_hold))) call ieee_set_halting_mode(ieee_all(k_hold), .false.)
   enddo
   nan_b = 0_int32
   n = count_of(NSCALE)
   call dg_start()
   do i = 1_int32, n
      t = random_t()
      eps = random_eps()
      dz = 0.0_real32
      if (rnd_int(0_int32, 1_int32) == 1_int32) dz = real(rnd_unit() * 0.05_real64, real32)
      call random_range(1_int32, lo, hi)
      call dg_i4(ui_scale_value_from_ratio(t, int(lo, int32), int(hi, int32), eps, dz))
      call random_range(2_int32, lo, hi)
      call dg_i8(ui_scale_value_from_ratio(t, int(lo, int64), int(hi, int64), eps, dz))
      call random_range(3_int32, lo, hi)
      bf = ui_scale_value_from_ratio(t, real(lo, real32), real(hi, real32), eps, dz)
      if (bf /= bf) nan_b = nan_b + 1_int32
      call dg_i4(transfer(bf, 0_int32))
      call random_range(4_int32, lo, hi)
      bd = ui_scale_value_from_ratio(t, lo, hi, eps, dz)
      if (bd /= bd) nan_b = nan_b + 1_int32
      call dg_i8(transfer(bd, 0_int64))
      if (modulo(i, NB) == 0_int32 .or. i == n) then
         call dg_emit_math('scale ' // trim(blk(i, NB)))
         call dg_start()
      endif
   enddo
   write(output_unit, '(A,I0,A)') 'section 6: ', nan_b, ' values NaN'
   call tally(6_int32, nan_b == 0_int32, 'a NaN value')
   call reversed_from_zero()
   call ieee_set_status(env)
   endsubroutine section_scale

   subroutine reversed_from_zero()
   !< A logarithmic range from 0 to a negative end written backwards ((0 .. -m)) gives at t the value the same range
   !< written forwards ((-m .. 0)) gives at 1 - t, to the bit, for the four types (Dear ImGui's gave NaN: pow of a
   !< negative base; szaghi/figure#20); at the middle of (0 .. -16) with epsilon 1, -4.
   real(real32), parameter :: EPS1 = 1.0_real32 !< Epsilon.
   real(real32), parameter :: Z = 0.0_real32    !< No dead zone.
   real(real64)   :: m             !< The range's magnitude.
   real(real32)   :: t             !< Position.
   integer(int32) :: j, k          !< Counters.
   character(len=48) :: what       !< The case.

   call tally(6_int32, ui_scale_value_from_ratio(0.5_real32, 0_int32, -16_int32, EPS1, Z) == -4_int32, &
              'S32 (0 .. -16) at 0.5: not -4')
   call tally(6_int32, ui_scale_value_from_ratio(0.5_real32, 0_int64, -16_int64, EPS1, Z) == -4_int64, &
              'S64 (0 .. -16) at 0.5: not -4')
   call tally(6_int32, ui_scale_value_from_ratio(0.5_real32, 0.0_real32, -16.0_real32, EPS1, Z) == -4.0_real32, &
              'Float (0 .. -16) at 0.5: not -4')
   call tally(6_int32, ui_scale_value_from_ratio(0.5_real32, 0.0_real64, -16.0_real64, EPS1, Z) == -4.0_real64, &
              'Double (0 .. -16) at 0.5: not -4')
   do k = 0_int32, 6_int32
      m = 10.0_real64**k
      do j = 0_int32, 64_int32
         t = real(j, real32) / 64.0_real32
         write(what, '(A,ES9.2,A,F9.6)') '(0 .. -', m, ') at ', t
         call tally(6_int32, ui_scale_value_from_ratio(t, 0_int32, -int(m, int32), EPS1, Z) == &
                    ui_scale_value_from_ratio(1.0_real32 - t, -int(m, int32), 0_int32, EPS1, Z), 'S32 '//trim(what))
         call tally(6_int32, ui_scale_value_from_ratio(t, 0_int64, -int(m, int64), EPS1, Z) == &
                    ui_scale_value_from_ratio(1.0_real32 - t, -int(m, int64), 0_int64, EPS1, Z), 'S64 '//trim(what))
         call tally(6_int32, ui_scale_value_from_ratio(t, 0.0_real32, -real(m, real32), EPS1, Z) == &
                    ui_scale_value_from_ratio(1.0_real32 - t, -real(m, real32), 0.0_real32, EPS1, Z), &
                    'Float '//trim(what))
         call tally(6_int32, ui_scale_value_from_ratio(t, 0.0_real64, -m, EPS1, Z) == &
                    ui_scale_value_from_ratio(1.0_real32 - t, -m, 0.0_real64, EPS1, Z), 'Double '//trim(what))
      enddo
   enddo
   endsubroutine reversed_from_zero

   ! 7. the grab of an inactive slider

   subroutine section_grab()
   !< `ui_slider_behavior`'s grab rectangle on an inactive id: a digest per block of 1000 cases.
   integer(int32), parameter :: NB = 1000_int32 !< Cases a block.
   integer(int32)          :: i, k, flags, n    !< Counter, type, flags, cases.
   real(real32)            :: fbb(4), gb(4)     !< Frame, grab.
   type(ui_slider_input)   :: input             !< Input.
   type(ui_slider_state)   :: state             !< State.
   real(real64)            :: lo, hi            !< Range.
   integer(int32)          :: l32, h32, b32     !< S32.
   integer(int64)          :: l64, h64, b64     !< S64.
   real(real32)            :: lf, hf, bf        !< Float.
   real(real64)            :: ld, hd, bd        !< Double.
   logical                 :: chb               !< Changed.
   character(len=24)       :: fmt               !< Format.
   real(real32), parameter :: GRABS(5) = [12.0_real32, 1.0_real32, 30.0_real32, 0.0_real32, 7.5_real32] !< GrabMinSize.
   real(real32), parameter :: DEADS(3) = [4.0_real32, 0.0_real32, 9.5_real32] !< LogSliderDeadzone.
   integer                 :: k_hold            !< Exception.
   type(ieee_status_type)  :: env               !< The floating-point environment.
   integer(int32)          :: nan_g             !< Grab coordinates not finite (NaN, ±Inf).

   ! the ranges include degenerate ones: B computes them as Dear ImGui does, with the IEEE exceptions C raises (divide
   ! by zero, invalid, overflow), on purpose, except where Dear ImGui's ratio is not finite (a side collapsed to the
   ! epsilon, a single-precision quotient that overflows: degenerate_ratios); their halting off for the section (a debug
   ! build halts on them), the flags quiet before ieee_support_halting (nvfortran's probe halts on a flag raised), the
   ! environment restored after
   call ieee_get_status(env)
   call ieee_set_flag(ieee_all, .false.)
   do k_hold = 1, size(ieee_all)
      if (ieee_support_halting(ieee_all(k_hold))) call ieee_set_halting_mode(ieee_all(k_hold), .false.)
   enddo
   n = count_of(NGRAB)
   nan_g = 0_int32
   call dg_start()
   do i = 1_int32, n
      input%grab_min_size = GRABS(rnd_int(1_int32, 5_int32))
      input%log_slider_deadzone = DEADS(rnd_int(1_int32, 3_int32))
      fbb(1) = real(rnd_int(0_int32, 4000_int32), real32) / 8.0_real32
      fbb(2) = real(rnd_int(0_int32, 4000_int32), real32) / 8.0_real32
      fbb(3) = fbb(1) + real(rnd_int(0_int32, 4800_int32), real32) / 8.0_real32
      fbb(4) = fbb(2) + real(rnd_int(0_int32, 2400_int32), real32) / 8.0_real32
      if (rnd_int(0_int32, 9_int32) == 0_int32) fbb(3) = fbb(1) + real(rnd_int(0_int32, 6_int32), real32) ! very short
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
         b32 = int(lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64), int32)
         call ui_slider_behavior(fbb, b32, l32, h32, trim(fmt), flags, input, state, gb, chb)
      case (2)
         fmt = '%lld'
         l64 = int(lo, int64)
         h64 = int(hi, int64)
         b64 = int(lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64), int64)
         call ui_slider_behavior(fbb, b64, l64, h64, trim(fmt), flags, input, state, gb, chb)
      case (3)
         lf = real(lo, real32)
         hf = real(hi, real32)
         bf = real(lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64), real32)
         call ui_slider_behavior(fbb, bf, lf, hf, trim(fmt), flags, input, state, gb, chb)
      case default
         ld = lo
         hd = hi
         bd = lo + (hi - lo) * (rnd_unit() * 1.2_real64 - 0.1_real64)
         call ui_slider_behavior(fbb, bd, ld, hd, trim(fmt), flags, input, state, gb, chb)
      endselect
      call dg_l(chb)
      nan_g = nan_g + count(.not. ieee_is_finite(gb))
      call dg_i4(transfer(gb(1), 0_int32))
      call dg_i4(transfer(gb(2), 0_int32))
      call dg_i4(transfer(gb(3), 0_int32))
      call dg_i4(transfer(gb(4), 0_int32))
      if (modulo(i, NB) == 0_int32 .or. i == n) then
         call dg_emit_math('grab ' // trim(blk(i, NB)))
         call dg_start()
      endif
   enddo
   write(output_unit, '(A,I0,A)') 'section 7: ', nan_g, ' grab coordinates not finite'
   call tally(7_int32, nan_g == 0_int32, 'a grab coordinate not finite')
   call degenerate_ratios()
   call ieee_set_status(env)
   endsubroutine section_grab

   subroutine degenerate_ratios()
   !< `ui_scale_ratio_from_value` where Dear ImGui's `ScaleRatioFromValueT` gives NaN (szaghi/figure#20, NVIDIA's
   !< report): a side of the range collapsed to the epsilon (a zero logarithmic denominator: the dead zone's edge), and
   !< a single-precision epsilon so small that `|v| / eps` overflows (the logarithms in double: the double's position).
   real(real32) :: r32      !< Position of a Float.
   real(real32) :: r64      !< Position of a Double.
   real(real32) :: tiny_eps !< An epsilon of `%.40f` (powf(0.1, 40), subnormal).

   ! (-0.25 .. 0.75), -0.125, epsilon 1 (%.0f), half dead zone 0.25: the negative side is (-1 .. -1); zc = 0.25, zl = 0
   r32 = ui_scale_ratio_from_value(-0.125_real32, -0.25_real32, 0.75_real32, 1.0_real32, 0.25_real32)
   r64 = ui_scale_ratio_from_value(-0.125_real64, -0.25_real64, 0.75_real64, 1.0_real32, 0.25_real32)
   call tally(7_int32, r32 == 0.0_real32, 'Float (-0.25 .. 0.75) at -0.125, epsilon 1: not the dead zone''s edge')
   call tally(7_int32, r64 == 0.0_real32, 'Double (-0.25 .. 0.75) at -0.125, epsilon 1: not the dead zone''s edge')
   ! (-1 .. 1), 0.5, epsilon of %.40f: 0.5 / eps and 1 / eps overflow single precision
   tiny_eps = 0.1_real32**40
   r32 = ui_scale_ratio_from_value(0.5_real32, -1.0_real32, 1.0_real32, tiny_eps, 0.0_real32)
   r64 = ui_scale_ratio_from_value(0.5_real64, -1.0_real64, 1.0_real64, tiny_eps, 0.0_real32)
   call tally(7_int32, r32 == r32 .and. r32 >= 0.0_real32 .and. r32 <= 1.0_real32, &
              'Float (-1 .. 1) at 0.5, epsilon 1e-40: not a position')
   call tally(7_int32, abs(r32 - r64) <= 1.0e-6_real32, 'Float (-1 .. 1) at 0.5, epsilon 1e-40: not the double''s')
   endsubroutine degenerate_ratios

   ! 8. real widgets

   subroutine section_widgets()
   !< NWIDGET sliders and drags pressed, moved and released with the mouse: B's value every frame (a digest per case)
   !< and the widget's geometry checked.
   integer(int32)          :: c, k, f, nmove, flags, x, y, xprev, yprev, xclick, yclick, wid, lastx !< Case parameters.
   integer(int32)          :: r9                !< A draw.
   logical                 :: slider, unbounded, down, shift, alt !< Case kinds, input state.
   real(real64)            :: lo, hi            !< Range.
   real(real32)            :: speed, fbb(4), d2, maxd2, dx, dy !< Drag speed, frame, threshold distance.
   integer(int32)          :: l32, h32, b32     !< S32.
   integer(int64)          :: l64, h64, b64     !< S64.
   real(real32)            :: lf, hf, bf        !< Float.
   real(real64)            :: ld, hd, bd        !< Double.
   character(len=24)       :: fmt               !< Format.
   type(ui_slider_input)   :: sin               !< Slider input.
   type(ui_slider_state)   :: sst               !< Slider state.
   type(ui_drag_input)     :: din               !< Drag input.
   type(ui_drag_state)     :: dst               !< Drag state.
   real(real32)            :: gb(4)             !< Grab.
   logical                 :: chb, active, pressed !< Changed, the widget held, the press frame.
   character(len=16)       :: what              !< Case.
   integer(int32)          :: nan_frames        !< Frames where the value is NaN.
   real(real32), parameter :: SPEEDS(6) = [0.0_real32, 1.0_real32, 0.1_real32, 0.01_real32, 7.25_real32, 0.001_real32] !< Speeds.
   real(real32), parameter :: GRABS(3) = [12.0_real32, 1.0_real32, 30.0_real32] !< GrabMinSize.
   real(real32), parameter :: DEADS(3) = [4.0_real32, 0.0_real32, 9.5_real32] !< LogSliderDeadzone.
   integer                 :: k_hold            !< Exception.
   type(ieee_status_type)  :: env               !< The floating-point environment.

   ! the ranges include degenerate ones (a NaN value on some frames, a zero logarithm's quotient): B computes them as
   ! Dear ImGui does, with the IEEE exceptions C raises (divide by zero, invalid, overflow), on purpose: their halting
   ! off for the section (a debug build halts on them), the flags quiet before ieee_support_halting (nvfortran's probe
   ! halts on a flag raised), the environment restored after
   call ieee_get_status(env)
   call ieee_set_flag(ieee_all, .false.)
   do k_hold = 1, size(ieee_all)
      if (ieee_support_halting(ieee_all(k_hold))) call ieee_set_halting_mode(ieee_all(k_hold), .false.)
   enddo
   lastx = -1000_int32
   nan_frames = 0_int32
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
      ! the draws sequenced explicitly (an operand of .and. may or may not be evaluated: the compiler's choice), in the
      ! order the recording was made with (gfortran -O2: a draw only when the operands before it are true)
      unbounded = .false.
      if (.not. slider) unbounded = rnd_int(0_int32, 3_int32) == 0_int32
      if (.not. slider .and. .not. unbounded) then
         if (rnd_int(0_int32, 9_int32) == 0_int32) flags = ior(flags, UI_SLIDER_FLAGS_WRAP_AROUND)
      endif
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
         b32 = int(lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64), int32)
         if (unbounded) then
            l32 = -huge(l32) - 1_int32
            h32 = huge(h32)
         endif
      case (2)
         l64 = int(lo, int64)
         h64 = int(hi, int64)
         b64 = int(lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64), int64)
         if (unbounded) then
            l64 = -huge(l64) - 1_int64
            h64 = huge(h64)
         endif
      case (3)
         lf = real(lo, real32)
         hf = real(hi, real32)
         bf = real(lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64), real32)
         if (unbounded) then
            lf = -huge(lf)
            hf = huge(hf)
         endif
      case default
         ld = lo
         hd = hi
         bd = lo + (hi - lo) * (rnd_unit() * 1.4_real64 - 0.2_real64)
         if (unbounded) then
            ld = -huge(ld)
            hd = huge(hd)
         endif
      endselect
      fbb = widget_frame(wid)
      nmove = rnd_int(4_int32, 30_int32)
      down = .false.
      shift = .false.
      alt = .false.
      active = .false.
      write(what, '(A,I0)') 'widget ', c
      x = -100_int32
      y = -100_int32
      xprev = x
      yprev = y
      maxd2 = 0.0_real32
      xclick = 0_int32
      yclick = 0_int32
      call dg_start()
      do f = 0_int32, nmove + 4_int32
         ! the input of this frame
         pressed = .false.
         if (f == 1_int32) then ! rest over the widget: a point at least 7 pixels from the last click
            x = rnd_int(int(fbb(1)) + 2_int32, int(fbb(3)) - 3_int32)
            if (abs(x - lastx) < 7_int32) x = merge(x + 7_int32, x - 7_int32, x < lastx)
            x = max(int(fbb(1)) + 2_int32, min(int(fbb(3)) - 3_int32, x))
            if (abs(x - lastx) < 7_int32) x = merge(int(fbb(1)) + 2_int32, int(fbb(3)) - 3_int32, lastx > int(fbb(1)) + 9_int32)
            y = int((fbb(2) + fbb(4)) * 0.5_real32)
         elseif (f == 2_int32) then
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
               r9 = rnd_int(0_int32, 3_int32) ! (merge's draw first: the recording's order)
               x = x + rnd_int(-6_int32, 6_int32) * merge(1_int32, 7_int32, r9 > 0_int32)
            endif
            y = y + rnd_int(-2_int32, 2_int32)
            if (.not. slider) then
               if (rnd_int(0_int32, 7_int32) == 0_int32) then
                  shift = .not. shift
               elseif (rnd_int(0_int32, 9_int32) == 0_int32) then
                  alt = .not. alt
               endif
            endif
         elseif (f == nmove + 3_int32) then
            down = .false.
            shift = .false.
            alt = .false.
         endif
         if (pressed) active = .true. ! (the press activates the widget: the side-by-side test checked it)
         if (.not. down) active = .false.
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
         select case (k)
         case (1)
            call dg_i4(b32)
         case (2)
            call dg_i8(b64)
         case (3)
            if (bf /= bf) nan_frames = nan_frames + 1_int32
            call dg_i4(merge(2143289344_int32, transfer(bf, 0_int32), bf /= bf)) ! a NaN as one value (0x7FC00000)
         case default
            if (bd /= bd) nan_frames = nan_frames + 1_int32
            call dg_i8(merge(9221120237041090560_int64, transfer(bd, 0_int64), bd /= bd)) ! (0x7FF8000000000000)
         endselect
      enddo
      call expect(trim(what) // ': frame', fbb)
      call dg_emit(trim(what))
   enddo
   write(output_unit, '(A,I0,A)') 'section 8: ', nan_frames, ' frames where the value is NaN (a degenerate range)'
   call ieee_set_status(env)
   endsubroutine section_widgets

   function widget_frame(wid) result(fbb)
   !< The frame of a slider or drag `wid` pixels wide, alone in a window filling the display (no decoration): a framed
   !< item laid out by the headless application.
   integer(int32), intent(in) :: wid    !< Width [pixels].
   real(real32)               :: fbb(4) !< Frame: x0, y0, x1, y1.
   real(real64)               :: r(4)   !< The item's rect.

   if (.not. app%next_frame()) error stop 'figure_test_ui_scalar: next_frame returned false headless'
   r = 0.0_real64
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('widgets', flags=ImGuiWindowFlags_NoDecoration)) then
      call ig_dummy(real(wid, real64), ig_frame_height())
      call ig_item_rect(r(1), r(2), r(3), r(4))
   endif
   call ig_end()
   fbb = real(r, real32)
   endfunction widget_frame
endprogram figure_test_ui_scalar
