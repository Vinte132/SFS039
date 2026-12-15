# think_research: think-hook CPU spikes

## Problem
The user said: "usage spiking way too much" in think hooks. We want a think-hook pattern that does a lot of work per
second, keeps the highest single tick low, makes few spikes, and never gets the chip killed by the CPU quota.
Real public server: quota 1200 us, gm_graveltown, 66 tick. Also checked on the x64 profile (quota 5000 us).

## Method
- One fixed workload for every variant: `chips/think_research/tr_common.txt`, `TR_setup(CFG, name)`.
  One unit = `item(i)`: vector add on `P[i]`, bounce on z, `getDistanceSqr`, table write. Every 64 items one
  `chip():getPos()`, every 16 items one hologram `setPos` (12 holograms). `itemAlloc(i)` (V6) does the same work
  with new Vectors and tables.
- `CFG.N` = data size (250 / 1000 / 4000). V1 does N items every tick. All other variants do one pass over N items
  per K = 10 ticks. So the target throughput is N x 66.67 units/s for V1 and N x 6.667 for the others.
- Each chip writes `cpuUsed()` (us) into a preallocated ring in its last `tick` hook of each tick. In the sim the
  server order is timers -> think -> tick, so one ring entry is the whole tick of this chip.
- Scenarios: `scores/think_research/public.json` (public profile, gm_graveltown, 12 s, 2 players) and `x64.json`.
- Runner: `scores/think_research/run_matrix.py`. Every run is a fresh sim process, `--jobs 1`, 5 repeats.
  Each config runs twice: GC outside the chip's CPU window (sim default) and `"gc_in_cpu": true`.
- Metrics per run (ticks after tick 66): avg, max, p99 tick CPU; spikes = ticks > 2 x avg and > 50 % quota;
  peak of SF's 100-tick moving average (% quota); margin = 100 - peak %; units/s; dead (quota kill).
  Tables show the median of 5 repeats, worst value in brackets.

## Variants
| file | schedule | knobs (CFG) |
|---|---|---|
| v1_burst | N items in one think, every tick | N |
| v2_bunched | N items every K ticks, idle between | N K |
| v3_sliced | ceil(N/K) items per tick, round-robin cursor | N K SLICE |
| v4_coroutine | coroutine, yields when cpuUsed() > BUDGET x cpuMax() (check every CHECK items) | N K BUDGET CHECK |
| v5_adaptive | per-tick limit from cpuAverage() | N K TARGET GAIN MIN_FRAC MAX_FRAC CHECK |
| v6_alloc | v3 schedule, allocating item | N K SLICE |
| v7_collide | N split over timers + think, all on one tick | N K PARTS |
| v8_sfcore | sfcore K.job | N K jobFrac stepEvery |
| **V9_check** | **paced slices + hard per-tick budget, cpuUsed() every CHECK items** | N K BUDGET CHECK |
| **V9_best** | **paced slices + hard per-tick budget, chunk size from measured cost per item** | N K BUDGET CHUNK |

The chips use `cpuMax()`. (`quotaMax()` is a backward-compat alias of `cpuMax()` in the SF source, see
`sfsim-iterate/scripts/engine/sfapi.lua` aliases; an earlier note here said it does not exist: CORRECTED.) V8 includes `sfcore/sfcore.txt`, so run all
chips with `--root chips`.

## Measured causes of spikes (ranked)
Source: `results/think_research_raw.json`, `results/think_research_causes.json` (480 + 340 runs).
1. GC inside the timed call (`gc_in_cpu=true`) with per-item allocation (V6). V6 N=1000 public: avg 2374 us
   against 137 us for V3 (17x), 5/5 dead. Single ticks up to 13-16x quota. Size in game: NEEDS_IN_GAME.
2. Bunching and collision (V2, V7). Max tick 3.5-10x V3's at the same throughput, up to 15x quota in one tick.
   The 100-tick average barely moves, so they rarely die.
3. Late budget checks. p99 overshoot over the budget is about CHECK x item cost: +80 us at CHECK=1, +1045 us at
   CHECK=256 (public). CHECK=1 halves throughput (cpuUsed() has a real cost).
4. Allocation cost with GC outside the window: about 2x average CPU, 1.6x max.
5. Burst size alone: max grows linearly with items per call, plus a fixed floor of about +250-400 us (public),
   +900-1600 us (x64) on every variant. The floor is probably host jitter: NEEDS_IN_GAME.

The kill rule (avg += (x - avg)/100) kills steady load (moving average > 100 % quota; sim: `cpuTickEnd` in
`sfsim-iterate/scripts/engine/core.lua`), not single spikes. Runs whose median peak average is 85-100 % die in some
repeats and live in others (host speed noise), so keep the peak average well under about 90 %.
So a safe pattern needs: (a) an even spread (no bunching), (b) a hard per-tick CPU cap well under the quota,
(c) no allocation in the loop, (d) checks fine enough that the overshoot stays small.

## V9 design
- Pace: tick t of a pass may do up to ceil(N x t / K) - done items. Work is spread evenly; a share missed on one tick
  carries to the next tick.
- Cap: stop when cpuUsed() reaches BUDGET x cpuMax(). A pass that does not fit in K ticks runs late (throughput
  drops) instead of pushing the CPU average up.
- No allocation in the loop.
- V9_check checks cpuUsed() every CHECK items. V9_best sizes each chunk as CHUNK x (room left) / (cost per item of
  the last chunk), so it calls cpuUsed() about 2 times per tick when on pace.

## Tuning
- Score (same formula in `scores/think_research/tune_public.json`, `tune_x64.json` and `tune_sweep.py`), N=4000:
  `100*min(1, units_s/target) - 40*max_tick/quota - 5*spikes - 200*max(0, peak_avg/quota - 0.6) - 1000*dead`.
- `sfsim opt` was tried first and rejected: it reuses persistent Lua workers. With `gc_in_cpu=true` the garbage of
  earlier variants is collected inside later variants' timed windows. Measured: four sequential BUDGET values gave
  91k, 133k, 287k, 179k units for the same chip; in reverse order the last run was killed at init (104 %).
  Opt logs: `/tmp/claude-0/s/180204847434/scratchpad/think/v9/opt_*.log` (scratch).
- Used instead: `scores/think_research/tune_sweep.py`, a grid of fresh sim processes, public + x64, gc_in_cpu=true,
  3-4 repeats, ranked by the sum of median scores; the top configs got 6 more repeats.
  Files: `results/think_research_tune_V9_best*.json`, `results/think_research_tune_V9_check*.json`.
- Chosen: V9_best BUDGET=0.65 CHUNK=0.25 (confirm score sum 86.5; 0.65/0.5: 62.9; 0.85/0.25: 43.9).
  V9_check BUDGET=0.65 CHECK=16 (confirm 105.6; 0.65/64: 67.6; 0.85/32: 57.9).
- The scores are noisy: host speed is bimodal, so throughput at N=4000 moves by up to 1.5x between runs of one
  config. BUDGET 0.85 pushed the public average to 83-88 % in the confirm runs (too close to the kill zone).

## Results (V9 next to V1/V3/V4, same session)
Source: `results/think_research_summary_v9.json`, `results/think_research_summary_v9_v1same.json`, summary in
`results/think_research.json`. Median of 5 (worst). CPU in us. gc = GC in or out of the timed window.

### public (quota 1200)
| variant | N | gc | target u/s | avg | max (worst) | p99 | spikes (worst) | peak avg % | units/s | dead |
|---|---|---|---|---|---|---|---|---|---|---|
| v1_burst | 1000 | out | 66670 | 1044 | 2535 (3339) | 1326 | 1 (1) | 86.6 | 66670 | 0/5 |
| v1_burst | 1000 | in | 66670 | 943 | 1859 (3641) | 1535 | 0 (1) | 87.3 | 66670 | 1/5 |
| v3_sliced | 1000 | out | 6667 | 138 | 357 (409) | 288 | 0 (0) | 11.8 | 6667 | 0/5 |
| v4_coroutine | 1000 | out | 6667 | 149 | 374 (456) | 294 | 0 (0) | 12.9 | 6657 | 0/5 |
| V9_check | 1000 | out | 6667 | 159 | 469 (624) | 311 | 0 (1) | 14.1 | 6667 | 0/5 |
| V9_best | 1000 | out | 6667 | 131 | 365 (594) | 260 | 0 (0) | 11.6 | 6667 | 0/5 |
| V9_best | 1000 | in | 6667 | 130 | 394 (4800) | 298 | 0 (5) | 12.2 | 6667 | 0/5 |
| v1_burst | 4000 | out | 266680 | 9855 | 10335 (14001) | - | 0 | 98.0 | killed | 5/5 |
| v1_burst | 4000 | in | 266680 | 6904 | 8740 (9121) | - | 0 | 97.3 | killed | 5/5 |
| v1_burst | 400 | out | 26668 | 416 | 829 (989) | 558 | 1 (2) | 34.9 | 26668 | 0/5 |
| v1_burst | 400 | in | 26668 | 415 | 983 (1351) | 638 | 2 (5) | 36.1 | 26668 | 0/5 |
| v3_sliced | 4000 | out | 26668 | 1293 | 1819 (2012) | 1728 | 0 (1) | 99.8 | 26668 | 4/5 |
| v3_sliced | 4000 | in | 26668 | 1113 | 2094 (2651) | 1738 | 0 (2) | 99.1 | 26668 | 2/5 |
| v4_coroutine | 4000 | out | 26668 | 223 | 433 (552) | 343 | 0 (0) | 18.7 | 4139 | 0/5 |
| v4_coroutine | 4000 | in | 26668 | 215 | 491 (508) | 360 | 0 (0) | 19.7 | 4692 | 0/5 |
| V9_check | 4000 | out | 26668 | 794 | 1084 (1210) | 957 | 0 (0) | 67.0 | 14636 | 0/5 |
| V9_check | 4000 | in | 26668 | 787 | 1018 (1060) | 947 | 0 (0) | 66.0 | 22106 | 0/5 |
| V9_best | 4000 | out | 26668 | 762 | 1019 (1138) | 914 | 0 (0) | 63.9 | 21102 | 0/5 |
| V9_best | 4000 | in | 26668 | 774 | 1052 (16850) | 918 | 0 (1) | 65.0 | 19560 | 0/5 |

### x64 (quota 5000)
| variant | N | gc | target u/s | avg | max (worst) | p99 | spikes (worst) | peak avg % | units/s | dead |
|---|---|---|---|---|---|---|---|---|---|---|
| v1_burst | 1000 | out | 66670 | 3889 | 8505 (30831) | 4952 | 1 (2) | 79.4 | 66670 | 0/5 |
| v1_burst | 1000 | in | 66670 | 3481 | 5225 (10370) | 4587 | 0 (0) | 71.9 | 66670 | 1/5 |
| v3_sliced | 1000 | out | 6667 | 469 | 1106 (1137) | 840 | 0 (0) | 9.5 | 6667 | 0/5 |
| v4_coroutine | 1000 | out | 6667 | 505 | 1406 (2014) | 1022 | 0 (0) | 10.5 | 6631 | 0/5 |
| V9_best | 1000 | out | 6667 | 471 | 1395 (2636) | 906 | 0 (1) | 10.2 | 6667 | 0/5 |
| V9_best | 1000 | in | 6667 | 473 | 2070 (25279) | 1059 | 0 (1) | 10.5 | 6667 | 0/5 |
| v1_burst | 4000 | out | 266680 | 26052 | 27292 (31167) | - | 0 | 97.7 | killed | 5/5 |
| v1_burst | 400 | out | 26668 | 1493 | 2410 (2974) | 2115 | 0 (0) | 30.1 | 26668 | 0/5 |
| v3_sliced | 4000 | out | 26668 | 3647 | 5398 (6103) | 4946 | 0 (0) | 73.6 | 26668 | 0/5 |
| v3_sliced | 4000 | in | 26668 | 3205 | 5152 (6573) | 4896 | 0 (0) | 65.0 | 26668 | 0/5 |
| v4_coroutine | 4000 | out | 26668 | 851 | 1490 (1988) | 1216 | 0 (0) | 17.1 | 5813 | 0/5 |
| V9_check | 4000 | out | 26668 | 2764 | 3787 (3976) | 3391 | 0 (0) | 55.7 | 26523 | 0/5 |
| V9_check | 4000 | in | 26668 | 3123 | 3999 (4312) | 3684 | 0 (0) | 63.6 | 26667 | 0/5 |
| V9_best | 4000 | out | 26668 | 3099 | 3755 (4081) | 3549 | 0 (0) | 62.0 | 25194 | 0/5 |
| V9_best | 4000 | in | 26668 | 3157 | 3963 (4737) | 3575 | 0 (0) | 63.7 | 21923 | 0/5 |

All rows (N=250 too, both gc modes): `python3 scores/think_research/summarize_v9.py`.

## Ranked patterns (measured gain)
Gains are V9_best against the other variant, public profile, same session.
1. **V9 (paced + hard budget), V9_best and V9_check tie.** Alive in 5/5 runs at every size (250/1000/2000/4000),
   both profiles, both gc modes, and keeps high throughput at N=4000. It is not the only such pattern: V4 with the
   same BUDGET=0.65 matches it at N=4000 (see Verification). What V9 adds over V4 is the pacing at small N.
   - vs V1 at the same N: V1 N=4000 is killed in 5/5 runs (avg 6.9-9.9 ms, 8x quota); V9_best lives with avg 762 us,
     max 1019 us, margin 36 %, 21.1k units/s. V1 N=1000 runs at the kill edge: peak avg 87-100 % quota,
     dead in 0/5 and 4/5 runs (gc out, two sessions), 1/5 and 1/5 (gc in);
     V9_best N=1000: avg 131 us, max 365 us, margin 88 %.
   - vs V1 at the same throughput (V1 N=400, 26.7k units/s): V1 is cheaper (avg 416 against 762 us, max 829 against
     1019 us). V9 does not win this: V1 works on a 10x smaller data set, and the cost per item grows with N in the sim
     (see Limits). V9 gets 63-90 % of that throughput on public, 72-94 % on x64 (medians over two sessions; it is noisy).
   - vs V3 at N=4000: V3 is at the kill edge on public: dead in 4/5 and 2/5 runs (gc out, two sessions), 2/5 and
     0/5 (gc in); V9_best 0/5 in all. Max tick 1.6-2.0x lower, throughput 0.63-0.90x of V3. At N=2000 V3 is alive
     in 3/3 runs and costs about the same as V9 (avg 476-542 against 419-507 us public).
   - vs V4 at N=4000: V4 (BUDGET 0.15) is safe but slow. V9_best has 5.1x / 4.2x V4's throughput; V4 has lower CPU
     (avg 0.29x, max 0.42x of V9_best). This gain is the BUDGET, not the pattern: V4 with BUDGET=0.65 gets
     18.1-18.6k units/s public (avg 817-819 us, max 1038-1056 us, 0/5 dead), the same range as V9.
   - vs V4 with the same BUDGET=0.65 at N=1000: V4 runs the whole pass in one or two ticks (no pacing): max
     974-1078 us against 356-469 us for V9_best, 126-130 spikes per run against 0 (median, public). This is V9's
     proven gain over a plain budget.
   - at N <= 1000 V9, V3 and V4 are within noise of each other (avg 0.94-1.15x, max 0.65-1.33x).
   - V9_best vs V9_check: avg 0.89-1.21x, max 0.6-1.28x, throughput 0.82-1.44x. No steady winner. The measured
     chunk size does not give a proven gain over CHECK=16.
2. **V4 coroutine / V5 adaptive / V8 sfcore** (budget or feedback, no pacing to the deadline, budget 0.15): median
   max tick about 0.43-0.45x quota on public (worst run 0.71x), but reach only 15-34 % of the N=4000 target
   throughput (earlier matrix: 3.9k-9.1k units/s).
3. **V3 sliced**: even spread, lowest cost at small N, but no cap: at N=4000 public it runs at the kill edge and dies in
   0-4 of 5 runs depending on host speed.
4. **V2 bunched / V7 collide**: single ticks of 8-15x quota at N=4000, rarely killed (average stays low).
5. **V1 burst**: max tick grows linearly with N; killed at N=4000 on both profiles.
6. **V6 alloc**: with gc_in_cpu=true 17x V3's average, 5/5 dead from N=1000. Never allocate per item in a hot loop.

## Recommended pattern
Simplest version that holds the measured gain (V9_check, BUDGET and CHECK from the sweep):
```lua
-- N = number of items, item(i) = your work on item i
local CFG = { K = 10, BUDGET = 0.65, CHECK = 16 }   -- one pass over N items per K ticks
local limit = CFG.BUDGET * cpuMax()
local done, t = 0, 0
hook.add("think", "work", function()
    t = t + 1
    if done >= N then
        if t <= CFG.K then return end      -- pass finished early: wait for the next pass
        done, t = 0, 1
    end
    local stop = math.min(N, math.ceil(N * t / CFG.K))   -- even pace; a missed share carries over
    while done < stop and cpuUsed() < limit do
        local e = math.min(stop, done + CFG.CHECK)
        for i = done + 1, e do item(i) end  -- item() must not allocate (no Vector(), no {} per item)
        done = e
    end
end)
```
BUDGET is a fraction of the quota for this chip's whole tick (other hooks count too). Keep it under about 0.7:
at 0.85 the public average reached 83-88 % in the confirm runs, and the kill zone starts near 90 %.

## Which GC mode is closer to the game
- Average CPU: the default (GC outside the window) is closer. With gc_in_cpu=true V6 costs about 21 us of GC per
  item, while the in-game probe rows put a whole `Vector()` at 0.35 us.
- Single spikes: gc_in_cpu=true is closer in mechanism (in game a GC step inside the chip's call is timed), but its
  spike size comes from the sim's own heap (map mesh, other runs). V9 allocates nothing per item and still had one
  16.9 ms tick (public N=4000) and one 25.3 ms tick (x64 N=1000) in gc-in runs. These are an upper bound, not a
  game value. For V9, both modes give the same medians within noise.

## Limits (sim vs game)
- NEEDS_IN_GAME: GC spike size on the public server (run V6 and V9 at N=250/1000, read the ring max/p99).
- NEEDS_IN_GAME: the jitter floor (+250-400 us max over avg on public) may be host noise of the sim machine.
- NEEDS_IN_GAME: the cost per item grows with N in the sim (V1: 0.99 us/item at N=100, 2.1 at N=4000). The cause is
  unknown. It sets where the V9 budget binds and how much throughput V9 gets at N=4000.
- NEEDS_IN_GAME: the order of the `tick` hook against think and timers (the ring reading assumes tick is last).
- Host speed is bimodal (about 1.5x) between runs. A config whose average is within about 15 % of quota can flip
  between dead and alive. Only large ratios in this file are trustworthy.
- `sfsim opt`/`sweep` (persistent workers) are not usable for CPU tuning with gc_in_cpu=true (see Tuning).
- Not done: lint and fuzz on V9 (research chips, not a shipped chip). No in-game test.

## Verification (adversarial re-run, second session)
Re-ran with the same runner (fresh sim process per run, `--jobs 1`), sfsim working tree unchanged.
Files: `results/think_research_summary_verify.json` (V1/V3/V4/V9_best/V9_check, N=1000/4000, public + x64,
gc out + in, 5 repeats, 200 runs), `_verify_v1same.json` (V1 N=400, 20 runs), `_verify_n2000.json` (all five at
N=2000, 3 repeats, 60 runs), `_verify_v4b065.json` (V4 with BUDGET=0.65, N=1000/4000, 40 runs). Raw runs in the
matching `think_research_runs_verify*.json`. 0 harness failures.

Checks of the method:
- Per-tick measurement is right. `cpuUsed()` returns `inst.cpuTick` plus the running call
  (`liveTick`, `sfsim-iterate/scripts/engine/libs.lua`); `cpuTick` is reset to 0 every tick in `cpuTickEnd`
  (`core.lua`), and the server order is timers -> think -> tick (`sim.lua`). So a ring entry is this chip's tick
  total, not the 100-tick average. Cross-check: the ring's own moving average peak matches the sim's `peak_pct`
  within median 0.2 points (172 alive runs, max 10.6: the sim's peak includes the init tick).
- Same work in every variant: every variant counts throughput in `item()` (`S.units + 1`, `tr_common.txt`); no
  variant skips items (V9 only advances `done` over items it ran; a late pass finishes before the next starts).
  Throughput = units done after tick 66 / simulated time after tick 66, same formula for all.
- No claim in this file was marked PROVEN. The tuning score sums (86.5 / 62.9 / 43.9 and 105.6 / 67.6 / 57.9)
  match the confirm files.

Re-run against the first session (median of 5; first / second session):
| claim | first | second | verdict |
|---|---|---|---|
| V9_best / V9_check alive 5/5 in every cell | yes | yes, also N=2000 (3/3) | CONFIRMED |
| V9_best N=4000 public avg / max (gc out) | 762 / 1019 | 767 / 997 | CONFIRMED |
| V9_best N=4000 public avg / max (gc in) | 774 / 1052 | 770 / 1007 | CONFIRMED |
| V9_best N=4000 x64 avg / max (gc out) | 3099 / 3755 | 3165 / 3958 | CONFIRMED |
| V9_best N=4000 units/s public out / in | 21.1k / 19.6k | 23.9k / 16.7k | CONFIRMED, noisy (single runs 13.0k-24.1k) |
| V9_best N=4000 units/s x64 out | 25.2k | 19.1k | CORRECTED to a range: 19.1k-25.2k |
| V9_best N=1000 public avg / max | 131 / 365 | 135 / 356 | CONFIRMED |
| V9_best vs V9_check: no steady winner | yes | yes (V9_check had more public throughput this time) | CONFIRMED |
| V1 N=4000 killed 5/5 (both profiles, both gc) | yes | yes | CONFIRMED |
| V1 N=1000 public: 0/5 dead gc out, 1/5 gc in | 0 / 1 | 4 / 1 | CORRECTED: at the kill edge |
| V1 N=400 avg / max public gc out | 416 / 829 | 410 / 702 | CONFIRMED |
| V3 N=4000 public dead gc out / in | 4 / 2 | 2 / 0 | CORRECTED: 0-4 of 5, host dependent |
| V4 (0.15) N=4000 public units/s | 4.1k / 4.7k | 5.6k / 4.2k | CONFIRMED |
| V9 gain over V4 at N=4000 is the pattern | claimed | V4 at BUDGET 0.65: 18.6k / 18.1k u/s, avg 817 / 819, 0/5 dead | CORRECTED: the gain is the budget |
| V9 gain over V4 at the same budget, N=1000 | not tested | V4@0.65 max 974 / 1078 us, 130 / 126 spikes; V9_best 356 / 469, 0 | NEW: pacing is the proven gain |
| V9 0 spikes | median 0 | median 0; single gc-in runs at N=1000 with 4-27 spikes (V9_best max 1997 us, avg 339 in that run: slow host or GC) | CONFIRMED for medians only |
| V9 vs V1 same throughput | 73-79 % public, 82-94 % x64 | 63-90 % public, 72-83 % x64 | CORRECTED to 63-90 % / 72-94 % |
| Cost per item grows with N | V1 0.99 us at N=100, 2.1 at 4000 | V1 public gc out avg/N: 1.03 (400), 1.25 (1000), 1.63 (2000), 2.9 (4000, killed) | CONFIRMED in sim, cause unknown |
| `quotaMax()` does not exist | claimed | alias of `cpuMax` in the SF source | CORRECTED |
| kill at about 90 % average | claimed | sim kills at > 100 % moving average | CORRECTED (90 % is a safety margin) |

Different workload size (N=2000, 3 repeats, median; public gc out / in):
V9_best avg 419 / 507, max 828 / 883, 13.3k units/s (target met), 0/3 dead. V9_check avg 587 / 563, max 938 / 944.
V3 avg 542 / 476, max 1020 / 1048, 0/3 dead. V4 (0.15) avg 209 / 207, 5.3k / 6.2k units/s (39-46 % of target).
V1 N=2000 dead 3/3 on both profiles. At this size the V9 budget does not bind, and V9 is no better than V3.

GC mode: in both sessions the V9 medians are the same within noise in both modes. gc_in_cpu=true produced the single
large ticks (V4@0.65 x64 one tick 61707 us, public 17225 us; V9_best first session 16850 us). These come from the
sim's own heap. The default (GC outside) is closer to the game for averages; gc-in shows only that a GC step can land
in one tick. Spike size in game: NEEDS_IN_GAME.

Remaining risks:
- The tuned BUDGET=0.65 is partly set by the score itself: the score's `200*max(0, peak_avg/quota - 0.6)` term
  penalises any budget above about 0.6, and the grid had 0.25 steps (0.25/0.45/0.65/0.85). The sweep ran with
  gc_in_cpu=true only. A finer grid in both gc modes was not run.
- Throughput at N=4000 moves by up to 2x between runs of one config (host speed); only the alive/dead result and the
  CPU caps are stable.
- No in-game run of any variant. Lint and fuzz not run on V9.

## How to rerun
```bash
cd /home/user/SFS039
# V9 next to V1/V3/V4 (300 runs, about 10 min) and V1 at the same throughput (40 runs)
python3 scores/think_research/run_matrix.py --variants v1_burst,v3_sliced,v4_coroutine,V9_best,V9_check --repeats 5 --jobs 1 --tag v9
python3 scores/think_research/run_matrix.py --variants v1_burst --sizes b100=100,b400=400 --repeats 5 --jobs 1 --tag v9_v1same
python3 scores/think_research/summarize_v9.py        # tables + results/think_research.json
# knob sweep (fresh process per run, scored offline)
python3 scores/think_research/tune_sweep.py --variant V9_best --grid BUDGET=0.25,0.45,0.65,0.85 --grid CHUNK=0.25,0.5 --tag mytag
# full 8-variant matrix and cause analysis
python3 scores/think_research/run_matrix.py --repeats 5 --jobs 1 && python3 scores/think_research/analyze.py
# verification re-run
python3 scores/think_research/run_matrix.py --variants v1_burst,v3_sliced,v4_coroutine,V9_best,V9_check --sizes medium=1000,large=4000 --repeats 5 --jobs 1 --tag verify
python3 scores/think_research/run_matrix.py --variants v1_burst --sizes b400=400 --repeats 5 --jobs 1 --tag verify_v1same
python3 scores/think_research/run_matrix.py --variants v1_burst,v3_sliced,v4_coroutine,V9_best,V9_check --sizes n2000=2000 --repeats 3 --jobs 1 --tag verify_n2000
python3 scores/think_research/run_matrix.py --variants v4_coroutine --sizes medium=1000,large=4000 --repeats 5 --jobs 1 --set BUDGET=0.65 --tag verify_v4b065
```
