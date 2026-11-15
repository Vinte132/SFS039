-- sfsim CPU profiles: measured CPU cost of the target game environment.
-- gamedata/cpu_<name>.json (written by `sfsim.py cpu-profile`, from chips/fidelity_probes/cpu_probe.txt):
--   lua_scale  multiplier for the chip's own Lua time (GMod's 32-bit LuaJIT 2.0 vs the sim's LuaJIT)
--   quota_us   server CPU quota of that environment (optional)
--   charges    extra microseconds per call of an engine function, "Type.method" or "lib.fn"
--              (= game cost - lua_scale * sim cost), so measured calls cost what they cost in game
-- Scenario: "cpu_profile": "dedicated" (default when the file exists), "singleplayer", ..., or false.
return function(S)
local J = S.J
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

-- wrap every engine function a profile may charge (once per process; the charge comes from ACTIVE)
local KEYS = {
  "Entity.getPos", "Entity.getAngles", "Entity.localToWorld", "Entity.getVelocity", "Entity.getClass",
  "Hologram.setPos", "Hologram.setAngles", "Hologram.setColor",
  "PhysObj.getMass", "find.inSphere", "find.byClass", "trace.line", "trace.hull", "json.encode",
  "builtins.localToWorld", "builtins.isValid", "timer.curtime", "prop.create", "hologram.create",
}
local charge = S.charge
for _, key in ipairs(KEYS) do
  local owner, fn = key:match("^(%w+)%.(%w+)$")
  local tbl = S.implType[owner] or S.impl[owner]
  local orig = tbl and tbl[fn]
  if orig then
    tbl[fn] = function(...)
      local c = ACTIVE[key]
      if c then charge(c) end
      return orig(...)
    end
  end
end

local prevStart = S.onRunStart
function S.onRunStart(run)
  if prevStart then prevStart(run) end
  R = run
  for k in pairs(ACTIVE) do ACTIVE[k] = nil end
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
  if not run.cfg.cpu_server and p.quota_us then run.cfg.cpu_server = p.quota_us * 1e-6 end
  if not run.cfg.tickrate and p.tickrate then run.cfg.tickrate = p.tickrate end
  if run.cfg.engine_costs ~= false then
    for k, us in pairs(p.charges or {}) do ACTIVE[k] = us * 1e-6 end
    if p.charges and p.charges["Hologram.setPos"] then run.noHoloCharge = true end
  end
end
end
