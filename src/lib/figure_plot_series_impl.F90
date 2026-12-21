!< figure_plot_series_impl, the procedures of figure_plot_series.
submodule (figure_plot_series) figure_plot_series_impl
!< figure_plot_series_impl, the procedures of figure_plot_series.
!< A submodule, so that a use of the module reads its interfaces only (szaghi/figure#18: nvfortran reads
!< every module a module uses, its private uses too).
use figure_core, only : core_frame_count

implicit none

interface scratch_copy
   !< Copy an item's array into its slot's scratch at the item's stride (integer abscissae converted).
   module procedure copy_r32, copy_r64, copy_i32_r32, copy_i64_r32, copy_i32_r64, copy_i64_r64
endinterface scratch_copy

contains
   module subroutine lead_r32(d, k, a)
   !< Place the array that sets an item's stride (its ordinates) in slot `k`: read in place with its own stride when
   !< that is a positive multiple of the element size within a C int; otherwise (a reversed section, a stride beyond a
   !< C int) copied, contiguous, into the slot's scratch.
   type(series_r32), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real32),     intent(in), target, asynchronous :: a(:) !< Array.
   integer(int64)                                     :: es   !< Element size [bytes].
   integer(int64)                                     :: s    !< Its stride [bytes].

   call scratch_age()
   es = storage_size(a, kind=int64) / 8_int64
   d%stride = es
   d%n = size(a, kind=int64)
   if (size(a) == 0) return
   s = es
   if (size(a) > 1) s = gap(c_loc(a(1)), c_loc(a(2)))
   if (s > 0_int64 .and. mod(s, es) == 0_int64 .and. s <= int(huge(0_c_int), int64)) then
      d%stride = s
      d%p(k) = c_loc(a(1))
   else
      call scratch_reserve_r32(k, size(a, kind=int64))
      call scratch_copy(a, scratch_r32(k)%v, 1_int64)
      d%p(k) = c_loc(scratch_r32(k)%v)
      plot_copies = plot_copies + 1_int64
   endif
   endsubroutine lead_r32


   module subroutine put_r32(d, k, a)
   !< Place an array of an item in slot `k`: read in place when its stride is the item's (set by `series_lead`, which
   !< comes first); otherwise copied at the item's stride into the slot's scratch.
   type(series_r32), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real32),     intent(in), target, asynchronous :: a(:) !< Array.
   integer(int64)                                     :: m    !< The item's stride [elements].

   if (size(a) == 0) return
   if (size(a) == 1) then
      d%p(k) = c_loc(a(1))
      return
   endif
   if (gap(c_loc(a(1)), c_loc(a(2))) == d%stride) then
      d%p(k) = c_loc(a(1))
      return
   endif
   m = d%stride / (storage_size(a, kind=int64) / 8_int64)
   call scratch_reserve_r32(k, (size(a, kind=int64) - 1_int64) * m + 1_int64)
   call scratch_copy(a, scratch_r32(k)%v, m)
   d%p(k) = c_loc(scratch_r32(k)%v)
   plot_copies = plot_copies + 1_int64
   endsubroutine put_r32


   module subroutine put_i32_r32(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real32)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r32), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int32),   intent(in), asynchronous :: a(:) !< Abscissae.
   integer(int64)                             :: m    !< The item's stride [elements].

   if (size(a) == 0) return
   m = d%stride / 4_int64
   call scratch_reserve_r32(k, (size(a, kind=int64) - 1_int64) * m + 1_int64)
   call scratch_copy(a, scratch_r32(k)%v, m)
   d%p(k) = c_loc(scratch_r32(k)%v)
   plot_copies = plot_copies + 1_int64
   endsubroutine put_i32_r32


   module subroutine put_i64_r32(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real32)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r32), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int64),   intent(in), asynchronous :: a(:) !< Abscissae.
   integer(int64)                             :: m    !< The item's stride [elements].

   if (size(a) == 0) return
   m = d%stride / 4_int64
   call scratch_reserve_r32(k, (size(a, kind=int64) - 1_int64) * m + 1_int64)
   call scratch_copy(a, scratch_r32(k)%v, m)
   d%p(k) = c_loc(scratch_r32(k)%v)
   plot_copies = plot_copies + 1_int64
   endsubroutine put_i64_r32


   module subroutine lead_r64(d, k, a)
   !< Place the array that sets an item's stride (its ordinates) in slot `k`: read in place with its own stride when
   !< that is a positive multiple of the element size within a C int; otherwise (a reversed section, a stride beyond a
   !< C int) copied, contiguous, into the slot's scratch.
   type(series_r64), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real64),     intent(in), target, asynchronous :: a(:) !< Array.
   integer(int64)                                     :: es   !< Element size [bytes].
   integer(int64)                                     :: s    !< Its stride [bytes].

   call scratch_age()
   es = storage_size(a, kind=int64) / 8_int64
   d%stride = es
   d%n = size(a, kind=int64)
   if (size(a) == 0) return
   s = es
   if (size(a) > 1) s = gap(c_loc(a(1)), c_loc(a(2)))
   if (s > 0_int64 .and. mod(s, es) == 0_int64 .and. s <= int(huge(0_c_int), int64)) then
      d%stride = s
      d%p(k) = c_loc(a(1))
   else
      call scratch_reserve_r64(k, size(a, kind=int64))
      call scratch_copy(a, scratch_r64(k)%v, 1_int64)
      d%p(k) = c_loc(scratch_r64(k)%v)
      plot_copies = plot_copies + 1_int64
   endif
   endsubroutine lead_r64


   module subroutine put_r64(d, k, a)
   !< Place an array of an item in slot `k`: read in place when its stride is the item's (set by `series_lead`, which
   !< comes first); otherwise copied at the item's stride into the slot's scratch.
   type(series_r64), intent(inout)                    :: d    !< The item's arrays.
   integer(int32),   intent(in)                       :: k    !< Slot.
   real(real64),     intent(in), target, asynchronous :: a(:) !< Array.
   integer(int64)                                     :: m    !< The item's stride [elements].

   if (size(a) == 0) return
   if (size(a) == 1) then
      d%p(k) = c_loc(a(1))
      return
   endif
   if (gap(c_loc(a(1)), c_loc(a(2))) == d%stride) then
      d%p(k) = c_loc(a(1))
      return
   endif
   m = d%stride / (storage_size(a, kind=int64) / 8_int64)
   call scratch_reserve_r64(k, (size(a, kind=int64) - 1_int64) * m + 1_int64)
   call scratch_copy(a, scratch_r64(k)%v, m)
   d%p(k) = c_loc(scratch_r64(k)%v)
   plot_copies = plot_copies + 1_int64
   endsubroutine put_r64


   module subroutine put_i32_r64(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real64)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r64), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int32),   intent(in), asynchronous :: a(:) !< Abscissae.
   integer(int64)                             :: m    !< The item's stride [elements].

   if (size(a) == 0) return
   m = d%stride / 8_int64
   call scratch_reserve_r64(k, (size(a, kind=int64) - 1_int64) * m + 1_int64)
   call scratch_copy(a, scratch_r64(k)%v, m)
   d%p(k) = c_loc(scratch_r64(k)%v)
   plot_copies = plot_copies + 1_int64
   endsubroutine put_i32_r64


   module subroutine put_i64_r64(d, k, a)
   !< Place integer abscissae of an item in slot `k`: converted to `real(real64)` (ImPlot reads x and y of one type),
   !< into the slot's scratch laid out at the item's stride, so that the ordinates stay in place.
   type(series_r64), intent(inout)            :: d    !< The item's arrays.
   integer(int32),   intent(in)               :: k    !< Slot.
   integer(int64),   intent(in), asynchronous :: a(:) !< Abscissae.
   integer(int64)                             :: m    !< The item's stride [elements].

   if (size(a) == 0) return
   m = d%stride / 8_int64
   call scratch_reserve_r64(k, (size(a, kind=int64) - 1_int64) * m + 1_int64)
   call scratch_copy(a, scratch_r64(k)%v, m)
   d%p(k) = c_loc(scratch_r64(k)%v)
   plot_copies = plot_copies + 1_int64
   endsubroutine put_i64_r64


   module subroutine scratch_age()
   !< Free the items' scratch (both precisions) when no item has copied into it in this frame or the one before: a
   !< program that stops plotting reversed or converted data gives the memory back at its next item. A new Dear ImGui
   !< context (its frame count restarted) frees it too. The decimation's buffers likewise.
   integer(int32) :: k   !< Slot.
   integer(int32) :: age !< Frames since the last copy.

   if (kept_frame >= 0_int32) then
      age = core_frame_count() - kept_frame
      if (age /= 0_int32 .and. age /= 1_int32) then
         do k = 1_int32, 3_int32
            if (allocated(kept_r32(k)%v)) deallocate(kept_r32(k)%v)
            if (allocated(kept_r64(k)%v)) deallocate(kept_r64(k)%v)
         enddo
         if (allocated(kept)) deallocate(kept)
         kept_frame = -1_int32
      endif
   endif
   if (scratch_frame < 0_int32) return
   age = core_frame_count() - scratch_frame
   if (age == 0_int32 .or. age == 1_int32) return
   do k = 1_int32, 4_int32
      if (allocated(scratch_r32(k)%v)) deallocate(scratch_r32(k)%v)
      if (allocated(scratch_r64(k)%v)) deallocate(scratch_r64(k)%v)
   enddo
   scratch_frame = -1_int32
   endsubroutine scratch_age


   module subroutine scratch_slot_r32(k, n, v)
   !< The scratch of slot `k` (single precision), at least `n` elements long, for an array an item lays out itself
   !< (figure_implot3d: a surface's grid), counted as a copy (`test_plot_copies`). Valid until the next item.
   integer(int32),                      intent(in)  :: k    !< Slot.
   integer(int64),                      intent(in)  :: n    !< Elements needed.
   real(real32), pointer, contiguous,   intent(out) :: v(:) !< The slot's first n elements.

   call scratch_age()
   call scratch_reserve_r32(k, n)
   v => scratch_r32(k)%v(1_int64:n)
   plot_copies = plot_copies + 1_int64
   endsubroutine scratch_slot_r32


   module subroutine scratch_slot_r64(k, n, v)
   !< The scratch of slot `k` (double precision), at least `n` elements long, for an array an item lays out itself
   !< (figure_implot3d: a surface's grid), counted as a copy (`test_plot_copies`). Valid until the next item.
   integer(int32),                      intent(in)  :: k    !< Slot.
   integer(int64),                      intent(in)  :: n    !< Elements needed.
   real(real64), pointer, contiguous,   intent(out) :: v(:) !< The slot's first n elements.

   call scratch_age()
   call scratch_reserve_r64(k, n)
   v => scratch_r64(k)%v(1_int64:n)
   plot_copies = plot_copies + 1_int64
   endsubroutine scratch_slot_r64


   subroutine scratch_reserve_r32(k, n)
   !< Make the scratch of slot `k` (single precision) at least `n` elements long: kept from item to item and from frame
   !< to frame, grown by half again when too short (a series that grows by a point per frame is not reallocated every
   !< frame), freed by `scratch_age`. A temporary allocated and freed by every item can cost the memory's first touch
   !< every frame (nvfortran 26.9 with glibc: 2.4 ms against 1.0 ms to copy 10**6 doubles; plots.md, "Data in place").
   integer(int32), intent(in) :: k !< Slot.
   integer(int64), intent(in) :: n !< Elements needed.
   integer(int64)             :: c !< Capacity [elements].

   c = 0_int64
   if (allocated(scratch_r32(k)%v)) c = size(scratch_r32(k)%v, kind=int64)
   if (c < n) then
      if (allocated(scratch_r32(k)%v)) deallocate(scratch_r32(k)%v)
      allocate(scratch_r32(k)%v(max(n, c + c / 2_int64)))
   endif
   scratch_frame = core_frame_count()
   endsubroutine scratch_reserve_r32


   subroutine copy_r32(a, v, m)
   !< Copy `a` into `v` at a stride of `m` elements, v(1), v(1 + m), ... (the elements between left as they are), single
   !< precision. A reversed section of adjacent elements (`a(n:1:-1)`) is read through a contiguous view of its memory:
   !< with the descending unit stride known to the compiler, the copy runs as fast as a contiguous one (nvfortran 26.9
   !< takes twice as long through the section's descriptor).
   real(real32),   intent(in), target, asynchronous :: a(:) !< Array, any stride.
   real(real32),   intent(inout)                    :: v(:) !< Scratch, at least (size(a) - 1) m + 1 elements long.
   integer(int64), intent(in)                       :: m    !< Stride in v [elements].
   real(real32),   pointer, contiguous              :: r(:) !< A reversed section's elements, in memory order.
   type(c_ptr)                                      :: pa   !< Its last element's address.
   integer(int64)                                   :: n    !< Elements.

   n = size(a, kind=int64)
   if (n == 0_int64) return
   if (n > 1_int64) then
      if (gap(c_loc(a(2)), c_loc(a(1))) == storage_size(a, kind=int64) / 8_int64) then
         pa = c_loc(a(n)) ! (apart: gfortran 16.2 refuses c_loc(a(n)) as c_f_pointer's argument in this submodule)
         call c_f_pointer(pa, r, [n])
         if (m == 1_int64) then
            v(1_int64:n) = r(n:1_int64:-1_int64)
         else
            v(1_int64:(n - 1_int64) * m + 1_int64:m) = r(n:1_int64:-1_int64)
         endif
         return
      endif
   endif
   v(1_int64:(n - 1_int64) * m + 1_int64:m) = a
   endsubroutine copy_r32


   subroutine copy_i32_r32(a, v, m)
   !< Convert `int32` values to `real(real32)` into `v` at a stride of `m` elements.
   integer(int32), intent(in), asynchronous :: a(:) !< Values, any stride.
   real(real32),   intent(inout)            :: v(:) !< Scratch, at least (size(a) - 1) m + 1 elements long.
   integer(int64), intent(in)               :: m    !< Stride in v [elements].
   integer(int64)                           :: n    !< Elements.

   n = size(a, kind=int64)
   if (n > 0_int64) v(1_int64:(n - 1_int64) * m + 1_int64:m) = real(a, real32)
   endsubroutine copy_i32_r32


   subroutine copy_i64_r32(a, v, m)
   !< Convert `int64` values to `real(real32)` into `v` at a stride of `m` elements.
   integer(int64), intent(in), asynchronous :: a(:) !< Values, any stride.
   real(real32),   intent(inout)            :: v(:) !< Scratch, at least (size(a) - 1) m + 1 elements long.
   integer(int64), intent(in)               :: m    !< Stride in v [elements].
   integer(int64)                           :: n    !< Elements.

   n = size(a, kind=int64)
   if (n > 0_int64) v(1_int64:(n - 1_int64) * m + 1_int64:m) = real(a, real32)
   endsubroutine copy_i64_r32


   subroutine scratch_reserve_r64(k, n)
   !< Make the scratch of slot `k` (double precision) at least `n` elements long: kept from item to item and from frame
   !< to frame, grown by half again when too short (a series that grows by a point per frame is not reallocated every
   !< frame), freed by `scratch_age`. A temporary allocated and freed by every item can cost the memory's first touch
   !< every frame (nvfortran 26.9 with glibc: 2.4 ms against 1.0 ms to copy 10**6 doubles; plots.md, "Data in place").
   integer(int32), intent(in) :: k !< Slot.
   integer(int64), intent(in) :: n !< Elements needed.
   integer(int64)             :: c !< Capacity [elements].

   c = 0_int64
   if (allocated(scratch_r64(k)%v)) c = size(scratch_r64(k)%v, kind=int64)
   if (c < n) then
      if (allocated(scratch_r64(k)%v)) deallocate(scratch_r64(k)%v)
      allocate(scratch_r64(k)%v(max(n, c + c / 2_int64)))
   endif
   scratch_frame = core_frame_count()
   endsubroutine scratch_reserve_r64


   subroutine copy_r64(a, v, m)
   !< Copy `a` into `v` at a stride of `m` elements, v(1), v(1 + m), ... (the elements between left as they are), double
   !< precision. A reversed section of adjacent elements (`a(n:1:-1)`) is read through a contiguous view of its memory:
   !< with the descending unit stride known to the compiler, the copy runs as fast as a contiguous one (nvfortran 26.9
   !< takes twice as long through the section's descriptor).
   real(real64),   intent(in), target, asynchronous :: a(:) !< Array, any stride.
   real(real64),   intent(inout)                    :: v(:) !< Scratch, at least (size(a) - 1) m + 1 elements long.
   integer(int64), intent(in)                       :: m    !< Stride in v [elements].
   real(real64),   pointer, contiguous              :: r(:) !< A reversed section's elements, in memory order.
   type(c_ptr)                                      :: pa   !< Its last element's address.
   integer(int64)                                   :: n    !< Elements.

   n = size(a, kind=int64)
   if (n == 0_int64) return
   if (n > 1_int64) then
      if (gap(c_loc(a(2)), c_loc(a(1))) == storage_size(a, kind=int64) / 8_int64) then
         pa = c_loc(a(n)) ! (apart: gfortran 16.2 refuses c_loc(a(n)) as c_f_pointer's argument in this submodule)
         call c_f_pointer(pa, r, [n])
         if (m == 1_int64) then
            v(1_int64:n) = r(n:1_int64:-1_int64)
         else
            v(1_int64:(n - 1_int64) * m + 1_int64:m) = r(n:1_int64:-1_int64)
         endif
         return
      endif
   endif
   v(1_int64:(n - 1_int64) * m + 1_int64:m) = a
   endsubroutine copy_r64


   subroutine copy_i32_r64(a, v, m)
   !< Convert `int32` values to `real(real64)` into `v` at a stride of `m` elements.
   integer(int32), intent(in), asynchronous :: a(:) !< Values, any stride.
   real(real64),   intent(inout)            :: v(:) !< Scratch, at least (size(a) - 1) m + 1 elements long.
   integer(int64), intent(in)               :: m    !< Stride in v [elements].
   integer(int64)                           :: n    !< Elements.

   n = size(a, kind=int64)
   if (n > 0_int64) v(1_int64:(n - 1_int64) * m + 1_int64:m) = real(a, real64)
   endsubroutine copy_i32_r64


   subroutine copy_i64_r64(a, v, m)
   !< Convert `int64` values to `real(real64)` into `v` at a stride of `m` elements.
   integer(int64), intent(in), asynchronous :: a(:) !< Values, any stride.
   real(real64),   intent(inout)            :: v(:) !< Scratch, at least (size(a) - 1) m + 1 elements long.
   integer(int64), intent(in)               :: m    !< Stride in v [elements].
   integer(int64)                           :: n    !< Elements.

   n = size(a, kind=int64)
   if (n > 0_int64) v(1_int64:(n - 1_int64) * m + 1_int64:m) = real(a, real64)
   endsubroutine copy_i64_r64


   module function gap(first, second) result(bytes)
   !< Bytes from one address to the next one: the stride of an array, from the addresses of two consecutive elements.
   !< The integer TRANSFER gives for a C address is processor-dependent; gfortran, nvfortran and ifx give the address.
   type(c_ptr), intent(in) :: first  !< Address of a(i).
   type(c_ptr), intent(in) :: second !< Address of a(i + 1).
   integer(int64)          :: bytes  !< Distance [bytes]; negative for a reversed section.

   bytes = int(transfer(second, 0_c_intptr_t) - transfer(first, 0_c_intptr_t), int64)
   endfunction gap
endsubmodule figure_plot_series_impl
