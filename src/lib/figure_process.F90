!< figure_process, programs started from the program (process_object) and a view of their output (log_view_object).
module figure_process
!< figure_process, programs started from the program (process_object) and a view of their output (log_view_object).
!<
!< A process runs in one of two modes.
!<
!< - **Captured** (the default): its standard output, and its standard error with `merge_stderr` (the default), are
!<   piped to the program. A native reader thread drains the pipe as the child writes and wakes the frame loop, so a
!<   child printing megabytes never blocks while the program is busy or its loop sleeps. `p%poll(lines)` gives the
!<   complete lines since the last poll. The child is killed when the object ends, at `app%destroy`, and when the
!<   program exits.
!< - **Detached** (`detached=.true.`, with `log_file`): its output goes to the file, and the child survives the
!<   program. `p%poll(lines)` follows the file.
!<
!< The arguments are passed as an array, without a shell: `['sh', '-c', 'a | b']` when a pipeline is wanted.
use figure_os_process, only : os_process_release_m => os_process_release
use, intrinsic :: iso_c_binding, only : c_char, c_float, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int32, int64, real64

implicit none
private
public :: process_object, log_view_object

type :: process_object
   !< A program started from the program: `p%start(args)`, then `p%poll(lines)` every frame while `p%running()`.
   !< Not to be copied: the copy would own the same child.
   integer(c_int), private :: id = 0_c_int     !< Native handle (0: none).
   logical,        private :: paced = .false. !< In a capture, output found before its end: one line a poll.
   contains
      procedure, pass(self) :: start => pp_process_start !< Start a program.
      procedure, pass(self) :: poll => pp_process_poll !< The complete lines since the last poll.
      procedure, pass(self) :: running => pp_process_running !< It runs (or output is still to be read).
      procedure, pass(self) :: exit_code => pp_process_exit_code !< Its exit code (captured, ended).
      procedure, pass(self) :: killed => pp_process_killed !< It ended after `kill`.
      procedure, pass(self) :: pid => pp_process_pid !< Its process id.
      procedure, pass(self) :: kill => pp_process_kill !< Ask it to end.
      final                 :: process_final
endtype process_object

type :: log_line_object
   !< One line of a log view.
   character(len=:), allocatable :: text !< The line.
endtype log_line_object

type :: log_view_object
   !< Lines of text kept in a ring buffer (`set_cap`, default 10000 lines: the oldest go first) and drawn in a region
   !< of their own, only those in view. The view follows the end while it is scrolled to the bottom; a click chooses a
   !< line, shift+click extends the choice, ctrl+c (cmd+c on macOS) or the right-click menu copies it.
   type(log_line_object), allocatable, private :: ring(:)              !< The lines, from position `head`.
   integer(int32),                     private :: cap = 10000_int32    !< Lines kept at most.
   integer(int32),                     private :: head = 1_int32       !< Position of the oldest line in `ring`.
   integer(int32),                     private :: n = 0_int32          !< Lines kept.
   integer(int64),                     private :: total = 0_int64      !< Lines ever added (the newest's number).
   integer(int64),                     private :: sel(2) = 0_int64     !< First and last chosen line (numbers; 0: none).
   logical,                            private :: follow = .true.      !< The view follows the end.
   integer(int32),                     private :: view(2) = [1, 0]     !< Kept lines in view on the last draw.
   contains
      procedure, pass(self), private :: add_line => pp_add_line
      procedure, pass(self), private :: add_lines => pp_add_lines
      generic                        :: add => add_line, add_lines     !< Add one line or several.
      procedure, pass(self) :: clear => pp_log_clear !< Remove every line.
      procedure, pass(self) :: set_cap => pp_log_set_cap !< The number of lines kept.
      procedure, pass(self) :: count => pp_log_count !< Lines kept.
      procedure, pass(self) :: line => pp_log_line !< A kept line.
      procedure, pass(self) :: draw => pp_log_draw !< Draw the view.
      procedure, pass(self) :: following => pp_log_following !< The view follows the end.
      procedure, pass(self) :: in_view => pp_log_in_view !< The lines in view on the last draw.
      procedure, pass(self) :: copy => pp_log_copy !< The chosen lines, joined by newlines.
endtype log_view_object

interface
   module subroutine pp_process_start(self, args, cwd, env, merge_stderr, detached, log_file, stat)
   !< Start the program `args(1)` with the arguments `args(2:)` (each trimmed of trailing blanks; no shell). `cwd`: its
   !< working directory (default: the program's). `env`: `NAME=value` entries added to (or replacing in) the program's
   !< environment. `merge_stderr` (default true): standard error goes with standard output (false: captured, it goes
   !< to the program's own standard error; detached, it is discarded). `detached` (default false) needs `log_file`,
   !< which is created or truncated. Statuses: `FIG_ERR_STATE` while this object's previous process still runs,
   !< `FIG_ERR_ARGUMENT` for an empty `args`, an entry of `env` without `=`, `detached` without `log_file` (or
   !< `log_file` without `detached`), `FIG_ERR_FAILED` when the program cannot be started (not found, not executable)
   !< or the log file cannot be written. The same in every mode (in remote mode the program runs on the server).
   class(process_object), intent(inout)         :: self         !< Process.
   character(len=*),      intent(in)            :: args(:)      !< Program and arguments.
   character(len=*),      intent(in),  optional :: cwd          !< Working directory.
   character(len=*),      intent(in),  optional :: env(:)       !< `NAME=value` entries.
   logical,               intent(in),  optional :: merge_stderr !< Standard error with the output (default true).
   logical,               intent(in),  optional :: detached     !< Detached (default false).
   character(len=*),      intent(in),  optional :: log_file     !< Detached: the file of its output.
   integer(int32),        intent(out), optional :: stat         !< Status.
   endsubroutine pp_process_start

   module subroutine pp_process_poll(self, lines, stat)
   !< The complete lines printed since the last poll, oldest first, without their newline (a carriage return is
   !< dropped); a last line without a newline is kept until it is completed, or given once the process has ended.
   !< During a capture (FIGURE_CAPTURE), once a poll has found output of a captured process that has not exited, each
   !< poll gives one line at most, the oldest, to the end of its output: the frames of a recording show the output line
   !< by line in the same order whatever the speed of the machine and of the process (what each frame draws, and so
   !< the order the glyphs are baked into the font atlas, does not depend on how many lines arrived between two
   !< frames). A process whose output is first found after it exited (a script's `wait`) gives it all at once, as
   !< outside a capture.
   !< `lines` has no element when there is nothing new; its length is the longest line's (shorter ones are padded with
   !< blanks: `trim` them). Detached: the lines appended to `log_file`. Status: `FIG_ERR_STATE` before `start`.
   class(process_object),         intent(inout)         :: self     !< Process.
   character(len=:), allocatable, intent(out)           :: lines(:) !< The new lines.
   integer(int32),                intent(out), optional :: stat     !< Status.
   endsubroutine pp_process_poll

   module function pp_process_running(self) result(running)
   !< True while the process runs; a captured one counts as running until its output has all been read by FIGURE
   !< (then a last `poll` gives the rest; during a capture, once paced as `poll` says, until every line has been
   !< polled). False before `start`.
   class(process_object), intent(in) :: self    !< Process.
   logical                           :: running !< It runs.
   endfunction pp_process_running

   module function pp_process_exit_code(self, stat) result(code)
   !< The exit code of a captured process that has ended (after a kill: the negative signal number on POSIX, 1 on
   !< Windows). `FIG_ERR_STATE` (and -1) before `start`, while it runs, and for a detached process (its exit code is
   !< not known: the program's own log tells how it ended).
   class(process_object), intent(in)            :: self   !< Process.
   integer(int32),        intent(out), optional :: stat   !< Status.
   integer(int32)                               :: code   !< Exit code.
   endfunction pp_process_exit_code

   module function pp_process_killed(self) result(killed)
   !< True when the process ended after `kill` (false before `start`, while it runs, or when it ended by itself
   !< before the kill).
   class(process_object), intent(in) :: self   !< Process.
   logical                           :: killed !< It was killed.
   endfunction pp_process_killed

   module function pp_process_pid(self) result(pid)
   !< The process id given by the system (0 before `start`).
   class(process_object), intent(in) :: self !< Process.
   integer(int64)                    :: pid  !< Process id.
   endfunction pp_process_pid

   module subroutine pp_process_kill(self, force, stat)
   !< Ask the process to end: SIGTERM on POSIX (with `force`, SIGKILL); on Windows a close request to its windows (a
   !< program may ignore it: use `force`, TerminateProcess), and a program without windows is ended at once
   !< (TerminateProcess: not a console break, which would reach every program of the console). Only the started program
   !< is stopped, not the programs it started itself. An ended process: nothing happens. `FIG_ERR_STATE` before `start`,
   !< `FIG_ERR_FAILED` when the system refuses.
   class(process_object), intent(inout)         :: self  !< Process.
   logical,               intent(in),  optional :: force !< At once (default false).
   integer(int32),        intent(out), optional :: stat  !< Status.
   endsubroutine pp_process_kill

   module subroutine pp_add_line(self, line)
   !< Add a line (trailing blanks removed); with the buffer full, the oldest line goes.
   class(log_view_object), intent(inout) :: self !< Log.
   character(len=*),       intent(in)    :: line !< Line.
   endsubroutine pp_add_line

   module subroutine pp_add_lines(self, lines)
   !< Add lines, oldest first (as `p%poll` gives them).
   class(log_view_object), intent(inout) :: self     !< Log.
   character(len=*),       intent(in)    :: lines(:) !< Lines.
   endsubroutine pp_add_lines

   module subroutine pp_log_clear(self)
   !< Remove every line (and the choice); the cap stays.
   class(log_view_object), intent(inout) :: self !< Log.
   endsubroutine pp_log_clear

   module subroutine pp_log_set_cap(self, cap, stat)
   !< Keep at most `cap` lines (at least 1): the newest stay. Status: `FIG_ERR_ARGUMENT` for `cap` < 1.
   class(log_view_object), intent(inout)         :: self   !< Log.
   integer(int32),         intent(in)            :: cap    !< Lines kept at most.
   integer(int32),         intent(out), optional :: stat   !< Status.
   endsubroutine pp_log_set_cap

   module pure function pp_log_count(self) result(n)
   !< The number of lines kept.
   class(log_view_object), intent(in) :: self !< Log.
   integer(int32)                     :: n    !< Lines.
   endfunction pp_log_count

   module pure function pp_log_line(self, i) result(text)
   !< Kept line `i`, from 1 (the oldest kept) to `count()`; '' out of range.
   class(log_view_object), intent(in) :: self !< Log.
   integer(int32),         intent(in) :: i    !< Line.
   character(len=:), allocatable      :: text !< Its text.
   endfunction pp_log_line

   module pure function pp_log_following(self) result(follow)
   !< True while the view follows the end (it was scrolled to the bottom on the last draw): new lines scroll it.
   class(log_view_object), intent(in) :: self   !< Log.
   logical                            :: follow !< It follows.
   endfunction pp_log_following

   module pure subroutine pp_log_in_view(self, first, last)
   !< The kept lines drawn on the last `draw` (`last` < `first` when none).
   class(log_view_object), intent(in)  :: self  !< Log.
   integer(int32),         intent(out) :: first !< First line in view.
   integer(int32),         intent(out) :: last  !< Last line in view.
   endsubroutine pp_log_in_view

   module function pp_log_copy(self, all) result(text)
   !< The chosen lines (with `all`, every kept line), joined by newlines; '' when none is chosen.
   class(log_view_object), intent(in)           :: self !< Log.
   logical,                intent(in), optional :: all  !< Every line.
   character(len=:), allocatable                :: text !< Text.
   endfunction pp_log_copy

   module recursive subroutine pp_log_draw(self, id, height)
   !< Draw the lines in a region of their own (`id`, not shown) as wide as the space left and `height` [pixels] high
   !< (absent or 0: the rest of the window; negative: leave that much below). Only the lines in view are drawn. The
   !< view follows the end while it is scrolled to the bottom; scrolled up, it stays where it is.
   class(log_view_object), intent(inout)        :: self    !< Log.
   character(len=*),       intent(in)           :: id      !< Id of the region.
   real(real64),           intent(in), optional :: height  !< Height [pixels].
   endsubroutine pp_log_draw
endinterface

contains

   subroutine process_final(self)
   !< The object ends: a captured process still running is killed; a detached one goes on.
   type(process_object), intent(inout) :: self !< Process.

   if (self%id /= 0_c_int) call os_process_release_m(self%id)
   self%id = 0_c_int
   endsubroutine process_final
endmodule figure_process
