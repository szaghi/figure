!< figure_canvas_layer, the canvas's input and drawing layer on the current path: native/figure_canvas.cpp.
module figure_canvas_layer
!< figure_canvas_layer, the canvas's input and drawing layer on the current path: native/figure_canvas.cpp.
!<
!< The seam of `figure_canvas` (`ig_canvas`, `ig_draw_*`, `ig_invisible_button`, `ig_cursor_screen_pos`) and of
!< figure_testing's `test_drawn_extent` (szaghi/figure#15 §2, G3): the same names on both paths. Here they are the
!< native layer's C++ (`fig_canvas`, `fig_draw`, `fig_cursor_screen_pos`, `fig_invisible_button`,
!< `fig_drawn_extent_layer` of figure_c_native), with the texts as Fortran strings;
!< src/paths/fortran/canvas/figure_canvas_layer.F90 implements them in Fortran over figure_core.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int, c_long_long
use figure_c_native, only : fig_canvas, fig_canvas_event, fig_cursor_screen_pos, fig_draw, fig_drawn_extent_layer, &
                            fig_invisible_button

implicit none
private
public :: cv_canvas, cv_draw, cv_cursor_screen_pos, cv_invisible_button, cv_drawn_extent_layer

contains
   recursive function cv_canvas(id, width, height, texture, ev) result(status)
   !< An area taking the three mouse buttons, owning the wheel while hovered, the texture drawn over it; its event of
   !< the frame (`fig_canvas`).
   character(len=*),       intent(in)  :: id      !< Id (not shown).
   real(c_double),         intent(in)  :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(c_double),         intent(in)  :: height  !< Height [pixels] (<= 0: the space left plus it).
   integer(c_long_long),   intent(in)  :: texture !< ImTextureID drawn over it (0: none).
   type(fig_canvas_event), intent(out) :: ev      !< Its event.
   integer(c_int)                      :: status  !< Status: FIG_OK or FIG_ERR_*.

   status = fig_canvas(id, len(id, c_int), width, height, texture, ev)
   endfunction cv_canvas

   recursive function cv_draw(kind, layer, x, y, n, rgba, thickness, radius, filled, text, texture) result(status)
   !< One drawing primitive on a layer (`fig_draw`): FIG_OK, -1 for the plot layer outside a plot.
   integer(c_int),       intent(in) :: kind      !< 1 line, 2 rect, 3 circle, 4 polyline, 5 polygon, 6 text, 7 image.
   integer(c_int),       intent(in) :: layer     !< 1 window, 2 foreground, 3 background, 4 plot.
   real(c_double),       intent(in) :: x(*)      !< Abscissae [pixels, or plot units on layer 4].
   real(c_double),       intent(in) :: y(*)      !< Ordinates [pixels, or plot units on layer 4].
   integer(c_int),       intent(in) :: n         !< Points.
   real(c_double),       intent(in) :: rgba(4)   !< Colour, RGBA in [0, 1].
   real(c_double),       intent(in) :: thickness !< Line thickness [pixels].
   real(c_double),       intent(in) :: radius    !< A circle's radius [pixels].
   integer(c_int),       intent(in) :: filled    !< 1: filled (a polyline: closed).
   character(len=*),     intent(in) :: text      !< Text (a text primitive).
   integer(c_long_long), intent(in) :: texture   !< ImTextureID (an image).
   integer(c_int)                   :: status    !< Status.

   status = fig_draw(kind, layer, x, y, n, rgba, thickness, radius, filled, text, len(text, c_int), texture)
   endfunction cv_draw

   recursive subroutine cv_cursor_screen_pos(x, y)
   !< Where the next item goes, on the screen (`fig_cursor_screen_pos`: zeros without a context).
   real(c_double), intent(out) :: x !< Abscissa [pixels].
   real(c_double), intent(out) :: y !< Ordinate [pixels].

   call fig_cursor_screen_pos(x, y)
   endsubroutine cv_cursor_screen_pos

   recursive function cv_invisible_button(id, width, height, pressed) result(status)
   !< An invisible button (`fig_invisible_button`).
   character(len=*), intent(in)  :: id      !< Id (not shown).
   real(c_double),   intent(in)  :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(c_double),   intent(in)  :: height  !< Height [pixels] (<= 0: the space left plus it).
   integer(c_int),   intent(out) :: pressed !< 1: clicked on this frame.
   integer(c_int)                :: status  !< Status.

   status = fig_invisible_button(id, len(id, c_int), width, height, pressed)
   endfunction cv_invisible_button

   recursive function cv_drawn_extent_layer(rgba, layer, rect, found, vertices) result(status)
   !< The extent and number of the vertices drawn so far in an RGBA colour on a layer (1 window, 2 foreground, 3
   !< background; `fig_drawn_extent_layer`): `rect` untouched when none is found.
   real(c_float),  intent(in)    :: rgba(4)  !< Colour, RGBA in [0, 1].
   integer(c_int), intent(in)    :: layer    !< Layer.
   real(c_float),  intent(inout) :: rect(4)  !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out)   :: found    !< 1: something was drawn in it.
   integer(c_int), intent(out)   :: vertices !< Vertices in it.
   integer(c_int)                :: status   !< Status.

   status = fig_drawn_extent_layer(rgba, layer, rect, found, vertices)
   endfunction cv_drawn_extent_layer
endmodule figure_canvas_layer
