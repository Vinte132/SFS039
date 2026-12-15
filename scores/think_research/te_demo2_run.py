#!/usr/bin/env python3
"""Two-job check for think_engine (think_engine_demo2.txt): fresh process per run, --jobs 1, repeats outermost.
Per run: avg/max/p99 tick CPU after tick 66, dead, units of each job. Writes results/think_research_TE_demo2.json.
  python3 scores/think_research/te_demo2_run.py --repeats 3 --cfg A:HEAVY_CHECK=0 --cfg B:HEAVY_CHECK=4 ..."""
import argparse, json, os, statistics, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.dirname(os.path.dirname(HERE))
SIM = os.path.join(REPO, "sfsim-iterate", "scripts", "sfsim.py")
ap = argparse.ArgumentParser(); ap.add_argument("--repeats", type=int, default=3); ap.add_argument("--cfg", action="append")
ap.add_argument("--profiles", default="public,x64"); ap.add_argument("--gc", default="off,on"); ap.add_argument("--tag", default="TE_demo2")
a = ap.parse_args()
td = tempfile.mkdtemp(prefix="te_d2_"); rows = []
for rep in range(a.repeats):
    for prof in a.profiles.split(","):
        for gc in a.gc.split(","):
            for c in a.cfg:
                name, sets = c.split(":", 1)
                sc = json.load(open(os.path.join(HERE, f"te_demo2_{prof}.json"))); sc["gc_in_cpu"] = gc == "on"
                sc["cfg"] = {k: json.loads(v) for k, v in (s.split("=") for s in sets.split(","))}
                tag = f"{name}_{prof}_{gc}_{rep}"; sp = os.path.join(td, tag + ".json"); json.dump(sc, open(sp, "w"))
                out = os.path.join(td, "o_" + tag)
                subprocess.run([sys.executable, SIM, "run", os.path.join(REPO, "chips/think_research/think_engine_demo2.txt"),
                                "--root", os.path.join(REPO, "chips"), "-s", sp, "--no-story", "--no-frames", "-o", out],
                               capture_output=True, text=True, timeout=900)
                r = json.load(open(os.path.join(out, "report.json"))); srv = next(x for x in r["cpu"] if x["inst"] == "server")
                pr = r["probes"]; ring = [float(x) for x in str(pr.get("ring", "")).split(",") if x]
                st = ring[66:] if len(ring) > 76 else ring[1:]
                row = {"cfg": name, "sets": sets, "profile": prof, "gc": gc, "rep": rep, "dead": bool(srv.get("dead")),
                       "ticks": len(ring), "avg_us": round(statistics.fmean(st), 1), "max_us": round(max(st), 1),
                       "p99_us": round(sorted(st)[max(0, int(.99 * len(st)) - 1)], 1), "peak_pct": srv["peak_pct"],
                       "cap_us": round(0.65 * float(pr["quota_us"]), 1),
                       **{k: pr.get(k) for k in ("cheapUnits", "heavyUnits", "cheapPasses", "heavyPasses")}}
                rows.append(row); print(json.dumps(row), flush=True)
summ = []
for key in sorted({(r["cfg"], r["profile"], r["gc"]) for r in rows}):
    rs = [r for r in rows if (r["cfg"], r["profile"], r["gc"]) == key]
    e = {"cfg": key[0], "sets": rs[0]["sets"], "profile": key[1], "gc": key[2], "runs": len(rs), "dead": sum(r["dead"] for r in rs),
         "cap_us": rs[0]["cap_us"]}
    for k in ("avg_us", "max_us", "p99_us", "peak_pct", "cheapUnits", "heavyUnits", "ticks"):
        e[k] = statistics.median(r[k] for r in rs)
    e["max_us_worst"] = max(r["max_us"] for r in rs); summ.append(e)
json.dump({"summary": summ, "runs": rows}, open(os.path.join(REPO, "results", f"think_research_{a.tag}.json"), "w"), indent=1)
for e in summ: print(json.dumps(e))
