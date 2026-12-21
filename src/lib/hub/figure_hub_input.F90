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
use figure_cimgui_enums, only : ImGuiKey_None, ImGuiMod_Ctrl, ImGuiMod_Super
use figure_core_loop, only : core_context_exists, core_io_add_chars, core_io_add_key, core_io_add_mouse_button, &
                             core_io_add_mouse_pos, core_io_add_wheel, core_io_queued, core_item_find, core_items_record
use figure_hub_leaves, only : hub_error_get, hub_error_set, hub_key_by_name
use figure_hub_state, only : hub_frames_at_least, hub_frames_left
use figure_os_sdl, only : os_fail
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_STATE, FIG_OK

implicit none
private
public :: in_next_frame, in_mouse_pos, in_mouse_button, in_wheel, in_key, in_text, in_drop
public :: in_item_click, in_item_type, in_menu_click, in_test_run
public :: in_apply, in_take_drops, in_drop_path, in_dropped, in_dropped_path, in_reset, in_queue_empty
public :: in_key_code

! figure_items' state bits (figure_items.h's S_*)
integer(c_int), parameter :: S_VISIBLE   = 1_c_int   !< Shown in the last frame.
integer(c_int), parameter :: S_OPENED    = 16_c_int  !< Open (a menu, a tree node).
integer(c_int), parameter :: S_INPUTABLE = 32_c_int  !< Takes typed text.
integer(c_int), parameter :: S_DISABLED  = 64_c_int  !< Disabled.
integer(c_int), parameter :: S_WINDOW    = 128_c_int !< A window.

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

type(input_t), allocatable, save :: q(:)                      !< The queue, oldest first (q(1:nq)).
integer,                    save :: nq = 0                    !< Events queued.
character(len=:), allocatable, save :: failure                !< `test_failure`: an action that could not be done.
integer(c_int),             save :: run_frames = 0_c_int      !< Frames of the current test_run.
type(path_t), allocatable,  save :: drops(:)                  !< `st.drops`: dropped since the last frame began.
integer,                    save :: ndrops = 0                !< How many.
real(c_float),              save :: drop_x = 0.0_c_float      !< Where the last one was dropped.
real(c_float),              save :: drop_y = 0.0_c_float      !< Where the last one was dropped.
type(path_t), allocatable,  save :: dropped(:)                !< `st.dropped`: this frame's.
integer,                    save :: ndropped = 0              !< How many.
real(c_float),              save :: dropped_x = 0.0_c_float   !< Where.
real(c_float),              save :: dropped_y = 0.0_c_float   !< Where.

contains
   ! ---- the queue ------------------------------------------------------------------------------------------------------
   recursive function in_queue_empty() result(empty)
   !< The test's queue is empty (`st.test_input.empty()`): a lazy window or remote loop may wait for input.
   logical :: empty !< Empty.

   empty = nq == 0
   endfunction in_queue_empty

   recursive function in_next_frame() result(status)
   !< `fig_input_next_frame`: a frame boundary.
   integer(c_int) :: status !< Status.
   type(input_t)  :: e      !< Event.

   e%kind = 0_c_int
   status = queue_input(e)
   endfunction in_next_frame

   recursive function in_mouse_pos(x, y) result(status)
   !< `fig_input_mouse_pos`: the pointer at (x, y) [pixels].
   real(c_float), intent(in) :: x      !< Abscissa.
   real(c_float), intent(in) :: y      !< Ordinate.
   integer(c_int)            :: status !< Status.
   type(input_t)             :: e      !< Event.

   e%kind = 1_c_int
   e%x = x
   e%y = y
   status = queue_input(e)
   endfunction in_mouse_pos

   recursive function in_mouse_button(button, down) result(status)
   !< `fig_input_mouse_button`: a button pressed (down 1) or released.
   integer(c_int), intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int), intent(in) :: down   !< 1 pressed.
   integer(c_int)             :: status !< Status.
   type(input_t)              :: e      !< Event.

   if (button < 0_c_int .or. button > 2_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'mouse button: 0 left, 1 right, 2 middle')
      return
   endif
   e%kind = 2_c_int
   e%a = button
   e%b = merge(1_c_int, 0_c_int, down /= 0_c_int)
   status = queue_input(e)
   endfunction in_mouse_button

   recursive function in_wheel(dx, dy) result(status)
   !< `fig_input_wheel`: the wheel turned.
   real(c_float), intent(in) :: dx     !< Horizontal.
   real(c_float), intent(in) :: dy     !< Vertical.
   integer(c_int)            :: status !< Status.
   type(input_t)             :: e      !< Event.

   e%kind = 3_c_int
   e%x = dx
   e%y = dy
   status = queue_input(e)
   endfunction in_wheel

   recursive function in_key(name, down) result(status)
   !< `fig_input_key`: a key by the names of test_key (and "shortcut"), pressed (down 1) or released.
   character(len=*), intent(in) :: name   !< Key name.
   integer(c_int),   intent(in) :: down   !< 1 pressed.
   integer(c_int)               :: status !< Status.
   type(input_t)                :: e      !< Event.
   integer(c_int)               :: k      !< Key.

   if (.not. core_context_exists()) then
      status = os_fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   k = in_key_code(name)
   if (k == ImGuiKey_None) then
      status = os_fail(FIG_ERR_ARGUMENT, 'key: unknown name "'//name//'"')
      return
   endif
   e%kind = 4_c_int
   e%a = k
   e%b = merge(1_c_int, 0_c_int, down /= 0_c_int)
   status = queue_input(e)
   endfunction in_key

   recursive function in_text(text) result(status)
   !< `fig_input_text`: characters typed (UTF-8).
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.
   type(input_t)                :: e      !< Event.

   e%kind = 5_c_int
   e%text = text
   status = queue_input(e)
   endfunction in_text

   recursive function in_drop(path, x, y) result(status)
   !< `fig_input_drop`: a path dropped at (x, y) [pixels].
   character(len=*), intent(in) :: path   !< Path.
   real(c_float),    intent(in) :: x      !< Abscissa.
   real(c_float),    intent(in) :: y      !< Ordinate.
   integer(c_int)               :: status !< Status.
   type(input_t)                :: e      !< Event.

   if (len(path) <= 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_drop: a path is empty')
      return
   endif
   e%kind = 6_c_int
   e%text = path
   e%x = x
   e%y = y
   status = queue_input(e)
   endfunction in_drop

   recursive function in_key_code(name) result(key)
   !< `capture_key`: a key by name (`key_by_name`), and "shortcut", the platform's shortcut key: cmd (super) on macOS,
   !< ctrl elsewhere; ImGuiKey_None unknown.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: key  !< ImGuiKey.

#ifdef __APPLE__
   if (name == 'shortcut' .and. len(name) == 8) then
      key = ImGuiMod_Super
      return
   endif
#else
   if (name == 'shortcut' .and. len(name) == 8) then
      key = ImGuiMod_Ctrl
      return
   endif
#endif
   key = hub_key_by_name(name)
   endfunction in_key_code

   ! ---- actions on items --------------------------------------------------------------------------------------------
   recursive function in_item_click(path, button) result(status)
   !< `fig_item_click`: the item `path` names clicked (a move, a frame resting there, a press, a release).
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int),   intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int)               :: status !< Status.
   real(c_float)                :: rect(6) !< Rectangle, click point.
   integer(c_int)               :: state  !< State bits.
   type(input_t)                :: ev(5)  !< Its events.

   if (button < 0_c_int .or. button > 2_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_item_click: button 0 left, 1 right, 2 middle')
      return
   endif
   status = item_for_input('test_item_click', path, rect, state)
   if (status /= FIG_OK) return
   call click_events(rect(5), rect(6), button, .false., ev)
   call append(ev(1))
   call append(ev(2))
   call append(ev(3))
   call append(ev(4))
   call append(ev(5))
   endfunction in_item_click

   recursive function in_item_type(path, text) result(status)
   !< `fig_item_type`: into a field, a click with the shortcut key held, everything selected, the text typed, Enter.
   character(len=*), intent(in) :: path   !< Path.
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.
   real(c_float)                :: rect(6) !< Rectangle, click point.
   integer(c_int)               :: state  !< State bits.
   type(input_t)                :: ev(5)  !< The click's events.
   type(input_t)                :: t      !< The text.
   character(len=:), allocatable :: full  !< The item's full path.
   integer(c_int)               :: s      !< A key's status.

   status = item_for_input('test_item_type_text', path, rect, state, full)
   if (status /= FIG_OK) return
   if (iand(state, S_INPUTABLE) == 0_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_item_type_text: '''//full//''' takes no typed text (not a text field, '// &
                       'a number field, a slider or a drag)')
      return
   endif
   call click_events(rect(5), rect(6), 0_c_int, .false., ev)
   call append(ev(1))
   call append(ev(2))
   call append(ev(3))
   s = in_key('shortcut', 1_c_int)
   call append(ev(4))
   call append(ev(5))
   s = in_key('shortcut', 0_c_int)
   call append(ev(2))
   s = in_key('shortcut', 1_c_int)
   s = in_key('a', 1_c_int)
   s = in_key('a', 0_c_int)
   s = in_key('shortcut', 0_c_int)
   call append(ev(2))
   t%kind = 5_c_int
   t%text = text
   call append(t)
   call append(ev(2))
   s = in_key('enter', 1_c_int)
   s = in_key('enter', 0_c_int)
   endfunction in_item_type

   recursive function in_menu_click(path) result(status)
   !< `fig_menu_click`: the first item a menu path names clicked now (or, already open, pointed at); each following
   !< level clicked once it appears, over the next frames (a menu opens a frame after its click).
   character(len=*), intent(in)  :: path    !< Path.
   integer(c_int)                :: status  !< Status.
   type(path_t), allocatable     :: segs(:) !< Its segments.
   type(path_t), allocatable     :: pre(:)  !< The prefixes, one a level.
   logical                       :: absolute !< A leading '//'.
   character(len=:), allocatable :: seg     !< A segment, '/' escaped.
   character(len=:), allocatable :: acc     !< The prefix so far.
   character(len=:), allocatable :: full    !< An item's full path.
   character(len=:), allocatable :: msg     !< The last error.
   real(c_float)                 :: rect(6) !< Rectangle, click point.
   integer(c_int)                :: state   !< State bits.
   integer(c_int)                :: found   !< Found.
   integer(c_int)                :: s       !< Status of a find.
   integer                       :: k, i    !< Level, character.
   integer                       :: first   !< The first level that is no window.
   type(input_t)                 :: ev(5)   !< The click's events.
   type(input_t)                 :: a       !< A waiting action.
   logical                       :: last    !< The first level is the last.

   if (.not. core_context_exists()) then
      status = os_fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   call core_items_record(.true.)
   if (.not. split(path, segs, absolute)) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_menu_click: '''//path//''' is not a path: an empty segment')
      return
   endif
   allocate(pre(size(segs)))
   acc = ''
   if (absolute) acc = '//'
   do k = 1, size(segs)
      seg = ''
      do i = 1, len(segs(k)%s)
         if (segs(k)%s(i:i) == '/') then
            seg = seg//'\/'
         else
            seg = seg//segs(k)%s(i:i)
         endif
      enddo
      if (k > 1) then
         acc = acc//'/'//seg
      else
         acc = acc//seg
      endif
      pre(k)%s = acc
   enddo
   first = size(pre) + 1
   state = 0_c_int
   rect = 0.0_c_float
   do k = 1, size(pre)
      s = core_item_find(pre(k)%s, 1_c_int, found, rect, state, full)
      if (s /= FIG_OK) then
         call hub_error_get(msg)
         status = os_fail(s, 'test_menu_click: '//msg)
         return
      endif
      if (iand(state, S_WINDOW) == 0_c_int) then
         first = k
         exit
      endif
   enddo
   if (first == size(pre) + 1) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_menu_click: '''//path//''' names a window, no menu')
      return
   endif
   if (iand(state, S_DISABLED) /= 0_c_int) then
      status = os_fail(FIG_ERR_STATE, 'test_menu_click: '''//full//''' is disabled')
      return
   endif
   if (iand(state, S_VISIBLE) == 0_c_int) then
      status = os_fail(FIG_ERR_STATE, 'test_menu_click: '''//full//''' is not visible in the last frame')
      return
   endif
   last = first == size(pre)
   call click_events(rect(5), rect(6), 0_c_int, (.not. last) .and. iand(state, S_OPENED) /= 0_c_int, ev)
   if ((.not. last) .and. iand(state, S_OPENED) /= 0_c_int) then
      call append(ev(1))
      call append(ev(2))
   else
      do i = 1, 5
         call append(ev(i))
      enddo
   endif
   do k = first + 1, size(pre)
      a%kind = 7_c_int
      a%text = pre(k)%s
      a%a = 0_c_int
      a%b = 20_c_int                                        ! frames it may take to appear
      a%x = merge(1.0_c_float, 0.0_c_float, k < size(pre))  ! a menu on the way: pointed at when already open
      call append(a)
   enddo
   status = FIG_OK
   endfunction in_menu_click

   ! ---- the frame driver -------------------------------------------------------------------------------------------
   recursive function in_test_run(max_frames, more) result(status)
   !< `fig_test_run`: `more` 1 while the interface is not idle (input queued, an action waiting, frames asked for); 0
   !< once idle; past `max_frames` frames of one run: 0, and a failure.
   integer(c_int), intent(in)    :: max_frames !< Frames allowed.
   integer(c_int), intent(out)   :: more       !< 1: one more frame.
   integer(c_int)                :: status     !< Status.
   character(len=:), allocatable :: msg        !< A failure.
   character(len=:), allocatable :: why        !< Why not idle.
   integer                       :: queued     !< Events queued (FIGURE's and Dear ImGui's).
   integer(c_int)                :: requested  !< Frames asked for.
   integer                       :: k          !< Event.

   more = 0_c_int
   if (.not. core_context_exists()) then
      status = os_fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   if (max_frames < 1_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_run: max_frames must be positive')
      return
   endif
   if (has_failure()) then
      msg = failure
      failure = ''
      run_frames = 0_c_int
      status = os_fail(FIG_ERR_STATE, msg)
      return
   endif
   queued = nq + int(core_io_queued())
   requested = hub_frames_left()
   if (queued == 0 .and. requested <= 0_c_int) then
      run_frames = 0_c_int
      status = FIG_OK
      return
   endif
   if (run_frames >= max_frames) then
      run_frames = 0_c_int
      why = ''
      do k = 1, nq
         if (q(k)%kind == 7_c_int) then
            why = 'an action waits for '''//q(k)%text//''''
            exit
         endif
      enddo
      if (len(why) == 0 .and. queued > 0) why = itoa(int(queued, int32))//' input events still queued'
      if (len(why) == 0) why = 'frames are still asked for (app%request_frames, an animation, a process or a task)'
      status = os_fail(FIG_ERR_STATE, 'test_run: the interface is not idle after '//itoa(int(max_frames, int32))// &
                       ' frames: '//why)
      return
   endif
   run_frames = run_frames + 1_c_int
   more = 1_c_int
   status = FIG_OK
   endfunction in_test_run

   ! ---- a frame's start ------------------------------------------------------------------------------------------------
   recursive subroutine in_apply()
   !< `apply_test_input`, at the start of a frame (before NewFrame): the queued events handed to Dear ImGui, up to the
   !< first boundary. Events handed: three frames more at least, as a real event gives; events still queued: one.
   integer :: i      !< Event.
   logical :: handed !< Some were handed.

   if (nq == 0) return
   i = 1
   handed = .false.
   do while (i <= nq)
      if (q(i)%kind == 7_c_int) then
         if (.not. resolve_action(i)) exit
         if (has_failure()) exit
         cycle ! its events, from the same place
      endif
      if (q(i)%kind == 0_c_int) then
         i = i + 1 ! the boundary is consumed: what follows waits for the next frame
         exit
      endif
      handed = .true.
      select case (q(i)%kind)
      case (1_c_int)
         call core_io_add_mouse_pos(q(i)%x, q(i)%y)
      case (2_c_int)
         call core_io_add_mouse_button(q(i)%a, q(i)%b /= 0_c_int)
      case (3_c_int)
         call core_io_add_wheel(q(i)%x, q(i)%y)
      case (4_c_int)
         call core_io_add_key(q(i)%a, q(i)%b /= 0_c_int)
      case (6_c_int)
         call in_drop_path(q(i)%text, q(i)%x, q(i)%y)
      case default
         call core_io_add_chars(q(i)%text)
      endselect
      i = i + 1
   enddo
   if (has_failure()) then
      call clear_queue()
   else
      call erase_front(i - 1)
   endif
   if (handed) then
      call hub_frames_at_least(3_c_int)
   elseif (nq > 0) then
      call hub_frames_at_least(1_c_int)
   endif
   endsubroutine in_apply

   ! ---- drops ----------------------------------------------------------------------------------------------------------
   recursive subroutine in_drop_path(path, x, y)
   !< `drop_path`: a path dropped at (x, y) [pixels] (a test's, a capture script's): the next frame's.
   character(len=*), intent(in) :: path !< Path.
   real(c_float),    intent(in) :: x    !< Abscissa.
   real(c_float),    intent(in) :: y    !< Ordinate.
   type(path_t), allocatable    :: grown(:) !< A larger list.
   integer                      :: k    !< Path.

   if (.not. allocated(drops)) allocate(drops(4))
   if (ndrops == size(drops)) then
      allocate(grown(2 * size(drops)))
      do k = 1, ndrops
         if (allocated(drops(k)%s)) then ! not move_alloc: nvfortran loses the length (#21)
            grown(k)%s = drops(k)%s
            deallocate(drops(k)%s)
         elseif (allocated(grown(k)%s)) then
            deallocate(grown(k)%s)
         endif
      enddo
      call move_alloc(grown, drops)
   endif
   ndrops = ndrops + 1
   drops(ndrops)%s = path
   drop_x = x
   drop_y = y
   endsubroutine in_drop_path

   recursive subroutine in_take_drops()
   !< `take_drops`, at the start of a frame: the paths dropped since the last frame began are this frame's.
   type(path_t), allocatable :: swap(:) !< The lists exchanged.
   integer                   :: k       !< Path.

   if (ndrops == 0 .and. ndropped == 0) then
      dropped_x = drop_x
      dropped_y = drop_y
      return
   endif
   do k = 1, ndropped
      if (allocated(dropped(k)%s)) deallocate(dropped(k)%s)
   enddo
   call move_alloc(dropped, swap)
   call move_alloc(drops, dropped)
   call move_alloc(swap, drops)
   ndropped = ndrops
   ndrops = 0
   dropped_x = drop_x
   dropped_y = drop_y
   endsubroutine in_take_drops

   recursive function in_dropped(count, x, y) result(status)
   !< `fig_dropped`: the paths dropped for this frame, and where.
   integer(c_int), intent(out) :: count  !< Paths.
   real(c_float),  intent(out) :: x      !< Abscissa.
   real(c_float),  intent(out) :: y      !< Ordinate.
   integer(c_int)              :: status !< Status.

   count = int(ndropped, c_int)
   x = dropped_x
   y = dropped_y
   status = FIG_OK
   endfunction in_dropped

   recursive function in_dropped_path(index, buf) result(length)
   !< `fig_dropped_path`: path `index` (from 1) of this frame's into `buf` (what fits); its length (0: none).
   integer(c_int),   intent(in)    :: index  !< Path.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< Its length [bytes].
   integer                         :: n      !< Copied.

   length = 0_c_int
   if (index < 1_c_int .or. index > ndropped) return
   length = int(len(dropped(index)%s), c_int)
   n = min(len(dropped(index)%s), len(buf))
   if (n > 0) buf(1:n) = dropped(index)%s(1:n)
   endfunction in_dropped_path

   recursive subroutine in_reset()
   !< The loop's shutdown: the queue, the failure, the frames of test_run and the drops forgotten.

   call clear_queue()
   failure = ''
   run_frames = 0_c_int
   ndrops = 0
   ndropped = 0
   if (allocated(drops)) deallocate(drops)
   if (allocated(dropped)) deallocate(dropped)
   drop_x = 0.0_c_float
   drop_y = 0.0_c_float
   dropped_x = 0.0_c_float
   dropped_y = 0.0_c_float
   endsubroutine in_reset

   ! ---- private --------------------------------------------------------------------------------------------------------
   recursive function queue_input(e) result(status)
   !< `queue_input`: an event queued (without a context: `FIG_ERR_STATE`).
   type(input_t), intent(in) :: e      !< Event.
   integer(c_int)            :: status !< Status.

   if (.not. core_context_exists()) then
      status = os_fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   call append(e)
   status = FIG_OK
   endfunction queue_input

   recursive subroutine append(e)
   !< An event at the queue's end.
   type(input_t), intent(in) :: e        !< Event.
   type(input_t), allocatable :: grown(:) !< A larger queue.
   integer                    :: k        !< Event.

   if (.not. allocated(q)) allocate(q(16))
   if (nq == size(q)) then
      allocate(grown(2 * size(q)))
      do k = 1, nq
         call move(q(k), grown(k))
      enddo
      call move_alloc(grown, q)
   endif
   nq = nq + 1
   q(nq)%kind = e%kind
   q(nq)%x = e%x
   q(nq)%y = e%y
   q(nq)%a = e%a
   q(nq)%b = e%b
   if (allocated(q(nq)%text)) deallocate(q(nq)%text)
   if (allocated(e%text)) q(nq)%text = e%text
   endsubroutine append

   recursive subroutine move(from, to)
   !< An event moved (its text not copied).
   type(input_t), intent(inout) :: from !< Source.
   type(input_t), intent(inout) :: to   !< Destination.

   to%kind = from%kind
   to%x = from%x
   to%y = from%y
   to%a = from%a
   to%b = from%b
   if (allocated(to%text)) deallocate(to%text)
   if (allocated(from%text)) then ! not move_alloc: nvfortran loses the length (#21)
      to%text = from%text
      deallocate(from%text)
   endif
   endsubroutine move

   recursive subroutine erase_front(n)
   !< The first `n` events erased, the others moved to the front.
   integer, intent(in) :: n !< Events.
   integer             :: k !< Event.

   if (n <= 0) return
   do k = n + 1, nq
      call move(q(k), q(k - n)) ! alias-ok: n > 0: q(k) and q(k - n) differ
   enddo
   nq = nq - n
   endsubroutine erase_front

   recursive subroutine clear_queue()
   !< The queue emptied.

   nq = 0
   if (allocated(q)) deallocate(q)
   endsubroutine clear_queue

   recursive subroutine click_events(x, y, button, hover, ev)
   !< `click_events`: the events of a click at (x, y), as test_click queues them (a move, a frame resting there, a
   !< frame, a press, a release); only the move and the rest (ev(1:2)) with `hover`.
   real(c_float),  intent(in)  :: x, y   !< Where [pixels].
   integer(c_int), intent(in)  :: button !< Button.
   logical,        intent(in)  :: hover  !< Only point at it.
   type(input_t),  intent(out) :: ev(5)  !< Events.

   ev(1)%kind = 1_c_int
   ev(1)%x = x
   ev(1)%y = y
   ev(2)%kind = 0_c_int
   if (hover) return
   ev(3)%kind = 0_c_int
   ev(4)%kind = 2_c_int
   ev(4)%a = button
   ev(4)%b = 1_c_int
   ev(5)%kind = 2_c_int
   ev(5)%a = button
   ev(5)%b = 0_c_int
   endsubroutine click_events

   recursive function resolve_action(i) result(done)
   !< `resolve_action`: the waiting action `i`, done when its item is in the last frame drawn (replaced by its click, or
   !< by a move onto a menu already open), or waited for one frame more. False: wait (nothing after it this frame). The
   !< failure is kept for test_run once the item has not appeared in the frames allowed. The thread's last error is as
   !< it was.
   integer, intent(in)           :: i       !< Action.
   logical                       :: done    !< Replaced by its events.
   character(len=:), allocatable :: saved   !< The thread's last error.
   character(len=:), allocatable :: err     !< The find's message.
   character(len=:), allocatable :: full    !< The item's full path.
   real(c_float)                 :: rect(6) !< Rectangle, click point.
   integer(c_int)                :: state   !< State bits.
   integer(c_int)                :: found   !< Found.
   integer(c_int)                :: s       !< Status.
   logical                       :: ok      !< Found, one.
   logical                       :: ready   !< Shown and enabled.
   logical                       :: hover   !< Only point at it.
   type(input_t)                 :: ev(5)   !< Its events.
   type(input_t), allocatable    :: tail(:) !< The events after it.
   integer                       :: k, m    !< Event, count.

   call hub_error_get(saved)
   s = core_item_find(q(i)%text, 0_c_int, found, rect, state, full)
   call hub_error_get(err)
   call hub_error_set(saved)
   ok = s == FIG_OK .and. found == 1_c_int
   ready = ok .and. iand(state, S_VISIBLE) /= 0_c_int .and. iand(state, S_DISABLED) == 0_c_int
   done = .false.
   if (.not. ready) then
      q(i)%b = q(i)%b - 1_c_int
      if (q(i)%b + 1_c_int > 0_c_int) return
      if (ok) then
         if (iand(state, S_DISABLED) /= 0_c_int) then
            err = ''''//full//''' is disabled'
         else
            err = ''''//full//''' is not visible'
         endif
      endif
      failure = 'test_menu_click: '//err
      return
   endif
   hover = q(i)%x > 0.0_c_float .and. iand(state, S_OPENED) /= 0_c_int
   call click_events(rect(5), rect(6), q(i)%a, hover, ev)
   m = merge(2, 5, hover)
   allocate(tail(nq - i))
   do k = i + 1, nq
      call move(q(k), tail(k - i))
   enddo
   nq = i - 1
   do k = 1, m
      call append(ev(k))
   enddo
   do k = 1, size(tail)
      call append(tail(k))
   enddo
   done = .true.
   endfunction resolve_action

   recursive function item_for_input(who, path, rect, state, full) result(status)
   !< `item_for_input`: the item a path names, ready for input: found, shown and enabled; `who` starts the messages.
   character(len=*),                        intent(in)  :: who     !< The caller's name.
   character(len=*),                        intent(in)  :: path    !< Path.
   real(c_float),                           intent(out) :: rect(6) !< Rectangle, click point.
   integer(c_int),                          intent(out) :: state   !< State bits.
   character(len=:), allocatable, optional, intent(out) :: full    !< Its full path.
   integer(c_int)                                       :: status  !< Status.
   character(len=:), allocatable                        :: f       !< Its full path.
   character(len=:), allocatable                        :: msg     !< The find's message.
   integer(c_int)                                       :: found   !< Found.

   state = 0_c_int
   if (.not. core_context_exists()) then
      status = os_fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   status = core_item_find(path, 1_c_int, found, rect, state, f)
   if (present(full)) full = f
   if (status /= FIG_OK) then
      call hub_error_get(msg)
      status = os_fail(status, who//': '//msg)
      return
   endif
   if (iand(state, S_DISABLED) /= 0_c_int) then
      status = os_fail(FIG_ERR_STATE, who//': '''//f//''' is disabled')
      return
   endif
   if (iand(state, S_VISIBLE) == 0_c_int) then
      status = os_fail(FIG_ERR_STATE, who//': '''//f//''' is not visible in the last frame (scrolled '// &
                       'out of view, clipped, or in a window not shown yet)')
      return
   endif
   endfunction item_for_input

   recursive function split(path, segs, absolute) result(ok)
   !< `figure_items::split`: a path's segments (`\/` is a slash inside a segment); `absolute` for a leading `//`. False
   !< for a malformed path (empty, or an empty segment).
   character(len=*),          intent(in)  :: path     !< Path.
   type(path_t), allocatable, intent(out) :: segs(:)  !< Segments.
   logical,                   intent(out) :: absolute !< A leading '//'.
   logical                                :: ok       !< Well formed.
   type(path_t), allocatable              :: grown(:) !< A larger list.
   character(len=:), allocatable          :: seg      !< The segment so far.
   integer                                :: i, n, k  !< Character, segments, segment.

   allocate(segs(4))
   n = 0
   ok = .false.
   absolute = .false.
   if (len(path) >= 2) absolute = path(1:2) == '//'
   seg = ''
   i = merge(3, 1, absolute)
   do while (i <= len(path))
      if (path(i:i) == '\' .and. i + 1 <= len(path)) then
         if (path(i + 1:i + 1) == '/') then
            seg = seg//'/'
            i = i + 2
            cycle
         endif
      endif
      if (path(i:i) == '/') then
         if (len(seg) == 0) return
         call push()
         seg = ''
      else
         seg = seg//path(i:i)
      endif
      i = i + 1
   enddo
   if (len(seg) == 0) return
   call push()
   allocate(grown(n))
   do k = 1, n
      if (allocated(segs(k)%s)) then ! not move_alloc: nvfortran loses the length (#21)
         grown(k)%s = segs(k)%s
         deallocate(segs(k)%s)
      elseif (allocated(grown(k)%s)) then
         deallocate(grown(k)%s)
      endif
   enddo
   call move_alloc(grown, segs)
   ok = .true.
   contains
      subroutine push()
      !< `seg` appended to the segments.
      type(path_t), allocatable :: g(:) !< A larger list.
      integer                   :: j    !< Segment.

      if (n == size(segs)) then
         allocate(g(2 * n))
         do j = 1, n
            if (allocated(segs(j)%s)) then ! not move_alloc: nvfortran loses the length (#21)
               g(j)%s = segs(j)%s
               deallocate(segs(j)%s)
            elseif (allocated(g(j)%s)) then
               deallocate(g(j)%s)
            endif
         enddo
         call move_alloc(g, segs)
      endif
      n = n + 1
      segs(n)%s = seg
      endsubroutine push
   endfunction split

   recursive function has_failure() result(yes)
   !< A failure is kept for test_run.
   logical :: yes !< Kept.

   yes = .false.
   if (allocated(failure)) yes = len(failure) > 0
   endfunction has_failure

   pure recursive function itoa(n) result(s)
   !< `std::to_string` of an integer.
   integer(int32), intent(in)    :: n !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: buf !< Digits.

   write(buf, '(I0)') n
   s = trim(buf)
   endfunction itoa
endmodule figure_hub_input
