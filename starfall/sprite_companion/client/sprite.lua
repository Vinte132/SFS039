--@name sc/client/sprite
--@client

--[[
    SPRITE ─ client-side visual body.

    Rendering strategy (performance):
      * server sends position at 20 Hz; client extrapolates with the sent
        velocity → buttery motion with tiny net cost.
      * holograms (core + rings) are created ONCE and transformed per
        frame — never respawned on config change (props are re-styled
        live instead).
      * particle trail is a fixed-size ring buffer drawn as beams in one
        render hook; no per-particle objects/GC churn.
]]

local R = SC.R
local U = R.use("core/util")
local C = R.use("core/config")
local N = R.use("core/netmsg")
local S = R.use("core/scheduler")

local Sp = {}

-- Interpolated state
local netPos = chip():getPos() + Vector(0, 0, 60)
local netVel = Vector(0, 0, 0)
local netAt  = 0
local drawPos = netPos

-- Holograms
local core, rings = nil, {}
local holosReady = false

local timerCurtime = timer.curtime
local mathSin, mathCos = math.sin, math.cos

-- Trail ring buffer
local TRAIL_MAX = 40
local trail = {}
local trailHead = 0

local function buildHolos()
    if holosReady then return end
    if not holograms.canSpawn or not holograms.canSpawn() then return end

    local ok = pcall(function()
        core = holograms.create(netPos, Angle(), "models/holograms/hq_sphere.mdl", Vector(1))
        core:setMaterial("models/debug/debugwhite")
        core:suppressEngineLighting(true)

        local maxRings = math.min(4, (C.get("max_holos") or 8) - 1)
        for i = 1, maxRings do
            local ring = holograms.create(netPos, Angle(), "models/holograms/hq_torus_thin.mdl", Vector(1))
            ring:setMaterial("models/debug/debugwhite")
            ring:suppressEngineLighting(true)
            rings[i] = ring
        end
    end)
    holosReady = ok and core ~= nil
end

function Sp.getDrawPos() return drawPos end

-- Net receivers
N.receive("sprite_pos", function(d)
    netPos = Vector(d.x, d.y, d.z)
    netVel = Vector(d.vx or 0, d.vy or 0, d.vz or 0)
    netAt  = timerCurtime()
end)

N.receive("sprite_snap", function(d)
    netPos = Vector(d.x, d.y, d.z)
    drawPos = netPos
    netVel = Vector(0, 0, 0)
    netAt = timerCurtime()
    -- Clear trail on teleport.
    trail = {}
    trailHead = 0
end)

N.receive("sprite_say", function(d)
    local name = C.get("name") or "Sprite"
    local col = C.get("color")
    printColor(Color(col[1], col[2], col[3]), "[" .. name .. "] ", Color(255, 255, 255), tostring(d.text))
end)

-- Per-frame transform of holos + trail sampling.
S.task("sprite_render", 0, function(dt, now)
    if not C.get("enabled") then
        if core and core:isValid() then core:setPos(Vector(0, 0, -30000)) end
        return
    end
    buildHolos()

    -- Extrapolate + smooth toward the network position.
    local predicted = netPos + netVel * math.min(0.2, now - netAt)
    drawPos = drawPos + (predicted - drawPos) * math.min(1, (dt > 0 and dt or 0.015) * 12)

    local col  = C.get("color")
    local col2 = C.get("color2")
    local size = C.get("size")
    local pulse = 1 + mathSin(now * C.get("pulse_speed")) * 0.15

    if core and core:isValid() then
        core:setPos(drawPos)
        core:setScale(Vector(size / 12 * pulse))
        core:setColor(Color(col[1], col[2], col[3], 255))
    end

    local ringCount = C.get("ring_count")
    for i = 1, #rings do
        local ring = rings[i]
        if ring and ring:isValid() then
            if i <= ringCount then
                local a = now * (1.2 + i * 0.5)
                ring:setPos(drawPos)
                ring:setAngles(Angle(mathSin(a) * 60, (a * 57.3) % 360, mathCos(a * 0.7) * 60))
                ring:setScale(Vector(size / 10 * (1 + i * 0.45)))
                ring:setColor(Color(col2[1], col2[2], col2[3], 160))
            else
                ring:setPos(Vector(0, 0, -30000))
            end
        end
    end

    -- Trail sample (store into ring buffer at ~30 Hz).
    if C.get("trail") then
        trailHead = (trailHead % TRAIL_MAX) + 1
        trail[trailHead] = { p = drawPos:clone(), t = now }
    end
end, true)

-- Trail + glow rendered in 3D.
hook.add("postdrawtranslucentrenderables", "sc_trail", function(_, sky)
    if sky or not C.get("enabled") then return end
    local fxq = C.get("fx_quality")
    if fxq == "low" then return end

    local col = C.get("color")
    local glow = C.get("glow_intensity")
    local now = timerCurtime()

    -- Soft glow sprite at the core.
    render.setMaterial()
    render.setColor(Color(col[1], col[2], col[3], 40 * glow))

    -- Trail beams.
    if C.get("trail") then
        local len = math.min(C.get("trail_length"), TRAIL_MAX)
        local prev
        for i = 0, len - 1 do
            local idx = trailHead - i
            if idx < 1 then idx = idx + TRAIL_MAX end
            local node = trail[idx]
            if node and now - node.t < 1.5 then
                if prev then
                    local alpha = (1 - i / len) * 180
                    render.setColor(Color(col[1], col[2], col[3], alpha))
                    render.draw3DLine(prev.p, node.p)
                end
                prev = node
            end
        end
    end
end)

-- Dynamic light (medium+ quality).
S.task("sprite_light", 0, function(_, now)
    if not C.get("enabled") or not C.get("light") then return end
    if C.get("fx_quality") == "low" then return end
    if not light or not light.create then return end
    local col = C.get("color")
    local ok, l = pcall(light.create, drawPos, C.get("light_radius"),
        C.get("glow_intensity"), Color(col[1], col[2], col[3]))
    if ok and l then l:draw() end
end, false)

return Sp
