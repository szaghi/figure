!< figure_hub_text, the hub's text buffers on the Fortran path, in Fortran: the texts, their handles, their field.
module figure_hub_text
!< figure_hub_text, the hub's text buffers on the Fortran path, in Fortran: the texts, their handles, their field.
!<
!< szaghi/figure#15 G3, the hub map's H4. The same names, arguments, results and messages as v0.9.0's src/paths/imgui/hub/ (the
!< native layer's `fig_text_set`, `fig_text_get`, `fig_text_length`, `fig_text_release` and
!< `fig_widget_input_text_multiline` of native/figure_native.cpp), here in Fortran:
!<
!< - one record per handle (figure_core_widgets' `core_text_owned`: the bytes, NUL-terminated, whose size is the
!<   capacity the field is given; the length; the sets counted and the count the field drew last), in a slot indexed by
!<   the handle; handles count from 1 and are never reused nor reset (the hub's `text_next_id`); a handle 0, released
!<   or never given makes a new, empty record at a set or a draw;
!< - a set folds CRLF into LF and ends the text at a NUL byte (Dear ImGui's text ends there); a text of 2 GiB or more
!<   is refused (`FIG_ERR_ARGUMENT`, the hub's message), after the handle was made;
!< - the field is `core_input_text_multiline_owned` over the record (grown ×1.5 by its resize callback; a text set
!<   while it is edited reloaded, its selection and undo kept), with no Dear ImGui context nothing (no handle made);
!< - one SDL mutex guards the handles and the texts (tasks set and read texts while frames draw), held across the
!<   field's edit as the hub holds its own (a task's set waits for the field); it is made at the first use, by any
!<   thread, through SDL's atomic pointer (a compare-and-swap: two threads racing make one mutex, the loser's freed).
!<
!< Every procedure is `recursive` (ifx keeps a non-recursive procedure's locals in static memory) and the text comes
!< back through a subroutine (gfortran keeps a deferred-length function result's length in static storage). The SDL
!< calls are bound here (the module is below figure_os_sdl and the hub's state).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_int, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int64, real64
use figure_core, only : core_has_context
use figure_core_widgets, only : core_input_text_multiline_owned, core_text_owned
use figure_hub_leaves, only : hub_error_set
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_EXCEPTION, FIG_OK

implicit none
private
public :: text_set, text_get, text_length, text_release, text_input_multiline

integer(int64), parameter :: TEXT_MAX = int(huge(0_c_int), int64) !< INT_MAX: a text of this length or more refused.

type :: text_slot
   !< A handle's slot.
   logical               :: live = .false. !< The handle is in use (given, not released).
   type(core_text_owned) :: t              !< Its text.
endtype text_slot

type(text_slot), allocatable, target, save :: slots(:)            !< The slots, by handle (1:size).
integer(c_int),                       save :: next_id = 1_c_int   !< The next handle given.
type(c_ptr),                  target, save :: mutex = c_null_ptr  !< The SDL_Mutex (SDL's atomic pointer: null until made).

interface
   function SDL_CreateMutex() result(m) bind(C, name='SDL_CreateMutex')
   !< A new mutex; NULL on failure.
   import :: c_ptr
   implicit none
   type(c_ptr) :: m !< SDL_Mutex.
   endfunction SDL_CreateMutex

   subroutine SDL_DestroyMutex(m) bind(C, name='SDL_DestroyMutex')
   !< A mutex freed.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: m !< SDL_Mutex.
   endsubroutine SDL_DestroyMutex

   subroutine SDL_LockMutex(m) bind(C, name='SDL_LockMutex')
   !< A mutex locked (NULL: nothing).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: m !< SDL_Mutex.
   endsubroutine SDL_LockMutex

   subroutine SDL_UnlockMutex(m) bind(C, name='SDL_UnlockMutex')
   !< A mutex unlocked (NULL: nothing).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: m !< SDL_Mutex.
   endsubroutine SDL_UnlockMutex

   function SDL_GetAtomicPointer(a) result(v) bind(C, name='SDL_GetAtomicPointer')
   !< `*a`, read atomically.
   import :: c_ptr
   implicit none
   type(c_ptr), intent(inout) :: a !< The pointer (C `void **`).
   type(c_ptr)                :: v !< Its value.
   endfunction SDL_GetAtomicPointer

   function SDL_CompareAndSwapAtomicPointer(a, oldval, newval) result(ok) bind(C, name='SDL_CompareAndSwapAtomicPointer')
   !< `*a` set to `newval` if it is `oldval`, atomically; true if set.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), intent(inout) :: a      !< The pointer (C `void **`).
   type(c_ptr), value         :: oldval !< The value expected.
   type(c_ptr), value         :: newval !< The value set.
   logical(c_bool)            :: ok     !< Set.
   endfunction SDL_CompareAndSwapAtomicPointer
endinterface

contains
   recursive function text_set(id, text) result(status)
   !< The text of buffer `id` replaced by `text` (CRLF as LF, up to a NUL); `id` 0 or unknown: a new buffer, its handle
   !< returned. Status `FIG_ERR_ARGUMENT` for a text of 2 GiB or more (the buffer then exists, empty or as it was).
   integer(c_int),   intent(inout) :: id     !< Handle (0: a new buffer).
   character(len=*), intent(in)    :: text   !< Text.
   integer(c_int)                  :: status !< FIG_OK or FIG_ERR_*.
   type(c_ptr)                     :: m      !< The mutex.
   integer(int64)                  :: n      !< The text's length [bytes].
   integer(int64)                  :: i, k   !< Bytes read, written.
   integer                         :: ios    !< Allocation status.

   m = text_mutex()
   call SDL_LockMutex(m)
   call slot_of(id)
   n = len(text, kind=int64)
   if (n >= TEXT_MAX) then
      call SDL_UnlockMutex(m)
      call hub_error_set('text_buffer%set: the text is 2 GiB or more')
      status = FIG_ERR_ARGUMENT
      return
   endif
   if (allocated(slots(id)%t%bytes)) deallocate(slots(id)%t%bytes)
   allocate(slots(id)%t%bytes(n + 1_int64), stat=ios)
   if (ios /= 0) then ! the hub's FIG_CATCH of std::vector's bad_alloc
      allocate(slots(id)%t%bytes(1))
      slots(id)%t%bytes(1) = c_null_char
      slots(id)%t%len = 0_int64
      call SDL_UnlockMutex(m)
      call hub_error_set('C++ exception: std::bad_alloc')
      status = FIG_ERR_EXCEPTION
      return
   endif
   slots(id)%t%bytes = c_null_char
   k = 0_int64
   do i = 1_int64, n
      if (text(i:i) == achar(13) .and. i < n) then ! CRLF: the LF alone
         if (text(i + 1_int64:i + 1_int64) == achar(10)) cycle
      endif
      if (text(i:i) == c_null_char) exit ! Dear ImGui's text ends at a NUL
      k = k + 1_int64
      slots(id)%t%bytes(k) = text(i:i)
   enddo
   slots(id)%t%len = k
   slots(id)%t%gen = slots(id)%t%gen + 1_int64
   call SDL_UnlockMutex(m)
   status = FIG_OK
   endfunction text_set

   recursive subroutine text_get(id, text)
   !< A copy of the text of buffer `id` ('' for an unknown handle). A subroutine, not a function: gfortran keeps the
   !< length of a deferred-length function result in static storage, which threads calling at once would share.
   integer(c_int),                intent(in)  :: id   !< Handle.
   character(len=:), allocatable, intent(out) :: text !< The text.
   type(c_ptr)                                :: m    !< The mutex.
   integer(int64)                             :: i    !< Byte.

   m = text_mutex()
   call SDL_LockMutex(m)
   if (known(id)) then
      allocate(character(len=slots(id)%t%len) :: text)
      do i = 1_int64, slots(id)%t%len
         text(i:i) = slots(id)%t%bytes(i)
      enddo
   else
      allocate(character(len=0) :: text)
   endif
   call SDL_UnlockMutex(m)
   endsubroutine text_get

   recursive function text_length(id) result(length)
   !< The length of the text of buffer `id` [bytes] (0 for an unknown handle).
   integer(c_int), intent(in) :: id     !< Handle.
   integer(int64)             :: length !< Length [bytes].
   type(c_ptr)                :: m      !< The mutex.

   m = text_mutex()
   call SDL_LockMutex(m)
   length = 0_int64
   if (known(id)) length = slots(id)%t%len
   call SDL_UnlockMutex(m)
   endfunction text_length

   recursive subroutine text_release(id)
   !< Buffer `id` forgotten (an unknown handle: nothing). Its handle is not given again.
   integer(c_int), intent(in) :: id !< Handle.
   type(c_ptr)                :: m  !< The mutex.
   type(core_text_owned), save :: fresh_text !< A text as its defaults make it (never written).

   m = text_mutex()
   call SDL_LockMutex(m)
   if (known(id)) then
      slots(id)%live = .false.
      if (allocated(slots(id)%t%bytes)) deallocate(slots(id)%t%bytes)
      slots(id)%t = fresh_text ! not the constructor: nvfortran leaks the target's allocated parts (#19 N28)
   endif
   call SDL_UnlockMutex(m)
   endsubroutine text_release

   recursive function text_input_multiline(id, label, width, height, flags) result(edited)
   !< A multi-line text field over buffer `id` (0, or unknown: a new, empty one, its handle returned), growing as the
   !< text grows; a text set since it was drawn last reloaded while it is edited, its selection and undo kept. `width`,
   !< `height` [pixels] (0 the defaults). True when the user edited it this frame; false, `id` unchanged, without a
   !< Dear ImGui context. The mutex is held while the field edits the text: a task's set waits.
   integer(c_int),   intent(inout) :: id     !< Handle.
   character(len=*), intent(in)    :: label  !< Label.
   real(real64),     intent(in)    :: width  !< Width.
   real(real64),     intent(in)    :: height !< Height.
   integer(c_int),   intent(in)    :: flags  !< ImGuiInputTextFlags.
   logical                         :: edited !< Edited this frame.
   type(c_ptr)                     :: m      !< The mutex.

   edited = .false.
   if (.not. core_has_context()) return
   m = text_mutex()
   call SDL_LockMutex(m)
   call slot_of(id)
   edited = core_input_text_multiline_owned(label, slots(id)%t, width, height, flags)
   call SDL_UnlockMutex(m)
   endfunction text_input_multiline

   ! ---- the slots (the mutex held) ----------------------------------------------------------------------------------

   recursive function known(id) result(yes)
   !< `id` is a handle in use.
   integer(c_int), intent(in) :: id  !< Handle.
   logical                    :: yes !< In use.

   yes = .false.
   if (.not. allocated(slots)) return
   if (id < 1_c_int .or. id > size(slots, kind=c_int)) return
   yes = slots(id)%live
   endfunction known

   recursive subroutine slot_of(id)
   !< `id` a handle in use: unchanged; otherwise a new handle, its slot an empty text (one NUL).
   integer(c_int), intent(inout) :: id   !< Handle.
   type(text_slot), allocatable  :: more(:) !< The slots, grown.
   integer(c_int)                :: k    !< Slot.
   type(core_text_owned), save :: fresh_text !< A text as its defaults make it (never written).

   if (known(id)) return
   id = next_id
   next_id = next_id + 1_c_int
   if (.not. allocated(slots)) allocate(slots(16))
   if (id > size(slots, kind=c_int)) then ! doubled; the texts moved, not copied
      allocate(more(max(2 * size(slots), int(id))))
      do k = 1_c_int, size(slots, kind=c_int)
         more(k)%live = slots(k)%live
         more(k)%t%len = slots(k)%t%len
         more(k)%t%gen = slots(k)%t%gen
         more(k)%t%shown = slots(k)%t%shown
         if (allocated(slots(k)%t%bytes)) call move_alloc(slots(k)%t%bytes, more(k)%t%bytes)
      enddo
      call move_alloc(more, slots)
   endif
   slots(id)%live = .true.
   slots(id)%t = fresh_text ! not the constructor: nvfortran leaks the target's allocated parts (#19 N28)
   allocate(slots(id)%t%bytes(1))
   slots(id)%t%bytes(1) = c_null_char
   endsubroutine slot_of

   ! ---- the mutex ---------------------------------------------------------------------------------------------------

   recursive function text_mutex() result(m)
   !< The mutex of the texts, made at the first use (any thread: one mutex kept, a racing thread's freed).
   type(c_ptr) :: m    !< SDL_Mutex.
   type(c_ptr) :: made !< This thread's.

   m = SDL_GetAtomicPointer(mutex)
   if (c_associated(m)) return
   made = SDL_CreateMutex()
   if (SDL_CompareAndSwapAtomicPointer(mutex, c_null_ptr, made)) then
      m = made
   else
      call SDL_DestroyMutex(made)
      m = SDL_GetAtomicPointer(mutex)
   endif
   endfunction text_mutex
endmodule figure_hub_text
