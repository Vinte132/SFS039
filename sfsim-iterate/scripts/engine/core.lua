-- sfsim core: one process, many runs. API/libraries load once; each run gets fresh instances.
local S = {}
local DIR = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./")
S.DIR = DIR
local T = dofile(DIR .. "types.lua")
local P = dofile(DIR .. "pre.lua")
local J = dofile(DIR .. "json.lua")
S.T, S.P, S.J = T, P, J
S.API = dofile(DIR .. "sfapi.lua")
local API = S.API
local clock = os.clock
local fmt, type, pairs, ipairs, setmetatable, getmetatable, tostring, select = string.format, type, pairs, ipairs, setmetatable, getmetatable, tostring, select
local unpack = unpack or table.unpack
local maxn = table.maxn or function(t) local m = 0 for k in pairs(t) do if type(k) == "number" and k > m then m = k end end return m end
local IS_JIT = type(jit) == "table"
S.ENV_COVERAGE = os.getenv("SFSIM_COVERAGE") == "1"
S.IS_JIT = IS_JIT
-- Lua 5.1's xpcall drops extra args (LuaJIT/5.2+ pass them); wrap it there
local xpcall = xpcall
if select(2, xpcall(function(a) return a end, function(e) return e end, true)) ~= true then
  local raw = xpcall
  xpcall = function(fn, handler, ...)
    local n, args = select("#", ...), { ... }
    return raw(function() return fn(unpack(args, 1, n)) end, handler)
  end
end
S.xpcall = xpcall
S.LUA = IS_JIT and jit.version or _VERSION

-------------------------------------------------------------------------------- compat
local setfenv = setfenv
local function loadchunk(src, name, env)
  if S.checkBranchSyntax then
    local e = S.checkBranchSyntax(src, name)
    if e then return nil, e end
  end
  if setfenv then
    local f, e = loadstring(src, name)
    if f then setfenv(f, env) end
    return f, e
  end
  return load(src, name, "t", env)
end
S.loadchunk = loadchunk

-------------------------------------------------------------------------------- API helpers
local function sig(s) -- "realm|params|rets|path"
  local realm, ps, rs, path = s:match("^(%a%a)|([^|]*)|([^|]*)|(.*)$")
  return realm, ps, rs, path
end
S.sig = sig
local function realmOK(realm, isServer)
  return realm == "sh" or (realm == "sv" and isServer) or (realm == "cl" and not isServer)
end
S.realmOK = realmOK

-- all API names, for "did you mean"
local ALLNAMES = {}
local NAMEINFO = {}
for ln, L in pairs(API.libs) do
  for fn, s in pairs(L.fn) do
    local full = ln == "builtins" and fn or (ln .. "." .. fn)
    ALLNAMES[#ALLNAMES + 1] = full
    NAMEINFO[full] = s:sub(1, 2)
    NAMEINFO[fn] = NAMEINFO[fn] or {}
    if type(NAMEINFO[fn]) == "table" then table.insert(NAMEINFO[fn], full) end
  end
end
for tn, Ty in pairs(API.types) do
  for fn, s in pairs(Ty.fn) do
    if fn:sub(1, 2) ~= "__" then
      local full = tn .. ":" .. fn
      ALLNAMES[#ALLNAMES + 1] = full
      NAMEINFO[full] = s:sub(1, 2)
      NAMEINFO[":" .. fn] = NAMEINFO[":" .. fn] or {}
      table.insert(NAMEINFO[":" .. fn], full)
    end
  end
end

local function lev(a, b)
  local la, lb = #a, #b
  if la == 0 then return lb end
  if lb == 0 then return la end
  local prev, cur = {}, {}
  for j = 0, lb do prev[j] = j end
  for i = 1, la do
    cur[0] = i
    local ca = a:byte(i)
    for j = 1, lb do
      local cost = (ca == b:byte(j)) and 0 or 1
      local v = prev[j] + 1
      if cur[j - 1] + 1 < v then v = cur[j - 1] + 1 end
      if prev[j - 1] + cost < v then v = prev[j - 1] + cost end
      cur[j] = v
    end
    prev, cur = cur, prev
  end
  return prev[lb]
end

local GLUA = {
  CurTime = "timer.curtime()", RealTime = "timer.realtime()", SysTime = "timer.systime()", FrameTime = "timer.frametime()",
  LocalPlayer = "player()", Entity = "entity(i)", ents = "find.* (find.inSphere, find.byClass...)", surface = "render.*",
  draw = "render.* (render.drawRoundedBox, render.drawText)", holoCreate = "hologram.create(pos, ang, model, scale)",
  runOnTick = "hook.add(\"tick\", id, fn)", interval = "timer.create(name, delay, 0, fn)", HUDPaint = "hook.add(\"drawhud\", ...)",
  PrintTable = "printTable", ScrW = "render.getResolution() / render.getGameResolution()", ScrH = "render.getResolution() / render.getGameResolution()",
  util = "trace.line / string / table", Format = "string.format", IsValid = "isValid(x) or x:isValid()", Lerp = "math.lerp",
  LerpVector = "math.lerpVector", AddCSLuaFile = "nothing (SF has no file sending; use --@include)", include = "require (with --@include)",
  CreateClientConVar = "nothing (no convars in SF)", GetConVar = "convar.getFloat / convar.getInt (client)", net = "net.start/net.write*/net.send (lowercase)",
}

local function inLib(name, lib)
  local L = API.libs[lib]
  if not L then return nil end
  local lname, best = name:lower(), {}
  for fn in pairs(L.fn) do
    local s = fn:lower()
    local d = lev(lname, s)
    if #s >= 4 and (lname:sub(1, #s) == s or s:sub(1, #lname) == lname) and #s >= #lname * 0.5 then d = math.min(d, 1) end
    if d <= math.max(2, math.floor(#name / 3)) then best[#best + 1] = { d, lib .. "." .. fn } end
  end
  table.sort(best, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
  local o = {}
  for i = 1, math.min(4, #best) do o[i] = best[i][2] end
  return #o > 0 and o or nil
end

function S.didYouMean(name, kind, lib)
  -- kind: "global", "field", "method"
  if lib then
    local c = inLib(name, lib)
    if c then return "Did you mean: " .. table.concat(c, ", ") end
  end
  if GLUA[name] then return "GMod/E2 name. In StarfallEx use " .. GLUA[name] end
  local lower = name:sub(1, 1):lower() .. name:sub(2)
  local cands = {}
  local key = kind == "method" and (":" .. name) or name
  local info = NAMEINFO[key]
  if type(info) == "table" and #info > 0 then
    -- exists somewhere (another library/type, or another realm)
    local r = {}
    for i = 1, math.min(4, #info) do r[#r + 1] = info[i] .. "[" .. NAMEINFO[info[i]] .. "]" end
    return "exists as " .. table.concat(r, ", ") .. ". If that's the one, check the realm ([sv]=server-only, [cl]=client-only) and guard with if SERVER/CLIENT"
  end
  if lower ~= name then
    local li = NAMEINFO[kind == "method" and (":" .. lower) or lower]
    if type(li) == "table" and #li > 0 then return "SF names are camelCase: use " .. li[1] end
  end
  local best = {}
  local lname = name:lower()
  for _, full in ipairs(ALLNAMES) do
    local short = (full:match("[%.:]([%w_]+)$") or full):lower()
    if #lname >= 4 and short:sub(1, #lname) == lname and short ~= lname then best[#best + 1] = { 0, full } end
    if #short >= 4 and #short >= #lname * 0.6 and lname:sub(1, #short) == short and short ~= lname then best[#best + 1] = { -1, full } end
  end
  for _, full in ipairs(ALLNAMES) do
    local short = full:match("[%.:]([%w_]+)$") or full
    local d = lev(name:lower(), short:lower())
    if d <= math.max(2, math.floor(#name / 3)) then best[#best + 1] = { d, full } end
  end
  table.sort(best, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
  local seenC = {}
  for i = 1, #best do if #cands < 4 and not seenC[best[i][2]] then seenC[best[i][2]] = true; cands[#cands + 1] = best[i][2] end end
  if #cands > 0 then return "no StarfallEx function '" .. name .. "'. Did you mean: " .. table.concat(cands, ", ") end
  return "no StarfallEx function named '" .. name .. "' (not in the API index)"
end

function S.hintFor(msg)
  local kind, name = msg:match("attempt to call a nil value %((%a+) '([%w_]+)'%)")
  if not kind then kind, name = msg:match("attempt to call (%a+) '([%w_]+)' %(a nil value%)") end
  if kind and name then
    if kind == "upvalue" or kind == "local" then return "local '" .. name .. "' is nil when called (defined later, or a failed require?)" end
    return S.didYouMean(name, kind)
  end
  if msg:find("attempt to index a nil value") or msg:find("attempt to index") then
    local what = msg:match("%((%a+ '[%w_]+')%)")
    return "indexing nil" .. (what and (" (" .. what .. ")") or "") .. ": an invalid entity, failed spawn, missing net value or wrong-realm library? Check isValid()/nil before use"
  end
  if msg:find("CPU usage exceeded") then return "per-frame work too heavy: throttle with timers, cache results, or spread loops with a coroutine that yields when cpuAverage() > cpuMax()*0.5" end
  if msg:find("burst limit") then return "too many messages/spawns in a short time: send net from a 5-20 Hz timer, check canSpawn()" end
  if msg:find("net message was already started") or msg:find("already started") then return "net.start without a net.send, or a nested net.start" end
  if msg:find("Bad include") or msg:find("not found") and msg:find("require") then return "require path must match a --@include line exactly (relative to the file, or / for root)" end
  if msg:find("arithmetic on") then return "a value is nil/not a number: check what the variable holds at this point (net read order? missing CFG key?)" end
  return nil
end

-------------------------------------------------------------------------------- run state
S.ARR = { __array = true }
local R -- current run
S.cur = nil -- current instance (set while chip code runs)
function S.run() return R end

local function now() return R.t end
S.now = now

local function addIssue(list, maxn, key, entry)
  if R.issueKeys[key] then R.issueKeys[key].count = R.issueKeys[key].count + 1 return end
  entry.count = 1
  R.issueKeys[key] = entry
  if #list < maxn then list[#list + 1] = entry end
end

function S.warn(msg, inst, where)
  inst = inst or S.cur
  local key = "W" .. msg .. (where or "")
  addIssue(R.report.warnings, 60, key, { msg = msg, inst = inst and inst.name or nil, where = where, t = R.t })
end

function S.unsim(name)
  local inst = S.cur
  if not R.report.unsimulated[name] then R.report.unsimulated[name] = 0 end
  R.report.unsimulated[name] = R.report.unsimulated[name] + 1
end

-- chip file:line of the innermost chip frame
local function chipWhere(level)
  for l = level or 3, 40 do
    local info = debug.getinfo(l, "Sl")
    if not info then break end
    local src = info.source and info.source:match("^@SF:(.*)$")
    if src and R.files[src] then
      return src .. ":" .. (info.currentline or 0)
    end
  end
  return nil
end
S.chipWhere = chipWhere

-------------------------------------------------------------------------------- CPU
local function cpuQuota(inst)
  local base
  if inst.isServer then base = R.cfg.cpu_server or 0.005
  elseif inst.isOwner then base = R.cfg.cpu_owner or 0.015
  else base = R.cfg.cpu_client or 0.006 end
  return base
end
S.cpuQuota = cpuQuota

-- Engine time the simulator does not spend itself (e.g. GMod's C++ inside a hologram setter).
-- Library functions call S.charge(seconds); it counts like CPU the chip used (hook time, quota, cpuUsed).
function S.charge(sec)
  local inst = S.cur
  if inst and inst.callStart and R.cfg.engine_costs ~= false then inst.charge = (inst.charge or 0) + sec end
end

local KILL = {} -- sentinel table thrown for uncatchable kills

-- StarfallEx error objects (SF.MakeError / SF.Throw): library errors are tables with message (position
-- prepended), file, line, traceback; print shows the message. SF's pcall returns them sanitized (a plain
-- copy), or the original value for the chip's own error(msg).
local SFERR = { __tostring = function(t) return t.message end }
S.SFERR = SFERR
local rawerror = error
function S.isSFError(e) return type(e) == "table" and getmetatable(e) == SFERR end
function S.makeSFError(msg, level, uncatchable, userdata)
  level = (level or 1) + 1
  local info = level > 1 and debug.getinfo(level, "Sl")
  while info and info.short_src:find("cpuprofile.lua", 1, true) do level = level + 1; info = debug.getinfo(level, "Sl") end -- the charge wrapper is not a caller
  local where = ""
  if info then where = info.short_src .. ":" .. (info.currentline or 0) .. ": " end -- SF prepends even "[C]:-1: "
  return setmetatable({ message = where .. (type(msg) == "string" and msg or "(error object is not a string)"),
    file = info and info.short_src or "", line = info and info.currentline or 0, uncatchable = uncatchable or false,
    traceback = debug.traceback("", level), userdata = userdata }, SFERR)
end
-- drop-in for error() inside sfsim's library files: string errors become SF error objects like SF.Throw
function S.sfError(msg, level)
  if type(msg) ~= "string" then rawerror(msg, (level and level > 0) and level + 1 or level) end
  if level == 0 then rawerror(setmetatable({ message = msg, file = "", line = 0, uncatchable = false, traceback = "" }, SFERR), 0) end
  rawerror(S.makeSFError(msg, (level or 1) + 1), 0)
end

-- Lua GC and chip CPU. In sfsim the heap is sim memory (map mesh, data files, other chips' state), so GC steps inside
-- the timed window made identical code read 2-3x apart (cfg.gc_in_cpu = true restores that old way). Now:
--  * the collector is stopped while chip code runs and stays stopped between calls; after an outermost call, when the
--    heap passed max(GC_PAUSE x live, live + GC_FLOOR_KB) (live = heap after the last full collect), one full collect
--    runs, outside any window. The heap stays bounded and no GC work lands in a timed window (deterministic).
--  * no separate GC charge. The in-game probe rows (fidelity/data/cpu_*.txt) show no GC cost per KB allocated: with
--    lua_scale fitted on the sim's GC-free rows, game - lua_scale x sim of the allocating rows (Vector_new, Vector_add,
--    Vector_mul, Vector_getNormalized, Angle_new, Angle_getForward, string_format, table_insert) per KB they allocate
--    has a median of -0.10 sim us/KB on dedicated, -0.16 on x64, -0.21 on singleplayer (rows -0.64..+0.34, string_format
--    -6.1; 3 sim runs, Dec 2026). The sim-only 0.67 us/KB charge tried before put 0.57 game us of GC on one Vector()
--    (0.156 KB x 0.67 x lua_scale 5.42), more than the whole in-game Vector_new row (0.35 us). Whatever GC the game does
--    per allocation is inside lua_scale (fitted on those rows with the collector stopped, as chips run here).
--    NEEDS_IN_GAME: the same long allocation loops in game (tests/test_cpu.py gc check e, in sim only so far).
--  * one call that allocates without end (alloc test: 293 MB) restarts the collector inside the call past
--    GC_CAP_KB of growth: that call pays its GC in its own window.
local GC_PAUSE, GC_FLOOR_KB, GC_CAP_KB = 1.25, 8 * 1024, 64 * 1024
local gcLimitKB, gcDepth, gcStartKB, gcCapKB, gcStopped = nil, 0, 0, nil, false
local function gcStop() collectgarbage("stop"); gcStopped = true end
local function gcFull()
  collectgarbage("collect")
  local live = collectgarbage("count")
  gcStop()
  gcLimitKB = math.max(live * GC_PAUSE, live + GC_FLOOR_KB)
end
-- Preemption give-back. Charged engine calls take their wall-clock span out of the chip's CPU (cpuprofile.lua), but
-- the chip's CPU is os.clock CPU time: when the process was descheduled (wall - CPU > 50 us since the last give-back;
-- os.clock reads in whole us), the spans' share of that time (spans / wall) is given back, the expected part of it
-- that fell inside a span. Runs at call end and before the chip reads its own CPU (cpuUsed, cpuAverage,
-- timer.systime: cpuprofile.lua), so mid-call readings hold it too.
local function cpuSync(inst)
  if inst.mono0 then
    local m, c = S.mono(), clock()
    local wall = m - inst.mono0
    local lost = wall - (c - inst.cpu0)
    if lost > 50e-6 then
      inst.charge = (inst.charge or 0) + lost * math.min(1, (S.spanWall - inst.span0) / wall) * R.cpuScale
      inst.mono0, inst.cpu0, inst.span0 = m, c, S.spanWall
    end
  end
end
S.cpuSync = cpuSync
local hookCount = 0
local function cpuHook(_, _, lvl)
  local inst = S.cur
  if gcDepth > 0 and not gcCapKB then
    local kb = collectgarbage("count")
    if kb - gcStartKB > GC_CAP_KB then
      gcCapKB = kb
      collectgarbage("restart"); gcStopped = false
    end
  end
  if not inst or not inst.callStart then return end
  local elapsed = (clock() - inst.callStart) * R.cpuScale + (inst.charge or 0)
  local avg = inst.cpuAvg + (inst.cpuTick + elapsed - inst.cpuAvg) / R.cpuN
  if avg > inst.quota * 1.0 and elapsed > inst.quota then
    inst.cpuKilled = fmt("CPU usage exceeded! (%dus, %d%%)", avg * 1e6, avg / inst.quota * 100)
    error(inst.cpuKilled, lvl or 2)
  end
  -- SF's hard limit is 1.5x quota on the 100-tick average, so one call may run ~150x quota before SF throws
  local wl = R.cfg.wall_limit or (1.6 * R.cpuN * inst.quota / R.cpuScale + 0.5)
  if clock() - inst.callStart > wl then
    inst.cpuKilled = fmt("CPU usage exceeded! (infinite loop? one call ran >%.1fs real time)", wl)
    error(inst.cpuKilled, lvl or 2)
  end
end

-- Line-hook coverage (sfsim fuzz fallback when a file can't take probes, see S.covSource). R.cov["@SF:<path>"][line]
-- = hits. The hook's own time is taken out of the chip's CPU: an event costs about covKe seconds in sfsim's code and
-- covKc in chip code (measured once per worker), so CPU % and quota kills stay close to a run without coverage.
local getinfo = debug.getinfo
local covN, covM, covKe, covKc = 0, 0, nil, 0
local function covComp() return covN * covKe + covM * covKc end
local function covHook(ev, line)
  if ev == "line" then
    if getfenv and getfenv(2) == _G then covN = covN + 1 return end   -- sfsim's own code: chip functions never run in _G
    covM = covM + 1
    local src = getinfo(2, "S").source
    local t = R.cov[src]
    if t then t[line] = (t[line] or 0) + 1
    elseif R.covHookSrc[src] then R.cov[src] = { [line] = 1 } end
  else
    local inst = S.cur
    if inst and inst.callStart then inst.callStart = inst.callStart + covComp() end
    covN, covM = 0, 0
    if R.cfg.cpu_hook ~= false then cpuHook(nil, nil, 3) end
  end
end
local function covCalibrate()
  covKe = 0
  if not loadstring then return end
  local code = "local x = 0\nfor i = 1, 20000 do\nx = x + i\nend\nreturn x"
  local function cost(env)
    local f = loadstring(code, "=covcal")
    if env and setfenv then setfenv(f, env) end
    if jit then jit.off(f) end
    local a = clock() f() local off = clock() - a
    covN, covM = 0, 0
    debug.sethook(covHook, "l") a = clock() f() local on = clock() - a debug.sethook()
    local n = math.max(covN + covM, 1)
    covN, covM = 0, 0
    return math.max(0, (on - off) / n)
  end
  local saved = R.cov
  R.cov = {}
  local ke, kc = cost(nil), cost({})
  R.cov = saved
  covKe, covKc = ke, kc
end
S.covHook = covHook

local traceback = debug.traceback
local function errHandler(e)
  if type(e) == "table" and e.sfthrow then return e end
  local where = chipWhere(3)
  return { msg = tostring(e), where = where, tb = traceback("", 2) }
end

-- Call chip code inside instance `inst`, measuring CPU. Returns ok, results...
function S.call(inst, label, fn, ...)
  if inst.dead then return false end
  local prev = S.cur
  local outer = (inst.depth == 0)
  S.cur = inst
  inst.depth = inst.depth + 1
  local t0
  if outer then
    if not R.cfg.gc_in_cpu then
      if not gcLimitKB then gcFull() end
      if gcDepth == 0 then gcStop(); gcStartKB = collectgarbage("count") end
      gcDepth = gcDepth + 1
      inst.gcPaused = true
    elseif gcStopped and gcDepth == 0 then collectgarbage("restart"); gcStopped = false end -- an earlier run stopped it
    t0 = clock(); inst.callStart = t0; inst.charge = 0
    inst.mono0, inst.cpu0, inst.span0 = S.mono and S.mono(), t0, S.spanWall
    if R.covHook then
      if not covKe then covCalibrate() end
      covN, covM = 0, 0
      debug.sethook(covHook, "l", R.cfg.cpu_hook_count or 20000)
    elseif R.cfg.cpu_hook ~= false then debug.sethook(cpuHook, "", R.cfg.cpu_hook_count or 20000) end
  end
  local res = { xpcall(fn, errHandler, ...) }
  inst.depth = inst.depth - 1
  if outer then
    if R.covHook then
      debug.sethook()
      t0 = (inst.callStart or t0) + covComp()
      covN, covM = 0, 0
      -- a nested call into another instance ended: the outer instance's chip code keeps being recorded
      if prev and prev.depth > 0 then debug.sethook(covHook, "l", R.cfg.cpu_hook_count or 20000) end
    elseif R.cfg.cpu_hook ~= false then debug.sethook() end
    local t1 = clock()
    cpuSync(inst)
    inst.mono0 = nil
    if inst.gcPaused then
      inst.gcPaused = nil
      gcDepth = gcDepth - 1
    end
    if not (prev and prev.depth > 0) and S.cbReset then S.cbReset() end -- callbacks left open by an error
    local dt = (t1 - t0) * R.cpuScale + (inst.charge or 0)
    if gcDepth == 0 and gcLimitKB and not R.cfg.gc_in_cpu then
      gcCapKB = nil
      if collectgarbage("count") > gcLimitKB then gcFull() else gcStop() end
    end
    inst.charge = 0
    inst.cpuTick = inst.cpuTick + dt
    inst.callStart = nil
    local h = inst.hookStats[label]
    if not h then h = { n = 0, sum = 0, max = 0 }; inst.hookStats[label] = h end
    h.n = h.n + 1; h.sum = h.sum + dt; if dt > h.max then h.max = dt end
  end
  S.cur = prev
  if not res[1] then
    S.instanceError(inst, label, res[2])
    return false
  end
  return unpack(res, 1, maxn(res))
end

function S.instanceError(inst, label, e)
  if inst.dead then return end
  local msg, where, tb
  if type(e) == "table" then msg, where, tb = e.msg or tostring(e.message or "error"), e.where, e.tb else msg = tostring(e) end
  if type(e) == "table" and e.sfthrow then msg = tostring(e.message) end
  if S.isSFError(e) then msg = tostring(e.message) end
  -- shorten engine paths in message
  msg = msg:gsub("^[^\n]-engine/[%w_]+%.lua:%d+: ", "")
  if not where then where = msg:match("^SF:([%w_/%.%-]+%.txt:%d+):") or msg:match("^([%w_/%.%-]+%.txt:%d+):") end
  local entry = { inst = inst.name, t = math.floor(R.t * 1000 + 0.5) / 1000, hook = label, msg = msg, where = where, hint = S.hintFor(msg) }
  if tb then
    local frames = {}
    for file, line in tb:gmatch("([%w_/%.%-]+%.txt):(%d+):") do
      if R.files[file] and #frames < 4 then frames[#frames + 1] = file .. ":" .. line end
    end
    if #frames > 1 then entry.stack = table.concat(frames, " < ") end
  end
  R.report.errors[#R.report.errors + 1] = entry
  inst.dead = true
  inst.deadReason = msg
end

-- per-tick CPU moving average update (SF: avg += (total-avg)/N, total reset per tick)
local function cpuTickEnd(inst)
  local avg = inst.cpuAvg + (inst.cpuTick - inst.cpuAvg) / R.cpuN
  inst.cpuAvg = avg
  inst.cpuUsedLast = inst.cpuTick
  inst.cpuTick = 0
  if avg > inst.cpuPeak then inst.cpuPeak = avg end
  if avg > inst.quota and not inst.dead then
    S.instanceError(inst, "quota", { msg = fmt("CPU usage exceeded! (%dus, %d%%)", avg * 1e6, avg / inst.quota * 100) })
  end
end

S.cpuTickEnd = cpuTickEnd

-------------------------------------------------------------------------------- sandbox prototypes (built once per process)
S.impl = {}      -- impl[lib][fn] = function
S.implType = {}  -- implType[Type][method] = function
S.typeDefaults = {}

local function defaultFor(ty)
  if not ty or ty == "" then return nil end
  ty = ty:gsub("%?$", "")
  if ty:find("|") then ty = ty:match("^[^|]+") end
  if ty == "number" then return 0 elseif ty == "string" then return "" elseif ty == "boolean" then return false
  elseif ty == "table" then return {} elseif ty == "Vector" then return T.newV(0, 0, 0) elseif ty == "Angle" then return T.newA(0, 0, 0)
  elseif ty == "Color" then return T.newC(255, 255, 255, 255) elseif ty == "VMatrix" then return T.newM()
  elseif ty == "Entity" or ty == "Player" or ty == "Hologram" or ty == "Npc" or ty == "Vehicle" or ty == "Weapon" then return S.NULL_ENTITY and S.NULL_ENTITY()
  elseif API.types[ty] then return S.stubObject(ty) end
  return nil
end
S.defaultFor = defaultFor

-- Argument checks for stubs, from the documented parameter types. Only plain, required types are
-- checked, and nil is let through (SF docs often leave optional parameters unmarked).
local LUATYPES = { number = true, string = true, boolean = true, table = true, ["function"] = true }
local function argChecks(ps, isMethod)
  local list = {}
  local i = isMethod and 1 or 0
  for p in (ps or ""):gmatch("[^,]+") do
    i = i + 1
    local ty, name = p:match("^(%S+)%s+(%S+)$")
    if ty and not ty:find("[|?%.]") and ty ~= "any" then
      if LUATYPES[ty] then list[#list + 1] = { i, ty, name, 1 }
      elseif ty == "Vector" or ty == "Angle" then list[#list + 1] = { i, ty, name, 2 }
      elseif API.types[ty] then list[#list + 1] = { i, ty, name, 3 } end
    end
  end
  return #list > 0 and list or nil
end
local function runArgChecks(full, list, ...)
  for k = 1, #list do
    local c = list[k]
    local v = select(c[1], ...)
    if v ~= nil then
      local bad
      if c[4] == 1 then bad = type(v) ~= c[2]
      elseif c[4] == 2 then bad = getmetatable(v) ~= c[2]
      else bad = type(v) ~= "table" and type(v) ~= "userdata" end
      if bad then
        S.warn(fmt("%s: argument '%s' is a %s, expected %s (StarfallEx raises a type error here)", full, c[3], T.typeName(v), c[2]), nil, S.chipWhere(4))
      end
    end
  end
end

local function makeStub(full, rets, ps, isMethod)
  local rt = {}
  for r in (rets or ""):gmatch("[^,]+") do rt[#rt + 1] = r end
  local checks = argChecks(ps, isMethod)
  return function(...)
    S.unsim(full)
    if checks then runArgChecks(full, checks, ...) end
    if #rt == 0 then return end
    if #rt == 1 then return defaultFor(rt[1]) end
    local o = {}
    for i = 1, #rt do o[i] = defaultFor(rt[i]) end
    return unpack(o, 1, #rt)
  end
end
S.makeStub = makeStub

-------------------------------------------------------------------------------- permissions
-- Rules generated from StarfallEx source (sfperms.lua). Client provider settings: 1 own chip only,
-- 2 friends, 3 anyone, 4 blocked, 5 HUD connected. Usergroup settings (server): 1 admin, 2 anyone, 3 no one.
do
  local ok, pm = pcall(dofile, DIR .. "sfperms.lua")
  S.PERMS = ok and pm or { privs = {}, fn = {} }
end
local PERMS = S.PERMS

function S.permCheck(inst, key)
  local over = R.cfg.permissions
  if over and over[key] ~= nil then
    if over[key] == false then return false, "This function's permission is blocked!" end
    return true
  end
  local p = PERMS.privs[key]
  if not p then return true end
  if inst.isServer then
    if p.sv == 1 then
      if R.owner and R.owner.admin then return true end
      return false, "This function is admin only"
    elseif p.sv == 3 then return false, "This function's permission is blocked!" end
    return true
  end
  local s = p.cl
  if not s or s == 3 then return true end
  if inst.permOver and inst.permOver[key] then return true end
  if s == 1 then
    if inst.isOwner then return true end
    return false, "This function can only be used on the player's own chip"
  elseif s == 2 then
    if inst.isOwner or (inst.ply and inst.ply.friend) then return true end
    return false, "This function can only be used on the player's or their friends' chips"
  elseif s == 4 then return false, "This function's permission is blocked!"
  elseif s == 5 then
    if inst.ply and inst.ply.hud then return true end
    return false, "No HUD connected"
  end
  return true
end

-- Entity provider (permissions/providers_sh/entity.lua): privileges flagged ent=1 also ask who owns the target entity.
-- checkOwner / checkCanTool / checkCanPhysgun differ only in their refusal text (the server's "entities" setting);
-- a superadmin chip owner always passes (permissions' check() in that file), `owneraccess` is the
-- sf_permissions_entity_owneraccess convar (default 0: even the owner's own player entity is refused).
-- Scenario: "prop_protection": false (off) | true (default) | "admin" (admins bypass too);
--           "prop_protection_level": "owner" (default) | "tool" | "physgun"; "prop_protection_owneraccess": true.
local PP_TEXT = { owner = "You're not the owner of this prop", tool = "You can't toolgun this entity", physgun = "You can't physgun this entity" }
function S.entAccess(inst, rec)
  local cfg = R.cfg
  local pp = cfg.prop_protection
  if pp == false or R.scenarioLua then return true end
  local ow = R.owner
  if ow and (ow.superadmin or (pp == "admin" and ow.admin)) then return true end
  if not inst.isServer and inst.isOwner then return true end -- client: LocalPlayer() == instance.player
  if rec == ow and cfg.prop_protection_owneraccess then return true end
  if rec.owner == ow and ow ~= nil then return true end
  return false, PP_TEXT[cfg.prop_protection_level or "owner"] or PP_TEXT.owner
end

-- Wrap f with the permission checks SF runs first in that function. Functions whose checks can
-- never fail with default settings (and no scenario override) are returned as they are.
function S.guard(full, f, isServer)
  local rules = PERMS.fn[full]
  if not rules then return f end
  local keys, ownerMsg, entKeys = {}, nil, nil
  local over = R and R.cfg.permissions
  for _, r in ipairs(rules) do
    local key = r[1]
    local p0 = PERMS.privs[key]
    if p0 and p0.ent and (not r[2] or key == "entities.setRenderProperty") then
      entKeys = entKeys or {}
      entKeys[#entKeys + 1] = { key, r[2] and true or false }
    end
    if not r[2] then
      local om = key:match("^@owner:(.*)$")
      if om then
        if not isServer then ownerMsg = om end
      else
        local p = PERMS.privs[key]
        local can = (over and over[key] ~= nil) or (p and ((isServer and (p.sv == 1 or p.sv == 3)) or (not isServer and p.cl and p.cl ~= 3)))
        if can then keys[#keys + 1] = key end
      end
    end
  end
  if #keys == 0 and not ownerMsg and not entKeys then return f end
  local W2R = S.W2R
  return function(...)
    local inst = S.cur
    if inst then
      if ownerMsg and not inst.isOwner then error(ownerMsg, 2) end
      for i = 1, #keys do
        local ok, why = S.permCheck(inst, keys[i])
        if not ok then error("Permission " .. keys[i] .. ": " .. why, 2) end
      end
      if entKeys and R.cfg.prop_protection ~= false then
        local rec = W2R[(...)]
        -- a stale wrapper fails in the unwrap first ("Object no longer valid"); the world entity is never checked
        if rec and rec.valid and not rec.isWorld then
          for i = 1, #entKeys do
            -- conditional render rule: SF routes players to the (non-entity) player render privilege instead
            if not (entKeys[i][2] and rec.isPlayer) then
              local ok, why = S.entAccess(inst, rec)
              if not ok then error("Permission " .. entKeys[i][1] .. ": " .. why, 2) end
            end
          end
        end
      end
    end
    return f(...)
  end
end

local stubObjMeta = {}
function S.stubObject(ty)
  local m = stubObjMeta[ty]
  if not m then
    local meth = {}
    local function fill(t)
      local Ty = API.types[t]; if not Ty then return end
      if Ty.inherits then fill(Ty.inherits) end
      for name, s in pairs(Ty.fn) do
        if name:sub(1, 2) ~= "__" then
          local _, ps, rs = sig(s)
          meth[name] = (S.implType[t] and S.implType[t][name]) or makeStub(t .. ":" .. name, rs, ps, true)
        end
      end
    end
    fill(ty)
    m = { __index = meth, __metatable = ty, __tostring = function() return ty .. " [sfsim stand-in]" end }
    stubObjMeta[ty] = m
  end
  return setmetatable({}, m)
end

local proto = {} -- proto[isServer] = { libs = {name=table}, globals = {name=value} }
function S.buildProto(isServer)
  local key = isServer and "sv" or "cl"
  if proto[key] then return proto[key] end
  local libs, globals = {}, {}
  for ln, L in pairs(API.libs) do
    local tbl = {}
    local any = realmOK(L.realm, isServer)
    for fn, s in pairs(L.fn) do
      local realm, ps, rs = sig(s)
      if realmOK(realm, isServer) then
        any = true
        local impl = S.impl[ln] and S.impl[ln][fn]
        local full = (ln == "builtins" and "" or ln .. ".") .. fn
        tbl[fn] = S.guard(full, impl or makeStub(full, rs, ps), isServer)
      end
    end
    if S.implExtra and S.implExtra[ln] then for k, v in pairs(S.implExtra[ln]) do tbl[k] = v end end
    if ln == "builtins" then
      for k, v in pairs(tbl) do globals[k] = v end
    elseif any then
      libs[ln] = tbl
    end
  end
  proto[key] = { libs = libs, globals = globals }
  return proto[key]
end

-- type method tables per realm, with inheritance
local methodCache = {}
function S.methodsFor(tname, isServer)
  local key = tname .. (isServer and ":sv" or ":cl")
  if methodCache[key] then return methodCache[key] end
  local meth = {}
  local function fill(t)
    local Ty = API.types[t]; if not Ty then return end
    if Ty.inherits then fill(Ty.inherits) end
    for name, s in pairs(Ty.fn) do
      if name:sub(1, 2) ~= "__" then
        local realm, ps, rs = sig(s)
        if realmOK(realm, isServer) then
          local impl = S.implType[t] and S.implType[t][name]
          if not impl and S.genericMethod then impl = S.genericMethod(t, name, rs) end
          meth[name] = S.guard(t .. ":" .. name, impl or makeStub(t .. ":" .. name, rs, ps, true), isServer)
        else
          meth[name] = nil
        end
      end
    end
  end
  fill(tname)
  local own = S.implType[tname]
  if own then for name, f in pairs(own) do if meth[name] ~= nil then meth[name] = S.guard(tname .. ":" .. name, f, isServer) end end end
  methodCache[key] = meth
  return meth
end

-------------------------------------------------------------------------------- instances
local function shallow(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end

function S.newInstance(isServer, ply, name)
  local inst = {
    name = name, isServer = isServer, ply = ply, isOwner = (ply == nil) or ply.isOwner,
    hooks = {}, timers = {}, timerByName = {}, netRecv = {}, depth = 0,
    cpuTick = 0, cpuAvg = 0, cpuPeak = 0, cpuUsedLast = 0, hookStats = {},
    wrap = setmetatable({}, { __mode = "k" }), required = {}, userHooks = {},
    netBurst = 80000, printBurst = 10000, holoCount = 0,
  }
  inst.quota = cpuQuota(inst)
  local pr = S.buildProto(isServer)
  local env = shallow(pr.globals)
  for ln, tbl in pairs(pr.libs) do env[ln] = shallow(tbl) end
  env._G = env
  env.SERVER = isServer
  env.CLIENT = not isServer
  for alias, target in pairs(API.aliases) do env[alias] = env[target] end
  if env.trace then env.trace.trace = env.trace.line end
  if env.math then env.math.pi = math.pi; env.math.huge = math.huge end
  for en, vals in pairs(S.ENUMS) do env[en] = vals end
  env.__SFSIM_CFG = S.cfgMerge
  inst.env = env
  if S.onInstance then S.onInstance(inst) end
  return inst
end

function S.addHook(inst, name, id, fn)
  name = name:lower()
  local h = inst.hooks[name]
  if not h then h = { list = {}, byId = {} }; inst.hooks[name] = h end
  if h.byId[id] then
    for i, e in ipairs(h.list) do if e[1] == id then e[2] = fn; return end end
  end
  h.byId[id] = fn
  h.list[#h.list + 1] = { id, fn }
  R.usedHooks[name] = true
end
function S.removeHook(inst, name, id)
  name = name:lower()
  local h = inst.hooks[name]; if not h or not h.byId[id] then return end
  h.byId[id] = nil
  for i, e in ipairs(h.list) do if e[1] == id then table.remove(h.list, i) break end end
end

-- Run hook `name` on inst; returns first non-nil result (SF semantics)
function S.runHook(inst, name, ...)
  local h = inst.hooks[name]
  if not h or inst.dead then return end
  local list = h.list
  if #list == 1 then
    return select(2, S.call(inst, name, list[1][2], ...))
  end
  local snapshot = {}
  for i = 1, #list do snapshot[i] = list[i][2] end
  for i = 1, #snapshot do
    local r = { S.call(inst, name, snapshot[i], ...) }
    if inst.dead then return end
    if r[2] ~= nil then return unpack(r, 2, maxn(r)) end
  end
end
function S.hasHook(inst, name) local h = inst.hooks[name] return h and #h.list > 0 end

-- Timers
function S.runTimers(inst)
  local t = R.t
  local list = inst.timers
  local i = 1
  while i <= #list do
    local tm = list[i]
    if tm.removed then table.remove(list, i)
    else
      if not tm.paused and tm.next <= t + 1e-9 then
        if tm.reps > 0 then tm.left = tm.left - 1 end
        tm.next = tm.next + math.max(tm.delay, 1e-3)
        if tm.next < t then tm.next = t + math.max(tm.delay, 1e-3) end
        local done = tm.reps > 0 and tm.left <= 0
        if done then tm.removed = true; if tm.name then inst.timerByName[tm.name] = nil end end
        S.call(inst, tm.name and ("timer:" .. tm.name) or "timer.simple", tm.fn)
        if inst.dead then return end
      end
      i = i + 1
    end
  end
end

-------------------------------------------------------------------------------- CFG overrides
function S.cfgMerge(t)
  local over = R and R.cfgOver
  if not over or R.cfgApplied then return t end
  if S.cur and not S.cur.isServer and R.cfgAppliedClient and R.cfgAppliedClient[S.cur] then return t end
  for path, v in pairs(over) do
    local node, last = t, nil
    local parts = {}
    for p in tostring(path):gmatch("[^%.]+") do parts[#parts + 1] = tonumber(p) or p end
    for i = 1, #parts - 1 do
      if type(node[parts[i]]) ~= "table" then node = nil break end
      node = node[parts[i]]
    end
    local k = parts[#parts]
    if node == nil or node[k] == nil then
      S.warn("CFG key '" .. tostring(path) .. "' doesn't exist in the chip's CFG table (override ignored)")
    else
      local old = node[k]
      if type(old) == "table" and type(v) == "table" then
        local mt = getmetatable(old)
        if mt == "Color" then v = T.newC(v[1] or v.r, v[2] or v.g, v[3] or v.b, v[4] or v.a or 255)
        elseif mt == "Vector" then v = T.newV(v[1], v[2], v[3])
        elseif mt == "Angle" then v = T.newA(v[1], v[2], v[3]) end
      end
      node[k] = v
    end
  end
  return t
end

-------------------------------------------------------------------------------- files / require
function S.resolvePath(path, fromFile)
  path = path:gsub("\\", "/")
  if path:sub(1, 1) == "/" then path = path:sub(2) return R.files[path] and path or nil end
  local dir = fromFile and fromFile:match("^(.*/)") or ""
  local cand = dir .. path
  -- normalize ../ and ./
  local parts = {}
  for seg in cand:gmatch("[^/]+") do
    if seg == ".." then parts[#parts] = nil elseif seg ~= "." then parts[#parts + 1] = seg end
  end
  cand = table.concat(parts, "/")
  if R.files[cand] then return cand end
  if R.files[path] then return path end
  return nil
end

local compiled = {} -- cache by source text (bytecode string or function source)
function S.compileFile(path)
  local f = R.files[path]
  if f.fn_src then if f.cfgFound then R.cfgFound = true end return f.fn_src end
  local src = f.src
  local dirs = f.dirs
  src = P.glua(src)
  if R.cfgName and not f.cfgDone then
    local s2, found = P.injectCfg(src, R.cfgName)
    if found then src = s2; R.cfgFound = true; f.cfgFound = true end
  end
  f.fn_src = src
  return src
end

function S.runFile(inst, path)
  local f = R.files[path]
  local d = f.dirs
  if d.realm == "server" and not inst.isServer then return nil, "server" end
  if d.realm == "client" and inst.isServer then return nil, "client" end
  local src = S.compileFile(path)
  if R.cov then src = S.covSource(inst, path, src) end
  -- SF compiles chip files as "SF:<path>": errors read "SF:file.txt:3: ..." in game
  local fn, err = loadchunk(src, "@SF:" .. path, inst.env)
  if not fn then error({ msg = err, where = err:match("^([%w_/%.%-]+:%d+)") }, 0) end
  if IS_JIT and R.cfg.jit_chip ~= true then jit.off(fn, true) end
  return fn
end

-- Coverage source of a chip file: probes (P.coverProbes, cheap) or, when the file can't be instrumented, the line
-- hook (covHook, ~8x slower). Instrumented sources are cached per job (CFG overrides are applied at run time).
function S.covState()
  local C = R.job._cov
  if not C then C = { idx = {}, n = 0, lines = {}, src = {}, hookSrc = {} }; R.job._cov = C end
  return C
end
function S.covSource(inst, path, src)
  local C = S.covState()
  if C.src[path] == nil then
    C.n = C.n + 1
    C.idx[path] = C.n * 1000000
    local code, lines
    if os.getenv("SFSIM_COVERAGE_MODE") ~= "hook" then code, lines = P.coverProbes(src, C.idx[path]) end
    if code then C.src[path], C.lines[path] = code, lines
    else C.src[path] = false; C.hookSrc["@SF:" .. path] = true; C.anyHook = true end
  end
  if C.src[path] then rawset(inst.env, "__sfcov", R.covHits) return C.src[path] end
  R.covHook = true
  return src
end

-- Executable lines of a chip file (lines that own bytecode), for coverage totals. LuaJIT walks every nested
-- function prototype with jit.util; other Lua versions only see the main chunk's active lines.
function S.covLines(path)
  local src = S.compileFile(path)
  local fn = loadstring and loadstring(src, "@SF:" .. path) or load(src, "@SF:" .. path)
  if not fn then return {} end
  local lines = {}
  local okj, ju = pcall(require, "jit.util")
  if okj and ju then
    local function walk(p)
      local fi = ju.funcinfo(p)
      for pc = 1, (fi.bytecodes or 1) - 1 do
        local l = ju.funcinfo(p, pc).currentline
        if l and l > 0 then lines[l] = true end
      end
      for i = 1, (fi.gcconsts or 0) do
        local k = ju.funck(p, -i)
        if type(k) == "proto" then walk(k) end
      end
    end
    walk(fn)
  else
    local info = debug.getinfo(fn, "L")
    for l in pairs(info and info.activelines or {}) do lines[l] = true end
  end
  local out = {}
  for l in pairs(lines) do out[#out + 1] = l end
  table.sort(out)
  return out
end

-------------------------------------------------------------------------------- report helpers
local function round(x, n) local m = 10 ^ (n or 0) return math.floor(x * m + 0.5) / m end
S.round = round

-------------------------------------------------------------------------------- main run
S.ENUMS = {}

function S.prepareJob(job)
  -- one-time per job: files, directives
  local files = {}
  for p0, src in pairs(job.files) do
    local path = p0:gsub("\\", "/")  -- loop vars are const in Lua 5.5
    files[path] = { src = src, dirs = P.directives(src) }
  end
  job._files = files
  return job
end

local function copyFiles(files)
  local o = {}
  for k, f in pairs(files) do o[k] = { src = f.src, dirs = f.dirs, fn_src = f.fn_src } end
  return o
end

function S.newRun(job, variant)
  variant = variant or {}
  local cfg = {}
  for k, v in pairs(job) do cfg[k] = v end
  for k, v in pairs(variant) do if k ~= "cfg" then cfg[k] = v end end
  -- CFG overrides: the scenario's cfg and --set (job), then the variant's keys on top (opt/sweep send only their params)
  local cfgOver
  if job.cfg or variant.cfg then
    cfgOver = {}
    for k, v in pairs(job.cfg or {}) do cfgOver[k] = v end
    for k, v in pairs(variant.cfg or {}) do cfgOver[k] = v end
  end
  R = {
    job = job, cfg = cfg, t = 0, files = job._cachedFiles or copyFiles(job._files), entry = job.entry,
    report = { errors = setmetatable({}, S.ARR), warnings = setmetatable({}, S.ARR), prints = setmetatable({}, S.ARR), unsimulated = {}, net = {}, frames = setmetatable({}, S.ARR), track = {} },
    issueKeys = {}, usedHooks = {}, runHooks = {}, ents = {}, entList = {}, nextEnt = 1, netq = {},
    instances = {}, clients = {}, cpuN = cfg.cpu_window or 100, cpuScale = cfg.cpu_scale or (IS_JIT and 1 or 0.25),
    cfgOver = cfgOver, cfgName = job.cfg_table or "CFG", printBytes = 0, seed = cfg.seed or 1,
  }
  if cfg.coverage or S.ENV_COVERAGE then
    R.cov, R.covHits = {}, {}
    local C = S.covState()
    R.covHookSrc, R.covHook = C.hookSrc, C.anyHook
  end
  math.randomseed(R.seed)
  job._cachedFiles = job._cachedFiles or R.files -- reuse translated sources across runs
  if S.onRunStart then S.onRunStart(R) end
  return R
end

function S.finishReport()
  local rep = R.report
  rep.t_end = round(R.t, 3)
  rep.cpu = setmetatable({}, S.ARR)
  for _, inst in ipairs(R.instances) do
    local hooks, total, mainT = {}, 0, 0
    for label, h in pairs(inst.hookStats) do
      hooks[#hooks + 1] = { label, round(h.sum / h.n * 1e6), round(h.max * 1e6), h.n }
      if label == "main" then mainT = mainT + h.sum else total = total + h.sum end
    end
    table.sort(hooks, function(a, b) return a[2] * a[4] > b[2] * b[4] end)
    rep.cpu[#rep.cpu + 1] = { inst = inst.name, peak_pct = round(inst.cpuPeak / inst.quota * 100, 1), peak_us = round(inst.cpuPeak * 1e6), quota_us = round(inst.quota * 1e6), hot = setmetatable({ unpack(hooks, 1, math.min(4, #hooks)) }, S.ARR), dead = inst.dead or nil,
      run_us = round(total * 1e6), main_us = round(mainT * 1e6) }  -- run_us: all hook time except chip start-up
  end
  -- unknown hooks registered but never fired or hook.run by the chip
  for name in pairs(R.usedHooks) do
    if not API.hooks[name] and not R.runHooks[name] then
      local best = {}
      for hn, s in pairs(API.hooks) do
        local d = lev(name, hn)
        if d <= 3 then best[#best + 1] = { d, s:match("|([^|]*)$") } end
      end
      table.sort(best, function(a, b) return a[1] < b[1] end)
      S.warn("hook '" .. name .. "' is not a StarfallEx hook and the chip never hook.run()s it, so it never fires" .. (best[1] and (". Did you mean: " .. best[1][2]) or ""))
    end
  end
  if R.cfgOver and next(R.cfgOver) and not R.cfgFound then
    S.warn("CFG overrides given but no top-level `local " .. R.cfgName .. " = {...}` table was found in the chip")
  end
  return rep
end

return S
