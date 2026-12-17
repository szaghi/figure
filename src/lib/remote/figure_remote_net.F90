!< figure_remote_net, the sockets and the system services of the remote mode's server: libc, or Winsock loaded at run time.
module figure_remote_net
!< figure_remote_net, the sockets and the system services of the remote mode's server: libc, or Winsock loaded at run time.
!<
!< szaghi/figure#15 P25. What figure_remote_server needs of the system, as figure_remote.cpp uses it: IPv4 TCP sockets
!< (a listener on host:port, the connections it accepts, all non-blocking), the wake socket (a UDP socket on the
!< loopback connected to itself), a wait on several sockets with a time-out, 16 random bytes from the system's
!< cryptographic generator (the access token), a monotonic clock and a mutex (SDL3's), and a client socket (the tests').
!< What the server's `remote_wake` calls from any thread (`net_mutex_lock`, `net_send`, `net_mutex_unlock`) is
!< `recursive`: ifx keeps a non-recursive procedure's locals in static memory, which two threads would share.
!<
!< On POSIX the sockets are libc's, through bind(C) interfaces; the wait is `poll` (no `fd_set` layout to mirror). A
!< socket is made non-blocking by `fcntl` on Linux; elsewhere (`fcntl` is variadic: its third argument travels on the
!< stack on Apple's arm64, where a fixed interface would put it in a register) the listener stays blocking and is
!< accepted from only once `poll` says a connection is waiting (BSD's `accept` fails, it does not block, on a
!< connection reset meanwhile), and every `recv` and `send` asks `MSG_DONTWAIT`. A closed peer raises no SIGPIPE:
!< `MSG_NOSIGNAL` on Linux, `SO_NOSIGPIPE` on each socket on Apple's systems. The structures read are `addrinfo`
!< (three layouts: Linux; Apple's and BSD's; Windows') and `pollfd`; `sockaddr_in` stays opaque but for its port.
!<
!< On Windows (`_WIN32`) the sockets are Winsock's, loaded at run time from ws2_32.dll (part of every Windows) through
!< SDL_LoadObject and SDL_LoadFunction, as figure_remote.cpp's FIGURE_WINSOCK list does with LoadLibrary, so a program
!< links FIGURE with no Windows-only library; the wait is `WSAPoll`; the random bytes are RtlGenRandom's
!< (`SystemFunction036` of advapi32.dll, what the C runtime's `rand_s` calls). Win64 has one calling convention, so the
!< bind(C) interfaces of the procedure pointers match WINAPI's.
!<
!< The platform is the preprocessor's: `_WIN32` Windows, `__APPLE__` Apple's systems, neither Linux (glibc, musl).
!< nvfortran and ifx predefine them; gfortran with `-std=` (fobos' $CGNU) predefines no target macro at all, so a
!< gfortran build of the Fortran path for macOS or Windows passes `-D__APPLE__` or `-D_WIN32` itself (today's CI
!< builds the -fortran modes on Linux only).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_f_procpointer, c_funptr, c_int, c_int64_t, c_intptr_t, &
                                        c_loc, c_long, c_null_char, c_null_ptr, c_ptr, c_short, c_signed_char, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64

implicit none
private
public :: SOCK, NO_SOCKET, pollfd_t, POLL_IN, POLL_OUT, POLL_DONE
public :: net_listen, net_open_wake, net_accept, net_recv, net_send, net_close, net_poll, net_would_block
public :: net_connect, net_random, net_ticks_ns, net_mutex_create, net_mutex_lock, net_mutex_unlock

#ifdef _WIN32
integer, parameter :: SOCK = c_intptr_t !< A socket: Winsock's SOCKET (UINT_PTR).
integer, parameter :: LENK = c_int      !< The byte counts of recv and send.
integer, parameter :: RETK = c_int      !< Their results.
integer, parameter :: NFDK = c_long     !< WSAPoll's count (ULONG).
#else
integer, parameter :: SOCK = c_int      !< A socket: a file descriptor.
integer, parameter :: LENK = c_size_t   !< The byte counts of recv and send.
integer, parameter :: RETK = c_size_t   !< Their results (ssize_t: the same bits as size_t).
#if defined(__APPLE__)
integer, parameter :: NFDK = c_int      !< poll's count (nfds_t: unsigned int).
#else
integer, parameter :: NFDK = c_long     !< poll's count (nfds_t: unsigned long).
#endif
#endif
integer(SOCK), parameter :: NO_SOCKET = -1_SOCK !< No socket (INVALID_SOCKET is ~0 too).

! the constants of the platforms (sys/socket.h, netdb.h, netinet/in.h, netinet/tcp.h, poll.h, fcntl.h, errno.h, winsock2.h)
integer(c_int), parameter :: AF_INET = 2_c_int        !< IPv4.
integer(c_int), parameter :: SOCK_STREAM = 1_c_int    !< TCP.
integer(c_int), parameter :: SOCK_DGRAM = 2_c_int     !< UDP.
integer(c_int), parameter :: AI_PASSIVE = 1_c_int     !< An address to listen on.
integer(c_int), parameter :: IPPROTO_TCP = 6_c_int    !< TCP's level.
integer(c_int), parameter :: TCP_NODELAY = 1_c_int    !< No Nagle delay.
#ifdef _WIN32
integer(c_int), parameter :: SOL_SOCKET = 65535_c_int     !< The socket level.
integer(c_int), parameter :: SO_REUSEADDR = 4_c_int       !< Reuse the address.
integer(c_short), parameter :: POLL_IN = 768_c_short      !< POLLIN (POLLRDNORM | POLLRDBAND).
integer(c_short), parameter :: POLL_OUT = 16_c_short      !< POLLOUT (POLLWRNORM).
integer(c_short), parameter :: POLL_DONE = 7_c_short      !< POLLERR, POLLHUP, POLLNVAL: readable as closed.
integer(c_int), parameter :: SEND_FLAGS = 0_c_int         !< send's flags.
integer(c_int), parameter :: RECV_FLAGS = 0_c_int         !< recv's flags.
integer(c_int), parameter :: WSAEWOULDBLOCK = 10035_c_int !< WSAGetLastError: would block.
integer(c_long), parameter :: FIONBIO = -2147195266_c_long !< ioctlsocket's non-blocking mode (0x8004667E).
#elif defined(__APPLE__)
integer(c_int), parameter :: SOL_SOCKET = 65535_c_int !< The socket level.
integer(c_int), parameter :: SO_REUSEADDR = 4_c_int   !< Reuse the address.
integer(c_int), parameter :: SO_NOSIGPIPE = 4130_c_int !< No SIGPIPE on a closed peer (0x1022).
integer(c_short), parameter :: POLL_IN = 1_c_short    !< POLLIN.
integer(c_short), parameter :: POLL_OUT = 4_c_short   !< POLLOUT.
integer(c_short), parameter :: POLL_DONE = 56_c_short !< POLLERR, POLLHUP, POLLNVAL: readable as closed.
integer(c_int), parameter :: SEND_FLAGS = 128_c_int   !< MSG_DONTWAIT.
integer(c_int), parameter :: RECV_FLAGS = 128_c_int   !< MSG_DONTWAIT.
integer(c_int), parameter :: E_AGAIN = 35_c_int       !< EAGAIN, EWOULDBLOCK.
integer(c_int), parameter :: E_INTR = 4_c_int         !< EINTR.
#else
integer(c_int), parameter :: SOL_SOCKET = 1_c_int     !< The socket level.
integer(c_int), parameter :: SO_REUSEADDR = 2_c_int   !< Reuse the address.
integer(c_short), parameter :: POLL_IN = 1_c_short    !< POLLIN.
integer(c_short), parameter :: POLL_OUT = 4_c_short   !< POLLOUT.
integer(c_short), parameter :: POLL_DONE = 56_c_short !< POLLERR, POLLHUP, POLLNVAL: readable as closed.
integer(c_int), parameter :: SEND_FLAGS = 16448_c_int !< MSG_NOSIGNAL | MSG_DONTWAIT: no SIGPIPE on a closed peer.
integer(c_int), parameter :: RECV_FLAGS = 64_c_int    !< MSG_DONTWAIT.
integer(c_int), parameter :: E_AGAIN = 11_c_int       !< EAGAIN, EWOULDBLOCK.
integer(c_int), parameter :: E_INTR = 4_c_int         !< EINTR.
integer(c_int), parameter :: F_GETFL = 3_c_int        !< fcntl: the status flags.
integer(c_int), parameter :: F_SETFL = 4_c_int        !< fcntl: set them.
integer(c_int), parameter :: O_NONBLOCK = 2048_c_int  !< Non-blocking.
#endif

type, bind(C) :: pollfd_t
   !< A socket waited on (struct pollfd; Windows' WSAPOLLFD).
   integer(SOCK)    :: fd = NO_SOCKET   !< Socket.
   integer(c_short) :: events = 0_c_short  !< What is waited for.
   integer(c_short) :: revents = 0_c_short !< What happened.
endtype pollfd_t

type, bind(C) :: addrinfo_t
   !< struct addrinfo (netdb.h, ws2tcpip.h): the members' order differs between platforms.
   integer(c_int)    :: ai_flags = 0_c_int    !< Flags.
   integer(c_int)    :: ai_family = 0_c_int   !< Family.
   integer(c_int)    :: ai_socktype = 0_c_int !< Socket type.
   integer(c_int)    :: ai_protocol = 0_c_int !< Protocol.
#ifdef _WIN32
   integer(c_size_t) :: ai_addrlen = 0_c_size_t !< Address length (size_t).
   type(c_ptr)       :: ai_canonname = c_null_ptr !< Canonical name.
   type(c_ptr)       :: ai_addr = c_null_ptr      !< Address.
#elif defined(__APPLE__) || defined(__FreeBSD__) || defined(__OpenBSD__) || defined(__NetBSD__)
   integer(c_int)    :: ai_addrlen = 0_c_int  !< Address length (socklen_t).
   type(c_ptr)       :: ai_canonname = c_null_ptr !< Canonical name.
   type(c_ptr)       :: ai_addr = c_null_ptr      !< Address.
#else
   integer(c_int)    :: ai_addrlen = 0_c_int  !< Address length (socklen_t).
   type(c_ptr)       :: ai_addr = c_null_ptr      !< Address.
   type(c_ptr)       :: ai_canonname = c_null_ptr !< Canonical name.
#endif
   type(c_ptr)       :: ai_next = c_null_ptr  !< The next result.
endtype addrinfo_t

type, bind(C) :: sockaddr_t
   !< An IPv4 address (struct sockaddr_in, 16 bytes): opaque but for the port, bytes 3 and 4 in network order.
   integer(c_signed_char) :: b(16) = 0_c_signed_char !< Bytes.
endtype sockaddr_t

#ifdef _WIN32
abstract interface
   function i_WSAStartup(version, data) result(r) bind(C)
   !< WSAStartup.
   import :: c_short, c_ptr, c_int
   integer(c_short), value :: version !< Version (MAKEWORD).
   type(c_ptr),      value :: data    !< WSADATA.
   integer(c_int)          :: r       !< 0 on success.
   endfunction i_WSAStartup

   function i_WSAGetLastError() result(r) bind(C)
   !< WSAGetLastError.
   import :: c_int
   integer(c_int) :: r !< The last error.
   endfunction i_WSAGetLastError

   function i_socket(af, kind, protocol) result(s) bind(C)
   !< socket.
   import :: c_int, SOCK
   integer(c_int), value :: af, kind, protocol !< Family, type, protocol.
   integer(SOCK)         :: s                  !< Socket.
   endfunction i_socket

   function i_setsockopt(s, level, name, val, length) result(r) bind(C)
   !< setsockopt.
   import :: c_int, c_ptr, SOCK
   integer(SOCK),  value :: s      !< Socket.
   integer(c_int), value :: level  !< Level.
   integer(c_int), value :: name   !< Option.
   type(c_ptr),    value :: val    !< Value.
   integer(c_int), value :: length !< Its length.
   integer(c_int)        :: r      !< 0 on success.
   endfunction i_setsockopt

   function i_bind(s, addr, length) result(r) bind(C)
   !< bind, connect.
   import :: c_int, c_ptr, SOCK
   integer(SOCK),  value :: s      !< Socket.
   type(c_ptr),    value :: addr   !< Address.
   integer(c_int), value :: length !< Its length.
   integer(c_int)        :: r      !< 0 on success.
   endfunction i_bind

   function i_listen(s, backlog) result(r) bind(C)
   !< listen.
   import :: c_int, SOCK
   integer(SOCK),  value :: s       !< Socket.
   integer(c_int), value :: backlog !< Queue.
   integer(c_int)        :: r       !< 0 on success.
   endfunction i_listen

   function i_accept(s, addr, length) result(c) bind(C)
   !< accept.
   import :: c_ptr, SOCK
   integer(SOCK), value :: s      !< Listener.
   type(c_ptr),   value :: addr   !< Peer's address (null).
   type(c_ptr),   value :: length !< Its length (null).
   integer(SOCK)        :: c      !< Connection.
   endfunction i_accept

   function i_getaddrinfo(node, service, hints, res) result(r) bind(C)
   !< getaddrinfo.
   import :: c_ptr, c_int
   type(c_ptr), value :: node    !< Host (NUL-terminated), or null.
   type(c_ptr), value :: service !< Port (NUL-terminated).
   type(c_ptr), value :: hints   !< Hints.
   type(c_ptr)        :: res     !< The results.
   integer(c_int)     :: r       !< 0 on success.
   endfunction i_getaddrinfo

   subroutine i_freeaddrinfo(res) bind(C)
   !< freeaddrinfo.
   import :: c_ptr
   type(c_ptr), value :: res !< The results.
   endsubroutine i_freeaddrinfo

   function i_getsockname(s, addr, length) result(r) bind(C)
   !< getsockname.
   import :: c_int, c_ptr, SOCK
   integer(SOCK), value :: s      !< Socket.
   type(c_ptr),   value :: addr   !< Address.
   integer(c_int)       :: length !< Its length.
   integer(c_int)       :: r      !< 0 on success.
   endfunction i_getsockname

   function i_recv(s, buf, length, flags) result(r) bind(C)
   !< recv, send.
   import :: c_int, c_ptr, SOCK, LENK, RETK
   integer(SOCK),  value :: s      !< Socket.
   type(c_ptr),    value :: buf    !< Bytes.
   integer(LENK),  value :: length !< Their count.
   integer(c_int), value :: flags  !< Flags.
   integer(RETK)         :: r      !< Bytes moved, 0 closed, -1 error.
   endfunction i_recv

   function i_WSAPoll(fds, n, timeout) result(r) bind(C)
   !< WSAPoll.
   import :: c_int, c_ptr, NFDK
   type(c_ptr),    value :: fds     !< WSAPOLLFDs.
   integer(NFDK),  value :: n       !< Their count.
   integer(c_int), value :: timeout !< Time-out [ms].
   integer(c_int)        :: r       !< Ready, 0 time-out, -1 error.
   endfunction i_WSAPoll

   function i_closesocket(s) result(r) bind(C)
   !< closesocket.
   import :: c_int, SOCK
   integer(SOCK), value :: s !< Socket.
   integer(c_int)       :: r !< 0 on success.
   endfunction i_closesocket

   function i_ioctlsocket(s, cmd, arg) result(r) bind(C)
   !< ioctlsocket.
   import :: c_int, c_long, SOCK
   integer(SOCK),   value :: s   !< Socket.
   integer(c_long), value :: cmd !< Command.
   integer(c_long)        :: arg !< Argument (u_long).
   integer(c_int)         :: r   !< 0 on success.
   endfunction i_ioctlsocket

   function i_RtlGenRandom(buf, length) result(r) bind(C)
   !< SystemFunction036 (RtlGenRandom).
   import :: c_ptr, c_long, c_signed_char
   type(c_ptr),     value :: buf    !< Bytes.
   integer(c_long), value :: length !< Their count.
   integer(c_signed_char) :: r      !< BOOLEAN: nonzero on success.
   endfunction i_RtlGenRandom
endinterface

procedure(i_WSAStartup),      pointer :: c_WSAStartup => null()      !< WSAStartup.
procedure(i_WSAGetLastError), pointer :: c_WSAGetLastError => null() !< WSAGetLastError.
procedure(i_socket),          pointer :: c_socket => null()          !< socket.
procedure(i_setsockopt),      pointer :: c_setsockopt => null()      !< setsockopt.
procedure(i_bind),            pointer :: c_bind => null()            !< bind.
procedure(i_listen),          pointer :: c_listen => null()          !< listen.
procedure(i_accept),          pointer :: c_accept => null()          !< accept.
procedure(i_getaddrinfo),     pointer :: c_getaddrinfo => null()     !< getaddrinfo.
procedure(i_freeaddrinfo),    pointer :: c_freeaddrinfo => null()    !< freeaddrinfo.
procedure(i_getsockname),     pointer :: c_getsockname => null()     !< getsockname.
procedure(i_recv),            pointer :: c_recv => null()            !< recv.
procedure(i_recv),            pointer :: c_send => null()            !< send.
procedure(i_WSAPoll),         pointer :: c_poll => null()            !< WSAPoll.
procedure(i_closesocket),     pointer :: c_close => null()           !< closesocket.
procedure(i_ioctlsocket),     pointer :: c_ioctlsocket => null()     !< ioctlsocket.
procedure(i_bind),            pointer :: c_connect => null()         !< connect.
logical, save :: loaded = .false. !< Winsock loaded and started.
#else
interface
   function c_socket(af, kind, protocol) result(s) bind(C, name='socket')
   !< socket.
   import :: c_int, SOCK
   integer(c_int), value :: af, kind, protocol !< Family, type, protocol.
   integer(SOCK)         :: s                  !< Socket.
   endfunction c_socket

   function c_setsockopt(s, level, name, val, length) result(r) bind(C, name='setsockopt')
   !< setsockopt.
   import :: c_int, c_ptr, SOCK
   integer(SOCK),  value :: s      !< Socket.
   integer(c_int), value :: level  !< Level.
   integer(c_int), value :: name   !< Option.
   type(c_ptr),    value :: val    !< Value.
   integer(c_int), value :: length !< Its length (socklen_t).
   integer(c_int)        :: r      !< 0 on success.
   endfunction c_setsockopt

   function c_bind(s, addr, length) result(r) bind(C, name='bind')
   !< bind.
   import :: c_int, c_ptr, SOCK
   integer(SOCK),  value :: s      !< Socket.
   type(c_ptr),    value :: addr   !< Address.
   integer(c_int), value :: length !< Its length.
   integer(c_int)        :: r      !< 0 on success.
   endfunction c_bind

   function c_connect(s, addr, length) result(r) bind(C, name='connect')
   !< connect.
   import :: c_int, c_ptr, SOCK
   integer(SOCK),  value :: s      !< Socket.
   type(c_ptr),    value :: addr   !< Address.
   integer(c_int), value :: length !< Its length.
   integer(c_int)        :: r      !< 0 on success.
   endfunction c_connect

   function c_listen(s, backlog) result(r) bind(C, name='listen')
   !< listen.
   import :: c_int, SOCK
   integer(SOCK),  value :: s       !< Socket.
   integer(c_int), value :: backlog !< Queue.
   integer(c_int)        :: r       !< 0 on success.
   endfunction c_listen

   function c_accept(s, addr, length) result(c) bind(C, name='accept')
   !< accept.
   import :: c_ptr, SOCK
   integer(SOCK), value :: s      !< Listener.
   type(c_ptr),   value :: addr   !< Peer's address (null).
   type(c_ptr),   value :: length !< Its length (null).
   integer(SOCK)        :: c      !< Connection.
   endfunction c_accept

   function c_getaddrinfo(node, service, hints, res) result(r) bind(C, name='getaddrinfo')
   !< getaddrinfo.
   import :: c_ptr, c_int
   type(c_ptr), value :: node    !< Host (NUL-terminated), or null.
   type(c_ptr), value :: service !< Port (NUL-terminated).
   type(c_ptr), value :: hints   !< Hints.
   type(c_ptr)        :: res     !< The results.
   integer(c_int)     :: r       !< 0 on success.
   endfunction c_getaddrinfo

   subroutine c_freeaddrinfo(res) bind(C, name='freeaddrinfo')
   !< freeaddrinfo.
   import :: c_ptr
   type(c_ptr), value :: res !< The results.
   endsubroutine c_freeaddrinfo

   function c_getsockname(s, addr, length) result(r) bind(C, name='getsockname')
   !< getsockname.
   import :: c_int, c_ptr, SOCK
   integer(SOCK), value :: s      !< Socket.
   type(c_ptr),   value :: addr   !< Address.
   integer(c_int)       :: length !< Its length (socklen_t).
   integer(c_int)       :: r      !< 0 on success.
   endfunction c_getsockname

   function c_recv(s, buf, length, flags) result(r) bind(C, name='recv')
   !< recv.
   import :: c_int, c_ptr, SOCK, LENK, RETK
   integer(SOCK),  value :: s      !< Socket.
   type(c_ptr),    value :: buf    !< Bytes.
   integer(LENK),  value :: length !< Their count.
   integer(c_int), value :: flags  !< Flags.
   integer(RETK)         :: r      !< Bytes received, 0 closed, -1 error.
   endfunction c_recv

   function c_send(s, buf, length, flags) result(r) bind(C, name='send')
   !< send.
   import :: c_int, c_ptr, SOCK, LENK, RETK
   integer(SOCK),  value :: s      !< Socket.
   type(c_ptr),    value :: buf    !< Bytes.
   integer(LENK),  value :: length !< Their count.
   integer(c_int), value :: flags  !< Flags.
   integer(RETK)         :: r      !< Bytes sent, -1 error.
   endfunction c_send

   function c_poll(fds, n, timeout) result(r) bind(C, name='poll')
   !< poll.
   import :: c_int, c_ptr, NFDK
   type(c_ptr),    value :: fds     !< pollfds.
   integer(NFDK),  value :: n       !< Their count.
   integer(c_int), value :: timeout !< Time-out [ms].
   integer(c_int)        :: r       !< Ready, 0 time-out, -1 error.
   endfunction c_poll

   function c_close(s) result(r) bind(C, name='close')
   !< close.
   import :: c_int, SOCK
   integer(SOCK), value :: s !< Socket.
   integer(c_int)       :: r !< 0 on success.
   endfunction c_close

#if !defined(__APPLE__)
   function c_fcntl(s, cmd, arg) result(r) bind(C, name='fcntl')
   !< fcntl, its third argument an int (variadic in C: passed as a fixed one, as Linux's ABIs allow).
   import :: c_int, SOCK
   integer(SOCK),  value :: s   !< Socket.
   integer(c_int), value :: cmd !< Command.
   integer(c_int), value :: arg !< Argument.
   integer(c_int)        :: r   !< Result, -1 error.
   endfunction c_fcntl

   function c_errno_location() result(p) bind(C, name='__errno_location')
   !< The calling thread's errno (glibc, musl).
   import :: c_ptr
   type(c_ptr) :: p !< &errno.
   endfunction c_errno_location
#else
   function c_errno_location() result(p) bind(C, name='__error')
   !< The calling thread's errno (Apple's and BSD's libc).
   import :: c_ptr
   type(c_ptr) :: p !< &errno.
   endfunction c_errno_location
#endif
endinterface
#endif

interface
   function SDL_GetTicksNS() result(t) bind(C, name='SDL_GetTicksNS')
   !< Nanoseconds since SDL's start (monotonic).
   import :: c_int64_t
   integer(c_int64_t) :: t !< Time [ns].
   endfunction SDL_GetTicksNS

   function SDL_CreateMutex() result(m) bind(C, name='SDL_CreateMutex')
   !< A new mutex.
   import :: c_ptr
   type(c_ptr) :: m !< Mutex, or null.
   endfunction SDL_CreateMutex

   subroutine SDL_LockMutex(m) bind(C, name='SDL_LockMutex')
   !< Lock a mutex (null: nothing).
   import :: c_ptr
   type(c_ptr), value :: m !< Mutex.
   endsubroutine SDL_LockMutex

   subroutine SDL_UnlockMutex(m) bind(C, name='SDL_UnlockMutex')
   !< Unlock a mutex (null: nothing).
   import :: c_ptr
   type(c_ptr), value :: m !< Mutex.
   endsubroutine SDL_UnlockMutex

#ifdef _WIN32
   function SDL_LoadObject(name) result(h) bind(C, name='SDL_LoadObject')
   !< A shared library loaded.
   import :: c_char, c_ptr
   character(kind=c_char), intent(in) :: name(*) !< Its file name (NUL-terminated).
   type(c_ptr)                        :: h       !< Handle, or null.
   endfunction SDL_LoadObject

   function SDL_LoadFunction(h, name) result(f) bind(C, name='SDL_LoadFunction')
   !< A function of a loaded library.
   import :: c_char, c_funptr, c_ptr
   type(c_ptr), value                 :: h       !< Library.
   character(kind=c_char), intent(in) :: name(*) !< Function name (NUL-terminated).
   type(c_funptr)                     :: f       !< Function, or null.
   endfunction SDL_LoadFunction
#endif
endinterface

contains
   function net_ticks_ns() result(t)
   !< A monotonic clock [ns] (SDL's: std::chrono::steady_clock in figure_remote.cpp).
   integer(int64) :: t !< Time [ns].

   t = int(SDL_GetTicksNS(), int64)
   endfunction net_ticks_ns

   function net_mutex_create() result(m)
   !< A new mutex (SDL's), or null.
   type(c_ptr) :: m !< Mutex.

   m = SDL_CreateMutex()
   endfunction net_mutex_create

   recursive subroutine net_mutex_lock(m)
   !< Lock a mutex.
   type(c_ptr), intent(in) :: m !< Mutex.

   call SDL_LockMutex(m)
   endsubroutine net_mutex_lock

   recursive subroutine net_mutex_unlock(m)
   !< Unlock a mutex.
   type(c_ptr), intent(in) :: m !< Mutex.

   call SDL_UnlockMutex(m)
   endsubroutine net_mutex_unlock

   function net_load(err) result(ok)
   !< The sockets ready: on Windows Winsock loaded and started (once); elsewhere nothing to do.
   character(len=:), allocatable, intent(inout) :: err !< Why not.
   logical                                      :: ok  !< Ready.
#ifdef _WIN32
   type(c_ptr)                       :: h       !< ws2_32.dll.
   integer(int8), target, save       :: wsa(1024) !< WSADATA (408 bytes on Win64).

   ok = loaded
   if (ok) return
   h = SDL_LoadObject('ws2_32.dll'//c_null_char)
   if (.not. c_associated(h)) then
      err = 'cannot load Winsock (ws2_32.dll)'
      return
   endif
   ok = load(h, 'WSAStartup', f=1) .and. load(h, 'WSAGetLastError', f=2) .and. load(h, 'socket', f=3) .and. &
        load(h, 'setsockopt', f=4) .and. load(h, 'bind', f=5) .and. load(h, 'listen', f=6) .and. &
        load(h, 'accept', f=7) .and. load(h, 'getaddrinfo', f=8) .and. load(h, 'freeaddrinfo', f=9) .and. &
        load(h, 'getsockname', f=10) .and. load(h, 'recv', f=11) .and. load(h, 'send', f=12) .and. &
        load(h, 'WSAPoll', f=13) .and. load(h, 'closesocket', f=14) .and. load(h, 'ioctlsocket', f=15) .and. &
        load(h, 'connect', f=16)
   if (.not. ok) then
      err = 'cannot load Winsock (ws2_32.dll)'
      return
   endif
   ok = c_WSAStartup(514_c_short, c_loc(wsa)) == 0_c_int ! MAKEWORD(2, 2)
   if (.not. ok) then
      err = 'WSAStartup failed'
      return
   endif
   loaded = .true.
#else
   ok = .true.
   if (.false.) err = ''
#endif
   endfunction net_load

#ifdef _WIN32
   function load(h, name, f) result(ok)
   !< One Winsock function into its procedure pointer.
   type(c_ptr),      intent(in) :: h    !< ws2_32.dll.
   character(len=*), intent(in) :: name !< Function name.
   integer,          intent(in) :: f    !< Which pointer.
   logical                      :: ok   !< Found.
   type(c_funptr)               :: p    !< The function.

   p = SDL_LoadFunction(h, name//c_null_char)
   ok = c_associated(p)
   if (.not. ok) return
   select case (f)
   case (1)
      call c_f_procpointer(p, c_WSAStartup)
   case (2)
      call c_f_procpointer(p, c_WSAGetLastError)
   case (3)
      call c_f_procpointer(p, c_socket)
   case (4)
      call c_f_procpointer(p, c_setsockopt)
   case (5)
      call c_f_procpointer(p, c_bind)
   case (6)
      call c_f_procpointer(p, c_listen)
   case (7)
      call c_f_procpointer(p, c_accept)
   case (8)
      call c_f_procpointer(p, c_getaddrinfo)
   case (9)
      call c_f_procpointer(p, c_freeaddrinfo)
   case (10)
      call c_f_procpointer(p, c_getsockname)
   case (11)
      call c_f_procpointer(p, c_recv)
   case (12)
      call c_f_procpointer(p, c_send)
   case (13)
      call c_f_procpointer(p, c_poll)
   case (14)
      call c_f_procpointer(p, c_close)
   case (15)
      call c_f_procpointer(p, c_ioctlsocket)
   case (16)
      call c_f_procpointer(p, c_connect)
   endselect
   endfunction load
#endif

   subroutine set_nonblocking(s)
   !< A socket non-blocking (Linux: fcntl; Windows: ioctlsocket; elsewhere MSG_DONTWAIT on each call instead).
   integer(SOCK), intent(in) :: s !< Socket.
#ifdef _WIN32
   integer(c_long)           :: on !< u_long 1.
   integer(c_int)            :: r  !< Result.

   on = 1_c_long
   r = c_ioctlsocket(s, FIONBIO, on)
#elif !defined(__APPLE__)
   integer(c_int)            :: r  !< Result.

   r = c_fcntl(s, F_SETFL, ior(c_fcntl(s, F_GETFL, 0_c_int), O_NONBLOCK))
#else
   integer(SOCK)             :: t  !< Not used.

   t = s
#endif
   endsubroutine set_nonblocking

   function resolve(host, port, kind, flags, res, ai, err) result(ok)
   !< getaddrinfo of host:port (host empty: any address) for IPv4 and a socket type; the first result in `ai`, the list
   !< in `res` (to free).
   character(len=*),  intent(in)                :: host  !< Host (empty: none, AI_PASSIVE's any address).
   character(len=*),  intent(in)                :: port  !< Port, as text.
   integer(c_int),    intent(in)                :: kind  !< SOCK_STREAM or SOCK_DGRAM.
   integer(c_int),    intent(in)                :: flags !< ai_flags.
   type(c_ptr),       intent(out)               :: res   !< The results.
   type(addrinfo_t),  pointer, intent(out)      :: ai    !< The first.
   character(len=:), allocatable, intent(inout) :: err   !< Why not.
   logical                                      :: ok    !< Resolved.
   type(addrinfo_t), target                     :: hints !< Hints.
   character(kind=c_char, len=:), allocatable, target :: h, p !< NUL-terminated host and port.
   type(c_ptr)                                  :: hp    !< The host, or null.

   hints%ai_family = AF_INET
   hints%ai_socktype = kind
   hints%ai_flags = flags
   h = host//c_null_char
   p = port//c_null_char
   hp = c_null_ptr
   if (len(host) > 0) hp = c_loc(h)
   res = c_null_ptr
   ai => null()
   ok = c_getaddrinfo(hp, c_loc(p), c_loc(hints), res) == 0_c_int
   if (ok) ok = c_associated(res)
   if (.not. ok) then
      err = 'cannot resolve the address '//host
      return
   endif
   call c_f_pointer_ai(res, ai)
   endfunction resolve

   subroutine c_f_pointer_ai(p, ai)
   !< An addrinfo from its address.
   use, intrinsic :: iso_c_binding, only : c_f_pointer
   type(c_ptr),               intent(in)  :: p  !< Address.
   type(addrinfo_t), pointer, intent(out) :: ai !< The structure.

   call c_f_pointer(p, ai)
   endsubroutine c_f_pointer_ai

   function net_listen(host, port, s, bound_port, err) result(ok)
   !< A non-blocking TCP listener on host:port (port 0: any free one), with SO_REUSEADDR and a queue of 8; the port
   !< it got. On failure `err` says why (figure_remote.cpp's messages).
   character(len=*),              intent(in)    :: host       !< Host.
   integer(c_int),                intent(in)    :: port       !< Port.
   integer(SOCK),                 intent(out)   :: s          !< Listener.
   integer(c_int),                intent(out)   :: bound_port !< Its port.
   character(len=:), allocatable, intent(inout) :: err        !< Why not.
   logical                                      :: ok         !< Listening.
   character(len=12)                            :: text       !< The port as text.
   type(c_ptr)                                  :: res        !< getaddrinfo's results.
   type(addrinfo_t), pointer                    :: ai         !< The first.
   integer(c_int), target                       :: yes        !< setsockopt's 1.
   integer(c_int)                               :: r          !< Result.

   s = NO_SOCKET
   bound_port = 0_c_int
   ok = net_load(err)
   if (.not. ok) return
   write(text, '(I0)') port
   ok = resolve(host, trim(text), SOCK_STREAM, AI_PASSIVE, res, ai, err)
   if (.not. ok) return
   s = c_socket(ai%ai_family, ai%ai_socktype, ai%ai_protocol)
   if (s == NO_SOCKET) then
      call c_freeaddrinfo(res)
      err = 'socket() failed'
      ok = .false.
      return
   endif
   yes = 1_c_int
   r = c_setsockopt(s, SOL_SOCKET, SO_REUSEADDR, c_loc(yes), 4_c_int)
   ok = c_bind(s, ai%ai_addr, int(ai%ai_addrlen, c_int)) == 0_c_int
   if (ok) ok = c_listen(s, 8_c_int) == 0_c_int
   call c_freeaddrinfo(res)
   if (.not. ok) then
      call net_close(s)
      s = NO_SOCKET
      err = 'cannot listen on '//host//':'//trim(text)//' (port in use?)'
      return
   endif
   call set_nonblocking(s)
   bound_port = local_port(s)
   endfunction net_listen

   function local_port(s) result(port)
   !< The port a socket is bound to.
   integer(SOCK), intent(in) :: s    !< Socket.
   integer(c_int)            :: port !< Port.
   type(sockaddr_t), target  :: addr !< Its address.
   integer(c_int)            :: n    !< Its length.

   n = 16_c_int
   port = 0_c_int
   if (c_getsockname(s, c_loc(addr), n) /= 0_c_int) return
   port = ior(ishft(iand(int(addr%b(3), c_int), 255_c_int), 8), iand(int(addr%b(4), c_int), 255_c_int)) ! big-endian
   endfunction local_port

   function net_open_wake(s, err) result(ok)
   !< The wake socket: UDP on the loopback, bound to a free port and connected to itself, non-blocking.
   integer(SOCK),                 intent(out)   :: s    !< Socket.
   character(len=:), allocatable, intent(inout) :: err  !< Why not.
   logical                                      :: ok   !< Open.
   type(c_ptr)                                  :: res  !< getaddrinfo's results.
   type(addrinfo_t), pointer                    :: ai   !< The first.
   type(sockaddr_t), target                     :: addr !< Its bound address.
   integer(c_int)                               :: n    !< Its length.

   s = NO_SOCKET
   ok = resolve('127.0.0.1', '0', SOCK_DGRAM, 0_c_int, res, ai, err)
   if (.not. ok) then
      err = 'cannot resolve the loopback address for the wake socket'
      return
   endif
   s = c_socket(ai%ai_family, ai%ai_socktype, ai%ai_protocol)
   ok = s /= NO_SOCKET
   if (ok) ok = c_bind(s, ai%ai_addr, int(ai%ai_addrlen, c_int)) == 0_c_int
   call c_freeaddrinfo(res)
   n = 16_c_int
   if (ok) ok = c_getsockname(s, c_loc(addr), n) == 0_c_int
   if (ok) ok = c_connect(s, c_loc(addr), n) == 0_c_int
   if (.not. ok) then
      if (s /= NO_SOCKET) call net_close(s)
      s = NO_SOCKET
      err = 'cannot open the wake socket on the loopback'
      return
   endif
   call set_nonblocking(s)
   endfunction net_open_wake

   function net_accept(listener) result(s)
   !< A connection waiting on the listener, non-blocking, with TCP_NODELAY (and SO_NOSIGPIPE on Apple's systems); no
   !< socket if none is waiting.
   integer(SOCK), intent(in) :: listener !< Listener.
   integer(SOCK)             :: s        !< Connection.
   integer(c_int), target    :: one      !< setsockopt's 1.
   integer(c_int)            :: r        !< Result.
#if defined(__APPLE__)
   type(pollfd_t), target    :: p(1)     !< The listener, polled.

   s = NO_SOCKET
   p(1)%fd = listener
   p(1)%events = POLL_IN
   if (c_poll(c_loc(p), 1_NFDK, 0_c_int) <= 0_c_int) return ! nothing waiting: a blocking accept would wait
#endif
   s = c_accept(listener, c_null_ptr, c_null_ptr)
   if (s == NO_SOCKET) return
   call set_nonblocking(s)
   one = 1_c_int
   r = c_setsockopt(s, IPPROTO_TCP, TCP_NODELAY, c_loc(one), 4_c_int)
#if defined(__APPLE__)
   r = c_setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, c_loc(one), 4_c_int)
#endif
   endfunction net_accept

   function net_recv(s, buf, n) result(k)
   !< Bytes received into buf(1:n): their count, 0 when the peer closed, -1 on an error (net_would_block: none ready).
   integer(SOCK),         intent(in)    :: s      !< Socket.
   integer(int8), target, intent(inout) :: buf(:) !< Buffer.
   integer(int64),        intent(in)    :: n      !< Room.
   integer(int64)                       :: k      !< Bytes.

   k = int(c_recv(s, c_loc(buf), int(n, LENK), RECV_FLAGS), int64)
   endfunction net_recv

   recursive function net_send(s, p, n) result(k)
   !< Bytes sent from p (n of them): their count, -1 on an error (net_would_block: the socket's queue is full).
   integer(SOCK),  intent(in) :: s !< Socket.
   type(c_ptr),    intent(in) :: p !< Bytes.
   integer(int64), intent(in) :: n !< Their count.
   integer(int64)             :: k !< Bytes sent.

   k = int(c_send(s, p, int(n, LENK), SEND_FLAGS), int64)
   endfunction net_send

   function net_would_block() result(yes)
   !< The last recv or send failed because it would block (or was interrupted).
   logical :: yes !< Would block.
#ifdef _WIN32

   yes = c_WSAGetLastError() == WSAEWOULDBLOCK
#else
   integer(c_int), pointer :: e !< errno.

   call c_f_pointer_int(c_errno_location(), e)
   yes = e == E_AGAIN .or. e == E_INTR
#endif
   endfunction net_would_block

#ifndef _WIN32
   subroutine c_f_pointer_int(p, e)
   !< An int from its address.
   use, intrinsic :: iso_c_binding, only : c_f_pointer
   type(c_ptr),             intent(in)  :: p !< Address.
   integer(c_int), pointer, intent(out) :: e !< The int.

   call c_f_pointer(p, e)
   endsubroutine c_f_pointer_int
#endif

   subroutine net_close(s)
   !< Close a socket.
   integer(SOCK), intent(in) :: s !< Socket.
   integer(c_int)            :: r !< Result.

   r = c_close(s)
   endsubroutine net_close

   function net_poll(fds, n, timeout_ms) result(k)
   !< Wait until one of fds(1:n) is ready, at most timeout_ms (0: just look): the ready count, 0 on a time-out.
   type(pollfd_t), target, intent(inout) :: fds(:)     !< Sockets.
   integer(int32),         intent(in)    :: n          !< Their count.
   integer(int32),         intent(in)    :: timeout_ms !< Time-out [ms].
   integer(int32)                        :: k          !< Ready.

   k = int(c_poll(c_loc(fds), int(n, NFDK), int(timeout_ms, c_int)), int32)
   endfunction net_poll

   function net_connect(port) result(s)
   !< A blocking TCP connection to 127.0.0.1:port (a test's client), no socket on failure.
   integer(c_int), intent(in)    :: port !< Port.
   integer(SOCK)                 :: s    !< Socket.
   character(len=:), allocatable :: err  !< Why not.
   character(len=12)             :: text !< The port as text.
   type(c_ptr)                   :: res  !< getaddrinfo's results.
   type(addrinfo_t), pointer     :: ai   !< The first.
   logical                       :: ok   !< Connected.
   integer(c_int), target        :: one  !< setsockopt's 1.
   integer(c_int)                :: r    !< Result.

   s = NO_SOCKET
   err = ''
   if (.not. net_load(err)) return
   write(text, '(I0)') port
   if (.not. resolve('127.0.0.1', trim(text), SOCK_STREAM, 0_c_int, res, ai, err)) return
   s = c_socket(ai%ai_family, ai%ai_socktype, ai%ai_protocol)
   ok = s /= NO_SOCKET
   if (ok) ok = c_connect(s, ai%ai_addr, int(ai%ai_addrlen, c_int)) == 0_c_int
   call c_freeaddrinfo(res)
   if (.not. ok) then
      if (s /= NO_SOCKET) call net_close(s)
      s = NO_SOCKET
      return
   endif
   one = 1_c_int
   r = c_setsockopt(s, IPPROTO_TCP, TCP_NODELAY, c_loc(one), 4_c_int)
#if defined(__APPLE__)
   r = c_setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, c_loc(one), 4_c_int)
#endif
   call set_nonblocking(s)
   endfunction net_connect

   function net_random(b) result(ok)
   !< Random bytes from the system's cryptographic generator (/dev/urandom; Windows: RtlGenRandom).
   integer(int8), target, intent(out) :: b(:) !< Bytes.
   logical                            :: ok   !< Filled.
#ifdef _WIN32
   type(c_ptr)                        :: h    !< advapi32.dll.
   type(c_funptr)                     :: f    !< SystemFunction036.
   procedure(i_RtlGenRandom), pointer :: gen  !< ... as a procedure.

   b = 0_int8
   ok = .false.
   h = SDL_LoadObject('advapi32.dll'//c_null_char)
   if (.not. c_associated(h)) return
   f = SDL_LoadFunction(h, 'SystemFunction036'//c_null_char)
   if (.not. c_associated(f)) return
   call c_f_procpointer(f, gen)
   ok = gen(c_loc(b), int(size(b), c_long)) /= 0_c_signed_char
#else
   integer(int32)                     :: u    !< Unit.
   integer(int32)                     :: stat !< Status.

   b = 0_int8
   open(newunit=u, file='/dev/urandom', access='stream', form='unformatted', action='read', status='old', iostat=stat)
   ok = stat == 0_int32
   if (.not. ok) return
   read(u, iostat=stat) b
   ok = stat == 0_int32
   close(u)
#endif
   endfunction net_random
endmodule figure_remote_net
