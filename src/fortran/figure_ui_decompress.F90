!< figure_ui_decompress, the embedded fonts' decoding: base85 text and stb_compress streams, as Dear ImGui unpacks them.
module figure_ui_decompress
!< figure_ui_decompress, the embedded fonts' decoding: base85 text and stb_compress streams, as Dear ImGui unpacks them.
!<
!< szaghi/figure#15 P17, Implementation B. Dear ImGui 1.93 embeds its default font compressed by stb_compress (Sean
!< Barrett's stb.h) and, for `AddFontFromMemoryCompressedBase85TTF`, as base85 text (imgui_draw.cpp, section
!< "Decompression code", and misc/fonts/binary_to_compressed_c.cpp for the encoder). The same decoders in Fortran:
!<
!< - `decode85_size` and `decode85` (`Decode85`): 5 characters (35 to 120, `\` skipped) to 4 bytes, little-endian,
!<   until the text ends (a NUL or its length); `encode85` is binary_to_compressed_c's encoder, its inverse;
!< - `stb_decompress_length` and `stb_decompress` (its length returned in an argument): the stream's header (the
!<   signature 0x57BC0000, the size), its literal and match tokens (matches copied a byte at a time, overlapping forward
!<   as the C), the end token and the Adler-32 check; 0 for a stream that is not valid (no byte written past the
!<   output).
!<
!< Bytes are `integer(c_int8_t)` holding the unsigned values' bits (128 to 255 as -128 to -1). The decoders run once,
!< when a font is added; they allocate nothing.
use, intrinsic :: iso_c_binding, only : c_int8_t
use, intrinsic :: iso_fortran_env, only : int32, int64

implicit none
private
public :: decode85_size, decode85, encode85_size, encode85, stb_decompress_length, stb_decompress

integer(int64), parameter :: ADLER_MOD = 65521_int64 !< Adler-32's modulus.

contains
   pure function decode85_size(text) result(n)
   !< The bytes `decode85` writes for a base85 text (the C's `((strlen + 4) / 5) * 4`, the text ending at its first NUL).
   character(len=*), intent(in) :: text !< Base85 text.
   integer(int32)               :: n    !< Bytes.
   integer(int32)               :: m    !< Characters.

   m = index(text, achar(0), kind=int32) - 1_int32
   if (m < 0_int32) m = len(text, kind=int32)
   n = ((m + 4_int32) / 5_int32) * 4_int32
   endfunction decode85_size

   pure subroutine decode85(text, dst)
   !< `Decode85`: every 5 characters of a base85 text (up to its first NUL) to 4 bytes, little-endian; a last group
   !< shorter than 5 is read as Dear ImGui reads it (the characters past the text taken as NULs).
   character(len=*),  intent(in)    :: text   !< Base85 text.
   integer(c_int8_t), intent(inout) :: dst(:) !< Bytes (`decode85_size(text)` at least).
   integer(int32)                   :: m, s, d, k !< Characters, source, destination, counter.
   integer(int64)                   :: tmp    !< A group's value (32 bits, as the C's unsigned int).
   integer(int64)                   :: b(0:4) !< A group's digits.

   m = index(text, achar(0), kind=int32) - 1_int32
   if (m < 0_int32) m = len(text, kind=int32)
   s = 1_int32
   d = 1_int32
   do while (s <= m)
      do k = 0_int32, 4_int32
         if (s + k <= m) then
            b(k) = decode85_byte(iachar(text(s + k:s + k), int32))
         else
            b(k) = decode85_byte(0_int32)
         endif
      enddo
      tmp = b(0) + 85_int64 * (b(1) + 85_int64 * (b(2) + 85_int64 * (b(3) + 85_int64 * b(4))))
      tmp = iand(tmp, 4294967295_int64)
      do k = 0_int32, 3_int32
         dst(d + k) = to_byte(iand(ishft(tmp, -8 * k), 255_int64))
      enddo
      s = s + 5_int32
      d = d + 4_int32
   enddo
   endsubroutine decode85

   pure function encode85_size(n) result(m)
   !< The characters `encode85` writes for n bytes (padded to a multiple of 4).
   integer(int32), intent(in) :: n !< Bytes.
   integer(int32)             :: m !< Characters.

   m = ((n + 3_int32) / 4_int32) * 5_int32
   endfunction encode85_size

   pure subroutine encode85(src, text)
   !< binary_to_compressed_c's base85 encoding: every 4 bytes (little-endian, the last group padded with zeros) to 5
   !< characters, `x % 85 + 35`, the backslash skipped (`decode85`'s inverse).
   integer(c_int8_t), intent(in)  :: src(:) !< Bytes.
   character(len=*),  intent(out) :: text   !< Text (`encode85_size(size(src))` characters at least).
   integer(int32)                 :: s, t, k, n !< Source, text, counter, bytes.
   integer(int64)                 :: d, x   !< A group's value, a digit.

   n = size(src, kind=int32)
   text = ''
   s = 1_int32
   t = 1_int32
   do while (s <= n)
      d = 0_int64
      do k = 0_int32, 3_int32
         if (s + k <= n) d = ior(d, ishft(iand(int(src(s + k), int64), 255_int64), 8 * k))
      enddo
      do k = 0_int32, 4_int32
         x = mod(d, 85_int64) + 35_int64
         if (x >= 92_int64) x = x + 1_int64 ! '\'
         text(t + k:t + k) = achar(int(x, int32))
         d = d / 85_int64
      enddo
      s = s + 4_int32
      t = t + 5_int32
   enddo
   endsubroutine encode85

   pure function stb_decompress_length(input) result(n)
   !< `stb_decompress_length`: the unpacked size a stream's header states (bytes 9 to 12, big-endian).
   integer(c_int8_t), intent(in) :: input(:) !< Compressed stream (16 bytes at least).
   integer(int32)                :: n        !< Bytes.

   n = int(iand(ishft(u8(input(9)), 24) + ishft(u8(input(10)), 16) + ishft(u8(input(11)), 8) + u8(input(12)), &
                2147483647_int64), int32)
   endfunction stb_decompress_length

   pure subroutine stb_decompress(output, input, olen)
   !< `stb_decompress`: the stream unpacked into `output` (`stb_decompress_length(input)` bytes at least); its length,
   !< or 0 if the stream is not valid (a wrong signature or size, a token reaching out of the output or before its
   !< start, a missing end, a wrong Adler-32 sum).
   integer(c_int8_t), intent(inout) :: output(:) !< Unpacked bytes.
   integer(c_int8_t), intent(in)    :: input(:)  !< Compressed stream.
   integer(int32),    intent(out)   :: olen      !< Unpacked length (0: not valid).
   integer(int32)                   :: n         !< The stated length.
   integer(int32)                   :: i, o      !< Next input byte, next output byte (1-based).
   integer(int32)                   :: t, ni     !< Token, input bytes.
   integer(int32)                   :: dist, ln  !< A match's distance, a token's length.
   logical                          :: lit       !< A literal (else a match).

   olen = 0_int32
   ni = size(input, kind=int32)
   if (ni < 16_int32) return
   if (in_n(input, 1_int32, 4_int32) /= 1471938560_int64) return ! 0x57BC0000
   if (in_n(input, 5_int32, 4_int32) /= 0_int64) return         ! a stream past 4 GB
   n = stb_decompress_length(input)
   if (n > size(output, kind=int32)) return
   i = 17_int32
   o = 1_int32
   do
      if (i > ni) return
      t = int(u8(input(i)), int32)
      dist = 0_int32
      ln = 0_int32
      lit = .false.
      if (t >= 128_int32) then          ! 0x80: a match, 1-byte distance
         if (i + 1_int32 > ni) return
         dist = int(u8(input(i + 1_int32)), int32) + 1_int32
         ln = t - 128_int32 + 1_int32
         i = i + 2_int32
      elseif (t >= 64_int32) then       ! 0x40: 2-byte distance
         if (i + 2_int32 > ni) return
         dist = int(in_n(input, i, 2_int32), int32) - 16384_int32 + 1_int32
         ln = int(u8(input(i + 2_int32)), int32) + 1_int32
         i = i + 3_int32
      elseif (t >= 32_int32) then       ! 0x20: a short literal
         lit = .true.
         ln = t - 32_int32 + 1_int32
         i = i + 1_int32
      elseif (t >= 24_int32) then       ! 0x18: 3-byte distance
         if (i + 3_int32 > ni) return
         dist = int(in_n(input, i, 3_int32), int32) - 1572864_int32 + 1_int32
         ln = int(u8(input(i + 3_int32)), int32) + 1_int32
         i = i + 4_int32
      elseif (t >= 16_int32) then       ! 0x10: 3-byte distance, 2-byte length
         if (i + 4_int32 > ni) return
         dist = int(in_n(input, i, 3_int32), int32) - 1048576_int32 + 1_int32
         ln = int(in_n(input, i + 3_int32, 2_int32), int32) + 1_int32
         i = i + 5_int32
      elseif (t >= 8_int32) then        ! 0x08: a literal, 2-byte length
         if (i + 1_int32 > ni) return
         lit = .true.
         ln = int(in_n(input, i, 2_int32), int32) - 2048_int32 + 1_int32
         i = i + 2_int32
      elseif (t == 7_int32) then        ! a literal, 2-byte length after the token
         if (i + 2_int32 > ni) return
         lit = .true.
         ln = int(in_n(input, i + 1_int32, 2_int32), int32) + 1_int32
         i = i + 3_int32
      elseif (t == 6_int32) then        ! a match, 3-byte distance and 1-byte length after the token
         if (i + 4_int32 > ni) return
         dist = int(in_n(input, i + 1_int32, 3_int32), int32) + 1_int32
         ln = int(u8(input(i + 4_int32)), int32) + 1_int32
         i = i + 5_int32
      elseif (t == 4_int32) then        ! a match, 3-byte distance and 2-byte length after the token
         if (i + 5_int32 > ni) return
         dist = int(in_n(input, i + 1_int32, 3_int32), int32) + 1_int32
         ln = int(in_n(input, i + 4_int32, 2_int32), int32) + 1_int32
         i = i + 6_int32
      else                              ! no token: the end (0x05 0xFA), else not valid
         if (t /= 5_int32 .or. i + 1_int32 > ni) return
         if (u8(input(i + 1_int32)) /= 250_int64) return
         if (o - 1_int32 /= n) return
         if (i + 5_int32 > ni) return
         if (adler32(output(1:n)) /= in_n(input, i + 2_int32, 4_int32)) return
         olen = n
         return
      endif
      if (o - 1_int32 + ln > n) return                       ! past the output's end
      if (lit) then
         if (i + ln - 1_int32 > ni) return
         output(o:o + ln - 1_int32) = input(i:i + ln - 1_int32)
         i = i + ln
      else
         if (o - dist < 1_int32) return                      ! before the output's start
         call match(output, o, dist, ln)
      endif
      o = o + ln
   enddo
   endsubroutine stb_decompress

   ! private

   pure subroutine match(output, o, dist, ln)
   !< `stb__match`: ln bytes copied from dist bytes back, one at a time (the source may overlap what is written).
   integer(c_int8_t), intent(inout) :: output(:) !< Output.
   integer(int32),    intent(in)    :: o         !< First byte written.
   integer(int32),    intent(in)    :: dist      !< Distance back.
   integer(int32),    intent(in)    :: ln        !< Bytes.
   integer(int32)                   :: k         !< Counter.

   do k = 0_int32, ln - 1_int32
      output(o + k) = output(o - dist + k)
   enddo
   endsubroutine match

   pure function adler32(buf) result(a)
   !< `stb_adler32(1, buf, len)`: the Adler-32 sum, blocks of 5552 bytes between the reductions.
   integer(c_int8_t), intent(in) :: buf(:) !< Bytes.
   integer(int64)                :: a      !< Sum (32 bits).
   integer(int64)                :: s1, s2 !< Its halves.
   integer(int32)                :: k, n, blk, j !< Counters, sizes.

   s1 = 1_int64
   s2 = 0_int64
   n = size(buf, kind=int32)
   k = 1_int32
   blk = mod(n, 5552_int32)
   do while (k <= n)
      do j = k, k + blk - 1_int32
         s1 = s1 + u8(buf(j))
         s2 = s2 + s1
      enddo
      s1 = mod(s1, ADLER_MOD)
      s2 = mod(s2, ADLER_MOD)
      k = k + blk
      blk = 5552_int32
   enddo
   a = ishft(s2, 16) + s1
   endfunction adler32

   pure function in_n(input, i, n) result(v)
   !< n bytes from byte i, big-endian (`stb__in2`, `stb__in3`, `stb__in4`).
   integer(c_int8_t), intent(in) :: input(:) !< Bytes.
   integer(int32),    intent(in) :: i        !< First byte.
   integer(int32),    intent(in) :: n        !< Bytes (1 to 4).
   integer(int64)                :: v        !< Value.
   integer(int32)                :: k        !< Counter.

   v = 0_int64
   do k = 0_int32, n - 1_int32
      v = ishft(v, 8) + u8(input(i + k))
   enddo
   endfunction in_n

   elemental function u8(b) result(v)
   !< A byte's unsigned value.
   integer(c_int8_t), intent(in) :: b !< Byte.
   integer(int64)                :: v !< Value, 0 to 255.

   v = iand(int(b, int64), 255_int64)
   endfunction u8

   elemental function to_byte(v) result(b)
   !< An unsigned value 0 to 255 as a byte's bits.
   integer(int64), intent(in) :: v !< Value.
   integer(c_int8_t)          :: b !< Byte.

   if (v > 127_int64) then
      b = int(v - 256_int64, c_int8_t)
   else
      b = int(v, c_int8_t)
   endif
   endfunction to_byte

   elemental function decode85_byte(c) result(v)
   !< `Decode85Byte`: a base85 character's digit (`c >= '\\' ? c - 36 : c - 35`, as unsigned).
   integer(int32), intent(in) :: c !< Character code.
   integer(int64)             :: v !< Digit.

   if (c >= 92_int32) then
      v = int(c - 36_int32, int64)
   else
      v = int(c - 35_int32, int64)
   endif
   v = iand(v, 4294967295_int64)
   endfunction decode85_byte
endmodule figure_ui_decompress
