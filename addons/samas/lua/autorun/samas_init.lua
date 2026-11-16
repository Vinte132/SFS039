-- SAMAS: Spatial Measurement & Alignment (singleplayer only)
if not game.SinglePlayer() then
	print("[samas] singleplayer only: addon disabled")
	return
end

SAMAS = SAMAS or {}

if SERVER then
	AddCSLuaFile("samas/math.lua")
	AddCSLuaFile("samas/cl.lua")
	include("samas/math.lua")
	include("samas/sv.lua")
else
	include("samas/math.lua")
	include("samas/cl.lua")
end
