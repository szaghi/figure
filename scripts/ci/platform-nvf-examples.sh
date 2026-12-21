#!/usr/bin/env bash
# Platforms, Linux with nvfortran, the examples and a real window (szaghi/figure#22): run from the repository root by
# fortran-toolchains' matrix.yml in its linux-nvhpc gui image, under its Xvfb (1280x1024, 24-bit; xvfb-run's default
# screen is 640 x 480, 8-bit), OpenGL by Mesa (llvmpipe). The frames go to window-frames/, which the workflow uploads.
# Locally:
#   docker run --rm -v "$PWD":/src:ro ghcr.io/szaghi/fortran-toolchains:nvhpc-26.9-gui \
#     bash -c 'cp -a /src /w && cd /w && xvfb-run -a -s "-screen 0 1280x1024x24" bash scripts/ci/platform-nvf-examples.sh'
set -euo pipefail

nvfortran --version
CC=gcc scripts/build_native.sh
fobis fetch
fobis build --mode examples-nvf

# figure_hello in a window, its frames captured and checked
python3 scripts/window_check.py --out window-frames
