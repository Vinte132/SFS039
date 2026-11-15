-- sfsim_dump (server): measures what only the real game knows and writes it as JSON for
-- `python3 sfsim.py import-dump`. Output: garrysmod/data/sfsim_dump/<part>_sv.txt
--
-- Commands (server console, or the listen host / singleplayer player):
--   sfsim_dump_sv [all|constants|limits|map|manifest]
-- In a game with a client, type `sfsim_dump` in the client console instead: it runs the client
-- parts (fonts, models, client constants/limits) and forwards to this one.
-- On a dedicated server `sfsim_dump` is registered here too.

if not SERVER then return end

local OUT = "sfsim_dump"
file.CreateDir(OUT)

local function log(fmt, ...) MsgC(Color(120, 220, 160), "[sfsim_dump] ", color_white, string.format(fmt, ...), "\n") end

-- BEGIN CONVARS (tools/gen_dump_convars.py)
SFSIM_DUMP_CONVARS = {
	"sf_bass_max",
	"sf_bass_max_cl",
	"sf_bullets_burstmax",
	"sf_bullets_burstmax_cl",
	"sf_bullets_burstrate",
	"sf_bullets_burstrate_cl",
	"sf_bullets_damage_burstmax",
	"sf_bullets_damage_burstmax_cl",
	"sf_bullets_damage_burstrate",
	"sf_bullets_damage_burstrate_cl",
	"sf_bullets_maxforce",
	"sf_bullets_maxhull",
	"sf_collisionlistener_max",
	"sf_collisionlistener_max_cl",
	"sf_concmd_burstmax",
	"sf_concmd_burstmax_cl",
	"sf_concmd_burstrate",
	"sf_concmd_burstrate_cl",
	"sf_constraints_max",
	"sf_constraints_max_cl",
	"sf_decals_burstmax",
	"sf_decals_burstmax_cl",
	"sf_decals_burstrate",
	"sf_decals_burstrate_cl",
	"sf_effects_burstmax",
	"sf_effects_burstmax_cl",
	"sf_effects_burstrate",
	"sf_effects_burstrate_cl",
	"sf_emitSound_burstmax",
	"sf_emitSound_burstmax_cl",
	"sf_emitSound_burstrate",
	"sf_emitSound_burstrate_cl",
	"sf_enabled_cl",
	"sf_file_asyncmax",
	"sf_file_temp_write_burstmax",
	"sf_file_temp_write_burstmax_cl",
	"sf_file_temp_write_burstrate",
	"sf_file_temp_write_burstrate_cl",
	"sf_file_tempmax",
	"sf_file_tempmaxage",
	"sf_file_tempmaxsize",
	"sf_file_tempmaxusersize",
	"sf_givemoney_burstmax",
	"sf_givemoney_burstmax_cl",
	"sf_givemoney_burstrate",
	"sf_givemoney_burstrate_cl",
	"sf_holograms_draw_burstmax",
	"sf_holograms_draw_burstmax_cl",
	"sf_holograms_draw_burstrate",
	"sf_holograms_draw_burstrate_cl",
	"sf_holograms_max",
	"sf_holograms_max_cl",
	"sf_holograms_maxclips",
	"sf_http_requests_max",
	"sf_http_requests_max_cl",
	"sf_input_lock_cooldown",
	"sf_json_maxsize",
	"sf_manipulateBone_burstmax",
	"sf_manipulateBone_burstmax_cl",
	"sf_manipulateBone_burstrate",
	"sf_manipulateBone_burstrate_cl",
	"sf_mesh_max",
	"sf_mesh_max_cl",
	"sf_mesh_triangles_burstmax",
	"sf_mesh_triangles_burstmax_cl",
	"sf_mesh_triangles_burstrate",
	"sf_mesh_triangles_burstrate_cl",
	"sf_mesh_triangles_max",
	"sf_mesh_triangles_max_cl",
	"sf_model_precache_time_burstmax",
	"sf_model_precache_time_burstmax_cl",
	"sf_model_precache_time_burstrate",
	"sf_model_precache_time_burstrate_cl",
	"sf_moneyrequest_burstmax",
	"sf_moneyrequest_burstmax_cl",
	"sf_moneyrequest_burstrate",
	"sf_moneyrequest_burstrate_cl",
	"sf_moneyrequest_timeout",
	"sf_moneyrequest_verbose_cl",
	"sf_moneyrequest_verbose_sv",
	"sf_navareas_max",
	"sf_navareas_max_cl",
	"sf_net_burstmax",
	"sf_net_burstmax_cl",
	"sf_net_burstrate",
	"sf_net_burstrate_cl",
	"sf_nextbots_max",
	"sf_nextbots_max_cl",
	"sf_nextbots_ragdolls_max",
	"sf_nextbots_ragdolls_max_cl",
	"sf_notify_cl",
	"sf_npcs_lag_compensated_max",
	"sf_npcs_lag_compensated_max_cl",
	"sf_particleeffects_max",
	"sf_particleeffects_max_cl",
	"sf_particleemitters_max",
	"sf_particleemitters_max_cl",
	"sf_particles_max",
	"sf_permissions_entity_cachelife",
	"sf_permissions_entity_owneraccess",
	"sf_player_model_scale_max",
	"sf_print_burstmax",
	"sf_print_burstmax_cl",
	"sf_print_burstrate",
	"sf_print_burstrate_cl",
	"sf_projectedlights_max",
	"sf_projectedlights_max_cl",
	"sf_props_burstmax",
	"sf_props_burstmax_cl",
	"sf_props_burstrate",
	"sf_props_burstrate_cl",
	"sf_props_custom_maxconvexesperprop",
	"sf_props_custom_maxsize",
	"sf_props_custom_maxverticesperconvex",
	"sf_props_custom_minvertexdistance",
	"sf_props_custom_vertices_max",
	"sf_props_custom_vertices_max_cl",
	"sf_props_max",
	"sf_props_max_cl",
	"sf_pvs_pointlimit",
	"sf_ram_max",
	"sf_ram_max_cl",
	"sf_render_maxdatamaterialsize",
	"sf_render_maxfonts",
	"sf_render_maxrenderviewsperframe",
	"sf_restart_cooldown",
	"sf_restart_cooldown_cl",
	"sf_sounds_burstmax",
	"sf_sounds_burstmax_cl",
	"sf_sounds_burstrate",
	"sf_sounds_burstrate_cl",
	"sf_sounds_max",
	"sf_sounds_max_cl",
	"sf_sounds_unique_max",
	"sf_timebuffer",
	"sf_timebuffer_cl",
	"sf_timebuffer_cl_global",
	"sf_timebuffer_cl_owner",
	"sf_timebuffer_global",
	"sf_timebuffersize",
	"sf_timebuffersize_cl",
	"sf_timebuffersoftlock",
	"sf_timebuffersoftlock_cl",
	"sf_timebuffersoftlock_cl_owner",
	"sf_timebuffersoftlock_superuser",
	"sf_timer_max",
	"sf_timer_max_cl",
	"sf_userdata_max",
	"sf_vehicle_use_distance",
}
-- END CONVARS

------------------------------------------------------------------ helpers
local function finite(n) return n == n and n ~= math.huge and n ~= -math.huge end

local function write(part, tbl)
	local path = OUT .. "/" .. part .. "_sv.txt"
	file.Write(path, util.TableToJSON(tbl, false))
	log("wrote data/%s (%d bytes)", path, file.Size(path, "DATA") or -1)
end

local function sfFingerprint()
	local out = {}
	for _, f in ipairs({ "starfall/sflib.lua", "starfall/instance.lua", "starfall/libs_sh/builtins.lua" }) do
		local s = file.Read(f, "LUA")
		if s then out[f] = util.CRC(s) end
	end
	return out
end

local function manifest()
	return {
		realm = "server", gmod = VERSIONSTR or tostring(VERSION), gmod_version = VERSION, branch = BRANCH,
		map = game.GetMap(), dedicated = game.IsDedicated(), singleplayer = game.SinglePlayer(),
		sf = sfFingerprint(), sf_loaded = SF ~= nil, wire = WireLib ~= nil, date = os.date("!%Y-%m-%dT%H:%M:%SZ"),
		tick_interval = engine.TickInterval(),
	}
end

------------------------------------------------------------------ parts (each returns a coroutine body)
local parts = {}

function parts.manifest()
	write("manifest", manifest())
end

-- Uppercase globals with number values, plus uppercase tables of numbers (TEXFILTER, ...).
function parts.constants()
	local consts, tables = {}, {}
	local n = 0
	for k, v in pairs(_G) do
		if isstring(k) and k:match("^[A-Z][A-Z0-9_]+$") then
			if isnumber(v) and finite(v) then
				consts[k] = v
			elseif istable(v) and k ~= "SF" then
				local t, ok, any = {}, true, false
				for k2, v2 in pairs(v) do
					if isstring(k2) and isnumber(v2) and finite(v2) then t[k2] = v2 any = true
					else ok = false break end
				end
				if ok and any then tables[k] = t end
			end
		end
		n = n + 1
		if n % 2000 == 0 then coroutine.yield() end
	end
	write("constants", { realm = "server", constants = consts, tables = tables })
end

function parts.limits()
	local cv, missing = {}, {}
	for _, name in ipairs(SFSIM_DUMP_CONVARS) do
		local c = GetConVar(name)
		if c then cv[name] = c:GetString() elseif not name:match("_cl$") then missing[#missing + 1] = name end
	end
	write("limits", { realm = "server", convars = cv, missing = missing, tick_interval = engine.TickInterval(),
		maxplayers = game.MaxPlayers(), sv_lan = GetConVar("sv_lan") and GetConVar("sv_lan"):GetString() })
end

local function r1(x) return math.Round(x, 1) end
local heightfield -- defined below parts.map

-- World brush faces (skipping sky/nodraw), else a heightfield of downward traces.
function parts.map()
	local world = game.GetWorld()
	-- polys: visible solid faces; polys_nodraw: invisible but solid; polys_sky: sky faces (traces hit them, HitSky)
	local polys, nodraw, sky, skipped = {}, {}, {}, 0
	local surfs = world.GetBrushSurfaces and world:GetBrushSurfaces()
	if istable(surfs) and #surfs > 0 then
		for i, s in ipairs(surfs) do
			local list = polys
			if s.IsWater and s:IsWater() then list = nil
			elseif s:IsSky() then list = sky
			elseif s:IsNoDraw() then list = nodraw end
			if not list then
				skipped = skipped + 1
			else
				local vs = s:GetVertices()
				if vs and #vs >= 3 then
					local p = {}
					for _, v in ipairs(vs) do p[#p + 1] = r1(v.x) p[#p + 1] = r1(v.y) p[#p + 1] = r1(v.z) end
					list[#list + 1] = p
				end
			end
			if i % 500 == 0 then coroutine.yield() end
		end
		-- displacements (terrain) aren't brush surfaces and have no Lua geometry API: sample them
		-- top-down and keep only the points whose trace hit a displacement
		local disp = heightfield(world, true)
		write("map", { map = game.GetMap(), source = "brush", polys = polys, polys_nodraw = nodraw, polys_sky = sky, skipped = skipped, disp_heights = disp,
			bounds = (function() local a, b = world:GetModelBounds() return a and { a.x, a.y, a.z, b.x, b.y, b.z } end)() })
		return
	end
	write("map", { map = game.GetMap(), source = "heightfield", heights = heightfield(world, false) })
end

-- grid of downward traces over the world bounds (max 512x512). onlyDisp: keep every displacement
-- surface the column passes through (a list of z per point: the 3D skybox's terrain sits above the
-- map's), else the first solid hit per point.
function heightfield(world, onlyDisp) -- assigns the forward-declared local
	local mins, maxs = world:GetModelBounds()
	if not mins then mins, maxs = Vector(-16384, -16384, -16384), Vector(16384, 16384, 16384) end
	local step = math.max(64, math.ceil(math.max(maxs.x - mins.x, maxs.y - mins.y) / 512))
	local rows, count = {}, 0
	for y = mins.y, maxs.y, step do
		local row = {}
		for x = mins.x, maxs.x, step do
			local start, stop = Vector(x, y, maxs.z - 1), Vector(x, y, mins.z + 1)
			local zs = {}
			for _ = 1, 24 do
				local tr = util.TraceLine({ start = start, endpos = stop, mask = MASK_SOLID_BRUSHONLY })
				count = count + 1
				if tr.StartSolid then
					if not (tr.FractionLeftSolid and tr.FractionLeftSolid < 1) then break end
					start = start + (stop - start) * tr.FractionLeftSolid + Vector(0, 0, -1)
				elseif not tr.Hit then
					break
				else
					if not tr.HitSky and (not onlyDisp or tr.HitTexture == "**displacement**") then
						zs[#zs + 1] = r1(tr.HitPos.z)
						if not onlyDisp or #zs >= 4 then break end
					end
					-- continue below this surface (displacement collision re-hits within a few units)
					start = tr.HitPos + Vector(0, 0, -32)
				end
				if start.z <= stop.z then break end
			end
			if onlyDisp then row[#row + 1] = #zs > 0 and zs or false
			else row[#row + 1] = zs[1] or false end
			if count % 2000 < 24 then coroutine.yield() end
		end
		rows[#rows + 1] = row
	end
	return { x0 = mins.x, y0 = mins.y, step = step, rows = rows, layers = onlyDisp or nil }
end

------------------------------------------------------------------ assets: every file the server can see
-- Recursive file.Find over the GAME path (all mounted content). Paths are lowercase, without the
-- top folder and without extension: "props_c17/oildrum001" for models/props_c17/oildrum001.mdl.
local function walk(root, ext, out)
	local stack, n = { "" }, 0
	while #stack > 0 do
		local dir = table.remove(stack)
		local files, dirs = file.Find(root .. "/" .. dir .. "*", "GAME")
		for _, f in ipairs(files or {}) do
			local l = string.lower(f)
			for _, e in ipairs(ext) do
				if l:sub(-#e - 1) == "." .. e then out[string.lower(dir) .. l:sub(1, -#e - 2)] = true break end
			end
		end
		for _, d in ipairs(dirs or {}) do stack[#stack + 1] = dir .. d .. "/" end
		n = n + 1
		if n % 40 == 0 then coroutine.yield() end
	end
end
local function keys(t) local o = {} for k in pairs(t) do o[#o + 1] = k end table.sort(o) return o end

local assetSets -- reused by parts.models
local function collectAssets()
	if assetSets then return assetSets end
	local m, mat, snd = {}, {}, {}
	walk("models", { "mdl" }, m)
	walk("materials", { "vmt" }, mat)
	walk("sound", { "wav", "mp3", "ogg" }, snd)
	assetSets = { models = m, materials = mat, sounds = snd }
	return assetSets
end

function parts.assets()
	local a = collectAssets()
	local scripts = keys(sound.GetTable and (function() local t = {} for _, n in ipairs(sound.GetTable()) do t[string.lower(n)] = true end return t end)() or {})
	local fx = {}
	for _, f in ipairs(file.Find("particles/*.pcf", "GAME") or {}) do fx[#fx + 1] = string.lower(f) end
	write("assets", { realm = "server", models = keys(a.models), materials = keys(a.materials), sounds = keys(a.sounds),
		soundscripts = scripts, pcf = fx })
end

-- Real size, mass and bones of every model. Spawns each one as a prop for a moment.
local function v3(x) return { math.Round(x.x, 3), math.Round(x.y, 3), math.Round(x.z, 3) } end
function parts.models()
	local a = collectAssets()
	local list = keys(a.models)
	local out, bad = {}, 0
	for i, rel in ipairs(list) do
		local m = "models/" .. rel .. ".mdl"
		if util.IsValidModel(m) then
			-- prop_dynamic: bounds, bones, sequences (works for every model)
			local d = ents.Create("prop_dynamic")
			local r
			if IsValid(d) then
				d:SetModel(m)
				d:SetPos(Vector(0, 0, -30000))
				if pcall(d.Spawn, d) then
					r = { mins = v3(d:OBBMins()), maxs = v3(d:OBBMaxs()) }
					local bc = d:GetBoneCount() or 0
					if bc > 1 then
						local b = {}
						for j = 0, bc - 1 do b[#b + 1] = d:GetBoneName(j) end
						r.bones = b
					end
					local seq = d:GetSequenceList()
					if seq and #seq > 1 then r.seqs = #seq end
				end
				d:Remove()
			end
			-- prop_physics: mass, volume, surface material (only models with a physics mesh)
			if r and util.IsValidProp(m) then
				local e = ents.Create("prop_physics")
				if IsValid(e) then
					e:SetModel(m)
					e:SetPos(Vector(0, 0, -30000))
					if pcall(e.Spawn, e) then
						local po = e:GetPhysicsObject()
						if IsValid(po) then
							r.mass = math.Round(po:GetMass(), 3)
							r.vol = math.Round(po:GetVolume() or 0, 1)
							r.mat = po:GetMaterial()
							local pc = e:GetPhysicsObjectCount()
							if pc > 1 then r.physobjs = pc end
						end
					end
					e:Remove()
				end
			end
			if r then out[m] = r else bad = bad + 1 end
		else bad = bad + 1 end
		if i % 15 == 0 then coroutine.yield() end
	end
	write("models", { realm = "server", models = out, failed = bad })
end

------------------------------------------------------------------ surface properties (friction, elasticity, density)
-- Measured: sliding friction = friction(prop material) * friction(ground material).
function parts.surfaces()
	local out = {}
	for i = 0, 1023 do
		local n = util.GetSurfacePropName(i)
		if not n or n == "" then break end
		local d = util.GetSurfaceData(i)
		if d then out[n] = { friction = math.Round(d.friction, 4), elasticity = math.Round(d.elasticity, 4), density = math.Round(d.density, 1) } end
	end
	local tr = util.TraceLine({ start = Vector(0, 0, 100), endpos = Vector(0, 0, -30000) })
	write("surfaces", { realm = "server", surfaces = out, ground = util.GetSurfacePropName(tr.SurfaceProps) })
end

------------------------------------------------------------------ map extras: static prop models and brush entities
-- staticmodels: bounds of the models listed in data/sfsim_dump/model_list.txt (one per line; written by
-- sfsim from the map's static prop lump). Run with the map loaded so its packed models exist.
function parts.staticmodels()
	local out, bad = {}, {}
	local i = 0
	for line in string.gmatch(file.Read(OUT .. "/model_list.txt", "DATA") or "", "[^\r\n]+") do
		local m = string.lower(line)
		local d = ents.Create("prop_dynamic")
		if IsValid(d) then
			d:SetModel(m)
			d:SetPos(Vector(0, 0, -30000))
			if pcall(d.Spawn, d) and d:GetModel() == m then
				out[m] = { mins = v3(d:OBBMins()), maxs = v3(d:OBBMaxs()) }
			else bad[#bad + 1] = m end
			d:Remove()
		end
		-- collision shape: the physics mesh (convex pieces, triangle lists in model space)
		if out[m] and util.IsValidProp(m) then
			local e = ents.Create("prop_physics")
			if IsValid(e) then
				e:SetModel(m)
				e:SetPos(Vector(0, 0, -30000))
				if pcall(e.Spawn, e) then
					local po = e:GetPhysicsObject()
					local cv = IsValid(po) and po.GetMeshConvexes and po:GetMeshConvexes()
					if cv then
						local hulls = {}
						for _, hull in ipairs(cv) do
							local flat = {}
							for _, vtx in ipairs(hull) do local q = vtx.pos flat[#flat + 1] = r1(q.x) flat[#flat + 1] = r1(q.y) flat[#flat + 1] = r1(q.z) end
							hulls[#hulls + 1] = flat
						end
						out[m].hulls = hulls
					end
				end
				e:Remove()
			end
		end
		i = i + 1
		if i % 15 == 0 then coroutine.yield() end
	end
	write("staticmodels_" .. game.GetMap(), { realm = "server", map = game.GetMap(), models = out, failed = bad })
end

-- brushents: faces of solid brush-model entities (doors, func_brush, func_wall...) in world space
function parts.brushents()
	local list = {}
	for _, e in ipairs(ents.GetAll()) do
		local mdl = e:GetModel()
		if mdl and mdl:sub(1, 1) == "*" and e:GetSolid() ~= SOLID_NONE and e.GetBrushSurfaces then
			local surfs = e:GetBrushSurfaces() or {}
			local polys = {}
			for _, sf in ipairs(surfs) do
				if not sf:IsSky() and not (sf.IsWater and sf:IsWater()) then
					local p = {}
					for _, v in ipairs(sf:GetVertices() or {}) do
						local w = e:LocalToWorld(v)
						p[#p + 1] = r1(w.x) p[#p + 1] = r1(w.y) p[#p + 1] = r1(w.z)
					end
					if #p >= 9 then polys[#polys + 1] = p end
				end
			end
			if #polys > 0 then list[#list + 1] = { class = e:GetClass(), model = mdl, polys = polys } end
		end
	end
	write("brushents_" .. game.GetMap(), { realm = "server", map = game.GetMap(), ents = list })
end

------------------------------------------------------------------ runner (spreads work across ticks)
local queue, running = {}, nil
local ORDER = { "manifest", "constants", "limits", "map", "assets", "models", "surfaces" }

local function enqueue(which)
	if which == "all" or which == "" then
		for _, p in ipairs(ORDER) do queue[#queue + 1] = p end
	elseif parts[which] then
		queue[#queue + 1] = which
	elseif which == "fonts" then
		-- client-only parts: nothing to do here
	else
		log("unknown part '%s' (server parts: all, %s)", which, table.concat(ORDER, ", "))
	end
end

hook.Add("Think", "sfsim_dump", function()
	if not running then
		local name = table.remove(queue, 1)
		if not name then return end
		running = { name = name, co = coroutine.create(parts[name]), t0 = SysTime() }
		log("%s ...", name)
	end
	local budget = SysTime() + 0.008
	while running and SysTime() < budget do
		local ok, err = coroutine.resume(running.co)
		if not ok then
			log("%s FAILED: %s", running.name, tostring(err))
			running = nil
		elseif coroutine.status(running.co) == "dead" then
			log("%s done in %.2fs", running.name, SysTime() - running.t0)
			running = nil
		end
	end
end)

local function allowed(ply)
	if not IsValid(ply) then return true end -- server console
	return game.SinglePlayer() or ply:IsListenServerHost() or ply:IsSuperAdmin()
end

local function cmd(ply, _, args)
	if not allowed(ply) then return end
	enqueue(string.lower(args[1] or "all"))
end
concommand.Add("sfsim_dump_sv", cmd)
if game.IsDedicated() then concommand.Add("sfsim_dump", cmd) end

log("loaded: type sfsim_dump in the console (output: garrysmod/data/%s/)", OUT)
