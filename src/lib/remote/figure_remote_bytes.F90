!< figure_remote_bytes, a growable byte queue: the remote server's messages, and its connections' input and output.
module figure_remote_bytes
!< figure_remote_bytes, a growable byte queue: the remote server's messages, and its connections' input and output.
!<
!< szaghi/figure#15 P25. A `bytes_t` holds bytes `b(head + 1:n)`: appended at the end (the protocol's little-endian
!< numbers, text, raw memory), consumed from the front (`bytes_drop`, which empties the queue once all is consumed and
!< moves the rest to the front only when room is needed). The storage grows by doubling and is kept: a message built
!< every frame allocates nothing once its size has been reached (#15 §5).
use, intrinsic :: iso_c_binding, only : c_f_pointer, c_float, c_int32_t, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64

implicit none
private
public :: bytes_t, bytes_len, bytes_clear, bytes_drop, bytes_reserve, bytes_equal, bytes_text
public :: put_u8, put_u16, put_u32, put_f32, put_bytes, put_text, put_memory, put_queue, to_byte

type :: bytes_t
   !< Bytes `b(head + 1:n)`.
   integer(int8), allocatable :: b(:)              !< Storage.
   integer(int64)             :: head = 0_int64    !< Bytes consumed.
   integer(int64)             :: n = 0_int64       !< Bytes stored (consumed included).
endtype bytes_t

contains
   pure function bytes_len(q) result(n)
   !< The bytes held.
   type(bytes_t), intent(in) :: q !< Queue.
   integer(int64)            :: n !< Bytes.

   n = q%n - q%head
   endfunction bytes_len

   pure subroutine bytes_clear(q)
   !< Empty the queue (its storage kept).
   type(bytes_t), intent(inout) :: q !< Queue.

   q%head = 0_int64
   q%n = 0_int64
   endsubroutine bytes_clear

   pure subroutine bytes_drop(q, k)
   !< Consume the first k bytes.
   type(bytes_t),  intent(inout) :: q !< Queue.
   integer(int64), intent(in)    :: k !< Bytes.

   q%head = min(q%head + k, q%n)
   if (q%head == q%n) call bytes_clear(q)
   endsubroutine bytes_drop

   pure subroutine bytes_reserve(q, extra)
   !< Room for `extra` more bytes at the end: the held bytes moved to the front, the storage doubled if needed.
   type(bytes_t),  intent(inout) :: q        !< Queue.
   integer(int64), intent(in)    :: extra    !< Bytes.
   integer(int8), allocatable    :: grown(:) !< Larger storage.
   integer(int64)                :: held     !< Bytes held.
   integer(int64)                :: k        !< Counter.

   if (.not. allocated(q%b)) allocate(q%b(max(extra, 4096_int64)))
   if (q%n + extra <= size(q%b, kind=int64)) return
   held = q%n - q%head
   if (q%head > 0_int64) then ! the consumed bytes' room first
      do k = 1_int64, held ! forward: the bytes move down
         q%b(k) = q%b(q%head + k)
      enddo
      q%head = 0_int64
      q%n = held
      if (q%n + extra <= size(q%b, kind=int64)) return
   endif
   allocate(grown(max(2_int64 * size(q%b, kind=int64), q%n + extra)))
   grown(1:q%n) = q%b(1:q%n)
   if (allocated(q%b)) deallocate(q%b) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
   call move_alloc(grown, q%b)
   endsubroutine bytes_reserve

   pure function bytes_equal(a, b) result(same)
   !< The two queues hold the same bytes.
   type(bytes_t), intent(in) :: a, b !< Queues.
   logical                   :: same !< Equal.
   integer(int64)            :: k    !< Counter.

   same = bytes_len(a) == bytes_len(b)
   if (.not. same) return
   do k = 1_int64, bytes_len(a)
      if (a%b(a%head + k) /= b%b(b%head + k)) then
         same = .false.
         return
      endif
   enddo
   endfunction bytes_equal

   pure function bytes_text(q, from, to) result(text)
   !< Held bytes from..to (1-based, of the held ones) as text.
   type(bytes_t),  intent(in) :: q    !< Queue.
   integer(int64), intent(in) :: from !< First byte.
   integer(int64), intent(in) :: to   !< Last byte.
   character(len=max(to - from + 1_int64, 0_int64)) :: text !< Text.
   integer(int64)             :: k    !< Counter.

   do k = from, to
      text(k - from + 1_int64:k - from + 1_int64) = achar(iand(int(q%b(q%head + k), int32), 255_int32))
   enddo
   endfunction bytes_text

   pure subroutine put_u8(q, v)
   !< One byte (0 to 255).
   type(bytes_t),  intent(inout) :: q !< Queue.
   integer(int32), intent(in)    :: v !< Value.

   call bytes_reserve(q, 1_int64)
   q%b(q%n + 1_int64) = to_byte(int(v, int64))
   q%n = q%n + 1_int64
   endsubroutine put_u8

   pure subroutine put_u16(q, v)
   !< An unsigned 16-bit number, little-endian (its low 16 bits).
   type(bytes_t),  intent(inout) :: q !< Queue.
   integer(int32), intent(in)    :: v !< Value.

   call bytes_reserve(q, 2_int64)
   q%b(q%n + 1_int64) = to_byte(int(v, int64))
   q%b(q%n + 2_int64) = to_byte(ishft(int(v, int64), -8))
   q%n = q%n + 2_int64
   endsubroutine put_u16

   pure subroutine put_u32(q, v)
   !< An unsigned 32-bit number, little-endian (its low 32 bits).
   type(bytes_t),  intent(inout) :: q !< Queue.
   integer(int64), intent(in)    :: v !< Value.
   integer(int32)                :: i !< Byte.

   call bytes_reserve(q, 4_int64)
   do i = 0_int32, 3_int32
      q%b(q%n + 1_int64 + i) = to_byte(ishft(v, -8 * i))
   enddo
   q%n = q%n + 4_int64
   endsubroutine put_u32

   pure subroutine put_f32(q, v)
   !< A 32-bit float, its bits little-endian (the host's order, as figure_remote.cpp's memcpy).
   type(bytes_t), intent(inout) :: q !< Queue.
   real(c_float), intent(in)    :: v !< Value.

   call put_u32(q, iand(int(transfer(v, 0_c_int32_t), int64), 4294967295_int64))
   endsubroutine put_f32

   pure subroutine put_bytes(q, v)
   !< Bytes.
   type(bytes_t), intent(inout) :: q    !< Queue.
   integer(int8), intent(in)    :: v(:) !< Bytes.
   integer(int64)                :: m   !< Their count.

   m = size(v, kind=int64)
   call bytes_reserve(q, m)
   q%b(q%n + 1_int64:q%n + m) = v
   q%n = q%n + m
   endsubroutine put_bytes

   pure subroutine put_text(q, v)
   !< Text, its bytes.
   type(bytes_t),    intent(inout) :: q !< Queue.
   character(len=*), intent(in)    :: v !< Text.
   integer(int64)                  :: k !< Counter.

   call bytes_reserve(q, len(v, int64))
   do k = 1_int64, len(v, int64)
      q%b(q%n + k) = to_byte(int(ichar(v(k:k)), int64))
   enddo
   q%n = q%n + len(v, int64)
   endsubroutine put_text

   subroutine put_memory(q, p, m)
   !< m bytes of memory at p.
   type(bytes_t),  intent(inout) :: q    !< Queue.
   type(c_ptr),    intent(in)    :: p    !< Address.
   integer(int64), intent(in)    :: m    !< Bytes.
   integer(int8), pointer        :: v(:) !< The memory.

   if (m <= 0_int64) return
   call c_f_pointer(p, v, [m])
   call bytes_reserve(q, m)
   q%b(q%n + 1_int64:q%n + m) = v
   q%n = q%n + m
   endsubroutine put_memory

   pure subroutine put_queue(q, v)
   !< The bytes another queue holds.
   type(bytes_t), intent(inout) :: q !< Queue.
   type(bytes_t), intent(in)    :: v !< Bytes.
   integer(int64)               :: m !< Their count.

   m = bytes_len(v)
   if (m <= 0_int64) return
   call bytes_reserve(q, m)
   q%b(q%n + 1_int64:q%n + m) = v%b(v%head + 1_int64:v%n)
   q%n = q%n + m
   endsubroutine put_queue

   elemental function to_byte(v) result(b)
   !< The low 8 bits of v as a byte (128 to 255 as -128 to -1).
   integer(int64), intent(in) :: v !< Value.
   integer(int8)              :: b !< Byte.
   integer(int64)             :: w !< Its low 8 bits.

   w = iand(v, 255_int64)
   if (w > 127_int64) w = w - 256_int64
   b = int(w, int8)
   endfunction to_byte
endmodule figure_remote_bytes
