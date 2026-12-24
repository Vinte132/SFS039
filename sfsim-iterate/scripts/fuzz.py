"""sfsim fuzz: coverage-guided scenario fuzzer for StarfallEx chips (references/fuzz.md).

Mutates scenario EVENTS (not bytes) of seed scenarios, guided by chip line coverage, through sfsim's worker pool.
Oracles: Lua errors (minus the seed's own), CPU over quota, net errors, hangs, hologram/entity growth, --rules asserts.
Every new fail signature is minimized (ddmin over event units, then duration, then cfg changes) and written as a
drop-in regression scenario DIR/fuzz_<hash>.json that fails now and passes once the bug is fixed.
"""
import hashlib, json, math, os, random, re, sys, threading, time

import sfsim

# seed keys that are the author's checks, not setup: never sent to fuzz children
CHECK_KEYS = ("events", "expect", "score", "probes", "track", "track_every", "capture")
GENERIC_KEYS = ["E", "W", "A", "S", "D", "SPACE", "R", "LSHIFT", "MOUSE1", "MOUSE2"]
NUMBERS = [0, 1, 2, 3, 5, 10, 50, 100, 300, 1000, -1]
MAX_MIN_RUNS = 400          # minimization runs per signature


# ----------------------------------------------------------------------------------------- helpers
def norm_msg(msg):
    msg = re.sub(r"^(SF:)?[\w/.\-]+\.(txt|lua):\d+:\s*", "", str(msg or ""))
    msg = re.sub(r"0x[0-9a-fA-F]+", "ADDR", msg)
    msg = re.sub(r"\d+(\.\d+)?", "N", msg)
    return msg.strip()[:240]


def err_kind(msg):
    if "CPU usage exceeded" in msg:
        return "cpu"
    if re.search(r"\bnet\b|net\.|net message|write(Bool|Bit|Data|Stream|String|UInt|Int|Float|Table)|read(Bool|Bit|Data|Stream|String|UInt|Int|Float|Table)", msg, re.I):
        return "net"
    return "error"


def short_hash(sig):
    return hashlib.sha1(sig.encode()).hexdigest()[:8]


def lua_strings(src):
    for m in re.finditer(r'"((?:[^"\\\n]|\\.)*)"|\'((?:[^\'\\\n]|\\.)*)\'', src):
        yield m.group(1) if m.group(1) is not None else m.group(2)


def parse_cfg(src, name="CFG"):
    """top-level `key = number|bool` entries of `local CFG = { ... }`"""
    m = re.search(r"local\s+" + re.escape(name) + r"\s*=\s*\{", src)
    if not m:
        return {}
    i, depth, seg, segs = m.end(), 1, "", []
    q = None
    while i < len(src) and depth > 0:
        c = src[i]
        if q:
            if c == "\\":
                seg += src[i:i + 2]; i += 2; continue
            if c == q or c == "\n":
                q = None
            seg += c
        elif src.startswith("--", i):
            j = src.find("\n", i)
            i = len(src) if j < 0 else j
            continue
        elif c in "\"'":
            q = c; seg += c
        elif c in "{([":
            depth += 1; seg += c
        elif c in "})]":
            depth -= 1
            if depth == 0:
                break
            seg += c
        elif (c == "," or c == ";" or c == "\n") and depth == 1:
            segs.append(seg); seg = ""
        else:
            seg += c
        i += 1
    segs.append(seg)
    out = {}
    for s in segs:
        mm = re.match(r"^\s*([A-Za-z_]\w*)\s*=\s*(-?\d+(?:\.\d+)?|true|false)\s*$", s)
        if mm:
            v = mm.group(2)
            out[mm.group(1)] = (v == "true") if v in ("true", "false") else (float(v) if "." in v else int(v))
    return out


# ----------------------------------------------------------------------------------------- event units
def to_units(events):
    """events -> units [{'t', 'k', 'evs': [[dt, ev], ...]}]; cursor + MOUSE1 within 0.25 s = one click unit"""
    evs = sorted([dict(e) for e in events or []], key=lambda e: e.get("t", 0))
    units, i = [], 0
    while i < len(evs):
        e = evs[i]
        t = float(e.pop("t", 0))
        if "cursor" in e and e["cursor"] and i + 1 < len(evs):
            n = evs[i + 1]
            if str(n.get("key", "")).upper() == "MOUSE1" and n.get("down", True) is not False and 0 <= n.get("t", 0) - t <= 0.25 and n.get("player", 1) == e.get("player", 1):
                n2 = dict(n); dt = round(float(n2.pop("t", t)) - t, 3)
                units.append({"t": t, "k": "click", "evs": [[0, e], [dt, n2]]})
                i += 2
                continue
        k = next((x for x in ("remove", "leave", "chat", "press", "key", "in", "cursor", "wheel", "mouse", "use", "hud", "move", "wire", "lua", "grant", "damage") if x in e), "other")
        units.append({"t": t, "k": k, "evs": [[0, e]]})
        i += 1
    return units


def flatten(units):
    out = []
    for u in units:
        for dt, e in u["evs"]:
            ev = dict(e)
            ev["t"] = round(u["t"] + dt, 3)
            out.append(ev)
    out.sort(key=lambda e: e["t"])
    return out


def n_events(units):
    return sum(len(u["evs"]) for u in units)


def copy_units(units):
    return [{"t": u["t"], "k": u["k"], "evs": [[dt, json.loads(json.dumps(e))] for dt, e in u["evs"]]} for u in units]


def split_script_error(errs):
    """-> (errors to judge, the scripted step's own error or None).
    Shuffled events can run a scenario `lua` step before its setup exists. That is the test's mistake, not the chip's,
    and it stops the instance, so what follows is not judged either. An error inside chip code always counts."""
    for i, e in enumerate(errs):
        if e.get("hook") == "scenario.lua" and not e.get("where"):
            return errs[:i], e
    return errs, None


# ----------------------------------------------------------------------------------------- fuzzer
class Fuzzer:
    def __init__(self, args):
        self.args = args
        self.t0 = time.time()
        self.lua = sfsim.find_lua()
        self.files, self.entry, self.root = sfsim.load_chip(args.chip, args.root)
        self.seed = args.seed if args.seed is not None else random.SystemRandom().randrange(1, 10 ** 9)
        self.rng = random.Random(self.seed)
        self.guided = not args.no_coverage
        self.jobs = args.jobs or os.cpu_count() or 2
        self.out = os.path.abspath(args.out or os.path.join(os.path.dirname(os.path.abspath(args.chip)), "fuzz_out"))
        os.makedirs(self.out, exist_ok=True)
        self.rules = []
        if args.rules:
            self.rules = list(json.load(open(args.rules)).get("asserts") or [])
        self.seeds = []
        for p in args.scenario:
            sc = json.load(open(p))
            setup = {k: v for k, v in sc.items() if k not in CHECK_KEYS}
            self.seeds.append({"path": p, "raw": sc, "setup": setup, "units": to_units(sc.get("events")),
                               "duration": float(sc.get("duration", 5)), "players": int(sc.get("players", 2)),
                               "cfg": dict(sc.get("cfg") or {})})
        job = {"files": self.files, "entry": self.entry, "capture": False, "duration": 0.3}
        for sd in self.seeds:
            if sd["raw"].get("cfg_table"):
                job["cfg_table"] = sd["raw"]["cfg_table"]
        self.pool = sfsim.Pool(self.lua, job, self.jobs, timeout=args.timeout)
        self.file_idx = {}
        self.child_n = 0
        self.runs = 0
        self.covered = set()
        self.line_freq = {}
        self.total = set()
        self.corpus = []
        self.weights = None
        self.fails = {}
        self.new_warns = {}
        self.bad_steps = {}
        self.sim_failures = 0
        self.min_runs = 0

    # --- coverage keys
    def cov_keys(self, cov):
        ks = set()
        for path, s in (cov or {}).items():
            if not s:
                continue
            base = self.file_idx.setdefault(path, len(self.file_idx) + 1) * 1000000
            for part in s.split(","):
                ks.add(base + int(part.split(":", 1)[0]))
        return ks

    def key_name(self, k):
        inv = {v: p for p, v in self.file_idx.items()}
        return inv.get(k // 1000000, "?"), k % 1000000

    # --- variants
    def variant(self, sd, units, duration, cfg, coverage, totals=False):
        v = dict(sd["setup"])
        v.update({"events": flatten(units), "duration": round(duration, 3), "capture": False, "fuzz": True, "coverage": bool(coverage)})
        if totals:
            v["cov_totals"] = True
        if cfg:
            v["cfg"] = cfg
        if self.rules:
            v["expect"] = {"max_errors": 10 ** 9, "asserts": self.rules}
        hang = sd.get("hang_s")
        if hang:
            lim = hang * max(1.0, duration / sd["duration"])
            v["run_wall_limit"] = lim
            v["_timeout"] = lim + 5
        return v

    def run_many(self, specs, coverage):
        """specs: [(sd, units, duration, cfg)] -> results in order"""
        vs = []
        for sd, units, dur, cfg in specs:
            self.child_n += 1
            v = self.variant(sd, units, dur, cfg, coverage)
            v["i"] = self.child_n
            vs.append(v)
        return self.pool.map(vs)

    # --- oracles
    def fails_of(self, sd, r):
        """-> list of (sig, kind, message, where); also records new warnings"""
        out = []
        if r.get("sim_failure"):
            self.sim_failures += 1
            return out
        base = sd["base_sigs"]
        warns = r.get("warns") or []
        if r.get("timeout") or any("run stopped early: wall-clock" in w for w in warns):
            out.append(("hang", "run hang: wall time over 20x the seed's", ""))
        errs = r.get("errs") or []
        if isinstance(errs, dict):
            errs = []
        errs, step = split_script_error(errs)
        if step:
            m = norm_msg(step.get("msg") or "")
            self.bad_steps[m] = self.bad_steps.get(m, 0) + 1
        has_cpu = False
        for e in errs:
            m, where = e.get("msg") or "", e.get("where") or ""
            k = err_kind(m)
            has_cpu = has_cpu or k == "cpu"
            out.append((k, m, where))
        if not has_cpu and (r.get("cpu") or 0) > 100 and not sd["base_cpu_over"]:
            out.append(("cpu", "CPU peak %.0f%% of quota" % r["cpu"], ""))
        c = r.get("counts") or {}
        if c.get("holos", 0) > sd["lim_holos"]:
            out.append(("growth", "holograms at the end: %d > limit %d" % (c["holos"], sd["lim_holos"]), ""))
        if c.get("ents", 0) > sd["lim_ents"]:
            out.append(("growth", "chip entities at the end: %d > limit %d" % (c["ents"], sd["lim_ents"]), ""))
        for f in [] if step else r.get("fails") or []:
            if f.startswith("assert error") and errs:
                continue
            if f.startswith("assert"):
                out.append(("rule", f, ""))
        res = []
        for k, m, where in out:
            sig = "%s|%s|%s" % (k, norm_msg(m), where)
            if sig in base:
                continue
            res.append((sig, k, m, where))
        for w in warns:
            nw = norm_msg(w)
            if nw not in sd["base_warns"]:
                self.new_warns[nw] = self.new_warns.get(nw, 0) + 1
        return res

    # --- seeds
    def baseline(self):
        specs = []
        for sd in self.seeds:
            for _ in range(2):
                specs.append(sd)
        vs = []
        for k, sd in enumerate(specs):
            v = self.variant(sd, sd["units"], sd["duration"], sd["cfg"], True, totals=True)
            v["i"] = k
            v["_timeout"] = max(self.args.timeout, 60)
            vs.append(v)
        rs = self.pool.map(vs)
        for k, sd in enumerate(self.seeds):
            pair = rs[2 * k: 2 * k + 2]
            sd["max_holos"] = max((r.get("counts") or {}).get("holos", 0) for r in pair)
            sd["max_ents"] = max((r.get("counts") or {}).get("ents", 0) for r in pair)
        # growth limit: max over ALL seeds x 3 + 20 (a normal action in one seed is not a leak in another)
        lim_h = max(s["max_holos"] for s in self.seeds) * 3 + 20
        lim_e = max(s["max_ents"] for s in self.seeds) * 3 + 20
        for k, sd in enumerate(self.seeds):
            pair = rs[2 * k: 2 * k + 2]
            for r in pair:
                if r.get("sim_failure"):
                    raise SystemExit("sfsim fuzz: seed %s crashed the simulator: %s" % (sd["path"], r["sim_failure"][:300]))
            sd["base_sigs"] = set()
            sd["base_warns"] = set()
            sd["base_cpu_over"] = any((r.get("cpu") or 0) > 100 for r in pair)
            sd["base_errors"] = max(r.get("errors") or 0 for r in pair)
            sd["lim_holos"], sd["lim_ents"] = lim_h, lim_e
            sd["hang_s"] = max(3.0, 20 * max(r.get("ms") or 0 for r in pair) / 1000.0)
            for r in pair:
                for w in r.get("warns") or []:
                    sd["base_warns"].add(norm_msg(w))
            # the seed's own fails (any oracle) are excluded from children of this seed
            sd["base_sigs"] = set()
            for r in pair:
                for sig, *_ in self.fails_of(sd, r):
                    sd["base_sigs"].add(sig)
            self.new_warns.clear()
            self.bad_steps.clear()
            keys = set()
            for r in pair:
                keys |= self.cov_keys(r.get("cov"))
                for path, s in (r.get("cov_totals") or {}).items():
                    self.total |= self.cov_keys({path: s})
                sd["included"] = sorted((r.get("cov_totals") or {}).keys())
            sd["cov"] = keys
            self.covered |= keys
            for kk in keys:
                self.line_freq[kk] = self.line_freq.get(kk, 0) + 1
            self.corpus.append({"seed": k, "units": sd["units"], "duration": sd["duration"], "cfg": dict(sd["cfg"]), "lines": keys})
        self.total |= self.covered
        self.seed_cov = set(self.covered)
        self.build_vocab()

    # --- vocabulary
    def build_vocab(self):
        src = ""
        inc = set()
        for sd in self.seeds:
            inc |= set(sd.get("included") or [])
        for p in sorted(inc) or [self.entry]:
            src += self.files.get(p, "") + "\n"
        self.src = src
        cmds, words = set(), set()
        for s in lua_strings(src):
            m = re.match(r"^\^?([/!][A-Za-z][\w\-]*)", s)
            if m and len(s) <= 40:
                cmds.add(m.group(1))
                rest = s[m.end():]
                if rest and "%" not in rest and re.match(r"^ [\w ]+$", rest):
                    cmds.add(s.lstrip("^"))
        for m in re.finditer(r"[=~]=\s*[\"']([A-Za-z][\w\-]{0,15})[\"']|[\"']([A-Za-z][\w\-]{0,15})[\"']\s*[=~]=", src):
            words.add(m.group(1) or m.group(2))
        nums = set(NUMBERS)
        seed_chats = []
        for sd in self.seeds:
            for u in sd["units"]:
                for _, e in u["evs"]:
                    if "chat" in e:
                        seed_chats.append(str(e["chat"]))
        for c in seed_chats:
            parts = c.split()
            if parts and parts[0][:1] in "/!":
                cmds.add(parts[0])
            for w in parts[1:]:
                if re.match(r"^-?\d+(\.\d+)?$", w):
                    nums.add(float(w) if "." in w else int(w))
                else:
                    words.add(w)
        self.cmds = sorted(cmds)
        self.words = sorted(words)
        self.nums = sorted(nums, key=lambda x: (str(type(x)), x))
        self.seed_chats = seed_chats
        keys = set(GENERIC_KEYS)
        keys |= set(re.findall(r"\bKEY\.([A-Z][A-Z0-9_]*)", src))
        keys |= {"MOUSE_" + k for k in re.findall(r"\bMOUSE\.([A-Z][A-Z0-9_]*)", src)}
        self.ins = sorted(set(re.findall(r"\bIN_KEY\.([A-Z][A-Z0-9_]*)", src)))
        coords, presses = [], []
        self.hud = "input.getCursorPos" in src or "getCursorPos" in src
        self.screen = "render.cursorPos" in src
        for sd in self.seeds:
            for u in sd["units"]:
                for _, e in u["evs"]:
                    if e.get("key"):
                        keys.add(str(e["key"]).upper())
                    if isinstance(e.get("cursor"), list) and len(e["cursor"]) == 2:
                        if e.get("surface") == "hud":
                            coords.append(tuple(e["cursor"])); self.hud = True
                    if isinstance(e.get("press"), list):
                        presses.append(tuple(e["press"])); self.screen = True
        self.keys = sorted(keys)
        self.coords = coords
        self.presses = presses
        name = "CFG"
        for sd in self.seeds:
            name = sd["raw"].get("cfg_table") or name
        self.cfg_defaults = parse_cfg(src, name)

    # --- generators
    def gen_click(self, sd):
        rng = self.rng
        res = sd["setup"].get("resolution") or [1920, 1080]
        if self.hud or not self.screen:
            if self.coords and rng.random() < 0.7:
                x, y = rng.choice(self.coords)
                x, y = x + rng.gauss(0, 20), y + rng.gauss(0, 20)
            else:
                x, y = rng.uniform(0, res[0]), rng.uniform(0, res[1])
            x, y = int(min(max(x, 0), res[0] - 1)), int(min(max(y, 0), res[1] - 1))
            return {"k": "click", "evs": [[0, {"cursor": [x, y], "surface": "hud"}], [0.05, {"key": "MOUSE1", "dur": 0.1}]]}
        sr = sd["setup"].get("screen_res", 512)
        if self.presses and rng.random() < 0.7:
            x, y = rng.choice(self.presses)
            x, y = x + rng.gauss(0, 20), y + rng.gauss(0, 20)
        else:
            x, y = rng.uniform(0, sr), rng.uniform(0, sr)
        return {"k": "press", "evs": [[0, {"press": [int(min(max(x, 0), sr - 1)), int(min(max(y, 0), sr - 1))]}]]}

    def gen_chat(self):
        rng = self.rng
        if self.seed_chats and rng.random() < 0.3:
            parts = rng.choice(self.seed_chats).split()
            if len(parts) > 1 and rng.random() < 0.7:
                i = rng.randrange(1, len(parts))
                parts[i] = str(rng.choice(self.nums)) if re.match(r"^-?\d", parts[i]) else rng.choice(self.words or [parts[i]])
            return " ".join(parts)
        if not self.cmds:
            return rng.choice(["/help", "!help", "hello"])
        c = rng.choice(self.cmds)
        if " " in c:
            return c
        parts = [c]
        for _ in range(rng.choice([0, 1, 1, 2, 2, 3])):
            parts.append(rng.choice(self.words) if self.words and rng.random() < 0.75 else str(rng.choice(self.nums)))
        return " ".join(parts)

    def gen_unit(self, sd, t):
        rng = self.rng
        if rng.random() < 0.3:
            pool = [u for s in self.seeds for u in s["units"] if u["k"] != "remove"]
            if pool:
                u = copy_units([rng.choice(pool)])[0]
                u["t"] = t
                return u
        players = sd["players"]
        opts = [("click", 30), ("key", 20), ("chat", 15 if (self.cmds or self.seed_chats) else 3), ("wheel", 4), ("mouse", 4), ("use", 4),
                ("hud", 3), ("move", 5), ("in", 3 if self.ins else 0), ("leave", 2 if players >= 2 else 0), ("remove", 2)]
        tot = sum(w for _, w in opts)
        x = rng.uniform(0, tot)
        for kind, w in opts:
            x -= w
            if x <= 0:
                break
        if kind == "click":
            u = self.gen_click(sd)
        elif kind == "key":
            e = {"key": rng.choice(self.keys)}
            if rng.random() < 0.05:
                e["hold"] = True
            else:
                e["dur"] = rng.choice([0.05, 0.1, 0.1, 0.2, 0.5, 1.0])
            u = {"k": "key", "evs": [[0, e]]}
        elif kind == "chat":
            u = {"k": "chat", "evs": [[0, {"chat": self.gen_chat()}]]}
        elif kind == "wheel":
            u = {"k": "wheel", "evs": [[0, {"wheel": rng.choice([-1, 1])}]]}
        elif kind == "mouse":
            u = {"k": "mouse", "evs": [[0, {"mouse": [rng.randint(-60, 60), rng.randint(-60, 60)]}]]}
        elif kind == "use":
            u = {"k": "use", "evs": [[0, {"use": True, "player": rng.randint(1, max(1, players))}]]}
        elif kind == "hud":
            u = {"k": "hud", "evs": [[0, {"hud": rng.random() < 0.5}]]}
        elif kind == "move":
            p = rng.randint(1, max(1, players))
            specs = sd["setup"].get("player_specs") or []
            base = (specs[p - 1].get("pos") if p - 1 < len(specs) and isinstance(specs[p - 1], dict) else None) or [0, 0, 0]
            pos = [round(base[0] + rng.gauss(0, 120), 1), round(base[1] + rng.gauss(0, 120), 1), base[2]]
            u = {"k": "move", "evs": [[0, {"move": {"pos": pos, "ang": [0, rng.randint(-180, 180), 0]}, "player": p}]]}
        elif kind == "in":
            u = {"k": "in", "evs": [[0, {"in": rng.choice(self.ins)}]]}
        elif kind == "leave":
            u = {"k": "leave", "evs": [[0, {"leave": True, "player": rng.randint(2, players)}]]}
        else:
            u = {"k": "remove", "evs": [[0, {"remove": True}]]}
        u["t"] = t
        return u

    def change_arg(self, sd, u):
        rng = self.rng
        k = u["k"]
        for _, e in u["evs"]:
            if isinstance(e.get("cursor"), list) and len(e["cursor"]) == 2:
                if self.coords and rng.random() < 0.3:
                    e["cursor"] = list(rng.choice(self.coords))
                else:
                    res = sd["setup"].get("resolution") or [1920, 1080]
                    e["cursor"] = [int(min(max(e["cursor"][0] + rng.gauss(0, 25), 0), res[0] - 1)), int(min(max(e["cursor"][1] + rng.gauss(0, 25), 0), res[1] - 1))]
                return
            if isinstance(e.get("press"), list):
                e["press"] = [int(min(max(e["press"][0] + rng.gauss(0, 25), 0), 511)), int(min(max(e["press"][1] + rng.gauss(0, 25), 0), 511))]
                return
            if "chat" in e:
                parts = str(e["chat"]).split()
                if len(parts) > 1 and rng.random() < 0.6:
                    i = rng.randrange(1, len(parts))
                    parts[i] = str(rng.choice(self.nums)) if (re.match(r"^-?\d", parts[i]) or not self.words) else rng.choice(self.words)
                    e["chat"] = " ".join(parts)
                else:
                    e["chat"] = self.gen_chat()
                return
            if e.get("key") and k != "click":
                if rng.random() < 0.6:
                    e["key"] = rng.choice(self.keys)
                elif "dur" in e:
                    e["dur"] = rng.choice([0.05, 0.1, 0.2, 0.5, 1.0, 2.0])
                return
            if "wheel" in e:
                e["wheel"] = -int(e["wheel"] or 1); return
            if "mouse" in e:
                e["mouse"] = [rng.randint(-60, 60), rng.randint(-60, 60)]; return
            if "move" in e and isinstance(e["move"], dict):
                if e["move"].get("pos"):
                    e["move"]["pos"] = [round(c + rng.gauss(0, 60), 1) for c in e["move"]["pos"][:2]] + list(e["move"]["pos"][2:3])
                e["move"]["ang"] = [0, rng.randint(-180, 180), 0]
                return
            if "in" in e and self.ins:
                e["in"] = rng.choice(self.ins); return
        u["t"] = max(0.0, u["t"] + rng.gauss(0, 0.3))

    def normalize(self, sd, units, duration):
        rng = self.rng
        lo = 0.02
        hi = max(lo, duration - 0.06)
        for u in units:
            span = max((dt for dt, _ in u["evs"]), default=0)
            u["t"] = round(min(max(u["t"], lo), max(lo, hi - span)), 3)
        rem = [u for u in units if u["k"] == "remove"]
        units = [u for u in units if u["k"] != "remove"]
        while n_events(units) > self.args.max_events:
            units.pop(rng.randrange(len(units)))
        units.sort(key=lambda u: u["t"])
        if rem and n_events(units) < self.args.max_events:
            last = max((u["t"] + max(dt for dt, _ in u["evs"]) for u in units), default=0)
            if last + 0.02 <= duration - 0.02:
                r = rem[0]
                r["t"] = round(max(r["t"], last + 0.02), 3)
                r["t"] = min(r["t"], round(duration - 0.02, 3))
                units.append(r)
        return units

    def mutate(self, parent):
        rng = self.rng
        sd = self.seeds[parent["seed"]]
        units = copy_units(parent["units"])
        dur = parent["duration"]
        cfg = dict(parent["cfg"])
        if rng.random() < 0.1:
            dur = min(max(dur * rng.uniform(0.6, 1.4), 0.3 * sd["duration"], 0.5), 2 * sd["duration"])
        for _ in range(rng.choice([1, 1, 1, 2, 2, 3, 4, 6])):
            op = rng.random()
            if op < 0.25 or not units:
                units.append(self.gen_unit(sd, rng.uniform(0, dur)))
            elif op < 0.37:
                units.pop(rng.randrange(len(units)))
            elif op < 0.45:
                u = copy_units([rng.choice(units)])[0]
                u["t"] += rng.uniform(-0.5, 0.5)
                units.append(u)
            elif op < 0.52 and len(units) >= 2:
                a, b = rng.sample(range(len(units)), 2)
                units[a]["t"], units[b]["t"] = units[b]["t"], units[a]["t"]
            elif op < 0.64:
                u = rng.choice(units)
                u["t"] = u["t"] + rng.gauss(0, 0.4) if rng.random() < 0.7 else rng.uniform(0, dur)
            elif op < 0.84:
                self.change_arg(sd, rng.choice(units))
            elif op < 0.92 and len(self.corpus) > 1:
                other = rng.choice(self.corpus)
                cut = rng.uniform(0, dur)
                units = [u for u in units if u["t"] < cut] + [u for u in copy_units(other["units"]) if u["t"] >= cut]
            else:
                u = rng.choice(units)
                gap = rng.uniform(0.03, 0.15)
                for n in range(1, rng.randint(2, 8)):
                    c = copy_units([u])[0]
                    c["t"] = u["t"] + n * gap
                    units.append(c)
        if self.cfg_defaults and rng.random() < 0.12:
            free = [k for k in self.cfg_defaults if k not in sd["cfg"]]
            if free:
                key = rng.choice(free)
                v = cfg.get(key, self.cfg_defaults[key])
                if isinstance(v, bool):
                    cfg[key] = not v
                elif isinstance(v, int):
                    span = max(1, abs(v) // 2)
                    cfg[key] = v + rng.randint(-span, span)
                else:
                    cfg[key] = round(v * rng.uniform(0.5, 1.5) if v else rng.uniform(-1, 1), 4)
        return {"seed": parent["seed"], "units": self.normalize(sd, units, dur), "duration": dur, "cfg": cfg}

    # --- parent choice
    def pick_parent(self):
        if not self.guided:
            return self.corpus[self.rng.randrange(len(self.seeds))]
        if self.weights is None:
            ws = []
            for c in self.corpus:
                rar = sum(1.0 / self.line_freq.get(k, 1) for k in c["lines"])
                ws.append((rar + 0.01) / (1 + n_events(c["units"]) / 30.0))
            self.weights = ws
        return self.rng.choices(self.corpus, weights=self.weights)[0]

    # --- minimization
    def reproduces(self, sd, cands, sig):
        """cands: [(units, duration, cfg)] -> [bool]"""
        out = []
        for i in range(0, len(cands), max(1, self.jobs * 2)):
            part = cands[i:i + self.jobs * 2]
            rs = self.run_many([(sd, u, d, c) for u, d, c in part], coverage=False)
            self.min_runs += len(part)
            for r in rs:
                out.append(any(s == sig for s, *_ in self.fails_of(sd, r)))
        return out

    def minimize(self, child, sig):
        sd = self.seeds[child["seed"]]
        units, dur, cfg = copy_units(child["units"]), child["duration"], dict(child["cfg"])
        ok = self.reproduces(sd, [(units, dur, cfg)] * 2, sig)
        n_ok = sum(ok)
        if n_ok < 2:
            return units, dur, cfg, True, n_ok
        budget0 = self.min_runs
        # ddmin over units
        if self.reproduces(sd, [([], dur, cfg)], sig)[0]:
            units = []
        n = 2
        while len(units) >= 2 and self.min_runs - budget0 < MAX_MIN_RUNS:
            size = int(math.ceil(len(units) / float(n)))
            chunks = [units[i:i + size] for i in range(0, len(units), size)]
            comps = [[u for j, ch in enumerate(chunks) if j != i for u in ch] for i in range(len(chunks))] if len(chunks) > 2 else []
            cands = chunks + comps
            res = self.reproduces(sd, [(c, dur, cfg) for c in cands], sig)
            hit = [i for i, r in enumerate(res) if r]
            if hit:
                best = min(hit, key=lambda i: n_events(cands[i]))
                units = cands[best]
                n = 2 if best < len(chunks) else max(n - 1, 2)
            elif n >= len(units):
                break
            else:
                n = min(len(units), n * 2)
        if len(units) == 1 and self.reproduces(sd, [([], dur, cfg)], sig)[0]:
            units = []
        # shorten duration
        tlast = max((u["t"] + max(dt for dt, _ in u["evs"]) for u in units), default=0.0)
        tries = sorted({round(x, 2) for x in (tlast + 0.15, tlast + 0.4, tlast + 1.0, tlast + 2.0, (tlast + dur) / 2) if tlast + 0.1 <= x < dur - 0.05})
        if tries:
            res = self.reproduces(sd, [(units, d, cfg) for d in tries], sig)
            good = [d for d, r in zip(tries, res) if r]
            if good:
                dur = min(good)
        # drop cfg changes
        extra = {k: v for k, v in cfg.items() if sd["cfg"].get(k, None) != v}
        if extra:
            if self.reproduces(sd, [(units, dur, dict(sd["cfg"]))], sig)[0]:
                cfg = dict(sd["cfg"])
            else:
                for k in list(extra):
                    c2 = {kk: vv for kk, vv in cfg.items() if kk != k}
                    if k in sd["cfg"]:
                        c2[k] = sd["cfg"][k]
                    if self.reproduces(sd, [(units, dur, c2)], sig)[0]:
                        cfg = c2
        fin = self.reproduces(sd, [(units, dur, cfg)] * 2, sig)
        if sum(fin) < 2:
            return copy_units(child["units"]), child["duration"], dict(child["cfg"]), True, n_ok
        return units, dur, cfg, False, n_ok

    def write_fail(self, f):
        sd = self.seeds[f["seed"]]
        sc = dict(sd["raw"])
        for k in CHECK_KEYS:
            sc.pop(k, None)
        sc["duration"] = round(f["duration"], 3)
        sc["events"] = flatten(f["units"])
        if f["cfg"]:
            sc["cfg"] = f["cfg"]
        else:
            sc.pop("cfg", None)
        kind = f["kind"]
        ex = {"max_errors": sd["base_errors"]}
        if kind == "cpu":
            ex["max_cpu_pct"] = 100
        elif kind == "growth":
            sc["track"] = {"fuzz_holos": "#holos + #holos_cl", "fuzz_ents": "#ents - #holos - #holos_cl"}
            sc["track_every"] = 0.1
            nscen = len(sd["setup"].get("entities") or [])
            ex["asserts"] = ["maxv(track.fuzz_holos) <= %d" % sd["lim_holos"], "maxv(track.fuzz_ents) <= %d" % (sd["lim_ents"] + nscen)]
        elif kind == "rule":
            ex["asserts"] = list(self.rules)
        sc["expect"] = ex
        sc["fuzz_info"] = {"kind": kind, "message": f["message"], "where": f["where"], "signature": f["sig"], "fuzz_seed": self.seed,
                           "child": f["child"], "seed_scenario": os.path.abspath(sd["path"]), "flaky": f["flaky"],
                           "note": "regression scenario: FAILS while the bug exists, PASSES once fixed" + (" (hang: run with --timeout %.0f; a timeout is the fail)" % (sd["hang_s"] + 5) if kind == "hang" else "")}
        path = os.path.join(self.out, "fuzz_%s.json" % short_hash(f["sig"]))
        with open(path, "w") as fh:
            json.dump(sc, fh, indent=1)
        f["file"] = path

    # --- main loop
    def status(self, final=False):
        dt = time.time() - self.t0
        tot = len(self.total) or 1
        print("%sfuzz %6.1fs | runs %d | %.0f runs/s | corpus %d | lines %d/%d (%.1f%%) | unique fails %d" % (
            "" if not final else "END ", dt, self.runs, self.runs / max(dt, 1e-9), len(self.corpus), len(self.covered), tot,
            100.0 * len(self.covered) / tot, len(self.fails)), flush=True)

    def process(self, c, r):
        keys = self.cov_keys(r.get("cov"))
        for kk in keys:
            self.line_freq[kk] = self.line_freq.get(kk, 0) + 1
        new = keys - self.covered
        if new:
            self.covered |= new
            self.total |= new
            if self.guided:
                c["lines"] = keys
                self.corpus.append(c)
                self.weights = None
        for sig, kind, msg, where in self.fails_of(self.seeds[c["seed"]], r):
            if sig in self.fails:
                self.fails[sig]["count"] += 1
            elif not any(sig == p[0] for p in self.pending):
                self.pending.append((sig, kind, msg, where, c))

    def stream(self, until):
        """J threads, one per worker: generate a child, run it, process the result; generation and processing are
        serialized, so -j 1 gives the same child sequence for the same --seed."""
        lock = threading.Lock()

        def work(idx):
            while True:
                with lock:
                    if until():
                        return
                    c = self.mutate(self.pick_parent())
                    self.generated += 1
                    self.child_n += 1
                    c["child"] = self.child_n
                    v = self.variant(self.seeds[c["seed"]], c["units"], c["duration"], c["cfg"], True)
                    v["i"] = c["child"]
                r = self.pool._one(idx, v)
                with lock:
                    self.runs += 1
                    c["run"] = self.runs
                    self.process(c, r)

        th = [threading.Thread(target=work, args=(i,), daemon=True) for i in range(self.pool.n)]
        for t in th:
            t.start()
        for t in th:
            t.join()

    def run(self):
        a = self.args
        print("sfsim fuzz | chip %s | %d seed(s) | %s | --seed %d | %d workers | out %s" % (
            self.entry, len(self.seeds), "coverage-guided" if self.guided else "blind (--no-coverage)", self.seed, self.jobs, self.out), flush=True)
        self.baseline()
        self.status()
        print("vocabulary: %d chat commands, %d words, %d keys, %d IN keys, %d HUD coords, %d CFG keys" % (
            len(self.cmds), len(self.words), len(self.keys), len(self.ins), len(self.coords), len(self.cfg_defaults)), flush=True)
        deadline = self.t0 + a.time if a.time else None
        self.pending = []
        self.generated = 0
        stop = False
        while not stop:
            # one slice: workers stream children until the status tick, the deadline, the budget or a new fail
            t_slice = time.time()

            def until():
                return (bool(self.pending) or (a.budget and self.generated >= a.budget) or (deadline and time.time() >= deadline)
                        or time.time() - t_slice >= 5)
            self.stream(until)
            for sig, kind, msg, where, c in self.pending:
                if sig in self.fails:
                    self.fails[sig]["count"] += 1
                    continue
                print("NEW FAIL [%s] %s %s (child %d) -> minimizing..." % (kind, where or "-", msg[:160], c["child"]), flush=True)
                units, dur, cfg, flaky, n_ok = self.minimize(c, sig)
                f = {"sig": sig, "hash": short_hash(sig), "kind": kind, "message": msg, "where": where, "count": 1, "seed": c["seed"],
                     "units": units, "duration": dur, "cfg": cfg, "flaky": flaky, "child": c["child"], "events_before": n_events(c["units"]),
                     "min_events": n_events(units), "found_at_run": c["run"], "found_at_s": round(time.time() - self.t0, 1)}
                self.write_fail(f)
                self.fails[sig] = f
                print("  minimized %d -> %d events, %.2fs%s -> %s" % (f["events_before"], f["min_events"], dur, " (FLAKY: reproduced %d/2 without coverage)" % n_ok if flaky else "", f["file"]), flush=True)
                if not a.keep_going:
                    stop = True
                    break
            self.pending = []
            if (a.budget and self.generated >= a.budget) or (deadline and time.time() >= deadline):
                break
            self.status()
        self.pool.close()
        return self.finish()

    def uncovered_ranges(self):
        per = {}
        for k in self.total:
            per.setdefault(k // 1000000, []).append(k)
        inv = {v: p for p, v in self.file_idx.items()}
        out = []
        for fi, ks in per.items():
            ks.sort()
            cur = None
            for k in ks:
                if k in self.covered:
                    if cur:
                        out.append(cur); cur = None
                    continue
                ln = k % 1000000
                if cur:
                    cur[2] = ln
                else:
                    cur = [inv.get(fi, "?"), ln, ln]
            if cur:
                out.append(cur)
        out.sort(key=lambda r: -(r[2] - r[1] + 1))
        return [{"file": f, "from": a, "to": b, "lines": b - a + 1} for f, a, b in out[:20]]

    def finish(self):
        dt = time.time() - self.t0
        tot = len(self.total) or 1
        self.status(final=True)
        seed_pct = 100.0 * len(self.seed_cov) / tot
        fin_pct = 100.0 * len(self.covered) / tot
        print("coverage: seeds alone %.1f%% -> after fuzz %.1f%% (%d/%d probed chip lines)" % (seed_pct, fin_pct, len(self.covered), tot))
        fails = sorted(self.fails.values(), key=lambda f: f["found_at_run"])
        for f in fails:
            print("FAIL %-6s x%-4d %s | %s | %d events (from %d)%s | %s" % (f["kind"], f["count"], f["where"] or "-", f["message"][:140], f["min_events"],
                                                                           f["events_before"], " FLAKY" if f["flaky"] else "", f["file"]))
        if self.new_warns:
            top = sorted(self.new_warns.items(), key=lambda kv: -kv[1])[:5]
            print("info: %d new warning kinds (not fails), e.g. " % len(self.new_warns) + "; ".join("x%d %s" % (n, w[:90]) for w, n in top))
        if self.bad_steps:
            top = sorted(self.bad_steps.items(), key=lambda kv: -kv[1])[:3]
            print("info: %d runs stopped at a scripted test step whose setup was missing (not chip fails): " % sum(self.bad_steps.values())
                  + "; ".join("x%d %s" % (n, m[:90]) for m, n in top))
        if self.sim_failures:
            print("info: %d runs crashed the simulator (SIM FAILURE, not chip bugs)" % self.sim_failures)
        rep = {
            "chip": os.path.abspath(self.args.chip), "seeds": [os.path.abspath(s["path"]) for s in self.seeds], "fuzz_seed": self.seed,
            "mode": "guided" if self.guided else "blind", "workers": self.jobs, "seconds": round(dt, 1), "runs": self.runs,
            "minimize_runs": self.min_runs, "runs_per_s": round(self.runs / max(dt, 1e-9), 1), "corpus": len(self.corpus),
            "coverage": {"total_lines": tot, "covered": len(self.covered), "seed_only_pct": round(seed_pct, 2), "final_pct": round(fin_pct, 2),
                         "per_seed_pct": {os.path.abspath(s["path"]): round(100.0 * len(s["cov"]) / tot, 2) for s in self.seeds},
                         "uncovered_top": self.uncovered_ranges()},
            "fails": [{k: f[k] for k in ("kind", "count", "message", "where", "min_events", "events_before", "file", "flaky", "sig", "hash", "child", "found_at_run", "found_at_s")} for f in fails],
            "info": {"new_warnings": [{"msg": w, "count": n} for w, n in sorted(self.new_warns.items(), key=lambda kv: -kv[1])[:30]],
                     "bad_steps": self.bad_steps, "sim_failures": self.sim_failures},
        }
        path = os.path.join(self.out, "fuzz_report.json")
        with open(path, "w") as fh:
            json.dump(rep, fh, indent=1)
        print("REPORT %s" % path)
        self.report = rep
        return 1 if fails else 0


def cmd_fuzz(args):
    import story
    spath = story.gate(args, args.chip)
    if not args.scenario:
        print("sfsim fuzz: give at least one seed scenario with -s", file=sys.stderr)
        return 2
    try:
        fz = Fuzzer(args)
        code = fz.run()
    except SystemExit as e:
        if isinstance(e.code, str):
            print(e.code, file=sys.stderr)
        return 2
    except KeyboardInterrupt:
        return 2
    except Exception:
        import traceback
        traceback.print_exc()
        print("sfsim fuzz: tool error (bug in sfsim fuzz, not in the chip)", file=sys.stderr)
        return 2
    rep = fz.report
    story.log_run(spath, "fuzz", sys.argv[1:], None, [
        "%d runs in %.0fs (%.0f runs/s, %s) · coverage %.1f%% seeds -> %.1f%% · %d unique fails" % (
            rep["runs"], rep["seconds"], rep["runs_per_s"], rep["mode"], rep["coverage"]["seed_only_pct"], rep["coverage"]["final_pct"], len(rep["fails"]))]
        + ["fail %s %s %s (%d events) -> %s" % (f["kind"], f["where"] or "-", f["message"][:100], f["min_events"], f["file"]) for f in rep["fails"][:8]])
    return code


def add_parser(sp, common):
    p = sp.add_parser("fuzz", help="coverage-guided scenario fuzzer (references/fuzz.md)")
    p.add_argument("chip")
    p.add_argument("--root", help="starfall root (default: the chip's folder)")
    p.add_argument("-s", "--scenario", action="append", help="seed scenario (repeatable)")
    p.add_argument("--time", type=float, default=None, help="seconds to fuzz (default 60)")
    p.add_argument("--budget", type=int, help="number of fuzz runs instead of --time")
    p.add_argument("-j", "--jobs", type=int)
    p.add_argument("--seed", type=int, help="fuzz RNG seed (default random, printed)")
    p.add_argument("--out", "-o", help="output folder (default fuzz_out/ next to the chip)")
    p.add_argument("--rules", help='rules.json: {"asserts": [...]} checked at the end of every run')
    p.add_argument("--no-coverage", action="store_true", help="blind mode: pure random mutation of the seeds")
    p.add_argument("--max-events", type=int, default=60)
    p.add_argument("--keep-going", action="store_true", help="keep fuzzing after the first unique fail (default: stop after it is minimized)")
    p.add_argument("--timeout", type=float, default=60)
    p.add_argument("--story", help="writer's sim story file")
    p.add_argument("--no-story", action="store_true")

    def fn(a):
        if a.time is None and not a.budget:
            a.time = 60
        return cmd_fuzz(a)
    p.set_defaults(fn=fn)
