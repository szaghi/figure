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
!< A page that has not changed is drawn from a picture of it (szaghi/figure#17 2.6, D8): on the first frame after its
!< layout with no change, the page kept is drawn once on the CPU (figure_render_cpu, as headless pictures are) into a
!< texture of the area's size, and each frame after draws that texture, one quad, whatever the points the page holds;
!< the picture is drawn again after the next layout (a resize, a change, a zoom, a re-run) or when the area moves by a
!< fraction of a pixel. A page whose background is not an opaque fill over the whole page, or that holds images, is
!< drawn from its tape every frame, as `view%as_picture = .false.` asks; the pictures are counted in `pictures`, the
!< last one's time in `picture_seconds`.
!<
!< Interaction (szaghi/figure#17 2.1), on each 2-D panel of the figure (a multiplot's included), as foresight's HTML
!< page has it: the wheel zooms about the pointer (ZOOM_STEP a step, away from the user: in), a drag with the left
!< button pans, a drag with the right button draws a box whose ranges the panel takes, a double click restores the
!< ranges the figure had, and the data coordinates under the pointer are shown at the plot area's top left. Each change
!< sets the panel's ranges (foresight's plot ranges, as `plot [a:b]`: over the figure's own) and lays the figure out
!< again, with foresight's tick rules. Linear and logarithmic axes, reversed ones, and the second axes (x2, y2) with
!< the first. `view%interactive = .false.` (or `ig_foresight(..., interactive=.false.)`) leaves the figure as drawn.
!<
!< A 3-D panel (`splot`, szaghi/figure#17 2.3) turns with the mouse as gnuplot's does (its mouse.c): a drag with the
!< left button of (dx, dy) pixels sets `set view` to rot_x + 180 dy / H and rot_z + 360 dx / W from the angles at the
!< press (W x H the area; rounded to whole degrees, rot_x within 0 to 180, rot_z modulo 360); the wheel scales the view
!< (ZOOM_STEP a step: away from the user, larger); a double click restores the figure's view.
!<
!< A gnuplot script in a window (szaghi/figure#17 2.2), as `foresight --watch` follows it: `view%script(file)` runs it
!< by foresight's interpreter, `view%show(label, ...)` draws its figure and, every `period` seconds (1 by default),
!< runs it again when the script or a data file it read changed (their size or content: foresight's fingerprints), the
!< figure laid out then and only then. A zoom made with the mouse is kept (`view%follow('keep')`, the default), or
!< follows the data (`view%follow('follow')`: the x range keeps its width and ends at the largest abscissa of the
!< panel's series, the newest row of a log). The script runs as foresight runs it: terminal `unknown` (nothing written)
!< unless it sets its own, what its `set output` names is written.
!<
!< The size: absent, the figure's page (`fig%width` x `fig%height` pixels, `set terminal ... size`), drawn as foresight
!< saves it; given, `ig_canvas`'s rule (a size <= 0 is the space left plus it) and the page laid out at that size, as
!< gnuplot's window terminals lay a plot out at the window's. The area is one item (a canvas: `ig_last_item`,
!< `ig_same_line` apply). Main thread, inside a frame and a window.
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_canvas, only : canvas_event_object
use figure_foresight_device, only : foresight_device
use figure_texture, only : texture_object
use foresight_figure, only : figure_object
use foresight_script, only : script_object
use penf, only : I8P

implicit none
private
public :: foresight_view, ig_foresight

real(real64), parameter :: ZOOM_STEP = 0.8_real64 !< A wheel step away from the user multiplies the ranges by this.

type :: axis_home
   !< An axis's ranges as the figure had them, before the view changed them: foresight's user and plot ends.
   logical      :: min_fixed = .false.      !< User start set.
   logical      :: max_fixed = .false.      !< User end set.
   real(real64) :: min_user = 0.0_real64    !< User start.
   real(real64) :: max_user = 0.0_real64    !< User end.
   logical      :: plot_min_fixed = .false. !< Plot start set.
   logical      :: plot_max_fixed = .false. !< Plot end set.
   real(real64) :: plot_min = 0.0_real64    !< Plot start.
   real(real64) :: plot_max = 0.0_real64    !< Plot end.
endtype axis_home

type :: foresight_view
   !< A foresight figure's place in a window: its device, what the page drew (kept on the device's tape) and the size it
   !< was laid out at.
   type(foresight_device)    :: device                     !< The device, its tape the last page.
   logical                   :: valid = .false.            !< The tape is the figure's page at `laid`.
   real(real64)              :: laid(2) = -1.0_real64      !< The page's size at the last rendering [pixels].
   integer(int32)            :: renders = 0_int32          !< Renderings (layouts) so far.
   real(real64)              :: render_seconds = 0.0_real64 !< The last rendering's time [s].
   type(canvas_event_object) :: event                      !< The area's event on the last frame it was drawn.
   logical                   :: interactive = .true.       !< Zoom, pan, box, reset and the coordinates readout.
   logical                   :: zoomed = .false.           !< Some ranges are the view's (`homes` saved).
   type(axis_home), allocatable :: homes(:,:)              !< The figure's own ranges (x, y, x2, y2; panel).
   integer(int32)            :: drag_panel = 0_int32       !< The panel a left drag pans (0: none).
   integer(int32)            :: box_panel = 0_int32        !< The panel a right drag boxes (0: none).
   real(real64)              :: box_from(2) = 0.0_real64   !< Where the box started [area pixels].
   type(script_object), allocatable :: interp              !< The script's interpreter (`script`), its figure shown.
   character(len=:), allocatable :: script_file            !< The script (`script`).
   integer(I8P), allocatable :: prints(:,:)                !< Fingerprints of the script and its data files.
   real(real64)              :: period = 1.0_real64        !< Seconds between two looks at the script's files.
   real(real64)              :: polled = -1.0_real64       !< When they were looked at last [figure_time, s].
   character(len=6)          :: following = 'keep'         !< A zoom across runs: `keep` or `follow`.
   integer(int32)            :: runs = 0_int32             !< Runs of the script so far.
   integer(int32)            :: turn_panel = 0_int32       !< The 3-D panel a left drag turns (0: none).
   real(real64)              :: turn_from(2) = 0.0_real64  !< Its rot_x and rot_z at the press [deg].
   logical                   :: turned = .false.           !< Some 3-D views are the view's (`views` saved).
   real(real64), allocatable :: views(:,:)                 !< The figure's 3-D views: rot_x, rot_z, scale; panel.
   logical                   :: as_picture = .true.        !< An unchanged page drawn from a picture of it (#17 2.6).
   integer(int32)            :: pictures = 0_int32         !< Pictures of the page drawn so far.
   real(real64)              :: picture_seconds = 0.0_real64 !< The last picture's time [s].
   type(texture_object)      :: picture                    !< The picture of the page kept.
   logical                   :: picture_valid = .false.    !< `picture` is the page on the tape ...
   real(real64)              :: picture_frac(2) = 0.0_real64 !< ... drawn with the area at this fraction of a pixel.
   contains
      procedure, pass(self) :: draw => fv_draw             !< Draw the figure in the current window.
      procedure, pass(self) :: invalidate => fv_invalidate !< Lay the figure out again on its next draw.
      procedure, pass(self) :: release => fv_release       !< Free what the view holds.
      procedure, pass(self) :: script => fv_script         !< Run a gnuplot script, its figure the view's.
      procedure, pass(self) :: follow => fv_follow         !< A zoom across the script's runs: kept or following.
      procedure, pass(self) :: show => fv_show             !< Draw the script's figure, run again when its files change.
endtype foresight_view

interface
   module subroutine fv_draw(self, label, fig, width, height, changed, interactive, stat)
   !< The figure `fig` in an area of the current window (`ig_canvas` under `label`): laid out and drawn when the view
   !< has nothing for it at that size, when `changed` is true or after `invalidate`, else the page kept drawn again (no
   !< layout). `width` and `height` absent: the figure's page size; given: `ig_canvas`'s sizes, the page laid out at the
   !< area's size. The mouse over a 2-D panel zooms, pans, boxes and resets it (the module's notes) unless
   !< `interactive` (or the view's `interactive`) is false. A failure of foresight's (its message in
   !< `figure_last_error`) or of the area: `FIG_ERR_FAILED` or the canvas's status in `stat` (`error stop` without it),
   !< nothing drawn.
   class(foresight_view), intent(inout)         :: self    !< View.
   character(len=*),      intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object),   intent(inout)         :: fig     !< The figure.
   real(real64),          intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),          intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,               intent(in),  optional :: changed !< The figure changed since the last frame.
   logical,               intent(in),  optional :: interactive !< Zoom, pan and readout (default the view's).
   integer(int32),        intent(out), optional :: stat    !< Status.
   endsubroutine fv_draw

   module subroutine fv_invalidate(self)
   !< Lay the figure out again on the next `draw`.
   class(foresight_view), intent(inout) :: self !< View.
   endsubroutine fv_invalidate

   module subroutine fv_release(self)
   !< Free the view's textures (its picture's too) and what its page drew, and forget its zoom; the next `draw` lays the
   !< figure out again.
   class(foresight_view), intent(inout) :: self !< View.
   endsubroutine fv_release

   module subroutine fv_script(self, file, stat)
   !< Run the gnuplot script `file` by foresight's interpreter, in the current directory: its figure is the one
   !< `show` draws, run again when the script or a data file it read changes. A script that fails: its message in
   !< `figure_last_error`, `FIG_ERR_FAILED` in `stat` (`error stop` without it).
   class(foresight_view), intent(inout)         :: self !< View.
   character(len=*),      intent(in)            :: file !< The script.
   integer(int32),        intent(out), optional :: stat !< Status.
   endsubroutine fv_script

   module subroutine fv_follow(self, mode, stat)
   !< What a zoom made with the mouse does when the script runs again: `'keep'` its ranges (the default), `'follow'` the
   !< data (the x range ending at the largest abscissa, its width kept). Another word: `FIG_ERR_ARGUMENT`.
   class(foresight_view), intent(inout)         :: self !< View.
   character(len=*),      intent(in)            :: mode !< `'keep'` or `'follow'`.
   integer(int32),        intent(out), optional :: stat !< Status.
   endsubroutine fv_follow

   module subroutine fv_show(self, label, width, height, interactive, stat)
   !< The script's figure (`script`) in an area of the current window, as `draw` draws a figure: every `period` seconds
   !< the script's files are looked at, and the script runs again when one changed (the zoom then kept or following,
   !< `follow`), the figure laid out again. No script run: `FIG_ERR_STATE`.
   class(foresight_view), intent(inout)         :: self        !< View.
   character(len=*),      intent(in)            :: label       !< The area's id (unique in the window, not shown).
   real(real64),          intent(in),  optional :: width       !< Width [pixels] (<= 0: the space left plus it).
   real(real64),          intent(in),  optional :: height      !< Height [pixels] (<= 0: the space left plus it).
   logical,               intent(in),  optional :: interactive !< Zoom, pan and readout (default the view's).
   integer(int32),        intent(out), optional :: stat        !< Status.
   endsubroutine fv_show

   module subroutine ig_foresight(label, fig, width, height, changed, interactive, stat)
   !< The figure `fig` in an area of the current window, its view kept by FIGURE under `label` (the window's id stack
   !< applies, as for an item): `foresight_view%draw` on that view. Main thread, inside a frame and a window.
   character(len=*),    intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object), intent(inout)         :: fig     !< The figure.
   real(real64),        intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),        intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,             intent(in),  optional :: changed !< The figure changed since the last frame.
   logical,             intent(in),  optional :: interactive !< Zoom, pan and readout (default true).
   integer(int32),      intent(out), optional :: stat    !< Status.
   endsubroutine ig_foresight

endinterface
endmodule figure_foresight
