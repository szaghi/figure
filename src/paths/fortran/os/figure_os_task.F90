!< figure_os_task, the tasks' operating-system layer on the Fortran path: Fortran procedures run on SDL3's threads.
module figure_os_task
!< figure_os_task, the tasks' operating-system layer on the Fortran path: Fortran procedures run on SDL3's threads.
!<
!< The seam of `figure_task` and of `figure_base`'s refusal of drawing calls from a task (szaghi/figure#15 §2, P25),
!< in Fortran over SDL3: the same names as src/paths/imgui/os/figure_os_task.F90 (the native layer's
!< native/figure_task.cpp) and the same semantics. A task is an SDL thread (64 MiB of stack) that calls a C function
!< pointer (`figure_task`'s bind(C) trampoline) with an opaque argument. Its progress, its message, its end and its
!< failure are kept here, behind an SDL mutex of its own, and read by the main thread when it likes; each report and
!< the end wake the frame loop (native's fig_wake). Cancellation is cooperative: an SDL atomic the task reads at its
!< safe points. The task a thread runs is held in an SDL thread-local slot: the drawing entry points ask
!< `os_task_refuse`, which on a worker records the refusal in the task (FIG_ERR_STATE and its message), asks the task
!< to stop, and answers 1.
!<
!< The registry is a list of handles (`id`) to records allocated one by one (a record never moves while its thread
!< reads it), guarded by an SDL mutex. The native frame loop and the native drawing entry points reach it through
!< the hooks this module registers at its first task (fig_set_task_hooks): busy (the capture's wait), on a worker,
!< refuse; the Fortran frame loop (H4) asks `tasks_busy` directly.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_f_procpointer,      &
                                        c_funloc, c_funptr, c_int, c_int32_t, c_int64_t, c_loc, c_null_funptr,     &
                                        c_null_ptr, c_ptr
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_os_sdl, only : os_begin_thread, os_cstr, os_end_thread, os_fail, os_sdl_error, os_wake, sdl_atomic_int, &
                          SDL_CompareAndSwapAtomicInt, SDL_CreateMutex, SDL_CreateProperties,                        &
                          SDL_CreateThreadWithPropertiesRuntime, SDL_Delay, SDL_DestroyMutex, SDL_DestroyProperties, &
                          SDL_GetAtomicInt, SDL_GetTLS, SDL_LockMutex, SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER, &
                          SDL_PROP_THREAD_CREATE_NAME_STRING, SDL_PROP_THREAD_CREATE_STACKSIZE_NUMBER,               &
                          SDL_PROP_THREAD_CREATE_USERDATA_POINTER, SDL_SetAtomicInt, SDL_SetNumberProperty,          &
                          SDL_SetPointerProperty, SDL_SetStringProperty, SDL_SetTLS, SDL_UnlockMutex, SDL_WaitThread

implicit none
private
public :: os_task_cancel, os_task_cancelled, os_task_fail, os_task_finish, os_task_refuse, os_task_release
public :: os_task_report, os_task_start, os_task_state
public :: tasks_busy

interface
   subroutine task_entry(arg) bind(C)
   !< A task's procedure: `figure_task`'s trampoline.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: arg !< Its argument.
   endsubroutine task_entry

   subroutine fig_set_task_hooks(busy, on_worker, refuse) bind(C, name='fig_set_task_hooks')
   !< Native's frame loop and drawing entry points: ask this registry too.
   import :: c_funptr
   implicit none
   type(c_funptr), value :: busy      !< int busy(void).
   type(c_funptr), value :: on_worker !< int on_worker(void).
   type(c_funptr), value :: refuse    !< int refuse(const char*, int).
   endsubroutine fig_set_task_hooks
endinterface

type :: task_rec
   !< A task: allocated alone (its address is the thread's argument and its thread-local value).
   integer(c_int)                :: id = 0_c_int            !< Its handle.
   type(c_ptr)                   :: thread = c_null_ptr     !< SDL_Thread (NULL once waited for).
   type(c_funptr)                :: fn = c_null_funptr      !< The procedure.
   procedure(task_entry), pointer, nopass :: entry => null() !< ... as a Fortran procedure pointer (set by start).
   type(c_ptr)                   :: arg = c_null_ptr        !< Its argument.
   type(c_ptr)                   :: m = c_null_ptr          !< SDL_Mutex guarding what follows.
   real(c_double)                :: fraction = -1.0_c_double !< The last report, in [0, 1]; negative: none yet.
   character(len=:), allocatable :: message                 !< The last report's message.
   character(len=:), allocatable :: error                   !< The failure's message.
   integer(c_int)                :: status = FIG_OK         !< The failure's status: FIG_ERR_FAILED, FIG_ERR_STATE.
   type(sdl_atomic_int)          :: cancel                  !< 1: asked to stop.
   type(sdl_atomic_int)          :: done                    !< 1: the procedure has returned.
endtype task_rec

type :: task_slot
   !< An entry of the registry.
   type(task_rec), pointer :: t => null() !< The task.
endtype task_slot

! 64 MiB of stack: Fortran puts automatic arrays and temporaries there, and a secondary thread's default is small
! (512 KiB on macOS). Address space only: pages are committed as they are used.
integer(c_int64_t), parameter :: STACK = 64_c_int64_t * 1024_c_int64_t * 1024_c_int64_t !< Stack [bytes].

type(task_slot), allocatable, save :: reg(:)               !< The registry (reg(1:nreg)).
integer(c_int),               save :: nreg = 0_c_int       !< Tasks registered.
integer(c_int),               save :: next_id = 1_c_int    !< The next handle.
type(c_ptr),                  save :: reg_m = c_null_ptr   !< SDL_Mutex guarding the registry.
type(sdl_atomic_int), target, save :: reg_state            !< 0 none, 1 being made, 2 ready (the mutex, the hooks).
type(sdl_atomic_int), target, save :: tls_current          !< SDL_TLSID: the task a thread runs (NULL: not a worker).

contains
   ! ---- the registry -------------------------------------------------------------------------------------------------
   recursive function registry_ready() result(ok)
   !< Make the registry's mutex and register the native hooks, once (any thread; the first caller makes them).
   logical        :: ok  !< The registry exists.
   integer(c_int) :: old !< An atomic's previous value.

   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) then
      if (SDL_CompareAndSwapAtomicInt(reg_state, 0_c_int, 1_c_int)) then
         reg_m = SDL_CreateMutex()
         if (c_associated(reg_m)) then
            allocate(reg(8))
            call fig_set_task_hooks(c_funloc(tasks_busy), c_funloc(task_on_worker), c_funloc(task_refuse))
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

   recursive function find(id) result(t)
   !< The task of handle `id` (null if none).
   integer(c_int), intent(in) :: id !< Handle.
   type(task_rec), pointer    :: t  !< Task.
   integer(c_int)             :: k  !< Entry.

   t => null()
   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) return
   call SDL_LockMutex(reg_m)
   do k = 1_c_int, nreg
      if (reg(k)%t%id == id) then
         t => reg(k)%t
         exit
      endif
   enddo
   call SDL_UnlockMutex(reg_m)
   endfunction find

   recursive subroutine registry_add(t)
   !< Register a task (its handle given here). Called with the registry ready.
   type(task_rec), pointer, intent(in) :: t   !< Task.
   type(task_slot), allocatable         :: grown(:) !< The registry, grown.
   integer(c_int)                       :: k   !< Entry.

   call SDL_LockMutex(reg_m)
   if (nreg == size(reg, kind=c_int)) then
      allocate(grown(2 * size(reg)))
      do k = 1_c_int, nreg
         grown(k)%t => reg(k)%t
      enddo
      call move_alloc(grown, reg)
   endif
   nreg = nreg + 1_c_int
   t%id = next_id
   next_id = next_id + 1_c_int
   reg(nreg)%t => t
   call SDL_UnlockMutex(reg_m)
   endsubroutine registry_add

   recursive subroutine registry_remove(id)
   !< Forget the entry of handle `id`.
   integer(c_int), intent(in) :: id !< Handle.
   integer(c_int)             :: k  !< Entry.
   integer(c_int)             :: j  !< Following entry.

   call SDL_LockMutex(reg_m)
   do k = 1_c_int, nreg
      if (reg(k)%t%id == id) then
         do j = k, nreg - 1_c_int
            reg(j)%t => reg(j + 1_c_int)%t
         enddo
         reg(nreg)%t => null()
         nreg = nreg - 1_c_int
         exit
      endif
   enddo
   call SDL_UnlockMutex(reg_m)
   endsubroutine registry_remove

   recursive function text_of(s, n) result(t)
   !< The `n` bytes of `s` as text (none for a negative `n`).
   character(kind=c_char), intent(in) :: s(*) !< Bytes.
   integer(c_int),         intent(in) :: n    !< Their count.
   character(len=:), allocatable      :: t    !< Text.
   integer(c_int)                     :: i    !< Byte.

   allocate(character(len=max(n, 0_c_int)) :: t)
   do i = 1_c_int, n
      t(i:i) = s(i)
   enddo
   endfunction text_of

   ! ---- the worker's thread ------------------------------------------------------------------------------------------
   recursive function task_main(data) result(rc) bind(C, name='figure_os_task_task_main')
   !< The worker thread's entry: the task's procedure on its argument; then done, and the frame loop woken.
   type(c_ptr), value                :: data !< The task (task_rec).
   integer(c_int)                    :: rc   !< Thread's status.
   type(task_rec), pointer           :: t    !< Task.
   logical(c_bool)                   :: ok   !< SDL's answer (not used).
   integer(c_int)                    :: old  !< An atomic's previous value.

   call c_f_pointer(data, t)
   ok = SDL_SetTLS(tls_current, data, c_null_funptr)
   call t%entry(t%arg) ! the record's procedure pointer: ifx keeps a local procedure pointer in static memory
   ok = SDL_SetTLS(tls_current, c_null_ptr, c_null_funptr)
   old = SDL_SetAtomicInt(t%done, 1_c_int)
   call os_wake()
   rc = 0_c_int
   endfunction task_main

   ! ---- the seam -----------------------------------------------------------------------------------------------------
   recursive function os_task_start(fn, arg, id) result(status)
   !< Run fn(arg) on a worker thread. `id` is written before the thread starts (volatile: the store is not deferred to
   !< the return), so the task's handle holds it from its first line.
   type(c_funptr), value                  :: fn     !< The bind(C) trampoline.
   type(c_ptr),    value                  :: arg    !< Its argument.
   integer(c_int), intent(out), volatile  :: id     !< Handle.
   integer(c_int)                         :: status !< Status: FIG_OK or FIG_ERR_*.
   type(task_rec), pointer                :: t      !< The new task.
   integer(c_int32_t)                     :: props  !< Thread properties.
   character(len=:), allocatable          :: err    !< SDL's error.
   logical(c_bool)                        :: ok     !< SDL's answer (not used).

   id = 0_c_int
   if (task_on_worker() == 1_c_int) then
      status = os_fail(FIG_ERR_STATE, 'task: a task cannot start another task')
      return
   endif
   if (.not. c_associated(fn)) then
      status = os_fail(FIG_ERR_ARGUMENT, 'task: no procedure')
      return
   endif
   if (.not. registry_ready()) then
      status = os_fail(FIG_ERR_FAILED, 'task: '//os_sdl_error())
      return
   endif
   allocate(t)
   t%fn = fn
   call c_f_procpointer(fn, t%entry)
   t%arg = arg
   t%fraction = -1.0_c_double
   t%message = ''
   t%error = ''
   t%m = SDL_CreateMutex()
   if (.not. c_associated(t%m)) then
      status = os_fail(FIG_ERR_FAILED, 'task: '//os_sdl_error())
      deallocate(t)
      return
   endif
   call registry_add(t)
   props = SDL_CreateProperties()
   ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER),                        &
                               transfer(c_funloc(task_main), c_null_ptr)) ! a function as SDL takes it
   ok = SDL_SetStringProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_NAME_STRING), os_cstr('figure task'))
   ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_USERDATA_POINTER), c_loc(t))
   ok = SDL_SetNumberProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_STACKSIZE_NUMBER), STACK)
   id = t%id ! before the thread starts: the task's handle holds it from its first line
   t%thread = SDL_CreateThreadWithPropertiesRuntime(props, os_begin_thread(), os_end_thread())
   call SDL_DestroyProperties(props)
   if (.not. c_associated(t%thread)) then
      id = 0_c_int
      err = os_sdl_error()
      call registry_remove(t%id)
      call SDL_DestroyMutex(t%m)
      deallocate(t)
      status = os_fail(FIG_ERR_FAILED, 'task: cannot start a thread: '//err)
      return
   endif
   status = FIG_OK
   endfunction os_task_start

   recursive function os_task_state(id, done, fraction, msg, msg_len, length, task_status) result(status)
   !< A task's end, last progress and message (copied into msg, up to msg_len bytes), and its failure's status.
   integer(c_int),         value       :: id          !< Handle.
   integer(c_int),         intent(out) :: done        !< 1 once ended.
   real(c_double),         intent(out) :: fraction    !< Last progress (negative: none yet).
   character(kind=c_char), intent(out) :: msg(*)      !< Its message (up to msg_len bytes).
   integer(c_int),         value       :: msg_len     !< Buffer size [bytes].
   integer(c_int),         intent(out) :: length      !< Message length [bytes].
   integer(c_int),         intent(out) :: task_status !< FIG_OK or the failure's status.
   integer(c_int)                      :: status      !< Status: FIG_OK or FIG_ERR_STATE.
   type(task_rec), pointer             :: t           !< Task.
   integer(c_int)                      :: i           !< Byte.

   done = 0_c_int
   fraction = -1.0_c_double
   length = 0_c_int
   task_status = FIG_OK
   t => find(id)
   if (.not. associated(t)) then
      status = os_fail(FIG_ERR_STATE, 'task: not started')
      return
   endif
   done = SDL_GetAtomicInt(t%done)
   call SDL_LockMutex(t%m)
   fraction = t%fraction
   length = len(t%message, c_int)
   do i = 1_c_int, min(length, msg_len)
      msg(i) = t%message(i:i)
   enddo
   task_status = t%status
   call SDL_UnlockMutex(t%m)
   status = FIG_OK
   endfunction os_task_state

   recursive function os_task_report(id, fraction, msg, msg_len, keep_message) result(status)
   !< Progress from the task (clamped to [0, 1] as std::max(0, std::min(1, f)): a NaN is 1); the frame loop woken.
   integer(c_int),         value      :: id           !< Handle.
   real(c_double),         value      :: fraction     !< Done [0, 1].
   character(kind=c_char), intent(in) :: msg(*)       !< Message.
   integer(c_int),         value      :: msg_len      !< Its length [bytes].
   integer(c_int),         value      :: keep_message !< 1: keep the previous message.
   integer(c_int)                     :: status       !< Status.
   type(task_rec), pointer            :: t            !< Task.
   real(c_double)                     :: f            !< Clamped.

   t => find(id)
   if (.not. associated(t)) then
      status = FIG_ERR_STATE
      return
   endif
   f = 1.0_c_double
   if (fraction < 1.0_c_double) f = fraction ! std::min(1.0, fraction)
   if (.not. (0.0_c_double < f)) f = 0.0_c_double ! std::max(0.0, f)
   call SDL_LockMutex(t%m)
   t%fraction = f
   if (keep_message == 0_c_int) t%message = text_of(msg, msg_len)
   call SDL_UnlockMutex(t%m)
   call os_wake()
   status = FIG_OK
   endfunction os_task_report

   recursive function os_task_fail(id, msg, msg_len) result(status)
   !< A failure reported by the task (the first one is kept).
   integer(c_int),         value      :: id      !< Handle.
   character(kind=c_char), intent(in) :: msg(*)  !< Message.
   integer(c_int),         value      :: msg_len !< Its length [bytes].
   integer(c_int)                     :: status  !< Status.
   type(task_rec), pointer            :: t       !< Task.

   t => find(id)
   if (.not. associated(t)) then
      status = FIG_ERR_STATE
      return
   endif
   call SDL_LockMutex(t%m)
   if (t%status == FIG_OK) then ! the first failure is kept
      t%status = FIG_ERR_FAILED
      t%error = text_of(msg, msg_len)
   endif
   call SDL_UnlockMutex(t%m)
   status = FIG_OK
   endfunction os_task_fail

   recursive function os_task_cancel(id) result(status)
   !< Ask a task to stop.
   integer(c_int), value   :: id     !< Handle.
   integer(c_int)          :: status !< Status.
   type(task_rec), pointer :: t      !< Task.
   integer(c_int)          :: old    !< The atomic's previous value.

   t => find(id)
   if (.not. associated(t)) then
      status = os_fail(FIG_ERR_STATE, 'task: not started')
      return
   endif
   old = SDL_SetAtomicInt(t%cancel, 1_c_int)
   status = FIG_OK
   endfunction os_task_cancel

   recursive function os_task_cancelled(id) result(cancelled)
   !< 1 once the task was asked to stop.
   integer(c_int), value   :: id        !< Handle.
   integer(c_int)          :: cancelled !< 1: asked to stop.
   type(task_rec), pointer :: t         !< Task.

   cancelled = 0_c_int
   t => find(id)
   if (.not. associated(t)) return
   if (SDL_GetAtomicInt(t%cancel) /= 0_c_int) cancelled = 1_c_int
   endfunction os_task_cancelled

   recursive function os_task_finish(id) result(status)
   !< Main thread, after the end: wait for the thread; its failure's status (its message as the last error).
   integer(c_int), value         :: id     !< Handle.
   integer(c_int)                :: status !< Status.
   type(task_rec), pointer       :: t      !< Task.
   integer(c_int)                :: s      !< The failure's status.
   character(len=:), allocatable :: error  !< Its message.

   t => find(id)
   if (.not. associated(t)) then
      status = os_fail(FIG_ERR_STATE, 'task: not started')
      return
   endif
   if (SDL_GetAtomicInt(t%done) == 0_c_int) then
      status = os_fail(FIG_ERR_STATE, 'task: it still runs')
      return
   endif
   if (c_associated(t%thread)) then
      call SDL_WaitThread(t%thread, c_null_ptr)
      t%thread = c_null_ptr
   endif
   call SDL_LockMutex(t%m)
   s = t%status
   error = t%error
   call SDL_UnlockMutex(t%m)
   status = FIG_OK
   if (s /= FIG_OK) status = os_fail(s, error)
   endfunction os_task_finish

   recursive subroutine os_task_release(id)
   !< Forget a task: a running one is asked to stop, and waited for (until its next safe point).
   integer(c_int), value   :: id  !< Handle.
   type(task_rec), pointer :: t   !< Task.
   integer(c_int)          :: old !< The atomic's previous value.

   t => find(id)
   if (.not. associated(t)) return
   old = SDL_SetAtomicInt(t%cancel, 1_c_int) ! still registered: the task sees the request through its handle
   if (c_associated(t%thread)) call SDL_WaitThread(t%thread, c_null_ptr)
   t%thread = c_null_ptr
   call registry_remove(id)
   call SDL_DestroyMutex(t%m)
   deallocate(t)
   endsubroutine os_task_release

   recursive function os_task_refuse(name, name_len) result(refused)
   !< At a drawing entry point (figure_base): 1 on a worker (the refusal recorded in its task), 0 on the main thread.
   character(kind=c_char), intent(in) :: name(*)  !< The entry point.
   integer(c_int),         value      :: name_len !< Its length [bytes].
   integer(c_int)                     :: refused  !< 1: refused.

   refused = task_refuse(name, name_len)
   endfunction os_task_refuse

   ! ---- the native hooks (fig_set_task_hooks) ------------------------------------------------------------------------
   recursive function tasks_busy() result(n) bind(C, name='figure_os_task_tasks_busy')
   !< Tasks whose procedure has not returned: the capture's "wait" holds its frames until there are none.
   integer(c_int) :: n !< Tasks.
   integer(c_int) :: k !< Entry.

   n = 0_c_int
   if (SDL_GetAtomicInt(reg_state) /= 2_c_int) return
   call SDL_LockMutex(reg_m)
   do k = 1_c_int, nreg
      if (SDL_GetAtomicInt(reg(k)%t%done) == 0_c_int) n = n + 1_c_int
   enddo
   call SDL_UnlockMutex(reg_m)
   endfunction tasks_busy

   recursive function task_on_worker() result(on) bind(C, name='figure_os_task_task_on_worker')
   !< 1 on a task's thread.
   integer(c_int) :: on !< 1 on a worker.

   on = 0_c_int
   if (c_associated(SDL_GetTLS(tls_current))) on = 1_c_int
   endfunction task_on_worker

   recursive function task_refuse(name, name_len) result(refused) bind(C, name='figure_os_task_task_refuse')
   !< 1 on a worker: its status becomes FIG_ERR_STATE (the first refusal is kept, over a failure reported before it),
   !< with a message naming the entry point, and it is asked to stop; 0 elsewhere.
   character(kind=c_char), intent(in) :: name(*)  !< The entry point.
   integer(c_int),         value      :: name_len !< Its length [bytes].
   integer(c_int)                     :: refused  !< 1: refused.
   type(c_ptr)                        :: p        !< The thread's task.
   type(task_rec), pointer            :: t        !< Task.
   integer(c_int)                     :: old      !< The atomic's previous value.

   refused = 0_c_int
   p = SDL_GetTLS(tls_current)
   if (.not. c_associated(p)) return
   call c_f_pointer(p, t)
   call SDL_LockMutex(t%m)
   if (t%status /= FIG_ERR_STATE) then
      t%status = FIG_ERR_STATE
      t%error = text_of(name, name_len)// &
                ': a drawing procedure called from a task (only the main thread draws); the task is asked to stop'
   endif
   call SDL_UnlockMutex(t%m)
   old = SDL_SetAtomicInt(t%cancel, 1_c_int)
   refused = 1_c_int
   endfunction task_refuse

   ! ---- helpers ------------------------------------------------------------------------------------------------------
endmodule figure_os_task
