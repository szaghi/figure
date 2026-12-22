# The Fortran path's 3-D plot seam (szaghi/figure#15 P13)

The 3-D seam is `figure_implot3d` as a whole: a 3-D plot's frame and its items draw together, the items into the frame's
depth-sorted list. Up to v0.9 the Dear ImGui build's `figure_implot3d` drew over ImPlot3D; the checks independent of the
drawing are `src/lib/figure_plot3d_series.F90`.

The Fortran frame lives here under its own names (`pf3_*`, modules `figure_plot3d_*`), with `figure_implot3d`
(`figure_implot3d.F90`: the ImPlot3D build's public API, statuses and messages, each `ip3_*` checking its arguments as
it did, then drawing with the frame).

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P13), not here.

## Modules

- `figure_plot3d_camera`: the rotation (quaternions: `FromElAz`, `FromTwoVectors`, `Slerp`, `q * v`), the maps between
  plot, NDC and pixels and their inverses (rays, `PixelsToPlotPlane`), the box (active faces, the 2-D plane, the
  corners, the axes' edges) and the hover geometry. VecFor's `vector_R8P` carries the per-frame vector algebra; the
  per-point maps are scalar code in ImPlot3D's operation order.
- `figure_plot3d_locators`: ImPlot3D's ticker and locators (default, log10, symlog: ImPlot3D's own rules, not
  ImPlot's).
- `figure_plot3d_drawlist`: `ImDrawList3D`: the triangles with their depths, 32-bit indices (FIGURE's ImPlot3D patch
  0002: no 65535-vertex cap per plot; a list past 16-bit indices moved as runs of sorted triangles, three vertices
  each), the texture runs, and the move sorted (a NaN depth left out, equal depths by index: FIGURE's ImPlot3D patch
  0004, a total order, so not the C library's choice).
- `figure_plot3d_frame`: the plots kept between frames, begin and end, setup, `SetupLock`, the box, rotated text,
  input (`HandleInput`), the legend, the context menus, the mouse text, the queries, the items' hooks, `pf3_text`.
- `figure_plot3d_style`: `ImPlot3DStyle`: its 14 colours (automatic until pushed, `GetAutoColor`: from Dear ImGui's
  colours of now, so FIGURE's themes, which set no ImPlot3D colour, reach the 3-D plots as they did over ImPlot3D) and
  the 11 variables `ip3_push_style_var` names; `pf3_push_style_color`, `pf3_pop_style_color`, `pf3_push_style_var`,
  `pf3_pop_style_var` (stacks of their own); FIGURE's ImPlot3D style (szaghi/figure#15 G2): `ip3_push_style_*` and their
  pops stay figure_style's, on its one stack, and each is made here too (`ps3_push_named`, the hooks of
  `figure_plot_hooks`); `ps3_color_named`, `ps3_var_named` read it by name; `ps3_reset` at each `init`.
- `figure_plot3d_items`: the items (`pf3_line`, `pf3_scatter`, `pf3_triangles`, `pf3_quads`, `pf3_surface`,
  `pf3_mesh`, `pf3_image`), `pf3_spec`; the user's arrays read in place, any stride, `real32` or `real64`.

They draw through `figure_core` only (no ImPlot3D). libm's `sin`, `cos`, `acos`, `sinf`, `cosf`, `atan2f`, `acosf`,
`log10`, `pow` are called where ImPlot3D calls them; ImPlot3D's float and double mixing is kept (IM_PI a float, the view
scale a float, ...); the nvfortran modes build without FMA (`-Mnofma`), as ImPlot3D was built (`-ffp-contract=off`).

## Tests

`figure_test_plot_frame_3d_canary` (VecFor's products unfused, libm's `sincos`) is in the default suite. Up to v0.9 a
side-by-side test compared this seam with ImPlot3D (the same plot drawn by both: the pictures with `test_compare_image`,
threshold 2, and, every frame, the box's corners' pixels and the pointer's ray to the bit; the box, axes and camera at
several rotations and box scales, log10, symlog and custom ticks, lines, markers, the legend and the depth sort,
triangles, quads, surfaces, meshes, images and texts, rotation, pan, zoom, fit and animation, the context menus, the
style, no heap allocation per frame, a 256 x 256 surface past 65535 vertices) in one program, to the bit. Since
szaghi/figure#15 P27 its checks are recorded expectations (src/tests/recorded/, through the shared module
figure_test_expect): this implementation's outputs, recorded on the last commit where the side-by-side suite was green
on gnu, nvf and ifx, then replayed and compared to the bit.

## The ImPlot3D calls the seam replaced

What the ImPlot3D build's `figure_implot3d` called up to v0.9 (through `figure_cimplot3d`) and the native C++ that
called ImPlot3D for it: `ImPlot3D_BeginPlot`, `fig_plot3d_end`, `fig_plot3d_state`, the scope record's ends
(`figure_scope.cpp`); `ImPlot3D_SetupAxes`, `ImPlot3D_SetupAxis`, `ImPlot3D_SetupAxesLimits`,
`ImPlot3D_SetupAxisScale_Plot3DScale`, `fig_plot3d_axis_format`, `ImPlot3D_SetupAxisTicks_doublePtr`,
`ImPlot3D_SetupBoxScale`, `ImPlot3D_SetupBoxRotation_double`, `ImPlot3D_SetupBoxInitialRotation_double`,
`ImPlot3D_SetupLegend`; `ImPlot3D_PlotLine_*`, `ImPlot3D_PlotScatter_*`, `ImPlot3D_PlotTriangle_*`,
`ImPlot3D_PlotQuad_*`, `ImPlot3D_PlotSurface_*`, `ImPlot3D_PlotMesh_*`, `ImPlot3D_PlotImage_Plot3DPoint`,
`ImPlot3D_PlotText`, `ImPlot3D_PushColormap_Plot3DColormap`, `ImPlot3D_PopColormap`, `fig_plot3d_colormap`;
`ImPlot3D_PlotToPixels_double`, `fig_plot3d_mouse_ray` (`figure_plot3d_pick.cpp`); `fig_push_style_color`,
`fig_push_style_var`, `fig_pop_style` for ImPlot3D (`ip3_push_style_*`, `ip3_pop_style_*`, figure_style).

`figure_plot3d_style`'s, `figure_plot3d_locators`' and `figure_implot3d`'s procedures are in submodules
(`<module>_impl.F90`), so that a use of the module reads its interfaces only (szaghi/figure#18;
docs/guide/architecture.md).
