#!/usr/bin/env python3
"""sfsim: fast headless StarfallEx simulator built for AI iteration.

  sfsim.py story init story.md --chip CHIP --request "..."         (writer's sim: ALWAYS FIRST, see references/writers-sim.md)
  sfsim.py story check story.md [--stage run|finish]
  sfsim.py story finish story.md --product CHIP [--install PATH] [--html out.html]
  sfsim.py run   CHIP [-s scenario.json] [-d SECS] [-p N] [--set k=v] [--no-frames] [--json] [--story story.md]
  sfsim.py opt   CHIP -s scenario.json --param k=lo:hi[:step] --param k=a,b,c [--budget N] [-j J] [--top K]
  sfsim.py sweep CHIP --param ... [--surface hud|screen|world]   (grid, every variant rendered on one sheet)
  sfsim.py fuzz  CHIP -s seed.json [-s seed2.json] [--time SECS | --budget RUNS] [-j J] [--seed N] [--out DIR]
                [--rules rules.json] [--no-coverage] [--max-events N] [--keep-going]   (coverage-guided event fuzzer)
  sfsim.py bench CHIP [-n RUNS]                                       (runs/sec on this machine)
  sfsim.py api NAME | Lib. | Type: | --hook NAME | --search WORDS
  sfsim.py lua                                                        (which Lua is used; builds LuaJIT if missing)
  sfsim.py selftest
  sfsim.py build-api <StarfallEx>/lua/starfall [--addon <addon>/lua/starfall]   (regenerate the API index from SF source;
                                                                       --addon adds a library addon the server runs)
  sfsim.py cpu-profile <name> <cpu_probe output.txt> [--quota us]      (measured CPU costs of a game environment)
  sfsim.py import-props <map.bsp> [dumpdir]                           (static props + brush entities of a map)
  sfsim.py import-dump [garrysmod/data/sfsim_dump]                    (real model sizes/mass/bones + asset lists from GMod)

CHIP is a .txt file (its folder is the starfall root for --@include) or a folder containing main.txt.
"""
import argparse, json, os, queue, random, re, select, shutil, subprocess, sys, tempfile, threading, time, math, itertools

HERE = os.path.dirname(os.path.abspath(__file__))
ENGINE = os.path.join(HERE, "engine", "main.lua")
CACHE = os.path.join(os.path.expanduser("~"), ".cache", "sfsim")


# ----------------------------------------------------------------------------------------- Lua discovery
def find_lua(quiet=False):
    env = os.environ.get("SFSIM_LUA")
    if env:
        return env
    for c in ("luajit", os.path.join(CACHE, "LuaJIT", "src", "luajit")):
        p = shutil.which(c) or (c if os.path.isfile(c) and os.access(c, os.X_OK) else None)
        if p:
            return p
    built = build_luajit(quiet)
    if built:
        return built
    for c in ("lua5.1", "lua51", "lua", "lua5.4", "lua5.3", "lua54", "lua53", "texlua"):
        p = shutil.which(c)
        if p:
            if not quiet:
                print(f"sfsim: LuaJIT unavailable, using {c}. Results are valid; CPU % is scaled by 0.25 and is rougher.", file=sys.stderr)
            return p
    sys.exit("sfsim: no Lua interpreter found. Install luajit (pacman -S luajit / apt install luajit) or set SFSIM_LUA.")


def build_luajit(quiet):
    if not (shutil.which("git") and shutil.which("make") and (shutil.which("cc") or shutil.which("gcc"))):
        return None
    dst = os.path.join(CACHE, "LuaJIT")
    exe = os.path.join(dst, "src", "luajit")
    if os.path.isfile(exe):
        return exe
    if not quiet:
        print("sfsim: building LuaJIT (GMod's Lua engine) once into ~/.cache/sfsim (~30 s)...", file=sys.stderr)
    try:
        os.makedirs(CACHE, exist_ok=True)
        if not os.path.isdir(dst):
            subprocess.run(["git", "clone", "--depth", "1", "https://github.com/LuaJIT/LuaJIT", dst], check=True, capture_output=True, timeout=120)
        subprocess.run(["make", "-C", dst, f"-j{os.cpu_count() or 2}"], check=True, capture_output=True, timeout=600)
        return exe if os.path.isfile(exe) else None
    except Exception as e:
        if not quiet:
            print(f"sfsim: LuaJIT build failed ({e.__class__.__name__}); falling back to another Lua.", file=sys.stderr)
        return None


# ----------------------------------------------------------------------------------------- chip loading
def load_chip(chip, root=None):
    chip = os.path.abspath(chip)
    if os.path.isdir(chip):
        for cand in ("main.txt", "init.txt", "main.lua"):
            if os.path.isfile(os.path.join(chip, cand)):
                root = root or chip
                chip = os.path.join(chip, cand)
                break
        else:
            sys.exit(f"sfsim: {chip} is a folder without main.txt; pass the entry file")
    if not os.path.isfile(chip):
        sys.exit(f"sfsim: no such file {chip}")
    root = os.path.abspath(root or os.path.dirname(chip))
    files = {}
    n = 0
    for dp, dns, fns in os.walk(root):
        dns[:] = [d for d in dns if not d.startswith(".") and d not in ("node_modules", "__pycache__")]
        for fn in fns:
            if fn.endswith((".txt", ".lua")):
                p = os.path.join(dp, fn)
                if os.path.getsize(p) > 2_000_000:
                    continue
                rel = os.path.relpath(p, root).replace(os.sep, "/")
                files[rel] = open(p, encoding="utf-8", errors="replace").read()
                n += 1
                if n > 800:
                    break
    entry = os.path.relpath(chip, root).replace(os.sep, "/")
    return files, entry, root


def parse_value(s):
    s = s.strip()
    try:
        return json.loads(s)
    except Exception:
        pass
    if s.lower() in ("true", "false"):
        return s.lower() == "true"
    return s


def split_top(s):
    """split on commas not inside brackets/quotes"""
    out, depth, cur, q = [], 0, "", None
    for ch in s:
        if q:
            cur += ch
            if ch == q:
                q = None
            continue
        if ch in "\"'":
            q = ch
        elif ch in "[{(":
            depth += 1
        elif ch in "]})":
            depth -= 1
        if ch == "," and depth == 0:
            out.append(cur)
            cur = ""
        else:
            cur += ch
    if cur.strip():
        out.append(cur)
    return out


def build_job(args, files, entry):
    job = {"files": files, "entry": entry, "duration": 5, "players": 2}
    if getattr(args, "scenario", None):
        sc = json.load(open(args.scenario))
        for k, v in sc.items():
            if k == "cfg":
                job.setdefault("cfg", {}).update(v)
            else:
                job[k] = v
    if getattr(args, "duration", None) is not None:
        job["duration"] = args.duration
    if getattr(args, "players", None) is not None:
        job["players"] = args.players
    if getattr(args, "fps", None):
        job["fps"] = args.fps
    if getattr(args, "cpu_scale", None):
        job["cpu_scale"] = args.cpu_scale
    for kv in getattr(args, "set", None) or []:
        k, _, v = kv.partition("=")
        job.setdefault("cfg", {})[k.strip()] = parse_value(v)
    return job


# ----------------------------------------------------------------------------------------- worker pool
class Pool:
    """J persistent Lua workers, each loaded with the job once; variants stream through stdin/stdout."""

    def __init__(self, lua, job, jobs, timeout=15.0):
        self.lua, self.timeout = lua, timeout
        fd, self.jobfile = tempfile.mkstemp(prefix="sfsim_job_", suffix=".json")
        with os.fdopen(fd, "w") as f:
            json.dump(job, f)
        self.n = max(1, jobs)
        self.procs = [self._spawn() for _ in range(self.n)]

    def _spawn(self):
        return subprocess.Popen([self.lua, ENGINE, "serve", self.jobfile], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, bufsize=1)

    def _one(self, idx, v):
        p = self.procs[idx]
        tmo = v.pop("_timeout", None) or self.timeout   # per-variant wall limit (fuzz hang oracle)
        try:
            p.stdin.write(json.dumps(v) + "\n")
            p.stdin.flush()
        except BrokenPipeError:
            self.procs[idx] = self._spawn()
            return {"i": v.get("i"), "sim_failure": "worker died"}
        r, _, _ = select.select([p.stdout], [], [], tmo)
        if not r:
            p.kill()
            self.procs[idx] = self._spawn()
            return {"i": v.get("i"), "timeout": True, "errors": 1, "err": f"run exceeded {tmo:.0f}s wall time (infinite loop in compiled code?)"}
        line = p.stdout.readline()
        if not line:
            err = p.stderr.read()[-400:]
            self.procs[idx] = self._spawn()
            return {"i": v.get("i"), "sim_failure": "worker crashed: " + err}
        return json.loads(line)

    def map(self, variants, progress=None):
        q = queue.Queue()
        for v in variants:
            q.put(v)
        results = []
        lock = threading.Lock()

        def work(idx):
            while True:
                try:
                    v = q.get_nowait()
                except queue.Empty:
                    return
                r = self._one(idx, v)
                with lock:
                    results.append(r)
                    if progress:
                        progress(len(results))

        th = [threading.Thread(target=work, args=(i,), daemon=True) for i in range(self.n)]
        for t in th:
            t.start()
        for t in th:
            t.join()
        results.sort(key=lambda r: r.get("i", 0))
        return results

    def close(self):
        for p in self.procs:
            try:
                p.stdin.write("\n")
                p.stdin.flush()
                p.stdin.close()
                p.wait(timeout=2)
            except Exception:
                p.kill()
        try:
            os.unlink(self.jobfile)
        except OSError:
            pass


def run_full(lua, job, variant=None, timeout=60):
    """one run with frames captured -> full report dict"""
    j = dict(job)
    if variant:
        j["variant"] = variant
    fd, jf = tempfile.mkstemp(prefix="sfsim_job_", suffix=".json")
    with os.fdopen(fd, "w") as f:
        json.dump(j, f)
    try:
        p = subprocess.run([lua, ENGINE, "run", jf], capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return {"sim_failure": f"run exceeded {timeout}s wall time (infinite loop in compiled code?)", "errors": [], "warnings": []}
    finally:
        os.unlink(jf)
    if p.returncode != 0 or not p.stdout.strip():
        return {"sim_failure": (p.stderr or p.stdout)[-800:], "errors": [], "warnings": []}
    return norm(json.loads(p.stdout))


# ----------------------------------------------------------------------------------------- report text
def fmt_val(v):
    if isinstance(v, float):
        return f"{v:.4g}"
    if isinstance(v, list) and len(v) <= 4 and all(isinstance(x, (int, float)) for x in v):
        return "(" + ",".join(f"{x:.4g}" if isinstance(x, float) else str(x) for x in v) + ")"
    s = json.dumps(v) if not isinstance(v, str) else repr(v)
    return s if len(s) < 120 else s[:117] + "..."


def norm(rep):
    for k in ("errors", "warnings", "prints", "frames", "layout", "cpu", "worldFrames"):
        if isinstance(rep.get(k), dict) and not rep[k]:
            rep[k] = []
    return rep


def summarize(rep, sheet=None, verbose=False, out=None):
    L = []
    norm(rep)
    if rep.get("sim_failure"):
        return "SIM FAILURE (bug in sfsim, not your chip): " + rep["sim_failure"]
    st = rep.get("stats", {})
    errs, warns = rep.get("errors", []), rep.get("warnings", [])
    ex = rep.get("expect")
    res = "PASS" if not errs and (not ex or ex["pass"]) else "FAIL"
    L.append(f"sfsim | chip \"{st.get('chip')}\" ({st.get('realm')}) | {rep.get('t_end')}s simulated, {st.get('ticks')} ticks | {st.get('lua')} | {st.get('wall_ms')} ms")
    L.append(f"RESULT: {res}  errors={len(errs)} warnings={len(warns)}" + (f"  expect={'PASS' if ex['pass'] else 'FAIL'}" if ex else ""))
    for e in errs:
        L.append(f"ERROR [{e['inst']} t={e['t']} in {e['hook']}] {e['msg']}")
        if e.get("stack"):
            L.append(f"  stack: {e['stack']}")
        if e.get("hint"):
            L.append(f"  hint: {e['hint']}")
    for w in warns[: (60 if verbose else 15)]:
        where = f"{w['where']} " if w.get("where") else ""
        cnt = f" (x{w['count']})" if w.get("count", 1) > 1 else ""
        L.append(f"WARN {where}{w['msg']}{cnt}")
    if len(warns) > 15 and not verbose:
        L.append(f"WARN ... {len(warns) - 15} more (use -v)")
    if ex and not ex["pass"]:
        for f in ex["fails"]:
            L.append(f"EXPECT FAIL {f}")
    for lay in rep.get("layout") or []:
        L.append(f"LAYOUT {lay}")
    for c in rep.get("cpu", []):
        hot = ", ".join(f"{h[0]} {h[1]}us avg/{h[2]}us max x{h[3]}" for h in c.get("hot", [])[:3])
        L.append(f"CPU {c['inst']}: peak {c['peak_pct']}% of quota ({c['peak_us']}us/{c['quota_us']}us)" + (f" | hot: {hot}" if hot else "") + (" | DEAD" if c.get("dead") else ""))
    net = rep.get("net") or {}
    if net:
        L.append("NET " + ", ".join(f"'{k}' {v['msgs']} msgs {v['bytes']} B" for k, v in sorted(net.items(), key=lambda kv: -kv[1]["bytes"])[:6]))
    L.append(f"ENTITIES holograms server={st.get('holograms')} client={st.get('holograms_cl')}" + (f" peak={rep.get('holoPeak')}" if rep.get("holoPeak") else "") + (f" props_spawned={rep.get('propsSpawned')}" if rep.get("propsSpawned") else ""))
    for lv in rep.get("leaves") or []:
        L.append(f"LEAVE t={fmt_val(lv['t'])} {lv['name']}")
    for k in rep.get("kills") or []:
        L.append(f"KILL {k['class']}#{k['id']} t={fmt_val(k['t'])}")
    w = rep.get("wire") or {}
    if w.get("outputs"):
        L.append("WIRE out: " + " ".join(f"{k}={fmt_val(v)}" for k, v in w["outputs"].items()))
    if rep.get("probes"):
        L.append("PROBES " + " ".join(f"{k}={fmt_val(v)}" for k, v in rep["probes"].items()))
    if "score" in rep or rep.get("score_error"):
        L.append(f"SCORE {fmt_val(rep.get('score'))}" + (f" (error: {rep['score_error']})" if rep.get("score_error") else ""))
    for lm in rep.get("limits") or []:
        parts = []
        if "tris_frame_peak" in lm:
            parts.append(f"mesh draw peak {lm['tris_frame_peak']:.0f}/50000 tris per frame")
        for k, v in sorted(lm.items()):
            if k.endswith("_peak") and k != "tris_frame_peak":
                parts.append(f"{k[:-5]} peak {v:.0f}")
            elif k.endswith("_burst_low"):
                parts.append(f"{k[:-10]} burst low {v:g}")
        if parts:
            L.append(f"LIMITS {lm['inst']}: " + ", ".join(parts))
    fl = rep.get("files")
    if fl:
        names = sorted(fl["files"].items())
        L.append(f"FILES owner data/sf_filedata: {len(names)} files, {fl['writes']} writes, {fl['bytes']} B written | " + ", ".join(f"{k} {v} B" for k, v in names[:8]) + (f" ... +{len(names) - 8}" if len(names) > 8 else ""))
    ht = rep.get("http")
    if ht:
        L.append("HTTP " + ", ".join(f"{h['method']} {h['url'][:60]}" + ("" if h["scripted"] else " (no scripted response)") for h in ht[:6]) + (f" ... +{len(ht) - 6}" if len(ht) > 6 else ""))
    un = rep.get("unsimulated") or {}
    if un:
        items = sorted(un.items(), key=lambda kv: -kv[1])
        L.append("UNSIMULATED (ran as no-ops/approximations, effect unverified): " + ", ".join(f"{k} x{v}" for k, v in items[:12]) + (f" ... +{len(items) - 12}" if len(items) > 12 else ""))
    pr = rep.get("prints") or []
    if pr:
        L.append(f"PRINTS ({len(pr)}):")
        for p in pr[: (40 if verbose else 8)]:
            L.append(f"  [{p[0]:.2f} {p[1]}] {p[2][:200]}")
    if sheet:
        L.append(f"FRAMES {len(rep.get('frames', []))} -> {sheet}")
    if out:
        L.append(f"OUT {out}")
    return "\n".join(L)


# ----------------------------------------------------------------------------------------- commands
def out_dir(args, name):
    d = args.out or os.path.join(tempfile.gettempdir(), "sfsim", re.sub(r"[^\w.-]", "_", name))
    os.makedirs(d, exist_ok=True)
    return d


def cmd_run(args):
    import story
    spath = story.gate(args, args.chip)
    lua = find_lua()
    files, entry, root = load_chip(args.chip, args.root)
    job = build_job(args, files, entry)
    if args.no_frames:
        job["capture"] = False
    rep = run_full(lua, job, timeout=args.timeout)
    od = out_dir(args, entry)
    sheet = None
    if rep.get("frames") and not args.no_frames:
        from raster import render_report
        sheet = render_report(rep, od, view=args.view)
    json.dump(rep, open(os.path.join(od, "report.json"), "w"), default=str)
    if args.json:
        print(json.dumps(rep, default=str))
    else:
        print(summarize(rep, sheet, args.verbose, od))
    story.log_run(spath, "run", sys.argv[1:], rep, [f"frames: {sheet}"] if sheet else None)
    if rep.get("sim_failure"):
        return 2
    ex = rep.get("expect")
    return 0 if not rep.get("errors") and (not ex or ex["pass"]) else 1


def parse_params(specs):
    params = []
    for p in specs or []:
        k, _, v = p.partition("=")
        k, v = k.strip(), v.strip()
        m = re.match(r"^(-?[\d.]+):(-?[\d.]+)(?::(-?[\d.]+))?$", v)
        if m:
            lo, hi = float(m.group(1)), float(m.group(2))
            step = float(m.group(3)) if m.group(3) else None
            isint = all(re.match(r"^-?\d+$", x) for x in (m.group(1), m.group(2))) and (step is None or step == int(step))
            if step:
                n = int(round((hi - lo) / step)) + 1
                vals = [round(lo + step * i, 6) for i in range(n)]
                if isint:
                    vals = [int(x) for x in vals]
                params.append({"name": k, "kind": "grid", "values": vals})
            else:
                params.append({"name": k, "kind": "int" if isint else "float", "lo": lo, "hi": hi})
        else:
            params.append({"name": k, "kind": "cat", "values": [parse_value(x) for x in split_top(v)]})
    return params


def sample(p, rng):
    if p["kind"] == "float":
        return round(rng.uniform(p["lo"], p["hi"]), 5)
    if p["kind"] == "int":
        return rng.randint(int(p["lo"]), int(p["hi"]))
    return rng.choice(p["values"])


def mutate(p, v, rng, scale):
    if p["kind"] == "float":
        span = p["hi"] - p["lo"]
        return round(min(p["hi"], max(p["lo"], v + rng.gauss(0, span * scale))), 5)
    if p["kind"] == "int":
        span = p["hi"] - p["lo"]
        return int(min(p["hi"], max(p["lo"], round(v + rng.gauss(0, max(1, span * scale))))))
    vals = p["values"]
    if p["kind"] == "grid" and v in vals:
        i = vals.index(v)
        j = min(len(vals) - 1, max(0, i + rng.choice((-1, 1)) * max(1, int(round(len(vals) * scale * rng.random())))))
        return vals[j]
    return rng.choice(vals) if rng.random() < max(0.15, scale) else v


def rank_key(r, minimize):
    feasible = r.get("errors", 1) == 0 and not r.get("sim_failure") and not r.get("timeout")
    exp_ok = r.get("expect") is not False
    s = r.get("score")
    if s is None:
        s = -math.inf if not minimize else math.inf
    return (1 if feasible else 0, 1 if exp_ok else 0, -s if minimize else s)


def distinct_top(ranked, k, near=0.05):
    """The best k results that are not near-copies of a better one.
    Near-copy: every number within `near` of that value's searched range, and everything else equal."""
    vals = {}
    for r in ranked:
        for a, b in (r.get("cfg") or {}).items():
            if isinstance(b, (int, float)) and not isinstance(b, bool):
                lo, hi = vals.get(a, (b, b))
                vals[a] = (min(lo, b), max(hi, b))

    def close(x, y):
        for a in x.keys() | y.keys():
            p, q = x.get(a), y.get(a)
            if p == q:
                continue
            if a not in vals or not all(isinstance(v, (int, float)) and not isinstance(v, bool) for v in (p, q)):
                return False
            if abs(p - q) > near * (vals[a][1] - vals[a][0]) + 1e-9:
                return False
        return True

    top = []
    for r in ranked:
        if len(top) >= k:
            break
        if near <= 0 or not any(close(r.get("cfg") or {}, t.get("cfg") or {}) for t in top):
            top.append(r)
    return top


def cmd_opt(args, grid_only=False):
    import story
    spath = story.gate(args, args.chip)
    lua = find_lua()
    files, entry, root = load_chip(args.chip, args.root)
    job = build_job(args, files, entry)
    params = parse_params(args.param)
    if not params:
        sys.exit("sfsim: give at least one --param name=lo:hi | lo:hi:step | a,b,c")
    if not grid_only and not job.get("score") and not job.get("expect"):
        sys.exit("sfsim: opt needs a \"score\" expression (and/or an \"expect\" block) in the scenario, e.g. \"score\": \"-abs(holo(1).pos.z - 50)\"")
    if args.fast:
        job.setdefault("fps", 20)
        job["players"] = min(job.get("players", 2), 1) if not args.players else job["players"]
    job["capture"] = False
    jobs = args.jobs or os.cpu_count() or 2
    if args.seed is None:
        args.seed = random.SystemRandom().randrange(1, 10 ** 9)
    rng = random.Random(args.seed)
    grid_ok = all(p["kind"] in ("grid", "cat") for p in params)
    combos = 1
    for p in params:
        combos *= len(p["values"]) if p["kind"] in ("grid", "cat") else 10 ** 9
    t0 = time.time()
    pool = Pool(lua, job, jobs, timeout=args.timeout)
    seen, results = {}, []
    counter = [0]

    def batch(cfgs):
        vs = []
        for c in cfgs:
            key = json.dumps(c, sort_keys=True)
            if key in seen:
                continue
            seen[key] = None
            counter[0] += 1
            vs.append({"i": counter[0], "cfg": c})
        if not vs:
            return []
        rs = pool.map(vs)
        byi = {v["i"]: v["cfg"] for v in vs}
        for r in rs:
            r["cfg"] = byi.get(r.get("i"))
            seen[json.dumps(r["cfg"], sort_keys=True)] = r
        results.extend(rs)
        return rs

    budget = args.budget
    try:
        if grid_only or (grid_ok and combos <= budget):
            names = [p["name"] for p in params]
            allc = [dict(zip(names, vals)) for vals in itertools.product(*[p["values"] for p in params])]
            if len(allc) > budget:
                if grid_only:
                    sys.exit(f"sfsim: {len(allc)} combinations > --budget {budget}")
                allc = rng.sample(allc, budget)
            batch(allc)
            method = f"grid ({len(allc)} combos)"
        else:
            n0 = max(jobs * 4, int(budget * 0.35))
            batch([{p["name"]: sample(p, rng) for p in params} for _ in range(n0)])
            gen, scale = 0, 0.25
            while len(results) < budget:
                gen += 1
                ranked = sorted(results, key=lambda r: rank_key(r, args.minimize), reverse=True)
                elite = [r for r in ranked[: max(4, jobs * 2)] if r.get("cfg")]
                kids = []
                per = max(1, min(budget - len(results), jobs * 8) // max(1, len(elite)))
                for e in elite:
                    for _ in range(per):
                        c = dict(e["cfg"])
                        for p in params:
                            if rng.random() < max(0.35, 1.0 / len(params)):
                                c[p["name"]] = mutate(p, c[p["name"]], rng, scale)
                        kids.append(c)
                if not batch(kids):
                    scale = min(0.5, scale * 1.5)
                    batch([{p["name"]: sample(p, rng) for p in params} for _ in range(jobs * 4)])
                else:
                    scale = max(0.01, scale * 0.8)
                if gen > 400:
                    break
            method = f"random+evolution ({gen} generations)"
    finally:
        pool.close()
    dt = time.time() - t0
    ranked = sorted(results, key=lambda r: rank_key(r, args.minimize), reverse=True)
    od = out_dir(args, ("sweep_" if grid_only else "opt_") + entry)
    json.dump(ranked, open(os.path.join(od, "results.json"), "w"), default=str)
    nerr = sum(1 for r in results if r.get("errors"))
    print(f"sfsim {('sweep' if grid_only else 'opt')} | {len(results)} runs in {dt:.2f}s ({len(results) / max(dt, 1e-9):.0f} runs/s, {jobs} workers) | method: {method} | --seed {args.seed}")
    scores = {fmt_val(r.get("score")) for r in results}
    print(f"different scores: {len(scores)} in {len(results)} runs" + (" (the score cannot tell most of these apart)" if len(results) >= 20 and len(scores) * 10 <= len(results) else ""))
    print(f"feasible (0 errors): {len(results) - nerr}/{len(results)}" + (f" | expect pass: {sum(1 for r in results if r.get('expect'))}" if job.get("expect") else ""))
    errs = {}
    for r in results:
        if r.get("err"):
            errs[r["err"]] = errs.get(r["err"], 0) + 1
    for e, n in sorted(errs.items(), key=lambda kv: -kv[1])[:3]:
        print(f"  error x{n}: {e}")
    top = distinct_top(ranked, args.top, args.near)
    print("TOP:" if args.near <= 0 else f"TOP (near-copies within {args.near:.0%} of the range left out):")
    for k, r in enumerate(top, 1):
        cfgs = " ".join(f"{a}={fmt_val(b)}" for a, b in (r.get("cfg") or {}).items())
        extra = ""
        if r.get("fails"):
            extra = " | fails: " + "; ".join(r["fails"][:2])
        pr = " ".join(f"{a}={fmt_val(b)}" for a, b in (r.get("probes") or {}).items())
        print(f"  #{k} score={fmt_val(r.get('score'))} err={r.get('errors')} cpu={r.get('cpu')}% | {cfgs}" + (f" | {pr}" if pr else "") + extra)
    best = ranked[0] if ranked else None
    story.log_run(spath, "sweep" if grid_only else "opt", sys.argv[1:], None, [
        f"{len(results)} variants in {dt:.2f}s · feasible {len(results) - nerr}/{len(results)} · method {method}",
        "best: score=" + fmt_val(best.get("score")) + " cpu=" + str(best.get("cpu")) + "% | " + " ".join(f"{a}={fmt_val(b)}" for a, b in (best.get("cfg") or {}).items()) if best else "no result"])
    if best and best.get("cfg"):
        print("BEST CFG (paste into the chip's CFG table):")
        for a, b in best["cfg"].items():
            print(f"  {a} = {lua_literal(b)},")
    # render top variants
    if not args.no_frames and top:
        from raster import render_variants
        fulljob = build_job(args, files, entry)
        if args.surface:
            fulljob["capture"] = {"times": [fulljob.get("duration", 5)]}
        reps = []
        show = top if not grid_only else ranked[: args.max_render]
        if grid_only:
            show = sorted(show, key=lambda r: r.get("i", 0))
        for r in show:
            rep = run_full(lua, fulljob, {"cfg": r["cfg"]})
            reps.append((r, rep))
        sheet = render_variants(reps, od, surface=args.surface, view=args.view)
        print(f"SHEET {len(reps)} variants -> {sheet}")
    print(f"OUT {od}")
    return 0


def lua_literal(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return f"{v:g}" if isinstance(v, float) else str(v)
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, list):
        if len(v) in (3, 4) and all(isinstance(x, (int, float)) for x in v):
            return f"Color({', '.join(str(int(x)) for x in v)})" if all(0 <= x <= 255 for x in v) else "{" + ", ".join(lua_literal(x) for x in v) + "}"
        return "{" + ", ".join(lua_literal(x) for x in v) + "}"
    return json.dumps(v)


def cmd_bench(args):
    import story
    spath = story.gate(args, args.chip)
    lua = find_lua()
    files, entry, root = load_chip(args.chip, args.root)
    job = build_job(args, files, entry)
    job["capture"] = False
    jobs = args.jobs or os.cpu_count() or 2
    pool = Pool(lua, job, jobs)
    try:
        t0 = time.time()
        rs = pool.map([{"i": i} for i in range(args.n)])
        dt = time.time() - t0
    finally:
        pool.close()
    ms = sorted(r.get("ms", 0) for r in rs if r.get("ms") is not None)
    med = ms[len(ms) // 2] if ms else 0
    print(f"{args.n} runs of {job.get('duration')}s sim ({job.get('players')} players, {job.get('fps', 60)} fps) in {dt:.2f}s = {args.n / dt:.0f} runs/s on {jobs} workers | median {med} ms/run | {lua}")
    story.log_run(spath, "bench", sys.argv[1:], None, [f"{args.n} runs in {dt:.2f}s = {args.n / dt:.0f} runs/s, median {med} ms/run"])
    return 0


def cmd_api(args):
    tsv = os.path.join(HERE, "engine", "api_index.tsv")
    rows = [l.rstrip("\n").split("\t") for l in open(tsv, encoding="utf-8")][1:]
    q = args.name
    out = []
    if args.hook:
        out = [r for r in rows if r[1] == "hook" and r[2].lower() == args.hook.lower()]
    elif args.search:
        words = [w.lower() for w in args.search]
        out = [r for r in rows if all(w in (r[0] + "." + r[2] + " " + r[7]).lower() for w in words)][:40]
    elif q:
        if q.endswith(":"):
            t = q[:-1]
            chain, cur = [], t
            types = {r[0]: r[5] for r in rows if r[1] == "type"}
            while cur:
                chain.append(cur)
                cur = types.get(cur)
            out = [r for r in rows if r[1] == "method" and r[0] in chain]
        elif q.endswith("."):
            out = [r for r in rows if r[0] == q[:-1] and r[1] in ("function", "table")]
        else:
            sep = ":" if ":" in q else "."
            owner, _, name = q.rpartition(sep)
            if not owner:
                out = [r for r in rows if r[2] == q and r[1] in ("function", "method", "hook")]
            else:
                out = [r for r in rows if r[0] == owner and r[2] == name]
                if not out:  # inherited
                    types = {r[0]: r[5] for r in rows if r[1] == "type"}
                    cur = types.get(owner)
                    while cur and not out:
                        out = [r for r in rows if r[0] == cur and r[2] == name]
                        cur = types.get(cur)
    if not out:
        import difflib
        names = [f"{r[0]}{':' if r[1] == 'method' else '.'}{r[2]}" for r in rows if r[1] in ("function", "method")]
        sug = difflib.get_close_matches(q or "", names, n=6, cutoff=0.5)
        print(f"NOT FOUND: {q or args.hook}" + (f". Closest: {', '.join(sug)}" if sug else ""))
        return 1
    for r in out[:200]:
        owner, kind, name, realm, params, rets, src, desc = (r + [""] * 8)[:8]
        sep = ":" if kind == "method" else ("" if kind == "hook" else ".")
        o = "" if kind == "hook" else ("" if owner == "builtins" else owner)
        rr = {"server": "SV", "client": "CL", "shared": "SH"}.get(realm, realm)
        print(f"[{rr}] {o}{sep if o else ''}{name}({params})" + (f" -> {rets}" if rets else "") + f"  ({src})" + (f"\n      {desc[:220]}" if desc and (len(out) < 12) else ""))
    return 0


def cmd_lua(args):
    lua = find_lua()
    p = subprocess.run([lua, "-e", "print(jit and jit.version or _VERSION)"], capture_output=True, text=True)
    print(f"{lua}: {p.stdout.strip() or p.stderr.strip()}")
    return 0


def cmd_selftest(args):
    lua = find_lua()
    ex = os.path.join(HERE, "..", "assets", "examples")
    ok = True
    for name, want in (("hud_net.txt", 0), ("rules.txt", 0), ("express.txt", 0), ("leave_trace.txt", 0), ("leave_net.txt", 0), ("npc_damage.txt", 0), ("prop_protect.txt", 0), ("npc_impact.txt", 0), ("broken.txt", 1)):
        path = os.path.join(ex, name)
        if not os.path.exists(path):
            continue
        sc = path.replace(".txt", ".json")
        a = argparse.Namespace(chip=path, root=None, scenario=sc if os.path.exists(sc) else None, duration=None, players=None, fps=None, cpu_scale=None, set=[], no_frames=False, json=False, out=None, verbose=False, view="auto", timeout=60)
        files, entry, root = load_chip(path)
        rep = run_full(lua, build_job(a, files, entry))
        nerr = len(rep.get("errors") or [])
        crashed = bool(rep.get("sim_failure"))
        exp_ok = not rep.get("expect") or rep["expect"]["pass"]
        # an engine crash is never a pass, even for the chip that is meant to fail
        good = not crashed and (nerr == 0 and exp_ok if want == 0 else nerr >= 1)
        print(f"{'ok ' if good else 'BAD'} {name}: errors={nerr} expect={rep.get('expect', {}) and rep['expect'].get('pass')} {rep.get('sim_failure') or ''}")
        ok = ok and good
    ok = selftest_top() and ok
    ok = selftest_script_step(lua) and ok
    ok = selftest_fuzz(lua, ex) and ok
    print("selftest", "passed" if ok else "FAILED")
    return 0 if ok else 1


def selftest_top():
    """TOP must skip near-copies, keep real alternatives and never drop the best one."""
    rs = [{"cfg": {"x": x, "font": f}, "score": s} for x, f, s in
          ((50, "a", 9), (51, "a", 8), (50, "b", 7), (90, "a", 6), (0, "a", 5), (100, "a", 4))]
    got = [r["score"] for r in distinct_top(rs, 3)]
    ok = got == [9, 7, 6] and distinct_top(rs, 3, 0) == rs[:3] and distinct_top([], 3) == []
    print(f"{'ok ' if ok else 'BAD'} distinct top: {got}")
    return ok


def selftest_script_step(lua):
    """A scripted step without its setup is the test's mistake; a bug inside the chip that a step sets off is the chip's."""
    from fuzz import split_script_error
    src = "--@name step\n--@server\nfunction broken()\n    local x\n    return x.y\nend\n"
    got = []
    with tempfile.TemporaryDirectory() as td:
        chip = os.path.join(td, "step.txt")
        open(chip, "w").write(src)
        for step in ("missing.part = 1", "broken()"):
            sc = os.path.join(td, "s.json")
            json.dump({"duration": 0.5, "events": [{"t": 0.2, "lua": step, "realm": "server"}]}, open(sc, "w"))
            a = argparse.Namespace(chip=chip, root=None, scenario=sc, duration=None, players=None, fps=None, cpu_scale=None, set=[])
            files, entry, root = load_chip(chip)
            judged, skipped = split_script_error(run_full(lua, build_job(a, files, entry)).get("errors") or [])
            got.append((len(judged), bool(skipped)))
    ok = got == [(0, True), (1, False)]
    print(f"{'ok ' if ok else 'BAD'} scripted step vs chip bug: {got}")
    return ok


def selftest_fuzz(lua, ex):
    """planted bug (chat /arm, then USE within 1 s): fuzz --seed 1 must find it and minimize it to <= 3 events in 30 s,
    and the written regression scenario must fail under `run`."""
    import fuzz, io, contextlib
    chip, seed = os.path.join(ex, "fuzz_bug.txt"), os.path.join(ex, "fuzz_bug.json")
    if not os.path.exists(chip):
        return True
    with tempfile.TemporaryDirectory() as td:
        a = argparse.Namespace(chip=chip, root=None, scenario=[seed], time=30, budget=None, jobs=2, seed=1, out=td, rules=None,
                               no_coverage=False, max_events=60, keep_going=False, timeout=60, story=None, no_story=True)
        buf = io.StringIO()
        t0 = time.time()
        with contextlib.redirect_stdout(buf):
            fz = fuzz.Fuzzer(a)
            code = fz.run()
        dt = time.time() - t0
        fails = fz.report["fails"]
        f = fails[0] if fails else {}
        good = code == 1 and len(fails) == 1 and f.get("kind") == "error" and f.get("min_events", 99) <= 3 and not f.get("flaky") and dt <= 30
        if good:
            ra = argparse.Namespace(chip=chip, root=None, scenario=f["file"], duration=None, players=None, fps=None, cpu_scale=None, set=[])
            files, entry, root = load_chip(chip)
            rep = run_full(lua, build_job(ra, files, entry))
            good = bool(rep.get("errors")) and rep.get("expect") and not rep["expect"]["pass"]
        print(f"{'ok ' if good else 'BAD'} fuzz planted bug: {len(fails)} fail(s), {f.get('min_events')} events after minimizing, "
              f"found at run {f.get('found_at_run')}, {dt:.1f}s{'' if good else chr(10) + buf.getvalue()[-1500:]}")
        return good


def cmd_build_api(args):
    out = os.path.join(HERE, "engine")
    subprocess.run([sys.executable, os.path.join(HERE, "tools", "gen_api.py"), args.sfdir, out] + (args.addon or []), check=True)
    return 0


def cmd_import_dump(args):
    """Convert sfsim_dump output (garrysmod/data/sfsim_dump/*_sv.txt) into engine/gamedata/*.txt."""
    src = os.path.expanduser(args.dumpdir)
    out = os.path.join(HERE, "engine", "gamedata")
    os.makedirs(out, exist_ok=True)

    def load(name):
        p = os.path.join(src, name + "_sv.txt")
        if not os.path.exists(p):
            return None
        with open(p, encoding="utf-8") as f:
            return json.load(f)

    def num(x):
        return ("%.3f" % x).rstrip("0").rstrip(".")

    done = []
    man, lim = load("manifest"), load("limits")
    meta = {"manifest": man, "convars": (lim or {}).get("convars", {}), "tick_interval": (lim or man or {}).get("tick_interval"),
            "source": src}
    with open(os.path.join(out, "meta.json"), "w") as f:
        json.dump(meta, f, indent=1, sort_keys=True)
    done.append("meta")
    mdl = load("models")
    if mdl:
        # one model per line: name x1 y1 z1 x2 y2 z2 mass|- surfmat|-
        with open(os.path.join(out, "models.txt"), "w") as f, open(os.path.join(out, "bones.txt"), "w") as fb:
            for name in sorted(mdl["models"]):
                r = mdl["models"][name]
                b = r["mins"] + r["maxs"]
                f.write(" ".join([name] + [num(x) for x in b] + [num(r["mass"]) if "mass" in r else "-", r.get("mat") or "-"]) + "\n")
                if r.get("bones"):
                    fb.write(name + "\t" + "\t".join(r["bones"]) + "\n")
        done.append("models %d" % len(mdl["models"]))
    a = load("assets")
    if a:
        for kind in ("models", "materials", "sounds", "soundscripts", "pcf"):
            with open(os.path.join(out, "assets_%s.txt" % kind), "w") as f:
                f.write("\n".join(a.get(kind, [])) + "\n")
        done.append("assets " + " ".join("%s=%d" % (k, len(a.get(k, []))) for k in ("materials", "sounds", "soundscripts", "models")))
    sf = load("surfaces")
    if sf:
        # one surface per line: name friction elasticity density
        with open(os.path.join(out, "surfaces.txt"), "w") as f:
            for name in sorted(sf["surfaces"]):
                r = sf["surfaces"][name]
                if " " in name:
                    continue
                f.write("%s %s %s %s\n" % (name.lower(), num(r["friction"]), num(r["elasticity"]), num(r["density"])))
        done.append("surfaces %d (ground: %s)" % (len(sf["surfaces"]), sf.get("ground")))
    mp = load("map")
    if mp:
        # brush polygons -> triangle fans, one triangle per line (9 numbers)
        name = mp.get("map", "unknown")
        n = 0
        with open(os.path.join(out, "map_%s.tri" % name), "w") as f:
            # 10th number: 0 solid face, 1 sky face (solid, traces report HitSky)
            for flag, key in ((0, "polys"), (0, "polys_nodraw"), (1, "polys_sky")):
                for p in mp.get(key, []):
                    v = [p[i:i + 3] for i in range(0, len(p) - 2, 3)]
                    for k in range(1, len(v) - 1):
                        f.write(" ".join(num(c) for c in v[0] + v[k] + v[k + 1]) + " %d\n" % flag)
                        n += 1
        dh = mp.get("disp_heights")
        if dh and dh.get("rows") and any(c for r in dh["rows"] for c in r):
            # displacement terrain as a height grid: header x0 y0 step nx ny, then one row per line,
            # points separated by spaces, layers by "/", "-" for no terrain
            rows = dh["rows"]
            with open(os.path.join(out, "map_%s.disp" % name), "w") as f:
                f.write("%s %s %s %d %d\n" % (num(dh["x0"]), num(dh["y0"]), num(dh["step"]), len(rows[0]), len(rows)))
                for r in rows:
                    f.write(" ".join(("/".join(num(z) for z in c) if isinstance(c, list) else num(c)) if c else "-" for c in r) + "\n")
            done.append("terrain grid %dx%d (step %s)" % (len(rows[0]), len(rows), dh["step"]))
        if mp.get("bounds"):
            with open(os.path.join(out, "map_%s.bounds" % name), "w") as f:
                f.write(" ".join(num(c) for c in mp["bounds"]) + "\n")
        stale = os.path.join(out, "map_%s.json" % name)
        if os.path.exists(stale):
            os.remove(stale)
        done.append("map %s: %d triangles (scenario: \"world\": {\"map\": \"%s\"})" % (name, n, name))
    print("import-dump -> %s\n  " % out + "\n  ".join(done))
    return 0


CPU_LUA_TESTS = ["lua_arith", "lua_table_rw", "lua_closure_call", "math_sin", "bit_band", "Vector_new", "Vector_add", "Vector_mul",
                 "Vector_getLength", "Vector_dot", "Vector_getNormalized", "Vector_index", "Angle_new", "Angle_getForward",
                 "string_format", "table_insert"]
CPU_CHARGED = {"Entity_getPos": "Entity.getPos", "Entity_getAngles": "Entity.getAngles", "Entity_localToWorld": "Entity.localToWorld",
               "Entity_getVelocity": "Entity.getVelocity", "Entity_getClass": "Entity.getClass", "Holo_setPos": "Hologram.setPos",
               "Holo_setAngles": "Hologram.setAngles", "Holo_setColor": "Hologram.setColor", "physobj_getMass": "PhysObj.getMass",
               "find_inSphere": "find.inSphere", "find_byClass": "find.byClass", "trace_line": "trace.line", "trace_hull": "trace.hull",
               "json_encode": "json.encode", "localToWorld": "builtins.localToWorld", "isValid": "builtins.isValid",
               "timer_curtime": "timer.curtime", "prop_create": "prop.create", "holo_create": "hologram.create"}


def cmd_cpu_profile(args):
    """Build engine/gamedata/cpu_<name>.json from cpu_probe.txt output measured in game."""
    import statistics
    game = {}
    with open(args.probe_output, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line.startswith("CPU {"):
                game.update(json.loads(line[4:]))
    if not game:
        sys.exit("no 'CPU {...}' lines in " + args.probe_output)
    probe = os.path.join(os.path.dirname(HERE), "..", "chips", "fidelity_probes", "cpu_probe.txt")
    probe = args.probe or os.path.normpath(probe)
    runs = []
    with tempfile.TemporaryDirectory() as td:
        scen = os.path.join(td, "s.json")
        with open(scen, "w") as f:
            json.dump({"duration": 27, "capture": False, "engine_costs": False, "cpu_profile": False, "cpu_scale": 1}, f)
        for i in range(args.runs):
            out = os.path.join(td, "o%d" % i)
            subprocess.run([sys.executable, os.path.join(HERE, "sfsim.py"), "run", probe, "-s", scen, "--no-story", "-o", out],
                           capture_output=True, text=True, timeout=300)
            rep = json.load(open(os.path.join(out, "report.json")))
            r = {}
            for p in rep["prints"]:
                m = p[2] if isinstance(p, list) else p
                if m.startswith("CPU {"):
                    r.update(json.loads(m[4:]))
            runs.append(r)
    sim = {k: statistics.median(r[k] for r in runs if k in r) for k in game if any(k in r for r in runs)}
    ratios = [game[k] / sim[k] for k in CPU_LUA_TESTS if k in game and sim.get(k, 0) > 0.003]
    scale = round(statistics.median(ratios), 3)
    charges = {}
    for t, key in CPU_CHARGED.items():
        if t in game and t in sim:
            charges[key] = round(game[t] - scale * sim[t], 4)
    prof = {"name": args.name, "lua_scale": scale, "charges": charges, "source": os.path.basename(args.probe_output),
            "game_us": game, "sim_us": {k: round(v, 4) for k, v in sim.items()}}
    if args.quota:
        prof["quota_us"] = args.quota
    out = os.path.join(HERE, "engine", "gamedata", "cpu_%s.json" % args.name)
    with open(out, "w") as f:
        json.dump(prof, f, indent=1, sort_keys=True)
    print("cpu-profile %s -> %s\n  lua_scale %.2f (median of %d Lua tests)\n  %d charged functions%s" % (
        args.name, out, scale, len(ratios), len(charges), ("\n  quota %dus" % args.quota) if args.quota else ""))
    return 0


def _angle_matrix(p, y, r):
    sp, cp = math.sin(math.radians(p)), math.cos(math.radians(p))
    sy, cy = math.sin(math.radians(y)), math.cos(math.radians(y))
    sr, cr = math.sin(math.radians(r)), math.cos(math.radians(r))
    return [[cp * cy, sr * sp * cy - cr * sy, cr * sp * cy + sr * sy],
            [cp * sy, sr * sp * sy + cr * cy, cr * sp * sy - sr * cy],
            [-sp, sr * cp, cr * cp]]


def _box_tris(mins, maxs, origin, ang):
    """12 triangles of a rotated box, wound so the computed normal points into the box (like brush faces)."""
    m = _angle_matrix(*ang)
    def w(x, y, z):
        return [origin[i] + m[i][0] * x + m[i][1] * y + m[i][2] * z for i in range(3)]
    c = [w(x, y, z) for x in (mins[0], maxs[0]) for y in (mins[1], maxs[1]) for z in (mins[2], maxs[2])]
    ctr = [sum(v[i] for v in c) / 8 for i in range(3)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    out = []
    for f in faces:
        q = [c[i] for i in f]
        for a, b, d in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
            e = [b[i] - a[i] for i in range(3)]; g = [d[i] - a[i] for i in range(3)]
            n = [e[1] * g[2] - e[2] * g[1], e[2] * g[0] - e[0] * g[2], e[0] * g[1] - e[1] * g[0]]
            fc = [(a[i] + b[i] + d[i]) / 3 - ctr[i] for i in range(3)]
            if sum(n[i] * fc[i] for i in range(3)) > 0:   # points out of the box: flip
                b, d = d, b
            out.append(a + b + d)
    return out


def cmd_import_props(args):
    """Static props (from the BSP) + solid brush entities (from the dump) -> gamedata/map_<name>.extra.tri"""
    sys.path.insert(0, os.path.join(HERE, "tools"))
    import bsp_props
    src = os.path.expanduser(args.dumpdir)
    name = os.path.splitext(os.path.basename(args.bsp))[0]
    sp = bsp_props.static_props(args.bsp) or {"props": []}
    def load(fn):
        p = os.path.join(src, fn)
        return json.load(open(p, encoding="utf-8")) if os.path.exists(p) else None
    sm = load("staticmodels_%s_sv.txt" % name) or {"models": {}}
    be = load("brushents_%s_sv.txt" % name) or {"ents": []}
    def num(x):
        return ("%.2f" % x).rstrip("0").rstrip(".")
    n_props = n_tris = n_skip = 0
    # static props, instanced: "M <model> <ntris>" + model-space triangles (physics mesh, wound into the
    # solid like brush faces; a box when the model has no physics mesh), then "I <model> x y z pitch yaw roll"
    # Source: SOLID_VPHYSICS (6) static props collide by their physics mesh (none -> no collision);
    # SOLID_BBOX (2) by their bounding box; 0 = not solid
    def collides(mdl, solid):
        b = sm["models"].get(mdl)
        if not b or not solid:
            return False
        return bool(b.get("hulls")) if solid == 6 else True
    used = {}
    for mdl, x, y, z, ap, ay, ar, solid in sp["props"]:
        if collides(mdl, solid):
            used[mdl] = "hull" if solid == 6 else "box"
    def hull_tris(h):
        v = [h[i:i + 3] for i in range(0, len(h) - 2, 3)]
        ctr = [sum(p[i] for p in v) / max(1, len(v)) for i in range(3)]
        out = []
        for k in range(0, len(v) - 2, 3):
            a, b, d = v[k], v[k + 1], v[k + 2]
            e = [b[i] - a[i] for i in range(3)]; g = [d[i] - a[i] for i in range(3)]
            n = [e[1] * g[2] - e[2] * g[1], e[2] * g[0] - e[0] * g[2], e[0] * g[1] - e[1] * g[0]]
            fc = [(a[i] + b[i] + d[i]) / 3 - ctr[i] for i in range(3)]
            if sum(n[i] * fc[i] for i in range(3)) > 0:
                b, d = d, b
            out.append(a + b + d)
        return out
    with open(os.path.join(HERE, "engine", "gamedata", "map_%s.props" % name), "w") as f:
        for mdl in sorted(used):
            b = sm["models"][mdl]
            tris = [t for h in b.get("hulls") or [] for t in hull_tris(h)] if used[mdl] == "hull" else []
            if not tris:
                tris = _box_tris(b["mins"], b["maxs"], (0, 0, 0), (0, 0, 0))
            f.write("M %s %d\n" % (mdl, len(tris)))
            for t in tris:
                f.write(" ".join(num(c) for c in t) + "\n")
        for mdl, x, y, z, ap, ay, ar, solid in sp["props"]:
            if not collides(mdl, solid):
                n_skip += 1
                continue
            f.write("I %s %s %s %s %s %s %s\n" % (mdl, num(x), num(y), num(z), num(ap), num(ay), num(ar)))
            n_props += 1
    with open(os.path.join(HERE, "engine", "gamedata", "map_%s.extra.tri" % name), "w") as f:
        n_ents = 0
        for e in be["ents"]:
            if e["class"].startswith("trigger_"):
                continue
            n_ents += 1
            for p in e["polys"]:
                v = [p[i:i + 3] for i in range(0, len(p) - 2, 3)]
                for k in range(1, len(v) - 1):
                    f.write(" ".join(num(c) for c in v[0] + v[k] + v[k + 1]) + " 0\n")
                    n_tris += 1
    print("import-props %s: %d static props on %d models (%d skipped: not solid or no size), %d brush entities (%d triangles)" % (
        name, n_props, len(used), n_skip, n_ents, n_tris))
    return 0


def main():
    sys.path.insert(0, HERE)
    import signal
    signal.signal(signal.SIGPIPE, signal.SIG_DFL)
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)

    def common(p, frames=True):
        p.add_argument("chip")
        p.add_argument("--root", help="starfall root (default: the chip's folder)")
        p.add_argument("-s", "--scenario", help="scenario JSON (events, expect, score, probes, track, world, cfg...)")
        p.add_argument("-d", "--duration", type=float)
        p.add_argument("-p", "--players", type=int)
        p.add_argument("--fps", type=float)
        p.add_argument("--cpu-scale", type=float)
        p.add_argument("--set", action="append", help="CFG override key=value (dotted keys for nested)")
        p.add_argument("-o", "--out")
        p.add_argument("--timeout", type=float, default=60)
        p.add_argument("--view", default="auto", help="3D view: auto|eye|camera|none")
        p.add_argument("--story", help="writer's sim story file (default: $SFSIM_STORY, else story.md next to the chip)")
        p.add_argument("--no-story", action="store_true", help="skip the writer's sim gate (automation only)")
        if frames:
            p.add_argument("--no-frames", action="store_true")

    p = sp.add_parser("run"); common(p)
    p.add_argument("--json", action="store_true"); p.add_argument("-v", "--verbose", action="store_true")
    p.set_defaults(fn=cmd_run)
    for name in ("opt", "sweep"):
        p = sp.add_parser(name); common(p)
        p.add_argument("--param", action="append", required=True)
        p.add_argument("--budget", type=int, default=2000 if name == "opt" else 400)
        p.add_argument("-j", "--jobs", type=int)
        p.add_argument("--top", type=int, default=6)
        p.add_argument("--minimize", action="store_true")
        p.add_argument("--fast", action="store_true", help="opt: 20 fps, 1 player while searching (renders use full settings)")
        p.add_argument("--seed", type=int, help="repeat a search: use the seed and -j that it printed (default: a new seed each time)")
        p.add_argument("--near", type=float, default=0.05, help="leave near-copies out of TOP: how close, as a share of each value's range (0 = show all)")
        p.add_argument("--surface", help="hud|screen|world: which surface to tile on the sheet")
        p.add_argument("--max-render", type=int, default=48)
        p.set_defaults(fn=(lambda a: cmd_opt(a, grid_only=True)) if name == "sweep" else cmd_opt)
    import fuzz
    fuzz.add_parser(sp, common)
    p = sp.add_parser("bench"); common(p, frames=False)
    p.add_argument("-n", type=int, default=500); p.add_argument("-j", "--jobs", type=int)
    p.set_defaults(fn=cmd_bench)
    p = sp.add_parser("api")
    p.add_argument("name", nargs="?"); p.add_argument("--hook"); p.add_argument("--search", nargs="+")
    p.set_defaults(fn=cmd_api)
    sp.add_parser("lua").set_defaults(fn=cmd_lua)
    sp.add_parser("selftest").set_defaults(fn=cmd_selftest)
    p = sp.add_parser("build-api"); p.add_argument("sfdir"); p.add_argument("--addon", action="append"); p.set_defaults(fn=cmd_build_api)
    p = sp.add_parser("cpu-profile"); p.add_argument("name"); p.add_argument("probe_output"); p.add_argument("--quota", type=int, help="server CPU quota in us")
    p.add_argument("--runs", type=int, default=3); p.add_argument("--probe"); p.set_defaults(fn=cmd_cpu_profile)
    p = sp.add_parser("import-props"); p.add_argument("bsp"); p.add_argument("dumpdir", nargs="?", default="~/gmodds/garrysmod/data/sfsim_dump"); p.set_defaults(fn=cmd_import_props)
    p = sp.add_parser("import-dump"); p.add_argument("dumpdir", nargs="?", default="~/gmodds/garrysmod/data/sfsim_dump"); p.set_defaults(fn=cmd_import_dump)
    import story
    story.add_parser(sp)
    args = ap.parse_args()
    sys.exit(args.fn(args))


if __name__ == "__main__":
    main()
