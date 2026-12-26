import json
from pathlib import Path
import tempfile
import unittest

from bench import CHIP, LINE, CASES, edit, simulate
from review import collect, ROLES, evidence


class LabTests(unittest.TestCase):
    def test_fail_closed(self):
        for source in ("", LINE + LINE):
            with self.assertRaises(ValueError):
                edit(source, LINE, "")
        with self.assertRaises(ValueError):
            evidence(json.dumps({"source":"wrong"}).encode())

    def test_reviews(self):
        rows = [dict(role=r, key="rev", answer="risk") for r in ROLES]
        self.assertEqual(len(collect(rows, "rev")), 4)
        for bad in [rows[:-1], rows+rows[:1], [dict(rows[0],key="old")]+rows[1:]]:
            with self.assertRaises(ValueError):
                collect(bad, "rev")

    def test_instrumented_drive(self):
        sampler = Path(__file__).with_name("telemetry.txt").read_text().splitlines()[2:]
        code = CHIP.read_text() + "\n" + "\n".join(sampler)
        with tempfile.TemporaryDirectory() as tmp:
            result = simulate(code, CASES[0], Path(tmp))
        self.assertTrue(result["ok"], result["errors"])
        samples = [row for row in result["telemetry"] if "SFLAB " in str(row)]
        self.assertGreaterEqual(len(samples),2)
        self.assertEqual({s[1] for s in samples}, {"client:Owner"})
