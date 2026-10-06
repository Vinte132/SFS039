--@name sc/server/ai_core
--@server

--[[
    AI CORE ─ top-level state machine. Produces ONE decision per tick:
    "where should the sprite be, and should it attack?"

    States:
      IDLE     orbit/hover near owner
      FOLLOW   owner moving → trail behind
      STAY     hold stayPos (from !sprite stay/guard)
      CARRY    delivering a prop
      COMBAT   intercept position between threat and protectee; strike
               when inside engage_range

    Priority: COMBAT > CARRY > STAY > FOLLOW/IDLE.
    All heavy data (threats) is pre-computed by targeting.lua; this file
    is pure cheap decision logic and runs at 20 Hz.
]]

local R  = SC.R
local U  = R.use("core/util")
local C  = R.use("core/config")
local S  = R.use("core/scheduler")
local E  = R.use("core/events")
local N  = R.use("core/netmsg")
local Mv = R.use("server/movement")
local T  = R.use("server/targeting")
local I  = R.use("server/interact")
local P  = R.use("server/protect")

local AI = {}
local state = "IDLE"
local orbitAngle = 0

local timerCurtime = timer.curtime

local function ownerAnchor()
    local me = owner()
    if not U.alive(me) then return nil end
    return me:getPos() + Vector(0, 0, C.get("hover_height"))
end

local function decide(dt, now)
    if not C.get("enabled") then return end

    local mode = I.getMode()
    local threats = T.getThreats()
    local primary = threats[1]

    -- ── COMBAT ──
    if primary and U.alive(primary.ent) and mode ~= "passive" and C.get("protect_enabled") then
        state = "COMBAT"
        local tpos = primary.ent:getPos()
        local ppos = primary.protectee and U.alive(primary.protectee)
                     and primary.protectee:getPos() or (ownerAnchor() or tpos)

        -- Position: hover between protectee and threat, biased toward threat.
        local mid = ppos + (tpos - ppos) * 0.6 + Vector(0, 0, C.get("hover_height") + 30)
        Mv.setGoal(mid)

        -- Strike when sprite is close enough to the threat.
        if U.distSqr(Mv.getPos(), tpos) < C.get("engage_range") ^ 2 then
            P.engage()
        end
        return
    end

    -- ── CARRY (delivery in progress) ──
    if I.getCarried() and I.getDeliverTo() then
        state = "CARRY"
        local dest = I.getDeliverTo()
        Mv.setGoal(dest + Vector(0, 0, C.get("hover_height")))
        return
    end

    -- ── STAY / GUARD ──
    if (mode == "stay" or mode == "guard") and I.getStayPos() then
        state = "STAY"
        Mv.setGoal(I.getStayPos())
        return
    end

    -- ── FOLLOW / IDLE ──
    local anchor = ownerAnchor()
    if not anchor then
        state = "IDLE"
        return
    end

    local me = owner()
    local ownerSpeed = me:getVelocity():getLengthSqr()

    if ownerSpeed > 40 * 40 then
        state = "FOLLOW"
        -- Trail behind the owner's movement direction.
        local back = me:getVelocity():getNormalized() * -C.get("follow_dist")
        Mv.setGoal(anchor + back)
    else
        state = "IDLE"
        if C.get("orbit_mode") then
            orbitAngle = orbitAngle + dt * 0.8
            Mv.setGoal(U.orbit(anchor, C.get("orbit_radius"), orbitAngle, 10))
        else
            Mv.setGoal(anchor + Vector(C.get("follow_dist") * 0.5, 0, 0))
        end
    end
end

function AI.getState() return state end

function AI.boot()
    S.task("ai_decide", 0.05, decide, true)

    -- Status broadcast for the HUD (low rate).
    S.task("ai_status", 0.5, function()
        N.send("sprite_status", {
            state   = state,
            mode    = I.getMode(),
            threats = #T.getThreats(),
            kills   = P.getKills(),
            carrying = I.getCarried() ~= nil,
            cpu     = math.round(quotaAverage() / quotaMax() * 1000) / 10,
        })
    end)

    -- Wire perf settings to the scheduler.
    C.onChange("cpu_budget", function(v)
        R.use("core/scheduler").setBudget(v / 100)
    end)
    R.use("core/scheduler").setBudget(C.get("cpu_budget") / 100)

    print("[SC] Ultimate Sprite Companion v" .. SC.VERSION .. " online. Say '" ..
        C.get("chat_prefix") .. " menu' or press Use on the chip to configure.")
end

return AI
