#!/usr/bin/env python3
"""Think-hook CPU spike matrix: variant x size x profile x gc-mode x repeats.

Per run it reads the chip's own per-tick CPU ring (probe TR_STATE.ring: server cpuUsed() in us, read in the chip's
last "tick" hook of each tick = timers + think + tick of that tick) and the sim's report.json, and extracts:
  avg_us        mean tick CPU over ticks after WARM
  max_us        max tick CPU after WARM
  p99_us        99th percentile tick CPU after WARM (nearest rank)
  spikes        ticks after WARM with cpu > 2 x avg_us and > 50 % quota
  peak_avg_pct  peak of SF's moving average (avg += (tick - avg) / 100) computed from the ring, ticks after WARM, % quota
  sim_peak_pct  the sim's own peak of the same average over the whole run (report.json, includes the init tick)
  margin_pct    100 - max(peak_avg_pct, sim_peak_pct): distance to the quota kill
  units_s       work units per simulated second after WARM
  dead, kill_s  chip killed (quota or error) and the sim time of the kill; a run killed before WARM gets its stats
                from tick 2 on (stats_from_tick)
Raw runs -> results/think_research_runs.json, medians over repeats -> results/think_research_summary.json.

  python3 scores/think_research/run_matrix.py [--variants v1_burst,...] [--sizes small=250,medium=1000,large=4000]
          [--profiles public,x64] [--gc off,on] [--repeats 5] [--jobs 1] [--set KEY=VAL ...] [--tag name]
--jobs > 1 runs sims in parallel: faster, but CPU timings then share cores (noisier). Use 1 for numbers you report.
"""
import argparse
import concurrent.futures as cf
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
VARIANTS = ["v1_burst", "v2_bunched", "v3_sliced", "v4_coroutine", "v5_adaptive", "v6_alloc", "v7_collide", "v8_sfcore",
            "V9_best", "V9_check", "EA_engine", "EC_engine"]
WARM = 66      # must match tr_common.txt WARM default
WINDOW = 100   # SF cpu buffer (sim cpu_window default)


def metrics(ring, quota, warm, units, units_warm, tick_dt):
    steady = ring[warm:]
    if not steady:
        return {}
    avg = statistics.fmean(steady)
    srt = sorted(steady)
    p99 = srt[min(len(srt) - 1, max(0, int(round(0.99 * len(srt))) - 1))]
    spikes = sum(1 for x in steady if x > 2 * avg and x > 0.5 * quota)
    ema, peak = 0.0, 0.0
    for i, x in enumerate(ring):
        ema += (x - ema) / WINDOW
        if i >= warm and ema > peak:
            peak = ema
    secs = len(steady) * tick_dt
    return {"avg_us": round(avg, 1), "sd_us": round(statistics.pstdev(steady), 1), "max_us": round(max(steady), 1), "p99_us": round(p99, 1), "spikes": spikes,
            "peak_avg_us": round(peak, 1), "peak_avg_pct": round(peak / quota * 100, 1),
            "units_s": round((units - units_warm) / secs, 1) if units_warm >= 0 and secs > 0 else None}


def one(job):
    variant, size, n, prof, gc, rep, scen_dir, sets, tick_dt = job
    base = json.load(open(os.path.join(HERE, f"{prof}.json")))
    base["gc_in_cpu"] = gc
    cfg = dict(base.get("cfg", {}))
    cfg["N"] = n
    for s in sets:
        k, v = s.split("=", 1)
        try:
            cfg[k] = json.loads(v)
        except ValueError:
            cfg[k] = v
    base["cfg"] = cfg
    tag = f"{variant}_{size}_{prof}_{'gcin' if gc else 'gcout'}_{rep}"
    scen = os.path.join(scen_dir, tag + ".json")
    json.dump(base, open(scen, "w"))
    out = os.path.join(scen_dir, "out_" + tag)
    p = subprocess.run([sys.executable, SIM, "run", os.path.join(CHIPS, "think_research", variant + ".txt"),
                        "--root", CHIPS, "-s", scen, "--no-story", "--no-frames", "-o", out],
                       capture_output=True, text=True, timeout=600)
    row = {"variant": variant, "size": size, "N": n, "profile": prof, "gc_in_cpu": gc, "rep": rep}
    try:
        r = json.load(open(os.path.join(out, "report.json")))
    except (OSError, ValueError):
        row["fail"] = (p.stdout + p.stderr)[-400:]
        return row
    srv = next(c for c in r["cpu"] if c["inst"] == "server")
    pr = r.get("probes", {})
    ring = [float(x) for x in str(pr.get("ring", "")).split(",") if x]
    quota = float(pr.get("quota_us") or srv["quota_us"])
    # a run killed before WARM: stats over ticks 2.. (tick 1 holds the init call), throughput over the same span
    warm = WARM if len(ring) > WARM + 10 else 1
    uw = float(pr.get("units_warm", -1)) if warm == WARM else 0.0
    row.update(metrics(ring, quota, warm, float(pr.get("units", 0)), uw, tick_dt))
    row["stats_from_tick"] = warm + 1
    row["sim_peak_pct"] = srv["peak_pct"]
    row["margin_pct"] = round(100 - max(row.get("peak_avg_pct", 0), srv["peak_pct"]), 1)
    row["quota_us"] = quota
    row["ticks"] = len(ring)
    row["dead"] = bool(srv.get("dead"))
    if row["dead"]:
        row["kill_s"] = round(len(ring) * tick_dt, 2)
    if r.get("errors"):
        row["error"] = str(r["errors"][0].get("msg", r["errors"][0]))[:200]
    row["warnings"] = len(r.get("warnings") or [])
    row["hot"] = srv.get("hot")
    return row


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--variants", default=",".join(VARIANTS))
    ap.add_argument("--sizes", default="small=250,medium=1000,large=4000")
    ap.add_argument("--profiles", default="public,x64")
    ap.add_argument("--gc", default="off,on", help="off = sim default (GC outside the CPU window), on = gc_in_cpu=true")
    ap.add_argument("--repeats", type=int, default=5)
    ap.add_argument("--jobs", type=int, default=1)
    ap.add_argument("--set", action="append", default=[], help="extra CFG override KEY=VALUE for every run")
    ap.add_argument("--tag", default="", help="suffix for the results file names")
    ap.add_argument("--interleave", action="store_true", help="repeat loop outermost: variants alternate run by run")
    a = ap.parse_args()
    sizes = [(s.split("=")[0], int(s.split("=")[1])) for s in a.sizes.split(",")]
    gcs = [{"off": False, "on": True}[g] for g in a.gc.split(",")]
    tick_dt = 1 / 66.67
    scen_dir = tempfile.mkdtemp(prefix="tr_matrix_")
    jobs = [(v, sn, n, p, g, r, scen_dir, a.set, tick_dt) for v in a.variants.split(",") for sn, n in sizes
            for p in a.profiles.split(",") for g in gcs for r in range(a.repeats)]
    if a.interleave:
        jobs.sort(key=lambda j: j[5])  # stable: rep 0 of every cell, then rep 1, ...
    rows = []
    with cf.ThreadPoolExecutor(max_workers=a.jobs) as ex:
        for i, row in enumerate(ex.map(one, jobs)):
            rows.append(row)
            print(f"[{i + 1}/{len(jobs)}] {row['variant']} {row['size']} {row['profile']} gc_in_cpu={row['gc_in_cpu']} "
                  f"rep{row['rep']}: avg {row.get('avg_us')} max {row.get('max_us')} p99 {row.get('p99_us')} "
                  f"spikes {row.get('spikes')} peak {row.get('peak_avg_pct')}% sim {row.get('sim_peak_pct')}% "
                  f"u/s {row.get('units_s')}" + (" DEAD" if row.get("dead") else "") + (" FAIL" if row.get("fail") else ""),
                  flush=True)
    keys = ["avg_us", "sd_us", "max_us", "p99_us", "spikes", "peak_avg_pct", "sim_peak_pct", "margin_pct", "units_s"]
    groups = {}
    for row in rows:
        groups.setdefault((row["variant"], row["size"], row["profile"], row["gc_in_cpu"]), []).append(row)
    summary = []
    for (v, s, p, g), rs in groups.items():
        e = {"variant": v, "size": s, "N": rs[0]["N"], "profile": p, "gc_in_cpu": g, "runs": len(rs),
             "dead": sum(1 for r in rs if r.get("dead")),
             "kill_s": [r.get("kill_s") for r in rs if r.get("dead")], "fail": sum(1 for r in rs if r.get("fail"))}
        for k in keys:
            vals = [r[k] for r in rs if r.get(k) is not None]
            e[k] = round(statistics.median(vals), 1) if vals else None
            if k in ("max_us", "peak_avg_pct", "spikes") and vals:
                e[k + "_worst"] = max(vals)
        summary.append(e)
    res = os.path.join(REPO, "results")
    os.makedirs(res, exist_ok=True)
    sfx = ("_" + a.tag) if a.tag else ""
    meta = {"sim": SIM, "warm_ticks": WARM, "window": WINDOW, "repeats": a.repeats, "jobs": a.jobs, "sets": a.set}
    json.dump({"meta": meta, "runs": rows}, open(os.path.join(res, f"think_research_runs{sfx}.json"), "w"), indent=1)
    json.dump({"meta": meta, "summary": summary}, open(os.path.join(res, f"think_research_summary{sfx}.json"), "w"), indent=1)
    print("\nmedian of repeats (worst in brackets):")
    print(f"{'variant':14} {'size':6} {'prof':6} {'gc':5} {'avg':>7} {'max':>14} {'p99':>7} {'spk':>8} {'peak%':>13} {'sim%':>6} {'u/s':>9} dead")
    for e in summary:
        print(f"{e['variant']:14} {e['size']:6} {e['profile']:6} {'in' if e['gc_in_cpu'] else 'out':5} {e['avg_us']!s:>7} "
              f"{e['max_us']!s:>6} [{e.get('max_us_worst')!s:>6}] {e['p99_us']!s:>7} {e['spikes']!s:>3} [{e.get('spikes_worst')!s:>2}]"
              f" {e['peak_avg_pct']!s:>5} [{e.get('peak_avg_pct_worst')!s:>5}] {e['sim_peak_pct']!s:>6} {e['units_s']!s:>9} {e['dead']}")
    print(f"\nwrote {os.path.join(res, f'think_research_runs{sfx}.json')} and think_research_summary{sfx}.json")


if __name__ == "__main__":
    main()
