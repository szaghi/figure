/* figure_stb_image_write.c, stb_image_write's JPEG encoder for the Fortran path's remote server (szaghi/figure#15 P25,
 * K1).
 *
 * The remote mode sends a changing image as a baseline JPEG at quality 75 (message 8 of figure_remote.cpp's protocol).
 * The Fortran server (src/paths/fortran/remote/) encodes it with the same leaf as figure_remote.cpp, stb_image_write
 * from the same copy (third_party/stb), compiled here as C, static (as figure_image.cpp does: no stbi_write_ symbol is
 * exported, so a program linking its own stb_image_write does not clash), without stdio. The Fortran side calls
 * fig_stbiw_jpg below, which hands the encoded bytes to its callback in pieces, as stbi_write_jpg_to_func does. */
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
