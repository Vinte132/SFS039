-- sfsim world mesh: real map collision from the sfsim_dump map part (`sfsim.py import-dump` writes
-- gamedata/map_<name>.tri). Turned on per scenario: "world": {"map": "gm_flatgrass"}.
--   world.map_offset   z shift added to the map (default: ground under (0,0) becomes z = 0, so
--                      default chip/player positions stand on the map; 0 = real game coordinates)
-- Triangles go into a 2D grid (CELL units). Rays walk the grid cells along their XY path.
return function(S)
local sqrt, abs, floor, min, max, huge = math.sqrt, math.abs, math.floor, math.min, math.max, math.huge
local WM = {}
S.WM = WM
local R
local prevStart = S.onRunStart
function S.onRunStart(run) if prevStart then prevStart(run) end R = run end
local CELL = 512
local cache = {}   -- map name -> mesh (shared by all runs in this process)

-- triangle record from 9 numbers (+ optional sky flag): a, edges, unit normal, AABB
local function mkTri(v)
  if #v < 9 then return nil end
  local ax, ay, az, bx, by, bz, cx, cy, cz = v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9]
  local ex, ey, ez = bx - ax, by - ay, bz - az
  local fx, fy, fz = cx - ax, cy - ay, cz - az
  local nx, ny, nz = ey * fz - ez * fy, ez * fx - ex * fz, ex * fy - ey * fx
  local l = sqrt(nx * nx + ny * ny + nz * nz)
  if l <= 1e-6 then return nil end
  return { ax, ay, az, ex, ey, ez, fx, fy, fz, nx / l, ny / l, nz / l,
    min(ax, bx, cx), min(ay, by, cy), min(az, bz, cz), max(ax, bx, cx), max(ay, by, cy), max(az, bz, cz), v[10] == 1 }
end
-- Source AngleMatrix (pitch, yaw, roll): world = M * local
local function angleMatrix(p, y, r)
  local rad = math.pi / 180
  local sp, cp, sy, cy, sr, cr = math.sin(p * rad), math.cos(p * rad), math.sin(y * rad), math.cos(y * rad), math.sin(r * rad), math.cos(r * rad)
  return { { cp * cy, sr * sp * cy - cr * sy, cr * sp * cy + sr * sy },
           { cp * sy, sr * sp * sy + cr * cy, cr * sp * sy - sr * cy },
           { -sp, sr * cp, cr * cp } }
end

local function load(name)
  if cache[name] ~= nil then return cache[name] or nil end
  local f = io.open(S.DIR .. "gamedata/map_" .. name .. ".tri", "rb")
  if not f then cache[name] = false return nil end
  local s = f:read("*a") f:close()
  local ef = io.open(S.DIR .. "gamedata/map_" .. name .. ".extra.tri", "rb")  -- static props + brush entities
  if ef then s = s .. "\n" .. ef:read("*a") ef:close() end
  local tris = {}
  local bx1, by1, bx2, by2 = huge, huge, -huge, -huge
  for line in s:gmatch("[^\n]+") do
    local v = {}
    for n in line:gmatch("%S+") do v[#v + 1] = tonumber(n) end
    local t = mkTri(v)
    if t then
      tris[#tris + 1] = t
      bx1, by1 = min(bx1, t[13]), min(by1, t[14])
      bx2, by2 = max(bx2, t[16]), max(by2, t[17])
    end
  end
  -- displacement terrain: height grid with up to 4 layers per point (map_<name>.disp)
  local terrain
  local df = io.open(S.DIR .. "gamedata/map_" .. name .. ".disp", "rb")
  if df then
    local head = df:read("*l")
    local x0, y0, step, nx, ny = head:match("(%S+) (%S+) (%S+) (%S+) (%S+)")
    terrain = { x0 = tonumber(x0), y0 = tonumber(y0), step = tonumber(step), nx = tonumber(nx), ny = tonumber(ny), pts = {} }
    local j = 0
    for line in df:lines() do
      local i = 0
      for tok in line:gmatch("%S+") do
        if tok ~= "-" then
          local zs = {}
          for z in tok:gmatch("[^/]+") do zs[#zs + 1] = tonumber(z) end
          table.sort(zs)
          terrain.pts[j * terrain.nx + i] = zs
        end
        i = i + 1
      end
      j = j + 1
    end
    df:close()
  end
  -- static props, instanced (map_<name>.props): model-space triangles once, instances by position/angles
  local insts = {}
  local pf = io.open(S.DIR .. "gamedata/map_" .. name .. ".props", "rb")
  if pf then
    local models, curM, left = {}, nil, 0
    for line in pf:lines() do
      if left > 0 then
        local v = {}
        for n in line:gmatch("%S+") do v[#v + 1] = tonumber(n) end
        local t = mkTri(v)
        if t then curM[#curM + 1] = t end
        left = left - 1
      else
        local tag, rest = line:match("^(%a) (.*)$")
        if tag == "M" then
          local mdl, n = rest:match("(%S+) (%d+)")
          curM = {} models[mdl] = curM left = tonumber(n)
        elseif tag == "I" then
          local mdl, x, y, z, ap, ay, ar = rest:match("(%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)")
          local mt = models[mdl]
          if mt and #mt > 0 then
            local M = angleMatrix(tonumber(ap), tonumber(ay), tonumber(ar))
            local o = { tonumber(x), tonumber(y), tonumber(z) }
            local b = { huge, huge, huge, -huge, -huge, -huge }
            for _, t in ipairs(mt) do
              for _, c in ipairs({ { t[13], t[14], t[15] }, { t[16], t[17], t[18] }, { t[13], t[17], t[15] }, { t[16], t[14], t[18] },
                { t[13], t[14], t[18] }, { t[16], t[17], t[15] }, { t[13], t[17], t[18] }, { t[16], t[14], t[15] } }) do
                for i = 1, 3 do
                  local w = o[i] + M[i][1] * c[1] + M[i][2] * c[2] + M[i][3] * c[3]
                  if w < b[i] then b[i] = w end
                  if w > b[i + 3] then b[i + 3] = w end
                end
              end
            end
            insts[#insts + 1] = { tris = mt, M = M, o = o, b = b }
          end
        end
      end
    end
    pf:close()
  end
  local bf = io.open(S.DIR .. "gamedata/map_" .. name .. ".bounds", "rb")
  local wb
  if bf then wb = {} for n in bf:read("*a"):gmatch("%S+") do wb[#wb + 1] = tonumber(n) end bf:close() end
  local m = { insts = insts, icells = {}, terrain = terrain, wb = wb, tris = tris, x0 = bx1, y0 = by1, nx = floor((bx2 - bx1) / CELL) + 1, ny = floor((by2 - by1) / CELL) + 1, cells = {} }
  for i, t in ipairs(tris) do
    for cy = floor((t[14] - m.y0) / CELL), floor((t[17] - m.y0) / CELL) do
      for cx = floor((t[13] - m.x0) / CELL), floor((t[16] - m.x0) / CELL) do
        local k = cy * m.nx + cx
        local c = m.cells[k]
        if not c then c = {} m.cells[k] = c end
        c[#c + 1] = i
      end
    end
  end
  for i, I in ipairs(insts) do
    local b = I.b
    for cy = max(0, floor((b[2] - m.y0) / CELL)), floor((b[5] - m.y0) / CELL) do
      for cx = max(0, floor((b[1] - m.x0) / CELL)), floor((b[4] - m.x0) / CELL) do
        local k = cy * m.nx + cx
        local c = m.icells[k]
        if not c then c = {} m.icells[k] = c end
        c[#c + 1] = i
      end
    end
  end
  cache[name] = m
  return m
end

function WM.preload(name) load(type(name) == "string" and name or "gm_flatgrass") end

-- current run's mesh + z offset (nil when the scenario has no map)
local function cur()
  local w = R.cfg.world
  if not w or not w.map then return nil end
  if R._wm == nil then
    local m = load(type(w.map) == "string" and w.map or "gm_flatgrass")
    if not m then
      R._wm = false
      S.warn("world.map '" .. tostring(w.map) .. "': no gamedata/map_" .. tostring(w.map) .. ".tri (run sfsim.py import-dump)")
    else
      R._wm = m
      R._wmOff = 0
      if w.map_offset ~= nil then R._wmOff = w.map_offset
      else
        local z = WM.rawGround(m, 0, 0, 1e5)
        R._wmOff = z and -z or 0
      end
    end
  end
  return R._wm or nil, R._wmOff
end
WM.cur = cur

-- ray (sx,sy,sz)+(dx,dy,dz)*t, t in [0,1] vs one triangle, two-sided. Returns t, normal facing the ray.
local function rayTri(t, sx, sy, sz, dx, dy, dz)
  local ex, ey, ez, fx, fy, fz = t[4], t[5], t[6], t[7], t[8], t[9]
  local px, py, pz = dy * fz - dz * fy, dz * fx - dx * fz, dx * fy - dy * fx
  local det = ex * px + ey * py + ez * pz
  if abs(det) < 1e-9 then return nil end
  local inv = 1 / det
  local tx, ty, tz = sx - t[1], sy - t[2], sz - t[3]
  local u = (tx * px + ty * py + tz * pz) * inv
  if u < 0 or u > 1 then return nil end
  local qx, qy, qz = ty * ez - tz * ey, tz * ex - tx * ez, tx * ey - ty * ex
  local v = (dx * qx + dy * qy + dz * qz) * inv
  if v < 0 or u + v > 1 then return nil end
  local f = (fx * qx + fy * qy + fz * qz) * inv
  if f < 0 or f > 1 then return nil end
  return f
end

-- ray vs one static prop instance. Hull: corner chosen per face like world faces.
-- Returns f, facing normal (world), raw (into-solid) world normal z.
local function rayInst(I, sx, sy, sz, dx, dy, dz, hx1, hy1, hz1, hx2, hy2, hz2, steepOnly, best)
  local b = I.b
  -- quick reject: segment vs the instance box grown by the hull
  local tmin, tmax = 0, best
  local s, d = { sx, sy, sz }, { dx, dy, dz }
  local lo, hi = { b[1] - hx2, b[2] - hy2, b[3] - hz2 }, { b[4] - hx1, b[5] - hy1, b[6] - hz1 }
  for i = 1, 3 do
    if abs(d[i]) < 1e-12 then
      if s[i] < lo[i] or s[i] > hi[i] then return nil end
    else
      local t1, t2 = (lo[i] - s[i]) / d[i], (hi[i] - s[i]) / d[i]
      if t1 > t2 then t1, t2 = t2, t1 end
      if t1 > tmin then tmin = t1 end
      if t2 < tmax then tmax = t2 end
      if tmin > tmax then return nil end
    end
  end
  local M, o = I.M, I.o
  local ldx = M[1][1] * dx + M[2][1] * dy + M[3][1] * dz
  local ldy = M[1][2] * dx + M[2][2] * dy + M[3][2] * dz
  local ldz = M[1][3] * dx + M[2][3] * dy + M[3][3] * dz
  local bf, bnx, bny, bnz, braw
  for _, t in ipairs(I.tris) do
    local wx = M[1][1] * t[10] + M[1][2] * t[11] + M[1][3] * t[12]
    local wy = M[2][1] * t[10] + M[2][2] * t[11] + M[2][3] * t[12]
    local wz = M[3][1] * t[10] + M[3][2] * t[11] + M[3][3] * t[12]
    local fx, fy, fz = wx, wy, wz
    if fx * dx + fy * dy + fz * dz > 0 then fx, fy, fz = -fx, -fy, -fz end
    if not (steepOnly and abs(fz) > 0.7) then
      local px = sx + (fx > 0 and hx1 or hx2) - o[1]
      local py = sy + (fy > 0 and hy1 or hy2) - o[2]
      local pz = sz + (fz > 0 and hz1 or hz2) - o[3]
      local lx = M[1][1] * px + M[2][1] * py + M[3][1] * pz
      local ly = M[1][2] * px + M[2][2] * py + M[3][2] * pz
      local lz = M[1][3] * px + M[2][3] * py + M[3][3] * pz
      local f = rayTri(t, lx, ly, lz, ldx, ldy, ldz)
      if f and f < (bf or best) then bf, bnx, bny, bnz, braw = f, fx, fy, fz, wz end
    end
  end
  return bf, bnx, bny, bnz, braw
end

-- visit the grid cells along a segment's XY path; fn(cellKey) returns true to stop early
local function walk(m, sx, sy, dx, dy, fn)
  local gx, gy = (sx - m.x0) / CELL, (sy - m.y0) / CELL
  local cx, cy = floor(gx), floor(gy)
  local ex, ey = floor((sx + dx - m.x0) / CELL), floor((sy + dy - m.y0) / CELL)
  local stepx, stepy = dx > 0 and 1 or -1, dy > 0 and 1 or -1
  local tdx = dx ~= 0 and abs(CELL / dx) or huge
  local tdy = dy ~= 0 and abs(CELL / dy) or huge
  local tmx = dx ~= 0 and ((dx > 0 and (cx + 1 - gx) or (gx - cx)) * CELL / abs(dx)) or huge
  local tmy = dy ~= 0 and ((dy > 0 and (cy + 1 - gy) or (gy - cy)) * CELL / abs(dy)) or huge
  for _ = 1, m.nx + m.ny + 2 do
    if cx >= 0 and cy >= 0 and cx < m.nx and cy < m.ny then
      if fn(cy * m.nx + cx) then return end
    end
    if cx == ex and cy == ey then return end
    if tmx < tmy then cx = cx + stepx; tmx = tmx + tdx else cy = cy + stepy; tmy = tmy + tdy end
  end
end

-- trace a ray or (approximately) a box through the map. Box: the ray starts from the box corner that
-- leads into each triangle's plane (exact for big faces, misses box-vs-edge contacts).
-- Returns fraction, nx, ny, nz (in run coordinates) or nil.
function WM.trace(sx, sy, sz, dx, dy, dz, hmn, hmx, steepOnly)
  local m, off = cur()
  if not m then return nil end
  sz = sz - off
  local best, bn, seen = 1, nil, {}
  local tris = m.tris
  local hx1, hy1, hz1, hx2, hy2, hz2 = 0, 0, 0, 0, 0, 0
  if hmn then hx1, hy1, hz1, hx2, hy2, hz2 = hmn.x, hmn.y, hmn.z, hmx.x, hmx.y, hmx.z end
  local pad = max(abs(hx1), abs(hx2), abs(hy1), abs(hy2))
  local iseen = {}
  local function test(k)
    for _, ii in ipairs(m.icells[k] or {}) do
      if not iseen[ii] then
        iseen[ii] = true
        local f, nx, ny, nz = rayInst(m.insts[ii], sx, sy, sz, dx, dy, dz, hx1, hy1, hz1, hx2, hy2, hz2, steepOnly, best)
        if f and f < best then best, bn = f, { nx, ny, nz, false } end
      end
    end
    local list = m.cells[k]
    if not list then return false end
    for _, i in ipairs(list) do
      if not seen[i] then
        seen[i] = true
        local t = tris[i]
        local nx, ny, nz = t[10], t[11], t[12]
        if nx * dx + ny * dy + nz * dz > 0 then nx, ny, nz = -nx, -ny, -nz end
        if not (steepOnly and abs(nz) > 0.7) then
          local ox = nx > 0 and hx1 or hx2
          local oy = ny > 0 and hy1 or hy2
          local oz = nz > 0 and hz1 or hz2
          local f = rayTri(t, sx + ox, sy + oy, sz + oz, dx, dy, dz)
          if f and f < best then best, bn = f, { nx, ny, nz, t[19] } end
        end
      end
    end
    return false
  end
  if pad > 0 then
    -- boxes: gather cells around the swept XY bounds
    local x1, x2 = min(sx, sx + dx) + min(hx1, 0), max(sx, sx + dx) + max(hx2, 0)
    local y1, y2 = min(sy, sy + dy) + min(hy1, 0), max(sy, sy + dy) + max(hy2, 0)
    for cy = max(0, floor((y1 - m.y0) / CELL)), min(m.ny - 1, floor((y2 - m.y0) / CELL)) do
      for cx = max(0, floor((x1 - m.x0) / CELL)), min(m.nx - 1, floor((x2 - m.x0) / CELL)) do
        test(cy * m.nx + cx)
      end
    end
  else
    walk(m, sx, sy, dx, dy, test)
  end
  -- displacement terrain (rays and the box's bottom face)
  local tf, tnx, tny, tnz
  if not steepOnly and m.terrain then tf, tnx, tny, tnz = WM.terrainHit(m.terrain, sx, sy, sz + hz1, dx, dy, dz, best) end
  if tf and tf < best then best, bn = tf, { tnx, tny, tnz, false } end
  if bn then return best, bn[1], bn[2], bn[3], bn[4] == true end
end

-- first face straight up/down from a map point: returns its raw (into-solid) normal z and distance, or nil
local function vertHit(m, x, y, z, dir)
  local k = floor((y - m.y0) / CELL) * m.nx + floor((x - m.x0) / CELL)
  local c = m.cells[k]
  local best, bnz
  for _, ii in ipairs(m.icells[k] or {}) do
    local f, _, _, _, raw = rayInst(m.insts[ii], x, y, z, 0, 0, dir * 1e5, 0, 0, 0, 0, 0, 0, false, best or 1)
    if f and (not best or f < best) then best, bnz = f, raw end
  end
  if not c then return bnz, best and best * 1e5 end
  for _, i in ipairs(c) do
    local t = m.tris[i]
    local f = rayTri(t, x, y, z, 0, 0, dir * 1e5)
    if f and (not best or f < best) then best, bnz = f, t[12] end
  end
  return bnz, best and best * 1e5
end

-- terrain height at (x,y) on the layer next to zRef: mode "below" = highest layer <= zRef, "above" = lowest > zRef.
-- Bilinear over the 4 grid corners; nil when a corner has no terrain on that side.
local function pick(zs, zRef, below)
  if not zs then return nil end
  if below then for k = #zs, 1, -1 do if zs[k] <= zRef then return zs[k] end end
  else for k = 1, #zs do if zs[k] > zRef then return zs[k] end end end
end
local function tHeight(T, x, y, zRef, below)
  if not T then return nil end
  local fx, fy = (x - T.x0) / T.step, (y - T.y0) / T.step
  local i, j = floor(fx), floor(fy)
  if i < 0 or j < 0 or i >= T.nx - 1 or j >= T.ny - 1 then return nil end
  local tx, ty = fx - i, fy - j
  local p = T.pts
  local base = j * T.nx + i
  local zr = zRef + (below and 24 or -24)  -- tolerance: corners of a slope sit a little off zRef
  local a, b, c, d = pick(p[base], zr, below), pick(p[base + 1], zr, below), pick(p[base + T.nx], zr, below), pick(p[base + T.nx + 1], zr, below)
  local z
  if a and b and c and d then
    z = (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty
  else
    -- edge of a displacement: weight the corners that have terrain (needs at least one close corner)
    local ws, zs = 0, 0
    local function add(v, w) if v and w > 0 then ws = ws + w zs = zs + v * w end end
    add(a, (1 - tx) * (1 - ty)) add(b, tx * (1 - ty)) add(c, (1 - tx) * ty) add(d, tx * ty)
    if ws < 0.25 then return nil end
    z = zs / ws
  end
  if below and z > zRef + 24 then return nil end
  if not below and z < zRef - 24 then return nil end
  return z
end
WM.tHeight = tHeight

-- march a segment over the terrain; returns fraction and normal of the first crossing from above
local function terrainHit(T, sx, sy, sz, dx, dy, dz, maxF)
  if not T then return nil end
  local len = sqrt(dx * dx + dy * dy + dz * dz)
  local n = min(4000, max(1, floor(len * maxF / 24) + 1))
  local function gap(f)
    local x, y, z = sx + dx * f, sy + dy * f, sz + dz * f
    local h = tHeight(T, x, y, z + 32, true)
    return h and (z - h) or nil
  end
  local pf, pg = 0, gap(0)
  for k = 1, n do
    local f = maxF * k / n
    local g = gap(f)
    if pg and g and pg > 0 and g <= 0 then
      local lo, hi = pf, f
      for _ = 1, 10 do
        local mid = (lo + hi) / 2
        local gm = gap(mid)
        if gm and gm > 0 then lo = mid else hi = mid end
      end
      local x, y, z = sx + dx * hi, sy + dy * hi, sz + dz * hi
      local e = 8
      local hx1, hx2 = tHeight(T, x - e, y, z + 32, true), tHeight(T, x + e, y, z + 32, true)
      local hy1, hy2 = tHeight(T, x, y - e, z + 32, true), tHeight(T, x, y + e, z + 32, true)
      local gx = (hx1 and hx2) and (hx2 - hx1) / (2 * e) or 0
      local gy = (hy1 and hy2) and (hy2 - hy1) / (2 * e) or 0
      local l = sqrt(gx * gx + gy * gy + 1)
      return hi, -gx / l, -gy / l, 1 / l
    end
    pf, pg = f, g
  end
end
WM.terrainHit = terrainHit

-- open air (0) or solid/void (1) at a run-coordinate point. Brush faces wind clockwise, so the raw
-- normal points into the solid: from open air, the face above has normal +z and the face below -z.
function WM.contents(x, y, z)
  local m, off = cur()
  if not m then return nil end
  z = z - off
  local up, du = vertHit(m, x, y, z, 1)
  local down, dd = vertHit(m, x, y, z, -1)
  local T = m.terrain
  local ta, tb = tHeight(T, x, y, z, false), tHeight(T, x, y, z, true)
  -- terrain above the point and nearer than any brush face: underground
  if ta and (not du or ta - z < du) then return 1 end
  local upOk = up and up > 0
  local downOk = (down and down < 0) or false
  if tb and (not dd or z - tb < dd) then downOk = true end
  if upOk and downOk then return 0 end
  return 1
end

-- map bounds in run coordinates
function WM.bounds()
  local m, off = cur()
  if not m then return nil end
  if not m.bz and m.wb and #m.wb == 6 then m.bz = m.wb end
  if not m.bz then
    local z1, z2, x2, y2 = huge, -huge, -huge, -huge
    for _, t in ipairs(m.tris) do z1, z2 = min(z1, t[15]), max(z2, t[18]) x2, y2 = max(x2, t[16]), max(y2, t[17]) end
    m.bz = { m.x0, m.y0, z1, x2, y2, z2 }
  end
  local b = m.bz
  return b[1], b[2], b[3] + off, b[4], b[5], b[6] + off
end

-- highest upward-facing surface at (x,y) below height zTop (map coordinates)
function WM.rawGround(m, x, y, zTop)
  local best
  local k = floor((y - m.y0) / CELL) * m.nx + floor((x - m.x0) / CELL)
  local c = m.cells[k]
  local tz = tHeight(m.terrain, x, y, zTop, true)
  if tz then best = tz end
  for _, ii in ipairs(m.icells[k] or {}) do
    local f, _, _, nz = rayInst(m.insts[ii], x, y, zTop, 0, 0, -2e5, 0, 0, 0, 0, 0, 0, false, 1)
    if f and nz > 0.7 then
      local z = zTop - 2e5 * f
      if not best or z > best then best = z end
    end
  end
  if not c then return best end
  for _, i in ipairs(c) do
    local t = m.tris[i]
    if (t[12] > 0.7 or t[12] < -0.7) and not t[19] then
      local f = rayTri(t, x, y, zTop, 0, 0, -2e5)
      if f then
        local z = zTop - 2e5 * f
        if not best or z > best then best = z end
      end
    end
  end
  return best
end

-- ground z (run coordinates) under point p; nil without a map
function WM.ground(x, y, zTop)
  local m, off = cur()
  if not m then return nil end
  local z = WM.rawGround(m, x, y, zTop - off)
  return z and (z + off) or -huge
end
end
