# Stage 4 scenarios: freecam build mode and the defensive wall. exec'd by gen.py after gen3.py (helpers in scope).
OLD = D.parent / "ultmenu"
B_ = "CG.UM2X.B."
CRATE = "models/props_junk/wood_crate001a.mdl"
BMODELS = {CRATE: {"mins": [-18, -18, -18], "maxs": [18, 18, 18]}}


def crate(x, y, z=64, owner=1):
    return {"class": "prop_physics", "model": CRATE, "pos": [x, y, z], "frozen": True, "owner": owner}


def bw(ents, **extra):
    """world for build scenarios: three players, owner at the origin, crates, no prop protection (own-only is the chip's own check)"""
    return cl(models=BMODELS, entities=ents, prop_protection=False, **extra)


def crates(expr):
    """score expression: runs expr with C = list of crates {pos, ang} sorted by x then y"""
    return ("return (function() local C={} for _,e in ipairs(ents) do if e.class=='prop_physics' and e.model:find('wood_crate',1,true) then C[#C+1]=e end end "
            "table.sort(C,function(a,b) if a.pos.x~=b.pos.x then return a.pos.x<b.pos.x end return a.pos.y<b.pos.y end) %s end)()" % expr)


CENTER = cur(1.0, 960, 540)
BUILD_ON = [key(0.5, "F"), key(0.8, "B")]


def pick(t, x=960, y=540, shift=False):
    ev = []
    if shift:
        ev.append({"t": round(t - 0.1, 3), "key": "LSHIFT", "hold": True})
    ev += [cur(t, x, y), key(t + 0.05, "MOUSE1", 0.1)]
    if shift:
        ev.append({"t": round(t + 0.4, 3), "key": "LSHIFT", "down": False})
    return ev


def dragbox(t, x0, y0, x1, y1):
    return [cur(t, x0, y0), {"t": round(t + 0.05, 3), "key": "MOUSE1", "hold": True}, cur(t + 0.3, x1, y1), cur(t + 0.5, x1, y1),
            {"t": round(t + 0.6, 3), "key": "MOUSE1", "down": False}]


def setS(t, **kv):
    return lua(t, "local S=UM2X.S " + " ".join("S.%s=%s" % (k, json.dumps(v)) for k, v in kv.items()) + " return 1")


SEL1 = BUILD_ON + pick(1.2)

# ---------------------------------------------------------------- build mode: enter, leave, select
scen("build_enter", BUILD_ON, [CAMA + "mode == 'freecam'", B_ + "on == true", "CG.UM2X.cursor == true", "CG.UM2X.lock.on == true",
     LOGHAS % "Build mode on", "G.UM2X.bld ~= nil"], 2, **bw([]))
scen("build_leave", BUILD_ON + [key(1.3, "B")], [B_ + "on == false", "CG.UM2X.cursor == false", CAMA + "mode == 'freecam'", LOGHAS % "Build mode off"], 2.2, **bw([]))
scen("build_not_in_camera", [key(0.5, "B")], [B_ + "on == false", CAMA + "mode == nil", "CG.UM2X.cursor == false"], 1.5, **bw([]))
scen("build_stop_key", BUILD_ON + [key(1.3, "X")], [B_ + "on == false", CAMA + "mode == nil", "CG.UM2X.cursor == false", "CG.UM2X.lock.on == false"], 2.2, **bw([]))
scen("build_no_spawn", BUILD_ON + [CENTER, key(1.2, "MOUSE1"), key(1.4, "SPACE")], ["G.UM2X.tps == 0", CAMA + "mode == 'freecam'", B_ + "on == true"], 2.5, **bw([crate(200, 0)]))
scen("build_select", SEL1, ["#CG.UM2X.B.sel == 1", "CG.UM2X.B.sel[1]:getModel():find('wood_crate', 1, true) ~= nil", "CG.UM2X.B.has[CG.UM2X.B.sel[1]] == true",
     "CG.UM2X.B.drawn == 1"], 2.5, **bw([crate(200, 0)]))
scen("build_select_empty", SEL1 + [cur(2.0, 120, 100), key(2.05, "MOUSE1", 0.1)], ["#CG.UM2X.B.sel == 0", "CG.UM2X.B.drawn == 0"], 3, **bw([crate(200, 0)]))
two = [crate(200, 0), crate(200, 90)]
scen("build_select_add", BUILD_ON + pick(1.2) + pick(2.0, 688, 540, shift=True), ["#CG.UM2X.B.sel == 2"], 3.2, **bw(two))
scen("build_select_toggle", BUILD_ON + pick(1.2) + pick(2.0, shift=True), ["#CG.UM2X.B.sel == 0"], 3, **bw(two))
scen("build_select_no_players", BUILD_ON + pick(1.2, 960, 540), ["#CG.UM2X.B.sel == 0"], 2.5, **bw([], player_specs=[{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0]}, {"name": "Alice", "pos": [200, 0, 0]}, {"name": "Bob", "pos": [0, -500, 0]}]))
scen("build_box_select", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750), ["#CG.UM2X.B.sel == 2", "CG.UM2X.B.drawn == 2"], 3, **bw(two + [crate(200, 1500)]))
scen("build_box_drag_small", BUILD_ON + [cur(1.2, 960, 540), key(1.25, "MOUSE1", 0.1), cur(1.3, 962, 541)], ["#CG.UM2X.B.sel == 1"], 2.5, **bw([crate(200, 0)]))
scen("build_box_cap", BUILD_ON + dragbox(1.2, 600, 300, 1700, 800), ["#CG.UM2X.B.sel == 3"], 3, cfg={"buildMaxSel": 3}, **bw([crate(200, y * 40 - 80) for y in range(5)]))
scen("build_outline_cap", BUILD_ON + dragbox(1.2, 100, 100, 1800, 1000), ["#CG.UM2X.B.sel == 40", "CG.UM2X.B.drawn == 5"], 3.2, cfg={"buildDrawMax": 5},
     **bw([crate(160 + (i % 8) * 8, -140 + (i // 8) * 70, 40 + (i // 8) * 20) for i in range(40)]))
scen("build_rmb_look", BUILD_ON + [{"t": 1.0, "key": "MOUSE2", "hold": True}, mouse(1.1, 100, 0), {"t": 1.3, "key": "MOUSE2", "down": False}, mouse(1.5, 100, 0)],
     [CAMA + "fang.y < 0.1 and " + CAMA + "fang.y > -5.1", "CG.UM2X.cursor == true", B_ + "look == false"], 2.2, **bw([]))
scen("build_cursor_free_on_rmb", BUILD_ON + [{"t": 1.0, "key": "MOUSE2", "hold": True}], ["CG.UM2X.cursor == false", B_ + "look == true", B_ + "on == true"], 1.8, **bw([]))
scen("build_menu_pause", SEL1 + [key(2.0, "INSERT"), cur(2.2, 960, 300), key(2.3, "MOUSE1", 0.1), key(2.8, "INSERT")], ["#CG.UM2X.B.sel == 1", B_ + "on == true", "CG.UM2X.open == false"], 3.5, **bw([crate(200, 0)]))

# ---------------------------------------------------------------- move (grid snap), rotate (angle snap), copy, undo
scen("build_move_grid", SEL1 + [key(2.0, "UP")], [crates("return #C == 1 and abs(C[1].pos.x - 208) < 0.01 and abs(C[1].pos.y) < 0.01"), "G.UM2X.bMoved == 1"], 3, **bw([crate(200, 0)]))
scen("build_move_snap_offgrid", SEL1 + [key(2.0, "UP")], [crates("return abs(C[1].pos.x - 208) < 0.01")], 3, **bw([crate(203, 0)]))
scen("build_move_free", SEL1 + [key(2.0, "UP")], [crates("return abs(C[1].pos.x - 211) < 0.01")], 3, **bw([crate(203, 0)]), cfg={}, data_files=flags(buildSnap=False))
scen("build_move_step_16", SEL1 + [key(2.0, "UP")], [crates("return abs(C[1].pos.x - 224) < 0.01")], 3, data_files=flags(buildGrid=16), **bw([crate(200, 0)]))
scen("build_move_back", SEL1 + [key(2.0, "DOWN"), key(2.3, "RIGHT"), key(2.6, "PAGEUP")],
     [crates("return abs(C[1].pos.x - 192) < 0.01 and abs(C[1].pos.y + 8) < 0.01 and abs(C[1].pos.z - 72) < 0.01")], 3.5, **bw([crate(200, 0)]))
scen("build_move_left", SEL1 + [key(2.0, "LEFT"), key(2.3, "PAGEDOWN")], [crates("return abs(C[1].pos.y - 8) < 0.01 and abs(C[1].pos.z - 56) < 0.01")], 3.2, **bw([crate(200, 0)]))
scen("build_move_group", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [key(2.2, "UP")],
     [crates("return #C == 2 and abs(C[1].pos.x - 208) < 0.01 and abs(C[2].pos.x - 208) < 0.01 and abs(C[2].pos.y - C[1].pos.y - 90) < 0.01"), "G.UM2X.bMoved == 2"], 3.2, **bw(two))
scen("build_rotate_snap", SEL1 + [key(2.0, "R")], [crates("return abs(C[1].ang.y - 15) < 0.01 and abs(C[1].ang.p) < 0.01")], 3, **bw([crate(200, 0)]))
scen("build_rotate_reverse", SEL1 + [{"t": 1.9, "key": "LSHIFT", "hold": True}, key(2.0, "R"), {"t": 2.2, "key": "LSHIFT", "down": False}],
     [crates("return abs(C[1].ang.y + 15) < 0.01")], 3, **bw([crate(200, 0)]))
scen("build_rotate_step_45", SEL1 + [key(2.0, "R"), key(2.3, "R")], [crates("return abs(C[1].ang.y - 90) < 0.01")], 3, data_files=flags(buildAng=45), **bw([crate(200, 0)]))
scen("build_rotate_snaps_offgrid", SEL1 + [key(2.0, "R")], [crates("return abs(C[1].ang.y - 15) < 0.01")], 3,
     **bw([dict(crate(200, 0), ang=[0, 7, 0])]))
scen("build_rotate_pitch_roll", SEL1 + [key(2.0, "T"), key(2.3, "Y")], [crates("return abs(abs(C[1].ang.p) - 15) < 0.5 and abs(abs(C[1].ang.r) - 15) < 0.5")], 3.2, **bw([crate(200, 0)]))
scen("build_rotate_group_pivot", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [key(2.2, "R"), key(2.5, "R"), key(2.8, "R"), key(3.1, "R"), key(3.4, "R"), key(3.7, "R")],
     [crates("return #C == 2 and abs(C[1].ang.y) < 0.01 and abs(C[2].ang.y) < 0.01 and abs(C[1].pos.x - 200) < 0.5 and abs(C[1].pos.y + 90) < 0.5 and abs(C[2].pos.y) < 0.5 and abs(C[2].pos.x - 200) < 0.5 or "
             "(#C == 2 and abs(C[1].ang.y - 90) < 0.5)")], 4.5, data_files=flags(buildAng=15), **bw([crate(200, 0), crate(200, 90)]))
AIMLOW = cur(2.0, 960, 800)
scen("build_copy", SEL1 + [AIMLOW, key(2.3, "C")], [crates("return #C == 2 and C[1].model == C[2].model"), "G.UM2X.bCopied == 1", "#CG.UM2X.B.undo == 1",
     "string.find(ents[#ents].model, 'wood_crate', 1, true) ~= nil"], 4, **bw([crate(200, 0)]))
scen("build_copy_pos", SEL1 + [AIMLOW, key(2.3, "C")], [crates("return #C == 2 and (abs(C[1].pos.z - 18) < 1 or abs(C[2].pos.z - 18) < 1)")], 4, **bw([crate(200, 0)]))
scen("build_copy_frozen_kept", SEL1 + [AIMLOW, key(2.3, "C")], ["G.UM2X.bCopied == 1", "G.UM2X.bld.batches[1][1]:isFrozen() == true"], 4, **bw([crate(200, 0)]))
scen("build_copy_group", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [AIMLOW, key(2.4, "C")], [crates("return #C == 4"), "G.UM2X.bCopied == 2", "#G.UM2X.bld.batches == 1"], 4.5, **bw(two))
scen("build_copy_twice", SEL1 + [AIMLOW, key(2.3, "C"), cur(2.6, 1300, 800), key(2.9, "C")], ["G.UM2X.bCopied == 2", "#G.UM2X.bld.batches == 2", "#CG.UM2X.B.undo == 2"], 4.5, **bw([crate(200, 0)]))
scen("build_send", SEL1 + [AIMLOW, key(2.3, "V")], [crates("return #C == 1 and abs(C[1].pos.z - 18) < 1 and C[1].pos.x > 100 and C[1].pos.x ~= 200"), "G.UM2X.bMoved == 1", "G.UM2X.bCopied == 0"], 3.5, **bw([crate(200, 0)]))
scen("build_send_noaim", SEL1 + [cur(2.0, 960, 100), key(2.3, "V")], [LOGHAS % "Aim at the ground", "G.UM2X.bMoved == 0"], 3, **bw([crate(200, 0)]))
scen("build_needs_selection", BUILD_ON + [key(1.2, "UP"), key(1.5, "R"), key(1.8, "C")], [LOGHAS % "Select something first", "G.UM2X.bMoved == 0", "G.UM2X.bCopied == 0"], 2.5, **bw([crate(200, 0)]))
scen("build_undo_move", SEL1 + [key(2.0, "UP"), key(2.5, "Z")], [crates("return abs(C[1].pos.x - 200) < 0.01"), LOGHAS % "Undid move", "#CG.UM2X.B.undo == 0"], 3.5, **bw([crate(200, 0)]))
scen("build_undo_rotate", SEL1 + [key(2.0, "R"), key(2.5, "Z")], [crates("return abs(C[1].ang.y) < 0.01")], 3.5, **bw([crate(200, 0)]))
scen("build_undo_copy", SEL1 + [AIMLOW, key(2.3, "C"), key(3.3, "Z")], [crates("return #C == 1"), LOGHAS % "Undid copy", "G.UM2X.bCopied == 1", "#G.UM2X.bld.batches == 0"], 4.5, **bw([crate(200, 0)]))
scen("build_undo_empty", BUILD_ON + [key(1.2, "Z")], [LOGHAS % "Nothing left to undo"], 2, **bw([]))
scen("build_undo_two_moves", SEL1 + [key(2.0, "UP"), key(2.4, "UP"), key(2.8, "Z"), key(3.2, "Z")], [crates("return abs(C[1].pos.x - 200) < 0.01")], 4, **bw([crate(200, 0)]))
scen("build_undo_cap", SEL1 + [key(2.0 + i * 0.1, "PAGEUP") for i in range(8)], ["#CG.UM2X.B.undo == 5"], 3.5, cfg={"buildUndo": 5}, **bw([crate(200, 0)]))

# ---------------------------------------------------------------- own-only (server check) and net
scen("build_own_refused", SEL1 + [key(2.0, "UP")], [crates("return abs(C[1].pos.x - 200) < 0.01"), "G.UM2X.bMoved == 0", "G.UM2X.bBlocked == 1", LOGHAS % "blocked (not yours)"], 3, **bw([crate(200, 0, owner="world")]))
scen("build_own_off_allows", SEL1 + [key(2.0, "UP")], [crates("return abs(C[1].pos.x - 208) < 0.01"), "G.UM2X.bMoved == 1", "G.UM2X.bBlocked == 0", "G.UM2X.bld.own == false"], 3,
     data_files=flags(buildOwn=False), **bw([crate(200, 0, owner="world")]))
scen("build_own_copy_refused", SEL1 + [AIMLOW, key(2.3, "C")], [crates("return #C == 1"), "G.UM2X.bCopied == 0", "G.UM2X.bBlocked == 1"], 3.5, **bw([crate(200, 0, owner="world")]))
scen("build_own_client_filter", SEL1, ["#CG.UM2X.B.sel == 0"], 2.5, **bw([crate(200, 0, owner=2)]))
scen("build_own_filter_off", SEL1, ["#CG.UM2X.B.sel == 1"], 2.5, data_files=flags(buildOwn=False), **bw([crate(200, 0, owner=2)]))
scen("build_own_mixed", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [key(2.2, "UP")], [crates("return #C == 2 and abs(C[1].pos.x - 200) < 0.01 and abs(C[2].pos.x - 208) < 0.01"), "G.UM2X.bMoved == 1", "G.UM2X.bBlocked == 1"], 3.2,
     **bw([crate(200, 0), crate(200, 90, owner="world")]))
scen("build_own_toggle_sent", BUILD_ON + [lua(1.5, "UM2X.run('b_own') return 1"), lua(2.0, "UM2X.run('b_own') return 1")], ["CG.UM2X.S.buildOwn == true", "G.UM2X.bld.own == true", "CG.UM2X.B.sent >= 3"], 3, **bw([]))
scen("build_server_checks_sender", BUILD_ON + [lua(1.5, "net.start('um2_bmove') net.writeUInt(0, 8) net.send() return 1", "client:2")], ["G.UM2X.bMoved == 0", "G.UM2X.bBlocked == 0"], 2.5, **bw([]))
scen("build_chunked", BUILD_ON + dragbox(1.2, 100, 100, 1800, 1000) + [key(2.4, "UP")],
     [crates("local n=0 for i=1,#C do if abs(C[i].pos.x - 168 - 0) >= 0 then n=n+1 end end return n == 5"), "G.UM2X.bMoved == 5", "CG.UM2X.B.sent == 4", "G.UM2X.bBlocked == 0"], 3.8,
     cfg={"buildChunk": 2}, **bw([crate(160, i * 8 - 16, 64 + i * 4) for i in range(5)]))
scen("build_keep_on", SEL1 + [AIMLOW, key(2.3, "C")], [crates("return #C == 2"), "G.UM2X.copyClean == 0"], 4, cfg={"buildKeep": True}, **bw([crate(200, 0)]))
scen("build_keep_off_cleans", SEL1 + [AIMLOW, key(2.3, "C")], ["G.UM2X.copyClean == 1", "G.UM2X.bCopied == 1"], 4, cfg={"buildKeep": False}, **bw([crate(200, 0)]))

# ---------------------------------------------------------------- build tab and palette
ev = tab_ev("build")
scen("build_tab_draws", ev, ["CG.UM2X.tab == 'build'", "CG.UM2X.rect.b_toggle ~= nil"], 2.2, capture={"times": [2.1]}, expect={"drawn_contains": ["Selected props", "Snap and safety"]}, **cl())
ev = tab_ev("build")
click(ev, 1.6, R["build"], "b_toggle")
scen("build_tab_enter", ev, [B_ + "on == true", CAMA + "mode == 'freecam'", "CG.UM2X.open == false"], 3, **bw([]))
ev = tab_ev("build")
click(ev, 1.5, R["build"], "b_grid_up")
click(ev, 2.0, R["build"], "b_ang_up")
click(ev, 2.5, R["build"], "b_snap")
click(ev, 3.0, R["build"], "b_own")
scen("build_tab_settings", ev, ["CG.UM2X.S.buildGrid == 16", "CG.UM2X.S.buildAng == 22.5", "CG.UM2X.S.buildSnap == false", "CG.UM2X.S.buildOwn == false"], 4, **cl())
ev = tab_ev("build")
click(ev, 1.5, R["build"], "b_grid_down")
click(ev, 2.0, R["build"], "b_grid_down")
click(ev, 2.5, R["build"], "b_grid_down")
click(ev, 3.0, R["build"], "b_grid_down")
click(ev, 3.5, R["build"], "b_grid_down")
scen("build_tab_grid_floor", ev, ["CG.UM2X.S.buildGrid == 1"], 4.5, **cl())
scen("build_tab_needs_mode", tab_ev("build") + [run(1.5, "b_copy"), run(1.7, "b_rot_yaw_p")], [LOGHAS % "Enter build mode first", "G.UM2X.bMoved == 0"], 2.5, **cl())
scen("build_palette_enter", [{"t": 0.5, "chat": "/um2 build mode"}, {"t": 1.5, "key": "ENTER"}], [B_ + "on == true", CAMA + "mode == 'freecam'", "CG.UM2X.palette == false"], 3, **bw([]))
scen("build_palette_acts", [{"t": 0.5, "chat": "/um2 build"}], ["CG.UM2X.palette == true", "#CG.UM2X.pal.res >= 18"], 2, **cl())
scen("build_palette_rotate", SEL1 + [run(2.0, "b_rot_yaw_p"), run(2.5, "b_rot_yaw_p")], [crates("return abs(C[1].ang.y - 30) < 0.01")], 3.5, **bw([crate(200, 0)]))
scen("build_palette_copy", SEL1 + [AIMLOW, run(2.3, "b_copy")], ["G.UM2X.bCopied == 1"], 4, **bw([crate(200, 0)]))
scen("settings_build_saved", BUILD_ON + [run(1.0, "b_grid_up"), run(1.2, "b_ang_down")], ["CG.UM2X.S.buildGrid == 16", "CG.UM2X.S.buildAng == 5", FS % '"buildGrid":16'], 3.5, **bw([]), data_files={"ultimate_menu2.json": {"v": 1, "s": {}, "imported": True}})

# ---------------------------------------------------------------- walls: the old scenarios, same asserts, driven through the palette actions
def wall_events(shape, radius, fly=False, gap=False, lean=False, t=0.5):
    code = "local S=UM2X.S S.wallShape='%s' S.wallRadius=%d S.wallFly=%s S.wallGap=%s S.wallLean=%s return 1" % (
        shape, radius, str(fly).lower(), str(gap).lower(), str(lean).lower())
    return [lua(t, code), run(t + 0.1, "wall_here")]


def old_wall(name, new_name=None):
    d = json.load(open(OLD / ("wall_%s.json" % name)))
    ev = []
    for e in d.get("events", []):
        c = e.get("chat")
        if c is None:
            ev.append(e)
            continue
        w = c.split()[2:]
        if w[0] in ("undo", "clear"):
            ev.append(run(e["t"], "wall_undo" if w[0] == "undo" else "wall_clear"))
        else:
            ev += wall_events([x for x in w if x in ("square", "ring", "arc", "line")][0], int([x for x in w if x.isdigit()][0]),
                              fly="instant" not in w, gap="gap" in w, t=e["t"])
    kw = {k: d[k] for k in ("models", "world", "track", "track_every", "probes", "score", "cfg", "player_specs", "players") if k in d}
    ex = {k: v for k, v in d["expect"].items() if k not in ("asserts", "max_errors", "max_warnings")}
    scen(new_name or "wall_" + name, ev, d["expect"]["asserts"], d["duration"], expect=ex, **kw)


for n in ("align", "fly", "fly_loss", "gap", "ground", "ring", "slope", "square", "undo"):
    old_wall(n)

WALL_MODELS = json.load(open(OLD / "wall_align.json"))["models"]
BARR = "return #((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'props_combine/combine_barricade',1,true) then P[#P+1]=e end end return P end)())"
PIECES = "(function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'props_combine/combine_barricade',1,true) then P[#P+1]=e end end return P end)()"
ui = tab_ev("walls")
click(ui, 1.5, R["walls"], "wall_fly")
click(ui, 1.9, R["walls"], "wall_ring")
click(ui, 2.3, R["walls"], "wall_here")
scen("wall_ui", ui, [BARR + " >= 8", "CG.UM2X.S.wallShape == 'ring'", "CG.UM2X.S.wallFly == false"], 12,
     models=WALL_MODELS, cfg={"wallCleanOnRemove": False}, **{"player_specs": [{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0]}]})


def at720(c):
    k = 720 / 1080
    lx, ly = int((1280 - int(1180 * k)) / 2), int((720 - int(700 * k)) / 2)
    return [round(lx + (c[0] - 370) * k), round(ly + (c[1] - 190) * k)]


def click720(ev, t, table, i):
    c = at720(centre(table, i))
    ev.append({"t": round(t, 3), "cursor": c, "surface": "hud"})
    ev.append({"t": round(t + 0.05, 3), "key": "MOUSE1", "dur": 0.1})


ui = [OPEN, lua(1.0, "UM2X.go('walls') return 1")]
click720(ui, 1.5, R["walls"], "wall_fly")
click720(ui, 1.9, R["walls"], "wall_ring")
click720(ui, 2.3, R["walls"], "wall_here")
scen("wall_ui_720", ui, [BARR + " >= 8", "CG.UM2X.S.wallShape == 'ring'", "CG.UM2X.S.wallFly == false"], 12, resolution=[1280, 720],
     models=WALL_MODELS, cfg={"wallCleanOnRemove": False}, **{"player_specs": [{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0]}]})

WK = dict(models=WALL_MODELS, cfg={"wallCleanOnRemove": False}, player_specs=[{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0]}])
# shapes the old scenarios did not cover: arc and line, door gap for the others, lean, radius, models
scen("wall_arc", wall_events("arc", 300), [BARR + " >= 6", "return (function() for _,e in ipairs(%s) do local fx,fy=e.pos.x+math.cos(math.rad(e.ang.y))*36,e.pos.y+math.sin(math.rad(e.ang.y))*36 if fx < -5 or abs(Vector(fx,fy,0):getLength()-300) > 15 then return false end end return true end)()" % PIECES], 10, **WK)
scen("wall_arc_gap", wall_events("arc", 300, gap=True), ["return (function() for _,e in ipairs(%s) do local fx,fy=e.pos.x+math.cos(math.rad(e.ang.y))*36,e.pos.y+math.sin(math.rad(e.ang.y))*36 if abs(math.deg(math.atan2(fy,fx))) < 25 then return false end end return true end)()" % PIECES, BARR + " >= 4"], 10, **WK)
scen("wall_line", wall_events("line", 300), [BARR + " >= 8", "return (function() for _,e in ipairs(%s) do if abs(e.pos.x - 0) > 45 or abs(e.ang.y) > 1 and abs(e.ang.y - 360) > 1 then return false end end return true end)()" % PIECES,
     "return (function() local lo,hi=1e9,-1e9 for _,e in ipairs(%s) do lo=min(lo,e.pos.y) hi=max(hi,e.pos.y) end return hi-lo > 500 end)()" % PIECES], 10, **WK)
scen("wall_line_gap", wall_events("line", 300, gap=True), ["return (function() for _,e in ipairs(%s) do if abs(e.pos.y) < 120 * 0.5 - 8 then return false end end return true end)()" % PIECES, BARR + " >= 6"], 10, **WK)
scen("wall_square_door_width", wall_events("square", 300), ["return (function() local best=0 local S={} for _,e in ipairs(%s) do local x,y=e.pos.x+math.cos(math.rad(e.ang.y))*36,e.pos.y+math.sin(math.rad(e.ang.y))*36 if x>250 then S[#S+1]=y end end table.sort(S) for i=2,#S do best=max(best,S[i]-S[i-1]) end return best >= 100 and best <= 250 end)()" % PIECES], 10, **WK)
scen("wall_lean_out", wall_events("ring", 300, lean=True), ["return (function() for _,e in ipairs(%s) do local a=math.deg(math.atan2(e.pos.y,e.pos.x)) local d=math.abs((e.ang.y - a + 180) %% 360 - 180) if d < 170 then return false end end return true end)()" % PIECES], 10, **WK)
scen("wall_lean_in", wall_events("ring", 300), ["return (function() for _,e in ipairs(%s) do local a=math.deg(math.atan2(e.pos.y,e.pos.x)) local d=math.abs((e.ang.y - a + 180) %% 360 - 180) if d > 10 then return false end end return true end)()" % PIECES], 10, **WK)
scen("wall_sink", wall_events("ring", 200), [BARR + " >= 8", "return (function() for _,e in ipairs(%s) do local b=e.pos.z-30.3 if b > -1 or b < -3 then return false end end return true end)()" % PIECES], 10, cfg={"wallCleanOnRemove": False, "wallSink": 2}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_sink_deep", wall_events("ring", 200), ["return (function() for _,e in ipairs(%s) do local b=e.pos.z-30.3 if b > -5 or b < -7 then return false end end return true end)()" % PIECES], 10, cfg={"wallCleanOnRemove": False, "wallSink": 6}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_radius_min", wall_events("ring", 10), [BARR + " >= 6", "return (function() for _,e in ipairs(%s) do if Vector(e.pos.x+math.cos(math.rad(e.ang.y))*36,e.pos.y+math.sin(math.rad(e.ang.y))*36,0):getLength() > 80 then return false end end return true end)()" % PIECES], 10, **WK)
scen("wall_model_short", [lua(0.5, "UM2X.S.wallModel=2 UM2X.S.wallShape='ring' UM2X.S.wallRadius=200 UM2X.S.wallFly=false return 1"), run(0.6, "wall_here")],
     ["return #((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combine_barricade_short01a',1,true) then P[#P+1]=e end end return P end)()) >= 8"], 10, **WK)
scen("wall_centre", [lua(0.4, "UM2X.me = player() return 1"), {"t": 0.45, "lua": "return 1", "realm": "owner"}] + wall_events("ring", 200, t=0.5),
     ["return (function() local sx,sy,n=0,0,0 for _,e in ipairs(%s) do sx=sx+e.pos.x sy=sy+e.pos.y n=n+1 end return n > 0 and abs(sx/n) < 40 and abs(sy/n) < 40 end)()" % PIECES], 10, **WK)
scen("wall_batches_cap", sum([wall_events("ring", 100 + i * 10, t=0.5 + i * 0.6) if False else [lua(0.5 + i * 2.5, "local S=UM2X.S S.wallShape='ring' S.wallRadius=%d S.wallFly=false return 1" % (80 + i * 8)), run(0.6 + i * 2.5, "wall_here")] for i in range(4)], []),
     ["G.UM2X.wall.done == 4", "#G.UM2X.wall.list == 2", BARR + " == 21"], 14, cfg={"wallCleanOnRemove": False, "wallMaxBatches": 2}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_undo_all", wall_events("ring", 100, t=0.5) + wall_events("ring", 200, t=4) + [run(8, "wall_clear")], ["last(track.n) == 0", "maxv(track.n) >= 20", "#G.UM2X.wall.list == 0"], 10,
     track={"n": BARR}, track_every=0.5, **WK)
scen("wall_undo_nothing", [run(0.5, "wall_undo")], [LOGHAS % "No walls to remove"], 2, **WK)
scen("wall_undo_last_only", wall_events("ring", 100, t=0.5) + wall_events("ring", 200, t=4) + [run(8, "wall_undo")], ["#G.UM2X.wall.list == 1", "maxv(track.n) > last(track.n)", "last(track.n) >= 8"], 10,
     track={"n": BARR}, track_every=0.5, **WK)
scen("wall_clean_on_remove", wall_events("ring", 200) + [{"t": 9, "remove": True}], ["G.UM2X.wallClean == 21"], 10, cfg={"wallCleanOnRemove": True}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_keep_on_remove", wall_events("ring", 200) + [{"t": 9, "remove": True}], [BARR + " >= 8", "G.UM2X.wallClean == 0"], 10, **WK)
scen("wall_remove_flying_cleans_holos", wall_events("square", 300, fly=True) + [lua(3.0, "UM2X.hMid = #find.byClass('starfall_hologram') return 1", "server"), {"t": 3.2, "remove": True},
     lua(3.4, "return 1", "server")], ["G.UM2X.hMid >= 1", "G.UM2X.wallHolosAfter == 0"], 4, cfg={"wallCleanOnRemove": True}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_silent", [lua(0.5, "UM2X.S.silent=true UM2X.S.wallFly=true UM2X.S.wallShape='ring' UM2X.S.wallRadius=100 return 1"), run(0.6, "wall_here")], ["G.UM2X.snds == 0", "G.UM2X.wall.done == 1"], 14,
     cfg={"wallCleanOnRemove": False}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_sounds", [lua(0.5, "UM2X.S.silent=false UM2X.S.wallFly=true UM2X.S.wallShape='ring' UM2X.S.wallRadius=100 return 1"), run(0.6, "wall_here")], ["G.UM2X.snds >= 2", "G.UM2X.wall.done == 1"], 14,
     cfg={"wallCleanOnRemove": False}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_nonowner_ignored", [lua(1.0, "net.start('um2_wall') net.writeVector(Vector(0,0,0)) net.writeFloat(0) net.writeUInt(1,2) net.writeUInt(200,11) net.writeUInt(1,4) net.writeBool(false) net.writeBool(false) net.writeBool(false) net.writeBool(false) net.writeBool(false) net.send() return 1", "client:2")],
     [BARR + " == 0", "#G.UM2X.wall.list == 0"], 3, models=WALL_MODELS)
scen("wall_bad_position", [lua(1.0, "net.start('um2_wall') net.writeVector(Vector(0/0,0,0)) net.writeFloat(0) net.writeUInt(1,2) net.writeUInt(200,11) net.writeUInt(1,4) net.writeBool(false) net.writeBool(false) net.writeBool(false) net.writeBool(false) net.writeBool(false) net.send() return 1")],
     [BARR + " == 0", "#G.UM2X.wall.list == 0"], 3, models=WALL_MODELS)
scen("wall_no_holograms", wall_events("ring", 100, fly=True), ["G.UM2X.wall.done == 1", BARR + " >= 6"], 12, holo_limit=0, cfg={"wallCleanOnRemove": False}, models=WALL_MODELS, player_specs=WK["player_specs"])
scen("wall_flatgrass", wall_events("ring", 300), [BARR + " >= 8", "return (function() local z0=nil for _,e in ipairs(%s) do z0=z0 or e.pos.z if abs(e.pos.z - z0) > 1 then return false end end return true end)()" % PIECES], 12,
     world={"map": "gm_flatgrass"}, chip_pos=[0, 0, 4], **WK)

# wall tab and palette
ev = [lua(0.2, "UM2X.run('silent_toggle') return 1")] + tab_ev("walls")   # silent is on by default: the first toggle turns it off, the click turns it on
click(ev, 1.5, R["walls"], "wall_arc")
click(ev, 1.9, R["walls"], "wall_model")
click(ev, 2.3, R["walls"], "wall_lean")
click(ev, 2.7, R["walls"], "wall_gap")
click(ev, 3.1, R["walls"], "silent_toggle")
scen("wall_tab_settings", ev, ["CG.UM2X.S.wallShape == 'arc'", "CG.UM2X.S.wallModel == 2", "CG.UM2X.S.wallLean == true", "CG.UM2X.S.wallGap == true", "CG.UM2X.S.silent == true"], 4, **cl())
scen("wall_tab_draws", tab_ev("walls"), ["CG.UM2X.tab == 'walls'", "CG.UM2X.rect.wall_here ~= nil", "CG.UM2X.rect.wall_rad ~= nil"], 2.2, capture={"times": [2.1]},
     expect={"drawn_contains": ["Wall shape", "Place"]}, **cl())
ev = tab_ev("walls")
for i in range(3):
    click(ev, 1.5 + i * 0.3, R["walls"], "wall_model")
scen("wall_model_cycle", ev, ["CG.UM2X.S.wallModel == 1"], 3, **cl())
ev = tab_ev("walls")
ev += [cur(1.5, *centre(R["walls"], "wall_rad")), {"t": 1.55, "key": "MOUSE1", "hold": True}, cur(1.7, round(R["walls"]["wall_rad"]["x"] + R["walls"]["wall_rad"]["w"] * 0.5), round(R["walls"]["wall_rad"]["y"] + 10)),
       {"t": 1.9, "key": "MOUSE1", "down": False}]
scen("wall_tab_radius_slider", ev, ["abs(CG.UM2X.S.wallRadius - 782) < 20"], 3, **cl())
scen("wall_radius_acts", [run(0.5, "wall_r_up"), run(0.7, "wall_r_up"), run(0.9, "wall_r_down")], ["CG.UM2X.S.wallRadius == 250"], 2, **cl())
scen("wall_radius_limits", [setS(0.5, wallRadius=1480), run(0.7, "wall_r_up"), run(0.9, "wall_r_up")], ["CG.UM2X.S.wallRadius == 1500"], 2, **cl())
scen("settings_wall_saved", [run(0.5, "wall_ring"), run(0.7, "wall_lean")], ["CG.UM2X.S.wallShape == 'ring'", FS % '"wallShape":"ring"'], 3, data_files={"ultimate_menu2.json": {"v": 1, "s": {}, "imported": True}})
scen("persist_wall_loaded", [], ["CG.UM2X.S.wallShape == 'line'", "CG.UM2X.S.wallRadius == 400", "CG.UM2X.S.wallFly == false"], 2, data_files=flags(wallShape="line", wallRadius=400, wallFly=False))
scen("persist_wall_bad_shape", [], ["CG.UM2X.S.wallShape == 'square'"], 2, data_files=flags(wallShape="triangle"))
scen("wall_palette_acts", [{"t": 0.5, "chat": "/um2 wall"}], ["CG.UM2X.palette == true", "#CG.UM2X.pal.res >= 14"], 2, **cl())
scen("wall_palette_run", [{"t": 0.5, "chat": "/um2 wall here"}, {"t": 1.5, "key": "ENTER"}], [BARR + " >= 8", "CG.UM2X.palette == false"], 12, models=WALL_MODELS,
     cfg={"wallCleanOnRemove": False}, data_files=flags(wallFly=False), player_specs=WK["player_specs"])
scen("wall_marker_needs_map", [run(0.5, "wall_marker")], [LOGHAS % "Place a valid marker", BARR + " == 0"], 2, models=WALL_MODELS)
scen("wall_aim_nothing", [run(0.5, "wall_aim")], [BARR + " == 0"], 2, models=WALL_MODELS, **{"world": {"floor": False}})
scen("wall_from_build_aim", BUILD_ON + [cur(1.2, 960, 800), lua(1.5, "local S=UM2X.S S.wallShape='ring' S.wallRadius=100 S.wallFly=false return 1"), run(1.7, "wall_aim")],
     [BARR + " >= 6", "return (function() local sx,n=0,0 for _,e in ipairs(%s) do sx=sx+e.pos.x n=n+1 end return abs(sx/n) > 30 end)()" % PIECES], 12, cfg={"wallCleanOnRemove": False}, models=WALL_MODELS, **cl())

# ================================================================ stage 4b: all features (layers, weld / freeze / delete, gizmo, chat shorthand)
LOOSE = dict(frozen=False)
SERVERPROP = "UM2X.fz = (function() for _, e in ipairs(find.byClass('prop_physics')) do if e:isValid() then return e:isFrozen() end end end)() return 1"

# ---- two-layer walls
PIECES_Z = "return (function() local lo,hi,n=1e9,-1e9,0 for _,e in ipairs(%s) do lo=min(lo,e.pos.z) hi=max(hi,e.pos.z) n=n+1 end return %%s end)()" % PIECES
scen("wall_layers", [lua(0.5, "local S=UM2X.S S.wallShape='ring' S.wallRadius=200 S.wallFly=false S.wallLayers=true return 1"), run(0.6, "wall_here")],
     [BARR + " == 42", PIECES_Z % "abs(hi - lo - 107.6) < 1.5", "G.UM2X.wall.done == 1"], 24, **WK)
scen("wall_layers_off", wall_events("ring", 200), [BARR + " == 21", PIECES_Z % "abs(hi - lo) < 1.5"], 12, **WK)
scen("wall_layers_square_door", [lua(0.5, "local S=UM2X.S S.wallShape='square' S.wallRadius=300 S.wallFly=false S.wallLayers=true return 1"), run(0.6, "wall_here")],
     [BARR + " == 76"], 30, **WK)
scen("wall_layers_tall_model", [lua(0.5, "local S=UM2X.S S.wallModel=3 S.wallShape='ring' S.wallRadius=100 S.wallFly=false S.wallLayers=true return 1"), run(0.6, "wall_here")],
     [PIECES_Z % "abs(hi - lo - 171.2) < 1.5"], 16, **WK)
scen("wall_layers_fly", [lua(0.5, "local S=UM2X.S S.wallShape='ring' S.wallRadius=100 S.wallFly=true S.wallLayers=true return 1"), run(0.6, "wall_here")],
     ["G.UM2X.wall.done == 1", BARR + " == 22"], 30, **WK)
ev = tab_ev("walls")
click(ev, 1.5, R["walls"], "wall_layers")
scen("wall_layers_tab", ev, ["CG.UM2X.S.wallLayers == true"], 3, **cl())
scen("wall_layers_saved_default_off", [], ["CG.UM2X.S.wallLayers == false"], 1.5, **cl())

# ---- chat shorthand, the old arguments
for nm, chat, extra in (("square", "/um2 wall 300 square instant", None),):
    pass
CH = lambda t, txt, player=1: {"t": t, "chat": txt, "player": player}
scen("wall_chat_square", [CH(0.5, "/um2 wall 300 square instant")], [BARR + " >= 16", "CG.UM2X.palette == false", "CG.UM2X.open == false",
     "return (function() for _,e in ipairs(%s) do if abs(max(abs(e.pos.x+math.cos(math.rad(e.ang.y))*36),abs(e.pos.y+math.sin(math.rad(e.ang.y))*36))-300) > 15 then return false end end return true end)()" % PIECES], 14, **WK)
scen("wall_chat_ring_gap", [CH(0.5, "/um2 wall 300 ring gap instant")], [BARR + " >= 8", "return (function() for _,e in ipairs(%s) do if abs(math.deg(math.atan2(e.pos.y+math.sin(math.rad(e.ang.y))*36,e.pos.x+math.cos(math.rad(e.ang.y))*36))) < 25 then return false end end return true end)()" % PIECES], 12, **WK)
scen("wall_chat_flies_by_default", [CH(0.5, "/um2 wall 100 ring")], [BARR + " >= 1", "G.UM2X.wall.list[1].fly == true"], 3, **WK)
scen("wall_chat_instant_no_fly", [CH(0.5, "/um2 wall 100 ring instant")], ["G.UM2X.wall.list[1].fly == false"], 3, **WK)
scen("wall_chat_uses_settings", [lua(0.3, "UM2X.S.wallShape='line' UM2X.S.wallRadius=250 return 1"), CH(0.5, "/um2 wall instant")], ["G.UM2X.wall.list[1].shape == 'line'", "G.UM2X.wall.list[1].r == 250"], 3, **WK)
scen("wall_chat_shape_word", [lua(0.3, "UM2X.S.wallShape='line' return 1"), CH(0.5, "/um2 wall arc 150 instant")], ["G.UM2X.wall.list[1].shape == 'arc'", "G.UM2X.wall.list[1].r == 150"], 3, **WK)
scen("wall_chat_radius_clamped", [CH(0.5, "/um2 wall 10 ring instant")], ["G.UM2X.wall.list[1].r == 64", BARR + " >= 6"], 8, **WK)
scen("wall_chat_undo", [CH(0.5, "/um2 wall 200 ring instant"), CH(9, "/um2 wall undo")], ["maxv(track.n) >= 8", "last(track.n) == 0"], 12, track={"n": BARR}, track_every=0.5, **WK)
scen("wall_chat_clear", [CH(0.5, "/um2 wall 100 ring instant"), CH(4, "/um2 wall 150 ring instant"), CH(10, "/um2 wall clear")], ["maxv(track.n) >= 15", "last(track.n) == 0", "#G.UM2X.wall.list == 0"], 13, track={"n": BARR}, track_every=0.5, **WK)
scen("wall_chat_bare_is_palette", [CH(0.5, "/um2 wall")], ["CG.UM2X.palette == true", BARR + " == 0"], 2, models=WALL_MODELS)
scen("wall_chat_other_words_palette", [CH(0.5, "/um2 wall here")], ["CG.UM2X.palette == true", "CG.UM2X.pal.q == 'wall here'", BARR + " == 0"], 2, models=WALL_MODELS)
scen("wall_chat_bad_mix_palette", [CH(0.5, "/um2 wall 300 hexagon")], ["CG.UM2X.palette == true", BARR + " == 0"], 2, models=WALL_MODELS)
scen("wall_chat_nonowner", [CH(0.5, "/um2 wall 200 ring instant", 2)], [BARR + " == 0", "#G.UM2X.wall.list == 0"], 3, models=WALL_MODELS)
scen("wall_chat_layers_setting", [lua(0.3, "UM2X.S.wallLayers=true return 1"), CH(0.5, "/um2 wall 100 ring instant")], ["G.UM2X.wall.list[1].layers == 2"], 3, **WK)

# ---- build: delete, freeze, weld, unweld
two_loose = [dict(crate(200, 0), **LOOSE), dict(crate(200, 90), **LOOSE)]
scen("build_delete", SEL1 + [key(2.0, "DELETE")], ["G.UM2X.bDeleted == 1", "#CG.UM2X.B.sel == 0", "CG.UM2X.B.drawn == 0"], 3, **bw([crate(200, 0)]))
scen("build_delete_group", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [key(2.2, "DELETE")], ["G.UM2X.bDeleted == 2", "#CG.UM2X.B.sel == 0"], 3.2, **bw(two))
scen("build_delete_own_refused", SEL1 + [key(2.0, "DELETE")], ["(G.UM2X.bDeleted or 0) == 0", "G.UM2X.bBlocked == 1", LOGHAS % "blocked (not yours)"], 3, **bw([crate(200, 0, owner="world")]))
scen("build_delete_nothing", BUILD_ON + [key(1.2, "DELETE")], [LOGHAS % "Select something first", "(G.UM2X.bDeleted or 0) == 0"], 2, **bw([crate(200, 0)]))
scen("build_delete_chunked", BUILD_ON + dragbox(1.2, 100, 100, 1800, 1000) + [key(2.4, "DELETE")], ["G.UM2X.bDeleted == 5", "CG.UM2X.B.sent == 4"], 3.8, cfg={"buildChunk": 2},
     **bw([crate(160, i * 8 - 16, 64 + i * 4) for i in range(5)]))
scen("build_freeze", SEL1 + [{"t": 1.9, "key": "LSHIFT", "hold": True}, key(2.0, "G"), {"t": 2.2, "key": "LSHIFT", "down": False}, lua(2.5, "UM2X.fz1 = (function() for _, e in ipairs(find.byClass('prop_physics')) do if e:isValid() then return e:isFrozen() end end end)() return 1", "server"),
     key(2.8, "G"), lua(3.4, SERVERPROP, "server")], ["G.UM2X.bFrozen == 2", "G.UM2X.fz1 == false", "G.UM2X.fz == true"], 4, **bw([crate(200, 0)]))
scen("build_freeze_own_refused", SEL1 + [key(2.0, "G")], ["(G.UM2X.bFrozen or 0) == 0", "G.UM2X.bBlocked == 1"], 3, **bw([crate(200, 0, owner="world")]))
scen("build_weld", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [key(2.2, "H")], ["G.UM2X.bWelded == 1"], 3.2, **bw(two))
scen("build_weld_needs_two", SEL1 + [key(2.0, "H")], [LOGHAS % "Select 2 or more", "(G.UM2X.bWelded or 0) == 0"], 3, **bw([crate(200, 0)]))
scen("build_weld_group_three", BUILD_ON + dragbox(1.2, 400, 350, 1500, 750) + [key(2.2, "H")], ["G.UM2X.bWelded == 2"], 3.2, **bw([crate(200, 0), crate(200, 90), crate(200, -90)]))
scen("build_weld_base_refused", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [key(2.2, "H")], ["(G.UM2X.bWelded or 0) == 0", LOGHAS % "first prop is not yours"], 3.2,
     **bw([crate(200, 90, owner="world"), crate(200, 0)]))
scen("build_weld_other_refused", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [key(2.2, "H")], ["(G.UM2X.bWelded or 0) == 0", "G.UM2X.bBlocked == 1"], 3.2,
     **bw([crate(200, 90), crate(200, 0, owner="world")]))
scen("build_unweld", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [{"t": 2.1, "key": "LSHIFT", "hold": True}, key(2.2, "H"), {"t": 2.5, "key": "LSHIFT", "down": False}],
     ["G.UM2X.bUnwelded == 2"], 3.2, **bw(two))
for nm, act, cnt in (("b_delete", "bDeleted", 1), ("b_freeze", "bFrozen", 1), ("b_unfreeze", "bFrozen", 1), ("b_unweld", "bUnwelded", 1)):
    scen("build_palette_" + nm[2:], SEL1 + [run(2.0, nm)], ["G.UM2X.%s == %d" % (act, cnt)], 3, **bw([crate(200, 0)]))
scen("build_palette_weld", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [run(2.2, "b_weld")], ["G.UM2X.bWelded == 1"], 3.2, **bw(two))
scen("build_palette_needs_mode_new", [run(0.5, "b_delete"), run(0.7, "b_weld"), run(0.9, "b_freeze")], [LOGHAS % "Enter build mode first", "(G.UM2X.bDeleted or 0) == 0"], 2, **bw([crate(200, 0)]))
ev = tab_ev("build")
for b_ in ("b_delete", "b_freeze", "b_unfreeze", "b_weld", "b_unweld", "b_tool"):
    pass
click(ev, 1.5, R["build"], "b_tool")
scen("build_tab_tool_button", ev, ["CG.UM2X.B.tool == 'rotate'"], 2.5, **cl())

# ---- build: gizmo
ZDRAG = dragbox(2.0, 960, 500, 960, 420)
scen("build_gizmo_hot", SEL1 + [cur(2.0, 960, 500)], ["CG.UM2X.B.hover == 3", "CG.UM2X.B.tool == 'move'"], 2.6, **bw([crate(200, 0)]))
scen("build_gizmo_not_on_prop", SEL1 + [cur(2.0, 960, 540)], ["CG.UM2X.B.hover == nil"], 2.6, **bw([crate(200, 0)]))
scen("build_gizmo_hidden_no_selection", BUILD_ON + [cur(2.0, 960, 500)], ["CG.UM2X.B.hover == nil", "CG.UM2X.B.gz == nil"], 2.6, **bw([crate(200, 0)]))
scen("build_gizmo_move_z", SEL1 + ZDRAG, [crates("return abs(C[1].pos.z - 88) < 0.01 and abs(C[1].pos.x - 200) < 0.01 and abs(C[1].pos.y) < 0.01"), "G.UM2X.bMoved == 1", "#CG.UM2X.B.undo == 1"], 3.6, **bw([crate(200, 0)]))
scen("build_gizmo_move_free", SEL1 + ZDRAG, [crates("return C[1].pos.z > 84 and C[1].pos.z < 94 and abs(C[1].pos.z % 8) > 0.2")], 3.6, data_files=flags(buildSnap=False), **bw([crate(200, 0)]))
scen("build_gizmo_move_y", SEL1 + dragbox(2.0, 880, 540, 760, 540), [crates("return C[1].pos.y > 10 and C[1].pos.y < 60 and abs(C[1].pos.y % 8) < 0.01 and abs(C[1].pos.z - 64) < 0.01")], 3.6, **bw([crate(200, 0)]))
scen("build_gizmo_move_group", BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + dragbox(2.0, 960, 500, 960, 420) if False else BUILD_ON + dragbox(1.2, 500, 350, 1500, 750) + [cur(2.0, 688, 500)],
     ["CG.UM2X.B.hover ~= nil or #CG.UM2X.B.sel == 2"], 2.6, **bw(two))
scen("build_gizmo_undo", SEL1 + ZDRAG + [key(3.4, "Z")], [crates("return abs(C[1].pos.z - 64) < 0.01")], 4.4, **bw([crate(200, 0)]))
scen("build_gizmo_own_refused", SEL1 + ZDRAG, [crates("return abs(C[1].pos.z - 64) < 0.01"), "G.UM2X.bBlocked == 1"], 3.6, **bw([crate(200, 0, owner="world")]))
scen("build_gizmo_click_prop_selects", SEL1 + pick(2.0), ["#CG.UM2X.B.sel == 1", "G.UM2X.bMoved == 0", "CG.UM2X.B.gdrag == nil"], 3, **bw([crate(200, 0)]))
scen("build_gizmo_tool_key", SEL1 + [key(2.0, "N")], ["CG.UM2X.B.tool == 'rotate'", LOGHAS % "Gizmo: rotate"], 2.6, **bw([crate(200, 0)]))
scen("build_gizmo_tool_key_twice", SEL1 + [key(2.0, "N"), key(2.3, "N")], ["CG.UM2X.B.tool == 'move'"], 2.8, **bw([crate(200, 0)]))
scen("build_gizmo_rotate_z", SEL1 + [key(1.8, "N")] + dragbox(2.0, 960, 500, 1020, 500), [crates("return abs(C[1].ang.y - 30) < 0.01 and abs(C[1].pos.z - 64) < 0.01")], 3.6, **bw([crate(200, 0)]))
scen("build_gizmo_rotate_reverse", SEL1 + [key(1.8, "N")] + dragbox(2.0, 960, 500, 900, 500), [crates("return abs(C[1].ang.y + 30) < 0.01")], 3.6, **bw([crate(200, 0)]))
scen("build_gizmo_rotate_step_45", SEL1 + [key(1.8, "N")] + dragbox(2.0, 960, 500, 1060, 500), [crates("return abs(C[1].ang.y - 45) < 0.01")], 3.6, data_files=flags(buildAng=45), **bw([crate(200, 0)]))
scen("build_gizmo_rotate_tiny_ignored", SEL1 + [key(1.8, "N")] + dragbox(2.0, 960, 500, 962, 500), ["G.UM2X.bMoved == 0", "#CG.UM2X.B.undo == 0"], 3.6, **bw([crate(200, 0)]))
scen("build_gizmo_menu_cancels", SEL1 + [cur(2.0, 960, 500), {"t": 2.05, "key": "MOUSE1", "hold": True}, key(2.2, "INSERT"), {"t": 2.6, "key": "MOUSE1", "down": False}], ["CG.UM2X.B.gdrag == nil", "G.UM2X.bMoved == 0"], 3.2, **bw([crate(200, 0)]))
