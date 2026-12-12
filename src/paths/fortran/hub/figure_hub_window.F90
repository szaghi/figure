!< figure_hub_window, the Fortran loop's window mode: SDL's video, the window, its GL context, events, the GPU's frame.
module figure_hub_window
!< figure_hub_window, the Fortran loop's window mode: SDL's video, the window, its GL context, events, the GPU's frame.
!<
!< szaghi/figure#15 G3, H5. Path-only, below the seam `figure_hub_loop`, which calls it in window mode only, at the
!< places below; native/figure_native.cpp's window branches, word for word, in its order. These procedures are the
!< interface the loop is written against: unreachable while `figure_hub_loop`'s `WINDOW_LOOP` is false (a window is the
!< hub's, `fig_init`), every function failing ("figure_hub_window: no window loop in this build") and every subroutine
!< doing nothing.
!<
!< The loop's order (figure_hub_loop's `window_start`, `loop_begin_frame`, `loop_end_frame`, `loop_shutdown`):
!<
!< - init (2416-2522): the loop's checks (mode, size, the FIGURE_CAPTURE_HEADLESS redirect), then `win_init`; the frame
!<   options consumed by the loop whatever `win_init`'s outcome (the C++ keeps them when `SDL_Init` fails); the
!<   contexts made (`create_contexts`); `win_backends_init`; on its failure the contexts destroyed, `win_shutdown`, and
!<   the C++'s message; then the link opened kept empty, `hub_set_waker(win_waker)`, `hub_loop_start`, the window and
!<   the content scale `win_init` gave set into figure_hub_state (`hub_loop_start` resets them), the capture,
!<   `textures_device(win_texture_create, win_texture_update, win_texture_destroy)`, the hub's mirror (mode 1) and
!<   hooks, the file browser, the title, `frame_init`, the initial style;
!< - begin (3343-3410), after the shared head (task, frame open, `quit_now`, a test's system theme, the capture's
!<   count): `win_begin_wait(idle, max_wait_ms, running, got, theme_changed)`; the loop then calls the style engine's
!<   `system_hook` when `theme_changed` (handled there, after the events polled, instead of inside the poll: nothing
!<   the events do reads the style), takes `quit_now` (`running` 0), returns when `running` is 0, counts the frames
!<   (`got`: `frames_at_least(3)`, else `frame_without_event`), and calls `win_new_frame`; then the shared tail (items,
!<   test input, drops, application layer, layout, fallback fonts, `NewFrame`, FIGURE's bar, the scope record);
!< - end (3447-3487), after the shared head (scope end, bar, browser, message boxes, notifications, `Render`):
!<   `win_present`;
!< - shutdown (3489-3525): after the application layer, the parts linked, the processes and a frame left open, the
!<   bar's icon texture released (figure_hub_frame's), `textures_release` (each user texture's `win_texture_destroy`),
!<   `win_backends_shutdown`; the contexts destroyed, the items and the test input reset; `win_shutdown`; then the
!<   state forgotten.
!<
!< What each procedure does:
!<
!< - `win_init(title, width, height, vsync, decorations, window, scale)`: 2430-2490 under one FP hold
!<   (figure_hub_fp's `fp_held_call`): `SDL_SetMainReady`, `SDL_Init(SDL_INIT_VIDEO)`, drops enabled, the waker's SDL
!<   atomic set (`sdl_events`), the GL attributes (`#version 150` forward-compatible 3.2 core on macOS, `#version 130`
!<   3.0 core elsewhere; double buffer, no depth, 8 stencil bits), figure_hub_capture's `capture_setup`, the content
!<   scale (`SDL_GetDisplayContentScale` of the primary display; 1 when not positive or under a capture), the window
!<   (`title`, `int(width * scale)` x `int(height * scale)`, OpenGL, resizable, hidden, high pixel density, borderless
!<   when `decorations` is 1), its GL context made current, the swap interval (`vsync`), its 11 GL procedures loaded,
!<   centred, the hit test (`win_hit_test`) when `decorations` is 1, shown. `window` the SDL_Window* and `scale` the
!<   content scale; on a failure what it made is released and the C++'s message set ("SDL_Init: ...",
!<   "SDL_CreateWindow: ...", "SDL_GL_CreateContext: ...").
!< - `win_backends_init(open_in_shell)`: 2493-2514 and 2519-2522, the contexts made: the style scaled (`ScaleAllSizes`,
!<   `FontScaleDpi`), Dear ImGui's SDL3 platform back end (`InitForOpenGL`), the GL renderer (figure_renderer's), then
!<   `open_in_shell` (the loop's `bind(C)` opener: it keeps the link, then calls `win_open_url` unless a capture runs)
!<   made the platform's link opener after the back end's; the redraw statistics started (FIGURE_DEBUG_REDRAW). When
!<   the renderer cannot start: the platform back end shut down, `FIG_ERR_FAILED` returned and no message set (the
!<   loop sets "the OpenGL 3 renderer could not start (a GL function missing)" after `win_shutdown`).
!< - `win_begin_wait(idle, max_wait_ms, running, got, theme_changed)`: 3343-3386: the redraw statistics' mark; the
!<   wake-up reset (`hub_wake_reset`); when `idle` (the loop's lazy condition: lazy, no frame left, no capture, the
!<   test's queue empty) a wait of at most `max_wait_ms` for an event; FIGURE_DEBUG_WAKE's "frame" line
!<   (`window: %s %.3f s (max_wait %d ms), frames left %d: ` and the reason, `%.3f` by `hub_fixed_text`, the frames
!<   left read before the wait); every
!<   event polled and handled: Dear ImGui's back end unless a capture runs, a system theme change (`theme_changed`,
!<   only when no test's setting overrides it: `hub_system_theme() < 0`), a dropped file unless a capture runs
!<   (figure_hub_input's `in_drop_path`), SDL's quit or the window's close (`hub_request_quit`: `running` 0 when the
!<   loop ends); `got` an event was handled.
!< - `win_new_frame()`: 3389-3410 after the frames counted: a minimized window sleeps 10 ms; the statistics' wait;
!<   the GL renderer's new frame (held); under a capture the display's size and frame buffer scale from the window and
!<   figure_hub_capture's `capture_frame_input`, else the back end's new frame.
!< - `win_present()`: 3447-3487 after `Render`: the viewport, the clear colour (figure_hub_state's `hub_style_get`), the
!<   GL renderer's draw (held); when the capture writes this frame (`capture_due`) or a picture is asked
!<   (figure_hub_pictures' `pic_due`), the back buffer read back once (held) into `pic_buffer` (rows flipped to the
!<   top, size `int(DisplaySize * scale)`), `capture_write`, `pic_write`; `capture_frame_drawn`; the swap (held); the
!<   statistics.
!< - `win_backends_shutdown()`: 3502-3513's renderer and back end shut down (held); `win_shutdown()`: 3519-3525, the
!<   waker's atomic cleared, the GL context, the window, `SDL_Quit` (held).
!< - the textures' device (registered by the loop): `win_texture_create` (3550-3564: a GL texture, its filter, clamped,
!<   RGBA storage; "glGenTextures returned no texture"), `win_texture_update` (3583-3589: the rows uploaded as given),
!<   `win_texture_destroy` (3641-3643, `glDeleteTextures`); all held.
!< - for figure_hub_frame: `win_icon_texture(rgba, width, height, tex)` (the bar's icon uploaded into GL texture `tex`,
!<   made when 0, linear; 2803-2814), `win_set_icon(rgba, width, height)` (`set_window_icon`: `SDL_CreateSurfaceFrom`,
!<   `SDL_SetWindowIcon`, `SDL_DestroySurface`, and its message); `win_texture_destroy` releases the icon's texture.
!< - for the loop: `win_set_title(text)` (`SDL_SetWindowTitle`, "SDL_SetWindowTitle: ..."), `win_open_url(ctx, url)`
!<   (the back end's opener kept by `win_backends_init`, `SDL_OpenURL`), `win_waker` (figure_hub_state's waker: an
!<   `SDL_EVENT_USER` pushed while the atomic is set; any thread, no allocation).
!<
!< Every procedure is `recursive`; the SDL callbacks (`win_hit_test`) are `bind(C)`, use a stack event and allocate
!< nothing. It uses neither the style engine nor figure_hub_frame nor figure_hub_loop (which use it).
use, intrinsic :: iso_c_binding, only : c_bool, c_float, c_funptr, c_int, c_long_long, c_null_ptr, c_ptr
use figure_c_native, only : FIG_ERR_FAILED
use figure_os_sdl, only : os_fail

implicit none
private
public :: win_init, win_backends_init, win_begin_wait, win_new_frame, win_present, win_backends_shutdown, win_shutdown
public :: win_texture_create, win_texture_update, win_texture_destroy, win_icon_texture, win_set_icon
public :: win_set_title, win_open_url, win_waker

character(len=*), parameter :: NONE = 'figure_hub_window: no window loop in this build' !< The stubs' message.

contains
   ! ---- the lifecycle ----------------------------------------------------------------------------------------------
   recursive function win_init(title, width, height, vsync, decorations, window, scale) result(status)
   !< SDL's video, the window and its GL context, current and shown (2430-2490).
   character(len=*), intent(in)  :: title       !< The window's title.
   integer(c_int),   intent(in)  :: width       !< Width [logical pixels].
   integer(c_int),   intent(in)  :: height      !< Height [logical pixels].
   integer(c_int),   intent(in)  :: vsync       !< 1: vsync.
   integer(c_int),   intent(in)  :: decorations !< 0 native, 1 FIGURE's (borderless, the hit test).
   type(c_ptr),      intent(out) :: window      !< SDL_Window*.
   real(c_float),    intent(out) :: scale       !< The content scale (1 under a capture).
   integer(c_int)                :: status      !< Status.

   window = c_null_ptr
   scale = 1.0_c_float
   status = os_fail(FIG_ERR_FAILED, NONE)
   endfunction win_init

   recursive function win_backends_init(open_in_shell) result(status)
   !< The style scaled, the platform back end, the GL renderer, the link opener (2493-2522); the contexts made.
   type(c_funptr), intent(in) :: open_in_shell !< The loop's opener (`Platform_OpenInShellFn`).
   integer(c_int)             :: status        !< Status (a failure sets no message).

   status = FIG_ERR_FAILED
   endfunction win_backends_init

   recursive subroutine win_begin_wait(idle, max_wait_ms, running, got, theme_changed)
   !< The wait (when idle), the events polled and handled (3343-3386).
   logical,        intent(in)    :: idle          !< The loop may wait.
   integer(c_int), intent(in)    :: max_wait_ms   !< The longest wait [ms].
   integer(c_int), intent(inout) :: running       !< Set to 0 when a quit request ends the loop.
   logical,        intent(out)   :: got           !< An event was handled.
   logical,        intent(out)   :: theme_changed !< The system's theme changed (no test's setting overrides it).

   got = .false.
   theme_changed = .false.
   endsubroutine win_begin_wait

   recursive subroutine win_new_frame()
   !< The renderer's and the back end's new frame, or the capture's input (3389-3410).
   endsubroutine win_new_frame

   recursive subroutine win_present()
   !< The frame drawn by the GPU, its pictures read back, the swap (3447-3487).
   endsubroutine win_present

   recursive subroutine win_backends_shutdown()
   !< The GL renderer and the platform back end shut down (3502-3513), before the contexts go.
   endsubroutine win_backends_shutdown

   recursive subroutine win_shutdown()
   !< The waker's atomic cleared, the GL context, the window, SDL_Quit (3519-3525), after the contexts went.
   endsubroutine win_shutdown

   ! ---- the textures' device ---------------------------------------------------------------------------------------
   recursive function win_texture_create(width, height, smooth, id) result(status)
   !< A GL texture (3550-3564): its name.
   integer(c_int),       intent(in)  :: width  !< Width [pixels].
   integer(c_int),       intent(in)  :: height !< Height [pixels].
   integer(c_int),       intent(in)  :: smooth !< 1: linear filtering, 0 nearest.
   integer(c_long_long), intent(out) :: id     !< Its GL name.
   integer(c_int)                    :: status !< Status.

   id = 0_c_long_long
   status = os_fail(FIG_ERR_FAILED, NONE)
   endfunction win_texture_create

   recursive subroutine win_texture_update(id, width, height, rgba, smooth)
   !< A GL texture's pixels uploaded (3583-3589).
   integer(c_long_long), intent(in) :: id     !< Its GL name.
   integer(c_int),       intent(in) :: width  !< Width [pixels].
   integer(c_int),       intent(in) :: height !< Height [pixels].
   type(c_ptr),          intent(in) :: rgba   !< Pixels, RGBA, rows from the top.
   integer(c_int),       intent(in) :: smooth !< 1: linear filtering (not used: the texture's own).
   endsubroutine win_texture_update

   recursive subroutine win_texture_destroy(id)
   !< A GL texture released.
   integer(c_long_long), intent(in) :: id !< Its GL name.
   endsubroutine win_texture_destroy

   recursive subroutine win_icon_texture(rgba, width, height, tex)
   !< The title bar's icon uploaded into GL texture `tex` (made when 0), linear (2803-2814).
   type(c_ptr),          intent(in)    :: rgba   !< Pixels, RGBA, rows from the top.
   integer(c_int),       intent(in)    :: width  !< Width [pixels].
   integer(c_int),       intent(in)    :: height !< Height [pixels].
   integer(c_long_long), intent(inout) :: tex    !< Its GL name (0: a new one).
   endsubroutine win_icon_texture

   recursive function win_set_icon(rgba, width, height) result(status)
   !< The window's icon for the system (`set_window_icon`).
   type(c_ptr),    intent(in) :: rgba   !< Pixels, RGBA, rows from the top.
   integer(c_int), intent(in) :: width  !< Width [pixels].
   integer(c_int), intent(in) :: height !< Height [pixels].
   integer(c_int)             :: status !< Status.

   status = os_fail(FIG_ERR_FAILED, NONE)
   endfunction win_set_icon

   ! ---- the title, the links, the waker ----------------------------------------------------------------------------
   recursive function win_set_title(text) result(status)
   !< The window's title shown (`SDL_SetWindowTitle`).
   character(len=*), intent(in) :: text   !< Title.
   integer(c_int)               :: status !< Status.

   status = os_fail(FIG_ERR_FAILED, NONE)
   endfunction win_set_title

   recursive function win_open_url(ctx, url) result(opened)
   !< A link opened by the platform back end's opener (`SDL_OpenURL`).
   type(c_ptr), intent(in) :: ctx    !< ImGuiContext.
   type(c_ptr), intent(in) :: url    !< The link, NUL-terminated.
   logical(c_bool)         :: opened !< Opened.

   opened = .false._c_bool
   endfunction win_open_url

   recursive subroutine win_waker()
   !< figure_hub_state's waker in window mode: an `SDL_EVENT_USER` pushed while SDL's events run (any thread).
   endsubroutine win_waker
endmodule figure_hub_window
