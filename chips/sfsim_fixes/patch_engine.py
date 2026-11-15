#!/usr/bin/env python3
"""Apply both sfsim fixes to one skill copy: python3 patch_engine.py <skill>/scripts/engine
1. Engine cost charging + measured hologram setter costs (charges.json from holo_cost.txt).
2. Vector / Angle / Color index rules exactly as StarfallEx libs_sh/vectors.lua, angles.lua, color.lua."""
import json, os, sys

ENG = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
COST = json.load(open(os.path.join(HERE, "charges.json")))


def patch(fname, pairs):
    p = os.path.join(ENG, fname)
    s = open(p).read()
    for a, b in pairs:
        if b in s:
            continue                                   # already applied
        assert s.count(a) == 1, (fname, s.count(a), a[:80])
        s = s.replace(a, b)
    open(p, "w").write(s)
    print("patched", fname)


# ---------------------------------------------------------------------------------------- core.lua
patch("core.lua", [
    ("S.cpuQuota = cpuQuota\n",
     "S.cpuQuota = cpuQuota\n\n"
     "-- Engine time the simulator does not spend itself (e.g. GMod's C++ inside a hologram setter).\n"
     "-- Library functions call S.charge(seconds); it counts like CPU the chip used (hook time, quota, cpuUsed).\n"
     "function S.charge(sec)\n"
     "  local inst = S.cur\n"
     "  if inst and inst.callStart and R.cfg.engine_costs ~= false then inst.charge = (inst.charge or 0) + sec end\n"
     "end\n"),
    ("  local elapsed = (clock() - inst.callStart) * R.cpuScale\n  local avg",
     "  local elapsed = (clock() - inst.callStart) * R.cpuScale + (inst.charge or 0)\n  local avg"),
    ("    t0 = clock(); inst.callStart = t0\n",
     "    t0 = clock(); inst.callStart = t0; inst.charge = 0\n"),
    ("    local dt = (clock() - t0) * R.cpuScale\n    inst.cpuTick = inst.cpuTick + dt\n",
     "    local dt = (clock() - t0) * R.cpuScale + (inst.charge or 0)\n    inst.charge = 0\n    inst.cpuTick = inst.cpuTick + dt\n"),
])

# a type's own implementation of an inherited method wins (e.g. Hologram:setColor over Entity:setColor)
patch("core.lua", [
    ("  fill(tname)\n",
     "  fill(tname)\n"
     "  local own = S.implType[tname]\n"
     "  if own then for name, f in pairs(own) do if meth[name] ~= nil then meth[name] = f end end end\n"),
])

# ---------------------------------------------------------------------------------------- libs.lua
rows = ",\n".join(f'  {m} = {{ {v["change"]}, {v["same"]} }}' for m, v in sorted(COST.items()))
holo_block = f'''
-- Measured engine cost of hologram setters, in microseconds: {{ value changed, same value again }}.
-- Source: chips/sfsim_fixes/holo_cost.txt, run 3x on a GMod dedicated server and 3x in sfsim on the same
-- machine; charge = (game - empty loop) - (sfsim - empty loop). Disable with "engine_costs": false.
local HOLO_COST = {{
{rows}
}}
S.HOLO_COST = HOLO_COST
local function holoCharge(e, name, a, b, c, d)
  local cost = HOLO_COST[name]
  if not cost then return end
  local last = e._set
  if not last then last = {{}}; e._set = last end
  local k = last[name]
  local same = k ~= nil and k[1] == a and k[2] == b and k[3] == c and k[4] == d
  if k then k[1], k[2], k[3], k[4] = a, b, c, d else last[name] = {{ a, b, c, d }} end
  S.charge((same and cost[2] or cost[1]) * 1e-6)
end
'''
patch("libs.lua", [
    ("function HL.setPos(self, v) local e = hr(self, \"setPos\"); ckV(v, 1, \"setPos\"); checkHoloOwner(e) if v.x ~= v.x then error(\"Position contains NaN\", 2) end setWorld(e, v, nil) end",
     holo_block +
     "function HL.setPos(self, v) local e = hr(self, \"setPos\"); ckV(v, 1, \"setPos\"); checkHoloOwner(e) if v.x ~= v.x then error(\"Position contains NaN\", 2) end setWorld(e, v, nil) holoCharge(e, \"setPos\", v.x, v.y, v.z) end"),
    ("function HL.setAngles(self, a) local e = hr(self, \"setAngles\"); ckA(a, 1, \"setAngles\"); checkHoloOwner(e) setWorld(e, nil, a) end",
     "function HL.setAngles(self, a) local e = hr(self, \"setAngles\"); ckA(a, 1, \"setAngles\"); checkHoloOwner(e) setWorld(e, nil, a) holoCharge(e, \"setAngles\", a.p, a.y, a.r) end"),
    ("function HL.setLocalPos(self, v) local e = hr(self); ckV(v, 1, \"setLocalPos\") e.pos = V(v.x, v.y, v.z) end",
     "function HL.setLocalPos(self, v) local e = hr(self); ckV(v, 1, \"setLocalPos\") e.pos = V(v.x, v.y, v.z) holoCharge(e, \"setLocalPos\", v.x, v.y, v.z) end"),
    ("function HL.setLocalAngles(self, a) local e = hr(self); ckA(a, 1, \"setLocalAngles\") e.ang = A(a.p, a.y, a.r) end",
     "function HL.setLocalAngles(self, a) local e = hr(self); ckA(a, 1, \"setLocalAngles\") e.ang = A(a.p, a.y, a.r) holoCharge(e, \"setLocalAngles\", a.p, a.y, a.r) end"),
    ("function HL.setScale(self, v) local e = hr(self, \"setScale\"); ckV(v, 1, \"setScale\") e.scale = V(v.x, v.y, v.z) end",
     "function HL.setScale(self, v) local e = hr(self, \"setScale\"); ckV(v, 1, \"setScale\") e.scale = V(v.x, v.y, v.z) holoCharge(e, \"setScale\", v.x, v.y, v.z) end\n"
     "-- inherited Entity setters, charged for holograms only (bodies copied so error/warning levels stay the same)\n"
     "function HL.setColor(self, c) local e = getent(self, \"setColor\") if getmetatable(c) ~= \"Color\" then error(\"bad argument #1 to 'setColor' (Color expected, got \" .. T.typeName(c) .. \")\", 2) end e.color = C(c.r, c.g, c.b, c.a) if e.isHolo then holoCharge(e, \"setColor\", c.r, c.g, c.b, c.a) end end\n"
     "function HL.setMaterial(self, m) local e = getent(self) e.material = tostring(m or \"\") if e.isHolo then holoCharge(e, \"setMaterial\", e.material) end end\n"
     "function HL.setNoDraw(self, b)\n"
     "  local e = getent(self); e.nodraw = b and true or false\n"
     "  if b and e.isHolo and S.cur.isServer then S.warn(\"setNoDraw(true) on a server hologram also stops it networking to clients (children/view entity break); hide with an alpha-0 color instead\", nil, S.chipWhere(3)) end\n"
     "  if e.isHolo then holoCharge(e, \"setNoDraw\", e.nodraw) end\n"
     "end\n"
     "function HL.setSkin(self, n) local e = getent(self, \"setSkin\") if type(n) ~= \"number\" then error(\"bad argument #1 to 'setSkin' (number expected, got \" .. T.typeName(n) .. \")\", 2) end e.skin = n if e.isHolo then holoCharge(e, \"setSkin\", n) end end\n"
     "function HL.getSkin(self) return getent(self).skin or 0 end"),
    ("function PL.setVelocity(self, v) pr(self).vel = V(v.x, v.y, v.z) end",
     "function PL.setVelocity(self, v) ckV(v, 1, \"setVelocity\"); pr(self).vel = V(v.x, v.y, v.z) end  -- same check as Entity / SF checkvector"),
    ("local function liveTick(inst) return inst.cpuTick + (inst.callStart and (clock() - inst.callStart) * R.cpuScale or 0) end",
     "local function liveTick(inst) return inst.cpuTick + (inst.callStart and ((clock() - inst.callStart) * R.cpuScale + (inst.charge or 0)) or 0) end"),
])

# ---------------------------------------------------------------------------------------- types.lua
VEC_IDX = '''VMeta.__index = function(t, k)
  local f = idx3[k]; if f then return rawget(t, f) end
  return VM[k]
end
VMeta.__newindex = function(t, k, v)
  local f = idx3[k]; if f then rawset(t, f, v) return end
  error("Vector has no field '" .. tostring(k) .. "'", 2)
end'''
VEC_NEW = '''-- Exactly StarfallEx libs_sh/vectors.lua: 1..3 / x y z are components; any other key is tried as a swizzle
-- ("xy", "zyx": up to 3 letters of x y z -> new Vector; otherwise nil). The swizzle runs #k, so a number,
-- boolean or nil key raises "attempt to get length of local 'k'" (read: line 112, write: line 81).
local XYZ = { x = "x", y = "y", z = "z" }
local function lenErr(k, line)
  error("starfall/libs_sh/vectors.lua:" .. line .. ": attempt to get length of local 'k' (a " .. type(k) .. " value)", 0)
end
VMeta.__index = function(t, k)
  local m = VM[k]; if m ~= nil then return m end
  local f = idx3[k]; if f then return rawget(t, f) end
  local tk = type(k)
  if tk ~= "string" and tk ~= "table" then lenErr(k, 112) end
  if tk == "table" then return nil end
  local out = { 0, 0, 0 }
  for i = 1, math.min(#k, 3) do
    local c = XYZ[k:sub(i, i)]
    if not c then return nil end            -- not a swizzle
    out[i] = rawget(t, c)
  end
  return V(out[1], out[2], out[3])
end
VMeta.__newindex = function(t, k, v)
  local f = idx3[k]; if f then rawset(t, f, v) return end
  local tk = type(k)
  if tk ~= "string" and tk ~= "table" then lenErr(k, 81) end
  if tk == "string" and (#k == 2 or #k == 3) and XYZ[k:sub(1, 1)] and XYZ[k:sub(2, 2)] and (#k == 2 or XYZ[k:sub(3, 3)]) then
    if getmetatable(v) ~= "Vector" then error("bad argument #3 to '__newindex' (Vector expected, got " .. T.typeName(v) .. ")", 2) end
    for i = 1, #k do rawset(t, XYZ[k:sub(i, i)], v[i]) end
    return
  end
  rawset(t, k, v)                           -- StarfallEx stores any other key
end'''
patch("types.lua", [
    (VEC_IDX, VEC_NEW),
    ('''AMeta.__newindex = function(t, k, v) local f = aidx[k]; if f then rawset(t, f, v) return end error("Angle has no field '" .. tostring(k) .. "'", 2) end''',
     '''AMeta.__newindex = function(t, k, v) local f = aidx[k]; if f then rawset(t, f, v) return end rawset(t, k, v) end  -- SF angles.lua stores any other key'''),
    ('''CMeta.__newindex = function(t, k, v) local f = cidx[k]; if f then rawset(t, f, v) return end error("Color has no field '" .. tostring(k) .. "'", 2) end''',
     '''CMeta.__newindex = function(t, k, v) local f = cidx[k]; if f then rawset(t, f, v) return end rawset(t, k, v) end  -- SF color.lua stores any other key'''),
])
