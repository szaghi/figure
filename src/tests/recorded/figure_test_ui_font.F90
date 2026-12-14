!< figure_test_ui_font, the Fortran core's font atlas and text, recorded.
program figure_test_ui_font
!< figure_test_ui_font, the Fortran core's font atlas and text, recorded.
!<
!< szaghi/figure#15 P17, P27 (K12): implementation B's font atlas and text (figure_ui_atlas, figure_ui_font over
!< stb_truetype), checked against the values recorded from B where it equalled Dear ImGui's running atlas
!< (figure_test_expect, src/tests/data/sbs). The headless application holds FIGURE's three text fonts (IBM Plex Sans
!< with the Lucide icons and Noto Sans Math merged, IBM Plex Mono likewise, Dear ImGui's ProggyClean likewise: the font
!< registry's `get_font`); the test's atlas is given the same sources (their bytes, checked equal to third_party/fonts,
!< and their configurations), but ProggyClean, which it loads itself from its own embedded copy
!< (`atlas_add_font_default_bitmap` with the registry's template). Checked, bit for bit:
!<
!< 0. the embedded font: the bytes figure_ui_decompress unpacks (their size and a digest), every field of its source's
!<    configuration; the compressed bytes written as base85 (`encode85`) and decoded back (`decode85`) are the same, and
!<    `atlas_add_font_compressed_base85` unpacks that text to the recorded bytes; a stream with a byte changed is
!<    refused (the Adler-32 check);
!< 1. each font's fallback and ellipsis code points;
!< 2. at sizes 13 to 130 (oversampling on and off, the advance-only layout from 128): each bake's size, density, ascent
!<    and descent, and for ASCII, tab, Latin-1, the code points FIGURE's docs use, icons, and missing ones (the
!<    fallback): each glyph's code point, source and visibility, its advance and box, its rectangle's size and its
!<    pixels (digests per bake);
!< 3. the white pixels and cursors, the lines' and the corners' pictures (digests of every byte, their rectangles'
!<    sizes), their texture coordinates in texels from their rectangles, the lines' 1 / width;
!< 4. `text_size` for a few hundred strings (words, punctuation, blanks, tabs, new lines, non-ASCII, missing and invalid
!<    UTF-8), unwrapped and wrapped at several widths, stopped at a width (the byte reached too): a digest per font and
!<    size;
!< 5. `text_add` for those strings at several positions, colours, wrap widths, clip rectangles and fine clip rectangles,
!<    and a 12000-byte text: the numbers of vertices and indices, the indices (relative to the first vertex), every
!<    position, texture coordinate and colour (a digest per font, size and pass);
!< 6. the texture handed out (`atlas_texture`) is the atlas' pixels, and the same through its reference
!<    (`atlas_texture_from_ref`);
!< 7. B alone: a glyph draws the same pixels, to one level, wherever its atlas packed it (`check_placement`): both
!<    atlases pad a rectangle on its right and bottom only, so a glyph at the left column or the top row has no
!<    padding texel there, and the renderers sample the atlas with a transparent border past its edges
!<    (figure_render's `border`), which stands for that padding.
!< The digests are two 31-bit polynomial checksums of the values' bits (`dig_*`), one 62-bit integer.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int8_t, c_int16_t, c_int32_t, c_long_long, c_loc, c_associated
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use figure, only : app_object
use figure_core_state, only : cs_ctx
use figure_drawlist, only : draw_list, draw_vert, dl_reset
use figure_render, only : render_texture, render_frame, RENDER_DRAW
use figure_render_cpu, only : cpu_renderer
use figure_test_expect, only : expect, expect_done
use figure_ui_atlas, only : font_atlas, font_config, atlas_init, atlas_add_font, atlas_new_frame, atlas_baked, &
                            atlas_set_density, atlas_find_glyph, atlas_rect, atlas_texture, RECT_INVALID, &
                            atlas_add_font_default_bitmap, atlas_add_font_compressed_base85, atlas_bind_refs, &
                            atlas_texture_from_ref, atlas_destroy
use figure_ui_decompress, only : decode85_size, decode85, encode85_size, encode85, stb_decompress_length, &
                                 stb_decompress
use figure_ui_proggy, only : PROGGY_CLEAN_COMPRESSED, PROGGY_CLEAN_COMPRESSED_SIZE, PROGGY_CLEAN_TTF_SIZE
use figure_ui_font, only : text_size, text_add, TEXT_NO_PIXEL_SNAP
use figure_ui_render, only : ui_texture_of
use figure_cimgui_enums, only : ImDrawFlags_AAFill, ImDrawFlags_AALines, ImDrawFlags_UseTexForRoundCorners, &
                                ImDrawFlags_UseVtxOffset, ImDrawFlags_AllowTexForRoundCorners_

implicit none

integer(int32), parameter :: W = 800_int32        !< Display width [pixels].
integer(int32), parameter :: H = 600_int32        !< Display height [pixels].
integer(int32), parameter :: NFONT = 3_int32      !< Fonts.
integer(int32), parameter :: NSTR = 320_int32     !< Strings.
integer(int32), parameter :: NVOC = 52_int32      !< Words of the vocabulary.
integer(int32), parameter :: NSWEEP = 8_int32     !< Wrap widths swept per string.
integer(int32), parameter :: SLEN = 700_int32     !< Room per string [bytes].
integer(int32), parameter :: LONG_LEN = 12000_int32 !< The long text [bytes].
character(len=*), parameter :: FONT_NAMES(NFONT) = [character(len=15) :: 'IBM Plex Sans', 'IBM Plex Mono', &
                                                                          'ProggyClean.ttf'] !< Dear ImGui's names.
real(c_float),  parameter :: GLYPH_SIZES(7) = [13.0_c_float, 15.0_c_float, 16.0_c_float, 19.6_c_float, 24.0_c_float, &
                                               37.0_c_float, 130.0_c_float] !< Sizes of the glyph checks.
real(c_float),  parameter :: SIZE_SIZES(4) = [15.0_c_float, 13.0_c_float, 20.0_c_float, 130.0_c_float] !< Text sizes'.
real(c_float),  parameter :: RENDER_SIZES(2) = [15.0_c_float, 21.0_c_float] !< Drawn texts' sizes.
integer(int32), parameter :: PLACE_W = 64_int32     !< Picture width of the placement check [pixels].
integer(int32), parameter :: PLACE_H = 64_int32     !< ... height.
real(c_float),  parameter :: PLACE_SIZE = 24.0_c_float !< Glyph size of the placement check [pixels].
real(c_float),  parameter :: WRAPS(5) = [0.0_c_float, 37.5_c_float, 120.0_c_float, 213.25_c_float, 400.0_c_float] !< Wraps.
integer(c_int), parameter :: WINDOW_DL_FLAGS = ior(ior(ior(ImDrawFlags_AAFill, ImDrawFlags_AALines), &
                                               ior(ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_)), &
                                               ImDrawFlags_UseVtxOffset) !< The flags of the window's draw list the texts
                                                                         !< were drawn into when recorded.
integer(int64), parameter :: DIG_P = 2147483647_int64 !< The digests' modulus (a prime, 2**31 - 1).
type(app_object)          :: app                    !< Application (the fonts).
type(font_atlas), target  :: at                     !< The test's atlas.
type(draw_list)           :: dl                     !< The test's draw list.
type(draw_list), target   :: edl                    !< The draw list of the placement check (its pictures read it).
integer(int32)            :: afont(NFONT)           !< The application's fonts (its context's atlas).
integer(int32)            :: bfont(NFONT)           !< The test atlas' fonts.
character(len=SLEN), target :: strs(NSTR)           !< Strings.
integer(int32)            :: slens(NSTR)            !< Their lengths [bytes].
character(len=LONG_LEN), target :: long_text        !< The long text.
integer(int32)            :: cps(400)               !< Code points checked.
character(len=40)         :: voc(NVOC)              !< The strings' vocabulary.
integer(int32)            :: vl(NVOC)               !< Its words' lengths.
integer(int32)            :: ncp                    !< ...
integer(int64)            :: nfail                  !< Failures of the test's own.
integer(int64)            :: nglyph, nsize, nvtx, ntext !< Checks made.
integer(int64)            :: dh(2)                  !< A digest being made.
integer(int32)            :: i, k, f                !< Counters.
logical                   :: ok_e                   !< The recorded checks passed.

nfail = 0_int64
nglyph = 0_int64
nsize = 0_int64
nvtx = 0_int64
ntext = 0_int64
call make_code_points()
call make_strings()
call app%init_headless(W, H)
call app%set_font('plex-mono')
call app%set_font('proggy')
call app%set_font('plex-sans', 15.0_real64)
if (.not. app%next_frame()) error stop 'figure_test_ui_font: next_frame returned false headless'
call begin_frame()
call find_fonts()
call build_fortran_atlas()
call check_base85()
! 1-2: glyphs
do f = 1_int32, NFONT
   do k = 1_int32, size(GLYPH_SIZES, kind=int32)
      if (f > 1_int32 .and. GLYPH_SIZES(k) > 40.0_c_float) cycle
      call begin_frame()
      call check_glyphs(f, GLYPH_SIZES(k))
   enddo
enddo
! 3: the atlas' own pictures
call begin_frame()
call check_pictures()
! 4: text sizes
do f = 1_int32, NFONT
   call begin_frame()
   do k = 1_int32, size(SIZE_SIZES, kind=int32)
      call check_sizes(f, SIZE_SIZES(k))
   enddo
enddo
! 5: text drawn
do f = 1_int32, NFONT
   do k = 1_int32, size(RENDER_SIZES, kind=int32)
      call begin_frame()
      call check_render(f, RENDER_SIZES(k), k)
   enddo
enddo
call begin_frame()
call check_long()
! 6: the texture handed out
call check_texture()
! 7: a glyph drawn the same wherever it is packed
call check_placement()
write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_font: strings, bytes ', sum(int(slens, int64)), ', checksum ', &
   strings_checksum()
call expect('strings: checksum', strings_checksum())
write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_font: glyphs ', nglyph, ', sizes ', nsize, &
   ', texts drawn ', ntext, ', vertices ', nvtx
call app%destroy()
i = 0_int32
call expect_done(ok_e)
if (nfail > 0_int64 .or. .not. ok_e) then
   write(output_unit, '(A,I0,A)') 'figure_test_ui_font: ', nfail, ' failures of its own'
   error stop 1
endif
write(output_unit, '(A)') 'figure_test_ui_font: passed'

contains
   subroutine begin_frame()
   !< A new frame of the test's atlas (as each of Dear ImGui's frames began one when the values were recorded).

   call atlas_new_frame(at)
   endsubroutine begin_frame

   subroutine fail(msg)
   !< A failure of the test's own (the first 60 printed).
   character(len=*), intent(in) :: msg !< What failed.

   nfail = nfail + 1_int64
   if (nfail <= 60_int64) write(output_unit, '(A)') 'FAIL: '//msg
   endsubroutine fail

   ! digests

   subroutine dig_init(h)
   !< A digest started.
   integer(int64), intent(out) :: h(2) !< Digest.

   h = [1_int64, 7_int64]
   endsubroutine dig_init

   subroutine dig_i(h, v)
   !< An integer's bits into a digest (its two 16-bit halves).
   integer(int64), intent(inout) :: h(2) !< Digest.
   integer(int32), intent(in)    :: v    !< Value.
   integer(int64)                :: lo, hi !< Halves.

   lo = int(iand(v, 65535_int32), int64)
   hi = int(iand(ishft(v, -16), 65535_int32), int64)
   h(1) = mod(h(1) * 65599_int64 + lo + 1_int64, DIG_P)
   h(1) = mod(h(1) * 65599_int64 + hi + 1_int64, DIG_P)
   h(2) = mod(h(2) * 131_int64 + lo + 3_int64, DIG_P)
   h(2) = mod(h(2) * 131_int64 + hi + 3_int64, DIG_P)
   endsubroutine dig_i

   subroutine dig_r(h, x)
   !< A float's bits into a digest.
   integer(int64), intent(inout) :: h(2) !< Digest.
   real(c_float),  intent(in)    :: x    !< Value.

   call dig_i(h, transfer(x, 0_int32))
   endsubroutine dig_r

   subroutine dig_l(h, b)
   !< A logical into a digest.
   integer(int64), intent(inout) :: h(2) !< Digest.
   logical,        intent(in)    :: b    !< Value.

   call dig_i(h, merge(1_int32, 0_int32, b))
   endsubroutine dig_l

   function dig_value(h) result(v)
   !< A digest as one integer.
   integer(int64), intent(in) :: h(2) !< Digest.
   integer(int64)             :: v    !< Value.

   v = h(1) * 2147483648_int64 + h(2)
   endfunction dig_value

   function bytes_digest(b) result(v)
   !< A digest of bytes.
   integer(c_int8_t), intent(in) :: b(:) !< Bytes.
   integer(int64)                :: v    !< Digest.
   integer(int64)                :: h(2) !< Digest being made.
   integer(int32)                :: j    !< Counter.

   call dig_init(h)
   do j = 1_int32, size(b, kind=int32)
      call dig_i(h, int(b(j), int32))
   enddo
   v = dig_value(h)
   endfunction bytes_digest

   subroutine dig_block(h, bx, by, bw, bh)
   !< A block of the test atlas' texture (every channel) into a digest.
   integer(int64), intent(inout) :: h(2) !< Digest.
   integer(int32), intent(in)    :: bx, by, bw, bh !< Origin, size.
   integer(int32)                :: ii, jj, ch !< Counters.

   do jj = 0_int32, bh - 1_int32
      do ii = 0_int32, bw - 1_int32
         do ch = 0_int32, at%bpp - 1_int32
            call dig_i(h, fortran_pixel(bx + ii, by + jj, ch))
         enddo
      enddo
   enddo
   endsubroutine dig_block

   function utf8(cp) result(s)
   !< A code point's UTF-8 bytes. Built in a fixed buffer: nvfortran (25.11 to 26.9) gives a deferred-length result
   !< assigned `char(i)` or `s//char(i)` (i not a constant) the length i, not 1.
   integer(int32), intent(in)    :: cp  !< Code point.
   character(len=:), allocatable :: s   !< Bytes.
   character(len=4)              :: buf !< Bytes, built.
   integer(int32)                :: n   !< Their number.

   if (cp < 128_int32) then
      n = 1_int32
      buf(1:1) = achar(cp)
   elseif (cp < 2048_int32) then
      n = 2_int32
      buf(1:1) = char(192_int32 + ishft(cp, -6))
      buf(2:2) = char(128_int32 + iand(cp, 63_int32))
   elseif (cp < 65536_int32) then
      n = 3_int32
      buf(1:1) = char(224_int32 + ishft(cp, -12))
      buf(2:2) = char(128_int32 + iand(ishft(cp, -6), 63_int32))
      buf(3:3) = char(128_int32 + iand(cp, 63_int32))
   else
      n = 4_int32
      buf(1:1) = char(240_int32 + ishft(cp, -18))
      buf(2:2) = char(128_int32 + iand(ishft(cp, -12), 63_int32))
      buf(3:3) = char(128_int32 + iand(ishft(cp, -6), 63_int32))
      buf(4:4) = char(128_int32 + iand(cp, 63_int32))
   endif
   s = buf(1:n)
   endfunction utf8

   subroutine make_code_points()
   !< The code points checked: tab, ASCII, Latin-1, those of FIGURE's docs, icons, the ellipses, missing ones.
   integer(int32), parameter :: EXTRA(*) = [int(z'2192'), int(z'2014'), int(z'00B2'), int(z'00D7'), int(z'00B0'), &
      int(z'2013'), int(z'2207'), int(z'2076'), int(z'2077'), int(z'00B1'), int(z'00A7'), int(z'00B5'), int(z'03C1'), &
      int(z'00B7'), int(z'207B'), int(z'2074'), int(z'2078'), int(z'221E'), int(z'2264'), int(z'03C3'), int(z'2075'), &
      int(z'0394'), int(z'2248'), int(z'221A'), int(z'2070'), int(z'00B9'), int(z'00B3'), int(z'2082'), int(z'03C6'), &
      int(z'221B'), int(z'2202'), int(z'2265'), int(z'2211'), int(z'222B'), int(z'2079'), int(z'2080'), int(z'03AC'), &
      int(z'2026'), int(z'0141'), int(z'03A3'), int(z'03C2'), int(z'0085'), int(z'FFFD'), int(z'E038'), int(z'E0D7'), &
      int(z'E13C'), int(z'E14D'), int(z'E1B2'), int(z'4E2D'), int(z'0E01'), int(z'AC00'), int(z'05D0'), int(z'FFFF'), &
      int(z'2190'), int(z'21D2'), int(z'2260'), int(z'03B1'), int(z'03B2'), int(z'03C0'), int(z'03A9'), int(z'20AC'), &
      int(z'201C'), int(z'201D'), int(z'2018'), int(z'2019'), int(z'2022'), int(z'FF0E'), int(z'3000'), int(z'0000')]
   integer(int32) :: c !< Code point.

   ncp = 0_int32
   ncp = ncp + 1_int32
   cps(ncp) = 9_int32
   do c = 32_int32, 126_int32
      ncp = ncp + 1_int32
      cps(ncp) = c
   enddo
   do c = 160_int32, 255_int32
      ncp = ncp + 1_int32
      cps(ncp) = c
   enddo
   do c = 1_int32, size(EXTRA, kind=int32)
      ncp = ncp + 1_int32
      cps(ncp) = EXTRA(c)
   enddo
   endsubroutine make_code_points

   function lcg(state, n) result(r)
   !< A pseudo-random integer in [0, n): Park-Miller (minimal standard), state in [1, 2**31 - 2]. The product stays below
   !< 2**47, so no integer overflows and every compiler draws the same sequence.
   integer(int64), intent(inout) :: state !< Generator state.
   integer(int32), intent(in)    :: n     !< Range.
   integer(int32)                :: r     !< Value.

   state = mod(state * 48271_int64, 2147483647_int64)
   r = int(mod(state, int(n, int64)), int32)
   endfunction lcg

   subroutine make_strings()
   !< The strings: words of a vocabulary (ASCII, accented, math, icons, missing, broken UTF-8) and separators.
   character(len=8)  :: sep(12)    !< Separators.
   integer(int32)    :: sl(12)     !< Their lengths.
   integer(int64)    :: st         !< Generator.
   integer(int32)    :: s, n, t, j !< Counters.
   integer(int32)    :: r          !< A draw.
   character(len=:), allocatable :: w !< A word.

   call add_word(1, 'the')
   call add_word(2, 'quick')
   call add_word(3, 'brown')
   call add_word(4, 'fox')
   call add_word(5, 'jumps')
   call add_word(6, 'over')
   call add_word(7, 'lazy')
   call add_word(8, 'dog')
   call add_word(9, 'Plot')
   call add_word(10, 'FIGURE')
   call add_word(11, 'x_1')
   call add_word(12, 'sin(x)')
   call add_word(13, '3.14')
   call add_word(14, 'e.g.')
   call add_word(15, 'r'//utf8(233)//'sum'//utf8(233))
   call add_word(16, 'na'//utf8(239)//'ve')
   call add_word(17, 'Stra'//utf8(223)//'e')
   call add_word(18, utf8(241)//'and'//utf8(250))
   call add_word(19, utf8(int(z'03B1'))//'+'//utf8(int(z'03B2')))
   call add_word(20, utf8(int(z'0394'))//'t')
   call add_word(21, utf8(int(z'2207'))//utf8(183)//'u')
   call add_word(22, 'x'//utf8(178))
   call add_word(23, '10'//utf8(int(z'207B'))//utf8(179))
   call add_word(24, utf8(177)//'0.5')
   call add_word(25, utf8(int(z'2264'))//utf8(int(z'2248'))//utf8(int(z'221E')))
   call add_word(26, utf8(int(z'2192'))//utf8(int(z'2014'))//utf8(int(z'2026')))
   call add_word(27, utf8(int(z'E13C'))//' Run')
   call add_word(28, utf8(int(z'E0D7'))//utf8(int(z'E14D')))
   call add_word(29, utf8(int(z'03BC'))//'s')
   call add_word(30, utf8(int(z'4E2D'))//utf8(int(z'6587')))
   call add_word(31, utf8(int(z'0E01')))
   call add_word(32, utf8(int(z'1D465'))//'='//utf8(int(z'1D6FC')))
   call add_word(33, 'bad'//char(255)//'byte')
   call add_word(34, 'lone'//char(128)//char(191))
   call add_word(35, 'cut'//char(226)//char(130))
   call add_word(36, '"quoted"')
   call add_word(37, '(a,b)')
   call add_word(38, 'end.')
   call add_word(39, 'Hello,world')
   call add_word(40, 'wrap!next')
   call add_word(41, '...')
   call add_word(42, 'Supercalifragilisticexpialidocious')
   call add_word(43, 'v1.2.3')
   call add_word(44, utf8(int(z'3001'))//utf8(int(z'3000'))//utf8(int(z'3002')))
   call add_word(45, 'WWWWW')
   call add_word(46, 'iiiii')
   call add_word(47, utf8(int(z'2026')))
   call add_word(48, utf8(int(z'0085'))//'.')
   call add_word(49, '1.5,2.5;3!4?5')
   call add_word(50, 'a.b.c.d.e.f')
   call add_word(51, 'x=1.0e-3.')
   call add_word(52, '"a"1,"b"2')
   sep = ''
   sep(1) = ' '
   sep(2) = '  '
   sep(3) = achar(9)
   sep(4) = achar(10)
   sep(5) = ', '
   sep(6) = '. '
   sep(7) = '!'
   sep(8) = '?'
   sep(9) = ';'
   sep(10) = achar(13)//achar(10)
   sep(11) = ' '//achar(10)//' '
   sep(12) = ''
   sl = [1, 2, 1, 1, 2, 2, 1, 1, 1, 2, 3, 0]
   st = 20261128_int64
   do s = 1_int32, NSTR
      strs(s) = ''
      slens(s) = 0_int32
      n = lcg(st, 26_int32)
      if (s <= 8_int32) n = s - 1_int32
      do t = 1_int32, n
         j = lcg(st, NVOC) + 1_int32
         call append(s, voc(j)(1:vl(j)))
         j = lcg(st, 12_int32) + 1_int32
         r = lcg(st, 3_int32) ! drawn always: whether an operand of .or. is evaluated is the compiler's choice
         if (j <= 6_int32 .or. r == 0_int32) call append(s, sep(j)(1:sl(j)))
      enddo
   enddo
   strs(1) = ''
   slens(1) = 0_int32
   strs(2)(1:1) = ' '
   slens(2) = 1_int32
   strs(3)(1:1) = achar(10)
   slens(3) = 1_int32
   strs(4)(1:3) = 'a'//achar(10)//achar(10)
   slens(4) = 3_int32
   strs(5) = 'ab 1.5,2.5;3!4?5 1.5,2.5;3!4?5 cd'
   slens(5) = len_trim(strs(5), int32)
   strs(6) = 'Hello,world. 3.14 e.g. "a"b x.y'//utf8(int(z'3001'))//'z'//utf8(int(z'300F'))//'w'//utf8(int(z'3000'))//'v'
   slens(6) = len_trim(strs(6), int32)
   do s = 1_int32, LONG_LEN
      t = mod(s * 7_int32, 53_int32)
      if (t == 0_int32) then
         long_text(s:s) = achar(10)
      elseif (t < 6_int32) then
         long_text(s:s) = ' '
      else
         long_text(s:s) = achar(97_int32 + mod(t, 26_int32))
      endif
   enddo
   w = ''
   endsubroutine make_strings

   function strings_checksum() result(h)
   !< A checksum of the strings' bytes (the same on every compiler, or the inputs differ): no integer overflows.
   integer(int64) :: h    !< Checksum, in [0, 2**31 - 2].
   integer(int32) :: s, j !< Counters.

   h = 0_int64
   do s = 1_int32, NSTR
      do j = 1_int32, slens(s)
         h = mod(h * 257_int64 + int(ichar(strs(s)(j:j)), int64) + 1_int64, 2147483647_int64)
      enddo
      h = mod(h * 257_int64 + 300_int64, 2147483647_int64)
   enddo
   endfunction strings_checksum

   subroutine add_word(k, word)
   !< A word of the vocabulary.
   integer(int32),   intent(in) :: k    !< Its place.
   character(len=*), intent(in) :: word !< The word.

   if (len(word) > len(voc(k))) error stop 'figure_test_ui_font: a word longer than the vocabulary holds'
   voc(k) = word
   vl(k) = len(word, int32)
   endsubroutine add_word

   subroutine append(k, piece)
   !< A piece appended to string k (if it fits).
   integer(int32),   intent(in) :: k     !< String.
   character(len=*), intent(in) :: piece !< Piece.

   if (slens(k) + len(piece, int32) > SLEN) return
   strs(k)(slens(k) + 1:slens(k) + len(piece)) = piece
   slens(k) = slens(k) + len(piece, int32)
   endsubroutine append

   pure function u32(v) result(c)
   !< An unsigned 32-bit value (a packed colour) as a C int.
   integer(int64), intent(in) :: v !< Value, 0 to 2**32 - 1.
   integer(c_int32_t)         :: c !< Its bits.

   c = int(v - 4294967296_int64 * (v / 2147483648_int64), c_int32_t)
   endfunction u32

   subroutine find_fonts()
   !< The application's three fonts (its context's atlas), by their first source's name.
   integer(int32) :: k, j !< Counters.

   if (.not. allocated(cs_ctx)) error stop 'figure_test_ui_font: the application has no context'
   afont = 0_int32
   associate(aa => cs_ctx%atlas)
   do k = 1_int32, aa%nfont
      if (aa%font(k)%nsrc < 1_int32) cycle
      do j = 1_int32, NFONT
         if (trim(aa%src(aa%font(k)%src(1))%cfg%name) == trim(FONT_NAMES(j))) afont(j) = k
      enddo
   enddo
   endassociate
   if (any(afont == 0_int32)) error stop 'figure_test_ui_font: a font of the application not found'
   endsubroutine find_fonts

   subroutine build_fortran_atlas()
   !< The test's atlas given the application's sources (bytes and configuration); the bytes checked against the files.
   type(font_config)             :: cfg     !< Configuration.
   integer(int32)                :: k, j, g, s !< Counters, font, source.
   character(len=:), allocatable :: nm      !< A source's name.

   call atlas_init(at)
   associate(aa => cs_ctx%atlas)
   do k = 1_int32, NFONT
      do j = 1_int32, aa%font(afont(k))%nsrc
         s = aa%font(afont(k))%src(j)
         associate(c => aa%src(s)%cfg)
         nm = trim(c%name)
         if (c%n_exclude /= 0_int32) call fail('a source has exclude ranges: '//nm)
         cfg = font_config()
         cfg%name = nm
         cfg%merge_mode = c%merge_mode
         cfg%pixel_snap_h = c%pixel_snap_h
         cfg%oversample_h = c%oversample_h
         cfg%oversample_v = c%oversample_v
         cfg%ellipsis_char = c%ellipsis_char
         cfg%size_pixels = c%size_pixels
         cfg%glyph_offset = c%glyph_offset
         cfg%glyph_min_advance_x = c%glyph_min_advance_x
         cfg%glyph_max_advance_x = c%glyph_max_advance_x
         cfg%glyph_extra_advance_x = c%glyph_extra_advance_x
         cfg%font_no = c%font_no
         cfg%rasterizer_multiply = c%rasterizer_multiply
         cfg%rasterizer_density = c%rasterizer_density
         cfg%extra_size_scale = c%extra_size_scale
         cfg%flags = c%flags
         endassociate
         if (cfg%merge_mode) cfg%dst_font = bfont(k)
         call check_file(nm, aa%src(s)%data)
         if (nm == 'ProggyClean.ttf') then ! B's own copy, with the template the font registry gives it
            g = add_proggy(aa%src(s)%cfg)
         else
            g = atlas_add_font(at, aa%src(s)%data, 0.0_c_float, cfg)
         endif
         if (g == 0_int32) error stop 'figure_test_ui_font: a source not added'
         if (j == 1_int32) bfont(k) = g
         if (g /= bfont(k)) call fail('a merged source went to another font: '//nm)
      enddo
      call atlas_set_density(at, bfont(k), aa%font(afont(k))%density)
      call expect(trim(FONT_NAMES(k)) // ': fallback, ellipsis code points', [at%font(bfont(k))%fallback_char, &
                                                                             at%font(bfont(k))%ellipsis_char])
      call expect(trim(FONT_NAMES(k)) // ': ellipsis baked', at%font(bfont(k))%ellipsis_auto_bake)
      write(output_unit, '(A,A,A,I0,A,Z4,A,Z4,A,L1)') 'figure_test_ui_font: ', trim(FONT_NAMES(k)), ', sources ', &
         at%font(bfont(k))%nsrc, ', fallback U+', at%font(bfont(k))%fallback_char, ', ellipsis U+', &
         at%font(bfont(k))%ellipsis_char, ' baked ', at%font(bfont(k))%ellipsis_auto_bake
   enddo
   endassociate
   endsubroutine build_fortran_atlas

   function add_proggy(c0) result(g)
   !< ProggyClean added from B's embedded copy (`atlas_add_font_default_bitmap`) with the font registry's template
   !< (`GlyphMaxAdvanceX` and `SizePixels` set, the rest default); its bytes and configuration checked.
   type(font_config), intent(in) :: c0  !< The application's source's configuration.
   integer(int32)                :: g   !< The font.
   type(font_config)             :: tpl !< Template.
   integer(int32)                :: s   !< B's source.

   tpl = font_config()
   tpl%glyph_max_advance_x = c0%glyph_max_advance_x
   tpl%size_pixels = c0%size_pixels
   g = atlas_add_font_default_bitmap(at, tpl)
   if (g == 0_int32) error stop 'figure_test_ui_font: ProggyClean not added'
   s = at%nsrc
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_font: ProggyClean, compressed ', &
      PROGGY_CLEAN_COMPRESSED_SIZE, ' bytes, unpacked by B ', size(at%src(s)%data)
   if (size(at%src(s)%data) /= PROGGY_CLEAN_TTF_SIZE) call fail('ProggyClean: unpacked size')
   call expect_proggy(at%src(s)%data, at%src(s)%cfg)
   endfunction add_proggy

   subroutine expect_proggy(data, c)
   !< The embedded ProggyClean's unpacked bytes (size, digest) and configuration checked.
   integer(c_int8_t), intent(in) :: data(:) !< Unpacked bytes.
   type(font_config), intent(in) :: c       !< Configuration.

   call expect('ProggyClean: unpacked size', size(data, kind=int32))
   call expect('ProggyClean: unpacked digest', bytes_digest(data))
   call expect('ProggyClean: name', trim(c%name))
   call expect('ProggyClean: merge mode, pixel snap', [c%merge_mode, c%pixel_snap_h])
   call expect('ProggyClean: oversample h, v, ellipsis, font number, flags', [c%oversample_h, c%oversample_v, &
                                                                             c%ellipsis_char, c%font_no, c%flags])
   call expect('ProggyClean: size, glyph offset, least, greatest, extra advance, multiply, density, extra scale', &
               [c%size_pixels, c%glyph_offset, c%glyph_min_advance_x, c%glyph_max_advance_x, c%glyph_extra_advance_x, &
                c%rasterizer_multiply, c%rasterizer_density, c%extra_size_scale])
   endsubroutine expect_proggy

   subroutine check_base85()
   !< The compressed font as base85 text and back; B's unpacking of the text (in a scratch atlas); a damaged stream
   !< refused.
   type(font_atlas), target       :: bt       !< B's scratch atlas.
   type(font_config)              :: cfg      !< Configuration.
   character(len=:), allocatable  :: text     !< Base85 text.
   integer(c_int8_t), allocatable :: back(:), out(:), bad(:) !< Decoded, unpacked, damaged.
   integer(int32)                 :: n, g, olen !< Sizes, font, unpacked length.

   n = encode85_size(PROGGY_CLEAN_COMPRESSED_SIZE)
   allocate(character(len=n) :: text)
   call encode85(PROGGY_CLEAN_COMPRESSED, text)
   if (decode85_size(text) /= ((PROGGY_CLEAN_COMPRESSED_SIZE + 3_int32) / 4_int32) * 4_int32) &
      call fail('base85: decoded size')
   allocate(back(decode85_size(text)))
   call decode85(text, back)
   if (any(back(1:PROGGY_CLEAN_COMPRESSED_SIZE) /= PROGGY_CLEAN_COMPRESSED)) call fail('base85: round trip')
   if (index(text, achar(92)) > 0) call fail('base85: a backslash written')
   ! B's unpacking of the text
   cfg = font_config()
   call atlas_init(bt)
   g = atlas_add_font_compressed_base85(bt, text, 13.0_c_float, cfg)
   if (g == 0_int32) then
      call fail('base85: B did not add the font')
   else
      call expect('base85: unpacked size', size(bt%src(1)%data, kind=int32))
      call expect('base85: unpacked digest', bytes_digest(bt%src(1)%data))
      write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_font: base85 text ', n, ' characters, unpacked by B ', &
         size(bt%src(1)%data)
   endif
   ! a damaged stream: refused
   allocate(out(stb_decompress_length(PROGGY_CLEAN_COMPRESSED)))
   bad = PROGGY_CLEAN_COMPRESSED
   bad(5000) = int(ieor(int(bad(5000), int32), 1_int32), c_int8_t)
   call stb_decompress(out, bad, olen)
   if (olen /= 0_int32) call fail('a damaged stream unpacked')
   call stb_decompress(out, PROGGY_CLEAN_COMPRESSED, olen)
   if (olen /= PROGGY_CLEAN_TTF_SIZE) call fail('the stream not unpacked')
   endsubroutine check_base85

   subroutine check_file(name, bytes)
   !< A bundled source's bytes equal its file of third_party/fonts.
   character(len=*),  intent(in) :: name     !< Source name.
   integer(c_int8_t), intent(in) :: bytes(:) !< Its bytes.
   character(len=:), allocatable :: path     !< File.
   integer(c_int8_t), allocatable :: file(:) !< Its bytes.
   integer(int32)                :: u, n, ios !< Unit, size, status.

   select case (name)
   case ('IBM Plex Sans')
      path = 'third_party/fonts/IBMPlexSans-Regular.ttf'
   case ('IBM Plex Mono')
      path = 'third_party/fonts/IBMPlexMono-Regular.ttf'
   case ('Lucide')
      path = 'third_party/fonts/lucide.ttf'
   case ('Noto Sans Math')
      path = 'third_party/fonts/NotoSansMath-Regular.ttf'
   case default
      return
   endselect
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0) then
      call fail('cannot read '//path)
      return
   endif
   inquire(unit=u, size=n)
   allocate(file(n))
   read(u, iostat=ios) file
   close(u)
   if (n /= size(bytes) .or. ios /= 0) then
      call fail('size of '//path)
      return
   endif
   if (any(file /= bytes)) call fail('bytes of '//path)
   endsubroutine check_file

   function fortran_pixel(x, y, ch) result(b)
   !< A byte of the Fortran texture.
   integer(int32), intent(in) :: x, y !< Pixel.
   integer(int32), intent(in) :: ch   !< Channel (0-based).
   integer(int32)             :: b    !< Byte, 0 to 255.

   b = iand(int(at%tex(at%tex_cur)%pixels((y * at%tex_w + x) * at%bpp + ch + 1_int32), int32), 255_int32)
   endfunction fortran_pixel

   subroutine check_glyphs(k, size)
   !< Every code point's glyph of font k at a size: the bake's metrics; the glyphs' identity, metrics, rectangles and
   !< pixels (a digest of each per bake).
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   integer(int64)             :: hid(2), hme(2), hre(2), hpx(2) !< Digests: identity, metrics, rectangles, pixels.
   integer(int32)             :: bk, g, j, x, y, rw, rh !< Bake, glyph, counter, rectangle.
   logical                    :: found !< Rectangle found.
   character(len=96)          :: what  !< Case.

   bk = atlas_baked(at, bfont(k), size)
   write(what, '(A,A,F6.1)') trim(FONT_NAMES(k)), ' at ', size
   call dig_init(hid)
   call dig_init(hme)
   call dig_init(hre)
   call dig_init(hpx)
   do j = 1_int32, ncp
      g = atlas_find_glyph(at, bk, cps(j))
      nglyph = nglyph + 1_int64
      call dig_glyph(bk, g, hid, hme, hre)
      if (at%baked(bk)%g_pack(g) == RECT_INVALID) cycle
      call atlas_rect(at, at%baked(bk)%g_pack(g), x, y, rw, rh, found)
      call dig_rect(found, x, y, rw, rh, hre, hpx)
   enddo
   call expect_bake(what, bk, hid, hme, hre, hpx)
   endsubroutine check_glyphs

   subroutine dig_glyph(bk, g, hid, hme, hre)
   !< A glyph's identity (code point, source, visible), metrics (advance, box) and whether it has a rectangle.
   integer(int32), intent(in)    :: bk, g  !< Bake, glyph.
   integer(int64), intent(inout) :: hid(2), hme(2), hre(2) !< Digests.
   integer(int32)                :: m      !< Counter.

   call dig_i(hid, at%baked(bk)%g_cp(g))
   call dig_i(hid, at%baked(bk)%g_src(g))
   call dig_l(hid, at%baked(bk)%g_visible(g))
   call dig_r(hme, at%baked(bk)%g_adv(g))
   do m = 1_int32, 4_int32
      call dig_r(hme, at%baked(bk)%g_box(m, g))
   enddo
   call dig_l(hre, at%baked(bk)%g_pack(g) == RECT_INVALID)
   endsubroutine dig_glyph

   subroutine dig_rect(found, x, y, rw, rh, hre, hpx)
   !< A glyph's rectangle's size and pixels.
   logical,        intent(in)    :: found        !< Found.
   integer(int32), intent(in)    :: x, y, rw, rh !< Rectangle.
   integer(int64), intent(inout) :: hre(2), hpx(2) !< Digests.

   call dig_l(hre, found)
   if (.not. found) return
   call dig_i(hre, rw)
   call dig_i(hre, rh)
   call dig_block(hpx, x, y, rw, rh)
   endsubroutine dig_rect

   subroutine expect_bake(what, bk, hid, hme, hre, hpx)
   !< A bake's checks: its size, density, ascent, descent and its glyphs' digests.
   character(len=*), intent(in) :: what !< Font and size.
   integer(int32),   intent(in) :: bk   !< Bake.
   integer(int64),   intent(in) :: hid(2), hme(2), hre(2), hpx(2) !< Digests.

   call expect(trim(what) // ': size, density, ascent, descent', [at%baked(bk)%size, at%baked(bk)%density, &
                                                                  at%baked(bk)%ascent, at%baked(bk)%descent])
   call expect(trim(what) // ': glyphs'' code points, sources, visibility', dig_value(hid))
   call expect(trim(what) // ': glyphs'' advances, boxes', dig_value(hme))
   call expect(trim(what) // ': glyphs'' rectangles', dig_value(hre))
   call expect(trim(what) // ': glyphs'' pixels', dig_value(hpx))
   endsubroutine expect_bake

   subroutine check_pictures()
   !< The white pixels and cursors, lines and corners: pixels and coordinates.
   integer(int32) :: bx, by, bw, bh !< Block.
   logical        :: found          !< Found.

   call atlas_rect(at, at%pack_cursors, bx, by, bw, bh, found)
   if (.not. found .or. bw /= 245_int32 .or. bh /= 27_int32) call fail('cursors rectangle')
   call expect_pictures(1_int32, bx, by, bw, bh)
   call atlas_rect(at, at%pack_lines, bx, by, bw, bh, found)
   if (.not. found .or. bw /= 34_int32 .or. bh /= 46_int32) call fail('lines rectangle')
   call expect_pictures(2_int32, bx, by, bw, bh)
   call atlas_rect(at, at%pack_corners, bx, by, bw, bh, found)
   if (.not. found .or. bw /= 184_int32 .or. bh /= 73_int32) call fail('corners rectangle')
   call expect_pictures(3_int32, bx, by, bw, bh)
   write(output_unit, '(A,2(1X,I0))') 'figure_test_ui_font: texture', at%tex_w, at%tex_h
   endsubroutine check_pictures

   subroutine expect_pictures(which, bx, by, bw, bh)
   !< The cursors' (1, with the white pixel), the lines' (2) or the corners' (3) picture: its rectangle's size, a
   !< digest of its pixels, its texture coordinates in texels from the rectangle (the lines' 1 / width as is).
   integer(int32), intent(in) :: which          !< Picture.
   integer(int32), intent(in) :: bx, by, bw, bh !< Its rectangle.
   character(len=8), parameter :: WHAT(3) = [character(len=8) :: 'cursors', 'lines', 'corners'] !< Names.
   integer(int64)             :: h(2)           !< Digest.
   real(c_float)              :: fw, fh         !< Texture size.
   integer(int32)             :: n              !< Counter.
   real(c_float)              :: t(4 * 64)      !< Coordinates.

   fw = real(at%tex_w, c_float)
   fh = real(at%tex_h, c_float)
   call expect(trim(WHAT(which)) // ': rectangle size', [bw, bh])
   call dig_init(h)
   call dig_block(h, bx, by, bw, bh)
   call expect(trim(WHAT(which)) // ': pixels', dig_value(h))
   select case (which)
   case (1)
      call expect('white pixel: texels', [at%uv_white(1) * fw - real(bx, c_float), at%uv_white(2) * fh - real(by, c_float)])
   case (2)
      do n = 1_int32, 46_int32
         t(4 * n - 3:4 * n) = [at%uv_lines(1, n) * fw - real(bx, c_float), at%uv_lines(2, n) * fw - real(bx, c_float), &
                               at%uv_lines(3, n) * fh - real(by, c_float), at%uv_lines(4, n)]
      enddo
      call expect('lines: texels, 1 / width', t(1:4 * 46))
   case (3)
      do n = 1_int32, 64_int32
         t(4 * n - 3:4 * n) = [at%uv_corners(1, n) * fw - real(bx, c_float), at%uv_corners(2, n) * fh - real(by, c_float), &
                               at%uv_corners(3, n) * fw - real(bx, c_float), at%uv_corners(4, n) * fh - real(by, c_float)]
      enddo
      call expect('corners: texels', t(1:4 * 64))
   endselect
   endsubroutine expect_pictures

   subroutine check_sizes(k, size)
   !< `text_size` for every string, unwrapped, wrapped and stopped (a digest per font and size).
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   real(c_float)              :: b(2), mw !< Size, a stopping width.
   integer(int32)             :: s, j, brem !< Counters, remaining bytes.
   integer(int64)             :: h(2) !< Digest.

   call dig_init(h)
   do s = 1_int32, NSTR
      do j = 1_int32, size_of(WRAPS)
         b = text_size(at, bfont(k), size, huge(1.0_c_float), WRAPS(j), strs(s)(1:slens(s)))
         nsize = nsize + 1_int64
         call dig_r(h, b(1))
         call dig_r(h, b(2))
      enddo
      do j = 1_int32, NSWEEP ! wrap widths swept, so that wraps fall inside every kind of span
         mw = 4.0_c_float + real(mod(s * 37_int32 + j * 101_int32, 190_int32), c_float) + 0.25_c_float * real(j, c_float)
         b = text_size(at, bfont(k), size, huge(1.0_c_float), mw, strs(s)(1:slens(s)))
         nsize = nsize + 1_int64
         call dig_r(h, b(1))
         call dig_r(h, b(2))
      enddo
      mw = 30.0_c_float + real(mod(s * 37_int32, 300_int32), c_float)
      b = text_size(at, bfont(k), size, mw, 0.0_c_float, strs(s)(1:slens(s)), remaining=brem)
      nsize = nsize + 1_int64
      call dig_r(h, b(1))
      call dig_r(h, b(2))
      call dig_i(h, brem)
   enddo
   call expect_sizes(k, size, h)
   endsubroutine check_sizes

   subroutine expect_sizes(k, size, h)
   !< The text sizes' digest of font k at a size.
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   integer(int64), intent(in) :: h(2) !< Digest.
   character(len=64)          :: what !< Case.

   write(what, '(A,I0,A,F6.1)') 'font ', k, ' size ', size
   call expect(trim(what) // ': text sizes', dig_value(h))
   endsubroutine expect_sizes

   pure function size_of(a) result(n)
   !< An array's size as int32.
   real(c_float), intent(in) :: a(:) !< Array.
   integer(int32)            :: n    !< Size.

   n = size(a, kind=int32)
   endfunction size_of

   subroutine draw_text(k, size, text, n, x, y, col, wrap, fine)
   !< A text drawn by the Fortran core (`text_add`, the window's clip rectangle), its vertices and indices into the
   !< digest of the case (`dh`).
   integer(int32),     intent(in)         :: k       !< Font.
   real(c_float),      intent(in)         :: size    !< Size [pixels].
   character(len=*),   intent(in), target :: text    !< Text.
   integer(int32),     intent(in)         :: n       !< Its length.
   real(c_float),      intent(in)         :: x, y    !< Position.
   integer(c_int32_t), intent(in)         :: col     !< Colour.
   real(c_float),      intent(in)         :: wrap    !< Wrap width.
   logical,            intent(in)         :: fine    !< With a fine clip rectangle.
   real(c_float), parameter               :: CLIP(4) = [30.0_c_float, 20.0_c_float, 700.0_c_float, 560.0_c_float] !< Clip.
   real(c_float), target                  :: fclip(4) !< Fine clip rectangle.

   fclip = [x + 13.0_c_float, y + 2.0_c_float, x + 160.5_c_float, y + 47.25_c_float]
   call dl_reset(dl)
   dl%flags = WINDOW_DL_FLAGS
   if (fine) then
      call text_add(at, dl, bfont(k), size, x, y, col, text(1:n), CLIP, wrap, fclip)
   else
      call text_add(at, dl, bfont(k), size, x, y, col, text(1:n), CLIP, wrap)
   endif
   ntext = ntext + 1_int64
   call dig_text(dl)
   endsubroutine draw_text

   subroutine dig_text(d)
   !< A drawn text into the case's digest (`dh`): its numbers of vertices and indices, its indices relative to the
   !< first, every vertex's position, texture coordinates and colour.
   type(draw_list), intent(in) :: d !< Draw list.
   integer(int32)              :: j !< Counter.

   call dig_i(dh, d%nvtx)
   call dig_i(dh, d%nidx)
   do j = 1_int32, d%nidx
      call dig_i(dh, int(d%idx(j) - d%idx(1), int32))
   enddo
   do j = 1_int32, d%nvtx
      nvtx = nvtx + 1_int64
      call dig_r(dh, d%vtx(j)%x)
      call dig_r(dh, d%vtx(j)%y)
      call dig_r(dh, d%vtx(j)%u)
      call dig_r(dh, d%vtx(j)%v)
      call dig_i(dh, int(d%vtx(j)%col, int32))
   enddo
   endsubroutine dig_text

   subroutine check_render(k, size, pass)
   !< Every string drawn at positions, colours, wraps and clips that vary (a digest per font, size and pass).
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   integer(int32), intent(in) :: pass !< Pass (varies the cases).
   integer(int32)             :: s, m !< String, case.
   real(c_float)              :: x, y, wrap !< Position, wrap width.
   integer(c_int32_t)         :: col  !< Colour.

   call dig_init(dh)
   do s = 1_int32, NSTR
      m = mod(s + pass, 7_int32)
      x = 20.0_c_float + real(mod(s * 53_int32, 500_int32), c_float) + 0.37_c_float * real(mod(s, 3_int32), c_float)
      y = -40.0_c_float + real(mod(s * 29_int32, 560_int32), c_float) + 0.61_c_float * real(mod(s, 2_int32), c_float)
      wrap = 0.0_c_float
      if (m == 1_int32 .or. m == 4_int32) wrap = 60.0_c_float + real(mod(s * 11_int32, 300_int32), c_float)
      col = u32(4280336608_int64) ! 0xFF20C0E0
      if (m == 2_int32) col = u32(2164260863_int64) ! 0x80FFFFFF
      if (m == 6_int32) col = u32(16777215_int64) ! 0x00FFFFFF, transparent: nothing drawn
      call draw_text(k, size, strs(s), slens(s), x, y, col, wrap, m == 3_int32 .or. m == 4_int32)
   enddo
   call expect_render(k, size, pass)
   endsubroutine check_render

   subroutine expect_render(k, size, pass)
   !< The drawn texts' digest of font k at a size, a pass.
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   integer(int32), intent(in) :: pass !< Pass.
   character(len=64)          :: what !< Case.

   write(what, '(A,I0,A,F6.1,A,I0)') 'font ', k, ' size ', size, ' pass ', pass
   call expect(trim(what) // ': texts drawn', dig_value(dh))
   endsubroutine expect_render

   subroutine check_long()
   !< A 12000-byte text (the last visible line scanned first), unwrapped, from above the clip rectangle.

   call dig_init(dh)
   call draw_text(1_int32, 15.0_c_float, long_text, LONG_LEN, 40.5_c_float, -300.0_c_float, -1_c_int32_t, 0.0_c_float, &
                  .false.)
   call expect('long text: drawn', dig_value(dh))
   call dig_init(dh)
   call draw_text(1_int32, 15.0_c_float, long_text, LONG_LEN, 40.5_c_float, -300.0_c_float, -1_c_int32_t, &
                  333.0_c_float, .false.)
   call expect('long text wrapped: drawn', dig_value(dh))
   call expect('window draw list flags', dl%flags)
   endsubroutine check_long

   subroutine check_texture()
   !< The texture handed out is the atlas' pixels, directly and through its reference. The pixels compared by address
   !< (`c_loc`): nvfortran 26.9's front end dies (signal 11) on `associated(tex%pixels, at%tex(k)%pixels)` in this
   !< program.
   type(render_texture) :: tex, tr !< Texture, through its reference.
   integer(int32)       :: k       !< The current texture.

   k = at%tex_cur
   call atlas_texture(at, tex)
   if (tex%width /= at%tex_w .or. tex%height /= at%tex_h .or. tex%channels /= at%bpp) call fail('render texture size')
   if (.not. associated(tex%pixels)) then
      call fail('render texture pixels')
   elseif (size(tex%pixels) /= size(at%tex(k)%pixels)) then
      call fail('render texture pixels size')
   elseif (.not. c_associated(c_loc(tex%pixels(1)), c_loc(at%tex(k)%pixels(1)))) then
      call fail('render texture pixels not the atlas')
   endif
   call atlas_bind_refs(at)
   if (.not. atlas_texture_from_ref(at%tex_ref(k), tr)) then
      call fail('render texture by reference not found')
   elseif (size(tr%pixels) /= size(at%tex(k)%pixels) .or. tr%width /= at%tex_w .or. tr%height /= at%tex_h .or. &
           tr%channels /= at%bpp) then
      call fail('render texture by reference not the atlas')
   elseif (.not. c_associated(c_loc(tr%pixels(1)), c_loc(at%tex(k)%pixels(1)))) then
      call fail('render texture by reference not the atlas')
   endif
   endsubroutine check_texture

   subroutine check_placement()
   !< 7. A glyph draws the same pixels wherever B's atlas packed it: two atlases of IBM Plex Sans (its first source, B's
   !< configuration) asked for the printable ASCII glyphs at one size, the first in order, the second after glyphs of
   !< other sizes and in the reverse order; each glyph drawn alone (`text_add`, not snapped to pixels) by
   !< figure_render_cpu (bilinear, the atlas' texture with a transparent border) at 16 subpixel positions from each
   !< atlas, the pictures equal to one level: the texture coordinates differ with the glyph's place, so their
   !< interpolation across a quad rounds differently, by one level at most (sampled clamped to the edge instead, a
   !< glyph at the top row differs by up to 169 levels). Some glyphs must lie at the left column or the top row of one
   !< atlas and away from every edge in the other. In the three atlases, the texels around every glyph's rectangle inside its
   !< texture are zero (its padding, or a neighbour's): with the border past the texture's edges, bilinear sampling
   !< reads zero texels around every glyph.
   real(c_float),  parameter  :: FILL(3) = [31.0_c_float, 17.0_c_float, 29.0_c_float] !< Sizes asked first in the second.
   type(font_atlas), target   :: ea, ia            !< The two atlases.
   type(font_config)          :: cfg               !< IBM Plex Sans' configuration.
   type(render_frame)         :: fr                !< A picture's draw data.
   type(cpu_renderer)         :: cpu               !< The CPU renderer.
   integer(c_int16_t), allocatable, target :: i16(:) !< The picture's indices.
   integer(int8),  allocatable :: pe(:), pin(:)    !< The pictures from each atlas.
   integer(int32)             :: s, fe, fi, bke, bki, ge, gi, c, j, k, m, ce, ci, d !< Counters, handles, classes.
   integer(int32)             :: npair, nleft, ntop, npic, nbad, mdiff !< Counts.
   character(len=200)         :: msg               !< Message.

   s = at%font(bfont(1))%src(1)
   cfg = at%src(s)%cfg
   cfg%merge_mode = .false.
   cfg%dst_font = 0_int32
   call atlas_init(ea)
   call atlas_init(ia)
   fe = atlas_add_font(ea, at%src(s)%data, 0.0_c_float, cfg)
   fi = atlas_add_font(ia, at%src(s)%data, 0.0_c_float, cfg)
   if (fe == 0_int32 .or. fi == 0_int32) error stop 'figure_test_ui_font: placement atlases not made'
   bke = atlas_baked(ea, fe, PLACE_SIZE)
   do c = 33_int32, 126_int32
      ge = atlas_find_glyph(ea, bke, c)
   enddo
   do k = 1_int32, size(FILL, kind=int32)
      bki = atlas_baked(ia, fi, FILL(k))
      do c = 65_int32 + 3_int32 * k, 90_int32
         gi = atlas_find_glyph(ia, bki, c)
      enddo
   enddo
   bki = atlas_baked(ia, fi, PLACE_SIZE)
   do c = 126_int32, 33_int32, -1_int32
      gi = atlas_find_glyph(ia, bki, c)
   enddo
   bke = atlas_baked(ea, fe, PLACE_SIZE)
   call atlas_bind_refs(ea)
   call atlas_bind_refs(ia)
   call check_rings(at, 'the atlas')
   call check_rings(ea, 'the first placement atlas')
   call check_rings(ia, 'the second placement atlas')
   fr%pos = 0.0_c_float
   fr%size = [real(PLACE_W, c_float), real(PLACE_H, c_float)]
   fr%fb_scale = 1.0_c_float
   fr%nlists = 1_int32
   allocate(fr%lists(1))
   fr%lists(1)%ncmd = 1_int32
   allocate(fr%lists(1)%clip(4, 1), fr%lists(1)%tex_data(1), fr%lists(1)%tex_id(1), fr%lists(1)%vtx_offset(1), &
            fr%lists(1)%idx_offset(1), fr%lists(1)%count(1), fr%lists(1)%kind(1))
   fr%lists(1)%clip(:, 1) = [0.0_c_float, 0.0_c_float, real(PLACE_W, c_float), real(PLACE_H, c_float)]
   fr%lists(1)%tex_id(1) = 0_c_long_long
   fr%lists(1)%vtx_offset(1) = 0_int32
   fr%lists(1)%idx_offset(1) = 0_int32
   fr%lists(1)%kind(1) = RENDER_DRAW
   fr%texture_of => ui_texture_of
   allocate(i16(64), pe(3 * PLACE_W * PLACE_H), pin(3 * PLACE_W * PLACE_H))
   cpu%threads = 1_int32
   npair = 0_int32
   nleft = 0_int32
   ntop = 0_int32
   npic = 0_int32
   nbad = 0_int32
   mdiff = 0_int32
   do c = 33_int32, 126_int32
      ge = atlas_find_glyph(ea, bke, c)
      gi = atlas_find_glyph(ia, bki, c)
      if (.not. (ea%baked(bke)%g_visible(ge) .and. ia%baked(bki)%g_visible(gi))) cycle
      if (any(transfer(ea%baked(bke)%g_box(:, ge), 0_int32, 4) /= transfer(ia%baked(bki)%g_box(:, gi), 0_int32, 4)) &
          .or. transfer(ea%baked(bke)%g_adv(ge), 0_int32) /= transfer(ia%baked(bki)%g_adv(gi), 0_int32)) then
         write(msg, '(A,Z4,A)') 'placement: the metrics of U+', c, ' differ between the atlases'
         call fail(trim(msg))
      endif
      ce = edge_class(ea, ea%baked(bke)%g_pack(ge))
      ci = edge_class(ia, ia%baked(bki)%g_pack(gi))
      npair = npair + 1_int32
      if ((iand(ce, 1_int32) /= 0_int32 .and. ci == 0_int32) .or. (iand(ci, 1_int32) /= 0_int32 .and. ce == 0_int32)) &
         nleft = nleft + 1_int32
      if ((iand(ce, 2_int32) /= 0_int32 .and. ci == 0_int32) .or. (iand(ci, 2_int32) /= 0_int32 .and. ce == 0_int32)) &
         ntop = ntop + 1_int32
      do k = 0_int32, 3_int32
         do j = 0_int32, 3_int32
            call draw_glyph(ea, fe, c, 8.0_c_float + 0.25_c_float * real(k, c_float), &
                            8.0_c_float + 0.25_c_float * real(j, c_float), fr, i16, cpu, pe)
            call draw_glyph(ia, fi, c, 8.0_c_float + 0.25_c_float * real(k, c_float), &
                            8.0_c_float + 0.25_c_float * real(j, c_float), fr, i16, cpu, pin)
            npic = npic + 1_int32
            d = 0_int32
            do m = 1_int32, 3_int32 * PLACE_W * PLACE_H
               d = max(d, abs(iand(int(pe(m), int32), 255_int32) - iand(int(pin(m), int32), 255_int32)))
            enddo
            mdiff = max(mdiff, d)
            if (d > 1_int32) then
               nbad = nbad + 1_int32
               write(msg, '(A,Z4,A,F5.2,1X,F5.2,A,I0,A,I0,A,I0)') 'placement: U+', c, ' at ', &
                  8.0_c_float + 0.25_c_float * real(k, c_float), 8.0_c_float + 0.25_c_float * real(j, c_float), &
                  ' drawn differently from the two atlases (edges ', ce, ' and ', ci, '), largest channel difference ', d
               if (nbad <= 10_int32) call fail(trim(msg))
            endif
         enddo
      enddo
   enddo
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_font: placement, glyphs ', npair, &
      ', at the left column of one atlas only ', nleft, ', at the top row ', ntop, ', pictures ', npic, &
      ', differing by more than 1 ', nbad, ', largest channel difference ', mdiff, '; textures ', ea%tex_w, ' x ', ea%tex_h
   if (nleft == 0_int32 .or. ntop == 0_int32) call fail('placement: no glyph at an edge of one atlas only')
   deallocate(fr%lists)
   call atlas_destroy(ea)
   call atlas_destroy(ia)

   endsubroutine check_placement

   subroutine draw_glyph(a, f, cp, x, y, fr, i16, cpu, pic)
   !< Code point cp drawn alone from atlas a at (x, y), not snapped to pixels, white on black (the placement check).
   type(font_atlas),   intent(inout)         :: a      !< Atlas.
   integer(int32),     intent(in)            :: f      !< Font.
   integer(int32),     intent(in)            :: cp     !< Code point (ASCII).
   real(c_float),      intent(in)            :: x, y   !< Position [pixels].
   type(render_frame), intent(inout)         :: fr     !< The picture's draw data (one list, one command).
   integer(c_int16_t), intent(inout), target :: i16(:) !< Its indices.
   type(cpu_renderer), intent(inout)         :: cpu    !< Renderer.
   integer(int8),      intent(inout)         :: pic(:) !< Picture.
   integer(int32)                            :: n      !< Indices.

   call dl_reset(edl)
   edl%flags = TEXT_NO_PIXEL_SNAP
   call text_add(a, edl, f, PLACE_SIZE, x, y, -1_c_int32_t, achar(cp), &
                 [0.0_c_float, 0.0_c_float, real(PLACE_W, c_float), real(PLACE_H, c_float)])
   n = edl%nidx
   if (n > size(i16, kind=int32)) error stop 'figure_test_ui_font: placement, too many indices'
   i16(1:n) = int(edl%idx(1:n), c_int16_t)
   fr%lists(1)%vtx => edl%vtx(1:edl%nvtx)
   fr%lists(1)%idx => i16(1:n)
   fr%lists(1)%count(1) = n
   fr%lists(1)%tex_data(1) = a%tex_ref(a%tex_cur)
   call cpu%render(fr, PLACE_W, PLACE_H, [0.0_c_float, 0.0_c_float, 0.0_c_float], pic)
   endsubroutine draw_glyph

   function edge_class(a, id) result(e)
   !< Where a rectangle lies in its atlas' texture: 1 at the left column, 2 at the top row, 4 at the right column, 8 at
   !< the bottom row, with no padding between it and the edge (or-ed; 0: padded on its four sides).
   type(font_atlas), intent(in) :: a       !< Atlas.
   integer(int32),   intent(in) :: id      !< Rectangle.
   integer(int32)               :: e       !< Class.
   integer(int32)               :: x, y, w, h !< The rectangle.
   logical                      :: found   !< It exists.

   e = 0_int32
   call atlas_rect(a, id, x, y, w, h, found)
   if (.not. found) return
   if (x < a%padding) e = ior(e, 1_int32)
   if (y < a%padding) e = ior(e, 2_int32)
   if (x + w + a%padding > a%tex_w) e = ior(e, 4_int32)
   if (y + h + a%padding > a%tex_h) e = ior(e, 8_int32)
   endfunction edge_class

   subroutine check_rings(a, label)
   !< Every glyph's rectangle of atlas a: the ring of texels around it is zero where it is inside the texture.
   type(font_atlas), intent(in) :: a          !< Atlas.
   character(len=*), intent(in) :: label      !< Which.
   integer(int32)               :: bk, g, x, y, w, h, i, j, nring, nbad !< Counters, a rectangle, counts.
   logical                      :: found, bad !< It exists, its ring is not zero.
   character(len=200)           :: msg        !< Message.

   nring = 0_int32
   nbad = 0_int32
   do bk = 1_int32, a%nbaked
      if (a%baked(bk)%font == 0_int32) cycle
      do g = 1_int32, a%baked(bk)%nglyph
         if (a%baked(bk)%g_pack(g) == RECT_INVALID) cycle
         call atlas_rect(a, a%baked(bk)%g_pack(g), x, y, w, h, found)
         if (.not. found) cycle
         nring = nring + 1_int32
         bad = .false.
         do j = max(y - 1_int32, 0_int32), min(y + h, a%tex_h - 1_int32)
            do i = max(x - 1_int32, 0_int32), min(x + w, a%tex_w - 1_int32)
               if (j >= y .and. j < y + h .and. i >= x .and. i < x + w) cycle
               if (any(a%tex(a%tex_cur)%pixels((j * a%tex_w + i) * a%bpp + 1:(j * a%tex_w + i + 1) * a%bpp) &
                       /= 0_c_int8_t)) bad = .true.
            enddo
         enddo
         if (bad) then
            nbad = nbad + 1_int32
            write(msg, '(A,A,A,Z4,A,I0,A,I0,A)') 'placement: in ', label, ', the ring of U+', a%baked(bk)%g_cp(g), &
               ' at ', x, ', ', y, ' is not zero texels'
            if (nbad <= 5_int32) call fail(trim(msg))
         endif
      enddo
   enddo
   write(output_unit, '(A,A,A,I0,A,I0)') 'figure_test_ui_font: placement, ', label, ': glyph rectangles ', nring, &
      ', rings not zero ', nbad
   endsubroutine check_rings
endprogram figure_test_ui_font
