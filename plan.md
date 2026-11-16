# Plan: Low-Token Multi-Agent Setup for StarfallEx (SF) Chip Development

> **For Claude (desktop):** The user wrote this plan to be carried out on their machine. Work through the phases in order. Ask the user where their SF project folder is (or create `~/sf-chips/`). Don't spawn subagents while setting this up; do the setup yourself.

## Goal
Get roughly 10x faster SF chip iteration by having **agents write code** and the **headless simulator (sfsim) + optimizer test and tune it**, with token use kept low.

Core principle: the LLM never checks behavior by "looking". The sim does that in ~5 ms per run at zero token cost.

---

## Phase 0 — GitHub repo

Why: backup, rollback, branches for comparing approaches, and **cloud Claude sessions can work on chips while the user is in GMod** (they push; the user pulls and pastes the bundle in game).

- [ ] User creates a **private** GitHub repo named `sf-chips` (or ask them for the name).
- [ ] In the project folder: `git init`, add a `.gitignore` (ignore `results/*.json` scratch output if it gets noisy; keep `bundles/`), first commit, add remote, push to `main`.
- [x] Git rules for all agents (live version: `CLAUDE.md` → "Git rules"):
  - Normal chip work that passes lint + smoke + fuzz + sim and only touches `chips/ scores/ specs/ results/ bundles/` → commit (`chip: <name> score <x>`) and push `main` by itself.
  - Ask the user first (stage only, explain in plain words): major rewrites (> ~50 % of lines, feature removed, files deleted, new tool/addon), files outside those folders (`sfsim-iterate/`, `.claude/`, `CLAUDE.md`, `plan.md`, `addons/`, game/home folders), git history changes (force push, branch delete, merge, reset).
  - Never commit anything that fails a check.
  - Comparing approaches → one branch per approach (`<chip>-v1`, `<chip>-v2`, …); merge the winner into `main`, delete the rest (ask first).
- [ ] Optional, later: a GitHub Actions workflow that runs lint + smoke tests on push (catches errors at no token cost). Only set this up if the sim toolchain can run headless on Linux CI; check first.

---

## Phase 1 — Project layout

Create this structure in the SF project root:

```
sf-chips/
├── CLAUDE.md                  # project rules (Phase 3)
├── .claude/
│   └── agents/
│       ├── sf-implementer.md  # Sonnet: writes + lints + sims one chip
│       └── sf-reviewer.md     # Haiku: optional final diff review
├── specs/                     # one spec per chip (written by orchestrator)
│   └── _template.md
├── chips/                     # chip source (.lua), one folder per chip
├── scores/                    # sim score functions: scores/<chip>/<function>.lua + full.lua
├── results/                   # JSON output from lint/smoke/sim runs
└── bundles/                   # all-in-one bundled chips ready to paste in game
```

Checklist:
- [ ] Create folders
- [ ] Confirm the `starfallex-chips` and `sfsim-iterate` skills are available in the desktop session
- [ ] Do a test run of sfsim on a trivial chip (e.g. a hologram that spins) to confirm the toolchain works

---

## Phase 2 — Agent definitions

### `.claude/agents/sf-implementer.md`
Live file: `.claude/agents/sf-implementer.md` (the copy that used to be here drifted; the live file is the only source).
Summary: model sonnet · steps = load skills → write chip → lint + smoke (max 4 fixes) → focused sims + optimizer →
fuzz 60 s (fix fails, save minimized `fuzz_*.json` as scores) → full sim → bundle → commit normal work, or stage and
reply "ASK FIRST: <reason>" for major rewrites / out-of-folder files. Reply ≤ 5 lines incl. fuzz coverage % / fails.

### `.claude/agents/sf-reviewer.md`
```markdown
---
name: sf-reviewer
description: Fresh-eyes review of a finished SF chip. Use only for big or risky chips.
model: haiku
tools: Read, Skill
---
Load `starfallex-chips`. Read the chip at the given path (not the conversation history).
Check only for: client/server realm mixups, net message mismatches (send vs receive names and types),
quota/CPU traps (unbounded loops in think/render hooks), missing permission checks, hologram/prop leaks.
Reply as a list of ≤8 issues: `line N — problem — fix`. If none, reply "clean".
```

---

## Phase 3 — `CLAUDE.md` (project rules for the orchestrator)

Live file: `CLAUDE.md` (the copy that used to be here drifted; the live file is the only source).
Summary: Motto **Simple. Real. Proven.** · workflow per chip (spec → scores → one implementer → read its reply →
reviewer for big/risky chips → report) · sim order lint → focused → optimizer → fuzz (60 s) → full · token rules ·
git rules (auto-commit normal work, ask first for major rewrites / out-of-folder changes) · models · sim gotchas.

---

## Phase 4 — Spec template (`specs/_template.md`)

```markdown
# Chip: <name>

## What it does
<1–3 sentences>

## Realm
client / server / shared

## Inputs / outputs
- Wire inputs/outputs, net messages (name → payload types), user commands

## Tunable CFG values (optimizer will search these)
| name | min | max | default |
|------|-----|-----|---------|
| hudX | 0 | 1920 | 20 |

## Pass criteria (becomes the score function)
- e.g. "turret error < 2° by t=3s", "HUD fully on-screen at 1280–3840 width", "no CPU quota warnings"

## Out of scope
- <things the implementer should NOT add>
```

---

## Phase 5 — Score function guidelines (`scores/<chip>.lua`)

- Return one number (higher = better) plus hard-fail conditions (errors, quota hits → score = -inf).
- Measure **behavior**, not code: positions, angles, timings, on-screen bounds, net messages received.
- Keep sim runs short (≤5 s simulated) so the optimizer can do thousands of iterations.
- Follow `sfsim-iterate` for the exact score API; don't invent one.

---

## Phase 5b — When to run the sim

The sim is deterministic: same chip + same values + same test = same result. Re-running is pointless; only **different inputs** produce new information. Prefer small, focused sims per function over one big sim.

Order per chip:
1. **Lint + API errors** → fix first. No sim yet (it would just crash).
2. **Each function passes lint + smoke** → run a **focused sim for that function** with its own small score (e.g. "aim error < 2°", "HUD on-screen", "net payload arrives intact").
3. **Function has tunable numbers** → run the **optimizer** on that function.
4. **Small edits to plain logic** → don't sim after every edit; sim once the change is done.
5. **Rare action orders** → `sfsim.py fuzz` for 60 s on 2–3 focused scenarios; each fail is minimized into a `fuzz_*.json` regression score.
6. **All functions combined** → one **full-chip sim** to catch parts that conflict (e.g. HUD lagging while turret aims).
7. **Before pasting into GMod** → final full run, commit (or ask first, see Git rules), then the user does one in-game check.

Score functions go in `scores/<chip>/<function>.lua` (focused) and `scores/<chip>/full.lua` (whole chip).

---

## Phase 5c — Parallel runs

Who starts the sims matters more than how many run.

| Situation | Do this | Token cost |
|---|---|---|
| Same chip, same test | **1 sim.** Never duplicate. | — |
| Same chip, different scenarios (resolutions, target speeds, ping) | **1 helper starts several sims at once**, one per scenario | ≈ 1 helper |
| Big tuning job (many tunables, taking minutes) | 1 helper splits the value ranges / random seeds across sims | ≈ 1 helper |
| Different approaches (e.g. 3 aiming algorithms) | **Several helpers in parallel**, one branch each; keep the best score | ≈ N helpers |

- Never run more sims at once than the PC has CPU cores.
- Never spawn extra Claudes just to run sims; sims are commands, not agents.

---

## Phase 6 — Pilot run

- [ ] Pick one real chip the user wants (ask them), ideally one with tunable numbers (HUD layout, turret, hologram rig).
- [ ] Run the full loop: spec → score → implementer → (reviewer) → bundle.
- [ ] User pastes `bundles/<chip>.lua` into GMod and confirms behavior.
- [ ] Record the gap between sim and game behavior in `CLAUDE.md` under "## Sim gotchas" so future specs and scores account for it.

---

## Success criteria
- A typical chip goes from request to an in-game-ready bundle without the user doing any test-tweak-reload cycles in GMod.
- Orchestrator context stays small: it only ever reads specs, 5-line replies, and results JSON.
- Number tuning is done 100% by the optimizer.

## Explicitly NOT doing
- No agent-per-function or agent-per-file swarms.
- No LLM "visual" checks of HUDs; sim bounds checks instead.
- No pasting docs into prompts; the skills cover the API.
