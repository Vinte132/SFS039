-- ----------------------------------------------------------------------------
-- 3j. THE LAND. Generated once in scene space (x toward the hero cloud, y to the
--     left, z up from the floor), with sun, sky light and distance haze baked into
--     the vertex colours, then uploaded as a few static meshes:
--       near ground - polar grid out to 7000 u, tiled grass-streak texture
--       far ground  - the same grid out to landR, untextured (render targets have no
--                     mipmaps: far tiles would shimmer), drawn scaled toward the eye so
--                     it never crosses the far clip plane (the projection is unchanged)
--       shell grass - ONE disc mesh drawn grassLayers times, each copy a little higher
--                     and alpha-tested at a higher threshold: tapering blades, a dense
--                     carpet for ~15 draws. A fine strip along the path carves it clean.
--       path        - a dirt ribbon from beside the chip toward the hill
--       bushes      - painted bush clumps on 3-way crossed cards (alpha-tested), each
--                     on a soft contact shadow
--     The walkable floor is flat (the plates), so the land is flat inside basinR and
--     rolls beyond it. Every value comes from a fixed-seed integer hash: all players
--     see the same land.
-- ----------------------------------------------------------------------------
do   -- scoped: keeps the main chunk under Lua's 200-local limit
local L = { ready = false, building = false, key = nil, M = Matrix(), TV = Vector(0, 0, 0), SV = Vector(1, 1, 1),
            tris = 0, shellMats = {}, shellN = 0 }
LAND = L
local ALPHATEST = 256           -- MATERIAL_VAR_ALPHATEST
local NEAR_R = 7000
local P = 2147483647

-- deterministic value noise (integer hash: IEEE-exact on every client)
local function hash(ix, iy, sd)
    local h = (ix * 92821 + iy * 68917 + sd * 1013 + 1234567) % P
    h = (h * 48271) % P
    h = (h * 48271) % P
    return h / P
end
local function vnoise(x, y, sd)
    local ix, iy = mfloor(x), mfloor(y)
    local fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    local a, b = hash(ix, iy, sd), hash(ix + 1, iy, sd)
    local c, d = hash(ix, iy + 1, sd), hash(ix + 1, iy + 1, sd)
    local ab = a + (b - a) * fx
    return ab + (c + (d - c) * fx - ab) * fy
end
local function fbm(x, y, sd, oct)
    local s, a, f, n = 0, 0.5, 1, 0
    for o = 1, oct do
        s = s + a * vnoise(x * f, y * f, sd + o * 17)
        n = n + a
        a, f = a * 0.5, f * 2.03
    end
    return s / n
end

-- height above the floor at scene-local (x, y), chip at (0, 0)
L.height = function(x, y)
    local r = msqrt(x * x + y * y)
    local B = mmax(500, CFG.basinR)
    local w = smooth((r - B) / (B * 1.2))                   -- 0 inside the walkable basin
    if w <= 0 then return 0 end
    local sd = mfloor(CFG.landSeed)
    local roll = (fbm(x / 7000, y / 7000, sd, 4) - 0.42) * 2 * CFG.rollH
    roll = mmax(-0.25 * CFG.rollH, roll) * (0.55 + 0.45 * mmin(1, r / 30000))
    -- the long rise ahead (the painting's hill): a wide mound on the avenue
    local hw = mmax(1000, CFG.hillW)
    local dx = x - CFG.hillDist
    local hill = CFG.hillH * mexp(-(dx * dx) / (hw * hw) - (y * y) / (hw * hw * 3.2))
    return w * (roll + hill)
end
-- path centreline (scene-local y at x) and its slope
L.pathY = function(x)
    local k = CFG.pathCurve
    return k * (420 * msin((x + 600) / 3900) + 140 * msin(x / 1500 + 1.1) - 260)
end
local function pathSlope(x)
    local k = CFG.pathCurve
    return k * (420 / 3900 * mcos((x + 600) / 3900) + 140 / 1500 * mcos(x / 1500 + 1.1))
end
local PATH_X0 = -500
local function pathX1() return CFG.hillDist + 4000 end
-- distance from the path's centreline (large when off its ends or when the path is off)
local function pathDist(x, y)
    if not CFG.pathOn or x < PATH_X0 - 200 or x > pathX1() + 200 then return 1e9 end
    local sl = pathSlope(x)
    return mabs(y - L.pathY(x)) / msqrt(1 + sl * sl)
end

-- colour: grass albedo -> sun + sky light -> distance haze
local function albedo(x, y, h)
    local t = mclamp(CFG.grassTone, 0, 1)
    local r, g, b = 92 + 114 * t, 118 - 18 * t, 44 - 10 * t  -- green .. burnt amber
    local sd = mfloor(CFG.landSeed)
    -- long sideways bands (wind-combed grass, the painting's brushwork) over broad patches
    local band = fbm(x / 1300, y / 5200, sd + 7, 3)
    local patch = fbm(x / 4000, y / 4000, sd + 11, 2)
    local dry = fbm(x / 5200, y / 5200, sd + 23, 2)
    local k = 0.7 + 0.42 * band + 0.18 * patch + mmin(0.12, mmax(0, h) * 0.00008)
    r, g, b = r * k, (g + 22 * dry) * k, b * k
    return r, g, b
end
local function lit(r, g, b, nx, ny, nz)
    local S, A, T = PAL.sun, PAL.amb, PAL.ambTop
    local sl = mmax(0, nx * L.sx + ny * L.sy + nz * L.sz) * PAL.sunI * 1.12
    local up = 0.5 + 0.5 * nz
    local k = 0.42 / 255
    local ar, ag, ab = (A[1] + (T[1] - A[1]) * up) * k, (A[2] + (T[2] - A[2]) * up) * k, (A[3] + (T[3] - A[3]) * up) * k
    return r * (S[1] / 255 * sl + ar), g * (S[2] / 255 * sl + ag), b * (S[3] / 255 * sl + ab)
end
local function haze(r, g, b, d)
    local f = (1 - mexp(-d / mmax(1000, CFG.landHaze))) * 0.92
    local R = CFG.landR
    f = mmax(f, smooth((d - R * 0.72) / (R * 0.28)))       -- the edge melts into the horizon
    local H = PAL.haze
    return mmin(255, r + (H[1] - r) * f), mmin(255, g + (H[2] - g) * f), mmin(255, b + (H[3] - b) * f)
end
local function normalAt(x, y, e)
    local hx = (L.height(x + e, y) - L.height(x - e, y)) / (2 * e)
    local hy = (L.height(x, y + e) - L.height(x, y - e)) / (2 * e)
    local nl = msqrt(hx * hx + hy * hy + 1)
    return -hx / nl, -hy / nl, 1 / nl
end
-- one shaded ground colour at (x, y)
local function groundColor(x, y, h, d)
    local nx, ny, nz = normalAt(x, y, mmax(40, d * 0.01))
    local r, g, b = albedo(x, y, h)
    r, g, b = lit(r, g, b, nx, ny, nz)
    return haze(r, g, b, d), nx, ny, nz
end

-- ---- materials + textures --------------------------------------------------
local function create()
    if L.created then return L.gmat ~= nil end
    L.created = true
    L.grt = makeRT("land_ground")
    L.gmat = makeMat(L.grt)
    L.brt = makeRT("land_blades")
    L.bushRT = makeRT("land_bush")
    L.bushMat = makeMat(L.bushRT)
    L.fog = nil
    L.applyFog()
    return L.gmat ~= nil
end
local function shellFlags(m, i, n, nf)
    local f = n > 1 and (i - 1) / (n - 1) or 0
    m:setInt("$flags", FL.VCOL + FL.VALPHA + ALPHATEST + FL.NOCULL + nf)
    m:setFloat("$alphatestreference", 0.06 + 0.84 * f)          -- higher layer = only the tallest blades
    local sh = 0.52 + 0.62 * f                                   -- dark roots, sunlit tips
    m:setVector("$color", Vector(sh, sh * 0.98, sh * 0.94))
    m:recompute()
end
L.applyFog = function()
    local nf = CFG.noFog and FL.NOFOG or 0
    if L.fog == nf then return end
    L.fog = nf
    if L.gmat then L.gmat:setInt("$flags", FL.VCOL + FL.NOCULL + nf); L.gmat:recompute() end
    if L.bushMat then
        L.bushMat:setInt("$flags", FL.VCOL + FL.VALPHA + ALPHATEST + FL.NOCULL + nf)
        L.bushMat:setFloat("$alphatestreference", 0.42)
        L.bushMat:recompute()
    end
    for i, m in pairs(L.shellMats) do shellFlags(m, i, L.shellN, nf) end
end
-- the layer materials share the blade texture; made on demand, re-tuned when the count changes
local function shellMat(i, n)
    if n ~= L.shellN then
        L.shellN = n
        local nf = CFG.noFog and FL.NOFOG or 0
        for k, m in pairs(L.shellMats) do shellFlags(m, k, n, nf) end
    end
    local m = L.shellMats[i]
    if m == nil then
        m = makeMat(L.brt) or false
        L.shellMats[i] = m
        if m then shellFlags(m, i, n, CFG.noFog and FL.NOFOG or 0) end
    end
    return m or nil
end

-- draw fn(ox, oy) at every wrap copy that touches the 1024 tile
local function wrap(x, y, r, fn)
    for ox = -1024, 1024, 1024 do
        if x + ox + r >= 0 and x + ox - r <= 1024 then
            for oy = -1024, 1024, 1024 do
                if y + oy + r >= 0 and y + oy - r <= 1024 then fn(x + ox, y + oy) end
            end
        end
    end
end
-- ground: near-white with long sideways grass streaks (the vertex colour carries the hue)
local function paintGround()
    J_blend("replace")
    render.setRGBA(226, 226, 226, 255)
    render.drawRect(0, 0, 1024, 1024)
    J_blend("over")
    local rng = makeRNG(9001)
    for i = 1, 120 do                                            -- soft mottling
        local x, y, rr = rng() * 1024, rng() * 1024, 40 + rng() * 120
        local g = rng() < 0.5 and 196 or 250
        wrap(x, y, rr * 1.3, function(px, py) softBlob(px, py, rr, rr * 0.6, g, g, g, 0.22, 0.9) end)
        if i % 10 == 0 then J_tick(3) end
    end
    local poly = { { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 } }
    for i = 1, 5200 do                                           -- streaks along v (= scene y: sideways)
        local x, y = rng() * 1024, rng() * 1024
        local len, th = 8 + rng() ^ 2 * 48, 0.7 + rng() * 1.5
        local ang = mpi * 0.5 + (rng() - 0.5) * 0.4
        local ca, sa = mcos(ang) * len * 0.5, msin(ang) * len * 0.5
        local cb, sb = -msin(ang) * th * 0.5, mcos(ang) * th * 0.5
        local g = rng() < 0.55 and (118 + rng() * 70) or (238 + rng() * 17)
        render.setRGBA(g, g * 0.95, g * 0.9, 100 + rng() * 110)
        wrap(x, y, len, function(px, py)
            poly[1].x, poly[1].y = px - ca - cb, py - sa - sb
            poly[2].x, poly[2].y = px + ca - cb, py + sa - sb
            poly[3].x, poly[3].y = px + ca + cb, py + sa + sb
            poly[4].x, poly[4].y = px - ca + cb, py - sa + sb
            render.drawPoly(poly)
        end)
        if i % 60 == 0 then J_tick(3) end
    end
end
-- blades: alpha = blade height (alpha-tested per layer), kept with a MAX blend so a
-- later short blade never cuts a tall one; RGB = tip brightness variation
local function paintBlades()
    render.clear(Color(0, 0, 0, 0), true)
    J_blend("maxa")
    local rng = makeRNG(4711)
    local useBrush = BRUSH.ready and BRUSH.mat
    if useBrush then render.setMaterial(BRUSH.mat) end
    local u0, v0, u1, v1 = 0.5 / 1024, 256.5 / 1024, 255.5 / 1024, 511.5 / 1024
    for i = 1, 7000 do
        local x, y = rng() * 1024, rng() * 1024
        local h = 0.22 + 0.78 * rng() ^ 0.6
        local rr = (5 + rng() * 7) * BRUSH.K
        local sx, sy = rr * 0.75, rr * 1.5                        -- grain along v
        local g = rng() < 0.18 and (110 + rng() * 40) or (180 + rng() * 75)
        render.setRGBA(g, g * 0.96, g * 0.88, 255 * h)
        wrap(x, y, sy, function(px, py)
            if useBrush then render.drawTexturedRectUV(px - sx, py - sy, 2 * sx, 2 * sy, u0, v0, u1, v1)
            else render.drawFilledCircle(px, py, rr * 0.5) end
        end)
        if i % 40 == 0 then J_tick(3) end
    end
    render.setMaterial(nil)
end
-- bushes: 4 variants (2 x 2 atlas), painted mounds of dark billows lit from the top-left
local function paintBushes()
    render.clear(Color(0, 0, 0, 0), true)
    J_blend("over")
    local rng = makeRNG(515)
    for q = 0, 3 do
        local ox, oy = (q % 2) * 512, mfloor(q / 2) * 512
        softBlob(ox + 256, oy + 380, 200, 110, 22, 34, 20, 0.98, 0.3)   -- dark filler
        local B, n = {}, 18 + mfloor(rng() * 10)
        for _ = 1, n do
            local a, rr = rng() * mpi, msqrt(rng())
            B[#B + 1] = { ox + 256 + mcos(a) * rr * 190, oy + 445 - msin(a) * rr * 250 * (0.65 + 0.35 * rng()), 32 + rng() * 42 }
        end
        table.sort(B, function(p1, p2) return p1[2] < p2[2] end)      -- top first, lower ones in front
        for i, b in ipairs(B) do
            local w = { rng() * TAU, rng() * TAU, 0.08, 0.05 }
            softBlob(b[1], b[2], b[3], b[3] * 0.9, 24, 38, 22, 0.97, 0.3, w)                                  -- shade
            softBlob(b[1] - b[3] * 0.15, b[2] - b[3] * 0.2, b[3] * 0.75, b[3] * 0.65, 50, 66, 32, 0.9, 0.45, w) -- body
            softBlob(b[1] - b[3] * 0.3, b[2] - b[3] * 0.38, b[3] * 0.38, b[3] * 0.32, 94, 102, 52, 0.7, 0.7, w) -- sunlit
            if i % 3 == 0 then J_tick(4) end
        end
    end
end

-- ---- geometry ---------------------------------------------------------------
local GEN_UP = Vector(0, 0, 1)
local function V(x, y, z, u, v, r, g, b, a)
    local c, s = L.c, L.s
    return { pos = Vector(x * c - y * s, x * s + y * c, z), normal = GEN_UP, u = u, v = v, color = Color(r, g, b, a or 255) }
end
local function upload(T, old)
    if #T < 3 then
        if old then pcall(old.destroy, old) end                  -- e.g. the path switched off
        return nil, 0
    end
    local ok, m = pcall(mesh.createFromTable, T, true)
    if not (ok and m) then
        if isOwner then print("[amber prairie] mesh failed: " .. tostring(m)) end
        return old, 0
    end
    if old then pcall(old.destroy, old) end
    return m, #T / 3
end

local function buildGround()
    local R = mclamp(CFG.landR, 20000, 150000)
    local NR, NS = 44, 88
    local tile = mmax(60, CFG.groundTile)
    local rad, G = {}, {}
    for k = 0, NR do rad[k] = R * (k / NR) ^ 2.3 end
    for k = 0, NR do
        local row, r = {}, rad[k]
        for j = 0, NS - 1 do
            local a = j / NS * TAU
            local x, y = r * mcos(a), r * msin(a)
            local h = L.height(x, y)
            local cr, cg, cb = groundColor(x, y, h, r)
            row[j] = { x, y, h, cr, cg, cb }
        end
        G[k] = row
        J_tick(3)
    end
    local near, far = {}, {}
    local FU = 4 / 1024
    for k = 0, NR - 1 do
        local isNear = rad[k + 1] <= NEAR_R
        local T = isNear and near or far
        for j = 0, NS - 1 do
            local j2 = (j + 1) % NS
            local q = { G[k][j], G[k][j2], G[k + 1][j2], G[k + 1][j] }
            local vs = {}
            for i = 1, 4 do
                local p = q[i]
                local u, v = FU, FU
                if isNear then u, v = p[1] / tile, p[2] / tile end
                vs[i] = V(p[1], p[2], p[3], u, v, p[4], p[5], p[6])
            end
            local n = #T
            if k > 0 then
                T[n + 1], T[n + 2], T[n + 3], T[n + 4], T[n + 5], T[n + 6] = vs[1], vs[2], vs[3], vs[1], vs[3], vs[4]
            else
                T[n + 1], T[n + 2], T[n + 3] = vs[1], vs[3], vs[4]     -- centre fan (ring 0 is one point)
            end
        end
        J_tick(2)
    end
    return near, far
end

local function buildPath()
    local T = {}
    if not CFG.pathOn then return T end
    local tile = mmax(60, CFG.groundTile)
    local x, x1 = PATH_X0, pathX1()
    local prev
    local ACROSS = { -1, -0.45, 0, 0.45, 1 }
    while x <= x1 do
        local y, sl = L.pathY(x), pathSlope(x)
        local tl = msqrt(1 + sl * sl)
        local nx, ny = -sl / tl, 1 / tl
        local d = msqrt(x * x + y * y)
        local w = CFG.pathW * 0.5 * (1 + 0.18 * msin(x / 700))
        local row = {}
        for i, f in ipairs(ACROSS) do
            local px, py = x + nx * w * f, y + ny * w * f
            local h = L.height(px, py) + 0.6 + d * 0.00025      -- a hair above the ground (depth)
            local edge = mabs(f)
            local r, g, b = 132 - 34 * edge, 92 - 22 * edge, 58 - 14 * edge   -- dirt, darker worn edges
            local nnx, nny, nnz = normalAt(px, py, 60)
            r, g, b = lit(r, g, b, nnx, nny, nnz)
            r, g, b = haze(r, g, b, d)
            row[i] = { px, py, h, r, g, b }
        end
        if prev then
            for i = 1, #ACROSS - 1 do
                local a, b2, c2, e = prev[i], prev[i + 1], row[i + 1], row[i]
                local q = {}
                for k, p in ipairs({ a, b2, c2, e }) do q[k] = V(p[1], p[2], p[3], p[1] / tile, p[2] / tile, p[4], p[5], p[6]) end
                local n = #T
                T[n + 1], T[n + 2], T[n + 3], T[n + 4], T[n + 5], T[n + 6] = q[1], q[2], q[3], q[1], q[3], q[4]
            end
        end
        prev = row
        x = x + (mabs(x) < 3000 and 60 or 180)
        J_tick(1)
    end
    return T
end

-- shell disc: a square grid (fades out at grassR, thinned in patches, cut back from
-- the path) plus a fine strip in path coordinates that carves the path edge. Overlaps
-- are harmless: the blades are world-locked, so overlapping copies draw the same blades.
local function buildShell()
    local T = {}
    local R = mclamp(CFG.grassR, 400, 6000)
    local tile = mmax(40, CFG.bladeTile)
    local sd = mfloor(CFG.landSeed)
    local hw = CFG.pathW * 0.5
    local function alphaAt(x, y, d, strip)
        local r = msqrt(x * x + y * y)
        local a = 1 - smooth((r - R * 0.72) / (R * 0.28))
        a = a * mclamp(0.72 + 0.5 * fbm(x / 1300, y / 1300, sd + 41, 2), 0, 1)
        if strip then
            a = a * smooth((mabs(d) - hw) / 25) * (1 - smooth((mabs(d) - 330) / 70))
        else
            a = a * smooth((pathDist(x, y) - 250) / 150)
        end
        return mclamp(a * 255, 0, 255)
    end
    local function vert(x, y, a)
        local h = L.height(x, y)
        local d = msqrt(x * x + y * y)
        local r, g, b = groundColor(x, y, h, d)
        return V(x, y, h, x / tile, y / tile, r * 0.9, g * 0.9, b * 0.9, a)
    end
    -- main grid
    local cell = R / 10
    local n = 11
    local A = {}
    for i = -n, n do
        A[i] = {}
        for j = -n, n do
            local x, y = i * cell, j * cell
            A[i][j] = alphaAt(x, y, 0, false)
        end
    end
    for i = -n, n - 1 do
        for j = -n, n - 1 do
            local a1, a2, a3, a4 = A[i][j], A[i + 1][j], A[i + 1][j + 1], A[i][j + 1]
            if a1 + a2 + a3 + a4 > 1 then
                local x0, y0, x1, y1 = i * cell, j * cell, (i + 1) * cell, (j + 1) * cell
                local p1, p2, p3, p4 = vert(x0, y0, a1), vert(x1, y0, a2), vert(x1, y1, a3), vert(x0, y1, a4)
                local k = #T
                T[k + 1], T[k + 2], T[k + 3], T[k + 4], T[k + 5], T[k + 6] = p1, p2, p3, p1, p3, p4
            end
        end
        J_tick(2)
    end
    -- path strip
    if CFG.pathOn then
        local D = { -400, -320, -240, -160, -120, -80, -40, 0, 40, 80, 120, 160, 240, 320, 400 }
        local prev
        local x = mmax(PATH_X0, -R)
        local x1 = mmin(pathX1(), R)
        while x <= x1 + 1 do
            local y, sl = L.pathY(x), pathSlope(x)
            local tl = msqrt(1 + sl * sl)
            local nx, ny = -sl / tl, 1 / tl
            local row = {}
            for i, d in ipairs(D) do
                local px, py = x + nx * d, y + ny * d
                row[i] = vert(px, py, alphaAt(px, py, d, true))
            end
            if prev then
                for i = 1, #D - 1 do
                    local a, b2, c2, e = prev[i], prev[i + 1], row[i + 1], row[i]
                    if a.color.a + b2.color.a + c2.color.a + e.color.a > 1 then
                        local k = #T
                        T[k + 1], T[k + 2], T[k + 3], T[k + 4], T[k + 5], T[k + 6] = a, b2, c2, a, c2, e
                    end
                end
            end
            prev = row
            x = x + 160
            J_tick(2)
        end
    end
    return T
end

-- bushes: clusters of 1-4 on 3 crossed cards each, plus a soft dark blob under each
local function buildBushes()
    local cards, blobs = {}, {}
    local nC = mclamp(mfloor(CFG.bushes), 0, 60)
    if nC == 0 then return cards, blobs end
    local rng = makeRNG(mfloor(CFG.landSeed) * 131 + 7)
    local maxD = mmin(10000, (FIELD.farD or 12000) * 0.8)
    local ku = { 0, 0.5, 0, 0.5 }
    local kv = { 0, 0, 0.5, 0.5 }
    for _ = 1, nC do
        local a = rng() * TAU
        local d = 900 + rng() ^ 0.8 * (maxD - 900)
        local cx, cy = d * mcos(a), d * msin(a)
        if pathDist(cx, cy) < 350 then cy = cy + 700 end
        local nb = 1 + mfloor(rng() * 4)
        for _ = 1, nb do
            local x, y = cx + (rng() - 0.5) * 380, cy + (rng() - 0.5) * 240
            local size = (80 + rng() * 120) * mclamp(CFG.bushSize, 0.2, 4)
            local q = 1 + mfloor(rng() * 4)
            local flip = rng() < 0.5
            local z = L.height(x, y) - size * 0.06
            local dd = msqrt(x * x + y * y)
            local u0, v0 = ku[q] + 0.5 / 1024, kv[q] + 0.5 / 1024
            local u1, v1 = ku[q] + 0.5 - 0.5 / 1024, kv[q] + 0.5 - 0.5 / 1024
            if flip then u0, u1 = u1, u0 end
            local rot = rng() * mpi
            for c = 0, 2 do
                local ang = rot + c * mpi / 3
                local ex, ey = mcos(ang) * size * 0.5, msin(ang) * size * 0.5
                -- cards facing the sun read a little brighter
                local fl = 0.82 + 0.25 * mabs(-msin(ang) * L.sx + mcos(ang) * L.sy)
                local r, g, b = haze(255 * fl, 255 * fl, 255 * fl, dd)
                local A1 = V(x - ex, y - ey, z, u0, v1, r, g, b)
                local B1 = V(x + ex, y + ey, z, u1, v1, r, g, b)
                local C1 = V(x + ex, y + ey, z + size, u1, v0, r, g, b)
                local D1 = V(x - ex, y - ey, z + size, u0, v0, r, g, b)
                local k = #cards
                cards[k + 1], cards[k + 2], cards[k + 3], cards[k + 4], cards[k + 5], cards[k + 6] = A1, B1, C1, A1, C1, D1
            end
            -- contact shadow: BRUSH cell col 0, row 3 (softest edge)
            local s, zb = size * 0.75, L.height(x, y) + 0.8
            local sa = 150 * (1 - mmin(1, dd / 14000))
            local bu0, bv0, bu1, bv1 = 0.5 / 1024, 768.5 / 1024, 255.5 / 1024, 1023.5 / 1024
            local P1 = V(x - s, y - s * 0.7, zb, bu0, bv0, 26, 20, 12, sa)
            local P2 = V(x + s, y - s * 0.7, zb, bu1, bv0, 26, 20, 12, sa)
            local P3 = V(x + s, y + s * 0.7, zb, bu1, bv1, 26, 20, 12, sa)
            local P4 = V(x - s, y + s * 0.7, zb, bu0, bv1, 26, 20, 12, sa)
            local k = #blobs
            blobs[k + 1], blobs[k + 2], blobs[k + 3], blobs[k + 4], blobs[k + 5], blobs[k + 6] = P1, P2, P3, P1, P3, P4
        end
        J_tick(1)
    end
    return cards, blobs
end

local function buildLand()
    L.c, L.s = FIELD.c, FIELD.s
    L.O = Vector(FIELD.ox, FIELD.oy, FIELD.floorZ)
    L.sx, L.sy, L.sz = SUN.lx, SUN.ly, SUN.lz
    local near, far = buildGround()
    L.near, L.nearT = upload(near, L.near)
    near = nil
    L.far, L.farT = upload(far, L.far)
    far = nil
    J_tick(4)
    L.path, L.pathT = upload(buildPath(), L.path)
    L.shell, L.shellT = upload(buildShell(), L.shell)
    local cards, blobs = buildBushes()
    L.bush, L.bushT = upload(cards, L.bush)
    L.blob, L.blobT = upload(blobs, L.blob)
    L.tris = (L.nearT or 0) + (L.farT or 0) + (L.pathT or 0) + (L.shellT or 0) * mclamp(mfloor(CFG.grassLayers), 0, 12)
        + (L.bushT or 0) + (L.blobT or 0)
    L.ready = true
end

local function landKey()
    return string.format("%.0f:%.0f:%.0f:%.0f|%s|%d:%.0f:%.0f:%.0f:%.0f:%.0f:%.0f:%.0f:%.2f:%.0f|%.0f:%.0f:%s:%.0f:%.2f|%d:%.2f|%.0f",
        FIELD.ox or 0, FIELD.oy or 0, FIELD.floorZ or 0, CFG.sceneYaw, SUN.key .. ":" .. CFG.palette,
        CFG.landSeed, CFG.basinR, CFG.hillDist, CFG.hillH, CFG.hillW, CFG.rollH, CFG.landR, CFG.landHaze, CFG.grassTone, CFG.groundTile,
        CFG.grassR, CFG.bladeTile, tostring(CFG.pathOn), CFG.pathW, CFG.pathCurve,
        CFG.bushes, CFG.bushSize, mmin(10000, (FIELD.farD or 12000) * 0.8) / 500)
end

L.request = function()
    if not render.isHUDActive() then return end
    if not create() then return end
    BRUSH.ensure(true)
    if not L.texQueued then
        L.texQueued = true
        addJob("ground tex", function() J_rt(L.grt); paintGround() end, function() L.groundTex = true end)
        if L.brt then addJob("blades tex", function() J_rt(L.brt); paintBlades() end, function() L.bladeTex = true end) end
        if L.bushRT then addJob("bush tex", function() J_rt(L.bushRT); paintBushes() end, function() L.bushTex = true end) end
    end
    local key = landKey()
    if key == L.key then return end
    if L.building then L.again = true return end
    L.key, L.building = key, true
    addJob("land", buildLand, function()
        L.building = false
        if L.again then L.again = false; L.request() end
    end)
end
BAKE.arcade = L.request

-- inside, before props (stencil bit 1 is set by the caller): far ground scaled toward
-- the eye, depth cleared, then everything near with real depth (props and players are
-- hidden by hills and grass as they should be)
L.draw = function(nearOnly)
    if not (L.ready and L.gmat) then return end
    local c0 = cpuUsed()
    local M, TV, SV, O = L.M, L.TV, L.SV, L.O
    local e = render.getEyePos()
    local farD = (FIELD.farD or 12000) * 0.95
    local reserve = (DOME.tris or 0) + 2500
    render.setRGBA(255, 255, 255, 255)
    -- far ground: p -> eye + k (O + p - eye), same picture, inside the far plane
    if not nearOnly and L.far and mesh.trianglesLeftRender() > L.farT + reserve then
        local k = mmin(1, farD / mclamp(CFG.landR, 20000, 150000))
        M:setIdentity()
        SV.x, SV.y, SV.z = k, k, k
        M:setScale(SV)
        TV.x, TV.y, TV.z = e.x + k * (O.x - e.x), e.y + k * (O.y - e.y), e.z + k * (O.z - e.z)
        M:setTranslation(TV)
        render.setMaterial(L.gmat)
        render.pushMatrix(M, true)
        L.far:draw()
        render.popMatrix()
        render.clearDepth(false)
    end
    -- near: real positions (scaled only if the view's far plane is unusually short)
    local kn = mmin(1, farD / NEAR_R)
    M:setIdentity()
    SV.x, SV.y, SV.z = kn, kn, kn
    M:setScale(SV)
    TV.x, TV.y, TV.z = e.x + kn * (O.x - e.x), e.y + kn * (O.y - e.y), e.z + kn * (O.z - e.z)
    M:setTranslation(TV)
    render.pushMatrix(M, true)
    if L.near and mesh.trianglesLeftRender() > L.nearT + reserve then
        render.setMaterial(L.gmat)
        L.near:draw()
    end
    if L.path and mesh.trianglesLeftRender() > L.pathT + reserve then
        render.setMaterial(L.gmat)
        L.path:draw()
    end
    if L.bushTex and L.blob and BRUSH.ready and mesh.trianglesLeftRender() > L.blobT + reserve then
        render.setMaterial(BRUSH.mat)
        L.blob:draw()
    end
    if L.bushTex and L.bush and L.bushMat and mesh.trianglesLeftRender() > L.bushT + reserve then
        render.setMaterial(L.bushMat)
        L.bush:draw()
    end
    render.popMatrix()
    -- shell grass: bottom layer first; each layer a little higher, swaying with the wind
    local n = mclamp(mfloor(CFG.grassLayers), 0, 12)
    if not nearOnly and n > 0 and L.bladeTex and L.shell and kn >= 1 then
        local t = curtime()
        local wy = CFG.windYaw * mpi / 180
        local wx, wyy = mcos(wy), msin(wy)
        local gh = mclamp(CFG.grassH, 4, 200)
        for i = 1, n do
            if mesh.trianglesLeftRender() < L.shellT + reserve then break end
            local m = shellMat(i, n)
            if not m then break end
            local f = i / n
            local sw = CFG.grassSway * 4 * f ^ 1.6 * msin(t * 1.15 + i * 0.12) + CFG.grassSway * 1.5 * f * msin(t * 0.37)
            M:setIdentity()
            TV.x, TV.y, TV.z = O.x + wx * sw, O.y + wyy * sw, O.z + gh * f
            M:setTranslation(TV)
            render.setMaterial(m)
            render.pushMatrix(M, true)
            L.shell:draw()
            render.popMatrix()
        end
    end
    render.setMaterial(nil)
    profAdd("land", cpuUsed() - c0)
end

hook.add("removed", "land_free", function()
    for _, k in ipairs({ "near", "far", "path", "shell", "bush", "blob" }) do
        if L[k] then pcall(L[k].destroy, L[k]) end
    end
end)
end  -- land scope
