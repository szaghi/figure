!< figure_core_refloop, the seam of the hub's C++ fallbacks: the C++ loop's entries while the Fortran loop does not run.
module figure_core_refloop
!< figure_core_refloop, the seam of the hub's C++ fallbacks: the C++ loop's entries while the Fortran loop does not run.
!<
!< szaghi/figure#15 G3 H9 (R3-6a, R3-6b, R3-8; R1 §3.4 option (a)). The Fortran path's hub (src/paths/fortran/hub and
!< the modules whose calls the C++ loop makes through hooks) answers from its own state while its loop runs. While it
!< does not (before init, after shutdown, and while a side-by-side test runs the C++ loop of native/figure_native.cpp),
!< implementation A answers with the C++ hub's entries, so that a module rerouted to Fortran behaves as it did under the
!< C++ loop; implementation B has no C++ hub and answers from the hub's Fortran state, as the C++ answers before its
!< init. This module is that choice, and the C++ calls behind it, out of the shared hub:
!<
!< - `REF_C_HUB`: the C++ hub answers the entries the Fortran loop does not (A: true; B: false, the hub's Fortran arms);
!< - the C++ hub's entries the hub calls in those arms (`ref_*`, the C entries `fig_*` of the same name and arguments):
!<   the frame loop's, its state's, the title bar's and the notifications', the textures';
!< - the Fortran loop's temporary entries, which tell the C++ hub what the Fortran loop does for implementation A's C++
!<   glue (`ref_loop_mirror`, `ref_set_loop_hooks`), run the C++ lists of the parts linked where referenced
!<   (`ref_on_frame_end`, `ref_on_shutdown`), the side-by-side tests' frame hook (`ref_call_frame_hook`), ImPlot's and
!<   ImPlot3D's contexts (`ref_implot_contexts`), and read the render threads a side-by-side test set
!<   (`ref_render_threads_value`);
!< - the registrations of the path's modules with the C++ loop (`ref_set_*_hooks`, `ref_scope_plot_hooks`,
!<   `ref_plot_style_hooks`), the C++ thread's last error taken over (`ref_last_error`), and the C++ plot style stores
!<   of the side-by-side tests (`ref_style_implot`, `ref_style_color`, `ref_style_var`);
!< - the Fortran Markdown renderer's fonts and their application (`ref_markdown_fonts`, `ref_markdown_generation`):
!<   native/figure_markdown.cpp's, which takes imgui_rich_md's own fonts when the C++ Markdown drew first (the
!<   side-by-side tests); B's hub makes them in the font registry (`font_markdown`, `hub_generation`).
!<
!< Implementation A (src/paths/core_a/, the -fortran modes): the C entries themselves, bound under these names (the
!< same calls as before the seam, to the bit). Implementation B (fortran/core/seam/, the -fortran-b modes, and the
!< Fortran path after the switch): the same names and arguments, inert: no C++ is linked through it.
use, intrinsic :: iso_c_binding, only : c_float, c_funptr, c_int, c_ptr
use figure_c_native, only : ref_frame_options => fig_frame_options, ref_begin_frame => fig_begin_frame, &
                            ref_end_frame => fig_end_frame, ref_shutdown => fig_shutdown, &
                            ref_set_lazy => fig_set_lazy, ref_set_title => fig_set_title, ref_title => fig_title, &
                            ref_input_quit => fig_input_quit, ref_set_remote_fps => fig_set_remote_fps, &
                            ref_set_remote_compress => fig_set_remote_compress, &
                            ref_set_remote_lossy => fig_set_remote_lossy, &
                            ref_set_remote_token => fig_set_remote_token, ref_remote_token => fig_remote_token, &
                            ref_save_image => fig_save_image, ref_image_result => fig_image_result, &
                            ref_test_capture => fig_test_capture, ref_dropped => fig_dropped, &
                            ref_dropped_path => fig_dropped_path, ref_input_next_frame => fig_input_next_frame, &
                            ref_input_mouse_pos => fig_input_mouse_pos, &
                            ref_input_mouse_button => fig_input_mouse_button, ref_input_wheel => fig_input_wheel, &
                            ref_input_key => fig_input_key, ref_input_text => fig_input_text, &
                            ref_input_drop => fig_input_drop, ref_item_click => fig_item_click, &
                            ref_item_type => fig_item_type, ref_menu_click => fig_menu_click, &
                            ref_test_run => fig_test_run, ref_opened_url => fig_opened_url, &
                            ref_render_threads => fig_render_threads, ref_content_scale => fig_content_scale, &
                            ref_request_frames => fig_request_frames, ref_app_wake => fig_app_wake, &
                            ref_set_confirm_quit => fig_set_confirm_quit, ref_quit => fig_quit, &
                            ref_quit_requested => fig_quit_requested, &
                            ref_input_system_theme => fig_input_system_theme, &
                            ref_set_icon_rgba => fig_set_icon_rgba, ref_set_icon_glyph => fig_set_icon_glyph, &
                            ref_frame_hit => fig_frame_hit, ref_frame_rect => fig_frame_rect, &
                            ref_frame_state => fig_frame_state, ref_notify => fig_notify, &
                            ref_notification_count => fig_notification_count, &
                            ref_notification_get => fig_notification_get, &
                            ref_notification_alpha => fig_notification_alpha, &
                            ref_notification_rect => fig_notification_rect, &
                            ref_texture_create => fig_texture_create, ref_texture_update => fig_texture_update, &
                            ref_texture_destroy => fig_texture_destroy, ref_cpu_texture => fig_cpu_texture, &
                            ref_last_error => fig_last_error, ref_scope_plot_hooks => fig_scope_plot_hooks, &
                            ref_style_color => fig_style_color, ref_style_var => fig_style_var

implicit none
private
public :: REF_C_HUB
public :: ref_frame_options, ref_begin_frame, ref_end_frame, ref_shutdown, ref_set_lazy, ref_set_title, ref_title, &
          ref_input_quit, ref_set_remote_fps, ref_set_remote_compress, ref_set_remote_lossy, ref_set_remote_token, &
          ref_remote_token, ref_save_image, ref_image_result, ref_test_capture, ref_dropped, ref_dropped_path, &
          ref_input_next_frame, ref_input_mouse_pos, ref_input_mouse_button, ref_input_wheel, ref_input_key, &
          ref_input_text, ref_input_drop, ref_item_click, ref_item_type, ref_menu_click, ref_test_run, &
          ref_opened_url, ref_render_threads, ref_mode, ref_window_handle, ref_capture_on, ref_content_scale, &
          ref_request_frames, ref_app_wake, ref_wake, ref_set_confirm_quit, ref_quit, ref_quit_requested, &
          ref_input_system_theme, ref_set_icon_rgba, ref_set_icon_glyph, ref_frame_hit, ref_frame_rect, &
          ref_frame_state, ref_notify, ref_notification_count, ref_notification_get, ref_notification_alpha, &
          ref_notification_rect, ref_texture_create, ref_texture_update, ref_texture_destroy, ref_cpu_texture, &
          ref_loop_mirror, ref_set_loop_hooks, ref_on_frame_end, ref_on_shutdown, ref_call_frame_hook, &
          ref_implot_contexts, ref_render_threads_value, ref_last_error, ref_set_hub_hooks, ref_set_theme_hooks, &
          ref_set_font_hooks, ref_set_app_hooks, ref_set_file_browser_hooks, ref_set_process_hooks, &
          ref_set_task_hooks, ref_set_scope_hooks, ref_scope_plot_hooks, ref_plot_style_hooks, ref_style_implot, &
          ref_style_color, ref_style_var, ref_markdown_fonts, ref_markdown_generation

logical, parameter :: REF_C_HUB = .true. !< The C++ hub answers while the Fortran loop does not run.

interface
   function ref_mode() result(m) bind(C, name='fig_mode')
   !< The mode: 0 none, 1 window, 2 headless, 3 remote.
   import :: c_int
   implicit none
   integer(c_int) :: m !< Mode.
   endfunction ref_mode

   function ref_window_handle() result(w) bind(C, name='fig_window_handle')
   !< The SDL window (window mode), or NULL.
   import :: c_ptr
   implicit none
   type(c_ptr) :: w !< SDL_Window*.
   endfunction ref_window_handle

   function ref_capture_on() result(on) bind(C, name='fig_capture_on')
   !< 1 while a capture (FIGURE_CAPTURE) runs.
   import :: c_int
   implicit none
   integer(c_int) :: on !< 1: on.
   endfunction ref_capture_on

   subroutine ref_wake() bind(C, name='fig_wake')
   !< Make a lazy frame loop draw the next frame at once; any thread.
   endsubroutine ref_wake

   subroutine ref_loop_mirror(m, in_frame, capture_on) bind(C, name='fig_loop_mirror')
   !< The hub's view of the Fortran loop's state: the mode, a frame open, the capture; mode 0 forgets the session.
   import :: c_int
   implicit none
   integer(c_int), value :: m          !< 0 none, 1 window, 2 headless, 3 remote.
   integer(c_int), value :: in_frame   !< 1: a frame is open.
   integer(c_int), value :: capture_on !< 1: a capture runs.
   endsubroutine ref_loop_mirror

   subroutine ref_set_loop_hooks(frames, texture_create, texture_update, texture_destroy) &
              bind(C, name='fig_set_loop_hooks')
   !< The hub's frames and textures forwarded to the Fortran loop (NULLs: the hub's own).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: frames, texture_create, texture_update, texture_destroy !< Hooks.
   endsubroutine ref_set_loop_hooks

   subroutine ref_on_frame_end() bind(C, name='fig_hub_on_frame_end')
   !< The hub's list run at each frame's end (`figure_on_frame_end`).
   endsubroutine ref_on_frame_end

   subroutine ref_on_shutdown() bind(C, name='fig_hub_on_shutdown')
   !< The hub's list run at shutdown (`figure_on_shutdown`: Markdown's context, fonts and images).
   endsubroutine ref_on_shutdown

   subroutine ref_call_frame_hook(width, height, clear) bind(C, name='fig_call_frame_hook')
   !< The procedure a test registered with `fig_set_frame_hook`, called (nothing when none is).
   import :: c_float, c_int
   implicit none
   integer(c_int), value      :: width    !< The picture's width [pixels].
   integer(c_int), value      :: height   !< Its height [pixels].
   real(c_float),  intent(in) :: clear(3) !< The clear colour.
   endsubroutine ref_call_frame_hook

   subroutine ref_implot_contexts(create) bind(C, name='fig_implot_contexts')
   !< ImPlot's and ImPlot3D's contexts made (1) or destroyed (0), where the plot side is linked (else nothing).
   import :: c_int
   implicit none
   integer(c_int), value :: create !< 1 make, 0 destroy.
   endsubroutine ref_implot_contexts

   function ref_render_threads_value() result(threads) bind(C, name='fig_render_threads_value')
   !< The render threads a test set (`fig_render_threads`; 0 the default).
   import :: c_int
   implicit none
   integer(c_int) :: threads !< Threads.
   endfunction ref_render_threads_value

   subroutine ref_set_hub_hooks(set_error, get_error, time, frame_hit, key_by_name) bind(C, name='fig_set_hub_hooks')
   !< The hub's leaves taken from the path (NULL: its own C++).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: set_error   !< `void set_error(const char *msg, int len)`.
   type(c_funptr), value :: get_error   !< `const char *get_error(int *len)`.
   type(c_funptr), value :: time        !< `double time(void)`.
   type(c_funptr), value :: frame_hit   !< `int frame_hit(const float *geom, float x, float y)`.
   type(c_funptr), value :: key_by_name !< `int key_by_name(const char *name, int len)`.
   endsubroutine ref_set_hub_hooks

   subroutine ref_set_theme_hooks(parse, contrast) bind(C, name='fig_set_theme_hooks')
   !< figure_theme's parse and check_contrast taken from here (NULL: its own C++).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: parse    !< `fig_theme_parse_fn`.
   type(c_funptr), value :: contrast !< `fig_theme_contrast_fn`.
   endsubroutine ref_set_theme_hooks

   subroutine ref_set_font_hooks(get, adopt, fallbacks, clear, style, add_fallback) bind(C, name='fig_set_font_hooks')
   !< The hub's font registry hooks (current-path-only C++, deleted by P27).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: get          !< A font by name.
   type(c_funptr), value :: adopt        !< Markdown's font adopted.
   type(c_funptr), value :: fallbacks    !< The fallbacks added inside the last frame, merged.
   type(c_funptr), value :: clear        !< The fonts forgotten.
   type(c_funptr), value :: style        !< `fig_style_font`.
   type(c_funptr), value :: add_fallback !< `fig_add_fallback_font`.
   endsubroutine ref_set_font_hooks

   subroutine ref_set_app_hooks(frame_begin, draw, layout_rebuild, style_parts, style_forget, shutdown) &
              bind(C, name='fig_set_app_hooks')
   !< The hub's calls of the layer redirected here (NULL: native/figure_app.cpp's own).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: frame_begin    !< `void frame_begin(void)`.
   type(c_funptr), value :: draw           !< `void draw(void)`.
   type(c_funptr), value :: layout_rebuild !< `int layout_rebuild(unsigned int)`.
   type(c_funptr), value :: style_parts    !< `void style_parts(6 x (const char*, int))`.
   type(c_funptr), value :: style_forget   !< `void style_forget(void)`.
   type(c_funptr), value :: shutdown       !< `void shutdown(void)`.
   endsubroutine ref_set_app_hooks

   subroutine ref_set_file_browser_hooks(draw, reset) bind(C, name='fig_set_file_browser_hooks')
   !< Native's frame loop: draw the Fortran path's browser too, and reset it at init and shutdown.
   import :: c_funptr
   implicit none
   type(c_funptr), value :: draw  !< void draw(void).
   type(c_funptr), value :: reset !< void reset(int init, int keep).
   endsubroutine ref_set_file_browser_hooks

   subroutine ref_set_process_hooks(busy, shutdown) bind(C, name='fig_set_process_hooks')
   !< Native's frame loop: ask this registry too.
   import :: c_funptr
   implicit none
   type(c_funptr), value :: busy     !< int busy(int output).
   type(c_funptr), value :: shutdown !< void shutdown(void).
   endsubroutine ref_set_process_hooks

   subroutine ref_set_task_hooks(busy, on_worker, refuse) bind(C, name='fig_set_task_hooks')
   !< Native's frame loop and drawing entry points: ask this registry too.
   import :: c_funptr
   implicit none
   type(c_funptr), value :: busy      !< int busy(void).
   type(c_funptr), value :: on_worker !< int on_worker(void).
   type(c_funptr), value :: refuse    !< int refuse(const char*, int).
   endsubroutine ref_set_task_hooks

   subroutine ref_set_scope_hooks(begin, end, reset) bind(C, name='fig_set_scope_hooks')
   !< The hub's frame begin, frame end and reset of the record redirected here (native/figure_scope.cpp; NULL: its own).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: begin !< `void begin(void)`.
   type(c_funptr), value :: end   !< `void end(void)`.
   type(c_funptr), value :: reset !< `void reset(void)`.
   endsubroutine ref_set_scope_hooks

   subroutine ref_plot_style_hooks(color, var, push, pop, theme, field, editor) bind(C, name='fig_plot_style_hooks')
   !< The plots' styles in Fortran (native/figure_native.h): the store the native layer's style functions read and
   !< every change reaches.
   import :: c_funptr
   implicit none
   type(c_funptr), value :: color  !< `int (*)(int lib, const char *name, int name_len, int mode, float *rgba)`.
   type(c_funptr), value :: var    !< `int (*)(int lib, const char *name, int name_len, int set, double *v, int *n)`.
   type(c_funptr), value :: push   !< `int (*)(int lib, int vars, const char *, int, const double *v, int n)`.
   type(c_funptr), value :: pop    !< `void (*)(int lib, int vars)`.
   type(c_funptr), value :: theme  !< `int (*)(int op, const char *name, int name_len, const double *v, int n)`.
   type(c_funptr), value :: field  !< `int (*)(int which, int colour, int index, char *, int cap, double *v, int *t)`.
   type(c_funptr), value :: editor !< `void (*)(void)`.
   endsubroutine ref_plot_style_hooks

   subroutine ref_style_implot(color, var, push, pop, theme, lines) bind(C, name='fig_style_implot')
   !< ImPlot's style store and line colormap setter where its side is linked (all NULL otherwise).
   import :: c_funptr
   implicit none
   type(c_funptr), intent(out) :: color !< Colour by name.
   type(c_funptr), intent(out) :: var   !< Variable by name.
   type(c_funptr), intent(out) :: push  !< Push.
   type(c_funptr), intent(out) :: pop   !< Pop.
   type(c_funptr), intent(out) :: theme !< A theme's step.
   type(c_funptr), intent(out) :: lines !< The lines' colormap.
   endsubroutine ref_style_implot

   function ref_markdown_fonts(f) result(status) bind(C, name='fig_markdown_fonts')
   !< The Markdown renderer's fonts (native/figure_markdown.cpp): regular, bold, italic, bold italic, code.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr), intent(out) :: f(5)   !< C `ImFont*`.
   integer(c_int)           :: status !< FIG_* status.
   endfunction ref_markdown_fonts

   function ref_markdown_generation() result(g) bind(C, name='fig_markdown_generation')
   !< The application the renderer's caches belong to.
   import :: c_int
   implicit none
   integer(c_int) :: g !< Generation.
   endfunction ref_markdown_generation
endinterface
endmodule figure_core_refloop
