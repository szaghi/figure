#!/usr/bin/env bash
# Run fpm on FIGURE with the native layer on the link line: lib/ as library directory and the platform libraries of
# the fobos varset of this platform (the single source of the link line), placed by scripts/check_sync.py --fpm-link.
# Usage: scripts/fpm.sh build | test | run --example figure_hello | ...   (any fpm command and options)
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ ! -f "$root/lib/libfigure_native.a" ]]; then
   echo "fpm.sh: lib/libfigure_native.a missing: run scripts/build_native.sh first" >&2
   exit 1
fi
# the library's sources: src/lib and the Fortran path's seams (src/paths/fortran/, szaghi/figure#15 §2, P26) in one
# directory, build/fpm-lib, fpm.toml's library source-dir (fpm takes one directory; the paths' seams share module names)
python3 "$root/scripts/check_sync.py" --fpm-tree
# the platform's macro (fobos' $OS_DEFINES: -D__APPLE__ on macOS, -D_WIN32 on Windows, none on Linux), by which the
# Fortran path's sources choose their system calls: gfortran predefines none. fpm adds FPM_FFLAGS to its own flags; a
# --flag on the command line replaces FPM_FFLAGS (nvfortran and ifx, which predefine the macros, need none)
os_defines="$(python3 "$root/scripts/check_sync.py" --os-defines)"
# and, as fobos' $CGNU, no contraction of a*b + c into an FMA (gfortran contracts by default where the target has
# FMA, as macOS's arm64 runners: the plots' coordinates, and with them the pictures, would differ from the x86-64 ones)
if [[ -n ${os_defines// /} ]]; then
   export FPM_FFLAGS="${FPM_FFLAGS:+$FPM_FFLAGS }$os_defines -ffp-contract=off"
fi
# writes lib/libfigure_platform.a (GNU ld: a linker script adding the platform libraries after fpm's objects) and
# prints what goes in --link-flag (macOS: the platform libraries and frameworks; elsewhere: the varset's lflags)
fpm_link="$(python3 "$root/scripts/check_sync.py" --fpm-link)"
# fpm relinks a program when its own objects change, not when a library on its link line does: a test, example or app
# binary older than the native layer (rebuilt by scripts/build_native.sh) would still run the old native code. Such
# binaries are removed, so that fpm links them again (after check_sync.py, which may have rewritten the last).
if [[ -d "$root/build" ]]; then
   for native in "$root"/lib/libfigure_native.a "$root"/lib/libSDL3.a "$root"/lib/libfigure_platform.a; do
      [[ -f "$native" ]] || continue
      stale="$(find "$root/build" -mindepth 3 -maxdepth 3 -type f -perm -u+x \
                    \( -path '*/test/*' -o -path '*/example/*' -o -path '*/app/*' \) ! -newer "$native" -print -delete)"
      [[ -z "$stale" ]] || echo "fpm.sh: $(printf '%s\n' "$stale" | wc -l | tr -d ' ') binaries older than" \
                                "lib/${native##*/} removed: fpm links them again" >&2
   done
fi
cmd="$1"; shift
exec fpm "$cmd" --link-flag "-L$root/lib $fpm_link" "$@"
