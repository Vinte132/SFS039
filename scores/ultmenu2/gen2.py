# Stage 2 scenarios (exec'd by gen.py: helpers click/keys/scen/OPEN/R/W2/FS/CHIP_FS are in scope)
def tab_ev(tab, t=1.0):
    ev = [OPEN]
    click(ev, t, R["overview"], "tab_" + tab)
    return ev


def flags(**kw):
    """data_files for a scenario that starts with some settings already saved"""
    return {"ultimate_menu2.json": {"v": 1, "s": kw, "imported": True}}


def lua(t, code, realm="owner"):
    return {"t": t, "lua": code, "realm": realm}


def w2(**extra):
    d = dict(W2)
    d.update(extra)
    return d


# ---------------------------------------------------------------- Players
scen("players_list", tab_ev("players"), ["CG.UM2X.tab == 'players'", "#CG.UM2X.pl.list == 3", "CG.UM2X.rect.pl_row_3 ~= nil",
     "G.UM2X.mask == 1", "CG.UM2X.pl.info[CG.UM2X.pl.list[1]].name == 'Alice'"], 3, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_2")
scen("players_select", ev, ["CG.UM2X.pl.info[CG.UM2X.pl.sel].name == 'Bob'", "#CG.UM2X.pl.rows == 8"], 3, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.5, R["players"], "pl_tp")
scen("players_tp", ev, ["G.UM2X.tps == 1", "G.UM2X.tpDone == 1", "#ents == 8"], 5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_3")
click(ev, 2.5, R["players"], "pl_tp")
scen("players_tp_self", ev, ["G.UM2X.tps == 0", "CG.UM2X.log[#CG.UM2X.log]:find('You', 1, true) ~= nil or CG.UM2X.log[#CG.UM2X.log]:find('you', 1, true) ~= nil"], 4, **w2())
ev = [OPEN, {"t": 1.0, "key": "TAB"}]
keys(ev, 1.3, "teleport selected")
ev.append({"t": 2.6, "key": "ENTER"})
scen("players_tp_none", ev, ["G.UM2X.tps == 0", "CG.UM2X.log[#CG.UM2X.log]:find('Select a player', 1, true) == 1"], 3.5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_2")
click(ev, 2.4, R["players"], "pl_mark")
scen("players_mark", ev, ["CG.UM2X.pl.marked[CG.UM2X.pl.sel] == true"], 3.5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_2")
click(ev, 2.4, R["players"], "pl_mark")
click(ev, 2.8, R["players"], "pl_mark")
scen("players_unmark", ev, ["CG.UM2X.pl.marked[CG.UM2X.pl.sel] == nil"], 3.5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.4, R["players"], "pl_spec")
scen("players_spec_stub", ev, ["CG.UM2X.specTarget == CG.UM2X.pl.sel", "CG.UM2X.log[#CG.UM2X.log]:find('stage 3', 1, true) ~= nil"], 3.5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.4, R["players"], "pl_inspect")
scen("players_inspect", ev, ["CG.UM2X.tab == 'inspect'", "CG.UM2X.aim.lock == CG.UM2X.pl.sel", "#CG.UM2X.aim.rows >= 8"], 3.5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.4, R["players"], "pl_sid")
scen("players_copy_sid", ev, ["CG.UM2X.log[#CG.UM2X.log]:find('SteamID', 1, true) ~= nil"], 3.5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
click(ev, 2.4, R["players"], "pl_next")
scen("players_next", ev, ["CG.UM2X.pl.info[CG.UM2X.pl.sel].name == 'Bob'"], 3.5, **w2())
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_2")
ev.append({"t": 2.5, "leave": True, "player": 3})
scen("players_leave", ev, ["CG.UM2X.pl.sel == nil", "#CG.UM2X.pl.list == 2", "CG.UM2X.feed[1].text:find('left', 1, true) ~= nil"], 5, **w2())
# the list scrolls: 3 players do not need it, so push the scroll offset with the wheel over the chips/npc lists below.
# stale entries after a leave must not break the radar or ESP either
scen("players_leave_overlays", [{"t": 2.5, "leave": True, "player": 2}], ["#CG.UM2X.pl.list == 2", "CG.UM2X.ov.radar > 30", "CG.UM2X.ov.espPlayers > 30"], 5,
     data_files=flags(radar=True, espPlayers=True), **w2())

# ---------------------------------------------------------------- Server
scen("server_tab", tab_ev("server"), ["CG.UM2X.tab == 'server'", "G.UM2X.mask == 13", "CG.UM2X.props.total == 3", "#CG.UM2X.props.rows == 3",
     "CG.UM2X.props.rows[1].n == 2"], 4.5, expect={"drawn_contains": ["Props by player", "Hostname"]}, **w2())
scen("server_capped", tab_ev("server"), ["CG.UM2X.props.capped == true", "CG.UM2X.props.total == 3"], 4.5, cfg={"propScanCap": 2},
     expect={"drawn_contains": ["Too many props"]}, **w2())
ev = tab_ev("server")
ev.append({"t": 2.0, "leave": True, "player": 3})
ev.append(lua(2.5, "local p=find.allPlayers()[2] hook.run('playerdeath', p, p, p) return 1", "server"))
scen("server_events", ev, ["CG.UM2X.feed[1].text:find('died', 1, true) ~= nil", "CG.UM2X.feed[2].text:find('left', 1, true) ~= nil", "#CG.UM2X.feed == 2"], 4, **w2())
scen("server_join", [OPEN, lua(1.0, "hook.run('playerconnect', 'STEAM_0:0:1', 'Zed', 9, false) return 1")], ["CG.UM2X.feed[1].text == 'Zed joined'"], 2, **w2())
ev = tab_ev("server")
ev.append(lua(2.0, "hook.run('playerconnect', 'STEAM_0:0:1', 'Zed', 9, false) return 1"))
click(ev, 2.6, R["server"], "feed_clear")
scen("server_feed_clear", ev, ["#CG.UM2X.feed == 0"], 3.5, **w2())
ev = tab_ev("server")
ev.append({"t": 2.0, "key": "INSERT"})
scen("server_close_stops", ev, ["G.UM2X.mask == 0", "G.UM2X.streaming == false"], 4, **w2())

# ---------------------------------------------------------------- Chips
scen("chips_tab", tab_ev("chips"), ["CG.UM2X.tab == 'chips'", "G.UM2X.mask == 3", "#CG.UM2X.ch.list >= 1", "CG.UM2X.ch.total >= 1",
     "#CG.UM2X.ch.owners >= 1", "CG.UM2X.ch.list[1].name == 'Ultmenu2'"], 4.5, expect={"drawn_contains": ["Owner totals", "Ultmenu2"]}, **w2())
scen("chips_cap", tab_ev("chips"), ["#CG.UM2X.ch.list == 1", "CG.UM2X.ch.total >= 1"], 4.5, cfg={"maxChips": 1}, **w2())
ev = tab_ev("chips")
click(ev, 2.5, R["chips"], "ch_row_1")
scen("chips_row_inspect", ev, ["CG.UM2X.tab == 'inspect'", "CG.UM2X.aim.lock ~= nil"], 4, **w2())
ev = tab_ev("chips")
click(ev, 2.5, R["chips"], "chips_top")
scen("chips_top", ev, ["CG.UM2X.tab == 'inspect'", "CG.UM2X.aim.lock ~= nil"], 4, **w2())
ev = tab_ev("chips")
click(ev, 2.5, R["chips"], "own_row_1")
scen("chips_owner_row", ev, ["CG.UM2X.tab == 'players' or CG.UM2X.tab == 'chips'"], 4, **w2())
ev = tab_ev("chips")
click(ev, 2.0, R["chips"], "ov_chipTags")
scen("chips_tags_button", ev, ["CG.UM2X.S.chipTags == true", "G.UM2X.mask == 3"], 4, **w2())
scen("chips_tags_overlay", [], ["CG.UM2X.ov.chipTags > 30", "G.UM2X.mask == 2", "G.UM2X.streaming == true", "CG.UM2X.open == false"], 4,
     data_files=flags(chipTags=True), expect={"drawn_contains": ["us"]}, **w2())
scen("chips_tags_off_stops", [{"t": 1.0, "chat": "/um2 chip tags"}, {"t": 1.6, "key": "ENTER"}, {"t": 2.2, "key": "INSERT"}],
     ["CG.UM2X.S.chipTags == false", "G.UM2X.mask == 0", "G.UM2X.streaming == false"], 4, data_files=flags(chipTags=True), **w2())

# ---------------------------------------------------------------- NPCs
scen("npcs_tab", tab_ev("npcs"), ["CG.UM2X.tab == 'npcs'", "#CG.UM2X.npc.list == 3", "CG.UM2X.npc.counts[1][2] == 2",
     "CG.UM2X.npc.info[CG.UM2X.npc.list[1]].name == 'Zombie'", "CG.UM2X.rect.npc_row_3 ~= nil"], 3.5, expect={"drawn_contains": ["By class", "Zombie"]}, **w2())
ev = tab_ev("npcs")
click(ev, 2.0, R["npcs"], "ov_espNPCs")
scen("npcs_esp_button", ev, ["CG.UM2X.S.espNPCs == true", "CG.UM2X.ov.espNPCs > 10"], 4, **w2())
ev = tab_ev("npcs")
click(ev, 2.0, R["npcs"], "npc_near")
scen("npcs_near", ev, ["CG.UM2X.tab == 'inspect'", "CG.UM2X.aim.lock:getClass() == 'npc_zombie'"], 3.5, **w2())
ev = tab_ev("npcs")
click(ev, 2.0, R["npcs"], "npc_row_2")
scen("npcs_row_inspect", ev, ["CG.UM2X.tab == 'inspect'", "CG.UM2X.aim.lock:getClass() == 'npc_headcrab'"], 3.5, **w2())
ev = tab_ev("npcs")
ev.append({"t": 2.5, "move": {"pos": [0, 0, 0], "ang": [0, 0, 0]}})
scen("npcs_radius", ev, ["#CG.UM2X.npc.list == 1"], 4, cfg={"npcRadius": 300}, **w2(entities=[
    {"class": "npc_zombie", "pos": [200, 0, 0]}, {"class": "npc_zombie", "pos": [2000, 0, 0]}]))
# a killed NPC leaves the list at the next scan
ev = tab_ev("npcs")
ev.append({"t": 2.0, "damage": {"target": "chip", "amount": 1}})
scen("npcs_dead_dropped", ev, ["#CG.UM2X.npc.list == 2"], 5, **w2(entities=[
    {"class": "npc_zombie", "pos": [200, 0, 0], "health": 50}, {"class": "npc_zombie", "pos": [300, 0, 0], "health": 50}, {"class": "npc_zombie", "pos": [250, 90, 0], "health": 0}]))
# 40 NPCs: the list scrolls with the wheel
many = [{"class": "npc_zombie", "pos": [200 + 10 * i, 0, 0], "health": 50} for i in range(40)]
r = R["npcs"]["npc_row_1"]
ev = tab_ev("npcs")
ev.append({"t": 2.0, "cursor": [round(r["x"] + 40), round(r["y"] + 40)], "surface": "hud"})
ev.append({"t": 2.2, "wheel": -1})
ev.append({"t": 2.4, "wheel": -1})
scen("npcs_scroll", ev, ["CG.UM2X.scr.npcs == 4", "#CG.UM2X.npc.list == 40"], 4, **w2(entities=many))

# ---------------------------------------------------------------- Inspector
LOOK = {"player_specs": [{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0]}, {"name": "Alice", "pos": [300, 0, 0]}, {"name": "Bob", "pos": [0, -500, 0]}]}
scen("inspect_look", tab_ev("inspect"), ["CG.UM2X.aim.ent ~= nil", "CG.UM2X.aim.ent:getClass() == 'prop_physics'", "#CG.UM2X.aim.rows >= 10"], 3.5,
     expect={"drawn_contains": ["Looking at", "prop_physics"]}, **w2())
scen("inspect_nothing", tab_ev("inspect"), ["CG.UM2X.aim.ent == nil"], 3, **w2(entities=[]))
ev = tab_ev("inspect")
click(ev, 2.0, R["inspect"], "in_lock")
ev.append({"t": 2.5, "move": {"pos": [0, 0, 0], "ang": [0, 90, 0]}})
scen("inspect_lock", ev, ["CG.UM2X.aim.lock ~= nil", "CG.UM2X.aim.lock:getClass() == 'prop_physics'"], 4, expect={"drawn_contains": ["Locked target"]}, **w2())
ev = tab_ev("inspect")
click(ev, 2.0, R["inspect"], "in_lock")
click(ev, 2.5, R["inspect"], "in_unlock")
scen("inspect_unlock", ev, ["CG.UM2X.aim.lock == nil"], 4, **w2())
ev = tab_ev("inspect")
click(ev, 2.0, R["inspect"], "in_model")
click(ev, 2.4, R["inspect"], "in_class")
click(ev, 2.8, R["inspect"], "in_pos")
scen("inspect_copy", ev, ["CG.UM2X.log[#CG.UM2X.log]:find('position', 1, true) ~= nil"], 4, **w2())
ev = tab_ev("inspect")
click(ev, 2.0, R["inspect"], "in_ma")
ev.append({"t": 2.4, "move": {"pos": [0, 0, 0], "ang": [0, 20, 0]}})
click(ev, 3.0, R["inspect"], "in_mb")
scen("inspect_measure", ev, ["CG.UM2X.ms.a ~= nil", "CG.UM2X.ms.b ~= nil"], 4.5, **w2(entities=W2["entities"] + [
    {"class": "prop_physics", "model": "models/props_junk/wood_crate001a.mdl", "pos": [250, 100, 0]}]))
ev = tab_ev("inspect")
click(ev, 2.0, R["inspect"], "in_ma")
click(ev, 2.5, R["inspect"], "in_mclear")
scen("inspect_measure_clear", ev, ["CG.UM2X.ms.a == nil", "CG.UM2X.ms.b == nil"], 3.5, **w2())
ev = tab_ev("inspect")
click(ev, 2.0, R["inspect"], "in_lock")
ev.append({"t": 2.5, "lua": "for _, e in ipairs(find.byClass('prop_physics')) do e:remove() end return 1", "realm": "server"})
scen("inspect_lock_removed", ev, ["CG.UM2X.aim.lock == nil"], 4.5, **w2())

# ---------------------------------------------------------------- Perms
scen("perms_tab", tab_ev("perms"), ["CG.UM2X.tab == 'perms'", "CG.UM2X.perm.state['render.hud'] == 1", "CG.UM2X.perm.granted >= 3"], 4.5,
     expect={"drawn_contains": ["Permission profiler", "granted"]}, **w2())
scen("perms_denied", tab_ev("perms"), ["CG.UM2X.perm.state['http.get'] == 0", "CG.UM2X.perm.granted < #CG.UM2X.perm.list"], 4.5,
     permissions={"http.get": False}, expect={"drawn_contains": ["Denied"]}, **w2())
ev = tab_ev("perms")
click(ev, 2.0, R["perms"], "pm_request")
scen("perms_request", ev, ["CG.UM2X.tab == 'perms'"], 4, **w2())

# ---------------------------------------------------------------- Overlays: each draws only when on
OVS = ["compass", "radar", "espPlayers", "espNPCs", "chipTags", "infoStrip", "feed", "crosshair", "measure"]
none_drawn = " and ".join("CG.UM2X.ov.%s == 0" % k for k in OVS)
scen("overlays_off", [], [none_drawn, "G.UM2X.mask == 0", "G.UM2X.sent == 0", "CG.UM2X.pl.list[1] == nil", "CG.UM2X.npc.list[1] == nil"], 4, **w2())
scen("ov_compass", [], ["CG.UM2X.ov.compass > 30", "CG.UM2X.ov.radar == 0", "CG.UM2X.ov.infoStrip == 0", "G.UM2X.mask == 0"], 3,
     data_files=flags(compass=True), expect={"drawn_contains": ["N", "345", "15"]}, **w2(player_specs=[{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 90, 0]}, {"name": "Alice", "pos": [300, 0, 0]}, {"name": "Bob", "pos": [0, -500, 0]}]))
scen("ov_radar", [], ["CG.UM2X.ov.radar > 30", "CG.UM2X.ov.compass == 0", "#CG.UM2X.pl.list == 3", "#CG.UM2X.npc.list == 3"], 3,
     data_files=flags(radar=True), expect={"drawn_contains": ["2000 u"]}, **w2())
scen("ov_radar_range", [], ["CG.UM2X.S.radarRange == 800"], 3, data_files=flags(radar=True, radarRange=800), expect={"drawn_contains": ["800 u"]}, **w2())
scen("ov_esp_players", [], ["CG.UM2X.ov.espPlayers > 30", "CG.UM2X.ov.espNPCs == 0"], 3, data_files=flags(espPlayers=True),
     expect={"drawn_contains": ["Alice", "hp"]}, **w2())
scen("ov_esp_far", [], ["CG.UM2X.ov.espPlayers > 30"], 3, data_files=flags(espPlayers=True, espDist=500),
     expect={"drawn_contains": ["Alice"]}, **w2())
scen("ov_esp_npcs", [], ["CG.UM2X.ov.espNPCs > 30", "CG.UM2X.ov.espPlayers == 0"], 3, data_files=flags(espNPCs=True),
     expect={"drawn_contains": ["Zombie"]}, **w2())
scen("ov_info_strip", [], ["CG.UM2X.ov.infoStrip > 30"], 3, data_files=flags(infoStrip=True), expect={"drawn_contains": ["HP", "FPS", "Owner"]}, **w2())
scen("ov_feed", [{"t": 1.0, "leave": True, "player": 3}], ["CG.UM2X.ov.feed > 30", "CG.UM2X.feed[1].text:find('left', 1, true) ~= nil", "G.UM2X.mask == 8"], 3,
     data_files=flags(feed=True), expect={"drawn_contains": ["left"]}, **w2())
scen("ov_feed_death", [lua(1.0, "local p=find.allPlayers()[2] hook.run('playerdeath', p, p, p) return 1", "server")], ["CG.UM2X.feed[1].text:find('died', 1, true) ~= nil"], 3,
     data_files=flags(feed=True), expect={"drawn_contains": ["died"]}, **w2())
scen("ov_feed_off_nodeath", [lua(1.0, "local p=find.allPlayers()[2] hook.run('playerdeath', p, p, p) return 1", "server")], ["#CG.UM2X.feed == 0", "G.UM2X.mask == 0"], 3, **w2())
scen("ov_crosshair", [], ["CG.UM2X.ov.crosshair > 30", "CG.UM2X.aim.hit == true"], 3, data_files=flags(crosshair=True), expect={"drawn_contains": [" u"]}, **w2())
ev = tab_ev("inspect")
click(ev, 2.0, R["inspect"], "in_ma")
ev.append({"t": 2.4, "move": {"pos": [0, 0, 0], "ang": [0, 20, 0]}})
scen("ov_measure", ev, ["CG.UM2X.ov.measure > 20", "CG.UM2X.ms.a ~= nil"], 4, data_files=flags(measure=True), expect={"drawn_contains": [" m"]},
     **w2(entities=W2["entities"] + [{"class": "prop_physics", "model": "models/props_junk/wood_crate001a.mdl", "pos": [250, 100, 0]}]))
scen("ov_all_on", [], [" and ".join("CG.UM2X.ov.%s > 30" % k for k in OVS)], 4,
     data_files=flags(**{k: True for k in OVS}), **w2())
# overlays still work with the menu open, and the menu on top does not break them
scen("ov_with_menu", [OPEN], ["CG.UM2X.ov.compass > 30", "CG.UM2X.ov.radar > 30", "CG.UM2X.open == true"], 3,
     data_files=flags(compass=True, radar=True), **w2())

# toggles from the Settings tab, saved to the fake file; a toggle off stops the work again
ev = tab_ev("settings")
click(ev, 1.5, R["settings"], "ov_compass")
click(ev, 1.9, R["settings"], "ov_radar")
click(ev, 2.3, R["settings"], "ov_espPlayers")
scen("settings_overlays_on", ev, ["CG.UM2X.S.compass == true", "CG.UM2X.S.radar == true", "CG.UM2X.S.espPlayers == true", FS % '"compass":true',
     "#CG.UM2X.pl.list == 3"], 4, **w2())
ev = tab_ev("settings")
for i, k in enumerate(OVS):
    click(ev, 1.3 + i * 0.3, R["settings"], "ov_" + k)
scen("settings_overlays_all", ev, ["CG.UM2X.S.measure == true", "CG.UM2X.S.chipTags == true", "CG.UM2X.S.feed == true", "G.UM2X.mask == 1 + 2 + 8"], 5, **w2())
ev = tab_ev("settings")
click(ev, 1.5, R["settings"], "ov_radar")
click(ev, 2.0, R["settings"], "ov_radar")
ev.append({"t": 2.6, "key": "INSERT"})
scen("settings_overlay_off_idle", ev, ["CG.UM2X.S.radar == false", "CG.UM2X.pl.list[1] ~= nil", "G.UM2X.mask == 0", "G.UM2X.streaming == false"], 4.5, **w2())
r = R["settings"]["sl_radar"]
y = round(r["y"] + r["h"] / 2)
ev = tab_ev("settings")
ev += [{"t": 1.5, "cursor": [round(r["x"] + 3), y], "surface": "hud"}, {"t": 1.55, "key": "MOUSE1", "hold": True},
       {"t": 1.8, "cursor": [round(r["x"] + r["w"] / 2), y], "surface": "hud"}, {"t": 2.1, "key": "MOUSE1", "down": False}]
scen("settings_radar_slider", ev, ["CG.UM2X.S.radarRange > 4000 and CG.UM2X.S.radarRange < 6500", "CG.UM2X.S.radarRange == math.floor(CG.UM2X.S.radarRange)"], 4)
# palette: every new action is reachable by words
ev = [OPEN, {"t": 1.0, "key": "TAB"}]
keys(ev, 1.3, "compass")
ev.append({"t": 2.4, "key": "ENTER"})
scen("palette_overlay", ev, ["CG.UM2X.S.compass == true", "CG.UM2X.ov.compass > 10"], 3.5)
ev = tab_ev("players")
click(ev, 2.0, R["players"], "pl_row_1")
ev.append({"t": 2.4, "key": "TAB"})
keys(ev, 2.7, "mark selected")
ev.append({"t": 3.8, "key": "ENTER"})
scen("palette_players", ev, ["CG.UM2X.pl.marked[CG.UM2X.pl.sel] == true"], 4.5, **w2())
scen("palette_acts2", [OPEN], ["#CG.UM2X.acts >= 65", "CG.UM2X.acts[1] == 'tab_overview'"], 2)

# ---------------------------------------------------------------- CPU (public profile, graveltown)
pub = json.load(open(D.parent / "fidelity" / "public_template.json"))
npcs5 = [{"class": "npc_zombie", "pos": [-2617 + 300 + 40 * i, -13294, -263.7], "health": 50} for i in range(5)]
over = dict(pub, capture=False, duration=10, events=[], data_files=flags(compass=True, radar=True, espPlayers=True, espNPCs=True), entities=npcs5)
over["expect"] = {"max_errors": 0, "max_warnings": 0, "asserts": ["cpu <= 4", "CG.UM2X.ov.radar > 100", "CG.UM2X.ov.espNPCs > 100"]}
json.dump(over, open(D / "cpu_overlays.json", "w"), indent=1)
op2 = dict(pub, capture=False, duration=8, events=[OPEN, lua(1.0, "UM2X.go('players') return 1")], entities=npcs5)
op2["expect"] = {"max_errors": 0, "max_warnings": 0, "asserts": ["cpu <= 22"]}
json.dump(op2, open(D / "cpu_players.json", "w"), indent=1)
