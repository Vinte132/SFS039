--@name sc/server/targeting
--@server

--[[
    TARGETING ─ threat scanner, decoupled from combat.

    Performance notes:
      * find.byClass is expensive → runs at config `scan_rate` Hz, NOT per
        tick, via the scheduler.
      * results are cached in a sorted threat list; combat/ai read the
        cache for free.
      * distance math uses squared lengths; sqrt only for the final HUD
        readout.

    Threat model:
      "zombies"      → classic zombie classes
      "hostile_npcs" → zombies + combine/antlion/etc.
      "all_npcs"     → anything npc_* that is alive
]]

local R = SC.R
local U = R.use("core/util")
local C = R.use("core/config")
local S = R.use("core/scheduler")
local E = R.use("core/events")

local T = {}

local ZOMBIE_CLASSES = {
    ["npc_zombie"] = true, ["npc_fastzombie"] = true, ["npc_poisonzombie"] = true,
    ["npc_zombie_torso"] = true, ["npc_zombine"] = true, ["npc_fastzombie_torso"] = true,
    ["npc_headcrab"] = true, ["npc_headcrab_fast"] = true, ["npc_headcrab_black"] = true,
}
local HOSTILE_EXTRA = {
    ["npc_combine_s"] = true, ["npc_metropolice"] = true, ["npc_manhack"] = true,
    ["npc_antlion"] = true, ["npc_antlionguard"] = true, ["npc_hunter"] = true,
    ["npc_rollermine"] = true, ["npc_turret_floor"] = true,
}

local threats = {}        -- sorted array of {ent=, dsq=, protectee=}
local protectees = {}     -- players being watched

local findByClass = find.byClass
local findAllPlayers = find.allPlayers

local function isThreat(ent, filter)
    if not U.alive(ent) then return false end
    local cls = ent:getClass()
    if filter == "zombies" then
        return ZOMBIE_CLASSES[cls] or false
    elseif filter == "hostile_npcs" then
        return ZOMBIE_CLASSES[cls] or HOSTILE_EXTRA[cls] or false
    else -- all_npcs
        return cls:sub(1, 4) == "npc_"
    end
end

local function rebuildProtectees()
    protectees = {}
    local me = owner()
    if U.alive(me) then protectees[#protectees + 1] = me end
    if C.get("protect_others") then
        local players = findAllPlayers()
        for i = 1, #players do
            local p = players[i]
            if p ~= me and U.alive(p) then protectees[#protectees + 1] = p end
        end
    end
end

local function scan()
    if not C.get("enabled") or not C.get("protect_enabled") then
        threats = {}
        return
    end

    rebuildProtectees()
    if #protectees == 0 then threats = {}; return end

    local filter   = C.get("target_filter")
    local rangeSqr = C.get("threat_range") ^ 2
    local found    = {}

    -- One class-wildcard query covers all NPC types; filter in Lua.
    local npcs = findByClass("npc_*")
    for i = 1, #npcs do
        local npc = npcs[i]
        if isThreat(npc, filter) then
            local npos = npc:getPos()
            -- Nearest protectee decides threat priority.
            local bestD, bestP
            for j = 1, #protectees do
                local d = U.distSqr(npos, protectees[j]:getPos())
                if d < rangeSqr and (not bestD or d < bestD) then
                    bestD, bestP = d, protectees[j]
                end
            end
            if bestD then
                found[#found + 1] = { ent = npc, dsq = bestD, protectee = bestP }
            end
        end
    end

    table.sort(found, function(a, b) return a.dsq < b.dsq end)
    threats = found

    if #found > 0 then
        E.emit("threats_updated", found)
    end
end

-- Scan rate is user-tunable; re-register the task when it changes.
local function registerScan()
    local hz = math.clamp(C.get("scan_rate") or 4, 1, 10)
    S.task("targeting_scan", 1 / hz, scan)
end
registerScan()
C.onChange("scan_rate", registerScan)

function T.getThreats()   return threats end
function T.primary()      return threats[1] end
function T.getProtectees() return protectees end

return T
