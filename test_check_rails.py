import unittest
from io import StringIO

from check_rails import check

HEADER = "rail,nominal_v,tolerance_v,measured_v\n"


class VoltageTests(unittest.TestCase):
    def test_inclusive_limits(self):
        for value in ("3.20", "3.30", "3.40"):
            self.assertTrue(check(StringIO(HEADER + f"VCC,3.3,0.1,{value}"))[0][-1])

    def test_outside_limits(self):
        readings = check(StringIO(HEADER + "A,3.3,0.1,3.199\nB,3.3,0.1,3.401"))
        self.assertEqual([r[-1] for r in readings], [False, False])

    def test_bad_inputs(self):
        for line in ("", "V,3,-1,3", "V,3,1,NaN", "V,3,1,inf", "V,3,1,", ",3,1,3", "V,3"):
            with self.subTest(line=line), self.assertRaises(ValueError):
                check(StringIO(HEADER + line))

    def test_missing_header(self):
        with self.assertRaises(ValueError):
            check(StringIO("V,3,1,3"))
