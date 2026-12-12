!< figure_hub_loop_ref, the hub's frame loop as the current path has it, for the side-by-side test of figure_hub_loop.
module figure_hub_loop_ref
!< figure_hub_loop_ref, the hub's frame loop as the current path has it, for the side-by-side test of figure_hub_loop.
!<
!< src/paths/imgui/hub/figure_hub_loop.F90 under another name (szaghi/figure#15 G3, H4): native/figure_native.cpp's
!< loop, its state and its synthetic input, each procedure a call of the C entry, so that
!< figure_test_hub_loop_paths runs the same session through the C++ loop (this module) and through the Fortran path's
!< (figure_hub_loop) in one program. `ref_app_init_headless`, `ref_app_init` and `ref_app_init_remote` are
!< `app%init_headless`, `app%init` and `app%init_remote` on the hub's loop (the last with native/figure_remote.cpp's
!< server, the only one the hub's loop has: nothing gives it the Fortran server's hooks any more): the path's
!< parts attached as `app%init*` attaches them, then the hub's init, so that a test whose oracle is the C++ loop (the
!< hub's frame, its application layer, its remote session) runs it while `app%init*` starts the Fortran loop; the
!< program's `app%next_frame` and `app%destroy` (the seam figure_hub_loop) then reach the hub's loop, the one running.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_funloc, c_funptr, c_int, c_long_long, c_ptr
use figure_c_native, only : FIG_OK, fig_app_wake, fig_begin_frame, fig_content_scale, fig_cpu_texture, fig_dropped,             &
                            fig_dropped_path, fig_end_frame, fig_frame_options, fig_image_result,                        &
                            fig_input_drop, fig_input_key, fig_input_mouse_button,                                       &
                            fig_input_mouse_pos, fig_input_next_frame, fig_input_quit, fig_input_text, fig_input_wheel,  &
                            fig_item_click, fig_item_type, fig_menu_click, fig_opened_url, fig_quit, fig_quit_requested, &
                            fig_remote_token, fig_request_frames, fig_save_image, fig_set_confirm_quit, fig_set_lazy,    &
                            fig_set_remote_compress, fig_set_remote_fps, fig_set_remote_lossy, fig_set_remote_token,     &
                            fig_set_title, fig_shutdown, fig_test_capture, fig_test_run, fig_texture_create,             &
                            fig_texture_destroy, fig_texture_update, fig_title
use figure_app_layer, only : ap_attach
use figure_font_registry, only : font_attach
use figure_hub_leaves, only : hub_attach
use figure_plot_hooks, only : plot_native_install
use figure_hub_c_ref, only : fig_init, fig_init_headless, fig_init_remote, fig_set_cpu_renderer, fig_set_gl_renderer, &
                            fig_set_style_hooks, fig_style_state, fig_style_system_dark
use figure_renderer, only : renderer_hooks
use figure_scope_record, only : sc_attach
use figure_style_engine, only : initial_hook, style_attach, style_hub_hooks, system_hook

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
public :: loop_opened_url
public :: ref_app_init_headless, ref_app_init, ref_app_init_remote, ref_renderer_install, ref_style_attach

contains
   ! ---- app%init* on the hub's loop --------------------------------------------------------------------------------
   recursive function ref_app_init_headless(width, height, decorations, buttons) result(status)
   !< `app%init_headless` on the hub's loop: the path's parts attached, the frame options, `fig_init_headless`.
   integer(c_int), intent(in)           :: width       !< Width [pixels].
   integer(c_int), intent(in)           :: height      !< Height [pixels].
   integer(c_int), intent(in), optional :: decorations !< 0 native (default), 1 figure.
   integer(c_int), intent(in), optional :: buttons     !< 0 the platform's side (default), 1 right, 2 left.
   integer(c_int)                       :: status      !< Status.

   status = attach_options(decorations, buttons)
   if (status == FIG_OK) status = fig_init_headless(width, height)
   endfunction ref_app_init_headless

   recursive function ref_app_init(title_text, width, height, decorations, buttons) result(status)
   !< `app%init` on the hub's loop (headless with FIGURE_CAPTURE_HEADLESS): the parts attached, the frame options,
   !< `fig_init` with vsync.
   character(len=*), intent(in)           :: title_text  !< The window's title.
   integer(c_int),   intent(in)           :: width       !< Width [pixels].
   integer(c_int),   intent(in)           :: height      !< Height [pixels].
   integer(c_int),   intent(in), optional :: decorations !< 0 native (default), 1 figure.
   integer(c_int),   intent(in), optional :: buttons     !< 0 the platform's side (default), 1 right, 2 left.
   integer(c_int)                         :: status      !< Status.

   status = attach_options(decorations, buttons)
   if (status == FIG_OK) status = fig_init(title_text, len(title_text, c_int), width, height, 1_c_int)
   endfunction ref_app_init

   recursive function ref_app_init_remote(width, height, port, bound_port, max_fps, compress, lossy, token) &
      result(status)
   !< `app%init_remote` on the hub's loop and native/figure_remote.cpp's server: the parts attached (the frame options
   !< none: a page has no window frame), `fig_init_remote` on 127.0.0.1, then the settings as
   !< `app%init_remote` gives them (the frame-rate cap, the compression, the JPEG textures, the token).
   integer(c_int),   intent(in)  :: width      !< Width [pixels].
   integer(c_int),   intent(in)  :: height     !< Height [pixels].
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one).
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   real(c_double),   intent(in)  :: max_fps    !< Frames a second (0: no cap).
   integer(c_int),   intent(in)  :: compress   !< 0 auto, 1 always, 2 never.
   logical,          intent(in)  :: lossy      !< JPEG while changing.
   character(len=*), intent(in)  :: token      !< The access token.
   integer(c_int)                :: status     !< Status.

   status = attach_options(0_c_int, 0_c_int)
   if (status == FIG_OK) status = fig_init_remote(width, height, '', 0_c_int, port, bound_port)
   if (status /= FIG_OK) return
   call fig_set_remote_fps(max_fps)
   call fig_set_remote_compress(compress)
   call fig_set_remote_lossy(merge(1_c_int, 0_c_int, lossy))
   call fig_set_remote_token(token, len(token, c_int))
   endfunction ref_app_init_remote

   recursive function attach_options(decorations, buttons) result(status)
   !< What `app%init*` does before its init: the frame options given, the path's parts attached.
   integer(c_int), intent(in), optional :: decorations !< 0 native (default), 1 figure.
   integer(c_int), intent(in), optional :: buttons     !< 0 the platform's side (default), 1 right, 2 left.
   integer(c_int)                       :: status      !< Status.
   integer(c_int)                       :: d, b        !< Options.

   d = 0_c_int
   if (present(decorations)) d = decorations
   b = 0_c_int
   if (present(buttons)) b = buttons
   status = fig_frame_options(d, b)
   call ref_renderer_install()
   call plot_native_install()
   call sc_attach()
   call hub_attach()
   call ref_style_attach()
   call font_attach()
   call ap_attach()
   endfunction attach_options

   subroutine ref_renderer_install()
   !< The path's renderers given to the hub's loop (`fig_set_cpu_renderer`, `fig_set_gl_renderer`): its headless and
   !< remote pictures drawn by the CPU renderer, a window's frames by the OpenGL 3 renderer, as `app%init*` installed
   !< them before the Fortran loop ran every mode.
   type(c_funptr) :: cpu, gl_init, gl_new_frame, gl_render, gl_shutdown !< The renderers' C callbacks.
   integer(c_int) :: s                                                  !< Status (always FIG_OK).

   call renderer_hooks(cpu, gl_init, gl_new_frame, gl_render, gl_shutdown)
   s = fig_set_cpu_renderer(cpu)
   s = fig_set_gl_renderer(gl_init, gl_new_frame, gl_render, gl_shutdown)
   endsubroutine ref_renderer_install

   subroutine ref_style_attach()
   !< The path's style engine attached (`style_attach`) and given to the hub's loop: its initial style and its handling
   !< of a system theme change (`fig_set_style_hooks`), the engine's commits and its system setting read from that loop
   !< (`style_hub_hooks`), as `app%init*` registered them before the Fortran loop ran every mode.

   call style_attach()
   call fig_set_style_hooks(c_funloc(initial_hook), c_funloc(system_hook))
   call style_hub_hooks(fig_style_state, fig_style_system_dark)
   endsubroutine ref_style_attach

   ! ---- the lifecycle ----------------------------------------------------------------------------------------------
   recursive function loop_frame_options(decorations, buttons) result(status)
   !< `fig_frame_options`: the frame options of the next init.
   integer(c_int), intent(in) :: decorations !< 0 native, 1 figure.
   integer(c_int), intent(in) :: buttons     !< 0 the platform's side, 1 right, 2 left.
   integer(c_int)             :: status      !< Status.

   status = fig_frame_options(decorations, buttons)
   endfunction loop_frame_options

   recursive function loop_init(title_text, width, height, vsync) result(status)
   !< `fig_init`: a window (headless with FIGURE_CAPTURE_HEADLESS).
   character(len=*), intent(in) :: title_text !< The window's title.
   integer(c_int),   intent(in) :: width      !< Width [pixels].
   integer(c_int),   intent(in) :: height     !< Height [pixels].
   integer(c_int),   intent(in) :: vsync      !< 1: vsync.
   integer(c_int)               :: status     !< Status.

   status = fig_init(title_text, len(title_text, c_int), width, height, vsync)
   endfunction loop_init

   recursive function loop_init_headless(width, height) result(status)
   !< `fig_init_headless`: the contexts on a virtual display.
   integer(c_int), intent(in) :: width  !< Width [pixels].
   integer(c_int), intent(in) :: height !< Height [pixels].
   integer(c_int)             :: status !< Status.

   status = fig_init_headless(width, height)
   endfunction loop_init_headless

   recursive function loop_init_remote(width, height, host, port, bound_port) result(status)
   !< `fig_init_remote`: remote mode.
   integer(c_int),   intent(in)  :: width      !< Width [pixels].
   integer(c_int),   intent(in)  :: height     !< Height [pixels].
   character(len=*), intent(in)  :: host       !< Address to listen on ('': 127.0.0.1).
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one).
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   integer(c_int)                :: status     !< Status.

   status = fig_init_remote(width, height, host, len(host, c_int), port, bound_port)
   endfunction loop_init_remote

   recursive function loop_begin_frame(running) result(status)
   !< `fig_begin_frame`: a frame begins; `running` 0 when the loop ends.
   integer(c_int), intent(out) :: running !< 1: the loop goes on.
   integer(c_int)              :: status  !< Status.

   status = fig_begin_frame(running)
   endfunction loop_begin_frame

   recursive function loop_end_frame() result(status)
   !< `fig_end_frame`: the frame ends and is rendered.
   integer(c_int) :: status !< Status.

   status = fig_end_frame()
   endfunction loop_end_frame

   recursive subroutine loop_shutdown()
   !< `fig_shutdown`: the session ends (safe in any state).

   call fig_shutdown()
   endsubroutine loop_shutdown

   ! ---- the small state ------------------------------------------------------------------------------------------------
   recursive subroutine loop_set_lazy(enabled, max_wait)
   !< `fig_set_lazy`: lazy redraw, and the longest wait [s].
   logical,        intent(in) :: enabled  !< Lazy.
   real(c_double), intent(in) :: max_wait !< Longest wait [s].

   call fig_set_lazy(merge(1_c_int, 0_c_int, enabled), max_wait)
   endsubroutine loop_set_lazy

   recursive subroutine loop_set_confirm_quit(on)
   !< `fig_set_confirm_quit`: a quit request is reported instead of ending the loop.
   logical, intent(in) :: on !< Confirm first.

   call fig_set_confirm_quit(merge(1_c_int, 0_c_int, on))
   endsubroutine loop_set_confirm_quit

   recursive function loop_quit_requested() result(requested)
   !< `fig_quit_requested`: a quit request not yet read (read once).
   logical :: requested !< Requested.

   requested = fig_quit_requested() == 1_c_int
   endfunction loop_quit_requested

   recursive subroutine loop_quit()
   !< `fig_quit`, from any thread: the next begin ends the loop.

   call fig_quit()
   endsubroutine loop_quit

   recursive function loop_set_title(text) result(status)
   !< `fig_set_title`: the window's title.
   character(len=*), intent(in) :: text   !< Title.
   integer(c_int)               :: status !< Status.

   status = fig_set_title(text, len(text, c_int))
   endfunction loop_set_title

   recursive subroutine loop_title(text)
   !< `fig_title`: the window's title ('' before init). A subroutine: gfortran keeps the length of a deferred-length
   !< function result in static storage.
   character(len=:), allocatable, intent(out) :: text    !< Title.
   character(kind=c_char)                     :: none(1) !< No buffer (the length only).
   integer(c_int)                             :: n       !< Its length.

   n = fig_title(none, 0_c_int)
   allocate(character(len=n) :: text)
   if (n > 0_c_int) n = fig_title(text, n)
   endsubroutine loop_title

   recursive function loop_input_quit() result(status)
   !< `fig_input_quit`: a quit request as the window's close button makes it (tests).
   integer(c_int) :: status !< Status.

   status = fig_input_quit()
   endfunction loop_input_quit

   recursive subroutine loop_request_frames(n)
   !< `fig_request_frames`, from any thread: at least `n` more frames, the first at once.
   integer(c_int), intent(in) :: n !< Frames.

   call fig_request_frames(n)
   endsubroutine loop_request_frames

   recursive subroutine loop_app_wake()
   !< `fig_app_wake`, from any thread: the next frame starts without waiting.

   call fig_app_wake()
   endsubroutine loop_app_wake

   recursive function loop_content_scale() result(scale)
   !< `fig_content_scale`: the display's content scale.
   real(c_double) :: scale !< Scale.

   scale = fig_content_scale()
   endfunction loop_content_scale

   ! ---- the remote settings -------------------------------------------------------------------------------------------
   recursive subroutine loop_set_remote_fps(max_fps)
   !< `fig_set_remote_fps`: remote mode's frame-rate cap, at most `max_fps` frames a second (0 or less: no cap).
   real(c_double), intent(in) :: max_fps !< Frames a second.

   call fig_set_remote_fps(max_fps)
   endsubroutine loop_set_remote_fps

   recursive subroutine loop_set_remote_compress(mode)
   !< `fig_set_remote_compress`: frames and textures deflated, 0 auto, 1 always, 2 never.
   integer(c_int), intent(in) :: mode !< Mode.

   call fig_set_remote_compress(mode)
   endsubroutine loop_set_remote_compress

   recursive subroutine loop_set_remote_lossy(on)
   !< `fig_set_remote_lossy`: a user texture updated in consecutive frames sent as JPEG until it is still (true).
   logical, intent(in) :: on !< JPEG while changing.

   call fig_set_remote_lossy(merge(1_c_int, 0_c_int, on))
   endsubroutine loop_set_remote_lossy

   recursive subroutine loop_set_remote_token(text)
   !< `fig_set_remote_token`: the access token of the page and the WebSocket (empty: none).
   character(len=*), intent(in) :: text !< Token.

   call fig_set_remote_token(text, len(text, c_int))
   endsubroutine loop_set_remote_token

   recursive function loop_remote_token(buf) result(length)
   !< `fig_remote_token`: the access token into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< The token's length.

   length = fig_remote_token(buf, len(buf, c_int))
   endfunction loop_remote_token

   ! ---- the pictures ---------------------------------------------------------------------------------------------------
   recursive function loop_save_image(path, x0, y0, x1, y1) result(status)
   !< `fig_save_image`: a rectangle of the frame as a PNG, written when this frame is rendered.
   character(len=*), intent(in) :: path   !< File.
   real(c_double),   intent(in) :: x0, y0 !< Top left [pixels].
   real(c_double),   intent(in) :: x1, y1 !< Bottom right [pixels].
   integer(c_int)               :: status !< Status.

   status = fig_save_image(path, len(path, c_int), x0, y0, x1, y1)
   endfunction loop_save_image

   recursive function loop_image_result(buf, state, path_len) result(status)
   !< `fig_image_result`: save_image's outcome, once.
   character(len=*), intent(inout) :: buf      !< Path.
   integer(c_int),   intent(out)   :: state    !< 0 none, 2 written, 3 failed.
   integer(c_int),   intent(out)   :: path_len !< The path's length.
   integer(c_int)                  :: status   !< Status.

   status = fig_image_result(buf, len(buf, c_int), state, path_len)
   endfunction loop_image_result

   recursive function loop_test_capture(path) result(status)
   !< `fig_test_capture`: the whole frame as a PNG, written when this frame is rendered.
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   status = fig_test_capture(path, len(path, c_int))
   endfunction loop_test_capture

   ! ---- the textures ---------------------------------------------------------------------------------------------------
   recursive function loop_texture_create(width, height, smooth, id) result(status)
   !< `fig_texture_create`: a texture, its id returned.
   integer(c_int),       intent(in)  :: width  !< Width [pixels].
   integer(c_int),       intent(in)  :: height !< Height [pixels].
   integer(c_int),       intent(in)  :: smooth !< 1: linear filtering.
   integer(c_long_long), intent(out) :: id     !< Its id.
   integer(c_int)                    :: status !< Status.

   status = fig_texture_create(width, height, smooth, id)
   endfunction loop_texture_create

   recursive function loop_texture_update(id, width, height, rgba) result(status)
   !< `fig_texture_update`: all the pixels of a texture.
   integer(c_long_long), intent(in) :: id     !< Texture.
   integer(c_int),       intent(in) :: width  !< Width [pixels].
   integer(c_int),       intent(in) :: height !< Height [pixels].
   type(c_ptr),          intent(in) :: rgba   !< Pixels.
   integer(c_int)                   :: status !< Status.

   status = fig_texture_update(id, width, height, rgba)
   endfunction loop_texture_update

   recursive subroutine loop_texture_destroy(id)
   !< `fig_texture_destroy`: a texture released.
   integer(c_long_long), intent(in) :: id !< Texture.

   call fig_texture_destroy(id)
   endsubroutine loop_texture_destroy

   recursive function loop_cpu_texture(id, width, height, channels, pixels, smooth) result(found)
   !< `fig_cpu_texture`: a texture's pixels as the CPU renderer reads them; 1 with them.
   integer(c_long_long), intent(in)  :: id       !< Texture.
   integer(c_int),       intent(out) :: width    !< Width [pixels].
   integer(c_int),       intent(out) :: height   !< Height [pixels].
   integer(c_int),       intent(out) :: channels !< Bytes a pixel.
   type(c_ptr),          intent(out) :: pixels   !< Pixels.
   integer(c_int),       intent(out) :: smooth   !< 1 linear, 0 nearest.
   integer(c_int)                    :: found    !< 1 found.

   found = fig_cpu_texture(id, width, height, channels, pixels, smooth)
   endfunction loop_cpu_texture

   ! ---- drops, the synthetic input, the link opened -------------------------------------------------------------------
   recursive function loop_dropped(count, x, y) result(status)
   !< `fig_dropped`: the paths dropped for this frame, and where.
   integer(c_int), intent(out) :: count  !< Paths.
   real(c_float),  intent(out) :: x      !< Abscissa [pixels].
   real(c_float),  intent(out) :: y      !< Ordinate [pixels].
   integer(c_int)              :: status !< Status.

   status = fig_dropped(count, x, y)
   endfunction loop_dropped

   recursive function loop_dropped_path(index, buf) result(length)
   !< `fig_dropped_path`: path `index` (from 1) into `buf` (what fits); its length.
   integer(c_int),   intent(in)    :: index  !< Path.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< Its length [bytes].

   length = fig_dropped_path(index, buf, len(buf, c_int))
   endfunction loop_dropped_path

   recursive function loop_input_next_frame() result(status)
   !< `fig_input_next_frame`: a frame boundary in the test's queue.
   integer(c_int) :: status !< Status.

   status = fig_input_next_frame()
   endfunction loop_input_next_frame

   recursive function loop_input_mouse_pos(x, y) result(status)
   !< `fig_input_mouse_pos`: the pointer at (x, y) [pixels].
   real(c_float), intent(in) :: x, y   !< Position.
   integer(c_int)            :: status !< Status.

   status = fig_input_mouse_pos(x, y)
   endfunction loop_input_mouse_pos

   recursive function loop_input_mouse_button(button, down) result(status)
   !< `fig_input_mouse_button`: a button pressed (1) or released (0).
   integer(c_int), intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int), intent(in) :: down   !< 1 pressed.
   integer(c_int)             :: status !< Status.

   status = fig_input_mouse_button(button, down)
   endfunction loop_input_mouse_button

   recursive function loop_input_wheel(dx, dy) result(status)
   !< `fig_input_wheel`: the wheel turned.
   real(c_float), intent(in) :: dx, dy !< Horizontal, vertical.
   integer(c_int)            :: status !< Status.

   status = fig_input_wheel(dx, dy)
   endfunction loop_input_wheel

   recursive function loop_input_key(name, down) result(status)
   !< `fig_input_key`: a key by name pressed (1) or released (0).
   character(len=*), intent(in) :: name   !< Key name.
   integer(c_int),   intent(in) :: down   !< 1 pressed.
   integer(c_int)               :: status !< Status.

   status = fig_input_key(name, len(name, c_int), down)
   endfunction loop_input_key

   recursive function loop_input_text(text) result(status)
   !< `fig_input_text`: characters typed.
   character(len=*), intent(in) :: text   !< Text (UTF-8).
   integer(c_int)               :: status !< Status.

   status = fig_input_text(text, len(text, c_int))
   endfunction loop_input_text

   recursive function loop_input_drop(path, x, y) result(status)
   !< `fig_input_drop`: a path dropped at (x, y) [pixels].
   character(len=*), intent(in) :: path   !< Path.
   real(c_float),    intent(in) :: x, y   !< Where.
   integer(c_int)               :: status !< Status.

   status = fig_input_drop(path, len(path, c_int), x, y)
   endfunction loop_input_drop

   recursive function loop_item_click(path, button) result(status)
   !< `fig_item_click`: the item a path names clicked.
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int),   intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int)               :: status !< Status.

   status = fig_item_click(path, len(path, c_int), button)
   endfunction loop_item_click

   recursive function loop_item_type(path, text) result(status)
   !< `fig_item_type`: text typed into the field a path names.
   character(len=*), intent(in) :: path   !< Path.
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.

   status = fig_item_type(path, len(path, c_int), text, len(text, c_int))
   endfunction loop_item_type

   recursive function loop_menu_click(path) result(status)
   !< `fig_menu_click`: a menu path clicked, level by level.
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int)               :: status !< Status.

   status = fig_menu_click(path, len(path, c_int))
   endfunction loop_menu_click

   recursive function loop_test_run(max_frames, more) result(status)
   !< `fig_test_run`: the frame driver of a test.
   integer(c_int), intent(in)  :: max_frames !< Frames allowed.
   integer(c_int), intent(out) :: more       !< 1: one more frame.
   integer(c_int)              :: status     !< Status.

   status = fig_test_run(max_frames, more)
   endfunction loop_test_run

   recursive function loop_opened_url(buf) result(length)
   !< `fig_opened_url`: the last link opened into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_long_long)            :: length !< Its length [bytes].

   length = fig_opened_url(buf, len(buf, c_long_long))
   endfunction loop_opened_url
endmodule figure_hub_loop_ref
