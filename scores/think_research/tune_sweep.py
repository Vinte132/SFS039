#!/usr/bin/env python3
"""Grid sweep of V9 knobs with fresh sim processes (run_matrix.one), scored offline.

Why not `sfsim opt`: opt/sweep reuse persistent Lua workers. With gc_in_cpu=true the garbage of earlier variants is
collected inside later variants' timed windows, so the same CFG read 2-3x apart in throughput and one run was killed
at init (measured, see specs/think_research.md). Every run here is a fresh process, like the matrix.

score = 100*min(1, units_s/target) - 40*max_tick/quota - 5*spikes - 200*max(0, peak_avg/quota - 0.6) - 1000*dead
target = N*66.67/K units/s (one pass per K ticks). Same formula as the "score" in tune_public.json / tune_x64.json.

  python3 scores/think_research/tune_sweep.py --variant V9_best --grid BUDGET=0.25,0.45 --grid CHUNK=0.25,0.5
          [--N 4000] [--profiles public,x64] [--gc on] [--repeats 3] [--tag name]
Output: results/think_research_tune_<tag>.json (runs + per-config medians and scores).
"""
import argparse, itertools, json, os, statistics, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_matrix as rm


def score(row, n, k):
    if row.get("fail") or row.get("units_s") is None:
        return -1000.0
    target = n * 66.67 / k
    q = row["quota_us"]
    s = 100 * min(1, row["units_s"] / target) - 40 * row["max_us"] / q - 5 * row["spikes"]
    s -= 200 * max(0, row["peak_avg_pct"] / 100 - 0.6)
    return round(s - (1000 if row.get("dead") else 0), 2)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--variant", required=True)
    ap.add_argument("--grid", action="append", required=True)
    ap.add_argument("--N", type=int, default=4000)
    ap.add_argument("--K", type=int, default=10)
    ap.add_argument("--profiles", default="public,x64")
    ap.add_argument("--gc", default="on")
    ap.add_argument("--repeats", type=int, default=3)
    ap.add_argument("--tag", required=True)
    a = ap.parse_args()
    names, vals = [], []
    for g in a.grid:
        k, v = g.split("=", 1)
        names.append(k)
        vals.append(v.split(","))
    gcs = [{"off": False, "on": True}[g] for g in a.gc.split(",")]
    scen = tempfile.mkdtemp(prefix="tr_tune_")
    rows, summ = [], []
    for combo in itertools.product(*vals):
        sets = [f"{k}={v}" for k, v in zip(names, combo)] + [f"K={a.K}"]
        for prof in a.profiles.split(","):
            for gc in gcs:
                rs = []
                for rep in range(a.repeats):
                    r = rm.one((a.variant, "t" + "_".join(combo), a.N, prof, gc, rep, scen, sets, 1 / 66.67))
                    r["cfg"] = dict(zip(names, combo))
                    r["score"] = score(r, a.N, a.K)
                    rs.append(r)
                rows += rs
                e = {"cfg": dict(zip(names, combo)), "profile": prof, "gc_in_cpu": gc, "N": a.N,
                     "dead": sum(1 for r in rs if r.get("dead")),
                     "score_med": statistics.median(r["score"] for r in rs),
                     "score_min": min(r["score"] for r in rs)}
                for key in ("avg_us", "max_us", "p99_us", "spikes", "peak_avg_pct", "units_s"):
                    v = [r[key] for r in rs if r.get(key) is not None]
                    e[key] = round(statistics.median(v), 1) if v else None
                summ.append(e)
                print(f"{a.variant} {e['cfg']} {prof} gc_in={gc}: score {e['score_med']} (min {e['score_min']}) avg {e['avg_us']} "
                      f"max {e['max_us']} spk {e['spikes']} peak {e['peak_avg_pct']}% u/s {e['units_s']} dead {e['dead']}", flush=True)
    # rank configs by the sum over profiles of the median score
    tot = {}
    for e in summ:
        key = json.dumps(e["cfg"], sort_keys=True)
        tot[key] = tot.get(key, 0) + e["score_med"]
    rank = sorted(tot.items(), key=lambda kv: -kv[1])
    print("\nrank (sum of median scores over profiles):")
    for k, v in rank[:8]:
        print(f"  {v:8.2f}  {k}")
    out = os.path.join(rm.REPO, "results", f"think_research_tune_{a.tag}.json")
    json.dump({"meta": {"variant": a.variant, "N": a.N, "K": a.K, "grid": a.grid, "repeats": a.repeats, "gc": a.gc},
               "rank": [{"cfg": json.loads(k), "score_sum": round(v, 2)} for k, v in rank],
               "summary": summ, "runs": rows}, open(out, "w"), indent=1)
    print("wrote", out)


if __name__ == "__main__":
    main()
