#!/bin/bash
# Dumps UM2X.rect at 1920x1080 (every tab, palette open) into scores/ultmenu2/rects.json. Uses world2.json (3 players, NPCs, props).
cd "$(dirname "$0")/../.." || exit 1
SC=$(mktemp --suffix=.json)
OUT=$(mktemp -d)
python3 - "$SC" <<'P'
import json, sys
w = json.load(open("scores/ultmenu2/world2.json"))
ev = [{"t": 0.5, "key": "INSERT"}, {"t": 1.0, "lua": "return json.encode(UM2X.rect)", "realm": "owner"}]
t = 1.1
tabs = ["settings", "players", "server", "chips", "npcs", "inspect", "perms", "camera", "travel", "build", "walls", "antiz"]
for tab in tabs:
    ev.append({"t": t, "lua": "UM2X.go('%s') return 1" % tab, "realm": "owner"})
    if tab == "travel":
        ev.append({"t": t + 0.2, "lua": "UM2X.run('wp_here') return 1", "realm": "owner"})
    if tab == "players":
        ev.append({"t": t + 1.3, "lua": "UM2X.pl.sel = UM2X.pl.list[2] return 1", "realm": "owner"})
    ev.append({"t": t + 2.6, "lua": "return json.encode(UM2X.rect)", "realm": "owner"})
    t += 2.8
ev += [{"t": t, "key": "TAB"}, {"t": t + 0.4, "lua": "return json.encode(UM2X.rect)", "realm": "owner"},
       {"t": t + 0.8, "key": "ESCAPE"}, {"t": t + 1.0, "lua": "UM2X.run('cam_maphere') return 1", "realm": "owner"},
       {"t": t + 2.0, "lua": "return json.encode(UM2X.mrect)", "realm": "owner"}]
t += 1
sc = dict(w, duration=t + 2.5, resolution=[1920, 1080], capture=False, events=ev)
json.dump(sc, open(sys.argv[1], "w"))
P
python3 sfsim-iterate/scripts/sfsim.py run chips/ultmenu2/main.txt -s "$SC" --no-story --no-frames -o "$OUT" >/dev/null 2>&1
python3 - "$OUT" <<'P'
import sys, json, glob
rep = json.load(open(glob.glob(sys.argv[1] + "/**/report.json", recursive=True)[0]))
outs = [json.loads(p[2].split("[lua] ", 1)[1]) for p in rep["prints"] if "[lua] {" in p[2]]
names = ["overview", "settings", "players", "server", "chips", "npcs", "inspect", "perms", "camera", "travel", "build", "walls", "antiz", "palette", "map"]
d = {"resolution": [1920, 1080]}
d.update(dict(zip(names, outs)))
json.dump(d, open("scores/ultmenu2/rects.json", "w"), indent=1, sort_keys=True)
print("rects.json:", {k: len(v) for k, v in d.items() if isinstance(v, dict)})
P
rm -rf "$SC" "$OUT"
