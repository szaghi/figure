# The Fortran path's image files (szaghi/figure#15 G3)

The seam is one module, `figure_image_files`, the PNG and JPEG files under `figure_texture` (`fig_read_image`,
`tex%load`) and figure_testing's pictures (`test_compare_image`'s `.new.png` and `.diff.png`), which stay in src/lib,
one copy for both paths. The current path's module (src/paths/imgui/image/) is thin wrappers of the native layer's
C++ (`img_* => fig_image_*` of `figure_c_native`: native/figure_image.cpp); the Fortran path's is here, in Fortran
over SDL3's C API, with the same arguments, statuses and messages, word for word.

The pixels are decoded and encoded by the same leaves as the C++, from the same copies (third_party/stb), as C
libraries of K1 in native/: `figure_stb_image.c` (stb_image: `fig_stbi_load`, `fig_stbi_failure_reason`,
`fig_stbi_free`) and `figure_stb_image_write.c` (stb_image_write: `fig_stbiw_png`, `fig_stbiw_jpg`, the latter shared
with the remote server). They are compiled with figure_image.cpp's configuration (PNG and JPEG only, no stdio, no HDR
or linear paths, STBI_FAILURE_USERMSG, the encoders' defaults), every stb function static: no `stbi_` symbol is
exported, so neither figure_image.cpp's own static copies nor a program's copies clash. stb_image keeps its failure
reason per thread (the C file stops the build if it cannot), SDL its error, and the encoder's bytes go to a buffer of
the call, so a task may read or write while the main thread does.

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (G3), not here.

## Module

- `figure_image_files`: `img_read` (the file read whole by SDL_LoadFile, its format checked by its first bytes, a PNG
  or a JPEG decoded to RGBA, rows from the top), `img_free`, `img_write` (the arguments checked, a PNG for quality 0
  or a JPEG of quality 1-100 encoded to memory, written by SDL_SaveFile). Every procedure is `recursive` (ifx keeps a
  non-recursive procedure's locals in static memory, shared by the threads).

One difference cannot be reproduced: the C++ turns an exception (an allocation failing while the encoded bytes grow)
into `FIG_ERR_EXCEPTION` and "C++ exception: ..."; here the same failure is `FIG_ERR_FAILED` and "'<file>': out of
memory", the message the read gives.

The pictures of the frame (`save_image`, `test_capture`: native/figure_native.cpp calls `fig_image_write`) and the
remote mode's JPEG messages (figure_remote.cpp, through figure_image.h) are still written by figure_image.cpp: they
move with those units, so figure_image.cpp.o stays linked until the hub is ported.

## Tests

`src/tests/fortran/figure_test_image_paths.F90`, built by the `-fortran-a` modes, runs every case through both
implementations in one program and compares them to the byte: reads of PNGs and JPEGs written by the encoder (1 to
4 channels, JPEG qualities 1 to 100), of independent files embedded in it (palettes, 1-bit and 16-bit grey, grey +
alpha, 16-bit RGB, Adam7-interlaced; progressive, grey, 4:4:4, 4:2:2, restart markers, CMYK JPEGs) and of the
repository's images (decoded bytes and sizes); every refusal of a read (no name, missing, a folder, empty, another
format, the signatures alone, cut or damaged PNGs and JPEGs, an IHDR too large or of zero width: status and message);
writes (the files' bytes) and their refusals; a task reading through the public `fig_read_image` while the main
thread reads through the seam, each thread's message its own. The public tests (`figure_test_images`,
`figure_test_pixels`, ...) run on both paths.
