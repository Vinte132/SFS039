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

local function load(name)
  if cache[name] ~= nil then return cache[name] or nil end
  local f = io.open(S.DIR .. "gamedata/map_" .. name .. ".tri", "rb")
  if not f then cache[name] = false return nil end
  local s = f:read("*a") f:close()
  local tris = {}
  local bx1, by1, bx2, by2 = huge, huge, -huge, -huge
  for line in s:gmatch("[^\n]+") do
    local v = {}
    for n in line:gmatch("%S+") do v[#v + 1] = tonumber(n) end
    if #v >= 9 then
      local ax, ay, az, bx, by, bz, cx, cy, cz = v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9]
      local ex, ey, ez = bx - ax, by - ay, bz - az
      local fx, fy, fz = cx - ax, cy - ay, cz - az
      local nx, ny, nz = ey * fz - ez * fy, ez * fx - ex * fz, ex * fy - ey * fx
      local l = sqrt(nx * nx + ny * ny + nz * nz)
      if l > 1e-6 then
        tris[#tris + 1] = { ax, ay, az, ex, ey, ez, fx, fy, fz, nx / l, ny / l, nz / l,
          min(ax, bx, cx), min(ay, by, cy), min(az, bz, cz), max(ax, bx, cx), max(ay, by, cy), max(az, bz, cz), v[10] == 1 }
        bx1, by1 = min(bx1, ax, bx, cx), min(by1, ay, by, cy)
        bx2, by2 = max(bx2, ax, bx, cx), max(by2, ay, by, cy)
      end
    end
  end
  local bf = io.open(S.DIR .. "gamedata/map_" .. name .. ".bounds", "rb")
  local wb
  if bf then wb = {} for n in bf:read("*a"):gmatch("%S+") do wb[#wb + 1] = tonumber(n) end bf:close() end
  local m = { wb = wb, tris = tris, x0 = bx1, y0 = by1, nx = floor((bx2 - bx1) / CELL) + 1, ny = floor((by2 - by1) / CELL) + 1, cells = {} }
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

-- visit the grid cells along a segment's XY path; fn(cellList) returns true to stop early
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
      local c = m.cells[cy * m.nx + cx]
      if c and fn(c) then return end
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
  local function test(list)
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
        local c = m.cells[cy * m.nx + cx]
        if c then test(c) end
      end
    end
  else
    walk(m, sx, sy, dx, dy, test)
  end
  if bn then return best, bn[1], bn[2], bn[3], bn[4] == true end
end

-- first face straight up/down from a map point: returns its raw (into-solid) normal z, or nil
local function vertHit(m, x, y, z, dir)
  local c = m.cells[floor((y - m.y0) / CELL) * m.nx + floor((x - m.x0) / CELL)]
  if not c then return nil end
  local best, bnz
  for _, i in ipairs(c) do
    local t = m.tris[i]
    local f = rayTri(t, x, y, z, 0, 0, dir * 1e5)
    if f and (not best or f < best) then best, bnz = f, t[12] end
  end
  return bnz
end

-- open air (0) or solid/void (1) at a run-coordinate point. Brush faces wind clockwise, so the raw
-- normal points into the solid: from open air, the face above has normal +z and the face below -z.
function WM.contents(x, y, z)
  local m, off = cur()
  if not m then return nil end
  z = z - off
  local up, down = vertHit(m, x, y, z, 1), vertHit(m, x, y, z, -1)
  if up and down and up > 0 and down < 0 then return 0 end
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
  local c = m.cells[floor((y - m.y0) / CELL) * m.nx + floor((x - m.x0) / CELL)]
  if not c then return nil end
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
