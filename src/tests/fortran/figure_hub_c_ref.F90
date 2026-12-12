!< figure_hub_c_ref, the hub's C entries only the side-by-side tests still call on the Fortran path.
module figure_hub_c_ref
!< figure_hub_c_ref, the hub's C entries only the side-by-side tests still call on the Fortran path.
!<
!< szaghi/figure#15 G3 (H5/H6's S3): on the Fortran path every mode runs the Fortran frame loop (figure_hub_loop), so
!< native/figure_native.cpp's inits, its text buffers and the registrations that gave its loop the path's renderers and
!< style engine are reached by no program of the path; the side-by-side tests whose oracle is the C++ loop
!< (figure_hub_loop_ref, figure_test_*_paths) declare them here. The current path declares the ones it calls in its own
!< modules (src/paths/imgui/hub/figure_hub_loop.F90, figure_hub_text.F90).
use, intrinsic :: iso_c_binding, only : c_char, c_float, c_funptr, c_int, c_long_long

implicit none
private
public :: fig_init, fig_init_headless, fig_init_remote
public :: fig_text_set, fig_text_get, fig_text_length, fig_text_release
public :: fig_set_cpu_renderer, fig_set_gl_renderer
public :: fig_set_style_hooks, fig_style_state, fig_style_system_dark

interface
   ! ---- the hub's inits --------------------------------------------------------------------------------------------
   function fig_init(title, title_len, width, height, vsync) result(status) bind(C, name='fig_init')
   !< Open the window and create the ImGui/ImPlot contexts.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: title(*)  !< Window title (UTF-8, not NUL-terminated).
   integer(c_int), value              :: title_len !< Title length [bytes].
   integer(c_int), value              :: width     !< Window width [logical pixels].
   integer(c_int), value              :: height    !< Window height [logical pixels].
   integer(c_int), value              :: vsync     !< 1: synchronize swaps with the display.
   integer(c_int)                     :: status    !< Status: FIG_OK or FIG_ERR_*.
   endfunction fig_init

   function fig_init_headless(width, height) result(status) bind(C, name='fig_init_headless')
   !< Create the ImGui/ImPlot contexts without a window or GPU (tests).
   import :: c_int
   implicit none
   integer(c_int), value :: width  !< Virtual display width [pixels].
   integer(c_int), value :: height !< Virtual display height [pixels].
   integer(c_int)        :: status !< Status: FIG_OK or FIG_ERR_*.
   endfunction fig_init_headless

   function fig_init_remote(width, height, host, host_len, port, bound_port) result(status) &
      bind(C, name='fig_init_remote')
   !< Create the contexts and serve the UI to a web browser on http://host:port/ (no window, display or GPU).
   import :: c_char, c_int
   implicit none
   integer(c_int), value              :: width      !< Initial display width [pixels], until the browser's.
   integer(c_int), value              :: height     !< Initial display height [pixels].
   character(kind=c_char), intent(in) :: host(*)    !< Address to listen on (not NUL-terminated); empty: 127.0.0.1.
   integer(c_int), value              :: host_len   !< Host length [bytes].
   integer(c_int), value              :: port       !< Port; 0: any free port.
   integer(c_int), intent(out)        :: bound_port !< The port listened on.
   integer(c_int)                     :: status     !< Status: FIG_OK or FIG_ERR_*.
   endfunction fig_init_remote

   ! ---- the hub's text buffers (the current path's figure_hub_text) -----------------------------------------------
   function fig_text_set(id, text, length) result(status) bind(C, name='fig_text_set')
   !< Set the text of a text buffer, CRLF turned into LF; `id` 0 (or unknown): a new buffer, its handle returned.
   import :: c_char, c_int, c_long_long
   implicit none
   integer(c_int),         intent(inout) :: id      !< Handle (0: new).
   character(kind=c_char), intent(in)    :: text(*) !< Text (not NUL-terminated).
   integer(c_long_long),   value         :: length  !< Its length [bytes].
   integer(c_int)                        :: status  !< Status: FIG_OK or FIG_ERR_*.
   endfunction fig_text_set

   function fig_text_get(id, buf, cap) result(length) bind(C, name='fig_text_get')
   !< Copy at most `cap` bytes of a text buffer's text; its whole length (an unknown handle: 0).
   import :: c_char, c_int, c_long_long
   implicit none
   integer(c_int),         value       :: id     !< Handle.
   character(kind=c_char), intent(out) :: buf(*) !< Buffer.
   integer(c_long_long),   value       :: cap    !< Its size [bytes].
   integer(c_long_long)                :: length !< The text's length [bytes].
   endfunction fig_text_get

   function fig_text_length(id) result(length) bind(C, name='fig_text_length')
   !< The length of a text buffer's text (an unknown handle: 0).
   import :: c_int, c_long_long
   implicit none
   integer(c_int), value :: id     !< Handle.
   integer(c_long_long)  :: length !< Length [bytes].
   endfunction fig_text_length

   subroutine fig_text_release(id) bind(C, name='fig_text_release')
   !< Forget a text buffer (an unknown handle: nothing).
   import :: c_int
   implicit none
   integer(c_int), value :: id !< Handle.
   endsubroutine fig_text_release

   ! ---- the C++ loop given the path's renderers and style engine (figure_hub_loop_ref's installs) ---------------
   function fig_set_cpu_renderer(render) result(status) bind(C, name='fig_set_cpu_renderer')
   !< The CPU renderer of the headless and remote modes' pictures (`c_null_funptr`: figure_swrast, the default), called
   !< after each frame's Render to fill an RGB picture with the frame (the Fortran path's renderer seam, #15 P9).
   import :: c_funptr, c_int
   implicit none
   type(c_funptr), value :: render !< `void (*)(int width, int height, const float *clear, unsigned char *rgb, int threads)`.
   integer(c_int)        :: status !< Status.
   endfunction fig_set_cpu_renderer

   function fig_set_gl_renderer(init, new_frame, render, shutdown) result(status) bind(C, name='fig_set_gl_renderer')
   !< The OpenGL 3 renderer of the next window (all `c_null_funptr`: Dear ImGui's backend, the default), called where
   !< the backend's Init, NewFrame, RenderDrawData and Shutdown are (the Fortran path's renderer seam, #15 P9).
   import :: c_funptr, c_int
   implicit none
   type(c_funptr), value :: init      !< `int (*)(const char *glsl, int glsl_len)`: 1 started, 0 not.
   type(c_funptr), value :: new_frame !< `void (*)(void)`.
   type(c_funptr), value :: render    !< `void (*)(void)`: the current draw data, into the bound framebuffer.
   type(c_funptr), value :: shutdown  !< `void (*)(void)`.
   integer(c_int)        :: status    !< Status: FIG_ERR_ARGUMENT unless all four or none.
   endfunction fig_set_gl_renderer

   subroutine fig_set_style_hooks(initial, system_changed) bind(C, name='fig_set_style_hooks')
   !< The hub's initial style and its handling of a system theme change taken from here (NULL: its own C++).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: initial        !< `void initial(void)`.
   type(c_funptr), value :: system_changed !< `int system_changed(void)`: 1 the style changed.
   endsubroutine fig_set_style_hooks

   function fig_style_state(set, clear, roles, has_roles, title_bar) result(status) bind(C, name='fig_style_state')
   !< The derived state the hub's loop reads: set 1 from these, 0 into these.
   import :: c_float, c_int
   implicit none
   integer(c_int), value         :: set       !< 1 set, 0 get.
   real(c_float),  intent(inout) :: clear(3)  !< The window's background.
   real(c_float),  intent(inout) :: roles(48) !< The roles' RGBA.
   integer(c_int), intent(inout) :: has_roles !< 1 the roles are a palette's.
   real(c_float),  intent(inout) :: title_bar !< FIGURE's title bar [logical pixels].
   integer(c_int)                :: status    !< FIG_OK.
   endfunction fig_style_state

   function fig_style_system_dark() result(dark) bind(C, name='fig_style_system_dark')
   !< The system's dark setting as the hub reads it (a test's, else SDL's in window mode; unknown: dark).
   import :: c_int
   implicit none
   integer(c_int) :: dark !< 1 dark.
   endfunction fig_style_system_dark
endinterface
endmodule figure_hub_c_ref
