#!/usr/bin/env bash
# Platforms, Linux with Intel ifx (szaghi/figure#22): run from the repository root by fortran-toolchains' matrix.yml in
# its linux-oneapi gui image (ifx and the versions of the development machines, X11/Wayland headers, Xvfb, Mesa),
# under Xvfb. The same in a local container:
#   docker run --rm -v "$PWD":/src:ro ghcr.io/szaghi/fortran-toolchains:oneapi-2026.2-gui \
#     bash -c 'cp -a /src /w && cd /w && xvfb-run -a -s "-screen 0 1280x1024x24" bash scripts/ci/platform-ifx.sh'
set -euo pipefail

ifx --version
gcc --version | head -1

# the native layer with gcc: icx's default floating-point model is a fast one, the glyphs' rasterization would not be
# the goldens'
CC=gcc scripts/build_native.sh

# the Fortran libraries of fobos [dependencies], into src/third_party (figure_test_sibling_libs uses them; check_sync.py
# checks their closure)
fobis fetch

# the link line of this platform: fobos' varset against the static link line SDL reports
python3 scripts/check_sync.py

fobis build --mode tests-ifx
bash scripts/run_tests.sh

fobis build --mode figure-static-ifx

rm -rf mod obj exe
fobis build --mode examples-ifx

# -fpscomp logicals, as fobos' $CIFX: .true. is 1, the value of a C bool (fpm's ifx flags leave it -1); -fp-model
# precise, as fobos' ifx modes: the Fortran path's CPU renderer equal to the bit
scripts/fpm.sh test --compiler ifx --flag "-fpscomp logicals -fp-model precise"

# FIGURE as a plain fpm dependency of another project, compiled by ifx (the C by gcc); SDL3 from the native build
# (Ubuntu 24.04 has no SDL3 package)
scripts/fpm_consumer.sh --sdl-prefix . -- --compiler ifx --c-compiler gcc --flag "-fpscomp logicals"
