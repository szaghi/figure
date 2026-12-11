!< figure_hub_loop, the frame loop on the Fortran path: init, begin, end, shutdown in headless mode; its state and input.
module figure_hub_loop
!< figure_hub_loop, the frame loop on the Fortran path: init, begin, end, shutdown in headless mode; its state and input.
!<
!< szaghi/figure#15 G3, H4 (S3). The seam of the hub's frame loop: the same names on both paths. Here the headless
!< loop is Fortran: native/figure_native.cpp's `fig_init_headless` (and `fig_init`'s FIGURE_CAPTURE_HEADLESS redirect),
!< `fig_begin_frame`, `fig_end_frame` and `fig_shutdown` in headless mode, in the C++'s order, step by step, with their
!< statuses and messages. While it runs (`hub_loop_active`) every entry answers from the Fortran state; otherwise each
!< calls the hub's C entry, so that a caller rerouted here behaves as before while the C++ loop runs (window and remote
!< modes, H5 and H6; and every init until the lead's switch). Its parts:
!<
!< - the lifecycle (`loop_frame_options`, `loop_init`, `loop_init_headless`, `loop_init_remote`, `loop_begin_frame`,
!<   `loop_end_frame`, `loop_shutdown`), calling the Fortran path's modules directly where the C++ calls them through
!<   hooks: the scope record (`sc_frame_begin`, `sc_frame_end`, `sc_reset`), the application layer (`hook_frame_begin`,
!<   `hook_draw`, `hook_shutdown`), the file browser (`browser_draw`, `browser_reset`), the style engine
!<   (`initial_hook`, `system_hook`), the font registry (`font_context`, `font_fallbacks`, `font_clear`), the processes
!<   (`processes_shutdown`), the CPU renderer (`renderer_cpu_picture`); and the hub's lists of the parts linked where
!<   referenced (`fig_hub_on_frame_end`, `fig_hub_on_shutdown`: Markdown's shutdown), the test's frame hook
!<   (`fig_call_frame_hook`) and render threads (`fig_render_threads_value`), ImPlot's and ImPlot3D's contexts where
!<   the plot side is linked (`fig_implot_contexts`), temporary C entries;
!< - the small state (`loop_set_lazy`, `loop_set_confirm_quit`, `loop_quit_requested`, `loop_quit`, `loop_set_title`,
!<   `loop_title`, `loop_input_quit`, `loop_request_frames`, `loop_app_wake`, `loop_content_scale`), most of it
!<   figure_hub_state's;
!< - the pictures (`loop_save_image`, `loop_image_result`, `loop_test_capture`; `cpu_pictures`: the CPU renderer draws
!<   the frame once for the capture's file, save_image's PNG and test_capture's), the textures (figure_hub_textures'
!<   `loop_texture_*`, `loop_cpu_texture`), the drops and the synthetic input (figure_hub_input), the capture
!<   (figure_hub_capture), the last link opened (`loop_opened_url`).
!<
!< Dear ImGui's context is reached through implementation A's figure_core_loop. While the Fortran loop runs, the hub's
!< entries still reached through A's seam read its state from a mirror (`fig_loop_mirror`: the mode, a frame open, the
!< capture), and the hub's frames and textures are forwarded here (`fig_set_loop_hooks`). FIGURE's title bar and the
!< notifications are figure_hub_frame's, owned by this loop from its init (`frame_init`) to its shutdown (`frame_reset`)
!< and drawn where the hub draws its own: the bar opened right after `NewFrame` and closed after the scope record's end,
!< the notifications after the application layer's message boxes. Main thread only, but the
!< entries the C++ allows from any thread (`loop_set_lazy`, `loop_set_confirm_quit`, `loop_quit_requested`, `loop_quit`,
!< `loop_request_frames`, `loop_app_wake`, `loop_content_scale`); every procedure is `recursive`.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funloc, c_int, &
                                        c_funptr, c_long_long, c_loc, c_null_char, c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK, fig_begin_frame, fig_dropped,    &
                            fig_dropped_path, fig_end_frame, fig_frame_options, fig_image_result, fig_init,             &
                            fig_init_remote, fig_input_drop, fig_input_key, fig_input_mouse_button,                     &
                            fig_input_mouse_pos, fig_input_next_frame, fig_input_quit, fig_input_text, fig_input_wheel, &
                            fig_item_click, fig_item_type, fig_menu_click, fig_opened_url, fig_save_image,              &
                            fig_set_lazy, fig_set_title, fig_shutdown, fig_test_capture, fig_test_run, fig_title
use figure_app_layer, only : hook_draw, hook_frame_begin, hook_shutdown
use figure_core_loop, only : core_context_create, core_context_destroy, core_end_frame, core_font_size_base,  &
                             core_io_backend_headless, core_io_config_defaults, core_io_delta_time,              &
                             core_io_display_size, core_io_view, core_items_frame_begin, core_items_reset,        &
                             core_apply_layout, core_new_frame, core_platform_headless, core_render,              &
                             core_textures_ack_headless
use figure_font_registry, only : font_clear, font_context, font_fallbacks
use figure_hub_capture, only : capture_count_reached, capture_due, capture_frame_drawn, capture_frame_input, &
                               capture_getenv, capture_on, capture_reset, capture_setup, capture_stderr, capture_write
use figure_hub_frame, only : frame_bar_close, frame_bar_open, frame_init, frame_notes_draw, frame_reset
use figure_hub_input, only : in_apply, in_drop, in_dropped, in_dropped_path, in_item_click, in_item_type, in_key,    &
                             in_menu_click, in_mouse_button, in_mouse_pos, in_next_frame, in_reset, in_take_drops,   &
                             in_test_run, in_text, in_wheel
use figure_hub_leaves, only : hub_error_get, hub_time
use figure_hub_state, only : HUB_MODE_HEADLESS, HUB_MODE_NONE, hub_app_wake, hub_capture_on, hub_content_scale,       &
                             hub_frame_without_event, hub_frames_at_least, hub_in_frame, hub_loop_active, hub_loop_start, &
                             hub_loop_stop, hub_mode, hub_quit, hub_quit_click, hub_quit_now_take, hub_quit_requested,   &
                             hub_request_frames, hub_set_capture_on, hub_set_confirm_quit, hub_set_in_frame,             &
                             hub_style_get, hub_system_theme_take, hub_wake_reset
use figure_hub_textures, only : hook_texture_create, hook_texture_destroy, hook_texture_update, loop_cpu_texture, &
                                loop_texture_create, loop_texture_destroy, loop_texture_update, textures_reset
use figure_hub_types, only : ROLE_COUNT, theme_color
use figure_image_files, only : img_write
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
public :: loop_save_image, loop_image_result, loop_test_capture
public :: loop_texture_create, loop_texture_update, loop_texture_destroy, loop_cpu_texture
public :: loop_dropped, loop_dropped_path
public :: loop_input_next_frame, loop_input_mouse_pos, loop_input_mouse_button, loop_input_wheel, loop_input_key
public :: loop_input_text, loop_input_drop, loop_item_click, loop_item_type, loop_menu_click, loop_test_run
public :: loop_opened_url

integer(c_int), parameter :: MAX_WAIT_FRESH = 500_c_int !< `st.max_wait_ms`'s initial value [ms].

type, bind(C) :: atomic_int
   !< SDL_AtomicInt: read and written only through SDL's atomic functions.
   integer(c_int) :: value = 0_c_int !< The value.
endtype atomic_int

interface
   ! ---- native/figure_native.cpp: H4's temporary entries ----------------------------------------------------------
   subroutine fig_loop_mirror(m, in_frame, capture_on) bind(C, name='fig_loop_mirror')
   !< The hub's view of the Fortran loop's state: the mode, a frame open, the capture; mode 0 forgets the session.
   import :: c_int
   implicit none
   integer(c_int), value :: m          !< 0 none, 1 window, 2 headless, 3 remote.
   integer(c_int), value :: in_frame   !< 1: a frame is open.
   integer(c_int), value :: capture_on !< 1: a capture runs.
   endsubroutine fig_loop_mirror

   subroutine fig_set_loop_hooks(frames, texture_create, texture_update, texture_destroy) &
              bind(C, name='fig_set_loop_hooks')
   !< The hub's frames and textures forwarded to the Fortran loop (NULLs: the hub's own).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: frames, texture_create, texture_update, texture_destroy !< Hooks.
   endsubroutine fig_set_loop_hooks

   subroutine fig_hub_on_frame_end() bind(C, name='fig_hub_on_frame_end')
   !< The hub's list run at each frame's end (`figure_on_frame_end`).
   endsubroutine fig_hub_on_frame_end

   subroutine fig_hub_on_shutdown() bind(C, name='fig_hub_on_shutdown')
   !< The hub's list run at shutdown (`figure_on_shutdown`: Markdown's context, fonts and images).
   endsubroutine fig_hub_on_shutdown

   subroutine fig_call_frame_hook(width, height, clear) bind(C, name='fig_call_frame_hook')
   !< The procedure a test registered with `fig_set_frame_hook`, called (nothing when none is).
   import :: c_float, c_int
   implicit none
   integer(c_int), value      :: width    !< The picture's width [pixels].
   integer(c_int), value      :: height   !< Its height [pixels].
   real(c_float),  intent(in) :: clear(3) !< The clear colour.
   endsubroutine fig_call_frame_hook

   subroutine fig_implot_contexts(create) bind(C, name='fig_implot_contexts')
   !< ImPlot's and ImPlot3D's contexts made (1) or destroyed (0), where the plot side is linked (else nothing).
   import :: c_int
   implicit none
   integer(c_int), value :: create !< 1 make, 0 destroy.
   endsubroutine fig_implot_contexts

   function fig_render_threads_value() result(threads) bind(C, name='fig_render_threads_value')
   !< The render threads a test set (`fig_render_threads`; 0 the default).
   import :: c_int
   implicit none
   integer(c_int) :: threads !< Threads.
   endfunction fig_render_threads_value

   ! ---- C, SDL -----------------------------------------------------------------------------------------------------------
   function c_remove(path) result(r) bind(C, name='remove')
   !< C's remove.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File, NUL-terminated.
   integer(c_int)                     :: r       !< 0 removed.
   endfunction c_remove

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
! The last link opened (`opened_url`) and the headless clipboard (`headless_clipboard`, NUL-terminated)
character(len=:), allocatable,              save :: opened_url
character(kind=c_char), allocatable, target, save :: clipboard(:)
! The pictures: save_image's request (`img`), test_capture's file, the CPU picture's bytes (kept between frames)
character(len=:), allocatable,              save :: img_path
character(len=:), allocatable,              save :: img_error
real(c_float),                              save :: img_x0 = 0.0_c_float, img_y0 = 0.0_c_float
real(c_float),                              save :: img_x1 = 0.0_c_float, img_y1 = 0.0_c_float
integer(c_int),                             save :: img_state = 0_c_int !< 0 none, 1 pending, 2 written, 3 failed.
character(len=:), allocatable,              save :: test_capture_path
integer(int8), allocatable, target,         save :: rgb(:)

contains
   ! ---- the lifecycle ----------------------------------------------------------------------------------------------
   recursive function loop_frame_options(decorations, buttons) result(status)
   !< `fig_frame_options`: the frame options of the next init (before it): decorations 0 native, 1 figure; buttons 0
   !< the platform's side, 1 right, 2 left. Given to the hub too, whose init may be the next.
   integer(c_int), intent(in) :: decorations !< Decorations.
   integer(c_int), intent(in) :: buttons     !< Buttons.
   integer(c_int)             :: status      !< Status.

   status = fig_frame_options(decorations, buttons)
   if (status /= FIG_OK) return
   if (hub_mode() /= HUB_MODE_NONE) return ! the init that follows fails: "figure is already initialized"
   opt_decorations = decorations
   opt_buttons = buttons
   endfunction loop_frame_options

   recursive function loop_init(title_text, width, height, vsync) result(status)
   !< `fig_init`: a window; with FIGURE_CAPTURE and FIGURE_CAPTURE_HEADLESS set (and not "0"), the same program
   !< headless at the window's size, drawn by the CPU renderer, here; otherwise the hub's window (H5).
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
   status = fig_init(title_text, len(title_text, c_int), width, height, vsync)
   if (status == FIG_OK) call options_consumed() ! the hub's init took them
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
   ! create_contexts
   call core_context_create()
   call fig_implot_contexts(1_c_int) ! ImPlot's and ImPlot3D's, where the plot side is linked
   call core_io_config_defaults()
   call font_context() ! the bundled font at 15 logical pixels
   call core_font_size_base(15.0_c_float)
   call core_items_reset() ! no item recorded yet; recording as test_record_items last asked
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
   call fig_loop_mirror(2_c_int, 0_c_int, merge(1_c_int, 0_c_int, capture_on()))
   call fig_set_loop_hooks(c_funloc(frames_hook), c_funloc(hook_texture_create), c_funloc(hook_texture_update), &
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

   recursive function loop_init_remote(width, height, host, port, bound_port) result(status)
   !< `fig_init_remote`: the hub's remote mode (H6).
   integer(c_int),   intent(in)  :: width      !< Width [pixels].
   integer(c_int),   intent(in)  :: height     !< Height [pixels].
   character(len=*), intent(in)  :: host       !< Address to listen on ('': 127.0.0.1).
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one).
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   integer(c_int)                :: status     !< Status.

   status = fig_init_remote(width, height, host, len(host, c_int), port, bound_port)
   if (status == FIG_OK) call options_consumed() ! the hub's init took them (a page has no window frame)
   endfunction loop_init_remote

   recursive function loop_begin_frame(running) result(status)
   !< `fig_begin_frame`: a frame begins (headless: it never waits); `running` 0 when the loop ends (quit, the frames a
   !< capture asked written).
   integer(c_int), intent(out) :: running !< 1: the loop goes on.
   integer(c_int)              :: status  !< Status.

   if (.not. hub_loop_active()) then
      status = fig_begin_frame(running)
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
   if (capture_count_reached()) then ! capture: enough frames written
      running = 0_c_int
      return
   endif
   call hub_wake_reset() ! headless mode never waits: a wake-up has nothing to end
   call core_io_delta_time(1.0_c_float / 60.0_c_float)
   if (capture_on()) call capture_frame_input()
   call hub_frame_without_event() ! the frames asked for (test_run waits for none), counted down as in window mode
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
   !< `fig_end_frame`: the frame ends, is rendered and its pictures written (headless: by the CPU renderer).
   integer(c_int) :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_end_frame()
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
   call fig_hub_on_frame_end() ! the parts linked where referenced
   call core_render()
   call core_textures_ack_headless() ! before any picture: the atlas' pages answered
   call cpu_pictures()
   status = FIG_OK
   endfunction loop_end_frame

   recursive subroutine loop_shutdown()
   !< `fig_shutdown`: the session ends (safe in any state): the application layer's preferences saved, the parts
   !< linked where referenced told, the captured children ended, a frame left open closed, the contexts destroyed, then
   !< every state forgotten.
   integer(c_int), parameter :: NO = 0_c_int !< The C false.

   if (.not. hub_loop_active()) then
      call fig_shutdown()
      return
   endif
   call hook_shutdown() ! the preferences saved while the contexts exist, then forgotten
   call fig_hub_on_shutdown() ! the parts linked where referenced: Markdown's context, fonts and images
   call processes_shutdown() ! the captured children end with the program
   if (hub_in_frame()) then
      call sc_frame_end() ! what the program left open, closed
      call core_end_frame()
      call set_in_frame(.false.)
   endif
   ! destroy_contexts
   call font_clear() ! the registry's fonts are the atlas'
   call fig_implot_contexts(NO) ! ImPlot's and ImPlot3D's, where the plot side is linked
   call core_context_destroy()
   call core_items_reset()
   call in_reset()
   ! the state forgotten (st, cap, img, test_capture_path, render_threads)
   call fig_set_loop_hooks(c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr)
   call hub_loop_stop()
   call capture_reset()
   call textures_reset()
   img_state = NO
   img_path = ''
   img_error = ''
   test_capture_path = ''
   title = ''
   call set_atomic(lazy, 1_c_int)
   call set_atomic(max_wait_ms, MAX_WAIT_FRESH)
   call fig_loop_mirror(NO, NO, NO)
   call sc_reset()
   call frame_reset() ! the bar's state and the notifications forgotten (its texture went with the others)
   call browser_reset(NO, NO)
   endsubroutine loop_shutdown

   ! ---- the small state ------------------------------------------------------------------------------------------------
   recursive subroutine loop_set_lazy(enabled, max_wait)
   !< `fig_set_lazy`: lazy redraw, and the longest wait [s] (a headless loop never waits).
   logical,        intent(in) :: enabled  !< Lazy.
   real(c_double), intent(in) :: max_wait !< Longest wait [s].

   if (.not. hub_loop_active()) then
      call fig_set_lazy(merge(1_c_int, 0_c_int, enabled), max_wait)
      return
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
      status = fig_set_title(text, len(text, c_int))
      return
   endif
   title = text
   status = FIG_OK
   endfunction loop_set_title

   recursive subroutine loop_title(text)
   !< `fig_title`: the window's title ('' before init). A subroutine: gfortran keeps the length of a deferred-length
   !< function result in static storage.
   character(len=:), allocatable, intent(out) :: text    !< Title.
   character(kind=c_char)                     :: none(1) !< No buffer (the length only).
   integer(c_int)                             :: n       !< Its length.

   if (.not. hub_loop_active()) then
      n = fig_title(none, 0_c_int)
      allocate(character(len=n) :: text)
      if (n > 0_c_int) n = fig_title(text, n)
      return
   endif
   text = ''
   if (allocated(title)) text = title
   endsubroutine loop_title

   recursive function loop_input_quit() result(status)
   !< `fig_input_quit`: a quit request as the window's close button makes it (tests).
   integer(c_int) :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_input_quit()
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

   ! ---- the pictures ---------------------------------------------------------------------------------------------------
   recursive function loop_save_image(path, x0, y0, x1, y1) result(status)
   !< `fig_save_image`: a rectangle of the frame [pixels] as a PNG, written when this frame is rendered.
   character(len=*), intent(in) :: path   !< File.
   real(c_double),   intent(in) :: x0, y0 !< Top left.
   real(c_double),   intent(in) :: x1, y1 !< Bottom right.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_save_image(path, len(path, c_int), x0, y0, x1, y1)
      return
   endif
   if (len(path) <= 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'save_image: no file name')
      return
   endif
   if (.not. (x1 > x0) .or. .not. (y1 > y0)) then
      status = os_fail(FIG_ERR_ARGUMENT, 'save_image: an empty rectangle')
      return
   endif
   img_path = path
   img_error = ''
   img_x0 = real(x0, c_float)
   img_y0 = real(y0, c_float)
   img_x1 = real(x1, c_float)
   img_y1 = real(y1, c_float)
   img_state = 1_c_int
   call hub_frames_at_least(2_c_int) ! the frame that renders it, even in lazy mode
   status = FIG_OK
   endfunction loop_save_image

   recursive function loop_image_result(buf, state, path_len) result(status)
   !< `fig_image_result`: save_image's outcome, once: state 2 written, 3 failed (its message), 0 none yet; the path
   !< into `buf` (what fits), its length.
   character(len=*), intent(inout) :: buf      !< Path.
   integer(c_int),   intent(out)   :: state    !< 0, 2, 3.
   integer(c_int),   intent(out)   :: path_len !< The path's length.
   integer(c_int)                  :: status   !< Status.
   integer(c_int)                  :: s        !< The state reported.
   integer                         :: n        !< Copied.
   character(len=:), allocatable   :: err      !< Its message.

   if (.not. hub_loop_active()) then
      status = fig_image_result(buf, len(buf, c_int), state, path_len)
      return
   endif
   state = 0_c_int
   path_len = 0_c_int
   status = FIG_OK
   if (img_state < 2_c_int) return ! none, or not rendered yet
   state = img_state
   path_len = int(len(img_path), c_int)
   n = min(len(img_path), len(buf))
   if (n > 0) buf(1:n) = img_path(1:n)
   s = img_state
   err = img_error
   img_state = 0_c_int
   img_path = ''
   img_error = ''
   if (s == 3_c_int) status = os_fail(FIG_ERR_FAILED, err)
   endfunction loop_image_result

   recursive function loop_test_capture(path) result(status)
   !< `fig_test_capture`: the whole frame as a PNG, written when this frame is rendered (a file of an earlier run
   !< removed at once).
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.
   integer(c_int)               :: r      !< remove's.

   if (.not. hub_loop_active()) then
      status = fig_test_capture(path, len(path, c_int))
      return
   endif
   if (.not. hub_in_frame()) then
      status = os_fail(FIG_ERR_STATE, 'test_capture: no frame open (call it between next_frame calls)')
      return
   endif
   if (len(path) <= 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'test_capture: no file name')
      return
   endif
   test_capture_path = path
   r = c_remove(path//c_null_char) ! a picture of an earlier run is never compared for this one
   call hub_frames_at_least(2_c_int)
   status = FIG_OK
   endfunction loop_test_capture

   ! ---- drops, the synthetic input, the link opened -------------------------------------------------------------------
   recursive function loop_dropped(count, x, y) result(status)
   !< `fig_dropped`: the paths dropped for this frame, and where.
   integer(c_int), intent(out) :: count  !< Paths.
   real(c_float),  intent(out) :: x      !< Abscissa [pixels].
   real(c_float),  intent(out) :: y      !< Ordinate [pixels].
   integer(c_int)              :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_dropped(count, x, y)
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
      length = fig_dropped_path(index, buf, len(buf, c_int))
      return
   endif
   length = in_dropped_path(index, buf)
   endfunction loop_dropped_path

   recursive function loop_input_next_frame() result(status)
   !< `fig_input_next_frame`: a frame boundary in the test's queue.
   integer(c_int) :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_input_next_frame()
      return
   endif
   status = in_next_frame()
   endfunction loop_input_next_frame

   recursive function loop_input_mouse_pos(x, y) result(status)
   !< `fig_input_mouse_pos`: the pointer at (x, y) [pixels].
   real(c_float), intent(in) :: x, y   !< Position.
   integer(c_int)            :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_input_mouse_pos(x, y)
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
      status = fig_input_mouse_button(button, down)
      return
   endif
   status = in_mouse_button(button, down)
   endfunction loop_input_mouse_button

   recursive function loop_input_wheel(dx, dy) result(status)
   !< `fig_input_wheel`: the wheel turned.
   real(c_float), intent(in) :: dx, dy !< Horizontal, vertical.
   integer(c_int)            :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_input_wheel(dx, dy)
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
      status = fig_input_key(name, len(name, c_int), down)
      return
   endif
   status = in_key(name, down)
   endfunction loop_input_key

   recursive function loop_input_text(text) result(status)
   !< `fig_input_text`: characters typed.
   character(len=*), intent(in) :: text   !< Text (UTF-8).
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_input_text(text, len(text, c_int))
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
      status = fig_input_drop(path, len(path, c_int), x, y)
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
      status = fig_item_click(path, len(path, c_int), button)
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
      status = fig_item_type(path, len(path, c_int), text, len(text, c_int))
      return
   endif
   status = in_item_type(path, text)
   endfunction loop_item_type

   recursive function loop_menu_click(path) result(status)
   !< `fig_menu_click`: a menu path clicked, level by level.
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int)               :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_menu_click(path, len(path, c_int))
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
      status = fig_test_run(max_frames, more)
      return
   endif
   status = in_test_run(max_frames, more)
   endfunction loop_test_run

   recursive function loop_opened_url(buf) result(length)
   !< `fig_opened_url`: the last link opened (ig_text_link_url's click) into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_long_long)            :: length !< Its length [bytes].
   integer                         :: n      !< Copied.

   if (.not. hub_loop_active()) then
      length = fig_opened_url(buf, len(buf, c_long_long))
      return
   endif
   length = 0_c_long_long
   if (.not. allocated(opened_url)) return
   length = len(opened_url, c_long_long)
   n = min(len(opened_url), len(buf))
   if (n > 0) buf(1:n) = opened_url(1:n)
   endfunction loop_opened_url

   ! ---- private ----------------------------------------------------------------------------------------------------
   recursive subroutine set_in_frame(yes)
   !< `st.in_frame`, and the hub's mirror of it.
   logical, intent(in) :: yes !< A frame is open.

   call hub_set_in_frame(yes)
   call fig_loop_mirror(2_c_int, merge(1_c_int, 0_c_int, yes), merge(1_c_int, 0_c_int, capture_on()))
   endsubroutine set_in_frame

   recursive subroutine cpu_pictures()
   !< `cpu_pictures`: after Render and the textures' answers, the test's frame hook called; the capture's frame and the
   !< pictures asked for rendered by the CPU renderer once for all of them; the capture's frame counted.
   real(c_float)     :: dw, dh, sx, sy             !< Display, frame buffer scale.
   integer(c_int)    :: w, h                       !< The picture [pixels].
   real(c_float)     :: clear(3)                   !< The clear colour.
   type(theme_color) :: roles(0:ROLE_COUNT - 1)    !< The roles (not used).
   logical           :: has_roles                  !< Not used.
   real(c_float)     :: title_bar                  !< Not used.
   logical           :: due                        !< The capture writes this frame.
   integer(int64)    :: n                          !< Bytes.

   call core_io_view(dw, dh, sx, sy)
   w = int(dw * sx, c_int)
   h = int(dh * sy, c_int)
   call hub_style_get(clear, roles, has_roles, title_bar)
   call fig_call_frame_hook(w, h, clear)
   due = capture_due()
   if (due .or. img_state == 1_c_int .or. pending_test_capture()) then
      n = 3_int64 * int(max(w, 0_c_int), int64) * int(max(h, 0_c_int), int64)
      if (.not. allocated(rgb)) allocate(rgb(max(n, 1_int64)))
      if (size(rgb, kind=int64) < n) then
         deallocate(rgb)
         allocate(rgb(n))
      endif
      if (n > 0_int64) then
         rgb(1:n) = 0_int8
         call renderer_cpu_picture(int(w, int32), int(h, int32), clear, rgb(1:n), int(fig_render_threads_value(), int32))
      endif
      if (due) then
         call capture_write(rgb, w, h)
         if (.not. capture_on()) then ! the file could not be written: the capture ends
            call hub_set_capture_on(.false.)
            call fig_loop_mirror(2_c_int, merge(1_c_int, 0_c_int, hub_in_frame()), 0_c_int)
         endif
      endif
      call pictures_write(sx, sy, w, h, n)
   endif
   call capture_frame_drawn()
   endsubroutine cpu_pictures

   recursive subroutine pictures_write(sx, sy, fw, fh, n)
   !< `pictures_write`: the pictures asked for in this frame (save_image, test_capture), from the CPU picture.
   real(c_float),  intent(in)    :: sx, sy !< Frame buffer pixels per pixel.
   integer(c_int), intent(in)    :: fw, fh !< The picture [pixels].
   integer(int64), intent(in)    :: n      !< Its bytes.
   character(len=:), allocatable :: p      !< test_capture's file.
   character(len=:), allocatable :: msg    !< A failure.
   type(c_ptr)                   :: px     !< The picture's first byte.

   px = c_null_ptr
   if (n > 0_int64) px = c_loc(rgb(1))
   if (img_state == 1_c_int) call image_write(sx, sy, fw, fh)
   if (pending_test_capture()) then
      p = test_capture_path
      test_capture_path = ''
      if (img_write(p, px, 3_c_int, fw, fh, 0_c_int) /= FIG_OK) then
         call hub_error_get(msg)
         call capture_stderr('figure test_capture: '//msg//achar(10))
      endif
   endif
   endsubroutine pictures_write

   recursive subroutine image_write(sx, sy, fw, fh)
   !< `image_write`: save_image's rectangle of the picture written as a PNG.
   real(c_float),  intent(in)         :: sx, sy !< Frame buffer pixels per pixel.
   integer(c_int), intent(in)         :: fw, fh !< The picture [pixels].
   integer(c_int)                     :: x0, x1, y0, y1, w, h !< The rectangle [frame buffer pixels].
   integer(int8), allocatable, target :: part(:) !< Its pixels.
   integer(int64)                     :: row    !< Bytes a row.
   integer(int64)                     :: y      !< Row.
   integer(int64)                     :: src    !< Its first byte in the picture.
   character(len=:), allocatable      :: msg    !< A failure.

   x0 = max(0_c_int, int(img_x0 * sx, c_int))
   x1 = min(fw, int(img_x1 * sx + 0.5_c_float, c_int))
   y0 = max(0_c_int, int(img_y0 * sy, c_int))
   y1 = min(fh, int(img_y1 * sy + 0.5_c_float, c_int))
   w = x1 - x0
   h = y1 - y0
   if (w <= 0_c_int .or. h <= 0_c_int) then
      img_state = 3_c_int
      img_error = 'save_image: the rectangle is outside the window'
      return
   endif
   row = 3_int64 * int(w, int64)
   allocate(part(row * int(h, int64)))
   do y = 0_int64, int(h, int64) - 1_int64
      src = (int(y0, int64) + y) * int(fw, int64) * 3_int64 + 3_int64 * int(x0, int64)
      part(y * row + 1_int64:(y + 1_int64) * row) = rgb(src + 1_int64:src + row)
   enddo
   if (img_write(img_path, c_loc(part), 3_c_int, w, h, 0_c_int) == FIG_OK) then
      img_state = 2_c_int
   else
      img_state = 3_c_int
      call hub_error_get(msg)
      img_error = 'save_image: '//msg
   endif
   endsubroutine image_write

   recursive function pending_test_capture() result(yes)
   !< test_capture asked for a picture of this frame.
   logical :: yes !< Asked.

   yes = .false.
   if (allocated(test_capture_path)) yes = len(test_capture_path) > 0
   endfunction pending_test_capture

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
   !< The hub's `fig_frame_options`.
   integer(c_int), intent(in) :: d, b   !< Decorations, buttons.
   integer(c_int)             :: status !< Status.

   status = fig_frame_options(d, b)
   endfunction frame_options_c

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
   !< `open_in_shell` in headless mode: the link kept for test_opened_url, nothing opened.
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
