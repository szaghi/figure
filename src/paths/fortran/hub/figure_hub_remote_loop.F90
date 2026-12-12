!< figure_hub_remote_loop, the Fortran loop's remote mode: the server started, waited on, sent each frame, stopped.
module figure_hub_remote_loop
!< figure_hub_remote_loop, the Fortran loop's remote mode: the server started, waited on, sent each frame, stopped.
!<
!< szaghi/figure#15 G3, H6. Path-only, below the seam `figure_hub_loop`, which calls it in remote mode only, at the
!< places below; native/figure_native.cpp's remote branches, word for word, in its order, over the Fortran server
!< (figure_remote_server's `remote_*`, called directly: the hub's `fig_set_remote_hooks` is not used by this loop).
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
!<   contexts destroyed, the items and the test input reset: `rem_shutdown`; then the state forgotten (`rem_set_fps`
!<   back to 60, `st.remote_min_dt`'s initial value, in every mode's shutdown).
!<
!< What each procedure does:
!<
!< - `rem_init(host, port, bound_port)`: the server started (`remote_start`, `host` '' for 127.0.0.1; 2571), the port
!<   it listens on; on a failure the server's message set.
!< - `rem_attach()`: io's back end flags (RendererHasTextures, RendererHasVtxOffset) and `BackendPlatformName`
!<   "figure_remote" (2575-2578, A's `core_io_backend_remote`).
!< - `rem_ready()`: the clock of the frame-rate cap starts (`st.last_frame = now`, 2592).
!< - the program's settings (figure_app's `init_remote` through the seam, after the init): `rem_set_fps(max_fps)`,
!<   `fig_set_remote_fps`, the frame-rate cap (`st.remote_min_dt`: 1/max_fps, 0 no cap; the loop's); the server's
!<   `rem_set_compress(mode)`, `rem_set_lossy(on)`, `rem_set_token(text)` and `rem_token(buf)` (`fig_remote_token`:
!<   what fits copied, the token's length).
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
!< The clock is SDL's monotonic one (the server's `net_ticks_ns`), where the C++ reads std::chrono::steady_clock. Every
!< procedure is `recursive`; the `bind(C)` callbacks allocate nothing they keep but the server's clipboard. It uses
!< neither the style engine nor figure_hub_frame nor figure_hub_loop (which use it).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_int, c_long_long, &
                                        c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_c_native, only : FIG_ERR_FAILED, FIG_OK
use figure_core_loop, only : core_io_backend_remote, core_io_delta_time
use figure_hub_capture, only : capture_frame_input, capture_on
use figure_hub_state, only : hub_debug_wake, hub_fixed_text, hub_frames_left, hub_wake_log, hub_wake_reset
use figure_os_sdl, only : os_fail
use figure_remote_net, only : net_ticks_ns
use figure_remote_server, only : remote_clipboard, remote_frame_pending, remote_new_texture_id, remote_open_url,      &
                                 remote_queue_busy, remote_send_frame, remote_serve, remote_set_background,          &
                                 remote_set_clipboard, remote_set_compression, remote_set_lossy, remote_set_token,   &
                                 remote_start, remote_stop, remote_take_wake_reasons, remote_texture_destroy,        &
                                 remote_texture_pixels, remote_texture_update, remote_token, remote_wake

implicit none
private
public :: rem_init, rem_attach, rem_ready, rem_begin_wait, rem_new_frame, rem_present, rem_shutdown
public :: rem_set_fps, rem_set_compress, rem_set_lossy, rem_set_token, rem_token
public :: rem_texture_create, rem_texture_update, rem_texture_destroy, rem_texture_pixels
public :: rem_open_url, rem_waker, rem_background, rem_clipboard_set, rem_clipboard_get

integer(int64), parameter :: NS_PER_MS = 1000000_int64 !< Nanoseconds in a millisecond.
real(c_double), parameter :: MIN_DT_FRESH = 1.0_c_double / 60.0_c_double !< `st.remote_min_dt`'s initial value [s].

real(c_double), save :: min_dt = MIN_DT_FRESH !< `st.remote_min_dt`: the shortest time between frames [s] (0: no cap).
integer(int64), save :: last_frame = 0_int64  !< `st.last_frame`: when the last frame began [ns].

contains
   ! ---- the lifecycle ----------------------------------------------------------------------------------------------
   recursive function rem_init(host, port, bound_port) result(status)
   !< The server started (2571): on `host` ('' 127.0.0.1), `port` (0 any free one); the port it listens on.
   character(len=*), intent(in)  :: host       !< Address to listen on ('': 127.0.0.1).
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one), checked by the loop.
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   integer(c_int)                :: status     !< Status.
   character(len=:), allocatable :: err        !< Why not.
   logical                       :: ok         !< Listening.

   if (len(host) == 0) then
      ok = remote_start('127.0.0.1', port, bound_port, err)
   else
      ok = remote_start(host, port, bound_port, err)
   endif
   if (ok) then
      status = FIG_OK
   else
      status = os_fail(FIG_ERR_FAILED, err)
   endif
   endfunction rem_init

   recursive subroutine rem_attach()
   !< io's back end: the renderer's flags and the platform's name (2575-2578); the contexts made.

   call core_io_backend_remote()
   endsubroutine rem_attach

   recursive subroutine rem_ready()
   !< The frame-rate cap's clock starts (2592), at the init's end.

   last_frame = net_ticks_ns()
   endsubroutine rem_ready

   recursive subroutine rem_set_fps(max_fps)
   !< `fig_set_remote_fps`: the most frames a second (`st.remote_min_dt` = 1/max_fps; 0 or less: no cap).
   real(c_double), intent(in) :: max_fps !< Frames a second.

   if (max_fps > 0.0_c_double) then
      min_dt = 1.0_c_double / max_fps
   else
      min_dt = 0.0_c_double
   endif
   endsubroutine rem_set_fps

   recursive subroutine rem_set_compress(mode)
   !< `fig_set_remote_compress`: frames and textures deflated, 0 auto (while the client is the bottleneck), 1 always,
   !< 2 never.
   integer(c_int), intent(in) :: mode !< Mode.

   call remote_set_compression(int(mode, int32))
   endsubroutine rem_set_compress

   recursive subroutine rem_set_lossy(on)
   !< `fig_set_remote_lossy`: a user texture updated in consecutive frames sent as JPEG until it is still (true).
   logical, intent(in) :: on !< JPEG while changing.

   call remote_set_lossy(on)
   endsubroutine rem_set_lossy

   recursive subroutine rem_set_token(text)
   !< `fig_set_remote_token`: the access token of the page and the WebSocket (empty: none).
   character(len=*), intent(in) :: text !< Token.

   call remote_set_token(text)
   endsubroutine rem_set_token

   recursive function rem_token(buf) result(length)
   !< `fig_remote_token`: the access token into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< The token's length.
   type(c_ptr)                     :: p      !< The token.
   character(kind=c_char), pointer :: c(:)   !< Its bytes.
   integer                         :: k      !< Byte.

   call remote_token(p, length)
   if (length <= 0_c_int .or. .not. c_associated(p)) return
   call c_f_pointer(p, c, [length])
   do k = 1, min(int(length), len(buf))
      buf(k:k) = c(k)
   enddo
   endfunction rem_token

   recursive subroutine rem_begin_wait(idle, max_wait_ms, got)
   !< The wait on the network, the frame-rate cap, the drain (3301-3319): the same lazy redraw as a window's, waiting
   !< on the network instead of SDL's queue; then the cap (a browser has no vsync to pace the program), input arriving
   !< meanwhile gathered into the next frame. A wake-up (`remote_wake`'s datagram) is input to `serve`; reset before
   !< the wait, so that one during it is never lost.
   logical,        intent(in)  :: idle        !< The loop may wait.
   integer(c_int), intent(in)  :: max_wait_ms !< The longest wait [ms].
   logical,        intent(out) :: got         !< Input arrived.
   logical                     :: wait        !< This begin waits.
   logical                     :: debug       !< FIGURE_DEBUG_WAKE.
   logical                     :: more        !< A serve's answer.
   integer(c_int)              :: left_before !< Frames left before the wait.
   integer(int64)              :: t_wait      !< When the wait began [ns].
   integer(int64)              :: next        !< When the next frame may begin [ns].
   integer(int64)              :: t           !< Now [ns].

   call hub_wake_reset()
   if (remote_frame_pending()) then ! a frame skipped for a slow client: wait until its queue drains
      wait = remote_queue_busy()
   else
      wait = idle
   endif
   left_before = hub_frames_left()
   debug = hub_debug_wake()
   t_wait = 0_int64
   if (debug) t_wait = net_ticks_ns()
   if (wait) then
      got = remote_serve(int(max_wait_ms, int32))
   else
      got = remote_serve(0_int32)
   endif
   ! std::chrono's duration<double> to the clock's nanoseconds: truncated
   next = last_frame + int(min_dt * 1.0e9_c_double, int64)
   t = net_ticks_ns()
   do while (t < next)
      more = remote_serve(int((next - t) / NS_PER_MS, int32) + 1_int32)
      got = more .or. got
      t = net_ticks_ns()
   enddo
   do while (remote_serve(0_int32)) ! drain what else arrived
      got = .true.
   enddo
   if (debug) call wake_line(wait, real(net_ticks_ns() - t_wait, real64) / 1.0e9_real64, max_wait_ms, left_before)
   endsubroutine rem_begin_wait

   recursive subroutine rem_new_frame()
   !< The frame's time, the capture's input (3326-3330): the time since the last frame (`duration<float>`: float of the
   !< nanoseconds over 1e9, at least 1e-4 s) as `DeltaTime`; under a capture the fixed clock and the script (the
   !< browser's input goes on).
   integer(int64) :: now !< Now [ns].
   real(c_float)  :: dt  !< The frame's time [s].

   now = net_ticks_ns()
   dt = real(now - last_frame, c_float) / 1.0e9_c_float
   last_frame = now
   if (dt > 0.0_c_float) then
      call core_io_delta_time(dt)
   else
      call core_io_delta_time(1.0e-4_c_float)
   endif
   if (capture_on()) call capture_frame_input()
   endsubroutine rem_new_frame

   recursive subroutine rem_present()
   !< The frame sent to the page (3443): the atlas's pixels kept there first.

   call remote_send_frame()
   endsubroutine rem_present

   recursive subroutine rem_shutdown()
   !< The server stopped (3518): what is queued sent with a close frame, within 2 s; every socket closed.

   call remote_stop()
   endsubroutine rem_shutdown

   ! ---- the textures' device ---------------------------------------------------------------------------------------
   recursive function rem_texture_create(width, height, smooth, id) result(status)
   !< The server's next texture id (3549), shared with Dear ImGui's textures.
   integer(c_int),       intent(in)  :: width  !< Width [pixels].
   integer(c_int),       intent(in)  :: height !< Height [pixels].
   integer(c_int),       intent(in)  :: smooth !< 1: linear filtering, 0 nearest.
   integer(c_long_long), intent(out) :: id     !< Its id.
   integer(c_int)                    :: status !< Status.

   id = int(remote_new_texture_id(), c_long_long)
   status = FIG_OK
   endfunction rem_texture_create

   recursive subroutine rem_texture_update(id, width, height, rgba, smooth)
   !< A texture's pixels kept by the server and sent to the browser with its filter (3591).
   integer(c_long_long), intent(in) :: id     !< Texture.
   integer(c_int),       intent(in) :: width  !< Width [pixels].
   integer(c_int),       intent(in) :: height !< Height [pixels].
   type(c_ptr),          intent(in) :: rgba   !< Pixels, RGBA, rows from the top.
   integer(c_int),       intent(in) :: smooth !< 1: linear filtering.

   call remote_texture_update(int(id, int64), int(width, int32), int(height, int32), rgba, smooth /= 0_c_int)
   endsubroutine rem_texture_update

   recursive subroutine rem_texture_destroy(id)
   !< A texture forgotten by the server and the browser (3645).
   integer(c_long_long), intent(in) :: id !< Texture.

   call remote_texture_destroy(int(id, int64))
   endsubroutine rem_texture_destroy

   recursive function rem_texture_pixels(id, width, height, channels, pixels, smooth) result(found)
   !< The server's copy of a texture's pixels, as the CPU renderer reads them (2276): 1 with them (RGBA), 0 when it has
   !< none.
   integer(c_long_long), intent(in)  :: id       !< Texture.
   integer(c_int),       intent(out) :: width    !< Width [pixels].
   integer(c_int),       intent(out) :: height   !< Height [pixels].
   integer(c_int),       intent(out) :: channels !< Bytes a pixel.
   type(c_ptr),          intent(out) :: pixels   !< Pixels.
   integer(c_int),       intent(out) :: smooth   !< 1 linear, 0 nearest.
   integer(c_int)                    :: found    !< 1 found.

   channels = 0_c_int
   found = 0_c_int
   if (.not. remote_texture_pixels(int(id, int64), width, height, pixels, smooth)) return
   channels = 4_c_int
   found = 1_c_int
   endfunction rem_texture_pixels

   ! ---- the links, the waker, the background, the clipboard --------------------------------------------------------
   recursive subroutine rem_open_url(url)
   !< A link sent to the page, which opens it in the browser (2383, message 9).
   character(len=*), intent(in) :: url !< The link.

   call remote_open_url(url)
   endsubroutine rem_open_url

   recursive subroutine rem_waker()
   !< figure_hub_state's waker in remote mode: the server's wake datagram (any thread; nothing once it stopped).

   call remote_wake()
   endsubroutine rem_waker

   recursive subroutine rem_background(clear)
   !< figure_hub_state's style listener in remote mode: the page's background, sent now and to every client that
   !< connects (1534, 2716).
   real(c_float), intent(in) :: clear(3) !< The window's background.

   call remote_set_background(clear(1), clear(2), clear(3))
   endsubroutine rem_background

   recursive subroutine rem_clipboard_set(ctx, text) bind(C)
   !< `Platform_SetClipboardTextFn`: the server's clipboard, sent to the browser (message 7).
   type(c_ptr), value              :: ctx  !< ImGuiContext (not used).
   type(c_ptr), value              :: text !< Text, NUL-terminated (NULL: empty).
   character(kind=c_char), pointer :: c(:) !< Its bytes.
   integer                         :: n    !< Its length.

   n = 0
   if (c_associated(text)) then
      call c_f_pointer(text, c, [huge(0)])
      do while (c(n + 1) /= c_null_char)
         n = n + 1
      enddo
   endif
   if (n == 0) then
      call remote_set_clipboard('')
   else
      call set_from(c(1:n))
   endif
   endsubroutine rem_clipboard_set

   recursive function rem_clipboard_get(ctx) result(text) bind(C)
   !< `Platform_GetClipboardTextFn`: the server's clipboard, NUL-terminated (the program's last copy or the browser's
   !< last paste).
   type(c_ptr), value :: ctx  !< ImGuiContext (not used).
   type(c_ptr)        :: text !< Text.

   text = remote_clipboard()
   endfunction rem_clipboard_get

   ! ---- private ----------------------------------------------------------------------------------------------------
   recursive subroutine set_from(bytes)
   !< The server's clipboard set from C's bytes (without their NUL).
   character(kind=c_char), intent(in) :: bytes(:) !< Bytes.
   character(len=size(bytes))         :: text     !< As text.
   integer                            :: k        !< Byte.

   do k = 1, size(bytes)
      text(k:k) = bytes(k)
   enddo
   call remote_set_clipboard(text)
   endsubroutine set_from

   recursive subroutine wake_line(wait, seconds, max_wait_ms, left_before)
   !< FIGURE_DEBUG_WAKE's "frame" line of a remote begin: `remote: %s %.3f s (max_wait %d ms), frames left %d: `, then
   !< the server's wake reasons ("max_wait" or "-" for none, as the wait was or not).
   logical,        intent(in)       :: wait        !< The begin waited.
   real(real64),   intent(in)       :: seconds     !< How long [s].
   integer(c_int), intent(in)       :: max_wait_ms !< The longest wait [ms].
   integer(c_int), intent(in)       :: left_before !< Frames left before the wait.
   character(len=256)               :: line        !< The detail.
   character(len=12)                :: num         !< A number as text.
   integer(int32)                   :: n           !< Its length.
   type(c_ptr)                      :: p           !< The reasons.
   integer(c_int)                   :: nr          !< Their length.
   character(kind=c_char), pointer  :: why(:)      !< Their bytes.
   integer(int32)                   :: k           !< Byte.

   n = 0_int32
   if (wait) then
      call put(line, n, 'remote: waited ')
   else
      call put(line, n, 'remote: no wait, ')
   endif
   call hub_fixed_text(seconds, 3_int32, line, n)
   write(num, '(I0)') max_wait_ms
   call put(line, n, ' s (max_wait '//trim(num)//' ms), frames left ')
   write(num, '(I0)') left_before
   call put(line, n, trim(num)//': ')
   call remote_take_wake_reasons(p, nr)
   if (nr > 0_c_int .and. c_associated(p)) then
      call c_f_pointer(p, why, [nr])
      do k = 1_int32, int(nr, int32)
         call put(line, n, why(k))
      enddo
   elseif (wait) then
      call put(line, n, 'max_wait')
   else
      call put(line, n, '-')
   endif
   call hub_wake_log('frame', line(1:n))
   endsubroutine wake_line

   recursive subroutine put(buf, n, text)
   !< `text` appended to `buf` at `n`; what does not fit is dropped.
   character(len=*), intent(inout) :: buf  !< Buffer.
   integer(int32),   intent(inout) :: n    !< Characters in use.
   character(len=*), intent(in)    :: text !< Text.
   integer(int32)                  :: k    !< Characters copied.

   k = min(len(text, int32), len(buf, int32) - n)
   if (k <= 0_int32) return
   buf(n + 1_int32:n + k) = text(1:k)
   n = n + k
   endsubroutine put
endmodule figure_hub_remote_loop
