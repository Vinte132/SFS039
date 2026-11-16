-- SAMAS toolgun: left = point A / B, right = add / remove entity to the export group, reload = clear.
TOOL.Category = "Construction"
TOOL.Name = "#tool.samas.name"
TOOL.AddToMenu = game.SinglePlayer()

TOOL.Information = {
	{ name = "left" },
	{ name = "right" },
	{ name = "reload" },
}

if CLIENT then
	language.Add("tool.samas.name", "SAMAS Measure")
	language.Add("tool.samas.desc", "Measure points, ground offset and gaps; export model and layout data")
	language.Add("tool.samas.left", "Set point A, then B")
	language.Add("tool.samas.right", "Add / remove entity to the export group")
	language.Add("tool.samas.reload", "Clear points and group")
end

function TOOL:LeftClick(tr)
	if CLIENT then return true end
	if not (SAMAS and SAMAS.pick) or not tr.Hit then return false end
	SAMAS.pick(tr)
	return true
end

function TOOL:RightClick(tr)
	if CLIENT then return true end
	if not (SAMAS and SAMAS.toggle) then return false end
	return SAMAS.toggle(tr.Entity)
end

function TOOL:Reload()
	if CLIENT then return true end
	if not (SAMAS and SAMAS.clear) then return false end
	SAMAS.clear()
	return true
end

function TOOL.BuildCPanel(panel)
	panel:Help("#tool.samas.desc")
	panel:Button("Export models", "samas_export_models")
	panel:Button("Export layout", "samas_export_layout")
end
