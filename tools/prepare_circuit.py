#!/usr/bin/env python3
"""Prepare Interlagos centerline geometry (PITWALL M2, contract A2).

Reads the pinned source GeoJSON, projects lon/lat to local metres,
rounds bends with bounded quadratic-Bezier corner cuts, resamples to
2048 equal-arc samples, and writes circuit.json / centerline.json plus
the M2 diagnostic SVG. Python standard library only; deterministic.
"""

import argparse
import json
import math
import sys
from pathlib import Path

SOURCE_REVISION = "fda4a2f74728fa033c81ba8d3b628966a4a095d2"
SAMPLE_COUNT = 2048
VIEWBOX = [-400, -470, 1320, 970]
PIVOT = [0, 0]
ART = "site.png"

# Locked projection (A2): lon/lat degrees -> local metres, +X right,
# +Y down, origin at the infield pivot.
METERS_PER_DEGREE = 111320.0
LAT_OFFSET = 23.696978
LON_OFFSET = 46.700536
X_OFFSET = 786.0
Y_OFFSET = -318.0
COS_LAT_REF = math.cos(math.radians(23.7))

# Corner rounding: Bezier midpoint (max departure from the corner) is
# targeted at 1 m, half the 2 m bound, so the measured departure in
# both directions stays below the A2 limit.
MAX_DEPARTURE_TARGET_M = 1.0
DEPARTURE_BOUND_M = 2.0
SMOOTH_STEP_M = 0.5

# Speed model (A4): 0.72 in tight bends to 1.0 on straights.
SPEED_MIN = 0.72
SPEED_MAX = 1.0
CURVATURE_FULL = 0.04  # 1/m (radius 25 m) at which the minimum applies
SPEED_SMOOTH_HALF = 4  # cyclic moving average, window 9


def _reject_constant(value):
    raise ValueError("invalid JSON constant {!r} in source GeoJSON".format(value))


def parse_geojson(data):
    """Validate GeoJSON data; return (lonlat_positions, properties).

    Accepts a FeatureCollection with exactly one feature, a single
    Feature, or a bare LineString geometry. Positions must be closed,
    exactly [lon, lat], finite numbers in range.
    """
    if not isinstance(data, dict):
        raise ValueError("GeoJSON root must be an object")
    root_type = data.get("type")
    properties = {}
    if root_type == "FeatureCollection":
        features = data.get("features")
        if not isinstance(features, list) or len(features) != 1:
            raise ValueError(
                "FeatureCollection must contain exactly one feature, got {}".format(
                    len(features) if isinstance(features, list) else type(features).__name__))
        feature = features[0]
        if not isinstance(feature, dict):
            raise ValueError("feature must be an object")
        geometry = feature.get("geometry")
        properties = feature.get("properties") or {}
        if not isinstance(properties, dict):
            raise ValueError("feature properties must be an object")
    elif root_type == "Feature":
        geometry = data.get("geometry")
        properties = data.get("properties") or {}
        if not isinstance(properties, dict):
            raise ValueError("feature properties must be an object")
    elif root_type == "LineString":
        geometry = data
    else:
        raise ValueError("unsupported GeoJSON type: {!r}".format(root_type))

    if not isinstance(geometry, dict):
        raise ValueError("geometry must be an object")
    if geometry.get("type") != "LineString":
        raise ValueError(
            "geometry must be a LineString, got {!r}".format(geometry.get("type")))
    coords = geometry.get("coordinates")
    if not isinstance(coords, list):
        raise ValueError("LineString coordinates must be a list of positions")
    if len(coords) < 4:
        raise ValueError(
            "LineString must contain at least 4 positions (closed loop), got {}".format(
                len(coords)))

    positions = []
    for idx, pos in enumerate(coords):
        if isinstance(pos, bool) or not isinstance(pos, (list, tuple)):
            raise ValueError(
                "position {} must be a [lon, lat] list, got {}".format(
                    idx, type(pos).__name__))
        if len(pos) != 2:
            raise ValueError(
                "position {} must contain exactly 2 numbers [lon, lat], got {}".format(
                    idx, len(pos)))
        lon, lat = pos
        for value in (lon, lat):
            if isinstance(value, bool) or not isinstance(value, (int, float)):
                raise ValueError(
                    "position {} coordinate must be a number, got {}".format(
                        idx, type(value).__name__))
            if not math.isfinite(value):
                raise ValueError(
                    "position {} coordinate must be finite, got {!r}".format(idx, value))
        if not (-180.0 <= lon <= 180.0) or not (-90.0 <= lat <= 90.0):
            raise ValueError(
                "position {} out of range [lon, lat]=[{!r}, {!r}]".format(idx, lon, lat))
        positions.append((float(lon), float(lat)))

    if positions[0] != positions[-1]:
        raise ValueError("LineString is not closed: first and last positions differ")
    return positions, dict(properties)


def project_point(lon, lat):
    x = X_OFFSET + (lat + LAT_OFFSET) * METERS_PER_DEGREE
    y = (lon + LON_OFFSET) * METERS_PER_DEGREE * COS_LAT_REF + Y_OFFSET
    return (x, y)


def project_points(coords):
    return [project_point(lon, lat) for lon, lat in coords]


def signed_area2(points):
    """Shoelace sum over the cyclic loop; negative for this circuit."""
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


def require_negative_signed_area(points):
    area2 = signed_area2(points)
    if not math.isfinite(area2) or area2 >= 0.0:
        raise ValueError(
            "mirrored or degenerate geometry: signed area {:.3f} must be "
            "negative in screen coordinates".format(area2))
    return area2


def polyline_length(points):
    """Sum of consecutive segment lengths in the given point order."""
    pts = list(points)
    total = 0.0
    for i in range(len(pts) - 1):
        total += math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
    return total


def strip_closed_loop(points):
    """Drop the closing duplicate and consecutive (incl. cyclic) duplicates."""
    pts = list(points)
    if len(pts) > 1 and pts[0] == pts[-1]:
        pts = pts[:-1]
    out = []
    for pt in pts:
        if not out or pt != out[-1]:
            out.append(pt)
    if len(out) > 1 and out[-1] == out[0]:
        out.pop()
    if len(out) < 3:
        raise ValueError("closed loop must contain at least 3 distinct points")
    return out


def clean_closed(points):
    pts = []
    for pt in points:
        if not pts or pt != pts[-1]:
            pts.append(pt)
    if len(pts) > 1 and pts[-1] == pts[0]:
        pts.pop()
    if len(pts) < 3:
        raise ValueError("closed loop must contain at least 3 distinct points")
    return pts


def _bezier(a, control, b, t):
    mt = 1.0 - t
    return (mt * mt * a[0] + 2.0 * mt * t * control[0] + t * t * b[0],
            mt * mt * a[1] + 2.0 * mt * t * control[1] + t * t * b[1])


def smooth_closed(points, max_departure_m=MAX_DEPARTURE_TARGET_M,
                  step_m=SMOOTH_STEP_M):
    """Round each corner with a quadratic Bezier; cyclic, no overshoot.

    Trim length at a corner is the smaller of the departure-limited
    value (Bezier midpoint ``max_departure_m`` from the corner) and
    45% of the shorter adjacent segment, so trims never overlap.
    The returned polyline starts at the corner-0 Bezier midpoint,
    i.e. the smoothed point nearest the source seam.
    """
    pts = clean_closed(points)
    n = len(pts)
    corners = []
    for i in range(n):
        prev = pts[i - 1]
        cur = pts[i]
        nxt = pts[(i + 1) % n]
        len_in = math.hypot(cur[0] - prev[0], cur[1] - prev[1])
        len_out = math.hypot(nxt[0] - cur[0], nxt[1] - cur[1])
        if len_in == 0.0 or len_out == 0.0:
            raise ValueError("zero-length source segment at point {}".format(i))
        u_in = ((cur[0] - prev[0]) / len_in, (cur[1] - prev[1]) / len_in)
        u_out = ((nxt[0] - cur[0]) / len_out, (nxt[1] - cur[1]) / len_out)
        cross = u_in[0] * u_out[1] - u_in[1] * u_out[0]
        dot = u_in[0] * u_out[0] + u_in[1] * u_out[1]
        angle = math.atan2(abs(cross), dot)
        if angle <= 1e-12:
            trim = 0.0
        else:
            sin_half = math.sin(angle / 2.0)
            trim_departure = 2.0 * max_departure_m / sin_half if sin_half > 0 else 0.0
            trim_length = 0.45 * min(len_in, len_out)
            trim = min(trim_departure, trim_length)
        a = (cur[0] - trim * u_in[0], cur[1] - trim * u_in[1])
        b = (cur[0] + trim * u_out[0], cur[1] + trim * u_out[1])
        corners.append((a, b, trim))

    seq = [corners[0][0]]
    anchor = None
    for i in range(n):
        a, b, trim = corners[i]
        cur = pts[i]
        if trim == 0.0:
            seq.append(b)
            if i == 0:
                anchor = cur
        else:
            n_sub = int(math.ceil((2.0 * trim) / step_m))
            n_sub = max(2, n_sub)
            if n_sub % 2:
                n_sub += 1
            n_sub = min(n_sub, 512)
            for k in range(1, n_sub + 1):
                pt = _bezier(a, cur, b, k / n_sub)
                seq.append(pt)
                if i == 0 and k == n_sub // 2:
                    anchor = pt
        if i + 1 < n:
            seq.append(corners[i + 1][0])

    cleaned = clean_closed(seq)
    if anchor is None:
        anchor = cleaned[0]
    try:
        idx = cleaned.index(anchor)
    except ValueError:
        idx = min(range(len(cleaned)),
                  key=lambda j: (cleaned[j][0] - anchor[0]) ** 2
                  + (cleaned[j][1] - anchor[1]) ** 2)
    return cleaned[idx:] + cleaned[:idx]


def resample_equal_arc(points, count=SAMPLE_COUNT):
    """Sample ``count`` points at equal arc distances over [0, L)."""
    pts = clean_closed(points)
    n = len(pts)
    cumulative = [0.0]
    for i in range(n):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % n]
        cumulative.append(cumulative[-1] + math.hypot(bx - ax, by - ay))
    total = cumulative[-1]
    if not (total > 0.0) or not math.isfinite(total):
        raise ValueError("loop length must be positive and finite")
    samples = []
    seg = 0
    for k in range(count):
        d = k * total / count
        while seg < n - 1 and d > cumulative[seg + 1]:
            seg += 1
        seg_len = cumulative[seg + 1] - cumulative[seg]
        t = (d - cumulative[seg]) / seg_len if seg_len > 0.0 else 0.0
        ax, ay = pts[seg]
        bx, by = pts[(seg + 1) % n]
        samples.append((ax + (bx - ax) * t, ay + (by - ay) * t))
    return samples, total


def wrap_pi(angle):
    return (angle + math.pi) % (2.0 * math.pi) - math.pi


def build_centerline_points(samples, length_m):
    n = len(samples)
    ds = length_m / n
    headings = []
    for i in range(n):
        px, py = samples[i - 1]
        nx, ny = samples[(i + 1) % n]
        headings.append(math.atan2(ny - py, nx - px))
    curvatures = [wrap_pi(headings[(i + 1) % n] - headings[i]) / ds
                  for i in range(n)]
    raw_speeds = []
    for k in curvatures:
        fraction = min(1.0, abs(k) / CURVATURE_FULL)
        raw_speeds.append(SPEED_MAX - (SPEED_MAX - SPEED_MIN) * fraction)
    speeds = []
    window = 2 * SPEED_SMOOTH_HALF + 1
    for i in range(n):
        total = 0.0
        for j in range(i - SPEED_SMOOTH_HALF, i + SPEED_SMOOTH_HALF + 1):
            total += raw_speeds[j % n]
        speeds.append(min(SPEED_MAX, max(SPEED_MIN, total / window)))

    segment_times = []
    for i in range(n):
        seg_speed = 0.5 * (speeds[i] + speeds[(i + 1) % n])
        segment_times.append(ds / seg_speed)
    total_time = sum(segment_times)
    time_fractions = [0.0] * n
    acc = 0.0
    for i in range(1, n):
        acc += segment_times[i - 1]
        time_fractions[i] = acc / total_time

    points = []
    for i in range(n):
        heading = headings[i]
        points.append({
            "x": samples[i][0],
            "y": samples[i][1],
            "distance": i * ds,
            "progress": i / n,
            "heading": heading,
            "normalX": -math.sin(heading),
            "normalY": math.cos(heading),
            "curvature": curvatures[i],
            "speedMultiplier": speeds[i],
            "timeFraction": time_fractions[i],
        })
    return points


def dense_points(points_open, step=1.0):
    pts = clean_closed(points_open)
    out = []
    n = len(pts)
    for i in range(n):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % n]
        seg_len = math.hypot(bx - ax, by - ay)
        count = max(1, int(math.ceil(seg_len / step)))
        for k in range(count):
            t = k / count
            out.append((ax + (bx - ax) * t, ay + (by - ay) * t))
    return out


def _point_segment_distance(px, py, ax, ay, bx, by):
    dx = bx - ax
    dy = by - ay
    length2 = dx * dx + dy * dy
    if length2 == 0.0:
        return math.hypot(px - ax, py - ay)
    t = ((px - ax) * dx + (py - ay) * dy) / length2
    t = max(0.0, min(1.0, t))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def require_within_bound(dense, target_open, bound, label):
    """Raise if any dense point is farther than ``bound`` from target.

    Target segments are bucketed by cells overlapped by their bounding
    box expanded by ``bound``; a segment within ``bound`` of a point is
    therefore always in that point's cell, so the check is exact.
    """
    target = clean_closed(target_open)
    n = len(target)
    cell = 5.0
    grid = {}
    for i in range(n):
        ax, ay = target[i]
        bx, by = target[(i + 1) % n]
        min_cx = int(math.floor((min(ax, bx) - bound) / cell))
        max_cx = int(math.floor((max(ax, bx) + bound) / cell))
        min_cy = int(math.floor((min(ay, by) - bound) / cell))
        max_cy = int(math.floor((max(ay, by) + bound) / cell))
        for cx in range(min_cx, max_cx + 1):
            for cy in range(min_cy, max_cy + 1):
                grid.setdefault((cx, cy), []).append(i)
    for px, py in dense:
        key = (int(math.floor(px / cell)), int(math.floor(py / cell)))
        best = math.inf
        for i in grid.get(key, ()):
            ax, ay = target[i]
            bx, by = target[(i + 1) % n]
            d = _point_segment_distance(px, py, ax, ay, bx, by)
            if d < best:
                best = d
        if best > bound:
            raise ValueError(
                "{} departs by {:.3f} m at ({:.3f}, {:.3f}), exceeding "
                "the {:.2f} m bound".format(label, best, px, py, bound))


def build_outputs(data):
    """Full pipeline: returns (circuit, centerline, info) dicts."""
    coords, metadata = parse_geojson(data)
    projected_closed = project_points(coords)
    require_negative_signed_area(projected_closed)
    original = strip_closed_loop(projected_closed)
    raw_length = polyline_length(projected_closed)

    smoothed = smooth_closed(original)
    require_negative_signed_area(smoothed)
    require_within_bound(dense_points(original, step=1.0), smoothed,
                         DEPARTURE_BOUND_M, "source polyline")
    require_within_bound(dense_points(smoothed, step=1.0), original,
                         DEPARTURE_BOUND_M, "smoothed curve")

    samples, length_m = resample_equal_arc(smoothed, SAMPLE_COUNT)
    points = build_centerline_points(samples, length_m)

    source_length = metadata.get("length")
    if source_length is None:
        source_length = raw_length
    elif (isinstance(source_length, bool)
          or not isinstance(source_length, (int, float))
          or not math.isfinite(source_length) or source_length <= 0):
        raise ValueError(
            "source metadata length must be a positive finite number, got {!r}".format(
                source_length))
    name = metadata.get("Name")
    if not isinstance(name, str) or not name.strip():
        name = "Interlagos"

    circuit = {
        "version": 1,
        "id": "interlagos",
        "name": name,
        "sourceRevision": SOURCE_REVISION,
        "sourceLengthM": source_length,
        "pathLengthM": length_m,
        "viewBox": list(VIEWBOX),
        "pivot": list(PIVOT),
        "sampleCount": SAMPLE_COUNT,
        "art": ART,
    }
    centerline = {
        "version": 1,
        "lengthM": length_m,
        "points": points,
    }
    info = {
        "sourcePositionCount": len(coords),
        "original": original,
        "smoothed": smoothed,
        "samples": samples,
        "rawLengthM": raw_length,
        "lengthM": length_m,
        "metadata": metadata,
    }
    return circuit, centerline, info


def _fmt(value):
    return "{:.3f}".format(value)


def _closed_points_attr(points):
    pts = list(points)
    if pts and pts[0] != pts[-1]:
        pts.append(pts[0])
    return " ".join("{},{}".format(_fmt(x), _fmt(y)) for x, y in pts)


def render_diagnostic_svg(original, smoothed, points, length_m):
    """Deterministic diagnostic SVG in world coordinates (viewBox of A2)."""
    samples_xy = [(p["x"], p["y"]) for p in points]
    lines = []
    lines.append(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'viewBox="-400 -470 1320 970" width="1320" height="970" role="img">')
    lines.append("<title>Interlagos centerline diagnostic (M2)</title>")
    lines.append(
        '<rect x="-400" y="-470" width="1320" height="970" fill="#0f1318"/>')
    # 100 m grid
    grid = ['<g id="grid" stroke="#232a33" stroke-width="1">']
    for gx in range(-400, 901, 100):
        grid.append('<line x1="{}" y1="-470" x2="{}" y2="500"/>'.format(gx, gx))
    for gy in range(-400, 501, 100):
        grid.append('<line x1="-400" y1="{}" x2="920" y2="{}"/>'.format(gy, gy))
    grid.append("</g>")
    lines.append("".join(grid))
    # Smoothed centerline first, then the source polyline (grey dashed)
    # on top so its (small) departure from the centerline is visible.
    lines.append(
        '<polyline id="centerline" points="{}" fill="none" '
        'stroke="#35d0ff" stroke-width="2.5"/>'.format(
            _closed_points_attr(samples_xy)))
    lines.append(
        '<polyline id="source-polyline" points="{}" fill="none" '
        'stroke="#aeb8c6" stroke-width="1.2" stroke-dasharray="6 5" '
        'opacity="0.9"/>'.format(_closed_points_attr(clean_closed(original))))
    # Sample markers every 64 samples.
    markers = ['<g id="sample-markers">']
    for i in range(0, len(points), 64):
        p = points[i]
        markers.append(
            '<circle class="sample-marker" id="sample-marker-{:04d}" '
            'cx="{}" cy="{}" r="3" fill="#ffd166"/>'.format(
                i, _fmt(p["x"]), _fmt(p["y"])))
    markers.append("</g>")
    lines.append("".join(markers))
    # Progression arrows every 128 samples (heading-aligned arrowheads).
    arrows = ['<g id="progression-arrows">']
    for i in range(128, len(points), 128):
        p = points[i]
        heading = p["heading"]
        dx, dy = math.cos(heading), math.sin(heading)
        px, py = -dy, dx
        tip = (p["x"] + dx * 14.0, p["y"] + dy * 14.0)
        left = (p["x"] - dx * 12.0 + px * 5.0, p["y"] - dy * 12.0 + py * 5.0)
        right = (p["x"] - dx * 12.0 - px * 5.0, p["y"] - dy * 12.0 - py * 5.0)
        arrows.append(
            '<polygon class="progression-arrow" '
            'id="progression-arrow-{:04d}" points="{}" fill="#ff5d8f"/>'.format(
                i, " ".join("{},{}".format(_fmt(x), _fmt(y))
                            for x, y in (tip, left, right))))
    arrows.append("</g>")
    lines.append("".join(arrows))
    # Sample index labels every 256 samples.
    labels = ['<g id="sample-labels" font-family="IBM Plex Mono, DejaVu Sans Mono, monospace" font-size="12" '
              'fill="#cfd8e3">']
    for i in range(256, len(points), 256):
        p = points[i]
        labels.append(
            '<text id="sample-label-{:04d}" x="{}" y="{}">{}</text>'.format(
                i, _fmt(p["x"] + 6.0), _fmt(p["y"] - 6.0), i))
    labels.append("</g>")
    lines.append("".join(labels))
    # Pivot crosshair at the world origin.
    lines.append(
        '<g id="pivot" stroke="#9be15d" stroke-width="2">'
        '<line x1="-28" y1="0" x2="28" y2="0"/>'
        '<line x1="0" y1="-28" x2="0" y2="28"/>'
        '<circle cx="0" cy="0" r="4" fill="#9be15d" stroke="none"/>'
        '<text x="12" y="20" font-family="IBM Plex Mono, DejaVu Sans Mono, monospace" font-size="15" '
        'fill="#b7f0ad" stroke="none">pivot (0,0)</text></g>')
    # Start seam at sample 0.
    sx, sy = samples_xy[0]
    lines.append(
        '<g id="start-seam" stroke="#ff5964" stroke-width="3" fill="none">'
        '<circle cx="{0}" cy="{1}" r="10"/>'
        '<circle cx="{0}" cy="{1}" r="3" fill="#ff5964" stroke="none"/>'
        '<line x1="{2}" y1="{1}" x2="{3}" y2="{1}"/>'
        '<line x1="{0}" y1="{4}" x2="{0}" y2="{5}"/>'
        '<text x="{6}" y="{7}" font-family="IBM Plex Mono, DejaVu Sans Mono, monospace" font-size="16" '
        'font-weight="bold" fill="#ffb3ba" stroke="none">'
        'START seam · sample 0</text></g>'.format(
            _fmt(sx), _fmt(sy), _fmt(sx - 16.0), _fmt(sx + 16.0),
            _fmt(sy - 16.0), _fmt(sy + 16.0), _fmt(sx + 18.0), _fmt(sy - 14.0)))
    # Legend in the empty band above the track.
    lines.append(
        '<g id="legend" font-family="IBM Plex Mono, DejaVu Sans Mono, monospace">'
        '<text x="-380" y="-438" font-size="22" font-weight="bold" '
        'fill="#e8eef4">Interlagos centerline — M2 diagnostic</text>'
        '<text x="-380" y="-412" font-size="15" fill="#9fb0c3">'
        '2048 equal-arc samples · length {:.2f} m · '
        'grey dashed = source polyline</text>'
        '<text x="-380" y="-388" font-size="15" fill="#9fb0c3">'
        'arrows show progression · markers every 64 · '
        'signed area negative (screen coordinates)</text></g>'.format(length_m))
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description="Prepare Interlagos geometry (M2).")
    parser.add_argument("--root", type=Path,
                        default=Path(__file__).resolve().parents[1],
                        help="Pitwall root (default: parent of tools/)")
    parser.add_argument("--source", type=Path, default=None,
                        help="source GeoJSON path")
    parser.add_argument("--circuit-dir", type=Path, default=None,
                        help="output circuit directory")
    parser.add_argument("--review-svg", type=Path, default=None,
                        help="diagnostic SVG output path")
    args = parser.parse_args(argv)

    root = args.root
    circuit_dir = args.circuit_dir or (root / "assets" / "circuits" / "interlagos")
    source = args.source or (circuit_dir / "source.geojson")
    review_svg = args.review_svg or (root / "review" / "M2-centerline.svg")

    with source.open(encoding="utf-8") as fh:
        data = json.load(fh, parse_constant=_reject_constant)
    circuit, centerline, info = build_outputs(data)

    circuit_dir.mkdir(parents=True, exist_ok=True)
    review_svg.parent.mkdir(parents=True, exist_ok=True)
    (circuit_dir / "circuit.json").write_text(
        json.dumps(circuit, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (circuit_dir / "centerline.json").write_text(
        json.dumps(centerline, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    review_svg.write_text(
        render_diagnostic_svg(info["original"], info["smoothed"],
                              centerline["points"], centerline["lengthM"]),
        encoding="utf-8")

    xs = [p["x"] for p in centerline["points"]]
    ys = [p["y"] for p in centerline["points"]]
    print("source positions: {} ({} unique)".format(
        info["sourcePositionCount"], len(info["original"])))
    print("raw projected length: {:.3f} m".format(info["rawLengthM"]))
    print("smoothed length: {:.3f} m".format(centerline["lengthM"]))
    print("samples: {}".format(len(centerline["points"])))
    print("bounds: [{:.3f}, {:.3f}] x [{:.3f}, {:.3f}]".format(
        min(xs), max(xs), min(ys), max(ys)))
    print("signed area2: {:.3f}".format(signed_area2(info["original"])))
    print("wrote: {}".format(circuit_dir / "circuit.json"))
    print("wrote: {}".format(circuit_dir / "centerline.json"))
    print("wrote: {}".format(review_svg))
    return 0


if __name__ == "__main__":
    sys.exit(main())
