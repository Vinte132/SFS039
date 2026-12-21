# G-Man Ascendant v28.3: the Dynamic Think core runs the pacer

## What it does
`chips/gman_ascendant/gman_v28_3.txt` = v28.2 + the scheduler of "Dynamic Think v2.1 | Tidal Array" (plan, debit,
account), inline as `Z.CORE`. Each frame the core gives the pacer `Z.TE` a deadline and a number of steps; v28.1 and
v28.2 used one fixed share (`CFG.buildBudget`). Play and looks are unchanged. Built by
`scores/gman_ascendant/patch_v28_3.py` from `gman_v28_2.txt` + `te_core.txt` + `dt_core.txt` (every edit must match once).
All numbers are from sfsim, `cpu_profile` public. Nothing was run in game.

## dt_core (`chips/gman_ascendant/dt_core.txt`): the Tidal Array core as a module
| change from the Tidal Array | why |
|---|---|
| clock = `cpuUsed()`, not `timer.systime()` | every comparison is inside one frame; `cpuUsed()` is what StarfallEx limits, and sfsim does not advance `systime` inside a hook |
| settings come in as a table; bad settings fall back to the defaults | a bad `CFG.core` must not stop the chip |
| `K.load` (set by the chip) is the load | G-Man's governor already reads own and total average once a frame |
| `K.drive(TE, t, start, rate)` | plan, `TE.run`, account and debit for one frame, in one tested place |
`plan`, `debit` and `account` are the Tidal Array's lines. The pose lead (`K.lead`) is computed and not used by G-Man.

## te_core changes
- `TE.run(limit, units)`: stop at `cpuUsed() >= limit` or after `units` counted units. Returns counted units and their CPU time. `TE.tick(cap)` is `TE.run(cap * cpuMax())`.
- `TE.due()`: the jobs' own pace (units a tick) and their backlog.
- `job.slice = true` (Ronin mesh build, Meshy effects build): the job slices its own work with `TE.over()`. It is not
  counted in steps or in the cost per step (one slice is a whole budget and would make every other step look expensive).
- `job.min` still runs past both limits and on a hold.

## Settings (`CFG.core`)
`share 0.25` is v28.1's buildBudget. `maxSeconds 0.0015` is 25 % of the 6 ms spectator limit: a spectator gets what
v28.2 gave; the owner (15 ms limit) gets 1.5 ms a frame at most, was 3.75 ms. The other values are the Tidal Array's.
Not tuned by the optimizer.

## Results
Start-up, `join_build.json`, think-hook cost per frame, 2 runs each:
| | owner: frames over 3 ms | owner: over 4 ms | spectator: over 3 ms | average frame (owner) |
|---|---|---|---|---|
| v28.2 | 23, 26 | 20, 19 | 3, 3 | 1083, 1081 us |
| v28.3 | 6, 4 | 2, 2 | 3, 3 | 1169, 1053 us |
The frames left over 6 ms (2 per client) are gmBuild and the chip's load: single calls, not jobs.
Holograms after the join: 345, same as v28.2.

- `fight_public.json` (60 s, 3 players, one joins late), 2 runs: PASS, 0 errors, 0 subsystem faults, 390 holograms,
  state at 30 s equal to v28.2 on owner and spectators. Average think 630 to 720 us (v28.2: 538 to 691): inside the
  run-to-run spread. Core: 0 paused frames.
- `dt_core_test.json`: PASS. Idle: every unit runs, 0 holds. Load 0.90: hold, only the `min` job runs. Load 0.60:
  still held. Load 0.50: running, half the units. A job with too much work stops at the deadline (0 us over).
  A step that costs 2.5 budgets: each one is followed by a hold.
- `te_core_test.json`, `te_core_edge.json`: PASS (unchanged tests).
- Fuzz 90 s, seeds `fuzz_seed.json` + `fuzz_seed_prof.json`, rules `fuzz_rules.json`: 91 runs, 0 fails, 70.6 % of lines.
- The packed mesh data (`Z.EMBED`) is byte-identical to v28.2.

## Not tested
- The core under real load in the full chip (pause, debt, skips). They ran in `dt_core_test` only; in the fight the load stayed under 0.48.
- The Ronin mesh and Meshy effects builds finishing (sfsim reports the packed data as damaged, as for v28.0 to v28.2).
  With `maxSeconds` the owner's mesh build has 1.5 ms a frame, was 3.75 ms: it can take up to 2.5 times longer.
- Real frame cost. Particles, bone posing, mesh drawing and sound are no-ops in sfsim.
- sfsim needs its 2 MB file limit raised to load the chip (a local copy was used; the repo's simulator is unchanged).

## Not changed
The dust painters in the render hooks keep their own fixed budgets (0.5 and 0.6 ms). The load governor (shedding steps) is unchanged.

## In game
1. Place the chip: the effects, the beams and the Ronin appear as before. Time how long the Ronin takes against v28.2.
2. `!gman auto rival`, then `!gman prof`: the summary's `core` line shows holds, late and paused frames.
3. Run a heavy chip of yours beside it: the builds slow down, the chip does not stop on CPU.
