# The Fortran path's canvas (szaghi/figure#15 G3)

The seam is one module, `figure_canvas_layer`, the input and drawing layer under `figure_canvas` (`ig_canvas`,
`ig_draw_*` on the `'window'`, `'foreground'` and `'background'` layers, `ig_invisible_button`, `ig_cursor_screen_pos`)
and figure_testing's `test_drawn_extent`, which stay in src/lib. It is native/figure_canvas.cpp (the native layer's C++
up to v0.9) in Fortran over figure_core only, with the same arguments, statuses and messages. The `'plot'` layer is
figure_plot_hooks'. (Not `figure_canvas_draw`: nvfortran names figure_canvas's private `draw` `figure_canvas_draw_`,
which is that module's own symbol: the link fails.)

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (G3), not here.

## Module

- `figure_canvas_layer`: `cv_canvas` (an invisible button of the three mouse buttons owning the wheels, its event of the
  frame, a texture drawn over it between the sampler callbacks), `cv_draw` (a primitive on the window's list or the
  foreground or background list of its viewport, the colour packed as `ImGui::GetColorU32(ImVec4)`, an image between the
  sampler callbacks of the same list), `cv_cursor_screen_pos`, `cv_invisible_button`, `cv_drawn_extent_layer`. Sizes,
  mouse and drag differences are computed in single precision, as the C++ computed them; Ctrl, Shift, Alt and Super are
  read from io.KeyMods' bits, from which Dear ImGui 1.93 derives io.KeyCtrl, ...

What figure_core gained for it: `core_draw_begin(layer)` with `CORE_LAYER_WINDOW`, `CORE_LAYER_FOREGROUND`,
`CORE_LAYER_BACKGROUND`, `core_draw_vertices`, `core_has_context`, `core_has_window`, `core_invisible_button`'s `flags`,
`core_set_item_key_owner`, `core_item_deactivated`, `core_item_rect_max`, `core_mouse_clicked_pos`, and
`core_texture_sampling` on the list bound.

## Tests

Up to v0.9 a side-by-side test compared this seam with the C++ layer (one scripted scenario, frame by frame: the events
of three canvases, an invisible button, the cursor, the drawn extents, the window, foreground and background draw lists
with every primitive, a texture and an image; then each entry point's status and message without a context) in one
program, to the bit. Since szaghi/figure#15 P27 its checks are recorded expectations (src/tests/recorded/, through the
shared module figure_test_expect): this implementation's outputs, recorded on the last commit where the side-by-side
suite was green on gnu, nvf and ifx, then replayed and compared to the bit. The public tests (`figure_test_canvas`, ...)
are in the default suite.
