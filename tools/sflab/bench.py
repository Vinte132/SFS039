"""Paired LuaJIT experiments. Original chips stay read-only."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "sfsim-iterate/scripts"
CHIP = ROOT / "chips/gman/gman.txt"
LINE = "local every = (t - SEND.lastMove < 0.5) and (1 / 25) or 0.5"
CASES = [CHIP.parent / f"{n}.json" for n in ("drive", "combo", "punch_wall", "stress")]
CASES += sorted((ROOT / "scores/gman").glob("*.json"))


def edit(text, old, new):
    if text.count(old) != 1:
        raise ValueError("Source changed. Review the experiment before running.")
    return text.replace(old, new)


def simulate(text, case, folder):
    lua = os.environ.get("SFSIM_LUA") or shutil.which("luajit")
    if not lua:
        raise RuntimeError("Set SFSIM_LUA to a LuaJIT executable")
    entry = folder / "pilot.txt"
    entry.write_text(text)
    cmd = [sys.executable, str(SCRIPTS / "sfsim.py"), "run", str(entry),
           "--no-story", "--no-frames", "-o", str(folder / "output")]
    cmd += ["-s", str(case)] if isinstance(case, Path) else ["-d","11","--fps",str(case)]
    proc = subprocess.run(cmd, env=dict(os.environ, SFSIM_LUA=lua),
                          capture_output=True, timeout=100, text=True)
    path = folder / "output/report.json"
    if not path.exists():
        raise RuntimeError(proc.stderr[-500:])
    r = json.loads(path.read_text())
    if not r["stats"]["lua"].startswith("LuaJIT"):
        raise ValueError("LuaJIT required")
    net = r.get("net", {}).get("gm_st", {})
    return dict(ok=proc.returncode == 0 and not r.get("errors") and not r.get("sim_failure"),
                lua=r["stats"]["lua"], ticks=r["stats"]["ticks"], errors=r.get("errors", []),
                warnings=r.get("warnings", []), checks=r.get("expect"), probes=r.get("probes"),
                msgs=net.get("msgs", 0), bytes=net.get("bytes", 0),
                telemetry=[row for row in r.get("prints", []) if "SFLAB " in str(row) or not isinstance(case, Path)])


def bench(dynamic=None):
    src = (dynamic or CHIP).read_text()
    if dynamic:
        base = edit(src, "report=false, period=", "report=true, period=")
        base = edit(base, "C.report and OWNER", "C.report and viewer==owner()")
        trial = edit(base, "targetHz=40", "targetHz=30")
        cases = [30, 60, 120]
    else:
        base, trial = src, edit(src, LINE, LINE[:-3] + "0.75")
        cases = CASES
        if len(cases) < 14:
            raise ValueError("Regression cases missing")
    pairs = {}
    for case in cases:
        name = case.stem if isinstance(case, Path) else str(case)
        pairs[name] = {}
        for label, code in (("base",base), ("trial",trial)):
            with tempfile.TemporaryDirectory() as folder:
                pairs[name][label] = simulate(code, case, Path(folder))
    totals = {k:sum(p[k]["bytes"] for p in pairs.values()) for k in ("base","trial")}
    passed = all(r["ok"] for pair in pairs.values() for r in pair.values())
    if dynamic:
        passed = passed and all(any("Tidal " in str(line) for line in r["telemetry"])
                                for pair in pairs.values() for r in pair.values())
    else:
        passed = passed and totals["base"] > 0 and all(
            p["base"]["probes"] == p["trial"]["probes"] and
            len(p["trial"]["warnings"]) <= len(p["base"]["warnings"])
            for p in pairs.values())
    return dict(source=hashlib.sha256(src.encode()).hexdigest(), cases=pairs,
                passed=passed, snapshot_bytes=totals)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("output", type=Path)
    p.add_argument("--dynamic", type=Path)
    args = p.parse_args()
    report = bench(args.dynamic)
    args.output.write_text(json.dumps(report, indent=2))
    print(report["passed"], report["snapshot_bytes"])
    sys.exit(0 if report["passed"] else 1)
