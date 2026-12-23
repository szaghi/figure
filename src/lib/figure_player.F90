!< figure_player, a player for snapshots: previous, play, next, a slider, a speed and a loop mode.
module figure_player
!< figure_player, a player for snapshots: previous, play, next, a slider, a speed and a loop mode.
!<
!< A program that has saved solutions (snapshots 1 to N of a run, frames of an animation) keeps a `player_object` and
!< draws it with `ig_player` every frame; the player says which snapshot to show (`%index`) and is true on the frame it
!< changed it. While it plays it advances on the frame clock (Dear ImGui's time, which headless frames advance by 1/60 s
!< each) and asks for frames, so lazy redraw does not stop it. The player is made of the public widgets of FIGURE
!< (buttons, a slider, a context menu with a number field and radio buttons, inside a group and an id scope), so the
!< scope record of the frame sees it balanced. widgets.md, "Players".
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite
use, intrinsic :: iso_fortran_env, only : int32, int64, real64

implicit none
private
public :: player_object, ig_player


type :: player_object
   !< The state of a player of `count` snapshots, drawn by `ig_player`: a plain value the program keeps (one per
   !< player) and may set at any time, as the player does when the user acts on it. `index` is the snapshot shown, 1 to
   !< `count`; `playing` true while it advances by itself, `speed` snapshots per second; `mode` what it does at the
   !< last snapshot: `'once'` stops there, `'loop'` goes on from the first, `'bounce'` turns back (and again at the
   !< first). Usable before `init*` and from a task (it draws nothing).
   integer(int32)   :: index = 1_int32       !< The snapshot shown, 1 to `count`.
   integer(int32)   :: count = 1_int32       !< Snapshots, >= 1.
   logical          :: playing = .false.     !< Advancing by itself.
   real(real64)     :: speed = 10.0_real64   !< Snapshots per second while playing, > 0 [1/s].
   character(len=6) :: mode = 'loop'         !< 'once', 'loop' or 'bounce'.
   integer(int32), private :: direction = 1_int32    !< Bounce: +1 forwards, -1 backwards.
   real(real64),   private :: phase = 0.0_real64     !< Snapshots due and not yet stepped (a fraction of one).
   real(real64),   private :: t_last = 0.0_real64    !< Frame clock at the last frame drawn [s].
   integer(int32), private :: frame_last = -1_int32  !< Dear ImGui's frame number at the last frame drawn.
   logical,        private :: was_playing = .false.  !< `playing` at the end of the last frame drawn.
endtype player_object

interface
   module recursive function ig_player(id, player, labels, stat) result(changed)
   !< A player for `player%count` snapshots, on one line: previous, play/pause, next, and a slider over the snapshots
   !< that shows `labels(player%index)` (default: `index / count`). True on the frame the player changed
   !< `player%index`: a button, the slider, or the time while it plays; the program then shows that snapshot.
   !< Previous and next step one snapshot and stop the playing (in mode `'loop'` they wrap around, in the others they
   !< stop at the ends); a drag of the slider stops it too; play at the last snapshot in mode `'once'` starts again from
   !< the first. A right click on the player opens its menu: the speed (snapshots per second, typed; a value <= 0 is
   !< not taken) and the mode (`'once'`, `'loop'`, `'bounce'`).
   !<
   !< Time: while `player%playing`, `player%speed` snapshots per second of the frame clock (Dear ImGui's time: the
   !< display's frame times in a window, 1/60 s per frame headless, the time between frames in remote mode); a frame
   !< that takes longer steps more snapshots at once. The clock runs on the frames the player is drawn: hidden (a closed
   !< tab), it pauses. While playing, it asks for 1 more frame on each frame (`app%request_frames`), so a lazy loop
   !< keeps drawing. Its width is the current item width (`ig_set_next_item_width` before it, or
   !< `ig_push_item_width`); it is a group: `ig_last_item` and `ig_item_rect` after it report the whole player. An
   !< `index` outside 1 to `count` is moved to the nearest end (and true is returned).
   !<
   !< Refused, nothing drawn, false and `FIG_ERR_ARGUMENT` in `stat` (or `error stop` without it): `count` < 1, `speed`
   !< <= 0 or not finite, an unknown `mode`, `labels` not of `count` entries. No frame open or a task: false,
   !< `FIG_ERR_STATE`. The same in window, headless and remote mode.
   character(len=*),    intent(in)            :: id        !< Its id, unique in the current id scope.
   type(player_object), intent(inout)         :: player    !< The player's state.
   character(len=*),    intent(in),  optional :: labels(:) !< One label per snapshot (a time, a file name).
   integer(int32),      intent(out), optional :: stat      !< Status.
   logical                                    :: changed   !< `player%index` changed this frame.
   endfunction ig_player
endinterface
endmodule figure_player
