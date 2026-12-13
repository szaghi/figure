# The remote mode on the Fortran path (szaghi/figure#15 P25)

`native/figure_remote.cpp` in Fortran: the HTTP and WebSocket server of `app%init_remote`, the same protocol to the
byte (the C++ file's header documents the messages; `native/figure_remote_client.html` is the client). On the Fortran
path the frame loop is Fortran too (szaghi/figure#15 G3 H6): `src/paths/fortran/hub/figure_hub_remote_loop.F90` calls
`figure_remote_server` directly, and the server feeds the browser's input to the core's io (`figure_core_loop`'s
`core_io_add_*`, `core_io_display_size`). The native frame loop is no longer given this server: its remote sessions
(the current path's, and the side-by-side tests' oracle, `src/tests/fortran/figure_hub_loop_ref.F90`) run
`native/figure_remote.cpp`'s.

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

- `src/tests/figure_test_remote.F90` with `scripts/remote_client.py`: the end-to-end test, on both paths.
- `src/tests/fortran/figure_test_remote_wire.F90`: one scripted session on the C++ loop and server and on the Fortran
  loop and server, every byte sent compared.
- `src/tests/fortran/figure_test_remote_sha1.F90`: SHA-1 on FIPS 180's and RFC 3174's vectors, RFC 6455's handshake.
