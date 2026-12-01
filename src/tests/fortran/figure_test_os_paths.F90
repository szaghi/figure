!< figure_test_os_paths_work, the tasks of figure_test_os_paths: one procedure run on both paths' threads.
module figure_test_os_paths_work
!< figure_test_os_paths_work, the tasks of figure_test_os_paths: one procedure run on both paths' threads.
!<
!< A job says which implementation runs it (the native layer's C++, fig_task_*, or the Fortran path's, os_task_*) and
!< records what the worker saw; the main program compares the two jobs field by field.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_f_pointer, c_int, c_ptr
use, intrinsic :: iso_fortran_env, only : int64, real64
use figure_c_native, only : fig_task_cancelled, fig_task_fail, fig_task_on_worker, fig_task_refuse, fig_task_report, &
                            fig_task_start, fig_task_state
use figure_os_task, only : os_task_cancelled, os_task_fail, os_task_refuse, os_task_report, os_task_start, os_task_state

implicit none
private
public :: job_t, job_main, fig_processes_busy, fig_tasks_busy

interface
   function fig_tasks_busy() result(n) bind(C, name='fig_tasks_busy')
   !< Native's capture query: tasks whose procedure has not returned (the C++'s and, through its hook, the Fortran's).
   import :: c_int
   implicit none
   integer(c_int) :: n !< Tasks.
   endfunction fig_tasks_busy

   function fig_processes_busy(output) result(n) bind(C, name='fig_processes_busy')
   !< Native's capture query: processes at work (the C++'s and, through its hook, the Fortran's).
   import :: c_int
   implicit none
   integer(c_int), value :: output !< Count output not taken.
   integer(c_int)        :: n      !< Processes.
   endfunction fig_processes_busy
endinterface

type :: job_t
   !< A task's job and what its worker saw.
   logical                 :: native = .false.    !< Run by the C++ (fig_task_*), else by the Fortran path.
   integer(c_int)          :: id = 0_c_int        !< The task's handle (written by start before the thread runs).
   integer(c_int)          :: mode = 0_c_int      !< 1 reports and failures, 2 wait for the cancel, 3 refusals, 4 a
                                                  !< stress: 2000 reports, each read back.
   integer(c_int)          :: on_worker = -1_c_int !< Native's fig_task_on_worker seen from the worker.
   integer(c_int)          :: busy = -1_c_int     !< Native's fig_tasks_busy seen from the worker.
   integer(c_int)          :: nested = -1_c_int   !< Status of a task started from the task.
   integer(c_int)          :: refused(2) = -1_c_int !< The seam's refusal, then native's (the drawing entry points').
   integer(c_int)          :: id_seen = -1_c_int  !< The handle as the worker saw it on its first line.
   logical                 :: cancel_seen = .false. !< The cancel was seen.
   integer(c_int)          :: reports = 0_c_int   !< Reports made.
   real(c_double)          :: seen(8) = 0.0_c_double !< The progress read back after each report.
   character(len=16)       :: said(8) = ''        !< The message read back after each report.
endtype job_t

contains
   recursive subroutine job_main(arg) bind(C, name='figure_test_os_paths_job_main')
   !< The worker: the job's steps, through the job's implementation.
   type(c_ptr), value     :: arg     !< The job.
   type(job_t), pointer   :: j       !< Job.
   integer(c_int)         :: s       !< A status.
   integer(c_int)         :: nested  !< The nested task's handle.
   integer(int64)         :: i       !< Wait.
   real(c_double)         :: nan     !< A NaN.
   real(c_double)         :: zero    !< Zero (a NaN made at run time).

   call c_f_pointer(arg, j)
   j%id_seen = j%id
   j%on_worker = fig_task_on_worker()
   j%busy = fig_tasks_busy()
   zero = 0.0_c_double
   nan = zero / zero
   select case (j%mode)
   case (1_c_int) ! reports (clamped, a NaN, a kept message) and two failures (the first kept)
      s = report(j, 0.25_c_double, 'quarter', 0_c_int)
      s = report(j, nan, 'nan', 0_c_int)
      s = report(j, 2.0_c_double, '', 1_c_int)
      s = report(j, -1.0_c_double, 'negative', 0_c_int)
      s = report(j, 0.75_c_double, '', 1_c_int)
      if (j%native) then
         s = fig_task_fail(j%id, 'first failure', 13_c_int)
         s = fig_task_fail(j%id, 'second failure', 14_c_int)
         nested = 0_c_int
         j%nested = fig_task_start(job_entry(), arg, nested)
      else
         s = os_task_fail(j%id, 'first failure', 13_c_int)
         s = os_task_fail(j%id, 'second failure', 14_c_int)
         nested = 0_c_int
         j%nested = os_task_start(job_entry(), arg, nested)
      endif
   case (2_c_int) ! wait for the cancel (at most about 20 s)
      do i = 1_int64, 4000_int64
         if (cancelled(j)) then
            j%cancel_seen = .true.
            exit
         endif
         call nap()
      enddo
      s = report(j, 0.5_c_double, 'stopping', 0_c_int)
   case (4_c_int) ! stress: many reports, each read back, while other tasks and the main thread do the same
      do i = 1_int64, 2000_int64
         if (mod(i, 2_int64) == 0_int64) then
            s = report(j, real(i, c_double) / 2000.0_c_double, 'even', 0_c_int)
         else
            s = report(j, real(i, c_double) / 2000.0_c_double, '', 1_c_int)
         endif
         if (cancelled(j)) exit
      enddo
   case (3_c_int) ! a failure, then the refusals: the seam's (figure_base's) and native's (app%next_frame's)
      if (j%native) then
         s = fig_task_fail(j%id, 'before', 6_c_int)
         j%refused(1) = fig_task_refuse('ig_begin', 8_c_int)
      else
         s = os_task_fail(j%id, 'before', 6_c_int)
         j%refused(1) = os_task_refuse('ig_begin', 8_c_int)
      endif
      j%refused(2) = fig_task_refuse('app%next_frame', 14_c_int)
      j%cancel_seen = cancelled(j)
   endselect
   endsubroutine job_main

   recursive function job_entry() result(f)
   !< The worker's entry, as a C function pointer.
   use, intrinsic :: iso_c_binding, only : c_funloc, c_funptr
   type(c_funptr) :: f !< job_main.

   f = c_funloc(job_main)
   endfunction job_entry

   recursive function report(j, fraction, msg, keep) result(s)
   !< A report through the job's implementation; the progress and message read back right after it are recorded.
   type(job_t),      intent(inout) :: j     !< Job.
   real(c_double),   intent(in) :: fraction !< Done.
   character(len=*), intent(in) :: msg      !< Message.
   integer(c_int),   intent(in) :: keep     !< 1: keep the previous message.
   integer(c_int)               :: s        !< Status.
   integer(c_int)               :: d, l, st, ts !< State read back.
   real(c_double)               :: f        !< Progress read back.
   character(kind=c_char, len=16) :: m      !< Message read back.

   if (j%native) then
      s = fig_task_report(j%id, fraction, msg, len(msg, c_int), keep)
      st = fig_task_state(j%id, d, f, m, len(m, c_int), l, ts)
   else
      s = os_task_report(j%id, fraction, msg, len(msg, c_int), keep)
      st = os_task_state(j%id, d, f, m, len(m, c_int), l, ts)
   endif
   if (j%reports < size(j%seen, kind=c_int)) then
      j%reports = j%reports + 1_c_int
      j%seen(j%reports) = f
      j%said(j%reports) = m(1:min(l, 16_c_int))
   endif
   endfunction report

   recursive function cancelled(j) result(yes)
   !< The job's task was asked to stop.
   type(job_t), intent(in) :: j   !< Job.
   logical                 :: yes !< Asked.

   if (j%native) then
      yes = fig_task_cancelled(j%id) == 1_c_int
   else
      yes = os_task_cancelled(j%id) == 1_c_int
   endif
   endfunction cancelled

   recursive subroutine nap()
   !< About 5 ms (by the clock: Fortran has no sleep).
   integer(int64) :: t0, t, rate !< Clock.

   call system_clock(t0, rate)
   do
      call system_clock(t)
      if (real(t - t0, real64) / real(rate, real64) >= 0.005_real64) exit
   enddo
   endsubroutine nap
endmodule figure_test_os_paths_work

!< figure_test_os_paths, the Fortran path's operating-system layer side by side with the native layer's C++.
program figure_test_os_paths
!< figure_test_os_paths, the Fortran path's operating-system layer side by side with the native layer's C++.
!<
!< szaghi/figure#15 P25: the processes, tasks and file operations of the Fortran path (figure_os_process,
!< figure_os_task, figure_os_files, src/paths/fortran/os/) and of the current path (native/figure_process.cpp,
!< figure_task.cpp, figure_files.cpp, through figure_c_native) run the same cases in one program, and their results
!< are compared to the byte: the bytes a child printed, its exit code, killed and detached flags, the statuses and
!< messages; a task's progress, message, status and failure; the files' statuses and their times, each written by one
!< implementation and read by both, here and in children run under other time zones (TZ). The public API
!< (process_object, task_object) is checked to run on the Fortran path: the C++ registries stay empty, and native's
!< frame-loop queries (fig_processes_busy, fig_tasks_busy) see the Fortran ones through their hooks.
!<
!< The children are this program itself, started again with `--child MODE`, or `--times` (the time checks alone).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_f_pointer, c_int, c_loc, c_long_long, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int32, int64, output_unit, real64
use figure, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK, process_object, task_object, &
                   task_handle_object
use figure_c_native, only : fig_file_exists, fig_file_time, fig_last_error, fig_make_folder, fig_process_info,        &
                            fig_process_kill, fig_process_pending, fig_process_release, fig_process_start,          &
                            fig_process_take, fig_remove, fig_set_file_time, fig_task_finish,                      &
                            fig_task_release, fig_task_start, fig_task_state, fig_task_cancel
use figure_os_files, only : os_file_exists, os_file_time, os_make_folder, os_remove, os_set_file_time
use figure_os_process, only : os_process_info, os_process_kill, os_process_pending, os_process_release,           &
                              os_process_start, os_process_take
use figure_os_task, only : os_task_cancel, os_task_finish, os_task_release, os_task_start, os_task_state
use figure_test_os_paths_work, only : fig_processes_busy, fig_tasks_busy, job_t, job_main

implicit none
interface
   subroutine c_exit(code) bind(C, name='exit')
   !< The C library's exit: the exit code, on every compiler.
   import :: c_int
   implicit none
   integer(c_int), value :: code !< Exit code.
   endsubroutine c_exit
endinterface
character(len=512) :: self_path        !< This program.
character(len=64)  :: mode             !< Child mode.
logical            :: test_passed(9)   !< Per-check outcome.

call get_command_argument(0, self_path)
call get_command_argument(1, mode)
if (trim(mode) == '--child') then
   call child()
   call c_exit(0_c_int)
endif
if (trim(mode) == '--times') then ! the time checks alone (a child under another TZ): its exit code says
   call times(test_passed(1))
   if (.not. test_passed(1)) call c_exit(1_c_int)
   call c_exit(0_c_int)
endif
test_passed = .false.
call public_api_is_fortran(test_passed(1))
call processes(test_passed(2))
call processes_refused(test_passed(3))
call tasks(test_passed(4))
call files(test_passed(5))
call times(test_passed(6))
call times_in_zones(test_passed(7))
call tree_with_link(test_passed(8))
call tasks_stress(test_passed(9))

write(output_unit, '(A,*(L2))') 'figure_test_os_paths checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! ---- the child ----------------------------------------------------------------------------------------------------
   recursive subroutine child()
   !< What this program does when started with `--child MODE [ARG]`.
   character(len=256) :: arg   !< Argument of the mode.
   character(len=256) :: value !< An environment variable.
   integer(int32)     :: i, n  !< Counters.

   call get_command_argument(2, mode)
   call get_command_argument(3, arg)
   select case (trim(mode))
   case ('lines')                                     ! N numbered lines, the last without its newline
      read(arg, *) n
      do i = 1_int32, n - 1_int32
         write(output_unit, '(A,I0)') 'line ', i
      enddo
      write(output_unit, '(A,I0)', advance='no') 'last ', n
   case ('exit')                                      ! a line on each stream, then the exit code given
      read(arg, *) n
      write(output_unit, '(A)') 'out'
      flush(output_unit)
      write(error_unit, '(A)') 'err'
      flush(error_unit)
      call c_exit(int(n, c_int))
   case ('forever')                                   ! a line every 20 ms, until killed
      do
         write(output_unit, '(A)') 'tick'
         flush(output_unit)
         call pause(0.02_real64)
      enddo
   case ('bulk')                                      ! 2 MiB in lines of every length up to 255
      do i = 1_int32, 16448_int32
         write(output_unit, '(A)') repeat(achar(65 + modulo(i, 26)), modulo(i, 256))
      enddo
   case ('env')                                       ! an environment variable
      call get_environment_variable(trim(arg), value)
      write(output_unit, '(A)') '['//trim(value)//']'
   endselect
   flush(output_unit)
   endsubroutine child

   recursive subroutine pause(seconds)
   !< Wait `seconds` (by the clock: Fortran has no sleep).
   real(real64), intent(in) :: seconds     !< Time [s].
   integer(int64)           :: t0, t, rate !< Clock.

   call system_clock(t0, rate)
   do
      call system_clock(t)
      if (real(t - t0, real64) / real(rate, real64) >= seconds) exit
   enddo
   endsubroutine pause

   recursive function last_error() result(msg)
   !< The native layer's last error (this thread's).
   character(len=:), allocatable   :: msg  !< Message.
   type(c_ptr)                     :: p    !< Its bytes.
   integer(c_int)                  :: n    !< Its length.
   character(kind=c_char), pointer :: a(:) !< Bytes.
   integer(c_int)                  :: i    !< Byte.

   p = fig_last_error(n)
   allocate(character(len=n) :: msg)
   if (n <= 0_c_int) return
   call c_f_pointer(p, a, [n])
   do i = 1_c_int, n
      msg(i:i) = a(i)
   enddo
   endfunction last_error

   recursive subroutine pack(s, packed, lens)
   !< Strings packed as figure_process packs them: one buffer and the length of each.
   character(len=*),              intent(in)  :: s(:)    !< Strings (trimmed).
   character(len=:), allocatable, intent(out) :: packed  !< Packed.
   integer(c_int),   allocatable, intent(out) :: lens(:) !< Lengths.
   integer                                    :: i       !< String.

   allocate(lens(max(size(s), 1)))
   lens = 0_c_int
   packed = ''
   do i = 1, size(s)
      lens(i) = len_trim(s(i), c_int)
      packed = packed//trim(s(i))
   enddo
   if (len(packed) == 0) packed = ' '
   endsubroutine pack

   ! ---- a process run by one implementation --------------------------------------------------------------------------
   recursive subroutine run(native, args, env, cwd, merged, log, kill_after, out, status, msg, info)
   !< Start a process with the C++ (native) or the Fortran path, poll it to its end (killing it after `kill_after`
   !< bytes, when positive), and give every byte taken, the start's status and message, and its final state.
   logical,                       intent(in)  :: native     !< The C++, else the Fortran path.
   character(len=*),              intent(in)  :: args(:)    !< Program and arguments.
   character(len=*),              intent(in)  :: env(:)     !< NAME=value entries.
   character(len=*),              intent(in)  :: cwd        !< Working directory ('' the program's).
   integer(c_int),                intent(in)  :: merged     !< Standard error merged.
   character(len=*),              intent(in)  :: log        !< Log file ('' captured).
   integer,                       intent(in)  :: kill_after !< Kill after this many bytes (0: never).
   character(len=:), allocatable, intent(out) :: out        !< Every byte taken.
   integer(c_int),                intent(out) :: status     !< The start's status.
   character(len=:), allocatable, intent(out) :: msg        !< Its message ('' on success).
   integer(c_long_long),          intent(out) :: info(7)    !< running, exited, code, killed, detached, pid > 0, and
                                                            !< the chunks taken while it ran not ending at a newline.
   character(len=:), allocatable              :: pa, pe     !< Packed arguments and environment.
   integer(c_int),   allocatable              :: la(:), le(:) !< Their lengths.
   character(len=:), allocatable              :: buf        !< Bytes ready.
   integer(c_int)                             :: id         !< Handle.
   integer(c_int)                             :: s          !< A status.
   integer(c_int)                             :: running    !< It runs.
   integer(c_int)                             :: r, e, c, k, d !< State.
   integer(c_long_long)                       :: n, got     !< Bytes ready, taken.
   integer(c_long_long)                       :: pid        !< Pid.
   integer(int64)                             :: t0, t, rate !< Clock.
   logical                                    :: kill_sent  !< The kill was asked.
   integer(c_long_long)                       :: torn       !< Chunks taken while running not ending at a newline.

   out = ''
   msg = ''
   info = 0_c_long_long
   torn = 0_c_long_long
   call pack(args, pa, la)
   call pack(env, pe, le)
   if (native) then
      status = fig_process_start(id, pa, la, size(args, kind=c_int), cwd, len(cwd, c_int), pe, le,              &
                                 size(env, kind=c_int), merged, merge_int(len(log) > 0), log, len(log, c_int))
   else
      status = os_process_start(id, pa, la, size(args, kind=c_int), cwd, len(cwd, c_int), pe, le,               &
                                size(env, kind=c_int), merged, merge_int(len(log) > 0), log, len(log, c_int))
   endif
   if (status /= FIG_OK) then
      msg = last_error()
      return
   endif
   kill_sent = .false.
   call system_clock(t0, rate)
   do
      if (native) then
         s = fig_process_pending(id, n, running)
      else
         s = os_process_pending(id, n, running)
      endif
      if (n > 0_c_long_long) then
         allocate(character(len=n) :: buf)
         if (native) then
            s = fig_process_take(id, buf, n, got)
         else
            s = os_process_take(id, buf, n, got)
         endif
         out = out//buf(1:got)
         if (running == 1_c_int .and. got > 0_c_long_long) then ! while it runs: complete lines only
            if (buf(got:got) /= achar(10)) torn = torn + 1_c_long_long
         endif
         deallocate(buf)
      endif
      if (kill_after > 0 .and. len(out) >= kill_after .and. .not. kill_sent) then
         if (native) then
            s = fig_process_kill(id, 0_c_int)
         else
            s = os_process_kill(id, 0_c_int)
         endif
         kill_sent = .true.
      endif
      if (running == 0_c_int .and. n == 0_c_long_long) exit
      call system_clock(t)
      if (real(t - t0, real64) / real(rate, real64) > 30.0_real64) exit
      call pause(0.002_real64)
   enddo
   if (native) then
      s = fig_process_info(id, r, e, c, k, pid, d)
      call fig_process_release(id)
   else
      s = os_process_info(id, r, e, c, k, pid, d)
      call os_process_release(id)
   endif
   info = [int(r, c_long_long), int(e, c_long_long), int(c, c_long_long), int(k, c_long_long), int(d, c_long_long),  &
           merge(1_c_long_long, 0_c_long_long, pid > 0_c_long_long), torn]
   endsubroutine run

   pure recursive function merge_int(b) result(i)
   !< 1 for true.
   logical, intent(in) :: b !< Flag.
   integer(c_int)      :: i !< 1 or 0.

   i = merge(1_c_int, 0_c_int, b)
   endfunction merge_int

   recursive subroutine same_run(name, args, env, cwd, merged, log, kill_after, ok)
   !< One case on both implementations: every byte, the status, the message and the state equal.
   character(len=*), intent(in)    :: name       !< The case.
   character(len=*), intent(in)    :: args(:)    !< Program and arguments.
   character(len=*), intent(in)    :: env(:)     !< NAME=value entries.
   character(len=*), intent(in)    :: cwd        !< Working directory.
   integer(c_int),   intent(in)    :: merged     !< Standard error merged.
   character(len=*), intent(in)    :: log        !< Log file ('' captured).
   integer,          intent(in)    :: kill_after !< Kill after this many bytes (0: never).
   logical,          intent(inout) :: ok         !< Outcome.
   character(len=:), allocatable   :: out_c, out_f, msg_c, msg_f !< Bytes and messages.
   integer(c_int)                  :: s_c, s_f   !< Statuses.
   integer(c_long_long)            :: i_c(7), i_f(7) !< States.
   logical                         :: same       !< Equal.

   call run(.true., args, env, cwd, merged, log, kill_after, out_c, s_c, msg_c, i_c)
   call run(.false., args, env, cwd, merged, log, kill_after, out_f, s_f, msg_f, i_f)
   if (kill_after > 0) then ! when the kill lands is the scheduler's: the bytes up to it, not after
      out_c = out_c(1:min(len(out_c), kill_after))
      out_f = out_f(1:min(len(out_f), kill_after))
   endif
   same = s_c == s_f .and. msg_c == msg_f .and. all(i_c == i_f) .and. len(out_c) == len(out_f)
   if (same) same = out_c == out_f
   if (.not. same) then
      write(error_unit, '(A)') 'process case '//name//': the paths differ'
      write(error_unit, '(A,I0,1X,I0,A,I0,1X,I0)') '  status ', s_c, s_f, '  bytes ', len(out_c), len(out_f)
      write(error_unit, '(A,7(1X,I0))') '  C++     state', i_c
      write(error_unit, '(A,7(1X,I0))') '  Fortran state', i_f
      write(error_unit, '(A)') '  C++     message: '//msg_c
      write(error_unit, '(A)') '  Fortran message: '//msg_f
   endif
   ok = ok .and. same
   endsubroutine same_run

   ! ---- the checks ---------------------------------------------------------------------------------------------------
   recursive subroutine public_api_is_fortran(ok)
   !< process_object and task_object run on the Fortran path: the C++ registries stay empty (fig_process_info and
   !< fig_task_state know no handle), and native's frame-loop queries count the Fortran ones through the hooks.
   logical, intent(out)          :: ok       !< Outcome.
   type(process_object)          :: p        !< Process.
   type(task_object)             :: t        !< Task.
   character(len=:), allocatable :: lines(:) !< Lines polled.
   integer(c_int)                :: r, e, c, k, d, l, st !< State.
   integer(c_long_long)          :: pid      !< Pid.
   real(c_double)                :: f        !< Progress.
   character(kind=c_char)        :: m(1)     !< Message (not read).
   integer(c_int)                :: busy_p, busy_t, cpp_p, cpp_t !< Counts.
   integer(int32)                :: stat     !< Status.
   integer                       :: i        !< Wait.
   class(*), allocatable         :: data     !< The task's data.

   call p%start([character(len=512) :: self_path, '--child', 'forever'], stat=stat)
   ok = stat == FIG_OK .and. p%running()
   busy_p = fig_processes_busy(0_c_int) ! native's capture wait: the Fortran registry through its hook
   cpp_p = fig_process_info(1_c_int, r, e, c, k, pid, d) ! the C++ registry: no process 1
   call t%start(sleeper, 0, stat=stat)
   ok = ok .and. stat == FIG_OK
   busy_t = fig_tasks_busy()
   cpp_t = fig_task_state(1_c_int, d, f, m, 0_c_int, l, st)
   call t%cancel()
   do i = 1, 4000
      if (t%done()) exit
      call pause(0.005_real64)
   enddo
   call t%result(data, stat=stat)
   ok = ok .and. stat == FIG_OK
   call p%kill()
   do i = 1, 4000
      call p%poll(lines)
      if (.not. p%running()) exit
      call pause(0.005_real64)
   enddo
   call p%poll(lines)
   ok = ok .and. busy_p == 1_c_int .and. cpp_p == FIG_ERR_STATE .and. busy_t == 1_c_int .and. cpp_t == FIG_ERR_STATE &
        .and. p%killed() .and. fig_processes_busy(1_c_int) == 0_c_int .and. fig_tasks_busy() == 0_c_int
   if (.not. ok) write(error_unit, '(A,4(1X,I0))') 'public API: busy, C++ status (processes, tasks):', busy_p, cpp_p, &
                                                   busy_t, cpp_t
   endsubroutine public_api_is_fortran

   recursive subroutine sleeper(h, data)
   !< A task waiting for its cancel.
   type(task_handle_object), intent(inout) :: h    !< Handle.
   class(*),                 intent(inout) :: data !< Data (not used).
   integer                                 :: i    !< Wait.

   do i = 1, 4000
      if (h%cancelled()) exit
      call pause(0.005_real64)
   enddo
   select type (data)
   type is (integer)
      data = i
   endselect
   endsubroutine sleeper

   recursive subroutine processes(ok)
   !< The same processes on both paths: output bytes (lines, a last one without newline, 2 MiB, standard error
   !< merged or not), exit codes, the environment, the working folder, a kill, a program not found, detached ones
   !< (their logs followed) and a detached program not found.
   logical, intent(out)          :: ok      !< Outcome.
   character(len=0)              :: none(0) !< No entries.
   character(len=512)            :: a(3)    !< Arguments.
   integer(c_int)                :: k       !< Status of the log's removal.

   ok = .true.
   a = [character(len=512) :: self_path, '--child', 'lines']
   call same_run('lines', [character(len=512) :: a, '300'], none, '', 1_c_int, '', 0, ok)
   call same_run('bulk', [character(len=512) :: a(1:2), 'bulk'], none, '', 1_c_int, '', 0, ok)
   call same_run('exit merged', [character(len=512) :: a(1:2), 'exit', '7'], none, '', 1_c_int, '', 0, ok)
   call same_run('exit stderr apart', [character(len=512) :: a(1:2), 'exit', '3'], none, '', 0_c_int, '', 0, ok)
   call same_run('env', [character(len=512) :: a(1:2), 'env', 'FIGURE_OS_X'],                                         &
                 [character(len=32) :: 'FIGURE_OS_X=a=b c', 'FIGURE_OS_Y=1'], '', 1_c_int, '', 0, ok)
   call same_run('kill', [character(len=512) :: a(1:2), 'forever'], none, '', 1_c_int, '', 10, ok)
   call same_run('not found', [character(len=64) :: 'figure_no_such_program_p25'], none, '', 1_c_int, '', 0, ok)
#ifndef _WIN32
   call same_run('cwd', [character(len=16) :: 'sh', '-c', 'pwd'], none, '/tmp', 1_c_int, '', 0, ok)
   call same_run('missing cwd', [character(len=16) :: 'sh', '-c', 'pwd'], none, '/figure_no_such_dir', 1_c_int, '',  &
                 0, ok)
   call same_run('detached not found', [character(len=64) :: 'figure_no_such_program_p25'], none, '', 1_c_int,       &
                 'figure_test_os_paths.log', 0, ok)
#endif
   call same_run('detached', [character(len=512) :: a, '50'], none, '', 1_c_int, 'figure_test_os_paths.log', 0, ok)
   call same_run('detached env', [character(len=512) :: a(1:2), 'env', 'FIGURE_OS_X'],                              &
                 [character(len=32) :: 'FIGURE_OS_X=detached'], '', 1_c_int, 'figure_test_os_paths.log', 0, ok)
   k = os_remove('figure_test_os_paths.log', 24_c_int, 0_c_int) ! the detached children's log
   endsubroutine processes

   recursive subroutine processes_refused(ok)
   !< The arguments refused, the same status and message on both paths; a handle never started.
   logical, intent(out)  :: ok      !< Outcome.
   character(len=0)      :: none(0) !< No entries.
   integer(c_int)        :: r, e, c, k, d !< State.
   integer(c_long_long)  :: n, pid  !< Bytes, pid.
   character(len=8)      :: buf     !< Bytes.
   integer(c_int)        :: s(2)    !< Statuses.
   character(len=:), allocatable :: m(:) !< Messages.
   character(len=:), allocatable :: pa   !< Packed arguments.
   integer(c_int)                :: la(4) !< Their lengths.
   integer(c_int)                :: id    !< Handle.

   ok = .true.
   call same_run('empty name', [character(len=4) :: ''], none, '', 1_c_int, '', 0, ok)
   ! a child started by mistake prints a line and ends (never this program without arguments: the whole test again)
   call same_run('env without =', [character(len=512) :: self_path, '--child', 'env', 'X'],                         &
                 [character(len=8) :: 'NOEQUAL'], '', 1_c_int, '', 0, ok)
   call same_run('env =value', [character(len=512) :: self_path, '--child', 'env', 'X'], [character(len=8) :: '=x'], &
                 '', 1_c_int, '', 0, ok)
   allocate(character(len=128) :: m(2))
   pa = trim(self_path)//'--childenvX'
   la = [len_trim(self_path, c_int), 7_c_int, 3_c_int, 1_c_int]
   s(1) = fig_process_start(id, pa, la, 4_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 0_c_int, 'x.log', 5_c_int)
   m(1) = last_error()
   s(2) = os_process_start(id, pa, la, 4_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 0_c_int, 'x.log', 5_c_int)
   m(2) = last_error()
   ok = ok .and. s(1) == FIG_ERR_ARGUMENT .and. s(2) == s(1) .and. m(1) == m(2)
   s(1) = fig_process_start(id, pa, la, 4_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 1_c_int, '', 0_c_int)
   m(1) = last_error()
   s(2) = os_process_start(id, pa, la, 4_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 1_c_int, '', 0_c_int)
   m(2) = last_error()
   ok = ok .and. s(1) == FIG_ERR_ARGUMENT .and. s(2) == s(1) .and. m(1) == m(2)
   s(1) = fig_process_start(id, pa, la, 0_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 0_c_int, '', 0_c_int)
   m(1) = last_error()
   s(2) = os_process_start(id, pa, la, 0_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 0_c_int, '', 0_c_int)
   m(2) = last_error()
   ok = ok .and. s(1) == FIG_ERR_ARGUMENT .and. s(2) == s(1) .and. m(1) == m(2)
   s(1) = fig_process_pending(12345_c_int, n, r)
   m(1) = last_error()
   s(2) = os_process_pending(12345_c_int, n, r)
   m(2) = last_error()
   ok = ok .and. s(1) == FIG_ERR_STATE .and. s(2) == s(1) .and. m(1) == m(2)
   s(1) = fig_process_take(12345_c_int, buf, 8_c_long_long, n)
   s(2) = os_process_take(12345_c_int, buf, 8_c_long_long, n)
   ok = ok .and. s(1) == FIG_ERR_STATE .and. s(2) == s(1)
   s(1) = fig_process_info(12345_c_int, r, e, c, k, pid, d)
   s(2) = os_process_info(12345_c_int, r, e, c, k, pid, d)
   ok = ok .and. s(1) == FIG_ERR_STATE .and. s(2) == s(1)
   s(1) = fig_process_kill(12345_c_int, 1_c_int)
   s(2) = os_process_kill(12345_c_int, 1_c_int)
   ok = ok .and. s(1) == FIG_ERR_STATE .and. s(2) == s(1)
   call fig_process_release(12345_c_int)
   call os_process_release(12345_c_int)
   if (.not. ok) write(error_unit, '(A)') 'processes refused: the paths differ'
   endsubroutine processes_refused

   recursive subroutine run_job(native, j_mode, j, st, msg, fraction, task_status, finish, finish_msg)
   !< A task through one implementation: its final state and its finish.
   logical,                       intent(in)  :: native      !< The C++, else the Fortran path.
   integer(c_int),                intent(in)  :: j_mode      !< The job's mode.
   type(job_t), target,           intent(out) :: j           !< The job, as the worker left it.
   integer(c_int),                intent(out) :: st          !< The start's status.
   character(len=:), allocatable, intent(out) :: msg         !< The last message.
   real(c_double),                intent(out) :: fraction    !< The last progress.
   integer(c_int),                intent(out) :: task_status !< Its failure's status.
   integer(c_int),                intent(out) :: finish      !< finish's status.
   character(len=:), allocatable, intent(out) :: finish_msg  !< finish's message.
   character(kind=c_char, len=64)             :: buf         !< The message.
   integer(c_int)                             :: d, l, s     !< State.
   integer                                    :: i           !< Wait.

   j%native = native
   j%mode = j_mode
   if (native) then
      st = fig_task_start(job_entry_c(), c_loc(j), j%id)
   else
      st = os_task_start(job_entry_c(), c_loc(j), j%id)
   endif
   msg = ''
   fraction = 0.0_c_double
   task_status = -1_c_int
   finish = -1_c_int
   finish_msg = ''
   if (st /= FIG_OK) return
   if (j_mode == 2_c_int) then ! cancelled after a moment
      call pause(0.05_real64)
      if (native) then
         s = fig_task_cancel(j%id)
      else
         s = os_task_cancel(j%id)
      endif
   endif
   do i = 1, 8000
      if (native) then
         s = fig_task_state(j%id, d, fraction, buf, len(buf, c_int), l, task_status)
      else
         s = os_task_state(j%id, d, fraction, buf, len(buf, c_int), l, task_status)
      endif
      if (d == 1_c_int) exit
      call pause(0.005_real64)
   enddo
   msg = buf(1:min(l, len(buf, c_int)))
   if (native) then
      finish = fig_task_finish(j%id)
   else
      finish = os_task_finish(j%id)
   endif
   finish_msg = last_error()
   if (finish == FIG_OK) finish_msg = ''
   if (native) then
      call fig_task_release(j%id)
   else
      call os_task_release(j%id)
   endif
   endsubroutine run_job

   recursive function job_entry_c() result(f)
   !< The worker's entry.
   use, intrinsic :: iso_c_binding, only : c_funloc, c_funptr
   type(c_funptr) :: f !< job_main.

   f = c_funloc(job_main)
   endfunction job_entry_c

   recursive subroutine tasks(ok)
   !< The same tasks on both paths: reports (clamped, NaN, kept messages), failures (the first kept), a task started
   !< from a task, the cancel, the refusals (the seam's and native's) over a failure; native's on_worker and busy seen
   !< from the worker; and a handle never started.
   logical, intent(out)          :: ok          !< Outcome.
   type(job_t)                   :: jc, jf      !< Jobs: C++, Fortran.
   integer(c_int)                :: st(2), ts(2), fin(2) !< Statuses.
   character(len=:), allocatable :: mc, mf, fc, ff !< Messages.
   real(c_double)                :: frc, frf    !< Progress.
   integer(c_int)                :: mode_       !< Job mode.
   integer(c_int)                :: d, l, s     !< State.
   real(c_double)                :: f           !< Progress.
   character(kind=c_char)        :: m(1)        !< Message (not read).
   logical                       :: same        !< Equal.

   ok = .true.
   do mode_ = 1_c_int, 3_c_int
      call run_job(.true., mode_, jc, st(1), mc, frc, ts(1), fin(1), fc)
      call run_job(.false., mode_, jf, st(2), mf, frf, ts(2), fin(2), ff)
      same = st(1) == st(2) .and. mc == mf .and. frc == frf .and. ts(1) == ts(2) .and. fin(1) == fin(2) .and.   &
             fc == ff .and. jc%on_worker == jf%on_worker .and. jc%busy == jf%busy .and. jc%nested == jf%nested .and. &
             all(jc%refused == jf%refused) .and. (jc%cancel_seen .eqv. jf%cancel_seen) .and.                       &
             jc%reports == jf%reports .and. all(transfer(jc%seen, 0_int64, 8) == transfer(jf%seen, 0_int64, 8)) .and. &
             all(jc%said == jf%said) .and.                                                                          &
             jc%id_seen == jc%id .and. jf%id_seen == jf%id .and. jc%on_worker == 1_c_int .and. jc%busy == 1_c_int
      if (.not. same) then
         write(error_unit, '(A,I0,A)') 'task mode ', mode_, ': the paths differ'
         write(error_unit, '(A,4(1X,I0),1X,G0,1X,5(1X,I0),L2)') '  C++    ', st(1), ts(1), fin(1), jc%nested, frc,     &
            jc%on_worker, jc%busy, jc%refused, jc%id_seen, jc%cancel_seen
         write(error_unit, '(A,4(1X,I0),1X,G0,1X,5(1X,I0),L2)') '  Fortran', st(2), ts(2), fin(2), jf%nested, frf,     &
            jf%on_worker, jf%busy, jf%refused, jf%id_seen, jf%cancel_seen
         write(error_unit, '(A)') '  messages: ['//mc//'] ['//mf//'] finish ['//fc//'] ['//ff//']'
         write(error_unit, '(A,8(1X,G0))') '  C++     progress read back', jc%seen
         write(error_unit, '(A,8(1X,G0))') '  Fortran progress read back', jf%seen
      endif
      ok = ok .and. same
   enddo
   s = fig_task_state(777_c_int, d, f, m, 0_c_int, l, st(1))
   mc = last_error()
   s = os_task_state(777_c_int, d, f, m, 0_c_int, l, st(2))
   mf = last_error()
   ok = ok .and. mc == mf .and. fig_task_finish(777_c_int) == os_task_finish(777_c_int)
   endsubroutine tasks

   recursive subroutine tasks_stress(ok)
   !< 16 tasks at once on each implementation, each making 2000 reports and reading each back, while the main thread
   !< reads every task's state in a loop: no lock left held (a procedure's locals shared between threads, as ifx
   !< places a non-recursive procedure's, would leave one: the program hangs), every task ends with its last progress
   !< and message, the same on both paths.
   logical, intent(out)          :: ok      !< Outcome.
   integer(c_int), parameter     :: N = 16  !< Tasks.
   type(job_t), target           :: jobs(N) !< Jobs.
   integer(c_int)                :: st, d, l, ts, k, side, alive !< Statuses, task, path, tasks running.
   real(c_double)                :: f(N, 2) !< Each task's last progress, per path.
   character(kind=c_char, len=8) :: buf     !< A message.
   character(len=8)              :: m(N, 2) !< Each task's last message, per path.
   integer                       :: i       !< Poll.

   ok = .true.
   f = -1.0_c_double
   m = ''
   do side = 1_c_int, 2_c_int
      do k = 1_c_int, N
         jobs(k)%native = side == 1_c_int
         jobs(k)%mode = 4_c_int
         jobs(k)%reports = 0_c_int
         if (side == 1_c_int) then
            st = fig_task_start(job_entry_c(), c_loc(jobs(k)), jobs(k)%id)
         else
            st = os_task_start(job_entry_c(), c_loc(jobs(k)), jobs(k)%id)
         endif
         ok = ok .and. st == FIG_OK
      enddo
      do i = 1, 2000000
         alive = 0_c_int
         do k = 1_c_int, N
            if (side == 1_c_int) then
               st = fig_task_state(jobs(k)%id, d, f(k, side), buf, len(buf, c_int), l, ts)
            else
               st = os_task_state(jobs(k)%id, d, f(k, side), buf, len(buf, c_int), l, ts)
            endif
            m(k, side) = buf(1:min(l, len(buf, c_int)))
            if (d == 0_c_int) alive = alive + 1_c_int
         enddo
         if (alive == 0_c_int) exit
      enddo
      do k = 1_c_int, N
         if (side == 1_c_int) then
            st = fig_task_finish(jobs(k)%id)
            call fig_task_release(jobs(k)%id)
         else
            st = os_task_finish(jobs(k)%id)
            call os_task_release(jobs(k)%id)
         endif
         ok = ok .and. st == FIG_OK
      enddo
   enddo
   ok = ok .and. all(f(:, 1) == 1.0_c_double) .and. all(f(:, 2) == f(:, 1)) .and. all(m(:, 1) == 'even') .and.        &
        all(m(:, 2) == m(:, 1))
   if (.not. ok) write(error_unit, '(A)') 'tasks stress: the paths differ, or a task did not end as it should'
   endsubroutine tasks_stress

   recursive subroutine file_case(name, sc, sf, mc, mf, exact, ok)
   !< One file operation's statuses (and, `exact`, messages) on both paths.
   character(len=*), intent(in)    :: name   !< The case.
   integer(c_int),   intent(in)    :: sc, sf !< Statuses: C++, Fortran.
   character(len=*), intent(in)    :: mc, mf !< Messages.
   logical,          intent(in)    :: exact  !< The messages must be equal (no system's reason in them).
   logical,          intent(inout) :: ok     !< Outcome.
   logical                         :: same   !< Equal.

   same = sc == sf
   if (exact) same = same .and. mc == mf
   if (.not. same) then
      write(error_unit, '(A,2(1X,I0))') 'file case '//name//': the paths differ:', sc, sf
      write(error_unit, '(A)') '  C++:     '//mc
      write(error_unit, '(A)') '  Fortran: '//mf
   endif
   ok = ok .and. same
   endsubroutine file_case

   recursive subroutine both(op, path, flag, sc, sf, mc, mf)
   !< A file operation (1 make folder, 2 remove) on the C++'s tree and on the Fortran path's, the same path under
   !< each root.
   integer,                       intent(in)  :: op     !< Operation.
   character(len=*),              intent(in)  :: path   !< Path under the roots.
   integer(c_int),                intent(in)  :: flag   !< parents, recursive.
   integer(c_int),                intent(out) :: sc, sf !< Statuses.
   character(len=:), allocatable, intent(out) :: mc, mf !< Messages (the roots' names made equal).
   character(len=:), allocatable              :: pc, pf !< The two paths.

   pc = 'figure_test_os_paths.c'//path
   pf = 'figure_test_os_paths.f'//path
   if (len(path) == 0) then ! the empty path
      pc = ''
      pf = ''
   endif
   select case (op)
   case (1)
      sc = fig_make_folder(pc, len(pc, c_int), flag)
      mc = last_error()
      sf = os_make_folder(pf, len(pf, c_int), flag)
      mf = last_error()
   case default
      sc = fig_remove(pc, len(pc, c_int), flag)
      mc = last_error()
      sf = os_remove(pf, len(pf, c_int), flag)
      mf = last_error()
   endselect
   mc = unrooted(mc)
   mf = unrooted(mf)
   endsubroutine both

   pure recursive function unrooted(m) result(u)
   !< A message with the root's name written as one ('figure_test_os_paths.c' and '.f' as '.x').
   character(len=*), intent(in)  :: m !< Message.
   character(len=:), allocatable :: u !< Its text.
   integer                       :: k !< Where the root is.

   u = m
   k = index(u, 'figure_test_os_paths.c')
   if (k == 0) k = index(u, 'figure_test_os_paths.f')
   if (k > 0) u(k + 21:k + 21) = 'x'
   endfunction unrooted

   recursive subroutine files(ok)
   !< The same file operations on two trees, one per path: statuses equal, messages equal where they hold no
   !< system's reason, and the trees the same (each path's view of both).
   logical, intent(out)          :: ok     !< Outcome.
   integer(c_int)                :: sc, sf !< Statuses.
   character(len=:), allocatable :: mc, mf !< Messages.
   integer                       :: u      !< Unit.
   character(len=*), parameter   :: C = 'figure_test_os_paths.c', F = 'figure_test_os_paths.f' !< The roots.
   character(len=64)             :: names(6) !< Paths checked in both trees.
   integer                       :: k      !< Path.

   ok = .true.
   call both(2, '', 1_c_int, sc, sf, mc, mf)
   call file_case('remove empty', sc, sf, mc, mf, .true., ok)
   call both(1, '', 1_c_int, sc, sf, mc, mf)
   call file_case('make empty', sc, sf, mc, mf, .true., ok)
   sc = fig_remove(C, len(C, c_int), 1_c_int)
   sf = os_remove(F, len(F, c_int), 1_c_int)
   call both(1, '/a/b/c', 1_c_int, sc, sf, mc, mf)
   call file_case('make parents', sc, sf, mc, mf, .true., ok)
   call both(1, '/a/b/c', 1_c_int, sc, sf, mc, mf)
   call file_case('make there', sc, sf, mc, mf, .true., ok)
   call both(1, '/x/y', 0_c_int, sc, sf, mc, mf)
   call file_case('make no parent', sc, sf, mc, mf, .false., ok)
   call both(1, '/a/b/d/', 0_c_int, sc, sf, mc, mf)
   call file_case('make trailing slash', sc, sf, mc, mf, .false., ok)
   call both(1, '/données ∇', 0_c_int, sc, sf, mc, mf)
   call file_case('make UTF-8', sc, sf, mc, mf, .true., ok)
   open(newunit=u, file=C//'/a/file.txt', status='replace', action='write')
   write(u, '(A)') 'c'
   close(u)
   open(newunit=u, file=F//'/a/file.txt', status='replace', action='write')
   write(u, '(A)') 'f'
   close(u)
   call both(1, '/a/file.txt', 1_c_int, sc, sf, mc, mf)
   call file_case('make over a file', sc, sf, mc, mf, .true., ok)
   call both(2, '/a', 0_c_int, sc, sf, mc, mf)
   call file_case('remove not empty', sc, sf, mc, mf, .false., ok)
   call both(2, '/a/file.txt', 0_c_int, sc, sf, mc, mf)
   call file_case('remove file', sc, sf, mc, mf, .true., ok)
   call both(2, '/a/file.txt', 0_c_int, sc, sf, mc, mf)
   call file_case('remove missing', sc, sf, mc, mf, .true., ok)
   call both(2, '/a/b', 1_c_int, sc, sf, mc, mf)
   call file_case('remove tree', sc, sf, mc, mf, .true., ok)
   names = [character(len=64) :: '', '/a', '/a/b', '/a/b/d', '/x', '/données ∇']
   do k = 1, size(names)
      if (fig_file_exists(C//trim(names(k)), len(C//trim(names(k)), c_int)) /=                                       &
          os_file_exists(F//trim(names(k)), len(F//trim(names(k)), c_int)) .or.                                       &
          fig_file_exists(F//trim(names(k)), len(F//trim(names(k)), c_int)) /=                                        &
          os_file_exists(C//trim(names(k)), len(C//trim(names(k)), c_int))) then
         write(error_unit, '(A)') 'file case exists '//trim(names(k))//': the paths differ'
         ok = .false.
      endif
   enddo
   ok = ok .and. fig_file_exists('', 0_c_int) == os_file_exists('', 0_c_int)
   call both(2, '', 1_c_int, sc, sf, mc, mf)
   sc = fig_remove(C, len(C, c_int), 1_c_int)
   sf = os_remove(F, len(F, c_int), 1_c_int)
   ok = ok .and. sc == FIG_OK .and. sf == FIG_OK .and. fig_file_exists(C, len(C, c_int)) == 0_c_int .and.            &
        os_file_exists(F, len(F, c_int)) == 0_c_int
   endsubroutine files

   recursive subroutine times(ok)
   !< File times: each written by one path and read by both, to the byte, for local times across the year (daylight
   !< time's gap and overlap in the zones of Europe and North America), the leap day, 32-bit time_t's end, minutes and
   !< seconds; the malformed and the impossible refused alike; a missing path's time.
   logical, intent(out)          :: ok       !< Outcome.
   character(len=*), parameter   :: P = 'figure_test_os_paths.time' !< The file.
   character(len=19), parameter  :: WHEN(14) = [character(len=19) ::                                                &
      '2026-10-15 09:10', '2026-01-02 23:59:42', '2026-03-29 02:30', '2026-03-29 03:30:00', '2026-10-25 02:30:00',  &
      '2026-03-08 02:30', '2026-11-01 01:30', '2024-02-29 12:00:01', '2038-01-19 03:14:08', '1999-12-31 23:59:59',  &
      '2026-02-30 10:00', '15/10/2026 09:10', '2026-13-01 00:00', '2026-10-15 24:00'] !< Times.
   character(kind=c_char)        :: tc(19), tf(19), tcc(19), tff(19) !< Times read: C++ and Fortran, of each writer.
   integer(c_int)                :: sc, sf   !< Statuses of the writes.
   integer(c_int)                :: r(4)     !< Statuses of the reads.
   character(len=:), allocatable :: mc, mf   !< Messages.
   integer                       :: u        !< Unit.
   integer                       :: k        !< Time.
   logical                       :: same     !< Equal.

   ok = .true.
   open(newunit=u, file=P, status='replace', action='write')
   write(u, '(A)') 'time'
   close(u)
   do k = 1, size(WHEN)
      sc = fig_set_file_time(P, len(P, c_int), trim(WHEN(k)), len_trim(WHEN(k), c_int))
      mc = last_error()
      tc = ' '
      tf = ' '
      r(1) = fig_file_time(P, len(P, c_int), tc)
      r(2) = os_file_time(P, len(P, c_int), tf)
      sf = os_set_file_time(P, len(P, c_int), trim(WHEN(k)), len_trim(WHEN(k), c_int))
      mf = last_error()
      tcc = ' '
      tff = ' '
      r(3) = fig_file_time(P, len(P, c_int), tcc)
      r(4) = os_file_time(P, len(P, c_int), tff)
      same = sc == sf .and. all(r == FIG_OK) .and. all(tc == tf) .and. all(tcc == tff) .and. all(tc == tcc)
      if (sc /= FIG_OK) same = same .and. mc == mf
      if (.not. same) then
         write(error_unit, '(A,2(1X,I0),4(1X,I0))') 'time '//trim(WHEN(k))//': the paths differ:', sc, sf, r
         write(error_unit, '(A)') '  C++ wrote, C++ read ['//chars(tc)//'] Fortran read ['//chars(tf)//']'
         write(error_unit, '(A)') '  Fortran wrote, C++ read ['//chars(tcc)//'] Fortran read ['//chars(tff)//']'
      endif
      ok = ok .and. same
   enddo
   r(1) = fig_file_time('figure_test_os_paths.none', 25_c_int, tc)
   r(2) = os_file_time('figure_test_os_paths.none', 25_c_int, tf)
   ok = ok .and. r(1) == FIG_ERR_FAILED .and. r(2) == r(1) .and. all(tc == ' ') .and. all(tf == ' ')
   open(newunit=u, file=P)
   close(u, status='delete')
   endsubroutine times

   pure recursive function chars(a) result(s)
   !< 19 characters as text.
   character(kind=c_char), intent(in) :: a(19) !< Characters.
   character(len=19)                  :: s     !< Text.
   integer                            :: k     !< Character.

   do k = 1, 19
      s(k:k) = a(k)
   enddo
   endfunction chars

   recursive subroutine times_in_zones(ok)
   !< The time checks in children run under other zones (TZ): Europe/Rome, America/New_York, UTC (POSIX only).
   logical, intent(out)           :: ok   !< Outcome.
   character(len=0)               :: none(0) !< No entries.
   character(len=:), allocatable  :: out, msg !< Output, message.
   integer(c_int)                 :: s    !< Status.
   integer(c_long_long)           :: info(7) !< State.
   character(len=24), parameter   :: ZONES(3) = [character(len=24) :: 'TZ=Europe/Rome', 'TZ=America/New_York', 'TZ=UTC']
   integer                        :: k    !< Zone.

   ok = .true.
#ifndef _WIN32
   do k = 1, size(ZONES)
      call run(.false., [character(len=512) :: self_path, '--times'], [ZONES(k)], '', 1_c_int, '', 0, out, s, msg, info)
      if (s /= FIG_OK .or. info(3) /= 0_c_long_long) then
         write(error_unit, '(A)') 'times in '//trim(ZONES(k))//': failed'//new_line('a')//out
         ok = .false.
      endif
   enddo
#else
   if (size(none) > 0) ok = .false.
#endif
   endsubroutine times_in_zones

   recursive subroutine tree_with_link(ok)
   !< A recursive removal deletes a symbolic link to a folder without entering it, on both paths (POSIX: `ln -s`).
   logical, intent(out)          :: ok      !< Outcome.
   character(len=0)              :: none(0) !< No entries.
   character(len=:), allocatable :: out, msg !< Output, message.
   integer(c_int)                :: s(2)    !< Statuses.
   integer(c_long_long)          :: info(7) !< State.
   integer                       :: u       !< Unit.
   character(len=*), parameter   :: KEEP = 'figure_test_os_paths.keep' !< The folder linked to.
   character(len=*), parameter   :: C = 'figure_test_os_paths.c', F = 'figure_test_os_paths.f' !< The roots.
   integer                       :: k       !< Root.
   character(len=22)             :: root    !< A root.

   ok = .true.
#ifndef _WIN32
   s(1) = os_make_folder(KEEP, len(KEEP, c_int), 1_c_int)
   open(newunit=u, file=KEEP//'/kept.txt', status='replace', action='write')
   write(u, '(A)') 'kept'
   close(u)
   do k = 1, 2
      root = merge(C, F, k == 1)
      s(1) = os_make_folder(root//'/sub', len(root//'/sub', c_int), 1_c_int)
      call run(.false., [character(len=512) :: 'ln', '-s', '../../'//KEEP, root//'/sub/link'], none, '', 1_c_int, '', &
               0, out, s(2), msg, info)
      call run(.false., [character(len=512) :: 'ln', '-s', 'nowhere', root//'/dangling'], none, '', 1_c_int, '',      &
               0, out, s(2), msg, info)
   enddo
   s(1) = fig_remove(C, len(C, c_int), 1_c_int)
   s(2) = os_remove(F, len(F, c_int), 1_c_int)
   ok = s(1) == FIG_OK .and. s(2) == FIG_OK .and. fig_file_exists(C, len(C, c_int)) == 0_c_int .and.                 &
        os_file_exists(F, len(F, c_int)) == 0_c_int .and.                                                             &
        os_file_exists(KEEP//'/kept.txt', len(KEEP//'/kept.txt', c_int)) == 1_c_int
   s(1) = os_remove(KEEP, len(KEEP, c_int), 1_c_int)
   if (.not. ok) write(error_unit, '(A)') 'tree with a link: the paths differ, or the link was entered'
#else
   if (size(none) > 0) ok = .false.
#endif
   endsubroutine tree_with_link
endprogram figure_test_os_paths
