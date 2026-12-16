"""Check that fobos (the primary build) and fpm.toml describe the same FIGURE build, and print link flags for fpm.

Checked:
  - fpm.toml ``[build] link`` is the platform-independent part of the native link line: ``figure_native SDL3``;
  - every fobos platform varset (``[varset:linux|macos|windows]``) starts its ``$NATIVE_LIBS`` with those two;
  - the varset of the platform this runs on covers the static link line SDL reports for it
    (``lib/pkgconfig/sdl3.pc``, written by the native build): every ``-l`` library and every framework (checked only
    when the native layer is built);
  - every program under src/examples/, src/tests/, src/tests/bench/ (the benchmark and its scene data, its fpm
    source-dir) and src/tests/recorded/ (with figure_test_expect and the harnesses, its fpm source-dir) is declared in
    fpm.toml (fobos discovers them by itself);
  - the two paths (szaghi/figure#15 §2): every mode of fobos builds the library from ``src/lib`` and one path's set of
    seam implementations, ``$PATH_FORTRAN`` (the Fortran path, its core implementation B: the default modes, #15 P26)
    or, for the ``-imgui`` modes, ``$PATH_IMGUI`` (the fallback, drawn by Dear ImGui) or, for the ``-fortran-a``
    modes, ``$PATH_FORTRAN_A`` (the Fortran path over implementation A of the core, the side-by-side tests' build,
    szaghi/figure#15 G3 H9), less the directories the path leaves out (``$SEAM_B``, B's seam, for ``-fortran-a``: its
    modes' ``exclude_dirs``); each set defines every module once (one implementation of each seam); fpm.toml's library
    is the assembled tree of the Fortran path (``[library] source-dir`` is ``build/fpm-lib``, written by
    ``--fpm-tree``);
  - every program declared in fpm.toml exists;
  - the benchmark's per-frame scene data (``$BENCH_DATA``, szaghi/figure#16 C7): each ``bench-data-<m>`` mode builds it
    with the compiler and flags of the test mode ``tests-<m>-imgui`` (``tests-<m>`` if fobos has no such mode); every
    mode that compiles src/tests leaves it out and depends on one ``bench-data-*`` mode of its compiler, a mode
    templated on a test mode (``-imgui``, ``-fortran-a``) on its template's, so the paths' benchmarks compute their
    scenes with the same code;
  - each test mode leaves out the other path's tests: ``$IMGUI_ONLY`` all but the ``-imgui`` modes,
    ``$FORTRAN_PATH_ONLY`` (files, ``exclude``) and ``$RECORDED`` (the tests recorded from the Fortran path,
    szaghi/figure#15 P27 K12: a directory, ``exclude_dirs``) the ``-imgui`` and ``-fortran-a`` modes;
  - the static-library modes (``figure-static-*``) build from ``src/lib/figure_library.F90``, which uses every public
    module (``figure``, ``figure_testing``): FoBiS archives a target and what it uses, so a module left out of that
    root is missing from ``lib/libfigure.a`` and ``lib/mod`` (what ``fobis fetch`` gives a downstream project).
  - the Fortran path's remote page (``src/paths/fortran/remote/figure_remote_page.F90``, scripts/gen_remote_page.py) is
    native/figure_remote_client.html's (szaghi/figure#15 P25);
  - the Fortran path's bundled themes, looks and palettes (``src/paths/fortran/hub/figure_hub_themes.F90``,
    scripts/gen_hub_themes.py) are themes/'s, the texts figure_theme.cpp embeds (szaghi/figure#15 G3);
  - the Fortran libraries (szaghi/figure#15 §6): fobos ``[dependencies]`` and fpm.toml ``[dependencies]`` name the same
    set, each on the same branch and never pinned to a tag or commit; and the set is closed: every module a listed
    library ``use``s (its sources fetched in fobos' ``deps_dir``, the files of fobos' ``$EXCLUDE`` and the blocks of
    the macros no mode defines, ``LIB_GUARD_MACROS``, left out) comes from a listed library or the compiler (checked
    only when the libraries are fetched: ``fobis fetch``).

``--fpm-tree`` writes the Fortran path's library, ``src/lib`` and ``$PATH_FORTRAN`` in one directory (``build/fpm-lib``,
the source-dir of fpm.toml's library: fpm takes one directory and scans it recursively), for scripts/fpm.sh;
``--path-sources PATH`` prints the library sources of a path (``fortran``, ``imgui`` or ``fortran_a``), one per line,
for docs/examples/build.sh.

``--os-defines [PLATFORM]`` prints the platform varset's ``$OS_DEFINES`` (the preprocessor macro gfortran needs on the
Fortran path: ``-D__APPLE__``, ``-D_WIN32``; nothing on Linux), for scripts/fpm.sh and docs/examples/build.sh.
PLATFORM defaults to the current one.

``--link-flags [PLATFORM]`` prints instead the platform's native link line: the varset's ``$NATIVE_LIBS`` as ``-l``
options, in order (``figure_native SDL3`` first), then its ``$NATIVE_LFLAGS``, for scripts/fpm.sh and for linking a
program by hand. PLATFORM defaults to the current one.

Exit status 0 when in sync, 1 otherwise (each discrepancy printed). Standard library only (Python >= 3.11).
"""

from __future__ import annotations

import argparse
import configparser
import re
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROGRAM_RE = re.compile(r"^\s*program\s+\w+", re.IGNORECASE | re.MULTILINE)
COMMON_LIBS = ["figure_native", "SDL3"]
FPM_LINK = [*COMMON_LIBS, "figure_platform"]  # fpm.toml [build] link: see fpm_link
PLATFORMS = ("linux", "macos", "windows")
LIBRARY_ROOT = "src/lib/figure_library.F90"
PUBLIC_MODULES = ("figure", "figure_testing")
USE_RE = re.compile(r"^\s*use\s+(\w+)", re.IGNORECASE | re.MULTILINE)
# a use statement of a library source: `use m`, `use :: m`, `use, intrinsic :: m`, `use, non_intrinsic :: m`
LIB_USE_RE = re.compile(r"^\s*use\b\s*(?:,\s*(\w+)\s*)?(?:::)?\s*(\w+)", re.IGNORECASE | re.MULTILINE)
MODULE_RE = re.compile(r"^\s*module\s+(?!procedure\b|function\b|subroutine\b)(\w+)\s*(?:!.*)?$", re.IGNORECASE | re.MULTILINE)
# modules the compiler provides: the intrinsic ones, OpenMP's and OpenACC's (FUNDAL's backends; `devmodule` is its macro
# naming one of the two, fundal.H)
COMPILER_MODULES = {
    "iso_fortran_env", "iso_c_binding", "ieee_arithmetic", "ieee_exceptions", "ieee_features", "omp_lib", "omp_lib_kinds",
    "openacc", "devmodule",
}  # fmt: skip
# macros of the libraries guarding a `use` of a module from outside the set: while no mode defines one, its `#ifdef` blocks
# are not compiled and their `use`s do not count (VTKFortran's bindings to a parallel HDF5: mpi_f08)
LIB_GUARD_MACROS = ("VTKFORTRAN_USE_MPI",)
LIB_SOURCE_SUFFIXES = (".f90", ".F90", ".inc", ".INC", ".h", ".H")  # sources and the files they include
# the two paths (szaghi/figure#15 §2): the fobos variable naming each path's seam implementations, and the fpm tree
PATH_VARIABLES = {"imgui": "$PATH_IMGUI", "fortran": "$PATH_FORTRAN", "fortran_a": "$PATH_FORTRAN_A"}
# the directories a path leaves out of its variable's (szaghi/figure#15 G3 H9: B's seam out of the A build, whose
# modes exclude it): fobos variables
PATH_EXCLUDES = {"fortran_a": "$SEAM_B"}
FPM_TREE = "build/fpm-lib"
PROGRAM_DIRS = ("src/tests", "src/examples")  # what a mode's `src` adds to the library: programs (and their modules)
# the benchmark's per-frame scene data (szaghi/figure#16 C7): the fobos variable naming its source, its modes' prefix
BENCH_DATA = "$BENCH_DATA"
BENCH_DATA_MODE = "bench-data-"
FORTRAN_SUFFIXES = (".f90", ".F90", ".inc")


def current_platform() -> str:
    """Return the platform name of the fobos varsets for the running system.

    Returns
    -------
    str
        ``linux``, ``macos`` or ``windows``.
    """
    if sys.platform == "darwin":
        return "macos"
    if sys.platform in ("win32", "cygwin", "msys"):
        return "windows"
    return "linux"


def fobos_varsets(fobos: Path) -> dict[str, dict[str, list[str]]]:
    """Return the native link settings of each platform varset of the fobos file.

    Parameters
    ----------
    fobos : Path
        The fobos file.

    Returns
    -------
    dict[str, dict[str, list[str]]]
        Platform -> ``{"libs": [...], "lflags": [...], "defines": [...]}`` (``$OS_DEFINES``).
    """
    parser = configparser.ConfigParser(interpolation=None)
    parser.optionxform = str  # keep the case of the keys
    parser.read(fobos)
    varsets: dict[str, dict[str, list[str]]] = {}
    for platform in PLATFORMS:
        section = f"varset:{platform}"
        if parser.has_section(section):
            varsets[platform] = {
                "libs": parser[section].get("$NATIVE_LIBS", "").split(),
                "lflags": parser[section].get("$NATIVE_LFLAGS", "").split(),
                "defines": parser[section].get("$OS_DEFINES", "").split(),
            }
    return varsets


def sdl_static_link(pc: Path) -> tuple[set[str], set[str]]:
    """Return the libraries and frameworks of SDL's static link line.

    Parameters
    ----------
    pc : Path
        SDL's pkg-config file (``lib/pkgconfig/sdl3.pc``).

    Returns
    -------
    tuple[set[str], set[str]]
        Library names (``-lX``, ``-pthread`` as ``pthread``) and framework names.
    """
    tokens: list[str] = []
    for line in pc.read_text(encoding="utf-8").splitlines():
        if line.startswith(("Libs:", "Libs.private:")):
            tokens += line.split(":", 1)[1].split()
    libs: set[str] = set()
    frameworks: set[str] = set()
    for i, tok in enumerate(tokens):
        if tok.startswith("-l"):
            libs.add(tok[2:])
        elif tok == "-pthread":
            libs.add("pthread")
        elif tok.startswith(("-Wl,-framework,", "-Wl,-weak_framework,")):
            frameworks.add(tok.rsplit(",", 1)[1])
        elif tok in ("-framework", "-weak_framework") and i + 1 < len(tokens):
            frameworks.add(tokens[i + 1])
    return libs, frameworks


def frameworks_of(lflags: list[str]) -> set[str]:
    """Return the frameworks named in linker flags (``-framework X``)."""
    return {
        lflags[i + 1]
        for i, f in enumerate(lflags[:-1])
        if f in ("-framework", "-weak_framework")
    }


def program_sources(*dirs: Path) -> set[str]:
    """Return the sources (relative to the root) under ``dirs`` that contain a main program.

    Parameters
    ----------
    *dirs : Path
        Directories to scan.

    Returns
    -------
    set[str]
        POSIX paths relative to the repository root.
    """
    found: set[str] = set()
    for d in dirs:
        for f in sorted(d.glob("*.[Ff]90")):
            if PROGRAM_RE.search(f.read_text(encoding="utf-8", errors="replace")):
                found.add(f.relative_to(ROOT).as_posix())
    return found


def fpm_programs(manifest: dict) -> set[str]:
    """Return the example and test program sources declared in fpm.toml.

    Parameters
    ----------
    manifest : dict
        The parsed fpm.toml.

    Returns
    -------
    set[str]
        POSIX paths relative to the repository root.
    """
    declared: set[str] = set()
    for kind in ("example", "test", "executable"):
        for entry in manifest.get(kind, []):
            declared.add(f"{entry['source-dir']}/{entry['main']}")
    return declared


def link_flags(platform: str) -> int:
    """Print the platform's native link line (``$NATIVE_LIBS`` as ``-l`` options, then ``$NATIVE_LFLAGS``).

    Parameters
    ----------
    platform : str
        Platform name of the varset.

    Returns
    -------
    int
        Exit status: 0, or 1 if the fobos file has no varset for the platform.
    """
    varsets = fobos_varsets(ROOT / "fobos")
    if platform not in varsets:
        print(f"check_sync: fobos has no [varset:{platform}]", file=sys.stderr)
        return 1
    v = varsets[platform]
    print(" ".join([f"-l{lib}" for lib in v["libs"]] + v["lflags"]))
    return 0


def os_defines(platform: str) -> int:
    """Print the platform's ``$OS_DEFINES`` (gfortran's target macro on the Fortran path; empty on Linux).

    Parameters
    ----------
    platform : str
        Platform name of the varset.

    Returns
    -------
    int
        Exit status: 0, or 1 if the fobos file has no varset for the platform.
    """
    varsets = fobos_varsets(ROOT / "fobos")
    if platform not in varsets:
        print(f"check_sync: fobos has no [varset:{platform}]", file=sys.stderr)
        return 1
    print(" ".join(varsets[platform]["defines"]))
    return 0


def fpm_link(platform: str) -> int:
    """Prepare fpm's link: write ``lib/libfigure_platform.a`` where needed and print the ``--link-flag`` value.

    fpm places ``--link-flag`` before the object files and its ``[build] link`` libraries after them; GNU ld scans
    each archive once, left to right, so archives given before the objects (the C++ runtime and Windows' import
    libraries) resolve nothing. fpm.toml therefore links ``figure_platform`` last, and with GNU ld (Linux, Windows)
    ``lib/libfigure_platform.a`` is an implicit linker script, ``INPUT(-l...)``, adding the platform's libraries
    there. ld64 (macOS) reads no linker scripts but does not depend on order: there the native build installs a
    real ``libfigure_platform.a`` and the platform's libraries and frameworks go in ``--link-flag``.

    Parameters
    ----------
    platform : str
        Platform name of the varset.

    Returns
    -------
    int
        Exit status: 0, or 1 if the fobos file has no varset for the platform.
    """
    varsets = fobos_varsets(ROOT / "fobos")
    if platform not in varsets:
        print(f"check_sync: fobos has no [varset:{platform}]", file=sys.stderr)
        return 1
    v = varsets[platform]
    extra = [f"-l{lib}" for lib in v["libs"] if lib not in COMMON_LIBS]
    if platform == "macos":
        print(" ".join(extra + v["lflags"]))
        return 0
    script = ROOT / "lib" / "libfigure_platform.a"
    text = (
        f"/* GNU ld implicit linker script, written by scripts/check_sync.py from fobos [varset:{platform}] */\n"
        f"INPUT({' '.join(extra)})\n"
    )
    if (
        not script.exists()
        or script.read_text(encoding="utf-8", errors="replace") != text
    ):
        script.write_text(text, encoding="utf-8")
    print(" ".join(v["lflags"]))
    return 0


def package_sources() -> list[str]:
    """Differences between the C sources CMake compiles into figure_native and those scripts/fpm_package.py ships.

    The package builds the Fortran path (szaghi/figure#15 P26): no C++, only the C leaves of the native layer, which
    figure_native compiles too (its ``.c`` sources, and the generated figure_font_data.c).

    Returns
    -------
    list[str]
        One message per C source compiled by one build and not the other (by file name).
    """
    import importlib.util  # noqa: PLC0415 (only this check needs it)

    spec = importlib.util.spec_from_file_location("fpm_package", ROOT / "scripts" / "fpm_package.py")
    assert spec is not None and spec.loader is not None
    pkg = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(pkg)
    shipped = set(pkg.C_SOURCES)
    cmake = (ROOT / "native" / "CMakeLists.txt").read_text(encoding="utf-8")
    block = re.search(r"add_library\(figure_native STATIC(.*?)\)\n", cmake, re.S)
    compiled = set(re.findall(r"([\w.]+\.c)\b", block.group(1))) if block else set()
    compiled |= set(re.findall(r"target_sources\(figure_native PRIVATE \S*?([\w.]+\.c)\)", cmake))
    return [f"compiled by CMake, not shipped by scripts/fpm_package.py: {f}" for f in sorted(compiled - shipped)] + [
        f"shipped by scripts/fpm_package.py, not compiled by CMake: {f}" for f in sorted(shipped - compiled)
    ]


def implot_ref() -> list[str]:
    """Check the side-by-side tests' reference modules: the -imgui path's plot modules renamed (gen_implot_ref.py).

    Returns
    -------
    list[str]
        The discrepancy, if any.
    """
    sys.path.insert(0, str(ROOT / "scripts"))
    import gen_implot_ref  # noqa: PLC0415 (a sibling script)

    return [
        f"{target.relative_to(ROOT).as_posix()} is not current: run python3 scripts/gen_implot_ref.py"
        for module, target in gen_implot_ref.TARGETS.items()
        if not target.is_file() or target.read_text(encoding="utf-8") != gen_implot_ref.generate(module)
    ]


def remote_page() -> list[str]:
    """Check the Fortran remote server's client page against native/figure_remote_client.html (szaghi/figure#15 P25).

    Returns
    -------
    list[str]
        The discrepancies.
    """
    sys.path.insert(0, str(ROOT / "scripts"))
    import gen_remote_page  # noqa: PLC0415 (a sibling script)

    target = ROOT / gen_remote_page.OUT
    text = gen_remote_page.module((ROOT / gen_remote_page.SRC).read_bytes())
    if not target.is_file() or target.read_text(encoding="utf-8") != text:
        return [f"{gen_remote_page.OUT.as_posix()} is not current: run python3 scripts/gen_remote_page.py"]
    return []


def hub_themes() -> list[str]:
    """Check the Fortran path's bundled themes, looks and palettes against themes/ (szaghi/figure#15 G3, H1).

    Returns
    -------
    list[str]
        The discrepancies.
    """
    sys.path.insert(0, str(ROOT / "scripts"))
    import gen_hub_themes  # noqa: PLC0415 (a sibling script)

    target = ROOT / gen_hub_themes.OUT
    if not target.is_file() or target.read_text(encoding="utf-8") != gen_hub_themes.module(ROOT):
        return [f"{gen_hub_themes.OUT.as_posix()} is not current: run python3 scripts/gen_hub_themes.py"]
    return []


def library_root() -> list[str]:
    """Check that the static-library modes build from the library root and that it uses every public module.

    Returns
    -------
    list[str]
        The discrepancies.
    """
    errors = []
    cfg = fobos_parser()
    modes = [s for s in cfg.sections() if s.startswith("figure-static-")]
    if not modes:
        errors.append("fobos has no figure-static-* mode")
    for mode in modes:
        target = mode_options(cfg, mode).get("target", "")  # its own or its template's (the -imgui modes)
        if target != LIBRARY_ROOT:
            errors.append(f"fobos [{mode}] target must be {LIBRARY_ROOT} (the library root), it is {target!r}")
    root = ROOT / LIBRARY_ROOT
    used = {m.lower() for m in USE_RE.findall(root.read_text(encoding="utf-8"))} if root.exists() else set()
    errors.extend(
        f"{LIBRARY_ROOT} does not use {m}: lib/libfigure.a would miss it" for m in PUBLIC_MODULES if m not in used
    )
    return errors


def fobos_libraries(fobos: Path) -> tuple[dict[str, dict[str, str]], Path, set[str]]:
    """Return the Fortran libraries of fobos ``[dependencies]``, their directory and the files fobos excludes.

    Parameters
    ----------
    fobos : Path
        The fobos file.

    Returns
    -------
    tuple[dict[str, dict[str, str]], Path, set[str]]
        Library name -> its spec options (``url``, ``branch``, ``tag``, ``rev``, ``semver``, ``src``, ...), the
        ``deps_dir`` (absolute) and the excluded files (``$EXCLUDE``, POSIX paths relative to ``deps_dir``).
    """
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    parser.optionxform = str  # keep the case of the names
    parser.read(fobos, encoding="utf-8")
    libraries: dict[str, dict[str, str]] = {}
    deps_dir = ROOT / ".fobis_deps"
    if parser.has_section("dependencies"):
        for name, spec in parser["dependencies"].items():
            if name == "deps_dir":
                deps_dir = ROOT / spec.strip()
                continue
            parts = [part.strip() for part in spec.split("::")]
            options = {"url": parts[0]}
            for part in parts[1:]:
                key, _, value = part.partition("=")
                options[key.strip()] = value.strip()
            libraries[name] = options
    excluded: set[str] = set()
    for section in parser.sections():
        if "$EXCLUDE" in parser[section]:
            for path in parser[section]["$EXCLUDE"].split():
                full = ROOT / path
                excluded.add(full.relative_to(deps_dir).as_posix() if full.is_relative_to(deps_dir) else path)
    return libraries, deps_dir, excluded


def library_sources(libraries: dict[str, dict[str, str]], deps_dir: Path, excluded: set[str]) -> dict[str, list[Path]]:
    """Return the sources FIGURE compiles of each fetched library: its ``src`` directories, fobos' exclusions left out.

    Parameters
    ----------
    libraries : dict[str, dict[str, str]]
        The libraries of fobos ``[dependencies]``.
    deps_dir : Path
        Where the libraries are, one directory each by name: fobos' ``deps_dir`` (``fobis fetch``) or another.
    excluded : set[str]
        Files fobos excludes (POSIX, relative to ``deps_dir``).

    Returns
    -------
    dict[str, list[Path]]
        Library name -> its source and include files; a library not fetched is missing.
    """
    found: dict[str, list[Path]] = {}
    for name, options in libraries.items():
        root = deps_dir / name
        if not root.is_dir():
            continue
        files: list[Path] = []
        for sub in options.get("src", ".").split(","):
            files += [f for f in sorted((root / sub.strip()).rglob("*"))
                      if f.suffix in LIB_SOURCE_SUFFIXES and f.relative_to(deps_dir).as_posix() not in excluded]  # fmt: skip
        found[name] = files
    return found


def fortran_libraries() -> list[str]:
    """Check the Fortran libraries: the same set in fobos and fpm.toml, never pinned, closed under ``use``.

    Returns
    -------
    list[str]
        The discrepancies.
    """
    errors: list[str] = []
    libraries, deps_dir, excluded = fobos_libraries(ROOT / "fobos")
    manifest = tomllib.loads((ROOT / "fpm.toml").read_text(encoding="utf-8"))
    fpm_deps = manifest.get("dependencies", {})
    errors.extend(f"library in fobos [dependencies], not in fpm.toml: {n}" for n in sorted(set(libraries) - set(fpm_deps)))
    errors.extend(f"library in fpm.toml [dependencies], not in fobos: {n}" for n in sorted(set(fpm_deps) - set(libraries)))
    for name in sorted(set(libraries) & set(fpm_deps)):
        fobos_spec, fpm_spec = libraries[name], fpm_deps[name]
        pins = [k for k in ("tag", "rev", "semver") if k in fobos_spec] + [k for k in ("tag", "rev") if k in fpm_spec]
        if pins:
            errors.append(f"library {name} is pinned ({', '.join(sorted(set(pins)))}): it tracks its default branch")
        if fobos_spec["url"].removesuffix(".git") != str(fpm_spec.get("git", "")).removesuffix(".git"):
            errors.append(f"library {name}: fobos URL {fobos_spec['url']}, fpm.toml git {fpm_spec.get('git')}")
        if "branch" not in fobos_spec or fobos_spec["branch"] != fpm_spec.get("branch"):
            errors.append(
                f"library {name}: fobos branch {fobos_spec.get('branch')}, fpm.toml branch {fpm_spec.get('branch')}"
            )
    sources = library_sources(libraries, deps_dir, excluded)
    missing = sorted(set(libraries) - set(sources))
    if missing:
        print(f"check_sync: {', '.join(missing)} not fetched (fobis fetch): the closure of the libraries is not checked")
        return errors
    defined: set[str] = set()
    used: dict[str, set[str]] = {}
    modes = (ROOT / "fobos").read_text(encoding="utf-8")
    unset = "|".join(m for m in LIB_GUARD_MACROS if f"-D{m}" not in modes)
    guarded = re.compile(rf"^#ifdef\s+(?:{unset})\b.*?^#(?:else|endif)\b", re.DOTALL | re.MULTILINE) if unset else None
    for name, files in sources.items():
        for f in files:
            text = f.read_text(encoding="utf-8", errors="replace")
            if guarded:
                text = guarded.sub("", text)
            defined |= {m.lower() for m in MODULE_RE.findall(text)}
            for nature, module in LIB_USE_RE.findall(text):
                if nature.lower() != "intrinsic":
                    used.setdefault(module.lower(), set()).add(name)
    for module in sorted(set(used) - defined - COMPILER_MODULES):
        errors.append(
            f"module {module}, used by {', '.join(sorted(used[module]))}, comes from no library of fobos [dependencies]"
            " (the set must be closed: add the library that defines it, here and in fpm.toml)"
        )
    return errors


def fobos_parser() -> configparser.ConfigParser:
    """Return the fobos file parsed (keys' case kept, no interpolation)."""
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    parser.optionxform = str
    parser.read(ROOT / "fobos", encoding="utf-8")
    return parser


def fobos_variables(parser: configparser.ConfigParser) -> dict[str, str]:
    """Return fobos' ``[common-variables]``, continuation lines joined."""
    if not parser.has_section("common-variables"):
        return {}
    return {k: " ".join(v.split()) for k, v in parser["common-variables"].items()}


def expand(value: str, variables: dict[str, str]) -> list[str]:
    """Return a fobos value as its words, its ``$VARIABLES`` replaced (longest names first, as FoBiS does)."""
    for name in sorted(variables, key=len, reverse=True):
        value = value.replace(name, variables[name])
    return value.split()


def mode_options(parser: configparser.ConfigParser, mode: str) -> dict[str, str]:
    """Return a mode's options, its templates' (recursively) under its own, as FoBiS reads them."""
    options: dict[str, str] = {}
    if parser.has_option(mode, "template"):
        options.update(mode_options(parser, parser.get(mode, "template")))
    options.update({k: v for k, v in parser[mode].items() if k != "template"})
    return options


def mode_path(mode: str) -> str:
    """Return the path a mode builds, by its suffix: ``imgui`` (-imgui), ``fortran_a`` (-fortran-a), else ``fortran``."""
    if mode.endswith("-imgui"):
        return "imgui"
    return "fortran_a" if mode.endswith("-fortran-a") else "fortran"


def path_dirs(path: str) -> list[str]:
    """Return the library directories of a path (a key of PATH_VARIABLES): ``src/lib`` and the path's seams."""
    variables = fobos_variables(fobos_parser())
    return ["src/lib", *(d.rstrip("/") for d in expand(PATH_VARIABLES[path], variables))]


def sources_under(dirs: list[str], excluded: list[str] | None = None) -> list[Path]:
    """Return the Fortran sources and include files under ``dirs`` (recursively), those under ``excluded`` left out."""
    found: list[Path] = []
    for d in dirs:
        for f in sorted((ROOT / d).rglob("*")):
            rel = f.relative_to(ROOT).as_posix()
            if f.is_file() and f.suffix in FORTRAN_SUFFIXES and not any(rel.startswith(f"{x}/") for x in excluded or []):
                found.append(f)
    return found


def path_excluded(path: str) -> list[str]:
    """Return the directories a path leaves out of its own (PATH_EXCLUDES; none for most)."""
    if path not in PATH_EXCLUDES:
        return []
    variables = fobos_variables(fobos_parser())
    return [d.rstrip("/") for d in expand(PATH_EXCLUDES[path], variables)]


def path_sources(path: str) -> list[Path]:
    """Return the library sources of a path (``fortran``: the default one; ``imgui``; ``fortran_a``)."""
    return sources_under(path_dirs(path), path_excluded(path))


def duplicated_modules(files: list[Path]) -> dict[str, list[str]]:
    """Return the modules defined by more than one of ``files``: name -> the files defining it."""
    where: dict[str, list[str]] = {}
    for f in files:
        for m in MODULE_RE.findall(f.read_text(encoding="utf-8", errors="replace")):
            where.setdefault(m.lower(), []).append(f.relative_to(ROOT).as_posix())
    return {m: fs for m, fs in where.items() if len(fs) > 1}


def paths() -> list[str]:
    """Check the paths: each mode's library is one path's set, defining each module once; fpm's is the Fortran path.

    Returns
    -------
    list[str]
        The discrepancies.
    """
    errors: list[str] = []
    parser = fobos_parser()
    variables = fobos_variables(parser)
    missing = [v for v in [*PATH_VARIABLES.values(), *PATH_EXCLUDES.values()] if v not in variables]
    if missing:
        return [f"fobos [common-variables] lacks {', '.join(missing)} (the paths, #15 §2)"]
    sets = {path: set(path_dirs(path)) for path in PATH_VARIABLES}
    modes = parser.get("modes", "modes", fallback="").split() if parser.has_section("modes") else []
    for mode in modes:
        if mode.startswith(BENCH_DATA_MODE):  # no library: the benchmark's scene data (bench_data)
            continue
        options = mode_options(parser, mode)
        src = [d.rstrip("/") for d in expand(options.get("src", ""), variables)]
        library = {d for d in src if not d.startswith(PROGRAM_DIRS)}
        path = mode_path(mode)
        if library != sets[path]:
            errors.append(
                f"fobos [{mode}]: its library is {' '.join(sorted(library))}, not src/lib and "
                f"{PATH_VARIABLES[path]} ({' '.join(sorted(sets[path] - {'src/lib'}))})"
            )
        excluded = [x.rstrip("/") for x in expand(options.get("exclude_dirs", ""), variables)]
        left = [d for d in path_excluded(path) if d not in excluded]
        if left:
            errors.append(f"fobos [{mode}]: must leave out {' '.join(left)} (exclude_dirs: {PATH_EXCLUDES[path]})")
        files = sources_under(src, excluded)
        for module, where in sorted(duplicated_modules(files).items()):
            errors.append(f"fobos [{mode}]: module {module} defined {len(where)} times: {', '.join(where)}")
    for path in PATH_VARIABLES:
        names: dict[str, list[str]] = {}
        for f in path_sources(path):
            names.setdefault(f.name, []).append(f.relative_to(ROOT).as_posix())
        errors.extend(
            f"the {path} path has two files named {n} (an assembled tree is flat): {', '.join(fs)}"
            for n, fs in sorted(names.items()) if len(fs) > 1
        )  # fmt: skip
    manifest = tomllib.loads((ROOT / "fpm.toml").read_text(encoding="utf-8"))
    source_dir = manifest.get("library", {}).get("source-dir")
    if source_dir != FPM_TREE:
        errors.append(f"fpm.toml [library] source-dir must be {FPM_TREE} (the Fortran path's tree), it is {source_dir}")
    return errors


def bench_data() -> list[str]:
    """Check that the two paths' benchmarks build their per-frame scene data with the same flags (szaghi/figure#16 C7).

    Each ``bench-data-<m>`` mode builds ``$BENCH_DATA`` (its target), with the compiler, cflags and OpenMP setting of
    the test mode ``tests-<m>-imgui`` (szaghi/figure#15 P26: the flags the default modes had up to v0.8, so that the
    scene data, and the benchmark's numbers, do not change with the switch of path; ``tests-<m>`` when fobos has no
    -imgui mode). Every mode that compiles src/tests excludes ``$BENCH_DATA`` (``exclude``) and depends (``dependon``)
    on one ``bench-data-*`` mode of its own compiler; a mode templated on another test mode (an ``-imgui`` or
    ``-fortran-a`` mode, on its default mode) on the same one as its template.

    Returns
    -------
    list[str]
        The discrepancies.
    """
    parser = fobos_parser()
    variables = fobos_variables(parser)
    if BENCH_DATA not in variables:
        return [f"fobos [common-variables] lacks {BENCH_DATA} (the benchmark's scene data, #16 C7)"]
    data = variables[BENCH_DATA].rstrip("/")
    modes = parser.get("modes", "modes", fallback="").split() if parser.has_section("modes") else []
    builds = [m for m in modes if m.startswith(BENCH_DATA_MODE)]
    if not builds:
        return [f"fobos has no {BENCH_DATA_MODE}* mode (the benchmark's scene data, #16 C7)"]
    errors: list[str] = []

    def words(options: dict[str, str], key: str) -> list[str]:
        return [w.rstrip("/") for w in expand(options.get(key, ""), variables)]

    for build in builds:
        own = mode_options(parser, build)
        reference = "tests-" + build.removeprefix(BENCH_DATA_MODE)
        if f"{reference}-imgui" in modes:
            reference = f"{reference}-imgui"
        if reference not in modes:
            errors.append(f"fobos [{build}]: no test mode {reference} to take the flags of")
            continue
        ref = mode_options(parser, reference)
        for key in ("compiler", "cflags", "openmp"):
            if words(own, key) != words(ref, key):
                errors.append(f"fobos [{build}]: its {key} must be [{reference}]'s, {ref.get(key, '')!r}")
        if words(own, "target") != [data]:
            errors.append(f"fobos [{build}]: its target must be {BENCH_DATA} ({data})")
    for mode in modes:
        options = mode_options(parser, mode)
        if mode in builds or "src/tests" not in words(options, "src"):
            continue
        if data not in words(options, "exclude"):
            errors.append(f"fobos [{mode}]: must exclude {BENCH_DATA} ({data}), linked from a {BENCH_DATA_MODE}* mode")
        deps = [d.removeprefix("fobos:") for d in options.get("dependon", "").split() if d.startswith("fobos:")]
        deps = [d for d in deps if d.startswith(BENCH_DATA_MODE)]
        if len(deps) != 1 or deps[0] not in builds:
            errors.append(f"fobos [{mode}]: must depend on one {BENCH_DATA_MODE}* mode (dependon), not {deps}")
            continue
        if words(mode_options(parser, deps[0]), "compiler") != words(options, "compiler"):
            errors.append(f"fobos [{mode}]: depends on {deps[0]}, built by another compiler")
        template = parser.get(mode, "template", fallback="")
        if template in modes:
            ref_deps = [d.removeprefix("fobos:") for d in mode_options(parser, template).get("dependon", "").split()]
            if deps[0] not in ref_deps:
                errors.append(f"fobos [{mode}]: must link [{template}]'s scene data, not {deps[0]}")
    return errors


def path_only_tests() -> list[str]:
    """Check that each test mode leaves out the tests of the other path (szaghi/figure#15 P26).

    ``$IMGUI_ONLY`` (the tests of Dear ImGui's bindings) is built by the ``-imgui`` modes only, ``$FORTRAN_PATH_ONLY``
    (the tests of what the Fortran path alone does, e.g. K8's layouts reset once) by the default modes only: the
    ``-fortran-a`` modes (the app on A) leave out both. ``$RECORDED`` (the directory of the tests recorded from the
    Fortran path, #15 P27 K12) is built by the default modes only: the others leave it out by ``exclude_dirs``.

    Returns
    -------
    list[str]
        The discrepancies.
    """
    parser = fobos_parser()
    variables = fobos_variables(parser)
    only = {"$IMGUI_ONLY": ("fortran", "fortran_a"), "$FORTRAN_PATH_ONLY": ("imgui", "fortran_a")}
    only_dirs = {"$RECORDED": ("imgui", "fortran_a")}
    errors = [f"fobos [common-variables] lacks {v} (#15 P26, P27)" for v in [*only, *only_dirs] if v not in variables]
    if errors:
        return errors
    modes = parser.get("modes", "modes", fallback="").split() if parser.has_section("modes") else []
    for mode in modes:
        options = mode_options(parser, mode)
        if mode.startswith(BENCH_DATA_MODE) or "src/tests" not in [w.rstrip("/") for w in expand(options.get("src", ""), variables)]:
            continue
        excluded = set(expand(options.get("exclude", ""), variables))
        for name, paths_out in only.items():
            if mode_path(mode) in paths_out and not set(expand(name, variables)) <= excluded:
                errors.append(f"fobos [{mode}]: must exclude {name} (the other path's tests)")
        excluded_dirs = {x.rstrip("/") for x in expand(options.get("exclude_dirs", ""), variables)}
        for name, paths_out in only_dirs.items():
            dirs = {x.rstrip("/") for x in expand(name, variables)}
            if mode_path(mode) in paths_out and not dirs <= excluded_dirs:
                errors.append(f"fobos [{mode}]: must leave out {name} (exclude_dirs: the Fortran path's tests)")
            if mode_path(mode) not in paths_out and dirs & excluded_dirs:
                errors.append(f"fobos [{mode}]: must build {name} (not in its exclude_dirs)")
    return errors


def fpm_tree() -> int:
    """Write the Fortran path's library in one directory (``FPM_TREE``), the source-dir of fpm.toml's library.

    The files are copied (not linked: Windows), each only when it changed; files no longer in the path are removed.

    Returns
    -------
    int
        Exit status: 0, or 1 when the path has two files of the same name.
    """
    tree = ROOT / FPM_TREE
    sources = {f.name: f for f in path_sources("fortran")}
    if len(sources) != len(path_sources("fortran")):
        print("check_sync: the Fortran path has two files of the same name: run check_sync.py", file=sys.stderr)
        return 1
    tree.mkdir(parents=True, exist_ok=True)
    for old in tree.iterdir():
        if old.name not in sources:
            old.unlink()
    for name, f in sources.items():
        dst = tree / name
        data = f.read_bytes()
        if not dst.is_file() or dst.read_bytes() != data:
            dst.write_bytes(data)
    return 0


def check() -> int:
    """Run the checks.

    Returns
    -------
    int
        Exit status: 0 in sync, 1 otherwise.
    """
    errors: list[str] = []
    manifest = tomllib.loads((ROOT / "fpm.toml").read_text(encoding="utf-8"))

    fpm_libs = manifest.get("build", {}).get("link", [])
    if fpm_libs != FPM_LINK:
        errors.append(f"fpm.toml [build] link must be {FPM_LINK}, it is {fpm_libs}")
    varsets = fobos_varsets(ROOT / "fobos")
    for platform in PLATFORMS:
        if platform not in varsets:
            errors.append(f"fobos has no [varset:{platform}]")
        elif varsets[platform]["libs"][:2] != COMMON_LIBS:
            errors.append(
                f"fobos [varset:{platform}] $NATIVE_LIBS must start with {' '.join(COMMON_LIBS)}"
            )

    platform = current_platform()
    pc = ROOT / "lib" / "pkgconfig" / "sdl3.pc"
    if pc.exists() and platform in varsets:
        libs, frameworks = sdl_static_link(pc)
        missing_libs = sorted(libs - set(varsets[platform]["libs"]))
        missing_fw = sorted(frameworks - frameworks_of(varsets[platform]["lflags"]))
        if missing_libs:
            errors.append(
                f"[varset:{platform}] $NATIVE_LIBS lacks {missing_libs}, needed by SDL ({pc.name})"
            )
        if missing_fw:
            errors.append(
                f"[varset:{platform}] $NATIVE_LFLAGS lacks frameworks {missing_fw}, needed by SDL"
            )
    else:
        print(
            f"check_sync: {pc.relative_to(ROOT)} not built: the {platform} link line is not checked against SDL"
        )

    on_disk = program_sources(
        ROOT / "src" / "examples", ROOT / "src" / "tests", ROOT / "src" / "tests" / "bench", ROOT / "src" / "tests" / "recorded"
    )
    declared = fpm_programs(manifest)
    errors.extend(
        f"program not declared in fpm.toml: {p}" for p in sorted(on_disk - declared)
    )
    errors.extend(
        f"fpm.toml declares a missing program: {p}" for p in sorted(declared - on_disk)
    )

    errors.extend(package_sources())
    errors.extend(library_root())
    errors.extend(paths())
    errors.extend(bench_data())
    errors.extend(path_only_tests())
    errors.extend(implot_ref())
    errors.extend(remote_page())
    errors.extend(hub_themes())
    errors.extend(fortran_libraries())

    for e in errors:
        print(f"check_sync: {e}", file=sys.stderr)
    if not errors:
        print(
            f"check_sync: fobos and fpm.toml are in sync ({platform} link line covers SDL's)"
        )
    return 1 if errors else 0


def main(argv: list[str]) -> int:
    """Check, or print the link flags of a platform.

    Parameters
    ----------
    argv : list[str]
        Arguments, without the script name.

    Returns
    -------
    int
        Exit status.
    """
    parser = argparse.ArgumentParser(
        description="Check fobos/fpm.toml sync; print fpm link flags."
    )
    parser.add_argument(
        "--link-flags",
        nargs="?",
        const="",
        metavar="PLATFORM",
        help="print the native link line of a platform varset (default: the current platform)",
    )
    parser.add_argument(
        "--fpm-tree",
        action="store_true",
        help=f"write the Fortran path's library sources into {FPM_TREE} (fpm.toml's library) for scripts/fpm.sh",
    )
    parser.add_argument(
        "--path-sources",
        choices=sorted(PATH_VARIABLES),
        help="print the library sources of a path, one per line",
    )
    parser.add_argument(
        "--os-defines",
        nargs="?",
        const="",
        metavar="PLATFORM",
        help="print the $OS_DEFINES of a platform varset (default: the current platform)",
    )
    parser.add_argument(
        "--fpm-link",
        action="store_true",
        help="write lib/libfigure_platform.a if needed and print the --link-flag value for fpm (current platform)",
    )
    args = parser.parse_args(argv)
    if args.fpm_tree:
        return fpm_tree()
    if args.path_sources:
        print("\n".join(f.relative_to(ROOT).as_posix() for f in path_sources(args.path_sources)))
        return 0
    if args.fpm_link:
        return fpm_link(current_platform())
    if args.os_defines is not None:
        return os_defines(args.os_defines or current_platform())
    if args.link_flags is not None:
        return link_flags(args.link_flags or current_platform())
    return check()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
