!< figure_plot_style_editor, the style editor's ImPlot section on the Fortran path: the plots' style store edited live.
module figure_plot_style_editor
!< figure_plot_style_editor, the style editor's ImPlot section on the Fortran path: the plots' style store edited live.
!<
!< szaghi/figure#15 G2 (option A: the style editor's ImPlot section, a small Fortran widget). What `ig_show_style_editor`
!< draws under its "ImPlot" header on this path (the native layer calls `pse_draw` through figure_plot_hooks'
!< `fig_plot_style_hooks`), in place of ImPlot's `ShowStyleEditor`: its "Variables" tab, the same sliders (labels,
!< ranges, formats), then its "Colors" tab's list, each colour with its "Auto" button (an automatic colour, derived from
!< Dear ImGui's, is shown resolved and becomes explicit when edited; an explicit one goes back to automatic) and its
!< colour editor. Not ported: ImPlot's reference style (Save Ref, Revert Ref), its style selector, the export, the
!< filter and the alpha preview modes of the colours, and the colormaps tab (the style's line colours are FIGURE's
!< themes'). The edits are made in figure_plot_style's store, as ImPlot's editor makes them in ImPlot's style.
use, intrinsic :: iso_fortran_env, only : int32, real32, real64

implicit none
private
public :: pse_draw

integer(int32),    parameter :: NSLIDER = 20_int32 !< Sliders.

interface
   module subroutine pse_draw()
   !< The editor's widgets, in the current window (the style editor's, under its "ImPlot" header).
   endsubroutine pse_draw
endinterface
endmodule figure_plot_style_editor
