#!/usr/bin/env python3
"""Proof tests for sfsim audit items 1-3 (specs/sfsim_upgrades.md). Prints PASS/FAIL per item.

  python3 tests/test_cpu.py [--sim path/to/sfsim.py]

1 gc        Lua GC outside the timed window (core.lua):
            a) same work every tick -> tick max < 3x tick avg (3 runs);
            b) one call that allocates 3 M tables keeps the sim under 100 MB RSS (cap on the paused GC);
            c) heap at the end of a 10 s mech_v3/walk run within 1.5x of its start (G.ramUsed() tracked);
            d) mech_v3/walk peak over 10 runs: median absolute deviation <= that of gc_in_cpu=true;
            e) 1000 x the body of the cpu_probe row Vector_new per tick for 3 s reads 0.67x..1.5x of 1000 x that
               in-game row (median of 5; the in-game check of spec item 1 test b). table_insert printed as INFO.
2 negcharge charged engine calls cost game_us of their probe row (cpuprofile.lua):
            a) every hook avg > 0 and tick avg > 0 for 200 find.byClass/tick and 300 setPos+setAngles/tick,
               on all 4 CPU profiles;
            b) neg_find on dedicated: tick avg >= 200 x game_us find_byClass (read from cpu_dedicated.json; 272 us);
            c) net cost per call ((N calls - N empty Lua calls) / N, dedicated, median of 5) within
               [game_us - 0.1, game_us + 0.3] us of the row (argument cost taken out). The +0.3 us allows the
               wrapper time the sim cannot time per call (measured +0.03..0.2 us) and run-to-run noise;
            d) chip callbacks inside a charged call stay chip CPU: a heavy find.byClass / trace.line filter and a
               filter making 300 getPos calls per entity read 0.8x..1.25x of the same work done after the call
               (median of 5);
            e) find.byClass with 40 results, read by the chip itself through cpuUsed() in the middle of its call:
               net per call within [want - 0.5, want + 1.0] us (measured +0.34..+0.61: wrapper time, see c), want = game_us + 39 x (lua_closure_call +
               2 x lua_table_rw) (cpuprofile.lua FIND_N0/PER).
3 optcfg    opt and sweep keep the scenario cfg and --set (merge with --param, not replace).
"""
import argparse
import json
import os
import re
import statistics
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CPU = os.path.join(HERE, "cpu")
DEFAULT_SIM = os.path.join(os.path.dirname(HERE), "scripts", "sfsim.py")
PROFILES = ("dedicated", "public", "x64", "singleplayer")
REPO = os.path.dirname(os.path.dirname(HERE))
GAMEDATA = os.path.join(os.path.dirname(HERE), "scripts", "engine", "gamedata")


def run(sim, chip, scen, td, extra=(), full=False):
    out = os.path.join(td, "out")
    p = subprocess.run([sys.executable, sim, "run", chip, "-s", scen, "--no-story", "--no-frames", "-o", out, *extra],
                       capture_output=True, text=True, timeout=300)
    rep = json.load(open(os.path.join(out, "report.json")))
    server = next(c for c in rep["cpu"] if c["inst"] == "server")
    hot = {h[0]: (h[1], h[2], h[3]) for h in server["hot"]}
    return (hot, server, rep) if full else (hot, p.stdout)


def spread(v):
    return max(v) - min(v)


def mad(v):  # median absolute deviation: one run slowed by the host (another job) does not move it, unlike max-min
    m = statistics.median(v)
    return statistics.median(abs(x - m) for x in v)


def maxrss_mb(cmd):
    code = ("import resource,subprocess,sys;subprocess.run(sys.argv[1:],capture_output=True);"
            "print(resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)")
    p = subprocess.run([sys.executable, "-c", code, *cmd], capture_output=True, text=True, timeout=300)
    return int(p.stdout.strip()) / 1024


def scen(td, name, d):
    path = os.path.join(td, name)
    json.dump(d, open(path, "w"))
    return path


def test_gc(sim, td):
    ok, lines = True, []
    s = scen(td, "gc.json", {"duration": 2, "cpu_profile": "dedicated", "cpu_server": 10})
    for i in range(3):
        hot, _ = run(sim, os.path.join(CPU, "gc_alloc_tick.txt"), s, td)
        avg, mx, _ = hot["tick"]
        good = avg > 0 and mx < 3 * avg
        ok &= good
        lines.append(f"  gc_alloc_tick run {i + 1}: tick avg {avg}us max {mx}us ratio {mx / max(avg, 1):.2f} (need < 3) {'ok' if good else 'BAD'}")
    s2 = scen(td, "gcb.json", {"duration": 1, "cpu_profile": "public", "cpu_server": 10})
    mb = maxrss_mb([sys.executable, sim, "run", os.path.join(CPU, "gc_alloc_burst.txt"), "-s", s2, "--no-story", "--no-frames",
                    "-o", os.path.join(td, "out")])
    good = mb < 100
    ok &= good
    lines.append(f"  gc_alloc_burst: max RSS {mb:.0f} MB (need < 100) {'ok' if good else 'BAD'}")

    mech, walk = os.path.join(REPO, "chips", "mech", "mech_v3.txt"), os.path.join(REPO, "scores", "mech_v3", "walk.json")
    if os.path.exists(mech) and os.path.exists(walk):
        w = json.load(open(walk))
        w.update(duration=10, track={"ram": "G.ramUsed()"}, track_every=0.5)
        peaks = {}
        for mode in (False, True):
            w["gc_in_cpu"] = mode
            sw = scen(td, f"walk_{mode}.json", w)
            peaks[mode] = []
            for i in range(10):
                _, server, rep = run(sim, mech, sw, td, full=True)
                peaks[mode].append(server["peak_pct"])
                if not mode and i == 0:
                    ram = rep["track"]["ram"]
                    r0, r1 = ram[1] / 1024, ram[-1] / 1024
                    good = r1 < 1.5 * r0
                    ok &= good
                    lines.append(f"  mech_v3/walk 10 s heap: {r0:.1f} MB at 0.5 s -> {r1:.1f} MB at end, x{r1 / r0:.2f} (need < 1.5) {'ok' if good else 'BAD'}")
        a, b = peaks[False], peaks[True]
        # paused GC must not make the peaks worse: neither the typical run (median) nor the worst run (max).
        # MAD alone was flaky: it ignores the 21 % GC outlier runs that are the point of this check.
        good = statistics.median(a) <= statistics.median(b) and max(a) <= max(b)
        ok &= good
        lines.append(f"  mech_v3/walk peak % x10: {a} median {statistics.median(a):.1f} MAD {mad(a):.2f} (max-min {spread(a):.1f});"
                     f" gc_in_cpu=true {b} median {statistics.median(b):.1f} MAD {mad(b):.2f} (max-min {spread(b):.1f})"
                     f" (need median and max <=) {'ok' if good else 'BAD'}")
    else:
        lines.append("  mech_v3/walk: SKIP (chips/mech/mech_v3.txt or scores/mech_v3/walk.json not found)")

    prof = json.load(open(os.path.join(GAMEDATA, "cpu_dedicated.json")))
    game = prof["game_us"]
    sh = scen(td, "alloc_game.json", {"duration": 3, "cpu_profile": "dedicated", "cpu_server": 10})
    chip = os.path.join(td, "alloc_game.txt")
    for row, body, judged in ALLOC_CASES:
        open(chip, "w").write('--@name allocgame\n--@server\nhook.add("tick", "t", function() for i = 1, %d do %s end end)\n'
                              % (ALLOC_N, body))
        avgs = [run(sim, chip, sh, td)[0]["tick"][0] for _ in range(5)]
        want = ALLOC_N * game[row]
        r = statistics.median(avgs) / want
        good = 1 / 1.5 <= r <= 1.5
        if judged:
            ok &= good
        lines.append(f"  {ALLOC_N} x `{body}` per tick, dedicated, tick avg x5 {avgs}us vs {ALLOC_N} x game {row} {game[row]}us"
                     f" = {want:.0f}us: x{r:.2f} " + ("(need 0.67..1.5) " + ("ok" if good else "BAD") if judged else
                     "(INFO, not judged: the probe fit itself puts this row at lua_scale x sim_us / game_us = x%.2f)"
                     % (prof["lua_scale"] * prof["sim_us"][row] / game[row])))
    return ok, lines


# allocation loops whose body is exactly a cpu_probe row: a long run (3 s, GC outside the window, full collects between
# calls) must read close to N x the in-game row. table_insert is printed, not judged: the single lua_scale already puts
# that row x2.4 over game in the probe fit itself (lua-scale-spread), with or without allocation.
ALLOC_N = 1000
ALLOC_CASES = (("Vector_new", "local v = Vector(i, 0, 0)", True), ("table_insert", "local t = {} table.insert(t, i)", False))


# probe rows that hold argument building (same table as cpuprofile.lua ARGS), to get each function's own game cost
NET_CASES = {  # key: (probe row, args rows, charged loop body, empty-call loop body)
    "find.byClass": ("find_byClass", [], 'local t = find.byClass("prop_physics")', 'local t = noop("prop_physics")'),
    "Entity.getPos": ("Entity_getPos", [], "local p = me:getPos()", "local p = noop(me)"),
    "Hologram.setPos": ("Holo_setPos", ["Vector_new", "Vector_add"], "h:setPos(v)", "noop(h, v)"),
    "Hologram.setAngles": ("Holo_setAngles", ["Angle_new"], "h:setAngles(a)", "noop(h, a)"),
    "builtins.isValid": ("isValid", [], "local b = isValid(me)", "local b = noop(me)"),
}
NET_HDR = ('--@name netcost\n--@server\nlocal h = hologram.create(chip():getPos(), Angle(), "models/holograms/cube.mdl")\n'
           'local v, a, me = Vector(1, 2, 3), Angle(0, 1, 0), chip()\nlocal function noop() end\n')


# chip callbacks run by charged engine calls (find/trace filters), and the same chip work done after the call
CB_HDR = ('--@name cbcost\n--@server\nfor i = 1, 3 do prop.create(chip():getPos() + Vector(i * 40, 0, 50), Angle(),'
          ' "models/props_junk/wood_crate001a.mdl", true) end\n'
          'local function heavy() local s = 0 for k = 1, 20000 do s = s + k * 0.5 end return true end\n'
          'local a, b, n = chip():getPos() + Vector(0, 0, 50), chip():getPos() + Vector(200, 0, 50), 0\n')
CB_CASES = {
    "find heavy": ('local t = find.byClass("prop_physics", function(e) return heavy() end)',
                   'local t = find.byClass("prop_physics") for _ in ipairs(t) do heavy() end'),
    "trace heavy": ('local t = trace.line(a, b, function(e) heavy() return false end)',
                    'n = 0 local t = trace.line(a, b, function(e) n = n + 1 return false end) for i = 1, n do heavy() end'),
    "find getPos": ('local t = find.byClass("prop_physics", function(e) for i = 1, 300 do local p = e:getPos() end return true end)',
                    'local t = find.byClass("prop_physics") for _, e in ipairs(t) do for i = 1, 300 do local p = e:getPos() end end'),
}


def test_negcharge(sim, td):
    ok, lines = True, []
    for prof in PROFILES:
        s = scen(td, f"n_{prof}.json", {"duration": 1, "cpu_profile": prof, "cpu_server": 10})
        for chip in ("neg_find.txt", "neg_holo.txt"):
            hot, _ = run(sim, os.path.join(CPU, chip), s, td)
            bad = [f"{k} {v[0]}us" for k, v in hot.items() if v[0] <= 0 or v[1] < 0]
            good = not bad and hot.get("tick", (0,))[0] > 0
            ok &= good
            lines.append(f"  {prof:12s} {chip:13s} tick avg {hot.get('tick', ('-',))[0]}us max {hot.get('tick', ('', '-'))[1]}us"
                         + (f" negative: {', '.join(bad)}" if bad else "") + (" ok" if good else " BAD"))
    game = json.load(open(os.path.join(GAMEDATA, "cpu_dedicated.json")))["game_us"]
    need = 200 * game["find_byClass"]
    s = scen(td, "n_ded3.json", {"duration": 1, "cpu_profile": "dedicated", "cpu_server": 10})
    avgs = [run(sim, os.path.join(CPU, "neg_find.txt"), s, td)[0].get("tick", (0,))[0] for _ in range(3)]
    good = min(avgs) >= need
    ok &= good
    lines.append(f"  dedicated neg_find tick avg x3 {avgs}us (need >= 200 x find_byClass {game['find_byClass']} = {need:.0f}us)"
                 f" {'ok' if good else 'BAD'}")
    n = 1000
    chip = os.path.join(td, "netcost.txt")
    for key, (row, args, body, base) in NET_CASES.items():
        want = game[row] - sum(game[r] for r in args)
        t = {}
        for which, code in (("c", body), ("b", base)):
            open(chip, "w").write(NET_HDR + 'hook.add("tick", "t", function() for i = 1, %d do %s end end)\n' % (n, code))
            t[which] = statistics.median(run(sim, chip, s, td)[0]["tick"][0] for _ in range(5))
        net = (t["c"] - t["b"]) / n
        good = want - 0.1 <= net <= want + 0.3
        ok &= good
        lines.append(f"  dedicated net per call {key:19s} {net:6.3f}us (game_us {want:.4f}, need {want - 0.1:.3f}..{want + 0.3:.3f})"
                     f" {'ok' if good else 'BAD'}")
    for name, (inside, after) in CB_CASES.items():
        t = {}
        for which, code in (("in", inside), ("after", after)):
            open(chip, "w").write(CB_HDR + 'hook.add("tick", "t", function() %s end)\n' % code)
            t[which] = statistics.median(run(sim, chip, s, td)[0]["tick"][0] for _ in range(5))
        r = t["in"] / max(t["after"], 1)
        good = 0.8 <= r <= 1.25
        ok &= good
        lines.append(f"  dedicated callback {name:13s} in call {t['in']}us, after the call {t['after']}us, ratio {r:.2f}"
                     f" (need 0.8..1.25) {'ok' if good else 'BAD'}")
    per = game["lua_closure_call"] + 2 * game["lua_table_rw"]
    want = game["find_byClass"] + 39 * per
    open(chip, "w").write(MANY)
    sm = scen(td, "many.json", {"duration": 12, "cpu_profile": "dedicated", "cpu_server": 10})
    nets = []
    for _ in range(3):
        _, out = run(sim, chip, sm, td)
        m = re.search(r"net per call us\s+([-\d.e]+)\s+found\s+(\d+)", out)
        nets.append(round(float(m.group(1)), 3) if m and m.group(2) == "40" else None)
    good = None not in nets and all(want - 0.5 <= v <= want + 1.0 for v in nets)
    ok &= good
    lines.append(f"  dedicated find.byClass with 40 results, via cpuUsed() mid-call: net per call {nets}us (want {want:.2f} ="
                 f" {game['find_byClass']} + 39 x {per:.4f}, need {want - 0.5:.2f}..{want + 1.0:.2f}) {'ok' if good else 'BAD'}")
    return ok, lines


# 40 props, then each tick 50 find.byClass against 50 empty calls, timed by the chip itself (cpuUsed in the call)
MANY = """--@name many
--@server
local made, acc, cnt = 0, 0, 0
local function noop() end
hook.add("tick", "t", function()
    if made < 40 then
        while made < 40 and prop.canSpawn() do made = made + 1 prop.create(chip():getPos() + Vector((made % 10) * 40,
            math.floor(made / 10) * 40, 50), Angle(), "models/props_junk/wood_crate001a.mdl", true) end
        return
    end
    local n
    local a = cpuUsed()
    for i = 1, 50 do local t = find.byClass("prop_physics") n = #t end
    local b = cpuUsed()
    for i = 1, 50 do local t = noop("prop_physics") end
    local c = cpuUsed()
    acc, cnt = acc + (b - a) - (c - b), cnt + 1
    if cnt == 100 then print("net per call us", acc / cnt / 50 * 1e6, "found", n) end
end)
"""


def test_optcfg(sim, td):
    ok, lines = True, []
    chip, s = os.path.join(CPU, "opt_cfg.txt"), os.path.join(CPU, "opt_cfg.json")
    for cmd, param in (("opt", "tune=5:6"), ("sweep", "tune=5,6")):
        p = subprocess.run([sys.executable, sim, cmd, chip, "-s", s, "--param", param, "--set", "setk=7", "--no-story", "--no-frames",
                            "-o", os.path.join(td, "o_" + cmd)], capture_output=True, text=True, timeout=300)
        m = re.search(r"feasible \(0 errors\): (\d+)/(\d+)", p.stdout)
        err = re.search(r"error x\d+: (.*)", p.stdout)
        good = bool(m) and m.group(1) == m.group(2) and int(m.group(2)) > 0
        ok &= good
        lines.append(f"  {cmd} --param {param} --set setk=7: feasible {m.group(1) + '/' + m.group(2) if m else '?'}"
                     + (f" ({err.group(1)})" if err else "") + (" ok" if good else " BAD"))
    return ok, lines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sim", default=DEFAULT_SIM)
    ap.add_argument("--only", choices=("gc", "negcharge", "optcfg"))
    a = ap.parse_args()
    fails = 0
    with tempfile.TemporaryDirectory() as td:
        for name, fn in (("gc", test_gc), ("negcharge", test_negcharge), ("optcfg", test_optcfg)):
            if a.only and a.only != name:
                continue
            ok, lines = fn(os.path.abspath(a.sim), td)
            print(f"{'PASS' if ok else 'FAIL'} {name}")
            print("\n".join(lines))
            fails += not ok
    print(f"sim {a.sim}: {fails} item(s) failed")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
