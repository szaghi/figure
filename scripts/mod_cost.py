#!/usr/bin/env python3
"""What each module costs a compilation with nvfortran, and how long clean builds take (szaghi/figure#18).

nvfortran spends most of a compilation that uses FIGURE reading module files: a module's `.mod` lists every module its
module uses, the private ones included (`use figure_os_sdl private`), and the compiler reads them all, recursively. The
time follows the volume read, about 25 ms per MB on the WSL box. This script measures that volume, the time of a `use`,
and the time of whole clean builds.

Usage:
  mod_cost.py --mods DIR [--top N] [--module M ...]   the table of the .mod files in DIR (nvfortran's): per module its
                                                      size, the files and MB a `use` of it reads (its closure, itself
                                                      included), its fan-in (the .mod files that list it) and its
                                                      weight (size x fan-in), heaviest first
  mod_cost.py --check --mods DIR [--threshold MB] [--exempt FILE]
                                                      fail on a library module file over the limit (1 MB) that
                                                      FILE (scripts/mod_cost_exempt.txt) does not list
  mod_cost.py --rank --mods DIR [--kept K] [--ms-per-mb X]
                                                      the modules ranked by projected saving if split: size x (1 - K)
                                                      x fan-in x X ms; K is the fraction of a .mod a split keeps,
                                                      measured on the pilots (default 0.1), X the time per MB read
                                                      (default 25). A lower bound: the closure a split also removes
                                                      from the modules' users is not counted
  mod_cost.py --use M --mods DIR [--repeat N]         compile a one-line `use M` with nvfortran against DIR, the median
                                                      of N (default 3) wall times
  mod_cost.py --build MODE [--repeat N] [--root DIR]  clean FoBiS builds of MODE in DIR (default: the repository; use a
                                                      scratch copy: its exe/ is removed before each build), the median
                                                      of N (default 3) wall times, with the CPU time of the compilers
  mod_cost.py --fpm COMPILER [--flag F] [--repeat N] [--root DIR]
                                                      clean `scripts/fpm.sh build --tests` (build/ removed first)

--json prints the results as JSON instead of a table.
"""

from __future__ import annotations

import argparse
import json
import re
import resource
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def read_uses(path: Path) -> list[str]:
    """The modules an nvfortran .mod lists in its `use NAME private|public` lines (they come first in the file)."""
    uses: list[str] = []
    with path.open(errors="replace") as handle:
        for line in handle:
            if line.startswith("use "):
                parts = line.split()
                if len(parts) >= 2:  # noqa: PLR2004
                    uses.append(parts[1].lower())
            elif uses and not line.startswith("use "):
                break
    return uses


def load_mods(directory: Path) -> dict[str, tuple[int, list[str]]]:
    """Module name -> (.mod size in bytes, the modules it lists)."""
    mods: dict[str, tuple[int, list[str]]] = {}
    for path in sorted(directory.glob("*.mod")):
        mods[path.stem.lower()] = (path.stat().st_size, read_uses(path))
    return mods


def closure(name: str, mods: dict[str, tuple[int, list[str]]]) -> set[str]:
    """The .mod files a `use name` reads: name and, recursively, every module listed (those present in the directory;
    intrinsic modules and those of other directories are not counted)."""
    seen: set[str] = set()
    stack = [name]
    while stack:
        current = stack.pop()
        if current in seen or current not in mods:
            continue
        seen.add(current)
        stack.extend(mods[current][1])
    return seen


def table(mods: dict[str, tuple[int, list[str]]]) -> list[dict[str, object]]:
    """One row per module: size, closure files and bytes, fan-in, weight."""
    fanin = dict.fromkeys(mods, 0)
    for _, (_, uses) in mods.items():
        for used in set(uses):
            if used in fanin:
                fanin[used] += 1
    rows = []
    for name, (size, _) in mods.items():
        reach = closure(name, mods)
        rows.append({
            "module": name,
            "size": size,
            "closure_files": len(reach),
            "closure_bytes": sum(mods[m][0] for m in reach),
            "fanin": fanin[name],
            "weight": size * fanin[name],
        })
    rows.sort(key=lambda row: int(row["weight"]), reverse=True)  # type: ignore[call-overload]
    return rows


def median_time(command: list[str], cwd: Path, repeat: int, before: list[str] | None = None) -> dict[str, object]:
    """Run command `repeat` times in cwd (after removing the paths in `before`), the median wall time and the median
    CPU time of the children (user + system)."""
    walls: list[float] = []
    cpus: list[float] = []
    for _ in range(repeat):
        for path in before or []:
            shutil.rmtree(cwd / path, ignore_errors=True)
        usage0 = resource.getrusage(resource.RUSAGE_CHILDREN)
        start = time.monotonic()
        result = subprocess.run(command, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                check=False)
        wall = time.monotonic() - start
        usage1 = resource.getrusage(resource.RUSAGE_CHILDREN)
        if result.returncode != 0:
            sys.stderr.write(result.stdout[-4000:])
            raise SystemExit(f"mod_cost: {' '.join(command)} failed ({result.returncode})")
        walls.append(wall)
        cpus.append((usage1.ru_utime - usage0.ru_utime) + (usage1.ru_stime - usage0.ru_stime))
    return {"command": " ".join(command), "walls": [round(w, 1) for w in walls],
            "wall": round(statistics.median(walls), 1), "cpu": round(statistics.median(cpus), 1)}


def use_time(module: str, mod_dir: Path, repeat: int) -> dict[str, object]:
    """The median time nvfortran takes to compile `program t; use module; end program t` against mod_dir."""
    with tempfile.TemporaryDirectory() as scratch:
        work = Path(scratch)
        (work / "t.F90").write_text(f"program t\nuse {module}\nend program t\n")
        command = ["nvfortran", "-c", "-Mfree", "-module", str(work), "-I", str(mod_dir.resolve()), "t.F90",
                   "-o", "t.o"]
        result = median_time(command, work, repeat)
    result["module"] = module
    return result


def check(mods: dict[str, tuple[int, list[str]]], threshold: float, exempt_file: Path) -> int:
    """The layout kept (#18 2.5): every FIGURE module whose .mod is over `threshold` MB is either split (its procedures in
    a submodule, its .mod light) or listed in `exempt_file` with the reason it is not. Exit 1 on a module over the
    limit and not listed; exempt modules now under the limit are reported, so the list can shrink."""
    exempt: set[str] = set()
    if exempt_file.exists():
        for line in exempt_file.read_text().splitlines():
            name = line.split("#", 1)[0].strip().lower()
            if name:
                exempt.add(name)
    limit = threshold * 1024 * 1024
    library = set()  # the modules of src/lib (test modules are not the library's layout)
    for source in (ROOT / "src" / "lib").rglob("*.[Ff]90"):
        for match in re.finditer(r"(?im)^\s*module\s+(\w+)\s*$", source.read_text(errors="replace")):
            library.add(match.group(1).lower())
    heavy = sorted(n for n, (size, _) in mods.items() if n in library and size > limit)
    over = [n for n in heavy if n not in exempt]
    stale = sorted(n for n in exempt if n in mods and mods[n][0] <= limit)
    for name in over:
        print(f"mod_cost: {name}.mod is {mods[name][0] / 1048576:.2f} MB, over {threshold} MB: put its procedures in a "
              f"submodule (docs/guide/contributing.md) or list it in {exempt_file.name} with the reason")
    for name in stale:
        print(f"mod_cost: {name} is exempt but its .mod is {mods[name][0] / 1048576:.2f} MB: drop it from {exempt_file.name}")
    print(f"mod_cost: {len(heavy)} FIGURE module files over {threshold} MB, {len(heavy) - len(over)} exempt, "
          f"{len(over)} not")
    return 1 if over else 0


def main() -> int:
    """Parse the options, run the measure asked for."""
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--mods", type=Path, help="a directory of nvfortran .mod files")
    parser.add_argument("--module", nargs="*", default=[], help="rows of these modules only")
    parser.add_argument("--top", type=int, default=20, help="rows shown (default 20)")
    parser.add_argument("--rank", action="store_true", help="rank by projected saving")
    parser.add_argument("--kept", type=float, default=0.1, help="fraction of a .mod a split keeps (default 0.1)")
    parser.add_argument("--ms-per-mb", type=float, default=25.0, help="milliseconds per MB read (default 25)")
    parser.add_argument("--use", help="time a one-line use of this module")
    parser.add_argument("--build", help="time clean FoBiS builds of this mode")
    parser.add_argument("--fpm", help="time clean fpm builds (tests included) with this compiler")
    parser.add_argument("--flag", default="", help="fpm's --flag")
    parser.add_argument("--fpm-arg", action="append", default=[], help="another fpm argument (repeatable)")
    parser.add_argument("--repeat", type=int, default=3, help="repetitions (default 3)")
    parser.add_argument("--root", type=Path, default=ROOT, help="the tree to build (default: the repository)")
    parser.add_argument("--json", action="store_true", help="JSON output")
    parser.add_argument("--check", action="store_true",
                        help="fail on a figure_* module file over --threshold MB that --exempt does not list")
    parser.add_argument("--threshold", type=float, default=1.0, help="--check's limit [MB] (default 1.0)")
    parser.add_argument("--exempt", type=Path, default=ROOT / "scripts" / "mod_cost_exempt.txt",
                        help="--check's exempt modules, one per line, `#` comments (default scripts/mod_cost_exempt.txt)")
    args = parser.parse_args()

    if args.build:
        result = median_time(["fobis", "build", "--mode", args.build], args.root, args.repeat, before=["exe"])
        result["mode"] = args.build
        print(json.dumps(result) if args.json else
              f"{args.build}: wall {result['wall']} s (runs {result['walls']}), CPU {result['cpu']} s")
        return 0
    if args.fpm:
        command = [str(args.root / "scripts" / "fpm.sh"), "build", "--tests", "--compiler", args.fpm]
        if args.flag:
            command += ["--flag", args.flag]
        command += args.fpm_arg
        result = median_time(command, args.root, args.repeat, before=["build"])
        result["compiler"] = args.fpm
        print(json.dumps(result) if args.json else
              f"fpm {args.fpm}: wall {result['wall']} s (runs {result['walls']}), CPU {result['cpu']} s")
        return 0
    if not args.mods:
        parser.error("--mods DIR is needed")
    if args.use:
        result = use_time(args.use.lower(), args.mods, args.repeat)
        print(json.dumps(result) if args.json else
              f"use {args.use}: {result['wall']} s (runs {result['walls']})")
        return 0

    mods = load_mods(args.mods)
    if args.check:
        return check(mods, args.threshold, args.exempt)
    rows = table(mods)
    if args.module:
        wanted = {m.lower() for m in args.module}
        rows = [row for row in rows if row["module"] in wanted]
    if args.rank:
        for row in rows:
            saved = int(row["size"]) * (1.0 - args.kept) * int(row["fanin"])
            row["saving_s"] = round(saved / 1e6 * args.ms_per_mb / 1e3, 1)
        rows.sort(key=lambda row: float(row["saving_s"]), reverse=True)  # type: ignore[arg-type]
    shown = rows if args.module else rows[: args.top]
    if args.json:
        print(json.dumps(shown, indent=1))
        return 0
    total = sum(size for size, _ in mods.values())
    print(f"{len(mods)} .mod files, {total / 1e6:.0f} MB")
    header = f"{'module':44s} {'MB':>6s} {'files':>6s} {'read MB':>8s} {'fan-in':>6s} {'weight':>8s}"
    if args.rank:
        header += f" {'saving s':>9s}"
    print(header)
    for row in shown:
        line = (f"{row['module']:44s} {int(row['size']) / 1e6:6.2f} {row['closure_files']:6d} "
                f"{int(row['closure_bytes']) / 1e6:8.1f} {row['fanin']:6d} {int(row['weight']) / 1e6:8.1f}")
        if args.rank:
            line += f" {row['saving_s']:9.1f}"
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
