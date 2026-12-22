#!/usr/bin/env bash
# Platforms, Linux with nvfortran, the tests (szaghi/figure#22): run from the repository root by fortran-toolchains'
# matrix.yml in its linux-nvhpc gui image (nvfortran and the versions of the development machines, X11/Wayland headers,
# Xvfb, Mesa), under Xvfb. nvfortran compiles FIGURE about ten times slower than gfortran: the tests, the examples
# (platform-nvf-examples.sh) and the fpm build (platform-nvf-fpm.sh) are three jobs side by side. Locally:
#   docker run --rm -v "$PWD":/src:ro ghcr.io/szaghi/fortran-toolchains:nvhpc-26.9-gui \
#     bash -c 'cp -a /src /w && cd /w && xvfb-run -a -s "-screen 0 1280x1024x24" bash scripts/ci/platform-nvf-tests.sh'
set -euo pipefail

nvfortran --version
gcc --version | head -1

# the native layer is C only (#15 P27), built with gcc
CC=gcc scripts/build_native.sh

# the Fortran libraries of fobos [dependencies], into src/third_party (figure_test_sibling_libs uses them; check_sync.py
# checks their closure)
fobis fetch

# the link line of this platform: fobos' varset against the static link line SDL reports
python3 scripts/check_sync.py

fobis build --mode tests-nvf
bash scripts/run_tests.sh

# the layout kept (szaghi/figure#18 2.5): no library module file over 1 MB unless scripts/mod_cost_exempt.txt says why
python3 scripts/mod_cost.py --check --mods exe/mod
