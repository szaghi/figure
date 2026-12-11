"""Write FIGURE as a self-contained fpm package: a plain ``fpm build`` compiles everything but SDL3.

fpm has no build hooks, so it cannot run CMake. This script lays out, in OUTDIR, everything fpm needs to compile the
native layer itself, next to the Fortran library:

- ``src/fortran/``: the Fortran library: src/lib and the current path's seams (src/paths/imgui/, szaghi/figure#15 §2;
  the fobos variable ``$PATH_IMGUI``), assembled in one directory as scripts/fpm.sh assembles them;
- ``src/<Library>/`` (``src/PENF/``, ``src/FACE/``, ``src/BeFoR64/``, ``src/StringiFor/``, ``src/FUNDAL/``, ``src/foresight/``): the owner's
  Fortran libraries of fobos ``[dependencies]`` (szaghi/figure#15 §6), source-passed: the sources FIGURE's fobos modes
  compile (each one's ``src=`` directories, fobos' ``$EXCLUDE`` left out: FUNDAL's MPI handler), copied from where
  ``fobis fetch`` put them (fobos' ``deps_dir``, src/third_party), with their MIT licence;
- ``src/native/``: FIGURE's C++ glue (native/), with the files CMake generates at configure time (the browser page,
  the themes, the colormaps embedded, and the fonts' data file figure_font_data.c) written here by the same
  rules;
- ``src/cimgui/`` (with ``imgui/``), ``src/cimplot/`` (with ``implot/``), ``src/cimplot3d/``, ``src/miniz/``: the pinned
  third-party sources, copied from CMake's fetched tree (build/native/_deps, so run scripts/build_native.sh first), only the files FIGURE
  compiles, Dear ImGui with FIGURE's one-line patches (native/patches/imgui-*.patch, as native/CMakeLists.txt applies them); Dear ImGui's ``imconfig.h`` carries the three settings CMake passes as definitions and its
  ``-ffp-contract=off`` as pragmas, so no compiler flag is needed; miniz is compiled through a small wrapper that sets
  its options;
- ``src/stb/``: ``stb_image.h`` and ``stb_image_write.h``, vendored in the repository (third_party/stb), included by
  figure_image.cpp;
- ``src/editor/``: ImGuiColorTextEdit (the code editor and the text diff, with dtl), vendored in the repository
  (third_party/ImGuiColorTextEdit, FIGURE's patch applied), compiled with figure_editor.cpp;
- ``src/gizmo/``: ImGuizmo's subset (ImGuizmo.cpp, ImGradient.cpp and their headers: the 3-D view's gizmos and the
  gradient editor), vendored in the repository (third_party/ImGuizmo, FIGURE's patches applied);
- ``src/cimplot3d/implot3d/``: ImPlot3D (the small 3-D figures), vendored in the repository (third_party/implot3d,
  FIGURE's patch applied), where cimplot3d.cpp includes it from (``./implot3d/implot3d.h``);
- ``src/richmd/`` and ``src/md4c/``: imgui_rich_md's renderer, search and documents (Markdown in the window) and md4c,
  its parser, vendored in the repository (third_party/imgui_rich_md, FIGURE's patch applied; third_party/md4c),
  compiled with figure_markdown.cpp;
- the licences of everything copied (``LICENSES/``), and ``fpm.toml``.

SDL3 comes from the system (a package: libsdl3-dev, Homebrew's sdl3, MSYS2's SDL3), found by the compiler and linker
like any system library (on macOS with Homebrew: ``CPATH`` and ``LIBRARY_PATH`` set to its prefix).

Usage::

    python3 scripts/fpm_package.py OUTDIR [--version X.Y.Z] [--fetch [CACHE]]

``--fetch`` takes the third-party sources from the network instead of CMake's tree: the pins (cimgui, cimplot and
cimplot3d git tags, miniz's archive and SHA-256) are read from native/CMakeLists.txt, so both builds use the same versions, and
CACHE (default: a temporary directory) keeps the downloads. Publishing needs no CMake and no SDL build that way. The
Fortran libraries are then cloned too, from the URL and branch of fobos ``[dependencies]`` (their default branches),
instead of being taken from ``fobis fetch``'s directory.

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

IMGUI_FILES = [
    "imgui.cpp", "imgui_draw.cpp", "imgui_widgets.cpp", "imgui_tables.cpp", "imgui_demo.cpp",
    "imgui.h", "imgui_internal.h", "imconfig.h", "imstb_rectpack.h", "imstb_textedit.h", "imstb_truetype.h",
    "LICENSE.txt",
    "backends/imgui_impl_sdl3.cpp", "backends/imgui_impl_sdl3.h",
    "backends/imgui_impl_opengl3.cpp", "backends/imgui_impl_opengl3.h", "backends/imgui_impl_opengl3_loader.h",
]  # fmt: skip
EDITOR_FILES = ["TextEditor.cpp", "TextEditor.h", "TextEditorLanguages.h", "TextDiff.cpp", "TextDiff.h", "dtl.h"]
GIZMO_FILES = ["ImGuizmo.cpp", "ImGuizmo.h", "ImGradient.cpp", "ImGradient.h"]
IMPLOT3D_FILES = [
    "implot3d.cpp", "implot3d_items.cpp", "implot3d_meshes.cpp", "implot3d_demo.cpp", "implot3d.h", "implot3d_internal.h",
]  # fmt: skip
RICHMD_FILES = [
    "rich_md.cpp", "rich_md.h", "rich_md_host.h", "narrative_programming.cpp", "narrative_programming.h",
    "internal/rich_md_internal.h", "internal/rich_md_renderer.cpp", "internal/rich_md_renderer.h",
    "internal/rich_md_search.cpp", "internal/rich_md_search.h",
]  # fmt: skip
MD4C_FILES = ["md4c.c", "md4c.h"]
IMPLOT_FILES = ["implot.cpp", "implot_items.cpp", "implot_demo.cpp", "implot.h", "implot_internal.h", "LICENSE"]
NATIVE_FILES = [
    "figure_native.cpp", "figure_native.h", "figure_process.cpp", "figure_task.cpp", "figure_scope.cpp", "figure_canvas.cpp",
    "figure_files.cpp", "figure_dnd.cpp", "figure_plot_links.cpp", "figure_select.cpp", "figure_plot3d_pick.cpp", "figure_app.cpp",
    "figure_remote.cpp", "figure_image.cpp", "figure_image.h", "figure_items.cpp", "figure_items.h",
    "figure_swrast.cpp", "figure_swrast.h", "figure_editor.cpp", "figure_plot3d.cpp",
    "figure_markdown.cpp", "figure_fonts.h", "figure_font_data.h", "figure_rich_md_stb.h",
    "figure_colormap.cpp", "figure_field.cpp", "figure_view3d.cpp", "figure_view3d.h",
    "figure_remote.h", "figure_theme.cpp", "figure_theme.h", "figure_style.h", "figure_glue_generated.cpp", "figure_style_generated.cpp",
    "figure_glue_generated_plot.cpp", "figure_glue_generated_layout.cpp", "figure_implot_glue.cpp", "figure_plot_backend.h",
    "figure_view3d_gizmo.cpp", "figure_core_text.cpp", "figure_stb_truetype.c", "figure_stb_image_write.c",
    "figure_stb_image.c",
]  # fmt: skip

IMCONFIG_ADDITION = """
//---- FIGURE (scripts/fpm_package.py): what native/CMakeLists.txt passes as definitions, for builds without flags.
// cimgui and cimplot were generated with these settings: their C structs must match the C++ ones bit for bit.
#ifndef IMGUI_DISABLE_OBSOLETE_FUNCTIONS
#define IMGUI_DISABLE_OBSOLETE_FUNCTIONS 1
#endif
#ifndef IMGUI_ENABLE_TEST_ENGINE
#define IMGUI_ENABLE_TEST_ENGINE // Dear ImGui's item hooks, implemented by FIGURE (figure_items.cpp)
#endif
#ifndef IMGUI_DISABLE_SSE
#define IMGUI_DISABLE_SSE // ImRsqrt is 1/sqrtf, not SSE's rsqrtss estimate (its bits differ by CPU vendor)
#endif
#undef NDEBUG // cimgui's cimconfig.h: Dear ImGui's assertions stay on
// native/CMakeLists.txt's -ffp-contract=off, as pragmas (every file that draws includes imgui.h, so this file): no
// fused multiply-add, so a picture rendered headless does not depend on the machine (#7 S1)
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
# Do not edit: regenerate. fpm compiles the native layer itself (Dear ImGui, ImPlot, ImPlot3D, cimgui, cimplot,
# cimplot3d, miniz, the vendored extensions and FIGURE's glue) and the Fortran libraries FIGURE takes (PENF, FACE,
# BeFoR64, StringiFor, FUNDAL, foresight), all in src/; SDL3 comes from the system.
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
# FUNDAL's backend modules (fundal.H: `use :: DEVMODULE` names omp_lib or openacc): the compiler's, not sources
external-modules = ["devmodule", "omp_lib", "openacc"]

[fortran]
implicit-typing = false
implicit-external = false
source-form = "free"

[library]
source-dir = "src"
include-dir = [{include_dirs}]
"""

INCLUDE_DIRS = [
    "src/native", "src/cimgui", "src/cimgui/imgui", "src/cimgui/imgui/backends", "src/cimplot", "src/cimplot/implot",
    "src/miniz", "src/stb", "src/editor", "src/gizmo", "src/cimplot3d", "src/cimplot3d/implot3d", "src/richmd", "src/md4c",
]  # fmt: skip


def copy(src: Path, dst: Path) -> None:
    """Copy one file, creating its directory."""
    if not src.is_file():
        msg = f"fpm_package: missing {src} (run scripts/build_native.sh first, or use --fetch)"
        raise SystemExit(msg)
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, dst)


IMGUI_PATCHES = sorted((ROOT / "native" / "patches").glob("imgui-*.patch"))  # as native/CMakeLists.txt applies them
IMPLOT_PATCHES = sorted((ROOT / "native" / "patches").glob("implot-*.patch"))  # ... and these to ImPlot


def patch_line(folder: Path, patch: Path) -> None:
    """Apply a one-line patch of native/patches (figure_patch_line of native/CMakeLists.txt) to the file of *folder*
    its ``--- a/<file>`` header names: its removed line replaced by its added one; refused when the line is not in the
    file (upstream changed it)."""
    lines = patch.read_text().replace("\r", "").splitlines()
    path = folder / next(ln for ln in lines if ln.startswith("--- a/"))[6:]
    old = next(ln[1:] for ln in lines if ln.startswith("-") and not ln.startswith("---"))
    new = next(ln[1:] for ln in lines if ln.startswith("+") and not ln.startswith("+++"))
    text = path.read_text()
    if old not in text:
        msg = (f"fpm_package: {patch.relative_to(ROOT)} does not apply to {path.name}: its line changed upstream; "
               "check the patch against its upstream issue (THIRD_PARTY.md), then update or remove it")
        raise SystemExit(msg)
    path.write_text(text.replace(old, new))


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
    without its submodule: ImPlot3D is vendored)."""
    p = pins()
    for name, url in (("cimplot", "https://github.com/cimgui/cimplot"),):  # cimgui: vendored, not fetched
        dst = cache / f"{name}-src"
        if not (dst / f"{name}.cpp").is_file():
            shutil.rmtree(dst, ignore_errors=True)
            subprocess.run(
                ["git", "-c", "advice.detachedHead=false", "clone", "--quiet", "--depth", "1", "--branch", p[name], "--recurse-submodules",
                 "--shallow-submodules", url, str(dst)],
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
    """scripts/check_sync.py, which reads the Fortran libraries of fobos [dependencies]."""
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


def cmake_embeds(out: Path) -> None:
    """The four files native/CMakeLists.txt generates at configure time, by the same rules."""
    html = (ROOT / "native" / "figure_remote_client.html").read_text()
    (out / "figure_remote_client.inc").write_text(
        "// generated from native/figure_remote_client.html by scripts/fpm_package.py\n"
        f'static const char client_html[] = R"FIGUREHTML({html})FIGUREHTML";\n'
    )
    text = (
        "// generated from themes/*.toml, themes/looks/*.toml and themes/palettes/*.toml by scripts/fpm_package.py\n"
        "struct theme_source { const char *name; const char *text; };\n"
    )
    for array, folder in (("THEMES", ROOT / "themes"), ("LOOKS", ROOT / "themes" / "looks"),
                          ("PALETTES", ROOT / "themes" / "palettes")):
        text += f"const theme_source {array}[] = {{\n"
        for t in sorted(folder.glob("*.toml")):
            text += f'   {{"{t.stem}", R"FIGURETHEME({t.read_text()})FIGURETHEME"}},\n'
        text += "};\n"
    (out / "figure_themes.inc").write_text(text)
    text = (
        "// generated from third_party/colormaps/*.csv by scripts/fpm_package.py\n"
        "struct colormap_source { const char *name; const char *text; };\n"
        "const colormap_source COLORMAPS[] = {\n"
    )
    for t in sorted((ROOT / "third_party" / "colormaps").glob("*.csv")):
        text += f'   {{"{t.stem}", R"FIGURECMAP({t.read_text()})FIGURECMAP"}},\n'
    text += "};\n"
    (out / "figure_colormaps.inc").write_text(text)
    (out / "figure_font_data.c").write_text(font_data_text())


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
    return text


def main(argv: list[str]) -> int:
    """Write the package."""
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("outdir", type=Path)
    ap.add_argument("--version", default=None, help="package version (default: the VERSION file, without the v)")
    ap.add_argument("--fetch", nargs="?", const="", default=None, metavar="CACHE",
                    help="download the pinned sources (into CACHE, default a temporary directory)")  # fmt: skip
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
    for f in check_sync().path_sources("imgui"):  # src/lib and the current path's seams (#15 §2), one directory
        copy(f, src / "fortran" / f.name)  # *.inc: figure_icons_public.inc, included by figure.F90
    for name, (_, files) in libraries.items():  # the owner's Fortran libraries, source-passed
        for f in files:
            copy(f, src / name / f.name)
    for f in NATIVE_FILES:
        copy(ROOT / "native" / f, src / "native" / f)
    cmake_embeds(src / "native")
    cimgui = ROOT / "third_party" / "cimgui"  # generated by scripts/gen_cimgui.sh, vendored
    copy(cimgui / "cimgui.cpp", src / "cimgui" / "cimgui.cpp")
    copy(cimgui / "cimgui.h", src / "cimgui" / "cimgui.h")
    for f in IMGUI_FILES:
        copy(cimgui / "imgui" / f, src / "cimgui" / "imgui" / f)
    for patch in IMGUI_PATCHES:  # FIGURE's patches to the fetched Dear ImGui
        patch_line(src / "cimgui" / "imgui", patch)
    with (src / "cimgui" / "imgui" / "imconfig.h").open("a") as h:
        h.write(IMCONFIG_ADDITION)
    cimplot = deps / "cimplot-src"
    copy(cimplot / "cimplot.cpp", src / "cimplot" / "cimplot.cpp")
    copy(cimplot / "cimplot.h", src / "cimplot" / "cimplot.h")
    for f in IMPLOT_FILES:
        copy(cimplot / "implot" / f, src / "cimplot" / "implot" / f)
    for patch in IMPLOT_PATCHES:  # FIGURE's patches to the fetched ImPlot
        patch_line(src / "cimplot" / "implot", patch)
    cimplot3d = deps / "cimplot3d-src"
    copy(cimplot3d / "cimplot3d.cpp", src / "cimplot3d" / "cimplot3d.cpp")
    copy(cimplot3d / "cimplot3d.h", src / "cimplot3d" / "cimplot3d.h")
    implot3d = ROOT / "third_party" / "implot3d"
    for f in IMPLOT3D_FILES:
        copy(implot3d / f, src / "cimplot3d" / "implot3d" / f)
    miniz = deps / "miniz-src"
    copy(miniz / "miniz.c", src / "miniz" / "miniz.c.inc")
    copy(miniz / "miniz.h", src / "miniz" / "miniz.h")
    (src / "miniz" / "miniz_figure.c").write_text(MINIZ_WRAPPER)
    for f in ("stb_image.h", "stb_image_write.h"):
        copy(ROOT / "third_party" / "stb" / f, src / "stb" / f)
    cte = ROOT / "third_party" / "ImGuiColorTextEdit"
    for f in EDITOR_FILES:
        copy(cte / f, src / "editor" / f)
    for lang in sorted((cte / "languages").glob("*.h")):  # TextEditor.cpp includes them by relative path
        copy(lang, src / "editor" / "languages" / lang.name)
    gizmo = ROOT / "third_party" / "ImGuizmo"
    for f in GIZMO_FILES:
        copy(gizmo / f, src / "gizmo" / f)
    richmd = ROOT / "third_party" / "imgui_rich_md"
    for f in RICHMD_FILES:
        copy(richmd / f, src / "richmd" / f)
    md4c = ROOT / "third_party" / "md4c"
    for f in MD4C_FILES:
        copy(md4c / f, src / "md4c" / f)
    licences = out / "LICENSES"
    copy(ROOT / "LICENSE.mit.md", licences / "figure.md")
    copy(ROOT / "THIRD_PARTY.md", licences / "THIRD_PARTY.md")
    for name, (folder, _) in libraries.items():  # multi-licensed: FIGURE takes them under MIT, as itself
        copy(folder / "LICENSE.mit.md", licences / f"{name.lower()}.md")
    copy(cimgui / "imgui" / "LICENSE.txt", licences / "imgui.txt")
    copy(cimgui / "LICENSE", licences / "cimgui.txt")
    copy(cimplot / "implot" / "LICENSE", licences / "implot.txt")
    copy(cimplot / "LICENSE", licences / "cimplot.txt")
    copy(implot3d / "LICENSE", licences / "implot3d.txt")
    copy(cimplot3d / "LICENSE", licences / "cimplot3d.txt")
    copy(miniz / "LICENSE", licences / "miniz.txt")
    copy(ROOT / "third_party" / "stb" / "LICENSE-stb.txt", licences / "stb.txt")
    copy(cte / "LICENSE", licences / "imguicolortextedit.txt")
    copy(cte / "LICENSE-dtl.txt", licences / "dtl.txt")
    copy(gizmo / "LICENSE", licences / "imguizmo.txt")
    copy(richmd / "LICENSE", licences / "imgui_rich_md.txt")
    copy(richmd / "LICENSE.imgui_md", licences / "imgui_md.txt")
    copy(md4c / "LICENSE.md", licences / "md4c.md")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-IBMPlexSans.txt", licences / "ibm-plex.txt")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-IBMPlexMono.txt", licences / "ibm-plex-mono.txt")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-Lucide.txt", licences / "lucide.txt")
    copy(ROOT / "third_party" / "fonts" / "LICENSE-NotoSansMath.txt", licences / "noto-sans-math.txt")
    for lic in sorted((ROOT / "third_party" / "palettes").glob("LICENSE-*.txt")):  # the bundled palettes
        copy(lic, licences / f"palette-{lic.stem.removeprefix('LICENSE-')}.txt")
    for lic in sorted((ROOT / "third_party" / "colormaps").glob("LICENSE-*.txt")):  # the bundled colormaps
        copy(lic, licences / f"colormap-{lic.stem.removeprefix('LICENSE-')}.txt")
    version = a.version or (ROOT / "VERSION").read_text().strip().removeprefix("v")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        version = "0.0.0"
    head = ROOT / ".git" / "HEAD"
    commit = "an unknown commit"
    if head.is_file():
        ref = head.read_text().strip()
        p = ROOT / ".git" / ref.removeprefix("ref: ") if ref.startswith("ref: ") else None
        commit = (p.read_text().strip() if p and p.is_file() else ref)[:12]
    include_dirs = INCLUDE_DIRS + [f"src/{name}" for name, (_, files) in libraries.items()
                                   if any(f.suffix in (".h", ".H", ".inc", ".INC") for f in files)]  # fmt: skip
    (out / "fpm.toml").write_text(
        MANIFEST.format(commit=commit, version=version, include_dirs=", ".join(f'"{d}"' for d in include_dirs))
    )
    n = sum(1 for p in src.rglob("*") if p.is_file())
    print(f"fpm_package: {out}: {n} source files")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
