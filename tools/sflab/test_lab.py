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

    def test_packet_loss_and_wake(self):
        """Run the actual send gate with a fake transport at 100 calls per second."""
        import os
        import subprocess
        src = CHIP.read_text()
        gate = src[src.index("local SEND = "):src.index("    SEND.t, ST.t = t, t")]
        harness = """
local ST = {drive=false, mode=0, vx=0, vy=0, vz=0}
local M_GROUND = 0
local bytes = 400
local net = {getBytesLeft=function() return bytes end}
"""
        check = """
    SEND.t = t
    return true
end
local sends={}
for i=1,250 do
    if sendSnap(i/100) then sends[#sends+1]=i end
end
-- Simulate losing the second heartbeat.
assert(sends[3]-sends[1]==GAP)
-- Begin moving 100 ms after the previous send.
ST.drive=true
bytes=399
assert(not sendSnap(SEND.t+0.1))
bytes=400
assert(sendSnap(SEND.t+0.1))
assert(not sendSnap(SEND.t+0.02))
assert(sendSnap(SEND.t+0.05))
"""
        for snippet, gap in [(gate,100), (edit(gate,LINE,LINE[:-3]+"0.75"),150)]:
            subprocess.run([os.environ.get("SFSIM_LUA","luajit"),"-"],
                           input=harness+snippet+check.replace("GAP",str(gap)),
                           text=True,check=True,timeout=10)
