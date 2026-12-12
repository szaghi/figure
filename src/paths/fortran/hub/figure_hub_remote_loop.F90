!< figure_hub_remote_loop, the Fortran loop's remote mode: the server started, waited on, sent each frame, stopped.
module figure_hub_remote_loop
!< figure_hub_remote_loop, the Fortran loop's remote mode: the server started, waited on, sent each frame, stopped.
!<
!< szaghi/figure#15 G3, H6. Path-only, below the seam `figure_hub_loop`, which calls it in remote mode only, at the
!< places below; native/figure_native.cpp's remote branches, word for word, in its order, over the Fortran server
!< (figure_remote_server's `remote_*`, called directly). These procedures are the interface the loop is written
!< against: unreachable while `figure_hub_loop`'s `REMOTE_LOOP` is false (a remote session is the hub's,
!< `fig_init_remote`), every function failing ("figure_hub_remote_loop: no remote loop in this build") and every
!< subroutine doing nothing.
!<
!< The loop's order (figure_hub_loop's `remote_start`, `loop_begin_frame`, `loop_end_frame`, `loop_shutdown`):
!<
!< - init (2562-2595): the loop's checks ("figure is already initialized", "display size must be positive", "port
!<   must be in 0..65535"), the frame options consumed (a page has no window frame), `rem_init`; the contexts made
!<   (`create_contexts`), the display's size, `rem_attach`, the platform's functions (A's `core_platform_headless`:
!<   `rem_clipboard_set`, `rem_clipboard_get`, the loop's link opener, which keeps the link and calls `rem_open_url`,
!<   and the loop's four samplers), the link opened kept empty, `capture_setup`, `hub_set_waker(rem_waker)`,
!<   `hub_loop_start`, the capture, `textures_device(rem_texture_create, rem_texture_update, rem_texture_destroy)` and
!<   `textures_device_pixels(rem_texture_pixels)`, the hub's mirror (mode 3) and hooks,
!<   `hub_set_style_listener(rem_background)`, the file browser (1, 1), the title, `frame_init` (off), the initial
!<   style (its commit sends the page's background), `rem_ready`;
!< - begin (3293-3330), after the shared head (task, frame open, `quit_now`, a test's system theme, the capture's
!<   count): `rem_begin_wait(idle, max_wait_ms, got)`; the loop then takes `quit_now` (`running` 0, no frame), counts
!<   the frames (`got`: `frames_at_least(3)`, else `frame_without_event`), calls `rem_new_frame`; then the shared tail;
!< - end (3442-3446), after the shared head and `Render`: `rem_present`, then the loop's `cpu_pictures` (the test's
!<   frame hook, the capture's file and the pictures from the CPU renderer, as headless);
!< - shutdown (3489-3518): after the application layer, the parts linked, the processes, a frame left open, the
!<   contexts destroyed, the items and the test input reset: `rem_shutdown`; then the state forgotten.
!<
!< What each procedure does:
!<
!< - `rem_init(host, port, bound_port)`: the server started (`remote_start`, `host` '' for 127.0.0.1; 2571), the port
!<   it listens on; on a failure the server's message set.
!< - `rem_attach()`: io's back end flags (RendererHasTextures, RendererHasVtxOffset) and `BackendPlatformName`
!<   "figure_remote" (2575-2578, A's `core_io_backend_remote`).
!< - `rem_ready()`: the clock of the frame-rate cap starts (`st.last_frame = now`, 2592).
!< - `rem_begin_wait(idle, max_wait_ms, got)`: 3301-3319: the wake-up reset (`hub_wake_reset`); the wait (a frame
!<   pending for a slow client: while its queue is busy; else `idle`, the loop's lazy condition) of at most
!<   `max_wait_ms` in `serve`; the frame-rate cap (`serve(ms + 1)` until the last frame's time plus the minimum frame
!<   time); the drain (`serve(0)` while it gets input); FIGURE_DEBUG_WAKE's "frame" line (`remote: %s %.3f s
!<   (max_wait %d ms), frames left %d: ` and the server's wake reasons, `%.3f` by `hub_fixed_text`); `got` input
!<   arrived.
!< - `rem_new_frame()`: 3326-3330 after the frames counted: the frame's time since the last (`float(ns) / 1e9`, at
!<   least 1e-4 s) as `DeltaTime`, the clock kept; under a capture figure_hub_capture's `capture_frame_input`.
!< - `rem_present()`: the frame sent (`send_frame` of the draw data; the atlas's pixels kept there first; 3443).
!< - `rem_shutdown()`: the server stopped (`remote_stop`, 3518).
!< - the textures' device (registered by the loop): `rem_texture_create` (the server's next id, 3549),
!<   `rem_texture_update` (kept and sent to the browser with the texture's filter, 3591), `rem_texture_destroy` (3645),
!<   `rem_texture_pixels` (the server's copy, what the CPU renderer reads: `cpu_texture`, 2276).
!< - for the loop and figure_hub_state: `rem_open_url(url)` (the page opens it, 2383), `rem_waker` (the server's wake
!<   datagram, `remote_wake`; any thread, no allocation), `rem_background(clear)` (the style's commit,
!<   `set_background`, 1534 and 2716), `rem_clipboard_set` and `rem_clipboard_get` (`bind(C)`, Dear ImGui's
!<   `Platform_SetClipboardTextFn` and `Platform_GetClipboardTextFn`: the server's clipboard, 2581-2582).
!<
!< Every procedure is `recursive`; the `bind(C)` callbacks allocate nothing they keep. It uses neither the style engine
!< nor figure_hub_frame nor figure_hub_loop (which use it).
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_long_long, c_null_ptr, c_ptr
use figure_c_native, only : FIG_ERR_FAILED
use figure_os_sdl, only : os_fail

implicit none
private
public :: rem_init, rem_attach, rem_ready, rem_begin_wait, rem_new_frame, rem_present, rem_shutdown
public :: rem_texture_create, rem_texture_update, rem_texture_destroy, rem_texture_pixels
public :: rem_open_url, rem_waker, rem_background, rem_clipboard_set, rem_clipboard_get

character(len=*), parameter :: NONE = 'figure_hub_remote_loop: no remote loop in this build' !< The stubs' message.

contains
   ! ---- the lifecycle ----------------------------------------------------------------------------------------------
   recursive function rem_init(host, port, bound_port) result(status)
   !< The server started (2571).
   character(len=*), intent(in)  :: host       !< Address to listen on ('': 127.0.0.1).
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one), checked by the loop.
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   integer(c_int)                :: status     !< Status.

   bound_port = 0_c_int
   status = os_fail(FIG_ERR_FAILED, NONE)
   endfunction rem_init

   recursive subroutine rem_attach()
   !< io's back end: the renderer's flags and the platform's name (2575-2578); the contexts made.
   endsubroutine rem_attach

   recursive subroutine rem_ready()
   !< The frame-rate cap's clock starts (2592), at the init's end.
   endsubroutine rem_ready

   recursive subroutine rem_begin_wait(idle, max_wait_ms, got)
   !< The wait on the network, the frame-rate cap, the drain (3301-3319).
   logical,        intent(in)  :: idle        !< The loop may wait.
   integer(c_int), intent(in)  :: max_wait_ms !< The longest wait [ms].
   logical,        intent(out) :: got         !< Input arrived.

   got = .false.
   endsubroutine rem_begin_wait

   recursive subroutine rem_new_frame()
   !< The frame's time, the capture's input (3326-3330).
   endsubroutine rem_new_frame

   recursive subroutine rem_present()
   !< The frame sent to the page (3443).
   endsubroutine rem_present

   recursive subroutine rem_shutdown()
   !< The server stopped (3518).
   endsubroutine rem_shutdown

   ! ---- the textures' device ---------------------------------------------------------------------------------------
   recursive function rem_texture_create(width, height, smooth, id) result(status)
   !< The server's next texture id (3549).
   integer(c_int),       intent(in)  :: width  !< Width [pixels].
   integer(c_int),       intent(in)  :: height !< Height [pixels].
   integer(c_int),       intent(in)  :: smooth !< 1: linear filtering, 0 nearest.
   integer(c_long_long), intent(out) :: id     !< Its id.
   integer(c_int)                    :: status !< Status.

   id = 0_c_long_long
   status = os_fail(FIG_ERR_FAILED, NONE)
   endfunction rem_texture_create

   recursive subroutine rem_texture_update(id, width, height, rgba, smooth)
   !< A texture's pixels kept by the server and sent to the browser (3591).
   integer(c_long_long), intent(in) :: id     !< Texture.
   integer(c_int),       intent(in) :: width  !< Width [pixels].
   integer(c_int),       intent(in) :: height !< Height [pixels].
   type(c_ptr),          intent(in) :: rgba   !< Pixels, RGBA, rows from the top.
   integer(c_int),       intent(in) :: smooth !< 1: linear filtering.
   endsubroutine rem_texture_update

   recursive subroutine rem_texture_destroy(id)
   !< A texture forgotten by the server and the browser (3645).
   integer(c_long_long), intent(in) :: id !< Texture.
   endsubroutine rem_texture_destroy

   recursive function rem_texture_pixels(id, width, height, channels, pixels, smooth) result(found)
   !< The server's copy of a texture's pixels, as the CPU renderer reads them (2276): 1 with them, 0 when it has none.
   integer(c_long_long), intent(in)  :: id       !< Texture.
   integer(c_int),       intent(out) :: width    !< Width [pixels].
   integer(c_int),       intent(out) :: height   !< Height [pixels].
   integer(c_int),       intent(out) :: channels !< Bytes a pixel.
   type(c_ptr),          intent(out) :: pixels   !< Pixels.
   integer(c_int),       intent(out) :: smooth   !< 1 linear, 0 nearest.
   integer(c_int)                    :: found    !< 1 found.

   width = 0_c_int
   height = 0_c_int
   channels = 0_c_int
   pixels = c_null_ptr
   smooth = 0_c_int
   found = 0_c_int
   endfunction rem_texture_pixels

   ! ---- the links, the waker, the background, the clipboard --------------------------------------------------------
   recursive subroutine rem_open_url(url)
   !< A link sent to the page, which opens it in the browser (2383).
   character(len=*), intent(in) :: url !< The link.
   endsubroutine rem_open_url

   recursive subroutine rem_waker()
   !< figure_hub_state's waker in remote mode: the server's wake datagram (any thread).
   endsubroutine rem_waker

   recursive subroutine rem_background(clear)
   !< figure_hub_state's style listener in remote mode: the page's background (1534, 2716).
   real(c_float), intent(in) :: clear(3) !< The window's background.
   endsubroutine rem_background

   recursive subroutine rem_clipboard_set(ctx, text) bind(C)
   !< `Platform_SetClipboardTextFn`: the server's clipboard, sent to the browser.
   type(c_ptr), value :: ctx  !< ImGuiContext (not used).
   type(c_ptr), value :: text !< Text, NUL-terminated (NULL: empty).
   endsubroutine rem_clipboard_set

   recursive function rem_clipboard_get(ctx) result(text) bind(C)
   !< `Platform_GetClipboardTextFn`: the server's clipboard, NUL-terminated.
   type(c_ptr), value :: ctx  !< ImGuiContext (not used).
   type(c_ptr)        :: text !< Text.

   text = c_null_ptr
   endfunction rem_clipboard_get
endmodule figure_hub_remote_loop
