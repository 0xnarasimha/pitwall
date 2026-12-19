"""Tests for M2.01-M2.05: Interlagos source, projection, smoothing, validation.

Run from the Pitwall root:
    python3 -B -m unittest discover -s tests -p 'test_geometry.py'
"""

import copy
import importlib.util
import json
import math
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / "tools"
CIRCUIT_DIR = ROOT / "assets" / "circuits" / "interlagos"
SOURCE_PATH = CIRCUIT_DIR / "source.geojson"


def load_module(name, filename):
    spec = importlib.util.spec_from_file_location(name, TOOLS / filename)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


prepare = load_module("pitwall_prepare_circuit", "prepare_circuit.py")
validate = load_module("pitwall_validate_geometry", "validate_geometry.py")

_BUILD_CACHE = {}


def build_once():
    if "result" not in _BUILD_CACHE:
        with SOURCE_PATH.open(encoding="utf-8") as fh:
            data = json.load(fh)
        _BUILD_CACHE["result"] = prepare.build_outputs(data)
        _BUILD_CACHE["data"] = data
    return _BUILD_CACHE["result"]


def wrap_pi(angle):
    return (angle + math.pi) % (2.0 * math.pi) - math.pi


# --- independent dense-within-bound helper (grid decision, bound only) ---

def _point_segment_distance(px, py, ax, ay, bx, by):
    dx = bx - ax
    dy = by - ay
    length2 = dx * dx + dy * dy
    if length2 == 0.0:
        return math.hypot(px - ax, py - ay)
    t = ((px - ax) * dx + (py - ay) * dy) / length2
    t = max(0.0, min(1.0, t))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def _dense_points(closed_open, step=1.0):
    pts = []
    n = len(closed_open)
    for i in range(n):
        ax, ay = closed_open[i]
        bx, by = closed_open[(i + 1) % n]
        seg_len = math.hypot(bx - ax, by - ay)
        count = max(1, int(math.ceil(seg_len / step)))
        for k in range(count):
            t = k / count
            pts.append((ax + (bx - ax) * t, ay + (by - ay) * t))
    return pts


def assert_dense_within_bound(testcase, dense, target_open, bound=2.0):
    """Check every dense point is within bound of target closed polyline.

    Segments are bucketed into grid cells overlapped by their bounding box
    expanded by ``bound``; any target segment within ``bound`` of a point
    must appear in that point's cell, so the decision is exact for the
    bound even though the true distance is not computed for far points.
    """
    cell = 5.0
    grid = {}
    n = len(target_open)
    for i in range(n):
        ax, ay = target_open[i]
        bx, by = target_open[(i + 1) % n]
        min_x = math.floor((min(ax, bx) - bound) / cell)
        max_x = math.floor((max(ax, bx) + bound) / cell)
        min_y = math.floor((min(ay, by) - bound) / cell)
        max_y = math.floor((max(ay, by) + bound) / cell)
        for cx in range(int(min_x), int(max_x) + 1):
            for cy in range(int(min_y), int(max_y) + 1):
                grid.setdefault((cx, cy), []).append(i)
    worst = None
    for px, py in dense:
        key = (math.floor(px / cell), math.floor(py / cell))
        best = math.inf
        for i in grid.get(key, ()):
            ax, ay = target_open[i]
            bx, by = target_open[(i + 1) % n]
            d = _point_segment_distance(px, py, ax, ay, bx, by)
            if d < best:
                best = d
        if best > bound:
            testcase.fail(
                "point ({:.3f}, {:.3f}) is {:.3f} m from target polyline, "
                "exceeding {:.2f} m bound".format(px, py, best, bound))
        if worst is None or best < worst:
            worst = best
    return worst


class TestSourceParsingAndProjection(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with SOURCE_PATH.open(encoding="utf-8") as fh:
            cls.data = json.load(fh)
        cls.coords, cls.metadata = prepare.parse_geojson(cls.data)
        cls.projected = prepare.project_points(cls.coords)

    def test_input_count_and_closing_duplicate(self):
        self.assertEqual(len(self.coords), 171)
        self.assertEqual(self.coords[0], self.coords[-1])
        stripped = prepare.strip_closed_loop(self.projected)
        self.assertEqual(len(stripped), 170)
        # No consecutive duplicates, cyclically.
        for i in range(len(stripped)):
            self.assertNotEqual(stripped[i], stripped[(i + 1) % len(stripped)])

    def test_metadata_length(self):
        self.assertEqual(self.metadata.get("length"), 4309)

    def test_finite_numbers(self):
        for lon, lat in self.coords:
            self.assertTrue(math.isfinite(lon))
            self.assertTrue(math.isfinite(lat))

    def test_first_two_projected_positions_bounds_area_length(self):
        self.assertAlmostEqual(self.projected[0][0], 32.809, delta=0.02)
        self.assertAlmostEqual(self.projected[0][1], -253.681, delta=0.02)
        self.assertAlmostEqual(self.projected[1][0], -194.395, delta=0.02)
        self.assertAlmostEqual(self.projected[1][1], -194.969, delta=0.02)
        xs = [p[0] for p in self.projected]
        ys = [p[1] for p in self.projected]
        self.assertAlmostEqual(min(xs), -263.30, delta=0.05)
        self.assertAlmostEqual(max(xs), 786.0, delta=0.05)
        self.assertAlmostEqual(min(ys), -318.0, delta=0.05)
        self.assertAlmostEqual(max(ys), 344.86, delta=0.05)
        self.assertLess(prepare.signed_area2(self.projected), 0.0)
        self.assertAlmostEqual(
            prepare.polyline_length(self.projected), 4302.54, delta=1.0)

    def test_wrong_types_rejected(self):
        def mutated(fn):
            data = copy.deepcopy(self.data)
            coords = data["features"][0]["geometry"]["coordinates"]
            fn(coords)
            return data

        cases = [
            ("string coordinate",
             mutated(lambda c: c.__setitem__(0, ["-46.699905", -23.703744]))),
            ("boolean coordinate",
             mutated(lambda c: c.__setitem__(1, [True, -23.705785]))),
            ("null coordinate",
             mutated(lambda c: c.__setitem__(1, [None, -23.705785]))),
            ("NaN coordinate",
             mutated(lambda c: c.__setitem__(1, [float("nan"), -23.705785]))),
            ("infinite coordinate",
             mutated(lambda c: c.__setitem__(1, [float("inf"), -23.705785]))),
            ("three-element position",
             mutated(lambda c: c.__setitem__(1, [-46.699329, -23.705785, 765.0]))),
            ("one-element position",
             mutated(lambda c: c.__setitem__(1, [-46.699329]))),
            ("latitude out of range",
             mutated(lambda c: c.__setitem__(1, [-46.699329, -123.0]))),
            ("unclosed LineString",
             mutated(lambda c: c.pop())),
            ("position not a list",
             mutated(lambda c: c.__setitem__(1, "not-a-position"))),
        ]
        for label, data in cases:
            with self.subTest(case=label):
                with self.assertRaises(ValueError):
                    prepare.parse_geojson(data)

        structural = [
            ("root not an object", [-46.699905, -23.703744]),
            ("unsupported root type", {"type": "Point",
                                       "coordinates": [-46.699905, -23.703744]}),
            ("no features", {"type": "FeatureCollection", "features": []}),
        ]
        feature = copy.deepcopy(self.data["features"][0])
        structural.append(("two features", {
            "type": "FeatureCollection", "features": [feature, feature]}))
        multi = copy.deepcopy(self.data)
        multi["features"][0]["geometry"] = {
            "type": "MultiLineString",
            "coordinates": [multi["features"][0]["geometry"]["coordinates"]]}
        structural.append(("MultiLineString geometry", multi))
        for label, data in structural:
            with self.subTest(case=label):
                with self.assertRaises(ValueError):
                    prepare.parse_geojson(data)

    def test_reversed_fixture_rejected_as_mirrored(self):
        data = copy.deepcopy(self.data)
        coords = data["features"][0]["geometry"]["coordinates"]
        data["features"][0]["geometry"]["coordinates"] = list(reversed(coords))
        lonlat, _ = prepare.parse_geojson(data)  # parses, but is mirrored
        projected = prepare.project_points(lonlat)
        self.assertGreater(prepare.signed_area2(projected), 0.0)
        with self.assertRaisesRegex(ValueError, "mirrored"):
            prepare.build_outputs(data)


class TestSmoothingAndCenterline(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.circuit, cls.centerline, cls.info = build_once()
        cls.points = cls.centerline["points"]
        cls.length = cls.centerline["lengthM"]
        cls.samples_xy = [(p["x"], p["y"]) for p in cls.points]

    def test_circuit_metadata_contract(self):
        self.assertEqual(self.circuit["version"], 1)
        self.assertEqual(self.circuit["id"], "interlagos")
        self.assertIn("Interlagos", self.circuit["name"])
        self.assertEqual(self.circuit["sourceRevision"],
                         "fda4a2f74728fa033c81ba8d3b628966a4a095d2")
        self.assertEqual(self.circuit["sourceLengthM"], 4309)
        self.assertAlmostEqual(self.circuit["pathLengthM"], self.length,
                               delta=1e-9)
        self.assertEqual(self.circuit["viewBox"], [-400, -470, 1320, 970])
        self.assertEqual(self.circuit["pivot"], [0, 0])
        self.assertEqual(self.circuit["sampleCount"], 2048)
        self.assertEqual(self.circuit["art"], "site.png")

    def test_sample_count_unique_seam_and_equal_arc(self):
        self.assertEqual(self.centerline["version"], 1)
        self.assertEqual(len(self.points), 2048)
        self.assertNotEqual(self.samples_xy[0], self.samples_xy[-1])
        ds = self.length / 2048
        for i, p in enumerate(self.points):
            self.assertAlmostEqual(p["progress"], i / 2048, delta=1e-12)
            self.assertAlmostEqual(p["distance"], i * ds, delta=1e-6)
        # Last sample plus one step wraps exactly to the seam (length L).
        self.assertAlmostEqual(self.points[-1]["distance"] + ds, self.length,
                               delta=1e-6)

    def test_no_zero_length_edges_including_closing_segment(self):
        n = len(self.samples_xy)
        chords = []
        for i in range(n):
            ax, ay = self.samples_xy[i]
            bx, by = self.samples_xy[(i + 1) % n]
            chords.append(math.hypot(bx - ax, by - ay))
        self.assertTrue(all(c > 0.0 for c in chords),
                        "zero-length edge (closing segment included)")
        ds = self.length / 2048
        self.assertTrue(all(c <= ds * (1.0 + 1e-6) + 1e-9 for c in chords))
        self.assertTrue(all(c >= 0.8 * ds for c in chords))
        # Smoothed dense polyline likewise has no zero-length edges.
        smoothed = self.info["smoothed"]
        for i in range(len(smoothed)):
            ax, ay = smoothed[i]
            bx, by = smoothed[(i + 1) % len(smoothed)]
            self.assertGreater(math.hypot(bx - ax, by - ay), 0.0)

    def test_progress_and_time_strictly_increasing(self):
        progress = [p["progress"] for p in self.points]
        times = [p["timeFraction"] for p in self.points]
        distances = [p["distance"] for p in self.points]
        for seq in (progress, times, distances):
            for a, b in zip(seq, seq[1:]):
                self.assertLess(a, b)
        self.assertEqual(times[0], 0.0)
        self.assertTrue(all(0.0 <= t < 1.0 for t in times))
        self.assertGreater(times[-1], 0.9)

    def test_headings_normals_curvature(self):
        for p in self.points:
            self.assertTrue(math.isfinite(p["heading"]))
            self.assertTrue(math.isfinite(p["curvature"]))
            nx, ny = p["normalX"], p["normalY"]
            self.assertGreater(math.hypot(nx, ny), 0.0)
            self.assertAlmostEqual(math.hypot(nx, ny), 1.0, delta=1e-9)
            self.assertAlmostEqual(nx, -math.sin(p["heading"]), delta=1e-9)
            self.assertAlmostEqual(ny, math.cos(p["heading"]), delta=1e-9)
        curvatures = [p["curvature"] for p in self.points]
        self.assertLess(min(curvatures), 0.0)
        self.assertGreater(max(curvatures), 0.0)

    def test_speeds_positive_and_bounded(self):
        speeds = [p["speedMultiplier"] for p in self.points]
        self.assertTrue(all(s > 0.0 for s in speeds))
        self.assertTrue(all(0.72 <= s <= 1.0 for s in speeds))
        self.assertAlmostEqual(max(speeds), 1.0, delta=1e-9)
        self.assertLess(min(speeds), 0.95)

    def test_last_segment_joins_first(self):
        ax, ay = self.samples_xy[-1]
        bx, by = self.samples_xy[0]
        closing = math.hypot(bx - ax, by - ay)
        ds = self.length / 2048
        self.assertGreater(closing, 0.8 * ds)
        self.assertLessEqual(closing, ds * (1.0 + 1e-6) + 1e-9)

    def test_seam_anchored_at_source_start(self):
        original = self.info["original"]
        sx, sy = self.samples_xy[0]
        ox, oy = original[0]
        self.assertLessEqual(math.hypot(sx - ox, sy - oy), 2.0)
        # Heading at the seam roughly follows the first source segment.
        first_dx = original[1][0] - original[0][0]
        first_dy = original[1][1] - original[0][1]
        # Segment before the seam (cyclic) also points roughly the same way.
        prev_dx = original[0][0] - original[-1][0]
        prev_dy = original[0][1] - original[-1][1]
        expected = math.atan2(first_dy + prev_dy, first_dx + prev_dx)
        self.assertLess(abs(wrap_pi(self.points[0]["heading"] - expected)), 0.5)

    def test_within_2m_of_source_in_both_directions(self):
        original = self.info["original"]
        smoothed = self.info["smoothed"]
        assert_dense_within_bound(
            self, _dense_points(original, step=1.0), smoothed, bound=2.0)
        assert_dense_within_bound(
            self, _dense_points(smoothed, step=1.0), original, bound=2.0)
        # Resampled output must also stay within bound of the source.
        assert_dense_within_bound(
            self, _dense_points(self.samples_xy, step=1.0), original, bound=2.0)
        self.assertLess(prepare.signed_area2(smoothed), 0.0)
        self.assertLess(self.length, self.info["rawLengthM"])
        self.assertGreater(self.length, self.info["rawLengthM"] - 100.0)

    def test_deterministic_rebuild(self):
        circuit2, centerline2, _ = build_once()
        self.assertEqual(self.circuit, circuit2)
        self.assertEqual(self.centerline, centerline2)

    def test_diagnostic_svg_content_and_determinism(self):
        svg1 = prepare.render_diagnostic_svg(
            self.info["original"], self.info["smoothed"], self.points,
            self.length)
        svg2 = prepare.render_diagnostic_svg(
            self.info["original"], self.info["smoothed"], self.points,
            self.length)
        self.assertEqual(svg1, svg2)
        self.assertIn('id="start-seam"', svg1)
        self.assertIn('id="pivot"', svg1)
        self.assertIn('id="sample-markers"', svg1)
        self.assertEqual(svg1.count('class="sample-marker"'), 32)
        self.assertGreaterEqual(svg1.count('class="progression-arrow"'), 8)
        self.assertIn("2048", svg1)


class TestValidateGeometry(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.circuit, cls.centerline, cls.info = build_once()

    def fresh(self):
        return copy.deepcopy(self.circuit), copy.deepcopy(self.centerline)

    def test_valid_data_passes_and_reports(self):
        report = validate.validate_data(*self.fresh())
        self.assertEqual(report["sampleCount"], 2048)
        self.assertAlmostEqual(report["lengthM"], self.centerline["lengthM"],
                               delta=1e-9)
        self.assertLess(report["signedArea2"], 0.0)
        self.assertGreater(report["closingSegmentM"], 0.0)
        self.assertEqual(report["segmentCount"], 2048)  # incl. closing segment

    def test_wrong_version_rejected(self):
        circuit, centerline = self.fresh()
        circuit["version"] = 2
        with self.assertRaisesRegex(ValueError, "circuit.*version"):
            validate.validate_data(circuit, centerline)
        circuit, centerline = self.fresh()
        centerline["version"] = 99
        with self.assertRaisesRegex(ValueError, "centerline.*version"):
            validate.validate_data(circuit, centerline)

    def test_mismatched_sample_count_rejected(self):
        circuit, centerline = self.fresh()
        centerline["points"].pop()
        with self.assertRaisesRegex(ValueError, "sample count"):
            validate.validate_data(circuit, centerline)
        circuit, centerline = self.fresh()
        circuit["sampleCount"] = 1024
        with self.assertRaisesRegex(ValueError, "sampleCount|sample count"):
            validate.validate_data(circuit, centerline)

    def test_nan_and_nonfinite_rejected(self):
        circuit, centerline = self.fresh()
        centerline["points"][7]["speedMultiplier"] = float("nan")
        with self.assertRaisesRegex(ValueError, "finite"):
            validate.validate_data(circuit, centerline)
        circuit, centerline = self.fresh()
        centerline["points"][7]["x"] = float("inf")
        with self.assertRaisesRegex(ValueError, "finite"):
            validate.validate_data(circuit, centerline)

    def test_zero_normal_rejected(self):
        circuit, centerline = self.fresh()
        centerline["points"][3]["normalX"] = 0.0
        centerline["points"][3]["normalY"] = 0.0
        with self.assertRaisesRegex(ValueError, "zero normal"):
            validate.validate_data(circuit, centerline)

    def test_discontinuity_rejected(self):
        circuit, centerline = self.fresh()
        centerline["points"][100]["y"] += 50.0
        with self.assertRaisesRegex(ValueError, "discontinuity"):
            validate.validate_data(circuit, centerline)

    def test_closing_segment_discontinuity_rejected(self):
        circuit, centerline = self.fresh()
        centerline["points"][-1]["x"] += 50.0
        with self.assertRaisesRegex(ValueError, "discontinuity"):
            validate.validate_data(circuit, centerline)

    def test_self_intersection_including_closing_segment(self):
        # Closing segment (15,5)->(0,0) crosses segment 1 (5,-5)->(5,15);
        # no other non-adjacent pair intersects.
        bow = [(0.0, 0.0), (5.0, -5.0), (5.0, 15.0), (15.0, 15.0), (15.0, 5.0)]
        hit = validate.find_self_intersection(bow)
        self.assertIsNotNone(hit)
        self.assertIn(1, hit)
        self.assertIn(4, hit)  # segment 4 is the closing segment

    def test_no_self_intersection_in_valid_data(self):
        pts = [(p["x"], p["y"]) for p in self.centerline["points"]]
        self.assertIsNone(validate.find_self_intersection(pts))

    def test_malformed_files_cli_reports_specific_reason(self):
        circuit, centerline = self.fresh()
        centerline["points"][5]["curvature"] = float("nan")
        with tempfile.TemporaryDirectory() as tmp:
            cpath = Path(tmp) / "circuit.json"
            lpath = Path(tmp) / "centerline.json"
            cpath.write_text(json.dumps(circuit), encoding="utf-8")
            # allow_nan emits a bare NaN token in the JSON text.
            lpath.write_text(json.dumps(centerline), encoding="utf-8")
            proc = subprocess.run(
                [sys.executable, str(TOOLS / "validate_geometry.py"),
                 str(cpath), str(lpath)],
                cwd=str(ROOT), capture_output=True, text=True, timeout=120)
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("NaN", proc.stderr + proc.stdout)

    def test_malformed_sample_count_cli(self):
        circuit, centerline = self.fresh()
        centerline["points"] = centerline["points"][:100]
        with tempfile.TemporaryDirectory() as tmp:
            cpath = Path(tmp) / "circuit.json"
            lpath = Path(tmp) / "centerline.json"
            cpath.write_text(json.dumps(circuit), encoding="utf-8")
            lpath.write_text(json.dumps(centerline), encoding="utf-8")
            proc = subprocess.run(
                [sys.executable, str(TOOLS / "validate_geometry.py"),
                 str(cpath), str(lpath)],
                cwd=str(ROOT), capture_output=True, text=True, timeout=120)
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("sample count", proc.stderr + proc.stdout)

    def test_valid_files_cli_passes(self):
        circuit, centerline = self.fresh()
        with tempfile.TemporaryDirectory() as tmp:
            cpath = Path(tmp) / "circuit.json"
            lpath = Path(tmp) / "centerline.json"
            cpath.write_text(json.dumps(circuit), encoding="utf-8")
            lpath.write_text(json.dumps(centerline), encoding="utf-8")
            proc = subprocess.run(
                [sys.executable, str(TOOLS / "validate_geometry.py"),
                 str(cpath), str(lpath)],
                cwd=str(ROOT), capture_output=True, text=True, timeout=120)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("VALID", proc.stdout)

    @unittest.skipUnless(
        (CIRCUIT_DIR / "centerline.json").exists()
        and (CIRCUIT_DIR / "circuit.json").exists(),
        "generated files not present yet (run tools/prepare_circuit.py)")
    def test_generated_files_on_disk_validate(self):
        report = validate.validate_files(
            CIRCUIT_DIR / "circuit.json", CIRCUIT_DIR / "centerline.json")
        self.assertEqual(report["sampleCount"], 2048)
        with (CIRCUIT_DIR / "centerline.json").open(encoding="utf-8") as fh:
            on_disk = json.load(fh)
        self.assertEqual(on_disk["lengthM"], self.centerline["lengthM"])


if __name__ == "__main__":
    unittest.main()
