---
title: Contributing
---

# Contributing

FIGURE is at v0.10.1; the API can still change before v1.0 ([roadmap](roadmap)).

## Reporting issues

- Open a ticket on the repository's GitHub Issues page.
- Describe the problem with the steps to reproduce it, the compiler and its version, the platform, and for display
  problems the SDL video driver and the OpenGL renderer (`glxinfo -B` on Linux).

## Before a pull request

```bash
fobis fetch                                                      # once: the Fortran libraries (src/third_party/)
fobis build --mode tests-gnu-debug && exe/figure_test_headless   # runtime checks and FPE traps
fobis build --mode tests-nvf && exe/figure_test_headless         # rm -rf exe first when switching compilers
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
gfortran, Linux), and after a push to `main` the site publishes the [coverage
report](https://szaghi.github.io/figure/guide/coverage-analysis): the lines executed in each source file, with a page
per file. The report (`docs/guide/coverage-analysis.md`, `docs/guide/*.gcov.md`) is written by FoBiS's gcov analyzer
and the badge's percentage (`docs/public/coverage.json`) by `scripts/compute-coverage.sh`; they are CI outputs, not in
the repository. The same rule run locally writes them into `docs/guide`.

## Rules of the code base

- **Two builds, one truth.** fobos is the primary build; `fpm.toml` mirrors it. A new program under `src/examples` or
  `src/tests`, or a change of the native link libraries, goes into both: `scripts/check_sync.py` (`fobis rule --ex
  sync`) fails otherwise.
- **C only, through `bind(C)`.** Fortran calls C functions only: SDL3's C API, OpenGL through procedure pointers
  loaded by SDL, libc, and the C leaves of `native/` (`figure_stb_truetype.c`, `figure_stb_image.c`,
  `figure_stb_image_write.c`, over `third_party/stb`; md4c; miniz) with `figure_font_data.c`, the bundled fonts' bytes,
  generated at build time (by `native/CMakeLists.txt`, and by `scripts/fpm_package.py` for the fpm package). The
  build has no C++: CI's `fortran-path` job fails if a program or `lib/libfigure_native.a` defines or references a C++
  symbol.
- **Status codes** are defined in `src/lib/figure_status.F90`.
- **Frozen modules.** `src/lib/figure_cimgui_enums.F90`, `figure_cimgui_core_enums.F90`, `figure_cimplot_enums.F90`
  and `figure_cimplot3d_enums.F90` hold the public constants with Dear ImGui's and ImPlot's names and values, and
  `src/lib/figure_im_types.F90` the layout types (`im_vec2`, `im_texture_ref`, `im_plot_rect`, ...): once generated,
  FIGURE's own source since #15 P27. A constant is added or changed by hand, never renumbered: programs store them.
- **Seams** ([#15](https://github.com/szaghi/figure/issues/15) §2). `src/lib` holds the public modules and
  what they share; the implementation of a seam (the core, the renderer, the plots, ...) lives in `src/lib/<seam>/`,
  the core in `src/lib/core/` (the seam modules in its `seam/` directory, over the Fortran core's `figure_ui_*`). fobos
  and fpm compile `src/lib` with its subdirectories (`scripts/fpm.sh` passes gfortran the platform's macro, fobos'
  `$OS_DEFINES`); the fpm package puts them in one directory, so `scripts/check_sync.py` fails when two files have the
  same name, as when two define the same module.
- **Recorded tests.** The tests of `src/tests/recorded/` check the core's internals against values and pictures
  recorded from it (`src/tests/recorded/figure_test_expect.F90`; the data in `src/tests/data/sbs/`), recorded on the last
  commit where they matched Dear ImGui and its C++ extensions to the bit. A change that alters a recorded value
  records it again (`FIGURE_EXPECT=record`) in a commit of its own, with the differences examined.
- **Pinned versions.** SDL3 and miniz are pinned in `native/CMakeLists.txt`; the stb and md4c sources are vendored
  unmodified in `third_party/`.
- **Build time.** nvfortran reads every module a module uses, its private uses included, so a `use` costs the size of
  the module files it reaches, about 25 ms per MB ([#18](https://github.com/szaghi/figure/issues/18)).
  `python3 scripts/mod_cost.py --mods exe/mod` lists, after an nvfortran build, each module's file size, the files and
  megabytes a `use` of it reads and how many module files list it; `--use NAME --mods exe/mod` times a one-line `use`;
  `--build MODE` times clean FoBiS builds of a mode (in a copy of the tree: it removes `exe/`), `--fpm COMPILER` clean
  fpm builds. A module whose implementation uses much more than its interface needs is split
  ([The module files](architecture#the-module-files)).
- **Module files under 1 MB.** A library module whose nvfortran module file passes 1 MB has its procedures in a
  submodule (`<module>_impl.F90`), or a line in `scripts/mod_cost_exempt.txt` with the reason it cannot (a split that
  makes nvfortran write stale symbols, [#20](https://github.com/szaghi/figure/issues/20), is not made).
  `python3 scripts/mod_cost.py --check --mods exe/mod` checks it after a `tests-nvf` build, as the Platforms workflow's
  nvfortran job does; a split is kept only when that build has no compiler crash and the stale-symbol check of #18's
  phase 2 finds none in the test programs.
- **Tests grow with bindings.** Every new widget or plot item gets a headless check driven by synthetic input, as in
  `src/tests/figure_test_headless.F90`.

## Fortran style

- One module per file under `src/lib`, `.F90`.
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

`python3 scripts/check_docs.py` (CI runs it with `--media`) checks the pages against the code: a new public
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
