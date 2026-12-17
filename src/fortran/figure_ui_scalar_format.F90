!< figure_ui_scalar_format, a scalar widget's value to text and back: Dear ImGui's format helpers, bit for bit.
module figure_ui_scalar_format
!< figure_ui_scalar_format, a scalar widget's value to text and back: Dear ImGui's format helpers, bit for bit.
!<
!< szaghi/figure#15 P19, Implementation B of the core: what Dear ImGui 1.93 (imgui_widgets.cpp) does with the printf
!< format of a drag, a slider or an input of a number, for the data types FIGURE uses (`S32`, `S64`, `Float`, `Double`:
!< `int32`, `int64`, `real32`, `real64` here, the data type given by the kind of the value):
!<
!< - `ui_parse_format_find_start`, `ui_parse_format_find_end`, `ui_parse_format_trim_decorations`,
!<   `ui_parse_format_sanitize_for_printing`, `ui_parse_format_sanitize_for_scanning`, `ui_parse_format_precision`:
!<   `ImParseFormat*`, positions instead of pointers (1-based; "past the end" is `len + 1`), the sanitized formats
!<   written into a caller's buffer;
!< - `ui_data_type_format_string`: `DataTypeFormatString`, that is `ImFormatString` (glibc's `vsnprintf`) of the value
!<   with the widget's format into a buffer of `len(buf) + 1` bytes: what does not fit is dropped, `n` the characters
!<   written. The text around the conversion is copied (`%%` as `%`); the conversion of a real is foresight's
!<   formatter in its allocation-free form, `figure_plot_format`'s `fmt_real` (K4: glibc's digits from the exact
!<   binary value, half to even, the same on every compiler; `%a` included), the conversion of an integer is
!<   written here (`d i u x X o` with glibc's flags, width, precision, length modifiers: `%d` of an `S64` prints its
!<   low 32 bits, as C reads an `int` argument);
!< - `ui_round_scalar_with_format`: `RoundScalarWithFormatT`, the value printed with the conversion alone (sanitized,
!<   64 bytes) and read back by `atof` (`ui_strtod`), a float through a double as C's cast;
!< - `ui_data_type_apply_from_text`: `DataTypeApplyFromText`, the user's text read with `sscanf` (`%f`, `%lf`, or the
!<   integer format sanitized for scanning, `%d`/`%lld` when it leaves nothing; ISO C's rule, glibc's since 2.43:
!<   figure_ui_scalar_text), true when the value's bits changed; the empty text sets the optional `when_empty`
!<   (`ParseEmptyRefVal`).
!<
!< - the data type as Dear ImGui's `void*` (P20: the numeric fields and the sliders' and drags' text input, written
!<   once for the four data types): a value's bits in an `int64` (`ui_data_type_bits`, back by `ui_data_type_from_bits`;
!<   an `S32`'s and a `Float`'s in the low 32 bits) and the data type's code, with `ui_data_type_format_bits`,
!<   `ui_data_type_apply_from_text_bits` (the two above), `ui_data_type_apply_op_bits` (`DataTypeApplyOp`: `+` and `-`,
!<   the integers saturated as `ImAddClampOverflow`, `ImSubClampOverflow`), `ui_data_type_compare_bits`
!<   (`DataTypeCompare`: -1, 0, +1; a NaN compares equal to anything), `ui_data_type_clamp_bits` (`DataTypeClamp`),
!<   `ui_data_type_print_format` (`GDataTypeInfo`'s `PrintFmt`).
!<
!< Formats are Fortran strings read up to their end or their first NUL. No allocation: fixed buffers throughout (a
!< format's conversion is at most 64 characters, as Dear ImGui's 32-byte sanitizing buffers allow less).
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_plot_format, only : plot_format, fmt_real, fmt_text, fmt_repeat
use figure_ui_scalar_text, only : ui_scan_integer, ui_scan_real32, ui_scan_real64, ui_strtod

implicit none
private
public :: UI_DATA_TYPE_S32, UI_DATA_TYPE_S64, UI_DATA_TYPE_FLOAT, UI_DATA_TYPE_DOUBLE
public :: UI_PRINT_FORMAT_S32, UI_PRINT_FORMAT_S64, UI_PRINT_FORMAT_FLOAT, UI_PRINT_FORMAT_DOUBLE
public :: ui_parse_format_find_start, ui_parse_format_find_end, ui_parse_format_trim_decorations
public :: ui_parse_format_sanitize_for_printing, ui_parse_format_sanitize_for_scanning, ui_parse_format_precision
public :: ui_data_type_format_string, ui_round_scalar_with_format, ui_data_type_apply_from_text
public :: ui_data_type_bits, ui_data_type_from_bits, ui_data_type_format_bits, ui_data_type_apply_from_text_bits
public :: ui_data_type_apply_op_bits, ui_data_type_compare_bits, ui_data_type_clamp_bits, ui_data_type_print_format

integer(int32),   parameter :: UI_DATA_TYPE_S32 = 4_int32    !< `ImGuiDataType_S32`.
integer(int32),   parameter :: UI_DATA_TYPE_S64 = 6_int32    !< `ImGuiDataType_S64`.
integer(int32),   parameter :: UI_DATA_TYPE_FLOAT = 8_int32  !< `ImGuiDataType_Float`.
integer(int32),   parameter :: UI_DATA_TYPE_DOUBLE = 9_int32 !< `ImGuiDataType_Double`.
character(len=*), parameter :: UI_PRINT_FORMAT_S32 = '%d'      !< The default format of an `S32` (`GDataTypeInfo`).
character(len=*), parameter :: UI_PRINT_FORMAT_S64 = '%lld'    !< ... of an `S64`.
character(len=*), parameter :: UI_PRINT_FORMAT_FLOAT = '%.3f'  !< ... of a `Float`.
character(len=*), parameter :: UI_PRINT_FORMAT_DOUBLE = '%f'   !< ... of a `Double`.
integer(int32),   parameter :: CONV_LEN = 64_int32           !< A sanitized conversion's room.
integer(int64),   parameter :: LO32 = 4294967295_int64       !< The low 32 bits.
integer(int32),   parameter :: VALUE_LEN = 63_int32          !< `RoundScalarWithFormatT`'s `v_str[64]`, its NUL apart.
! the argument a format reads
integer(int32),   parameter :: ARG_I32 = 1_int32 !< An `S32`: C passes its 32 bits (`ImU32`).
integer(int32),   parameter :: ARG_I64 = 2_int32 !< An `S64`.
integer(int32),   parameter :: ARG_REAL = 3_int32 !< A float or a double: C passes a double.

interface ui_data_type_format_string
   !< `DataTypeFormatString`: the value printed with `format` into `buf` (`len(buf) + 1` bytes in C).
   module procedure format_string_i32, format_string_i64, format_string_r32, format_string_r64
endinterface ui_data_type_format_string

interface ui_round_scalar_with_format
   !< `RoundScalarWithFormatT`: the value as its format prints it, read back.
   module procedure round_r32, round_r64
endinterface ui_round_scalar_with_format

interface ui_data_type_apply_from_text
   !< `DataTypeApplyFromText`: the text read into the value; `changed` when its bits changed.
   module procedure apply_text_i32, apply_text_i64, apply_text_r32, apply_text_r64
endinterface ui_data_type_apply_from_text

contains
   ! ImParseFormat*

   pure function text_end(text) result(n)
   !< Characters of `text` before its first NUL (all if none).
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: n    !< Length.
   integer(int32)               :: i    !< Position.

   n = len(text, kind=int32)
   do i = 1_int32, n
      if (iachar(text(i:i)) == 0) then
         n = i - 1_int32
         return
      endif
   enddo
   endfunction text_end

   pure function ui_parse_format_find_start(fmt) result(i)
   !< `ImParseFormatFindStart`: the position of the conversion's `%` (`%%` skipped), or past the end.
   character(len=*), intent(in) :: fmt !< Format.
   integer(int32)               :: i   !< Position (`text length + 1` if none).
   integer(int32)               :: m   !< Format length.

   m = text_end(fmt)
   i = 1_int32
   do while (i <= m)
      if (fmt(i:i) == '%') then
         if (i == m) return
         if (fmt(i + 1_int32:i + 1_int32) /= '%') return
         i = i + 1_int32
      endif
      i = i + 1_int32
   enddo
   endfunction ui_parse_format_find_start

   pure function ui_parse_format_find_end(fmt, start) result(i)
   !< `ImParseFormatFindEnd(fmt + start - 1)`: past the conversion's type letter (the length modifiers `I L h j l t w z`
   !< are not types), or `start` if `fmt(start:start)` is not `%`, or past the end.
   character(len=*), intent(in) :: fmt   !< Format.
   integer(int32),   intent(in) :: start !< Position of the `%`.
   integer(int32)               :: i     !< Position past the conversion.
   integer(int32)               :: m, k  !< Format length, character code.

   m = text_end(fmt)
   i = start
   if (i > m) return
   if (fmt(i:i) /= '%') return
   do while (i <= m)
      k = iachar(fmt(i:i))
      if (k >= 65 .and. k <= 90) then
         if (k /= 73 .and. k /= 76) then ! not 'I', 'L'
            i = i + 1_int32
            return
         endif
      elseif (k >= 97 .and. k <= 122) then
         if (k /= 104 .and. k /= 106 .and. k /= 108 .and. k /= 116 .and. k /= 119 .and. k /= 122) then ! h j l t w z
            i = i + 1_int32
            return
         endif
      endif
      i = i + 1_int32
   enddo
   endfunction ui_parse_format_find_end

   pure subroutine ui_parse_format_trim_decorations(fmt, buf_size, first, last)
   !< `ImParseFormatTrimDecorations(fmt, buf, buf_size)`: the format without the text around its conversion is
   !< `fmt(first:last)` (empty, `last < first`, without a conversion): the rest of `fmt` from the `%` when nothing
   !< follows the conversion, else the conversion cut to `buf_size - 1` characters as `ImStrncpy` copies it.
   character(len=*), intent(in)  :: fmt      !< Format.
   integer(int32),   intent(in)  :: buf_size !< Bytes of Dear ImGui's buffer.
   integer(int32),   intent(out) :: first    !< First character.
   integer(int32),   intent(out) :: last     !< Last character.
   integer(int32)                :: m, e     !< Format length, past the conversion.

   m = text_end(fmt)
   first = ui_parse_format_find_start(fmt)
   last = first - 1_int32
   if (first > m) return
   e = ui_parse_format_find_end(fmt, first)
   if (e > m) then
      last = m
   else
      last = first - 1_int32 + max(0_int32, min(e - first, buf_size - 1_int32))
   endif
   endsubroutine ui_parse_format_trim_decorations

   pure subroutine ui_parse_format_sanitize_for_printing(fmt_in, buf, n)
   !< `ImParseFormatSanitizeForPrinting`: `fmt_in` up to its conversion's end (`ui_parse_format_find_end` at 1),
   !< without the characters `'`, `$`, `_`, into `buf(1:n)`.
   character(len=*), intent(in)    :: fmt_in !< Format (from the `%`).
   character(len=*), intent(inout) :: buf    !< Sanitized format.
   integer(int32),   intent(out)   :: n      !< Its length.
   integer(int32)                  :: i, e   !< Position, past the conversion.

   n = 0_int32
   e = ui_parse_format_find_end(fmt_in, 1_int32)
   do i = 1_int32, e - 1_int32
      if (fmt_in(i:i) == "'" .or. fmt_in(i:i) == '$' .or. fmt_in(i:i) == '_') cycle
      if (n >= len(buf, kind=int32)) exit
      n = n + 1_int32
      buf(n:n) = fmt_in(i:i)
   enddo
   endsubroutine ui_parse_format_sanitize_for_printing

   pure subroutine ui_parse_format_sanitize_for_scanning(fmt_in, buf, n)
   !< `ImParseFormatSanitizeForScanning`: as for printing, and the width, precision and the flags `+`, `#` dropped
   !< before the type's first letter ("%+3.7f" is "%f", "%07I64d" is "%I64d"); the flags `-` and ` ` are kept.
   character(len=*), intent(in)    :: fmt_in   !< Format (from the `%`).
   character(len=*), intent(inout) :: buf      !< Sanitized format.
   integer(int32),   intent(out)   :: n        !< Its length.
   integer(int32)                  :: i, e, k  !< Position, past the conversion, character code.
   logical                         :: has_type !< A letter seen.
   character(len=1)                :: c        !< Character.

   n = 0_int32
   e = ui_parse_format_find_end(fmt_in, 1_int32)
   has_type = .false.
   do i = 1_int32, e - 1_int32
      c = fmt_in(i:i)
      k = iachar(c)
      if (.not. has_type .and. ((k >= 48 .and. k <= 57) .or. c == '.' .or. c == '+' .or. c == '#')) cycle
      has_type = has_type .or. (k >= 97 .and. k <= 122) .or. (k >= 65 .and. k <= 90)
      if (c == "'" .or. c == '$' .or. c == '_') cycle
      if (n >= len(buf, kind=int32)) exit
      n = n + 1_int32
      buf(n:n) = c
   enddo
   endsubroutine ui_parse_format_sanitize_for_scanning

   pure function ui_parse_format_precision(fmt, default_precision) result(precision)
   !< `ImParseFormatPrecision`: the precision of the conversion (`%.3f` is 3; `%e`, `%E` and a `%g`, `%G` without one
   !< are -1), `default_precision` if none (or out of 0..99). As Dear ImGui: only digits may come between the `%` and
   !< the point (`%+.2f` gives the default), and the precision's digits accumulate in a C `int`.
   character(len=*), intent(in) :: fmt               !< Format.
   integer(int32),   intent(in) :: default_precision !< Default.
   integer(int32)               :: precision         !< Precision.
   integer(int32)               :: m, i              !< Format length, position.
   integer(int64)               :: v                 !< The digits' value (wrapped to 32 bits as C's int).
   logical                      :: set               !< A precision read (`INT_MAX` otherwise).
   logical                      :: neg               !< A minus sign before the precision's digits.
   character(len=1)             :: c                 !< Character after the precision.

   m = text_end(fmt)
   i = ui_parse_format_find_start(fmt)
   precision = default_precision
   if (i > m) return
   i = i + 1_int32
   do while (i <= m)
      if (.not. is_digit(fmt(i:i))) exit
      i = i + 1_int32
   enddo
   set = .false.
   v = 0_int64
   if (i <= m) then
      if (fmt(i:i) == '.') then ! ImAtoi: a '-', a '+', digits (none: 0)
         i = i + 1_int32
         neg = .false.
         if (i <= m) then
            if (fmt(i:i) == '-') then
               neg = .true.
               i = i + 1_int32
            endif
         endif
         if (i <= m) then
            if (fmt(i:i) == '+') i = i + 1_int32
         endif
         do while (i <= m)
            if (.not. is_digit(fmt(i:i))) exit
            v = iand(v * 10_int64 + (iachar(fmt(i:i)) - 48), 4294967295_int64)
            i = i + 1_int32
         enddo
         if (neg) v = iand(-v, 4294967295_int64)
         if (v >= 2147483648_int64) v = v - 4294967296_int64
         set = .true.
         if (v < 0_int64 .or. v > 99_int64) then
            precision = default_precision
         else
            precision = int(v, int32)
         endif
      endif
   endif
   c = ' '
   if (i <= m) c = fmt(i:i)
   if (c == 'e' .or. c == 'E') then
      precision = -1_int32
   elseif ((c == 'g' .or. c == 'G') .and. .not. set) then
      precision = -1_int32
   elseif (.not. set) then
      precision = default_precision
   endif
   endfunction ui_parse_format_precision

   pure function is_digit(c) result(yes)
   !< A decimal digit.
   character(len=1), intent(in) :: c   !< Character.
   logical                      :: yes !< `0` to `9`.

   yes = iachar(c) >= 48 .and. iachar(c) <= 57
   endfunction is_digit

   ! DataTypeFormatString

   pure subroutine format_string_i32(buf, n, v, format)
   !< `DataTypeFormatString` of an `S32`.
   character(len=*), intent(inout) :: buf    !< Buffer (C's `buf_size` is `len(buf) + 1`).
   integer(int32),   intent(out)   :: n      !< Characters written.
   integer(int32),   intent(in)    :: v      !< Value.
   character(len=*), intent(in)    :: format !< printf format.

   call format_value(buf, n, format, ARG_I32, int(v, int64), 0.0_real64)
   endsubroutine format_string_i32

   pure subroutine format_string_i64(buf, n, v, format)
   !< `DataTypeFormatString` of an `S64`.
   character(len=*), intent(inout) :: buf    !< Buffer (C's `buf_size` is `len(buf) + 1`).
   integer(int32),   intent(out)   :: n      !< Characters written.
   integer(int64),   intent(in)    :: v      !< Value.
   character(len=*), intent(in)    :: format !< printf format.

   call format_value(buf, n, format, ARG_I64, v, 0.0_real64)
   endsubroutine format_string_i64

   pure subroutine format_string_r32(buf, n, v, format)
   !< `DataTypeFormatString` of a `Float` (promoted to a double, as C passes it).
   character(len=*), intent(inout) :: buf    !< Buffer (C's `buf_size` is `len(buf) + 1`).
   integer(int32),   intent(out)   :: n      !< Characters written.
   real(real32),     intent(in)    :: v      !< Value.
   character(len=*), intent(in)    :: format !< printf format.

   call format_value(buf, n, format, ARG_REAL, 0_int64, widen_r32(v))
   endsubroutine format_string_r32

   pure function widen_r32(v) result(d)
   !< C's `(double)v`: a NaN quiet with its sign and payload (x86's `cvtss2sd`), by its bits: the conversion signals
   !< invalid on a signaling NaN (a float of any bits).
   real(real32), intent(in) :: v    !< Value.
   real(real64)             :: d    !< Double.
   integer(int64)           :: bits !< A NaN's double bits.
   integer(int32)           :: b    !< Its bits.

   b = transfer(v, b)
   if (iand(b, int(z'7FFFFFFF', int32)) > int(z'7F800000', int32)) then
      bits = ior(ishft(int(iand(b, int(z'007FFFFF', int32)), int64), 29), int(z'7FF8000000000000', int64))
      if (b < 0_int32) bits = ibset(bits, 63)
      d = transfer(bits, d)
   else
      d = real(v, real64)
   endif
   endfunction widen_r32

   pure subroutine format_string_r64(buf, n, v, format)
   !< `DataTypeFormatString` of a `Double`.
   character(len=*), intent(inout) :: buf    !< Buffer (C's `buf_size` is `len(buf) + 1`).
   integer(int32),   intent(out)   :: n      !< Characters written.
   real(real64),     intent(in)    :: v      !< Value.
   character(len=*), intent(in)    :: format !< printf format.

   call format_value(buf, n, format, ARG_REAL, 0_int64, v)
   endsubroutine format_string_r64

   pure subroutine format_value(buf, n, format, arg, iv, rv)
   !< glibc's `snprintf(buf, len(buf) + 1, format, value)` of one value: the text, `%%`, the first conversion (a
   !< second one, which would read a missing argument, writes nothing).
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(int32),   intent(out)   :: n      !< Characters written.
   character(len=*), intent(in)    :: format !< Format.
   integer(int32),   intent(in)    :: arg    !< The argument's kind (ARG_*).
   integer(int64),   intent(in)    :: iv     !< An integer's value.
   real(real64),     intent(in)    :: rv     !< A real's value.
   type(plot_format)               :: f      !< The conversion (flags, width, precision, type).
   integer(int32)                  :: m, i   !< Format length, position.
   integer(int32)                  :: size   !< Bytes the length modifiers ask (0: none, `int`).
   logical                         :: done   !< The value converted.
   character(len=1)                :: c      !< The conversion's type.

   n = 0_int32
   m = text_end(format)
   done = .false.
   i = 1_int32
   do while (i <= m)
      if (format(i:i) /= '%') then
         call fmt_text(buf, n, format(i:i))
         i = i + 1_int32
         cycle
      endif
      if (i == m) then ! a '%' at the end
         call fmt_text(buf, n, '%')
         exit
      endif
      if (format(i + 1_int32:i + 1_int32) == '%') then
         call fmt_text(buf, n, '%')
         i = i + 2_int32
         cycle
      endif
      call parse_conversion(format, m, i, f, size, c)
      if (.not. done) then
         select case (c)
         case ('d', 'i', 'u', 'x', 'X', 'o')
            call integer_text(buf, n, f, c, integer_argument(arg, iv, size, c))
         case ('f', 'F', 'e', 'E', 'g', 'G', 'a', 'A')
            f%ctype = c
            if (arg == ARG_REAL) then
               call fmt_real(buf, n, f, rv)
            else ! (a real conversion of an integer: undefined in C; the integer's value)
               call fmt_real(buf, n, f, real(iv, real64))
            endif
         case default ! (a conversion of no number: undefined here)
         endselect
         done = .true.
      endif
   enddo
   endsubroutine format_value

   pure subroutine parse_conversion(format, m, i, f, size, c)
   !< The conversion at `format(i:)` (`i` at its `%`, moved past it): flags, width, precision, length modifiers, type.
   character(len=*),  intent(in)    :: format !< Format.
   integer(int32),    intent(in)    :: m      !< Its length.
   integer(int32),    intent(inout) :: i      !< Position.
   type(plot_format), intent(out)   :: f      !< Flags, width, precision.
   integer(int32),    intent(out)   :: size   !< Bytes of the length modifiers (0: none).
   character(len=1),  intent(out)   :: c      !< Type (blank if the format ends).

   size = 0_int32
   c = ' '
   i = i + 1_int32
   do while (i <= m)
      select case (format(i:i))
      case ('-')
         f%minus = .true.
      case ('+')
         f%plus = .true.
      case (' ')
         f%space = .true.
      case ('0')
         f%zero = .true.
      case ('#')
         f%alt = .true.
      case ("'", 'I') ! (grouping, locale digits: none in the C locale)
      case default
         exit
      endselect
      i = i + 1_int32
   enddo
   f%width = 0_int32
   do while (i <= m)
      if (.not. is_digit(format(i:i))) exit
      f%width = min(10_int32 * f%width + (iachar(format(i:i)) - 48), 100000000_int32)
      i = i + 1_int32
   enddo
   f%prec = -1_int32
   if (i <= m) then
      if (format(i:i) == '.') then
         f%prec = 0_int32
         i = i + 1_int32
         do while (i <= m)
            if (.not. is_digit(format(i:i))) exit
            f%prec = min(10_int32 * f%prec + (iachar(format(i:i)) - 48), 100000000_int32)
            i = i + 1_int32
         enddo
      endif
   endif
   do while (i <= m)
      select case (format(i:i))
      case ('h')
         if (size == 2_int32) then
            size = 1_int32
         else
            size = 2_int32
         endif
      case ('l', 'j', 'z', 't', 'q', 'L')
         size = 8_int32
      case default
         exit
      endselect
      i = i + 1_int32
   enddo
   if (i <= m) then
      c = format(i:i)
      i = i + 1_int32
   endif
   endsubroutine parse_conversion

   pure function integer_argument(arg, iv, size, c) result(u)
   !< The bits a C integer conversion reads from the argument: an `S32` is passed as its 32 bits (zero extended), an
   !< `S64` as 64; `int` (no modifier) reads the low 32 bits, `h` 16, `hh` 8, sign extended for `d`, `i`.
   integer(int32),   intent(in) :: arg  !< The argument's kind.
   integer(int64),   intent(in) :: iv   !< Value.
   integer(int32),   intent(in) :: size !< Bytes of the length modifiers (0: `int`).
   character(len=1), intent(in) :: c    !< Conversion.
   integer(int64)               :: u    !< The value as the conversion reads it (two's complement bits).
   integer(int32)               :: bits !< Bits read.

   u = iv
   if (arg == ARG_I32) u = iand(iv, 4294967295_int64)
   bits = 32_int32
   if (size == 8_int32) bits = 64_int32
   if (size == 2_int32) bits = 16_int32
   if (size == 1_int32) bits = 8_int32
   if (bits < 64_int32) then
      u = iand(u, ishft(1_int64, bits) - 1_int64)
      if ((c == 'd' .or. c == 'i') .and. btest(u, bits - 1)) u = u - ishft(1_int64, bits)
   endif
   endfunction integer_argument

   pure subroutine integer_text(buf, n, f, c, u)
   !< glibc's conversion of an integer: the digits (precision: at least that many, none for a zero at precision 0), the
   !< sign (`d`, `i`) or the prefix (`#`: `0x`, `0X` before a nonzero hexadecimal, a leading 0 for octal), the width
   !< filled with blanks (left or right) or zeros (`0` flag without a precision).
   character(len=*),  intent(inout) :: buf  !< Buffer.
   integer(int32),    intent(inout) :: n    !< Characters in use.
   type(plot_format), intent(in)    :: f    !< Flags, width, precision.
   character(len=1),  intent(in)    :: c    !< Conversion.
   integer(int64),    intent(in)    :: u    !< Value (two's complement bits; unsigned for `u x X o`).
   character(len=24)                :: d    !< Digits, right-aligned.
   character(len=2)                 :: lead !< Sign or prefix.
   integer(int32)                   :: k, nd, nl, gap, zeros !< Position, digits, lead, padding, precision zeros.
   integer(int64)                   :: a, q, hi, lo, r !< Magnitude, quotient, halves, remainder.
   logical                          :: neg  !< A negative signed value.

   k = len(d, kind=int32)
   neg = (c == 'd' .or. c == 'i') .and. u < 0_int64
   a = u
   if (neg .and. a /= -huge(a) - 1_int64) a = -a
   select case (c)
   case ('x', 'X', 'o')
      do while (a /= 0_int64)
         if (c == 'o') then
            r = iand(a, 7_int64)
            a = ishft(a, -3)
         else
            r = iand(a, 15_int64)
            a = ishft(a, -4)
         endif
         d(k:k) = hex_digit(r, c == 'X')
         k = k - 1_int32
      enddo
   case default ! decimal, the magnitude unsigned (2**63 for -2**63, an unsigned value's 64 bits)
      do while (a /= 0_int64)
         if (a < 0_int64) then ! above 2**63 - 1: one long division by 10 on the 32-bit halves
            hi = ishft(a, -32)
            lo = iand(a, 4294967295_int64)
            q = hi / 10_int64
            r = hi - 10_int64 * q
            lo = r * 4294967296_int64 + lo
            a = ior(ishft(q, 32), lo / 10_int64)
            r = lo - 10_int64 * (lo / 10_int64)
         else
            q = a / 10_int64
            r = a - 10_int64 * q
            a = q
         endif
         d(k:k) = achar(48 + int(r, int32))
         k = k - 1_int32
      enddo
   endselect
   nd = len(d, kind=int32) - k
   zeros = 0_int32
   if (f%prec >= 0_int32) then
      zeros = max(0_int32, f%prec - nd)
   elseif (nd == 0_int32) then
      zeros = 1_int32 ! a zero without a precision prints its digit
   endif
   nl = 0_int32
   lead = ' '
   if (neg) then
      lead(1:1) = '-'
      nl = 1_int32
   elseif (c == 'd' .or. c == 'i') then
      if (f%plus) then
         lead(1:1) = '+'
         nl = 1_int32
      elseif (f%space) then
         lead(1:1) = ' '
         nl = 1_int32
      endif
   elseif (f%alt .and. (c == 'x' .or. c == 'X') .and. u /= 0_int64) then
      lead = merge('0X', '0x', c == 'X')
      nl = 2_int32
   elseif (f%alt .and. c == 'o' .and. zeros == 0_int32) then
      zeros = 1_int32 ! octal's leading zero
   endif
   gap = f%width - nl - zeros - nd
   if (gap > 0_int32 .and. f%minus) then
      call fmt_text(buf, n, lead(1:nl))
      call fmt_repeat(buf, n, '0', zeros)
      call fmt_text(buf, n, d(k + 1_int32:))
      call fmt_repeat(buf, n, ' ', gap)
   elseif (gap > 0_int32 .and. f%zero .and. f%prec < 0_int32) then
      call fmt_text(buf, n, lead(1:nl))
      call fmt_repeat(buf, n, '0', zeros + gap)
      call fmt_text(buf, n, d(k + 1_int32:))
   else
      if (gap > 0_int32) call fmt_repeat(buf, n, ' ', gap)
      call fmt_text(buf, n, lead(1:nl))
      call fmt_repeat(buf, n, '0', zeros)
      call fmt_text(buf, n, d(k + 1_int32:))
   endif
   endsubroutine integer_text

   pure function hex_digit(r, upper) result(c)
   !< A hexadecimal (or octal) digit.
   integer(int64), intent(in) :: r     !< Digit value.
   logical,        intent(in) :: upper !< Upper case.
   character(len=1)           :: c     !< Digit.

   if (r < 10_int64) then
      c = achar(48 + int(r, int32))
   elseif (upper) then
      c = achar(55 + int(r, int32))
   else
      c = achar(87 + int(r, int32))
   endif
   endfunction hex_digit

   ! RoundScalarWithFormatT

   pure function round_r32(format, v) result(r)
   !< `RoundScalarWithFormatT<float>`: `(float)atof(text)`, `text` the value printed with the sanitized conversion.
   character(len=*), intent(in) :: format !< The widget's format.
   real(real32),     intent(in) :: v      !< Value.
   real(real32)                 :: r      !< Rounded value.
   real(real64)                 :: d      !< The text's double.
   logical                      :: shown  !< The format shows the value.

   call round_text(format, widen_r32(v), d, shown)
   r = v
   if (shown) r = real(d, real32)
   endfunction round_r32

   pure function round_r64(format, v) result(r)
   !< `RoundScalarWithFormatT<double>`: `atof(text)`, `text` the value printed with the sanitized conversion.
   character(len=*), intent(in) :: format !< The widget's format.
   real(real64),     intent(in) :: v      !< Value.
   real(real64)                 :: r      !< Rounded value.
   real(real64)                 :: d      !< The text's double.
   logical                      :: shown  !< The format shows the value.

   call round_text(format, v, d, shown)
   r = v
   if (shown) r = d
   endfunction round_r64

   pure subroutine round_text(format, v, d, shown)
   !< The value printed with the format's conversion alone (sanitized for printing, 63 characters at most) and read
   !< back by `strtod` after its leading blanks; `shown` false if the format has no conversion.
   character(len=*), intent(in)  :: format !< The widget's format.
   real(real64),     intent(in)  :: v      !< Value (a float promoted).
   real(real64),     intent(out) :: d      !< The value read back.
   logical,          intent(out) :: shown  !< The format has a conversion.
   character(len=CONV_LEN)       :: conv   !< The sanitized conversion.
   character(len=VALUE_LEN)      :: text   !< The value printed.
   integer(int32)                :: s, m, nc, nt, p, used !< Start, length, lengths, position, characters read.

   d = 0.0_real64
   m = text_end(format)
   s = ui_parse_format_find_start(format)
   shown = s <= m
   if (.not. shown) return
   call ui_parse_format_sanitize_for_printing(format(s:m), conv, nc)
   call format_value(text, nt, conv(1:nc), ARG_REAL, 0_int64, v)
   p = 1_int32
   do while (p <= nt)
      if (text(p:p) /= ' ') exit
      p = p + 1_int32
   enddo
   call ui_strtod(text(p:nt), d, used)
   endsubroutine round_text

   ! DataTypeApplyFromText

   pure function first_non_blank(text, m) result(i)
   !< The first character of `text(1:m)` that is not a blank or a tab (`ImCharIsBlankA`), `m + 1` if none.
   character(len=*), intent(in) :: text !< Text.
   integer(int32),   intent(in) :: m    !< Its length.
   integer(int32)               :: i    !< Position.

   i = 1_int32
   do while (i <= m)
      if (text(i:i) /= ' ' .and. text(i:i) /= achar(9)) exit
      i = i + 1_int32
   enddo
   endfunction first_non_blank

   pure subroutine scan_format(format, default, conv, nc)
   !< The integer scanning format: `format` sanitized for scanning, or `default` if that leaves nothing.
   character(len=*),        intent(in)  :: format  !< The widget's format.
   character(len=*),        intent(in)  :: default !< The data type's `ScanFmt`.
   character(len=CONV_LEN), intent(out) :: conv    !< Scanning format.
   integer(int32),          intent(out) :: nc      !< Its length.

   conv = ' '
   call ui_parse_format_sanitize_for_scanning(format(1:text_end(format)), conv, nc)
   if (nc == 0_int32) then
      conv = default
      nc = len(default, kind=int32)
   endif
   endsubroutine scan_format

   subroutine apply_text_i32(text, v, format, changed, when_empty)
   !< `DataTypeApplyFromText` of an `S32`: `sscanf` with the format sanitized for scanning (`%d` if none); the bytes the
   !< conversion stores replace the low ones of `v`.
   character(len=*), intent(in)           :: text       !< The user's text.
   integer(int32),   intent(inout)        :: v          !< Value.
   character(len=*), intent(in)           :: format     !< The widget's format.
   logical,          intent(out)          :: changed    !< The value's bits changed.
   integer(int32),   intent(in), optional :: when_empty !< Value of an empty text (else an empty text changes nothing).
   character(len=CONV_LEN)                :: conv       !< Scanning format.
   integer(int32)                         :: m, i, nc, nbytes !< Lengths, position, bytes stored.
   integer(int64)                         :: r, mask, old !< Value read, the bytes stored, the old bits.
   integer(int32)                         :: before     !< Value on entry.
   logical                                :: ok         !< A number read.

   before = v
   changed = .false.
   m = text_end(text)
   i = first_non_blank(text, m)
   if (i > m) then
      if (present(when_empty)) v = when_empty
      changed = v /= before
      return
   endif
   call scan_format(format, '%d', conv, nc)
   call ui_scan_integer(text(i:m), conv(1:nc), r, nbytes, ok)
   if (.not. ok) return
   mask = 4294967295_int64
   if (nbytes < 4_int32) mask = ishft(1_int64, 8_int32 * nbytes) - 1_int64
   old = iand(int(v, int64), 4294967295_int64)
   old = ior(iand(old, not(mask)), iand(r, mask))
   if (old >= 2147483648_int64) old = old - 4294967296_int64
   v = int(old, int32)
   changed = v /= before
   endsubroutine apply_text_i32

   subroutine apply_text_i64(text, v, format, changed, when_empty)
   !< `DataTypeApplyFromText` of an `S64`: `sscanf` with the format sanitized for scanning (`%lld` if none); the bytes
   !< the conversion stores replace the low ones of `v` (4 for a format without `ll`, as C stores an `int`).
   character(len=*), intent(in)           :: text       !< The user's text.
   integer(int64),   intent(inout)        :: v          !< Value.
   character(len=*), intent(in)           :: format     !< The widget's format.
   logical,          intent(out)          :: changed    !< The value's bits changed.
   integer(int64),   intent(in), optional :: when_empty !< Value of an empty text (else an empty text changes nothing).
   character(len=CONV_LEN)                :: conv       !< Scanning format.
   integer(int32)                         :: m, i, nc, nbytes !< Lengths, position, bytes stored.
   integer(int64)                         :: r, mask    !< Value read, the bytes stored.
   integer(int64)                         :: before     !< Value on entry.
   logical                                :: ok         !< A number read.

   before = v
   changed = .false.
   m = text_end(text)
   i = first_non_blank(text, m)
   if (i > m) then
      if (present(when_empty)) v = when_empty
      changed = v /= before
      return
   endif
   call scan_format(format, '%lld', conv, nc)
   call ui_scan_integer(text(i:m), conv(1:nc), r, nbytes, ok)
   if (.not. ok) return
   if (nbytes >= 8_int32) then
      v = r
   else
      mask = ishft(1_int64, 8_int32 * nbytes) - 1_int64
      v = ior(iand(v, not(mask)), iand(r, mask))
   endif
   changed = v /= before
   endsubroutine apply_text_i64

   subroutine apply_text_r32(text, v, format, changed, when_empty)
   !< `DataTypeApplyFromText` of a `Float`: `sscanf(text, "%f")` (the widget's format is not used); true when the
   !< bits changed (0 to -0 is a change, NaN to the same NaN is not).
   character(len=*), intent(in)           :: text       !< The user's text.
   real(real32),     intent(inout)        :: v          !< Value.
   character(len=*), intent(in)           :: format     !< The widget's format (unused, as Dear ImGui).
   logical,          intent(out)          :: changed    !< The value's bits changed.
   real(real32),     intent(in), optional :: when_empty !< Value of an empty text (else an empty text changes nothing).
   integer(int32)                         :: m, i       !< Length, position.
   integer(int32)                         :: before     !< Bits on entry.
   logical                                :: ok         !< A number read.

   before = transfer(v, before)
   changed = .false.
   m = text_end(text)
   i = first_non_blank(text, m)
   if (i > m) then
      if (present(when_empty)) v = when_empty
      changed = transfer(v, before) /= before
      return
   endif
   call ui_scan_real32(text(i:m), v, ok)
   changed = ok .and. transfer(v, before) /= before
   endsubroutine apply_text_r32

   subroutine apply_text_r64(text, v, format, changed, when_empty)
   !< `DataTypeApplyFromText` of a `Double`: `sscanf(text, "%lf")` (the widget's format is not used); true when the
   !< bits changed.
   character(len=*), intent(in)           :: text       !< The user's text.
   real(real64),     intent(inout)        :: v          !< Value.
   character(len=*), intent(in)           :: format     !< The widget's format (unused, as Dear ImGui).
   logical,          intent(out)          :: changed    !< The value's bits changed.
   real(real64),     intent(in), optional :: when_empty !< Value of an empty text (else an empty text changes nothing).
   integer(int32)                         :: m, i       !< Length, position.
   integer(int64)                         :: before     !< Bits on entry.
   logical                                :: ok         !< A number read.

   before = transfer(v, before)
   changed = .false.
   m = text_end(text)
   i = first_non_blank(text, m)
   if (i > m) then
      if (present(when_empty)) v = when_empty
      changed = transfer(v, before) /= before
      return
   endif
   call ui_scan_real64(text(i:m), v, ok)
   changed = ok .and. transfer(v, before) /= before
   endsubroutine apply_text_r64

   ! the data type as Dear ImGui's `void*` (P20)

   pure function ui_data_type_print_format(data_type) result(fmt)
   !< `DataTypeGetInfo(data_type)->PrintFmt`: the data type's default format (`%d`, `%lld`, `%.3f`, `%f`), blank-padded.
   integer(int32), intent(in) :: data_type !< `UI_DATA_TYPE_*`.
   character(len=4)           :: fmt       !< Format (trimmed by the caller).

   select case (data_type)
   case (UI_DATA_TYPE_S64)
      fmt = UI_PRINT_FORMAT_S64
   case (UI_DATA_TYPE_FLOAT)
      fmt = UI_PRINT_FORMAT_FLOAT
   case (UI_DATA_TYPE_DOUBLE)
      fmt = UI_PRINT_FORMAT_DOUBLE
   case default
      fmt = UI_PRINT_FORMAT_S32
   endselect
   endfunction ui_data_type_print_format

   elemental function ui_data_type_bits(data_type, i32, i64, r32, r64) result(bits)
   !< A value's bits: `S32` from `i32` (its low 32 bits), `S64` from `i64`, `Float` from `r32` (its low 32 bits),
   !< `Double` from `r64`; the other arguments are not read.
   integer(int32), intent(in) :: data_type !< `UI_DATA_TYPE_*`.
   integer(int32), intent(in) :: i32       !< An `S32`.
   integer(int64), intent(in) :: i64       !< An `S64`.
   real(real32),   intent(in) :: r32       !< A `Float`.
   real(real64),   intent(in) :: r64       !< A `Double`.
   integer(int64)             :: bits      !< Bits.

   select case (data_type)
   case (UI_DATA_TYPE_S64)
      bits = i64
   case (UI_DATA_TYPE_FLOAT)
      bits = iand(int(transfer(r32, 0_int32), int64), LO32)
   case (UI_DATA_TYPE_DOUBLE)
      bits = transfer(r64, 0_int64)
   case default
      bits = iand(int(i32, int64), LO32)
   endselect
   endfunction ui_data_type_bits

   pure subroutine ui_data_type_from_bits(data_type, bits, i32, i64, r32, r64)
   !< The value of bits, in the argument of its data type (`ui_data_type_bits`' inverse; the others are untouched).
   integer(int32), intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64), intent(in)    :: bits      !< Bits.
   integer(int32), intent(inout) :: i32       !< An `S32`.
   integer(int64), intent(inout) :: i64       !< An `S64`.
   real(real32),   intent(inout) :: r32       !< A `Float`.
   real(real64),   intent(inout) :: r64       !< A `Double`.

   select case (data_type)
   case (UI_DATA_TYPE_S64)
      i64 = bits
   case (UI_DATA_TYPE_FLOAT)
      r32 = transfer(low32(bits), 0.0_real32)
   case (UI_DATA_TYPE_DOUBLE)
      r64 = transfer(bits, 0.0_real64)
   case default
      i32 = low32(bits)
   endselect
   endsubroutine ui_data_type_from_bits

   pure function low32(bits) result(i)
   !< The low 32 bits as an `int32`.
   integer(int64), intent(in) :: bits !< Bits.
   integer(int32)             :: i    !< Value.
   integer(int64)             :: u    !< Unsigned low bits.

   u = iand(bits, LO32)
   if (u > 2147483647_int64) u = u - 4294967296_int64
   i = int(u, int32)
   endfunction low32

   pure subroutine ui_data_type_format_bits(buf, n, data_type, bits, format)
   !< `DataTypeFormatString(buf, len(buf) + 1, data_type, p_data, format)` of a value's bits.
   character(len=*), intent(inout) :: buf       !< Buffer (C's `buf_size` is `len(buf) + 1`).
   integer(int32),   intent(out)   :: n         !< Characters written.
   integer(int32),   intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64),   intent(in)    :: bits      !< Bits.
   character(len=*), intent(in)    :: format    !< printf format.

   select case (data_type)
   case (UI_DATA_TYPE_S64)
      call format_string_i64(buf, n, bits, format)
   case (UI_DATA_TYPE_FLOAT)
      call format_string_r32(buf, n, transfer(low32(bits), 0.0_real32), format)
   case (UI_DATA_TYPE_DOUBLE)
      call format_string_r64(buf, n, transfer(bits, 0.0_real64), format)
   case default
      call format_string_i32(buf, n, low32(bits), format)
   endselect
   n = max(0_int32, min(n, len(buf, kind=int32)))
   endsubroutine ui_data_type_format_bits

   subroutine ui_data_type_apply_from_text_bits(text, data_type, bits, format, changed)
   !< `DataTypeApplyFromText(buf, data_type, p_data, format, NULL)` of a value's bits; `changed` when they changed.
   character(len=*), intent(in)    :: text      !< The user's text.
   integer(int32),   intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64),   intent(inout) :: bits      !< Bits.
   character(len=*), intent(in)    :: format    !< The widget's format.
   logical,          intent(out)   :: changed   !< The value's bits changed.
   integer(int32)                  :: i         !< An `S32`.
   real(real32)                    :: f         !< A `Float`.
   real(real64)                    :: d         !< A `Double`.

   select case (data_type)
   case (UI_DATA_TYPE_S64)
      call apply_text_i64(text, bits, format, changed)
   case (UI_DATA_TYPE_FLOAT)
      f = transfer(low32(bits), 0.0_real32)
      call apply_text_r32(text, f, format, changed)
      bits = iand(int(transfer(f, 0_int32), int64), LO32)
   case (UI_DATA_TYPE_DOUBLE)
      d = transfer(bits, 0.0_real64)
      call apply_text_r64(text, d, format, changed)
      bits = transfer(d, 0_int64)
   case default
      i = low32(bits)
      call apply_text_i32(text, i, format, changed)
      bits = iand(int(i, int64), LO32)
   endselect
   endsubroutine ui_data_type_apply_from_text_bits

   pure subroutine ui_data_type_apply_op_bits(data_type, op, bits, arg)
   !< `DataTypeApplyOp(data_type, op, p_data, p_data, arg)`: `bits = bits op arg`, `op` `+` or `-`; the integers
   !< saturated at their type's limits (`ImAddClampOverflow`, `ImSubClampOverflow`), the reals in their own precision.
   integer(int32),   intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   character(len=1), intent(in)    :: op        !< `+` or `-`.
   integer(int64),   intent(inout) :: bits      !< Bits.
   integer(int64),   intent(in)    :: arg       !< The operand's bits.
   integer(int64)                  :: a, b      !< Integer operands.
   integer(int64)                  :: mn, mx    !< The type's limits.
   real(real32)                    :: fa, fb    !< `Float` operands.
   real(real64)                    :: da, db    !< `Double` operands.

   select case (data_type)
   case (UI_DATA_TYPE_FLOAT)
      fa = transfer(low32(bits), 0.0_real32)
      fb = transfer(low32(arg), 0.0_real32)
      if (op == '+') then
         fa = fa + fb
      else
         fa = fa - fb
      endif
      bits = iand(int(transfer(fa, 0_int32), int64), LO32)
   case (UI_DATA_TYPE_DOUBLE)
      da = transfer(bits, 0.0_real64)
      db = transfer(arg, 0.0_real64)
      if (op == '+') then
         da = da + db
      else
         da = da - db
      endif
      bits = transfer(da, 0_int64)
   case default
      if (data_type == UI_DATA_TYPE_S64) then
         a = bits
         b = arg
         mn = -huge(0_int64) - 1_int64
         mx = huge(0_int64)
      else
         a = int(low32(bits), int64)
         b = int(low32(arg), int64)
         mn = -2147483648_int64
         mx = 2147483647_int64
      endif
      if (op == '+') then
         if (b < 0_int64 .and. a < mn - b) then
            a = mn
         elseif (b > 0_int64 .and. a > mx - b) then
            a = mx
         else
            a = a + b
         endif
      else
         if (b > 0_int64 .and. a < mn + b) then
            a = mn
         elseif (b < 0_int64 .and. a > mx + b) then
            a = mx
         else
            a = a - b
         endif
      endif
      if (data_type == UI_DATA_TYPE_S64) then
         bits = a
      else
         bits = iand(a, LO32)
      endif
   endselect
   endsubroutine ui_data_type_apply_op_bits

   pure function ui_data_type_compare_bits(data_type, a, b) result(c)
   !< `DataTypeCompare(data_type, a, b)`: -1 when a < b, +1 when a > b, else 0 (a NaN compares equal to anything).
   integer(int32), intent(in) :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64), intent(in) :: a, b      !< Bits.
   integer(int32)             :: c         !< Order.
   real(real32)               :: fa, fb    !< `Float`s.
   real(real64)               :: da, db    !< `Double`s.
   integer(int64)             :: ia, ib    !< Integers.

   c = 0_int32
   select case (data_type)
   case (UI_DATA_TYPE_FLOAT)
      fa = transfer(low32(a), 0.0_real32)
      fb = transfer(low32(b), 0.0_real32)
      if (fa < fb) then
         c = -1_int32
      elseif (fa > fb) then
         c = 1_int32
      endif
   case (UI_DATA_TYPE_DOUBLE)
      da = transfer(a, 0.0_real64)
      db = transfer(b, 0.0_real64)
      if (da < db) then
         c = -1_int32
      elseif (da > db) then
         c = 1_int32
      endif
   case default
      if (data_type == UI_DATA_TYPE_S64) then
         ia = a
         ib = b
      else
         ia = int(low32(a), int64)
         ib = int(low32(b), int64)
      endif
      if (ia < ib) then
         c = -1_int32
      elseif (ia > ib) then
         c = 1_int32
      endif
   endselect
   endfunction ui_data_type_compare_bits

   pure subroutine ui_data_type_clamp_bits(data_type, bits, lo, hi, has_lo, has_hi)
   !< `DataTypeClamp(data_type, p_data, p_min, p_max)`: below `lo` set to it, else above `hi` set to it (each bound
   !< optional, Dear ImGui's `NULL` when `has_*` is false; a NaN is never clamped).
   integer(int32), intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64), intent(inout) :: bits      !< Bits.
   integer(int64), intent(in)    :: lo, hi    !< Bounds' bits.
   logical,        intent(in)    :: has_lo    !< `lo` given.
   logical,        intent(in)    :: has_hi    !< `hi` given.

   if (has_lo) then
      if (ui_data_type_compare_bits(data_type, bits, lo) < 0_int32) then
         bits = lo
         return
      endif
   endif
   if (has_hi) then
      if (ui_data_type_compare_bits(data_type, bits, hi) > 0_int32) bits = hi
   endif
   endsubroutine ui_data_type_clamp_bits
endmodule figure_ui_scalar_format
