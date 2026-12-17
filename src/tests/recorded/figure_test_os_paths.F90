!< figure_test_os_paths_work, the tasks of figure_test_os_paths: the procedure its tasks' threads run.
module figure_test_os_paths_work
!< figure_test_os_paths_work, the tasks of figure_test_os_paths: the procedure its tasks' threads run.
!<
!< A job records what the worker saw (figure_os_task's calls, from the worker's thread); the main program records it.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_f_pointer, c_int, c_ptr
use, intrinsic :: iso_fortran_env, only : int64, real64
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use figure_os_task, only : os_task_cancelled, os_task_fail, os_task_refuse, os_task_report, os_task_start, &
                           os_task_state, tasks_busy

implicit none
private
public :: job_t, job_main

interface
   function task_on_worker() result(on) bind(C, name='figure_os_task_task_on_worker')
   !< figure_os_task's own query: 1 on a task's thread.
   import :: c_int
   implicit none
   integer(c_int) :: on !< 1 on a worker.
   endfunction task_on_worker
endinterface

type :: job_t
   !< A task's job and what its worker saw.
   integer(c_int)          :: id = 0_c_int        !< The task's handle (written by start before the thread runs).
   integer(c_int)          :: mode = 0_c_int      !< 1 reports and failures, 2 wait for the cancel, 3 refusals, 4 a
                                                  !< stress: 2000 reports, each read back.
   integer(c_int)          :: on_worker = -1_c_int !< On a task's thread, seen from the worker.
   integer(c_int)          :: busy = -1_c_int     !< Tasks busy (tasks_busy), seen from the worker.
   integer(c_int)          :: nested = -1_c_int   !< Status of a task started from the task.
   integer(c_int)          :: refused(2) = -1_c_int !< The refusals of a drawing entry point and of app%next_frame.
   integer(c_int)          :: id_seen = -1_c_int  !< The handle as the worker saw it on its first line.
   logical                 :: cancel_seen = .false. !< The cancel was seen.
   integer(c_int)          :: reports = 0_c_int   !< Reports made.
   real(c_double)          :: seen(8) = 0.0_c_double !< The progress read back after each report.
   character(len=16)       :: said(8) = ''        !< The message read back after each report.
endtype job_t

contains
   recursive subroutine job_main(arg) bind(C, name='figure_test_os_paths_job_main')
   !< The worker: the job's steps.
   type(c_ptr), value     :: arg     !< The job.
   type(job_t), pointer   :: j       !< Job.
   integer(c_int)         :: s       !< A status.
   integer(c_int)         :: nested  !< The nested task's handle.
   integer(int64)         :: i       !< Wait.
   real(c_double)         :: nan     !< A NaN.

   call c_f_pointer(arg, j)
   j%id_seen = j%id
   j%on_worker = task_on_worker()
   j%busy = tasks_busy()
   nan = ieee_value(nan, ieee_quiet_nan) ! (not 0 / 0: invalid raised, a debug build halts)
   select case (j%mode)
   case (1_c_int) ! reports (clamped, a NaN, a kept message) and two failures (the first kept)
      s = report(j, 0.25_c_double, 'quarter', 0_c_int)
      s = report(j, nan, 'nan', 0_c_int)
      s = report(j, 2.0_c_double, '', 1_c_int)
      s = report(j, -1.0_c_double, 'negative', 0_c_int)
      s = report(j, 0.75_c_double, '', 1_c_int)
      s = os_task_fail(j%id, 'first failure', 13_c_int)
      s = os_task_fail(j%id, 'second failure', 14_c_int)
      nested = 0_c_int
      j%nested = os_task_start(job_entry(), arg, nested)
   case (2_c_int) ! wait for the cancel (at most about 20 s)
      do i = 1_int64, 4000_int64
         if (os_task_cancelled(j%id) == 1_c_int) then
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
         if (os_task_cancelled(j%id) == 1_c_int) exit
      enddo
   case (3_c_int) ! a failure, then the refusals: a drawing entry point's (figure_base's) and app%next_frame's
      s = os_task_fail(j%id, 'before', 6_c_int)
      j%refused(1) = os_task_refuse('ig_begin', 8_c_int)
      j%refused(2) = os_task_refuse('app%next_frame', 14_c_int)
      j%cancel_seen = os_task_cancelled(j%id) == 1_c_int
   endselect
   endsubroutine job_main

   recursive function job_entry() result(f)
   !< The worker's entry, as a C function pointer.
   use, intrinsic :: iso_c_binding, only : c_funloc, c_funptr
   type(c_funptr) :: f !< job_main.

   f = c_funloc(job_main)
   endfunction job_entry

   recursive function report(j, fraction, msg, keep) result(s)
   !< A report; the progress and message read back right after it are recorded.
   type(job_t),      intent(inout) :: j     !< Job.
   real(c_double),   intent(in) :: fraction !< Done.
   character(len=*), intent(in) :: msg      !< Message.
   integer(c_int),   intent(in) :: keep     !< 1: keep the previous message.
   integer(c_int)               :: s        !< Status.
   integer(c_int)               :: d, l, st, ts !< State read back.
   real(c_double)               :: f        !< Progress read back.
   character(kind=c_char, len=16) :: m      !< Message read back.

   s = os_task_report(j%id, fraction, msg, len(msg, c_int), keep)
   st = os_task_state(j%id, d, f, m, len(m, c_int), l, ts)
   if (j%reports < size(j%seen, kind=c_int)) then
      j%reports = j%reports + 1_c_int
      j%seen(j%reports) = f
      j%said(j%reports) = m(1:min(l, 16_c_int))
   endif
   endfunction report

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

!< figure_test_os_paths, the Fortran path's operating-system layer: processes, tasks and files, recorded.
program figure_test_os_paths
!< figure_test_os_paths, the Fortran path's operating-system layer: processes, tasks and files, recorded.
!<
!< szaghi/figure#15 P25, P27 (K12): the processes, tasks and file operations of the Fortran path (figure_os_process,
!< figure_os_task, figure_os_files, src/lib/os/). Once a side-by-side test against the native layer's C++
!< (native/figure_process.cpp, figure_task.cpp, figure_files.cpp), to the byte; since P27 the Fortran path runs alone
!< and its results are compared with those recorded from it where it equalled the C++ (figure_test_expect,
!< src/tests/data/sbs): the bytes a child printed (count and digest, line ends as LF), its exit code, killed and
!< detached flags, the statuses and messages; a task's progress, message, status and failure, and what its worker
!< saw; the files' statuses and messages. A message is recorded only where it holds no system's reason (that differs
!< between platforms), and only the cases every platform runs are recorded; the POSIX-only ones (a working folder, a
!< detached program not found, the zones, a tree with symbolic links) are checked by the program itself. The public API
!< (process_object, task_object) runs on the Fortran path: its registries count them (processes_busy, tasks_busy).
!<
!< The files' times: each time written and read back is compared with the C library's own conversion (mktime, then
!< localtime), the oracle the C++ used too, under the machine's zone and, in children, under other zones (TZ); the
!< statuses and the refusals' messages are recorded.
!<
!< The children are this program itself, started again with `--child MODE`, or `--times` (the time checks alone: they
!< record nothing, the parent checks their exit code).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_int, c_int64_t, c_loc, c_long, c_long_long, c_null_ptr, &
                                        c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int32, int64, output_unit, real64
use figure, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK, figure_last_error, process_object, &
                   task_object, task_handle_object
use figure_os_files, only : os_file_exists, os_file_time, os_make_folder, os_remove, os_set_file_time
use figure_os_process, only : os_process_info, os_process_kill, os_process_pending, os_process_release,           &
                              os_process_start, os_process_take, processes_busy
use figure_os_task, only : os_task_cancel, os_task_finish, os_task_release, os_task_start, os_task_state, tasks_busy
use figure_test_expect, only : expect, expect_done
use figure_test_os_paths_work, only : job_t, job_main

implicit none
type, bind(C) :: c_tm
   !< The C library's struct tm (the BSD and glibc members after the standard's: room only on Windows).
   integer(c_int)  :: tm_sec = 0_c_int        !< Seconds.
   integer(c_int)  :: tm_min = 0_c_int        !< Minutes.
   integer(c_int)  :: tm_hour = 0_c_int       !< Hours.
   integer(c_int)  :: tm_mday = 0_c_int       !< Day of the month.
   integer(c_int)  :: tm_mon = 0_c_int        !< Month (0-11).
   integer(c_int)  :: tm_year = 0_c_int       !< Year - 1900.
   integer(c_int)  :: tm_wday = 0_c_int       !< Day of the week.
   integer(c_int)  :: tm_yday = 0_c_int       !< Day of the year.
   integer(c_int)  :: tm_isdst = 0_c_int      !< Daylight time.
   integer(c_long) :: tm_gmtoff = 0_c_long    !< Offset from UTC.
   type(c_ptr)     :: tm_zone = c_null_ptr    !< Zone's name.
endtype c_tm
interface
   subroutine c_exit(code) bind(C, name='exit')
   !< The C library's exit: the exit code, on every compiler.
   import :: c_int
   implicit none
   integer(c_int), value :: code !< Exit code.
   endsubroutine c_exit
#ifdef _WIN32
   function c_mktime(tm) result(t) bind(C, name='_mktime64')
   !< A local time to seconds since the epoch (tm normalized).
   import :: c_int64_t, c_tm
   implicit none
   type(c_tm), intent(inout) :: tm !< Local time.
   integer(c_int64_t)        :: t  !< Seconds.
   endfunction c_mktime
   function c_localtime64_s(tm, t) result(e) bind(C, name='_localtime64_s')
   !< Seconds since the epoch to a local time.
   import :: c_int, c_int64_t, c_tm
   implicit none
   type(c_tm),         intent(out) :: tm !< Local time.
   integer(c_int64_t), intent(in)  :: t  !< Seconds.
   integer(c_int)                  :: e  !< 0 on success.
   endfunction c_localtime64_s
#else
   function c_mktime(tm) result(t) bind(C, name='mktime')
   !< A local time to seconds since the epoch (tm normalized).
   import :: c_int64_t, c_tm
   implicit none
   type(c_tm), intent(inout) :: tm !< Local time.
   integer(c_int64_t)        :: t  !< Seconds (time_t: 64 bits on the platforms built).
   endfunction c_mktime
   function c_localtime_r(t, tm) result(p) bind(C, name='localtime_r')
   !< Seconds since the epoch to a local time.
   import :: c_int64_t, c_ptr, c_tm
   implicit none
   integer(c_int64_t), intent(in)  :: t  !< Seconds.
   type(c_tm),         intent(out) :: tm !< Local time.
   type(c_ptr)                     :: p  !< tm, or NULL.
   endfunction c_localtime_r
#endif
endinterface
character(len=512) :: self_path        !< This program.
character(len=64)  :: mode             !< Child mode.
logical            :: test_passed(9)   !< Per-check outcome.
logical            :: in_child = .false. !< A child: nothing recorded.

call get_command_argument(0, self_path)
call get_command_argument(1, mode)
if (trim(mode) == '--child') then
   call child()
   call c_exit(0_c_int)
endif
if (trim(mode) == '--times') then ! the time checks alone (a child under another TZ): its exit code says
   in_child = .true.
   call times(test_passed(1))
   if (.not. test_passed(1)) call c_exit(1_c_int)
   call c_exit(0_c_int)
endif
test_passed = .false.
call public_api(test_passed(1))
call processes(test_passed(2))
call processes_refused(test_passed(3))
call tasks(test_passed(4))
call files(test_passed(5))
call times(test_passed(6))
call times_in_zones(test_passed(7))
call tree_with_link(test_passed(8))
call tasks_stress(test_passed(9))

write(output_unit, '(A,*(L2))') 'figure_test_os_paths checks:', test_passed
call expect_done()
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

   ! ---- a process ----------------------------------------------------------------------------------------------------
   recursive subroutine run(args, env, cwd, merged, log, kill_after, out, status, msg, info)
   !< Start a process, poll it to its end (killing it after `kill_after` bytes, when positive), and give every byte
   !< taken, the start's status and message, and its final state.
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
   status = os_process_start(id, pa, la, size(args, kind=c_int), cwd, len(cwd, c_int), pe, le,                      &
                             size(env, kind=c_int), merged, merge_int(len(log) > 0), log, len(log, c_int))
   if (status /= FIG_OK) then
      msg = figure_last_error()
      return
   endif
   kill_sent = .false.
   call system_clock(t0, rate)
   do
      s = os_process_pending(id, n, running)
      if (n > 0_c_long_long) then
         allocate(character(len=n) :: buf)
         s = os_process_take(id, buf, n, got)
         out = out//buf(1:got)
         if (running == 1_c_int .and. got > 0_c_long_long) then ! while it runs: complete lines only
            if (buf(got:got) /= achar(10)) torn = torn + 1_c_long_long
         endif
         deallocate(buf)
      endif
      if (kill_after > 0 .and. len(out) >= kill_after .and. .not. kill_sent) then
         s = os_process_kill(id, 0_c_int)
         kill_sent = .true.
      endif
      if (running == 0_c_int .and. n == 0_c_long_long) exit
      call system_clock(t)
      if (real(t - t0, real64) / real(rate, real64) > 30.0_real64) exit
      call pause(0.002_real64)
   enddo
   s = os_process_info(id, r, e, c, k, pid, d)
   call os_process_release(id)
   info = [int(r, c_long_long), int(e, c_long_long), int(c, c_long_long), int(k, c_long_long), int(d, c_long_long),  &
           merge(1_c_long_long, 0_c_long_long, pid > 0_c_long_long), torn]
   endsubroutine run

   pure recursive function merge_int(b) result(i)
   !< 1 for true.
   logical, intent(in) :: b !< Flag.
   integer(c_int)      :: i !< 1 or 0.

   i = merge(1_c_int, 0_c_int, b)
   endfunction merge_int

   recursive subroutine one_run(name, args, env, cwd, merged, log, kill_after, s, msg, info, out)
   !< One case: run, its bytes' line ends made LF (cut at `kill_after`: when the kill lands is the scheduler's), and
   !< recorded (`rec_process`).
   character(len=*),              intent(in)  :: name       !< The case.
   character(len=*),              intent(in)  :: args(:)    !< Program and arguments.
   character(len=*),              intent(in)  :: env(:)     !< NAME=value entries.
   character(len=*),              intent(in)  :: cwd        !< Working directory.
   integer(c_int),                intent(in)  :: merged     !< Standard error merged.
   character(len=*),              intent(in)  :: log        !< Log file ('' captured).
   integer,                       intent(in)  :: kill_after !< Kill after this many bytes (0: never).
   integer(c_int),                intent(out) :: s          !< The start's status.
   character(len=:), allocatable, intent(out) :: msg        !< Its message.
   integer(c_long_long),          intent(out) :: info(7)    !< Final state.
   character(len=:), allocatable, intent(out) :: out        !< Bytes taken.

   call run(args, env, cwd, merged, log, kill_after, out, s, msg, info)
   out = lf_only(out)
   if (kill_after > 0) out = out(1:min(len(out), kill_after))
   call rec_process(name, s, msg, info, out)
   endsubroutine one_run

   ! ---- the checks ---------------------------------------------------------------------------------------------------
   recursive subroutine public_api(ok)
   !< process_object and task_object run on the Fortran path: its registries count them while they work, not after.
   logical, intent(out)          :: ok       !< Outcome.
   type(process_object)          :: p        !< Process.
   type(task_object)             :: t        !< Task.
   character(len=:), allocatable :: lines(:) !< Lines polled.
   integer(c_int)                :: busy_p, busy_t !< Counts.
   integer(int32)                :: stat     !< Status.
   integer                       :: i        !< Wait.
   class(*), allocatable         :: data     !< The task's data.

   call p%start([character(len=512) :: self_path, '--child', 'forever'], stat=stat)
   ok = stat == FIG_OK .and. p%running()
   busy_p = processes_busy(0_c_int) ! the capture's wait: the Fortran registry
   call t%start(sleeper, 0, stat=stat)
   ok = ok .and. stat == FIG_OK
   busy_t = tasks_busy()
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
   call expect('public API: processes busy', int(busy_p, int32))
   call expect('public API: tasks busy', int(busy_t, int32))
   call expect('public API: killed', p%killed())
   call expect('public API: processes busy at the end', int(processes_busy(1_c_int), int32))
   call expect('public API: tasks busy at the end', int(tasks_busy(), int32))
   ok = ok .and. busy_p == 1_c_int .and. busy_t == 1_c_int .and. p%killed() .and. processes_busy(1_c_int) == 0_c_int &
        .and. tasks_busy() == 0_c_int
   if (.not. ok) write(error_unit, '(A,2(1X,I0))') 'public API: busy (processes, tasks):', busy_p, busy_t
   endsubroutine public_api

   recursive subroutine processes(ok)
   !< Processes: output bytes (lines, a last one without newline, 2 MiB, standard error merged or not), exit codes, the
   !< environment, the working folder, a kill, a program not found, detached ones (their logs followed) and a
   !< detached program not found.
   logical, intent(out)          :: ok      !< Outcome.
   character(len=0)              :: none(0) !< No entries.
   character(len=512)            :: a(3)    !< Arguments.
   integer(c_int)                :: k       !< Status of the log's removal.
   integer(c_int)                :: s       !< The start's status.
   character(len=:), allocatable :: msg, out !< Message, bytes.
   integer(c_long_long)          :: info(7) !< State.

   ok = .true.
   a = [character(len=512) :: self_path, '--child', 'lines']
   call one_run('lines', [character(len=512) :: a, '300'], none, '', 1_c_int, '', 0, s, msg, info, out)
   call one_run('bulk', [character(len=512) :: a(1:2), 'bulk'], none, '', 1_c_int, '', 0, s, msg, info, out)
   call one_run('exit merged', [character(len=512) :: a(1:2), 'exit', '7'], none, '', 1_c_int, '', 0, s, msg, info, &
                out)
   call one_run('exit stderr apart', [character(len=512) :: a(1:2), 'exit', '3'], none, '', 0_c_int, '', 0, s, msg, &
                info, out)
   call one_run('env', [character(len=512) :: a(1:2), 'env', 'FIGURE_OS_X'],                                         &
                [character(len=32) :: 'FIGURE_OS_X=a=b c', 'FIGURE_OS_Y=1'], '', 1_c_int, '', 0, s, msg, info, out)
   call one_run('kill', [character(len=512) :: a(1:2), 'forever'], none, '', 1_c_int, '', 10, s, msg, info, out)
   call one_run('not found', [character(len=64) :: 'figure_no_such_program_p25'], none, '', 1_c_int, '', 0, s, msg, &
                info, out)
   ok = ok .and. s /= FIG_OK .and. len(msg) > 0
#ifndef _WIN32
   call one_run('cwd', [character(len=16) :: 'sh', '-c', 'pwd'], none, '/tmp', 1_c_int, '', 0, s, msg, info, out)
   ok = ok .and. s == FIG_OK .and. info(2) == 1_c_long_long .and. info(3) == 0_c_long_long
   if (len(out) >= 4) then
      ok = ok .and. out(len(out) - 3:) == 'tmp'//achar(10)
   else
      ok = .false.
   endif
   if (.not. ok) write(error_unit, '(A,I0,A)') 'process case cwd: status ', s, ', bytes ['//out//']'
   call one_run('missing cwd', [character(len=16) :: 'sh', '-c', 'pwd'], none, '/figure_no_such_dir', 1_c_int, '', &
                0, s, msg, info, out)
   ok = ok .and. s == FIG_ERR_FAILED .and. len(msg) > 0
   if (.not. ok) write(error_unit, '(A,I0,A)') 'process case missing cwd: status ', s, ': '//msg
   ! with an SDL older than 3.4 the folder goes through a shell: the same errors at the start, the same arguments (not
   ! recorded: checked here only; no program named by a relative path: macOS does not take it from the folder)
   call run([character(len=64) :: 'figure_no_such_program_p25'], none, '/tmp', 1_c_int, '', 0, out, s, msg, info)
   ok = ok .and. s == FIG_ERR_FAILED .and. len(msg) > 0
   if (.not. ok) write(error_unit, '(A,I0,A)') 'process case cwd, not found: status ', s, ': '//msg
   call run([character(len=64) :: 'sh', '-c', 'pwd; echo "$0|$1|$2"; exit 5', 'x', '-n $HOME', '''"*'], none, '/bin/', &
            1_c_int, '', 0, out, s, msg, info)
   ok = ok .and. s == FIG_OK .and. info(3) == 5_c_long_long .and. index(out, 'bin'//achar(10)) > 0 .and. &
        index(out, 'x|-n $HOME|''"*'//achar(10)) > 0
   if (.not. ok) write(error_unit, '(A,I0,A)') 'process case cwd, arguments: status ', s, ', bytes ['//out//']'//msg
   call one_run('detached not found', [character(len=64) :: 'figure_no_such_program_p25'], none, '', 1_c_int,        &
                'figure_test_os_paths.log', 0, s, msg, info, out)
   ok = ok .and. s == FIG_ERR_FAILED .and. len(msg) > 0
   if (.not. ok) write(error_unit, '(A,I0,A)') 'process case detached not found: status ', s, ': '//msg
#endif
   call one_run('detached', [character(len=512) :: a, '50'], none, '', 1_c_int, 'figure_test_os_paths.log', 0, s, msg, &
                info, out)
   call one_run('detached env', [character(len=512) :: a(1:2), 'env', 'FIGURE_OS_X'],                              &
                [character(len=32) :: 'FIGURE_OS_X=detached'], '', 1_c_int, 'figure_test_os_paths.log', 0, s, msg, &
                info, out)
   k = os_remove('figure_test_os_paths.log', 24_c_int, 0_c_int) ! the detached children's log
   endsubroutine processes

   recursive subroutine processes_refused(ok)
   !< The arguments refused (statuses and messages); a handle never started.
   logical, intent(out)  :: ok      !< Outcome.
   character(len=0)      :: none(0) !< No entries.
   integer(c_int)        :: r, e, c, k, d !< State.
   integer(c_long_long)  :: n, pid  !< Bytes, pid.
   character(len=8)      :: buf     !< Bytes.
   integer(c_int)        :: s       !< Status.
   character(len=:), allocatable :: m   !< Message.
   character(len=:), allocatable :: pa  !< Packed arguments.
   integer(c_int)                :: la(4) !< Their lengths.
   integer(c_int)                :: id    !< Handle.
   integer(c_long_long)          :: info(7) !< State.
   character(len=:), allocatable :: out   !< Bytes.

   ok = .true.
   call one_run('empty name', [character(len=4) :: ''], none, '', 1_c_int, '', 0, s, m, info, out)
   ! a child started by mistake prints a line and ends (never this program without arguments: the whole test again)
   call one_run('env without =', [character(len=512) :: self_path, '--child', 'env', 'X'],                          &
                [character(len=8) :: 'NOEQUAL'], '', 1_c_int, '', 0, s, m, info, out)
   call one_run('env =value', [character(len=512) :: self_path, '--child', 'env', 'X'], [character(len=8) :: '=x'],  &
                '', 1_c_int, '', 0, s, m, info, out)
   pa = trim(self_path)//'--childenvX'
   la = [len_trim(self_path, c_int), 7_c_int, 3_c_int, 1_c_int]
   s = os_process_start(id, pa, la, 4_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 0_c_int, 'x.log', 5_c_int)
   m = figure_last_error()
   call expect('process refused: a log, not detached: status', int(s, int32))
   call expect('process refused: a log, not detached: message', m)
   ok = ok .and. s == FIG_ERR_ARGUMENT
   s = os_process_start(id, pa, la, 4_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 1_c_int, '', 0_c_int)
   m = figure_last_error()
   call expect('process refused: detached, no log: status', int(s, int32))
   call expect('process refused: detached, no log: message', m)
   ok = ok .and. s == FIG_ERR_ARGUMENT
   s = os_process_start(id, pa, la, 0_c_int, '', 0_c_int, ' ', la, 0_c_int, 1_c_int, 0_c_int, '', 0_c_int)
   m = figure_last_error()
   call expect('process refused: no arguments: status', int(s, int32))
   call expect('process refused: no arguments: message', m)
   ok = ok .and. s == FIG_ERR_ARGUMENT
   s = os_process_pending(12345_c_int, n, r)
   m = figure_last_error()
   call expect('process refused: pending, an unknown handle: status', int(s, int32))
   call expect('process refused: pending, an unknown handle: message', m)
   ok = ok .and. s == FIG_ERR_STATE
   s = os_process_take(12345_c_int, buf, 8_c_long_long, n)
   call expect('process refused: take, an unknown handle: status', int(s, int32))
   ok = ok .and. s == FIG_ERR_STATE
   s = os_process_info(12345_c_int, r, e, c, k, pid, d)
   call expect('process refused: info, an unknown handle: status', int(s, int32))
   ok = ok .and. s == FIG_ERR_STATE
   s = os_process_kill(12345_c_int, 1_c_int)
   call expect('process refused: kill, an unknown handle: status', int(s, int32))
   ok = ok .and. s == FIG_ERR_STATE
   call os_process_release(12345_c_int)
   if (.not. ok) write(error_unit, '(A)') 'processes refused: a status not the one expected'
   endsubroutine processes_refused

   recursive subroutine run_job(j_mode, j, st, msg, fraction, task_status, finish, finish_msg)
   !< A task: its final state and its finish.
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

   j%mode = j_mode
   st = os_task_start(job_entry_c(), c_loc(j), j%id)
   msg = ''
   fraction = 0.0_c_double
   task_status = -1_c_int
   finish = -1_c_int
   finish_msg = ''
   if (st /= FIG_OK) return
   if (j_mode == 2_c_int) then ! cancelled after a moment
      call pause(0.05_real64)
      s = os_task_cancel(j%id)
   endif
   do i = 1, 8000
      s = os_task_state(j%id, d, fraction, buf, len(buf, c_int), l, task_status)
      if (d == 1_c_int) exit
      call pause(0.005_real64)
   enddo
   msg = buf(1:min(l, len(buf, c_int)))
   finish = os_task_finish(j%id)
   finish_msg = figure_last_error()
   if (finish == FIG_OK) finish_msg = ''
   call os_task_release(j%id)
   endsubroutine run_job

   recursive function job_entry_c() result(f)
   !< The worker's entry.
   use, intrinsic :: iso_c_binding, only : c_funloc, c_funptr
   type(c_funptr) :: f !< job_main.

   f = c_funloc(job_main)
   endfunction job_entry_c

   recursive subroutine tasks(ok)
   !< Tasks: reports (clamped, NaN, kept messages), failures (the first kept), a task started from a task, the cancel,
   !< the refusals over a failure; on_worker and busy seen from the worker; and a handle never started.
   logical, intent(out)          :: ok          !< Outcome.
   type(job_t)                   :: jf          !< Job.
   integer(c_int)                :: st, ts, fin !< Statuses.
   character(len=:), allocatable :: mf, ff      !< Messages.
   real(c_double)                :: frf         !< Progress.
   integer(c_int)                :: mode_       !< Job mode.
   integer(c_int)                :: d, l, s     !< State.
   real(c_double)                :: f           !< Progress.
   character(kind=c_char)        :: m(1)        !< Message (not read).
   logical                       :: same        !< As expected.

   ok = .true.
   do mode_ = 1_c_int, 3_c_int
      call run_job(mode_, jf, st, mf, frf, ts, fin, ff)
      call rec_task(mode_, st, mf, frf, ts, fin, ff, jf)
      same = st == FIG_OK .and. jf%id_seen == jf%id .and. jf%on_worker == 1_c_int .and. jf%busy == 1_c_int
      if (.not. same) write(error_unit, '(A,I0,A,4(1X,I0))') 'task mode ', mode_, ': start, handle seen, on worker, '// &
                                                             'busy', st, jf%id_seen - jf%id, jf%on_worker, jf%busy
      ok = ok .and. same
   enddo
   s = os_task_state(777_c_int, d, f, m, 0_c_int, l, st)
   mf = figure_last_error()
   call expect('task 777: message', mf)
   call expect('task 777: finish', int(os_task_finish(777_c_int), int32))
   endsubroutine tasks

   recursive subroutine tasks_stress(ok)
   !< 16 tasks at once, each making 2000 reports and reading each back, while the main thread reads every task's state
   !< in a loop: no lock left held (a procedure's locals shared between threads, as ifx places a non-recursive
   !< procedure's, would leave one: the program hangs), every task ends with its last progress (1) and message.
   logical, intent(out)          :: ok      !< Outcome.
   integer(c_int), parameter     :: N = 16  !< Tasks.
   type(job_t), target           :: jobs(N) !< Jobs.
   integer(c_int)                :: st, d, l, ts, k, alive !< Statuses, task, tasks running.
   real(c_double)                :: f(N)    !< Each task's last progress.
   character(kind=c_char, len=8) :: buf     !< A message.
   character(len=8)              :: m(N)    !< Each task's last message.
   character(len=:), allocatable :: said    !< The messages.
   integer                       :: i       !< Poll.

   ok = .true.
   f = -1.0_c_double
   m = ''
   do k = 1_c_int, N
      jobs(k)%mode = 4_c_int
      jobs(k)%reports = 0_c_int
      st = os_task_start(job_entry_c(), c_loc(jobs(k)), jobs(k)%id)
      ok = ok .and. st == FIG_OK
   enddo
   do i = 1, 2000000
      alive = 0_c_int
      do k = 1_c_int, N
         st = os_task_state(jobs(k)%id, d, f(k), buf, len(buf, c_int), l, ts)
         m(k) = buf(1:min(l, len(buf, c_int)))
         if (d == 0_c_int) alive = alive + 1_c_int
      enddo
      if (alive == 0_c_int) exit
   enddo
   do k = 1_c_int, N
      st = os_task_finish(jobs(k)%id)
      call os_task_release(jobs(k)%id)
      ok = ok .and. st == FIG_OK
   enddo
   said = ''
   do k = 1_c_int, N
      said = said//'['//trim(m(k))//']'
   enddo
   call expect('tasks stress: the last progress', real(f, real64))
   call expect('tasks stress: the last messages', said)
   ok = ok .and. all(f == 1.0_c_double) .and. all(m == 'even')
   if (.not. ok) write(error_unit, '(A)') 'tasks stress: a task did not end as it should'
   endsubroutine tasks_stress

   recursive subroutine one(op, path, flag, sf, mf)
   !< A file operation (1 make folder, 2 remove) under the tree's root.
   integer,                       intent(in)  :: op     !< Operation.
   character(len=*),              intent(in)  :: path   !< Path under the root.
   integer(c_int),                intent(in)  :: flag   !< parents, recursive.
   integer(c_int),                intent(out) :: sf     !< Status.
   character(len=:), allocatable, intent(out) :: mf     !< Message (the root's name as figure_test_os_paths.x).
   character(len=:), allocatable              :: pf     !< The path.

   pf = 'figure_test_os_paths.f'//path
   if (len(path) == 0) pf = '' ! the empty path
   select case (op)
   case (1)
      sf = os_make_folder(pf, len(pf, c_int), flag)
   case default
      sf = os_remove(pf, len(pf, c_int), flag)
   endselect
   mf = unrooted(figure_last_error())
   endsubroutine one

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
   !< File operations on a tree: statuses recorded, messages where they hold no system's reason, and which paths
   !< exist.
   logical, intent(out)          :: ok     !< Outcome.
   integer(c_int)                :: sf     !< Status.
   character(len=:), allocatable :: mf     !< Message.
   integer                       :: u      !< Unit.
   character(len=*), parameter   :: F = 'figure_test_os_paths.f' !< The root.
   character(len=64)             :: names(6) !< Paths checked.
   integer                       :: k      !< Path.

   ok = .true.
   call one(2, '', 1_c_int, sf, mf)
   call rec_file('remove empty', sf, mf, .true.)
   call one(1, '', 1_c_int, sf, mf)
   call rec_file('make empty', sf, mf, .true.)
   sf = os_remove(F, len(F, c_int), 1_c_int)
   call one(1, '/a/b/c', 1_c_int, sf, mf)
   call rec_file('make parents', sf, mf, .true.)
   call one(1, '/a/b/c', 1_c_int, sf, mf)
   call rec_file('make there', sf, mf, .true.)
   call one(1, '/x/y', 0_c_int, sf, mf)
   call rec_file('make no parent', sf, mf, .false.)
   call one(1, '/a/b/d/', 0_c_int, sf, mf)
   call rec_file('make trailing slash', sf, mf, .false.)
   call one(1, '/données ∇', 0_c_int, sf, mf)
   call rec_file('make UTF-8', sf, mf, .true.)
   open(newunit=u, file=F//'/a/file.txt', status='replace', action='write')
   write(u, '(A)') 'f'
   close(u)
   call one(1, '/a/file.txt', 1_c_int, sf, mf)
   call rec_file('make over a file', sf, mf, .true.)
   call one(2, '/a', 0_c_int, sf, mf)
   call rec_file('remove not empty', sf, mf, .false.)
   call one(2, '/a/file.txt', 0_c_int, sf, mf)
   call rec_file('remove file', sf, mf, .true.)
   call one(2, '/a/file.txt', 0_c_int, sf, mf)
   call rec_file('remove missing', sf, mf, .true.)
   call one(2, '/a/b', 1_c_int, sf, mf)
   call rec_file('remove tree', sf, mf, .true.)
   names = [character(len=64) :: '', '/a', '/a/b', '/a/b/d', '/x', '/données ∇']
   do k = 1, size(names)
      call expect('file exists: root'//trim(names(k)), int(os_file_exists(F//trim(names(k)), &
                                                                          len(F//trim(names(k)), c_int)), int32))
   enddo
   call expect('file exists: the empty path', int(os_file_exists('', 0_c_int), int32))
   call one(2, '', 1_c_int, sf, mf)
   sf = os_remove(F, len(F, c_int), 1_c_int)
   ok = ok .and. sf == FIG_OK .and. os_file_exists(F, len(F, c_int)) == 0_c_int
   endsubroutine files

   recursive subroutine times(ok)
   !< File times: each written and read back, compared with the C library's conversion of the same local time
   !< (`local_time`), across the year (daylight time's gap and overlap in the zones of Europe and North America), the
   !< leap day, 32-bit time_t's end, minutes and seconds; the malformed and the impossible refused, the file's time
   !< kept; a missing path's time. The statuses and the refusals' messages are recorded (not in a child).
   logical, intent(out)          :: ok       !< Outcome.
   character(len=*), parameter   :: P = 'figure_test_os_paths.time' !< The file.
   character(len=19), parameter  :: WHEN(14) = [character(len=19) ::                                                &
      '2026-10-15 09:10', '2026-01-02 23:59:42', '2026-03-29 02:30', '2026-03-29 03:30:00', '2026-10-25 02:30:00',  &
      '2026-03-08 02:30', '2026-11-01 01:30', '2024-02-29 12:00:01', '2038-01-19 03:14:08', '1999-12-31 23:59:59',  &
      '2026-02-30 10:00', '15/10/2026 09:10', '2026-13-01 00:00', '2026-10-15 24:00'] !< Times.
   character(kind=c_char)        :: before(19), after(19) !< Times read before and after a write.
   integer(c_int)                :: sf       !< Status of the write.
   integer(c_int)                :: r(2)     !< Statuses of the reads.
   character(len=:), allocatable :: mf       !< Message.
   character(len=19)             :: want     !< The C library's local time.
   integer                       :: u        !< Unit.
   integer                       :: k        !< Time.
   logical                       :: same     !< As expected.

   ok = .true.
   open(newunit=u, file=P, status='replace', action='write')
   write(u, '(A)') 'time'
   close(u)
   do k = 1, size(WHEN)
      before = ' '
      after = ' '
      r(1) = os_file_time(P, len(P, c_int), before)
      sf = os_set_file_time(P, len(P, c_int), trim(WHEN(k)), len_trim(WHEN(k), c_int))
      mf = figure_last_error()
      r(2) = os_file_time(P, len(P, c_int), after)
      if (.not. in_child) then
         call expect('time '//trim(WHEN(k))//': status', int(sf, int32))
         if (sf /= FIG_OK) call expect('time '//trim(WHEN(k))//': message', mf)
      endif
      same = all(r == FIG_OK)
      if (sf == FIG_OK) then
         want = local_time(trim(WHEN(k)))
         same = same .and. chars(after) == want
      else
         same = same .and. all(after == before) .and. k > 10 ! the last four are refused
      endif
      if (.not. same) then
         write(error_unit, '(A,3(1X,I0))') 'time '//trim(WHEN(k))//': not as expected:', sf, r
         write(error_unit, '(A)') '  read ['//chars(after)//'], the C library''s ['//want//'], before ['// &
                                  chars(before)//']'
      endif
      ok = ok .and. same
   enddo
   r(1) = os_file_time('figure_test_os_paths.none', 25_c_int, after)
   if (.not. in_child) call expect('time of a missing file: status', int(r(1), int32))
   ok = ok .and. r(1) == FIG_ERR_FAILED .and. all(after == ' ')
   open(newunit=u, file=P)
   close(u, status='delete')
   endsubroutine times

   recursive function local_time(s) result(t)
   !< "YYYY-MM-DD hh:mm[:ss]" (well formed, a date), a local time with the local rule deciding daylight time (mktime,
   !< tm_isdst -1), as the C library gives it back (localtime): "YYYY-MM-DD hh:mm:ss".
   character(len=*), intent(in) :: s  !< Text.
   character(len=19)            :: t  !< Local time.
   type(c_tm)                   :: tm !< Local time.
   integer(c_int64_t)           :: e  !< Seconds since the epoch.

   tm%tm_year = num(s, 1, 4) - 1900_c_int
   tm%tm_mon = num(s, 6, 2) - 1_c_int
   tm%tm_mday = num(s, 9, 2)
   tm%tm_hour = num(s, 12, 2)
   tm%tm_min = num(s, 15, 2)
   tm%tm_sec = 0_c_int
   if (len(s) == 19) tm%tm_sec = num(s, 18, 2)
   tm%tm_isdst = -1_c_int
   e = c_mktime(tm)
#ifdef _WIN32
   if (c_localtime64_s(tm, e) /= 0_c_int) tm = c_tm()
#else
   if (.not. c_associated_tm(c_localtime_r(e, tm))) tm = c_tm()
#endif
   write(t, '(I4.4,A,I2.2,A,I2.2,A,I2.2,A,I2.2,A,I2.2)') tm%tm_year + 1900_c_int, '-', tm%tm_mon + 1_c_int, '-', &
      tm%tm_mday, ' ', tm%tm_hour, ':', tm%tm_min, ':', tm%tm_sec
   endfunction local_time

   pure recursive function num(s, at, n) result(v)
   !< The digits s(at:at+n-1) as a number.
   character(len=*), intent(in) :: s  !< Text.
   integer,          intent(in) :: at !< First digit.
   integer,          intent(in) :: n  !< Digits.
   integer(c_int)               :: v  !< Value.
   integer                      :: k  !< Digit.

   v = 0_c_int
   do k = at, at + n - 1
      v = 10_c_int * v + int(ichar(s(k:k)) - ichar('0'), c_int)
   enddo
   endfunction num

   recursive function c_associated_tm(p) result(yes)
   !< localtime_r's result not NULL.
   use, intrinsic :: iso_c_binding, only : c_associated
   type(c_ptr), intent(in) :: p   !< Result.
   logical                 :: yes !< Not NULL.

   yes = c_associated(p)
   endfunction c_associated_tm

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
      call run([character(len=512) :: self_path, '--times'], [ZONES(k)], '', 1_c_int, '', 0, out, s, msg, info)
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
   !< A recursive removal deletes a symbolic link to a folder without entering it (POSIX: `ln -s`).
   logical, intent(out)          :: ok      !< Outcome.
   character(len=0)              :: none(0) !< No entries.
   character(len=:), allocatable :: out, msg !< Output, message.
   integer(c_int)                :: s(2)    !< Statuses.
   integer(c_long_long)          :: info(7) !< State.
   integer                       :: u       !< Unit.
   character(len=*), parameter   :: KEEP = 'figure_test_os_paths.keep' !< The folder linked to.
   character(len=*), parameter   :: F = 'figure_test_os_paths.f' !< The root.

   ok = .true.
#ifndef _WIN32
   s(1) = os_make_folder(KEEP, len(KEEP, c_int), 1_c_int)
   open(newunit=u, file=KEEP//'/kept.txt', status='replace', action='write')
   write(u, '(A)') 'kept'
   close(u)
   s(1) = os_make_folder(F//'/sub', len(F//'/sub', c_int), 1_c_int)
   call run([character(len=512) :: 'ln', '-s', '../../'//KEEP, F//'/sub/link'], none, '', 1_c_int, '', 0, out, s(2), &
            msg, info)
   call run([character(len=512) :: 'ln', '-s', 'nowhere', F//'/dangling'], none, '', 1_c_int, '', 0, out, s(2), msg, &
            info)
   s(2) = os_remove(F, len(F, c_int), 1_c_int)
   ok = s(2) == FIG_OK .and. os_file_exists(F, len(F, c_int)) == 0_c_int .and.                                       &
        os_file_exists(KEEP//'/kept.txt', len(KEEP//'/kept.txt', c_int)) == 1_c_int
   s(1) = os_remove(KEEP, len(KEEP, c_int), 1_c_int)
   if (.not. ok) write(error_unit, '(A)') 'tree with a link: not removed, or the link was entered'
#else
   if (size(none) > 0) ok = .false.
#endif
   endsubroutine tree_with_link

   ! ---- the recorded values -----------------------------------------------------------------------------------------
   recursive subroutine rec_process(name, s, msg, info, out)
   !< A process case recorded: the start's status, its message (not for FIG_ERR_FAILED: the system's reason), the
   !< final state (a killed process's exit code as 0: the signal's number is POSIX's), and the bytes taken (their
   !< count and digest, line ends as LF). The POSIX-only cases (a working folder, a detached program not found) are
   !< checked by the program itself: the recording is the same everywhere.
   character(len=*),     intent(in) :: name    !< The case.
   integer(c_int),       intent(in) :: s       !< The start's status.
   character(len=*),     intent(in) :: msg     !< Its message.
   integer(c_long_long), intent(in) :: info(7) !< Final state.
   character(len=*),     intent(in) :: out     !< Bytes taken (line ends as LF).
   integer(int32)                   :: state(7) !< The state recorded.

   if (name == 'cwd' .or. name == 'missing cwd' .or. name == 'detached not found') return
   call expect('process '//name//': status', int(s, int32))
   if (s /= FIG_OK .and. s /= FIG_ERR_FAILED) call expect('process '//name//': message', msg)
   state = int(info, int32)
   if (info(4) == 1_c_long_long) state(3) = 0_int32
   call expect('process '//name//': state', state)
   call expect('process '//name//': bytes', len(out, int32))
   call expect('process '//name//': digest', digest(out))
   endsubroutine rec_process

   recursive subroutine rec_task(m, st, msg, fraction, ts, fin, finish_msg, j)
   !< A task case recorded: the start's status, the last message and progress, the failure's status, finish's status
   !< and message, and what the worker saw.
   integer(c_int),   intent(in) :: m          !< The job's mode.
   integer(c_int),   intent(in) :: st         !< The start's status.
   character(len=*), intent(in) :: msg        !< The last message.
   real(c_double),   intent(in) :: fraction   !< The last progress.
   integer(c_int),   intent(in) :: ts         !< The failure's status.
   integer(c_int),   intent(in) :: fin        !< finish's status.
   character(len=*), intent(in) :: finish_msg !< finish's message.
   type(job_t),      intent(in) :: j          !< The job, as the worker left it.
   character(len=:), allocatable :: l         !< Labels' stem.
   character(len=:), allocatable :: said      !< The messages read back.
   integer                       :: k         !< Report.

   l = 'task mode '//itoa(int(m, int32))//': '
   call expect(l//'start', int(st, int32))
   call expect(l//'message', msg)
   call expect(l//'progress', real(fraction, real64))
   call expect(l//'failure status', int(ts, int32))
   call expect(l//'finish', int(fin, int32))
   call expect(l//'finish message', finish_msg)
   call expect(l//'on worker', int(j%on_worker, int32))
   call expect(l//'busy', int(j%busy, int32))
   call expect(l//'nested', int(j%nested, int32))
   call expect(l//'refused', int(j%refused, int32))
   call expect(l//'cancel seen', j%cancel_seen)
   call expect(l//'reports', int(j%reports, int32))
   call expect(l//'progress read back', real(j%seen, real64))
   said = ''
   do k = 1, size(j%said)
      said = said//'['//trim(j%said(k))//']'
   enddo
   call expect(l//'messages read back', said)
   endsubroutine rec_task

   recursive subroutine rec_file(name, s, m, exact)
   !< A file operation recorded: its status and, `exact` and refused, its message (no system's reason in it).
   character(len=*), intent(in) :: name  !< The case.
   integer(c_int),   intent(in) :: s     !< Status.
   character(len=*), intent(in) :: m     !< Message.
   logical,          intent(in) :: exact !< Record the message.

   call expect('file '//name//': status', int(s, int32))
   if (exact .and. s /= FIG_OK) call expect('file '//name//': message', m)
   endsubroutine rec_file

   pure recursive function lf_only(text) result(t)
   !< `text` without its carriage returns (Windows' line ends as LF).
   character(len=*), intent(in)  :: text !< Text.
   character(len=:), allocatable :: t    !< Text.
   integer                       :: i, n !< Characters.

   allocate(character(len=len(text)) :: t)
   n = 0
   do i = 1, len(text)
      if (text(i:i) == achar(13)) cycle
      n = n + 1
      t(n:n) = text(i:i)
   enddo
   t = t(1:n)
   endfunction lf_only

   pure recursive function digest(text) result(d)
   !< 64 bits of digest of bytes: FNV-1a (32-bit) from two offset bases, in hexadecimal.
   character(len=*), intent(in) :: text  !< Bytes.
   character(len=16)            :: d     !< Digest.
   integer(int64), parameter    :: PRIME = 16777619_int64, MASK = 4294967295_int64 !< FNV-1a's prime, 32 bits.
   integer(int64)               :: h1, h2 !< Hashes.
   integer                      :: k      !< Byte.

   h1 = 2166136261_int64
   h2 = 3735928559_int64
   do k = 1, len(text)
      h1 = iand(ieor(h1, int(ichar(text(k:k)), int64)) * PRIME, MASK)
      h2 = iand(ieor(h2, int(ichar(text(k:k)), int64)) * PRIME, MASK)
   enddo
   write(d, '(2Z8.8)') h1, h2
   endfunction digest

   pure recursive function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa
endprogram figure_test_os_paths
