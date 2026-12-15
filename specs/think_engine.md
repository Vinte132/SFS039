# think_engine: paced think-hook work library

## What it does
Runs chip work in one `think` hook. Each job is spread evenly over a pass of `ticks` ticks, and each tick stops at a hard
CPU cap (`budget x cpuMax()`). Built from the winner of the think_research engine round (EB), plus only the parts that
showed a measured gain. All numbers are from sfsim (`cpu_profile` public = quota 1200 us, gm_graveltown, 66 tick; and
x64 = quota 5000 us). Nothing here was run in game.

## Realm
Library has no realm directive (works where it is included). The demo is `--@server`.

## API (`chips/think_research/think_engine.txt`, 156 lines)
```lua
--@include think_research/think_engine.txt
local TE = require("think_research/think_engine.txt")
TE.config({ budget = 0.65, check = 256, holo_max = 2 })   -- optional; these are the tuned defaults
TE.add(name, { n = N, ticks = K, range = function(lo, hi) ... end })  -- fastest: inline the loop over lo..hi
TE.add(name, { n = N, ticks = K, item = function(i) ... end })        -- one call per unit
TE.add(name, { n = RATE, ticks = K, iter = function() ... end })      -- one call per unit; return false = done
-- n >= 0 (0 = idle job). optional job fields: pass = function(job) end (after each pass),
-- once = true (removed after one pass, before pass() runs, so pass() may add it again),
-- check = units between cpuUsed() checks for this job (default cfg.check; heavy units need a small value)
TE.remove(name)                       -- inside item/iter: stops after the current unit; inside range: after the
                                      -- current range call. Same name in TE.add replaces the old job; the same
                                      -- table may be added again after removal.
local slot = TE.holo(holoEntity)      -- register for the setPos queue
TE.setPos(slot, x, y, z)              -- queued; sent after the jobs, at most holo_max per tick, unchanged skipped
-- read-only: job.done (units this pass), job.units, job.passes; TE.stats.ticks
```
- `range` may end its job by returning `true` (all of lo..hi done) or the last unit done.
- Rules for job code: no allocation per unit (no `Vector()` or `{}` in the loop), per-unit state in flat number arrays
  (`px[i], py[i], ...`), not a Vector or table per unit.
- A job error is not caught: it stops the whole chip, all jobs (measured, `think_engine_err.txt`). Use pcall
  inside the job if one job may fail.
- Jobs run in add order. Each job keeps its own pace; the cap is shared, so an early job whose share alone exceeds the
  cap starves the later ones (see Limits).

## Design and why each part is there
| part | what | measured reason (sim) |
|---|---|---|
| one think hook for all jobs | the engine iterates its job list in one hook | each extra `hook.add` callback 2.5 us/tick public (7.5 x64); each extra function inside one dispatcher 0.24 (0.68). `results/think_research_floor_hooks.json` |
| even pace to a K-tick deadline | tick t of a pass may run up to `ceil(n*t/K) - done` units; a missed share carries over | V1 (all N every tick) is dead in 5/5 runs at N=1000 public gc out in this matrix (3/5 in the verification rerun, `results/think_research_runs_TE_verify.json`; V1 is at the quota edge at N=1000). EC design 1 (no per-tick pace) tick sd 93 vs 29 us, max 789 vs 412 (`results/think_research_summary_EC_d1.json`) |
| hard per-tick cap | stop when `cpuUsed() >= budget*cpuMax()`; a pass that does not fit runs late | V3 (pace, no cap) dies in 2/5 runs at N=4000 public gc out, max 1741 [7034] us; think_engine 0/5, max 492 [533]. This matrix |
| `check` = 256 units between cpuUsed() calls | one `cpuUsed()` per chunk | cpuUsed() costs 1.56 us per call public (4.78 x64), `results/think_research_floor_micro.json`. EB sweep CHECK 16/64/256: score sums 160-170 for all three, no clear winner (`results/think_research_tune_EB_n4000.json`); TE confirm: 256 and 1024 tie (606.1 vs 599.9). 256 is a choice within noise, not a measured optimum |
| budget 0.65 | cap = 0.65 x quota | TE confirm sum 606.1 vs 0.55: 593.0, 0.75: 567.5 (`results/think_research_tune_TE_confirm.json`); 12000 items/10 ticks public: peak avg 63 %, 0 dead |
| flat arrays in job code (rule, shown in the demo) | per-unit state in number arrays | cost per unit stays flat with N: think_engine 0.77/0.69/0.66 us/unit at N=1000/2000/4000 public, V9_check (Vector+table) 1.54/1.90/1.95. These think_engine numbers include the setPos queue (fewer setPos calls). Flat arrays alone (`think_engine_demo_direct.txt`, same setPos traffic as V9_check): 0.83/0.77/0.77 us/unit at N=1000/3000/4000 public vs V9_check 1.49/2.39/1.99 (verification rerun). Cause of the growth: per-unit tables spread over memory (`results/think_research_pern.json`) |
| setPos queue (`TE.holo`/`TE.setPos`) | dedupe per holo, at most holo_max sends per tick, skip unchanged | think_engine_demo vs think_engine_demo_direct (direct setPos every 16 units), interleaved, 5 repeats, gc out: N=4000 avg public 256 vs 310 us, x64 821 vs 1170; N=1000 public 77 vs 83 (`results/think_research_runs_TE_verify.json`). The gain comes from sending fewer positions: at N=4000 the direct version sends 25 setPos/tick, the queue 2, so each holo shows a position up to 6 ticks old. (The earlier citation, EB confirm A vs C, changed READ_CACHE too and is confounded.) holo_max 2 vs 4 vs 12: TE sweeps, near noise, 2 ranked first |
| `isValid()` before setPos | a removed holo is skipped | test chip without it: "Object no longer valid" error kills the chip |
| config asserts | `0 < budget < 1`, `check >= 1` | check 0 would loop forever (chunk never advances); from the code, not measured |
| per-job `check` | `job.check` overrides cfg.check for one job | two jobs, cheap (0.66 us/unit) + heavy (~30 us/unit, share 60 units/tick): with the global check 256 the heavy share runs in one chunk, avg tick 2132 us public, dead 12/12 runs (public+x64, gc out+in). Heavy job check 4: 0/12 dead, avg 830 us public (cap 780), max 1024; check 1: avg 798, max 925 (`results/think_research_TE_demo2.json`) |
| job lifecycle by identity | remove by table, not by name; re-add of the same table; once removes before pass() | `think_engine_edge.txt` fails on the old engine: once-job chain re-added in pass() ran 1 time (expected 131), same table re-added after remove ran 0 times, same table added twice ran 0 times, item job removing itself at unit 3 ran 100 units and still got pass(), n = 0 was refused. All pass after the fix |

Cut (no measured gain): EB's per-tick getPos cache (READ_CACHE, within noise in `results/think_research_tune_EB_n4000.json`);
EA's EWMA cost predictor and SEGS (ALPHA 0.15/0.4/1.0 equal; more single-tick outliers: 2731, 10689, 19428 us);
EC's SMOOTH, BANK, SLACK (no effect above noise, `results/think_research_tune_EC_s2_confirm.json`) and its
priority/EDF order (never exercised).

## Verdict per design (inputs: results/think_research_EA.json, _EB.json, summary_EC_final.json)
- **EB (data oriented): winner.** Only design that changed the cost per unit. N=4000: avg 2.9-3.4x lower than
  V9_check, margin 78-83 % vs 34-62 %, 100 % of target throughput in all 60 runs, 0 dead.
- **EA (predictive pacer):** equal to V9_check at N<=2000; at N=4000 avg 0.73-0.86x V9_check but worse worst ticks.
  The predictor (EWMA) showed no gain. Not taken.
- **EC (multi-job scheduler):** equal to V9_check within noise. Its smoothing/bank/slack had no effect. Only the job
  list idea is kept, without priorities.
- **think_engine vs EB (this matrix):** avg 0.90-1.12x EB's in every cell. At N>=1000 it is equal within noise
  (N=4000 public gc out: 264 vs 258 us, max 492 vs 449). At N=250 it is 5-12 % higher (+1.4 to +13 us): the
  engine's fixed per-tick cost (job loop, list compaction). The API costs nothing measurable at N>=1000.

## Tuning
- Fresh-process interleaved sweeps (`scores/think_research/ea_sweep.py`, repeat loop outermost), public + x64,
  gc_in_cpu=true, 3 repeats: BUDGET {0.55,0.65,0.75} x CHECK {64,256,1024} x HOLO_MAX {2,4,12} at N=12000 (cap binds)
  and N=4000. Files `results/think_research_tune_TE_n12000.json`, `_TE_n4000.json`. Top scores flat (123-131 and
  168-171).
- Confirm (`scores/think_research/eb_confirm.py --variant think_engine_demo`), 5 interleaved repeats, N 4000 + 12000,
  public + x64, gc out + in: A 0.65/256/2 = 606.1, D 0.65/1024/2 = 599.9, B 0.55/256/4 = 593.0, C 0.75/256/4 = 567.5.
  Chosen A. The spread is near the run-to-run noise.

## Results: full comparison
`run_matrix.py --interleave --jobs 1`, 5 repeats, 400 runs, 0 harness failures. Median of 5, worst in brackets.
CPU in us. margin = 100 - peak 100-tick average (% quota). us/unit = avg tick CPU / units per tick.
Targets: N x 6.667 units/s (V1: N x 66.67, a full pass every tick: a burst reference, not equal throughput).
V1 units/s over 100 % come from runs killed early (short window). think_engine = `think_engine_demo.txt` (0.65/256/2);
EB = `EB_engine.txt` with its own knobs (0.75/256/4, READ_CACHE 1).
Source: `results/think_research_summary_TE_final.json`, runs `results/think_research_runs_TE_final.json`,
digest `results/think_research_engine.json`.

| N | prof | gc | variant | avg | sd | max [worst] | p99 | spikes [worst] | margin % | units/s (% target) | us/unit | dead |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 250 | public | out | think_engine | 30.5 | 11.9 | 198.7 [216.2] | 61.2 | 0 [0] | 95.7 | 1666.8 (100.0) | 1.22 | 0/5 |
| 250 | public | out | EB | 29.1 | 8.8 | 137.5 [416.5] | 51.5 | 0 [0] | 96.2 | 1666.8 (100.0) | 1.16 | 0/5 |
| 250 | public | out | V9_check | 39.4 | 12.0 | 214.4 [1448.2] | 73.0 | 0 [1] | 95.4 | 1666.8 (100.0) | 1.58 | 0/5 |
| 250 | public | out | V3 | 36.1 | 14.5 | 219.4 [320.2] | 109.5 | 0 [0] | 95.5 | 1666.8 (100.0) | 1.44 | 0/5 |
| 250 | public | out | V1 | 282.1 | 43.8 | 516.3 [1478.7] | 415.0 | 0 [11] | 76.2 | 16667.5 (100.0) | 1.13 | 0/5 |
| 250 | public | in | think_engine | 33.3 | 13.6 | 223.3 [414.9] | 75.3 | 0 [0] | 95 | 1666.8 (100.0) | 1.33 | 0/5 |
| 250 | public | in | EB | 30.7 | 13.8 | 211.1 [222.5] | 93.7 | 0 [0] | 96 | 1666.8 (100.0) | 1.23 | 0/5 |
| 250 | public | in | V9_check | 39.8 | 17.9 | 293.3 [351.2] | 79.1 | 0 [0] | 93.9 | 1666.8 (100.0) | 1.59 | 0/5 |
| 250 | public | in | V3 | 34.6 | 13.5 | 273.7 [366.0] | 58.8 | 0 [0] | 94.5 | 1666.8 (100.0) | 1.38 | 0/5 |
| 250 | public | in | V1 | 253.5 | 42.5 | 868.6 [9661.4] | 420.3 | 1 [3] | 77.3 | 16667.5 (100.0) | 1.01 | 0/5 |
| 250 | x64 | out | think_engine | 105.5 | 30.6 | 495.1 [561.0] | 177.7 | 0 [0] | 97.7 | 1666.8 (100.0) | 4.22 | 0/5 |
| 250 | x64 | out | EB | 100.1 | 33.8 | 606.4 [675.7] | 161.7 | 0 [0] | 97.8 | 1666.8 (100.0) | 4.0 | 0/5 |
| 250 | x64 | out | V9_check | 134.6 | 43.4 | 795.9 [1091.4] | 294.7 | 0 [0] | 97 | 1666.8 (100.0) | 5.38 | 0/5 |
| 250 | x64 | out | V3 | 119.9 | 33.0 | 633.8 [884.5] | 226.5 | 0 [0] | 97.4 | 1666.8 (100.0) | 4.8 | 0/5 |
| 250 | x64 | out | V1 | 938.5 | 86.4 | 1494.9 [6688.1] | 1333.0 | 0 [2] | 80.9 | 16667.5 (100.0) | 3.75 | 0/5 |
| 250 | x64 | in | think_engine | 121.0 | 53.1 | 851.3 [27889.4] | 297.4 | 0 [1] | 97.3 | 1666.8 (100.0) | 4.84 | 0/5 |
| 250 | x64 | in | EB | 108.0 | 45.2 | 718.8 [1135.5] | 267.9 | 0 [0] | 97.6 | 1666.8 (100.0) | 4.32 | 0/5 |
| 250 | x64 | in | V9_check | 132.8 | 47.6 | 635.2 [1122.3] | 276.5 | 0 [0] | 97 | 1666.8 (100.0) | 5.31 | 0/5 |
| 250 | x64 | in | V3 | 117.3 | 43.7 | 733.1 [877.6] | 201.0 | 0 [0] | 97.4 | 1666.8 (100.0) | 4.69 | 0/5 |
| 250 | x64 | in | V1 | 904.4 | 136.7 | 2716.0 [3220.3] | 1432.1 | 1 [6] | 81.5 | 16667.5 (100.0) | 3.62 | 0/5 |
| 1000 | public | out | think_engine | 76.9 | 17.2 | 255.5 [353.6] | 172.5 | 0 [0] | 93.2 | 6667.0 (100.0) | 0.77 | 0/5 |
| 1000 | public | out | EB | 80.0 | 15.9 | 270.8 [543.3] | 181.5 | 0 [0] | 93.1 | 6667.0 (100.0) | 0.8 | 0/5 |
| 1000 | public | out | V9_check | 154.1 | 31.8 | 474.2 [624.6] | 294.6 | 0 [1] | 86.5 | 6667.0 (100.0) | 1.54 | 0/5 |
| 1000 | public | out | V3 | 140.0 | 31.5 | 409.8 [583.9] | 299.2 | 0 [0] | 87.8 | 6667.0 (100.0) | 1.4 | 0/5 |
| 1000 | public | out | V1 | 1562.8 | 960.4 | 4214.8 [12623.7] | 2544.7 | 1 [3] | -0.2 | 67083.8 (100.6) | 1.56 | 5/5 |
| 1000 | public | in | think_engine | 79.7 | 19.0 | 310.5 [806.5] | 188.3 | 0 [1] | 92.9 | 6667.0 (100.0) | 0.8 | 0/5 |
| 1000 | public | in | EB | 82.6 | 20.6 | 308.3 [394.3] | 184.3 | 0 [0] | 92.7 | 6667.0 (100.0) | 0.83 | 0/5 |
| 1000 | public | in | V9_check | 145.3 | 33.4 | 467.5 [8678.5] | 292.2 | 0 [1] | 85.2 | 6667.0 (100.0) | 1.45 | 0/5 |
| 1000 | public | in | V3 | 137.8 | 40.3 | 409.4 [724.2] | 333.2 | 0 [1] | 86.2 | 6667.0 (100.0) | 1.38 | 0/5 |
| 1000 | public | in | V1 | 998.5 | 171.5 | 1961.5 [2523.5] | 1707.3 | 0 [1] | 2.9 | 66670.0 (100.0) | 1.0 | 2/5 |
| 1000 | x64 | out | think_engine | 254.0 | 50.8 | 871.9 [980.4] | 557.8 | 0 [0] | 94.6 | 6667.0 (100.0) | 2.54 | 0/5 |
| 1000 | x64 | out | EB | 276.9 | 49.6 | 834.7 [1047.5] | 583.5 | 0 [0] | 94.2 | 6667.0 (100.0) | 2.77 | 0/5 |
| 1000 | x64 | out | V9_check | 566.7 | 126.9 | 1485.4 [2976.0] | 1115.4 | 0 [1] | 88 | 6667.0 (100.0) | 5.67 | 0/5 |
| 1000 | x64 | out | V3 | 475.2 | 92.3 | 1134.8 [2463.0] | 917.9 | 0 [0] | 90 | 6667.0 (100.0) | 4.75 | 0/5 |
| 1000 | x64 | out | V1 | 4426.5 | 828.6 | 11765.6 [16711.4] | 8751.0 | 1 [6] | -0.2 | 66670.0 (100.0) | 4.43 | 3/5 |
| 1000 | x64 | in | think_engine | 267.6 | 68.1 | 1061.3 [35904.5] | 593.6 | 0 [1] | 94 | 6667.0 (100.0) | 2.68 | 0/5 |
| 1000 | x64 | in | EB | 298.0 | 76.3 | 1126.1 [1867.6] | 650.8 | 0 [0] | 93.5 | 6667.0 (100.0) | 2.98 | 0/5 |
| 1000 | x64 | in | V9_check | 517.7 | 127.0 | 1668.5 [1907.6] | 1167.6 | 0 [0] | 87.8 | 6667.0 (100.0) | 5.18 | 0/5 |
| 1000 | x64 | in | V3 | 469.6 | 100.3 | 1207.8 [2174.6] | 969.0 | 0 [0] | 89.9 | 6667.0 (100.0) | 4.7 | 0/5 |
| 1000 | x64 | in | V1 | 3643.0 | 471.8 | 8165.3 [16639.5] | 5555.1 | 1 [16] | 19.5 | 66670.0 (100.0) | 3.64 | 1/5 |
| 2000 | public | out | think_engine | 138.0 | 23.6 | 359.1 [553.2] | 261.4 | 0 [0] | 88.1 | 13334.0 (100.0) | 0.69 | 0/5 |
| 2000 | public | out | EB | 138.4 | 26.0 | 355.4 [424.4] | 265.1 | 0 [0] | 88 | 13334.0 (100.0) | 0.69 | 0/5 |
| 2000 | public | out | V9_check | 379.6 | 52.5 | 691.0 [1015.2] | 581.6 | 0 [0] | 68 | 13334.0 (100.0) | 1.9 | 0/5 |
| 2000 | public | out | V3 | 573.2 | 86.9 | 998.4 [1115.4] | 875.2 | 0 [0] | 48.8 | 13334.0 (100.0) | 2.87 | 0/5 |
| 2000 | public | out | V1 | 5263.8 | 477.6 | 6092.4 [8862.9] | 6092.4 | 0 [0] | -0.5 | 141773.8 (106.3) | 2.63 | 5/5 |
| 2000 | public | in | think_engine | 140.0 | 26.3 | 408.4 [670.1] | 263.0 | 0 [1] | 88 | 13334.0 (100.0) | 0.7 | 0/5 |
| 2000 | public | in | EB | 144.4 | 27.5 | 508.6 [2883.3] | 273.2 | 0 [6] | 86.9 | 13334.0 (100.0) | 0.72 | 0/5 |
| 2000 | public | in | V9_check | 489.6 | 87.3 | 817.4 [1128.0] | 772.1 | 0 [0] | 56.4 | 13334.0 (100.0) | 2.45 | 0/5 |
| 2000 | public | in | V3 | 412.8 | 89.4 | 822.3 [1782.5] | 733.5 | 0 [1] | 60.5 | 13334.0 (100.0) | 2.06 | 0/5 |
| 2000 | public | in | V1 | 3139.4 | 317.7 | 3914.7 [6688.1] | 3914.7 | 0 [0] | -0.5 | 140099.3 (105.1) | 1.57 | 5/5 |
| 2000 | x64 | out | think_engine | 439.6 | 71.5 | 1107.9 [1971.4] | 792.6 | 0 [0] | 90.9 | 13334.0 (100.0) | 2.2 | 0/5 |
| 2000 | x64 | out | EB | 455.2 | 75.7 | 1027.0 [1608.1] | 811.4 | 0 [0] | 90.6 | 13334.0 (100.0) | 2.28 | 0/5 |
| 2000 | x64 | out | V9_check | 1884.6 | 267.9 | 2739.5 [4043.8] | 2489.1 | 0 [7] | 62.1 | 13334.0 (100.0) | 9.42 | 0/5 |
| 2000 | x64 | out | V3 | 1410.6 | 243.0 | 2889.0 [3623.2] | 2170.0 | 0 [2] | 69.2 | 13334.0 (100.0) | 7.05 | 0/5 |
| 2000 | x64 | out | V1 | 12910.0 | 822.1 | 14894.0 [18953.4] | 14894.0 | 0 [0] | -0.5 | 139331.2 (104.5) | 6.46 | 5/5 |
| 2000 | x64 | in | think_engine | 442.9 | 72.8 | 1042.3 [2294.0] | 808.4 | 0 [0] | 91 | 13334.0 (100.0) | 2.21 | 0/5 |
| 2000 | x64 | in | EB | 476.6 | 81.4 | 1124.8 [21288.6] | 824.4 | 0 [1] | 90.1 | 13334.0 (100.0) | 2.38 | 0/5 |
| 2000 | x64 | in | V9_check | 1216.3 | 180.2 | 2306.7 [6861.8] | 1916.2 | 0 [12] | 75 | 13334.0 (100.0) | 6.08 | 0/5 |
| 2000 | x64 | in | V3 | 1126.7 | 178.7 | 2540.1 [2908.5] | 1772.0 | 0 [1] | 75.8 | 13334.0 (100.0) | 5.63 | 0/5 |
| 2000 | x64 | in | V1 | 11806.3 | 1176.1 | 18651.5 [20062.8] | 18651.5 | 0 [0] | -0.3 | 139070.7 (104.3) | 5.9 | 5/5 |
| 4000 | public | out | think_engine | 264.2 | 32.5 | 491.7 [532.6] | 413.1 | 0 [0] | 77.7 | 26668.0 (100.0) | 0.66 | 0/5 |
| 4000 | public | out | EB | 257.9 | 29.7 | 449.1 [552.4] | 390.6 | 0 [0] | 78.2 | 26668.0 (100.0) | 0.64 | 0/5 |
| 4000 | public | out | V9_check | 780.7 | 117.5 | 995.8 [1014.0] | 916.1 | 0 [0] | 34.6 | 21816.3 (81.8) | 1.95 | 0/5 |
| 4000 | public | out | V3 | 805.0 | 144.5 | 1741.1 [7034.5] | 1333.4 | 0 [5] | 27.7 | 26668.0 (100.0) | 2.01 | 2/5 |
| 4000 | public | out | V1 | 8088.8 | 243.0 | 9141.4 [14930.2] | 9141.4 | 0 [0] | -0.5 | 299759.4 (112.4) | 2.02 | 5/5 |
| 4000 | public | in | think_engine | 267.8 | 39.2 | 559.3 [793.9] | 426.6 | 0 [2] | 77 | 26668.0 (100.0) | 0.67 | 0/5 |
| 4000 | public | in | EB | 262.0 | 34.8 | 535.8 [722.1] | 431.6 | 0 [0] | 77.8 | 26668.0 (100.0) | 0.66 | 0/5 |
| 4000 | public | in | V9_check | 795.7 | 97.8 | 1082.6 [1439.5] | 945.7 | 0 [0] | 32.9 | 17540.6 (65.8) | 1.99 | 0/5 |
| 4000 | public | in | V3 | 883.6 | 130.5 | 1512.9 [1759.5] | 1469.5 | 0 [0] | 23.6 | 26668.0 (100.0) | 2.21 | 0/5 |
| 4000 | public | in | V1 | 9612.0 | 459.4 | 10804.4 [12808.0] | 10804.4 | 0 [0] | -0.6 | 323387.6 (121.3) | 2.4 | 5/5 |
| 4000 | x64 | out | think_engine | 824.6 | 111.5 | 1797.0 [2093.4] | 1284.7 | 0 [0] | 83.2 | 26668.0 (100.0) | 2.06 | 0/5 |
| 4000 | x64 | out | EB | 818.3 | 130.8 | 1919.7 [3980.2] | 1230.6 | 0 [23] | 83.3 | 26668.0 (100.0) | 2.05 | 0/5 |
| 4000 | x64 | out | V9_check | 2978.1 | 419.8 | 3839.7 [4378.9] | 3703.0 | 0 [0] | 36.3 | 24783.1 (92.9) | 7.45 | 0/5 |
| 4000 | x64 | out | V3 | 3485.1 | 312.6 | 4942.3 [6731.8] | 4304.3 | 0 [0] | 29.7 | 26668.0 (100.0) | 8.71 | 0/5 |
| 4000 | x64 | out | V1 | 28198.1 | 948.8 | 31118.4 [50249.5] | 31118.4 | 0 [0] | -0.3 | 293123.0 (109.9) | 7.05 | 5/5 |
| 4000 | x64 | in | think_engine | 828.3 | 119.2 | 1983.1 [3827.9] | 1328.6 | 0 [3] | 83.1 | 26668.0 (100.0) | 2.07 | 0/5 |
| 4000 | x64 | in | EB | 826.5 | 105.2 | 1493.4 [1855.5] | 1300.6 | 0 [0] | 83.2 | 26668.0 (100.0) | 2.07 | 0/5 |
| 4000 | x64 | in | V9_check | 2983.7 | 417.0 | 4017.1 [5310.4] | 3753.7 | 0 [0] | 36.3 | 26628.8 (99.9) | 7.46 | 0/5 |
| 4000 | x64 | in | V3 | 3232.9 | 801.8 | 4956.1 [18229.9] | 4395.5 | 0 [3] | 34.6 | 26668.0 (100.0) | 8.08 | 0/5 |
| 4000 | x64 | in | V1 | 25136.6 | 1029.4 | 28914.8 [41196.4] | 28914.8 | 0 [0] | -0.3 | 294529.5 (110.4) | 6.28 | 5/5 |

Note: the variants do not send the same number of setPos calls. tr_common (V1, V3, V9_check) sends one setPos
every 16 units (25 per tick at N=4000); think_engine sends at most 2 per tick (holo_max), so its holos show older
positions. Part of its lower cost is this. See the Verification section for the like-for-like number.

Main reading (gc out, the sim default): think_engine and EB are the only designs with a flat cost per unit and
100 % throughput at every N. At N=4000 public: think_engine avg 264, max 492, p99 413, margin 77.7 %, 26668 u/s;
V9_check 781, 996, 916, 34.6 %, 21816 u/s (81.8 %); V3 dead 2/5; V1 dead 5/5 at N>=1000 public gc out.
gc in gives the same medians within noise; it only adds single outlier ticks (think_engine worst max 27889 us at
N=250 x64 and 35905 at N=1000 x64, one run each; EB 21289, V9_check 8679, V1 9661 in other cells). These are single
GC ticks in the timed window; the 100-tick average absorbs them (0 dead).

## Tests
- Focused: `chips/think_research/think_engine_test.txt` + `scores/think_research/te_test.json` (public): PASS.
  Checks: item job runs 2 units/tick (1584 in 792 ticks); iter job ends after 37 units at tick 10, engine counts 37;
  once job runs 5 units; a job removes itself after 3; replace by name; a 20000 units/tick job stays alive under the
  cap (max tick 923-1117 us over runs, peak average 64 %); setPos queue sends the last position; a removed holo is skipped.
  Proven on broken copies: without the ended-iter unit fix iterUnits = 40 (FAIL); without `isValid()` the chip errors.
- Edge cases: `chips/think_research/think_engine_edge.txt` + `scores/think_research/te_edge.json`: PASS (once-job
  chain, same table re-added, same table added twice, remove inside item, n = 0, holo registered while positions
  are queued with holo_max 1). FAIL on the pre-fix engine (5 of 7 asserts).
- Lint: `python3 scores/think_research/te_lint.py <files>` (LuaJIT parse, unknown globals, global writes, SF method
  names vs `sfsim-iterate/scripts/engine/api_index.tsv`): 0 warnings on engine, demo, test chip and bundle. The
  starfallex-chips lint/bundle scripts are not on this host, so this is a smaller check than sf_check.
- Fuzz, demo: `sfsim fuzz` 60 s, seeds `scores/think_research/te_fuzz_public.json` (N=1000) and `te_fuzz_x64.json`
  (N=4000), rules `te_fuzz_rules.json`. First run 3646 runs: 2 rule fails, both the chip removed before the first
  pass (rule too strict, not a bug). Rule fixed; rerun 3609 runs, 0 fails, coverage 80.4 % (the demo does not use
  item/iter/remove; those are covered by the test chip). Fuzz of the test chip: 1741 runs, 0 fails, coverage 95.3 %.
- Bundle: `bundles/think_engine_demo.txt` (`scores/think_research/bundle_engine.py`, modules wrapped as functions,
  local `require` shadow). Same sim result as the unbundled demo (N=1000 public: units 79200, acc -3108996,
  passes 79; x64: 0 errors).

## Limits
- The cap is checked every `check` units. The overshoot is about check x unit cost plus the host jitter floor: the
  heavy test job (sqrt loop) reached 1041-1117 us max per tick with a 780 us cap on public. Heavy units need a
  smaller `check`.
- A job error is not caught: it stops the whole chip, all jobs (measured, `think_engine_err.txt`). Use pcall
  inside the job if one job may fail.
- Jobs run in add order. If the first job's share alone exceeds the cap every tick, later jobs starve. Measured
  (two-job demo, heavy job added first): the cheap job got 9280-12000 of 316800 units in 12 s (3-4 %) on public,
  8000-11984 on x64. No priority/EDF/fair share: EC's version showed no gain on its workload.
- One chunk (`check` units) runs after the last cap check, so a tick can end at up to cap + one chunk. If one chunk
  costs more than about quota - cap (420 us public), the chip can die. Measured: single items of about 500 us and
  1000 us with check 1, behind a 260 us cheap job: dead 2/2 each (`results/think_research_TE_demo2_bigitem.json`).
  The engine has no cost predictor (EA's EWMA was cut); split such items.
- `cpuMax()` is read every tick, so a changed quota is followed: test with cpuMax halved at tick 200 (public, heavy
  job): mean tick 758-803 us before (cap 780), 398-421 after (cap 390), max 889-1045 / 515-687
  (`think_engine_cpumax.txt`, two runs).
- A pass that does not fit in `ticks` runs late: throughput drops instead of CPU rising. Nothing reports it, except
  `job.passes` growing slower than ticks/K.
- holo_max 2 with 12 holos: a holo can show a position up to 6 ticks (90 ms) old.
- The sim's jitter floor (think_engine max - avg: +180-230 us public, +600-1150 x64 in this matrix) is host noise x lua_scale; the engine
  cannot remove it.
- Iter jobs: `n` is only a rate; `job.done/passes` count rate windows, not real progress.
- Re-adding a job's own table from inside its range/item/iter is supported for state (counters reset), but the
  rest of the current call still runs. One table must not be registered under two names.

## NEEDS_IN_GAME
- In game `cpuUsed()` only updates every 2000 VM instructions (`builtins.lua:268`, `instance.lua:596-598`). A chunk
  of 256 units can run past the cap by up to 2000 instructions plus one chunk. Size unknown.
- The flat-array gain in GMod. The sim multiplies host cache stalls by lua_scale, so it likely overstates the
  Vector+table cost at large N.
- The jitter floor on the real server.
- Whether holo_max 2 (position up to 6 ticks old) looks acceptable.
- In-game probe: paste `bundles/think_engine_demo.txt`, read `TR_STATE` (ring of per-tick cpuUsed in us).

## Verification
Adversarial check of the claims above. Each run a fresh process, `--jobs 1`, variants interleaved. Nothing run in
game. Readings are gc out (sim default) unless named; gc in gives the same medians within noise.

Rerun matrix: think_engine_demo, think_engine_demo_direct (same engine, direct setPos as tr_common), V9_check,
v1_burst; N=1000 and 4000 x public/x64 x gc out/in x 5 repeats (160 runs), N=3000 x 3 repeats (48 runs), 0 harness
failures. Files: `results/think_research_runs_TE_verify.json`, `results/think_research_summary_TE_verify.json`,
`results/think_research_runs_TE_verify_n3000.json`, `results/think_research_summary_TE_verify_n3000.json`.
Repeats 0-2 ran the pre-fix engine, repeats 3-4 and N=3000 the fixed one (one extra table read per chunk); the
medians of the two groups agree within noise (think_engine N=4000 public 252 vs 260 us; V9_check 797 vs 796).
During part of repeats 3-4 a stray `sed` process used one host core.

| N | prof | variant | avg (claim) | avg (rerun) | max rerun [worst] | units/s rerun (% target) | dead rerun |
|---|---|---|---|---|---|---|---|
| 1000 | public | think_engine | 76.9 | 77.0 | 334 [346] | 6667 (100) | 0/5 |
| 1000 | public | think_engine direct setPos | - | 82.7 | 275 [305] | 6667 (100) | 0/5 |
| 1000 | public | V9_check | 154.1 | 148.9 | 386 [470] | 6667 (100) | 0/5 |
| 1000 | public | V1 | 1563 | 1181 | 2713 [3411] | - | 3/5 (claim 5/5) |
| 3000 | public | think_engine | - | 202.0 | 514 [678] | 20001 (100) | 0/3 |
| 3000 | public | think_engine direct setPos | - | 230.0 | 443 [493] | 20001 (100) | 0/3 |
| 3000 | public | V9_check | - | 715.8 | 998 [1092] | 18237 (91.2) | 0/3 |
| 3000 | public | V1 | - | 9622 | - | - | 3/3 |
| 4000 | public | think_engine | 264.2 | 256.3 | 463 [793] | 26668 (100) | 0/5 |
| 4000 | public | think_engine direct setPos | - | 309.5 | 592 [699] | 26668 (100) | 0/5 |
| 4000 | public | V9_check | 780.7 | 796.6 | 984 [1488] | 15407 (57.8; claim 81.8) | 0/5 |
| 4000 | public | V1 | 8089 | 10297 | - | - | 5/5 |
| 1000 | x64 | think_engine | 254.0 | 249.8 | 930 [953] | 6667 (100) | 0/5 |
| 1000 | x64 | V9_check | 566.7 | 508.8 | 1143 [1194] | 6667 (100) | 0/5 |
| 3000 | x64 | think_engine | - | 620.6 | 1216 [1231] | 20001 (100) | 0/3 |
| 3000 | x64 | think_engine direct setPos | - | 875.8 | 1423 [2220] | 20001 (100) | 0/3 |
| 3000 | x64 | V9_check | - | 2779 | 3454 [4229] | 19974 (99.9) | 0/3 |
| 4000 | x64 | think_engine | 824.6 | 821.0 | 1422 [1582] | 26668 (100) | 0/5 |
| 4000 | x64 | think_engine direct setPos | - | 1170.0 | 1761 [2101] | 26668 (100) | 0/5 |
| 4000 | x64 | V9_check | 2978.1 | 3223.3 | 3952 [4124] | 24106 (90.4; claim 92.9) | 0/5 |

gc in, rerun: think_engine N=4000 public 261 (claim 268), x64 819 (claim 828); worst single tick 5083 us (x64
N=4000, one run), alive. V9_check N=4000 public gc in 20472 u/s (76.8 %; claim 65.8 %).

CONFIRMED
- think_engine avg within 3 % of the claim in every rerun cell; 100 % throughput and 0 dead at N=1000/3000/4000.
- Cost per unit flat with N: 0.77 / 0.67 / 0.64 us/unit public at N=1000/3000/4000 (rerun).
- Same work as tr_common: the range body does p += v, z bounce on the new z, d = |p - C|^2, n += 1, one getPos
  every 64 units, a holo target every 16 units; units 79200 and passes 79 at N=1000 public for demo, direct copy
  and bundle (same as V9_check).
- Hook cost numbers (2.49 / 0.24 us public, 7.49 / 0.68 x64; from `results/think_research_floor_hooks.json`,
  H=1 vs H=32) and cpuUsed() 1.56 us public (`results/think_research_floor_micro.json`).
- EC d1 numbers (sd 93.3 vs 29.0, max 789 vs 412, `results/think_research_summary_EC_d1.json`).
- Focused test PASS after the fixes; fuzz demo 60.9 s 3707 runs 0 fails 80.2 % lines; fuzz test chip 60.6 s
  1764 runs 0 fails 95.6 %; te_lint 0 warnings on engine, demo, test chip and bundle. Fuzz reports:
  `/tmp/claude-0/s/180204847434/scratchpad/think2/verify/fuzz_out/`.
- Bundle rebuilt from the fixed engine (288 lines): units 79200, passes 79, 0 errors at N=1000 public. It must be
  run without `--root chips` (with it the sim fails at sim.lua:129).

CORRECTED
- V1 at N=1000 public gc out: dead 3/5 in the rerun, not always 5/5 (quota edge).
- V9_check throughput at N=4000 public varies run set to run set: 57.8 % (gc out) and 76.8 % (gc in) in the rerun,
  81.8 % / 65.8 % in the builder matrix. Say "58-82 %".
- Part of think_engine's gain over V9_check is fewer setPos calls (holo_max 2), not the same output. Like for like
  (direct setPos): 2.6x lower avg than V9_check at N=4000 public (310 vs 797), 2.8x x64; with the queue 3.1x / 3.9x.
- setPos queue reason: new like-for-like number replaces the confounded EB confirm citation.
- CHECK sweep: 16/64/256 are within noise; "64 and 256 beat 16" removed.
- Heavy test max tick: 923-1117 us over runs (was 1041-1117).

Bugs fixed in `think_engine.txt` (each shown failing on the old engine first)
1. `once` job that adds itself again in pass(): the old engine removed by name after pass(), so it removed the
   new job. Chain ran once instead of every tick. Fix: remove by identity, and remove before pass().
2. A job table added again after TE.remove (or added twice) kept `dead = true` and never ran; added twice it was
   also listed twice. Fix: TE.add clears dead and lists a table once.
3. TE.remove inside item/iter did not stop the current tick: 100 units ran instead of 3, and pass() was still
   called. Fix: item/iter wrappers stop after the current unit; a removed job gets no pass().
4. n = 0 was refused by an assert (chip error for an empty work list). Now an idle job.
5. One global `check` cannot serve jobs of different unit cost: a heavy job ran its whole share in one chunk and
   killed the chip (12/12 dead). Added `job.check`.

Remaining risks
- A job error stops the chip and all jobs; the engine does not catch it (measured; pcall inside the job works).
- One chunk can overshoot the cap. Chunk cost above about quota - cap (420 us public) can kill the chip; items of
  ~500 us were fatal even with check 1. The user must size `check` (no predictor).
- Add order starves later jobs when an early job's share exceeds the cap (cheap job 3-4 % throughput when added
  after a heavy job).
- The tuned knobs (0.65 / 256 / 2) were tuned on one workload; holo_max 2 trades holo freshness for CPU.
- Untested here: V3, EB and N=250 cells were not rerun; the `isValid()` broken-copy test was not repeated.
- NEEDS_IN_GAME items above are unchanged.

New files: chips/think_research/think_engine_edge.txt, think_engine_demo2.txt, think_engine_demo_direct.txt,
think_engine_err.txt, think_engine_cpumax.txt; scores/think_research/te_edge.json, te_err.json, te_cpumax.json,
te_demo2_public.json, te_demo2_x64.json, te_demo2_run.py; results/think_research_TE_demo2.json,
results/think_research_TE_demo2_bigitem.json.

## Rerun
```
python3 scores/think_research/ea_sweep.py --variant think_engine_demo --N 12000 --grid BUDGET=0.55,0.65,0.75 \
    --grid CHECK=64,256,1024 --grid HOLO_MAX=2,4,12 --repeats 3 --tag TE_n12000        # and --N 4000 --tag TE_n4000
python3 scores/think_research/eb_confirm.py --variant think_engine_demo --tag TE_confirm --gc off,on \
    --cfg A:BUDGET=0.65,CHECK=256,HOLO_MAX=2 --cfg B:BUDGET=0.55,CHECK=256,HOLO_MAX=4 \
    --cfg C:BUDGET=0.75,CHECK=256,HOLO_MAX=4 --cfg D:BUDGET=0.65,CHECK=1024,HOLO_MAX=2
python3 scores/think_research/run_matrix.py --variants think_engine_demo,EB_engine,V9_check,v1_burst,v3_sliced \
    --sizes n250=250,n1000=1000,n2000=2000,n4000=4000 --repeats 5 --jobs 1 --interleave --tag TE_final
python3 scores/think_research/te_summary.py --tag TE_final
python3 sfsim-iterate/scripts/sfsim.py run chips/think_research/think_engine_test.txt --root chips \
    -s scores/think_research/te_test.json --no-story --no-frames
python3 sfsim-iterate/scripts/sfsim.py fuzz chips/think_research/think_engine_demo.txt --root chips \
    -s scores/think_research/te_fuzz_public.json -s scores/think_research/te_fuzz_x64.json \
    --rules scores/think_research/te_fuzz_rules.json --time 60 --keep-going --no-story
python3 sfsim-iterate/scripts/sfsim.py run chips/think_research/think_engine_edge.txt --root chips \
    -s scores/think_research/te_edge.json --no-story --no-frames
python3 scores/think_research/run_matrix.py --variants think_engine_demo,think_engine_demo_direct,V9_check,v1_burst \
    --sizes n1000=1000,n4000=4000 --repeats 5 --jobs 1 --interleave --tag TE_verify     # and n3000=3000 --repeats 3
python3 scores/think_research/te_demo2_run.py --repeats 3 --cfg A_global256:HEAVY_CHECK=0 --cfg B_check4:HEAVY_CHECK=4 \
    --cfg C_check1:HEAVY_CHECK=1 --cfg D_check4_heavyfirst:HEAVY_CHECK=4,HEAVY_FIRST=1
python3 scores/think_research/te_lint.py chips/think_research/think_engine*.txt bundles/think_engine_demo.txt
python3 scores/think_research/bundle_engine.py chips/think_research/think_engine_demo.txt --root chips \
    -o bundles/think_engine_demo.txt
python3 sfsim-iterate/scripts/sfsim.py run bundles/think_engine_demo.txt -s scores/think_research/public.json \
    --no-story --no-frames                                                              # no --root for the bundle
```
