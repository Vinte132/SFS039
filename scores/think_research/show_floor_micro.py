#!/usr/bin/env python3
"""Print results/think_research_floor_micro.json as a table (median us per op, sim; range over repeats)."""
import json, os, sys
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
d = json.load(open(sys.argv[1] if len(sys.argv) > 1 else os.path.join(REPO, "results", "think_research_floor_micro.json")))
S = {(e["profile"], e["gc"]): e for e in d["summary"]}
print("fails", sum(1 for r in d["runs"] if r.get("fail")), "runs", len(d["runs"]))
names = list(S[("public", "off")]["median"].keys())
print("%-26s %8s %8s %8s %8s | pub-off range" % ("test", "pub_off", "pub_in", "x64_off", "x64_in"))
for n in sorted(names):
    e = S[("public", "off")]
    print("%-26s %8s %8s %8s %8s | %s..%s" % (n, *(S[k]["median"].get(n) for k in [("public", "off"), ("public", "on"), ("x64", "off"), ("x64", "on")]), e["min"].get(n), e["max"].get(n)))
