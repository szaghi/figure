!< figure_ui_stb, the Fortran core's interfaces to stb_truetype and stb_rect_pack (native/figure_stb_truetype.c).
module figure_ui_stb
!< figure_ui_stb, the Fortran core's interfaces to stb_truetype and stb_rect_pack (native/figure_stb_truetype.c).
!<
!< szaghi/figure#15 P17 (K1, K6). The font atlas of the Fortran core (figure_ui_atlas) rasterizes its glyphs with
!< stb_truetype and packs them with stb_rect_pack, the same two leaves, from the same copies and with the same
!< single-precision configuration as Dear ImGui's atlas (imgui_draw.cpp): a glyph is the same bytes on both cores.
!< The C side (`fig_stbtt_*`, `fig_stbrp_*`) wraps the static stb functions; their structures stay opaque here, held in
!< byte buffers sized by the `*_size` functions (`stbtt_fontinfo`, `stbrp_context`, `stbrp_node`).
!<
!< Buffers are passed by reference (assumed-size dummies): an allocatable actual is its own storage, no copy. Two of
!< them keep addresses the C side stores: a `stbtt_fontinfo` keeps the address of its font's bytes, a `stbrp_context`
!< the addresses of its nodes and of its own two sentinel nodes. So the font's bytes, the context and the nodes must
!< not move while in use (the atlas keeps them in allocatables of a variable that is not copied, and moves them with
!< `move_alloc` only, which keeps the storage). A `stbrp_rect` is six C ints: id, w, h, x, y, was_packed.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int8_t

implicit none
private
public :: fig_stbtt_fontinfo_size, fig_stbrp_context_size, fig_stbrp_node_size, fig_stbrp_rect_size
public :: fig_stbtt_font_offset, fig_stbtt_init_font, fig_stbtt_scale_for_pixel_height, fig_stbtt_scale_for_em
public :: fig_stbtt_font_vmetrics, fig_stbtt_find_glyph, fig_stbtt_glyph_hmetrics, fig_stbtt_glyph_kern_advance
public :: fig_stbtt_glyph_box, fig_stbtt_glyph_box_subpixel, fig_stbtt_make_glyph_prefilter
public :: fig_stbrp_init_target, fig_stbrp_pack_rects

interface
   function fig_stbtt_fontinfo_size() result(n) bind(C, name='fig_stbtt_fontinfo_size')
   !< `sizeof(stbtt_fontinfo)` [bytes].
   import :: c_int
   implicit none
   integer(c_int) :: n !< Bytes.
   endfunction fig_stbtt_fontinfo_size

   function fig_stbrp_context_size() result(n) bind(C, name='fig_stbrp_context_size')
   !< `sizeof(stbrp_context)` [bytes].
   import :: c_int
   implicit none
   integer(c_int) :: n !< Bytes.
   endfunction fig_stbrp_context_size

   function fig_stbrp_node_size() result(n) bind(C, name='fig_stbrp_node_size')
   !< `sizeof(stbrp_node)` [bytes].
   import :: c_int
   implicit none
   integer(c_int) :: n !< Bytes.
   endfunction fig_stbrp_node_size

   function fig_stbrp_rect_size() result(n) bind(C, name='fig_stbrp_rect_size')
   !< `sizeof(stbrp_rect)` [bytes] (24: six ints).
   import :: c_int
   implicit none
   integer(c_int) :: n !< Bytes.
   endfunction fig_stbrp_rect_size

   function fig_stbtt_font_offset(data, index) result(offset) bind(C, name='fig_stbtt_font_offset')
   !< `stbtt_GetFontOffsetForIndex`: the byte offset of font `index` of a font file (a collection or one font); -1 if
   !< none.
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: data(*) !< The font file's bytes.
   integer(c_int), value         :: index   !< Font in the file, 0-based.
   integer(c_int)                :: offset  !< Its offset [bytes].
   endfunction fig_stbtt_font_offset

   function fig_stbtt_init_font(info, data, offset) result(ok) bind(C, name='fig_stbtt_init_font')
   !< `stbtt_InitFont`: parse a font; `info` keeps the address of `data` (which must stay where it is). 0 on failure.
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(inout) :: info(*) !< A `stbtt_fontinfo`.
   integer(c_int8_t), intent(in)    :: data(*) !< The font file's bytes.
   integer(c_int), value            :: offset  !< The font's offset in them [bytes].
   integer(c_int)                   :: ok      !< Non-zero on success.
   endfunction fig_stbtt_init_font

   function fig_stbtt_scale_for_pixel_height(info, height) result(scale) bind(C, name='fig_stbtt_scale_for_pixel_height')
   !< `stbtt_ScaleForPixelHeight`: the scale making the font `height` pixels from ascent to descent.
   import :: c_float, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*) !< A `stbtt_fontinfo`.
   real(c_float), value          :: height  !< Height [pixels].
   real(c_float)                 :: scale   !< Pixels per font unit.
   endfunction fig_stbtt_scale_for_pixel_height

   function fig_stbtt_scale_for_em(info, pixels) result(scale) bind(C, name='fig_stbtt_scale_for_em')
   !< `stbtt_ScaleForMappingEmToPixels`: the scale making the em `pixels` pixels.
   import :: c_float, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*) !< A `stbtt_fontinfo`.
   real(c_float), value          :: pixels  !< Em [pixels].
   real(c_float)                 :: scale   !< Pixels per font unit.
   endfunction fig_stbtt_scale_for_em

   subroutine fig_stbtt_font_vmetrics(info, ascent, descent, line_gap) bind(C, name='fig_stbtt_font_vmetrics')
   !< `stbtt_GetFontVMetrics`: ascent, descent and line gap [font units].
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*)  !< A `stbtt_fontinfo`.
   integer(c_int), intent(out)   :: ascent   !< Ascent.
   integer(c_int), intent(out)   :: descent  !< Descent (negative).
   integer(c_int), intent(out)   :: line_gap !< Line gap.
   endsubroutine fig_stbtt_font_vmetrics

   function fig_stbtt_find_glyph(info, codepoint) result(glyph) bind(C, name='fig_stbtt_find_glyph')
   !< `stbtt_FindGlyphIndex`: a code point's glyph, 0 if the font has none.
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*)   !< A `stbtt_fontinfo`.
   integer(c_int), value         :: codepoint !< Unicode code point.
   integer(c_int)                :: glyph     !< Glyph index.
   endfunction fig_stbtt_find_glyph

   subroutine fig_stbtt_glyph_hmetrics(info, glyph, advance, lsb) bind(C, name='fig_stbtt_glyph_hmetrics')
   !< `stbtt_GetGlyphHMetrics`: a glyph's advance and left side bearing [font units].
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*) !< A `stbtt_fontinfo`.
   integer(c_int), value         :: glyph   !< Glyph index.
   integer(c_int), intent(out)   :: advance !< Advance.
   integer(c_int), intent(out)   :: lsb     !< Left side bearing.
   endsubroutine fig_stbtt_glyph_hmetrics

   function fig_stbtt_glyph_kern_advance(info, glyph1, glyph2) result(kern) bind(C, name='fig_stbtt_glyph_kern_advance')
   !< `stbtt_GetGlyphKernAdvance`: the kerning between two glyphs [font units].
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*) !< A `stbtt_fontinfo`.
   integer(c_int), value         :: glyph1  !< First glyph.
   integer(c_int), value         :: glyph2  !< Second glyph.
   integer(c_int)                :: kern    !< Kerning.
   endfunction fig_stbtt_glyph_kern_advance

   subroutine fig_stbtt_glyph_box(info, glyph, scale_x, scale_y, x0, y0, x1, y1) bind(C, name='fig_stbtt_glyph_box')
   !< `stbtt_GetGlyphBitmapBox`: a glyph's bitmap box at a scale [pixels, y down].
   import :: c_float, c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*)          !< A `stbtt_fontinfo`.
   integer(c_int), value         :: glyph            !< Glyph index.
   real(c_float), value          :: scale_x, scale_y !< Scales.
   integer(c_int), intent(out)   :: x0, y0, x1, y1   !< Box.
   endsubroutine fig_stbtt_glyph_box

   subroutine fig_stbtt_glyph_box_subpixel(info, glyph, scale_x, scale_y, shift_x, shift_y, x0, y0, x1, y1) &
      bind(C, name='fig_stbtt_glyph_box_subpixel')
   !< `stbtt_GetGlyphBitmapBoxSubpixel`: a glyph's bitmap box at a scale and a sub-pixel shift [pixels, y down].
   import :: c_float, c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in) :: info(*)          !< A `stbtt_fontinfo`.
   integer(c_int), value         :: glyph            !< Glyph index.
   real(c_float), value          :: scale_x, scale_y !< Scales.
   real(c_float), value          :: shift_x, shift_y !< Shifts [pixels].
   integer(c_int), intent(out)   :: x0, y0, x1, y1   !< Box.
   endsubroutine fig_stbtt_glyph_box_subpixel

   subroutine fig_stbtt_make_glyph_prefilter(info, output, out_w, out_h, out_stride, scale_x, scale_y, shift_x, shift_y, &
                                             oversample_x, oversample_y, sub_x, sub_y, glyph)                         &
      bind(C, name='fig_stbtt_make_glyph_prefilter')
   !< `stbtt_MakeGlyphBitmapSubpixelPrefilter`: a glyph rasterized, oversampled and box-filtered, into `output` (cleared
   !< by the caller); the filter's sub-pixel shift returned.
   import :: c_float, c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(in)    :: info(*)          !< A `stbtt_fontinfo`.
   integer(c_int8_t), intent(inout) :: output(*)        !< Alpha bitmap, `out_stride` bytes a row.
   integer(c_int), value            :: out_w, out_h     !< Its size [pixels].
   integer(c_int), value            :: out_stride       !< Its row pitch [bytes].
   real(c_float), value             :: scale_x, scale_y !< Scales (oversampling included).
   real(c_float), value             :: shift_x, shift_y !< Shifts [pixels].
   integer(c_int), value            :: oversample_x     !< Horizontal oversampling.
   integer(c_int), value            :: oversample_y     !< Vertical oversampling.
   real(c_float), intent(out)       :: sub_x, sub_y     !< The filter's shift [pixels].
   integer(c_int), value            :: glyph            !< Glyph index.
   endsubroutine fig_stbtt_make_glyph_prefilter

   subroutine fig_stbrp_init_target(context, width, height, nodes, num_nodes) bind(C, name='fig_stbrp_init_target')
   !< `stbrp_init_target`: a packer over a `width` by `height` area; the context keeps the addresses of `nodes` and of
   !< itself (neither may move while it is used).
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(inout) :: context(*) !< A `stbrp_context`.
   integer(c_int), value            :: width      !< Area width [pixels].
   integer(c_int), value            :: height     !< Area height [pixels].
   integer(c_int8_t), intent(inout) :: nodes(*)   !< `num_nodes` `stbrp_node`s.
   integer(c_int), value            :: num_nodes  !< Nodes.
   endsubroutine fig_stbrp_init_target

   function fig_stbrp_pack_rects(context, rects, num_rects) result(all_packed) bind(C, name='fig_stbrp_pack_rects')
   !< `stbrp_pack_rects`: place rectangles (six ints each: id, w, h, x, y, was_packed); 1 if all were packed.
   import :: c_int, c_int8_t
   implicit none
   integer(c_int8_t), intent(inout) :: context(*)  !< A `stbrp_context`.
   integer(c_int), intent(inout)    :: rects(*)    !< The rectangles.
   integer(c_int), value            :: num_rects   !< Rectangles.
   integer(c_int)                   :: all_packed  !< 1: all packed.
   endfunction fig_stbrp_pack_rects
endinterface
endmodule figure_ui_stb
