!< figure_os_process, the processes' operating-system layer on the Fortran path: SDL3's processes, threads and libc.
module figure_os_process
!< figure_os_process, the processes' operating-system layer on the Fortran path: SDL3's processes, threads and libc.
!<
!< The seam of `figure_process` (szaghi/figure#15 §2, P25), in Fortran: the same names as
!< v0.9.0's src/paths/imgui/os/figure_os_process.F90 (the native layer's native/figure_process.cpp) and the same semantics.
!<
!< Captured: SDL3's process API with standard output (and, merged, standard error) piped to the program. A reader
!< thread per process drains the pipe into a buffer as the child writes, so a child printing megabytes never blocks
!< on a full pipe while the program is busy or its loop sleeps (lazy redraw); each read wakes the frame loop
!< (native's fig_wake). The reader also notices the child's end (SDL_WaitProcess, which reaps it). A captured child
!< is killed when its object is released, at fig_shutdown (the hook below) and at the program's exit (atexit).
!<
!< Detached: the child's output goes to a log file and the child survives the program. On POSIX FIGURE starts it
!< itself with a double fork (setsid, then the grandchild execs): the grandchild belongs to init, which reaps it, so
!< no zombie is left, and its pid is known on every system (SDL's background mode on macOS does not report it). Where
!< init does not reap (PID 1 of a container without one), `check_exit` reaps it itself or reads it as a zombie. On
!< Windows SDL's background mode is used, with the log file opened shared so that the program can read it while the
!< child writes it. The program follows the file (`os_process_take` reads what was appended).
!<
!< Lines are not cut here: `figure_process` receives bytes up to the last newline (all of them at the end). The
!< arguments, the environment entries and the PATH search are text processed with StringiFor (§6).
!<
!< A captured child's working directory is SDL 3.4's process property. An older SDL (the system's, from 3.2.0) ignores
!< it without a word: there `in_folder` starts the child through /bin/sh, which changes directory and execs it (the
!< same pid, output and exit code); on Windows `os_process_start` refuses it.
!<
!< The registry is a list of handles (`id`) to records allocated one by one (a record never moves while its reader
!< thread uses it), guarded by an SDL mutex; each record has its own (SDL's mutexes are recursive). Lock order: the
!< registry's, then a record's. The native frame loop reaches the registry through the hooks this module registers at
!< its first process (fig_set_process_hooks): busy (the capture's wait) and shutdown; the Fortran frame loop (H4)
!< calls them directly (`processes_busy`, `processes_shutdown`).
!<
!< Asked to end without `force` (`os_process_kill`, and first when a captured child is finished), a child gets
!< SIGTERM on POSIX; on Windows a close request (WM_CLOSE) to each of its windows, and a child without windows is
!< ended at once (TerminateProcess): SDL's polite kill would then send a console break to the child's pid, which, the
!< child being in no process group of its own, reaches every program on this console (this one and its shell).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_funloc, c_funptr, c_int,      &
                                        c_int32_t, c_int64_t, c_loc, c_long, c_long_long, c_null_char,             &
                                        c_null_funptr, c_null_ptr, c_ptr, c_size_t
#ifdef _WIN32
use, intrinsic :: iso_c_binding, only : c_intptr_t
#endif
use figure_os_sdl

implicit none
private
public :: os_process_info, os_process_kill, os_process_pending, os_process_release, os_process_start, os_process_take
public :: processes_busy, processes_shutdown

type :: c_text
   !< A NUL-terminated string, kept alive while a C array points to it.
   character(kind=c_char), allocatable :: s(:) !< Bytes, NUL last.
endtype c_text

type :: process_rec
   !< A process: allocated alone (its address is its reader thread's argument).
   logical                                    :: detached = .false.     !< Detached.
   integer(c_long_long)                       :: pid = 0_c_long_long    !< Its pid.
   type(c_ptr)                                :: m = c_null_ptr         !< SDL_Mutex guarding what follows.
   type(c_ptr)                                :: p = c_null_ptr         !< Captured: SDL's process, until released.
   type(c_ptr)                                :: io = c_null_ptr        !< Captured: its output (SDL's process owns it).
   type(c_ptr)                                :: reader = c_null_ptr    !< Captured: the reader thread.
   type(sdl_atomic_int)                       :: stop                   !< Captured: the reader ends at its next wake.
   character(kind=c_char, len=:), allocatable :: out                    !< Captured: bytes read, not yet taken.
   integer(c_long_long)                       :: nout = 0_c_long_long   !< Bytes of `out` in use.
   logical                                    :: eof = .false.          !< Captured: the reader has ended.
   logical                                    :: exited = .false.       !< The child has ended.
   integer(c_int)                             :: code = 0_c_int         !< Its exit code (captured).
   logical                                    :: killed = .false.       !< Ended after os_process_kill.
   character(len=:), allocatable              :: log                    !< Detached: the log file.
   integer(c_long_long)                       :: offset = 0_c_long_long !< Detached: bytes of the log already taken.
   type(c_ptr)                                :: handle = c_null_ptr    !< Detached, Windows: the child.
endtype process_rec

#ifdef _WIN32
type, bind(C) :: close_request
   !< A close request's data, for the windows' walk (`polite_kill`).
   integer(c_int32_t) :: pid = 0_c_int32_t    !< The child's process id.
   integer(c_int32_t) :: posted = 0_c_int32_t !< Its windows asked to close.
endtype close_request

#endif
type :: process_slot
   !< An entry of the registry.
   integer(c_int)             :: id = 0_c_int !< Handle.
   type(process_rec), pointer :: q => null()  !< Process.
endtype process_slot

interface
   module recursive function reader_main(data) result(rc) bind(C, name='figure_os_process_reader_main')
   !< A captured process's reader: drains the pipe as the child writes (each read wakes the frame loop), notices the
   !< child's end, and marks the output's end.
   type(c_ptr), value                           :: data   !< The process (process_rec).
   integer(c_int)                               :: rc     !< Thread's status.
   endfunction reader_main

   module recursive function close_window_of(hwnd, data) result(go_on) bind(C)
   !< EnumWindows' callback: a window of the child's (`data`, a close_request) asked to close; the walk goes on.
   type(c_ptr), value         :: hwnd   !< HWND.
   type(c_ptr), value         :: data   !< The close_request.
   integer(c_int)             :: go_on  !< TRUE: the next window.
   endfunction close_window_of

   module recursive function processes_busy(output) result(n) bind(C, name='figure_os_process_processes_busy')
   !< Processes still at work: one that has not exited, a captured one whose output has not ended (the reader has not
   !< read it all), and with output /= 0 a captured one whose output the program has not taken. The capture's "wait"
   !< holds its frames until there are none.
   integer(c_int), value      :: output !< Count output not taken.
   integer(c_int)             :: n      !< Processes.
   endfunction processes_busy

   module recursive subroutine processes_shutdown() bind(C, name='figure_os_process_processes_shutdown')
   !< fig_shutdown: the captured children end with the program (before SDL_Quit).
   endsubroutine processes_shutdown

   module recursive subroutine processes_at_exit() bind(C, name='figure_os_process_processes_at_exit')
   !< The program's exit: the captured children still running are killed.
   endsubroutine processes_at_exit

   module recursive function os_process_start(id, args, arg_lens, nargs, cwd, cwd_len, env, env_lens, nenv, merge_stderr,    &
                                       detached, log, log_len) result(status)
   !< Start a process: captured (output piped, a reader thread drains it) or detached (output to `log`).
   integer(c_int),         intent(out) :: id           !< Its handle.
   character(kind=c_char), intent(in)  :: args(*)      !< The arguments, packed (program first).
   integer(c_int),         intent(in)  :: arg_lens(*)  !< Length of each argument [bytes].
   integer(c_int),         value       :: nargs        !< Arguments.
   character(kind=c_char), intent(in)  :: cwd(*)       !< Working directory (empty: the program's).
   integer(c_int),         value       :: cwd_len      !< Its length [bytes].
   character(kind=c_char), intent(in)  :: env(*)       !< NAME=value entries, packed.
   integer(c_int),         intent(in)  :: env_lens(*)  !< Length of each entry [bytes].
   integer(c_int),         value       :: nenv         !< Entries.
   integer(c_int),         value       :: merge_stderr !< 1: standard error into standard output.
   integer(c_int),         value       :: detached     !< 1: detached, output to `log`.
   character(kind=c_char), intent(in)  :: log(*)       !< Log file (detached).
   integer(c_int),         value       :: log_len      !< Its length [bytes].
   integer(c_int)                      :: status       !< Status: FIG_OK or FIG_ERR_*.
   endfunction os_process_start

   module recursive function io_close(userdata) result(ok) bind(C, name='figure_os_process_io_close')
   !< Windows: the log stream's close (the handle is closed by start_sdl).
   type(c_ptr), value :: userdata !< Unused.
   logical(c_bool)    :: ok       !< Success.
   endfunction io_close

   module recursive function os_process_pending(id, length, running) result(status)
   !< Bytes ready to take (complete lines; all of them once it ended) and whether it runs.
   integer(c_int),       value       :: id      !< Handle.
   integer(c_long_long), intent(out) :: length  !< Bytes ready [bytes].
   integer(c_int),       intent(out) :: running !< 1 while running.
   integer(c_int)                    :: status  !< Status: FIG_OK or FIG_ERR_STATE.
   endfunction os_process_pending

   module recursive function os_process_take(id, buf, length, got) result(status)
   !< Copy out up to `length` bytes of output (as given by os_process_pending).
   integer(c_int),         value       :: id     !< Handle.
   character(kind=c_char), intent(out) :: buf(*) !< Buffer.
   integer(c_long_long),   value       :: length !< Its size [bytes].
   integer(c_long_long),   intent(out) :: got    !< Bytes copied [bytes].
   integer(c_int)                      :: status !< Status: FIG_OK or FIG_ERR_*.
   endfunction os_process_take

   module recursive function os_process_info(id, running, exited, code, killed, pid, detached) result(status)
   !< The state of a process.
   integer(c_int),       value       :: id       !< Handle.
   integer(c_int),       intent(out) :: running  !< 1 while running (captured: until its output is all read).
   integer(c_int),       intent(out) :: exited   !< 1 once it ended.
   integer(c_int),       intent(out) :: code     !< Exit code (captured).
   integer(c_int),       intent(out) :: killed   !< 1 when it ended after a kill.
   integer(c_long_long), intent(out) :: pid      !< Process id.
   integer(c_int),       intent(out) :: detached !< 1 if detached.
   integer(c_int)                    :: status   !< Status: FIG_OK or FIG_ERR_STATE.
   endfunction os_process_info

   module recursive function os_process_kill(id, force) result(status)
   !< Ask a process to end (force: at once); an ended one: nothing to do.
   integer(c_int), value      :: id     !< Handle.
   integer(c_int), value      :: force  !< 1: SIGKILL / TerminateProcess.
   integer(c_int)             :: status !< Status: FIG_OK or FIG_ERR_*.
   endfunction os_process_kill

   module recursive subroutine os_process_release(id)
   !< Forget a process: a captured one is killed (and reaped) if still running; a detached one goes on.
   integer(c_int), value      :: id !< Handle.
   endsubroutine os_process_release
endinterface
endmodule figure_os_process
