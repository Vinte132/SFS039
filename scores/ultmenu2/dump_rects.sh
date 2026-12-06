#!/bin/bash
# Dumps UM2X.rect at 1920x1080 (Overview, Settings, palette open) into scores/ultmenu2/rects.json
cd "$(dirname "$0")/../.." || exit 1
SC=$(mktemp --suffix=.json)
OUT=$(mktemp -d)
cat > "$SC" <<'J'
{"duration":3,"players":1,"resolution":[1920,1080],"capture":false,
"events":[{"t":0.5,"key":"INSERT"},{"t":1.0,"lua":"return json.encode(UM2X.rect)","realm":"client"},
{"t":1.1,"lua":"UM2X.tab='settings' return 1","realm":"client"},
{"t":1.5,"lua":"return json.encode(UM2X.rect)","realm":"client"},
{"t":1.6,"key":"TAB"},{"t":2.0,"lua":"return json.encode(UM2X.rect)","realm":"client"}]}
J
python3 sfsim-iterate/scripts/sfsim.py run chips/ultmenu2/main.txt -s "$SC" --no-story --no-frames -o "$OUT" >/dev/null 2>&1
python3 - "$OUT" <<'P'
import sys, json, re, glob
rep = json.load(open(glob.glob(sys.argv[1] + "/**/report.json", recursive=True)[0]))
outs = [json.loads(p[2].split("[lua] ", 1)[1]) for p in rep["prints"] if "[lua] {" in p[2]]
d = {"resolution": [1920, 1080], "overview": outs[0], "settings": outs[1], "palette": outs[2]}
json.dump(d, open("scores/ultmenu2/rects.json", "w"), indent=1, sort_keys=True)
print("rects.json:", {k: len(v) for k, v in d.items() if isinstance(v, dict)})
P
rm -rf "$SC" "$OUT"
