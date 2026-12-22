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
use figure_hub_textures, only : hook_texture_create, hook_texture_destroy, hook_texture_update, loop_cpu_texture, &
                                loop_texture_create, loop_texture_destroy, loop_texture_update, textures_device,  &
                                textures_device_pixels, textures_release, textures_reset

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
! The session's state (`st`'s fields of the loop that figure_hub_state does not keep)
character(len=:), allocatable, save :: title                     !< `st.title`.
! The last link opened (`opened_url`) and the headless clipboard (`headless_clipboard`, NUL-terminated)
character(len=:), allocatable,              save :: opened_url

interface
   module recursive function loop_frame_options(decorations, buttons) result(status)
   !< `fig_frame_options`: the frame options of the next init (before it): decorations 0 native, 1 figure; buttons 0
   !< the platform's side, 1 right, 2 left. Given to the C++ hub too where it answers (`REF_C_HUB`): its init may be the
   !< next.
   integer(c_int), intent(in) :: decorations !< Decorations.
   integer(c_int), intent(in) :: buttons     !< Buttons.
   integer(c_int)             :: status      !< Status.
   endfunction loop_frame_options

   module recursive function loop_init(title_text, width, height, vsync) result(status)
   !< `fig_init`: a window (figure_hub_window); with FIGURE_CAPTURE and FIGURE_CAPTURE_HEADLESS set (and not "0"), the
   !< same program headless at the window's size, drawn by the CPU renderer.
   character(len=*), intent(in) :: title_text !< The window's title.
   integer(c_int),   intent(in) :: width      !< Width [pixels].
   integer(c_int),   intent(in) :: height     !< Height [pixels].
   integer(c_int),   intent(in) :: vsync      !< 1: vsync.
   integer(c_int)               :: status     !< Status.
   endfunction loop_init

   module recursive function loop_init_headless(width, height) result(status)
   !< `fig_init_headless`: the contexts on a virtual `width` x `height` display, without window or GPU: the Fortran
   !< loop starts.
   integer(c_int), intent(in) :: width  !< Width [pixels].
   integer(c_int), intent(in) :: height !< Height [pixels].
   integer(c_int)             :: status !< Status.
   endfunction loop_init_headless

   module recursive function loop_init_remote(width, height, host, port, bound_port) result(status)
   !< `fig_init_remote`: the UI in a web browser, served by figure_remote_server; the Fortran loop starts in remote
   !< mode.
   integer(c_int),   intent(in)  :: width      !< Width [pixels].
   integer(c_int),   intent(in)  :: height     !< Height [pixels].
   character(len=*), intent(in)  :: host       !< Address to listen on ('': 127.0.0.1).
   integer(c_int),   intent(in)  :: port       !< Port (0: any free one).
   integer(c_int),   intent(out) :: bound_port !< The port listened on.
   integer(c_int)                :: status     !< Status.
   endfunction loop_init_remote

   module recursive function loop_begin_frame(running) result(status)
   !< `fig_begin_frame`: a frame begins; `running` 0 when the loop ends (quit, the frames a capture asked written). The
   !< head every mode shares, the mode's arm (a window waits for events, a remote session for the network, headless
   !< never waits), the tail every mode shares.
   integer(c_int), intent(out) :: running       !< 1: the loop goes on.
   integer(c_int)              :: status        !< Status.
   endfunction loop_begin_frame

   module recursive function loop_end_frame() result(status)
   !< `fig_end_frame`: the frame ends, is rendered and its pictures written: a window's by the GPU, read back; headless
   !< and remote by the CPU renderer (a remote frame sent first).
   integer(c_int) :: status !< Status.
   endfunction loop_end_frame

   module recursive subroutine loop_shutdown()
   !< `fig_shutdown`: the session ends (safe in any state): the application layer's preferences saved, the parts
   !< linked where referenced told, the captured children ended, a frame left open closed, a window's GL objects
   !< released, the contexts destroyed, the server stopped or the window closed, then every state forgotten, the
   !< settings kept for the next init too (`st = state_t{}`). Without a session, what the C++'s does without one.
   endsubroutine loop_shutdown

   module recursive subroutine loop_set_lazy(enabled, max_wait)
   !< `fig_set_lazy`: lazy redraw, and the longest wait [s] (a headless loop never waits).
   logical,        intent(in) :: enabled  !< Lazy.
   real(c_double), intent(in) :: max_wait !< Longest wait [s].
   endsubroutine loop_set_lazy

   module recursive subroutine loop_set_confirm_quit(on)
   !< `fig_set_confirm_quit`: a quit request is reported instead of ending the loop.
   logical, intent(in) :: on !< Confirm first.
   endsubroutine loop_set_confirm_quit

   module recursive function loop_quit_requested() result(requested)
   !< `fig_quit_requested`: a quit request not yet read (read once).
   logical :: requested !< Requested.
   endfunction loop_quit_requested

   module recursive subroutine loop_quit()
   !< `fig_quit`, from any thread: the next begin ends the loop.
   endsubroutine loop_quit

   module recursive function loop_set_title(text) result(status)
   !< `fig_set_title`: the window's title, kept in every mode (shown in window mode).
   character(len=*), intent(in) :: text   !< Title.
   integer(c_int)               :: status !< Status.
   endfunction loop_set_title

   module recursive subroutine loop_title(text)
   !< `fig_title`: the window's title ('' before init). A subroutine: gfortran keeps the length of a deferred-length
   !< function result in static storage.
   character(len=:), allocatable, intent(out) :: text    !< Title.
   endsubroutine loop_title

   module recursive function loop_input_quit() result(status)
   !< `fig_input_quit`: a quit request as the window's close button makes it (tests).
   integer(c_int) :: status !< Status.
   endfunction loop_input_quit

   module recursive subroutine loop_request_frames(n)
   !< `fig_request_frames`, from any thread: at least `n` more frames, the first at once.
   integer(c_int), intent(in) :: n !< Frames.
   endsubroutine loop_request_frames

   module recursive subroutine loop_app_wake()
   !< `fig_app_wake`, from any thread: the next frame starts without waiting.
   endsubroutine loop_app_wake

   module recursive function loop_content_scale() result(scale)
   !< `fig_content_scale`: the display's content scale.
   real(c_double) :: scale !< Scale.
   endfunction loop_content_scale

   module recursive subroutine loop_set_remote_fps(max_fps)
   !< `fig_set_remote_fps`: remote mode's frame-rate cap, at most `max_fps` frames a second (0 or less: no cap).
   real(c_double), intent(in) :: max_fps !< Frames a second.
   endsubroutine loop_set_remote_fps

   module recursive subroutine loop_set_remote_compress(mode)
   !< `fig_set_remote_compress`: frames and textures deflated, 0 auto (while the client is the bottleneck), 1 always,
   !< 2 never.
   integer(c_int), intent(in) :: mode !< Mode.
   endsubroutine loop_set_remote_compress

   module recursive subroutine loop_set_remote_lossy(on)
   !< `fig_set_remote_lossy`: a user texture updated in consecutive frames sent as JPEG until it is still (true).
   logical, intent(in) :: on !< JPEG while changing.
   endsubroutine loop_set_remote_lossy

   module recursive subroutine loop_set_remote_token(text)
   !< `fig_set_remote_token`: the access token of the page and the WebSocket (empty: none).
   character(len=*), intent(in) :: text !< Token.
   endsubroutine loop_set_remote_token

   module recursive function loop_remote_token(buf) result(length)
   !< `fig_remote_token`: the access token into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< The token's length.
   endfunction loop_remote_token

   module recursive function loop_save_image(path, x0, y0, x1, y1) result(status)
   !< `fig_save_image`: a rectangle of the frame [pixels] as a PNG, written when this frame is rendered.
   character(len=*), intent(in) :: path   !< File.
   real(c_double),   intent(in) :: x0, y0 !< Top left.
   real(c_double),   intent(in) :: x1, y1 !< Bottom right.
   integer(c_int)               :: status !< Status.
   endfunction loop_save_image

   module recursive function loop_image_result(buf, state, path_len) result(status)
   !< `fig_image_result`: save_image's outcome, once: state 2 written, 3 failed (its message), 0 none yet; the path
   !< into `buf` (what fits), its length.
   character(len=*), intent(inout) :: buf      !< Path.
   integer(c_int),   intent(out)   :: state    !< 0, 2, 3.
   integer(c_int),   intent(out)   :: path_len !< The path's length.
   integer(c_int)                  :: status   !< Status.
   endfunction loop_image_result

   module recursive function loop_test_capture(path) result(status)
   !< `fig_test_capture`: the whole frame as a PNG, written when this frame is rendered (a file of an earlier run
   !< removed at once).
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.
   endfunction loop_test_capture

   module recursive function loop_dropped(count, x, y) result(status)
   !< `fig_dropped`: the paths dropped for this frame, and where.
   integer(c_int), intent(out) :: count  !< Paths.
   real(c_float),  intent(out) :: x      !< Abscissa [pixels].
   real(c_float),  intent(out) :: y      !< Ordinate [pixels].
   integer(c_int)              :: status !< Status.
   endfunction loop_dropped

   module recursive function loop_dropped_path(index, buf) result(length)
   !< `fig_dropped_path`: path `index` (from 1) of this frame's into `buf` (what fits); its length (0: none).
   integer(c_int),   intent(in)    :: index  !< Path.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_int)                  :: length !< Its length [bytes].
   endfunction loop_dropped_path

   module recursive function loop_input_next_frame() result(status)
   !< `fig_input_next_frame`: a frame boundary in the test's queue.
   integer(c_int) :: status !< Status.
   endfunction loop_input_next_frame

   module recursive function loop_input_mouse_pos(x, y) result(status)
   !< `fig_input_mouse_pos`: the pointer at (x, y) [pixels].
   real(c_float), intent(in) :: x, y   !< Position.
   integer(c_int)            :: status !< Status.
   endfunction loop_input_mouse_pos

   module recursive function loop_input_mouse_button(button, down) result(status)
   !< `fig_input_mouse_button`: a button pressed (1) or released (0).
   integer(c_int), intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int), intent(in) :: down   !< 1 pressed.
   integer(c_int)             :: status !< Status.
   endfunction loop_input_mouse_button

   module recursive function loop_input_wheel(dx, dy) result(status)
   !< `fig_input_wheel`: the wheel turned.
   real(c_float), intent(in) :: dx, dy !< Horizontal, vertical.
   integer(c_int)            :: status !< Status.
   endfunction loop_input_wheel

   module recursive function loop_input_key(name, down) result(status)
   !< `fig_input_key`: a key by name pressed (1) or released (0).
   character(len=*), intent(in) :: name   !< Key name.
   integer(c_int),   intent(in) :: down   !< 1 pressed.
   integer(c_int)               :: status !< Status.
   endfunction loop_input_key

   module recursive function loop_input_text(text) result(status)
   !< `fig_input_text`: characters typed.
   character(len=*), intent(in) :: text   !< Text (UTF-8).
   integer(c_int)               :: status !< Status.
   endfunction loop_input_text

   module recursive function loop_input_drop(path, x, y) result(status)
   !< `fig_input_drop`: a path dropped at (x, y) [pixels].
   character(len=*), intent(in) :: path   !< Path.
   real(c_float),    intent(in) :: x, y   !< Where.
   integer(c_int)               :: status !< Status.
   endfunction loop_input_drop

   module recursive function loop_item_click(path, button) result(status)
   !< `fig_item_click`: the item a path names clicked.
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int),   intent(in) :: button !< 0 left, 1 right, 2 middle.
   integer(c_int)               :: status !< Status.
   endfunction loop_item_click

   module recursive function loop_item_type(path, text) result(status)
   !< `fig_item_type`: text typed into the field a path names.
   character(len=*), intent(in) :: path   !< Path.
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.
   endfunction loop_item_type

   module recursive function loop_menu_click(path) result(status)
   !< `fig_menu_click`: a menu path clicked, level by level.
   character(len=*), intent(in) :: path   !< Path.
   integer(c_int)               :: status !< Status.
   endfunction loop_menu_click

   module recursive function loop_test_run(max_frames, more) result(status)
   !< `fig_test_run`: the frame driver of a test.
   integer(c_int), intent(in)  :: max_frames !< Frames allowed.
   integer(c_int), intent(out) :: more       !< 1: one more frame.
   integer(c_int)              :: status     !< Status.
   endfunction loop_test_run

   module recursive function loop_opened_url(buf) result(length)
   !< `fig_opened_url`: the last link opened (ig_text_link_url's click) into `buf` (what fits); its length.
   character(len=*), intent(inout) :: buf    !< Buffer.
   integer(c_long_long)            :: length !< Its length [bytes].
   endfunction loop_opened_url

   module recursive function loop_render_threads(threads) result(status)
   !< `fig_render_threads` (tests): the threads of the CPU renderer's pictures, 0 the default, 1 to 64; kept until the
   !< shutdown. `FIG_ERR_ARGUMENT` outside [0, 64]. Where the C++ hub answers (`REF_C_HUB`), its setting, which the
   !< Fortran loop reads too (`ref_render_threads_value`).
   integer(c_int), intent(in) :: threads !< Threads.
   integer(c_int)             :: status  !< Status.
   endfunction loop_render_threads

   module recursive subroutine frames_hook(n) bind(C)
   !< The hub's `frames_at_least` while the Fortran loop runs (fig_set_loop_hooks): its frames.
   integer(c_int), value :: n !< Frames.
   endsubroutine frames_hook

   module recursive subroutine clipboard_set(ctx, text) bind(C)
   !< `headless_set_clipboard`: headless mode's clipboard, its own text.
   type(c_ptr), value              :: ctx  !< ImGuiContext (not used).
   type(c_ptr), value              :: text !< Text, NUL-terminated (NULL: empty).
   endsubroutine clipboard_set

   module recursive function clipboard_get(ctx) result(text) bind(C)
   !< `headless_get_clipboard`: the clipboard's text, NUL-terminated.
   type(c_ptr), value :: ctx  !< ImGuiContext (not used).
   type(c_ptr)        :: text !< Text.
   endfunction clipboard_get

   module recursive function hl_open_in_shell(ctx, url) result(opened) bind(C, name='open_in_shell')
   !< `open_in_shell`, Dear ImGui's link opener in every mode: the link kept for test_opened_url; then a window opens
   !< it with its back end's opener (`SDL_OpenURL`), except under a capture; a remote page opens it in the browser;
   !< headless opens nothing.
   type(c_ptr), value              :: ctx    !< ImGuiContext (not used).
   type(c_ptr), value              :: url    !< The link, NUL-terminated (NULL: empty).
   logical(c_bool)                 :: opened !< Handled.
   endfunction hl_open_in_shell

   module recursive subroutine sampler_from_texture(list, cmd) bind(C)
   !< `sampler_from_texture`: a sampler callback, nothing done (the CPU renderer follows it from the draw lists).
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_from_texture

   module recursive subroutine sampler_reset(list, cmd) bind(C)
   !< `sampler_reset`: as `sampler_from_texture`.
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_reset

   module recursive subroutine sampler_linear(list, cmd) bind(C)
   !< `sampler_linear`: as `sampler_from_texture`.
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_linear

   module recursive subroutine sampler_nearest(list, cmd) bind(C)
   !< `sampler_nearest`: as `sampler_from_texture`.
   type(c_ptr), value :: list !< ImDrawList (not used).
   type(c_ptr), value :: cmd  !< ImDrawCmd (not used).
   endsubroutine sampler_nearest
endinterface
endmodule figure_hub_loop
