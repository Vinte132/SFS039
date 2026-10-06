--@name sc/server/interact
--@server

--[[
    INTERACT ─ player interaction + prop pickup/carry/fetch.

    Features:
      * greets players who come near (throttled per-player)
      * reacts when a player presses E while looking at the sprite
      * prop pickup: grabs nearest valid prop within range (mass-capped),
        carries it above itself, delivers to owner or a commanded point
      * chat commands (prefix configurable):
          !sprite come | stay | fetch | drop | guard | passive | menu

    Carry implementation: per-tick setPos is jittery and fights physics;
    instead we apply a velocity steer toward the carry point each tick —
    smooth, cheap, and props stay physically simulated (they can still be
    shot out of the sprite's grip, which feels great).
]]

local R  = SC.R
local U  = R.use("core/util")
local C  = R.use("core/config")
local S  = R.use("core/scheduler")
local E  = R.use("core/events")
local N  = R.use("core/netmsg")
local Mv = R.use("server/movement")

local I = {}

local carried      = nil        -- entity being carried
local deliverTo    = nil        -- vector destination or nil
local greeted      = {}         -- player → next greet time
local mode         = "follow"   -- follow | stay | guard | passive
local stayPos      = nil

local timerCurtime = timer.curtime

function I.getMode() return mode end
function I.getStayPos() return stayPos end
function I.getCarried() return carried end

local function say(msg)
    if not C.get("voice_lines") then return end
    N.send("sprite_say", { text = msg })
end

-- ── Prop pickup ───────────────────────────────────────────────────────
local function findProp()
    local range = C.get("pickup_range")
    local maxMass = C.get("pickup_mass")
    local spos = Mv.getPos()
    local near = find.inSphere(spos, range, function(e)
        if not e:isValid() then return false end
        if e:getClass() ~= "prop_physics" then return false end
        local phys = e:getPhysicsObject()
        if not phys or not phys:isValid() then return false end
        return phys:getMass() <= maxMass
    end)
    local best, bestD
    for i = 1, #near do
        local d = U.distSqr(near[i]:getPos(), spos)
        if not bestD or d < bestD then best, bestD = near[i], d end
    end
    return best
end

function I.pickup(target)
    if not C.get("pickup_enabled") then return false end
    if carried then return false end
    local prop = target or findProp()
    if not prop then
        say("No props nearby I can lift!")
        return false
    end
    carried = prop
    deliverTo = nil
    say("Got it! ✦")
    E.emit("prop_grabbed", prop)
    return true
end

function I.drop()
    if not carried then return end
    E.emit("prop_dropped", carried)
    carried = nil
    deliverTo = nil
    say("Dropped.")
end

function I.fetchToOwner()
    if not carried then
        if not I.pickup() then return end
    end
    local me = owner()
    if U.alive(me) then
        deliverTo = me:getPos()
        say("Bringing it over!")
    end
end

-- Carry steering: velocity-based, per tick, priority (smoothness matters).
S.task("carry", 0, function(dt)
    if not carried then return end
    if not carried:isValid() then carried = nil; return end
    if dt <= 0 or dt > 0.5 then dt = 0.015 end

    local holdPoint
    if deliverTo then
        -- Move sprite (and prop) toward delivery point; ai_core reads this.
        holdPoint = Mv.getPos() - Vector(0, 0, C.get("carry_height") * 0.5)
        if U.distSqr(Mv.getPos(), deliverTo) < 90 * 90 then
            I.drop()
            return
        end
    else
        holdPoint = Mv.getPos() - Vector(0, 0, C.get("carry_height") * 0.5)
    end

    local phys = carried:getPhysicsObject()
    if phys and phys:isValid() then
        local toHold = holdPoint - carried:getPos()
        local want   = toHold * 10          -- proportional steer
        local cur    = phys:getVelocity()
        phys:setVelocity(cur + (want - cur) * math.min(1, dt * 8))
    end
end, true)

function I.getDeliverTo() return deliverTo end

-- ── Greeting nearby players ──────────────────────────────────────────
local GREET_LINES = {
    "Hey %s! ✦", "Hello there, %s!", "*sparkles at %s*", "Hi %s, stay close — I've got you.",
}

S.task("greet", 0.5, function()
    if not C.get("enabled") or not C.get("greet_players") then return end
    local spos = Mv.getPos()
    local rangeSqr = C.get("greet_range") ^ 2
    local now = timerCurtime()
    local players = find.allPlayers()
    for i = 1, #players do
        local p = players[i]
        if U.alive(p) and U.distSqr(p:getPos(), spos) < rangeSqr then
            if (greeted[p] or 0) < now then
                greeted[p] = now + 60  -- one greet per minute per player
                say(string.format(GREET_LINES[math.random(#GREET_LINES)], p:getName()))
                N.send("fx_greet", { ply = p:getName() })
            end
        end
    end
end)

-- ── E-key petting ────────────────────────────────────────────────────
hook.add("KeyPress", "sc_pet", function(ply, key)
    if not C.get("pet_response") then return end
    if key ~= IN_KEY.USE then return end
    if not U.alive(ply) then return end
    local eye = ply:getEyeTrace()
    if eye.HitPos and U.distSqr(eye.HitPos, Mv.getPos()) < 60 * 60 then
        N.send("fx_pet", { ply = ply:getName() })
        say("*happy sprite noises* ✦")
        E.emit("petted", ply)
    end
end)

-- ── Chat commands ────────────────────────────────────────────────────
local COMMANDS = {
    come = function(ply)
        mode = "follow"; stayPos = nil
        say("Coming!")
    end,
    stay = function(ply)
        mode = "stay"; stayPos = Mv.getPos()
        say("Holding position.")
    end,
    guard = function(ply)
        mode = "guard"; stayPos = Mv.getPos()
        say("Guarding this area. Nothing gets past me.")
    end,
    passive = function(ply)
        mode = "passive"
        say("Standing down.")
    end,
    fetch = function(ply) I.fetchToOwner() end,
    pickup = function(ply) I.pickup() end,
    drop = function(ply) I.drop() end,
    menu = function(ply)
        if ply == owner() then N.send("open_menu", {}, ply) end
    end,
}

hook.add("PlayerSay", "sc_chat", function(ply, text)
    local prefix = C.get("chat_prefix")
    if text:sub(1, #prefix):lower() ~= prefix:lower() then return end
    if C.get("owner_only_cmd") and ply ~= owner() then return end

    local cmd = text:sub(#prefix + 2):lower():match("^(%S*)") or ""
    local fn = COMMANDS[cmd]
    if fn then
        fn(ply)
        if ply == owner() then return "" end -- hide owner's command from chat
    else
        say("Commands: come, stay, guard, passive, fetch, pickup, drop, menu")
    end
end)

E.on("cfg_changed", function(key, value)
    if key == "enabled" and not value then
        I.drop()
    end
end)

return I
