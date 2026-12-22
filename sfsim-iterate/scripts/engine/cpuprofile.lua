-- sfsim CPU profiles: measured CPU cost of the target game environment.
-- gamedata/cpu_<name>.json (written by `sfsim.py cpu-profile`, from chips/fidelity_probes/cpu_probe.txt):
--   lua_scale  multiplier for the chip's own Lua time (GMod's 32-bit LuaJIT 2.0 vs the sim's LuaJIT)
--   quota_us   server CPU quota of that environment (optional)
--   game_us    in-game microseconds per call of each cpu_probe row; charged engine calls cost exactly this (below)
--   sim_us     the same rows measured in sfsim when the profile was built (lua_scale fit; not used for charging)
--   charges    old fitted charges (= game - lua_scale * sim_us); used only by a profile without game_us rows
--   costs_from a profile whose game_us rows this one uses (public: "dedicated ...")
-- Scenario: "cpu_profile": "dedicated" (default when the file exists), "singleplayer", ..., or false.
return function(S)
local J = S.J
local find = string.find
local R
local cache = {}
local ACTIVE = {} -- key -> seconds, for the current run

local function load(name)
  if cache[name] ~= nil then return cache[name] or nil end
  local f = io.open(S.DIR .. "gamedata/cpu_" .. name .. ".json", "rb")
  if not f then cache[name] = false return nil end
  local p = J.decode(f:read("*a")) f:close()
  cache[name] = p
  return p
end

-- Every engine function a profile may charge, with its cpu_probe row (sfsim.py CPU_CHARGED). Each call of one nets
-- exactly its game cost: the wrapper times the sim's own call, takes that time (x lua_scale) out of the chip's CPU and
-- charges game_us of the row flat (find.* also per result past the probe's count, see FIND_N0). The old way charged game - lua_scale * (sim cost cpu_probe measured), which went
-- negative when the sim's call here was faster than in the probe (find.byClass -28 us: an empty world here, a big
-- one in the probe), so hooks read < 0 us.
local ROW = {
  ["Entity.getPos"] = "Entity_getPos", ["Entity.getAngles"] = "Entity_getAngles", ["Entity.localToWorld"] = "Entity_localToWorld",
  ["Entity.getVelocity"] = "Entity_getVelocity", ["Entity.getClass"] = "Entity_getClass", ["Hologram.setPos"] = "Holo_setPos",
  ["Hologram.setAngles"] = "Holo_setAngles", ["Hologram.setColor"] = "Holo_setColor", ["PhysObj.getMass"] = "physobj_getMass",
  ["find.inSphere"] = "find_inSphere", ["find.byClass"] = "find_byClass", ["trace.line"] = "trace_line", ["trace.hull"] = "trace_hull",
  ["json.encode"] = "json_encode", ["builtins.localToWorld"] = "localToWorld", ["builtins.isValid"] = "isValid",
  ["timer.curtime"] = "timer_curtime", ["prop.create"] = "prop_create", ["hologram.create"] = "holo_create",
}
-- probe-arg-pollution: cpu_probe.txt builds some arguments inside the timed loop, so those rows also hold the cost of
-- building them. The chip pays for its own argument building as Lua time, so it is taken out here, using the rows of
-- the same profile. Values (us; row - args = charged):
--   Hologram.setPos    Holo_setPos(base + Vector(..)) - Vector_new - Vector_add
--                      dedicated 2.1196-0.3467-0.5162 = 1.2567; x64 15.0133-1.1237-0.9437 = 12.9459;
--                      singleplayer 17.2515-1.4217-0.8045 = 15.0253
--   Hologram.setAngles Holo_setAngles(Angle(..)) - Angle_new
--                      dedicated 1.3851-0.4157 = 0.9694; x64 13.3007-1.2143 = 12.0864; singleplayer 13.0505-1.2158 = 11.8347
--   trace.line         two (base + Vector(..)) args: - 2 Vector_new - 2 Vector_add
--                      dedicated 9.6596-2*0.3467-2*0.5162 = 7.9338; x64 25.995-2*1.1237-2*0.9437 = 21.8602;
--                      singleplayer 12.2583-2*1.4217-2*0.8045 = 7.8059
--   trace.hull         4 Vector(..), 2 of them + base: - 4 Vector_new - 2 Vector_add
--                      dedicated 18.3079-4*0.3467-2*0.5162 = 15.8887; x64 52.2875-4*1.1237-2*0.9437 = 45.9053;
--                      singleplayer 15.792-4*1.4217-2*0.8045 = 8.4962
--   prop.create        (base + Vector(..), Angle(), ..): - Vector_new - Vector_add - Angle_new
--                      dedicated 452.71-0.3467-0.5162-0.4157 = 451.4314; x64 430-1.1237-0.9437-1.2143 = 426.7183
--   hologram.create    same args: dedicated 287.98-1.2786 = 286.7014; x64 112-3.2817 = 108.7183
--                      (singleplayer has no spawn rows: prop.create and hologram.create are not charged there)
-- Not corrected (no row to take out; these charges hold a little argument cost):
--   Hologram.setColor  Color(..) is built in the loop; the probe has no Color_new row.
--   PhysObj.getMass    the row is prp:getPhysicsObject():getMass(); there is no getPhysicsObject row.
--   json.encode        the { 1, 2, 3, a = i } table is built in the loop; no row measures that constructor.
--   small "i % 10" style arithmetic in setter/trace arguments (< 1 lua_arith row each).
-- A row below 0 (timer_curtime -0.013 on dedicated: below the probe's resolution) is charged as 0.
local ARGS = {
  ["Hologram.setPos"] = { "Vector_new", "Vector_add" },
  ["Hologram.setAngles"] = { "Angle_new" },
  ["trace.line"] = { "Vector_new", "Vector_new", "Vector_add", "Vector_add" },
  ["trace.hull"] = { "Vector_new", "Vector_new", "Vector_new", "Vector_new", "Vector_add", "Vector_add" },
  ["prop.create"] = { "Vector_new", "Vector_add", "Angle_new" },
  ["hologram.create"] = { "Vector_new", "Vector_add", "Angle_new" },
}
local function gameCost(game, key)
  local us = game[ROW[key]]
  if not us then return nil end
  for _, a in ipairs(ARGS[key] or {}) do us = us - (game[a] or 0) end
  return us > 0 and us or 0
end

-- The wrapper: t0, the call, the bookkeeping, then t1. Taken out of the chip's CPU:
-- (W + LOOK + t1 - t0 - callback time) x lua_scale, where W is the wrapper's own time outside [t0, t1] minus one plain
-- Lua call (the probe subtracts a noop call too) and LOOK the sim's lookup of the function (obj:method, lib.fn, global),
-- both measured once per process (calibrate). The subtraction is clamped at >= 0.
-- A charged function that calls another one (nested) is not counted twice: the outer one charges only the rest.
-- Measured (tests/test_cpu.py negcharge, dedicated, N calls vs N empty Lua calls, after the fixes of Dec 2026):
-- a call nets game_us + 0.03..0.2 us (find.byClass +0.17..0.2, getPos/setPos/setAngles +0.04..0.09, isValid +0.03).
-- The rest is sim time this cannot time per call (interpreter time of the call instruction and return in chip code).
local clock, unpack = os.clock, unpack or table.unpack
-- The span is timed with CLOCK_MONOTONIC through the FFI (vDSO, ~20 ns a read here) when it can be: os.clock is a
-- syscall (~190 ns here), and the part of the two reads outside the span (W below) jittered by more than the
-- cheaper game costs. Spans are microseconds, so wall time = CPU time unless the process is preempted inside one; the
-- chip's CPU (core.lua) is os.clock CPU time, so a preempted span would take more out than the chip was timed for
-- (seen: neg_find read 105 us instead of ~320 us in 1 run of ~20). core.lua gives that back from S.spanWall (sum of
-- the spans) and S.mono (this clock) at the end of each call.
S.spanWall, S.mono = 0, nil
do
  local ok, ffi = pcall(require, "ffi")
  if ok and pcall(ffi.cdef, "typedef struct { long tv_sec; long tv_nsec; } sfsim_ts; int clock_gettime(int, sfsim_ts *);") then
    local ts, C = ffi.new("sfsim_ts"), ffi.C
    local okc = pcall(C.clock_gettime, 1, ts)
    if okc then clock = function() C.clock_gettime(1, ts) return tonumber(ts.tv_sec) + tonumber(ts.tv_nsec) * 1e-9 end S.mono = clock end
  end
end
local W, scale, acc = nil, 1, 0
-- Chip callbacks inside a charged call (the filter of find.* and trace.*) are chip code: their time stays the chip's.
-- Each one is timed (cbWrap/cbExit) and its time is kept out of the call's span; charged calls made inside it net their
-- own game_us (acc is restored, so the outer call does not take them out). cbT only grows: a call compares it with its
-- value at its start. A callback that errors and is caught inside the engine function (trace filters run under pcall)
-- never reaches cbExit: the call's book() closes it at its own end, so its time counts as chip time up to there (never
-- less than the truth).
local cbT, cbD = 0, 0
local sT, sA, sC = {}, {}, {}
local function cbClose(d, t)
  cbT = sC[d] + (t - sT[d])
  acc, cbD = sA[d], d - 1
end
local function cbExit(...)
  cbClose(cbD, clock())
  return ...
end
local function cbWrap(cb)
  return function(...)
    local d = cbD + 1
    cbD, sA[d], sC[d] = d, acc, cbT
    sT[d] = clock()
    return cbExit(cb(...))
  end
end
local function wrapArgs(...)
  local n = select("#", ...)
  for i = 1, n do
    if type((select(i, ...))) == "function" then
      local a = { ... }
      for k = i, n do if type(a[k]) == "function" then a[k] = cbWrap(a[k]) end end
      return unpack(a, 1, n)
    end
  end
  return ...
end
-- Functions that take a chip callback (a function filter).
local CB = { ["find.inSphere"] = true, ["find.byClass"] = true, ["trace.line"] = true, ["trace.hull"] = true }
-- find.* returns one wrapped entity per result: game_us holds the results the probe found (n0: find.byClass
-- "prop_physics" found its 1 prop; find.inSphere(base, 300) found 6 in the sim's copy of the probe world, the game's
-- count is not in the probe output). Each result past n0 adds PER: what SF's find.lua convert() does per result, one
-- Lua call (instance.WrapObject) and two table accesses (its wrapper cache, the result table), priced with the
-- profile's own game rows lua_closure_call + 2 x lua_table_rw (dedicated 0.329 + 2 x 0.0774 = 0.484 us). INFERRED
-- composition, NEEDS_IN_GAME: find with many results. The engine's own scan (C++ ents.FindByClass/FindInSphere over all
-- entities) is not priced by entity count: no game data. trace.* stays flat game_us (no data on length or entity
-- count either; its filter is chip CPU, see cbWrap).
local FIND_N0 = { ["find.byClass"] = 1, ["find.inSphere"] = 6 }
local PER = 0
-- Values each charged function returns (default 1). The wrapper keeps them in locals instead of passing varargs
-- through a second function: that call was most of the wrapper time outside the span (W).
local NRET = { ["Hologram.setPos"] = 0, ["Hologram.setAngles"] = 0, ["Hologram.setColor"] = 0, ["builtins.localToWorld"] = 2 }
-- LOOK[kind]: sim seconds the chip spends finding the function before the call (calibrate): obj:method() indexes the
-- object's metatable, lib.fn reads a global and a field, a builtin reads a global. The game rows hold the game's own
-- lookup (the probe times ent:getPos() against a local noop()), so the sim's lookup is taken out with the span.
local LOOK = { method = 0, lib = 0, builtin = 0 }
local function kindOf(key)
  local owner = key:match("^(%w+)%.")
  return S.implType[owner] and "method" or owner == "builtins" and "builtin" or "lib"
end
local function wrap(key, orig)
  local cb, nret, kind = CB[key], NRET[key] or 1, kindOf(key)
  local per, n0 = FIND_N0[key] ~= nil, FIND_N0[key] or 0
  -- All bookkeeping runs inside the span (before the last clock read), so the time outside it (W) is only the call
  -- into the wrapper, the ACTIVE lookup, half of each clock read and the return: the smaller W is, the less its error.
  local function book(g, t0, a0, c0, d0)
    if cbD > d0 then cbClose(d0 + 1, clock()) end -- a callback that errored inside (caught by the engine function)
    local inst = S.cur
    local span = clock() - t0 - (cbT - c0)
    S.spanWall = S.spanWall + span
    local x = (W + LOOK[kind] + span) * scale
    local c = g - (x > 0 and x or 0) - (acc - a0)
    acc = acc + c
    if inst and inst.callStart then inst.charge = (inst.charge or 0) + c end
  end
  local w = function(...)
    local g = ACTIVE[key]
    if not g then return orig(...) end
    local t0, a0, c0, d0 = clock(), acc, cbT, cbD
    local r1, r2
    if cb then r1, r2 = orig(wrapArgs(...)) else r1, r2 = orig(...) end
    if per and type(r1) == "table" and #r1 > n0 then g = g + (#r1 - n0) * PER end
    book(g, t0, a0, c0, d0)
    if nret == 1 then return r1 elseif nret == 0 then return end
    return r1, r2
  end
  return w
end
-- W: measured once per process at the first run start, under the conditions of a chip call: a count hook, the
-- collector stopped, a live instance. Wrapped noop(i) vs plain noop(i), minus the spans.
local function calibrate()
  local N, noop = 20000, function(a) return a end
  local f = wrap("_cal", noop)
  local inst = { callStart = clock(), charge = 0 }
  local prevCur, prevScale = S.cur, scale
  S.cur, W, scale, ACTIVE._cal = inst, 0, 1, 0
  local running = collectgarbage("isrunning")
  collectgarbage("stop")
  debug.sethook(function() end, "", 20000)
  -- the loops run interpreted, like chip code (core.lua jit.off()s every chip function); compiled, the plain loop
  -- folded to nothing and W read about 0.05 sim us (x lua_scale ~0.25 us) too low per call
  local loop = function(g, n) local a = clock() for i = 1, n do local x = g(i) end return clock() - a end
  if jit then jit.off(loop) end
  -- a round counts only if the process ran all of it (wall - CPU time < 20 us): with another process on the same core
  -- the rounds absorbed its time slices and W read high, so every call of that run netted less than game_us
  local cpu = os.clock
  local function rounds(fn)
    local out, tries = {}, 0
    while #out < 5 and tries < 50 do
      tries = tries + 1
      local w0, c0 = clock(), cpu()
      local a, b, c = fn()
      if (clock() - w0) - (cpu() - c0) < 20e-6 then out[#out + 1] = { a, b, c } end
    end
    if #out == 0 then S.warn("cpu_profile: the CPU was busy during calibration; charged calls may read low") out[1] = { fn() } end
    local res = {}
    for k = 1, #out[1] do
      local v = {}
      for r = 1, #out do v[r] = out[r][k] end
      table.sort(v)
      res[k] = v[math.floor((#v + 1) / 2)] / N
    end
    return unpack(res)
  end
  W = rounds(function()
    local plain = loop(noop, N)
    inst.charge = 0
    local tot = loop(f, N)
    return tot - plain + inst.charge -- inst.charge = -(sum of spans)
  end)
  debug.sethook()
  if running then collectgarbage("restart") end
  -- scale back to the run's lua_scale (it stayed 1 here before, so every first run of a process took the spans out
  -- unscaled: a call netted game_us + (lua_scale - 1) x its sim time)
  S.cur, ACTIVE._cal, acc, S.spanWall, scale = prevCur, nil, 0, 0, prevScale
  -- LOOK: the three lookups against reading an upvalue (the chip's local noop), interpreted, in a chip-like env
  if loadstring and setfenv then
    local fn = loadstring("local up, o, clock = ... return function(n) local a = clock() for i = 1, n do local f = up end "
      .. "local b = clock() for i = 1, n do local f = o.m end local c = clock() for i = 1, n do local f = lib.fn end "
      .. "local d = clock() for i = 1, n do local f = bf end local e = clock() return (c - b) - (b - a), (d - c) - (b - a), (e - d) - (b - a) end")
    local meth, env = {}, {}
    for i = 1, 200 do meth["m" .. i] = noop env["g" .. i] = noop end
    meth.m, env.bf, env.lib = noop, noop, { fn = noop }
    setfenv(fn, env)
    if jit then jit.off(fn, true) end
    local run = fn(noop, setmetatable({}, { __index = meth }), clock)
    local m, l, b = rounds(function() return run(N) end)
    LOOK.method, LOOK.lib, LOOK.builtin = math.max(0, m), math.max(0, l), math.max(0, b)
  end
end
-- Wrap the function the chip calls: S.guard adds SF's permission checks around the implementation, and the game
-- rows include those checks, so the timed span must include them too ("Type:method", "lib.fn", builtins bare).
local GUARDED = {}
for key in pairs(ROW) do
  local owner, fn = key:match("^(%w+)%.(%w+)$")
  GUARDED[S.implType[owner] and (owner .. ":" .. fn) or owner == "builtins" and fn or key] = key
end
local guard = S.guard
-- Functions that read the chip's own CPU in the middle of a call: core.lua's cpuSync folds the preemption give-back
-- first (else it appears only at the next CPU hook or at call end). cpuSync's own time is taken out.
local SYNC = { cpuUsed = true, cpuAverage = true, ["timer.systime"] = true }
function S.guard(full, f, isServer)
  local g = guard(full, f, isServer)
  local key = GUARDED[full]
  if SYNC[full] then
    return function(...)
      local inst = S.cur
      if inst and inst.callStart and S.cpuSync then
        local a = clock()
        S.cpuSync(inst)
        inst.charge = (inst.charge or 0) - (clock() - a) * R.cpuScale
      end
      return g(...)
    end
  end
  return key and wrap(key, g) or g
end
-- core.lua calls this when the outermost chip call ends: a charged call that errored left its callbacks open.
function S.cbReset() cbD = 0 end

-- GMod branch syntax: sfsim runs LuaJIT 2.1, GMod's live branch LuaJIT 2.0.4. The "\u{XXXX}" string escape is
-- 2.1-only: on live the whole file fails to compile ("invalid escape sequence near '"<text before it>'").
local function liveEscape(src)
  local i, n, line = 1, #src, 1
  local sub, find = string.sub, string.find
  while i <= n do
    local c = sub(src, i, i)
    if c == "\n" then line = line + 1 i = i + 1
    elseif c == "-" and sub(src, i, i + 1) == "--" then
      local lv = src:match("^%[(=*)%[", i + 2)
      if lv then
        local close = find(src, "]" .. lv .. "]", i, true) or n
        for _ in sub(src, i, close):gmatch("\n") do line = line + 1 end
        i = close + #lv + 2
      else
        local e = find(src, "\n", i, true) or n + 1
        i = e
      end
    elseif c == "[" and src:match("^%[=*%[", i) then
      local lv = src:match("^%[(=*)%[", i)
      local close = find(src, "]" .. lv .. "]", i, true) or n
      for _ in sub(src, i, close):gmatch("\n") do line = line + 1 end
      i = close + #lv + 2
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n do
        local d = sub(src, j, j)
        if d == "\\" then
          local e = sub(src, j + 1, j + 1)
          if e == "u" then return line, sub(src, i, j - 1) end
          if e == "\n" then line = line + 1 end
          j = j + 2
        elseif d == c or d == "\n" then break
        else j = j + 1 end
      end
      i = j + 1
    else i = i + 1 end
  end
end
function S.checkBranchSyntax(src, name)
  if not R or (R.cfg.gmod_branch or "live") ~= "live" then return nil end
  if not find(src, "\\u", 1, true) then return nil end
  local line, near = liveEscape(src)
  if line then
    local short = (name or ""):gsub("^@", "")
    return string.format("%s:%d: invalid escape sequence near '%s'", short, line, near)
  end
end

local prevStart = S.onRunStart
function S.onRunStart(run)
  if prevStart then prevStart(run) end
  R = run
  for k in pairs(ACTIVE) do ACTIVE[k] = nil end
  cbD = 0 -- callbacks left open by an error that reached chip code
  run.noHoloCharge = nil
  local name = run.cfg.cpu_profile
  if name == nil then name = "dedicated" end
  local p = name and load(name)
  if not p then
    if run.cfg.cpu_profile then S.warn("cpu_profile '" .. tostring(name) .. "': no gamedata/cpu_" .. tostring(name) .. ".json") end
    return
  end
  run.cpuProfile = name
  if not run.cfg.cpu_scale and p.lua_scale then run.cpuScale = p.lua_scale end
  scale = run.cpuScale
  if not run.cfg.cpu_server and p.quota_us then run.cfg.cpu_server = p.quota_us * 1e-6 end
  if not run.cfg.tickrate and p.tickrate then run.cfg.tickrate = p.tickrate end
  if not run.cfg.gmod_branch and p.branch then run.cfg.gmod_branch = p.branch end
  if run.cfg.engine_costs ~= false then
    if not W then calibrate() end
    -- game_us rows: from this profile, else from the profile its costs come from ("costs_from": "dedicated (...)")
    local game = p.game_us
    if not game and p.costs_from then
      local src = load(p.costs_from:match("^([%w_]+)"))
      game = src and src.game_us
    end
    if game then
      PER = ((game.lua_closure_call or 0) + 2 * (game.lua_table_rw or 0)) * 1e-6
      for k in pairs(ROW) do
        local us = gameCost(game, k)
        if us then ACTIVE[k] = us * 1e-6 end
      end
    else
      -- no probe rows: old fitted charges (game - lua_scale * probe sim cost), flat, never below 0
      PER = 0
      S.warn("cpu_profile '" .. name .. "' has no game_us rows: engine calls charged with its fitted 'charges' (clamped at 0)")
      for k, us in pairs(p.charges or {}) do ACTIVE[k] = (us > 0 and us or 0) * 1e-6 end
    end
    if ACTIVE["Hologram.setPos"] then run.noHoloCharge = true end
  end
end
end
