-- SF Quaternion (port of StarfallEx a631274 libs_sh/quaternion.lua): { r, i, j, k } in slots 1..4.
return function(T)
local sqrt, exp, log, sin, cos, acos, min, max, rad, deg = math.sqrt, math.exp, math.log, math.sin, math.cos, math.acos, math.min, math.max, math.rad, math.deg
local V, VM, AM = T.newV, T.VectorMethods, T.AngleMethods
local QM, QMeta = {}, { __metatable = "Quaternion" }
T.QuatMeta, T.QuatMethods = QMeta, QM
local function Q(r, i, j, k) return setmetatable({ r, i, j, k }, QMeta) end
T.newQ = Q
local function isQ(v) return getmetatable(v) == "Quaternion" end
local function clone(q) return Q(q[1], q[2], q[3], q[4]) end
local function clamp1(x) return max(-1, min(1, x)) end
local function lenSqr(q) return q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2 end
local function imLenSqr(q) return q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2 end
local function pack(q, r, i, j, k) q[1], q[2], q[3], q[4] = r, i, j, k end
local function scale(q, n) pack(q, q[1] * n, q[2] * n, q[3] * n, q[4] * n) end
local function norm(q) local l = sqrt(lenSqr(q)) pack(q, q[1] / l, q[2] / l, q[3] / l, q[4] / l) end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] + a[4] * b[4] end
local function mul(a, b)
  local a1, a2, a3, a4, b1, b2, b3, b4 = a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4]
  return Q(a1 * b1 - a2 * b2 - a3 * b3 - a4 * b4, a1 * b2 + a2 * b1 + a3 * b4 - a4 * b3,
    a1 * b3 + a3 * b1 + a4 * b2 - a2 * b4, a1 * b4 + a4 * b1 + a2 * b3 - a3 * b2)
end
local function qexp(q)
  local l, e = sqrt(imLenSqr(q)), exp(q[1])
  if l == 0 then return pack(q, e, 0, 0, 0) end
  local s = sin(l)
  pack(q, e * cos(l), e * (q[2] * s / l), e * (q[3] * s / l), e * (q[4] * s / l))
end
local function qlog(q)
  local l = sqrt(lenSqr(q))
  if l == 0 then return pack(q, -1e+100, 0, 0, 0) end
  norm(q)
  local a, il = acos(q[1]), sqrt(imLenSqr(q))
  if il ~= 0 then pack(q, log(l), a * q[2] / il, a * q[3] / il, a * q[4] / il) else pack(q, log(l), 0, 0, 0) end
end
local function inv(q) local l = lenSqr(q) if l > 0 then pack(q, q[1] / l, -q[2] / l, -q[3] / l, -q[4] / l) end end
local function conj(q) q[2], q[3], q[4] = -q[2], -q[3], -q[4] end
local function mod(q) if q[1] < 0 then scale(q, -1) end end
local function fromPYR(p, y, r)
  p, y, r = rad(p) * 0.5, rad(y) * 0.5, rad(r) * 0.5
  return mul({ cos(y), 0, 0, sin(y) }, mul({ cos(p), 0, sin(p), 0 }, { cos(r), sin(r), 0, 0 }))
end

-- fields r i j k, swizzles of up to 4 of them ("ri", "kjir")
local rijk = { r = 1, i = 2, j = 3, k = 4 }
local function lenErr(k) error("starfall/libs_sh/quaternion.lua: attempt to get length of local 'k' (a " .. type(k) .. " value)", 0) end
QMeta.__index = function(t, k)
  local f = rijk[k]; if f then return rawget(t, f) end
  local m = QM[k]; if m ~= nil then return m end
  if type(k) == "table" then return nil elseif type(k) ~= "string" then lenErr(k) end
  local o = { 0, 0, 0, 0 }
  for i = 1, min(#k, 4) do
    local c = rijk[k:sub(i, i)]
    if not c then return nil end
    o[i] = rawget(t, c)
  end
  return setmetatable(o, QMeta)
end
QMeta.__newindex = function(t, k, v)
  local f = rijk[k]; if f then rawset(t, f, v) return end
  if type(k) ~= "table" and type(k) ~= "string" then lenErr(k) end
  if type(k) == "string" and #k >= 2 and #k <= 4 and k:match("^[rijk]+$") then
    if not isQ(v) then error("Type mismatch (Expected Quaternion, got " .. T.typeName(v) .. ") in function __newindex", 2) end
    for i = 1, #k do rawset(t, rijk[k:sub(i, i)], rawget(v, i)) end
    return
  end
  rawset(t, k, v)
end
QMeta.__mul = function(a, b)
  if type(b) == "number" then local q = clone(a) scale(q, b) return q end
  if type(a) == "number" then local q = clone(b) scale(q, a) return q end
  if isQ(a) and isQ(b) then return mul(a, b) end
  if isQ(a) and T.isV(b) then return mul(a, { 0, b[1], b[2], b[3] }) end
  T.numErr(a, b, "Quaternion", "__mul")
end
QMeta.__div = function(a, b)
  if type(b) == "number" then return Q(a[1] / b, a[2] / b, a[3] / b, a[4] / b) end
  if type(a) == "number" then local l = lenSqr(b) return Q(a * b[1] / l, -a * b[2] / l, -a * b[3] / l, -a * b[4] / l) end
  if isQ(a) and isQ(b) then
    local a1, a2, a3, a4, b1, b2, b3, b4 = a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4]
    local l = lenSqr(b)
    return Q((a1 * b1 + a2 * b2 + a3 * b3 + a4 * b4) / l, (-a1 * b2 + a2 * b1 - a3 * b4 + a4 * b3) / l,
      (-a1 * b3 + a3 * b1 - a4 * b2 + a2 * b4) / l, (-a1 * b4 + a4 * b1 - a2 * b3 + a3 * b2) / l)
  end
  T.numErr(a, b, "Quaternion", "__div")
end
QMeta.__pow = function(a, b)
  if type(b) == "number" then local q = clone(a) qlog(q) scale(q, b) qexp(q) return q end
  if type(a) == "number" then
    if a == 0 then return Q(0, 0, 0, 0) end
    local q = clone(b) scale(q, log(a)) qexp(q) return q
  end
  T.numErr(a, b, "Quaternion", "__pow")
end
QMeta.__add = function(a, b)
  if type(b) == "number" then return Q(a[1] + b, a[2], a[3], a[4]) end
  if type(a) == "number" then return Q(b[1] + a, b[2], b[3], b[4]) end
  if isQ(a) and isQ(b) then return Q(a[1] + b[1], a[2] + b[2], a[3] + b[3], a[4] + b[4]) end
  T.numErr(a, b, "Quaternion", "__add")
end
QMeta.__sub = function(a, b)
  if type(b) == "number" then return Q(a[1] - b, a[2], a[3], a[4]) end
  if type(a) == "number" then return Q(a - b[1], -b[2], -b[3], -b[4]) end
  if isQ(a) and isQ(b) then return Q(a[1] - b[1], a[2] - b[2], a[3] - b[3], a[4] - b[4]) end
  T.numErr(a, b, "Quaternion", "__sub")
end
QMeta.__unm = function(q) return Q(-q[1], -q[2], -q[3], -q[4]) end
QMeta.__eq = function(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4] end
QMeta.__tostring = function(q) return table.concat(q, " ", 1, 4) end
QMeta.__tojson = function(q) return { q[1], q[2], q[3], q[4] } end

-- in-place methods return nothing (setR/I/J/K return self); get* methods return a new quaternion
function QM.pack(q, r, i, j, k) pack(q, r, i, j, k) end
function QM.unpack(q) return q[1], q[2], q[3], q[4] end
QM.clone = clone
function QM.set(q, o) pack(q, o[1], o[2], o[3], o[4]) end
function QM.setR(q, v) q[1] = v return q end
function QM.setI(q, v) q[2] = v return q end
function QM.setJ(q, v) q[3] = v return q end
function QM.setK(q, v) q[4] = v return q end
for name, f in pairs({ exp = qexp, log = qlog, conjugate = conj, inverse = inv, mod = mod, normalize = norm }) do
  QM[name] = function(q) f(q) end
end
for name, f in pairs({ getExp = qexp, getLog = qlog, getConjugate = conj, getInverse = inv, getMod = mod, getNormalized = norm }) do
  QM[name] = function(q) local o = clone(q) f(o) return o end
end
function QM.getForward(q)
  local w, x, y, z = q[1], q[2], q[3], q[4]
  return V(w * w + x * x - y * y - z * z, 2 * (y * x + z * w), 2 * (z * x - y * w))
end
function QM.getRight(q)
  local w, x, y, z = q[1], q[2], q[3], q[4]
  return V(2 * (z * w - x * y), x * x - w * w - y * y + z * z, -2 * (x * w + y * z))
end
function QM.getUp(q)
  local w, x, y, z = q[1], q[2], q[3], q[4]
  return V(2 * (y * w + x * z), 2 * (y * z - x * w), w * w - x * x - y * y + z * z)
end
function QM.getNorm(q) return sqrt(lenSqr(q)) end
function QM.getNormSqr(q) return lenSqr(q) end
function QM.dot(q, o) return dot(q, o) end
function QM.getVector(q) return V(q[2], q[3], q[4]) end
function QM.getMatrix(q, normalize)
  if normalize then q = clone(q) norm(q) end
  local w, x, y, z = q[1], q[2], q[3], q[4]
  return T.newM({ 1 - 2 * y * y - 2 * z * z, 2 * x * y - 2 * z * w, 2 * x * z + 2 * y * w, 0,
    2 * x * y + 2 * z * w, 1 - 2 * x * x - 2 * z * z, 2 * y * z - 2 * x * w, 0,
    2 * x * z - 2 * y * w, 2 * y * z + 2 * x * w, 1 - 2 * x * x - 2 * y * y, 0, 0, 0, 0, 0 }) -- the last 0 is SF's
end
-- roll of a frame whose left axis is y and whose yaw is known (shared by getEulerAngle and Vector:getQuaternion)
local function pitchYaw(x)
  local a = VM.getAngle(x)
  return a[1] > 180 and a[1] - 360 or a[1], a[2] > 180 and a[2] - 360 or a[2]
end
local function rollOf(y, yaw) return deg(acos(clamp1(VM.dot(y, VM.getRotated(V(0, 1, 0), T.newA(0, yaw, 0)))))) end
function QM.getEulerAngle(q)
  if lenSqr(q) == 0 then return T.newA(0, 0, 0) end
  q = clone(q) norm(q)
  local w, x, y, z = q[1], q[2], q[3], q[4]
  local p, yaw = pitchYaw(QM.getForward(q))
  local r = rollOf(V(2 * x * y - 2 * z * w, w * w - x * x + y * y - z * z, 2 * x * w + 2 * y * z), yaw)
  return T.newA(p, yaw, w * x + y * z < 0 and -r or r)
end
local function rotAngle(q) return deg(2 * acos(clamp1(q[1] / sqrt(lenSqr(q))))) end
function QM.getRotationAngle(q, full)
  if lenSqr(q) == 0 then return 0 end
  local a = rotAngle(q)
  return (not full and a > 180) and a - 360 or a
end
function QM.getRotationAxis(q)
  local l = sqrt(imLenSqr(q))
  if l == 0 then return V(0, 0, 1) end
  return V(q[2] / l, q[3] / l, q[4] / l)
end
function QM.getRotationVector(q)
  local l = sqrt(imLenSqr(q))
  if l == 0 then return V(0, 0, 0) end
  local a = QM.getRotationAngle(q) / l
  return V(q[2] * a, q[3] * a, q[4] * a)
end

-- StarfallEx bug, kept: vectors.lua:146 wraps the 4-part product as a Vector, so x is the real part (0) and the rotated
-- x, y, z sit in slots 2, 3, 4. Chips that want the rotated vector: (q * v * q:getConjugate()):getVector().
function T.vecMulQuat(v, q)
  local r = mul(mul(q, { 0, v[1], v[2], v[3] }), { q[1], -q[2], -q[3], -q[4] })
  local o = V(r[1], r[2], r[3])
  rawset(o, 4, r[4])
  return o
end
function VM.getQuaternion(v, up)
  if not up then return Q(0, v[1], v[2], v[3]) end
  local y = VM.getNormalized(VM.cross(up, v))
  local p, yaw = pitchYaw(v)
  local r = rollOf(y, yaw)
  return fromPYR(p, yaw, y[3] < 0 and -r or r)
end
function VM.getQuaternionFromAxis(v, ang)
  local a, h = VM.getNormalized(v), rad(T.num(ang, "getQuaternionFromAxis", 1)) * 0.5
  local s = sin(h)
  return Q(cos(h), a[1] * s, a[2] * s, a[3] * s)
end
function VM.getQuaternionFromRotation(v)
  local l = VM.getLength(v)
  if l == 0 then return Q(0, 0, 0, 0) end
  local h = rad((l + 180) % 360 - 180) * 0.5
  local s = sin(h) / l
  return Q(cos(h), v[1] * s, v[2] * s, v[3] * s)
end
function AM.getQuaternion(a) return fromPYR(a[1], a[2], a[3]) end

function T.slerpQuaternion(a, b, t)
  T.num(t, "slerpQuaternion", 3)
  if lenSqr(a) == 0 then return Q(0, 0, 0, 0) end
  b = clone(b)
  if dot(a, b) < 0 then scale(b, -1) end
  local o = clone(a)
  inv(o)
  o = mul(o, b)
  qlog(o) scale(o, t) qexp(o)
  return mul(a, o)
end
function T.nlerpQuaternion(a, b, t)
  T.num(t, "nlerpQuaternion", 3)
  local u, s = 1 - t, dot(a, b) < 0 and -t or t
  local o = Q(a[1] * u + b[1] * s, a[2] * u + b[2] * s, a[3] * u + b[3] * s, a[4] * u + b[4] * s)
  norm(o)
  return o
end
end
