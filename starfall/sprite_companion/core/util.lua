--@name sc/core/util
--@shared

--[[
    UTIL ─ hot-path helpers, all locals captured once.
    Every other module pulls from here instead of re-deriving math.
]]

local U = {}

-- Localized stdlib (micro-opt: removes _G lookups in inner loops)
local mathClamp, mathMin, mathMax = math.clamp, math.min, math.max
local mathSin, mathCos, mathPi    = math.sin, math.cos, math.pi
local mathRand                    = math.rnd or math.random

U.clamp = mathClamp

function U.lerp(t, a, b) return a + (b - a) * t end

function U.approach(cur, target, step)
    if cur < target then return mathMin(cur + step, target) end
    return mathMax(cur - step, target)
end

--- Critically damped spring toward a target vector (smooth hover motion).
function U.springVec(pos, vel, target, stiffness, damping, dt)
    local accel = (target - pos) * stiffness - vel * damping
    vel = vel + accel * dt
    return pos + vel * dt, vel
end

--- Cheap bobbing offset, phase-driven so it never drifts with lag.
function U.bob(timeNow, amp, speed, phase)
    return mathSin(timeNow * speed + (phase or 0)) * amp
end

--- Orbit point on a horizontal circle.
function U.orbit(center, radius, angleRad, height)
    return center + Vector(mathCos(angleRad) * radius, mathSin(angleRad) * radius, height or 0)
end

function U.rand(a, b) return mathRand(a, b) end

--- Squared-distance filter (avoid sqrt in loops).
function U.distSqr(a, b)
    local d = a - b
    return d:getLengthSqr()
end

--- Safe entity check in one call.
function U.alive(ent)
    return ent and ent:isValid() and (not ent.getHealth or ent:getHealth() > 0)
end

--- Returns a function that rate-limits `fn` to once per `interval` sec.
function U.throttle(interval, fn)
    local nextOk = 0
    return function(...)
        local now = timer.curtime()
        if now < nextOk then return end
        nextOk = now + interval
        return fn(...)
    end
end

--- Shallow copy.
function U.copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

--- Deep copy (tables only, no cycles expected in configs).
function U.deepCopy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = U.deepCopy(v) end
    return out
end

--- Weighted random pick from array of {weight=n, ...}.
function U.pickWeighted(list)
    local total = 0
    for i = 1, #list do total = total + (list[i].weight or 1) end
    local roll = mathRand() * total
    for i = 1, #list do
        roll = roll - (list[i].weight or 1)
        if roll <= 0 then return list[i] end
    end
    return list[#list]
end

return U
