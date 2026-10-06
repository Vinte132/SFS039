--@name sc/client/fx
--@client

--[[
    FX ─ receives combat/interaction events from the server and renders
    effects + sounds locally. All effects respect `fx_quality`.
]]

local R = SC.R
local C = R.use("core/config")
local N = R.use("core/netmsg")

local FX = {}

local function quality()
    return C.get("fx_quality")
end

local function playSound(path, pos, level, pitch)
    local ok = pcall(function()
        local e = chip()
        if e and e:isValid() then
            e:emitSound(path, level or 90, pitch or 100)
        end
    end)
    return ok
end

N.receive("fx_explosion", function(d)
    local pos = Vector(d.x, d.y, d.z)

    pcall(function()
        local ef = effect.create()
        ef:setOrigin(pos)
        ef:setScale(math.clamp((d.r or 180) / 180, 0.5, 3))
        ef:setMagnitude(1)
        ef:play(d.effect or "Explosion")
    end)

    if d.sound then
        playSound("ambient/explosions/explode_" .. math.random(1, 4) .. ".wav")
    end
end)

N.receive("fx_crush", function(d)
    if quality() == "low" then return end
    pcall(function()
        local ef = effect.create()
        ef:setOrigin(Vector(d.x, d.y, d.z))
        ef:setScale(1)
        ef:play("ThumperDust")
    end)
    playSound("physics/metal/metal_barrel_impact_hard" .. math.random(1, 3) .. ".wav", nil, 80)
end)

N.receive("fx_pet", function()
    playSound("garrysmod/balloon_pop_cute.wav", nil, 70, 130)
end)

N.receive("fx_greet", function()
    if quality() == "high" then
        playSound("buttons/bell1.wav", nil, 60, 140)
    end
end)

return FX
