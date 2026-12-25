"""Check that a plot saved for a paper is the plot on screen: every P2 plot scene saved as SVG (szaghi/figure#17 G3).

For each scene, ``figure_bench_scenes SCENE --save WORK`` draws the scene's plot headless, saves it with
``app%save_plot`` as first shown and zoomed on its middle (a tenth of x, the middle 60 % of y), takes the plot's picture
with ``app%save_image``, and writes WORK/SCENE.txt: per save the level, the SVG, the PNG, the plot's limits on the frame
the plot was copied on, the data's points (all, and those inside the limits) and the time of the frame that copied the
plot and wrote the file (reported). This script reads each SVG back:

- **ranges**: the first panel's ``data-x`` and ``data-y`` (foresight writes them with 15 significant digits) equal the
  limits of the plot on screen, within 1e-12 relative (gate);
- **points**: no decimation. A line keeps every point inside the limits: its polylines' vertices are those points plus
  at most two clip points per polyline (foresight clips at the plot's border as gnuplot does); a scatter has a marker
  per point inside the limits, exactly; a heatmap's or a field image's picture has a pixel per cell (gate);
- **layout score**: the SVG rasterized by headless Chrome at the plot's size, against the plot's picture on screen,
  scored as foresight's corpus (120 x 80 grayscale, blur 2, mean absolute difference): reported, not gated (two
  engines, two layouts).

Scenes of 10^8 points (line1e8, line1e8c) are not run by default: their SVGs would be 1.8 GB each; device1e8's data
are in device memory (``ip_line_device``), not copied. ``--scenes`` names others.

Usage: python3 scripts/check_saved_plots.py [--program exe/figure_bench_scenes] [--work build/saved-plots]
                                            [--scenes a,b] [--no-score]
Exit status 1 when a range or a point count fails.
"""

from __future__ import annotations

import argparse
import base64
import re
import struct
import subprocess
import sys
from pathlib import Path

SCENES = ["line100", "line1e4", "line1e5", "line1e6", "line1e7", "scatter1e6", "heatmap256", "heatmap512",
          "heatmap1024", "heatmap4096", "field512", "field1024", "field4096"]
RTOL = 1e-12
AXES = re.compile(r'<g class="fs-axes"[^>]*?data-x="([^"]+)"[^>]*?data-y="([^"]+)"')
SERIES = re.compile(r'<g class="fs-series" data-series="(\d+)">(.*?)</g>', re.S)
POINTS = re.compile(r'points="([^"]*)"')
MARKS = re.compile(r'<path class="fs-pts"[^>]*? d="([^"]*)"')
IMAGE = re.compile(r'xlink:href="data:image/png;base64,([A-Za-z0-9+/=]{24,})')


def rel(a: float, b: float) -> float:
    """Relative difference of two values (0 when equal)."""
    if a == b:
        return 0.0
    return abs(a - b) / max(abs(a), abs(b), 1e-300)


def png_size(b64: str) -> tuple[int, int]:
    """Width and height of a base64 PNG (its IHDR)."""
    head = base64.b64decode(b64[:32] + "=" * (-len(b64[:32]) % 4))
    return struct.unpack(">II", head[16:24])


def check_svg(svg: Path, lim: list[float], points: int, inside: int, kind: str) -> list[str]:
    """The failures of one saved SVG (none: it passes)."""
    text = svg.read_text()
    fails = []
    m = AXES.search(text)
    if not m:
        return [f"{svg.name}: no panel with data-x/data-y"]
    x = [float(v) for v in m.group(1).split()]
    y = [float(v) for v in m.group(2).split()]
    for name, got, want in (("x min", x[0], lim[0]), ("x max", x[1], lim[1]), ("y min", y[0], lim[2]),
                            ("y max", y[1], lim[3])):
        if rel(got, want) > RTOL:
            fails.append(f"{svg.name}: {name} {got!r} on paper, {want!r} on screen (relative {rel(got, want):.2e})")
    if kind == "line":
        series = [g for g in SERIES.finditer(text) if g.group(1) == "1"]
        lines = [p.group(1).split() for g in series for p in POINTS.finditer(g.group(2))]
        vertices = sum(len(v) for v in lines)
        if not inside <= vertices <= inside + 2 * len(lines):
            fails.append(f"{svg.name}: {vertices} vertices in {len(lines)} polylines for {inside} points inside")
    elif kind == "scatter":
        marks = sum(d.count("M") for d in MARKS.findall(text))
        if marks != inside:
            fails.append(f"{svg.name}: {marks} markers for {inside} points inside")
    else:
        img = IMAGE.search(text)
        if not img:
            fails.append(f"{svg.name}: no image")
        else:
            w, h = png_size(img.group(1))
            if w * h != points:
                fails.append(f"{svg.name}: a {w} x {h} picture for {points} cells")
    return fails


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--program", default="exe/figure_bench_scenes")
    ap.add_argument("--work", default="build/saved-plots")
    ap.add_argument("--scenes", default=",".join(SCENES))
    ap.add_argument("--no-score", action="store_true", help="no layout score (no Chrome)")
    args = ap.parse_args()
    work = Path(args.work).resolve()
    work.mkdir(parents=True, exist_ok=True)
    exe = None
    if not args.no_score:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import foresight_corpus as fc  # noqa: PLC0415 (Chrome and PIL only when scoring)
        exe = fc.chrome()
    failed = 0
    for scene in args.scenes.split(","):
        run = subprocess.run([args.program, scene, "--save", str(work)], capture_output=True, text=True, check=False)
        if run.returncode != 0:
            print(f"{scene}: FAILED to save (exit {run.returncode}): {run.stderr.strip()[-300:]}")
            failed += 1
            continue
        kind = "scatter" if scene.startswith("scatter") else "line" if scene.startswith("line") else "field"
        for row in (work / f"{scene}.txt").read_text().splitlines():
            level, svg, png, *rest = row.split()
            lim = [float(v) for v in rest[:4]]
            points, inside, ms = int(rest[4]), int(rest[5]), float(rest[6])
            fails = check_svg(Path(svg) if Path(svg).is_absolute() else Path.cwd() / svg, lim, points, inside, kind)
            note = ""
            if exe is not None:
                from PIL import Image  # noqa: PLC0415

                pic = Path(png) if Path(png).is_absolute() else Path.cwd() / png
                w, h = Image.open(pic).size
                paper = work / "paper" / Path(svg).name  # a copy: rasterize writes NAME.png beside its SVG
                paper.parent.mkdir(exist_ok=True)
                paper.write_bytes(Path(svg).resolve().read_bytes())
                shot = fc.rasterize(exe, paper, w, h)
                note = f", layout score {fc.score(shot, pic):.4f}"
            status = "ok" if not fails else "FAIL"
            print(f"{scene} {level}: {status} ({points} points, {inside} inside, the copy and save {ms:.1f} ms{note})")
            for f in fails:
                print(f"   {f}")
            failed += bool(fails)
    print(f"check_saved_plots: {'all saves ok' if failed == 0 else f'{failed} failure(s)'}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
