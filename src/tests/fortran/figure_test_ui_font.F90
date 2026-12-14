!< figure_test_ui_font, the Fortran core's font atlas and text side by side with Dear ImGui's running atlas.
program figure_test_ui_font
!< figure_test_ui_font, the Fortran core's font atlas and text side by side with Dear ImGui's running atlas.
!<
!< szaghi/figure#15 P17, Implementation B (figure_ui_atlas, figure_ui_font over stb_truetype). The test app's Dear
!< ImGui atlas holds FIGURE's three text fonts (IBM Plex Sans with the Lucide icons and Noto Sans Math merged, IBM Plex
!< Mono likewise, Dear ImGui's ProggyClean likewise: native/figure_native.cpp's `get_font`); the Fortran atlas is given
!< the same sources (their bytes, checked equal to third_party/fonts, and their configurations, read from Dear
!< ImGui's `ImFontConfig`s), but ProggyClean, which it loads itself from its own embedded copy
!< (`atlas_add_font_default_bitmap` with the template native/figure_native.cpp gives Dear ImGui). Checked, bit for bit
!< unless said:
!<
!< 0. the embedded font: the bytes figure_ui_decompress unpacks equal those Dear ImGui unpacked (its source's
!<    `FontData`), every field of the configuration equals Dear ImGui's; the compressed bytes written as base85
!<    (`encode85`) and decoded back (`decode85`) are the same, and a scratch Dear ImGui atlas given that text
!<    (`AddFontFromMemoryCompressedBase85TTF`) unpacks the bytes `atlas_add_font_compressed_base85` unpacks; a stream
!<    with a byte changed is refused (the Adler-32 check);
!< 1. each font's fallback and ellipsis code points;
!< 2. at sizes 13 to 130 (oversampling on and off, the advance-only layout from 128): each bake's ascent and descent,
!<    and for ASCII, tab, Latin-1, the code points FIGURE's docs use, icons, and missing ones (the fallback): each
!<    glyph's code point, source, visibility, advance and box, its rectangle's size and its pixels (Dear ImGui's
!<    texture read at its glyph's rectangle, the Fortran one at its own);
!< 3. the white pixels and cursors, the lines' and the corners' pictures (every byte), their texture coordinates mapped
!<    to texels in each atlas (to 1e-3 texel), the lines' 1 / width exactly;
!< 4. `text_size` against `ImFont::CalcTextSizeA` for a few hundred strings (words, punctuation, blanks, tabs, new
!<    lines, non-ASCII, missing and invalid UTF-8), unwrapped and wrapped at several widths, stopped at a width (the
!<    byte reached equal too);
!< 5. `text_add` against `ImDrawList::AddText` for those strings at several positions, colours, wrap widths, clip
!<    rectangles and fine clip rectangles, and a 12000-byte text: the number of vertices and indices, the indices
!<    (relative to the first vertex), every position and colour bit for bit, and the texture coordinates mapped to
!<    texels through each atlas's glyph rectangle (exact for unclipped glyphs, to 1e-3 texel for clipped ones).
!< 6. the texture handed out (`atlas_texture`) is the atlas' pixels, and the same through its reference
!<    (`atlas_texture_from_ref`);
!< 7. B alone: a glyph draws the same pixels, to one level, wherever its atlas packed it (`check_placement`): both
!<    atlases pad a rectangle on its right and bottom only, so a glyph at the left column or the top row has no
!<    padding texel there, and the renderers sample the atlas with a transparent border past its edges
!<    (figure_render's `border`), which stands for that padding.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, c_int16_t, c_int32_t,  &
                                        c_int64_t, c_intptr_t, c_long_long, c_loc, c_null_ptr, c_ptr, c_associated
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_cimgui, only : igGetWindowDrawList, igGetDrawListSharedData, igGetFont, im_vec2
use figure_drawlist, only : draw_list, draw_vert, dl_reset
use figure_render, only : render_texture, render_frame, RENDER_DRAW
use figure_render_cpu, only : cpu_renderer
use figure_ui_atlas, only : font_atlas, font_config, atlas_init, atlas_add_font, atlas_new_frame, atlas_baked, &
                            atlas_set_density, atlas_find_glyph, atlas_rect, atlas_texture, RECT_INVALID, &
                            atlas_add_font_default_bitmap, atlas_add_font_compressed_base85, atlas_bind_refs, &
                            atlas_texture_from_ref, atlas_destroy
use figure_ui_decompress, only : decode85_size, decode85, encode85_size, encode85, stb_decompress_length, &
                                 stb_decompress
use figure_ui_proggy, only : PROGGY_CLEAN_COMPRESSED, PROGGY_CLEAN_COMPRESSED_SIZE, PROGGY_CLEAN_TTF_SIZE
use figure_ui_font, only : text_size, text_add, TEXT_NO_PIXEL_SNAP
use figure_ui_render, only : ui_texture_of

implicit none

type, bind(C) :: im_vector
   !< `ImVector`: size, capacity, data.
   integer(c_int) :: size = 0_c_int     !< Size.
   integer(c_int) :: capacity = 0_c_int !< Capacity.
   type(c_ptr)    :: data               !< Data.
endtype im_vector

type, bind(C) :: dear_atlas
   !< `ImFontAtlas`'s first members (imgui.h, 1.93).
   integer(c_int)     :: flags, tex_desired_format, tex_glyph_padding !< Flags, format, padding.
   integer(c_int)     :: tex_min_w, tex_min_h, tex_max_w, tex_max_h  !< Texture limits.
   type(c_ptr)        :: user_data                                   !< UserData.
   type(c_ptr)        :: texref_data                                 !< TexRef._TexData.
   integer(c_int64_t) :: texref_id                                   !< TexRef._TexID.
   type(c_ptr)        :: tex_data                                    !< TexData.
   type(im_vector)    :: tex_list                                    !< TexList.
   logical(c_bool)    :: locked, has_textures, built, use_colors     !< Locked, RendererHasTextures, ...
   real(c_float)      :: uv_scale(2)                                 !< TexUvScale.
   real(c_float)      :: uv_white(2)                                 !< TexUvWhitePixel.
   type(im_vector)    :: fonts                                       !< Fonts.
   type(im_vector)    :: sources                                     !< Sources.
endtype dear_atlas

type, bind(C) :: dear_font
   !< `ImFont`'s first members.
   type(c_ptr)        :: last_baked, owner_atlas  !< LastBaked, OwnerAtlas.
   integer(c_int)     :: flags                    !< Flags.
   real(c_float)      :: density                  !< CurrentRasterizerDensity.
   integer(c_int)     :: font_id                  !< FontId.
   real(c_float)      :: legacy_size              !< LegacySize.
   type(im_vector)    :: sources                  !< Sources.
   integer(c_int16_t) :: ellipsis_char            !< EllipsisChar.
   integer(c_int16_t) :: fallback_char            !< FallbackChar.
   integer(c_int8_t)  :: used8k(1)                !< Used8kPagesMap.
   logical(c_bool)    :: ellipsis_auto_bake       !< EllipsisAutoBake.
endtype dear_font

type, bind(C) :: dear_config
   !< `ImFontConfig`.
   character(kind=c_char) :: name(40)                       !< Name.
   type(c_ptr)            :: font_data                      !< FontData.
   integer(c_int)         :: font_data_size                 !< FontDataSize.
   logical(c_bool)        :: owned, merge_mode, pixel_snap_h !< FontDataOwnedByAtlas, MergeMode, PixelSnapH.
   integer(c_int8_t)      :: oversample_h, oversample_v     !< OversampleH, OversampleV.
   integer(c_int16_t)     :: ellipsis_char                  !< EllipsisChar.
   real(c_float)          :: size_pixels                    !< SizePixels.
   type(c_ptr)            :: glyph_ranges, exclude_ranges   !< GlyphRanges, GlyphExcludeRanges.
   real(c_float)          :: glyph_offset(2)                !< GlyphOffset.
   real(c_float)          :: min_adv, max_adv, extra_adv    !< GlyphMin/Max/ExtraAdvanceX.
   integer(c_int)         :: font_no, loader_flags          !< FontNo, FontLoaderFlags.
   real(c_float)          :: multiply, density, extra_scale !< RasterizerMultiply, RasterizerDensity, ExtraSizeScale.
   integer(c_int)         :: flags                          !< Flags.
   type(c_ptr)            :: dst_font, loader, loader_data  !< DstFont, FontLoader, FontLoaderData.
endtype dear_config

type, bind(C) :: dear_baked
   !< `ImFontBaked`.
   type(im_vector)    :: index_advance                  !< IndexAdvanceX.
   real(c_float)      :: fallback_advance, size, density !< FallbackAdvanceX, Size, RasterizerDensity.
   type(im_vector)    :: index_lookup, glyphs           !< IndexLookup, Glyphs.
   integer(c_int)     :: fallback_index                 !< FallbackGlyphIndex.
   real(c_float)      :: ascent, descent                !< Ascent, Descent.
   integer(c_int)     :: bits                           !< MetricsTotalSurface, WantDestroy, ...
   integer(c_int)     :: last_used_frame, baked_id      !< LastUsedFrame, BakedId.
   type(c_ptr)        :: owner_font, loader_datas       !< OwnerFont, FontLoaderDatas.
endtype dear_baked

type, bind(C) :: dear_glyph
   !< `ImFontGlyph`.
   integer(c_int) :: bits                   !< Colored:1, Visible:1, SourceIdx:4, Codepoint:26.
   real(c_float)  :: adv, x0, y0, x1, y1    !< AdvanceX, X0, Y0, X1, Y1.
   real(c_float)  :: u0, v0, u1, v1         !< U0, V0, U1, V1.
   integer(c_int) :: pack_id                !< PackId.
endtype dear_glyph

type, bind(C) :: dear_texture
   !< `ImTextureData`'s first members.
   integer(c_int)     :: unique_id, status         !< UniqueID, Status.
   type(c_ptr)        :: backend_data, queue_data  !< BackendUserData, QueueUserData.
   integer(c_int64_t) :: tex_id                    !< TexID.
   integer(c_int)     :: format, width, height, bpp !< Format, Width, Height, BytesPerPixel.
   type(c_ptr)        :: pixels                    !< Pixels.
endtype dear_texture

type, bind(C) :: dear_rect
   !< `ImFontAtlasRect`.
   integer(c_int16_t) :: x, y, w, h  !< Rectangle (unsigned).
   real(c_float)      :: uv(4)       !< uv0, uv1.
endtype dear_rect

type, bind(C) :: dear_list
   !< `ImDrawList`'s first members.
   type(im_vector) :: cmd, idx, vtx !< CmdBuffer, IdxBuffer, VtxBuffer.
   integer(c_int)  :: flags         !< Flags.
endtype dear_list

type, bind(C) :: dear_shared
   !< `ImDrawListSharedData`'s first members.
   real(c_float) :: uv_white(2)           !< TexUvWhitePixel.
   type(c_ptr)   :: uv_lines, uv_corners  !< TexUvLines, TexUvCorners.
endtype dear_shared

interface
   function ImFont_GetFontBaked(self, size, density) result(res) bind(C, name='ImFont_GetFontBaked')
   !< `ImFont::GetFontBaked`.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr), value   :: self    !< Font.
   real(c_float), value :: size    !< Size.
   real(c_float), value :: density !< Density (-1: the font's).
   type(c_ptr)          :: res     !< `ImFontBaked*`.
   endfunction ImFont_GetFontBaked

   function ImFontBaked_FindGlyph(self, c) result(res) bind(C, name='ImFontBaked_FindGlyph')
   !< `ImFontBaked::FindGlyph`.
   import :: c_int16_t, c_ptr
   implicit none
   type(c_ptr), value        :: self !< Baked size.
   integer(c_int16_t), value :: c    !< Code point (`ImWchar`).
   type(c_ptr)               :: res  !< `ImFontGlyph*`.
   endfunction ImFontBaked_FindGlyph

   function ImFont_CalcTextSizeA(self, size, max_width, wrap_width, text_begin, text_end, out_remaining) result(res) &
      bind(C, name='ImFont_CalcTextSizeA')
   !< `ImFont::CalcTextSizeA`.
   import :: c_float, c_ptr, im_vec2
   implicit none
   type(c_ptr), value   :: self          !< Font.
   real(c_float), value :: size          !< Size.
   real(c_float), value :: max_width     !< Width at which to stop.
   real(c_float), value :: wrap_width    !< Wrap width.
   type(c_ptr), value   :: text_begin    !< Text.
   type(c_ptr), value   :: text_end      !< Its end.
   type(c_ptr), value   :: out_remaining !< `const char**` or null.
   type(im_vec2)        :: res           !< Size.
   endfunction ImFont_CalcTextSizeA

   subroutine ImDrawList_AddText_FontPtr(self, font, font_size, pos, col, text_begin, text_end, wrap_width, fine_clip) &
      bind(C, name='ImDrawList_AddText_FontPtr')
   !< `ImDrawList::AddText(ImFont*, ...)`.
   import :: c_float, c_int32_t, c_ptr, im_vec2
   implicit none
   type(c_ptr), value        :: self       !< Draw list.
   type(c_ptr), value        :: font       !< Font.
   real(c_float), value      :: font_size  !< Size.
   type(im_vec2), value      :: pos        !< Position.
   integer(c_int32_t), value :: col        !< Colour.
   type(c_ptr), value        :: text_begin !< Text.
   type(c_ptr), value        :: text_end   !< Its end.
   real(c_float), value      :: wrap_width !< Wrap width.
   type(c_ptr), value        :: fine_clip  !< `const ImVec4*` or null.
   endsubroutine ImDrawList_AddText_FontPtr

   function ImFontAtlas_GetCustomRect(self, id, out_r) result(ok) bind(C, name='ImFontAtlas_GetCustomRect')
   !< `ImFontAtlas::GetCustomRect`.
   import :: c_bool, c_int, c_ptr, dear_rect
   implicit none
   type(c_ptr), value     :: self  !< Atlas.
   integer(c_int), value  :: id    !< Rectangle id.
   type(dear_rect)        :: out_r !< Rectangle.
   logical(c_bool)        :: ok    !< Found.
   endfunction ImFontAtlas_GetCustomRect

   subroutine ImDrawList_PushClipRect(self, cmin, cmax, intersect) bind(C, name='ImDrawList_PushClipRect')
   !< `ImDrawList::PushClipRect`.
   import :: c_bool, c_ptr, im_vec2
   implicit none
   type(c_ptr), value     :: self      !< Draw list.
   type(im_vec2), value   :: cmin      !< Upper-left corner.
   type(im_vec2), value   :: cmax      !< Lower-right corner.
   logical(c_bool), value :: intersect !< Intersect with the current one.
   endsubroutine ImDrawList_PushClipRect

   subroutine ImDrawList_PopClipRect(self) bind(C, name='ImDrawList_PopClipRect')
   !< `ImDrawList::PopClipRect`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< Draw list.
   endsubroutine ImDrawList_PopClipRect

   function ImFontAtlas_ImFontAtlas() result(res) bind(C, name='ImFontAtlas_ImFontAtlas')
   !< `new ImFontAtlas()`.
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< Atlas.
   endfunction ImFontAtlas_ImFontAtlas

   subroutine ImFontAtlas_destroy(self) bind(C, name='ImFontAtlas_destroy')
   !< `delete atlas`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< Atlas.
   endsubroutine ImFontAtlas_destroy

   function ImFontAtlas_AddFontFromMemoryCompressedBase85TTF(self, text, size, cfg, ranges) result(res) &
      bind(C, name='ImFontAtlas_AddFontFromMemoryCompressedBase85TTF')
   !< `ImFontAtlas::AddFontFromMemoryCompressedBase85TTF`.
   import :: c_char, c_float, c_ptr
   implicit none
   type(c_ptr), value     :: self    !< Atlas.
   character(kind=c_char) :: text(*) !< Base85 text, NUL-terminated.
   real(c_float), value   :: size    !< Size [pixels].
   type(c_ptr), value     :: cfg     !< `const ImFontConfig*` or null.
   type(c_ptr), value     :: ranges  !< Glyph ranges or null.
   type(c_ptr)            :: res     !< `ImFont*`.
   endfunction ImFontAtlas_AddFontFromMemoryCompressedBase85TTF
endinterface

integer(int32), parameter :: W = 800_int32        !< Display width [pixels].
integer(int32), parameter :: H = 600_int32        !< Display height [pixels].
integer(int32), parameter :: NFONT = 3_int32      !< Fonts.
integer(int32), parameter :: NSTR = 320_int32     !< Strings.
integer(int32), parameter :: NVOC = 52_int32      !< Words of the vocabulary.
integer(int32), parameter :: NSWEEP = 8_int32     !< Wrap widths swept per string.
integer(int32), parameter :: SLEN = 700_int32     !< Room per string [bytes].
integer(int32), parameter :: LONG_LEN = 12000_int32 !< The long text [bytes].
real(c_float),  parameter :: TOL = 1.0e-3_c_float !< Texel tolerance of clipped coordinates.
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
type(app_object)          :: app                    !< Application.
type(font_atlas), target  :: at                     !< The Fortran atlas.
type(draw_list)           :: dl                     !< The Fortran draw list.
type(draw_list), target   :: edl                    !< The draw list of the placement check (its pictures read it).
type(c_ptr)               :: dfont(NFONT)           !< Dear ImGui's fonts.
integer(int32)            :: bfont(NFONT)           !< The Fortran atlas' fonts.
type(c_ptr)               :: datlas                 !< Dear ImGui's atlas.
character(len=SLEN), target :: strs(NSTR)           !< Strings.
integer(int32)            :: slens(NSTR)            !< Their lengths [bytes].
character(len=LONG_LEN), target :: long_text        !< The long text.
integer(int32)            :: cps(400)               !< Code points checked.
character(len=40)         :: voc(NVOC)              !< The strings' vocabulary.
integer(int32)            :: vl(NVOC)               !< Its words' lengths.
integer(int32)            :: ncp                    !< ...
integer(int64)            :: nfail                  !< Failures.
integer(int64)            :: nglyph, nsize, nvtx, ntext, nclip !< Checks made.
real(c_float)             :: max_tex_diff           !< Largest texel difference of clipped coordinates.
integer(int32)            :: i, k, f                !< Counters.

nfail = 0_int64
nglyph = 0_int64
nsize = 0_int64
nvtx = 0_int64
ntext = 0_int64
nclip = 0_int64
max_tex_diff = 0.0_c_float
call make_code_points()
call make_strings()
call app%init_headless(W, H)
call app%set_font('plex-mono')
call app%set_font('proggy')
call app%set_font('plex-sans', 15.0_real64)
call begin_frame()
call find_fonts()
call build_fortran_atlas()
call check_base85()
call end_frame()
! 1-2: glyphs
do f = 1_int32, NFONT
   do k = 1_int32, size(GLYPH_SIZES, kind=int32)
      if (f > 1_int32 .and. GLYPH_SIZES(k) > 40.0_c_float) cycle
      call begin_frame()
      call check_glyphs(f, GLYPH_SIZES(k))
      call end_frame()
   enddo
enddo
! 3: the atlas' own pictures
call begin_frame()
call check_pictures()
call end_frame()
! 4: text sizes
do f = 1_int32, NFONT
   call begin_frame()
   do k = 1_int32, size(SIZE_SIZES, kind=int32)
      call check_sizes(f, SIZE_SIZES(k))
   enddo
   call end_frame()
enddo
! 5: text drawn
do f = 1_int32, NFONT
   do k = 1_int32, size(RENDER_SIZES, kind=int32)
      call begin_frame()
      call check_render(f, RENDER_SIZES(k), k)
      call end_frame()
   enddo
enddo
call begin_frame()
call check_long()
call end_frame()
! 6: the texture handed out
call check_texture()
! 7: a glyph drawn the same wherever it is packed
call check_placement()
write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_font: strings, bytes ', sum(int(slens, int64)), ', checksum ', &
   strings_checksum()
write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,ES10.3)') 'figure_test_ui_font: glyphs ', nglyph, ', sizes ', nsize, &
   ', texts drawn ', ntext, ', vertices ', nvtx, ', clipped quads ', nclip, ', largest clipped texel difference ', &
   max_tex_diff
if (.not. app%next_frame()) error stop 'figure_test_ui_font: next_frame returned false headless'
call app%destroy()
i = 0_int32
if (nfail > 0_int64) then
   write(output_unit, '(A,I0,A)') 'figure_test_ui_font: ', nfail, ' failures'
   error stop 1
endif
write(output_unit, '(A)') 'figure_test_ui_font: passed'

contains
   subroutine begin_frame()
   !< A new frame on both sides, the test window open.
   logical :: shown !< The window is shown.

   if (.not. app%next_frame()) error stop 'figure_test_ui_font: next_frame returned false headless'
   call atlas_new_frame(at)
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   shown = ig_begin('ui font', flags=ImGuiWindowFlags_NoDecoration)
   endsubroutine begin_frame

   subroutine end_frame()
   !< The test window closed.

   call ig_end()
   endsubroutine end_frame

   subroutine fail(msg)
   !< A failure reported (the first 60 printed).
   character(len=*), intent(in) :: msg !< What failed.

   nfail = nfail + 1_int64
   if (nfail <= 60_int64) write(output_unit, '(A)') 'FAIL: '//msg
   endsubroutine fail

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

   function cname(name) result(s)
   !< A C name (NUL-terminated array) as a string.
   character(kind=c_char), intent(in) :: name(:) !< Name.
   character(len=:), allocatable      :: s       !< String.
   integer(int32)                     :: k       !< Counter.

   s = ''
   do k = 1_int32, size(name, kind=int32)
      if (name(k) == achar(0)) exit
      s = s//name(k)
   enddo
   endfunction cname

   subroutine find_fonts()
   !< Dear ImGui's three fonts, by their first source's name.
   type(dear_font),   pointer :: fp      !< A font.
   type(dear_atlas),  pointer :: ap      !< The atlas.
   type(dear_config), pointer :: cp      !< A source.
   type(c_ptr),       pointer :: fl(:), sl(:) !< Fonts, sources.
   integer(int32)             :: k, j    !< Counters.

   call c_f_pointer(igGetFont(), fp)
   datlas = fp%owner_atlas
   call c_f_pointer(datlas, ap)
   call c_f_pointer(ap%fonts%data, fl, [ap%fonts%size])
   dfont = c_null_ptr
   do k = 1_int32, int(ap%fonts%size, int32)
      call c_f_pointer(fl(k), fp)
      call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
      call c_f_pointer(sl(1), cp)
      do j = 1_int32, NFONT
         if (cname(cp%name) == trim(FONT_NAMES(j))) dfont(j) = fl(k)
      enddo
   enddo
   do j = 1_int32, NFONT
      if (.not. c_associated(dfont(j))) error stop 'figure_test_ui_font: a font of Dear ImGui not found'
   enddo
   endsubroutine find_fonts

   subroutine build_fortran_atlas()
   !< The Fortran atlas given Dear ImGui's sources (bytes and configuration); the bytes checked against the files.
   type(dear_font),   pointer :: fp      !< A font.
   type(dear_config), pointer :: cp      !< A source.
   type(c_ptr),       pointer :: sl(:)   !< Sources.
   integer(c_int8_t), pointer :: bytes(:) !< A source's bytes.
   type(font_config)          :: cfg     !< Configuration.
   integer(int32)             :: k, j, g !< Counters, font.
   character(len=:), allocatable :: nm   !< A source's name.

   call atlas_init(at)
   do k = 1_int32, NFONT
      call c_f_pointer(dfont(k), fp)
      call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
      do j = 1_int32, int(fp%sources%size, int32)
         call c_f_pointer(sl(j), cp)
         call c_f_pointer(cp%font_data, bytes, [cp%font_data_size])
         nm = cname(cp%name)
         if (c_associated(cp%exclude_ranges)) call fail('a source has exclude ranges: '//nm)
         cfg = font_config()
         cfg%name = nm
         cfg%merge_mode = logical(cp%merge_mode)
         cfg%pixel_snap_h = logical(cp%pixel_snap_h)
         cfg%oversample_h = int(cp%oversample_h, int32)
         cfg%oversample_v = int(cp%oversample_v, int32)
         cfg%ellipsis_char = iand(int(cp%ellipsis_char, int32), 65535_int32)
         cfg%size_pixels = cp%size_pixels
         cfg%glyph_offset = cp%glyph_offset
         cfg%glyph_min_advance_x = cp%min_adv
         cfg%glyph_max_advance_x = cp%max_adv
         cfg%glyph_extra_advance_x = cp%extra_adv
         cfg%font_no = int(cp%font_no, int32)
         cfg%rasterizer_multiply = cp%multiply
         cfg%rasterizer_density = cp%density
         cfg%extra_size_scale = cp%extra_scale
         cfg%flags = int(cp%flags, int32)
         if (cfg%merge_mode) cfg%dst_font = bfont(k)
         call check_file(nm, bytes)
         if (nm == 'ProggyClean.ttf') then ! B's own copy, the template figure_native.cpp gives Dear ImGui
            g = add_proggy(cp, bytes)
         else
            g = atlas_add_font(at, bytes, 0.0_c_float, cfg)
         endif
         if (g == 0_int32) error stop 'figure_test_ui_font: a source not added'
         if (j == 1_int32) bfont(k) = g
         if (g /= bfont(k)) call fail('a merged source went to another font: '//nm)
      enddo
      call atlas_set_density(at, bfont(k), fp%density)
      if (at%font(bfont(k))%fallback_char /= iand(int(fp%fallback_char, int32), 65535_int32)) &
         call fail('fallback code point of '//FONT_NAMES(k))
      if (at%font(bfont(k))%ellipsis_char /= iand(int(fp%ellipsis_char, int32), 65535_int32)) &
         call fail('ellipsis code point of '//FONT_NAMES(k))
      if (at%font(bfont(k))%ellipsis_auto_bake .neqv. logical(fp%ellipsis_auto_bake)) &
         call fail('ellipsis baked of '//FONT_NAMES(k))
      write(output_unit, '(A,A,A,I0,A,Z4,A,Z4,A,L1)') 'figure_test_ui_font: ', trim(FONT_NAMES(k)), ', sources ', &
         at%font(bfont(k))%nsrc, ', fallback U+', at%font(bfont(k))%fallback_char, ', ellipsis U+', &
         at%font(bfont(k))%ellipsis_char, ' baked ', at%font(bfont(k))%ellipsis_auto_bake
   enddo
   endsubroutine build_fortran_atlas

   function add_proggy(cp, bytes) result(g)
   !< ProggyClean added from B's embedded copy (`atlas_add_font_default_bitmap`) with figure_native.cpp's template
   !< (`GlyphMaxAdvanceX` and `SizePixels` set, the rest default); its bytes and configuration checked against Dear
   !< ImGui's source.
   type(dear_config), intent(in) :: cp       !< Dear ImGui's source.
   integer(c_int8_t), intent(in) :: bytes(:) !< Its bytes (Dear ImGui's unpacking).
   integer(int32)                :: g        !< The font.
   type(font_config)             :: tpl      !< Template.
   integer(int32)                :: s        !< B's source.

   tpl = font_config()
   tpl%glyph_max_advance_x = cp%max_adv
   tpl%size_pixels = cp%size_pixels
   g = atlas_add_font_default_bitmap(at, tpl)
   if (g == 0_int32) error stop 'figure_test_ui_font: ProggyClean not added'
   s = at%nsrc
   write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_font: ProggyClean, compressed ', &
      PROGGY_CLEAN_COMPRESSED_SIZE, ' bytes, unpacked by B ', size(at%src(s)%data), ', by Dear ImGui ', size(bytes)
   if (size(at%src(s)%data) /= size(bytes) .or. size(bytes) /= PROGGY_CLEAN_TTF_SIZE) then
      call fail('ProggyClean: unpacked size')
   elseif (any(at%src(s)%data /= bytes)) then
      call fail('ProggyClean: unpacked bytes')
   endif
   associate(c => at%src(s)%cfg)
      if (c%name /= cname(cp%name)) call fail('ProggyClean: name')
      if (c%merge_mode .neqv. logical(cp%merge_mode)) call fail('ProggyClean: merge mode')
      if (c%pixel_snap_h .neqv. logical(cp%pixel_snap_h)) call fail('ProggyClean: pixel snap')
      if (c%oversample_h /= int(cp%oversample_h, int32)) call fail('ProggyClean: oversample h')
      if (c%oversample_v /= int(cp%oversample_v, int32)) call fail('ProggyClean: oversample v')
      if (c%ellipsis_char /= iand(int(cp%ellipsis_char, int32), 65535_int32)) call fail('ProggyClean: ellipsis')
      if (c%size_pixels /= cp%size_pixels) call fail('ProggyClean: size')
      if (any(c%glyph_offset /= cp%glyph_offset)) call fail('ProggyClean: glyph offset')
      if (c%glyph_min_advance_x /= cp%min_adv) call fail('ProggyClean: least advance')
      if (c%glyph_max_advance_x /= cp%max_adv) call fail('ProggyClean: greatest advance')
      if (c%glyph_extra_advance_x /= cp%extra_adv) call fail('ProggyClean: extra advance')
      if (c%font_no /= int(cp%font_no, int32)) call fail('ProggyClean: font number')
      if (c%rasterizer_multiply /= cp%multiply) call fail('ProggyClean: multiply')
      if (c%rasterizer_density /= cp%density) call fail('ProggyClean: density')
      if (c%extra_size_scale /= cp%extra_scale) call fail('ProggyClean: extra scale')
      if (c%flags /= int(cp%flags, int32)) call fail('ProggyClean: flags')
   endassociate
   endfunction add_proggy

   subroutine check_base85()
   !< The compressed font as base85 text and back; Dear ImGui's and B's unpacking of the text (each in a scratch atlas)
   !< equal; a damaged stream refused.
   type(font_atlas), target       :: bt       !< B's scratch atlas.
   type(font_config)              :: cfg      !< Configuration.
   type(c_ptr)                    :: da, df   !< Dear ImGui's scratch atlas, its font.
   type(dear_font),   pointer     :: fp       !< The font.
   type(dear_config), pointer     :: cp       !< Its source.
   type(c_ptr),       pointer     :: sl(:)    !< Sources.
   integer(c_int8_t), pointer     :: dbytes(:) !< Dear ImGui's unpacked bytes.
   character(len=:), allocatable  :: text     !< Base85 text.
   character(kind=c_char), allocatable :: ctext(:) !< ... NUL-terminated.
   integer(c_int8_t), allocatable :: back(:), out(:), bad(:) !< Decoded, unpacked, damaged.
   integer(int32)                 :: n, k, g, olen !< Sizes, counter, font, unpacked length.

   n = encode85_size(PROGGY_CLEAN_COMPRESSED_SIZE)
   allocate(character(len=n) :: text)
   call encode85(PROGGY_CLEAN_COMPRESSED, text)
   if (decode85_size(text) /= ((PROGGY_CLEAN_COMPRESSED_SIZE + 3_int32) / 4_int32) * 4_int32) &
      call fail('base85: decoded size')
   allocate(back(decode85_size(text)))
   call decode85(text, back)
   if (any(back(1:PROGGY_CLEAN_COMPRESSED_SIZE) /= PROGGY_CLEAN_COMPRESSED)) call fail('base85: round trip')
   if (index(text, achar(92)) > 0) call fail('base85: a backslash written')
   ! Dear ImGui's unpacking of the text against B's
   allocate(ctext(n + 1_int32))
   do k = 1_int32, n
      ctext(k) = text(k:k)
   enddo
   ctext(n + 1_int32) = achar(0)
   da = ImFontAtlas_ImFontAtlas()
   df = ImFontAtlas_AddFontFromMemoryCompressedBase85TTF(da, ctext, 13.0_c_float, c_null_ptr, c_null_ptr)
   if (.not. c_associated(df)) then
      call fail('base85: Dear ImGui did not add the font')
   else
      call c_f_pointer(df, fp)
      call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
      call c_f_pointer(sl(1), cp)
      call c_f_pointer(cp%font_data, dbytes, [cp%font_data_size])
      cfg = font_config()
      call atlas_init(bt)
      g = atlas_add_font_compressed_base85(bt, text, 13.0_c_float, cfg)
      if (g == 0_int32) then
         call fail('base85: B did not add the font')
      elseif (size(bt%src(1)%data) /= size(dbytes)) then
         call fail('base85: unpacked sizes')
      elseif (any(bt%src(1)%data /= dbytes)) then
         call fail('base85: unpacked bytes')
      endif
      write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_font: base85 text ', n, ' characters, unpacked by B ', &
         size(bt%src(1)%data), ', by Dear ImGui ', size(dbytes)
   endif
   call ImFontAtlas_destroy(da)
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

   function wchar(c) result(w)
   !< A code point as `ImWchar` (unsigned 16 bits in a signed integer).
   integer(int32), intent(in) :: c !< Code point.
   integer(c_int16_t)         :: w !< `ImWchar`.

   w = int(iand(c, 65535_int32) - 65536_int32 * (iand(c, 65535_int32) / 32768_int32), c_int16_t)
   endfunction wchar

   function dear_tex() result(tp)
   !< Dear ImGui's current texture.
   type(dear_texture), pointer :: tp !< Texture.
   type(dear_atlas),   pointer :: ap !< Atlas.

   call c_f_pointer(datlas, ap)
   call c_f_pointer(ap%tex_data, tp)
   endfunction dear_tex

   function dear_pixel(tp, x, y, ch) result(b)
   !< A byte of Dear ImGui's texture.
   type(dear_texture), intent(in) :: tp   !< Texture.
   integer(int32),     intent(in) :: x, y !< Pixel.
   integer(int32),     intent(in) :: ch   !< Channel (0-based).
   integer(int32)                 :: b    !< Byte, 0 to 255.
   integer(c_int8_t), pointer     :: px(:) !< Pixels.

   call c_f_pointer(tp%pixels, px, [tp%width * tp%height * tp%bpp])
   b = iand(int(px((y * tp%width + x) * tp%bpp + ch + 1_int32), int32), 255_int32)
   endfunction dear_pixel

   function fortran_pixel(x, y, ch) result(b)
   !< A byte of the Fortran texture.
   integer(int32), intent(in) :: x, y !< Pixel.
   integer(int32), intent(in) :: ch   !< Channel (0-based).
   integer(int32)             :: b    !< Byte, 0 to 255.

   b = iand(int(at%tex(at%tex_cur)%pixels((y * at%tex_w + x) * at%bpp + ch + 1_int32), int32), 255_int32)
   endfunction fortran_pixel

   function blocks_equal(dx, dy, bx, by, bw, bh) result(ok)
   !< A block of Dear ImGui's texture equals one of the Fortran texture (every channel).
   integer(int32), intent(in) :: dx, dy, bx, by, bw, bh !< Dear ImGui's and the Fortran origin, size.
   logical                    :: ok                     !< Equal.
   type(dear_texture), pointer :: tp                    !< Dear ImGui's texture.
   integer(int32)             :: i, j, ch               !< Counters.

   tp => dear_tex()
   ok = tp%bpp == at%bpp
   if (.not. ok) return
   do j = 0_int32, bh - 1_int32
      do i = 0_int32, bw - 1_int32
         do ch = 0_int32, at%bpp - 1_int32
            if (dear_pixel(tp, dx + i, dy + j, ch) /= fortran_pixel(bx + i, by + j, ch)) then
               ok = .false.
               return
            endif
         enddo
      enddo
   enddo
   endfunction blocks_equal

   subroutine check_glyphs(k, size)
   !< Every code point's glyph of font k at a size: metrics, rectangle and pixels.
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   type(dear_baked), pointer  :: bp   !< Dear ImGui's bake.
   type(dear_glyph), pointer  :: gp   !< Its glyph.
   type(dear_glyph)           :: dg   !< ... copied.
   type(dear_rect)            :: r    !< Its rectangle.
   type(c_ptr)                :: baked !< Dear ImGui's bake.
   integer(int32)             :: bk, g, j, x, y, rw, rh !< The Fortran bake, glyph, counter, rectangle.
   logical                    :: found !< Rectangle found.
   character(len=96)          :: what  !< Case.

   baked = ImFont_GetFontBaked(dfont(k), size, -1.0_c_float)
   call c_f_pointer(baked, bp)
   bk = atlas_baked(at, bfont(k), size)
   write(what, '(A,A,F6.1)') trim(FONT_NAMES(k)), ' at ', size
   if (bp%size /= at%baked(bk)%size .or. bp%density /= at%baked(bk)%density) call fail('bake size of '//trim(what))
   if (bp%ascent /= at%baked(bk)%ascent .or. bp%descent /= at%baked(bk)%descent) call fail('ascent of '//trim(what))
   do j = 1_int32, ncp
      gp => null()
      call c_f_pointer(ImFontBaked_FindGlyph(baked, wchar(cps(j))), gp)
      dg = gp
      g = atlas_find_glyph(at, bk, cps(j))
      nglyph = nglyph + 1_int64
      if (ishft(dg%bits, -6) /= at%baked(bk)%g_cp(g) .or. iand(ishft(dg%bits, -2), 15_c_int) /= at%baked(bk)%g_src(g) &
          .or. ((iand(ishft(dg%bits, -1), 1_c_int) /= 0_c_int) .neqv. at%baked(bk)%g_visible(g))) then
         call fail_glyph('identity', what, cps(j), dg, bk, g)
         cycle
      endif
      if (dg%adv /= at%baked(bk)%g_adv(g) .or. dg%x0 /= at%baked(bk)%g_box(1, g) .or. &
          dg%y0 /= at%baked(bk)%g_box(2, g) .or. dg%x1 /= at%baked(bk)%g_box(3, g) .or. &
          dg%y1 /= at%baked(bk)%g_box(4, g)) then
         call fail_glyph('metrics', what, cps(j), dg, bk, g)
         cycle
      endif
      if (dg%pack_id == -1_c_int .neqv. at%baked(bk)%g_pack(g) == RECT_INVALID) then
         call fail_glyph('rectangle', what, cps(j), dg, bk, g)
         cycle
      endif
      if (dg%pack_id == -1_c_int) cycle
      if (.not. ImFontAtlas_GetCustomRect(datlas, dg%pack_id, r)) then
         call fail_glyph('Dear ImGui rectangle', what, cps(j), dg, bk, g)
         cycle
      endif
      call atlas_rect(at, at%baked(bk)%g_pack(g), x, y, rw, rh, found)
      if (.not. found .or. rw /= u16(r%w) .or. rh /= u16(r%h)) then
         call fail_glyph('rectangle size', what, cps(j), dg, bk, g)
         cycle
      endif
      if (.not. blocks_equal(u16(r%x), u16(r%y), x, y, rw, rh)) call fail_glyph('pixels', what, cps(j), dg, bk, g)
   enddo
   endsubroutine check_glyphs

   subroutine fail_glyph(kind, what, c, dg, bk, g)
   !< A glyph's failure, with both sides' numbers.
   character(len=*), intent(in) :: kind  !< What differs.
   character(len=*), intent(in) :: what  !< Font and size.
   integer(int32),   intent(in) :: c     !< Code point.
   type(dear_glyph), intent(in) :: dg    !< Dear ImGui's glyph.
   integer(int32),   intent(in) :: bk, g !< The Fortran glyph.
   character(len=400)           :: msg   !< Message.

   write(msg, '(A,A,A,A,Z5,A,Z8,5ES16.8,A,I0,I3,L2,5ES16.8)') kind, ' of ', trim(what), ' U+', c, ': Dear ', dg%bits, &
      dg%adv, dg%x0, dg%y0, dg%x1, dg%y1, ' | B ', at%baked(bk)%g_cp(g), at%baked(bk)%g_src(g), &
      at%baked(bk)%g_visible(g), at%baked(bk)%g_adv(g), at%baked(bk)%g_box(:, g)
   call fail(trim(msg))
   endsubroutine fail_glyph

   pure function u16(v) result(r)
   !< An unsigned 16-bit value.
   integer(c_int16_t), intent(in) :: v !< Value.
   integer(int32)                 :: r !< Unsigned.

   r = iand(int(v, int32), 65535_int32)
   endfunction u16

   subroutine check_pictures()
   !< The white pixels and cursors, lines and corners: pixels and coordinates.
   type(dear_atlas),   pointer :: ap        !< Dear ImGui's atlas.
   type(dear_shared),  pointer :: sp        !< Its shared data.
   type(dear_texture), pointer :: tp        !< Its texture.
   real(c_float),      pointer :: ld(:,:), cd(:,:) !< Its lines' and corners' coordinates.
   integer(int32)              :: dx, dy, bx, by, bw, bh, n !< Blocks, counter.
   logical                     :: found     !< Found.
   real(c_float)               :: dw, dh, fw, fh !< Texture sizes.

   call c_f_pointer(datlas, ap)
   call c_f_pointer(igGetDrawListSharedData(), sp)
   call c_f_pointer(sp%uv_lines, ld, [4, 46])
   call c_f_pointer(sp%uv_corners, cd, [4, 64])
   tp => dear_tex()
   dw = real(tp%width, c_float)
   dh = real(tp%height, c_float)
   fw = real(at%tex_w, c_float)
   fh = real(at%tex_h, c_float)
   ! white pixels and cursors
   dx = nint(ap%uv_white(1) * dw - 0.5_c_float)
   dy = nint(ap%uv_white(2) * dh - 0.5_c_float)
   call atlas_rect(at, at%pack_cursors, bx, by, bw, bh, found)
   if (.not. found .or. bw /= 245_int32 .or. bh /= 27_int32) call fail('cursors rectangle')
   if (.not. blocks_equal(dx, dy, bx, by, bw, bh)) call fail('cursors pixels')
   if (abs(at%uv_white(1) * fw - real(bx, c_float) - (ap%uv_white(1) * dw - real(dx, c_float))) > TOL .or. &
       abs(at%uv_white(2) * fh - real(by, c_float) - (ap%uv_white(2) * dh - real(dy, c_float))) > TOL) &
      call fail('white pixel coordinates')
   ! lines
   dx = nint(ld(1, 1) * dw + 0.5_c_float) - 17_int32
   dy = nint(ld(3, 1) * dh - 0.5_c_float)
   call atlas_rect(at, at%pack_lines, bx, by, bw, bh, found)
   if (.not. found .or. bw /= 34_int32 .or. bh /= 46_int32) call fail('lines rectangle')
   if (.not. blocks_equal(dx, dy, bx, by, bw, bh)) call fail('lines pixels')
   do n = 1_int32, 46_int32
      if (abs((at%uv_lines(1, n) * fw - real(bx, c_float)) - (ld(1, n) * dw - real(dx, c_float))) > TOL .or. &
          abs((at%uv_lines(2, n) * fw - real(bx, c_float)) - (ld(2, n) * dw - real(dx, c_float))) > TOL .or. &
          abs((at%uv_lines(3, n) * fh - real(by, c_float)) - (ld(3, n) * dh - real(dy, c_float))) > TOL .or. &
          at%uv_lines(4, n) /= ld(4, n)) call fail('lines coordinates')
   enddo
   ! corners
   dx = nint(cd(1, 1) * dw) - 1_int32
   dy = nint(cd(2, 1) * dh) - 1_int32
   call atlas_rect(at, at%pack_corners, bx, by, bw, bh, found)
   if (.not. found .or. bw /= 184_int32 .or. bh /= 73_int32) call fail('corners rectangle')
   if (.not. blocks_equal(dx, dy, bx, by, bw, bh)) call fail('corners pixels')
   do n = 1_int32, 64_int32
      if (abs((at%uv_corners(1, n) * fw - real(bx, c_float)) - (cd(1, n) * dw - real(dx, c_float))) > TOL .or. &
          abs((at%uv_corners(2, n) * fh - real(by, c_float)) - (cd(2, n) * dh - real(dy, c_float))) > TOL .or. &
          abs((at%uv_corners(3, n) * fw - real(bx, c_float)) - (cd(3, n) * dw - real(dx, c_float))) > TOL .or. &
          abs((at%uv_corners(4, n) * fh - real(by, c_float)) - (cd(4, n) * dh - real(dy, c_float))) > TOL) &
         call fail('corners coordinates')
   enddo
   write(output_unit, '(A,4(1X,I0),A,4(1X,I0))') 'figure_test_ui_font: textures (Dear ImGui, Fortran):', tp%width, &
      tp%height, at%tex_w, at%tex_h, '; lines at', dx, dy, bx, by
   endsubroutine check_pictures

   function cptr_at(s, offset) result(p)
   !< The address of a string's byte `offset` (0-based).
   character(len=*), intent(in), target :: s      !< String.
   integer(int32),   intent(in)         :: offset !< Offset.
   type(c_ptr)                          :: p      !< Address.
   integer(c_intptr_t)                  :: a      !< Integer address.

   a = transfer(c_loc(s), a)
   p = transfer(a + int(offset, c_intptr_t), p)
   endfunction cptr_at

   subroutine check_sizes(k, size)
   !< `text_size` against `CalcTextSizeA` for every string, unwrapped, wrapped and stopped.
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   type(im_vec2)              :: d    !< Dear ImGui's size.
   real(c_float)              :: b(2), mw !< The Fortran size, a stopping width.
   type(c_ptr), target        :: rem  !< Dear ImGui's remaining text.
   integer(int32)             :: s, j, brem, drem !< Counters, remaining bytes.
   integer(c_intptr_t)        :: a0, a1 !< Addresses.
   character(len=200)         :: msg  !< Message.

   do s = 1_int32, NSTR
      do j = 1_int32, size_of(WRAPS)
         d = ImFont_CalcTextSizeA(dfont(k), size, huge(1.0_c_float), WRAPS(j), cptr_at(strs(s), 0_int32), &
                                  cptr_at(strs(s), slens(s)), c_null_ptr)
         b = text_size(at, bfont(k), size, huge(1.0_c_float), WRAPS(j), strs(s)(1:slens(s)))
         nsize = nsize + 1_int64
         if (d%x /= b(1) .or. d%y /= b(2)) then
            write(msg, '(A,I0,A,F7.2,A,I0,A,F6.1,4ES16.8)') 'text size of string ', s, ' wrap ', WRAPS(j), ' font ', &
               k, ' size ', size, d%x, d%y, b
            call fail(trim(msg))
         endif
      enddo
      do j = 1_int32, NSWEEP ! wrap widths swept, so that wraps fall inside every kind of span
         mw = 4.0_c_float + real(mod(s * 37_int32 + j * 101_int32, 190_int32), c_float) + 0.25_c_float * real(j, c_float)
         d = ImFont_CalcTextSizeA(dfont(k), size, huge(1.0_c_float), mw, cptr_at(strs(s), 0_int32), &
                                  cptr_at(strs(s), slens(s)), c_null_ptr)
         b = text_size(at, bfont(k), size, huge(1.0_c_float), mw, strs(s)(1:slens(s)))
         nsize = nsize + 1_int64
         if (d%x /= b(1) .or. d%y /= b(2)) then
            write(msg, '(A,I0,A,F7.2,A,I0,A,F6.1,4ES16.8)') 'text size of string ', s, ' swept wrap ', mw, ' font ', &
               k, ' size ', size, d%x, d%y, b
            call fail(trim(msg))
         endif
      enddo
      mw = 30.0_c_float + real(mod(s * 37_int32, 300_int32), c_float)
      rem = c_null_ptr
      d = ImFont_CalcTextSizeA(dfont(k), size, mw, 0.0_c_float, cptr_at(strs(s), 0_int32), cptr_at(strs(s), slens(s)), &
                               c_loc(rem))
      b = text_size(at, bfont(k), size, mw, 0.0_c_float, strs(s)(1:slens(s)), remaining=brem)
      a0 = transfer(cptr_at(strs(s), 0_int32), a0)
      a1 = transfer(rem, a1)
      drem = int(a1 - a0, int32) + 1_int32
      nsize = nsize + 1_int64
      if (d%x /= b(1) .or. d%y /= b(2) .or. drem /= brem) then
         write(msg, '(A,I0,A,F7.2,2(1X,I0),4ES16.8)') 'stopped text size of string ', s, ' at ', mw, drem, brem, d%x, &
            d%y, b
         call fail(trim(msg))
      endif
   enddo
   endsubroutine check_sizes

   pure function side(t, t0, t1) result(k)
   !< A texture coordinate at a rectangle's first edge (0), its second (1), or between (-1).
   real(c_float), intent(in) :: t, t0, t1 !< Coordinate, edges.
   integer(int32)            :: k         !< Side.

   k = -1_int32
   if (t == t0) k = 0_int32
   if (t == t1) k = 1_int32
   endfunction side

   pure function size_of(a) result(n)
   !< An array's size as int32.
   real(c_float), intent(in) :: a(:) !< Array.
   integer(int32)            :: n    !< Size.

   n = size(a, kind=int32)
   endfunction size_of

   subroutine draw_both(k, size, s, text, n, x, y, col, wrap, fine, label)
   !< A text drawn by Dear ImGui (`AddText` into the window's list, the clip rectangle pushed) and by the Fortran core,
   !< the vertices and indices compared.
   integer(int32),     intent(in)         :: k       !< Font.
   real(c_float),      intent(in)         :: size    !< Size [pixels].
   integer(int32),     intent(in)         :: s       !< String number (reports).
   character(len=*),   intent(in), target :: text    !< Text.
   integer(int32),     intent(in)         :: n       !< Its length.
   real(c_float),      intent(in)         :: x, y    !< Position.
   integer(c_int32_t), intent(in)         :: col     !< Colour.
   real(c_float),      intent(in)         :: wrap    !< Wrap width.
   logical,            intent(in)         :: fine    !< With a fine clip rectangle.
   character(len=*),   intent(in)         :: label   !< Case.
   real(c_float), parameter               :: CLIP(4) = [30.0_c_float, 20.0_c_float, 700.0_c_float, 560.0_c_float] !< Clip.
   real(c_float), target                  :: fclip(4) !< Fine clip rectangle.
   type(c_ptr)                            :: dlp, baked, fcp !< Dear ImGui's list, bake, fine clip.
   type(dear_list),    pointer            :: lp      !< Its head.
   type(draw_vert),    pointer            :: vd(:)   !< Its vertices.
   integer(c_int16_t), pointer            :: id(:)   !< Its indices.
   type(dear_texture), pointer            :: tp      !< Its texture.
   type(dear_glyph),   pointer            :: gp      !< A glyph.
   integer(int32)                         :: v0, i0, nv, ni, q, j, bk, g, gq, c !< Counters.
   real(c_float)                          :: dw, dh, du, dv, bu, bv, e !< Texel mapping.
   integer(int32)                         :: su_d, sv_d, su_b, sv_b !< Corners of the glyph's rectangle (-1: inside).
   logical                                :: clipped !< A clipped quad.
   character(len=300)                     :: msg     !< Message.

   fclip = [x + 13.0_c_float, y + 2.0_c_float, x + 160.5_c_float, y + 47.25_c_float]
   dlp = igGetWindowDrawList()
   call ImDrawList_PushClipRect(dlp, im_vec2(CLIP(1), CLIP(2)), im_vec2(CLIP(3), CLIP(4)), .false._c_bool)
   call c_f_pointer(dlp, lp)
   v0 = int(lp%vtx%size, int32)
   i0 = int(lp%idx%size, int32)
   fcp = c_null_ptr
   if (fine) fcp = c_loc(fclip)
   call ImDrawList_AddText_FontPtr(dlp, dfont(k), size, im_vec2(x, y), col, cptr_at(text, 0_int32), cptr_at(text, n), &
                                   wrap, fcp)
   call c_f_pointer(dlp, lp)
   nv = int(lp%vtx%size, int32) - v0
   ni = int(lp%idx%size, int32) - i0
   call dl_reset(dl)
   dl%flags = lp%flags
   if (fine) then
      call text_add(at, dl, bfont(k), size, x, y, col, text(1:n), CLIP, wrap, fclip)
   else
      call text_add(at, dl, bfont(k), size, x, y, col, text(1:n), CLIP, wrap)
   endif
   call ImDrawList_PopClipRect(dlp)
   ntext = ntext + 1_int64
   if (nv /= dl%nvtx .or. ni /= dl%nidx) then
      write(msg, '(A,A,I0,A,4(1X,I0))') label, ' string ', s, ': vertices, indices (Dear, B)', nv, ni, dl%nvtx, dl%nidx
      call fail(trim(msg))
      return
   endif
   if (nv == 0_int32) return
   call c_f_pointer(lp%vtx%data, vd, [lp%vtx%size])
   call c_f_pointer(lp%idx%data, id, [lp%idx%size])
   do j = 1_int32, ni
      if (iand(int(id(i0 + j), int32), 65535_int32) - iand(int(id(i0 + 1), int32), 65535_int32) /= &
          int(dl%idx(j) - dl%idx(1), int32)) then
         write(msg, '(A,A,I0,A,I0)') label, ' string ', s, ': index ', j
         call fail(trim(msg))
         return
      endif
   enddo
   tp => dear_tex()
   dw = real(tp%width, c_float)
   dh = real(tp%height, c_float)
   baked = ImFont_GetFontBaked(dfont(k), size, -1.0_c_float)
   bk = atlas_baked(at, bfont(k), size)
   do q = 0_int32, nv / 4_int32 - 1_int32
      gq = 0_int32 ! the Fortran glyph of the quad, by its texture coordinates
      do g = 1_int32, at%baked(bk)%nglyph
         if (.not. at%baked(bk)%g_visible(g)) cycle
         if (dl%vtx(4 * q + 1)%u >= at%baked(bk)%g_uv(1, g) .and. dl%vtx(4 * q + 1)%u <= at%baked(bk)%g_uv(3, g) .and. &
             dl%vtx(4 * q + 1)%v >= at%baked(bk)%g_uv(2, g) .and. dl%vtx(4 * q + 1)%v <= at%baked(bk)%g_uv(4, g) .and. &
             dl%vtx(4 * q + 3)%u >= at%baked(bk)%g_uv(1, g) .and. dl%vtx(4 * q + 3)%u <= at%baked(bk)%g_uv(3, g)) then
            gq = g
            exit
         endif
      enddo
      if (gq == 0_int32) then
         write(msg, '(A,A,I0,A,I0)') label, ' string ', s, ': no Fortran glyph for quad ', q
         call fail(trim(msg))
         return
      endif
      c = at%baked(bk)%g_cp(gq)
      call c_f_pointer(ImFontBaked_FindGlyph(baked, wchar(c)), gp)
      clipped = .false.
      do j = 4_int32 * q + 1_int32, 4_int32 * q + 4_int32
         associate(a => vd(v0 + j), b => dl%vtx(j))
            nvtx = nvtx + 1_int64
            if (a%x /= b%x .or. a%y /= b%y .or. a%col /= b%col) then
               write(msg, '(A,A,I0,A,I0,A,Z5,4ES16.8,2(1X,Z8))') label, ' string ', s, ': vertex ', j, ' U+', c, a%x, &
                  a%y, b%x, b%y, a%col, b%col
               call fail(trim(msg))
               return
            endif
            du = (a%u - gp%u0) * dw
            dv = (a%v - gp%v0) * dh
            bu = (b%u - at%baked(bk)%g_uv(1, gq)) * real(at%tex_w, c_float)
            bv = (b%v - at%baked(bk)%g_uv(2, gq)) * real(at%tex_h, c_float)
            e = max(abs(du - bu), abs(dv - bv))
            su_d = side(a%u, gp%u0, gp%u1)
            sv_d = side(a%v, gp%v0, gp%v1)
            su_b = side(b%u, at%baked(bk)%g_uv(1, gq), at%baked(bk)%g_uv(3, gq))
            sv_b = side(b%v, at%baked(bk)%g_uv(2, gq), at%baked(bk)%g_uv(4, gq))
         endassociate
         if (su_d < 0_int32 .or. sv_d < 0_int32 .or. su_b < 0_int32 .or. sv_b < 0_int32) then ! clipped: in texels
            clipped = .true.
            max_tex_diff = max(max_tex_diff, e)
            if (e > TOL) then
               write(msg, '(A,A,I0,A,I0,A,ES12.4)') label, ' string ', s, ': clipped texture coordinates of vertex ', j, &
                  ' differ by ', e
               call fail(trim(msg))
               return
            endif
         elseif (su_d /= su_b .or. sv_d /= sv_b) then ! unclipped: the same corner of the glyph's rectangle
            write(msg, '(A,A,I0,A,I0,4(1X,I0))') label, ' string ', s, ': texture corner of vertex ', j, su_d, sv_d, &
               su_b, sv_b
            call fail(trim(msg))
            return
         endif
      enddo
      if (clipped) nclip = nclip + 1_int64
   enddo
   endsubroutine draw_both

   subroutine check_render(k, size, pass)
   !< Every string drawn by both sides at positions, colours, wraps and clips that vary.
   integer(int32), intent(in) :: k    !< Font.
   real(c_float),  intent(in) :: size !< Size [pixels].
   integer(int32), intent(in) :: pass !< Pass (varies the cases).
   integer(int32)             :: s, m !< String, case.
   real(c_float)              :: x, y, wrap !< Position, wrap width.
   integer(c_int32_t)         :: col  !< Colour.
   character(len=40)          :: label !< Case.

   do s = 1_int32, NSTR
      m = mod(s + pass, 7_int32)
      x = 20.0_c_float + real(mod(s * 53_int32, 500_int32), c_float) + 0.37_c_float * real(mod(s, 3_int32), c_float)
      y = -40.0_c_float + real(mod(s * 29_int32, 560_int32), c_float) + 0.61_c_float * real(mod(s, 2_int32), c_float)
      wrap = 0.0_c_float
      if (m == 1_int32 .or. m == 4_int32) wrap = 60.0_c_float + real(mod(s * 11_int32, 300_int32), c_float)
      col = u32(4280336608_int64) ! 0xFF20C0E0
      if (m == 2_int32) col = u32(2164260863_int64) ! 0x80FFFFFF
      if (m == 6_int32) col = u32(16777215_int64) ! 0x00FFFFFF, transparent: nothing drawn
      write(label, '(A,I0,A,F5.1,A,I0)') 'font ', k, ' size ', size, ' case ', m
      call draw_both(k, size, s, strs(s), slens(s), x, y, col, wrap, m == 3_int32 .or. m == 4_int32, trim(label))
   enddo
   endsubroutine check_render

   subroutine check_long()
   !< A 12000-byte text (the last visible line scanned first), unwrapped, from above the clip rectangle.

   call draw_both(1_int32, 15.0_c_float, 0_int32, long_text, LONG_LEN, 40.5_c_float, -300.0_c_float, &
                  -1_c_int32_t, 0.0_c_float, .false., 'long text')
   call draw_both(1_int32, 15.0_c_float, 0_int32, long_text, LONG_LEN, 40.5_c_float, -300.0_c_float, &
                  -1_c_int32_t, 333.0_c_float, .false., 'long text wrapped')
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
