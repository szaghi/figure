# The Fortran path's 3-D view (szaghi/figure#15 G3, step 05)

The seam is one module, `figure_view3d_native`, what `view3d_object` (src/lib/figure_view3d.F90) and the gizmos'
glue (src/paths/fortran/gizmo/figure_gizmo.F90) call: the 22 entry points `fig_view3d_*` of the native layer
(native/figure_view3d.h) but the gizmos' two (`fig_view3d_cube`, `fig_view3d_gizmo`, the sibling seam
figure_view3d_gizmos), under the same names, arguments, statuses and messages. The current path's module
(src/paths/imgui/view3d/) binds the C++ as it is (native/figure_view3d.cpp); the Fortran path's is here, and gives the
same pixels to the bit.

## Modules

- `figure_view3d_raster`: everything of native/figure_view3d.cpp that does not touch Dear ImGui, statement by
  statement: the views' and meshes' records (the program's arrays read in place through pointers), the derived data
  (triangles, segments, area-weighted normals in `real32`, bounding box, scalar range; a connectivity index out of
  range keeps the cells before it, as the C++), the camera (libm's `cos`, `sin`, `tan`, `atan`, `pow` and `remainder`
  bound by name, as the C++ calls them, so the matrices are equal on every compiler), the colours (the Fortran path's
  colormap registry, figure_plot_colormaps: a map sampled at k / 255 in `real32`, a grey ramp for an unknown one), and
  the render: transform (`real64` products rounded to `real32`, `lrintf` to 1/16 pixel), triangles clipped against the
  near plane and the guard band and rasterized by exact `int64` edge functions with the top-left rule, segments clipped
  and drawn one pixel wide (`lroundf`), the per-pixel clipping planes, picking through the inverse matrix.
- `figure_view3d_native`: the registry of views (handles from 1, never reused), the entry points, and the widget
  (`fig_view3d_draw`) through figure_core only: the item (an invisible button for the three buttons, or a dummy while
  an overlay has the mouse), the wheel taken by the item, the mouse (orbit, pan, zoom, a double click fitting), the
  render when something changed (half resolution while moving), the texture (FIGURE's `fig_texture_*`, path
  independent) and the image, the hovered and clicked picks.

The arithmetic follows the C++'s order of operations (it is built with `-ffp-contract=off`; the Fortran path's modes
build without fused multiply-adds: `-Mnofma`, `-fp-model precise`); `std::min`/`std::max`/`std::clamp` are written out
where their NaN behaviour matters.

## Threads

A render is shared out as the C++'s (`parallel`): the view's `threads` (at most the render's rows), each phase on
SDL threads made for it (figure_os_sdl: `SDL_CreateThreadWithPropertiesRuntime`, `SDL_WaitThread`), the calling
thread doing part 0, a part whose thread cannot be made done by the caller afterwards. The phases: the vertices (thread
i transforms the range i of every visible mesh); the bins (the elements numbered on the caller's thread, then binning
thread k sorts its contiguous range into its own lists, as the C++, so the caches' bytes, `render_info`'s
`cache_bytes`, are the same: `std::vector`'s doubling and shrinking reproduced); the blocks of 16 rows, taken by
whichever thread is free from one counter (an SDL atomic, fetch-and-add by compare-and-swap), each drawing its own rows
from its bins. One thread: one block, every mesh walked. The counter and each block's rows are the only state the
threads share; the picture does not depend on which thread draws which block. The per-render caches are freed after 30
draws without a render, as the C++'s.

Every procedure a worker runs is `recursive` (`pure recursive` for the small helpers): ifx keeps a non-recursive
procedure's locals static, shared by the threads (see ../os/README.md).

nvfortran 26.9: the rasterizer's per-triangle values are set element by element (an array constructor is a heap
temporary there: ten times slower), the per-pixel byte conversion and the per-triangle pixel bounds are written out
where they are used (nvfortran inlines no call without `-Minline`; floor(q / 16) as an offset `ishft`, as it has no
`SHIFTA`), a vertex has no default initialization (a clipped polygon's local vertices would
be set at every call), a pick is reset component by component (assigning `v3_pick()` left its point partly set), and
the widget's ID is passed as a substring, not through an `associate` name (passed with length 0, Dear ImGui's
empty-ID assertion). Progress, and what is left, are tracked on
[#15](https://github.com/szaghi/figure/issues/15) (G3), not here.

## figure_core

The widget needs from figure_core, beside what it had: `core_has_context`, `core_window_id`, `core_item_deactivated`,
`core_set_item_key_owner`, `core_invisible_button`'s optional button flags and `core_mouse_drag_delta`'s optional lock
threshold (implementation A: src/paths/imgui/core/figure_core.F90; implementation B will provide them).

## Tests

`src/tests/fortran/figure_test_view3d_paths.F90`, built by the `-fortran-a` modes, runs the same scenes, calls and
synthetic input through both implementations in one program (the C++ through `figure_view3d_native_ref`, given the
Fortran path's colormap registry) and compares on every frame, to the bit: the image, the render's count, size and
resolution, the caches' bytes, the camera and the matrices, the widget's rectangle, the hovered, clicked and 24 picks,
the window's draw data; and the refusals' statuses and messages. The gizmos' side-by-side tests
(`figure_test_gizmo_cube`, `figure_test_gizmo_manipulate`) run ImGuizmo on a C++ view and figure_gizmo on the Fortran
one. The public tests (`figure_test_view3d`, `figure_test_view3d_camera`, `figure_test_gizmo`) run on both paths.
