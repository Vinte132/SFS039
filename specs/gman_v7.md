# Chip: gman_v7 — G-Man Ascendant v7: smoother animation, stronger style, lower CPU

User's words: "Upgrade gman ronan for peak performance and style looks and animations".
Start: `cp chips/gman/gman.txt chips/gman/gman_v7.txt`. **Never edit v6** (`chips/gman/gman.txt`, `bundles/gman.txt`).
Bump `--@name` / header to v7 and document the changes there. Bundle = plain copy to `bundles/gman_v7.txt`.

## Running the simulator (user's decision, 2026-12-22)
Do not use the "writer's sim" story: no `story` commands, no story file, do not read or follow `references/writers-sim.md`.
Run every sfsim command with `--no-story`. Report results as a plain summary: what was done, test output, what is left.

## Realm
shared, as v6. Everything here is **client-side only and derived from the existing state + event counters**.
Server code and the net format do not change. Every viewer must see every animation (not only the owner).

## Hard rules
- Controls, powers, damage, aim, movement speeds, hit timing (contact at 65 ms), PvE policy: unchanged.
- Lua's 200-locals limit: v6 has 173 top-level locals. Put new state in existing tables (`AN`, `BEAM`, `HS`, ...) or one new `STY` table.
- No NaN ever reaches a bone, position or angle. Frame-rate independent (use dt, not per-frame constants).
- Delete replaced code. Add nothing that is not listed here.
- Probes the scores read, so keep these names: `GMAN` (=ST), `GMAN_AN` (=AN), `AN.applied[bone]={p,y,r}`, `AN.W`, `AN.rv`, `AN.ra`,
  `AN.poseMode`. New: `AN.windup` (0..1), `AN.rollA` (deg), `AN.bob` (u), `AN.tiltX/tiltY` (smoothed lean vector),
  `AN.eyeK` (eye scale), `HS.helpA` (help panel alpha 0..1; keep `HS` a top-level local).

## Bone axes (proved from the pose tables; bone index = BONES order)
Spine 1, Spine1 2, Spine2 3, Head1 5, R_Clavicle 6, R_UpperArm 7, R_Forearm 8, L_Clavicle 10, L_UpperArm 11, L_Forearm 12,
R_Thigh 14, R_Calf 15, L_Thigh 17, L_Calf 18.
- Spine bones: y + = bend forward. r + = twist left (right shoulder forward, as in punchR); r - = twist right.
- Thigh: y - = leg raised forward. Calf: y + = knee bends. Head: y + = looks up (existing head code handles it).
- Other axes: unknown sign. Do not use them for anything where direction matters.

## A. Animation
A0. **Additive layer.** After the pose blend and before `setManip`, bones can get a small extra rotation: `add(b, p, y, r)` accumulates
    Euler degrees in a reused table; apply once per bone as `q = q * a2q(p, y, r)`. Skip bones with none. Works in pose mode and sequence mode;
    bones must return to exactly 0 (and be cleared) when a layer ends in sequence mode, like the current head code.
A1. **Haymaker windup** (v6 shows no pose while charging). `AN.windup` eases toward `ST.pcharge` (rate ~14). The arm that throws next
    is cocked: `over()` with the *opposite* side's punch overlay (its other arm is the cocked guard), weight 0.9*windup; plus twist away:
    Spine1 and Spine2 r = -side * (10, 20) * windup (side = +1 right), knees soften in sequence mode only if cheap. Above 0.8 charge add a
    tremble (~1 deg, ~18 Hz) on Spine2. On release it hands over to the punch with no jump (windup decays while the punch weight rises).
A2. **Punch follow-through.** Attack stays v6 (peak at 0.066 s). Add torso drive: Spine1 r = +side*(6+12k)*pw. Recovery lasts
    0.24 s for a jab, up to 0.55 s for a haymaker, with a small damped overshoot past neutral in the twist (about -15 %), then settles to 0.
A3. **Superhero landing / slam.** Replace the single blend rate (9) by a per-pose rate: into land/slam fast (`snapRate` 26), into charge 14,
    everything else 9, getting up from land/slam slow (`riseRate` 5). Landing must never leave the pose early (keep v6 hold times).
A4. **Take-off.** For 0.35 s after `takeN` in flight: target pose mix cruise 0.75 / hover 0.25 (one arm up), so he launches fist first.
A5. **Hover life.** In M_FLY below ~300 u/s, weight (1 - AN.fly): body bobs `hoverBob` u at ~0.35 Hz (render position only, never ST),
    thighs/calves y drift +-3/4 deg out of phase left/right, Spine2 y +-1.5 deg breathing.
A6. **Momentum lean.** Smoothed horizontal acceleration (from ST velocity change, clamped; ignore teleports, combo and frames where the
    velocity jumps > 6000 u/s) tilts the body's up vector in M_FLY: leans into speeding up (<= 14 deg) and rears back when braking
    (<= `flareMax` 30 deg). Smooth rate ~6. Must return to upright within ~1 s of steady speed.
A7. **Corner lean.** On foot above 300 u/s, roll into turns like the flight bank at half strength.
A8. **Hypersonic corkscrew.** On `boomN` while flying (AN.fly > 0.8), one full 360 deg roll about the flight axis over `rollTime` 0.7 s,
    smoothstep, added to RA.r. Not during a K combo dash or within 1 s of a punch (use event times all viewers have). `AN.rollA` goes 0 -> 360 -> 0.
A9. **Standing life.** In sequence mode, idle, viewer closer than 900 u: breathing on Spine2/Spine1 y (+-1.2 / 0.6 deg, ~0.25 Hz).
    After standing still 6 s, every 14-26 s play his real tie-adjust once: sequence `tiefidget` (add to SEQ_NAMES; name NOT proven by
    our data, so if `lookupSequence` fails the feature is simply off), cancelled by any movement / event / boarding.
A10. **Eyes.** Halo and core size follow `AN.eyeK` = 1 + 0.7*beam + 0.9*pcharge (rate ~12); random blink every 4-7 s: the eyes dim for 0.12 s
    (not while beaming). Only call setSize/setColor when the value really changed.

## B. Style
B1. **HUD redesign**, same information: slim dark-glass panels, one ice-blue accent, big speed number, thin Mach bar with a Mach 1 tick, mode label,
    altitude. The key-help panel shows for `helpTime` 12 s after boarding, then fades out over 1 s (`HS.helpA`), and returns at the next boarding;
    altitude/view text then lives in the main panel. Crosshair: small dot + 4 ticks that spread with speed and close in with haymaker charge.
    Keep lock brackets, notices, debug readout, HOLDING text, contact/boom/blink flashes. No text overlap or off-screen at 1280x720 and up.
B2. **Blink "door of light"** (his HL2 signature): on teleport a tall, thin, plain white, unlit slab (~46 x 2 x 92 u, `hq_rcube`) opens at the departure and
    the arrival point (width 0 -> full in 0.09 s, holds 0.16 s, closes in 0.12 s), facing his yaw. 2 reused holograms, hidden otherwise.
    Keep the glow/ring; drop the black smoke puffs.
B3. **Fist trail**: during a punch with k > 0.2, from throw to contact, up to 4 glow sprites along the real fist bone path (uses `pEmit`/`fxN`).

## C. Performance (must beat v6 with all of the above on)
Measured v6 hot spots on the public profile: owner `drawhud` 205-277 us, `think` 252-437 us avg.
C1. HUD: no per-frame tables, closures, `string.format` or trig that can be precomputed (speed-line directions, brackets); strings at 10 Hz.
C2. `animate`: no closure per frame; loop only over poses with weight > 0; skip bone work when nothing moved; `setManip` threshold grows
    with viewer distance (0.25 deg near, 0.6 beyond 1200 u, 1.5 beyond 3000 u). The A5/A9 layers are off beyond 1500 u.
C3. Hologram setters (`setColor` is the most expensive, ~7 us): beams only when the colour changes; ghosts in ~10 alpha steps.
C4. Reuse scratch Vector/Color objects in `pAdd`, `pEmit`, lights and beams (SF copies arguments, safe). No `ipairs({22,60})`-style tables per frame.
C5. Hidden costs: do not run beam/trail/vapor/wind math when their gate (beam off, slow) is closed.
Quality must not drop: same particle counts near the viewer at the same QUAL.

## Tunable CFG values
| name | min | max | default |
|------|-----|-----|---------|
| snapRate | 14 | 40 | 26 |
| riseRate | 3 | 9 | 5 |
| hoverBob | 1 | 4 | 2.2 |
| flareMax | 10 | 40 | 30 |
| rollTime | 0.5 | 1.0 | 0.7 |
| helpTime | 5 | 30 | 12 |
These are taste values: keep defaults, the optimizer has nothing real to score them on.

## Pass criteria
- `scores/gman_v7/anim_*.json` and `hud.json` pass (they fail on v6), 0 errors, 0 warnings.
- Every v6 regression in `scores/gman/*.json` and `chips/gman/*.json` passes on v7.
- `python3 scores/gman_v7/bench.py chips/gman/gman.txt chips/gman/gman_v7.txt 5`: owner client at least 20 % lower in fight, fly and run;
  viewer client not higher than v6 in fight, fly and run, and no more than +10 % in idle. Run it alone (nothing else using the CPU).
- Hologram peak <= 47 (v6: 45). CPU peak < 15 % on the public profile.
- Fuzz 60 s on 2 seeds (anim_fly, bench_fight): 0 real fails.

## Out of scope
New powers, server changes, net format, sfsim changes, capes/props/model swaps, new sounds.
