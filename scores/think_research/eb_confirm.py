#!/usr/bin/env python3
"""Interleaved confirm of EB_engine knob sets (fresh process per run, round robin over configs per repeat).
  python3 scores/think_research/eb_confirm.py --cfg A:BUDGET=0.65,CHECK=64 --cfg B:BUDGET=0.75,CHECK=256 [--N 4000,12000]
Output: results/think_research_tune_EB_confirm.json (runs + medians + tune_sweep score)."""
import argparse, json, os, statistics, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_matrix as rm
import tune_sweep as ts
ap = argparse.ArgumentParser()
ap.add_argument("--cfg", action="append", required=True)
ap.add_argument("--N", default="4000,12000")
ap.add_argument("--profiles", default="public,x64")
ap.add_argument("--gc", default="on")
ap.add_argument("--repeats", type=int, default=5)
ap.add_argument("--variant", default="EB_engine")
ap.add_argument("--tag", default="EB_confirm")
a = ap.parse_args()
cfgs = [(c.split(":")[0], c.split(":")[1].split(",")) for c in a.cfg]
gcs = [{"off": False, "on": True}[g] for g in a.gc.split(",")]
scen = tempfile.mkdtemp(prefix="eb_conf_")
rows = []
for rep in range(a.repeats):
    for n in [int(x) for x in a.N.split(",")]:
        for prof in a.profiles.split(","):
            for gc in gcs:
                for name, sets in cfgs:
                    r = rm.one((a.variant, name, n, prof, gc, rep, scen, sets + ["K=10"], 1 / 66.67))
                    r["cfg"] = name
                    r["score"] = ts.score(r, n, 10)
                    rows.append(r)
                    print(name, n, prof, gc, rep, r.get("avg_us"), r.get("max_us"), r.get("units_s"), r["score"], "DEAD" if r.get("dead") else "", flush=True)
summ = {}
for r in rows:
    summ.setdefault((r["cfg"], r["N"], r["profile"], r["gc_in_cpu"]), []).append(r)
out = []
for (c, n, p, g), rs in sorted(summ.items(), key=lambda kv: (kv[0][1], kv[0][2], kv[0][3], kv[0][0])):
    e = {"cfg": c, "sets": dict(cfgs)[c], "N": n, "profile": p, "gc_in_cpu": g, "dead": sum(1 for r in rs if r.get("dead"))}
    for k in ("score", "avg_us", "max_us", "p99_us", "spikes", "peak_avg_pct", "units_s"):
        v = [r[k] for r in rs if r.get(k) is not None]
        e[k] = round(statistics.median(v), 1) if v else None
    out.append(e)
    print(f"{c:3} N={n:5} {p:6} gc_in={g}: score {e['score']} avg {e['avg_us']} max {e['max_us']} p99 {e['p99_us']} spk {e['spikes']} peak {e['peak_avg_pct']} u/s {e['units_s']} dead {e['dead']}")
json.dump({"meta": vars(a), "summary": out, "runs": rows}, open(os.path.join(rm.REPO, "results", f"think_research_tune_{a.tag}.json"), "w"), indent=1)
