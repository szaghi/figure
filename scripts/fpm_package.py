"""Write FIGURE as a self-contained fpm package: a plain ``fpm build`` compiles everything but SDL3.

The package builds the Fortran path (szaghi/figure#15 P26): FIGURE's own Fortran core, no Dear ImGui and no C++. fpm
has no build hooks, so it cannot run CMake; this script lays out, in OUTDIR, everything fpm compiles:

- ``src/fortran/``: the Fortran library: src/lib and the Fortran path's seams (src/paths/fortran/, szaghi/figure#15 §2;
  the fobos variable ``$PATH_FORTRAN``), assembled in one directory as scripts/fpm.sh assembles them;
- ``src/<Library>/`` (``src/PENF/``, ``src/FACE/``, ``src/StringiFor/``, ``src/FUNDAL/``, ``src/foresight/``, ...): the owner's
  Fortran libraries of fobos ``[dependencies]`` (szaghi/figure#15 §6), source-passed: the sources FIGURE's fobos modes
  compile (each one's ``src=`` directories, fobos' ``$EXCLUDE`` left out: FUNDAL's MPI handler), copied from where
  ``fobis fetch`` put them (fobos' ``deps_dir``, src/third_party), with their MIT licence;
- ``src/native/``: the C leaves the Fortran path calls (szaghi/figure#15 K1): figure_stb_truetype.c (stb_truetype and
  stb_rect_pack: the font atlas), figure_stb_image.c and figure_stb_image_write.c (PNG and JPEG files, the remote
  mode's JPEG), and the bundled fonts' data file figure_font_data.c, written here by native/CMakeLists.txt's rule.
  ``native/CMakeLists.txt`` compiles them with ``-ffp-contract=off``: the copies here start with the same setting as
  pragmas, so no compiler flag is needed;
- ``src/stb/``: ``stb_image.h`` and ``stb_image_write.h``, and Dear ImGui's copies of stb_truetype and stb_rect_pack,
  ``imstb_truetype.h`` and ``imstb_rectpack.h`` (all vendored, third_party/stb): figure_stb_truetype.c rasterizes
  with the same copies as Dear ImGui's atlas, so a glyph is the same bytes on both paths;
- ``src/md4c/``: md4c, the Markdown parser (vendored, third_party/md4c);
- ``src/miniz/``: miniz (deflate, the remote mode), from CMake's fetched tree (build/native/_deps, so run
  scripts/build_native.sh first, or use ``--fetch``), compiled through a small wrapper that sets its options;
- the licences (``LICENSES/``): FIGURE's, those of everything copied, and those of the libraries the Fortran path
  ports (Dear ImGui with its font ProggyClean, ImPlot, ImPlot3D, ImGuizmo, ImGuiColorTextEdit with dtl, imgui_rich_md
  with imgui_md: third_party/licenses) or whose bindings src/lib carries (cimgui, cimplot, cimplot3d): their notices
  go with every copy of a translation; and ``fpm.toml``.

SDL3 comes from the system (a package: libsdl3-dev, Homebrew's sdl3, MSYS2's SDL3), found by the linker like any
system library (on macOS with Homebrew: ``LIBRARY_PATH`` set to its prefix). The Fortran path calls SDL3 through its
own interfaces: no SDL header is needed.

The operating system: the Fortran path chooses its system calls by the C macros ``_WIN32`` and ``__APPLE__`` (neither:
Linux). nvfortran and ifx predefine them; gfortran predefines none. On Linux nothing is needed; with gfortran on macOS
or Windows the macro must reach the compiler, either from the consumer (``FPM_FFLAGS=-D__APPLE__`` or ``--flag
-D__APPLE__``, ``-D_WIN32`` on Windows: fpm passes them to its dependencies too) or from the package itself:
``--os-features`` writes an fpm ``[features]`` table defining them per operating system and a ``[profiles] default``
naming it (fpm 0.13 or newer applies it to a dependency on its own; fpm 0.12 rejects a manifest with ``[features]``).

Usage::

    python3 scripts/fpm_package.py OUTDIR [--version X.Y.Z] [--fetch [CACHE]] [--os-features]

``--fetch`` takes the fetched sources from the network instead of CMake's tree: the pins (miniz's archive and
SHA-256; cimplot's and cimplot3d's git tags, for the licences of ImPlot, cimplot and cimplot3d) are read from
native/CMakeLists.txt, so both builds use the same versions, and CACHE (default: a temporary directory) keeps the
downloads. Publishing needs no CMake and no SDL build that way. The Fortran libraries are then cloned too, from the URL
and branch of fobos ``[dependencies]`` (their default branches), instead of being taken from ``fobis fetch``'s
directory.

Then ``cd OUTDIR && fpm build``, or depend on it from another fpm project. Standard library only; run from anywhere.
"""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import io
import re
import shutil
import subprocess
import sys
import tempfile
import types
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEPS = ROOT / "build" / "native" / "_deps"

NATIVE_FILES = ["figure_stb_truetype.c", "figure_stb_image.c", "figure_stb_image_write.c", "figure_font_data.h"]
# third_party/stb: Dear ImGui's stb copies (included by figure_stb_truetype.c), stb_image and stb_image_write
STB_FILES = ["imstb_rectpack.h", "imstb_truetype.h", "stb_image.h", "stb_image_write.h"]
MD4C_FILES = ["md4c.c", "md4c.h"]
# The C sources the package compiles, by the names native/CMakeLists.txt compiles them under (figure_native's C
# sources): miniz.c through the package's wrapper, figure_font_data.c generated. scripts/check_sync.py compares them.
C_SOURCES = [*(f for f in (*NATIVE_FILES, *MD4C_FILES) if f.endswith(".c")), "miniz.c", "figure_font_data.c"]

FP_CONTRACT_OFF = """/* FIGURE (scripts/fpm_package.py): native/CMakeLists.txt compiles this file with -ffp-contract=off; here as pragmas,
 * for builds without flags: no fused multiply-add, so a glyph or an encoded picture does not depend on the machine. */
#if defined(__clang__)
#pragma clang fp contract(off)
#elif defined(__GNUC__) && !defined(__NVCOMPILER)
#pragma GCC optimize("fp-contract=off")
#endif
"""

MINIZ_WRAPPER = """// FIGURE (scripts/fpm_package.py): miniz with the options native/CMakeLists.txt sets (deflate and zlib streams only,
// mz_ names only), for builds without flags. The library itself is miniz.c.inc, unmodified.
#define MINIZ_NO_ARCHIVE_APIS
#define MINIZ_NO_STDIO
#define MINIZ_NO_TIME
#define MINIZ_NO_ZLIB_COMPATIBLE_NAMES
#include "miniz.c.inc"
"""

MANIFEST = """# FIGURE as a self-contained fpm package, written by scripts/fpm_package.py from the repository at {commit}.
# Do not edit: regenerate. fpm compiles FIGURE's Fortran path (its own Fortran core: no Dear ImGui, no C++), the C
# libraries it calls (stb_truetype and stb_rect_pack, stb_image, stb_image_write, md4c, miniz), the bundled fonts' data
# and the Fortran libraries FIGURE takes ({libraries}), all in src/; SDL3 comes from the system.
{os_note}
name = "figure"
version = "{version}"
license = "MIT"
author = "Stefano Zaghi"
maintainer = "stefano.zaghi@cnr.it"
description = "FIGURE, Fortran Immediate-mode GUI for User interfaces, Rendering and Exploration"
homepage = "https://github.com/szaghi/figure"

[build]
auto-executables = false
auto-examples = false
auto-tests = false
link = ["SDL3"]
# modules from outside the sources: FUNDAL's backends' (fundal.H: `use :: DEVMODULE` names omp_lib or openacc), the
# compiler's; mpi_f08, in VTKFortran's blocks of VTKFORTRAN_USE_MPI, never defined here (fpm reads them all the same)
external-modules = ["devmodule", "omp_lib", "openacc", "mpi_f08"]

[fortran]
implicit-typing = false
implicit-external = false
source-form = "free"

[library]
source-dir = "src"
include-dir = [{include_dirs}]
"""

OS_NOTE_FLAGS = """# The Fortran path chooses its system calls by _WIN32 and __APPLE__ (neither: Linux), which gfortran does not predefine:
# with gfortran on macOS or Windows, build with FPM_FFLAGS=-D__APPLE__ (or -D_WIN32), or --flag. nvfortran and ifx
# predefine them."""

OS_NOTE_FEATURES = """# The Fortran path chooses its system calls by _WIN32 and __APPLE__ (neither: Linux), which gfortran does not predefine:
# the feature os-macros (the default profile's) defines them on macOS and Windows (fpm 0.13 or newer)."""

OS_FEATURES = """
[features]
os-macros.macos.preprocess.cpp.macros = ["__APPLE__"]
os-macros.windows.preprocess.cpp.macros = ["_WIN32"]

[profiles]
default = ["os-macros"]
"""

INCLUDE_DIRS = ["src/native", "src/stb", "src/md4c", "src/miniz"]


def copy(src: Path, dst: Path, prefix: str = "") -> None:
    """Copy one file, creating its directory; a text *prefix* goes before its content."""
    if not src.is_file():
        msg = f"fpm_package: missing {src} (run scripts/build_native.sh first, or use --fetch)"
        raise SystemExit(msg)
    dst.parent.mkdir(parents=True, exist_ok=True)
    if prefix:
        dst.write_bytes(prefix.encode() + src.read_bytes())
    else:
        shutil.copyfile(src, dst)


def pins() -> dict[str, str]:
    """The third-party pins of native/CMakeLists.txt: cimplot and cimplot3d tags, miniz URL and SHA-256 (cimgui is
    vendored: third_party/cimgui)."""
    cmake = (ROOT / "native" / "CMakeLists.txt").read_text()
    found = {
        "cimplot": re.search(r'set\(FIGURE_CIMPLOT_TAG\s+"([^"]+)"', cmake),
        "cimplot3d": re.search(r'set\(FIGURE_CIMPLOT3D_TAG\s+"([^"]+)"', cmake),
        "miniz_url": re.search(r"FetchContent_Declare\(miniz\s+URL\s+(\S+)", cmake),
        "miniz_sha256": re.search(r"URL_HASH\s+SHA256=([0-9a-f]{64})", cmake),
    }
    missing = [k for k, m in found.items() if m is None]
    if missing:
        msg = f"fpm_package: native/CMakeLists.txt: cannot read the pins {missing}"
        raise SystemExit(msg)
    return {k: m.group(1) for k, m in found.items() if m is not None}


def fetch(cache: Path) -> Path:
    """Download the pinned sources into cache/{cimplot,cimplot3d,miniz}-src, as CMake lays them out (cimplot3d
    without its submodule: ImPlot3D is vendored). Of cimplot (with ImPlot) and cimplot3d only the licences are used."""
    p = pins()
    dst = cache / "cimplot-src"
    if not (dst / "cimplot.cpp").is_file():
        shutil.rmtree(dst, ignore_errors=True)
        subprocess.run(
            ["git", "-c", "advice.detachedHead=false", "clone", "--quiet", "--depth", "1", "--branch", p["cimplot"],
             "--recurse-submodules", "--shallow-submodules", "https://github.com/cimgui/cimplot", str(dst)],
            check=True,
        )  # fmt: skip
    dst = cache / "cimplot3d-src"
    if not (dst / "cimplot3d.cpp").is_file():
        shutil.rmtree(dst, ignore_errors=True)
        subprocess.run(
            ["git", "-c", "advice.detachedHead=false", "clone", "--quiet", "--depth", "1", "--branch", p["cimplot3d"],
             "https://github.com/cimgui/cimplot3d", str(dst)],
            check=True,
        )  # fmt: skip
    dst = cache / "miniz-src"
    if not (dst / "miniz.c").is_file():
        with urllib.request.urlopen(p["miniz_url"], timeout=120) as r:  # noqa: S310 (a pinned https URL)
            data = r.read()
        digest = hashlib.sha256(data).hexdigest()
        if digest != p["miniz_sha256"]:
            msg = f"fpm_package: {p['miniz_url']}: SHA-256 {digest}, expected {p['miniz_sha256']}"
            raise SystemExit(msg)
        dst.mkdir(parents=True, exist_ok=True)
        zipfile.ZipFile(io.BytesIO(data)).extractall(dst)
    return cache


def check_sync() -> types.ModuleType:
    """scripts/check_sync.py, which reads the Fortran libraries of fobos [dependencies] and the paths' sources."""
    spec = importlib.util.spec_from_file_location("check_sync", ROOT / "scripts" / "check_sync.py")
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def fortran_libraries(cache: Path | None) -> dict[str, tuple[Path, list[Path]]]:
    """The Fortran libraries of fobos [dependencies]: name -> (its directory, the sources FIGURE compiles).

    From fobos' ``deps_dir`` (``fobis fetch``), or, with a cache, cloned there from their URL and branch."""
    sync = check_sync()
    libraries, deps_dir, excluded = sync.fobos_libraries(ROOT / "fobos")
    if cache is not None:
        deps_dir = cache / "fortran"
        for name, options in libraries.items():
            dst = deps_dir / name
            if not dst.is_dir():
                subprocess.run(
                    ["git", "-c", "advice.detachedHead=false", "clone", "--quiet", "--depth", "1", "--branch",
                     options["branch"], options["url"], str(dst)],
                    check=True,
                )  # fmt: skip
    sources = sync.library_sources(libraries, deps_dir, excluded)
    missing = sorted(set(libraries) - set(sources))
    if missing:
        msg = f"fpm_package: {', '.join(missing)} missing in {deps_dir} (run fobis fetch first, or use --fetch)"
        raise SystemExit(msg)
    return {name: (deps_dir / name, files) for name, files in sources.items()}


# The bundled fonts, in native/figure_font_data.h's order (native/CMakeLists.txt's FIGURE_FONTS)
FONTS = ["IBMPlexSans-Regular", "IBMPlexSans-Bold", "IBMPlexSans-Italic", "IBMPlexSans-BoldItalic", "IBMPlexMono-Regular",
         "lucide", "NotoSansMath-Regular"]  # fmt: skip


def font_data_text() -> str:
    """figure_font_data.c, the bundled fonts' bytes (szaghi/figure#15 G3, H0 a): the text native/CMakeLists.txt writes."""
    text = "// generated from third_party/fonts by native/CMakeLists.txt or scripts/fpm_package.py (the same text)\n"
    text += '#include "figure_font_data.h"\n'
    for k, font in enumerate(FONTS):
        data = (ROOT / "third_party" / "fonts" / f"{font}.ttf").read_bytes()
        text += f"// {font}.ttf\nstatic const unsigned char font{k}[] = {{" + "".join(f"0x{b:02x}," for b in data) + "};\n"
    ptrs = "".join(f"font{k}, " for k in range(len(FONTS)))
    sizes = "".join(f"(int)sizeof(font{k}), " for k in range(len(FONTS)))
    text += f"_Alignas(64) const unsigned char *const figure_font_data[FIGURE_FONT_COUNT] = {{{ptrs}}};\n"
    text += f"_Alignas(64) const int figure_font_size[FIGURE_FONT_COUNT] = {{{sizes}}};\n"
    text += (
        "const unsigned char *figure_font_data_of(int k) "
        "{ return k >= 0 && k < FIGURE_FONT_COUNT ? figure_font_data[k] : 0; }\n"
    )
    text += "int figure_font_size_of(int k) { return k >= 0 && k < FIGURE_FONT_COUNT ? figure_font_size[k] : 0; }\n"
    return text


def main(argv: list[str]) -> int:
    """Write the package."""
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("outdir", type=Path)
    ap.add_argument("--version", default=None, help="package version (default: the VERSION file, without the v)")
    ap.add_argument("--fetch", nargs="?", const="", default=None, metavar="CACHE",
                    help="download the pinned sources (into CACHE, default a temporary directory)")  # fmt: skip
    ap.add_argument("--os-features", action="store_true",
                    help="define _WIN32/__APPLE__ per operating system in the manifest ([features]: fpm 0.13 or newer)")  # fmt: skip
    a = ap.parse_args(argv)
    deps = DEPS
    tmp = None
    if a.fetch is not None:
        if a.fetch:
            deps = Path(a.fetch).resolve()
            deps.mkdir(parents=True, exist_ok=True)
        else:
            tmp = tempfile.TemporaryDirectory(prefix="figure-fpm-sources-")
            deps = Path(tmp.name)
        fetch(deps)
    try:
        return write(a, deps, fortran_libraries(deps if a.fetch is not None else None))
    finally:
        if tmp is not None:
            tmp.cleanup()


def write(a: argparse.Namespace, deps: Path, libraries: dict[str, tuple[Path, list[Path]]]) -> int:
    """Write the package from the sources in deps and the Fortran libraries."""
    out = a.outdir.resolve()
    if out.exists() and any(out.iterdir()):
        if not (out / "fpm.toml").is_file():
            msg = f"fpm_package: {out} is not empty and is not a package written by this script"
            raise SystemExit(msg)
        for child in ("src", "LICENSES", "fpm.toml"):
            p = out / child
            if p.is_dir():
                shutil.rmtree(p)
            elif p.exists():
                p.unlink()
    src = out / "src"
    sources = check_sync().path_sources("fortran")  # src/lib and the Fortran path's seams (#15 §2), one directory
    clash = sorted({f.name for f in sources if sum(g.name == f.name for g in sources) > 1})
    if clash:
        msg = f"fpm_package: the Fortran path has files of the same name: {', '.join(clash)}"
        raise SystemExit(msg)
    for f in sources:
        copy(f, src / "fortran" / f.name)  # *.inc: figure_icons_public.inc, included by figure.F90
    for name, (_, files) in libraries.items():  # the owner's Fortran libraries, source-passed
        for f in files:
            copy(f, src / name / f.name)
    for f in NATIVE_FILES:
        copy(ROOT / "native" / f, src / "native" / f, FP_CONTRACT_OFF if f.endswith(".c") else "")
    (src / "native" / "figure_font_data.c").write_text(font_data_text())
    for f in STB_FILES:
        copy(ROOT / "third_party" / "stb" / f, src / "stb" / f)
    md4c = ROOT / "third_party" / "md4c"
    for f in MD4C_FILES:
        copy(md4c / f, src / "md4c" / f)
    miniz = deps / "miniz-src"
    copy(miniz / "miniz.c", src / "miniz" / "miniz.c.inc")
    copy(miniz / "miniz.h", src / "miniz" / "miniz.h")
    (src / "miniz" / "miniz_figure.c").write_text(MINIZ_WRAPPER)
    licences = out / "LICENSES"
    copy(ROOT / "LICENSE.mit.md", licences / "figure.md")
    copy(ROOT / "THIRD_PARTY.md", licences / "THIRD_PARTY.md")
    for name, (folder, _) in libraries.items():  # multi-licensed: FIGURE takes them under MIT, as itself
        copy(folder / "LICENSE.mit.md", licences / f"{name.lower()}.md")
    ported = ROOT / "third_party" / "licenses"  # the projects the Fortran path ports (LICENSE-<project>.txt)
    copy(ported / "LICENSE-imgui.txt", licences / "imgui.txt")  # imstb_*.h, and the core's translation of Dear ImGui
    copy(ported / "LICENSE-proggyclean.txt", licences / "proggyclean.txt")  # the core's embedded font
    copy(ROOT / "third_party" / "cimgui" / "LICENSE", licences / "cimgui.txt")  # the bindings of src/lib
    copy(ported / "LICENSE-implot.txt", licences / "implot.txt")  # the plots' translation of ImPlot
    copy(deps / "cimplot-src" / "LICENSE", licences / "cimplot.txt")
    copy(ported / "LICENSE-implot3d.txt", licences / "implot3d.txt")  # the 3-D plots' translation
    copy(deps / "cimplot3d-src" / "LICENSE", licences / "cimplot3d.txt")
    copy(miniz / "LICENSE", licences / "miniz.txt")
    copy(ROOT / "third_party" / "stb" / "LICENSE-stb.txt", licences / "stb.txt")
    copy(ported / "LICENSE-imguicolortextedit.txt", licences / "imguicolortextedit.txt")  # the code editor's translation
    copy(ported / "LICENSE-dtl.txt", licences / "dtl.txt")  # the text diff's translation
    copy(ported / "LICENSE-imguizmo.txt", licences / "imguizmo.txt")  # the gizmos' translation
    copy(ported / "LICENSE-imgui_rich_md.txt", licences / "imgui_rich_md.txt")  # Markdown in the window
    copy(ported / "LICENSE-imgui_md.txt", licences / "imgui_md.txt")
    copy(md4c / "LICENSE.md", licences / "md4c.md")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-IBMPlexSans.txt", licences / "ibm-plex.txt")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-IBMPlexMono.txt", licences / "ibm-plex-mono.txt")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-Lucide.txt", licences / "lucide.txt")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-NotoSansMath.txt", licences / "noto-sans-math.txt")
    for lic in sorted((ROOT / "third_party" / "palettes").glob("LICENSE-*.txt")):  # the bundled palettes
        copy(lic, licences / f"palette-{lic.stem.removeprefix('LICENSE-')}.txt")
    for lic in sorted((ROOT / "third_party" / "colormaps").glob("LICENSE-*.txt")):  # the bundled colormaps
        copy(lic, licences / f"colormap-{lic.stem.removeprefix('LICENSE-')}.txt")
    cxx = sorted(p.relative_to(out).as_posix() for p in src.rglob("*") if p.suffix in (".cpp", ".cc", ".cxx", ".hpp"))
    if cxx:
        msg = f"fpm_package: C++ in the package: {', '.join(cxx)}"
        raise SystemExit(msg)
    version = a.version or (ROOT / "VERSION").read_text().strip().removeprefix("v")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        version = "0.0.0"
    git = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--short=12", "HEAD"], capture_output=True, text=True,
                         check=False)  # fmt: skip
    commit = git.stdout.strip() if git.returncode == 0 and git.stdout.strip() else "an unknown commit"
    include_dirs = INCLUDE_DIRS + [f"src/{name}" for name, (_, files) in libraries.items()
                                   if any(f.suffix in (".h", ".H", ".inc", ".INC") for f in files)]  # fmt: skip
    manifest = MANIFEST.format(commit=commit, version=version, include_dirs=", ".join(f'"{d}"' for d in include_dirs),
                               libraries=", ".join(libraries), os_note=OS_NOTE_FEATURES if a.os_features else OS_NOTE_FLAGS)  # fmt: skip
    (out / "fpm.toml").write_text(manifest + (OS_FEATURES if a.os_features else ""))
    n = sum(1 for p in src.rglob("*") if p.is_file())
    print(f"fpm_package: {out}: {n} source files")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
