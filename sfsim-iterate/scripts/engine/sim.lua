-- scheduler, scenario events, physics step, probes/score/expect. S.execute(job, variant) -> report
return function(S)
local T = S.T
local V, A, C = T.newV, T.newA, T.newC
local fmt, floor, min, max, abs, sqrt = string.format, math.floor, math.min, math.max, math.abs, math.sqrt
local clock = os.clock
local R
local function cpuTickEndPublic(inst) S.cpuTickEnd(inst) end

local function vec(t, d) if t == nil then return d end if type(t) == "table" then return V(t[1] or t.x or 0, t[2] or t.y or 0, t[3] or t.z or 0) end return d end
local function ang(t, d) if t == nil then return d end if type(t) == "table" then return A(t[1] or t.p or 0, t[2] or t.y or 0, t[3] or t.r or 0) end return d end

-------------------------------------------------------------------------------- world setup
local function setupWorld()
  local cfg = R.cfg
  R.world = { id = 0, class = "worldspawn", model = "", valid = false, isWorld = true, pos = V(0, 0, 0), ang = A(0, 0, 0), scale = V(1, 1, 1), color = C(255, 255, 255, 255), props = {}, children = {}, bounds = { 0, 0, 0, 0, 0, 0 }, vel = V(0, 0, 0), angvel = V(0, 0, 0) }
  R.ents[0] = R.world
  R.players = {}
  local n = cfg.players or 2
  local specs = cfg.player_specs or {}
  for i = 1, n do
    local sp = specs[i] or {}
    local rec = S.newRec("player", sp.model or "models/player/kleiner.mdl", vec(sp.pos, V(-150, (i - 1) * 80, 0)), A(0, 0, 0))
    rec.isPlayer = true
    rec.isOwner = (i == 1)
    rec.name = sp.name or (i == 1 and "Owner" or ("Player" .. i))
    rec.steamid = "STEAM_0:1:" .. (1000 + i)
    rec.steamid64 = tostring(76561197960265728 + 2000 + i)
    rec.eye = ang(sp.ang, A(0, 0, 0))
    rec.keys, rec.keysPressedAt, rec.keysReleasedAt, rec.clientKeys = {}, {}, {}, {}
    rec.health, rec.maxhealth, rec.armor = 100, 100, 0
    rec.admin = sp.admin or false
    rec.superadmin = sp.superadmin or false
    rec.hud = false
    R.players[i] = rec
  end
  R.owner = R.players[1]
  local ca = cfg.chip_ang
  local chip = S.newRec("starfall_processor", "models/spacecode/sfchip.mdl", vec(cfg.chip_pos, V(0, 0, 0)), ca and A(ca[1], ca[2], ca[3]) or A(0, 0, 0))
  chip.bounds = S.GD.bounds("models/spacecode/sfchip.mdl") or { -6, -6, 0, 6, 6, 2 }
  chip.owner = R.owner
  chip.frozen = true
  R.chip = chip
  if cfg.screen ~= false then
    local scr = S.newRec("starfall_screen", "models/hunter/plates/plate1x1.mdl", vec(cfg.screen_pos, V(0, 200, 48)), A(0, -90, 90))
    scr.owner = R.owner; scr.frozen = true; scr.nosolid = cfg.screen_pos == nil; R.screen = scr
  end
  R.dying, R.kills = {}, 0
  R.hasNpc = false
  for _, e in ipairs(cfg.entities or {}) do
    local class = e.class or "prop_physics"
    local isNpc = e.npc
    if isNpc == nil then isNpc = class:sub(1, 4) == "npc_" end
    local model = e.model or (isNpc and "models/zombie/classic.mdl" or "models/props_junk/wood_crate001a.mdl")
    local rec = S.newRec(class, model, vec(e.pos, V(0, 0, 0)), ang(e.ang, A(0, 0, 0)))
    rec.physics = class == "prop_physics" and not isNpc
    rec.frozen = e.frozen ~= false
    rec.mass = e.mass
    rec.health = e.health
    if e.color then rec.color = C(e.color[1], e.color[2], e.color[3], e.color[4] or 255) end
    if isNpc then
      -- NPCs: no AI. They have health, an OBB that traces/finds/props hit, and an optional constant walk velocity.
      rec.npc = true
      R.hasNpc = true
      rec.health = e.health or 50
      rec.maxhealth = rec.health
      rec.walk = vec(e.vel, V(0, 0, 0))
      rec.vel = V(rec.walk.x, rec.walk.y, rec.walk.z)
      rec.frozen = false
      local b = rec.bounds
      if not (cfg.models and cfg.models[model:lower()]) and b[1] == -12 and b[2] == -12 and b[3] == -12 and b[4] == 12 and b[5] == 12 and b[6] == 12 then
        rec.bounds = { -16, -16, 0, 16, 16, 72 } -- unknown model: the HL2 human hull
      end
    end
    -- prop protection owner: "world" (default: map-placed entities and NPCs) or a player index
    local ow = e.owner
    if ow ~= nil and ow ~= "world" then
      rec.owner = R.players[ow]
      if not rec.owner then S.warn("scenario entity owner " .. tostring(ow) .. " is not a player index; owned by the world") end
    end
  end
end

-------------------------------------------------------------------------------- includes
local function collectIncludes()
  R.included, R.includeList = {}, {}
  local function add(path, from)
    local url, as = path:match("^(https?://%S+)%s+as%s+(%S+)")
    if url then
      if not S.resolvePath(as, from) then
        S.warn("--@include " .. url .. " as " .. as .. ": URL includes can't be fetched offline; put the file next to the chip as '" .. as .. "' to simulate it", nil, from)
        return
      end
      path = as
    elseif path:match("^https?://") then
      S.warn("--@include " .. path .. ": URL include needs 'as <name>' and can't be fetched offline", nil, from)
      return
    end
    local p = S.resolvePath(path, from)
    if not p then
      S.warn("--@include " .. path .. " (in " .. tostring(from) .. "): file not found among the chip files", nil, from)
      return
    end
    if R.included[p] then return end
    R.included[p] = true
    R.includeList[#R.includeList + 1] = p
    local d = R.files[p].dirs
    for _, inc in ipairs(d.include) do add(inc, p) end
    for _, dir in ipairs(d.includedir) do
      local base = (p:match("^(.*/)") or "") .. dir:gsub("^/", "")
      local found = false
      for f in pairs(R.files) do
        if f:sub(1, #base) == base or f:sub(1, #dir) == dir then found = true; add("/" .. f, p) end
      end
      if not found then S.warn("--@includedir " .. dir .. ": no files found", nil, p) end
    end
    for _, raw in ipairs(d.raw) do
      local name, arg = raw[1], raw[2]
      if not S.API.directives[name] and name ~= "includedata" then
        S.warn("--@" .. name .. " is not a StarfallEx directive (silently ignored in game)" .. ((name == "inputs" or name == "outputs" or name == "persist" or name == "trigger") and "; that's E2 syntax, use wire.adjustInputs/adjustOutputs" or ""), nil, p)
      end
      if (name == "include" or name == "includedir") and arg:find("%-%-") then
        S.warn("--@" .. name .. " line has a trailing comment; SF reads the whole rest of the line as the path", nil, p)
      end
    end
  end
  add("/" .. R.entry, nil)
  S.staticScan()
  local d = R.files[R.entry].dirs
  R.chipName = type(d.name) == "string" and d.name or R.entry
  R.chipAuthor = type(d.author) == "string" and d.author or ""
  R.entryRealm = d.realm or "shared"
  R.ownerOnly = d.owneronly ~= nil
  if d.clientmain then R.clientMain = S.resolvePath(d.clientmain, R.entry) end
end

-------------------------------------------------------------------------------- static scan (cached per job): every unknown lib.name / GLua-cased method, all files at once
local methodNames
local function allMethods()
  if methodNames then return methodNames end
  methodNames = {}
  for _, Ty in pairs(S.API.types) do for n in pairs(Ty.fn) do methodNames[n] = true end end
  return methodNames
end
function S.staticScan()
  local job = R.job
  if not job._static then
    local out = {}
    local libs = S.API.libs
    local localNames = {}
    for _, path in ipairs(R.includeList) do
      local toks = S.P.tokenize(R.files[path].src)
      local line = 1
      local sig = {}
      for _, t in ipairs(toks) do
        if t.k ~= "ws" and t.k ~= "comment" and t.k ~= "ccomment" and t.k ~= "bcomment" then sig[#sig + 1] = { t.k, t.v, line } end
        local _, nl = t.v:gsub("\n", "")
        line = line + nl
      end
      -- names declared local/param/assigned in the file shadow library names
      for i = 1, #sig - 1 do
        if sig[i][2] == "local" and sig[i + 1][1] == "name" then
          local j = i + 1
          while sig[j] and sig[j][1] == "name" do localNames[sig[j][2]] = true; if sig[j + 1] and sig[j + 1][2] == "," then j = j + 2 else break end end
        end
        if sig[i][2] == "function" then
          local j = i + 1
          while sig[j] and sig[j][2] ~= "(" do j = j + 1 end
          j = j + 1
          while sig[j] and sig[j][2] ~= ")" do if sig[j][1] == "name" then localNames[sig[j][2]] = true end j = j + 1 end
        end
        if sig[i][2] == "for" then
          local j = i + 1
          while sig[j] and sig[j][2] ~= "in" and sig[j][2] ~= "=" do if sig[j][1] == "name" then localNames[sig[j][2]] = true end j = j + 1 end
        end
        if sig[i][2] == "function" and sig[i + 1][1] == "name" and sig[i + 2] and sig[i + 2][2] ~= "." and sig[i + 2][2] ~= ":" then localNames[sig[i + 1][2]] = true end
      end
      for i = 1, #sig - 2 do
        local a, dot, b = sig[i], sig[i + 1], sig[i + 2]
        local prev = sig[i - 1]
        local isMember = prev and (prev[2] == "." or prev[2] == ":")
        if a[1] == "name" and dot[2] == "." and b[1] == "name" and not isMember and libs[a[2]] and a[2] ~= "builtins" and not localNames[a[2]] then
          local L = libs[a[2]]
          local nxt = sig[i + 3]
          local assigning = nxt and nxt[2] == "=" 
          local fieldOk = false
          for _, f in ipairs(L.fields or {}) do if f == b[2] then fieldOk = true end end
          if not L.fn[b[2]] and not L.tables[b[2]] and not fieldOk and not assigning and not (a[2] == "wire" and b[2] == "ports") and not (a[2] == "math" and (b[2] == "pi" or b[2] == "huge")) and not (a[2] == "trace" and b[2] == "trace") then
            out[#out + 1] = { msg = a[2] .. "." .. b[2] .. " does not exist in StarfallEx (" .. S.didYouMean(b[2], "field", a[2]) .. ")", where = path .. ":" .. a[3] }
          end
        end
        if dot[2] == ":" and b[1] == "name" and b[2]:match("^%u") and sig[i + 3] and (sig[i + 3][2] == "(" or sig[i + 3][1] == "str") then
          local lower = b[2]:sub(1, 1):lower() .. b[2]:sub(2)
          if allMethods()[lower] and not allMethods()[b[2]] then
            out[#out + 1] = { msg = ":" .. b[2] .. "() looks like GMod casing; StarfallEx methods are camelCase (:" .. lower .. "())", where = path .. ":" .. b[3] }
          end
        end
      end
    end
    job._static = out
  end
  for _, w in ipairs(job._static) do S.warn("STATIC " .. w.msg, nil, w.where) end
end

-------------------------------------------------------------------------------- NPCs (no AI): damage, walk velocity, prop impacts
-- Entity:applyDamage / physics impacts. An NPC at 0 health dies at the end of the tick (reapNpcs): isValid false,
-- gone from find.*, KILL line in the report.
function S.damage(e, amt, attacker)
  if amt <= 0 then return end
  if e.npc then
    if e.dying or e.dead then return end
    e.health = (e.health or 50) - amt
    e.damageTaken = (e.damageTaken or 0) + amt
    if e.health <= 0 then e.health = 0; e.dying = true; R.dying[#R.dying + 1] = e end
  elseif e.health ~= nil then
    e.health = max(0, e.health - amt)
  end
end
local function reapNpcs()
  if #R.dying == 0 then return end
  for _, e in ipairs(R.dying) do
    if e.valid then
      S.removeRec(e)
      e.dead = true
      R.kills = R.kills + 1
      local k = R.report.kills or {}
      R.report.kills = k
      k[#k + 1] = { class = e.class, id = e.id, t = S.round(R.t, 3) }
    end
  end
  R.dying = {}
end

local function npcStep(e, dt, g, floorZ)
  local w = e.walk
  local _, _, z1 = S.obb(e)
  local p = e.pos
  local grounded = floorZ == -math.huge or p.z + z1 <= floorZ + 0.5
  if grounded then
    -- friction back to the walk velocity over ~0.5 s
    local k = min(1, dt / 0.5)
    e.vel.x = e.vel.x + (w.x - e.vel.x) * k
    e.vel.y = e.vel.y + (w.y - e.vel.y) * k
    if e.vel.z < 0 then e.vel.z = 0 end
  else
    e.vel.z = e.vel.z - g * dt
  end
  p.x, p.y, p.z = p.x + e.vel.x * dt, p.y + e.vel.y * dt, p.z + e.vel.z * dt
  if floorZ > -math.huge and p.z + z1 < floorZ then p.z = floorZ - z1; if e.vel.z < 0 then e.vel.z = 0 end end
end

-- Prop -> NPC impact damage: Source's rule (game/server/physics_impact_damage.cpp, NPC table),
-- calibrated with chips/fidelity_probes/impact_probe.txt (fidelity/physics.md).
--   E = (c * dv)^2 * m_prop / m_npc   (x4 when m_prop >= 500 kg), dv = speed lost by the prop
--   damage = step table on E: >=150^2 5, >=250^2 10, >=350^2 50, >=500^2 100, >=1000^2 500
--   props < 2 kg do no damage; props < 5 kg do at most 5 and need > 36 u/s
local IMPACT_MIN_SPEED = 24
local IMPACT_C = 0.8          -- fitted: GMod splits one hit into several contact events
local IMPACT_REBOUND = 0.3    -- prop keeps 30% of its speed (measured 0.15-0.35)
local NPC_TABLE = { { 150 * 150, 5 }, { 250 * 250, 10 }, { 350 * 350, 50 }, { 500 * 500, 100 }, { 1000 * 1000, 500 } }
local function npcImpactDamage(m, speed, npcMass)
  if m < 2 then return 0 end
  if m < 5 and speed < 36 then return 0 end
  local dv = IMPACT_C * speed * (1 - IMPACT_REBOUND)
  local E = dv * dv * m / (npcMass or 100)
  if m >= 500 then E = E * 4 end
  local d = 0
  for _, row in ipairs(NPC_TABLE) do if E >= row[1] then d = row[2] else break end end
  if m < 5 and d > 5 then d = 5 end
  return d
end
S.npcImpactDamage = npcImpactDamage
local function propVsNpcs(e, ox, oy, oz, dx, dy, dz, speed)
  local px1, py1, pz1, px2, py2, pz2 = S.obb(e)
  local bestF, bestN, bestNpc
  for _, n in ipairs(R.entList) do
    if n.npc and n.valid and not n.dying then
      local np = S.wpos(n)
      local x1, y1, z1, x2, y2, z2 = S.obb(n)
      -- swept segment of the prop's centre against the NPC box grown by the prop's own extents (no tunnelling)
      local f, nrm = S.rayAABB(ox, oy, oz, dx, dy, dz,
        { np.x + x1 - px2, np.y + y1 - py2, np.z + z1 - pz2 }, { np.x + x2 - px1, np.y + y2 - py1, np.z + z2 - pz1 })
      if f and (not bestF or f < bestF) then bestF, bestN, bestNpc = f, nrm, n end
    end
  end
  return bestF, bestN, bestNpc
end

-------------------------------------------------------------------------------- physics
local GRAV = 600
local DRAG_C = 1.62e-5  -- fitted (fidelity/physics.md)
local LAND_K = 0.55     -- fitted (fidelity/physics.md)
local FRICTION = 0.64   -- default*default surface friction (0.8 * 0.8), measured 0.63 (fidelity/physics.md)
-- sliding friction = friction(prop surface) * friction(ground surface), like VPhysics
local function frictionOf(e, w)
  if w.friction then return w.friction end
  local sp = S.GD.surface(e.surfmat or "default")
  local sg = S.GD.surface(w.ground_material or "default")
  if not sp and not sg then return FRICTION end
  -- capped at 1.0: measured on the public server, phx_rubbertire2 (5 x 0.8) slides with mu 0.98
  return min(1, (sp and sp.friction or 0.8) * (sg and sg.friction or 0.8))
end
local function physStep(dt)
  local w = R.cfg.world or {}
  local boxes = w.boxes
  local floorZ = S.groundZ()
  local mapOn = S.WM.cur() ~= nil
  local g = (w.gravity or GRAV)
  for _, e in ipairs(R.entList) do
    if e.valid then
      if e.physics and not e.frozen and not e.parent then
        if not e.nogravity then e.vel.z = e.vel.z - g * dt end
        local vx, vy, vz = e.vel.x, e.vel.y, e.vel.z
        local sp = sqrt(vx * vx + vy * vy + vz * vz)
        -- air drag, fitted to GMod: dv/dt = -k v^2, k = DRAG_C * projected area / mass
        if e.drag ~= false and sp > 0.01 then
          local b, s = e.bounds, e.scale
          local sx, sy, sz = (b[4] - b[1]) * s.x, (b[5] - b[2]) * s.y, (b[6] - b[3]) * s.z
          local lx, ly, lz = T.mvec3(T.mT(T.a2m(e.ang)), vx, vy, vz)
          local area = (abs(lx) * sy * sz + abs(ly) * sx * sz + abs(lz) * sx * sy) / sp
          local k = (w.drag_c or DRAG_C) * (e.dragcoef or 1) * area / (e.mass or 50)
          local ns = sp / (1 + k * sp * dt) -- implicit step, never reverses
          local f = ns / sp
          vx, vy, vz = vx * f, vy * f, vz * f
          sp = ns
        end
        -- physenv MaxVelocity clamp (4000 measured)
        local vmax = w.maxvel or 4000
        if sp > vmax then local f = vmax / sp vx, vy, vz = vx * f, vy * f, vz * f end
        e.vel.x, e.vel.y, e.vel.z = vx, vy, vz
        local p = e.pos
        local ox, oy, oz = p.x, p.y, p.z
        local dx, dy, dz = e.vel.x * dt, e.vel.y * dt, e.vel.z * dt
        local speed = sqrt(e.vel.x * e.vel.x + e.vel.y * e.vel.y + e.vel.z * e.vel.z)
        local hitF
        if speed > IMPACT_MIN_SPEED and R.hasNpc then
          local f, nrm, npc = propVsNpcs(e, ox, oy, oz, dx, dy, dz, speed)
          if f then
            hitF = f
            local m = e.mass or 50
            local dmg = npcImpactDamage(m, speed, npc.mass or 100)
            if dmg > 0 then S.damage(npc, dmg, e.owner) end
            npc.hits = (npc.hits or 0) + 1
            local vx, vy, vz = e.vel.x, e.vel.y, e.vel.z
            local nx, ny, nz = 0, 0, 0
            if nrm then nx, ny, nz = nrm[1], nrm[2], nrm[3] end
            if nx == 0 and ny == 0 and nz == 0 then nx, ny, nz = -vx / speed, -vy / speed, -vz / speed end
            local vn = vx * nx + vy * ny + vz * nz
            local rb = IMPACT_REBOUND
            e.vel.x, e.vel.y, e.vel.z = (vx - 2 * vn * nx) * rb, (vy - 2 * vn * ny) * rb, (vz - 2 * vn * nz) * rb
            -- stop at the contact point (a hair outside)
            local fh = max(0, f - 1e-4)
            p.x, p.y, p.z = ox + dx * fh, oy + dy * fh, oz + dz * fh
          end
        end
        if not hitF and mapOn and (dx ~= 0 or dy ~= 0 or dz ~= 0) then
          -- map walls: sweep the prop's box against steep map faces (floors are handled below)
          local bx1, by1, bz1, bx2, by2, bz2 = S.obb(e)
          local mf, nx, ny, nz = S.WM.trace(ox, oy, oz, dx, dy, dz, { x = bx1, y = by1, z = bz1 + 2 }, { x = bx2, y = by2, z = bz2 }, true)
          if mf then
            hitF = mf
            local fh = max(0, mf - 1e-3)
            p.x, p.y, p.z = ox + dx * fh, oy + dy * fh, oz + dz * fh
            local vn = e.vel.x * nx + e.vel.y * ny + e.vel.z * nz
            if vn < 0 then
              local k = 1 + (e.elasticity or 0.15)
              e.vel.x, e.vel.y, e.vel.z = e.vel.x - k * vn * nx, e.vel.y - k * vn * ny, e.vel.z - k * vn * nz
            end
          end
        end
        if not hitF then p.x, p.y, p.z = ox + dx, oy + dy, oz + dz end
        local av = e.angvel
        if av.x ~= 0 or av.y ~= 0 or av.z ~= 0 then
          local l = sqrt(av.x * av.x + av.y * av.y + av.z * av.z)
          local m = T.mmul3(T.a2m(e.ang), T.axisMat({ x = av.x, y = av.y, z = av.z }, l * dt))
          e.ang = T.m2a(m)
        end
        local x1, y1, z1, x2, y2, z2 = S.obb(e)
        -- floor (map: the highest surface under the prop's centre)
        local fz = floorZ
        if mapOn then fz = S.WM.ground(p.x, p.y, p.z + z2) end
        if fz > -math.huge and p.z + z1 < fz then
          p.z = fz - z1
          if e.vel.z < 0 then
            local vz0 = e.vel.z
            e.vel.z = -e.vel.z * (e.elasticity or 0.15) if abs(e.vel.z) < 20 then e.vel.z = 0 end
            -- impact friction: landing removes sideways speed in proportion to the vertical speed lost
            -- (fitted: cube off a 512 u ledge, 342 -> 112 u/s; LAND_K * mu * dvn)
            local hs0 = sqrt(e.vel.x * e.vel.x + e.vel.y * e.vel.y)
            if hs0 > 0 and vz0 < -50 then -- real impacts only, not the per-tick gravity contact
              local dvn = e.vel.z - vz0
              local f = max(0, hs0 - LAND_K * frictionOf(e, w) * dvn) / hs0
              e.vel.x, e.vel.y = e.vel.x * f, e.vel.y * f
            end
          end
          -- sliding friction: constant deceleration mu*g (fitted: cube on flatgrass, mu 0.63)
          local hs = sqrt(e.vel.x * e.vel.x + e.vel.y * e.vel.y)
          if hs > 0 then
            local f = max(0, hs - frictionOf(e, w) * g * dt) / hs
            e.vel.x, e.vel.y = e.vel.x * f, e.vel.y * f
          end
          local f = max(0, 1 - 6 * dt)
          av.x, av.y, av.z = av.x * f, av.y * f, av.z * f
          e.onGround = true
        else e.onGround = false end
        if boxes then
          for _, b in ipairs(boxes) do
            local mn, mx = b.min, b.max
            local ox = min(p.x + x2, mx[1]) - max(p.x + x1, mn[1])
            local oy = min(p.y + y2, mx[2]) - max(p.y + y1, mn[2])
            local oz = min(p.z + z2, mx[3]) - max(p.z + z1, mn[3])
            if ox > 0 and oy > 0 and oz > 0 then
              if oz <= ox and oz <= oy then
                if p.z + (z1 + z2) / 2 > (mn[3] + mx[3]) / 2 then p.z = p.z + oz; if e.vel.z < 0 then e.vel.z = 0 end; e.vel.x, e.vel.y = e.vel.x * (1 - 6 * dt), e.vel.y * (1 - 6 * dt)
                else p.z = p.z - oz; if e.vel.z > 0 then e.vel.z = 0 end end
              elseif ox <= oy then
                if p.x > (mn[1] + mx[1]) / 2 then p.x = p.x + ox else p.x = p.x - ox end e.vel.x = 0
              else
                if p.y > (mn[2] + mx[2]) / 2 then p.y = p.y + oy else p.y = p.y - oy end e.vel.y = 0
              end
            end
          end
        end
      elseif e.npc then
        npcStep(e, dt, g, mapOn and S.WM.ground(e.pos.x, e.pos.y, e.pos.z + 72) or floorZ)
      elseif e.isHolo and (e.kvel or e.kangvel) then
        if e.kvel then local _, a = S.wpos(e) local x, y, z = T.mvec3(T.a2m(a), e.kvel.x, e.kvel.y, e.kvel.z) e.pos.x, e.pos.y, e.pos.z = e.pos.x + x * dt, e.pos.y + y * dt, e.pos.z + z * dt end
        if e.kangvel then e.ang.p, e.ang.y, e.ang.r = e.ang.p + e.kangvel.p * dt, e.ang.y + e.kangvel.y * dt, e.ang.r + e.kangvel.r * dt end
      elseif e.isPlayer and e.walk then
        local wk = e.walk
        e.pos.x, e.pos.y, e.pos.z = e.pos.x + wk.x * dt, e.pos.y + wk.y * dt, e.pos.z + wk.z * dt
      end
    end
  end
  reapNpcs()
end

-------------------------------------------------------------------------------- events
local KEY2IN = { W = "FORWARD", S = "BACK", A = "MOVELEFT", D = "MOVERIGHT", SPACE = "JUMP", E = "USE", R = "RELOAD", LSHIFT = "SPEED", LCONTROL = "DUCK", LALT = "WALK" }
local MOUSE2IN = { LEFT = "ATTACK", RIGHT = "ATTACK2", MOUSE1 = "ATTACK", MOUSE2 = "ATTACK2" }

local function plyOf(ev) return R.players[ev.player or 1] or R.owner end
local function clientOf(ply) for _, c in ipairs(R.clients) do if c.ply == ply then return c end end end

local function keyEvent(ev, down)
  local ply = plyOf(ev)
  if ply.left then return end
  local keyName = ev.key and tostring(ev.key):upper()
  local inName = ev["in"] and tostring(ev["in"]):upper()
  local keyCode
  if keyName then
    local mouse = S.ENUMS.MOUSE or {}
    keyCode = S.KEY[keyName] or mouse[keyName] or (keyName:match("^MOUSE") and mouse[keyName:gsub("^MOUSE_?", "")])
    if not keyCode then S.warn("scenario: unknown key '" .. keyName .. "' (use KEY enum names like E, W, SPACE, or MOUSE1)") end
    inName = inName or KEY2IN[keyName] or MOUSE2IN[keyName] or MOUSE2IN[keyName:gsub("^MOUSE_?", "")]
  end
  local inCode = inName and S.IN_KEY[inName]
  local cl = clientOf(ply)
  if keyCode then
    ply.clientKeys[keyCode] = down or nil
    if cl and cl.initialized and (ply.isOwner or ply.hud) then S.runHook(cl, down and "inputpressed" or "inputreleased", keyCode) end
  end
  if inCode then
    ply.keys[inCode] = down or nil
    if down then ply.keysPressedAt[inCode] = R.tick + 1 else ply.keysReleasedAt[inCode] = R.tick + 1 end
    if not ply.locked or not keyCode then
      S.runHook(R.server, down and "keypress" or "keyrelease", S.wrap(ply, R.server), inCode)
      if cl and cl.initialized then S.runHook(cl, down and "keypress" or "keyrelease", S.wrap(ply, cl), inCode) end
    end
  end
end

function S.chat(ply, text, team)
  local srv = R.server
  local r = S.runHook(srv, "playersay", S.wrap(ply, srv), text, team or false)
  local shown = text
  if r == "" then shown = nil elseif type(r) == "string" then shown = r end
  if shown then for _, c in ipairs(R.clients) do if c.initialized then S.runHook(c, "playerchat", S.wrap(ply, c), shown, team or false, false) end end end
end

local function runLua(ev)
  local targets = {}
  local realm = ev.realm or "server"
  if realm == "server" or realm == "shared" then targets[#targets + 1] = R.server end
  if realm == "client" or realm == "shared" then for _, c in ipairs(R.clients) do targets[#targets + 1] = c end end
  if realm == "owner" then targets[#targets + 1] = clientOf(R.owner) end
  for _, inst in ipairs(targets) do
    if inst and inst.initialized then
      local fn, err = S.loadchunk(ev.lua, "@scenario", inst.env)
      if not fn then S.warn("scenario lua event doesn't compile: " .. tostring(err)) else
        R.scenarioLua = true -- the test author's hand, not the chip: entity-provider checks don't apply (S.entAccess)
        local res = { S.call(inst, "scenario.lua", fn) }
        R.scenarioLua = false
        if res[1] and #res > 1 then
          local o = {} for i = 2, #res do o[#o + 1] = tostring(res[i]) end
          R.report.prints[#R.report.prints + 1] = { S.round(R.t, 2), inst.name, "[lua] " .. table.concat(o, "\t") }
        end
      end
    end
  end
end

-- Player leave, in GMod's order: the player_disconnect game event (shared hook PlayerDisconnect) and the server
-- PlayerDisconnected hook run while the player is still valid; then the player's client instance is gone and the entity is
-- invalid (libs_sh/hook.lua: PlayerDisconnected is server-only). Everything the chip cached about the player is now stale.
local function playerLeave(ev)
  local ply = R.players[ev.player or 0]
  if not ply then S.warn("scenario: leave event for player " .. tostring(ev.player) .. " which does not exist") return end
  if ply.isOwner then S.warn("scenario: the chip owner can't leave (the chip would be removed); leave event ignored") return end
  if ply.left then return end
  local cl = clientOf(ply)
  for _, inst in ipairs(R.instances) do
    if inst.initialized and not inst.dead and inst ~= cl then
      S.runHook(inst, "playerdisconnect", ply.steamid, ply.name, S.wrap(ply, inst), "Disconnect by user.", false)
    end
  end
  if not R.server.dead then S.runHook(R.server, "playerdisconnected", S.wrap(ply, R.server)) end
  if cl then cl.dead = true; cl.left = true; cl.deadReason = "player left" end
  ply.left = true
  ply.keys, ply.hud, ply.viewEntity, ply.screenCursor, ply.hudCursor = {}, false, nil, nil, nil
  S.removeRec(ply)
  local lv = R.report.leaves or {}
  R.report.leaves = lv
  lv[#lv + 1] = { t = S.round(R.t, 3), name = ply.name, player = ev.player }
end

local function fireEvent(ev)
  if ev.leave then return playerLeave(ev) end
  do
    local pl = R.players[ev.player or (ev.move and ev.move.player) or 1]
    if pl and pl.left then return end
  end
  local ply = plyOf(ev)
  if ev.key or ev["in"] then
    local down = ev.down ~= false
    keyEvent(ev, down)
    if down and ev.dur then R.pending[#R.pending + 1] = { t = R.t + ev.dur, key = ev.key, ["in"] = ev["in"], player = ev.player, down = false } end
    if down and not ev.dur and ev.hold == nil then R.pending[#R.pending + 1] = { t = R.t + 0.1, key = ev.key, ["in"] = ev["in"], player = ev.player, down = false } end
  end
  if ev.cursor ~= nil then
    if ev.cursor == false or (type(ev.cursor) == "table" and #ev.cursor == 0) then ply.screenCursor = nil; ply.hudCursor = nil
    elseif (ev.surface or "screen") == "hud" then ply.hudCursor = { ev.cursor[1], ev.cursor[2] }
    else ply.screenCursor = { ev.cursor[1], ev.cursor[2] } end
  end
  if ev.press then
    -- aim first (cursor moves, a few frames render with it), then press E, like a real player
    ply.screenCursor = { ev.press[1], ev.press[2] }
    local aim = ev.aim or math.max(3 * R.dtClient, 0.05)
    R.pending[#R.pending + 1] = { t = R.t + aim, pressUse = true, player = ev.player }
    R.pending[#R.pending + 1] = { t = R.t + aim + (ev.dur or 0.1), key = "E", player = ev.player, down = false }
  end
  if ev.use then
    local cl = clientOf(ply)
    S.runHook(R.server, "starfallused", S.wrap(ply, R.server), S.wrap(R.chip, R.server))
    if cl and cl.initialized then S.runHook(cl, "starfallused", S.wrap(ply, cl), S.wrap(R.chip, cl)) end
  end
  if ev.chat then S.chat(ply, tostring(ev.chat), ev.team) end
  if ev.wire then
    for k, v in pairs(ev.wire) do
      local ty = R.wire.inputs[k]
      if not ty then S.warn("scenario wire input '" .. k .. "' isn't declared by wire.adjustInputs") end
      if type(v) == "table" and ty == "VECTOR" then v = vec(v) elseif type(v) == "table" and ty == "ANGLE" then v = ang(v) end
      R.wire.inVals[k] = v
      R.wire.connected[k] = true
      S.runHook(R.server, "input", k, v)
    end
  end
  if ev.move then
    local m = ev.move
    local p = R.players[m.player or ev.player or 1]
    if m.pos then p.pos = vec(m.pos) end
    if m.ang then p.eye = ang(m.ang) end
    if m.vel then p.vel = vec(m.vel); p.walk = vec(m.vel) end
    if m.crouch ~= nil then p.crouch = m.crouch end
  end
  if ev.mouse then local cl = clientOf(ply) if cl then S.runHook(cl, "mousemoved", ev.mouse[1], ev.mouse[2]) end end
  if ev.wheel then local cl = clientOf(ply) if cl then S.runHook(cl, "mousewheeled", ev.wheel) end end
  if ev.hud ~= nil then
    ply.hud = ev.hud and true or false
    local cl = clientOf(ply)
    local name = ev.hud and "hudconnected" or "huddisconnected"
    S.runHook(R.server, name, S.wrap(R.chip, R.server), S.wrap(ply, R.server))
    if cl and cl.initialized then S.runHook(cl, name, S.wrap(R.chip, cl), S.wrap(ply, cl)) end
  end
  if ev.grant ~= nil then local cl = clientOf(ply) if cl then S.grantPermissions(cl, ev.grant) end end
  if ev.lua then runLua(ev) end
  if ev.damage then
    local d = ev.damage
    local target = d.target == "chip" and R.chip or (d.target and R.ents[d.target]) or R.chip
    S.runHook(R.server, "entitytakedamage", S.wrap(target, R.server), S.wrap(ply, R.server), S.wrap(ply, R.server), d.amount or 10, 0, S.wpos(target), V(0, 0, 0))
  end
  if ev.remove then R.removeAt = R.t end
end

-------------------------------------------------------------------------------- probes
local function harvest(inst)
  local L, seen = {}, {}
  if not inst then return L end
  local function scan(fn, depth)
    if seen[fn] or depth > 2 then return end
    seen[fn] = true
    local i = 1
    while true do
      local name, val = debug.getupvalue(fn, i)
      if not name then break end
      if L[name] == nil and name ~= "_ENV" then L[name] = val end
      if type(val) == "function" then scan(val, depth + 1) end
      i = i + 1
    end
  end
  for _, h in pairs(inst.hooks) do for _, e in ipairs(h.list) do scan(e[2], 0) end end
  for _, tm in ipairs(inst.timers) do if not tm.removed then scan(tm.fn, 0) end end
  for _, f in pairs(inst.netRecv) do scan(f, 0) end
  for k, v in pairs(inst.env) do if type(v) == "function" and not S.buildProto(inst.isServer).globals[k] then scan(v, 0) end end
  return L
end
S.harvest = harvest

local function entState(e)
  local p, a = S.wpos(e)
  return { id = e.id, class = e.class, model = e.model, pos = V(p.x, p.y, p.z), ang = A(a.p, a.y, a.r), scale = V(e.scale.x, e.scale.y, e.scale.z),
    color = C(e.color.r, e.color.g, e.color.b, e.color.a), visible = not e.nodraw and e.color.a > 0, vel = V(e.vel.x, e.vel.y, e.vel.z),
    parent = e.parent and e.parent.id or nil, material = e.material, anim = e.anim, valid = e.valid }
end

local function series(t) return t or {} end
local probeLib = {
  mean = function(t) local s = 0 for _, v in ipairs(t) do s = s + v end return #t > 0 and s / #t or 0 end,
  maxv = function(t) local m = -math.huge for _, v in ipairs(t) do if v > m then m = v end end return m end,
  minv = function(t) local m = math.huge for _, v in ipairs(t) do if v < m then m = v end end return m end,
  last = function(t) return t[#t] end,
  std = function(t) local n = #t if n == 0 then return 0 end local s = 0 for _, v in ipairs(t) do s = s + v end local m = s / n local q = 0 for _, v in ipairs(t) do q = q + (v - m) ^ 2 end return sqrt(q / n) end,
  near = function(a, b, tol) tol = tol or 1e-3 if type(a) == "number" then return abs(a - b) <= tol end return (a - b):getLength() <= tol end,
  dist = function(a, b) return (a - b):getLength() end,
  clamp = function(v, a, b) return min(max(v, a), b) end,
}

local function probeEnv()
  local srv = R.server
  local owner = nil
  for _, c in ipairs(R.clients) do if c.ply == R.owner then owner = c end end
  local holos, holosCL, ents = {}, {}, {}
  for _, e in ipairs(R.entList) do
    if e.valid and not e.isPlayer then
      local st = entState(e)
      if e.isHolo then if e.ownerInst == srv then holos[#holos + 1] = st else holosCL[#holosCL + 1] = st end end
      ents[#ents + 1] = st
    end
  end
  local lastTexts = {}
  for i = #R.report.frames, 1, -1 do
    local f = R.report.frames[i]
    if f.inst == (owner and owner.name) then
      for _, s in pairs(f.surfaces) do for _, op in ipairs(s.ops) do if op.o == "text" then lastTexts[#lastTexts + 1] = op.text end end end
      break
    end
  end
  local prints = R.allPrints or {}
  local cpuMax = 0
  for _, inst in ipairs(R.instances) do cpuMax = max(cpuMax, inst.cpuPeak / inst.quota * 100) end
  local unsimN = 0 for _ in pairs(R.report.unsimulated) do unsimN = unsimN + 1 end
  local env = {
    t = R.t, duration = R.cfg.duration, holos = holos, holos_cl = holosCL, ents = ents,
    holo = function(i) return holos[i] end, players = {}, left = {}, npcs = {}, kills = R.kills or 0,
    L = harvest(srv), CL = harvest(owner), G = srv and srv.env or {}, CG = owner and owner.env or {},
    wire = R.wire.outVals, wire_in = R.wire.inVals, wirehist = R.wire.hist,
    prints = prints, printed = function(s) for _, p in ipairs(prints) do if p:find(s, 1, true) then return true end end return false end,
    texts = lastTexts, drawn = function(s) for _, p in ipairs(lastTexts) do if p:find(s, 1, true) then return true end end return false end,
    errors = #R.report.errors, warnings = #R.report.warnings, cpu = cpuMax, net = R.netBytes or 0, unsim = unsimN,
    track = R.trackData, Vector = V, Angle = A, Color = C, math = math, string = string, table = table, pairs = pairs, ipairs = ipairs,
    tostring = tostring, tonumber = tonumber, type = type, abs = abs, min = min, max = max, sqrt = sqrt,
    chip = entState(R.chip),
    files = (R.owner and S.fsOf and S.fsOf(R.owner).f) or {},
  }
  for _, p in ipairs(R.players) do
    if p.left then env.left[#env.left + 1] = p.name
    else env.players[#env.players + 1] = { name = p.name, pos = S.wpos(p), eye = p.eye, hud = p.hud, view = p.viewEntity and p.viewEntity.id } end
  end
  for _, n in ipairs(R.entList) do
    if n.npc then
      local alive = n.valid and not n.dying and (n.health or 0) > 0
      env.npcs[#env.npcs + 1] = { id = n.id, class = n.class, pos = V(n.pos.x, n.pos.y, n.pos.z), health = n.health or 0, alive = alive,
        vel = V(n.vel.x, n.vel.y, n.vel.z), hits = n.hits or 0, damage = n.damageTaken or 0 }
    end
  end
  for k, v in pairs(probeLib) do env[k] = v end
  return env
end
S.probeEnv = probeEnv

local exprCache = {}
local function evalExpr(src, env)
  local fn = exprCache[src]
  if fn == nil then
    local code = src:find("return", 1, true) and src or ("return " .. src)
    local f, err = S.loadchunk(code, "=expr", {})
    if not f then exprCache[src] = false; return nil, "compile: " .. tostring(err) end
    exprCache[src] = f; fn = f
  end
  if not fn then return nil, "compile error" end
  if setfenv then setfenv(fn, env) else
    -- Lua 5.2+: rebind _ENV upvalue
    debug.upvaluejoin(fn, 1, function() return env end, 1)
  end
  local ok, r = pcall(fn)
  if not ok then return nil, tostring(r) end
  return r
end
S.evalExpr = evalExpr

local function trackSample()
  local tr = R.cfg.track
  if not tr then return end
  local env = probeEnv()
  R.trackData.t[#R.trackData.t + 1] = S.round(R.t, 3)
  for name, expr in pairs(tr) do
    local v, err = evalExpr(expr, env)
    if err and not R.trackErr then R.trackErr = true; S.warn("track '" .. name .. "': " .. err) end
    local s = R.trackData[name]
    s[#s + 1] = (type(v) == "number" or type(v) == "boolean") and v or (v ~= nil and tostring(v) or false)
  end
end

local function checkExpect(env)
  local ex = R.cfg.expect
  if not ex then return nil end
  local fails = {}
  local function f(msg) fails[#fails + 1] = msg end
  local nerr = #R.report.errors
  if nerr > (ex.max_errors or 0) then f(fmt("errors %d > max_errors %d", nerr, ex.max_errors or 0)) end
  if ex.max_warnings and #R.report.warnings > ex.max_warnings then f(fmt("warnings %d > %d", #R.report.warnings, ex.max_warnings)) end
  if ex.max_cpu_pct and env.cpu > ex.max_cpu_pct then f(fmt("cpu peak %.1f%% > %s%%", env.cpu, ex.max_cpu_pct)) end
  if ex.max_net_bytes and env.net > ex.max_net_bytes then f(fmt("net %d bytes > %d", env.net, ex.max_net_bytes)) end
  local function list(v) if type(v) == "string" then return { v } end return v or {} end
  for _, s in ipairs(list(ex.print_contains)) do if not env.printed(s) then f("no print containing '" .. s .. "'") end end
  for _, s in ipairs(list(ex.print_absent)) do if env.printed(s) then f("printed '" .. s .. "' (should not)") end end
  for _, s in ipairs(list(ex.drawn_contains)) do if not env.drawn(s) then f("last frame has no text containing '" .. s .. "'") end end
  if ex.no_layout and R.report.layout and #R.report.layout > 0 then f(#R.report.layout .. " layout issue(s)") end
  if ex.holograms and #env.holos ~= ex.holograms then f(fmt("%d server holograms, expected %d", #env.holos, ex.holograms)) end
  for k, want in pairs(ex.wire or {}) do
    local got = env.wire[k]
    if type(want) == "table" then
      if type(got) ~= "number" or got < want[1] or got > want[2] then f(fmt("wire %s = %s, expected in [%s, %s]", k, tostring(got), tostring(want[1]), tostring(want[2]))) end
    elseif got ~= want and not (type(got) == "number" and type(want) == "number" and abs(got - want) < 1e-6) then f(fmt("wire %s = %s, expected %s", k, tostring(got), tostring(want))) end
  end
  for _, a in ipairs(ex.asserts or {}) do
    local v, err = evalExpr(a, env)
    if err then f("assert error: " .. a .. " -> " .. err) elseif not v then f("assert failed: " .. a) end
  end
  return { pass = #fails == 0, fails = fails }
end

-------------------------------------------------------------------------------- execute
local function startClient(inst)
  if inst.dead then return end
  local entry = R.clientMain or R.entry
  local ok = true
  local fn, realm = nil, nil
  local okc, err = pcall(function() fn, realm = S.runFile(inst, entry) end)
  if not okc then S.instanceError(inst, "main", err) return end
  if fn then S.call(inst, "main", fn) end
  if inst.dead then return end
  inst.initialized = true
  if inst.ply.hud then
    S.runHook(inst, "hudconnected", S.wrap(R.chip, inst), S.wrap(inst.ply, inst))
    S.runHook(R.server, "hudconnected", S.wrap(R.chip, R.server), S.wrap(inst.ply, R.server))
  end
  R.pending[#R.pending + 1] = { t = R.t + (R.cfg.latency or 0.03), clientinit = inst }
end

function S.execute(job, variant)
  local wall0 = clock()
  R = S.newRun(job, variant)
  local cfg = R.cfg
  R.apiCommit = S.apiCommit
  R.wire = { inputs = {}, outputs = {}, inVals = {}, outVals = {}, hist = {}, connected = {} }
  R.propBurst = { v = 4, t = 0 }
  R.pending = {}
  R.trackData = { t = {} }
  for name in pairs(cfg.track or {}) do R.trackData[name] = {} end
  R.dtServer = 1 / (cfg.tickrate or 66.6667)
  R.dtClient = 1 / (cfg.fps or 60)
  R.tick = 0
  setupWorld()
  collectIncludes()

  -- instances
  R.server = S.newInstance(true, nil, "server")
  R.instances[1] = R.server
  for i, ply in ipairs(R.players) do
    if not R.ownerOnly or ply.isOwner then
      local c = S.newInstance(false, ply, "client:" .. ply.name)
      R.clients[#R.clients + 1] = c
      R.instances[#R.instances + 1] = c
      c.joinAt = (cfg.join or 0.05) * i
    end
  end
  R.owner.hud = cfg.hud ~= false
  R.screenOn = cfg.screen ~= false

  -- server main
  local okc, err = pcall(function()
    local fn = S.runFile(R.server, R.entry)
    if fn then S.call(R.server, "main", fn) end
  end)
  if not okc then S.instanceError(R.server, "main", err) end
  R.server.initialized = true

  -- events
  local events = {}
  for _, e in ipairs(cfg.events or {}) do events[#events + 1] = e end
  table.sort(events, function(a, b) return (a.t or 0) < (b.t or 0) end)
  local evi = 1
  local caps = {}
  local capCfg = cfg.capture
  if capCfg == false then
    -- still record the final frame when expect/score/probes read drawn text (not rasterized)
    local blob = S.J.encode({ cfg.expect or 0, cfg.score or 0, cfg.probes or 0, cfg.track or 0 })
    if blob:find("drawn") or blob:find("texts") then capCfg = { times = { cfg.duration or 5 } } end
  end
  if capCfg ~= false then
    local times = (type(capCfg) == "table" and capCfg.times) or { cfg.duration or 5 }
    for _, t in ipairs(times) do caps[#caps + 1] = t end
    table.sort(caps)
  end
  local capi = 1
  local capAll = type(capCfg) == "table" and capCfg.all_clients
  local trackDt = cfg.track_every or 0.1
  local nextTrack = 0

  local dur = cfg.duration or 5
  S.flushRemovals() -- the chip's main chunk ran inside a game tick: its removals finish before the next one
  local nextS, nextC = R.dtServer, R.dtClient
  local joinPending = true
  local wallLimit = cfg.run_wall_limit or 20
  while true do
    local tn = min(nextS, nextC)
    if evi <= #events and (events[evi].t or 0) < tn then tn = max(R.t, events[evi].t or 0) end
    if tn > dur + 1e-9 then break end
    R.t = tn
    -- client joins
    if joinPending then
      joinPending = false
      for _, c in ipairs(R.clients) do
        if not c.started then
          if R.t >= c.joinAt then c.started = true; startClient(c) else joinPending = true end
        end
      end
    end
    -- pending internal events (key releases, clientinitialized)
    if #R.pending > 0 then
      local keep = {}
      for _, p in ipairs(R.pending) do
        if p.t <= R.t + 1e-9 then
          if p.run then p.run()
          elseif p.clientinit then
            if not p.clientinit.dead then S.runHook(R.server, "clientinitialized", S.wrap(p.clientinit.ply, R.server)) end
          elseif p.pressUse and plyOf(p).left then
          elseif p.pressUse then
            local ply = plyOf(p)
            keyEvent({ key = "E", player = p.player }, true)
            local cl = clientOf(ply)
            local used = R.screen or R.chip
            S.runHook(R.server, "starfallused", S.wrap(ply, R.server), S.wrap(used, R.server))
            if cl and cl.initialized then S.runHook(cl, "starfallused", S.wrap(ply, cl), S.wrap(used, cl)) end
          else keyEvent(p, p.down == true) end
        else keep[#keep + 1] = p end
      end
      R.pending = keep
    end
    while evi <= #events and (events[evi].t or 0) <= R.t + 1e-9 do fireEvent(events[evi]); evi = evi + 1 end
    if R.removeAt then break end
    if abs(nextS - R.t) < 1e-9 then
      R.tick = R.tick + 1
      S.deliverNet()
      local srv = R.server
      if not srv.dead then
        S.runTimers(srv)
        S.runHook(srv, "think")
        S.runHook(srv, "tick")
      end
      physStep(R.dtServer)
      S.flushRemovals()
      cpuTickEndPublic(srv)
      if cfg.track and R.t + 1e-9 >= nextTrack then trackSample(); nextTrack = nextTrack + trackDt end
      nextS = nextS + R.dtServer
    end
    if abs(nextC - R.t) < 1e-9 then
      S.deliverNet()
      local capture = capi <= #caps and R.t + 1e-9 >= caps[capi] - R.dtClient * 0.5
      for _, c in ipairs(R.clients) do
        if c.initialized and not c.dead then
          S.runTimers(c)
          S.runHook(c, "think")
          S.renderFrame(c, capture and (capAll or c.ply == R.owner))
        end
        cpuTickEndPublic(c)
      end
      S.flushRemovals()
      if capture then
        R.report.worldFrames = R.report.worldFrames or {}
        R.report.worldFrames[#R.report.worldFrames + 1] = S.worldSnapshot()
        capi = capi + 1
      end
      nextC = nextC + R.dtClient
    end
    if clock() - wall0 > wallLimit then S.warn("run stopped early: wall-clock limit " .. wallLimit .. "s reached at t=" .. S.round(R.t, 2)) break end
  end
  S.flushRemovals()
  if cfg.fuzz then
    -- chip-made holograms / entities before the final removed hooks (sfsim fuzz growth oracle)
    local nh, ne = 0, 0
    for _, e in ipairs(R.entList) do
      if e.valid and not e.isPlayer and e.ownerInst then if e.isHolo then nh = nh + 1 else ne = ne + 1 end end
    end
    R.fuzzCounts = { holos = nh, ents = ne }
  end
  -- removal
  for _, inst in ipairs(R.instances) do if inst.initialized and not inst.dead then S.runHook(inst, "removed") end end

  local rep = S.finishReport()
  if S.rulesReport then S.rulesReport(rep) end
  local env = probeEnv()
  rep.world = S.worldSnapshot()
  rep.wire = { outputs = R.wire.outVals, inputs = R.wire.inVals, hist = R.wire.hist }
  if cfg.probes then
    rep.probes = {}
    for name, expr in pairs(cfg.probes) do
      local v, err = evalExpr(expr, env)
      if err then rep.probes[name] = "ERR: " .. err else rep.probes[name] = v end
    end
  end
  if cfg.score then
    local v, err = evalExpr(cfg.score, env)
    if err then rep.score_error = err
    elseif type(v) == "boolean" then rep.score = v and 1 or 0
    elseif type(v) == "number" and v == v then rep.score = v end
  end
  rep.expect = checkExpect(env)
  if cfg.track then rep.track = R.trackData end
  rep.stats = { ticks = R.tick, wall_ms = S.round((clock() - wall0) * 1000, 2), lua = S.LUA, entities = #R.entList, chip = R.chipName, realm = R.entryRealm, holograms = #env.holos, holograms_cl = #env.holos_cl }
  rep.included = R.includeList
  rep.fuzz_counts = R.fuzzCounts
  if R.cov then
    -- line coverage: path -> "line:hits,line:hits,..."
    local C = S.covState()
    local byBase, parts = {}, {}
    for p, b in pairs(C.idx) do byBase[b] = p end
    for k in pairs(R.covHits) do
      local b = math.floor(k / 1000000) * 1000000
      local p = byBase[b]
      if p then local t = parts[p] or {} parts[p] = t t[#t + 1] = (k - b) .. ":1" end
    end
    for src, t in pairs(R.cov) do
      local p = src:sub(5)
      local o = parts[p] or {} parts[p] = o
      for l, n in pairs(t) do o[#o + 1] = l .. ":" .. n end
    end
    local c = {}
    for p, t in pairs(parts) do c[p] = table.concat(t, ",") end
    rep.cov = c
    if cfg.cov_totals then
      local tot = {}
      for _, p in ipairs(R.includeList) do
        local lines = C.lines[p]
        if not lines and C.hookSrc["@SF:" .. p] then lines = S.covLines(p) end
        if lines then tot[p] = table.concat(lines, ",") end
      end
      rep.cov_totals = tot
    end
  end
  return rep
end


function S.worldSnapshot()
  local out = { t = S.round(R.t, 3), ents = {} }
  for _, e in ipairs(R.entList) do
    if e.valid and e ~= R.screen then
      local p, a = S.wpos(e)
      local x1, y1, z1, x2, y2, z2 = S.obb(e)
      out.ents[#out.ents + 1] = { id = e.id, k = e.isPlayer and "player" or (e.isHolo and (e.ownerInst and e.ownerInst.isServer and "holo" or "holo_cl") or (e.class == "starfall_processor" and "chip" or "prop")),
        model = e.model, p = { S.round(p.x, 2), S.round(p.y, 2), S.round(p.z, 2) }, a = { S.round(a.p, 2), S.round(a.y, 2), S.round(a.r, 2) },
        b = { x1, y1, z1, x2, y2, z2 }, c = { floor(e.color.r), floor(e.color.g), floor(e.color.b), floor(e.color.a) }, nd = e.nodraw or nil, mat = e.material ~= "" and e.material or nil,
        name = e.name, anim = e.anim }
    end
  end
  local cam
  for _, c in ipairs(R.clients) do if c.ply == R.owner and c.camera then cam = c.camera end end
  if cam then out.camera = { origin = cam.origin, angles = cam.angles, fov = cam.fov } end
  local ow = R.owner
  out.eye = { pos = S.eyePos(ow), ang = ow.eye, fov = S.defaultFov() }
  if ow.viewEntity and ow.viewEntity.valid then local p, a = S.wpos(ow.viewEntity) out.viewent = { pos = p, ang = a } end
  out.world = R.cfg.world
  return out
end
end
