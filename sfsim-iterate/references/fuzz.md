# Random action test (`sfsim fuzz`): find the action orders nobody scripted

It plays the user's own chip in the offline simulator with random clicks, keys and chat commands, to find mistakes such as
Lua errors or too much CPU. The command is called `fuzz` because that is the usual name for this kind of test.

Hand-written scenarios test the paths the author thought of. `fuzz` takes one or more seed scenarios, keeps their
setup (players, entities, world, cfg, models, resolution, cpu_profile, data files) and varies only their **events**
(and `duration`, up to 2x the seed), guided by which chip lines each run reaches. Runs go through the same worker
pool as `opt`. Every new failure is minimized and written as a normal scenario you can `run` as a regression test.

```bash
python3 $SF/sfsim.py fuzz chip.txt -s scen_a.json [-s scen_b.json ...] [--time 60 | --budget RUNS] [-j J] [--seed N]
        [--out DIR] [--rules rules.json] [--no-coverage] [--max-events 60] [--keep-going] [--story story.md]
```
| Flag | Default | Meaning |
|---|---|---|
| `--time` / `--budget` | 60 s | Wall time of the whole session, or number of test runs (minimization runs not counted). |
| `-j` | CPU count | Workers. |
| `--seed` | random, printed | Random seed. Same seed + same seeds + same chip + `-j 1` = same child sequence. |
| `--out` | `fuzz_out/` next to the chip | Fail files and `fuzz_report.json`. |
| `--rules` | none | `{"asserts": [...]}` checked at the end of every run (see below). |
| `--no-coverage` | off | Blind mode: random changes to the seeds only, no corpus. Coverage is still measured, for comparison. |
| `--max-events` | 60 | Events per child. |
| `--keep-going` | off | Keep testing after the first unique fail. Without it, the test stops once the first fail is minimized. |

Exit code: 0 no fails, 1 fails found, 2 tool error. Like `run`, it needs the writer's-sim story (`--story`, or `--no-story` for automation).

## What gets varied

The event vocabulary is built from:
- **the seeds**: every event shape in them. A `cursor` followed by `MOUSE1` within 0.25 s is one **click** unit (kept together).
- **the chip source** (all included files): chat commands (string literals starting with `/` or `!`, plus words compared
  with `==`/`~=` and the words of the seeds' chat lines), `KEY.<NAME>`, `MOUSE.<NAME>`, `IN_KEY.<NAME>`, and the
  top-level number/boolean keys of `local CFG = {...}`.
- **generic events**: click (HUD coords inside `resolution`, 70% near a seed coord, +-20 px gauss) or screen `press`,
  key press with `dur`, `wheel`, `mouse`, `chat`, `use`, `hud` on/off, `move`, `leave` (non-owner only), `remove` (always last).

Changes per run (1-6 stacked): insert, delete, duplicate, swap times, re-time, change argument (coords jitter, other
key, other chat command/word/number), splice (tail of another corpus entry), repeat a unit 2-8 times fast, duration
change, CFG change (number x0.5-1.5, boolean flipped). CFG keys the seed sets itself are never changed (the author set
them on purpose, e.g. `wallCleanOnRemove = false`).

## Coverage

A child that reaches a chip line no earlier run reached joins the corpus. Parents are picked with weight
`sum(1/hits of each of its lines) / (1 + events/30)`: entries that reach rare lines with short event lists breed more.

The engine side is a run/scenario flag: `"coverage": true` (or env `SFSIM_COVERAGE=1`). It is off by default, so `run`,
`opt` and `bench` are unchanged. Every line that starts a statement gets a probe `__sfcov[n]=true;` on the same line
(line numbers and error messages stay exact; each probe is proven by compiling). A file that can't take probes falls
back to a Lua line hook (`debug.sethook`, ~6x slower; `SFSIM_COVERAGE_MODE=hook` forces it). Coverage % = probed
lines reached / probed lines in all included files (`end`/`else` lines and continuation lines have no probe).

## What counts as a fail (any of these)

| Kind | Condition |
|---|---|
| `error` | Lua error in the server or any client, except the errors the unmodified seed already produces. |
| `net` | Same, when the message is a net error (size limit, wrong write type...). |
| `cpu` | `CPU usage exceeded`, or peak > 100% of quota for the scenario's `cpu_profile`. |
| `hang` | Wall time > 20x the seed's (scaled by duration, at least 3 s): the worker is stopped. |
| `growth` | Chip-made holograms or entities before the final `removed` hooks > (max over all seeds) x 3 + 20. |
| `rule` | A `--rules` assert is false (an assert that errors only counts when the run had no Lua error). |

A scripted `lua` step that runs before its setup exists (events get shuffled) is counted under `info`, not as a fail.
An error inside chip code always counts, also when a scripted step set it off.
New warnings are listed under `info`, never as fails. Not checked: cursor/controls still locked after `remove`.
StarfallEx's input library releases both in its `deinitialize` hook (`libs_sh/input.lua`), so that can't fail in game.

Rules file, for chip-specific invariants (normal assert syntax, see `scenario.md` probe environment):
```json
{"asserts": ["#CL.UMX.Det <= 4", "L.state ~= 'broken'"]}
```

## Fails

Signature = kind + message with numbers/addresses stripped + chip `file:line`. The first hit of a signature is:
1. re-run twice without coverage. Fewer than 2 repeats: marked **flaky**, written unminimized.
2. minimized: ddmin over event units (all subsets of one granularity run in parallel), then the shortest duration
   that still fails, then CFG changes dropped; the result is confirmed twice again.
3. written to `DIR/fuzz_<hash>.json`: the seed's setup + the minimal events, an `expect` that is the passing
   condition (`max_errors` = the seed's own error count; `max_cpu_pct: 100`; growth/rule asserts), and `fuzz_info`
   (kind, message, where, fuzz seed, child index, seed scenario, flaky).

Later hits only count up. The live line (every 5 s) shows runs, runs/s, corpus size, lines covered / total, unique fails.
`fuzz_report.json` holds the same plus coverage % per seed, seed-only vs final coverage, and the 20 longest uncovered
line ranges: the code no scenario reaches.

## Turning a fail into a score

```bash
python3 $SF/sfsim.py run chip.txt -s fuzz_out/fuzz_1a2b3c4d.json   # FAILS now (reproduces the bug)
# fix the chip
python3 $SF/sfsim.py run chip.txt -s fuzz_out/fuzz_1a2b3c4d.json   # PASSES: copy it next to the other scores
```
A `hang` fail file passes once the run finishes inside `--timeout` (see its `fuzz_info.note`).

## Tips

- Seeds should open the UI / reach the states you care about; the test explores around them. Short seeds = more runs/s.
- Give each seed the cfg switches it needs (cleanup-on-remove off, etc.); the test won't touch them.
- `--no-coverage` with the same `--time` is the baseline: guided should reach more lines.
- Not supported: net messages that other players send by hand (sfsim has no scenario event for it).
