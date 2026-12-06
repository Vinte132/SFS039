#!/bin/bash
# Builds chips/ultmenu2/test_fs.txt: main.txt with a fake in-memory file library (client), so scenarios can read what was saved.
cd "$(dirname "$0")/../.." || exit 1
python3 - <<'P'
src = open("chips/ultmenu2/main.txt").read().split("\n")
fake = [
    "if CLIENT then",
    "    FAKEFS = {}",
    "    file = { read = function(n) return FAKEFS[n] end, write = function(n, d) FAKEFS[n] = d end }",
    "end",
]
i = next(k for k, l in enumerate(src) if l.startswith("--@shared"))
open("chips/ultmenu2/test_fs.txt", "w").write("\n".join(src[:i + 1] + fake + src[i + 1:]))
# deny variant: a saved file exists but every read errors (permission denied); writes would overwrite it
deny = [
    "if CLIENT then",
    "    FAKEFS = { ['ultimate_menu2.json'] = '{\"v\":1,\"s\":{},\"profiles\":[{\"name\":\"keep\"}],\"maps\":{}}' }",
    "    FAKEFS_ORIG = FAKEFS['ultimate_menu2.json']",
    "    file = { read = function(n) error('permission denied') end, write = function(n, d) FAKEFS[n] = d end }",
    "end",
]
open("chips/ultmenu2/test_fs_deny.txt", "w").write("\n".join(src[:i + 1] + deny + src[i + 1:]))
P
