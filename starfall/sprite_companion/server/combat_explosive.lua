--@name sc/server/combat_explosive
--@server

--[[
    COMBAT: EXPLOSIVE ─ E2-style "explosive strike".

    Mirrors Wire E2's explode() idiom but through SF's game.blastDamage,
    with a player-safety ring: the strike is ABORTED (not just reduced)
    if any protectee is inside `boom_safe_dist` of the blast point.

    API: CE.strike(threat) → true if fired.
]]

local R = SC.R
local U = R.use("core/util")
local C = R.use("core/config")
local E = R.use("core/events")
local N = R.use("core/netmsg")
local T = R.use("server/targeting")

local CE = {}
local nextBoom = 0

local timerCurtime = timer.curtime
local hasBlast = game and game.blastDamage ~= nil

local function playersSafe(center)
    local safeSqr = C.get("boom_safe_dist") ^ 2
    local protectees = T.getProtectees()
    for i = 1, #protectees do
        if U.distSqr(protectees[i]:getPos(), center) < safeSqr then
            return false
        end
    end
    return true
end

function CE.canFire()
    return timerCurtime() >= nextBoom
end

--- Execute an explosive strike at a threat. Returns true on success.
function CE.strike(threat)
    local now = timerCurtime()
    if now < nextBoom then return false end
    if not U.alive(threat.ent) then return false end

    local center = threat.ent:getPos() + Vector(0, 0, 8)
    if not playersSafe(center) then
        E.emit("strike_aborted", "players_too_close", center)
        return false
    end

    nextBoom = now + C.get("boom_cooldown")

    local dmg    = C.get("boom_damage")
    local radius = C.get("boom_radius")

    if hasBlast then
        game.blastDamage(center, radius, dmg)
    else
        -- Fallback: direct entity damage in radius (no blastDamage perm).
        local victims = find.inSphere(center, radius)
        for i = 1, #victims do
            local v = victims[i]
            if U.alive(v) and v:getClass():sub(1, 4) == "npc_" and v.applyDamage then
                local falloff = 1 - math.min(1, v:getPos():getDistance(center) / radius)
                pcall(function() v:applyDamage(dmg * falloff, owner(), chip()) end)
            end
        end
    end

    -- Tell clients to render the boom (effect + sound chosen in config).
    N.send("fx_explosion", {
        x = center[1], y = center[2], z = center[3],
        r = radius,
        effect = C.get("boom_effect"),
        sound  = C.get("boom_sound"),
    })

    E.emit("strike_fired", "explosive", threat.ent, center)
    return true
end

return CE
