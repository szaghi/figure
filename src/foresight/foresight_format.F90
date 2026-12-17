!< foresight_format, deterministic number-to-text conversion and XML escaping.
module foresight_format
!< foresight_format, deterministic number-to-text conversion and XML escaping.
!<
!< Output files are compared byte-for-byte against reference files, and the processor-dependent details of Fortran edit
!< descriptors (optional leading zero of `F0.d`, signed zero, exponent layout) differ between compilers. Every number
!< written by foresight therefore goes through integer arithmetic here: a value is rounded once to an integer count of
!< `10**(-ndec)` units and the decimal string is assembled from its digits.
!<
!< User tick formats (gnuplot `set format`, a printf subset) are applied the same way, to the exact decimal value of a
!< tick: `format_decimal` works on digit strings and rounds half to even, so the interactive viewer, which mirrors it,
!< prints identical labels.
!<
!< printf conversions of gnuplot's `sprintf` (`c_real`, `c_integer`, `c_string`) are C's: a real is converted from its
!< exact binary value (`exact_decimal`), as glibc does, so `%.2f` of 2.675 is 2.67 (the double is 2.67499999...).
!<
!< Text to real goes through `real_from_decimal`, which never raises an IEEE overflow: a debug build trapping overflows
!< would otherwise stop on a data cell such as `1e999`, inside the C library conversion.
use, intrinsic :: ieee_arithmetic, only : ieee_copy_sign, ieee_is_finite, ieee_is_nan
use, intrinsic :: ieee_exceptions, only : ieee_get_flag, ieee_get_halting_mode, ieee_overflow, ieee_set_flag, &
                                         ieee_set_halting_mode
use penf, only : I4P, I8P, R8P

implicit none
private
public :: c_integer
public :: c_real
public :: c_string
public :: decimal_of
public :: dms_label
public :: decimal_str
public :: exact_decimal
public :: fixed
public :: format_check
public :: format_decimal
public :: format_value
public :: gnuplot_real
public :: int_str
public :: parse_decimal
public :: real_from_decimal
public :: real_str
public :: split_format
public :: latin1_utf8
public :: utf8_char
public :: xml_escape

integer(I8P), parameter :: LIMB = 1000000000_I8P !< Base of the exact decimal digits.
real(R8P), parameter :: PI = 3.141592653589793_R8P !< C's M_PI (gnuplot's `%P`).
real(R8P), parameter :: FIXED_CLAMP = 1.0e11_R8P !< Magnitude clamp keeping `v * 10**ndec` inside I8P for `ndec <= 7`.
real(R8P), parameter :: FIXED_TIE   = 1.0e-6_R8P !< A scaled value this close to a half rounds away from zero (`fixed`).

contains
   subroutine real_from_decimal(text, value, ok)
   !< Value of the decimal number `text` (Fortran list-directed syntax, e.g. `-1.5e-3`); `ok` false if it is malformed or
   !< beyond the real range, never raising an IEEE overflow.
   !<
   !< Only a text whose exponent and length could reach the overflow range is read with the overflow halting off (and
   !< the overflow flag restored): the common case stays a plain read.
   character(len=*), intent(in)  :: text     !< Decimal text.
   real(R8P),        intent(out) :: value    !< Value.
   logical,          intent(out) :: ok       !< Well formed and finite.
   integer(I4P)                  :: ios      !< Conversion status.
   integer(I4P)                  :: e        !< Exponent marker position.
   integer(I4P)                  :: digits   !< Exponent digits, nonzero ones from the first.
   logical                       :: halting  !< Overflow halting on.
   logical                       :: flagged  !< Overflow flag before the read.

   value = 0.0_R8P
   ! the decimal magnitude is at most the text length plus the exponent: bounded by the exponent digits
   e = scan(text, 'eEdD', back=.true., kind=I4P)
   digits = 0_I4P
   if (e > 0_I4P) then
      digits = verify(text(e + 1_I4P:), '+-0', kind=I4P)
      if (digits > 0_I4P) digits = len(text, kind=I4P) - e - digits + 1_I4P
   endif
   if (digits <= 2_I4P .and. len(text) < 200) then
      read(text, *, iostat=ios) value
   else
      call ieee_get_halting_mode(ieee_overflow, halting)
      call ieee_get_flag(ieee_overflow, flagged)
      if (halting) call ieee_set_halting_mode(ieee_overflow, .false.)
      read(text, *, iostat=ios) value
      call ieee_set_flag(ieee_overflow, flagged)
      if (halting) call ieee_set_halting_mode(ieee_overflow, .true.)
   endif
   ok = ios == 0_I4P
   if (ok) ok = ieee_is_finite(value)
   if (.not. ok) value = 0.0_R8P
   endsubroutine real_from_decimal

   pure function int_str(n) result(str)
   !< Integer to minimal-width decimal string.
   integer(I8P), intent(in)      :: n      !< Integer.
   character(len=:), allocatable :: str    !< Decimal string.
   character(len=21)             :: buffer !< Wide enough for `-huge(1_I8P)`.

   write(buffer, '(I0)') n
   str = trim(buffer)
   endfunction int_str

   pure function decimal_str(n, ndec) result(str)
   !< Exact decimal string of the value `n * 10**(-ndec)`, without trailing fractional zeros.
   !<
   !< A negative `ndec` appends zeros: `decimal_str(15_I8P, -2_I4P)` is `1500`.
   integer(I8P), intent(in)      :: n        !< Integer mantissa.
   integer(I4P), intent(in)      :: ndec     !< Number of decimal digits of the mantissa.
   character(len=:), allocatable :: str      !< Decimal string.
   character(len=:), allocatable :: digits   !< Digits of `|n|`.
   character(len=:), allocatable :: fraction !< Fractional digits.

   if (n == 0_I8P) then
      str = '0'
      return
   endif
   digits = int_str(abs(n))
   if (ndec <= 0_I4P) then
      str = digits//repeat('0', -ndec)
   else
      if (len(digits) <= ndec) digits = repeat('0', ndec - len(digits) + 1)//digits
      fraction = digits(len(digits) - ndec + 1:)
      str = digits(1:len(digits) - ndec)
      do while (len(fraction) > 0)
         if (fraction(len(fraction):len(fraction)) /= '0') exit
         fraction = fraction(1:len(fraction) - 1)
      enddo
      if (len(fraction) > 0) str = str//'.'//fraction
   endif
   if (n < 0_I8P) str = '-'//str
   endfunction decimal_str

   pure function fixed(v, ndec) result(str)
   !< Value rounded to `ndec <= 7` decimals, trailing zeros stripped; `-0` prints as `0`.
   !<
   !< Magnitudes are clamped to 1e11: callers format pixel and unit-square coordinates only, where larger values lie far
   !< outside any clip region. `v` must not be NaN. A value on a half (109.865 to 2 decimals) is computed a last bit
   !< above it by one compiler and below by another (fused multiply-adds): within FIXED_TIE of the half (in units of the
   !< last decimal) it rounds away from zero on every compiler, so that the files are the same.
   real(R8P),    intent(in)      :: v    !< Value.
   integer(I4P), intent(in)      :: ndec !< Number of decimals.
   character(len=:), allocatable :: str  !< Decimal string.
   real(R8P)                     :: x    !< Value in units of the last decimal.

   x = max(-FIXED_CLAMP, min(FIXED_CLAMP, v)) * 10.0_R8P**ndec
   str = decimal_str(nint(x + sign(FIXED_TIE, x), I8P), ndec)
   endfunction fixed

   pure function real_str(v) result(str)
   !< Finite `v` with 15 significant digits, as `d.ddde<exp>` (trailing zeros stripped) or `0`.
   !<
   !< Readable back by any language to within 1e-15 relative: used for metadata consumed by the interactive viewer.
   real(R8P), intent(in)         :: v        !< Value.
   character(len=:), allocatable :: str      !< Text.
   character(len=:), allocatable :: digits   !< Significant digits.
   integer(I8P)                  :: m        !< 15-digit mantissa.
   integer(I4P)                  :: e        !< Decimal exponent.

   if (v == 0.0_R8P) then
      str = '0'
      return
   endif
   e = floor(log10(abs(v)), I4P)
   m = nint(scale10(abs(v), 14_I4P - e), I8P)
   if (m < 10_I8P**14) then
      e = e - 1_I4P
      m = nint(scale10(abs(v), 14_I4P - e), I8P)
   endif
   if (m >= 10_I8P**15) then
      m = m / 10_I8P
      e = e + 1_I4P
   endif
   digits = decimal_str(m, 14_I4P)
   str = digits//'e'//int_str(int(e, I8P))
   if (v < 0.0_R8P) str = '-'//str
   endfunction real_str

   pure function latin1_utf8(text) result(utf8)
   !< `text` read as ISO 8859-1 (gnuplot's `set encoding iso_8859_1`), in UTF-8: each byte from 128 a two-byte character.
   character(len=*), intent(in)  :: text !< ISO 8859-1 text.
   character(len=:), allocatable :: utf8 !< UTF-8 text.
   integer(I4P)                  :: i    !< Byte counter.
   integer(I4P)                  :: b    !< Byte value.

   utf8 = ''
   do i = 1_I4P, len(text, kind=I4P)
      b = iachar(text(i:i), kind=I4P)
      if (b < 128_I4P) then
         utf8 = utf8//text(i:i)
      else
         utf8 = utf8//utf8_char(b)
      endif
   enddo
   endfunction latin1_utf8

   pure function utf8_char(code) result(text)
   !< UTF-8 encoding of the code point `code` (at most U+10FFFF; beyond, U+FFFD).
   integer(I4P), intent(in)      :: code  !< Code point.
   character(len=:), allocatable :: text  !< Encoded bytes.
   character(len=4)              :: bytes !< Encoded bytes, the first `n` (a fixed buffer: nvfortran 26.9 misreads
                                          !< achar of a variable in a concatenation).
   integer(I4P)                  :: c     !< Code point encoded.
   integer(I4P)                  :: n     !< Bytes.

   c = code
   if (c < 0_I4P .or. c > 1114111_I4P) c = 65533_I4P
   if (c < 128_I4P) then
      n = 1_I4P
      bytes(1:1) = achar(c)
   elseif (c < 2048_I4P) then
      n = 2_I4P
      bytes(1:1) = achar(192_I4P + c / 64_I4P)
      bytes(2:2) = achar(128_I4P + mod(c, 64_I4P))
   elseif (c < 65536_I4P) then
      n = 3_I4P
      bytes(1:1) = achar(224_I4P + c / 4096_I4P)
      bytes(2:2) = achar(128_I4P + mod(c / 64_I4P, 64_I4P))
      bytes(3:3) = achar(128_I4P + mod(c, 64_I4P))
   else
      n = 4_I4P
      bytes(1:1) = achar(240_I4P + c / 262144_I4P)
      bytes(2:2) = achar(128_I4P + mod(c / 4096_I4P, 64_I4P))
      bytes(3:3) = achar(128_I4P + mod(c / 64_I4P, 64_I4P))
      bytes(4:4) = achar(128_I4P + mod(c, 64_I4P))
   endif
   text = bytes(1:n)
   endfunction utf8_char

   pure function xml_escape(text) result(escaped)
   !< Escape the XML special characters `&`, `<`, `>` and `"`, and new lines (`&#10;`: an attribute keeps them). The
   !< control characters XML 1.0 forbids, even as references (all below 32 but tab, line feed and carriage return), are
   !< dropped: a page holding one is not XML, and a browser draws nothing of it (gnuplot's charset.dem writes them).
   character(len=*), intent(in)  :: text    !< Raw text.
   character(len=:), allocatable :: escaped !< Escaped text.
   integer(I4P)                  :: i       !< Character counter.

   escaped = ''
   do i = 1_I4P, len(text, kind=I4P)
      select case (text(i:i))
      case ('&')
         escaped = escaped//'&amp;'
      case ('<')
         escaped = escaped//'&lt;'
      case ('>')
         escaped = escaped//'&gt;'
      case ('"')
         escaped = escaped//'&quot;'
      case (achar(10))
         escaped = escaped//'&#10;'
      case (achar(0):achar(8), achar(11):achar(12), achar(14):achar(31))
         ! not XML 1.0 characters: dropped
      case default
         escaped = escaped//text(i:i)
      endselect
   enddo
   endfunction xml_escape

   pure subroutine decimal_of(v, n, e)
   !< Finite `v` rounded to 15 significant digits, as the exact decimal `n * 10**e` without trailing zeros in `n`.
   real(R8P),    intent(in)  :: v !< Value.
   integer(I8P), intent(out) :: n !< Mantissa.
   integer(I4P), intent(out) :: e !< Exponent.

   n = 0_I8P
   e = 0_I4P
   if (v == 0.0_R8P) return
   ! same steps as real_str
   e = floor(log10(abs(v)), I4P)
   n = nint(scale10(abs(v), 14_I4P - e), I8P)
   if (n < 10_I8P**14) then
      e = e - 1_I4P
      n = nint(scale10(abs(v), 14_I4P - e), I8P)
   endif
   if (n >= 10_I8P**15) then
      n = n / 10_I8P
      e = e + 1_I4P
   endif
   e = e - 14_I4P
   do while (modulo(n, 10_I8P) == 0_I8P)
      n = n / 10_I8P
      e = e + 1_I4P
   enddo
   if (v < 0.0_R8P) n = -n
   endsubroutine decimal_of

   pure subroutine parse_decimal(text, n, e, ok)
   !< Exact value of the decimal number `text` (`[sign]digits[.digits][e[sign]digits]`) as `n * 10**e`, without
   !< trailing zeros in `n`; `ok` false if malformed or beyond 18 significant digits.
   character(len=*), intent(in)  :: text   !< Number.
   integer(I8P),     intent(out) :: n      !< Mantissa.
   integer(I4P),     intent(out) :: e      !< Exponent.
   logical,          intent(out) :: ok     !< Well formed.
   character(len=:), allocatable :: digits !< Mantissa digits.
   integer(I4P)                  :: i      !< Character counter.
   integer(I4P)                  :: nfrac  !< Fraction digits.
   integer(I4P)                  :: x      !< Exponent part.
   integer(I4P)                  :: ios    !< Conversion status.
   logical                       :: point  !< Decimal point seen.
   logical                       :: minus  !< Negative.

   n = 0_I8P
   e = 0_I4P
   ok = .false.
   digits = ''
   nfrac = 0_I4P
   x = 0_I4P
   point = .false.
   i = 1_I4P
   minus = .false.
   if (len(text) == 0) return
   if (scan(text(1:1), '+-') > 0) then
      minus = text(1:1) == '-'
      i = 2_I4P
   endif
   do while (i <= len(text))
      if (text(i:i) == '.') then
         if (point) return
         point = .true.
      elseif (scan(text(i:i), '0123456789') > 0) then
         digits = digits//text(i:i)
         if (point) nfrac = nfrac + 1_I4P
      else
         exit
      endif
      i = i + 1_I4P
   enddo
   if (len(digits) == 0) return
   if (i <= len(text)) then
      if (scan(text(i:i), 'eEdD') == 0 .or. i == len(text)) return
      if (verify(text(i + 1_I4P:), '+-0123456789') > 0 .or. scan(text(i + 2_I4P:), '+-') > 0) return
      if (verify(text(i + 1_I4P:), '+-') == 0 .or. len(text) - i > 5) return
      read(text(i + 1_I4P:), *, iostat=ios) x
      if (ios /= 0_I4P) return
   endif
   do while (len(digits) > 1 .and. digits(1:1) == '0')
      digits = digits(2:)
   enddo
   if (len(digits) > 18) return
   read(digits, *) n
   e = x - nfrac
   if (n == 0_I8P) then
      e = 0_I4P
   else
      do while (modulo(n, 10_I8P) == 0_I8P)
         n = n / 10_I8P
         e = e + 1_I4P
      enddo
   endif
   if (minus) n = -n
   ok = .true.
   endsubroutine parse_decimal

   pure function format_check(format) result(message)
   !< Empty if `format` is a supported tick format, gnuplot's: text with conversions `%[flags][width][.precision]type`,
   !< flags among `-+ 0#'`, all applied to the same value: `f e E g G` (C's), `h H` (`g` with a `x10` or `*10`
   !< superscript exponent), `t l` (the mantissa to base 10; foresight's log axes are base 10), `s` (the mantissa to
   !< a power of 1000), `T L` (the power of 10), `S` (the power of 1000), `c` (its SI prefix letter), `b` `B` (the
   !< mantissa to a power of 1024 and its binary prefix), `P` (multiple of pi), `x X o` (the integer part in hex or
   !< octal); `%%` writes `%`. A format without a conversion is its text on every tick, as gnuplot (`"    "` blank
   !< labels).
   character(len=*), intent(in)  :: format  !< Format.
   character(len=:), allocatable :: message !< Problem, empty if none.
   character(len=:), allocatable :: text    !< Literal text.
   character(len=:), allocatable :: flags   !< Conversion flags.
   character(len=1)              :: type    !< Conversion type.
   integer(I4P)                  :: width   !< Field width.
   integer(I4P)                  :: prec    !< Precision, -1 if absent.
   integer(I4P)                  :: i       !< Position.
   integer(I4P)                  :: count   !< Conversions.

   i = 1_I4P
   count = 0_I4P
   do
      call next_conversion(format, i, text, flags, width, prec, type, message)
      if (len(message) > 0) return
      if (type == ' ') exit
      count = count + 1_I4P
   enddo
   endfunction format_check

   pure subroutine format_decimal(format, n, e, label, sup)
   !< Apply the tick `format` (see `format_check`; the format itself is returned if invalid) to the exact value
   !< `n * 10**e`: `format_value` with gnuplot's base 10 of the tick labels (`%l` as `%t`).
   character(len=*),              intent(in)  :: format  !< Format.
   integer(I8P),                  intent(in)  :: n       !< Mantissa.
   integer(I4P),                  intent(in)  :: e       !< Exponent.
   character(len=:), allocatable, intent(out) :: label   !< Label.
   character(len=:), allocatable, intent(out) :: sup     !< Superscript, empty if none.

   call format_value(format, n, e, 1.0_R8P, label, sup)
   endsubroutine format_decimal

   pure subroutine format_value(format, n, e, log10_base, label, sup)
   !< Apply `format` (see `format_check`; the format itself is returned if invalid) to the value `n * 10**e`, as
   !< gnuplot's gprintf: the C conversions as printf would to that exact decimal, rounding half to even; the mantissas
   !< and powers as its mant_exp, in doubles (`log10_base` the logarithm of the base of `%l` and `%L`: 1 for the tick
   !< labels, 10 in gnuplot's gprintf function). `sup` is the exponent of the `%h` form.
   character(len=*),              intent(in)  :: format     !< Format.
   integer(I8P),                  intent(in)  :: n          !< Mantissa.
   integer(I4P),                  intent(in)  :: e          !< Exponent.
   real(R8P),                     intent(in)  :: log10_base !< log10 of the base of `%l` and `%L`.
   character(len=:), allocatable, intent(out) :: label      !< Label.
   character(len=:), allocatable, intent(out) :: sup        !< Superscript, empty if none.
   character(len=*), parameter                :: SI = 'yzafpnum kMGTPEZY' !< SI prefixes, 10**-24 to 10**24.
   character(len=*), parameter                :: BINARY = 'kMGTPEZY'       !< Binary prefixes, 1024 to 1024**8.
   character(len=:), allocatable              :: message !< Format problem.
   character(len=:), allocatable              :: text    !< Literal text.
   character(len=:), allocatable              :: flags   !< Conversion flags.
   character(len=:), allocatable              :: piece   !< Converted text.
   character(len=:), allocatable              :: s       !< Superscript of a piece.
   character(len=1)                           :: type    !< Conversion type.
   real(R8P)                                  :: stored  !< log10 of the base of the last mantissa, 0 if none.
   integer(I4P)                               :: width   !< Field width.
   integer(I4P)                               :: prec    !< Precision, -1 if absent.
   integer(I4P)                               :: i       !< Position.
   integer(I4P)                               :: power   !< Power of the last mantissa.
   integer(I4P)                               :: p       !< A power.
   real(R8P)                                  :: v       !< The value, real.
   real(R8P)                                  :: m       !< A real mantissa.
   real(R8P)                                  :: b       !< log10 of a base.
   real(R8P)                                  :: log10_1024 !< log10(1024), at run time as gnuplot's.

   sup = ''
   label = ''
   message = format_check(format)
   if (len(message) > 0) then
      label = format
      return
   endif
   v = scale10(real(n, R8P), e)
   log10_1024 = log10(1024.0_R8P)
   stored = 0.0_R8P
   power = 0_I4P
   i = 1_I4P
   do
      call next_conversion(format, i, text, flags, width, prec, type, message)
      label = label//text
      if (type == ' ') exit
      piece = ''
      select case (type)
      case ('f', 'e', 'E', 'g', 'G', 'h', 'H')
         call classic(flags, width, prec, type, n, e, piece, s)
         if (len(s) > 0) sup = s
      case ('t', 'l', 's', 'b')
         ! a mantissa, printed as %f: to base 10, to the base of %l, to a power of 1000, to a power of 1024
         select case (type)
         case ('l')
            stored = log10_base
         case ('b')
            stored = log10_1024
         case default
            stored = 1.0_R8P
         endselect
         call mant_exp(stored, v, type == 's', max(prec, 0_I4P), m, power)
         piece = c_real(flags, width, prec, 'f', m)
      case ('T', 'L', 'S', 'c')
         ! a power: of the last mantissa to that base, else its own
         if (type == 'L') then
            b = log10_base
         else
            b = 1.0_R8P
         endif
         if (stored == b) then
            p = power
         else
            call mant_exp(b, v, type == 'S' .or. type == 'c', 0_I4P, m, p)
         endif
         if (type /= 'c') then
            piece = c_integer(flags, width, -1_I4P, 'd', int(p, I8P))
         elseif (abs(p) > 24_I4P) then
            ! beyond the prefixes, gnuplot's exponent
            piece = 'e'//c_integer('+', 2_I4P, -1_I4P, 'd', int(p, I8P))
         elseif (p /= 0_I4P) then
            piece = c_integer(flags, width, -1_I4P, 'c', int(iachar(SI((p + 24_I4P) / 3_I4P + 1_I4P: &
                                                                       (p + 24_I4P) / 3_I4P + 1_I4P)), I8P))
         endif
      case ('B')
         if (stored == log10_1024) then
            p = power
         else
            call mant_exp(log10_1024, v, .false., 0_I4P, m, p)
         endif
         if (p > 0_I4P .and. p <= 8_I4P) then
            piece = c_integer(flags, width, -1_I4P, 'c', int(iachar(BINARY(p:p)), I8P))//'i'
         elseif (p > 8_I4P) then
            piece = 'x2^{'//int_str(int(p - 8_I4P, I8P))//'}Yi'
         elseif (p < 0_I4P) then
            piece = 'x2^{'//int_str(int(10_I4P * p, I8P))//'}'
         else
            piece = '  '
         endif
      case ('P')
         piece = c_real(flags, width, prec, 'f', v / PI)
      case default
         ! x, X, o: the integer part as a 64-bit unsigned integer (gnuplot's %llx); beyond 64 bits, x86's
         ! 0x8000000000000000
         piece = unsigned_digits(v, type)
         if (len(piece) < width) then
            if (index(flags, '-') > 0) then
               piece = piece//repeat(' ', width - len(piece))
            elseif (index(flags, '0') > 0) then
               piece = repeat('0', width - len(piece))//piece
            else
               piece = repeat(' ', width - len(piece))//piece
            endif
         endif
      endselect
      label = label//piece
   enddo
   endsubroutine format_value

   pure subroutine classic(flags, width, prec, type, n, e, piece, sup)
   !< One C conversion `f e E g G` (or gnuplot's `h H`) of the exact value `n * 10**e`, rounding half to even.
   character(len=*),              intent(in)  :: flags  !< Flags.
   integer(I4P),                  intent(in)  :: width  !< Field width, 0 if none.
   integer(I4P),                  intent(in)  :: prec   !< Precision, -1 if absent.
   character(len=1),              intent(in)  :: type   !< Conversion.
   integer(I8P),                  intent(in)  :: n      !< Mantissa.
   integer(I4P),                  intent(in)  :: e      !< Exponent.
   character(len=:), allocatable, intent(out) :: piece  !< Converted text.
   character(len=:), allocatable, intent(out) :: sup    !< Superscript of `h` and `H`, empty if none.
   character(len=:), allocatable              :: digits !< Digits of |n|.
   character(len=:), allocatable              :: body   !< Converted number without sign.
   character(len=:), allocatable              :: sign   !< Sign text.
   integer(I4P)                               :: x      !< Decimal exponent of the leading digit, after rounding.
   integer(I4P)                               :: p      !< Significant digits of %g.
   integer(I4P)                               :: q      !< Precision used.

   sup = ''
   digits = int_str(abs(n))
   select case (type)
   case ('f')
      q = prec
      if (q < 0_I4P) q = 6_I4P
      body = fixed_digits(digits, e, q)
   case ('e', 'E')
      q = prec
      if (q < 0_I4P) q = 6_I4P
      call exp_digits(digits, e, q, body, x)
      body = body//exp_text(type, x)
   case default
      ! g, G, h, H: precision in significant digits, then the shorter of fixed and exponent forms, trailing zeros cut
      p = prec
      if (p < 0_I4P) p = 6_I4P
      if (p == 0_I4P) p = 1_I4P
      call exp_digits(digits, e, p - 1_I4P, body, x)
      if (x < p .and. x >= -4_I4P) then
         body = strip_zeros(fixed_digits(digits, e, p - 1_I4P - x))
      else
         body = strip_zeros(body)
         if (type == 'h') then
            body = body//'x10'
            sup = int_str(int(x, I8P))
         elseif (type == 'H') then
            body = body//'*10'
            sup = int_str(int(x, I8P))
         elseif (type == 'G') then
            body = body//exp_text('E', x)
         else
            body = body//exp_text('e', x)
         endif
      endif
   endselect
   sign = ''
   if (n < 0_I8P) then
      sign = '-'
   elseif (index(flags, '+') > 0) then
      sign = '+'
   elseif (index(flags, ' ') > 0) then
      sign = ' '
   endif
   if (len(sign) + len(body) < width) then
      if (index(flags, '-') > 0) then
         body = body//repeat(' ', width - len(sign) - len(body))
      elseif (index(flags, '0') > 0 .and. len(sup) == 0) then
         body = repeat('0', width - len(sign) - len(body))//body
      else
         sign = repeat(' ', width - len(sign) - len(body))//sign
      endif
   endif
   piece = sign//body
   endsubroutine classic

   pure function unsigned_digits(v, type) result(digits)
   !< The integer part of `v` as C prints a 64-bit unsigned integer with `%llx`, `%llX` or `%llo`; beyond the 64-bit
   !< range, x86's conversion result 0x8000000000000000.
   real(R8P),        intent(in)  :: v      !< Value.
   character(len=1), intent(in)  :: type   !< `x`, `X` or `o`.
   character(len=:), allocatable :: digits !< Digits.
   character(len=*), parameter   :: HEX = '0123456789abcdef' !< Digits, lower case.
   integer(I8P)                  :: i      !< Bits.
   integer(I4P)                  :: bits   !< Bits per digit.
   integer(I4P)                  :: shift  !< Bit position.
   integer(I4P)                  :: d      !< Digit.

   if (abs(v) < 9.2233720368547758e18_R8P) then
      i = int(v, I8P)
   else
      i = -huge(1_I8P) - 1_I8P
   endif
   bits = merge(3_I4P, 4_I4P, type == 'o')
   digits = ''
   shift = 0_I4P
   do while (shift < 64_I4P)
      d = int(ibits(i, shift, min(bits, 64_I4P - shift)), I4P)
      digits = HEX(d + 1:d + 1)//digits
      shift = shift + bits
   enddo
   ! no leading zeros (one digit at least)
   do while (len(digits) > 1)
      if (digits(1:1) /= '0') exit
      digits = digits(2:)
   enddo
   if (type == 'X') digits = upper(digits)
   contains
      pure function upper(text) result(up)
      !< `text` with its letters a-f in upper case.
      character(len=*), intent(in)  :: text !< Hex digits.
      character(len=len(text))      :: up   !< Upper case.
      integer(I4P)                  :: k    !< Counter.

      up = text
      do k = 1_I4P, len(text, kind=I4P)
         if (scan(text(k:k), 'abcdef') > 0) up(k:k) = 'ABCDEF'(index('abcdef', text(k:k)):index('abcdef', text(k:k)))
      enddo
      endfunction upper
   endfunction unsigned_digits

   pure subroutine mant_exp(log10_base, x, scientific, prec, m, p)
   !< gnuplot's mant_exp: `x = m * base**p` (`log10_base` = log10(base)), in doubles as gnuplot; `scientific`: base 10
   !< with `p` a multiple of 3; a mantissa within half a unit of the `prec`-th decimal of the base moves to the next
   !< power. 0 is 0 to the power 0.
   real(R8P),    intent(in)  :: log10_base !< log10 of the base.
   real(R8P),    intent(in)  :: x          !< Value.
   logical,      intent(in)  :: scientific !< Power of 1000.
   integer(I4P), intent(in)  :: prec       !< Decimals of the mantissa.
   real(R8P),    intent(out) :: m          !< Mantissa, signed.
   integer(I4P), intent(out) :: p          !< Power.
   real(R8P)                 :: l10        !< Logarithm to the base.
   real(R8P)                 :: base       !< Base of the mantissa.

   m = 0.0_R8P
   p = 0_I4P
   if (x == 0.0_R8P) return
   l10 = log10(abs(x)) / log10_base
   p = floor(l10, I4P)
   m = 10.0_R8P**(log10_base * (l10 - real(p, R8P)))
   if (scientific) then
      ! the power down to a multiple of 3, the mantissa up by 10 or 100 (C's % of a negative power is negative)
      select case (modulo(p, 3_I4P))
      case (1_I4P)
         m = m * 10.0_R8P
      case (2_I4P)
         m = m * 100.0_R8P
      endselect
      p = p - modulo(p, 3_I4P)
      base = 1000.0_R8P
   else
      base = 10.0_R8P**log10_base
   endif
   if (m + 0.5_R8P * 10.0_R8P**(-min(prec, 300_I4P)) >= base) then
      m = m / base
      p = p + merge(3_I4P, 1_I4P, scientific)
   endif
   m = sign(m, x)
   endsubroutine mant_exp

   pure subroutine next_conversion(format, i, text, flags, width, prec, type, message)
   !< From position `i` of `format`: the literal `text` (`%%` resolved) up to the next conversion and its fields,
   !< `type` blank at the end of the format; `i` left after the conversion.
   character(len=*),              intent(in)    :: format  !< Format.
   integer(I4P),                  intent(inout) :: i       !< Position.
   character(len=:), allocatable, intent(out)   :: text    !< Literal text.
   character(len=:), allocatable, intent(out)   :: flags   !< Flags.
   integer(I4P),                  intent(out)   :: width   !< Field width, 0 if absent.
   integer(I4P),                  intent(out)   :: prec    !< Precision, -1 if absent.
   character(len=1),              intent(out)   :: type    !< Conversion type, blank at the end.
   character(len=:), allocatable, intent(out)   :: message !< Problem, empty if none.
   integer(I4P)                                 :: j       !< Field start.

   text = ''
   flags = ''
   width = 0_I4P
   prec = -1_I4P
   type = ' '
   message = ''
   do while (i <= len(format, kind=I4P))
      if (format(i:i) /= '%') then
         text = text//format(i:i)
         i = i + 1_I4P
         cycle
      endif
      if (i == len(format, kind=I4P)) then
         message = 'format ends with "%"'
         return
      endif
      if (format(i + 1_I4P:i + 1_I4P) == '%') then
         text = text//'%'
         i = i + 2_I4P
         cycle
      endif
      i = i + 1_I4P
      j = i
      do while (i <= len(format, kind=I4P))
         if (scan(format(i:i), "-+ 0#'") == 0) exit
         i = i + 1_I4P
      enddo
      ! the thousands grouping flag ' of the C locale groups nothing
      flags = format(j:i - 1_I4P)
      j = i
      do while (i <= len(format, kind=I4P))
         if (scan(format(i:i), '0123456789') == 0) exit
         i = i + 1_I4P
      enddo
      if (i > j) then
         if (i - j > 3_I4P) then
            message = 'width too large in "'//format//'"'
            return
         endif
         read(format(j:i - 1_I4P), *) width
      endif
      if (i <= len(format, kind=I4P)) then
         if (format(i:i) == '.') then
            i = i + 1_I4P
            j = i
            do while (i <= len(format, kind=I4P))
               if (scan(format(i:i), '0123456789') == 0) exit
               i = i + 1_I4P
            enddo
            if (i - j > 2_I4P) then
               message = 'precision too large in "'//format//'"'
               return
            endif
            prec = 0_I4P
            if (i > j) read(format(j:i - 1_I4P), *) prec
         endif
      endif
      if (i > len(format, kind=I4P)) then
         message = 'incomplete conversion in "'//format//'"'
         return
      endif
      type = format(i:i)
      if (scan(type, 'feEgGhHtlsTLScbBPxXo') == 0) then
         message = 'unsupported conversion "%'//type//'" in "'//format//'" (supported: f, e, E, g, G, h, H, t, l, '// &
                   's, T, L, S, c, b, B, P, x, X, o)'
         type = ' '
         return
      endif
      i = i + 1_I4P
      return
   enddo
   endsubroutine next_conversion

   pure subroutine split_format(format, prefix, flags, width, prec, type, suffix, message)
   !< Split a tick format into its text around the one conversion and the conversion fields.
   character(len=*),              intent(in)  :: format  !< Format.
   character(len=:), allocatable, intent(out) :: prefix  !< Text before the conversion, `%%` resolved.
   character(len=:), allocatable, intent(out) :: flags   !< Flags.
   integer(I4P),                  intent(out) :: width   !< Field width, 0 if absent.
   integer(I4P),                  intent(out) :: prec    !< Precision, -1 if absent.
   character(len=1),              intent(out) :: type    !< Conversion type.
   character(len=:), allocatable, intent(out) :: suffix  !< Text after the conversion, `%%` resolved.
   character(len=:), allocatable, intent(out) :: message !< Problem, empty if none.
   integer(I4P)                               :: i       !< Character counter.
   integer(I4P)                               :: j       !< Field start.
   logical                                    :: found   !< Conversion found.

   prefix = ''
   suffix = ''
   flags = ''
   width = 0_I4P
   prec = -1_I4P
   type = ' '
   message = ''
   found = .false.
   i = 1_I4P
   do while (i <= len(format))
      if (format(i:i) /= '%') then
         if (found) then
            suffix = suffix//format(i:i)
         else
            prefix = prefix//format(i:i)
         endif
         i = i + 1_I4P
         cycle
      endif
      if (i == len(format)) then
         message = 'format ends with "%"'
         return
      endif
      if (format(i + 1_I4P:i + 1_I4P) == '%') then
         if (found) then
            suffix = suffix//'%'
         else
            prefix = prefix//'%'
         endif
         i = i + 2_I4P
         cycle
      endif
      if (found) then
         message = 'more than one conversion in "'//format//'"'
         return
      endif
      found = .true.
      i = i + 1_I4P
      j = i
      do while (i <= len(format))
         if (scan(format(i:i), '-+ 0') == 0) exit
         i = i + 1_I4P
      enddo
      flags = format(j:i - 1_I4P)
      j = i
      do while (i <= len(format))
         if (scan(format(i:i), '0123456789') == 0) exit
         i = i + 1_I4P
      enddo
      if (i > j) then
         if (i - j > 3_I4P) then
            message = 'width too large in "'//format//'"'
            return
         endif
         read(format(j:i - 1_I4P), *) width
      endif
      if (i <= len(format)) then
         if (format(i:i) == '.') then
            i = i + 1_I4P
            j = i
            do while (i <= len(format))
               if (scan(format(i:i), '0123456789') == 0) exit
               i = i + 1_I4P
            enddo
            if (i - j > 2_I4P) then
               message = 'precision too large in "'//format//'"'
               return
            endif
            prec = 0_I4P
            if (i > j) read(format(j:i - 1_I4P), *) prec
         endif
      endif
      if (i > len(format)) then
         message = 'incomplete conversion in "'//format//'"'
         return
      endif
      type = format(i:i)
      if (scan(type, 'feEgGh') == 0) then
         message = 'unsupported conversion "%'//type//'" in "'//format//'" (supported: f, e, E, g, G, h)'
         return
      endif
      i = i + 1_I4P
   enddo
   if (.not. found) message = 'no conversion in "'//format//'"'
   endsubroutine split_format

   pure subroutine exact_decimal(v, digits, e)
   !< The exact decimal value of the finite `v`: `|v| = digits * 10**e`, `digits` without leading or trailing zeros (`0`
   !< for zero). A double is `m * 2**k`, that is `m * 5**(-k) * 10**k` when `k < 0`: the product is computed exactly in
   !< base 10**9 limbs (at most 767 digits).
   real(R8P),                     intent(in)  :: v      !< Value.
   character(len=:), allocatable, intent(out) :: digits !< Decimal digits.
   integer(I4P),                  intent(out) :: e      !< Decimal exponent.
   integer(I8P)                               :: limbs(100) !< Base 10**9 digits, least significant first.
   integer(I8P)                               :: m      !< Binary mantissa.
   integer(I4P)                               :: k      !< Binary exponent.
   integer(I4P)                               :: n      !< Limbs in use.
   integer(I4P)                               :: step   !< Exponent applied at once.
   integer(I4P)                               :: i      !< Counter.
   character(len=9)                           :: chunk  !< One limb.

   e = 0_I4P
   if (v == 0.0_R8P) then
      digits = '0'
      return
   endif
   m = int(fraction(abs(v)) * 2.0_R8P**53, I8P)
   k = exponent(abs(v)) - 53_I4P
   do while (k < 0_I4P .and. modulo(m, 2_I8P) == 0_I8P)
      m = m / 2_I8P
      k = k + 1_I4P
   enddo
   limbs = 0_I8P
   limbs(1) = modulo(m, LIMB)
   limbs(2) = modulo(m / LIMB, LIMB)
   limbs(3) = m / LIMB**2
   n = 3_I4P
   if (k >= 0_I4P) then
      do while (k > 0_I4P)
         step = min(k, 30_I4P)
         call limbs_multiply(limbs, n, 2_I8P**step)
         k = k - step
      enddo
   else
      e = k
      k = -k
      do while (k > 0_I4P)
         step = min(k, 13_I4P)
         call limbs_multiply(limbs, n, 5_I8P**step)
         k = k - step
      enddo
   endif
   do while (n > 1_I4P .and. limbs(n) == 0_I8P)
      n = n - 1_I4P
   enddo
   digits = int_str(limbs(n))
   do i = n - 1_I4P, 1_I4P, -1_I4P
      write(chunk, '(I9.9)') limbs(i)
      digits = digits//chunk
   enddo
   i = len(digits, kind=I4P)
   do while (i > 1_I4P .and. digits(i:i) == '0')
      i = i - 1_I4P
   enddo
   e = e + len(digits, kind=I4P) - i
   digits = digits(1:i)
   endsubroutine exact_decimal

   pure function c_real(flags, width, prec, type, v) result(text)
   !< C printf of the real `v` with the conversion `%<flags><width>.<prec><type>`, `type` among `f F e E g G`, `flags`
   !< among `-+ 0#`, `prec` -1 if absent (6): glibc's output, from the exact binary value, rounded half to even.
   character(len=*), intent(in)  :: flags !< Flags.
   integer(I4P),     intent(in)  :: width !< Field width, 0 if none.
   integer(I4P),     intent(in)  :: prec  !< Precision, -1 if absent.
   character(len=1), intent(in)  :: type  !< Conversion.
   real(R8P),        intent(in)  :: v     !< Value.
   character(len=:), allocatable :: text  !< Converted text.
   character(len=:), allocatable :: digits !< Exact digits of |v|.
   character(len=:), allocatable :: body  !< Text without sign.
   character(len=:), allocatable :: lead  !< Sign.
   integer(I4P)                  :: e     !< Exponent of `digits`.
   integer(I4P)                  :: p     !< Precision used.
   integer(I4P)                  :: x     !< Exponent of the leading digit.
   logical                       :: upper !< Upper case conversion.
   logical                       :: alt   !< `#` flag.

   upper = scan(type, 'FEG') > 0
   alt = index(flags, '#') > 0
   ! the sign bit, of a zero or a NaN too (no ordered comparison: a NaN would trap)
   lead = ''
   if (ieee_copy_sign(1.0_R8P, v) < 0.0_R8P) then
      lead = '-'
   elseif (index(flags, '+') > 0) then
      lead = '+'
   elseif (index(flags, ' ') > 0) then
      lead = ' '
   endif
   if (.not. ieee_is_finite(v)) then
      if (ieee_is_nan(v)) then
         body = 'nan'
      else
         body = 'inf'
      endif
      if (upper) body = upper_case(body)
      text = pad(lead, body, flags, width, .false.)
      return
   endif
   call exact_decimal(v, digits, e)
   p = prec
   if (p < 0_I4P) p = 6_I4P
   select case (type)
   case ('f', 'F')
      body = fixed_digits(digits, e, p)
      if (alt .and. p == 0_I4P) body = body//'.'
   case ('e', 'E')
      call exp_digits(digits, e, p, body, x)
      if (alt .and. p == 0_I4P) body = body//'.'
      body = body//exp_text(merge('E', 'e', upper), x)
   case default
      ! g, G: precision in significant digits, the fixed form when the exponent is in [-4, p)
      if (p == 0_I4P) p = 1_I4P
      call exp_digits(digits, e, p - 1_I4P, body, x)
      if (x < p .and. x >= -4_I4P) then
         body = fixed_digits(digits, e, p - 1_I4P - x)
         if (alt) then
            if (index(body, '.') == 0) body = body//'.'
         else
            body = strip_zeros(body)
         endif
      else
         if (alt) then
            if (index(body, '.') == 0) body = body//'.'
         else
            body = strip_zeros(body)
         endif
         body = body//exp_text(merge('E', 'e', upper), x)
      endif
   endselect
   text = pad(lead, body, flags, width, .true.)
   endfunction c_real

   pure function c_integer(flags, width, prec, type, i) result(text)
   !< C printf of the integer `i` with `%<flags><width>.<prec><type>`, `type` among `d i u o x X c`, as gnuplot passes it:
   !< a value that fits 32 bits as a C int (so `%x` of -1 is ffffffff), else as a 64-bit integer.
   character(len=*), intent(in)  :: flags  !< Flags.
   integer(I4P),     intent(in)  :: width  !< Field width, 0 if none.
   integer(I4P),     intent(in)  :: prec   !< Precision (minimum digits), -1 if absent.
   character(len=1), intent(in)  :: type   !< Conversion.
   integer(I8P),     intent(in)  :: i      !< Value.
   character(len=:), allocatable :: text   !< Converted text.
   character(len=:), allocatable :: body   !< Digits.
   character(len=:), allocatable :: lead   !< Sign or prefix.
   integer(I8P)                  :: u      !< Bits of the unsigned value.
   logical                       :: small  !< Fits a C int.
   logical                       :: zeros  !< `0` flag applies.

   small = i >= -2147483648_I8P .and. i <= 2147483647_I8P
   lead = ''
   select case (type)
   case ('c')
      text = pad('', achar(int(modulo(i, 256_I8P))), flags, width, .false.)
      return
   case ('d', 'i')
      if (i == -huge(1_I8P) - 1_I8P) then
         body = '9223372036854775808'
      else
         body = int_str(abs(i))
      endif
      if (i < 0_I8P) then
         lead = '-'
      elseif (index(flags, '+') > 0) then
         lead = '+'
      elseif (index(flags, ' ') > 0) then
         lead = ' '
      endif
   case default
      u = i
      if (small .and. i < 0_I8P) u = i + 4294967296_I8P
      select case (type)
      case ('u')
         body = unsigned_decimal(u)
      case ('o')
         body = radix_digits(u, 3_I4P, '01234567')
         if (index(flags, '#') > 0 .and. body(1:1) /= '0') body = '0'//body
      case ('x')
         body = radix_digits(u, 4_I4P, '0123456789abcdef')
         if (index(flags, '#') > 0 .and. u /= 0_I8P) lead = '0x'
      case default
         body = radix_digits(u, 4_I4P, '0123456789ABCDEF')
         if (index(flags, '#') > 0 .and. u /= 0_I8P) lead = '0X'
      endselect
   endselect
   if (prec >= 0_I4P) then
      if (prec == 0_I4P .and. i == 0_I8P .and. type /= 'o') body = ''
      if (len(body) < prec) body = repeat('0', prec - len(body))//body
   endif
   zeros = prec < 0_I4P
   text = pad(lead, body, flags, width, zeros)
   endfunction c_integer

   pure function c_string(flags, width, prec, s) result(text)
   !< C printf of the string `s` with `%<flags><width>.<prec>s`: the precision cuts, the width pads.
   character(len=*), intent(in)  :: flags !< Flags.
   integer(I4P),     intent(in)  :: width !< Field width, 0 if none.
   integer(I4P),     intent(in)  :: prec  !< Most characters, -1 if absent.
   character(len=*), intent(in)  :: s     !< Value.
   character(len=:), allocatable :: text  !< Converted text.

   if (prec >= 0_I4P .and. prec < len(s)) then
      text = pad('', s(1:prec), flags, width, .false.)
   else
      text = pad('', s, flags, width, .false.)
   endif
   endfunction c_string

   pure function gnuplot_real(v) result(text)
   !< A real as gnuplot's `print` shows it: `%.15g`, with `.0` appended to an integral value (`100.0`, `-0.0`), `NaN`.
   real(R8P), intent(in)         :: v    !< Value.
   character(len=:), allocatable :: text !< Text.

   if (ieee_is_nan(v)) then
      text = 'NaN'
      return
   endif
   text = c_real('', 0_I4P, 15_I4P, 'g', v)
   if (verify(text, '-0123456789') == 0) text = text//'.0'
   endfunction gnuplot_real

   ! private procedures
   pure function scale10(x, e) result(y)
   !< `x * 10**e`, in steps of at most 10**22 (exact powers of ten) to never overflow an intermediate.
   real(R8P),    intent(in) :: x  !< Value.
   integer(I4P), intent(in) :: e  !< Decimal exponent.
   real(R8P)                :: y  !< Scaled value.
   integer(I4P)             :: k  !< Remaining exponent.

   y = x
   k = e
   do while (k > 22_I4P)
      y = y * 1.0e22_R8P
      k = k - 22_I4P
   enddo
   do while (k < -22_I4P)
      y = y / 1.0e22_R8P
      k = k + 22_I4P
   enddo
   if (k >= 0_I4P) then
      y = y * 10.0_R8P**k
   else
      y = y / 10.0_R8P**(-k)
   endif
   endfunction scale10


   pure function round_digits(digits, drop) result(rounded)
   !< The decimal integer `digits` with its last `drop` digits removed, rounded half to even; `drop <= 0` appends
   !< `-drop` zeros. No leading zeros, except for `0`.
   character(len=*), intent(in)  :: digits  !< Decimal integer.
   integer(I4P),     intent(in)  :: drop    !< Digits to remove.
   character(len=:), allocatable :: rounded !< Result.
   character(len=:), allocatable :: work    !< Padded digits.
   character(len=:), allocatable :: tail    !< Removed digits.
   integer(I4P)                  :: k       !< Digit counter.
   logical                       :: up      !< Round up.

   if (drop <= 0_I4P) then
      rounded = digits//repeat('0', -drop)
   else
      work = repeat('0', max(0_I4P, drop + 1_I4P - len(digits, kind=I4P)))//digits
      tail = work(len(work) - drop + 1:)
      rounded = work(1:len(work) - drop)
      if (tail(1:1) > '5') then
         up = .true.
      elseif (tail(1:1) < '5') then
         up = .false.
      elseif (verify(tail(2:), '0') > 0) then
         up = .true.
      else
         up = scan(rounded(len(rounded):len(rounded)), '13579') > 0
      endif
      if (up) then
         k = len(rounded, kind=I4P)
         do while (k >= 1_I4P)
            if (rounded(k:k) /= '9') exit
            rounded(k:k) = '0'
            k = k - 1_I4P
         enddo
         if (k == 0_I4P) then
            rounded = '1'//rounded
         else
            rounded(k:k) = achar(iachar(rounded(k:k)) + 1)
         endif
      endif
   endif
   do while (len(rounded) > 1 .and. rounded(1:1) == '0')
      rounded = rounded(2:)
   enddo
   endfunction round_digits

   pure function fixed_digits(digits, e, prec) result(text)
   !< `digits * 10**e` with `prec` decimals (printf `%.<prec>f`), rounded half to even.
   character(len=*), intent(in)  :: digits  !< Decimal integer, no sign.
   integer(I4P),     intent(in)  :: e       !< Exponent.
   integer(I4P),     intent(in)  :: prec    !< Decimals.
   character(len=:), allocatable :: text    !< Result.
   character(len=:), allocatable :: units   !< Value in units of 10**(-prec).

   units = round_digits(digits, -prec - e)
   if (len(units) <= prec) units = repeat('0', prec - len(units) + 1)//units
   text = units(1:len(units) - prec)
   if (prec > 0_I4P) text = text//'.'//units(len(units) - prec + 1:)
   endfunction fixed_digits

   pure subroutine exp_digits(digits, e, prec, mantissa, x)
   !< Mantissa of `digits * 10**e` in exponent form with `prec` decimals (printf `%.<prec>e`), and its exponent.
   character(len=*),              intent(in)  :: digits   !< Decimal integer, no sign.
   integer(I4P),                  intent(in)  :: e        !< Exponent.
   integer(I4P),                  intent(in)  :: prec     !< Decimals of the mantissa.
   character(len=:), allocatable, intent(out) :: mantissa !< Mantissa.
   integer(I4P),                  intent(out) :: x        !< Exponent of the leading digit.
   character(len=:), allocatable              :: kept     !< Significant digits kept.

   if (verify(digits, '0') == 0) then
      kept = repeat('0', prec + 1_I4P)
      x = 0_I4P
   else
      x = len(digits, kind=I4P) - 1_I4P + e
      kept = round_digits(digits, len(digits, kind=I4P) - prec - 1_I4P)
      if (len(kept) > prec + 1_I4P) then
         ! rounded up to the next power of ten
         kept = kept(1:prec + 1_I4P)
         x = x + 1_I4P
      endif
   endif
   mantissa = kept(1:1)
   if (prec > 0_I4P) mantissa = mantissa//'.'//kept(2:)
   endsubroutine exp_digits

   pure function exp_text(letter, x) result(text)
   !< C exponent text: letter, sign, at least two digits.
   character(len=1), intent(in)  :: letter !< `e` or `E`.
   integer(I4P),     intent(in)  :: x      !< Exponent.
   character(len=:), allocatable :: text   !< Exponent text.
   character(len=:), allocatable :: digits !< Digits of |x|.

   digits = int_str(int(abs(x), I8P))
   if (len(digits) < 2) digits = '0'//digits
   if (x < 0_I4P) then
      text = letter//'-'//digits
   else
      text = letter//'+'//digits
   endif
   endfunction exp_text

   pure function strip_zeros(text) result(stripped)
   !< Remove trailing zeros of a fraction, and the point if nothing remains after it.
   character(len=*), intent(in)  :: text     !< Number without exponent.
   character(len=:), allocatable :: stripped !< Result.

   stripped = text
   if (index(stripped, '.') == 0) return
   do while (stripped(len(stripped):len(stripped)) == '0')
      stripped = stripped(1:len(stripped) - 1)
   enddo
   if (stripped(len(stripped):len(stripped)) == '.') stripped = stripped(1:len(stripped) - 1)
   endfunction strip_zeros
   pure subroutine limbs_multiply(limbs, n, f)
   !< `limbs(1:n) *= f` (base 10**9, least significant first; `f` below 2**31), `n` grown with the carry.
   integer(I8P), intent(inout) :: limbs(:) !< Digits.
   integer(I4P), intent(inout) :: n        !< Limbs in use.
   integer(I8P), intent(in)    :: f        !< Factor.
   integer(I8P)                :: carry    !< Carry.
   integer(I8P)                :: p        !< Partial product.
   integer(I4P)                :: j        !< Counter.

   carry = 0_I8P
   do j = 1_I4P, n
      p = limbs(j) * f + carry
      limbs(j) = modulo(p, LIMB)
      carry = p / LIMB
   enddo
   do while (carry > 0_I8P)
      n = n + 1_I4P
      limbs(n) = modulo(carry, LIMB)
      carry = carry / LIMB
   enddo
   endsubroutine limbs_multiply

   pure function pad(sign, body, flags, width, zeros) result(text)
   !< `sign` and `body` padded to `width` as printf: left justified with `-`, zero filled after the sign with `0` (when
   !< `zeros` allows it), else right justified with blanks.
   character(len=*), intent(in)  :: sign  !< Sign or prefix.
   character(len=*), intent(in)  :: body  !< Body.
   character(len=*), intent(in)  :: flags !< Flags.
   integer(I4P),     intent(in)  :: width !< Field width.
   logical,          intent(in)  :: zeros !< `0` flag allowed.
   character(len=:), allocatable :: text  !< Result.
   integer(I4P)                  :: gap   !< Padding.

   gap = width - len(sign, kind=I4P) - len(body, kind=I4P)
   if (gap <= 0_I4P) then
      text = sign//body
   elseif (index(flags, '-') > 0) then
      text = sign//body//repeat(' ', gap)
   elseif (index(flags, '0') > 0 .and. zeros) then
      text = sign//repeat('0', gap)//body
   else
      text = repeat(' ', gap)//sign//body
   endif
   endfunction pad

   pure function radix_digits(u, bits, symbols) result(text)
   !< Digits of `u` read as an unsigned 64-bit integer, `bits` per digit (3 octal, 4 hexadecimal).
   integer(I8P),     intent(in)  :: u       !< Value (bits).
   integer(I4P),     intent(in)  :: bits    !< Bits per digit.
   character(len=*), intent(in)  :: symbols !< Digit symbols.
   character(len=:), allocatable :: text    !< Digits.
   integer(I8P)                  :: w       !< Remaining bits.
   integer(I4P)                  :: d       !< Digit.

   text = ''
   w = u
   do
      d = int(iand(w, 2_I8P**bits - 1_I8P), I4P)
      text = symbols(d + 1:d + 1)//text
      w = ishft(w, -bits)
      if (w == 0_I8P) exit
   enddo
   endfunction radix_digits

   pure function unsigned_decimal(u) result(text)
   !< Decimal digits of `u` read as an unsigned 64-bit integer.
   integer(I8P), intent(in)      :: u     !< Value (bits).
   character(len=:), allocatable :: text  !< Digits.
   integer(I8P)                  :: limbs(4) !< Base 10**9 digits.
   integer(I4P)                  :: n     !< Limbs in use.
   integer(I4P)                  :: j     !< Counter.
   character(len=9)              :: chunk !< One limb.

   if (u >= 0_I8P) then
      text = int_str(u)
      return
   endif
   ! u = hi * 2**32 + lo
   limbs = 0_I8P
   limbs(1) = modulo(ishft(u, -32), LIMB)
   limbs(2) = ishft(u, -32) / LIMB
   n = 2_I4P
   call limbs_multiply(limbs, n, 2_I8P**16)
   call limbs_multiply(limbs, n, 2_I8P**16)
   limbs(1) = limbs(1) + iand(u, 4294967295_I8P)
   do j = 1_I4P, n - 1_I4P
      limbs(j + 1) = limbs(j + 1) + limbs(j) / LIMB
      limbs(j) = modulo(limbs(j), LIMB)
   enddo
   do while (n > 1_I4P .and. limbs(n) == 0_I8P)
      n = n - 1_I4P
   enddo
   text = int_str(limbs(n))
   do j = n - 1_I4P, 1_I4P, -1_I4P
      write(chunk, '(I9.9)') limbs(j)
      text = text//chunk
   enddo
   endfunction unsigned_decimal

   pure function upper_case(text) result(upper)
   !< `text` in upper case (ASCII).
   character(len=*), intent(in) :: text  !< Text.
   character(len=len(text))     :: upper !< Upper case text.
   integer(I4P)                 :: j     !< Counter.

   upper = text
   do j = 1_I4P, len(text, kind=I4P)
      if (text(j:j) >= 'a' .and. text(j:j) <= 'z') upper(j:j) = achar(iachar(text(j:j)) - 32)
   enddo
   endfunction upper_case

   pure function dms_label(format, value) result(label)
   !< The label of `value` in degrees by a geographic `format`, gnuplot's gstrdms (`set xtics geographic`): `%D`
   !< whole degrees, `%d` degrees (as `%f`, with its width and precision), `%M` whole minutes, `%m` minutes, `%S` whole
   !< seconds, `%s` seconds, `%E` E or W, `%N` N or S (blank at 0) instead of the sign; the value is first brought
   !< within +-180, the minus sign on the first of degrees, minutes and seconds written. A format with none of them is
   !< a plain C format of the value.
   character(len=*), intent(in)  :: format !< Format.
   real(R8P),        intent(in)  :: value  !< Value [degrees].
   character(len=:), allocatable :: label  !< Label.
   real(R8P)                     :: v      !< Value within +-180.
   real(R8P)                     :: d(3)   !< Degrees, minutes, seconds (fractional).
   real(R8P)                     :: whole(3) !< Whole degrees, minutes, seconds.
   character(len=1)              :: compass !< E, W, N, S or blank.
   character(len=:), allocatable :: flags  !< Conversion flags.
   integer(I4P)                  :: width  !< Field width.
   integer(I4P)                  :: prec   !< Precision.
   integer(I4P)                  :: k      !< Character counter.
   integer(I4P)                  :: c      !< Conversion character position.
   integer(I4P)                  :: first  !< The first of degrees (1), minutes (2), seconds (3) written, 0 none.
   logical                       :: signed !< No compass: the sign written.
   character(len=1)              :: t      !< Conversion character.
   real(R8P)                     :: q      !< A quantity written.

   v = value
   if (v > 180.0_R8P) v = v - 360.0_R8P
   if (v < -180.0_R8P) v = v + 360.0_R8P
   d(1) = abs(v)
   whole(1) = real(floor(d(1)), R8P)
   d(2) = (d(1) - whole(1)) * 60.0_R8P
   whole(2) = real(floor(d(2)), R8P)
   d(3) = (d(1) - whole(1)) * 3600.0_R8P - whole(2) * 60.0_R8P
   whole(3) = real(floor(d(3)), R8P)
   ! the first quantity written and whether a compass replaces the sign
   first = 0_I4P
   signed = .true.
   compass = ' '
   do k = 1_I4P, len(format, kind=I4P) - 1_I4P
      if (format(k:k) /= '%') cycle
      c = k + 1_I4P
      do while (c < len(format, kind=I4P))
         if (index('DdMmSsEN%', format(c:c)) > 0) exit
         c = c + 1_I4P
      enddo
      select case (format(c:c))
      case ('D', 'd')
         if (first == 0_I4P .or. first > 1_I4P) first = 1_I4P
      case ('M', 'm')
         if (first == 0_I4P .or. first > 2_I4P) first = 2_I4P
      case ('S', 's')
         if (first == 0_I4P) first = 3_I4P
      case ('E')
         signed = .false.
         if (v /= 0.0_R8P) compass = merge('W', 'E', v < 0.0_R8P)
      case ('N')
         signed = .false.
         if (v /= 0.0_R8P) compass = merge('S', 'N', v < 0.0_R8P)
      endselect
   enddo
   if (first == 0_I4P) then
      ! no degrees, minutes nor seconds: a plain C format of the value (gnuplot's snprintf)
      block
         character(len=:), allocatable :: prefix !< Text before.
         character(len=:), allocatable :: suffix !< Text after.
         character(len=:), allocatable :: msg    !< Problem.

         call split_format(format, prefix, flags, width, prec, t, suffix, msg)
         if (len(msg) > 0 .or. index('fFeEgG', t) == 0) then
            label = format
         else
            label = prefix//c_real(flags, width, prec, t, value)//suffix
         endif
      endblock
      return
   endif
   label = ''
   k = 1_I4P
   do while (k <= len(format, kind=I4P))
      if (format(k:k) /= '%' .or. k == len(format, kind=I4P)) then
         label = label//format(k:k)
         k = k + 1_I4P
         cycle
      endif
      if (format(k + 1_I4P:k + 1_I4P) == '%') then
         label = label//'%'
         k = k + 2_I4P
         cycle
      endif
      ! %[flags][width][.precision]conversion
      c = k + 1_I4P
      flags = ''
      do while (c <= len(format, kind=I4P))
         if (index('-+ #0', format(c:c)) == 0) exit
         flags = flags//format(c:c)
         c = c + 1_I4P
      enddo
      width = 0_I4P
      do while (c <= len(format, kind=I4P))
         if (index('0123456789', format(c:c)) == 0) exit
         width = width * 10_I4P + int(index('0123456789', format(c:c)) - 1, I4P)
         c = c + 1_I4P
      enddo
      prec = -1_I4P
      if (c <= len(format, kind=I4P)) then
         if (format(c:c) == '.') then
            prec = 0_I4P
            c = c + 1_I4P
            do while (c <= len(format, kind=I4P))
               if (index('0123456789', format(c:c)) == 0) exit
               prec = prec * 10_I4P + int(index('0123456789', format(c:c)) - 1, I4P)
               c = c + 1_I4P
            enddo
         endif
      endif
      if (c > len(format, kind=I4P)) then
         label = label//format(k:)
         exit
      endif
      t = format(c:c)
      select case (t)
      case ('D', 'M', 'S', 'd', 'm', 's')
         select case (t)
         case ('D')
            q = whole(1)
         case ('M')
            q = whole(2)
         case ('S')
            q = whole(3)
         case ('d')
            q = d(1)
         case ('m')
            q = d(2)
         case default
            q = d(3)
         endselect
         if (v < 0.0_R8P .and. signed .and. index('DdMmSs', t) > 0 .and. (index('DdMmSs', t) + 1) / 2 == first) q = -q
         label = label//c_real(flags, width, prec, merge('g', 'f', index('DMS', t) > 0), q)
      case ('E', 'N')
         label = label//c_string(flags, width, -1_I4P, compass)
      case default
         label = label//format(k:c)
      endselect
      k = c + 1_I4P
   enddo
   endfunction dms_label
endmodule foresight_format
