#!/usr/bin/env python3
"""Regression runner: every committed run scenario against its chip.

  python3 regress.py --sim <path/to/sfsim.py> --out <result.json> [--map regress_map.json]
                     [--repeat 3] [--only SUBSTR] [--timeout 300]

Runs each (scenario, chip) pair --repeat times, one run at a time (no parallelism, to limit
CPU noise). Records per run: result (PASS / FAIL / SIM_FAIL / CRASH), error count, expect fails,
server and client CPU peak %. Per pair: result counts and the median of the CPU peaks.
Paths in the map are relative to the repo root (two folders above this file).
"""
import argparse, json, os, statistics, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))


def parse_report(out):
    i = out.find("\n{")
    s = out[i + 1:] if i >= 0 else (out if out.startswith("{") else "")
    if not s:
        return None
    try:
        return json.JSONDecoder().raw_decode(s)[0]
    except ValueError:
        return None


def one_run(sim, row, timeout, odir):
    cmd = [sys.executable, sim, "run", os.path.join(REPO, row["chip"]),
           "-s", os.path.join(REPO, row["scenario"]),
           "--no-story", "--no-frames", "--json", "-o", odir]
    if row.get("root"):
        cmd += ["--root", os.path.join(REPO, row["root"])]
    cmd += row.get("args", [])
    t0 = time.time()
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, cwd=REPO)
    except subprocess.TimeoutExpired:
        return {"result": "CRASH", "note": f"timeout {timeout}s", "wall_s": round(time.time() - t0, 2)}
    rep = parse_report(p.stdout)
    r = {"rc": p.returncode, "wall_s": round(time.time() - t0, 2)}
    if rep is None:
        r["result"] = "CRASH"
        r["note"] = (p.stderr or p.stdout).strip()[-400:]
        return r
    errs = rep.get("errors") or []
    ex = rep.get("expect")
    if rep.get("sim_failure"):
        r["result"] = "SIM_FAIL"
        r["note"] = str(rep.get("sim_failure"))[:400]
    elif errs or (ex and not ex.get("pass")):
        r["result"] = "FAIL"
    else:
        r["result"] = "PASS"
    r["errors"] = len(errs)
    if errs:
        r["first_error"] = str(errs[0])[:300]
    if ex and ex.get("fails"):
        r["expect_fails"] = ex["fails"]
    srv = [c.get("peak_pct") for c in rep.get("cpu") or [] if c.get("inst") == "server"]
    cli = [c.get("peak_pct") for c in rep.get("cpu") or [] if str(c.get("inst", "")).startswith("client")]
    r["cpu_server_peak"] = max([x for x in srv if x is not None], default=None)
    r["cpu_client_peak"] = max([x for x in cli if x is not None], default=None)
    return r


def med(xs):
    xs = [x for x in xs if x is not None]
    return round(statistics.median(xs), 1) if xs else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sim", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--map", default=os.path.join(HERE, "regress_map.json"))
    ap.add_argument("--repeat", type=int, default=3)
    ap.add_argument("--only", default=None, help="run only rows whose scenario or chip contains this")
    ap.add_argument("--timeout", type=int, default=300)
    a = ap.parse_args()
    sim = os.path.abspath(a.sim)
    m = json.load(open(a.map))
    rows = [r for r in m["runs"] if not a.only or a.only in r["scenario"] or a.only in r["chip"]]
    # the map also lists chips that live on other branches: skip those, but say so
    gone = [r for r in rows if not all(os.path.exists(os.path.join(REPO, r[k])) for k in ("scenario", "chip"))]
    rows = [r for r in rows if r not in gone]
    if gone:
        print(f"skipped, files not on this branch: {len(gone)}", *sorted({r["chip"] for r in gone}), sep="\n  ")
    odir = tempfile.mkdtemp(prefix="regress_")
    out = {"sim": sim, "repeat": a.repeat, "started": time.strftime("%Y-%m-%d %H:%M:%S"),
           "skipped": m.get("skipped", {}),
           "not_on_branch": [[r["scenario"], r["chip"]] for r in gone], "rows": []}
    t0 = time.time()
    for n, row in enumerate(rows, 1):
        runs = [one_run(sim, row, a.timeout, odir) for _ in range(a.repeat)]
        res = [r["result"] for r in runs]
        counts = {k: res.count(k) for k in sorted(set(res))}
        result = res[0] if len(counts) == 1 else "FLAKY " + " ".join(f"{k}{v}" for k, v in counts.items())
        e = {"scenario": row["scenario"], "chip": row["chip"], "root": row.get("root"),
             "args": row.get("args", []), "result": result, "results": res,
             "errors": max([r.get("errors", 0) for r in runs]),
             "cpu_server_peak": med([r.get("cpu_server_peak") for r in runs]),
             "cpu_client_peak": med([r.get("cpu_client_peak") for r in runs]),
             "cpu_server_peaks": [r.get("cpu_server_peak") for r in runs],
             "cpu_client_peaks": [r.get("cpu_client_peak") for r in runs],
             "runs": runs}
        out["rows"].append(e)
        print(f"[{n}/{len(rows)}] {result:10s} err={e['errors']} srv={e['cpu_server_peak']} "
              f"cli={e['cpu_client_peak']} {row['scenario']} :: {row['chip']}", flush=True)
        json.dump(out, open(a.out, "w"), indent=1, default=str)
    out["wall_s"] = round(time.time() - t0, 1)
    tally = {}
    for e in out["rows"]:
        k = e["result"].split()[0]
        tally[k] = tally.get(k, 0) + 1
    out["tally"] = tally
    json.dump(out, open(a.out, "w"), indent=1, default=str)
    print("tally", tally, "wall", out["wall_s"], "s")


if __name__ == "__main__":
    main()
