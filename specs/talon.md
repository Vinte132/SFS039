# Chip: talon — flying mech with a luxury lounge inside

New chip `chips/talon/talon.txt`. In-game copy: `garrysmod/data/starfall/talon_mech_v1.txt` (`--@name Talon Mech v1`).
Original design **inspired by** the user's reference image (`/home/vericry/Pictures/Screenshots/Screenshot_20261115_203251.png`
— look at it): do not copy any named game/film asset.

## User's words / answers
"Make new chip brand new mech, have internal luxury room inside the mech." Public server (1200 µs quota,
gm_graveltown). Pilot flies it; press E at the hatch to enter the room.

## What it does
A hovering black gunship-mech with two clawed arms. The owner flies it from a captain's chair **inside** a luxury
lounge. Anyone can press E on the hatch to enter the lounge; a door in the lounge takes them back out under the mech.

## Look (from the image)
- **Hull**: glossy black egg-shaped pod, wider at the front, smooth dome on top with a raised hatch/sensor block,
  silver-grey panel lines.
- **Face** (front-low): two large round **red glow eyes** (thrusters) side by side, a red LED dot strip above them,
  small red side lights, a chin nozzle with a red slot light underneath.
- **Arms**: one per side from the upper hull: shoulder joint → upper arm → forearm **pod** with a big red glowing
  ring at its front and a red LED panel on top → three long hanging **claw fingers**.
- **Palette**: black gloss + dark grey metal + silver edges + red emissive (`Color(255,40,30)`). Red lights glow
  (sprite/additive or fullbright material) and pulse slightly with throttle.
- Size: hull about 260 u wide × 300 u long × 170 u tall (tunable `scale`). Arms span about 700 u.

## Realm
shared. Server: physics base, flight, seat, enter/exit, room shell. Client: hull look (if client-side), lounge
mesh/decor (only for players inside, like Pocket Portal), camera, HUD.

## Reuse (read these first, do not reinvent)
- `chips/pocket_portal/pocket_portal.txt`: room hidden **under the sky** (server finds sky above the chip), invisible
  frozen plate shell (`models/hunter/plates/plate16x16.mdl`) for floor/walls, room drawn **only for players inside**
  (HUD connected), built in small CPU-safe steps, enter/exit flow.
- `chips/gman/gman.txt`: drive / seat / calcview chase camera, stale-entity guards in traces and net sends (a
  player leaving must never throw "Object no longer valid").

## Flight (owner in the captain's chair)
- The mech body = one physical base prop (invisible) + holograms parented to it. Base is moved by the chip each
  tick (frozen + setPos/setAngles, or physics with velocity — implementer picks what works on props; remember
  `Entity:setVelocity` does nothing on physics props, use the physobj).
- Controls: W/S forward/back, A/D strafe, SPACE up, CTRL down, mouse = yaw (and slight pitch tilt), SHIFT boost.
  Banks into turns, tilts forward when accelerating. Smooth acceleration/drag (tunable).
- Idle hover: gentle bob + slow sway when nobody flies; arms sway with lag behind the motion; claws open/close a
  little; eye glow brightness follows throttle.
- Collision: trace ahead/below; never fly into world geometry; keep ≥ `hoverHeight` above ground when low.
- Chase camera (calcview) behind/above the mech while seated; mouse wheel zoom; trace so the camera does not go
  through walls. HUD: speed, altitude, a small heading, "E: leave chair".

## Lounge (inside, pocket room under the sky)
- About 640 × 420 × 170 u. Pocket Portal approach: invisible plate shell, mesh/holo decor only for players inside.
- **Luxury look**: dark polished wood or black marble floor with a rug, leather sofas (U-shape) around a low glass
  table, a bar counter with bottles and stools, warm wall lights + soft ceiling cove light, wall panels in black
  with thin red accent strips (matches the hull), a few plants, art panels.
- **Panoramic front window**: shows the live view from the mech's face (render target camera at the eyes, low
  refresh rate, tunable). If the server forbids it, show a stylised sky gradient + "camera offline".
- **Captain's chair** (a real seat) facing the window. Owner sits → flies (camera switches to the chase cam).
  Others cannot fly (toast "Owner only").
- **Exit door** glowing red at the back: E → player is set down on the ground below the mech (trace; fall back to
  beside the chip).
- Players inside are safe from the outside world (they are physically in the pocket room).

## Enter
- E on the hatch (underside/rear of the hull, highlighted when looked at) → teleport into the lounge near the door.
- Chat: `/talon` for the owner = enter + sit in the chair. `/talon out` = leave.
- If the mech is removed or the chip ends, everyone inside is put back on the ground first (unless CFG says not).

## Limits (public server)
- CPU: average below the quota with the owner flying and 2 players inside (`cpu_profile: public`). Builds spread
  over frames like Pocket Portal.
- Holograms: exterior ≤ `CFG.maxHolos` (default 80); lounge decor uses meshes for the bulk, not hundreds of holos.
- Props: base + seat + shell plates only. Every model/material must exist (sfsim ASSET warnings = 0).
- Net: no per-tick net spam; use parented holos / entity positions; HUD data ≤ 10 Hz.

## Tunable CFG values (do NOT tune by reasoning; optimizer or sweep picks them)
| name | min | max | default |
|------|-----|-----|---------|
| scale | 0.6 | 1.6 | 1.0 |
| maxSpeed | 300 | 2000 | 900 |
| boostMul | 1.2 | 3 | 1.8 |
| accel | 0.5 | 6 | 2.5 |
| drag | 0.5 | 6 | 2 |
| hoverHeight | 60 | 400 | 160 |
| bankDeg | 0 | 35 | 18 |
| camDist | 300 | 1500 | 750 |
| windowFps | 2 | 30 | 10 |
| maxHolos | 40 | 150 | 80 |
| ejectOnRemove | bool | | true |

## Pass criteria (implementer writes these scores in scores/talon/ — needs internal names; all with
`cpu_profile: public`, real map from `scores/fidelity/public_template.json`)
- `spawn.json`: chip spawns → base + holos exist, ≤ maxHolos, 0 errors / warnings / ASSET warnings, hover height ok.
- `fly.json`: owner in chair, W 3 s then A 1 s then SPACE 1 s → moves forward, strafes, climbs; never inside world
  geometry; speed ≤ maxSpeed × boostMul; camera behind the mech.
- `enter_exit.json`: player 2 presses E on the hatch → inside the lounge (pos within the room box); E on the door →
  on the ground near the mech; 0 errors.
- `pilot_inside.json`: owner `/talon` → seated, flying works, owner's position stays inside the lounge while the
  mech moves 2000 u.
- `leave.json`: player 2 inside leaves the server mid-flight → 0 errors on every instance.
- `remove.json`: 2 players inside, chip removed → both on the ground (ejectOnRemove true; `removed` hook runs before
  asserts — see CLAUDE.md gotcha).
- `cpu.json`: owner flying + 2 inside for 20 s → average CPU < public quota.
- Fuzz (CLAUDE.md step): 60 s from spawn + fly + enter_exit.
- Visual check: render the exterior (front + 3/4) and the lounge with sfsim frames / meshview; compare with the
  reference image (silhouette: egg hull, two red eyes low-front, two arms with forearm pods and hanging claws).

## Out of scope
Weapons / combat, damage or health, multiple pilots, walking legs, other players flying it, saving the mech.
