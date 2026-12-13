!< figure_hub_loop, the frame loop on the Fortran path: init, begin, end, shutdown in every mode; its state and input.
module figure_hub_loop
!< figure_hub_loop, the frame loop on the Fortran path: init, begin, end, shutdown in every mode; its state and input.
!<
!< szaghi/figure#15 G3, H4 (S3), H5 and H6 (S0). The seam of the hub's frame loop: the same names on both paths. Here
!< the loop is Fortran: native/figure_native.cpp's `fig_init_headless` (and `fig_init`'s FIGURE_CAPTURE_HEADLESS
!< redirect), `fig_init`, `fig_init_remote`, `fig_begin_frame`, `fig_end_frame` and `fig_shutdown`, in the C++'s
!< order, step by step, with their statuses and messages. A begin and an end are a head and a tail every mode shares
!< around the mode's arm (`select case` on the mode): headless here, a window's figure_hub_window's (`win_*`), a
!< remote session's figure_hub_remote_loop's (`rem_*`); an init is the mode's (`headless_start`, `window_start`,
!< `remote_start`) around the contexts every mode makes (`create_contexts`); a shutdown releases the mode's objects
!< around `destroy_contexts`. A window (H5) and a remote session (H6) start here. While the loop runs
!< (`hub_loop_active`) every entry answers from the Fortran state. Otherwise, where the C++ hub answers
!< (figure_core_refloop's `REF_C_HUB`, implementation A), each calls its C entry, so that a caller rerouted here behaves
!< as before while the C++ loop runs; without it (implementation B) each answers as the C++ does before its init: a
!< task refused, "figure is not initialized", an argument the C++ checks first refused first, the queries' empty
!< answers. The settings made before init (lazy redraw, the remote settings, confirm-quit, a quit, the frames asked
!< for, the frame options, the render threads) are kept here on both and last into the session, as the C++'s `st`,
!< reset only by a shutdown (`settings_forget`; with or without a session). Its parts:
!<
!< - the lifecycle (`loop_frame_options`, `loop_init`, `loop_init_headless`, `loop_init_remote`, `loop_begin_frame`,
!<   `loop_end_frame`, `loop_shutdown`), calling the Fortran path's modules directly where the C++ calls them through
!<   hooks: the scope record (`sc_frame_begin`, `sc_frame_end`, `sc_reset`), the application layer (`hook_frame_begin`,
!<   `hook_draw`, `hook_shutdown`), the file browser (`browser_draw`, `browser_reset`), the style engine
!<   (`initial_hook`, `system_hook`), the font registry (`font_context`, `font_fallbacks`, `font_clear`), the processes
!<   (`processes_shutdown`), the CPU renderer (`renderer_cpu_picture`); and, through figure_core_refloop (C entries on
!<   A, nothing on B), the C++ hub's lists of the parts linked where referenced (`ref_on_frame_end`,
!<   `ref_on_shutdown`: Markdown's shutdown), a side-by-side test's frame hook (`ref_call_frame_hook`) and render
!<   threads (`ref_render_threads_value`; B: `loop_render_threads`' own), ImPlot's and ImPlot3D's contexts where the
!<   plot side is linked (`ref_implot_contexts`);
!< - the small state (`loop_set_lazy`, `loop_set_confirm_quit`, `loop_quit_requested`, `loop_quit`, `loop_set_title`,
!<   `loop_title`, `loop_input_quit`, `loop_request_frames`, `loop_app_wake`, `loop_content_scale`), most of it
!<   figure_hub_state's; the remote settings (`loop_set_remote_fps`, `loop_set_remote_compress`,
!<   `loop_set_remote_lossy`, `loop_set_remote_token`, `loop_remote_token`: figure_hub_remote_loop's, its frame-rate
!<   cap and the server's);
!< - the pictures (`loop_save_image`, `loop_image_result`, `loop_test_capture`: figure_hub_pictures'; `cpu_pictures`,
!<   headless and remote: the CPU renderer draws the frame once for the capture's file, save_image's PNG and
!<   test_capture's), the textures (figure_hub_textures' `loop_texture_*`, `loop_cpu_texture`; a window's and a remote
!<   session's device registered at their init, `textures_device`), the drops and the synthetic input
!<   (figure_hub_input), the capture (figure_hub_capture), the last link opened (`loop_opened_url`: kept in every mode,
!<   then opened by the window's back end unless a capture runs, or by the remote page).
!<
!< Dear ImGui's context is reached through implementation A's figure_core_loop. While the Fortran loop runs, the hub's
!< entries still reached through A's seam read its state from a mirror (`ref_loop_mirror`, `fig_loop_mirror`: the mode,
!< a frame open, the capture), and the hub's frames and textures are forwarded here (`ref_set_loop_hooks`); B's seam
!< has no C++ to tell. What the modes below the
!< loop reach above them is registered, not used: the waker (`hub_set_waker`), the style's listener
!< (`hub_set_style_listener`), the textures' device (`textures_device`). FIGURE's title bar and the
!< notifications are figure_hub_frame's, owned by this loop from its init (`frame_init`) to its shutdown (`frame_reset`)
!< and drawn where the hub draws its own: the bar opened right after `NewFrame` and closed after the scope record's end,
!< the notifications after the application layer's message boxes. Main thread only, but the
!< entries the C++ allows from any thread (`loop_set_lazy`, `loop_set_confirm_quit`, `loop_quit_requested`, `loop_quit`,
!< `loop_request_frames`, `loop_app_wake`, `loop_content_scale`); every procedure is `recursive`.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funloc, c_int, &
                                        c_funptr, c_long_long, c_loc, c_null_char, c_null_funptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_app_layer, only : hook_draw, hook_frame_begin, hook_shutdown
use figure_core_refloop, only : REF_C_HUB, ref_begin_frame, ref_call_frame_hook, ref_dropped, ref_dropped_path,      &
                                ref_end_frame, ref_frame_options, ref_image_result, ref_implot_contexts,              &
                                ref_input_drop, ref_input_key, ref_input_mouse_button, ref_input_mouse_pos,           &
                                ref_input_next_frame, ref_input_quit, ref_input_text, ref_input_wheel, ref_item_click, &
                                ref_item_type, ref_loop_mirror, ref_menu_click, ref_on_frame_end, ref_on_shutdown,    &
                                ref_opened_url, ref_remote_token, ref_render_threads, ref_render_threads_value,       &
                                ref_save_image, ref_set_lazy, ref_set_loop_hooks, ref_set_remote_compress,            &
                                ref_set_remote_fps, ref_set_remote_lossy, ref_set_remote_token, ref_set_title,        &
                                ref_shutdown, ref_test_capture, ref_test_run, ref_title
use figure_core_loop, only : core_context_create, core_context_destroy, core_end_frame, core_font_size_base,  &
                             core_io_backend_headless, core_io_config_defaults, core_io_delta_time,              &
                             core_io_display_size, core_io_view, core_items_frame_begin, core_items_reset,        &
                             core_apply_layout, core_new_frame, core_platform_headless, core_render,              &
                             core_textures_ack_headless
use figure_font_registry, only : font_clear, font_context, font_fallbacks
use figure_hub_capture, only : capture_count_reached, capture_due, capture_frame_drawn, capture_frame_input, &
                               capture_getenv, capture_on, capture_reset, capture_setup, capture_stderr, capture_write
use figure_hub_frame, only : frame_bar_close, frame_bar_open, frame_hit_test, frame_init, frame_notes_draw, &
                             frame_release_gl, frame_reset
use figure_hub_input, only : in_apply, in_drop, in_dropped, in_dropped_path, in_item_click, in_item_type, in_key,    &
                             in_menu_click, in_mouse_button, in_mouse_pos, in_next_frame, in_queue_empty, in_reset,  &
                             in_take_drops, in_test_run, in_text, in_wheel
use figure_hub_leaves, only : hub_time
use figure_hub_pictures, only : pic_buffer, pic_due, pic_image_result, pic_reset, pic_save_image, pic_test_capture, &
                                pic_write
use figure_hub_remote_loop, only : rem_attach, rem_background, rem_begin_wait, rem_clipboard_get, rem_clipboard_set, &
                                   rem_init, rem_new_frame, rem_open_url, rem_present, rem_ready, rem_set_compress,   &
                                   rem_set_fps, rem_set_lossy, rem_set_token, rem_shutdown, rem_texture_create,       &
                                   rem_texture_destroy, rem_texture_pixels, rem_texture_update, rem_token, rem_waker
use figure_hub_state, only : HUB_MODE_HEADLESS, HUB_MODE_NONE, HUB_MODE_REMOTE, HUB_MODE_WINDOW, hub_app_wake,         &
                             hub_capture_on, hub_content_scale, hub_frame_without_event, hub_frames_at_least,            &
                             hub_frames_left, hub_in_frame, hub_loop_active, hub_loop_start, hub_loop_stop, hub_mode,    &
                             hub_quit, hub_quit_click, hub_quit_now_take, hub_quit_requested, hub_request_frames,        &
                             hub_set_capture_on, hub_set_confirm_quit, hub_set_content_scale, hub_set_in_frame,          &
                             hub_set_style_listener, hub_set_waker, hub_set_window_handle, hub_settings_forget,          &
                             hub_style_get, hub_system_theme_take, hub_wake_reset
use figure_hub_textures, only : hook_texture_create, hook_texture_destroy, hook_texture_update, loop_cpu_texture, &
                                loop_texture_create, loop_texture_destroy, loop_texture_update, textures_device,  &
                                textures_device_pixels, textures_release, textures_reset
use figure_hub_types, only : ROLE_COUNT, theme_color
use figure_hub_window, only : win_backends_init, win_backends_shutdown, win_begin_wait, win_init, win_new_frame,      &
                              win_open_url, win_present, win_set_title, win_shutdown, win_texture_create,             &
                              win_texture_destroy, win_texture_update, win_waker
use figure_os_browser, only : browser_draw, browser_reset
use figure_os_process, only : processes_shutdown
use figure_os_sdl, only : os_fail
use figure_os_task, only : os_task_refuse
use figure_renderer, only : renderer_cpu_picture
use figure_scope_record, only : sc_frame_begin, sc_frame_end, sc_reset
use figure_style_engine, only : initial_hook, system_hook

implicit none
private
public :: loop_frame_options, loop_init, loop_init_headless, loop_init_remote, loop_begin_frame, loop_end_frame
public :: loop_shutdown
public :: loop_set_lazy, loop_set_confirm_quit, loop_quit_requested, loop_quit, loop_set_title, loop_title
public :: loop_input_quit, loop_request_frames, loop_app_wake, loop_content_scale
public :: loop_set_remote_fps, loop_set_remote_compress, loop_set_remote_lossy, loop_set_remote_token, loop_remote_token
public :: loop_save_image, loop_image_result, loop_test_capture
public :: loop_texture_create, loop_texture_update, loop_texture_destroy, loop_cpu_texture
public :: loop_dropped, loop_dropped_path
public :: loop_input_next_frame, loop_input_mouse_pos, loop_input_mouse_button, loop_input_wheel, loop_input_key
public :: loop_input_text, loop_input_drop, loop_item_click, loop_item_type, loop_menu_click, loop_test_run
public :: loop_opened_url, loop_render_threads

integer(c_int), parameter :: MAX_WAIT_FRESH = 500_c_int !< `st.max_wait_ms`'s initial value [ms].
character(len=*), parameter :: NOT_INITIALIZED = 'figure is not initialized' !< The C++'s message before init.

type, bind(C) :: atomic_int
   !< SDL_AtomicInt: read and written only through SDL's atomic functions.
   integer(c_int) :: value = 0_c_int !< The value.
endtype atomic_int

interface
   ! ---- SDL -------------------------------------------------------------------------------------------------------------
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
endinterface

! The frame options of the next init (`frame_options`; the session's frame is figure_hub_frame's)
integer(c_int),                save :: opt_decorations = 0_c_int !< 0 native, 1 figure.
integer(c_int),                save :: opt_buttons = 0_c_int     !< 0 the platform's side, 1 right, 2 left.
! The session's state (`st`'s fields of the loop that figure_hub_state does not keep)
type(atomic_int),              save :: lazy = atomic_int(1_c_int)            !< `st.lazy`.
type(atomic_int),              save :: max_wait_ms = atomic_int(MAX_WAIT_FRESH) !< `st.max_wait_ms`.
character(len=:), allocatable, save :: title                     !< `st.title`.
integer(c_int),                save :: render_threads = 0_c_int  !< `render_threads` (no C++ hub: B's).
! The last link opened (`opened_url`) and the headless clipboard (`headless_clipboard`, NUL-terminated)
character(len=:), allocatable,              save :: opened_url
character(kind=c_char), allocatable, target, save :: clipboard(:)

contains
   ! ---- the lifecycle ----------------------------------------------------------------------------------------------
   recursive function loop_frame_options(decorations, buttons) result(status)
   !< `fig_frame_options`: the frame options of the next init (before it): decorations 0 native, 1 figure; buttons 0
   !< the platform's side, 1 right, 2 left. Given to the C++ hub too where it answers (`REF_C_HUB`): its init may be the
   !< next.
   integer(c_int), intent(in) :: decorations !< Decorations.
   integer(c_int), intent(in) :: buttons     !< Buttons.
   integer(c_int)             :: status      !< Status.

   status = frame_options_c(decorations, buttons)
   if (status /= FIG_OK) return
   if (decorations < 0_c_int .or. decorations > 1_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, "init: decorations is 'native' or 'figure'")
      return
   endif
   if (buttons < 0_c_int .or. buttons > 2_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, "init: buttons is 'right' or 'left'")
      return
   endif
   if (hub_mode() /= HUB_MODE_NONE) return ! the init that follows fails: "figure is already initialized"
   opt_decorations = decorations
   opt_buttons = buttons
   endfunction loop_frame_options

   recursive function loop_init(title_text, width, height, vsync) result(status)
   !< `fig_init`: a window (figure_hub_window); with FIGURE_CAPTURE and FIGURE_CAPTURE_HEADLESS set (and not "0"), the
   !< same program headless at the window's size, drawn by the CPU renderer.
   character(len=*), intent(in) :: title_text !< The window's title.
   integer(c_int),   intent(in) :: width      !< Width [pixels].
   integer(c_int),   intent(in) :: height     !< Height [pixels].
   integer(c_int),   intent(in) :: vsync      !< 1: vsync.
   integer(c_int)               :: status     !< Status.
   character(len=:), allocatable :: prefix    !< FIGURE_CAPTURE.
   character(len=:), allocatable :: headless  !< FIGURE_CAPTURE_HEADLESS.

   if (hub_mode() /= HUB_MODE_NONE) then
      status = os_fail(FIG_ERR_STATE, 'figure is already initialized')
      return
   endif
   if (width <= 0_c_int .or. height <= 0_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'window size must be positive')
      return
   endif
   if (capture_getenv('FIGURE_CAPTURE', prefix) .and. capture_getenv('FIGURE_CAPTURE_HEADLESS', headless)) then
      if (len(prefix) > 0 .and. len(headless) > 0 .and. .not. (len(headless) == 1 .and. headless == '0')) then
         status = headless_start(width, height, .true.)
         if (status == FIG_OK) title = title_text
         return
      endif
   endif
   status = window_start(title_text, width, height, vsync)
   endfunction loop_init

   recursive function loop_init_headless(width, height) result(status)
   !< `fig_init_headless`: the contexts on a virtual `width` x `height` display, without window or GPU: the Fortran
   !< loop starts.
   integer(c_int), intent(in) :: width  !< Width [pixels].
   integer(c_int), intent(in) :: height !< Height [pixels].
   integer(c_int)             :: status !< Status.

   status = headless_start(width, height, .false.)
   endfunction loop_init_headless

   recursive function headless_start(width, height, captured) result(status)
   !< `fig_init_headless`, and `st.window_capture` set when `fig_init` redirected a window's program here (captured).
   integer(c_int), intent(in) :: width    !< Width [pixels].
   integer(c_int), intent(in) :: height   !< Height [pixels].
   logical,        intent(in) :: captured !< A window's program captured headless.
   integer(c_int)             :: status   !< Status.

   if (hub_mode() /= HUB_MODE_NONE) then
      status = os_fail(FIG_ERR_STATE, 'figure is already initialized')
      return
   endif
   if (width <= 0_c_int .or. height <= 0_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'display size must be positive')
      return
   endif
   call create_contexts()
   ! the display, the back end, the platform
   call core_io_display_size(real(width, c_float), real(height, c_float))
   call core_io_backend_headless()
   if (allocated(clipboard)) deallocate(clipboard)
   allocate(clipboard(1))
   clipboard(1) = c_null_char
   opened_url = '' ! a link opens nothing: Dear ImGui's default would run xdg-open and wait for it
   call core_platform_headless(c_funloc(clipboard_set), c_funloc(clipboard_get), c_funloc(open_in_shell),          &
                               c_funloc(sampler_from_texture), c_funloc(sampler_reset), c_funloc(sampler_linear), &
                               c_funloc(sampler_nearest))
   call capture_setup()
   ! the mode: loop_starts
   call hub_loop_start(HUB_MODE_HEADLESS, hub_time)
   call hub_set_capture_on(capture_on())
   status = frame_options_c(0_c_int, 0_c_int) ! the hub's options of an init consumed, as its init does
   call ref_loop_mirror(HUB_MODE_HEADLESS, 0_c_int, merge(1_c_int, 0_c_int, capture_on()))
   call ref_set_loop_hooks(c_funloc(frames_hook), c_funloc(hook_texture_create), c_funloc(hook_texture_update), &
                           c_funloc(hook_texture_destroy))
   call browser_reset(1_c_int, 0_c_int) ! tests: the recent folders in memory, or in the file a test names
   title = ''
   ! the bar drawn, its actions recorded as state (tests); a window's program captured headless: its icon in the bar
   call frame_init(opt_decorations == 1_c_int, &
                   opt_buttons == 2_c_int .or. (opt_buttons == 0_c_int .and. buttons_left_default()), captured)
   call options_consumed()
   call initial_hook() ! apply_initial_style
   status = FIG_OK
   endfunction headless_start

   recursive function window_start(title_text, width, height, vsync) result(status)
   !< `fig_init` after its checks and the capture's redirect: SDL's video, the window and its GL context
   !< (figure_hub_window), the contexts, the back ends and the renderer, then the loop starts in window mode.
   character(len=*), intent(in) :: title_text  !< The window's title.
   integer(c_int),   intent(in) :: width       !< Width [logical pixels].
   integer(c_int),   intent(in) :: height      !< Height [logical pixels].
   integer(c_int),   intent(in) :: vsync       !< 1: vsync.
   integer(c_int)               :: status      !< Status.
   integer(c_int)               :: decorations !< The frame options this init takes.
   integer(c_int)               :: buttons     !< Buttons.
   type(c_ptr)                  :: window      !< SDL_Window*.
   real(c_float)                :: scale       !< The content scale.

   decorations = opt_decorations
   buttons = opt_buttons
   status = win_init(title_text, width, height, vsync, decorations, c_funloc(frame_hit_test), window, scale)
   call options_consumed()
   if (status /= FIG_OK) return
   call create_contexts()
   status = win_backends_init(c_funloc(open_in_shell)) ! the style scaled, SDL3's back end, the GL renderer, the opener
   if (status /= FIG_OK) then
      call destroy_contexts()
      call win_shutdown()
      status = os_fail(FIG_ERR_FAILED, 'the OpenGL 3 renderer could not start (a GL function missing)')
      return
   endif
   opened_url = ''
   call hub_set_waker(win_waker) ! before the loop runs: a thread may wake it at once
   call hub_loop_start(HUB_MODE_WINDOW, hub_time)
   call hub_set_window_handle(window)
   call hub_set_content_scale(scale)
   call hub_set_capture_on(capture_on())
   call textures_device(win_texture_create, win_texture_update, win_texture_destroy)
   status = frame_options_c(0_c_int, 0_c_int) ! the hub's options of an init consumed, as its init does
   call ref_loop_mirror(HUB_MODE_WINDOW, 0_c_int, merge(1_c_int, 0_c_int, capture_on()))
   call ref_set_loop_hooks(c_funloc(frames_hook), c_funloc(hook_texture_create), c_funloc(hook_texture_update), &
                           c_funloc(hook_texture_destroy))
   call browser_reset(1_c_int, merge(0_c_int, 1_c_int, capture_on())) ! a capture reads nothing of the user's
   title = title_text
   call frame_init(decorations == 1_c_int, &
                   buttons == 2_c_int .or. (buttons == 0_c_int .and. buttons_left_default()), .false.)
   call initial_hook() ! apply_initial_style
   status = FIG_OK
   endfunction window_start

   recursive function loop_init_remote(width, height, host, port, bound_port) result(status)
   !< `fig_init_remote`: the UI in a web browser, served by figure_remote_server; the Fortran loop starts in remote
   !< mode.
   integer(c_int),   intent(in)  :: width      !< Width [pixels].
   integer(c_int),   intent(in)  :: height     !< Height [pixels].
   character(len=*), intent(in)  :: host       !< Address to listen on ('': 127.0.0.1).
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one).
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   integer(c_int)                :: status     !< Status.

   status = remote_start(width, height, host, port, bound_port)
   endfunction loop_init_remote

   recursive function remote_start(width, height, host, port, bound_port) result(status)
   !< `fig_init_remote`: the server started (figure_hub_remote_loop), the contexts on a `width` x `height` display
   !< until the browser sends its size, the platform's functions, then the loop starts in remote mode.
   integer(c_int),   intent(in)  :: width      !< Width [pixels].
   integer(c_int),   intent(in)  :: height     !< Height [pixels].
   character(len=*), intent(in)  :: host       !< Address to listen on ('': 127.0.0.1).
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one).
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   integer(c_int)                :: status     !< Status.

   bound_port = 0_c_int
   if (hub_mode() /= HUB_MODE_NONE) then
      status = os_fail(FIG_ERR_STATE, 'figure is already initialized')
      return
   endif
   if (width <= 0_c_int .or. height <= 0_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'display size must be positive')
      return
   endif
   if (port < 0_c_int .or. port > 65535_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'port must be in 0..65535')
      return
   endif
   call options_consumed() ! the browser's page has no window frame to draw
   status = frame_options_c(0_c_int, 0_c_int) ! the hub's too
   status = rem_init(host, port, bound_port)
   if (status /= FIG_OK) return
   call create_contexts()
   call core_io_display_size(real(width, c_float), real(height, c_float)) ! until the browser sends its size
   call rem_attach() ! the renderer's flags, the platform's name
   ! the clipboard the server's, a link opened by the page, the samplers' callbacks the CPU renderer follows
   call core_platform_headless(c_funloc(rem_clipboard_set), c_funloc(rem_clipboard_get), c_funloc(open_in_shell),  &
                               c_funloc(sampler_from_texture), c_funloc(sampler_reset), c_funloc(sampler_linear), &
                               c_funloc(sampler_nearest))
   opened_url = ''
   call capture_setup()
   call hub_set_waker(rem_waker) ! before the loop runs: a thread may wake it at once
   call hub_loop_start(HUB_MODE_REMOTE, hub_time)
   call hub_set_capture_on(capture_on())
   call textures_device(rem_texture_create, rem_texture_update, rem_texture_destroy)
   call textures_device_pixels(rem_texture_pixels)
   call ref_loop_mirror(HUB_MODE_REMOTE, 0_c_int, merge(1_c_int, 0_c_int, capture_on()))
   call ref_set_loop_hooks(c_funloc(frames_hook), c_funloc(hook_texture_create), c_funloc(hook_texture_update), &
                           c_funloc(hook_texture_destroy))
   call hub_set_style_listener(rem_background) ! the page's background at each style's commit, the initial one first
   call browser_reset(1_c_int, 1_c_int)
   title = ''
   call frame_init(.false., .false., .false.)
   call initial_hook() ! apply_initial_style
   call rem_ready() ! the frame-rate cap's clock
   status = FIG_OK
   endfunction remote_start

   recursive function loop_begin_frame(running) result(status)
   !< `fig_begin_frame`: a frame begins; `running` 0 when the loop ends (quit, the frames a capture asked written). The
   !< head every mode shares, the mode's arm (a window waits for events, a remote session for the network, headless
   !< never waits), the tail every mode shares.
   integer(c_int), intent(out) :: running       !< 1: the loop goes on.
   integer(c_int)              :: status        !< Status.
   logical                     :: got           !< The wait ended on input.
   logical                     :: theme_changed !< A window's system theme changed.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then ! the C++ hub's loop, or its answer before init
         status = ref_begin_frame(running)
         return
      endif
      running = 0_c_int ! no C++ hub: its answer before init
      if (os_task_refuse('app%next_frame', 14_c_int) /= 0_c_int) then ! a task does not draw
         status = FIG_ERR_STATE
         return
      endif
      status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      return
   endif
   running = 0_c_int
   if (os_task_refuse('app%next_frame', 14_c_int) /= 0_c_int) then ! a task does not draw
      status = FIG_ERR_STATE
      return
   endif
   running = 0_c_int
   if (hub_in_frame()) then
      status = os_fail(FIG_ERR_STATE, 'begin_frame called twice without end_frame')
      return
   endif
   running = 1_c_int
   status = FIG_OK
   if (hub_quit_now_take()) then ! fig_quit, in every mode
      running = 0_c_int
      return
   endif
   if (hub_system_theme_take()) then ! a test's change of the system's light or dark setting, handled as SDL's event
      if (system_hook() /= 0_c_int) call hub_frames_at_least(3_c_int)
   endif
   if (capture_count_reached()) then ! capture: enough frames written (every mode)
      running = 0_c_int
      return
   endif
   select case (hub_mode())
   case (HUB_MODE_WINDOW) ! lazy redraw: once settled, wait for an event or max_wait
      call win_begin_wait(loop_idle(), SDL_GetAtomicInt(max_wait_ms), running, got, theme_changed)
      if (theme_changed) then ! SDL's event, a test's setting not overriding it
         if (system_hook() /= 0_c_int) call hub_frames_at_least(3_c_int)
      endif
      if (hub_quit_now_take()) running = 0_c_int ! fig_quit from another thread during the wait (which it ended)
      if (running == 0_c_int) return ! quitting: no frame is opened
      call frames_after_wait(got)
      call win_new_frame() ! the renderer's and the back end's new frame, or the capture's input
   case (HUB_MODE_REMOTE) ! the same lazy redraw, waiting on the network; then the frame-rate cap
      call rem_begin_wait(loop_idle(), SDL_GetAtomicInt(max_wait_ms), got)
      if (hub_quit_now_take()) then ! fig_quit from another thread during the wait (which it ended)
         running = 0_c_int
         return
      endif
      call frames_after_wait(got)
      call rem_new_frame() ! the frame's time, the capture's input
   case default ! headless
      call hub_wake_reset() ! headless mode never waits: a wake-up has nothing to end
      call core_io_delta_time(1.0_c_float / 60.0_c_float)
      if (capture_on()) call capture_frame_input()
      call hub_frame_without_event() ! the frames asked for (test_run waits for none), counted down as in window mode
   endselect
   call core_items_frame_begin() ! the items of the frame that ended: what paths find now
   call in_apply() ! a test's queued input
   call in_take_drops()
   call hook_frame_begin() ! the application layer: the preferences saved every 30 s
   call core_apply_layout() ! a layout asked for by load_layout: between frames, as Dear ImGui wants it
   call font_fallbacks() ! the fallback fonts added inside the last frame
   call core_new_frame()
   call set_in_frame(.true.)
   call frame_bar_open() ! FIGURE's title bar: the frame's first drawing
   call sc_frame_begin() ! the scope record: after FIGURE's own bar
   endfunction loop_begin_frame

   recursive function loop_end_frame() result(status)
   !< `fig_end_frame`: the frame ends, is rendered and its pictures written: a window's by the GPU, read back; headless
   !< and remote by the CPU renderer (a remote frame sent first).
   integer(c_int) :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then ! the C++ hub's loop, or its answer before init
         status = ref_end_frame()
         return
      endif
      if (os_task_refuse('app%next_frame', 14_c_int) /= 0_c_int) then ! no C++ hub: its answer before init
         status = FIG_ERR_STATE
         return
      endif
      status = os_fail(FIG_ERR_STATE, 'end_frame without begin_frame')
      return
   endif
   if (os_task_refuse('app%next_frame', 14_c_int) /= 0_c_int) then ! a task does not draw
      status = FIG_ERR_STATE
      return
   endif
   if (.not. hub_in_frame()) then
      status = os_fail(FIG_ERR_STATE, 'end_frame without begin_frame')
      return
   endif
   call sc_frame_end() ! what the program left open, closed (and reported by the next report)
   call frame_bar_close(title) ! FIGURE's title bar: the title and the buttons, after the program's menus
   call browser_draw() ! FIGURE's file browser, a modal over the program's windows
   call hook_draw()    ! the message boxes, modals over the program's windows
   call frame_notes_draw() ! the notifications, after the program's windows, above them
   call set_in_frame(.false.)
   call ref_on_frame_end() ! the C++ hub's parts linked where referenced
   call core_render()
   select case (hub_mode())
   case (HUB_MODE_WINDOW)
      call win_present() ! the GPU's draw, its pictures read back, the swap
      if (hub_capture_on() .and. .not. capture_on()) then ! the capture's file could not be written: it ends
         call hub_set_capture_on(.false.)
         call ref_loop_mirror(hub_mode(), merge(1_c_int, 0_c_int, hub_in_frame()), 0_c_int)
      endif
   case (HUB_MODE_REMOTE)
      call rem_present() ! the frame sent (the atlas's pixels kept there first)
      call cpu_pictures()
   case default ! headless
      call core_textures_ack_headless() ! before any picture: the atlas' pages answered
      call cpu_pictures()
   endselect
   status = FIG_OK
   endfunction loop_end_frame

   recursive subroutine loop_shutdown()
   !< `fig_shutdown`: the session ends (safe in any state): the application layer's preferences saved, the parts
   !< linked where referenced told, the captured children ended, a frame left open closed, a window's GL objects
   !< released, the contexts destroyed, the server stopped or the window closed, then every state forgotten, the
   !< settings kept for the next init too (`st = state_t{}`). Without a session, what the C++'s does without one.
   integer(c_int), parameter :: NO = 0_c_int !< The C false.
   integer(c_int)            :: m            !< The session's mode.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         call ref_shutdown() ! the C++ hub's: its loop's session ended, or its state forgotten
      else ! no C++ hub: its shutdown without a session
         call hook_shutdown()
         call processes_shutdown()
         call in_reset()
         call capture_reset()
         call textures_reset()
         call pic_reset()
         title = ''
         call sc_reset()
         call frame_reset()
         call browser_reset(NO, NO)
      endif
      call settings_forget()
      return
   endif
   m = hub_mode()
   call hook_shutdown() ! the preferences saved while the contexts exist, then forgotten
   call ref_on_shutdown() ! the C++ hub's parts linked where referenced: Markdown's context, fonts and images
   call processes_shutdown() ! the captured children end with the program
   if (hub_in_frame()) then
      call sc_frame_end() ! what the program left open, closed
      call core_end_frame()
      call set_in_frame(.false.)
   endif
   if (m == HUB_MODE_WINDOW) then ! the GL objects, while the context is current
      call frame_release_gl() ! the bar's icon
      call textures_release() ! the program's textures
      call win_backends_shutdown() ! the renderer, SDL3's back end
   endif
   call destroy_contexts()
   call core_items_reset()
   call in_reset()
   if (m == HUB_MODE_REMOTE) call rem_shutdown() ! the server stopped
   if (m == HUB_MODE_WINDOW) call win_shutdown() ! the GL context, the window, SDL's video
   ! the state forgotten (st, cap, img, test_capture_path, render_threads)
   call ref_set_loop_hooks(c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr)
   call hub_loop_stop()
   call capture_reset()
   call textures_reset()
   call pic_reset()
   title = ''
   call settings_forget()
   call ref_loop_mirror(NO, NO, NO)
   call sc_reset()
   call frame_reset() ! the bar's state and the notifications forgotten (its texture went with the others)
   call browser_reset(NO, NO)
   endsubroutine loop_shutdown

   ! ---- the small state ------------------------------------------------------------------------------------------------
   recursive subroutine loop_set_lazy(enabled, max_wait)
   !< `fig_set_lazy`: lazy redraw, and the longest wait [s] (a headless loop never waits).
   logical,        intent(in) :: enabled  !< Lazy.
   real(c_double), intent(in) :: max_wait !< Longest wait [s].

   if (.not. hub_loop_active()) then ! kept for the next init (and given to the C++ hub where it answers)
      if (REF_C_HUB) call ref_set_lazy(merge(1_c_int, 0_c_int, enabled), max_wait)
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its setting alone
   endif
   if (max_wait > 0.0_c_double) then
      call set_atomic(max_wait_ms, int(max_wait * 1000.0_c_double, c_int))
   else
      call set_atomic(max_wait_ms, 0_c_int)
   endif
   call set_atomic(lazy, merge(1_c_int, 0_c_int, enabled))
   endsubroutine loop_set_lazy

   recursive subroutine loop_set_confirm_quit(on)
   !< `fig_set_confirm_quit`: a quit request is reported instead of ending the loop.
   logical, intent(in) :: on !< Confirm first.

   call hub_set_confirm_quit(on)
   endsubroutine loop_set_confirm_quit

   recursive function loop_quit_requested() result(requested)
   !< `fig_quit_requested`: a quit request not yet read (read once).
   logical :: requested !< Requested.

   requested = hub_quit_requested()
   endfunction loop_quit_requested

   recursive subroutine loop_quit()
   !< `fig_quit`, from any thread: the next begin ends the loop.

   call hub_quit()
   endsubroutine loop_quit

   recursive function loop_set_title(text) result(status)
   !< `fig_set_title`: the window's title, kept in every mode (shown in window mode).
   character(len=*), intent(in) :: text   !< Title.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_set_title(text, len(text, c_int))
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   title = text
   status = FIG_OK
   if (hub_mode() == HUB_MODE_WINDOW) status = win_set_title(text) ! shown
   endfunction loop_set_title

   recursive subroutine loop_title(text)
   !< `fig_title`: the window's title ('' before init). A subroutine: gfortran keeps the length of a deferred-length
   !< function result in static storage.
   character(len=:), allocatable, intent(out) :: text    !< Title.
   character(kind=c_char)                     :: none(1) !< No buffer (the length only).
   integer(c_int)                             :: n       !< Its length.

   if (.not. hub_loop_active()) then
      n = 0_c_int
      if (REF_C_HUB) n = ref_title(none, 0_c_int)
      allocate(character(len=n) :: text)
      if (n > 0_c_int) n = ref_title(text, n)
      return
   endif
   text = ''
   if (allocated(title)) text = title
   endsubroutine loop_title

   recursive function loop_input_quit() result(status)
   !< `fig_input_quit`: a quit request as the window's close button makes it (tests).
   integer(c_int) :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_quit()
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   call hub_quit_click()
   status = FIG_OK
   endfunction loop_input_quit

   recursive subroutine loop_request_frames(n)
   !< `fig_request_frames`, from any thread: at least `n` more frames, the first at once.
   integer(c_int), intent(in) :: n !< Frames.

   call hub_request_frames(n)
   endsubroutine loop_request_frames

   recursive subroutine loop_app_wake()
   !< `fig_app_wake`, from any thread: the next frame starts without waiting.

   call hub_app_wake()
   endsubroutine loop_app_wake

   recursive function loop_content_scale() result(scale)
   !< `fig_content_scale`: the display's content scale.
   real(c_double) :: scale !< Scale.

   scale = hub_content_scale()
   endfunction loop_content_scale

   ! ---- the remote settings -------------------------------------------------------------------------------------------
   recursive subroutine loop_set_remote_fps(max_fps)
   !< `fig_set_remote_fps`: remote mode's frame-rate cap, at most `max_fps` frames a second (0 or less: no cap).
   real(c_double), intent(in) :: max_fps !< Frames a second.

   if (.not. hub_loop_active()) then ! kept for the next init (and given to the C++ hub where it answers)
      if (REF_C_HUB) call ref_set_remote_fps(max_fps)
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its setting alone
   endif
   call rem_set_fps(max_fps)
   endsubroutine loop_set_remote_fps

   recursive subroutine loop_set_remote_compress(mode)
   !< `fig_set_remote_compress`: frames and textures deflated, 0 auto (while the client is the bottleneck), 1 always,
   !< 2 never.
   integer(c_int), intent(in) :: mode !< Mode.

   if (.not. hub_loop_active()) then ! kept for the next init (and given to the C++ hub where it answers)
      if (REF_C_HUB) call ref_set_remote_compress(mode)
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its setting alone
   endif
   call rem_set_compress(mode)
   endsubroutine loop_set_remote_compress

   recursive subroutine loop_set_remote_lossy(on)
   !< `fig_set_remote_lossy`: a user texture updated in consecutive frames sent as JPEG until it is still (true).
   logical, intent(in) :: on !< JPEG while changing.

   if (.not. hub_loop_active()) then ! kept for the next init (and given to the C++ hub where it answers)
      if (REF_C_HUB) call ref_set_remote_lossy(merge(1_c_int, 0_c_int, on))
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its setting alone
   endif
   call rem_set_lossy(on)
   endsubroutine loop_set_remote_lossy

   recursive subroutine loop_set_remote_token(text)
   !< `fig_set_remote_token`: the access token of the page and the WebSocket (empty: none).
   character(len=*), intent(in) :: text !< Token.

   if (.not. hub_loop_active()) then ! kept for the next init (and given to the C++ hub where it answers)
      if (REF_C_HUB) call ref_set_remote_token(text, len(text, c_int))
      if (hub_mode() /= HUB_MODE_NONE) return ! the C++ hub's loop runs: its setting alone
   endif
   call rem_set_token(text)
   endsubroutine loop_set_remote_token

   recursive function loop_remote_token(buf) result(length)
   !< `fig_remote_token`: the access token into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< The token's length.

   if (.not. hub_loop_active() .and. REF_C_HUB) then
      length = ref_remote_token(buf, len(buf, c_int))
      return
   endif
   length = rem_token(buf)
   endfunction loop_remote_token

   ! ---- the pictures ---------------------------------------------------------------------------------------------------
   recursive function loop_save_image(path, x0, y0, x1, y1) result(status)
   !< `fig_save_image`: a rectangle of the frame [pixels] as a PNG, written when this frame is rendered.
   character(len=*), intent(in) :: path   !< File.
   real(c_double),   intent(in) :: x0, y0 !< Top left.
   real(c_double),   intent(in) :: x1, y1 !< Bottom right.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_save_image(path, len(path, c_int), x0, y0, x1, y1)
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = pic_save_image(path, x0, y0, x1, y1)
   endfunction loop_save_image

   recursive function loop_image_result(buf, state, path_len) result(status)
   !< `fig_image_result`: save_image's outcome, once: state 2 written, 3 failed (its message), 0 none yet; the path
   !< into `buf` (what fits), its length.
   character(len=*), intent(inout) :: buf      !< Path.
   integer(c_int),   intent(out)   :: state    !< 0, 2, 3.
   integer(c_int),   intent(out)   :: path_len !< The path's length.
   integer(c_int)                  :: status   !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_image_result(buf, len(buf, c_int), state, path_len)
      else ! nothing asked for
         state = 0_c_int
         path_len = 0_c_int
         status = FIG_OK
      endif
      return
   endif
   status = pic_image_result(buf, state, path_len)
   endfunction loop_image_result

   recursive function loop_test_capture(path) result(status)
   !< `fig_test_capture`: the whole frame as a PNG, written when this frame is rendered (a file of an earlier run
   !< removed at once).
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_test_capture(path, len(path, c_int))
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = pic_test_capture(path)
   endfunction loop_test_capture

   ! ---- drops, the synthetic input, the link opened -------------------------------------------------------------------
   recursive function loop_dropped(count, x, y) result(status)
   !< `fig_dropped`: the paths dropped for this frame, and where.
   integer(c_int), intent(out) :: count  !< Paths.
   real(c_float),  intent(out) :: x      !< Abscissa [pixels].
   real(c_float),  intent(out) :: y      !< Ordinate [pixels].
   integer(c_int)              :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_dropped(count, x, y)
      else ! none, and not initialized
         count = 0_c_int
         x = 0.0_c_float
         y = 0.0_c_float
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_dropped(count, x, y)
   endfunction loop_dropped

   recursive function loop_dropped_path(index, buf) result(length)
   !< `fig_dropped_path`: path `index` (from 1) of this frame's into `buf` (what fits); its length (0: none).
   integer(c_int),   intent(in)    :: index  !< Path.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< Its length [bytes].

   if (.not. hub_loop_active()) then
      length = 0_c_int
      if (REF_C_HUB) length = ref_dropped_path(index, buf, len(buf, c_int))
      return
   endif
   length = in_dropped_path(index, buf)
   endfunction loop_dropped_path

   recursive function loop_input_next_frame() result(status)
   !< `fig_input_next_frame`: a frame boundary in the test's queue.
   integer(c_int) :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_next_frame()
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_next_frame()
   endfunction loop_input_next_frame

   recursive function loop_input_mouse_pos(x, y) result(status)
   !< `fig_input_mouse_pos`: the pointer at (x, y) [pixels].
   real(c_float), intent(in) :: x, y   !< Position.
   integer(c_int)            :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_mouse_pos(x, y)
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_mouse_pos(x, y)
   endfunction loop_input_mouse_pos

   recursive function loop_input_mouse_button(button, down) result(status)
   !< `fig_input_mouse_button`: a button pressed (1) or released (0).
   integer(c_int), intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int), intent(in) :: down   !< 1 pressed.
   integer(c_int)             :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_mouse_button(button, down)
      else
         if (button < 0_c_int .or. button > 2_c_int) then
            status = os_fail(FIG_ERR_ARGUMENT, 'mouse button: 0 left, 1 right, 2 middle')
            return
         endif
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_mouse_button(button, down)
   endfunction loop_input_mouse_button

   recursive function loop_input_wheel(dx, dy) result(status)
   !< `fig_input_wheel`: the wheel turned.
   real(c_float), intent(in) :: dx, dy !< Horizontal, vertical.
   integer(c_int)            :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_wheel(dx, dy)
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_wheel(dx, dy)
   endfunction loop_input_wheel

   recursive function loop_input_key(name, down) result(status)
   !< `fig_input_key`: a key by name pressed (1) or released (0).
   character(len=*), intent(in) :: name   !< Key name.
   integer(c_int),   intent(in) :: down   !< 1 pressed.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_key(name, len(name, c_int), down)
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_key(name, down)
   endfunction loop_input_key

   recursive function loop_input_text(text) result(status)
   !< `fig_input_text`: characters typed.
   character(len=*), intent(in) :: text   !< Text (UTF-8).
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_text(text, len(text, c_int))
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_text(text)
   endfunction loop_input_text

   recursive function loop_input_drop(path, x, y) result(status)
   !< `fig_input_drop`: a path dropped at (x, y) [pixels].
   character(len=*), intent(in) :: path   !< Path.
   real(c_float),    intent(in) :: x, y   !< Where.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_input_drop(path, len(path, c_int), x, y)
      else
         if (len(path) == 0) then
            status = os_fail(FIG_ERR_ARGUMENT, 'test_drop: a path is empty')
            return
         endif
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_drop(path, x, y)
   endfunction loop_input_drop

   recursive function loop_item_click(path, button) result(status)
   !< `fig_item_click`: the item a path names clicked.
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int),   intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_item_click(path, len(path, c_int), button)
      else
         if (button < 0_c_int .or. button > 2_c_int) then
            status = os_fail(FIG_ERR_ARGUMENT, 'test_item_click: button 0 left, 1 right, 2 middle')
            return
         endif
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_item_click(path, button)
   endfunction loop_item_click

   recursive function loop_item_type(path, text) result(status)
   !< `fig_item_type`: text typed into the field a path names.
   character(len=*), intent(in) :: path   !< Path.
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_item_type(path, len(path, c_int), text, len(text, c_int))
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_item_type(path, text)
   endfunction loop_item_type

   recursive function loop_menu_click(path) result(status)
   !< `fig_menu_click`: a menu path clicked, level by level.
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_menu_click(path, len(path, c_int))
      else
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_menu_click(path)
   endfunction loop_menu_click

   recursive function loop_test_run(max_frames, more) result(status)
   !< `fig_test_run`: the frame driver of a test.
   integer(c_int), intent(in)  :: max_frames !< Frames allowed.
   integer(c_int), intent(out) :: more       !< 1: one more frame.
   integer(c_int)              :: status     !< Status.

   if (.not. hub_loop_active()) then
      if (REF_C_HUB) then
         status = ref_test_run(max_frames, more)
      else
         more = 0_c_int
         status = os_fail(FIG_ERR_STATE, NOT_INITIALIZED)
      endif
      return
   endif
   status = in_test_run(max_frames, more)
   endfunction loop_test_run

   recursive function loop_opened_url(buf) result(length)
   !< `fig_opened_url`: the last link opened (ig_text_link_url's click) into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_long_long)            :: length !< Its length [bytes].
   integer                         :: n      !< Copied.

   if (.not. hub_loop_active() .and. REF_C_HUB) then ! else the last link opened, kept across sessions as the C++'s
      length = ref_opened_url(buf, len(buf, c_long_long))
      return
   endif
   length = 0_c_long_long
   if (.not. allocated(opened_url)) return
   length = len(opened_url, c_long_long)
   n = min(len(opened_url), len(buf))
   if (n > 0) buf(1:n) = opened_url(1:n)
   endfunction loop_opened_url

   recursive function loop_render_threads(threads) result(status)
   !< `fig_render_threads` (tests): the threads of the CPU renderer's pictures, 0 the default, 1 to 64; kept until the
   !< shutdown. `FIG_ERR_ARGUMENT` outside [0, 64]. Where the C++ hub answers (`REF_C_HUB`), its setting, which the
   !< Fortran loop reads too (`ref_render_threads_value`).
   integer(c_int), intent(in) :: threads !< Threads.
   integer(c_int)             :: status  !< Status.

   if (REF_C_HUB) then
      status = ref_render_threads(threads)
      return
   endif
   if (threads < 0_c_int .or. threads > 64_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'render threads must be in [0, 64]')
      return
   endif
   render_threads = threads
   status = FIG_OK
   endfunction loop_render_threads

   ! ---- private ----------------------------------------------------------------------------------------------------
   recursive subroutine set_in_frame(yes)
   !< `st.in_frame`, and the hub's mirror of it.
   logical, intent(in) :: yes !< A frame is open.

   call hub_set_in_frame(yes)
   call ref_loop_mirror(hub_mode(), merge(1_c_int, 0_c_int, yes), merge(1_c_int, 0_c_int, capture_on()))
   endsubroutine set_in_frame

   recursive subroutine create_contexts()
   !< `create_contexts`, every mode's: Dear ImGui's context (and ImPlot's and ImPlot3D's where linked), its io's
   !< defaults, the bundled font at 15 logical pixels, no item recorded yet.

   call core_context_create()
   call ref_implot_contexts(1_c_int) ! ImPlot's and ImPlot3D's, where the plot side is linked
   call core_io_config_defaults()
   call font_context() ! the bundled font at 15 logical pixels
   call core_font_size_base(15.0_c_float)
   call core_items_reset() ! no item recorded yet; recording as test_record_items last asked
   endsubroutine create_contexts

   recursive subroutine destroy_contexts()
   !< `destroy_contexts`: the registry's fonts (the atlas'), ImPlot's and ImPlot3D's contexts, Dear ImGui's.

   call font_clear() ! the registry's fonts are the atlas'
   call ref_implot_contexts(0_c_int) ! ImPlot's and ImPlot3D's, where the plot side is linked
   call core_context_destroy()
   endsubroutine destroy_contexts

   recursive function loop_idle() result(idle)
   !< A window or remote loop may wait for input (`st.lazy && st.frames_left <= 0 && !cap.on &&
   !< st.test_input.empty()`).
   logical :: idle !< Idle.

   idle = SDL_GetAtomicInt(lazy) /= 0_c_int .and. hub_frames_left() <= 0_c_int .and. (.not. capture_on()) .and. &
          in_queue_empty()
   endfunction loop_idle

   recursive subroutine frames_after_wait(got)
   !< After a window's or remote wait: input arrived, a few frames to answer it; else one frame fewer to draw.
   logical, intent(in) :: got !< Input arrived.

   if (got) then
      call hub_frames_at_least(3_c_int)
   else
      call hub_frame_without_event()
   endif
   endsubroutine frames_after_wait

   recursive subroutine cpu_pictures()
   !< `cpu_pictures` (headless and remote): after Render and the textures' answers, the test's frame hook called; the
   !< capture's frame and the pictures asked for rendered by the CPU renderer once for all of them, into
   !< figure_hub_pictures' buffer; the capture's frame counted.
   real(c_float)                      :: dw, dh, sx, sy          !< Display, frame buffer scale.
   integer(c_int)                     :: w, h                    !< The picture [pixels].
   real(c_float)                      :: clear(3)                !< The clear colour.
   type(theme_color)                  :: roles(0:ROLE_COUNT - 1) !< The roles (not used).
   logical                            :: has_roles               !< Not used.
   real(c_float)                      :: title_bar               !< Not used.
   logical                            :: due                     !< The capture writes this frame.
   integer(int64)                     :: n                       !< Bytes.
   integer(int8), pointer, contiguous :: px(:)                   !< The picture.

   call core_io_view(dw, dh, sx, sy)
   w = int(dw * sx, c_int)
   h = int(dh * sy, c_int)
   call hub_style_get(clear, roles, has_roles, title_bar)
   call ref_call_frame_hook(w, h, clear) ! a side-by-side test's (A)
   due = capture_due()
   if (due .or. pic_due()) then
      n = 3_int64 * int(max(w, 0_c_int), int64) * int(max(h, 0_c_int), int64)
      call pic_buffer(n, px)
      if (n > 0_int64) then
         px = 0_int8
         call renderer_cpu_picture(int(w, int32), int(h, int32), clear, px, int(threads_value(), int32))
      endif
      if (due) then
         call capture_write(px, w, h)
         if (.not. capture_on()) then ! the file could not be written: the capture ends
            call hub_set_capture_on(.false.)
            call ref_loop_mirror(hub_mode(), merge(1_c_int, 0_c_int, hub_in_frame()), 0_c_int)
         endif
      endif
      call pic_write(sx, sy, w, h)
   endif
   call capture_frame_drawn()
   endsubroutine cpu_pictures

   recursive subroutine set_atomic(a, v)
   !< An atomic set.
   type(atomic_int), intent(inout) :: a   !< The atomic.
   integer(c_int),   intent(in)    :: v   !< Value.
   integer(c_int)                  :: old !< Previous value.

   old = SDL_SetAtomicInt(a, v)
   endsubroutine set_atomic

   pure recursive function buttons_left_default() result(left)
   !< `frame_buttons_left_default`: the buttons on the left on macOS, on the right elsewhere.
   logical :: left !< Left.

#ifdef __APPLE__
   left = .true.
#else
   left = .false.
#endif
   endfunction buttons_left_default

   recursive subroutine options_consumed()
   !< The frame options taken by an init (`frame_options = frame_options_t{}`).

   opt_decorations = 0_c_int
   opt_buttons = 0_c_int
   endsubroutine options_consumed

   recursive function frame_options_c(d, b) result(status)
   !< The C++ hub's `fig_frame_options` where it answers (`REF_C_HUB`); else nothing (`FIG_OK`).
   integer(c_int), intent(in) :: d, b   !< Decorations, buttons.
   integer(c_int)             :: status !< Status.

   status = FIG_OK
   if (REF_C_HUB) status = ref_frame_options(d, b)
   endfunction frame_options_c

   recursive function threads_value() result(threads)
   !< The render threads of the CPU pictures: the C++ hub's setting where it answers (`REF_C_HUB`), else this loop's.
   integer(c_int) :: threads !< Threads (0 the default).

   if (REF_C_HUB) then
      threads = ref_render_threads_value()
   else
      threads = render_threads
   endif
   endfunction threads_value

   recursive subroutine settings_forget()
   !< The settings kept for the next init forgotten (`st = state_t{}` and `render_threads = 0` at the C++'s shutdown):
   !< lazy redraw and its wait, the remote frame-rate cap, the render threads, the quit and frame requests.

   call set_atomic(lazy, 1_c_int)
   call set_atomic(max_wait_ms, MAX_WAIT_FRESH)
   call rem_set_fps(60.0_c_double) ! st.remote_min_dt's initial value
   render_threads = 0_c_int
   call hub_settings_forget()
   endsubroutine settings_forget

   ! ---- the hooks and the platform's functions -----------------------------------------------------------------------
   recursive subroutine frames_hook(n) bind(C)
   !< The hub's `frames_at_least` while the Fortran loop runs (fig_set_loop_hooks): its frames.
   integer(c_int), value :: n !< Frames.

   if (hub_loop_active()) call hub_frames_at_least(n)
   endsubroutine frames_hook

   recursive subroutine clipboard_set(ctx, text) bind(C)
   !< `headless_set_clipboard`: headless mode's clipboard, its own text.
   type(c_ptr), value              :: ctx  !< ImGuiContext (not used).
   type(c_ptr), value              :: text !< Text, NUL-terminated (NULL: empty).
   character(kind=c_char), pointer :: c(:) !< Its bytes.
   integer                         :: n    !< Its length.

   n = 0
   if (c_associated(text)) then
      call c_f_pointer(text, c, [huge(0)])
      do while (c(n + 1) /= c_null_char)
         n = n + 1
      enddo
   endif
   if (allocated(clipboard)) deallocate(clipboard)
   allocate(clipboard(n + 1))
   if (n > 0) clipboard(1:n) = c(1:n)
   clipboard(n + 1) = c_null_char
   endsubroutine clipboard_set

   recursive function clipboard_get(ctx) result(text) bind(C)
   !< `headless_get_clipboard`: the clipboard's text, NUL-terminated.
   type(c_ptr), value :: ctx  !< ImGuiContext (not used).
   type(c_ptr)        :: text !< Text.

   if (.not. allocated(clipboard)) then
      allocate(clipboard(1))
      clipboard(1) = c_null_char
   endif
   text = c_loc(clipboard(1))
   endfunction clipboard_get

   recursive function open_in_shell(ctx, url) result(opened) bind(C)
   !< `open_in_shell`, Dear ImGui's link opener in every mode: the link kept for test_opened_url; then a window opens
   !< it with its back end's opener (`SDL_OpenURL`), except under a capture; a remote page opens it in the browser;
   !< headless opens nothing.
   type(c_ptr), value              :: ctx    !< ImGuiContext (not used).
   type(c_ptr), value              :: url    !< The link, NUL-terminated (NULL: empty).
   logical(c_bool)                 :: opened !< Handled.
   character(kind=c_char), pointer :: c(:)   !< Its bytes.
   integer                         :: n, k   !< Its length, byte.

   n = 0
   if (c_associated(url)) then
      call c_f_pointer(url, c, [huge(0)])
      do while (c(n + 1) /= c_null_char)
         n = n + 1
      enddo
   endif
   if (allocated(opened_url)) deallocate(opened_url)
   allocate(character(len=n) :: opened_url)
   do k = 1, n
      opened_url(k:k) = c(k)
   enddo
   opened = .true._c_bool
   select case (hub_mode())
   case (HUB_MODE_REMOTE)
      call rem_open_url(opened_url)
   case (HUB_MODE_WINDOW)
      if (.not. capture_on()) opened = win_open_url(ctx, url)
   endselect
   endfunction open_in_shell

   recursive subroutine sampler_from_texture(list, cmd) bind(C)
   !< `sampler_from_texture`: a sampler callback, nothing done (the CPU renderer follows it from the draw lists).
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_from_texture

   recursive subroutine sampler_reset(list, cmd) bind(C)
   !< `sampler_reset`: as `sampler_from_texture`.
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_reset

   recursive subroutine sampler_linear(list, cmd) bind(C)
   !< `sampler_linear`: as `sampler_from_texture`.
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_linear

   recursive subroutine sampler_nearest(list, cmd) bind(C)
   !< `sampler_nearest`: as `sampler_from_texture`.
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_nearest
endmodule figure_hub_loop
