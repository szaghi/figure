!< figure_renderer, the renderer seam: which renderers draw the app's frames (the Fortran path: FIGURE's own).
module figure_renderer
!< figure_renderer, the renderer seam: which renderers draw the app's frames (the Fortran path: FIGURE's own).
!<
!< szaghi/figure#15 P9, §2: one module name, two implementations, a build mode's `src` picking one (no run-time flag).
!< This one, `src/paths/fortran/render/`, is the Fortran path's: the renderers in Fortran, the CPU renderer
!< (figure_render_cpu), which draws every picture of the headless and remote modes (captures, `test_capture`,
!< `save_image`, the documentation's recordings) in place of figure_swrast.cpp, and the OpenGL 3 renderer
!< (figure_render_gl3), which draws a window's frames in place of Dear ImGui's OpenGL 3 backend. The frame is read from
!< Dear ImGui's draw data (figure_render_imgui) while the core is Dear ImGui's. The Fortran frame loop, which runs every
!< mode of the path, calls them directly: `renderer_cpu_picture` (headless and remote pictures), `renderer_gl_init`,
!< `renderer_gl_new_frame`, `renderer_gl_render` and `renderer_gl_shutdown` (a window's frames, H5), so that
!< `renderer_install` installs nothing, as the current path's (`src/paths/imgui/render/`). The same renderers as C
!< callbacks (`renderer_hooks`) are for the side-by-side tests whose oracle is the C++ loop: their reference
!< (figure_hub_loop_ref's `ref_renderer_install`) gives them to it.
use, intrinsic :: iso_c_binding, only : c_char, c_f_pointer, c_float, c_funloc, c_funptr, c_int, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32
use figure_cimgui, only : igGetDrawData
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_gl3, only : gl3_renderer
use figure_render_imgui, only : render_frame_from_imgui

implicit none
private
public :: renderer_install, renderer_hooks, renderer_cpu_picture
public :: renderer_gl_init, renderer_gl_new_frame, renderer_gl_render, renderer_gl_shutdown

type(cpu_renderer), save :: cpu    !< The CPU renderer.
type(gl3_renderer), save :: gl     !< The OpenGL 3 renderer.
type(render_frame), save :: frame  !< The frame they draw (its arrays kept from frame to frame).
integer(int8),      save :: none(0) !< The GL renderer's picture: the framebuffer, not an array.

contains
   subroutine renderer_install()
   !< Install the path's renderers in the native layer, before the app's contexts are made (nothing: the Fortran frame
   !< loop calls them).
   endsubroutine renderer_install

   subroutine renderer_hooks(cpu_picture, gl_init_fn, gl_new_frame_fn, gl_render_fn, gl_shutdown_fn)
   !< The renderers as the native layer's C++ loop calls them (`fig_set_cpu_renderer`, `fig_set_gl_renderer`), for the
   !< side-by-side tests whose oracle is that loop.
   type(c_funptr), intent(out) :: cpu_picture     !< `void (*)(int w, int h, const float *clear, unsigned char *rgb, int threads)`.
   type(c_funptr), intent(out) :: gl_init_fn      !< `int (*)(const char *glsl, int glsl_len)`: 1 started, 0 not.
   type(c_funptr), intent(out) :: gl_new_frame_fn !< `void (*)(void)`.
   type(c_funptr), intent(out) :: gl_render_fn    !< `void (*)(void)`: the current draw data, into the bound framebuffer.
   type(c_funptr), intent(out) :: gl_shutdown_fn  !< `void (*)(void)`.

   cpu_picture = c_funloc(cpu_frame)
   gl_init_fn = c_funloc(gl_init)
   gl_new_frame_fn = c_funloc(gl_new_frame)
   gl_render_fn = c_funloc(gl_render)
   gl_shutdown_fn = c_funloc(gl_shutdown)
   endsubroutine renderer_hooks

   subroutine cpu_frame(width, height, clear, rgb, threads) bind(C)
   !< The native layer's CPU picture of the frame just rendered (after `ImGui::Render`): drawn by the CPU renderer.
   integer(c_int), value      :: width    !< Picture's width [pixels].
   integer(c_int), value      :: height   !< Picture's height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.
   type(c_ptr),    value      :: rgb      !< Picture: 3 * width * height bytes, RGB, rows from the top.
   integer(c_int), value      :: threads  !< Threads (0: the renderer's default, `FIGURE_RENDER_THREADS`).
   integer(int8), pointer     :: pixels(:) !< The picture.

   if (width <= 0_c_int .or. height <= 0_c_int) return
   call c_f_pointer(rgb, pixels, [3 * int(width, int32) * int(height, int32)])
   call renderer_cpu_picture(int(width, int32), int(height, int32), clear, pixels, int(threads, int32))
   endsubroutine cpu_frame

   subroutine renderer_cpu_picture(width, height, clear, rgb, threads)
   !< The CPU picture of the frame just rendered (after `ImGui::Render`), drawn by the CPU renderer: the native layer's
   !< (`cpu_frame`) and the Fortran frame loop's (H4, called directly).
   integer(int32), intent(in)    :: width    !< Picture's width [pixels].
   integer(int32), intent(in)    :: height   !< Picture's height [pixels].
   real(c_float),  intent(in)    :: clear(3) !< Clear colour.
   integer(int8),  intent(inout) :: rgb(:)   !< Picture: 3 * width * height bytes, RGB, rows from the top.
   integer(int32), intent(in)    :: threads  !< Threads (0: the renderer's default, `FIGURE_RENDER_THREADS`).

   if (width <= 0_int32 .or. height <= 0_int32) return
   call render_frame_from_imgui(frame)
   cpu%threads = threads
   call cpu%render(frame, width, height, clear, rgb)
   endsubroutine renderer_cpu_picture

   function gl_init(glsl, glsl_len) result(ok) bind(C)
   !< The native layer's window: its OpenGL 3 renderer started, its context current (the backend's Init): 1, or 0 when
   !< it cannot.
   character(kind=c_char), intent(in) :: glsl(*)  !< The GLSL version line (`#version ...`, not terminated).
   integer(c_int),         value      :: glsl_len !< Its length.
   integer(c_int)                     :: ok       !< 1 started.
   character(len=glsl_len)            :: line     !< The line.
   integer(int32)                     :: k        !< Counter.

   do k = 1_int32, int(glsl_len, int32)
      line(k:k) = glsl(k)
   enddo
   ok = merge(1_c_int, 0_c_int, renderer_gl_init(line))
   endfunction gl_init

   subroutine gl_new_frame() bind(C)
   !< The native layer's window: a frame begins.
   call renderer_gl_new_frame()
   endsubroutine gl_new_frame

   subroutine gl_render() bind(C)
   !< The native layer's window: the frame drawn.
   call renderer_gl_render()
   endsubroutine gl_render

   subroutine gl_shutdown() bind(C)
   !< The native layer's window: its renderer stopped.
   call renderer_gl_shutdown()
   endsubroutine gl_shutdown

   function renderer_gl_init(glsl) result(ok)
   !< A window's OpenGL 3 renderer started, its context current (the backend's Init): `.false.` when it cannot (a GL
   !< function missing).
   character(len=*), intent(in) :: glsl !< The GLSL version line (`#version ...`).
   logical                      :: ok   !< Started.

   ok = gl%init(glsl)
   endfunction renderer_gl_init

   subroutine renderer_gl_new_frame()
   !< A window's frame begins (the backend's NewFrame: the device objects made on the first).
   call gl%new_frame()
   endsubroutine renderer_gl_new_frame

   subroutine renderer_gl_render()
   !< A window's frame drawn (the backend's RenderDrawData), after `ImGui::Render`, into the framebuffer the caller
   !< cleared: nothing for an empty framebuffer (a minimized window), else Dear ImGui's textures as the frame asks, then
   !< its lists.
   real(c_float)  :: clear(3)   !< Not used: the caller cleared the framebuffer.
   integer(int32) :: fb_w, fb_h !< Framebuffer size [pixels].

   call render_frame_from_imgui(frame)
   if (frame%nlists < 0_int32) return
   fb_w = int(frame%size(1) * frame%fb_scale(1) + 0.5_c_float, int32)
   fb_h = int(frame%size(2) * frame%fb_scale(2) + 0.5_c_float, int32)
   if (fb_w <= 0_int32 .or. fb_h <= 0_int32) return
   clear = 0.0_c_float
   call gl%textures(igGetDrawData())
   call gl%render(frame, fb_w, fb_h, clear, none)
   endsubroutine renderer_gl_render

   subroutine renderer_gl_shutdown()
   !< A window's renderer stopped (the backend's Shutdown).
   call gl%shutdown()
   endsubroutine renderer_gl_shutdown
endmodule figure_renderer
