#!/usr/bin/env python3
"""Fresh-process grid for probe chips whose 'dump' probe returns "k=v;k=v". Cells interleaved per repeat, --jobs 1.
  python3 scores/think_research/pern_grid.py CHIP SCEN1[,SCEN2] REPEATS OUTJSON KEY=v1,v2 [KEY=v1,v2 ...]
Prints the median (min-max) of each numeric field per cell."""
import itertools, json, os, statistics, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.dirname(os.path.dirname(HERE))
SIM = os.path.join(REPO, "sfsim-iterate", "scripts", "sfsim.py")
chip, scens, reps, outj = sys.argv[1], sys.argv[2].split(","), int(sys.argv[3]), sys.argv[4]
axes = [(a.split("=", 1)[0], a.split("=", 1)[1].split(",")) for a in sys.argv[5:]]
cells = [dict(zip([k for k, _ in axes], combo)) for combo in itertools.product(*[v for _, v in axes])]
tmp = tempfile.mkdtemp(prefix="perngrid_")
res = {}
for r in range(reps):
    for cell in cells:
        for sc in scens:
            key = os.path.splitext(os.path.basename(sc))[0] + " " + " ".join(f"{k}={v}" for k, v in cell.items())
            out = os.path.join(tmp, f"{abs(hash(key))}_{r}")
            args = [sys.executable, SIM, "run", chip, "--root", os.path.join(REPO, "chips"), "-s", sc, "--no-story", "--no-frames", "-o", out]
            for k, v in cell.items():
                args += ["--set", f"{k}={v}"]
            p = subprocess.run(args, capture_output=True, text=True)
            try:
                rep = json.load(open(os.path.join(out, "report.json")))
                d = dict(kv.split("=") for kv in rep["probes"]["dump"].split(";"))
                dead = any(c.get("dead") for c in rep["cpu"])
            except Exception as e:
                print("FAIL", key, (p.stdout + p.stderr)[-300:]); continue
            e = res.setdefault(key, {})
            for k, v in d.items():
                e.setdefault(k, []).append(float(v))
            e.setdefault("dead", []).append(1.0 if dead else 0.0)
    print("rep", r, "done", flush=True)
summ = {k: {f: {"median": statistics.median(v), "min": min(v), "max": max(v), "runs": v} for f, v in d.items()} for k, d in res.items()}
json.dump({"chip": chip, "repeats": reps, "summary": summ}, open(outj, "w"), indent=1)
for k, d in summ.items():
    print(f"{k:50}" + "  ".join(f"{f}={e['median']:.4g}[{e['min']:.4g}-{e['max']:.4g}]" for f, e in d.items() if f not in ("n", "dead")))
