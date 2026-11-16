-- SAMAS pure maths. NO GMod calls in this file: tests/math_test.lua and tests/math_fuzz.lua load it
-- with plain LuaJIT. Inputs may be GMod Vector/Angle (read through .x/.y/.z and .p/.y/.r) or plain
-- tables; outputs are plain tables {x,y,z} / {p,y,r} of Lua doubles.
--
-- Conventions (Source engine):
--   Angle (p, y, r) in degrees. Rotation matrix R columns: f = forward (local +x), l = left (local +y),
--   u = up (local +z). World = pos + R * local. right = -l.

local M = {}

local sqrt, abs, sin, cos, atan2, floor = math.sqrt, math.abs, math.sin, math.cos, math.atan2, math.floor
local min, max, huge = math.min, math.max, math.huge
local RAD, DEG = math.pi / 180, 180 / math.pi

M.EPS = 0.01

------------------------------------------------------------------ numbers
local function finite(n) return type(n) == "number" and n == n and n ~= huge and n ~= -huge end
M.finite = finite

-- wrap degrees into (-180, 180]
function M.normDeg(a)
	local r = a % 360
	if r > 180 then r = r - 360 end
	return r
end
local normDeg = M.normDeg

------------------------------------------------------------------ vectors
local function v(x, y, z) return { x = x, y = y, z = z } end
M.v = v

-- accepts Vector, {x=,y=,z=} or {1,2,3}
function M.vec(t)
	if t == nil then return v(0, 0, 0) end
	local x = t.x if x == nil then x = t[1] end
	local y = t.y if y == nil then y = t[2] end
	local z = t.z if z == nil then z = t[3] end
	return v(x or 0, y or 0, z or 0)
end

-- accepts Angle, {p=,y=,r=} or {1,2,3}
function M.ang(t)
	if t == nil then return { p = 0, y = 0, r = 0 } end
	local p = t.p if p == nil then p = t[1] end
	local y = t.y if y == nil then y = t[2] end
	local r = t.r if r == nil then r = t[3] end
	return { p = p or 0, y = y or 0, r = r or 0 }
end

local function add(a, b) return v(a.x + b.x, a.y + b.y, a.z + b.z) end
local function sub(a, b) return v(a.x - b.x, a.y - b.y, a.z - b.z) end
local function mul(a, s) return v(a.x * s, a.y * s, a.z * s) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function cross(a, b) return v(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
local function len(a) return sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end
local function normalize(a)
	local l = len(a)
	if l < 1e-300 then return nil end
	return v(a.x / l, a.y / l, a.z / l)
end
M.add, M.sub, M.mul, M.dot, M.cross, M.len, M.normalize = add, sub, mul, dot, cross, len, normalize
function M.dist(a, b) return len(sub(a, b)) end

------------------------------------------------------------------ rotation matrices
-- Source AngleMatrix
function M.angToMat(a)
	a = M.ang(a)
	local sp, cp = sin(a.p * RAD), cos(a.p * RAD)
	local sy, cy = sin(a.y * RAD), cos(a.y * RAD)
	local sr, cr = sin(a.r * RAD), cos(a.r * RAD)
	return {
		f = v(cp * cy, cp * sy, -sp),
		l = v(sr * sp * cy - cr * sy, sr * sp * sy + cr * cy, sr * cp),
		u = v(cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp),
	}
end
local angToMat = M.angToMat

local function apply(R, a) -- R * a
	return v(R.f.x * a.x + R.l.x * a.y + R.u.x * a.z,
		R.f.y * a.x + R.l.y * a.y + R.u.y * a.z,
		R.f.z * a.x + R.l.z * a.y + R.u.z * a.z)
end
local function applyT(R, a) -- R^T * a
	return v(dot(R.f, a), dot(R.l, a), dot(R.u, a))
end
-- Source MatrixAngles (gimbal threshold tightened for precision)
function M.matToAng(R)
	local f, l = R.f, R.l
	local xy = sqrt(f.x * f.x + f.y * f.y)
	local p = atan2(-f.z, xy) * DEG
	local y = 0
	if xy > 1e-12 then y = atan2(f.y, f.x) * DEG end
	-- roll from the well-conditioned part: Rx(r) = (Rz(y) Ry(p))^T R. Near pitch +-90 any yaw error is
	-- absorbed here, so the matrix round trip stays exact.
	local q = applyT(M.angToMat({ p = p, y = y, r = 0 }), l)
	local r = atan2(q.z, q.y) * DEG
	return { p = normDeg(p), y = normDeg(y), r = normDeg(r) }
end
local matToAng = M.matToAng

local function matMul(A, B) -- A * B
	return { f = apply(A, B.f), l = apply(A, B.l), u = apply(A, B.u) }
end
local function transpose(R)
	return {
		f = v(R.f.x, R.l.x, R.u.x),
		l = v(R.f.y, R.l.y, R.u.y),
		u = v(R.f.z, R.l.z, R.u.z),
	}
end
M.apply, M.applyT, M.matMul, M.transpose = apply, applyT, matMul, transpose

-- largest absolute element difference of two matrices
function M.matDiff(A, B)
	local d = 0
	for _, k in ipairs({ "f", "l", "u" }) do
		d = max(d, abs(A[k].x - B[k].x), abs(A[k].y - B[k].y), abs(A[k].z - B[k].z))
	end
	return d
end

-- axes of an angle: forward / right / up (and back / left / down)
function M.axis(a, name)
	local R = angToMat(a)
	if name == "forward" or name == "x" then return R.f
	elseif name == "back" then return mul(R.f, -1)
	elseif name == "left" or name == "y" then return R.l
	elseif name == "right" then return mul(R.l, -1)
	elseif name == "up" or name == "z" then return R.u
	elseif name == "down" then return mul(R.u, -1) end
	return nil
end
M.AXES = { forward = true, back = true, left = true, right = true, up = true, down = true }

function M.localToWorld(pos, ang, lpos, lang)
	local R = angToMat(ang)
	local wp = add(M.vec(pos), apply(R, M.vec(lpos)))
	return wp, matToAng(matMul(R, angToMat(lang)))
end

function M.worldToLocal(wpos, wang, pos, ang)
	local R = angToMat(ang)
	local lp = applyT(R, sub(M.vec(wpos), M.vec(pos)))
	return lp, matToAng(matMul(transpose(R), angToMat(wang)))
end

------------------------------------------------------------------ axis-angle
-- matrix -> unit axis + angle in degrees [0, 180]
function M.matToAxisAngle(R)
	local tr = R.f.x + R.l.y + R.u.z
	local c = (tr - 1) / 2
	local w = v(R.l.z - R.u.y, R.u.x - R.f.z, R.f.y - R.l.x) -- 2 sin(t) n
	local s = len(w) / 2
	local t = atan2(s, c)
	if s < 1e-15 and c > 0 then return v(0, 0, 1), 0 end
	local n
	if c > 0 then
		n = mul(w, 1 / (2 * s))
	else
		-- near 180: symmetric part (R + R^T)/2 - c I = (1 - c) n n^T
		local k = 1 - c
		local xx, yy, zz = (R.f.x - c) / k, (R.l.y - c) / k, (R.u.z - c) / k
		local xy = ((R.l.x + R.f.y) / 2) / k
		local xz = ((R.u.x + R.f.z) / 2) / k
		local yz = ((R.u.y + R.l.z) / 2) / k
		if xx >= yy and xx >= zz then n = v(xx, xy, xz)
		elseif yy >= zz then n = v(xy, yy, yz)
		else n = v(xz, yz, zz) end
		n = normalize(n) or v(0, 0, 1)
		if dot(n, w) < 0 then n = mul(n, -1) end
	end
	return n, t * DEG
end

-- Rodrigues: unit axis + degrees -> matrix
function M.axisAngleToMat(n, deg)
	n = normalize(M.vec(n)) or v(0, 0, 1)
	local t = deg * RAD
	local c, s = cos(t), sin(t)
	local k = 1 - c
	local function col(ex, ey, ez, cx, cy, cz, nj)
		return v(c * ex + k * n.x * nj + s * cx, c * ey + k * n.y * nj + s * cy, c * ez + k * n.z * nj + s * cz)
	end
	return {
		f = col(1, 0, 0, 0, n.z, -n.y, n.x),
		l = col(0, 1, 0, -n.z, 0, n.x, n.y),
		u = col(0, 0, 1, n.y, -n.x, 0, n.z),
	}
end

------------------------------------------------------------------ deltas, distance, angle between axes
-- relative rotation from a to b, expressed in a's local frame (Euler) and as axis-angle
function M.angleDelta(a, b)
	a, b = M.ang(a), M.ang(b)
	local Ra, Rb = angToMat(a), angToMat(b)
	local rel = matMul(transpose(Ra), Rb)
	local nl, deg = M.matToAxisAngle(rel)
	return {
		euler = matToAng(rel),                                         -- local Euler delta
		wrapped = { p = normDeg(b.p - a.p), y = normDeg(b.y - a.y), r = normDeg(b.r - a.r) }, -- per component
		axis_local = nl,
		axis = apply(Ra, nl),                                          -- world axis
		angle = deg,
	}
end

-- position delta b - a in world and in a's local frame
function M.delta(pa, anga, pb)
	local d = sub(M.vec(pb), M.vec(pa))
	return d, applyT(angToMat(anga), d)
end

function M.distance(pa, pb)
	pa, pb = M.vec(pa), M.vec(pb)
	local dx, dy, dz = pb.x - pa.x, pb.y - pa.y, pb.z - pa.z
	return {
		straight = sqrt(dx * dx + dy * dy + dz * dz),
		dx = dx, dy = dy, dz = dz,
		horizontal = sqrt(dx * dx + dy * dy),
	}
end

-- angle between two direction vectors in degrees: absolute [0,180], signed about ref (default a x b)
function M.angleBetween(a, b, ref)
	a, b = M.vec(a), M.vec(b)
	local c = cross(a, b)
	local absd = atan2(len(c), dot(a, b)) * DEG
	local signed = absd
	if ref and dot(c, M.vec(ref)) < 0 then signed = -absd end
	return absd, signed
end

------------------------------------------------------------------ oriented boxes
-- box: centre c, half extents h, rotation R
function M.obb(pos, ang, mins, maxs)
	pos, mins, maxs = M.vec(pos), M.vec(mins), M.vec(maxs)
	local lo = v(min(mins.x, maxs.x), min(mins.y, maxs.y), min(mins.z, maxs.z))
	local hi = v(max(mins.x, maxs.x), max(mins.y, maxs.y), max(mins.z, maxs.z))
	local R = angToMat(ang)
	local lc = mul(add(lo, hi), 0.5)
	return { c = add(pos, apply(R, lc)), h = mul(sub(hi, lo), 0.5), R = R }
end

local SIGNS = { { -1, -1, -1 }, { 1, -1, -1 }, { 1, 1, -1 }, { -1, 1, -1 }, { -1, -1, 1 }, { 1, -1, 1 }, { 1, 1, 1 }, { -1, 1, 1 } }
local EDGES = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 1 }, { 5, 6 }, { 6, 7 }, { 7, 8 }, { 8, 5 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }
M.BOX_EDGES = EDGES

function M.boxCorners(b)
	local out = {}
	for i, s in ipairs(SIGNS) do
		out[i] = add(b.c, apply(b.R, v(s[1] * b.h.x, s[2] * b.h.y, s[3] * b.h.z)))
	end
	return out
end

function M.pointBoxDist(p, b)
	local q = applyT(b.R, sub(p, b.c))
	local dx = max(abs(q.x) - b.h.x, 0)
	local dy = max(abs(q.y) - b.h.y, 0)
	local dz = max(abs(q.z) - b.h.z, 0)
	return sqrt(dx * dx + dy * dy + dz * dz)
end

local function clamp01(x) if x < 0 then return 0 elseif x > 1 then return 1 end return x end

-- distance between segments p1-q1 and p2-q2 (Ericson, Real-Time Collision Detection 5.1.9)
function M.segSegDist(p1, q1, p2, q2)
	local d1, d2, r = sub(q1, p1), sub(q2, p2), sub(p1, p2)
	local a, e, f = dot(d1, d1), dot(d2, d2), dot(d2, r)
	local s, t
	local EPSL = 1e-18
	if a <= EPSL and e <= EPSL then
		return len(r)
	end
	if a <= EPSL then
		s, t = 0, clamp01(f / e)
	else
		local c = dot(d1, r)
		if e <= EPSL then
			t, s = 0, clamp01(-c / a)
		else
			local b = dot(d1, d2)
			local denom = a * e - b * b
			if denom > 1e-18 * a * e then s = clamp01((b * f - c * e) / denom) else s = 0 end
			t = (b * s + f) / e
			if t < 0 then t, s = 0, clamp01(-c / a)
			elseif t > 1 then t, s = 1, clamp01((b - c) / a) end
		end
	end
	local c1, c2 = add(p1, mul(d1, s)), add(p2, mul(d2, t))
	return len(sub(c1, c2))
end

-- SAT over the 15 box axes. Returns min overlap (>= 0: boxes overlap/touch, value = penetration depth),
-- or a negative number when a separating axis exists.
function M.satOverlap(A, B)
	local axes = { A.R.f, A.R.l, A.R.u, B.R.f, B.R.l, B.R.u }
	for i = 1, 3 do
		for j = 4, 6 do
			local c = normalize(cross(axes[i], axes[j]))
			if c and len(cross(axes[i], axes[j])) > 1e-12 then axes[#axes + 1] = c end
		end
	end
	local d = sub(B.c, A.c)
	local best = huge
	for _, L in ipairs(axes) do
		local ra = A.h.x * abs(dot(A.R.f, L)) + A.h.y * abs(dot(A.R.l, L)) + A.h.z * abs(dot(A.R.u, L))
		local rb = B.h.x * abs(dot(B.R.f, L)) + B.h.y * abs(dot(B.R.l, L)) + B.h.z * abs(dot(B.R.u, L))
		local o = ra + rb - abs(dot(d, L))
		if o < best then best = o end
	end
	return best
end

-- exact distance between two disjoint boxes: corner-box and edge-edge feature pairs
function M.boxDistance(A, B)
	local ca, cb = M.boxCorners(A), M.boxCorners(B)
	local best = huge
	for i = 1, 8 do
		best = min(best, M.pointBoxDist(ca[i], B), M.pointBoxDist(cb[i], A))
	end
	for _, ea in ipairs(EDGES) do
		for _, eb in ipairs(EDGES) do
			local d = M.segSegDist(ca[ea[1]], ca[ea[2]], cb[eb[1]], cb[eb[2]])
			if d < best then best = d end
		end
	end
	return best
end

-- signed gap between two boxes: > 0 gap distance, < 0 penetration depth, 0 touching
function M.obbGap(A, B)
	local o = M.satOverlap(A, B)
	if o >= 0 then
		if o == 0 then return 0, "touch" end
		return -o, "overlap"
	end
	return M.boxDistance(A, B), "gap"
end

------------------------------------------------------------------ ground offset
-- sample points: the 4 lowest corners (world z) of the box + their centre
function M.groundSamples(b)
	local cs = M.boxCorners(b)
	table.sort(cs, function(p, q) return p.z < q.z end)
	local out, cx, cy, cz = {}, 0, 0, 0
	for i = 1, 4 do
		out[i] = cs[i]
		cx, cy, cz = cx + cs[i].x, cy + cs[i].y, cz + cs[i].z
	end
	out[5] = v(cx / 4, cy / 4, cz / 4)
	return out
end

-- min over samples of (sample z - ground z under it); nil ground entries are skipped.
-- Positive = floats, negative = sinks. Returns nil when no sample has ground.
function M.groundOffset(samples, groundZ)
	local best
	for i, s in ipairs(samples) do
		local g = groundZ[i]
		if g ~= nil and finite(g) then
			local d = s.z - g
			if best == nil or d < best then best = d end
		end
	end
	return best
end

------------------------------------------------------------------ row check
-- items: { pos = {x,y,z}, yaw = deg, ground = number|nil }
function M.rowCheck(items)
	local n = #items
	if n < 2 then return nil, "need 2+ entities" end
	local mx, my = 0, 0
	for _, it in ipairs(items) do local p = M.vec(it.pos) mx, my = mx + p.x, my + p.y end
	mx, my = mx / n, my / n
	local sxx, syy, sxy = 0, 0, 0
	for _, it in ipairs(items) do
		local p = M.vec(it.pos)
		local dx, dy = p.x - mx, p.y - my
		sxx, syy, sxy = sxx + dx * dx, syy + dy * dy, sxy + dx * dy
	end
	local th = 0.5 * atan2(2 * sxy, sxx - syy)
	local ux, uy = cos(th), sin(th)
	local order = {}
	for i, it in ipairs(items) do
		local p = M.vec(it.pos)
		order[i] = { i = i, t = (p.x - mx) * ux + (p.y - my) * uy, p = p, it = it }
	end
	table.sort(order, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.i < b.i end)
	local spacing, sum = {}, 0
	for k = 2, n do
		local s = len(sub(order[k].p, order[k - 1].p))
		spacing[k - 1] = s
		sum = sum + s
	end
	local mean = sum / (n - 1)
	local maxErr, sumErr = 0, 0
	for _, s in ipairs(spacing) do
		local e = abs(s - mean)
		sumErr = sumErr + e
		if e > maxErr then maxErr = e end
	end
	local y0 = order[1].it.yaw or 0
	local ylo, yhi = 0, 0
	local glo, ghi
	local idx = {}
	for k, o in ipairs(order) do
		idx[k] = o.i
		local d = normDeg((o.it.yaw or 0) - y0)
		if d < ylo then ylo = d end
		if d > yhi then yhi = d end
		local g = o.it.ground
		if g ~= nil and finite(g) then
			if glo == nil or g < glo then glo = g end
			if ghi == nil or g > ghi then ghi = g end
		end
	end
	return {
		order = idx, spacing = spacing, mean = mean, max_err = maxErr, mean_err = sumErr / (n - 1),
		yaw_spread = yhi - ylo, ground_min = glo, ground_max = ghi, dir = v(ux, uy, 0),
	}
end

------------------------------------------------------------------ model geometry (export)
-- foot: centre (xy box centre) of the lowest `slab` units of the points, z = lowest z
function M.foot(points, slab)
	slab = slab or 5
	local lo = huge
	for _, p in ipairs(points) do local z = p.z or p[3] if z < lo then lo = z end end
	if lo == huge then return nil end
	local x0, x1, y0, y1 = huge, -huge, huge, -huge
	for _, p in ipairs(points) do
		local x, y, z = p.x or p[1], p.y or p[2], p.z or p[3]
		if z <= lo + slab then
			x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y)
		end
	end
	return v((x0 + x1) / 2, (y0 + y1) / 2, lo)
end

-- width axis: the horizontal axis with the larger extent (the one walls are spaced along)
function M.widthAxis(mins, maxs)
	mins, maxs = M.vec(mins), M.vec(maxs)
	local wx, wy = abs(maxs.x - mins.x), abs(maxs.y - mins.y)
	if wy > wx then return "y", wy end
	return "x", wx
end

------------------------------------------------------------------ export records (pure, so the format test can build them)
local function r3(x)
	if not finite(x) then return 0 end
	local r = floor(x * 1000 + 0.5) / 1000
	if r == 0 then r = 0 end -- no -0
	return r
end
M.r3 = r3
local function arr3(t) t = M.vec(t) return { r3(t.x), r3(t.y), r3(t.z) } end
local function arrAng(t) t = M.ang(t) return { r3(t.p), r3(t.y), r3(t.r) } end
M.arr3, M.arrAng = arr3, arrAng

-- one models_samas entry: sfsim_dump fields (mins, maxs, mass, mat, bones) + foot, width_axis, width.
-- points: collision mesh vertices (local); empty/nil -> foot = OBB bottom centre
function M.modelRecord(mins, maxs, mass, mat, bones, points)
	mins, maxs = M.vec(mins), M.vec(maxs)
	local r = { mins = arr3(mins), maxs = arr3(maxs) }
	if finite(mass) then r.mass = r3(mass) end
	if type(mat) == "string" and mat ~= "" then r.mat = mat end
	if type(bones) == "table" and #bones > 1 then r.bones = bones end
	local f = (points and #points > 0) and M.foot(points, 5) or nil
	if not f then f = v((mins.x + maxs.x) / 2, (mins.y + maxs.y) / 2, min(mins.z, maxs.z)) end
	r.foot = arr3(f)
	r.width_axis, r.width = M.widthAxis(mins, maxs)
	r.width = r3(r.width)
	return r
end

-- layout: items { class, model, pos, ang, mins, maxs, ground } -> entities list + neighbour spacing numbers
function M.layoutRecord(items, map, time)
	local ents, rows = {}, {}
	for i, it in ipairs(items) do
		ents[i] = { class = it.class, model = it.model, pos = arr3(it.pos), ang = arrAng(it.ang),
			mins = arr3(it.mins), maxs = arr3(it.maxs), ground = it.ground ~= nil and r3(it.ground) or nil }
		rows[i] = { pos = it.pos, yaw = M.ang(it.ang).y, ground = it.ground }
	end
	local out = { map = map, time = time, entities = ents }
	local rc = M.rowCheck(rows)
	if rc then
		local sp = {}
		for k, s in ipairs(rc.spacing) do sp[k] = r3(s) end
		out.row = { order = rc.order, spacing = sp, mean = r3(rc.mean), max_err = r3(rc.max_err), mean_err = r3(rc.mean_err),
			yaw_spread = r3(rc.yaw_spread), ground_min = rc.ground_min and r3(rc.ground_min), ground_max = rc.ground_max and r3(rc.ground_max) }
	end
	return out
end

------------------------------------------------------------------ console argument parsing (never throws)
-- samas_export_models [model | "selected"] -> "selected" or a lowercase model path; nil, err on bad input
function M.parseModelArg(s)
	if s == nil then return "selected" end
	if type(s) ~= "string" then return nil, "argument must be text" end
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" or s:lower() == "selected" then return "selected" end
	if #s > 200 then return nil, "model path too long" end
	s = s:lower():gsub("\\", "/")
	if not s:find("^[%w_%-%./]+%.mdl$") then return nil, "not a model path (models/....mdl): " .. s:sub(1, 60) end
	if s:find("..", 1, true) then return nil, "bad model path" end
	if s:sub(1, 7) ~= "models/" then s = "models/" .. s end
	return s
end

if SAMAS then SAMAS.math = M end
return M
