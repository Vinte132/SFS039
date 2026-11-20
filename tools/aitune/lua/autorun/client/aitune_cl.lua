-- aitune (client): orbit camera around a target entity for AI screenshots. Off unless the server turns it on.
local cam -- { ent, yaw, pitch, dist, lift }

net.Receive("aitune_cam", function()
    if not net.ReadBool() then cam = nil return end
    cam = { ent = net.ReadEntity(), yaw = net.ReadFloat(), pitch = net.ReadFloat(), dist = net.ReadFloat(), lift = net.ReadFloat() }
end)

hook.Add("CalcView", "aitune_cam", function(ply, origin, angles, fov)
    if not cam then return end
    if not IsValid(cam.ent) then cam = nil return end
    local base = cam.ent:GetPos() + Vector(0, 0, cam.lift)
    local face = cam.ent:GetAngles().y
    if cam.ent:IsVehicle() then face = face - 90 end -- seat model angles are rotated 90° from the mech front (measured in game)
    local dir = Angle(cam.pitch, face + 180 + cam.yaw, 0):Forward()
    local pos = base - dir * cam.dist
    return { origin = pos, angles = dir:Angle(), fov = fov, drawviewer = true }
end)

hook.Add("HUDShouldDraw", "aitune_cam", function() if cam then return false end end)
hook.Add("PreDrawViewModel", "aitune_cam", function() if cam then return true end end)
