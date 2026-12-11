!< figure_hub_frame, the window frame's content on the current path: the native layer's C++ (`fig_frame_*`, `fig_notify`).
module figure_hub_frame
!< figure_hub_frame, the window frame's content on the current path: the native layer's C++ (`fig_frame_*`, `fig_notify`).
!<
!< The seam of the frame's content (szaghi/figure#15 G3, the hub map's H4): the same names on both paths. Here they are
!< native/figure_native.cpp's: the window's icon (`fig_set_icon_rgba`, `fig_set_icon_glyph`), the title bar of
!< `decorations='figure'` as the tests query it (`fig_frame_hit`, `fig_frame_rect`, `fig_frame_state`) and the
!< notifications (`fig_notify`, `fig_notification_count`, `fig_notification_get`, `fig_notification_alpha`,
!< `fig_notification_rect`). src/paths/fortran/hub/figure_hub_frame.F90 keeps the bar and the notifications in Fortran
!< and draws them through figure_core_frame.
!<
!< Every procedure returns the hub's status (`FIG_OK` or `FIG_ERR_*`, the message in the thread's last error).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_ptr
use figure_c_native, only : fig_frame_hit, fig_frame_rect, fig_frame_state, fig_notification_alpha, &
                            fig_notification_count, fig_notification_get, fig_notification_rect, fig_notify, &
                            fig_set_icon_glyph, fig_set_icon_rgba

implicit none
private
public :: frame_set_icon_rgba, frame_set_icon_glyph, frame_hit, frame_rect, frame_state
public :: notify, notification_count, notification_get, notification_alpha, notification_rect

contains
   ! ---- the window's icon --------------------------------------------------------------------------------------------
   recursive function frame_set_icon_rgba(rgba, width, height) result(status)
   !< The window's icon from RGBA pixels, rows from the top (window mode, and a window's program captured headless:
   !< the title bar's icon). Statuses: `FIG_ERR_STATE` without a window, `FIG_ERR_ARGUMENT` outside 1 to 1024 pixels a
   !< side, `FIG_ERR_FAILED` where the system has no window icons.
   type(c_ptr),    intent(in) :: rgba   !< Pixels, 4 bytes each (read during the call only).
   integer(c_int), intent(in) :: width  !< Width [pixels].
   integer(c_int), intent(in) :: height !< Height [pixels].
   integer(c_int)             :: status !< Status.

   status = fig_set_icon_rgba(rgba, width, height)
   endfunction frame_set_icon_rgba

   recursive function frame_set_icon_glyph(icon) result(status)
   !< The window's icon from one `ICON_*` glyph (window mode, and a window's program captured headless: the title bar's
   !< icon). Statuses: `FIG_ERR_STATE` without a window, `FIG_ERR_ARGUMENT` for anything but one icon's code point,
   !< `FIG_ERR_FAILED` where the system has no window icons.
   character(len=*), intent(in) :: icon   !< UTF-8 glyph.
   integer(c_int)               :: status !< Status.

   status = fig_set_icon_glyph(icon, len(icon, c_int))
   endfunction frame_set_icon_glyph

   ! ---- the title bar's queries --------------------------------------------------------------------------------------
   recursive function frame_hit(x, y, hit) result(status)
   !< The hit-test class of (x, y) from the last frame's bar (0 client, 1 drag, 2 to 9 the resize edges and corners:
   !< SDL_HitTestResult); client everywhere without the bar.
   real(c_float),  intent(in)  :: x      !< Abscissa [pixels].
   real(c_float),  intent(in)  :: y      !< Ordinate [pixels].
   integer(c_int), intent(out) :: hit    !< Class.
   integer(c_int)              :: status !< Status: `FIG_OK`.

   status = fig_frame_hit(x, y, hit)
   endfunction frame_hit

   recursive function frame_rect(part, rect, found) result(status)
   !< A part of the last frame's bar (0 bar, 1 icon, 2 menus, 3 title, 4 minimize, 5 maximize, 6 close): x0, y0, x1, y1
   !< [pixels]; `found` 0 when not drawn. `FIG_ERR_ARGUMENT` for an unknown part.
   integer(c_int), intent(in)  :: part    !< Part.
   real(c_float),  intent(out) :: rect(4) !< Rectangle.
   integer(c_int), intent(out) :: found   !< 1 if drawn.
   integer(c_int)              :: status  !< Status.

   status = fig_frame_rect(part, rect, found)
   endfunction frame_rect

   recursive function frame_state(minimized, maximized) result(status)
   !< The window minimized, maximized: the system's in window mode, as the bar's buttons recorded them otherwise.
   !< `FIG_ERR_STATE` before init.
   integer(c_int), intent(out) :: minimized !< 1 if minimized.
   integer(c_int), intent(out) :: maximized !< 1 if maximized.
   integer(c_int)              :: status    !< Status.

   status = fig_frame_state(minimized, maximized)
   endfunction frame_state

   ! ---- notifications ------------------------------------------------------------------------------------------------
   recursive function notify(text, kind, icon, seconds) result(status)
   !< A notification kept (the last 100) and drawn from the next frame: `kind` 0 info, 1 success, 2 warning, 3 error,
   !< with its icon, for `seconds` (<= 0: until clicked). `FIG_ERR_STATE` before init or from a task,
   !< `FIG_ERR_ARGUMENT` for an unknown kind.
   character(len=*), intent(in) :: text    !< Text (UTF-8).
   integer(c_int),   intent(in) :: kind    !< Kind.
   character(len=*), intent(in) :: icon    !< Icon glyph (UTF-8).
   real(c_double),   intent(in) :: seconds !< Time shown [s].
   integer(c_int)               :: status  !< Status.

   status = fig_notify(text, len(text, c_int), kind, icon, len(icon, c_int), seconds)
   endfunction notify

   recursive function notification_count(count) result(status)
   !< The notifications kept.
   integer(c_int), intent(out) :: count  !< Kept (at most 100).
   integer(c_int)              :: status !< Status: `FIG_OK`.

   status = fig_notification_count(count)
   endfunction notification_count

   recursive function notification_get(index, buf, length, kind, shown) result(status)
   !< A kept notification, 1 the oldest: its text's first `len(buf)` bytes in `buf` (the rest of `buf` untouched), its
   !< length, kind and whether it is still shown. `FIG_ERR_ARGUMENT` for no such index.
   integer(c_int),                intent(in)    :: index  !< Index.
   character(kind=c_char, len=*), intent(inout) :: buf    !< Text.
   integer(c_int),                intent(out)   :: length !< Text length [bytes].
   integer(c_int),                intent(out)   :: kind   !< Kind.
   integer(c_int),                intent(out)   :: shown  !< 1 while shown.
   integer(c_int)                               :: status !< Status.

   status = fig_notification_get(index, buf, len(buf, c_int), length, kind, shown)
   endfunction notification_get

   recursive function notification_alpha(index, alpha) result(status)
   !< The largest vertex alpha of a notification shown in the last frame, 1 the newest; 0 past the last shown.
   integer(c_int), intent(in)  :: index  !< Index.
   real(c_float),  intent(out) :: alpha  !< Alpha, in [0, 1].
   integer(c_int)              :: status !< Status: `FIG_OK`.

   status = fig_notification_alpha(index, alpha)
   endfunction notification_alpha

   recursive function notification_rect(index, rect, found) result(status)
   !< The rectangle of a notification shown in the last frame, 1 the newest; `found` 0 past the last shown.
   integer(c_int), intent(in)  :: index   !< Index.
   real(c_float),  intent(out) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out) :: found   !< 1 if shown.
   integer(c_int)              :: status  !< Status: `FIG_OK`.

   status = fig_notification_rect(index, rect, found)
   endfunction notification_rect
endmodule figure_hub_frame
