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

implicit none
private
public :: capture_setup, capture_reset, capture_on, capture_count_reached, capture_frame_input, capture_due
public :: capture_write, capture_frame_drawn, capture_held
public :: capture_getenv, capture_stderr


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
character(len=:), allocatable, save :: prefix                  !< FIGURE_CAPTURE.
integer(c_long),               save :: frame = 0_c_long        !< Frames drawn.
integer(c_long),               save :: written = 0_c_long      !< Frames written.

interface
   module recursive subroutine capture_setup()
   !< `capture_setup` (the loop's init): the state fresh, then FIGURE_CAPTURE* read; the script read when one is named.
   endsubroutine capture_setup

   module recursive subroutine capture_reset()
   !< `cap = capture_t{}`: no capture, nothing scripted.
   endsubroutine capture_reset

   module recursive function capture_on() result(yes)
   !< `cap.on`: a capture runs (off again after a frame's file could not be written).
   logical :: yes !< Running.
   endfunction capture_on

   module recursive function capture_held() result(yes)
   !< `cap.held`: this frame is held by a wait.
   logical :: yes !< Held.
   endfunction capture_held

   module recursive function capture_count_reached() result(yes)
   !< The begin's test: enough frames written (FIGURE_CAPTURE_FRAMES): the loop ends.
   logical :: yes !< Reached.
   endfunction capture_count_reached

   module recursive function capture_due() result(yes)
   !< This frame is written: a capture runs, the frame is not held, not skipped and not past the frames asked.
   logical :: yes !< Written.
   endfunction capture_due

   module recursive subroutine capture_frame_drawn()
   !< A frame drawn (`++cap.frame`, a held one not counted).
   endsubroutine capture_frame_drawn

   module recursive subroutine capture_frame_input()
   !< `capture_frame_input`: a captured frame's clock and input: the fixed frame time, the script's events, Dear ImGui's
   !< cursor drawn with a script. A wait first at its frame holds this frame too; a held frame has a frame time of
   !< 10 us and no scripted input, and lets the work's threads have the processor for a millisecond.
   endsubroutine capture_frame_input

   module recursive subroutine capture_write(rgb, w, h)
   !< `capture_write`: the frame (RGB, rows from the top) as the next binary PPM, and the atlas with it when it is
   !< FIGURE_CAPTURE_ATLAS's frame. A file that cannot be written ends the capture.
   integer(int8), target, intent(in) :: rgb(*) !< Pixels: 3 * w * h bytes.
   integer(c_int),        intent(in) :: w      !< Width [pixels].
   integer(c_int),        intent(in) :: h      !< Height [pixels].
   endsubroutine capture_write

   module recursive function capture_getenv(name, value) result(set)
   !< An environment variable read by C's `getenv` (as the C++ reads it): `set` false when it is not set.
   character(len=*),              intent(in)  :: name  !< Name.
   character(len=:), allocatable, intent(out) :: value !< Its value ('' when not set).
   logical                                    :: set   !< Set.
   endfunction capture_getenv

   module recursive subroutine capture_stderr(text)
   !< `text` written on standard error (descriptor 2) by C's `write`, until all of it is written or it fails.
   character(len=*), intent(in) :: text !< Bytes.
   endsubroutine capture_stderr
endinterface
endmodule figure_hub_capture
