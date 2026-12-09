#!/usr/bin/env python3
"""FIGURE's feature icons, drawn with the brush of the 'seal' mark (marks.py): sumi strokes, one vermilion accent.

One icon per feature card of the home page (docs/index.md), in the 64 x 64 field of the logo: the strokes in ink
(light pages) or in washi (dark pages), the accent in the seal's vermilion (lifted on dark pages, as the logo's).
Deterministic: the brush has no randomness, the worn seals use fixed seeds, so the same run writes the same bytes.
Writes, in docs/public/icons: <name>.svg (light) and <name>-dark.svg (dark) for each icon.

Usage: python3 docs/brand/icons.py [output directory, default docs/public/icons]
"""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from marks import (
    INK,
    PAPER,
    SHU,
    SHU_DARK,
    bezier,
    outline,
    profile,
    resample,
    worn_rect,
)  # noqa: E402

OUT = (
    pathlib.Path(sys.argv[1])
    if len(sys.argv) > 1
    else pathlib.Path(__file__).resolve().parent.parent / "public" / "icons"
)


# ---------------------------------------------------------------------------------------------------------- strokes
def line(a, b, w, bow=0.0, n=50, **kw):
    """A straight stroke from a to b, bowed by `bow` (a fraction of its length) to the right of its direction."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    nx, ny = -dy * bow, dx * bow
    c1 = (a[0] + dx / 3 + nx, a[1] + dy / 3 + ny)
    c2 = (a[0] + 2 * dx / 3 + nx, a[1] + 2 * dy / 3 + ny)
    return outline(resample(bezier(a, c1, c2, b), n), profile(w, **kw))


def arc(cx, cy, rx, ry, a0, a1, n=120):
    """Points of an elliptic arc from angle a0 to a1 (degrees, y down: positive angles turn clockwise)."""
    return [
        (
            cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
            cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n)),
        )
        for i in range(n + 1)
    ]


def brush(pts, w, n=90, **kw):
    return outline(resample(pts, n), profile(w, **kw))


def swell(pts, w, n=90, floor=0.25):
    """A stroke that lands thin, swells in its middle and lifts thin (a crescent, a meridian)."""
    return outline(
        resample(pts, n),
        lambda t: w * (floor + (1 - floor) * math.sin(math.pi * t) ** 0.9),
        lean=0.0,
    )


def seal(x, y, w, h, seed=11):
    """A small vermilion seal: a worn stone rectangle."""
    return worn_rect(x, y, w, h, 0.18, min(w, h) * 0.12, random.Random(seed), m=3)


def frame(x0, y0, x1, y1, w=3.2):
    """A window drawn as the logo writes 口: the left side, the top folding into the right side, the floor."""
    left = line((x0, y0 + 1.0), (x0 - 0.3, y1), w, bow=0.01, dry=0.8)
    top = line((x0 - 1.5, y0), (x1, y0 - 1.0), w * 1.25, bow=-0.01, dry=0.6)
    right = line((x1, y0 - 1.0), (x1 + 0.3, y1), w * 0.95, bow=-0.01, dry=0.5)
    floor = line(
        (x0 - 0.6, y1 + 0.3), (x1 + 0.4, y1 - 0.4), w, bow=0.005, dry=0.3, exit_from=0.4
    )
    return [left, top, right, floor]


# ---------------------------------------------------------------------------------------------------------- the icons
def immediate():
    """Immediate mode: an ensō, the loop run every frame, with the frame's seal at its centre."""
    ring = arc(32, 32, 21, 21, -110, 215)
    ink = [
        outline(
            resample(ring, 140),
            profile(4.6, dry=0.25, press=0.3, breath=0.12, exit_from=0.6),
        )
    ]
    return ink, [seal(27.5, 27.5, 9, 9, seed=3)]


def variables():
    """No handles, no callbacks: a slider whose knob is the program's variable."""
    track = line((8, 36), (56, 34.5), 3.6, bow=0.01, dry=0.4, exit_from=0.6)
    return [track], [seal(31, 24, 9, 22, seed=5)]


def arrays():
    """Plots of Fortran arrays: axes, a curve through the samples, the samples in vermilion."""
    axis_y = line((11, 9), (11.5, 54), 3.4, bow=0.005, dry=0.7)
    axis_x = line((9, 53.5), (57, 52), 3.4, bow=0.005, dry=0.3, exit_from=0.5)
    path = bezier((17, 47), (24, 4), (40, 60), (54, 12), 80)
    curve = brush(path, 2.6, dry=0.35, exit_from=0.55)
    samples = [
        seal(path[i][0] - 3.0, path[i][1] - 3.0, 6, 6, seed=7 + k)
        for k, i in enumerate((10, 34, 58, 78))
    ]
    return [axis_y, axis_x, curve], samples


def lazy():
    """Lazy redraw: a crescent moon, the loop asleep, and one vermilion star."""
    outer = swell(arc(30, 34, 21, 21, -60, 160), 8.5, floor=0.12)
    return [outer], [seal(43, 12, 7, 7, seed=13)]


def browser():
    """In a web browser: a globe, its equator in vermilion."""
    ring = arc(32, 32, 22, 22, -100, 250)
    ink = [
        outline(
            resample(ring, 140),
            profile(3.4, dry=0.4, press=0.25, breath=0.08, exit_from=0.7),
        )
    ]
    ink.append(swell(arc(32, 32, 9, 22, -90, 90), 3.2, floor=0.35))
    ink.append(swell(arc(32, 32, 9, 22, 90, 270), 3.2, floor=0.35))
    equator = line((10.5, 32.5), (53.5, 31.5), 3.6, bow=0.01, dry=0.4, exit_from=0.6)
    return ink, [equator]


def forms():
    """Forms, menus and dialogs: three fields, the chosen one marked by a vermilion box."""
    ink = [
        line((24, y), (56, y - 0.8), 3.4, bow=0.008, dry=0.35, exit_from=0.55)
        for y in (16, 32, 48)
    ]
    ink += [seal(8, 43, 8, 8, seed=17)]
    ink += [seal(8, 11, 8, 8, seed=19)]
    return ink, [seal(7.5, 26.5, 9, 9, seed=23)]


def docking():
    """Docking and styles: a window split in two panes, the docked one in vermilion."""
    ink = frame(9, 12, 55, 52)
    ink.append(line((31, 13), (30.5, 51), 2.8, bow=0.005, dry=0.6))
    return ink, [seal(13, 16.5, 14, 31.5, seed=29)]


def built():
    """Built with it: a hammer, its handle in ink and its head in vermilion."""
    handle = line((15, 55), (40, 22), 4.4, bow=0.01, dry=0.5, exit_from=0.7)
    head = line(
        (27, 15), (51, 32), 9.0, bow=0.0, dry=0.9, press=0.1, breath=0.04, exit_from=0.9
    )
    return [handle], [head]


def tests():
    """Headless tests: a check box ticked in vermilion, the test passed."""
    ink = frame(9, 22, 41, 54, w=3.0)
    tick = brush(
        [(16, 35), (20, 39.5), (27, 47)]
        + [(27 + 3 * i, 47 - 4.0 * i) for i in range(1, 10)],
        5.0,
        dry=0.3,
        press=0.35,
        breath=0.1,
        exit_from=0.5,
    )
    return ink, [tick]


def build():
    """FoBiS and fpm: the two layers of the build, the native layer under the Fortran library in vermilion."""
    ink = [
        line((9, 50), (55, 48.5), 6.4, bow=0.008, dry=0.45, exit_from=0.6),
        line((11, 37), (53, 35.5), 6.4, bow=0.008, dry=0.45, exit_from=0.6),
    ]
    return ink, [line((13, 22), (51, 20.5), 6.8, bow=0.008, dry=0.45, exit_from=0.6)]


ICONS = {  # file name: (drawing, label), in the order of the feature cards
    "immediate": (immediate, "Immediate mode: an enso, the loop run every frame"),
    "variables": (
        variables,
        "No handles: a slider whose knob is the program's variable",
    ),
    "arrays": (arrays, "Plots of Fortran arrays: a curve through its samples"),
    "lazy": (lazy, "Lazy redraw: a crescent moon"),
    "browser": (browser, "In a web browser: a globe"),
    "forms": (forms, "Forms, menus and dialogs: three fields, one chosen"),
    "docking": (docking, "Docking: a window split in two panes"),
    "built": (built, "Built with it: a hammer"),
    "tests": (tests, "Headless tests: a check box ticked"),
    "build": (build, "FoBiS and fpm: the two layers of the build"),
}


def svg(ink_paths, shu_paths, ink, shu, label):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64" role="img" '
        f'aria-label="{label}">'
        f'<g fill="{ink}">{"".join(f'<path d="{d}"/>' for d in ink_paths)}</g>'
        f'<g fill="{shu}">{"".join(f'<path d="{d}"/>' for d in shu_paths)}</g>'
        f"</svg>\n"
    )


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (draw, label) in ICONS.items():
        ink_paths, shu_paths = draw()
        (OUT / f"{name}.svg").write_text(svg(ink_paths, shu_paths, INK, SHU, label))
        (OUT / f"{name}-dark.svg").write_text(
            svg(ink_paths, shu_paths, PAPER, SHU_DARK, label)
        )


if __name__ == "__main__":
    main()
