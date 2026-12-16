!< figure_im_types, the layout types FIGURE shares with C: 2-D and 4-D vectors, rectangles, texture references, plot points.
module figure_im_types
!< figure_im_types, the layout types FIGURE shares with C: 2-D and 4-D vectors, rectangles, texture references, plot points.
!<
!< Each type is `bind(C)` with the binary layout of the C struct named in its comment (Dear ImGui's `ImVec2`, `ImVec4`,
!< `ImTextureRef`, `ImRect`; ImPlot's `ImPlotPoint`, `ImPlotRange`, `ImPlotRect`), zero-initialized: the core, the
!< plots and the tests pass them as plain values. figure_cimgui and figure_cimplot re-export them for the Dear ImGui
!< build, and scripts/gen_bindings.py checks each against the C metadata; the layouts must not change.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_long_long, c_null_ptr, c_ptr

implicit none
private
public :: im_vec2, im_vec4, im_texture_ref, im_rect, im_plot_point, im_plot_range, im_plot_rect

type, bind(C) :: im_vec2
   !< ImVec2_c: a 2D vector of floats, passed by value.
   real(c_float) :: x = 0.0_c_float !< Abscissa.
   real(c_float) :: y = 0.0_c_float !< Ordinate.
endtype im_vec2

type, bind(C) :: im_vec4
   !< `ImVec4_c`, the C layout of `ImVec4`, zero-initialized (not the C++ defaults).
   real(c_float) :: x = 0.0_c_float !< C `float`.
   real(c_float) :: y = 0.0_c_float !< C `float`.
   real(c_float) :: z = 0.0_c_float !< C `float`.
   real(c_float) :: w = 0.0_c_float !< C `float`.
endtype im_vec4

type, bind(C) :: im_texture_ref
   !< `ImTextureRef_c`, the C layout of `ImTextureRef`, zero-initialized (not the C++ defaults).
   type(c_ptr)          :: TexData = c_null_ptr  !< C `ImTextureData*`.
   integer(c_long_long) :: TexID = 0_c_long_long !< C `ImTextureID`.
endtype im_texture_ref

type, bind(C) :: im_rect
   !< `ImRect_c`, the C layout of `ImRect`, zero-initialized (not the C++ defaults).
   type(im_vec2) :: Min !< C `ImVec2`.
   type(im_vec2) :: Max !< C `ImVec2`.
endtype im_rect

type, bind(C) :: im_plot_point
   !< `ImPlotPoint_c`, the C layout of `ImPlotPoint`, zero-initialized (not the C++ defaults).
   real(c_double) :: x = 0.0_c_double !< C `double`.
   real(c_double) :: y = 0.0_c_double !< C `double`.
endtype im_plot_point

type, bind(C) :: im_plot_range
   !< `ImPlotRange_c`, the C layout of `ImPlotRange`, zero-initialized (not the C++ defaults).
   real(c_double) :: Min = 0.0_c_double !< C `double`.
   real(c_double) :: Max = 0.0_c_double !< C `double`.
endtype im_plot_range

type, bind(C) :: im_plot_rect
   !< `ImPlotRect_c`, the C layout of `ImPlotRect`, zero-initialized (not the C++ defaults).
   type(im_plot_range) :: X !< C `ImPlotRange`.
   type(im_plot_range) :: Y !< C `ImPlotRange`.
endtype im_plot_rect
endmodule figure_im_types
