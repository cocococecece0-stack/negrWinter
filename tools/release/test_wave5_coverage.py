"""Run from repo root: python3 -m unittest discover -s tools/release -p test_wave5_coverage.py"""
import unittest
from wave5 import INTERIORS, interior_report


class Coverage(unittest.TestCase):
    visits = "\n".join("ROOM " + room + " (0, 0, 0)" for room in sorted(INTERIORS))
    report = "INTERIOR_ROUTES rooms=17 inputs=94 seats=13 checks=979 fails=0"

    def test_baseline_and_added_object_ids(self):
        for n in (954, 979, 1000):
            self.assertTrue(interior_report(self.visits + "\n" + self.report.replace("979", str(n))))

    def test_rejects_wrong_room_even_at_correct_count(self):
        for other in ("xinhai/99", "aurelia/1"):
            self.assertFalse(interior_report(self.visits.replace("xinhai/tea", other) + "\n" + self.report))

    def test_requires_one_unambiguous_summary_and_minimums(self):
        for log in ("", self.report + "\n" + self.report, self.report.replace("979", "953"),
                    self.report.replace("17", "16"), self.report.replace("94", "93"),
                    self.report.replace("13", "12"), self.report.replace("fails=0", "fails=1")):
            self.assertFalse(interior_report(self.visits + "\n" + log))
