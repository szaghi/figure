!< figure_ui_font, the Fortran core's text: UTF-8, text sizes, word wrapping, text drawn as quads into a draw list.
module figure_ui_font
!< figure_ui_font, the Fortran core's text: UTF-8, text sizes, word wrapping, text drawn as quads into a draw list.
!<
!< szaghi/figure#15 P17, Implementation B. Dear ImGui 1.93's text layout and drawing over the Fortran atlas
!< (figure_ui_atlas), the same numbers:
!<
!< - `text_char_from_utf8`: a code point decoded as `ImTextCharFromUtf8` (16-bit code points: above U+FFFF, surrogate
!<   halves, overlong and broken sequences give U+FFFD, consuming the bytes Dear ImGui consumes);
!< - `text_size`: `ImFont::CalcTextSizeA` (`ImFontCalcTextSizeEx`): the widest line, the lines' height (a size each, a
!<   trailing new line not counted), with an optional wrap width and a width at which to stop;
!< - `text_wrap_position`: `ImFontCalcWordWrapPositionEx`, Dear ImGui's English word wrapping (spans end at blanks and
!<   after `.,;!?"` not followed by a digit; blanks after a wrap skipped; a word longer than the line cut);
!< - `text_render`: `ImFont::RenderText`, the text's quads (two triangles each, the glyph's texture coordinates) written
!<   into a figure_drawlist `draw_list`: the pen snapped to pixels (unless `TEXT_NO_PIXEL_SNAP`), the lines above the
!<   clip rectangle skipped, the text stopped below it, glyphs outside it horizontally culled, clipped exactly with
!<   `TEXT_CPU_FINE_CLIP`, blanks and invisible glyphs drawing nothing; one reservation for the worst case (`PrimReserve`
!<   of 4 vertices and 6 indices a byte) filled in place and the rest given back, never a call per glyph;
!< - `text_add`: `ImDrawList::AddText`: nothing for a transparent colour or an empty text, the clip rectangle narrowed by
!<   a fine clip rectangle.
!<
!< Texts are Fortran strings of UTF-8 bytes (the whole string, `len(text)`, as Dear ImGui's text with its end);
!< positions in them are 1-based. A text that loads glyphs which make the atlas replace its texture (grown or repacked)
!< is drawn again from its start, so all its quads have the new texture's coordinates (Dear ImGui does the same when
!< its draw command's texture changes); `text_add` tells the caller which texture was current when the text's room was
!< reserved and after each pass drawn again, so the draw commands can follow Dear ImGui's (figure_ui_render's
!< `add_text`).
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_drawlist, only : draw_list, draw_vert, dl_reserve, dl_unreserve
use figure_ui_atlas, only : font_atlas, atlas_baked, atlas_find_glyph, atlas_load_advance, UNICODE_MAX, UNICODE_INVALID, &
                            GLYPH_NOT_FOUND, GLYPH_UNUSED

implicit none
private
public :: TEXT_CPU_FINE_CLIP, TEXT_WRAP_KEEP_BLANKS, TEXT_STOP_ON_NEW_LINE, TEXT_NO_PIXEL_SNAP
public :: text_char_from_utf8, text_size, text_wrap_position, text_line_start, text_render, text_add

integer(c_int), parameter :: TEXT_CPU_FINE_CLIP = 1_c_int    !< `ImDrawTextFlags_CpuFineClip`.
integer(c_int), parameter :: TEXT_WRAP_KEEP_BLANKS = 2_c_int !< `ImDrawTextFlags_WrapKeepBlanks`.
integer(c_int), parameter :: TEXT_STOP_ON_NEW_LINE = 4_c_int !< `ImDrawTextFlags_StopOnNewLine`.
integer(c_int), parameter :: TEXT_NO_PIXEL_SNAP = 1048576_c_int !< `ImDrawFlags_TextNoPixelSnap` (a list's or a text's).
integer(int32), parameter :: CLASS_OTHER = 0_int32 !< A character neither blank nor punctuation (`ImWcharClass_Other`).
integer(int32), parameter :: CLASS_BLANK = 1_int32 !< Blank (`ImWcharClass_Blank`): space, tab, U+3000, U+300F.
integer(int32), parameter :: CLASS_PUNCT = 2_int32 !< Punctuation (`ImWcharClass_Punct`): `.,;!?"`, U+3001, U+3002.
integer(int32), parameter :: NL = 10_int32         !< New line.
integer(int32), parameter :: CR = 13_int32         !< Carriage return.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float) !< FLT_MAX.

contains
   function text_char_from_utf8(text, i, iend, c) result(n)
   !< The code point at byte i (`ImTextCharFromUtf8`), the text ending at byte iend: its bytes; U+FFFD for a code point
   !< past U+FFFF or an invalid sequence (the bytes consumed as Dear ImGui consumes them).
   character(len=*), intent(in)  :: text    !< Text.
   integer(int32),   intent(in)  :: i       !< First byte.
   integer(int32),   intent(in)  :: iend    !< Last byte of the text.
   integer(int32),   intent(out) :: c       !< Code point.
   integer(int32)                :: n       !< Bytes.
   integer(int32), parameter     :: LENGTHS(0:31) = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, &
                                                     0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2, 3, 3, 4, 0] !< By the lead's top 5 bits.
   integer(int32), parameter     :: MASKS(0:4) = [0, 127, 31, 15, 7]             !< Lead byte masks.
   integer(int32), parameter     :: MINS(0:4) = [4194304, 0, 128, 2048, 65536]  !< Least canonical values.
   integer(int32), parameter     :: SHIFTC(0:4) = [0, 18, 12, 6, 0]             !< Value shifts.
   integer(int32), parameter     :: SHIFTE(0:4) = [0, 6, 4, 2, 0]               !< Error shifts.
   integer(int32)                :: s(0:3), k, ln, e !< Bytes, counter, length, errors.

   do k = 0_int32, 3_int32
      s(k) = 0_int32
      if (i + k <= iend) s(k) = iand(ichar(text(i + k:i + k), int32), 255_int32)
   enddo
   ln = LENGTHS(ishft(s(0), -3))
   n = ln
   if (ln == 0_int32) n = 1_int32
   c = ishft(iand(s(0), MASKS(ln)), 18)
   c = ior(c, ishft(iand(s(1), 63_int32), 12))
   c = ior(c, ishft(iand(s(2), 63_int32), 6))
   c = ior(c, iand(s(3), 63_int32))
   c = ishft(c, -SHIFTC(ln))
   e = 0_int32
   if (c < MINS(ln)) e = 64_int32
   if (ishft(c, -11) == 27_int32) e = ior(e, 128_int32)
   if (c > UNICODE_MAX) e = ior(e, 256_int32)
   e = ior(e, ishft(iand(s(1), 192_int32), -2))
   e = ior(e, ishft(iand(s(2), 192_int32), -4))
   e = ior(e, ishft(s(3), -6))
   e = ieor(e, 42_int32)
   e = ishft(e, -SHIFTE(ln))
   if (e /= 0_int32) then
      k = 0_int32
      if (s(0) /= 0_int32) k = k + 1_int32
      if (s(1) /= 0_int32) k = k + 1_int32
      if (s(2) /= 0_int32) k = k + 1_int32
      if (s(3) /= 0_int32) k = k + 1_int32
      n = min(n, k)
      c = UNICODE_INVALID
   endif
   endfunction text_char_from_utf8

   function text_size(at, f, size, max_width, wrap_width, text, remaining, flags, iend_display) result(sz)
   !< The text's size at a font size (`ImFont::CalcTextSizeA`, `ImFontCalcTextSizeEx`): the widest line and the lines'
   !< height; wrapped at `wrap_width` if positive; stopped before the character that reaches `max_width` (its byte given
   !< in remaining, else the text's end + 1). `iend_display` (`text_end_display`, P20's text input) stops the measure
   !< after that byte while the wrapping and the decoding still see the whole text.
   type(font_atlas), intent(inout)         :: at         !< Atlas.
   integer(int32),   intent(in)            :: f          !< Font.
   real(c_float),    intent(in)            :: size       !< Font size [pixels].
   real(c_float),    intent(in)            :: max_width  !< Width at which to stop [pixels] (`huge`: none).
   real(c_float),    intent(in)            :: wrap_width !< Wrap width [pixels] (0: none).
   character(len=*), intent(in)            :: text       !< Text (UTF-8).
   integer(int32),   intent(out), optional :: remaining  !< The first byte not measured.
   integer(c_int),   intent(in),  optional :: flags      !< `TEXT_*` flags (wrap and stop ones).
   integer(int32),   intent(in),  optional :: iend_display !< The last byte measured (default: the text's last).
   real(c_float)                           :: sz(2)      !< Width, height [pixels].
   integer(int32)                          :: bk, s, te, eol, c, prev_s, fl !< Bake, positions, code point, flags.
   integer(int32)                          :: ted        !< The byte after the last one measured.
   real(c_float)                           :: scale, line_w, cw !< Scale, line width, character width.
   logical                                 :: wrap       !< Wrapping.

   fl = 0_int32
   if (present(flags)) fl = int(flags, int32)
   bk = atlas_baked(at, f, size)
   scale = size / at%baked(bk)%size
   sz = 0.0_c_float
   line_w = 0.0_c_float
   wrap = wrap_width > 0.0_c_float
   eol = 0_int32
   te = len(text, kind=int32) + 1_int32
   ted = te
   if (present(iend_display)) ted = iend_display + 1_int32
   s = 1_int32
   do while (s < ted)
      ! a run of plain characters measured by a loop free of calls (the bake's advances allocated)
      if (.not. wrap .and. at%baked(bk)%n_index > 0_int32) then
         call measure_run(text, s, ted, at%baked(bk)%index_advance, at%baked(bk)%n_index, scale, max_width, line_w)
         if (s >= ted) exit
      endif
      if (wrap) then
         if (eol == 0_int32) then
            eol = text_wrap_position(at, f, size, text, s, te - 1_int32, wrap_width - line_w, flags)
         endif
         if (s >= eol) then
            if (sz(1) < line_w) sz(1) = line_w
            sz(2) = sz(2) + size
            line_w = 0.0_c_float
            s = text_line_start(text, s, te - 1_int32, flags)
            if (iand(fl, int(TEXT_STOP_ON_NEW_LINE, int32)) /= 0_int32) exit
            eol = 0_int32
            cycle
         endif
      endif
      prev_s = s
      c = iand(ichar(text(s:s), int32), 255_int32)
      if (c < 128_int32) then
         s = s + 1_int32
      else
         s = s + text_char_from_utf8(text, s, te - 1_int32, c)
      endif
      if (c == NL) then
         if (.not. sz(1) >= line_w) sz(1) = line_w ! ImMax
         sz(2) = sz(2) + size
         line_w = 0.0_c_float
         if (iand(fl, int(TEXT_STOP_ON_NEW_LINE, int32)) /= 0_int32) exit
         cycle
      endif
      if (c == CR) cycle
      cw = -1.0_c_float
      if (c < at%baked(bk)%n_index) cw = at%baked(bk)%index_advance(c)
      if (cw < 0.0_c_float) cw = atlas_load_advance(at, bk, c)
      cw = cw * scale
      if (line_w + cw >= max_width) then
         s = prev_s
         exit
      endif
      line_w = line_w + cw
   enddo
   if (sz(1) < line_w) sz(1) = line_w
   if (line_w > 0.0_c_float .or. sz(2) == 0.0_c_float) sz(2) = sz(2) + size
   if (present(remaining)) remaining = s
   endfunction text_size

   function text_wrap_position(at, f, size, text, i0, iend, wrap_width, flags) result(p)
   !< Where the text from byte i0 to iend wraps at `wrap_width` (`ImFontCalcWordWrapPositionEx`): the first byte of the
   !< next line (a new line's byte itself; iend + 1 if all fits). At least one character is kept on a line.
   type(font_atlas), intent(inout)        :: at         !< Atlas.
   integer(int32),   intent(in)           :: f          !< Font.
   real(c_float),    intent(in)           :: size       !< Font size [pixels].
   character(len=*), intent(in)           :: text       !< Text.
   integer(int32),   intent(in)           :: i0         !< First byte.
   integer(int32),   intent(in)           :: iend       !< Last byte.
   real(c_float),    intent(in)           :: wrap_width !< Wrap width [pixels].
   integer(c_int),   intent(in), optional :: flags      !< `TEXT_WRAP_KEEP_BLANKS`.
   integer(int32)                         :: p          !< Position.
   integer(int32)                         :: bk, s, next_s, c, prev_type, cur_type, span_end, k !< State.
   real(c_float)                          :: scale, ww, line_w, blank_w, span_w, cw !< Widths.
   logical                                :: keep_blanks !< Blanks kept (spans end after them).

   keep_blanks = .false.
   if (present(flags)) keep_blanks = iand(flags, TEXT_WRAP_KEEP_BLANKS) /= 0_c_int
   bk = atlas_baked(at, f, size)
   scale = size / at%baked(bk)%size
   line_w = 0.0_c_float
   blank_w = 0.0_c_float
   ww = wrap_width / scale
   s = i0
   prev_type = CLASS_OTHER
   span_end = s
   span_w = 0.0_c_float
   do while (s <= iend)
      c = iand(ichar(text(s:s), int32), 255_int32)
      if (c < 128_int32) then
         next_s = s + 1_int32
      else
         next_s = s + text_char_from_utf8(text, s, iend, c)
      endif
      if (c < 32_int32) then
         if (c == NL) then
            p = s
            return
         endif
         if (c == CR) then
            s = next_s
            cycle
         endif
      endif
      cw = -1.0_c_float
      if (c < at%baked(bk)%n_index) cw = at%baked(bk)%index_advance(c)
      if (cw < 0.0_c_float) cw = atlas_load_advance(at, bk, c)
      cur_type = char_class(c)
      if (cur_type == CLASS_BLANK) then
         if (prev_type /= CLASS_BLANK .and. .not. keep_blanks) then
            span_end = s
            line_w = line_w + span_w
            span_w = 0.0_c_float
         endif
         blank_w = blank_w + cw
      else
         if (prev_type == CLASS_PUNCT .and. cur_type /= CLASS_PUNCT .and. .not. (c >= 48_int32 .and. c <= 57_int32)) then
            span_end = s
            line_w = line_w + (span_w + blank_w)
            span_w = 0.0_c_float
            blank_w = 0.0_c_float
         elseif (prev_type == CLASS_BLANK .and. keep_blanks) then
            span_end = s
            line_w = line_w + (span_w + blank_w)
            span_w = 0.0_c_float
            blank_w = 0.0_c_float
         endif
         span_w = span_w + cw
      endif
      if ((span_w + blank_w) + line_w > ww) then
         if (span_w + blank_w > ww) exit
         p = span_end
         return
      endif
      prev_type = cur_type
      s = next_s
   enddo
   p = s
   if (s == i0 .and. i0 <= iend) p = s + text_char_from_utf8(text, s, iend, k)
   endfunction text_wrap_position

   pure function text_line_start(text, s, iend, flags) result(p)
   !< The next line's start after a wrap (`ImTextCalcWordWrapNextLineStart`): blanks skipped (unless kept), then one new
   !< line.
   character(len=*), intent(in)           :: text  !< Text.
   integer(int32),   intent(in)           :: s     !< Position.
   integer(int32),   intent(in)           :: iend  !< Last byte.
   integer(c_int),   intent(in), optional :: flags !< `TEXT_WRAP_KEEP_BLANKS`.
   integer(int32)                         :: p     !< The next line's first byte.
   logical                                :: keep  !< Blanks kept.

   keep = .false.
   if (present(flags)) keep = iand(flags, TEXT_WRAP_KEEP_BLANKS) /= 0_c_int
   p = s
   if (.not. keep) then
      do while (p <= iend)
         if (text(p:p) /= ' ' .and. text(p:p) /= achar(9)) exit
         p = p + 1_int32
      enddo
   endif
   if (p <= iend) then
      if (text(p:p) == achar(NL)) p = p + 1_int32
   endif
   endfunction text_line_start

   subroutine text_add(at, dl, f, size, x, y, col, text, clip, wrap_width, fine_clip, tex_at_reserve, restart_tex, &
                       n_restart)
   !< `ImDrawList::AddText(font, size, pos, col, text, end, wrap_width, cpu_fine_clip_rect)`: nothing for a transparent
   !< colour or an empty text (or one starting with a NUL); `clip` the list's current clip rectangle, narrowed by
   !< `fine_clip` (which also clips the glyphs exactly). The atlas' texture (`tex_cur`) when the room was reserved (-1:
   !< none reserved) and after each pass drawn again because the texture was replaced (`restart_tex`, `n_restart`
   !< passes, the first `size(restart_tex)` of them recorded).
   type(font_atlas),   intent(inout)        :: at           !< Atlas.
   type(draw_list),    intent(inout)        :: dl           !< Draw list.
   integer(int32),     intent(in)           :: f            !< Font.
   real(c_float),      intent(in)           :: size         !< Font size [pixels].
   real(c_float),      intent(in)           :: x, y         !< Position [pixels].
   integer(c_int32_t), intent(in)           :: col          !< Colour (packed `ImU32`).
   character(len=*),   intent(in)           :: text         !< Text (UTF-8).
   real(c_float),      intent(in)           :: clip(4)      !< Clip rectangle x0, y0, x1, y1 [pixels].
   real(c_float),      intent(in), optional :: wrap_width   !< Wrap width [pixels] (0: none).
   real(c_float),      intent(in), optional :: fine_clip(4) !< Fine clip rectangle.
   integer(int32),     intent(out), optional :: tex_at_reserve !< The texture when the room was reserved (-1: none).
   integer(int32),     intent(out), optional :: restart_tex(:) !< The texture after each pass drawn again.
   integer(int32),     intent(out), optional :: n_restart    !< Passes drawn again.
   real(c_float)                            :: cr(4), ww    !< Clip rectangle in effect, wrap width.
   integer(c_int)                           :: fl           !< Flags.

   if (present(tex_at_reserve)) tex_at_reserve = -1_int32
   if (present(n_restart)) n_restart = 0_int32
   if (iand(ishft(iand(int(col, int64), 4294967295_int64), -24), 255_int64) == 0_int64) return
   if (len(text) == 0) return
   if (text(1:1) == achar(0)) return
   ww = 0.0_c_float
   if (present(wrap_width)) ww = wrap_width
   cr = clip
   fl = 0_c_int
   if (present(fine_clip)) then
      if (.not. cr(1) >= fine_clip(1)) cr(1) = fine_clip(1) ! ImMax
      if (.not. cr(2) >= fine_clip(2)) cr(2) = fine_clip(2)
      if (.not. cr(3) < fine_clip(3)) cr(3) = fine_clip(3)  ! ImMin
      if (.not. cr(4) < fine_clip(4)) cr(4) = fine_clip(4)
      fl = TEXT_CPU_FINE_CLIP
   endif
   call text_render(at, dl, f, size, x, y, col, cr, text, ww, fl, tex_at_reserve, restart_tex, n_restart)
   endsubroutine text_add

   subroutine text_render(at, dl, f, size, x_in, y_in, col, clip, text, wrap_width, flags, tex_at_reserve, restart_tex, &
                          n_restart)
   !< The text's quads written into the draw list (`ImFont::RenderText`), from (x_in, y_in) at the top left of its first
   !< line; `clip` the clip rectangle (x0, y0, x1, y1), flags `TEXT_*` (or-ed with the list's). The atlas' texture when
   !< the room was reserved and after each pass drawn again, as `text_add`.
   type(font_atlas),   intent(inout) :: at         !< Atlas.
   type(draw_list),    intent(inout) :: dl         !< Draw list.
   integer(int32),     intent(in)    :: f          !< Font.
   real(c_float),      intent(in)    :: size       !< Font size [pixels].
   real(c_float),      intent(in)    :: x_in, y_in !< Position [pixels].
   integer(c_int32_t), intent(in)    :: col        !< Colour.
   real(c_float),      intent(in)    :: clip(4)    !< Clip rectangle [pixels].
   character(len=*),   intent(in)    :: text       !< Text (UTF-8).
   real(c_float),      intent(in)    :: wrap_width !< Wrap width [pixels] (0: none).
   integer(c_int),     intent(in)    :: flags      !< Flags.
   integer(int32),     intent(out), optional :: tex_at_reserve !< The texture when the room was reserved (-1: none).
   integer(int32),     intent(out), optional :: restart_tex(:) !< The texture after each pass drawn again.
   integer(int32),     intent(out), optional :: n_restart      !< Passes drawn again.
   integer(int32)                    :: nr         !< Passes drawn again so far.
   integer(c_int)                    :: fl         !< Flags in effect.
   integer(int32)                    :: bk, s, te, line_end, s_end, eol, c, g, b, vmax, imax, iv, ii, iv0, ii0 !< State.
   integer(int64)                    :: version    !< The texture's version at the start.
   real(c_float)                     :: x, y, origin_x, scale, y_end, cw, x1, x2, y1, y2, u1, v1, u2, v2 !< Geometry.
   logical                           :: wrap, fine !< Wrapping, fine clipping.

   nr = 0_int32
   if (present(tex_at_reserve)) tex_at_reserve = -1_int32
   if (present(n_restart)) n_restart = 0_int32
   restart: do
      x = x_in
      y = y_in
      if (y > clip(4)) return
      fl = ior(flags, dl%flags)
      if (iand(fl, TEXT_NO_PIXEL_SNAP) == 0_c_int) then ! IM_TRUNC, `(float)(int)` (aint is a library call with ifx)
         x = real(int(x, int32), c_float)
         y = real(int(y, int32), c_float)
      endif
      te = len(text, kind=int32) + 1_int32
      bk = atlas_baked(at, f, size)
      scale = size / at%baked(bk)%size
      origin_x = x
      wrap = wrap_width > 0.0_c_float
      s = 1_int32
      if (y + size < clip(2)) then ! fast-forward to the first visible line
         do while (y + size < clip(2) .and. s < te)
            line_end = index(text(s:te - 1_int32), achar(NL))
            if (line_end > 0_int32) line_end = s + line_end - 1_int32
            if (wrap) then
               if (line_end > 0_int32) then
                  s = text_wrap_position(at, f, size, text, s, line_end - 1_int32, wrap_width, flags=fl)
               else
                  s = text_wrap_position(at, f, size, text, s, te - 1_int32, wrap_width, flags=fl)
               endif
               s = text_line_start(text, s, te - 1_int32, fl)
            else
               if (line_end > 0_int32) then
                  s = line_end + 1_int32
               else
                  s = te
               endif
            endif
            y = y + size
         enddo
      endif
      if (te - s > 10000_int32 .and. .not. wrap) then ! the last visible line, not to over-reserve
         s_end = s
         y_end = y
         do while (y_end < clip(4) .and. s_end < te)
            line_end = index(text(s_end:te - 1_int32), achar(NL))
            if (line_end > 0_int32) then
               s_end = s_end + line_end
            else
               s_end = te
            endif
            y_end = y_end + size
         enddo
         te = s_end
      endif
      if (s == te) return
      vmax = (te - s) * 4_int32
      imax = (te - s) * 6_int32
      call dl_reserve(dl, vmax, imax, b)
      iv0 = dl%nvtx - vmax + 1_int32
      ii0 = dl%nidx - imax + 1_int32
      iv = iv0
      ii = ii0
      fine = iand(fl, TEXT_CPU_FINE_CLIP) /= 0_c_int
      version = at%tex_version
      if (nr == 0_int32 .and. present(tex_at_reserve)) tex_at_reserve = at%tex_cur
      eol = 0_int32
      do while (s < te)
         ! a run of plain characters written by a loop free of calls (the bake's lookups and glyphs allocated)
         if (.not. (wrap .or. fine)) then
            if (at%baked(bk)%n_index > 0_int32 .and. at%baked(bk)%glyph_cap > 0_int32) then
               call put_glyph_run(text, s, te, at%baked(bk)%index_lookup, at%baked(bk)%n_index, at%baked(bk)%g_adv, &
                                  at%baked(bk)%g_visible, at%baked(bk)%g_box, at%baked(bk)%g_uv, scale, x, y, clip, col, &
                                  dl%vtx, iv, dl%idx, ii, b)
               if (s >= te) exit
            endif
         endif
         if (wrap) then
            if (eol == 0_int32) eol = text_wrap_position(at, f, size, text, s, te - 1_int32, wrap_width - (x - origin_x), &
                                                         flags=fl)
            if (s >= eol) then
               x = origin_x
               y = y + size
               if (y > clip(4)) exit
               eol = 0_int32
               s = text_line_start(text, s, te - 1_int32, fl)
               cycle
            endif
         endif
         c = iand(ichar(text(s:s), int32), 255_int32)
         if (c < 128_int32) then
            s = s + 1_int32
         else
            s = s + text_char_from_utf8(text, s, te - 1_int32, c)
         endif
         if (c < 32_int32) then
            if (c == NL) then
               x = origin_x
               y = y + size
               if (y > clip(4)) exit
               cycle
            endif
            if (c == CR) cycle
         endif
         g = GLYPH_UNUSED ! atlas_find_glyph, a glyph already loaded read in place (no call)
         if (c < at%baked(bk)%n_index) g = at%baked(bk)%index_lookup(c)
         if (g == GLYPH_NOT_FOUND) then
            g = at%baked(bk)%fallback_glyph
         elseif (g == GLYPH_UNUSED) then
            g = atlas_find_glyph(at, bk, c)
         endif
         cw = at%baked(bk)%g_adv(g) * scale
         if (at%baked(bk)%g_visible(g)) then
            x1 = x + at%baked(bk)%g_box(1, g) * scale
            x2 = x + at%baked(bk)%g_box(3, g) * scale
            y1 = y + at%baked(bk)%g_box(2, g) * scale
            y2 = y + at%baked(bk)%g_box(4, g) * scale
            if (x1 <= clip(3) .and. x2 >= clip(1)) then
               u1 = at%baked(bk)%g_uv(1, g)
               v1 = at%baked(bk)%g_uv(2, g)
               u2 = at%baked(bk)%g_uv(3, g)
               v2 = at%baked(bk)%g_uv(4, g)
               if (fine) then
                  if (x1 < clip(1)) then
                     u1 = u1 + (1.0_c_float - (x2 - clip(1)) / (x2 - x1)) * (u2 - u1)
                     x1 = clip(1)
                  endif
                  if (y1 < clip(2)) then
                     v1 = v1 + (1.0_c_float - (y2 - clip(2)) / (y2 - y1)) * (v2 - v1)
                     y1 = clip(2)
                  endif
                  if (x2 > clip(3)) then
                     u2 = u1 + ((clip(3) - x1) / (x2 - x1)) * (u2 - u1)
                     x2 = clip(3)
                  endif
                  if (y2 > clip(4)) then
                     v2 = v1 + ((clip(4) - y1) / (y2 - y1)) * (v2 - v1)
                     y2 = clip(4)
                  endif
                  if (y1 >= y2) then
                     x = x + cw
                     cycle
                  endif
               endif
               associate(vt => dl%vtx(iv))
                  vt%x = x1
                  vt%y = y1
                  vt%u = u1
                  vt%v = v1
                  vt%col = col
               endassociate
               associate(vt => dl%vtx(iv + 1_int32))
                  vt%x = x2
                  vt%y = y1
                  vt%u = u2
                  vt%v = v1
                  vt%col = col
               endassociate
               associate(vt => dl%vtx(iv + 2_int32))
                  vt%x = x2
                  vt%y = y2
                  vt%u = u2
                  vt%v = v2
                  vt%col = col
               endassociate
               associate(vt => dl%vtx(iv + 3_int32))
                  vt%x = x1
                  vt%y = y2
                  vt%u = u1
                  vt%v = v2
                  vt%col = col
               endassociate
               dl%idx(ii) = int(b, c_int)
               dl%idx(ii + 1_int32) = int(b + 1_int32, c_int)
               dl%idx(ii + 2_int32) = int(b + 2_int32, c_int)
               dl%idx(ii + 3_int32) = int(b, c_int)
               dl%idx(ii + 4_int32) = int(b + 2_int32, c_int)
               dl%idx(ii + 5_int32) = int(b + 3_int32, c_int)
               iv = iv + 4_int32
               ii = ii + 6_int32
               b = b + 4_int32
            endif
         endif
         x = x + cw
      enddo
      if (at%tex_version /= version) then ! the texture was replaced: drawn again with its coordinates
         call dl_unreserve(dl, vmax, imax, ii0)
         nr = nr + 1_int32
         if (present(n_restart)) n_restart = nr
         if (present(restart_tex)) then
            if (nr <= ubound(restart_tex, 1, kind=int32)) restart_tex(nr) = at%tex_cur
         endif
         cycle restart
      endif
      call dl_unreserve(dl, vmax - (iv - iv0), imax - (ii - ii0), ii0) ! not past the reservation (in a channel)
      exit restart
   enddo restart
   endsubroutine text_render

   ! private

   pure subroutine measure_run(text, s, ted, adv, nlook, scale, max_width, line_w)
   !< `text_size`'s plain characters from byte s on (printable ASCII whose advance is loaded): their widths added to
   !< line_w as `text_size` adds them, over a plain array and locals with no call (the general loop's calls keep its
   !< state in memory). Stops before byte ted, or before the first other character or the one that reaches
   !< `max_width`, for `text_size` to take.
   character(len=*), intent(in)    :: text       !< Text (UTF-8).
   integer(int32),   intent(inout) :: s          !< Position (the first byte not measured on return).
   integer(int32),   intent(in)    :: ted        !< The byte after the last one measured.
   real(c_float),    intent(in)    :: adv(0:*)   !< The bake's advances by code point (-1: not loaded).
   integer(int32),   intent(in)    :: nlook      !< Code points indexed.
   real(c_float),    intent(in)    :: scale      !< Scale.
   real(c_float),    intent(in)    :: max_width  !< Width at which to stop [pixels].
   real(c_float),    intent(inout) :: line_w     !< The line's width [pixels].
   integer(int32)                  :: p, c       !< Position, code point.
   real(c_float)                   :: w, cw, mw  !< Width, character width, width at which to stop.

   p = s
   w = line_w
   mw = max_width
   do while (p < ted)
      c = iand(ichar(text(p:p), int32), 255_int32)
      if (c < 32_int32 .or. c >= 128_int32 .or. c >= nlook) exit
      cw = adv(c)
      if (cw < 0.0_c_float) exit
      cw = cw * scale
      if (w + cw >= mw) exit
      w = w + cw
      p = p + 1_int32
   enddo
   s = p
   line_w = w
   endsubroutine measure_run

   pure subroutine put_glyph_run(text, s, te, lk, nlk, adv, vis, box, uv, scale, x, y, clip, col, vtx, iv, idx, ii, b)
   !< `text_render`'s plain characters from byte s on (printable ASCII whose glyph is loaded; the text not wrapped nor
   !< finely clipped): their quads written as `text_render` writes them, over plain arrays and locals with no call (the
   !< general loop's calls keep its state in memory); s, x and the room's places advanced. Stops before byte te, or
   !< before the first other character, for `text_render` to take.
   character(len=*),   intent(in)    :: text      !< Text (UTF-8).
   integer(int32),     intent(inout) :: s         !< Position (the first byte not drawn on return).
   integer(int32),     intent(in)    :: te        !< The byte after the last one drawn.
   integer(int32),     intent(in)    :: lk(0:*)   !< The bake's glyphs by code point (`GLYPH_UNUSED`, `GLYPH_NOT_FOUND`).
   integer(int32),     intent(in)    :: nlk       !< Code points indexed.
   real(c_float),      intent(in)    :: adv(*)    !< Its glyphs' advances.
   logical,            intent(in)    :: vis(*)    !< ... visibility.
   real(c_float),      intent(in)    :: box(4, *) !< ... boxes.
   real(c_float),      intent(in)    :: uv(4, *)  !< ... texture coordinates.
   real(c_float),      intent(in)    :: scale     !< Scale.
   real(c_float),      intent(inout) :: x         !< Pen [pixels].
   real(c_float),      intent(in)    :: y         !< Line's top [pixels].
   real(c_float),      intent(in)    :: clip(4)   !< Clip rectangle [pixels].
   integer(c_int32_t), intent(in)    :: col       !< Colour.
   type(draw_vert),    intent(inout) :: vtx(*)    !< The list's vertices.
   integer(int32),     intent(inout) :: iv        !< The next vertex's place.
   integer(c_int),     intent(inout) :: idx(*)    !< The list's indices.
   integer(int32),     intent(inout) :: ii        !< The next index's place.
   integer(int32),     intent(inout) :: b         !< The next vertex, 0-based in its batch.
   integer(int32)                    :: p, c, g, jv, ji, bb !< Position, code point, glyph, places, vertex.
   integer(c_int32_t)                :: cl        !< Colour.
   real(c_float)                     :: xx, cw, x1, x2, y1, y2, c1, c3 !< Pen, advance, quad, clip's sides.
   real(c_float)                     :: yy, sc    !< y and scale (locals: not read again after each vertex's store).

   p = s
   xx = x
   yy = y
   sc = scale
   jv = iv
   ji = ii
   bb = b
   cl = col
   c1 = clip(1)
   c3 = clip(3)
   do while (p < te)
      c = iand(ichar(text(p:p), int32), 255_int32)
      if (c < 32_int32 .or. c >= 128_int32 .or. c >= nlk) exit
      g = lk(c)
      if (g <= 0_int32) exit ! not loaded, or no source has it: text_render's
      p = p + 1_int32
      cw = adv(g) * sc
      if (vis(g)) then
         x1 = xx + box(1, g) * sc
         x2 = xx + box(3, g) * sc
         if (x1 <= c3 .and. x2 >= c1) then
            y1 = yy + box(2, g) * sc
            y2 = yy + box(4, g) * sc
            vtx(jv)%x = x1
            vtx(jv)%y = y1
            vtx(jv)%u = uv(1, g)
            vtx(jv)%v = uv(2, g)
            vtx(jv)%col = cl
            vtx(jv + 1_int32)%x = x2
            vtx(jv + 1_int32)%y = y1
            vtx(jv + 1_int32)%u = uv(3, g)
            vtx(jv + 1_int32)%v = uv(2, g)
            vtx(jv + 1_int32)%col = cl
            vtx(jv + 2_int32)%x = x2
            vtx(jv + 2_int32)%y = y2
            vtx(jv + 2_int32)%u = uv(3, g)
            vtx(jv + 2_int32)%v = uv(4, g)
            vtx(jv + 2_int32)%col = cl
            vtx(jv + 3_int32)%x = x1
            vtx(jv + 3_int32)%y = y2
            vtx(jv + 3_int32)%u = uv(1, g)
            vtx(jv + 3_int32)%v = uv(4, g)
            vtx(jv + 3_int32)%col = cl
            idx(ji) = int(bb, c_int)
            idx(ji + 1_int32) = int(bb + 1_int32, c_int)
            idx(ji + 2_int32) = int(bb + 2_int32, c_int)
            idx(ji + 3_int32) = int(bb, c_int)
            idx(ji + 4_int32) = int(bb + 2_int32, c_int)
            idx(ji + 5_int32) = int(bb + 3_int32, c_int)
            jv = jv + 4_int32
            ji = ji + 6_int32
            bb = bb + 4_int32
         endif
      endif
      xx = xx + cw
   enddo
   s = p
   x = xx
   iv = jv
   ii = ji
   b = bb
   endsubroutine put_glyph_run

   pure function char_class(c) result(k)
   !< A code point's class for word wrapping (Dear ImGui's separator classifiers).
   integer(int32), intent(in) :: c !< Code point.
   integer(int32)             :: k !< Class.

   k = CLASS_OTHER
   if (c < 128_int32) then
      select case (c)
      case (32_int32, 9_int32)
         k = CLASS_BLANK
      case (46_int32, 44_int32, 59_int32, 33_int32, 63_int32, 34_int32) ! . , ; ! ? "
         k = CLASS_PUNCT
      endselect
   elseif (c == 12288_int32 .or. c == 12303_int32) then ! U+3000; U+300F too: Dear ImGui's table for U+3000 to U+300F
      k = CLASS_BLANK                                      ! is cleared to U+300E only, U+300F keeps class 0 (blank)
   elseif (c == 12289_int32 .or. c == 12290_int32) then ! U+3001, U+3002
      k = CLASS_PUNCT
   endif
   endfunction char_class
endmodule figure_ui_font
