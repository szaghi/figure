!< figure_hub_input, the Fortran path's headless loop's synthetic input: the tests' queue, item actions, test_run, drops.
module figure_hub_input
!< figure_hub_input, the Fortran path's headless loop's synthetic input: the tests' queue, item actions, test_run, drops.
!<
!< szaghi/figure#15 G3, H4 (S3). Path-only, below the seam `figure_hub_loop`, which calls it while the Fortran loop runs
!< (headless mode): native/figure_native.cpp's `st.test_input` and what feeds and drains it, with the C++'s arguments,
!< statuses and messages, word for word:
!<
!< - the queue (`queue_input`, `fig_input_next_frame`, `fig_input_mouse_pos`, `fig_input_mouse_button`,
!<   `fig_input_wheel`, `fig_input_key` with `capture_key`'s "shortcut", `fig_input_text`, `fig_input_drop`), handed to
!<   Dear ImGui at the start of a frame up to the first frame boundary (`apply_test_input`: `in_apply`), with the frames
!<   it asks for; whether it is empty (`st.test_input.empty()`: `in_queue_empty`, a lazy loop waits only then);
!< - actions on the items of the last frame (`fig_item_click`, `fig_item_type`, `fig_menu_click` and its waiting
!<   actions, `resolve_action`, `item_for_input`, `click_events`, `figure_items::split`), through the core's
!<   `core_item_find` (figure_items.cpp's `find`; for a waiting action the thread's last error is kept as it was:
!<   `fig_item_find` sets it even when it answers `FIG_OK`);
!< - the frame driver of a test (`fig_test_run`), its frames and the failure an action left;
!< - drops (`drop_path`, `take_drops`, `fig_dropped`, `fig_dropped_path`), a test's, a capture script's.
!<
!< Main thread only (the loop's); nothing here is reached by a frame with an empty queue but `in_apply`'s first test and
!< `in_take_drops`, which allocate nothing when nothing was dropped. Every procedure is `recursive`.
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32

implicit none
private
public :: in_next_frame, in_mouse_pos, in_mouse_button, in_wheel, in_key, in_text, in_drop
public :: in_item_click, in_item_type, in_menu_click, in_test_run
public :: in_apply, in_take_drops, in_drop_path, in_dropped, in_dropped_path, in_reset, in_queue_empty
public :: in_key_code

! figure_items' state bits (figure_items.h's S_*)

type :: input_t
   !< A synthetic input event (`state_t::input_t`): kind 0 a frame boundary, 1 the pointer's position, 2 a button, 3 the
   !< wheel, 4 a key, 5 text, 6 a path dropped at (x, y), 7 an action waiting for an item (test_menu_click's later
   !< levels: `text` its path, `a` the button, `b` the frames it may still take, `x` > 0 a menu on the way).
   integer(c_int)                :: kind = 0_c_int  !< Kind.
   real(c_float)                 :: x = 0.0_c_float !< Abscissa [pixels], wheel x.
   real(c_float)                 :: y = 0.0_c_float !< Ordinate [pixels], wheel y.
   integer(c_int)                :: a = 0_c_int     !< Button, key.
   integer(c_int)                :: b = 0_c_int     !< Down, frames left.
   character(len=:), allocatable :: text            !< Text, path.
endtype input_t

type :: path_t
   !< A dropped path.
   character(len=:), allocatable :: s !< The path.
endtype path_t


interface
   module recursive function in_queue_empty() result(empty)
   !< The test's queue is empty (`st.test_input.empty()`): a lazy window or remote loop may wait for input.
   logical :: empty !< Empty.
   endfunction in_queue_empty

   module recursive function in_next_frame() result(status)
   !< `fig_input_next_frame`: a frame boundary.
   integer(c_int) :: status !< Status.
   endfunction in_next_frame

   module recursive function in_mouse_pos(x, y) result(status)
   !< `fig_input_mouse_pos`: the pointer at (x, y) [pixels].
   real(c_float), intent(in) :: x      !< Abscissa.
   real(c_float), intent(in) :: y      !< Ordinate.
   integer(c_int)            :: status !< Status.
   endfunction in_mouse_pos

   module recursive function in_mouse_button(button, down) result(status)
   !< `fig_input_mouse_button`: a button pressed (down 1) or released.
   integer(c_int), intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int), intent(in) :: down   !< 1 pressed.
   integer(c_int)             :: status !< Status.
   endfunction in_mouse_button

   module recursive function in_wheel(dx, dy) result(status)
   !< `fig_input_wheel`: the wheel turned.
   real(c_float), intent(in) :: dx     !< Horizontal.
   real(c_float), intent(in) :: dy     !< Vertical.
   integer(c_int)            :: status !< Status.
   endfunction in_wheel

   module recursive function in_key(name, down) result(status)
   !< `fig_input_key`: a key by the names of test_key (and "shortcut"), pressed (down 1) or released.
   character(len=*), intent(in) :: name   !< Key name.
   integer(c_int),   intent(in) :: down   !< 1 pressed.
   integer(c_int)               :: status !< Status.
   endfunction in_key

   module recursive function in_text(text) result(status)
   !< `fig_input_text`: characters typed (UTF-8).
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.
   endfunction in_text

   module recursive function in_drop(path, x, y) result(status)
   !< `fig_input_drop`: a path dropped at (x, y) [pixels].
   character(len=*), intent(in) :: path   !< Path.
   real(c_float),    intent(in) :: x      !< Abscissa.
   real(c_float),    intent(in) :: y      !< Ordinate.
   integer(c_int)               :: status !< Status.
   endfunction in_drop

   module recursive function in_key_code(name) result(key)
   !< `capture_key`: a key by name (`key_by_name`), and "shortcut", the platform's shortcut key: cmd (super) on macOS,
   !< ctrl elsewhere; ImGuiKey_None unknown.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: key  !< ImGuiKey.
   endfunction in_key_code

   module recursive function in_item_click(path, button) result(status)
   !< `fig_item_click`: the item `path` names clicked (a move, a frame resting there, a press, a release).
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int),   intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int)               :: status !< Status.
   endfunction in_item_click

   module recursive function in_item_type(path, text) result(status)
   !< `fig_item_type`: into a field, a click with the shortcut key held, everything selected, the text typed, Enter.
   character(len=*), intent(in) :: path   !< Path.
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.
   endfunction in_item_type

   module recursive function in_menu_click(path) result(status)
   !< `fig_menu_click`: the first item a menu path names clicked now (or, already open, pointed at); each following
   !< level clicked once it appears, over the next frames (a menu opens a frame after its click).
   character(len=*), intent(in)  :: path    !< Path.
   integer(c_int)                :: status  !< Status.
   endfunction in_menu_click

   module recursive function in_test_run(max_frames, more) result(status)
   !< `fig_test_run`: `more` 1 while the interface is not idle (input queued, an action waiting, frames asked for); 0
   !< once idle; past `max_frames` frames of one run: 0, and a failure.
   integer(c_int), intent(in)    :: max_frames !< Frames allowed.
   integer(c_int), intent(out)   :: more       !< 1: one more frame.
   integer(c_int)                :: status     !< Status.
   endfunction in_test_run

   module recursive subroutine in_apply()
   !< `apply_test_input`, at the start of a frame (before NewFrame): the queued events handed to Dear ImGui, up to the
   !< first boundary. Events handed: three frames more at least, as a real event gives; events still queued: one.
   endsubroutine in_apply

   module recursive subroutine in_drop_path(path, x, y)
   !< `drop_path`: a path dropped at (x, y) [pixels] (a test's, a capture script's): the next frame's.
   character(len=*), intent(in) :: path !< Path.
   real(c_float),    intent(in) :: x    !< Abscissa.
   real(c_float),    intent(in) :: y    !< Ordinate.
   endsubroutine in_drop_path

   module recursive subroutine in_take_drops()
   !< `take_drops`, at the start of a frame: the paths dropped since the last frame began are this frame's.
   endsubroutine in_take_drops

   module recursive function in_dropped(count, x, y) result(status)
   !< `fig_dropped`: the paths dropped for this frame, and where.
   integer(c_int), intent(out) :: count  !< Paths.
   real(c_float),  intent(out) :: x      !< Abscissa.
   real(c_float),  intent(out) :: y      !< Ordinate.
   integer(c_int)              :: status !< Status.
   endfunction in_dropped

   module recursive function in_dropped_path(index, buf) result(length)
   !< `fig_dropped_path`: path `index` (from 1) of this frame's into `buf` (what fits); its length (0: none).
   integer(c_int),   intent(in)    :: index  !< Path.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< Its length [bytes].
   endfunction in_dropped_path

   module recursive subroutine in_reset()
   !< The loop's shutdown: the queue, the failure, the frames of test_run and the drops forgotten.
   endsubroutine in_reset
endinterface
endmodule figure_hub_input
