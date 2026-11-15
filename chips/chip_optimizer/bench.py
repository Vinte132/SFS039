#!/usr/bin/env python3
"""Measure the Chip Optimizer on real chips: each chip plain vs linked, N runs each (median), same scenario.
Respects the writer's sim: refuses to run until story.md passes the gate, and logs one entry per chip.
Usage: bench.py [reps]"""
import argparse, json, os, re, shutil, statistics, sys

SF = os.path.expanduser("~/.claude/skills/synced/5b33756d-9173-4fdc-a6ea-d8977cd45c78_3297dc76-17bb-4785-bc3a-c323a6cb7e5c/sfsim-iterate/scripts")
sys.path.insert(0, SF)
import sfsim, story  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
CHIPS = os.path.dirname(HERE)
EX = os.path.join(os.path.dirname(CHIPS), "sfsim-iterate", "assets", "examples")
BENCH = os.path.join(HERE, "bench")
STORY = os.path.join(HERE, "story.md")
REPS = int(sys.argv[1]) if len(sys.argv) > 1 else 3

# name, chip, scenario (or None), duration override
SET = [
    ("hud_net", os.path.join(EX, "hud_net.txt"), os.path.join(EX, "hud_net.json"), None),
    ("screen_menu", os.path.join(EX, "screen_menu.txt"), os.path.join(EX, "screen_menu.json"), None),
    ("holo_arm", os.path.join(EX, "holo_arm.txt"), os.path.join(EX, "holo_arm.json"), None),
    ("t_rig", os.path.join(CHIPS, "cpu_governor", "t_rig.txt"), None, 5),
    ("sfdebug", os.path.join(CHIPS, "sfdebug.txt"), None, 5),
    ("space_sphere", os.path.join(CHIPS, "space_sphere", "space_sphere.txt"), os.path.join(CHIPS, "space_sphere", "build.json"), None),
    ("gman", os.path.join(CHIPS, "gman", "gman.txt"), None, 6),
    ("pocket_portal", os.path.join(CHIPS, "pocket_portal", "pocket_portal.txt"), None, 8),
    ("syn_heavy_hud", os.path.join(HERE, "synthetic", "heavy_hud.txt"), None, 5),
    ("syn_heavy_screen", os.path.join(HERE, "synthetic", "heavy_screen.txt"), None, 5),
    ("syn_idle_rig", os.path.join(HERE, "synthetic", "idle_rig.txt"), None, 6),
]
LINK = '--@include libs/optimizer.txt\nrequire("libs/optimizer.txt")\n'
PROBES = {"txt": "texts", "h1": "holo(1) and holo(1).pos", "h2": "holo(2) and holo(2).ang", "nh": "#holos"}


def link(src):
    """Insert the two link lines right after the leading block of --@ directives."""
    lines = src.splitlines(keepends=True)
    i = 0
    while i < len(lines) and (lines[i].startswith("--@") or not lines[i].strip()):
        i += 1
    return "".join(lines[:i]) + LINK + "".join(lines[i:])


def job_for(chip, scen, dur):
    a = argparse.Namespace(chip=chip, root=None, scenario=None, duration=dur, players=None, fps=None, cpu_scale=None,
                           set=[], no_frames=False, json=False, out=None, verbose=False, view="none", timeout=120)
    files, entry, _ = sfsim.load_chip(chip)
    job = sfsim.build_job(a, files, entry)
    if scen:
        sc = json.load(open(scen))
        for k, v in sc.items():
            job.setdefault(k, v)
    job.setdefault("probes", {}).update(PROBES)
    job.pop("expect", None)            # judged by comparing plain vs linked, not by the scenario's own asserts
    job.pop("score", None)
    if dur:
        job["duration"] = dur
    if os.environ.get("BENCH_FPS"):
        job["fps"] = float(os.environ["BENCH_FPS"])
    return job


def visual(rep):
    """Every 2D draw op of the last frame, normalised: type, colour, size, text and position relative to the group.
    Linked chips draw into chipopt render targets and blit them; blits and target clears are left out."""
    fr = (rep.get("frames") or [])
    if not fr:
        return None
    out = []
    groups = []
    for name, srf in (fr[-1].get("surfaces") or {}).items():
        ops = []
        for o in srf.get("ops") or []:
            tex = str(o.get("tex") or "")
            if tex.startswith("rt:chipopt_"):
                continue                                     # the optimizer's blit
            if name.startswith("rt:chipopt_") and o.get("o") == "rect" and o.get("x") == 0 and o.get("y") == 0 and o.get("w") == 1024:
                continue                                     # the optimizer's clear
            ops.append(o)
        if ops:
            groups.append(ops)
    for ops in groups:
        mx = min((o.get("x") or 0) for o in ops)
        my = min((o.get("y") or 0) for o in ops)
        for o in ops:
            out.append((o.get("o"), tuple(round(v) for v in (o.get("c") or [])), round(o.get("w") or 0), round(o.get("h") or 0),
                        str(o.get("text") or o.get("t") or ""), round((o.get("x") or 0) - mx), round((o.get("y") or 0) - my)))
    return sorted(out)


def measure(lua, job):
    runs = []
    for _ in range(REPS):
        rep = sfsim.run_full(lua, job, timeout=120)
        runs.append(rep)
    per = {}
    for rep in runs:
        for c in rep.get("cpu") or []:
            per.setdefault(c["inst"], []).append(c.get("run_us", 0))
    med = {k: statistics.median(v) for k, v in per.items()}
    return runs[-1], med


def main():
    probs = story.problems(STORY, "run")
    if probs:
        print("WRITER'S SIM FIRST:", *probs, sep="\n  - ")
        return 3
    os.makedirs(os.path.join(BENCH, "libs"), exist_ok=True)
    shutil.copy(os.path.join(HERE, "libs", "optimizer.txt"), os.path.join(BENCH, "libs", "optimizer.txt"))
    lua = sfsim.find_lua(quiet=True)
    rows = []
    for name, chip, scen, dur in SET:
        src = open(chip, encoding="utf-8").read()
        plain, linked = os.path.join(BENCH, name + ".txt"), os.path.join(BENCH, name + "_opt.txt")
        open(plain, "w", encoding="utf-8").write(src)
        open(linked, "w", encoding="utf-8").write(link(src))
        rp, mp = measure(lua, job_for(plain, scen, dur))
        rl, ml = measure(lua, job_for(linked, scen, dur))
        tp, tl = sum(mp.values()), sum(ml.values())
        cut = 100 * (1 - tl / tp) if tp else 0
        vp, vl = visual(rp), visual(rl)
        same_probe = (rp.get("probes") == rl.get("probes"))
        same_vis = (vp == vl)
        same = same_probe and same_vis
        ep, el = len(rp.get("errors") or []), len(rl.get("errors") or [])
        stats = (rl.get("probes") or {})
        rows.append((name, tp, tl, cut, same, ep, el, mp, ml))
        detail = " ".join(f"{k} {mp.get(k, 0):.0f}->{ml.get(k, 0):.0f}" for k in sorted(set(mp) | set(ml)))
        print(f"{name:16} plain {tp:9.0f} us  linked {tl:9.0f} us  cut {cut:6.1f}%  probes same: {same_probe}  draw ops same: {same_vis} ({len(vp or [])} ops)  errors {ep}->{el}")
        if not same_vis and vp is not None:
            a, b = set(vp), set(vl or [])
            print(f"{'':16} only plain: {sorted(a - b)[:3]}  only linked: {sorted(b - a)[:3]}")
        print(f"{'':14} {detail}")
        if not same:
            print(f"{'':14} plain  probes: {json.dumps(rp.get('probes'))[:300]}")
            print(f"{'':14} linked probes: {json.dumps(rl.get('probes'))[:300]}")
        for e in (rl.get("errors") or [])[:2]:
            print(f"{'':14} linked error: {e.get('msg')}")
        story.log_run(STORY, "bench", ["bench.py", name, f"reps={REPS}"], None, [
            f"{name} @ {os.environ.get('BENCH_FPS', '60')} fps: CPU (all instances, hook time, median of {REPS}) {tp:.0f} us -> {tl:.0f} us = **{cut:.1f}% less**",
            f"probes identical: {same_probe} · every 2D draw op identical: {same_vis} ({len(vp or [])} ops) · errors plain {ep}, linked {el}",
            "per instance: " + detail])
    json.dump([{"name": r[0], "plain_us": r[1], "linked_us": r[2], "cut_pct": r[3], "same": r[4], "err_plain": r[5],
                "err_linked": r[6], "plain": r[7], "linked": r[8]} for r in rows], open(os.path.join(HERE, "bench.json"), "w"), indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
