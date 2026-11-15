-- sfsim_dump (client): fonts, model bounds, client constants and client limits.
-- Output: garrysmod/data/sfsim_dump/<part>_cl.txt (the server part writes <part>_sv.txt).
--
--   sfsim_dump                 everything (client parts here, server parts via sfsim_dump_sv)
--   sfsim_dump fonts|models|constants|limits|map|manifest    one part
-- Convars: sfsim_dump_font_sizes "8-72" (ranges and lists: "8-32,36,48,64,72")

if not CLIENT then return end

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

local cv_sizes = CreateClientConVar("sfsim_dump_font_sizes", "8-72", false, false, "font sizes sfsim_dump measures")

-- StarfallEx render.createFont's documented base fonts (libs_cl/render.lua) + "Default", which SF's
-- own default font uses.
local FAMILIES = {
	"Default", "Akbar", "Coolvetica", "Roboto", "Roboto Mono", "FontAwesome", "Courier New", "Verdana", "Arial",
	"HalfLife2", "hl2mp", "csd", "Tahoma", "Trebuchet", "Trebuchet MS", "DejaVu Sans Mono", "Lucida Console",
	"Times New Roman",
}
-- SF's defined_fonts (built-in GMod fonts usable with render.setFont)
local BUILTIN = {
	"DebugFixed", "DebugFixedSmall", "Default", "Marlett", "Trebuchet18", "Trebuchet24", "HudHintTextLarge",
	"HudHintTextSmall", "CenterPrintText", "HudSelectionText", "CloseCaption_Normal", "CloseCaption_Bold",
	"CloseCaption_BoldItalic", "ChatFont", "TargetID", "TargetIDSmall", "HL2MPTypeDeath", "BudgetLabel", "HudNumbers",
	"DermaDefault", "DermaDefaultBold", "DermaLarge", "GModNotify", "ScoreboardDefault", "ScoreboardDefaultTitle",
	"GModToolName", "GModToolSubtitle", "GModToolHelp", "GModToolScreen", "ContentHeader", "GModWorldtip",
}
local WEIGHTS = { 400, 700 }
local SAMPLE = "The quick brown fox jumps over the lazy dog 0123456789 WAVE Tj fi -> [x]"

------------------------------------------------------------------ helpers
local function finite(n) return n == n and n ~= math.huge and n ~= -math.huge end

local function write(part, tbl)
	local path = OUT .. "/" .. part .. "_cl.txt"
	file.Write(path, util.TableToJSON(tbl, false))
	log("wrote data/%s (%d bytes)", path, file.Size(path, "DATA") or -1)
end

local function parseSizes(s)
	local out, seen = {}, {}
	for part in string.gmatch(s, "[^,%s]+") do
		local a, b = part:match("^(%d+)%-(%d+)$")
		a, b = tonumber(a or part), tonumber(b or part)
		if a and b then
			for i = math.max(1, a), math.min(256, b) do if not seen[i] then seen[i] = true out[#out + 1] = i end end
		end
	end
	table.sort(out)
	return out
end

-- one measurement: per-char advance for 32..126, line height, sample width
local function measure(fontname)
	surface.SetFont(fontname)
	local adv, sum = {}, 0
	local _, h = surface.GetTextSize("Ag")
	for c = 32, 126 do
		local w = surface.GetTextSize(string.char(c))
		adv[#adv + 1] = w
	end
	for i = 1, #SAMPLE do sum = sum + adv[SAMPLE:byte(i) - 31] end
	local sw = surface.GetTextSize(SAMPLE)
	local spw = surface.GetTextSize(" ")
	return { h = h, adv = adv, sample_w = sw, sum_w = sum, space = spw }
end

------------------------------------------------------------------ parts
local parts = {}

function parts.manifest()
	local sf = {}
	for _, f in ipairs({ "starfall/sflib.lua", "starfall/instance.lua", "starfall/libs_sh/builtins.lua" }) do
		local s = file.Read(f, "LUA")
		if s then sf[f] = util.CRC(s) end
	end
	write("manifest", {
		realm = "client", gmod = VERSIONSTR or tostring(VERSION), gmod_version = VERSION, branch = BRANCH,
		map = game.GetMap(), sf = sf, sf_loaded = SF ~= nil, wire = WireLib ~= nil, date = os.date("!%Y-%m-%dT%H:%M:%SZ"),
		screen = { ScrW(), ScrH() }, os = system.IsLinux() and "linux" or system.IsWindows() and "windows" or "osx",
	})
end

-- Fonts are created exactly as SF's render.createFont does (same CreateFont fields and SF's defaults:
-- antialias false, no additive/shadow/outline, blursize 0, scanlines 0, extended false).
function parts.fonts()
	local sizes = parseSizes(cv_sizes:GetString())
	local fonts, n = {}, 0
	local total = #FAMILIES * #WEIGHTS * #sizes
	for _, family in ipairs(FAMILIES) do
		for _, weight in ipairs(WEIGHTS) do
			for _, size in ipairs(sizes) do
				local name = string.format("sfsimdump_%s_%d_%d", family:gsub("%W", ""), size, weight)
				surface.CreateFont(name, { size = size, weight = weight, antialias = false, additive = false,
					font = family, shadow = false, outline = false, blursize = 0, scanlines = 0, extended = false })
				local m = measure(name)
				m.family, m.size, m.weight = family, size, weight
				fonts[string.lower(family) .. "|" .. weight .. "|" .. size] = m
				n = n + 1
				if n % 40 == 0 then
					log("fonts %d/%d", n, total)
					coroutine.yield()
				end
			end
		end
	end
	local builtin = {}
	for _, name in ipairs(BUILTIN) do
		local ok, m = pcall(measure, name)
		if ok then builtin[name] = m end
	end
	write("fonts", { sample = SAMPLE, first_char = 32, antialias = false, sizes = sizes, weights = WEIGHTS,
		fonts = fonts, builtin = builtin })
end

local function addModel(set, list, m)
	m = string.lower(m):gsub("\\", "/")
	if not set[m] then set[m] = true list[#list + 1] = m end
end

local function scanStarfallData(set, list)
	local stack, nfiles = { "starfall" }, 0
	while #stack > 0 do
		local dir = table.remove(stack)
		local files, dirs = file.Find(dir .. "/*", "DATA")
		for _, f in ipairs(files or {}) do
			if f:match("%.txt$") or f:match("%.lua$") then
				local s = file.Read(dir .. "/" .. f, "DATA") or ""
				for m in s:gmatch("[\"']([%w_%-%./]+%.mdl)[\"']") do addModel(set, list, m) end
				nfiles = nfiles + 1
				if nfiles % 25 == 0 then coroutine.yield() end
			end
		end
		for _, d in ipairs(dirs or {}) do stack[#stack + 1] = dir .. "/" .. d end
	end
	return nfiles
end

function parts.models()
	local set, list = {}, {}
	for _, f in ipairs(file.Find("models/holograms/*.mdl", "GAME") or {}) do addModel(set, list, "models/holograms/" .. f) end
	-- StarfallEx's own models + common building blocks
	for _, m in ipairs({ "models/spacecode/sfchip.mdl", "models/spacecode/sfchip_medium.mdl", "models/spacecode/sfchip_small.mdl",
		"models/hunter/plates/plate2x2.mdl", "models/bull/dynamicbuttonsf.mdl", "models/hunter/blocks/cube025x025x025.mdl",
		"models/hunter/blocks/cube05x05x05.mdl", "models/hunter/blocks/cube1x1x1.mdl", "models/props_junk/wood_crate001a.mdl",
		"models/props_c17/oildrum001.mdl", "models/props_phx/construct/metal_plate1.mdl", "models/player/kleiner.mdl" }) do
		addModel(set, list, m)
	end
	local nfiles = scanStarfallData(set, list)
	-- optional extra list written by sfsim (one model per line)
	for line in string.gmatch(file.Read(OUT .. "/model_list.txt", "DATA") or "", "[^\r\n]+") do
		if line:match("%.mdl$") then addModel(set, list, line) end
	end
	log("models: %d candidates (%d chip files scanned)", #list, nfiles)
	local out, bad = {}, {}
	for i, m in ipairs(list) do
		if util.IsValidModel(m) then
			local e = ClientsideModel(m, RENDERGROUP_OTHER)
			if IsValid(e) then
				local mins, maxs = e:GetModelBounds()
				local rmins, rmaxs = e:GetRenderBounds()
				local function v(x) return { math.Round(x.x, 3), math.Round(x.y, 3), math.Round(x.z, 3) } end
				out[m] = { mins = v(mins), maxs = v(maxs), rmins = v(rmins), rmaxs = v(rmaxs) }
				e:Remove()
			else
				bad[#bad + 1] = m
			end
		else
			bad[#bad + 1] = m
		end
		if i % 20 == 0 then coroutine.yield() end
	end
	write("models", { models = out, invalid = bad })
end

function parts.constants()
	local consts, tables, n = {}, {}, 0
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
	write("constants", { realm = "client", constants = consts, tables = tables })
end

function parts.limits()
	local cv = {}
	for _, name in ipairs(SFSIM_DUMP_CONVARS) do
		local c = GetConVar(name)
		if c then cv[name] = c:GetString() end
	end
	write("limits", { realm = "client", convars = cv, fps_max = GetConVar("fps_max") and GetConVar("fps_max"):GetString() })
end

------------------------------------------------------------------ runner
local queue, running = {}, nil
local ORDER = { "manifest", "constants", "limits", "models", "fonts" }

local function enqueue(which)
	if which == "all" or which == "" then
		for _, p in ipairs(ORDER) do queue[#queue + 1] = p end
	elseif parts[which] then
		queue[#queue + 1] = which
	elseif which ~= "map" then
		log("unknown part '%s' (all, fonts, models, constants, limits, map, manifest)", which)
	end
end

hook.Add("Think", "sfsim_dump", function()
	if not running then
		local name = table.remove(queue, 1)
		if not name then return end
		running = { name = name, co = coroutine.create(parts[name]), t0 = SysTime() }
		log("%s ...", name)
	end
	local budget = SysTime() + 0.010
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

concommand.Add("sfsim_dump", function(_, _, args)
	local which = string.lower(args[1] or "all")
	enqueue(which)
	-- server parts (constants/limits/map/manifest) run on the server side
	if which == "all" or which == "constants" or which == "limits" or which == "map" or which == "manifest" then
		RunConsoleCommand("sfsim_dump_sv", which)
	end
end, nil, "sfsim_dump [all|fonts|models|constants|limits|map|manifest]")
