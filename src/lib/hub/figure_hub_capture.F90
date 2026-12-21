!< figure_hub_capture, the Fortran path's frame capture: FIGURE_CAPTURE*, the input script, its waits, the frames' files.
module figure_hub_capture
!< figure_hub_capture, the Fortran path's frame capture: FIGURE_CAPTURE*, the input script, its waits, the frames' files.
!<
!< szaghi/figure#15 G3, H4 (S3). Path-only, below the seam `figure_hub_loop`, which runs it in its headless frames:
!< native/figure_native.cpp's `capture_t cap` and `capture_setup`, `capture_read_input`, `capture_hold`,
!< `capture_apply_input`, `capture_frame_input`, `capture_write` and `capture_write_atlas`, with the same files and
!< messages, byte for byte (docs/guide/capture.md):
!<
!< - the environment, read by C's `getenv`, `strtod` (`atof`) and `strtol` (`atol`) as the C++ reads it: FIGURE_CAPTURE
!<   (the prefix; empty: off), FIGURE_CAPTURE_FPS (the fixed frame time `real(1/fps, c_float)`), FIGURE_CAPTURE_FROM,
!<   FIGURE_CAPTURE_FRAMES, FIGURE_CAPTURE_ATLAS, FIGURE_CAPTURE_INPUT;
!< - the input script read by C's `fopen` and `fgets` (lines of at most 1023 bytes: a longer one is read, and counted,
!<   as several), each line parsed as the C++'s `sscanf` does, here by C's `strtol` and `strtof` and the `%15s`,
!<   `%1023s`, `%7s` and `%n` rules written out (a comment: `#` after spaces only; `text` the rest of the line after
!<   the first "text" and one character; a malformed line reported on standard error and skipped), the events then
!<   sorted by frame, stably;
!< - a "wait" (`capture_hold`: the thread waits until no task runs and no process is busy, at most 600 s; then the
!<   frames are held, not counted, not written and without scripted input, until nothing has been busy for 10 frames);
!< - the frame's files, `<prefix>NNNNN.ppm` (P6) and, for FIGURE_CAPTURE_ATLAS's frame, each atlas page's coverage as
!<   `<prefix>NNNNN-atlasK.pgm` (P5), written by C's `fopen` and `fwrite`.
!<
!< Its messages are written whole on standard error by C's `write` (descriptor 2), as the C++'s `fprintf(stderr)`.
!< Main thread only (the loop's); every procedure is `recursive`. Nothing here runs in a frame without a capture.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_int, c_int64_t,     &
                                        c_intptr_t, c_loc, c_long, c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use figure_cimgui_enums, only : ImGuiKey_None
use figure_core_loop, only : core_io_add_chars, core_io_add_key, core_io_add_mouse_button, core_io_add_mouse_pos, &
                             core_io_add_wheel, core_io_delta_time, core_io_mouse_draw_cursor, core_texture_page,  &
                             core_texture_pages
use figure_hub_input, only : in_drop_path, in_key_code
use figure_hub_state, only : hub_quit_click
use figure_os_process, only : processes_busy
use figure_os_task, only : tasks_busy

implicit none
private
public :: capture_setup, capture_reset, capture_on, capture_count_reached, capture_frame_input, capture_due
public :: capture_write, capture_frame_drawn, capture_held
public :: capture_getenv, capture_stderr

integer(c_int),     parameter :: HOLD_IDLE  = 10_c_int                       !< Idle frames that end a hold.
integer(c_int64_t), parameter :: HOLD_LIMIT = 600_c_int64_t * 1000000000_c_int64_t !< A hold's longest [ns].
integer(c_int),     parameter :: LINE_CAP   = 1024_c_int                     !< `fgets`'s buffer [bytes].

type :: event_t
   !< A scripted event (`capture_event_t`).
   integer(c_long)               :: frame = 0_c_long !< The frame it is applied at.
   character(len=:), allocatable :: what             !< move, down, up, wheel, text, drop, key, `key-<state>`, close, wait.
   real(c_float)                 :: x = 0.0_c_float  !< Abscissa [pixels], wheel x.
   real(c_float)                 :: y = 0.0_c_float  !< Ordinate [pixels], wheel y.
   integer(c_int)                :: n = 1_c_int      !< A move's frames.
   character(len=:), allocatable :: arg              !< Button, key, text, path.
endtype event_t

interface
   ! ---- C: the environment, numbers, files ------------------------------------------------------------------------
   function c_getenv(name) result(v) bind(C, name='getenv')
   !< An environment variable's value, or NULL.
   import :: c_char, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   type(c_ptr)                        :: v       !< Value.
   endfunction c_getenv

   function c_strtol(nptr, endptr, base) result(v) bind(C, name='strtol')
   !< C's strtol.
   import :: c_int, c_long, c_ptr
   implicit none
   type(c_ptr),    value :: nptr   !< Text.
   type(c_ptr),    value :: endptr !< `char **`: where the number ends (NULL: not asked).
   integer(c_int), value :: base   !< Base.
   integer(c_long)       :: v      !< Value.
   endfunction c_strtol

   function c_strtof(nptr, endptr) result(v) bind(C, name='strtof')
   !< C's strtof.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr), value :: nptr   !< Text.
   type(c_ptr), value :: endptr !< `char **`.
   real(c_float)      :: v      !< Value.
   endfunction c_strtof

   function c_strtod(nptr, endptr) result(v) bind(C, name='strtod')
   !< C's strtod.
   import :: c_double, c_ptr
   implicit none
   type(c_ptr), value :: nptr   !< Text.
   type(c_ptr), value :: endptr !< `char **`.
   real(c_double)     :: v      !< Value.
   endfunction c_strtod

   function c_strlen(s) result(n) bind(C, name='strlen')
   !< C's strlen.
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr), value :: s !< Text.
   integer(c_size_t)  :: n !< Bytes.
   endfunction c_strlen

   function c_fopen(path, mode) result(f) bind(C, name='fopen')
   !< C's fopen.
   import :: c_char, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File, NUL-terminated.
   character(kind=c_char), intent(in) :: mode(*) !< Mode, NUL-terminated.
   type(c_ptr)                        :: f       !< `FILE*`.
   endfunction c_fopen

   function c_fgets(s, n, f) result(r) bind(C, name='fgets')
   !< C's fgets.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: s !< Buffer.
   integer(c_int), value :: n !< Its size.
   type(c_ptr),    value :: f !< `FILE*`.
   type(c_ptr)           :: r !< `s`, or NULL at the end.
   endfunction c_fgets

   function c_fwrite(p, size, n, f) result(k) bind(C, name='fwrite')
   !< C's fwrite.
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: p    !< Bytes.
   integer(c_size_t), value :: size !< Bytes an item.
   integer(c_size_t), value :: n    !< Items.
   type(c_ptr),       value :: f    !< `FILE*`.
   integer(c_size_t)        :: k    !< Items written.
   endfunction c_fwrite

   function c_fclose(f) result(r) bind(C, name='fclose')
   !< C's fclose.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr), value :: f !< `FILE*`.
   integer(c_int)     :: r !< 0, or EOF.
   endfunction c_fclose

#ifdef _WIN32
   function c_write(fd, buf, n) result(written) bind(C, name='_write')
   !< The C run-time's `_write`.
   import :: c_char, c_int
   implicit none
   integer(c_int),         value      :: fd      !< Descriptor.
   character(kind=c_char), intent(in) :: buf(*)  !< Bytes.
   integer(c_int),         value      :: n       !< How many.
   integer(c_int)                     :: written !< Written, -1 on an error.
   endfunction c_write
#else
   function c_write(fd, buf, n) result(written) bind(C, name='write')
   !< POSIX `write`.
   import :: c_char, c_int, c_intptr_t, c_size_t
   implicit none
   integer(c_int),         value      :: fd      !< Descriptor.
   character(kind=c_char), intent(in) :: buf(*)  !< Bytes.
   integer(c_size_t),      value      :: n       !< How many.
   integer(c_intptr_t)                :: written !< Written (ssize_t), -1 on an error.
   endfunction c_write
#endif

   ! ---- SDL: time ------------------------------------------------------------------------------------------------------
   function SDL_GetTicksNS() result(t) bind(C, name='SDL_GetTicksNS')
   !< Nanoseconds since SDL's start.
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: t !< Time [ns] (Uint64).
   endfunction SDL_GetTicksNS

   subroutine SDL_Delay(ms) bind(C, name='SDL_Delay')
   !< The thread sleeps `ms` milliseconds.
   import :: c_int
   implicit none
   integer(c_int), value :: ms !< Time [ms] (Uint32).
   endsubroutine SDL_Delay
endinterface

! `cap`
logical,                       save :: on = .false.            !< A capture runs.
character(len=:), allocatable, save :: prefix                  !< FIGURE_CAPTURE.
real(c_float),                 save :: dt = 1.0_c_float / 30.0_c_float !< The fixed frame time [s].
integer(c_long),               save :: from = 0_c_long         !< Frames skipped before writing.
integer(c_long),               save :: count = -1_c_long       !< Frames to write; negative: unlimited.
integer(c_long),               save :: frame = 0_c_long        !< Frames drawn.
integer(c_long),               save :: written = 0_c_long      !< Frames written.
integer(c_long),               save :: atlas = -1_c_long       !< The written frame whose atlas is written too.
type(event_t), allocatable,    save :: ev(:)                   !< The script's events, by frame (ev(1:nev)).
integer,                       save :: nev = 0                 !< Events.
integer,                       save :: next = 1                !< The first event not yet applied.
real(c_float),                 save :: px = 0.0_c_float        !< The pointer.
real(c_float),                 save :: py = 0.0_c_float        !< The pointer.
real(c_float),                 save :: gx = 0.0_c_float        !< The glide's target.
real(c_float),                 save :: gy = 0.0_c_float        !< The glide's target.
integer(c_int),                save :: glide = 0_c_int         !< Glide frames left.
logical,                       save :: hold = .false.          !< A wait holds the script.
logical,                       save :: held = .false.          !< This frame is held.
integer(c_int),                save :: idle = 0_c_int          !< Held frames in a row with nothing busy.
integer(c_int64_t),            save :: hold_t0 = 0_c_int64_t   !< When the hold began [ns].

contains
   ! ---- the capture's state ------------------------------------------------------------------------------------------
   recursive subroutine capture_setup()
   !< `capture_setup` (the loop's init): the state fresh, then FIGURE_CAPTURE* read; the script read when one is named.
   type(c_ptr)                   :: v    !< A variable's value.
   character(len=:), allocatable :: path !< The script.
   real(c_double)                :: fps  !< FIGURE_CAPTURE_FPS.

   call capture_reset()
   v = c_getenv('FIGURE_CAPTURE'//c_null_char)
   if (.not. c_associated(v)) return
   if (c_strlen(v) == 0_c_size_t) return
   on = .true.
   prefix = from_c(v)
   v = c_getenv('FIGURE_CAPTURE_FPS'//c_null_char)
   if (c_associated(v)) then
      fps = c_strtod(v, c_null_ptr)
      if (fps > 0.0_c_double) dt = real(1.0_c_double / fps, c_float)
   endif
   v = c_getenv('FIGURE_CAPTURE_FROM'//c_null_char)
   if (c_associated(v)) from = c_strtol(v, c_null_ptr, 10_c_int)
   v = c_getenv('FIGURE_CAPTURE_FRAMES'//c_null_char)
   if (c_associated(v)) count = c_strtol(v, c_null_ptr, 10_c_int)
   v = c_getenv('FIGURE_CAPTURE_ATLAS'//c_null_char)
   if (c_associated(v)) then
      if (c_strlen(v) > 0_c_size_t) atlas = c_strtol(v, c_null_ptr, 10_c_int)
   endif
   v = c_getenv('FIGURE_CAPTURE_INPUT'//c_null_char)
   if (c_associated(v)) then
      if (c_strlen(v) > 0_c_size_t) then
         path = from_c(v)
         call read_input(path)
      endif
   endif
   endsubroutine capture_setup

   recursive subroutine capture_reset()
   !< `cap = capture_t{}`: no capture, nothing scripted.

   on = .false.
   prefix = ''
   dt = 1.0_c_float / 30.0_c_float
   from = 0_c_long
   count = -1_c_long
   frame = 0_c_long
   written = 0_c_long
   atlas = -1_c_long
   nev = 0
   if (allocated(ev)) deallocate(ev)
   next = 1
   px = 0.0_c_float
   py = 0.0_c_float
   gx = 0.0_c_float
   gy = 0.0_c_float
   glide = 0_c_int
   hold = .false.
   held = .false.
   idle = 0_c_int
   hold_t0 = 0_c_int64_t
   endsubroutine capture_reset

   recursive function capture_on() result(yes)
   !< `cap.on`: a capture runs (off again after a frame's file could not be written).
   logical :: yes !< Running.

   yes = on
   endfunction capture_on

   recursive function capture_held() result(yes)
   !< `cap.held`: this frame is held by a wait.
   logical :: yes !< Held.

   yes = held
   endfunction capture_held

   recursive function capture_count_reached() result(yes)
   !< The begin's test: enough frames written (FIGURE_CAPTURE_FRAMES): the loop ends.
   logical :: yes !< Reached.

   yes = on .and. count >= 0_c_long .and. written >= count
   endfunction capture_count_reached

   recursive function capture_due() result(yes)
   !< This frame is written: a capture runs, the frame is not held, not skipped and not past the frames asked.
   logical :: yes !< Written.

   yes = on .and. (.not. held) .and. frame >= from .and. (count < 0_c_long .or. written < count)
   endfunction capture_due

   recursive subroutine capture_frame_drawn()
   !< A frame drawn (`++cap.frame`, a held one not counted).

   if (on .and. (.not. held)) frame = frame + 1_c_long
   endsubroutine capture_frame_drawn

   ! ---- a frame's start ------------------------------------------------------------------------------------------------
   recursive subroutine capture_frame_input()
   !< `capture_frame_input`: a captured frame's clock and input: the fixed frame time, the script's events, Dear ImGui's
   !< cursor drawn with a script. A wait first at its frame holds this frame too; a held frame has a frame time of
   !< 10 us and no scripted input, and lets the work's threads have the processor for a millisecond.
   logical :: late !< A hold past its limit.

   call core_io_delta_time(dt)
   call core_io_mouse_draw_cursor(nev > 0)
   held = .false.
   if (.not. hold .and. next <= nev) then
      if (is(ev(next)%what, 'wait') .and. ev(next)%frame <= frame) then ! a wait first at its frame: this one is held too
         call capture_hold()
         next = next + 1
      endif
   endif
   if (hold) then
      if (tasks_busy() == 0_c_int .and. processes_busy(1_c_int) == 0_c_int) then
         idle = idle + 1_c_int
      else
         idle = 0_c_int
      endif
      late = SDL_GetTicksNS() - hold_t0 > HOLD_LIMIT
      if (late) call capture_stderr('figure capture: a wait still busy after 600 s: the script goes on'//achar(10))
      if (idle < HOLD_IDLE .and. .not. late) then
         held = .true.
         call core_io_delta_time(1.0e-5_c_float)
         call SDL_Delay(1_c_int) ! the work's threads and processes get the processor
         return
      endif
      hold = .false.
   endif
   call apply_input()
   endsubroutine capture_frame_input

   ! ---- the frame's files ----------------------------------------------------------------------------------------------
   recursive subroutine capture_write(rgb, w, h)
   !< `capture_write`: the frame (RGB, rows from the top) as the next binary PPM, and the atlas with it when it is
   !< FIGURE_CAPTURE_ATLAS's frame. A file that cannot be written ends the capture.
   integer(int8), target, intent(in) :: rgb(*) !< Pixels: 3 * w * h bytes.
   integer(c_int),        intent(in) :: w      !< Width [pixels].
   integer(c_int),        intent(in) :: h      !< Height [pixels].
   character(len=:), allocatable     :: path   !< The file.
   type(c_ptr)                       :: f      !< The file.
   integer(c_size_t)                 :: k      !< Items written.
   integer(c_int)                    :: r      !< fclose's.

   if (w <= 0_c_int .or. h <= 0_c_int) return
   path = prefix//zero5(written)//'.ppm'
   f = c_fopen(path//c_null_char, 'wb'//c_null_char)
   if (.not. c_associated(f)) then
      call capture_stderr('figure capture: cannot write '//path//achar(10))
      on = .false.
      return
   endif
   call fwrite_text(f, 'P6'//achar(10)//itoa(int(w, int64))//' '//itoa(int(h, int64))//achar(10)//'255'//achar(10))
   k = c_fwrite(c_loc(rgb(1)), 1_c_size_t, int(w, c_size_t) * int(h, c_size_t) * 3_c_size_t, f)
   r = c_fclose(f)
   if (written == atlas) call write_atlas()
   written = written + 1_c_long
   endsubroutine capture_write

   ! ---- C helpers the loop shares ------------------------------------------------------------------------------------
   recursive function capture_getenv(name, value) result(set)
   !< An environment variable read by C's `getenv` (as the C++ reads it): `set` false when it is not set.
   character(len=*),              intent(in)  :: name  !< Name.
   character(len=:), allocatable, intent(out) :: value !< Its value ('' when not set).
   logical                                    :: set   !< Set.
   type(c_ptr)                                :: v     !< Its C string.

   v = c_getenv(name//c_null_char)
   set = c_associated(v)
   if (set) then
      value = from_c(v)
   else
      value = ''
   endif
   endfunction capture_getenv

   recursive subroutine capture_stderr(text)
   !< `text` written on standard error (descriptor 2) by C's `write`, until all of it is written or it fails.
   character(len=*), intent(in) :: text !< Bytes.
   integer(int64)               :: done !< Written so far.
#ifdef _WIN32
   integer(c_int)               :: w    !< Written by one call.
#else
   integer(c_intptr_t)          :: w    !< Written by one call.
#endif

   done = 0_int64
   do while (done < len(text, int64))
#ifdef _WIN32
      w = c_write(2_c_int, text(done + 1_int64:), int(len(text, int64) - done, c_int))
#else
      w = c_write(2_c_int, text(done + 1_int64:), int(len(text, int64) - done, c_size_t))
#endif
      if (w <= 0) return
      done = done + int(w, int64)
   enddo
   endsubroutine capture_stderr

   ! ---- private: the script ----------------------------------------------------------------------------------------
   recursive subroutine read_input(path)
   !< `capture_read_input`: the script read (`fgets`: a line of at most 1023 bytes), each line parsed as `sscanf`
   !< does, a malformed one reported and skipped; the events sorted by frame, stably.
   character(len=*), intent(in)          :: path      !< The script.
   character(kind=c_char), target        :: line(LINE_CAP) !< `fgets`'s buffer.
   character(kind=c_char), target        :: lb(LINE_CAP + 1) !< The line parsed, NUL-terminated.
   character(len=:), allocatable         :: l         !< The line.
   character(len=:), allocatable         :: what      !< `%15s`.
   character(len=:), allocatable         :: word      !< `%1023s`.
   character(len=:), allocatable         :: state     !< `%7s`.
   type(c_ptr)                           :: f         !< The file.
   type(event_t)                         :: e         !< The line's event.
   integer                               :: lineno    !< Its number.
   integer                               :: n, k, c   !< Length, character, '#'.
   integer                               :: p, q      !< Positions in lb (from 1).
   integer(c_int)                        :: r         !< fclose's.
   logical                               :: ok        !< Well formed.
   real(c_float)                         :: fx, fy    !< `%f`.
   integer(c_long)                       :: lv        !< `%ld`, `%d`.

   f = c_fopen(path//c_null_char, 'r'//c_null_char)
   if (.not. c_associated(f)) then
      call capture_stderr('figure capture: cannot read '//path//achar(10))
      return
   endif
   lineno = 0
   do while (c_associated(c_fgets(c_loc(line), LINE_CAP, f)))
      lineno = lineno + 1
      n = 0
      do while (n < LINE_CAP)
         if (line(n + 1) == c_null_char) exit
         n = n + 1
      enddo
      allocate(character(len=n) :: l)
      do k = 1, n
         l(k:k) = line(k)
      enddo
      c = index(l, '#')
      if (c > 0) then
         if (verify(l(1:c - 1), ' ') == 0) then ! a comment: '#' after spaces only
            deallocate(l)
            cycle
         endif
      endif
      do while (n > 0) ! the line feed and carriage returns at its end taken off
         if (l(n:n) /= achar(10) .and. l(n:n) /= achar(13)) exit
         n = n - 1
      enddo
      if (verify(l(1:n), ' '//achar(9)) == 0) then
         deallocate(l)
         cycle
      endif
      do k = 1, n
         lb(k) = l(k:k)
      enddo
      lb(n + 1) = c_null_char
      call reset_event(e)
      ! "%ld %15s %n"
      p = 1
      ok = scan_long(lb, p, lv)
      if (ok) ok = scan_word(lb, p, 15, what)
      if (.not. ok) then
         call capture_stderr('figure capture: '//path//':'//itoa(int(lineno, int64))// &
                             ': expected <frame> <event>'//achar(10))
         deallocate(l)
         cycle
      endif
      e%frame = lv
      e%what = what
      call skip_space(lb, p)
      ok = .true.
      if (is(e%what, 'move')) then
         ok = .false.
         q = p
         if (scan_float(lb, q, fx)) then
            e%x = fx
            if (scan_float(lb, q, fy)) then
               e%y = fy
               ok = .true.
               if (scan_long(lb, q, lv)) e%n = int32_of(lv)
            endif
         endif
         if (e%n < 1_c_int) e%n = 1_c_int
      elseif (is(e%what, 'down') .or. is(e%what, 'up') .or. is(e%what, 'key')) then
         q = p
         if (scan_word(lb, q, 1023, word)) then
            e%arg = word
            call skip_space(lb, q)
            if (is(e%what, 'key')) then
               if (scan_word(lb, q, 7, state)) e%what = 'key-'//state
               ok = in_key_code(e%arg) /= ImGuiKey_None
            endif
         else
            ok = .not. is(e%what, 'key')
         endif
      elseif (is(e%what, 'wheel')) then
         ok = .false.
         q = p
         if (scan_float(lb, q, fx)) then
            e%x = fx
            if (scan_float(lb, q, fy)) then
               e%y = fy
               ok = .true.
            endif
         endif
      elseif (is(e%what, 'text')) then
         k = index(l(1:n), 'text') ! the rest typed: after one character
         if (n > k - 1 + 5) then
            e%arg = l(k + 5:n)
         else
            e%arg = ''
         endif
      elseif (is(e%what, 'drop')) then
         ok = .false.
         q = p
         if (scan_float(lb, q, fx)) then
            e%x = fx
            if (scan_float(lb, q, fy)) then
               e%y = fy
               call skip_space(lb, q)
               ok = lb(q) /= c_null_char
               if (ok) e%arg = l(q:n)
            endif
         endif
      elseif (is(e%what, 'close') .or. is(e%what, 'wait')) then
         ok = .true.
      else
         ok = .false.
      endif
      if (.not. ok) then
         call capture_stderr('figure capture: '//path//':'//itoa(int(lineno, int64))//': bad event "'//l(1:n)//'"'// &
                             achar(10))
         deallocate(l)
         cycle
      endif
      call push_event(e)
      deallocate(l)
   enddo
   r = c_fclose(f)
   call sort_events()
   endsubroutine read_input

   recursive subroutine reset_event(e)
   !< A fresh `capture_event_t`.
   type(event_t), intent(inout) :: e !< Event.

   e%frame = 0_c_long
   e%what = ''
   e%x = 0.0_c_float
   e%y = 0.0_c_float
   e%n = 1_c_int
   e%arg = ''
   endsubroutine reset_event

   recursive subroutine push_event(e)
   !< An event at the end of the script's.
   type(event_t), intent(in)  :: e        !< Event.
   type(event_t), allocatable :: grown(:) !< A larger list.
   integer                    :: k        !< Event.

   if (.not. allocated(ev)) allocate(ev(16))
   if (nev == size(ev)) then
      allocate(grown(2 * size(ev)))
      do k = 1, nev
         call move_event(ev(k), grown(k))
      enddo
      call move_alloc(grown, ev)
   endif
   nev = nev + 1
   ev(nev)%frame = e%frame
   ev(nev)%what = e%what
   ev(nev)%x = e%x
   ev(nev)%y = e%y
   ev(nev)%n = e%n
   ev(nev)%arg = e%arg
   endsubroutine push_event

   recursive subroutine move_event(a, b)
   !< Event `a` moved into `b`.
   type(event_t), intent(inout) :: a !< Source.
   type(event_t), intent(inout) :: b !< Destination.

   b%frame = a%frame
   b%x = a%x
   b%y = a%y
   b%n = a%n
   if (allocated(b%what)) deallocate(b%what)
   if (allocated(b%arg)) deallocate(b%arg)
   if (allocated(a%what)) then ! not move_alloc: nvfortran loses the length (#21)
      b%what = a%what
      deallocate(a%what)
   elseif (allocated(b%what)) then
      deallocate(b%what)
   endif
   if (allocated(a%arg)) then ! not move_alloc: nvfortran loses the length (#21)
      b%arg = a%arg
      deallocate(a%arg)
   elseif (allocated(b%arg)) then
      deallocate(b%arg)
   endif
   endsubroutine move_event

   recursive subroutine sort_events()
   !< `std::stable_sort` by frame (an insertion sort: stable).
   type(event_t) :: t    !< The event placed.
   integer       :: i, j !< Events.

   do i = 2, nev
      if (ev(i)%frame >= ev(i - 1)%frame) cycle
      call move_event(ev(i), t)
      j = i - 1
      do while (j >= 1)
         if (ev(j)%frame <= t%frame) exit
         call move_event(ev(j), ev(j + 1))
         j = j - 1
      enddo
      call move_event(t, ev(j + 1))
   enddo
   endsubroutine sort_events

   ! ---- private: the frames ----------------------------------------------------------------------------------------
   recursive subroutine capture_hold()
   !< `capture_hold`: a hold begins: the thread waits, drawing nothing, until no task runs and no process is alive or
   !< still has output to be read, at most 600 s.
   integer(c_int) :: tasks, procs !< Busy.

   hold = .true.
   idle = 0_c_int
   hold_t0 = SDL_GetTicksNS()
   do
      tasks = tasks_busy()
      procs = 0_c_int
      if (tasks <= 0_c_int) procs = processes_busy(0_c_int)
      if (tasks <= 0_c_int .and. procs <= 0_c_int) exit
      if (SDL_GetTicksNS() - hold_t0 > HOLD_LIMIT) exit
      call SDL_Delay(1_c_int)
   enddo
   endsubroutine capture_hold

   recursive subroutine apply_input()
   !< `capture_apply_input`: the scripted input of the current frame (before NewFrame); a wait holds the next frames,
   !< the events after it applied on the first frame after the hold.

   if (glide > 0_c_int) then
      px = px + (gx - px) / real(glide, c_float)
      py = py + (gy - py) / real(glide, c_float)
      glide = glide - 1_c_int
      call core_io_add_mouse_pos(px, py)
   endif
   do while (next <= nev)
      if (ev(next)%frame > frame) exit
      associate(e => ev(next))
         if (is(e%what, 'wait')) then ! after events of its frame: the next frames are held (capture_frame_input)
            call capture_hold()
            next = next + 1
            return
         endif
         if (is(e%what, 'move')) then
            gx = e%x
            gy = e%y
            glide = e%n
            px = px + (gx - px) / real(glide, c_float)
            py = py + (gy - py) / real(glide, c_float)
            glide = glide - 1_c_int
            call core_io_add_mouse_pos(px, py)
         elseif (is(e%what, 'down') .or. is(e%what, 'up')) then
            call core_io_add_mouse_button(button_of(e%arg), is(e%what, 'down'))
         elseif (is(e%what, 'wheel')) then
            call core_io_add_wheel(e%x, e%y)
         elseif (is(e%what, 'text')) then
            call core_io_add_chars(e%arg)
         elseif (is(e%what, 'key')) then
            call core_io_add_key(in_key_code(e%arg), .true.)
            call core_io_add_key(in_key_code(e%arg), .false.)
         elseif (is(e%what, 'key-down') .or. is(e%what, 'key-up')) then
            call core_io_add_key(in_key_code(e%arg), is(e%what, 'key-down'))
         elseif (is(e%what, 'drop')) then
            call in_drop_path(e%arg, e%x, e%y)
         elseif (is(e%what, 'close')) then ! the window's close button: a request with confirm_quit, else the end
            call hub_quit_click()
         endif
      endassociate
      next = next + 1
   enddo
   endsubroutine apply_input

   recursive subroutine write_atlas()
   !< `capture_write_atlas`: the font atlas as the frame just written was drawn with it, each page's coverage (alpha)
   !< as a binary PGM, `<prefix>NNNNN-atlasK.pgm`.
   integer(int32)                         :: k, m   !< Page, pages written.
   type(c_ptr)                            :: pixels !< A page's pixels.
   integer(c_int)                         :: w, h, ch !< Its size, channels.
   integer(int8), pointer                 :: px4(:) !< Its RGBA bytes.
   integer(int8), allocatable, target     :: a(:)   !< Its alpha.
   character(len=:), allocatable          :: path   !< The file.
   type(c_ptr)                            :: f      !< The file.
   integer(c_size_t)                      :: n, i, kk !< Pixels, pixel, items written.
   integer(c_int)                         :: r      !< fclose's.

   m = 0_int32
   do k = 1_int32, core_texture_pages()
      if (.not. core_texture_page(k, pixels, w, h, ch)) cycle
      path = prefix//zero5(written)//'-atlas'//itoa(int(m, int64))//'.pgm'
      m = m + 1_int32
      f = c_fopen(path//c_null_char, 'wb'//c_null_char)
      if (.not. c_associated(f)) then
         call capture_stderr('figure capture: cannot write '//path//achar(10))
         cycle
      endif
      call fwrite_text(f, 'P5'//achar(10)//itoa(int(w, int64))//' '//itoa(int(h, int64))//achar(10)//'255'//achar(10))
      n = int(w, c_size_t) * int(h, c_size_t)
      if (ch == 1_c_int) then
         kk = c_fwrite(pixels, 1_c_size_t, n, f)
      else ! RGBA32: the alpha channel holds the glyphs' coverage
         call c_f_pointer(pixels, px4, [4_c_size_t * n])
         allocate(a(n))
         do i = 1_c_size_t, n
            a(i) = px4(4_c_size_t * i)
         enddo
         kk = c_fwrite(c_loc(a), 1_c_size_t, n, f)
         deallocate(a)
      endif
      r = c_fclose(f)
   enddo
   endsubroutine write_atlas

   recursive subroutine fwrite_text(f, text)
   !< `text` written to the file `f` (C's fwrite).
   type(c_ptr),      intent(in)        :: f       !< `FILE*`.
   character(len=*), intent(in)        :: text    !< Bytes.
   character(kind=c_char), allocatable, target :: b(:) !< Them, as an array.
   integer(c_size_t)                   :: k       !< Items written.
   integer                             :: i       !< Byte.

   allocate(b(len(text)))
   do i = 1, len(text)
      b(i) = text(i:i)
   enddo
   k = c_fwrite(c_loc(b), 1_c_size_t, int(len(text), c_size_t), f)
   endsubroutine fwrite_text

   ! ---- private: sscanf's pieces ---------------------------------------------------------------------------------------
   recursive function scan_long(lb, p, v) result(ok)
   !< `%ld` (and `%d`'s reading) at `p`: blanks skipped, a number read by strtol; `p` past it. False: no number.
   character(kind=c_char), target, intent(in)    :: lb(:) !< The line, NUL-terminated.
   integer,                        intent(inout) :: p     !< Position.
   integer(c_long),                intent(out)   :: v     !< Value.
   logical                                       :: ok    !< Read.
   type(c_ptr), target                           :: endp  !< Where it ends.
   integer(c_intptr_t)                           :: adv   !< Bytes read.

   v = c_strtol(c_loc(lb(p)), c_loc(endp), 10_c_int)
   adv = transfer(endp, adv) - transfer(c_loc(lb(p)), adv)
   ok = adv > 0_c_intptr_t
   if (ok) p = p + int(adv)
   endfunction scan_long

   recursive function scan_float(lb, p, v) result(ok)
   !< `%f` at `p`: blanks skipped, a number read by strtof; `p` past it. False: no number.
   character(kind=c_char), target, intent(in)    :: lb(:) !< The line, NUL-terminated.
   integer,                        intent(inout) :: p     !< Position.
   real(c_float),                  intent(out)   :: v     !< Value.
   logical                                       :: ok    !< Read.
   type(c_ptr), target                           :: endp  !< Where it ends.
   integer(c_intptr_t)                           :: adv   !< Bytes read.

   v = c_strtof(c_loc(lb(p)), c_loc(endp))
   adv = transfer(endp, adv) - transfer(c_loc(lb(p)), adv)
   ok = adv > 0_c_intptr_t
   if (ok) p = p + int(adv)
   endfunction scan_float

   recursive function scan_word(lb, p, width, word) result(ok)
   !< `%<width>s` at `p`: blanks skipped, then at most `width` characters that are not blank; `p` past them. False:
   !< the line ends first.
   character(kind=c_char),        intent(in)    :: lb(:) !< The line, NUL-terminated.
   integer,                       intent(inout) :: p     !< Position.
   integer,                       intent(in)    :: width !< Characters at most.
   character(len=:), allocatable, intent(out)   :: word  !< The word.
   logical                                      :: ok    !< Read.
   integer                                      :: q     !< Its end.
   integer                                      :: k     !< Character.

   call skip_space(lb, p)
   ok = lb(p) /= c_null_char
   if (.not. ok) then
      word = ''
      return
   endif
   q = p
   do while (lb(q) /= c_null_char .and. (.not. is_space(lb(q))) .and. q - p < width)
      q = q + 1
   enddo
   allocate(character(len=q - p) :: word)
   do k = p, q - 1
      word(k - p + 1:k - p + 1) = lb(k)
   enddo
   p = q
   endfunction scan_word

   recursive subroutine skip_space(lb, p)
   !< A format's blank: any blanks (isspace) skipped.
   character(kind=c_char), intent(in)    :: lb(:) !< The line, NUL-terminated.
   integer,                intent(inout) :: p     !< Position.

   do while (is_space(lb(p)))
      p = p + 1
   enddo
   endsubroutine skip_space

   pure recursive function is_space(c) result(yes)
   !< C's isspace in the C locale: space, tab, line feed, vertical tab, form feed, carriage return.
   character(kind=c_char), intent(in) :: c   !< Character.
   logical                            :: yes !< Blank.

   yes = c == ' ' .or. (iachar(c) >= 9 .and. iachar(c) <= 13)
   endfunction is_space

   pure recursive function is(s, word) result(yes)
   !< `s` is `word` exactly (no blank padding).
   character(len=*), intent(in) :: s    !< Text.
   character(len=*), intent(in) :: word !< Word.
   logical                      :: yes  !< Equal.

   yes = len(s) == len(word)
   if (yes) yes = s == word
   endfunction is

   pure recursive function button_of(name) result(b)
   !< `capture_button`: right 1, middle 2, else left 0.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: b    !< Button.

   b = 0_c_int
   if (is(name, 'right')) b = 1_c_int
   if (is(name, 'middle')) b = 2_c_int
   endfunction button_of

   pure recursive function int32_of(v) result(i)
   !< `%d`'s store of a long read: its low 32 bits.
   integer(c_long), intent(in) :: v !< Value.
   integer(c_int)              :: i !< As an int.

   i = transfer(int(iand(int(v, int64), int(z'FFFFFFFF', int64)), int32), i)
   if (int(v, int64) >= -2147483648_int64 .and. int(v, int64) <= 2147483647_int64) i = int(v, c_int)
   endfunction int32_of

   recursive function from_c(p) result(s)
   !< A NUL-terminated C string as Fortran text.
   type(c_ptr), intent(in)             :: p   !< C string.
   character(len=:), allocatable       :: s   !< Text.
   character(kind=c_char), pointer     :: c(:) !< Its bytes.
   integer(c_size_t)                   :: n   !< Its length.
   integer(c_size_t)                   :: k   !< Byte.

   n = c_strlen(p)
   allocate(character(len=n) :: s)
   if (n == 0_c_size_t) return
   call c_f_pointer(p, c, [n])
   do k = 1_c_size_t, n
      s(k:k) = c(k)
   enddo
   endfunction from_c

   pure recursive function itoa(n) result(s)
   !< `%d`, `%ld`.
   integer(int64), intent(in)    :: n   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=24)             :: buf !< Digits.

   write(buf, '(I0)') n
   s = trim(buf)
   endfunction itoa

   pure recursive function zero5(n) result(s)
   !< `%05ld` of a count (at least 5 digits, zeros first).
   integer(c_long), intent(in)   :: n   !< Value (not negative).
   character(len=:), allocatable :: s   !< Text.
   character(len=24)             :: buf !< Digits.

   write(buf, '(I0.5)') int(n, int64)
   s = trim(buf)
   endfunction zero5
endmodule figure_hub_capture
