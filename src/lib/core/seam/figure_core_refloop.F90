!< figure_core_refloop, the seam of the hub's C++ fallbacks: the C++ loop's entries while the Fortran loop does not run.
module figure_core_refloop
!< figure_core_refloop, the seam of the hub's C++ fallbacks: the C++ loop's entries while the Fortran loop does not run.
!<
!< szaghi/figure#15 G3 H9 (R3-6a, R3-6b, R3-8; R1 §3.4 option (a)). Implementation B (fortran/core/seam/): A's public
!< interface (v0.9.0's src/paths/core_a/figure_core_refloop.F90), with no C++ hub behind it. `REF_C_HUB` is false: the hub's
!< arms answer from its Fortran state while its loop does not run, as the C++ answers before its init (the settings
!< made before init kept into the session; "figure is not initialized" and the other statuses and messages of the
!< C++'s entries otherwise). The `ref_*` entries the hub calls only where `REF_C_HUB` holds are never reached here;
!< the others (the temporary entries, the registrations, the C++ style stores) do nothing: there is no C++ loop to tell
!< or to call back. Each answers defined values (a status `FIG_ERR_STATE`, a NULL pointer or procedure, 0, the content
!< scale 1). Each procedure's documentation is A's (the C entry's).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_funptr, c_int, c_long_long, c_null_funptr, &
                                        c_null_ptr, c_ptr
use figure_status, only : FIG_ERR_STATE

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

logical, parameter :: REF_C_HUB = .false. !< No C++ hub: the hub's Fortran arms answer while its loop does not run.

contains
   ! ---- the frame loop (figure_hub_loop) -----------------------------------------------------------------------------
   recursive function ref_frame_options(decorations, buttons) result(status)
   !< The window's frame of the next init: decorations 0 native, 1 figure; buttons 0 the platform's side, 1 right,
   !< 2 left.
   integer(c_int), value :: decorations !< 0 native, 1 figure.
   integer(c_int), value :: buttons     !< 0 the platform's side, 1 right, 2 left.
   integer(c_int)        :: status      !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_frame_options

   recursive function ref_begin_frame(running) result(status)
   !< Process events (waiting if lazy) and open a frame; `running` is 0 when the user closed the window.
   integer(c_int), intent(out) :: running !< 1 while the application should keep running.
   integer(c_int)              :: status  !< Status: FIG_OK or FIG_ERR_*.

   running = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_begin_frame

   recursive function ref_end_frame() result(status)
   !< Render the frame and present it.
   integer(c_int) :: status !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_end_frame

   recursive subroutine ref_shutdown()
   !< Destroy contexts, window and platform; safe to call in any state.
   endsubroutine ref_shutdown

   recursive subroutine ref_set_lazy(enabled, max_wait_s)
   !< Lazy redraw: sleep until an event or `max_wait_s` seconds once the UI has settled.
   integer(c_int), value :: enabled    !< 1: lazy redraw on.
   real(c_double), value :: max_wait_s !< Longest sleep [s].
   endsubroutine ref_set_lazy

   recursive function ref_set_title(title, title_len) result(status)
   !< The window's title (window mode: shown; every mode: kept).
   character(kind=c_char), intent(in) :: title(*)  !< Title (not NUL-terminated).
   integer(c_int), value              :: title_len !< Its length.
   integer(c_int)                     :: status    !< Status.

   status = FIG_ERR_STATE
   endfunction ref_set_title

   recursive function ref_title(buf, buf_len) result(n)
   !< Copy the window's title into `buf` (up to `buf_len` characters); its length.
   character(kind=c_char), intent(out) :: buf(*)  !< Buffer.
   integer(c_int), value               :: buf_len !< Its length.
   integer(c_int)                      :: n       !< Title length.

   n = 0_c_int
   endfunction ref_title

   recursive function ref_input_quit() result(status)
   !< A quit request, as the window's close button makes it.
   integer(c_int) :: status !< Status.

   status = FIG_ERR_STATE
   endfunction ref_input_quit

   recursive subroutine ref_set_remote_fps(max_fps)
   !< Remote mode: at most `max_fps` frames per second (0 or less: no cap).
   real(c_double), value :: max_fps !< Frames per second.
   endsubroutine ref_set_remote_fps

   recursive subroutine ref_set_remote_compress(mode)
   !< Remote mode: deflate frames and textures, 0 auto (while the client is the bottleneck), 1 always, 2 never.
   integer(c_int), value :: mode !< Mode.
   endsubroutine ref_set_remote_compress

   recursive subroutine ref_set_remote_lossy(on)
   !< Remote mode: a user texture updated in consecutive frames goes as JPEG, then exact when it stops (1); 0: exact.
   integer(c_int), value :: on !< JPEG while changing (1) or not (0).
   endsubroutine ref_set_remote_lossy

   recursive subroutine ref_set_remote_token(token, token_len)
   !< Remote mode: the access token (empty: none).
   character(kind=c_char), intent(in) :: token(*)  !< Token (not NUL-terminated).
   integer(c_int), value              :: token_len !< Its length.
   endsubroutine ref_set_remote_token

   recursive function ref_remote_token(buf, buf_len) result(n)
   !< Remote mode: copy the access token into `buf` (up to `buf_len` characters); its length.
   character(kind=c_char), intent(out) :: buf(*)  !< Buffer.
   integer(c_int), value               :: buf_len !< Its length.
   integer(c_int)                      :: n       !< Token length.

   n = 0_c_int
   endfunction ref_remote_token

   recursive function ref_save_image(path, path_len, x0, y0, x1, y1) result(status)
   !< Ask for the rectangle (x0, y0)-(x1, y1) [logical pixels] of the window as a PNG file, written when this frame is
   !< rendered (a window's from the GPU, headless and remote modes' from the CPU renderer).
   character(kind=c_char), intent(in) :: path(*)  !< File.
   integer(c_int), value              :: path_len !< Its length.
   real(c_double), value              :: x0, y0   !< Top left.
   real(c_double), value              :: x1, y1   !< Bottom right.
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_save_image

   recursive function ref_image_result(buf, buf_len, state, path_len) result(status)
   !< The outcome of the last save_image, once: state 0 none yet, 2 written, 3 failed.
   character(kind=c_char), intent(out) :: buf(*)   !< File.
   integer(c_int), value               :: buf_len  !< Buffer length.
   integer(c_int), intent(out)         :: state    !< State.
   integer(c_int), intent(out)         :: path_len !< Full length of the path.
   integer(c_int)                      :: status   !< Status.

   state = 0_c_int
   path_len = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_image_result

   recursive function ref_test_capture(path, path_len) result(status)
   !< Ask for the whole frame as a PNG file, written when this frame is rendered (an earlier file of that name removed).
   character(kind=c_char), intent(in) :: path(*)  !< File.
   integer(c_int), value              :: path_len !< Its length.
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_test_capture

   recursive function ref_dropped(count, x, y) result(status)
   !< The paths dropped for this frame: how many, and where the last one was dropped.
   integer(c_int), intent(out) :: count  !< Paths.
   real(c_float),  intent(out) :: x      !< Abscissa [pixels].
   real(c_float),  intent(out) :: y      !< Ordinate [pixels].
   integer(c_int)              :: status !< Status: FIG_OK or FIG_ERR_STATE before init.

   count = 0_c_int
   x = 0.0_c_float
   y = 0.0_c_float
   status = FIG_ERR_STATE
   endfunction ref_dropped

   recursive function ref_dropped_path(index, buf, buf_len) result(length)
   !< A path dropped for this frame (index from 1): up to `buf_len` bytes copied; its length.
   integer(c_int), value               :: index   !< Index, from 1.
   character(kind=c_char), intent(out) :: buf(*)  !< Buffer.
   integer(c_int), value               :: buf_len !< Its size [bytes].
   integer(c_int)                      :: length  !< The path's length [bytes] (0: no such path).

   length = 0_c_int
   endfunction ref_dropped_path

   recursive function ref_input_next_frame() result(status)
   !< A frame boundary in the queued input: what follows reaches Dear ImGui one frame later.
   integer(c_int) :: status !< Status.

   status = FIG_ERR_STATE
   endfunction ref_input_next_frame

   recursive function ref_input_mouse_pos(x, y) result(status)
   !< Queue a mouse position [pixels].
   real(c_float), value :: x      !< Abscissa.
   real(c_float), value :: y      !< Ordinate.
   integer(c_int)       :: status !< Status.

   status = FIG_ERR_STATE
   endfunction ref_input_mouse_pos

   recursive function ref_input_mouse_button(button, down) result(status)
   !< Queue a mouse button change: 0 left, 1 right, 2 middle.
   integer(c_int), value :: button !< Button.
   integer(c_int), value :: down   !< 1: pressed.
   integer(c_int)        :: status !< Status.

   status = FIG_ERR_STATE
   endfunction ref_input_mouse_button

   recursive function ref_input_wheel(dx, dy) result(status)
   !< Queue a wheel turn.
   real(c_float), value :: dx     !< Horizontal.
   real(c_float), value :: dy     !< Vertical (positive: away from the user).
   integer(c_int)       :: status !< Status.

   status = FIG_ERR_STATE
   endfunction ref_input_wheel

   recursive function ref_input_key(name, name_len, down) result(status)
   !< Queue a key change, by name.
   character(kind=c_char), intent(in) :: name(*)  !< Key name (not NUL-terminated).
   integer(c_int), value              :: name_len !< Name length [bytes].
   integer(c_int), value              :: down     !< 1: pressed.
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_input_key

   recursive function ref_input_text(text, text_len) result(status)
   !< Queue typed characters (UTF-8).
   character(kind=c_char), intent(in) :: text(*)  !< Text (not NUL-terminated).
   integer(c_int), value              :: text_len !< Text length [bytes].
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_input_text

   recursive function ref_input_drop(path, path_len, x, y) result(status)
   !< Queue a synthetic drop of one path at (x, y) (tests).
   character(kind=c_char), intent(in) :: path(*)  !< Path (not NUL-terminated).
   integer(c_int), value              :: path_len !< Its length [bytes].
   real(c_float), value               :: x        !< Abscissa [pixels].
   real(c_float), value               :: y        !< Ordinate [pixels].
   integer(c_int)                     :: status   !< Status: FIG_OK, FIG_ERR_ARGUMENT (empty), FIG_ERR_STATE.

   status = FIG_ERR_STATE
   endfunction ref_input_drop

   recursive function ref_item_click(path, path_len, button) result(status)
   !< Queue a click on the item a path names.
   character(kind=c_char), intent(in) :: path(*)  !< Path (not NUL-terminated).
   integer(c_int), value              :: path_len !< Its length [bytes].
   integer(c_int), value              :: button   !< 0 left, 1 right, 2 middle.
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_item_click

   recursive function ref_item_type(path, path_len, text, text_len) result(status)
   !< Queue typed text into the field a path names (click, select all, the text, Enter).
   character(kind=c_char), intent(in) :: path(*)  !< Path (not NUL-terminated).
   integer(c_int), value              :: path_len !< Its length [bytes].
   character(kind=c_char), intent(in) :: text(*)  !< Text (UTF-8).
   integer(c_int), value              :: text_len !< Its length [bytes].
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_item_type

   recursive function ref_menu_click(path, path_len) result(status)
   !< Queue a menu path: each level clicked once it appears.
   character(kind=c_char), intent(in) :: path(*)  !< Path (not NUL-terminated).
   integer(c_int), value              :: path_len !< Its length [bytes].
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_menu_click

   recursive function ref_test_run(max_frames, more) result(status)
   !< The frame driver of a test: more 1 while the interface is not idle.
   integer(c_int), value       :: max_frames !< Frames allowed.
   integer(c_int), intent(out) :: more       !< 1: draw one more frame.
   integer(c_int)              :: status     !< Status.

   more = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_test_run

   recursive function ref_opened_url(buf, cap) result(length)
   !< Copy at most `cap` bytes of the URL the last click on a link asked to open; its whole length ('' before any).
   character(kind=c_char), intent(out) :: buf(*) !< Buffer.
   integer(c_long_long),   value       :: cap    !< Its size [bytes].
   integer(c_long_long)                :: length !< The URL's length [bytes].

   length = 0_c_long_long
   endfunction ref_opened_url

   recursive function ref_render_threads(threads) result(status)
   !< The CPU renderer's threads (0: the default; tests compare pictures rendered with different counts).
   integer(c_int), value :: threads !< Threads, 0-64.
   integer(c_int)        :: status  !< Status.

   status = FIG_ERR_STATE
   endfunction ref_render_threads

   ! ---- the loop's state (figure_hub_state) --------------------------------------------------------------------------
   recursive function ref_mode() result(m)
   !< The mode: 0 none, 1 window, 2 headless, 3 remote.
   integer(c_int) :: m !< Mode.

   m = 0_c_int
   endfunction ref_mode

   recursive function ref_window_handle() result(w)
   !< The SDL window (window mode), or NULL.
   type(c_ptr) :: w !< SDL_Window*.

   w = c_null_ptr
   endfunction ref_window_handle

   recursive function ref_capture_on() result(on)
   !< 1 while a capture (FIGURE_CAPTURE) runs.
   integer(c_int) :: on !< 1: on.

   on = 0_c_int
   endfunction ref_capture_on

   recursive function ref_content_scale() result(scale)
   !< Display content scale (1 on standard displays, 2 on most high-DPI ones).
   real(c_double) :: scale !< Content scale.

   scale = 1.0_c_double
   endfunction ref_content_scale

   recursive subroutine ref_request_frames(n)
   !< Draw at least `n` more frames without waiting (animations, data that changed).
   integer(c_int), value :: n !< Frames.
   endsubroutine ref_request_frames

   recursive subroutine ref_app_wake()
   !< From any thread: the next frame starts without waiting for input or max_wait.
   endsubroutine ref_app_wake

   recursive subroutine ref_wake()
   !< Make a lazy frame loop draw the next frame at once; any thread.
   endsubroutine ref_wake

   recursive subroutine ref_set_confirm_quit(on)
   !< A quit request (the window's close button) is reported instead of ending the loop (1) or ends it (0).
   integer(c_int), value :: on !< 1: confirm first.
   endsubroutine ref_set_confirm_quit

   recursive subroutine ref_quit()
   !< End the loop at the next begin_frame (from any thread; from another than the loop's, it wakes the loop).
   endsubroutine ref_quit

   recursive function ref_quit_requested() result(requested)
   !< 1 once per quit request (then cleared).
   integer(c_int) :: requested !< 1: requested.

   requested = 0_c_int
   endfunction ref_quit_requested

   recursive function ref_input_system_theme(theme) result(status)
   !< The system's light (1) or dark (2) setting, handled at the next frame as SDL's event; 0: the system's again.
   integer(c_int), value :: theme  !< 0, 1 or 2.
   integer(c_int)        :: status !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_input_system_theme

   ! ---- the title bar and the notifications (figure_hub_frame) -------------------------------------------------------
   recursive function ref_set_icon_rgba(rgba, width, height) result(status)
   !< The window's icon from RGBA pixels, rows from the top (window mode).
   type(c_ptr),    value :: rgba   !< Pixels, 4 bytes each.
   integer(c_int), value :: width  !< Width [pixels].
   integer(c_int), value :: height !< Height [pixels].
   integer(c_int)        :: status !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_set_icon_rgba

   recursive function ref_set_icon_glyph(icon, icon_len) result(status)
   !< The window's icon from one ICON_* glyph (window mode).
   character(kind=c_char), intent(in) :: icon(*)  !< UTF-8 glyph (not NUL-terminated).
   integer(c_int), value              :: icon_len !< Its length [bytes].
   integer(c_int)                     :: status   !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_set_icon_glyph

   recursive function ref_frame_hit(x, y, hit) result(status)
   !< The frame's hit-test class at (x, y), from the last frame.
   real(c_float),  value       :: x      !< Abscissa [pixels].
   real(c_float),  value       :: y      !< Ordinate [pixels].
   integer(c_int), intent(out) :: hit    !< 0 client, 1 drag, 2..9 resize (SDL_HitTestResult).
   integer(c_int)              :: status !< Status: FIG_OK.

   hit = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_frame_hit

   recursive function ref_frame_rect(part, rect, found) result(status)
   !< A part of the frame's title bar in the last frame.
   integer(c_int), value       :: part    !< 0 bar, 1 icon, 2 menus, 3 title, 4 minimize, 5 maximize, 6 close.
   real(c_float),  intent(out) :: rect(4) !< x0, y0, x1, y1 [pixels].
   integer(c_int), intent(out) :: found   !< 1 if drawn.
   integer(c_int)              :: status  !< Status: FIG_OK or FIG_ERR_ARGUMENT.

   rect = 0.0_c_float
   found = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_frame_rect

   recursive function ref_frame_state(minimized, maximized) result(status)
   !< The window minimized, maximized (headless: as the frame's buttons recorded it).
   integer(c_int), intent(out) :: minimized !< 1 if minimized.
   integer(c_int), intent(out) :: maximized !< 1 if maximized.
   integer(c_int)              :: status    !< Status: FIG_OK or FIG_ERR_STATE.

   minimized = 0_c_int
   maximized = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_frame_state

   recursive function ref_notify(text, text_len, kind, icon, icon_len, seconds) result(status)
   !< Queue a notification.
   character(kind=c_char), intent(in) :: text(*)  !< Text (UTF-8).
   integer(c_int),         value      :: text_len !< Its length [bytes].
   integer(c_int),         value      :: kind     !< 0 info, 1 success, 2 warning, 3 error.
   character(kind=c_char), intent(in) :: icon(*)  !< Icon glyph (UTF-8).
   integer(c_int),         value      :: icon_len !< Its length [bytes].
   real(c_double),         value      :: seconds  !< Time shown [s] (<= 0: until clicked).
   integer(c_int)                     :: status   !< Status.

   status = FIG_ERR_STATE
   endfunction ref_notify

   recursive function ref_notification_count(count) result(status)
   !< Notifications kept.
   integer(c_int), intent(out) :: count  !< Kept (at most 100).
   integer(c_int)              :: status !< Status.

   count = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_notification_count

   recursive function ref_notification_get(idx, buf, buf_len, length, kind, shown) result(status)
   !< A kept notification, 1 the oldest.
   integer(c_int),         value       :: idx     !< Index.
   character(kind=c_char), intent(out) :: buf(*)  !< Text buffer.
   integer(c_int),         value       :: buf_len !< Its size [bytes].
   integer(c_int),         intent(out) :: length  !< Text length [bytes].
   integer(c_int),         intent(out) :: kind    !< 0 info, 1 success, 2 warning, 3 error.
   integer(c_int),         intent(out) :: shown   !< 1 while shown.
   integer(c_int)                      :: status  !< Status.

   length = 0_c_int
   kind = 0_c_int
   shown = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_notification_get

   recursive function ref_notification_alpha(idx, alpha) result(status)
   !< A shown notification's largest vertex alpha in the last frame, 1 the newest (0 past the last).
   integer(c_int), value       :: idx     !< Index.
   real(c_float),  intent(out) :: alpha   !< Alpha, in [0, 1].
   integer(c_int)              :: status  !< Status.

   alpha = 0.0_c_float
   status = FIG_ERR_STATE
   endfunction ref_notification_alpha

   recursive function ref_notification_rect(idx, rect, found) result(status)
   !< A shown notification's rectangle in the last frame, 1 the newest.
   integer(c_int), value       :: idx     !< Index.
   real(c_float),  intent(out) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out) :: found   !< 1 if shown.
   integer(c_int)              :: status  !< Status.

   rect = 0.0_c_float
   found = 0_c_int
   status = FIG_ERR_STATE
   endfunction ref_notification_rect

   ! ---- the textures (figure_hub_textures) ---------------------------------------------------------------------------
   recursive function ref_texture_create(width, height, smooth, id) result(status)
   !< Create an RGBA texture (contents undefined until updated).
   integer(c_int), value             :: width  !< Width [pixels].
   integer(c_int), value             :: height !< Height [pixels].
   integer(c_int), value             :: smooth !< 1: linear filtering, 0: nearest (pixels stay sharp).
   integer(c_long_long), intent(out) :: id     !< ImTextureID (C `unsigned long long`).
   integer(c_int)                    :: status !< Status: FIG_OK or FIG_ERR_*.

   id = 0_c_long_long
   status = FIG_ERR_STATE
   endfunction ref_texture_create

   recursive function ref_texture_update(id, width, height, rgba) result(status)
   !< Upload all the pixels of a texture: `width` x `height` RGBA, 8 bits per channel, rows of `width` pixels.
   integer(c_long_long), value :: id     !< Texture.
   integer(c_int), value       :: width  !< Width [pixels]: must equal the texture's.
   integer(c_int), value       :: height !< Height [pixels]: must equal the texture's.
   type(c_ptr), value          :: rgba   !< First byte of the pixels (read during the call only).
   integer(c_int)              :: status !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_texture_update

   recursive subroutine ref_texture_destroy(id)
   !< Destroy a texture; an unknown id (already destroyed, or after shutdown) is ignored.
   integer(c_long_long), value :: id !< Texture.
   endsubroutine ref_texture_destroy

   recursive function ref_cpu_texture(id, width, height, channels, pixels, smooth) result(found)
   !< A user texture's pixels as the CPU renderer reads them (RGBA, rows from the top) and its filter (1 linear):
   !< 1 with them, 0 when the texture has none.
   integer(c_long_long), value :: id       !< Texture (`ImTextureID`).
   integer(c_int)              :: width    !< Width [pixels].
   integer(c_int)              :: height   !< Height [pixels].
   integer(c_int)              :: channels !< Channels (4).
   type(c_ptr)                 :: pixels   !< Pixels.
   integer(c_int)              :: smooth   !< Linear filter (1) or nearest (0).
   integer(c_int)              :: found    !< 1 found, 0 not.

   found = 0_c_int
   endfunction ref_cpu_texture

   ! ---- the Fortran loop's temporary entries (figure_hub_loop: H4's) -------------------------------------------------
   recursive subroutine ref_loop_mirror(m, in_frame, capture_on)
   !< The hub's view of the Fortran loop's state: the mode, a frame open, the capture; mode 0 forgets the session.
   integer(c_int), value :: m          !< 0 none, 1 window, 2 headless, 3 remote.
   integer(c_int), value :: in_frame   !< 1: a frame is open.
   integer(c_int), value :: capture_on !< 1: a capture runs.
   endsubroutine ref_loop_mirror

   recursive subroutine ref_set_loop_hooks(frames, texture_create, texture_update, texture_destroy)
   !< The hub's frames and textures forwarded to the Fortran loop (NULLs: the hub's own).
   type(c_funptr), value :: frames, texture_create, texture_update, texture_destroy !< Hooks.
   endsubroutine ref_set_loop_hooks

   recursive subroutine ref_on_frame_end()
   !< The hub's list run at each frame's end (`figure_on_frame_end`).
   endsubroutine ref_on_frame_end

   recursive subroutine ref_on_shutdown()
   !< The hub's list run at shutdown (`figure_on_shutdown`: Markdown's context, fonts and images).
   endsubroutine ref_on_shutdown

   recursive subroutine ref_call_frame_hook(width, height, clear)
   !< The procedure a test registered with `fig_set_frame_hook`, called (nothing when none is).
   integer(c_int), value      :: width    !< The picture's width [pixels].
   integer(c_int), value      :: height   !< Its height [pixels].
   real(c_float),  intent(in) :: clear(3) !< The clear colour.
   endsubroutine ref_call_frame_hook

   recursive subroutine ref_implot_contexts(create)
   !< ImPlot's and ImPlot3D's contexts made (1) or destroyed (0), where the plot side is linked (else nothing).
   integer(c_int), value :: create !< 1 make, 0 destroy.
   endsubroutine ref_implot_contexts

   recursive function ref_render_threads_value() result(threads)
   !< The render threads a test set (`fig_render_threads`; 0 the default).
   integer(c_int) :: threads !< Threads.

   threads = 0_c_int
   endfunction ref_render_threads_value

   ! ---- the C++ loop's calls into the path, registered (the path's modules) ------------------------------------------
   recursive function ref_last_error(len) result(msg)
   !< Message of the last failure (borrowed: copy it).
   integer(c_int), intent(out) :: len !< Message length [bytes].
   type(c_ptr)                 :: msg !< First byte of the message (borrowed).

   len = 0_c_int
   msg = c_null_ptr
   endfunction ref_last_error

   recursive subroutine ref_set_hub_hooks(set_error, get_error, time, frame_hit, key_by_name)
   !< The hub's leaves taken from the path (NULL: its own C++).
   type(c_funptr), value :: set_error   !< `void set_error(const char *msg, int len)`.
   type(c_funptr), value :: get_error   !< `const char *get_error(int *len)`.
   type(c_funptr), value :: time        !< `double time(void)`.
   type(c_funptr), value :: frame_hit   !< `int frame_hit(const float *geom, float x, float y)`.
   type(c_funptr), value :: key_by_name !< `int key_by_name(const char *name, int len)`.
   endsubroutine ref_set_hub_hooks

   recursive subroutine ref_set_theme_hooks(parse, contrast)
   !< figure_theme's parse and check_contrast taken from here (NULL: its own C++).
   type(c_funptr), value :: parse    !< `fig_theme_parse_fn`.
   type(c_funptr), value :: contrast !< `fig_theme_contrast_fn`.
   endsubroutine ref_set_theme_hooks

   recursive subroutine ref_set_font_hooks(get, adopt, fallbacks, clear, style, add_fallback)
   !< The hub's font registry hooks (Dear-ImGui-build-only C++, deleted by P27).
   type(c_funptr), value :: get          !< A font by name.
   type(c_funptr), value :: adopt        !< Markdown's font adopted.
   type(c_funptr), value :: fallbacks    !< The fallbacks added inside the last frame, merged.
   type(c_funptr), value :: clear        !< The fonts forgotten.
   type(c_funptr), value :: style        !< `fig_style_font`.
   type(c_funptr), value :: add_fallback !< `fig_add_fallback_font`.
   endsubroutine ref_set_font_hooks

   recursive subroutine ref_set_app_hooks(frame_begin, draw, layout_rebuild, style_parts, style_forget, shutdown)
   !< The hub's calls of the layer redirected here (NULL: native/figure_app.cpp's own).
   type(c_funptr), value :: frame_begin    !< `void frame_begin(void)`.
   type(c_funptr), value :: draw           !< `void draw(void)`.
   type(c_funptr), value :: layout_rebuild !< `int layout_rebuild(unsigned int)`.
   type(c_funptr), value :: style_parts    !< `void style_parts(6 x (const char*, int))`.
   type(c_funptr), value :: style_forget   !< `void style_forget(void)`.
   type(c_funptr), value :: shutdown       !< `void shutdown(void)`.
   endsubroutine ref_set_app_hooks

   recursive subroutine ref_set_file_browser_hooks(draw, reset)
   !< Native's frame loop: draw the Fortran path's browser too, and reset it at init and shutdown.
   type(c_funptr), value :: draw  !< void draw(void).
   type(c_funptr), value :: reset !< void reset(int init, int keep).
   endsubroutine ref_set_file_browser_hooks

   recursive subroutine ref_set_process_hooks(busy, shutdown)
   !< Native's frame loop: ask this registry too.
   type(c_funptr), value :: busy     !< int busy(int output).
   type(c_funptr), value :: shutdown !< void shutdown(void).
   endsubroutine ref_set_process_hooks

   recursive subroutine ref_set_task_hooks(busy, on_worker, refuse)
   !< Native's frame loop and drawing entry points: ask this registry too.
   type(c_funptr), value :: busy      !< int busy(void).
   type(c_funptr), value :: on_worker !< int on_worker(void).
   type(c_funptr), value :: refuse    !< int refuse(const char*, int).
   endsubroutine ref_set_task_hooks

   recursive subroutine ref_set_scope_hooks(begin, end, reset)
   !< The hub's frame begin, frame end and reset of the record redirected here (native/figure_scope.cpp; NULL: its own).
   type(c_funptr), value :: begin !< `void begin(void)`.
   type(c_funptr), value :: end   !< `void end(void)`.
   type(c_funptr), value :: reset !< `void reset(void)`.
   endsubroutine ref_set_scope_hooks

   recursive subroutine ref_scope_plot_hooks(state, recover, close)
   !< The Fortran plot frames' part of the record (szaghi/figure#15, the seam's switch): `state(open)` gives the plot,
   !< subplot and 3-D plot they have open (their indices, 0 none) as the record snapshots ImPlot's; `recover(then)`
   !< ends what is open now and not in a snapshot; `close(kind)` ends one entry of a plot kind (1) or leaves it to
   !< ImPlot (0). Null pointers: none (the Dear ImGui build).
   type(c_funptr), value :: state   !< `void state(int open[3])`.
   type(c_funptr), value :: recover !< `void recover(const int then[3])`.
   type(c_funptr), value :: close   !< `int close(int kind)`.
   endsubroutine ref_scope_plot_hooks

   recursive subroutine ref_plot_style_hooks(color, var, push, pop, theme, field, editor)
   !< The plots' styles in Fortran (native/figure_native.h): the store the native layer's style functions read and
   !< every change reaches.
   type(c_funptr), value :: color  !< `int (*)(int lib, const char *name, int name_len, int mode, float *rgba)`.
   type(c_funptr), value :: var    !< `int (*)(int lib, const char *name, int name_len, int set, double *v, int *n)`.
   type(c_funptr), value :: push   !< `int (*)(int lib, int vars, const char *, int, const double *v, int n)`.
   type(c_funptr), value :: pop    !< `void (*)(int lib, int vars)`.
   type(c_funptr), value :: theme  !< `int (*)(int op, const char *name, int name_len, const double *v, int n)`.
   type(c_funptr), value :: field  !< `int (*)(int which, int colour, int index, char *, int cap, double *v, int *t)`.
   type(c_funptr), value :: editor !< `void (*)(void)`.
   endsubroutine ref_plot_style_hooks

   recursive subroutine ref_style_implot(color, var, push, pop, theme, lines)
   !< ImPlot's style store and line colormap setter where its side is linked (all NULL otherwise).
   type(c_funptr), intent(out) :: color !< Colour by name.
   type(c_funptr), intent(out) :: var   !< Variable by name.
   type(c_funptr), intent(out) :: push  !< Push.
   type(c_funptr), intent(out) :: pop   !< Pop.
   type(c_funptr), intent(out) :: theme !< A theme's step.
   type(c_funptr), intent(out) :: lines !< The lines' colormap.

   color = c_null_funptr
   var = c_null_funptr
   push = c_null_funptr
   pop = c_null_funptr
   theme = c_null_funptr
   lines = c_null_funptr
   endsubroutine ref_style_implot

   recursive function ref_style_color(lib, name, name_len, set, rgba) result(status)
   !< Read (set = 0: ImPlot's automatic colours resolved; 2: as stored, an automatic one with alpha -1) or write
   !< (set = 1) a style colour by name: lib 0 Dear ImGui, 1 ImPlot.
   integer(c_int), value              :: lib      !< 0: Dear ImGui, 1: ImPlot.
   character(kind=c_char), intent(in) :: name(*)  !< Colour name (not NUL-terminated).
   integer(c_int), value              :: name_len !< Name length [bytes].
   integer(c_int), value              :: set      !< 1: write, 0: read, 2: read as stored.
   real(c_float), intent(inout)       :: rgba(4)  !< Colour, components in [0, 1].
   integer(c_int)                     :: status   !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_style_color

   recursive function ref_style_var(lib, name, name_len, set, values, count) result(status)
   !< Read (set = 0) or write (set = 1) a style variable by name: lib 0 Dear ImGui, 1 ImPlot.
   integer(c_int), value              :: lib       !< 0: Dear ImGui, 1: ImPlot.
   character(kind=c_char), intent(in) :: name(*)   !< Variable name (not NUL-terminated).
   integer(c_int), value              :: name_len  !< Name length [bytes].
   integer(c_int), value              :: set       !< 1: write, 0: read.
   real(c_double), intent(inout)      :: values(2) !< Value(s).
   integer(c_int), intent(inout)      :: count     !< Values given (write) or returned (read): 1 or 2.
   integer(c_int)                     :: status    !< Status: FIG_OK or FIG_ERR_*.

   status = FIG_ERR_STATE
   endfunction ref_style_var

   ! ---- the Fortran Markdown renderer's fonts (figure_markdown_render) ---------------------------------------------
   recursive function ref_markdown_fonts(f) result(status)
   !< The Markdown renderer's fonts (native/figure_markdown.cpp): regular, bold, italic, bold italic, code.
   type(c_ptr), intent(out) :: f(5)   !< C `ImFont*`.
   integer(c_int)           :: status !< FIG_* status.

   f = c_null_ptr
   status = FIG_ERR_STATE
   endfunction ref_markdown_fonts

   recursive function ref_markdown_generation() result(g)
   !< The application the renderer's caches belong to.
   integer(c_int) :: g !< Generation.

   g = 0_c_int
   endfunction ref_markdown_generation
endmodule figure_core_refloop
