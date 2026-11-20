#!/usr/bin/env python3
"""Write a saved aitune tune (garrysmod/data/aitune/<name>.json) back into a chip's DEFAULTS block.

usage: export.py <tune.json> <chip.txt> [--out new_chip.txt]
The chip must contain exactly one  local DEFAULTS = [==[ ... ]==]  block (see specs/mech_v3.md).
Without --out the chip is rewritten in place; use --out to make a new version (never overwrite a working one).
"""
import json
import re
import sys


def fmt(d):
    # cfg: sorted, several keys per line; parts: one part per line (readable diffs)
    cfg = d.get("cfg", {})
    keys = sorted(cfg)
    cfg_lines = []
    for i in range(0, len(keys), 6):
        cfg_lines.append("    " + ", ".join(f'"{k}": {json.dumps(cfg[k])}' for k in keys[i:i + 6]))
    parts = d.get("parts", {})
    part_lines = [f'    "{k}": {json.dumps(parts[k], separators=(", ", ": "))}' for k in sorted(parts)]
    return ('{\n  "cfg": {\n' + ",\n".join(cfg_lines) + '\n  },\n  "parts": {\n'
            + ",\n".join(part_lines) + "\n  }\n}")


def main():
    a = sys.argv[1:]
    if len(a) < 2:
        sys.exit(__doc__)
    tune, chip = a[0], a[1]
    out = a[a.index("--out") + 1] if "--out" in a else chip
    d = json.load(open(tune))
    for k in ("cfg", "parts"):
        if not isinstance(d.get(k), dict):
            sys.exit(f"tune file has no '{k}' table")
    src = open(chip).read()
    pat = re.compile(r"(local\s+DEFAULTS\s*=\s*\[==\[)(.*?)(\]==\])", re.S)
    m = pat.findall(src)
    if len(m) != 1:
        sys.exit(f"expected exactly one DEFAULTS [==[ ]==] block, found {len(m)}")
    old = json.loads(m[0][1])
    missing = set(old["parts"]) - set(d["parts"])
    if missing:
        sys.exit(f"tune is missing parts the chip has: {sorted(missing)}")
    new = pat.sub(lambda mm: mm.group(1) + "\n" + fmt(d) + "\n" + mm.group(3), src)
    open(out, "w").write(new)
    changed = [k for k in sorted(set(old["cfg"]) | set(d["cfg"])) if old["cfg"].get(k) != d["cfg"].get(k)]
    pchanged = [k for k in sorted(d["parts"]) if old["parts"].get(k) != d["parts"][k]]
    print(f"wrote {out}\ncfg changed: {changed}\nparts changed: {pchanged}")


if __name__ == "__main__":
    main()
