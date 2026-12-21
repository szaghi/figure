!< figure_plot_series, where a plot item's arrays are read: in place at their stride, or copied into a scratch.
module figure_plot_series
!< figure_plot_series, where a plot item's arrays are read: in place at their stride, or copied into a scratch.
!<
!< The part of the plot items that does not depend on the plot library (szaghi/figure#15 §2): one address per array and
!< the byte stride the arrays of an item share, an array of another stride (a reversed section, integer abscissae)
!< copied into a slot's scratch, the scratch and the decimation's buffers given back when no item used them for two
!< frames. Used by figure_implot (2-D items) and figure_implot3d (3-D items); `plot_copies` and `plot_stride` are what
!< figure_testing's `test_plot_copies` and `test_plot_stride` read. The array dummies are ASYNCHRONOUS (figure_implot's
!< documentation: without it nvfortran copies a strided section at the inner call).
use, intrinsic :: iso_c_binding, only : c_f_pointer, c_int, c_intptr_t, c_loc, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64

implicit none
private
public :: buffer_r32, buffer_r64, series_r32, series_r64
public :: series_lead, series_put, series_gap, series_scratch, scratch_age
public :: kept_r32, kept_r64, kept, kept_frame

integer(int64), public          :: plot_copies = 0   !< Arrays the items copied because ImPlot could not read them in
                                                     !< place (strides, integer abscissae): `test_plot_copies`.
integer(int64), public          :: plot_stride = 0   !< Byte stride given to ImPlot for the last item: `test_plot_stride`.
type :: buffer_r32
   !< A scratch array of the items (single precision): the temporary of an array ImPlot cannot read in place.
   real(real32), allocatable :: v(:) !< Values, at the item's stride.
endtype buffer_r32

type :: buffer_r64
   !< A scratch array of the items (double precision): the temporary of an array ImPlot cannot read in place.
   real(real64), allocatable :: v(:) !< Values, at the item's stride.
endtype buffer_r64

type :: series_r32
   !< Where ImPlot reads the arrays of one item (single precision): one address per array and the byte stride they
   !< share (ImPlot applies one stride to all the arrays of an item); an array copied is read from its slot's scratch.
   type(c_ptr)    :: p(4) = c_null_ptr !< Addresses: 1 x, 2 y (sets the stride), 3-4 the other ordinates.
   integer(int64) :: stride = 4_int64  !< Stride of every array [bytes].
   integer(int64) :: n = 0_int64       !< Points (those kept, once decimated: `series_decimate`).
endtype series_r32

type :: series_r64
   !< Where ImPlot reads the arrays of one item (double precision): one address per array and the byte stride they
   !< share (ImPlot applies one stride to all the arrays of an item); an array copied is read from its slot's scratch.
   type(c_ptr)    :: p(4) = c_null_ptr !< Addresses: 1 x, 2 y (sets the stride), 3-4 the other ordinates.
   integer(int64) :: stride = 8_int64  !< Stride of every array [bytes].
   integer(int64) :: n = 0_int64       !< Points (those kept, once decimated: `series_decimate`).
endtype series_r64

! The items' scratch, one array per slot and precision, kept from item to item (an item's arrays are read by ImPlot
! during the call, and items are drawn by the main thread only): `scratch_reserve_*`, `scratch_age`.
type(buffer_r32), target :: scratch_r32(4)          !< Single precision.
type(buffer_r64), target :: scratch_r64(4)          !< Double precision.
integer(int32)           :: scratch_frame = -1_int32 !< Dear ImGui frame of the last copy into the scratch; -1: none kept.
! The decimation's buffers (figure_implot's `series_decimate`): the points kept, gathered from the item's arrays (x, y,
! the second ordinates), kept from item to item and freed with the scratch (`scratch_age`).
type(buffer_r32), target    :: kept_r32(3)            !< The points kept, single precision.
type(buffer_r64), target    :: kept_r64(3)            !< The points kept, double precision.
integer(int64), allocatable :: kept(:)                !< Their indices.
integer(int32)              :: kept_frame = -1_int32  !< Dear ImGui frame of the last decimation; -1: none kept.






interface series_lead
   !< Place the array that sets an item's stride.
   module procedure lead_r32, lead_r64
endinterface series_lead

interface series_put
   !< Place another array of an item, at its stride.
   module procedure put_r32, put_r64, put_i32_r32, put_i64_r32, put_i32_r64, put_i64_r64
endinterface series_put

interface series_gap
   !< Bytes from one address to the next one: the stride of an array, from the addresses of two consecutive elements.
   module procedure gap
endinterface series_gap

interface series_scratch
   !< The scratch of a slot, at least `n` elements long, for an array an item lays out itself (a grid, a field).
   module procedure scratch_slot_r32, scratch_slot_r64
endinterface series_scratch

interface
   module subroutine lead_r32(d, k, a)
   !< Place the array that sets an item's stride (its ordinates) in slot `k`: read in place with its own stride when
   !< that is a positive multiple of the element size within a C int; otherwise (a reversed section, a stride beyond a
   !< C int) copied, contiguous, into the slot's scratch.
   type(series_r32), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real32),     intent(in), target, asynchronous :: a(:) !< Array.
   endsubroutine lead_r32

   module subroutine put_r32(d, k, a)
   !< Place an array of an item in slot `k`: read in place when its stride is the item's (set by `series_lead`, which
   !< comes first); otherwise copied at the item's stride into the slot's scratch.
   type(series_r32), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real32),     intent(in), target, asynchronous :: a(:) !< Array.
   endsubroutine put_r32

   module subroutine put_i32_r32(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real32)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r32), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int32),   intent(in), asynchronous :: a(:) !< Abscissae.
   endsubroutine put_i32_r32

   module subroutine put_i64_r32(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real32)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r32), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int64),   intent(in), asynchronous :: a(:) !< Abscissae.
   endsubroutine put_i64_r32

   module subroutine lead_r64(d, k, a)
   !< Place the array that sets an item's stride (its ordinates) in slot `k`: read in place with its own stride when
   !< that is a positive multiple of the element size within a C int; otherwise (a reversed section, a stride beyond a
   !< C int) copied, contiguous, into the slot's scratch.
   type(series_r64), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real64),     intent(in), target, asynchronous :: a(:) !< Array.
   endsubroutine lead_r64

   module subroutine put_r64(d, k, a)
   !< Place an array of an item in slot `k`: read in place when its stride is the item's (set by `series_lead`, which
   !< comes first); otherwise copied at the item's stride into the slot's scratch.
   type(series_r64), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real64),     intent(in), target, asynchronous :: a(:) !< Array.
   endsubroutine put_r64

   module subroutine put_i32_r64(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real64)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r64), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int32),   intent(in), asynchronous :: a(:) !< Abscissae.
   endsubroutine put_i32_r64

   module subroutine put_i64_r64(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real64)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r64), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int64),   intent(in), asynchronous :: a(:) !< Abscissae.
   endsubroutine put_i64_r64

   module subroutine scratch_age()
   !< Free the items' scratch (both precisions) when no item has copied into it in this frame or the one before: a
   !< program that stops plotting reversed or converted data gives the memory back at its next item. A new Dear ImGui
   !< context (its frame count restarted) frees it too. The decimation's buffers likewise.
   endsubroutine scratch_age

   module subroutine scratch_slot_r32(k, n, v)
   !< The scratch of slot `k` (single precision), at least `n` elements long, for an array an item lays out itself
   !< (figure_implot3d: a surface's grid), counted as a copy (`test_plot_copies`). Valid until the next item.
   integer(int32),                      intent(in)  :: k    !< Slot.
   integer(int64),                      intent(in)  :: n    !< Elements needed.
   real(real32), pointer, contiguous,   intent(out) :: v(:) !< The slot's first n elements.
   endsubroutine scratch_slot_r32

   module subroutine scratch_slot_r64(k, n, v)
   !< The scratch of slot `k` (double precision), at least `n` elements long, for an array an item lays out itself
   !< (figure_implot3d: a surface's grid), counted as a copy (`test_plot_copies`). Valid until the next item.
   integer(int32),                      intent(in)  :: k    !< Slot.
   integer(int64),                      intent(in)  :: n    !< Elements needed.
   real(real64), pointer, contiguous,   intent(out) :: v(:) !< The slot's first n elements.
   endsubroutine scratch_slot_r64

   module function gap(first, second) result(bytes)
   !< Bytes from one address to the next one: the stride of an array, from the addresses of two consecutive elements.
   !< The integer TRANSFER gives for a C address is processor-dependent; gfortran, nvfortran and ifx give the address.
   type(c_ptr), intent(in) :: first  !< Address of a(i).
   type(c_ptr), intent(in) :: second !< Address of a(i + 1).
   integer(int64)          :: bytes  !< Distance [bytes]; negative for a reversed section.
   endfunction gap
endinterface
endmodule figure_plot_series
