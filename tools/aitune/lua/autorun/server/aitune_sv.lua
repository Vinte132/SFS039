-- aitune (server): live tuning of StarfallEx chips that expose a TUNE table, driven by Claude through gmod-mcp.
-- Local/LAN only: does nothing unless sv_lan is 1 (same guard as the patched gmod-mcp addon).
-- Contract: see specs/mech_v3.md (TUNE.rev / cfg / parts / ai, plain Lua values only).
AddCSLuaFile("autorun/client/aitune_cl.lua")
util.AddNetworkString("aitune_cam")

timer.Simple(0, function()
    if GetConVar("sv_lan"):GetInt() ~= 1 then
        MsgC(Color(255, 80, 80), "[aitune] disabled: sv_lan is not 1 (local only)\n")
        return
    end

    AT = AT or {}
    local cur -- current processor entity

    local function tuneOf(p)
        local inst = IsValid(p) and p.instance
        return inst and inst.env and inst.env.TUNE, inst
    end

    function AT.chips()
        local out = {}
        for _, p in ipairs(ents.FindByClass("starfall_processor")) do
            local T = tuneOf(p)
            if T then out[#out + 1] = p:EntIndex() .. " " .. tostring(p.name or (p.instance and p.instance.mainfile) or "?") end
        end
        return table.concat(out, "\n")
    end

    -- pick a chip by entity index; default = newest chip with TUNE
    function AT.use(idx)
        if idx then cur = Entity(idx) return tuneOf(cur) and ("using " .. idx) or "no TUNE on " .. idx end
        local best
        for _, p in ipairs(ents.FindByClass("starfall_processor")) do
            if tuneOf(p) and (not best or p:EntIndex() > best:EntIndex()) then best = p end
        end
        cur = best
        return best and ("using " .. best:EntIndex()) or "no chip with TUNE"
    end

    local function T()
        if not tuneOf(cur) then AT.use() end
        local t, inst = tuneOf(cur)
        if not t then error("no running chip with a TUNE table", 0) end
        return t, inst
    end

    local function split(path)
        local keys = {}
        for k in string.gmatch(path, "[^%.]+") do keys[#keys + 1] = tonumber(k) or k end
        return keys
    end

    local function copy(v)
        if type(v) ~= "table" then return v end
        local o = {}
        for k, x in pairs(v) do o[k] = copy(x) end
        return o
    end

    local function enc(v)
        if type(v) == "table" then return util.TableToJSON(v) end
        return tostring(v)
    end

    function AT.get(path)
        local v = T()
        for _, k in ipairs(split(path or "")) do
            if type(v) ~= "table" then return "no such path: " .. path end
            v = v[k]
        end
        return enc(v)
    end

    -- AT.set("cfg.walkSpeed", 50)  or  AT.set{ ["cfg.walkSpeed"] = 50, ["parts.hood.color"] = {255,0,0,255} }
    -- Only existing paths (typo guard). One rev bump per call.
    function AT.set(path, value)
        local t = T()
        local edits = type(path) == "table" and path or { [path] = value }
        local log = {}
        for p, val in pairs(edits) do
            local keys = split(p)
            local parent = t
            for i = 1, #keys - 1 do
                parent = parent[keys[i]]
                if type(parent) ~= "table" then error("no such path: " .. p, 0) end
            end
            local last = keys[#keys]
            if parent[last] == nil then error("no such key (typo?): " .. p, 0) end
            log[#log + 1] = p .. ": " .. enc(parent[last]) .. " -> " .. enc(val)
            parent[last] = copy(val)
        end
        t.rev = (t.rev or 0) + 1
        return table.concat(log, "\n") .. "\nrev " .. t.rev
    end

    -- compact view: cfg on one line, one line per part
    function AT.dump(section)
        local t = T()
        local out = {}
        if section == nil or section == "cfg" then
            local ks = table.GetKeys(t.cfg or {})
            table.sort(ks)
            local c = {}
            for _, k in ipairs(ks) do c[#c + 1] = k .. "=" .. enc(t.cfg[k]) end
            out[#out + 1] = "cfg: " .. table.concat(c, " ")
        end
        if section == nil or section == "parts" then
            local ks = table.GetKeys(t.parts or {})
            table.sort(ks)
            for _, k in ipairs(ks) do
                local p = t.parts[k]
                out[#out + 1] = string.format("%s<%s %s pos=%s ang=%s scale=%s col=%s%s", k, tostring(p.parent),
                    tostring(p.model):match("([^/]+)%.mdl$") or tostring(p.model), enc(p.pos), enc(p.ang), enc(p.scale),
                    enc(p.color), p.hide and " HIDDEN" or "")
            end
        end
        out[#out + 1] = "rev=" .. tostring(t.rev) .. " hash=" .. tostring(t.hash) .. " err=" .. tostring(t.err)
        return table.concat(out, "\n")
    end

    -- live state of the chip (MECHX.S when present) + CPU
    function AT.state()
        local _, inst = T()
        local X = inst.env.MECHX
        local s = X and X.S or {}
        -- SF keeps cpu_average only while it checks CPU for this owner (off for a listen host); sfsim measures CPU
        local cpu = inst.cpu_average and string.format("%.0fus", inst.cpu_average * 1e6) or "n/a(use sfsim)"
        return string.format("speed=%.1f yaw=%.0f plantL=%s plantR=%s bob=%.2f rev=%s err=%s cpu=%s",
            tonumber(s.speed) or -1, tonumber(s.yaw) or -1, tostring(s.plantL), tostring(s.plantR), tonumber(s.bob) or 0,
            tostring(s.rev), tostring(inst.env.TUNE.err), cpu)
    end

    -- AI drive without a pilot: fwd/turn in -1..1 for secs seconds
    function AT.walk(fwd, turn, secs)
        local t = T()
        t.ai = { fwd = fwd or 1, turn = turn or 0, untilT = CurTime() + (secs or 3) }
        return "ai drive " .. enc(t.ai)
    end

    function AT.save(name)
        local t = T()
        file.CreateDir("aitune")
        local f = "aitune/" .. (name or "mech") .. ".json"
        file.Write(f, util.TableToJSON({ cfg = t.cfg, parts = t.parts }, true))
        return "saved data/" .. f
    end

    function AT.load(name)
        local t = T()
        local s = file.Read("aitune/" .. (name or "mech") .. ".json", "DATA")
        if not s then return "no file" end
        local d = util.JSONToTable(s)
        if not d then return "bad json" end
        t.cfg, t.parts = d.cfg or t.cfg, d.parts or t.parts
        t.rev = (t.rev or 0) + 1
        return "loaded, rev " .. t.rev
    end

    -- Orbit camera on the host client for screenshots: yaw relative to the mech's front (0 = looking at its face),
    -- pitch down in degrees, dist in units. AT.cam(false) restores the normal view.
    function AT.cam(yaw, pitch, dist, lift)
        local _, inst = T()
        local X = inst.env.MECHX
        local seat = X and X.seat and inst.Types and inst.Types.Entity and inst.Types.Entity.Unwrap(X.seat)
        local ply = Entity(1)
        if not IsValid(ply) then return "no host player" end
        net.Start("aitune_cam")
        if yaw == false then
            net.WriteBool(false)
        else
            net.WriteBool(true)
            net.WriteEntity(IsValid(seat) and seat or cur)
            net.WriteFloat(yaw or 30)
            net.WriteFloat(pitch or 10)
            net.WriteFloat(dist or 260)
            net.WriteFloat(lift or 60)
        end
        net.Send(ply)
        return yaw == false and "cam off" or "cam on"
    end

    -- spawn data/starfall/<fname> as a chip 250 u in front of the host (undo-able), and make it current
    function AT.spawn(fname)
        local owner = Entity(1)
        if not IsValid(owner) then return "no host player" end
        local code = file.Read("starfall/" .. fname, "DATA")
        if not code then return "no file data/starfall/" .. fname end
        local yaw = owner:EyeAngles().y
        local base = owner:GetPos() + Angle(0, yaw, 0):Forward() * 250 + Vector(0, 0, 40)
        local g = util.TraceLine({ start = base, endpos = base - Vector(0, 0, 4000), filter = owner, mask = MASK_SOLID })
        local p = ents.Create("starfall_processor")
        p:SetModel("models/spacecode/sfchip.mdl")
        p:SetPos(g.HitPos + Vector(0, 0, 2))
        p:SetAngles(Angle(0, yaw + 180, 0))
        p:Spawn()
        if p.CPPISetOwner then p:CPPISetOwner(owner) end
        p:SetCreator(owner)
        local ph = p:GetPhysicsObject()
        if IsValid(ph) then ph:EnableMotion(false) end
        undo.Create("aitune chip") undo.AddEntity(p) undo.SetPlayer(owner) undo.Finish()
        local ok, err = pcall(p.Compile, p, { owner = owner, files = { [fname] = code }, mainfile = fname })
        cur = p
        return "spawned " .. p:EntIndex() .. " compile_ok=" .. tostring(ok) .. (err and (" err=" .. tostring(err)) or "")
    end

    function AT.help()
        return "AT.spawn(file) AT.chips() AT.use(idx) AT.dump([cfg|parts]) AT.get(path) AT.set(path,val | {path=val,...}) "
            .. "AT.state() AT.walk(fwd,turn,secs) AT.cam(yaw,pitch,dist,lift | false) AT.save(name) AT.load(name)"
    end

    MsgC(Color(80, 255, 80), "[aitune] ready (AT.help())\n")
end)
