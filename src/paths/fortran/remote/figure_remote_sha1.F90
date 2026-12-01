!< figure_remote_sha1, SHA-1 (FIPS 180-4) of a byte string, for the WebSocket handshake of the remote mode.
module figure_remote_sha1
!< figure_remote_sha1, SHA-1 (FIPS 180-4) of a byte string, for the WebSocket handshake of the remote mode.
!<
!< szaghi/figure#15 P25: RFC 6455's `Sec-WebSocket-Accept` is the base64 (BeFoR64) of the SHA-1 of the client's key
!< followed by the protocol's GUID. SHA-1 is used for nothing else: it is not a security primitive here (the handshake
!< only proves the server speaks WebSocket). The 32-bit words are held in 64-bit integers below 2**32, the sums masked
!< to 32 bits (Fortran's integers are signed, their overflow undefined), the rotations `ishftc` over the low 32 bits.
!< Checked against FIPS 180's and RFC 3174's test vectors and RFC 6455's handshake example
!< (src/tests/fortran/figure_test_remote_sha1.F90).
use, intrinsic :: iso_fortran_env, only : int8, int32, int64

implicit none
private
public :: sha1

integer(int64), parameter :: M32 = 4294967295_int64 !< The low 32 bits.

contains
   pure function sha1(msg) result(digest)
   !< The SHA-1 digest of `msg` (its bytes, any length), 20 bytes, most significant first.
   character(len=*), intent(in) :: msg        !< Message.
   integer(int8)                :: digest(20) !< Digest.
   integer(int64)               :: h(5)       !< The hash state.
   integer(int64)               :: block(64)  !< A block's bytes, 0 to 255.
   integer(int64)               :: n          !< Message bytes.
   integer(int64)               :: bits       !< Message bits.
   integer(int64)               :: done       !< Bytes hashed.
   integer(int64)               :: rest       !< Bytes left for the last blocks.
   integer(int64)               :: v          !< A digest byte, 0 to 255.
   integer(int32)               :: i, k       !< Counters.

   h = [1732584193_int64, 4023233417_int64, 2562383102_int64, 271733878_int64, 3285377520_int64]
   n = len(msg, int64)
   done = 0_int64
   do while (n - done >= 64_int64) ! the whole blocks
      do i = 1_int32, 64_int32
         block(i) = int(ichar(msg(done + i:done + i)), int64)
      enddo
      call compress(h, block)
      done = done + 64_int64
   enddo
   ! the last bytes, the 1 bit, the zeros and the length in bits (big-endian, 64 bits): one block or two
   rest = n - done
   block = 0_int64
   do i = 1_int32, int(rest, int32)
      block(i) = int(ichar(msg(done + i:done + i)), int64)
   enddo
   block(rest + 1_int64) = 128_int64
   if (rest >= 56_int64) then
      call compress(h, block)
      block = 0_int64
   endif
   bits = n * 8_int64
   do i = 0_int32, 7_int32
      block(64 - i) = iand(ishft(bits, -8 * i), 255_int64)
   enddo
   call compress(h, block)
   do k = 1_int32, 5_int32
      do i = 0_int32, 3_int32
         v = iand(ishft(h(k), -8 * (3 - i)), 255_int64)
         if (v > 127_int64) v = v - 256_int64 ! the byte's bits as a signed int8
         digest(4 * (k - 1) + i + 1) = int(v, int8)
      enddo
   enddo
   endfunction sha1

   pure subroutine compress(h, block)
   !< One block into the hash state (FIPS 180-4, 6.1.2).
   integer(int64), intent(inout) :: h(5)      !< Hash state.
   integer(int64), intent(in)    :: block(64) !< The block's bytes.
   integer(int64)                :: w(0:79)   !< The message schedule.
   integer(int64)                :: a, b, c, d, e, f, k, t !< Working variables.
   integer(int32)                :: i         !< Counter.

   do i = 0_int32, 15_int32
      w(i) = ior(ior(ishft(block(4 * i + 1), 24), ishft(block(4 * i + 2), 16)), ior(ishft(block(4 * i + 3), 8), &
                 block(4 * i + 4)))
   enddo
   do i = 16_int32, 79_int32
      w(i) = ishftc(ieor(ieor(w(i - 3), w(i - 8)), ieor(w(i - 14), w(i - 16))), 1, 32)
   enddo
   a = h(1)
   b = h(2)
   c = h(3)
   d = h(4)
   e = h(5)
   do i = 0_int32, 79_int32
      if (i < 20_int32) then
         f = ior(iand(b, c), iand(iand(not(b), M32), d))
         k = 1518500249_int64
      elseif (i < 40_int32) then
         f = ieor(ieor(b, c), d)
         k = 1859775393_int64
      elseif (i < 60_int32) then
         f = ior(ior(iand(b, c), iand(b, d)), iand(c, d))
         k = 2400959708_int64
      else
         f = ieor(ieor(b, c), d)
         k = 3395469782_int64
      endif
      t = iand(ishftc(a, 5, 32) + f + e + k + w(i), M32)
      e = d
      d = c
      c = ishftc(b, 30, 32)
      b = a
      a = t
   enddo
   h(1) = iand(h(1) + a, M32)
   h(2) = iand(h(2) + b, M32)
   h(3) = iand(h(3) + c, M32)
   h(4) = iand(h(4) + d, M32)
   h(5) = iand(h(5) + e, M32)
   endsubroutine compress
endmodule figure_remote_sha1
