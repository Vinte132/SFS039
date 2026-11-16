-- SAMAS server: points A/B, export group, measurements, export files, one net message to the client.
local M = SAMAS.math
local S = { A = nil, B = nil, group = {}, lines = {}, nextA = true }
SAMAS.S = S

local OUT = "samas"
local GROUP_MAX = 64
util.AddNetworkString("samas_view")
file.CreateDir(OUT)

local function say(fmt, ...) print("[samas] " .. string.format(fmt, ...)) end
local function f3(x) local s = string.format("%.3f", x) if s == "-0.000" then s = "0.000" end return s end
local function fv(t) return f3(t.x) .. " " .. f3(t.y) .. " " .. f3(t.z) end
local function fa(t) return f3(t.p) .. " " .. f3(t.y) .. " " .. f3(t.r) end
local function V(t) return Vector(t.x, t.y, t.z) end

------------------------------------------------------------------ points
-- point: { ent = Entity or nil, lp = local pos (ent) or world pos (world) } -- resolved fresh every time
local function resolve(p)
	if not p then return nil end
	if p.ent ~= nil then
		if not IsValid(p.ent) then return nil end
		return p.ent:LocalToWorld(p.lp), p.ent:GetAngles()
	end
	return p.lp, Angle(0, 0, 0)
end

local function boxOf(ent)
	return M.obb(ent:GetPos(), ent:GetAngles(), ent:OBBMins(), ent:OBBMaxs())
end

local function groundOffset(ent, filter)
	local b = boxOf(ent)
	local samples = M.groundSamples(b)
	local top = -math.huge
	for _, c in ipairs(M.boxCorners(b)) do if c.z > top then top = c.z end end
	local gz = {}
	for i, s in ipairs(samples) do
		local tr = util.TraceLine({ start = Vector(s.x, s.y, top + 1), endpos = Vector(s.x, s.y, s.z - 4096),
			filter = filter or ent, mask = MASK_SOLID })
		if tr.Hit and not tr.StartSolid then gz[i] = tr.HitPos.z end
	end
	return M.groundOffset(samples, gz)
end
SAMAS.groundOffset = groundOffset

------------------------------------------------------------------ measure
local function measure()
	local lines = {}
	local pa, aa = resolve(S.A)
	local pb, ab = resolve(S.B)
	if pa then lines[#lines + 1] = "A " .. fv(pa) end
	if pb then lines[#lines + 1] = "B " .. fv(pb) end
	if pa and pb then
		local d = M.distance(pa, pb)
		lines[#lines + 1] = "dist " .. f3(d.straight) .. "  horiz " .. f3(d.horizontal)
		lines[#lines + 1] = "dx dy dz " .. f3(d.dx) .. " " .. f3(d.dy) .. " " .. f3(d.dz)
		local _, dl = M.delta(pa, aa, pb)
		lines[#lines + 1] = "in A frame " .. fv(dl)
		local ad = M.angleDelta(aa, ab)
		lines[#lines + 1] = "ang delta " .. fa(ad.euler) .. "  axis-angle " .. f3(ad.angle) .. " deg about " .. fv(ad.axis)
		local fwd = M.angleBetween(M.axis(aa, "forward"), M.axis(ab, "forward"))
		local up = M.angleBetween(M.axis(aa, "up"), M.axis(ab, "up"))
		lines[#lines + 1] = "axis angle fwd " .. f3(fwd) .. "  up " .. f3(up)
	end
	local ea, eb = S.A and S.A.ent, S.B and S.B.ent
	local gl = {}
	if IsValid(ea) then gl[1] = ea end
	if IsValid(eb) and eb ~= ea then gl[#gl + 1] = eb end
	for _, e in ipairs(gl) do
		do
			local g = groundOffset(e)
			lines[#lines + 1] = "ground " .. (g and f3(g) or "no ground") .. "  [" .. e:EntIndex() .. "] " .. (e:GetModel() or "")
		end
	end
	if IsValid(ea) and IsValid(eb) and ea ~= eb then
		local g, kind = M.obbGap(boxOf(ea), boxOf(eb))
		lines[#lines + 1] = kind .. " " .. f3(g)
	end
	if #S.group > 0 then lines[#lines + 1] = "group " .. #S.group .. " entities" end
	S.lines = lines
	return lines
end
SAMAS.measure = measure

local function ptNet(p)
	if not p then return nil end
	if p.ent ~= nil then
		if not IsValid(p.ent) then return nil end
		return { ent = p.ent, lp = p.lp }
	end
	return { lp = p.lp }
end

local function push()
	for i = #S.group, 1, -1 do if not IsValid(S.group[i]) then table.remove(S.group, i) end end
	net.Start("samas_view")
	net.WriteTable({ A = ptNet(S.A), B = ptNet(S.B), lines = S.lines, group = S.group })
	net.Broadcast()
end
SAMAS.push = push

-- readout updates on click + 5 Hz while A/B are valid
timer.Create("samas_readout", 0.2, 0, function()
	if resolve(S.A) or resolve(S.B) then measure() push() end
end)

------------------------------------------------------------------ tool actions
function SAMAS.pick(tr)
	local p
	if IsValid(tr.Entity) and not tr.Entity:IsPlayer() then
		p = { ent = tr.Entity, lp = tr.Entity:WorldToLocal(tr.HitPos) }
	else
		p = { lp = tr.HitPos }
	end
	if S.nextA then S.A = p S.B = nil else S.B = p end
	S.nextA = not S.nextA
	local lines = measure()
	say("%s", lines[#lines] or "point set")
	push()
end

function SAMAS.toggle(ent)
	if not IsValid(ent) or ent:IsPlayer() or ent:IsWorld() then return false end
	for i, e in ipairs(S.group) do
		if e == ent then table.remove(S.group, i) say("group -[%d] (%d)", ent:EntIndex(), #S.group) measure() push() return true end
	end
	if #S.group >= GROUP_MAX then say("group full (%d)", GROUP_MAX) return false end
	S.group[#S.group + 1] = ent
	say("group +[%d] (%d)", ent:EntIndex(), #S.group)
	measure() push()
	return true
end

function SAMAS.clear()
	S.A, S.B, S.group, S.lines, S.nextA = nil, nil, {}, {}, true
	push()
	say("cleared")
end

------------------------------------------------------------------ export
local function selected()
	local list, seen = {}, {}
	for _, e in ipairs(S.group) do if IsValid(e) and not seen[e] then seen[e] = true list[#list + 1] = e end end
	if #list == 0 then
		for _, p in ipairs({ S.A, S.B }) do
			local e = p and p.ent
			if IsValid(e) and not seen[e] then seen[e] = true list[#list + 1] = e end
		end
	end
	return list
end

local function meshPoints(phys)
	local pts = {}
	if not (IsValid(phys) and phys.GetMeshConvexes) then return pts end
	local ok, cv = pcall(phys.GetMeshConvexes, phys)
	if not ok or type(cv) ~= "table" then return pts end
	for _, hull in ipairs(cv) do
		for _, vtx in ipairs(hull) do
			local q = vtx.pos
			if q then pts[#pts + 1] = { x = q.x, y = q.y, z = q.z } end
		end
	end
	return pts
end

local function recordOf(ent)
	local phys = ent:GetPhysicsObject()
	local mass, mat
	if IsValid(phys) then mass, mat = phys:GetMass(), phys:GetMaterial() end
	local bones = {}
	local bc = ent:GetBoneCount() or 0
	for j = 0, bc - 1 do bones[#bones + 1] = ent:GetBoneName(j) end
	return M.modelRecord(ent:OBBMins(), ent:OBBMaxs(), mass, mat, bones, meshPoints(phys))
end

-- the model is spawned for a moment (read at once, then removed) when it is not already in the world
local function recordOfModel(mdl)
	for _, e in ipairs(ents.GetAll()) do
		if IsValid(e) and e:GetModel() == mdl and e:GetClass() == "prop_physics" then return recordOf(e) end
	end
	if not util.IsValidModel(mdl) then return nil, "not a valid model" end
	local e = ents.Create(util.IsValidProp(mdl) and "prop_physics" or "prop_dynamic")
	if not IsValid(e) then return nil, "spawn failed" end
	e:SetModel(mdl)
	e:SetPos(Vector(0, 0, -30000))
	local ok = pcall(e.Spawn, e)
	local r
	if ok then r = recordOf(e) end
	e:Remove()
	if not r then return nil, "spawn failed" end
	return r
end

local function writeJSON(name, tbl)
	local path = OUT .. "/" .. name
	file.Write(path, util.TableToJSON(tbl, true))
	return "data/" .. path
end

function SAMAS.exportModels(arg)
	local which, err = M.parseModelArg(arg)
	if not which then say("export_models: %s", err) return end
	local out, n, bad = {}, 0, 0
	if which == "selected" then
		for _, e in ipairs(selected()) do
			local mdl = e:GetModel()
			if mdl and not out[mdl] then out[mdl] = recordOf(e) n = n + 1 end
		end
		if n == 0 then say("export_models: nothing selected (pick A/B or right-click entities)") return end
	else
		local r, e2 = recordOfModel(which)
		if not r then say("export_models: %s: %s", which, e2) return end
		out[which] = r
		n = 1
	end
	local path = writeJSON("models_samas.txt", { models = out })
	say("export_models: %d model(s) -> %s", n, path)
end

function SAMAS.exportLayout()
	local list = selected()
	if #list == 0 then say("export_layout: nothing selected") return end
	local items = {}
	for i, e in ipairs(list) do
		items[i] = { class = e:GetClass(), model = e:GetModel(), pos = e:GetPos(), ang = e:GetAngles(),
			mins = e:OBBMins(), maxs = e:OBBMaxs(), ground = groundOffset(e, list) }
	end
	local stamp = os.date("%Y%m%d_%H%M%S")
	local rec = M.layoutRecord(items, game.GetMap(), stamp)
	local path = writeJSON("layout_" .. stamp .. ".txt", rec)
	local row = rec.row
	say("export_layout: %d entities -> %s%s", #items, path,
		row and string.format("  spacing mean %s max err %s", f3(row.mean), f3(row.max_err)) or "")
end

------------------------------------------------------------------ console
local function safe(name, fn)
	concommand.Add(name, function(ply, cmd, args)
		local ok, err = pcall(fn, args or {})
		if not ok then say("%s: error: %s", name, tostring(type(err) == "table" and err.message or err)) end
	end)
end

safe("samas_measure", function()
	local lines = measure()
	push()
	if #lines == 0 then say("measure: no points (left-click with the samas tool)") return end
	say("%s", table.concat(lines, " | "))
end)
safe("samas_export_models", function(args) SAMAS.exportModels(args[1]) end)
safe("samas_export_layout", function() SAMAS.exportLayout() end)
