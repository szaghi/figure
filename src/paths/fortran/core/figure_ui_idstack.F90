!< figure_ui_idstack, a window's ID stack: push and pop labels, integers and pointers, the ID of a label in the scope.
module figure_ui_idstack
!< figure_ui_idstack, a window's ID stack: push and pop labels, integers and pointers, the ID of a label in the scope.
!<
!< szaghi/figure#15 P17, Implementation B of the core. Dear ImGui 1.93 keeps one ID stack per window
!< (`ImGuiWindow::IDStack`): `Begin` leaves it holding the window's ID alone (`ImHashStr(name, 0, 0)`), each `PushID`
!< pushes the ID of its argument hashed with the top as the seed, `PopID` pops it, and `ImGuiWindow::GetID` hashes a
!< label, an integer or a pointer with the top as the seed (imgui.cpp, section ID STACK). An `id_stack` is that stack,
!< with figure_ui_hash's functions, so its IDs equal Dear ImGui's bit for bit:
!<
!< - `ids_reset(st, base)`: the stack holding `base` alone (a window's ID, `ui_hash_str(name, 0)`, at its `Begin`);
!< - `ids_push_str`, `ids_push_str_len`, `ids_push_int`, `ids_push_ptr`: `PushID(const char*)`,
!<   `PushID(begin, end)`, `PushID(int)`, `PushID(const void*)` (the pointer's value as an `int64`);
!<   `ids_push_override`: `PushOverrideID` (an ID pushed as it is); `ids_pop`: `PopID` (never below the base, as Dear
!<   ImGui's error recovery refuses it);
!< - `ids_get_str`, `ids_get_str_len`, `ids_get_int`, `ids_get_ptr`: `GetID` of a label (zero-terminated: up to its
!<   first NUL), of a label given by its length, of an integer, of a pointer's value; `ids_top`: the seed, the top;
!<   `ids_depth`: the entries (1: the base alone).
!<
!< The stack is an integer array grown by doubling and never shrunk: no allocation per push once it has grown to the
!< deepest nesting; labels are hashed in place as character slices.
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_ui_hash, only : ui_hash_int, ui_hash_ptr, ui_hash_str, ui_hash_str_len

implicit none
private
public :: id_stack
public :: ids_reset, ids_push_str, ids_push_str_len, ids_push_int, ids_push_ptr, ids_push_override, ids_pop, ids_top
public :: ids_depth, ids_get_str, ids_get_str_len, ids_get_int, ids_get_ptr

integer(int32), parameter :: IDS_FIRST = 16_int32 !< Entries of the first allocation.

type :: id_stack
   !< An ID stack: `ids(1:n)`, the base first, the top last.
   integer(int32), allocatable :: ids(:)      !< IDs (bit patterns of `ImGuiID`).
   integer(int32)              :: n = 0_int32 !< Entries in use.
endtype id_stack

contains
   subroutine ids_reset(st, base)
   !< The stack holding `base` alone (Dear ImGui's `IDStack.resize(1)` at a window's `Begin`).
   type(id_stack), intent(inout) :: st   !< Stack.
   integer(int32), intent(in)    :: base !< Base ID (a window's: `ui_hash_str(name, 0)`).

   if (.not. allocated(st%ids)) allocate(st%ids(IDS_FIRST))
   st%ids(1) = base
   st%n = 1_int32
   endsubroutine ids_reset

   subroutine ids_push_override(st, id)
   !< `PushOverrideID(id)`: push an ID as it is.
   type(id_stack), intent(inout) :: st !< Stack.
   integer(int32), intent(in)    :: id !< ID.
   integer(int32), allocatable   :: grown(:) !< The array grown (only when full).

   if (.not. allocated(st%ids)) allocate(st%ids(IDS_FIRST))
   if (st%n >= size(st%ids, kind=int32)) then
      allocate(grown(2_int32 * size(st%ids, kind=int32)))
      grown(1:st%n) = st%ids(1:st%n)
      call move_alloc(grown, st%ids)
   endif
   st%n = st%n + 1_int32
   st%ids(st%n) = id
   endsubroutine ids_push_override

   subroutine ids_push_str(st, label)
   !< `PushID(const char*)`: push the ID of a zero-terminated label in the current scope.
   type(id_stack),   intent(inout) :: st    !< Stack.
   character(len=*), intent(in)    :: label !< Label.

   call ids_push_override(st, ui_hash_str(label, ids_top(st)))
   endsubroutine ids_push_str

   subroutine ids_push_str_len(st, label)
   !< `PushID(begin, end)`: push the ID of a label given by its length in the current scope.
   type(id_stack),   intent(inout) :: st    !< Stack.
   character(len=*), intent(in)    :: label !< Label.

   call ids_push_override(st, ui_hash_str_len(label, ids_top(st)))
   endsubroutine ids_push_str_len

   subroutine ids_push_int(st, n)
   !< `PushID(int)`: push the ID of an integer in the current scope.
   type(id_stack), intent(inout) :: st !< Stack.
   integer(int32), intent(in)    :: n  !< Integer.

   call ids_push_override(st, ui_hash_int(n, ids_top(st)))
   endsubroutine ids_push_int

   subroutine ids_push_ptr(st, p)
   !< `PushID(const void*)`: push the ID of a pointer's value in the current scope.
   type(id_stack), intent(inout) :: st !< Stack.
   integer(int64), intent(in)    :: p  !< Pointer's value.

   call ids_push_override(st, ui_hash_ptr(p, ids_top(st)))
   endsubroutine ids_push_ptr

   subroutine ids_pop(st)
   !< `PopID()`: pop the top; the base stays (Dear ImGui refuses a pop past it).
   type(id_stack), intent(inout) :: st !< Stack.

   if (st%n > 1_int32) st%n = st%n - 1_int32
   endsubroutine ids_pop

   pure function ids_top(st) result(id)
   !< The top of the stack, the seed of the scope's IDs (0 for a stack never reset).
   type(id_stack), intent(in) :: st !< Stack.
   integer(int32)             :: id !< Top ID.

   id = 0_int32
   if (st%n > 0_int32) id = st%ids(st%n)
   endfunction ids_top

   pure function ids_depth(st) result(n)
   !< The entries of the stack (1: the base alone).
   type(id_stack), intent(in) :: st !< Stack.
   integer(int32)             :: n  !< Entries.

   n = st%n
   endfunction ids_depth

   pure function ids_get_str(st, label) result(id)
   !< `GetID(const char*)`: the ID of a zero-terminated label in the current scope (`###` as Dear ImGui reads it).
   type(id_stack),   intent(in) :: st    !< Stack.
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: id    !< ID.

   id = ui_hash_str(label, ids_top(st))
   endfunction ids_get_str

   pure function ids_get_str_len(st, label) result(id)
   !< `GetID(begin, end)`: the ID of a label given by its length in the current scope.
   type(id_stack),   intent(in) :: st    !< Stack.
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: id    !< ID.

   id = ui_hash_str_len(label, ids_top(st))
   endfunction ids_get_str_len

   pure function ids_get_int(st, n) result(id)
   !< `GetID(int)`: the ID of an integer in the current scope.
   type(id_stack), intent(in) :: st !< Stack.
   integer(int32), intent(in) :: n  !< Integer.
   integer(int32)             :: id !< ID.

   id = ui_hash_int(n, ids_top(st))
   endfunction ids_get_int

   pure function ids_get_ptr(st, p) result(id)
   !< `GetID(const void*)`: the ID of a pointer's value in the current scope.
   type(id_stack), intent(in) :: st !< Stack.
   integer(int64), intent(in) :: p  !< Pointer's value.
   integer(int32)             :: id !< ID.

   id = ui_hash_ptr(p, ids_top(st))
   endfunction ids_get_ptr
endmodule figure_ui_idstack
