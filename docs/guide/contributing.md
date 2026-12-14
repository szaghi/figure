---
title: Contributing
---

# Contributing

FIGURE is at v0.8.0; the API can still change before v1.0 ([roadmap](roadmap)).

## Reporting issues

- Open a ticket on the repository's GitHub Issues page.
- Describe the problem with the steps to reproduce it, the compiler and its version, the platform, and for display
  problems the SDL video driver and the OpenGL renderer (`glxinfo -B` on Linux).

## Before a pull request

```bash
fobis fetch                                                      # once: the Fortran libraries (src/third_party/)
fobis build --mode tests-gnu-debug && exe/figure_test_headless   # runtime checks and FPE traps
fobis build --mode tests-nvf && exe/figure_test_headless         # rm -rf exe first when switching compilers
fobis build --mode tests-gnu-imgui --force-compile && bash scripts/run_tests.sh   # the -imgui fallback
scripts/fpm.sh test
fobis rule --ex sync                                             # fobos and fpm.toml in sync
python3 scripts/oracle_coverage.py --check                       # every public name and interaction checked
```

`scripts/oracle_coverage.py` measures the oracle (#15): which test programs and recordings check each public name and
each interaction class (click, drag, text editing, tables, docking, plot interaction, the 3-D view, ...), by picture
(a golden of `src/tests/data`, a recording `docs_media.py --check` compares) and by behaviour (a test program). A test
claims the classes it exercises with a line `! oracle: <class>` (`<class>:picture` when its golden is captured after the
interaction), a recording with `# oracle: <class>`; the script verifies each claim against the code. Without
`--check` it writes the matrix, `docs/guide/_generated/oracle-coverage.md`; with it, CI fails on a name or a class that
nothing checks and that no exemption in the script explains, and on a matrix that is not current.

CI runs the tests with coverage on every push (`fobis rule --ex makecoverage-analysis`: the `tests-gnu-debug` mode,
the Fortran path, gfortran, Linux), and after a push to `main` the site publishes the [coverage
report](https://szaghi.github.io/figure/guide/coverage-analysis): the lines executed in each source file, with a page
per file. The report (`docs/guide/coverage-analysis.md`, `docs/guide/*.gcov.md`) is written by FoBiS's gcov analyzer
and the badge's percentage (`docs/public/coverage.json`) by `scripts/compute-coverage.sh`; they are CI outputs, not in
the repository. The same rule run locally writes them into `docs/guide`.

## Rules of the code base

- **Two builds, one truth.** fobos is the primary build; `fpm.toml` mirrors it. A new program under `src/examples` or
  `src/tests`, or a change of the native link libraries, goes into both: `scripts/check_sync.py` (`fobis rule --ex
  sync`) fails otherwise.
- **Generated raw layer.** `src/lib/figure_cimgui*.F90`, `src/lib/figure_cimplot*.F90`,
  `native/figure_glue_generated.cpp`, `src/tests/figure_test_layout.F90` and `docs/guide/raw-bindings.md` are
  generated: never edit them. After changing `scripts/gen_bindings.py` or the pinned
  cimgui/cimplot, run `fobis rule --ex bindings` and commit the result; `fobis rule --ex bindings-check` (also run by
  CI) fails on drift.
- **C ABI only.** A cimgui/cimplot function is bound directly only if all its arguments are scalars, pointers or
  `ImVec2_c` (the generator decides); anything taking a larger structure by value goes through the glue. Glue functions are `extern "C"`,
  return a status, take strings as (pointer, length), and never let a C++ exception escape.
- **Status codes** are defined twice, in `native/figure_native.h` and `src/lib/figure_status.F90`: change both.
- **Layout types.** `src/lib/figure_im_types.F90` holds the `bind(C)` types with Dear ImGui's and ImPlot's layouts
  (`im_vec2`, `im_texture_ref`, `im_plot_rect`, ...), FIGURE's own: `figure_cimgui` and `figure_cimplot` re-export
  them, and `scripts/gen_bindings.py` fails if one no longer matches the metadata.
- **Two paths** ([#15](https://github.com/szaghi/figure/issues/15) §2). A seam the Fortran rewrite replaced (the core,
  the renderer, ...) has two implementations under the same module names, outside `src/lib`:
  `src/paths/fortran/<seam>/` (the Fortran path, which every default mode builds since P26) and
  `src/paths/imgui/<seam>/` (the path over Dear ImGui, the default up to v0.8, kept for one release as the fallback:
  the `-imgui` modes, `tests-gnu-imgui`, `tests-gnu-debug-imgui`, `examples-gnu-imgui`, `examples-gnu-traps-imgui`,
  `figure-static-gnu-imgui` and their nvf and ifx twins, with the flags the default modes had). fobos' `$PATH_FORTRAN`
  and `$PATH_IMGUI` name each path's directories; the two share `exe/`, so switching path needs `--force-compile` (or
  `rm -rf exe`), as switching compiler does. The fpm builds assemble `src/lib` and the Fortran path in one directory
  (`scripts/fpm.sh` passes gfortran the platform's macro, fobos' `$OS_DEFINES`). `scripts/check_sync.py` fails when a mode would compile a module twice. The Fortran path's core is
  implementation B (`src/paths/fortran/core/`: the seam modules in its `seam/` directory, fobos' `$SEAM_B`, over the
  Fortran core's `figure_ui_*`). Implementation A (`src/paths/imgui/core/`, over Dear ImGui, with `src/paths/core_a/`:
  the renderers' frame and textures, the style's commit, the hub's calls of the C++ loop in `figure_core_refloop`,
  the Dear ImGui bridges `figure_render_imgui` and `figure_style_imgui`) stays as the oracle of the side-by-side tests (`src/tests/fortran`, fobos' `$FORTRAN_ONLY`):
  `$PATH_FORTRAN_A` with the `-fortran-a` modes (`tests-{gnu,nvf,ifx}-fortran-a`, `tests-nvf-acc-fortran-a`,
  `examples-{gnu,nvf,ifx}-fortran-a`) builds the Fortran path on A, B's core compiled alongside and B's seam left out,
  into `exe-a/` (`bash scripts/run_tests.sh exe-a`; `bash docs/examples/build.sh --path fortran_a`, then
  `FIGURE_MEDIA_EXE=exe-a python3 scripts/docs_media.py --check`); the default and `-imgui` modes leave the
  side-by-side tests out. The side-by-side tests converted to recorded expectations (#15 P27, K12: B checked against
  values recorded from it where it equalled the oracle; [Recorded tests](testing#recorded-tests)) are in
  `src/tests/recorded` (fobos' `$RECORDED`), built by the default modes only; the tests of the Fortran path's own
  modules that never had an oracle are in `src/tests` (fobos' `$FORTRAN_PATH_ONLY`). The plot seam is `figure_implot`
  as a whole (`src/paths/imgui/plot/`; its path-independent part, where an item's arrays are read, is
  `src/lib/figure_plot_series.F90`): the Fortran plot frame grows in `src/paths/fortran/plot/` under its own module
  names until it replaces it. The 3-D seam likewise: `figure_implot3d` (`src/paths/imgui/plot3d/`; its
  path-independent checks `src/lib/figure_plot3d_series.F90`), the Fortran 3-D frame in `src/paths/fortran/plot3d/`.
- **Nothing above Dear ImGui on the Fortran path** ([#15](https://github.com/szaghi/figure/issues/15) G2). A program
  built by a default mode links Dear ImGui, SDL3, the backends and FIGURE's own glue, and none of ImPlot, ImPlot3D,
  ImGuizmo, ImGradient or TextEditor: the native glue reaches them only through objects a program links when it
  references them (`native/figure_implot_glue.cpp`, `figure_view3d_gizmo.cpp`, `figure_colormap.cpp`,
  `figure_editor.cpp`). `scripts/check_fortran_path_symbols.py` (CI, the `fortran-path` job, after the tests and the
  examples are built; `--self-test` checks its decisions) reads the symbols every program defines and fails on one of
  theirs (never run it on an `-imgui` build: those programs link them by design). Only the side-by-side tests of
  `src/tests/fortran` may link them, and only what their reference modules
  need (`figure_implot_ref`: ImPlot, ImPlot3D, ImGradient; `figure_implot3d_ref`: ImPlot3D, ImPlot): the C++ library
  is their oracle.
- **Nothing from `native/*.cpp` on the Fortran path** ([#15](https://github.com/szaghi/figure/issues/15) G3, in
  progress). `python3 scripts/check_fortran_path_symbols.py --native` lists, by unit of FIGURE's own C++
  (`native/figure_*.cpp`), how many of the path's programs link it and the entry points its Fortran sources bind there;
  the side-by-side tests are counted apart. CI reports it; with `--strict` it fails on any unit, which is G3's
  condition. `--report` lists, per program, whether it links Dear ImGui, the units it links and the entry points bound
  from Fortran it defines, by who calls them (`src/lib`, the path, the core's implementation A only, the tests);
  `--exe exe-a` checks the `-fortran-a` modes' programs (the side-by-side tests among them). The C files of K1 in `native/` (`figure_stb_truetype.c`, `figure_stb_image.c`,
  `figure_stb_image_write.c`) are not counted, nor is `figure_font_data.c`, the bundled fonts' bytes as data only,
  generated at build time (by `native/CMakeLists.txt`, and by `scripts/fpm_package.py` for the fpm package) and read
  by both the hub and the Fortran path (`src/lib/figure_font_bytes.F90`).
- **Pinned versions.** cimgui, cimplot and SDL3 are a matched set: do not bump one alone.
- **Tests grow with bindings.** Every new widget or plot item gets a headless check driven by synthetic input, as in
  `src/tests/figure_test_headless.F90`.

## Fortran style

- One module per file under `src/lib` (and `src/paths`), `.F90`.
- `!<` documentation comments (formal and FORD `docmark`), on the entity and on every dummy argument and local.
- Kinds from `iso_fortran_env` and `iso_c_binding` only (`int32`, `real64`, `c_int`, ...); literals with their kind
  (`1.0_real64`).
- `implicit none` everywhere; `intent` on every dummy argument.
- Joined end statements: `endif`, `enddo`, `endfunction`, `endmodule`.
- Three-space indentation.
- Never name a local `size` (nvfortran 26.9 internal compiler error, see [Known issues](known-issues)).
- No dummy argument aliases a part of another that the procedure changes (`call f(doc, doc%n)` with `f` changing
  `doc%n`, or one variable passed twice): the standard forbids it, and unoptimized gfortran reads the changed value.
  Pass a copy (`(doc%n)`, or a local). `python3 scripts/check_aliasing.py` (Checks) finds such calls, followed
  through the procedures they call; a call that is right all the same (two subscripts that never meet) carries
  `! alias-ok: <reason>`.

## Documentation

The pages live in `docs/` (VitePress). Every Fortran snippet shown in the tutorial and the cookbook is included from a
program in `docs/examples/src`, with marker comments: `!region NAME` ... `!endregion NAME` for a part shown on its
own, `!run ID COMMAND` for a run whose output is shown (headless programs only).

Every run is a test. A `!run` must exit with status 0: a `--test` or `--check` self-test that fails, or a crash, fails
`build.sh`. An example that ends with an error on purpose (an `error stop` shown in the pages) is marked
`!run-exit STATUS ID COMMAND` and must exit with exactly that status; its output ends with `[exit status STATUS]`.
`build.sh` goes through every run, then names each one that failed and its output file (written all the same, to be
read) and exits with status 1.

`python3 scripts/check_docs.py` (CI runs it with `--names --media`) checks the pages against the code: a new public
procedure needs a row in the [feature map](features), a `!<` doc comment, a sentence on the page that row links to and
a call in a program of `docs/examples/src`. It also checks that every table row has its header's cells, every internal
link and anchor exists and the generated pages are current; its docstring lists each check.

```bash
bash docs/examples/build.sh     # compile every example against src/lib, run the headless ones,
                                # regenerate docs/examples/snippets and docs/examples/output
cd docs && npm install && npm run docs:build
```

The [API section](/api/) documents every module, type and procedure from the source's doc comments, generated by
[formal](https://github.com/szaghi/formal) into `docs/api`: `npm run docs:api` (`formal generate --mirror-sources
--diagrams --project ford.md --output api`), which `npm run docs:dev` and `npm run docs:build` run first. The pages are
not in the repository: each build writes them from the sources it builds, so a change to the doc comments commits
the comments only.

Every picture of the site is recorded headless by FIGURE's CPU renderer from a `docs/media/<name>.rec`, and CI
renders each again and compares it with the committed poster ([The documentation's
recordings](capture#the-documentation-s-recordings)). A change that alters what a recorded program draws records it
again in the same commit:

```bash
fobis build --mode examples-gnu                    # figure_hello, figure_mandelbrot (the rest: build.sh)
python3 scripts/docs_media.py --check              # which pictures changed: <name>.new.png, <name>.diff.png
python3 scripts/docs_media.py --headless NAME      # record one again (its video too), then look at it
```
