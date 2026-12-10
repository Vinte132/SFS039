-- sfsim rules layer: StarfallEx rules that fail in game but are easy to miss in a simulator.
--   permission requests, burst and count limits (sounds, effects, bones, meshes, http, clips),
--   an in-memory data/sf_filedata file system per player, and scripted http responses.
-- Every number and message here is copied from StarfallEx source (see the file:line notes).
-- GMod file behaviour (no folder creation on write, extension whitelist, case-insensitive paths,
-- ReadLine keeps the newline, Size/Time of a missing file = 0, folder rename, non-empty folder
-- delete does nothing) was measured on a real srcds on 2026-11-14.
return function(S)
local rawerror = error
local error = S.sfError -- library errors are SF error objects (SF.Throw)
local T, API = S.T, S.API
local impl, implType = S.impl, S.implType
local fmt, type, pairs, ipairs, tostring, getmetatable, setmetatable = string.format, type, pairs, ipairs, tostring, getmetatable, setmetatable
local min, max, floor = math.min, math.max, math.floor
local unpack = unpack or table.unpack
local function lib(n) impl[n] = impl[n] or {} return impl[n] end
local function typ(n) implType[n] = implType[n] or {} return implType[n] end
local R
local prevStart = S.onRunStart
function S.onRunStart(run) if prevStart then prevStart(run) end R = run end

local function ck(v, t, n, f)
  if type(v) ~= t then error(fmt("bad argument #%d to '%s' (%s expected, got %s)", n, f, t, T.typeName(v)), 3) end
  return v
end
local function later(dt, fn) R.pending[#R.pending + 1] = { t = R.t + dt, run = fn } end

-------------------------------------------------------------------------------- burst / count limits (sflib.lua BurstObject, LimitObject)
-- scenario overrides: "bursts": {"emitSound": [rate, max]}, "limits": {"sounds": 20}
local function Burst(name, label, rate0, max0, perFrame)
  local B = {}
  local function get()
    local inst = S.cur
    local bs = inst.bursts
    if not bs then bs = {}; inst.bursts = bs end
    local o = R.cfg.bursts and R.cfg.bursts[name]
    local rate, maxv = o and o[1] or rate0, o and o[2] or max0
    local b = bs[name]
    if not b then b = { v = maxv, t = R.t }; bs[name] = b end
    local dt = R.t - b.t
    if perFrame then dt = dt / R.dtClient end
    b.v = min(maxv, b.v + dt * rate); b.t = R.t
    return b
  end
  function B.check() return get().v end
  function B.use(n)
    local b = get()
    if b.v - n < 0 then error("The " .. label .. " burst limit has been exceeded.", 3) end
    b.v = b.v - n
    b.low = min(b.low or b.v, b.v)
  end
  return B
end
local function Limit(name, label, max0)
  local L = {}
  local function counts(inst)
    inst = inst or S.cur
    local c = inst.counts
    if not c then c = {}; inst.counts = c end
    return c
  end
  local function mx() return (R.cfg.limits and R.cfg.limits[name]) or max0 end
  L.max = mx
  function L.use(n)
    local c = counts()
    local new = (c[name] or 0) + n
    if new > mx() then error("The " .. label .. " limit has been reached. (" .. mx() .. ")", 3) end
    c[name] = new
    local pk = S.cur.countPeaks
    if not pk then pk = {}; S.cur.countPeaks = pk end
    if new > (pk[name] or 0) then pk[name] = new end
  end
  function L.checkuse(n)
    if (counts()[name] or 0) + n > mx() then error("The " .. label .. " limit has been reached. (" .. mx() .. ")", 3) end
  end
  function L.left() return mx() - (counts()[name] or 0) end
  function L.free(n, inst) local c = counts(inst) c[name] = max(0, (c[name] or 0) - n) end
  return L
end

-------------------------------------------------------------------------------- permission requests (permissions/core.lua, builtins.lua)
local B = lib("builtins")
function B.hasPermission(perm, obj)
  ck(perm, "string", 1, "hasPermission")
  if not S.PERMS.privs[perm] and next(S.PERMS.privs) then error("Permission doesn't exist", 2) end
  return S.permCheck(S.cur, perm)
end
function S.grantPermissions(inst, on)
  local req = inst.permReq
  if not req then return end
  inst.permOver = inst.permOver or {}
  for k in pairs(req) do inst.permOver[k] = on and true or nil end
  if inst.initialized and not inst.dead then S.runHook(inst, "permissionrequest") end
end
function B.setupPermissionRequest(perms, desc, showOnUse)
  ck(desc, "string", 2, "setupPermissionRequest")
  ck(perms, "table", 1, "setupPermissionRequest")
  if #desc > 400 then error("Description too long.", 2) end
  local over = {}
  for i = 1, #perms do
    local v = perms[i]
    if type(v) == "string" then
      local p = S.PERMS.privs[v]
      if not p then error("Invalid permission name: " .. v, 2) end
      if not p.cl then error("Only client controlled permissions are requestable: " .. v, 2) end
      over[v] = true
    end
  end
  local inst = S.cur
  inst.permReq = over
  -- who accepts: "owner" (default: the owner accepts the dialog after 0.3 s), "all", "none";
  -- or script it with the scenario event {"t":1, "grant":true, "player":2}
  local mode = R.cfg.grant_permissions
  if mode == nil then mode = "owner" end
  if mode == "all" or mode == true or (mode == "owner" and inst.isOwner) then
    later(0.3, function() if inst.permReq == over then S.grantPermissions(inst, true) end end)
  end
end
function B.permissionRequestSatisfied()
  local inst = S.cur
  if not inst.permReq then error("There is no permission request", 2) end
  for k in pairs(inst.permReq) do if not (inst.permOver and inst.permOver[k]) then return false end end
  return true
end
do
  local old = B.enableHud
  function B.enableHud(ply, active)
    local inst = S.cur
    if not inst.isServer and active and not S.permCheck(inst, "enablehud") then
      error("Player must be sitting in owner's vehicle or be owner of the chip!", 2)
    end
    return old(ply, active)
  end
end

-------------------------------------------------------------------------------- sounds (libs_sh/sound.lua, entities.lua, sflib.lua CheckSound)
local soundBurst = Burst("sounds", "sounds", 10, 5)
local soundCount = Limit("sounds", "sounds", 20)
local emitBurst = Burst("emitSound", "emitsound", 180, 200)
local function checkSound(path)
  if #path > 260 then error("Sound path too long!", 3) end
  if path:match("[\"?']") then error("Sound path contains invalid characters!", 3) end
  local flags, cp = path:match("^([^%w_/%.]*)(.*)")
  if #flags > 2 or flags:match("[^@#<>%^%)]") then error("Invalid sound flags! " .. flags, 3) end
  S.GD.check("sound", cp)
  local inst = S.cur
  local u = inst.uniqueSounds
  if not u then u = {}; inst.uniqueSounds = u; inst.uniqueSoundN = 0 end
  if not u[cp] then
    if inst.uniqueSoundN >= (R.cfg.limits and R.cfg.limits.sounds_unique or 200) then error("The unique sounds limit has been reached.", 3) end
    u[cp] = true; inst.uniqueSoundN = inst.uniqueSoundN + 1
  end
end
local SOUNDS = setmetatable({}, { __mode = "k" })
local SD = lib("sound")
function SD.create(ent, path, nofilter)
  ck(path, "string", 2, "sound.create")
  if nofilter ~= nil then ck(nofilter, "boolean", 3, "sound.create") end
  checkSound(path)
  S.getent(ent, "sound.create")
  soundBurst.use(1)
  soundCount.use(1)
  S.unsim("sound.create (audio)")
  local o = S.stubObject("Sound")
  SOUNDS[o] = S.cur
  return o
end
function SD.canCreate() return soundCount.left() > 0 and soundBurst.check() >= 1 end
function SD.soundsLeft() return min(soundCount.left(), soundBurst.check()) end
function SD.emitSound(snd, pos, lvl, pitch, volume, channel, dsp, nofilter)
  ck(snd, "string", 1, "sound.emitSound")
  if nofilter ~= nil then ck(nofilter, "boolean", 8, "sound.emitSound") end
  checkSound(snd)
  if getmetatable(pos) ~= "Vector" then error("bad argument #2 to 'sound.emitSound' (Vector expected, got " .. T.typeName(pos) .. ")", 2) end
  emitBurst.use(1)
  S.unsim("sound.emitSound (audio)")
end
function SD.canEmitSound() return emitBurst.check() >= 1 end
function SD.emitSoundsLeft() return emitBurst.check() end
local SND = typ("Sound")
function SND.destroy(self)
  local inst = SOUNDS[self]
  if inst then SOUNDS[self] = nil; soundCount.free(1, inst) end
end
do
  local E = typ("Entity")
  local old = E.emitSound
  function E.emitSound(self, snd, lvl, pitch, volume, channel, dsp, nofilter)
    ck(snd, "string", 1, "emitSound")
    if nofilter ~= nil then ck(nofilter, "boolean", 7, "emitSound") end
    checkSound(snd)
    S.getent(self, "emitSound")
    emitBurst.use(1)
    if old then return old(self, snd) end
    S.unsim("Entity:emitSound (audio)")
  end

  -- bone manipulation: the burst exists on the server only (entities.lua:25)
  local boneBurst = Burst("manipulateBone", "manipulateBone", 60, 20)
  local ZERO = { Position = function() return T.newV(0, 0, 0) end, Scale = function() return T.newV(1, 1, 1) end, Angles = function() return T.newA(0, 0, 0) end, Jiggle = function() return 0 end }
  for _, kind in ipairs({ "Position", "Scale", "Angles", "Jiggle" }) do
    E["manipulateBone" .. kind] = function(self, bone, v)
      local e = S.getent(self, "manipulateBone" .. kind)
      ck(bone, "number", 1, "manipulateBone" .. kind)
      if S.cur.isServer then boneBurst.use(1) end
      e.props["bone" .. kind] = e.props["bone" .. kind] or {}
      e.props["bone" .. kind][bone] = v
      S.unsim("Entity:manipulateBone" .. kind .. " (stored, model not posed)")
    end
    E["getManipulateBone" .. kind] = function(self, bone)
      local e = S.getent(self, "getManipulateBone" .. kind)
      local t = e.props["bone" .. kind]
      local v = t and t[bone or 0]
      if v == nil then return ZERO[kind]() end
      if kind == "Jiggle" then return v and 1 or 0 end
      return v
    end
  end
  local PRP = lib("prop")
  function PRP.canManipulateBones() return boneBurst.check() >= 1 end
  function PRP.manipulateBonesLeft() return boneBurst.check() end
  function PRP.manipulateBonesRate() return (R.cfg.bursts and R.cfg.bursts.manipulateBone and R.cfg.bursts.manipulateBone[1]) or 60 end

  -- hologram clips: sf_holograms_maxclips 8 (hologram.lua:398)
  local HL = typ("Hologram")
  local oldClip = HL.setClip
  if oldClip then
    function HL.setClip(self, idx, enabled, origin, normal, ent)
      local e = S.getent(self, "setClip")
      local clips = e.clips
      if enabled and not (clips and clips[idx]) then
        local n = 0
        if clips then for _ in pairs(clips) do n = n + 1 end end
        local mx = (R.cfg.limits and R.cfg.limits.holo_clips) or 8
        if n >= mx then error("The maximum hologram clips is " .. mx, 2) end
      end
      return oldClip(self, idx, enabled, origin, normal, ent)
    end
  end
end

-------------------------------------------------------------------------------- effects (libs_sh/effect.lua)
do
  local effBurst = Burst("effects", "effects", 60, 5)
  local EF = lib("effect")
  function EF.create(name, data, nofilter)
    ck(name, "string", 1, "effect.create")
    ck(data, "table", 2, "effect.create")
    effBurst.use(1)
    S.unsim("effect.create (visual effect)")
  end
  function EF.beamRingPoint(pos)
    if getmetatable(pos) ~= "Vector" then error("bad argument #1 to 'effect.beamRingPoint' (Vector expected, got " .. T.typeName(pos) .. ")", 2) end
    effBurst.use(1)
    S.unsim("effect.beamRingPoint (visual effect)")
  end
  function EF.canCreate() return effBurst.check() >= 1 end
  function EF.effectsLeft() return effBurst.check() end
end

-------------------------------------------------------------------------------- meshes (libs_sh/mesh.lua)
do
  local triCount = Limit("mesh_triangles", "total mesh triangles", 1000000)
  local meshCount = Limit("mesh", "total meshes", 1000)
  local triRender = Burst("mesh_triangles", "rendered triangles", 50000, 50000, true)
  local MESH = setmetatable({}, { __mode = "k" })
  local MS = lib("mesh")
  local function newMesh(n)
    local o = S.stubObject("Mesh")
    MESH[o] = { n = n, inst = S.cur }
    return o
  end
  function MS.createFromTable(vertices, threaded)
    ck(vertices, "table", 1, "mesh.createFromTable")
    if threaded ~= nil then
      ck(threaded, "boolean", 2, "mesh.createFromTable")
      if threaded and not coroutine.running() then error("Tried to use threading while not in a thread!", 2) end
    end
    local nv = #vertices
    if nv < 3 or nv % 3 ~= 0 then error("Expected a multiple of 3 vertices for the mesh's triangles.", 2) end
    if nv > 65535 then error("The max number of vertices for a mesh is 65535.", 2) end
    local ntri = nv / 3
    triCount.checkuse(ntri)
    meshCount.checkuse(1)
    -- threaded: StarfallEx yields every 100 vertices while it unwraps them (libs_sh/mesh.lua), whatever the CPU use,
    -- so a big mesh takes nv/100 resumes (about that many frames) to finish
    if threaded then
      for i = 100, nv - 1, 100 do coroutine.yield(nv - i) end
    end
    triCount.use(ntri)
    meshCount.use(1)
    S.unsim("mesh.createFromTable (mesh not rasterized)")
    -- SFSIM_MESHDUMP=<file>: write the owner client's mesh vertices for an offline preview (tools/meshview.py)
    local dump = os.getenv("SFSIM_MESHDUMP")
    if dump and S.cur.isOwner and not S.cur.isServer then
      local f = io.open(dump, "a")
      if f then
        R.meshDumpN = (R.meshDumpN or 0) + 1
        f:write("M ", R.meshDumpN, " ", nv, " ", tostring(rawget(vertices, "tag") or "-"), "\n")
        for i = 1, nv do
          local v = vertices[i]
          local p, c = v.pos, v.color
          f:write(string.format("%.2f %.2f %.2f %d %d %d %d %.4f %.4f\n", p.x, p.y, p.z, c and c.r or 255, c and c.g or 255, c and c.b or 255, c and (c.a or 255) or 255, v.u or 0, v.v or 0))
        end
        f:close()
      end
    end
    return newMesh(ntri)
  end
  function MS.createEmpty() meshCount.use(1) S.unsim("mesh.createEmpty") return newMesh(0) end
  function MS.createEmptySkinned() meshCount.use(1) S.unsim("mesh.createEmptySkinned") return newMesh(0) end
  function MS.trianglesLeft() return triCount.left() end
  function MS.trianglesLeftRender() return triRender.check() end
  local MM = typ("Mesh")
  function MM.draw(self)
    local inst = S.cur
    if not inst.inRenderHook then error("Not in rendering hook.", 2) end
    local m = MESH[self]
    if not m or m.dead then error("Mesh is destroyed or invalid", 2) end
    triRender.use(m.n)
    if inst.triFrameT ~= R.t then inst.triFrameT = R.t; inst.triFrame = 0 end
    inst.triFrame = inst.triFrame + m.n
    if inst.triFrame > (inst.triPeak or 0) then inst.triPeak = inst.triFrame end
    S.unsim("Mesh:draw (3D, not rasterized)")
  end
  function MM.destroy(self)
    local m = MESH[self]
    if m and not m.dead then
      m.dead = true
      triCount.free(m.n, m.inst)
      meshCount.free(1, m.inst)
    end
  end
end

-------------------------------------------------------------------------------- http (libs_sh/http.lua)
-- scenario: "http": {"<url or part of url>": "body" | {"body": "...", "code": 200, "headers": {}, "fail": "reason", "delay": 0.2}}
do
  local reqLimit = Limit("http_requests", "http request", 3)
  local HEADERS = { accept = true, ["accept-language"] = true, ["accept-encoding"] = true, authorization = true, ["content-type"] = true, ["content-length"] = true, ["x-goog-api-key"] = true }
  local HT = lib("http")
  local function checkHeaders(h, n, f)
    if h == nil then return end
    ck(h, "table", n, f)
    for k, v in pairs(h) do
      if type(k) ~= "string" or type(v) ~= "string" then error("Headers can only contain string keys and string values", 3) end
      if not HEADERS[k:lower()] then error("Header " .. k .. " is not whitelisted!", 3) end
    end
  end
  local function lookup(url)
    local tbl = R.cfg.http
    if type(tbl) ~= "table" then return nil end
    if tbl[url] ~= nil then return tbl[url] end
    local best, bl = nil, -1
    for k, v in pairs(tbl) do
      if #k > bl and url:find(k, 1, true) then best, bl = v, #k end
    end
    return best
  end
  local function send(url, okcb, failcb, what)
    reqLimit.use(1)
    local inst = S.cur
    local resp = lookup(url)
    R.report.http = R.report.http or setmetatable({}, S.ARR)
    if #R.report.http < 40 then R.report.http[#R.report.http + 1] = { t = S.round(R.t, 3), inst = inst.name, url = url:sub(1, 200), method = what, scripted = resp ~= nil } end
    if resp == nil then S.unsim(what .. " (no scenario 'http' response for this url: the fail callback runs)") end
    local delay = (type(resp) == "table" and resp.delay) or R.cfg.http_delay or 0.2
    later(delay, function()
      reqLimit.free(1, inst)
      if inst.dead then return end
      if resp == nil or (type(resp) == "table" and resp.fail) then
        if failcb then S.call(inst, "http:fail", failcb, resp and resp.fail or "unsuccessful") end
      else
        local body = type(resp) == "table" and (resp.body or "") or tostring(resp)
        local code = type(resp) == "table" and resp.code or 200
        local headers = type(resp) == "table" and resp.headers or {}
        if okcb then S.call(inst, "http:success", okcb, body, #body, headers, code) end
      end
    end)
  end
  function HT.get(url, okcb, failcb, headers)
    ck(url, "string", 1, "http.get")
    ck(okcb, "function", 2, "http.get")
    if failcb ~= nil then ck(failcb, "function", 3, "http.get") end
    checkHeaders(headers, 4, "http.get")
    send(url, okcb, failcb, "http.get")
  end
  function HT.post(url, payload, okcb, failcb, headers)
    ck(url, "string", 1, "http.post")
    if okcb ~= nil then ck(okcb, "function", 3, "http.post") end
    if failcb ~= nil then ck(failcb, "function", 4, "http.post") end
    if payload ~= nil then
      if type(payload) == "table" then
        for k, v in pairs(payload) do
          if type(k) ~= "string" or type(v) ~= "string" then error("Post parameters can only contain string keys and string values", 2) end
        end
      elseif type(payload) ~= "string" then error("Type mismatch (Expected table or string, got " .. T.typeName(payload) .. ") in function post", 2) end
    end
    checkHeaders(headers, 5, "http.post")
    send(url, okcb, failcb, "http.post")
  end
  local METHODS = { GET = true, POST = true, HEAD = true, PUT = true, DELETE = true, PATCH = true, OPTIONS = true }
  function HT.request(url, method, okcb, failcb, body, parameters, ctype, headers, timeout)
    ck(url, "string", 1, "http.request")
    ck(method, "string", 2, "http.request")
    if not METHODS[method:upper()] then error("Invalid http method", 2) end
    if okcb ~= nil then ck(okcb, "function", 3, "http.request") end
    if failcb ~= nil then ck(failcb, "function", 4, "http.request") end
    checkHeaders(headers, 8, "http.request")
    send(url, okcb, failcb, "http.request")
  end
  function HT.canRequest() return reqLimit.left() > 0 end
  function HT.getActiveRequests() return reqLimit.max() - reqLimit.left() end
  function HT.getMaximumRequests() return reqLimit.max() end
end

-------------------------------------------------------------------------------- express (addon periapsises/starfall_express: libs_sh/express.lua)
-- Large tables between the server and clients through the Express web service (CFC gm_express).
-- Exact, from the addon's source: argument checks and error texts, the burst (2 at once, 1 per second),
-- what may be sent (no functions, no cycles, depth <= 128), who receives, the receiver's arguments, proof.
-- Approximate: the transfer. The web service is not simulated; a message arrives whole after
-- "express_delay" seconds (scenario key, default 0.3) and its size is only estimated for the report.
do
  local burst = Burst("express", "express message", 1, 2)
  local EX = lib("express")
  local W2R = S.W2R
  local VALUE = { Vector = true, Angle = true, Color = true, VMatrix = true }   -- SF types Express can encode (plus entities)
  local MAX_DEPTH = 128
  local checkTable
  local function checkValue(v, status, depth, size)
    local t = type(v)
    if t == "table" then
      if W2R[v] then size.n = size.n + 4 return true end
      local mt = getmetatable(v)
      if type(mt) == "string" then
        if VALUE[mt] then size.n = size.n + 16 return true end
        return nil, "unsupported type: userdata"
      end
      return checkTable(v, status, depth + 1, size)
    elseif t == "string" then size.n = size.n + #v + 2
    elseif t == "number" then size.n = size.n + 8
    elseif t == "boolean" then size.n = size.n + 1
    else return nil, "unsupported type: " .. t end
    return true
  end
  function checkTable(tbl, status, depth, size)
    if depth > MAX_DEPTH then return nil, "table is nested too deeply" end
    if status[tbl] == 1 then return nil, "contains recursion" end
    if status[tbl] == 2 then return true end
    status[tbl] = 1
    for k, v in pairs(tbl) do
      local ok, err = checkValue(k, status, depth, size)
      if not ok then return nil, err end
      ok, err = checkValue(v, status, depth, size)
      if not ok then return nil, err end
    end
    status[tbl] = 2
    return true
  end
  -- what the receiving instance gets: its own copy, with entities as that instance sees them
  local function copyFor(v, inst, seen)
    if type(v) ~= "table" then return v end
    local rec = W2R[v]
    if rec then return (rec.valid and not (rec.localTo and rec.localTo ~= inst)) and S.wrap(rec, inst) or S.NULL_ENTITY() end
    if type(getmetatable(v)) == "string" then return S.deepcopy(v) end
    if seen[v] then return seen[v] end
    local o = {}; seen[v] = o
    for k, x in pairs(v) do o[copyFor(k, inst, seen)] = copyFor(x, inst, seen) end
    return o
  end
  function EX.send(name, data, recipient, onProof)
    local inst = S.cur
    ck(name, "string", 1, "send")
    if #name > 64 then error("Message name should be 64 characters or less.", 2) end
    ck(data, "table", 2, "send")
    if type(getmetatable(data)) == "string" then error("Data must be a table", 2) end
    local set
    if inst.isServer and recipient then
      if getmetatable(recipient) == "Player" then set = { [W2R[recipient]] = true }
      elseif type(getmetatable(recipient)) == "string" then error("Recipient must be a Player or a table of Players.", 2)
      else
        ck(recipient, "table", 3, "send")
        set = {}
        local n = 0
        for i, p in ipairs(recipient) do
          if getmetatable(p) ~= "Player" then error(fmt("Type mismatch (Expected Player, got %s) in function send", T.typeName(p)), 2) end
          set[W2R[p]] = true; n = i
        end
        if n == 0 then error("Recipient table cannot be empty.", 2) end
      end
    end
    if onProof then ck(onProof, "function", 4, "send") end
    local size = { n = 0 }
    local ok, err = checkTable(data, {}, 0, size)
    if not ok then error("Could not encode data (" .. err .. ").", 2) end
    burst.use(1)
    local targets = {}
    if inst.isServer then
      for _, c in ipairs(R.clients) do if not set or set[c.ply] then targets[#targets + 1] = c end end
    else
      targets[1] = R.server
    end
    R.report.express = R.report.express or {}
    local st = R.report.express[name]
    if not st then st = { msgs = 0, bytes = 0 }; R.report.express[name] = st end
    st.msgs = st.msgs + 1; st.bytes = st.bytes + size.n
    S.unsim("express transfer (arrives whole after express_delay; the web service is not simulated)")
    local where = S.chipWhere and S.chipWhere(2)
    for _, to in ipairs(targets) do
      local payload = copyFor(data, to, {})          -- the table is encoded when it is sent: later changes do not travel
      later(R.cfg.express_delay or 0.3, function()
        if to.dead or inst.left or (to.ply and to.ply.valid == false) then return end
        if not to.initialized then
          S.warn(fmt("express '%s' reached %s before its instance initialized; it is lost (in game too). Send after the server hook 'clientinitialized'", name, to.name), inst, where)
        else
          local fn = to.expressRecv and to.expressRecv[name]
          if fn then
            if to.isServer then S.call(to, "express:" .. name, fn, S.wrap(inst.ply, to), payload)
            else S.call(to, "express:" .. name, fn, payload) end
          else
            R.expressUnhandled = R.expressUnhandled or {}
            local k = to.name .. name
            if not R.expressUnhandled[k] then
              R.expressUnhandled[k] = true
              S.warn(fmt("express '%s' arrived at %s but no express.receive('%s') is registered there (dropped without a message in game)", name, to.name, name), to)
            end
          end
        end
        -- proof comes from the game on the other end, whether or not the chip there handled the message
        if onProof and not inst.dead then
          if inst.isServer then S.call(inst, "express:proof", onProof, S.wrap(to.ply, inst)) else S.call(inst, "express:proof", onProof) end
        end
      end)
    end
  end
  function EX.receive(name, fn)
    ck(name, "string", 1, "receive")
    if #name > 64 then error("Message name should be 64 characters or less.", 2) end
    if fn then ck(fn, "function", 2, "receive") end
    local inst = S.cur
    inst.expressRecv = inst.expressRecv or {}
    inst.expressRecv[name] = fn or nil
  end
  function EX.canSend() return burst.check() >= 1 end
end

-------------------------------------------------------------------------------- file (libs_cl/file.lua): data/sf_filedata per player
-- scenario: "data_files": {"dir/name.json": "content"} preloads the owner's folder. Probes: files["dir/name.json"].
do
  local FL = lib("file")
  local EXT = { txt = true, dat = true, json = true, xml = true, csv = true, jpg = true, jpeg = true, png = true, vtf = true, vmt = true, mp3 = true, wav = true, ogg = true }
  local function norm(path)   -- SF.NormalizePath; GMod's data folder is not case sensitive
    local z = path:find("%z")
    if z then path = path:sub(1, z - 1) end
    local parts = {}
    for s in path:gmatch("[^/\\]+") do
      if s ~= "." and s ~= "" then
        if s == ".." then parts[#parts] = nil else parts[#parts + 1] = s end
      end
    end
    return table.concat(parts, "/"):lower()
  end
  local function parent(p) return p:match("^(.*)/[^/]*$") or "" end
  local function ext(p) return (p:match("%.([^%./\\]+)$") or ""):lower() end
  local function mkdirs(fs, d)
    local cur = ""
    for s in d:gmatch("[^/]+") do cur = cur == "" and s or (cur .. "/" .. s) fs.d[cur] = true end
  end
  local function fsOf(ply)
    local fs = ply.fs
    if not fs then
      fs = { f = {}, d = { [""] = true }, time = {}, tmp = {} }
      ply.fs = fs
      if ply.isOwner and type(R.cfg.data_files) == "table" then
        for k, v in pairs(R.cfg.data_files) do
          local p = norm(k)
          mkdirs(fs, parent(p))
          fs.f[p] = type(v) == "string" and v or S.J.encode(v)
          fs.time[p] = os.time()
        end
      end
    end
    return fs
  end
  S.fsOf = fsOf
  local function cur() return fsOf(S.cur.ply) end
  local function canOpenWrite(fs, p)
    -- GMod opens for writing only in a folder that exists, with an allowed extension, and not over a folder
    return EXT[ext(p)] and fs.d[parent(p)] and not fs.d[p] and p ~= ""
  end
  local function put(fs, p, data)
    fs.f[p] = data
    fs.time[p] = os.time() + floor(R.t)
    fs.writes = (fs.writes or 0) + 1
    fs.bytes = (fs.bytes or 0) + #data
  end
  function FL.read(path) ck(path, "string", 1, "file.read") return cur().f[norm(path)] end
  function FL.write(path, data)
    ck(path, "string", 1, "file.write")
    ck(data, "string", 2, "file.write")
    if not EXT[ext(path)] then error("Invalid file extension!", 2) end
    local fs, p = cur(), norm(path)
    if not canOpenWrite(fs, p) then
      if not fs.d[parent(p)] then
        S.warn("file.write('" .. path .. "'): the folder '" .. parent(p) .. "' does not exist. GMod does not create folders on write: call file.createDir first", nil, S.chipWhere(3))
      end
      error("Couldn't open file for writing.", 2)
    end
    put(fs, p, data)
  end
  function FL.append(path, data)
    ck(path, "string", 1, "file.append")
    ck(data, "string", 2, "file.append")
    local fs, p = cur(), norm(path)
    if not canOpenWrite(fs, p) then error("Couldn't open file for writing.", 2) end
    put(fs, p, (fs.f[p] or "") .. data)
  end
  function FL.exists(path) ck(path, "string", 1, "file.exists") local fs, p = cur(), norm(path) return fs.f[p] ~= nil or fs.d[p] == true end
  function FL.isDir(path) ck(path, "string", 1, "file.isDir") return cur().d[norm(path)] == true end
  function FL.createDir(path) ck(path, "string", 1, "file.createDir") mkdirs(cur(), norm(path)) end
  function FL.delete(path, recursive)
    ck(path, "string", 1, "file.delete")
    if recursive ~= nil then ck(recursive, "boolean", 2, "file.delete") end
    local fs, p = cur(), norm(path)
    if fs.f[p] ~= nil then fs.f[p] = nil; fs.time[p] = nil; return true end
    if fs.d[p] and p ~= "" then
      local pre = p .. "/"
      local hasKids = false
      for k in pairs(fs.f) do if k:sub(1, #pre) == pre then hasKids = true break end end
      if not hasKids then for k in pairs(fs.d) do if k:sub(1, #pre) == pre then hasKids = true break end end end
      if recursive then
        for k in pairs(fs.f) do if k:sub(1, #pre) == pre then fs.f[k] = nil end end
        for k in pairs(fs.d) do if k:sub(1, #pre) == pre then fs.d[k] = nil end end
        fs.d[p] = nil
      elseif not hasKids then fs.d[p] = nil end
      return true
    end
  end
  function FL.rename(path, newPath)
    ck(path, "string", 1, "file.rename")
    ck(newPath, "string", 2, "file.rename")
    local fs, p, q = cur(), norm(path), norm(newPath)
    if fs.f[p] ~= nil or fs.d[p] then
      if fs.f[q] ~= nil or fs.d[q] then error("Target file already exists!", 2) end
      mkdirs(fs, parent(q))
      if fs.f[p] ~= nil then
        if not EXT[ext(q)] then return false end
        fs.f[q] = fs.f[p]; fs.time[q] = fs.time[p]; fs.f[p] = nil; fs.time[p] = nil
        return true
      end
      -- a folder: everything below it moves too
      local pre = p .. "/"
      for k, v in pairs(fs.f) do if k:sub(1, #pre) == pre then fs.f[q .. "/" .. k:sub(#pre + 1)] = v; fs.time[q .. "/" .. k:sub(#pre + 1)] = fs.time[k]; fs.f[k] = nil; fs.time[k] = nil end end
      for k in pairs(fs.d) do if k:sub(1, #pre) == pre then fs.d[q .. "/" .. k:sub(#pre + 1)] = true; fs.d[k] = nil end end
      fs.d[p] = nil; fs.d[q] = true
      return true
    end
  end
  function FL.find(path, sorting)
    ck(path, "string", 1, "file.find")
    if sorting ~= nil then ck(sorting, "string", 2, "file.find") end
    local fs = cur()
    local raw = path:gsub("\\", "/")
    local dir, pat = raw:match("^(.*)/([^/]*)$")
    if not dir then dir, pat = "", raw end
    dir = norm(dir)
    local lp = "^" .. pat:lower():gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", ".*"):gsub("%?", ".") .. "$"
    local files, dirs = {}, {}
    local pre = dir == "" and "" or (dir .. "/")
    for k in pairs(fs.f) do
      if k:sub(1, #pre) == pre then local name = k:sub(#pre + 1) if not name:find("/", 1, true) and name:match(lp) then files[#files + 1] = name end end
    end
    for k in pairs(fs.d) do
      if k ~= "" and k:sub(1, #pre) == pre then local name = k:sub(#pre + 1) if name ~= "" and not name:find("/", 1, true) and name:match(lp) then dirs[#dirs + 1] = name end end
    end
    local desc = sorting == "namedesc"
    local cmp = function(a, b) if desc then return a > b end return a < b end
    table.sort(files, cmp); table.sort(dirs, cmp)
    return files, dirs
  end
  function FL.time(path) ck(path, "string", 1, "file.time") return cur().time[norm(path)] or 0 end
  function FL.size(path) ck(path, "string", 1, "file.size") local d = cur().f[norm(path)] return d and #d or 0 end
  function FL.asyncRead(path, callback)
    ck(path, "string", 1, "file.asyncRead")
    ck(callback, "function", 2, "file.asyncRead")
    local inst = S.cur
    if (inst.asyncReads or 0) >= 10 then error("Reading too many files asynchronously!", 2) end
    inst.asyncReads = (inst.asyncReads or 0) + 1
    local data = cur().f[norm(path)]
    later(R.dtClient, function()
      inst.asyncReads = inst.asyncReads - 1
      if not inst.dead then S.call(inst, "file.asyncRead", callback, path, data and 0 or -1, data) end
    end)
  end

  -- temp files (sf_filedatatemp/<steamid64>/)
  local tempBurst = Burst("file_temp_write", "temp writes", 2e6, 64e6)
  local function tempName(filename, f, checkExt)
    ck(filename, "string", 1, f)
    if #filename > 128 then error("Filename is too long!", 3) end
    if checkExt and not EXT[ext(filename)] then error("Invalid file extension!", 3) end
    return (filename:match("[^/\\]*$") or filename):lower()
  end
  function FL.writeTemp(filename, data)
    local name = tempName(filename, "file.writeTemp", true)
    ck(data, "string", 2, "file.writeTemp")
    tempBurst.use(#data)
    local fs = cur()
    local n = 0 for _ in pairs(fs.tmp) do n = n + 1 end
    if not fs.tmp[name] and n >= 256 then error("Reached the file count limit!", 2) end
    fs.tmp[name] = data
    return "data/sf_filedatatemp/" .. tostring(S.cur.ply.steamid64 or "0") .. "/" .. name
  end
  function FL.readTemp(filename) return cur().tmp[tempName(filename, "file.readTemp", true)] end
  function FL.existsTemp(filename)
    local name = tempName(filename, "file.existsTemp", true)
    if cur().tmp[name] ~= nil then return "data/sf_filedatatemp/" .. tostring(S.cur.ply.steamid64 or "0") .. "/" .. name end
  end
  function FL.deleteTemp(filename)
    local name = tempName(filename, "file.deleteTemp", true)
    local fs = cur()
    if fs.tmp[name] ~= nil then fs.tmp[name] = nil return true end
  end
  function FL.getWriteTempBurstBytes() return tempBurst.check() end

  -- File objects
  local FO = setmetatable({}, { __mode = "k" })
  function FL.open(path, mode)
    ck(path, "string", 1, "file.open")
    ck(mode, "string", 2, "file.open")
    local fs, p = cur(), norm(path)
    local m = mode:sub(1, 1)
    local st = { fs = fs, p = p, pos = 0 }
    if m == "r" then
      if fs.f[p] == nil then return nil end
    elseif m == "w" then
      if not canOpenWrite(fs, p) then return nil end
      st.w = true; put(fs, p, "")
    elseif m == "a" then
      if not canOpenWrite(fs, p) then return nil end
      st.w = true; st.append = true
      if fs.f[p] == nil then put(fs, p, "") end
    else return nil end
    local inst = S.cur
    inst.openFiles = (inst.openFiles or 0) + 1
    st.inst = inst
    local o = S.stubObject("File")
    FO[o] = st
    return o
  end
  local F = typ("File")
  local function st(self) local s = FO[self] if not s or s.closed then error("File is closed or invalid", 3) end return s end
  local function data(s) return s.fs.f[s.p] or "" end
  local function rd(s, n)
    local d = data(s)
    local out = d:sub(s.pos + 1, s.pos + n)
    s.pos = min(#d, s.pos + n)
    return out
  end
  local function wr(s, str)
    if not s.w then return end
    local d = data(s)
    if s.append then d = d .. str; s.pos = #d
    else d = d:sub(1, s.pos) .. str .. d:sub(s.pos + #str + 1); s.pos = s.pos + #str end
    put(s.fs, s.p, d)
  end
  function F.close(self) local s = FO[self] if s and not s.closed then s.closed = true; s.inst.openFiles = s.inst.openFiles - 1 end end
  function F.flush(self) st(self) end
  function F.seek(self, n) ck(n, "number", 1, "seek") local s = st(self) s.pos = max(0, min(#data(s), floor(n))) end
  function F.skip(self, n) ck(n, "number", 1, "skip") local s = st(self) s.pos = max(0, min(#data(s), s.pos + floor(n))) return s.pos end
  function F.tell(self) return st(self).pos end
  function F.size(self) return #data(st(self)) end
  function F.endOfFile(self) local s = st(self) return s.pos >= #data(s) end
  function F.read(self, n) local s = st(self) if type(n) ~= "number" or s.pos >= #data(s) then return nil end return rd(s, n) end
  function F.readLine(self)
    local s = st(self)
    local d = data(s)
    if s.pos >= #d then return nil end
    local e = d:find("\n", s.pos + 1, true) or #d
    local out = d:sub(s.pos + 1, e)
    s.pos = e
    return out
  end
  function F.write(self, str) ck(str, "string", 1, "write") wr(st(self), str) end
  local function int(nbytes, signed)
    return function(self)
      local s = st(self)
      local b = rd(s, nbytes)
      if #b < nbytes then return 0 end
      local v = 0
      for i = nbytes, 1, -1 do v = v * 256 + b:byte(i) end
      if signed and v >= 2 ^ (nbytes * 8 - 1) then v = v - 2 ^ (nbytes * 8) end
      return v
    end, function(self, x)
      ck(x, "number", 1, "write")
      x = floor(x) % 2 ^ (nbytes * 8)
      local t = {}
      for i = 1, nbytes do t[i] = string.char(x % 256) x = floor(x / 256) end
      wr(st(self), table.concat(t))
    end
  end
  F.readByte, F.writeByte = int(1, false)
  F.readShort, F.writeShort = int(2, true)
  F.readUShort, F.writeUShort = int(2, false)
  F.readLong, F.writeLong = int(4, true)
  F.readULong, F.writeULong = int(4, false)
  function F.readBool(self) return rd(st(self), 1) ~= "\0" end
  function F.writeBool(self, x) ck(x, "boolean", 1, "writeBool") wr(st(self), x and "\1" or "\0") end
  local okffi, ffi = pcall(require, "ffi")
  if okffi then
    local function fl(ctype, nbytes)
      return function(self)
        local s = st(self)
        local b = rd(s, nbytes)
        if #b < nbytes then return 0 end
        local buf = ffi.new(ctype .. "[1]")
        ffi.copy(buf, b, nbytes)
        return tonumber(buf[0])
      end, function(self, x)
        ck(x, "number", 1, "write")
        local buf = ffi.new(ctype .. "[1]", x)
        wr(st(self), ffi.string(buf, nbytes))
      end
    end
    F.readFloat, F.writeFloat = fl("float", 4)
    F.readDouble, F.writeDouble = fl("double", 8)
  end
end

-------------------------------------------------------------------------------- report
function S.rulesReport(rep)
  local lim = setmetatable({}, S.ARR)
  for _, inst in ipairs(R.instances) do
    local e = {}
    local any = false
    if inst.triPeak then e.tris_frame_peak = inst.triPeak; any = true end
    if inst.countPeaks then for k, v in pairs(inst.countPeaks) do e[k .. "_peak"] = v; any = true end end
    if inst.bursts then
      for k, b in pairs(inst.bursts) do if b.low then e[k .. "_burst_low"] = S.round(b.low, 1); any = true end end
    end
    if (inst.openFiles or 0) > 0 then
      S.warn(inst.openFiles .. " file object(s) from file.open were never closed", inst)
    end
    if any then e.inst = inst.name; lim[#lim + 1] = e end
  end
  if #lim > 0 then rep.limits = lim end
  local owner = R.owner
  if owner and owner.fs then
    local files = {}
    local n = 0
    for k, v in pairs(owner.fs.f) do files[k] = #v; n = n + 1 end
    if n > 0 or owner.fs.writes then rep.files = { files = files, writes = owner.fs.writes or 0, bytes = owner.fs.bytes or 0 } end
  end
end
end
