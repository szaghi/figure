!< figure_test_hub_format, the Fortran `short_float` side by side with the C library's (the hub's `save_style` numbers).
program figure_test_hub_format
!< figure_test_hub_format, the Fortran `short_float` side by side with the C library's (the hub's `save_style` numbers).
!<
!< szaghi/figure#15 G3, H3 (H0 c). The reference is native/figure_native.cpp's `short_float` written over the C library
!< in this program: `%.*g` at 6 to 9 digits until `strtof` reads the float back. The printing is glibc's `strfromf`
!< (the float's exact value printed as `snprintf` prints the double it promotes to: the same digits), the reading its
!< `strtof`; both bound directly (neither is variadic). figure_hub_format's `short_float` must give the same text, to
!< the byte, for:
!<
!< 1. every number of Dear ImGui's style (each variable, each colour component) after each bundled theme, look and
!<    palette, and each theme with each look, applied by the hub; each also divided by the content scales save_style
!<    divides sizes by (1.25 to 3);
!< 2. a sweep of the 2**32 bit patterns (one in 1499), every special value (zeros, infinities, NaNs of both signs and
!<    with payloads, the subnormal and normal bounds) and their neighbours, the floats nearest each power of ten from
!<    1e-45 to 1e38 with three neighbours on each side, and the floats exactly halfway at 7, 8 and 9 significant
!<    digits (ties of `%.6g`, `%.7g`, `%.8g`: glibc rounds them to even);
!< 3. the round trip itself: how many of the texts each side stops at 6, 7, 8 and 9 digits (equal), and every Fortran
!<    text read back by libc's `strtof` to the same float (a NaN to a NaN).
!<
!< glibc only: macOS's and Windows' C libraries have no `strfromf` (`__APPLE__`, `_WIN32`: fobos' $OS_DEFINES for
!< gfortran), and the test says so and passes there.
use, intrinsic :: iso_c_binding, only : c_char, c_float, c_int, c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real32, real64
use, intrinsic :: ieee_arithmetic, only : ieee_is_nan
use, intrinsic :: ieee_exceptions, only : ieee_all, ieee_get_status, ieee_invalid, ieee_set_flag, &
                                          ieee_set_halting_mode, ieee_set_status, ieee_status_type, ieee_support_halting
use figure, only : app_object, ig_get_style_color, ig_get_style_var
use figure_hub_format, only : SHORT_FLOAT_LEN, short_float, short_float_text
use figure_hub_leaves, only : hub_theme_count, hub_theme_name
use figure_ui_style, only : UI_COL_COUNT, UI_STYLE_VARS, style_color_name, style_var_name

implicit none

interface
   function strfromf(str, n, format, fp) bind(C, name='strfromf') result(r)
   !< C23 `strfromf`: `snprintf(str, n, format, (double)fp)` for a format `%[.precision]{a,e,f,g}`.
   import :: c_char, c_float, c_int, c_size_t
   character(kind=c_char), intent(out) :: str(*)    !< Buffer.
   integer(c_size_t), value            :: n         !< Its size.
   character(kind=c_char), intent(in)  :: format(*) !< Format, NUL-terminated.
   real(c_float), value                :: fp        !< Value.
   integer(c_int)                      :: r         !< Characters the text needs.
   endfunction strfromf
   function strtof(str, endptr) bind(C, name='strtof') result(r)
   !< `strtof(str, NULL)`.
   import :: c_char, c_float, c_ptr
   character(kind=c_char), intent(in) :: str(*) !< Text, NUL-terminated.
   type(c_ptr), value                 :: endptr !< NULL.
   real(c_float)                      :: r      !< Value.
   endfunction strtof
endinterface

real(real32), parameter :: SCALES(5) = [1.25_real32, 1.5_real32, 1.75_real32, 2.0_real32, 3.0_real32] !< Content scales.
integer(int64), parameter :: STRIDE = 1499_int64 !< Sweep stride over the bit patterns.
type(app_object) :: app           !< Application.
integer(int64)   :: nfail         !< Failures.
integer(int64)   :: ncheck        !< Values compared.
integer(int64)   :: nstyle        !< Of which from the styles.
integer(int64)   :: by_digits(6:9, 2) !< Texts stopped at 6 to 9 digits (C, Fortran).
integer(int64)   :: b             !< Bit pattern.
integer(int32)   :: k, e, j       !< Counters.
real(real32)     :: v             !< A value.

#if defined(__APPLE__) || defined(_WIN32)
write(output_unit, '(A)') 'figure_test_hub_format: no strfromf in this C library (the reference is glibc''s): skipped'
stop
#endif
nfail = 0_int64
ncheck = 0_int64
nstyle = 0_int64
by_digits = 0_int64
! 1: the styles
call app%init_headless(400_int32, 300_int32)
call style_values()
call app%destroy()
nstyle = ncheck
! 2: the sweep
b = 0_int64
do while (b <= 4294967295_int64)
   call check_bits(b)
   b = b + STRIDE
enddo
do b = 0_int64, 64_int64 ! the zeros, the smallest subnormals, the largest float, the infinities, NaNs: and around
   call check_bits(b)
   call check_bits(2139095040_int64 - b)     ! below +inf (FLT_MAX and down)
   call check_bits(2139095040_int64 + b)     ! +inf, NaNs
   call check_bits(4286578688_int64 - b)     ! below -inf
   call check_bits(4286578688_int64 + b)     ! -inf, -NaNs
   call check_bits(2147483648_int64 + b)     ! -0 and the negative subnormals
   call check_bits(8388608_int64 - 32_int64 + b) ! the subnormal and normal bounds
   call check_bits(2147483648_int64 + 8388608_int64 - 32_int64 + b)
   call check_bits(2143289344_int64 + b * 4097_int64) ! quiet NaNs with payloads
   call check_bits(4290772992_int64 + b * 4097_int64)
enddo
do e = -45_int32, 38_int32 ! the floats nearest the powers of ten, and their neighbours
   v = c_strtof('1e'//itoa(e))
   do j = -3_int32, 3_int32
      call check_bits(int(transfer(v, 0_int32), int64) + int(j, int64))
      call check_bits(int(transfer(-v, 0_int32), int64) + 4294967296_int64 + int(j, int64))
   enddo
enddo
! the ties: integers of 7 and 8 digits ending in 5 (exact floats: %.6g and %.7g ties), and halves of 6 digits
! (123456.5: a %.6g tie), every one of the former, a stride of the others, and each scaled by powers of two
do k = 1000005_int32, 9999995_int32, 10_int32
   call check_value(real(k, real32))
enddo
do k = 10000005_int32, 16777215_int32, 70_int32
   call check_value(real(k, real32))
   call check_value(real(k, real32) * 2.0_real32**(-30))
   call check_value(-real(k, real32) * 2.0_real32**40)
enddo
do k = 100000_int32, 999999_int32, 7_int32
   call check_value(real(k, real32) + 0.5_real32)
   call check_value((real(k, real32) + 0.5_real32) * 2.0_real32**(-20))
   call check_value(real(k * 4_int32 + 1_int32, real32) * 0.25_real32) ! 9-digit values (%.8g ties)
enddo
write(output_unit, '(A,I0,A,I0,A)') 'figure_test_hub_format: ', ncheck, ' values (', nstyle, ' from the styles)'
write(output_unit, '(A,4(1X,I0),A,4(1X,I0))') 'figure_test_hub_format: texts at 6, 7, 8, 9 digits, C:', &
   by_digits(:, 1), '; Fortran:', by_digits(:, 2)
if (any(by_digits(:, 1) /= by_digits(:, 2))) call fail('digit counts differ')
call check_known(0.97_real32, '0.97')
call check_known(sign(0.0_real32, -1.0_real32), '-0')
! the smallest subnormal: '0' where the program reads subnormals as zero (nvfortran's default floating-point mode, set
! for the whole process: the C library's side reads it so too, the sweep above compares them in the same mode)
v = transfer(1_int32, 0.0_real32)
if (real(v, real64) /= 0.0_real64) then
   call check_known(v, '1.4013e-45')
else
   call check_known(v, '0')
   write(output_unit, '(A)') 'figure_test_hub_format: subnormals read as zero in this program'
endif
call check_known(transfer(2139095040_int32, 0.0_real32), 'inf')
call check_known(transfer(-4194304_int32, 0.0_real32), '-nan')
if (nfail > 0_int64) then
   write(output_unit, '(A,I0,A)') 'figure_test_hub_format: ', nfail, ' failures'
   error stop 1
endif
write(output_unit, '(A)') 'figure_test_hub_format: passed'

contains
   subroutine fail(msg)
   !< A failure reported (the first 40 printed).
   character(len=*), intent(in) :: msg !< What failed.

   nfail = nfail + 1_int64
   if (nfail <= 40_int64) write(output_unit, '(A)') 'FAIL: '//msg
   endsubroutine fail

   subroutine check_known(x, expected)
   !< `short_float` of a value against a text known.
   real(real32),     intent(in)  :: x        !< Value.
   character(len=*), intent(in)  :: expected !< Its text.
   character(len=:), allocatable :: text     !< The text.

   text = short_float(x)
   if (text /= expected) call fail('known text "'//expected//'": "'//text//'"')
   endsubroutine check_known

   function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Integer.
   character(len=:), allocatable :: s !< Text.
   character(len=12)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function c_strtof(text) result(r)
   !< libc's `strtof` of a Fortran string.
   character(len=*), intent(in) :: text !< Text.
   real(real32)                 :: r    !< Value.

   r = strtof(text//c_null_char, c_null_ptr)
   endfunction c_strtof

   subroutine reference(x, text, n, digits)
   !< The hub's `short_float` over the C library: `%.*g` at 6 to 9 digits until `strtof` reads `x` back.
   real(real32),                  intent(in)  :: x      !< Value.
   character(len=SHORT_FLOAT_LEN), intent(out) :: text  !< Text.
   integer(int32),                intent(out) :: n      !< Its length.
   integer(int32),                intent(out) :: digits !< Digits it stopped at.
   character(kind=c_char)                     :: buf(32) !< C's `char out[32]`.
   integer(c_int)                             :: r      !< Characters needed.
   integer(int32)                             :: i      !< Counter.
   type(ieee_status_type)                     :: env    !< The floating-point environment.
   logical                                    :: back   !< Read back.

   ! a signaling NaN raises invalid in strfromf (its conversion to double) and in the comparison: on purpose, the C
   ! library's text of it is the reference, so with invalid's halting off (a debug build halts on it), the flags quiet
   ! before ieee_support_halting (nvfortran's probe halts on a flag raised), the environment restored after
   call ieee_get_status(env)
   call ieee_set_flag(ieee_all, .false.)
   if (ieee_support_halting(ieee_invalid)) call ieee_set_halting_mode(ieee_invalid, .false.)
   do digits = 6_int32, 9_int32
#if defined(__APPLE__) || defined(_WIN32)
      r = 0_c_int
      buf = c_null_char
#else
      r = strfromf(buf, 32_c_size_t, '%.'//achar(48 + digits)//'g'//c_null_char, x)
#endif
      back = strtof(buf, c_null_ptr) == x
      if (back) exit
   enddo
   call ieee_set_status(env)
   digits = min(digits, 9_int32)
   text = ''
   n = 0_int32
   do i = 1_int32, 32_int32
      if (buf(i) == c_null_char) exit
      n = n + 1_int32
      text(n:n) = buf(i)
   enddo
   endsubroutine reference

   subroutine check_value(x)
   !< One value through both sides.
   real(real32), intent(in)       :: x     !< Value.
   character(len=SHORT_FLOAT_LEN) :: c, f  !< The C text, the Fortran one.
   integer(int32)                 :: nc, nf !< Their lengths.
   integer(int32)                 :: digits, fdigits !< The digits each stopped at.
   real(real32)                   :: back  !< The Fortran text read by libc.
   character(len=16)              :: hex   !< The bits.

   ncheck = ncheck + 1_int64
   call reference(x, c, nc, digits)
   by_digits(digits, 1) = by_digits(digits, 1) + 1_int64
   call short_float_text(x, f, nf, fdigits)
   by_digits(fdigits, 2) = by_digits(fdigits, 2) + 1_int64
   if (fdigits /= digits) call fail('digits differ')
   back = c_strtof(f(1:nf))
   if (iand(transfer(x, 0_int32), 2147483647_int32) > 2139095040_int32) then ! a NaN, by its bits (ieee_is_nan is a
                                                                              ! comparison: invalid on a signaling one)
      if (.not. ieee_is_nan(back)) call fail('a NaN read back as a number: '//f(1:nf))
   elseif (back /= x) then
      call fail('not read back: '//f(1:nf))
   endif
   if (nc /= nf .or. c(1:nc) /= f(1:nf)) then
      write(hex, '(Z8.8)') transfer(x, 0_int32)
      call fail('bits '//trim(hex)//': C "'//c(1:nc)//'", Fortran "'//f(1:nf)//'"')
   endif
   endsubroutine check_value

   subroutine check_bits(bits)
   !< The float of a 32-bit pattern (0 to 2**32 - 1) through both sides.
   integer(int64), intent(in) :: bits !< Pattern.
   integer(int64)             :: u    !< In range.
   integer(int32)             :: i    !< As a signed 32-bit integer.

   u = modulo(bits, 4294967296_int64)
   if (u >= 2147483648_int64) u = u - 4294967296_int64
   i = int(u, int32)
   call check_value(transfer(i, 0.0_real32))
   endsubroutine check_bits

   subroutine style_values()
   !< Every bundled theme, look and palette, and every theme with every look, applied by the hub: Dear ImGui's style
   !< numbers (and each divided by the content scales) through both sides.
   integer(c_int)                :: kind, i, l !< Source kind, source, look.
   character(len=:), allocatable :: name       !< A name.
   integer(int32)                :: stat       !< Status.

   do kind = 0_c_int, 2_c_int
      do i = 0_c_int, hub_theme_count(kind) - 1_c_int
         name = hub_theme_name(kind, i)
         select case (kind)
         case (0_c_int) ; call app%set_style(name, stat=stat)
         case (1_c_int) ; call app%set_style(look=name, stat=stat)
         case default ; call app%set_style(palette=name, stat=stat)
         endselect
         if (stat /= 0_int32) call fail('set_style '//name)
         call style_numbers()
      enddo
   enddo
   do i = 0_c_int, hub_theme_count(0_c_int) - 1_c_int
      do l = 0_c_int, hub_theme_count(1_c_int) - 1_c_int
         call app%set_style(hub_theme_name(0_c_int, i), look=hub_theme_name(1_c_int, l), stat=stat)
         if (stat /= 0_int32) call fail('set_style '//hub_theme_name(0_c_int, i)//' '//hub_theme_name(1_c_int, l))
         call style_numbers()
      enddo
   enddo
   endsubroutine style_values

   subroutine style_numbers()
   !< The style in effect after a frame: every variable and colour component, and each divided by the scales.
   real(real64)   :: values(2), rgba(4) !< A variable's values, a colour.
   integer(int32) :: i, j, n, stat      !< Counters, values, status.

   if (.not. app%next_frame()) error stop 'figure_test_hub_format: next_frame returned false headless'
   do i = 1_int32, UI_STYLE_VARS
      call ig_get_style_var(trim(style_var_name(i)), values, n, stat)
      if (stat /= 0_int32) call fail('style variable '//trim(style_var_name(i)))
      do j = 1_int32, n
         call style_number(real(values(j), real32))
      enddo
   enddo
   do i = 0_int32, UI_COL_COUNT - 1_int32
      call ig_get_style_color(trim(style_color_name(i)), rgba, stat)
      if (stat /= 0_int32) call fail('style colour '//trim(style_color_name(i)))
      do j = 1_int32, 4_int32
         call style_number(real(rgba(j), real32))
      enddo
   enddo
   endsubroutine style_numbers

   subroutine style_number(x)
   !< A number of the style, and its sizes at the content scales.
   real(real32), intent(in) :: x !< Value.
   integer(int32)           :: s !< Scale.

   call check_value(x)
   do s = 1_int32, size(SCALES, kind=int32)
      call check_value(x / SCALES(s))
   enddo
   endsubroutine style_number
endprogram figure_test_hub_format
