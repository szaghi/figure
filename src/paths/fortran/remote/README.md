# The remote mode on the Fortran path (szaghi/figure#15 P25)

`native/figure_remote.cpp` (the native layer's C++ up to v0.9) in Fortran: the HTTP and WebSocket server of
`app%init_remote`, the same protocol to the byte (the C++ file's header documented the messages;
`native/figure_remote_client.html` is the client). The frame loop is Fortran too (szaghi/figure#15 G3 H6):
`src/paths/fortran/hub/figure_hub_remote_loop.F90` calls `figure_remote_server` directly, and the server feeds the
browser's input to the core's io (`figure_core_loop`'s `core_io_add_*`, `core_io_display_size`).

## Modules

- `figure_remote_server`: the server: connections and textures by integer handle, HTTP (headers read with StringiFor),
  the handshake (SHA-1 and BeFoR64's base64), WebSocket frames, input events into Dear ImGui's IO, the frame messages
  the core gives (figure_core_render's frame and texture requests), deflate (miniz) and JPEG (stb_image_write, through
  `native/figure_stb_image_write.c`) kept as C (K1), compression modes, lossy textures, the wake socket.
- `figure_remote_net`: sockets and system services: libc on POSIX (`poll`, non-blocking sockets), Winsock loaded at run
  time on Windows (`SDL_LoadObject`, `SDL_LoadFunction`), the random token's bytes, SDL's clock and mutex. The platform
  is the preprocessor's (`_WIN32`, `__APPLE__`, else Linux); gfortran with `-std=` predefines neither, so a gfortran
  build for macOS or Windows passes `-D__APPLE__` or `-D_WIN32`.
- `figure_remote_bytes`: the growable byte queues the messages and the connections use.
- `figure_remote_sha1`: SHA-1 (FIPS 180-4) for the handshake.
- `figure_remote_page`: the client page, generated from the HTML by `scripts/gen_remote_page.py` (checked by
  `scripts/check_sync.py`).

## Tests

- `src/tests/figure_test_remote.F90` with `scripts/remote_client.py`: the end-to-end test.
- Up to v0.9 a side-by-side test ran one scripted session on the C++ loop and server and on the Fortran ones and
  compared every byte sent; since szaghi/figure#15 P27 its checks are recorded expectations (src/tests/recorded/,
  through the shared module figure_test_expect), recorded on the last commit where the side-by-side suite was green on
  gnu, nvf and ifx, then replayed and compared to the bit.
- `figure_test_remote_sha1`: SHA-1 on FIPS 180's and RFC 3174's vectors, RFC 6455's handshake.
