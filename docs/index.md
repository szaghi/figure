---
layout: home

hero:
  name: FIGURE
  text: Immediate-mode GUIs from Fortran
  tagline: "Fortran Immediate-mode GUI for User interfaces, Rendering and Exploration: Interactive windows, widgets and plots for Fortran programs, on Linux, macOS and Windows, with gfortran, nvfortran and Intel ifx. No widget objects, handles or callbacks: the interface is declared every frame, and its state is the program's own variables. Since v0.9.0 FIGURE draws with its own Fortran core on SDL3 and OpenGL 3, Dear ImGui's, ImPlot's and ImPlot3D's behaviour ported to Fortran."
  image:
    light: /logo.svg
    dark: /logo-dark.svg
    alt: FIGURE (Fortran Immediate-mode GUI for User interfaces, Rendering and Exploration), a window and its plot drafted with a brush, signed with a vermilion seal carved F
  actions:
    - theme: brand
      text: Quick start
      link: /guide/
    - theme: alt
      text: Tutorial
      link: /manual/
    - theme: alt
      text: Cookbook
      link: /manual/cookbook
    - theme: alt
      text: Reference
      link: /guide/features
    - theme: alt
      text: API
      link: /api/
    - theme: alt
      text: Showcase
      link: /guide/showcase
    - theme: alt
      text: View on GitHub
      link: https://github.com/szaghi/figure

features:
  - icon:
      light: /icons/immediate.svg
      dark: /icons/immediate-dark.svg
      width: 44
      height: 44
    title: Immediate mode
    details: "The interface is a block of code run every frame. A widget call draws the widget and returns what the user did with it this frame; there is no widget tree to build, update or tear down."
    link: /guide/why
    linkText: Why immediate mode
  - icon:
      light: /icons/variables.svg
      dark: /icons/variables-dark.svg
      width: 44
      height: 44
    title: No handles, no callbacks, no target
    details: "Widget values are your own variables, updated in place. Nothing is registered, nothing is stored across calls, and no actual argument needs the target attribute."
    link: /guide/widgets
    linkText: Widgets
  - icon:
      light: /icons/arrays.svg
      dark: /icons/arrays-dark.svg
      width: 44
      height: 44
    title: Plots of Fortran arrays
    details: "Lines, scatter, bars, shaded areas, subplots with linked axes, logarithmic axes, heatmaps with colour bars, 3-D plots and GPU textures, read from real32 or real64 arrays in place, without copies."
    link: /guide/plots
    linkText: Plots
  - icon:
      light: /icons/lazy.svg
      dark: /icons/lazy-dark.svg
      width: 44
      height: 44
    title: Lazy redraw
    details: "Once the interface settles, the loop sleeps until input arrives or a refresh period elapses: an idle window costs about 0.4 % of one core. request_frames keeps it drawing while a computation advances."
    link: /guide/frame-loop
    linkText: The frame loop
  - icon:
      light: /icons/browser.svg
      dark: /icons/browser-dark.svg
      width: 44
      height: 44
    title: In a web browser
    details: "app%init_remote() serves the same interface to a browser, behind an access token: no display or GPU on the program's side, a cluster node through an SSH tunnel. Unchanged frames are not sent; frames are capped and compressed when the link is slow."
    link: /guide/remote
    linkText: Remote mode
  - icon:
      light: /icons/forms.svg
      dark: /icons/forms-dark.svg
      width: 44
      height: 44
    title: Forms, menus and dialogs
    details: "Text and numeric fields bound to your variables, drop-down lists, tables, tabs; menu bars and keyboard shortcuts; popups, modals, a question before quitting and the system's file dialogs; a code editor and Markdown help pages."
    link: /guide/menus
    linkText: Menus and popups
  - icon:
      light: /icons/docking.svg
      dark: /icons/docking-dark.svg
      width: 44
      height: 44
    title: Docking and styles
    details: "Windows dock into one another as tabs and splits, layouts set by the program or arranged by the user, saved and loaded at run time. Seven built-in styles (seal, paper for publication, high-contrast, ...), every colour and size by name, theme files, fonts."
    link: /guide/styles
    linkText: Styles
  - icon:
      light: /icons/built.svg
      dark: /icons/built-dark.svg
      width: 44
      height: 44
    title: Built with it
    details: "Tools for a CFD solver: a run checker following hundreds of history files and two input editors, each in a window or a browser; 3-D views of meshes coloured by fields, with gizmos that move a clipping plane or a probe."
    link: /guide/showcase
    linkText: Showcase
  - icon:
      light: /icons/tests.svg
      dark: /icons/tests-dark.svg
      width: 44
      height: 44
    title: Headless tests
    details: "app%init_headless creates the contexts without a window or a GPU; the figure_testing module clicks, drags and types frame by frame, so the interface's logic is tested in CI as it is. FIGURE's CPU renderer draws the pictures, compared with goldens."
    link: /guide/testing
    linkText: Headless testing
  - icon:
      light: /icons/build.svg
      dark: /icons/build-dark.svg
      width: 44
      height: 44
    title: FoBiS and fpm
    details: "Fortran calls C only, through bind(C). The native layer is built by CMake for FoBiS, or compiled by fpm itself from the package each release publishes (vX.Y.Z-fpm); the installer puts the library behind pkg-config and CMake."
    link: /guide/install
    linkText: Install
---

<script setup>
import { withBase } from 'vitepress'
import { VPTeamMembers } from 'vitepress/theme-without-fonts'

const authors = [
  {
    avatar: 'https://github.com/szaghi.png',
    name: 'Stefano Zaghi',
    title: 'Chief Yak Shaver & Serial Library Resurrector',
    desc: 'Declared the interface anew every frame, then had to teach an idle window to sleep, a browser to draw it and a test to click it.',
    links: [{ icon: 'github', link: 'https://github.com/szaghi' }],
  },
]
</script>

## See it running

<Media name="hello" video alt="figure_hello: a check box starts the animation, a slider changes the frequency of the plotted wave, a button counts clicks" caption="exe/examples/figure_hello: a check box, a slider and a button bound to Fortran variables, and a plot of a Fortran array" />

## Quick start

A window, a slider and a plot that follows it, the program of the README (`docs/examples/src/readme.F90`):

<<< @/examples/src/readme.F90{fortran}

Build it from the sources, install the latest release, or add FIGURE to the dependencies of your project:

::: code-group

```bash [From the sources]
git clone https://github.com/szaghi/figure && cd figure
fobis fetch                                                   # once: the nine Fortran libraries of fobos, in src/third_party/
fobis build --mode figure-static-gnu                          # the native layer (CMake) first, then lib/libfigure.a
fobis build --mode tests-gnu && bash scripts/run_tests.sh     # the headless tests
```

```bash [One-line installer]
# the latest release, built with gfortran (--nvidia, --intel), into ~/.local, usable through pkg-config
curl -fsSL https://github.com/szaghi/figure/releases/latest/download/install.sh | bash -s -- --gnu
```

```ini [FoBiS dependency]
[dependencies]
deps_dir = .fobis_deps
figure   = https://github.com/szaghi/figure :: branch=main :: use=fobos :: mode=figure-static-gnu
```

```toml [fpm dependency]
[dependencies]
figure = { git = "https://github.com/szaghi/figure", tag = "v0.8.0-fpm" }
```

:::

With FIGURE installed (`PKG_CONFIG_PATH` as the installer prints it):

```bash
gfortran readme.F90 $(pkg-config --cflags --libs figure) -o readme
```

The [one-line installer](./guide/install#the-one-line-installer) installs into `~/.local` and prints the line that
compiles a program against it; a FoBiS project links the native layer as [In a fobos](./guide/install#in-a-fobos)
shows, and the fpm package needs SDL3 from the system ([FIGURE as an fpm
dependency](./guide/install#figure-as-an-fpm-dependency)). The [tutorial](./manual/) goes from a first window to a
finished application, a solver studio; the [cookbook](./manual/cookbook) answers one task per recipe; the
[reference](./guide/features) lists every public procedure, the [API](/api/) every argument.

## Gallery

<div class="fig-gallery">
<figure class="fig-media"><a :href="withBase('/guide/images')"><img :src="withBase('/media/mandelbrot.png')" alt="The Mandelbrot explorer: an iterations slider over a plot of the seahorse valley, computed in Fortran and shown as a texture" loading="lazy"></a><figcaption>An explorer: ImPlot zooms, Fortran computes the image, a texture shows it</figcaption></figure>
<figure class="fig-media"><a :href="withBase('/manual/tutorial/04-live')"><img :src="withBase('/media/tut04_live.png')" alt="A Jacobi iteration converging while its solution and residual history are plotted" loading="lazy"></a><figcaption>A live computation: the solver runs inside the frame loop</figcaption></figure>
<figure class="fig-media"><a :href="withBase('/guide/showcase')"><img :src="withBase('/media/showcase_xall_gui.png')" alt="A CFD solver's case window: a toolbar of workspaces, the input sections, a section's parameters with their defaults, the case files and the help" loading="lazy"></a><figcaption>Built with it: a solver's case, its input, files and runs in one window</figcaption></figure>
<Media name="cb_items" alt="One plot with a shaded band, a line, markers, bars and an area to zero" caption="Lines, scatter, bars and shaded areas in one plot" />
<Media name="remote" alt="The same interface drawn by a web browser at localhost:8080" caption="Remote mode: the program on a cluster node, the UI in a browser" />
<Media name="gallery-cycle" video alt="One program switching through the seven built-in styles" caption="Seven built-in styles, or a theme file of your own" />
<Media name="cb_dock" video alt="A window dragged by its title bar docks as a tab" caption="Docking: the user rearranges the windows" />
<Media name="cb_view3d" alt="A slender body with its grid lines, coloured by a field, a view's buttons and the probed cell's value above it" caption="3-D views: a mesh coloured by a field, probed by the mouse" />
<Media name="plot3d" alt="Three 3-D plots side by side, each in a box with grid planes and labelled axes" caption="3-D plots: lines, scatter, surfaces and meshes over labelled axes" />
</div>

Every picture on this site is a recording of the program it describes, made by `scripts/docs_media.py`: the frames
are the program's own back buffer, captured with `FIGURE_CAPTURE` and driven by a scripted mouse, in FIGURE's default
[style](./guide/styles), `seal`.

## Status

FIGURE v0.9.0 is released (2026-12-16). It is used by tools for a CFD solver ([showcase](./guide/showcase)): forms,
menus and dialogs, docking layouts, icons and workspace toolbars, plots for live checks. CI runs on Linux, macOS and
Windows with gfortran and on Linux with nvfortran and Intel ifx, and opens a real window on the three systems. FIGURE
is not a retained-mode toolkit, has no windows outside the main one (multi-viewports), and its raw C bindings are
internal ([what it is not](./guide/#what-it-is-not)). The API can still change before v1.0 ([roadmap](./guide/roadmap)).

## Authors

<VPTeamMembers size="medium" :members="authors" />

Contributions are welcome: see the [Contributing](./guide/contributing) page.

## License

FIGURE is available under the following license:

| License | SPDX | File |
|---|---|---|
| MIT | `MIT` | [LICENSE.mit.md](https://github.com/szaghi/figure/blob/main/LICENSE.mit.md) |

A program built with FIGURE links SDL3 (zlib), stb, md4c and miniz (MIT), and embeds the IBM Plex Sans font
(OFL-1.1) and the Lucide icons (ISC); its Fortran core is a port of Dear ImGui, ImPlot and ImPlot3D (MIT), which the
native layer also compiles for the Dear ImGui build: see
[THIRD_PARTY.md](https://github.com/szaghi/figure/blob/main/THIRD_PARTY.md) for what a program built with FIGURE must
carry when it is distributed.

© [Stefano Zaghi](https://github.com/szaghi)
