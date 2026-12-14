#!/usr/bin/env bash
# Build and install FIGURE's native layer (ImGui, ImPlot, cimgui, cimplot, SDL3, glue) into <prefix>/lib.
#
# Usage: scripts/build_native.sh [--prefix DIR] [--build-type Release|Debug] [--system-sdl3] [--clean]
#                                [-- EXTRA_CMAKE_ARGS...]
# Default prefix: the repository root (libraries land in lib/, as both fobos and fpm.toml expect).
# --system-sdl3 (Linux): SDL3 is not built; the system's shared SDL3 is found by pkg-config, at least the version
# native/CMakeLists.txt pins (FIGURE_SYSTEM_SDL3), in a build directory of its own (build/native-system-sdl3); fobos'
# varset system-sdl3 runs it and links it.
# Offline: a tree with third_party/fetched/ (the release's figure-<version>-sources.tar.gz, scripts/source_archive.sh)
# builds from those sources (SDL3, cimplot, cimplot3d, miniz) and downloads nothing.
# The C/C++ compilers are CMake's defaults; override with CC/CXX (they must match the C++ runtime the Fortran link
# line uses: libstdc++ with gfortran/nvfortran on Linux, MinGW's on Windows, libc++ on macOS).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
prefix="$root"
build_type="Release"
clean=0
system_sdl3=0
extra=()
while [[ $# -gt 0 ]]; do
   case "$1" in
      --prefix) prefix="$2"; shift 2 ;;
      --build-type) build_type="$2"; shift 2 ;;
      --system-sdl3) system_sdl3=1; shift ;;
      --clean) clean=1; shift ;;
      --) shift; extra=("$@"); break ;;
      -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
      *) echo "build_native.sh: unknown option $1" >&2; exit 2 ;;
   esac
done

build_dir="$root/build/native"
sdl3=()
if [[ $system_sdl3 -eq 1 ]]; then # its own build directory: switching back and forth rebuilds neither
   build_dir="$root/build/native-system-sdl3"
   sdl3=(-DFIGURE_SYSTEM_SDL3=ON)
fi
[[ $clean -eq 1 ]] && rm -rf "$build_dir"
generator=()
command -v ninja > /dev/null && generator=(-G Ninja)
offline=()
fetched="$root/third_party/fetched"
if [[ -d "$fetched" ]]; then # the sources archive: every fetched dependency is here, no download
   for dep in sdl3:SDL3 cimplot:CIMPLOT cimplot3d:CIMPLOT3D miniz:MINIZ; do
      dir="$fetched/${dep%%:*}"
      [[ -d "$dir" ]] || { echo "build_native.sh: $dir missing (third_party/fetched/ is incomplete)" >&2; exit 1; }
      offline+=("-DFETCHCONTENT_SOURCE_DIR_${dep##*:}=$dir")
   done
   offline+=(-DFETCHCONTENT_FULLY_DISCONNECTED=ON)
   echo "build_native.sh: offline, from third_party/fetched/"
fi
# ${a[@]+"${a[@]}"}: an empty array is "unbound" under set -u in bash < 4.4 (macOS ships bash 3.2)
cmake -S "$root/native" -B "$build_dir" ${generator[@]+"${generator[@]}"} \
   -DCMAKE_BUILD_TYPE="$build_type" -DCMAKE_INSTALL_PREFIX="$prefix" -DCMAKE_INSTALL_LIBDIR=lib \
   ${sdl3[@]+"${sdl3[@]}"} ${offline[@]+"${offline[@]}"} ${extra[@]+"${extra[@]}"}
cmake --build "$build_dir" --parallel
cmake --install "$build_dir"
