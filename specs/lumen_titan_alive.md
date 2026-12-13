# Chip: lumen_titan (v10 "alive": rich behaviours and animation)

Chip: `chips/lumen_crawler/lumen_titan.txt` (v9 is saved as `lumen_titan_v9_backup.txt`; do not edit the backup).
Scores: `scores/lumen_titan/`. This is an UPGRADE: keep every v9 feature, command, scenario and number.

## What it does
The Titan gets a behaviour layer and an animation layer. Unmanned, it acts like a living machine: it breathes,
watches people, greets, stretches, shakes, drums its legs, scans, sleeps and wakes. Driven, its body and legs
react to motion: lean, bob, anticipation, air pose, landing squash. All motion is procedural (no keyframe data).

## Realm
shared (unchanged). The owner's client decides the behaviour; every client plays it.

## Hard constraints (read first)
- **The body is the server anchor prop.** Shell, cabin props, seats and the ramp ride on it. Body offsets
  (height, pitch, roll) must go through the owner state `ST` -> snapshot -> server, the same path as v9.
  Do not move holograms away from the anchor.
- **Unmanned rest height is `CFG.restH` with the ramp on the ground.** Expressive body motion is allowed only
  outside the calm zone (below). In the calm zone the body must be back at the v9 rest pose.
- **The Titan does not walk or turn by itself.** No autonomous locomotion (people may stand in the cabin).
- **No new holograms, props, net messages or hooks with per-frame cost.** Reuse the v9 leg, eye, iris and lens
  holograms. The snapshot may grow by at most 4 bytes (behaviour id, behaviour start time, flags).
- **CPU**: public profile (quota 1200 us, 66 tick). Measure v9 first with `scores/lumen_titan/full.json`
  and write the v9 and v10 numbers in `results/lumen_titan.json`. v10 steady-state peak (after the build) must
  be <= v9 + 10 points of quota, and the whole-run peak <= 60 %.
- Do not allocate tables, Vectors, Angles or closures per frame in the new code (v9 style: reuse).
- Per-client work stays behind the v9 distance LOD (`full`, `VIEW.d2`).

## Behaviours (unmanned). Name = the id used by `!mech do <name>` and `MECHBEH.seen`
Always-on layers (not in `seen`):
- **breathe**: slow height bob and a very small pitch. Deeper and slower when asleep.
- **eye life**: saccades (small fast eye jumps), blink (iris dims for ~0.12 s every 3-7 s), eye leads the body.

Discrete behaviours (one at a time, each 1.5-6 s, eased in and out, never the same one twice in a row):
| name | trigger | motion |
|------|---------|--------|
| watch | a person within `seeRange` (default state) | eye tracks; hull yaw-leans a few degrees toward the person |
| greet | a person enters `seeRange` (once per person per 60 s) | body rises, one front leg waves twice, iris flash, chirp |
| curious | a person stands still (< 30 u/s) for 4 s in view | nose dips toward them, small head roll, iris narrows |
| stretch | idle pick | cat stretch: nose down and tail up, then the reverse; legs spread |
| shake | idle pick, and always after wake | fast damped roll oscillation ~1.2 s, servo sound |
| drum | idle pick | leg taps travel as a wave leg 1 -> 6 |
| shift | idle pick | weight moves side to side; unloaded legs lift and re-plant |
| scan | idle pick, nobody in view | rises, eye sweeps ~180 deg, lens pulse |
| sleep | nobody within `seeRange` for `sleepAfter` s | belly down, eye dims to ~10 %, slow breathing, rare leg twitch |
| wake | a person enters `seeRange` while asleep | eye flickers on, body rises with a small overshoot, then shake |
| startle | chip/anchor takes damage, or a person closes at > 350 u/s inside 700 u | fast flinch back and down, eye bright, 0.8 s |

Idle picks are random with weights; the weight of a behaviour drops after it runs and recovers over ~40 s.

**Calm zone**: a person within `calmRange` of the hull centre, or anyone seated/inside the cabin, sets
`MECHBEH.calm = true`. In calm: body offsets blend to zero within 1 s (|pitch|,|roll| < 1 deg, |dz| < 4 u),
only watch, drum (front legs only), eye life and breathe (amplitude x 0.3) run, `!mech do` of a body behaviour
prints a refusal. The hatch/ramp and door values must equal v9 (`titan_park.json` still passes).

## Animation layer (driven and remote views)
- **lean**: pitch with forward acceleration, roll with sideways acceleration (spring-damped, clamped).
- **gait bob**: body height and roll follow the stepping leg group; amplitude scales with speed.
- **sprint / sneak**: sprint = longer lift, forward pitch; crouch = low, slow, higher careful knee lift.
- **leap**: while Space is held the body sinks (anticipation, deeper with charge); in the air the legs tuck,
  then reach for the ground before landing; on landing the body squashes and recovers with one overshoot.
- **foot plant**: step curve with a fast lift and a soft plant; a planted foot must not slide.
- **IK safety**: hip-to-ankle distance never exceeds the leg reach (no popped or stretched legs).
- Seated riders: lean and bob amplitudes use `riderScale` when the cabin count > 0.

## Inputs / outputs
- Chat (owner only): `!mech do <name>` start a behaviour now (refused in calm for body behaviours);
  `!mech mood` print the current behaviour. Existing commands unchanged.
- Snapshot: + behaviour id (u8), behaviour start (u16, 1/50 s wrapped), flags (u8: calm, asleep). No new messages.
- Probe contract (globals on every client; plain numbers/strings, updated in place):
  - `MECHBEH = { act = "watch", actT = <start time>, seen = { [name] = count }, calm = false, asleep = false }`
  - `MECHANIM = { dz = 0, pitch = 0, roll = 0, stretch = 0, slide = 0 }` : body offsets in units/degrees now;
    `stretch` = largest hip-to-ankle distance / reach this frame; `slide` = largest drift of a planted foot (u).
  Remote clients fill `MECHBEH` from the snapshot.

## Tunable CFG values (optimizer will search these)
| name | min | max | default |
|------|-----|-----|---------|
| breathAmp | 1 | 6 | 3 |
| breathRate | 0.15 | 0.6 | 0.3 |
| leanPitch | 0 | 6 | 3 |
| leanRoll | 0 | 6 | 3 |
| leanSpring | 4 | 20 | 10 |
| bobAmp | 0 | 8 | 3 |
| squash | 10 | 45 | 25 |
| squashSpring | 6 | 25 | 12 |
| riderScale | 0.1 | 0.6 | 0.3 |
Not tuned (fixed design values in CFG): `seeRange` 1400, `calmRange` 600, `sleepAfter` 45, `behaviours` true.
Tune score (`scores/lumen_titan/tune.json`): visible but smooth. Reward lean and squash that reach their
targets; penalise peak body jerk, any `stretch` > 1, any `slide` > 1 and CPU.

## Pass criteria (becomes the score function)
1. `idle_alive.json`: >= 4 different behaviours in 30 s of idle with a watcher; breathing range 1-8 u.
2. `each.json`: every discrete behaviour can be started with `!mech do` and ends by itself.
3. `sleep_wake.json`: asleep after `sleepAfter` alone; wakes (wake, then shake) when a person arrives.
4. `calm.json`: person at the ramp -> calm, body offsets ~0, stretch refused, hatch as v9.
5. `startle.json`: damage -> startle within 0.3 s.
6. `drive_anim.json`: forward lean on acceleration, squash on landing, back to neutral; `stretch` <= 1 always.
7. `remote.json`: the Viewer client shows the same behaviour as the Owner within 0.5 s.
8. `full.json` (public profile, gm_graveltown): 0 errors, 0 warnings, CPU limits above.
9. All v9 scenarios in `chips/lumen_crawler/titan_*.json` still pass unchanged.
10. `slide` <= 1 u and `stretch` <= 1.0 in every scenario.
You may fix scenario mechanics (probe prefix, event timing, the seated test copy via `mkdrive_titan.py`).
Do not weaken a threshold; if one cannot be met, report it.

## Out of scope
- Autonomous walking, turning, following or patrol.
- New models, holograms, meshes, sounds files, HUD changes, cabin changes.
- Keyframe/animation data tables, a generic animation engine, per-behaviour net messages.
- Changes to `lumen_crawler_mech.txt` (the small Crawler) or to any backup file.
