"""Markdown summary of a real-server sfci run (data/sfci/result.json)."""
import json
import sys

r = json.load(open(sys.argv[1]))
print(f"## Real Garry's Mod server run ({r.get('map')}, StarfallEx {r.get('sf')})\n")
if not r.get("ok", True):
    print(f"**Harness failed:** {r.get('why')}\n")
print("| chip | started | errors | CPU | report |\n|---|---|---|---|---|")
for c in r.get("chips", []):
    errs = "; ".join(c.get("errors") or []) or "none"
    cpu = f"{c.get('cpu_us', '?')} µs" if "cpu_us" in c else "?"
    rep = json.dumps(c.get("report")) if c.get("report") is not None else ""
    print(f"| {c.get('name')} | {'yes' if c.get('compiled') else 'no'} | {errs} | {cpu} | `{rep}` |")
print("\n| NPC | start hp | end hp |\n|---|---|---|")
for n in r.get("npcs", []):
    print(f"| {n.get('class')} | {n.get('start')} | {n.get('health')} |")
