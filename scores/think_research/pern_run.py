#!/usr/bin/env python3
"""Run a probe_pern_* chip R times (fresh sim process each, --jobs 1) per scenario and print per-config medians.
Probe 'dump' = "name=us/n;..." (us per item, median over samples in one run).
  python3 scores/think_research/pern_run.py CHIP SCEN[,SCEN2] REPEATS OUTJSON [--set K=V ...]
"""
import json, os, statistics, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.dirname(os.path.dirname(HERE))
SIM = os.path.join(REPO, "sfsim-iterate", "scripts", "sfsim.py")
chip, scens, reps, outj = sys.argv[1], sys.argv[2].split(","), int(sys.argv[3]), sys.argv[4]
sets = []
a = sys.argv[5:]
for i in range(0, len(a), 2):
    sets += [a[i], a[i + 1]]
tmp = tempfile.mkdtemp(prefix="pern_")
res = {}
for r in range(reps):
    for sc in scens:   # scenarios interleaved per repeat
        out = os.path.join(tmp, f"{os.path.basename(sc)}_{r}")
        p = subprocess.run([sys.executable, SIM, "run", chip, "--root", os.path.join(REPO, "chips"), "-s", sc,
                            "--no-story", "--no-frames", "-o", out] + sets, capture_output=True, text=True)
        try:
            rep = json.load(open(os.path.join(out, "report.json")))
            d = rep["probes"]["dump"]
        except Exception:
            print("FAIL", sc, (p.stdout + p.stderr)[-300:]); continue
        for kv in d.split(";"):
            k, v = kv.split("=")
            res.setdefault(os.path.basename(sc), {}).setdefault(k, []).append(float(v.split("/")[0]))
        print(f"rep {r} {os.path.basename(sc)} done", flush=True)
summ = {sc: {k: {"median": round(statistics.median(v), 4), "min": round(min(v), 4), "max": round(max(v), 4), "runs": v}
             for k, v in d.items()} for sc, d in res.items()}
json.dump({"chip": chip, "sets": sets, "repeats": reps, "summary": summ}, open(outj, "w"), indent=1)
keys = list(next(iter(summ.values())).keys())
print(f"{'config':22}" + "".join(f"{os.path.splitext(s)[0]:>26}" for s in summ))
for k in keys:
    print(f"{k:22}" + "".join(f"{summ[s][k]['median']:>10.3f} [{summ[s][k]['min']:.2f}-{summ[s][k]['max']:.2f}]" for s in summ))
