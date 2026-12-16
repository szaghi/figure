! figure_finite.inc: `finite_value_r32` and `finite_value_r64`, FIGURE's test of a finite value (not an infinity, not a
! NaN), included (`#include "figure_finite.inc"`) in the `contains` part of each module that tests values element by
! element, under the module's generic `finite_value`:
!
!    interface finite_value
!       module procedure finite_value_r32, finite_value_r64
!    endinterface finite_value
!
! A copy per module, so that the three compilers inline it in the loops: gfortran and ifx inline no procedure of another
! module (no LTO, no -ipo), nvfortran -mp only the procedures fobos' $NVF_INLINE names (these two are named there).
!
! The test raises no floating-point exception, so it holds under -ffpe-trap=invalid (tests-gnu-debug) where
! `abs(x) <= huge(x)` traps on a NaN (an ordered comparison signals FE_INVALID on any NaN). It is the bit pattern:
! finite unless the exponent's bits are all set, whatever the sign, the payload or the floating-point model (ifx's
! default model, -fp-model fast, gets the comparisons below wrong on infinities and NaNs). nvfortran takes two quiet
! comparisons instead, `x == x` (false on a NaN) and `abs(x) /= +Inf` (false on an infinity): its `transfer` is a
! library call that keeps the loop from being vectorized (a loop over 10^7 values took 5 times as long), and its
! comparisons are quiet even on a signaling NaN (measured under -Ktrap=inv). Both forms decide alike for every input:
! -0 and the denormals finite, +-Inf and every NaN not, as `ieee_is_finite` (a library call on nvfortran and ifx, and
! signaling on a signaling NaN with gfortran).

   elemental function finite_value_r32(x) result(yes)
   !< Whether `x` is finite (see figure_finite.inc).
   use, intrinsic :: iso_fortran_env, only : int32, real32
   real(real32), intent(in)  :: x                                    !< Value.
   logical                   :: yes                                  !< Finite.
   integer(int32), parameter :: EXP_BITS = int(z'7F800000', int32)   !< The exponent's bits, all set.
#if defined(__NVCOMPILER)
   real(real32),   parameter :: INF = transfer(EXP_BITS, 1.0_real32) !< +Inf.

   yes = x == x .and. abs(x) /= INF
#else

   yes = iand(transfer(x, 0_int32), EXP_BITS) /= EXP_BITS
#endif
   endfunction finite_value_r32

   elemental function finite_value_r64(x) result(yes)
   !< Whether `x` is finite (see figure_finite.inc).
   use, intrinsic :: iso_fortran_env, only : int64, real64
   real(real64), intent(in)  :: x                                            !< Value.
   logical                   :: yes                                          !< Finite.
   integer(int64), parameter :: EXP_BITS = int(z'7FF0000000000000', int64)   !< The exponent's bits, all set.
#if defined(__NVCOMPILER)
   real(real64),   parameter :: INF = transfer(EXP_BITS, 1.0_real64)         !< +Inf.

   yes = x == x .and. abs(x) /= INF
#else

   yes = iand(transfer(x, 0_int64), EXP_BITS) /= EXP_BITS
#endif
   endfunction finite_value_r64
