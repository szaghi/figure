!< figure_test_remote_wire, the remote mode's two servers side by side: the same scripted session, the same bytes.
program figure_test_remote_wire
!< figure_test_remote_wire, the remote mode's two servers side by side: the same scripted session, the same bytes.
!<
!< szaghi/figure#15 P25 (K10's measure for the remote mode) and G3 H6: one program runs the same scripted session on
!< native/figure_native.cpp's frame loop with native/figure_remote.cpp's server (figure_hub_loop_ref's
!< `ref_app_init_remote`) and on the Fortran path's loop with its server (`app%init_remote`: figure_hub_loop,
!< figure_hub_remote_loop, figure_remote_server), records every byte each server sends to the client, and compares the
!< records to the byte: the page (`GET /` with
!< the token), the 404, the three 403 refusals, the WebSocket handshake (RFC 6455's example key, whose answer is
!< checked) and every WebSocket message (the background, the textures, the frames of draw lists, deflated or not, the
!< JPEG messages of an image changing in consecutive frames and its exact pixels once still, the clipboard, the URL a
!< link click opens, a texture destroyed, the pong of a ping, the close frame).
!<
!< The client is this program: a socket to its own server (figure_remote_net), the requests and events written before
!< a frame, the answers read after it. Each event goes in one send with a ping, and frames run until its pong is back
!< (the server read both in the same wait), and a large frame is drained the same way, so each session's frames see
!< the same input at the same frame and no frame is skipped differently, whatever the loopback's latency. The
!< session is run in compress='always' (frames and textures deflated by miniz: the same bytes, the same level) and in
!< 'never', the client closing the connection in the first and the program (app%destroy) in the second; a third run
!< of the native server in 'always' is the control (a session repeated on the same server is the same bytes). The
!< display: a window with a button and a link, an image (a texture the program updates), a window placed beyond
!< 8191.75 pixels (its list travels with 20-byte vertices), and for a few frames a plot whose line makes a list over
!< 65536 vertices (16-bit indices from each command's vertex offset). Which server served is proven by the Fortran
!< server's frame counter (`remote_frames_served`: unchanged in the native sessions, counting in the Fortran ones), which
!< loop ran by figure_hub_state's `hub_loop_active` and `hub_mode` (the Fortran loop in remote mode, or not running).
!< FIGURE_WIRE_DUMP=<dir> writes the records there (`wire.<session>.<connection>.bin`), for a look byte by byte.
use, intrinsic :: iso_c_binding, only : c_double, c_int, c_loc
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, int64, output_unit, real64
use figure, only : app_object, figure_time, ig_begin, ig_button, ig_end, ig_get_clipboard, ig_image, ig_item_rect, &
                   ig_set_clipboard, ig_set_next_window, ig_text_link_url, ip_begin_plot, ip_end_plot, ip_line, &
                   ip_set_decimation, ip_setup_axes_limits, ig_text, texture_object
use figure_hub_loop_ref, only : ref_app_init_remote
use figure_hub_state, only : HUB_MODE_REMOTE, hub_loop_active, hub_mode
use figure_remote_bytes, only : bytes_len, bytes_t, bytes_text, put_bytes, put_text, put_u8
use figure_remote_net, only : NO_SOCKET, SOCK, net_close, net_connect, net_recv, net_send, net_would_block
use figure_remote_server, only : remote_frames_served

implicit none
character(len=*), parameter :: TOKEN = 'figure-wire-test-0123456789abcdef'   !< The access token (fixed).
character(len=*), parameter :: CRLF = achar(13)//achar(10)                  !< HTTP's line end.
character(len=*), parameter :: KEY = 'dGhlIHNhbXBsZSBub25jZQ=='              !< RFC 6455's example key.
character(len=*), parameter :: ACCEPT = 's3pPLMBiTxaQ9kYGzzhZRbK+xOo='       !< ... and its answer.
character(len=*), parameter :: PASTE = 'pasted in the browser '//char(195)//char(169) !< The browser's clipboard.
integer(int32), parameter   :: NCONN = 6_int32                               !< Connections a session records.
integer(int32), parameter   :: NSES = 5_int32                                !< Sessions.
integer(int32), parameter   :: TW = 64_int32                                 !< The image's width [pixels].
integer(int32), parameter   :: TH = 48_int32                                 !< Its height [pixels].
character(len=*), parameter :: MODES(NSES) = [character(len=6) :: 'always', 'always', 'always', 'never', 'never'] !< Compression.
logical, parameter          :: FORTRAN(NSES) = [.false., .true., .false., .true., .false.] !< The Fortran server.
type(bytes_t)               :: rec(NCONN, NSES)                              !< What each server sent, per connection.
integer(int64)              :: served(NSES)                                  !< Fortran server's frames per session.
logical                     :: fortran_loop(NSES)                            !< The Fortran loop ran the session.
integer(int32)              :: kinds(0:11, NSES)                             !< WebSocket messages per kind (10 pong, 11 close).
integer(int32)              :: clicks(NSES)                                  !< Button clicks per session.
logical                     :: test_passed(11)                               !< Per-check outcome.
type(app_object)            :: app                                           !< Application.
type(texture_object)        :: tex                                           !< The image.
integer(int8), target       :: rgba(4, TW, TH)                               !< Its pixels (opaque).
real(real64)                :: lx(20000), ly(20000)                          !< The long line.
real(real64)                :: bx(4), kx(4)                                  !< The button's and the link's rectangles.
logical                     :: tex_live, long_shown, pasted                  !< The UI's state.
integer(int32)              :: moves                                         !< Frames of change left.
integer(int32)              :: i, j, ses, k                                  !< Counters.
integer(SOCK)               :: ws                                            !< The WebSocket client.
logical                     :: ws_closed                                     !< The server closed it.
integer(int64)              :: at                                            !< The first differing byte.
character(len=24)           :: num                                           !< A number as text.
character(len=512)          :: dump_dir                                      !< FIGURE_WIRE_DUMP: where to write the records.
integer(int32)              :: stat, unit                                    !< Status, unit.

lx = [(real(i, real64), i = 1_int32, size(lx))]
ly = sin(0.01_real64 * lx)
kinds = 0_int32
clicks = 0_int32
served = 0_int64
fortran_loop = .false.
do ses = 1_int32, NSES
   call session(ses)
enddo
test_passed = .false.
test_passed(1) = all(served(pack([(k, k = 1_int32, NSES)], .not. FORTRAN)) == 0_int64) ! the native server served
test_passed(2) = all(served(pack([(k, k = 1_int32, NSES)], FORTRAN)) > 0_int64)       ! the Fortran server served
test_passed(3) = all(clicks == 1_int32)                                ! the network click reached the button, once
test_passed(4) = same(1_int32, 2_int32) .and. same(1_int32, 3_int32)   ! 'always': native = Fortran = native again
test_passed(5) = same(4_int32, 5_int32)                                ! 'never'
test_passed(6) = index(bytes_text(rec(6, 2), 1_int64, min(bytes_len(rec(6, 2)), 200_int64)), &
                       'Sec-WebSocket-Accept: '//ACCEPT//CRLF) > 0     ! RFC 6455's example
test_passed(7) = index(bytes_text(rec(1, 2), 1_int64, min(bytes_len(rec(1, 2)), 400_int64)), 'HTTP/1.1 200 OK') == 1
do ses = 1_int32, NSES ! the session went through every kind of message
   call count_kinds(ses)
enddo
test_passed(8) = all(kinds(6, 1:3) > 0) .and. all(kinds(1, 4:5) > 0) .and. all(kinds(2, 4:5) > 0) ! deflated; frames
test_passed(9) = all(kinds(3, :) > 0) .and. all(kinds(4, :) > 0) .and. all(kinds(7, :) > 0) .and. &
                 all(kinds(8, :) > 0) .and. all(kinds(9, :) > 0) .and. all(kinds(10, :) > 0) .and. all(kinds(11, :) > 0)
test_passed(10) = all([(bytes_len(rec(6, k)) > 100000_int64, k = 1_int32, NSES)]) ! frames over 65536 vertices went
test_passed(11) = all(fortran_loop .eqv. FORTRAN)                       ! the Fortran loop ran exactly the Fortran sessions

do ses = 1_int32, NSES
   write(output_unit, '(A,I0,A,A,A,L1,A,I0,A,12(I0,1X))') 'session ', ses, ' (', trim(MODES(ses)), ', fortran ', &
      FORTRAN(ses), '): served ', served(ses), ', kinds 0-11: ', kinds(:, ses)
   write(output_unit, '(A,L1)') '   the Fortran loop ran: ', fortran_loop(ses)
   do k = 1_int32, NCONN
      write(num, '(I0)') bytes_len(rec(k, ses))
      write(output_unit, '(A,I0,A,A)') '   connection ', k, ': bytes ', trim(num)
   enddo
enddo
call get_environment_variable('FIGURE_WIRE_DUMP', dump_dir, status=stat) ! the records, for a look byte by byte
if (stat == 0_int32 .and. len_trim(dump_dir) > 0) then
   do ses = 1_int32, NSES
      do k = 1_int32, NCONN
         write(num, '(I0,A,I0)') ses, '.', k
         open(newunit=unit, file=trim(dump_dir)//'/wire.'//trim(num)//'.bin', access='stream', form='unformatted', &
              status='replace', action='write')
         if (bytes_len(rec(k, ses)) > 0_int64) write(unit) rec(k, ses)%b(1:bytes_len(rec(k, ses)))
         close(unit)
      enddo
   enddo
endif
write(output_unit, '(A,11L2)') 'figure_test_remote_wire checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   function same(a, b) result(equal)
   !< Sessions a and b recorded the same bytes on every connection (the first difference reported).
   integer(int32), intent(in) :: a, b  !< Sessions.
   logical                    :: equal !< Equal.
   integer(int32)             :: c     !< Connection.
   integer(int64)             :: n     !< Bytes compared.

   equal = .true.
   do c = 1_int32, NCONN
      n = min(bytes_len(rec(c, a)), bytes_len(rec(c, b)))
      at = 0_int64
      do k = 1, int(n, int32)
         if (rec(c, a)%b(k) /= rec(c, b)%b(k)) then
            at = int(k, int64)
            exit
         endif
      enddo
      if (at == 0_int64 .and. bytes_len(rec(c, a)) /= bytes_len(rec(c, b))) at = n + 1_int64
      if (at > 0_int64) then
         equal = .false.
         write(error_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'sessions ', a, ' and ', b, ' differ on connection ', c, &
            ' at byte ', at, ' (lengths ', bytes_len(rec(c, a)), ', ', bytes_len(rec(c, b))
      endif
   enddo
   endfunction same

   subroutine count_kinds(s)
   !< The WebSocket messages of session s by kind (a binary message's first byte; 10 a pong, 11 a close).
   integer(int32), intent(in) :: s       !< Session.
   integer(int64)             :: p, n    !< Position, payload length.
   integer(int32)             :: op, b1  !< Opcode, second byte.

   p = int(index(bytes_text(rec(6, s), 1_int64, min(bytes_len(rec(6, s)), 400_int64)), CRLF//CRLF), int64) + 3_int64
   if (p <= 3_int64) return
   do while (p + 2_int64 <= bytes_len(rec(6, s)))
      op = iand(int(rec(6, s)%b(p + 1_int64), int32), 15_int32)
      b1 = iand(int(rec(6, s)%b(p + 2_int64), int32), 127_int32)
      n = int(b1, int64)
      p = p + 2_int64
      if (b1 == 126_int32) then
         n = ior(ishft(iand(int(rec(6, s)%b(p + 1_int64), int64), 255_int64), 8), &
                 iand(int(rec(6, s)%b(p + 2_int64), int64), 255_int64))
         p = p + 2_int64
      elseif (b1 == 127_int32) then
         n = 0_int64
         do k = 1_int32, 8_int32
            n = ior(ishft(n, 8), iand(int(rec(6, s)%b(p + k), int64), 255_int64))
         enddo
         p = p + 8_int64
      endif
      if (op == 10_int32) then
         kinds(10, s) = kinds(10, s) + 1_int32
      elseif (op == 8_int32) then
         kinds(11, s) = kinds(11, s) + 1_int32
      elseif (n > 0_int64) then
         k = iand(int(rec(6, s)%b(p + 1_int64), int32), 255_int32)
         if (k >= 0_int32 .and. k <= 9_int32) kinds(k, s) = kinds(k, s) + 1_int32
      endif
      p = p + n
   enddo
   endsubroutine count_kinds

   subroutine session(s)
   !< One scripted session on the server `FORTRAN(s)` selects, every byte it sends recorded in rec(:, s).
   integer(int32), intent(in) :: s      !< Session.
   integer(int32)             :: port   !< Port.
   integer(c_int)             :: bound  !< Port, the reference's.
   integer(int32)             :: stat   !< Status.
   integer(int64)             :: start  !< The Fortran server's frames before.
   real(real64)               :: t0     !< A time [s].

   start = remote_frames_served()
   ws = NO_SOCKET ! no WebSocket client yet: nothing to read
   ws_closed = .true.
   tex_live = .false.
   long_shown = .false.
   pasted = .false.
   moves = 0_int32
   bx = 0.0_real64
   kx = 0.0_real64
   if (FORTRAN(s)) then ! the Fortran loop and server
      call app%init_remote(port=0_int32, port_used=port, quiet=.true., compress=trim(MODES(s)), max_fps=0.0_real64, &
                           token=TOKEN, width=640_int32, height=480_int32, stat=stat)
   else ! the C++ loop and server
      stat = int(ref_app_init_remote(640_c_int, 480_c_int, 0_c_int, bound, 0.0_c_double, &
                                     merge(1_c_int, 2_c_int, trim(MODES(s)) == 'always'), .true., TOKEN), int32)
      port = int(bound, int32)
   endif
   if (stat /= 0_int32) error stop 'init_remote failed'
   fortran_loop(s) = hub_loop_active() .and. hub_mode() == HUB_MODE_REMOTE
   call app%set_lazy(.false., max_wait=0.002_real64) ! a frame per call; a skipped frame waits at most 2 ms
   call tex%init(TW, TH, smooth=.true.)
   tex_live = .true.
   call paint(0_int32)
   call tex%update(rgba)
   call frames(s, 2_int32)
   ! HTTP: the page, a path that is none, the page and the WebSocket without the token or with a wrong one
   call http(s, port, 1_int32, 'GET /?token='//TOKEN//' HTTP/1.1'//CRLF//'Host: localhost'//CRLF//CRLF)
   call http(s, port, 2_int32, 'GET /nothing?token='//TOKEN//' HTTP/1.1'//CRLF//'Host: localhost'//CRLF//CRLF)
   call http(s, port, 3_int32, 'GET / HTTP/1.1'//CRLF//'Host: localhost'//CRLF//CRLF)
   call http(s, port, 4_int32, 'GET /ws?token=x'//TOKEN(2:)//' HTTP/1.1'//CRLF//'Host: localhost'//CRLF// &
             'Upgrade: websocket'//CRLF//'Connection: Upgrade'//CRLF//'Sec-WebSocket-Key: '//KEY//CRLF// &
             'Sec-WebSocket-Version: 13'//CRLF//CRLF)
   call http(s, port, 5_int32, 'GET /index.html?a=1&token='//TOKEN//'&b=2 HTTP/1.1'//CRLF//'Host: x'//CRLF//CRLF)
   ! the WebSocket client
   ws = net_connect(int(port, c_int))
   if (ws == NO_SOCKET) error stop 'cannot connect'
   ws_closed = .false.
   call send_text(ws, 'GET /ws?token='//TOKEN//' HTTP/1.1'//CRLF//'Host: localhost'//CRLF//'upgrade: websocket'// &
                  CRLF//'Connection: Upgrade'//CRLF//'SEC-WEBSOCKET-KEY:   '//KEY//CRLF//'Sec-WebSocket-Version: 13'// &
                  CRLF//CRLF)
   t0 = figure_time()
   do while (figure_time() - t0 < 10.0_real64) ! the handshake's answer
      call one_frame(s)
      call drain(ws, rec(6, s), ws_closed)
      if (index(bytes_text(rec(6, s), 1_int64, min(bytes_len(rec(6, s)), 400_int64)), CRLF//CRLF) > 0) exit
   enddo
   call frames(s, 5_int32)
   call event(s, 's:800,600', 4_int32)                                   ! the browser's size
   call event(s, 'm:'//pos(bx), 3_int32)                                 ! the button: hover, press, release
   call event(s, 'b:0,1', 2_int32)
   call event(s, 'b:0,0', 3_int32)
   call event(s, 'm:5,5', 3_int32)
   call event(s, 'w:0,-1', 2_int32)                                      ! wheel, keys, characters
   call event(s, 'k:1,KeyA', 1_int32)
   call event(s, 'k:0,KeyA', 1_int32)
   call event(s, 'k:1,ControlLeft', 1_int32)
   call event(s, 'k:0,ControlLeft', 1_int32)
   call event(s, 'k:1,Unknown', 1_int32)
   call event(s, 'c:abc', 2_int32)
   call event(s, 'x:ignored', 1_int32)
   call event(s, 'p:'//PASTE, 4_int32)                                   ! a paste: answered with a copy
   call ws_send(s, 9_int32, 'ping!', 2_int32)                            ! a ping: answered with a pong
   call event(s, 'm:'//pos(kx), 2_int32)                                 ! the link: a click opens its URL
   call event(s, 'b:0,1', 1_int32)
   call event(s, 'b:0,0', 2_int32)
   call event(s, 'm:5,5', 3_int32)
   moves = 6_int32                                                       ! the image changes in 6 frames: JPEG
   call frames(s, 8_int32)
   t0 = figure_time()
   do while (figure_time() - t0 < 0.25_real64)                           ! still: its exact pixels replace the JPEG
   enddo
   call frames(s, 3_int32)
   long_shown = .true.                                                   ! a list over 65536 vertices
   call frames(s, 3_int32)
   call settle(s)
   long_shown = .false.
   call frames(s, 2_int32)
   call settle(s)
   call app%set_style('seal-light')                                      ! the background changes
   call frames(s, 3_int32)
   call settle(s)
   tex_live = .false.                                                    ! a texture destroyed
   call tex%destroy()
   call frames(s, 3_int32)
   if (trim(MODES(s)) == 'always') then                                  ! the client closes
      call ws_send(s, 8_int32, '', 0_int32)
      t0 = figure_time()
      do while (.not. ws_closed .and. figure_time() - t0 < 10.0_real64) ! the server's close frame, then the end
         call one_frame(s)
         call drain(ws, rec(6, s), ws_closed)
      enddo
      call app%destroy()
   else                                                                  ! the program closes
      call app%destroy()
   endif
   t0 = figure_time()
   do while (.not. ws_closed .and. figure_time() - t0 < 10.0_real64)
      call drain(ws, rec(6, s), ws_closed)
   enddo
   call net_close(ws)
   served(s) = remote_frames_served() - start
   endsubroutine session

   function pos(r) result(text)
   !< The centre of a rectangle as "x,y" [pixels].
   real(real64), intent(in)      :: r(4) !< x0, y0, x1, y1.
   character(len=:), allocatable :: text !< Text.
   character(len=64)             :: b    !< Buffer.

   write(b, '(F0.1,A,F0.1)') 0.5_real64 * (r(1) + r(3)), ',', 0.5_real64 * (r(2) + r(4))
   text = trim(b)
   endfunction pos

   subroutine frames(s, n)
   !< n frames, the client's input read after each.
   integer(int32), intent(in) :: s !< Session.
   integer(int32), intent(in) :: n !< Frames.
   integer(int32)             :: f !< Counter.

   do f = 1_int32, n
      call one_frame(s)
      call drain(ws, rec(6, s), ws_closed)
   enddo
   endsubroutine frames

   subroutine settle(s)
   !< Frames until everything the server queued has arrived (a large frame drained): a sync ping's pong.
   integer(int32), intent(in) :: s !< Session.
   type(bytes_t), target      :: f !< No frame before the ping.

   call sync(s, f)
   endsubroutine settle

   subroutine one_frame(s)
   !< One frame of the session's UI.
   integer(int32), intent(in) :: s !< Session.

   if (.not. app%next_frame()) error stop 'the app quit'
   call ig_set_next_window(20.0_real64, 20.0_real64, 300.0_real64, 140.0_real64, always=.true.)
   if (ig_begin('Remote')) then
      if (ig_button('Hit me through the network')) clicks(s) = clicks(s) + 1_int32
      call ig_item_rect(bx(1), bx(2), bx(3), bx(4))
      call ig_text_link_url('FIGURE on GitHub', 'https://github.com/szaghi/figure')
      call ig_item_rect(kx(1), kx(2), kx(3), kx(4))
   endif
   call ig_end()
   if (.not. pasted) then
      if (ig_get_clipboard() == PASTE) then
         pasted = .true.
         call ig_set_clipboard('copied on the server')
      endif
   endif
   if (tex_live) then
      if (moves > 0_int32) then
         call paint(moves)
         call tex%update(rgba)
         moves = moves - 1_int32
      endif
      call ig_set_next_window(20.0_real64, 180.0_real64, 120.0_real64, 100.0_real64, always=.true.)
      if (ig_begin('Image')) call ig_image(tex)
      call ig_end()
   endif
   call ig_set_next_window(9000.0_real64, 40.0_real64, 200.0_real64, 80.0_real64, always=.true.) ! beyond 8191.75
   if (ig_begin('Far away')) then
      if (ig_button('Far')) clicks(s) = clicks(s) + 100_int32
   endif
   call ig_end()
   call ig_set_next_window(340.0_real64, 20.0_real64, 280.0_real64, 220.0_real64, always=.true.) ! the plot, its axes
   if (ig_begin('Long line')) then                                ! fixed: only the line changes
      call ig_text('0123456789.-+e') ! every glyph a tick label may use, baked from the first frame
      if (ip_begin_plot('long', height=-1.0_real64)) then
         call ip_setup_axes_limits(0.0_real64, 20001.0_real64, -1.1_real64, 1.1_real64, always=.true.)
         call ip_set_decimation(.false.)
         if (long_shown) then
            call ip_line('y', lx, ly)
         else
            call ip_line('y', lx(1:2), ly(1:2))
         endif
         call ip_set_decimation(.true.)
         call ip_end_plot()
      endif
   endif
   call ig_end()
   endsubroutine one_frame

   subroutine paint(step)
   !< The image's pixels at a step of its change: a diagonal gradient moving with `step`, opaque.
   integer(int32), intent(in) :: step !< Step.

   do j = 1_int32, TH
      do i = 1_int32, TW
         rgba(1, i, j) = int(mod(4 * (i + j) + 16 * step, 256) - 128, int8)
         rgba(2, i, j) = int(mod(5 * j + 9 * step, 256) - 128, int8)
         rgba(3, i, j) = int(mod(3 * i, 256) - 128, int8)
         rgba(4, i, j) = -1_int8
      enddo
   enddo
   endsubroutine paint

   subroutine event(s, text, n)
   !< One event as the page sends it (a masked text frame), then n frames.
   integer(int32),   intent(in) :: s    !< Session.
   character(len=*), intent(in) :: text !< Event.
   integer(int32),   intent(in) :: n    !< Frames after it.

   call ws_send(s, 1_int32, text, n)
   endsubroutine event

   subroutine ws_send(s, opcode, text, n)
   !< A masked WebSocket frame from the client (the mask fixed), then n frames.
   integer(int32),   intent(in) :: s      !< Session.
   integer(int32),   intent(in) :: opcode !< Opcode.
   character(len=*), intent(in) :: text   !< Payload (under 126 bytes).
   integer(int32),   intent(in) :: n      !< Frames after it.
   type(bytes_t), target        :: f      !< The frame.
   integer(int32)               :: m      !< Counter.
   integer(int32), parameter    :: MASK(4) = [11_int32, 22_int32, 33_int32, 44_int32] !< The mask.

   call put_u8(f, 128_int32 + opcode)
   call put_u8(f, 128_int32 + len(text))
   do m = 1_int32, 4_int32
      call put_u8(f, MASK(m))
   enddo
   do m = 1_int32, len(text)
      call put_u8(f, ieor(ichar(text(m:m)), MASK(mod(m - 1_int32, 4_int32) + 1_int32)))
   enddo
   if (opcode /= 8_int32) then
      call sync(s, f) ! the frame and the sync ping in one send: the server reads both in the same wait
   else
      call send_all(ws, f)
   endif
   call frames(s, n)
   endsubroutine ws_send

   subroutine sync(s, f)
   !< A client frame followed by a ping ("sync") in one send, then frames until the pong arrives: the server has read
   !< (and fed to Dear ImGui) the frame in the same wait, whatever the loopback's latency, so each session's frames
   !< see the same input at the same frame.
   integer(int32),        intent(in)    :: s !< Session.
   type(bytes_t), target, intent(inout) :: f !< The client's frame; the ping appended.
   integer(int64)             :: from  !< Where the pong is looked for.
   integer(int32)             :: m     !< Counter.
   real(real64)               :: t0    !< The start [s].
   character(len=*), parameter :: PONG = achar(138)//achar(4)//'sync' !< The pong, unmasked.
   integer(int32), parameter  :: MASK(4) = [1_int32, 2_int32, 3_int32, 4_int32] !< The ping's mask.

   from = bytes_len(rec(6, s)) + 1_int64
   call put_u8(f, 137_int32)
   call put_u8(f, 132_int32)
   do m = 1_int32, 4_int32
      call put_u8(f, MASK(m))
   enddo
   do m = 1_int32, 4_int32
      call put_u8(f, ieor(ichar('sync'(m:m)), MASK(m)))
   enddo
   call send_all(ws, f)
   t0 = figure_time()
   do while (figure_time() - t0 < 10.0_real64)
      call one_frame(s)
      call drain(ws, rec(6, s), ws_closed)
      if (bytes_len(rec(6, s)) >= from + 5_int64) then
         if (index(bytes_text(rec(6, s), from, bytes_len(rec(6, s))), PONG) > 0) return
      endif
   enddo
   error stop 'no pong to the sync ping'
   endsubroutine sync

   subroutine send_text(sk, text)
   !< Text sent on a socket.
   integer(SOCK),    intent(in) :: sk   !< Socket.
   character(len=*), intent(in) :: text !< Text.
   type(bytes_t), target        :: f    !< Its bytes.

   call put_text(f, text)
   call send_all(sk, f)
   endsubroutine send_text

   subroutine send_all(sk, f)
   !< Bytes sent on a socket (a few hundred: the socket takes them at once).
   integer(SOCK),         intent(in)    :: sk !< Socket.
   type(bytes_t), target, intent(inout) :: f  !< Bytes.
   integer(int64)                       :: n  !< Sent.

   n = net_send(sk, c_loc(f%b(1)), bytes_len(f))
   if (n /= bytes_len(f)) error stop 'a request was not sent whole'
   endsubroutine send_all

   subroutine http(s, port, c, request)
   !< One HTTP request on a connection of its own; the answer recorded in rec(c, s) (frames until the server closes).
   integer(int32),   intent(in) :: s       !< Session.
   integer(int32),   intent(in) :: port    !< Port.
   integer(int32),   intent(in) :: c       !< Connection.
   character(len=*), intent(in) :: request !< Request.
   integer(SOCK)                :: sk      !< Socket.
   logical                      :: closed  !< The server closed it.
   real(real64)                 :: t0      !< The start [s].

   sk = net_connect(int(port, c_int))
   if (sk == NO_SOCKET) error stop 'cannot connect'
   call send_text(sk, request)
   closed = .false.
   t0 = figure_time()
   do while (figure_time() - t0 < 10.0_real64) ! until the server closes it (loopback's latency varies: by time)
      call one_frame(s)
      call drain(sk, rec(c, s), closed)
      if (closed) exit
   enddo
   call net_close(sk)
   endsubroutine http

   subroutine drain(sk, q, closed)
   !< Every byte waiting on a socket, appended to q; `closed` once the server closed it.
   integer(SOCK),  intent(in)    :: sk     !< Socket.
   type(bytes_t),  intent(inout) :: q      !< Record.
   logical,        intent(inout) :: closed !< Closed.
   integer(int8)                 :: buf(65536) !< Bytes.
   integer(int64)                :: n      !< Received.

   if (closed) return
   do
      n = net_recv(sk, buf, size(buf, kind=int64))
      if (n > 0_int64) then
         call put_bytes(q, buf(1:n))
         cycle
      endif
      if (n < 0_int64) then
         if (net_would_block()) return
      endif
      closed = .true.
      return
   enddo
   endsubroutine drain
endprogram figure_test_remote_wire
