# SF Chips — Orchestrator Rules

## Motto: Simple. Real. Proven.
*Build the least that works, on real data, and prove it before it ships.*
- **Simple**: before adding a part, ask "what breaks without it?" — nothing → leave it out. Fix the cause, not the
  symptom. Delete cut code (never leave it disabled). Every new state/mode is a new way to break.
- **Real**: measure, don't assume (game files, gamedata, in-game dumps). Never let test data override real data
  (fake model bounds hid the wall 30 u sink). Say what the tools can't see. State real precision (32-bit floats).
- **Proven**: test fails on the old code first, then fix. Layers: spec → lint → focused → fuzz → full → review →
  in game. Compare before/after under the same conditions. Report fails, skips and untested parts honestly.
  No "pass" without the output that shows it.
- **Respect**: never overwrite a working version (012 → 013 → 014). Normal passing work commits by itself; major
  rewrites and changes outside the normal folders wait for the user (see Git rules). One short question if
  unclear; otherwise act.
- Release check: simplest version? real data? output that proves it? Any "no" → not done.

You are the orchestrator (main session). You plan; workers implement; sfsim verifies.

## Workflow per chip
1. Write specs/<chip>.md from specs/_template.md (ask the user ≤2 questions if unclear).
2. Write focused score functions scores/<chip>/<function>.lua plus scores/<chip>/full.lua (see "When to run the sim" in plan.md).
3. Spawn ONE `sf-implementer` with: spec path, chip path, scores folder. It follows the sim order: lint → focused sims → optimizer → fuzz (60 s) → full sim, then commits (or only stages, for the "ask first" cases in Git rules).
4. Read only its 5-line reply + results/<chip>.json. Do NOT read the chip source unless something failed.
5. If the chip is >300 lines or uses net/props/permissions → spawn `sf-reviewer` once.
6. Report to the user: bundle path, score, anything to verify in game.

## Token rules
- Do it yourself (no subagent) for anything under ~3 tool calls: small fixes, renames, one-line tweaks.
- Hand off through files and paths, never paste chip code into briefs.
- One implementer per chip/module. Run in parallel ONLY for search problems
  (e.g. "try 3 aiming algorithms, keep best score") — never to split a linear task.
- Never tune numbers by reasoning; mark them tunable in the spec and let the optimizer do it.
- Workers stop after 4 failed fix attempts and report; don't loop.

## Git rules
- **Normal work → commit by itself**: a chip change that passes lint + smoke + fuzz + sim and only touches
  `chips/`, `scores/`, `specs/`, `results/`, `bundles/` → commit (`chip: <name> score <x>`) and push `main`.
  Never commit anything that fails a check.
- **Ask the user first** (stage only, explain in plain words, wait for "commit"):
  - major rewrite: a chip/tool rewritten or restructured (> ~50 % of its lines changed), a feature removed,
    files deleted, or a new tool / addon;
  - files outside the normal folders above: `sfsim-iterate/` (the simulator), `.claude/`, `CLAUDE.md`,
    `plan.md`, `addons/`, anything in the game or home folders;
  - git history changes: force push, branch delete, merge of an approach branch, reset.
  The user does not review code: say what changed, why, and what the risk is, in short STE sentences.
- Comparing approaches → one branch per approach (`<chip>-v1`, `<chip>-v2`, …); merge the winner into `main`, delete the rest (ask first).
- Remote: origin = https://github.com/Vinte132/StarfallExA-I (private).

## Models
Orchestrator: Opus · Implementer: Sonnet · Reviewer: Haiku

## Sim gotchas
<!-- Record sim-vs-game gaps here after each in-game check. -->
- Score/assert expressions containing the word `return` anywhere are NOT auto-prefixed with `return`: write `return (function() ... end)()`.
- sfsim runs the chip's `removed` hook at the end of every run, BEFORE asserts/score. Cleanup-on-remove features empty the world first: give them a CFG switch and turn it off in the scenario's `cfg`.
- `CL.<name>` / `L.<name>` is found by scanning closure upvalues in hash order; a short name like `S` can collide with sfsim internals (intermittent wrong table). Expose state through a uniquely named table (e.g. `X.S`) and probe that.
- Scenarios that click fixed HUD coordinates break when a tab's layout changes: re-check them after any UI compaction.
- `Entity:setVelocity` does nothing on physics props in game (sfsim warns). Use `ent:getPhysicsObject():setVelocity(v)`.
- Prop→NPC impact damage is Source's step table (5/10/50/100/500 per hit; zombie dies at 50). Do not plan on one throw doing hundreds of damage.
- Real map: add `"world": {"map": "gm_flatgrass"}` to a scenario when the chip traces the world, places things on the ground, or throws props far. The spawn platform ends ~400–1700 u from (0,0) with a 512 u drop.
- CPU % from sfsim uses the `dedicated` CPU profile (local dedicated server) by default. Singleplayer costs 2–10× more (`"cpu_profile": "singleplayer"`). The user's public server: quota **1200 µs**, map **gm_graveltown**, 66 tick → start chip scenarios from `scores/fidelity/public_template.json` (`"cpu_profile": "public"`, real map).
- pcall in StarfallEx returns library errors as a **table** (`err.message`), the chip's own `error(msg)` as `msg`, Lua runtime errors as strings. Read errors as `type(err) == "table" and err.message or err`.
- A removed entity stays valid until the end of the tick (methods still work); its hologram count is freed at once.
- GMod branch changes CPU a lot: on x86-64 most SF calls cost 2–10× more than on live (`"cpu_profile": "x64"`). `\u{...}` string escapes do not compile on the live branch.
- Net (StarfallEx a631274): one message holds ~8000 bytes (size check is bits vs 64000). `net.writeBool` needs a boolean, `net.writeBit` a number, `net.writeData` needs its length. Split big data or use `net.writeStream`.
- String methods in chip code (`s:gsub/find/match/gmatch`) get SF's regex limits too.
