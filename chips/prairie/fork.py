#!/usr/bin/env python3
# Builds amber_prairie.txt: Data Cathedral v8.7 minus the arcade, plus land_module.lua.
import re, sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "..", "cathedral", "cathedral.txt")).read()
land = open(os.path.join(HERE, "land_module.lua")).read()
s = src

def rep(a, b, n=1):
    global s
    c = s.count(a)
    assert c == n, (a[:70], c)
    s = s.replace(a, b)

def cut(start_marker, end_marker, new, include_end=True):
    """replace from the line holding start_marker through the line holding end_marker"""
    global s
    i = s.index(start_marker)
    i = s.rfind("\n", 0, i) + 1
    j = s.index(end_marker, i)
    j = s.index("\n", j) + 1 if include_end else s.rfind("\n", 0, j) + 1
    s = s[:i] + new + s[j:]

# ---- header -------------------------------------------------------------------
i = s.index("--[[")
j = s.index("]]", i) + 2
s = s[:i] + '''--[[
    AMBER PRAIRIE: an endless amber grass plain under a deep blue sky, cauliflower cloud
    banks on the horizon, a day crescent moon, dark bush clumps and a dirt path that
    winds off toward a long low hill. Built on Data Cathedral v8.7 (its sky, sharp
    stars, painted clouds, pocket world, door, visitors, skybox mode and control deck);
    the arcade is replaced by generated land.

    HOW IT IS DRAWN
      * land: terrain meshes generated once, lit and hazed into vertex colours; flat
        inside basinR (where you walk: the floor plates are flat), rolling beyond it
      * grass: one disc drawn up to 12 times as alpha-tested shells (tapering blades),
        the path carved out of it; long sideways streaks in the ground texture beyond
      * bushes: painted on crossed cards with soft contact shadows
      * everything else is the cathedral's sky and cloud pipeline, unchanged

    Owner: [END] opens the control deck. P places the door. Right-click resets a control.
    Guests: press E on the door to come in, type !leave to go back.
]]''' + s[j:]
rep("--@name Data Cathedral - Arcade under v8.7 (sharp stars)", "--@name Amber Prairie v1")

# ---- defaults: the prairie look over the cathedral base --------------------------
rep("""local CFG = {}
for k, v in pairs(DEFAULTS) do CFG[k] = v end""", """-- AMBER PRAIRIE defaults over the cathedral base (unused arcade keys stay, switched off)
for k, v in pairs({
    palette = 10, sunYaw = 125, sunPitch = 38, godRays = 0, sunGlow = true, moonPhase = 0.2,
    hero = true, heroDist = 22000, heroSize = 2600, bankCount = 18, bankSize = 1500, bankAlt = -150,
    bankNear = 0.9, bankFar = 1.9, windSpeed = 8, haze = 0.3, hazeDist = 30000,
    arcade = false, roof = false, racks = false, treeMode = false, reflect = false, gloss = 0, fresnel = false,
    gpuShadows = false, shafts = 0, motes = false, haloGlow = 0, pierCollide = false, floor2 = false,
    mist = false, hideProps = true,
    -- the land
    basinR     = 6000,    -- flat walkable ground around the chip (u)
    hillDist   = 15000,   -- the long rise ahead: distance along the avenue
    hillH      = 900,     -- its height
    hillW      = 7000,    -- its width
    rollH      = 700,     -- rolling ground beyond the basin
    landSeed   = 3,
    landR      = 80000,   -- how far the land reaches
    landHaze   = 26000,   -- distance haze on the land
    grassTone  = 0.85,    -- 0 green .. 1 amber
    groundTile = 420,     -- one repeat of the ground streak texture (u)
    -- grass
    grassLayers = 10,     -- shell layers (0 = no grass blades, only the ground texture)
    grassH     = 38,      -- blade height (u; your eyes are at 64)
    grassR     = 2200,    -- blades reach this far around the chip
    bladeTile  = 200,     -- one repeat of the blade pattern (u)
    grassSway  = 1.0,
    pathOn     = true,
    pathW      = 34,
    pathCurve  = 1.0,
    bushes     = 22,      -- bush clusters
    bushSize   = 1.2,
    -- the day crescent
    dayMoon    = true,
    moonYaw    = -28,     -- vs the avenue (+ = left)
    moonPitch  = 26,
    moonSize   = 3.2,     -- degrees
}) do DEFAULTS[k] = v end

local CFG = {}
for k, v in pairs(DEFAULTS) do CFG[k] = v end""")

# ---- presets ----------------------------------------------------------------------
cut("PRESETS = {", "PRESETS.keep = {", '''PRESETS = {
    { name = "Amber Prairie", values = {} },
    { name = "Green Meadow", values = {
        palette = 1, grassTone = 0.12, sunPitch = 55, bankCount = 14, dayMoon = false, landHaze = 32000,
    } },
    { name = "Golden Dusk", values = {
        palette = 2, sunYaw = -150, sunPitch = 9, godRays = 1.2, grassTone = 0.95, moonPhase = 0.1,
        moonYaw = 40, moonPitch = 22, landHaze = 20000,
    } },
    { name = "Night Prairie", values = {
        palette = 7, sharpStars = 3500, grassTone = 0.7, dayMoon = false, moonPhase = 0.5,
        mist = true, mistHeight = 30, mistDensity = 0.35,
    } },
}
''', include_end=False)

# ---- files, names --------------------------------------------------------------------
rep('local SAVE_FILE = "data_cathedral.json"', 'local SAVE_FILE = "amber_prairie.json"')
rep('local MY = { file = "data_cathedral_presets.json"', 'local MY = { file = "amber_prairie_presets.json"')
s = s.replace("[data cathedral]", "[amber prairie]")
rep('text(x + 16, y + 20, "data cathedral", fonts.title', 'text(x + 16, y + 20, "amber prairie", fonts.title')
rep('"Data Cathedral: load one star texture (GitHub) for a high-detail night sky.',
    '"Amber Prairie: load one star texture (GitHub) for a high-detail night sky.')

# ---- blend mode for the blade texture (alpha kept with MAX) -------------------------
rep("""    elseif mode == "addc" then""", """    elseif mode == "maxa" then  -- colour over, alpha = max (shell blade heights)
        render.overrideBlend(true, BLEND.SRC_ALPHA, BLEND.ONE_MINUS_SRC_ALPHA, BLENDFUNC.ADD, BLEND.ONE, BLEND.ONE, BLENDFUNC.MAX)
    elseif mode == "addc" then""")

# ---- profiler labels ----------------------------------------------------------------
rep('local PROF = { order = { "think", "jobs", "capture", "build", "sky", "arcade", "mirror", "mist", "draw", "fx", "hud" }, v = {} }',
    'local PROF = { order = { "think", "jobs", "capture", "build", "sky", "land", "mist", "draw", "fx", "hud" }, v = {} }')

# ---- day crescent: orientation in computeSun, draw in skyPass ------------------------
rep("""    BODY.rx, BODY.ry, BODY.ux, BODY.uy, BODY.uz = rx, ry, ux, uy, uz
end""", """    BODY.rx, BODY.ry, BODY.ux, BODY.uy, BODY.uz = rx, ry, ux, uy, uz
    -- prairie: the day moon. Its texture's lit side (+x) is turned toward the sun.
    local my, mp = (CFG.sceneYaw + CFG.moonYaw) * mpi / 180, CFG.moonPitch * mpi / 180
    local mx, myy, mz = mcos(mp) * mcos(my), mcos(mp) * msin(my), msin(mp)
    local sd = SUN.x * mx + SUN.y * myy + SUN.z * mz
    local px, py, pz = SUN.x - sd * mx, SUN.y - sd * myy, SUN.z - sd * mz
    local pl = msqrt(px * px + py * py + pz * pz)
    if pl < 1e-3 then px, py, pz, pl = myy, -mx, 0, msqrt(mx * mx + myy * myy) + 1e-6 end
    px, py, pz = px / pl, py / pl, pz / pl
    local qx, qy, qz = myy * pz - mz * py, mz * px - mx * pz, mx * py - myy * px   -- d x p: texture down
    local MM = Matrix()
    local mc = { { px, py, pz }, { qx, qy, qz }, { mx, myy, mz }, { mx * 85, myy * 85, mz * 85 } }
    for c = 1, 4 do for r = 1, 3 do MM:setField(r, c, mc[c][r]) end end
    BODY.MOON, BODY.mdx, BODY.mdy, BODY.mdz = MM, mx, myy, mz
end""")
rep("""    render.depthRange(0, 1)
    profAdd("sky", cpuUsed() - c0)
end""", """    -- prairie: the day crescent, additive (its dark limb vanishes into the blue)
    if CFG.dayMoon and not PAL.moon and BODY.ready and BODY.mat and BODY.MOON and BODY.mdz > -0.05 then
        tv.x, tv.y, tv.z = eye.x + BODY.mdx * 85, eye.y + BODY.mdy * 85, eye.z + BODY.mdz * 85
        BODY.MOON:setTranslation(tv)
        local ms = 2 * 85 * math.tan(mclamp(CFG.moonSize, 0.5, 15) * 0.5 * mpi / 180)
        render.setMaterial(BODY.mat)
        render.pushMatrix(BODY.MOON, true)
        render.overrideBlend(true, BLEND.SRC_ALPHA, BLEND.ONE, BLENDFUNC.ADD, BLEND.ZERO, BLEND.ONE, BLENDFUNC.ADD)
        render.setRGBA(236, 241, 255, 235)
        render.drawTexturedRectUV(-ms * 0.5, -ms * 0.5, ms, ms, 0.501, 0.001, 0.999, 0.499)
        render.overrideBlend(false)
        render.popMatrix()
    end
    render.depthRange(0, 1)
    profAdd("sky", cpuUsed() - c0)
end""")

# ---- the arcade block -> the land block ------------------------------------------------
i = s.index("-- 3j. THE ARCADE.")
i = s.rfind("\n-- ------", 0, i) + 1
j = s.index("end  -- arcade scope")
j = s.index("\n", j) + 1
s = s[:i] + land + s[j:]

# ---- pocket world wiring ---------------------------------------------------------------
rep("    if ARCADE then ARCADE.draw(not O.main) end", "    if LAND then LAND.draw(not O.main) end")
rep("""    if O.main and ARCADE then ARCADE.drawMirror() end
    if ARCADE and ARCADE.drawFloor2 then ARCADE.drawFloor2() end   -- v8.5: under the glossy floor
    if ARCADE then ARCADE.drawFloor() end
""", "")
rep("        if ARCADE and ARCADE.applyFog then ARCADE.applyFog() end", "        if LAND and LAND.applyFog then LAND.applyFog() end")
rep("    local built = ARCADE and ARCADE.ready and ARCADE.texReady and O.shell and BAKE.sky and DOME.mesh and BAKE.puffs",
    "    local built = LAND and LAND.ready and O.shell and BAKE.sky and DOME.mesh and BAKE.puffs")
rep("""    local status = string.format(pal.name .. "  |  %d/%d clouds  |  %d impostors  |  arcade %dk tris + floor %dk  |  cpu %.0f us",
        FRAME.clouds, FIELD.count, FRAME.imps, mfloor((ARCADE.tris or 0) / 1000), mfloor((ARCADE.floorTris or 0) / 1000), cpuAverage() * 1e6)""",
"""    local status = string.format(pal.name .. "  |  %d/%d clouds  |  %d impostors  |  land %dk tris  |  cpu %.0f us",
        FRAME.clouds, FIELD.count, FRAME.imps, mfloor(((LAND and LAND.tris) or 0) / 1000), cpuAverage() * 1e6)""")

# ---- drop the !floor2 chat command ---------------------------------------------------------
cut("-- v8.5: !floor2 <material path> | on | off", "-- v8.3 visitors inside", "", include_end=False)

# ---- my presets: name the look ------------------------------------------------------------
rep("""    local kind = CFG.treeMode and (CFG.tree and "tree" or "cloud") or (not CFG.arcade and "open" or (CFG.roof and "arcade" or "colonnade"))""",
    """    local kind = CFG.grassTone > 0.5 and "amber" or "green\"""")

# ---- the deck's tabs -------------------------------------------------------------------------
cut("local TABS = {", "-- v8.2: row heights", '''local function grassOn() return CFG.grassLayers >= 1 end
local function pathOn() return CFG.pathOn end
local TABS = {
    { name = "Presets", items = {
        preset(1, "amber grass, deep blue sky, cloud banks, a day moon (all defaults)"),
        preset(2, "green meadow under a clear day sky"),
        preset(3, "low golden sun behind the hill, long light"),
        preset(4, "the prairie at night under the galaxy, a little mist"),
        { kind = "slots" },
        T("hideProps", "Hide ALL map props, any distance (players stay visible)"),
        S("propCull", "Hide map props beyond (0 = show everything)", 0, 20000, 100, "%.0f u", function() return not CFG.hideProps end),
    } },
    { name = "Sky", items = {
        { kind = "palettes" },
        T("sunGlow", "Sun / moon"),
        S("godRays", "God rays", 0, 3, 0.05, "%.2f"),
        S("bodySize", "Sun / night moon size", 1, 12, 0.25, "%.2f deg"),
        T("dayMoon", "Day moon (crescent in the daytime sky)"),
        S("moonYaw", "Day moon direction (vs the avenue)", -180, 180, 1, "%+.0f deg", function() return CFG.dayMoon end),
        S("moonPitch", "Day moon height", 3, 85, 1, "%.0f deg", function() return CFG.dayMoon end),
        S("moonSize", "Day moon size", 0.5, 12, 0.1, "%.1f deg", function() return CFG.dayMoon end),
        S("moonPhase", "Moon phase (0 new, 0.5 full)", 0, 1, 0.01, "%.2f"),
        S("stars", "Star brightness (Night, Dusk, Golden)", 0, 2, 0.05, "%.2f"),
        S("horizon", "Horizon height", 0.4, 0.6, 0.005, "%.3f"),
        S("cirrus", "Cirrus streaks", 0, 2, 0.05, "%.2f"),
        S("dayStars", "Daytime stars", 0, 1, 0.05, "%.2f"),
        S("galaxyYaw", "Galaxy direction (HD stars)", 0, 359, 1, "%.0f deg"),
        S("galaxyGlow", "Galaxy photo brightness", 0, 2, 0.05, "%.2f"),
        S("sharpStars", "Sharp stars (0 = off)", 0, 6000, 100, "%.0f"),
        S("starSize", "Sharp star size", 0.3, 4, 0.05, "%.2fx", function() return CFG.sharpStars >= 1 end),
    } },
    { name = "Light", items = {
        T("mapSun", "Follow the map's sun (env_sun)"),
        S("sunYaw", "Sun direction (vs the avenue, + = left)", -180, 180, 1, "%+.0f deg", manualSun),
        S("sunPitch", "Sun height", 5, 85, 1, "%.0f deg", manualSun),
        S("absorb", "Cloud density (darker undersides)", 0.2, 2, 0.05, "%.2f"),
        S("silver", "Silver lining", 0, 2.5, 0.1, "%.1f"),
        S("haze", "Distance haze (clouds)", 0, 1, 0.05, "%.2f"),
        S("hazeDist", "Haze distance (clouds)", 4000, 80000, 1000, "%.0f u"),
    } },
    { name = "Clouds", items = {
        { kind = "button", label = "New sky (reseed every cloud)", action = function() CFG.seed = mfloor(mrand(1, 99999)); pushConfig() end },
        T("paintedClouds", "Painted cauliflower clouds (off = soft v3 puffs)"),
        S("coverage", "Overhead coverage (0 = none, like the painting)", 0, 1, 0.01, "%.2f"),
        S("size", "Cloud size", 300, 4000, 50, "%.0f u", fieldOn),
        S("altitude", "Altitude above the floor", 300, 12000, 50, "%.0f u", fieldOn),
        S("altJitter", "Altitude spread", 0, 3000, 50, "%.0f u", fieldOn),
        S("fieldR", "Field size", 2000, 24000, 250, "%.0f u", fieldOn),
        S("towerFrac", "Towering cumulus share", 0, 0.7, 0.05, "%.2f", fieldOn),
        S("rowFrac", "Cloud street share", 0, 0.7, 0.05, "%.2f", fieldOn),
    } },
    { name = "Horizon", items = {
        T("hero", "The towering cloud ahead"),
        S("heroDist", "Hero distance", 2000, 40000, 250, "%.0f u", heroOn),
        S("heroSize", "Hero size", 800, 8000, 50, "%.0f u", heroOn),
        S("bankCount", "Clouds around the horizon", 0, 30, 1, "%.0f"),
        S("bankSize", "Their size", 400, 4000, 50, "%.0f u"),
        S("bankAlt", "Their base height", -1000, 4000, 25, "%+.0f u"),
        S("bankNear", "Near edge (x hero distance)", 0.5, 2, 0.05, "%.2fx"),
        S("bankFar", "Far edge", 0.8, 3, 0.05, "%.2fx"),
    } },
    { name = "Motion", items = {
        S("windSpeed", "Wind speed", 0, 400, 5, "%.0f u/s"),
        S("windYaw", "Wind direction (clouds overhead, grass sway)", 0, 359, 1, "%.0f deg"),
        S("grassSway", "Grass sway", 0, 4, 0.1, "%.1fx", grassOn),
        S("billow", "Billowing", 0, 3, 0.1, "%.1fx"),
        S("lifeMin", "Shortest cloud life", 1, 30, 0.5, "%.1f min"),
        S("lifeMax", "Longest cloud life", 1, 60, 0.5, "%.1f min"),
    } },
    { name = "Land", items = {
        { kind = "button", label = "Face the avenue where I'm looking", action = function()
            local ok, a = pcall(function() return ME:getEyeAngles() end)
            if ok and a then CFG.sceneYaw = mfloor((a.y % 360) + 0.5) % 360; pushConfig() end
        end },
        { kind = "button", label = "New land (reseed hills, patches and bushes)", action = function() CFG.landSeed = mfloor(mrand(1, 999)); pushConfig() end },
        S("sceneYaw", "Avenue direction (hill, path and hero cloud)", 0, 359, 1, "%.0f deg"),
        S("grassTone", "Grass colour (0 green, 1 amber)", 0, 1, 0.01, "%.2f"),
        S("basinR", "Flat walkable ground around the chip", 1000, 20000, 250, "%.0f u"),
        S("hillDist", "The hill: distance ahead", 4000, 40000, 250, "%.0f u"),
        S("hillH", "The hill: height", 0, 4000, 25, "%.0f u"),
        S("hillW", "The hill: width", 1500, 20000, 250, "%.0f u"),
        S("rollH", "Rolling ground beyond", 0, 3000, 25, "%.0f u"),
        S("landHaze", "Distance haze on the land", 4000, 80000, 1000, "%.0f u"),
        S("landR", "Land reach", 20000, 150000, 5000, "%.0f u"),
        S("groundTile", "Ground texture size", 60, 2000, 10, "%.0f u"),
    } },
    { name = "Grass", items = {
        S("grassLayers", "Grass blade layers (0 = none)", 0, 12, 1, "%.0f"),
        S("grassH", "Blade height", 4, 120, 1, "%.0f u", grassOn),
        S("grassR", "Blades reach", 400, 6000, 100, "%.0f u", grassOn),
        S("bladeTile", "Blade pattern size", 40, 800, 10, "%.0f u", grassOn),
        T("pathOn", "Dirt path toward the hill"),
        S("pathW", "Path width", 16, 200, 2, "%.0f u", pathOn),
        S("pathCurve", "Path curves", 0, 3, 0.05, "%.2fx", pathOn),
        S("bushes", "Bush clusters", 0, 60, 1, "%.0f"),
        S("bushSize", "Bush size", 0.3, 3, 0.05, "%.2fx", function() return CFG.bushes >= 1 end),
    } },
    { name = "Mist", items = {
        T("mist", "Ground mist"),
        S("mistHeight", "Mist height above the floor", 8, 400, 2, "%.0f u", function() return CFG.mist end),
        S("mistDensity", "Mist density", 0, 1, 0.02, "%.2f", function() return CFG.mist end),
        S("mistLayers", "Mist layers", 1, 10, 1, "%.0f", function() return CFG.mist end),
        S("mistScale", "Mist pattern size", 300, 6000, 50, "%.0f u", function() return CFG.mist end),
        S("mistSpeed", "Mist drift (along the wind direction)", 0, 200, 2, "%.0f u/s", function() return CFG.mist end),
        S("mistRise", "Mist breathing", 0, 1, 0.05, "%.2f", function() return CFG.mist end),
    } },
    { name = "Door", items = {
        { kind = "button", label = "Place the door where I'm aiming (or press P)", action = placeDoorAtAim },
        { kind = "button", label = "Remove the door", action = function() CFG.doorSet = false; pushConfig() end,
          show = function() return CFG.doorSet end },
        { kind = "visitors" },
        T("mapBounds", "The world fills the whole map (its walls are the edges)"),
        S("orbRadius", "World reach from the chip", 1500, 30000, 250, "%.0f u", function() return not CFG.mapBounds end),
        S("floorDrop", "Floor below the chip when floating", 0, 600, 5, "%.0f u"),
        T("orbFloor", "Solid floor that follows the players (when floating)"),
        S("floorPlates", "Floor plates in the pool (9 per player)", 9, 60, 1, "%.0f", function() return CFG.orbFloor end),
        T("orbNoFog", "No map fog inside"),
        T("ownerHud", "Connect my HUD automatically"),
        T("hideOwner", "Skybox mode: hide my player from players outside the world"),
    } },
    { name = "Quality", items = {
        S("cpuTarget", "CPU target (average)", 200, 3000, 50, "%.0f us"),
        S("cloudDetail", "Puffs per cloud", 0.6, 3, 0.1, "%.1fx"),
        S("detailPx", "Detail: merge puff groups smaller than (px)", 4, 80, 1, "%.0f px"),
        S("quality", "Max live puffs", 150, 2000, 25, "%.0f"),
        S("farDist", "Far projection distance", 4000, 30000, 500, "%.0f u"),
        T("impSharp", "Sharper impostors (27 tiles instead of 48)"),
        T("occlusion", "Skip hidden puffs when redrawing impostors"),
        T("noFog", "Sky, clouds and land ignore map fog"),
        { kind = "profile" },
    } },
    { name = "Tuning", items = {
        T("impostors", "Cached cloud impostors (big CPU saver)"),
        T("batch", "SSB: batch impostors into static meshes"),
        T("stampBrush", "GPU stamp brushes: ~20x lighter texture bakes, richer clouds"),
        S("errPx", "SSB: redraw impostors past this error", 0.5, 6, 0.1, "%.1f px"),
        S("batchHz", "SSB: mesh rebuilds per second", 0.5, 10, 0.5, "%.1f /s"),
    } },
}

''', include_end=False)

out = os.path.join(HERE, "amber_prairie.txt")
open(out, "w").write(s)
print("wrote", out, len(s.splitlines()), "lines", len(s), "bytes")
