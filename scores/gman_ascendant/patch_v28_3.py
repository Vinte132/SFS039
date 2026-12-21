#!/usr/bin/env python3
"""Builds chips/gman_ascendant/gman_v28_3.txt from gman_v28_2.txt + te_core.txt + dt_core.txt (spec specs/gman_v28_3.md).
Every edit must match exactly once, or the script stops.   python3 scores/gman_ascendant/patch_v28_3.py"""
import os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "chips", "gman_ascendant")
s = open(os.path.join(D, "gman_v28_2.txt"), encoding="utf-8", newline="").read()


def body(name, first):
    # a module's code without its header comment
    t = open(os.path.join(D, name), encoding="utf-8").read()
    return t[t.index(first):].rstrip("\n")


def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)


def build(out="gman_v28_3.txt"):
    global s
    rep('--@name G-Man Ascendant v28.2 Cyber Ronin (all in one)', '--@name G-Man Ascendant v28.3 Cyber Ronin (all in one)')
    rep('chip = "G-Man Ascendant v28.2", realm = "owner client"', 'chip = "G-Man Ascendant v28.3", realm = "owner client"')
    rep("""    v28.2  DUST SHAPES AT START-UP:""", """    v28.3  DYNAMIC THINK CORE: the scheduler of the Tidal Array chip (Dynamic Think v2.1: plan, debit, account) now
           runs the pacer Z.TE. Each frame it sets how much CPU time and how many steps the one-time builds get,
           where v28.1 used one fixed share (CFG.buildBudget). The budget is CFG.core.share of the CPU limit, never
           more than CFG.core.maxSeconds, and never past CFG.core.current of the limit for the whole frame. It is
           halved when the load passes CFG.core.light, and the builds hold when it passes CFG.core.stop (until it
           falls below CFG.core.resume). A step that runs long is paid back by the next frames; frames where
           nothing fits make it skip frames and then try a longer slice. On a hold each build still does its one
           step a frame, as before. What he does and how he looks is unchanged.
    v28.2  DUST SHAPES AT START-UP:""")
    rep("""    buildBudget = 0.25,     -- v28.1: the one-time builds stop when the frame reaches this share of the CPU limit
""", """    core = {                -- v28.3: the Dynamic Think core that paces the one-time builds (Z.CORE; all shares are of the CPU limit)
        share = 0.25,       -- a frame's build time (v28.1's buildBudget)
        maxSeconds = 0.0015,   -- s: ... and never more than this, whatever the limit is
        current = 0.80,     -- the builds never take the whole frame past this
        light = 0.48,       -- load from which the build time and the steps a frame are halved
        stop = 0.72,        -- load at which the builds hold (one step a frame each) ...
        resume = 0.56,      -- ... until it is below this
        safety = 1.3,       -- a step is started only if this many times its usual cost still fits
        smooth = 0.18,      -- how fast the usual cost of a step follows the measured one (1 = at once)
        maxSkips = 4,       -- frames skipped at most between tries when nothing fits
        probeAfter = 60,    -- good frames before one skipped frame is given back
        maxBatch = 96,      -- steps a frame at most
    },
""")
    # the pacer with TE.run / TE.due, and the core beside it
    i = s.index("Z.TE = (function()\n")
    j = s.index("return TE\nend)()\n", i) + len("return TE\nend)()\n")
    s = s[:i] + "Z.TE = (function()\n" + body("te_core.txt", "local TE = {") + "\nend)()\n" + """-- v28.3 DYNAMIC THINK CORE: the Tidal Array's scheduler. Source: chips/gman_ascendant/dt_core.txt in the repo.
-- Z.pace (before Z.thinkFn) calls Z.CORE.drive(Z.TE, ...) once a frame: plan -> Z.TE.run(deadline, steps) -> account -> debit.
Z.CORE = (function(...)
""" + body("dt_core.txt", "local C = ...") + """
end)(CFG.core)
GMAN_CORE = Z.CORE.stats              -- (plans, holds, late, paused: read by the test scenarios)
if Z.CORE.bad and IS_OWNER then pcall(print, "[G-Man] CFG.core is not valid: the core runs on its own defaults") end
""" + s[j:]
    rep("-- (the think_engine pacer without its own hook and setPos queue). The think hook calls Z.TE.tick(CFG.buildBudget).",
        "-- (the think_engine pacer without its own hook and setPos queue). v28.3: the think hook runs it through Z.CORE (Z.pace).")
    # the two builds that slice their own work: not counted in steps, they stop at the deadline
    rep("""Z.TE.add("ronin mesh build", { n = 1, ticks = 1, min = 1, range""", """Z.TE.add("ronin mesh build", { n = 1, ticks = 1, min = 1, slice = true, range""")
    rep("""Z.TE.add("meshy fx build", { n = 1, ticks = 1, min = 1, range""", """Z.TE.add("meshy fx build", { n = 1, ticks = 1, min = 1, slice = true, range""")
    # the think hook
    rep("""Z.thinkFn = function()
    local t = curtime()
    local dt = mclamp(timer.frametime(), 0.001, 0.05)
""", """-- v28.3: one frame of the one-time builds under the Dynamic Think core. c0 = cpuUsed() at the start of the think hook.
function Z.pace(t, c0, dt)
    local K = Z.CORE
    K.load = QUAL.load                              -- (this frame's reading of the load governor: own and total average)
    K.drive(Z.TE, t, c0, 1 / dt)
end
Z.thinkFn = function()
    local c0 = cpuUsed()
    local t = curtime()
    local dt = mclamp(timer.frametime(), 0.001, 0.05)
""")
    rep("""    Z.TE.tick(CFG.buildBudget)                     -- v28.1: every one-time build, under one cap
""", """    Z.pace(t, c0, dt)                              -- v28.3: every one-time build, under the Dynamic Think core
""")
    # collector: the core's numbers for the measured time
    rep("P.tier, P.te0 = 0, 0, 0, { 0, 0, 0 }, Z.TE.stats.capped", "P.tier, P.te0 = 0, 0, 0, { 0, 0, 0 }, Z.TE.stats.capped\n    P.k0 = { Z.CORE.stats.holds, Z.CORE.stats.late, Z.CORE.stats.paused }")
    rep("        build_ticks_capped = Z.TE.stats.capped - P.te0,\n", """        build_ticks_capped = Z.TE.stats.capped - P.te0,
        core = { holds = Z.CORE.stats.holds - P.k0[1], late = Z.CORE.stats.late - P.k0[2], paused = Z.CORE.stats.paused - P.k0[3], skips = Z.CORE.skips },
""")
    assert "buildBudget =" not in s and "TE.tick(CFG" not in s
    open(os.path.join(D, out), "w", encoding="utf-8", newline="").write(s)
    print("ok", len(s))


if __name__ == "__main__":
    build()
