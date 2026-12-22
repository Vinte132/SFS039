#!/usr/bin/env python3
"""Proof tests for sfsim audit items 4-5 (specs/sfsim_upgrades.md). Prints PASS/FAIL per item.

  python3 tests/test_render.py [--sim path/to/sfsim.py] [--only reset|guards]

4 reset   SF prepareRender (libs_cl/render.lua:565) sets color white and no material before every render
          hook. render/colorleak.txt: predrawhud and the last drawhud leave a color and a material;
          drawhud must read 255,255,255,255 on frames 1-3, and its first drawTexturedRect must have no
          texture ("__notex") on every captured frame.
5 guards  render/guards.txt: each render.* function that SF a631274 guards with isRendering throws SF's
          exact text from the main chunk; inside drawhud the audit's setters run without error.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RD = os.path.join(HERE, "render")
DEFAULT_SIM = os.path.join(os.path.dirname(HERE), "scripts", "sfsim.py")
SCEN = {"duration": 0.5, "players": 1}


def run(sim, chip, td):
    s = os.path.join(td, "scen.json")
    json.dump(SCEN, open(s, "w"))
    out = os.path.join(td, "out")
    subprocess.run([sys.executable, sim, "run", chip, "-s", s, "--no-story", "--no-frames", "-o", out],
                   capture_output=True, text=True, timeout=120)
    rep = json.load(open(os.path.join(out, "report.json")))
    return [p[2] for p in rep.get("prints", [])], rep


# The material has no getter in SF; it is only visible in the display list. --no-frames turns capture off,
# so this runs the sim's own engine (same job builder, no story, no files) with capture on and reads the ops.
FRAMES = r"""
import json, sys
sys.path.insert(0, sys.argv[1])
import sfsim
files, entry, root = sfsim.load_chip(sys.argv[2])
job = sfsim.build_job(type("A", (), {"scenario": sys.argv[3]})(), files, entry)
rep = sfsim.run_full(sfsim.find_lua(True), job)
print(json.dumps([[f.get("t"), f.get("inst"), {k: (s.get("ops") or [])[:1] for k, s in f.get("surfaces", {}).items()}]
                  for f in rep.get("frames", [])]))
"""


def first_ops(sim, chip, td):
    s = os.path.join(td, "scen_f.json")
    json.dump(SCEN, open(s, "w"))
    p = subprocess.run([sys.executable, "-c", FRAMES, os.path.dirname(os.path.abspath(sim)), chip, s],
                       capture_output=True, text=True, timeout=120)
    return json.loads(p.stdout.strip().splitlines()[-1])


def test_reset(sim, td):
    chip = os.path.join(RD, "colorleak.txt")
    prints, rep = run(sim, chip, td)
    ok, lines = True, []
    for n in (1, 2, 3):
        got = next((p.split(" ", 1)[1] for p in prints if p.startswith(f"FRAME{n} ")), "none")
        good = got == "255,255,255,255"
        ok &= good
        lines.append(f"  color at drawhud start, frame {n}: {got} (need 255,255,255,255) {'ok' if good else 'BAD'}")
    frames = [f for f in first_ops(sim, chip, td) if "hud" in f[2]]
    texs = [(f[2]["hud"][0].get("tex") if f[2]["hud"] else "no op") for f in frames]
    good = bool(texs) and all(t == "__notex" for t in texs)
    ok &= good
    lines.append(f"  material at drawhud start: first op tex on {len(texs)} captured frames = {sorted(set(map(str, texs)))}"
                 f" (need ['__notex']) {'ok' if good else 'BAD'}")
    errs = len(rep.get("errors", []))
    ok &= errs == 0
    lines.append(f"  chip errors: {errs} {'ok' if errs == 0 else 'BAD'}")
    return ok, lines


def test_guards(sim, td):
    prints, rep = run(sim, os.path.join(RD, "guards.txt"), td)
    ok, lines, bad, n = True, [], [], 0
    for p in prints:
        if p.startswith("G "):
            n += 1
            name, got, want = p[2:].split("|")
            # SF prepends "file:line: " (SF.Throw prependinfo); the text after it must match exactly
            if not (got == want or got.endswith(": " + want)):
                bad.append(f"{name}: got '{got}' want '{want}'")
    good = n > 0 and not bad
    ok &= good
    lines.append(f"  outside hooks: {n - len(bad)}/{n} guarded functions throw SF's exact text {'ok' if good else 'BAD'}")
    lines += [f"    {b}" for b in bad]
    inside = [p[3:] for p in prints if p.startswith("IN ")]
    ibad = [x for x in inside if not x.endswith("|ok")]
    good = len(inside) == 8 and not ibad
    ok &= good
    lines.append(f"  inside drawhud: {len(inside) - len(ibad)}/{len(inside)} calls ok (need 8/8) {'ok' if good else 'BAD'}"
                 + "".join(f"\n    {x}" for x in ibad))
    errs = len(rep.get("errors", []))
    ok &= errs == 0
    lines.append(f"  chip errors: {errs} {'ok' if errs == 0 else 'BAD'}")
    return ok, lines


TESTS = {"reset": test_reset, "guards": test_guards}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sim", default=DEFAULT_SIM)
    ap.add_argument("--only", choices=list(TESTS))
    a = ap.parse_args()
    fails = 0
    with tempfile.TemporaryDirectory() as td:
        for name, fn in TESTS.items():
            if a.only and a.only != name:
                continue
            ok, lines = fn(os.path.abspath(a.sim), td)
            fails += not ok
            print(("PASS " if ok else "FAIL ") + name)
            for line in lines:
                print(line)
    print(f"{fails} item(s) FAIL" if fails else "all items PASS")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
