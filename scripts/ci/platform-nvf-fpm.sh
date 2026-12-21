#!/usr/bin/env bash
# Platforms, Linux with nvfortran, fpm (szaghi/figure#22): run from the repository root by fortran-toolchains'
# matrix.yml in its linux-nvhpc gui image, with the distribution's gfortran installed first (the workflow's
# apt-packages). Locally:
#   docker run --rm -v "$PWD":/src:ro ghcr.io/szaghi/fortran-toolchains:nvhpc-26.9-gui \
#     bash -c 'apt-get update && apt-get install -y gfortran && cp -a /src /w && cd /w && \
#              xvfb-run -a -s "-screen 0 1280x1024x24" bash scripts/ci/platform-nvf-fpm.sh'
set -euo pipefail

nvfortran --version
fpm --version | head -1
CC=gcc scripts/build_native.sh

# the consumer's package (scripts/fpm_package.py) is made from src/third_party
fobis fetch

# with --flag fpm drops its own nvfortran flags, -Mbackslash among them: given back, with fobos' -Munixlogical (.true.
# is 1, the value of a C bool; also passed to the link by fpm), -mp (thread-safe I/O, for the tasks) and -Mnofma (the
# Fortran path's pictures equal to the bit, as fobos' nvfortran modes)
scripts/fpm.sh test --compiler nvfortran --flag "-Mbackslash -Munixlogical -mp -Mnofma"

# FIGURE as a plain fpm dependency of another project; Ubuntu 24.04 has no SDL3 package, so the static SDL3 the native
# build installed (lib/, include/) stands in for it. With nvfortran, and with the distribution's gfortran (13 on
# Ubuntu 24.04): a guard on the gfortrans before 16, which do not export a private module procedure to a submodule
# compiled apart (szaghi/figure#19 G5)
scripts/fpm_consumer.sh --sdl-prefix . -- --compiler nvfortran --flag "-Mbackslash -Munixlogical -mp -Mnofma"
gfortran --version | head -1
scripts/fpm_consumer.sh --sdl-prefix . -- --compiler gfortran
