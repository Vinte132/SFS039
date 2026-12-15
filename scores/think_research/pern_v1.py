#!/usr/bin/env python3
"""V1 (tr_common item, N items per think every tick) per-item cost vs N, quota lifted (cpu_server 1 s) so N=4000 is not
killed. Fresh sim process per run, --jobs 1, sizes and scenarios interleaved per repeat.
  python3 scores/think_research/pern_v1.py CHIP[,CHIP2] SIZES REPEATS OUTJSON [scen1,scen2] [extra sfsim args...]
avg_us_per_item = mean(ring[66:]) / N (ring = whole-tick cpuUsed of the chip)."""
import json, os, statistics, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.dirname(os.path.dirname(HERE))
SIM = os.path.join(REPO, "sfsim-iterate", "scripts", "sfsim.py")
chips, sizes, reps, outj = sys.argv[1], [int(x) for x in sys.argv[2].split(",")], int(sys.argv[3]), sys.argv[4]
scens = (sys.argv[5] if len(sys.argv) > 5 else "pern_v1_public.json,pern_v1_raw.json").split(",")
extra = sys.argv[6:]
tmp = tempfile.mkdtemp(prefix="pernv1_")
res = {}
for r in range(reps):
    for n in sizes:
      for chip in chips.split(","):
        for sc in scens:
            out = os.path.join(tmp, f"{os.path.basename(chip)}_{sc}_{n}_{r}")
            subprocess.run([sys.executable, SIM, "run", chip, "--root", os.path.join(REPO, "chips"), "-s", os.path.join(HERE, sc),
                            "--no-story", "--no-frames", "-o", out, "--set", f"N={n}"] + extra, capture_output=True, text=True)
            try:
                rep = json.load(open(os.path.join(out, "report.json")))
                ring = [float(x) for x in rep["probes"]["ring"].split(",") if x]
                v = statistics.fmean(ring[66:]) / n
            except Exception as e:
                print("FAIL", sc, n, e); continue
            res.setdefault(os.path.basename(chip) + " " + sc, {}).setdefault(str(n), []).append(round(v, 4))
    print("rep", r, "done", flush=True)
summ = {sc: {n: {"median": statistics.median(v), "min": min(v), "max": max(v), "runs": v} for n, v in d.items()} for sc, d in res.items()}
json.dump({"chips": chips, "extra": extra, "summary": summ}, open(outj, "w"), indent=1)
for sc, d in summ.items():
    print(f"{sc:40}", "  ".join(f"N={n}: {e['median']:.3f} [{e['min']:.2f}-{e['max']:.2f}]" for n, e in d.items()))
