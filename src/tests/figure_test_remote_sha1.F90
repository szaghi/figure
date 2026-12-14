!< figure_test_remote_sha1, the remote server's SHA-1 against FIPS 180's and RFC 3174's vectors, and RFC 6455's handshake.
program figure_test_remote_sha1
!< figure_test_remote_sha1, the remote server's SHA-1 against FIPS 180's and RFC 3174's vectors, and RFC 6455's handshake.
!<
!< szaghi/figure#15 P25: figure_remote_sha1 (the WebSocket handshake's SHA-1, written in Fortran) on the test vectors of
!< FIPS 180 (Appendix A: "abc", the 448-bit message, a million "a") and RFC 3174 (section 7.3: TEST4, "01234567"
!< 80 times), the empty message, the padding's boundaries (55, 56, 63, 64, 65, 119, 120 bytes: one or two final
!< blocks), all 256 byte values (the signed characters); and RFC 6455's example handshake (section 1.3): the key
!< "dGhlIHNhbXBsZSBub25jZQ==" answered "s3pPLMBiTxaQ9kYGzzhZRbK+xOo=", the base64 by BeFoR64. The expected digests of
!< the boundary and byte-value messages are Python's hashlib's.
use, intrinsic :: iso_fortran_env, only : int8, int32, output_unit, error_unit
use befor64, only : b64_encode, b64_init
use figure_remote_sha1, only : sha1

implicit none
character(len=*), parameter   :: GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11' !< RFC 6455's.
logical                       :: test_passed(14)                               !< Per-check outcome.
character(len=:), allocatable :: code64                                        !< A base64 text.
character(len=256)            :: bytes                                         !< All byte values.
integer(int32)                :: k                                             !< Counter.

test_passed = .false.
test_passed(1) = hex(sha1('abc')) == 'a9993e364706816aba3e25717850c26c9cd0d89d'
test_passed(2) = hex(sha1('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')) == &
                 '84983e441c3bd26ebaae4aa1f95129e5e54670f1'
test_passed(3) = hex(sha1(repeat('a', 1000000))) == '34aa973cd4c4daa4f61eeb2bdbad27316534016f'
test_passed(4) = hex(sha1(repeat('01234567', 80))) == 'dea356a2cddd90c7a7ecedc5ebb563934f460452'
test_passed(5) = hex(sha1('')) == 'da39a3ee5e6b4b0d3255bfef95601890afd80709'
test_passed(6) = hex(sha1(repeat('a', 55))) == 'c1c8bbdc22796e28c0e15163d20899b65621d65a'
test_passed(7) = hex(sha1(repeat('a', 56))) == 'c2db330f6083854c99d4b5bfb6e8f29f201be699'
test_passed(8) = hex(sha1(repeat('a', 63))) == '03f09f5b158a7a8cdad920bddc29b81c18a551f5'
test_passed(9) = hex(sha1(repeat('a', 64))) == '0098ba824b5c16427bd7a1122a5a442a25ec644d'
test_passed(10) = hex(sha1(repeat('a', 65))) == '11655326c708d70319be2610e8a57d9a5b959d3b'
test_passed(11) = hex(sha1(repeat('a', 119))) == 'ee971065aaa017e0632a8ca6c77bb3bf8b1dfc56'
test_passed(12) = hex(sha1(repeat('a', 120))) == 'f34c1488385346a55709ba056ddd08280dd4c6d6'
do k = 1_int32, 256_int32
   bytes(k:k) = achar(k - 1_int32)
enddo
test_passed(13) = hex(sha1(bytes)) == '4916d6bdb7f78e6803698cab32d1586ea457dfc8'
call b64_init()
call b64_encode(n=sha1('dGhlIHNhbXBsZSBub25jZQ=='//GUID), code=code64)
test_passed(14) = code64 == 's3pPLMBiTxaQ9kYGzzhZRbK+xOo='

write(output_unit, '(A,14L2)') 'figure_test_remote_sha1 checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) then
   write(error_unit, '(A)') 'RFC 6455 handshake: '//code64//', abc: '//hex(sha1('abc'))
   error stop 1
endif

contains
   function hex(d) result(text)
   !< A digest as 40 lower-case hex digits.
   integer(int8), intent(in)   :: d(20) !< Digest.
   character(len=40)           :: text  !< Hex digits.
   character(len=*), parameter :: DIGITS = '0123456789abcdef' !< Digits.
   integer(int32)              :: i, v  !< Counter, a byte.

   do i = 1_int32, 20_int32
      v = iand(int(d(i), int32), 255_int32)
      text(2 * i - 1:2 * i - 1) = DIGITS(ishft(v, -4) + 1:ishft(v, -4) + 1)
      text(2 * i:2 * i) = DIGITS(iand(v, 15_int32) + 1:iand(v, 15_int32) + 1)
   enddo
   endfunction hex
endprogram figure_test_remote_sha1
