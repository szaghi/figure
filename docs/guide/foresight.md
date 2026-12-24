---
title: foresight's figures
---

# foresight's figures

FIGURE has two plotting engines, and each has its own job. The `ip_*` [plots](plots) are the **live engine**. They
handle millions of points and series in device memory, redraw every 16 ms, and are decimated to the pixel.
[foresight](https://github.com/szaghi/foresight) figures are the **typeset engine**. They follow gnuplot's semantics
(its `set` and `plot` commands, its scripts, its styles, keys, TeX math and multiplots) and are written as SVG, PDF
or cairolatex for a paper. `figure_foresight` draws a foresight figure inside a FIGURE window, laid out by foresight
itself, so the window shows the page the PDF gets, in the same typefaces. It works in every mode FIGURE renders:
window, headless and remote.

| Use | When |
|---|---|
| `ip_*` | data that change every frame, large series, interaction at 60 frames a second, decimation, device memory |
| a foresight figure | a figure whose look matters as on paper, a gnuplot script, gnuplot's styles; the same figure saved for the paper |

A program that draws foresight figures adds one module to its `use figure`:

<<< @/examples/snippets/cb_foresight-uses.F90{fortran}

`figure` does not re-export `figure_foresight`. Reading foresight's module files costs a compilation about 50 MB
(83 files with nvfortran), so only the programs that draw foresight figures pay for it.

## The widget

<<< @/examples/snippets/cb_foresight-widget.F90{fortran}

`ig_foresight(label, fig [, width] [, height] [, changed] [, stat])` draws the `figure_object` `fig` in an area of
the current window. The area is one item, a [canvas](canvas): `ig_last_item` and `ig_same_line` apply to it, and its
label must be unique in the window. Without `width` and `height`, the area is the figure's page (`fig%width` x
`fig%height` pixels, the size `set terminal ... size` gives), drawn as foresight saves it. With them, the sizes follow
`ig_canvas`'s rule (0 or below: the space left plus it), and the page is laid out at the area's size, as gnuplot lays
a plot out at the size of its window. The figure is built with foresight's calls:

<<< @/examples/snippets/cb_foresight-build.F90{fortran}

<Media name="foresight_widget" alt="A window Residuals with a button 200 more iterations above a foresight figure filling the rest of the window: the title Residuals, the axis labels iteration and residual, a log y axis with its grid, a solid purple line continuity decaying with a ripple and a dashed green line momentum, and a boxed key at the top right" caption="docs/examples/src/cb_foresight.F90" />

### What is drawn again, and when

Laying out a page costs far more than drawing it: foresight computes the ranges, the ticks and their labels, the key
and the text layout of every string. So the figure's view keeps what its page drew: the calls of FIGURE's core, with
their screen coordinates. On the following frames it draws those again, without the layout. The figure is laid out
again only when:

- the area changes size (the window was resized, a splitter moved);
- the program passes `changed=.true.`, on the frame where it changed the figure (a series added, a range set);
- the program calls `view%invalidate()`.

The program knows when it changes its figure; FIGURE cannot tell (a `figure_object` has no revision number). The area
moving (a window dragged or scrolled) is not a change: the kept page is drawn at the new place.

On the reference machine (i9-13900KF, gfortran), a figure of a 10⁵-point line drawn from its kept page takes 0.40 ms
of a frame's UI time; `ip_line` on the same data takes 0.87 ms. Laying the figure out again takes 5 to 6 ms (the
`foresight1e5` scene of `scripts/bench_scenes.py`). Long open polylines, of 1024 points or more, are drawn as strips
of segments, as the plots' lines are, rather than with joins. Between points a pixel or less apart the joins cannot
be seen.

The images of a figure (`with image`, `pixmap`) become textures. A texture made on a frame shows from the next one
with the CPU renderer of headless and remote mode, so on the frame that lays a figure with images out they are
missing. The next frame, drawn from the kept page, shows them.

## The view

`ig_foresight` keeps each figure's view under its label for the life of the program. A program that wants to hold the
view itself, to know what it costs or to free it, declares a `foresight_view`:

| Procedure | Purpose |
|---|---|
| `view%draw(label, fig [, width] [, height] [, changed] [, stat])` | the same as `ig_foresight`, with this view |
| `view%invalidate()` | lay the figure out again on its next draw |
| `view%release()` | free the view's textures and its kept page; the next draw lays the figure out again |

<<< @/examples/snippets/cb_foresight-view.F90{fortran}

`view%draw` is `ig_foresight` with the program's view, and `view%release` frees what the view holds (its kept page and
the textures of its images) when the figure is no longer shown. `view%renders` counts the layouts and
`view%render_seconds` gives the last one's time. `view%event` is the area's
`canvas_event_object` on the last frame it was drawn: the pointer, the buttons and the wheel over the figure. The
cookbook example checks itself headless with a view:

<<< @/examples/output/cb_foresight.txt{text}

A failure of foresight's (a figure it cannot draw) returns `FIG_ERR_FAILED` in `stat`, with foresight's message in
`figure_last_error()`. Without `stat`, the program stops with that message, as every FIGURE call does
([Error handling](errors)).

## Faithful to foresight's pages

foresight's own gallery is the reference. `scripts/foresight_corpus.py` runs each of its 239 scripts (the cookbook's
`cb_*.gp`) through foresight's interpreter. FIGURE draws each figure headless, and foresight saves the same figure as
SVG, which a headless Chrome rasterizes. Each pair is scored with foresight's layout score: the mean absolute
difference of the two pages as 120 x 80 grayscale images blurred by 2 pixels, 0 for identical pages and 1 for
opposite ones. The score measures where the ink is: a moved axis, a missing key or a wrong range weighs a lot, while
line widths and glyph shapes weigh little. For scale, foresight against gnuplot 6.0 on foresight's corpus has a median
of 0.0106 and a largest score of 0.1586.

| Pages | Median | 90th percentile | Largest |
|---|---|---|---|
| 239 (gfortran, headless) | 0.0016 | 0.0029 | 0.0127 (`cb_view3d_isosurface`) |

![A TeX math figure: skin friction of a flat plate on log axes, drawn by FIGURE on the left and by foresight's SVG on the right, the same labels, key and lines](/media/foresight_pair_cb_math.png)

![A 3-D surface with hidden lines removed, FIGURE on the left and foresight's SVG on the right](/media/foresight_pair_cb_view3d_hidden.png)

![A donut chart in the vfd theme with its key, FIGURE on the left and foresight's SVG on the right](/media/foresight_pair_cb_donut_vfd.png)

Each pair has FIGURE's page on the left and foresight's SVG on the right. They are `cb_math` (TeX math in Latin
Modern), `cb_view3d_hidden` and `cb_donut_vfd` (a theme), scoring 0.0008, 0.0023 and 0.0011. What still differs, and
why:

- **Glyph shapes.** FIGURE rasterizes the glyphs with stb_truetype and Chrome uses its own rasterizer: the same
  outlines, the same metrics and places, but different anti-aliasing.
- **Lines thinner than a pixel.** FIGURE draws them a pixel wide, with their ink thinned in proportion. A dense mesh of
  half-pixel lines (`cb_view3d_isosurface`, the largest score) looks a little heavier than in Chrome.
- **Small fills.** Convex polygons under 256 square pixels (pm3d's cells, an image's) and the pieces of a
  self-intersecting fill are drawn without anti-aliasing, so that cells side by side leave no seam. Their outer edges
  are not smoothed.

`python3 scripts/foresight_corpus.py` repeats the measure, with the pages and scores in `build/foresight-corpus`.
`figure_test_foresight_corpus` keeps thirteen of the pages as goldens (src/tests/data/foresight, one per family:
dashes, fills, the key, TeX math, a map, images, 3-D surfaces, a multiplot, a theme, polar, rotated labels), compared
in the test suite with `test_compare_image`.

## Typefaces

foresight's figures are drawn in the faces their outlines come from (szaghi/figure#17 D4), which FIGURE bundles and
loads the first time a figure uses them. The sans faces are Liberation Sans regular, bold, italic and bold italic.
The serif family (`set terminal ... font "serif"`, and gnuplot's `{/Times ...}`) is Latin Modern Roman, and TeX math is
Latin Modern Math. A text's width is foresight's own measure, so the layout in the window is the PDF's. [Styles](styles)
lists the faces by name.

## The modes

A foresight figure is a list of primitives on a window's draw list, like every widget. Headless mode renders it with
the CPU renderer, and remote mode sends it to the browser. `figure_test_foresight_widget` checks that the same window
gives the same picture in headless and remote mode.
