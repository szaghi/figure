!< figure_test_hub_remote_paths, the remote frame loop on both paths: its statuses, its token, its wake-up log.
program figure_test_hub_remote_paths
!< figure_test_hub_remote_paths, the remote frame loop on both paths: its statuses, its token, its wake-up log.
!<
!< szaghi/figure#15 G3, H6. One program runs the same remote session through native/figure_native.cpp's loop with
!< native/figure_remote.cpp's server (figure_hub_loop_ref's `ref_app_init_remote`) and through the Fortran path's loop
!< with its server (`app%init_remote`: figure_hub_loop, figure_hub_remote_loop, figure_remote_server), no client
!< connected, and compares, line by line:
!<
!< - the init's failures (a size of 0, a port out of range, an init twice): statuses and messages;
!< - the access token (`loop_remote_token`, the program's own);
!< - what FIGURE_DEBUG_WAKE writes on standard error (descriptor 2 redirected to a file): the remote begin's "frame"
!<   line (`remote: waited` or `no wait,`, the wait's time, max_wait, the frames left, the server's wake reasons or
!<   "max_wait" or "-") through the frames a fresh session draws, the waits once it is idle, two wake-ups from the
!<   loop's thread (`send`, the second merged; the next wait ended by the datagram: "datagrams(1)"), the frames asked
!<   for (`loop_request_frames`), with and without the frame-rate cap; each line's decimal numbers (its time and the
!<   wait's, `%.6f` and `%.3f`) masked, its integers kept.
!<
!< The test checks that it is not vacuous: the frame lines are there, waited and not, with each reason.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : error_unit, int32, output_unit, real64
use figure, only : app_object, figure_last_error, ig_begin, ig_button, ig_end
use figure_hub_loop, only : loop_remote_token, loop_request_frames
use figure_hub_loop_ref, only : ref_app_init_remote
use figure_hub_state, only : HUB_MODE_REMOTE, hub_loop_active, hub_mode
use figure_os_sdl, only : os_wake

implicit none
character(len=*), parameter :: TOKEN = 'remote-paths-token-0123' !< The program's access token.
integer, parameter          :: MAX_LINES = 400                     !< Lines a run keeps.
type :: line_t
   !< A line.
   character(len=:), allocatable :: s !< Text.
endtype line_t
type(line_t)      :: notes(MAX_LINES, 2)  !< Each run's notes.
integer           :: nnotes(2) = 0        !< Their count.
type(line_t)      :: errs(MAX_LINES, 2)   !< Each run's standard error, masked.
integer           :: nerrs(2) = 0         !< Their count.
logical           :: ran_fortran(2)       !< The Fortran loop ran the session.
logical           :: ok(6)                !< Checks.
type(app_object)  :: app                  !< Application.
integer(c_int)    :: saved_err = -1_c_int !< Standard error while redirected.
integer           :: r, k                 !< Run, counter.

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
do r = 1, 2
   call session(r)
enddo
ok = .false.
ok(1) = (.not. ran_fortran(1)) .and. ran_fortran(2)              ! the C++ loop, then the Fortran loop
ok(2) = same(notes, nnotes, 'notes')                              ! statuses, messages, the token
ok(3) = same(errs, nerrs, 'standard error')                       ! FIGURE_DEBUG_WAKE's lines
ok(4) = count_with('frame remote: no wait, ') >= 3 .and. count_with('frame remote: waited ') >= 3
ok(5) = count_with(': max_wait') >= 2 .and. count_with(': datagrams(1)') == 2 .and. count_with('no wait, # s') >= 1
ok(6) = count_with('send from the loop''s thread, merged (one is on its way)') == 2
do k = 1, nerrs(2)
   write(output_unit, '(A)') '   '//errs(k, 2)%s
enddo
do k = 1, size(ok)
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
call remove_file('hubremote_err_1.txt')
call remove_file('hubremote_err_2.txt')
if (.not. all(ok)) error stop 'figure_test_hub_remote_paths: the two loops differ'
write(output_unit, '(A)') 'figure_test_hub_remote_paths: all checks passed'

contains
   subroutine session(run)
   !< One session: run 1 on the C++ loop and server, run 2 on the Fortran path's.
   integer, intent(in) :: run          !< Run.
   integer(c_int)      :: bound        !< The port listened on.
   integer(int32)      :: port, stat   !< Port, status.
   character(len=64)   :: tok          !< The token.
   integer(c_int)      :: n            !< Its length.
   character(len=32)   :: path         !< Standard error's file.
   logical(c_bool)     :: done         !< Set.

   write(path, '(A,I0,A)') 'hubremote_err_', run, '.txt'
   ! the init's failures
   stat = init(run, 0_c_int, 480_c_int, 0_c_int, 0.0_c_double, bound)
   call note(run, 'init 0x480: '//itoa(stat)//' '//figure_last_error())
   stat = init(run, 640_c_int, 480_c_int, 70000_c_int, 0.0_c_double, bound)
   call note(run, 'init port 70000: '//itoa(stat)//' '//figure_last_error())
   ! the session, its wake-ups logged
   done = SDL_setenv_unsafe('FIGURE_DEBUG_WAKE'//c_null_char, '1'//c_null_char, 1_c_int)
   call stderr_to(trim(path))
   stat = init(run, 640_c_int, 480_c_int, 0_c_int, 0.0_c_double, bound)
   call note(run, 'init: '//itoa(stat)//' port given '//merge('yes', 'no ', bound > 0_c_int))
   ran_fortran(run) = hub_loop_active() .and. hub_mode() == HUB_MODE_REMOTE
   stat = init(run, 640_c_int, 480_c_int, 0_c_int, 0.0_c_double, bound)
   call note(run, 'init twice: '//itoa(stat)//' '//figure_last_error())
   tok = ''
   n = loop_remote_token(tok)
   call note(run, 'token '//itoa(int(n, int32))//' "'//trim(tok)//'"')
   call app%set_lazy(.true., max_wait=0.002_real64)
   call frames(run, 6)                       ! a fresh session's frames, then the waits
   call os_wake()                            ! from the loop's thread: sent, then merged
   call os_wake()
   call frames(run, 5)                       ! the datagram ends the next wait
   call loop_request_frames(2_c_int)         ! frames asked for: no wait
   call frames(run, 4)
   call app%destroy()
   ! again with the frame-rate cap (200 frames a second)
   stat = init(run, 320_c_int, 200_c_int, 0_c_int, 200.0_c_double, bound)
   call note(run, 'init capped: '//itoa(stat))
   call app%set_lazy(.true., max_wait=0.002_real64)
   call frames(run, 5)
   call os_wake()
   call os_wake()
   call frames(run, 3)
   call app%destroy()
   call stderr_back()
   done = SDL_unsetenv_unsafe('FIGURE_DEBUG_WAKE'//c_null_char)
   call read_masked(trim(path), run)
   endsubroutine session

   function init(run, width, height, port, max_fps, bound) result(stat)
   !< `app%init_remote` (run 2) or the reference's (run 1), on 127.0.0.1, compression never, the token given.
   integer,        intent(in)  :: run     !< Run.
   integer(c_int), intent(in)  :: width   !< Width [pixels].
   integer(c_int), intent(in)  :: height  !< Height [pixels].
   integer(c_int), intent(in)  :: port    !< Port.
   real(c_double), intent(in)  :: max_fps !< Frames a second.
   integer(c_int), intent(out) :: bound   !< The port listened on.
   integer(int32)              :: stat    !< Status.
   integer(int32)              :: used    !< The port listened on.

   bound = 0_c_int
   if (run == 1) then
      stat = int(ref_app_init_remote(width, height, port, bound, max_fps, 2_c_int, .true., TOKEN), int32)
   else
      call app%init_remote(port=int(port, int32), port_used=used, quiet=.true., compress='never', &
                           max_fps=real(max_fps, real64), token=TOKEN, width=int(width, int32),   &
                           height=int(height, int32), stat=stat)
      bound = int(used, c_int)
   endif
   endfunction init

   subroutine frames(run, n)
   !< n frames of a small interface.
   integer, intent(in) :: run !< Run.
   integer, intent(in) :: n   !< Frames.
   integer             :: f   !< Frame.

   do f = 1, n
      if (.not. app%next_frame()) then
         call note(run, 'the loop ended')
         return
      endif
      if (ig_begin('Remote paths')) then
         if (ig_button('Press')) call note(run, 'pressed')
      endif
      call ig_end()
   enddo
   endsubroutine frames

   subroutine note(run, text)
   !< A note of the run.
   integer,          intent(in) :: run  !< Run.
   character(len=*), intent(in) :: text !< Text.

   if (nnotes(run) >= MAX_LINES) return
   nnotes(run) = nnotes(run) + 1
   notes(nnotes(run), run)%s = text
   endsubroutine note

   subroutine read_masked(path, run)
   !< A run's standard error, each line's decimal numbers ("123.456") masked as "#".
   character(len=*), intent(in) :: path !< File.
   integer,          intent(in) :: run  !< Run.
   character(len=1024)          :: buf  !< A line.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', action='read', iostat=ios)
   if (ios /= 0) return
   do
      read(u, '(A)', iostat=ios) buf
      if (ios /= 0) exit
      if (nerrs(run) >= MAX_LINES) exit
      nerrs(run) = nerrs(run) + 1
      errs(nerrs(run), run)%s = masked(trim(buf))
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

   function same(lines, nl, what) result(equal)
   !< The two runs' lines equal (the first difference reported).
   type(line_t),     intent(in) :: lines(:, :) !< Lines.
   integer,          intent(in) :: nl(2)       !< Their counts.
   character(len=*), intent(in) :: what        !< What they are.
   logical                      :: equal       !< Equal.
   integer                      :: i           !< Line.

   equal = nl(1) == nl(2) .and. nl(1) > 0
   do i = 1, min(nl(1), nl(2))
      if (lines(i, 1)%s /= lines(i, 2)%s) then
         write(error_unit, '(A)') what//' differ at line '//itoa(int(i, int32))//':'
         write(error_unit, '(A)') '   C++:     '//lines(i, 1)%s
         write(error_unit, '(A)') '   Fortran: '//lines(i, 2)%s
         equal = .false.
         return
      endif
   enddo
   if (.not. equal) write(error_unit, '(A)') what//': '//itoa(int(nl(1), int32))//' and '// &
                                              itoa(int(nl(2), int32))//' lines'
   endfunction same

   integer function count_with(text)
   !< The Fortran run's standard error lines containing `text`.
   character(len=*), intent(in) :: text !< Text.
   integer                      :: i    !< Line.

   count_with = 0
   do i = 1, nerrs(2)
      if (index(errs(i, 2)%s, text) > 0) count_with = count_with + 1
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
