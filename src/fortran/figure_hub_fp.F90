!< figure_hub_fp, the floating-point environment held around a call into the GL driver or the window system.
module figure_hub_fp
!< figure_hub_fp, the floating-point environment held around a call into the GL driver or the window system.
!<
!< szaghi/figure#15 G3, H5. Path-only, below figure_hub_window: native/figure_native.cpp's `fp_held_t` (its
!< `feholdexcept` and `fesetenv`), in Fortran's IEEE terms. The GL driver's and the window system's own arithmetic
!< (Mesa's llvmpipe at the context's creation, shader compilation, rasterization) raises IEEE flags that C code may
!< raise with the exceptions masked, the default; a program built with traps (gfortran -ffpe-trap=invalid,zero,overflow,
!< a debug build) would stop there with SIGFPE. `fp_held_call(proc)` calls `proc` with every exception's halting off
!< and the flags quiet; on return the caller's environment is back as it was: its halting modes and its flags, without
!< the driver's. FIGURE's own and Dear ImGui's arithmetic stay outside: still trapped.
!<
!< One call, not a hold and a release: Fortran restores the halting modes a procedure changed when it returns (F2018
!< 17.3), so the held code must run inside the procedure that holds. Each C++ `fp_held_t` scope is a module procedure
!< without arguments that the caller passes here (its data in the caller's module variables). Where an exception cannot
!< halt (`ieee_support_halting` false: gfortran on macOS arm64) its halting is left alone; the flags are held all the
!< same, as `feholdexcept` holds them. Any thread; `recursive`; nothing allocated.
use, intrinsic :: ieee_exceptions, only : ieee_all, ieee_get_status, ieee_set_flag, ieee_set_halting_mode, &
                                          ieee_set_status, ieee_status_type, ieee_support_halting

implicit none
private
public :: fp_held_call, fp_held_fn

abstract interface
   subroutine fp_held_fn()
   !< Code held: a call into the GL driver or the window system (its data in its module's variables).
   implicit none
   endsubroutine fp_held_fn
endinterface

contains
   recursive subroutine fp_held_call(proc)
   !< `proc` called with every exception's halting off and the flags quiet (`feholdexcept`); then the caller's halting
   !< modes and flags restored, the ones `proc` raised discarded (`fesetenv`).
   procedure(fp_held_fn)  :: proc !< The code held.
   type(ieee_status_type) :: env  !< The caller's environment.
   integer                :: k    !< Flag.

   call ieee_get_status(env)
   ! the flags quiet before halting is asked about: nvfortran 26.9's ieee_support_halting probes by turning the trap on
   ! and off, which raised SIGFPE with the overflow flag signaling and halting on for invalid and divide by zero
   call ieee_set_flag(ieee_all, .false.)
   do k = 1, size(ieee_all)
      if (ieee_support_halting(ieee_all(k))) call ieee_set_halting_mode(ieee_all(k), .false.)
   enddo
   call proc()
   call ieee_set_status(env)
   endsubroutine fp_held_call
endmodule figure_hub_fp
