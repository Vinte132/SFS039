"""Drift table: how much of a rebuilt chip still matches the original Ult_menu code.

Usage: python3 tools/drift.py [new_chip ...]   (default: chips/ultmenu2/main.txt)
Compares non-blank, whitespace-stripped lines with difflib (longest matching blocks, in order).
"""
import difflib
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
REFS = {"orig": ROOT / "chips/ultmenu/orig.txt", "Ult_menu01": ROOT / "chips/ultmenu/Ult_menu01.txt"}


def lines(p):
    return [l.strip() for l in open(p, encoding="utf-8", errors="replace") if l.strip()]


def shared(a, b):
    sm = difflib.SequenceMatcher(None, a, b, autojunk=False)
    return sum(m.size for m in sm.get_matching_blocks())


def trivial(l):  # lines like "end", "}", "else" match everywhere and say nothing about copying
    return len(l) < 12


targets = sys.argv[1:] or [str(ROOT / "chips/ultmenu2/main.txt")]
refs = {k: lines(v) for k, v in REFS.items()}
print("| chip | lines | shared with orig | shared with Ult_menu01 | shared (lines ≥12 chars) |")
print("|---|---|---|---|---|")
for t in targets:
    new = lines(t)
    row = [pathlib.Path(t).name, str(len(new))]
    for k in REFS:
        row.append(f"{shared(refs[k], new) / max(len(new), 1):.1%}")
    big_new = [l for l in new if not trivial(l)]
    big_ref = [l for l in refs["Ult_menu01"] if not trivial(l)]
    row.append(f"{shared(big_ref, big_new) / max(len(big_new), 1):.1%}")
    print("| " + " | ".join(row) + " |")
