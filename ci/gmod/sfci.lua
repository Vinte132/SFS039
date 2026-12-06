-- sfci: runs StarfallEx chips on a real headless Garry's Mod server and writes what happened to data/sfci/result.json.
-- Job: data/sfci/job.json = { "duration": s, "npcs": [{class, model, pos, health}], "chips": [{name, file, pos, duration}] }
-- A chip reports by setting the global table CI_RESULT (the harness reads it from the instance env at the end).
-- Server realm only: a bot owns the chips, and bots have no client, so client-side code never runs here.
if CLIENT then return end

local LOG = {}
local function log(s) s = os.date("!%H:%M:%S ") .. tostring(s) print("[sfci] " .. s) LOG[#LOG + 1] = s end

local function vec(t) return Vector(t[1] or 0, t[2] or 0, t[3] or 0) end

local function finish(result)
	result.log = LOG
	file.CreateDir("sfci")
	file.Write("sfci/result.json", util.TableToJSON(result, true))
	log("result written; quitting")
	timer.Simple(1, function() game.ConsoleCommand("quit\n") end)
end

local function run()
	local raw = file.Read("sfci/job.json", "DATA")
	if not raw then log("no data/sfci/job.json") return finish({ ok = false, why = "no job" }) end
	local job = util.JSONToTable(raw) or {}
	local result = { ok = true, map = game.GetMap(), sf = SF and SF.Version or "?", chips = {}, npcs = {} }
	log("job loaded: " .. #(job.chips or {}) .. " chip(s) on " .. game.GetMap())

	local bot = player.GetBots()[1]
	if not IsValid(bot) then log("no bot") return finish({ ok = false, why = "no bot" }) end
	bot:SetPos(Vector(0, 0, 0))

	-- world-owned NPCs (no CPPI on this server: SF's own prop owner table decides access)
	local npcs = {}
	for i, n in ipairs(job.npcs or {}) do
		local e = ents.Create(n.class or "npc_zombie")
		if IsValid(e) then
			if n.model then e:SetModel(n.model) end
			e:SetPos(vec(n.pos or { 200 * i, 0, 0 }))
			e:Spawn()
			if n.health then e:SetHealth(n.health) end
			npcs[i] = { e = e, start = e:Health(), class = e:GetClass() }
		end
	end

	local procs = {}
	for i, c in ipairs(job.chips or {}) do
		local code = file.Read("sfci/" .. c.file, "DATA")
		local rec = { name = c.name or c.file, file = c.file, errors = {} }
		result.chips[i] = rec
		if not code then
			rec.errors[1] = "chip file missing: data/sfci/" .. c.file
		else
			local ent = ents.Create("starfall_processor")
			ent:SetPos(vec(c.pos or { 0, 0, 40 }))
			ent:Spawn()
			local origError = ent.Error
			ent.Error = function(self, err)
				local msg = istable(err) and (err.message or tostring(err)) or tostring(err)
				rec.errors[#rec.errors + 1] = msg
				log("chip " .. rec.name .. " error: " .. msg)
				return origError(self, err)
			end
			ent:Compile({ owner = bot, files = { ["main.txt"] = code }, mainfile = "main.txt" })
			rec.compiled = ent.instance ~= nil
			procs[i] = ent
			log("chip " .. rec.name .. (rec.compiled and " running" or " failed to start"))
		end
	end

	timer.Simple(job.duration or 10, function()
		for i, ent in pairs(procs) do
			local rec = result.chips[i]
			if IsValid(ent) then
				rec.cpu_us = ent:GetCPUus()
				rec.cpu_percent = ent:GetCPUpercent()
				local inst = ent.instance
				if inst and inst.env and istable(inst.env.CI_RESULT) then
					local ok, copy = pcall(function() return util.JSONToTable(util.TableToJSON(inst.env.CI_RESULT)) end)
					rec.report = ok and copy or "CI_RESULT not serialisable"
				end
				rec.alive = inst ~= nil
			end
		end
		for i, n in pairs(npcs) do
			result.npcs[i] = { class = n.class, start = n.start, health = IsValid(n.e) and n.e:Health() or 0, alive = IsValid(n.e) and n.e:Health() > 0 }
		end
		finish(result)
	end)
end

hook.Add("InitPostEntity", "sfci", function()
	RunConsoleCommand("sv_hibernate_think", "1")
	timer.Simple(2, function() RunConsoleCommand("bot") end)
	timer.Simple(5, function()
		local ok, err = pcall(run)
		if not ok then log("harness error: " .. tostring(err)) finish({ ok = false, why = tostring(err) }) end
	end)
end)
