#!/usr/bin/env python3
"""Validate generated Interlagos geometry on disk (PITWALL M2.04 / A2).

Reads circuit.json and centerline.json, rejects wrong versions,
mismatched sample counts, invalid/NaN data, zero normals, path
discontinuities and self-intersections. Every segment test includes
the closing segment from the last sample back to the first.
Exits 0 with a report when valid; exits 1 with a specific reason.
"""

import argparse
import json
import math
import sys
from pathlib import Path

EXPECTED_VERSION = 1
EXPECTED_ID = "interlagos"
EXPECTED_REVISION = "fda4a2f74728fa033c81ba8d3b628966a4a095d2"
EXPECTED_VIEWBOX = [-400, -470, 1320, 970]
EXPECTED_PIVOT = [0, 0]
EXPECTED_SAMPLE_COUNT = 2048
EXPECTED_ART = "site.png"
SPEED_MIN = 0.72
SPEED_MAX = 1.0

POINT_FIELDS = ("x", "y", "distance", "progress", "heading", "normalX",
                "normalY", "curvature", "speedMultiplier", "timeFraction")


def _reject_constant(value):
    raise ValueError(
        "invalid JSON constant {!r} (NaN/Infinity tokens are not allowed)".format(value))


def _is_number(value):
    return (isinstance(value, (int, float)) and not isinstance(value, bool)
            and math.isfinite(value))


def _require(condition, message):
    if not condition:
        raise ValueError(message)


def wrap_pi(angle):
    return (angle + math.pi) % (2.0 * math.pi) - math.pi


def signed_area2(points):
    pts = list(points)
    if len(pts) > 1 and pts[0] == pts[-1]:
        pts = pts[:-1]
    total = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        total += x1 * y2 - x2 * y1
    return total


def _orientation(ax, ay, bx, by, cx, cy):
    value = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
    if value > 1e-12:
        return 1
    if value < -1e-12:
        return -1
    return 0


def _on_segment(ax, ay, bx, by, cx, cy):
    return (min(ax, cx) - 1e-12 <= bx <= max(ax, cx) + 1e-12
            and min(ay, cy) - 1e-12 <= by <= max(ay, cy) + 1e-12)


def segments_intersect(a, b, c, d):
    """True if closed segments ab and cd share any point."""
    o1 = _orientation(a[0], a[1], b[0], b[1], c[0], c[1])
    o2 = _orientation(a[0], a[1], b[0], b[1], d[0], d[1])
    o3 = _orientation(c[0], c[1], d[0], d[1], a[0], a[1])
    o4 = _orientation(c[0], c[1], d[0], d[1], b[0], b[1])
    if o1 != o2 and o3 != o4:
        return True
    if o1 == 0 and _on_segment(a[0], a[1], c[0], c[1], b[0], b[1]):
        return True
    if o2 == 0 and _on_segment(a[0], a[1], d[0], d[1], b[0], b[1]):
        return True
    if o3 == 0 and _on_segment(c[0], c[1], a[0], a[1], d[0], d[1]):
        return True
    if o4 == 0 and _on_segment(c[0], c[1], b[0], b[1], d[0], d[1]):
        return True
    return False


def find_self_intersection(points):
    """Return the first intersecting non-adjacent segment pair, or None.

    Segments are cyclic: segment i runs from points[i] to
    points[(i+1) % n], so the closing segment is segment n-1.
    Adjacent segments (sharing a vertex, cyclically) are skipped.
    A grid bucket over segment bounding boxes limits candidate pairs.
    """
    pts = list(points)
    n = len(pts)
    if n < 4:
        return None
    segments = [(pts[i], pts[(i + 1) % n]) for i in range(n)]
    cell = 10.0
    grid = {}
    for i, (a, b) in enumerate(segments):
        min_cx = int(math.floor(min(a[0], b[0]) / cell))
        max_cx = int(math.floor(max(a[0], b[0]) / cell))
        min_cy = int(math.floor(min(a[1], b[1]) / cell))
        max_cy = int(math.floor(max(a[1], b[1]) / cell))
        for cx in range(min_cx, max_cx + 1):
            for cy in range(min_cy, max_cy + 1):
                grid.setdefault((cx, cy), []).append(i)
    candidates = set()
    for members in grid.values():
        for x in range(len(members)):
            for y in range(x + 1, len(members)):
                i, j = members[x], members[y]
                if i == j:
                    continue
                if j < i:
                    i, j = j, i
                # Skip adjacent segments, including across the seam:
                # segment n-1 (closing) is adjacent to segment 0.
                if j == i + 1 or (i == 0 and j == n - 1):
                    continue
                candidates.add((i, j))
    for i, j in sorted(candidates):
        a, b = segments[i]
        c, d = segments[j]
        if segments_intersect(a, b, c, d):
            return (i, j)
    return None


def validate_data(circuit, centerline):
    """Validate parsed circuit/centerline objects; return a report dict."""
    _require(isinstance(circuit, dict), "circuit.json root must be an object")
    _require(isinstance(centerline, dict),
             "centerline.json root must be an object")

    _require(_is_number(circuit.get("version")) and circuit.get("version") == EXPECTED_VERSION,
             "circuit.version must be 1, got {!r}".format(circuit.get("version")))
    _require(circuit.get("id") == EXPECTED_ID,
             "circuit.id must be {!r}, got {!r}".format(EXPECTED_ID, circuit.get("id")))
    _require(isinstance(circuit.get("name"), str) and circuit.get("name").strip(),
             "circuit.name must be a non-empty string")
    _require(circuit.get("sourceRevision") == EXPECTED_REVISION,
             "circuit.sourceRevision must be {!r}, got {!r}".format(
                 EXPECTED_REVISION, circuit.get("sourceRevision")))
    for field in ("sourceLengthM", "pathLengthM"):
        _require(_is_number(circuit.get(field)) and circuit.get(field) > 0,
                 "circuit.{} must be a positive finite number, got {!r}".format(
                     field, circuit.get(field)))
    viewbox = circuit.get("viewBox")
    _require(isinstance(viewbox, list) and len(viewbox) == 4
             and all(_is_number(v) for v in viewbox)
             and [float(v) for v in viewbox] == [float(v) for v in EXPECTED_VIEWBOX],
             "circuit.viewBox must be {}, got {!r}".format(EXPECTED_VIEWBOX, viewbox))
    pivot = circuit.get("pivot")
    _require(isinstance(pivot, list) and len(pivot) == 2
             and all(_is_number(v) for v in pivot)
             and [float(v) for v in pivot] == [float(v) for v in EXPECTED_PIVOT],
             "circuit.pivot must be {}, got {!r}".format(EXPECTED_PIVOT, pivot))
    _require(circuit.get("sampleCount") == EXPECTED_SAMPLE_COUNT
             and not isinstance(circuit.get("sampleCount"), bool),
             "circuit.sampleCount must be {}, got {!r} (sample count mismatch)".format(
                 EXPECTED_SAMPLE_COUNT, circuit.get("sampleCount")))
    _require(circuit.get("art") == EXPECTED_ART,
             "circuit.art must be {!r}, got {!r}".format(EXPECTED_ART, circuit.get("art")))

    _require(_is_number(centerline.get("version"))
             and centerline.get("version") == EXPECTED_VERSION,
             "centerline.version must be 1, got {!r}".format(centerline.get("version")))
    length = centerline.get("lengthM")
    _require(_is_number(length) and length > 0,
             "centerline.lengthM must be a positive finite number, got {!r}".format(length))
    _require(abs(float(circuit["pathLengthM"]) - float(length)) <= 1e-6 * float(length),
             "circuit.pathLengthM and centerline.lengthM disagree: "
             "{} vs {}".format(circuit.get("pathLengthM"), length))

    points = centerline.get("points")
    _require(isinstance(points, list),
             "centerline.points must be a list, got {}".format(type(points).__name__))
    _require(len(points) == EXPECTED_SAMPLE_COUNT,
             "sample count mismatch: expected {} points, got {}".format(
                 EXPECTED_SAMPLE_COUNT, len(points)))
    n = len(points)
    ds = float(length) / n

    xs, ys = [], []
    prev_time = None
    for i, p in enumerate(points):
        _require(isinstance(p, dict), "point {} must be an object".format(i))
        for field in POINT_FIELDS:
            _require(field in p, "point {} is missing field {!r}".format(i, field))
            _require(_is_number(p[field]),
                     "point {} field {!r} must be a finite number, got {!r}".format(
                         i, field, p[field]))
        _require(abs(float(p["progress"]) - i / n) <= 1e-9,
                 "point {} progress {!r} does not equal i/sampleCount ({})".format(
                     i, p["progress"], i / n))
        _require(abs(float(p["distance"]) - i * ds) <= 1e-5,
                 "point {} distance {!r} does not equal i*step ({:.6f})".format(
                     i, p["distance"], i * ds))
        _require(0.0 <= float(p["timeFraction"]) < 1.0,
                 "point {} timeFraction {!r} is outside [0, 1)".format(
                     i, p["timeFraction"]))
        if prev_time is not None:
            _require(float(p["timeFraction"]) > prev_time,
                     "timeFraction is not strictly increasing at point {} "
                     "({!r} after {!r})".format(i, p["timeFraction"], prev_time))
        prev_time = float(p["timeFraction"])

        normal_len = math.hypot(float(p["normalX"]), float(p["normalY"]))
        _require(normal_len > 0.0,
                 "zero normal at point {} (normalX=normalY=0)".format(i))
        _require(abs(normal_len - 1.0) <= 1e-6,
                 "normal at point {} is not unit length ({:.9f})".format(i, normal_len))
        _require(abs(float(p["normalX"]) - (-math.sin(float(p["heading"])))) <= 1e-6
                 and abs(float(p["normalY"]) - math.cos(float(p["heading"]))) <= 1e-6,
                 "normal at point {} does not match (-sin heading, cos heading)".format(i))

        speed = float(p["speedMultiplier"])
        _require(speed > 0.0,
                 "non-positive speedMultiplier at point {} ({!r})".format(i, speed))
        _require(SPEED_MIN - 1e-9 <= speed <= SPEED_MAX + 1e-9,
                 "speedMultiplier at point {} is outside [{}, {}]: {!r}".format(
                     i, SPEED_MIN, SPEED_MAX, speed))
        xs.append(float(p["x"]))
        ys.append(float(p["y"]))

    _require(float(points[0]["timeFraction"]) == 0.0,
             "first timeFraction must be 0, got {!r}".format(points[0]["timeFraction"]))

    # Path continuity over every segment, including the closing segment.
    chord_total = 0.0
    min_chord = math.inf
    max_chord = 0.0
    closing = 0.0
    for i in range(n):
        ax, ay = xs[i], ys[i]
        bx, by = xs[(i + 1) % n], ys[(i + 1) % n]
        chord = math.hypot(bx - ax, by - ay)
        chord_total += chord
        min_chord = min(min_chord, chord)
        max_chord = max(max_chord, chord)
        if i == n - 1:
            closing = chord
        _require(chord > 0.0,
                 "zero-length segment {} in centerline (closing segment included)".format(i))
        _require(chord <= ds * (1.0 + 1e-6) + 1e-9,
                 "path discontinuity at segment {}: chord {:.6f} m exceeds "
                 "the equal-arc step {:.6f} m".format(i, chord, ds))
        _require(chord >= 0.8 * ds,
                 "path discontinuity at segment {}: chord {:.6f} m is far "
                 "below the equal-arc step {:.6f} m".format(i, chord, ds))

    # Bounds inside the circuit viewBox.
    vb_x, vb_y, vb_w, vb_h = (float(v) for v in EXPECTED_VIEWBOX)
    _require(min(xs) >= vb_x - 1e-9 and max(xs) <= vb_x + vb_w + 1e-9
             and min(ys) >= vb_y - 1e-9 and max(ys) <= vb_y + vb_h + 1e-9,
             "points fall outside circuit.viewBox {}".format(EXPECTED_VIEWBOX))

    area2 = signed_area2(list(zip(xs, ys)))
    _require(area2 < 0.0,
             "mirrored geometry: signed area {:.3f} must be negative".format(area2))

    hit = find_self_intersection(list(zip(xs, ys)))
    if hit is not None:
        raise ValueError(
            "self-intersection between segments {} and {} "
            "(closing segment {} included)".format(hit[0], hit[1], n - 1))

    return {
        "sampleCount": n,
        "segmentCount": n,
        "lengthM": float(length),
        "chordLengthM": chord_total,
        "minSegmentM": min_chord,
        "maxSegmentM": max_chord,
        "closingSegmentM": closing,
        "bounds": [min(xs), max(xs), min(ys), max(ys)],
        "signedArea2": area2,
        "minCurvature": min(float(p["curvature"]) for p in points),
        "maxCurvature": max(float(p["curvature"]) for p in points),
        "minSpeed": min(float(p["speedMultiplier"]) for p in points),
        "maxSpeed": max(float(p["speedMultiplier"]) for p in points),
        "sourceLengthM": float(circuit["sourceLengthM"]),
    }


def load_json_file(path):
    with Path(path).open(encoding="utf-8") as fh:
        return json.load(fh, parse_constant=_reject_constant)


def validate_files(circuit_path, centerline_path):
    circuit = load_json_file(circuit_path)
    centerline = load_json_file(centerline_path)
    return validate_data(circuit, centerline)


def segment_distance(a, b, box):
    """Exact distance to a closed (left, top, right, bottom) rectangle."""
    left, top, right, bottom = box
    dx, dy = b[0] - a[0], b[1] - a[1]
    lo, hi = 0., 1.
    for start, step, low, high in ((a[0], dx, left, right), (a[1], dy, top, bottom)):
        if step == 0:
            if not low <= start <= high:
                break
        else:
            u, v = (low - start) / step, (high - start) / step
            lo, hi = max(lo, min(u, v)), min(hi, max(u, v))
    else:
        if lo <= hi:
            return 0.
    nearest = min(math.hypot(max(left-x, 0, x-right), max(top-y, 0, y-bottom))
                  for x, y in (a, b))
    length2 = dx*dx + dy*dy
    if length2:
        for x in (left, right):
            for y in (top, bottom):
                t = ((x-a[0])*dx + (y-a[1])*dy) / length2
                if 0 < t < 1:
                    nearest = min(nearest, math.hypot(a[0]+t*dx-x, a[1]+t*dy-y))
    return nearest


def sweep(points):
    samples = [(p["x"], p["y"]) for p in points]
    normal = [(664, 420, 936, 660), (32, 784, 352, 1012),
              (1600, 812, 1880, 1010), (44, 103, 336, 302), (44, 318, 336, 394),
              (44, 410, 336, 578)]
    for mode, angles, boxes in (("normal", range(-60, 21), normal),
                               ("compact", range(1440), [(710, 482, 890, 598)])):
        best = (math.inf, 0)
        for step in angles:
            angle = step / 4
            c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
            u, v = zip(*((x*c-y*s, x*s+y*c) for x, y in samples))
            scale = min(732/-min(u), 1052/max(u), 472/max(-min(v), max(v)))
            if angle == -5:
                size = (scale*(max(u)-min(u)), scale*(max(v)-min(v)))
                if any(abs(d/ref-1) > .02 for d, ref in zip(size, (1421, 873))):
                    raise ValueError(f"home dimensions out of tolerance: {size}")
            projected = [(800+x*scale, 540+y*scale) for x, y in zip(u, v)]
            if any(not (67.999 <= x <= 1852.001 and 67.999 <= y <= 1012.001) for x, y in projected):
                raise ValueError(f"camera clips the circuit at {angle}")
            for box in boxes:
                # Cull only segments whose bounding boxes cannot beat the minimum.
                l, t, r, b = box
                pad = best[0]+20
                prev = projected[-1]
                for p in projected:
                    if not ((p[0] < l-pad and prev[0] < l-pad) or (p[0] > r+pad and prev[0] > r+pad)
                            or (p[1] < t-pad and prev[1] < t-pad) or (p[1] > b+pad and prev[1] > b+pad)):
                        best = min(best, (segment_distance(prev, p, box)-20, angle))
                        pad = best[0]+20
                    prev = p
        print(f"{mode}: {len(angles)} angles, minimum spare {best[0]:.3f}px at {best[1]}°")
        if best[0] < (4 if mode == "compact" else 0):
            raise ValueError(f"{mode} clearance too small")


def main(argv=None):
    parser = argparse.ArgumentParser(description="Validate Interlagos geometry (M2).")
    parser.add_argument("circuit", nargs="?", type=Path, default=None)
    parser.add_argument("centerline", nargs="?", type=Path, default=None)
    parser.add_argument("--sweep", action="store_true", help="Check all camera and instrument clearances")
    parser.add_argument("--root", type=Path,
                        default=Path(__file__).resolve().parents[1],
                        help="Pitwall root (default: parent of tools/)")
    args = parser.parse_args(argv)

    circuit_dir = args.root / "assets" / "circuits" / "interlagos"
    circuit_path = args.circuit or (circuit_dir / "circuit.json")
    centerline_path = args.centerline or (circuit_dir / "centerline.json")
    try:
        report = validate_files(circuit_path, centerline_path)
        if args.sweep:
            sweep(load_json_file(centerline_path)["points"])
    except ValueError as exc:
        print("INVALID: {}".format(exc), file=sys.stderr)
        return 1
    except OSError as exc:
        print("INVALID: cannot read geometry files: {}".format(exc), file=sys.stderr)
        return 1
    except json.JSONDecodeError as exc:
        print("INVALID: malformed JSON: {}".format(exc), file=sys.stderr)
        return 1

    b = report["bounds"]
    print("VALID circuit.json + centerline.json")
    print("samples: {} (segments incl. closing: {})".format(
        report["sampleCount"], report["segmentCount"]))
    print("lengthM: {:.3f} (source metadata: {:.3f})".format(
        report["lengthM"], report["sourceLengthM"]))
    print("chord length: {:.3f} m; segment min/max: {:.3f}/{:.3f} m; "
          "closing segment: {:.3f} m".format(
              report["chordLengthM"], report["minSegmentM"],
              report["maxSegmentM"], report["closingSegmentM"]))
    print("bounds: [{:.3f}, {:.3f}] x [{:.3f}, {:.3f}]".format(b[0], b[1], b[2], b[3]))
    print("signed area2: {:.3f}".format(report["signedArea2"]))
    print("curvature range: [{:.6f}, {:.6f}] 1/m".format(
        report["minCurvature"], report["maxCurvature"]))
    print("speed range: [{:.6f}, {:.6f}]".format(
        report["minSpeed"], report["maxSpeed"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
