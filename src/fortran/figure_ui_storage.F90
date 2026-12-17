!< figure_ui_storage, a window's state storage: a sorted key-value store of integers and floats by ID.
module figure_ui_storage
!< figure_ui_storage, a window's state storage: a sorted key-value store of integers and floats by ID.
!<
!< szaghi/figure#15 P19, Implementation B of the core. Dear ImGui 1.93 keeps the state of a window's widgets that
!< outlives a frame (a tree node's or a collapsing header's open state) in the window's `ImGuiStorage`
!< (`window->StateStorage`, reached as `window->DC.StateStorage`): a vector of (`ImGuiID` key, value) pairs sorted by
!< the key as an unsigned integer, looked up by binary search (`ImLowerBound`), a new key inserted in place. A
!< `ui_storage` is that vector as two integer arrays (the keys' and the values' bit patterns: an `int` or a `float`,
!< as `ImGuiStoragePair`'s union), sorted the same way, grown by doubling and never shrunk, so no allocation happens
!< once a window's widgets have all been seen:
!<
!< - `storage_get_int`, `storage_set_int`: `GetInt(key, default_val)`, `SetInt(key, val)`;
!< - `storage_get_bool`, `storage_set_bool`: `GetBool`, `SetBool` (an `int` 0 or 1);
!< - `storage_get_float`, `storage_set_float`: `GetFloat`, `SetFloat` (the `float`'s bits in the value);
!< - `storage_clear` (`Clear`), `storage_move` (the arrays moved to another storage: a window array grown).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32

implicit none
private
public :: ui_storage
public :: storage_get_int, storage_set_int, storage_get_bool, storage_set_bool, storage_get_float, storage_set_float
public :: storage_clear, storage_move

integer(int32), parameter :: STORAGE_FIRST = 16_int32            !< Pairs of the first allocation.
integer(int32), parameter :: SIGN_BIT = -huge(1_int32) - 1_int32 !< The sign bit: a key xor it orders as unsigned.

type :: ui_storage
   !< `ImGuiStorage`: `key(1:n)` sorted as unsigned integers, `val(1:n)` their values' bits.
   integer(int32), allocatable :: key(:)      !< Keys (`ImGuiID` bit patterns).
   integer(int32), allocatable :: val(:)      !< Values (an `int`, or a `float`'s bits).
   integer(int32)              :: n = 0_int32 !< Pairs in use.
endtype ui_storage

contains
   pure function lower_bound(st, key) result(i)
   !< `ImLowerBound`: the first position whose key is not below `key` (unsigned order); `n + 1` if none.
   type(ui_storage), intent(in) :: st    !< Storage.
   integer(int32),   intent(in) :: key   !< Key.
   integer(int32)               :: i     !< Position, 1-based.
   integer(int32)               :: count !< Pairs left in the range.
   integer(int32)               :: half  !< Half of them.
   integer(int32)               :: k     !< Key searched, biased (unsigned order as signed).

   k = ieor(key, SIGN_BIT)
   i = 1_int32
   count = st%n
   do while (count > 0_int32)
      half = ishft(count, -1)
      if (ieor(st%key(i + half), SIGN_BIT) < k) then
         i = i + half + 1_int32
         count = count - (half + 1_int32)
      else
         count = half
      endif
   enddo
   endfunction lower_bound

   pure function storage_get_int(st, key, default_val) result(v)
   !< `GetInt(key, default_val)`: the value stored for `key`, or `default_val`.
   type(ui_storage), intent(in) :: st          !< Storage.
   integer(int32),   intent(in) :: key         !< Key.
   integer(int32),   intent(in) :: default_val !< Value when the key is absent.
   integer(int32)               :: v           !< Value.
   integer(int32)               :: i           !< Position.

   v = default_val
   if (st%n == 0_int32) return
   i = lower_bound(st, key)
   if (i > st%n) return
   if (st%key(i) /= key) return
   v = st%val(i)
   endfunction storage_get_int

   subroutine storage_set_int(st, key, v)
   !< `SetInt(key, val)`: the value stored for `key`, the pair inserted in its sorted place if absent.
   type(ui_storage), intent(inout) :: st       !< Storage.
   integer(int32),   intent(in)    :: key      !< Key.
   integer(int32),   intent(in)    :: v        !< Value.
   integer(int32), allocatable     :: grown(:) !< An array grown (only when full).
   integer(int32)                  :: i        !< Position.
   integer(int32)                  :: j        !< Counter.

   if (.not. allocated(st%key)) allocate(st%key(STORAGE_FIRST), st%val(STORAGE_FIRST))
   i = lower_bound(st, key)
   if (i <= st%n) then
      if (st%key(i) == key) then
         st%val(i) = v
         return
      endif
   endif
   if (st%n >= size(st%key, kind=int32)) then
      allocate(grown(2_int32 * size(st%key, kind=int32)))
      grown(1:st%n) = st%key(1:st%n)
      call move_alloc(grown, st%key)
      allocate(grown(2_int32 * size(st%val, kind=int32)))
      grown(1:st%n) = st%val(1:st%n)
      call move_alloc(grown, st%val)
   endif
   do j = st%n, i, -1_int32 ! shifted one by one (no overlapping section copy)
      st%key(j + 1_int32) = st%key(j)
      st%val(j + 1_int32) = st%val(j)
   enddo
   st%key(i) = key
   st%val(i) = v
   st%n = st%n + 1_int32
   endsubroutine storage_set_int

   pure function storage_get_bool(st, key, default_val) result(v)
   !< `GetBool(key, default_val)`: `GetInt(key, default_val ? 1 : 0) != 0`.
   type(ui_storage), intent(in) :: st          !< Storage.
   integer(int32),   intent(in) :: key         !< Key.
   logical,          intent(in) :: default_val !< Value when the key is absent.
   logical                      :: v           !< Value.

   v = storage_get_int(st, key, merge(1_int32, 0_int32, default_val)) /= 0_int32
   endfunction storage_get_bool

   subroutine storage_set_bool(st, key, v)
   !< `SetBool(key, val)`: `SetInt(key, val ? 1 : 0)`.
   type(ui_storage), intent(inout) :: st  !< Storage.
   integer(int32),   intent(in)    :: key !< Key.
   logical,          intent(in)    :: v   !< Value.

   call storage_set_int(st, key, merge(1_int32, 0_int32, v))
   endsubroutine storage_set_bool

   pure function storage_get_float(st, key, default_val) result(v)
   !< `GetFloat(key, default_val)`.
   type(ui_storage), intent(in) :: st          !< Storage.
   integer(int32),   intent(in) :: key         !< Key.
   real(c_float),    intent(in) :: default_val !< Value when the key is absent.
   real(c_float)                :: v           !< Value.
   integer(int32)               :: i           !< Position.

   v = default_val
   if (st%n == 0_int32) return
   i = lower_bound(st, key)
   if (i > st%n) return
   if (st%key(i) /= key) return
   v = transfer(st%val(i), v)
   endfunction storage_get_float

   subroutine storage_set_float(st, key, v)
   !< `SetFloat(key, val)`: the float's bits stored.
   type(ui_storage), intent(inout) :: st  !< Storage.
   integer(int32),   intent(in)    :: key !< Key.
   real(c_float),    intent(in)    :: v   !< Value.

   call storage_set_int(st, key, transfer(v, 0_int32))
   endsubroutine storage_set_float

   pure subroutine storage_clear(st)
   !< `Clear()`: no pair left (the arrays kept).
   type(ui_storage), intent(inout) :: st !< Storage.

   st%n = 0_int32
   endsubroutine storage_clear

   subroutine storage_move(from, to)
   !< The pairs moved from one storage to another (the arrays moved, not copied).
   type(ui_storage), intent(inout) :: from !< Storage moved from.
   type(ui_storage), intent(inout) :: to   !< Storage moved to.

   if (allocated(from%key)) call move_alloc(from%key, to%key)
   if (allocated(from%val)) call move_alloc(from%val, to%val)
   to%n = from%n
   from%n = 0_int32
   endsubroutine storage_move
endmodule figure_ui_storage
