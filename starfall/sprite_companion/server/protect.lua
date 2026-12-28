--@name sc/server/protect
--@server

--[[
    PROTECT ─ combat decision layer.

    Reads the threat cache (targeting.lua) and decides WHICH weapon to
    use per engagement, honoring the configured attack_mode:

      auto      → explosive for groups / distant threats,
                  crush for single tanky close threats
      explosive → explosive only
      crush     → crush only
      both      → alternate for maximum chaos

    Exposes P.engage() which ai_core calls when a threat is in range.
]]

local R  = SC.R
local U  = R.use("core/util")
local C  = R.use("core/config")
local E  = R.use("core/events")
local T  = R.use("server/targeting")
local CE = R.use("server/combat_explosive")
local CC = R.use("server/combat_crush")

local P = {}
local lastWeapon = "crush"   -- so "both" starts with explosive
local kills = 0

local function clusterSize(threat, threats)
    -- How many threats within one blast radius of this one?
    local rSqr = C.get("boom_radius") ^ 2
    local n = 0
    local center = threat.ent:getPos()
    for i = 1, #threats do
        if U.alive(threats[i].ent) and U.distSqr(threats[i].ent:getPos(), center) < rSqr then
            n = n + 1
        end
    end
    return n
end

local function chooseWeapon(threat, threats)
    local mode = C.get("attack_mode")
    if mode == "explosive" then return "explosive" end
    if mode == "crush" then return "crush" end
    if mode == "both" then
        lastWeapon = (lastWeapon == "explosive") and "crush" or "explosive"
        return lastWeapon
    end
    -- auto: groups → explosive, loners → crush; fall back to whichever is off cooldown
    if clusterSize(threat, threats) >= 2 and CE.canFire() then return "explosive" end
    if CC.canFire() then return "crush" end
    if CE.canFire() then return "explosive" end
    return nil
end

--- Try to attack the primary threat. Returns true if a strike launched.
function P.engage()
    if not C.get("protect_enabled") then return false end

    local threats = T.getThreats()
    local primary = threats[1]
    if not primary or not U.alive(primary.ent) then return false end

    -- Only engage inside engage_range of the sprite... handled by ai_core
    local weapon = chooseWeapon(primary, threats)
    if not weapon then return false end

    local fired
    if weapon == "explosive" then
        fired = CE.strike(primary)
        if not fired and CC.canFire() and C.get("attack_mode") == "auto" then
            fired = CC.strike(primary)
        end
    else
        fired = CC.strike(primary)
        if not fired and CE.canFire() and C.get("attack_mode") == "auto" then
            fired = CE.strike(primary)
        end
    end
    return fired or false
end

-- Kill tracking for personality flavor + HUD.
E.on("strike_fired", function(kind, npc)
    timer.simple(0.6, function()
        if npc and npc:isValid() and (not npc.getHealth or npc:getHealth() <= 0) then
            kills = kills + 1
            E.emit("sc_kill", npc, kind, kills)
        end
    end)
end)

function P.getKills() return kills end

return P
