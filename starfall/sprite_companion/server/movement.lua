--@name sc/server/movement
--@server

--[[
    MOVEMENT ─ spring-damped hover body.

    The sprite's physical presence is one invisible server holo anchor
    position (pure math — no physics object needed server-side, clients
    render the pretty version). Spring integration gives organic motion
    for free with ~zero quota cost.

    Public API:
      Mv.getPos() / Mv.getVel()
      Mv.setGoal(vec)           ai_core feeds goals every tick
      Mv.snapTo(vec)            teleport (long-distance catchup)
]]

local R = SC.R
local U = R.use("core/util")
local C = R.use("core/config")
local S = R.use("core/scheduler")
local N = R.use("core/netmsg")

local Mv = {}

local pos  = chip():getPos() + Vector(0, 0, 60)
local vel  = Vector(0, 0, 0)
local goal = pos
local phase = math.random() * math.pi * 2

local timerCurtime = timer.curtime

function Mv.getPos() return pos end
function Mv.getVel() return vel end

function Mv.setGoal(v) goal = v end

function Mv.snapTo(v)
    pos = v
    vel = Vector(0, 0, 0)
    N.send("sprite_snap", { x = v[1], y = v[2], z = v[3] })
end

-- Per-tick integration (priority task: motion must never stutter).
S.task("movement", 0, function(dt)
    if not C.get("enabled") then return end
    if dt <= 0 or dt > 0.5 then dt = 0.015 end

    local now = timerCurtime()
    local target = goal + Vector(0, 0, U.bob(now, C.get("bob_amp"), C.get("bob_speed"), phase))

    -- Teleport catch-up when owner outruns the sprite.
    if U.distSqr(pos, target) > C.get("teleport_dist") ^ 2 then
        Mv.snapTo(target)
        return
    end

    pos, vel = U.springVec(pos, vel, target, C.get("stiffness"), C.get("damping"), dt)

    -- Clamp speed so stiffness spikes can't launch the sprite.
    local maxSpd = C.get("speed")
    if vel:getLengthSqr() > maxSpd * maxSpd then
        vel = vel:getNormalized() * maxSpd
    end
end, true)

-- Position broadcast at 20 Hz (clients interpolate; no need for tick-rate net spam).
S.task("movement_net", 0.05, function()
    if not C.get("enabled") then return end
    N.send("sprite_pos", {
        x = math.round(pos[1] * 10) / 10,
        y = math.round(pos[2] * 10) / 10,
        z = math.round(pos[3] * 10) / 10,
        vx = math.round(vel[1]), vy = math.round(vel[2]), vz = math.round(vel[3]),
    })
end, true)

return Mv
