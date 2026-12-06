# Stage 5 scenarios: Anti-Zombie (rod strike turret, slugs, repel zone, shield wall, heal station, silent mode, stats).
# exec'd by gen.py after gen4.py (helpers click/scen/lua/flags/key/cur/run/mapat/cl/LOGHAS/cpu_samples/cpu_asserts/pub are in scope).
AZG = "G.UM2X.az."
AZC = "CG.UM2X.az."
MODELS = {"npc_zombie": "models/zombie/classic.mdl", "npc_fastzombie": "models/zombie/fast.mdl", "npc_headcrab": "models/headcrabclassic.mdl",
          "npc_combine_s": "models/combine_soldier.mdl", "npc_hunter": "models/hunter.mdl", "npc_zombine": "models/zombie/zombie_soldier.mdl",
          "npc_antlion": "models/antlion.mdl", "npc_citizen": "models/humans/group01/male_01.mdl"}
FLAT = {"world": {"map": "gm_flatgrass"}, "chip_pos": [0, 0, 4], "player_specs": [{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0]}, {"name": "Alice", "pos": [300, 120, 0]}]}


FLATA = dict(FLAT, player_specs=[{"name": "Owner", "pos": [0, 0, 0], "ang": [0, 0, 0], "admin": True}, {"name": "Alice", "pos": [300, 120, 0]}])


def npc(cls, x, y, hp=5000, z=0, own=1):
    """own 1 = the chip owner's NPC (prop protection lets the chip push it); "world" = nobody's (the server may refuse)"""
    return {"class": cls, "model": MODELS[cls], "pos": [x, y, z], "health": hp, "owner": own}


def azs(name, events, asserts, duration, world=FLAT, **kw):
    kw = dict(kw)
    for k, v in world.items():
        kw.setdefault(k, v)
    scen(name, events, asserts, duration, **kw)


def CHK(t, body):
    """server-side check stored in UM2X.az.chk (asserts cannot call chip functions that need the instance)"""
    return lua(t, "UM2X.az.chk = (function() " + body + " end)() return tostring(UM2X.az.chk)", "server")


TRK = {"pool": "G.UM2X.az and #G.UM2X.az.pool or 0", "vol": "G.UM2X.az and #G.UM2X.az.volleys or 0", "fired": "G.UM2X.az and G.UM2X.az.fired or 0",
       "splits": "G.UM2X.az and G.UM2X.az.splits or 0", "hl": "#holos"}
Z4 = [npc("npc_zombie", 200, 40), npc("npc_fastzombie", 300, -120), npc("npc_headcrab", 400, 100), npc("npc_zombie", 250, 200)]
COMBINE = npc("npc_combine_s", 300, 0)
ON = flags(azTurret=True)


def sdrag(ev, t, rid, frac=0.5, tab="antiz"):
    """grab the slider at its left end and drag to frac of its width"""
    r = R["antiz"][rid]
    y = round(r["y"] + r["h"] / 2)
    ev += [{"t": t, "cursor": [round(r["x"] + 3), y], "surface": "hud"}, {"t": round(t + 0.05, 3), "key": "MOUSE1", "hold": True},
           {"t": round(t + 0.3, 3), "cursor": [round(r["x"] + r["w"] * frac), y], "surface": "hud"}, {"t": round(t + 0.6, 3), "key": "MOUSE1", "down": False}]
    return ev


def azui(t=1.0):
    return tab_ev("antiz", t)


def aclick(ev, t, rid):
    click(ev, t, R["antiz"], rid)
    return ev


# ---------------------------------------------------------------- settings cards: every toggle reaches the server
for rid, key_, srv in [("az_turret", "azTurret", "turret"), ("az_combine", "azCombine", "combine"), ("az_zone", "azZone", "zone")]:
    scen("az_ui_" + srv, aclick(azui(), 1.6, rid), ["CG.UM2X.S.%s == true" % key_, AZG + "%s == true" % srv, AZG + "cfgN == 1", AZC + "sent == 1"], 3.5)
for rid, key_, srv in [("az_zslug", "azZSlug", "zslug"), ("az_ring", "azRing", "ring")]:   # default on: the click turns it off
    scen("az_ui_" + srv + "_off", aclick(azui(), 1.6, rid), ["CG.UM2X.S.%s == false" % key_, AZG + "%s == false" % srv], 3.5)
scen("az_ui_toggle_twice", aclick(aclick(azui(), 1.6, "az_turret"), 2.2, "az_turret"), ["CG.UM2X.S.azTurret == false", AZG + "turret == false", AZG + "cfgN == 2"], 3.5)
scen("az_ui_silent", [lua(0.2, "UM2X.run('silent_toggle') return 1")] + aclick(azui(), 1.6, "silent_toggle"), ["CG.UM2X.S.silent == true", AZG + "silent == true"], 3.5)
scen("az_ui_no_change_no_send", azui(), [AZC + "sent == 0", AZG + "cfgN == 0"], 2.5)
# sliders: value on the client and on the server agree (server clamps like the client)
for rid, key_, srv, lo, hi in [("az_range", "azRange", "range", 200, 3000), ("az_rate", "azRate", "rate", 0.5, 5), ("az_mass", "azMass", "mass", 100, 10000),
                               ("az_speed", "azSpeed", "speed", 500, 8000), ("az_radius", "azRadius", "radius", 60, 1200),
                               ("az_ww", "azWallW", "wallW", 60, 1000), ("az_wh", "azWallH", "wallH", 40, 500)]:
    mid = (lo + hi) / 2
    scen("az_slider_" + srv, sdrag(azui(), 1.5, rid, 0.5), ["math.abs(CG.UM2X.S.%s - %s) < %s" % (key_, mid, (hi - lo) * 0.06),
         "math.abs(%s%s - CG.UM2X.S.%s) < 0.01" % (AZG, srv, key_)], 3.5)
scen("az_slider_rate_step", sdrag(azui(), 1.5, "az_rate", 0.37), ["math.abs(CG.UM2X.S.azRate * 20 - math.floor(CG.UM2X.S.azRate * 20 + 0.5)) < 1e-6", "CG.UM2X.S.azRate ~= math.floor(CG.UM2X.S.azRate)"], 3.5)
scen("az_slider_left_end_min", sdrag(azui(), 1.5, "az_range", 0.0), ["CG.UM2X.S.azRange <= 260"], 3.5)
# saved settings: reloaded on start, sent to the server at once
scen("persist_az_saved", [], [AZG + "turret == true", AZG + "combine == true", AZG + "range == 1500", AZG + "zone == true", AZG + "radius == 400",
     AZG + "wallW == 500", AZG + "silent == true", "CG.UM2X.S.azRate == 2.5", AZG + "rate == 2.5"], 2.5,
     data_files=flags(azTurret=True, azCombine=True, azRange=1500, azZone=True, azRadius=400, azWallW=500, silent=True, azRate=2.5), **FLAT)
scen("persist_az_bad_values", [], ["CG.UM2X.S.azRange == 3000", "CG.UM2X.S.azRate == 0.5", "CG.UM2X.S.azTurret == false"], 2.5,
     data_files=flags(azRange=99999, azRate=-3, azTurret="yes"))
scen("settings_az_saved_write", aclick(azui(), 1.6, "az_turret"), [FS % '"azTurret":true'], 4.5)
scen("profile_az_roundtrip", [OPEN] + [lua(1.0, "UM2X.run('az_turret') UM2X.run('az_zone') UM2X.run('prof_save_1') UM2X.run('az_turret') UM2X.run('prof_load_1') return 1")],
     ["CG.UM2X.S.azTurret == true", "CG.UM2X.D.profiles[1].azZone == true", AZG + "turret == true"], 3.5)
# badges
scen("az_badge_off", azui(), ["CG.UM2X.S.azTurret == false"], 2.5, expect={"drawn_contains": ["TURRET off", "ZONE off"]})
scen("az_badge_on", azui(), ["CG.UM2X.S.azTurret == true"], 2.5, data_files=flags(azTurret=True, azZone=True), expect={"drawn_contains": ["TURRET ON", "ZONE ON"]}, **FLAT)
scen("az_badge_bar", [OPEN], ["CG.UM2X.S.azZone == true"], 2.5, data_files=flags(azZone=True), expect={"drawn_contains": ["ON"]}, **FLAT)
# palette: every action is there and does what its card does
ACTS = ["az_turret", "az_combine", "az_zone", "az_zslug", "az_ring", "az_wall", "az_wall_clr", "az_stn_aim", "az_stn_me", "az_stn_marker", "az_stn_clr"]
for n in ["range", "rate", "mass", "speed", "radius", "ww", "wh"]:
    ACTS += ["az_%s_up" % n, "az_%s_down" % n]
scen("palette_az_acts", [OPEN], ["#CG.UM2X.acts >= 110"] + ["return (function() for _, a in ipairs(CG.UM2X.acts) do if a == '%s' then return true end end return false end)()" % a for a in ACTS], 2)
scen("palette_az_search", [{"t": 0.5, "chat": "/um2 heal station"}], ["CG.UM2X.palette == true", "#CG.UM2X.pal.res == 4"], 2)
scen("palette_az_search_zombie", [{"t": 0.5, "chat": "/um2 antiz"}], ["CG.UM2X.palette == true", "#CG.UM2X.pal.res >= 25"], 2)
scen("palette_az_run", [{"t": 0.5, "chat": "/um2 rod strike turret"}, {"t": 1.5, "key": "ENTER"}], ["CG.UM2X.S.azTurret == true", AZG + "turret == true"], 3, **FLAT)
for n, key_, d, lo, hi in [("range", "azRange", 100, 200, 3000), ("rate", "azRate", 0.25, 0.5, 5), ("mass", "azMass", 500, 100, 10000), ("speed", "azSpeed", 250, 500, 8000),
                           ("radius", "azRadius", 40, 60, 1200), ("ww", "azWallW", 50, 60, 1000), ("wh", "azWallH", 25, 40, 500)]:
    base = {"azRange": 900, "azRate": 1.5, "azMass": 2300, "azSpeed": 3000, "azRadius": 220, "azWallW": 300, "azWallH": 160}[key_]
    scen("az_act_" + n, [lua(0.6, "UM2X.run('az_%s_up') UM2X.run('az_%s_up') UM2X.run('az_%s_down') return 1" % (n, n, n))],
         ["math.abs(CG.UM2X.S.%s - %s) < 1e-6" % (key_, base + d)], 1.5)
    scen("az_act_%s_clamp" % n, [lua(0.6, "for i = 1, 200 do UM2X.run('az_%s_up') end return 1" % n), lua(0.8, "for i = 1, 400 do UM2X.run('az_%s_down') end return 1" % n)],
         ["CG.UM2X.S.%s == %s" % (key_, lo)], 1.5)

# ---------------------------------------------------------------- server messages are checked
RAW = lambda body: lua(0.8, "net.start('um2_azcfg') " + body + " net.send() return 1")
CFGW = lambda *a: " ".join(a)
scen("az_cfg_clamped", [RAW("net.writeBool(true) net.writeBool(false) net.writeFloat(99999) net.writeFloat(0.01) net.writeFloat(1) net.writeFloat(1e9) "
                            "net.writeBool(true) net.writeBool(true) net.writeBool(true) net.writeFloat(99999) net.writeFloat(1) net.writeFloat(1e6) net.writeBool(false)")],
     [AZG + "range == 3000", AZG + "rate == 0.5", AZG + "speed == 500", AZG + "mass == 50000", AZG + "radius == 1200", AZG + "wallW == 60", AZG + "wallH == 500"], 2, **FLAT)
scen("az_cfg_nan", [RAW("net.writeBool(true) net.writeBool(false) net.writeFloat(0/0) net.writeFloat(0/0) net.writeFloat(0/0) net.writeFloat(0/0) "
                        "net.writeBool(true) net.writeBool(true) net.writeBool(true) net.writeFloat(0/0) net.writeFloat(0/0) net.writeFloat(0/0) net.writeBool(false)")],
     [AZG + "range == 900", AZG + "rate == 1.5", AZG + "speed == 3000", AZG + "mass == 2300", AZG + "radius == 220", AZG + "wallW == 300", AZG + "wallH == 160"], 2, **FLAT)
NONOWNER = "if player() ~= owner() then net.start('%s') %s net.send() end return 1"
scen("az_cfg_nonowner", [lua(0.8, NONOWNER % ("um2_azcfg", "net.writeBool(true) net.writeBool(true) net.writeFloat(500) net.writeFloat(1) net.writeFloat(3000) net.writeFloat(2300) net.writeBool(true) net.writeBool(true) net.writeBool(true) net.writeFloat(200) net.writeFloat(300) net.writeFloat(160) net.writeBool(true)"), "client")],
     [AZG + "turret == false", AZG + "zone == false", AZG + "cfgN == 0"], 2, **FLAT)
scen("az_wall_nonowner", [lua(0.8, NONOWNER % ("um2_azwall", "net.writeVector(Vector(300, 0, 0)) net.writeFloat(0)"), "client")], [AZG + "walls ~= nil and #" + AZG + "walls == 0", "#holos == 0"], 2, **FLAT)
scen("az_station_nonowner", [lua(0.8, NONOWNER % ("um2_azstn", "net.writeVector(Vector(300, 0, 0))"), "client")], ["#" + AZG + "stns == 0", "#holos == 0"], 3, **FLAT)
scen("az_wall_bad_pos", [lua(0.8, "net.start('um2_azwall') net.writeVector(Vector(0/0, 0, 0)) net.writeFloat(0) net.send() net.start('um2_azwall') net.writeVector(Vector(1e9, 0, 0)) net.writeFloat(0) net.send() return 1")],
     ["#" + AZG + "walls == 0", "#holos == 0"], 2, **FLAT)
scen("az_station_bad_pos", [lua(0.8, "net.start('um2_azstn') net.writeVector(Vector(0, 1e9, 0)) net.send() return 1")], ["#" + AZG + "stns == 0", "#holos == 0"], 2, **FLAT)

# ---------------------------------------------------------------- rod strike turret (mirrors scen_az)
HP60 = [dict(n, health=60) for n in Z4 + [COMBINE]]
azs("az_turret", [], ["maxv(track.pool) == 10", "maxv(track.vol) >= 1", AZG + "splits >= 1", AZG + "fired >= 3", AZG + "kills >= 1"], 10, entities=HP60, track=TRK, track_every=0.25, data_files=ON)
azs("az_turret_ui", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")] + aclick([], 1.5, "az_turret"), ["maxv(track.pool) == 10", "maxv(track.vol) >= 1", AZG + "kills >= 1", AZC + "kills == " + AZG + "kills"], 12,
    entities=HP60, track=TRK, track_every=0.25)
azs("az_turret_pool_reuse", [], ["last(track.pool) == 10", "maxv(track.pool) == 10", AZG + "splits >= 3"], 14, entities=Z4, track=TRK, track_every=0.25,
    data_files=flags(azTurret=True, azRate=0.5), cfg={}, probes={"props": "return (function() local n = 0 for _, e in ipairs(ents) do if e.class == 'prop_physics' then n = n + 1 end end return n end)()"})
azs("az_turret_off_idle", [lua(5.0, "UM2X.run('az_turret') return 1")], ["maxv(track.vol) >= 1", AZG + "on == false", "last(track.hl) <= 12"], 9, entities=HP60, track=TRK, track_every=0.25, data_files=ON)
azs("az_turret_priority", [], [AZG + "fired >= 3"], 3.2, entities=[npc("npc_zombie", 200, 0), npc("npc_headcrab", 150, 50), npc("npc_zombine", 350, 100), npc("npc_fastzombie", 300, -100)],
    track=TRK, data_files=ON, probes={"target": AZG + "target and " + AZG + "target:getClass()"})
azs("az_turret_priority_first", [], [AZG + "target ~= nil", AZG + "target:getClass() == 'npc_zombine'"], 3.2, entities=[npc("npc_zombie", 200, 0), npc("npc_headcrab", 150, 50), npc("npc_zombine", 350, 100), npc("npc_fastzombie", 300, -100)],
    data_files=ON, cfg={"az.rodSplit": 1})
azs("az_turret_combine_off", [], ["maxv(track.vol) == 0", AZG + "fired == 0", AZG + "target == nil"], 6, entities=[COMBINE, npc("npc_hunter", 400, 0)], track=TRK, track_every=0.25, data_files=ON)
azs("az_turret_combine_on", [], ["maxv(track.vol) >= 1", AZG + "fired >= 3"], 6, entities=[COMBINE], track=TRK, track_every=0.25, data_files=flags(azTurret=True, azCombine=True))
azs("az_turret_combine_toggle_ui", azui() + aclick([], 1.6, "az_turret") + aclick([], 2.0, "az_combine"), [AZG + "turret == true", AZG + "combine == true", AZG + "fired >= 3"], 8, entities=[COMBINE], track=TRK, track_every=0.25)
azs("az_turret_hunter_priority_combine_on", [], [AZG + "target:getClass() == 'npc_hunter'"], 5, entities=[npc("npc_zombie", 200, 0), npc("npc_hunter", 400, 0), COMBINE],
    data_files=flags(azTurret=True, azCombine=True), cfg={"az.rodSplit": 1})
azs("az_turret_class_match", [], ["maxv(track.vol) >= 1", AZG + "fired >= 3"], 6, entities=[npc("npc_antlion", 300, 0)], track=TRK, track_every=0.25, data_files=ON)
azs("az_turret_class_ignored", [], ["maxv(track.vol) == 0", AZG + "fired == 0"], 6, entities=[npc("npc_citizen", 300, 0)], track=TRK, track_every=0.25, data_files=ON)
azs("az_turret_dead_ignored", [], ["maxv(track.vol) == 0", AZG + "fired == 0"], 5, entities=[npc("npc_zombie", 300, 0, hp=0)], track=TRK, track_every=0.25, data_files=ON)
azs("az_turret_range_out", [], ["maxv(track.vol) == 0", AZG + "fired == 0"], 6, entities=[npc("npc_zombie", 1200, 0)], track=TRK, track_every=0.25, data_files=ON)
azs("az_turret_range_in", [], ["maxv(track.vol) >= 1"], 6, entities=[npc("npc_zombie", 1200, 0)], track=TRK, track_every=0.25, data_files=flags(azTurret=True, azRange=1500))
azs("az_turret_rate_slow", [], [AZG + "splits >= 1", AZG + "splits <= 3"], 10, entities=Z4, data_files=flags(azTurret=True, azRate=5))
azs("az_turret_rate_fast", [], [AZG + "splits >= 8"], 10, entities=Z4, data_files=flags(azTurret=True, azRate=0.5))
# the rod: a main rod falls from rodHeight, splits at rodSplitAlt, at most rodSplit small rods
MZ = "return (function() local m = -1e9 for _, s in ipairs(G.UM2X.az.pool) do if s.kind == 'main' and s.busy then m = math.max(m, s.e:getPos().z) end end return m end)()"
azs("az_rod_height", [], ["maxv(track.mz) > 1300", "maxv(track.mz) < 1500"], 5, entities=[npc("npc_zombie", 300, 0)], track={"mz": MZ}, track_every=0.02, data_files=ON, cfg={"az.rodSpeed": 800})
azs("az_rod_height_cfg", [], ["maxv(track.mz) > 700", "maxv(track.mz) < 900"], 5, entities=[npc("npc_zombie", 300, 0)], track={"mz": MZ}, track_every=0.02, data_files=ON, cfg={"az.rodSpeed": 800, "az.rodHeight": 800})
azs("az_rod_ceiling", [], ["maxv(track.mz) < 420", "maxv(track.mz) > 150", AZG + "splits >= 1"], 5, world={"world": {"floor": 0, "boxes": [{"min": [-3000, -3000, 400], "max": [3000, 3000, 420]}]}},
    entities=[npc("npc_zombie", 300, 0)], track={"mz": MZ}, track_every=0.02, data_files=ON, cfg={"az.rodSpeed": 800})
azs("az_rod_split_height", [], [AZG + "splits >= 1", "math.abs(" + AZG + "splitZ - 240) < 120"], 6, entities=[npc("npc_zombie", 300, 0)], data_files=ON)
azs("az_rod_split_height_cfg", [], [AZG + "splits >= 1", "math.abs(" + AZG + "splitZ - 500) < 120"], 6, entities=[npc("npc_zombie", 300, 0)], data_files=ON, cfg={"az.rodSplitAlt": 500})
azs("az_rod_split_count", [], [AZG + "splits == 1", AZG + "fired == 4"], 4.5, entities=[npc("npc_zombie", 200 + 50 * i, 0) for i in range(6)], data_files=flags(azTurret=True, azRate=5), cfg={"az.rodSplit": 3})
azs("az_rod_split_one_per_target", [], [AZG + "splits == 1", AZG + "fired == 4"], 4.5, entities=[npc("npc_zombie", 200 + 50 * i, 0) for i in range(3)], data_files=flags(azTurret=True, azRate=5))
azs("az_rod_main_parked", [], [AZG + "splits >= 1", "last(track.vol) == 0", "last(track.pool) == 10"], 6, entities=[npc("npc_zombie", 300, 0)], track=TRK, track_every=0.25, data_files=flags(azTurret=True, azRate=5))
azs("az_rod_fall_speed", [], [AZG + "splits >= 1", "maxv(track.vol) >= 1", "track.vol[1] == 0"], 5, entities=[npc("npc_zombie", 300, 0)], track={"vol": "#G.UM2X.az.volleys"}, track_every=0.1,
    data_files=ON, cfg={"az.rodSpeed": 400, "az.rodHeight": 600})   # a slow rod is in the air for about a second before it splits
# slugs: mass, speed, life
MASSX = "return (function() local m = 0 for _, s in ipairs(G.UM2X.az.pool) do if G.isValid(s.e) then m = math.max(m, s.e:getMass()) end end return m end)()"
SPDX = "return (function() local m = 0 for _, s in ipairs(G.UM2X.az.pool) do if s.busy and s.kind == 'small' and G.isValid(s.e) then m = math.max(m, s.e:getVelocity():getLength()) end end return m end)()"
azs("az_slug_mass", [], ["maxv(track.mass) == 2300"], 6, entities=[npc("npc_zombie", 300, 0)], track={"mass": MASSX}, track_every=0.1, data_files=ON)
azs("az_slug_mass_cfg", [], ["maxv(track.mass) == 5000"], 6, entities=[npc("npc_zombie", 300, 0)], track={"mass": MASSX}, track_every=0.1, data_files=flags(azTurret=True, azMass=5000))
azs("az_slug_speed", [], ["maxv(track.spd) > 2500", "maxv(track.spd) < 3500"], 6, entities=[npc("npc_zombie", 300, 0)], track={"spd": SPDX}, track_every=0.02, data_files=ON)
# the engine caps physics speed (sv_maxvelocity); the sim caps at 4000, so a 6000 setting still reads clearly above the default 3000
azs("az_slug_speed_cfg", [], ["maxv(track.spd) > 3600"], 6, entities=[npc("npc_zombie", 800, 0)], track={"spd": SPDX}, track_every=0.01, data_files=flags(azTurret=True, azSpeed=6000, azRange=1500))
azs("az_slug_life", [], ["last(track.busy) == 0", "maxv(track.busy) >= 1"], 6, entities=[npc("npc_zombie", 300, 0, hp=5000)], track={"busy": "G.UM2X.az and G.UM2X.az.busy or 0"}, track_every=0.1,
    data_files=flags(azTurret=True, azRate=5), cfg={"az.life": 0.5})
azs("az_slug_parked_under_chip", [CHK(5.5, "local n = 0 for _, s in ipairs(UM2X.az.pool) do if not s.busy and (s.e:getPos() - chip():getPos()):getLength() > 5 then n = n + 1 end end return n == 0 and #UM2X.az.pool == 10")], [AZG + "chk == true"], 6,
    entities=[npc("npc_zombie", 300, 0)], data_files=flags(azTurret=True, azRate=5))
azs("az_no_damage_dealt_by_calls", [], [AZG + "fired >= 3"], 6, entities=[npc("npc_zombie", 300, 0, hp=5000)], data_files=ON)
# kills are counted from the stats stream too
azs("az_kills_streamed", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")], [AZG + "kills >= 1", AZC + "kills == " + AZG + "kills", AZC + "got >= 2"], 12, entities=HP60, data_files=ON)

# ---------------------------------------------------------------- repel zone
ZON = flags(azZone=True)
NPCD = "npcs[1] and dist(npcs[1].pos, Vector(0,0,0)) or 0"
azs("az_zone_push", [], ["maxv(track.d) > 230", AZG + "pushes >= 1"], 5, entities=[npc("npc_zombie", 100, 0)], track={"d": NPCD}, track_every=0.1, data_files=ZON)
azs("az_zone_outside_untouched", [], [AZG + "pushes == 0", "maxv(track.d) < 301"], 4, entities=[npc("npc_zombie", 300, 0)], track={"d": NPCD}, track_every=0.1, data_files=ZON)
azs("az_zone_radius_cfg", [], [AZG + "pushes >= 1", "maxv(track.d) > 405"], 5, entities=[npc("npc_zombie", 300, 0)], track={"d": NPCD}, track_every=0.1, data_files=flags(azZone=True, azRadius=400))
azs("az_zone_off", [], [AZG + "pushes == 0", "maxv(track.d) < 101"], 4, entities=[npc("npc_zombie", 100, 0)], track={"d": NPCD}, track_every=0.1)
azs("az_zone_push_strength", [], ["maxv(track.d) > 600"], 5, entities=[npc("npc_zombie", 100, 0)], track={"d": NPCD}, track_every=0.1, data_files=ZON, cfg={"az.push": 900})
azs("az_zone_slug", [], [AZG + "fired >= 1", "maxv(track.pool) >= 8"], 6, entities=[npc("npc_zombie", 100, 0)], track=TRK, track_every=0.25, data_files=ZON)
azs("az_zone_slug_off", [], [AZG + "pushes >= 1", AZG + "fired == 0", "maxv(track.pool) == 0"], 6, entities=[npc("npc_zombie", 100, 0)], track=TRK, track_every=0.25, data_files=flags(azZone=True, azZSlug=False))
azs("az_zone_slug_gap", [], [AZG + "fired >= 1", AZG + "fired <= 4"], 5, entities=[npc("npc_zombie", 20, 0, hp=50000)], data_files=flags(azZone=True, azRadius=60), cfg={"az.slugGap": 2, "az.push": 0})
azs("az_zone_slug_gap_short", [], [AZG + "fired >= 6"], 5, entities=[npc("npc_zombie", 20, 0, hp=50000)], data_files=flags(azZone=True, azRadius=60), cfg={"az.slugGap": 0.2, "az.push": 0})
RING = "return (function() local n = 0 for _, h in ipairs(holos) do if h.valid and h.model and h.model:find('hq_sphere', 1, true) and h.scale.x > 30 then n = n + 1 end end return n end)()"
azs("az_zone_ring", [], ["maxv(track.ring) == 1", "G.UM2X.az.ringH ~= nil"], 3, track={"ring": RING}, track_every=0.25, data_files=ZON)
azs("az_zone_ring_scale", [], ["return (function() local h = G.UM2X.az.ringH return h and math.abs(h:getScale().x - 400 / 6) < 0.5 end)()"], 3, data_files=flags(azZone=True, azRadius=400))
azs("az_zone_ring_off", [], ["maxv(track.ring) == 0", "G.UM2X.az.ringH == nil"], 3, track={"ring": RING}, track_every=0.25, data_files=flags(azZone=True, azRing=False))
azs("az_zone_ring_removed_when_zone_off", [lua(2.0, "UM2X.run('az_zone') return 1")], ["maxv(track.ring) == 1", "last(track.ring) == 0", AZG + "on == false"], 4, track={"ring": RING}, track_every=0.25, data_files=ZON)
azs("az_zone_ring_follows", [{"t": 1.0, "move": {"pos": [500, 300, 0]}}, CHK(2.5, "local h = UM2X.az.ringH return h ~= nil and (h:getPos() - owner():getPos()):getLength() < 60")], [AZG + "chk == true"], 3, data_files=ZON)
azs("az_zone_combine_ignored", [], [AZG + "pushes == 0"], 3, entities=[npc("npc_combine_s", 100, 0)], data_files=ZON)
azs("az_zone_combine_on", [], [AZG + "pushes >= 1"], 3, entities=[npc("npc_combine_s", 100, 0)], data_files=flags(azZone=True, azCombine=True))
azs("az_zone_ui", azui() + aclick([], 1.5, "az_zone"), [AZG + "zone == true", AZG + "pushes >= 1"], 4, entities=[npc("npc_zombie", 100, 0)])

# ---------------------------------------------------------------- shield wall (mirrors az_shield.json)
WALLN = lambda t, x=150, y=0, yaw=90: lua(t, "net.start('um2_azwall') net.writeVector(Vector(%s,%s,0)) net.writeFloat(%s) net.send() return 1" % (x, y, yaw))
PANEL = "return (function() for _, h in ipairs(holos) do if h.valid and h.model and h.model:find('holograms/cube', 1, true) and h.scale.y > 5 then return %s end end return 99 end)()"
azs("az_shield", [WALLN(1.0), lua(6.0, "UM2X.run('az_wall_clr') return 1")], ["maxv(track.nh) >= 1", "maxv(track.nh) <= 5", "last(track.nh) == 0", "maxv(track.fl) > 0",
    "return (function() local hi, lo = -99, 99 for i, v in ipairs(track.pb) do if v < 90 then hi = math.max(hi, v) lo = math.min(lo, v) end end return hi < 3 and lo > -3 end)()"], 9,
    world={"world": {"floor": 0, "boxes": [{"min": [150, -400, 0], "max": [500, 400, 40]}]}}, entities=[npc("npc_zombie", 50, 25, hp=60)],
    track={"nh": "#holos", "fl": "return (G.UM2X.az.walls[1] and (G.UM2X.az.walls[1].flashT or 0)) or 0", "pb": PANEL % "h.pos.z - h.scale.z * 6"}, track_every=0.1)
azs("az_wall_parts", [WALLN(1.0)], ["maxv(track.nh) == 5", "#" + AZG + "walls == 1", "#" + AZG + "walls[1].parts == 5"], 3, track={"nh": "#holos"}, track_every=0.25)
azs("az_wall_size", [WALLN(1.0)], ["return (function() local p = G.UM2X.az.walls[1].panel return math.abs(p:getScale().y * 12 - 300) < 1 and math.abs(p:getScale().z * 12 - 160) < 1 end)()"], 3)
azs("az_wall_size_cfg", [WALLN(1.0)], ["return (function() local p = G.UM2X.az.walls[1].panel return math.abs(p:getScale().y * 12 - 500) < 1 and math.abs(p:getScale().z * 12 - 250) < 1 end)()"], 3,
    data_files=flags(azWallW=500, azWallH=250))
azs("az_wall_grow", [WALLN(1.0)], ["return (function() for _, v in ipairs(track.zs) do if v > 5 and v < 150 then return true end end end)()", "last(track.zs) > 159"], 3, track={"zs": "G.UM2X.az.walls[1] and G.UM2X.az.walls[1].panel:getScale().z * 12 or -1"}, track_every=0.15, cfg={})
azs("az_wall_material", [WALLN(1.0)], ["G.UM2X.az.walls[1].panel:getMaterial():find('vortshield', 1, true) ~= nil"], 2.5)
azs("az_wall_pulse", [WALLN(1.0)], ["maxv(track.a) - minv(track.a) > 10", "maxv(track.a) <= 110"], 6, track={"a": "G.UM2X.az.walls[1] and G.UM2X.az.walls[1].panel:getColor().a or 0"}, track_every=0.1)
azs("az_wall_pulse_period_cfg", [WALLN(1.0)], ["maxv(track.a) - minv(track.a) > 10"], 6, track={"a": "G.UM2X.az.walls[1] and G.UM2X.az.walls[1].panel:getColor().a or 0"}, track_every=0.1, cfg={"az.pulse": 4})
azs("az_wall_on_ground", [WALLN(1.0, 150, 0)], ["return (function() local w = G.UM2X.az.walls[1] return math.abs(w.pos.z + 2) < 1 end)()"], 2.5)
azs("az_wall_slope_lowest", [WALLN(1.0, 150, 0, 0)], ["math.abs(G.UM2X.az.walls[1].pos.z + 2) < 1"], 2.5,
    world={"world": {"floor": 0, "boxes": [{"min": [100, -60, 0], "max": [200, 60, 40]}]}})   # the middle is on a box, the ends on the floor: the lower ground wins
azs("az_wall_on_box", [WALLN(1.0, 150, 0, 0)], ["math.abs(G.UM2X.az.walls[1].pos.z - 38) < 1"], 2.5,
    world={"world": {"floor": 0, "boxes": [{"min": [100, -400, 0], "max": [200, 400, 40]}]}})
azs("az_wall_push", [WALLN(0.5, 150, 0, 0)], ["maxv(track.x) > 180 or minv(track.x) < 120", "maxv(track.fl) > 0", AZG + "pushes >= 1"], 4, entities=[npc("npc_zombie", 150, 20, hp=5000)],
    track={"x": "npcs[1] and npcs[1].pos.x or 0", "fl": "return (G.UM2X.az.walls[1] and (G.UM2X.az.walls[1].flashT or 0)) or 0"}, track_every=0.1)
azs("az_wall_push_side_back", [WALLN(0.5, 150, 0, 0)], ["minv(track.x) < 140"], 4, entities=[npc("npc_zombie", 140, 20, hp=5000)], track={"x": "npcs[1] and npcs[1].pos.x or 0"}, track_every=0.1)
azs("az_wall_push_ignores_player_ai", [WALLN(0.5, 150, 0, 0)], [AZG + "pushes == 0"], 3, entities=[npc("npc_citizen", 150, 20)])
azs("az_wall_push_combine_ignored", [WALLN(0.5, 150, 0, 0)], [AZG + "pushes == 0"], 3, entities=[npc("npc_combine_s", 150, 20)])
azs("az_wall_far_not_pushed", [WALLN(0.5, 150, 0, 0)], [AZG + "pushes == 0"], 3, entities=[npc("npc_zombie", 150, 400)])
azs("az_wall_max", [WALLN(0.5 + 0.3 * i, 150, 100 * (i - 3)) for i in range(6)], ["#" + AZG + "walls == 4", "maxv(track.nh) <= 20"], 4, track={"nh": "#holos"}, track_every=0.25)
azs("az_wall_max_oldest_goes", [WALLN(0.5 + 0.3 * i, 150, 100 * (i - 3)) for i in range(5)], ["math.abs(" + AZG + "walls[1].pos.y + 200) < 1"], 4)
azs("az_wall_clear", [WALLN(0.5), WALLN(0.8, 150, 150), lua(1.5, "UM2X.run('az_wall_clr') return 1")], ["#" + AZG + "walls == 0", "last(track.nh) == 0", "maxv(track.nh) == 10"], 3, track={"nh": "#holos"}, track_every=0.25)
azs("az_wall_ui_clear_button", azui() + [WALLN(0.8)] + [lua(1.5, "return 1")] + aclick([], 2.2, "az_wall_clr"), ["#" + AZG + "walls == 0", AZC + "walls == 0"], 5)
azs("az_wall_no_frame_when_low", [lua(0.3, "local n = 0 while hologram.canSpawn() and hologram.hologramsLeft() > 10 do local ok, h = pcall(hologram.create, Vector(0,0,500), Angle(), 'models/holograms/cube.mdl', Vector(0.1)) if not ok then break end n = n + 1 end return n", "server"), WALLN(1.0)],
    ["#" + AZG + "walls == 1", "#" + AZG + "walls[1].parts == 1"], 3)
azs("az_wall_no_holograms", [lua(0.3, "local n = 0 while hologram.canSpawn() do local ok = pcall(hologram.create, Vector(0,0,500), Angle(), 'models/holograms/cube.mdl', Vector(0.1)) if not ok then break end n = n + 1 end return n", "server"), WALLN(1.0)],
    ["#" + AZG + "walls == 0"], 3)
aim = {"player_specs": [{"name": "Owner", "pos": [0, 0, 0], "ang": [45, 0, 0]}, {"name": "Alice", "pos": [300, 120, 0]}], "players": 2}
azs("az_wall_ui", azui() + aclick([], 1.6, "az_wall"), ["#" + AZG + "walls == 1", AZC + "walls == 1", LOGHAS % "Shield wall placed"], 5, **aim)
azs("az_wall_ui_faces_player", azui() + aclick([], 1.6, "az_wall") + [CHK(3.0, "local w = UM2X.az.walls[1] local d = (owner():getPos() - w.pos):getNormalized() return math.abs(w.f:dot(d)) > 0.9")], [AZG + "chk == true"], 5, **aim)
azs("az_wall_ui_no_aim", azui() + aclick([], 1.6, "az_wall"), ["#" + AZG + "walls == 0", LOGHAS % "Aim at the ground first"], 3, world={"world": {"floor": False}}, **{"chip_pos": [0, 0, 4]})
azs("az_wall_palette_aim", [lua(0.6, "UM2X.run('az_wall') return 1")], ["#" + AZG + "walls == 1"], 3, **aim)
azs("az_wall_removed_with_chip", [WALLN(0.8)], ["#" + AZG + "walls == 1"], 2)

# ---------------------------------------------------------------- heal station pod (mirrors scen_station)
STN = lambda t, x=300, y=0: lua(t, "net.start('um2_azstn') net.writeVector(Vector(%s,%s,0)) net.send() return 1" % (x, y))
CHG = AZG + "chg"
CHGE = lua(8.0, "UM2X.az.chg = #find.byClass('item_suitcharger') + #find.byClass('item_healthcharger') UM2X.az.chs = #find.byClass('item_suitcharger') return 1", "server")
azs("az_station", [STN(0.8), CHGE], ["#" + AZG + "stns == 1", CHG + " == 2", "maxv(track.hl) >= 30", LOGHAS % "Heal station incoming", LOGHAS % "Heal station landed"], 9, track={"hl": "#holos"}, track_every=0.25)
azs("az_station_ui_marker", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")] + mapat(1.0) + [cur(1.5, 400, 900), key(1.6, "MOUSE1"), lua(2.0, "UM2X.run('az_stn_marker') return 1")], ["#" + AZG + "stns == 1"], 4)
azs("az_station_ui_marker_none", [lua(0.6, "UM2X.run('az_stn_marker') return 1")], ["#" + AZG + "stns == 0", LOGHAS % "Place a valid marker"], 2)
azs("az_station_ui_me", azui() + aclick([], 1.6, "az_stn_me"), ["#" + AZG + "stns == 1", AZC + "stns >= 0"], 4, **aim)
azs("az_station_me_position", [lua(0.6, "UM2X.run('az_stn_me') return 1")], ["return (function() local s = G.UM2X.az.stns[1] return s and math.abs(s.L.x - 90) < 5 end)()"], 3)
azs("az_station_ui_aim", azui() + aclick([], 1.6, "az_stn_aim"), ["#" + AZG + "stns == 1"], 4, **aim)
azs("az_station_ui_aim_none", azui() + aclick([], 1.6, "az_stn_aim"), ["#" + AZG + "stns == 0", LOGHAS % "Aim at the ground first"], 3, world={"world": {"floor": False}}, **{"chip_pos": [0, 0, 4]})
azs("az_station_freecam_aim", [key(0.5, "F"), lua(1.2, "UM2X.run('az_stn_aim') return 1")], ["#" + AZG + "stns >= 0"], 3, **aim)
azs("az_station_no_ground", [STN(0.8)], ["#" + AZG + "stns == 0", LOGHAS % "no ground"], 3, world={"world": {"floor": False}}, **{"chip_pos": [0, 0, 4]})
azs("az_station_lands", [STN(0.8)], ["last(track.fall) == 0", "maxv(track.fall) == 1", "math.abs(G.UM2X.az.stns[1].root:getPos().z - (G.UM2X.az.stns[1].L.z - 2)) < 1"], 6,
    track={"fall": "G.UM2X.az.stns[1] and (G.UM2X.az.stns[1].landed and 0 or 1) or -1"}, track_every=0.25)
azs("az_station_falls_from_height", [STN(0.8)], ["maxv(track.z) > 500"], 5, track={"z": "G.UM2X.az.stns[1] and G.UM2X.az.stns[1].root:getPos().z or -1"}, track_every=0.05)
azs("az_station_faces_owner", [STN(0.8, 300, 200), CHK(4.5, "local s = UM2X.az.stns[1] local d = (owner():getPos() - s.L):getNormalized() return s.root:getForward():dot(d) > 0.9")], [AZG + "chk == true"], 5)
azs("az_station_door", [STN(0.8)], ["maxv(track.door) > 90", "minv(track.door) < 5"], 6, track={"door": "return (function() local s = G.UM2X.az.stns[1] if not s or not s.hinge or not s.landed then return 0 end local a = math.abs(math.deg(math.acos(math.max(-1, math.min(1, s.hinge:getForward():dot(s.root:getForward())))))) return a end)()"}, track_every=0.1)
azs("az_station_door_cfg", [STN(0.8)], ["maxv(track.door) > 40", "maxv(track.door) < 60"], 6, track={"door": "return (function() local s = G.UM2X.az.stns[1] if not s or not s.hinge or not s.landed then return 0 end return math.abs(math.deg(math.acos(math.max(-1, math.min(1, s.hinge:getForward():dot(s.root:getForward())))))) end)()"}, track_every=0.1, cfg={"az.station.doorOpen": 50})
azs("az_station_chargers_inside", [STN(0.8)], ["return (function() local s = G.UM2X.az.stns[1] for _, e in ipairs(s.ents) do if (e:getPos() - s.L):getLength() > 90 then return false end end return #s.ents == 2 end)()"], 9)
azs("az_station_chargers_classes", [STN(0.8), CHGE], [AZG + "chs == 1", CHG + " == 2"], 9)
azs("az_station_max", [STN(0.5, 300, 0), STN(0.8, 300, 200), STN(1.1, 300, -200)], ["#" + AZG + "stns == 2", "#" + AZG + "stns == 2 and G.UM2X.az.drops == 3"], 9)
azs("az_station_max_cfg", [STN(0.5, 300, 0), STN(0.8, 300, 200)], ["#" + AZG + "stns == 1"], 6, cfg={"az.station.max": 1})
azs("az_station_oldest_goes", [STN(0.5, 300, 0), STN(0.8, 300, 200), STN(1.1, 300, -200)], ["math.abs(G.UM2X.az.stns[1].L.y - 200) < 5", "math.abs(G.UM2X.az.stns[2].L.y + 200) < 5"], 6)
azs("az_station_life", [STN(0.8)], ["maxv(track.n) == 1", "last(track.n) == 0"], 9, track={"n": "#G.UM2X.az.stns"}, track_every=0.25, cfg={"az.station.life": 3})
azs("az_station_life_zero_stays", [STN(0.8)], ["last(track.n) == 1"], 12, track={"n": "#G.UM2X.az.stns"}, track_every=0.5)
azs("az_station_clear", [STN(0.8), lua(5.0, "UM2X.run('az_stn_clr') return 1")], ["#" + AZG + "stns == 0", "last(track.hl) <= 14"], 7, track={"hl": "#holos"}, track_every=0.25)
azs("az_station_clear_ui", azui() + [STN(1.0)] + aclick([], 6.0, "az_stn_clr"), ["#" + AZG + "stns == 0", AZC + "stns == 0"], 8)
azs("az_station_streamed", [OPEN, lua(0.9, "UM2X.go('antiz') return 1"), STN(1.2)], [AZC + "stns == 1", AZC + "got >= 1"], 5)
azs("az_station_no_holograms", [lua(0.3, "local n = 0 while hologram.canSpawn() and hologram.hologramsLeft() > 20 do local ok = pcall(hologram.create, Vector(0,0,500), Angle(), 'models/holograms/cube.mdl', Vector(0.1)) if not ok then break end n = n + 1 end return n", "server"), STN(0.8)],
    ["#" + AZG + "stns == 0", LOGHAS % "hologram limit"], 3)
azs("az_station_removed_cleanup", [STN(0.8)], ["#" + AZG + "stns == 1"], 6)
azs("az_station_rocks", [STN(0.8)], ["G.UM2X.rocks >= 1"], 6)
azs("az_station_lamp_blinks", [STN(0.8)], ["maxv(track.c) ~= minv(track.c)"], 7, track={"c": "G.UM2X.az.stns[1] and G.UM2X.az.stns[1].lamps[1] and G.UM2X.az.stns[1].lamps[1]:getColor().g or 0"}, track_every=0.1)
azs("az_station_pvs_cleared", [STN(0.8)], ["G.UM2X.view.on == false", "G.UM2X.view.set == false"], 6)

# ---------------------------------------------------------------- silent mode (mirrors scen_silent_on / scen_silent_off)
azs("az_silent_default_on", [], [AZC.replace("az.", "S.") + "silent == true", AZG + "silent == true", AZC + "sig ~= nil"], 3)   # no file, no events: silent mode is on by default
azs("az_silent_on", [], ["maxv(track.vol) >= 1", AZG + "snds == 0", AZG + "silent == true"], 10, entities=HP60, track=TRK, track_every=0.25, data_files=flags(azTurret=True, silent=True))
azs("az_silent_off", [lua(0.2, "UM2X.run('silent_toggle') return 1")], ["maxv(track.vol) >= 1", AZG + "snds >= 2", AZG + "silent == false"], 10, entities=HP60, track=TRK, track_every=0.25, data_files=ON)
azs("az_silent_ui", [lua(0.2, "UM2X.run('silent_toggle') return 1")] + azui() + aclick([], 1.5, "silent_toggle") + aclick([], 1.9, "az_turret"), ["maxv(track.vol) >= 1", AZG + "snds == 0"], 10, entities=HP60, track=TRK, track_every=0.25)
azs("az_silent_toggle_live", [lua(0.2, "UM2X.run('silent_toggle') return 1"), lua(3.5, "UM2X.run('silent_toggle') return 1")], [AZG + "snds >= 1", AZG + "silent == true", "last(track.snd) == track.snd[#track.snd - 2]"], 9, entities=HP60, track={"snd": AZG + "snds"}, track_every=0.25, data_files=flags(azTurret=True, azRate=0.5))
azs("az_silent_phys_material", [], ["G.UM2X.az.pool[1].e:getPhysMaterial() == 'gmod_silent'"], 4, entities=[npc("npc_zombie", 300, 0)], data_files=flags(azTurret=True, silent=True))
azs("az_silent_phys_material_off", [lua(0.2, "UM2X.run('silent_toggle') return 1")], ["G.UM2X.az.pool[1].e:getPhysMaterial() == 'metal'"], 4, entities=[npc("npc_zombie", 300, 0)], data_files=ON)
azs("az_silent_phys_material_switch", [lua(0.2, "UM2X.run('silent_toggle') return 1"), lua(3.0, "UM2X.run('silent_toggle') return 1")], ["G.UM2X.az.pool[1].e:getPhysMaterial() == 'gmod_silent'"], 5, entities=[npc("npc_zombie", 300, 0)], data_files=ON)
azs("az_silent_hook_blocks_own", [CHK(3.0, "local e = UM2X.az.pool[1].e return hook.run('EntityEmitSound', { Entity = e }) == false and UM2X.az.mine[e] == true")], [AZG + "chk == true"], 4,
    entities=[npc("npc_zombie", 300, 0)], data_files=flags(azTurret=True, silent=True))
azs("az_silent_hook_allows_others", [CHK(3.0, "return hook.run('EntityEmitSound', { Entity = chip() }) == nil")], [AZG + "chk == true"], 4, data_files=flags(azTurret=True, silent=True))
azs("az_silent_hook_off_allows", [lua(0.2, "UM2X.run('silent_toggle') return 1"), CHK(3.0, "local e = UM2X.az.pool[1].e return hook.run('EntityEmitSound', { Entity = e }) == nil")], [AZG + "chk == true"], 4,
    entities=[npc("npc_zombie", 300, 0)], data_files=ON)
azs("az_silent_station_on", [STN(0.8), CHGE], [AZG + "snds == 0", CHG + " == 2", "G.UM2X.az.mine[G.UM2X.az.stns[1].ents[1]] == true"], 9, data_files=flags(silent=True))
azs("az_silent_station_off", [lua(0.2, "UM2X.run('silent_toggle') return 1"), STN(0.8)], [AZG + "snds >= 3"], 7)
azs("az_silent_wall_on", [WALLN(0.8)], [AZG + "snds == 0"], 2.5, data_files=flags(silent=True))
azs("az_silent_wall_off", [lua(0.2, "UM2X.run('silent_toggle') return 1"), WALLN(0.8)], [AZG + "snds >= 1"], 2.5)
azs("az_silent_no_explosion_fx", [STN(0.8)], ["G.UM2X.snds == 0"], 7, data_files=flags(silent=True))

# ---------------------------------------------------------------- stats stream (mirrors tabs_az_stats)
azs("az_stats_menu_open", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")], [AZC + "got >= 2", AZG + "pstat >= 2", "CG.UM2X.az.pool == 0"], 6, track={"net": "net"}, track_every=0.25)
azs("az_stats_menu_closed", [], ["G.UM2X.az.pstat == nil"], 6, data_files=ON)
azs("az_stats_pool", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")], [AZC + "pool == 10", AZC + "kills == " + AZG + "kills"], 14, entities=HP60, data_files=ON)
azs("az_stats_wall_count", [OPEN, WALLN(1.0), WALLN(1.2, 150, 150)], [AZC + "walls == 2"], 6)
azs("az_stats_target", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")], [AZC + "target ~= nil or " + AZG + "target == nil"], 8, entities=Z4, data_files=ON)
azs("az_stats_target_shown", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")], [AZC + "target ~= nil"], 5, entities=[npc("npc_zombie", 300, 0)], data_files=ON, expect={"drawn_contains": ["npc_zombie"]})
azs("az_stats_unreliable_small", [OPEN, lua(0.9, "UM2X.go('antiz') return 1")], ["last(track.net) > 0"], 6, track={"net": "net"}, track_every=0.5)

# ---------------------------------------------------------------- idle cost: the think hook exists only while something is active
azs("az_idle_no_hook", [], [AZG + "on == false", "G.UM2X.az.pstat == nil"], 4)
azs("az_active_hook", [], [AZG + "on == true"], 3, data_files=ON)
azs("az_hook_removed_after_wall_clear", [WALLN(0.8), lua(1.5, "UM2X.run('az_wall_clr') return 1")], [AZG + "on == false"], 3)
azs("az_hook_wall_keeps", [WALLN(0.8)], [AZG + "on == true"], 3)
azs("az_cleanup_counts", [STN(0.8)], [AZG + "cleaned >= 2"], 6, data_files=ON)
azs("az_cleanup_pool", [], [AZG + "cleaned == 10"], 4, entities=[npc("npc_zombie", 300, 0)], data_files=ON)

# ---------------------------------------------------------------- CPU (public profile, 1200 us quota, graveltown): turret and zone against 5 zombies
npcs5 = [{"class": "npc_zombie", "model": MODELS["npc_zombie"], "pos": [-2617 + 150 + 40 * i, -13294 + 20 * i, -263.7], "health": 5000, "owner": 1} for i in range(5)]
GRAVEL = {"player_specs": [{"name": "Owner", "pos": [-2617, -13294, -263.7], "ang": [0, 0, 0]}, {"name": "Alice", "pos": [-2300, -13200, -263.7]}]}
az_cpu = dict(pub, **GRAVEL, capture=False, duration=12, events=cpu_samples(4, 11.5), data_files=flags(azTurret=True, azZone=True, azRate=1.5), entities=npcs5)
az_cpu["expect"] = {"max_errors": 0, "max_warnings": 0, "asserts": ["G.UM2X.az.fired >= 5", "G.UM2X.az.pushes >= 1"] + [cpu_med(12, "G")] + [cpu_med(2, "CG")]}   # median of cpuAverage in % of the 1200 us quota: about 7 here
json.dump(az_cpu, open(D / "cpu_az_active.json", "w"), indent=1)
az_idle = dict(pub, capture=False, duration=8, events=cpu_samples(2, 7.5), data_files=flags(azTurret=False), entities=npcs5)
az_idle["expect"] = {"max_errors": 0, "max_warnings": 0, "asserts": cpu_asserts(1.5, 0.8) + [AZG + "on == false"]}   # noise level: the active turret + zone reads about 7 on the server
json.dump(az_idle, open(D / "cpu_az_idle.json", "w"), indent=1)
az_open = dict(pub, **GRAVEL, capture=False, duration=9, events=[OPEN, lua(1.0, "UM2X.go('antiz') return 1")] + cpu_samples(3, 8.5), data_files=flags(azTurret=True, azZone=True), entities=npcs5)
az_open["expect"] = {"max_errors": 0, "max_warnings": 0, "asserts": [cpu_med(14, "G"), cpu_med(25, "CG")]}
json.dump(az_open, open(D / "cpu_az_tab.json", "w"), indent=1)

# frames for a look (mirrors scen_az_vis): the volley in flight and after the split
azs("az_turret_vis", [], ["maxv(track.vol) >= 1"], 6, entities=HP60, track=TRK, track_every=0.25, data_files=ON, capture={"times": [2.5, 2.6, 2.7, 3.0]})
