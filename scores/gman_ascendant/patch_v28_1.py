#!/usr/bin/env python3
"""Builds chips/gman_ascendant/gman_v28_1.txt from gman_v28_0.txt + te_core.txt (spec specs/gman_think_engine.md).
Every edit must match exactly once, or the script stops.   python3 scores/gman_ascendant/patch_v28_1.py"""
import os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "chips", "gman_ascendant")
s = open(os.path.join(D, "gman_v28_0.txt"), encoding="utf-8", newline="").read()
core = open(os.path.join(D, "te_core.txt"), encoding="utf-8").read()
core = core[core.index("local TE = {"):].rstrip("\n")          # the code, without the file's header comment


def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)


rep('--@name G-Man Ascendant v28.0 Cyber Ronin (all in one)', '--@name G-Man Ascendant v28.1 Cyber Ronin (all in one)')
rep('''    v28.0  NOVA-30 PASS''', '''    v28.1  THINK ENGINE (chips/think_research in the repo) for the one-time builds. The effect chunks, the beams,
           the battle visuals, the Ronin mesh and the Meshy effects are now jobs of one pacer, Z.TE, that the think
           hook runs once a frame. All of them stop when the frame reaches CFG.buildBudget of the CPU limit;
           before, the chunks (8 a frame) and the battle visuals (6 a frame) were built whatever the frame cost.
           Each job still does one step a frame when the frame is busy, so a build is slower but never stops.
           What he does and how he looks is unchanged; the first second after he appears is lighter.
    v28.0  NOVA-30 PASS''')
rep('''    roninBudget = 0.25,     -- share of the CPU quota the one-time mesh build may use per frame''',
    '''    buildBudget = 0.25,     -- v28.1: the one-time builds stop when the frame reaches this share of the CPU limit''')

# the engine, inline (one table: this scope is at Lua's 200-local limit)
rep('''function Z.retryAll() Z.SYS.off = {} end''', '''function Z.retryAll() Z.SYS.off = {} end
-- v28.1 THINK ENGINE: paced jobs under one per-frame CPU cap. Source: chips/gman_ascendant/te_core.txt in the repo
-- (the think_engine pacer without its own hook and setPos queue). The think hook calls Z.TE.tick(CFG.buildBudget).
--   Z.TE.add(name, { n = units per pass, ticks = pass length, iter / item / range = work, min = units that run
--   every frame even past the cap, check = units between CPU checks })     Z.TE.has(name)     Z.TE.remove(name)
--   Z.TE.over(): has this frame reached the cap (for a job that slices its own work)
Z.TE = (function()
''' + core + '''
end)()
GMAN_TE = Z.TE.stats                  -- (ticks, capped, errors: read by the test scenarios)
-- a job that throws is stopped and listed with the other subsystems (DEL > System)
Z.TE.onError = function(name, err)
    local S = Z.SYS
    local e = S.err[name]
    if not e then e = { n = 0 } S.err[name] = e S.order[#S.order + 1] = name end
    e.n, e.msg, e.t = e.n + 1, tostring(type(err) == "table" and err.message or err), curtime()
    S.n = S.n + 1
    if IS_OWNER then pcall(print, "[G-Man] job '" .. name .. "' failed and was stopped: " .. e.msg) end
end''')

# mesh builds: the build coroutine yields at the engine's cap
rep('''function Z.RON.pace() if cpuUsed() > cpuMax() * CFG.roninBudget then coroutine.yield() end end''',
    '''function Z.RON.pace() if Z.TE.over() then coroutine.yield() end end''')

# effect chunks: a call makes at most `lim`
rep('''local function fxBuild()
    local made = 0
    for m, n in pairs(POOL_N) do
        local t = FX.pool[m]
        while #t < n and made < 8 do
            local okc, can = pcall(hologram.canSpawn)
            if okc and not can then FX.ready = true return end
            local ok, h = pcall(hologram.create, FAR, ZA, MDL[m])
            if not (ok and h) then FX.ready = true return end''',
    '''-- v28.1: one call makes at most `lim` chunks (the build job asks for one at a time). FX.ready: the first 8 exist,
-- effects may start. FX.full: every pool is complete. Out of holograms: the effects run with what exists and the
-- build tries again a second later (FX.waitT).
local function fxBuild(lim)
    local made = 0
    for m, n in pairs(POOL_N) do
        local t = FX.pool[m]
        while #t < n and made < lim do
            local okc, can = pcall(hologram.canSpawn)
            if okc and not can then FX.ready, FX.waitT = true, curtime() + 1 return end
            local ok, h = pcall(hologram.create, FAR, ZA, MDL[m])
            if not (ok and h) then FX.ready, FX.waitT = true, curtime() + 1 return end''')
rep('''            made = made + 1
        end
    end
    FX.ready = true
    if made == 0 then FX.full = true end
end''', '''            made = made + 1
        end
    end
    FX.made = (FX.made or 0) + made
    if made < lim then FX.ready, FX.full = true, true
    elseif FX.made >= 8 then FX.ready = true end
end''')

# the start-up build order as one unit function (was an if / elseif chain in the think hook)
i = s.index("local function beamBuild()")
j = s.index("    BEAM.built = true\nend\n", i) + len("    BEAM.built = true\nend\n")
s = s[:j] + '''-- v28.1: one step of the start-up builds, in their old order: the first 8 effect chunks, the beams, then the rest of
-- the chunks. It is the "holo build" job of Z.TE (up to 8 steps a frame, under the build cap). false = all built.
function Z.buildUnit()
    if not FX.ready then Z.run("fxBuild", fxBuild, 1)
    elseif not BEAM.built then Z.run("beamBuild", beamBuild)
    elseif FX.full then return false
    elseif not FX.waitT or curtime() >= FX.waitT then Z.run("fxBuild", fxBuild, 1) end
end
''' + s[j:]

# battle visuals
rep('''function Z.build()
    local V = Z.V
    V.bi = V.bi or 0
    local made = 0
    while V.bi < #Z.BUILD and made < 6 do''', '''function Z.build(lim)
    local V = Z.V
    V.bi = V.bi or 0
    local made = 0
    while V.bi < #Z.BUILD and made < lim do''')
rep('''    if not V.built then Z.run("build", Z.build) end''',
    '''    if not V.built and not Z.TE.has("battle build") then      -- (v28.1: a job, up to 6 a frame under the build cap)
        Z.TE.add("battle build", { n = 6, ticks = 1, check = 1, min = 1, iter = function()
            if Z.V.built then return false end
            Z.run("build", Z.build, 1)
        end })
    end''')

# Ronin mesh build -> job
rep('''        R.co, R.state = coroutine.create(R.build), "building"
    end
    if R.state == "building" then
        if cpuAverage() > cpuMax() * 0.6 then return end
        repeat
            if coroutine.status(R.co) == "dead" then
                R.state = R.built and "ready" or "failed"
                if R.built then
                    R.say("built, " .. R.tris .. " triangles, " .. (R.mode == "parts" and "animated in " .. #R.pmesh .. " parts" or "a rigid figure"))
                end
                break
            end
            local ok, err, err2 = pcall(coroutine.resume, R.co)
            if ok and err == false and err2 ~= nil then ok, err = false, err2 end   -- (a resume that reports instead of throwing)
            if not ok then
                R.state = "failed"
                R.say("could not be built, G-Man stays visible: " .. tostring(type(err) == "table" and err.message or err))
                return
            end
            if err == "wait" then return end             -- waiting on the game, not on CPU
        until cpuUsed() > cpuMax() * CFG.roninBudget
        return
    end''', '''        R.co, R.state = coroutine.create(R.build), "building"
        Z.TE.add("ronin mesh build", { n = 1, ticks = 1, min = 1, range = function() return Z.run("ronin mesh build", R.slice) end })
    end
    if R.state == "building" then return end''')
rep('''function Z.RON.step(t)''', '''-- v28.1: one slice of the build, a Z.TE job (one call a frame): resume it until the frame reaches the build cap.
-- true = the build ended (built or failed).
function Z.RON.slice()
    local R = Z.RON
    if R.state ~= "building" then return true end
    if cpuAverage() > cpuMax() * 0.6 then return end
    repeat
        if coroutine.status(R.co) == "dead" then
            R.state = R.built and "ready" or "failed"
            if R.built then
                R.say("built, " .. R.tris .. " triangles, " .. (R.mode == "parts" and "animated in " .. #R.pmesh .. " parts" or "a rigid figure"))
            end
            return true
        end
        local ok, err, err2 = pcall(coroutine.resume, R.co)
        if ok and err == false and err2 ~= nil then ok, err = false, err2 end   -- (a resume that reports instead of throwing)
        if not ok then
            R.state = "failed"
            R.say("could not be built, G-Man stays visible: " .. tostring(type(err) == "table" and err.message or err))
            return true
        end
        if err == "wait" then return end                 -- waiting on the game, not on CPU
    until Z.TE.over()
end
function Z.RON.step(t)''')

# Meshy effects build -> job
rep('''        X.co, X.state = coroutine.create(X.build), "building"
    end
    if X.state == "building" then
        if cpuAverage() > cpuMax() * 0.6 then return end
        repeat
            if coroutine.status(X.co) == "dead" then
                X.state = X.built and "ready" or "failed"
                break
            end
            local ok, err, err2 = pcall(coroutine.resume, X.co)
            if ok and err == false and err2 ~= nil then ok, err = false, err2 end
            if not ok then
                X.state = "failed"
                X.say("could not be built, the plain effects stay: " .. tostring(type(err) == "table" and err.message or err))
                return
            end
        until cpuUsed() > cpuMax() * CFG.roninBudget
        return
    end''', '''        X.co, X.state = coroutine.create(X.build), "building"
        Z.TE.add("meshy fx build", { n = 1, ticks = 1, min = 1, range = function() return Z.run("meshy fx build", X.slice) end })
    end
    if X.state == "building" then return end''')
rep('''function Z.MX.step(t)''', '''-- v28.1: one slice of the build, a Z.TE job (see Z.RON.slice). true = the build ended.
function Z.MX.slice()
    local X = Z.MX
    if X.state ~= "building" then return true end
    if cpuAverage() > cpuMax() * 0.6 then return end
    repeat
        if coroutine.status(X.co) == "dead" then
            X.state = X.built and "ready" or "failed"
            return true
        end
        local ok, err, err2 = pcall(coroutine.resume, X.co)
        if ok and err == false and err2 ~= nil then ok, err = false, err2 end
        if not ok then
            X.state = "failed"
            X.say("could not be built, the plain effects stay: " .. tostring(type(err) == "table" and err.message or err))
            return true
        end
    until Z.TE.over()
end
function Z.MX.step(t)''')

# think hook: the builds are jobs; the engine runs where the builds ran (first in the frame)
rep('''    if not GM.ok then if not Z.run("gmBuild", gmBuild) then return end
    elseif not FX.ready then Z.run("fxBuild", fxBuild)
    elseif not BEAM.built then Z.run("beamBuild", beamBuild)
    elseif not FX.full then Z.run("fxBuild", fxBuild) end
    Z.run("ronin mesh", Z.RON.step, t)
    Z.run("meshy fx", Z.MX.step, t)''', '''    if not GM.ok then if not Z.run("gmBuild", gmBuild) then return end end
    if not FX.full and not Z.TE.has("holo build") then
        Z.TE.add("holo build", { n = 8, ticks = 1, check = 1, min = 1, iter = Z.buildUnit })
    end
    Z.run("ronin mesh", Z.RON.step, t)
    Z.run("meshy fx", Z.MX.step, t)
    Z.TE.tick(CFG.buildBudget)                     -- v28.1: every one-time build, under one cap''')

assert "roninBudget" not in s
open(os.path.join(D, "gman_v28_1.txt"), "w", encoding="utf-8", newline="").write(s)
print("ok", len(s))
