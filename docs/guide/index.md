---
title: About FIGURE
---

# About FIGURE

**FIGURE** (Fortran Immediate-mode GUI for User interfaces, Rendering and Exploration) is a Fortran library for
graphical user interfaces: control panels for a computation, live plots of its data, small interactive tools. Its
widgets and plots are those of [Dear ImGui](https://github.com/ocornut/imgui), [ImPlot](https://github.com/epezent/implot)
and [ImPlot3D](https://github.com/brenocq/implot3d), ported to Fortran in FIGURE's own core since v0.9.0, on
[SDL3](https://github.com/libsdl-org/SDL) and OpenGL 3; up to v0.8.0 FIGURE bound the C++ libraries through their C
APIs ([cimgui](https://github.com/cimgui/cimgui), [cimplot](https://github.com/cimgui/cimplot)), and that build stays
one release as a fallback ([Architecture](architecture#two-builds)).

A FIGURE program is one loop. Every iteration declares the whole interface; each widget call draws the widget and
returns what the user did with it during that frame:

<<< @/examples/snippets/tut01_window-loop.F90{fortran}

The state of the interface is the program's own variables: a slider is bound to a `real(real64)` by passing it, and
the slider writes the new value into it when the user drags. See [Why immediate mode](why) for what this changes with
respect to retained-mode toolkits.

<Media name="hello" video alt="figure_hello: a check box starts the animation, a slider changes the frequency of the plotted wave, a button counts clicks" caption="exe/examples/figure_hello, the example of the repository" />

## Status

FIGURE v0.8.0 is released (2026-11-19), grown from its applications outside this repository, tools and a GUI for a
CFD solver ([showcase](showcase)). The API can still change before v1.0 ([roadmap](roadmap)).

What exists today:

- the application loop: a window, the frame loop, lazy redraw; headless mode for tests; remote mode, the interface
  in a web browser; the window's title, a confirmation before quitting;
- widgets: windows, buttons, check boxes, sliders (`int32`, `real32`, `real64`), numeric fields, text fields bound to
  `character` variables, drop-down lists, tooltips, selectable lines, wrapped and coloured text, child regions,
  collapsing headers, tabs, tables, disabled blocks, long lists drawn in view only, workspace buttons (an icon above
  the label), the Dear ImGui demo window;
- menus (the main menu bar, a window's), keyboard shortcuts (cmd on macOS), popups and modals; the system's file
  dialogs;
- docking: dock spaces, layouts set by the program, windows that appear later, a bar along a side of the window; the
  user's arrangement saved to a file and loaded back while the program runs;
- styles: seven built-in themes, every colour and size by name, theme files, fonts (bundled or from a file) and their
  size, changed at run time; Lucide icons in every font, by name (`ICON_*`);
- plots of `real(real32)` and `real(real64)` arrays, read in place: lines (also of matrix rows, with a stride),
  scatter, bars, shaded areas, with styles; logarithmic axes, tick label formats, subplots with linked axes; heatmaps
  with their colour scale; images (`texture_object`), in a plot or as a widget;
- a [code editor](editor): highlighting (Fortran, input files, the program's own languages), marks on lines,
  completion, find and replace, a diff of two texts;
- [3-D views](view3d) of meshes coloured by fields, with a view cube and gizmos that move a clipping plane, a box or a
  probe by hand; colormaps [edited by their stops](colormaps#editing-a-colormap);
- [3-D plots](plots#_3-d-plots) (ImPlot3D): trajectories, probes, height surfaces and small meshes over labelled axes;
- [Markdown](widgets#markdown): help pages with headings, tables and code, their links reported to the program, a
  table of contents and a search;
- pictures: a rectangle of the window saved as a PNG by the program; every frame recorded, with scripted input, for
  documentation;
- headless testing with synthetic input (`figure_testing`, in the library);
- CI on Linux, macOS and Windows with gfortran, on Linux with nvfortran and Intel ifx; builds with FoBiS and fpm; a
  real window opened and its frames checked on the three systems.

The [feature map](features) lists every public procedure.

## What it is not

- **Not a retained-mode toolkit:** there is no widget tree and no event callback into Fortran. A widget call returns
  what the user did this frame, and the program asks ([Why immediate mode](why)). The one procedure of a program that
  FIGURE runs is a [task](processes#tasks)'s work, on a thread of its own.
- **No multi-viewports:** [docking](docking) is on, but a window cannot be dragged out of the main window into a
  window of its own ([Known issues](known-issues#no-multi-viewports)).
- **Not every Dear ImGui widget is wrapped,** and the generated raw layer (`figure_cimgui`, `figure_cimplot`,
  `figure_cimplot3d` and their `_enums`) is internal: programs call the wrappers, and a Dear ImGui or ImPlot function
  without one is listed as "raw only" in [Dear ImGui names](imgui-names).

The other limits, by subject, are in [Known issues](known-issues); what comes next is in the [roadmap](roadmap).

## Where to start

1. [Install](install) FIGURE with the [one-line installer](install#the-one-line-installer); the same page has the
   other routes, [building from the repository](install#building-from-the-repository) among them.
2. Follow the [tutorial](/manual/): from a first window to a finished application, the solver studio.
3. Look up a task in the [cookbook](/manual/cookbook), a procedure in the [reference](features) or the
   [API](/api/).

## Licence

FIGURE is released under the [MIT licence](https://github.com/szaghi/figure/blob/main/LICENSE.mit.md). A program
built with it links SDL3 (zlib), stb, md4c and miniz (MIT), its Fortran core is a port of Dear ImGui, ImPlot and
ImPlot3D (MIT), which its native libraries also compile for the Dear ImGui build, and it embeds the IBM Plex Sans font
(OFL-1.1) and the Lucide icons (ISC);
[THIRD_PARTY.md](https://github.com/szaghi/figure/blob/main/THIRD_PARTY.md) lists them, with what a program built
with FIGURE must carry when it is distributed (the MIT notices; the native build installs them under
`share/licenses/`).

## Authors

- Stefano Zaghi — [@szaghi](https://github.com/szaghi)
