"""Merge sim-farm shard results: print a Markdown summary and write best.json."""
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "sfsim-iterate" / "scripts"))
from sfsim import distinct_top  # noqa: E402

root = pathlib.Path(sys.argv[1])
results, metas = [], []
for d in sorted(root.glob("shard-*")):
    r, m = d / "results.json", d / "meta.json"
    if r.exists():
        results += json.loads(r.read_text())
    if m.exists():
        metas.append(json.loads(m.read_text()))

# a config that broke an expect limit (expect: false) is never a winner, whatever its score
ok = [r for r in results if r.get("errors", 0) == 0 and r.get("score") is not None and r.get("expect") is not False]
over = sum(r.get("expect") is False for r in results)
ok.sort(key=lambda r: r["score"], reverse=True)
top = distinct_top(ok, 5)  # the best 5 that are not near-copies of each other

runs = sum(m["runs"] for m in metas)
cores = sum(m["cores"] for m in metas)
wall = max((m["secs"] for m in metas), default=0)
rate = sum(m["runs"] / m["secs"] for m in metas if m["secs"] > 0)

print("## sim farm result\n")
print(f"- Machines that finished: **{len(metas)}** ({cores} cores total)")
print(f"- Sim runs: **{runs:,}** (kept as valid: {len(ok):,}; rejected by expect limits: {over:,})")
print(f"- Slowest machine: {wall:.1f} s · combined speed: **{rate:,.0f} runs/s**\n")
if ok:
    print("| # | score | cfg | probes |\n|---|---|---|---|")
    for i, r in enumerate(top, 1):
        print(f"| {i} | {r['score']:.4g} | `{json.dumps(r['cfg'])}` | `{json.dumps(r.get('probes', {}))}` |")
    print(f"\nBest CFG: `{json.dumps(ok[0]['cfg'])}`")
else:
    print("No valid result: every config had errors or broke an expect limit.")

pathlib.Path("best.json").write_text(json.dumps(
    {"best": top, "machines": len(metas), "runs": runs, "runs_per_sec": rate}, indent=1))
