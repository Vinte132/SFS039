# Chip: mech — very simple walking mech

New chip `chips/mech/mech.txt` (`--@name Simple Mech`). Bundle: `bundles/mech.txt`.

## User's words
"Make a very simple mech." Public server (1200 µs quota, gm_graveltown) is the target profile.

## What it does
A small two-legged walker made of holograms with an open pilot seat on top. Anyone sits in the seat (E);
W/S walk forward/back, A/D turn. The legs swing in a simple walk cycle while moving and stand still when idle.
E leaves the seat (default vehicle exit).

## Realm
server only (holograms + seat are server-side; no client code needed).

## Build
- Root = one seat `prop_vehicle_prisoner_pod` (`models/nova/airboat_seat.mdl` or the standard pod), spawned at the
  chip, **frozen**, not solid to the world trace. The chip moves it each tick with `setPos`/`setAngles`
  (do not use physics velocity).
- Holograms parented to the seat (≤ 12 total): torso box under the seat, small "head"/front plate with one
  glowing eye, two legs (thigh + shin + foot each, hip pivot holograms so a leg rotates about its hip),
  optional two short arm stubs. Plain grey metal + one bright eye colour. Size: about 120 u tall at the seat.
- Seat sits on top of the torso so the pilot sees out (no custom camera).

## Walking (driver in seat)
- Read the driver's keys (W/S/A/D) server-side each tick.
- Move along the seat's forward at `walkSpeed`, turn at `turnSpeed` deg/s. Smooth start/stop (`accel`).
- Ground: trace down from above the new position; keep the feet on the ground (body height above ground = fixed).
  Do not walk into walls: trace forward, stop if blocked.
- Leg cycle: phase advances with distance walked (`stepRate` cycles per 100 u); hips swing ±`stride` deg,
  left and right opposite; knees bend a little on the forward swing. Idle → legs ease back to straight.
- No driver → mech stands still.

## State to expose (for sims)
Global table `MECHX` with `MECHX.seat` (entity), `MECHX.S = { pos = Vector, yaw = number, speed = number,
phase = number, hipL = number, hipR = number, holos = number, gnd = number }` (`gnd` = ground z under the mech). Do not name it `S`/`M` alone.

## Tunable CFG values (optimizer will search these)
| name | min | max | default |
|------|-----|-----|---------|
| walkSpeed | 60 | 300 | 140 |
| turnSpeed | 30 | 150 | 70 |
| accel | 1 | 10 | 4 |
| stride | 10 | 45 | 25 |
| stepRate | 0.3 | 2 | 0.8 |

## Pass criteria (scores/mech/*.json)
- spawn: ≤ 12 holograms + 1 seat, 0 errors, 0 warnings.
- walk: driver holds W 3 s → moves > 250 u forward; body stays within 10 u of ground height; hips swing
  (max |hipL| > 10°), hipL and hipR opposite sign while walking.
- turn: driver holds A 2 s → yaw changes > 60°; position moves < 40 u.
- idle: no driver → position constant, hips return to < 2° within 2 s after stopping.
- cpu: public profile, walking, CPU < 40 % of quota.
- full: all of the above in one run.

## Out of scope
Weapons, jumping, flying, custom camera/HUD, net messages, client code, damage, sounds, multiple seats.
