/* FIGURE (scripts/fpm_package.py): native/CMakeLists.txt compiles this file with -ffp-contract=off; here as pragmas,
 * for builds without flags: no fused multiply-add, so a glyph or an encoded picture does not depend on the machine. */
#if defined(__clang__)
#pragma clang fp contract(off)
#elif defined(__GNUC__) && !defined(__NVCOMPILER)
#pragma GCC optimize("fp-contract=off")
#endif
/* figure_stb_image.c, stb_image's PNG and JPEG decoders for the Fortran path's image files (szaghi/figure#15 G3, K1).
 *
 * fig_read_image and tex%load read a file on the Fortran path through src/paths/fortran/image/ (figure_image_files):
 * the file is read with SDL_LoadFile and decoded here, by the same leaf as figure_image.cpp, stb_image from the same
 * copy (third_party/stb), compiled here as C with the same configuration: the PNG and JPEG decoders only, no stdio (the
 * file is read by the caller, decoded from memory), no HDR or linear-float paths, the short failure messages
 * (STBI_FAILURE_USERMSG), every function static (as figure_image.cpp does: no stbi_ symbol is exported, so a program
 * linking its own stb_image does not clash, nor does figure_image.cpp's own static copy). stb_image keeps its failure
 * reason per thread (_Thread_local in C11, __declspec(thread) on MSVC): a task may decode while the main thread does.
 * The Fortran side calls the fig_stbi_ functions below. */
#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_STATIC
#define STBI_ONLY_PNG
#define STBI_ONLY_JPEG
#define STBI_NO_STDIO
#define STBI_NO_LINEAR
#define STBI_NO_HDR
#define STBI_FAILURE_USERMSG
#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function" /* the decoders' entry points not called */
#if defined(__clang__)
#pragma GCC diagnostic ignored "-Wunknown-warning-option" /* an older clang does not know the next one */
#endif
#pragma GCC diagnostic ignored "-Wunused-but-set-variable" /* stb_image's invalid_chunk, with STBI_FAILURE_USERMSG */
#endif
#include "stb_image.h"
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

#if !defined(STBI_THREAD_LOCAL)
#error "stb_image's failure reason must be per thread here (a task decodes while the main thread does)"
#endif

/* The PNG or JPEG of `size` bytes at `data` decoded to `desired` channels (0: its own), rows from the top, as
 * stbi_load_from_memory: NULL if it cannot be decoded (the reason in fig_stbi_failure_reason). Free with
 * fig_stbi_free. */
unsigned char *fig_stbi_load(const unsigned char *data, int size, int *width, int *height, int *channels, int desired)
{
   return stbi_load_from_memory(data, size, width, height, channels, desired);
}

/* The calling thread's last failure reason (static text), or NULL. */
const char *fig_stbi_failure_reason(void) { return stbi_failure_reason(); }

/* Release the pixels of fig_stbi_load. */
void fig_stbi_free(void *pixels) { stbi_image_free(pixels); }
