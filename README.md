<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)"  srcset="docs/public/logo-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/public/logo.svg">
  <img src="docs/public/logo.svg" alt="FIGURE, a window and its plot drafted with a brush, signed with a vermilion seal carved F" width="320">
</picture>

#### *Immediate-mode GUIs from Fortran*

### **F**ortran **I**mmediate-mode **G**UI for **U**ser interfaces, **R**endering and **E**xploration

> Interactive windows, widgets and plots for Fortran programs, on Linux, macOS and Windows, with gfortran, nvfortran
> and Intel ifx. No widget objects, handles or callbacks: the interface is declared every frame, and its state is the
> program's own variables. Since v0.9.0 FIGURE draws with its own Fortran core on SDL3 and OpenGL 3, Dear ImGui's,
> ImPlot's and ImPlot3D's behaviour ported to Fortran; the Dear ImGui build stays one release as a fallback.

[![Version](https://img.shields.io/github/v/release/szaghi/figure?label=version)](https://github.com/szaghi/figure/releases)
[![CI](https://github.com/szaghi/figure/actions/workflows/ci.yml/badge.svg)](https://github.com/szaghi/figure/actions/workflows/ci.yml)
[![Fortran](https://img.shields.io/badge/Fortran-modern-734f96?logo=fortran&logoColor=white)](https://fortran-lang.org/)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE.mit.md)

<div>
<table>
<tr>
<td><b>🔁 Immediate mode</b><br><sub>The interface is a block of code run every frame. A widget call draws the widget and returns what the user did with it this frame; there is no widget tree to build, update or tear down. <a href="https://szaghi.github.io/figure/guide/why">Why immediate mode</a></sub></td>
<td><b>🎚️ No handles, no callbacks, no target</b><br><sub>Widget values are your own variables, updated in place. Nothing is registered, nothing is stored across calls, and no actual argument needs the <code>target</code> attribute. <a href="https://szaghi.github.io/figure/guide/widgets">Widgets</a></sub></td>
</tr>
<tr>
<td><b>📈 Plots of Fortran arrays</b><br><sub>Lines, scatter, bars, shaded areas, subplots with linked axes, logarithmic axes, heatmaps with colour bars, 3-D plots and GPU textures, read from <code>real32</code> or <code>real64</code> arrays in place, without copies. <a href="https://szaghi.github.io/figure/guide/plots">Plots</a></sub></td>
<td><b>🌙 Lazy redraw</b><br><sub>Once the interface settles, the loop sleeps until input arrives or a refresh period elapses: an idle window costs about 0.4 % of one core. <code>request_frames</code> keeps it drawing while a computation advances. <a href="https://szaghi.github.io/figure/guide/frame-loop">The frame loop</a> · <a href="https://szaghi.github.io/figure/guide/performance">Performance</a></sub></td>
</tr>
<tr>
<td><b>🌐 In a web browser</b><br><sub><code>app%init_remote()</code> serves the same interface to a browser, behind an access token: no display or GPU on the program's side, a cluster node through an SSH tunnel. Unchanged frames are not sent; frames are capped and compressed when the link is slow. <a href="https://szaghi.github.io/figure/guide/remote">Remote mode</a></sub></td>
<td><b>📝 Forms, menus and dialogs</b><br><sub>Text and numeric fields bound to your variables, drop-down lists, tables, tabs; menu bars and keyboard shortcuts; popups, modals, a question before quitting and the system's file dialogs; a code editor and Markdown help pages. <a href="https://szaghi.github.io/figure/guide/menus">Menus and popups</a> · <a href="https://szaghi.github.io/figure/guide/editor">Code editor</a></sub></td>
</tr>
<tr>
<td><b>🪟 Docking and styles</b><br><sub>Windows dock into one another as tabs and splits, layouts set by the program or arranged by the user, saved and loaded at run time. Seven built-in styles (<code>seal</code>, <code>paper</code> for publication, <code>high-contrast</code>, ...), every colour and size by name, theme files, fonts. <a href="https://szaghi.github.io/figure/guide/docking">Docking</a> · <a href="https://szaghi.github.io/figure/guide/styles">Styles</a></sub></td>
<td><b>🔨 Built with it</b><br><sub>Tools for a CFD solver: a run checker following hundreds of history files and two input editors, each in a window or a browser; 3-D views of meshes coloured by fields, with gizmos that move a clipping plane or a probe. <a href="https://szaghi.github.io/figure/guide/showcase">Showcase</a> · <a href="https://szaghi.github.io/figure/guide/view3d">3-D views</a></sub></td>
</tr>
<tr>
<td><b>✅ Headless tests</b><br><sub><code>app%init_headless</code> creates the contexts without a window or a GPU; the <code>figure_testing</code> module clicks, drags and types frame by frame, so the interface's logic is tested in CI as it is. FIGURE's CPU renderer draws the pictures, compared with goldens. <a href="https://szaghi.github.io/figure/guide/testing">Headless testing</a></sub></td>
<td><b>📦 FoBiS and fpm</b><br><sub>Fortran calls C only, through <code>bind(C)</code>: SDL3, stb, md4c and miniz. The native layer is built by CMake for FoBiS, or compiled by fpm itself from the package each release publishes (<code>vX.Y.Z-fpm</code>, no C++ in it); the installer puts the library behind <code>pkg-config</code> and CMake. <a href="https://szaghi.github.io/figure/guide/install">Installation</a></sub></td>
</tr>
</table>
</div>

<table>
<tr>
<td width="33%"><a href="https://szaghi.github.io/figure/guide/images"><img src="docs/public/media/mandelbrot.png" alt="The Mandelbrot explorer: an iterations slider over a plot of the seahorse valley, computed in Fortran and shown as a texture"></a><br><sub><b>An explorer</b>: the plot zooms, Fortran computes the image, a texture shows it</sub></td>
<td width="33%"><a href="https://szaghi.github.io/figure/manual/tutorial/04-live"><img src="docs/public/media/tut04_live.png" alt="A Jacobi iteration converging while its solution and residual history are plotted"></a><br><sub><b>A live computation</b>: the solver runs inside the frame loop</sub></td>
<td width="33%"><a href="https://szaghi.github.io/figure/guide/showcase"><img src="docs/public/media/showcase_xall_gui.png" alt="A CFD solver's case window: a toolbar of workspaces, the input sections, a section's parameters with their defaults, the case files and the help"></a><br><sub><b>Built with it</b>: a solver's case, its input, files and runs in one window</sub></td>
</tr>
</table>

**[Full documentation](https://szaghi.github.io/figure/)**: [start](https://szaghi.github.io/figure/guide/) · [tutorial](https://szaghi.github.io/figure/manual/) · [cookbook](https://szaghi.github.io/figure/manual/cookbook) · [reference](https://szaghi.github.io/figure/guide/features) · [showcase](https://szaghi.github.io/figure/guide/showcase) · [API](https://szaghi.github.io/figure/api/)

</div>

---

## Quick start

```bash
git clone https://github.com/szaghi/figure && cd figure
fobis fetch                                                   # once: the nine Fortran libraries of fobos, in src/third_party/
fobis build --mode figure-static-gnu                          # the native layer (CMake) first, then lib/libfigure.a
fobis build --mode tests-gnu && bash scripts/run_tests.sh     # the headless tests
```

or download, build and install the latest release in one line, with its installer (gfortran here, `--nvidia` for
nvfortran, `--intel` for ifx; it installs into `~/.local` and prints the line your programs compile with; the
[installation page](https://szaghi.github.io/figure/guide/install#the-one-line-installer) has its options):

```bash
curl -fsSL https://github.com/szaghi/figure/releases/latest/download/install.sh | bash -s -- --gnu
```

as a FoBiS dependency, in the `fobos` of your project (`fobis fetch` builds FIGURE with its own fobos; your mode links
the native layer: [In a fobos](https://szaghi.github.io/figure/guide/install#in-a-fobos)):

```ini
[dependencies]
deps_dir = .fobis_deps
figure   = https://github.com/szaghi/figure :: branch=main :: use=fobos :: mode=figure-static-gnu
```

or as an fpm dependency, in your `fpm.toml`, through the self-contained package each release publishes (fpm compiles
the native layer; only SDL3 comes from the system):

```toml
[dependencies]
figure = { git = "https://github.com/szaghi/figure", tag = "v0.9.0-fpm" }
```

A window, a slider and a plot that follows it (`docs/examples/src/readme.F90`):

```fortran
!< readme, the example of README.md: a window, a slider and a plot that follows it.
program readme
!< readme, the example of README.md: a window, a slider and a plot that follows it.
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ig_slider, ip_begin_plot, ip_end_plot, ip_line

implicit none
type(app_object) :: app           !< Application.
real(real64)     :: x(200)        !< Abscissae.
real(real64)     :: frequency     !< Set by the slider.
integer(int32)   :: i             !< Counter.

x = [(0.05_real64 * i, i = 0, 199)]
frequency = 1.0_real64
call app%init('FIGURE', 800, 500)
do while (app%next_frame())                 ! the interface is declared every frame
   call ig_set_next_window(20.0_real64, 20.0_real64, 760.0_real64, 460.0_real64)
   if (ig_begin('Wave')) then
      if (ig_slider('frequency', frequency, 0.1_real64, 5.0_real64)) continue
      if (ip_begin_plot('sin(f x)', height=-1.0_real64)) then
         call ip_line('y', x, sin(frequency * x))
         call ip_end_plot()
      endif
   endif
   call ig_end()
enddo
call app%destroy()
endprogram readme
```

With FIGURE installed (`PKG_CONFIG_PATH` as the installer prints it):

```bash
gfortran readme.F90 $(pkg-config --cflags --libs figure) -o readme
```

The [tutorial](https://szaghi.github.io/figure/manual/) goes from a first window to a finished application, a solver studio; the
[cookbook](https://szaghi.github.io/figure/manual/cookbook) answers one task per recipe; the [reference](https://szaghi.github.io/figure/guide/features) lists every public
procedure, the [API](https://szaghi.github.io/figure/api/) every argument.

## Status

**Status:** v0.9.0, released 2026-12-16 ([changelog](CHANGELOG.md), [roadmap](https://szaghi.github.io/figure/guide/roadmap)); the API can still
change before v1.0. CI runs on Linux, macOS and Windows with gfortran and on Linux with nvfortran and Intel ifx, and
opens a real window on the three systems. Every picture of the documentation is recorded from the program it
describes.

## Authors

**[Stefano Zaghi](https://github.com/szaghi)**
> *Chief Yak Shaver & Serial Library Resurrector* — declared the interface anew every frame, then had to teach an idle window to sleep, a browser to draw it and a test to click it

## License

FIGURE is available under the following license:

| License | SPDX | File |
|---|---|---|
| MIT | `MIT` | [LICENSE.mit.md](LICENSE.mit.md) |

A program built with FIGURE links SDL3 (zlib), stb, md4c and miniz (MIT), and embeds the IBM Plex Sans font
(OFL-1.1) and the Lucide icons (ISC); its Fortran core is a port of Dear ImGui, ImPlot and ImPlot3D (MIT), which the
native layer also compiles for the Dear ImGui build: see [THIRD_PARTY.md](THIRD_PARTY.md) for what a program built
with FIGURE must carry when it is distributed.

© [Stefano Zaghi](https://github.com/szaghi)
