-- SAMAS client: one HUD panel, line A->B, the OBB boxes of A/B entities, samas_copy.
local V = { lines = {}, group = {} }
SAMAS.view = V

local MAX_DIST2 = 3000 * 3000
local COL_A, COL_B = Color(255, 200, 60), Color(80, 200, 255)
local COL_LINE, COL_BOX, COL_GROUP = Color(255, 255, 255), Color(120, 255, 120), Color(120, 160, 255)

net.Receive("samas_view", function()
	local t = net.ReadTable()
	V.A, V.B = t.A, t.B
	V.lines = t.lines or {}
	V.group = t.group or {}
end)

local function resolve(p)
	if not p then return nil end
	if p.ent ~= nil then
		if not IsValid(p.ent) then return nil end
		return p.ent:LocalToWorld(p.lp)
	end
	return p.lp
end

local function toolHeld()
	local ply = LocalPlayer()
	if not IsValid(ply) then return false end
	local w = ply:GetActiveWeapon()
	return IsValid(w) and w:GetClass() == "gmod_tool" and GetConVarString("gmod_toolmode") == "samas"
end

hook.Add("HUDPaint", "samas_hud", function()
	if not toolHeld() or #V.lines == 0 then return end
	local x, y, lh = 20, ScrH() * 0.3, 15
	local w = 0
	surface.SetFont("BudgetLabel")
	for _, l in ipairs(V.lines) do local tw = surface.GetTextSize(l) if tw > w then w = tw end end
	draw.RoundedBox(4, x - 8, y - 6, w + 16, #V.lines * lh + 12, Color(0, 0, 0, 180))
	for i, l in ipairs(V.lines) do
		draw.SimpleText(l, "BudgetLabel", x, y + (i - 1) * lh, color_white)
	end
end)

local function drawBox(ent, col)
	if not IsValid(ent) then return 0 end
	if ent:GetPos():DistToSqr(EyePos()) > MAX_DIST2 then return 0 end
	render.DrawWireframeBox(ent:GetPos(), ent:GetAngles(), ent:OBBMins(), ent:OBBMaxs(), col, false)
	return 12
end

local function drawCross(p, col)
	local s = 4
	render.DrawLine(p - Vector(s, 0, 0), p + Vector(s, 0, 0), col, false)
	render.DrawLine(p - Vector(0, s, 0), p + Vector(0, s, 0), col, false)
	render.DrawLine(p - Vector(0, 0, s), p + Vector(0, 0, s), col, false)
end

hook.Add("PostDrawTranslucentRenderables", "samas_overlay", function(depth, sky)
	if sky or not toolHeld() then return end
	local pa, pb = resolve(V.A), resolve(V.B)
	local eye = EyePos()
	if pa and pa:DistToSqr(eye) <= MAX_DIST2 then drawCross(pa, COL_A) end
	if pb and pb:DistToSqr(eye) <= MAX_DIST2 then drawCross(pb, COL_B) end
	if pa and pb then render.DrawLine(pa, pb, COL_LINE, false) end
	local ea, eb = V.A and V.A.ent, V.B and V.B.ent
	local lines = 7 + drawBox(ea, COL_BOX)
	if eb ~= ea then lines = lines + drawBox(eb, COL_BOX) end
	-- group boxes, capped at 200 lines per frame
	for _, e in ipairs(V.group) do
		if lines + 12 > 200 then break end
		if e ~= ea and e ~= eb then lines = lines + drawBox(e, COL_GROUP) end
	end
end)

concommand.Add("samas_copy", function()
	if #V.lines == 0 then print("[samas] copy: nothing to copy") return end
	local s = table.concat(V.lines, " | ")
	SetClipboardText(s)
	print("[samas] copied: " .. s)
end)
