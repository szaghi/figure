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

Such a strip denser than the screen, more than 64 points a pixel column on average, is kept thinned as the plots thin
their long series: a column of up to 64 points keeps them all, a denser one keeps, in each sixteenth of it, its first,
last, lowest and highest points. What each frame draws again then grows with the area's width, not with the data: a
solver's six residuals of 8000 points each, in a window 75 pixels wide, are drawn from 15920 points instead of 48978.
A line drawn with joins (thicker than 1.5 pixels, its points farther apart than its width) is kept whole: a join's
corner depends on the points around it.

Below that density the kept page still holds every point, and a window of a few thousand points a series would
rebuild hundreds of thousands of vertices each frame. So a page that has not changed is drawn from a picture of it.
On the first frame after its layout with no change, the kept page is drawn once on the CPU, with the renderer of
headless pictures, into a texture of the area's size. Each frame after that draws the texture, one quad, however many
points the page holds. The picture is drawn again after the next layout, or when the area moves by a fraction of a
pixel; a move by whole pixels draws the same picture elsewhere. The frame from the picture is the frame from the kept
page, pixel for pixel, in headless mode (`figure_test_foresight_picture`). Two kinds of page are drawn from the kept
page every frame instead: one whose background is not an opaque fill over the whole page (`set_pdf(background='none')`:
what is under it shows through), and one that holds images. `view%as_picture = .false.` asks for the same;
`view%pictures` counts the pictures drawn, `view%picture_seconds` is the last one's time.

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

## Zoom, pan and the readout

Each 2-D panel of a foresight figure, a multiplot's panels included, answers the mouse as foresight's HTML page does:

| Input | Effect |
|---|---|
| the wheel | zooms about the pointer: a step away from you multiplies the panel's ranges by 0.8, a step towards you divides them; the value under the pointer stays |
| a drag with the left button | pans: the data follow the pointer |
| a drag with the right button | draws a box; on release the panel takes its ranges |
| a double click | restores the figure's own ranges |
| the pointer resting | the data coordinates under it, at the plot area's top left (x and y, x2 and y2 when the panel draws them) |

<Media name="foresight_zoom" video alt="The residual history of the widget example: the pointer moves over the plot; two wheel steps zoom in about it and the axes' ticks are laid out again; a left drag pans the curves; a right drag draws a blue box and the plot takes its ranges; a double click restores the whole history. A readout at the plot area's top left gives the x and y under the pointer" caption="docs/examples/src/cb_foresight.F90" />

The widget of the first example zooms and pans with no code of its own: `ig_foresight` is interactive unless told
otherwise.

<<< @/examples/snippets/cb_foresight-widget.F90{fortran}

A change sets the panel's plot ranges, as gnuplot's `plot [a:b]` does (over the ranges the figure sets), and lays the
figure out again: foresight chooses the ticks for the new ranges, and functions are sampled again over them. On a
logarithmic axis the zoom and the pan work on the logarithm of the values, and a reversed axis stays reversed. The
second axes, x2 and y2, follow the first. 3-D panels do not zoom, pan or box: they turn ([Turning a 3-D view](#turning-a-3-d-view)). A program that
wants the figure fixed passes `interactive=.false.` to `ig_foresight` or `view%draw`, or sets `view%interactive`.

Laying the 10⁵-point figure out again takes 5 to 6 ms (gfortran, the reference machine), well under a frame:
the wheel and the drag follow the hand.

## Turning a 3-D view

A 3-D panel (`splot`) turns as gnuplot's window turns it: a drag with the left button sets `set view` from the angles
at the press, rot_x by 180 degrees for a drag down the height of the area and rot_z by 360 degrees for a drag across
its width, rounded to whole degrees (rot_x kept within 0 to 180, rot_z taken modulo 360). The wheel scales the view
(`set view ,,scale`), a step away from you by 1.25, and a double click restores the figure's own view. A map view
(`set view map`) does not turn.

<<< @/examples/snippets/cb_turn-widget.F90{fortran}

<Media name="foresight_view3d" video alt="A pm3d surface of a pressure field with its contours at the base, in a window A turning surface: a drag turns it about its vertical axis and tilts it, the wheel enlarges it, a double click brings back the first view" caption="docs/examples/src/cb_turn.F90" />

The angles after a drag, from the example run headless:

<<< @/examples/output/cb_turn.txt{text}

A turn lays the figure out again. The slowest 3-D figure of foresight's gallery, `cb_view3d_isosurface`, takes 32 ms;
the largest pm3d one, `cb_view3d_lighting`, takes 21 ms (gfortran, the reference machine, `layouts.txt` of
`scripts/foresight_corpus.py`).

## A gnuplot script that follows its data

`view%script(file)` runs a gnuplot script with foresight's interpreter, and `view%show(label, ...)` draws its figure.
As `foresight --watch` does, the view looks at the script and at the data files it read every `view%period`
seconds (1 by default), and runs the script again when one of them changed. The check compares each file's size and
a hash of its content (foresight's fingerprints). The figure is laid out again then and only then, so a solver's log
read by a script is followed as it grows:

<<< @/examples/snippets/cb_follow-script.F90{fortran}

<<< @/examples/snippets/cb_follow-follow.F90{fortran}

<<< @/examples/snippets/cb_follow-show.F90{fortran}

<Media name="foresight_follow" video alt="A window Residuals: a line of text gives the iteration and the script's runs; below it a gnuplot figure of two residuals on a log axis grows to the right as the pretend solver writes rows. Two wheel steps zoom on the newest iterations, and the zoomed range then slides along with the new rows" caption="docs/examples/src/cb_follow.F90" />

A zoom made with the mouse survives the runs. With `view%follow('keep')`, the default, the zoomed ranges stay. With
`view%follow('follow')`, the x range keeps its width and ends at the largest abscissa of the panel's series, the
newest row of a log, while the y range stays. `view%runs` counts the script's runs. The script runs as foresight runs
it: with terminal `unknown`, nothing written, unless the script sets a terminal of its own; a file named by its
`set output` is then written. The example checks itself headless:

<<< @/examples/output/cb_follow.txt{text}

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

## An `ip_*` plot in gnuplot's terms

The bridge runs the other way too: an `ip_*` plot becomes a foresight figure, so the plot on screen can be saved for a
paper ([Saving a plot for a paper](plots#saving-a-plot-for-a-paper): `app%save_plot`, the plot's menu). A plot keeps no data between frames, so the copy is made on one frame (szaghi/figure#17 D5). When a save of a
plot is asked for, the next frame that draws a plot of that title copies each item it shows. The series are copied
whole, not decimated, with their styles as drawn (the automatic colours resolved). The axes are copied as drawn on that
frame: the ranges (the zoom included), the scales, the labels, which side each axis is on, an inverted axis. Then the
copy is laid out by foresight. Hidden items are not shown, so they are not copied. Nothing is copied on the other
frames: an item checks one flag, not one per point.

Each item kind, axis setting and style maps to foresight's calls:

| FIGURE | foresight (gnuplot) |
|---|---|
| the plot's frame, title, legend place | the page in pixels, `set title`, `set key` (top left, outside, ...) |
| X1, Y1, X2, Y2: range shown, label, grid | x, y, x2, y2: `set xrange` (an inverted axis as a reversed range), `set xlabel`, `set grid` |
| log10 and time scales | `set logscale`, `set xdata time` |
| `ip_line` | `lines`; `linespoints` with a marker; a `filledcurves` to 0 under it when shaded; segments and loops as their points |
| `ip_scatter` | `points` |
| `ip_stairs` | `steps` (after the point), `fsteps` (pre-step), `fillsteps` under it when shaded |
| `ip_stems` | `impulses`; vectors without heads from a base other than 0 or along x; then their markers |
| `ip_shaded` | `filledcurves` between the two curves |
| `ip_bars`, `ip_bar_groups`, `ip_histogram` | `boxxyerror` rectangles: the bars as drawn (side by side, stacked, horizontal) |
| `ip_error_bars` | `yerrorbars`, `xerrorbars` |
| `ip_inf_lines` | lines across the other axis's range shown |
| `ip_pie_chart` | a `circles` wedge a slice |
| `ip_bubbles` | `circles` of the radii |
| `ip_text`, `ip_annotation`, contour labels | `set label` at the point, centred (rotated for a vertical text) |
| `ip_heatmap`, `ip_histogram2d`, `ip_field_image` | `image`; the colormap as the palette, the scale as `set cbrange` (`set logscale cb` when logarithmic) |
| markers | point types: circle 7 (6 hollow), square 5 (4), diamond 13 (12), up 9 (8), down 11 (10), cross 2, plus 1, asterisk 3; the radius as the point size |
| colours | `#rrggbb`; a fill's alpha as a transparent solid fill |

Some settings have no equivalent in gnuplot. They are not dropped silently: the save reports them, one line each with
the reason.

| Not saved | Why |
|---|---|
| `ip_digital` | a band in pixels at the bottom of the plot, not data on its axes |
| `ip_image` | its pixels are a texture on the GPU, not values |
| items on X3 or Y3 | gnuplot has two axes in each direction |
| a symmetric log axis | saved as a linear axis |
| a second heatmap's colormap | a panel has one palette: the first heatmap's is used |
| tags, drag tools, the line colour's alpha | not part of gnuplot's plot |

`figure_test_plot_capture` checks the copy. A line of 20000 points is copied whole and exactly. A hidden item is left
out. The heatmap's values are its field, and the ranges are the plot's. Every kind above is either mapped or listed,
and foresight writes each case's SVG without error.
