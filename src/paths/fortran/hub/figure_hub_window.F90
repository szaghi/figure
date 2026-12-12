!< figure_hub_window, the Fortran loop's window mode: SDL's video, the window, its GL context, events, the GPU's frame.
module figure_hub_window
!< figure_hub_window, the Fortran loop's window mode: SDL's video, the window, its GL context, events, the GPU's frame.
!<
!< szaghi/figure#15 G3, H5. Path-only, below the seam `figure_hub_loop`, which calls it in window mode only, at the
!< places below; native/figure_native.cpp's window branches, word for word, in its order (the line numbers are its, at
!< fdb045f).
!<
!< The loop's order (figure_hub_loop's `window_start`, `loop_begin_frame`, `loop_end_frame`, `loop_shutdown`):
!<
!< - init (2416-2522): the loop's checks (mode, size, the FIGURE_CAPTURE_HEADLESS redirect), then `win_init`; the frame
!<   options consumed by the loop; the contexts made (`create_contexts`); `win_backends_init`; on its failure the
!<   contexts destroyed, `win_shutdown`, and the C++'s message; then the link opened kept empty,
!<   `hub_set_waker(win_waker)`, `hub_loop_start`, the window and the content scale `win_init` gave set into
!<   figure_hub_state, the capture, `textures_device(win_texture_create, win_texture_update, win_texture_destroy)`, the
!<   hub's mirror (mode 1) and hooks, the file browser, the title, `frame_init`, the initial style;
!< - begin (3343-3410), after the shared head (task, frame open, `quit_now`, a test's system theme, the capture's
!<   count): `win_begin_wait(idle, max_wait_ms, running, got, theme_changed)`; the loop then calls the style engine's
!<   `system_hook` when `theme_changed` (handled there, after the events polled, instead of inside the poll: nothing
!<   the events do reads the style), takes `quit_now` (`running` 0), returns when `running` is 0, counts the frames
!<   (`got`: `frames_at_least(3)`, else `frame_without_event`), and calls `win_new_frame`; then the shared tail (items,
!<   test input, drops, application layer, layout, fallback fonts, `NewFrame`, FIGURE's bar, the scope record);
!< - end (3447-3487), after the shared head (scope end, bar, browser, message boxes, notifications, `Render`):
!<   `win_present`;
!< - shutdown (3489-3525): after the application layer, the parts linked, the processes and a frame left open, the
!<   bar's icon texture released (figure_hub_frame's `frame_release_gl`), `textures_release` (each user texture's
!<   `win_texture_destroy`), `win_backends_shutdown`; the contexts destroyed, the items and the test input reset;
!<   `win_shutdown`; then the state forgotten.
!<
!< What each procedure does:
!<
!< - `win_init(title, width, height, vsync, decorations, hit_test, window, scale)`: 2430-2490, after `SDL_Init` under
!<   one FP hold (figure_hub_fp's `fp_held_call`): `SDL_SetMainReady`, `SDL_Init(SDL_INIT_VIDEO)`, drops enabled, the
!<   waker's SDL atomic set (`sdl_events`), the GL attributes (`#version 150` forward-compatible 3.2 core on macOS,
!<   `#version 130` 3.0 core elsewhere; double buffer, no depth, 8 stencil bits), figure_hub_capture's
!<   `capture_setup`, the content scale (`SDL_GetDisplayContentScale` of the primary display; 1 when not positive or
!<   under a capture), the window (`title`, `int(width * scale)` x `int(height * scale)`, OpenGL, resizable, hidden,
!<   high pixel density, borderless when `decorations` is 1), its GL context made current, the swap interval
!<   (`vsync`), its 11 GL procedures loaded, centred, the hit test (`hit_test`: figure_hub_frame's `frame_hit_test`,
!<   which reads the bar's geometry) when `decorations` is 1, shown. `window` the SDL_Window* and `scale` the content
!<   scale; on a failure what it made is released and the C++'s message set ("SDL_Init: ...",
!<   "SDL_CreateWindow: ...", "SDL_GL_CreateContext: ...").
!< - `win_backends_init(open_in_shell)`: 2493-2514 and 2519-2522 (held), the contexts made: the style scaled
!<   (`ScaleAllSizes`, `FontScaleDpi`), Dear ImGui's SDL3 platform back end (`InitForOpenGL`), the GL renderer
!<   (figure_renderer's `renderer_gl_init`), then `open_in_shell` (the loop's `bind(C)` opener: it keeps the link, then
!<   calls `win_open_url` unless a capture runs) made the platform's link opener after the back end's; the redraw
!<   statistics started (FIGURE_DEBUG_REDRAW). When the renderer cannot start: the platform back end shut down,
!<   `FIG_ERR_FAILED` returned and no message set (the loop sets "the OpenGL 3 renderer could not start (a GL function
!<   missing)" after `win_shutdown`).
!< - `win_begin_wait(idle, max_wait_ms, running, got, theme_changed)`: 3343-3386: the redraw statistics' mark; the
!<   wake-up reset (`hub_wake_reset`); when `idle` (the loop's lazy condition: lazy, no frame left, no capture, the
!<   test's queue empty) a wait of at most `max_wait_ms` for an event; FIGURE_DEBUG_WAKE's "frame" line
!<   (`window: %s %.3f s (max_wait %d ms), frames left %d: ` and the reason, `%.3f` by `hub_fixed_text`, the frames
!<   left read before the wait); every event polled and handled: Dear ImGui's back end unless a capture runs, a system
!<   theme change (`theme_changed`, only when no test's setting overrides it: `hub_system_theme() < 0`), a dropped file
!<   unless a capture runs (figure_hub_input's `in_drop_path`), SDL's quit or the window's close (`hub_request_quit`:
!<   `running` 0 when the loop ends); `got` an event was handled.
!< - `win_new_frame()`: 3389-3410 after the frames counted: a minimized window sleeps 10 ms; the statistics' wait;
!<   the GL renderer's new frame (held); under a capture the display's size and frame buffer scale from the window and
!<   figure_hub_capture's `capture_frame_input`, else the back end's new frame.
!< - `win_present()`: 3447-3487 after `Render`: the viewport, the clear colour (figure_hub_state's `hub_style_get`), the
!<   GL renderer's draw (held); when the capture writes this frame (`capture_due`) or a picture is asked
!<   (figure_hub_pictures' `pic_due`), the back buffer read back once (held, `gl_read`: 706-713) into `pic_buffer`
!<   (rows flipped to the top, size `int(DisplaySize * scale)`, truncated), `capture_write`, `pic_write`;
!<   `capture_frame_drawn`; the swap (held); the statistics.
!< - `win_backends_shutdown()`: 3502-3513's renderer and back end shut down (held); `win_shutdown()`: 3519-3525, the
!<   waker's atomic cleared, the GL context, the window, `SDL_Quit` (held).
!< - the textures' device (registered by the loop): `win_texture_create` (3550-3564: a GL texture, its filter, clamped,
!<   RGBA storage; "glGenTextures returned no texture"), `win_texture_update` (3583-3589: the rows uploaded as given),
!<   `win_texture_destroy` (3641-3643, `glDeleteTextures`); all held.
!< - for figure_hub_frame: `win_icon_texture(rgba, width, height, tex)` (the bar's icon uploaded into GL texture `tex`,
!<   made when 0, linear; 2803-2814), `win_set_icon(rgba, width, height)` (`set_window_icon`: `SDL_CreateSurfaceFrom`,
!<   `SDL_SetWindowIcon`, `SDL_DestroySurface`, and its message); `win_texture_destroy` releases the icon's texture.
!< - for the loop: `win_set_title(text)` (`SDL_SetWindowTitle`, "SDL_SetWindowTitle: ..."), `win_open_url(ctx, url)`
!<   (what the back end's opener does: `SDL_OpenURL`), `win_waker` (figure_hub_state's waker: an `SDL_EVENT_USER`
!<   pushed while the atomic is set; any thread, no allocation); for the style engine `win_system_dark` (SDL's setting:
!<   anything but light is dark).
!<
!< FIGURE_DEBUG_REDRAW's statistics (343-357, 612-626): once a second, at a wait's start, the frames, the waits that
!< timed out, the events by type and the time waiting, building, rendering and swapping, one line on standard error;
!< the events by type kept in a fixed sorted table (no allocation), the line built in a fixed buffer.
!<
!< The GL procedures are loaded through `SDL_GL_GetProcAddress` and called through procedure pointers, a pointer
!< argument given as an integer of its size (figure_render_gl3's rule for nvfortran 26.9). The read-back's staging
!< buffer is a grow-only module array. Every procedure is `recursive`; the SDL callback (the waker) uses a stack event
!< and allocates nothing. It uses neither the style engine nor figure_hub_frame nor figure_hub_loop (which use it).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_procpointer, c_float, c_funptr, &
                                        c_int, c_int32_t, c_int64_t, c_intptr_t, c_loc, c_long_long, c_null_char,   &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64
use figure_c_native, only : FIG_ERR_FAILED, FIG_OK
use figure_core_loop, only : core_io_display_size, core_io_framebuffer_scale, core_io_view,                  &
                             core_platform_open_in_shell, core_platform_window_event, core_platform_window_init, &
                             core_platform_window_new_frame, core_platform_window_shutdown, core_style_scale_dpi
use figure_hub_capture, only : capture_due, capture_frame_drawn, capture_frame_input, capture_on, capture_setup, &
                               capture_stderr, capture_write
use figure_hub_fp, only : fp_held_call
use figure_hub_input, only : in_drop_path
use figure_hub_leaves, only : hub_time
use figure_hub_pictures, only : pic_buffer, pic_due, pic_write
use figure_hub_state, only : hub_debug_wake, hub_fixed_text, hub_frames_left, hub_request_quit, hub_style_get, &
                             hub_system_theme, hub_wake_log, hub_wake_reset
use figure_hub_types, only : ROLE_COUNT, theme_color
use figure_os_sdl, only : SDL_Delay, SDL_GetAtomicInt, SDL_GetTicksNS, SDL_SetAtomicInt, os_fail, os_from_c, &
                          os_sdl_error, sdl_atomic_int
use figure_renderer, only : renderer_gl_init, renderer_gl_new_frame, renderer_gl_render, renderer_gl_shutdown

implicit none
private
public :: win_init, win_backends_init, win_begin_wait, win_new_frame, win_present, win_backends_shutdown, win_shutdown
public :: win_texture_create, win_texture_update, win_texture_destroy, win_icon_texture, win_set_icon
public :: win_set_title, win_open_url, win_waker, win_system_dark
public :: win_event, win_window_event, win_drop_event
public :: WIN_EVENT_QUIT, WIN_EVENT_SYSTEM_THEME_CHANGED, WIN_EVENT_WINDOW_CLOSE_REQUESTED, WIN_EVENT_DROP_FILE
public :: WIN_EVENT_USER

! SDL3's events (SDL_events.h) the loop handles itself
integer(c_int32_t), parameter :: WIN_EVENT_QUIT = int(z'100', c_int32_t)                   !< SDL_EVENT_QUIT.
integer(c_int32_t), parameter :: WIN_EVENT_SYSTEM_THEME_CHANGED = int(z'108', c_int32_t)   !< After QUIT and 7 others.
integer(c_int32_t), parameter :: WIN_EVENT_WINDOW_CLOSE_REQUESTED = int(z'210', c_int32_t) !< 528.
integer(c_int32_t), parameter :: WIN_EVENT_DROP_FILE = int(z'1000', c_int32_t)             !< SDL_EVENT_DROP_FILE.
integer(c_int32_t), parameter :: WIN_EVENT_USER = int(z'8000', c_int32_t)                  !< SDL_EVENT_USER.
! SDL3's video (SDL_init.h, SDL_video.h, SDL_pixels.h)
integer(c_int32_t), parameter :: SDL_INIT_VIDEO = int(z'20', c_int32_t)          !< SDL_INIT_VIDEO.
integer(c_int),     parameter :: SDL_GL_DOUBLEBUFFER = 5_c_int                    !< SDL_GLAttr's.
integer(c_int),     parameter :: SDL_GL_DEPTH_SIZE = 6_c_int                      !< SDL_GLAttr's.
integer(c_int),     parameter :: SDL_GL_STENCIL_SIZE = 7_c_int                    !< SDL_GLAttr's.
integer(c_int),     parameter :: SDL_GL_CONTEXT_MAJOR_VERSION = 17_c_int          !< SDL_GLAttr's.
integer(c_int),     parameter :: SDL_GL_CONTEXT_MINOR_VERSION = 18_c_int          !< SDL_GLAttr's.
integer(c_int),     parameter :: SDL_GL_CONTEXT_FLAGS = 19_c_int                  !< SDL_GLAttr's.
integer(c_int),     parameter :: SDL_GL_CONTEXT_PROFILE_MASK = 20_c_int           !< SDL_GLAttr's.
integer(c_int),     parameter :: SDL_GL_CONTEXT_PROFILE_CORE = 1_c_int            !< The core profile.
integer(c_int),     parameter :: SDL_GL_CONTEXT_FORWARD_COMPATIBLE_FLAG = 2_c_int !< Forward compatible.
integer(c_int64_t), parameter :: SDL_WINDOW_OPENGL = int(z'2', c_int64_t)         !< SDL_WindowFlags'.
integer(c_int64_t), parameter :: SDL_WINDOW_HIDDEN = int(z'8', c_int64_t)         !< SDL_WindowFlags'.
integer(c_int64_t), parameter :: SDL_WINDOW_BORDERLESS = int(z'10', c_int64_t)    !< SDL_WindowFlags'.
integer(c_int64_t), parameter :: SDL_WINDOW_RESIZABLE = int(z'20', c_int64_t)     !< SDL_WindowFlags'.
integer(c_int64_t), parameter :: SDL_WINDOW_MINIMIZED = int(z'40', c_int64_t)     !< SDL_WindowFlags'.
integer(c_int64_t), parameter :: SDL_WINDOW_HIGH_PIXEL_DENSITY = int(z'2000', c_int64_t) !< SDL_WindowFlags'.
integer(c_int),     parameter :: SDL_WINDOWPOS_CENTERED = int(z'2FFF0000', c_int) !< Centred on the primary display.
integer(c_int),     parameter :: SDL_SYSTEM_THEME_LIGHT = 1_c_int                 !< SDL_SystemTheme's light.
integer(c_int32_t), parameter :: SDL_PIXELFORMAT_RGBA32 = int(z'16762004', c_int32_t) !< ABGR8888: RGBA bytes on a
                                                                                      !< little-endian machine.
! The GL enumerants the window's own calls use
integer(c_int), parameter :: GL_COLOR_BUFFER_BIT = int(z'4000', c_int), GL_TEXTURE_2D = int(z'0DE1', c_int)
integer(c_int), parameter :: GL_TEXTURE_MAG_FILTER = int(z'2800', c_int), GL_TEXTURE_MIN_FILTER = int(z'2801', c_int)
integer(c_int), parameter :: GL_TEXTURE_WRAP_S = int(z'2802', c_int), GL_TEXTURE_WRAP_T = int(z'2803', c_int)
integer(c_int), parameter :: GL_CLAMP_TO_EDGE = int(z'812F', c_int), GL_NEAREST = int(z'2600', c_int)
integer(c_int), parameter :: GL_LINEAR = int(z'2601', c_int), GL_RGBA = int(z'1908', c_int)
integer(c_int), parameter :: GL_UNSIGNED_BYTE = int(z'1401', c_int), GL_UNPACK_ROW_LENGTH = int(z'0CF2', c_int)
integer(c_int), parameter :: GL_UNPACK_ALIGNMENT = int(z'0CF5', c_int), GL_PACK_ALIGNMENT = int(z'0D05', c_int)
integer(c_int), parameter :: GL_RGB = int(z'1907', c_int)
integer,        parameter :: EVENT_TYPES = 64     !< Event types the redraw statistics count, at most.
integer(int64), parameter :: NS_PER_SECOND = 1000000000_int64 !< SDL_NS_PER_SECOND.

type, bind(C) :: win_event
   !< `SDL_Event` (128 bytes, 8-byte aligned): its common head and the rest of the union.
   integer(c_int32_t) :: type        !< Event type (`SDL_EventType`, Uint32).
   integer(c_int32_t) :: reserved    !< Reserved.
   integer(c_int64_t) :: timestamp   !< Time [ns].
   integer(c_int64_t) :: padding(14) !< The rest of the union.
endtype win_event

type, bind(C) :: win_window_event
   !< `SDL_WindowEvent` (event.window).
   integer(c_int32_t) :: type      !< Event type.
   integer(c_int32_t) :: reserved  !< Reserved.
   integer(c_int64_t) :: timestamp !< Time [ns].
   integer(c_int32_t) :: window_id !< windowID.
   integer(c_int32_t) :: data1     !< data1.
   integer(c_int32_t) :: data2     !< data2.
endtype win_window_event

type, bind(C) :: win_drop_event
   !< `SDL_DropEvent` (event.drop; 48 bytes: source at 32, data at 40).
   integer(c_int32_t) :: type      !< Event type.
   integer(c_int32_t) :: reserved  !< Reserved.
   integer(c_int64_t) :: timestamp !< Time [ns].
   integer(c_int32_t) :: window_id !< windowID.
   real(c_float)      :: x         !< Abscissa in the window [pixels].
   real(c_float)      :: y         !< Ordinate in the window [pixels].
   type(c_ptr)        :: source    !< The source application (NULL: unknown).
   type(c_ptr)        :: data      !< The file's name, NUL-terminated (NULL for other drop events).
endtype win_drop_event

type, bind(C) :: sdl_point
   !< `SDL_Point`.
   integer(c_int) :: x !< Abscissa.
   integer(c_int) :: y !< Ordinate.
endtype sdl_point

! The GL functions the window calls itself, through pointers: every address an integer of its size
abstract interface
   subroutine gl_int4_t(a, b, c, d) bind(C)
   import :: c_int
   integer(c_int), value :: a, b, c, d !< Four integers.
   endsubroutine gl_int4_t
   subroutine gl_float4_t(a, b, c, d) bind(C)
   import :: c_float
   real(c_float), value :: a, b, c, d !< Four floats.
   endsubroutine gl_float4_t
   subroutine gl_enum_t(a) bind(C)
   import :: c_int
   integer(c_int), value :: a !< An enumerant.
   endsubroutine gl_enum_t
   subroutine gl_enum2_t(a, b) bind(C)
   import :: c_int
   integer(c_int), value :: a, b !< Two enumerants or names.
   endsubroutine gl_enum2_t
   subroutine gl_enum3_t(a, b, c) bind(C)
   import :: c_int
   integer(c_int), value :: a, b, c !< Three enumerants.
   endsubroutine gl_enum3_t
   subroutine gl_gen_t(n, names) bind(C)
   import :: c_int
   integer(c_int), value :: n        !< How many.
   integer(c_int)        :: names(*) !< Names.
   endsubroutine gl_gen_t
   subroutine gl_tex_image_2d_t(target, level, internal, width, height, border, format, type, pixels) bind(C)
   import :: c_int, c_intptr_t
   integer(c_int),      value :: target, level, internal, width, height, border, format, type !< The image.
   integer(c_intptr_t), value :: pixels !< Pixels' address (0: none).
   endsubroutine gl_tex_image_2d_t
   subroutine gl_tex_sub_image_2d_t(target, level, x, y, width, height, format, type, pixels) bind(C)
   import :: c_int, c_intptr_t
   integer(c_int),      value :: target, level, x, y, width, height, format, type !< The rectangle.
   integer(c_intptr_t), value :: pixels !< Pixels' address.
   endsubroutine gl_tex_sub_image_2d_t
   subroutine gl_read_pixels_t(x, y, width, height, format, type, pixels) bind(C)
   import :: c_int, c_intptr_t
   integer(c_int),      value :: x, y, width, height, format, type !< The rectangle, its format.
   integer(c_intptr_t), value :: pixels !< Where to write.
   endsubroutine gl_read_pixels_t
endinterface

interface
   subroutine SDL_SetMainReady() bind(C, name='SDL_SetMainReady')
   !< SDL's main is the program's.
   endsubroutine SDL_SetMainReady

   function SDL_Init(flags) result(ok) bind(C, name='SDL_Init')
   !< SDL's subsystems started.
   import :: c_bool, c_int32_t
   implicit none
   integer(c_int32_t), value :: flags !< SDL_InitFlags.
   logical(c_bool)           :: ok    !< Started.
   endfunction SDL_Init

   subroutine SDL_Quit() bind(C, name='SDL_Quit')
   !< SDL's subsystems stopped.
   endsubroutine SDL_Quit

   subroutine SDL_SetEventEnabled(type, enabled) bind(C, name='SDL_SetEventEnabled')
   !< An event type queued or dropped.
   import :: c_bool, c_int32_t
   implicit none
   integer(c_int32_t), value :: type    !< Event type.
   logical(c_bool),    value :: enabled !< Queued.
   endsubroutine SDL_SetEventEnabled

   function SDL_GL_SetAttribute(attr, value) result(ok) bind(C, name='SDL_GL_SetAttribute')
   !< A GL context's attribute, for the next context.
   import :: c_bool, c_int
   implicit none
   integer(c_int), value :: attr  !< SDL_GLAttr.
   integer(c_int), value :: value !< Value.
   logical(c_bool)       :: ok    !< Set.
   endfunction SDL_GL_SetAttribute

   function SDL_GetPrimaryDisplay() result(id) bind(C, name='SDL_GetPrimaryDisplay')
   !< The primary display.
   import :: c_int32_t
   implicit none
   integer(c_int32_t) :: id !< SDL_DisplayID (0: none).
   endfunction SDL_GetPrimaryDisplay

   function SDL_GetDisplayContentScale(id) result(scale) bind(C, name='SDL_GetDisplayContentScale')
   !< A display's content scale.
   import :: c_float, c_int32_t
   implicit none
   integer(c_int32_t), value :: id    !< SDL_DisplayID.
   real(c_float)             :: scale !< Scale (0: unknown).
   endfunction SDL_GetDisplayContentScale

   function SDL_CreateWindow(title, w, h, flags) result(window) bind(C, name='SDL_CreateWindow')
   !< A window.
   import :: c_char, c_int, c_int64_t, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: title(*) !< Title, NUL-terminated.
   integer(c_int),     value          :: w        !< Width.
   integer(c_int),     value          :: h        !< Height.
   integer(c_int64_t), value          :: flags    !< SDL_WindowFlags.
   type(c_ptr)                        :: window   !< SDL_Window* (NULL: failed).
   endfunction SDL_CreateWindow

   subroutine SDL_DestroyWindow(window) bind(C, name='SDL_DestroyWindow')
   !< A window destroyed.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   endsubroutine SDL_DestroyWindow

   function SDL_GL_CreateContext(window) result(gl) bind(C, name='SDL_GL_CreateContext')
   !< A GL context for the window, made current.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   type(c_ptr)        :: gl     !< SDL_GLContext (NULL: failed).
   endfunction SDL_GL_CreateContext

   function SDL_GL_DestroyContext(gl) result(ok) bind(C, name='SDL_GL_DestroyContext')
   !< A GL context destroyed.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: gl !< SDL_GLContext.
   logical(c_bool)    :: ok !< Done.
   endfunction SDL_GL_DestroyContext

   function SDL_GL_MakeCurrent(window, gl) result(ok) bind(C, name='SDL_GL_MakeCurrent')
   !< A GL context made current for the window.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   type(c_ptr), value :: gl     !< SDL_GLContext.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_GL_MakeCurrent

   function SDL_GL_SetSwapInterval(interval) result(ok) bind(C, name='SDL_GL_SetSwapInterval')
   !< The swap interval (1: vsync).
   import :: c_bool, c_int
   implicit none
   integer(c_int), value :: interval !< Interval.
   logical(c_bool)       :: ok       !< Set.
   endfunction SDL_GL_SetSwapInterval

   function SDL_GL_GetProcAddress(proc) result(f) bind(C, name='SDL_GL_GetProcAddress')
   !< The address of a GL function of the current context's driver.
   import :: c_char, c_funptr
   implicit none
   character(kind=c_char), intent(in) :: proc(*) !< Name, NUL-terminated.
   type(c_funptr)                     :: f       !< The function (NULL: none).
   endfunction SDL_GL_GetProcAddress

   function SDL_SetWindowPosition(window, x, y) result(ok) bind(C, name='SDL_SetWindowPosition')
   !< A window moved.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: window !< SDL_Window*.
   integer(c_int), value :: x, y   !< Position (SDL_WINDOWPOS_CENTERED).
   logical(c_bool)       :: ok     !< Done.
   endfunction SDL_SetWindowPosition

   function SDL_SetWindowHitTest(window, callback, data) result(ok) bind(C, name='SDL_SetWindowHitTest')
   !< The window's hit test (its regions that drag or resize it).
   import :: c_bool, c_funptr, c_ptr
   implicit none
   type(c_ptr),    value :: window   !< SDL_Window*.
   type(c_funptr), value :: callback !< SDL_HitTest.
   type(c_ptr),    value :: data     !< Its data.
   logical(c_bool)       :: ok       !< Set (false where unsupported).
   endfunction SDL_SetWindowHitTest

   function SDL_ShowWindow(window) result(ok) bind(C, name='SDL_ShowWindow')
   !< A window shown.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_ShowWindow

   function SDL_WaitEventTimeout(event, timeout) result(got) bind(C, name='SDL_WaitEventTimeout')
   !< The next event, waiting at most `timeout` ms.
   import :: c_bool, c_int32_t, win_event
   implicit none
   type(win_event),    intent(inout) :: event   !< The event.
   integer(c_int32_t), value         :: timeout !< Milliseconds.
   logical(c_bool)                   :: got     !< An event.
   endfunction SDL_WaitEventTimeout

   function SDL_PollEvent(event) result(got) bind(C, name='SDL_PollEvent')
   !< The next event, if any.
   import :: c_bool, win_event
   implicit none
   type(win_event), intent(inout) :: event !< The event.
   logical(c_bool)                :: got   !< An event.
   endfunction SDL_PollEvent

   function SDL_PushEvent(event) result(ok) bind(C, name='SDL_PushEvent')
   !< An event queued (any thread).
   import :: c_bool, win_event
   implicit none
   type(win_event), intent(inout) :: event !< The event.
   logical(c_bool)                :: ok    !< Queued.
   endfunction SDL_PushEvent

   function SDL_GetWindowID(window) result(id) bind(C, name='SDL_GetWindowID')
   !< A window's ID.
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   integer(c_int32_t) :: id     !< SDL_WindowID.
   endfunction SDL_GetWindowID

   function SDL_GetWindowFlags(window) result(flags) bind(C, name='SDL_GetWindowFlags')
   !< A window's flags.
   import :: c_int64_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   integer(c_int64_t) :: flags  !< SDL_WindowFlags.
   endfunction SDL_GetWindowFlags

   function SDL_GetWindowSize(window, w, h) result(ok) bind(C, name='SDL_GetWindowSize')
   !< A window's size [logical pixels].
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: window !< SDL_Window*.
   integer(c_int)        :: w, h   !< Size.
   logical(c_bool)       :: ok     !< Done.
   endfunction SDL_GetWindowSize

   function SDL_GetWindowSizeInPixels(window, w, h) result(ok) bind(C, name='SDL_GetWindowSizeInPixels')
   !< A window's size [frame buffer pixels].
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: window !< SDL_Window*.
   integer(c_int)        :: w, h   !< Size.
   logical(c_bool)       :: ok     !< Done.
   endfunction SDL_GetWindowSizeInPixels

   function SDL_GetSystemTheme() result(theme) bind(C, name='SDL_GetSystemTheme')
   !< The system's light or dark setting.
   import :: c_int
   implicit none
   integer(c_int) :: theme !< SDL_SystemTheme: 0 unknown, 1 light, 2 dark.
   endfunction SDL_GetSystemTheme

   function SDL_SetWindowTitle(window, title) result(ok) bind(C, name='SDL_SetWindowTitle')
   !< A window's title.
   import :: c_bool, c_char, c_ptr
   implicit none
   type(c_ptr),            value      :: window   !< SDL_Window*.
   character(kind=c_char), intent(in) :: title(*) !< Title, NUL-terminated.
   logical(c_bool)                    :: ok       !< Done.
   endfunction SDL_SetWindowTitle

   function SDL_GL_SwapWindow(window) result(ok) bind(C, name='SDL_GL_SwapWindow')
   !< The window's back buffer shown.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_GL_SwapWindow

   function SDL_CreateSurfaceFrom(w, h, format, pixels, pitch) result(surface) bind(C, name='SDL_CreateSurfaceFrom')
   !< A surface over existing pixels.
   import :: c_int, c_int32_t, c_ptr
   implicit none
   integer(c_int),     value :: w, h    !< Size [pixels].
   integer(c_int32_t), value :: format  !< SDL_PixelFormat.
   type(c_ptr),        value :: pixels  !< Pixels.
   integer(c_int),     value :: pitch   !< Bytes a row.
   type(c_ptr)               :: surface !< SDL_Surface* (NULL: failed).
   endfunction SDL_CreateSurfaceFrom

   function SDL_SetWindowIcon(window, surface) result(ok) bind(C, name='SDL_SetWindowIcon')
   !< A window's icon.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window  !< SDL_Window*.
   type(c_ptr), value :: surface !< SDL_Surface*.
   logical(c_bool)    :: ok      !< Set.
   endfunction SDL_SetWindowIcon

   subroutine SDL_DestroySurface(surface) bind(C, name='SDL_DestroySurface')
   !< A surface released.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: surface !< SDL_Surface*.
   endsubroutine SDL_DestroySurface

   function SDL_OpenURL(url) result(ok) bind(C, name='SDL_OpenURL')
   !< A link opened by the system.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: url !< The link, NUL-terminated.
   logical(c_bool)    :: ok  !< Opened.
   endfunction SDL_OpenURL

   function c_memcpy(dst, src, n) result(res) bind(C, name='memcpy')
   !< C's `memcpy`: the read-back's rows copied, flipped, without a temporary.
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: dst !< Destination.
   type(c_ptr),       value :: src !< Source.
   integer(c_size_t), value :: n   !< Bytes.
   type(c_ptr)              :: res !< `dst`.
   endfunction c_memcpy
endinterface

! The window (`st.window`, `st.gl`, `st.scale`) and the waker's atomic (`sdl_events`)
type(sdl_atomic_int), save :: sdl_events                !< 1 while SDL's events run (a wake-up may be pushed).
type(c_ptr),          save :: window_ = c_null_ptr      !< SDL_Window*.
type(c_ptr),          save :: gl_ = c_null_ptr          !< SDL_GLContext.
integer(c_int32_t),   save :: window_id = 0_c_int32_t   !< Its ID (SDL_GetWindowID).
real(c_float),        save :: content = 1.0_c_float     !< The content scale.
! The GL functions (`p_gl*`), loaded by `win_init`; named apart from figure_render_gl3's: gfortran gives a module procedure
! pointer of a bind(C) interface a global symbol of its own name (two `glTexImage2D` pointers would clash at the link)
procedure(gl_int4_t),             pointer, save :: win_gl_viewport => null()
procedure(gl_float4_t),           pointer, save :: win_gl_clear_color => null()
procedure(gl_enum_t),             pointer, save :: win_gl_clear => null()
procedure(gl_gen_t),              pointer, save :: win_gl_gen_textures => null(), win_gl_delete_textures => null()
procedure(gl_enum2_t),            pointer, save :: win_gl_bind_texture => null(), win_gl_pixel_storei => null()
procedure(gl_enum3_t),            pointer, save :: win_gl_tex_parameteri => null()
procedure(gl_tex_image_2d_t),     pointer, save :: win_gl_tex_image_2d => null()
procedure(gl_tex_sub_image_2d_t), pointer, save :: win_gl_tex_sub_image_2d => null()
procedure(gl_read_pixels_t),      pointer, save :: win_gl_read_pixels => null()
! The read-back's staging buffer (GL's rows, from the bottom; grow-only)
integer(int8), allocatable, target, save :: staging(:)
! The redraw statistics (`rs`)
logical,            save :: rs_on = .false.          !< FIGURE_DEBUG_REDRAW was set at the init.
integer(c_int64_t), save :: rs_t0 = 0_c_int64_t      !< The current second's start [ns].
integer(c_int64_t), save :: rs_mark = 0_c_int64_t    !< The last phase's boundary [ns].
integer(c_int64_t), save :: rs_wait = 0_c_int64_t    !< Waiting and polling [ns].
integer(c_int64_t), save :: rs_build = 0_c_int64_t   !< Begin to after Render [ns].
integer(c_int64_t), save :: rs_render = 0_c_int64_t  !< The GL draw [ns].
integer(c_int64_t), save :: rs_swap = 0_c_int64_t    !< The swap [ns].
integer(c_int64_t), save :: rs_t_render = 0_c_int64_t !< This frame's render start [ns].
integer,            save :: rs_frames = 0            !< Frames drawn.
integer,            save :: rs_timeouts = 0          !< Waits that ended without an event.
integer(c_int32_t), save :: rs_types(EVENT_TYPES) = 0_c_int32_t !< The events' types, ascending.
integer,            save :: rs_counts(EVENT_TYPES) = 0          !< Their counts.
integer,            save :: rs_ntypes = 0                       !< Types counted.
! The held code's arguments and results (main thread)
character(kind=c_char, len=:), allocatable, save :: h_title !< The window's title, NUL-terminated.
integer(c_int),       save :: h_width = 0_c_int, h_height = 0_c_int, h_vsync = 0_c_int, h_decorations = 0_c_int
type(c_funptr),       save :: h_funptr                      !< The hit test, the links' opener.
integer(c_int),       save :: h_status = FIG_OK             !< A held step's status.
integer(c_int),       save :: h_smooth = 0_c_int            !< A texture's filter.
integer(c_int),       save :: h_name = 0_c_int              !< A texture's GL name.
integer(c_intptr_t),  save :: h_pixels = 0_c_intptr_t       !< Pixels' address.
integer(c_int),       save :: h_fw = 0_c_int, h_fh = 0_c_int !< The frame buffer [pixels].
real(c_float),        save :: h_clear(3) = 0.0_c_float      !< The clear colour.
integer(int8), pointer, contiguous, save :: h_rgb(:) => null() !< The read-back's destination.

contains
   ! ---- the lifecycle ----------------------------------------------------------------------------------------------
   recursive function win_init(title, width, height, vsync, decorations, hit_test, window, scale) result(status)
   !< SDL's video, the window and its GL context, current and shown (2430-2490).
   character(len=*), intent(in)  :: title       !< The window's title.
   integer(c_int),   intent(in)  :: width       !< Width [logical pixels].
   integer(c_int),   intent(in)  :: height      !< Height [logical pixels].
   integer(c_int),   intent(in)  :: vsync       !< 1: vsync.
   integer(c_int),   intent(in)  :: decorations !< 0 native, 1 FIGURE's (borderless, the hit test).
   type(c_funptr),   intent(in)  :: hit_test    !< `SDL_HitTest` (with decorations 1).
   type(c_ptr),      intent(out) :: window      !< SDL_Window*.
   real(c_float),    intent(out) :: scale       !< The content scale (1 under a capture).
   integer(c_int)                :: status      !< Status.
   integer(c_int)                :: old         !< The atomic's previous value.

   window = c_null_ptr
   scale = 1.0_c_float
   call SDL_SetMainReady()
   if (.not. SDL_Init(SDL_INIT_VIDEO)) then
      status = os_fail(FIG_ERR_FAILED, 'SDL_Init: '//os_sdl_error())
      return
   endif
   call SDL_SetEventEnabled(WIN_EVENT_DROP_FILE, .true._c_bool) ! files and folders dropped on the window
   old = SDL_SetAtomicInt(sdl_events, 1_c_int)
   h_title = title//c_null_char
   h_width = width
   h_height = height
   h_vsync = vsync
   h_decorations = decorations
   h_funptr = hit_test
   call fp_held_call(open_window) ! the window, its GL context: the driver's arithmetic untrapped
   status = h_status
   if (status /= FIG_OK) return
   window = window_
   scale = content
   endfunction win_init

   recursive function win_backends_init(open_in_shell) result(status)
   !< The style scaled, the platform back end, the GL renderer, the link opener (2493-2522); the contexts made.
   type(c_funptr), intent(in) :: open_in_shell !< The loop's opener (`Platform_OpenInShellFn`).
   integer(c_int)             :: status        !< Status (a failure sets no message).
   integer                    :: ios           !< FIGURE_DEBUG_REDRAW's status.

   h_funptr = open_in_shell
   call fp_held_call(start_backends) ! the GL backend made with the driver's arithmetic untrapped
   status = h_status
   if (status /= FIG_OK) return
   call get_environment_variable('FIGURE_DEBUG_REDRAW', status=ios) ! any value, the empty one too
   rs_on = ios == 0
   call stats_reset(SDL_GetTicksNS())
   endfunction win_backends_init

   recursive subroutine win_begin_wait(idle, max_wait_ms, running, got, theme_changed)
   !< The wait (when idle), the events polled and handled (3343-3386).
   logical,        intent(in)    :: idle          !< The loop may wait.
   integer(c_int), intent(in)    :: max_wait_ms   !< The longest wait [ms].
   integer(c_int), intent(inout) :: running       !< Set to 0 when a quit request ends the loop.
   logical,        intent(out)   :: got           !< An event was handled.
   logical,        intent(out)   :: theme_changed !< The system's theme changed (no test's setting overrides it).
   type(win_event), target       :: ev            !< An event.
   integer(c_int64_t)            :: now           !< [ns].
   integer(c_int)                :: left_before   !< The frames left before the wait.
   logical                       :: debug         !< FIGURE_DEBUG_WAKE.
   real(c_double)                :: t_wait        !< The wait's start [s].
   character(len=160)            :: d             !< The log's detail.
   integer(int32)                :: n             !< Its length.
   character(len=32)             :: why           !< The wait's end.
   integer(int32)                :: nw            !< Its length.

   got = .false.
   theme_changed = .false.
   if (rs_on) then
      now = SDL_GetTicksNS()
      call stats_flush(now)
      rs_mark = now
   endif
   ! a wake-up from now on pushes its event, which ends the wait or is polled below; one before is already queued
   call hub_wake_reset()
   left_before = hub_frames_left()
   debug = hub_debug_wake()
   t_wait = 0.0_c_double
   if (debug) t_wait = hub_time()
   nw = 0_int32
   if (idle) then
      call put(why, nw, 'max_wait')
   else
      call put(why, nw, '-')
   endif
   if (idle) then
      if (SDL_WaitEventTimeout(ev, int(max_wait_ms, c_int32_t))) then
         if (debug) then
            nw = 0_int32
            if (ev%type == WIN_EVENT_USER) then
               call put(why, nw, 'wake event')
            else
               call put(why, nw, 'SDL event ')
               call put_int(why, nw, int(ev%type, int64))
            endif
         endif
         call handle(ev, running, got, theme_changed)
      elseif (rs_on) then
         rs_timeouts = rs_timeouts + 1
      endif
   endif
   if (debug) then
      n = 0_int32
      call put(d, n, 'window: ')
      if (idle) then
         call put(d, n, 'waited ')
      else
         call put(d, n, 'no wait, ')
      endif
      call hub_fixed_text(real(hub_time() - t_wait, real64), 3_int32, d, n)
      call put(d, n, ' s (max_wait ')
      call put_int(d, n, int(max_wait_ms, int64))
      call put(d, n, ' ms), frames left ')
      call put_int(d, n, int(left_before, int64))
      call put(d, n, ': ')
      call put(d, n, why(1:nw))
      call hub_wake_log('frame', d(1:n))
   endif
   do while (SDL_PollEvent(ev))
      call handle(ev, running, got, theme_changed)
   enddo
   endsubroutine win_begin_wait

   recursive subroutine win_new_frame()
   !< The renderer's and the back end's new frame, or the capture's input (3389-3410).
   integer(c_int64_t) :: now          !< [ns].
   integer(c_int)     :: w, h, fw, fh !< The window [logical pixels], its frame buffer [pixels].
   logical(c_bool)    :: ok           !< SDL's answer.

   if (iand(SDL_GetWindowFlags(window_), SDL_WINDOW_MINIMIZED) /= 0_c_int64_t) call SDL_Delay(10_c_int32_t)
   if (rs_on) then
      now = SDL_GetTicksNS()
      rs_wait = rs_wait + (now - rs_mark)
      rs_mark = now
   endif
   call fp_held_call(gl_new_frame) ! the backend's first frame compiles its shaders in the driver
   if (capture_on()) then ! what the back end's NewFrame does, without the real mouse, keyboard focus or wall clock
      w = 0_c_int
      h = 0_c_int
      fw = 0_c_int
      fh = 0_c_int
      ok = SDL_GetWindowSize(window_, w, h)
      ok = SDL_GetWindowSizeInPixels(window_, fw, fh)
      call core_io_display_size(real(w, c_float), real(h, c_float))
      if (w > 0_c_int .and. h > 0_c_int) &
         call core_io_framebuffer_scale(real(fw, c_float) / real(w, c_float), real(fh, c_float) / real(h, c_float))
      call capture_frame_input()
   else
      call core_platform_window_new_frame()
   endif
   endsubroutine win_new_frame

   recursive subroutine win_present()
   !< The frame drawn by the GPU, its pictures read back, the swap (3447-3487).
   real(c_float)                      :: dw, dh, sx, sy          !< The display, its frame buffer's scale.
   real(c_float)                      :: clear(3)                !< The window's background.
   type(theme_color)                  :: roles(0:ROLE_COUNT - 1) !< The roles (not used).
   logical                            :: has_roles               !< Not used.
   real(c_float)                      :: title_bar               !< Not used.
   logical                            :: due                     !< The capture writes this frame.
   integer(int64)                     :: n                       !< The picture's bytes.
   integer(int8), pointer, contiguous :: px(:)                   !< The picture.
   integer(c_int64_t)                 :: now, t_swap             !< [ns].

   if (rs_on) then
      rs_t_render = SDL_GetTicksNS()
      rs_build = rs_build + (rs_t_render - rs_mark)
   endif
   call core_io_view(dw, dh, sx, sy)
   h_fw = int(dw * sx, c_int)
   h_fh = int(dh * sy, c_int)
   call hub_style_get(clear, roles, has_roles, title_bar)
   h_clear = clear
   call fp_held_call(gl_draw) ! the draw: the driver's
   due = capture_due()
   if (due .or. pic_due()) then ! the GPU's pixels, read back once
      n = 3_int64 * int(max(h_fw, 0_c_int), int64) * int(max(h_fh, 0_c_int), int64)
      call pic_buffer(n, px)
      if (h_fw > 0_c_int .and. h_fh > 0_c_int) then
         h_rgb => px
         call fp_held_call(gl_read) ! the read-back: the driver's
         h_rgb => null()
      endif
      if (due) call capture_write(px, h_fw, h_fh)
      if (h_fw > 0_c_int .and. h_fh > 0_c_int) call pic_write(sx, sy, h_fw, h_fh)
   endif
   call capture_frame_drawn()
   t_swap = 0_c_int64_t
   if (rs_on) t_swap = SDL_GetTicksNS()
   call fp_held_call(gl_swap) ! the swap: the driver's (and the window system's)
   if (rs_on) then
      now = SDL_GetTicksNS()
      rs_render = rs_render + (t_swap - rs_t_render)
      rs_swap = rs_swap + (now - t_swap)
      rs_frames = rs_frames + 1
   endif
   endsubroutine win_present

   recursive subroutine win_backends_shutdown()
   !< The GL renderer and the platform back end shut down (3502-3513), before the contexts go.

   call fp_held_call(stop_backends) ! the backend's release: the driver's
   endsubroutine win_backends_shutdown

   recursive subroutine win_shutdown()
   !< The waker's atomic cleared, the GL context, the window, SDL_Quit (3519-3525), after the contexts went.

   call fp_held_call(close_window) ! the context and the window released: the driver's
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
   h_width = width
   h_height = height
   h_smooth = smooth
   call fp_held_call(texture_create) ! the upload: the driver's
   status = h_status
   if (status == FIG_OK) id = int(h_name, c_long_long)
   endfunction win_texture_create

   recursive subroutine win_texture_update(id, width, height, rgba, smooth)
   !< A GL texture's pixels uploaded (3583-3589): tightly packed RGBA rows straight from the caller's array.
   integer(c_long_long), intent(in) :: id     !< Its GL name.
   integer(c_int),       intent(in) :: width  !< Width [pixels].
   integer(c_int),       intent(in) :: height !< Height [pixels].
   type(c_ptr),          intent(in) :: rgba   !< Pixels, RGBA, rows from the top.
   integer(c_int),       intent(in) :: smooth !< 1: linear filtering (not used: the texture's own).

   h_name = int(id, c_int)
   h_width = width
   h_height = height
   h_pixels = transfer(rgba, 0_c_intptr_t)
   call fp_held_call(texture_update) ! the upload: the driver's
   endsubroutine win_texture_update

   recursive subroutine win_texture_destroy(id)
   !< A GL texture released.
   integer(c_long_long), intent(in) :: id !< Its GL name.

   h_name = int(id, c_int)
   call fp_held_call(texture_destroy)
   endsubroutine win_texture_destroy

   recursive subroutine win_icon_texture(rgba, width, height, tex)
   !< The title bar's icon uploaded into GL texture `tex` (made when 0), linear (2803-2814).
   type(c_ptr),          intent(in)    :: rgba   !< Pixels, RGBA, rows from the top.
   integer(c_int),       intent(in)    :: width  !< Width [pixels].
   integer(c_int),       intent(in)    :: height !< Height [pixels].
   integer(c_long_long), intent(inout) :: tex    !< Its GL name (0: a new one).

   h_name = int(tex, c_int)
   h_width = width
   h_height = height
   h_pixels = transfer(rgba, 0_c_intptr_t)
   call fp_held_call(icon_upload) ! the upload: the driver's
   tex = int(h_name, c_long_long)
   endsubroutine win_icon_texture

   recursive function win_set_icon(rgba, width, height) result(status)
   !< The window's icon for the system (`set_window_icon`): a surface over the pixels, `SDL_SetWindowIcon`.
   type(c_ptr),    intent(in) :: rgba    !< Pixels, RGBA, rows from the top.
   integer(c_int), intent(in) :: width   !< Width [pixels].
   integer(c_int), intent(in) :: height  !< Height [pixels].
   integer(c_int)             :: status  !< Status.
   type(c_ptr)                :: surface !< SDL_Surface*.
   logical(c_bool)            :: ok      !< Set.

   surface = SDL_CreateSurfaceFrom(width, height, SDL_PIXELFORMAT_RGBA32, rgba, 4_c_int * width)
   if (.not. c_associated(surface)) then
      status = os_fail(FIG_ERR_FAILED, 'set_icon: SDL_CreateSurfaceFrom: '//os_sdl_error())
      return
   endif
   ok = SDL_SetWindowIcon(window_, surface)
   call SDL_DestroySurface(surface)
   if (.not. ok) then
      status = os_fail(FIG_ERR_FAILED, 'set_icon: SDL_SetWindowIcon: '//os_sdl_error())
      return
   endif
   status = FIG_OK
   endfunction win_set_icon

   ! ---- the title, the links, the system's theme, the waker --------------------------------------------------------
   recursive function win_set_title(text) result(status)
   !< The window's title shown (`SDL_SetWindowTitle`).
   character(len=*), intent(in) :: text   !< Title.
   integer(c_int)               :: status !< Status.

   status = FIG_OK
   if (.not. c_associated(window_)) return
   if (.not. SDL_SetWindowTitle(window_, text//c_null_char)) &
      status = os_fail(FIG_ERR_FAILED, 'SDL_SetWindowTitle: '//os_sdl_error())
   endfunction win_set_title

   recursive function win_open_url(ctx, url) result(opened)
   !< A link opened as the platform back end's opener opens it (`SDL_OpenURL`).
   type(c_ptr), intent(in) :: ctx    !< ImGuiContext (not used).
   type(c_ptr), intent(in) :: url    !< The link, NUL-terminated.
   logical(c_bool)         :: opened !< Opened.

   opened = SDL_OpenURL(url)
   endfunction win_open_url

   recursive function win_system_dark() result(dark)
   !< The system's dark setting as SDL reads it (`SDL_GetSystemTheme() != SDL_SYSTEM_THEME_LIGHT`): unknown counts as
   !< dark.
   logical :: dark !< Dark.

   dark = SDL_GetSystemTheme() /= SDL_SYSTEM_THEME_LIGHT
   endfunction win_system_dark

   recursive subroutine win_waker()
   !< figure_hub_state's waker in window mode (`fig_wake`'s SDL branch, 4935-4940): an `SDL_EVENT_USER` pushed while
   !< SDL's events run. Any thread; a stack event, nothing allocated.
   type(win_event) :: e  !< The event.
   logical(c_bool) :: ok !< Queued.

   if (SDL_GetAtomicInt(sdl_events) == 0_c_int) return
   e%type = WIN_EVENT_USER
   e%reserved = 0_c_int32_t
   e%timestamp = 0_c_int64_t
   e%padding = 0_c_int64_t
   ok = SDL_PushEvent(e)
   endsubroutine win_waker

   ! ---- the held code ------------------------------------------------------------------------------------------------
   recursive subroutine open_window()
   !< `fig_init` after `SDL_Init`, held: the GL attributes, the capture, the content scale, the window, its GL context
   !< current, its GL functions, centred, the hit test, shown; `h_status`.
   integer(c_int64_t) :: flags !< The window's flags.
   logical(c_bool)    :: ok    !< SDL's answer.
   integer(c_int)     :: old   !< The atomic's previous value.

#if defined(__APPLE__)
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_FLAGS, SDL_GL_CONTEXT_FORWARD_COMPATIBLE_FLAG)
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_CORE)
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 3_c_int)
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, 2_c_int)
#else
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_FLAGS, 0_c_int)
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_CORE)
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 3_c_int)
   ok = SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, 0_c_int)
#endif
   ok = SDL_GL_SetAttribute(SDL_GL_DOUBLEBUFFER, 1_c_int)
   ok = SDL_GL_SetAttribute(SDL_GL_DEPTH_SIZE, 0_c_int)
   ok = SDL_GL_SetAttribute(SDL_GL_STENCIL_SIZE, 8_c_int)
   call capture_setup()
   content = SDL_GetDisplayContentScale(SDL_GetPrimaryDisplay())
   if (content <= 0.0_c_float .or. capture_on()) content = 1.0_c_float ! capture: pixel sizes independent of the display
   flags = ior(ior(SDL_WINDOW_OPENGL, SDL_WINDOW_RESIZABLE), ior(SDL_WINDOW_HIDDEN, SDL_WINDOW_HIGH_PIXEL_DENSITY))
   if (h_decorations == 1_c_int) flags = ior(flags, SDL_WINDOW_BORDERLESS) ! the frame is FIGURE's
   window_ = SDL_CreateWindow(h_title, int(real(h_width, c_float) * content, c_int), &
                              int(real(h_height, c_float) * content, c_int), flags)
   if (.not. c_associated(window_)) then
      h_status = os_fail(FIG_ERR_FAILED, 'SDL_CreateWindow: '//os_sdl_error())
      call SDL_Quit()
      old = SDL_SetAtomicInt(sdl_events, 0_c_int)
      return
   endif
   gl_ = SDL_GL_CreateContext(window_)
   if (.not. c_associated(gl_)) then
      h_status = os_fail(FIG_ERR_FAILED, 'SDL_GL_CreateContext: '//os_sdl_error())
      call SDL_DestroyWindow(window_)
      window_ = c_null_ptr
      call SDL_Quit()
      old = SDL_SetAtomicInt(sdl_events, 0_c_int)
      return
   endif
   ok = SDL_GL_MakeCurrent(window_, gl_)
   ok = SDL_GL_SetSwapInterval(merge(1_c_int, 0_c_int, h_vsync /= 0_c_int))
   call c_f_procpointer(SDL_GL_GetProcAddress('glViewport'//c_null_char), win_gl_viewport)
   call c_f_procpointer(SDL_GL_GetProcAddress('glClearColor'//c_null_char), win_gl_clear_color)
   call c_f_procpointer(SDL_GL_GetProcAddress('glClear'//c_null_char), win_gl_clear)
   call c_f_procpointer(SDL_GL_GetProcAddress('glGenTextures'//c_null_char), win_gl_gen_textures)
   call c_f_procpointer(SDL_GL_GetProcAddress('glDeleteTextures'//c_null_char), win_gl_delete_textures)
   call c_f_procpointer(SDL_GL_GetProcAddress('glBindTexture'//c_null_char), win_gl_bind_texture)
   call c_f_procpointer(SDL_GL_GetProcAddress('glTexParameteri'//c_null_char), win_gl_tex_parameteri)
   call c_f_procpointer(SDL_GL_GetProcAddress('glTexImage2D'//c_null_char), win_gl_tex_image_2d)
   call c_f_procpointer(SDL_GL_GetProcAddress('glTexSubImage2D'//c_null_char), win_gl_tex_sub_image_2d)
   call c_f_procpointer(SDL_GL_GetProcAddress('glPixelStorei'//c_null_char), win_gl_pixel_storei)
   call c_f_procpointer(SDL_GL_GetProcAddress('glReadPixels'//c_null_char), win_gl_read_pixels)
   ok = SDL_SetWindowPosition(window_, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED)
   if (h_decorations == 1_c_int) ok = SDL_SetWindowHitTest(window_, h_funptr, c_null_ptr)
   ok = SDL_ShowWindow(window_)
   window_id = SDL_GetWindowID(window_)
   h_status = FIG_OK
   endsubroutine open_window

   recursive subroutine start_backends()
   !< The style scaled, SDL3's back end, the GL renderer, the links' opener, held; `h_status`.
   logical :: ok !< Started.

   call core_style_scale_dpi(content)
   ok = core_platform_window_init(window_, gl_)
#if defined(__APPLE__)
   ok = renderer_gl_init('#version 150')
#else
   ok = renderer_gl_init('#version 130')
#endif
   if (.not. ok) then
      call core_platform_window_shutdown()
      h_status = FIG_ERR_FAILED
      return
   endif
   call core_platform_open_in_shell(h_funptr) ! after the back end's: SDL_OpenURL kept as the handler of a window
   h_status = FIG_OK
   endsubroutine start_backends

   recursive subroutine gl_new_frame()
   !< The GL renderer's new frame.

   call renderer_gl_new_frame()
   endsubroutine gl_new_frame

   recursive subroutine gl_draw()
   !< The viewport, the clear colour, the frame drawn.

   call win_gl_viewport(0_c_int, 0_c_int, h_fw, h_fh)
   call win_gl_clear_color(h_clear(1), h_clear(2), h_clear(3), 1.0_c_float)
   call win_gl_clear(GL_COLOR_BUFFER_BIT)
   call renderer_gl_render()
   endsubroutine gl_draw

   recursive subroutine gl_read()
   !< `gl_read`: the back buffer just rendered, RGB, rows from the top (GL counts them from the bottom), into `h_rgb`.
   integer(int64) :: row, n !< Bytes a row, in all.
   integer(int64) :: y      !< Row.
   type(c_ptr)    :: r      !< memcpy's.

   row = 3_int64 * int(h_fw, int64)
   n = row * int(h_fh, int64)
   if (.not. allocated(staging)) allocate(staging(n))
   if (size(staging, kind=int64) < n) then
      deallocate(staging)
      allocate(staging(n))
   endif
   call win_gl_pixel_storei(GL_PACK_ALIGNMENT, 1_c_int)
   call win_gl_read_pixels(0_c_int, 0_c_int, h_fw, h_fh, GL_RGB, GL_UNSIGNED_BYTE, &
                           transfer(c_loc(staging(1)), 0_c_intptr_t))
   do y = 0_int64, int(h_fh, int64) - 1_int64
      r = c_memcpy(c_loc(h_rgb(y * row + 1_int64)), c_loc(staging((int(h_fh, int64) - 1_int64 - y) * row + 1_int64)), &
                   int(row, c_size_t))
   enddo
   endsubroutine gl_read

   recursive subroutine gl_swap()
   !< The back buffer shown.
   logical(c_bool) :: ok !< SDL's answer.

   ok = SDL_GL_SwapWindow(window_)
   endsubroutine gl_swap

   recursive subroutine stop_backends()
   !< The GL renderer and SDL3's back end shut down.

   call renderer_gl_shutdown()
   call core_platform_window_shutdown()
   endsubroutine stop_backends

   recursive subroutine close_window()
   !< The waker's atomic cleared, the GL context, the window, SDL's video stopped.
   integer(c_int)  :: old !< The atomic's previous value.
   logical(c_bool) :: ok  !< SDL's answer.

   old = SDL_SetAtomicInt(sdl_events, 0_c_int)
   if (c_associated(gl_)) ok = SDL_GL_DestroyContext(gl_)
   if (c_associated(window_)) call SDL_DestroyWindow(window_)
   call SDL_Quit()
   gl_ = c_null_ptr
   window_ = c_null_ptr
   window_id = 0_c_int32_t
   content = 1.0_c_float
   rs_on = .false.
   endsubroutine close_window

   recursive subroutine texture_create()
   !< A GL texture, its filter, clamped, RGBA storage; `h_name`, `h_status`.
   integer(c_int) :: names(1) !< Its name.
   integer(c_int) :: filter   !< Its filter.

   names = 0_c_int
   call win_gl_gen_textures(1_c_int, names)
   h_name = names(1)
   if (h_name == 0_c_int) then
      h_status = os_fail(FIG_ERR_FAILED, 'glGenTextures returned no texture')
      return
   endif
   call win_gl_bind_texture(GL_TEXTURE_2D, h_name)
   filter = merge(GL_LINEAR, GL_NEAREST, h_smooth /= 0_c_int)
   call win_gl_tex_parameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, filter)
   call win_gl_tex_parameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, filter)
   call win_gl_tex_parameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
   call win_gl_tex_parameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
   call win_gl_tex_image_2d(GL_TEXTURE_2D, 0_c_int, GL_RGBA, h_width, h_height, 0_c_int, GL_RGBA, GL_UNSIGNED_BYTE, &
                     0_c_intptr_t)
   h_status = FIG_OK
   endsubroutine texture_create

   recursive subroutine texture_update()
   !< A GL texture's pixels uploaded.

   call win_gl_bind_texture(GL_TEXTURE_2D, h_name)
   call win_gl_pixel_storei(GL_UNPACK_ROW_LENGTH, 0_c_int)
   call win_gl_pixel_storei(GL_UNPACK_ALIGNMENT, 1_c_int)
   call win_gl_tex_sub_image_2d(GL_TEXTURE_2D, 0_c_int, 0_c_int, 0_c_int, h_width, h_height, GL_RGBA, &
                                GL_UNSIGNED_BYTE, h_pixels)
   endsubroutine texture_update

   recursive subroutine texture_destroy()
   !< A GL texture released (nothing once the GL functions are gone).
   integer(c_int) :: names(1) !< Its name.

   if (.not. associated(win_gl_delete_textures)) return
   names(1) = h_name
   call win_gl_delete_textures(1_c_int, names)
   endsubroutine texture_destroy

   recursive subroutine icon_upload()
   !< The bar's icon: its texture made when none, linear, the image uploaded; `h_name`.
   integer(c_int) :: names(1) !< Its name.

   if (h_name == 0_c_int) then
      names = 0_c_int
      call win_gl_gen_textures(1_c_int, names)
      h_name = names(1)
   endif
   call win_gl_bind_texture(GL_TEXTURE_2D, h_name)
   call win_gl_tex_parameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR)
   call win_gl_tex_parameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR)
   call win_gl_pixel_storei(GL_UNPACK_ROW_LENGTH, 0_c_int)
   call win_gl_pixel_storei(GL_UNPACK_ALIGNMENT, 1_c_int)
   call win_gl_tex_image_2d(GL_TEXTURE_2D, 0_c_int, GL_RGBA, h_width, h_height, 0_c_int, GL_RGBA, GL_UNSIGNED_BYTE, h_pixels)
   endsubroutine icon_upload

   ! ---- the events ---------------------------------------------------------------------------------------------------
   recursive subroutine handle(ev, running, got, theme_changed)
   !< An event handled (`handle` of `fig_begin_frame`): counted, given to the back end unless a capture runs (the
   !< program's scripted input only), a theme change flagged, a dropped file taken, a quit request answered.
   type(win_event), target, intent(in)    :: ev            !< The event.
   integer(c_int),          intent(inout) :: running       !< 0 when a quit request ends the loop.
   logical,                 intent(inout) :: got           !< An event was handled.
   logical,                 intent(inout) :: theme_changed !< The system's theme changed.
   type(win_drop_event)                   :: drop          !< As a drop.
   type(win_window_event)                 :: we            !< As a window's.
   logical                                :: used          !< The back end used it.

   if (rs_on) call stats_count(ev%type)
   if (.not. capture_on()) used = core_platform_window_event(c_loc(ev))
   if (ev%type == WIN_EVENT_SYSTEM_THEME_CHANGED .and. hub_system_theme() < 0_c_int) theme_changed = .true.
   if (ev%type == WIN_EVENT_DROP_FILE .and. .not. capture_on()) then
      drop = transfer(ev, drop)
      if (c_associated(drop%data)) call in_drop_path(os_from_c(drop%data), drop%x, drop%y)
   endif
   if (ev%type == WIN_EVENT_QUIT) then
      if (hub_request_quit()) running = 0_c_int ! the program asks first, then calls fig_quit
   elseif (ev%type == WIN_EVENT_WINDOW_CLOSE_REQUESTED) then
      we = transfer(ev, we)
      if (we%window_id == window_id) then
         if (hub_request_quit()) running = 0_c_int
      endif
   endif
   got = .true.
   endsubroutine handle

   ! ---- the redraw statistics ----------------------------------------------------------------------------------------
   recursive subroutine stats_reset(now)
   !< The statistics fresh (`rs = redraw_stats_t{}`, its switch kept), the second starting at `now`.
   integer(c_int64_t), intent(in) :: now !< [ns].

   rs_t0 = now
   rs_mark = now
   rs_wait = 0_c_int64_t
   rs_build = 0_c_int64_t
   rs_render = 0_c_int64_t
   rs_swap = 0_c_int64_t
   rs_frames = 0
   rs_timeouts = 0
   rs_ntypes = 0
   endsubroutine stats_reset

   recursive subroutine stats_count(type)
   !< An event of `type` counted (`++rs.events[type]`): the table kept sorted (a type past its room not counted).
   integer(c_int32_t), intent(in) :: type !< Event type.
   integer                        :: k, j !< Entries.

   do k = 1, rs_ntypes
      if (rs_types(k) == type) then
         rs_counts(k) = rs_counts(k) + 1
         return
      endif
      if (rs_types(k) > type) exit
   enddo
   if (rs_ntypes == EVENT_TYPES) return
   if (k > rs_ntypes) k = rs_ntypes + 1
   do j = rs_ntypes, k, -1
      rs_types(j + 1) = rs_types(j)
      rs_counts(j + 1) = rs_counts(j)
   enddo
   rs_types(k) = type
   rs_counts(k) = 1
   rs_ntypes = rs_ntypes + 1
   endsubroutine stats_count

   recursive subroutine stats_flush(now)
   !< `redraw_stats_flush`: once a second, the statistics as one line on standard error, then fresh.
   integer(c_int64_t), intent(in) :: now  !< [ns].
   real(real64),       parameter  :: MS = 1.0e-6_real64 !< Milliseconds a nanosecond.
   character(len=1024)            :: line !< The line.
   integer(int32)                 :: n    !< Its length.
   integer                        :: k    !< Event type.

   if (now - rs_t0 < NS_PER_SECOND) return
   n = 0_int32
   call put(line, n, 'figure redraw: ')
   call hub_fixed_text(real(now - rs_t0, real64) * 1.0e-9_real64, 2_int32, line, n)
   call put(line, n, ' s frames=')
   call put_int(line, n, int(rs_frames, int64))
   call put(line, n, ' timeouts=')
   call put_int(line, n, int(rs_timeouts, int64))
   call put(line, n, ' wait=')
   call hub_fixed_text(real(rs_wait, real64) * MS, 1_int32, line, n)
   call put(line, n, 'ms build=')
   call hub_fixed_text(real(rs_build, real64) * MS, 1_int32, line, n)
   call put(line, n, 'ms render=')
   call hub_fixed_text(real(rs_render, real64) * MS, 1_int32, line, n)
   call put(line, n, 'ms swap=')
   call hub_fixed_text(real(rs_swap, real64) * MS, 1_int32, line, n)
   call put(line, n, 'ms events:')
   do k = 1, rs_ntypes
      call put(line, n, ' 0x')
      call put_hex(line, n, int(rs_types(k), int64))
      call put(line, n, '=')
      call put_int(line, n, int(rs_counts(k), int64))
   enddo
   call put(line, n, achar(10))
   call capture_stderr(line(1:n))
   call stats_reset(now)
   endsubroutine stats_flush

   ! ---- text without allocation ------------------------------------------------------------------------------------
   pure recursive subroutine put(buf, n, text)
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

   pure recursive subroutine put_int(buf, n, v)
   !< `v` as C's `%d` appended to `buf` at `n`.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(int32),   intent(inout) :: n   !< Characters in use.
   integer(int64),   intent(in)    :: v   !< Value.
   character(len=20)               :: d   !< Its digits, from the right.
   integer(int64)                  :: a   !< What is left.
   integer                         :: k   !< Digits.

   if (v < 0_int64) call put(buf, n, '-')
   a = abs(v)
   k = len(d)
   do
      d(k:k) = achar(48 + int(mod(a, 10_int64)))
      a = a / 10_int64
      if (a == 0_int64) exit
      k = k - 1
   enddo
   call put(buf, n, d(k:))
   endsubroutine put_int

   pure recursive subroutine put_hex(buf, n, v)
   !< `v` (not negative) as C's `%x` appended to `buf` at `n`.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(int32),   intent(inout) :: n   !< Characters in use.
   integer(int64),   intent(in)    :: v   !< Value.
   character(len=*), parameter     :: HEX = '0123456789abcdef' !< Digits.
   character(len=16)               :: d   !< Its digits, from the right.
   integer(int64)                  :: a   !< What is left.
   integer                         :: k   !< Digits.

   a = max(v, 0_int64)
   k = len(d)
   do
      d(k:k) = HEX(int(mod(a, 16_int64)) + 1:int(mod(a, 16_int64)) + 1)
      a = a / 16_int64
      if (a == 0_int64) exit
      k = k - 1
   enddo
   call put(buf, n, d(k:))
   endsubroutine put_hex
endmodule figure_hub_window
