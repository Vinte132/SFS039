-- ============================================================================
-- v28.2 COLLECTOR: real costs from the game. Chat: "!gman prof" (30 s), "!gman prof 120", "!gman prof off".
-- While it runs, on the owner's game only: every subsystem (each Z.run name) is timed with its own time (the
-- subsystems it calls are taken out), every effect call below is timed whole, and each frame adds its CPU time and
-- the load. The server samples its own load 10 times a second and sends it at the end. Then the owner's game
-- prints a summary and writes data/sf_filedata/gman_prof.txt (JSON). Nothing in the chip reads these numbers.
-- One timing costs two cpuUsed() calls; that cost is measured at the start and reported as probe_us.
-- ============================================================================
function Z.PROF.note(name, c0, outer)
    local P = Z.PROF
    local el = cpuUsed() - c0
    local r = P.sub[name]
    if not r then r = { n = 0, s = 0, mx = 0 } P.sub[name] = r end
    r.n, r.s = r.n + 1, r.s + (el - P.child)
    if el > r.mx then r.mx = el end
    P.child = outer + el
end
function Z.PROF.wrapf(name, f)
    local r = { n = 0, s = 0, mx = 0 }
    Z.PROF.leaf[name] = r
    return function(...)
        local c0 = cpuUsed()
        local a = f(...)
        local el = cpuUsed() - c0
        r.n, r.s = r.n + 1, r.s + el
        if el > r.mx then r.mx = el end
        return a
    end
end
Z.PROF.znames = { "dustCloud", "dustColumn", "debris", "blast", "fireball", "ejecta", "smokeRise", "solidCloud", "puffAdd" }
-- put the timed versions of the effect calls in place (on), or the plain ones back (off)
function Z.PROF.swap(on)
    local P = Z.PROF
    if on and not P.orig then
        local w = P.wrapf
        P.orig = { pAdd, pEmit, fx, ring, flare, sparkBurst, sound, flashLight, groundBelow }
        pAdd, pEmit, fx, ring, flare = w("particle (pAdd)", pAdd), w("emitter (pEmit)", pEmit), w("chunk effect (fx)", fx), w("ring", ring), w("flare", flare)
        sparkBurst, sound, flashLight, groundBelow = w("sparkBurst", sparkBurst), w("sound", sound), w("flashLight", flashLight), w("groundBelow (trace)", groundBelow)
        P.zorig = {}
        for _, k in ipairs(P.znames) do
            if Z[k] then P.zorig[k] = Z[k] Z[k] = w(k, Z[k]) end
        end
    elseif not on and P.orig then
        local o = P.orig
        pAdd, pEmit, fx, ring, flare, sparkBurst, sound, flashLight, groundBelow = o[1], o[2], o[3], o[4], o[5], o[6], o[7], o[8], o[9]
        for k, f in pairs(P.zorig) do Z[k] = f end
        P.orig, P.zorig = nil, nil
    end
end
function Z.PROF.start(sec)
    local P = Z.PROF
    Z.PROF.swap(false)
    P.sub, P.leaf, P.child, P.server = {}, {}, 0, nil
    P.frames, P.fsum, P.fmax, P.o25, P.o50, P.o75, P.o100 = 0, 0, 0, 0, 0, 0, 0
    P.lsum, P.lpeak, P.ftime, P.tier, P.te0 = 0, 0, 0, { 0, 0, 0 }, Z.TE.stats.capped
    P.t0, P.endT = curtime(), curtime() + sec
    local c0 = cpuUsed()
    for _ = 1, 200 do cpuUsed() cpuUsed() end
    P.probe = (cpuUsed() - c0) / 200
    Z.PROF.swap(true)
    P.on = true
    pcall(print, "[G-Man] measuring for " .. sec .. " s: play as usual (fight, fly, the big moves). \"!gman prof off\" ends it now.")
end
-- end of each frame's think hook, while measuring
function Z.PROF.frame()
    local P = Z.PROF
    local u, mx = cpuUsed(), cpuMax()
    P.frames, P.fsum, P.ftime = P.frames + 1, P.fsum + u, P.ftime + timer.frametime()
    if u > P.fmax then P.fmax = u end
    local r = u / mx
    if r > 0.25 then P.o25 = P.o25 + 1 end
    if r > 0.5 then P.o50 = P.o50 + 1 end
    if r > 0.75 then P.o75 = P.o75 + 1 end
    if r > 1 then P.o100 = P.o100 + 1 end
    local l = QUAL.load
    P.lsum = P.lsum + l
    if l > P.lpeak then P.lpeak = l end
    if QUAL.tier > 0 then P.tier[QUAL.tier] = P.tier[QUAL.tier] + 1 end
    P.child = 0
    if curtime() >= P.endT then Z.PROF.stop() end
end
function Z.PROF.stop()
    local P = Z.PROF
    if not P.on then return end
    P.on = false
    P.sec = mfloor((curtime() - P.t0) * 10 + 0.5) / 10      -- (the time it really ran)
    Z.PROF.swap(false)
    timer.simple(2, function() Z.run("collector report", Z.PROF.write) end)     -- (the server's numbers arrive in this time)
end
function Z.PROF.write()
    local P = Z.PROF
    local n = mmax(P.frames, 1)
    local function us(x) return mfloor(x * 1e7 + 0.5) / 10 end
    local function pc(x) return mfloor(x * 1000 + 0.5) / 10 end
    local okh, host = pcall(game.getHostname)
    local okm, map = pcall(game.getMap)
    local okp, pl = pcall(find.allPlayers)
    local R = {
        chip = "G-Man Ascendant v28.2", realm = "owner client", date = os.date("%Y-%m-%d %H:%M"),
        host = okh and host or "?", map = okm and map or "?", players = okp and #pl or 0,
        seconds = P.sec, frames = P.frames, fps = mfloor(n / mmax(P.ftime, 0.001) + 0.5),
        quota_us = us(cpuMax()), probe_us = us(P.probe),
        load_pct = { mean = pc(P.lsum / n), peak = pc(P.lpeak) },
        frame_us = { mean = us(P.fsum / n), max = us(P.fmax), over25pct = P.o25, over50pct = P.o50, over75pct = P.o75, over100pct = P.o100 },
        shed_frames = { step1 = P.tier[1], step2 = P.tier[2], step3 = P.tier[3] },
        build_ticks_capped = Z.TE.stats.capped - P.te0,
        subsystems = {}, effects = {}, server = P.server,
    }
    local top, timings = {}, 0
    for name, r in pairs(P.sub) do
        R.subsystems[name] = { calls = r.n, us_per_frame = us(r.s / n), us_per_call = us(r.s / r.n), max_us = us(r.mx) }
        top[#top + 1] = name
        timings = timings + r.n
    end
    for name, r in pairs(P.leaf) do
        if r.n > 0 then R.effects[name] = { calls = r.n, us_per_call = us(r.s / r.n), max_us = us(r.mx), us_per_frame = us(r.s / n) } end
        timings = timings + r.n
    end
    -- what the measuring itself added to each frame (it is inside frame_us and load_pct)
    R.timings_per_frame = mfloor(timings / n * 10 + 0.5) / 10
    R.measuring_us_per_frame = us(timings / n * P.probe)
    P.last = R
    table.sort(top, function(a, b) return P.sub[a].s > P.sub[b].s end)
    local line = {}
    for i = 1, mmin(6, #top) do line[i] = top[i] .. " " .. R.subsystems[top[i]].us_per_frame end
    pcall(print, "[G-Man] measured " .. P.sec .. " s, " .. P.frames .. " frames (" .. R.fps .. " fps). Load: mean " .. R.load_pct.mean .. " %, peak " .. R.load_pct.peak .. " % of the limit (" .. R.quota_us .. " us).")
    pcall(print, "[G-Man] frame: mean " .. R.frame_us.mean .. " us (about " .. R.measuring_us_per_frame .. " of it is the measuring), worst " .. R.frame_us.max .. " us. Most time (us per frame): " .. table.concat(line, ", "))
    if P.server then pcall(print, "[G-Man] server: load mean " .. P.server.load_pct_mean .. " %, peak " .. P.server.load_pct_peak .. " % of " .. P.server.quota_us .. " us") end
    local ok, err = pcall(function() file.write("gman_prof.txt", json.encode(R, true)) end)
    pcall(print, ok and "[G-Man] saved: garrysmod/data/sf_filedata/gman_prof.txt" or ("[G-Man] the file was not saved: " .. tostring(type(err) == "table" and err.message or err)))
end
net.receive("gm_prof", function()
    local sec = net.readUInt(9)
    if not IS_OWNER then return end
    if sec > 0 then Z.PROF.start(sec) else Z.PROF.stop() end
end)
-- the server's half. Field order: quota us f32 | load mean f32 | load peak f32 | all-chips load mean f32 | samples u16 |
-- stream messages skipped u16 | queued messages dropped u16 (the last two: since the chip was placed)
net.receive("gm_profs", function()
    local q, m, p, tm = net.readFloat(), net.readFloat(), net.readFloat(), net.readFloat()
    Z.PROF.server = { quota_us = mfloor(q * 10 + 0.5) / 10, load_pct_mean = mfloor(m * 1000 + 0.5) / 10, load_pct_peak = mfloor(p * 1000 + 0.5) / 10,
        all_chips_load_pct_mean = mfloor(tm * 1000 + 0.5) / 10, samples = net.readUInt(16), net_skipped = net.readUInt(16), net_dropped = net.readUInt(16) }
end)
