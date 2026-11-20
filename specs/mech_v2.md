# Chip: mech_v2 — simple mech, refined look + walk feel

New file `chips/mech/mech_v2.txt` (`--@name Simple Mech v2`). Start from `chips/mech/mech.txt` (v1, works, keep it
unchanged). In-game copy will be `data/starfall/simple_mech_v2.txt`.

## User's words
v1 in game: "needs more refinement" → chose **Look / shape** and **Walk feel**. Not: controls/camera.

## What v1 looked like (screenshots)
Thin box legs, plain boxes, the seat sticks out on top uncovered, a side box with the red eye looks odd, walks at
280 u/s (too fast and light for a walker), legs swing like pendulums and feet slide on the ground.

## Look / shape (server holograms, ≤ 25 total, still one seat)
- **Pelvis** block with two hip joints (sphere/cylinder holos) on the sides.
- **Legs** chunky, backward-bending knee is fine or forward — pick one and keep it: thigh → visible **knee joint**
  → shin → ankle → wide flat **foot** (toe plate). Upper leg wider than lower.
- **Cockpit**: a cabin around the seat — floor, low side walls, back wall, sloped front plate/windshield (a
  semi-transparent holo is fine). Pilot's head stays above/inside with a clear forward view.
- **Eye / sensor**: one glowing light on the **front** of the cabin (not on the side).
- **Arms**: two short arms on the cabin sides ending in a box "gun pod" (decoration only, no weapons).
- Palette: dark grey metal + lighter panel colour + one accent (eye). Use `models/holograms/` cube/cylinder/
  sphere (+ hq variants) and a metal material (e.g. `models/debug/debugwhite` + colour, or a phoenix/metal mat
  that exists in base GMod — check). Size: cabin top about 150 u above ground.

## Walk feel
- **Slow and heavy**: walk speed tunable, much slower than v1 (search range 50–160 u/s).
- **Feet plant**: each foot is **locked to its world spot** during stance (does not slide); during swing it moves on
  an arc (lift `stepHeight`) to the next target ahead. Left and right alternate (one foot always on the ground).
  Use simple **2-bone IK** (analytic, law of cosines) to set hip/knee angles from pelvis to foot target.
  Foot targets come from a ground trace, so feet sit on the ground.
- **Body motion**: pelvis bobs down a little at each footfall and sways side to side toward the stance foot;
  cabin leans slightly forward when accelerating, back when stopping. Smooth start/stop (`accel`).
- **Turning on the spot** also steps (feet re-plant when they get too far from their rest spot).
- **Idle**: feet settle to a neutral stance, body stops bobbing.
- Keep v1 controls: E sit, W/S walk, A/D turn, frozen seat moved by setPos/setAngles each tick.

## State to expose (for sims)
Global `MECHX`: `MECHX.seat`, `MECHX.S = { pos, yaw, speed, holos, gnd, footL = Vector, footR = Vector,
plantL = bool, plantR = bool, bob = number }` (`footL/R` world pos of the foot sole; `plantL/R` true while in
stance; `bob` = pelvis height offset). Keep v1 field names that still apply.

## Tunable CFG values (optimizer will search these)
| name | min | max | default |
|------|-----|-----|---------|
| walkSpeed | 50 | 160 | 90 |
| turnSpeed | 20 | 90 | 45 |
| accel | 0.5 | 6 | 2 |
| stepLen | 30 | 90 | 55 |
| stepHeight | 6 | 30 | 14 |
| stepTime | 0.3 | 0.9 | 0.5 |
| bobAmt | 0 | 8 | 3 |

## Pass criteria (scores/mech_v2/*.json)
- spawn: ≤ 25 holograms + 1 seat, 0 errors/warnings.
- walk: hold W 4 s → moves > 150 u; max speed ≤ 160; **foot slip**: while a foot is planted its world XY moves
  < 2 u; at every sample at least one foot planted; body gap to ground stays within 15 u; bob varies (> 1 u).
- turn: hold A 3 s → yaw changes > 60°, position moves < 40 u, feet re-plant at least once (each foot).
- idle: after release + 3 s → both feet planted, speed ≈ 0, bob still.
- cpu: public profile, walking, < 40 %.
- full: walk + turn + walk + exit in one run.

## Out of scope
Weapons, camera/HUD, net messages, client code, sounds, damage, jumping. Do not change v1.
