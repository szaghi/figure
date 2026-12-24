"""Draw foresight's gallery with FIGURE and score each page against foresight's own SVG (szaghi/figure#17 1.4).

Each script of foresight's gallery (``cb_*.gp`` in its cookbook's sources, src/third_party/foresight/docs/examples/src,
run among its data files, docs/examples/files) is run by ``figure_test_foresight_corpus --corpus``, a process a script
(``-j`` at once, each at most a minute: a script it does not finish is not drawn, its reason the timeout): foresight's
interpreter runs it, FIGURE draws its figure headless in a ``foresight_view`` (the CPU renderer) and saves the page,
and foresight saves the same figure as SVG. This script rasterizes each SVG with a headless Chrome at the page's size
on white and scores the pair with foresight's layout score (its scripts/fidelity/score.py): the mean absolute
difference of the two pages as 120 x 80 grayscale images blurred by 2 pixels, 0 identical, 1 opposite. A coarse layout
measure: where the ink is (a moved axis, a missing key, a wrong range weigh a lot; line widths, glyph shapes and
anti-aliasing little). foresight against gnuplot 6.0 on its own corpus: median 0.0106, largest 0.1586.

The gate (#17 1.4): the median at most 0.005 and no page above 0.02; every page above 0.01 is listed. Exit status 1
when the gate fails or a script that foresight runs does not draw.

    python3 scripts/foresight_corpus.py [--program EXE] [--work DIR] [-j N] [--pairs NAME ...]
                                        [--record-goldens]

``--program``: the corpus program (default exe/figure_test_foresight_corpus, a tests mode's build). ``--work``: the
run directory (default build/foresight-corpus, made afresh). ``--pairs``: write each named page's two pictures side by
side, FIGURE's left, as docs/public/media/foresight_pair_<name>.png (the guide's figures). ``--record-goldens``: copy
the pages of the suite's scripts (src/tests/data/foresight/*.gp) as their goldens, <name>.golden.png, when missing (a
golden is never overwritten: delete it first, in a commit that does not change the code that draws it). Chrome is
$FORESIGHT_CHROME, else Playwright's headless shell under ~/.cache/ms-playwright.
"""

from __future__ import annotations

import argparse
import glob
import os
import shutil
import statistics
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter, ImageStat

ROOT = Path(__file__).resolve().parent.parent
GALLERY = ROOT / "src" / "third_party" / "foresight" / "docs" / "examples"
SUITE = ROOT / "src" / "tests" / "data" / "foresight"
MEDIA = ROOT / "docs" / "public" / "media"
MEDIAN_MAX = 0.005
WORST_MAX = 0.02
LIST_ABOVE = 0.01
TIMEOUT = 60  # seconds a script may take (each is drawn by a process of its own)


def chrome() -> str:
    """Path of a headless Chrome (foresight's score.py's search)."""
    exe = os.environ.get("FORESIGHT_CHROME")
    if exe:
        return exe
    for d in sorted(glob.glob(os.path.expanduser("~/.cache/ms-playwright/chromium_headless_shell-*/*/")), reverse=True):
        for name in ("chrome-headless-shell", "headless_shell"):
            if os.path.exists(d + name):
                return d + name
    sys.exit("foresight_corpus: no headless Chrome: set FORESIGHT_CHROME or run `npx playwright install chromium`")


def rasterize(exe: str, svg: Path, width: int, height: int) -> Path:
    """The SVG page as a PNG of its size, on white."""
    out = svg.with_suffix(".png")
    html = svg.with_suffix(".wrap.html")
    html.write_text(
        f'<html><body style="margin:0;background:#fff"><img src="{svg.name}" width="{width}" height="{height}">'
        "</body></html>"
    )
    subprocess.run(
        [exe, "--no-sandbox", "--disable-gpu", "--hide-scrollbars", f"--screenshot={out}",
         f"--window-size={width},{height}", html.as_uri()],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120, check=False,
    )
    return out


def small(path: Path) -> Image.Image:
    """The page as a blurred 120 x 80 grayscale image (score.py's)."""
    image = Image.open(path).convert("RGBA")
    white = Image.new("RGBA", image.size, (255, 255, 255, 255))
    return Image.alpha_composite(white, image).convert("L").filter(ImageFilter.GaussianBlur(2)).resize((120, 80))


def score(a: Path, b: Path) -> float:
    """foresight's layout score of two pages."""
    return ImageStat.Stat(ImageChops.difference(small(a), small(b))).mean[0] / 255


def pair(work: Path, name: str) -> None:
    """The page's two pictures side by side, FIGURE's left, for the guide."""
    a = Image.open(work / f"{name}.figure.png").convert("RGB")
    b = Image.open(work / f"{name}.foresight.png").convert("RGB")
    gap = 16
    out = Image.new("RGB", (a.width + gap + b.width, max(a.height, b.height)), (255, 255, 255))
    out.paste(a, (0, 0))
    out.paste(b, (a.width + gap, 0))
    MEDIA.mkdir(parents=True, exist_ok=True)
    out.save(MEDIA / f"foresight_pair_{name}.png", optimize=True)


def main() -> int:
    """Run the corpus, score it, report the gate."""
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--program", default=str(ROOT / "exe" / "figure_test_foresight_corpus"))
    p.add_argument("--work", default=str(ROOT / "build" / "foresight-corpus"))
    p.add_argument("-j", type=int, default=os.cpu_count() or 1)
    p.add_argument("--pairs", nargs="*", default=[])
    p.add_argument("--record-goldens", action="store_true")
    args = p.parse_args()
    program = Path(args.program).resolve()
    work = Path(args.work).resolve()
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    for f in (GALLERY / "files").iterdir():
        if f.is_file():
            shutil.copy(f, work)
    scripts = sorted(f.name for f in (GALLERY / "src").glob("cb_*.gp"))
    for name in scripts:
        shutil.copy(GALLERY / "src" / name, work)
    # the solver's logs once, then a process a script, each at most TIMEOUT seconds (a script the interpreter does not
    # finish, nvfortran's -mp build: not drawn, its reason the timeout)
    subprocess.run([str(program), "--logs"], cwd=work, capture_output=True, text=True, check=False)

    def one(name: str) -> tuple[str, int]:
        lst = work / f"{name}.list"
        lst.write_text(name + "\n")
        try:
            r = subprocess.run([str(program), "--corpus", lst.name], cwd=work, capture_output=True, text=True,
                               timeout=TIMEOUT, check=False)
        except subprocess.TimeoutExpired:
            return (f"page {name[:-3]} 0 0 failed timeout after {TIMEOUT} s\n", 0)
        return (r.stdout + r.stderr, r.returncode)

    with ThreadPoolExecutor(max_workers=args.j) as pool:
        runs = list(pool.map(one, scripts))
    out = "".join(o for o, _ in runs)
    (work / "corpus.log").write_text(out)
    pages: list[tuple[str, int, int]] = []
    layouts: list[tuple[float, str]] = []
    failed: list[str] = []
    for line in out.splitlines():
        parts = line.split(maxsplit=4)
        if len(parts) < 5 or parts[0] != "page":
            continue
        if parts[4].startswith("ok"):
            pages.append((parts[1], int(parts[2]), int(parts[3])))
            ms = parts[4].split()
            if len(ms) > 1:
                layouts.append((float(ms[1]), parts[1]))
        else:
            failed.append(f"{parts[1]}: {parts[4]}")
    status = max((rc for _, rc in runs), default=0)
    if status != 0:
        print(f"foresight_corpus: a corpus program ended with status {status} (see {work}/corpus.log)")
    exe = chrome()
    with ThreadPoolExecutor(max_workers=args.j) as pool:
        list(pool.map(lambda t: rasterize(exe, work / f"{t[0]}.foresight.svg", t[1], t[2]), pages))
    scores = sorted(((score(work / f"{n}.figure.png", work / f"{n}.foresight.png"), n) for n, _, _ in pages),
                    reverse=True)
    (work / "scores.txt").write_text("".join(f"{s:.4f} {n}\n" for s, n in scores))
    values = [s for s, _ in scores]
    median = statistics.median(values) if values else 1.0
    worst = values[0] if values else 1.0
    p90 = sorted(values)[int(0.9 * (len(values) - 1))] if values else 1.0
    print(f"foresight_corpus: {len(values)} pages scored, {len(failed)} not drawn; median {median:.4f}, "
          f"90th percentile {p90:.4f}, largest {worst:.4f} (gate: median <= {MEDIAN_MAX}, largest <= {WORST_MAX})")
    for s, n in scores:
        if s > LIST_ABOVE:
            print(f"  {s:.4f} {n}")
    for f in failed:
        print(f"  not drawn: {f}")
    layouts.sort(reverse=True)
    (work / "layouts.txt").write_text("".join(f"{t:.3f} {n}\n" for t, n in layouts))
    if layouts:
        print("  slowest layouts [ms]: " + ", ".join(f"{n} {t:.1f}" for t, n in layouts[:5]))
    for name in args.pairs:
        pair(work, name)
    if args.record_goldens:
        for gp in sorted(SUITE.glob("*.gp")):
            golden = SUITE / f"{gp.stem}.golden.png"
            page = work / f"{gp.stem}.figure.png"
            if golden.exists():
                print(f"  golden kept: {golden.relative_to(ROOT)}")
            elif page.exists():
                shutil.copy(page, golden)
                print(f"  golden recorded: {golden.relative_to(ROOT)}")
    ok = values and median <= MEDIAN_MAX and worst <= WORST_MAX and not failed and status == 0
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
