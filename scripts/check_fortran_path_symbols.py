"""Check that the Fortran path's programs link none of the C++ libraries above Dear ImGui (szaghi/figure#15 G2).

The Fortran path (the default modes of fobos since szaghi/figure#15 P26) draws its plots, 3-D plots, gizmos, gradient
editor and code editor in Fortran; its programs must link Dear ImGui, SDL3, the backends and FIGURE's own native glue
only (since G3 H9 they link none of these either: ``--report``). This check reads
the symbols each program defines (``nm --defined-only``) and fails on any that one of these libraries defines in the
native archive (``lib/libfigure_native.a``, its members' global text and data symbols; weak symbols, which template
instantiations share, are left out):

  - ImPlot: ``implot.cpp.o``, ``implot_items.cpp.o``, ``implot_demo.cpp.o``, ``cimplot.cpp.o``;
  - ImPlot3D: ``implot3d.cpp.o``, ``implot3d_items.cpp.o``, ``implot3d_meshes.cpp.o``, ``implot3d_demo.cpp.o``,
    ``cimplot3d.cpp.o``;
  - ImGuizmo: ``ImGuizmo.cpp.o``; ImGradient: ``ImGradient.cpp.o``;
  - TextEditor (ImGuiColorTextEdit): ``TextEditor.cpp.o``, ``TextDiff.cpp.o``.

The only programs allowed to link some are the side-by-side tests of ``src/tests/fortran``, whose oracle is the C++
library itself, through a reference module (the -imgui path's module under another name). A program is exempt by
the reference modules its source uses, and only for the libraries each one needs:

  - ``figure_implot_ref``: ImPlot, ImPlot3D (the plot side makes both contexts) and ImGradient (its ``ip_colormap``
    and ``ig_gradient_edit`` live in figure_colormap.cpp, beside the C++ gradient editor);
  - ``figure_implot3d_ref``: ImPlot3D, and ImPlot (the plot side, which makes ImPlot3D's context);
  - ``figure_view3d_gizmos_ref``: ImGuizmo;
  - ``figure_editor_ref``: TextEditor;
  - ``figure_markdown_ref``: none of them (imgui_rich_md is not checked here).

With ``--native`` it reports G3's measure instead (#15 G3: "on the Fortran path, nothing comes from ``native/*.cpp`` any
more"): the members of the archive compiled from FIGURE's own C++ (``figure_*.cpp.o``; the C libraries of K1 there,
``figure_stb_truetype.c.o``, ``figure_stb_image.c.o`` and ``figure_stb_image_write.c.o``, are allowed) that each program
links, by member: how many programs link it and the entry points the Fortran sources bind in it (``bind(C, name=)`` in
``src/lib``, ``src/paths/fortran`` and, until G3 moves programs to the Fortran core, the seam's implementations A,
``src/paths/imgui/core`` and ``src/paths/core_a``, built by the ``-fortran-a`` modes; B's is ``src/paths/fortran``'s).
The side-by-side tests of ``src/tests/fortran`` (built by the ``-fortran-a`` modes) link Dear ImGui and the -imgui
path's glue on purpose (it is their oracle) and are counted apart. The report exits 0;
``--strict`` makes any program outside ``src/tests/fortran`` that links such a member a failure (exit 1), G3's pass
condition.

With ``--report`` it reports instead, per program, what G3 has left in it (#15 G3 H9): whether it links Dear ImGui
(a global symbol of ``imgui*.cpp.o``, ``cimgui.cpp.o`` or ``figure_glue_generated*.cpp.o``, the Dear ImGui group), the
native members of ``--native``, and the entry points bound from Fortran that it defines (an archive member linked
defines all its entries), each counted in one category by the Fortran sources that call it (outside interface
blocks): ``lib`` (``src/lib``), else ``path`` (``src/paths/fortran``), else ``seam`` (implementation A of the seam
only: ``src/paths/imgui/core``, ``src/paths/core_a``), else ``tests`` (``src/tests`` only); then the totals over the
programs outside ``src/tests/fortran``. An entry leaves ``lib`` and ``path`` as their calls go through the seam, and
``seam`` at the core's switch; the report exits 0.

``--exe DIR`` names the build directory whose programs are checked by default (``exe``; ``exe-a`` for the
``-fortran-a`` modes, the side-by-side tests among them): DIR and DIR/examples.

Usage::

    python3 scripts/check_fortran_path_symbols.py [--exe DIR] [DIR_OR_PROGRAM ...]   # default: exe and exe/examples
    python3 scripts/check_fortran_path_symbols.py --native [--strict] [--exe DIR] [DIR_OR_PROGRAM ...]
    python3 scripts/check_fortran_path_symbols.py --report [--exe DIR] [DIR_OR_PROGRAM ...]
    python3 scripts/check_fortran_path_symbols.py --self-test

Run it after building a default mode (``tests-gnu``, ``examples-gnu``, ...), never after an ``-imgui`` mode, whose
programs link the C++ libraries by design (every one of them would fail): a directory is scanned for executable files
(not recursively). Exit status 0 when every program is clean or exempt, 1 otherwise (each
program and the libraries it links printed), 2 when nothing was checked or the archive is missing. ``--self-test`` runs
the decisions on built-in symbol tables. Standard library only (Python >= 3.11).
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ARCHIVE = ROOT / "lib" / "libfigure_native.a"
SOURCES = ("src/tests", "src/examples", "docs/examples/src")  # where a program's source is found by its name
LIBRARIES: dict[str, tuple[str, ...]] = {
    "ImPlot": ("implot.cpp.o", "implot_items.cpp.o", "implot_demo.cpp.o", "cimplot.cpp.o"),
    "ImPlot3D": ("implot3d.cpp.o", "implot3d_items.cpp.o", "implot3d_meshes.cpp.o", "implot3d_demo.cpp.o",
                 "cimplot3d.cpp.o"),
    "ImGuizmo": ("ImGuizmo.cpp.o",),
    "ImGradient": ("ImGradient.cpp.o",),
    "TextEditor": ("TextEditor.cpp.o", "TextDiff.cpp.o"),
}
# reference module -> the libraries a side-by-side test using it may link (the module docstring gives the reasons)
REFERENCES: dict[str, frozenset[str]] = {
    "figure_implot_ref": frozenset({"ImPlot", "ImPlot3D", "ImGradient"}),
    "figure_implot3d_ref": frozenset({"ImPlot", "ImPlot3D"}),
    "figure_view3d_gizmos_ref": frozenset({"ImGuizmo"}),
    "figure_editor_ref": frozenset({"TextEditor"}),
    "figure_markdown_ref": frozenset(),
}
GLOBAL = set("TDBR")  # nm's global text, data, bss, read-only data
NATIVE_GLUE = re.compile(r"^figure_\w+\.cpp\.o$")  # FIGURE's own C++ in native/ (its C files are K1's libraries)
BIND = re.compile(r"""bind\s*\(\s*c\s*,\s*name\s*=\s*["'](\w+)["']""", re.I)
# the Fortran path's sources: its core's implementation B (src/paths/fortran/core) and A (src/paths/imgui/core,
# src/paths/core_a: the -fortran-a modes)
BINDING_SOURCES = ("src/lib", "src/paths/fortran", "src/paths/imgui/core", "src/paths/core_a")
DEAR_IMGUI = re.compile(r"^(imgui\w*|cimgui|figure_glue_generated\w*)\.cpp\.o$")  # the Dear ImGui group (--report)
# --report's categories of a bound entry, by the sources that call it: the first that does
CATEGORIES: tuple[tuple[str, tuple[str, ...]], ...] = (
    ("lib", ("src/lib",)),
    ("path", ("src/paths/fortran",)),
    ("seam", ("src/paths/imgui/core", "src/paths/core_a")),
    ("tests", ("src/tests",)),
)
INTERFACE = re.compile(r"^\s*(abstract\s+)?interface\b.*?^\s*end\s*interface\b", re.I | re.M | re.S)
BOUND_PROC = re.compile(r"(?:subroutine|function)\s+(\w+)\s*\([^)]*\)[^\n]*?(?:&\s*\n[^\n]*?)?"
                        r"bind\s*\(\s*c\s*,\s*name\s*=\s*[\"'](\w+)[\"']", re.I)
WORD = re.compile(r"\b[a-z_]\w*\b", re.I)
SIDE_BY_SIDE = "src/tests/fortran"  # the side-by-side tests: the -imgui path is their oracle
PROGRAM = re.compile(r"^\s*program\s+(\w+)", re.I | re.M)
USE = re.compile(r"^\s*use\s*(?:,\s*\w+\s*)?(?:::)?\s*(\w+)", re.I | re.M)


def owners(archive_nm: str) -> dict[str, str]:
    """Symbol -> library, from ``nm --defined-only -A`` of the archive (``archive:member:value type name``)."""
    member_lib = {m: lib for lib, members in LIBRARIES.items() for m in members}
    out: dict[str, str] = {}
    for line in archive_nm.splitlines():
        head, _, rest = line.rpartition(":")
        member = head.rpartition(":")[2] if head else ""
        fields = rest.split()
        if len(fields) != 3 or fields[1] not in GLOBAL or member not in member_lib:
            continue
        out[fields[2]] = member_lib[member]
    return out


def linked(program_nm: str, symbol_owner: dict[str, str]) -> set[str]:
    """The libraries a program's defined symbols (``nm --defined-only`` of it) come from."""
    found: set[str] = set()
    for line in program_nm.splitlines():
        fields = line.split()
        if len(fields) == 3 and fields[2] in symbol_owner:
            found.add(symbol_owner[fields[2]])
    return found


def allowed(uses: set[str]) -> frozenset[str]:
    """The libraries a program may link, by the reference modules it uses (none for any other program)."""
    out: set[str] = set()
    for module in uses:
        out |= REFERENCES.get(module.lower(), frozenset())
    return frozenset(out)


def verdict(name: str, libs: set[str], uses: set[str]) -> str | None:
    """None for a clean or exempt program, else the message."""
    extra = libs - allowed(uses)
    if not extra:
        return None
    refs = sorted(m for m in uses if m.lower() in REFERENCES)
    why = f" (its references {', '.join(refs)} allow {', '.join(sorted(allowed(uses))) or 'none'})" if refs else ""
    return f"{name}: links {', '.join(sorted(extra))}{why}"


def program_uses() -> dict[str, set[str]]:
    """Program name -> the modules its source file uses (the program's file and its other program units)."""
    out: dict[str, set[str]] = {}
    for where in SOURCES:
        for path in sorted((ROOT / where).rglob("*.F90")):
            text = path.read_text(errors="replace")
            for name in PROGRAM.findall(text):
                out[name.lower()] = {m.lower() for m in USE.findall(text)}
    return out


def nm(path: Path) -> str:
    """``nm --defined-only`` of a file (``-A`` for an archive)."""
    args = ["nm", "--defined-only"] + (["-A"] if path.suffix == ".a" else []) + [str(path)]
    return subprocess.run(args, capture_output=True, text=True, check=False).stdout


def programs(targets: list[str]) -> list[Path]:
    """The executables named, or found in the directories named (not recursively)."""
    out: list[Path] = []
    for t in targets:
        p = Path(t)
        if p.is_dir():
            out += sorted(c for c in p.iterdir() if c.is_file() and os.access(c, os.X_OK) and c.suffix == "")
        elif p.is_file():
            out.append(p)
    return out


def members(archive_nm: str) -> dict[str, str]:
    """Symbol -> archive member, for every member's global text and data symbols (weak and local ones left out)."""
    out: dict[str, str] = {}
    for line in archive_nm.splitlines():
        head, _, rest = line.rpartition(":")
        member = head.rpartition(":")[2] if head else ""
        fields = rest.split()
        if len(fields) == 3 and fields[1] in GLOBAL and member:
            out.setdefault(fields[2], member)
    return out


def native_linked(program_nm: str, symbol_member: dict[str, str]) -> set[str]:
    """The members of FIGURE's own C++ (native/*.cpp) whose global symbols a program defines."""
    found: set[str] = set()
    for line in program_nm.splitlines():
        fields = line.split()
        if len(fields) == 3 and fields[2] in symbol_member and NATIVE_GLUE.match(symbol_member[fields[2]]):
            found.add(symbol_member[fields[2]])
    return found


def bound_names() -> dict[str, set[str]]:
    """Entry point -> the Fortran files of the Fortran path that bind it (``bind(C, name=...)``)."""
    out: dict[str, set[str]] = {}
    for where in BINDING_SOURCES:
        for path in sorted((ROOT / where).rglob("*.F90")):
            for name in BIND.findall(path.read_text(errors="replace")):
                out.setdefault(name, set()).add(path.name)
    return out


def fortran_names() -> dict[str, set[str]]:
    """Entry point -> the Fortran names its interfaces give it (lower case), in the Fortran path's sources and tests."""
    out: dict[str, set[str]] = {}
    for where in (*BINDING_SOURCES, "src/tests"):
        for path in sorted((ROOT / where).rglob("*.F90")):
            for fname, cname in BOUND_PROC.findall(path.read_text(errors="replace")):
                out.setdefault(cname, set()).add(fname.lower())
    return out


def code_words(text: str) -> set[str]:
    """The words (lower case) of a Fortran source's code: interface blocks, comments and public statements left out."""
    text = INTERFACE.sub("", text)
    lines = [line.split("!", 1)[0] for line in text.splitlines()]
    return {w.lower() for line in lines if not line.strip().lower().startswith("public") for w in WORD.findall(line)}


def categorise(names: dict[str, set[str]], callers: dict[str, set[str]]) -> dict[str, str]:
    """Entry point -> its --report category, from its Fortran names and the words of each category's sources."""
    out: dict[str, str] = {}
    for cname, fnames in names.items():
        out[cname] = next((cat for cat, _ in CATEGORIES if fnames & callers.get(cat, set())), "other")
    return out


def category_callers() -> dict[str, set[str]]:
    """Category -> the words of the code of its sources (code_words)."""
    out: dict[str, set[str]] = {}
    for cat, dirs in CATEGORIES:
        for where in dirs:
            for path in sorted((ROOT / where).rglob("*.F90")):
                out.setdefault(cat, set()).update(code_words(path.read_text(errors="replace")))
    return out


def program_report(program_nm: str, symbol_member: dict[str, str], category: dict[str, str]) -> tuple[bool, set[str],
                                                                                                    dict[str, int]]:
    """A program's Dear ImGui (linked or not), native members, and bound entries it defines by category."""
    imgui = False
    natives: set[str] = set()
    counts = {cat: 0 for cat, _ in CATEGORIES}
    for line in program_nm.splitlines():
        fields = line.split()
        if len(fields) != 3 or fields[2] not in symbol_member:
            continue
        member = symbol_member[fields[2]]
        imgui = imgui or bool(DEAR_IMGUI.match(member))
        if NATIVE_GLUE.match(member):
            natives.add(member)
        cat = category.get(fields[2])
        if cat in counts:
            counts[cat] += 1
    return imgui, natives, counts


def report(found: list[Path], archive: Path) -> int:
    """The per-program report of --report (see the module docstring)."""
    symbol_member = members(nm(archive))
    category = categorise(fortran_names(), category_callers())
    tests = side_by_side()
    cats = [cat for cat, _ in CATEGORIES]
    print(f"{'program':44s} {'imgui':>5s} {'native':>6s} " + " ".join(f"{c:>5s}" for c in cats))
    path_imgui = 0
    path_natives: set[str] = set()
    path_entries = {c: set() for c in cats}
    for p in found:
        text = nm(p)
        imgui, natives, counts = program_report(text, symbol_member, category)
        side = p.name.lower() in tests
        print(f"{p.name + (' (side-by-side)' if side else ''):44s} {'yes' if imgui else 'no':>5s} {len(natives):6d} "
              + " ".join(f"{counts[c]:5d}" for c in cats))
        if side:
            continue
        path_imgui += imgui
        path_natives |= natives
        for line in text.splitlines():
            fields = line.split()
            if len(fields) == 3 and category.get(fields[2]) in path_entries and fields[2] in symbol_member:
                path_entries[category[fields[2]]].add(fields[2])
    n_path = sum(1 for p in found if p.name.lower() not in tests)
    print(f"check_fortran_path_symbols --report: {len(found)} programs, {n_path} outside {SIDE_BY_SIDE}: {path_imgui} "
          f"link Dear ImGui, {len(path_natives)} native members linked; bound entries they define, by category: "
          + ", ".join(f"{c} {len(path_entries[c])}" for c in cats))
    return 0


def side_by_side() -> set[str]:
    """The programs of src/tests/fortran (lower case)."""
    return {n.lower() for path in sorted((ROOT / SIDE_BY_SIDE).rglob("*.F90"))
            for n in PROGRAM.findall(path.read_text(errors="replace"))}


def native_report(found: list[Path], archive: Path, strict: bool) -> int:
    """G3's measure: the native/*.cpp members each program links (see the module docstring)."""
    symbol_member = members(nm(archive))
    bound = bound_names()
    tests = side_by_side()
    by_member: dict[str, list[str]] = {}
    side: dict[str, list[str]] = {}
    for p in found:
        for m in native_linked(nm(p), symbol_member):
            (side if p.name.lower() in tests else by_member).setdefault(m, []).append(p.name)
    entries: dict[str, list[str]] = {}
    for name, member in symbol_member.items():
        if name in bound and NATIVE_GLUE.match(member):
            entries.setdefault(member, []).append(name)
    print(f"check_fortran_path_symbols --native: {len(found)} programs ({sum(p.name.lower() in tests for p in found)} "
          f"side-by-side tests of {SIDE_BY_SIDE})")
    print(f"{'native member':36s} {'programs':>8s} {'side-by-side':>12s} {'bound':>5s}  entry points bound from Fortran")
    for m in sorted(set(by_member) | set(side), key=lambda m: (-len(by_member.get(m, [])), m)):
        names = sorted(entries.get(m, []))
        shown = " ".join(names[:8]) + (f" ... (+{len(names) - 8})" if len(names) > 8 else "")
        print(f"{m:36s} {len(by_member.get(m, [])):8d} {len(side.get(m, [])):12d} {len(names):5d}  {shown}")
    clean = sum(1 for p in found if p.name.lower() not in tests) - len({n for v in by_member.values() for n in v})
    print(f"check_fortran_path_symbols --native: {len(by_member)} native members linked by the path's programs; "
          f"{clean} programs link none")
    return 1 if strict and by_member else 0


def self_test() -> int:
    """The decisions on built-in tables."""
    archive = "\n".join([
        "lib/libfigure_native.a:implot.cpp.o:0000000000000010 T _ZN6ImPlot10CreateContextEv",
        "lib/libfigure_native.a:implot.cpp.o:0000000000000020 W _ZN6ImVec2C2Ev",
        "lib/libfigure_native.a:implot.cpp.o:0000000000000030 t _ZL5local",
        "lib/libfigure_native.a:implot3d.cpp.o:0000000000000010 T _ZN8ImPlot3D10CreateContextEv",
        "lib/libfigure_native.a:ImGuizmo.cpp.o:0000000000000010 T _ZN8ImGuizmo10ManipulateEv",
        "lib/libfigure_native.a:ImGradient.cpp.o:0000000000000010 T _ZN10ImGradient4EditEv",
        "lib/libfigure_native.a:TextEditor.cpp.o:0000000000000010 T _ZN10TextEditor6RenderEv",
        "lib/libfigure_native.a:imgui.cpp.o:0000000000000010 T _ZN5ImGui5BeginEv",
        "lib/libfigure_native.a:figure_native.cpp.o:0000000000000010 T fig_init",
    ])
    own = owners(archive)
    cases = [  # (what, program symbols, uses, expect a failure)
        ("a clean program", "0 T _ZN5ImGui5BeginEv\n0 T fig_init", set(), False),
        ("weak and local symbols are not ImPlot's", "0 W _ZN6ImVec2C2Ev\n0 t _ZL5local", set(), False),
        ("ImPlot in a program of the path", "0 T _ZN6ImPlot10CreateContextEv", set(), True),
        ("TextEditor in a program of the path", "0 T _ZN10TextEditor6RenderEv", {"figure"}, True),
        ("ImPlot, ImPlot3D, ImGradient by figure_implot_ref",
         "0 T _ZN6ImPlot10CreateContextEv\n0 T _ZN8ImPlot3D10CreateContextEv\n0 T _ZN10ImGradient4EditEv",
         {"figure_implot_ref"}, False),
        ("ImGuizmo is not figure_implot_ref's", "0 T _ZN8ImGuizmo10ManipulateEv", {"figure_implot_ref"}, True),
        ("ImPlot by figure_implot3d_ref", "0 T _ZN6ImPlot10CreateContextEv", {"figure_implot3d_ref"}, False),
        ("ImGradient is not figure_implot3d_ref's", "0 T _ZN10ImGradient4EditEv", {"figure_implot3d_ref"}, True),
        ("ImGuizmo by figure_view3d_gizmos_ref", "0 T _ZN8ImGuizmo10ManipulateEv", {"figure_view3d_gizmos_ref"},
         False),
        ("TextEditor by figure_editor_ref", "0 T _ZN10TextEditor6RenderEv", {"figure_editor_ref"}, False),
        ("figure_markdown_ref allows none", "0 T _ZN6ImPlot10CreateContextEv", {"figure_markdown_ref"}, True),
        ("references add up", "0 T _ZN8ImGuizmo10ManipulateEv\n0 T _ZN6ImPlot10CreateContextEv",
         {"figure_implot_ref", "figure_view3d_gizmos_ref"}, False),
    ]
    failed = 0
    for what, syms, uses, expect in cases:
        got = verdict("p", linked(syms, own), uses) is not None
        ok = got == expect
        failed += not ok
        print(f"{'ok' if ok else 'FAIL'}: {what}: expected {'a failure' if expect else 'clean'}, "
              f"got {'a failure' if got else 'clean'}")
    sym_table = {"_ZN6ImPlot10CreateContextEv", "_ZN8ImPlot3D10CreateContextEv", "_ZN8ImGuizmo10ManipulateEv",
                 "_ZN10ImGradient4EditEv", "_ZN10TextEditor6RenderEv"}
    ok = set(own) == sym_table
    failed += not ok
    print(f"{'ok' if ok else 'FAIL'}: the archive's table holds the five libraries' global symbols only")
    uses = {m.lower() for m in USE.findall("use, intrinsic :: iso_c_binding\nuse figure_implot_ref, only : ip_line\n"
                                           "   use figure_editor_ref\n")}
    ok = uses == {"iso_c_binding", "figure_implot_ref", "figure_editor_ref"}
    failed += not ok
    print(f"{'ok' if ok else 'FAIL'}: a source's modules read ({sorted(uses)})")
    every = members(archive + "\nlib/libfigure_native.a:figure_stb_truetype.c.o:0000000000000010 T fig_stbtt_init")
    for what, syms, expect in [
        ("a program of the native layer", "0 T fig_init\n0 T _ZN5ImGui5BeginEv", {"figure_native.cpp.o"}),
        ("Dear ImGui and K1's C files are not native glue", "0 T _ZN5ImGui5BeginEv\n0 T fig_stbtt_init", set()),
        ("weak symbols are nobody's", "0 W _ZN6ImVec2C2Ev", set()),
    ]:
        got = native_linked(syms, every)
        ok = got == expect
        failed += not ok
        print(f"{'ok' if ok else 'FAIL'}: --native, {what}: expected {sorted(expect)}, got {sorted(got)}")
    names = BIND.findall('subroutine s() bind(C, name="fig_init")\nfunction f() bind ( c , name = \'fig_x\' )')
    ok = names == ["fig_init", "fig_x"]
    failed += not ok
    print(f"{'ok' if ok else 'FAIL'}: --native, bound names read ({names})")
    for what, syms, expect in [
        ("--report, Dear ImGui by imgui.cpp.o", "0 T _ZN5ImGui5BeginEv", (True, set())),
        ("--report, Dear ImGui by the generated glue", "0 T figure_ImDrawData_get",
         (True, {"figure_glue_generated.cpp.o"})),
        ("--report, no Dear ImGui in K1's C files", "0 T fig_stbtt_init", (False, set())),
        ("--report, a native member", "0 T fig_init", (False, {"figure_native.cpp.o"})),
    ]:
        table = members(archive + "\nlib/libfigure_native.a:figure_stb_truetype.c.o:0000000000000010 T fig_stbtt_init"
                        "\nlib/libfigure_native.a:figure_glue_generated.cpp.o:0000000000000010 T figure_ImDrawData_get")
        got = program_report(syms, table, {})[:2]
        ok = got == expect
        failed += not ok
        print(f"{'ok' if ok else 'FAIL'}: {what}: expected {expect}, got {got}")
    found = {f: n for f, n in BOUND_PROC.findall(
        "interface\n function igBegin(name) result(r) bind(C, name='igBegin')\n"
        " subroutine fig_x(a, b) &\n   bind(C, name=\"fig_x\")\nend interface")}
    ok = found == {"igBegin": "igBegin", "fig_x": "fig_x"}
    failed += not ok
    print(f"{'ok' if ok else 'FAIL'}: --report, bound names and their Fortran names read ({found})")
    words = code_words("module m\npublic :: ig_a\ninterface\n subroutine ig_b() bind(C, name='ig_b')\n end subroutine\n"
                       "end interface\ncontains\n call ig_c() ! ig_d\nend module")
    ok = "ig_c" in words and not {"ig_a", "ig_b", "ig_d"} & words
    failed += not ok
    print(f"{'ok' if ok else 'FAIL'}: --report, a source's calls read (interfaces, comments, public left out)")
    cat = categorise({"a": {"fa"}, "b": {"fb"}, "c": {"fc"}, "d": {"fd"}, "e": {"fe"}},
                     {"lib": {"fa"}, "path": {"fa", "fb"}, "seam": {"fc", "fb"}, "tests": {"fd", "fc"}})
    ok = cat == {"a": "lib", "b": "path", "c": "seam", "d": "tests", "e": "other"}
    failed += not ok
    print(f"{'ok' if ok else 'FAIL'}: --report, an entry's category is the first that calls it ({cat})")
    print(f"check_fortran_path_symbols --self-test: {'all passed' if not failed else f'{failed} failed'}")
    return 1 if failed else 0


def main(argv: list[str]) -> int:
    """Check the programs named (or found in the directories named)."""
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("targets", nargs="*", help="programs, or directories of programs (default: EXE EXE/examples)")
    ap.add_argument("--exe", default="exe", help="the build directory checked by default (exe; exe-a: the -fortran-a modes)")
    ap.add_argument("--archive", default=str(ARCHIVE), help="the native archive (default: lib/libfigure_native.a)")
    ap.add_argument("--self-test", action="store_true", help="run the decisions on built-in tables, check nothing")
    ap.add_argument("--native", action="store_true", help="report the native/*.cpp members linked (#15 G3)")
    ap.add_argument("--strict", action="store_true", help="with --native: fail when a program of the path links one")
    ap.add_argument("--report", action="store_true", help="report Dear ImGui, native members, bound entries per program")
    args = ap.parse_args(argv)
    if args.self_test:
        return self_test()
    archive = Path(args.archive)
    if not archive.is_file():
        print(f"check_fortran_path_symbols: no archive {archive} (scripts/build_native.sh)", file=sys.stderr)
        return 2
    found = programs(args.targets or [str(ROOT / args.exe), str(ROOT / args.exe / "examples")])
    if args.report:
        if not found:
            print("check_fortran_path_symbols: nothing to check (build a default mode first)", file=sys.stderr)
            return 2
        return report(found, archive)
    if args.native:
        if not found:
            print("check_fortran_path_symbols: nothing to check (build a default mode first)", file=sys.stderr)
            return 2
        return native_report(found, archive, args.strict)
    own = owners(nm(archive))
    if not found or not own:
        print("check_fortran_path_symbols: nothing to check (build a default mode first)", file=sys.stderr)
        return 2
    sources = program_uses()
    problems: list[str] = []
    exempt = 0
    for p in found:
        uses = sources.get(p.name.lower(), set())
        libs = linked(nm(p), own)
        message = verdict(p.name, libs, uses)
        if message:
            problems.append(message)
        elif libs:
            exempt += 1
    for m in problems:
        print(f"check_fortran_path_symbols: {m}", file=sys.stderr)
    if not problems:
        print(f"check_fortran_path_symbols: {len(found)} programs, {len(found) - exempt} link none of ImPlot, "
              f"ImPlot3D, ImGuizmo, ImGradient, TextEditor; {exempt} side-by-side tests link their references' only")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
