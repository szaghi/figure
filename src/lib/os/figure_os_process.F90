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
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_os_sdl
use stringifor, only : string
use figure_core_refloop, only : ref_set_process_hooks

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

integer(c_size_t),  parameter :: READ_CHUNK = 65536_c_size_t !< The reader's buffer [bytes].
integer(c_int),     parameter :: SDL_WITH_FOLDER = 3004000_c_int !< The first SDL whose processes take a folder (3.4.0).
integer(c_int64_t), parameter :: LINGER = 100000000_c_int64_t !< A child that ended: its pipe read 100 ms more [ns].

type(process_slot), allocatable, save :: reg(:)             !< The registry (reg(1:nreg)).
integer(c_int),                  save :: nreg = 0_c_int     !< Processes registered.
integer(c_int),                  save :: next_id = 1_c_int  !< The next handle.
type(c_ptr),                     save :: reg_m = c_null_ptr !< SDL_Mutex guarding the registry.
type(sdl_atomic_int),    target, save :: reg_state          !< 0 none, 1 being made, 2 ready (mutex, hooks, atexit).

contains
   ! ---- the registry -------------------------------------------------------------------------------------------------
   recursive function registry_ready() result(ok)
   !< Make the registry's mutex, register the native hooks and the exit handler, once (the first caller makes them).
   logical        :: ok  !< The registry exists.
   integer(c_int) :: old !< An atomic's previous value.
   integer(c_int) :: r   !< atexit's answer.

   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) then
      if (SDL_CompareAndSwapAtomicInt(reg_state, 0_c_int, 1_c_int)) then
         reg_m = SDL_CreateMutex()
         if (c_associated(reg_m)) then
            allocate(reg(8))
            call ref_set_process_hooks(c_funloc(processes_busy), c_funloc(processes_shutdown))
            r = c_atexit(c_funloc(processes_at_exit))
            old = SDL_SetAtomicInt(reg_state, 2_c_int)
         else
            old = SDL_SetAtomicInt(reg_state, 0_c_int)
         endif
      else
         do while (SDL_GetAtomicInt(reg_state) == 1_c_int)
            call SDL_Delay(0_c_int32_t)
         enddo
      endif
   endif
   ok = SDL_GetAtomicInt(reg_state) == 2_c_int
   endfunction registry_ready

   recursive function slot_of(id) result(k)
   !< The entry of handle `id` (0 if none). Called with the registry's mutex held.
   integer(c_int), intent(in) :: id !< Handle.
   integer(c_int)             :: k  !< Entry.

   do k = 1_c_int, nreg
      if (reg(k)%id == id) return
   enddo
   k = 0_c_int
   endfunction slot_of

   recursive function lock_find(id) result(q)
   !< The process of handle `id`, with the registry's mutex held on return when found (unlock_registry after use);
   !< null, and nothing held, if none.
   integer(c_int), intent(in)  :: id !< Handle.
   type(process_rec), pointer  :: q  !< Process.
   integer(c_int)              :: k  !< Entry.

   q => null()
   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) return
   call SDL_LockMutex(reg_m)
   k = slot_of(id)
   if (k > 0_c_int) then
      q => reg(k)%q
   else
      call SDL_UnlockMutex(reg_m)
   endif
   endfunction lock_find

   recursive subroutine unlock_registry()
   !< Release the registry's mutex.

   call SDL_UnlockMutex(reg_m)
   endsubroutine unlock_registry

   recursive subroutine registry_add(q, id)
   !< Register a process; its handle. Called with the registry ready.
   type(process_rec), pointer, intent(in)  :: q        !< Process.
   integer(c_int),             intent(out) :: id       !< Its handle.
   type(process_slot), allocatable         :: grown(:) !< The registry, grown.
   integer(c_int)                          :: k        !< Entry.

   call SDL_LockMutex(reg_m)
   if (nreg == size(reg, kind=c_int)) then
      allocate(grown(2 * size(reg)))
      do k = 1_c_int, nreg
         grown(k)%id = reg(k)%id
         grown(k)%q => reg(k)%q
      enddo
      call move_alloc(grown, reg)
   endif
   nreg = nreg + 1_c_int
   id = next_id
   next_id = next_id + 1_c_int
   reg(nreg)%id = id
   reg(nreg)%q => q
   call SDL_UnlockMutex(reg_m)
   endsubroutine registry_add

   ! ---- a process's state --------------------------------------------------------------------------------------------
   recursive subroutine check_exit(q)
   !< The child's end, without blocking (captured: reaps it). Called with q%m held.
   type(process_rec), intent(inout) :: q    !< Process.
   integer(c_int)                   :: code !< Exit code.
#ifdef _WIN32

   if (q%exited) return
   if (.not. q%detached) then
      code = 0_c_int
      if (c_associated(q%p)) then
         if (SDL_WaitProcess(q%p, .false._c_bool, code)) then
            q%exited = .true.
            q%code = code
         endif
      endif
      return
   endif
   if (.not. c_associated(q%handle)) then
      q%exited = .true.
   elseif (w_wait_for_single_object(q%handle, 0_c_int32_t) == W_WAIT_OBJECT_0) then
      q%exited = .true.
   endif
#else
   integer(c_int)                   :: st   !< waitpid's status.
   integer(c_int)                   :: w    !< waitpid's answer.

   if (q%exited) return
   if (.not. q%detached) then
      code = 0_c_int
      if (c_associated(q%p)) then
         if (SDL_WaitProcess(q%p, .false._c_bool, code)) then
            q%exited = .true.
            q%code = code
         endif
      endif
      return
   endif
   if (q%pid <= 0_c_long_long) then
      q%exited = .true.
      return
   endif
   ! The grandchild belongs to init, which reaps it. Where the program is itself the reaper (PID 1 of a container
   ! without an init, as GitHub's job containers; a subreaper), the grandchild is its child: reap it here, its code
   ! with it. Where another process holds it unreaped, it is a zombie: ended all the same (Linux: /proc).
   st = 0_c_int
   w = c_waitpid(int(q%pid, c_int), st, C_WNOHANG)
   if (w == int(q%pid, c_int)) then
      q%exited = .true.
      q%code = -1_c_int
      if (iand(st, 127_c_int) == 0_c_int) q%code = iand(ishft(st, -8), 255_c_int) ! WIFEXITED, WEXITSTATUS
      return
   endif
   if (c_kill(int(q%pid, c_int), 0_c_int) /= 0_c_int) then
      if (os_errno() == C_ESRCH) then
         q%exited = .true.
         return
      endif
   endif
   if (zombie(q%pid)) q%exited = .true.
#endif
   endsubroutine check_exit

   recursive function zombie(pid) result(yes)
   !< A process that has ended but not been reaped (Linux: state Z in /proc/pid/stat); false where /proc is absent.
   integer(c_long_long), intent(in)   :: pid  !< Process.
   logical                            :: yes  !< A zombie.
   character(kind=c_char)             :: buf(512) !< Its first bytes.
   type(c_ptr)                        :: f    !< The file.
   integer(c_size_t)                  :: n    !< Bytes read.
   integer(c_size_t)                  :: i    !< Byte.
   integer(c_size_t)                  :: close_at !< The last ')'.
   logical(c_bool)                    :: ok   !< SDL's answer (not used).

   yes = .false.
   f = SDL_IOFromFile(os_cstr('/proc/'//int_text(pid)//'/stat'), os_cstr('r'))
   if (.not. c_associated(f)) return
   n = SDL_ReadIO(f, buf, 511_c_size_t)
   ok = SDL_CloseIO(f)
   close_at = 0_c_size_t ! the command may hold blanks and parentheses: the state follows the last
   do i = 1_c_size_t, n
      if (buf(i) == ')') close_at = i
   enddo
   if (close_at > 0_c_size_t .and. close_at + 2_c_size_t <= n) &
      yes = buf(close_at + 1) == ' ' .and. buf(close_at + 2) == 'Z'
   endfunction zombie

   recursive subroutine append(q, bytes, n)
   !< Append `n` bytes to the captured output (growing it by doubling). Called with q%m held.
   type(process_rec),      intent(inout) :: q        !< Process.
   character(kind=c_char), intent(in)    :: bytes(*) !< Bytes.
   integer(c_size_t),      intent(in)    :: n        !< Their count.
   character(kind=c_char, len=:), allocatable :: grown !< The buffer, grown.
   integer(c_long_long)                  :: cap      !< New capacity [bytes].
   integer(c_long_long)                  :: i        !< Byte.

   if (.not. allocated(q%out)) allocate(character(kind=c_char, len=READ_CHUNK) :: q%out)
   if (q%nout + n > len(q%out, c_long_long)) then
      cap = max(2_c_long_long * len(q%out, c_long_long), q%nout + n)
      allocate(character(kind=c_char, len=cap) :: grown)
      grown(1:q%nout) = q%out(1:q%nout)
      q%out = grown ! not move_alloc: nvfortran loses the length (#21)
      deallocate(grown)
   endif
   do i = 1_c_long_long, int(n, c_long_long)
      q%out(q%nout + i:q%nout + i) = bytes(i)
   enddo
   q%nout = q%nout + n
   endsubroutine append

   ! ---- the reader thread --------------------------------------------------------------------------------------------
   recursive function reader_main(data) result(rc) bind(C, name='figure_os_process_reader_main')
   !< A captured process's reader: drains the pipe as the child writes (each read wakes the frame loop), notices the
   !< child's end, and marks the output's end.
   type(c_ptr), value                           :: data   !< The process (process_rec).
   integer(c_int)                               :: rc     !< Thread's status.
   type(process_rec), pointer                   :: q      !< Process.
   character(kind=c_char), allocatable          :: buf(:) !< Bytes read.
   integer(c_size_t)                            :: n      !< Their count.
   integer(c_int64_t)                           :: ended  !< When the child's end was seen [ns].
   logical                                      :: child_ended !< The child's end was seen.
   logical                                      :: leave  !< The waiting loop ends.
#ifndef _WIN32
   integer(c_int)                               :: fd     !< The pipe's descriptor.
   type(c_pollfd)                               :: pfd(1) !< poll's argument.
   integer(c_int)                               :: r      !< poll's answer.
#endif

   call c_f_pointer(data, q)
   allocate(buf(READ_CHUNK))
#ifndef _WIN32
   fd = int(SDL_GetNumberProperty(SDL_GetIOProperties(q%io), os_cstr(SDL_PROP_IOSTREAM_FILE_DESCRIPTOR_NUMBER),      &
                                  -1_c_int64_t), c_int)
#endif
   ended = 0_c_int64_t
   child_ended = .false.
   do
      n = SDL_ReadIO(q%io, buf, READ_CHUNK)
      if (n > 0_c_size_t) then
         call SDL_LockMutex(q%m)
         call append(q, buf, n)
         call SDL_UnlockMutex(q%m)
         call os_wake()
         cycle
      endif
      if (SDL_GetIOStatus(q%io) /= SDL_IO_STATUS_NOT_READY) exit ! the end of the pipe (or an error)
      if (SDL_GetAtomicInt(q%stop) /= 0_c_int) exit
      call SDL_LockMutex(q%m)
      call check_exit(q)
      if (q%exited .and. .not. child_ended) then
         child_ended = .true.
         ended = SDL_GetTicksNS()
      endif
      call SDL_UnlockMutex(q%m)
      ! a child that ended while a program it started still holds the pipe: what it wrote is read for 100 ms more
      if (child_ended .and. SDL_GetTicksNS() - ended > LINGER) exit
#ifdef _WIN32
      call SDL_Delay(5_c_int32_t) ! the pipe is in PIPE_NOWAIT mode: no handle to wait on
#else
      if (fd >= 0_c_int) then
         pfd(1)%fd = fd
         pfd(1)%events = C_POLLIN
         pfd(1)%revents = 0
         r = c_poll(pfd, 1_c_long, 50_c_int)
      else
         call SDL_Delay(5_c_int32_t)
      endif
#endif
   enddo
   ! wait for the end (a closed pipe comes first), up to the stop request
   do
      call SDL_LockMutex(q%m)
      call check_exit(q)
      leave = q%exited .or. SDL_GetAtomicInt(q%stop) /= 0_c_int
      if (leave) q%eof = .true.
      call SDL_UnlockMutex(q%m)
      if (leave) exit
      call SDL_Delay(5_c_int32_t)
   enddo
   call os_wake()
   rc = 0_c_int
   endfunction reader_main

   ! ---- ending captured children -------------------------------------------------------------------------------------
   recursive function polite_kill(q) result(ok)
   !< A captured child asked to end: SIGTERM on POSIX; on Windows WM_CLOSE to its windows, or without windows
   !< TerminateProcess (not SDL's console break: it reaches this program's whole console). The record locked.
   type(process_rec), intent(inout) :: q   !< Process.
   logical(c_bool)                  :: ok  !< The system accepted.
#ifdef _WIN32
   type(close_request), target      :: req !< The windows' walk's data.
   integer(c_int)                   :: r   !< EnumWindows' answer (not used).

   req%pid = int(q%pid, c_int32_t)
   req%posted = 0_c_int32_t
   r = w_enum_windows(c_funloc(close_window_of), c_loc(req))
   ok = .true.
   if (req%posted == 0_c_int32_t) ok = SDL_KillProcess(q%p, .true._c_bool)
#else
   ok = SDL_KillProcess(q%p, .false._c_bool)
#endif
   endfunction polite_kill

#ifdef _WIN32
   recursive function close_window_of(hwnd, data) result(go_on) bind(C)
   !< EnumWindows' callback: a window of the child's (`data`, a close_request) asked to close; the walk goes on.
   type(c_ptr), value         :: hwnd   !< HWND.
   type(c_ptr), value         :: data   !< The close_request.
   integer(c_int)             :: go_on  !< TRUE: the next window.
   type(close_request), pointer :: req  !< The request.
   integer(c_int32_t)         :: owner  !< The window's process.
   integer(c_int32_t)         :: tid    !< Its thread (not used).

   go_on = 1_c_int
   call c_f_pointer(data, req)
   owner = 0_c_int32_t
   tid = w_get_window_thread_process_id(hwnd, owner)
   if (owner /= req%pid) return
   if (w_post_message(hwnd, W_WM_CLOSE, 0_c_intptr_t, 0_c_intptr_t) /= 0_c_int) req%posted = req%posted + 1_c_int32_t
   endfunction close_window_of

#endif
   recursive subroutine finish_captured(q)
   !< Kill a captured child and wait for its end (100 ms after a polite request, then by force); join the reader;
   !< release SDL's process. For release, shutdown and exit.
   type(process_rec), intent(inout) :: q    !< Process.
   integer(c_int)                   :: i    !< Wait.
   integer(c_int)                   :: old  !< An atomic's previous value.
   logical(c_bool)                  :: ok   !< SDL's answer (not used).
   logical                          :: done !< The child has ended.

   call SDL_LockMutex(q%m)
   call check_exit(q)
   if (.not. q%exited .and. c_associated(q%p)) then
      ok = polite_kill(q)
      q%killed = .true.
   endif
   call SDL_UnlockMutex(q%m)
   do i = 1_c_int, 20_c_int
      call SDL_LockMutex(q%m)
      call check_exit(q)
      done = q%exited
      call SDL_UnlockMutex(q%m)
      if (done) exit
      call SDL_Delay(5_c_int32_t)
   enddo
   call SDL_LockMutex(q%m)
   call check_exit(q)
   if (.not. q%exited .and. c_associated(q%p)) ok = SDL_KillProcess(q%p, .true._c_bool)
   call SDL_UnlockMutex(q%m)
   do i = 1_c_int, 1000_c_int ! reaped by check_exit (SDL_WaitProcess): no zombie; at most 5 s
      call SDL_LockMutex(q%m)
      call check_exit(q)
      done = q%exited .or. .not. c_associated(q%p)
      call SDL_UnlockMutex(q%m)
      if (done) exit
      call SDL_Delay(5_c_int32_t)
   enddo
   old = SDL_SetAtomicInt(q%stop, 1_c_int)
   if (c_associated(q%reader)) call SDL_WaitThread(q%reader, c_null_ptr)
   q%reader = c_null_ptr
   call SDL_LockMutex(q%m)
   if (c_associated(q%p)) call SDL_DestroyProcess(q%p)
   q%p = c_null_ptr
   q%io = c_null_ptr
   call SDL_UnlockMutex(q%m)
   endsubroutine finish_captured

   recursive subroutine release_all_captured()
   !< Finish every captured process (they stay registered, ended).
   type(process_slot), allocatable :: all(:) !< The captured ones.
   integer(c_int)                  :: k      !< Entry.
   integer(c_int)                  :: n      !< Captured ones.

   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) return
   call SDL_LockMutex(reg_m)
   allocate(all(max(nreg, 1_c_int)))
   n = 0_c_int
   do k = 1_c_int, nreg
      if (.not. reg(k)%q%detached) then
         n = n + 1_c_int
         all(n)%q => reg(k)%q
      endif
   enddo
   call SDL_UnlockMutex(reg_m)
   do k = 1_c_int, n
      call finish_captured(all(k)%q)
   enddo
   endsubroutine release_all_captured

   ! ---- the native hooks (fig_set_process_hooks) and the exit handler ------------------------------------------------
   recursive function processes_busy(output) result(n) bind(C, name='figure_os_process_processes_busy')
   !< Processes still at work: one that has not exited, a captured one whose output has not ended (the reader has not
   !< read it all), and with output /= 0 a captured one whose output the program has not taken. The capture's "wait"
   !< holds its frames until there are none.
   integer(c_int), value      :: output !< Count output not taken.
   integer(c_int)             :: n      !< Processes.
   integer(c_int)             :: k      !< Entry.
   type(process_rec), pointer :: q      !< Process.

   n = 0_c_int
   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) return
   call SDL_LockMutex(reg_m)
   do k = 1_c_int, nreg
      q => reg(k)%q
      call SDL_LockMutex(q%m)
      call check_exit(q)
      if (.not. q%exited) then
         n = n + 1_c_int
      elseif (.not. q%detached) then
         if (.not. q%eof .or. (output /= 0_c_int .and. q%nout > 0_c_long_long)) n = n + 1_c_int
      endif
      call SDL_UnlockMutex(q%m)
   enddo
   call SDL_UnlockMutex(reg_m)
   endfunction processes_busy

   recursive subroutine processes_shutdown() bind(C, name='figure_os_process_processes_shutdown')
   !< fig_shutdown: the captured children end with the program (before SDL_Quit).

   call release_all_captured()
   endsubroutine processes_shutdown

   recursive subroutine processes_at_exit() bind(C, name='figure_os_process_processes_at_exit')
   !< The program's exit: the captured children still running are killed.

   call release_all_captured()
   endsubroutine processes_at_exit

   ! ---- the seam -----------------------------------------------------------------------------------------------------
   recursive function os_process_start(id, args, arg_lens, nargs, cwd, cwd_len, env, env_lens, nenv, merge_stderr,    &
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
   type(string), allocatable           :: a(:)         !< Arguments.
   type(string), allocatable           :: e(:)         !< Environment entries.
   type(string)                        :: parts(3)     !< An entry cut at its first '='.
   character(len=:), allocatable       :: dir          !< Working directory.
   character(len=:), allocatable       :: logf         !< Log file.
   type(process_rec), pointer          :: q            !< The new process.
   integer(c_int)                      :: k            !< Entry.

   id = 0_c_int
   if (nargs < 1_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'process: no program given (args is empty)')
      return
   endif
   call unpack(args, arg_lens, nargs, a)
   if (a(1)%len() == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, "process: the program's name is empty")
      return
   endif
   call unpack(env, env_lens, nenv, e)
   do k = 1_c_int, nenv
      parts = e(k)%partition(sep='=')
      if (parts(2)%len() == 0 .or. parts(1)%len() == 0) then
         status = os_fail(FIG_ERR_ARGUMENT, "process: environment entry '"//e(k)%chars()//"' is not NAME=value")
         return
      endif
   enddo
   dir = bytes_text(cwd, cwd_len)
   logf = bytes_text(log, log_len)
   if (detached /= 0_c_int .and. len(logf) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'process: a detached process needs log_file')
      return
   endif
   if (detached == 0_c_int .and. len(logf) > 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'process: log_file is for detached processes (captured output is polled)')
      return
   endif
   if (.not. registry_ready()) then
      status = os_fail(FIG_ERR_FAILED, 'process: '//os_sdl_error())
      return
   endif
   allocate(q)
   q%detached = detached /= 0_c_int
   q%log = logf
   q%m = SDL_CreateMutex()
   if (.not. c_associated(q%m)) then
      status = os_fail(FIG_ERR_FAILED, 'process: '//os_sdl_error())
      deallocate(q)
      return
   endif
#ifndef _WIN32
   if (q%detached) then
      status = start_detached_posix(a, dir, e, merge_stderr /= 0_c_int, logf, q%pid)
      if (status /= FIG_OK) then
         call SDL_DestroyMutex(q%m)
         deallocate(q)
         return
      endif
   endif
#endif
   if (.not. q%detached .or. q%pid == 0_c_long_long) then
      status = start_sdl(q, a, dir, e, merge_stderr /= 0_c_int, logf)
      if (status /= FIG_OK) then
         call SDL_DestroyMutex(q%m)
         deallocate(q)
         return
      endif
   endif
   call registry_add(q, id)
   status = FIG_OK
   endfunction os_process_start

   recursive function start_sdl(q, a, dir, e, merge, logf) result(status)
   !< Start the process with SDL3: captured (its reader thread started), or (Windows) detached in SDL's background
   !< mode with the output redirected to the log file.
   type(process_rec), pointer, intent(in) :: q        !< Process.
   type(string),               intent(in) :: a(:)     !< Arguments.
   character(len=*),           intent(in) :: dir      !< Working directory ('' the program's).
   type(string),               intent(in) :: e(:)     !< Environment entries, NAME=value.
   logical,                    intent(in) :: merge    !< Standard error with the output.
   character(len=*),           intent(in) :: logf     !< Log file (detached).
   integer(c_int)                         :: status   !< Status.
   type(string), allocatable              :: w(:)     !< The arguments started: `a`, or the shell's (`in_folder`).
   type(c_text), allocatable, target      :: texts(:) !< Them, NUL-terminated.
   type(c_ptr),  allocatable, target      :: argv(:)  !< Their addresses, NULL last.
   type(string)                           :: parts(3) !< An entry cut at its first '='.
   integer(c_int32_t)                     :: props    !< Process properties.
   type(c_ptr)                            :: envp     !< SDL_Environment (NULL: the program's).
   type(c_ptr)                            :: p        !< SDL_Process.
   type(c_ptr)                            :: logio    !< Windows: the log file as a stream.
   character(len=:), allocatable          :: err      !< SDL's error.
   integer                                :: k        !< Entry.
   integer(c_int)                         :: code     !< Exit code.
   integer(c_int32_t)                     :: tprops   !< Thread properties.
   logical(c_bool)                        :: ok       !< SDL's answer (not used).
#ifdef _WIN32
   type(c_ptr)                            :: logh     !< Windows: the log file's handle.
   type(c_ptr)                            :: wide     !< Windows: its name, UTF-16.
   type(sdl_io_interface)                 :: iface    !< Windows: the stream's functions.
#endif

   call in_folder(a, dir, w, err)
   if (len(err) > 0) then
      status = os_fail(FIG_ERR_FAILED, "process: cannot start '"//a(1)%chars()//"': "//err)
      return
   endif
   allocate(texts(size(w)), argv(size(w) + 1))
   do k = 1, size(w)
      call to_c_text(w(k)%chars(), texts(k))
      argv(k) = c_loc(texts(k)%s)
   enddo
   argv(size(w) + 1) = c_null_ptr
   props = SDL_CreateProperties()
   if (props == 0_c_int32_t) then
      status = os_fail(FIG_ERR_FAILED, 'process: '//os_sdl_error())
      return
   endif
   ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_ARGS_POINTER), c_loc(argv))
   if (len(dir) > 0) ok = SDL_SetStringProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_WORKING_DIRECTORY_STRING),  &
                                                os_cstr(dir))
   envp = c_null_ptr
   if (size(e) > 0) then
      envp = SDL_CreateEnvironment(.true._c_bool)
      do k = 1, size(e)
         parts = e(k)%partition(sep='=')
         ok = SDL_SetEnvironmentVariable(envp, os_cstr(parts(1)%chars()), os_cstr(parts(3)%chars()), .true._c_bool)
      enddo
      ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_ENVIRONMENT_POINTER), envp)
   endif
   ok = SDL_SetNumberProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDIN_NUMBER),                                 &
                              int(SDL_PROCESS_STDIO_NULL, c_int64_t))
   logio = c_null_ptr
#ifdef _WIN32
   logh = transfer(W_INVALID_HANDLE, logh)
   if (q%detached) then
      wide = SDL_iconv_string(os_cstr('UTF-16LE'), os_cstr('UTF-8'), os_cstr(logf), int(len(logf) + 1, c_size_t))
      logh = w_create_file(wide, W_GENERIC_WRITE, W_FILE_SHARE_ALL, c_null_ptr, W_CREATE_ALWAYS,                   &
                           W_FILE_ATTRIBUTE_NORMAL, c_null_ptr)
      call SDL_free(wide)
      if (transfer(logh, 0_c_int64_t) == W_INVALID_HANDLE) then
         call SDL_DestroyProperties(props)
         if (c_associated(envp)) call SDL_DestroyEnvironment(envp)
         status = os_fail(FIG_ERR_FAILED, "process: cannot write the log file '"//logf//"'")
         return
      endif
      iface%version = int(storage_size(iface) / 8, c_int32_t)
      iface%size = c_null_funptr
      iface%seek = c_null_funptr
      iface%read = c_null_funptr
      iface%write = c_null_funptr
      iface%flush = c_null_funptr
      iface%close = c_funloc(io_close)
      logio = SDL_OpenIO(iface, c_null_ptr)
      if (c_associated(logio)) ok = SDL_SetPointerProperty(SDL_GetIOProperties(logio),                             &
                                                          os_cstr(SDL_PROP_IOSTREAM_WINDOWS_HANDLE_POINTER), logh)
      ok = SDL_SetBooleanProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_BACKGROUND_BOOLEAN), .true._c_bool)
      ok = SDL_SetNumberProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDOUT_NUMBER),                             &
                                 int(SDL_PROCESS_STDIO_REDIRECT, c_int64_t))
      ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDOUT_POINTER), logio)
      if (merge) then
         ok = SDL_SetNumberProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDERR_NUMBER),                          &
                                    int(SDL_PROCESS_STDIO_REDIRECT, c_int64_t))
         ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDERR_POINTER), logio)
      else
         ok = SDL_SetNumberProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDERR_NUMBER),                          &
                                    int(SDL_PROCESS_STDIO_NULL, c_int64_t))
      endif
   else
#endif
      ok = SDL_SetNumberProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDOUT_NUMBER),                             &
                                 int(SDL_PROCESS_STDIO_APP, c_int64_t))
      if (merge) ok = SDL_SetBooleanProperty(props, os_cstr(SDL_PROP_PROCESS_CREATE_STDERR_TO_STDOUT_BOOLEAN),     &
                                             .true._c_bool)
#ifdef _WIN32
   endif
#endif
   p = SDL_CreateProcessWithProperties(props)
   err = ''
   if (.not. c_associated(p)) err = os_sdl_error()
   call SDL_DestroyProperties(props)
   if (c_associated(envp)) call SDL_DestroyEnvironment(envp)
   if (c_associated(logio)) ok = SDL_CloseIO(logio)
#ifdef _WIN32
   if (transfer(logh, 0_c_int64_t) /= W_INVALID_HANDLE) code = w_close_handle(logh)
#endif
   if (.not. c_associated(p)) then
      status = os_fail(FIG_ERR_FAILED, "process: cannot start '"//a(1)%chars()//"': "//err)
      return
   endif
   q%pid = int(SDL_GetNumberProperty(SDL_GetProcessProperties(p), os_cstr(SDL_PROP_PROCESS_PID_NUMBER), 0_c_int64_t), &
               c_long_long)
   if (q%detached) then
#ifdef _WIN32
      q%handle = w_open_process(ior(W_SYNCHRONIZE, W_PROCESS_QUERY_LIMITED_INFORMATION), 0_c_int,                  &
                                int(q%pid, c_int32_t))
#endif
      call SDL_DestroyProcess(p) ! the child goes on
   else
      q%p = p
      q%io = SDL_GetProcessOutput(p)
      if (.not. c_associated(q%io)) then
         err = os_sdl_error()
         ok = SDL_KillProcess(p, .true._c_bool)
         code = 0_c_int
         ok = SDL_WaitProcess(p, .true._c_bool, code)
         call SDL_DestroyProcess(p)
         status = os_fail(FIG_ERR_FAILED, 'process: no output stream: '//err)
         return
      endif
      tprops = SDL_CreateProperties()
      ok = SDL_SetPointerProperty(tprops, os_cstr(SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER),                   &
                                  transfer(c_funloc(reader_main), c_null_ptr)) ! a function as SDL takes it
      ok = SDL_SetStringProperty(tprops, os_cstr(SDL_PROP_THREAD_CREATE_NAME_STRING), os_cstr('figure process'))
      ok = SDL_SetPointerProperty(tprops, os_cstr(SDL_PROP_THREAD_CREATE_USERDATA_POINTER), c_loc(q))
      q%reader = SDL_CreateThreadWithPropertiesRuntime(tprops, os_begin_thread(), os_end_thread())
      call SDL_DestroyProperties(tprops)
      if (.not. c_associated(q%reader)) then
         err = os_sdl_error()
         ok = SDL_KillProcess(p, .true._c_bool)
         code = 0_c_int
         ok = SDL_WaitProcess(p, .true._c_bool, code)
         call SDL_DestroyProcess(p)
         q%p = c_null_ptr
         status = os_fail(FIG_ERR_FAILED, 'process: cannot start a reader thread: '//err)
         return
      endif
   endif
   status = FIG_OK
   endfunction start_sdl

   recursive subroutine in_folder(a, dir, w, err)
   !< The arguments that start `a` in the folder `dir`: `a` itself with an SDL that has the process property (3.4), or
   !< without a folder; with an older one `/bin/sh -c 'cd ... && exec ...'`, the folder and the program checked first,
   !< so that a wrong one is an error of the start, as with the property.
   type(string),                  intent(in)  :: a(:) !< Arguments.
   character(len=*),              intent(in)  :: dir  !< Folder ('' the program's).
   type(string), allocatable,     intent(out) :: w(:) !< Arguments to start.
   character(len=:), allocatable, intent(out) :: err  !< Error ('' none).
   integer, parameter                         :: SHIM = 5 !< The shell's arguments before `a`.
   integer                                    :: first !< The shell's arguments before `a`, here.
   integer                                    :: k     !< Argument.
#ifndef _WIN32
   type(string)                               :: path_env !< PATH.
   character(len=:), allocatable              :: exe      !< The program's file.
   character(len=:), allocatable              :: folder   !< The folder, never an option of `cd`.
#endif

   err = ''
   first = 0
   if (len(dir) > 0 .and. SDL_GetVersion() < SDL_WITH_FOLDER) first = SHIM
#ifdef _WIN32
   if (first > 0) err = 'a working folder needs SDL 3.4 or newer'
   first = 0
#endif
   allocate(w(first + size(a)))
   do k = 1, size(a)
      w(first + k) = a(k)
   enddo
#ifndef _WIN32
   if (first == 0) return
   folder = dir
   if (dir(1:1) /= '/') folder = './'//dir ! not `-`, nor a name searched in CDPATH
   if (c_access(os_cstr(folder//'/.'), C_X_OK) /= 0_c_int) then
      err = "the folder '"//dir//"': "//os_strerror(os_errno())
      return
   endif
   path_env = os_from_c(SDL_GetEnvironmentVariable(SDL_GetEnvironment(), os_cstr('PATH')))
   exe = find_executable(a(1), path_env)
   if (len(exe) == 0) then
      err = 'not found in PATH'
      return
   endif
   if (exe(1:1) /= '/') exe = folder//'/'//exe ! a relative name is the folder's
   if (c_access(os_cstr(exe), C_X_OK) /= 0_c_int) then
      err = os_strerror(os_errno())
      return
   endif
   w(1) = '/bin/sh'
   w(2) = '-c'
   w(3) = 'cd "$1" && shift && exec "$@"'
   w(4) = 'sh'
   w(5) = folder
#endif
   endsubroutine in_folder

#ifdef _WIN32
   recursive function io_close(userdata) result(ok) bind(C, name='figure_os_process_io_close')
   !< Windows: the log stream's close (the handle is closed by start_sdl).
   type(c_ptr), value :: userdata !< Unused.
   logical(c_bool)    :: ok       !< Success.

   ok = .true._c_bool
   endfunction io_close
#else
   recursive function start_detached_posix(a, cwd, e, merge, logf, pid) result(status)
   !< Detached, POSIX: fork; the child calls setsid and forks again; the grandchild redirects its output to the log
   !< file, changes directory and execs; the child writes the grandchild's pid to a pipe and ends at once. An exec that
   !< fails is reported through a close-on-exec pipe. Everything the children use is made before the fork: between
   !< fork and exec only async-signal-safe calls, no allocation.
   type(string),         intent(in)  :: a(:)        !< Arguments.
   character(len=*),     intent(in)  :: cwd         !< Working directory ('' the program's).
   type(string),         intent(in)  :: e(:)        !< Environment entries, NAME=value.
   logical,              intent(in)  :: merge       !< Standard error with the output (else to /dev/null).
   character(len=*),     intent(in)  :: logf        !< Log file.
   integer(c_long_long), intent(out) :: pid         !< The grandchild's pid.
   integer(c_int)                    :: status      !< Status.
   type(c_text), allocatable, target :: texts(:)    !< The arguments, NUL-terminated.
   type(c_ptr),  allocatable, target :: argv(:)     !< Their addresses, NULL last.
   type(string)                      :: parts(3)    !< An entry cut at its first '='.
   type(string)                      :: path_env    !< PATH.
   type(c_ptr)                       :: envs        !< SDL_Environment: the program's, with `e`.
   type(c_ptr)                       :: envp        !< Its variables (char**, one SDL_free).
   character(len=:), allocatable     :: exe         !< The program's file.
   character(kind=c_char, len=:), allocatable, target :: exe_c  !< ... NUL-terminated.
   character(kind=c_char, len=:), allocatable, target :: dir_c  !< The working directory, NUL-terminated.
   character(kind=c_char, len=:), allocatable, target :: null_c !< /dev/null, NUL-terminated.
   type(c_ptr)                       :: logio       !< The log file (created or truncated by SDL).
   integer(c_int)                    :: out         !< Its descriptor.
   integer(c_int)                    :: in          !< /dev/null for reading.
   integer(c_int)                    :: nul         !< /dev/null for writing (the grandchild's standard error).
   integer(c_int)                    :: pid_pipe(2) !< The grandchild's pid: read end, write end.
   integer(c_int)                    :: err_pipe(2) !< The exec's errno: read end, write end.
   integer(c_long)                   :: max_fd      !< Descriptors to close in the grandchild.
   integer(c_int)                    :: child       !< The child's pid.
   integer(c_int)                    :: grandchild  !< The grandchild's pid.
   integer(c_int)                    :: st          !< waitpid's status.
   integer(c_int)                    :: f           !< Descriptor.
   integer(c_int)                    :: r           !< An answer.
   integer(c_long)                   :: got         !< read's answer for the pid.
   integer(c_long)                   :: got_e       !< read's answer for the errno.
   integer(c_long_long),     target  :: g           !< The grandchild's pid, through the pipe.
   integer(c_int),           target  :: ee          !< An errno, through the pipe.
   logical                           :: has_dir     !< A working directory is given.
   logical(c_bool)                   :: ok          !< SDL's answer (not used).
   integer                           :: k           !< Entry.

   pid = 0_c_long_long
   envs = SDL_CreateEnvironment(.true._c_bool)
   do k = 1, size(e)
      parts = e(k)%partition(sep='=')
      ok = SDL_SetEnvironmentVariable(envs, os_cstr(parts(1)%chars()), os_cstr(parts(3)%chars()), .true._c_bool)
   enddo
   path_env = '/usr/bin:/bin'
   if (c_associated(SDL_GetEnvironmentVariable(envs, os_cstr('PATH')))) &
      path_env = os_from_c(SDL_GetEnvironmentVariable(envs, os_cstr('PATH')))
   exe = find_executable(a(1), path_env)
   if (len(exe) == 0) then
      call SDL_DestroyEnvironment(envs)
      status = os_fail(FIG_ERR_FAILED, "process: cannot start '"//a(1)%chars()//"': not found in PATH")
      return
   endif
   logio = SDL_IOFromFile(os_cstr(logf), os_cstr('wb'))
   if (.not. c_associated(logio)) then
      call SDL_DestroyEnvironment(envs)
      status = os_fail(FIG_ERR_FAILED, "process: cannot write the log file '"//logf//"': "//os_sdl_error())
      return
   endif
   out = int(SDL_GetNumberProperty(SDL_GetIOProperties(logio), os_cstr(SDL_PROP_IOSTREAM_FILE_DESCRIPTOR_NUMBER),    &
                                   -1_c_int64_t), c_int)
   if (out < 0_c_int) then
      ok = SDL_CloseIO(logio)
      call SDL_DestroyEnvironment(envs)
      status = os_fail(FIG_ERR_FAILED, "process: cannot write the log file '"//logf//"': no file descriptor")
      return
   endif
   r = c_ioctl(out, C_FIOCLEX)
   envp = SDL_GetEnvironmentVariables(envs)
   call SDL_DestroyEnvironment(envs)
   allocate(texts(size(a)), argv(size(a) + 1))
   do k = 1, size(a)
      call to_c_text(a(k)%chars(), texts(k))
      argv(k) = c_loc(texts(k)%s)
   enddo
   argv(size(a) + 1) = c_null_ptr
   exe_c = exe//c_null_char
   null_c = '/dev/null'//c_null_char
   has_dir = len(cwd) > 0
   dir_c = cwd//c_null_char
   in = c_open(null_c, C_O_RDONLY)
   if (in >= 0_c_int) r = c_ioctl(in, C_FIOCLEX)
   if (c_pipe(pid_pipe) /= 0_c_int) then
      status = os_fail(FIG_ERR_FAILED, 'process: pipe: '//os_strerror(os_errno()))
      call close_all(.false., .false.)
      return
   endif
   if (c_pipe(err_pipe) /= 0_c_int) then
      status = os_fail(FIG_ERR_FAILED, 'process: pipe: '//os_strerror(os_errno()))
      call close_all(.true., .false.)
      return
   endif
   r = c_ioctl(err_pipe(2), C_FIOCLEX)
   r = c_ioctl(pid_pipe(1), C_FIOCLEX)
   r = c_ioctl(err_pipe(1), C_FIOCLEX)
   max_fd = c_sysconf(C_SC_OPEN_MAX)
   if (max_fd < 0_c_long .or. max_fd > 65536_c_long) max_fd = 65536_c_long
   child = c_fork()
   if (child < 0_c_int) then
      status = os_fail(FIG_ERR_FAILED, 'process: fork: '//os_strerror(os_errno()))
      call close_all(.true., .true.)
      return
   endif
   if (child == 0_c_int) then ! only async-signal-safe calls from here
      r = c_setsid()
      grandchild = c_fork()
      if (grandchild == 0_c_int) then
         if (in >= 0_c_int) r = c_dup2(in, 0_c_int)
         r = c_dup2(out, 1_c_int)
         if (merge) then
            r = c_dup2(out, 2_c_int)
         elseif (in >= 0_c_int) then
            nul = c_open(null_c, C_O_WRONLY)
            if (nul >= 0_c_int) r = c_dup2(nul, 2_c_int)
         endif
         do f = 3_c_int, int(max_fd, c_int) - 1_c_int
            if (f /= err_pipe(2)) r = c_close(f)
         enddo
         ee = 0_c_int
         if (has_dir) then
            if (c_chdir(dir_c) /= 0_c_int) ee = os_errno()
         endif
         if (ee == 0_c_int) then
            r = c_execve(exe_c, argv, envp)
            ee = os_errno()
         endif
         got = c_write(err_pipe(2), c_loc(ee), 4_c_size_t)
         call c_exit_now(127_c_int)
      endif
      g = int(grandchild, c_long_long)
      got = c_write(pid_pipe(2), c_loc(g), 8_c_size_t)
      call c_exit_now(0_c_int)
   endif
   ok = SDL_CloseIO(logio)
   if (in >= 0_c_int) r = c_close(in)
   r = c_close(pid_pipe(2))
   r = c_close(err_pipe(2))
   st = 0_c_int
   do
      if (c_waitpid(child, st, 0_c_int) >= 0_c_int) exit
      if (os_errno() /= C_EINTR) exit
   enddo
   g = -1_c_long_long
   got = c_read(pid_pipe(1), c_loc(g), 8_c_size_t)
   r = c_close(pid_pipe(1))
   ee = 0_c_int
   do
      got_e = c_read(err_pipe(1), c_loc(ee), 4_c_size_t)
      if (got_e >= 0_c_long) exit
      if (os_errno() /= C_EINTR) exit
   enddo
   r = c_close(err_pipe(1))
   call SDL_free(envp)
   if (got /= 8_c_long .or. g <= 0_c_long_long) then
      status = os_fail(FIG_ERR_FAILED, "process: cannot start '"//a(1)%chars()//"': fork failed")
      return
   endif
   if (got_e == 4_c_long) then
      status = os_fail(FIG_ERR_FAILED, "process: cannot start '"//a(1)%chars()//"': "//os_strerror(ee))
      return
   endif
   pid = g
   status = FIG_OK
   contains
      recursive subroutine close_all(pid_pipe_made, err_pipe_made)
      !< Close what was opened before a failure (the pipes made so far), free the environment.
      logical, intent(in) :: pid_pipe_made !< pid_pipe is open.
      logical, intent(in) :: err_pipe_made !< err_pipe is open.
      integer(c_int)      :: rr            !< close's answer.

      ok = SDL_CloseIO(logio)
      if (in >= 0_c_int) rr = c_close(in)
      if (pid_pipe_made) then
         rr = c_close(pid_pipe(1))
         rr = c_close(pid_pipe(2))
      endif
      if (err_pipe_made) then
         rr = c_close(err_pipe(1))
         rr = c_close(err_pipe(2))
      endif
      call SDL_free(envp)
      endsubroutine close_all
   endfunction start_detached_posix

   recursive function find_executable(name, path_env) result(exe)
   !< The executable for argv(1), searched in PATH as execvp would, before the fork (execve is async-signal-safe,
   !< execvp is not): a name holding '/' is itself; '' when not found.
   type(string), intent(in)      :: name     !< Program.
   type(string), intent(in)      :: path_env !< PATH.
   character(len=:), allocatable :: exe      !< Its file.
   type(string), allocatable     :: dirs(:)  !< PATH's folders.
   type(sdl_path_info)           :: info     !< A candidate's type.
   character(len=:), allocatable :: f        !< A candidate.
   character(len=:), allocatable :: d        !< A folder.
   integer                       :: k        !< Folder.

   if (name%index('/') > 0) then
      exe = name%chars()
      return
   endif
   exe = ''
   call path_env%split(tokens=dirs, sep=':', keep_empty=.true.)
   do k = 1, size(dirs)
      d = '.'
      if (dirs(k)%len() > 0) d = dirs(k)%chars()
      f = d//'/'//name%chars()
      if (.not. SDL_GetPathInfo(os_cstr(f), info)) cycle
      if (info%type /= SDL_PATHTYPE_FILE) cycle
      if (c_access(os_cstr(f), C_X_OK) /= 0_c_int) cycle
      exe = f
      return
   enddo
   endfunction find_executable
#endif

   recursive function os_process_pending(id, length, running) result(status)
   !< Bytes ready to take (complete lines; all of them once it ended) and whether it runs.
   integer(c_int),       value       :: id      !< Handle.
   integer(c_long_long), intent(out) :: length  !< Bytes ready [bytes].
   integer(c_int),       intent(out) :: running !< 1 while running.
   integer(c_int)                    :: status  !< Status: FIG_OK or FIG_ERR_STATE.
   type(process_rec), pointer        :: q       !< Process.
   integer(c_long_long)              :: i       !< Byte.
   integer(c_long_long)              :: n       !< Bytes appended to the log.
   integer(c_long_long)              :: last    !< The last newline among them.
   integer(c_int64_t)                :: size    !< The log's size.
   type(c_ptr)                       :: f       !< The log.
   character(kind=c_char), allocatable :: tail(:) !< Its bytes not taken.
   integer(c_int64_t)                :: at      !< SDL_SeekIO's answer.
   logical(c_bool)                   :: ok      !< SDL's answer (not used).

   length = 0_c_long_long
   running = 0_c_int
   q => lock_find(id)
   if (.not. associated(q)) then
      status = os_fail(FIG_ERR_STATE, 'process: not started')
      return
   endif
   status = FIG_OK
   call SDL_LockMutex(q%m)
   call check_exit(q)
   if (.not. q%detached) then
      running = merge(0_c_int, 1_c_int, q%eof)
      if (q%eof) then
         length = q%nout
      else
         do i = q%nout, 1_c_long_long, -1_c_long_long
            if (q%out(i:i) == achar(10, c_char)) exit
         enddo
         length = max(i, 0_c_long_long)
      endif
   else
      running = merge(0_c_int, 1_c_int, q%exited)
      f = SDL_IOFromFile(os_cstr(q%log), os_cstr('rb'))
      if (c_associated(f)) then ! not created yet: nothing
         size = SDL_GetIOSize(f)
         if (size < q%offset) q%offset = 0_c_long_long ! truncated: read it again
         n = size - q%offset
         if (n > 0_c_long_long .and. .not. q%exited) then ! complete lines only while it runs
            allocate(tail(n))
            at = SDL_SeekIO(f, int(q%offset, c_int64_t), SDL_IO_SEEK_SET)
            n = int(SDL_ReadIO(f, tail, int(n, c_size_t)), c_long_long)
            last = 0_c_long_long
            do i = n, 1_c_long_long, -1_c_long_long
               if (tail(i) == achar(10, c_char)) then
                  last = i
                  exit
               endif
            enddo
            n = last
         endif
         ok = SDL_CloseIO(f)
         length = max(n, 0_c_long_long)
      endif
   endif
   call SDL_UnlockMutex(q%m)
   call unlock_registry()
   endfunction os_process_pending

   recursive function os_process_take(id, buf, length, got) result(status)
   !< Copy out up to `length` bytes of output (as given by os_process_pending).
   integer(c_int),         value       :: id     !< Handle.
   character(kind=c_char), intent(out) :: buf(*) !< Buffer.
   integer(c_long_long),   value       :: length !< Its size [bytes].
   integer(c_long_long),   intent(out) :: got    !< Bytes copied [bytes].
   integer(c_int)                      :: status !< Status: FIG_OK or FIG_ERR_*.
   type(process_rec), pointer          :: q      !< Process.
   character(kind=c_char, len=:), allocatable :: rest !< The bytes left.
   integer(c_long_long)                :: n      !< Bytes taken.
   integer(c_long_long)                :: i      !< Byte.
   type(c_ptr)                         :: f      !< The log.
   integer(c_int64_t)                  :: at     !< SDL_SeekIO's answer.
   logical(c_bool)                     :: ok     !< SDL's answer (not used).

   got = 0_c_long_long
   q => lock_find(id)
   if (.not. associated(q)) then
      status = os_fail(FIG_ERR_STATE, 'process: not started')
      return
   endif
   status = FIG_OK
   if (length > 0_c_long_long) then
      call SDL_LockMutex(q%m)
      if (.not. q%detached) then
         n = min(length, q%nout)
         do i = 1_c_long_long, n
            buf(i) = q%out(i:i)
         enddo
         if (n < q%nout) then
            rest = q%out(n + 1:q%nout)
            q%out(1:len(rest)) = rest
         endif
         q%nout = q%nout - n
         got = n
      else
         f = SDL_IOFromFile(os_cstr(q%log), os_cstr('rb'))
         if (.not. c_associated(f)) then
            status = os_fail(FIG_ERR_FAILED, "process: cannot read the log file '"//q%log//"'")
         else
            at = SDL_SeekIO(f, int(q%offset, c_int64_t), SDL_IO_SEEK_SET)
            n = int(SDL_ReadIO(f, buf, int(length, c_size_t)), c_long_long)
            ok = SDL_CloseIO(f)
            q%offset = q%offset + n
            got = n
         endif
      endif
      call SDL_UnlockMutex(q%m)
   endif
   call unlock_registry()
   endfunction os_process_take

   recursive function os_process_info(id, running, exited, code, killed, pid, detached) result(status)
   !< The state of a process.
   integer(c_int),       value       :: id       !< Handle.
   integer(c_int),       intent(out) :: running  !< 1 while running (captured: until its output is all read).
   integer(c_int),       intent(out) :: exited   !< 1 once it ended.
   integer(c_int),       intent(out) :: code     !< Exit code (captured).
   integer(c_int),       intent(out) :: killed   !< 1 when it ended after a kill.
   integer(c_long_long), intent(out) :: pid      !< Process id.
   integer(c_int),       intent(out) :: detached !< 1 if detached.
   integer(c_int)                    :: status   !< Status: FIG_OK or FIG_ERR_STATE.
   type(process_rec), pointer        :: q        !< Process.

   running = 0_c_int
   exited = 0_c_int
   code = 0_c_int
   killed = 0_c_int
   pid = 0_c_long_long
   detached = 0_c_int
   q => lock_find(id)
   if (.not. associated(q)) then
      status = os_fail(FIG_ERR_STATE, 'process: not started')
      return
   endif
   call SDL_LockMutex(q%m)
   call check_exit(q)
   if (q%detached) then
      running = merge(0_c_int, 1_c_int, q%exited)
   else
      running = merge(0_c_int, 1_c_int, q%eof)
   endif
   exited = merge(1_c_int, 0_c_int, q%exited)
   code = q%code
   killed = merge(1_c_int, 0_c_int, q%killed)
   pid = q%pid
   detached = merge(1_c_int, 0_c_int, q%detached)
   call SDL_UnlockMutex(q%m)
   call unlock_registry()
   status = FIG_OK
   endfunction os_process_info

   recursive function os_process_kill(id, force) result(status)
   !< Ask a process to end (force: at once); an ended one: nothing to do.
   integer(c_int), value      :: id     !< Handle.
   integer(c_int), value      :: force  !< 1: SIGKILL / TerminateProcess.
   integer(c_int)             :: status !< Status: FIG_OK or FIG_ERR_*.
   type(process_rec), pointer :: q      !< Process.
   logical                    :: ok     !< The system accepted.
#ifdef _WIN32
   type(c_ptr)                :: h      !< The child's handle.
   integer(c_int)             :: r      !< An answer.
#endif

   q => lock_find(id)
   if (.not. associated(q)) then
      status = os_fail(FIG_ERR_STATE, 'process: not started')
      return
   endif
   status = FIG_OK
   call SDL_LockMutex(q%m)
   call check_exit(q)
   if (.not. q%exited) then
      ok = .true.
      if (.not. q%detached) then
         ok = c_associated(q%p)
         if (ok) then
            if (force /= 0_c_int) then
               ok = SDL_KillProcess(q%p, .true._c_bool)
            else
               ok = polite_kill(q)
            endif
         endif
      else
#ifdef _WIN32
         h = w_open_process(W_PROCESS_TERMINATE, 0_c_int, int(q%pid, c_int32_t))
         ok = c_associated(h)
         if (ok) then
            ok = w_terminate_process(h, 1_c_int) /= 0_c_int
            r = w_close_handle(h)
         endif
#else
         ok = c_kill(int(q%pid, c_int), merge(C_SIGKILL, C_SIGTERM, force /= 0_c_int)) == 0_c_int
#endif
      endif
      if (ok) then
         q%killed = .true.
      else
         status = os_fail(FIG_ERR_FAILED, 'process: cannot kill: '//os_sdl_error())
      endif
   endif
   call SDL_UnlockMutex(q%m)
   call unlock_registry()
   endfunction os_process_kill

   recursive subroutine os_process_release(id)
   !< Forget a process: a captured one is killed (and reaped) if still running; a detached one goes on.
   integer(c_int), value      :: id !< Handle.
   type(process_rec), pointer :: q  !< Process.
   integer(c_int)             :: k  !< Entry.
   integer(c_int)             :: j  !< Following entry.
#ifdef _WIN32
   integer(c_int)             :: r  !< An answer.
#endif

   q => null()
   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) return
   call SDL_LockMutex(reg_m)
   k = slot_of(id)
   if (k > 0_c_int) then
      q => reg(k)%q
      do j = k, nreg - 1_c_int
         reg(j)%id = reg(j + 1_c_int)%id
         reg(j)%q => reg(j + 1_c_int)%q
      enddo
      reg(nreg)%id = 0_c_int
      reg(nreg)%q => null()
      nreg = nreg - 1_c_int
   endif
   call SDL_UnlockMutex(reg_m)
   if (.not. associated(q)) return
   if (.not. q%detached) call finish_captured(q)
#ifdef _WIN32
   if (c_associated(q%handle)) r = w_close_handle(q%handle)
   q%handle = c_null_ptr
#endif
   call SDL_DestroyMutex(q%m)
   deallocate(q) ! out of the registry and its reader joined: no one else holds it
   endsubroutine os_process_release

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive subroutine unpack(buf, lens, count, v)
   !< Strings packed by `figure_process`: one buffer and the length of each.
   character(kind=c_char),    intent(in)  :: buf(*)  !< Packed.
   integer(c_int),            intent(in)  :: lens(*) !< Lengths [bytes].
   integer(c_int),            intent(in)  :: count   !< Strings.
   type(string), allocatable, intent(out) :: v(:)    !< Strings.
   integer(c_int)                         :: i       !< String.
   integer(c_int)                         :: at      !< Bytes before it.

   allocate(v(max(count, 0_c_int)))
   at = 0_c_int
   do i = 1_c_int, count
      v(i) = bytes_text(buf(at + 1:at + max(lens(i), 0_c_int)), lens(i))
      at = at + max(lens(i), 0_c_int)
   enddo
   endsubroutine unpack

   recursive function bytes_text(b, n) result(t)
   !< The first `n` bytes of `b` as text (none for a negative `n`).
   character(kind=c_char), intent(in) :: b(*) !< Bytes.
   integer(c_int),         intent(in) :: n    !< Their count.
   character(len=:), allocatable      :: t    !< Text.
   integer(c_int)                     :: i    !< Byte.

   allocate(character(len=max(n, 0_c_int)) :: t)
   do i = 1_c_int, n
      t(i:i) = b(i)
   enddo
   endfunction bytes_text

   pure recursive function int_text(n) result(t)
   !< The decimal digits of a non-negative `n` (no Fortran I/O: any thread).
   integer(c_long_long), intent(in) :: n !< Number.
   character(len=:), allocatable    :: t !< Its digits.
   character(len=20)                :: d !< Digits, from the right.
   integer(c_long_long)             :: v !< What is left.
   integer                          :: k !< Digit.

   v = max(n, 0_c_long_long)
   k = len(d)
   do
      d(k:k) = achar(48 + int(mod(v, 10_c_long_long)))
      v = v / 10_c_long_long
      if (v == 0_c_long_long) exit
      k = k - 1
   enddo
   t = d(k:)
   endfunction int_text

   recursive subroutine to_c_text(s, t)
   !< `s` as a NUL-terminated array of bytes.
   character(len=*), intent(in)    :: s !< Text.
   type(c_text),     intent(inout) :: t !< Its C string.
   integer                         :: i !< Byte.

   if (allocated(t%s)) deallocate(t%s)
   allocate(t%s(len(s) + 1))
   do i = 1, len(s)
      t%s(i) = s(i:i)
   enddo
   t%s(len(s) + 1) = c_null_char
   endsubroutine to_c_text
endmodule figure_os_process
