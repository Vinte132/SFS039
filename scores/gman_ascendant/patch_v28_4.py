#!/usr/bin/env python3
"""Builds chips/gman_ascendant/gman_v28_4.txt from gman_v28_3.txt (spec specs/gman_v28_4.md).
Every edit must match exactly once, or the script stops.   python3 scores/gman_ascendant/patch_v28_4.py"""
import os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "chips", "gman_ascendant")
s = open(os.path.join(D, "gman_v28_3.txt"), encoding="utf-8", newline="").read()


def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)


def cut(first, last):
    # remove the text from `first` to the end of `last` and return it
    global s
    assert s.count(first) == 1, (s.count(first), first[:80])
    i = s.index(first)
    j = s.index(last, i) + len(last)
    t = s[i:j]
    s = s[:i] + s[j:]
    return t, i


HUD_CELLS = '''-- v28.4 HUD CELLS. A panel whose layout is fixed and whose values change a few times a second (the speed panel, the
-- controls panel) is a cell: it is painted once into its own render target and after that drawn as one textured rectangle. It is
-- painted again only when a value that decides one of its pixels changes (its sig), and once every CFG.hudCellHeal
-- seconds in case the game dropped the target. The same function paints the cell and draws the panel directly,
-- so the two cannot drift apart. Direct drawing is used: before a cell's first paint, with CFG.hudCells off, and
-- for good if a target cannot be made or a paint fails.
--   Z.HC.def(name, sig, draw)     sig() -> up to 8 values; draw() paints the panel with its corner at (0, 0)
--   Z.HC.show(name, x, y) -> bool the cell was drawn at (x, y); false = draw the panel directly
-- The paint runs in the render-target hook (before the HUD of the same frame), so a change shows one frame late.
Z.HC = { cells = {}, list = {}, A = {}, frame = 0, fail = false, paints = 0, blits = 0, clr = Color(0, 0, 0, 0) }
function Z.HC.def(name, sig, draw)
    local c = { name = name, rt = "gm_hc_" .. name, sig = sig, draw = draw, s = {}, seen = -9, heal = 0, ready = false, dirty = true, made = false }
    Z.HC.cells[name] = c
    Z.HC.list[#Z.HC.list + 1] = c
end
function Z.HC.show(name, x, y)
    local H = Z.HC
    if not CFG.hudCells or H.fail then return false end
    local c = H.cells[name]
    local a, b, d, e, f, g, h, i = c.sig()
    local s = c.s
    if a ~= s[1] or b ~= s[2] or d ~= s[3] or e ~= s[4] or f ~= s[5] or g ~= s[6] or h ~= s[7] or i ~= s[8] then
        s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8] = a, b, d, e, f, g, h, i
        c.dirty = true
    end
    if c.seen < H.frame - 2 then c.ready, c.dirty = false, true end     -- (not shown for a while: its target may be stale)
    c.seen = H.frame
    if not c.ready then return false end
    render.setRGBA(255, 255, 255, 255)
    render.overrideBlend(true, BLEND.ONE, BLEND.ONE_MINUS_SRC_ALPHA, BLENDFUNC.ADD)      -- (the target holds colour times alpha)
    render.setRenderTargetTexture(c.rt)
    render.drawTexturedRect(x, y, 1024, 1024)
    render.setRenderTargetTexture()
    render.overrideBlend(false)
    H.blits = H.blits + 1
    return true
end
function Z.HC.paint()
    local H = Z.HC
    H.frame = H.frame + 1
    if not CFG.hudCells or H.fail or render.isInRenderView() then return end
    local t = curtime()
    for n = 1, #H.list do
        local c = H.list[n]
        if c.seen >= H.frame - 2 and (c.dirty or t >= c.heal) then
            if not c.made then
                local okm = pcall(function() if not render.renderTargetExists(c.rt) then render.createRenderTarget(c.rt) end end)
                if not okm then H.fail = true return end
                c.made = true
            end
            c.dirty, c.heal = false, t + CFG.hudCellHeal
            render.selectRenderTarget(c.rt)
            render.clear(H.clr)
            Z.dBlend()
            local ok, err = pcall(c.draw)
            render.overrideBlend(false)
            render.selectRenderTarget()
            if not ok then
                H.fail = true
                if IS_OWNER then pcall(print, "[G-Man] HUD cells are off (the HUD is drawn directly): " .. tostring(type(err) == "table" and err.message or err)) end
                return
            end
            c.ready = true
            H.paints = H.paints + 1
        end
    end
end
GMAN_HC = Z.HC                        -- (paints, blits, fail: read by the test scenarios)
if IS_OWNER then
    hook.add("renderoffscreen", "gm_hudcells", function()
        if not pcall(Z.HC.paint) then Z.HC.fail = true end
    end)
end
'''

MESH_CELLS = '''-- v28.4 MESH CELLS. The dust rolls (Z.RO.pool) and the 3D puffs (Z.PF.pool) are cells: a baked mesh on a reused
-- hologram, moved by a few values. One stepper visits them all, the way the Tidal Array visits its spheres:
--   a cell in its first CFG.cellFresh seconds is posed every frame (it is thrown out fast);
--   the others take turns. A Dynamic Think core (Z.CS.K, its own copy of Z.CORE's code) gives each frame a number
--     of visits for CFG.cellHz visits a second per cell (fewer further from the viewer) and a deadline; under load
--     they hold. A visited cell is posed for the middle of its wait (the core's lead), not for the frame it is in;
--   a value is sent to the game only when it moved by more than CFG.cellEps since it was last sent.
-- A cell's end of life is checked every frame, held or not.
Z.CS = { q = {}, cur = 1, n = 0, hz = CFG.cellHz[1], eyeT = 0, visits = 0, writes = 0, held = 0, K = Z.coreNew(CFG.cellCore) }
GMAN_CS = Z.CS                        -- (visits, writes, held: read by the test scenarios)
-- pose a roll / dome cloud for time t; returns the values sent
function Z.CS.roll(a, t)
    local F, E = Z.PF, CFG.cellEps
    local V, S, A, C = F.v, F.s, F.a, F.c
    if a.wt ~= a.t0 then a.wt, a.wsc, a.wsz, a.wz, a.wyaw = a.t0, -1, -1, nil, nil end     -- (a new life: send everything)
    local tt = mmin(t - a.t0, a.life * 0.999)
    local u = tt / a.life
    local e = 1 - (1 - u) ^ 2.4              -- out fast, then slowing
    local sc = (a.s0 + (a.s1 - a.s0) * e) / 100
    local sz = sc * (a.h0 + (a.h1 - a.h0) * e)
    local w = 0
    if mabs(sc - a.wsc) > a.wsc * E.scale or mabs(sz - a.wsz) > a.wsz * E.scale then
        a.wsc, a.wsz = sc, sz
        S[1], S[2], S[3] = sc, sc, sz
        a.h:setScale(S)
        w = w + 1
    end
    if a.rise ~= 0 then
        local z = a.z + a.rise * e
        if not a.wz or mabs(z - a.wz) >= E.pos then
            a.wz = z
            V[1], V[2], V[3] = a.x, a.y, z
            a.h:setPos(V)
            w = w + 1
        end
    end
    local yaw = a.yaw + a.spin * tt
    if not a.wyaw or mabs(yaw - a.wyaw) >= E.ang then
        a.wyaw = yaw
        A[1], A[2], A[3] = 0, yaw, 0
        a.h:setAngles(A)
        w = w + 1
    end
    local al = mfloor(255 * mclamp(u / 0.06, 0, 1) * (1 - mclamp((u - 0.5) / 0.5, 0, 1) ^ 1.6))
    if al ~= a.la then
        a.la = al
        C[1], C[2], C[3], C[4] = a.cr or 255, a.cg or 255, a.cb or 255, al
        a.h:setColor(C)
        w = w + 1
    end
    return w
end
-- pose a 3D puff (number i of its pool) for time t; returns the values sent
function Z.CS.puff(p, t, i)
    local F, E = Z.PF, CFG.cellEps
    local V, S, C = F.v, F.s, F.c
    if p.wt ~= p.t0 then p.wt, p.wx, p.ws1, p.ws2, p.ws3 = p.t0, nil, -1, -1, -1 end        -- (a new life: send everything)
    local tt = mmin(t - p.t0, p.life * 0.999)
    local u = tt / p.life
    local wx, wy = CFG.dustWind * 0.454, CFG.dustWind * 0.891      -- (one wind for the whole map and every player)
    local e = 1 - (1 - mmin(1, tt / 0.9)) ^ 3    -- out fast, stopped by the air
    local g = 1 - (1 - u) ^ 2                    -- and still swelling slowly after that
    local x, y, z = p.x + p.dx * e + wx * tt, p.y + p.dy * e + wy * tt, p.z + p.dz * e + p.rise * tt
    local w = 0
    if not p.wx or (x - p.wx) ^ 2 + (y - p.wy) ^ 2 + (z - p.wz) ^ 2 >= E.pos * E.pos then
        p.wx, p.wy, p.wz = x, y, z
        V[1], V[2], V[3] = x, y, z
        p.h:setPos(V)
        w = w + 1
    end
    local fd = mclamp((u - 0.45) / 0.55, 0, 1)   -- 0 until it starts to go, 1 at the end
    local sc = (p.r0 + (p.r1 - p.r0) * (0.62 * e + 0.38 * g)) / 100 * (1 - 0.35 * fd * fd)
    local wob = 1 + 0.05 * msin(tt * 1.7 + i)    -- breathing: never quite the same shape twice
    local s1, s2, s3 = sc * wob, sc * (2 - wob), sc * p.flat
    if mabs(s1 - p.ws1) > p.ws1 * E.scale or mabs(s2 - p.ws2) > p.ws2 * E.scale or mabs(s3 - p.ws3) > p.ws3 * E.scale then
        p.ws1, p.ws2, p.ws3 = s1, s2, s3
        S[1], S[2], S[3] = s1, s2, s3
        p.h:setScale(S)
        w = w + 1
    end
    local al = mfloor(mclamp(tt / 0.07, 0, 1) * (1 - fd ^ 1.5) * p.al / 4) * 4
    if al ~= p.la then
        p.la = al
        C[1], C[2], C[3], C[4] = p.cr, p.cg, p.cb, al
        p.h:setColor(C)
        w = w + 1
    end
    return w
end
-- visits a second for a cell that is past its first second, by the viewer's distance (with a return margin)
function Z.CS.rate()
    local H, hz, d2 = Z.CS, CFG.cellHz, VIEW.d2
    local mid2, far2, back = CFG.cellMid ^ 2, CFG.cellFar ^ 2, 0.81
    if d2 >= far2 or (H.hz == hz[3] and d2 >= far2 * back) then return hz[3] end
    if d2 >= mid2 or (H.hz ~= hz[1] and d2 >= mid2 * back) then return hz[2] end
    return hz[1]
end
-- for the test scenarios: n puffs and two clouds at him, whatever the viewer's distance
function Z.CS.demo(n)
    local x, y, z = ST.px, ST.py, ST.pz
    for i = 1, n do
        Z.puffAdd(x, y, z, mcos(i * 2.4) * 120, msin(i * 2.4) * 120, 40, 40, 160, 200, 190, 170, 255, 3 + i % 4, 6, true)
    end
    Z.solidCloud("roll", x, y, z, 0.6)
    Z.solidCloud("dome", x + 200, y, z, 0.6)
end
function Z.CS.step(t)
    local H = Z.CS
    local q, n, fresh = H.q, 0, CFG.cellFresh
    for kind = 1, 2 do
        local pool, pose = (kind == 1) and Z.RO.pool or Z.PF.pool, (kind == 1) and H.roll or H.puff
        for i = 1, #pool do
            local p = pool[i]
            if p.busy then
                local tt = t - p.t0
                if tt >= p.life or not isValid(p.h) then
                    p.busy = false
                    if isValid(p.h) then p.h:setNoDraw(true) end
                elseif tt < fresh then
                    H.writes = H.writes + pose(p, t, i)
                    H.visits = H.visits + 1
                else
                    n = n + 1
                    q[n], p.ci, p.cp = p, i, pose
                end
            end
        end
    end
    for i = n + 1, #q do q[i] = nil end
    H.n = n
    if n == 0 then return end
    if t >= H.eyeT then H.eyeT, H.hz = t + 0.25, H.rate() end
    local K = H.K
    K.load = QUAL.load
    local steps, deadline = K.plan(t, cpuUsed(), n, H.hz)
    if not deadline then H.held = H.held + 1 return end
    if steps < 1 then return end
    local tl, cur, done, b0 = t + K.lead, H.cur, 0, cpuUsed()
    for _ = 1, steps do
        if cpuUsed() >= deadline then break end
        if cur > n then cur = 1 end
        local p = q[cur]
        H.writes = H.writes + p.cp(p, tl, p.ci)
        done, cur = done + 1, cur + 1
    end
    H.cur = cur
    H.visits = H.visits + done
    K.account(done, cpuUsed() - b0)
    K.debit(deadline, done == 0)
end
'''


def build(out="gman_v28_4.txt"):
    global s
    rep('--@name G-Man Ascendant v28.3 Cyber Ronin (all in one)', '--@name G-Man Ascendant v28.4 Cyber Ronin (all in one)')
    rep('chip = "G-Man Ascendant v28.3", realm = "owner client"', 'chip = "G-Man Ascendant v28.4", realm = "owner client"')
    rep("""    v28.3  DYNAMIC THINK CORE:""", """    v28.4  CELLS. HUD CELLS: the speed panel and the controls panel are each painted once into a texture and then
           drawn as one rectangle; a panel is painted again only when one of its values changes (Z.HC). They look
           the same. CFG.hudCells = false draws the HUD directly, as before. The fighter bars stay as they were:
           their numbers change every frame, so a cell would be painted every frame.
           MESH CELLS: the dust rolls and the 3D puffs are visited by one stepper (Z.CS) under its own Dynamic
           Think core: every frame in a cloud's first second, then CFG.cellHz times a second (less from far away,
           held under load), and a value is sent to the game only when it moved (CFG.cellEps).
    v28.3  DYNAMIC THINK CORE:""")
    rep("""    core = {                -- v28.3:""", """    hudCells = true,        -- v28.4: HUD panels are painted once and reused (false = drawn directly every frame, as before)
    hudCellHeal = 1,        -- s: ... and painted again this often even with no change (the game can drop a texture)
    cellFresh = 1,          -- v28.4: s a dust cloud is posed every frame after it appears; after that it takes turns:
    cellHz = { 20, 10, 5 }, -- visits a second per cloud: near, past cellMid, past cellFar
    cellMid = 2500,         -- u from the viewer to him
    cellFar = 5000,
    cellEps = { pos = 0.18, scale = 0.004, ang = 0.25 },   -- a value is sent only when it moved this much: u, share of its size, deg
    cellCore = {},          -- the stepper's Dynamic Think core (the same settings as core below; empty = the Tidal Array's own)
    core = {                -- v28.3:""")
    # one copy of the core's code, two cores
    rep("Z.CORE = (function(...)\n", "Z.coreNew = function(...)\n")
    rep("end)(CFG.core)\nGMAN_CORE = Z.CORE.stats", "end\nZ.CORE = Z.coreNew(CFG.core)\nGMAN_CORE = Z.CORE.stats")

    # ---- HUD cells ----
    rep("""local ALT = { t = 0, v = 0 }
local HS = {}
""", """local ALT = { t = 0, v = 0 }
local HS = {}
""" + HUD_CELLS + "@@PANELS@@")
    speed, _ = cut("    render.setRGBA(4, 8, 16, 175) render.drawRoundedBox(10, x0, y0, 260, 96)\n",
                   "    render.drawSimpleText(x0 + 242, y0 + 82, HS.mode, 2, 1)\n")
    rep("    local x0, y0 = 40, sh - 130\n", """    local x0, y0 = 40, sh - 130
    if not Z.HC.show("speed", x0, y0) then Z.hudSpeed(x0, y0) end
""")
    ctrl, _ = cut("    render.setRGBA(4, 8, 16, 175) render.drawRoundedBox(10, x1, by, 430, bh)\n",
                  """        render.drawSimpleText(x1 + 18, by + 44, "DEL: every move and key   hold " .. Z.kn("wheel") .. ": quick wheel   E: exit", 0, 1)
    end
""")
    rep("    local by = y0 + 96 - bh\n", """    local by = y0 + 96 - bh
    Z.HC.A.full = full
    if not Z.HC.show("ctrl", x1, by) then Z.hudCtrl(x1, by, full) end
""")
    rep("@@PANELS@@", """-- the speed panel, corner at (x0, y0)
function Z.hudSpeed(x0, y0)
""" + speed + """end
-- the controls panel, corner at (x1, by): in full, or one line
function Z.hudCtrl(x1, by, full)
    local bh = full and 150 or 64
    local y0 = by - 96 + bh
""" + ctrl + """end
Z.HC.def("speed", function() return HS.sp, HS.mph, HS.mach, HS.mode, mfloor(448 * (HS.machK or 0)), HS.hot end,
    function() Z.hudSpeed(0, 0) end)
Z.HC.def("ctrl", function() return Z.HC.A.full, HS.alt, Z.hints(), Z.kn("wheel") end,
    function() Z.hudCtrl(0, 0, Z.HC.A.full) end)
""")
    # ---- mesh cells ----
    loop1, i = cut("""    local F = Z.PF
    local V, S, A, C = F.v, F.s, F.a, F.c            -- (reused: nothing is allocated per frame)
    for _, a in ipairs(R.pool) do
""", """                if al ~= a.la then a.la = al C[1], C[2], C[3], C[4] = a.cr or 255, a.cg or 255, a.cb or 255, al a.h:setColor(C) end
            end
        end
    end
""")
    s = s[:i] + "    Z.CS.step(t)                                    -- v28.4: every roll and puff, as cells\n" + s[i:]
    loop2, i = cut("""    F.frame = F.frame + 1
    local V, S, C = F.v, F.s, F.c
    local wx, wy = CFG.dustWind * 0.454, CFG.dustWind * 0.891      -- (one wind for the whole map and every player)
    for i = 1, #F.pool do
""", """                    p.h:setColor(C)
                end
            end
        end
    end
""")
    rep("function Z.rollStep(t)\n", MESH_CELLS + "function Z.rollStep(t)\n")
    rep("""--                  (no HUD, every player sees them). A puff is updated every frame only while it is being
--                  thrown out (the first second); after that one frame in three, and its colour only when
--                  it changes.""", """--                  (no HUD, every player sees them). A puff is updated every frame only while it is being
--                  thrown out (the first second); after that it takes turns with the others (v28.4: Z.CS),
--                  and a value is sent only when it changes.""")
    # collector
    rep("    P.k0 = { Z.CORE.stats.holds, Z.CORE.stats.late, Z.CORE.stats.paused }", "    P.k0 = { Z.CORE.stats.holds, Z.CORE.stats.late, Z.CORE.stats.paused }\n    P.c0 = { Z.HC.paints, Z.HC.blits, Z.CS.visits, Z.CS.writes, Z.CS.held }")
    rep("skips = Z.CORE.skips },\n", """skips = Z.CORE.skips },
        cells = { hud_paints = Z.HC.paints - P.c0[1], hud_blits = Z.HC.blits - P.c0[2], hud_direct = Z.HC.fail or not CFG.hudCells,
            mesh_visits = Z.CS.visits - P.c0[3], mesh_writes = Z.CS.writes - P.c0[4], mesh_held = Z.CS.held - P.c0[5] },
""")
    assert "@@" not in s
    open(os.path.join(D, out), "w", encoding="utf-8", newline="").write(s)
    print("ok", len(s))


if __name__ == "__main__":
    build()
