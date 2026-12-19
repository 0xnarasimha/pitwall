#!/usr/bin/env python3
"""Generate Interlagos track.svg and markings.svg from centerline.json.

Deterministic, standard library only.  The stored normal points to the
outside of this CCW (screen-coordinate) lap; the infield is the negative
normal side.  Half-width eases down in the tightest bends so the inner
boundary never folds.
"""

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "circuits" / "interlagos"
VIEWBOX = "-400 -470 1320 970"
TURNS = (149, 197, 285, 656, 746, 949, 1009, 1099, 1165, 1303, 1398, 1533, 1604, 1720, 1899)
SECTORS = (591, 1478)


def load_points():
    data = json.loads((ASSETS / "centerline.json").read_text())
    points = data["points"]
    if data.get("version") != 1 or len(points) != 2048:
        raise ValueError("centerline.json must be version 1 with 2048 points")
    # Average the tangent across ~13 m for painted offsets only. At T10
    # single-sample normals can intersect within the width of the runoff.
    for i, point in enumerate(points):
        a, b = points[i-3], points[(i+3) % len(points)]
        dx, dy = b["x"]-a["x"], b["y"]-a["y"]
        length = math.hypot(dx, dy)
        point["normalX"], point["normalY"] = -dy/length, dx/length
    return points


def smoothed_curvature(points):
    out = []
    n = len(points)
    for i in range(n):
        total = sum(points[(i + j) % n]["curvature"] for j in range(-8, 9))
        out.append(total / 17.0)
    return out


def half_width(curvature):
    return max(6.5, min(9.0, 9.0 - 26.0 * abs(curvature)))


def offset_point(point, distance):
    return (
        point["x"] + distance * point["normalX"],
        point["y"] + distance * point["normalY"],
    )


def path_from(points, close=False):
    if not points:
        return ""
    d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in points)
    return d + " Z" if close else d


def ribbon_d(points, curvatures, extra):
    return " ".join(boundary_d(points, curvatures, extra, side) for side in (1, -1))


def boundary_d(points, curvatures, extra, side):
    coords = []
    for i in range(0, len(points), 2):
        p = points[i]
        hw = half_width(curvatures[i]) + extra
        coords.append(offset_point(p, side * hw))
    return path_from(coords, close=True)


def quad(a, b, c, d):
    return path_from([a, b, c, d], close=True)


def build_track(points, curvatures):
    parts = [
        f'<svg viewBox="{VIEWBOX}" width="1320" height="970" xmlns="http://www.w3.org/2000/svg">',
        '<g id="track-runoff" fill-rule="evenodd">',
        f'<path d="{ribbon_d(points, curvatures, 5.0)}" fill="#232323" stroke="none"/>',
        f'<path d="{boundary_d(points, curvatures, 5.0, 1)}" fill="none" stroke="#3d3d3d" stroke-width="0.6" stroke-dasharray="5 4"/>',
        f'<path d="{boundary_d(points, curvatures, 5.0, -1)}" fill="none" stroke="#333" stroke-width="0.6" stroke-dasharray="5 4"/>',
        "</g>",
        '<g id="track-asphalt" fill-rule="evenodd">',
        f'<path d="{ribbon_d(points, curvatures, 0.0)}" fill="#707070" stroke="none"/>',
        "</g>",
        '<g id="track-edges">',
        f'<path d="{boundary_d(points, curvatures, 0.0, 1)}" fill="none" stroke="#d8d8d8" stroke-width="1.1"/>',
        f'<path d="{boundary_d(points, curvatures, 0.0, -1)}" fill="none" stroke="#b5b5b5" stroke-width="1.0"/>',
        "</g>",
        "</svg>",
    ]
    # Twin rubber lines, faint paving joints and a broken shoulder stripe.
    for off, width, color, dash in [(2.25, 1.6, "676767", "none"),
                                    (-2.25, 1.6, "676767", "none"),
                                    (6.4, .55, "959595", "none"),
                                    (-6.4, .55, "959595", "none")]:
        line = path_from([offset_point(p, off) for p in points[::2]], True)
        parts.insert(-2, f'<path d="{line}" fill="none" stroke="#{color}" stroke-width="{width}" stroke-dasharray="{dash}"/>')
    return "\n".join(parts)


def build_markings(points, curvatures):
    parts = [
        f'<svg viewBox="{VIEWBOX}" width="1320" height="970" xmlns="http://www.w3.org/2000/svg">',
        '<g id="markings-kerbs">',
    ]

    # Paint short segments on the apex side, with shorter exit strips.
    for apex, span in zip(TURNS, (20, 16, 32, 22, 22, 18, 20, 20, 20, 18, 26, 18, 14, 20, 12)):
        inside = 1 if curvatures[apex] > 0 else -1
        for side, start, end in [(inside, apex-span, apex+span),
                                 (-inside, apex+span-6, apex+span+14)]:
            for k in range(start, end, 2):
                def edge(i, margin):
                    return offset_point(points[i], side*(half_width(curvatures[i])+margin))
                block = quad(edge(k, .65), edge(k+2, .65), edge(k+2, 3.45), edge(k, 3.45))
                fill = "#d8d8d8" if k % 4 < 2 else "#373737"
                parts.append(f'<path d="{block}" fill="{fill}"/>')

    parts.append("</g>")
    parts.append('<g id="markings-start">')

    # Chequered start/finish band at the seam (sample 0).
    seam = points[0]
    heading = seam["heading"]
    ux, uy = math.cos(heading), math.sin(heading)
    nx, ny = seam["normalX"], seam["normalY"]
    for row in range(3):
        for col in range(8):
            along0 = -3 + row * 2
            along1 = along0 + 2
            across0 = -8 + col * 2
            across1 = across0 + 2
            corners = []
            for along, across in (
                (along0, across0),
                (along0, across1),
                (along1, across1),
                (along1, across0),
            ):
                corners.append(
                    (
                        seam["x"] + ux * along + nx * across,
                        seam["y"] + uy * along + ny * across,
                    )
                )
            fill = "#f0f0f0" if (row + col) % 2 else "#141414"
            parts.append(f'<path d="{quad(*corners)}" fill="{fill}"/>')

    for row in range(20):
        p = points[-6-row*4]
        x, y = offset_point(p, 4 if row % 2 else -4)
        parts.append(f'<path transform="translate({x:.2f} {y:.2f}) rotate({math.degrees(p["heading"]):.2f})" '
                     'd="M-3 -2.1H3V2.1H-3" fill="none" stroke="#dedede" stroke-width=".75"/>')
    parts.append("</g>")
    parts.append('<g id="markings-sectors">')
    for idx in SECTORS:
        p = points[idx]
        hw = half_width(curvatures[idx])
        a = offset_point(p, -hw)
        b = offset_point(p, hw)
        parts.append(
            f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" '
            'stroke="#e0e0e0" stroke-width="1.2"/>'
        )
    parts.append('</g><g id="direction">')
    for idx in (100, 353, 477, 708, 825, 1056, 1348, 1506, 1798):
        p = points[idx]
        parts.append(f'<path transform="translate({p["x"]:.2f} {p["y"]:.2f}) rotate({math.degrees(p["heading"]):.2f})" '
                     'd="M-5 -3L0 0L-5 3M0 -3L5 0L0 3" fill="none" stroke="#ccc" stroke-width=".95"/>')
    parts.append("</g></svg>")
    return "\n".join(parts)


def main():
    points = load_points()
    curvatures = smoothed_curvature(points)
    (ASSETS / "track.svg").write_text(build_track(points, curvatures))
    (ASSETS / "markings.svg").write_text(build_markings(points, curvatures))
    print("wrote track.svg and markings.svg")


if __name__ == "__main__":
    main()
