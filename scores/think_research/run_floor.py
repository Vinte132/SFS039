#!/usr/bin/env python3
"""Floor probes runner: fresh sim process per run, --jobs 1, variants interleaved (rep-major order).

  micro: chips/think_research/probe_floor_micro.txt, probe "out" = JSON {test: us per op}; medians over repeats.
  ring:  any chip that fills TR_STATE / PF ring (probe "ring" = comma list of per-tick us, "units" optional);
         per run: avg/max/p99/max-avg/sd over ticks > WARM, median over repeats.

  python3 scores/think_research/run_floor.py micro --profiles public,x64 --gc off,on --repeats 5 --tag micro
  python3 scores/think_research/run_floor.py ring --chip probe_floor_hooks --var MODE=multi,H=8 --var ... \
          --profiles public --gc off --repeats 5 --tag hooks [--scen-set key=json ...]
Each --var is one variant: comma-separated CFG overrides (KEY=json); @KEY=json sets a scenario key for that variant;
@chip=name runs another chip for that variant. Output: results/think_research_floor_<tag>.json
"""
import argparse
import json
import os
import statistics
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
SIM = os.path.join(REPO, "sfsim-iterate", "scripts", "sfsim.py")
CHIPS = os.path.join(REPO, "chips")
WARM = 66


def parse_var(s):
    cfg = {}
    if not s:
        return cfg
    for kv in s.split(","):
        k, v = kv.split("=", 1)
        try:
            cfg[k] = json.loads(v)
        except ValueError:
            cfg[k] = v
    return cfg


def run_one(chip, scen, cfg, scen_set, tmp, tag):
    s = dict(scen)
    s["cfg"] = dict(s.get("cfg", {}), **{k: v for k, v in cfg.items() if not k.startswith("@")})
    for k, v in scen_set.items():
        s[k] = v
    for k, v in cfg.items():
        if k.startswith("@") and k != "@chip":   # per-variant scenario key (e.g. @cpu_hook_count=2000)
            s[k[1:]] = v
    chip = cfg.get("@chip", chip)               # per-variant chip (variants of different chips interleave)
    sp = os.path.join(tmp, tag + ".json")
    json.dump(s, open(sp, "w"))
    out = os.path.join(tmp, "o_" + tag)
    p = subprocess.run([sys.executable, SIM, "run", os.path.join(CHIPS, "think_research", chip + ".txt"), "--root", CHIPS,
                        "-s", sp, "--no-story", "--no-frames", "-o", out], capture_output=True, text=True, timeout=900)
    try:
        r = json.load(open(os.path.join(out, "report.json")))
    except (OSError, ValueError):
        return {"fail": (p.stdout + p.stderr)[-400:]}
    srv = next(c for c in r["cpu"] if c["inst"] == "server")
    return {"probes": r.get("probes", {}), "dead": bool(srv.get("dead")), "peak_pct": srv.get("peak_pct"),
            "errors": [str(e.get("msg"))[:160] for e in (r.get("errors") or [])], "hot": srv.get("hot")}


def ring_stats(ring, warm=WARM):
    st = ring[warm:]
    if len(st) < 10:
        return {}
    avg = statistics.fmean(st)
    srt = sorted(st)
    p99 = srt[min(len(srt) - 1, int(round(0.99 * len(srt))) - 1)]
    p50 = srt[len(srt) // 2]
    return {"avg": round(avg, 1), "p50": round(p50, 1), "p99": round(p99, 1), "max": round(max(st), 1),
            "max_minus_avg": round(max(st) - avg, 1), "p99_minus_avg": round(p99 - avg, 1),
            "sd": round(statistics.pstdev(st), 1), "n": len(st)}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("mode", choices=["micro", "ring"])
    ap.add_argument("--chip", default="probe_floor_micro")
    ap.add_argument("--scen", default=None, help="scenario file prefix in scores/think_research, + <profile>.json ('' = public.json/x64.json; default per mode)")
    ap.add_argument("--var", action="append", default=[])
    ap.add_argument("--profiles", default="public,x64")
    ap.add_argument("--gc", default="off,on")
    ap.add_argument("--repeats", type=int, default=5)
    ap.add_argument("--scen-set", action="append", default=[], help="scenario key=json override (all runs)")
    ap.add_argument("--tag", required=True)
    a = ap.parse_args()
    variants = a.var or [""]
    scen_set = {}
    for kv in a.scen_set:
        k, v = kv.split("=", 1)
        scen_set[k] = json.loads(v)
    tmp = tempfile.mkdtemp(prefix="tr_floor_")
    rows = []
    for rep in range(a.repeats):
        for prof in a.profiles.split(","):
            base = a.scen if a.scen is not None else ("floor_micro_" if a.mode == "micro" else "floor_ring_")
            scen = json.load(open(os.path.join(HERE, base + prof + ".json")))
            for g in a.gc.split(","):
                scen["gc_in_cpu"] = (g == "on")
                for vi, v in enumerate(variants):
                    cfg = parse_var(v)
                    tag = f"{a.tag}_{prof}_{g}_{vi}_{rep}"
                    res = run_one(a.chip, scen, cfg, scen_set, tmp, tag)
                    row = {"profile": prof, "gc": g, "var": v, "rep": rep, "dead": res.get("dead"),
                           "peak_pct": res.get("peak_pct"), "errors": res.get("errors"), "fail": res.get("fail")}
                    pr = res.get("probes", {})
                    if a.mode == "micro":
                        try:
                            row["micro"] = json.loads(pr.get("out") or "{}")
                        except ValueError:
                            row["micro"] = {}
                    else:
                        ring = [float(x) for x in str(pr.get("ring", "")).split(",") if x]
                        row.update(ring_stats(ring))
                        for k in ("units", "units_warm", "extra"):
                            if k in pr:
                                row[k] = pr[k]
                        if "units" in pr and float(pr.get("units_warm", -1)) >= 0 and len(ring) > WARM:
                            row["units_s"] = round((float(pr["units"]) - float(pr["units_warm"])) / ((len(ring) - WARM) / 66.67), 1)
                    rows.append(row)
                    print(f"[{len(rows)}] {prof} gc={g} {v or '-'} rep{rep}: " +
                          (f"{len(row.get('micro', {}))} tests" if a.mode == "micro" else
                           f"avg {row.get('avg')} p99 {row.get('p99')} max {row.get('max')} sd {row.get('sd')}") +
                          (" DEAD" if row.get("dead") else "") + (" FAIL" if row.get("fail") else ""), flush=True)
    summary = []
    keys = sorted({(r["profile"], r["gc"], r["var"]) for r in rows}, key=lambda k: (k[0], k[1], variants.index(k[2])))
    for prof, g, v in keys:
        rs = [r for r in rows if (r["profile"], r["gc"], r["var"]) == (prof, g, v) and not r.get("fail")]
        e = {"profile": prof, "gc": g, "var": v, "runs": len(rs), "dead": sum(1 for r in rs if r.get("dead"))}
        if a.mode == "micro":
            names = sorted({n for r in rs for n in r.get("micro", {})})
            e["median"] = {n: round(statistics.median([r["micro"][n] for r in rs if n in r["micro"]]), 4) for n in names}
            e["min"] = {n: round(min(r["micro"][n] for r in rs if n in r["micro"]), 4) for n in names}
            e["max"] = {n: round(max(r["micro"][n] for r in rs if n in r["micro"]), 4) for n in names}
        else:
            for k in ("avg", "p50", "p99", "max", "max_minus_avg", "p99_minus_avg", "sd", "units_s"):
                vals = [r[k] for r in rs if r.get(k) is not None]
                if vals:
                    e[k] = round(statistics.median(vals), 1)
                    e[k + "_range"] = [round(min(vals), 1), round(max(vals), 1)]
        summary.append(e)
    path = os.path.join(REPO, "results", f"think_research_floor_{a.tag}.json")
    json.dump({"cmd": " ".join(sys.argv), "summary": summary, "runs": rows}, open(path, "w"), indent=1)
    print("wrote", path)


if __name__ == "__main__":
    main()
