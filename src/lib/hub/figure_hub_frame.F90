!< figure_hub_frame, the window frame's content on the Fortran path, in Fortran: the title bar, the icon, the notifications.
module figure_hub_frame
!< figure_hub_frame, the window frame's content on the Fortran path, in Fortran: the title bar, the icon, the notifications.
!<
!< szaghi/figure#15 G3, the hub map's H4 (S2). The same names, arguments, statuses and messages as v0.9.0's src/paths/imgui/hub/
!< (native/figure_native.cpp's `fig_set_icon_rgba`, `fig_set_icon_glyph`, `fig_frame_hit`, `fig_frame_rect`,
!< `fig_frame_state`, `fig_notify`, `fig_notification_count`, `fig_notification_get`, `fig_notification_alpha` and
!< `fig_notification_rect`), here in Fortran over figure_core (implementation A until H9):
!<
!< - the title bar of `decorations='figure'` (frame_bar_open, frame_bar_close of figure_native.cpp 1965-2161): Dear
!<   ImGui's main menu bar opened first in the frame at the bar's height (a look's TitleBarHeight, scaled, or the menu
!<   bar's), in the palette's surface colour, with the space of the buttons when they are on the left and the icon
!<   (a glyph in the accent colour, or an image's texture); opened again after the program's menus for the title,
!<   centred where it covers neither the menus nor the buttons, and the minimize, maximize (restore) and close buttons,
!<   drawn shapes; a double-click on the empty bar toggles maximize. The rectangles are kept as the hit test's geometry
!<   (figure_hub_leaves' `hub_frame_hit`, packed as `fig_frame_hit_at`'s floats). Minimize and maximize act on the
!<   window in window mode, else they are recorded as state; close is `hub_quit_click` (a request with confirm_quit,
!<   else the end of the loop). The title is always drawn as focused but in window mode outside a capture;
!< - the notifications (draw_notifications, 1886-1963): the last 100 kept, oldest first, in a ring of preallocated
!<   records (each text and icon kept NUL-terminated as given, so that a frame draws them with no copy); those still
!<   shown drawn after the program's windows, newest at the bottom-right corner of the work area, stacked upwards, each
!<   in its kind's role with its icon; their age grows by Dear ImGui's frame time; in the last half second of their
!<   time they fade out (and ask two more frames); a click dismisses one. Their rectangles and largest vertex alphas
!<   (the tests') go to preallocated arrays; each window's name is built in a fixed buffer with a hand-written integer
!<   conversion: a frame neither allocates nor formats;
!< - the icon: its checks and messages (2167-2181: one code point, a glyph of the bundled Lucide font), then, for a
!<   window's program captured headless (FIGURE_CAPTURE_HEADLESS), the bar's icon (the glyph, or a texture of the
!<   image); in window mode (H5, 2782-2850) the window's icon for the system (figure_hub_window's `win_set_icon`:
!<   `SDL_SetWindowIcon`), an image's or a glyph's rendered as `render_icon_glyph` renders it (2183-2227: the glyph in
!<   the palette's text on accent colour on a rounded square of its accent), and the bar's icon (the glyph drawn as
!<   text, or a GL texture of the image: `win_icon_texture`), released with the GL objects at the loop's shutdown
!<   (`frame_release_gl`); the window's hit test reads the bar's geometry (`frame_hit_test`, SDL's callback).
!<
!< The Fortran frame owns these between `frame_init` and `frame_reset` (path-only procedures of the Fortran loop, with
!< `frame_bar_open`, `frame_bar_close` and `frame_notes_draw`, which it calls where the hub calls its own: the bar's
!< start after `NewFrame`, its end after the scope record's end, the notifications after the program's message
!< boxes). Outside them, where the C++ hub answers (figure_core_refloop's `REF_C_HUB`, implementation A), every entry
!< calls its C entry (the C++ loop's frame), so that the public API is unchanged until the Fortran loop owns the
!< session; without it (implementation B) the Fortran frame answers in any state, its state fresh outside a session as
!< the C++'s is before init ("figure is not initialized", no icon without a window, no notification). The hub's state the frame reads (mode, capture, content scale, window, the
!< style's derived state, frames asked, quit) is figure_hub_state's. Main thread only (the hub's: notify refuses a
!< task; the queries are the tests'). Every procedure is `recursive` (ifx keeps a non-recursive procedure's locals in
!< static memory).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_float, c_int, c_int64_t, c_int8_t, &
                                        c_loc, c_long_long, c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real64

implicit none
private
public :: frame_set_icon_rgba, frame_set_icon_glyph, frame_hit, frame_rect, frame_state
public :: notify, notification_count, notification_get, notification_alpha, notification_rect
public :: frame_init, frame_bar_open, frame_bar_close, frame_notes_draw, frame_reset, frame_release_gl, frame_hit_test

integer,          parameter :: NOTE_KEEP = 100                  !< Notifications kept.

type, bind(C) :: sdl_point
   !< `SDL_Point`: the hit test's point.
   integer(c_int) :: x !< Abscissa [pixels].
   integer(c_int) :: y !< Ordinate [pixels].
endtype sdl_point

type :: note_t
   !< A notification (figure_native.cpp's note_t).
   integer(c_int)                :: id = 0_c_int          !< Its number (from 1, never reused).
   integer(c_int)                :: kind = 0_c_int        !< 0 info, 1 success, 2 warning, 3 error.
   character(len=:), allocatable :: text                  !< Its text as given, then a NUL.
   character(len=:), allocatable :: icon                  !< Its icon as given, then a NUL.
   real(c_float)                 :: seconds = 5.0_c_float !< Time shown [s] (<= 0: until dismissed).
   real(c_float)                 :: age = 0.0_c_float     !< Time shown so far [s].
   logical                       :: shown = .true.        !< Still shown.
endtype note_t

interface
   function SDL_GetWindowFlags(window) result(flags) bind(C, name='SDL_GetWindowFlags')
   !< The window's flags (SDL_WindowFlags, Uint64).
   import :: c_int64_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   integer(c_int64_t) :: flags  !< Flags.
   endfunction SDL_GetWindowFlags

   function SDL_MinimizeWindow(window) result(ok) bind(C, name='SDL_MinimizeWindow')
   !< The window minimized.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_MinimizeWindow

   function SDL_MaximizeWindow(window) result(ok) bind(C, name='SDL_MaximizeWindow')
   !< The window maximized.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_MaximizeWindow

   function SDL_RestoreWindow(window) result(ok) bind(C, name='SDL_RestoreWindow')
   !< The window restored.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_RestoreWindow
endinterface

! The frame (figure_native.cpp's st.frame), owned between frame_init and frame_reset
character(len=:), allocatable, save :: icon_glyph      !< `st.frame.icon_glyph`, then a NUL ('' none).
! The notifications (figure_native.cpp's notes, next_note, note_rects, note_alphas)

interface
   module recursive subroutine frame_init(on, left, captured)
   !< The Fortran frame owns the bar and the notifications from now (the loop's init: `st.frame.on`,
   !< `st.frame.buttons_left`, `st.window_capture`), fresh: no notification, no icon, nothing recorded.
   logical, intent(in) :: on       !< The title bar is drawn (`decorations='figure'`).
   logical, intent(in) :: left     !< Its buttons on the left.
   logical, intent(in) :: captured !< A window's program captured headless (its set_icon gives the bar its icon).
   endsubroutine frame_init

   module recursive subroutine frame_reset()
   !< The Fortran frame forgotten (the loop's shutdown: `st = state_t{}`, `notes.clear()`, `note_rects.clear()`): every
   !< entry the hub's again. The bar's texture is not destroyed: the loop's shutdown releases every texture.
   endsubroutine frame_reset

   module recursive subroutine frame_release_gl()
   !< A window's GL objects of the frame released while its context is current (the loop's shutdown, before the
   !< program's textures: `p_glDeleteTextures(1, &st.frame.icon_tex)`): the bar's icon texture. Nothing outside window
   !< mode (a window's program captured headless has its bar's icon among the program's textures).
   endsubroutine frame_release_gl

   module recursive function frame_hit_test(window, point, data) result(hit) bind(C)
   !< SDL's hit test of a window with FIGURE's frame (`frame_hit_test`, SDL_SetWindowHitTest's callback): the class of
   !< the point from the last frame's bar (`SDL_HitTestResult`). On the main thread during the event pump; nothing
   !< allocated.
   type(c_ptr),     value      :: window !< SDL_Window* (not used).
   type(sdl_point), intent(in) :: point  !< The point [pixels].
   type(c_ptr),     value      :: data   !< Not used.
   integer(c_int)              :: hit    !< SDL_HitTestResult.
   endfunction frame_hit_test

   module recursive subroutine frame_bar_open()
   !< The start of the bar (`frame_bar_open`), the frame's first drawing: Dear ImGui's main menu bar in the palette's
   !< surface colour at the bar's height, the space of the buttons when they are on the left, and the icon; its
   !< rectangle kept for the hit test.
   endsubroutine frame_bar_open

   module recursive subroutine frame_bar_close(title)
   !< The end of the bar (`frame_bar_close`), after the program's menus: the title, centred where it covers neither
   !< the menus nor the buttons, the minimize, maximize (restore) and close buttons and their actions, a double-click
   !< on the empty bar toggling maximize; then the geometry for the hit test.
   character(len=*), intent(in) :: title !< The window's title.
   endsubroutine frame_bar_close

   module recursive subroutine frame_notes_draw()
   !< The notifications still shown (`draw_notifications`), after the program's windows: newest at the bottom-right
   !< corner of the work area, stacked upwards; their age grown by the frame time, the timed-out ones hidden, the last
   !< half second faded (two more frames asked), a click dismissing one; their rectangles and largest vertex alphas
   !< kept for the tests. No allocation, no formatted I/O.
   endsubroutine frame_notes_draw

   module recursive function frame_set_icon_rgba(rgba, width, height) result(status)
   !< The window's icon from RGBA pixels, rows from the top (`fig_set_icon_rgba`): for a window's program captured
   !< headless, the bar's icon, a texture of the image (the one before destroyed); in window mode the bar's icon a GL
   !< texture of the image (with FIGURE's frame), then the window's icon for the system. Statuses: `FIG_ERR_STATE`
   !< without a window, `FIG_ERR_ARGUMENT` outside 1 to 1024 pixels a side, the texture's status, `FIG_ERR_FAILED` when
   !< the system refuses the icon (its message).
   type(c_ptr),    intent(in) :: rgba   !< Pixels, 4 bytes each (read during the call only).
   integer(c_int), intent(in) :: width  !< Width [pixels].
   integer(c_int), intent(in) :: height !< Height [pixels].
   integer(c_int)             :: status !< Status.
   endfunction frame_set_icon_rgba

   module recursive function frame_set_icon_glyph(icon) result(status)
   !< The window's icon from one `ICON_*` glyph (`fig_set_icon_glyph`): its checks (one code point, a glyph of the
   !< bundled icon font), then, for a window's program captured headless, the bar's icon (the image's texture
   !< destroyed); in window mode the bar's icon the glyph (an image's GL texture released), then the window's icon for
   !< the system, the glyph rendered 64 x 64. Statuses: `FIG_ERR_STATE` without a window, `FIG_ERR_ARGUMENT` for
   !< anything but one icon, `FIG_ERR_FAILED` when the system refuses the icon (its message).
   character(len=*), intent(in)           :: icon    !< UTF-8 glyph.
   integer(c_int)                         :: status  !< Status.
   endfunction frame_set_icon_glyph

   module recursive function frame_hit(x, y, hit) result(status)
   !< The hit-test class of (x, y) from the last frame's bar (`fig_frame_hit`: 0 client, 1 drag, 2 to 9 the resize
   !< edges and corners, SDL_HitTestResult); client everywhere without the bar.
   real(c_float),  intent(in)  :: x      !< Abscissa [pixels].
   real(c_float),  intent(in)  :: y      !< Ordinate [pixels].
   integer(c_int), intent(out) :: hit    !< Class.
   integer(c_int)              :: status !< Status: `FIG_OK`.
   endfunction frame_hit

   module recursive function frame_rect(part_index, rect, found) result(status)
   !< A part of the last frame's bar (`fig_frame_rect`: 0 bar, 1 icon, 2 menus, 3 title, 4 minimize, 5 maximize,
   !< 6 close): x0, y0, x1, y1 [pixels]; `found` 0 when not drawn. `FIG_ERR_ARGUMENT` for an unknown part.
   integer(c_int), intent(in)  :: part_index !< Part.
   real(c_float),  intent(out) :: rect(4)    !< Rectangle.
   integer(c_int), intent(out) :: found      !< 1 if drawn.
   integer(c_int)              :: status     !< Status.
   endfunction frame_rect

   module recursive function frame_state(is_minimized, is_maximized) result(status)
   !< The window minimized, maximized (`fig_frame_state`): the system's in window mode, as the bar's buttons recorded
   !< them otherwise. `FIG_ERR_STATE` before init.
   integer(c_int), intent(out) :: is_minimized !< 1 if minimized.
   integer(c_int), intent(out) :: is_maximized !< 1 if maximized.
   integer(c_int)              :: status       !< Status.
   endfunction frame_state

   module recursive function notify(text, kind, icon, seconds) result(status)
   !< A notification kept (`fig_notify`: the last 100) and drawn from the next frame, at once even with lazy redraw:
   !< `kind` 0 info, 1 success, 2 warning, 3 error, with its icon, for `seconds` (<= 0: until clicked).
   !< `FIG_ERR_STATE` before init or from a task, `FIG_ERR_ARGUMENT` for an unknown kind.
   character(len=*), intent(in) :: text    !< Text (UTF-8).
   integer(c_int),   intent(in) :: kind    !< Kind.
   character(len=*), intent(in) :: icon    !< Icon glyph (UTF-8).
   real(c_double),   intent(in) :: seconds !< Time shown [s].
   integer(c_int)               :: status  !< Status.
   endfunction notify

   module recursive function notification_count(count) result(status)
   !< The notifications kept (`fig_notification_count`).
   integer(c_int), intent(out) :: count  !< Kept (at most 100).
   integer(c_int)              :: status !< Status: `FIG_OK`.
   endfunction notification_count

   module recursive function notification_get(index, buf, length, kind, shown) result(status)
   !< A kept notification, 1 the oldest (`fig_notification_get`): its text's first `len(buf)` bytes in `buf` (the rest
   !< of `buf` untouched), its length, kind and whether it is still shown. `FIG_ERR_ARGUMENT` for no such index.
   integer(c_int),                intent(in)    :: index  !< Index.
   character(kind=c_char, len=*), intent(inout) :: buf    !< Text.
   integer(c_int),                intent(out)   :: length !< Text length [bytes].
   integer(c_int),                intent(out)   :: kind   !< Kind.
   integer(c_int),                intent(out)   :: shown  !< 1 while shown.
   integer(c_int)                               :: status !< Status.
   endfunction notification_get

   module recursive function notification_alpha(index, alpha) result(status)
   !< The largest vertex alpha of a notification shown in the last frame, 1 the newest (`fig_notification_alpha`); 0
   !< past the last shown.
   integer(c_int), intent(in)  :: index  !< Index.
   real(c_float),  intent(out) :: alpha  !< Alpha, in [0, 1].
   integer(c_int)              :: status !< Status: `FIG_OK`.
   endfunction notification_alpha

   module recursive function notification_rect(index, rect, found) result(status)
   !< The rectangle of a notification shown in the last frame, 1 the newest (`fig_notification_rect`); `found` 0 past
   !< the last shown.
   integer(c_int), intent(in)  :: index   !< Index.
   real(c_float),  intent(out) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out) :: found   !< 1 if shown.
   integer(c_int)              :: status  !< Status: `FIG_OK`.
   endfunction notification_rect
endinterface
endmodule figure_hub_frame
