#!/usr/bin/env python3
"""Digest of the final think_engine matrix -> results/think_research_engine.json + markdown table on stdout.
  python3 scores/think_research/te_summary.py [--tag TE_final]"""
import argparse, json, os

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
ORDER = ["think_engine_demo", "EB_engine", "V9_check", "v3_sliced", "v1_burst"]
SHORT = {"think_engine_demo": "think_engine", "EB_engine": "EB", "V9_check": "V9_check", "v3_sliced": "V3", "v1_burst": "V1"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tag", default="TE_final")
    a = ap.parse_args()
    s = json.load(open(os.path.join(REPO, "results", f"think_research_summary_{a.tag}.json")))["summary"]
    s.sort(key=lambda e: (e["N"], e["profile"] != "public", e["gc_in_cpu"], ORDER.index(e["variant"])))
    rows = []
    print("| N | prof | gc | variant | avg | sd | max [worst] | p99 | spikes [worst] | margin % | units/s (% target) | us/unit | dead |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for e in s:
        burst = e["variant"] == "v1_burst"
        target = e["N"] * 66.67 / (1 if burst else 10)
        u = e.get("units_s")
        pct = round(100 * u / target, 1) if u else None
        upu = round(e["avg_us"] * (1 if burst else 10) / e["N"], 2) if e.get("avg_us") is not None else None
        rows.append({"variant": SHORT[e["variant"]], "file": e["variant"], "N": e["N"], "profile": e["profile"],
                     "gc_in_cpu": e["gc_in_cpu"], "avg_us": e["avg_us"], "sd_us": e.get("sd_us"), "max_us": e["max_us"],
                     "max_us_worst": e.get("max_us_worst"), "p99_us": e["p99_us"], "spikes": e["spikes"],
                     "spikes_worst": e.get("spikes_worst"), "margin_pct": e["margin_pct"], "units_s": u,
                     "target_units_s": round(target), "throughput_pct": pct, "us_per_unit": upu,
                     "dead": f"{e['dead']}/{e['runs']}"})
        print(f"| {e['N']} | {e['profile']} | {'in' if e['gc_in_cpu'] else 'out'} | {SHORT[e['variant']]} | {e['avg_us']} | "
              f"{e.get('sd_us')} | {e['max_us']} [{e.get('max_us_worst')}] | {e['p99_us']} | {e['spikes']} [{e.get('spikes_worst')}] | "
              f"{e['margin_pct']} | {u} ({pct}) | {upu} | {e['dead']}/{e['runs']} |")
    out = os.path.join(REPO, "results", "think_research_engine.json")
    old = json.load(open(out)) if os.path.exists(out) else {}
    old["matrix"] = {"source": f"results/think_research_summary_{a.tag}.json, runs in think_research_runs_{a.tag}.json",
                     "note": "median of 5 interleaved fresh-process runs, --jobs 1; V1 target = N*66.67 (full pass every tick), "
                             "others N*6.667; us/unit = avg tick CPU / units per tick",
                     "rows": rows}
    json.dump(old, open(out, "w"), indent=1)
    print("\nwrote", out)


if __name__ == "__main__":
    main()
