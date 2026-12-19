"""Asset regressions that can survive a successful rasterizer exit."""
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from unittest.mock import patch

from tools import generate_track as track
from tools import render_assets as art


class Artwork(unittest.TestCase):
    def test_paints_are_not_fragment_references(self):
        shape = ET.fromstring('<path fill="#eee" stroke="#abcdef" clip-path="url(#edge)"/>')
        art.namespace_ids_and_refs(shape, "map")
        self.assertEqual(shape.get("fill"), "#eee")
        self.assertEqual(shape.get("stroke"), "#abcdef")
        self.assertEqual(shape.get("clip-path"), "url(#map-edge)")

    def test_merge_preserves_registration_and_independent_definitions(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(art, "ASSETS", Path(tmp)):
            for layer in art.LAYERS:
                (Path(tmp) / f"{layer}.svg").write_text(f'''
                    <svg xmlns="{art.SVG_NS}" viewBox="{art.VIEWBOX}" transform="translate(3 4)">
                    <defs><path id="a" d="M0 0L10 0"/></defs>
                    <use href="#a"/></svg>''')
            root = ET.parse(art.merge_layers()).getroot()
            outlines = {node.get("id") for node in root.iter(f"{{{art.SVG_NS}}}path")}
            self.assertEqual(len(outlines), 5)
            groups = root.findall(f"{{{art.SVG_NS}}}g")
            self.assertEqual([g.get("data-layer") for g in groups], list(art.LAYERS))
            for g in groups:
                self.assertEqual(g.get("transform"), "translate(3 4)")
                self.assertIn(g.find("{*}use").get("href")[1:], outlines)
            (Path(tmp) / "track.svg").write_text('<svg viewBox="0 0 1 1"/>')
            with self.assertRaisesRegex(ValueError, "track.svg viewBox"):
                art.merge_layers()

    def test_track_has_two_closed_loops_without_a_cut_at_the_seam(self):
        points = track.load_points()
        for extra in (0, 5):
            ribbon = track.ribbon_d(points, track.smoothed_curvature(points), extra)
            self.assertEqual(ribbon.count("Z"), 2)
            # A backward segment on a tight inside edge folds the ribbon.
            for loop in ribbon.strip().split("Z")[:2]:
                edge = [tuple(map(float, xy.split(",")))
                        for xy in loop.strip()[1:].split(" L")]
                for i, (x, y) in enumerate(edge):
                    nx, ny = edge[(i + 1) % len(edge)]
                    j = i * len(points) // len(edge)
                    a, b = points[j], points[(j + len(points) // len(edge)) % len(points)]
                    self.assertGreater((nx-x)*(b["x"]-a["x"]) + (ny-y)*(b["y"]-a["y"]),
                                       0, f"edge folds near sample {j}")
