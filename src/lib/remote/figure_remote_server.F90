!< figure_remote_server, the remote mode's HTTP and WebSocket server on the Fortran path: the UI in a web browser.
module figure_remote_server
!< figure_remote_server, the remote mode's HTTP and WebSocket server on the Fortran path: the UI in a web browser.
!<
!< szaghi/figure#15 P25: native/figure_remote.cpp in Fortran, the same protocol to the byte (below;
!< native/figure_remote_client.html is the client). One client at a time: `GET /` answers the client page,
!< `GET /ws` upgrades to a WebSocket (RFC 6455: `Sec-WebSocket-Accept`, the base64 by BeFoR64 of the SHA-1 of the key
!< and the protocol's GUID), both refused (403) without the access token in their address. Server to client: binary
!< messages, little-endian (a frame of draw lists, textures, a texture destroyed, the background, a frame unchanged, the
!< clipboard, a JPEG texture, a URL to open), frames and textures deflated by miniz when compression is on; a user
!< texture changing in consecutive frames goes as JPEG (stb_image_write, native/figure_stb_image_write.c; K1) until it
!< is still. Client to server: text messages, one input event each, fed to the core's io (figure_core_loop's
!< `core_io_add_*` and, for the browser's size, `core_io_display_size`).
!<
!< The Fortran path's frame loop calls this module directly (figure_hub_remote_loop, szaghi/figure#15 G3 H6):
!< `start`, `serve` (wait on the
!< network for input, at most a time-out), `send_frame` (the frame just rendered, the core's frame as figure_render's,
!< figure_core_render), the user textures, the clipboard, `wake` (from any thread: a datagram to
!< the wake socket, under a mutex; recursive, as what it calls) and `stop`. Connections, textures and the frame's textures are held
!< by integer handle (#15 §5); textures stay sorted by id (figure_remote.cpp's std::map order: the byte stream
!< depends on it), their pixels moved, never copied, when the table grows or shrinks, so `texture_pixels` stays valid
!< until the texture itself changes. The messages are built in buffers kept from frame to frame. The HTTP request's
!< headers are read with StringiFor. Times are SDL's monotonic clock.
!<
!< The protocol (the header of native/figure_remote.cpp, the C++ server up to v0.9, kept here with it):
!< One client at a time. GET / answers the client page; GET /ws upgrades to a WebSocket. Server to client: binary
!< messages, little-endian (the client is JavaScript on little-endian hardware):
!<   1 frame:    u8 1, f32 display_w, display_h, u32 lists; per list: u32 vtx_count, idx_count, cmd_count, flags,
!<               the vertices: if flags bit 0, compact, vtx_count x (i16 x, y in 1/4 pixel, u16 u, v in 1/65535,
!<               u32 rgba) = 12 bytes, else vtx_count x ImDrawVert (f32 x, y, u, v, u32 rgba) = 20 bytes (a list
!<               with a position beyond +-8191 pixels or a uv outside [0, 1]); idx_count x u16 (padded to 4 bytes),
!<               cmd_count x (f32 clip x1, y1, x2, y2, u32 texture, idx_offset, elem_count, vtx_offset): each
!<               command draws elem_count indices from idx_offset, every index counted from vertex vtx_offset (a
!<               list may hold more than 65536 vertices: the core then starts a new vertex range, the 16-bit
!<               indices are relative to it)
!<   2 texture:  u8 2, u32 id, width, height, flags (bit 0: linear filtering, else nearest), then width x height x 4
!<               RGBA bytes (created or replaced)
!<   3 destroy:  u8 3, u32 id
!<   4 background: u8 4, f32 r, g, b (0 to 1): the colour behind the windows (sent on connection and on change)
!<   6 deflated: u8 6, then a zlib stream (RFC 1950) holding one message of the kinds above: frames and textures
!<               are deflated when compression is on (always, or in auto mode while the client is the bottleneck)
!<   5 unchanged: u8 5: the frame equals the last one sent, which is not sent again; at most once per second, so the
!<               client knows the program is alive (an idle interface sends nothing else)
!<   7 clipboard: u8 7, then UTF-8 text: the program copied it (Dear ImGui's copy, ig_set_clipboard); the page writes it
!<               to the browser's clipboard where the browser allows it (a secure context, such as localhost)
!<   8 JPEG texture: u8 8, u32 id, width, height, flags (as kind 2), then a baseline JPEG (JFIF) of width x height
!<               pixels, alpha 255: a user texture that is changing (updated in two consecutive frames, the 3-D view
!<               while the camera moves), sent lossy at quality 75 while it changes; a lossless texture (kind 2)
!<               replaces it once it is still (not updated for 150 ms) and drawn, with a frame or on its own. Never
!<               deflated
!<   9 open URL: u8 9, then the UTF-8 URL of a link the user clicked (ig_text_link_url); the page opens it in a new tab
!< Textures go out with the frames, before the frame that draws them: an update kept while frames are skipped for a
!< slow client is sent once, its latest pixels, with the next frame that goes.
!< Access: unless the token is disabled, GET / and GET /ws need `?token=<token>` in their target, else 403. The token is
!< 32 hex digits (128 bits from the system's cryptographic generator) made at start, or the program's own.
!< Client to server: text messages, one event each: "m:x,y" mouse position, "b:button,down", "w:dx,dy" wheel,
!< "k:down,code" key (KeyboardEvent.code), "c:text" typed characters, "s:width,height" canvas size, "p:text" the
!< browser's clipboard (sent on a paste, before the key that pastes).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_f_pointer, c_float, c_funloc, c_funptr, c_int, &
                                        c_long, c_long_long, c_loc, c_null_char, c_null_ptr, c_ptr, c_short
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use befor64, only : b64_encode, b64_init
use figure_core_loop, only : core_io_add_chars, core_io_add_key, core_io_add_mouse_button, core_io_add_mouse_pos, &
                            core_io_add_wheel, core_io_display_size
use figure_core_render, only : core_render_frame, core_texture_at, core_texture_count, core_texture_id, &
                               core_texture_pixels, core_texture_set, core_texture_state
use figure_cimgui_enums, only : ImGuiKey_A, ImGuiKey_Backspace, ImGuiKey_C, ImGuiKey_Delete, ImGuiKey_DownArrow, &
                                ImGuiKey_End, ImGuiKey_Enter, ImGuiKey_Escape, ImGuiKey_Home, ImGuiKey_Insert, &
                                ImGuiKey_KeypadEnter, ImGuiKey_LeftAlt, ImGuiKey_LeftArrow, ImGuiKey_LeftCtrl, &
                                ImGuiKey_LeftShift, ImGuiKey_LeftSuper, ImGuiKey_None, ImGuiKey_PageDown, &
                                ImGuiKey_PageUp, ImGuiKey_RightAlt, ImGuiKey_RightArrow, ImGuiKey_RightCtrl, &
                                ImGuiKey_RightShift, ImGuiKey_RightSuper, ImGuiKey_Space, ImGuiKey_Tab, &
                                ImGuiKey_UpArrow, ImGuiKey_V, ImGuiKey_X, ImGuiKey_Y, ImGuiKey_Z, ImGuiMod_Alt, &
                                ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Super, ImGuiMouseButton_COUNT, &
                                ImTextureFormat_Alpha8, ImTextureStatus_Destroyed, ImTextureStatus_OK, &
                                ImTextureStatus_WantCreate, ImTextureStatus_WantDestroy, ImTextureStatus_WantUpdates
use figure_remote_bytes, only : bytes_clear, bytes_drop, bytes_equal, bytes_len, bytes_reserve, bytes_t, bytes_text, &
                                put_bytes, put_f32, put_memory, put_queue, put_text, put_u16, put_u32, put_u8, to_byte
use figure_remote_net, only : NO_SOCKET, POLL_DONE, POLL_IN, POLL_OUT, SOCK, net_accept, net_close, net_listen, &
                              net_mutex_create, net_mutex_lock, net_mutex_unlock, net_open_wake, net_poll, &
                              net_random, net_recv, net_send, net_ticks_ns, net_would_block, pollfd_t
use figure_remote_page, only : remote_page, REMOTE_PAGE_LEN
use figure_remote_sha1, only : sha1
use figure_render, only : render_frame, RENDER_DRAW
use stringifor, only : string

implicit none
private
public :: remote_start, remote_stop, remote_serve, remote_wake, remote_take_wake_reasons, remote_frame_pending
public :: remote_queue_busy, remote_send_frame, remote_texture_update, remote_texture_destroy, remote_texture_pixels
public :: remote_set_background, remote_set_compression, remote_set_lossy, remote_set_token, remote_token
public :: remote_set_clipboard, remote_clipboard, remote_open_url, remote_new_texture_id, remote_frames_served

character(len=*), parameter :: GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11' !< RFC 6455's.
character(len=*), parameter :: CRLF = achar(13)//achar(10)                  !< HTTP's line end.
integer(int64), parameter   :: NS_PER_MS = 1000000_int64                     !< Nanoseconds in a millisecond.
integer(int64), parameter   :: STILL_NS = 150_int64 * NS_PER_MS              !< A texture unchanged this long is still.
integer(int64), parameter   :: SECOND_NS = 1000_int64 * NS_PER_MS            !< A second [ns].
integer(int64), parameter   :: CHUNK = 1048576_int64                         !< The most bytes a send is given.

type :: connection_t
   !< An HTTP connection, or the WebSocket client.
   integer(SOCK) :: s = NO_SOCKET        !< Socket.
   logical       :: websocket = .false.  !< Handshake done.
   logical       :: close_after = .false. !< Plain HTTP: close once the answer is sent.
   type(bytes_t) :: in                   !< Bytes received, not yet parsed.
   type(bytes_t) :: out                  !< Bytes to send.
endtype connection_t

type :: texture_t
   !< A texture's last pixels, kept to be sent (and sent again to a new client).
   integer(int64)             :: id = 0_int64      !< Id.
   integer(int32)             :: width = 0_int32   !< Width [pixels].
   integer(int32)             :: height = 0_int32  !< Height [pixels].
   logical                    :: linear = .false.  !< Linear filtering, else nearest.
   logical                    :: user = .false.    !< A program's texture, not the core's.
   logical                    :: dirty = .false.   !< Updated since it was last sent.
   logical                    :: moving = .false.  !< Its last two updates came in consecutive frames.
   logical                    :: lossy = .false.   !< The client holds a JPEG of it.
   integer(int64)             :: updated = 0_int64 !< The frame of its last update.
   integer(int64)             :: changed = 0_int64 !< The time of its last update [ns].
   integer(int8), allocatable :: rgba(:)           !< Pixels, RGBA rows from the top.
endtype texture_t

! the server (figure_remote.cpp's server_t)
integer(SOCK)                             :: listener = NO_SOCKET   !< The listener.
type(connection_t), allocatable, target   :: conns(:)               !< Connections (1:nconn).
integer(int32)                            :: nconn = 0_int32        !< Connections.
type(texture_t), allocatable, target      :: textures(:)            !< Live textures (1:ntex), sorted by id.
integer(int32)                            :: ntex = 0_int32         !< Textures.
integer(int64)                            :: next_id = 1_int64      !< The next texture id.
logical                                   :: resend = .false.       !< A client connected: send every texture.
character(len=:), allocatable, target     :: token                  !< The access token (empty: none).
type(bytes_t), target                     :: last_frame             !< The last frame message sent.
integer(int64)                            :: unsent_frame = 0_int64 !< Its bytes still in the client's queue.
logical                                   :: pending = .false.      !< A frame was skipped for a busy queue.
integer(int32)                            :: compress = 0_int32     !< 0 auto, 1 always, 2 never.
logical                                   :: lossy = .true.         !< Changing user textures as JPEG.
integer(int64)                            :: frame_no = 1_int64     !< The frame being drawn.
integer(int64), allocatable               :: drawn(:)               !< The textures the last frame sent draws.
integer(int32)                            :: ndrawn = 0_int32       !< Their count.
logical                                   :: skipped = .false.      !< A frame was ever skipped.
integer(int64)                            :: last_skip = 0_int64    !< When a frame was last skipped [ns].
logical                                   :: sent = .false.         !< A message ever went out.
integer(int64)                            :: last_sent = 0_int64    !< When a message last went out [ns].
real(c_float)                             :: background(3) = [0.10_c_float, 0.10_c_float, 0.11_c_float] !< Behind.
character(kind=c_char, len=:), allocatable, target :: clipboard     !< The clipboard, NUL-terminated.
! the wake socket, its mutex (created once), the wake reasons
integer(SOCK)                             :: wake_socket = NO_SOCKET !< The wake socket.
type(c_ptr)                               :: wake_mutex = c_null_ptr !< Its mutex.
character(len=1, kind=c_char), target     :: wake_byte = 'w'         !< What a wake-up sends.
character(len=:), allocatable             :: reasons                 !< What ended serve's waits (FIGURE_DEBUG_WAKE).
character(len=:), allocatable, target     :: taken                   !< The reasons taken last.
integer(int64)                            :: frames_served = 0_int64 !< send_frame calls since the program started.
! buffers kept from frame to frame
type(bytes_t), target                     :: msg                    !< A message being built.
type(bytes_t), target                     :: zmsg                   !< A deflated message.
type(bytes_t), target                     :: jmsg                   !< A JPEG message.
type(bytes_t), target                     :: small                  !< A short message.
type(render_frame), save                  :: frame                  !< The frame being sent.
integer(int8), allocatable                :: rgba_tmp(:)            !< An alpha-only texture as RGBA.
type(pollfd_t), allocatable               :: fds(:)                 !< The sockets waited on.
integer(int32), allocatable               :: fd_of(:)               !< Each connection's entry in fds (0: none).
integer(int8)                             :: rbuf(16384)            !< Received bytes.

interface
   function mz_compressBound(n) result(bound) bind(C, name='mz_compressBound')
   !< miniz: the most bytes deflating n bytes makes.
   import :: c_long
   integer(c_long), value :: n     !< Bytes (mz_ulong).
   integer(c_long)        :: bound !< Bound.
   endfunction mz_compressBound

   function mz_compress2(dest, dest_len, src, src_len, level) result(status) bind(C, name='mz_compress2')
   !< miniz: a zlib stream (RFC 1950) of src at a level; MZ_OK (0) on success.
   import :: c_int, c_long, c_ptr
   type(c_ptr),     value :: dest     !< Output.
   integer(c_long)        :: dest_len !< Its room in, its length out.
   type(c_ptr),     value :: src      !< Input.
   integer(c_long), value :: src_len  !< Its length.
   integer(c_int),  value :: level    !< Level.
   integer(c_int)         :: status   !< Status.
   endfunction mz_compress2

   function fig_stbiw_jpg(write, context, width, height, comp, pixels, quality) result(ok) bind(C, name='fig_stbiw_jpg')
   !< stb_image_write's JPEG of the pixels, through `write` (native/figure_stb_image_write.c): 1, 0 on failure.
   import :: c_funptr, c_int, c_ptr
   type(c_funptr), value :: write   !< Writer.
   type(c_ptr),    value :: context !< Its context.
   integer(c_int), value :: width   !< Width [pixels].
   integer(c_int), value :: height  !< Height [pixels].
   integer(c_int), value :: comp    !< Channels.
   type(c_ptr),    value :: pixels  !< Pixels.
   integer(c_int), value :: quality !< Quality, 1 to 100.
   integer(c_int)        :: ok      !< 1 encoded.
   endfunction fig_stbiw_jpg

   function strtof(text, endp) result(v) bind(C, name='strtof')
   !< C's strtof (what sscanf's %f reads with).
   import :: c_float, c_ptr
   type(c_ptr), value :: text !< NUL-terminated text.
   type(c_ptr)        :: endp !< Where the number ends.
   real(c_float)      :: v    !< Number.
   endfunction strtof

   function strtol(text, endp, base) result(v) bind(C, name='strtol')
   !< C's strtol (what sscanf's %d reads with).
   import :: c_int, c_long, c_ptr
   type(c_ptr),    value :: text !< NUL-terminated text.
   type(c_ptr)           :: endp !< Where the number ends.
   integer(c_int), value :: base !< Base.
   integer(c_long)       :: v    !< Number.
   endfunction strtol
endinterface

contains
   ! ---- the hooks' side: what figure_remote.cpp's namespace figure_remote offers ---------------------------------------

   function remote_start(host, port, bound_port, err) result(ok)
   !< Listen on host:port (port 0: any free port); the port bound. False on failure, with `err`.
   character(len=*),              intent(in)  :: host       !< Host.
   integer(c_int),                intent(in)  :: port       !< Port.
   integer(c_int),                intent(out) :: bound_port !< Port bound.
   character(len=:), allocatable, intent(out) :: err        !< Why not.
   logical                                    :: ok         !< Listening.

   err = ''
   bound_port = 0_c_int
   call reset()
   token = random_token()
   ok = len(token) > 0
   if (.not. ok) then
      err = "cannot make the access token: the system's random generator is unavailable"
      return
   endif
   ok = net_listen(host, port, listener, bound_port, err)
   if (.not. ok) return
   if (.not. c_associated(wake_mutex)) wake_mutex = net_mutex_create()
   ok = open_wake(err)
   if (.not. ok) then
      call net_close(listener)
      listener = NO_SOCKET
      bound_port = 0_c_int
   endif
   endfunction remote_start

   subroutine remote_stop()
   !< Send what is queued and a close frame to the client, within 2 s; then close every socket and forget everything.
   type(pollfd_t)  :: p(1) !< A socket waited on for writing.
   integer(int64)  :: end  !< The time limit [ns].
   integer(int32)  :: k, c !< Connection, the client.

   c = client()
   if (c > 0_int32) then
      call bytes_clear(small)
      call ws_append(c, 8_int32, small)
   endif
   end = net_ticks_ns() + 2_int64 * SECOND_NS
   do k = 1_int32, nconn
      do while (conns(k)%s /= NO_SOCKET .and. bytes_len(conns(k)%out) > 0_int64)
         if (net_ticks_ns() >= end) exit
         p(1)%fd = conns(k)%s
         p(1)%events = POLL_OUT
         p(1)%revents = 0_c_short
         if (net_poll(p, 1_int32, 100_int32) > 0_int32) call flush(k)
      enddo
   enddo
   do k = 1_int32, nconn
      if (conns(k)%s /= NO_SOCKET) call net_close(conns(k)%s)
   enddo
   if (listener /= NO_SOCKET) call net_close(listener)
   call close_wake()
   call reset()
   endsubroutine remote_stop

   function remote_serve(timeout_ms) result(got)
   !< Serve the network for at most timeout_ms: one wait at a time until input arrives (or a client connects), a skipped
   !< frame can be sent, or the time is up. True when the UI must be redrawn.
   integer(int32), intent(in) :: timeout_ms !< Time-out [ms].
   logical                    :: got        !< Redraw.
   integer(int64)             :: end        !< The time limit [ns].
   integer(int64)             :: still      !< Time until a texture held as JPEG is still [ms] (-1: none).
   integer(int64)             :: left       !< Time left [ms].
   integer(int32)             :: c          !< The client.
   logical                    :: was_busy   !< The queue was busy before the wait.

   end = net_ticks_ns() + int(timeout_ms, int64) * NS_PER_MS
   do
      ! a texture the client holds as JPEG became still while the program waits: its exact pixels now; the wait ends
      ! when the next one is still
      still = -1_int64
      c = client()
      if (c > 0_int32 .and. unsent_frame == 0_int64) then
         still = send_still(c)
         call flush(c)
      endif
      left = (end - net_ticks_ns()) / NS_PER_MS
      was_busy = unsent_frame > 0_int64
      if (still >= 0_int64) then
         got = serve_once(int(max(min(left, still + 1_int64), 0_int64), int32))
      else
         got = serve_once(int(max(left, 0_int64), int32))
      endif
      if (got) return
      if (pending .and. was_busy .and. unsent_frame == 0_int64) then ! the latest frame can be sent now
         reasons = reasons//'frame-ready '
         got = .true.
         return
      endif
      if (left <= 0_int64) return
   enddo
   endfunction remote_serve

   recursive subroutine remote_wake()
   !< From any thread: end serve's wait at once (a datagram to the wake socket). Recursive, as what it calls: ifx keeps a
   !< non-recursive procedure's locals in static memory, which two threads would share.
   integer(int64) :: n !< Bytes sent.

   call net_mutex_lock(wake_mutex)
   if (wake_socket /= NO_SOCKET) n = net_send(wake_socket, c_loc(wake_byte), 1_int64)
   call net_mutex_unlock(wake_mutex)
   endsubroutine remote_wake

   subroutine remote_take_wake_reasons(p, n)
   !< What ended serve's waits since the last call: its text (valid until the next call), cleared.
   type(c_ptr),    intent(out) :: p !< Text.
   integer(c_int), intent(out) :: n !< Its length.

   if (.not. allocated(reasons)) reasons = ''
   taken = reasons//' '
   n = int(len(reasons), c_int)
   reasons = ''
   p = c_loc(taken)
   endsubroutine remote_take_wake_reasons

   function remote_frame_pending() result(yes)
   !< A frame was skipped because the previous one was still queued.
   logical :: yes !< Pending.

   yes = pending
   endfunction remote_frame_pending

   function remote_queue_busy() result(yes)
   !< The last frame sent is still (partly) in the client's queue.
   logical :: yes !< Busy.

   yes = unsent_frame > 0_int64
   endfunction remote_queue_busy

   function remote_frames_served() result(n)
   !< send_frame calls since the program started (the tests: this server is the one serving).
   integer(int64) :: n !< Frames.

   n = frames_served
   endfunction remote_frames_served

   subroutine remote_set_compression(mode)
   !< Deflate frames and textures: 0 auto, 1 always, 2 never.
   integer(int32), intent(in) :: mode !< Mode.

   compress = mode
   endsubroutine remote_set_compression

   subroutine remote_set_lossy(on)
   !< Changing user textures as JPEG (true), or always exact.
   logical, intent(in) :: on !< On.

   lossy = on
   endsubroutine remote_set_lossy

   subroutine remote_set_token(text)
   !< The access token (empty: none).
   character(len=*), intent(in) :: text !< Token.

   token = text
   endsubroutine remote_set_token

   subroutine remote_token(p, n)
   !< The access token (valid until it changes).
   type(c_ptr),    intent(out) :: p !< Text.
   integer(c_int), intent(out) :: n !< Its length.

   if (.not. allocated(token)) token = ''
   n = int(len(token), c_int)
   p = c_null_ptr
   if (n > 0_c_int) p = c_loc(token)
   endsubroutine remote_token

   function remote_new_texture_id() result(id)
   !< A new texture id, shared by the core's and the user's textures.
   integer(int64) :: id !< Id.

   id = next_id
   next_id = next_id + 1_int64
   endfunction remote_new_texture_id

   subroutine remote_set_clipboard(text)
   !< The program copied `text`: kept, and sent to the page (message 7).
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: c    !< The client.

   clipboard = text//c_null_char
   c = client()
   if (c > 0_int32) then
      call bytes_clear(small)
      call put_u8(small, 7_int32)
      call put_text(small, text)
      call ws_append(c, 2_int32, small)
   endif
   endsubroutine remote_set_clipboard

   function remote_clipboard() result(p)
   !< The clipboard, NUL-terminated (valid until it changes).
   type(c_ptr) :: p !< Text.

   if (.not. allocated(clipboard)) clipboard = c_null_char
   p = c_loc(clipboard)
   endfunction remote_clipboard

   subroutine remote_open_url(url)
   !< Ask the page to open `url` in the browser (message 9).
   character(len=*), intent(in) :: url !< URL.
   integer(int32)               :: c   !< The client.

   c = client()
   if (c > 0_int32) then
      call bytes_clear(small)
      call put_u8(small, 9_int32)
      call put_text(small, url)
      call ws_append(c, 2_int32, small)
   endif
   endsubroutine remote_open_url

   subroutine remote_set_background(r, g, b)
   !< The colour behind the windows, sent now and to every client that connects.
   real(c_float), intent(in) :: r, g, b !< Colour.
   integer(int32)            :: c       !< The client.

   background = [r, g, b]
   c = client()
   if (c > 0_int32) then
      call background_message(small)
      call ws_append(c, 2_int32, small)
   endif
   endsubroutine remote_set_background

   subroutine remote_texture_update(id, width, height, rgba, linear)
   !< A user texture's pixels, kept to be sent with the next frame that goes out.
   integer(int64),         intent(in) :: id     !< Id.
   integer(int32),         intent(in) :: width  !< Width [pixels].
   integer(int32),         intent(in) :: height !< Height [pixels].
   type(c_ptr),            intent(in) :: rgba   !< RGBA pixels.
   logical,                intent(in) :: linear !< Linear filtering.
   integer(int8), pointer             :: px(:)  !< The pixels.

   call c_f_pointer(rgba, px, [4_int64 * int(width, int64) * int(height, int64)])
   call keep_texture(id, width, height, px, linear, .true.)
   endsubroutine remote_texture_update

   function remote_texture_pixels(id, width, height, p, linear) result(found)
   !< The pixels kept of a texture (valid until it next changes); false when none are kept.
   integer(int64), intent(in)  :: id     !< Id.
   integer(c_int), intent(out) :: width  !< Width [pixels].
   integer(c_int), intent(out) :: height !< Height [pixels].
   type(c_ptr),    intent(out) :: p      !< RGBA pixels.
   integer(c_int), intent(out) :: linear !< 1 linear filtering.
   logical                     :: found  !< Kept.
   integer(int32)              :: k      !< Its entry.

   width = 0_c_int
   height = 0_c_int
   linear = 0_c_int
   p = c_null_ptr
   k = find_texture(id)
   found = k > 0_int32
   if (found) found = allocated(textures(k)%rgba)
   if (found) found = size(textures(k)%rgba) > 0
   if (.not. found) return
   width = int(textures(k)%width, c_int)
   height = int(textures(k)%height, c_int)
   if (textures(k)%linear) linear = 1_c_int
   p = c_loc(textures(k)%rgba(1))
   endfunction remote_texture_pixels

   subroutine remote_texture_destroy(id)
   !< A texture destroyed: forgotten, and the client told (message 3).
   integer(int64), intent(in) :: id !< Id.
   integer(int32)             :: k  !< Its entry.
   integer(int32)             :: c  !< The client.

   k = find_texture(id)
   if (k <= 0_int32) return
   call erase_texture(k)
   c = client()
   if (c > 0_int32) then
      call bytes_clear(small)
      call put_u8(small, 3_int32)
      call put_u32(small, id)
      call ws_append(c, 2_int32, small)
   endif
   endsubroutine remote_texture_destroy

   subroutine remote_send_frame()
   !< Send the frame just rendered to the client, if any: the core's texture requests answered (also without a
   !< client), the textures it needs, then its draw lists.
   call send_frame_body()
   frame_no = frame_no + 1_int64 ! updates from now on belong to the next frame
   frames_served = frames_served + 1_int64
   endsubroutine remote_send_frame

   ! ---- the server's state --------------------------------------------------------------------------------------------

   subroutine reset()
   !< The state of a server never started (figure_remote.cpp's `sv = server_t{}`), the buffers' storage kept.
   listener = NO_SOCKET
   nconn = 0_int32
   if (allocated(conns)) deallocate(conns)
   ntex = 0_int32
   if (allocated(textures)) deallocate(textures)
   next_id = 1_int64
   resend = .false.
   token = ''
   call bytes_clear(last_frame)
   unsent_frame = 0_int64
   pending = .false.
   compress = 0_int32
   lossy = .true.
   frame_no = 1_int64
   ndrawn = 0_int32
   skipped = .false.
   last_skip = 0_int64
   sent = .false.
   last_sent = 0_int64
   background = [0.10_c_float, 0.10_c_float, 0.11_c_float]
   clipboard = c_null_char
   endsubroutine reset

   function random_token() result(t)
   !< 128 random bits as 32 hex digits, from the system's cryptographic generator; empty if it is unavailable.
   character(len=:), allocatable :: t      !< Token.
   character(len=*), parameter   :: HEX = '0123456789abcdef' !< Digits.
   integer(int8)                 :: b(16)  !< Random bytes.
   integer(int32)                :: k, v   !< Counter, a byte.

   t = ''
   if (.not. net_random(b)) return
   deallocate(t)
   allocate(character(len=32) :: t)
   do k = 1_int32, 16_int32
      v = iand(int(b(k), int32), 255_int32)
      t(2 * k - 1:2 * k - 1) = HEX(ishft(v, -4) + 1:ishft(v, -4) + 1)
      t(2 * k:2 * k) = HEX(iand(v, 15_int32) + 1:iand(v, 15_int32) + 1)
   enddo
   endfunction random_token

   function open_wake(err) result(ok)
   !< The wake socket opened (under the mutex: a wake from another thread sees it whole).
   character(len=:), allocatable, intent(inout) :: err !< Why not.
   logical                                      :: ok  !< Open.
   integer(SOCK)                                :: s   !< Socket.

   ok = net_open_wake(s, err)
   if (.not. ok) return
   call net_mutex_lock(wake_mutex)
   wake_socket = s
   call net_mutex_unlock(wake_mutex)
   endfunction open_wake

   subroutine close_wake()
   !< The wake socket closed (under the mutex: a wake from another thread never sends to a closed socket).
   call net_mutex_lock(wake_mutex)
   if (wake_socket /= NO_SOCKET) call net_close(wake_socket)
   wake_socket = NO_SOCKET
   call net_mutex_unlock(wake_mutex)
   endsubroutine close_wake

   function client() result(c)
   !< The WebSocket client's connection, 0 if none.
   integer(int32) :: c !< Connection.

   do c = 1_int32, nconn
      if (conns(c)%websocket .and. conns(c)%s /= NO_SOCKET) return
   enddo
   c = 0_int32
   endfunction client

   subroutine add_connection(s)
   !< A new connection, at the end.
   integer(SOCK), intent(in)       :: s     !< Its socket.
   type(connection_t), allocatable :: grown(:) !< Larger table.
   integer(int32)                  :: k     !< Counter.

   if (.not. allocated(conns)) allocate(conns(8))
   if (nconn == size(conns, kind=int32)) then
      allocate(grown(2_int32 * nconn))
      do k = 1_int32, nconn
         call move_connection(conns(k), grown(k))
      enddo
      call move_alloc(grown, conns)
   endif
   nconn = nconn + 1_int32
   conns(nconn)%s = s
   conns(nconn)%websocket = .false.
   conns(nconn)%close_after = .false.
   call bytes_clear(conns(nconn)%in)
   call bytes_clear(conns(nconn)%out)
   endsubroutine add_connection

   subroutine move_connection(from, to)
   !< A connection moved, its buffers' storage with it.
   type(connection_t), intent(inout) :: from !< Source.
   type(connection_t), intent(inout) :: to   !< Destination.

   to%s = from%s
   to%websocket = from%websocket
   to%close_after = from%close_after
   call move_bytes(from%in, to%in)
   call move_bytes(from%out, to%out)
   endsubroutine move_connection

   subroutine move_bytes(from, to)
   !< A byte queue moved.
   type(bytes_t), intent(inout) :: from !< Source.
   type(bytes_t), intent(inout) :: to   !< Destination.

   if (allocated(to%b)) deallocate(to%b)
   if (allocated(from%b)) call move_alloc(from%b, to%b)
   to%head = from%head
   to%n = from%n
   call bytes_clear(from)
   endsubroutine move_bytes

   subroutine compact_connections()
   !< The closed connections removed (the others in order).
   integer(int32) :: k, m !< Counters.

   m = 0_int32
   do k = 1_int32, nconn
      if (conns(k)%s == NO_SOCKET) cycle
      m = m + 1_int32
      if (m /= k) call move_connection(conns(k), conns(m)) ! alias-ok: m /= k
   enddo
   nconn = m
   endsubroutine compact_connections

   ! ---- textures --------------------------------------------------------------------------------------------------

   function find_texture(id) result(k)
   !< A texture's entry (binary search), 0 if none.
   integer(int64), intent(in) :: id     !< Id.
   integer(int32)             :: k      !< Entry.
   integer(int32)             :: lo, hi !< Range.

   lo = 1_int32
   hi = ntex
   do while (lo <= hi)
      k = (lo + hi) / 2_int32
      if (textures(k)%id == id) return
      if (textures(k)%id < id) then
         lo = k + 1_int32
      else
         hi = k - 1_int32
      endif
   enddo
   k = 0_int32
   endfunction find_texture

   function add_texture(id) result(k)
   !< A texture's entry, made (empty, in id order) if it has none.
   integer(int64), intent(in)   :: id       !< Id.
   integer(int32)               :: k        !< Entry.
   type(texture_t), allocatable :: grown(:) !< Larger table.
   integer(int32)               :: j        !< Counter.
   type(texture_t), save :: fresh_texture !< A texture as its defaults make it (never written).

   k = find_texture(id)
   if (k > 0_int32) return
   if (.not. allocated(textures)) allocate(textures(8))
   if (ntex == size(textures, kind=int32)) then
      allocate(grown(2_int32 * ntex))
      do j = 1_int32, ntex
         call move_texture(textures(j), grown(j))
      enddo
      call move_alloc(grown, textures)
   endif
   k = ntex + 1_int32
   do while (k > 1_int32)
      if (textures(k - 1_int32)%id < id) exit
      k = k - 1_int32
   enddo
   do j = ntex, k, -1_int32
      call move_texture(textures(j), textures(j + 1_int32))
   enddo
   ntex = ntex + 1_int32
   textures(k) = fresh_texture ! not the constructor: nvfortran leaks the target's allocated parts (#19 N28)
   textures(k)%id = id
   endfunction add_texture

   subroutine erase_texture(k)
   !< A texture's entry removed (the others in order).
   integer(int32), intent(in) :: k !< Entry.
   integer(int32)             :: j !< Counter.

   do j = k, ntex - 1_int32
      call move_texture(textures(j + 1_int32), textures(j))
   enddo
   if (allocated(textures(ntex)%rgba)) deallocate(textures(ntex)%rgba)
   ntex = ntex - 1_int32
   endsubroutine erase_texture

   subroutine move_texture(from, to)
   !< A texture moved, its pixels with it (their address kept).
   type(texture_t), intent(inout) :: from !< Source.
   type(texture_t), intent(inout) :: to   !< Destination.

   to%id = from%id
   to%width = from%width
   to%height = from%height
   to%linear = from%linear
   to%user = from%user
   to%dirty = from%dirty
   to%moving = from%moving
   to%lossy = from%lossy
   to%updated = from%updated
   to%changed = from%changed
   if (allocated(to%rgba)) deallocate(to%rgba)
   if (allocated(from%rgba)) call move_alloc(from%rgba, to%rgba)
   endsubroutine move_texture

   subroutine keep_texture(id, width, height, rgba, linear, user)
   !< Keep a texture's pixels, to be sent with the next frame that goes out.
   integer(int64), intent(in) :: id      !< Id.
   integer(int32), intent(in) :: width   !< Width [pixels].
   integer(int32), intent(in) :: height  !< Height [pixels].
   integer(int8),  intent(in) :: rgba(:) !< RGBA pixels.
   logical,        intent(in) :: linear  !< Linear filtering.
   logical,        intent(in) :: user    !< A program's texture.
   integer(int32)             :: k       !< Its entry.
   integer(int64)             :: n       !< Bytes.

   k = add_texture(id)
   associate(t => textures(k))
      t%moving = .false.
      if (allocated(t%rgba)) then ! updated in this frame or the previous one too
         if (size(t%rgba) > 0) t%moving = t%updated + 1_int64 >= frame_no
      endif
      t%width = width
      t%height = height
      t%linear = linear
      t%user = user
      t%dirty = .true.
      t%updated = frame_no
      t%changed = net_ticks_ns()
      n = 4_int64 * int(width, int64) * int(height, int64)
      if (allocated(t%rgba)) then
         if (size(t%rgba, kind=int64) /= n) deallocate(t%rgba)
      endif
      if (.not. allocated(t%rgba)) allocate(t%rgba(n))
      t%rgba(1:n) = rgba(1:n)
   endassociate
   endsubroutine keep_texture

   ! ---- WebSocket framing and the messages ---------------------------------------------------------------------------

   subroutine ws_append(c, opcode, payload)
   !< A WebSocket frame (FIN, unmasked) of `payload` queued on connection c.
   integer(int32), intent(in) :: c       !< Connection.
   integer(int32), intent(in) :: opcode  !< Opcode.
   type(bytes_t),  intent(in) :: payload !< Payload.
   integer(int64)             :: n       !< Its length.
   integer(int32)             :: i       !< Counter.

   n = bytes_len(payload)
   associate(o => conns(c)%out)
      call bytes_reserve(o, n + 10_int64)
      call put_u8(o, 128_int32 + opcode)
      if (n < 126_int64) then
         call put_u8(o, int(n, int32))
      elseif (n < 65536_int64) then
         call put_u8(o, 126_int32)
         call put_u8(o, int(ishft(n, -8), int32))
         call put_u8(o, int(iand(n, 255_int64), int32))
      else
         call put_u8(o, 127_int32)
         do i = 7_int32, 0_int32, -1_int32
            call put_u8(o, int(iand(ishft(n, -8 * i), 255_int64), int32))
         enddo
      endif
      call put_queue(o, payload)
   endassociate
   endsubroutine ws_append

   subroutine background_message(m)
   !< The background message (kind 4).
   type(bytes_t), intent(inout) :: m !< Message.

   call bytes_clear(m)
   call put_u8(m, 4_int32)
   call put_f32(m, background(1))
   call put_f32(m, background(2))
   call put_f32(m, background(3))
   endsubroutine background_message

   subroutine texture_message(m, k)
   !< A texture's exact pixels (kind 2).
   type(bytes_t),  intent(inout) :: m !< Message.
   integer(int32), intent(in)    :: k !< Its entry.

   associate(t => textures(k))
      call bytes_clear(m)
      call bytes_reserve(m, 17_int64 + size(t%rgba, kind=int64))
      call put_u8(m, 2_int32)
      call put_u32(m, t%id)
      call put_u32(m, int(t%width, int64))
      call put_u32(m, int(t%height, int64))
      call put_u32(m, merge(1_int64, 0_int64, t%linear))
      call put_bytes(m, t%rgba)
   endassociate
   endsubroutine texture_message

   function compressing() result(yes)
   !< Compression on now: always, never, or (auto) while the client has been the bottleneck in the last 5 s.
   logical :: yes !< On.

   if (compress /= 0_int32) then
      yes = compress == 1_int32
   else
      yes = skipped
      if (yes) yes = net_ticks_ns() - last_skip < 5_int64 * SECOND_NS
   endif
   endfunction compressing

   subroutine send_wire(c, m)
   !< A message sent on connection c as it goes on the wire: deflated (kind 6) when compression is on and it pays.
   integer(int32), intent(in)    :: c !< Connection.
   type(bytes_t),  intent(inout), target :: m !< Message.
   integer(c_long)               :: n !< The deflated length.
   integer(int64)                :: mlen !< The message's.

   mlen = bytes_len(m)
   if (mlen >= 1024_int64) then
      if (compressing()) then
         n = mz_compressBound(int(mlen, c_long))
         call bytes_clear(zmsg)
         call bytes_reserve(zmsg, 1_int64 + int(n, int64))
         zmsg%b(1) = 6_int8
         if (mz_compress2(c_loc(zmsg%b(2)), n, c_loc(m%b(m%head + 1_int64)), int(mlen, c_long), 1_c_int) == 0_c_int) then
            if (1_int64 + int(n, int64) < mlen) then
               zmsg%n = 1_int64 + int(n, int64)
               call ws_append(c, 2_int32, zmsg)
               return
            endif
         endif
      endif
   endif
   call ws_append(c, 2_int32, m)
   endsubroutine send_wire

   subroutine jpeg_write(context, data, size) bind(C)
   !< stb_image_write's writer: the JPEG's bytes appended to the JPEG message.
   type(c_ptr),    value :: context !< Not used.
   type(c_ptr),    value :: data    !< Bytes.
   integer(c_int), value :: size    !< Their count.

   if (c_associated(context)) return
   call put_memory(jmsg, data, int(size, int64))
   endsubroutine jpeg_write

   function jpeg_message(k) result(ok)
   !< A texture as a JPEG message (kind 8) at quality 75 in jmsg; false if it has transparent pixels, if the encoder
   !< fails, or if the JPEG is not smaller than the raw pixels.
   integer(int32), intent(in) :: k  !< Its entry.
   logical                    :: ok !< Made.
   integer(int64)             :: n  !< Pixels.
   integer(int64)             :: i  !< Counter.

   associate(t => textures(k))
      n = int(t%width, int64) * int(t%height, int64)
      ok = .false.
      do i = 1_int64, n
         if (t%rgba(4_int64 * i) /= -1_int8) return
      enddo
      call bytes_clear(jmsg)
      call bytes_reserve(jmsg, 17_int64 + n / 8_int64)
      call put_u8(jmsg, 8_int32)
      call put_u32(jmsg, t%id)
      call put_u32(jmsg, int(t%width, int64))
      call put_u32(jmsg, int(t%height, int64))
      call put_u32(jmsg, merge(1_int64, 0_int64, t%linear))
      ok = fig_stbiw_jpg(c_funloc(jpeg_write), c_null_ptr, int(t%width, c_int), int(t%height, c_int), 4_c_int, &
                         c_loc(t%rgba(1)), 75_c_int) /= 0_c_int
      if (ok) ok = bytes_len(jmsg) < 17_int64 + 4_int64 * n
   endassociate
   endfunction jpeg_message

   subroutine send_texture(c, k)
   !< A texture sent: as JPEG while it changes (a user texture updated in this frame and in the previous one, or one the
   !< client holds as JPEG already), else its exact pixels (kind 2, deflated when compression is on).
   integer(int32), intent(in) :: c !< Connection.
   integer(int32), intent(in) :: k !< Its entry.
   logical                    :: changing !< Sent as JPEG.

   changing = lossy .and. textures(k)%user .and. textures(k)%updated == frame_no
   if (changing) changing = textures(k)%moving .or. textures(k)%lossy
   if (changing) then
      if (jpeg_message(k)) then
         call ws_append(c, 2_int32, jmsg)
         textures(k)%lossy = .true.
         textures(k)%dirty = .false.
         return
      endif
   endif
   call texture_message(msg, k)
   call send_wire(c, msg)
   textures(k)%lossy = .false.
   textures(k)%dirty = .false.
   endsubroutine send_texture

   function send_still(c) result(next)
   !< The exact pixels of every texture the client holds as JPEG, that the last frame sent draws and that is still; the
   !< time left until the next such texture is still [ms] (-1: none).
   integer(int32), intent(in) :: c    !< Connection.
   integer(int64)             :: next !< Time [ms].
   integer(int64)             :: now  !< Now [ns].
   integer(int64)             :: left !< A texture's time left [ms].
   integer(int32)             :: k    !< Counter.

   now = net_ticks_ns()
   next = -1_int64
   do k = 1_int32, ntex
      if (.not. textures(k)%lossy .or. textures(k)%updated == frame_no) cycle
      if (.not. is_drawn(textures(k)%id)) cycle
      left = (textures(k)%changed + STILL_NS - now) / NS_PER_MS
      if (left <= 0_int64) then
         call send_texture(c, k)
      elseif (next < 0_int64 .or. left < next) then
         next = left
      endif
   enddo
   endfunction send_still

   function is_drawn(id) result(yes)
   !< The last frame sent draws the texture.
   integer(int64), intent(in) :: id  !< Id.
   logical                    :: yes !< Drawn.
   integer(int32)             :: k   !< Counter.

   yes = .false.
   do k = 1_int32, ndrawn
      if (drawn(k) == id) then
         yes = .true.
         return
      endif
   enddo
   endfunction is_drawn

   subroutine flush(c)
   !< Send what connection c has queued, as far as the socket takes it; closed on an error.
   integer(int32), intent(in) :: c !< Connection.
   integer(int64)             :: n !< Bytes sent.

   do while (bytes_len(conns(c)%out) > 0_int64)
      associate(o => conns(c)%out)
         n = net_send(conns(c)%s, c_loc(o%b(o%head + 1_int64)), min(bytes_len(o), CHUNK))
      endassociate
      if (n > 0_int64) then
         call bytes_drop(conns(c)%out, n)
         if (conns(c)%websocket) then
            if (n >= unsent_frame) then
               unsent_frame = 0_int64
            else
               unsent_frame = unsent_frame - n
            endif
         endif
      else
         if (n < 0_int64) then
            if (net_would_block()) return ! the rest at the next serve or send
         endif
         call net_close(conns(c)%s)
         conns(c)%s = NO_SOCKET
         return
      endif
   enddo
   endsubroutine flush

   ! ---- input from the client -----------------------------------------------------------------------------------------

   function key_of(code) result(key)
   !< Dear ImGui's key of a KeyboardEvent.code, ImGuiKey_None for the others.
   character(len=*), intent(in) :: code !< Code.
   integer(c_int)               :: key  !< Key.

   key = ImGuiKey_None
   if (len_trim(code) /= len(code)) return ! Fortran's comparisons pad with blanks: C++'s map does not
   select case (code)
   case ('Tab')
      key = ImGuiKey_Tab
   case ('ArrowLeft')
      key = ImGuiKey_LeftArrow
   case ('ArrowRight')
      key = ImGuiKey_RightArrow
   case ('ArrowUp')
      key = ImGuiKey_UpArrow
   case ('ArrowDown')
      key = ImGuiKey_DownArrow
   case ('PageUp')
      key = ImGuiKey_PageUp
   case ('PageDown')
      key = ImGuiKey_PageDown
   case ('Home')
      key = ImGuiKey_Home
   case ('End')
      key = ImGuiKey_End
   case ('Insert')
      key = ImGuiKey_Insert
   case ('Delete')
      key = ImGuiKey_Delete
   case ('Backspace')
      key = ImGuiKey_Backspace
   case ('Space')
      key = ImGuiKey_Space
   case ('Enter')
      key = ImGuiKey_Enter
   case ('NumpadEnter')
      key = ImGuiKey_KeypadEnter
   case ('Escape')
      key = ImGuiKey_Escape
   case ('ControlLeft')
      key = ImGuiKey_LeftCtrl
   case ('ControlRight')
      key = ImGuiKey_RightCtrl
   case ('ShiftLeft')
      key = ImGuiKey_LeftShift
   case ('ShiftRight')
      key = ImGuiKey_RightShift
   case ('AltLeft')
      key = ImGuiKey_LeftAlt
   case ('AltRight')
      key = ImGuiKey_RightAlt
   case ('MetaLeft')
      key = ImGuiKey_LeftSuper
   case ('MetaRight')
      key = ImGuiKey_RightSuper
   case ('KeyA')
      key = ImGuiKey_A
   case ('KeyC')
      key = ImGuiKey_C
   case ('KeyV')
      key = ImGuiKey_V
   case ('KeyX')
      key = ImGuiKey_X
   case ('KeyY')
      key = ImGuiKey_Y
   case ('KeyZ')
      key = ImGuiKey_Z
   case default
      key = ImGuiKey_None
   endselect
   endfunction key_of

   function c_text(text) result(z)
   !< Text as C reads it: up to its first NUL, NUL-terminated.
   character(len=*), intent(in)               :: text !< Text.
   character(kind=c_char, len=:), allocatable :: z    !< C string.
   integer(int32)                             :: k    !< The first NUL.

   k = index(text, c_null_char)
   if (k > 0) then
      z = text(1:k)
   else
      z = text//c_null_char
   endif
   endfunction c_text

   function scan_floats(text, a, b) result(ok)
   !< sscanf(text, "%f,%f", &a, &b) == 2, with C's strtof.
   character(len=*), intent(in)                      :: text !< Text.
   real(c_float),    intent(out)                     :: a, b !< Numbers.
   logical                                           :: ok   !< Both read.
   character(kind=c_char, len=:), allocatable, target :: z   !< The text, NUL-terminated.
   character(kind=c_char, len=:), allocatable, target :: z2  !< Its rest after the comma.
   type(c_ptr)                                       :: e    !< Where a number ends.
   integer(int64)                                    :: at   !< Its offset.

   z = c_text(text)
   a = strtof(c_loc(z), e)
   at = offset(c_loc(z), e)
   ok = at > 0_int64
   if (.not. ok) return
   ok = z(at + 1:at + 1) == ','
   if (.not. ok) return
   z2 = z(at + 2:)
   b = strtof(c_loc(z2), e)
   ok = offset(c_loc(z2), e) > 0_int64
   endfunction scan_floats

   function scan_ints(text, a, b) result(ok)
   !< sscanf(text, "%d,%d", &a, &b) == 2, with C's strtol.
   character(len=*), intent(in)                      :: text !< Text.
   integer(c_int),   intent(out)                     :: a, b !< Numbers.
   logical                                           :: ok   !< Both read.
   character(kind=c_char, len=:), allocatable, target :: z   !< The text, NUL-terminated.
   character(kind=c_char, len=:), allocatable, target :: z2  !< Its rest after the comma.
   type(c_ptr)                                       :: e    !< Where a number ends.
   integer(int64)                                    :: at   !< Its offset.

   z = c_text(text)
   a = int(strtol(c_loc(z), e, 10_c_int), c_int)
   at = offset(c_loc(z), e)
   ok = at > 0_int64
   if (.not. ok) return
   ok = z(at + 1:at + 1) == ','
   if (.not. ok) return
   z2 = z(at + 2:)
   b = int(strtol(c_loc(z2), e, 10_c_int), c_int)
   ok = offset(c_loc(z2), e) > 0_int64
   endfunction scan_ints

   function offset(from, to) result(n)
   !< The bytes from one address to another.
   use, intrinsic :: iso_c_binding, only : c_intptr_t
   type(c_ptr), intent(in) :: from, to !< Addresses.
   integer(int64)          :: n        !< Bytes.

   n = int(transfer(to, 0_c_intptr_t) - transfer(from, 0_c_intptr_t), int64)
   endfunction offset

   subroutine handle_event(ev)
   !< One event from the page, into the core's io ("m:x,y", "b:button,down", "w:dx,dy", "k:down,code", "c:text",
   !< "p:text", "s:width,height").
   character(len=*), intent(in) :: ev   !< Event.
   real(c_float)                :: a, b !< Numbers.
   integer(c_int)               :: button, down !< A button's.
   integer(int32)               :: comma !< The comma of a key event.
   integer(c_int)               :: key  !< A key.
   logical                      :: is_down !< A key's state.
   character(len=:), allocatable :: code !< A key's code.

   if (len(ev) < 2) return
   if (ev(2:2) /= ':') return
   select case (ev(1:1))
   case ('m')
      if (scan_floats(ev(3:), a, b)) call core_io_add_mouse_pos(a, b)
   case ('b')
      if (scan_ints(ev(3:), button, down)) then
         if (button >= 0_c_int .and. button < ImGuiMouseButton_COUNT) &
            call core_io_add_mouse_button(button, down /= 0_c_int)
      endif
   case ('w')
      if (scan_floats(ev(3:), a, b)) call core_io_add_wheel(a, b)
   case ('k')
      comma = index(c_text(ev(3:)), ',') ! strchr on the C string
      if (comma > 0_int32) then
         is_down = ev(3:3) == '1'
         code = c_text(ev(3 + comma:))
         code = code(1:len(code) - 1)
         key = key_of(code)
         if (key /= ImGuiKey_None) call core_io_add_key(key, is_down)
         if (key == ImGuiKey_LeftCtrl .or. key == ImGuiKey_RightCtrl) call core_io_add_key(ImGuiMod_Ctrl, is_down)
         if (key == ImGuiKey_LeftShift .or. key == ImGuiKey_RightShift) &
            call core_io_add_key(ImGuiMod_Shift, is_down)
         if (key == ImGuiKey_LeftAlt .or. key == ImGuiKey_RightAlt) call core_io_add_key(ImGuiMod_Alt, is_down)
         if (key == ImGuiKey_LeftSuper .or. key == ImGuiKey_RightSuper) &
            call core_io_add_key(ImGuiMod_Super, is_down)
      endif
   case ('c')
      call core_io_add_chars(ev(3:)) ! up to its first NUL, as C reads it
   case ('p') ! the browser's clipboard, sent by the page on a paste (ctrl+v), before the key that pastes
      clipboard = ev(3:)//c_null_char
   case ('s')
      if (scan_floats(ev(3:), a, b)) then
         if (a > 0.0_c_float .and. b > 0.0_c_float) then
            call core_io_display_size(a, b)
         endif
      endif
   endselect
   endsubroutine handle_event

   function ws_read(c) result(got)
   !< Parse the complete WebSocket frames connection c received; true if an event arrived.
   integer(int32), intent(in) :: c       !< Connection.
   logical                    :: got     !< An event arrived.
   integer(int32)             :: b0, b1  !< The first two bytes.
   integer(int32)             :: opcode  !< Opcode.
   logical                    :: masked  !< Masked.
   integer(int64)             :: n       !< Payload length.
   integer(int64)             :: pos     !< Its header's length.
   integer(int64)             :: need    !< The frame's length.
   integer(int64)             :: i       !< Counter.
   integer(int32)             :: m       !< A mask byte.
   character(len=:), allocatable :: text !< A text payload.

   got = .false.
   do
      associate(q => conns(c)%in)
         if (bytes_len(q) < 2_int64) return
         b0 = u8(q, 1_int64)
         b1 = u8(q, 2_int64)
         opcode = iand(b0, 15_int32)
         masked = iand(b1, 128_int32) /= 0_int32
         n = int(iand(b1, 127_int32), int64)
         pos = 2_int64
         if (n == 126_int64) then
            if (bytes_len(q) < 4_int64) return
            n = ior(ishft(int(u8(q, 3_int64), int64), 8), int(u8(q, 4_int64), int64))
            pos = 4_int64
         elseif (n == 127_int64) then
            if (bytes_len(q) < 10_int64) return
            n = 0_int64
            do i = 1_int64, 8_int64
               n = ior(ishft(n, 8), int(u8(q, 2_int64 + i), int64))
            enddo
            pos = 10_int64
         endif
      endassociate
      if (n > 1048576_int64 .or. n < 0_int64) then ! client messages are short events: anything else is not ours
         call net_close(conns(c)%s)
         conns(c)%s = NO_SOCKET
         return
      endif
      need = pos + merge(4_int64, 0_int64, masked) + n
      if (bytes_len(conns(c)%in) < need) return
      call bytes_clear(small)
      call bytes_reserve(small, n)
      associate(q => conns(c)%in)
         do i = 1_int64, n
            if (masked) then
               m = u8(q, pos + 1_int64 + mod(i - 1_int64, 4_int64))
               small%b(i) = to_byte(int(ieor(u8(q, pos + 4_int64 + i), m), int64))
            else
               small%b(i) = q%b(q%head + pos + i)
            endif
         enddo
         small%n = n
         call bytes_drop(q, need)
      endassociate
      if (opcode == 8_int32) then ! close
         call bytes_clear(small)
         call ws_append(c, 8_int32, small)
         call flush(c)
         if (conns(c)%s /= NO_SOCKET) call net_close(conns(c)%s)
         conns(c)%s = NO_SOCKET
         got = .true.
         return
      endif
      if (opcode == 9_int32) then ! ping
         call ws_append(c, 10_int32, small)
      elseif (opcode == 1_int32) then ! text: one event
         text = bytes_text(small, 1_int64, n)
         call handle_event(text)
         got = .true.
      endif
   enddo
   endfunction ws_read

   function u8(q, k) result(v)
   !< Held byte k (1-based) of a queue, 0 to 255.
   type(bytes_t),  intent(in) :: q !< Queue.
   integer(int64), intent(in) :: k !< Byte.
   integer(int32)             :: v !< Value.

   v = iand(int(q%b(q%head + k), int32), 255_int32)
   endfunction u8

   function query_value(query, name) result(v)
   !< The value of `name` in a query string ("a=1&token=x"), or empty.
   character(len=*), intent(in)  :: query !< Query.
   character(len=*), intent(in)  :: name  !< Name.
   character(len=:), allocatable :: v     !< Value.
   integer(int32)                :: at, e !< A pair's first and last characters.

   v = ''
   at = 1_int32
   do while (at <= len(query) + 1)
      e = index(query(at:), '&')
      if (e == 0) then
         e = len(query)
      else
         e = at + e - 2
      endif
      if (e - at + 1 >= len(name) + 1) then
         if (query(at:at + len(name)) == name//'=') then
            v = query(at + len(name) + 1:e)
            return
         endif
      endif
      at = e + 2
   enddo
   endfunction query_value

   function token_ok(given) result(ok)
   !< `given` is the token, compared in a time that does not depend on where they differ.
   character(len=*), intent(in) :: given !< Token given.
   logical                      :: ok    !< Equal.
   integer(int32)               :: diff  !< The bits that differ.
   integer(int32)               :: k     !< Counter.

   ok = len(token) == 0
   if (ok) return ! disabled by the program
   if (len(given) /= len(token)) return
   diff = 0_int32
   do k = 1_int32, len(given)
      diff = ior(diff, ieor(ichar(given(k:k)), ichar(token(k:k))))
   enddo
   ok = diff == 0_int32
   endfunction token_ok

   function header(req, lower, name) result(v)
   !< An HTTP header's value (after the colon and its spaces, up to the line's end), empty if absent: its name
   !< searched case-insensitively at a line's start (StringiFor's lower case of the request).
   type(string),     intent(in)  :: req   !< Request.
   type(string),     intent(in)  :: lower !< Request, lower case.
   character(len=*), intent(in)  :: name  !< Header name, lower case.
   character(len=:), allocatable :: v     !< Value.
   character(len=:), allocatable :: r     !< The request's text.
   integer(int32)                :: at, from, to !< Positions.

   v = ''
   at = index(lower%chars(), CRLF//name//':')
   if (at == 0) return
   r = req%chars()
   from = at + len(name) + 3
   to = index(r(from:), CRLF)
   if (to > 0) to = from + to - 1
   do while (from <= len(r))
      if (r(from:from) /= ' ') exit
      from = from + 1
   enddo
   if (to > 0) then
      v = r(from:to - 1)
   else
      v = r(from:)
   endif
   endfunction header

   function http_read(c) result(ws)
   !< Answer an HTTP request connection c received, if complete; true when it turned into the WebSocket client.
   integer(int32), intent(in)    :: c        !< Connection.
   logical                       :: ws       !< Upgraded.
   type(string)                  :: req      !< The request (without its empty line).
   type(string)                  :: lower    !< ... lower case.
   character(len=:), allocatable :: r        !< Its text.
   character(len=:), allocatable :: method, target, path, query, key, body, accept_key !< Its parts.
   character(len=:), allocatable :: code64   !< base64.
   character(len=16)             :: num      !< A length, as text.
   integer(int64)                :: e, k     !< The end of the head; counter.
   integer(int32)                :: sp1, sp2, qm !< Positions.
   logical                       :: allowed, page !< The token is right; the page is asked for.
   integer(int32)                :: o        !< Another connection.

   ws = .false.
   e = 0_int64
   associate(q => conns(c)%in)
      do k = 1_int64, bytes_len(q) - 3_int64
         if (u8(q, k) == 13 .and. u8(q, k + 1_int64) == 10 .and. u8(q, k + 2_int64) == 13 .and. &
             u8(q, k + 3_int64) == 10) then
            e = k
            exit
         endif
      enddo
      if (e == 0_int64) return
      r = bytes_text(q, 1_int64, e - 1_int64)
      call bytes_drop(q, e + 3_int64)
   endassociate
   req = r
   lower = req%lower()
   ! the request line: method, target (path and query)
   sp1 = index(r, ' ')
   sp2 = 0
   if (sp1 > 0) sp2 = index(r(sp1 + 1:), ' ')
   if (sp2 > 0) sp2 = sp1 + sp2
   if (sp1 > 0) then
      method = r(1:sp1 - 1)
   else
      method = r
   endif
   target = ''
   if (sp2 > 0) target = r(sp1 + 1:sp2 - 1)
   qm = index(target, '?')
   if (qm > 0) then
      path = target(1:qm - 1)
      query = target(qm + 1:)
   else
      path = target
      query = ''
   endif
   allowed = token_ok(query_value(query, 'token'))
   key = header(req, lower, 'sec-websocket-key')
   ws = method == 'GET' .and. path == '/ws' .and. len(key) > 0
   page = method == 'GET' .and. (path == '/' .or. path == '/index.html')
   if ((ws .or. page) .and. .not. allowed) then
      body = "FIGURE: this address needs the program's access token: open the address the program printed, with its "// &
             "?token=..."//achar(10)
      write(num, '(I0)') len(body)
      call put_text(conns(c)%out, 'HTTP/1.1 403 Forbidden'//CRLF//'Content-Type: text/plain; charset=utf-8'//CRLF// &
                    'Cache-Control: no-store'//CRLF//'Connection: close'//CRLF//'Content-Length: '//trim(num)//CRLF// &
                    CRLF//body)
      conns(c)%close_after = .true.
      call flush(c)
      ws = .false.
      return
   endif
   if (ws) then
      do o = 1_int32, nconn ! one client: the newest replaces the previous one
         if (o == c) cycle
         if (conns(o)%websocket .and. conns(o)%s /= NO_SOCKET) then
            call net_close(conns(o)%s)
            conns(o)%s = NO_SOCKET
         endif
      enddo
      call b64_init()
      call b64_encode(n=sha1(key//GUID), code=code64)
      accept_key = code64
      call put_text(conns(c)%out, 'HTTP/1.1 101 Switching Protocols'//CRLF//'Upgrade: websocket'//CRLF// &
                    'Connection: Upgrade'//CRLF//'Sec-WebSocket-Accept: '//accept_key//CRLF//CRLF)
      conns(c)%websocket = .true.
      resend = .true.
      return
   endif
   if (page) then
      write(num, '(I0)') REMOTE_PAGE_LEN
      call put_text(conns(c)%out, 'HTTP/1.1 200 OK'//CRLF//'Content-Type: text/html; charset=utf-8'//CRLF// &
                    'Cache-Control: no-store'//CRLF//'Connection: close'//CRLF//'Content-Length: '//trim(num)//CRLF//CRLF)
      call put_text(conns(c)%out, remote_page())
   else
      body = 'not found'//achar(10)
      write(num, '(I0)') len(body)
      call put_text(conns(c)%out, 'HTTP/1.1 404 Not Found'//CRLF//'Content-Type: text/plain'//CRLF// &
                    'Cache-Control: no-store'//CRLF//'Connection: close'//CRLF//'Content-Length: '//trim(num)//CRLF// &
                    CRLF//body)
   endif
   conns(c)%close_after = .true. ! one request per connection, closed once the answer is out
   call flush(c)
   endfunction http_read

   ! ---- serving -----------------------------------------------------------------------------------------------------

   function serve_once(timeout_ms) result(got)
   !< One wait on every socket, at most timeout_ms; then accept, read, answer, send. True if input arrived, a client
   !< connected or one closed.
   integer(int32), intent(in) :: timeout_ms !< Time-out [ms].
   logical                    :: got        !< Redraw.
   integer(int32)             :: nfd        !< Sockets waited on.
   integer(int32)             :: wk         !< The wake socket's entry (0: none).
   integer(int32)             :: k          !< Counter.
   integer(int32)             :: polled     !< The connections waited on (those accepted after are not read).
   integer(int64)             :: n, bytes   !< Bytes received; the wake datagrams' bytes.
   integer(SOCK)              :: s          !< A new connection.
   character(len=24)          :: text       !< A count, as text.
   logical                    :: readable   !< A connection has input (or was closed).

   got = .false.
   if (listener == NO_SOCKET) return
   if (.not. allocated(fds)) allocate(fds(16))
   if (size(fds, kind=int32) < nconn + 2_int32) then
      deallocate(fds)
      allocate(fds(2_int32 * (nconn + 2_int32)))
   endif
   if (.not. allocated(fd_of)) allocate(fd_of(16))
   if (size(fd_of, kind=int32) < nconn) then
      deallocate(fd_of)
      allocate(fd_of(2_int32 * nconn))
   endif
   nfd = 1_int32
   fds(1) = pollfd_t(fd=listener, events=POLL_IN, revents=0_c_short)
   wk = 0_int32
   if (wake_socket /= NO_SOCKET) then ! set and closed by start and stop, on this thread
      nfd = nfd + 1_int32
      wk = nfd
      fds(nfd) = pollfd_t(fd=wake_socket, events=POLL_IN, revents=0_c_short)
   endif
   do k = 1_int32, nconn
      fd_of(k) = 0_int32
      if (conns(k)%s == NO_SOCKET) cycle
      nfd = nfd + 1_int32
      fd_of(k) = nfd
      fds(nfd) = pollfd_t(fd=conns(k)%s, events=POLL_IN, revents=0_c_short)
      if (bytes_len(conns(k)%out) > 0_int64) fds(nfd)%events = ior(POLL_IN, POLL_OUT)
   enddo
   polled = nconn
   if (net_poll(fds, nfd, timeout_ms) <= 0_int32) return
   if (wk > 0_int32) then
      if (iand(fds(wk)%revents, ior(POLL_IN, POLL_DONE)) /= 0_c_short) then ! woken: drain the datagrams, draw a frame
         bytes = 0_int64
         do
            n = net_recv(wake_socket, rbuf, 64_int64)
            if (n <= 0_int64) exit
            bytes = bytes + n
         enddo
         write(text, '(I0)') bytes
         reasons = reasons//'datagrams('//trim(text)//') '
         got = .true.
      endif
   endif
   if (iand(fds(1)%revents, ior(POLL_IN, POLL_DONE)) /= 0_c_short) then
      do
         s = net_accept(listener)
         if (s == NO_SOCKET) exit
         call add_connection(s)
         reasons = reasons//'accept '
      enddo
   endif
   do k = 1_int32, nconn
      if (conns(k)%s == NO_SOCKET) cycle
      readable = .false.
      if (k <= polled) then
         if (fd_of(k) > 0_int32) readable = iand(fds(fd_of(k))%revents, ior(POLL_IN, POLL_DONE)) /= 0_c_short
      endif
      if (readable) then
         do
            n = net_recv(conns(k)%s, rbuf, size(rbuf, kind=int64))
            if (n > 0_int64) then
               call put_bytes(conns(k)%in, rbuf(1:n))
               cycle
            endif
            if (n < 0_int64) then
               if (net_would_block()) exit
            endif
            call net_close(conns(k)%s) ! closed by the peer
            conns(k)%s = NO_SOCKET
            got = .true.
            reasons = reasons//'closed '
            exit
         enddo
         if (conns(k)%s /= NO_SOCKET) then
            if (conns(k)%websocket) then
               readable = ws_read(k)
            else
               readable = http_read(k)
            endif
            if (readable) then
               got = .true.
               reasons = reasons//'read '
            endif
         endif
      endif
      if (conns(k)%s /= NO_SOCKET .and. bytes_len(conns(k)%out) > 0_int64) call flush(k)
      if (conns(k)%s /= NO_SOCKET .and. conns(k)%close_after .and. bytes_len(conns(k)%out) == 0_int64) then
         call net_close(conns(k)%s)
         conns(k)%s = NO_SOCKET
      endif
   enddo
   call compact_connections()
   endfunction serve_once

   ! ---- frames --------------------------------------------------------------------------------------------------------

   subroutine atlas_textures()
   !< The core's own textures (the font atlas) as it asks: RGBA copies kept (created, updated), or forgotten
   !< (destroyed), whether or not a client is connected; each request then marked handled.
   integer(c_int)       :: n, k       !< Textures, counter.
   type(c_ptr)          :: td         !< A texture of the core's.
   type(c_ptr)          :: p          !< Its pixels.
   integer(c_int)       :: status, format, w, h, unused, refs, nup, ch !< Its state.
   integer(c_long_long) :: id         !< Its id.
   integer(int8), pointer :: px(:)    !< Its pixels.
   integer(int64)       :: m, i       !< Pixels, counter.

   n = core_texture_count(.false.)
   do k = 0_c_int, n - 1_c_int
      td = core_texture_at(k, .false.)
      nup = core_texture_state(td, status, format, w, h, id, unused, refs)
      if (status == ImTextureStatus_WantCreate .or. status == ImTextureStatus_WantUpdates) then
         if (id == 0_c_long_long) id = int(remote_new_texture_id(), c_long_long)
         m = int(w, int64) * int(h, int64)
         if (core_texture_pixels(td, p, w, h, ch)) then
            if (format == ImTextureFormat_Alpha8) then
               call c_f_pointer(p, px, [m])
               if (allocated(rgba_tmp)) then
                  if (size(rgba_tmp, kind=int64) < 4_int64 * m) deallocate(rgba_tmp)
               endif
               if (.not. allocated(rgba_tmp)) allocate(rgba_tmp(4_int64 * m))
               do i = 1_int64, m
                  rgba_tmp(4_int64 * i - 3_int64:4_int64 * i - 1_int64) = -1_int8
                  rgba_tmp(4_int64 * i) = px(i)
               enddo
               call keep_texture(int(id, int64), int(w, int32), int(h, int32), rgba_tmp(1:4_int64 * m), .true., .false.)
            else
               call c_f_pointer(p, px, [4_int64 * m])
               call keep_texture(int(id, int64), int(w, int32), int(h, int32), px, .true., .false.)
            endif
         endif
         call core_texture_set(td, id, ImTextureStatus_OK)
      elseif (status == ImTextureStatus_WantDestroy) then
         call remote_texture_destroy(int(id, int64))
         call core_texture_set(td, 0_c_long_long, ImTextureStatus_Destroyed)
      endif
   enddo
   endsubroutine atlas_textures

   subroutine send_frame_body()
   !< The frame's textures, then the frame.
   integer(int32)       :: c, k, l, j  !< The client, counters.
   integer(int64)       :: id          !< A texture id.
   integer(int64)       :: now         !< Now [ns].
   integer(int64)       :: ncmd        !< A list's draw commands.
   integer(int64)       :: nv, ni      !< Its vertices and indices.
   logical              :: compact     !< Its vertices fit 12 bytes each.
   integer(int64)       :: flags_at    !< Where its flags are.

   call atlas_textures()
   c = client()
   if (c <= 0_int32) return
   if (resend) then ! a new client: the background and every live texture first, exact
      call background_message(small)
      call ws_append(c, 2_int32, small)
      do k = 1_int32, ntex
         call texture_message(msg, k)
         call send_wire(c, msg)
         textures(k)%dirty = .false.
         textures(k)%lossy = .false.
      enddo
      resend = .false.
      call bytes_clear(last_frame) ! the new client has no frame yet
      unsent_frame = 0_int64
      pending = .false.
   endif
   if (unsent_frame > 0_int64) then ! the previous frame is still queued: skip this one, the next (latest) goes instead
      pending = .true.
      skipped = .true.
      last_skip = net_ticks_ns()
      call flush(c)
      return
   endif
   call core_render_frame(frame)
   ! the textures this frame draws; then the ones updated since the last frame sent (their latest pixels), and the
   ! exact pixels of those the client holds as JPEG that this frame draws without updating them
   ndrawn = 0_int32
   do l = 1_int32, max(frame%nlists, 0_int32)
      do j = 1_int32, frame%lists(l)%ncmd
         if (frame%lists(l)%kind(j) /= RENDER_DRAW) cycle
         id = command_texture(l, j)
         if (.not. is_drawn(id)) call add_drawn(id)
      enddo
   enddo
   do k = 1_int32, ntex
      if (textures(k)%dirty) call send_texture(c, k)
   enddo
   id = send_still(c)
   ! the frame message
   call bytes_clear(msg)
   call put_u8(msg, 1_int32)
   call put_f32(msg, frame%size(1))
   call put_f32(msg, frame%size(2))
   call put_u32(msg, int(max(frame%nlists, 0_int32), int64))
   do l = 1_int32, max(frame%nlists, 0_int32)
      associate(lst => frame%lists(l))
         nv = 0_int64
         if (associated(lst%vtx)) nv = size(lst%vtx, kind=int64)
         ni = 0_int64
         if (associated(lst%idx)) ni = size(lst%idx, kind=int64)
         ncmd = 0_int64
         do j = 1_int32, lst%ncmd
            if (lst%kind(j) == RENDER_DRAW) ncmd = ncmd + 1_int64 ! callbacks have no meaning in the browser
         enddo
         call put_u32(msg, nv)
         call put_u32(msg, ni)
         call put_u32(msg, ncmd)
         flags_at = msg%n
         call put_u32(msg, 0_int64)
         compact = .false.
         if (nv > 0_int64) then
            compact = compact_vertices(l, nv)
         else
            compact = .true.
         endif
         if (compact) then
            msg%b(flags_at + 1_int64) = 1_int8
         elseif (nv > 0_int64) then
            call put_memory(msg, c_loc(lst%vtx(1)), 20_int64 * nv)
         endif
         if (ni > 0_int64) call put_memory(msg, c_loc(lst%idx(1)), 2_int64 * ni)
         if (mod(ni, 2_int64) == 1_int64) call put_u16(msg, 0_int32) ! the commands 4-byte aligned
         do j = 1_int32, lst%ncmd
            if (lst%kind(j) /= RENDER_DRAW) cycle
            call put_f32(msg, lst%clip(1, j) - frame%pos(1))
            call put_f32(msg, lst%clip(2, j) - frame%pos(2))
            call put_f32(msg, lst%clip(3, j) - frame%pos(1))
            call put_f32(msg, lst%clip(4, j) - frame%pos(2))
            call put_u32(msg, command_texture(l, j))
            call put_u32(msg, int(lst%idx_offset(j), int64))
            call put_u32(msg, int(lst%count(j), int64))
            call put_u32(msg, int(lst%vtx_offset(j), int64))
         enddo
      endassociate
   enddo
   now = net_ticks_ns()
   if (bytes_equal(msg, last_frame)) then ! nothing changed since the last frame sent: skip it, say so once per second
      if (.not. sent .or. now - last_sent >= SECOND_NS) then
         call bytes_clear(small)
         call put_u8(small, 5_int32)
         call ws_append(c, 2_int32, small)
         sent = .true.
         last_sent = now
      endif
      pending = .false.
      call flush(c)
      return
   endif
   call send_wire(c, msg)
   unsent_frame = bytes_len(conns(c)%out) ! the frame ends the queue: sent once the queue empties up to its end
   pending = .false.
   call swap_bytes(msg, last_frame)
   sent = .true.
   last_sent = now
   call flush(c)
   endsubroutine send_frame_body

   function command_texture(l, j) result(id)
   !< A draw command's texture id (ImDrawCmd::GetTexID: its ImTextureData's, else its own).
   integer(int32), intent(in) :: l, j !< List, command.
   integer(int64)             :: id   !< Id.

   if (c_associated(frame%lists(l)%tex_data(j))) then
      id = int(core_texture_id(frame%lists(l)%tex_data(j)), int64)
   else
      id = int(frame%lists(l)%tex_id(j), int64)
   endif
   endfunction command_texture

   subroutine add_drawn(id)
   !< A texture the frame draws.
   integer(int64), intent(in)  :: id       !< Id.
   integer(int64), allocatable :: grown(:) !< Larger table.

   if (.not. allocated(drawn)) allocate(drawn(16))
   if (ndrawn == size(drawn, kind=int32)) then
      allocate(grown(2_int32 * ndrawn))
      grown(1:ndrawn) = drawn(1:ndrawn)
      call move_alloc(grown, drawn)
   endif
   ndrawn = ndrawn + 1_int32
   drawn(ndrawn) = id
   endsubroutine add_drawn

   subroutine swap_bytes(a, b)
   !< Two queues exchanged (their storage moved, not copied).
   type(bytes_t), intent(inout) :: a, b !< Queues.
   type(bytes_t)                :: t    !< Temporary.

   call move_bytes(a, t)
   call move_bytes(b, a)
   call move_bytes(t, b)
   endsubroutine swap_bytes

   function compact_vertices(l, nv) result(ok)
   !< List l's vertices appended in 12 bytes each (i16 x, y in 1/4 pixel, u16 u, v in 1/65535, u32 colour), if every
   !< position fits in +-8191.75 pixels and every uv in [0, 1]; else nothing appended.
   integer(int32), intent(in) :: l   !< List.
   integer(int64), intent(in) :: nv  !< Its vertices.
   logical                    :: ok  !< Appended.
   integer(int64)             :: i, at !< Counter, the first byte.
   integer(int64)             :: col !< A colour's bits.

   associate(v => frame%lists(l)%vtx)
      ok = .false.
      do i = 1_int64, nv
         if (.not. (abs(v(i)%x) <= 8191.75_c_float .and. abs(v(i)%y) <= 8191.75_c_float .and. v(i)%u >= 0.0_c_float &
                    .and. v(i)%u <= 1.0_c_float .and. v(i)%v >= 0.0_c_float .and. v(i)%v <= 1.0_c_float)) return
      enddo
      ok = .true.
      call bytes_reserve(msg, 12_int64 * nv)
      at = msg%n
      do i = 1_int64, nv
         call put16(nint(v(i)%x * 4.0_c_float, int64))
         call put16(nint(v(i)%y * 4.0_c_float, int64))
         call put16(nint(v(i)%u * 65535.0_c_float, int64))
         call put16(nint(v(i)%v * 65535.0_c_float, int64))
         col = int(v(i)%col, int64)
         msg%b(at + 1_int64) = to_byte(col)
         msg%b(at + 2_int64) = to_byte(ishft(col, -8))
         msg%b(at + 3_int64) = to_byte(ishft(col, -16))
         msg%b(at + 4_int64) = to_byte(ishft(col, -24))
         at = at + 4_int64
      enddo
      msg%n = at
   endassociate
   contains
      subroutine put16(w)
      !< A 16-bit number's low bits, little-endian, at the next byte.
      integer(int64), intent(in) :: w !< Value.

      msg%b(at + 1_int64) = to_byte(w)
      msg%b(at + 2_int64) = to_byte(ishft(w, -8))
      at = at + 2_int64
      endsubroutine put16
   endfunction compact_vertices
endmodule figure_remote_server
