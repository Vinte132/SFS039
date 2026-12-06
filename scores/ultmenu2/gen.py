"""Writes the stage 1 + 2 scenarios of ultmenu2 into scores/ultmenu2/. Click coordinates come from rects.json (1920x1080)."""
import json, pathlib

D = pathlib.Path(__file__).resolve().parent
R = json.load(open(D / "rects.json"))
SCREEN = {k: v for k, v in R["settings"].items()}
SCREEN.update({k: v for k, v in R["overview"].items()})
PAL = R["palette"]
TABS = ["overview", "players", "server", "chips", "npcs", "inspect", "perms", "camera", "travel", "build", "walls", "antiz", "settings"]
STAGE = {"overview": 1, "settings": 1, "players": 2, "server": 2, "chips": 2, "npcs": 2, "inspect": 2, "perms": 2,
         "camera": 3, "travel": 3, "build": 4, "walls": 4, "antiz": 5}


DRAWN = {"players": "Players", "server": "Props by player", "chips": "Owner totals", "npcs": "By class",
         "inspect": "Actions", "perms": "Permission profiler", "camera": "Keys", "travel": "Back history",
         "build": "Selected props", "walls": "Wall shape", "antiz": "Rod strike"}
W2 = {k: v for k, v in json.load(open(D / "world2.json")).items()}


def centre(table, i):
    r = table[i]
    return [round(r["x"] + r["w"] / 2), round(r["y"] + r["h"] / 2)]


def click(ev, t, table, i):
    ev.append({"t": round(t, 3), "cursor": centre(table, i), "surface": "hud"})
    ev.append({"t": round(t + 0.05, 3), "key": "MOUSE1", "dur": 0.1})


def keys(ev, t, word, gap=0.06):
    for j, ch in enumerate(word):
        ev.append({"t": round(t + j * gap, 3), "key": ch.upper() if ch != " " else "SPACE"})
    return t + len(word) * gap


def scen(name, events, asserts, duration, **kw):
    s = {"duration": duration, "players": 2, "resolution": [1920, 1080], "capture": False}
    s.update(kw)
    s["events"] = sorted(events, key=lambda e: e["t"])
    ex = {"max_errors": 0, "max_warnings": 0, "asserts": asserts}
    ex.update(kw.pop("expect", {}) if "expect" in kw else {})
    s["expect"] = ex
    json.dump(s, open(D / (name + ".json"), "w"), indent=1)


OPEN = {"t": 0.5, "key": "INSERT"}
FS = "string.find(CG.FAKEFS['ultimate_menu2.json'] or '', '%s', 1, true)"

# open / close
scen("open_insert", [OPEN], ["CG.UM2X.open == true", "CG.UM2X.cursor == true", "CG.UM2X.rect.window ~= nil",
     "G.UM2X.streaming == true", "G.UM2X.sent >= 2"], 4.5)
scen("close_insert", [OPEN, {"t": 3.0, "key": "INSERT"}], ["CG.UM2X.open == false", "CG.UM2X.cursor == false",
     "CG.UM2X.rect.window == nil", "G.UM2X.streaming == false", "G.UM2X.sent == 2"], 5)
scen("open_chat", [{"t": 0.5, "chat": "/um2"}], ["CG.UM2X.open == true", "CG.UM2X.cursor == true", "G.UM2X.streaming == true"], 2)
scen("close_chat", [{"t": 0.5, "chat": "/um2"}, {"t": 1.5, "chat": "/um2"}],
     ["CG.UM2X.open == false", "G.UM2X.streaming == false"], 3)
scen("chat_nonowner", [{"t": 0.5, "chat": "/um2", "player": 2}], ["CG.UM2X.open == false", "G.UM2X.streaming == false"], 2)
scen("chat_palette", [{"t": 0.5, "chat": "/um2 go players"}, {"t": 1.5, "key": "ENTER"}],
     ["CG.UM2X.tab == 'players'", "CG.UM2X.palette == false", "CG.UM2X.open == true"], 3)
scen("chat_palette_open", [{"t": 0.5, "chat": "/um2 go players"}],
     ["CG.UM2X.palette == true", "CG.UM2X.pal.q == 'go players'", "#CG.UM2X.pal.res == 1"], 2)

# one scenario per tab: click, assert tab (and the "Stage N" card for the later stages)
for tab in TABS:
    ev = [OPEN]
    click(ev, 1.0, R["overview"], "tab_" + tab)
    ex = {"drawn_contains": [DRAWN[tab]]} if tab in DRAWN else ({"drawn_contains": ["Stage %d" % STAGE[tab]]} if STAGE[tab] > 2 else {})
    scen("tab_" + tab, ev, ["CG.UM2X.tab == '%s'" % tab], 2.2, capture={"times": [2.1]}, expect=ex)

# palette
ev = [OPEN, {"t": 1.0, "key": "TAB"}]
keys(ev, 1.3, "settings")
ev.append({"t": 2.2, "key": "ENTER"})
scen("palette_run", ev, ["CG.UM2X.tab == 'settings'", "CG.UM2X.palette == false", "CG.UM2X.open == true"], 3)
ev = [OPEN, {"t": 1.0, "key": "TAB"}]
keys(ev, 1.3, "perms")
click(ev, 2.0, PAL, "pal_row_1")
scen("palette_click", ev, ["CG.UM2X.tab == 'perms'", "CG.UM2X.palette == false"], 3)
ev = [OPEN, {"t": 1.0, "key": "TAB"}, {"t": 1.5, "key": "ESCAPE"}]
scen("palette_escape", ev, ["CG.UM2X.palette == false", "CG.UM2X.open == true"], 2.5)
ev = [OPEN, {"t": 1.0, "key": "TAB"}, {"t": 1.5, "key": "ESCAPE"}, {"t": 2.0, "key": "ESCAPE"}]
scen("palette_escape_twice", ev, ["CG.UM2X.palette == false", "CG.UM2X.open == false", "CG.UM2X.cursor == false"], 3)
ev = [OPEN, {"t": 1.0, "key": "TAB"}, {"t": 1.5, "cursor": [100, 100], "surface": "hud"}, {"t": 1.55, "key": "MOUSE1", "dur": 0.1}]
scen("palette_outside", ev, ["CG.UM2X.palette == false", "CG.UM2X.open == true"], 2.5)
ev = [OPEN, {"t": 1.0, "key": "TAB"}]
keys(ev, 1.3, "zzzz")
scen("palette_nomatch", ev, ["#CG.UM2X.pal.res == 0", "CG.UM2X.pal.q == 'zzzz'"], 2.5)
ev = [OPEN, {"t": 1.0, "key": "TAB"}]
keys(ev, 1.3, "toast")
ev += [{"t": 2.0, "key": "DOWN"}, {"t": 2.1, "key": "UP"}, {"t": 2.2, "key": "BACKSPACE"}, {"t": 2.3, "key": "ENTER"}]
scen("palette_edit", ev, ["CG.UM2X.palette == false", "CG.UM2X.log[#CG.UM2X.log]:find('Test toast', 1, true) ~= nil"], 3)
# every registered action id is a palette entry; tab actions are 13
scen("palette_acts", [OPEN], ["#CG.UM2X.acts >= 40", "CG.UM2X.acts[1] == 'tab_overview'"], 2)

# toasts: the log keeps the last 20
ev = [OPEN]
for i in range(25):
    click(ev, 1.0 + i * 0.15, R["overview"], "toast_test")
scen("toasts_log", ev, ["#CG.UM2X.log == 20", "CG.UM2X.log[20]:find('Test toast', 1, true) == 1"], 6)

# settings autosave (fake FS copy of the chip)
CHIP_FS = "chips/ultmenu2/test_fs.txt"
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
click(ev, 1.6, R["settings"], "set_clock24")
scen("settings_autosave", ev, ["CG.UM2X.S.clock24 == false", FS % '"clock24":false', "CG.UM2X.saves == 1"], 4.0)
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
click(ev, 1.6, R["settings"], "accent_4")
click(ev, 2.0, R["settings"], "set_toasts")
click(ev, 2.4, R["settings"], "set_toasts")   # two quick changes: one write
scen("settings_autosave_burst", ev, ["CG.UM2X.S.accent == 4", FS % '"accent":4', "CG.UM2X.saves == 1"], 4.5)
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
click(ev, 1.4, R["settings"], "set_autosave")      # autosave off
click(ev, 1.8, R["settings"], "accent_5")
ev.append({"t": 3.5, "key": "INSERT"})              # closing the menu still saves
scen("settings_autosave_off", ev, ["CG.UM2X.S.autosave == false", "CG.UM2X.saves == 1", FS % '"accent":5'], 4.5)

# profiles (fake FS)
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
click(ev, 1.4, R["settings"], "accent_3")
click(ev, 1.8, R["settings"], "prof_save_1")
click(ev, 2.2, R["settings"], "accent_5")
click(ev, 2.6, R["settings"], "prof_load_1")
scen("profile_save_load", ev, ["CG.UM2X.S.accent == 3", "CG.UM2X.D.profiles[1].accent == 3",
     FS % '"profiles"'], 4.5)
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
click(ev, 1.4, R["settings"], "accent_6")
click(ev, 1.8, R["settings"], "set_toasts")
click(ev, 2.2, R["settings"], "prof_defaults")
scen("profile_defaults", ev, ["CG.UM2X.S.accent == 1", "CG.UM2X.S.toasts == true"], 3.5)
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
click(ev, 1.4, R["settings"], "prof_load_2")
scen("profile_load_empty", ev, ["CG.UM2X.D.profiles[2] == nil", "CG.UM2X.log[#CG.UM2X.log]:find('empty', 1, true) ~= nil"], 2.5)
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
for i in range(1, 5):
    click(ev, 1.2 + i * 0.4, R["settings"], "accent_%d" % i)
    click(ev, 1.4 + i * 0.4, R["settings"], "prof_save_%d" % i)
scen("profile_four_slots", ev, ["CG.UM2X.D.profiles[4].accent == 4", "CG.UM2X.D.profiles[1].accent == 1",
     "CG.UM2X.D.profiles[2].accent == 2", "CG.UM2X.D.profiles[3].accent == 3"], 4.5)

# slider drag (alpha): grab at the left end, drag to the middle, release
r = R["settings"]["sl_alpha"]
y = round(r["y"] + r["h"] / 2)
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
ev += [{"t": 1.5, "cursor": [round(r["x"] + 3), y], "surface": "hud"}, {"t": 1.55, "key": "MOUSE1", "hold": True},
       {"t": 1.8, "cursor": [round(r["x"] + r["w"] / 2), y], "surface": "hud"}, {"t": 2.1, "key": "MOUSE1", "down": False}]
scen("settings_slider", ev, ["CG.UM2X.S.alpha > 150 and CG.UM2X.S.alpha < 185", FS % '"alpha":'], 4.0)

# load from an existing file, import once
saved = {"v": 1, "s": {"accent": 4, "alpha": 150, "clock24": False, "bogus": 1, "scale": 99},
         "profiles": [{"accent": 2}], "maps": {}, "imported": True}
scen("persist_load", [OPEN], ["CG.UM2X.S.accent == 4", "CG.UM2X.S.alpha == 150", "CG.UM2X.S.clock24 == false",
     "CG.UM2X.S.scale == 1.25", "CG.UM2X.S.bogus == nil", "CG.UM2X.D.profiles[1].accent == 2", "CG.UM2X.D.imported == true"], 2,
     data_files={"ultimate_menu2.json": saved})
old = {"s": {"glassAlpha": 150}, "maps": {"gm_x": [{"n": "A", "x": 1, "y": 2, "z": 3}]}}
scen("import_old", [], ["CG.UM2X.S.alpha == 150", "CG.UM2X.D.imported == true", "CG.UM2X.D.maps.gm_x[1].n == 'A'",
     "files['ultimate_menu2.json']:find('\"imported\":true', 1, true) ~= nil",
     "table.concat(CG.UM2X.log, '|'):find('Imported', 1, true) ~= nil"], 2.5, data_files={"ultimate_menu.json": old})
scen("import_once", [], ["CG.UM2X.S.alpha == 200", "CG.UM2X.D.maps.gm_x == nil"], 2.5,
     data_files={"ultimate_menu.json": old, "ultimate_menu2.json": {"v": 1, "s": {"alpha": 200}, "imported": True}})
ev = [OPEN]
click(ev, 1.0, R["overview"], "tab_settings")
click(ev, 1.5, R["settings"], "import_old")
scen("import_button", ev, ["CG.UM2X.D.maps.gm_x[1].n == 'A'"], 3,
     data_files={"ultimate_menu.json": old, "ultimate_menu2.json": {"v": 1, "s": {"alpha": 200}, "imported": True}})

# on-screen checks: cycle every tab, then the palette, and count rects that leave the screen
def onscreen(name, w, h, extra=None, cfg=None, data=None):
    chk = ("local n=0 for id,r in pairs(UM2X.rect) do UM2X.seen=(UM2X.seen or 0)+1 "
           "if r.x < -0.5 or r.y < -0.5 or r.x+r.w > %d+0.5 or r.y+r.h > %d+0.5 then n=n+1 UM2X.badId=id end end "
           "UM2X.bad=(UM2X.bad or 0)+n return n" % (w, h))
    ev = [OPEN]
    t = 1.0
    for tab in TABS:
        ev.append({"t": t, "lua": "UM2X.go('%s') return 1" % tab, "realm": "owner"})
        ev.append({"t": t + 0.25, "lua": chk, "realm": "owner"})
        t += 0.4
    ev.append({"t": t, "key": "TAB"})
    ev.append({"t": t + 0.15, "lua": chk, "realm": "owner"})
    kw = dict(W2)
    kw.update({"resolution": [w, h], "capture": {"times": [t + 0.3]}})
    if cfg: kw["cfg"] = cfg
    if data: kw["data_files"] = data
    scen(name, ev, ["CG.UM2X.bad == 0", "CG.UM2X.seen > 180", "CG.UM2X.rect.window.w > 0",
                    "CG.UM2X.rect.window.x >= 0 and CG.UM2X.rect.window.y >= 0"] + (extra or []), t + 0.6, **kw)


onscreen("onscreen_1280x720", 1280, 720, ["math.abs(CG.UM2X.rect.window.w - 1180*1280/1920) < 2"])
onscreen("onscreen_1920x1080", 1920, 1080, ["CG.UM2X.rect.window.w == 1180", "CG.UM2X.rect.window.x == 370"])
onscreen("onscreen_3840x2160", 3840, 2160, ["math.abs(CG.UM2X.rect.window.w - 1180*2) < 2"])
onscreen("onscreen_720_maxsize", 1280, 720, cfg={"w": 1400, "h": 820}, data={"ultimate_menu2.json": {"s": {"scale": 1.25}, "imported": True}})
onscreen("onscreen_2160_minsize", 3840, 2160, cfg={"w": 900, "h": 560, "barH": 36, "cardGap": 6})
onscreen("onscreen_1080_maxbar", 1920, 1080, cfg={"barH": 64, "cardGap": 20, "w": 900, "h": 560})

# CPU guards use the median of cpuAverage() samples (chip side, in % of its own quota) instead of sfsim's peak:
# the peak picks up host GC spikes (one 18 ms frame moves it from 0.3 % to 1.5 %), the median does not.
def cpu_samples(t0, t1, step=0.25):
    ev = []
    t = t0
    while t < t1:
        for realm in ("owner", "server"):
            ev.append({"t": round(t, 3), "realm": realm, "lua": "UM2X.cpuS = UM2X.cpuS or {} UM2X.cpuS[#UM2X.cpuS + 1] = cpuAverage() / cpuMax() * 100 return 1"})
        t += step
    return ev


def cpu_med(limit, who="CG"):
    return ("return (function() local t = {} for i, v in ipairs(%s.UM2X.cpuS) do t[i] = v end table.sort(t) return #t >= 8 and t[math.ceil(#t / 2)] <= %s end)()" % (who, limit))


def cpu_asserts(limit_client, limit_server=None):
    return [cpu_med(limit_client), cpu_med(limit_server or limit_client, "G")]


# CPU idle: public profile, menu closed, no overlays (the hello toast is gone after 3.5 s of the 10 s run)
pub = json.load(open(D.parent / "fidelity" / "public_template.json"))
pub.update({"capture": False, "events": cpu_samples(2, 9.5),
            "expect": {"max_errors": 0, "max_warnings": 0,
                       # client quota in the sim is 15000 us: 5 % of the public 1200 us = 60 us = 0.4 % here (1.0 since stage 5: the reading is bimodal, 0.15 or 0.5, depending on whether the chip's size crosses a sim GC threshold, see full.md); 0.6 because sim readings grow with chip size (a 1 MB file next to the chip reads 33 us, 55 us without it, 28 us at stage 2)
                       "asserts": cpu_asserts(1.0, 0.6) + ["CG.UM2X.open == false", "G.UM2X.streaming == false", "G.UM2X.sent == 0"]}})
json.dump(pub, open(D / "cpu_idle.json", "w"), indent=1)
# menu open on Overview, same server/profile, for the record
op = dict(pub, events=[OPEN] + cpu_samples(2, 7.5), duration=8)
op["expect"] = {"max_errors": 0, "max_warnings": 0, "asserts": cpu_asserts(12, 1)}   # see full.md: sim GC artefact, 15-19 % in this folder, 6-8 % with a big file next to the chip
json.dump(op, open(D / "cpu_open.json", "w"), indent=1)
exec(open(D / "gen2.py").read())
exec(open(D / "gen3.py").read())
exec(open(D / "gen4.py").read())
exec(open(D / "gen5.py").read())
CPU_PINNED, CPU_OPEN = 12, 12   # measured in stage 6 (see full.md)
exec(open(D / "gen6.py").read())
print("ok")
