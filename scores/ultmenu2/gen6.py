# Stage 6 scenarios: tab windows (pop out, drag, collapse, dock, z-order, pinned HUD, saving, idle tabs).
# exec'd by gen.py after gen5.py (helpers click/keys/scen/OPEN/R/W2/FS/lua/run/key/cur/flags/cl/tab_ev/cpu_samples/cpu_asserts/PUB/WK/BARR/WPN/LOGHAS are in scope).
R720 = json.load(open(D / "rects720.json"))
WN = "CG.UM2X.win."
WK6 = dict(WK)          # wall world: owner at the origin, no cleanup on remove
WINK = 0.75             # CFG.winScale
NOFLY = lua(0.2, "UM2X.S.wallFly = false return 1")


def rc(table, i):
    """centre of a rect from a dump (screen px)"""
    r = table[i]
    return r["x"] + r["w"] / 2, r["y"] + r["h"] / 2


def popxy(rects, tab, k=1.0):
    """tab strip pop-out button centre: right end of the tab, 10 design px in from the corner"""
    r = rects["tab_" + tab]
    return [round(r["x"] + r["w"] - 10 * k), round(r["y"] + 10 * k)]


def popclick(ev, t, tab, rects=None, k=1.0):
    p = popxy(rects or R["overview"], tab, k)
    ev += [cur(t, p[0], p[1]), key(t + 0.15, "MOUSE1", 0.1)]


def inwin(wx, wy, dx, dy, k=1.0):
    """screen point of the menu-design offset (dx, dy) (from the menu's top-left) inside a window whose top-left is (wx, wy)"""
    wk = k * WINK
    return [round(wx + dx * wk), round(wy + (dy - 14) * wk)]


def tpoint(wx, wy, table, i, k=1.0):
    """centre of rect i of a 1080p dump (menu at 370,190 and k=1), placed inside the window at (wx, wy)"""
    cx, cy = rc(table, i)
    return inwin(wx, wy, cx - 370, cy - 190, k)


def wbtn(wx, wy, which, k=1.0):
    """window title buttons: dock, collapse, close"""
    dx = {"dock": 1072, "col": 1124, "close": 1158}[which]
    return inwin(wx, wy, dx, 31, k)


def drag(ev, t, a, b):
    ev += [cur(t, a[0], a[1]), key(t + 0.1, "MOUSE1") | {"hold": True}, cur(t + 0.3, (a[0] + b[0]) // 2, (a[1] + b[1]) // 2),
           cur(t + 0.5, b[0], b[1]), key(t + 0.6, "MOUSE1") | {"down": False}]


def clickat(ev, t, p):
    ev += [cur(t, p[0], p[1]), key(t + 0.15, "MOUSE1", 0.1)]


def titlept(wx, wy, k=1.0):
    return [round(wx + 260), round(wy + 10 * k)]


W6 = {"cfg": {"wallCleanOnRemove": False}, "models": WALL_MODELS, "player_specs": [{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0]}]}
def cgt(expr, default="0"):
    """track expression on the owner client; the chip table does not exist before the first frame"""
    return "CG.UM2X and (%s) or %s" % (expr, default)


TRK = {"cur": cgt("CG.UM2X.cursor and 1 or 0"), "vis": cgt("CG.UM2X.win.vis.walls and 1 or 0"), "pa": cgt("CG.UM2X.win.pa", "1"), "menu": cgt("CG.UM2X.open and 1 or 0"),
       "wx": cgt("CG.UM2X.win.byKey.walls and CG.UM2X.win.byKey.walls.x or -1", "-2"), "wy": cgt("CG.UM2X.win.byKey.walls and CG.UM2X.win.byKey.walls.y or -1", "-2")}
OKS = "return (function() local ok=false for i=1,#track.vis do if %s then ok=true end end return ok end)()"


def detach_scen(name, res, k, rects):
    """pop Walls out, drag it, close the menu (the window stays, no cursor), hold the pin key, click 'Wall here' in it, Dock"""
    wx0, wy0 = 40, 90
    ev = [NOFLY, OPEN]
    popclick(ev, 1.0, "walls", rects, k)
    a = titlept(wx0, wy0, k)
    b = [a[0] + 100, a[1] + 100] if res[0] < 1900 else [a[0] + 200, a[1] + 200]
    drag(ev, 1.6, a, b)
    fx, fy = wx0 + b[0] - a[0], wy0 + b[1] - a[1]
    ev += [cur(2.4, res[0] - 100, res[1] - 80), key(2.6, "INSERT"), key(3.2, "LALT") | {"hold": True}]
    clickat(ev, 3.4, tpoint(fx, fy, R["walls"], "wall_here", k))
    clickat(ev, 4.6, wbtn(fx, fy, "dock", k))
    ev.append(key(5.4, "LALT") | {"down": False})
    scen(name, ev, ["CG.UM2X.open == true", WN + "byKey.walls == nil", WN + "vis.walls == true",
         OKS % "track.vis[i]==1 and track.menu[i]==0 and track.cur[i]==0 and track.wx[i]==%d" % fx,
         OKS % "track.vis[i]==1 and track.menu[i]==0 and track.cur[i]==1",
         OKS % "track.menu[i]==0 and track.cur[i]==0 and track.pa[i] < 0.8 and track.wx[i]==%d" % fx,
         "maxv(track.wx) == %d and maxv(track.wy) == %d" % (fx, fy), BARR + " >= 8"], 11,
         resolution=res, track=TRK, track_every=0.1, expect={"no_layout": True, "drawn_contains": ["Wall shape"]}, **W6)


detach_scen("win_detach", [1920, 1080], 1.0, R["overview"])
detach_scen("win_detach_720", [1280, 720], 720 / 1080, R720)

# ---------------------------------------------------------------- z-order: only the topmost layer under the cursor gets input
A_PT = tpoint(40, 90, R["travel"], "wp_here")
ev = [OPEN]
popclick(ev, 1.0, "travel")                  # A: travel window at (40, 90)
ev.append(run(1.6, "pop_overview"))          # B: overview window at (76, 126) (its strip button sits under A, so the palette action opens it)
drag(ev, 2.2, titlept(76, 126), [360, 210])  # B now at (100, 200) and covers A's "Waypoint here" button
clickat(ev, 3.0, A_PT)                       # click in the overlap: B is on top, A's button must not fire
ev.append(lua(3.5, "UM2X.wp1 = (function() local n = 0 for _, l in pairs(UM2X.D.maps) do n = n + #l end return n end)() return 1"))
clickat(ev, 3.8, [300, 100])                 # A's title: A comes to the front
clickat(ev, 4.4, A_PT)                       # now the same click hits A
ev.append(lua(4.9, "UM2X.zTop = UM2X.win.z[#UM2X.win.z].key return 1"))
scen("win_stack", ev, ["CG.UM2X.wp1 == 0", WPN + " == 1", "CG.UM2X.zTop == 'travel'",
     WN + "byKey.overview.x == 100 and " + WN + "byKey.overview.y == 200"], 6, expect={"no_layout": True}, **w2())

# the menu is a layer too: a window over the menu takes the click; raise the menu and it takes it back
ev = [OPEN, run(0.8, "pop_server")]
tp = rc(R["overview"], "tab_players")
clickat(ev, 1.5, [round(tp[0]), round(tp[1])])
ev.append(lua(2.1, "UM2X.m1 = UM2X.tab return 1"))
ts = rc(R["overview"], "tab_settings")
clickat(ev, 2.4, [round(ts[0]), round(ts[1])])      # outside the window: the menu answers and comes to the front
ev.append(lua(3.0, "UM2X.m2 = UM2X.tab return 1"))
clickat(ev, 3.3, [round(tp[0]), round(tp[1])])      # same spot as the first click, now the menu is on top
scen("win_stack_menu", ev, ["CG.UM2X.m1 == 'overview'", "CG.UM2X.m2 == 'settings'", "CG.UM2X.tab == 'players'", WN + "z[#" + WN + "z] == " + WN + "menuE"], 4.5, **w2())

# ---------------------------------------------------------------- pinned windows: no cursor, no input, hidden by camera modes
ev = [NOFLY]
clickat(ev, 1.5, tpoint(40, 90, R["walls"], "wall_here"))   # menu closed, pin key not held: the click must go nowhere
scen("win_pin_noinput", ev, [BARR + " == 0", "CG.UM2X.cursor == false", WN + "vis.walls == true", "#CG.UM2X.log == 1"], 4, data_files=flags(wins="walls,40,90,0"),
     expect={"drawn_contains": ["Wall shape"]}, **W6)
scen("win_pin_off", [OPEN] + [cur(1.0, round(rc(R["overview"], "tab_walls")[0]), round(rc(R["overview"], "tab_walls")[1])), key(1.1, "MOUSE1", 0.1)],
     ["CG.UM2X.open == true", "CG.UM2X.tab == 'walls'", WN + "vis.walls == true", "CG.UM2X.S.pinShow == false", "CG.UM2X.rect.wall_here ~= nil",
      "CG.UM2X.rect.ph_dock == nil", "CG.UM2X.rect.wx_walls == nil"], 3, data_files=flags(wins="walls,40,90,0", pinShow=False), **w2())
TRK2 = {"vis": cgt("CG.UM2X.win.vis.walls and 1 or 0"), "mode": cgt("CG.UM2X.cam.mode == 'freecam' and 1 or 0"), "shown": cgt("CG.UM2X.win.shown", "-1")}
scen("win_hidden_freecam", [key(1.0, "F"), key(2.5, "X")],
     [OKS % "track.mode[i]==1 and track.vis[i]==0 and track.shown[i]==0", OKS % "track.mode[i]==0 and track.vis[i]==1 and track.t[i] > 3",
      "CG.UM2X.cursor == false"], 4.5, track=TRK2, track_every=0.1, data_files=flags(wins="walls,40,90,0"), **cl())
scen("win_hidden_pod", [run(0.6, "cam_maphere"), cur(1.5, 400, 900), key(1.6, "MOUSE1"), key(2.3, "SPACE")],
     [OKS % "track.map[i]==1 and track.vis[i]==0", OKS % "track.pod[i]==1 and track.vis[i]==0", OKS % "track.map[i]==0 and track.pod[i]==0 and track.vis[i]==1 and track.t[i] > 6",
      "G.UM2X.pods == 1", "CG.UM2X.cursor == false"], 9,
     track={"vis": cgt("CG.UM2X.win.vis.walls and 1 or 0"), "pod": cgt("CG.UM2X.cam.pod.on and 1 or 0"), "map": cgt("CG.UM2X.cam.mode == 'map' and 1 or 0")}, track_every=0.1,
     data_files=flags(wins="walls,40,90,0"), **w2())

# ---------------------------------------------------------------- window buttons, limits, placeholder, clamp
ev = [OPEN]
popclick(ev, 1.0, "walls")
clickat(ev, 1.8, wbtn(40, 90, "col"))
ev.append(lua(2.4, "UM2X.c1 = UM2X.win.byKey.walls.col UM2X.c1r = UM2X.rect.wall_here == nil UM2X.c1v = UM2X.win.vis.walls == nil return 1"))
clickat(ev, 2.6, wbtn(40, 90, "col"))
ev.append(lua(3.2, "UM2X.c2 = UM2X.win.byKey.walls.col UM2X.c2r = UM2X.rect.wall_here ~= nil return 1"))
clickat(ev, 3.4, wbtn(40, 90, "close"))
scen("win_collapse_close", ev, ["CG.UM2X.c1 == true", "CG.UM2X.c1r == true", "CG.UM2X.c1v == true", "CG.UM2X.c2 == false", "CG.UM2X.c2r == true",
     WN + "byKey.walls == nil", WN + "n == 0", "CG.UM2X.tab == 'overview'", "CG.UM2X.open == true", "CG.UM2X.S.wins == ''"], 4.5, **w2())
scen("win_max", [run(1.0, "pop_players"), run(1.2, "pop_server"), run(1.4, "pop_chips")],
     [WN + "n == 2", LOGHAS % "Max 2 windows", WN + "byKey.chips == nil", "CG.UM2X.S.wins:find('chips', 1, true) == nil"], 2.5, cfg={"maxDetached": 2}, **w2())
ev = [OPEN]
c = R["overview"]["pop_card"]
clickat(ev, 1.0, [round(c["x"] + c["w"] / 2), round(c["y"] + c["h"] / 2)])
drag(ev, 1.3, titlept(40, 90), [1295, 510])   # move the window off the menu so its placeholder can be clicked
ev.append(lua(2.2, "UM2X.p1 = UM2X.rect.ph_dock ~= nil and UM2X.rect.pop_card == nil and UM2X.rect.open_settings ~= nil return 1"))
clickat(ev, 2.6, [452, 365])
scen("win_placeholder", ev, ["CG.UM2X.p1 == true", WN + "byKey.overview == nil", "CG.UM2X.rect.ph_dock == nil", "CG.UM2X.rect.pop_card ~= nil",
     "CG.UM2X.tab == 'overview'", "CG.UM2X.S.wins == ''"], 3.5, expect={"no_layout": True}, **w2())
ev = [OPEN]
popclick(ev, 1.0, "players")
drag(ev, 1.6, titlept(40, 90), [1890, 1060])
scen("win_clamp_drag", ev, [WN + "byKey.players.x == 1035", WN + "byKey.players.y == 582", "CG.UM2X.S.wins == 'players,1035,582,0'"], 3, expect={"no_layout": True}, **w2())

# ---------------------------------------------------------------- palette, settings toggle, profiles
scen("win_palette_pop", [{"t": 0.5, "chat": "/um2 pop out walls"}, key(1.5, "ENTER")], [WN + "byKey.walls ~= nil", "CG.UM2X.palette == false", "CG.UM2X.S.wins == 'walls,40,90,0'"], 3, **w2())
scen("win_palette_dock", [{"t": 0.5, "chat": "/um2 dock walls"}, key(1.5, "ENTER")], [WN + "byKey.walls == nil", "CG.UM2X.tab == 'walls'", "CG.UM2X.open == true", "CG.UM2X.S.wins == ''"], 3,
     data_files=flags(wins="walls,40,90,0"), **w2())
scen("win_palette_actions", [], ["#CG.UM2X.acts >= 26", "return (function() local n = 0 for _, id in ipairs(CG.UM2X.acts) do if id:sub(1, 4) == 'pop_' or id:sub(1, 5) == 'dock_' then n = n + 1 end end return n == 26 end)()"], 1.5, **w2())
ev = [OPEN]
clickat(ev, 1.0, [round(rc(R["overview"], "tab_settings")[0]), round(rc(R["overview"], "tab_settings")[1])])
clickat(ev, 1.8, [round(rc(R["settings"], "set_pinShow")[0]), round(rc(R["settings"], "set_pinShow")[1])])
scen("win_pinshow_toggle", ev, ["CG.UM2X.S.pinShow == false", WN + "vis.walls == nil", WN + "shown == 0", "CG.UM2X.S.wins == 'walls,40,90,0'"], 3,
     data_files=flags(wins="walls,40,90,0"), **w2())
scen("win_pinshow_palette", [OPEN, run(1.0, "set_pinShow"), run(1.6, "set_pinShow")], ["CG.UM2X.S.pinShow == true", WN + "vis.walls == true"], 2.5,
     data_files=flags(wins="walls,40,90,0"), **w2())
scen("win_profile", [run(0.8, "pop_walls"), run(1.0, "pop_chips"), run(1.2, "prof_save_1"), run(1.6, "dock_walls"), run(1.8, "dock_chips"), lua(2.0, "UM2X.go('overview') return 1"),
     run(2.2, "prof_load_1"), lua(2.4, "UM2X.w1 = UM2X.S.wins return 1"), run(2.6, "prof_defaults")],
     ["CG.UM2X.w1 == 'walls,40,90,0;chips,76,126,0'", "CG.UM2X.S.wins == ''", WN + "n == 0"], 3.2, **w2())

# ---------------------------------------------------------------- saving (fake file system wrapper) and loading
WINS_SAVED = "players,900,90,0;chips,376,386,1"
ev = [OPEN]
popclick(ev, 1.0, "players")
drag(ev, 1.6, titlept(40, 90), [1160, 100])                     # players at (900, 90)
popclick(ev, 2.6, "chips")                                      # chips opens at (76, 126)
drag(ev, 3.2, titlept(76, 126), [636, 396])                     # and moves to (376, 386)
clickat(ev, 4.2, wbtn(376, 386, "col"))                         # collapsed
scen("settings_win_saved", ev, ["CG.UM2X.S.wins == '%s'" % WINS_SAVED, FS % ('"wins":"%s"' % WINS_SAVED), "CG.UM2X.saves >= 1"], 8, **w2())
scen("persist_win_load", [], [WN + "byKey.players.x == 900 and " + WN + "byKey.players.y == 90 and " + WN + "byKey.players.col == false",
     WN + "byKey.chips.x == 376 and " + WN + "byKey.chips.y == 386 and " + WN + "byKey.chips.col == true",
     WN + "z[2] == " + WN + "byKey.players and " + WN + "z[3] == " + WN + "byKey.chips",
     WN + "vis.players == true and " + WN + "vis.chips == nil and CG.UM2X.open == false", WN + "pa > 0.7"], 6,
     data_files=flags(wins=WINS_SAVED), **w2())
scen("persist_win_clamp_720", [], [WN + "byKey.players.x == 690", WN + "byKey.players.y == 388", WN + "byKey.chips.x == 0"], 3, resolution=[1280, 720],
     data_files=flags(wins="players,1700,900,0;chips,-50,10,1"), **w2())
scen("persist_win_junk", [], [WN + "n == 1", WN + "byKey.walls ~= nil", WN + "byKey.walls.x == 40"], 2,
     data_files=flags(wins="nope,1,2,0;walls,40,90,0;walls,1,1,0;players,x,5,0;;"), **w2())

# ---------------------------------------------------------------- server stream and idle tabs
TRK3 = {"mask": "G.UM2X and G.UM2X.mask or 0", "sent": "G.UM2X and G.UM2X.sent or 0", "got": cgt("CG.UM2X.ch.total or 0"), "net": "net"}
scen("win_server_idle", [run(4.5, "pop_chips"), lua(8.0, "local w = UM2X.win.byKey.chips if w then w.fclose() end return 1")],
     ["return (function() for i=1,#track.t do if track.t[i] < 4.4 and (track.mask[i] ~= 0 or track.sent[i] ~= 0 or track.got[i] ~= 0) then return false end end return true end)()",
      "return (function() local a,b for i=1,#track.t do if track.t[i] >= 3 and not a then a = track.net[i] end if track.t[i] <= 4.4 then b = track.net[i] end end return a == b end)()",
      "return (function() for i=1,#track.t do if track.t[i] >= 5 and track.t[i] <= 8 and track.got[i] > 0 and track.mask[i] == 3 then return true end end return false end)()",
      WN + "vis.chips == nil", "G.UM2X.mask == 0", "G.UM2X.streaming == false"], 11, track=TRK3, track_every=0.25, **w2())
scen("win_az_stats", [], [WN + "vis.antiz == true", "CG.UM2X.open == false", "G.UM2X.streaming == true", "CG.UM2X.az.got >= 1"], 5,
     data_files=flags(wins="antiz,40,90,0"), **FLAT)
scen("win_az_stats_collapsed", [], [WN + "vis.antiz == nil", "G.UM2X.streaming == false", "G.UM2X.sent == 0", "CG.UM2X.az.got == 0"], 5,
     data_files=flags(wins="antiz,40,90,1"), **FLAT)
TM = "UM2X.%s = (timer.exists('um2_pl') and 1 or 0) + (timer.exists('um2_npc') and 2 or 0) + (timer.exists('um2_aim') and 4 or 0) + (timer.exists('um2_perm') and 8 or 0) + (timer.exists('um2_info') and 16 or 0) return 1"
scen("win_idle_timers", [OPEN, lua(1.5, TM % "t0"), run(2.0, "pop_players"), run(2.1, "pop_perms"), key(2.5, "INSERT"), lua(3.5, TM % "t1"),
     lua(4.0, "for _, k in ipairs({'players', 'perms'}) do local w = UM2X.win.byKey[k] if w then w.fcol() end end return 1"), lua(5.0, TM % "t2"),
     lua(5.2, "local w = UM2X.win.byKey.players if w then w.fcol() end return 1"), lua(6.0, TM % "t3"), key(6.2, "INSERT"), lua(7.0, TM % "t4")],
     ["CG.UM2X.t0 == 16",    # menu on Overview: only the clock timer
      "CG.UM2X.t1 == 1 + 8",  # menu closed, Players and Perms windows shown
      "CG.UM2X.t2 == 0",      # both collapsed: nothing runs
      "CG.UM2X.t3 == 1",      # Players expanded again
      "CG.UM2X.t4 == 1 + 16"],  # menu open on Overview with Players still shown (the window, not the menu, owns the tab)
     8, **w2())

# ---------------------------------------------------------------- CPU (public profile, median of cpuAverage samples like the other cpu_ scenarios)
IDLE_A = ["CG.UM2X.open == false", "G.UM2X.streaming == false", "G.UM2X.sent == 0"]
# windows saved but hidden (pinShow off) or collapsed: the menu is closed, so this must cost what the idle chip costs
scen("cpu_win_hidden", cpu_samples(2, 9.5), cpu_asserts(1.0, 0.6) + IDLE_A, 10, data_files=flags(wins="players,40,90,0;server,76,126,0;perms,112,162,0", pinShow=False), **PUB)
scen("cpu_win_collapsed", cpu_samples(2, 9.5), cpu_asserts(1.5, 0.6) + IDLE_A, 10, data_files=flags(wins="players,40,90,1;server,76,126,1;antiz,112,162,1"), **PUB)
# two pinned windows on the HUD, menu closed
scen("cpu_win_pinned", cpu_samples(2, 7.5), cpu_asserts(CPU_PINNED, 1) + ["CG.UM2X.open == false"], 8, data_files=flags(wins="walls,40,90,0;travel,76,126,0"), **PUB)
# menu open on Overview with Players popped out beside it (the menu does not draw Players twice)
scen("cpu_win_open", [OPEN] + cpu_samples(2, 7.5), cpu_asserts(CPU_OPEN, 1.5), 8, data_files=flags(wins="players,40,90,0"), **PUB)
