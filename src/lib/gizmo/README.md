# The Fortran path's gizmos seam (szaghi/figure#15 P14)

The 3-D view's view cube and gizmos (`view3d_object%view_cube`, `view3d_object%gizmo`) and the gradient editor
(`ig_gradient_edit`), drawn over ImGuizmo up to v0.9 (`ViewManipulate`, `Manipulate`, `ImGradient::Edit`, with FIGURE's
three patches, the glue in `native/figure_view3d.cpp` and `native/figure_colormap.cpp`), here in Fortran on
`figure_core`. The view itself (its software rasterizer, its camera, picking) is the view seam's
(`figure_view3d_native`, `../view3d/`): the gizmos read its widget, matrices and camera through it and tell it what they
did (`fig_view3d_widget`, `fig_view3d_matrices`, `fig_view3d_camera`, `fig_view3d_overlay`).

The seam of the view's gizmos is `figure_view3d_gizmos` (`fig_view3d_cube`, `fig_view3d_gizmo`, what
`src/lib/figure_view3d.F90` calls): figure_gizmo's, under the names, arguments, statuses and messages of the native
layer's entry points up to v0.9. The gradient editor is the plot seam's `ig_gradient_edit`
(`src/lib/plot/figure_implot.F90`), drawn by `figure_gradient_edit`; an edit resamples the map in the Fortran
frame's registry (`figure_plot_colormaps`), the only one: the 3-D view's colouring reads its tables from it too
(`fig_view3d_colormap_hooks`, installed by the plot seam's `figure_plot_hooks`).

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P14), not here.

## Modules

- `figure_gizmo_math`: ImGuizmo's `vec_t` and `matrix_t` (and its free `Frustum`, `Perspective`, `LookAt`, `Cross`,
  `Dot`, `Normalize`) in single precision, operation by operation: sums in ImGuizmo's order, parenthesised; libm's
  `sinf`, `cosf`, `tanf`, `acosf`, `atan2f`, `fmodf` where ImGuizmo calls them. ImGuizmo has no quaternion: the view's
  camera is an azimuth and an elevation (native), the 3-D plots' quaternions are figure_plot3d_camera's.
- `figure_gizmo`: ImGuizmo's context (`gContext`, module variables), `Manipulate` (translate, rotate, scale; world or
  local; snap), `ViewManipulate` (FIGURE's patch 0002), the ID stack, `BeginFrameState` (patch 0001), the style; and the
  glue of `fig_view3d_cube` and `fig_view3d_gizmo` (`gz_view_cube`, `gz_view_gizmo`): the camera turned into the cube's
  y-up world and back, the world moved to the camera's target, the depth range widened, the pointer's "no mouse"
  position guarded, Dear ImGui's active ID held during a drag. What FIGURE does not ask of ImGuizmo is left out
  (orthographic cameras, the axis mask, bounds, the universal scale, grids, cubes); its defects are kept, so both drew
  the same (a gizmo behind the camera leaves its clip rectangle pushed; one `overBox` for every cube).
- `figure_view3d_gizmos`: the seam (above).
- `figure_gradient_edit`: `fig_gradient_edit` with `ImGradient::Edit` (patch 0003: the selection and the stop moved
  kept per editor in the window's storage), its float arithmetic kept.

They draw through `figure_core` only. The nvfortran modes build without FMA (`-Mnofma`), as the native layer
(`-ffp-contract=off`). No heap allocation per frame (`figure_test_gizmo_alloc`): nvfortran 26.9 makes a heap temporary
of every array expression given as an actual argument (`f(a - b)`, `f(-a)`, `f(a * s)`, even of 4 elements) and of a
function result whose size is not a constant, not of a fixed-size function's result: figure_gizmo passes `vsub(a, b)`,
`vneg(a)`, `vmul(a, s)`, `vadd(a, b)` (figure_gizmo_math, the same arithmetic), never `trim`.

## Tests

Up to v0.9 a side-by-side test compared this seam with ImGuizmo and ImGradient (the same scripted input to both widgets:
every frame's matrix, camera or stops to the bit, pictures at `test_compare_image(threshold=2, max_failed=0)`: the
gizmos, the view cube, the gradient editor, and docs/examples/src/cb_gradient.F90's window with a field drawn with the
edited map) in one program, to the bit. Since szaghi/figure#15 P27 its checks are recorded expectations
(src/tests/recorded/, through the shared module figure_test_expect): this implementation's outputs, recorded on the last
commit where the side-by-side suite was green on gnu, nvf and ifx, then replayed and compared to the bit.
`figure_test_gizmo_alloc` (no heap allocation per frame, the gizmos dragged, the cube dragged and clicked) is in the
default suite. The editor draws its stops in a child window: the field's image, the plot's first item, must put its
sampler callbacks on the plot's list, not on the child's (the field drawn nearest, as its texture asks).

`figure_gizmo`'s procedures are in submodules (`<module>_impl.F90`), so that a use of the module reads its interfaces
only (szaghi/figure#18; docs/guide/architecture.md).
