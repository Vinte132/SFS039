-- SAMAS math fuzz (plain LuaJIT, outside the game).
--   luajit tests/math_fuzz.lua [seed] [scale]
-- Random boxes / angles / points incl. edge cases. Fast functions are compared with slow references;
-- a failing case is shrunk and appended to tests/math_test.lua as a fixed case.
-- With SAMAS_FUZZ_LIB = true before dofile, this file only returns the property library.

local here = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
if SAMAS_FUZZ_DIR then here = SAMAS_FUZZ_DIR end
local M = dofile(here .. "/../lua/samas/math.lua")

local abs, sqrt, floor, min, max, huge = math.abs, math.sqrt, math.floor, math.min, math.max, math.huge
local v = M.v

------------------------------------------------------------------ tiny JSON (sorted keys) for the round-trip check
local J = {}
local function isArray(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
		n = n + 1
	end
	for i = 1, n do if t[i] == nil then return false end end
	return true, n
end
function J.encode(x)
	local tx = type(x)
	if tx == "number" then
		if x ~= x or x == huge or x == -huge then return "null" end
		if x % 1 == 0 and abs(x) < 1e15 then return string.format("%d", x) end
		return string.format("%.17g", x)
	elseif tx == "string" then
		return '"' .. x:gsub('[%c"\\]', function(c)
			local m = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
			return m[c] or string.format("\\u%04x", c:byte())
		end) .. '"'
	elseif tx == "boolean" then return tostring(x)
	elseif tx == "nil" then return "null"
	elseif tx == "table" then
		local arr, n = isArray(x)
		local parts = {}
		if arr then
			for i = 1, n do parts[i] = J.encode(x[i]) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local keys = {}
		for k in pairs(x) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
		for _, k in ipairs(keys) do
			local val = x[k]
			if val == nil then val = x[tonumber(k)] end
			parts[#parts + 1] = J.encode(k) .. ":" .. J.encode(val)
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("cannot encode " .. tx)
end
function J.decode(s)
	local i = 1
	local function ws() i = s:find("[^ \t\r\n]", i) or #s + 1 end
	local val
	local function str()
		local out = {}
		i = i + 1
		while true do
			local c = s:sub(i, i)
			if c == "" then error("unterminated string") end
			if c == '"' then i = i + 1 break end
			if c == "\\" then
				local e = s:sub(i + 1, i + 1)
				local m = { n = "\n", r = "\r", t = "\t", b = "\b", f = "\f", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
				if e == "u" then out[#out + 1] = string.char(tonumber(s:sub(i + 2, i + 5), 16) % 256) i = i + 6
				else out[#out + 1] = m[e] or e i = i + 2 end
			else out[#out + 1] = c i = i + 1 end
		end
		return table.concat(out)
	end
	function val()
		ws()
		local c = s:sub(i, i)
		if c == "{" then
			local t = {}
			i = i + 1 ws()
			if s:sub(i, i) == "}" then i = i + 1 return t end
			while true do
				ws()
				local k = str()
				ws() i = i + 1 -- :
				t[k] = val()
				ws()
				local d = s:sub(i, i) i = i + 1
				if d == "}" then return t end
			end
		elseif c == "[" then
			local t = {}
			i = i + 1 ws()
			if s:sub(i, i) == "]" then i = i + 1 return t end
			while true do
				t[#t + 1] = val()
				ws()
				local d = s:sub(i, i) i = i + 1
				if d == "]" then return t end
			end
		elseif c == '"' then return str()
		elseif s:sub(i, i + 3) == "true" then i = i + 4 return true
		elseif s:sub(i, i + 4) == "false" then i = i + 5 return false
		elseif s:sub(i, i + 3) == "null" then i = i + 4 return nil
		else
			local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", i)
			i = i + #num
			return tonumber(num)
		end
	end
	return val()
end

------------------------------------------------------------------ helpers
local function boxFrom(p) -- p: px py pz  ap ay ar  sx sy sz (half sizes, >= 0)
	return M.obb(v(p[1], p[2], p[3]), { p = p[4], y = p[5], r = p[6] },
		v(-p[7], -p[8], -p[9]), v(p[7], p[8], p[9]))
end
local function scaleOf(p) return 1 + abs(p[1]) + abs(p[2]) + abs(p[3]) end

-- slow gap bounds: lower = max separation over many directions (exact lower bound),
-- upper = min over sampled surface points of exact point-box distance (exact upper bound)
local DIRS = {}
do
	local n = 1200
	local ga = math.pi * (3 - sqrt(5))
	for k = 0, n - 1 do
		local z = 1 - 2 * (k + 0.5) / n
		local r = sqrt(1 - z * z)
		DIRS[#DIRS + 1] = v(r * math.cos(k * ga), r * math.sin(k * ga), z)
	end
end
local function proj(b, L)
	local c = M.dot(b.c, L)
	local r = b.h.x * abs(M.dot(b.R.f, L)) + b.h.y * abs(M.dot(b.R.l, L)) + b.h.z * abs(M.dot(b.R.u, L))
	return c - r, c + r
end
local function dirBounds(A, B)
	local lb, ubPen = -huge, huge
	for _, L in ipairs(DIRS) do
		local a0, a1 = proj(A, L)
		local b0, b1 = proj(B, L)
		local sep = max(b0 - a1, a0 - b1)
		if sep > lb then lb = sep end
		local ov = min(a1 - b0, b1 - a0) -- push-out distance along L
		if ov < ubPen then ubPen = ov end
	end
	return lb, ubPen
end
local function surfacePoints(b, n)
	local pts = {}
	for axis = 1, 3 do
		for _, sgn in ipairs({ -1, 1 }) do
			for i = 0, n do
				for j = 0, n do
					local u, w = -1 + 2 * i / n, -1 + 2 * j / n
					local l
					if axis == 1 then l = v(sgn * b.h.x, u * b.h.y, w * b.h.z)
					elseif axis == 2 then l = v(u * b.h.x, sgn * b.h.y, w * b.h.z)
					else l = v(u * b.h.x, w * b.h.y, sgn * b.h.z) end
					pts[#pts + 1] = M.add(b.c, M.apply(b.R, l))
				end
			end
		end
	end
	return pts
end
local function pointUpper(A, B)
	local ub = huge
	for _, p in ipairs(surfacePoints(A, 10)) do ub = min(ub, M.pointBoxDist(p, B)) end
	for _, p in ipairs(surfacePoints(B, 10)) do ub = min(ub, M.pointBoxDist(p, A)) end
	return ub
end

-- slow element-wise rotation reference
local function slowMat(p, y, r)
	local function rx(t) local c, s = math.cos(math.rad(t)), math.sin(math.rad(t)) return { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } } end
	local function ry(t) local c, s = math.cos(math.rad(t)), math.sin(math.rad(t)) return { { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } } end
	local function rz(t) local c, s = math.cos(math.rad(t)), math.sin(math.rad(t)) return { { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } } end
	local function mm(a, b)
		local o = {}
		for i = 1, 3 do o[i] = {} for j = 1, 3 do local s = 0 for k = 1, 3 do s = s + a[i][k] * b[k][j] end o[i][j] = s end end
		return o
	end
	-- Source: yaw about z, then pitch about y, then roll about x (intrinsic)
	local m = mm(mm(rz(y), ry(p)), rx(r))
	return { f = v(m[1][1], m[2][1], m[3][1]), l = v(m[1][2], m[2][2], m[3][2]), u = v(m[1][3], m[2][3], m[3][3]) }
end

------------------------------------------------------------------ properties: each takes a number list, returns ok, msg
local P = {}

P.euler_roundtrip = function(p)
	local a = { p = p[1], y = p[2], r = p[3] }
	local R = M.angToMat(a)
	local d0 = M.matDiff(R, slowMat(p[1], p[2], p[3]))
	if d0 > 1e-12 then return false, "angToMat vs slow matrix " .. d0 end
	local a2 = M.matToAng(R)
	local d = M.matDiff(R, M.angToMat(a2))
	if d > 1e-9 then return false, "matrix diff " .. d end
	for _, k in ipairs({ "p", "y", "r" }) do
		if not (a2[k] > -180 and a2[k] <= 180) then return false, "angle not wrapped " .. k .. "=" .. a2[k] end
	end
	return true
end

P.axisangle_roundtrip = function(p)
	local n = M.normalize(v(p[1], p[2], p[3]))
	if not n then return true end
	local R = M.axisAngleToMat(n, p[4])
	local n2, d2 = M.matToAxisAngle(R)
	if not (d2 >= 0 and d2 <= 180 + 1e-9) then return false, "angle out of range " .. d2 end
	local diff = M.matDiff(R, M.axisAngleToMat(n2, d2))
	if diff > 1e-9 then return false, "matrix diff " .. diff end
	if abs(M.len(n2) - 1) > 1e-9 then return false, "axis not unit" end
	return true
end

P.angle_delta = function(p)
	local a = { p = p[1], y = p[2], r = p[3] }
	local b = { p = p[4], y = p[5], r = p[6] }
	local d = M.angleDelta(a, b)
	local Ra, Rb = slowMat(p[1], p[2], p[3]), slowMat(p[4], p[5], p[6])
	local e1 = M.matDiff(M.matMul(Ra, M.angToMat(d.euler)), Rb)
	if e1 > 1e-9 then return false, "euler delta " .. e1 end
	local rel = M.matMul(M.transpose(Ra), Rb)
	local e2 = M.matDiff(M.axisAngleToMat(d.axis_local, d.angle), rel)
	if e2 > 1e-9 then return false, "axis-angle " .. e2 end
	-- world axis rotates Ra into Rb
	local e3 = M.matDiff(M.matMul(M.axisAngleToMat(d.axis, d.angle), Ra), Rb)
	if e3 > 1e-9 then return false, "world axis " .. e3 end
	for _, k in ipairs({ "p", "y", "r" }) do
		local w = d.wrapped[k]
		if not (w > -180 and w <= 180) then return false, "wrap " .. k .. "=" .. w end
		local raw = b[k] - a[k]
		local m = (raw - w) / 360
		if abs(m - floor(m + 0.5)) > 1e-9 then return false, "wrap not a multiple of 360" end
	end
	return true
end

P.delta_local = function(p)
	local pa, pb = v(p[1], p[2], p[3]), v(p[7], p[8], p[9])
	local a = { p = p[4], y = p[5], r = p[6] }
	local w, l = M.delta(pa, a, pb)
	local back = M.apply(M.angToMat(a), l)
	local e = M.len(M.sub(back, w))
	if e > 1e-9 * scaleOf(p) then return false, "local delta " .. e end
	local d = M.distance(pa, pb)
	if abs(d.straight - M.len(w)) > 1e-9 * scaleOf(p) then return false, "distance" end
	if abs(d.horizontal - sqrt(w.x * w.x + w.y * w.y)) > 1e-9 * scaleOf(p) then return false, "horizontal" end
	return true
end

-- p: box A (9) + box B (9)
P.gap_ref = function(p)
	local A, B = boxFrom({ unpack(p, 1, 9) }), boxFrom({ unpack(p, 10, 18) })
	local g, kind = M.obbGap(A, B)
	local tol = 1e-6 * (1 + scaleOf(p))
	local lb, ubPen = dirBounds(A, B)
	if kind == "gap" then
		local ub = pointUpper(A, B)
		if g < lb - tol then return false, string.format("gap %.9g below lower bound %.9g", g, lb) end
		if g > ub + tol then return false, string.format("gap %.9g above upper bound %.9g", g, ub) end
	else
		if lb > tol then return false, string.format("overlap reported but separated by %.9g", lb) end
		if -g > ubPen + tol then return false, string.format("penetration %.9g above direction bound %.9g", -g, ubPen) end
		if g > 0 then return false, "overlap with positive value" end
	end
	return true
end

P.gap_symmetric = function(p)
	local A, B = boxFrom({ unpack(p, 1, 9) }), boxFrom({ unpack(p, 10, 18) })
	local g1, g2 = M.obbGap(A, B), M.obbGap(B, A)
	if abs(g1 - g2) > 1e-6 * (1 + scaleOf(p)) then return false, string.format("gap(A,B)=%.9g gap(B,A)=%.9g", g1, g2) end
	return true
end

-- p: A(9) B(9) motion: ap ay ar tx ty tz
P.gap_rigid = function(p)
	local A, B = boxFrom({ unpack(p, 1, 9) }), boxFrom({ unpack(p, 10, 18) })
	local Rm = M.angToMat({ p = p[19], y = p[20], r = p[21] })
	local t = v(p[22], p[23], p[24])
	local function mv(b) return { c = M.add(M.apply(Rm, b.c), t), h = b.h, R = M.matMul(Rm, b.R) } end
	local g1, g2 = M.obbGap(A, B), M.obbGap(mv(A), mv(B))
	local tol = 1e-6 * (1 + scaleOf(p) + abs(p[22]) + abs(p[23]) + abs(p[24]))
	if abs(g1 - g2) > tol then return false, string.format("gap changed %.9g -> %.9g", g1, g2) end
	return true
end

-- p: box A (9) + face index (1..6) + B half sizes (3): B placed flush on that face, same rotation
P.gap_touching = function(p)
	local A = boxFrom({ unpack(p, 1, 9) })
	local face = floor(abs(p[10])) % 6 + 1
	local hb = v(abs(p[11]), abs(p[12]), abs(p[13]))
	local ax = ({ "f", "l", "u" })[floor((face - 1) / 2) + 1]
	local sgn = face % 2 == 0 and 1 or -1
	local ha = ({ f = A.h.x, l = A.h.y, u = A.h.z })[ax]
	local hbb = ({ f = hb.x, l = hb.y, u = hb.z })[ax]
	local B = { c = M.add(A.c, M.mul(A.R[ax], sgn * (ha + hbb))), h = hb, R = A.R }
	local g = M.obbGap(A, B)
	if abs(g) > 1e-6 * (1 + scaleOf(p)) then return false, string.format("touching boxes gap %.9g", g) end
	return true
end

-- p: box (9) + ground z
P.ground_flat = function(p)
	local b = boxFrom(p)
	local s = M.groundSamples(b)
	local gz = {}
	for i = 1, #s do gz[i] = p[10] end
	local off = M.groundOffset(s, gz)
	local lo = huge
	for _, c in ipairs(M.boxCorners(b)) do lo = min(lo, c.z) end
	if abs(off - (lo - p[10])) > 1e-9 * (1 + scaleOf(p) + abs(p[10])) then return false, string.format("offset %.9g want %.9g", off, lo - p[10]) end
	return true
end

-- p: n, spacing, dir yaw, base x, base y, yaw noise, shuffle seed
P.row_spacing = function(p)
	local n = 2 + floor(abs(p[1])) % 20
	local s = abs(p[2])
	local th = math.rad(p[3])
	local items = {}
	for k = 1, n do
		local t = (k - 1) * s
		items[k] = { pos = v(p[4] + t * math.cos(th), p[5] + t * math.sin(th), 0), yaw = p[6] * ((k % 3) - 1), ground = k * 0.5 }
	end
	-- deterministic shuffle
	local seed = floor(abs(p[7])) + 1
	for k = n, 2, -1 do seed = (seed * 1103515245 + 12345) % 2147483648 local j = seed % k + 1 items[k], items[j] = items[j], items[k] end
	local r = M.rowCheck(items)
	if s < 1e-6 then return true end
	if abs(r.mean - s) > 1e-6 * (1 + abs(p[4]) + abs(p[5]) + n * s) then return false, string.format("mean %.9g want %.9g", r.mean, s) end
	if r.max_err > 1e-6 * (1 + abs(p[4]) + abs(p[5]) + n * s) then return false, "max_err " .. r.max_err end
	if not (r.yaw_spread >= 0 and r.yaw_spread <= 360) then return false, "yaw spread " .. r.yaw_spread end
	if r.ground_min ~= 0.5 or r.ground_max ~= n * 0.5 then return false, "ground range" end
	return true
end

-- p: mins(3) maxs(3) mass, nbones, npoints, seed
P.json_roundtrip = function(p)
	local bones = {}
	for k = 1, floor(abs(p[8])) % 5 do bones[k] = "bone_" .. k .. "\"q" end
	local pts = {}
	local seed = floor(abs(p[10])) + 7
	for k = 1, floor(abs(p[9])) % 40 do
		local c = {}
		for j = 1, 3 do seed = (seed * 16807) % 2147483647 c[j] = p[j] + (p[j + 3] - p[j]) * (seed / 2147483647) end
		pts[k] = v(c[1], c[2], c[3])
	end
	local rec = { models = { ["models/test/a.mdl"] = M.modelRecord(v(p[1], p[2], p[3]), v(p[4], p[5], p[6]), p[7], "metal", bones, pts) } }
	local s1 = J.encode(rec)
	local s2 = J.encode(J.decode(s1))
	if s1 ~= s2 then return false, "json save-load-save differs" end
	local r = rec.models["models/test/a.mdl"]
	if r.width_axis ~= "x" and r.width_axis ~= "y" then return false, "width_axis" end
	return true
end

-- p: byte codes (0..255) -> string, or special forms
P.parse_model_arg = function(p)
	local mode = floor(abs(p[1] or 0)) % 6
	local s
	if mode == 0 then s = nil
	elseif mode == 1 then s = p[2] -- a number
	elseif mode == 2 then s = 0 / 0
	elseif mode == 3 then s = {}
	else
		local b = {}
		for k = 2, #p do local c = p[k] if c ~= c or abs(c) == huge then c = 0 end b[#b + 1] = string.char(floor(abs(c)) % 256) end
		s = table.concat(b)
		if mode == 5 then s = "models/" .. s .. ".mdl" end
	end
	local ok, r, err = pcall(M.parseModelArg, s)
	if not ok then return false, "Lua error: " .. tostring(r) end
	if r == nil and type(err) ~= "string" then return false, "nil without error text" end
	if r ~= nil and type(r) ~= "string" then return false, "non-string result" end
	if r and r ~= "selected" and not r:find("^models/.*%.mdl$") then return false, "bad result " .. r end
	return true
end

------------------------------------------------------------------ generators
local rng = { s = 1 }
local function rand() -- Park-Miller, deterministic across Lua builds
	rng.s = (rng.s * 16807) % 2147483647
	return rng.s / 2147483647
end
local function pick(t) return t[floor(rand() * #t) + 1] end
local function uni(a, b) return a + (b - a) * rand() end
local function angVal() -- edge cases mixed in
	local r = rand()
	if r < 0.08 then return pick({ 180, -180, 179.9999999, -179.9999999, 360, -360, 540 }) end
	if r < 0.14 then return pick({ 0, 90, -90, 45, -45, 135 }) end
	return uni(-720, 720)
end
local function pitchVal()
	local r = rand()
	if r < 0.12 then return pick({ 90, -90, 89.9999999, -89.9999999, 90.0000001 }) end
	return angVal()
end
local function coord()
	local r = rand()
	if r < 0.15 then return pick({ 16384, -16384 }) + uni(-2, 2) end
	if r < 0.25 then return 0 end
	return uni(-3000, 3000)
end
local function half()
	local r = rand()
	if r < 0.1 then return 0 end
	if r < 0.15 then return 1e-4 end
	return uni(0.5, 120)
end
local function genBox()
	return { coord(), coord(), coord(), pitchVal(), angVal(), angVal(), half(), half(), half() }
end
local function genPair()
	local a = genBox()
	local b = genBox()
	-- put B near A most of the time
	if rand() < 0.85 then
		local s = 2 * max(a[7], a[8], a[9], b[7], b[8], b[9]) + 1
		b[1], b[2], b[3] = a[1] + uni(-s, s), a[2] + uni(-s, s), a[3] + uni(-s, s)
	end
	local r = rand()
	if r < 0.15 then b[4], b[5], b[6] = a[4], a[5], a[6] -- parallel axes
	elseif r < 0.25 then b[4], b[5], b[6] = a[4], a[5] + 180, a[6] -- opposite
	elseif r < 0.3 then b[4], b[5], b[6] = a[4], a[5] + 90, a[6] end
	local out = {}
	for i = 1, 9 do out[i] = a[i] out[9 + i] = b[i] end
	return out
end

local GEN = {
	euler_roundtrip = function() return { pitchVal(), angVal(), angVal() } end,
	axisangle_roundtrip = function()
		local r = rand()
		local deg = r < 0.1 and pick({ 0, 180, 179.9999999, 1e-9, 360, -180 }) or uni(-400, 400)
		return { uni(-1, 1), uni(-1, 1), uni(-1, 1), deg }
	end,
	angle_delta = function()
		local a = { pitchVal(), angVal(), angVal() }
		local r = rand()
		local b
		if r < 0.15 then b = { a[1], a[2] + pick({ 180, -180, 360, 359.9999 }), a[3] }
		elseif r < 0.25 then b = { a[1], a[2], a[3] }
		else b = { pitchVal(), angVal(), angVal() } end
		return { a[1], a[2], a[3], b[1], b[2], b[3] }
	end,
	delta_local = function() return { coord(), coord(), coord(), pitchVal(), angVal(), angVal(), coord(), coord(), coord() } end,
	gap_ref = genPair,
	gap_symmetric = genPair,
	gap_rigid = function()
		local p = genPair()
		for _, x in ipairs({ pitchVal(), angVal(), angVal(), uni(-2000, 2000), uni(-2000, 2000), uni(-2000, 2000) }) do p[#p + 1] = x end
		return p
	end,
	gap_touching = function()
		local p = genBox()
		for _, x in ipairs({ floor(uni(0, 6)), half(), half(), half() }) do p[#p + 1] = x end
		return p
	end,
	ground_flat = function() local p = genBox() p[10] = rand() < 0.3 and 0 or coord() return p end,
	row_spacing = function() return { floor(uni(0, 20)), rand() < 0.05 and 0 or uni(1, 300), angVal(), coord(), coord(), uni(-30, 30), floor(uni(0, 1e6)) } end,
	json_roundtrip = function()
		return { uni(-200, 0), uni(-200, 0), uni(-200, 0), uni(0, 200), uni(0, 200), uni(0, 200), rand() < 0.1 and 0 / 0 or uni(0, 5000),
			floor(uni(0, 6)), floor(uni(0, 50)), floor(uni(0, 1e6)) }
	end,
	parse_model_arg = function()
		local p = { floor(uni(0, 6)) }
		local r = rand()
		if r < 0.1 then p[2] = pick({ 0 / 0, 1 / 0, 1e300, -1e300 }) else p[2] = floor(uni(0, 256)) end
		for k = 3, floor(uni(2, 300)) do p[k] = rand() < 0.7 and floor(uni(32, 127)) or floor(uni(0, 256)) end
		return p
	end,
}

local COUNTS = {
	euler_roundtrip = 4000, axisangle_roundtrip = 3000, angle_delta = 3000, delta_local = 1500,
	gap_ref = 1500, gap_symmetric = 2000, gap_rigid = 2000, gap_touching = 1500, ground_flat = 2000,
	row_spacing = 1000, json_roundtrip = 500, parse_model_arg = 2000,
}
local ORDER = { "euler_roundtrip", "axisangle_roundtrip", "angle_delta", "delta_local", "gap_ref", "gap_symmetric",
	"gap_rigid", "gap_touching", "ground_flat", "row_spacing", "json_roundtrip", "parse_model_arg" }

local function run(name, p)
	local ok, good, msg = pcall(P[name], p)
	if not ok then return false, "Lua error: " .. tostring(good) end
	return good, msg
end

if SAMAS_FUZZ_LIB then return { props = P, run = run, json = J, M = M } end

------------------------------------------------------------------ shrink + append
local function shrink(name, p)
	p = { unpack(p) }
	local changed, tries = true, 0
	while changed and tries < 400 do
		changed = false
		for i = 1, #p do
			local x = p[i]
			for _, c in ipairs({ 0, floor(x + 0.5), x / 2, floor(x / 10 + 0.5) * 10 }) do
				if c ~= x and c == c then
					local q = { unpack(p) }
					q[i] = c
					tries = tries + 1
					if not run(name, q) then p = q changed = true break end
				end
			end
		end
	end
	return p
end

local function fmtList(p)
	local o = {}
	for i, x in ipairs(p) do
		if x ~= x then o[i] = "0/0" elseif x == huge then o[i] = "1/0" elseif x == -huge then o[i] = "-1/0"
		else o[i] = string.format("%.17g", x) end
	end
	return "{ " .. table.concat(o, ", ") .. " }"
end

local function appendCase(name, p)
	local path = here .. "/math_test.lua"
	local f = io.open(path, "r")
	local s = f:read("*a")
	f:close()
	local line = string.format("fuzzcase(%q, %s)\n", name, fmtList(p))
	local a, b = s:find("-- END FUZZ CASES", 1, true)
	if not a then return false end
	if s:find(line, 1, true) then return true end
	s = s:sub(1, a - 1) .. line .. s:sub(a)
	f = io.open(path, "w")
	f:write(s)
	f:close()
	return true
end

local seed = tonumber(arg and arg[1]) or 20261115
local scale = tonumber(arg and arg[2]) or 1
rng.s = seed % 2147483646 + 1
print(string.format("math_fuzz seed %d", seed))
local t0 = os.clock()
local total, fails = 0, 0
for _, name in ipairs(ORDER) do
	local nf = 0
	for _ = 1, floor(COUNTS[name] * scale) do
		local p = GEN[name]()
		total = total + 1
		local ok, msg = run(name, p)
		if not ok then
			fails, nf = fails + 1, nf + 1
			if nf <= 3 then
				local q = shrink(name, p)
				local _, m2 = run(name, q)
				print(string.format("FAIL %s: %s\n  shrunk %s -> %s", name, tostring(msg), fmtList(q), tostring(m2)))
				appendCase(name, q)
			end
		end
	end
	print(string.format("  %-20s %5d cases  %d fail", name, floor(COUNTS[name] * scale), nf))
end
print(string.format("math_fuzz: %d cases, %d fail, seed %d, %.2fs", total, fails, seed, os.clock() - t0))
os.exit(fails == 0 and 0 or 1)
