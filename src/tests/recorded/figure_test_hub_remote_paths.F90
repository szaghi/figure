!< figure_test_hub_remote_paths, the remote frame loop: its statuses, its token, its wake-up log, as recorded.
program figure_test_hub_remote_paths
!< figure_test_hub_remote_paths, the remote frame loop: its statuses, its token, its wake-up log, as recorded.
!<
!< szaghi/figure#15 G3, H6, P27 (K12). The Fortran path's remote loop with its server (`app%init_remote`:
!< figure_hub_loop, figure_hub_remote_loop, figure_remote_server) runs a remote session, no client connected; what it
!< gives is checked line by line against the lines recorded from it where it equalled native/figure_native.cpp's loop
!< with native/figure_remote.cpp's server (figure_test_expect, src/tests/data/sbs):
!<
!< - the init's failures (a size of 0, a port out of range, an init twice): statuses and messages (`note`);
!< - the access token (`loop_remote_token`, the program's own);
!< - what FIGURE_DEBUG_WAKE writes on standard error (descriptor 2 redirected to a file; `stderr`): the remote begin's
!<   "frame" line (`remote: waited` or `no wait,`, the wait's time, max_wait, the frames left, the server's wake reasons
!<   or "max_wait" or "-") through the frames a fresh session draws, the waits once it is idle, two wake-ups from the
!<   loop's thread (`send`, the second merged; the next wait ended by the datagram: "datagrams(1)"), the frames asked
!<   for (`loop_request_frames`), with and without the frame-rate cap; each line's decimal numbers (its time and the
!<   wait's, `%.6f` and `%.3f`) masked, its integers kept.
!<
!< The test checks that it is not vacuous: the loop is the Fortran one, the frame lines are there, waited and not, with
!< each reason.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : error_unit, int32, output_unit, real64
use figure, only : app_object, figure_last_error, ig_begin, ig_button, ig_end
use figure_hub_loop, only : loop_remote_token, loop_request_frames
use figure_hub_state, only : HUB_MODE_REMOTE, hub_loop_active, hub_mode
use figure_os_sdl, only : os_wake
use figure_test_expect, only : expect, expect_done

implicit none
character(len=*), parameter :: TOKEN = 'remote-paths-token-0123' !< The program's access token.
integer, parameter          :: MAX_LINES = 400                     !< Lines a run keeps.
type :: line_t
   !< A line.
   character(len=:), allocatable :: s !< Text.
endtype line_t
type(line_t)      :: notes(MAX_LINES)     !< The run's notes.
integer           :: nnotes = 0           !< Their count.
type(line_t)      :: errs(MAX_LINES)      !< The run's standard error, masked.
integer           :: nerrs = 0            !< Their count.
logical           :: ran_fortran          !< The Fortran loop ran the session.
logical           :: ok(4)                !< Checks.
type(app_object)  :: app                  !< Application.
integer(c_int)    :: saved_err = -1_c_int !< Standard error while redirected.
integer           :: k                    !< Counter.

interface
   function SDL_setenv_unsafe(name, value, overwrite) result(done) bind(C, name='SDL_setenv_unsafe')
   !< An environment variable set.
   import :: c_bool, c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*), value(*) !< Name, value.
   integer(c_int), value              :: overwrite         !< 1: replace.
   logical(c_bool)                    :: done              !< Set.
   endfunction SDL_setenv_unsafe

   function SDL_unsetenv_unsafe(name) result(done) bind(C, name='SDL_unsetenv_unsafe')
   !< An environment variable removed.
   import :: c_bool, c_char
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name.
   logical(c_bool)                    :: done    !< Removed.
   endfunction SDL_unsetenv_unsafe

#ifdef _WIN32
   function c_dup(fd) result(res) bind(C, name='_dup')
   import :: c_int
   implicit none
   integer(c_int), value :: fd  !< Descriptor.
   integer(c_int)        :: res !< Its copy.
   endfunction c_dup
   function c_dup2(fd, fd2) result(res) bind(C, name='_dup2')
   import :: c_int
   implicit none
   integer(c_int), value :: fd, fd2 !< Descriptors.
   integer(c_int)        :: res     !< Status.
   endfunction c_dup2
   function c_creat(path, mode) result(fd) bind(C, name='_creat')
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File.
   integer(c_int), value              :: mode    !< Permissions.
   integer(c_int)                     :: fd      !< Descriptor.
   endfunction c_creat
   function c_close(fd) result(res) bind(C, name='_close')
   import :: c_int
   implicit none
   integer(c_int), value :: fd  !< Descriptor.
   integer(c_int)        :: res !< Status.
   endfunction c_close
#else
   function c_dup(fd) result(res) bind(C, name='dup')
   import :: c_int
   implicit none
   integer(c_int), value :: fd  !< Descriptor.
   integer(c_int)        :: res !< Its copy.
   endfunction c_dup
   function c_dup2(fd, fd2) result(res) bind(C, name='dup2')
   import :: c_int
   implicit none
   integer(c_int), value :: fd, fd2 !< Descriptors.
   integer(c_int)        :: res     !< Status.
   endfunction c_dup2
   function c_creat(path, mode) result(fd) bind(C, name='creat')
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File.
   integer(c_int), value              :: mode    !< Permissions.
   integer(c_int)                     :: fd      !< Descriptor.
   endfunction c_creat
   function c_close(fd) result(res) bind(C, name='close')
   import :: c_int
   implicit none
   integer(c_int), value :: fd  !< Descriptor.
   integer(c_int)        :: res !< Status.
   endfunction c_close
#endif
endinterface

ran_fortran = .false.
call session()
do k = 1, nnotes
   call expect('note', notes(k)%s)
enddo
call expect('notes', int(nnotes, int32))
do k = 1, nerrs
   call expect('stderr', errs(k)%s)
enddo
call expect('stderr lines', int(nerrs, int32))
ok = .false.
ok(1) = ran_fortran                                               ! the Fortran loop
ok(2) = count_with('frame remote: no wait, ') >= 3 .and. count_with('frame remote: waited ') >= 3
ok(3) = count_with(': max_wait') >= 2 .and. count_with(': datagrams(1)') == 2 .and. count_with('no wait, # s') >= 1
ok(4) = count_with('send from the loop''s thread, merged (one is on its way)') == 2
do k = 1, nerrs
   write(output_unit, '(A)') '   '//errs(k)%s
enddo
do k = 1, size(ok)
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
call remove_file('hubremote_err.txt')
call expect_done()
if (.not. all(ok)) error stop 'figure_test_hub_remote_paths: the remote loop''s log is vacuous'
write(output_unit, '(A)') 'figure_test_hub_remote_paths: all checks passed'

contains
   subroutine session()
   !< The session, on the Fortran path's loop and server.
   integer(c_int)      :: bound        !< The port listened on.
   integer(int32)      :: port, stat   !< Port, status.
   character(len=64)   :: tok          !< The token.
   integer(c_int)      :: n            !< Its length.
   character(len=32)   :: path         !< Standard error's file.
   logical(c_bool)     :: done         !< Set.

   path = 'hubremote_err.txt'
   ! the init's failures
   stat = init(0_c_int, 480_c_int, 0_c_int, 0.0_c_double, bound)
   call note('init 0x480: '//itoa(stat)//' '//figure_last_error())
   stat = init(640_c_int, 480_c_int, 70000_c_int, 0.0_c_double, bound)
   call note('init port 70000: '//itoa(stat)//' '//figure_last_error())
   ! the session, its wake-ups logged
   done = SDL_setenv_unsafe('FIGURE_DEBUG_WAKE'//c_null_char, '1'//c_null_char, 1_c_int)
   call stderr_to(trim(path))
   stat = init(640_c_int, 480_c_int, 0_c_int, 0.0_c_double, bound)
   call note('init: '//itoa(stat)//' port given '//merge('yes', 'no ', bound > 0_c_int))
   ran_fortran = hub_loop_active() .and. hub_mode() == HUB_MODE_REMOTE
   stat = init(640_c_int, 480_c_int, 0_c_int, 0.0_c_double, bound)
   call note('init twice: '//itoa(stat)//' '//figure_last_error())
   tok = ''
   n = loop_remote_token(tok)
   call note('token '//itoa(int(n, int32))//' "'//trim(tok)//'"')
   call app%set_lazy(.true., max_wait=0.002_real64)
   call frames(6)                       ! a fresh session's frames, then the waits
   call os_wake()                            ! from the loop's thread: sent, then merged
   call os_wake()
   call frames(5)                       ! the datagram ends the next wait
   call loop_request_frames(2_c_int)         ! frames asked for: no wait
   call frames(4)
   call app%destroy()
   ! again with the frame-rate cap (200 frames a second)
   stat = init(320_c_int, 200_c_int, 0_c_int, 200.0_c_double, bound)
   call note('init capped: '//itoa(stat))
   call app%set_lazy(.true., max_wait=0.002_real64)
   call frames(5)
   call os_wake()
   call os_wake()
   call frames(3)
   call app%destroy()
   call stderr_back()
   done = SDL_unsetenv_unsafe('FIGURE_DEBUG_WAKE'//c_null_char)
   call read_masked(trim(path))
   endsubroutine session

   function init(width, height, port, max_fps, bound) result(stat)
   !< `app%init_remote` on 127.0.0.1, compression never, the token given.
   integer(c_int), intent(in)  :: width   !< Width [pixels].
   integer(c_int), intent(in)  :: height  !< Height [pixels].
   integer(c_int), intent(in)  :: port    !< Port.
   real(c_double), intent(in)  :: max_fps !< Frames a second.
   integer(c_int), intent(out) :: bound   !< The port listened on.
   integer(int32)              :: stat    !< Status.
   integer(int32)              :: used    !< The port listened on.

   call app%init_remote(port=int(port, int32), port_used=used, quiet=.true., compress='never', &
                        max_fps=real(max_fps, real64), token=TOKEN, width=int(width, int32),   &
                        height=int(height, int32), stat=stat)
   bound = int(used, c_int)
   endfunction init

   subroutine frames(n)
   !< n frames of a small interface.
   integer, intent(in) :: n   !< Frames.
   integer             :: f   !< Frame.

   do f = 1, n
      if (.not. app%next_frame()) then
         call note('the loop ended')
         return
      endif
      if (ig_begin('Remote paths')) then
         if (ig_button('Press')) call note('pressed')
      endif
      call ig_end()
   enddo
   endsubroutine frames

   subroutine note(text)
   !< A note of the run.
   character(len=*), intent(in) :: text !< Text.

   if (nnotes >= MAX_LINES) return
   nnotes = nnotes + 1
   notes(nnotes)%s = text
   endsubroutine note

   subroutine read_masked(path)
   !< The run's standard error, each line's decimal numbers ("123.456") masked as "#".
   character(len=*), intent(in) :: path !< File.
   character(len=1024)          :: buf  !< A line.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', action='read', iostat=ios)
   if (ios /= 0) return
   do
      read(u, '(A)', iostat=ios) buf
      if (ios /= 0) exit
      if (nerrs >= MAX_LINES) exit
      nerrs = nerrs + 1
      errs(nerrs)%s = masked(trim(buf))
   enddo
   close(u)
   endsubroutine read_masked

   function masked(text) result(m)
   !< `text` with every run of digits holding a '.' between digits replaced by '#'.
   character(len=*), intent(in)  :: text !< Text.
   character(len=:), allocatable :: m    !< Masked.
   integer                       :: i, j !< Positions.

   m = ''
   i = 1
   do while (i <= len(text))
      if (is_digit(text(i:i))) then
         j = i
         do while (j < len(text))
            if (.not. (is_digit(text(j + 1:j + 1)) .or. text(j + 1:j + 1) == '.')) exit
            j = j + 1
         enddo
         if (index(text(i:j), '.') > 0 .and. text(j:j) /= '.') then
            m = m//'#'
         else
            m = m//text(i:j)
         endif
         i = j + 1
      else
         m = m//text(i:i)
         i = i + 1
      endif
   enddo
   endfunction masked

   pure logical function is_digit(c)
   !< A decimal digit.
   character, intent(in) :: c !< Character.

   is_digit = c >= '0' .and. c <= '9'
   endfunction is_digit

   integer function count_with(text)
   !< The run's standard error lines containing `text`.
   character(len=*), intent(in) :: text !< Text.
   integer                      :: i    !< Line.

   count_with = 0
   do i = 1, nerrs
      if (index(errs(i)%s, text) > 0) count_with = count_with + 1
   enddo
   endfunction count_with

   function itoa(v) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: v !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') v
   s = trim(b)
   endfunction itoa

   subroutine stderr_to(path)
   !< Standard error (descriptor 2) into the file `path` until `stderr_back`.
   character(len=*), intent(in) :: path  !< File.
   integer(c_int)               :: fd, s !< Descriptor, status.

   flush(error_unit)
   saved_err = c_dup(2_c_int)
   fd = c_creat(path//c_null_char, int(o'644', c_int))
   s = c_dup2(fd, 2_c_int)
   s = c_close(fd)
   endsubroutine stderr_to

   subroutine stderr_back()
   !< Standard error back to where it was.
   integer(c_int) :: s !< Status.

   flush(error_unit)
   if (saved_err < 0_c_int) return
   s = c_dup2(saved_err, 2_c_int)
   s = c_close(saved_err)
   saved_err = -1_c_int
   endsubroutine stderr_back

   subroutine remove_file(path)
   !< A file removed, if it exists.
   character(len=*), intent(in) :: path !< File.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine remove_file
endprogram figure_test_hub_remote_paths
