# Stage 3 scenarios: camera (spectate, freecam, deploy map) and travel (teleport back, waypoints, drop pod).
# exec'd by gen.py after gen2.py: helpers click/keys/scen/OPEN/R/W2/FS/CHIP_FS/tab_ev/flags/lua/w2 are in scope.
CLEAN = {"players": 3, "chip_pos": [300, 150, 40], "player_specs": W2["player_specs"]}
LOGHAS = "string.find(table.concat(CG.UM2X.log, '|'), '%s', 1, true) ~= nil"
CAMA = "CG.UM2X.cam."


def cl(**extra):
    d = dict(CLEAN)
    d.update(extra)
    return d


def key(t, k, dur=None):
    e = {"t": round(t, 3), "key": k}
    if dur:
        e["dur"] = dur
    return e


def cur(t, x, y):
    return {"t": round(t, 3), "cursor": [x, y], "surface": "hud"}


def mouse(t, dx, dy):
    return {"t": round(t, 3), "mouse": [dx, dy]}


def run(t, act):
    return lua(t, "UM2X.run('%s') return 1" % act)


def mapat(t=0.6):
    return [run(t, "cam_maphere")]


def mclick(ev, t, name):
    click(ev, t, R["map"], name)


def spec_ui(row="pl_row_2", t=1.0):
    """Players tab: select a row, click Spectate"""
    ev = tab_ev("players", t)
    click(ev, t + 1.0, R["players"], row)
    click(ev, t + 1.5, R["players"], "pl_spec")
    return ev


POD_DEPLOY = mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1"), key(2.3, "SPACE")]   # map on the owner, marker on open floor, deploy
BOX_ROOF = {"world": {"floor": 0, "boxes": [{"min": [-3000, -3000, 300], "max": [3000, 3000, 320]}]}}
VOID = {"world": {"floor": False}}
SKY = [{"class": "sky_camera", "pos": [5000, 5000, 300], "frozen": True}]

# ---------------------------------------------------------------- Spectate (orbit / freecam / map of a target)
scen("players_spec", spec_ui(), [CAMA + "mode == 'orbit'", CAMA + "tgt == CG.UM2X.pl.sel", "CG.UM2X.open == false", "CG.UM2X.cursor == false",
     "CG.UM2X.lock.on == true", "G.UM2X.pvsN >= 3", CAMA + "streamN >= 2", "G.UM2X.view.target ~= nil", CAMA + "hooked == true"], 4.5, **w2())
ev = spec_ui() + [key(3.2, "X")]
scen("spec_stop", ev, [CAMA + "mode == nil", CAMA + "tgt == nil", "G.UM2X.view.target == nil", "G.UM2X.view.on == false",
     "CG.UM2X.lock.on == false", "CG.UM2X.cursor == false", CAMA + "hooked == false"], 4.2, **w2())
ev = spec_ui() + [mouse(3.0, 100, -200)]
scen("spec_orbit_mouse", ev, [CAMA + "yaw < 175.5", CAMA + "pitch < -25"], 3.6, **w2())
ev = spec_ui() + [{"t": 3.0, "wheel": 1}, {"t": 3.1, "wheel": 1}, {"t": 3.2, "wheel": 1}]
scen("spec_orbit_wheel", ev, [CAMA + "dist < 160", CAMA + "dist > 140"], 3.8, **w2())
ev = spec_ui() + [key(3.0, "W", 0.6)]
scen("spec_orbit_keys", ev, [CAMA + "dist < 120", CAMA + "dist >= 50"], 4.0, **w2())
ev = spec_ui() + [{"t": 3.0, "leave": True, "player": 3}]
scen("spec_target_leaves", ev, [CAMA + "mode == nil", "CG.UM2X.lock.on == false", LOGHAS % "target left", "G.UM2X.view.target == nil"], 4.5, **w2())
ev = spec_ui() + [key(3.0, "INSERT"), mouse(3.3, 200, 0), key(3.6, "INSERT")]
scen("spec_menu_pause", ev, [CAMA + "yaw == 180", CAMA + "mode == 'orbit'", "CG.UM2X.open == false", "CG.UM2X.cursor == false", "CG.UM2X.lock.on == true"], 4.2, **w2())
ev = spec_ui() + [key(3.0, "INSERT"), key(3.3, "TAB"), key(3.6, "ESCAPE")]
scen("spec_lock_palette", ev, ["CG.UM2X.palette == false", "CG.UM2X.open == true", "CG.UM2X.lock.on == true", "CG.UM2X.cursor == true"], 4.2, **w2())
ev = spec_ui() + [key(3.0, "INSERT"), key(3.3, "TAB"), key(3.6, "ESCAPE"), key(3.9, "ESCAPE"), key(4.2, "X")]
scen("spec_lock_release", ev, ["CG.UM2X.open == false", "CG.UM2X.lock.on == false", "CG.UM2X.cursor == false", CAMA + "mode == nil"], 5, **w2())
for mode, btn in (("freecam", "cam_free"), ("map", "cam_map"), ("orbit", "cam_orbit")):
    ev = tab_ev("camera")
    click(ev, 2.0, R["camera"], "cam_row_2")
    click(ev, 2.5, R["camera"], btn)
    scen("spec_tab_" + mode, ev, [CAMA + "mode == '%s'" % mode, CAMA + "tgt == CG.UM2X.pl.sel", "CG.UM2X.open == false",
         "CG.UM2X.cursor == %s" % ("true" if mode == "map" else "false")], 4, **w2())
ev = tab_ev("camera")
click(ev, 2.5, R["camera"], "cam_orbit")
scen("spec_tab_nosel", ev, [CAMA + "mode == nil", LOGHAS % "Select another player"], 3.5, **w2())
scen("spec_pvs_holo", spec_ui() + [lua(3.5, "UM2X.holoMid = UM2X.view.holo ~= nil UM2X.holoCnt = 200 - hologram.hologramsLeft() return 1", "server")], ["G.UM2X.pvsHolo == true", "G.UM2X.holoMid == true", "G.UM2X.holoCnt == 1"], 4.5, cfg={"pvsNative": False}, **w2())
scen("spec_pvs_holo_stop", spec_ui() + [key(3.2, "X"), lua(4.0, "UM2X.holoCnt = 200 - hologram.hologramsLeft() return 1", "server")], ["G.UM2X.pvsHolo == true", "G.UM2X.view.holo == nil", "G.UM2X.holoCnt == 0"], 4.5, cfg={"pvsNative": False}, **w2())
scen("spec_pvs_native_noholo", spec_ui() + [lua(4.0, "UM2X.setMid = UM2X.view.set return 1", "server")], ["G.UM2X.pvsHolo == nil", "G.UM2X.view.holo == nil", "G.UM2X.setMid == true"], 4.5, **w2())
ev = spec_ui() + [lua(3.0, "UM2X.keep = UM2X.cam.streamN return 1")]
scen("spec_stream", ev, [CAMA + "streamN > CG.UM2X.keep", CAMA + "streamN >= 8"], 5, **w2())
scen("spec_self", [lua(0.6, "UM2X.cam.spectate(player(), 'orbit') return 1")], [CAMA + "mode == nil", "G.UM2X.view.target == nil"], 2)

# ---------------------------------------------------------------- Standalone freecam (key F), aim to spawn
FREE_DOWN = [key(0.5, "F"), mouse(0.7, 0, 800)]
scen("freecam_toggle", [key(0.5, "F"), key(2.0, "F")], [CAMA + "mode == nil", CAMA + "hooked == false", "CG.UM2X.lock.on == false",
     "CG.UM2X.cursor == false", "G.UM2X.view.on == false"], 3.2, **cl())
scen("freecam_on", [key(0.5, "F")], [CAMA + "mode == 'freecam'", CAMA + "anchorName == 'Freecam'", CAMA + "hooked == true", "CG.UM2X.lock.on == true",
     "CG.UM2X.cursor == false", "G.UM2X.pvsN >= 3", "CG.UM2X.open == false"], 2.5, **cl())
scen("freecam_fly", [key(0.5, "F"), key(0.8, "W", 1.0)], [CAMA + "fpos.x > 150", CAMA + "fpos.x < 260"], 2.5, **cl())
scen("freecam_fly_back", [key(0.5, "F"), key(0.8, "S", 1.0), key(0.8, "A", 1.0)], [CAMA + "fpos.x < -150", CAMA + "fpos.y > 150"], 2.5, **cl())
scen("freecam_fly_fast", [key(0.5, "F"), key(0.8, "LSHIFT", 1.3), key(0.9, "W", 1.0)], [CAMA + "fpos.x > 600"], 2.5, **cl())
scen("freecam_fly_slow", [key(0.5, "F"), key(0.8, "LALT", 1.3), key(0.9, "W", 1.0)], [CAMA + "fpos.x > 20", CAMA + "fpos.x < 60"], 2.5, **cl())
scen("freecam_look", [key(0.5, "F"), mouse(0.8, -200, 100)], ["math.abs(CG.UM2X.cam.fang.y - 10) < 0.5", "math.abs(CG.UM2X.cam.fang.p - 5) < 0.5"], 1.8, **cl())
scen("freecam_look_clamp", [key(0.5, "F"), mouse(0.8, 0, 100000)], [CAMA + "fang.p == 89"], 1.8, **cl())
scen("freecam_wheel_speed", [key(0.5, "F")] + [{"t": 0.8 + 0.1 * i, "wheel": 1} for i in range(4)], [CAMA + "speed > 300", CAMA + "speed < 400"], 1.8, **cl())
scen("freecam_aim_ground", FREE_DOWN, [CAMA + "aimOk == true", "math.abs(CG.UM2X.cam.aimHit.z) < 1", "CG.UM2X.cam.aimLabel:find(' u', 1, true) ~= nil"], 1.8, **cl())
scen("freecam_aim_sky", [key(0.5, "F"), mouse(0.7, 0, -800)], [CAMA + "aimOk == false", CAMA + "aimWhy == 'No ground'"], 1.8, **cl())
scen("freecam_aim_wall", [key(0.5, "F")], [CAMA + "aimOk == false", CAMA + "aimWhy == 'Too steep'"], 1.8, **w2())
scen("freecam_aim_void", FREE_DOWN, [CAMA + "aimOk == false", CAMA + "aimWhy == 'No ground'"], 1.8, **cl(**VOID))
for name, k in (("space", "SPACE"), ("lmb", "MOUSE1")):
    scen("freecam_spawn_" + name, FREE_DOWN + [key(1.5, k)], ["G.UM2X.tps == 1", "G.UM2X.tpDone == 1", "G.UM2X.pods == 0", CAMA + "mode == nil",
         "CG.UM2X.lock.on == false", "G.UM2X.view.on == false"], 3.5, **cl())
scen("freecam_spawn_rmb", [key(0.5, "F"), key(1.0, "MOUSE2")], ["G.UM2X.tps == 1", "G.UM2X.tpDone == 1", CAMA + "mode == nil"], 3, **cl())
scen("freecam_spawn_blocked", [key(0.5, "F"), mouse(0.7, 0, -800), key(1.5, "SPACE")],
     ["G.UM2X.tps == 0", CAMA + "mode == 'freecam'", LOGHAS % "No ground"], 2.5, **cl())
scen("freecam_spawn_pod", FREE_DOWN + [key(1.5, "SPACE")], ["G.UM2X.pods == 1", "G.UM2X.podLand == 1", "G.UM2X.tpDone == 1"], 8, cfg={"podFor.freecam": True}, **cl())
ev = spec_ui() + [key(3.0, "F"), key(3.6, "F")]
scen("freecam_from_orbit", ev, [CAMA + "mode == 'orbit'", CAMA + "tgt ~= nil", CAMA + "fpos == nil"], 4.2, **w2())
ev = spec_ui() + [key(3.0, "F")]
scen("freecam_detach_orbit", ev, [CAMA + "mode == 'freecam'", CAMA + "tgt ~= nil", CAMA + "fpos ~= nil"], 3.6, **w2())
scen("freecam_menu", [key(0.5, "F"), key(1.0, "INSERT"), mouse(1.3, 100, 0), key(1.6, "INSERT"), mouse(1.9, 100, 0)],
     [CAMA + "mode == 'freecam'", "math.abs(CG.UM2X.cam.fang.y + 5) < 0.5", "CG.UM2X.open == false", "CG.UM2X.cursor == false", "CG.UM2X.lock.on == true"], 2.6, **cl())
scen("freecam_stop_key", [key(0.5, "F"), key(1.0, "X")], [CAMA + "mode == nil", "CG.UM2X.lock.on == false"], 2, **cl())

# ---------------------------------------------------------------- Deploy map
ev = tab_ev("camera")
click(ev, 2.0, R["camera"], "cam_maphere")
scen("map_open_here", ev, [CAMA + "mode == 'map'", "CG.UM2X.open == false", "CG.UM2X.cursor == true", "CG.UM2X.lock.on == true",
     "CG.UM2X.mrect.map_deploy ~= nil", CAMA + "anchorName == 'Map'", CAMA + "cut >= 50", "G.UM2X.pvsN >= 3"], 4, **w2())
scen("map_close_key", mapat() + [key(2.0, "X")], [CAMA + "mode == nil", "CG.UM2X.cursor == false", "CG.UM2X.mrect.map_deploy == nil", "CG.UM2X.mrect.cam_stop == nil", "CG.UM2X.lock.on == false"], 3, **w2())
ev = mapat() + [cur(2.0, 0, 0)]
click(ev, 2.2, R["map"], "cam_stop")
scen("map_close_button", ev, [CAMA + "mode == nil", "CG.UM2X.cursor == false"], 3, **w2())
scen("map_zoom_in", mapat() + [cur(1.5, 960, 540)] + [{"t": 2.0 + 0.1 * i, "wheel": 1} for i in range(3)], [CAMA + "hT < 800", CAMA + "hT > 600", CAMA + "h < 1500"], 3.5, **w2())
scen("map_zoom_out", mapat() + [cur(1.5, 960, 540)] + [{"t": 2.0 + 0.1 * i, "wheel": -1} for i in range(3)], [CAMA + "hT > 2500"], 3.5, **w2())
scen("map_zoom_cursor", mapat() + [cur(1.5, 1500, 540)] + [{"t": 2.0 + 0.1 * i, "wheel": 1} for i in range(3)], [CAMA + "pan.x > 200", "math.abs(CG.UM2X.cam.pan.y) < 60"], 4, **w2())
scen("map_zoom_min", mapat() + [cur(1.5, 960, 540)] + [{"t": 2.0 + 0.05 * i, "wheel": 1} for i in range(30)], [CAMA + "hT == 64"], 4.5, **w2())
scen("map_zoom_max", mapat() + [cur(1.5, 960, 540)] + [{"t": 2.0 + 0.05 * i, "wheel": -1} for i in range(40)], [CAMA + "hT == CG.UM2X.cam.maxH()", CAMA + "hT > 20000"], 5, **w2())
scen("map_pan_keys", mapat() + [key(1.5, "D", 1.0), key(1.5, "W", 1.0)], [CAMA + "pan.x > 600", CAMA + "pan.y > 600"], 3, **w2())
scen("map_pan_fast", mapat() + [key(1.5, "LSHIFT", 1.3), key(1.6, "D", 1.0)], [CAMA + "pan.x > 2000"], 3, **w2())
scen("map_top_key", mapat() + [key(1.5, "T")], [CAMA + "top == true", CAMA + "pos.z > 10000"], 3, **w2())
scen("map_top_off", mapat() + [key(1.5, "T"), key(2.0, "T")], [CAMA + "top == false", CAMA + "pos.z < 5000"], 3, **w2())
scen("map_whole", mapat() + [key(1.5, "HOME")], [CAMA + "top == true", "math.abs(CG.UM2X.cam.hT - CG.UM2X.cam.wholeH()) < 1"], 3, **w2())
scen("map_home", mapat() + [key(1.5, "HOME"), key(2.2, "BACKSPACE")], [CAMA + "top == false", CAMA + "hT == 1500", CAMA + "pan.x == 0", CAMA + "pan.y == 0"], 3.5, **w2())
scen("map_roof_keys", mapat() + [key(1.5, "PAGEDOWN"), key(1.8, "PAGEDOWN"), key(2.1, "PAGEUP")], [CAMA + "cut == 3800"], 3, **w2())
scen("map_roof_auto", mapat(), [CAMA + "cut > 200", CAMA + "cut < 320"], 2.5, **dict(w2(), **BOX_ROOF))
ev = mapat() + [key(1.5, "PAGEUP"), key(1.8, "PAGEUP")]
click(ev, 2.5, R["map"], "map_roof")
scen("map_roof_button", ev, [CAMA + "cut > 200", CAMA + "cut < 320", LOGHAS % "under a ceiling"], 4, **dict(w2(), **BOX_ROOF))
scen("map_skybox", mapat() + [key(1.5, "K")], [CAMA + "top == true", "math.abs(CG.UM2X.cam.hT - 2500) < 1", "math.abs(CG.UM2X.cam.focusZ - 300) < 1", "math.abs(CG.UM2X.cam.pan.x) > 1000"], 3.5,
     **dict(w2(), entities=W2["entities"] + SKY))
scen("map_skybox_none", mapat() + [key(1.5, "K")], [LOGHAS % "no 3D skybox", CAMA + "top == false"], 3, **w2())
ev = mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1")]
scen("map_marker_click", ev, [CAMA + "marker ~= nil", "math.abs(CG.UM2X.cam.marker.x + 933) < 5", "math.abs(CG.UM2X.cam.marker.y + 600) < 5", CAMA + "mkOk == true", "math.abs(CG.UM2X.cam.mkPos.z) < 1"], 3, **w2())
scen("map_marker_on_npc", mapat() + [cur(1.5, 1230, 516), key(1.6, "MOUSE1")], [CAMA + "mkOk == true", "CG.UM2X.cam.mkPos.z > 10"], 3, **w2())
scen("map_marker_clear", mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1"), key(2.2, "MOUSE2")], [CAMA + "marker == nil", CAMA + "mkOk == false"], 3, **w2())
scen("map_marker_void", mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1")], [CAMA + "marker ~= nil", CAMA + "mkOk == false", CAMA + "mkWhy == 'No ground'"], 3, **w2(**VOID))
scen("map_threats", mapat() + [cur(1.5, 1230, 516), key(1.6, "MOUSE1")], [CAMA + "mkThreat >= 2", CAMA + "mkNear == 'Alice'", CAMA + "mkNearD < 400"], 3, **w2())
scen("map_threats_none", mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1")], [CAMA + "mkThreat == 0", CAMA + "mkOk == true"], 3, **w2())
scen("map_deploy_pod", [lua(0.2, "UM2X.run('silent_toggle') return 1")] + POD_DEPLOY, ["G.UM2X.pods == 1", "G.UM2X.podLand == 1", "G.UM2X.tpDone == 1", CAMA + "mode == nil", "CG.UM2X.cursor == false",
     CAMA + "pod.on == false", "G.UM2X.snds >= 2", "G.UM2X.rocks >= 1", "CG.UM2X.cam.shakeMax > 0", "CG.UM2X.lock.on == false", CAMA + "hooked == false"], 9, **w2())
scen("map_deploy_nopod", [lua(0.5, "UM2X.S.pod = false return 1")] + mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1"), key(2.3, "SPACE")],
     ["G.UM2X.pods == 0", "G.UM2X.tps == 1", "G.UM2X.tpDone == 1", CAMA + "mode == nil", CAMA + "pod.on == false"], 5, **w2())
scen("map_deploy_nomarker", mapat() + [key(1.5, "SPACE")], ["G.UM2X.tps == 0", CAMA + "mode == 'map'", LOGHAS % "Click the map"], 2.5, **w2())
scen("map_deploy_invalid", mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1"), key(2.3, "SPACE")], ["G.UM2X.tps == 0", CAMA + "mode == 'map'", LOGHAS % "Cannot deploy"], 3.5, **w2(**VOID))
ev = mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1")]
click(ev, 2.3, R["map"], "map_deploy")
scen("map_deploy_button", ev, ["G.UM2X.pods == 1", CAMA + "mode == nil"], 4, **w2())
ev = [lua(0.5, "UM2X.cam.spectate(find.allPlayers()[2], 'map') return 1"), cur(1.5, 780, 912), cur(1.9, 780, 912), key(2.0, "MOUSE1")]
scen("map_retarget_click", ev, [CAMA + "mode == 'map'", "CG.UM2X.cam.tgt:getName() == 'Bob'", CAMA + "marker == nil"], 3.5, **w2())
ev = [lua(0.5, "UM2X.cam.spectate(find.allPlayers()[2], 'map') return 1"), key(1.5, "RIGHT")]
scen("map_cycle_next", ev, ["CG.UM2X.cam.tgt:getName() == 'Bob'"], 2.5, **w2())
ev = [lua(0.5, "UM2X.cam.spectate(find.allPlayers()[3], 'map') return 1"), key(1.5, "LEFT")]
scen("map_cycle_prev", ev, ["CG.UM2X.cam.tgt:getName() == 'Alice'"], 2.5, **w2())
scen("map_grid", mapat(), [CAMA + "gridStep == 512"], 2.5, **w2())
scen("map_grid_coarse", mapat() + [cur(1.5, 960, 540)] + [{"t": 2.0 + 0.1 * i, "wheel": -1} for i in range(6)], [CAMA + "gridStep > 512"], 4, **w2())
ev = mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1"), key(2.0, "INSERT")]
click(ev, 2.6, R["overview"], "tab_server")
scen("map_menu_over", ev, ["CG.UM2X.tab == 'server'", CAMA + "mode == 'map'", "CG.UM2X.open == true", CAMA + "mx == -1", "CG.UM2X.cursor == true"], 3.5, **w2())
scen("map_cursor_rules", mapat() + [key(1.5, "INSERT"), key(2.0, "INSERT")], ["CG.UM2X.cursor == true", CAMA + "mode == 'map'", "CG.UM2X.open == false"], 3, **w2())
scen("map_cursor_released", mapat() + [key(1.5, "INSERT"), key(2.0, "INSERT"), key(2.5, "X")], ["CG.UM2X.cursor == false", CAMA + "mode == nil"], 3.5, **w2())
ev = [run(0.4, "ov_crosshair")] + mapat(1.5) + [lua(2.2, "UM2X.c0 = UM2X.ov.crosshair return 1"), key(2.8, "X")]
scen("map_overlays_hidden", ev, ["CG.UM2X.c0 > 10", "CG.UM2X.ov.crosshair > CG.UM2X.c0 + 10"], 4, **w2())
ev = [lua(0.5, "UM2X.cam.spectate(find.allPlayers()[2], 'map') return 1"), cur(1.5, 100, 100), key(1.6, "MOUSE1")]
scen("map_click_panel_ignored", ev, [CAMA + "marker == nil", CAMA + "tgt:getName() == 'Alice'"], 2.5, **w2())
for res in ((1280, 720), (3840, 2160), (1920, 1080)):
    chk = ("return (function() local rw, rh = %d, %d for id, r in pairs(CG.UM2X.mrect) do if r.x < 0 or r.y < 0 or r.x + r.w > rw or r.y + r.h > rh then return false end end "
           "return CG.UM2X.mrect.map_deploy ~= nil and CG.UM2X.mrect.cam_stop ~= nil end)()") % res
    scen("map_onscreen_%d" % res[1], mapat(), [chk], 2.5, resolution=list(res), **w2())
# the map side panel never overlaps the buttons: bottom button inside the panel
scen("map_panel_buttons_fixed", mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1")], ["math.abs(CG.UM2X.mrect.map_deploy.y - 240) < 1", "math.abs(CG.UM2X.mrect.cam_stop.y - 560) < 1"], 3, **w2())
# ---------------------------------------------------------------- Waypoints (per map, saved through FS)
WPN = "return (function() local n = 0 for _, l in pairs(CG.UM2X.D.maps) do n = n + #l end return n end)()"
ev = tab_ev("travel")
click(ev, 2.0, R["travel"], "wp_here")
scen("travel_wp_here", ev, [WPN + " == 1", "CG.UM2X.rect.wp_row_1 ~= nil", LOGHAS % "Waypoint saved"], 3.5, **w2())
ev = tab_ev("travel") + [{"t": 1.5, "move": {"pos": [0, 0, 0], "ang": [45, 0, 0]}}]
click(ev, 2.0, R["travel"], "wp_aim")
scen("travel_wp_aim", ev, [WPN + " == 1", "return (function() for _, l in pairs(CG.UM2X.D.maps) do return math.abs(l[1].x - 64) < 2 and math.abs(l[1].z) < 1 end end)()"], 3.5, **w2())
scen("travel_wp_aim_nothing", tab_ev("travel") + [run(1.5, "wp_aim")], [WPN + " == 0", LOGHAS % "Aim at something"], 3, **cl(**VOID))
ev = tab_ev("travel") + [run(1.5, "wp_here")]
click(ev, 2.3, R["travel"], "wp_del_1")
scen("travel_wp_delete", ev, [WPN + " == 0", LOGHAS % "Waypoint deleted"], 3.5, **w2())
ev = [{"t": 0.3, "move": {"pos": [800, 300, 0]}}, run(0.5, "wp_here"), {"t": 0.7, "move": {"pos": [0, 0, 0]}}] + tab_ev("travel", 1.0)
click(ev, 2.0, R["travel"], "wp_row_1")
scen("travel_wp_tp", ev, ["G.UM2X.tps == 1", "G.UM2X.tpDone == 1", "G.UM2X.pods == 0", CAMA + "hist == 1"], 4.5, **w2())
ev = [{"t": 0.3, "move": {"pos": [800, 300, 0]}}, run(0.5, "wp_here"), {"t": 0.7, "move": {"pos": [0, 0, 0]}}, run(1.0, "wp_near")]
scen("travel_wp_near", ev, ["G.UM2X.tps == 1", "G.UM2X.pods == 0"], 3, **w2())
scen("travel_wp_near_none", [run(1.0, "wp_near")], ["G.UM2X.tps == 0", LOGHAS % "No waypoints"], 2.5, **w2())
ev = [run(0.5, "wp_here"), run(0.6, "wp_here"), run(0.7, "wp_here")]
scen("travel_wp_limit", ev, [WPN + " == 2", LOGHAS % "list is full"], 2, cfg={"maxWaypoints": 2}, **w2())
ev = tab_ev("travel")
scen("travel_wp_per_map", ev, ["CG.UM2X.rect.wp_row_1 == nil", WPN + " == 1"], 3, data_files={"ultimate_menu2.json": {"v": 1, "s": {}, "imported": True,
     "maps": {"gm_somewhere_else": [{"n": "Far", "x": 1, "y": 2, "z": 3}]}}}, **w2())
ev = [{"t": 0.3, "move": {"pos": [300, 0, 0]}}, run(0.5, "wp_here"), {"t": 0.7, "move": {"pos": [0, 0, 0]}}, run(1.0, "wp_marks")]
scen("travel_wp_marks", ev, ["CG.UM2X.S.wpMarks == true", "CG.UM2X.cam.marksN > 10", "CG.UM2X.open == false"], 3, **w2())
scen("travel_wp_marks_off", [{"t": 0.3, "move": {"pos": [300, 0, 0]}}, run(0.5, "wp_here"), {"t": 0.7, "move": {"pos": [0, 0, 0]}}], ["(CG.UM2X.cam.marksN or 0) == 0"], 3, **w2())
ev = mapat() + [cur(1.5, 400, 900), key(1.6, "MOUSE1")]
click(ev, 2.3, R["map"], "map_wp")
scen("map_wp_save", ev, [WPN + " == 1", LOGHAS % "Waypoint saved"], 3.5, **w2())
scen("map_wp_save_nomarker", mapat() + [run(1.5, "map_wp")], [WPN + " == 0", LOGHAS % "valid marker"], 2.5, **w2())
ev = [{"t": 0.3, "move": {"pos": [800, 300, 0]}}, run(0.5, "wp_here"), {"t": 0.7, "move": {"pos": [0, 0, 0]}}] + mapat(1.0) + [cur(2.0, 1440, 360), cur(2.2, 1440, 360), key(2.3, "MOUSE1")]
scen("map_wp_click", ev, ["math.abs(CG.UM2X.cam.marker.x - 800) < 2", "math.abs(CG.UM2X.cam.marker.y - 300) < 2", CAMA + "mkOk == true"], 3.5, **w2())
ev = [{"t": 0.3, "move": {"pos": [800, 300, 0]}}, run(0.5, "wp_here"), {"t": 0.7, "move": {"pos": [0, 0, 0]}}, run(1.0, "wp_delnear")]
scen("travel_wp_delnear", ev, [WPN + " == 0"], 2.5, **w2())
ev = tab_ev("travel")
click(ev, 1.6, R["travel"], "wp_here")
click(ev, 2.0, R["travel"], "wp_here")
scen("settings_waypoints_saved", ev, [WPN + " == 2", FS % '"WP 1"', FS % '"WP 2"', "CG.UM2X.saves == 1"], 4.5)
ev = tab_ev("travel")
click(ev, 1.6, R["travel"], "pod_toggle")
click(ev, 2.0, R["travel"], "silent_toggle")
click(ev, 2.4, R["travel"], "wp_marks")
scen("settings_travel_saved", ev, ["CG.UM2X.S.pod == false", "CG.UM2X.S.silent == false", "CG.UM2X.S.wpMarks == true", FS % '"pod":false', FS % '"silent":false', FS % '"wpMarks":true'], 4.5)
scen("persist_waypoints_load", [], [WPN + " == 2", "CG.UM2X.D.maps.gm_flatgrass[2].n == 'B'"], 2,
     data_files={"ultimate_menu2.json": {"v": 1, "s": {}, "imported": True, "maps": {"gm_flatgrass": [{"n": "A", "x": 1, "y": 2, "z": 3}, {"n": "B", "x": 4, "y": 5, "z": 6}]}}})

# ---------------------------------------------------------------- Teleport back
ev = [lua(0.6, "UM2X.S.pod = false return 1")] + tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.5, R["players"], "pl_tp")
ev += [{"t": 3.2, "move": {"pos": [500, 0, 0]}}, lua(3.3, "UM2X.keepHist = UM2X.cam.hist return 1"), run(3.5, "tp_back")]
scen("travel_back", ev, ["G.UM2X.tps == 2", "G.UM2X.tpDone == 2", "CG.UM2X.keepHist == 1", CAMA + "hist == 0", LOGHAS % "Back (history empty)"], 5.5, **w2())
scen("travel_back_empty", [run(0.6, "tp_back")], ["G.UM2X.tps == 0", LOGHAS % "No previous position"], 2, **w2())
ev = [lua(0.3, "UM2X.S.pod = false return 1")]
for i in range(5):
    ev.append({"t": 0.5 + i * 0.8, "move": {"pos": [i * 200, 0, 0]}})
    ev.append(lua(0.6 + i * 0.8, "UM2X.cam.tpPos(Vector(%d, 900, 0), 'camera') return 1" % (i * 200)))
scen("travel_history_cap", ev, ["G.UM2X.tpDone == 5", CAMA + "hist == 3"], 5.5, cfg={"backHistory": 3}, **w2())
ev = tab_ev("travel", 1.5) + [{"t": 0.3, "move": {"pos": [0, 0, 0]}}, lua(0.4, "UM2X.S.pod = false return 1"), lua(0.6, "UM2X.cam.tpPos(Vector(500, 500, 0), 'camera') return 1"),
                              {"t": 1.2, "move": {"pos": [500, 500, 0]}}]
click(ev, 3.0, R["travel"], "tp_back")
scen("travel_back_click", ev, ["G.UM2X.tpDone == 2", CAMA + "hist == 0"], 5, **w2())
scen("travel_tp_aim", [{"t": 0.3, "move": {"pos": [0, 0, 0], "ang": [45, 0, 0]}}, lua(0.4, "UM2X.S.pod = false return 1"), run(0.6, "tp_aim")], ["G.UM2X.tps == 1", "G.UM2X.tpDone == 1"], 3, **w2())
scen("travel_tp_aim_nothing", [run(0.6, "tp_aim")], ["G.UM2X.tps == 0", LOGHAS % "Aim at something"], 2, **cl(**VOID))

# ---------------------------------------------------------------- Drop pod
scen("pod_flight", POD_DEPLOY + [lua(2.9, "UM2X.midPod = UM2X.cam.pod.on UM2X.midHooked = UM2X.cam.hooked return 1")],
     ["CG.UM2X.midPod == true", "CG.UM2X.midHooked == true", "G.UM2X.pods == 1", "G.UM2X.podLand == 1", CAMA + "pod.on == false", "G.UM2X.tpDone == 1"], 9, **w2())
scen("pod_rocks_sounds", [lua(0.2, "UM2X.run('silent_toggle') return 1")] + POD_DEPLOY, ["G.UM2X.rocks >= 4", "G.UM2X.snds >= 2"], 9, cfg={"podRocks": 6}, **w2())
scen("pod_silent", [lua(0.4, "UM2X.S.silent = true return 1")] + POD_DEPLOY, ["G.UM2X.pods == 1", "G.UM2X.podLand == 1", "G.UM2X.snds == 0", "G.UM2X.tpDone == 1"], 9, **w2())
ev = [lua(0.2, "UM2X.run('silent_toggle') return 1")] + tab_ev("travel")   # silent is on by default: the first toggle turns it off, the click turns it on
click(ev, 1.6, R["travel"], "silent_toggle")
scen("pod_silent_button", ev, ["CG.UM2X.S.silent == true"], 2.5, **w2())
scen("pod_shake", POD_DEPLOY, ["CG.UM2X.cam.shakeMax > 3", "CG.UM2X.cam.shakeMax <= 6.01"], 9, **w2())
ev = POD_DEPLOY + [lua(8.0, "UM2X.holoLate = 200 - hologram.hologramsLeft() return 1", "server")]
scen("pod_cleanup", ev, ["G.UM2X.holoLate == 0"], 8.5, cfg={"podLinger": 0.5}, **w2())
ev = [lua(0.3, "UM2X.freeBefore = hologram.hologramsLeft() return 1", "server")] + POD_DEPLOY + [lua(4.0, "UM2X.holoMid = 200 - hologram.hologramsLeft() return 1", "server"), {"t": 4.1, "remove": True}]
scen("pod_removed_cleanup", ev, ["G.UM2X.holoMid >= 2", "G.UM2X.freeAfter == G.UM2X.freeBefore"], 6, **w2())
scen("pod_no_holograms", POD_DEPLOY, ["G.UM2X.pods == 0", "G.UM2X.tps == 1", LOGHAS % "hologram limit", CAMA + "pod.on == false", CAMA + "pend == nil"], 6, holo_limit=0, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.5, R["players"], "pl_tp")
scen("pod_player_tp", ev, ["G.UM2X.pods == 1", "G.UM2X.podLand == 1", "G.UM2X.tpDone == 1", CAMA + "pod.on == false"], 9, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.5, R["players"], "pl_tp")
scen("pod_player_off", [lua(0.3, "UM2X.S.pod = false return 1")] + ev, ["G.UM2X.pods == 0", "G.UM2X.tpDone == 1"], 5, **w2())
scen("pod_pend_expires", [lua(0.6, "UM2X.cam.podBegin() return 1")], [CAMA + "pend == nil", CAMA + "hooked == false"], 3, **cl())

# ---------------------------------------------------------------- Palette
scen("palette_cam_acts", [{"t": 0.5, "chat": "/um2 spectate"}], ["CG.UM2X.palette == true", "#CG.UM2X.pal.res == 4"], 2, **w2())
scen("palette_wp_acts", [{"t": 0.5, "chat": "/um2 waypoint"}], ["CG.UM2X.palette == true", "#CG.UM2X.pal.res >= 5"], 2, **w2())
scen("palette_map_here", [{"t": 0.5, "chat": "/um2 deploy map here"}, {"t": 1.5, "key": "ENTER"}], [CAMA + "mode == 'map'", "CG.UM2X.open == false", "CG.UM2X.palette == false",
     "CG.UM2X.lock.claims.palette == nil", "CG.UM2X.lock.on == true"], 3, **w2())
scen("palette_tp_back", [{"t": 0.5, "chat": "/um2 teleport back"}, {"t": 1.5, "key": "ENTER"}], [LOGHAS % "No previous position"], 3, **w2())
scen("palette_acts3", [OPEN], ["#CG.UM2X.acts >= 90", "CG.UM2X.acts[1] == 'tab_overview'"], 2)
scen("palette_map_action_guard", [run(0.6, "map_deploy"), run(0.8, "map_top")], [LOGHAS % "Open the deploy map first", CAMA + "top == false"], 2, **w2())

# ---------------------------------------------------------------- CPU guards
PUB = {"cpu_profile": "public", "world": {"map": "gm_graveltown", "map_offset": 0}, "chip_pos": [-2617, -13294, -263.7], "players": 2, "capture": False}
scen("cpu_freecam", [key(0.5, "F"), key(1.0, "W", 3.0)] + cpu_samples(2, 5.5), cpu_asserts(5, 1), 6, **PUB)
scen("cpu_map", mapat() + cpu_samples(2, 5.5), cpu_asserts(30, 2), 6, **PUB)
scen("cpu_travel_tab", tab_ev("travel") + cpu_samples(2, 5.5), cpu_asserts(15, 1), 6, **PUB)
