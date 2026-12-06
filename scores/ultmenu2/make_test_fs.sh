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
P
