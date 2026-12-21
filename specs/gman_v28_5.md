# G-Man Ascendant v28.5: pose route

## What it does
`chips/gman_ascendant/gman_v28_5.txt` = v28.4 + the pose route. Built by `scores/gman_ascendant/patch_v28_5.py` from
`gman_v28_4.txt` (every edit must match once). Numbers are from sfsim, `cpu_profile` public. Nothing was run in game.

## What was measured first (v28.4, owner, `fight_public.json`, own time of `animate`, us per call)
head aim 15, pose blend or sequence 98 to 122, overlays 27 to 34, idle layer 8, flow 8, gait + v26 layers 61 to 72
(counted as their own subsystems), bones to the game 59 to 62, fingers 8, root 30 to 32.
The body animation was already data-driven: 25 poses stored as quaternions, a cached blend, a change signature, a
0.25 degree limit before a bone is sent, and the game's own sequences on the ground. It is a blend of about 10
weights that change all the time, so "every frame of every animation, precomputed" does not apply to it.
One loop did not fit that: for each of 19 bones it walked all 25 pose names to find the 2 or 3 with weight
(2031 of 2832 frames blended, 2.33 poses with weight on average: 475 steps for about 44 that do work).

## The change (`Z.PR`)
- At start: every pose quaternion in one flat table (25 x 19 x 4 numbers) and the pose metrics in another.
- Each frame: `Z.PR.route(AN.W)` finds the poses with weight once. The blend reads only those, per bone, from the
  flat table. The pose metrics loop in the root step uses the same route.
- Same arithmetic, same order. Checked outside the chip on 20 000 random weight sets (380 000 bone blends, the 11
  poses of the literal table): largest difference 0.

## Results
| | pose blend or sequence | root step |
|---|---|---|
| v28.4 | 110, 108 us | 31, 30 us |
| v28.5 | 71, 65 us | 27, 27 us |
About 44 us a frame less (the blend stage 38 % less; about 2.5 % of the owner's 1750 us frame).
- `join_build`, `fight_public` (state at 30 s equal to v28.4, 390 holograms), `cells_dust`, `cells_fight`: PASS.
- Fuzz 75 s: 0 fails, 67.7 % of lines. The packed mesh data is byte-identical to v28.4.

## Not tested
- In game. With the Ronin built, the same blend runs (the hidden rig is still posed); the cost of sending a bone can differ.
- Not done here: the calibration at spawn that would give the schedulers (dt_core, mu_core) numbers measured on the player's own game.

## In game
1. Fly, boost, land, slam, charge: the body moves between poses as in v28.4, with no snap.
2. `!gman prof 60`: the `pose_route` line shows frames and poses read (about 2 to 3 per frame, of 25).
