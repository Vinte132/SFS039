#!/usr/bin/env python3
"""Interleaved grid sweep for EA_engine (fresh sim process per run, run_matrix.one; score from tune_sweep.score).
Same as tune_sweep.py, but the repeat loop is the OUTER loop, so every config sees the same host-speed phases
(host speed is bimodal ~1.5x; a config-by-config sweep would bias the ranking).

  python3 scores/think_research/ea_sweep.py --variant EA_engine --grid FILL=0.8,0.9,1.0 --grid SEGS=1,2,4 \
          [--N 4000] [--profiles public,x64] [--gc on] [--repeats 3] [--set KEY=VAL] --tag name
Output: results/think_research_tune_<tag>.json
"""
import argparse, itertools, json, os, statistics, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_matrix as rm
from tune_sweep import score


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--variant", required=True)
    ap.add_argument("--grid", action="append", required=True)
    ap.add_argument("--N", type=int, default=4000)
    ap.add_argument("--K", type=int, default=10)
    ap.add_argument("--profiles", default="public,x64")
    ap.add_argument("--gc", default="on")
    ap.add_argument("--repeats", type=int, default=3)
    ap.add_argument("--set", action="append", default=[])
    ap.add_argument("--tag", required=True)
    a = ap.parse_args()
    names, vals = [], []
    for g in a.grid:
        k, v = g.split("=", 1)
        names.append(k)
        vals.append(v.split(","))
    gcs = [{"off": False, "on": True}[g] for g in a.gc.split(",")]
    combos = list(itertools.product(*vals))
    scen = tempfile.mkdtemp(prefix="ea_tune_")
    rows = []
    total = a.repeats * len(combos) * len(a.profiles.split(",")) * len(gcs)
    for rep in range(a.repeats):
        for combo in combos:
            sets = [f"{k}={v}" for k, v in zip(names, combo)] + [f"K={a.K}"] + a.set
            for prof in a.profiles.split(","):
                for gc in gcs:
                    r = rm.one((a.variant, "t" + "_".join(combo), a.N, prof, gc, rep, scen, sets, 1 / 66.67))
                    r["cfg"] = dict(zip(names, combo))
                    r["score"] = score(r, a.N, a.K)
                    rows.append(r)
                    print(f"[{len(rows)}/{total}] rep{rep} {r['cfg']} {prof} gc_in={gc}: score {r['score']} avg {r.get('avg_us')} "
                          f"max {r.get('max_us')} spk {r.get('spikes')} peak {r.get('peak_avg_pct')}% u/s {r.get('units_s')}"
                          + (" DEAD" if r.get("dead") else ""), flush=True)
    summ = []
    for combo in combos:
        cfg = dict(zip(names, combo))
        for prof in a.profiles.split(","):
            for gc in gcs:
                rs = [r for r in rows if r["cfg"] == cfg and r["profile"] == prof and r["gc_in_cpu"] == gc]
                e = {"cfg": cfg, "profile": prof, "gc_in_cpu": gc, "N": a.N, "dead": sum(1 for r in rs if r.get("dead")),
                     "score_med": statistics.median(r["score"] for r in rs), "score_min": min(r["score"] for r in rs)}
                for key in ("avg_us", "max_us", "p99_us", "spikes", "peak_avg_pct", "units_s"):
                    v = [r[key] for r in rs if r.get(key) is not None]
                    e[key] = round(statistics.median(v), 1) if v else None
                summ.append(e)
    tot = {}
    for e in summ:
        key = json.dumps(e["cfg"], sort_keys=True)
        tot[key] = tot.get(key, 0) + e["score_med"]
    rank = sorted(tot.items(), key=lambda kv: -kv[1])
    print("\nrank (sum of median scores over profiles/gc):")
    for k, v in rank[:10]:
        print(f"  {v:8.2f}  {k}")
    out = os.path.join(rm.REPO, "results", f"think_research_tune_{a.tag}.json")
    json.dump({"meta": {"variant": a.variant, "N": a.N, "K": a.K, "grid": a.grid, "repeats": a.repeats, "gc": a.gc,
                        "sets": a.set, "interleaved": True},
               "rank": [{"cfg": json.loads(k), "score_sum": round(v, 2)} for k, v in rank],
               "summary": summ, "runs": rows}, open(out, "w"), indent=1)
    print("wrote", out)


if __name__ == "__main__":
    main()
