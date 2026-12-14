!< figure_test_hub_fp_lib, the held code of figure_test_hub_fp: C's libm raising IEEE exceptions.
module figure_test_hub_fp_lib
!< figure_test_hub_fp_lib, the held code of figure_test_hub_fp: C's libm raising IEEE exceptions.
!<
!< What a GL driver does inside figure_hub_fp's hold, in miniature: C code (libm's `log` and `sqrt`) raising divide by
!< zero and invalid, which halt a program whose halting is on. The arguments are read at run time from module
!< variables (no constant folding), the results and the halting modes seen inside kept for the checks.
use, intrinsic :: iso_c_binding, only : c_double
use, intrinsic :: ieee_exceptions, only : ieee_divide_by_zero, ieee_get_halting_mode, ieee_invalid
use figure_hub_fp, only : fp_held_call

implicit none
private
public :: zero, minus_one, log_zero, sqrt_minus_one, halting_inside, raise, nested

real(c_double), volatile, save :: zero = 0.0_c_double        !< log's argument.
real(c_double), volatile, save :: minus_one = -1.0_c_double  !< sqrt's argument.
real(c_double),           save :: log_zero = 0.0_c_double    !< log(0): -inf.
real(c_double),           save :: sqrt_minus_one = 0.0_c_double !< sqrt(-1): NaN.
logical,                  save :: halting_inside(2) = .true. !< Invalid's and divide by zero's halting inside.

interface
   function c_log(x) result(y) bind(C, name='log')
   !< C's log.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: y !< log(x).
   endfunction c_log

   function c_sqrt(x) result(y) bind(C, name='sqrt')
   !< C's sqrt.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: y !< sqrt(x).
   endfunction c_sqrt
endinterface

contains
   recursive subroutine raise()
   !< The held code: the halting modes seen, then libm's divide by zero and invalid.

   call ieee_get_halting_mode(ieee_invalid, halting_inside(1))
   call ieee_get_halting_mode(ieee_divide_by_zero, halting_inside(2))
   log_zero = c_log(zero)
   sqrt_minus_one = c_sqrt(minus_one)
   endsubroutine raise

   recursive subroutine nested()
   !< A hold inside a hold (a texture made during a held draw would be one): the inner one leaves the outer's state.

   call fp_held_call(raise)
   log_zero = c_log(zero) ! still held: the outer hold's
   endsubroutine nested
endmodule figure_test_hub_fp_lib

program figure_test_hub_fp
!< figure_hub_fp's hold (szaghi/figure#15 G3, H5): with halting on for invalid and divide by zero, libm's log(0) and
!< sqrt(-1) called through `fp_held_call` do not stop the program; inside, halting is off; afterwards the halting modes
!< are on again and the flags are the caller's (one it raised before kept, the held code's discarded); a hold inside a
!< hold too. Where the processor cannot halt on these exceptions the hold has nothing to do: the test says so and passes.
use, intrinsic :: iso_fortran_env, only : output_unit
use, intrinsic :: ieee_arithmetic, only : ieee_class, ieee_is_nan, ieee_negative_inf, operator(==)
use, intrinsic :: ieee_exceptions, only : ieee_divide_by_zero, ieee_get_flag, ieee_get_halting_mode, ieee_invalid, &
                                          ieee_overflow, ieee_set_flag, ieee_set_halting_mode, ieee_support_halting
use figure_hub_fp, only : fp_held_call
use figure_test_hub_fp_lib, only : halting_inside, log_zero, nested, raise, sqrt_minus_one

implicit none
logical :: ok(6)   !< Checks.
logical :: h(2)    !< Halting modes after.
logical :: f(3)    !< Flags after: invalid, divide by zero, overflow.
logical :: halt_overflow !< Overflow's halting at the start (on in a debug build: -ffpe-trap=...,overflow).
integer :: k       !< Check.

if (.not. (ieee_support_halting(ieee_invalid) .and. ieee_support_halting(ieee_divide_by_zero))) then
   write(output_unit, '(A)') 'figure_test_hub_fp: this processor cannot halt on invalid or divide by zero: nothing held'
   call fp_held_call(raise)
   write(output_unit, '(A)') 'figure_test_hub_fp: all checks passed'
   stop
endif
call ieee_set_halting_mode(ieee_invalid, .true.)
call ieee_set_halting_mode(ieee_divide_by_zero, .true.)
call ieee_get_halting_mode(ieee_overflow, halt_overflow) ! off while its flag is raised on purpose: raising it would
if (halt_overflow) call ieee_set_halting_mode(ieee_overflow, .false.) ! halt
call ieee_set_flag(ieee_overflow, .true.) ! a flag the caller raised before: kept
call fp_held_call(raise)
call ieee_get_halting_mode(ieee_invalid, h(1))
call ieee_get_halting_mode(ieee_divide_by_zero, h(2))
call ieee_get_flag(ieee_invalid, f(1))
call ieee_get_flag(ieee_divide_by_zero, f(2))
call ieee_get_flag(ieee_overflow, f(3))
ok(1) = .not. any(halting_inside) ! halting off inside
ok(2) = all(h)                    ! on again afterwards
ok(3) = .not. f(1) .and. .not. f(2) .and. f(3) ! the held code's flags discarded, the caller's kept
ok(4) = ieee_class(log_zero) == ieee_negative_inf .and. ieee_is_nan(sqrt_minus_one)
! a hold inside a hold
halting_inside = .true.
call ieee_set_flag(ieee_overflow, .false.)
if (halt_overflow) call ieee_set_halting_mode(ieee_overflow, .true.)
call fp_held_call(nested)
call ieee_get_halting_mode(ieee_invalid, h(1))
call ieee_get_halting_mode(ieee_divide_by_zero, h(2))
call ieee_get_flag(ieee_invalid, f(1))
call ieee_get_flag(ieee_divide_by_zero, f(2))
call ieee_get_flag(ieee_overflow, f(3))
ok(5) = .not. any(halting_inside) .and. all(h)
ok(6) = .not. any(f)
call ieee_set_halting_mode(ieee_invalid, .false.)
call ieee_set_halting_mode(ieee_divide_by_zero, .false.)
do k = 1, size(ok)
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
if (all(ok)) then
   write(output_unit, '(A)') 'figure_test_hub_fp: all checks passed'
else
   error stop 'figure_test_hub_fp: the hold does not hold'
endif
endprogram figure_test_hub_fp
