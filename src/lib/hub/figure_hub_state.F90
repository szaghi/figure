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
procedure(hub_clock_fn), pointer, save :: clock => null() !< The loop's clock (`fig_time`).
procedure(hub_waker_fn), pointer, save :: waker => null() !< What `hub_wake` sends (none headless).
procedure(hub_style_listener_fn), pointer, save :: style_listener => null() !< Told each style's commit.
! The style's derived state (the engine's, at each commit)

interface
   module recursive subroutine hub_loop_start(m, now)
   !< The Fortran loop starts in mode `m` on this thread (`loop_starts`): its state fresh (the style's derived state
   !< kept: the engine hands it over as the contexts are made; the settings made before init kept: confirm-quit, a
   !< quit, the frames asked for, which a window's and a remote init set to 3 as the C++'s), no wake-up pending,
   !< FIGURE_DEBUG_WAKE read, `now` its clock (kept after `hub_loop_stop`: a thread may still be logging).
   integer(c_int), intent(in) :: m    !< HUB_MODE_*.
   procedure(hub_clock_fn)    :: now  !< The clock (`fig_time`).
   endsubroutine hub_loop_start

   module recursive subroutine hub_loop_stop()
   !< The Fortran loop ends (`fig_shutdown`'s `st = state_t{}`, `cap = capture_t{}`): every query to the hub again.
   endsubroutine hub_loop_stop

   module recursive subroutine hub_settings_forget()
   !< The settings made before init forgotten (the C++'s shutdown, `st = state_t{}`, in any state): confirm-quit, a
   !< quit or a quit request not yet read, the frames asked for (3).
   endsubroutine hub_settings_forget

   module recursive function hub_generation() result(g)
   !< The application the caches of a session belong to (native/figure_markdown.cpp's `fig_markdown_generation`): 1
   !< until the first session ends, then one more at each `hub_loop_stop` (Markdown's images' textures go with it).
   integer(c_int) :: g !< Generation.
   endfunction hub_generation

   module recursive function hub_loop_active() result(on)
   !< The Fortran loop runs: its state answers.
   logical :: on !< Running.
   endfunction hub_loop_active

   module recursive function hub_mode() result(m)
   !< `fig_mode`: 0 none, 1 window, 2 headless, 3 remote.
   integer(c_int) :: m !< Mode.
   endfunction hub_mode

   module recursive function hub_window_handle() result(w)
   !< `fig_window_handle`: the SDL window (window mode), or NULL.
   type(c_ptr) :: w !< SDL_Window*.
   endfunction hub_window_handle

   module recursive function hub_capture_on() result(on)
   !< `fig_capture_on`: a capture (FIGURE_CAPTURE) runs.
   logical :: on !< On.
   endfunction hub_capture_on

   module recursive function hub_content_scale() result(s)
   !< `fig_content_scale`: the display's content scale.
   real(c_double) :: s !< Scale.
   endfunction hub_content_scale

   module recursive function hub_in_frame() result(yes)
   !< A frame is open (`st.in_frame`; while the C++ loop runs, Dear ImGui's frame scope).
   logical :: yes !< In a frame.
   endfunction hub_in_frame

   module recursive subroutine hub_set_window_handle(w)
   !< The Fortran loop's window.
   type(c_ptr), intent(in) :: w !< SDL_Window*, or NULL.
   endsubroutine hub_set_window_handle

   module recursive subroutine hub_set_capture_on(on)
   !< The Fortran loop's capture runs.
   logical, intent(in) :: on !< On.
   endsubroutine hub_set_capture_on

   module recursive subroutine hub_set_content_scale(s)
   !< The Fortran loop's content scale.
   real(c_float), intent(in) :: s !< Scale.
   endsubroutine hub_set_content_scale

   module recursive subroutine hub_set_in_frame(yes)
   !< The Fortran loop's frame is open (between its begin and end).
   logical, intent(in) :: yes !< Open.
   endsubroutine hub_set_in_frame

   module recursive subroutine hub_frames_at_least(n)
   !< `frames_at_least`: at least `n` more frames, from any thread; a compare-and-swap maximum, so that concurrent
   !< requests keep the largest and an event never lowers a request. While the Fortran loop does not run, kept for the
   !< next init; where the C++ hub answers, `fig_request_frames` too (while the C++ loop runs, it alone).
   integer(c_int), intent(in) :: n   !< Frames.
   endsubroutine hub_frames_at_least

   module recursive subroutine hub_frame_without_event()
   !< `frame_without_event`: the Fortran loop began a frame without an event: one frame fewer to draw, never below 0, a
   !< request raised meanwhile by another thread kept.
   endsubroutine hub_frame_without_event

   module recursive function hub_frames_left() result(n)
   !< The Fortran loop's frames still to draw (`st.frames_left`).
   integer(c_int) :: n !< Frames.
   endfunction hub_frames_left

   module recursive subroutine hub_request_frames(n)
   !< `fig_request_frames`, from any thread: at least `n` more frames, the first at once (from the loop's thread its
   !< next begin does not wait; from another, a lazy loop waiting for input stops waiting).
   integer(c_int), intent(in) :: n !< Frames.
   endsubroutine hub_request_frames

   module recursive subroutine hub_app_wake()
   !< `fig_app_wake` (app%wake), from any thread: the next frame starts without waiting for input or max_wait.
   endsubroutine hub_app_wake

   module recursive subroutine hub_wake()
   !< `fig_wake`, from any thread: one wake-up per wait (the others merged), logged with FIGURE_DEBUG_WAKE, then sent
   !< by the waker the loop registered (`hub_set_waker`: a window's SDL event, the remote server's datagram); a
   !< headless loop never waits and registers none: nothing is sent.
   endsubroutine hub_wake

   module recursive subroutine hub_set_waker(proc)
   !< The waker `hub_wake` calls, registered by a window's or remote init before `hub_loop_start` (a thread may wake
   !< the loop as soon as it runs); never unregistered, as the clock: a thread waking as the loop ends still reads a
   !< procedure, which checks by itself that its loop can be woken.
   procedure(hub_waker_fn) :: proc !< The waker.
   endsubroutine hub_set_waker

   module recursive subroutine hub_wake_reset()
   !< A wait of the Fortran loop begins (`woken = false`): the next wake-up is sent.
   endsubroutine hub_wake_reset

   module recursive function hub_debug_wake() result(on)
   !< FIGURE_DEBUG_WAKE was set when the Fortran loop started (false while it does not run).
   logical :: on !< Logging.
   endfunction hub_debug_wake

   module recursive subroutine hub_wake_log(what, detail)
   !< `wake_log`: `figure wake: <fig_time as %.6f> <what> <detail>` and a line feed, written whole on standard error.
   character(len=*), intent(in) :: what    !< What happened.
   character(len=*), intent(in) :: detail  !< Its detail.
   endsubroutine hub_wake_log

   module recursive subroutine hub_seconds_text(t, buf, n)
   !< `t` as C's `%.6f` appended to `buf` at `n` (`hub_fixed_text` with 6 decimals). Any thread.
   real(real64),     intent(in)    :: t   !< Value.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(int32),   intent(inout) :: n   !< Characters in use.
   endsubroutine hub_seconds_text

   module recursive subroutine hub_fixed_text(t, decimals, buf, n)
   !< `t` as C's `%.<decimals>f` appended to `buf` at `n`, for 1 to 6 decimals (others taken as the nearest of them):
   !< glibc's text, the exact binary value correctly rounded to the decimals, ties to even; "-" for a negative value or
   !< zero, "inf", "nan"; for `|t| < 2**63`; what does not fit is dropped. Integers only, no shared state: any thread.
   real(real64),     intent(in)    :: t        !< Value.
   integer(int32),   intent(in)    :: decimals !< Decimals (1 to 6).
   character(len=*), intent(inout) :: buf      !< Buffer.
   integer(int32),   intent(inout) :: n        !< Characters in use.
   endsubroutine hub_fixed_text

   module recursive subroutine hub_quit_click()
   !< `frame_close` (the close button of FIGURE's title bar, `fig_input_quit`): a request reported when the program
   !< confirms first, else the loop ends at the next begin. While the C++ loop runs, `fig_input_quit` (nothing when
   !< figure is not initialized).
   endsubroutine hub_quit_click

   module recursive subroutine hub_set_confirm_quit(on)
   !< `fig_set_confirm_quit`: a quit request is reported (`hub_quit_requested`) instead of ending the loop; off drops a
   !< request not yet read.
   logical, intent(in) :: on  !< Confirm first.
   endsubroutine hub_set_confirm_quit

   module recursive function hub_confirm_quit() result(on)
   !< The Fortran loop's `st.confirm_quit`.
   logical :: on !< Confirm first.
   endfunction hub_confirm_quit

   module recursive subroutine hub_quit()
   !< `fig_quit`, from any thread: the next begin ends the loop; from another thread than the loop's, it is woken.
   endsubroutine hub_quit

   module recursive function hub_quit_requested() result(requested)
   !< `fig_quit_requested`: a quit request not yet read (read once); a request is an event: the frames that answer it
   !< are drawn.
   logical :: requested !< Requested.
   endfunction hub_quit_requested

   module recursive function hub_quit_now_take() result(quit)
   !< The Fortran loop's begin: `st.quit_now.exchange(false)`.
   logical :: quit !< The loop ends.
   endfunction hub_quit_now_take

   module recursive function hub_request_quit() result(ends)
   !< A quit request of the window system (SDL's quit event, the window's close button), on the loop's thread: the
   !< request recorded when the program confirms first (`st.quit_requested = true`), else the loop ends now (`ends`:
   !< the begin that handles it opens no frame).
   logical        :: ends !< The loop ends.
   endfunction hub_request_quit

   module recursive subroutine hub_style_put(clear, roles, has_roles, title_bar)
   !< The style engine's commit (the hub's `fig_style_state(1, ...)`): the derived state the loop reads; the listener told
   !< (`hub_set_style_listener`: the remote page's background).
   real(c_float),     intent(in) :: clear(3)                  !< The window's background.
   type(theme_color), intent(in) :: roles(0:ROLE_COUNT - 1)   !< The roles.
   logical,           intent(in) :: has_roles                 !< The roles are a palette's.
   real(c_float),     intent(in) :: title_bar                 !< FIGURE's title bar [logical pixels] (0 the menu bar's).
   endsubroutine hub_style_put

   module recursive subroutine hub_set_style_listener(proc)
   !< The listener of the style's commits, registered by a loop's init after `hub_loop_start` and before its initial
   !< style (the remote loop: the page's background sent at each commit, `figure_remote::set_background`); forgotten at
   !< `hub_loop_stop`. The loop's thread only.
   procedure(hub_style_listener_fn) :: proc !< The listener.
   endsubroutine hub_set_style_listener

   module recursive subroutine hub_style_get(clear, roles, has_roles, title_bar)
   !< The style's derived state (`fig_style_state(0, ...)`), as the engine last committed it.
   real(c_float),     intent(out) :: clear(3)                 !< The window's background.
   type(theme_color), intent(out) :: roles(0:ROLE_COUNT - 1)  !< The roles.
   logical,           intent(out) :: has_roles                !< The roles are a palette's.
   real(c_float),     intent(out) :: title_bar                !< FIGURE's title bar [logical pixels] (0 the menu bar's).
   endsubroutine hub_style_get

   module recursive function hub_input_system_theme(theme) result(status)
   !< `fig_input_system_theme` after the engine's checks: a test's setting, light (1), dark (2) or the system's (0),
   !< and the change flagged for the next frame.
   integer(c_int), intent(in) :: theme  !< 0, 1, 2.
   integer(c_int)             :: status !< Status.
   endfunction hub_input_system_theme

   module recursive function hub_system_theme() result(theme)
   !< The Fortran loop's `st.system_theme`: a test's light (1) or dark (2) setting; -1 the system's.
   integer(c_int) :: theme !< Setting.
   endfunction hub_system_theme

   module recursive function hub_system_theme_take() result(changed)
   !< The Fortran loop's begin: a test's change of the setting to handle now (`st.system_theme_changed`, cleared).
   logical :: changed !< Changed.
   endfunction hub_system_theme_take
endinterface
endmodule figure_hub_state
