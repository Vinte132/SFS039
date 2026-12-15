#!/usr/bin/env python3
"""Cause analysis for the think_research matrix. Reads results/think_research_runs*.json (raw runs) and prints
per-profile tables (median and worst of repeats) plus the cause comparisons a..e. Writes results/think_research_causes.json."""
import glob, json, os, statistics
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RES = os.path.join(REPO, "results")

def load(tag):
    p = os.path.join(RES, f"think_research_runs{('_' + tag) if tag else ''}.json")
    d = json.load(open(p))
    for r in d["runs"]:
        r["_sets"] = d["meta"]["sets"]
    return d["runs"]

def agg(rs):
    def col(k): return [r[k] for r in rs if r.get(k) is not None]
    e = {"n": len(rs), "dead": sum(1 for r in rs if r.get("dead")), "fail": sum(1 for r in rs if r.get("fail")),
         "kill_s": sorted(r["kill_s"] for r in rs if r.get("dead"))}
    for k, worst in [("avg_us", max), ("max_us", max), ("p99_us", max), ("spikes", max), ("peak_avg_pct", max),
                     ("sim_peak_pct", max), ("margin_pct", min), ("units_s", min)]:
        v = col(k)
        e[k] = round(statistics.median(v), 1) if v else None
        e[k + "_w"] = worst(v) if v else None
    e["quota"] = rs[0].get("quota_us")
    return e

def group(rows, keyf):
    g = {}
    for r in rows: g.setdefault(keyf(r), []).append(r)
    return {k: agg(v) for k, v in g.items()}

def fmt(e, k): return f"{e[k]}/{e[k + '_w']}"

out = {}
main = load("")
G = group(main, lambda r: (r["profile"], r["variant"], r["N"], r["gc_in_cpu"]))
out["matrix"] = [dict(profile=k[0], variant=k[1], N=k[2], gc_in_cpu=k[3], **v) for k, v in sorted(G.items())]
for prof in ("public", "x64"):
    print(f"\n## {prof}  (median/worst of 5; worst = max for cpu, min for margin/units)")
    print("variant N gc | avg | max | p99 | spikes | peakavg% | simpeak% | margin% | units/s | dead kill_s")
    for (p, v, n, gc), e in sorted(G.items()):
        if p != prof: continue
        print(f"{v} {n} {'in' if gc else 'out'} | {fmt(e,'avg_us')} | {fmt(e,'max_us')} | {fmt(e,'p99_us')} | {fmt(e,'spikes')} | "
              f"{fmt(e,'peak_avg_pct')} | {fmt(e,'sim_peak_pct')} | {fmt(e,'margin_pct')} | {fmt(e,'units_s')} | {e['dead']}/{e['n']} {e['kill_s']}")

def tagged(pattern):
    rows = []
    for f in glob.glob(os.path.join(RES, f"think_research_runs_{pattern}.json")):
        rows += load(os.path.basename(f)[len("think_research_runs_"):-5])
    return rows

# a/b: same throughput sweeps
burst = tagged("burst_*") + [r for r in main if r["variant"] in ("v1_burst",)]
B = group(burst, lambda r: (r["profile"], r["gc_in_cpu"], r["variant"], r["N"]))
print("\n## a/b burst and bunching at equal throughput (items/tick = N for v1, N/10 for v3; v2/v7 do N every 10 ticks)")
print("prof gc variant N items_per_call | avg | max | p99 | max/avg | peakavg% | dead")
ab = []
for (p, gc, v, n), e in sorted(B.items()):
    ipc = n if v in ("v1_burst", "v2_bunched") else (n / 10 if v == "v3_sliced" else n / 4)
    ab.append(dict(profile=p, gc_in_cpu=gc, variant=v, N=n, items_per_call=ipc, **e))
    print(f"{p} {'in' if gc else 'out'} {v} {n} {ipc:g} | {fmt(e,'avg_us')} | {fmt(e,'max_us')} | {fmt(e,'p99_us')} | "
          f"{round(e['max_us']/e['avg_us'],2) if e['avg_us'] else None} | {fmt(e,'peak_avg_pct')} | {e['dead']}/{e['n']}")
out["burst_bunch"] = ab

# d: check interval
chk = []
for c in (1, 4, 16, 64, 256):
    rows = tagged(f"check{c}")
    for (p, gc), e in sorted(group(rows, lambda r: (r["profile"], r["gc_in_cpu"])).items()):
        budget = 0.15 * e["quota"]
        chk.append(dict(CHECK=c, profile=p, gc_in_cpu=gc, budget_us=budget, over_max_us=round(e["max_us"] - budget, 1),
                        over_max_w_us=round(e["max_us_w"] - budget, 1), over_p99_us=round(e["p99_us"] - budget, 1), **e))
print("\n## d v4 N=4000 CHECK sweep: budget 0.15*quota")
print("CHECK prof gc | budget | avg | max | p99 | max-budget (med/worst) | p99-budget | units/s")
for c in chk:
    print(f"{c['CHECK']} {c['profile']} {'in' if c['gc_in_cpu'] else 'out'} | {c['budget_us']:.0f} | {fmt(c,'avg_us')} | {fmt(c,'max_us')} | "
          f"{fmt(c,'p99_us')} | {c['over_max_us']}/{c['over_max_w_us']} | {c['over_p99_us']} | {fmt(c,'units_s')}")
out["check"] = chk

# e: kill rule. EMA build-up: peak_avg / avg. single-tick headroom: max_us / quota.
print("\n## e kill rule (EMA avg += (x-avg)/100): per config, worst single tick / quota vs peak EMA / quota")
print("prof variant N gc | max_w/quota | p99/quota | avg/quota | peakavg% med/worst | buildup=peak/avg | dead")
kr = []
for (p, v, n, gc), e in sorted(G.items()):
    q = e["quota"]
    d = dict(profile=p, variant=v, N=n, gc_in_cpu=gc, max_w_x_quota=round(e["max_us_w"] / q, 2),
             p99_x_quota=round(e["p99_us"] / q, 2), avg_pct=round(e["avg_us"] / q * 100, 1),
             peak_pct=e["peak_avg_pct"], peak_pct_w=e["peak_avg_pct_w"],
             buildup=round(e["peak_avg_pct"] / (e["avg_us"] / q * 100), 2) if e["avg_us"] else None, dead=e["dead"])
    kr.append(d)
    print(f"{p} {v} {n} {'in' if gc else 'out'} | {d['max_w_x_quota']} | {d['p99_x_quota']} | {d['avg_pct']} | {e['peak_avg_pct']}/{e['peak_avg_pct_w']} | {d['buildup']} | {e['dead']}/{e['n']}")
out["kill"] = kr
json.dump(out, open(os.path.join(RES, "think_research_causes.json"), "w"), indent=1)
print("\nwrote results/think_research_causes.json")
