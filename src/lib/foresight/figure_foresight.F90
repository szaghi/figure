!< figure_foresight, foresight's figures in FIGURE's windows: the widget `ig_foresight` and the view `foresight_view`.
module figure_foresight
!< figure_foresight, foresight's figures in FIGURE's windows: the widget `ig_foresight` and the view `foresight_view`.
!<
!< A foresight figure (`figure_object`: gnuplot's semantics, the page foresight writes as SVG, PDF or cairolatex) drawn
!< in the space a window gives it, in every mode FIGURE renders (window, headless, remote: draw lists), by foresight's
!< own layout on FIGURE's device (figure_foresight_device). Laying a page out costs far more than drawing it, so the
!< view keeps what the page drew (the device's tape) and draws that again on the next frames; the figure is laid out
!< again only when the space it is given changes size, when the program says the figure changed (`changed`), or after
!< `invalidate`. szaghi/figure#17 D3 (both calls, the widget over the view) and D6: this module is not re-exported by
!< `figure`, so that a program that does not draw foresight figures does not read foresight's module files; one that
!< does adds `use figure_foresight, only : ig_foresight, foresight_view`.
!<
!< - `ig_foresight(label, fig [, width] [, height] [, changed] [, stat])`: the short form, one figure in one place, its
!<   view kept by FIGURE under the label (unique in the window, as an item's).
!< - `view%draw(label, fig, ...)`: the same with a view the program keeps (its own cache, the renderings counted in
!<   `renders`, the last one's time in `render_seconds`), `view%invalidate()`, `view%release()`.
!<
!< The size: absent, the figure's page (`fig%width` x `fig%height` pixels, `set terminal ... size`), drawn as foresight
!< saves it; given, `ig_canvas`'s rule (a size <= 0 is the space left plus it) and the page laid out at that size, as
!< gnuplot's window terminals lay a plot out at the window's. The area is one item (a canvas: `ig_last_item`,
!< `ig_same_line` apply). Main thread, inside a frame and a window.
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_canvas, only : canvas_event_object
use figure_foresight_device, only : foresight_device
use foresight_figure, only : figure_object

implicit none
private
public :: foresight_view, ig_foresight

type :: foresight_view
   !< A foresight figure's place in a window: its device, what the page drew (kept on the device's tape) and the size it
   !< was laid out at.
   type(foresight_device)    :: device                     !< The device, its tape the last page.
   logical                   :: valid = .false.            !< The tape is the figure's page at `laid`.
   real(real64)              :: laid(2) = -1.0_real64      !< The page's size at the last rendering [pixels].
   integer(int32)            :: renders = 0_int32          !< Renderings (layouts) so far.
   real(real64)              :: render_seconds = 0.0_real64 !< The last rendering's time [s].
   type(canvas_event_object) :: event                      !< The area's event on the last frame it was drawn.
   contains
      procedure, pass(self) :: draw => fv_draw             !< Draw the figure in the current window.
      procedure, pass(self) :: invalidate => fv_invalidate !< Lay the figure out again on its next draw.
      procedure, pass(self) :: release => fv_release       !< Free what the view holds.
endtype foresight_view

interface
   module subroutine fv_draw(self, label, fig, width, height, changed, stat)
   !< The figure `fig` in an area of the current window (`ig_canvas` under `label`): laid out and drawn when the view
   !< has nothing for it at that size, when `changed` is true or after `invalidate`, else the page kept drawn again (no
   !< layout). `width` and `height` absent: the figure's page size; given: `ig_canvas`'s sizes, the page laid out at the
   !< area's size. A failure of foresight's (its message in `figure_last_error`) or of the area: `FIG_ERR_FAILED` or the
   !< canvas's status in `stat` (`error stop` without it), nothing drawn.
   class(foresight_view), intent(inout)         :: self    !< View.
   character(len=*),      intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object),   intent(inout)         :: fig     !< The figure.
   real(real64),          intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),          intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,               intent(in),  optional :: changed !< The figure changed since the last frame.
   integer(int32),        intent(out), optional :: stat    !< Status.
   endsubroutine fv_draw

   module subroutine fv_invalidate(self)
   !< Lay the figure out again on the next `draw`.
   class(foresight_view), intent(inout) :: self !< View.
   endsubroutine fv_invalidate

   module subroutine fv_release(self)
   !< Free the view's textures and what its page drew; the next `draw` lays the figure out again.
   class(foresight_view), intent(inout) :: self !< View.
   endsubroutine fv_release

   module subroutine ig_foresight(label, fig, width, height, changed, stat)
   !< The figure `fig` in an area of the current window, its view kept by FIGURE under `label` (the window's id stack
   !< applies, as for an item): `foresight_view%draw` on that view. Main thread, inside a frame and a window.
   character(len=*),    intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object), intent(inout)         :: fig     !< The figure.
   real(real64),        intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),        intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,             intent(in),  optional :: changed !< The figure changed since the last frame.
   integer(int32),      intent(out), optional :: stat    !< Status.
   endsubroutine ig_foresight
endinterface
endmodule figure_foresight
