# G-Man Ascendant v28.1: think_engine for the one-time builds

## What it does
`chips/gman_ascendant/gman_v28_1.txt` = v28.0 + the think_engine pacer (`specs/think_engine.md`), inline as `Z.TE`.
The start-up builds are jobs of that one pacer and stop at one per-frame CPU cap (`CFG.buildBudget`, 0.25 of the
limit, the value the mesh builds already used). Play and looks are unchanged. Built by
`scores/gman_ascendant/patch_v28_1.py` from `gman_v28_0.txt` + `te_core.txt` (every edit must match once).
All numbers are from sfsim, `cpu_profile` public. Nothing was run in game.

## Phase 0: where v28.0 spends its think time (public profile, 3 players, autopilot rival fight)
Per-subsystem self time, spectator client, about 705 us per frame in total:
beamFx 109, update 85, rivalPose 77, animate 49, projUpdate 48, remoteUpdate 38, rivalRoot 28, events 26, auras 25.
None is a loop over many equal items. They are per-frame pose and effect maths. The pacer does not apply to them.

Single calls over 1.2 ms (spectator):
| when | what | us |
|---|---|---|
| first 9 frames after the chip starts | fxBuild 2700 + battle build 2100 in the same frame | about 4800 a frame |
| first frame | gmBuild | 2600 to 3300 |
| fight | blastStep | 5800 to 9200 |
| fight | checkEvents | 4000 to 8700 |
| fight | beamFx | up to 15300 |
| fight | projUpdate | up to 5300 |

Gate from the plan: loops and one-off builds are far below 15 % of the average frame cost. So phase 2
(background jobs, skipping unchanged writes) is not justified by the average. The fight bursts above are the
larger target: see "Next".

## te_core (`chips/gman_ascendant/te_core.txt`): think_engine changed for a single-file chip
| change | why | proof |
|---|---|---|
| no hook; `TE.tick(cap)` | the chip calls it from its own think hook; a fixed place in the frame | all tests below run it this way |
| a job error removes the job and calls `TE.onError` | in think_engine it stops the whole chip (`think_engine_err.txt`: chip dead at tick 50) | `te_core_test`: errA stops at 50, errB runs every tick, onError once |
| `job.min` = units that run every tick even past the cap | the cap is on the whole frame. Without it a busy frame gives a build no turn at all (v28.0 always did one mesh step a frame) | `te_core_test`: `late` (no min) 0 units, `floor` (min 2) 2 a tick, behind a job that fills the cap |
| `TE.has`, `TE.over` | the chip adds each job once; the mesh build slices its own work | used by the chip |
| setPos queue and `TE.config` removed | not used by the chip | - |

The plan said "tick after the per-frame systems". It runs first in the frame instead, where the builds ran before:
after the per-frame systems a heavy frame would leave the builds only their `min`.

## Jobs in the chip
| job | units | was |
|---|---|---|
| holo build | up to 8 a frame, 1 hologram each (the beams are one unit), min 1 | 8 chunks a frame, whatever the frame cost |
| battle build | up to 6 a frame, min 1 | 6 a frame, whatever the frame cost |
| ronin mesh build | 1 slice a frame: resumes until the cap, min 1 | same loop, own cap check |
| meshy fx build | same | same |
Each unit still runs through `Z.run`, so a failing build pauses and retries as before.

## Results
Start-up builds, first 120 frames of a joining client, 5 runs each (`join_build.json` + a frame probe):
| | frames over 3 ms | frames over 4 ms | average frame |
|---|---|---|---|
| v28.0 | 8 (one run 9) | 8 | 739 to 869 us |
| v28.1 | 2 | 1 | 653 to 877 us |
The frames left are the chip's own load (main chunk) and gmBuild, which is one call.

- `fight_public.json` (60 s, 3 players, one joins late): v28.1 PASS, 0 errors, 0 subsystem faults, 390 holograms
  (same as v28.0), same state on owner and spectators at 30 s as v28.0. Average think 683 to 715 us (v28.0 663 to 693):
  no change above noise.
- `te_core_edge.json`, `te_core_test.json` (client realm): PASS.
- Fuzz 90 s from `fuzz_seed.json`, rules `fuzz_rules.json`: 108 runs, 0 fails, 68 % of chip lines reached.
- Lint (`te_lint.py`): parse ok; the only new warning is the test global `GMAN_TE`.
- LuaJIT compiles the full file (6.0 MB). The mesh data is byte-identical to v28.0.

## Not tested
- The Ronin mesh and Meshy effects builds finishing. sfsim cannot load a 6 MB chip (2 MB limit), and with the limit
  raised in a local copy it reports the packed data as damaged for v28.0 and v28.1 alike. Only the failure path ran.
- Out of holograms (`FX.waitT`, retry once a second): sfsim ignored a hologram limit. From the code only.
- Real frame cost. Particles, bone posing, mesh drawing and sound are no-ops in sfsim.

## In game
1. Place the chip. The effects, the beams and the Ronin mesh appear as before (the mesh may take a moment longer).
2. `!gman auto rival`: the rival's visuals and all effects are there. DEL > System shows no failed job.
3. A second player joins during a fight: he sees the same as before.

## Next (needs a yes)
The fight bursts are single frames of 5 to 15 ms on a 6 ms spectator limit: blastStep, checkEvents, beamFx,
projUpdate. If they are loops that start many effects in one frame, they are think_engine's kind of work: start
them over 2 to 4 frames under the cap.
