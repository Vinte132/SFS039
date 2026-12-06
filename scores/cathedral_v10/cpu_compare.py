#!/usr/bin/env python3
"""Public-profile CPU, v9 vs v10, same scenarios, interleaved runs (v9, v10, v9, v10 ...).
usage: cpu_compare.py [runs]   -> medians of: peak % of quota, total CPU us of the run, 3D draw hooks us per frame."""
import json, os, statistics, subprocess, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SF = os.path.join(ROOT, "sfsim-iterate", "scripts", "sfsim.py")
runs = int(sys.argv[1]) if len(sys.argv) > 1 else 4
chips = {"v9": os.path.join(ROOT, "chips/cathedral/pocket_v9.txt"), "v10": os.path.join(ROOT, "chips/cathedral/pocket_v10.txt")}
scens = ["cpu_visitor", "cpu_ownerseat"]
DRAW = ("predrawopaquerenderables", "postdrawopaquerenderables", "predrawtranslucentrenderables")
res = {}
for i in range(runs):
    for s in scens:
        for c, path in chips.items():
            out = subprocess.run(["python3", SF, "run", path, "-s", os.path.join(ROOT, "scores/cathedral_v10", s + ".json"),
                                  "--no-frames", "--no-story", "--json"], capture_output=True, text=True).stdout
            d = json.loads(out[out.index("{"):])
            for inst in d["cpu"]:
                n = inst["inst"]
                frames = max([h[3] for h in inst["hot"] if h[0] == "predrawopaquerenderables"] or [1])
                draw = sum(h[1] * h[3] for h in inst["hot"] if h[0] in DRAW) / frames       # us per frame in the 3D hooks
                r = res.setdefault((s, n, c), {"peak": [], "total_ms": [], "draw_us_frame": []})
                r["peak"].append(inst["peak_pct"]); r["total_ms"].append(inst["run_us"] / 1000); r["draw_us_frame"].append(draw)
            for k, v in d["limits"].items() if isinstance(d.get("limits"), dict) else []:
                pass
out = {}
for (s, n, c), r in sorted(res.items()):
    row = {k: round(statistics.median(v), 1) for k, v in r.items()}
    out.setdefault(s, {}).setdefault(n, {})[c] = {**row, "all": r}
for s in out:
    for n in out[s]:
        print(f"{s:14s} {n:15s}", "  ".join(f"{c}: peak {out[s][n][c]['peak']}% total {out[s][n][c]['total_ms']}ms draw {out[s][n][c]['draw_us_frame']}us/frame" for c in chips if c in out[s][n]))
json.dump(out, open(os.path.join(ROOT, "scores/cathedral_v10/cpu_compare_out.json"), "w"), indent=1)
