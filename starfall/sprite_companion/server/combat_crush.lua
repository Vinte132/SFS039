--@name sc/server/combat_crush
--@server

--[[
    COMBAT: PROP CRUSH ─ spawns a heavy prop above the target and slams
    it down at configured velocity. Physics does the killing; the prop is
    cleaned up after `crush_cleanup` seconds.

    Safety / perf:
      * live-crusher cap (crush_count) so prop spam is impossible
      * props.canSpawn() checked; burst limits respected
      * crushers are frozen → aimed → unfrozen+launched in one tick
      * cleanup via timer, with a sweeper task as a fallback

    API: CC.strike(threat) → true if fired.
]]

local R = SC.R
local U = R.use("core/util")
local C = R.use("core/config")
local E = R.use("core/events")
local N = R.use("core/netmsg")
local S = R.use("core/scheduler")

local CC = {}
local nextCrush = 0
local live = {}           -- array of {ent=, dieAt=}

local timerCurtime = timer.curtime

local function cleanup(ent)
    if ent and ent:isValid() then
        pcall(function() ent:remove() end)
    end
end

-- Fallback sweeper in case timers get starved.
S.task("crush_sweeper", 1, function()
    local now = timerCurtime()
    for i = #live, 1, -1 do
        local c = live[i]
        if not (c.ent and c.ent:isValid()) then
            table.remove(live, i)
        elseif now >= c.dieAt then
            cleanup(c.ent)
            table.remove(live, i)
        end
    end
end)

function CC.canFire()
    return timerCurtime() >= nextCrush and #live < C.get("crush_count") and props.canSpawn()
end

--- Drop a crusher on a threat. Returns true on success.
function CC.strike(threat)
    local now = timerCurtime()
    if now < nextCrush then return false end
    if #live >= C.get("crush_count") then return false end
    if not U.alive(threat.ent) then return false end
    if not props.canSpawn() then return false end

    local tpos   = threat.ent:getPos()
    local tvel   = threat.ent.getVelocity and threat.ent:getVelocity() or Vector(0, 0, 0)
    local height = C.get("crush_height")
    local speed  = C.get("crush_speed")

    -- Lead the target: time to fall = height / speed.
    local lead   = tvel * (height / speed)
    local spawnAt = tpos + lead + Vector(0, 0, height)

    local ok, crusher = pcall(props.create, spawnAt, Angle(0, 0, 0), C.get("crush_prop"), true)
    if not ok or not crusher or not crusher:isValid() then return false end

    nextCrush = now + C.get("crush_cooldown")

    pcall(function()
        crusher:setMass(C.get("crush_mass"))
        crusher:enableGravity(false)
        crusher:setFrozen(false)
        local phys = crusher:getPhysicsObject()
        if phys and phys:isValid() then
            phys:setVelocity(Vector(0, 0, -speed))
        else
            crusher:setVelocity(Vector(0, 0, -speed))
        end
    end)

    live[#live + 1] = { ent = crusher, dieAt = now + C.get("crush_cleanup") }

    local id = "crush_" .. tostring(crusher:entIndex())
    timer.create(id, C.get("crush_cleanup"), 1, function()
        cleanup(crusher)
    end)

    N.send("fx_crush", { x = spawnAt[1], y = spawnAt[2], z = spawnAt[3] })
    E.emit("strike_fired", "crush", threat.ent, spawnAt)
    return true
end

return CC
