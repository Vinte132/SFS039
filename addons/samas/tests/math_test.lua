-- SAMAS fixed maths tests (plain LuaJIT, outside the game):  luajit tests/math_test.lua
-- All checks must pass with error < 1e-6.

local here = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local M = dofile(here .. "/../lua/samas/math.lua")
SAMAS_FUZZ_LIB, SAMAS_FUZZ_DIR = true, here
local F = dofile(here .. "/math_fuzz.lua")
SAMAS_FUZZ_LIB, SAMAS_FUZZ_DIR = nil, nil

-- small Vector / Angle shim (the GMod types are read through .x/.y/.z and .p/.y/.r)
local function Vector(x, y, z) return { x = x, y = y, z = z } end
local function Angle(p, y, r) return { p = p, y = y, r = r } end

local TOL = 1e-6
local pass, fail = 0, 0
local function check(name, got, want, tol)
	tol = tol or TOL
	local ok = type(got) == "number" and math.abs(got - want) < tol
	if ok then pass = pass + 1 else
		fail = fail + 1
		print(string.format("FAIL %s: got %s want %s", name, tostring(got), tostring(want)))
	end
end
local function truth(name, cond, msg)
	if cond then pass = pass + 1 else fail = fail + 1 print("FAIL " .. name .. (msg and (": " .. msg) or "")) end
end

------------------------------------------------------------------ axis-angle round trip
do
	local n = M.normalize(Vector(1, 2, 3))
	for _, deg in ipairs({ 0.5, 30, 90, 135, 179.999, 180 }) do
		local R = M.axisAngleToMat(n, deg)
		local n2, d2 = M.matToAxisAngle(R)
		check("axisangle angle " .. deg, d2, deg)
		truth("axisangle matrix " .. deg, M.matDiff(R, M.axisAngleToMat(n2, d2)) < TOL)
		if deg < 180 then check("axisangle axis.x " .. deg, n2.x, n.x) end
	end
	local _, d0 = M.matToAxisAngle(M.angToMat(Angle(0, 0, 0)))
	check("axisangle identity", d0, 0)
	-- yaw 90 = 90 deg about +z
	local n3, d3 = M.matToAxisAngle(M.angToMat(Angle(0, 90, 0)))
	check("yaw90 angle", d3, 90) check("yaw90 axis z", n3.z, 1)
end

------------------------------------------------------------------ Euler matrix + round trip
do
	local R = M.angToMat(Angle(0, 90, 0))
	check("yaw90 forward.y", R.f.y, 1)
	check("yaw90 left.x", R.l.x, -1)
	local Rp = M.angToMat(Angle(90, 0, 0))
	check("pitch90 forward.z", Rp.f.z, -1) -- positive pitch looks down in Source
	local a = M.matToAng(M.angToMat(Angle(10, 20, 30)))
	check("euler p", a.p, 10) check("euler y", a.y, 20) check("euler r", a.r, 30)
	local g = M.angToMat(Angle(90, 45, 30))
	truth("gimbal pitch 90 round trip", M.matDiff(g, M.angToMat(M.matToAng(g))) < TOL)
	local wp, wa = M.localToWorld(Vector(100, 0, 0), Angle(0, 90, 0), Vector(10, 0, 0), Angle(0, 0, 0))
	check("localToWorld x", wp.x, 100) check("localToWorld y", wp.y, 10) check("localToWorld yaw", wa.y, 90)
	local lp, la = M.worldToLocal(wp, wa, Vector(100, 0, 0), Angle(0, 90, 0))
	check("worldToLocal x", lp.x, 10) check("worldToLocal yaw", la.y, 0)
end

------------------------------------------------------------------ angle delta wrap at +-180
do
	check("normDeg 180", M.normDeg(180), 180)
	check("normDeg -180", M.normDeg(-180), 180)
	check("normDeg 181", M.normDeg(181), -179)
	check("normDeg 540", M.normDeg(540), 180)
	local d = M.angleDelta(Angle(0, -179, 0), Angle(0, 179, 0))
	check("delta wrapped yaw -179 -> 179", d.wrapped.y, -2)
	check("delta euler yaw", d.euler.y, -2)
	check("delta axis-angle", d.angle, 2)
	check("delta axis z", d.axis.z, -1)
	local d2 = M.angleDelta(Angle(0, 170, 0), Angle(0, -170, 0))
	check("delta wrapped yaw 170 -> -170", d2.wrapped.y, 20)
	local d3 = M.angleDelta(Angle(0, 0, 0), Angle(0, 180, 0))
	check("delta 180", d3.angle, 180)
end

------------------------------------------------------------------ distance / delta / angle between axes
do
	local d = M.distance(Vector(0, 0, 0), Vector(3, 4, 12))
	check("dist straight", d.straight, 13) check("dist horiz", d.horizontal, 5) check("dist dz", d.dz, 12)
	local _, l = M.delta(Vector(0, 0, 0), Angle(0, 90, 0), Vector(0, 10, 0))
	check("delta local x", l.x, 10) check("delta local y", l.y, 0)
	local a, s = M.angleBetween(Vector(1, 0, 0), Vector(0, 1, 0), Vector(0, 0, 1))
	check("angle abs", a, 90) check("angle signed +", s, 90)
	local _, s2 = M.angleBetween(Vector(1, 0, 0), Vector(0, -1, 0), Vector(0, 0, 1))
	check("angle signed -", s2, -90)
	check("angle parallel", (M.angleBetween(Vector(1, 0, 0), Vector(2, 0, 0))), 0)
	check("angle opposite", (M.angleBetween(Vector(1, 0, 0), Vector(-1, 0, 0))), 180)
end

------------------------------------------------------------------ SAT gap / penetration on known boxes
do
	local function box(x, y, z, yaw, h) return M.obb(Vector(x, y, z), Angle(0, yaw or 0, 0), Vector(-h, -h, -h), Vector(h, h, h)) end
	local g, k = M.obbGap(box(0, 0, 0, 0, 10), box(30, 0, 0, 0, 10))
	check("gap face-face", g, 10) truth("gap kind", k == "gap")
	g, k = M.obbGap(box(0, 0, 0, 0, 10), box(15, 0, 0, 0, 10))
	check("penetration 5", g, -5) truth("overlap kind", k == "overlap")
	g = M.obbGap(box(0, 0, 0, 0, 10), box(20, 0, 0, 0, 10))
	check("touching", g, 0)
	-- corner to corner along the diagonal: gap = sqrt(3) * 10
	g = M.obbGap(box(0, 0, 0, 0, 10), box(30, 30, 30, 0, 10))
	check("gap corner-corner", g, math.sqrt(300))
	-- 45 deg box, its edge points at a face: centre distance 30, reach 10 + 10*sqrt(2)
	g = M.obbGap(box(0, 0, 0, 0, 10), box(30, 0, 0, 45, 10))
	check("gap edge-face", g, 20 - 10 * math.sqrt(2))
	-- contained box: penetration = smallest push-out
	g = M.obbGap(box(0, 0, 0, 0, 50), box(5, 0, 0, 0, 5))
	check("contained", g, -(50 + 5 - 5))
	-- zero-size box (a point) 3 units above the top face
	g = M.obbGap(box(0, 0, 0, 0, 10), M.obb(Vector(0, 0, 13), Angle(0, 0, 0), Vector(0, 0, 0), Vector(0, 0, 0)))
	check("point box", g, 3)
	-- symmetric
	local A, B = box(1, 2, 3, 17, 8), box(20, -4, 9, 63, 5)
	check("gap symmetric", M.obbGap(A, B), (M.obbGap(B, A)))
end

------------------------------------------------------------------ ground offset of the barricade
do
	-- models/props_combine/combine_barricade_med01a.mdl (sfsim gamedata): origin on the floor at z = 0
	local mins, maxs = Vector(-47.115, -32.472, -30.281), Vector(49.422, 32.472, 77.26)
	local b = M.obb(Vector(0, 0, 0), Angle(0, 0, 0), mins, maxs)
	local s = M.groundSamples(b)
	local off = M.groundOffset(s, { 0, 0, 0, 0, 0 })
	check("barricade ground offset", off, -30.281)
	check("barricade ground offset 2 dp", math.floor(off * 100 + 0.5) / 100, -30.28)
	-- lifted so mins.z touches the floor
	check("barricade on floor", M.groundOffset(M.groundSamples(M.obb(Vector(0, 0, 30.281), Angle(0, 37, 0), mins, maxs)), { 0, 0, 0, 0, 0 }), 0)
	check("float 5", M.groundOffset(s, { -35.281, -35.281, -35.281, -35.281, -35.281 }), 5)
	truth("no ground", M.groundOffset(s, {}) == nil)
	-- uneven ground: lowest gap counts
	check("uneven", M.groundOffset(s, { -40, -40, -29, -40, -40 }), -1.281)
	local ax, w = M.widthAxis(mins, maxs)
	truth("barricade width axis x", ax == "x") check("barricade width", w, 96.537)
end

------------------------------------------------------------------ row spacing
do
	local items = {}
	for k, x in ipairs({ 300, 0, 100, 200 }) do items[k] = { pos = Vector(x, 50, 0), yaw = (k == 3) and 2 or 0, ground = -k } end
	local r = M.rowCheck(items)
	check("row mean", r.mean, 100) check("row max err", r.max_err, 0) check("row yaw spread", r.yaw_spread, 2)
	check("row ground min", r.ground_min, -4) check("row ground max", r.ground_max, -1)
	truth("row order", r.order[1] == 2 and r.order[4] == 1 or r.order[1] == 1 and r.order[4] == 2)
	local uneven = { { pos = Vector(0, 0, 0) }, { pos = Vector(0, 90, 0) }, { pos = Vector(0, 200, 0) } }
	local r2 = M.rowCheck(uneven)
	check("row uneven mean", r2.mean, 100) check("row uneven max err", r2.max_err, 10) check("row uneven mean err", r2.mean_err, 10)
	truth("row needs 2", M.rowCheck({ items[1] }) == nil)
	local ry = M.rowCheck({ { pos = Vector(0, 0, 0), yaw = 179 }, { pos = Vector(10, 0, 0), yaw = -179 } })
	check("row yaw spread across 180", ry.yaw_spread, 2)
end

------------------------------------------------------------------ export records + argument parsing
do
	local rec = M.modelRecord(Vector(-47.115, -32.472, -30.281), Vector(49.422, 32.472, 77.26), 60, "combine_metal", { "root" }, {})
	truth("record mins", rec.mins[3] == -30.281) truth("record no single bone", rec.bones == nil)
	check("record foot z", rec.foot[3], -30.281) truth("record width axis", rec.width_axis == "x")
	local pts = { Vector(-10, -5, 0), Vector(10, 5, 0), Vector(-2, -2, 3), Vector(40, 0, 50) }
	local f = M.foot(pts, 5)
	check("foot x", f.x, 0) check("foot y", f.y, 0) check("foot z", f.z, 0)
	truth("parse selected", M.parseModelArg(nil) == "selected" and M.parseModelArg("  ") == "selected")
	truth("parse model", M.parseModelArg("props_c17/oildrum001.mdl") == "models/props_c17/oildrum001.mdl")
	local r, err = M.parseModelArg("rm -rf;")
	truth("parse bad", r == nil and type(err) == "string")
	truth("parse table", M.parseModelArg({}) == nil)
	truth("parse dotdot", M.parseModelArg("models/../x.mdl") == nil)
end

------------------------------------------------------------------ fuzz cases (appended by tests/math_fuzz.lua after shrinking)
local function fuzzcase(name, p)
	local ok, msg = F.run(name, p)
	truth("fuzzcase " .. name, ok, msg)
end
fuzzcase("angle_delta", { 45, -560.89274719399066, -179.99999990000001, 45, -740.89274719399066, 0 })
-- END FUZZ CASES

print(string.format("math_test: %d pass, %d fail", pass, fail))
os.exit(fail == 0 and 0 or 1)
