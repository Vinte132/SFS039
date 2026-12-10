#!/usr/bin/env python3
"""Build sfsim's API index from a StarfallEx checkout.

A faithful port of StarfallEx's editor/docs.lua scanner (the code that builds SF Helper), plus
SF.RegisterType inheritance, enum tables, hook realms and backward-compat aliases.

usage: gen_api.py <StarfallEx>/lua/starfall <out_dir> [<addon>/lua/starfall ...]
An addon folder is another addon's lua/starfall (libs_sh, libs_sv, libs_cl) whose libraries are added to the index,
for servers that run Starfall library addons (for example starfall_express).
writes: <out_dir>/sfapi.lua (compact, loaded by the engine), api_index.tsv (lookup + descriptions)
"""
import json, os, re, subprocess, sys

GENERIC = {"boolean", "number", "string", "table", "function", "thread", "...", "any", "nil"}


def realm_of(path):
    d = os.path.basename(os.path.dirname(path))
    return {"libs_sv": "server", "libs_sh": "shared", "libs_cl": "client"}[d]


def scan(src, file_realm, relpath, out):
    lines = src.splitlines()
    parsing = None
    i = 0
    n = len(lines)

    def finish(p, nextline, lineno):
        if not p.get("class"):
            if "function" in nextline:
                p["class"] = "function"
            else:
                return
        if not p.get("name"):
            if p["class"] in ("function", "table"):
                p["name"] = nextline
            else:
                return
        p["description"] = "\n".join(p["description"]).strip()
        p["defline"] = lineno
        out.append(p)

    while i < n:
        line = lines[i]
        if parsing is not None:
            m = re.match(r"^\s*-{2,}(.*)$", line)
            if m:
                parse_attr(parsing, m.group(1))
            else:
                j = i
                while j < n and not lines[j].strip():
                    j += 1
                finish(parsing, lines[j] if j < n else "", j + 1)
                parsing = None
                i = j
                if j >= n:
                    break
                line = lines[i]
        if parsing is None:
            m = re.match(r"^\s*---(.*)$", line)
            if m:
                parsing = {"description": [m.group(1)], "realm": file_realm, "path": f"{relpath}:{i + 1}"}
        i += 1
    if parsing is not None:
        finish(parsing, "", n)


def parse_attr(p, data):
    m = re.match(r"^\s*@(\w+)\s*(.*)$", data)
    if not m:
        last = p.get("_last")
        if last and p.get(last):
            p[last][-1]["description"] += " " + data.strip()
        else:
            p["description"].append(data.strip())
        return
    a, v = m.group(1), m.group(2)
    if a in ("client", "server", "shared"):
        p["realm"] = a
    elif a == "class":
        p["class"] = v.strip()
    elif a == "name":
        p["name"] = v.strip()
    elif a == "libtbl":
        p.setdefault("libtbl", []).append(v.strip())
    elif a == "param":
        mm = re.match(r"\s*([\w.?|]+)\s*([\w.]+)\s*(.*)", v)
        if mm:
            p.setdefault("params", []).append({"type": mm.group(1), "name": mm.group(2), "description": mm.group(3), "value": v})
            p["_last"] = "params"
            return
    elif a == "return":
        mm = re.match(r"\s*([\w.?|]+)\s*(.*)", v)
        if mm:
            p.setdefault("returns", []).append({"type": mm.group(1), "description": mm.group(2), "value": v})
            p["_last"] = "returns"
            return
    elif a == "field":
        mm = re.match(r"\s*(\w+)\s*(.*)", v)
        if mm:
            p.setdefault("fields", []).append({"name": mm.group(1), "description": mm.group(2)})
            p["_last"] = "fields"
            return
    p["_last"] = None


def valid_type(t, types):
    if t in types or t in GENERIC:
        return True
    if "|" in t:
        return all(s in types or s in GENERIC for s in t.split("|"))
    m = re.match(r"\.\.\.(\w+)\??", t)
    if m and (m.group(1) in types or m.group(1) in GENERIC):
        return True
    m = re.match(r"(\w+)\??", t)
    return bool(m and (m.group(1) in types or m.group(1) in GENERIC))


def short_realm(r):
    return {"server": "sv", "client": "cl", "shared": "sh"}[r]


def main():
    root, outdir, addons = sys.argv[1], sys.argv[2], sys.argv[3:]
    os.makedirs(outdir, exist_ok=True)
    items = []
    files = []
    for base in [root] + addons:
        for d in ("libs_sh", "libs_sv", "libs_cl"):
            if not os.path.isdir(os.path.join(base, d)):
                continue
            for f in sorted(os.listdir(os.path.join(base, d))):
                if f.endswith(".lua"):
                    files.append((base, os.path.join(base, d, f)))
    inherits = {}
    for base, f in files:
        src = open(f, encoding="utf-8", errors="replace").read()
        rel = os.path.relpath(f, base)
        scan(src, realm_of(f), rel, items)
        for m in re.finditer(r'RegisterType\(\s*"(\w+)"\s*,[^,]*,[^,]*,[^,)]*(?:,\s*"(\w+)")?', src):
            if m.group(2):
                inherits[m.group(1)] = m.group(2)

    libs, types, hooks, directives = {}, {}, {}, {}
    tbl2lib = {}
    for it in items:
        c = it.get("class")
        if c in ("library", "type"):
            dst = libs if c == "library" else types
            dst[it["name"]] = {"realm": it["realm"], "desc": it["description"], "methods": {}, "tables": {}, "fields": [f["name"] for f in it.get("fields", [])], "path": it["path"]}
            for t in it.get("libtbl", []):
                tbl2lib[t] = (c, it["name"])
        elif c == "hook":
            hooks[it["name"]] = it
        elif c == "directive":
            directives[it["name"]] = it
    for it in items:
        c = it.get("class")
        if c not in ("function", "table", "field"):
            continue
        m = re.search(r"([\w]+)\s*[.:]\s*([\w]+)", it["name"])
        if not m or m.group(1) not in tbl2lib:
            continue
        kind, lname = tbl2lib[m.group(1)]
        fname = m.group(2)
        owner = (libs if kind == "library" else types)[lname]
        if c == "function":
            params = []
            for p in it.get("params", []):
                if valid_type(p["type"], types):
                    params.append((p["type"], p["name"], p["description"]))
                else:
                    mm = re.match(r"\s*([\w.]+)\s*(.*)", p["value"])
                    params.append(("any", mm.group(1) if mm else "?", mm.group(2) if mm else ""))
            rets = []
            for r in it.get("returns", []):
                rets.append((r["type"] if valid_type(r["type"], types) else "any", r["description"]))
            owner["methods"][fname] = {"realm": it["realm"], "params": params, "returns": rets, "desc": it["description"], "path": it["path"], "defline": it.get("defline", 0)}
        elif c == "table":
            owner["tables"][fname] = {"realm": it["realm"], "desc": it["description"]}
        else:
            owner["fields"].append(fname)

    for t, p in inherits.items():
        if t in types:
            types[t]["inherits"] = p

    enums = build_enums(root)

    # SF.Instance:DoAliases (instance.lua): backward-compat names
    aliases = {}
    inst = open(os.path.join(root, "instance.lua"), encoding="utf-8").read()
    for m in re.finditer(r"self\.env\.(\w+)\s*=\s*self\.env\.(\w+)\b", inst):
        aliases[m.group(1)] = m.group(2)

    extract_middleclass(root, outdir)
    write_perms(os.path.join(outdir, "sfperms.lua"), root, libs, types)
    write_lua(os.path.join(outdir, "sfapi.lua"), libs, types, hooks, directives, enums, aliases)
    write_tsv(os.path.join(outdir, "api_index.tsv"), libs, types, hooks)
    commit = ""
    try:
        commit = subprocess.check_output(["git", "-C", root, "log", "-1", "--format=%h %cs"], text=True).strip()
    except Exception:
        pass
    nf = sum(len(l["methods"]) for l in libs.values()) + sum(len(t["methods"]) for t in types.values())
    def addon_id(a):
        top = os.path.abspath(os.path.join(a, "..", ".."))
        try:
            return os.path.basename(top) + " " + subprocess.check_output(["git", "-C", top, "log", "-1", "--format=%h %cs"], text=True).strip()
        except Exception:
            return os.path.basename(top)
    meta = {"commit": commit, "functions": nf, "libraries": len(libs), "types": len(types), "hooks": len(hooks), "enums": len(enums)}
    if addons:
        meta["addons"] = [addon_id(a) for a in addons]
    json.dump(meta, open(os.path.join(outdir, "sfapi_meta.json"), "w"), indent=1)
    print(json.dumps(meta))


def write_perms(path, root, libs, types):
    """Permission rules: privilege defaults per provider, and which privilege each API function checks.

    Only checks that always run are recorded (one indent level inside the function); conditional
    checks are listed with cond=true and the engine does not enforce them."""
    privs = {}
    srcs = {}
    for d in ("libs_sh", "libs_sv", "libs_cl"):
        for f in sorted(os.listdir(os.path.join(root, d))):
            if not f.endswith(".lua"):
                continue
            src = open(os.path.join(root, d, f), encoding="utf-8", errors="replace").read()
            srcs[f"{d}/{f}"] = src.splitlines()
            for m in re.finditer(r'registerprivilege\s*\(\s*"([\w.]+)"\s*,\s*"[^"]*"\s*,\s*"(?:[^"\\]|\\.)*"\s*(?:,\s*(.*))?\)\s*$', src, re.M | re.I):
                cfg = m.group(2) or ""
                pv = {}
                mm = re.search(r"client\s*=\s*(?:\(CLIENT and )?\{\s*(?:default\s*=\s*(\d+))?\s*\}", cfg)
                if mm:
                    pv["cl"] = int(mm.group(1) or 3)
                mm = re.search(r"usergroups\s*=\s*\{\s*(?:default\s*=\s*(\d+))?\s*\}", cfg)
                pv["sv"] = int(mm.group(1)) if mm and mm.group(1) else 2
                if re.search(r"entities\s*=", cfg):
                    pv["ent"] = 1
                if d == "libs_cl":
                    pv.pop("sv", None)
                privs[m.group(1)] = pv
    fnp = {}

    def body_checks(m):
        rel, _ = m["path"].rsplit(":", 1)
        lines = srcs.get(rel)
        if not lines:
            return None
        i = m["defline"] - 1
        if i >= len(lines) or "function" not in lines[i]:
            return None
        indent = re.match(r"^(\s*)", lines[i]).group(1)
        out = []
        for j in range(i + 1, min(i + 400, len(lines))):
            ln = lines[j]
            if ln.rstrip() == indent + "end":
                break
            mm = re.match(r'^(\s*)(.*?)checkpermission\s*\(\s*instance\s*,\s*(.+?)\s*,\s*"([\w.]+)"\s*\)', ln)
            if mm and mm.group(4) in privs:
                cond = not (mm.group(1) == indent + "\t" and mm.group(2) == "")
                out.append((mm.group(4), cond))
            mm = re.match(r'^(\s*)if instance\.player ~= LocalPlayer\(\) then SF\.Throw\("([^"]*)"', ln)
            if mm and mm.group(1) == indent + "\t":
                out.append(("@owner:" + mm.group(2), False))
        return out

    for ln_, L in libs.items():
        for k, m in L["methods"].items():
            c = body_checks(m)
            if c:
                fnp[(k if ln_ == "builtins" else f"{ln_}.{k}")] = c
    for tn, T in types.items():
        for k, m in T["methods"].items():
            c = body_checks(m)
            if c:
                fnp[f"{tn}:{k}"] = c
    o = ["-- generated by tools/gen_api.py from StarfallEx source: permission defaults and per-function checks",
         "-- privs[id] = {cl = client setting (1 own chip, 2 friends, 3 anyone, 4 blocked, 5 HUD), sv = usergroup setting (1 admin, 2 anyone, 3 no one), ent = entity provider}",
         "return {privs={"]
    for k in sorted(privs):
        o.append(f"[{lua_str(k)}]={{" + ",".join(f"{a}={b}" for a, b in sorted(privs[k].items())) + "},")
    o.append("},fn={")
    for k in sorted(fnp):
        o.append(f"[{lua_str(k)}]={{" + ",".join("{" + lua_str(a) + ("," + "true" if c else "") + "}" for a, c in fnp[k]) + "},")
    o.append("}}")
    open(path, "w", encoding="utf-8").write("\n".join(o) + "\n")


def extract_middleclass(root, outdir):
    """SF ships middleclass (MIT) inside sflib.lua for class(); copy that exact code."""
    lines = open(os.path.join(root, "sflib.lua"), encoding="utf-8").read().splitlines()
    try:
        a = next(i for i, l in enumerate(lines) if "local middleclass = {" in l)
        b = next(i for i in range(a, len(lines)) if "SF.CheckLuaType" in lines[i])
    except StopIteration:
        return
    body = "\n".join(lines[a:b])
    out = ("-- middleclass v4.1.1 (MIT, kikito) as bundled in StarfallEx sflib.lua; extracted by gen_api.py\n"
           "local istable = function(v) return type(v) == 'table' end\nlocal isfunction = function(v) return type(v) == 'function' end\nlocal isstring = function(v) return type(v) == 'string' end\n" + body +
           "\nreturn function(name, super)\n  if type(name) ~= 'string' then error(\"bad argument #1 to 'class' (string expected)\", 2) end\n"
           "  return super and super:subclass(name) or _includeMixin(_createClass(name), DefaultMixin)\nend\n")
    open(os.path.join(outdir, "middleclass.lua"), "w", encoding="utf-8").write(out)


def build_enums(root):
    """Enum tables: run libs_sh/enum.lua is GMod-dependent, so parse its literal tables instead."""
    src = open(os.path.join(root, "libs_sh", "enum.lua"), encoding="utf-8").read()
    enums = {}
    # pattern: local _NAME = { ["KEY"] = value, ... } or env.NAME = { KEY = value }
    for m in re.finditer(r"(?:env\.|local\s+)_?(\w+)\s*=\s*\{(.*?)\n\}", src, re.S):
        name, body = m.group(1), m.group(2)
        vals = {}
        for mm in re.finditer(r'(?:\["(\w+)"\]|\b([A-Z_][A-Z0-9_]*))\s*=\s*([^,\n]+)', body):
            k = mm.group(1) or mm.group(2)
            v = mm.group(3).strip()
            vals[k] = v
        if vals and name.isupper():
            enums[name] = vals
    return enums


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "") + '"'


def fn_sig(m):
    ps = ",".join(f"{t} {n}" for t, n, _ in m["params"])
    rs = ",".join(t for t, _ in m["returns"])
    return lua_str(f"{short_realm(m['realm'])}|{ps}|{rs}|{m['path']}")


def write_lua(path, libs, types, hooks, directives, enums, aliases):
    o = ["-- generated by tools/gen_api.py from StarfallEx source. Format: \"realm|type name,...|ret,...|file:line\"", "return {"]
    o.append("libs={")
    for ln in sorted(libs):
        L = libs[ln]
        o.append(f"[{lua_str(ln)}]={{realm={lua_str(short_realm(L['realm']))},")
        o.append("fn={" + ",".join(f"[{lua_str(k)}]={fn_sig(v)}" for k, v in sorted(L["methods"].items())) + "},")
        o.append("tables={" + ",".join(f"[{lua_str(k)}]={lua_str(short_realm(v['realm']))}" for k, v in sorted(L["tables"].items())) + "},")
        o.append("fields={" + ",".join(lua_str(f) for f in L["fields"]) + "}},")
    o.append("},types={")
    for tn in sorted(types):
        T = types[tn]
        inh = f"inherits={lua_str(T['inherits'])}," if T.get("inherits") else ""
        o.append(f"[{lua_str(tn)}]={{realm={lua_str(short_realm(T['realm']))},{inh}")
        o.append("fn={" + ",".join(f"[{lua_str(k)}]={fn_sig(v)}" for k, v in sorted(T["methods"].items())) + "}},")
    o.append("},hooks={")
    for hn in sorted(hooks):
        h = hooks[hn]
        ps = ",".join(f"{p['type']} {p['name']}" for p in h.get("params", []))
        o.append(f"[{lua_str(hn.lower())}]={lua_str(short_realm(h['realm']) + '|' + ps + '|' + hn)},")
    o.append("},directives={" + ",".join(f"[{lua_str(d)}]=true" for d in sorted(directives)) + "},")
    o.append("aliases={" + ",".join(f"[{lua_str(k)}]={lua_str(v)}" for k, v in sorted(aliases.items())) + "},")
    o.append("enums={")
    for en in sorted(enums):
        vals = []
        for k, v in sorted(enums[en].items()):
            if re.match(r"^-?(0x[0-9a-fA-F]+|\d+(\.\d+)?)$", v):
                vals.append(f"[{lua_str(k)}]={v}")
            elif re.match(r'^"[^"]*"$', v):
                vals.append(f"[{lua_str(k)}]={v}")
            else:
                vals.append(f"[{lua_str(k)}]={lua_str(v)}")  # GMod constant name; engine maps it
        o.append(f"[{lua_str(en)}]={{" + ",".join(vals) + "},")
    o.append("}}")
    open(path, "w", encoding="utf-8").write("\n".join(o) + "\n")


def write_tsv(path, libs, types, hooks):
    rows = ["owner\tkind\tname\trealm\tparams\treturns\tsource\tdescription"]
    clean = lambda s: re.sub(r"\s+", " ", s or "").strip()
    for ln, L in sorted(libs.items()):
        for k, m in sorted(L["methods"].items()):
            rows.append("\t".join([ln, "function", k, m["realm"], ", ".join(f"{t} {n}" for t, n, _ in m["params"]), ", ".join(t for t, _ in m["returns"]), m["path"], clean(m["desc"])]))
        for k, v in sorted(L["tables"].items()):
            rows.append("\t".join([ln, "table", k, v["realm"], "", "", "", clean(v["desc"])]))
    for tn, T in sorted(types.items()):
        rows.append("\t".join([tn, "type", tn, T["realm"], "", T.get("inherits", ""), T["path"], clean(T["desc"])]))
        for k, m in sorted(T["methods"].items()):
            rows.append("\t".join([tn, "method", k, m["realm"], ", ".join(f"{t} {n}" for t, n, _ in m["params"]), ", ".join(t for t, _ in m["returns"]), m["path"], clean(m["desc"])]))
    for hn, h in sorted(hooks.items()):
        rows.append("\t".join(["hook", "hook", hn, h["realm"], ", ".join(f"{p['type']} {p['name']}" for p in h.get("params", [])), "", h["path"], clean(h["description"])]))
    open(path, "w", encoding="utf-8").write("\n".join(rows) + "\n")


if __name__ == "__main__":
    main()
