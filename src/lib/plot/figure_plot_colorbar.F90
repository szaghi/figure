!< figure_plot_colorbar, the plot frame's colour-scale legend: FIGURE's `ip_colormap_legend` drawn in Fortran.
module figure_plot_colorbar
!< figure_plot_colorbar, the plot frame's colour-scale legend: FIGURE's `ip_colormap_legend` drawn in Fortran.
!<
!< szaghi/figure#15 P10 (what P10-P12 left, night 2026-11-23 step 07). `pf_colormap_legend` and
!< `pf_colormap_legend_edit` draw what FIGURE's `fig_colormap_legend` (native/figure_colormap.cpp) draws for
!< `ip_colormap_legend` and `ip_colormap_legend_edit`, a Dear ImGui item of its own (not ImPlot's): a bar coloured by a
!< colormap of the frame's registry (figure_plot_colormaps) from vmin to vmax, its ticks and their values beside it.
!<
!< - The ticks: with `levels`, the bands' edges equally spaced in the scale, labelled with the precision they need
!<   (`parse_band_format`, `edge_label`: the format's precision raised until `strtod` of the label is the edge, up to
!<   6 decimals for f, 7 significant digits for e and g); without, round values (1, 2, 2.5 or 5 times a power of ten)
!<   about every 40 pixels (100 horizontal) on a linear scale, the decades on a log one, 0 and the signed decades on a
!<   symlog one (2 and 5 times them with fewer than two; round values with fewer still), thinned to the room their
!<   labels need (0 first, then the decades from the largest magnitude, then the others).
!< - The layout: the item's size (positive given, negative the room left, 0 the default), the bar `GetFrameHeight`
!<   thick on whole pixels with half a label's room at each end, the bands on whole pixels, a continuous bar as 64
!<   strips of two colours (`AddRectFilledMultiColor`), the border, the tick marks (4 pixels) and labels.
!< - `pf_colormap_legend_edit`: dragged along the bar the range moves with the pointer, the wheel zooms it about the
!<   value under the pointer (10% a step), in the scale's space; the wheel is the item's while hovered or held
!<   (`SetItemKeyOwner`).
!<
!< The labels are `snprintf` into 64 bytes (figure_plot_format: glibc's output, a format without conversion printed as
!< text); the C library's `log10`, `pow`, `asinh`, `sinh` as the native code calls them; float and double as there;
!< the ticks in module arrays grown once, the labels in fixed buffers: no allocation per frame (ADR 0001).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real32, real64
use figure_plot_format, only : plot_format, fmt_parse, fmt_real, fmt_text

implicit none
private
public :: pf_colormap_legend, pf_colormap_legend_edit
! public, as their copies in other modules are not: the submodule calls them, and gfortran 11 to 15.2 give a private
! procedure of a module a local symbol, which a submodule compiled apart cannot link to (szaghi/figure#19 G5)
public :: finite_value_r32, finite_value_r64



interface finite_value
   !< Whether a value is finite (figure_finite.inc).
   module procedure finite_value_r32, finite_value_r64
endinterface finite_value

interface
   module subroutine pf_colormap_legend(id, colormap, vmin, vmax, levels, horizontal, width, height, label_format, scale)
   !< A colour-scale legend (`ip_colormap_legend`): a bar coloured by `colormap` (an id of figure_plot_colormaps) from
   !< `vmin` to `vmax` (bottom to top, or left to right with `horizontal`), its ticks and values on its right (below);
   !< `levels` bands (2-256) or continuous; `scale` 'linear' (default), 'log', 'symlog'; `width`, `height` [pixels]
   !< (positive given, negative the room left, absent 0: the default); `label_format` a printf format of one real or a
   !< text ('' or absent: "%g"). An item of the current window. Usage errors (a colormap not registered, ends equal or
   !< not finite, levels out of range, ends not above 0 on 'log', an unknown scale) error-stop.
   character(len=*), intent(in)           :: id           !< Widget id, unique in the window (not shown).
   integer(int32),   intent(in)           :: colormap     !< Colormap.
   real(real64),     intent(in)           :: vmin         !< Value at the bottom (left).
   real(real64),     intent(in)           :: vmax         !< Value at the top (right).
   integer(int32),   intent(in), optional :: levels       !< Bands.
   logical,          intent(in), optional :: horizontal   !< Horizontal.
   real(real64),     intent(in), optional :: width        !< Width [pixels].
   real(real64),     intent(in), optional :: height       !< Height [pixels].
   character(len=*), intent(in), optional :: label_format !< printf format of one real, or a text.
   character(len=*), intent(in), optional :: scale        !< 'linear', 'log', 'symlog'.
   endsubroutine pf_colormap_legend

   module function pf_colormap_legend_edit(id, colormap, vmin, vmax, levels, horizontal, width, height, label_format, scale) &
      result(changed)
   !< `pf_colormap_legend` whose range the user changes (`ip_colormap_legend_edit`): dragged along the bar it moves
   !< with the pointer, the wheel zooms it about the value under the pointer (10% a step), in the scale's space;
   !< `vmin`, `vmax` updated in place, true on the frame they changed.
   character(len=*), intent(in)           :: id           !< Widget id, unique in the window (not shown).
   integer(int32),   intent(in)           :: colormap     !< Colormap.
   real(real64),     intent(inout)        :: vmin         !< Value at the bottom (left).
   real(real64),     intent(inout)        :: vmax         !< Value at the top (right).
   integer(int32),   intent(in), optional :: levels       !< Bands.
   logical,          intent(in), optional :: horizontal   !< Horizontal.
   real(real64),     intent(in), optional :: width        !< Width [pixels].
   real(real64),     intent(in), optional :: height       !< Height [pixels].
   character(len=*), intent(in), optional :: label_format !< printf format of one real, or a text.
   character(len=*), intent(in), optional :: scale        !< 'linear', 'log', 'symlog'.
   logical                                :: changed      !< The range changed on this frame.
   endfunction pf_colormap_legend_edit
endinterface

contains
#include "figure_finite.inc"
endmodule figure_plot_colorbar
