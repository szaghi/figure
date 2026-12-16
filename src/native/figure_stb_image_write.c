/* FIGURE (scripts/fpm_package.py): native/CMakeLists.txt compiles this file with -ffp-contract=off; here as pragmas,
 * for builds without flags: no fused multiply-add, so a glyph or an encoded picture does not depend on the machine. */
#if defined(__clang__)
#pragma clang fp contract(off)
#elif defined(__GNUC__) && !defined(__NVCOMPILER)
#pragma GCC optimize("fp-contract=off")
#endif
/* figure_stb_image_write.c, stb_image_write's PNG and JPEG encoders for the Fortran path (szaghi/figure#15 P25, G3,
 * K1).
 *
 * The remote mode sends a changing image as a baseline JPEG at quality 75 (message 8 of figure_remote.cpp's protocol),
 * and the image files (fig_image_write's PNG and JPEG: test_compare_image's pictures) are written by the same
 * encoders. The Fortran server (src/paths/fortran/remote/) and the Fortran image files (src/paths/fortran/image/)
 * encode with the same leaf as figure_remote.cpp and figure_image.cpp, stb_image_write from the same copy
 * (third_party/stb), compiled here as C, static (as figure_image.cpp does: no stbi_write_ symbol is exported, so a
 * program linking its own stb_image_write does not clash), without stdio, its settings (PNG compression level 8, the
 * filter chosen per row, no vertical flip) left at their defaults, as there. The Fortran side calls fig_stbiw_jpg and
 * fig_stbiw_png below, which hand the encoded bytes to their callback in pieces, as stbi_write_*_to_func do. */
#define STB_IMAGE_WRITE_IMPLEMENTATION
#define STB_IMAGE_WRITE_STATIC
#define STBI_WRITE_NO_STDIO
#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"            /* the encoders' entry points not called */
#pragma GCC diagnostic ignored "-Wmissing-field-initializers" /* stb_image_write's "= { 0 }" (with -Wextra) */
#endif
#include "stb_image_write.h"
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

/* A JPEG of width x height pixels of `comp` channels (rows from the top) at `quality` (1-100), written through
 * `write(context, data, size)`: 1, or 0 when the encoder fails. */
int fig_stbiw_jpg(void (*write)(void *context, void *data, int size), void *context, int width, int height, int comp,
                  const void *pixels, int quality)
{
   return stbi_write_jpg_to_func(write, context, width, height, comp, pixels, quality) != 0;
}

/* A PNG of width x height pixels of `comp` channels (rows from the top, width * comp bytes each), written through
 * `write(context, data, size)`: 1, or 0 when the encoder fails. */
int fig_stbiw_png(void (*write)(void *context, void *data, int size), void *context, int width, int height, int comp,
                  const void *pixels)
{
   return stbi_write_png_to_func(write, context, width, height, comp, pixels, width * comp) != 0;
}
