#!/usr/bin/env python3
"""Compare client CPU (all hook time per instance, us per simulated second) of two chip versions.
usage: bench.py CHIP_A CHIP_B [pairs]
A and B run at the same moment on two pinned cores (cores swapped every pair), so a slow machine phase hits both.
Prints the median of the paired ratios and their middle half; two copies of one file give the noise floor.
Noise floor (same file twice, 20 pairs): medians within +-6 %. Run it with nothing else on the CPU."""
import glob, json, os, statistics as st, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
SF = os.path.join(here, "../../sfsim-iterate/scripts/sfsim.py")
def start(chip, scen, core):
    return subprocess.Popen(["taskset", "-c", str(core), sys.executable, SF, "run", chip, "-s", scen, "--no-frames", "--no-story", "--json"],
                            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
def result(p, scen):
    r = json.loads((lambda s: s[s.index("{"):])(p.communicate()[0]))
    if r["errors"]: sys.exit(f"{scen}: chip errors, no comparison: {r['errors'][:1]}")
    dur = json.load(open(scen))["duration"]
    return {c["inst"]: (c["run_us"] - c["main_us"]) / dur for c in r["cpu"]}
if __name__ == "__main__":
    a, b = sys.argv[1:3]
    pairs = int(sys.argv[3]) if len(sys.argv) > 3 else 14
    for scen in sorted(glob.glob(os.path.join(here, "bench_*.json"))):
        A, B = [], []
        for i in range(pairs):
            pa, pb = start(a, scen, 1 + i % 2), start(b, scen, 2 - i % 2)
            A.append(result(pa, scen)); B.append(result(pb, scen))
        for inst in A[0]:
            if inst == "server": continue
            q = sorted(100 * (y[inst] / x[inst] - 1) for x, y in zip(A, B))
            print(f"{os.path.basename(scen)[6:-5]:6} {inst:14} {st.median(x[inst] for x in A):7.0f} -> {st.median(y[inst] for y in B):7.0f} us/s"
                  f"  {st.median(q):+6.1f}%  (middle half {q[len(q)//4]:+.1f} .. {q[-1-len(q)//4]:+.1f})")
