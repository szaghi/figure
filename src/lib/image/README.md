# The Fortran path's image files (szaghi/figure#15 G3)

The seam is one module, `figure_image_files`, the PNG and JPEG files under `figure_texture` (`fig_read_image`,
`tex%load`) and figure_testing's pictures (`test_compare_image`'s `.new.png` and `.diff.png`), which stay in src/lib. It
is native/figure_image.cpp (the native layer's C++ up to v0.9) in Fortran over SDL3's C API, with the same arguments,
statuses and messages, word for word.

The pixels are decoded and encoded by the same leaves as the C++ used, from the same copies (third_party/stb), as C
libraries of K1 in native/: `figure_stb_image.c` (stb_image: `fig_stbi_load`, `fig_stbi_failure_reason`,
`fig_stbi_free`) and `figure_stb_image_write.c` (stb_image_write: `fig_stbiw_png`, `fig_stbiw_jpg`, the latter shared
with the remote server). They are compiled with figure_image.cpp's configuration (PNG and JPEG only, no stdio, no HDR or
linear paths, STBI_FAILURE_USERMSG, the encoders' defaults), every stb function static: no `stbi_` symbol is exported,
so a program's own copies do not clash. stb_image keeps its failure reason per thread (the C file stops the build if it
cannot), SDL its error, and the encoder's bytes go to a buffer of the call, so a task may read or write while the main
thread does.

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (G3), not here.

## Module

- `figure_image_files`: `img_read` (the file read whole by SDL_LoadFile, its format checked by its first bytes, a PNG
  or a JPEG decoded to RGBA, rows from the top), `img_free`, `img_write` (the arguments checked, a PNG for quality 0
  or a JPEG of quality 1-100 encoded to memory, written by SDL_SaveFile). Every procedure is `recursive` (ifx keeps a
  non-recursive procedure's locals in static memory, shared by the threads).

One difference could not be reproduced: the C++ turned an exception (an allocation failing while the encoded bytes grow)
into `FIG_ERR_EXCEPTION` and "C++ exception: ..."; here the same failure is `FIG_ERR_FAILED` and "'<file>': out of
memory", the message the read gives.

The pictures of the frame (`save_image`, `test_capture`: figure_hub_pictures) and the remote mode's JPEG messages
(figure_remote_server) are encoded by the same C leaves.

## Tests

Up to v0.9 a side-by-side test compared this seam with the C++ one, to the byte (reads of PNGs and JPEGs of every kind
the decoders take, every refusal of a read with its status and message, writes and their refusals, a task reading while
the main thread reads) in one program, to the bit. Since szaghi/figure#15 P27 its checks are recorded expectations
(src/tests/recorded/, through the shared module figure_test_expect): this implementation's outputs, recorded on the last
commit where the side-by-side suite was green on gnu, nvf and ifx, then replayed and compared to the bit. The public
tests (`figure_test_images`, `figure_test_pixels`, ...) are in the default suite.
