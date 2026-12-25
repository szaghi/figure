---
title: FIGURE and other toolkits
---

# FIGURE and other toolkits

Fortran has more graphics libraries than ever, most of them new in 2026. They do different jobs, so the question
is not which one is best but which one does the job you have. This page sorts them by job, says where each one is
stronger than FIGURE, and where FIGURE is the one to choose.

The facts below were read from each project's repository or site on 2026-12-18; "claims" marks what a project says
of itself that FIGURE has not tested. Projects change quickly: follow the links for their current state, and report a
mistake as an issue.

## FIGURE and foresight

FIGURE has a companion by the same author: [foresight](https://github.com/szaghi/foresight), gnuplot's plots from pure
Fortran. The two divide the work:

| | FIGURE | foresight |
|---|---|---|
| What | interactive windows, widgets and plots, immediate mode | plots and figures with gnuplot's semantics, from a program or a gnuplot script |
| Output | a window, a web browser (remote mode), headless pictures; PNG; a plot saved as foresight's SVG, PDF, cairolatex | an interactive HTML page per plot, SVG, PDF, cairolatex, text in the terminal |
| Live data | every frame, millions of points, series in GPU memory | the page or the terminal drawn again while a job writes (`--watch`) |
| For | tools around a running program: monitors, input editors, explorers | the picture in the paper and the report, gnuplot scripts you already have |
| Needs | a Fortran and a C compiler (SDL3) | a Fortran compiler |

So compare FIGURE with the interactive toolkits below, and foresight with the plotting libraries. The two are wired
together: FIGURE draws foresight's figures inside its windows, zoomable and following their data
([foresight's figures](foresight)), and saves its own plots as foresight figures for a paper, every point and the zoom
as shown ([saving a plot](plots#saving-a-plot-for-a-paper)).

## By job

| You need | Look at |
|---|---|
| a figure for a paper, from arrays or a script | foresight, [fplotlib](https://github.com/fortran-lang/fplotlib), [fortplot](https://github.com/lazy-fortran/fortplot), [pyplot-fortran](https://github.com/jacobwilliams/pyplot-fortran) (through Python), [giza](https://github.com/danieljprice/giza), [DISLIN](https://www.dislin.de/), [PLplot](https://plplot.sourceforge.net/) |
| a plot in a Jupyter notebook | fplotlib with [LFortran](https://lfortran.org/)'s kernel |
| a live plot of a running program, and controls to steer it | FIGURE; foresight's `--watch` for a plot without controls |
| a desktop application with the system's look | [gtk-fortran](https://github.com/vmagnin/gtk-fortran), [qt-fortran](https://github.com/jacobwilliams/qt-fortran) |
| a Windows application | [Winteracter](https://www.winteracter.uk/), [ClearWin+](https://www.silverfrost.com/) (FTN95), Intel QuickWin, the toolkits above |
| an interface on a cluster node with no display | FIGURE's [remote mode](remote); foresight's HTML pages and terminal plots |
| a large 3-D simulation explored at scale, in situ | [ParaView Catalyst](https://www.kitware.com/catalyst-2-language-wrappings/), [VisIt libsim](https://github.com/visit-dav/visit) |
| games, or graphics of your own on a window | [fortran-raylib](https://github.com/interkosmos/fortran-raylib), [fortran-sdl3](https://github.com/interkosmos/fortran-sdl3), [glf90w](https://github.com/gadjalin/glf90w) and [glad-fortran](https://github.com/gadjalin/glad-fortran) |

## Interactive toolkits

| | Model | How it reaches Fortran | Platforms | Licence |
|---|---|---|---|---|
| **FIGURE** | immediate mode: windows, widgets, 2-D and 3-D plots | Fortran, calling C (SDL3) through `bind(C)`; no C++ | Linux, macOS, Windows; gfortran, nvfortran, ifx (tested) | MIT |
| [gtk-fortran](https://github.com/vmagnin/gtk-fortran) | retained mode: GTK 4 widgets, Cairo drawing; PLplot in its examples | generated `bind(C)` interfaces to GTK's C API | Linux, macOS, Windows; gfortran, ifx and flang (claims) | GPL-3.0 with the GCC runtime library exception |
| [qt-fortran](https://github.com/jacobwilliams/qt-fortran) | retained mode: Qt 6 widgets, painting, an OpenGL widget | object-oriented Fortran over a C++ layer | Linux, macOS, Windows (its CI); gfortran, ifx (claims) | MIT |
| [wxFortran](https://github.com/jacobwilliams/wxFortran) | retained mode: wxWidgets 3.3 | a C++ layer | not Windows (its README) | MIT |
| [Winteracter](https://www.winteracter.uk/) | retained mode: dialogs, menus, graphics, plotting | a Fortran library | Windows; Linux and macOS through Motif | free of charge since 2026 |
| [fortran-raylib](https://github.com/interkosmos/fortran-raylib) | immediate-mode drawing and input (games), no widget library | handwritten `bind(C)` interfaces | gfortran, flang (claims) | ISC |

What each does better than FIGURE:

- **gtk-fortran and qt-fortran** draw the system's own widgets: they look and behave like the other applications on
  the desktop, and screen readers can read them. FIGURE draws its own pixels: a FIGURE interface looks the same on
  every platform, and exposes nothing to assistive technologies. gtk-fortran has been developed since 2011 and is the
  most proven of all; a CAD application is being built on qt-fortran. A program built like a desktop application, with
  many dialogs and little live data, is often better served by them.
- **Winteracter** has decades of Windows applications behind it.
- **fortran-raylib** and the SDL and GLFW bindings give direct access to the window and the GPU, with nothing in
  between.

Where FIGURE is the one to choose:

- **The interface is code next to the computation.** No widget objects, handles or callbacks; a widget's value is the
  program's own variable ([Why immediate mode](why)). Retained-mode toolkits need callbacks, which Fortran expresses
  poorly.
- **Live data.** A plot reads the program's arrays in place at every frame, decimates large series, and can read series
  in GPU memory ([Plots](plots#series-on-a-device)); a window at rest costs about 0.4 % of one core
  ([Performance](performance)).
- **No display needed.** The same program serves its interface to a web browser from a cluster node, through an SSH
  tunnel ([Remote mode](remote)); and runs headless in tests, with scripted input and pictures compared with goldens
  ([Testing](testing)).
- **nvfortran.** FIGURE is tested with nvfortran on every release; none of the open-source toolkits above says in its
  README that it supports it.
- **No C++.** Nothing to match between the Fortran compiler and a C++ toolchain, on any platform.

What FIGURE costs:

- The interface is described again at every frame: cheap with [lazy redraw](frame-loop#lazy-redraw), but a different
  way of writing a program from the toolkits above.
- Its look is its own, not the system's ([Styles](styles)), and it has no accessibility support.
- It is young (first release November 2026) and has one maintainer; flang and LFortran are not tested.

## Plotting libraries

For the comparison with plotting libraries, see foresight's own pages. In short: foresight follows gnuplot, and runs
your gnuplot scripts unchanged; [fplotlib](https://github.com/fortran-lang/fplotlib) follows matplotlib's API and
targets LFortran and Jupyter as well as gfortran, flang and ifx; [fortplot](https://github.com/lazy-fortran/fortplot)
is another pure-Fortran library in matplotlib's style; [pyplot-fortran](https://github.com/jacobwilliams/pyplot-fortran),
[ogpf](https://github.com/kookma/ogpf) and [fplot](https://github.com/jchristopherson/fplot) write scripts for
matplotlib or gnuplot and run them; [giza](https://github.com/danieljprice/giza) (LGPL-3.0) replaces PGPLOT;
[DISLIN](https://www.dislin.de/) and [PLplot](https://plplot.sourceforge.net/) (last release 5.15.0, 2019) are the
long-standing libraries. None of them opens a window that a program keeps updating while it runs, which is where FIGURE
starts.

## In-situ visualization

[ParaView Catalyst](https://www.kitware.com/catalyst-2-language-wrappings/) and
[VisIt libsim](https://github.com/visit-dav/visit) hand a running simulation's meshes to ParaView or VisIt, across
all its MPI ranks: their volume rendering, filters and scale are beyond FIGURE's. FIGURE's [3-D views](view3d) show a
mesh coloured by a field with clipping planes and probes, rendered on the CPU, for the meshes a tool around a solver
inspects, not for the whole simulation.
