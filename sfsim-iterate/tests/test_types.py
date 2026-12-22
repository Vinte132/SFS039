#!/usr/bin/env python3
"""Value types, json and timers against StarfallEx (tests/types/*.txt), and the sim farm scripts. Prints PASS/FAIL per item.

  python3 tests/test_types.py [--sim path/to/sfsim.py] [--farm path/to/.github/scripts]
"""
import argparse
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))


def chip(sim, name, secs):
    """The chip prints its own mismatches; no summary line (chip died) is a FAIL too."""
    p = subprocess.run([sys.executable, sim, "run", os.path.join(HERE, "types", name), "-d", str(secs), "-p", "1",
                        "--no-story", "--no-frames", "--json"], capture_output=True, text=True, timeout=60)
    i = p.stdout.find("{\n") if not p.stdout.startswith("{") else 0
    rep = json.JSONDecoder().raw_decode(p.stdout[p.stdout.index("{", max(i, 0)):])[0]
    lines = [x if isinstance(x, str) else str(x[-1]) for x in rep["prints"]]
    m = [re.match(r"checks (\d+) diffs (\d+)", x) for x in lines]
    m = next((x for x in m if x), None)
    bad = [x for x in lines if x.startswith("DIFF")] + ["error " + str(e)[:200] for e in rep["errors"]]
    if not m:
        bad.append("no summary line: the chip did not finish")
    return bad, m.group(0) if m else "?"


def farm(scripts):
    bad = []
    sp, mg = os.path.join(scripts, "shard_params.py"), os.path.join(scripts, "merge_shards.py")

    def items(spec, n):  # every value of the first param over all machines
        out = []
        for k in range(n):
            s = subprocess.run([sys.executable, sp, spec, str(k), str(n)], capture_output=True, text=True).stdout.strip()
            if s != "SKIP":
                val = shlex.split(s)[1].split("=", 1)[1]
                out += re.findall(r"\[[^\]]*\]|[^,]+", val)
        return sorted(out)
    for spec, n, want in (("a=[1,2,3],[4,5,6]", 2, ["[1,2,3]", "[4,5,6]"]), ("a=1,2,3", 5, ["1", "2", "3"]),
                          ("a=x,[1,2],y", 2, ["[1,2]", "x", "y"])):
        if items(spec, n) != want:
            bad.append(f"{spec} on {n} machines gives {items(spec, n)}, want {want}")

    def merge(rows):
        with tempfile.TemporaryDirectory() as td:
            d = os.path.join(td, "shard-0")
            os.mkdir(d)
            json.dump(rows, open(os.path.join(d, "results.json"), "w"))
            json.dump({"shard": 0, "runs": len(rows), "secs": 1, "cores": 1}, open(os.path.join(d, "meta.json"), "w"))
            p = subprocess.run([sys.executable, mg, "."], capture_output=True, text=True, cwd=td)
            return p.stdout + p.stderr, json.load(open(os.path.join(td, "best.json")))["best"]
    fail = {"errors": 0, "score": 10, "cfg": {"a": 10}, "expect": False}
    good = {"errors": 0, "score": 5, "cfg": {"a": 5}, "expect": True}
    noexp = {"errors": 0, "score": 4, "cfg": {"a": 4}}
    out, best = merge([fail, good, noexp])
    if [b["cfg"]["a"] for b in best] != [5, 4]:
        bad.append(f"a config that failed its expect block is ranked: {[b['cfg'] for b in best]}")
    out, best = merge([fail])
    if best or "Best CFG" in out:
        bad.append("only failing configs, but a winner is named")
    return bad, "farm scripts"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sim", default=os.path.join(os.path.dirname(HERE), "scripts", "sfsim.py"))
    ap.add_argument("--farm", default=os.path.join(REPO, ".github", "scripts"))
    a = ap.parse_args()
    failed = 0
    for name, fn in (("types", lambda: chip(a.sim, "types.txt", 1)), ("libs", lambda: chip(a.sim, "libs.txt", 4)),
                     ("farm", lambda: farm(a.farm))):
        bad, note = fn()
        print(("FAIL " if bad else "PASS ") + name + " (" + note + ")")
        for b in bad:
            print("  " + b)
        failed += bool(bad)
    print("all items PASS" if not failed else f"{failed} item(s) FAIL")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
