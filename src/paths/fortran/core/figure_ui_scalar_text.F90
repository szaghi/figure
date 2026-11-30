!< figure_ui_scalar_text, text to numbers as the C library reads them: `strtod`, `strtof`, `sscanf`'s `%f` and `%d`.
module figure_ui_scalar_text
!< figure_ui_scalar_text, text to numbers as the C library reads them: `strtod`, `strtof`, `sscanf`'s `%f` and `%d`.
!<
!< szaghi/figure#15 P19, Implementation B of the core. Dear ImGui reads a number back from text in two places, both
!< through the C library: `RoundScalarWithFormatT` prints a value with the widget's format and reads it back with
!< `ImAtof` (`atof`, that is `strtod`); `DataTypeApplyFromText` (Ctrl+Click on a drag or a slider, `InputScalar`)
!< reads the user's text with `sscanf` and the format `%f` (a float), `%lf` (a double) or the widget's integer format
!< sanitized (`%d`, `%lld`, `%i`, `%u`, ...). This module gives, in Fortran, one fixed result for every text: `strtod`
!< and `strtof` as glibc's (bit for bit; the same in every glibc version checked, 2.39 to 2.43), `sscanf` as ISO C
!< specifies it, which is glibc's since 2.43 and not before (see the scanner's rule below):
!<
!< - `ui_strtod`, `ui_strtof`: the value and the characters read, as `strtod` and `strtof`: leading white space, a
!<   sign, then `inf`/`infinity`, `nan`/`nan(chars)` (a number in the parentheses is the payload, as glibc's
!<   `__strtod_nan`), a hexadecimal number (`0x`, digits, a point, a binary exponent `p`) or a decimal one (digits, a
!<   point, an exponent `e`); an exponent without digits is not read. The value is the correctly rounded one (half to
!<   even), `strtof` rounding the decimal to a float directly (not through a double: the two differ on some decimals);
!<   overflow gives infinity, underflow a subnormal or zero.
!< - `ui_scan_real32`, `ui_scan_real64`: `sscanf(text, "%f")` and `sscanf(text, "%lf")`; `ui_scan_integer`: `sscanf`
!<   of one integer conversion (`%d`, `%i`, `%u`, `%x`, `%o`, with a length modifier), the 64-bit value glibc's
!<   `strtol`/`strtoul` give (saturated on overflow, an unsigned one negated modulo 2**64: C leaves an unrepresentable
!<   result undefined) and the bytes the conversion stores (4 for `int`, 8 for `l`, `ll`, `j`, `z`, `t`, `q`, 2 for `h`,
!<   1 for `hh`). `%i` reads the prefixes `0x`, `0` and C23's `0b` (Dear ImGui, C++ with `_GNU_SOURCE`, calls glibc's
!<   `__isoc23_sscanf`).
!<
!< The scanner's rule is ISO C's (C23 7.23.6.2, `fscanf`): after white space, the input item is the longest prefix of
!< the text that is, or is a prefix of, a matching input sequence (the subject sequence of `strtod`, of `strtol` or
!< `strtoul` with the conversion's base); the conversion fails (a matching failure: the value is not stored) unless the
!< item is itself a matching sequence, and its value is then `strtod`'s, `strtof`'s, `strtol`'s or `strtoul`'s of the
!< item (a NaN keeps the payload of its n-char-sequence, as `strtod`). The standard's own example: `100ergs` fails
!< `%f`, its item `100e` being only a prefix of a number. So `1e`, `1e+`, `0x1p`, `0x1p-` (an exponent without
!< digits), `0x.` (a hexadecimal prefix and a point only), `nan(`, `nan(1 2)`, `nan(-)` (an unclosed n-char-sequence)
!< fail `%f`; `0x` and `0x.8` fail `%x` and `%i`, `0b` and `0b2` fail `%i`. glibc followed the rule in steps
!< (sourceware bugs 30647 and 12701): before 2.41 its scanner read `nan(...)` as `nan` (the payload dropped, the rest
!< left unread), before 2.42 it read an exponent without digits as none, a bare `0x` or `0b` of `%x`/`%i` as 0, and
!< before 2.43 `0x.` as 0. Each of these inputs read the old way is a shorter prefix of the item, the rest of the text
!< left unread, with the value `strtod` (or `strtol`) gives the whole text: what figure_test_ui_scalar's
!< libc-dependent classes are.
!<
!< The text is a Fortran string read up to its end or its first NUL (as C reads a zero-terminated string). The exact
!< conversion works on big integers (base 2**32 limbs in `int64`, fixed arrays): the decimal `D 10**E` (at most 800
!< significant digits kept, a sticky digit for the rest) or the hexadecimal `H 2**B` is divided into the 53-bit (or
!< 24-bit) quotient and its remainder, which decides the rounding. The result is assembled from its bits, so a
!< subnormal result is right also where the compiler flushes subnormal arithmetic to zero. No allocation.
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64

implicit none
private
public :: ui_strtod, ui_strtof, ui_scan_real32, ui_scan_real64, ui_scan_integer

integer(int32), parameter :: NL = 200_int32                !< Limbs of a big integer (6400 bits; 3800 used at most).
integer(int64), parameter :: BASE = 4294967296_int64       !< 2**32: a limb's base.
integer(int64), parameter :: M32 = 4294967295_int64        !< 2**32 - 1.
integer(int32), parameter :: MAX_DIGITS = 800_int32        !< Significant decimal digits kept (a sticky one past them).
integer(int32), parameter :: MAX_HEX = 200_int32           !< Significant hexadecimal digits kept.
integer(int32), parameter :: EXP_CAP = 100000_int32        !< An exponent read saturates here.
! the two formats: precision (bits with the hidden one), largest and smallest normal exponents (the largest is the bias)
integer(int32), parameter :: P64 = 53_int32, EMAX64 = 1023_int32, EMIN64 = -1022_int32 !< A double.
integer(int32), parameter :: P32 = 24_int32, EMAX32 = 127_int32, EMIN32 = -126_int32   !< A float.

contains
   ! the public procedures

   pure subroutine ui_strtod(text, value, used)
   !< `strtod(text, &end)`: the double read and the characters read (`end - text`; 0 if no number, the value then 0).
   character(len=*), intent(in)  :: text  !< Text.
   real(real64),     intent(out) :: value !< Value.
   integer(int32),   intent(out) :: used  !< Characters read (white space included), 0 if none.
   integer(int64)                :: bits  !< The value's bits.

   call strto(text, .true., bits, used)
   value = transfer(bits, value)
   endsubroutine ui_strtod

   pure subroutine ui_strtof(text, value, used)
   !< `strtof(text, &end)`: the float read (rounded once, from the decimal) and the characters read.
   character(len=*), intent(in)  :: text  !< Text.
   real(real32),     intent(out) :: value !< Value.
   integer(int32),   intent(out) :: used  !< Characters read (white space included), 0 if none.
   integer(int64)                :: bits  !< The value's bits (the low 32).

   call strto(text, .false., bits, used)
   value = transfer(int(bits, int32), value)
   endsubroutine ui_strtof

   pure subroutine ui_scan_real64(text, value, ok)
   !< `sscanf(text, "%lf", &value) == 1`: `value` untouched when `ok` is false.
   character(len=*), intent(in)    :: text  !< Text.
   real(real64),     intent(inout) :: value !< Value read.
   logical,          intent(out)   :: ok    !< A number read.
   integer(int64)                  :: bits  !< The value's bits.

   call scan_real(text, .true., bits, ok)
   if (ok) value = transfer(bits, value)
   endsubroutine ui_scan_real64

   pure subroutine ui_scan_real32(text, value, ok)
   !< `sscanf(text, "%f", &value) == 1`: `value` untouched when `ok` is false.
   character(len=*), intent(in)    :: text  !< Text.
   real(real32),     intent(inout) :: value !< Value read.
   logical,          intent(out)   :: ok    !< A number read.
   integer(int64)                  :: bits  !< The value's bits (the low 32).

   call scan_real(text, .false., bits, ok)
   if (ok) value = transfer(int(bits, int32), value)
   endsubroutine ui_scan_real32

   pure subroutine ui_scan_integer(text, format, value, nbytes, ok)
   !< `sscanf(text, format, &v)` of one integer conversion: `format` is `%`, a length modifier and `d`, `i`, `u`, `x`,
   !< `X` or `o` (what `ImParseFormatSanitizeForScanning` leaves); anything else is a conversion glibc refuses or one
   !< that is not an integer: `ok` false. `value` is the 64-bit result of glibc's `strtol` (`d`, `i`) or `strtoul`
   !< (`u`, `x`, `o`), `nbytes` how many of its low bytes the conversion stores.
   character(len=*), intent(in)  :: text   !< Text.
   character(len=*), intent(in)  :: format !< The conversion.
   integer(int64),   intent(out) :: value  !< Value (its bits, two's complement).
   integer(int32),   intent(out) :: nbytes !< Bytes stored: 1, 2, 4 or 8.
   logical,          intent(out) :: ok     !< A number read and stored.
   integer(int32)                :: i      !< Position in the format.
   integer(int32)                :: m      !< Format length.
   character(len=1)              :: conv   !< The conversion.

   value = 0_int64
   nbytes = 4_int32
   ok = .false.
   m = len(format, kind=int32)
   if (m < 2_int32) return
   if (format(1:1) /= '%') return
   i = 2_int32
   do while (i <= m) ! the length modifiers
      select case (format(i:i))
      case ('h')
         if (nbytes == 2_int32) then
            nbytes = 1_int32
         else
            nbytes = 2_int32
         endif
      case ('l', 'j', 'z', 't', 'q', 'L')
         nbytes = 8_int32
      case default
         exit
      endselect
      i = i + 1_int32
   enddo
   if (i /= m) return ! no conversion, or characters after it
   conv = format(m:m)
   select case (conv)
   case ('d', 'i', 'u', 'x', 'X', 'o')
      call scan_integer(text, conv, value, ok)
   case default
      ok = .false.
   endselect
   endsubroutine ui_scan_integer

   ! reading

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

   pure function is_space(c) result(yes)
   !< C's `isspace` in the C locale.
   character(len=1), intent(in) :: c   !< Character.
   logical                      :: yes !< Blank, tab, newline, vertical tab, form feed or carriage return.

   yes = c == ' ' .or. (iachar(c) >= 9 .and. iachar(c) <= 13)
   endfunction is_space

   pure function digit_of(c, radix) result(d)
   !< The value of a digit in a radix (2 to 16), -1 if not a digit of it.
   character(len=1), intent(in) :: c     !< Character.
   integer(int32),   intent(in) :: radix !< Radix.
   integer(int32)               :: d     !< Value, or -1.
   integer(int32)               :: k     !< Character code.

   k = iachar(c)
   if (k >= 48 .and. k <= 57) then
      d = k - 48_int32
   elseif (k >= 97 .and. k <= 102) then
      d = k - 87_int32
   elseif (k >= 65 .and. k <= 70) then
      d = k - 55_int32
   else
      d = -1_int32
   endif
   if (d >= radix) d = -1_int32
   endfunction digit_of

   pure function lower(c) result(l)
   !< A letter in lower case (other characters as they are).
   character(len=1), intent(in) :: c !< Character.
   character(len=1)             :: l !< Lower case.

   l = c
   if (iachar(c) >= 65 .and. iachar(c) <= 90) l = achar(iachar(c) + 32)
   endfunction lower

   pure function matches(text, n, i, word) result(yes)
   !< `text(i:)` starts with `word` (lower case), ignoring the case, within its first `n` characters.
   character(len=*), intent(in) :: text !< Text.
   integer(int32),   intent(in) :: n    !< Its length.
   integer(int32),   intent(in) :: i    !< Position.
   character(len=*), intent(in) :: word !< Word, lower case.
   logical                      :: yes  !< It matches.
   integer(int32)               :: k    !< Counter.

   yes = .false.
   if (i + len(word, kind=int32) - 1_int32 > n) return
   do k = 1_int32, len(word, kind=int32)
      if (lower(text(i + k - 1_int32:i + k - 1_int32)) /= word(k:k)) return
   enddo
   yes = .true.
   endfunction matches

   pure subroutine strto(text, double, bits, used)
   !< `strtod` (`double`) or `strtof` of `text`: the bits of the value (a float's in the low 32) and the characters
   !< read.
   character(len=*), intent(in)  :: text    !< Text.
   logical,          intent(in)  :: double  !< A double (else a float).
   integer(int64),   intent(out) :: bits    !< The value's bits.
   integer(int32),   intent(out) :: used    !< Characters read, 0 if none.
   integer(int32)                :: n, i, j !< Length, positions.
   logical                       :: neg     !< A minus sign.
   integer(int64)                :: payload !< A NaN's payload.
   logical                       :: pay_ok  !< The payload read to the parenthesis.

   bits = 0_int64
   used = 0_int32
   n = text_end(text)
   i = 1_int32
   do while (i <= n)
      if (.not. is_space(text(i:i))) exit
      i = i + 1_int32
   enddo
   neg = .false.
   if (i <= n) then
      if (text(i:i) == '-' .or. text(i:i) == '+') then
         neg = text(i:i) == '-'
         i = i + 1_int32
      endif
   endif
   if (i > n) return
   if (matches(text, n, i, 'inf')) then
      used = i + 2_int32
      if (matches(text, n, i + 3_int32, 'inity')) used = i + 7_int32
      bits = special_bits(double, neg, .false., 0_int64)
      return
   endif
   if (matches(text, n, i, 'nan')) then
      used = i + 2_int32
      payload = -1_int64
      if (i + 3_int32 <= n) then
         if (text(i + 3_int32:i + 3_int32) == '(') then
            j = i + 4_int32
            do while (j <= n)
               if (.not. (digit_of(text(j:j), 10_int32) >= 0_int32 .or. text(j:j) == '_' .or. &
                          (iachar(lower(text(j:j))) >= 97 .and. iachar(lower(text(j:j))) <= 122))) exit
               j = j + 1_int32
            enddo
            if (j <= n) then
               if (text(j:j) == ')') then
                  used = j
                  call nan_payload(text(i + 4_int32:j - 1_int32), payload, pay_ok)
                  if (.not. pay_ok) payload = -1_int64
               endif
            endif
         endif
      endif
      bits = special_bits(double, neg, .true., payload)
      return
   endif
   if (text(i:i) == '0' .and. i + 1_int32 < n) then
      if (lower(text(i + 1_int32:i + 1_int32)) == 'x') then
         j = i + 2_int32
         if (digit_of(text(j:j), 16_int32) >= 0_int32) then
            call read_hex(text, n, j, double, neg, bits, used)
            return
         elseif (text(j:j) == '.' .and. j < n) then
            if (digit_of(text(j + 1_int32:j + 1_int32), 16_int32) >= 0_int32) then
               call read_hex(text, n, j, double, neg, bits, used)
               return
            endif
         endif
      endif
   endif
   call read_decimal(text, n, i, double, neg, bits, used)
   endsubroutine strto

   pure subroutine scan_real(text, double, bits, ok)
   !< `sscanf` of `%lf` (`double`) or `%f`, ISO C's rule (the module's notes): the input item read, `ok` if it is a
   !< matching sequence, its value then `strtod`'s or `strtof`'s.
   character(len=*), intent(in)  :: text     !< Text.
   logical,          intent(in)  :: double   !< `%lf` (else `%f`).
   integer(int64),   intent(out) :: bits     !< The value's bits.
   logical,          intent(out) :: ok       !< A number read.
   integer(int32)                :: n, i     !< Length, position.
   integer(int32)                :: last     !< The input item's last character.
   integer(int32)                :: used     !< Characters read by `strtod`.
   logical                       :: complete !< The input item is a matching sequence.

   bits = 0_int64
   ok = .false.
   n = text_end(text)
   i = 1_int32
   do while (i <= n)
      if (.not. is_space(text(i:i))) exit
      i = i + 1_int32
   enddo
   if (i > n) return
   call real_item(text, n, i, last, complete)
   if (.not. complete) return
   call strto(text(1:last), double, bits, used) ! (a matching sequence is the subject sequence strtod reads whole)
   ok = used == last
   if (.not. ok) bits = 0_int64
   endsubroutine scan_real

   pure subroutine real_item(text, n, i0, last, complete)
   !< The input item of `%f` starting at `i0` (past the white space): `text(i0:last)`, the longest prefix of
   !< `text(i0:n)` that is, or is a prefix of, a subject sequence of `strtod` (a sign, then `inf`, `infinity`, `nan`,
   !< `nan(n-char-sequence)`, a decimal or a hexadecimal number with an optional exponent), and whether it is one.
   character(len=*), intent(in)  :: text     !< Text.
   integer(int32),   intent(in)  :: n        !< Its length.
   integer(int32),   intent(in)  :: i0       !< The item's first character.
   integer(int32),   intent(out) :: last     !< The item's last character (`i0 - 1`: an empty item).
   logical,          intent(out) :: complete !< The item is a matching sequence.
   character(len=*), parameter   :: INFINITY = 'infinity' !< The longest word.
   character(len=*), parameter   :: NAN_WORD = 'nan'      !< The NaN's word.
   integer(int32)                :: j, k     !< Positions.
   integer(int32)                :: radix    !< 10, or 16 after `0x`.
   integer(int32)                :: digits   !< Digits read.
   logical                       :: point    !< A point read.
   character(len=1)              :: c        !< A character, lower case.

   complete = .false.
   j = i0
   if (text(j:j) == '-' .or. text(j:j) == '+') j = j + 1_int32
   last = j - 1_int32
   if (j > n) return
   select case (lower(text(j:j)))
   case ('i') ! inf, infinity: the longest prefix of `infinity`, complete at 3 or 8 characters
      k = 0_int32
      do while (k < 8_int32 .and. j + k <= n)
         if (lower(text(j + k:j + k)) /= INFINITY(k + 1_int32:k + 1_int32)) exit
         k = k + 1_int32
      enddo
      last = j + k - 1_int32
      complete = k == 3_int32 .or. k == 8_int32
   case ('n') ! nan, nan(n-char-sequence): an unclosed sequence is a prefix only
      k = 0_int32
      do while (k < 3_int32 .and. j + k <= n)
         if (lower(text(j + k:j + k)) /= NAN_WORD(k + 1_int32:k + 1_int32)) exit
         k = k + 1_int32
      enddo
      last = j + k - 1_int32
      if (k < 3_int32) return
      complete = .true.
      if (j + 3_int32 > n) return
      if (text(j + 3_int32:j + 3_int32) /= '(') return
      complete = .false.
      k = j + 4_int32
      do while (k <= n) ! the n-chars: digits, Latin letters, underscores
         c = lower(text(k:k))
         if (.not. (digit_of(c, 10_int32) >= 0_int32 .or. c == '_' .or. (c >= 'a' .and. c <= 'z'))) exit
         k = k + 1_int32
      enddo
      last = k - 1_int32
      if (k <= n) then
         if (text(k:k) == ')') then
            last = k
            complete = .true.
         endif
      endif
   case default ! a decimal number, or a hexadecimal one after `0x`: digits with one point, at least one digit
      radix = 10_int32
      k = j
      if (text(j:j) == '0' .and. j < n) then
         if (lower(text(j + 1_int32:j + 1_int32)) == 'x') then
            radix = 16_int32
            k = j + 2_int32
         endif
      endif
      digits = 0_int32
      point = .false.
      do while (k <= n)
         if (digit_of(text(k:k), radix) >= 0_int32) then
            digits = digits + 1_int32
         elseif (text(k:k) == '.' .and. .not. point) then
            point = .true.
         else
            exit
         endif
         k = k + 1_int32
      enddo
      last = k - 1_int32
      if (digits == 0_int32) return ! a sign, a point, `0x`, `0x.`: a prefix only
      complete = .true.
      if (k > n) return
      if (lower(text(k:k)) /= merge('p', 'e', radix == 16_int32)) return
      k = k + 1_int32 ! the exponent: its marker, a sign, at least one decimal digit
      if (k <= n) then
         if (text(k:k) == '+' .or. text(k:k) == '-') k = k + 1_int32
      endif
      digits = 0_int32
      do while (k <= n)
         if (digit_of(text(k:k), 10_int32) < 0_int32) exit
         digits = digits + 1_int32
         k = k + 1_int32
      enddo
      last = k - 1_int32
      complete = digits > 0_int32
   endselect
   endsubroutine real_item

   pure subroutine scan_integer(text, conv, value, ok)
   !< The scanner of one integer (`d`, `i`, `u`, `x`, `X`, `o`), ISO C's rule (the module's notes): a prefix `0x`
   !< (`%x`, `%i`) or `0b` (`%i`) without a digit after it is no number; `strtol`/`strtoul` of the digits read.
   character(len=*), intent(in)  :: text  !< Text.
   character(len=1), intent(in)  :: conv  !< Conversion.
   integer(int64),   intent(out) :: value !< Value (two's complement bits).
   logical,          intent(out) :: ok    !< A number read.
   integer(int32)                :: n, i  !< Length, position.
   integer(int32)                :: radix !< Radix.
   integer(int32)                :: d     !< A digit.
   integer(int64)                :: hi, lo !< The magnitude, 32 bits each (unsigned 64 bits).
   logical                       :: neg   !< A minus sign.
   logical                       :: over  !< The magnitude past 2**64 - 1.
   logical                       :: any_digit !< A digit read (after the prefix, if any).

   value = 0_int64
   ok = .false.
   n = text_end(text)
   i = 1_int32
   do while (i <= n)
      if (.not. is_space(text(i:i))) exit
      i = i + 1_int32
   enddo
   neg = .false.
   if (i <= n) then
      if (text(i:i) == '-' .or. text(i:i) == '+') then
         neg = text(i:i) == '-'
         i = i + 1_int32
      endif
   endif
   if (i > n) return
   any_digit = .false.
   select case (conv)
   case ('d', 'u')
      radix = 10_int32
   case ('o')
      radix = 8_int32
   case ('x', 'X')
      radix = 16_int32
      if (text(i:i) == '0' .and. i < n) then
         if (lower(text(i + 1_int32:i + 1_int32)) == 'x') i = i + 2_int32
      endif
   case default ! 'i': the radix from the prefix (C23's `0b` too: Dear ImGui calls glibc's `__isoc23_sscanf`)
      radix = 10_int32
      if (text(i:i) == '0') then
         radix = 8_int32
         if (i < n) then
            if (lower(text(i + 1_int32:i + 1_int32)) == 'x') then
               radix = 16_int32
               i = i + 2_int32
            elseif (lower(text(i + 1_int32:i + 1_int32)) == 'b') then
               radix = 2_int32
               i = i + 2_int32
            endif
         endif
      endif
   endselect
   hi = 0_int64
   lo = 0_int64
   over = .false.
   do while (i <= n)
      d = digit_of(text(i:i), radix)
      if (d < 0_int32) exit
      any_digit = .true.
      lo = lo * radix + d
      hi = hi * radix + ishft(lo, -32)
      lo = iand(lo, M32)
      if (hi > M32) then
         over = .true.
         hi = iand(hi, M32)
      endif
      i = i + 1_int32
   enddo
   if (.not. any_digit) return
   ok = .true.
   select case (conv)
   case ('d', 'i') ! strtol: saturated to the long range
      if (over .or. hi > 2147483648_int64 .or. (hi == 2147483648_int64 .and. (lo > 0_int64 .or. .not. neg))) then
         if (neg) then
            value = -huge(value) - 1_int64
         else
            value = huge(value)
         endif
      else
         value = ior(ishft(hi, 32), lo)
         if (neg .and. value /= -huge(value) - 1_int64) value = -value ! (-2**63 is its own negation)
      endif
   case default ! strtoul: saturated to 2**64 - 1, then negated modulo 2**64
      if (over) then
         value = -1_int64
      else
         value = ior(ishft(hi, 32), lo)
         if (neg .and. value /= -huge(value) - 1_int64) value = -value ! modulo 2**64
      endif
   endselect
   endsubroutine scan_integer

   pure subroutine nan_payload(chars, payload, ok)
   !< The payload in `nan(chars)`: `strtoull(chars, &end, 0)`, `ok` if it read every character.
   character(len=*), intent(in)  :: chars   !< The characters between the parentheses.
   integer(int64),   intent(out) :: payload !< Value (modulo 2**64; saturated as `strtoull`).
   logical,          intent(out) :: ok      !< All characters read.
   integer(int32)                :: n, i    !< Length, position.
   integer(int32)                :: radix   !< Radix.
   integer(int32)                :: d       !< A digit.
   integer(int64)                :: hi, lo  !< The magnitude, 32 bits each.
   logical                       :: over    !< Past 2**64 - 1.

   payload = 0_int64
   n = len(chars, kind=int32)
   ok = n == 0_int32
   if (ok) return
   i = 1_int32
   radix = 10_int32
   if (chars(1:1) == '0') then
      radix = 8_int32
      if (n >= 3_int32) then
         if (lower(chars(2:2)) == 'x' .and. digit_of(chars(3:3), 16_int32) >= 0_int32) then
            radix = 16_int32
            i = 3_int32
         endif
      endif
   endif
   hi = 0_int64
   lo = 0_int64
   over = .false.
   do while (i <= n)
      d = digit_of(chars(i:i), radix)
      if (d < 0_int32) exit
      lo = lo * radix + d
      hi = hi * radix + ishft(lo, -32)
      lo = iand(lo, M32)
      if (hi > M32) then
         over = .true.
         hi = iand(hi, M32)
      endif
      i = i + 1_int32
   enddo
   ok = i > n
   payload = ior(ishft(hi, 32), lo)
   if (over) payload = -1_int64
   endsubroutine nan_payload

   pure function special_bits(double, neg, nan, payload) result(bits)
   !< The bits of an infinity or a quiet NaN (with a payload: -1 for none) of a double or a float.
   logical,        intent(in) :: double  !< A double (else a float).
   logical,        intent(in) :: neg     !< Negative.
   logical,        intent(in) :: nan     !< A NaN (else infinity).
   integer(int64), intent(in) :: payload !< NaN payload, -1 for the default NaN.
   integer(int64)             :: bits    !< Bits.

   if (double) then
      bits = ishft(2047_int64, 52)
      if (nan) then
         bits = ibset(bits, 51)
         if (payload /= -1_int64) bits = ior(bits, iand(payload, ishft(1_int64, 51) - 1_int64))
      endif
      if (neg) bits = ibset(bits, 63)
   else
      bits = ishft(255_int64, 23)
      if (nan) then
         bits = ibset(bits, 22)
         if (payload /= -1_int64) bits = ior(bits, iand(payload, ishft(1_int64, 22) - 1_int64))
      endif
      if (neg) bits = ibset(bits, 31)
      bits = merge(bits - BASE, bits, bits >= 2147483648_int64) ! the int32 bit pattern, sign extended
   endif
   endfunction special_bits

   pure subroutine read_exponent(text, n, i, x, read)
   !< An exponent's `[sign]digits` at `text(i:)`, saturated to +-EXP_CAP; `read` false (and `i` untouched) if no digit.
   character(len=*), intent(in)    :: text !< Text.
   integer(int32),   intent(in)    :: n    !< Its length.
   integer(int32),   intent(inout) :: i    !< Position: past the exponent if read.
   integer(int32),   intent(out)   :: x    !< Exponent.
   logical,          intent(out)   :: read !< Read.
   integer(int32)                  :: j    !< Position.
   logical                         :: neg  !< Negative.

   x = 0_int32
   read = .false.
   j = i
   neg = .false.
   if (j <= n) then
      if (text(j:j) == '-' .or. text(j:j) == '+') then
         neg = text(j:j) == '-'
         j = j + 1_int32
      endif
   endif
   do while (j <= n)
      if (digit_of(text(j:j), 10_int32) < 0_int32) exit
      read = .true.
      x = min(EXP_CAP, 10_int32 * x + digit_of(text(j:j), 10_int32))
      j = j + 1_int32
   enddo
   if (.not. read) return
   if (neg) x = -x
   i = j
   endsubroutine read_exponent

   pure subroutine read_decimal(text, n, i0, double, neg, bits, used)
   !< A decimal number at `text(i0:)` (after the sign): digits, a point, digits (one digit at least), an exponent.
   character(len=*), intent(in)  :: text   !< Text.
   integer(int32),   intent(in)  :: n      !< Its length.
   integer(int32),   intent(in)  :: i0     !< Start of the digits.
   logical,          intent(in)  :: double !< A double (else a float).
   logical,          intent(in)  :: neg    !< Negative.
   integer(int64),   intent(out) :: bits   !< The value's bits.
   integer(int32),   intent(out) :: used   !< Characters read (0 if no digit).
   character(len=MAX_DIGITS + 1) :: dg     !< Significant digits kept (and a sticky one).
   integer(int32)                :: nd     !< Digits kept.
   integer(int32)                :: de     !< Decimal exponent of the last digit kept.
   integer(int32)                :: i, x   !< Position, exponent read.
   logical                       :: point, any_digit, sticky, read !< Seen a point, a digit, a dropped nonzero digit.

   bits = 0_int64
   used = 0_int32
   nd = 0_int32
   de = 0_int32
   point = .false.
   any_digit = .false.
   sticky = .false.
   i = i0
   do while (i <= n)
      if (text(i:i) == '.') then
         if (point) exit
         point = .true.
      elseif (digit_of(text(i:i), 10_int32) >= 0_int32) then
         any_digit = .true.
         if (nd == 0_int32 .and. text(i:i) == '0') then ! a leading zero
            if (point) de = de - 1_int32
         elseif (nd < MAX_DIGITS) then
            nd = nd + 1_int32
            dg(nd:nd) = text(i:i)
            if (point) de = de - 1_int32
         else ! past the digits kept
            if (text(i:i) /= '0') sticky = .true.
            if (.not. point) de = de + 1_int32
         endif
      else
         exit
      endif
      i = i + 1_int32
   enddo
   if (.not. any_digit) return
   if (i <= n) then
      if (lower(text(i:i)) == 'e') then
         i = i + 1_int32
         call read_exponent(text, n, i, x, read)
         if (read) then
            de = de + x
         else
            i = i - 1_int32
         endif
      endif
   endif
   used = i - 1_int32
   if (sticky) then
      nd = nd + 1_int32
      dg(nd:nd) = '1'
      de = de - 1_int32
   endif
   call decimal_bits(dg(1:nd), de, double, neg, bits)
   endsubroutine read_decimal

   pure subroutine read_hex(text, n, i0, double, neg, bits, used)
   !< A hexadecimal number at `text(i0:)` (after `0x`): digits, a point, digits, a binary exponent `p`.
   character(len=*), intent(in)  :: text   !< Text.
   integer(int32),   intent(in)  :: n      !< Its length.
   integer(int32),   intent(in)  :: i0     !< Start of the digits.
   logical,          intent(in)  :: double !< A double (else a float).
   logical,          intent(in)  :: neg    !< Negative.
   integer(int64),   intent(out) :: bits   !< The value's bits.
   integer(int32),   intent(out) :: used   !< Characters read.
   integer(int64)                :: num(NL), den(NL) !< The mantissa, 1.
   integer(int32)                :: nn, ndn !< Their limbs.
   integer(int32)                :: nh     !< Significant digits kept.
   integer(int32)                :: be     !< Binary exponent of the last digit kept.
   integer(int32)                :: i, x   !< Position, exponent read.
   logical                       :: point, sticky, read !< Seen a point, a dropped nonzero digit, an exponent.
   integer(int32)                :: d      !< A digit.

   nn = 0_int32
   nh = 0_int32
   be = 0_int32
   point = .false.
   sticky = .false.
   i = i0
   do while (i <= n)
      if (text(i:i) == '.') then
         if (point) exit
         point = .true.
      else
         d = digit_of(text(i:i), 16_int32)
         if (d < 0_int32) exit
         if (nh == 0_int32 .and. d == 0_int32) then
            if (point) be = be - 4_int32
         elseif (nh < MAX_HEX) then
            nh = nh + 1_int32
            call big_mul_add(num, nn, 16_int64, int(d, int64))
            if (point) be = be - 4_int32
         else
            if (d /= 0_int32) sticky = .true.
            if (.not. point) be = be + 4_int32
         endif
      endif
      i = i + 1_int32
   enddo
   if (i <= n) then
      if (lower(text(i:i)) == 'p') then
         i = i + 1_int32
         call read_exponent(text, n, i, x, read)
         if (read) then
            be = be + x
         else
            i = i - 1_int32
         endif
      endif
   endif
   used = i - 1_int32
   if (sticky) then ! a 1 below every digit kept
      call big_mul_add(num, nn, 2_int64, 1_int64)
      be = be - 1_int32
   endif
   if (nn == 0_int32) then
      bits = zero_bits(double, neg)
      return
   endif
   call big_set(den, ndn, 1_int64)
   call ratio_bits(num, nn, den, ndn, be, double, neg, bits)
   endsubroutine read_hex

   pure subroutine decimal_bits(dg, de, double, neg, bits)
   !< The bits of the correctly rounded `digits * 10**de`.
   character(len=*), intent(in)  :: dg     !< Significant digits (no leading zero), empty for zero.
   integer(int32),   intent(in)  :: de     !< Decimal exponent of the last digit.
   logical,          intent(in)  :: double !< A double (else a float).
   logical,          intent(in)  :: neg    !< Negative.
   integer(int64),   intent(out) :: bits   !< Bits.
   integer(int64)                :: num(NL), den(NL) !< Numerator and denominator.
   integer(int32)                :: nn, ndn !< Their limbs.
   integer(int32)                :: nd, x  !< Digits, decimal magnitude (value in [10**(x-1), 10**x)).
   integer(int32)                :: i, j, k !< Counters.
   integer(int64)                :: chunk  !< Nine digits at most.

   nd = len(dg, kind=int32)
   if (nd == 0_int32) then
      bits = zero_bits(double, neg)
      return
   endif
   x = nd + de
   if ((double .and. x - 1_int32 >= 309_int32) .or. (.not. double .and. x - 1_int32 >= 39_int32)) then
      bits = special_bits(double, neg, .false., 0_int64)
      return
   endif
   if ((double .and. x <= -324_int32) .or. (.not. double .and. x <= -46_int32)) then
      bits = zero_bits(double, neg)
      return
   endif
   nn = 0_int32
   i = 1_int32
   do while (i <= nd) ! nine digits a step
      k = min(9_int32, nd - i + 1_int32)
      chunk = 0_int64
      do j = i, i + k - 1_int32
         chunk = 10_int64 * chunk + (iachar(dg(j:j)) - 48)
      enddo
      call big_mul_add(num, nn, pow10(k), chunk)
      i = i + k
   enddo
   call big_set(den, ndn, 1_int64)
   if (de >= 0_int32) then
      call big_mul_pow10(num, nn, de)
   else
      call big_mul_pow10(den, ndn, -de)
   endif
   call ratio_bits(num, nn, den, ndn, 0_int32, double, neg, bits)
   endsubroutine decimal_bits

   pure function pow10(k) result(p)
   !< 10**k, k in 0..9.
   integer(int32), intent(in) :: k !< Exponent.
   integer(int64)             :: p !< Power.
   integer(int32)             :: j !< Counter.

   p = 1_int64
   do j = 1_int32, k
      p = 10_int64 * p
   enddo
   endfunction pow10

   pure function zero_bits(double, neg) result(bits)
   !< The bits of a signed zero.
   logical, intent(in) :: double !< A double (else a float).
   logical, intent(in) :: neg    !< Negative.
   integer(int64)      :: bits   !< Bits.

   bits = 0_int64
   if (neg) then
      if (double) then
         bits = ibset(bits, 63)
      else
         bits = -2147483648_int64
      endif
   endif
   endfunction zero_bits

   pure subroutine ratio_bits(num, nn, den, ndn, bexp, double, neg, bits)
   !< The bits of `num / den * 2**bexp` (positive) rounded half to even to a double or a float.
   !<
   !< `e = floor(log2(value))` comes from the bit lengths and one comparison; the last bit kept is `2**lsb`,
   !< `lsb = max(e, emin) - (p - 1)`; the quotient `q = floor(value / 2**lsb)` (p bits at most) is the restoring
   !< division of `num 2**(bexp - lsb)` by `den` (one shift the other way when negative), and twice the remainder
   !< against `den` rounds it.
   integer(int64), intent(in)  :: num(NL)  !< Numerator (nonzero).
   integer(int32), intent(in)  :: nn       !< Its limbs.
   integer(int64), intent(in)  :: den(NL)  !< Denominator (nonzero).
   integer(int32), intent(in)  :: ndn      !< Its limbs.
   integer(int32), intent(in)  :: bexp     !< Power of two.
   logical,        intent(in)  :: double   !< A double (else a float).
   logical,        intent(in)  :: neg      !< Negative.
   integer(int64), intent(out) :: bits     !< Bits.
   integer(int64)              :: a(NL), b(NL), bs(NL) !< Work: shifted numerator, denominator, its multiple.
   integer(int32)              :: na, nb, nbs !< Their limbs.
   integer(int32)              :: p, emin, emax !< The format.
   integer(int32)              :: e, lsb, nbits, j, c !< Exponents, quotient bits, counter, comparison.
   integer(int64)              :: q        !< Quotient.

   if (double) then
      p = P64
      emin = EMIN64
      emax = EMAX64
   else
      p = P32
      emin = EMIN32
      emax = EMAX32
   endif
   e = big_bitlen(num, nn) - big_bitlen(den, ndn) + bexp
   if (e - 1_int32 > emax) then
      bits = special_bits(double, neg, .false., 0_int64)
      return
   endif
   if (e < emin - p - 1_int32) then
      bits = zero_bits(double, neg)
      return
   endif
   ! is the value below 2**e: num 2**(bexp - e) < den
   call big_copy(num, nn, a, na)
   call big_copy(den, ndn, b, nb)
   if (bexp - e >= 0_int32) then
      call big_shl(a, na, bexp - e)
   else
      call big_shl(b, nb, e - bexp)
   endif
   if (big_cmp(a, na, b, nb) < 0_int32) e = e - 1_int32
   if (e > emax) then
      bits = special_bits(double, neg, .false., 0_int64)
      return
   endif
   if (e < emin - p) then
      bits = zero_bits(double, neg)
      return
   endif
   lsb = max(e, emin) - (p - 1_int32)
   call big_copy(num, nn, a, na)
   call big_copy(den, ndn, b, nb)
   if (bexp - lsb >= 0_int32) then
      call big_shl(a, na, bexp - lsb)
   else
      call big_shl(b, nb, lsb - bexp)
   endif
   nbits = e - lsb + 1_int32
   q = 0_int64
   if (nbits > 0_int32) then
      call big_copy(b, nb, bs, nbs)
      call big_shl(bs, nbs, nbits - 1_int32)
      do j = nbits - 1_int32, 0_int32, -1_int32
         if (big_cmp(a, na, bs, nbs) >= 0_int32) then
            call big_sub(a, na, bs, nbs)
            q = ibset(q, j)
         endif
         if (j > 0_int32) call big_shr1(bs, nbs)
      enddo
   endif
   call big_shl(a, na, 1_int32)
   c = big_cmp(a, na, b, nb)
   if (c > 0_int32 .or. (c == 0_int32 .and. btest(q, 0))) q = q + 1_int64
   if (q == ishft(1_int64, p)) then
      q = ishft(1_int64, p - 1_int32)
      lsb = lsb + 1_int32
   endif
   if (q >= ishft(1_int64, p - 1_int32)) then ! normal
      if (lsb + p - 1_int32 > emax) then
         bits = special_bits(double, neg, .false., 0_int64)
         return
      endif
      bits = ior(ishft(int(lsb + p - 1_int32 + emax, int64), p - 1_int32), q - ishft(1_int64, p - 1_int32))
   else ! subnormal
      bits = q
   endif
   if (neg) then
      if (double) then
         bits = ibset(bits, 63)
      else
         bits = ibset(bits, 31)
      endif
   endif
   if (.not. double .and. bits >= 2147483648_int64) bits = bits - BASE ! the int32 bit pattern, sign extended
   endsubroutine ratio_bits

   ! big integers: base 2**32 limbs in int64, least significant first; `n` limbs in use, 0 for zero

   pure subroutine big_set(a, n, v)
   !< `a = v`, `0 <= v < 2**32`.
   integer(int64), intent(out) :: a(NL) !< Big integer.
   integer(int32), intent(out) :: n     !< Limbs.
   integer(int64), intent(in)  :: v     !< Value.

   a(1) = v
   n = merge(1_int32, 0_int32, v /= 0_int64)
   endsubroutine big_set

   pure subroutine big_copy(a, na, b, nb)
   !< `b = a`.
   integer(int64), intent(in)  :: a(NL) !< Source.
   integer(int32), intent(in)  :: na    !< Its limbs.
   integer(int64), intent(out) :: b(NL) !< Copy.
   integer(int32), intent(out) :: nb    !< Its limbs.
   integer(int32)              :: i     !< Limb.

   do i = 1_int32, na
      b(i) = a(i)
   enddo
   nb = na
   endsubroutine big_copy

   pure subroutine big_mul_add(a, n, m, add)
   !< `a = a m + add`, `m <= 10**9`, `add < 2**32`.
   integer(int64), intent(inout) :: a(NL) !< Big integer.
   integer(int32), intent(inout) :: n     !< Limbs.
   integer(int64), intent(in)    :: m     !< Factor.
   integer(int64), intent(in)    :: add   !< Addend.
   integer(int64)                :: carry, t !< Carry, product.
   integer(int32)                :: i     !< Limb.

   carry = add
   do i = 1_int32, n
      t = a(i) * m + carry
      a(i) = iand(t, M32)
      carry = ishft(t, -32)
   enddo
   if (carry /= 0_int64) then
      n = n + 1_int32
      a(n) = carry
   endif
   endsubroutine big_mul_add

   pure subroutine big_mul_pow10(a, n, k)
   !< `a = a 10**k`, `k >= 0`.
   integer(int64), intent(inout) :: a(NL) !< Big integer.
   integer(int32), intent(inout) :: n     !< Limbs.
   integer(int32), intent(in)    :: k     !< Exponent.
   integer(int32)                :: r     !< Exponent left.

   r = k
   do while (r >= 9_int32)
      call big_mul_add(a, n, 1000000000_int64, 0_int64)
      r = r - 9_int32
   enddo
   if (r > 0_int32) call big_mul_add(a, n, pow10(r), 0_int64)
   endsubroutine big_mul_pow10

   pure function big_bitlen(a, n) result(b)
   !< Bits of `a` (0 for zero).
   integer(int64), intent(in) :: a(NL) !< Big integer.
   integer(int32), intent(in) :: n     !< Limbs.
   integer(int32)             :: b     !< Bit length.

   b = 0_int32
   if (n == 0_int32) return
   b = 32_int32 * (n - 1_int32) + 64_int32 - leadz(a(n))
   endfunction big_bitlen

   pure subroutine big_shl(a, n, s)
   !< `a = a 2**s`, `s >= 0`.
   integer(int64), intent(inout) :: a(NL) !< Big integer.
   integer(int32), intent(inout) :: n     !< Limbs.
   integer(int32), intent(in)    :: s     !< Shift.
   integer(int32)                :: w, r, i !< Whole limbs, bits, limb.

   if (n == 0_int32 .or. s == 0_int32) return
   w = s / 32_int32
   r = s - 32_int32 * w
   if (r > 0_int32) then
      a(n + 1_int32) = 0_int64
      do i = n + 1_int32, 2_int32, -1_int32
         a(i) = ior(iand(ishft(a(i), r), M32), ishft(a(i - 1_int32), r - 32_int32))
      enddo
      a(1) = iand(ishft(a(1), r), M32)
      n = n + 1_int32
   endif
   if (w > 0_int32) then
      do i = n, 1_int32, -1_int32
         a(i + w) = a(i)
      enddo
      do i = 1_int32, w
         a(i) = 0_int64
      enddo
      n = n + w
   endif
   do while (n > 0_int32)
      if (a(n) /= 0_int64) exit
      n = n - 1_int32
   enddo
   endsubroutine big_shl

   pure subroutine big_shr1(a, n)
   !< `a = a / 2` (the low bit dropped).
   integer(int64), intent(inout) :: a(NL) !< Big integer.
   integer(int32), intent(inout) :: n     !< Limbs.
   integer(int32)                :: i     !< Limb.

   do i = 1_int32, n - 1_int32
      a(i) = ior(ishft(a(i), -1), iand(ishft(a(i + 1_int32), 31), M32))
   enddo
   if (n > 0_int32) then
      a(n) = ishft(a(n), -1)
      if (a(n) == 0_int64) n = n - 1_int32
   endif
   endsubroutine big_shr1

   pure function big_cmp(a, na, b, nb) result(c)
   !< -1, 0 or 1 as `a` is below, equal to or above `b`.
   integer(int64), intent(in) :: a(NL) !< First.
   integer(int32), intent(in) :: na    !< Its limbs.
   integer(int64), intent(in) :: b(NL) !< Second.
   integer(int32), intent(in) :: nb    !< Its limbs.
   integer(int32)             :: c     !< Comparison.
   integer(int32)             :: i     !< Limb.

   c = 0_int32
   if (na /= nb) then
      c = merge(1_int32, -1_int32, na > nb)
      return
   endif
   do i = na, 1_int32, -1_int32
      if (a(i) /= b(i)) then
         c = merge(1_int32, -1_int32, a(i) > b(i))
         return
      endif
   enddo
   endfunction big_cmp

   pure subroutine big_sub(a, na, b, nb)
   !< `a = a - b`, `a >= b`.
   integer(int64), intent(inout) :: a(NL) !< Minuend.
   integer(int32), intent(inout) :: na    !< Its limbs.
   integer(int64), intent(in)    :: b(NL) !< Subtrahend.
   integer(int32), intent(in)    :: nb    !< Its limbs.
   integer(int64)                :: borrow, t !< Borrow, difference.
   integer(int32)                :: i     !< Limb.

   borrow = 0_int64
   do i = 1_int32, na
      t = a(i) - borrow
      if (i <= nb) t = t - b(i)
      if (t < 0_int64) then
         t = t + BASE
         borrow = 1_int64
      else
         borrow = 0_int64
      endif
      a(i) = t
   enddo
   do while (na > 0_int32)
      if (a(na) /= 0_int64) exit
      na = na - 1_int32
   enddo
   endsubroutine big_sub
endmodule figure_ui_scalar_text
