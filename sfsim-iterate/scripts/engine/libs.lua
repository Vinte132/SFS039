-- sfsim library implementations (everything except render). Anything in the SF API not implemented
-- here still exists as a typed stub that records itself under UNSIMULATED.
return function(S)
local rawerror = error
local error = S.sfError -- library errors are SF error objects (SF.Throw)
local T, J, API = S.T, S.J, S.API
local V, A, C = T.newV, T.newA, T.newC
local isV, isA = T.isV, T.isA
local fmt, type, pairs, ipairs, tostring, select, setmetatable, getmetatable = string.format, type, pairs, ipairs, tostring, select, setmetatable, getmetatable
local unpack = unpack or table.unpack
local sqrt, abs, floor, min, max, huge = math.sqrt, math.abs, math.floor, math.min, math.max, math.huge
local impl, implType = S.impl, S.implType
local function lib(n) impl[n] = impl[n] or {} return impl[n] end
local function typ(n) implType[n] = implType[n] or {} return implType[n] end
local R -- current run (refreshed in onRunStart)

local function sferr(msg, lvl) error(msg, (lvl or 1) + 1) end
-- SF.CheckLuaType / ThrowTypeError: "Type mismatch (Expected string, got number) in function writeString"
-- (function name as called: the last part of f)
local TNAME = { boolean = "boolean", number = "number", string = "string", table = "table", ["function"] = "function", ["nil"] = "nil" }
local function tmis(expected, v, f) return fmt("Type mismatch (Expected %s, got %s) in function %s", TNAME[expected] or expected, T.typeName(v), (tostring(f or "?"):match("([%w_]+)$")) or "?") end
S.typeMismatch = tmis
local function ck(v, t, n, f)
  if type(v) ~= t then error(tmis(t, v, f), 3) end
  return v
end
local function ckV(v, n, f) if not isV(v) then error(tmis("Vector", v, f), 3) end return v end
local function ckA(v, n, f) if not isA(v) then error(tmis("Angle", v, f), 3) end return v end

-------------------------------------------------------------------------------- GMod constant values for enums
local GM = {
  TEXT_ALIGN_LEFT = 0, TEXT_ALIGN_CENTER = 1, TEXT_ALIGN_RIGHT = 2, TEXT_ALIGN_TOP = 3, TEXT_ALIGN_BOTTOM = 4,
  IN_ATTACK = 1, IN_JUMP = 2, IN_DUCK = 4, IN_FORWARD = 8, IN_BACK = 16, IN_USE = 32, IN_CANCEL = 64, IN_LEFT = 128,
  IN_RIGHT = 256, IN_MOVELEFT = 512, IN_MOVERIGHT = 1024, IN_ATTACK2 = 2048, IN_RUN = 4096, IN_RELOAD = 8192,
  IN_ALT1 = 16384, IN_ALT2 = 32768, IN_SCORE = 65536, IN_SPEED = 131072, IN_WALK = 262144, IN_ZOOM = 524288,
  IN_WEAPON1 = 1048576, IN_WEAPON2 = 2097152, IN_BULLRUSH = 4194304, IN_GRENADE1 = 8388608, IN_GRENADE2 = 16777216, IN_ATTACK3 = 33554432,
  MASK_ALL = 4294967295, MASK_SOLID = 33570827, MASK_PLAYERSOLID = 33636363, MASK_NPCSOLID = 33701899, MASK_WATER = 16432,
  MASK_OPAQUE = 16513, MASK_SHOT = 1174421507, MASK_VISIBLE = 24705, MASK_SOLID_BRUSHONLY = 16395, MASK_BLOCKLOS = 16449,
  MOVETYPE_NONE = 0, MOVETYPE_ISOMETRIC = 1, MOVETYPE_WALK = 2, MOVETYPE_STEP = 3, MOVETYPE_FLY = 4, MOVETYPE_FLYGRAVITY = 5,
  MOVETYPE_VPHYSICS = 6, MOVETYPE_PUSH = 7, MOVETYPE_NOCLIP = 8, MOVETYPE_LADDER = 9, MOVETYPE_OBSERVER = 10, MOVETYPE_CUSTOM = 11,
  RENDERMODE_NORMAL = 0, RENDERMODE_TRANSCOLOR = 1, RENDERMODE_TRANSTEXTURE = 2, RENDERMODE_GLOW = 3, RENDERMODE_TRANSALPHA = 4,
  RENDERMODE_TRANSADD = 5, RENDERMODE_ENVIROMENTAL = 6, RENDERMODE_TRANSADDFRAMEBLEND = 7, RENDERMODE_TRANSALPHADD = 8, RENDERMODE_WORLDGLOW = 9, RENDERMODE_NONE = 10,
  COLLISION_GROUP_NONE = 0, COLLISION_GROUP_DEBRIS = 1, COLLISION_GROUP_WORLD = 20, COLLISION_GROUP_PLAYER = 5, COLLISION_GROUP_WEAPON = 11,
  SOLID_NONE = 0, SOLID_BSP = 1, SOLID_BBOX = 2, SOLID_OBB = 3, SOLID_VPHYSICS = 6,
  kRenderFxNone = 0, kRenderFxPulseSlow = 1, kRenderFxPulseFast = 2, kRenderFxPulseSlowWide = 3, kRenderFxPulseFastWide = 4,
  kRenderFxFadeSlow = 5, kRenderFxFadeFast = 6, kRenderFxSolidSlow = 7, kRenderFxSolidFast = 8, kRenderFxStrobeSlow = 9,
  kRenderFxStrobeFast = 10, kRenderFxStrobeFaster = 11, kRenderFxFlickerSlow = 12, kRenderFxFlickerFast = 13,
  kRenderFxNoDissipation = 14, kRenderFxDistort = 15, kRenderFxHologram = 16, kRenderFxExplode = 17, kRenderFxGlowShell = 18,
  kRenderFxClampMinScale = 19, kRenderFxEnvRain = 20, kRenderFxEnvSnow = 21, kRenderFxSpotlight = 22, kRenderFxRagdoll = 23,
  kRenderFxPulseFastWider = 24,
}
local hashcache = {}
local function constval(name)
  if GM[name] then return GM[name] end
  if hashcache[name] then return hashcache[name] end
  local h = 5381
  for i = 1, #name do h = (h * 33 + name:byte(i)) % 1000003 end
  hashcache[name] = 1000000 + h
  return hashcache[name]
end
for en, vals in pairs(API.enums) do
  local t = {}
  for k, v in pairs(vals) do
    local alt = type(v) == "string" and v:match("^[%u_][%u%d_]* or (%-?[%dxa-fA-F%.]+)$")   -- "STENCIL_ALWAYS or 8"
    if alt and tonumber(alt) then t[k] = tonumber(alt)
    elseif type(v) == "string" and (v:match("^[%u_][%u%d_]*$") or GM[v]) then t[k] = constval(v) else t[k] = v end
    local n = tonumber(k); if n then t[n] = t[k]; t[k] = nil end
  end
  S.ENUMS[en] = t
end
local KEY = S.ENUMS.KEY or {}
local IN_KEY = S.ENUMS.IN_KEY or {}

-------------------------------------------------------------------------------- entities
local W2R = setmetatable({}, { __mode = "k" }) -- wrapper -> record
S.W2R = W2R
local entMeta = {}  -- [type..realm] = metatable

local MODELS = {
  ["models/holograms/cube.mdl"] = { -6, -6, -6, 6, 6, 6 },
  ["models/holograms/plane.mdl"] = { -6, -6, -0.1, 6, 6, 0.1 },
}
local function modelBounds(model)
  model = (model or ""):lower()
  local over = R and R.cfg.models and R.cfg.models[model]
  if over then
    if over.mins then return { over.mins[1], over.mins[2], over.mins[3], over.maxs[1], over.maxs[2], over.maxs[3] } end
    return { -over[1] / 2, -over[2] / 2, -over[3] / 2, over[1] / 2, over[2] / 2, over[3] / 2 }
  end
  if MODELS[model] then return MODELS[model] end
  local gb = S.GD.bounds(model)
  if gb then return gb end
  local a, b, c = model:match("hunter/blocks/cube(%d+)x(%d+)x(%d+)")
  local u = 47.45
  if a then
    local function f(s) local n = tonumber(s) if #s > 1 and s:sub(1, 1) == "0" then n = n / (10 ^ (#s - 1)) end return n * u end
    local x, y, z = f(a), f(b), f(c)
    return { -x / 2, -y / 2, -z / 2, x / 2, y / 2, z / 2 }
  end
  a, b = model:match("hunter/plates/plate(%d+)x(%d+)")
  if a then
    local function f(s) local n = tonumber(s) if #s > 1 and s:sub(1, 1) == "0" then n = n / (10 ^ (#s - 1)) end return n * u end
    local x, y = f(a), f(b)
    return { -x / 2, -y / 2, -1.5, x / 2, y / 2, 1.5 }
  end
  if model:find("models/player") or model:find("gman") or model:find("humans/") or model:find("kleiner") or model:find("alyx")
    or model:find("barney") or model:find("breen") or model:find("eli%.") or model:find("mossman") or model:find("police") or model:find("combine_s") then
    return { -16, -16, 0, 16, 16, 72 }
  end
  if model:find("oildrum") or model:find("barrel") then return { -14, -14, 0, 14, 14, 45 } end
  if model:find("crate") then return { -20, -20, -20, 20, 20, 20 } end
  if model:find("holograms/") then return { -6, -6, -6, 6, 6, 6 } end
  return { -12, -12, -12, 12, 12, 12 }
end
S.modelBounds = modelBounds

local function newRec(class, model, pos, ang, realmInst)
  local id = R.nextEnt; R.nextEnt = id + 1
  local rec = {
    id = id, class = class, model = model or "", pos = pos and V(pos.x, pos.y, pos.z) or V(0, 0, 0), ang = ang and A(ang.p, ang.y, ang.r) or A(0, 0, 0),
    scale = V(1, 1, 1), color = C(255, 255, 255, 255), material = "", valid = true, children = {}, vel = V(0, 0, 0), angvel = V(0, 0, 0),
    props = {}, created = R.t, localTo = realmInst, -- localTo = client instance for client-only entities
  }
  rec.bounds = modelBounds(rec.model)
  R.ents[id] = rec
  R.entList[#R.entList + 1] = rec
  return rec
end
S.newRec = newRec

-- world transform with parenting
local function wpos(e)
  local p = e.parent
  if not p or not p.valid then return e.pos, e.ang end
  local pp, pa = wpos(p)
  return T.localToWorld(e.pos, e.ang, pp, pa)
end
S.wpos = wpos
local function setWorld(e, pos, ang)
  local p = e.parent
  if p and p.valid then
    local pp, pa = wpos(p)
    local cp, ca = wpos(e)
    local lp, la = T.worldToLocal(pos or cp, ang or ca, pp, pa)
    e.pos, e.ang = lp, la
  else
    if pos then e.pos = V(pos.x, pos.y, pos.z) end
    if ang then e.ang = A(ang.p, ang.y, ang.r) end
  end
end
S.setWorld = setWorld

local function typeOf(rec)
  if rec.isPlayer then return "Player" elseif rec.isHolo then return "Hologram" elseif rec.isVehicle then return "Vehicle"
  elseif rec.npc and API.types.Npc then return "Npc" end
  return "Entity"
end

function S.wrap(rec, inst)
  inst = inst or S.cur
  if not rec then return S.NULL_ENTITY() end
  local w = inst.wrap[rec]
  if w then return w end
  local ty = typeOf(rec)
  local key = ty .. (inst.isServer and ":sv" or ":cl")
  local mt = entMeta[key]
  if not mt then
    local meth = S.methodsFor(ty, inst.isServer)
    mt = { __index = meth, __metatable = ty, __tostring = function(s) local r = W2R[s] return (r and r.valid) and fmt("%s [%d][%s]", ty, r.id, r.class) or "[NULL Entity]" end,
      __concat = function(a, b) return tostring(a) .. tostring(b) end }
    entMeta[key] = mt
  end
  w = setmetatable({}, mt)
  W2R[w] = rec
  inst.wrap[rec] = w
  return w
end
local NULLREC = { id = -1, valid = false, class = "", model = "", props = {}, children = {}, pos = V(0, 0, 0), ang = A(0, 0, 0), bounds = { 0, 0, 0, 0, 0, 0 } }
function S.NULL_ENTITY()
  local inst = S.cur
  if not inst then return nil end
  return S.wrap(NULLREC, inst)
end

local function getent(w, fname)
  local e = W2R[w]
  if not e then error(fmt("bad argument #1 to '%s' (Entity expected, got %s)", fname or "?", T.typeName(w)), 3) end
  if not e.valid and not e.isWorld then
    -- instance.lua CleanupWrappedEnt: once an entity is removed its wrapper is dropped from sf2sensitive, so every
    -- unwrap throws "Object no longer valid" (SF.Throw level 3 = the chip's calling line). A NULL entity (wrapped
    -- while already invalid) keeps its own, different failure.
    if e == NULLREC then error("Entity is not valid.", 3) end
    local where = S.chipWhere(3)
    error((where and (where .. ": ") or "") .. "Object no longer valid", 0)
  end
  return e
end
S.getent = getent
local function unwrapEnt(w) return W2R[w] end
S.unwrapEnt = unwrapEnt

local function visible(rec, inst)
  if not rec.valid then return false end
  if rec.localTo and rec.localTo ~= inst then return false end
  return true
end

-- GMod removes entities at the end of the frame: a removed entity stays valid (isValid true, methods work)
-- for the rest of the tick, while SF frees its hologram count at once (measured on the local server).
local function removeRec(rec, now)
  if not rec.valid or (rec.pendingRemove and not now) then
    if now and rec.pendingRemove and rec.valid then rec.valid = false rec.removedAt = R.t end
    return
  end
  if not rec.pendingRemove then
    rec.pendingRemove = true
    for _, c in ipairs(rec.children) do if c.valid and (c.isHolo or c.parentRemoveCascade) then removeRec(c, now) end end
    if rec.ownerInst then
      if rec.isHolo then rec.ownerInst.holoCount = rec.ownerInst.holoCount - 1 end
    end
  end
  if now or R.cfg.deferred_remove == false then
    rec.valid = false
    rec.removedAt = R.t
  else
    local q = R.removeQ
    if not q then q = {} R.removeQ = q end
    q[#q + 1] = rec
  end
end
S.removeRec = removeRec
function S.flushRemovals()
  local q = R.removeQ
  if not q then return end
  R.removeQ = nil
  for _, rec in ipairs(q) do if rec.valid then rec.valid = false rec.removedAt = R.t end end
end

-------------------------------------------------------------------------------- Entity methods
local E = typ("Entity")
local function wposOf(self, f) local e = getent(self, f) return wpos(e) end
function E.isValid(self) local e = W2R[self] return e ~= nil and e.valid == true end
function E.getPos(self) local p = wposOf(self, "getPos") return V(p.x, p.y, p.z) end
function E.getAngles(self) local _, a = wposOf(self, "getAngles") return A(a.p, a.y, a.r) end
function E.getLocalPos(self) local e = getent(self) return V(e.pos.x, e.pos.y, e.pos.z) end
function E.getLocalAngles(self) local e = getent(self) return A(e.ang.p, e.ang.y, e.ang.r) end
function E.setPos(self, v) local e = getent(self, "setPos"); ckV(v, 1, "setPos"); setWorld(e, v, nil); e.moved = R.t end
function E.setAngles(self, a) local e = getent(self, "setAngles"); ckA(a, 1, "setAngles"); setWorld(e, nil, a) end
function E.setLocalPos(self, v) local e = getent(self); ckV(v, 1, "setLocalPos"); e.pos = V(v.x, v.y, v.z) end
function E.setLocalAngles(self, a) local e = getent(self); ckA(a, 1, "setLocalAngles"); e.ang = A(a.p, a.y, a.r) end
function E.getForward(self) local _, a = wposOf(self) return a:getForward() end
function E.getRight(self) local _, a = wposOf(self) return a:getRight() end
function E.getUp(self) local _, a = wposOf(self) return a:getUp() end
function E.getQuaternion(self) local _, a = wposOf(self) return a:getQuaternion() end
function E.localToWorld(self, v) local p, a = wposOf(self) local x, y, z = T.mvec3(T.a2m(a), v.x, v.y, v.z) return V(p.x + x, p.y + y, p.z + z) end
function E.worldToLocal(self, v) local p, a = wposOf(self) local x, y, z = T.mvec3(T.mT(T.a2m(a)), v.x - p.x, v.y - p.y, v.z - p.z) return V(x, y, z) end
function E.localToWorldVector(self, v) local _, a = wposOf(self) local x, y, z = T.mvec3(T.a2m(a), v.x, v.y, v.z) return V(x, y, z) end
function E.worldToLocalVector(self, v) local _, a = wposOf(self) local x, y, z = T.mvec3(T.mT(T.a2m(a)), v.x, v.y, v.z) return V(x, y, z) end
function E.localToWorldAngles(self, la) local _, a = wposOf(self) return T.m2a(T.mmul3(T.a2m(a), T.a2m(la))) end
function E.worldToLocalAngles(self, wa) local _, a = wposOf(self) return T.m2a(T.mmul3(T.mT(T.a2m(a)), T.a2m(wa))) end
function E.getColor(self) local c = getent(self).color return C(c.r, c.g, c.b, c.a) end
function E.setColor(self, c) local e = getent(self, "setColor") if getmetatable(c) ~= "Color" then error("bad argument #1 to 'setColor' (Color expected, got " .. T.typeName(c) .. ")", 2) end e.color = C(c.r, c.g, c.b, c.a) end
function E.getMaterial(self) return getent(self).material end
function E.setMaterial(self, m) getent(self).material = tostring(m or "") S.GD.check("material", getent(self).material) end
function E.getModel(self) return getent(self).model end
function E.getClass(self) return getent(self).class end
function E.entIndex(self) local e = W2R[self] return e and e.valid and e.id or 0 end
function E.isPlayer(self) return getent(self).isPlayer == true end
function E.isNPC(self) return getent(self, "isNPC").npc == true end
function E.isVehicle(self) return getent(self).isVehicle == true end
function E.isWeapon() return false end
function E.isNextBot() return false end
function E.getOwner(self) local e = getent(self) return e.owner and S.wrap(e.owner) or S.NULL_ENTITY() end
function E.entOwner(self) local e = getent(self) return e.owner and S.wrap(e.owner) or S.NULL_ENTITY() end
function E.getNoDraw(self) return getent(self).nodraw == true end
function E.setNoDraw(self, b)
  local e = getent(self); e.nodraw = b and true or false
  if b and e.isHolo and S.cur.isServer then S.warn("setNoDraw(true) on a server hologram also stops it networking to clients (children/view entity break); hide with an alpha-0 color instead", nil, S.chipWhere(3)) end
end
function E.remove(self) local e = getent(self, "remove") if e.isPlayer then error("Cannot remove a player", 2) end removeRec(e) end
function E.getParent(self) local e = getent(self) return e.parent and e.parent.valid and S.wrap(e.parent) or S.NULL_ENTITY() end
function E.getChildren(self) local e = getent(self) local o = {} for _, c in ipairs(e.children) do if c.valid then o[#o + 1] = S.wrap(c) end end return o end
function E.setParent(self, parent, attach, bone)
  local e = getent(self, "setParent")
  local cp, ca = wpos(e)
  if e.parent then
    for i, c in ipairs(e.parent.children) do if c == e then table.remove(e.parent.children, i) break end end
  end
  if parent == nil then e.parent = nil; e.pos, e.ang = cp, ca return end
  local p = getent(parent, "setParent")
  local q = p
  while q do if q == e then error("Cannot parent to self or to a child (parenting loop)", 2) end q = q.parent end
  e.parent = p
  p.children[#p.children + 1] = e
  if attach then e.attachment = attach end
  local pp, pa = wpos(p)
  e.pos, e.ang = T.worldToLocal(cp, ca, pp, pa)
end
function E.getVelocity(self) local e = getent(self) return V(e.vel.x, e.vel.y, e.vel.z) end
function E.getLocalVelocity(self) local e = getent(self) local _, a = wpos(e) local x, y, z = T.mvec3(T.mT(T.a2m(a)), e.vel.x, e.vel.y, e.vel.z) return V(x, y, z) end
local function setVel(e, v) e.vel = V(v.x, v.y, v.z) end
S.setVel = setVel
-- SF Entity:setVelocity calls GMod Entity:SetVelocity, which does nothing on VPhysics props
-- (measured: chips/fidelity_probes/physics_probe.txt). PhysObj:setVelocity and addVelocity work.
function E.setVelocity(self, v)
  local e = getent(self); ckV(v, 1, "setVelocity")
  if e.physics then
    S.warn("Entity:setVelocity has no effect on physics props in GMod; use ent:getPhysicsObject():setVelocity(v)")
    return
  end
  setVel(e, v)
end
function E.addVelocity(self, v) local e = getent(self); e.vel = e.vel + v end
function E.getAngleVelocity(self) local e = getent(self) return V(e.angvel.x, e.angvel.y, e.angvel.z) end
function E.getAngleVelocityAngle(self) local e = getent(self) return A(e.angvel.y, e.angvel.z, e.angvel.x) end
function E.setAngleVelocity(self, v) local e = getent(self); e.angvel = V(v.x, v.y, v.z) end
function E.addAngleVelocity(self, v) local e = getent(self); e.angvel = e.angvel + v end
local function massOf(e) return e.mass or 50 end
function E.applyForceCenter(self, f)
  local e = getent(self, "applyForceCenter"); ckV(f, 1, "applyForceCenter")
  if f.x ~= f.x or f.y ~= f.y or f.z ~= f.z then error("Force contains NaN", 2) end
  if e.frozen then return end
  e.vel = e.vel + f * (1 / massOf(e)); e.awake = true
end
local function inertia(e) local b = e.bounds local sx, sy, sz = b[4] - b[1], b[5] - b[2], b[6] - b[3] local m = massOf(e) return m * (sy * sy + sz * sz) / 12, m * (sx * sx + sz * sz) / 12, m * (sx * sx + sy * sy) / 12 end
function E.applyTorque(self, tq)
  local e = getent(self, "applyTorque"); if e.frozen then return end
  local _, a = wpos(e)
  local x, y, z = T.mvec3(T.mT(T.a2m(a)), tq.x, tq.y, tq.z)
  local ix, iy, iz = inertia(e)
  e.angvel = e.angvel + V(math.deg(x / ix), math.deg(y / iy), math.deg(z / iz))
end
function E.applyAngForce(self, ang) E.applyTorque(self, V(ang.r, ang.p, ang.y)) end
function E.applyForceOffset(self, f, pos)
  local e = getent(self, "applyForceOffset")
  E.applyForceCenter(self, f)
  local p = wpos(e)
  local r = pos - p
  E.applyTorque(self, r:cross(f))
end
function E.getMass(self) return massOf(getent(self)) end
function E.setMass(self, m) getent(self).mass = math.max(0.001, math.min(50000, m)) end
function E.setFrozen(self, b) local e = getent(self) e.frozen = b and true or false if b then e.vel = V(0, 0, 0); e.angvel = V(0, 0, 0) end end
function E.isFrozen(self) return getent(self).frozen == true end
function E.enableMotion(self, b) local e = getent(self) e.frozen = not b end
function E.enableGravity(self, b) getent(self).nogravity = not b end
function E.enableDrag(self, b) getent(self).drag = b and true or false end
function E.setPhysMaterial(self, m)
  local e = getent(self, "setPhysMaterial"); ck(m, "string", 1, "setPhysMaterial")
  if e.isPlayer then error("Target is a player!", 2) end
  if S.GD.surface("default") and not S.GD.surface(m) then m = "default" end -- unknown names fall back like VPhysics
  e.surfmat = m
end
function E.getPhysMaterial(self) local e = getent(self, "getPhysMaterial") return e.surfmat or (S.GD.model(e.model) or {}).mat or "default" end
local function obb(e) local b, s = e.bounds, e.scale return b[1] * s.x, b[2] * s.y, b[3] * s.z, b[4] * s.x, b[5] * s.y, b[6] * s.z end
S.obb = obb
function E.obbMins(self) local x1, y1, z1 = obb(getent(self)) return V(x1, y1, z1) end
function E.obbMaxs(self) local _, _, _, x2, y2, z2 = obb(getent(self)) return V(x2, y2, z2) end
function E.obbSize(self) local x1, y1, z1, x2, y2, z2 = obb(getent(self)) return V(x2 - x1, y2 - y1, z2 - z1) end
function E.obbCenter(self) local x1, y1, z1, x2, y2, z2 = obb(getent(self)) return V((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2) end
function E.obbCenterW(self) return E.localToWorld(self, E.obbCenter(self)) end
function E.getMassCenter(self) return E.obbCenter(self) end
function E.getMassCenterW(self) return E.obbCenterW(self) end
function E.getBoundingRadius(self) local x1, y1, z1, x2, y2, z2 = obb(getent(self)) return sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2 + (z2 - z1) ^ 2) / 2 end
E.getModelRadius = E.getBoundingRadius
-- PVS: with a real map, two points see each other when both are in the map's open air (exact for open
-- maps like gm_flatgrass; rooms sealed by walls would need the BSP's visibility data). No map: stub.
function E.testPVS(self, other)
  local e = getent(self, "testPVS")
  local p = W2R[other] and wpos(W2R[other]) or other
  if not S.WM.cur() or not isV(p) then S.unsim("Entity:testPVS") return false end
  local ep = wpos(e)
  return S.WM.contents(ep.x, ep.y, ep.z + 40) == 0 and S.WM.contents(p.x, p.y, p.z) == 0
end
function E.getModelBounds(self)
  local e = getent(self)
  if e.isWorld then
    local x1, y1, z1, x2, y2, z2 = S.WM.bounds()
    if x1 then return V(x1, y1, z1), V(x2, y2, z2) end
  end
  local b = e.bounds return V(b[1], b[2], b[3]), V(b[4], b[5], b[6])
end
E.getCollisionBounds = E.getModelBounds
function E.worldSpaceAABB(self)
  local e = getent(self) local p, a = wpos(e) local x1, y1, z1, x2, y2, z2 = obb(e)
  local m = T.a2m(a) local mn, mx = { huge, huge, huge }, { -huge, -huge, -huge }
  for _, cx in ipairs({ x1, x2 }) do for _, cy in ipairs({ y1, y2 }) do for _, cz in ipairs({ z1, z2 }) do
    local x, y, z = T.mvec3(m, cx, cy, cz)
    local w = { p.x + x, p.y + y, p.z + z }
    for i = 1, 3 do mn[i] = min(mn[i], w[i]); mx[i] = max(mx[i], w[i]) end
  end end end
  return V(mn[1], mn[2], mn[3]), V(mx[1], mx[2], mx[3])
end
function E.getHealth(self) return getent(self).health or 0 end
function E.getMaxHealth(self) return getent(self).maxhealth or 100 end
function E.setHealth(self, h) getent(self).health = h end
function E.setMaxHealth(self, h) getent(self).maxhealth = h end
function E.isAlive(self) local e = getent(self) if e.npc and (e.dead or e.dying) then return false end return (e.health or 1) > 0 end
-- libs_sv/entities.lua applyDamage: clamp amt to [0, 2^30]; the damage itself is the engine's TakeDamageInfo.
function E.applyDamage(self, amt, attacker, inflictor)
  local e = getent(self, "applyDamage")
  ck(amt, "number", 1, "applyDamage")
  amt = max(0, min(1073741824, amt))
  if attacker ~= nil and not W2R[attacker] then error(fmt("bad argument #2 to 'applyDamage' (Entity expected, got %s)", T.typeName(attacker)), 2) end
  if attacker ~= nil then getent(attacker, "applyDamage") end
  S.damage(e, amt, W2R[attacker] or R.owner)
end
function E.getCreationTime(self) return getent(self).created end
function E.getEyePos(self) local e = getent(self) local p = wpos(e) if e.isPlayer then return V(p.x, p.y, p.z + (e.crouch and 28 or 64)) end return V(p.x, p.y, p.z) end
function E.getEyeAngles(self) local e = getent(self) if e.isPlayer then return A(e.eye.p, e.eye.y, e.eye.r) end local _, a = wpos(e) return A(a.p, a.y, a.r) end
function E.isOnGround(self) local e = getent(self) local p = wpos(e) return abs(p.z + e.bounds[3] - S.groundZ(p)) < 2 end
function E.getGroundEntity(self) return S.wrap(R.world) end
function E.emitSound(self, snd) S.unsim("Entity:emitSound (audio)") end
function E.stopSound(self) end
function E.getPhysicsObject(self) local e = getent(self) return S.physObj(e) end
function E.getModelScale(self) return getent(self).scale.x end
function E.getQuotaAverage(self) return S.cur.cpuAvg end
function E.getQuotaMax(self) return S.cur.quota end
function E.getQuotaUsed(self) return S.cur.cpuUsedLast end
function E.getChipName(self) return R.chipName or "" end
function E.getChipAuthor(self) return R.chipAuthor or "" end
function E.getAttachment(self, idx) local p, a = wposOf(self) return V(p.x, p.y, p.z + (getent(self).bounds[6] * 0.9)), a end
function E.lookupAttachment(self, name) return 1 end
function E.lookupBone(self, name)
  local b = S.GD.bones(getent(self).model)
  if not b then return 0 end
  for i, n in ipairs(b) do if n == name then return i - 1 end end
  return nil
end
function E.getBoneName(self, i) local b = S.GD.bones(getent(self).model) if b then return b[(i or 0) + 1] or "__INVALIDBONE__" end return "static_prop" end
function E.getBonePosition(self, i) local p, a = wposOf(self) return p, a end
function E.getBoneCount(self) local b = S.GD.bones(getent(self).model) return b and #b or 1 end
function E.lookupSequence(self, name) S.unsim("model animation sequences") return 1, 1 end
function E.sequenceDuration(self) return 1 end
function E.getSkin(self) return getent(self).props.Skin or 0 end
function E.toHologram(self) local e = getent(self, "toHologram") if not e.isHolo then error("Entity is not a hologram", 2) end return S.wrap(e) end
function E.isSolid(self) return not getent(self).isHolo end
function E.getWaterLevel(self) return 0 end
function E.isOnFire() return false end
function E.isDormant() return false end
function E.isEffectActive() return false end
function E.getHitBoxCount() return 0 end
function E.isWeldedTo(self) getent(self, "isWeldedTo") return nil end
function E.getMoveType(self) local e = getent(self) return e.isPlayer and 2 or (e.isHolo and (e.movetype or 0) or 6) end
function E.use(self) S.unsim("Entity:use") end
function E.setTrails() S.unsim("Entity:setTrails") end
function E.ignite() S.unsim("Entity:ignite") end
function E.extinguish() end
function E.setRenderMode(self, m) getent(self).rendermode = m end
function E.getRenderMode(self) return getent(self).rendermode or 0 end
function E.setSubMaterial(self, i, m) getent(self).props["SubMaterial" .. tostring(i)] = m S.GD.check("material", m) end
function E.getSubMaterial(self, i) return getent(self).props["SubMaterial" .. tostring(i)] or "" end
function E.setNWVar() end

-- generic setX/getX round-trip for anything not explicitly implemented (stored, not simulated)
function S.genericMethod(tname, name, rets)
  local key = name:match("^set(%u[%w_]*)$")
  if key then
    return function(self, v, ...) local e = W2R[self] if e and (e.valid or e.isWorld) then e.props[key] = v end S.unsim(tname .. ":" .. name .. " (value stored only)") end
  end
  key = name:match("^get(%u[%w_]*)$")
  if key then
    local _, _, rs = rets, nil, rets
    return function(self, ...)
      local e = W2R[self]
      if e and e.props[key] ~= nil then return e.props[key] end
      S.unsim(tname .. ":" .. name)
      return S.defaultFor((rets or ""):match("^[^,]*"))
    end
  end
  return nil
end

-------------------------------------------------------------------------------- PhysObj
local physMeta
function S.physObj(e)
  local inst = S.cur
  inst.phys = inst.phys or setmetatable({}, { __mode = "k" })
  if inst.phys[e] then return inst.phys[e] end
  if not physMeta then
    physMeta = {}
  end
  local key = inst.isServer and "sv" or "cl"
  if not physMeta[key] then
    local meth = S.methodsFor("PhysObj", inst.isServer)
    physMeta[key] = { __index = meth, __metatable = "PhysObj", __tostring = function() return "PhysObj" end }
  end
  local o = setmetatable({}, physMeta[key])
  W2R[o] = e
  inst.phys[e] = o
  return o
end
local PO = typ("PhysObj")
local function pe(self) return getent(self, "PhysObj") end
local function asEnt(self) return S.wrap(pe(self)) end
function PO.isValid(self) local e = W2R[self] return e ~= nil and e.valid and not e.isHolo end
function PO.getEntity(self) return asEnt(self) end
for _, n in ipairs({ "getPos", "getAngles", "getVelocity", "getLocalVelocity", "getAngleVelocity", "applyForceCenter", "applyForceOffset", "applyTorque",
  "getMass", "setMass", "enableMotion", "enableGravity", "enableDrag", "addVelocity", "localToWorld", "worldToLocal", "localToWorldVector", "worldToLocalVector",
  "setPos", "setAngles", "setVelocity", "setAngleVelocity", "addAngleVelocity", "getMassCenter" }) do
  PO[n] = function(self, ...) return E[n](asEnt(self), ...) end
end
function PO.setVelocity(self, v) ckV(v, 1, "setVelocity") setVel(pe(self), v) end
function PO.setVelocityInstantaneous(self, v) ckV(v, 1, "setVelocityInstantaneous") setVel(pe(self), v) end
function PO.setDragCoefficient(self, c) ck(c, "number", 1, "setDragCoefficient") pe(self).dragcoef = c end
function PO.isDragEnabled(self) return pe(self).drag ~= false end
function PO.setAngleVelocityInstantaneous(self, v) return E.setAngleVelocity(asEnt(self), v) end
function PO.wake(self) pe(self).awake = true end
function PO.sleep(self) local e = pe(self) e.vel = V(0, 0, 0) end
function PO.isAsleep(self) local e = pe(self) return e.vel:getLengthSqr() < 0.01 end
function PO.isMoveable(self) return not pe(self).frozen end
function PO.isGravityEnabled(self) return not pe(self).nogravity end
function PO.getInertia(self) local x, y, z = inertia(pe(self)) return V(x, y, z) end
function PO.getAABB(self) local x1, y1, z1, x2, y2, z2 = obb(pe(self)) return V(x1, y1, z1), V(x2, y2, z2) end

-------------------------------------------------------------------------------- physenv (measured on the local server)
local PHE = lib("physenv")
function PHE.getGravity() local w = R.cfg.world or {} return V(0, 0, -(w.gravity or 600)) end
function PHE.getAirDensity() return 2 end
function PHE.getPerformanceSettings()
  local w = R.cfg.world or {}
  return { MaxVelocity = w.maxvel or 4000, MaxAngularVelocity = 7272.7275390625, MaxCollisionChecksPerTimestep = 50000,
    MaxCollisionsPerObjectPerTimestep = 10, LookAheadTimeObjectsVsObject = 0.5, LookAheadTimeObjectsVsWorld = 1,
    MinFrictionMass = 10, MaxFrictionMass = 2500 }
end

-------------------------------------------------------------------------------- Players
local PL = typ("Player")
local function pr(self) local e = getent(self) if not e.isPlayer then error("Not a player", 3) end return e end
function PL.getName(self) return pr(self).name end
function PL.getSteamID(self) return pr(self).steamid end
function PL.getSteamID64(self) return pr(self).steamid64 end
function PL.getUserID(self) return pr(self).id end
function PL.isAdmin(self) return pr(self).admin == true end
function PL.isSuperAdmin(self) return pr(self).superadmin == true end
function PL.getUserGroup(self) return pr(self).admin and "admin" or "user" end
function PL.isUserGroup(self, g) return PL.getUserGroup(self) == g end
function PL.keyDown(self, k) local e = pr(self) return (e.keys[k] or false) end
function PL.keyPressed(self, k) local e = pr(self) return e.keysPressedAt[k] == R.tick end
function PL.keyReleased(self, k) local e = pr(self) return e.keysReleasedAt[k] == R.tick end
function PL.keyDownLast(self, k) return PL.keyDown(self, k) end
function PL.getShootPos(self) return E.getEyePos(self) end
function PL.getAimVector(self) return pr(self).eye:getForward() end
function PL.getEyeTrace(self)
  local e = pr(self)
  local s = E.getEyePos(self)
  return S.traceLine(s, s + e.eye:getForward() * 32768, { [e] = true })
end
function PL.getArmor(self) return pr(self).armor or 0 end
function PL.getTeam(self) return 1 end
function PL.getTeamName(self) return "Unassigned" end
function PL.isCrouching(self) return pr(self).crouch == true end
function PL.isSprinting(self) return pr(self).keys[IN_KEY.SPEED or 131072] == true end
function PL.isWalking(self) return false end
function PL.isTyping(self) return false end
function PL.isBot(self) return false end
function PL.isNoclipped(self) return false end
function PL.isFrozen(self) return false end
-- vehicles: seating only (no driving physics). enterVehicle/exitVehicle/ejectDriver set the seat and fire
-- PlayerEnteredVehicle / PlayerLeaveVehicle on the server, as GMod does synchronously inside the call.
local function seatOf(p) local v = p.vehicle if v and v.valid then return v end p.vehicle = nil return nil end
local function leaveSeat(p)
  local v = seatOf(p)
  if not v then return end
  p.vehicle, v.driver = nil, nil
  S.runHook(R.server, "playerleavevehicle", S.wrap(p, R.server), S.wrap(v, R.server))
end
function PL.inVehicle(self) return seatOf(pr(self)) ~= nil end
function PL.getVehicle(self) local v = seatOf(pr(self)) return v and S.wrap(v) or S.NULL_ENTITY() end
function PL.enterVehicle(self, veh)
  local p, v = pr(self), getent(veh)
  if not v.isVehicle then error("Entity is not a vehicle", 2) end
  if v.driver and v.driver ~= p and v.driver.valid then return end
  if seatOf(p) == v then return end
  leaveSeat(p)
  p.vehicle, v.driver = v, p
  S.runHook(R.server, "playerenteredvehicle", S.wrap(p, R.server), S.wrap(v, R.server), 1)
end
function PL.exitVehicle(self) leaveSeat(pr(self)) end
local VH = typ("Vehicle")
function VH.getDriver(self) local v = getent(self) local d = v.driver if d and d.valid and d.vehicle == v then return S.wrap(d) end return S.NULL_ENTITY() end
function VH.ejectDriver(self) local v = getent(self) local d = v.driver if d and d.valid and d.vehicle == v then leaveSeat(d) end end
function PL.getActiveWeapon(self) return S.NULL_ENTITY() end
function PL.getPing(self) return 30 end
function PL.getFOV(self) return 90 end
function PL.getRunSpeed(self) return 400 end
function PL.getWalkSpeed(self) return 200 end
function PL.getSlowWalkSpeed(self) return 100 end
function PL.getMaxSpeed(self) return 400 end
function PL.getJumpPower(self) return 200 end
function PL.getStepSize(self) return 18 end
function PL.getHull(self) return V(-16, -16, 0), V(16, 16, 72) end
function PL.getHullDuck(self) return V(-16, -16, 0), V(16, 16, 36) end
function PL.getFriendStatus(self) return "none" end
function PL.isHUDActive(self) local e = pr(self) return e.hud == true end
function PL.isConnected(self) return true end
function PL.isSpeaking(self) return false end
function PL.isMuted(self) return false end
function PL.getTimeConnected(self) return R.t + 60 end
function PL.setViewEntity(self, ent)
  local e = pr(self)
  if ent ~= nil then local v = getent(ent) e.viewEntity = v if v.isHolo and v.nodraw then S.warn("view entity is a hologram hidden with setNoDraw on the server; it may not network to the client") end else e.viewEntity = nil end
end
function PL.getViewEntity(self) local e = pr(self) return e.viewEntity and S.wrap(e.viewEntity) or self end
function PL.setPVSPoint() end
function PL.clearPVSPoints() end
function PL.setEyeAngles(self, a) pr(self).eye = A(a.p, a.y, a.r) end
function PL.setPos(self, v) local e = pr(self) e.pos = V(v.x, v.y, v.z) end
function PL.setVelocity(self, v) ckV(v, 1, "setVelocity"); pr(self).vel = V(v.x, v.y, v.z) end  -- same check as Entity / SF checkvector
function PL.say(self, txt) S.chat(pr(self), tostring(txt), false) end
function PL.kill(self) pr(self).health = 0 end
function PL.getWeapons(self) return {} end
function PL.getWeapon(self) return S.NULL_ENTITY() end

-------------------------------------------------------------------------------- Holograms
local HL = typ("Hologram")
local function hr(self, f) local e = getent(self, f) if not e.isHolo then error("Not a hologram", 3) end return e end
local function checkHoloOwner(e)
  local inst = S.cur
  if e.ownerInst ~= inst then
    if inst.isServer or e.ownerInst.isServer then error("You don't have permission to modify this hologram (it was created in the other realm)", 3) end
  end
end

-- Measured engine cost of hologram setters, in microseconds: { value changed, same value again }.
-- Source: chips/sfsim_fixes/holo_cost.txt, run 3x on a GMod dedicated server and 3x in sfsim on the same
-- machine; charge = (game - empty loop) - (sfsim - empty loop). Disable with "engine_costs": false.
local HOLO_COST = {
  setAngles = { 0.947, 0.635 },
  setColor = { 2.704, 2.348 },
  setLocalAngles = { 0.807, 0.486 },
  setLocalPos = { 1.376, 1.014 },
  setMaterial = { 3.548, 1.731 },
  setNoDraw = { 0.583, 0.838 },
  setPos = { 1.077, 0.704 },
  setScale = { 1.273, 0.765 },
  setSkin = { 0.564, 0.645 }
}
S.HOLO_COST = HOLO_COST
local function holoCharge(e, name, a, b, c, d)
  if R.noHoloCharge then return end -- a CPU profile charges these setters
  local cost = HOLO_COST[name]
  if not cost then return end
  local last = e._set
  if not last then last = {}; e._set = last end
  local k = last[name]
  local same = k ~= nil and k[1] == a and k[2] == b and k[3] == c and k[4] == d
  if k then k[1], k[2], k[3], k[4] = a, b, c, d else last[name] = { a, b, c, d } end
  S.charge((same and cost[2] or cost[1]) * 1e-6)
end
function HL.setPos(self, v) local e = hr(self, "setPos"); ckV(v, 1, "setPos"); checkHoloOwner(e) if v.x ~= v.x then error("Position contains NaN", 2) end setWorld(e, v, nil) holoCharge(e, "setPos", v.x, v.y, v.z) end
function HL.setAngles(self, a) local e = hr(self, "setAngles"); ckA(a, 1, "setAngles"); checkHoloOwner(e) setWorld(e, nil, a) holoCharge(e, "setAngles", a.p, a.y, a.r) end
function HL.setLocalPos(self, v) local e = hr(self); ckV(v, 1, "setLocalPos") e.pos = V(v.x, v.y, v.z) holoCharge(e, "setLocalPos", v.x, v.y, v.z) end
function HL.setLocalAngles(self, a) local e = hr(self); ckA(a, 1, "setLocalAngles") e.ang = A(a.p, a.y, a.r) holoCharge(e, "setLocalAngles", a.p, a.y, a.r) end
function HL.setScale(self, v) local e = hr(self, "setScale"); ckV(v, 1, "setScale") e.scale = V(v.x, v.y, v.z) holoCharge(e, "setScale", v.x, v.y, v.z) end
-- inherited Entity setters, charged for holograms only (bodies copied so error/warning levels stay the same)
function HL.setColor(self, c) local e = getent(self, "setColor") if getmetatable(c) ~= "Color" then error("bad argument #1 to 'setColor' (Color expected, got " .. T.typeName(c) .. ")", 2) end e.color = C(c.r, c.g, c.b, c.a) if e.isHolo then holoCharge(e, "setColor", c.r, c.g, c.b, c.a) end end
function HL.setMaterial(self, m) local e = getent(self) e.material = tostring(m or "") S.GD.check("material", e.material) if e.isHolo then holoCharge(e, "setMaterial", e.material) end end
function HL.setNoDraw(self, b)
  local e = getent(self); e.nodraw = b and true or false
  if b and e.isHolo and S.cur.isServer then S.warn("setNoDraw(true) on a server hologram also stops it networking to clients (children/view entity break); hide with an alpha-0 color instead", nil, S.chipWhere(3)) end
  if e.isHolo then holoCharge(e, "setNoDraw", e.nodraw) end
end
function HL.setSkin(self, n) local e = getent(self, "setSkin") if type(n) ~= "number" then error("bad argument #1 to 'setSkin' (number expected, got " .. T.typeName(n) .. ")", 2) end e.skin = n if e.isHolo then holoCharge(e, "setSkin", n) end end
function HL.getSkin(self) return getent(self).skin or 0 end
function HL.getScale(self) local e = hr(self) return V(e.scale.x, e.scale.y, e.scale.z) end
function HL.setSize(self, v) local e = hr(self, "setSize"); ckV(v, 1, "setSize") local b = e.bounds local sx, sy, sz = b[4] - b[1], b[5] - b[2], b[6] - b[3]
  e.scale = V(sx > 0 and v.x / sx or 1, sy > 0 and v.y / sy or 1, sz > 0 and v.z / sz or 1) end
function HL.setModel(self, m) local e = hr(self, "setModel"); ck(m, "string", 1, "setModel") S.GD.check("model", m) e.model = m; e.bounds = modelBounds(m) end
function HL.remove(self) local e = hr(self, "remove") removeRec(e) end
function HL.setClip(self, idx, enabled, origin, normal, ent) local e = hr(self) e.clips = e.clips or {} e.clips[idx] = enabled and { origin, normal } or nil end
function HL.suppressEngineLighting(self, b) hr(self).fullbright = b end
function HL.getSuppressEngineLighting(self) return hr(self).fullbright == true end
function HL.setAnimation(self, anim, frame, rate) local e = hr(self) e.anim = anim; e.animRate = rate or 1; e.animStart = R.t S.unsim("model animation playback (sequence recorded, not posed)") end
function HL.setLocalVelocity(self, v) local e = hr(self) e.kvel = V(v.x, v.y, v.z) end
function HL.setLocalAngularVelocity(self, a) local e = hr(self) e.kangvel = A(a.p, a.y, a.r) end
function HL.setMoveType(self, m) hr(self).movetype = m end
function HL.setRenderMatrix(self, m) hr(self).renderMatrix = m end
function HL.setPlayerColor(self, v) hr(self).props.PlayerColor = v end
function HL.getPlayerColor(self) return hr(self).props.PlayerColor or V(1, 1, 1) end
function HL.draw(self) S.unsim("Hologram:draw (manual 3D draw)") end

local H = lib("hologram")
function H.create(pos, ang, model, scale)
  local inst = S.cur
  ckV(pos, 1, "create"); ckA(ang, 2, "create"); ck(model, "string", 3, "create")
  if scale ~= nil then ckV(scale, 4, "create") end
  if inst.isServer then
    if not model:lower():match("%.mdl$") or S.GD.modelExists(model) == false then error("Invalid model: " .. model, 2) end
  elseif not model:lower():match("%.mdl$") then error("Invalid model: " .. model, 2)
  else S.GD.check("model", model) end
  local limit = R.cfg.holo_limit or 200
  if inst.holoCount >= limit then error("Can't spawn holograms, maximum of " .. limit .. " reached.", 2) end
  local rec = newRec("starfall_hologram", model, pos, ang, (not inst.isServer) and inst or nil)
  rec.isHolo = true
  rec.ownerInst = inst
  rec.owner = R.owner
  if scale then rec.scale = V(scale.x, scale.y, scale.z) end
  inst.holoCount = inst.holoCount + 1
  R.report.holoPeak = max(R.report.holoPeak or 0, inst.holoCount)
  return S.wrap(rec, inst)
end
function H.canSpawn() return S.cur.holoCount < (R.cfg.holo_limit or 200) end
function H.hologramsLeft() return (R.cfg.holo_limit or 200) - S.cur.holoCount end
function H.removeAll() local inst = S.cur for _, e in ipairs(R.entList) do if e.isHolo and e.ownerInst == inst then removeRec(e) end end end

-------------------------------------------------------------------------------- props
local PRP = lib("prop")
local function propBurst()
  local b = R.propBurst
  local t = R.t
  b.v = min(4, b.v + (t - b.t) * 4); b.t = t
  return b
end
function PRP.create(pos, ang, model, frozen)
  ckV(pos, 1, "create"); ckA(ang, 2, "create"); ck(model, "string", 3, "create")
  local b = propBurst()
  if b.v < 1 then error("The props burst limit has been exceeded.", 2) end
  if not model:lower():match("%.mdl$") or S.GD.modelExists(model) == false then error("Invalid model: " .. model, 2) end
  b.v = b.v - 1
  local rec = newRec("prop_physics", model, pos, ang)
  rec.physics = true; rec.frozen = frozen and true or false; rec.owner = R.owner; rec.ownerInst = S.cur
  local x1, y1, z1, x2, y2, z2 = obb(rec)
  local gm = S.GD.model(model)
  rec.mass = gm and gm.mass or math.max(1, (x2 - x1) * (y2 - y1) * (z2 - z1) * 0.0005)
  rec.surfmat = gm and gm.mat
  R.report.propsSpawned = (R.report.propsSpawned or 0) + 1
  return S.wrap(rec)
end
local function spawnVehicle(pos, ang, model, frozen, class)
  local b = propBurst()
  if b.v < 1 then error("The props burst limit has been exceeded.", 3) end
  b.v = b.v - 1
  local rec = newRec(class, model, pos, ang)
  rec.physics = true; rec.frozen = frozen and true or false; rec.owner = R.owner; rec.ownerInst = S.cur
  rec.isVehicle = true; rec.mass = 50
  return S.wrap(rec)
end
function PRP.createSeat(pos, ang, model, frozen) ckV(pos, 1, "createSeat") ckA(ang, 2, "createSeat") return spawnVehicle(pos, ang, model or "models/nova/airboat_seat.mdl", frozen, "prop_vehicle_prisoner_pod") end
function PRP.createSent(pos, ang, class, frozen, data)
  ckV(pos, 1, "createSent"); ckA(ang, 2, "createSent"); ck(class, "string", 3, "createSent")
  S.unsim("prop.createSent (spawned as a generic entity; SENT behaviour not simulated)")
  if class:find("[Ss]eat") or class:find("[Pp]od") or class:find("[Cc]hair") then return spawnVehicle(pos, ang, "models/nova/jeep_seat.mdl", frozen, "prop_vehicle_prisoner_pod") end
  local b = propBurst() if b.v < 1 then error("The props burst limit has been exceeded.", 2) end b.v = b.v - 1
  local rec = newRec(class, (data and data.Model) or "", pos, ang) rec.frozen = frozen and true or false rec.owner = R.owner rec.ownerInst = S.cur
  return S.wrap(rec)
end
function PRP.canSpawn() return propBurst().v >= 1 end
function PRP.propsLeft() return 100 end
function PRP.spawnRate() return 4 end
function PRP.setPropClean() end
function PRP.setPropUndo() end

-------------------------------------------------------------------------------- world / traces
function S.groundZ(p, zTop)
  local w = R.cfg.world or {}
  if p and w.map then
    local z = S.WM.ground(p.x, p.y, zTop or (p.z + 1))
    if z then return z end
  end
  if w.floor == false then return -huge end
  return w.floor or 0
end

-- ray vs AABB slab test; returns fraction and normal
local function rayAABB(sx, sy, sz, dx, dy, dz, mn, mx)
  local tmin, tmax, nx, ny, nz = 0, 1, 0, 0, 0
  local s, d = { sx, sy, sz }, { dx, dy, dz }
  local hitAxis, hitSign = 0, 0
  for i = 1, 3 do
    if abs(d[i]) < 1e-12 then
      if s[i] < mn[i] or s[i] > mx[i] then return nil end
    else
      local inv = 1 / d[i]
      local t1, t2 = (mn[i] - s[i]) * inv, (mx[i] - s[i]) * inv
      local sign = -1
      if t1 > t2 then t1, t2 = t2, t1; sign = 1 end
      if t1 > tmin then tmin = t1; hitAxis = i; hitSign = sign end
      if t2 < tmax then tmax = t2 end
      if tmin > tmax then return nil end
    end
  end
  local n = { 0, 0, 0 }
  if hitAxis > 0 then n[hitAxis] = hitSign end
  return tmin, n, hitAxis == 0
end

S.rayAABB = rayAABB
local function filterHit(filter, rec, inst)
  if filter == nil then return true end
  if type(filter) == "function" then
    local ok, r = pcall(filter, S.wrap(rec, inst))
    return ok and r == true
  end
  return not filter[rec]
end

-- NPCs and players live in CONTENTS_MONSTER (0x2000000); masks without it (MASK_SOLID_BRUSHONLY, MASK_OPAQUE, ...) pass
-- through them but still hit props (measured: brush-only trace hits a placed chip, passes through a bot player)
local function npcMask(mask)
  if mask == nil then return true end
  return floor(mask / 33554432) % 2 == 1
end
function S.traceLine(start, endpos, filterSet, hullMin, hullMax, ignoreWorld, mask)
  local inst = S.cur
  local sx, sy, sz = start.x, start.y, start.z
  local dx, dy, dz = endpos.x - sx, endpos.y - sy, endpos.z - sz
  local best, bestN, bestRec, startSolid = 1, nil, nil, false
  local hitSky = false
  local hmn = hullMin or { x = 0, y = 0, z = 0 }
  local hmx = hullMax or { x = 0, y = 0, z = 0 }
  -- floor plane, or the real map mesh
  if not ignoreWorld then
    local fz = S.groundZ() - hmn.z
    if S.WM.cur() then
      local f, nx, ny, nz, sky = S.WM.trace(sx, sy, sz, dx, dy, dz, hullMin and hmn, hullMin and hmx)
      if f and f < best then best = f; bestN = { nx, ny, nz }; bestRec = R.world; hitSky = sky end
    elseif fz > -huge then
      if sz < fz then startSolid = true; best = 0; bestN = { 0, 0, 1 }; bestRec = R.world
      elseif dz < 0 and sz + dz < fz then
        local f = (fz - sz) / dz
        if f < best then best = f; bestN = { 0, 0, 1 }; bestRec = R.world end
      end
    end
    for _, b in ipairs((R.cfg.world or {}).boxes or {}) do
      local mn = { b.min[1] - hmx.x, b.min[2] - hmx.y, b.min[3] - hmx.z }
      local mx = { b.max[1] - hmn.x, b.max[2] - hmn.y, b.max[3] - hmn.z }
      local f, n, inside = rayAABB(sx, sy, sz, dx, dy, dz, mn, mx)
      if f and f < best then best = f; bestN = n; bestRec = R.world; if inside then startSolid = true end end
    end
  end
  for _, e in ipairs(R.entList) do
    if e.valid and not e.isHolo and not e.isWorld and not e.nosolid and visible(e, inst) and (not (e.npc or e.isPlayer) or npcMask(mask)) and (filterSet == nil or filterHit(filterSet, e, inst)) then
      local p, a = wpos(e)
      local x1, y1, z1, x2, y2, z2 = obb(e)
      local f, n, inside
      if (a.p == 0 and a.y == 0 and a.r == 0) or e.isPlayer or hullMin then
        f, n, inside = rayAABB(sx, sy, sz, dx, dy, dz, { p.x + x1 - hmx.x, p.y + y1 - hmx.y, p.z + z1 - hmx.z }, { p.x + x2 - hmn.x, p.y + y2 - hmn.y, p.z + z2 - hmn.z })
      else
        local mt = T.mT(T.a2m(a))
        local lx, ly, lz = T.mvec3(mt, sx - p.x, sy - p.y, sz - p.z)
        local ldx, ldy, ldz = T.mvec3(mt, dx, dy, dz)
        f, n, inside = rayAABB(lx, ly, lz, ldx, ldy, ldz, { x1, y1, z1 }, { x2, y2, z2 })
        if n then local m = T.a2m(a) local wx, wy, wz = T.mvec3(m, n[1], n[2], n[3]) n = { wx, wy, wz } end
      end
      if f and f < best then best = f; bestN = n; bestRec = e; hitSky = false end
    end
  end
  local hit = best < 1 or startSolid
  local hp = V(sx + dx * best, sy + dy * best, sz + dz * best)
  local len = sqrt(dx * dx + dy * dy + dz * dz)
  local res = {
    Hit = hit, HitPos = hp, Fraction = best, FractionLeftSolid = 0, StartPos = V(sx, sy, sz),
    Normal = len > 0 and V(dx / len, dy / len, dz / len) or V(0, 0, 0),
    HitNormal = bestN and V(bestN[1], bestN[2], bestN[3]) or V(0, 0, 0),
    HitWorld = hit and bestRec == R.world, HitNonWorld = hit and bestRec ~= R.world, HitSky = hit and hitSky or false, HitNoDraw = false,
    Entity = hit and S.wrap(bestRec, inst) or S.NULL_ENTITY(), StartSolid = startSolid, AllSolid = startSolid and best == 0,
    HitTexture = hit and (bestRec == R.world and "**displacement**" or "**studio**") or "", MatType = hit and 67 or 0,
    HitGroup = 0, HitBox = 0, PhysicsBone = 0, SurfaceProps = 0, Contents = hit and 1 or 0,
  }
  return res
end

-- libs_sh/trace.lua convertFilter: every filter entry goes through the Entity unwrap, which throws
-- "Object no longer valid" for a wrapper whose entity was removed (a player who left, a dead NPC). The error is raised at
-- level 3 from the unwrap = inside trace.line/hull itself, so the message carries SF's own file:line.
local TRACE_LINE = { line = 75, hull = 105 }
local function staleFilter(fname)
  error("addons/starfallex/lua/starfall/libs_sh/trace.lua:" .. (TRACE_LINE[fname] or 175) .. ": Object no longer valid", 0)
end
local function staleRec(r) return not r.valid and not r.isWorld and r ~= NULLREC end
local function filterArg(f, fname)
  if f == nil then return nil end
  if type(f) == "function" then return f end
  local set = {}
  local r = W2R[f]
  if r then
    if staleRec(r) then staleFilter(fname) end
    set[r] = true return set
  end
  if type(f) == "table" then
    for _, w in ipairs(f) do local rw = W2R[w] if rw and staleRec(rw) then staleFilter(fname) end end
    for _, w in pairs(f) do if W2R[w] then set[W2R[w]] = true end end
  end
  return set
end
local TR = lib("trace")
function TR.line(s, e, filter, mask, cgroup, ignworld)
  ckV(s, 1, "line"); ckV(e, 2, "line")
  return S.traceLine(s, e, filterArg(filter, "line"), nil, nil, ignworld, mask)
end
function TR.hull(s, e, mn, mx, filter, mask, cgroup, ignworld)
  ckV(s, 1, "hull"); ckV(e, 2, "hull"); ckV(mn, 3, "hull"); ckV(mx, 4, "hull")
  return S.traceLine(s, e, filterArg(filter, "hull"), mn, mx, ignworld, mask)
end
function TR.intersectRayWithPlane(o, d, po, pn)
  local den = d:dot(pn); if abs(den) < 1e-9 then return nil end
  local t = (po - o):dot(pn) / den
  if t < 0 then return nil end
  return o + d * t
end
function TR.pointContents(p)
  ckV(p, 1, "pointContents")
  local c = S.WM.contents(p.x, p.y, p.z)   -- real map: void and brushes are CONTENTS_SOLID
  if c then return c end
  if p.z < S.groundZ() then return 1 end return 0
end
-- util.AimVector: inverse of the screen projection (same 4:3 fov rule as S.focal; GMod's C++ isn't public)
function TR.aimVector(ang, fov, x, y, w, h)
  local k = S.focal(fov, h)
  local f, r, u = ang:getForward(), ang:getRight(), ang:getUp()
  return (f * k + r * (x - w / 2) - u * (y - h / 2)):getNormalized()
end
function TR.decalsLeft() return 50 end
function TR.canCreateDecal() return true end

-------------------------------------------------------------------------------- find
local F = lib("find")
local function each(inst, pred, filter)
  local o = {}
  for _, e in ipairs(R.entList) do
    if visible(e, inst) and not e.isWorld and pred(e) then
      local w = S.wrap(e, inst)
      if filter == nil or filter(w) then o[#o + 1] = w end
    end
  end
  return o
end
function F.inSphere(c, r, filter) ckV(c, 1, "inSphere") local r2 = r * r return each(S.cur, function(e) local p = wpos(e) return (p - c):getLengthSqr() <= r2 end, filter) end
function F.inBox(a, b, filter) return each(S.cur, function(e) local p = wpos(e) return p:withinAABox(a, b) end, filter) end
function F.byClass(cl, filter) local pat = "^" .. cl:gsub("%*", ".*") .. "$" return each(S.cur, function(e) return e.class:find(pat) ~= nil end, filter) end
function F.byModel(m, filter) local pat = "^" .. m:lower():gsub("%*", ".*") .. "$" return each(S.cur, function(e) return e.model:lower():find(pat) ~= nil end, filter) end
function F.byName(n, filter) return {} end
function F.all(filter) return each(S.cur, function() return true end, filter) end
function F.allPlayers(filter) return each(S.cur, function(e) return e.isPlayer end, filter) end
function F.playersByName(name, exact, cs)
  return each(S.cur, function(e)
    if not e.isPlayer then return false end
    local a, b = e.name, name
    if not cs then a, b = a:lower(), b:lower() end
    if exact then return a == b end
    return a:find(b, 1, true) ~= nil
  end)
end
function F.inCone(pos, dir, dist, cosv, filter)
  local d = dir:getNormalized()
  return each(S.cur, function(e) local p = wpos(e) local v = p - pos local l = v:getLength() if l > dist or l == 0 then return false end return v:dot(d) / l >= cosv end, filter)
end
function F.inRay(s, e, mn, mx, filter) return each(S.cur, function(r) return false end, filter) end
function F.closest(ents, pos) local best, bd for _, w in ipairs(ents) do local p = E.getPos(w) local d = (p - pos):getLengthSqr() if not bd or d < bd then best, bd = w, d end end return best end
function F.sortByClosest(ents, pos, furthest)
  local dist = {}
  for _, w in ipairs(ents) do dist[w] = (E.getPos(w) - pos):getLengthSqr() end
  table.sort(ents, function(a, b) if furthest then return dist[a] > dist[b] end return dist[a] < dist[b] end)
  return ents
end
function F.playerBySteamID(id) for _, p in ipairs(R.players) do if p.steamid == id and not p.left then return S.wrap(p) end end end
function F.playerBySteamID64(id) for _, p in ipairs(R.players) do if p.steamid64 == id and not p.left then return S.wrap(p) end end end

-------------------------------------------------------------------------------- timer
local TM = lib("timer")
function TM.curtime() return R.t end
function TM.realtime() return R.t end
-- GMod SysTime is a real clock: inside a call it moves forward with the chip's own CPU use (scaled + charges)
function TM.systime() local inst = S.cur return R.t + (inst and S.liveTick(inst) or 0) end
function TM.frametime() local inst = S.cur return inst.isServer and R.dtServer or R.dtClient end
local function timerLimit(inst)
  local n = 0 for _, t in ipairs(inst.timers) do if not t.removed then n = n + 1 end end
  if n >= (R.cfg.timer_limit or 200) then error("The timer limit has been reached (" .. (R.cfg.timer_limit or 200) .. ")", 3) end
end
function TM.create(name, delay, reps, fn)
  local inst = S.cur
  ck(delay, "number", 2, "create"); ck(reps, "number", 3, "create"); ck(fn, "function", 4, "create")
  name = tostring(name)
  local old = inst.timerByName[name]
  if old then old.removed = true else timerLimit(inst) end
  local tm = { name = name, delay = delay, reps = floor(reps), left = floor(reps), fn = fn, next = R.t + delay }
  inst.timers[#inst.timers + 1] = tm
  inst.timerByName[name] = tm
end
function TM.simple(delay, fn)
  local inst = S.cur
  ck(delay, "number", 1, "simple"); ck(fn, "function", 2, "simple")
  timerLimit(inst)
  inst.timers[#inst.timers + 1] = { delay = delay, reps = 1, left = 1, fn = fn, next = R.t + delay }
end
function TM.remove(name) local inst = S.cur local t = inst.timerByName[tostring(name)] if t then t.removed = true inst.timerByName[tostring(name)] = nil end end
function TM.exists(name) return S.cur.timerByName[tostring(name)] ~= nil end
function TM.adjust(name, delay, reps, fn) local t = S.cur.timerByName[tostring(name)] if not t then return false end t.delay = delay; t.next = R.t + delay if reps then t.reps = reps t.left = reps end if fn then t.fn = fn end return true end
function TM.start(name) local t = S.cur.timerByName[tostring(name)] if not t then return false end t.next = R.t + t.delay t.left = t.reps t.paused, t.stopped = nil return true end
-- GMod timer states: running, paused (tm.paused = the time that was left), stopped (only start runs it again).
function TM.stop(name) local t = S.cur.timerByName[tostring(name)] if not t or t.stopped then return false end t.paused = t.paused or t.next - R.t t.stopped = true return true end
function TM.pause(name) local t = S.cur.timerByName[tostring(name)] if not t or t.paused then return false end t.paused = t.next - R.t return true end
function TM.unpause(name)
  local t = S.cur.timerByName[tostring(name)]
  if not t or not t.paused or t.stopped then return false end
  t.next = R.t + t.paused t.paused = nil
  return true
end
function TM.toggle(name) local t = S.cur.timerByName[tostring(name)] if not t or t.stopped then return false end if t.paused then return TM.unpause(name) end TM.pause(name) return false end
function TM.timeleft(name) local t = S.cur.timerByName[tostring(name)] if not t then return nil end if t.paused then return -t.paused end return max(0, t.next - R.t) end
function TM.repsleft(name) local t = S.cur.timerByName[tostring(name)] return t and t.left or nil end
function TM.getTimersLeft() local n = 0 for _, t in ipairs(S.cur.timers) do if not t.removed then n = n + 1 end end return (R.cfg.timer_limit or 200) - n end

-------------------------------------------------------------------------------- hook
local HK = lib("hook")
function HK.add(name, id, fn)
  ck(name, "string", 1, "add"); ck(fn, "function", 3, "add")
  local lname = name:lower()
  local def = API.hooks[lname]
  if def and not S.realmOK(def:sub(1, 2), S.cur.isServer) then
    S.warn("hook '" .. name .. "' is " .. (def:sub(1, 2) == "sv" and "server" or "client") .. "-only and never fires in the " .. (S.cur.isServer and "server" or "client") .. " realm", nil, S.chipWhere(3))
  end
  S.addHook(S.cur, lname, tostring(id), fn)
end
function HK.remove(name, id) S.removeHook(S.cur, tostring(name), tostring(id)) end
function HK.run(name, ...) local lname = tostring(name):lower() R.runHooks[lname] = true return S.runHook(S.cur, lname, ...) end
function HK.runRemote(...) S.unsim("hook.runRemote (other chips)") return {} end

-------------------------------------------------------------------------------- net
local N = lib("net")
-- libs_sh/net.lua (StarfallEx a631274): type checks, messages and sizes. netSize counts BITS and the limit
-- compares it with 64000, so one message holds ~8000 bytes (measured: 7900-char string ok, 8100 fails).
local NETMAX = 64000
local function netcur() local inst = S.cur local m = inst.netOut if not m then error("net message not started", 3) end return m end
function N.start(name)
  local inst = S.cur
  if inst.netOut then error("net message was already started", 2) end
  ck(name, "string", 1, "start")
  inst.netOut = { name = name, data = {}, bits = 64 + (#name + 1) * 8, where = S.chipWhere(3) }
end
local function w(kind, bits, v, extra) local m = S.cur.netOut m.data[#m.data + 1] = { kind, v, bits, extra } m.bits = m.bits + bits end
local function intSize(n, fname) n = floor(n) if n < 1 or n > 32 then error("Invalid int size should be 1-32: " .. n, 3) end return n end
function N.writeUInt(v, bits) netcur() ck(v, "number", 1, "writeUInt") ck(bits, "number", 2, "writeUInt") bits = intSize(bits) w("UInt", bits, floor(floor(v) % (2 ^ bits)), bits) end
function N.writeInt(v, bits) netcur() ck(v, "number", 1, "writeInt") ck(bits, "number", 2, "writeInt") bits = intSize(bits) w("Int", bits, floor(v), bits) end
function N.writeFloat(v) netcur() ck(v, "number", 1, "writeFloat") w("Float", 32, v) end
function N.writeDouble(v) netcur() ck(v, "number", 1, "writeDouble") w("Double", 64, v) end
function N.writeString(v)
  netcur() ck(v, "string", 1, "writeString")
  if #v > NETMAX then error("String is too large! (Should be less than " .. NETMAX .. "): " .. #v, 2) end
  w("String", (#v + 1) * 8, v)
end
function N.writeData(v, len)
  netcur() ck(v, "string", 1, "writeData") ck(len, "number", 2, "writeData")
  if len > #v then error("Invalid length " .. len .. " for input string of size " .. #v, 2) end
  if len > NETMAX then error("Data is too large! (Should be less than " .. NETMAX .. "): " .. len, 2) end
  w("Data", len * 8, v:sub(1, len), len)
end
function N.writeBool(v) netcur() ck(v, "boolean", 1, "writeBool") w("Bool", 1, v) end
function N.writeBit(v) netcur() ck(v, "number", 1, "writeBit") w("Bit", 1, floor(v) % 2) end
function N.writeVector(v) netcur() ckV(v, 1, "writeVector") w("Vector", 96, V(v.x, v.y, v.z)) end
function N.writeAngle(v) netcur() ckA(v, 1, "writeAngle") w("Angle", 96, A(v.p, v.y, v.r)) end
function N.writeColor(v) netcur() for _, k in ipairs({ "r", "g", "b", "a" }) do ck(v and v[k], "number", 1, "writeColor") end w("Color", 32, C(v.r, v.g, v.b, v.a)) end
function N.writeEntity(v) netcur() local rec = W2R[v] w("Entity", 48, rec) end
function N.writeMatrix(v) netcur() w("Matrix", 512, v) end
function N.writeUInt64(v) netcur() ck(v, "string", 1, "writeUInt64") w("UInt64", 64, v) end
function N.writeTable(t) netcur() ck(t, "table", 1, "writeTable") local s = S.J.encode(t) w("Table", 32 + #s * 8, S.deepcopy(t)) end
function N.writeType(v) netcur() w("Type", 64, v) end
function N.writeStream(s)
  netcur() ck(s, "string", 1, "writeStream")
  if #s == 0 then error("String is empty!", 2) end
  if #s > 64e6 then error("String is too long!", 2) end
  w("Stream", 64, s) S.unsim("net.writeStream (sent instantly)")
end
function N.abort() S.cur.netOut = nil end
function N.cancelStream() end
function N.isStreaming() return false end
function N.canWriteStream() return true end
function N.canReadStream() return true end
function N.getStreamProgress() return 1 end

local function burstRegen(inst)
  local t = R.t
  local last = inst.netBurstT or 0
  inst.netBurst = min(80000, (inst.netBurst or 80000) + (t - last) * 40000)
  inst.netBurstT = t
end
function N.getBitsLeft() local inst = S.cur burstRegen(inst) return floor(inst.netBurst) end
function N.getBytesLeft() return floor(N.getBitsLeft() / 8) end

function N.send(target, unreliable)
  local inst = S.cur
  if unreliable ~= nil then ck(unreliable, "boolean", 2, "send") end
  local m = netcur()
  if inst.isServer and target then ck(target, "table", 1, "send") end
  -- libs_sh/net.lua send: every recipient goes through Types.Player.Unwrap, which throws "Object no longer valid" for a
  -- player wrapper whose entity is gone (SF.Throw level 3 = the chip line that called net.send). The message stays started.
  if inst.isServer and target ~= nil then
    local function chk(w) local r = W2R[w] if r and not r.valid and not r.isWorld and r ~= NULLREC then error("Object no longer valid", 3) end end
    if W2R[target] then chk(target) elseif type(target) == "table" then for _, p in ipairs(target) do chk(p) end end
  end
  inst.netOut = nil
  burstRegen(inst)
  if m.bits > NETMAX then error("Net message size is too large! (Should be less than " .. NETMAX .. "): " .. m.bits, 2) end
  if m.bits > inst.netBurst then error("The net message burst limit has been exceeded.", 2) end
  inst.netBurst = inst.netBurst - m.bits
  local bytes = math.ceil(m.bits / 8)
  local st = R.report.net[m.name]
  if not st then st = { msgs = 0, bytes = 0 }; R.report.net[m.name] = st end
  st.msgs = st.msgs + 1; st.bytes = st.bytes + bytes
  R.netBytes = (R.netBytes or 0) + bytes
  local targets = {}
  if inst.isServer then
    local set
    if target ~= nil then
      set = {}
      if W2R[target] then set[W2R[target]] = true
      elseif type(target) == "table" then for _, p in pairs(target) do if W2R[p] then set[W2R[p]] = true end end end
    end
    for _, c in ipairs(R.clients) do if not set or set[c.ply] then targets[#targets + 1] = c end end
  else
    targets[1] = R.server
  end
  local at = R.t + (R.cfg.latency or 0.03)
  for _, ti in ipairs(targets) do
    R.netq[#R.netq + 1] = { at = at, to = ti, from = inst, msg = m, ply = inst.ply, unreliable = unreliable }
  end
end
function N.sendPVS(pos, unreliable) return N.send(nil, unreliable) end

function N.receive(name, fn) ck(name, "string", 1, "receive") S.cur.netRecv[name] = fn end

local function rd(kind, bits)
  local inst = S.cur
  local m = inst.netIn
  if not m then error("Can't read: no net message is being received", 3) end
  m.pos = m.pos + 1
  local item = m.msg.data[m.pos]
  if not item then
    S.warn(fmt("net '%s': read #%d (read%s) past the end of the message (only %d values written); returns a default", m.msg.name, m.pos, kind, #m.msg.data), inst, S.chipWhere(3))
    return nil
  end
  local wk = item[1]
  local same = (wk == kind) or (wk == "Bool" and kind == "Bit") or (kind == "Bool" and wk == "Bit")
  if not same then
    S.warn(fmt("net '%s': value #%d written with write%s() but read with read%s(); reads must match writes in order and type (in game this returns garbage)", m.msg.name, m.pos, wk, kind), inst, S.chipWhere(3))
    return nil
  end
  if bits and item[4] and bits ~= item[4] and (kind == "UInt" or kind == "Int") then
    S.warn(fmt("net '%s': value #%d written with %d bits but read with %d bits", m.msg.name, m.pos, item[4], bits), inst, S.chipWhere(3))
  end
  return item[2]
end
function N.readUInt(bits) return rd("UInt", bits) or 0 end
function N.readInt(bits) return rd("Int", bits) or 0 end
function N.readFloat() return rd("Float") or 0 end
function N.readDouble() return rd("Double") or 0 end
function N.readString() return rd("String") or "" end
function N.readData(len) return rd("Data") or "" end
-- GMod: ReadBool after WriteBit/1-bit uint gives v ~= 0; ReadBit after WriteBool gives 1/0
function N.readBool() local v = rd("Bool") if type(v) == "number" then return v ~= 0 end return v or false end
function N.readBit() local v = rd("Bit") if type(v) == "boolean" then return v and 1 or 0 end return v or 0 end
function N.readVector() local v = rd("Vector") return v and V(v.x, v.y, v.z) or V(0, 0, 0) end
function N.readAngle() local v = rd("Angle") return v and A(v.p, v.y, v.r) or A(0, 0, 0) end
function N.readColor() local v = rd("Color") return v and C(v.r, v.g, v.b, v.a) or C(0, 0, 0, 0) end
function N.readEntity(cb)
  local rec = rd("Entity")
  local w = rec and visible(rec, S.cur) and S.wrap(rec) or S.NULL_ENTITY()
  if cb then S.call(S.cur, "net.readEntity cb", cb, w) end
  return w
end
function N.readMatrix() return rd("Matrix") or T.newM() end
function N.readUInt64() return rd("UInt64") or "0" end
function N.readTable() local t = rd("Table") return t and S.deepcopy(t) or {} end
function N.readType() return rd("Type") end
function N.readStream(cb) local s = rd("Stream") if cb then local inst = S.cur S.call(inst, "net.readStream cb", cb, s) end end

function S.deliverNet()
  local q = R.netq
  if #q == 0 then return end
  local keep = {}
  for _, d in ipairs(q) do
    if d.at <= R.t + 1e-9 then
      local inst = d.to
      if inst.dead or d.from.left then
      elseif not inst.initialized then
        S.warn(fmt("net '%s' sent to %s before its instance initialized; it is lost (in game too). Send after the server hook 'clientinitialized'", d.msg.name, inst.name), d.from, d.msg.where)
      else
        local fn = inst.netRecv[d.msg.name]
        if fn then
          local prevIn = inst.netIn
          inst.netIn = { msg = d.msg, pos = 0 }
          S.call(inst, "net:" .. d.msg.name, fn, d.msg.bits, d.from.isServer and nil or (d.ply and S.wrap(d.ply, inst)))
          inst.netIn = prevIn
        else
          local prevIn = inst.netIn
          inst.netIn = { msg = d.msg, pos = 0 }
          S.runHook(inst, "net", d.msg.name, d.msg.bits, d.ply and S.wrap(d.ply, inst) or nil)
          inst.netIn = prevIn
          if not inst.hooks.net then
            R.netUnhandled = R.netUnhandled or {}
            local k = inst.name .. d.msg.name
            if not R.netUnhandled[k] then R.netUnhandled[k] = true; S.warn(fmt("net '%s' arrived at %s but no net.receive('%s') is registered there (message dropped)", d.msg.name, inst.name, d.msg.name), inst) end
          end
        end
      end
    else keep[#keep + 1] = d end
  end
  R.netq = keep
end

-------------------------------------------------------------------------------- wire
local WI = lib("wire")
-- port validation copied from libs_sv/wire.lua (sfTypeToWireTypeTable, WireToSF/SFToWire keys, error texts)
local WTYPES = { NORMAL = true, STRING = true, VECTOR = true, VECTOR2 = true, ANGLE = true, WIRELINK = true, ENTITY = true, TABLE = true }
local WALIAS = { N = "NORMAL", S = "STRING", V = "VECTOR", XV2 = "VECTOR2", A = "ANGLE", XWL = "WIRELINK", E = "ENTITY", T = "TABLE", NUMBER = "NORMAL" }
local function wdefault(ty)
  ty = (ty or "NORMAL"):upper()
  if ty == "STRING" then return "" elseif ty == "VECTOR" then return V(0, 0, 0) elseif ty == "ANGLE" then return A(0, 0, 0)
  elseif ty == "ENTITY" then return S.NULL_ENTITY() elseif ty == "TABLE" then return {} end
  return 0
end
local function adjust(kind, names, types)
  if #names ~= #types then error("Table lengths not equal", 3) end
  local out = {}
  for i = 1, #names do
    local name = names[i]
    if type(name) ~= "string" then error("Non-string " .. kind .. " name at index " .. i, 3) end
    if not name:match("^[%u][%a%d_]*$") then error("Invalid " .. kind .. " name: " .. name, 3) end
    local ty = types[i]
    if type(ty) ~= "string" then error("Non-string " .. kind .. " type at index " .. i, 3) end
    ty = ty:upper()
    ty = WALIAS[ty] or ty
    if not WTYPES[ty] then error("Invalid/unsupported " .. kind .. " type: " .. ty, 3) end
    out[name] = ty
  end
  return out
end
function WI.adjustInputs(names, types, descs)
  ck(names, "table", 1, "adjustInputs"); ck(types, "table", 2, "adjustInputs")
  R.wire.inputs = adjust("input", names, types)
end
function WI.adjustOutputs(names, types, descs)
  ck(names, "table", 1, "adjustOutputs"); ck(types, "table", 2, "adjustOutputs")
  R.wire.outputs = adjust("output", names, types)
  for n, ty in pairs(R.wire.outputs) do if R.wire.outVals[n] == nil then R.wire.outVals[n] = wdefault(ty) end end
end
function WI.adjustPorts(inputs, outputs)
  local function split(t, what)
    local ports, names, types = {}, {}, {}
    for n, ty in pairs(t) do
      if type(ty) == "table" then ty = ty.type end
      if type(n) ~= "string" or type(ty) ~= "string" then error(what .. " Error: Expected string string key value pairs, got a " .. T.typeName(n) .. " " .. T.typeName(ty) .. " pair.", 3) end
      ports[#ports + 1] = { n:lower(), n, ty }
    end
    table.sort(ports, function(a, b) return a[1] < b[1] end)
    for k, v in ipairs(ports) do names[k] = v[2]; types[k] = v[3] end
    return names, types
  end
  if inputs ~= nil then ck(inputs, "table", 1, "adjustPorts") R.wire.inputs = adjust("input", split(inputs, "Inputs")) end
  if outputs ~= nil then
    ck(outputs, "table", 2, "adjustPorts")
    R.wire.outputs = adjust("output", split(outputs, "Outputs"))
    for n, ty in pairs(R.wire.outputs) do if R.wire.outVals[n] == nil then R.wire.outVals[n] = wdefault(ty) end end
  end
end
function WI.getInputs() local n, t = {}, {} for k, v in pairs(R.wire.inputs) do n[#n + 1] = k t[#t + 1] = v end return n, t end
function WI.getOutputs() local n, t = {}, {} for k, v in pairs(R.wire.outputs) do n[#n + 1] = k t[#t + 1] = v end return n, t end
function WI.self() return S.wrap(R.chip) end
function WI.isConnected(name) return R.wire.connected[name] == true end
function WI.readInput(name) return R.wire.inVals[name] end
function WI.readOutput(name) return R.wire.outVals[name] end
function WI.triggerOutput(name) end
function WI.create() S.unsim("wire.create (wiring other entities)") end
function WI.delete() S.unsim("wire.delete") end
function WI.getWirelink() S.unsim("wire.getWirelink") return S.stubObject("Wirelink") end
S.implExtra = S.implExtra or {}
S.implExtra.wire = {}
function S.wirePorts()
  return setmetatable({}, {
    __index = function(_, k)
      local ty = R.wire.inputs[k]
      if not ty then
        if R.wire.outputs[k] then return R.wire.outVals[k] end
        S.warn("wire.ports." .. tostring(k) .. ": no input with that name (check adjustInputs spelling/case)", nil, S.chipWhere(3))
        return nil
      end
      local v = R.wire.inVals[k]
      if v == nil then return wdefault(ty) end
      return v
    end,
    __newindex = function(_, k, v)
      local ty = R.wire.outputs[k]
      if not ty then error("Invalid output name '" .. tostring(k) .. "' (not declared with wire.adjustOutputs)", 2) end
      if ty == "NORMAL" and type(v) ~= "number" then error("bad output value for " .. k .. " (number expected, got " .. T.typeName(v) .. ")", 2) end
      if ty == "STRING" and type(v) ~= "string" then error("bad output value for " .. k .. " (string expected, got " .. T.typeName(v) .. ")", 2) end
      R.wire.outVals[k] = v
      local hist = R.wire.hist[k]
      if not hist then hist = {}; R.wire.hist[k] = hist end
      if #hist < 2000 and (hist[#hist] == nil or hist[#hist][2] ~= v) then hist[#hist + 1] = { S.round(R.t, 3), type(v) == "number" and v or tostring(v) } end
    end,
  })
end

-------------------------------------------------------------------------------- builtins
local B = lib("builtins")
local realtype = type
function B.type(v) local mt = getmetatable(v) if realtype(mt) == "string" then return mt end return realtype(v) end
function B.chip() return S.wrap(R.chip) end
function B.owner() return S.wrap(R.owner) end
function B.player(i)
  local inst = S.cur
  if i ~= nil then local e = R.ents[i] return e and e.isPlayer and S.wrap(e) or S.NULL_ENTITY() end
  if inst.isServer then return S.wrap(R.owner) end
  return S.wrap(inst.ply)
end
function B.entity(i) ck(i, "number", 1, "entity") local e = R.ents[i] if e and visible(e, S.cur) then return S.wrap(e) end if i == 0 then return S.wrap(R.world) end return S.NULL_ENTITY() end
function B.isValid(x) if x == nil then return false end local e = W2R[x] if e then return e.valid == true end if realtype(x) == "table" and x.isValid then local ok, r = pcall(x.isValid, x) return ok and r end return false end
local clock = os.clock
local function liveTick(inst) return inst.cpuTick + (inst.callStart and ((clock() - inst.callStart) * R.cpuScale + (inst.charge or 0)) or 0) end
S.liveTick = liveTick
function B.cpuUsed() return liveTick(S.cur) end
function B.cpuAverage() local inst = S.cur return inst.cpuAvg + (liveTick(inst) - inst.cpuAvg) / R.cpuN end
function B.cpuTotalUsed() local s = 0 for _, i in ipairs(R.instances) do s = s + i.cpuTick end return s end
function B.cpuTotalAverage() local s = 0 for _, i in ipairs(R.instances) do s = s + i.cpuAvg end return s end
function B.cpuMax() return S.cur.quota end
function B.ramUsed() return collectgarbage("count") end
function B.ramAverage() return collectgarbage("count") end
function B.ramMax() return 1500000 end
function B.setSoftQuota(q) end
function B.version() return "StarfallEx " .. (R.apiCommit or "") .. " (sfsim)" end
function B.isFirstTimePredicted() return true end
function B.superuser() return false end
function B.hasPermission(perm) local p = R.cfg.permissions if p and p[perm] == false then return false end return true end
function B.setupPermissionRequest() end
function B.permissionRequestSatisfied() return true end
function B.sendPermissionRequest() end
function B.enableHud(ply, b)
  local e = ply == nil and S.cur.ply or getent(ply, "enableHud")
  if not e then error("bad argument #1 to 'enableHud' (Player expected, got nil)", 2) end
  local was = e.hud
  e.hud = b and true or false
  if was ~= e.hud then R.hudChanged = R.hudChanged or {} R.hudChanged[#R.hudChanged + 1] = e end
end
function B.getUserdata() return R.cfg.userdata or "" end
function B.setUserdata(s) R.report.userdata = s end
function B.restart() error("restart() called (sfsim stops this instance)", 2) end
function B.isnumber(v) return realtype(v) == "number" end
function B.isstring(v) return realtype(v) == "string" end
function B.isbool(v) return realtype(v) == "boolean" end
function B.istable(v) return realtype(v) == "table" end
function B.isfunction(v) return realtype(v) == "function" end
function B.localToWorld(lp, la, op, oa) return T.localToWorld(lp, la, op, oa) end
function B.worldToLocal(wp, wa, op, oa) return T.worldToLocal(wp, wa, op, oa) end
local function optnum(v, d, f) if v == nil then return d end if realtype(v) ~= "number" then error(tmis("number", v, f), 3) end return v end
function B.Vector(x, y, z)
  if realtype(x) == "number" and realtype(y) == "number" and realtype(z) == "number" then return V(x, y, z) end -- the usual call: keep it cheap
  x = optnum(x, 0, "Vector")
  z = optnum(z, y and 0 or x, "Vector")
  return V(x, optnum(y, x, "Vector"), z)
end
function B.Angle(p, y, r)
  if realtype(p) == "number" and realtype(y) == "number" and realtype(r) == "number" then return A(p, y, r) end
  p = optnum(p, 0, "Angle")
  return A(p, optnum(y, p, "Angle"), optnum(r, p, "Angle"))
end
function B.Quaternion(r, i, j, k)
  return T.newQ(optnum(r, 0, "Quaternion"), optnum(i, 0, "Quaternion"), optnum(j, 0, "Quaternion"), optnum(k, 0, "Quaternion"))
end
function B.Color(r, g, b, a)
  if realtype(r) == "string" then
    local hex = r:match("^#?(%x+)$") or error("Invalid hexadecimal color", 2)
    if #hex == 3 or #hex == 4 then hex = hex:gsub("%x", "%0%0") end
    if #hex ~= 6 and #hex ~= 8 then error("Invalid hexadecimal color length", 2) end
    local function at(i) return tonumber(hex:sub(i, i + 1), 16) end
    return C(at(1), at(3), at(5), at(7) or 255)
  end
  return C(optnum(r, 255, "Color"), optnum(g, 255, "Color"), optnum(b, 255, "Color"), optnum(a, 255, "Color"))
end
function B.Matrix(t, v)
  if t ~= nil then ck(t, "table", 1, "Matrix") end
  local m = T.newM()
  if isA(t) then m:setAngles(t)
  elseif t ~= nil then
    local o = {}
    for i = 1, 4 do for j = 1, 4 do o[(i - 1) * 4 + j] = (t[i] and t[i][j]) or ((i == j) and 1 or 0) end end
    m = T.newM(o)
  end
  if v ~= nil then m:setTranslation(ckV(v, 2, "Matrix")) end
  return m
end
local function argstr(...)
  local n = select("#", ...)
  local o = {}
  for i = 1, n do local v = select(i, ...) o[i] = tostring(v) end
  return table.concat(o, "\t")
end
local function doPrint(s)
  local inst = S.cur
  local t = R.t
  inst.printBurstT = inst.printBurstT or 0
  inst.printBurst = min(10000, inst.printBurst + (t - inst.printBurstT) * 3000); inst.printBurstT = t
  if #s > inst.printBurst then error("The print burst limit has been exceeded.", 3) end
  inst.printBurst = inst.printBurst - #s
  local p = R.report.prints
  if #p < (R.cfg.max_prints or 300) then p[#p + 1] = { S.round(t, 2), inst.name, s } end
  R.allPrints = R.allPrints or {}
  if #R.allPrints < 5000 then R.allPrints[#R.allPrints + 1] = s end
end
function B.print(...)
  local parts = {}
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if getmetatable(v) == "Color" then -- colored print: SF print(Color, "text", ...)
    else parts[#parts + 1] = tostring(v) end
  end
  doPrint(table.concat(parts, "\t"))
end
B.printConsole = function(...) doPrint(argstr(...)) end
B.printMessage = function(kind, s) doPrint(tostring(s)) end
B.printHud = function(ply, ...) doPrint(argstr(...)) end
function B.printTable(t, ind, done)
  ind = ind or 0; done = done or {}
  done[t] = true
  for k, v in pairs(t) do
    if realtype(v) == "table" and not done[v] and getmetatable(v) == nil then doPrint(string.rep("\t", ind) .. tostring(k) .. ":") B.printTable(v, ind + 1, done)
    else doPrint(string.rep("\t", ind) .. tostring(k) .. "\t=\t" .. tostring(v)) end
  end
end
-- SF builtins: throw = SF.Throw(msg, 1 + level, uncatchable); error = SF.Throw(msg, 1 + level, false, msg)
function B.throw(msg, level, uncatchable) rawerror(S.makeSFError(msg, 1 + (level or 1) + 1, uncatchable), 0) end
function B.error(msg, level)
  local e = S.makeSFError(msg, (level == 0) and 0 or (1 + (level or 1) + 1), false, msg)
  if level == 0 then e.message = type(msg) == "string" and msg or "(error object is not a string)" end
  rawerror(e, 0)
end
function B.assert(c, msg, ...) if not c then rawerror(msg or "assertion failed!", 2) end return c, msg, ... end
function B.try(fn, catch) local ok, e = pcall(fn) if not ok and catch then catch(realtype(e) == "table" and e or { message = e }) end end
-- SF pcall / xpcall: the chip's own error(msg) comes back as msg; other SF errors as a plain copy
-- (instance.Sanitize); Lua runtime errors as strings; uncatchable errors and CPU kills pass through
local function sfCaught(e)
  local inst = S.cur
  if inst and inst.cpuKilled then rawerror(e, 0) end
  if S.isSFError(e) then
    if e.userdata ~= nil then return e.userdata end
    if e.uncatchable then rawerror(e, 0) end
    return { message = e.message, file = e.file, line = e.line, traceback = e.traceback, uncatchable = e.uncatchable }
  end
  if type(e) == "table" and e.sfthrow and e.uncatchable then rawerror(e, 0) end
  return e
end
local function pack2(...) return select("#", ...), { ... } end
function B.pcall(f, ...)
  local n, r = pack2(pcall(f, ...))
  if r[1] then return unpack(r, 1, n) end
  return false, sfCaught(r[2])
end
function B.xpcall(f, cb, ...)
  local tb
  local n, r = pack2(S.xpcall(f, function(e) tb = debug.traceback(tostring(e), 2) return e end, ...))
  if r[1] then return unpack(r, 1, n) end
  return false, cb(sfCaught(r[2]), tb)
end
B.pairs = pairs
B.ipairs = ipairs
B.next = next
B.select = select
if math.type then
  B.tostring = function(v) if math.type(v) == "float" and v == floor(v) and abs(v) < 2^53 then return fmt("%d", v) end return tostring(v) end
else B.tostring = tostring end
B.tonumber = tonumber
B.unpack = unpack
B.rawget = rawget
B.rawset = rawset
B.rawequal = rawequal
function B.setmetatable(t, mt) if getmetatable(t) ~= nil and realtype(getmetatable(t)) == "string" then error("cannot change a protected metatable", 2) end return setmetatable(t, mt) end
function B.getmetatable(t) if realtype(t) == "string" then return nil end return getmetatable(t) end
function B.sortedPairs(t) local keys = {} for k in pairs(t) do keys[#keys + 1] = k end table.sort(keys, function(a, b) return tostring(a) < tostring(b) end) local i = 0 return function() i = i + 1 local k = keys[i] if k ~= nil then return k, t[k] end end end
function B.loadstring(src, name, env)
  local inst = S.cur
  -- SF: CompileString(code, "SF:" .. (identifier or "=(load)"))
  local fn, err = S.loadchunk(S.P.glua(src), "@SF:" .. (name or "=(load)"), env or inst.env)
  if not fn then return nil, err end
  return fn
end
function B.getScripts() local o = {} for k, f in pairs(R.files) do o[k] = f.src end return o, R.entry end
function B.getScript() return R.files[R.entry].src end
function B.concmd() S.unsim("concmd (runs a console command in game)") end
function B.crc(s) local h = 0 for i = 1, #s do h = (h * 31 + s:byte(i)) % 4294967296 end return tostring(h) end
function B.getLibraries() local o = {} for k in pairs(API.libs) do o[#o + 1] = k end return o end
function B.getMethods(name) return S.methodsFor(name, S.cur.isServer) end
function B.setName(n) R.chipName = n end
function B.setAuthor(n) R.chipAuthor = n end
function B.eyePos() return E.getEyePos(S.wrap(S.cur.ply)) end
function B.eyeAngles() return E.getEyeAngles(S.wrap(S.cur.ply)) end
function B.eyeVector() return S.cur.ply.eye:getForward() end
B.class = dofile(S.DIR .. "middleclass.lua")

-- require / dofile with SF semantics (path must be declared by --@include somewhere)
local function callerFile()
  for l = 3, 30 do
    local info = debug.getinfo(l, "S")
    if not info then break end
    local src = info.source and info.source:match("^@SF:(.*)$")
    if src and R.files[src] then return src end
  end
  return R.entry
end
local function included(path)
  return R.included[path] == true
end
local function loadModule(path, from, ...)
  local inst = S.cur
  local file = S.resolvePath(path, from)
  if not file or not included(file) then
    error("Can't find file '" .. tostring(path) .. "' (did you forget to --@include it? includes: " .. table.concat(R.includeList, ", ") .. ")", 3)
  end
  local fn, realm = S.runFile(inst, file)
  if not fn then error("File '" .. file .. "' is " .. realm .. "-only (it has a realm directive); guard the require with if " .. (realm == "server" and "SERVER" or "CLIENT"), 3) end
  return fn(...)
end
function B.require(path, ...)
  ck(path, "string", 1, "require")
  local inst = S.cur
  local from = callerFile()
  local file = S.resolvePath(path, from) or path
  if inst.required[file] ~= nil then return inst.required[file] end
  local r = loadModule(path, from, ...)
  if r == nil then r = true end
  inst.required[file] = r
  return r
end
function B.dofile(path, ...) ck(path, "string", 1, "dofile") return loadModule(path, callerFile(), ...) end
function B.requiredir(dir, loadpriority)
  local from = callerFile()
  local o = {}
  local base = S.resolvePath(dir, from) or dir
  for path in pairs(R.files) do
    if path:sub(1, #dir) == dir or path:match("^" .. (from:match("^(.*/)") or "") .. dir:gsub("%p", "%%%0")) then
      if included(path) then o[path] = B.require("/" .. path) end
    end
  end
  return o
end
function B.dodir(dir) return B.requiredir(dir) end

-------------------------------------------------------------------------------- math / string / table extras
local M = lib("math")
for k, v in pairs(math) do if API.libs.math.fn[k] then M[k] = v end end
M.atan = function(y, x) if x then return (math.atan2 or math.atan)(y, x) end return math.atan(y) end
M.pow = math.pow or function(a, b) return a ^ b end
M.log10 = math.log10 or function(x) return math.log(x, 10) end
M.ldexp = math.ldexp or function(m, e) return m * 2 ^ e end
M.cosh = math.cosh or function(x) return (math.exp(x) + math.exp(-x)) / 2 end
M.sinh = math.sinh or function(x) return (math.exp(x) - math.exp(-x)) / 2 end
M.tanh = math.tanh or function(x) local a, b = math.exp(x), math.exp(-x) return (a - b) / (a + b) end
M.fmod = math.fmod
M.frexp = math.frexp or function(x) if x == 0 then return 0, 0 end local e = math.floor(math.log(abs(x), 2)) + 1 return x / 2 ^ e, e end
function M.clamp(v, lo, hi) ck(v, "number", 1, "clamp") return min(max(v, lo), hi) end
function M.round(v, d) local m = 10 ^ (d or 0) return floor(v * m + 0.5) / m end
function M.lerp(t, a, b) return a + (b - a) * t end
function M.lerpVector(t, a, b) return a + (b - a) * t end
function M.lerpAngle(t, a, b) return A(a.p + M.angleDifference(b.p, a.p) * t, a.y + M.angleDifference(b.y, a.y) * t, a.r + M.angleDifference(b.r, a.r) * t) end
function M.normalizeAngle(a) return (a + 180) % 360 - 180 end
function M.angleDifference(a, b) local d = (a - b + 180) % 360 - 180 return d end
function M.approach(cur, target, inc) inc = abs(inc) if cur < target then return min(cur + inc, target) end return max(cur - inc, target) end
function M.approachAngle(cur, target, inc) local d = M.angleDifference(target, cur) return M.approach(cur, cur + d, inc) end
function M.remap(v, a, b, c, d) return c + (v - a) * (d - c) / (b - a) end
function M.rand(a, b) return a + (b - a) * math.random() end
function M.random(a, b) if a == nil then return math.random() end if b == nil then return math.random(floor(a)) end return math.random(floor(a), floor(b)) end
function M.sign(x) return x > 0 and 1 or (x < 0 and -1 or 0) end
function M.truncate(x, d) local m = 10 ^ (d or 0) local v = x * m return (v < 0 and math.ceil(v) or floor(v)) / m end
function M.distance(x1, y1, x2, y2) return sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) end
function M.timeFraction(s, e, c) return (c - s) / (e - s) end
function M.factorial(n) local r = 1 for i = 2, n do r = r * i end return r end
function M.mean(...) local t = { ... } local s = 0 for _, v in ipairs(t) do s = s + v end return s / #t end
function M.sharedRandom(name, mn, mx) return mn + (mx - mn) * 0.5 end
function M.easeInOut(t) return t * t * (3 - 2 * t) end
function M.easeInQuad(t) return t * t end
function M.easeOutQuad(t) return 1 - (1 - t) * (1 - t) end
function M.easeInOutQuad(t) return t < 0.5 and 2 * t * t or 1 - (-2 * t + 2) ^ 2 / 2 end
function M.easeInCubic(t) return t * t * t end
function M.easeOutCubic(t) return 1 - (1 - t) ^ 3 end
function M.easeInOutCubic(t) return t < 0.5 and 4 * t * t * t or 1 - (-2 * t + 2) ^ 3 / 2 end
function M.easeInSine(t) return 1 - math.cos(t * math.pi / 2) end
function M.easeOutSine(t) return math.sin(t * math.pi / 2) end
function M.easeInOutSine(t) return -(math.cos(math.pi * t) - 1) / 2 end
function M.easeOutBack(t) local c1 = 1.70158 local c3 = c1 + 1 return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2 end
function M.easeOutElastic(t) if t == 0 or t == 1 then return t end return 2 ^ (-10 * t) * math.sin((t * 10 - 0.75) * (2 * math.pi) / 3) + 1 end
function M.easeOutBounce(t) local n1, d1 = 7.5625, 2.75 if t < 1 / d1 then return n1 * t * t elseif t < 2 / d1 then t = t - 1.5 / d1 return n1 * t * t + 0.75 elseif t < 2.5 / d1 then t = t - 2.25 / d1 return n1 * t * t + 0.9375 end t = t - 2.625 / d1 return n1 * t * t + 0.984375 end
function M.bezierVector(t, a, b, c) return a * ((1 - t) ^ 2) + b * (2 * (1 - t) * t) + c * (t * t) end
function M.bezierVectorCubic(t, a, b, c, d) return a * ((1 - t) ^ 3) + b * (3 * (1 - t) ^ 2 * t) + c * (3 * (1 - t) * t * t) + d * (t ^ 3) end
M.slerpQuaternion, M.nlerpQuaternion = T.slerpQuaternion, T.nlerpQuaternion
function M.intToBin(n) local s = "" n = floor(n) repeat s = (n % 2) .. s n = floor(n / 2) until n == 0 return s end
function M.binToInt(s) return tonumber(s, 2) end

local St = lib("string")
for k, v in pairs(string) do if API.libs.string.fn[k] then St[k] = v end end
-- SF's pattern complexity guard (sflib.lua checkregex): each + - * extender cuts the
-- allowed #data * pattern size; over the limit SF throws "Regex is too complex!"
local REGEX_LIMITS = { [0] = 50000000, 15000, 500, 150, 70, 40 }
local function checkregex(data, pattern)
  if type(data) ~= "string" or type(pattern) ~= "string" then return end
  local stripped, nrepl = string.gsub(pattern, "%%.", "")
  local nrepl2
  stripped, nrepl2 = string.gsub(stripped, "%[.-%]", "")
  stripped = string.gsub(stripped, "[()]", "")
  local n = 0 for _ in string.gmatch(stripped, "[%+%-%*]") do n = n + 1 end
  local msg
  if n <= #REGEX_LIMITS then
    if #data * (#stripped + nrepl - n + nrepl2) <= REGEX_LIMITS[n] then return end
    msg = n .. " ext search length too long (" .. REGEX_LIMITS[n] .. " max)"
  else msg = "too many extenders" end
  error("Regex is too complex! " .. msg, 3)
end
do
  local sfind, smatch, sgmatch, sgsub = string.find, string.match, string.gmatch, string.gsub
  St.find = function(data, pattern, start, plain) if not plain then checkregex(data, pattern) end return sfind(data, pattern, start, plain) end
  St.match = function(data, pattern, start) checkregex(data, pattern) return smatch(data, pattern, start) end
  St.gmatch = function(data, pattern) checkregex(data, pattern) return sgmatch(data, pattern) end
  St.gsub = function(data, pattern, repl, max) checkregex(data, pattern) return sgsub(data, pattern, repl, max) end
end
function St.rep(s, n, sep)
  n = floor(n)
  if n * #s > 64e6 then error("string.rep: result too large", 2) end
  if sep and sep ~= "" and n > 1 then return string.rep(s .. sep, n - 1) .. s end
  return string.rep(s, n)
end
function St.explode(sep, str, pattern)
  local o = {}
  if pattern then checkregex(str, sep) end
  if sep == "" then for i = 1, #str do o[i] = str:sub(i, i) end return o end
  local pos = 1
  while true do
    local a, b = str:find(sep, pos, not pattern)
    if not a then o[#o + 1] = str:sub(pos) break end
    o[#o + 1] = str:sub(pos, a - 1)
    pos = b + 1
  end
  return o
end
function St.split(str, sep) return St.explode(sep, str) end
function St.trim(s, c) c = c and c:gsub("%p", "%%%0") or "%s" return (s:gsub("^[" .. c .. "]+", ""):gsub("[" .. c .. "]+$", "")) end
function St.trimLeft(s, c) c = c and c:gsub("%p", "%%%0") or "%s" return (s:gsub("^[" .. c .. "]+", "")) end
function St.trimRight(s, c) c = c and c:gsub("%p", "%%%0") or "%s" return (s:gsub("[" .. c .. "]+$", "")) end
function St.startsWith(s, p) return s:sub(1, #p) == p end
function St.endsWith(s, p) return p == "" or s:sub(-#p) == p end
function St.left(s, n) return s:sub(1, n) end
function St.right(s, n) return s:sub(-n) end
function St.replace(s, a, b) local o, pos = {}, 1 if a == "" then return s end while true do local i, j = s:find(a, pos, true) if not i then o[#o + 1] = s:sub(pos) break end o[#o + 1] = s:sub(pos, i - 1) o[#o + 1] = b pos = j + 1 end return table.concat(o) end
function St.toTable(s) local o = {} for i = 1, #s do o[i] = s:sub(i, i) end return o end
function St.comma(n) local s = tostring(floor(n)) local r repeat s, r = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until r == 0 return s end
function St.niceSize(b) if b < 1024 then return b .. " Bytes" elseif b < 1048576 then return fmt("%.2f KB", b / 1024) end return fmt("%.2f MB", b / 1048576) end
function St.formattedTime(sec, f) local h, m, s, ms = floor(sec / 3600), floor(sec / 60) % 60, floor(sec) % 60, floor((sec % 1) * 100) if f then return fmt(f, m, s, ms) end return { h = h, m = m, s = s, ms = ms } end
function St.toMinutesSeconds(sec) return fmt("%02d:%02d", floor(sec / 60), floor(sec) % 60) end
function St.toHoursMinutesSeconds(sec) return floor(sec / 3600), floor(sec / 60) % 60, floor(sec) % 60 end
function St.patternSafe(s) return (s:gsub("[%-%.%+%[%]%(%)%$%^%%%?%*]", "%%%0")) end
function St.javascriptSafe(s) return (s:gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("'", "\\'"):gsub('"', '\\"')) end
function St.getExtensionFromFilename(p) return p:match("%.([^%.]+)$") end
function St.getFileFromFilename(p) return p:match("[\\/]([^/\\]+)$") or p end
function St.getPathFromFilename(p) return p:match("^(.*[/\\])[^/\\]-$") or "" end
function St.stripExtension(p) return (p:gsub("%.[^%.]+$", "")) end
function St.setChar(s, i, c) return s:sub(1, i - 1) .. c .. s:sub(i + 1) end
function St.fromColor(c) return fmt("%d %d %d %d", c.r, c.g, c.b, c.a) end
function St.toColor(s) local r, g, b, a = s:match("(%d+) (%d+) (%d+) (%d+)") return C(tonumber(r) or 255, tonumber(g) or 255, tonumber(b) or 255, tonumber(a) or 255) end
function St.normalizePath(p) return p end
function St.utf8len(s) local _, n = s:gsub("[^\128-\191]", "") return n end
function St.utf8char(...) local o = {} for i, cp in ipairs({ ... }) do if cp < 128 then o[i] = string.char(cp) elseif cp < 2048 then o[i] = string.char(192 + floor(cp / 64), 128 + cp % 64) else o[i] = string.char(224 + floor(cp / 4096), 128 + floor(cp / 64) % 64, 128 + cp % 64) end end return table.concat(o) end
function St.dump() error("string.dump is not allowed", 2) end
-- string methods available on string values (("x"):explode() etc.)
local smeta = getmetatable("")
local sidx = {}
for k, v in pairs(string) do sidx[k] = v end
for k, v in pairs(St) do sidx[k] = v end
-- the metatable is shared with sfsim's own engine code, so method calls (s:match) keep the
-- raw functions; the regex guard applies to the chip's string.* library only
sidx.find, sidx.match, sidx.gmatch, sidx.gsub = string.find, string.match, string.gmatch, string.gsub
smeta.__index = sidx

local Tb = lib("table")
for k, v in pairs(table) do if API.libs.table.fn[k] then Tb[k] = v end end
Tb.maxn = table.maxn or function(t) local m = 0 for k in pairs(t) do if type(k) == "number" and k > m then m = k end end return m end
function S.deepcopy(t, seen)
  if type(t) ~= "table" then return t end
  local mt = getmetatable(t)
  if mt == "Vector" then return V(t.x, t.y, t.z) elseif mt == "Angle" then return A(t.p, t.y, t.r) elseif mt == "Color" then return C(t.r, t.g, t.b, t.a) end
  if type(mt) == "string" then return t end
  seen = seen or {}
  if seen[t] then return seen[t] end
  local o = {}; seen[t] = o
  for k, v in pairs(t) do o[S.deepcopy(k, seen)] = S.deepcopy(v, seen) end
  return o
end
Tb.copy = function(t) return S.deepcopy(t) end
function Tb.count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
function Tb.hasValue(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
function Tb.keyFromValue(t, v) for k, x in pairs(t) do if x == v then return k end end end
function Tb.keysFromValue(t, v) local o = {} for k, x in pairs(t) do if x == v then o[#o + 1] = k end end return o end
function Tb.getKeys(t) local o = {} for k in pairs(t) do o[#o + 1] = k end return o end
function Tb.isEmpty(t) return next(t) == nil end
function Tb.empty(t) for k in pairs(t) do t[k] = nil end end
function Tb.add(a, b) for _, v in ipairs(b) do a[#a + 1] = v end return a end
function Tb.merge(a, b) for k, v in pairs(b) do if type(v) == "table" and type(a[k]) == "table" then Tb.merge(a[k], v) else a[k] = v end end return a end
function Tb.inherit(a, b) for k, v in pairs(b) do if a[k] == nil then a[k] = v end end a.BaseClass = b return a end
function Tb.random(t) local keys = Tb.getKeys(t) local k = keys[math.random(#keys)] return t[k], k end
function Tb.removeByValue(t, v) for i, x in ipairs(t) do if x == v then table.remove(t, i) return i end end return false end
function Tb.reverse(t) local o = {} for i = #t, 1, -1 do o[#o + 1] = t[i] end return o end
function Tb.isSequential(t) local i = 0 for _ in pairs(t) do i = i + 1 if t[i] == nil then return false end end return true end
function Tb.sortByMember(t, m, asc) table.sort(t, function(a, b) if asc then return a[m] < b[m] end return a[m] > b[m] end) return t end
function Tb.sortDesc(t) table.sort(t, function(a, b) return a > b end) return t end
function Tb.sortByKey(t, desc) local k = Tb.getKeys(t) table.sort(k, function(a, b) if desc then return t[a] < t[b] end return t[a] > t[b] end) return k end
function Tb.shuffle(t) for i = #t, 2, -1 do local j = math.random(i) t[i], t[j] = t[j], t[i] end return t end
function Tb.forceInsert(t, v) t = t or {} t[#t + 1] = v return t end
function Tb.clearKeys(t) local o = {} for _, v in pairs(t) do o[#o + 1] = v end return o end
function Tb.toString(t) return S.J.encode(t) end
function Tb.lowerKeyNames(t) local o = {} for k, v in pairs(t) do o[type(k) == "string" and k:lower() or k] = v end return o end
function Tb.collapseKeyValue(t) local o = {} for _, kv in ipairs(t) do o[kv.Key] = kv.Value end return o end
function Tb.copyFromTo(a, b) for k in pairs(b) do b[k] = nil end for k, v in pairs(a) do b[k] = v end end
function Tb.getWinningKey(t) local bk, bv for k, v in pairs(t) do if not bv or v > bv then bk, bv = k, v end end return bk end
function Tb.address(t) return tostring(t):match("0x%x+") or tostring(t) end

local JS = lib("json")
function JS.encode(t, pretty)
  ck(t, "table", 1, "encode")
  local ok, r = pcall(S.J.sfEncode, t, pretty)
  if not ok then error(r, 2) end
  return r
end
-- SF hands the nil that util.JSONToTable gives for bad text to a table copy, which raises this
function JS.decode(s, ignoreConversions)
  ck(s, "string", 1, "decode")
  return S.J.sfDecode(s, ignoreConversions, V, A) or error("table index is nil (the text is not a JSON object or array)", 2)
end

local BT = lib("bit")
if bit then for k, v in pairs(bit) do if API.libs.bit and API.libs.bit.fn[k] then BT[k] = v end end
elseif bit32 then BT.band, BT.bor, BT.bxor, BT.bnot, BT.lshift, BT.rshift, BT.arshift = bit32.band, bit32.bor, bit32.bxor, bit32.bnot, bit32.lshift, bit32.rshift, bit32.arshift
else
  local ok, f = pcall(load, "return { band=function(a,b) return a & b end, bor=function(a,b) return a | b end, bxor=function(a,b) return a ~ b end, bnot=function(a) return ~a end, lshift=function(a,n) return (a << n) & 0xffffffff end, rshift=function(a,n) return (a & 0xffffffff) >> n end, arshift=function(a,n) return a >> n end }")
  if ok and f then local t = f() for k, v in pairs(t) do BT[k] = function(...) local args = { ... } for i = 1, #args do args[i] = math.floor(args[i]) end return v(unpack(args)) end end end
end

-- SF coroutine library (libs_sh/coroutine.lua): resume is NOT protected and returns only the yielded values
local CO = lib("coroutine")
local coMeta = { __metatable = "thread", __tostring = function() return "thread" end }
local coByThread = setmetatable({}, { __mode = "k" })
local function createCo(func)
  local wrapped = coroutine.wrap(function()
    local thread = coroutine.running()
    local function cleanup(...) local w = coByThread[thread] if w then w.func = nil w.thread = nil end return ... end
    return cleanup(func(coroutine.yield(thread)))
  end)
  local thread = wrapped()
  local w = setmetatable({ thread = thread, func = wrapped }, coMeta)
  coByThread[thread] = w
  return wrapped, w
end
function CO.create(f) ck(f, "function", 1, "create") local _, w = createCo(f) return w end
function CO.wrap(f) ck(f, "function", 1, "wrap") local fn = createCo(f) return fn end
function CO.resume(w, ...) local func = rawget(w, "func") if func == nil then error("cannot resume dead coroutine", 2) end return func(...) end
function CO.yield(...) local th = coroutine.running() if th and coByThread[th] then return coroutine.yield(...) end error("attempt to yield across C-call boundary", 2) end
function CO.status(w) local th = rawget(w, "thread") if th == nil then return "dead" end return coroutine.status(th) end
function CO.running() return coByThread[coroutine.running() or false] end
function CO.isyieldable() local th = coroutine.running() return th ~= nil and coByThread[th] ~= nil end
function CO.wait(d) local th = coroutine.running() if not (th and coByThread[th]) then error("attempt to yield across C-call boundary", 2) end local untilT = R.t + d repeat coroutine.yield() until R.t >= untilT end

local OS = lib("os")
function OS.time(t) return os.time(t) end
function OS.clock() return R.t end
function OS.date(f, t) return os.date(f, t) end
function OS.difftime(a, b) return a - b end

-------------------------------------------------------------------------------- game / input
local G = lib("game")
function G.getMap() return R.cfg.map or "gm_construct" end
function G.getWorld() return S.wrap(R.world) end
function G.getTickInterval() return R.dtServer end
function G.getRealTickInterval() return R.dtServer end
function G.getTickCount() return R.tick end
function G.getMaxPlayers() return 32 end
function G.isSinglePlayer() return false end
function G.isDedicated() return true end
function G.isLan() return false end
function G.getHostname() return "sfsim" end
function G.getActiveGamemode() return { name = "sandbox", title = "Sandbox" } end
function G.getTimeScale() return 1 end
function G.serverFrameTime() return R.dtServer, 0 end
function G.realFrameTime() return R.dtClient end
function G.physicsFrameTime() return R.dtServer end
function G.hasFocus() return true end
function G.modelExists(m) return true end
function G.isMounted() return true end
function G.isPauseMenuVisible() return false end

local IN = lib("input")
function IN.isKeyDown(k) local ply = S.cur.ply return ply and ply.clientKeys[k] == true end
function IN.isMouseDown(k) return IN.isKeyDown(k) end
function IN.isShiftDown() return IN.isKeyDown(KEY.LSHIFT or 79) end
function IN.isControlDown() return IN.isKeyDown(KEY.LCONTROL or 83) end
function IN.getCursorPos() local ply = S.cur.ply local c = ply and ply.hudCursor return c and c[1] or 0, c and c[2] or 0 end
function IN.setCursorPos(x, y) local ply = S.cur.ply if ply then ply.hudCursor = { x, y } end end
function IN.getCursorVisible() return S.cur.ply and S.cur.ply.cursorEnabled == true end
function IN.enableCursor(b) if S.cur.ply then S.cur.ply.cursorEnabled = b end end
function IN.lockControls(b) local ply = S.cur.ply if ply then ply.locked = b end end
function IN.canLockControls() return true end
function IN.isControlLocked() return S.cur.ply and S.cur.ply.locked == true end
function IN.isGameUIVisible() return false end
function IN.getKeyName(k) for n, v in pairs(KEY) do if v == k then return n end end return "" end
function IN.lookupBinding(b) return nil end
function IN.lookupKeyBinding(k) return nil end
function IN.screenToVector(x, y) return S.cur.ply.eye:getForward() end
function IN.selectWeapon() end
function IN.getAnalogValue() return 0 end

-------------------------------------------------------------------------------- env hook: per-instance values that need instance context
function S.onInstance(inst)
  inst.env.wire = inst.env.wire or nil
  if inst.isServer and inst.env.wire then inst.env.wire.ports = S.wirePorts() end
end

function S.onRunStart(run)
  R = run
end

-- key name helpers for scenario events
S.KEY, S.IN_KEY = KEY, IN_KEY
end
