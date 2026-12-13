#!/usr/bin/env bash
# Prove that FIGURE builds as a plain fpm dependency: a separate consumer project (scripts/fpm_consumer/) depends on
# FIGURE's self-contained package and `fpm run`s its headless test. The package is written here
# (scripts/fpm_package.py, a path dependency), or with --git it is a published one (a git dependency on its tag).
#
# Usage: scripts/fpm_consumer.sh [--sdl-prefix DIR] [--git URL --tag TAG] [--os-features] [-- FPM_OPTIONS...]
#   --git URL --tag TAG  depend on the package published at URL, tag TAG (scripts/fpm_publish.sh: vX.Y.Z-fpm)
#   --sdl-prefix DIR  SDL3 is not a system package here: take its library from DIR (DIR/lib; the repository root after
#                     scripts/build_native.sh). Otherwise the system's SDL3.
#   --os-features     write the package with its operating-system macros in the manifest (fpm_package.py
#                     --os-features, fpm 0.13 or newer); otherwise, on macOS and Windows, FPM_FFLAGS carries the macro
# The fetched sources (miniz; the licences of cimplot and cimplot3d) come from build/native/_deps
# (scripts/build_native.sh) or, without it, from the network.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sdl=""
git_url=""
git_tag=""
fpm_opts=()
os_features=0
while [[ $# -gt 0 ]]; do
   case "$1" in
      --sdl-prefix) sdl="$(cd "$2" && pwd)"; shift 2 ;;
      --) shift; fpm_opts=("$@"); break ;;
      --git) git_url="$2"; shift 2 ;;
      --tag) git_tag="$2"; shift 2 ;;
      --os-features) os_features=1; shift ;;
      -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
      *) echo "fpm_consumer.sh: unknown option $1" >&2; exit 2 ;;
   esac
done
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp -R "$root/scripts/fpm_consumer" "$work/consumer"
if [[ -n "$git_url" ]]; then
   [[ -n "$git_tag" ]] || { echo "fpm_consumer.sh: --git needs --tag" >&2; exit 2; }
   dep="git = \"$git_url\", tag = \"$git_tag\""
else
   opts=()
   [[ -d "$root/build/native/_deps/cimplot-src" ]] || opts=(--fetch) # no CMake tree here: download the pinned sources
   [[ $os_features -eq 0 ]] || opts+=(--os-features)
   python3 "$root/scripts/fpm_package.py" "$work/figure" ${opts[@]+"${opts[@]}"}
   dep="path = \"../figure\"" # fpm wants it relative
fi
sed -i.bak "s#path = \"FIGURE_PACKAGE\"#$dep#" "$work/consumer/fpm.toml" && rm -f "$work/consumer/fpm.toml.bak"
grep -q '^figure = ' "$work/consumer/fpm.toml" && grep '^figure = ' "$work/consumer/fpm.toml"
if [[ -n "$sdl" ]]; then # a static SDL3 (scripts/build_native.sh's) needs the threads library after it
   export FPM_LDFLAGS="${FPM_LDFLAGS:-} -L$sdl/lib -pthread"
fi
# the Fortran path chooses its system calls by _WIN32 and __APPLE__ (neither: Linux), which gfortran does not
# predefine (nvfortran and ifx do: the same definition again changes nothing); fpm passes FPM_FFLAGS to the package too
# (a caller's FPM_FFLAGS that already names it is left as it is)
if [[ $os_features -eq 0 ]]; then
   case "$(uname -s)" in
      Darwin) os_macro="-D__APPLE__" ;;
      MINGW*|MSYS*|CYGWIN*) os_macro="-D_WIN32" ;;
      *) os_macro="" ;;
   esac
   if [[ -n "$os_macro" && " ${FPM_FFLAGS:-} " != *" $os_macro "* ]]; then
      export FPM_FFLAGS="${FPM_FFLAGS:-} $os_macro"
   fi
fi
cd "$work/consumer"
fpm run --profile release ${fpm_opts[@]+"${fpm_opts[@]}"} | tee "$work/run.log"
grep -q '^consumer: ok' "$work/run.log"
