-- SF value types: Vector, Angle, Color, VMatrix (Source engine conventions: degrees, x fwd, y left, z up).
local DIR = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or ""
local T = {}
local sin, cos, atan2, sqrt, rad, deg, floor, abs = math.sin, math.cos, math.atan2 or math.atan, math.sqrt, math.rad, math.deg, math.floor, math.abs
local setmetatable, getmetatable, type, rawget, fmt = setmetatable, getmetatable, type, rawget, string.format
local function atan2f(y, x) return atan2(y, x) end
if not math.atan2 then atan2f = function(y, x) return math.atan(y, x) end end

local function num(v, name, n) if type(v) ~= "number" then error(fmt("bad argument #%d to '%s' (number expected, got %s)", n, name, T.typeName(v)), 3) end return v end
T.num = num

-------------------------------------------------------------------------------- Vector
local VM = {}            -- methods
local VMeta = { __metatable = "Vector" }
T.VectorMeta = VMeta
T.VectorMethods = VM
-- Stored as SF stores them: { x, y, z } in slots 1..3, x/y/z through the metatable (libs_sh/vectors.lua).
local function V(x, y, z) return setmetatable({ x, y, z }, VMeta) end
T.newV = V
-- Any other key is tried as a swizzle ("xy", "zyx": up to 3 letters of x y z -> new Vector; otherwise nil). The swizzle
-- runs #k, so a number, boolean or nil key raises "attempt to get length of local 'k'" (read: line 112, write: line 81).
local xyz = { x = 1, y = 2, z = 3 }
local function lenErr(k, line)
  error("starfall/libs_sh/vectors.lua:" .. line .. ": attempt to get length of local 'k' (a " .. type(k) .. " value)", 0)
end
VMeta.__index = function(t, k)
  local f = xyz[k]; if f then return rawget(t, f) end
  local m = VM[k]; if m ~= nil then return m end
  local tk = type(k)
  if tk ~= "string" and tk ~= "table" then lenErr(k, 112) end
  if tk == "table" then return nil end
  local out = { 0, 0, 0 }
  for i = 1, math.min(#k, 3) do
    local c = xyz[k:sub(i, i)]
    if not c then return nil end            -- not a swizzle
    out[i] = rawget(t, c)
  end
  return V(out[1], out[2], out[3])
end
VMeta.__newindex = function(t, k, v)
  local f = xyz[k]; if f then rawset(t, f, v) return end
  local tk = type(k)
  if tk ~= "string" and tk ~= "table" then lenErr(k, 81) end
  if tk == "string" and (#k == 2 or #k == 3) and xyz[k:sub(1, 1)] and xyz[k:sub(2, 2)] and (#k == 2 or xyz[k:sub(3, 3)]) then
    if getmetatable(v) ~= "Vector" then error("bad argument #3 to '__newindex' (Vector expected, got " .. T.typeName(v) .. ")", 2) end
    for i = 1, #k do rawset(t, xyz[k:sub(i, i)], v[i]) end
    return
  end
  rawset(t, k, v)                           -- StarfallEx stores any other key
end
local function isV(v) return getmetatable(v) == "Vector" end
T.isV = isV
local function ckV(v, name, n) if getmetatable(v) ~= "Vector" then error(fmt("bad argument #%d to '%s' (Vector expected, got %s)", n, name, T.typeName(v)), 3) end return v end
T.ckV = ckV
-- SF does no type check in + and -: any two tables with numbers in 1..3 work (Vector + Angle); anything else is the plain
-- Lua index error. * and / take numbers and their own type.
local function ixErr(v, name, file) error("starfall/libs_sh/" .. file .. ".lua: attempt to index local '" .. name .. "' (a " .. type(v) .. " value)", 0) end
local function ck2(a, b, file) if type(a) ~= "table" then ixErr(a, "a", file) elseif type(b) ~= "table" then ixErr(b, "b", file) end end
local function ck1(v, file) if type(v) ~= "table" then ixErr(v, "v", file) end end
local function numErr(a, b, mt, fn)
  local v = b
  if getmetatable(a) ~= mt then v = a end
  error("Type mismatch (Expected number, got " .. T.typeName(v) .. ") in function " .. fn, 3)
end
T.numErr = numErr
VMeta.__add = function(a, b) ck2(a, b, "vectors"); return V(a[1] + b[1], a[2] + b[2], a[3] + b[3]) end
VMeta.__sub = function(a, b) ck2(a, b, "vectors"); return V(a[1] - b[1], a[2] - b[2], a[3] - b[3]) end
VMeta.__unm = function(a) return V(-a[1], -a[2], -a[3]) end
VMeta.__mul = function(a, b)
  if type(b) == "number" then return V(a[1] * b, a[2] * b, a[3] * b) end
  if type(a) == "number" then return V(b[1] * a, b[2] * a, b[3] * a) end
  local ma, mb = getmetatable(a), getmetatable(b)
  if ma == "Vector" and mb == "Vector" then return V(a[1] * b[1], a[2] * b[2], a[3] * b[3]) end
  if ma == "Vector" and mb == "Quaternion" then return T.vecMulQuat(a, b) end
  if ma == "Quaternion" then return T.QuatMeta.__mul(a, b) end
  numErr(a, b, "Vector", "__mul")
end
VMeta.__div = function(a, b)
  if type(b) == "number" then return V(a[1] / b, a[2] / b, a[3] / b) end
  if type(a) == "number" then return V(a / b[1], a / b[2], a / b[3]) end
  if getmetatable(a) == "Vector" and getmetatable(b) == "Vector" then return V(a[1] / b[1], a[2] / b[2], a[3] / b[3]) end
  numErr(a, b, "Vector", "__div")
end
VMeta.__eq = function(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
-- SF: table.concat(a, " ", 1, 3) = Lua number format (%.14g), not %g
VMeta.__tostring = function(a) return a[1] .. " " .. a[2] .. " " .. a[3] end
VMeta.__tojson = function(a) return { a[1], a[2], a[3] } end

function VM.clone(a) return V(a[1], a[2], a[3]) end
function VM.set(a, b) ck1(b, "vectors") a[1], a[2], a[3] = b[1], b[2], b[3] end
function VM.setX(a, v) a[1] = v return a end
function VM.setY(a, v) a[2] = v return a end
function VM.setZ(a, v) a[3] = v return a end
function VM.setZero(a) a[1], a[2], a[3] = 0, 0, 0 end
function VM.add(a, b) ck1(b, "vectors") a[1], a[2], a[3] = a[1] + b[1], a[2] + b[2], a[3] + b[3] end
function VM.sub(a, b) ck1(b, "vectors") a[1], a[2], a[3] = a[1] - b[1], a[2] - b[2], a[3] - b[3] end
function VM.mul(a, n) num(n, "mul", 1) a[1], a[2], a[3] = a[1] * n, a[2] * n, a[3] * n end
function VM.div(a, n) num(n, "div", 1) a[1], a[2], a[3] = a[1] / n, a[2] / n, a[3] / n end
function VM.vmul(a, b) ck1(b, "vectors") a[1], a[2], a[3] = a[1] * b[1], a[2] * b[2], a[3] * b[3] end
function VM.vdiv(a, b) ck1(b, "vectors") a[1], a[2], a[3] = a[1] / b[1], a[2] / b[2], a[3] / b[3] end
function VM.dot(a, b) ck1(b, "vectors") return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
function VM.cross(a, b) ck1(b, "vectors") return V(a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1]) end
function VM.getLength(a) return sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3]) end
function VM.getLengthSqr(a) return a[1] * a[1] + a[2] * a[2] + a[3] * a[3] end
function VM.getLength2D(a) return sqrt(a[1] * a[1] + a[2] * a[2]) end
function VM.getLength2DSqr(a) return a[1] * a[1] + a[2] * a[2] end
function VM.getDistance(a, b) ck1(b, "vectors") local x, y, z = a[1] - b[1], a[2] - b[2], a[3] - b[3] return sqrt(x * x + y * y + z * z) end
function VM.getDistanceSqr(a, b) ck1(b, "vectors") local x, y, z = a[1] - b[1], a[2] - b[2], a[3] - b[3] return x * x + y * y + z * z end
-- No zero check in SF: a zero vector normalizes to nan nan nan.
function VM.getNormalized(a) local l = sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3]) return V(a[1] / l, a[2] / l, a[3] / l) end
function VM.normalize(a) local l = sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3]) a[1], a[2], a[3] = a[1] / l, a[2] / l, a[3] / l end
function VM.isZero(a) return a[1] == 0 and a[2] == 0 and a[3] == 0 end
function VM.isEqualTol(a, b, t) return abs(a[1] - b[1]) <= t and abs(a[2] - b[2]) <= t and abs(a[3] - b[3]) <= t end
function VM.round(a, d) local m = 10 ^ (d or 0) a[1], a[2], a[3] = floor(a[1] * m + 0.5) / m, floor(a[2] * m + 0.5) / m, floor(a[3] * m + 0.5) / m end
function VM.withinAABox(a, mn, mx) return a[1] >= math.min(mn[1], mx[1]) and a[1] <= math.max(mn[1], mx[1]) and a[2] >= math.min(mn[2], mx[2]) and a[2] <= math.max(mn[2], mx[2]) and a[3] >= math.min(mn[3], mx[3]) and a[3] <= math.max(mn[3], mx[3]) end
function VM.getAngle(a)
  local n = sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
  if n == 0 then return T.newA(0, 0, 0) end
  return T.newA(deg(math.asin(-a[3] / n)) % 360, deg(atan2f(a[2], a[1])) % 360, 0)
end
-- Source SDK 2013 mathlib VectorAngles(forward, pseudoup, angles)
function VM.getAngleEx(a, up)
  ckV(up, "getAngleEx", 1)
  local fx, fy, fz = a[1], a[2], a[3]
  local lx, ly, lz = up[2] * fz - up[3] * fy, up[3] * fx - up[1] * fz, up[1] * fy - up[2] * fx
  local l = sqrt(lx * lx + ly * ly + lz * lz)
  if l > 0 then lx, ly, lz = lx / l, ly / l, lz / l end
  local xy = sqrt(fx * fx + fy * fy)
  if xy > 0.001 then
    return T.newA(deg(atan2f(-fz, xy)), deg(atan2f(fy, fx)), deg(atan2f(lz, ly * fx - lx * fy)))
  end
  return T.newA(deg(atan2f(-fz, xy)), deg(atan2f(-lx, ly)), 0)
end
function VM.getBasis(v)
  if v[3] < -0.9999999 then return V(0, -1, 0), V(-1, 0, 0) end
  local a = 1 / (1 + v[3])
  local b = -v[1] * v[2] * a
  return V(1 - v[1] * v[1] * a, b, -v[1]), V(b, 1 - v[2] * v[2] * a, -v[2])
end
function VM.getColor(a) return T.newC(a[1] * 255, a[2] * 255, a[3] * 255, 255) end

-------------------------------------------------------------------------------- Angle
local AM = {}
local AMeta = { __metatable = "Angle" }
T.AngleMethods = AM
T.AngleMeta = AMeta
local function A(p, y, r) return setmetatable({ p, y, r }, AMeta) end
T.newA = A
local aidx = { p = 1, y = 2, r = 3, pitch = 1, yaw = 2, roll = 3 }
AMeta.__index = function(t, k) local f = aidx[k]; if f then return rawget(t, f) end return AM[k] end
AMeta.__newindex = function(t, k, v) rawset(t, aidx[k] or k, v) end  -- SF angles.lua stores any other key
local function isA(v) return getmetatable(v) == "Angle" end
T.isA = isA
AMeta.__add = function(a, b) ck2(a, b, "angles"); return A(a[1] + b[1], a[2] + b[2], a[3] + b[3]) end
AMeta.__sub = function(a, b) ck2(a, b, "angles"); return A(a[1] - b[1], a[2] - b[2], a[3] - b[3]) end
AMeta.__unm = function(a) return A(-a[1], -a[2], -a[3]) end
AMeta.__mul = function(a, b)
  if type(b) == "number" then return A(a[1] * b, a[2] * b, a[3] * b) end
  if type(a) == "number" then return A(b[1] * a, b[2] * a, b[3] * a) end
  if isA(a) and isA(b) then return A(a[1] * b[1], a[2] * b[2], a[3] * b[3]) end
  numErr(a, b, "Angle", "__mul")
end
AMeta.__div = function(a, b)
  if type(b) == "number" then return A(a[1] / b, a[2] / b, a[3] / b) end
  if type(a) == "number" then return A(a / b[1], a / b[2], a / b[3]) end
  if isA(a) and isA(b) then return A(a[1] / b[1], a[2] / b[2], a[3] / b[3]) end
  numErr(a, b, "Angle", "__div")
end
AMeta.__eq = function(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
AMeta.__tostring = function(a) return a[1] .. " " .. a[2] .. " " .. a[3] end
AMeta.__tojson = function(a) return { a[1], a[2], a[3] } end

-- basis vectors of an angle (Source AngleVectors): forward, right, up
local function basis(p, y, r)
  p, y, r = rad(p), rad(y), rad(r)
  local sp, cp, sy, cy, sr, cr = sin(p), cos(p), sin(y), cos(y), sin(r), cos(r)
  return cp * cy, cp * sy, -sp,
    -sr * sp * cy + cr * sy, -sr * sp * sy - cr * cy, -sr * cp,
    cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp
end
T.basis = basis
function AM.clone(a) return A(a[1], a[2], a[3]) end
function AM.set(a, b) a[1], a[2], a[3] = b[1], b[2], b[3] end
function AM.setP(a, v) a[1] = v return a end
function AM.setY(a, v) a[2] = v return a end
function AM.setR(a, v) a[3] = v return a end
function AM.setZero(a) a[1], a[2], a[3] = 0, 0, 0 end
function AM.isZero(a) return a[1] == 0 and a[2] == 0 and a[3] == 0 end
function AM.getForward(a) local fx, fy, fz = basis(a[1], a[2], a[3]) return V(fx, fy, fz) end
function AM.getRight(a) local _, _, _, rx, ry, rz = basis(a[1], a[2], a[3]) return V(rx, ry, rz) end
function AM.getUp(a) local _, _, _, _, _, _, ux, uy, uz = basis(a[1], a[2], a[3]) return V(ux, uy, uz) end
function AM.round(a, d) local m = 10 ^ (d or 0) a[1], a[2], a[3] = floor(a[1] * m + 0.5) / m, floor(a[2] * m + 0.5) / m, floor(a[3] * m + 0.5) / m end

-- rotation matrix (3x3, columns forward,left,up) <-> angle
local function a2m(a)
  local fx, fy, fz, rx, ry, rz, ux, uy, uz = basis(a[1], a[2], a[3])
  return { fx, -rx, ux, fy, -ry, uy, fz, -rz, uz } -- row-major: m[row*3+col]
end
T.a2m = a2m
local function m2a(m)
  local fx, fy, fz = m[1], m[4], m[7]
  local lx, ly, lz = m[2], m[5], m[8]
  local uz = m[9]
  local xy = sqrt(fx * fx + fy * fy)
  local p, y, r
  if xy > 0.001 then
    y = deg(atan2f(fy, fx)); p = deg(atan2f(-fz, xy)); r = deg(atan2f(lz, uz))
  else
    y = deg(atan2f(-lx, ly)); p = deg(atan2f(-fz, xy)); r = 0
  end
  return A(p, y, r)
end
T.m2a = m2a
local function mmul3(a, b)
  local o = {}
  for i = 0, 2 do for j = 0, 2 do
    o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
  end end
  return o
end
T.mmul3 = mmul3
local function mvec3(m, x, y, z) return m[1] * x + m[2] * y + m[3] * z, m[4] * x + m[5] * y + m[6] * z, m[7] * x + m[8] * y + m[9] * z end
T.mvec3 = mvec3
local function mT(m) return { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] } end
T.mT = mT

local function ckA(v, name) if not isA(v) then error("Type mismatch (Expected Angle, got " .. T.typeName(v) .. ") in function " .. name, 3) end end
function VM.rotate(a, ang) ckA(ang, "rotate") a[1], a[2], a[3] = mvec3(a2m(ang), a[1], a[2], a[3]) end
function VM.getRotated(a, ang) ckA(ang, "getRotated") return V(mvec3(a2m(ang), a[1], a[2], a[3])) end
local function axisMat(ax, d)
  local l = sqrt(ax[1] * ax[1] + ax[2] * ax[2] + ax[3] * ax[3]); local x, y, z = ax[1] / l, ax[2] / l, ax[3] / l
  local c, s = cos(rad(d)), sin(rad(d)); local t = 1 - c
  return { t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c }
end
T.axisMat = axisMat
-- Both return a new value and leave self alone. Vector: degrees win when both are given; Angle: radians win.
function VM.rotateAroundAxis(a, ax, d, r) d = d and num(d, "rotateAroundAxis", 2) or deg(num(r, "rotateAroundAxis", 3)) return V(mvec3(axisMat(ax, d), a[1], a[2], a[3])) end
function AM.rotateAroundAxis(a, ax, d, r) d = r and deg(num(r, "rotateAroundAxis", 3)) or num(d, "rotateAroundAxis", 2) return m2a(mmul3(axisMat(ax, d), a2m(a))) end

-- localToWorld / worldToLocal (GMod LocalToWorld/WorldToLocal)
function T.localToWorld(lp, la, op, oa)
  local m = a2m(oa)
  local x, y, z = mvec3(m, lp[1], lp[2], lp[3])
  return V(op[1] + x, op[2] + y, op[3] + z), m2a(mmul3(m, a2m(la)))
end
function T.worldToLocal(wp, wa, op, oa)
  local mt = mT(a2m(oa))
  local x, y, z = mvec3(mt, wp[1] - op[1], wp[2] - op[2], wp[3] - op[3])
  return V(x, y, z), m2a(mmul3(mt, a2m(wa)))
end

-------------------------------------------------------------------------------- Color
local CM = {}
local CMeta = { __metatable = "Color" }
T.ColorMeta = CMeta
local function C(r, g, b, a) return setmetatable({ r, g, b, a }, CMeta) end
T.newC = C
local cidx = { r = 1, g = 2, b = 3, a = 4, h = 1, s = 2, v = 3, l = 3 }
CMeta.__index = function(t, k) local f = cidx[k]; if f then return rawget(t, f) end return CM[k] end
CMeta.__newindex = function(t, k, v) rawset(t, cidx[k] or k, v) end  -- SF color.lua stores any other key
local function isC(v) return getmetatable(v) == "Color" end
CMeta.__add = function(a, b) return C(a[1] + b[1], a[2] + b[2], a[3] + b[3], a[4] + b[4]) end
CMeta.__sub = function(a, b) return C(a[1] - b[1], a[2] - b[2], a[3] - b[3], a[4] - b[4]) end
CMeta.__mul = function(a, b)
  if type(b) == "number" then return C(a[1] * b, a[2] * b, a[3] * b, a[4] * b) end
  if type(a) == "number" then return C(b[1] * a, b[2] * a, b[3] * a, b[4] * a) end
  if isC(a) and isC(b) then return C(a[1] * b[1], a[2] * b[2], a[3] * b[3], a[4] * b[4]) end
  numErr(a, b, "Color", "__mul")
end
CMeta.__div = function(a, b)
  if type(b) == "number" then return C(a[1] / b, a[2] / b, a[3] / b, a[4] / b) end
  if type(a) == "number" then return C(b[1] / a, b[2] / a, b[3] / a, b[4] / a) end  -- number / color divides the color in SF
  if isC(a) and isC(b) then return C(a[1] / b[1], a[2] / b[2], a[3] / b[3], a[4] / b[4]) end
  numErr(a, b, "Color", "__div")
end
CMeta.__eq = function(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4] end
CMeta.__tostring = function(c) return c[1] .. " " .. c[2] .. " " .. c[3] .. " " .. c[4] end
CMeta.__concat = function(a, b) return tostring(a) .. tostring(b) end
CMeta.__tojson = function(c) return { c[1], c[2], c[3], c[4] } end
function CM.clone(c) return C(c[1], c[2], c[3], c[4]) end
function CM.set(c, o) c[1], c[2], c[3], c[4] = o[1], o[2], o[3], o[4] end
function CM.setR(c, v) c[1] = v return c end
function CM.setG(c, v) c[2] = v return c end
function CM.setB(c, v) c[3] = v return c end
function CM.setA(c, v) c[4] = v return c end
function CM.round(c, d) local m = 10 ^ (d or 0) c[1], c[2], c[3], c[4] = floor(c[1] * m + .5) / m, floor(c[2] * m + .5) / m, floor(c[3] * m + .5) / m, floor(c[4] * m + .5) / m end
function CM.toHex(c, alpha) if not alpha then return fmt("%02x%02x%02x", c[1], c[2], c[3]) end return fmt("%02x%02x%02x%02x", c[1], c[2], c[3], c[4]) end
function CM.hsvToRGB(c)
  local h, s, v = c[1] % 360, math.min(math.max(c[2], 0), 1), math.min(math.max(c[3], 0), 1)
  local cc = v * s; local x = cc * (1 - abs((h / 60) % 2 - 1)); local m = v - cc
  local r, g, b
  if h < 60 then r, g, b = cc, x, 0 elseif h < 120 then r, g, b = x, cc, 0 elseif h < 180 then r, g, b = 0, cc, x
  elseif h < 240 then r, g, b = 0, x, cc elseif h < 300 then r, g, b = x, 0, cc else r, g, b = cc, 0, x end
  return C((r + m) * 255, (g + m) * 255, (b + m) * 255, 255)
end
function CM.rgbToHSV(c)
  local r, g, b = c[1] / 255, c[2] / 255, c[3] / 255
  local mx, mn = math.max(r, g, b), math.min(r, g, b)
  local d, h = mx - mn, 0
  if d > 0 then
    if mx == r then h = 60 * (((g - b) / d) % 6) elseif mx == g then h = 60 * ((b - r) / d + 2) else h = 60 * ((r - g) / d + 4) end
  end
  return C(h, mx == 0 and 0 or d / mx, mx, 255)
end

-------------------------------------------------------------------------------- VMatrix (4x4 row-major, m[1..16])
local MM = {}
local MMeta = { __metatable = "VMatrix", __index = MM }
T.MatrixMeta = MMeta
local function M(t) return setmetatable({ m = t or { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 } }, MMeta) end
T.newM = M
local function mul4(a, b)
  local o = {}
  for i = 0, 3 do for j = 1, 4 do
    o[i * 4 + j] = a[i * 4 + 1] * b[j] + a[i * 4 + 2] * b[4 + j] + a[i * 4 + 3] * b[8 + j] + a[i * 4 + 4] * b[12 + j]
  end end
  return o
end
MMeta.__mul = function(a, b)
  if getmetatable(b) == "Vector" then
    local m = a.m
    return V(m[1] * b[1] + m[2] * b[2] + m[3] * b[3] + m[4], m[5] * b[1] + m[6] * b[2] + m[7] * b[3] + m[8], m[9] * b[1] + m[10] * b[2] + m[11] * b[3] + m[12])
  end
  if getmetatable(b) ~= "VMatrix" then error("Matrix must be multiplied with another matrix or vector on right hand side", 2) end
  return M(mul4(a.m, b.m))
end
MMeta.__add = function(a, b) local o = {} for i = 1, 16 do o[i] = a.m[i] + b.m[i] end return M(o) end
MMeta.__sub = function(a, b) local o = {} for i = 1, 16 do o[i] = a.m[i] - b.m[i] end return M(o) end
MMeta.__tostring = function(a) return "Matrix(" .. table.concat(a.m, ",") .. ")" end
MMeta.__tojson = function(a) return a.m end
local function copy16(m) local o = {} for i = 1, 16 do o[i] = m[i] end return o end
function MM.clone(a) return M(copy16(a.m)) end
function MM.set(a, b) a.m = copy16(b.m) end
function MM.setIdentity(a) a.m = { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 } end
function MM.isIdentity(a) local m = a.m for i = 1, 16 do if m[i] ~= ((i == 1 or i == 6 or i == 11 or i == 16) and 1 or 0) then return false end end return true end
function MM.translate(a, v) a.m = mul4(a.m, { 1, 0, 0, v[1], 0, 1, 0, v[2], 0, 0, 1, v[3], 0, 0, 0, 1 }) end
function MM.scale(a, v) a.m = mul4(a.m, { v[1], 0, 0, 0, 0, v[2], 0, 0, 0, 0, v[3], 0, 0, 0, 0, 1 }) end
function MM.rotate(a, ang)
  local r = a2m(ang)
  a.m = mul4(a.m, { r[1], r[2], r[3], 0, r[4], r[5], r[6], 0, r[7], r[8], r[9], 0, 0, 0, 0, 1 })
end
function MM.getTranslation(a) return V(a.m[4], a.m[8], a.m[12]) end
function MM.setTranslation(a, v) a.m[4], a.m[8], a.m[12] = v[1], v[2], v[3] end
function MM.getScale(a) local m = a.m return V(sqrt(m[1] ^ 2 + m[5] ^ 2 + m[9] ^ 2), sqrt(m[2] ^ 2 + m[6] ^ 2 + m[10] ^ 2), sqrt(m[3] ^ 2 + m[7] ^ 2 + m[11] ^ 2)) end
function MM.setScale(a, v) local s = MM.getScale(a) local m = a.m for i = 0, 2 do m[i * 4 + 1] = m[i * 4 + 1] / s[1] * v[1]; m[i * 4 + 2] = m[i * 4 + 2] / s[2] * v[2]; m[i * 4 + 3] = m[i * 4 + 3] / s[3] * v[3] end end
function MM.getAngles(a) local m = a.m return m2a({ m[1], m[2], m[3], m[5], m[6], m[7], m[9], m[10], m[11] }) end
function MM.setAngles(a, ang) local r = a2m(ang) local m = a.m m[1], m[2], m[3], m[5], m[6], m[7], m[9], m[10], m[11] = r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] end
function MM.getForward(a) return V(a.m[1], a.m[5], a.m[9]) end
function MM.getRight(a) return V(-a.m[2], -a.m[6], -a.m[10]) end
function MM.getUp(a) return V(a.m[3], a.m[7], a.m[11]) end
function MM.getField(a, r, c) return a.m[(r - 1) * 4 + c] end
function MM.setField(a, r, c, v) a.m[(r - 1) * 4 + c] = v end
function MM.toTable(a) local m = a.m return { { m[1], m[2], m[3], m[4] }, { m[5], m[6], m[7], m[8] }, { m[9], m[10], m[11], m[12] }, { m[13], m[14], m[15], m[16] } } end
function MM.unpack(a) return unpack and unpack(a.m) or table.unpack(a.m) end
function MM.setUnpacked(a, ...) a.m = { ... } end
function MM.getInverseTR(a)
  local m = a.m
  local r = { m[1], m[5], m[9], m[2], m[6], m[10], m[3], m[7], m[11] }
  local tx, ty, tz = -(r[1] * m[4] + r[2] * m[8] + r[3] * m[12]), -(r[4] * m[4] + r[5] * m[8] + r[6] * m[12]), -(r[7] * m[4] + r[8] * m[8] + r[9] * m[12])
  return M({ r[1], r[2], r[3], tx, r[4], r[5], r[6], ty, r[7], r[8], r[9], tz, 0, 0, 0, 1 })
end
function MM.invertTR(a) a.m = MM.getInverseTR(a).m end
function MM.getInverse(a)
  -- general 4x4 inverse (Gauss-Jordan)
  local n, inv = copy16(a.m), { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }
  for c = 0, 3 do
    local p = c
    for r = c + 1, 3 do if abs(n[r * 4 + c + 1]) > abs(n[p * 4 + c + 1]) then p = r end end
    if abs(n[p * 4 + c + 1]) < 1e-12 then return nil end
    for k = 1, 4 do n[c * 4 + k], n[p * 4 + k] = n[p * 4 + k], n[c * 4 + k]; inv[c * 4 + k], inv[p * 4 + k] = inv[p * 4 + k], inv[c * 4 + k] end
    local d = n[c * 4 + c + 1]
    for k = 1, 4 do n[c * 4 + k] = n[c * 4 + k] / d; inv[c * 4 + k] = inv[c * 4 + k] / d end
    for r = 0, 3 do if r ~= c then
      local f = n[r * 4 + c + 1]
      for k = 1, 4 do n[r * 4 + k] = n[r * 4 + k] - f * n[c * 4 + k]; inv[r * 4 + k] = inv[r * 4 + k] - f * inv[c * 4 + k] end
    end end
  end
  return M(inv)
end
function MM.invert(a) local i = MM.getInverse(a) if not i then return false end a.m = i.m return true end
function MM.isRotationMatrix(a)  -- orthonormal and right-handed (VMatrix::IsRotationMatrix, 0.01 tolerance)
  local f, r, u = MM.getForward(a), MM.getRight(a), MM.getUp(a)
  if abs(f:dot(f) - 1) > 0.01 or abs(r:dot(r) - 1) > 0.01 or abs(u:dot(u) - 1) > 0.01 then return false end
  if abs(f:dot(r)) > 0.01 or abs(f:dot(u)) > 0.01 or abs(r:dot(u)) > 0.01 then return false end
  return u:dot(r:cross(f)) > 0
end
function MM.setForward(a, v) local m = a.m m[1], m[5], m[9] = v[1], v[2], v[3] end
function MM.setRight(a, v) local m = a.m m[2], m[6], m[10] = -v[1], -v[2], -v[3] end
function MM.setUp(a, v) local m = a.m m[3], m[7], m[11] = v[1], v[2], v[3] end
function MM.scaleTranslation(a, n) num(n, "scaleTranslation", 1) local m = a.m m[4], m[8], m[12] = m[4] * n, m[8] * n, m[12] * n end
function MM.setAxisAngle(a, axis, ang)  -- radians
  local x, y, z, c, s = axis[1], axis[2], axis[3], cos(ang), sin(ang)
  local t = 1 - c
  a.m = { c + x * x * t, x * y * t - z * s, x * z * t + y * s, 0, x * y * t + z * s, c + y * y * t, y * z * t - x * s, 0,
    x * z * t - y * s, y * z * t + x * s, c + z * z * t, 0, 0, 0, 0, 1 }
end
function MM.getRotatedAroundAxis(a, axis, ang) local r = M() MM.setAxisAngle(r, axis, ang) return r * a end
function MM.getAxisAngle(a)
  local eps, m = 0.00001, a.m
  local m00, m01, m02, m10, m11, m12, m20, m21, m22 = m[1], m[2], m[3], m[5], m[6], m[7], m[9], m[10], m[11]
  if abs(m01 - m10) < eps and abs(m02 - m20) < eps and abs(m12 - m21) < eps then
    if abs(m01 + m10) < eps and abs(m02 + m20) < eps and abs(m12 + m21) < eps and abs(m00 + m11 + m22 - 3) < eps then return V(1, 0, 0), 0 end
    local xx, yy, zz, xy, xz, yz = (m00 + 1) / 2, (m11 + 1) / 2, (m22 + 1) / 2, (m01 + m10) / 4, (m02 + m20) / 4, (m12 + m21) / 4
    if xx > yy and xx > zz then
      if xx < eps then return V(0, 0.7071, 0.7071), math.pi end
      local x = sqrt(xx) return V(x, xy / x, xz / x), math.pi
    elseif yy > zz then
      if yy < eps then return V(0.7071, 0, 0.7071), math.pi end
      local y = sqrt(yy) return V(xy / y, y, yz / y), math.pi
    end
    if zz < eps then return V(0.7071, 0.7071, 0), math.pi end
    local z = sqrt(zz) return V(xz / z, yz / z, z), math.pi
  end
  local x, y, z = m21 - m12, m02 - m20, m10 - m01
  local s = sqrt(x * x + y * y + z * z)
  if abs(s) < eps then s = 1 end
  return V(x / s, y / s, z / s), math.acos(math.max(math.min((m00 + m11 + m22 - 1) / 2, 1), -1))
end

-------------------------------------------------------------------------------- misc
function T.typeName(v)
  local mt = getmetatable(v)
  if type(mt) == "string" then return mt end
  return type(v)
end

dofile(DIR .. "quaternion.lua")(T)

return T
