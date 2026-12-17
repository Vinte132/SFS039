# G-Man Ascendant v28.2: dust shapes at start-up, in-game collector

`chips/gman_ascendant/gman_v28_2.txt` = v28.1 + two parts. Built by `scores/gman_ascendant/patch_v28_2.py`
(every edit must match once). All numbers are from sfsim, `cpu_profile` public. Nothing was run in game.

## 1. Dust shapes at start-up
**Cause of the fight bursts.** A frame-by-frame breakdown of every fight frame over 4 ms (v28.1, spectator) showed one
cause: `Z.dCluster`. The 15 dust cloud shapes (5 each of burst, ring, column) were built and lit at their first use:
`dGen` about 2.4 ms + `dLight` about 1 ms a shape, up to 3 new shapes in one frame (10 ms of a 14 ms frame).
The particles in the same frames cost 1.2 to 1.9 ms for 60 to 66 of them.

**Fix.** The shapes are the "dust shapes" job of `Z.TE`, started when the dust textures are ready: the search in
steps of 40 tries, the light in steps of 6 rows, under the build cap. A cloud that needs a shape before the job
reached it still makes it at once. A changed sun relights them as the same job.

**The burst queue from the plan was not built.** With the cause fixed, the worst fight frame left is 3.7 to 6.6 ms
(60+ particles and 4 clouds in one impact). On an average-based limit one such frame adds about 60 us to the
average. A queue is a new state and a new way to break; the collector must show a need for it first.

| fight, 2850 frames a client, 3 runs, spectators | v28.1 | v28.2 |
|---|---|---|
| frames over 6 ms | 2 to 4 | 0 to 1 |
| frames over 4 ms | 5 to 6 | 0 to 3 |
| worst frame | 15.9 to 18.9 ms | 3.7 to 6.6 ms |

- All 15 shapes are identical to v28.1's, geometry and light (one fingerprint of every puff, same sun): md5 equal.
- Start-up, first 180 frames of a joining client, 3 runs: frames over 3 ms 1 (v28.1: 1), worst 3.0 to 3.3 ms
  (v28.1: 3.1 to 3.4). Average frame 863 to 934 us (v28.1: 578 to 719): the 51 ms of shape work now sits here.
  A first cut with whole shapes as units gave 13 to 16 frames over 3 ms and a 9 ms frame; that is why the
  search and the light run in steps.

## 2. Collector
Chat: `!gman prof` (30 s), `!gman prof 120` (5 to 300), `!gman prof off`. On the owner's game it records:
- each subsystem (every `Z.run` name): calls, own us per frame, own us per call, worst call;
- each effect call (particle, emitter, chunk effect, ring, flare, sparkBurst, sound, flashLight, ground trace,
  dustCloud, dustColumn, debris, blast, fireball, ejecta, smokeRise, solidCloud, puffAdd): calls, us per call, worst;
- each frame: CPU time at the end of the think hook (mean, worst, frames over 25 / 50 / 75 / 100 % of the limit),
  load (mean, peak), frames in each shedding step, fps;
- `probe_us`: what one timing costs there, and `measuring_us_per_frame`: what the measuring added;
- the server: its limit, load mean and peak (10 samples a second), skipped and dropped messages.
It prints 4 lines and writes `garrysmod/data/sf_filedata/gman_prof.txt` (JSON). Off, the cost is one test per
subsystem call. Nothing in the chip reads the numbers: they are for the simulator's cost table and for the next
decisions (baked poses, burst queue, budgets).

Test `collector.json`: a 12 s run, then a 60 s run ended after 5 s with `off`. PASS: report present, real run time
reported, subsystem and effect entries present, server numbers received, plain effect functions back in place.
In the sim the measuring added about 190 us a frame on the owner (probe 3.7 to 4.7 us).

## Checks
- `fight_public.json`: v28.2 PASS, 0 errors, 0 faults, 390 holograms, same state at 30 s as v28.1 on all three clients.
  Worst think call 4.6 to 7.4 ms (v28.1: 12.9 to 17.3 ms). Average think 656 to 697 us (v28.1: 651 to 679).
- `te_core_test`, `te_core_edge`: PASS.
- Fuzz 120 s, seeds `fuzz_seed.json` + `fuzz_seed_prof.json`, rules `fuzz_rules.json`: 155 runs, 0 fails, 68.6 % of lines.
- Lint: parse ok; new warning: the global `GMAN_PROF`.
- LuaJIT compiles the full file. Mesh data byte-identical to v28.1.

## Not tested
- The file write and `json.encode` output in game (sfsim reports "saved"; it does not show the file).
- Real costs: particles, lights, sounds, bone posing are no-ops in sfsim. That is what the collector is for.
- Spectators are not measured by the collector (owner's game and server only).
- The mesh builds finishing, and the hologram limit path (see `specs/gman_think_engine.md`).

## In game
1. Place the chip, wait 3 s, `!gman auto rival`: dust clouds look as before, from the first impact.
2. `!gman prof 60` during a fight with the big moves. After 62 s: 4 chat lines and the file.
3. Send `garrysmod/data/sf_filedata/gman_prof.txt`.
