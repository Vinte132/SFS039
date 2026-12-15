#!/usr/bin/env python3
"""Mechanical one-file bundle of a chip with --@include files (no code changes).

Each included file becomes a module function in __TE_MODS; a local `require` shadow runs it once and caches the
result, like SF's require. Directive lines (--@...) of included files are dropped; the entry keeps its own.

  python3 scores/think_research/bundle_engine.py chips/think_research/think_engine_demo.txt --root chips \
          -o bundles/think_engine_demo.txt
"""
import argparse, os, re

INC = re.compile(r"^--@include\s+(\S+)")


def read(path):
    return open(path, encoding="utf-8").read().splitlines()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("entry")
    ap.add_argument("--root", required=True)
    ap.add_argument("-o", required=True)
    a = ap.parse_args()
    root = os.path.abspath(a.root)
    order, seen = [], set()

    def visit(rel):
        if rel in seen:
            return
        seen.add(rel)
        for ln in read(os.path.join(root, rel)):
            m = INC.match(ln)
            if m:
                visit(m.group(1))
        order.append(rel)

    entry_rel = os.path.relpath(os.path.abspath(a.entry), root)
    lines = read(a.entry)
    for ln in lines:
        m = INC.match(ln)
        if m:
            visit(m.group(1))
    head = [ln for ln in lines if ln.startswith("--@") and not INC.match(ln)]
    body = [ln for ln in lines if not ln.startswith("--@")]
    out = head + [f"-- one-file bundle of {entry_rel} (+ {', '.join(order)}), made by scores/think_research/bundle_engine.py",
                  "local __TE_MODS, __TE_CACHE = {}, {}"]
    for rel in order:
        out.append(f'__TE_MODS["{rel}"] = function()')
        out += [ln for ln in read(os.path.join(root, rel)) if not ln.startswith("--@")]
        out.append("end")
    out += ["local function require(p)",
            "    local c = __TE_CACHE[p]",
            "    if c == nil then c = __TE_MODS[p]() if c == nil then c = true end __TE_CACHE[p] = c end",
            "    return c",
            "end"]
    out += body
    open(a.o, "w", encoding="utf-8").write("\n".join(out) + "\n")
    print("wrote", a.o, len(out), "lines; modules:", ", ".join(order))


if __name__ == "__main__":
    main()
