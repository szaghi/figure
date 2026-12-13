!< figure_hub_state, the frame loop's state on the Fortran path: mode, frames, wake-ups, quit, the style's derived state.
module figure_hub_state
!< figure_hub_state, the frame loop's state on the Fortran path: mode, frames, wake-ups, quit, the style's derived state.
!<
!< szaghi/figure#15 G3, H4 (S0). Path-only, not a seam: the state native/figure_native.cpp's frame loop keeps in `st`,
!< `cap.on` and its atomics (`woken`, `main_thread`, `debug_wake`), in one place for the Fortran path's modules. While
!< the Fortran loop runs (`hub_loop_active`: between `hub_loop_start` and `hub_loop_stop`; headless mode only until
!< H5 and H6) each procedure answers from this module's state; otherwise, where the C++ hub answers
!< (figure_core_refloop's `REF_C_HUB`, implementation A), it calls the hub's C entry (`fig_mode`, `fig_window_handle`,
!< `fig_capture_on`, `fig_content_scale`, `fig_request_frames`, `fig_app_wake`, `fig_wake`, `fig_set_confirm_quit`,
!< `fig_quit`, `fig_quit_requested`, `fig_input_quit`, `fig_input_system_theme`), so that a module rerouted here
!< behaves as before while the C++ loop runs; without it (implementation B) it answers as the C++ does before its init
!< (no mode, no window, no capture, the scale 1, "figure is not initialized"). The settings made before init
!< (confirm-quit, a quit, the frames asked for) are kept here on both, unless the C++ loop runs, and last into the
!< session as the C++'s `st` (reset by a shutdown alone: `hub_settings_forget`). Each procedure follows the C++ it
!< names:
!<
!< - the mode and its window, the capture, the content scale, a frame open (`hub_mode`, `hub_window_handle`,
!<   `hub_capture_on`, `hub_content_scale`, `hub_in_frame`), set by the Fortran loop (`hub_set_*`); while the C++
!<   loop runs, a frame open is Dear ImGui's frame scope (`core_scope_in_frame`): the hub has no entry for its
!<   `st.in_frame`, and the path's modules already read the frame scope for it;
!< - the frames still to draw (`frames_at_least`: a compare-and-swap maximum, so that concurrent requests keep the
!<   largest and an event never lowers a request; `frame_without_event`: one fewer, never below 0, a request raised
!<   meanwhile kept), `fig_request_frames` and `fig_app_wake` (from another thread than the loop's, the loop woken);
!<   while the C++ loop runs `hub_frames_at_least` is `fig_request_frames`, the same on the loop's thread (the C++
!<   has no entry for `frames_at_least` alone);
!< - `fig_wake` (any thread: one wake-up per wait, the others merged; FIGURE_DEBUG_WAKE's line on standard error,
!<   `figure wake: %.6f <what> <detail>`), sent by the loop's waker (a headless loop never waits and has none);
!< - quit: `frame_close` (`hub_quit_click`: the close button of FIGURE's title bar and `fig_input_quit`),
!<   `fig_set_confirm_quit`, `fig_quit`, `fig_quit_requested`, and the loop's own exchange of `quit_now`;
!< - the style's derived state the loop reads (the window's clear colour, the roles, whether a palette gave them, the
!<   title bar's height), handed over by the style engine at each commit;
!< - a test's system light or dark setting (`fig_input_system_theme`'s copy and its change flag);
!< - what the window and remote loops register here, so that the modules below them reach them without a cycle: the
!<   waker `hub_wake` calls (`hub_set_waker`: a window's SDL event, the remote server's datagram) and the listener of
!<   the style's commits (`hub_set_style_listener`: the remote page's background); a quit request of the window system
!<   (`hub_request_quit`: SDL's quit and close events);
!< - `hub_fixed_text`, C's `%.1f` to `%.6f` (the wake log's `%.6f`, `hub_seconds_text`, and the loops' `%.3f`).
!<
!< SDL's atomics are bound here, not taken from figure_os_sdl, whose `os_wake` calls `hub_wake`; Fortran's atomic
!< intrinsics need coarrays. The loop's thread is kept as SDL's thread id in an SDL atomic pointer. The wake log's line
!< is written whole by C's `write` on descriptor 2 (any thread; nvfortran's I/O is thread-safe with -mp only), its time
!< as glibc's `%.6f` (`hub_seconds_text`: the exact binary value correctly rounded, ties to even) in integers and a
!< caller's buffer, so that threads share nothing. The time is the clock the loop gives `hub_loop_start` (the hub's
!< `fig_time`, figure_hub_leaves' `hub_time`, which this module cannot use: figure_hub_leaves uses figure_os_sdl).
!< Every procedure is `recursive` (ifx keeps a non-recursive procedure's locals in static memory) and none allocates.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_float, c_int, c_int64_t, c_intptr_t, c_null_ptr, &
                                        c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_c_native, only : FIG_ERR_STATE, FIG_OK
use figure_core_refloop, only : REF_C_HUB, ref_app_wake, ref_capture_on, ref_content_scale, ref_input_quit,      &
                                ref_input_system_theme, ref_mode, ref_quit, ref_quit_requested, ref_request_frames, &
                                ref_set_confirm_quit, ref_wake, ref_window_handle
use figure_core_scope, only : core_scope_in_frame
use figure_hub_error, only : hub_last_error_set
use figure_hub_types, only : ROLE_COUNT, theme_color

implicit none
private
public :: HUB_MODE_NONE, HUB_MODE_WINDOW, HUB_MODE_HEADLESS, HUB_MODE_REMOTE, HUB_SECONDS_LEN
public :: hub_clock_fn
public :: hub_loop_start, hub_loop_stop, hub_loop_active, hub_settings_forget, hub_generation
public :: hub_mode, hub_window_handle, hub_capture_on, hub_content_scale, hub_in_frame
public :: hub_set_window_handle, hub_set_capture_on, hub_set_content_scale, hub_set_in_frame
public :: hub_frames_at_least, hub_frame_without_event, hub_frames_left, hub_request_frames, hub_app_wake
public :: hub_wake, hub_wake_reset, hub_debug_wake, hub_wake_log, hub_seconds_text, hub_fixed_text
public :: hub_waker_fn, hub_set_waker
public :: hub_quit_click, hub_set_confirm_quit, hub_confirm_quit, hub_quit, hub_quit_requested, hub_quit_now_take
public :: hub_request_quit
public :: hub_style_put, hub_style_get, hub_style_listener_fn, hub_set_style_listener
public :: hub_input_system_theme, hub_system_theme, hub_system_theme_take

integer(c_int), parameter :: HUB_MODE_NONE     = 0_c_int !< Not initialized (`fig_mode`'s 0).
integer(c_int), parameter :: HUB_MODE_WINDOW   = 1_c_int !< A window.
integer(c_int), parameter :: HUB_MODE_HEADLESS = 2_c_int !< Headless.
integer(c_int), parameter :: HUB_MODE_REMOTE   = 3_c_int !< Remote.
integer(int32), parameter :: HUB_SECONDS_LEN   = 28_int32 !< `hub_seconds_text`'s longest text ('-', 19 digits, '.', 6).
integer(int32), parameter :: LINE_LEN = 256_int32       !< A wake log line, at most.
integer(c_int), parameter :: FRAMES_FRESH = 3_c_int     !< `st.frames_left`'s initial value (ImGui settles in a few).
real(c_float),  parameter :: CLEAR_FRESH(3) = [0.10_c_float, 0.10_c_float, 0.11_c_float] !< `st.clear`'s initial value.

type, bind(C) :: atomic_int
   !< SDL_AtomicInt: read and written only through SDL's atomic functions.
   integer(c_int) :: value = 0_c_int !< The value.
endtype atomic_int

abstract interface
   function hub_clock_fn() result(seconds)
   !< The loop's clock (`fig_time`): seconds since its first call.
   import :: c_double
   implicit none
   real(c_double) :: seconds !< Seconds.
   endfunction hub_clock_fn

   subroutine hub_waker_fn()
   !< A waker (`hub_set_waker`): what ends the running loop's wait, from any thread; it allocates nothing, and checks
   !< by itself that its loop can still be woken (a thread may call it as its loop ends).
   implicit none
   endsubroutine hub_waker_fn

   subroutine hub_style_listener_fn(clear)
   !< A listener of the style's commits (`hub_set_style_listener`), on the loop's thread: the window's background.
   import :: c_float
   implicit none
   real(c_float), intent(in) :: clear(3) !< The window's background.
   endsubroutine hub_style_listener_fn
endinterface

interface
   ! ---- SDL: atomics, threads ----------------------------------------------------------------------------------------
   function SDL_GetAtomicInt(a) result(v) bind(C, name='SDL_GetAtomicInt')
   !< An atomic's value.
   import :: atomic_int, c_int
   implicit none
   type(atomic_int), intent(inout) :: a !< The atomic.
   integer(c_int)                  :: v !< Its value.
   endfunction SDL_GetAtomicInt

   function SDL_SetAtomicInt(a, v) result(old) bind(C, name='SDL_SetAtomicInt')
   !< An atomic set; its previous value.
   import :: atomic_int, c_int
   implicit none
   type(atomic_int), intent(inout) :: a   !< The atomic.
   integer(c_int),   value         :: v   !< New value.
   integer(c_int)                  :: old !< Previous value.
   endfunction SDL_SetAtomicInt

   function SDL_CompareAndSwapAtomicInt(a, oldval, newval) result(ok) bind(C, name='SDL_CompareAndSwapAtomicInt')
   !< An atomic set to `newval` if it holds `oldval`.
   import :: atomic_int, c_bool, c_int
   implicit none
   type(atomic_int), intent(inout) :: a      !< The atomic.
   integer(c_int),   value         :: oldval !< Expected value.
   integer(c_int),   value         :: newval !< New value.
   logical(c_bool)                 :: ok     !< Swapped.
   endfunction SDL_CompareAndSwapAtomicInt

   function SDL_GetAtomicPointer(a) result(v) bind(C, name='SDL_GetAtomicPointer')
   !< An atomic pointer's value (here an integer as wide as a pointer: SDL's thread id).
   import :: c_intptr_t
   implicit none
   integer(c_intptr_t), intent(inout) :: a !< The atomic (`void *`).
   integer(c_intptr_t)                :: v !< Its value.
   endfunction SDL_GetAtomicPointer

   function SDL_SetAtomicPointer(a, v) result(old) bind(C, name='SDL_SetAtomicPointer')
   !< An atomic pointer set; its previous value.
   import :: c_intptr_t
   implicit none
   integer(c_intptr_t), intent(inout) :: a   !< The atomic (`void *`).
   integer(c_intptr_t), value         :: v   !< New value.
   integer(c_intptr_t)                :: old !< Previous value.
   endfunction SDL_SetAtomicPointer

   function SDL_GetCurrentThreadID() result(id) bind(C, name='SDL_GetCurrentThreadID')
   !< The calling thread's id (SDL_ThreadID, Uint64).
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: id !< Thread id.
   endfunction SDL_GetCurrentThreadID

   ! ---- C: standard error ----------------------------------------------------------------------------------------------
#ifdef _WIN32
   function c_write(fd, buf, n) result(written) bind(C, name='_write')
   !< The C run-time's `_write`.
   import :: c_char, c_int
   implicit none
   integer(c_int),         value      :: fd      !< Descriptor.
   character(kind=c_char), intent(in) :: buf(*)  !< Bytes.
   integer(c_int),         value      :: n       !< How many (unsigned int).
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
endinterface

! The Fortran loop's state (figure_native.cpp's state_t fields of the loop, cap.on and the loop's atomics)
type(atomic_int),    save :: loop_on              !< 1 while the Fortran loop runs.
type(atomic_int),    save :: frames_left = atomic_int(FRAMES_FRESH) !< `st.frames_left`: frames still to draw after the
                                                                     !< last event (kept from before init).
type(atomic_int),    save :: woken                !< `woken`: a wake-up sent since the last wait began.
type(atomic_int),    save :: debug_wake           !< `debug_wake`: FIGURE_DEBUG_WAKE was set at the loop's start.
type(atomic_int),    save :: confirm_quit         !< `st.confirm_quit` (kept from before init).
type(atomic_int),    save :: quit_requested       !< `st.quit_requested`: a request not yet read.
type(atomic_int),    save :: quit_now             !< `st.quit_now`: the next begin ends the loop (kept from before init).
integer(c_intptr_t), save :: main_thread = 0_c_intptr_t !< `main_thread`: the loop's thread (an SDL atomic pointer).
integer(c_int),      save :: mode = HUB_MODE_NONE !< `st.m`.
integer(c_int),      save :: generation = 1_c_int !< The application (`fortran_generation`): one more at each stop.
type(c_ptr),         save :: window = c_null_ptr  !< `st.window`.
logical,             save :: capture = .false.    !< `cap.on`.
real(c_float),       save :: scale = 1.0_c_float  !< `st.scale`.
logical,             save :: in_frame = .false.   !< `st.in_frame`.
integer(c_int),      save :: system_theme = -1_c_int  !< `st.system_theme`: a test's light (1) or dark (2); -1 SDL's.
logical,             save :: system_theme_changed = .false. !< `st.system_theme_changed`.
procedure(hub_clock_fn), pointer, save :: clock => null() !< The loop's clock (`fig_time`).
procedure(hub_waker_fn), pointer, save :: waker => null() !< What `hub_wake` sends (none headless).
procedure(hub_style_listener_fn), pointer, save :: style_listener => null() !< Told each style's commit.
! The style's derived state (the engine's, at each commit)
real(c_float),     save :: style_clear(3) = CLEAR_FRESH   !< `st.clear`: the window's background.
type(theme_color), save :: style_roles(0:ROLE_COUNT - 1)  !< `st.roles`.
logical,           save :: style_has_roles = .false.      !< `st.has_roles`: the roles are a palette's.
real(c_float),     save :: style_title_bar = 0.0_c_float  !< `st.title_bar`: FIGURE's title bar [logical pixels].

contains
   ! ---- the loop -------------------------------------------------------------------------------------------------------
   recursive subroutine hub_loop_start(m, now)
   !< The Fortran loop starts in mode `m` on this thread (`loop_starts`): its state fresh (the style's derived state
   !< kept: the engine hands it over as the contexts are made; the settings made before init kept: confirm-quit, a
   !< quit, the frames asked for, which a window's and a remote init set to 3 as the C++'s), no wake-up pending,
   !< FIGURE_DEBUG_WAKE read, `now` its clock (kept after `hub_loop_stop`: a thread may still be logging).
   integer(c_int), intent(in) :: m    !< HUB_MODE_*.
   procedure(hub_clock_fn)    :: now  !< The clock (`fig_time`).
   integer(c_int)             :: old  !< An atomic's previous value.
   integer(c_intptr_t)        :: oldp !< The pointer's previous value.
   integer(int32)             :: ios  !< FIGURE_DEBUG_WAKE's status.

   call loop_reset()
   if (m /= HUB_MODE_HEADLESS) old = SDL_SetAtomicInt(frames_left, FRAMES_FRESH)
   mode = m
   clock => now
   oldp = SDL_SetAtomicPointer(main_thread, int(SDL_GetCurrentThreadID(), c_intptr_t))
   old = SDL_SetAtomicInt(woken, 0_c_int)
   call get_environment_variable('FIGURE_DEBUG_WAKE', status=ios) ! any value, the empty one too
   old = SDL_SetAtomicInt(debug_wake, merge(1_c_int, 0_c_int, ios == 0_int32))
   old = SDL_SetAtomicInt(loop_on, 1_c_int)
   endsubroutine hub_loop_start

   recursive subroutine hub_loop_stop()
   !< The Fortran loop ends (`fig_shutdown`'s `st = state_t{}`, `cap = capture_t{}`): every query to the hub again.
   integer(c_int) :: old !< An atomic's previous value.

   old = SDL_SetAtomicInt(loop_on, 0_c_int)
   call loop_reset()
   call hub_settings_forget()
   generation = generation + 1_c_int
   style_clear = CLEAR_FRESH
   style_roles = theme_color()
   style_has_roles = .false.
   style_title_bar = 0.0_c_float ! the clock and the waker stay: a thread may be logging or waking as the loop stops
   style_listener => null()
   endsubroutine hub_loop_stop

   recursive subroutine hub_settings_forget()
   !< The settings made before init forgotten (the C++'s shutdown, `st = state_t{}`, in any state): confirm-quit, a
   !< quit or a quit request not yet read, the frames asked for (3).
   integer(c_int) :: old !< An atomic's previous value.

   old = SDL_SetAtomicInt(frames_left, FRAMES_FRESH)
   old = SDL_SetAtomicInt(confirm_quit, 0_c_int)
   old = SDL_SetAtomicInt(quit_requested, 0_c_int)
   old = SDL_SetAtomicInt(quit_now, 0_c_int)
   endsubroutine hub_settings_forget

   recursive function hub_generation() result(g)
   !< The application the caches of a session belong to (native/figure_markdown.cpp's `fig_markdown_generation`): 1
   !< until the first session ends, then one more at each `hub_loop_stop` (Markdown's images' textures go with it).
   integer(c_int) :: g !< Generation.

   g = generation
   endfunction hub_generation

   recursive function hub_loop_active() result(on)
   !< The Fortran loop runs: its state answers.
   logical :: on !< Running.

   on = SDL_GetAtomicInt(loop_on) /= 0_c_int
   endfunction hub_loop_active

   ! ---- mode, window, capture, scale, frame ---------------------------------------------------------------------------
   recursive function hub_mode() result(m)
   !< `fig_mode`: 0 none, 1 window, 2 headless, 3 remote.
   integer(c_int) :: m !< Mode.

   if (hub_loop_active()) then
      m = mode
   else
      m = ref_mode() ! the C++ hub's (none without it)
   endif
   endfunction hub_mode

   recursive function hub_window_handle() result(w)
   !< `fig_window_handle`: the SDL window (window mode), or NULL.
   type(c_ptr) :: w !< SDL_Window*.

   if (hub_loop_active()) then
      w = window
   else
      w = ref_window_handle()
   endif
   endfunction hub_window_handle

   recursive function hub_capture_on() result(on)
   !< `fig_capture_on`: a capture (FIGURE_CAPTURE) runs.
   logical :: on !< On.

   if (hub_loop_active()) then
      on = capture
   else
      on = ref_capture_on() /= 0_c_int
   endif
   endfunction hub_capture_on

   recursive function hub_content_scale() result(s)
   !< `fig_content_scale`: the display's content scale.
   real(c_double) :: s !< Scale.

   if (hub_loop_active()) then
      s = real(scale, c_double)
   else
      s = ref_content_scale()
   endif
   endfunction hub_content_scale

   recursive function hub_in_frame() result(yes)
   !< A frame is open (`st.in_frame`; while the C++ loop runs, Dear ImGui's frame scope).
   logical :: yes !< In a frame.

   if (hub_loop_active()) then
      yes = in_frame
   else
      yes = core_scope_in_frame()
   endif
   endfunction hub_in_frame

   recursive subroutine hub_set_window_handle(w)
   !< The Fortran loop's window.
   type(c_ptr), intent(in) :: w !< SDL_Window*, or NULL.

   window = w
   endsubroutine hub_set_window_handle

   recursive subroutine hub_set_capture_on(on)
   !< The Fortran loop's capture runs.
   logical, intent(in) :: on !< On.

   capture = on
   endsubroutine hub_set_capture_on

   recursive subroutine hub_set_content_scale(s)
   !< The Fortran loop's content scale.
   real(c_float), intent(in) :: s !< Scale.

   scale = s
   endsubroutine hub_set_content_scale

   recursive subroutine hub_set_in_frame(yes)
   !< The Fortran loop's frame is open (between its begin and end).
   logical, intent(in) :: yes !< Open.

   in_frame = yes
   endsubroutine hub_set_in_frame

   ! ---- frames ---------------------------------------------------------------------------------------------------------
   recursive subroutine hub_frames_at_least(n)
   !< `frames_at_least`: at least `n` more frames, from any thread; a compare-and-swap maximum, so that concurrent
   !< requests keep the largest and an event never lowers a request. While the Fortran loop does not run, kept for the
   !< next init; where the C++ hub answers, `fig_request_frames` too (while the C++ loop runs, it alone).
   integer(c_int), intent(in) :: n   !< Frames.
   integer(c_int)             :: cur !< The count seen.

   if (.not. hub_loop_active()) then ! kept for the next init (and given to the C++ hub where it answers)
      if (REF_C_HUB) call ref_request_frames(n)
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its frames alone
   endif
   cur = SDL_GetAtomicInt(frames_left)
   do while (n > cur)
      if (SDL_CompareAndSwapAtomicInt(frames_left, cur, n)) exit
      cur = SDL_GetAtomicInt(frames_left)
   enddo
   endsubroutine hub_frames_at_least

   recursive subroutine hub_frame_without_event()
   !< `frame_without_event`: the Fortran loop began a frame without an event: one frame fewer to draw, never below 0, a
   !< request raised meanwhile by another thread kept.
   integer(c_int) :: cur !< The count seen.

   cur = SDL_GetAtomicInt(frames_left)
   do while (cur > 0_c_int)
      if (SDL_CompareAndSwapAtomicInt(frames_left, cur, cur - 1_c_int)) exit
      cur = SDL_GetAtomicInt(frames_left)
   enddo
   endsubroutine hub_frame_without_event

   recursive function hub_frames_left() result(n)
   !< The Fortran loop's frames still to draw (`st.frames_left`).
   integer(c_int) :: n !< Frames.

   n = SDL_GetAtomicInt(frames_left)
   endfunction hub_frames_left

   recursive subroutine hub_request_frames(n)
   !< `fig_request_frames`, from any thread: at least `n` more frames, the first at once (from the loop's thread its
   !< next begin does not wait; from another, a lazy loop waiting for input stops waiting).
   integer(c_int), intent(in) :: n !< Frames.

   if (.not. hub_loop_active()) then ! kept for the next init: no loop waits to be woken
      call hub_frames_at_least(n)
      return
   endif
   call hub_frames_at_least(n)
   if (.not. on_main_thread()) call hub_wake()
   endsubroutine hub_request_frames

   recursive subroutine hub_app_wake()
   !< `fig_app_wake` (app%wake), from any thread: the next frame starts without waiting for input or max_wait.

   if (.not. hub_loop_active()) then ! no loop waits; from the thread of an earlier session, a frame kept for the next
      if (REF_C_HUB) call ref_app_wake()
      if (hub_mode() /= HUB_MODE_NONE .or. .not. on_main_thread()) return
      call hub_frames_at_least(1_c_int)
      return
   endif
   if (on_main_thread()) then
      call hub_frames_at_least(1_c_int) ! the loop is not waiting now: its next begin will not
   else
      call hub_wake()
   endif
   endsubroutine hub_app_wake

   ! ---- wake-ups -------------------------------------------------------------------------------------------------------
   recursive subroutine hub_wake()
   !< `fig_wake`, from any thread: one wake-up per wait (the others merged), logged with FIGURE_DEBUG_WAKE, then sent
   !< by the waker the loop registered (`hub_set_waker`: a window's SDL event, the remote server's datagram); a
   !< headless loop never waits and registers none: nothing is sent.
   logical             :: merged !< A wake-up is on its way.
   character(len=64)   :: detail !< The log's detail.
   integer(int32)      :: n      !< Its length.
   procedure(hub_waker_fn), pointer :: w !< The waker, read once (never nullified once set).

   if (.not. hub_loop_active()) then ! no loop waits to be woken (the C++ hub's where it answers)
      if (REF_C_HUB) call ref_wake()
      return
   endif
   merged = SDL_SetAtomicInt(woken, 1_c_int) /= 0_c_int
   if (SDL_GetAtomicInt(debug_wake) /= 0_c_int) then
      n = 0_int32
      if (on_main_thread()) then
         call put(detail, n, 'from the loop''s thread')
      else
         call put(detail, n, 'from another thread')
      endif
      if (merged) call put(detail, n, ', merged (one is on its way)')
      call hub_wake_log('send', detail(1:n))
   endif
   if (merged) return
   w => waker
   if (associated(w)) call w()
   endsubroutine hub_wake

   recursive subroutine hub_set_waker(proc)
   !< The waker `hub_wake` calls, registered by a window's or remote init before `hub_loop_start` (a thread may wake
   !< the loop as soon as it runs); never unregistered, as the clock: a thread waking as the loop ends still reads a
   !< procedure, which checks by itself that its loop can be woken.
   procedure(hub_waker_fn) :: proc !< The waker.

   waker => proc
   endsubroutine hub_set_waker

   recursive subroutine hub_wake_reset()
   !< A wait of the Fortran loop begins (`woken = false`): the next wake-up is sent.
   integer(c_int) :: old !< Previous value.

   old = SDL_SetAtomicInt(woken, 0_c_int)
   endsubroutine hub_wake_reset

   recursive function hub_debug_wake() result(on)
   !< FIGURE_DEBUG_WAKE was set when the Fortran loop started (false while it does not run).
   logical :: on !< Logging.

   on = hub_loop_active() .and. SDL_GetAtomicInt(debug_wake) /= 0_c_int
   endfunction hub_debug_wake

   recursive subroutine hub_wake_log(what, detail)
   !< `wake_log`: `figure wake: <fig_time as %.6f> <what> <detail>` and a line feed, written whole on standard error.
   character(len=*), intent(in) :: what    !< What happened.
   character(len=*), intent(in) :: detail  !< Its detail.
   character(len=LINE_LEN)      :: line    !< The line.
   integer(int32)               :: n       !< Its length.
   real(c_double)               :: seconds !< The time.
   procedure(hub_clock_fn), pointer :: now !< The clock, read once (never nullified once set).

   seconds = 0.0_c_double
   now => clock
   if (associated(now)) seconds = now()
   n = 0_int32
   call put(line, n, 'figure wake: ')
   call hub_seconds_text(real(seconds, real64), line, n)
   call put(line, n, ' ')
   call put(line, n, what)
   call put(line, n, ' ')
   call put(line, n, detail)
   call put(line, n, achar(10))
   call put_stderr(line(1:n))
   endsubroutine hub_wake_log

   recursive subroutine hub_seconds_text(t, buf, n)
   !< `t` as C's `%.6f` appended to `buf` at `n` (`hub_fixed_text` with 6 decimals). Any thread.
   real(real64),     intent(in)    :: t   !< Value.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(int32),   intent(inout) :: n   !< Characters in use.

   call hub_fixed_text(t, 6_int32, buf, n)
   endsubroutine hub_seconds_text

   recursive subroutine hub_fixed_text(t, decimals, buf, n)
   !< `t` as C's `%.<decimals>f` appended to `buf` at `n`, for 1 to 6 decimals (others taken as the nearest of them):
   !< glibc's text, the exact binary value correctly rounded to the decimals, ties to even; "-" for a negative value or
   !< zero, "inf", "nan"; for `|t| < 2**63`; what does not fit is dropped. Integers only, no shared state: any thread.
   real(real64),     intent(in)    :: t        !< Value.
   integer(int32),   intent(in)    :: decimals !< Decimals (1 to 6).
   character(len=*), intent(inout) :: buf      !< Buffer.
   integer(int32),   intent(inout) :: n        !< Characters in use.
   integer(int64), parameter       :: LOW31 = 2147483647_int64 !< 2**31 - 1.
   integer(int64)                  :: bits   !< The value's bits.
   integer(int64)                  :: m      !< Its significand (|t| = m 2**-s).
   integer(int64)                  :: ip     !< The integer part.
   integer(int64)                  :: r      !< The fraction's numerator over 2**s.
   integer(int64)                  :: q      !< The fraction in units of the last decimal, rounded.
   integer(int64)                  :: p5     !< 5**d.
   integer(int64)                  :: p10    !< 10**d.
   integer(int64)                  :: ph, pl !< r * 5**d as ph * 2**31 + pl.
   integer(int64)                  :: rh     !< The high part of the remainder.
   integer(int32)                  :: d      !< Decimals.
   integer(int32)                  :: e      !< The biased exponent.
   integer(int32)                  :: s      !< Fraction bits.
   integer(int32)                  :: k      !< r * 10**d / 2**s = r * 5**d / 2**k.
   integer(int32)                  :: cmp    !< The remainder against a half: -1, 0, 1.
   character(len=20)               :: dig    !< The integer part's digits, from the right.
   integer(int32)                  :: nd     !< How many.

   d = min(max(decimals, 1_int32), 6_int32)
   p5 = 5_int64**d
   p10 = 10_int64**d
   bits = transfer(t, bits)
   if (bits < 0_int64) call put(buf, n, '-')
   e = int(ibits(bits, 52, 11), int32)
   m = ibits(bits, 0, 52)
   if (e == 2047_int32) then
      if (m == 0_int64) then
         call put(buf, n, 'inf')
      else
         call put(buf, n, 'nan')
      endif
      return
   endif
   if (e == 0_int32) then
      e = 1_int32 ! a subnormal: 0.m 2**-1022
   else
      m = ior(m, ishft(1_int64, 52))
   endif
   s = 1075_int32 - e
   q = 0_int64
   if (s <= 0_int32) then
      ip = ishft(m, -s) ! an integer (|t| < 2**63: s >= -10)
   else
      if (s >= 53_int32) then
         ip = 0_int64
         r = m
      else
         ip = ishft(m, -s)
         r = iand(m, ishft(1_int64, s) - 1_int64)
      endif
      k = s - d
      if (k <= 0_int32) then ! at most d fraction bits: exact
         q = r * p5 * ishft(1_int64, -k)
      elseif (k < 68_int32) then
         ph = ishft(r, -31) * p5
         pl = iand(r, LOW31) * p5
         ph = ph + ishft(pl, -31)
         pl = iand(pl, LOW31)
         if (k <= 31_int32) then
            q = ishft(ph, 31_int32 - k) + ishft(pl, -k)
            rh = iand(pl, ishft(1_int64, k) - 1_int64) - ishft(1_int64, k - 1_int32)
            cmp = int(sign(1_int64, rh), int32)
            if (rh == 0_int64) cmp = 0_int32
         else
            q = ishft(ph, -(k - 31_int32))
            rh = iand(ph, ishft(1_int64, k - 31_int32) - 1_int64)
            if (rh > ishft(1_int64, k - 32_int32)) then
               cmp = 1_int32
            elseif (rh < ishft(1_int64, k - 32_int32)) then
               cmp = -1_int32
            else
               cmp = merge(1_int32, 0_int32, pl > 0_int64)
            endif
         endif
         if (cmp > 0_int32 .or. (cmp == 0_int32 .and. mod(q, 2_int64) == 1_int64)) q = q + 1_int64
      endif ! k >= 68: r * 5**d < 2**67 <= 2**(k - 1), below a half: 0
      if (q >= p10) then
         q = q - p10
         ip = ip + 1_int64
      endif
   endif
   nd = 0_int32
   do
      nd = nd + 1_int32
      dig(nd:nd) = achar(48 + int(mod(ip, 10_int64)))
      ip = ip / 10_int64
      if (ip == 0_int64) exit
   enddo
   do while (nd > 0_int32)
      call put(buf, n, dig(nd:nd))
      nd = nd - 1_int32
   enddo
   call put(buf, n, '.')
   do nd = d - 1_int32, 0_int32, -1_int32
      call put(buf, n, achar(48 + int(mod(q / 10_int64**nd, 10_int64))))
   enddo
   endsubroutine hub_fixed_text

   ! ---- quit -----------------------------------------------------------------------------------------------------------
   recursive subroutine hub_quit_click()
   !< `frame_close` (the close button of FIGURE's title bar, `fig_input_quit`): a request reported when the program
   !< confirms first, else the loop ends at the next begin. While the C++ loop runs, `fig_input_quit` (nothing when
   !< figure is not initialized).
   integer(c_int) :: old !< Previous value, or the status.

   if (.not. hub_loop_active()) then
      if (hub_mode() /= HUB_MODE_NONE) old = ref_input_quit()
      return
   endif
   if (SDL_GetAtomicInt(confirm_quit) /= 0_c_int) then
      old = SDL_SetAtomicInt(quit_requested, 1_c_int)
   else
      old = SDL_SetAtomicInt(quit_now, 1_c_int)
   endif
   endsubroutine hub_quit_click

   recursive subroutine hub_set_confirm_quit(on)
   !< `fig_set_confirm_quit`: a quit request is reported (`hub_quit_requested`) instead of ending the loop; off drops a
   !< request not yet read.
   logical, intent(in) :: on  !< Confirm first.
   integer(c_int)      :: old !< Previous value.

   if (.not. hub_loop_active()) then ! kept for the next init (and given to the C++ hub where it answers)
      if (REF_C_HUB) call ref_set_confirm_quit(merge(1_c_int, 0_c_int, on))
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its setting alone
   endif
   old = SDL_SetAtomicInt(confirm_quit, merge(1_c_int, 0_c_int, on))
   if (.not. on) old = SDL_SetAtomicInt(quit_requested, 0_c_int)
   endsubroutine hub_set_confirm_quit

   recursive function hub_confirm_quit() result(on)
   !< The Fortran loop's `st.confirm_quit`.
   logical :: on !< Confirm first.

   on = SDL_GetAtomicInt(confirm_quit) /= 0_c_int
   endfunction hub_confirm_quit

   recursive subroutine hub_quit()
   !< `fig_quit`, from any thread: the next begin ends the loop; from another thread than the loop's, it is woken.
   integer(c_int) :: old !< Previous value.

   if (.not. hub_loop_active()) then ! kept for the next init: its first begin ends the loop
      if (REF_C_HUB) call ref_quit()
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its quit alone
      old = SDL_SetAtomicInt(quit_now, 1_c_int)
      return
   endif
   old = SDL_SetAtomicInt(quit_now, 1_c_int)
   if (.not. on_main_thread()) call hub_wake()
   endsubroutine hub_quit

   recursive function hub_quit_requested() result(requested)
   !< `fig_quit_requested`: a quit request not yet read (read once); a request is an event: the frames that answer it
   !< are drawn.
   logical :: requested !< Requested.

   if (.not. hub_loop_active() .and. REF_C_HUB) then
      requested = ref_quit_requested() == 1_c_int
      return
   endif
   requested = SDL_SetAtomicInt(quit_requested, 0_c_int) /= 0_c_int
   if (requested) call hub_frames_at_least(3_c_int)
   endfunction hub_quit_requested

   recursive function hub_quit_now_take() result(quit)
   !< The Fortran loop's begin: `st.quit_now.exchange(false)`.
   logical :: quit !< The loop ends.

   quit = SDL_SetAtomicInt(quit_now, 0_c_int) /= 0_c_int
   endfunction hub_quit_now_take

   recursive function hub_request_quit() result(ends)
   !< A quit request of the window system (SDL's quit event, the window's close button), on the loop's thread: the
   !< request recorded when the program confirms first (`st.quit_requested = true`), else the loop ends now (`ends`:
   !< the begin that handles it opens no frame).
   logical        :: ends !< The loop ends.
   integer(c_int) :: old  !< Previous value.

   ends = SDL_GetAtomicInt(confirm_quit) == 0_c_int
   if (.not. ends) old = SDL_SetAtomicInt(quit_requested, 1_c_int)
   endfunction hub_request_quit

   ! ---- the style's derived state --------------------------------------------------------------------------------------
   recursive subroutine hub_style_put(clear, roles, has_roles, title_bar)
   !< The style engine's commit (the hub's `fig_style_state(1, ...)`): the derived state the loop reads; the listener told
   !< (`hub_set_style_listener`: the remote page's background).
   real(c_float),     intent(in) :: clear(3)                  !< The window's background.
   type(theme_color), intent(in) :: roles(0:ROLE_COUNT - 1)   !< The roles.
   logical,           intent(in) :: has_roles                 !< The roles are a palette's.
   real(c_float),     intent(in) :: title_bar                 !< FIGURE's title bar [logical pixels] (0 the menu bar's).

   style_clear = clear
   style_roles = roles
   style_has_roles = has_roles
   style_title_bar = title_bar
   if (associated(style_listener)) call style_listener(clear)
   endsubroutine hub_style_put

   recursive subroutine hub_set_style_listener(proc)
   !< The listener of the style's commits, registered by a loop's init after `hub_loop_start` and before its initial
   !< style (the remote loop: the page's background sent at each commit, `figure_remote::set_background`); forgotten at
   !< `hub_loop_stop`. The loop's thread only.
   procedure(hub_style_listener_fn) :: proc !< The listener.

   style_listener => proc
   endsubroutine hub_set_style_listener

   recursive subroutine hub_style_get(clear, roles, has_roles, title_bar)
   !< The style's derived state (`fig_style_state(0, ...)`), as the engine last committed it.
   real(c_float),     intent(out) :: clear(3)                 !< The window's background.
   type(theme_color), intent(out) :: roles(0:ROLE_COUNT - 1)  !< The roles.
   logical,           intent(out) :: has_roles                !< The roles are a palette's.
   real(c_float),     intent(out) :: title_bar                !< FIGURE's title bar [logical pixels] (0 the menu bar's).

   clear = style_clear
   roles = style_roles
   has_roles = style_has_roles
   title_bar = style_title_bar
   endsubroutine hub_style_get

   ! ---- the system's light or dark setting ----------------------------------------------------------------------------
   recursive function hub_input_system_theme(theme) result(status)
   !< `fig_input_system_theme` after the engine's checks: a test's setting, light (1), dark (2) or the system's (0),
   !< and the change flagged for the next frame.
   integer(c_int), intent(in) :: theme  !< 0, 1, 2.
   integer(c_int)             :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_system_theme(theme)
      else
         call hub_last_error_set('figure is not initialized')
         status = FIG_ERR_STATE
      endif
      return
   endif
   system_theme = merge(-1_c_int, theme, theme == 0_c_int)
   system_theme_changed = .true.
   status = FIG_OK
   endfunction hub_input_system_theme

   recursive function hub_system_theme() result(theme)
   !< The Fortran loop's `st.system_theme`: a test's light (1) or dark (2) setting; -1 the system's.
   integer(c_int) :: theme !< Setting.

   theme = system_theme
   endfunction hub_system_theme

   recursive function hub_system_theme_take() result(changed)
   !< The Fortran loop's begin: a test's change of the setting to handle now (`st.system_theme_changed`, cleared).
   logical :: changed !< Changed.

   changed = system_theme_changed
   system_theme_changed = .false.
   endfunction hub_system_theme_take

   ! ---- helpers --------------------------------------------------------------------------------------------------------
   recursive subroutine loop_reset()
   !< The loop's state as a fresh `state_t` and `capture_t` (the style's derived state and the settings made before init
   !< apart).

   mode = HUB_MODE_NONE
   window = c_null_ptr
   capture = .false.
   scale = 1.0_c_float
   in_frame = .false.
   system_theme = -1_c_int
   system_theme_changed = .false.
   endsubroutine loop_reset

   recursive function on_main_thread() result(yes)
   !< The caller is the loop's thread (`on_main_thread`).
   logical :: yes !< On the loop's thread.

   yes = int(SDL_GetCurrentThreadID(), c_intptr_t) == SDL_GetAtomicPointer(main_thread)
   endfunction on_main_thread

   recursive subroutine put(buf, n, text)
   !< `text` appended to `buf` at `n`; what does not fit is dropped.
   character(len=*), intent(inout) :: buf  !< Buffer.
   integer(int32),   intent(inout) :: n    !< Characters in use.
   character(len=*), intent(in)    :: text !< Text.
   integer(int32)                  :: k    !< Characters copied.

   k = min(len(text, int32), len(buf, int32) - n)
   if (k <= 0_int32) return
   buf(n + 1_int32:n + k) = text(1:k)
   n = n + k
   endsubroutine put

   recursive subroutine put_stderr(text)
   !< `text` written on standard error (descriptor 2) by C's `write`, until all of it is written or it fails.
   character(len=*), intent(in) :: text !< Bytes.
   integer(int32)               :: done !< Written so far.
#ifdef _WIN32
   integer(c_int)               :: w    !< Written by one call.
#else
   integer(c_intptr_t)          :: w    !< Written by one call.
#endif

   done = 0_int32
   do while (done < len(text, int32))
#ifdef _WIN32
      w = c_write(2_c_int, text(done + 1_int32:), int(len(text, int32) - done, c_int))
#else
      w = c_write(2_c_int, text(done + 1_int32:), int(len(text, int32) - done, c_size_t))
#endif
      if (w <= 0) return
      done = done + int(w, int32)
   enddo
   endsubroutine put_stderr
endmodule figure_hub_state
