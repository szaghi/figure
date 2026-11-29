# The Fortran core (szaghi/figure#15 block E)

Implementation B of the core: what Dear ImGui does for FIGURE, written in Fortran. It is built beside Dear ImGui and
checked against it piece by piece: every module here has a Fortran-only test in `src/tests/fortran/figure_test_ui_*.F90`
that runs the same calls on Dear ImGui (linked in every test program, through cimgui) and on this core in the same
program, and compares the results. Where Dear ImGui's numbers are stored or drawn (IDs, glyph bitmaps, vertices,
indices, values) the comparison is to the bit; the pictures are compared through the CPU renderer of P9
(`figure_render_cpu`) at the defaults of #15 §4 (0 pixels over threshold 2). Dear ImGui's behaviour is the reference;
its structure is not (#15 §5: integer handles, structure of arrays, no allocation per item per frame).

The `-fortran` modes compile these modules; no program uses them yet. Programs move to this core once the native
layer's own Dear ImGui calls (`native/*.cpp`) and `src/lib`'s direct uses of `figure_cimgui` go through it (#15 E).

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P17 onwards), not here.

## Modules

Foundations (P17):
- `figure_ui_hash`: the ID hash (ImHashStr, ImHashData), bit-exact; `figure_ui_idstack`: the ID stack.
- `figure_ui_io`: the IO state and the input event queue (the trickle rule), the derived mouse and key state.
- `figure_ui_drawlist`: the draw lists over `figure_drawlist` (paths, shapes, clip and texture stacks, commands,
  channels) and the frame's draw data as a `render_frame` (`figure_render`).
- `figure_ui_stb`, `figure_ui_atlas`, `figure_ui_atlas_data`, `figure_ui_font`: the font atlas over stb_truetype and
  stb_rect_pack (`native/figure_stb_truetype.c`, K6), glyphs baked on demand, text sizes, text quads.
- `figure_ui_style`: the style, its defaults and FIGURE's themes; `figure_ui_context`: the context (windows by integer
  handle, IDs, hover, active and focus bookkeeping, item status, popups' stacks).

Windows, layout, clipping, scrolling (P18):
- `figure_ui_window`: frames, windows and child windows, their rects, sizes, scrolling, moves and resizes, decorations,
  settings as ini text; `figure_ui_layout`: the layout cursor and the layout calls; `figure_ui_render`: the render
  helpers and the frame's draw data in Dear ImGui's order.
  The windows' settings are gathered and applied (`ui_settings_gather`, `ui_settings_apply_all`), and saved through a
  hook when a settings file is set; the file in FIGURE's own INI (K8) is written by FiNeR once FiNeR is a dependency.

Widgets (P19), and the base of P22:
- `figure_ui_widgets`: text items, separators, bullets, buttons; `figure_ui_widgets_basic` and `figure_ui_storage`:
  check boxes, radio buttons, selectables, trees and headers (open state per ID), progress bars, images, colour buttons.
- `figure_ui_scalar`, `figure_ui_scalar_format`, `figure_ui_scalar_text`: the numeric widgets' values: formats (K4),
  parsing as glibc, rounding, the slider and drag behaviours; `figure_ui_widgets_value`: sliders and drags.
- `figure_ui_popup`, `figure_ui_clipper`, `figure_ui_widgets_combo`: popups, the list clipper, combos and list boxes.
