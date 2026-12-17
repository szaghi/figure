!< foresight_png, PNG images as base64 data, for raster plots (gnuplot `with image`) in SVG, and PNG files read as data.
module foresight_png
!< foresight_png, PNG images as base64 data, for raster plots (gnuplot `with image`) in SVG, and PNG files read as data.
!<
!< The reader (`png_read`, gnuplot's `binary filetype=png`) decodes every PNG: the zlib inflate of RFC 1951 (puff's
!< method), the five filters, Adam7, all color types and bit depths, into 8-bit RGBA as gnuplot reads it through libgd.
!<
!< The writer (`png_base64`): 8-bit RGBA, no interlace, every row unfiltered, the rows compressed by foresight_deflate:
!< the same bytes for the same image on every compiler (golden tests). CRC-32 as the PNG specification; base64 by
!< BeFoR64.
use befor64, only : b64_encode, b64_init, is_b64_initialized
use foresight_deflate, only : deflate
use penf, only : I1P, I4P, I8P

implicit none
private
public :: png_base64
public :: png_read
public :: inflate

contains
   function png_base64(rgba, effort) result(code)
   !< Base64 of the PNG of the image `rgba(channel, column, row)`: red, green, blue, alpha (0..255) of each pixel,
   !< columns left to right, rows top to bottom; compressed at `effort` (foresight_deflate's, fast when absent).
   integer(I4P), intent(in)           :: rgba(:,:,:) !< Pixels.
   integer(I4P), intent(in), optional :: effort      !< Compression effort.
   character(len=:), allocatable :: code        !< Base64 text.
   integer(I1P), allocatable     :: png(:)      !< File bytes.
   integer(I1P), allocatable     :: raw(:)      !< Rows, each led by its filter byte (0).
   integer(I1P), allocatable     :: zlib(:)     !< zlib stream.
   integer(I4P)                  :: w           !< Width.
   integer(I4P)                  :: h           !< Height.
   integer(I4P)                  :: r           !< Row counter.
   integer(I4P)                  :: p           !< Byte position.

   w = size(rgba, 2, kind=I4P)
   h = size(rgba, 3, kind=I4P)
   allocate(raw(h * (1_I4P + 4_I4P * w)))
   p = 0_I4P
   do r = 1_I4P, h
      raw(p + 1_I4P) = 0_I1P
      raw(p + 2_I4P:p + 1_I4P + 4_I4P * w) = byte(reshape(rgba(:, :, r), [4_I4P * w]))
      p = p + 1_I4P + 4_I4P * w
   enddo
   zlib = deflate(raw, effort)
   png = [byte([137, 80, 78, 71, 13, 10, 26, 10]), &
          chunk('IHDR', [be32(w), be32(h), byte([8, 6, 0, 0, 0])]), chunk('IDAT', zlib), chunk('IEND', [integer(I1P) ::])]
   if (.not. is_b64_initialized) call b64_init
   call b64_encode(n=png, code=code)
   endfunction png_base64

   subroutine png_read(file, rgba, iostat, iomsg)
   !< Read the PNG image `file` into `rgba(channel, column, row)`: red, green, blue, alpha (0..255) of each pixel, columns
   !< left to right, rows top to bottom, as gnuplot 6.0 reads a PNG through libgd: every color type and bit depth, Adam7
   !< interlace, 16-bit samples by their high byte, gray levels below 8 bits scaled to 0..255, alpha a as
   !< 255 - 2*(127 - a/2) (libgd's 7-bit alpha), a transparent palette or gray entry (tRNS) by its alpha, opaque 255.
   !< The chunks' lengths and CRCs, the zlib stream (its codes, its Adler-32) and the image size are checked: a damaged
   !< file is an error (iostat /= 0), never a read out of bounds.
   character(len=*),              intent(in)  :: file      !< PNG file.
   integer(I4P), allocatable,     intent(out) :: rgba(:,:,:) !< Pixels.
   integer(I4P),                  intent(out) :: iostat    !< 0 on success.
   character(len=:), allocatable, intent(out) :: iomsg     !< Error message.
   integer(I1P), allocatable                  :: bytes(:)  !< File bytes.
   integer(I4P), allocatable                  :: b(:)      !< File bytes, 0..255.
   integer(I4P), allocatable                  :: zdata(:)  !< The IDAT chunks joined.
   integer(I4P), allocatable                  :: raw(:)    !< The decompressed scanlines.
   integer(I4P)                               :: plte(3, 0:255) !< Palette.
   integer(I4P)                               :: palpha(0:255)  !< Palette alpha (tRNS).
   integer(I4P)                               :: nplte     !< Palette entries.
   integer(I4P)                               :: w, h      !< Size.
   integer(I4P)                               :: depth     !< Bit depth.
   integer(I4P)                               :: ctype     !< Color type.
   integer(I4P)                               :: interlace !< Interlace method.
   integer(I4P)                               :: channels  !< Samples a pixel.
   integer(I4P)                               :: gray_key  !< The transparent gray level (8-bit), -1 if none.
   integer(I4P)                               :: nz        !< Bytes in zdata.
   integer(I4P)                               :: expect    !< Bytes of the scanlines.
   integer(I4P)                               :: p, length, k, u, nbytes
   character(len=4)                           :: kind      !< Chunk type.
   logical                                    :: seen_ihdr, seen_iend
   integer(I4P), parameter :: SIGNATURE(8) = [137, 80, 78, 71, 13, 10, 26, 10] !< PNG signature.
   integer(I4P), parameter :: A7(4, 7) = reshape([0, 0, 8, 8, 4, 0, 8, 8, 0, 4, 4, 8, 2, 0, 4, 4, 0, 2, 2, 4, &
                                                  1, 0, 2, 2, 0, 1, 1, 2], [4, 7]) !< Adam7 passes: x0, y0, dx, dy.

   iostat = 0_I4P
   iomsg = ''
   open(newunit=u, file=file, access='stream', form='unformatted', action='read', status='old', iostat=iostat)
   if (iostat /= 0_I4P) then
      call bad('cannot open the file')
      return
   endif
   inquire(unit=u, size=nbytes)
   allocate(bytes(max(0_I4P, nbytes)))
   if (nbytes > 0_I4P) read(u, iostat=iostat) bytes
   close(u)
   if (iostat /= 0_I4P) then
      call bad('cannot read the file')
      return
   endif
   b = iand(int(bytes, I4P), 255_I4P)
   deallocate(bytes)
   if (size(b) < 8) then
      call bad('not a PNG file (no signature)')
      return
   endif
   if (any(b(1:8) /= SIGNATURE)) then
      call bad('not a PNG file (bad signature)')
      return
   endif
   ! the chunks
   allocate(zdata(max(16_I4P, size(b, kind=I4P))))
   nz = 0_I4P
   nplte = 0_I4P
   palpha = 255_I4P
   gray_key = -1_I4P
   seen_ihdr = .false.
   seen_iend = .false.
   w = 0_I4P
   h = 0_I4P
   depth = 0_I4P
   ctype = 0_I4P
   interlace = 0_I4P
   p = 9_I4P
   do while (.not. seen_iend)
      if (p + 11_I4P > size(b, kind=I4P)) then
         call bad('truncated (a chunk is cut)')
         return
      endif
      length = be(p)
      if (length < 0_I4P .or. length > size(b, kind=I4P) - p - 11_I4P) then
         call bad('truncated or damaged (a chunk is longer than the file)')
         return
      endif
      kind = achar(b(p + 4)) // achar(b(p + 5)) // achar(b(p + 6)) // achar(b(p + 7))
      if (crc_of(b(p + 4_I4P:p + 7_I4P + length)) /= be(p + 8_I4P + length)) then
         call bad('damaged (a chunk CRC does not match, at byte '//trim(adjustl(itoa(p)))//')')
         return
      endif
      select case (kind)
      case ('IHDR')
         if (length /= 13_I4P .or. seen_ihdr) then
            call bad('bad IHDR chunk')
            return
         endif
         w = be(p + 8_I4P)
         h = be(p + 12_I4P)
         depth = b(p + 16)
         ctype = b(p + 17)
         interlace = b(p + 20)
         seen_ihdr = .true.
         if (w < 1_I4P .or. h < 1_I4P .or. w > 65535_I4P .or. h > 65535_I4P .or. &
             int(w, I8P) * int(h, I8P) > 100000000_I8P) then
            call bad('unsupported image size')
            return
         endif
         if (b(p + 18) /= 0_I4P .or. b(p + 19) /= 0_I4P .or. interlace > 1_I4P) then
            call bad('unknown compression, filter or interlace method')
            return
         endif
         select case (ctype)
         case (0_I4P)
            channels = 1_I4P
            if (all(depth /= [1_I4P, 2_I4P, 4_I4P, 8_I4P, 16_I4P])) call bad('bad bit depth')
         case (3_I4P)
            channels = 1_I4P
            if (all(depth /= [1_I4P, 2_I4P, 4_I4P, 8_I4P])) call bad('bad bit depth')
         case (2_I4P, 4_I4P, 6_I4P)
            channels = merge(3_I4P, merge(2_I4P, 4_I4P, ctype == 4_I4P), ctype == 2_I4P)
            if (all(depth /= [8_I4P, 16_I4P])) call bad('bad bit depth')
         case default
            call bad('bad color type')
         endselect
         if (iostat /= 0_I4P) return
      case ('PLTE')
         if (mod(length, 3_I4P) /= 0_I4P .or. length > 768_I4P .or. length == 0_I4P) then
            call bad('bad PLTE chunk')
            return
         endif
         nplte = length / 3_I4P
         do k = 0_I4P, nplte - 1_I4P
            plte(:, k) = b(p + 8_I4P + 3_I4P * k:p + 10_I4P + 3_I4P * k)
         enddo
      case ('tRNS')
         if (ctype == 3_I4P) then
            do k = 0_I4P, min(length, 256_I4P) - 1_I4P
               palpha(k) = b(p + 8_I4P + k)
            enddo
         elseif (ctype == 0_I4P .and. length >= 2_I4P) then
            ! libgd: the 8-bit level (a 16-bit one by its high byte)
            gray_key = be16(p + 8_I4P)
            if (depth == 16_I4P) gray_key = shiftr(gray_key, 8)
         endif
      case ('IDAT')
         if (nz + length > size(zdata, kind=I4P)) then
            call bad('damaged (image data larger than the file)')
            return
         endif
         zdata(nz + 1_I4P:nz + length) = b(p + 8_I4P:p + 7_I4P + length)
         nz = nz + length
      case ('IEND')
         seen_iend = .true.
      case default
         ! an unknown critical chunk (upper case first letter) cannot be skipped
         if (kind(1:1) >= 'A' .and. kind(1:1) <= 'Z') then
            call bad('unsupported critical chunk '//kind)
            return
         endif
      endselect
      p = p + 12_I4P + length
      if (.not. seen_ihdr) then
         call bad('no IHDR chunk first')
         return
      endif
   enddo
   if (ctype == 3_I4P .and. nplte == 0_I4P) then
      call bad('a palette image without PLTE')
      return
   endif
   ! the scanlines' size, from the header: inflate stops there
   expect = 0_I4P
   if (interlace == 0_I4P) then
      expect = h * (1_I4P + line_bytes(w))
   else
      do k = 1_I4P, 7_I4P
         if (pass_w(k) > 0_I4P .and. pass_h(k) > 0_I4P) expect = expect + pass_h(k) * (1_I4P + line_bytes(pass_w(k)))
      enddo
   endif
   call inflate(zdata(1:nz), expect, raw, iostat, iomsg)
   if (iostat /= 0_I4P) then
      call bad('damaged image data ('//iomsg//')')
      return
   endif
   allocate(rgba(4, w, h))
   if (interlace == 0_I4P) then
      call unfilter_pass(1_I4P, 0_I4P, 0_I4P, 1_I4P, 1_I4P, w, h)
   else
      p = 1_I4P
      do k = 1_I4P, 7_I4P
         if (pass_w(k) > 0_I4P .and. pass_h(k) > 0_I4P) then
            call unfilter_pass(p, A7(1, k), A7(2, k), A7(3, k), A7(4, k), pass_w(k), pass_h(k))
            if (iostat /= 0_I4P) return
            p = p + pass_h(k) * (1_I4P + line_bytes(pass_w(k)))
         endif
      enddo
   endif
   contains
      subroutine bad(why)
      !< The error.
      character(len=*), intent(in) :: why !< Reason.

      iostat = 1_I4P
      iomsg = 'PNG "'//file//'": '//why
      endsubroutine bad

      pure function be(at) result(v)
      !< Big-endian 32-bit integer at byte `at` (lengths below 2**31).
      integer(I4P), intent(in) :: at !< Position.
      integer(I4P)             :: v  !< Value.
      integer(I8P)             :: x  !< Unsigned value.

      x = shiftl(int(b(at), I8P), 24) + shiftl(int(b(at + 1), I8P), 16) + shiftl(int(b(at + 2), I8P), 8) + &
          int(b(at + 3), I8P)
      if (x > 2147483647_I8P) x = x - 4294967296_I8P
      v = int(x, I4P)
      endfunction be

      pure function itoa(v) result(text)
      !< `v` as text.
      integer(I4P), intent(in) :: v    !< Value.
      character(len=12)        :: text !< Text.

      write(text, '(I0)') v
      endfunction itoa

      pure function be16(at) result(v)
      !< Big-endian 16-bit unsigned at byte `at`.
      integer(I4P), intent(in) :: at !< Position.
      integer(I4P)             :: v  !< Value.

      v = b(at) * 256_I4P + b(at + 1)
      endfunction be16

      pure function crc_of(data) result(c)
      !< CRC-32 of the bytes `data` (0..255), as crc32.
      integer(I4P), intent(in) :: data(:) !< Bytes.
      integer(I4P)             :: c       !< CRC.

      c = crc32(int(data - merge(256_I4P, 0_I4P, data > 127_I4P), I1P))
      endfunction crc_of

      pure function line_bytes(n) result(m)
      !< Bytes of a scanline of `n` pixels, without its filter byte.
      integer(I4P), intent(in) :: n !< Pixels.
      integer(I4P)             :: m !< Bytes.

      m = (n * channels * depth + 7_I4P) / 8_I4P
      endfunction line_bytes

      pure function pass_w(k) result(n)
      !< Pixels a row of Adam7 pass `k`.
      integer(I4P), intent(in) :: k !< Pass.
      integer(I4P)             :: n !< Pixels.

      n = 0_I4P
      if (w > A7(1, k)) n = (w - A7(1, k) + A7(3, k) - 1_I4P) / A7(3, k)
      endfunction pass_w

      pure function pass_h(k) result(n)
      !< Rows of Adam7 pass `k`.
      integer(I4P), intent(in) :: k !< Pass.
      integer(I4P)             :: n !< Rows.

      n = 0_I4P
      if (h > A7(2, k)) n = (h - A7(2, k) + A7(4, k) - 1_I4P) / A7(4, k)
      endfunction pass_h

      subroutine unfilter_pass(first, x0, y0, dx, dy, pw, ph)
      !< Reverse the filters of the `ph` scanlines of `pw` pixels from raw(first) and store their pixels at
      !< (x0 + i*dx, y0 + j*dy).
      integer(I4P), intent(in) :: first, x0, y0, dx, dy, pw, ph !< Pass.
      integer(I4P), allocatable :: line(:), prev(:) !< This and the previous scanline, unfiltered.
      integer(I4P)              :: n, bpp, ft, i, j, q, a, c, up, pred, s(4), col, row, sample, ch

      n = line_bytes(pw)
      bpp = max(1_I4P, channels * depth / 8_I4P)
      allocate(line(n), prev(n))
      prev = 0_I4P
      q = first
      do j = 0_I4P, ph - 1_I4P
         ft = raw(q)
         if (ft > 4_I4P) then
            call bad('damaged image data (filter type '//achar(48 + min(ft, 9_I4P))//')')
            return
         endif
         do i = 1_I4P, n
            a = 0_I4P
            c = 0_I4P
            if (i > bpp) then
               a = line(i - bpp)
               c = prev(i - bpp)
            endif
            up = prev(i)
            select case (ft)
            case (0_I4P)
               pred = 0_I4P
            case (1_I4P)
               pred = a
            case (2_I4P)
               pred = up
            case (3_I4P)
               pred = (a + up) / 2_I4P
            case default
               pred = paeth(a, up, c)
            endselect
            line(i) = iand(raw(q + i) + pred, 255_I4P)
         enddo
         ! the pixels of the scanline
         row = y0 + j * dy + 1_I4P
         do i = 0_I4P, pw - 1_I4P
            col = x0 + i * dx + 1_I4P
            do ch = 1_I4P, channels
               sample = sample_at(line, i * channels + ch - 1_I4P)
               s(ch) = sample
            enddo
            rgba(:, col, row) = pixel(s)
         enddo
         prev = line
         q = q + 1_I4P + n
      enddo
      endsubroutine unfilter_pass

      pure function sample_at(line, k) result(v)
      !< Sample `k` (from 0) of an unfiltered scanline, 8-bit: a 16-bit one by its high byte, a smaller one as it is.
      integer(I4P), intent(in) :: line(:) !< Scanline.
      integer(I4P), intent(in) :: k       !< Sample.
      integer(I4P)             :: v       !< Value.
      integer(I4P)             :: bit     !< Its first bit.

      select case (depth)
      case (8_I4P)
         v = line(k + 1_I4P)
      case (16_I4P)
         v = line(2_I4P * k + 1_I4P)
      case default
         bit = k * depth
         v = iand(shiftr(line(bit / 8_I4P + 1_I4P), 8_I4P - depth - mod(bit, 8_I4P)), shiftl(1_I4P, depth) - 1_I4P)
      endselect
      endfunction sample_at

      pure function pixel(s) result(px)
      !< Red, green, blue, alpha of the samples `s` (libgd's rules).
      integer(I4P), intent(in) :: s(4)  !< Samples.
      integer(I4P)             :: px(4) !< Pixel.
      integer(I4P)             :: g     !< Gray level.

      select case (ctype)
      case (0_I4P)
         g = s(1)
         if (depth < 8_I4P) g = 255_I4P * s(1) / (shiftl(1_I4P, depth) - 1_I4P)
         px = [g, g, g, 255_I4P]
         if (g == gray_key) px(4) = 1_I4P
      case (2_I4P)
         px = [s(1), s(2), s(3), 255_I4P]
      case (3_I4P)
         if (s(1) < nplte) then
            px = [plte(:, s(1)), alpha(palpha(s(1)))]
         else
            px = [0_I4P, 0_I4P, 0_I4P, 255_I4P]
         endif
      case (4_I4P)
         px = [s(1), s(1), s(1), alpha(s(2))]
      case default
         px = [s(1), s(2), s(3), alpha(s(4))]
      endselect
      endfunction pixel

      pure function alpha(a) result(v)
      !< gnuplot's alpha of an 8-bit PNG alpha, through libgd's 7 bits.
      integer(I4P), intent(in) :: a !< PNG alpha.
      integer(I4P)             :: v !< Alpha.

      v = 255_I4P - 2_I4P * (127_I4P - a / 2_I4P)
      endfunction alpha

      pure function paeth(a, b2, c) result(p2)
      !< The Paeth predictor.
      integer(I4P), intent(in) :: a, b2, c !< Left, up, up-left.
      integer(I4P)             :: p2       !< Prediction.
      integer(I4P)             :: pa, pb, pc

      pa = abs(b2 - c)
      pb = abs(a - c)
      pc = abs(a + b2 - 2_I4P * c)
      if (pa <= pb .and. pa <= pc) then
         p2 = a
      elseif (pb <= pc) then
         p2 = b2
      else
         p2 = c
      endif
      endfunction paeth
   endsubroutine png_read

   subroutine inflate(z, expect, out, iostat, iomsg)
   !< The zlib stream `z` (bytes 0..255) decompressed into `out`, which must be `expect` bytes (RFC 1950 and 1951: stored,
   !< fixed and dynamic Huffman blocks, the reference decoder puff's method; the Adler-32 checked).
   integer(I4P),                  intent(in)  :: z(:)     !< zlib stream.
   integer(I4P),                  intent(in)  :: expect   !< Bytes expected.
   integer(I4P), allocatable,     intent(out) :: out(:)   !< Data.
   integer(I4P),                  intent(out) :: iostat   !< 0 on success.
   character(len=:), allocatable, intent(out) :: iomsg    !< Error message.
   integer(I4P), parameter :: LBASE(0:28) = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, &
                                             67, 83, 99, 115, 131, 163, 195, 227, 258] !< Length bases.
   integer(I4P), parameter :: LEXT(0:28) = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, &
                                            5, 5, 5, 5, 0] !< Length extra bits.
   integer(I4P), parameter :: DBASE(0:29) = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, &
                                             769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577] !< Distance
                                                                                                                 !< bases.
   integer(I4P), parameter :: DEXT(0:29) = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, &
                                            11, 11, 12, 12, 13, 13] !< Distance extra bits.
   integer(I4P), parameter :: ORDER(19) = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15] !< Code
                                                                                                           !< length order.
   integer(I4P) :: pos     !< Next byte of z.
   integer(I4P) :: bitbuf  !< Bits not yet used.
   integer(I4P) :: bitcnt  !< Their count.
   integer(I4P) :: n       !< Bytes out.
   integer(I4P) :: final, btype, k, len, dist, sym, nlen, ndist, ncode, i, a1, a2
   integer(I4P) :: lcount(0:15), lsym(0:287), dcount(0:15), dsym(0:29) !< Literal/length and distance codes.
   integer(I4P) :: lengths(0:319) !< Code lengths.
   logical      :: err     !< An error found.

   iostat = 0_I4P
   iomsg = ''
   allocate(out(max(1_I4P, expect)))
   n = 0_I4P
   err = .false.
   if (size(z) < 6) then
      call fail_z('stream too short')
      return
   endif
   if (iand(z(1), 15_I4P) /= 8_I4P .or. mod(z(1) * 256_I4P + z(2), 31_I4P) /= 0_I4P .or. btest(z(2), 5)) then
      call fail_z('bad zlib header')
      return
   endif
   pos = 3_I4P
   bitbuf = 0_I4P
   bitcnt = 0_I4P
   do
      final = bits(1_I4P)
      btype = bits(2_I4P)
      if (err) return
      select case (btype)
      case (0_I4P)
         ! stored: aligned to a byte, LEN and NLEN
         bitbuf = 0_I4P
         bitcnt = 0_I4P
         if (pos + 3_I4P > size(z, kind=I4P)) then
            call fail_z('stored block cut')
            return
         endif
         len = z(pos) + 256_I4P * z(pos + 1)
         if (len /= ieor(z(pos + 2) + 256_I4P * z(pos + 3), 65535_I4P)) then
            call fail_z('stored block length')
            return
         endif
         pos = pos + 4_I4P
         if (pos + len - 1_I4P > size(z, kind=I4P) .or. n + len > expect) then
            call fail_z('stored block too long')
            return
         endif
         out(n + 1_I4P:n + len) = z(pos:pos + len - 1_I4P)
         n = n + len
         pos = pos + len
      case (1_I4P)
         ! fixed codes
         lengths(0:143) = 8_I4P
         lengths(144:255) = 9_I4P
         lengths(256:279) = 7_I4P
         lengths(280:287) = 8_I4P
         call build(lengths(0:287), lcount, lsym)
         lengths(0:29) = 5_I4P
         call build(lengths(0:29), dcount, dsym)
         call codes
      case (2_I4P)
         ! dynamic codes
         nlen = bits(5_I4P) + 257_I4P
         ndist = bits(5_I4P) + 1_I4P
         ncode = bits(4_I4P) + 4_I4P
         if (err) return
         if (nlen > 286_I4P .or. ndist > 30_I4P) then
            call fail_z('bad code counts')
            return
         endif
         lengths(0:18) = 0_I4P
         do k = 1_I4P, ncode
            lengths(ORDER(k)) = bits(3_I4P)
         enddo
         if (err) return
         call build(lengths(0:18), lcount, lsym)
         i = 0_I4P
         do while (i < nlen + ndist)
            sym = decode(lcount, lsym)
            if (err) return
            if (sym < 16_I4P) then
               lengths(i) = sym
               i = i + 1_I4P
            else
               len = 0_I4P
               if (sym == 16_I4P) then
                  if (i == 0_I4P) then
                     call fail_z('repeat with no first length')
                     return
                  endif
                  len = lengths(i - 1_I4P)
                  k = 3_I4P + bits(2_I4P)
               elseif (sym == 17_I4P) then
                  k = 3_I4P + bits(3_I4P)
               else
                  k = 11_I4P + bits(7_I4P)
               endif
               if (err) return
               if (i + k > nlen + ndist) then
                  call fail_z('too many lengths')
                  return
               endif
               lengths(i:i + k - 1_I4P) = len
               i = i + k
            endif
         enddo
         if (lengths(256) == 0_I4P) then
            call fail_z('no end-of-block code')
            return
         endif
         call build(lengths(0:nlen - 1_I4P), lcount, lsym)
         call build(lengths(nlen:nlen + ndist - 1_I4P), dcount, dsym)
         call codes
      case default
         call fail_z('bad block type')
         return
      endselect
      if (err) return
      if (final == 1_I4P) exit
   enddo
   if (n /= expect) then
      call fail_z('wrong size of the image data')
      return
   endif
   ! Adler-32, from the next byte boundary
   if (pos + 3_I4P > size(z, kind=I4P)) then
      call fail_z('no Adler-32')
      return
   endif
   a1 = 1_I4P
   a2 = 0_I4P
   do k = 1_I4P, n
      a1 = mod(a1 + out(k), 65521_I4P)
      a2 = mod(a2 + a1, 65521_I4P)
   enddo
   if (z(pos) /= shiftr(a2, 8) .or. z(pos + 1) /= iand(a2, 255_I4P) .or. z(pos + 2) /= shiftr(a1, 8) .or. &
       z(pos + 3) /= iand(a1, 255_I4P)) call fail_z('Adler-32 mismatch')
   contains
      subroutine fail_z(why)
      !< The error.
      character(len=*), intent(in) :: why !< Reason.

      iostat = 1_I4P
      iomsg = why
      err = .true.
      endsubroutine fail_z

      function bits(need) result(v)
      !< The next `need` bits, least significant first.
      integer(I4P), intent(in) :: need !< Bits.
      integer(I4P)             :: v    !< Value.

      v = 0_I4P
      do while (bitcnt < need)
         if (pos > size(z, kind=I4P)) then
            call fail_z('stream cut')
            return
         endif
         bitbuf = ior(bitbuf, shiftl(z(pos), bitcnt))
         pos = pos + 1_I4P
         bitcnt = bitcnt + 8_I4P
      enddo
      v = iand(bitbuf, shiftl(1_I4P, need) - 1_I4P)
      bitbuf = shiftr(bitbuf, need)
      bitcnt = bitcnt - need
      endfunction bits

      subroutine build(lens, count, symbol)
      !< Canonical Huffman code of the code lengths `lens`: codes per length and symbols in code order.
      integer(I4P), intent(in)  :: lens(0:) !< Lengths.
      integer(I4P), intent(out) :: count(0:15) !< Codes of each length.
      integer(I4P), intent(out) :: symbol(0:)  !< Symbols.
      integer(I4P)              :: offs(0:15)  !< First symbol of each length.
      integer(I4P)              :: s, l        !< Counters.

      count = 0_I4P
      symbol = 0_I4P
      do s = 0_I4P, size(lens, kind=I4P) - 1_I4P
         if (lens(s) < 0_I4P .or. lens(s) > 15_I4P) then
            call fail_z('bad code length')
            return
         endif
         count(lens(s)) = count(lens(s)) + 1_I4P
      enddo
      offs(1) = 0_I4P
      do l = 1_I4P, 14_I4P
         offs(l + 1_I4P) = offs(l) + count(l)
      enddo
      do s = 0_I4P, size(lens, kind=I4P) - 1_I4P
         if (lens(s) /= 0_I4P) then
            symbol(offs(lens(s))) = s
            offs(lens(s)) = offs(lens(s)) + 1_I4P
         endif
      enddo
      endsubroutine build

      function decode(count, symbol) result(s)
      !< A symbol of the code (count, symbol), bit by bit (puff's decode).
      integer(I4P), intent(in) :: count(0:15) !< Codes of each length.
      integer(I4P), intent(in) :: symbol(0:)  !< Symbols.
      integer(I4P)             :: s           !< Symbol, -1 on error.
      integer(I4P)             :: code, first, index, l

      code = 0_I4P
      first = 0_I4P
      index = 0_I4P
      s = -1_I4P
      do l = 1_I4P, 15_I4P
         code = ior(code, bits(1_I4P))
         if (err) return
         if (code - count(l) < first) then
            if (index + (code - first) > ubound(symbol, 1)) exit
            s = symbol(index + (code - first))
            return
         endif
         index = index + count(l)
         first = shiftl(first + count(l), 1)
         code = shiftl(code, 1)
      enddo
      call fail_z('bad code')
      endfunction decode

      subroutine codes
      !< The symbols of a Huffman block, up to its end.
      integer(I4P) :: s2, lsym2, d2 !< Symbols.

      do
         s2 = decode(lcount, lsym)
         if (err) return
         if (s2 < 256_I4P) then
            if (n >= expect) then
               call fail_z('more data than the image')
               return
            endif
            n = n + 1_I4P
            out(n) = s2
         elseif (s2 == 256_I4P) then
            return
         else
            lsym2 = s2 - 257_I4P
            if (lsym2 > 28_I4P) then
               call fail_z('bad length symbol')
               return
            endif
            len = LBASE(lsym2) + bits(LEXT(lsym2))
            d2 = decode(dcount, dsym)
            if (err) return
            if (d2 > 29_I4P) then
               call fail_z('bad distance symbol')
               return
            endif
            dist = DBASE(d2) + bits(DEXT(d2))
            if (err) return
            if (dist > n) then
               call fail_z('distance too far back')
               return
            endif
            if (n + len > expect) then
               call fail_z('more data than the image')
               return
            endif
            do k = 1_I4P, len
               out(n + k) = out(n + k - dist)
            enddo
            n = n + len
         endif
      enddo
      endsubroutine codes
   endsubroutine inflate

   ! private procedures
   pure function chunk(kind, data) result(bytes)
   !< PNG chunk: length, type, data, CRC-32 of type and data.
   character(len=4), intent(in) :: kind     !< Chunk type.
   integer(I1P),     intent(in) :: data(:)  !< Chunk data.
   integer(I1P), allocatable    :: bytes(:) !< Chunk bytes.
   integer(I1P)                 :: tag(4)   !< Type bytes.
   integer(I4P)                 :: k        !< Counter.

   do k = 1_I4P, 4_I4P
      tag(k) = byte(iachar(kind(k:k)))
   enddo
   bytes = [be32(size(data, kind=I4P)), tag, data, be32(crc32([tag, data]))]
   endfunction chunk

   pure function crc32(data) result(crc)
   !< CRC-32 (ISO 3309, as PNG) of `data`, as a signed 32-bit integer.
   integer(I1P), intent(in) :: data(:) !< Data.
   integer(I4P)             :: crc     !< CRC.
   integer(I8P)             :: c       !< Running CRC, unsigned 32 bits.
   integer(I4P)             :: i       !< Byte counter.
   integer(I4P)             :: k       !< Bit counter.

   c = int(z'FFFFFFFF', I8P)
   do i = 1_I4P, size(data, kind=I4P)
      c = ieor(c, iand(int(data(i), I8P), 255_I8P))
      do k = 1_I4P, 8_I4P
         if (btest(c, 0)) then
            c = ieor(shiftr(c, 1), int(z'EDB88320', I8P))
         else
            c = shiftr(c, 1)
         endif
      enddo
   enddo
   c = ieor(c, int(z'FFFFFFFF', I8P))
   crc = int(c - merge(4294967296_I8P, 0_I8P, c > 2147483647_I8P), I4P)
   endfunction crc32

   pure function be32(v) result(bytes)
   !< Big-endian bytes of the 32-bit integer `v` (two's complement).
   integer(I4P), intent(in) :: v        !< Value.
   integer(I1P)             :: bytes(4) !< Bytes.
   integer(I8P)             :: u        !< Unsigned value.

   u = int(v, I8P)
   if (u < 0_I8P) u = u + 4294967296_I8P
   bytes = byte([int(shiftr(u, 24)), int(iand(shiftr(u, 16), 255_I8P)), int(iand(shiftr(u, 8), 255_I8P)), &
                 int(iand(u, 255_I8P))])
   endfunction be32

   elemental function byte(v) result(b)
   !< Byte of the unsigned value `v` (0..255), stored two's complement.
   integer(I4P), intent(in) :: v !< Value.
   integer(I1P)             :: b !< Byte.

   b = int(v - merge(256, 0, v > 127), I1P)
   endfunction byte
endmodule foresight_png
