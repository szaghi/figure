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
!< - `test_unsetenv(name)`: the variable removed;
!< - `TEST_CREAT_MODE`: the permissions a test's `creat` gives the file standard error is redirected to: 0644 on POSIX,
!<   `_S_IREAD | _S_IWRITE` on Windows (the C run-time's only bits);
!< - `test_stderr_probe(what)`: standard error (descriptor 2) redirected to a file as the tests redirect it (`dup`,
!<   `creat`, `dup2`), a line written by FIGURE's own writer (figure_hub_capture's `capture_stderr`, C's `write` on
!<   descriptor 2, as the wake and capture messages) and one by the test's `write`, then read back: true when FIGURE's
!<   line reached the file. Where it did not, the steps' results are printed, and appended to the CI job's summary
!<   ($GITHUB_STEP_SUMMARY) when there is one: on Windows (MinGW, UCRT) the messages a test redirected this way reached
!<   the console instead (run 49471824086), which a test there then skips (`expect_skip_all`); elsewhere a failure.
use, intrinsic :: iso_c_binding, only : c_char, c_int, c_null_char, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, output_unit
use figure_hub_capture, only : capture_stderr

implicit none
private
public :: test_setenv, test_unsetenv, test_stderr_probe, TEST_CREAT_MODE

#ifdef _WIN32
integer(c_int), parameter :: TEST_CREAT_MODE = int(o'600', c_int) !< _S_IREAD | _S_IWRITE.
#else
integer(c_int), parameter :: TEST_CREAT_MODE = int(o'644', c_int) !< rw-r--r--.
#endif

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
   function c_dup(fd) result(r) bind(C, name='_dup')
   !< The C run-time's `_dup`.
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< Its copy, -1 on an error.
   endfunction c_dup

   function c_dup2(fd, fd2) result(r) bind(C, name='_dup2')
   !< The C run-time's `_dup2`.
   import :: c_int
   implicit none
   integer(c_int), value :: fd, fd2 !< Descriptors.
   integer(c_int)        :: r       !< 0, -1 on an error.
   endfunction c_dup2

   function c_creat(path, mode) result(fd) bind(C, name='_creat')
   !< The C run-time's `_creat`.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File, NUL-terminated.
   integer(c_int), value              :: mode    !< Permissions.
   integer(c_int)                     :: fd      !< Descriptor, -1 on an error.
   endfunction c_creat

   function c_close(fd) result(r) bind(C, name='_close')
   !< The C run-time's `_close`.
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< 0, -1 on an error.
   endfunction c_close

   function c_write(fd, buf, n) result(w) bind(C, name='_write')
   !< The C run-time's `_write`.
   import :: c_char, c_int
   implicit none
   integer(c_int), value              :: fd     !< Descriptor.
   character(kind=c_char), intent(in) :: buf(*) !< Bytes.
   integer(c_int), value              :: n      !< How many.
   integer(c_int)                     :: w      !< Written, -1 on an error.
   endfunction c_write

   function c_putenv_s(name, value) result(r) bind(C, name='_putenv_s')
   !< The C run-time's `_putenv_s` (Windows): the variable set in the C run-time's environment and the process's; an
   !< empty value removes it.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)  !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*) !< Value, NUL-terminated.
   integer(c_int)                     :: r        !< 0, an error number otherwise.
   endfunction c_putenv_s
#else
   function c_dup(fd) result(r) bind(C, name='dup')
   !< POSIX `dup`.
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< Its copy, -1 on an error.
   endfunction c_dup

   function c_dup2(fd, fd2) result(r) bind(C, name='dup2')
   !< POSIX `dup2`.
   import :: c_int
   implicit none
   integer(c_int), value :: fd, fd2 !< Descriptors.
   integer(c_int)        :: r       !< fd2, -1 on an error.
   endfunction c_dup2

   function c_creat(path, mode) result(fd) bind(C, name='creat')
   !< POSIX `creat`.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File, NUL-terminated.
   integer(c_int), value              :: mode    !< Permissions.
   integer(c_int)                     :: fd      !< Descriptor, -1 on an error.
   endfunction c_creat

   function c_close(fd) result(r) bind(C, name='close')
   !< POSIX `close`.
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< 0, -1 on an error.
   endfunction c_close

   function c_write(fd, buf, n) result(w) bind(C, name='write')
   !< POSIX `write` (its count as an int: the probe's lines are short).
   import :: c_char, c_int, c_size_t
   implicit none
   integer(c_int), value              :: fd     !< Descriptor.
   character(kind=c_char), intent(in) :: buf(*) !< Bytes.
   integer(c_size_t), value           :: n      !< How many.
   integer(c_size_t)                  :: w      !< Written, -1 on an error (ssize_t).
   endfunction c_write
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

   function test_stderr_probe(what) result(reached)
   !< Standard error redirected to a file as the tests redirect it, a line written by FIGURE's writer and one by this
   !< test's, the file read back: FIGURE's line reached it. Where it did not, each step's result printed (and appended
   !< to $GITHUB_STEP_SUMMARY when set). `what`: the test, for the message.
   character(len=*), intent(in)  :: what      !< The test.
   logical                       :: reached   !< FIGURE's line in the file.
   character(len=*), parameter   :: PATH = 'figure_test_stderr_probe.txt' !< The file.
   character(len=*), parameter   :: FIG_LINE = 'figure stderr probe: FIGURE' !< FIGURE's line.
   character(len=*), parameter   :: OWN_LINE = 'figure stderr probe: test'   !< The test's line.
   integer(c_int)                :: saved     !< Standard error's copy.
   integer(c_int)                :: fd        !< The file's descriptor.
   integer(c_int)                :: r_dup2    !< dup2's answer.
   integer(c_int)                :: r_back    !< dup2's answer, back.
   integer                       :: w_own     !< The test's write's answer.
   character(len=:), allocatable :: text      !< The file's contents.
   character(len=:), allocatable :: report    !< The steps' results.
   logical                       :: own       !< The test's line in the file.
   integer                       :: u, ios    !< Unit, status.

   flush(output_unit)
   saved = c_dup(2_c_int)
   fd = c_creat(PATH // c_null_char, TEST_CREAT_MODE)
   r_dup2 = c_dup2(fd, 2_c_int)
   if (fd >= 0_c_int) ios = int(c_close(fd))
   call capture_stderr(FIG_LINE // achar(10))
#ifdef _WIN32
   w_own = int(c_write(2_c_int, OWN_LINE // achar(10), int(len(OWN_LINE) + 1, c_int)))
#else
   w_own = int(c_write(2_c_int, OWN_LINE // achar(10), int(len(OWN_LINE) + 1, c_size_t)))
#endif
   r_back = -1_c_int
   if (saved >= 0_c_int) then
      r_back = c_dup2(saved, 2_c_int)
      ios = int(c_close(saved))
   endif
   text = file_text(PATH)
   reached = index(text, FIG_LINE) > 0
   own = index(text, OWN_LINE) > 0
   open(newunit=u, file=PATH, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete', iostat=ios)
   if (reached) return
   report = what // ': standard error redirected to a file (dup ' // itoa(int(saved)) // ', creat ' // &
            itoa(int(fd)) // ', dup2 ' // itoa(int(r_dup2)) // ', back ' // itoa(int(r_back)) // '): FIGURE''s ' // &
            'line not in it; the test''s own write ' // itoa(w_own) // ', its line ' // &
            merge('in it    ', 'not in it', own) // ' (' // itoa(len(text)) // ' bytes)'
   write(output_unit, '(A)') report
   call summary(report)
   endfunction test_stderr_probe

   function file_text(path) result(text)
   !< A file's bytes as text ('' if it cannot be read).
   character(len=*), intent(in)  :: path  !< File.
   character(len=:), allocatable :: text  !< Its bytes.
   integer(int8), allocatable    :: b(:)  !< Bytes.
   integer(int32)                :: u, ios, n, i !< Unit, status, size, byte.

   text = ''
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) return
   inquire(unit=u, size=n)
   if (n > 0_int32) then
      allocate(b(n))
      read(u, iostat=ios) b
      if (ios == 0_int32) then
         text = repeat(' ', n)
         do i = 1_int32, n
            text(i:i) = achar(iand(int(b(i)), 255))
         enddo
      endif
   endif
   close(u)
   endfunction file_text

   subroutine summary(line)
   !< A line appended to the CI job's summary ($GITHUB_STEP_SUMMARY), when there is one.
   character(len=*), intent(in)  :: line   !< Line.
   character(len=1024)           :: path   !< The summary's file.
   integer                       :: u, ios, st !< Unit, statuses.

   call get_environment_variable('GITHUB_STEP_SUMMARY', path, status=st)
   if (st /= 0 .or. len_trim(path) == 0) return
   open(newunit=u, file=trim(path), position='append', action='write', iostat=ios)
   if (ios /= 0) return
   write(u, '(A)', iostat=ios) '- ' // line
   close(u, iostat=ios)
   endsubroutine summary

   pure function itoa(i) result(t)
   !< An integer as text.
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: t   !< Text.
   character(len=16)             :: buf !< Room.

   write(buf, '(I0)') i
   t = trim(buf)
   endfunction itoa
endmodule figure_test_env
