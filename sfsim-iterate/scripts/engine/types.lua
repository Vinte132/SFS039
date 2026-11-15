-- SF value types: Vector, Angle, Color, VMatrix (Source engine conventions: degrees, x fwd, y left, z up).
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
local function V(x, y, z) return setmetatable({ x = x, y = y, z = z }, VMeta) end
T.newV = V
local idx3 = { "x", "y", "z" }
-- Exactly StarfallEx libs_sh/vectors.lua: 1..3 / x y z are components; any other key is tried as a swizzle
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
end
local function isV(v) return getmetatable(v) == "Vector" end
T.isV = isV
local function ckV(v, name, n) if getmetatable(v) ~= "Vector" then error(fmt("bad argument #%d to '%s' (Vector expected, got %s)", n, name, T.typeName(v)), 3) end return v end
T.ckV = ckV
VMeta.__add = function(a, b) ckV(a, "+", 1); ckV(b, "+", 2); return V(a.x + b.x, a.y + b.y, a.z + b.z) end
VMeta.__sub = function(a, b) ckV(a, "-", 1); ckV(b, "-", 2); return V(a.x - b.x, a.y - b.y, a.z - b.z) end
VMeta.__unm = function(a) return V(-a.x, -a.y, -a.z) end
VMeta.__mul = function(a, b)
  if type(a) == "number" then return V(b.x * a, b.y * a, b.z * a) end
  if type(b) == "number" then return V(a.x * b, a.y * b, a.z * b) end
  ckV(a, "*", 1); ckV(b, "*", 2); return V(a.x * b.x, a.y * b.y, a.z * b.z)
end
VMeta.__div = function(a, b)
  if type(b) == "number" then return V(a.x / b, a.y / b, a.z / b) end
  if type(a) == "number" then return V(a / b.x, a / b.y, a / b.z) end
  return V(a.x / b.x, a.y / b.y, a.z / b.z)
end
VMeta.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
-- SF: table.concat(a, " ", 1, 3) = Lua number format (%.14g), not %g
VMeta.__tostring = function(a) return a.x .. " " .. a.y .. " " .. a.z end
VMeta.__tojson = function(a) return { a.x, a.y, a.z } end

function VM.clone(a) return V(a.x, a.y, a.z) end
function VM.set(a, b) a.x, a.y, a.z = b.x, b.y, b.z return a end
function VM.setX(a, v) a.x = v return a end
function VM.setY(a, v) a.y = v return a end
function VM.setZ(a, v) a.z = v return a end
function VM.setZero(a) a.x, a.y, a.z = 0, 0, 0 return a end
function VM.add(a, b) a.x, a.y, a.z = a.x + b.x, a.y + b.y, a.z + b.z return a end
function VM.sub(a, b) a.x, a.y, a.z = a.x - b.x, a.y - b.y, a.z - b.z return a end
function VM.mul(a, n) a.x, a.y, a.z = a.x * n, a.y * n, a.z * n return a end
function VM.div(a, n) a.x, a.y, a.z = a.x / n, a.y / n, a.z / n return a end
function VM.vmul(a, b) a.x, a.y, a.z = a.x * b.x, a.y * b.y, a.z * b.z return a end
function VM.vdiv(a, b) a.x, a.y, a.z = a.x / b.x, a.y / b.y, a.z / b.z return a end
function VM.dot(a, b) ckV(b, "dot", 1) return a.x * b.x + a.y * b.y + a.z * b.z end
function VM.cross(a, b) return V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
function VM.getLength(a) return sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end
function VM.getLengthSqr(a) return a.x * a.x + a.y * a.y + a.z * a.z end
function VM.getLength2D(a) return sqrt(a.x * a.x + a.y * a.y) end
function VM.getLength2DSqr(a) return a.x * a.x + a.y * a.y end
function VM.getDistance(a, b) ckV(b, "getDistance", 1) local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z return sqrt(x * x + y * y + z * z) end
function VM.getDistanceSqr(a, b) local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z return x * x + y * y + z * z end
function VM.getNormalized(a) local l = sqrt(a.x * a.x + a.y * a.y + a.z * a.z) if l == 0 then return V(0, 0, 0) end return V(a.x / l, a.y / l, a.z / l) end
function VM.normalize(a) local l = sqrt(a.x * a.x + a.y * a.y + a.z * a.z) if l > 0 then a.x, a.y, a.z = a.x / l, a.y / l, a.z / l end return a end
function VM.isZero(a) return a.x == 0 and a.y == 0 and a.z == 0 end
function VM.isEqualTol(a, b, t) return abs(a.x - b.x) <= t and abs(a.y - b.y) <= t and abs(a.z - b.z) <= t end
function VM.round(a, d) local m = 10 ^ (d or 0) a.x, a.y, a.z = floor(a.x * m + 0.5) / m, floor(a.y * m + 0.5) / m, floor(a.z * m + 0.5) / m return a end
function VM.withinAABox(a, mn, mx) return a.x >= math.min(mn.x, mx.x) and a.x <= math.max(mn.x, mx.x) and a.y >= math.min(mn.y, mx.y) and a.y <= math.max(mn.y, mx.y) and a.z >= math.min(mn.z, mx.z) and a.z <= math.max(mn.z, mx.z) end
function VM.getAngle(a)
  local p, y
  if a.y == 0 and a.x == 0 then y = 0; p = a.z > 0 and 270 or 90
  else
    y = deg(atan2f(a.y, a.x)); if y < 0 then y = y + 360 end
    p = deg(atan2f(-a.z, sqrt(a.x * a.x + a.y * a.y))); if p < 0 then p = p + 360 end
  end
  return T.newA(p, y, 0)
end
function VM.getAngleEx(a, up) return VM.getAngle(a) end
function VM.getColor(a) return T.newC(a.x * 255, a.y * 255, a.z * 255, 255) end

-------------------------------------------------------------------------------- Angle
local AM = {}
local AMeta = { __metatable = "Angle" }
T.AngleMeta = AMeta
local function A(p, y, r) return setmetatable({ p = p, y = y, r = r }, AMeta) end
T.newA = A
local aidx = { "p", "y", "r", pitch = "p", yaw = "y", roll = "r" }
AMeta.__index = function(t, k) local f = aidx[k]; if f then return rawget(t, f) end return AM[k] end
AMeta.__newindex = function(t, k, v) local f = aidx[k]; if f then rawset(t, f, v) return end rawset(t, k, v) end  -- SF angles.lua stores any other key
local function isA(v) return getmetatable(v) == "Angle" end
T.isA = isA
AMeta.__add = function(a, b) return A(a.p + b.p, a.y + b.y, a.r + b.r) end
AMeta.__sub = function(a, b) return A(a.p - b.p, a.y - b.y, a.r - b.r) end
AMeta.__unm = function(a) return A(-a.p, -a.y, -a.r) end
AMeta.__mul = function(a, b)
  if type(a) == "number" then return A(b.p * a, b.y * a, b.r * a) end
  if type(b) == "number" then return A(a.p * b, a.y * b, a.r * b) end
  return A(a.p * b.p, a.y * b.y, a.r * b.r)
end
AMeta.__div = function(a, b) if type(b) == "number" then return A(a.p / b, a.y / b, a.r / b) end return A(a.p / b.p, a.y / b.y, a.r / b.r) end
AMeta.__eq = function(a, b) return a.p == b.p and a.y == b.y and a.r == b.r end
AMeta.__tostring = function(a) return a.p .. " " .. a.y .. " " .. a.r end
AMeta.__tojson = function(a) return { a.p, a.y, a.r } end

-- basis vectors of an angle (Source AngleVectors): forward, right, up
local function basis(p, y, r)
  p, y, r = rad(p), rad(y), rad(r)
  local sp, cp, sy, cy, sr, cr = sin(p), cos(p), sin(y), cos(y), sin(r), cos(r)
  return cp * cy, cp * sy, -sp,
    -sr * sp * cy + cr * sy, -sr * sp * sy - cr * cy, -sr * cp,
    cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp
end
T.basis = basis
function AM.clone(a) return A(a.p, a.y, a.r) end
function AM.set(a, b) a.p, a.y, a.r = b.p, b.y, b.r return a end
function AM.setP(a, v) a.p = v return a end
function AM.setY(a, v) a.y = v return a end
function AM.setR(a, v) a.r = v return a end
function AM.setZero(a) a.p, a.y, a.r = 0, 0, 0 return a end
function AM.isZero(a) return a.p == 0 and a.y == 0 and a.r == 0 end
function AM.getForward(a) local fx, fy, fz = basis(a.p, a.y, a.r) return V(fx, fy, fz) end
function AM.getRight(a) local _, _, _, rx, ry, rz = basis(a.p, a.y, a.r) return V(rx, ry, rz) end
function AM.getUp(a) local _, _, _, _, _, _, ux, uy, uz = basis(a.p, a.y, a.r) return V(ux, uy, uz) end
function AM.round(a, d) local m = 10 ^ (d or 0) a.p, a.y, a.r = floor(a.p * m + 0.5) / m, floor(a.y * m + 0.5) / m, floor(a.r * m + 0.5) / m return a end

-- rotation matrix (3x3, columns forward,left,up) <-> angle
local function a2m(a)
  local fx, fy, fz, rx, ry, rz, ux, uy, uz = basis(a.p, a.y, a.r)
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

function VM.rotate(a, ang) local x, y, z = mvec3(a2m(ang), a.x, a.y, a.z) a.x, a.y, a.z = x, y, z return a end
function VM.getRotated(a, ang) return VM.rotate(V(a.x, a.y, a.z), ang) end
local function axisMat(ax, d)
  local l = sqrt(ax.x * ax.x + ax.y * ax.y + ax.z * ax.z); local x, y, z = ax.x / l, ax.y / l, ax.z / l
  local c, s = cos(rad(d)), sin(rad(d)); local t = 1 - c
  return { t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c }
end
T.axisMat = axisMat
function VM.rotateAroundAxis(a, ax, d, r) if r then d = deg(r) end local x, y, z = mvec3(axisMat(ax, d), a.x, a.y, a.z) return V(x, y, z) end
function AM.rotateAroundAxis(a, ax, d, r) if r then d = deg(r) end local na = m2a(mmul3(axisMat(ax, d), a2m(a))) a.p, a.y, a.r = na.p, na.y, na.r return a end

-- localToWorld / worldToLocal (GMod LocalToWorld/WorldToLocal)
function T.localToWorld(lp, la, op, oa)
  local m = a2m(oa)
  local x, y, z = mvec3(m, lp.x, lp.y, lp.z)
  return V(op.x + x, op.y + y, op.z + z), m2a(mmul3(m, a2m(la)))
end
function T.worldToLocal(wp, wa, op, oa)
  local mt = mT(a2m(oa))
  local x, y, z = mvec3(mt, wp.x - op.x, wp.y - op.y, wp.z - op.z)
  return V(x, y, z), m2a(mmul3(mt, a2m(wa)))
end

-------------------------------------------------------------------------------- Color
local CM = {}
local CMeta = { __metatable = "Color" }
T.ColorMeta = CMeta
local function C(r, g, b, a) return setmetatable({ r = r, g = g, b = b, a = a }, CMeta) end
T.newC = C
local cidx = { "r", "g", "b", "a" }
CMeta.__index = function(t, k) local f = cidx[k]; if f then return rawget(t, f) end return CM[k] end
CMeta.__newindex = function(t, k, v) local f = cidx[k]; if f then rawset(t, f, v) return end rawset(t, k, v) end  -- SF color.lua stores any other key
CMeta.__add = function(a, b) return C(a.r + b.r, a.g + b.g, a.b + b.b, a.a + b.a) end
CMeta.__sub = function(a, b) return C(a.r - b.r, a.g - b.g, a.b - b.b, a.a - b.a) end
CMeta.__mul = function(a, b)
  if type(a) == "number" then a, b = b, a end
  if type(b) == "number" then return C(a.r * b, a.g * b, a.b * b, a.a * b) end
  return C(a.r * b.r, a.g * b.g, a.b * b.b, a.a * b.a)
end
CMeta.__div = function(a, b) if type(b) == "number" then return C(a.r / b, a.g / b, a.b / b, a.a / b) end return C(a.r / b.r, a.g / b.g, a.b / b.b, a.a / b.a) end
CMeta.__eq = function(a, b) return a.r == b.r and a.g == b.g and a.b == b.b and a.a == b.a end
CMeta.__tostring = function(c) return c.r .. " " .. c.g .. " " .. c.b .. " " .. c.a end
CMeta.__concat = function(a, b) return tostring(a) .. tostring(b) end
CMeta.__tojson = function(c) return { c.r, c.g, c.b, c.a } end
function CM.clone(c) return C(c.r, c.g, c.b, c.a) end
function CM.set(c, o) c.r, c.g, c.b, c.a = o.r, o.g, o.b, o.a return c end
function CM.setR(c, v) c.r = v return c end
function CM.setG(c, v) c.g = v return c end
function CM.setB(c, v) c.b = v return c end
function CM.setA(c, v) c.a = v return c end
function CM.round(c, d) local m = 10 ^ (d or 0) c.r, c.g, c.b, c.a = floor(c.r * m + .5) / m, floor(c.g * m + .5) / m, floor(c.b * m + .5) / m, floor(c.a * m + .5) / m return c end
function CM.toHex(c, alpha) if alpha == false then return fmt("%02x%02x%02x", c.r, c.g, c.b) end return fmt("%02x%02x%02x%02x", c.r, c.g, c.b, c.a) end
function CM.hsvToRGB(c)
  local h, s, v = c.r, c.g, c.b
  local cc = v * s; local x = cc * (1 - abs((h / 60) % 2 - 1)); local m = v - cc
  local r, g, b
  if h < 60 then r, g, b = cc, x, 0 elseif h < 120 then r, g, b = x, cc, 0 elseif h < 180 then r, g, b = 0, cc, x
  elseif h < 240 then r, g, b = 0, x, cc elseif h < 300 then r, g, b = x, 0, cc else r, g, b = cc, 0, x end
  return C((r + m) * 255, (g + m) * 255, (b + m) * 255, c.a)
end
function CM.rgbToHSV(c)
  local r, g, b = c.r / 255, c.g / 255, c.b / 255
  local mx, mn = math.max(r, g, b), math.min(r, g, b)
  local d, h = mx - mn, 0
  if d > 0 then
    if mx == r then h = 60 * (((g - b) / d) % 6) elseif mx == g then h = 60 * ((b - r) / d + 2) else h = 60 * ((r - g) / d + 4) end
  end
  return C(h, mx == 0 and 0 or d / mx, mx, c.a)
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
    return V(m[1] * b.x + m[2] * b.y + m[3] * b.z + m[4], m[5] * b.x + m[6] * b.y + m[7] * b.z + m[8], m[9] * b.x + m[10] * b.y + m[11] * b.z + m[12])
  end
  return M(mul4(a.m, b.m))
end
MMeta.__add = function(a, b) local o = {} for i = 1, 16 do o[i] = a.m[i] + b.m[i] end return M(o) end
MMeta.__sub = function(a, b) local o = {} for i = 1, 16 do o[i] = a.m[i] - b.m[i] end return M(o) end
MMeta.__tostring = function(a) return "Matrix(" .. table.concat(a.m, ",") .. ")" end
MMeta.__tojson = function(a) return a.m end
local function copy16(m) local o = {} for i = 1, 16 do o[i] = m[i] end return o end
function MM.clone(a) return M(copy16(a.m)) end
function MM.set(a, b) a.m = copy16(b.m) return a end
function MM.setIdentity(a) a.m = { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 } return a end
function MM.isIdentity(a) local m = a.m for i = 1, 16 do if m[i] ~= ((i == 1 or i == 6 or i == 11 or i == 16) and 1 or 0) then return false end end return true end
function MM.translate(a, v) a.m = mul4(a.m, { 1, 0, 0, v.x, 0, 1, 0, v.y, 0, 0, 1, v.z, 0, 0, 0, 1 }) return a end
function MM.scale(a, v) a.m = mul4(a.m, { v.x, 0, 0, 0, 0, v.y, 0, 0, 0, 0, v.z, 0, 0, 0, 0, 1 }) return a end
function MM.rotate(a, ang)
  local r = a2m(ang)
  a.m = mul4(a.m, { r[1], r[2], r[3], 0, r[4], r[5], r[6], 0, r[7], r[8], r[9], 0, 0, 0, 0, 1 })
  return a
end
function MM.getTranslation(a) return V(a.m[4], a.m[8], a.m[12]) end
function MM.setTranslation(a, v) a.m[4], a.m[8], a.m[12] = v.x, v.y, v.z return a end
function MM.getScale(a) local m = a.m return V(sqrt(m[1] ^ 2 + m[5] ^ 2 + m[9] ^ 2), sqrt(m[2] ^ 2 + m[6] ^ 2 + m[10] ^ 2), sqrt(m[3] ^ 2 + m[7] ^ 2 + m[11] ^ 2)) end
function MM.setScale(a, v) local s = MM.getScale(a) local m = a.m for i = 0, 2 do m[i * 4 + 1] = m[i * 4 + 1] / s.x * v.x; m[i * 4 + 2] = m[i * 4 + 2] / s.y * v.y; m[i * 4 + 3] = m[i * 4 + 3] / s.z * v.z end return a end
function MM.getAngles(a) local m = a.m return m2a({ m[1], m[2], m[3], m[5], m[6], m[7], m[9], m[10], m[11] }) end
function MM.setAngles(a, ang) local r = a2m(ang) local m = a.m m[1], m[2], m[3], m[5], m[6], m[7], m[9], m[10], m[11] = r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] return a end
function MM.getForward(a) return V(a.m[1], a.m[5], a.m[9]) end
function MM.getRight(a) return V(-a.m[2], -a.m[6], -a.m[10]) end
function MM.getUp(a) return V(a.m[3], a.m[7], a.m[11]) end
function MM.getField(a, r, c) return a.m[(r - 1) * 4 + c] end
function MM.setField(a, r, c, v) a.m[(r - 1) * 4 + c] = v return a end
function MM.toTable(a) local m = a.m return { { m[1], m[2], m[3], m[4] }, { m[5], m[6], m[7], m[8] }, { m[9], m[10], m[11], m[12] }, { m[13], m[14], m[15], m[16] } } end
function MM.unpack(a) return unpack and unpack(a.m) or table.unpack(a.m) end
function MM.setUnpacked(a, ...) a.m = { ... } return a end
function MM.getInverseTR(a)
  local m = a.m
  local r = { m[1], m[5], m[9], m[2], m[6], m[10], m[3], m[7], m[11] }
  local tx, ty, tz = -(r[1] * m[4] + r[2] * m[8] + r[3] * m[12]), -(r[4] * m[4] + r[5] * m[8] + r[6] * m[12]), -(r[7] * m[4] + r[8] * m[8] + r[9] * m[12])
  return M({ r[1], r[2], r[3], tx, r[4], r[5], r[6], ty, r[7], r[8], r[9], tz, 0, 0, 0, 1 })
end
function MM.invertTR(a) a.m = MM.getInverseTR(a).m return true end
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
function MM.isRotationMatrix(a) return true end

-------------------------------------------------------------------------------- misc
function T.typeName(v)
  local mt = getmetatable(v)
  if type(mt) == "string" then return mt end
  return type(v)
end

return T
