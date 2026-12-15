#!/usr/bin/env python3
"""Summary of the V9 matrix: results/think_research_summary_v9.json (+ _v9_v1same for V1 at the same throughput).
Writes results/think_research.json and prints markdown tables (median/worst of the repeats)."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(os.path.dirname(os.path.dirname(HERE)), "results")
S = json.load(open(os.path.join(RES, "think_research_summary_v9.json")))["summary"]
try:
    S += json.load(open(os.path.join(RES, "think_research_summary_v9_v1same.json")))["summary"]
except OSError:
    pass
ORDER = ["v1_burst", "v3_sliced", "v4_coroutine", "V9_check", "V9_best"]
KEYS = ["avg_us", "max_us", "max_us_worst", "p99_us", "spikes", "spikes_worst", "peak_avg_pct", "peak_avg_pct_worst",
        "margin_pct", "units_s", "dead", "runs"]


def get(v, n, p, g):
    for e in S:
        if e["variant"] == v and e["N"] == n and e["profile"] == p and e["gc_in_cpu"] == g:
            return e


rows = []
for p in ("public", "x64"):
    print(f"\n#### {p}\n| variant | N | gc | target u/s | avg | max (worst) | p99 | spikes (worst) | peak avg % (worst) | margin % | units/s | dead |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|")
    for n in (100, 250, 400, 1000, 4000):
        for v in ORDER:
            for g in (False, True):
                e = get(v, n, p, g)
                if not e:
                    continue
                tgt = round(n * 66.67 / (1 if v == "v1_burst" else 10))
                r = {"variant": v, "N": n, "profile": p, "gc_in_cpu": g, "target_units_s": tgt}
                r.update({k: e.get(k) for k in KEYS})
                rows.append(r)
                print(f"| {v} | {n} | {'in' if g else 'out'} | {tgt} | {e['avg_us']} | {e['max_us']} ({e.get('max_us_worst')}) | "
                      f"{e['p99_us']} | {e['spikes']} ({e.get('spikes_worst')}) | {e['peak_avg_pct']} ({e.get('peak_avg_pct_worst')}) | "
                      f"{e['margin_pct']} | {e['units_s']} | {e['dead']}/{e['runs']} |")

# gains of V9_best vs V1 at the same throughput (V1 N = V9 N / 10) and vs V3/V4 at the same N
gains = []
print("\n#### V9_best vs others at the same target throughput (ratio other / V9_best; units/s ratio V9_best / other)")
print("| profile | gc | V9 N | vs | avg x | max x | spikes | margin pts | units/s x | dead other / V9 |")
print("|---|---|---|---|---|---|---|---|---|---|")
for p in ("public", "x64"):
    for g in (False, True):
        for n in (1000, 4000):
            b = get("V9_best", n, p, g)
            if not b:
                continue
            for v, on in (("v1_burst", n // 10), ("v3_sliced", n), ("v4_coroutine", n), ("V9_check", n)):
                o = get(v, on, p, g)
                if not o:
                    continue
                d = {"profile": p, "gc_in_cpu": g, "N_v9": n, "other": v, "N_other": on,
                     "avg_x": round(o["avg_us"] / b["avg_us"], 2), "max_x": round(o["max_us"] / b["max_us"], 2),
                     "spikes_other": o["spikes"], "spikes_v9": b["spikes"],
                     "margin_pts": round(b["margin_pct"] - o["margin_pct"], 1),
                     "units_x": round(b["units_s"] / o["units_s"], 2) if o["units_s"] else None,
                     "dead_other": o["dead"], "dead_v9": b["dead"], "runs": o["runs"]}
                gains.append(d)
                print(f"| {p} | {'in' if g else 'out'} | {n} | {v} N={on} | {d['avg_x']} | {d['max_x']} | {d['spikes_other']} vs {d['spikes_v9']} | "
                      f"{d['margin_pts']:+} | {d['units_x']} | {d['dead_other']}/{d['dead_v9']} |")
out = {"note": "medians over repeats (worst in *_worst); CPU in us; quotas public 1200 us, x64 5000 us. "
               "Sources: results/think_research_summary_v9.json, _v9_v1same.json, results/think_research_tune_*.json",
       "recommended": "V9_check pattern (paced + hard budget, BUDGET 0.65, CHECK 16): ties V9_best, simpler",
       "knobs": {"V9_best": {"BUDGET": 0.65, "CHUNK": 0.25}, "V9_check": {"BUDGET": 0.65, "CHECK": 16}},
       "rows": rows, "gains_v9_best": gains}
json.dump(out, open(os.path.join(RES, "think_research.json"), "w"), indent=1)
print("\nwrote", os.path.join(RES, "think_research.json"))
