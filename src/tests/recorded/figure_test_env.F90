!< figure_test_env, environment variables set and removed by the recorded tests, on every platform (tests only).
module figure_test_env
!< figure_test_env, environment variables set and removed by the recorded tests, on every platform (tests only).
!<
!< A variable a test sets is read by FIGURE through two environments: the C run-time's (`getenv`, which the Fortran
!< run-time's `get_environment_variable` calls: FIGURE_DEBUG_WAKE, FIGURE_STYLE, FIGURE_CAPTURE...) and SDL's (its own
!< copy, `SDL_GetEnvironment`, which SDL's hints read: SDL_VIDEO_DRIVER). `SDL_setenv_unsafe` sets both where the C
!< library has `setenv` (Linux, macOS); on Windows it calls `SetEnvironmentVariableA`, which the C run-time's copy,
!< made at the start, does not see, and MinGW's C run-time (UCRT) has no `setenv`, `unsetenv` to link: there the C
!< run-time's `_putenv_s` sets it too (an empty value removes the variable). Beside the recorded tests that set
!< variables: fpm finds a test's own modules only in its main source's directory (szaghi/figure#15 P27, K12).
!< - `test_setenv(name, value)`: the variable set (replaced if it exists);
!< - `test_unsetenv(name)`: the variable removed.
use, intrinsic :: iso_c_binding, only : c_char, c_int, c_null_char

implicit none
private
public :: test_setenv, test_unsetenv

interface
   function SDL_setenv_unsafe(name, value, overwrite) result(r) bind(C, name='SDL_setenv_unsafe')
   !< SDL's `SDL_setenv_unsafe`: the C library's environment and SDL's.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)   !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*)  !< Value, NUL-terminated.
   integer(c_int), value              :: overwrite !< 1: replace.
   integer(c_int)                     :: r         !< 0, -1 on an error.
   endfunction SDL_setenv_unsafe

   function SDL_unsetenv_unsafe(name) result(r) bind(C, name='SDL_unsetenv_unsafe')
   !< SDL's `SDL_unsetenv_unsafe`: the C library's environment and SDL's.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   integer(c_int)                     :: r       !< 0, -1 on an error.
   endfunction SDL_unsetenv_unsafe

#ifdef _WIN32
   function c_putenv_s(name, value) result(r) bind(C, name='_putenv_s')
   !< The C run-time's `_putenv_s` (Windows): the variable set in the C run-time's environment and the process's; an
   !< empty value removes it.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)  !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*) !< Value, NUL-terminated.
   integer(c_int)                     :: r        !< 0, an error number otherwise.
   endfunction c_putenv_s
#endif
endinterface

contains
   subroutine test_setenv(name, value)
   !< An environment variable set (replaced if it exists), as the C run-time and SDL read it.
   character(len=*), intent(in) :: name  !< Name.
   character(len=*), intent(in) :: value !< Value.
   integer(c_int)               :: r     !< Status.

   r = SDL_setenv_unsafe(name // c_null_char, value // c_null_char, 1_c_int)
#ifdef _WIN32
   r = c_putenv_s(name // c_null_char, value // c_null_char)
#endif
   endsubroutine test_setenv

   subroutine test_unsetenv(name)
   !< An environment variable removed, as the C run-time and SDL read it.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: r    !< Status.

   r = SDL_unsetenv_unsafe(name // c_null_char)
#ifdef _WIN32
   r = c_putenv_s(name // c_null_char, c_null_char)
#endif
   endsubroutine test_unsetenv
endmodule figure_test_env
