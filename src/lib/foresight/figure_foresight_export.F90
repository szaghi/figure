!< figure_foresight_export, a captured `ip_*` plot as a foresight figure: SVG, PDF and cairolatex for a paper.
module figure_foresight_export
!< figure_foresight_export, a captured `ip_*` plot as a foresight figure: SVG, PDF and cairolatex for a paper.
!<
!< szaghi/figure#17 3.1 and 3.2: a plot captured on the frame a save asked for (figure_plot_capture's `plot_capture`:
!< its items undecimated with their resolved styles, its axes as drawn) mapped to foresight's calls, in gnuplot's terms:
!<
!< - the page is the plot's frame in pixels; the title, the axes' labels; X1, Y1, X2, Y2 as gnuplot's x, y, x2, y2,
!<   each with the range shown on that frame (an inverted axis as a reversed range), log10 and time scales; the grid;
!<   the legend's place;
!< - lines (`lines`, `linespoints` with a marker, a `filledcurves` to 0 under them when shaded; segments and loops as
!<   their points), scatters (`points`), stairs (`steps`, `fsteps` pre-step, `fillsteps` when shaded), stems
!<   (`impulses`, or `vectors` without heads from a base other than 0, and their markers), shaded areas
!<   (`filledcurves` between the curves), bars of every kind (`boxxyerror` rectangles: vertical, horizontal, stacked,
!<   the histograms' bars), error bars (`yerrorbars`, `xerrorbars`), infinite lines (lines across the axis's range),
!<   pie charts (`circles` wedges), bubbles (`circles`), texts and annotations (labels), heatmaps, 2-D histograms and
!<   field images (`image` with the colormap as the palette, the scale as the color range, log10 when logarithmic);
!< - FIGURE's markers as gnuplot's point types, the marker radius as the point size, colours as `#rrggbb` (a fill's
!<   alpha as a transparent solid fill).
!<
!< What has no equivalent is not dropped silently: `foresight_capture_figure` lists it (`unmapped`: one line per item or
!< setting, with the reason), and the save returns that list as its message: digital signals (a band in pixels),
!< images (a texture's pixels), items on X3 or Y3, symmetric log axes (drawn linear), a second heatmap's colormap (one
!< palette a panel: the first's), tags. docs/guide/foresight.md's mapping table is the reference.
!<
!< The module names FIGURE's capture and foresight's `figure_object`; `figure` does not re-export it (#17 D6): figure_app
!< uses it from its submodule, so a program's `use figure` reads no foresight module file.
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_plot_capture, only : plot_capture
use foresight_figure, only : figure_object

implicit none
private
public :: foresight_capture_figure, foresight_capture_save

interface
   module subroutine foresight_capture_figure(cap, fig, unmapped)
   !< The capture as a foresight figure; `unmapped` lists what has no equivalent ('' none), a line each.
   type(plot_capture),            intent(in)    :: cap      !< The capture.
   type(figure_object),           intent(inout) :: fig      !< Figure.
   character(len=:), allocatable, intent(out)   :: unmapped !< What was not saved, and why.
   endsubroutine foresight_capture_figure

   module subroutine foresight_capture_save(cap, file, width, height, theme, status, message)
   !< The capture saved to `file` (`.svg`, `.pdf`, `.tex` cairolatex with its `.pdf`, `.html`), `width` x `height`
   !< pixels (0: the plot's frame), foresight's `theme` ('' its default): status 0 with `message` the unmapped list
   !< ('' none), or not 0 with the reason (the file cannot be written, its extension unknown). figure_plot_capture's
   !< writer (`capture_writer`).
   type(plot_capture),            intent(in)  :: cap     !< The capture.
   character(len=*),              intent(in)  :: file    !< File.
   real(real64),                  intent(in)  :: width   !< Page width [pixels] (0: the plot's).
   real(real64),                  intent(in)  :: height  !< Page height [pixels] (0: the plot's).
   character(len=*),              intent(in)  :: theme   !< Theme.
   integer(int32),                intent(out) :: status  !< Status.
   character(len=:), allocatable, intent(out) :: message !< Unmapped list, or the reason of a failure.
   endsubroutine foresight_capture_save
endinterface
endmodule figure_foresight_export
