---
title: Architecture
---

# Architecture

```mermaid
flowchart TD
    USER["your Fortran program"] --> FIG["figure<br/>umbrella module"]
    FIG --> APP["figure_app<br/>app_object: window, frame loop, lazy redraw"]
    FIG --> IG["figure_imgui<br/>ig_* widgets"]
    FIG --> IP["figure_implot, figure_implot3d<br/>ip_*, ip3_* plots"]
    FIG --> MORE["figure_dock, figure_style, figure_texture, ...<br/>docking, styles and fonts, textures"]
    APP --> SEAMS["the seams, src/lib/*/<br/>app, canvas, editor, markdown, plot, hub, os, remote, ..."]
    IG --> SEAMS
    IP --> SEAMS
    MORE --> SEAMS
    SEAMS --> CORE["figure_core<br/>FIGURE's immediate-mode core (figure_ui_*)"]
    SEAMS --> HUB["the hub<br/>frame loop, input, themes, capture"]
    HUB --> REND["renderers<br/>OpenGL 3 (figure_render_gl3), CPU (figure_render_cpu)"]
    HUB --> REMOTE["remote server<br/>HTTP + WebSocket: the UI in a browser"]
    CORE --> REND
    HUB -->|"bind(C)"| SDL["SDL3 + OpenGL 3<br/>window, input, GL context, threads, processes"]
    CORE -->|"bind(C)"| CLEAVES["C leaves<br/>stb_truetype, stb_rect_pack, stb_image(_write), md4c, miniz"]
```

## One build

Since v0.9.0 FIGURE draws with its own Fortran core ([szaghi/figure#15](https://github.com/szaghi/figure/issues/15)):
the public API over Fortran ports of Dear ImGui, ImPlot, ImPlot3D, ImGuizmo, the code editor and the Markdown
renderer, on SDL3 and OpenGL 3 through `bind(C)` interfaces, with C only for stb, md4c and
miniz; its frame loop, renderers, remote server, processes and tasks are Fortran too. The Dear ImGui build, kept for
v0.9 as a fallback, has been removed, and with it every line of C++ (#15 P27): building FIGURE needs a Fortran and a
C compiler, and CMake for SDL3 ([Installation](install)). The public modules are in `src/lib`, the core and each seam
in a directory of its own below it (`src/lib/<seam>/`, [Contributing](contributing)).

## Layers

- **Fortran API** (`figure` and the modules it re-exports, `figure_testing` apart: [the modules](#the-modules)):
  Fortran arguments and kinds (`int32`, `real32`, `real64`, `logical`, `character(len=*)`), optional arguments,
  generic interfaces. The flag and enumerator constants keep Dear ImGui's and ImPlot's names and values
  (`ImGuiWindowFlags_*`, `ImPlotFlags_*`, ...): they live in FIGURE's own frozen modules `figure_cimgui_enums`,
  `figure_cimplot_enums` and `figure_cimplot3d_enums`.
- **Seams** (`src/lib/<seam>/`): the application layer, the canvas, the plots and 3-D plots, the gizmos, the
  code editor, the Markdown renderer, the file browser, the operating system's processes, tasks and files, the image
  files, the scope record, the 3-D views' rasterizer, the remote server, and the hub.
- **The core** (`figure_core`, over `src/lib/core/figure_ui_*`): what Dear ImGui does for FIGURE, in
  Fortran: windows, layout, widgets, tables, docking, navigation, the font atlas and the draw lists. Its structure is
  FIGURE's (integer handles, structures of arrays, no allocation per item per frame).
- **The hub** (`src/lib/hub/`): the frame loop in every mode, the input, the window's frame, the themes and
  the style engine, the pictures and the capture.
- **Platform**: SDL3 (window, input, display scale, OpenGL context, threads, processes) through `bind(C)` interfaces
  to its C API, and OpenGL 3 loaded at run time through SDL. Headless and remote modes open no window and do not start
  SDL (no `SDL_Init`): SDL3 serves them for its portable threads, locks and processes.
- **C leaves** (`native/*.c`, `third_party/`): stb_truetype and stb_rect_pack (the font atlas), stb_image and
  stb_image_write (image files, the remote mode's JPEG), md4c (the Markdown parser) and miniz (the remote mode's
  deflate), compiled into `libfigure_native.a` with the bundled fonts' data.

### Modes and renderers

The program draws the same way in the three modes; what differs is who turns the core's draw data into pixels:

| Mode | Started by | Draws the frame | Pictures (`save_image`, `test_capture`, `FIGURE_CAPTURE`) |
|---|---|---|---|
| window | `app%init` | the GPU, through SDL3 and the OpenGL 3 renderer (`figure_render_gl3`) | read back from the GPU |
| headless | `app%init_headless` | nothing: the draw data is built and dropped | the CPU renderer, `figure_render_cpu` |
| remote | `app%init_remote` | the browser: the draw lists go to the page, which draws them with WebGL | the CPU renderer, on the program's side |

FIGURE has two CPU rasterizers, which do different work:

- **The CPU renderer** (`src/lib/render/figure_render_cpu.F90`) draws a frame's draw data, the whole
  interface, as the OpenGL 3 renderer asks a GPU to; it runs only for a picture of headless or remote mode
  ([Screenshots and videos](capture#three-modes-two-renderers)).
- **The 3-D views' rasterizer** (`src/lib/view3d/`) draws a `view3d_object`'s meshes into an RGBA image, in
  every mode, window included; the image is then one texture in the draw data, which the GPU, the browser or the CPU
  renderer draws like any other ([Why a software renderer](view3d#why-a-software-renderer)).

### The modules

The modules `use figure` re-exports, and `figure_testing` (generated from their doc comments):

<!--@include: ./_generated/modules.md-->

## The boundary

Fortran calls only C functions, through `bind(C)` interfaces: SDL3's C API, the OpenGL functions loaded through
`SDL_GL_GetProcAddress` (called through procedure pointers), the C leaves (`fig_stbtt_*`, `fig_stbi_*`, `md_parse`,
`mz_compress2`, ...) and libc where SDL has nothing. No C++ is compiled or linked. The status codes (`FIG_OK`,
`FIG_ERR_*`, `figure_status`) keep the values they had at the C boundary of the Dear ImGui build;
`FIG_ERR_EXCEPTION` is never returned.

There is no link-time dependency on `libGL` or `opengl32`: every OpenGL function is loaded at run time.

## Lifecycle

The hub owns the lifecycle state (not initialized, window, headless, remote; frame open or not) and rejects
out-of-order calls with `FIG_ERR_STATE`. `app_object` mirrors only whether a frame is open, because `next_frame` must
know whether to close one before opening the next.

```mermaid
sequenceDiagram
    participant F as Fortran program
    participant A as app_object
    participant G as hub
    F->>A: init(title, w, h)
    A->>G: loop_init: SDL window, GL context, the core's and the plots' contexts
    loop every frame
        F->>A: next_frame()
        A->>G: loop_end_frame: render, draw, swap (if a frame is open)
        A->>G: loop_begin_frame: sleep if settled, poll events, new frame
        F->>F: ig_* / ip_* calls, own computation
    end
    F->>A: destroy()
    A->>G: loop_shutdown
```

## Builds

The native layer is built once by CMake (`scripts/build_native.sh`, `LANGUAGES C`): SDL3 from source (or the
system's shared SDL3 with fobos' varset `system-sdl3`), the C leaves and the bundled fonts' data, into static
libraries; no C++ compiler is looked for. The Fortran library is built by FoBiS or fpm, which only link
`figure_native`, `SDL3` and the platform's libraries (Linux: `dl pthread m`; fpm also links `figure_platform`).
`scripts/check_sync.py` checks that fobos and `fpm.toml` agree on those libraries and on the programs they build. The
fpm package compiles the C leaves itself and needs no CMake ([Installation](install)).

### The module files

A Fortran compiler writes a module file for each module, read by every compilation that uses it. nvfortran's lists
every module the module uses, the private uses included, and the compiler reads them all, recursively: a program made
of `use figure` alone read 218 module files, 224 MB, and took 6 seconds to compile at any optimization level
([#18](https://github.com/szaghi/figure/issues/18)). A module whose implementation uses much more than its interface
needs is therefore split: the module keeps its types, its constants and an interface for each procedure, the
procedures and the modules they use move to a submodule (`<module>_impl`). A use of the module reads its interfaces
only; a change in the submodule recompiles nothing that uses the module. So split: `figure_app`
(`src/lib/app/figure_app_impl.F90`), from 3.9 MB to 85 kB; `figure_texture` (`src/lib/image/figure_texture_impl.F90`),
from 1.5 MB to 22 kB. A table of parameters is written into the module file of its module: the bundled colormaps'
tables (2.8 MB, read by 72 module files) are in a submodule, `figure_plot_colormaps_bundled_tables`, generated with
their module by `scripts/gen_plot_colormaps.py`. The types an interface needs come from light modules: an item's style
and the plots' counters are in `figure_plot_spec`, out of `figure_plot_items`. In `src/lib/plot/`:
`figure_plot_style_editor` (from 1.5 MB to 3 kB; a use of it read 127 module files, 75 MB) and
`figure_plot_time_picker` (from 1.6 MB to 25 kB; 130 files, 78 MB) and `figure_plot_items` (from 2.1 MB to 0.3 MB;
150 files, 84 MB, now 8 files, 0.6 MB) and `figure_plot_colorbar` (from 1.6 MB to 10 kB; 111 files, 56 MB, now 2),
their procedures in `<module>_impl.F90`; and `figure_plot_series`
(`src/lib/figure_plot_series_impl.F90`: from 1.5 MB to 30 kB; 107 files, 54 MB, now one).

A split is kept only when nvfortran's front end writes no stale symbol into any program of `src/tests`: fort1 writes
some pointer types (of allocatable components) more than once in a program's symbol table, and the back end (fort2,
26.9 and 26.11) fixes only the last copy, so a symbol read in between keeps an element its numbering does not know. It
crashes with signal 11 or not depending on memory ([#20](https://github.com/szaghi/figure/issues/20)): a build that
passes proves nothing. Which components fall victim depends on the order the program reads its modules, so a split
anywhere moves them: `figure_plot_colormaps`' split made `figure_process`' log view's lines a victim,
`figure_plot_style`'s made three components of `figure_os_files`, `figure_os_browser` and StringiFor's regex;
`figure_plot_field`'s and `figure_plot_hooks`' brought the log view's back; `figure_plot_frame`'s made fort2 crash, and
`figure_implot`'s made `figure_os_browser`'s browser state a victim (48 symbols in one program). Those splits are not
made.

The 3-D family (#18 2.2) the same way: `figure_plot3d_style` (from 1.5 MB to 30 kB), `figure_plot3d_locators` (1.5 MB to
30 kB), `figure_gizmo` (1.7 MB to 20 kB), `figure_view3d` (1.7 MB to 60 kB; its bound procedures prefixed `v3d_`, the
bindings kept), `figure_view3d_raster` (1.7 MB to 0.7 MB) and `figure_implot3d` (1.8 MB to 1.7 MB: its interfaces need
`figure_plot3d_items`, whose module file stays heavy). Not made: `figure_plot3d_frame` (the submodule's array constants
break the modules that import it: nvfortran cannot find them, an internal compiler error), `figure_plot3d_items`
(nvfortran loses the interface of `pf3_spec` reached through `figure_implot3d`'s host) and `figure_view3d_native` (fort1
stops with signal 11). The check (fort1 on every program, then a scan of each symbol table)
is in szaghi/figure#18's phase 2 log.

The hub, the app layer and the modules most programs read (#18 2.3): `figure_ui_hub` (1.5 MB to 0.6 MB: its interfaces
keep `figure_ui_context`), `figure_os_process` (1.5 MB to 40 kB), `figure_hub_input` (1.5 MB to 10 kB),
`figure_hub_capture` (1.5 MB to 20 kB), `figure_scope_record` (1.6 MB to 0.6 MB), `figure_app_layer` (1.6 MB to 60 kB),
`figure_hub_text` (1.5 MB to 0.6 MB), `figure_hub_state` (0.7 MB to 40 kB), `figure_hub_loop` (1.6 MB to 50 kB; its
bind(C) link opener is `hl_open_in_shell` with the C name `open_in_shell`) and `figure_font_registry` (0.7 MB to 20 kB).
Not made: `figure_style_engine` (with its split nvfortran sees its public `style_color` in programs that do not import
it, so a program's own `style_color` no longer compiles), `figure_imgui` (its final procedure must stay in the module),
`figure_hub_leaves` and `figure_hub_textures` (fort2 stops with signal 11); `figure_hub_frame`, which stopped it too,
is split in the pass below.

The core's modules above `ui_context` (#18 2.4): `figure_core_widgets` (1.5 MB to 0.6 MB; a use of it read 83 module
files, 35 MB, now 24, 5 MB), and `figure_ui_widgets_value`, `figure_ui_items`, `figure_ui_stack`,
`figure_ui_widgets_figure`, `figure_ui_nav`, `figure_ui_widgets_text`, `figure_ui_clipper`: their interfaces need
`figure_ui_context`, so each module file stays near 0.55 MB and a use reads its 23 files (4 MB, from 5 to 17 MB before).
Not made: `figure_ui_window` and `figure_ui_dock` (`figure_ui_context` and `figure_cimgui_enums` each declare an
`ImGuiWindowFlags_DockNodeHost`, and in the submodule both are visible: ambiguous), `figure_ui_render` (fort2 stops with
signal 11), `figure_core_scope` (fort1 stops with signal 11). `ui_context`'s own type modules stay as they are.

A last pass on the modules left (#18 phase 2): `figure_hub_frame` (1.5 MB to 20 kB), `figure_canvas` (1.6 MB to 40 kB),
`figure_process` (1.5 MB to 50 kB; its bound procedures prefixed `pp_`), `figure_player` (1.5 MB to 10 kB),
`figure_editor` (1.3 MB to 50 kB), `figure_code_view` and `figure_code_diff` (1.3 MB to 0.6 MB each: their interfaces
need `figure_code_document`) and `figure_os_browser` (1.6 MB to 1.4 MB: its types need `figure_core_browser` and
StringiFor). A `use figure` now reads 171 module files, 78 MB (185 files, 97 MB before the pass). Tried again, still
not made: `figure_implot` (a stale symbol: `figure_ui_items`' records), `figure_plot_frame` (fort2 stops with signal
11), `figure_plot_hooks` (a stale symbol: `figure_process`' log view's lines), `figure_group` (a program's call of
`ig_end_disabled`, re-exported by `figure`, is compiled as the call of an external procedure: undefined at the link),
`figure_imgui` (its final procedure now stays in the module, but programs then see `ig_button`'s optional arguments as
required: `S-0186`).
The modules still unsplit that nvfortran does not block are read by few others (`scripts/mod_cost.py --rank`: under a
second each); they stay whole (D1).

The form the three compilers accept, nvfortran 26.9 deciding it:

- The bodies are written in full, `module subroutine NAME(...)` or `module function NAME(...) result(...)` with the
  declarations of their dummy arguments; the compiler checks them against the interface. nvfortran returns a wrong
  deferred-length character result from a body written `module procedure NAME`.
- The procedures a type binds carry a prefix of their module (`app_init`, bound as `init => app_init`): nvfortran
  refuses (`S-1056`), or stops with an internal error on, a separate module procedure whose name a module of the
  submodule's closure also has. The bindings, which are the API, keep their names.
- Procedures included from a file (`figure_finite.inc`) stay in the module with their generic interface: nvfortran
  stops with an internal error on a generic of a submodule that names them.
- A FINAL procedure stays in the module (nvfortran: a final subroutine must be a module procedure of the type's
  module), with the names it calls imported by the module under a local name (`os_process_release_m`); the submodule
  imports its own.
- Every name reaches the submodule by the submodule's own `use`, never by host association from the module's: a
  module's `use` keeps only the names the module itself needs. nvfortran compiles a call of a procedure the submodule
  reaches through its host's `use` as the call of an external procedure (undefined at the link).
- A module's private parameters that its interfaces do not need are the submodule's: nvfortran loses the interfaces of
  re-exported separate module procedures when their module also holds a character array parameter (found splitting
  `figure_implot`: `use figure` then called `ip_begin_plot` without one).
