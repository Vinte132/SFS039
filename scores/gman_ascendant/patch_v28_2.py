#!/usr/bin/env python3
"""Builds chips/gman_ascendant/gman_v28_2.txt from gman_v28_1.txt (spec specs/gman_v28_2.md).
Every edit must match exactly once, or the script stops.   python3 scores/gman_ascendant/patch_v28_2.py"""
import os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "chips", "gman_ascendant")
s = open(os.path.join(D, "gman_v28_1.txt"), encoding="utf-8", newline="").read()
PARTS = []
COLLECTOR_LUA = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "collector_client.lua"), encoding="utf-8").read()
SERVER_LUA = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "collector_server.lua"), encoding="utf-8").read()


def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)


def part(fn):
    PARTS.append(fn)
    return fn


@part
def dust_shapes():
    # the 15 dust cluster shapes: built at start-up as a job in small steps, not at their first use in a fight
    global s
    # 1. the shape search in steps
    rep("""function Z.dGen(seed, kind)
    local rng = Z.dRNG(seed)""", """function Z.dGenStart(seed, kind)
    local rng = Z.dRNG(seed)""")
    i = s.index("    for _ = 1, want * 30 do\n        if C.n >= want then break end\n")
    j = s.index("    end\n    table.sort(C.ord, function(a, b) return C.r[a] > C.r[b] end)", i)
    k = s.index("    return C\nend\n", j) + len("    return C\nend\n")
    body = s[i + len("    for _ = 1, want * 30 do\n        if C.n >= want then break end\n"):j]
    s = s[:i] + """    -- v28.2: the search for places runs in steps, so the start-up job can spread it over frames.
    -- G.step(k): up to k more tries; true when the shape is complete. The result does not depend on k.
    local G = { C = C, tries = 0 }
    function G.step(k)
        local stop = mmin(G.tries + k, want * 30)
        while G.tries < stop and C.n < want do
            G.tries = G.tries + 1
""" + body + """        end
        if G.tries < want * 30 and C.n < want then return false end
        table.sort(C.ord, function(a, b) return C.r[a] > C.r[b] end)     -- biggest first: they survive a smaller budget
        return true
    end
    return G
end
function Z.dGen(seed, kind)
    local G = Z.dGenStart(seed, kind)
    G.step(1e9)
    return G.C
end
""" + s[k:]
    # 2. the light in rows
    rep("""function Z.dLight(C, sx, sy, sz)
    local n, PX, PY, PZ, R = C.n, C.x, C.y, C.z, C.r
    local L, A = {}, {}
    for i = 1, n do""", """function Z.dLightRows(C, sx, sy, sz, L, A, i0, i1)        -- (v28.2: rows i0..i1, so the job can spread it)
    local n, PX, PY, PZ, R = C.n, C.x, C.y, C.z, C.r
    for i = i0, i1 do""")
    rep("""    C.L, C.A = L, A
end
-- the map's sun (checked now and then); a changed sun relights the clusters""", """end
function Z.dLight(C, sx, sy, sz)
    local L, A = {}, {}
    Z.dLightRows(C, sx, sy, sz, L, A, 1, C.n)
    C.L, C.A = L, A
end
-- the map's sun (checked now and then); a changed sun relights the clusters""")
    rep("""    if key ~= D.sunKey then D.sunKey, D.cache = key, {} end
end""", """    if key ~= D.sunKey then
        D.sunKey, D.cache = key, {}
        if D.preOn then Z.dPrebuild() end               -- (v28.2: relight the shapes as a job)
    end
end""")
    rep("""-- five shapes of each kind, built and lit the first time they are needed, then reused
function Z.dCluster(seed, kind)
    local D = Z.D
    local key = kind .. (seed % 5)
    local C = D.cache[key]
    if not C then
        C = Z.dGen(9173 + (seed % 5) * 7919 + #kind * 131, kind)
        Z.dLight(C, D.sun[1], D.sun[2], D.sun[3])
        D.cache[key] = C
    end
    return C
end""", """-- five shapes of each kind, reused. v28.2: all 15 are built and lit at start-up by the "dust shapes" job of Z.TE,
-- in small steps under the build cap. Before, each was made at its first use: about 3 ms in the middle of a fight,
-- and up to four in one frame. A shape that is asked for before the job reached it is still made at once.
-- D.gen: the shapes (they do not depend on the sun); D.cache: the lit ones.
Z.D.gen, Z.D.kinds = {}, { "burst", "ring", "column" }
function Z.dSeed(kind, s) return 9173 + s * 7919 + #kind * 131 end
function Z.dCluster(seed, kind)
    local D = Z.D
    local s = seed % 5
    local key = kind .. s
    local C = D.cache[key]
    if not C then
        C = D.gen[key] or Z.dGen(Z.dSeed(kind, s), kind)
        Z.dLight(C, D.sun[1], D.sun[2], D.sun[3])
        D.gen[key], D.cache[key] = C, C
    end
    return C
end
function Z.dPrebuild()
    local D = Z.D
    D.preOn = true
    local c, G, L, A, row = 0, nil, nil, nil, 0          -- the shape in work (0..14), its search, its light rows
    Z.TE.add("dust shapes", { n = 64, ticks = 1, check = 1, iter = function()
        if c >= #D.kinds * 5 then return false end
        local kind, s = D.kinds[mfloor(c / 5) + 1], c % 5
        local key = kind .. s
        if D.cache[key] then c, G, L = c + 1, nil, nil return end       -- (made already, here or by a cloud)
        local C = D.gen[key]
        if not C then                                    -- one step of the search (40 tries)
            G = G or Z.dGenStart(Z.dSeed(kind, s), kind)
            if G.step(40) then D.gen[key], G = G.C, nil end
            return
        end
        G = nil
        if not L then L, A, row = {}, {}, 0 end          -- one step of the light (6 rows)
        local to = mmin(C.n, row + 6)
        Z.dLightRows(C, D.sun[1], D.sun[2], D.sun[3], L, A, row + 1, to)
        row = to
        if row >= C.n then
            C.L, C.A, D.cache[key] = L, A, C
            c, L = c + 1, nil
        end
    end })
end""")
    rep("""    Z.TE.tick(CFG.buildBudget)                     -- v28.1: every one-time build, under one cap""",
        """    if CFG.dustClouds and Z.D.ready and not Z.D.preOn then Z.dSun(t) Z.dPrebuild() end
    Z.TE.tick(CFG.buildBudget)                     -- v28.1: every one-time build, under one cap""")


@part
def collector():
    # in-game collector: "!gman prof [seconds | off]" times every subsystem and effect call on the owner's game
    rep("""GMAN_SYS = Z.SYS                      -- (the subsystem-health list, read by the score scenarios)""",
        """GMAN_SYS = Z.SYS                      -- (the subsystem-health list, read by the score scenarios)
Z.PROF = { on = false }               -- v28.2 collector (below, before Z.shakeAt); off: one test per Z.run call
GMAN_PROF = Z.PROF""")
    rep("""    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
    local e = S.err[name]
    if not e then e = { n = 0 } S.err[name] = e S.order[#S.order + 1] = name end
    e.n, e.msg, e.t = e.n + 1, tostring(a), curtime()""",
        """    local P = Z.PROF
    local c0, outer
    if P.on then c0, outer = cpuUsed(), P.child P.child = 0 end
    local ok, a, b = pcall(f, ...)
    if c0 and P.on then P.note(name, c0, outer) end
    if ok then return a, b end
    local e = S.err[name]
    if not e then e = { n = 0 } S.err[name] = e S.order[#S.order + 1] = name end
    e.n, e.msg, e.t = e.n + 1, tostring(a), curtime()""")
    rep("""function Z.shakeAt(x, y, z, amt)""", COLLECTOR_LUA + """function Z.shakeAt(x, y, z, amt)""")
    # the think hook's end, so a frame can be closed after it
    rep("""hook.add("think", "gm_think", function()
    local t = curtime()""", """Z.thinkFn = function()
    local t = curtime()""")
    rep("""    Z.run("animate", animate, t, dt * every)
end)
hook.add("removed", "gm_cleanup", function()""", """    Z.run("animate", animate, t, dt * every)
end
hook.add("think", "gm_think", function()
    Z.thinkFn()
    if Z.PROF.on then Z.PROF.frame() end            -- v28.2 collector: close the frame
end)
hook.add("removed", "gm_cleanup", function()""")
    # server half
    rep("""    -- !gman commands, from chat or from the DEL menu; true when the command was one of ours
    local function runCmd(cmd)""", SERVER_LUA + """    -- !gman commands, from chat or from the DEL menu; true when the command was one of ours
    local function runCmd(cmd)""")
    rep("""        elseif string.sub(cmd, 1, 9) == "!gman sfx" then""", """        elseif string.sub(cmd, 1, 10) == "!gman prof" then
            local arg = string.trim(string.sub(cmd, 11))
            PROFS.start(arg == "off" and 0 or mclamp(mfloor(tonumber(arg) or 30), 5, 300))
        elseif string.sub(cmd, 1, 9) == "!gman sfx" then""")
    rep("""    v28.1  THINK ENGINE (chips/think_research in the repo) for the one-time builds.""",
        """    v28.2  DUST SHAPES AT START-UP: the 15 dust cloud shapes were each built at their first use, about 3 ms in the
           middle of a fight and up to four in one frame (the worst frames of the chip). They are now a start-up
           job of Z.TE, in small steps under the build cap. A shape that is needed early is still made at once.
           COLLECTOR: "!gman prof" (30 s; "!gman prof 120"; "!gman prof off") measures the real costs on the
           owner's game: own time of every subsystem, every effect call, each frame's CPU time, the load, and
           the server's load. It prints a summary and writes data/sf_filedata/gman_prof.txt. Off, it costs one
           test per subsystem call. Nothing in the chip reads the numbers.
    v28.1  THINK ENGINE (chips/think_research in the repo) for the one-time builds.""")


def build(out="gman_v28_2.txt"):
    for p in PARTS:
        p()
    rep('--@name G-Man Ascendant v28.1 Cyber Ronin (all in one)', '--@name G-Man Ascendant v28.2 Cyber Ronin (all in one)')
    open(os.path.join(D, out), "w", encoding="utf-8", newline="").write(s)
    print("ok", len(s))


if __name__ == "__main__":
    build()
