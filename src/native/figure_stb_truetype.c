/* FIGURE (scripts/fpm_package.py): native/CMakeLists.txt compiles this file with -ffp-contract=off; here as pragmas,
 * for builds without flags: no fused multiply-add, so a glyph or an encoded picture does not depend on the machine. */
#if defined(__clang__)
#pragma clang fp contract(off)
#elif defined(__GNUC__) && !defined(__NVCOMPILER)
#pragma GCC optimize("fp-contract=off")
#endif
/* figure_stb_truetype.c, stb_truetype and stb_rect_pack for FIGURE's Fortran core (szaghi/figure#15 P17, K1, K6).
 *
 * The font atlas of the Fortran core rasterizes its glyphs with stb_truetype and packs them with stb_rect_pack, the
 * same two leaves Dear ImGui's atlas uses, from the same copies (Dear ImGui's imstb_truetype.h and imstb_rectpack.h,
 * vendored unmodified in third_party/stb) and with the same configuration as imgui_draw.cpp: single-precision
 * math (ImSqrt, ImPow, ImFmod, ImFabs are sqrtf, powf, fmodf, fabsf; ImFloor and ImCeil floorf and ceilf), so a glyph
 * is the same bytes on both cores. Both libraries are compiled static here (as Dear ImGui does in imgui_draw.cpp: no
 * stbtt_ or stbrp_ symbol is exported, so a program linking its own stb_truetype does not clash); the Fortran core
 * calls the fig_stbtt_ and fig_stbrp_ functions below (figure_ui_stb.F90). The structures stay opaque to Fortran: it
 * allocates them by the sizes given here. */
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define STBRP_STATIC
#define STB_RECT_PACK_IMPLEMENTATION
#include "imstb_rectpack.h"

#define STBTT_fmod(x, y)   fmodf(x, y)
#define STBTT_sqrt(x)      sqrtf(x)
#define STBTT_pow(x, y)    powf(x, y)
#define STBTT_fabs(x)      fabsf(x)
#define STBTT_ifloor(x)    ((int)floorf(x))
#define STBTT_iceil(x)     ((int)ceilf(x))
#define STBTT_STATIC
#define STB_TRUETYPE_IMPLEMENTATION
#include "imstb_truetype.h"

/* sizes of the opaque structures, for the Fortran side's buffers [bytes] */
int fig_stbtt_fontinfo_size(void) { return (int)sizeof(stbtt_fontinfo); }
int fig_stbrp_context_size(void) { return (int)sizeof(stbrp_context); }
int fig_stbrp_node_size(void) { return (int)sizeof(stbrp_node); }
int fig_stbrp_rect_size(void) { return (int)sizeof(stbrp_rect); }

/* fonts */
int fig_stbtt_font_offset(const unsigned char *data, int index) { return stbtt_GetFontOffsetForIndex(data, index); }
int fig_stbtt_init_font(void *info, const unsigned char *data, int offset)
{
   return stbtt_InitFont((stbtt_fontinfo *)info, data, offset);
}
float fig_stbtt_scale_for_pixel_height(const void *info, float height)
{
   return stbtt_ScaleForPixelHeight((const stbtt_fontinfo *)info, height);
}
float fig_stbtt_scale_for_em(const void *info, float pixels)
{
   return stbtt_ScaleForMappingEmToPixels((const stbtt_fontinfo *)info, pixels);
}
void fig_stbtt_font_vmetrics(const void *info, int *ascent, int *descent, int *line_gap)
{
   stbtt_GetFontVMetrics((const stbtt_fontinfo *)info, ascent, descent, line_gap);
}
int fig_stbtt_find_glyph(const void *info, int codepoint)
{
   return stbtt_FindGlyphIndex((const stbtt_fontinfo *)info, codepoint);
}
void fig_stbtt_glyph_hmetrics(const void *info, int glyph, int *advance, int *lsb)
{
   stbtt_GetGlyphHMetrics((const stbtt_fontinfo *)info, glyph, advance, lsb);
}
int fig_stbtt_glyph_kern_advance(const void *info, int glyph1, int glyph2)
{
   return stbtt_GetGlyphKernAdvance((const stbtt_fontinfo *)info, glyph1, glyph2);
}
void fig_stbtt_glyph_box(const void *info, int glyph, float scale_x, float scale_y, int *x0, int *y0, int *x1, int *y1)
{
   stbtt_GetGlyphBitmapBox((const stbtt_fontinfo *)info, glyph, scale_x, scale_y, x0, y0, x1, y1);
}
void fig_stbtt_glyph_box_subpixel(const void *info, int glyph, float scale_x, float scale_y, float shift_x,
                                  float shift_y, int *x0, int *y0, int *x1, int *y1)
{
   stbtt_GetGlyphBitmapBoxSubpixel((const stbtt_fontinfo *)info, glyph, scale_x, scale_y, shift_x, shift_y, x0, y0,
                                   x1, y1);
}
void fig_stbtt_make_glyph_prefilter(const void *info, unsigned char *output, int out_w, int out_h, int out_stride,
                                    float scale_x, float scale_y, float shift_x, float shift_y, int oversample_x,
                                    int oversample_y, float *sub_x, float *sub_y, int glyph)
{
   stbtt_MakeGlyphBitmapSubpixelPrefilter((const stbtt_fontinfo *)info, output, out_w, out_h, out_stride, scale_x,
                                          scale_y, shift_x, shift_y, oversample_x, oversample_y, sub_x, sub_y, glyph);
}

/* rectangle packing (stbrp_rect: id, w, h, x, y, was_packed, all int) */
void fig_stbrp_init_target(void *context, int width, int height, void *nodes, int num_nodes)
{
   stbrp_init_target((stbrp_context *)context, width, height, (stbrp_node *)nodes, num_nodes);
}
int fig_stbrp_pack_rects(void *context, void *rects, int num_rects)
{
   return stbrp_pack_rects((stbrp_context *)context, (stbrp_rect *)rects, num_rects);
}
