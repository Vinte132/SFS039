#!/usr/bin/env python3
"""Proof tests for sfsim audit items 1-3 (specs/sfsim_upgrades.md). Prints PASS/FAIL per item.

  python3 tests/test_cpu.py [--sim path/to/sfsim.py]

1 gc        Lua GC outside chip CPU: same work every tick -> tick max < 3x tick avg (3 runs);
            one call that allocates 3 M tables keeps the sim under 100 MB RSS (cap on the paused GC).
2 negcharge charged engine calls never make CPU go down: every hook avg >= 0 and tick avg > 0,
            for 200 find.byClass/tick and 300 setPos+setAngles/tick, on all 4 CPU profiles.
3 optcfg    opt and sweep keep the scenario cfg and --set (merge with --param, not replace).
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CPU = os.path.join(HERE, "cpu")
DEFAULT_SIM = os.path.join(os.path.dirname(HERE), "scripts", "sfsim.py")
PROFILES = ("dedicated", "public", "x64", "singleplayer")


def run(sim, chip, scen, td, extra=()):
    out = os.path.join(td, "out")
    p = subprocess.run([sys.executable, sim, "run", chip, "-s", scen, "--no-story", "--no-frames", "-o", out, *extra],
                       capture_output=True, text=True, timeout=300)
    rep = json.load(open(os.path.join(out, "report.json")))
    server = next(c for c in rep["cpu"] if c["inst"] == "server")
    return {h[0]: (h[1], h[2], h[3]) for h in server["hot"]}, p.stdout


def maxrss_mb(cmd):
    code = ("import resource,subprocess,sys;subprocess.run(sys.argv[1:],capture_output=True);"
            "print(resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)")
    p = subprocess.run([sys.executable, "-c", code, *cmd], capture_output=True, text=True, timeout=300)
    return int(p.stdout.strip()) / 1024


def scen(td, name, d):
    path = os.path.join(td, name)
    json.dump(d, open(path, "w"))
    return path


def test_gc(sim, td):
    ok, lines = True, []
    s = scen(td, "gc.json", {"duration": 2, "cpu_profile": "dedicated", "cpu_server": 10})
    for i in range(3):
        hot, _ = run(sim, os.path.join(CPU, "gc_alloc_tick.txt"), s, td)
        avg, mx, _ = hot["tick"]
        good = avg > 0 and mx < 3 * avg
        ok &= good
        lines.append(f"  gc_alloc_tick run {i + 1}: tick avg {avg}us max {mx}us ratio {mx / max(avg, 1):.2f} (need < 3) {'ok' if good else 'BAD'}")
    s2 = scen(td, "gcb.json", {"duration": 1, "cpu_profile": "public", "cpu_server": 10})
    mb = maxrss_mb([sys.executable, sim, "run", os.path.join(CPU, "gc_alloc_burst.txt"), "-s", s2, "--no-story", "--no-frames",
                    "-o", os.path.join(td, "out")])
    good = mb < 100
    ok &= good
    lines.append(f"  gc_alloc_burst: max RSS {mb:.0f} MB (need < 100) {'ok' if good else 'BAD'}")
    return ok, lines


def test_negcharge(sim, td):
    ok, lines = True, []
    for prof in PROFILES:
        s = scen(td, f"n_{prof}.json", {"duration": 1, "cpu_profile": prof, "cpu_server": 10})
        for chip in ("neg_find.txt", "neg_holo.txt"):
            hot, _ = run(sim, os.path.join(CPU, chip), s, td)
            bad = [f"{k} {v[0]}us" for k, v in hot.items() if v[0] < 0 or v[1] < 0]
            good = not bad and hot.get("tick", (0,))[0] > 0
            ok &= good
            lines.append(f"  {prof:12s} {chip:13s} tick avg {hot.get('tick', ('-',))[0]}us max {hot.get('tick', ('', '-'))[1]}us"
                         + (f" negative: {', '.join(bad)}" if bad else "") + (" ok" if good else " BAD"))
    return ok, lines


def test_optcfg(sim, td):
    ok, lines = True, []
    chip, s = os.path.join(CPU, "opt_cfg.txt"), os.path.join(CPU, "opt_cfg.json")
    for cmd, param in (("opt", "tune=5:6"), ("sweep", "tune=5,6")):
        p = subprocess.run([sys.executable, sim, cmd, chip, "-s", s, "--param", param, "--set", "setk=7", "--no-story", "--no-frames",
                            "-o", os.path.join(td, "o_" + cmd)], capture_output=True, text=True, timeout=300)
        m = re.search(r"feasible \(0 errors\): (\d+)/(\d+)", p.stdout)
        err = re.search(r"error x\d+: (.*)", p.stdout)
        good = bool(m) and m.group(1) == m.group(2) and int(m.group(2)) > 0
        ok &= good
        lines.append(f"  {cmd} --param {param} --set setk=7: feasible {m.group(1) + '/' + m.group(2) if m else '?'}"
                     + (f" ({err.group(1)})" if err else "") + (" ok" if good else " BAD"))
    return ok, lines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sim", default=DEFAULT_SIM)
    ap.add_argument("--only", choices=("gc", "negcharge", "optcfg"))
    a = ap.parse_args()
    fails = 0
    with tempfile.TemporaryDirectory() as td:
        for name, fn in (("gc", test_gc), ("negcharge", test_negcharge), ("optcfg", test_optcfg)):
            if a.only and a.only != name:
                continue
            ok, lines = fn(os.path.abspath(a.sim), td)
            print(f"{'PASS' if ok else 'FAIL'} {name}")
            print("\n".join(lines))
            fails += not ok
    print(f"sim {a.sim}: {fails} item(s) failed")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
