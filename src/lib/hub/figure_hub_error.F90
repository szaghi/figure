!< figure_hub_error, the last error on the Fortran path: one message per thread, in SDL's thread-local storage.
module figure_hub_error
!< figure_hub_error, the last error on the Fortran path: one message per thread, in SDL's thread-local storage.
!<
!< szaghi/figure#15 G3: the store of `fig_last_error` and `fig_set_last_error` (native/figure_native.cpp's
!< `thread_local` text), a leaf below figure_os_sdl so that every module of the path, figure_os_sdl's `os_fail`
!< included, sets the last error in Fortran (`hub_last_error_set`) instead of through the C++ entry. figure_hub_leaves
!< re-exports it as `hub_error_set` and `hub_error_get`.
!<
!< The hub's C++ (up to v0.9: the glue of implementation A, figure_items, figure_dnd, figure_select, figure_markdown)
!< read and set the same store through the hooks of `fig_set_hub_hooks` (figure_core_refloop's no-op stub since P27). They are registered at this store's first
!< use from any thread, with the hub's other leaves NULL (the C++'s own until figure_hub_leaves registers them), and by
!< figure_hub_leaves' `hub_attach` with all of them (`hub_last_error_attach`); a registration takes over, on the calling
!< thread, the message the C++ held until then. The two registrations are serialised by a spin lock, so that one with
!< the error hooks only never lands after one with all of them. SDL_Quit (a window's end) frees the calling thread's
!< storage: the main thread's message (the thread of `app%init*`, `hub_last_error_main`) is kept for it.
!<
!< SDL's atomics and thread-local storage are bound here (as figure_hub_state does), not taken from figure_os_sdl,
!< which uses this module. Every procedure is `recursive` (threads set and read the last error; ifx keeps a
!< non-recursive procedure's locals in static memory).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_funloc, c_funptr, c_int, &
                                        c_int64_t, c_loc, c_null_char, c_null_funptr, c_ptr
use figure_core_refloop, only : ref_last_error, ref_set_hub_hooks

implicit none
private
public :: hub_last_error_set, hub_last_error_get, hub_last_error_attach, hub_last_error_attached, hub_last_error_main

integer(c_int), parameter :: HOOKS_NONE  = 0_c_int !< No hook registered by the path.
integer(c_int), parameter :: HOOKS_ERROR = 1_c_int !< The error hooks only (this store's first use).
integer(c_int), parameter :: HOOKS_ALL   = 2_c_int !< Every leaf's hook (figure_hub_leaves' `hub_attach`).

type, bind(C) :: atomic_int
   !< SDL_AtomicInt (also SDL_TLSID): read and written only through SDL's atomic functions.
   integer(c_int) :: value = 0_c_int !< The value.
endtype atomic_int

type :: error_slot
   !< A thread's last error: its bytes, NUL-terminated (fig_last_error's pointer is into them).
   character(kind=c_char), allocatable :: text(:)  !< Message and NUL (room for more).
   integer(c_int)                      :: n = 0_c_int !< Its length [bytes].
endtype error_slot

type(atomic_int), target, save     :: tls_error                    !< SDL_TLSID of the threads' error_slot.
type(atomic_int), save             :: hooks                        !< HOOKS_*: what the path registered.
type(atomic_int), save             :: registering                  !< 1 while a registration runs (the lock).
integer(c_int64_t), volatile, save :: main_thread = 0_c_int64_t    !< The thread of app%init* (0 none yet).
type(error_slot), pointer, save    :: main_parked => null()        !< Its slot, freed by SDL_Quit's cleanup: kept.
character(kind=c_char), target, save :: no_error(1) = [c_null_char] !< fig_last_error's '' with no slot.

interface

   ! ---- SDL: atomics, threads, thread-local storage --------------------------------------------------------------------
   function SDL_GetAtomicInt(a) result(v) bind(C, name='SDL_GetAtomicInt')
   !< An atomic's value.
   import :: atomic_int, c_int
   implicit none
   type(atomic_int), intent(inout) :: a !< The atomic.
   integer(c_int)                  :: v !< Its value.
   endfunction SDL_GetAtomicInt

   function SDL_SetAtomicInt(a, v) result(old) bind(C, name='SDL_SetAtomicInt')
   !< An atomic set; its previous value.
   import :: atomic_int, c_int
   implicit none
   type(atomic_int), intent(inout) :: a   !< The atomic.
   integer(c_int),   value         :: v   !< New value.
   integer(c_int)                  :: old !< Previous value.
   endfunction SDL_SetAtomicInt

   function SDL_CompareAndSwapAtomicInt(a, oldval, newval) result(ok) bind(C, name='SDL_CompareAndSwapAtomicInt')
   !< An atomic set to `newval` if it holds `oldval`.
   import :: atomic_int, c_bool, c_int
   implicit none
   type(atomic_int), intent(inout) :: a      !< The atomic.
   integer(c_int),   value         :: oldval !< Expected value.
   integer(c_int),   value         :: newval !< New value.
   logical(c_bool)                 :: ok     !< Swapped.
   endfunction SDL_CompareAndSwapAtomicInt

   function SDL_GetCurrentThreadID() result(id) bind(C, name='SDL_GetCurrentThreadID')
   !< The calling thread's id (SDL_ThreadID, Uint64).
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: id !< Thread id.
   endfunction SDL_GetCurrentThreadID

   function SDL_GetTLS(id) result(value) bind(C, name='SDL_GetTLS')
   !< The calling thread's value of a thread-local slot (NULL if none).
   import :: atomic_int, c_ptr
   implicit none
   type(atomic_int), intent(inout) :: id    !< SDL_TLSID.
   type(c_ptr)                     :: value !< Value.
   endfunction SDL_GetTLS

   function SDL_SetTLS(id, value, destructor) result(ok) bind(C, name='SDL_SetTLS')
   !< Set the calling thread's value of a thread-local slot.
   import :: atomic_int, c_bool, c_funptr, c_ptr
   implicit none
   type(atomic_int), intent(inout) :: id         !< SDL_TLSID.
   type(c_ptr),      value         :: value      !< Value.
   type(c_funptr),   value         :: destructor !< Called at the thread's end (NULL: none).
   logical(c_bool)                 :: ok         !< Success.
   endfunction SDL_SetTLS
endinterface

contains
   ! ---- the store ---------------------------------------------------------------------------------------------------
   recursive subroutine hub_last_error_set(msg)
   !< The calling thread's last error (`fig_set_last_error`).
   character(len=*), intent(in) :: msg !< Message.

   if (SDL_GetAtomicInt(hooks) == HOOKS_NONE) call attach_error_hooks()
   call error_store(msg)
   endsubroutine hub_last_error_set

   recursive subroutine hub_last_error_get(msg)
   !< The calling thread's last error (`fig_last_error`). A subroutine, not a function: gfortran keeps the length of a
   !< deferred-length function result in static storage, which threads calling at once would share.
   character(len=:), allocatable, intent(out) :: msg  !< Message.
   type(error_slot), pointer                  :: slot !< The thread's.
   integer                                    :: i    !< Byte.

   if (SDL_GetAtomicInt(hooks) == HOOKS_NONE) call attach_error_hooks()
   slot => error_slot_of(.false.)
   if (.not. associated(slot)) then
      allocate(character(len=0) :: msg)
      return
   endif
   allocate(character(len=slot%n) :: msg)
   do i = 1, slot%n
      msg(i:i) = slot%text(i)
   enddo
   endsubroutine hub_last_error_get

   ! ---- the hooks ---------------------------------------------------------------------------------------------------
   recursive function hub_last_error_attach(time, frame_hit, key_by_name, force) result(done)
   !< Every leaf's hook registered (`fig_set_hub_hooks`): this store's and the given ones; once, or again with `force`
   !< (after the hooks were set to NULL, as figure_test_hub_leaves_paths does to run the C++). The calling thread's C++
   !< message is taken over when the error hooks were not registered yet, or with `force`.
   type(c_funptr),    intent(in)           :: time        !< figure_hub_leaves' `fig_time`.
   type(c_funptr),    intent(in)           :: frame_hit   !< Its `frame_hit`.
   type(c_funptr),    intent(in)           :: key_by_name !< Its `key_by_name`.
   logical,           intent(in), optional :: force       !< Register even if done before.
   logical                                 :: done        !< Registered now.
   logical                                 :: again       !< Register even if done before.
   integer(c_int)                          :: had         !< HOOKS_* before.
   integer(c_int)                          :: old         !< The lock's previous value.

   again = .false.
   if (present(force)) again = force
   done = .false.
   call lock()
   had = SDL_GetAtomicInt(hooks)
   if (had /= HOOKS_ALL .or. again) then
      if (had == HOOKS_NONE .or. again) call take_over()
      call ref_set_hub_hooks(c_funloc(set_error_hook), c_funloc(get_error_hook), time, frame_hit, key_by_name)
      old = SDL_SetAtomicInt(hooks, HOOKS_ALL)
      done = .true.
   endif
   old = SDL_SetAtomicInt(registering, 0_c_int)
   endfunction hub_last_error_attach

   recursive function hub_last_error_attached() result(yes)
   !< Every leaf's hook registered (`hub_last_error_attach` was called).
   logical :: yes !< Registered.

   yes = SDL_GetAtomicInt(hooks) == HOOKS_ALL
   endfunction hub_last_error_attached

   recursive subroutine hub_last_error_main()
   !< The calling thread is the main thread (`app%init*`): its message outlives SDL_Quit's cleanup.

   main_thread = SDL_GetCurrentThreadID()
   endsubroutine hub_last_error_main

   recursive subroutine attach_error_hooks()
   !< This store's hooks registered at its first use, the hub's other leaves its own C++ (NULL) until
   !< `hub_last_error_attach`; the calling thread's C++ message taken over first.
   integer(c_int) :: old !< The lock's previous value.

   call lock()
   if (SDL_GetAtomicInt(hooks) == HOOKS_NONE) then
      call take_over()
      call ref_set_hub_hooks(c_funloc(set_error_hook), c_funloc(get_error_hook), c_null_funptr, c_null_funptr, &
                             c_null_funptr)
      old = SDL_SetAtomicInt(hooks, HOOKS_ERROR)
   endif
   old = SDL_SetAtomicInt(registering, 0_c_int)
   endsubroutine attach_error_hooks

   recursive subroutine lock()
   !< The registrations' spin lock taken (released by setting `registering` to 0).

   do while (.not. SDL_CompareAndSwapAtomicInt(registering, 0_c_int, 1_c_int))
   enddo
   endsubroutine lock

   recursive subroutine take_over()
   !< The calling thread's C++ message (fig_last_error before the hooks) into this store.
   character(len=:), allocatable :: msg !< The C++'s message.
   character(kind=c_char), pointer :: a(:) !< Its bytes.
   type(c_ptr)                   :: p   !< Their address.
   integer(c_int)                :: n   !< Its length.
   integer                       :: i   !< Byte.

   p = ref_last_error(n)
   if (.not. c_associated(p) .or. n <= 0_c_int) return
   call c_f_pointer(p, a, [n])
   allocate(character(len=n) :: msg)
   do i = 1, n
      msg(i:i) = a(i)
   enddo
   call error_store(msg)
   endsubroutine take_over

   recursive subroutine set_error_hook(msg, msg_len) bind(C)
   !< The hub's fig_set_last_error.
   character(kind=c_char), intent(in) :: msg(*)  !< Message.
   integer(c_int),         value      :: msg_len !< Its length.
   character(len=:), allocatable      :: text    !< It.
   integer                            :: i       !< Byte.

   allocate(character(len=max(msg_len, 0_c_int)) :: text)
   do i = 1, len(text)
      text(i:i) = msg(i)
   enddo
   call error_store(text)
   endsubroutine set_error_hook

   recursive function get_error_hook(n) result(p) bind(C)
   !< The hub's fig_last_error: the calling thread's message (valid until its next one).
   integer(c_int), intent(out) :: n    !< Its length.
   type(c_ptr)                 :: p    !< Its bytes, NUL-terminated.
   type(error_slot), pointer   :: slot !< The thread's.

   slot => error_slot_of(.false.)
   if (associated(slot)) then
      n = slot%n
      p = text_address(slot%text) ! not c_loc(slot%text(1)): nvfortran 26.9 refuses it through the pointer (S-0468)
   else
      n = 0_c_int
      p = c_loc(no_error(1))
   endif
   endfunction get_error_hook

   recursive function text_address(text) result(p)
   !< The address of a slot's bytes (the actual argument is a target: a component of a pointer's target).
   character(kind=c_char), target, intent(in) :: text(:) !< The bytes.
   type(c_ptr)                                :: p       !< Their address.

   p = c_loc(text(1))
   endfunction text_address

   ! ---- the slots ---------------------------------------------------------------------------------------------------
   recursive subroutine error_store(msg)
   !< `msg` into the calling thread's slot.
   character(len=*), intent(in)        :: msg  !< Message.
   type(error_slot), pointer           :: slot !< The thread's.
   character(kind=c_char), allocatable :: room(:) !< A larger buffer.
   integer                             :: i    !< Byte.

   slot => error_slot_of(.true.)
   if (.not. associated(slot)) return
   if (size(slot%text) < len(msg) + 1) then
      allocate(room(max(len(msg) + 1, 2 * size(slot%text))))
      call move_alloc(room, slot%text)
   endif
   do i = 1, len(msg)
      slot%text(i) = msg(i:i)
   enddo
   slot%text(len(msg) + 1) = c_null_char
   slot%n = len(msg, c_int)
   endsubroutine error_store

   recursive function error_slot_of(create) result(slot)
   !< The calling thread's slot (null when it has none and `create` is false).
   logical, intent(in)       :: create !< Make it if missing.
   type(error_slot), pointer :: slot   !< Slot.
   type(c_ptr)               :: p      !< SDL's value.
   logical                   :: ok     !< Stored.

   slot => null()
   p = SDL_GetTLS(tls_error)
   if (c_associated(p)) then
      call c_f_pointer(p, slot)
      return
   endif
   if (associated(main_parked)) then ! after SDL_Quit's cleanup: the main thread's slot back
      if (SDL_GetCurrentThreadID() == main_thread) then
         slot => main_parked
         main_parked => null()
         ok = SDL_SetTLS(tls_error, c_loc(slot), c_funloc(error_slot_end))
         return
      endif
   endif
   if (.not. create) return
   allocate(slot)
   allocate(slot%text(64))
   slot%text(1) = c_null_char
   slot%n = 0_c_int
   ok = SDL_SetTLS(tls_error, c_loc(slot), c_funloc(error_slot_end))
   if (.not. ok) then
      deallocate(slot)
      slot => null()
   endif
   endfunction error_slot_of

   recursive subroutine error_slot_end(p) bind(C)
   !< SDL's cleanup of a thread's slot: at a thread's end, freed; at SDL_Quit on the main thread, kept for it.
   type(c_ptr), value        :: p    !< The slot.
   type(error_slot), pointer :: slot !< It.

   if (.not. c_associated(p)) return
   call c_f_pointer(p, slot)
   if (main_thread /= 0_c_int64_t .and. SDL_GetCurrentThreadID() == main_thread) then
      if (associated(main_parked)) deallocate(main_parked)
      main_parked => slot
      return
   endif
   deallocate(slot)
   endsubroutine error_slot_end
endmodule figure_hub_error
