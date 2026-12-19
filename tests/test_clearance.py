import unittest
from tools import validate_geometry as geo


class Clearance(unittest.TestCase):
    def test_segment_rectangle_distance(self):
        box = (0, 0, 100, 80)
        self.assertEqual(geo.segment_distance((-10, 40), (110, 40), box), 0)
        self.assertEqual(geo.segment_distance((-10, 92), (110, 92), box), 12)
        self.assertEqual(geo.segment_distance((103, 84), (110, 91), box), 5)
        self.assertAlmostEqual(geo.segment_distance((90, 100), (120, 70), box), 50**.5)
