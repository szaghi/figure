!< figure_plot_spec, an item's style and the plots' counters: the types that figure_implot's interface needs.
module figure_plot_spec
!< figure_plot_spec, an item's style and the plots' counters: the types that figure_implot's interface needs.
!<
!< Out of figure_plot_items, so that a module whose interface names an item's style (figure_implot's
!< `plot_spec_object`) or the counters does not read figure_plot_items' module file and all those it uses (nvfortran
!< reads every module a module uses, its private uses too: szaghi/figure#18). figure_plot_items re-exports them.
use, intrinsic :: iso_fortran_env, only : int32, int64, real32

implicit none
private
public :: AUTO_ALPHA, PF_MARKER_NONE, plot_item_spec
public :: plot_cache_builds, plot_cache_hits, plot_decimated, plot_kept

integer(int32), parameter :: PF_MARKER_NONE = -2_int32      !< ImPlotMarker_None.
real(real32),   parameter :: AUTO_ALPHA = -1.0_real32       !< IMPLOT_AUTO_COL's alpha: an automatic colour.

type :: plot_item_spec
   !< An item's style (`ImPlotSpec`, the fields FIGURE's `ip_spec` sets): ImPlot's defaults; colours RGBA as floats, an
   !< automatic one with alpha -1 (`IMPLOT_AUTO_COL`). Build it with `pf_spec`.
   real(real32)   :: line_color(4) = [0.0_real32, 0.0_real32, 0.0_real32, AUTO_ALPHA]        !< LineColor.
   real(real32)   :: line_weight = 1.0_real32                                                 !< LineWeight [pixels].
   real(real32)   :: fill_color(4) = [0.0_real32, 0.0_real32, 0.0_real32, AUTO_ALPHA]        !< FillColor.
   real(real32)   :: fill_alpha = 1.0_real32                                                  !< FillAlpha.
   integer(int32) :: marker = PF_MARKER_NONE                                                  !< Marker.
   real(real32)   :: marker_size = 4.0_real32                                                 !< MarkerSize [pixels].
   real(real32)   :: marker_line_color(4) = [0.0_real32, 0.0_real32, 0.0_real32, AUTO_ALPHA] !< MarkerLineColor.
   real(real32)   :: marker_fill_color(4) = [0.0_real32, 0.0_real32, 0.0_real32, AUTO_ALPHA] !< MarkerFillColor.
   real(real32)   :: size = 4.0_real32                                                        !< Size [pixels].
   integer(int32) :: flags = 0_int32                                                          !< Flags.
endtype plot_item_spec

integer(int64)              :: plot_cache_builds = 0_int64 !< Caches built (tests: figure_implot's, as the Dear ImGui build's).
integer(int64)              :: plot_cache_hits = 0_int64   !< Caches reused (tests).
integer(int64)              :: plot_decimated = 0_int64    !< Items decimated so far (tests: figure_implot's, as the
                                                           !< Dear ImGui build's `plot_decimated`).
integer(int64)              :: plot_kept = 0_int64         !< Points the last decimated item kept (tests).
endmodule figure_plot_spec
