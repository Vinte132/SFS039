"""
Writer's sim: every sfsim run starts with a story told from the AGI's perspective.

Order (enforced):
  1. Request          Phase 0-1  initial state, the anomaly the user brought
  2. Plan             Phase 2-3  self-model (what I know / can't know), goals under resource pressure
  3. Simulation       Phase 4    counterfactual runs: entries appended automatically from real reports
  4. Final product    Phase 5    hand-off to the user, plus the terminal insight (distilled principle)

run / opt / sweep / bench refuse to start until sections 1 and 2 hold real prose.
`story finish` refuses to close until section 3 has a run and section 4 is written.
"""
import datetime
import hashlib
import html
import os
import re

WRITE = "<!-- WRITE:"
SECTIONS = ["1. Request", "2. Plan", "3. Simulation", "4. Final product"]
MIN_WORDS = {"1. Request": 60, "2. Plan": 60, "4. Final product": 40}
AUTO_START = "<!-- SFSIM RUN LOG (auto) -->"
AUTO_END = "<!-- /SFSIM RUN LOG -->"

TEMPLATE = """# {title}

> Writer's sim for: `{chip}` · started {when}
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** {request}

{w} In the AGI's voice: what arrived, from whom, what state the system was in, and what in the request
does not fit the current model (the anomaly). Name the concrete things: file names, numbers, the server,
what the user has said before. 60+ words. -->

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
{w} What the AGI knows and cannot know (realms, API index, what sfsim cannot simulate), the budgets
(CPU quota, net, holograms, props), the goals ranked, and the first experiment it will run and what result
would prove it wrong. 60+ words. -->

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
{auto_start}
{auto_end}

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
{w} The hand-off in the AGI's voice: what it delivers, what stayed unverified, what it asks the user
to check in game, and one distilled principle it will reuse next time. 40+ words. -->
"""


def _read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def _write(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
    os.replace(tmp, path)


def sections(text):
    """Return {name: body} for the four known sections."""
    out, cur, buf = {}, None, []
    for line in text.splitlines():
        m = re.match(r"^##\s+(.+?)\s*$", line)
        if m and m.group(1) in SECTIONS:
            if cur:
                out[cur] = "\n".join(buf)
            cur, buf = m.group(1), []
        elif cur:
            buf.append(line)
    if cur:
        out[cur] = "\n".join(buf)
    return out


def prose_words(body):
    body = re.sub(r"<!--.*?-->", " ", body, flags=re.S)                 # comments and placeholders
    body = re.sub(re.escape(AUTO_START) + ".*?" + re.escape(AUTO_END), " ", body, flags=re.S)
    body = re.sub(r"^\*\*User's words:\*\*.*$", " ", body, flags=re.M)  # the quoted request is not prose
    body = re.sub(r"^>.*$", " ", body, flags=re.M)
    return len(re.findall(r"[A-Za-z][A-Za-z'’-]*", body))


def problems(path, stage):
    """stage: 'run' (before a run) or 'finish'. Returns a list of human-readable problems."""
    if not os.path.exists(path):
        return [f"no story file at {path}: start with  sfsim.py story init {path} --chip <chip> --request \"...\""]
    text = _read(path)
    sec = sections(text)
    need = ["1. Request", "2. Plan"] + (["3. Simulation", "4. Final product"] if stage == "finish" else [])
    out = []
    for name in need:
        if name not in sec:
            out.append(f"section '## {name}' is missing")
            continue
        body = sec[name]
        if WRITE in body:
            out.append(f"section '{name}' still has a WRITE placeholder")
        if name in MIN_WORDS and prose_words(body) < MIN_WORDS[name]:
            out.append(f"section '{name}' has {prose_words(body)} words of prose; needs {MIN_WORDS[name]}+")
    order = [text.find("## " + n) for n in SECTIONS if ("## " + n) in text]
    if order != sorted(order):
        out.append("sections are out of order (Request, Plan, Simulation, Final product)")
    if stage == "finish":
        if AUTO_START not in text or "### Run " not in text:
            out.append("section '3. Simulation' has no run entries: run sfsim with --story first")
    return out


def gate(args, chip):
    """Called before run/opt/sweep/bench. Returns the story path to log into, or None (opt-out)."""
    if getattr(args, "no_story", False):
        print("WARN writer's sim skipped (--no-story): this run is not part of a story")
        return None
    path = getattr(args, "story", None) or os.environ.get("SFSIM_STORY")
    if not path:
        cand = os.path.join(os.path.dirname(os.path.abspath(chip)), "story.md")
        path = cand
    probs = problems(path, "run")
    if probs:
        print("WRITER'S SIM FIRST: the story must hold the Request and the Plan before any run.")
        for p in probs:
            print("  - " + p)
        print("  (automation only: pass --no-story)")
        raise SystemExit(3)
    return path


def _summary_lines(kind, rep=None, extra=None):
    L = []
    if rep is not None:
        if rep.get("sim_failure"):
            return [f"- SIM FAILURE (sfsim bug): {rep['sim_failure']}"]
        errs, warns, ex = rep.get("errors") or [], rep.get("warnings") or [], rep.get("expect")
        res = "PASS" if not errs and (not ex or ex.get("pass")) else "FAIL"
        L.append(f"- RESULT **{res}** · errors {len(errs)} · warnings {len(warns)}" + (f" · expect {'PASS' if ex.get('pass') else 'FAIL'}" if ex else ""))
        for e in errs[:3]:
            L.append(f"- error: `{e.get('msg', '')[:160]}`")
        if ex and not ex.get("pass"):
            for f in (ex.get("fails") or [])[:3]:
                L.append(f"- expect fail: `{str(f)[:160]}`")
        for c in (rep.get("cpu") or [])[:3]:
            L.append(f"- CPU {c.get('inst')}: peak {c.get('peak_pct')}% of quota")
        if rep.get("probes"):
            L.append("- probes: " + ", ".join(f"{k}={v}" for k, v in list(rep["probes"].items())[:6]))
        if "score" in rep:
            L.append(f"- score: {rep.get('score')}")
        un = rep.get("unsimulated") or {}
        if un:
            L.append("- not simulated: " + ", ".join(list(un)[:6]))
    for line in extra or []:
        L.append("- " + line)
    return L


def log_run(path, kind, argv, rep=None, extra=None):
    """Append one run entry to section 3 (between the auto markers). Numbers come from the report only."""
    if not path:
        return
    text = _read(path)
    n = len(re.findall(r"^### Run \d+", text, flags=re.M)) + 1
    when = datetime.datetime.now().strftime("%H:%M:%S")
    entry = [f"### Run {n} · {kind} · {when}", f"`sfsim.py {' '.join(argv)}`"] + _summary_lines(kind, rep, extra) + [""]
    block = "\n".join(entry)
    if AUTO_END in text:
        text = text.replace(AUTO_END, block + AUTO_END, 1)
    else:
        text += "\n" + block
    _write(path, text)
    print(f"STORY run {n} logged -> {path}")


# ----------------------------------------------------------------------------------- commands
def cmd_init(a):
    if os.path.exists(a.path) and not a.force:
        print(f"{a.path} exists (use --force to replace it)")
        return 1
    title = a.title or ("The " + os.path.splitext(os.path.basename(a.chip or "chip"))[0].replace("_", " ").title() + " Run")
    text = TEMPLATE.format(title=title, chip=a.chip or "?", when=datetime.datetime.now().strftime("%Y-%m-%d %H:%M"),
                           request=a.request.strip() if a.request else "(paste the user's request here)",
                           w=WRITE, auto_start=AUTO_START, auto_end=AUTO_END)
    _write(a.path, text)
    print(f"STORY created {a.path}\nNext: write sections 1 (Request) and 2 (Plan) in the AGI's voice, then run sfsim with --story {a.path}")
    return 0


def cmd_check(a):
    probs = problems(a.path, a.stage)
    if probs:
        print(f"STORY {a.stage}: NOT READY")
        for p in probs:
            print("  - " + p)
        return 1
    print(f"STORY {a.stage}: ready")
    return 0


def _sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        h.update(f.read())
    return h.hexdigest()[:16]


def cmd_finish(a):
    probs = problems(a.path, "finish")
    text = _read(a.path)
    last = re.findall(r"RESULT \*\*(PASS|FAIL)\*\*", text)
    if last and last[-1] != "PASS" and not a.allow_fail:
        probs.append("the last run FAILED: fix it, or pass --allow-fail and say so in the Final product")
    if probs:
        print("STORY finish: NOT READY")
        for p in probs:
            print("  - " + p)
        return 1
    facts = ["", "**Product facts (written by sfsim):**"]
    for p in a.product or []:
        if os.path.exists(p):
            facts.append(f"- `{p}` · {os.path.getsize(p)} bytes · sha256 {_sha(p)}")
        else:
            facts.append(f"- `{p}` · MISSING")
    if a.install:
        facts.append(f"- install path: `{a.install}`")
    facts.append(f"- runs logged: {len(re.findall(r'^### Run ', text, flags=re.M))} · last result: {last[-1] if last else 'n/a'}")
    facts.append(f"- closed: {datetime.datetime.now().strftime('%Y-%m-%d %H:%M')}")
    text = text.rstrip() + "\n" + "\n".join(facts) + "\n"
    _write(a.path, text)
    print(f"STORY finished -> {a.path}")
    if a.html:
        _write(a.html, to_html(text))
        print(f"STORY html -> {a.html}")
    return 0


def to_html(md):
    """Small, dependency-free Markdown subset -> standalone HTML (headings, quotes, lists, code, bold)."""
    out, in_list = [], False
    for raw in md.splitlines():
        line = re.sub(r"<!--.*?-->", "", raw)
        if raw.strip().startswith("<!--") and not raw.strip().endswith("-->"):
            continue
        esc = html.escape(line)
        esc = re.sub(r"`([^`]+)`", r"<code>\1</code>", esc)
        esc = re.sub(r"\*\*([^*]+)\*\*", r"<b>\1</b>", esc)
        if esc.startswith("- "):
            if not in_list:
                out.append("<ul>"); in_list = True
            out.append(f"<li>{esc[2:]}</li>"); continue
        if in_list:
            out.append("</ul>"); in_list = False
        if esc.startswith("### "): out.append(f"<h3>{esc[4:]}</h3>")
        elif esc.startswith("## "): out.append(f"<h2>{esc[3:]}</h2>")
        elif esc.startswith("# "): out.append(f"<h1>{esc[2:]}</h1>")
        elif esc.startswith("&gt; "): out.append(f"<blockquote>{esc[5:]}</blockquote>")
        elif esc.strip(): out.append(f"<p>{esc}</p>")
    if in_list:
        out.append("</ul>")
    css = ("body{max-width:68ch;margin:40px auto;padding:0 16px;font:18px/1.6 Georgia,serif;background:#f6f7f9;color:#1b2230}"
           "h1,h2,h3{font-family:system-ui,sans-serif}h3{font-size:15px;color:#3d6fd0;margin-top:28px}"
           "code{font:13px ui-monospace,monospace;background:#e8ecf2;padding:1px 4px}"
           "blockquote{color:#5a6578;margin:0;font-size:15px}"
           "@media (prefers-color-scheme:dark){body{background:#0d1220;color:#e3e8f2}code{background:#1d2740}h3{color:#7ea6ff}}")
    return f"<!doctype html><meta charset=utf-8><title>Writer's sim</title><style>{css}</style>\n" + "\n".join(out)


def add_parser(sp):
    p = sp.add_parser("story", help="writer's sim: the AGI-perspective story every run starts with")
    s2 = p.add_subparsers(dest="story_cmd", required=True)
    q = s2.add_parser("init"); q.add_argument("path"); q.add_argument("--chip"); q.add_argument("--request")
    q.add_argument("--title"); q.add_argument("--force", action="store_true"); q.set_defaults(fn=cmd_init)
    q = s2.add_parser("check"); q.add_argument("path"); q.add_argument("--stage", choices=["run", "finish"], default="run")
    q.set_defaults(fn=cmd_check)
    q = s2.add_parser("finish"); q.add_argument("path"); q.add_argument("--product", action="append")
    q.add_argument("--install"); q.add_argument("--html"); q.add_argument("--allow-fail", action="store_true")
    q.set_defaults(fn=cmd_finish)
