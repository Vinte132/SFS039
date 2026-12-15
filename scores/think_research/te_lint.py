#!/usr/bin/env python3
"""Static check for think_engine files (the starfallex-chips lint scripts are not on this host).

Per file: (1) LuaJIT parse (luajit -bl), (2) every global read/write from the bytecode listing (GGET/GSET),
(3) each global read must be a Lua builtin, an SF library/function name in sfsim's api_index.tsv, or a global the
chips define on purpose (ALLOWED_SET); each global write must be in ALLOWED_SET, (4) method names called on
SF types (":name(") must exist in api_index.tsv. Prints one line per warning; exit 1 if any.

  python3 scores/think_research/te_lint.py chips/think_research/think_engine.txt ...
"""
import csv, os, re, subprocess, sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LJ = os.path.expanduser("/root/.cache/sfsim/LuaJIT/src/luajit")
API = os.path.join(REPO, "sfsim-iterate", "scripts", "engine", "api_index.tsv")
LUA = {"assert", "error", "ipairs", "pairs", "next", "pcall", "print", "select", "tonumber", "tostring", "type",
       "unpack", "setmetatable", "getmetatable", "rawget", "rawset", "require", "math", "string", "table", "bit",
       "coroutine", "os"}
ALLOWED_SET = {"TR_STATE", "TR_setup", "TE_TEST", "TE_EDGE"}


def api():
    libs, funcs, methods = set(), set(), set()
    with open(API) as f:
        for r in csv.DictReader(f, delimiter="\t"):
            libs.add(r["owner"])
            if r["kind"] == "function":
                funcs.add(r["name"])
            methods.add(r["name"])
    return libs, funcs, methods


def main():
    libs, funcs, methods = api()
    known = LUA | libs | funcs | {"Vector", "Angle", "Color", "chip", "owner", "cpuUsed", "cpuMax", "cpuAverage"}
    env = dict(os.environ, LUA_PATH=os.path.join(os.path.dirname(LJ), "?.lua") + ";;")
    warns = 0
    for path in sys.argv[1:]:
        p = subprocess.run([LJ, "-bl", path], capture_output=True, text=True, env=env)
        if p.returncode != 0:
            print(f"{path}: PARSE ERROR {p.stderr.strip()}")
            warns += 1
            continue
        gets, sets = set(), set()
        for ln in p.stdout.splitlines():
            m = re.search(r"\b(GGET|GSET)\b.*;\s*\"([^\"]+)\"", ln)
            if m:
                (gets if m.group(1) == "GGET" else sets).add(m.group(2))
        src = open(path).read()
        for g in sorted(gets - known - ALLOWED_SET):
            print(f"{path}: unknown global read '{g}'")
            warns += 1
        for g in sorted(sets - ALLOWED_SET):
            print(f"{path}: global write '{g}'")
            warns += 1
        for m in sorted(set(re.findall(r":([A-Za-z_]\w*)\(", re.sub(r"--[^\n]*", "", src)))):
            if m not in methods:
                print(f"{path}: method ':{m}(' not in the SF API index")
                warns += 1
        print(f"{path}: parse ok, globals read {len(gets)}, written {sorted(sets)}")
    print(f"warnings: {warns}")
    sys.exit(1 if warns else 0)


if __name__ == "__main__":
    main()
