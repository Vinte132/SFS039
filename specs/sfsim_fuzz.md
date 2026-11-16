# Tool: sfsim fuzz — coverage-guided scenario fuzzer for StarfallEx chips

Upgrade to sfsim (not a chip). Work in the **master copy** `~/Downloads/sfsim-iterate/sfsim-iterate/`, then copy the
changed files to the active synced skill (`~/.claude/skills/synced/*/sfsim-iterate/`) so both stay identical
(see memory note: synced dir can be wiped by a skill sync; master is the source of truth).

## Why
Hand-written scenarios test the paths the author thought of. The bugs that slip through are rare action orders:
detach → collapse → dock during a fly-in, undo while pieces are in the air, chip removed mid-action, a player
leaving at the wrong tick. sfsim already runs a chip in ~5–90 ms and has a parallel worker pool (`opt`).
A fuzzer that mutates scenario **events** (not bytes), guided by **chip line coverage**, finds those orders.
Ideas taken from `fuzzer-master.zip` (AFL-style binary fuzzer; not usable directly — it mutates bytes and measures
native branch coverage): coverage feedback, delta-debugging minimization (`tmin`), crash clustering.

## Command
```
sfsim.py fuzz CHIP -s seed.json [-s seed2.json ...] [--time SECS | --budget RUNS] [-j J] [--seed N]
                   [--out DIR] [--rules rules.json] [--no-coverage] [--max-events N] [--keep-going]
```
Defaults: `--time 60`, `-j` = opt's default, `--seed` random but printed, `--out fuzz_out/` next to the chip,
`--max-events 60`.

## Seeds and the event vocabulary
- Each seed scenario gives the fixed setup (players, entities, world, cfg, models, resolution, cpu_profile, data
  files). Only `events` (and `duration`, within 2× the seed) are mutated.
- Vocabulary = event shapes found in the seeds **plus** a dictionary scanned from the chip source:
  chat commands (string literals starting with `/` or `!`, with their following words from string.find/split
  patterns where obvious), `KEY.<NAME>` and `MOUSE.<NAME>` used by the chip, `CFG` keys (for `--set` style cfg
  variations within the seed's own value ± range, booleans flipped). Plus generic events from
  `references/scenario.md`: cursor + MOUSE1 click pairs (HUD coords inside the resolution; bias toward coords used
  in the seeds ± 40 px), key press with dur, wheel, mouse, chat, use, hud on/off, move, leave (non-owner only),
  remove (only as the last event).
- Click = always the pair `cursor` then `MOUSE1` 0.05 s later (treat as one unit when mutating).

## Mutations (per child)
insert, delete, duplicate, swap, re-time (shift t, keep order constraints), change argument (coords ± jitter,
other key, other chat command / number), splice (tail of another corpus entry), repeat a unit N times fast.
Event times stay inside `duration`; at most `--max-events`.

## Coverage guidance
- Engine option (env or run flag) that records the set of chip source lines executed, for **chip code only**
  (all realms, all included files), via a Lua line hook. Off by default for `run` / `opt` (no speed loss there).
- Corpus = seeds + every child that hit at least one new line (or a new line-hit-count bucket 1/2-3/4-7/8+ is
  optional). Pick parents weighted toward entries with rare lines and short event lists.
- `--no-coverage` = blind mode (pure random mutation), for comparison.

## Oracles (a run "fails" when any holds)
1. Lua error (server or any client), excluding errors that the unmodified seed already produces.
2. CPU over quota (peak > 100 % for the scenario's cpu_profile) — sfsim's existing quota check.
3. Net message over the size limit / bad net write (sfsim's existing errors).
4. Run hang: wall time > 20× the seed's wall time → kill the worker, record as "hang".
5. Growth: holograms or chip-owned entities at the end > max(seed values) × 3 + 20 (leak in a loop).
6. After a `remove` event: cursor still enabled or controls still locked on the owner client (if sfsim exposes it;
   skip with a note if not).
7. `--rules rules.json`: `{"asserts": [...]}` in the normal assert syntax, evaluated at the end of every run
   (chip-specific invariants, e.g. `#CL.UMX.Det <= 4`).
New warnings are reported as info, not fails.

## Fail handling
- **Signature** = oracle kind + error message with numbers/addresses/ids stripped + chip file:line.
- First hit of a signature → **minimize** (ddmin over event units, then shorten duration, then drop cfg changes)
  while the same signature still reproduces (re-run 2× to rule out flakes; mark "flaky" if it does not repeat).
- Write `DIR/fuzz_<short-sig-hash>.json`: a normal sfsim scenario (seed setup + minimal events) whose `expect`
  is the passing condition (`max_errors: 0` etc.), so it FAILS now and PASSES once fixed → drop-in regression score.
- Later hits of a known signature only count up.

## Output
Live line every 5 s: runs, runs/s, corpus size, chip lines covered / total chip lines, unique fails.
End summary: per signature — kind, count, message, chip line, minimized event count, file path, flaky flag.
`DIR/fuzz_report.json` with the same data + coverage % per seed + uncovered line ranges (top 20 longest), so the
author sees what no scenario reaches.
Exit code 0 = no fails, 1 = fails found, 2 = tool error.

## Determinism
Same `--seed` + same seeds + same chip + `-j 1` → same child sequence. Each fail file records the fuzz seed and
child index.

## Docs
- `references/scenario.md` or a new `references/fuzz.md`: usage, oracles, rules file, how to turn a fail into a score.
- `SKILL.md`: one short paragraph + the command in the usage list. `sfsim.py --help` lists `fuzz`.
- `sfsim.py selftest` still passes; add a small fuzz self-test (an example chip with a planted bug that needs a
  2-step action order, e.g. chat "/arm" then key E within 1 s → error; fuzz must find and minimize it to ≤ 3 events
  within 30 s at `--seed 1`).

## Acceptance
1. Selftest (incl. the planted-bug test) passes, in master and synced copies; the two copies are identical.
2. `run` and `opt` speed unchanged when fuzz is not used (bench before/after, ±10 %).
3. On `chips/ultmenu/Ult_menu01.txt` with seeds `chips/ultmenu/scen_tabs.json` + `scores/ultmenu/tabs_detach.json`
   + `scores/ultmenu/wall_fly.json`, `--time 180`: report runs/s, coverage % (seed-only vs after fuzz), and every
   unique fail with its minimized file. **Do not fix the chip** — report findings only.
4. Coverage-guided finds more covered lines than `--no-coverage` with the same time budget on ultmenu (report both).

## Out of scope
Byte-level fuzzing, the external fuzzer-master package, net messages forged from other players (unless sfsim
already supports sending net from a non-owner client in a scenario — then add it as an event and say so),
fixing chips.
