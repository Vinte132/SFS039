# Chip: mocap (BVH playback on a hologram skeleton)

## What it does
Plays a motion-capture clip on a box-hologram skeleton standing on the chip. Clips come from
RGB MoCap (https://github.com/toyxyz/toyxyz_RGBMocap) as BVH and are baked offline by
`chips/mocap/bvh2sf.py` into a Lua data file. No live streaming (SF http/sockets are restricted).

## Realm
client (`--@client`). Every client plays the same clip locally: no net, no server holograms.

## Pipeline
1. RGB MoCap → export BVH (22 joints, Y-up, cm, channels ZXY).
2. `python3 chips/mocap/bvh2sf.py clip.bvh --fps 15 --smooth 0` → `chips/mocap/clips/<name>.txt`
   - forward kinematics, cm → GMod units (1 u = 1.905 cm), Y-up → Z-up
   - lowest point of the clip on the floor, root starts at the chip
   - optional zero-lag smoothing (centered moving average) before resampling
   - prints decimation error (vs the full-rate clip) and data size
3. `--bundle` writes `bundles/mocap.txt` (chip + data in one file, ready to paste).

## Inputs / outputs
- None (no wire, no net, no commands).

## Tunable CFG values
| name | min | max | default |
|------|-----|-----|---------|
| speed | 0.25 | 2 | 1 |
| yaw | -180 | 180 | 0 |
| thick | 1 | 4 | 2.5 |
| height | -50 | 50 | 0 |

These are user choices, not optimizer targets. Clip quality (fps, smoothing) is tuned offline by
the converter, where smoothing can be centered (zero lag) and costs no chip CPU.

## Pass criteria
- 0 errors, 0 warnings.
- 21 client holograms (one per bone), never more.
- Bones follow the clip: every bone hologram center is within 1 u of the clip's interpolated
  bone midpoint at the end of the run.
- No floor clipping: lowest bone end ≥ chip z − 0.5 u over the run.
- CPU peak < 50 % on the public profile (quota 1200 µs, owner client).

## Out of scope
- Live streaming, posing real player models (`manipulateBoneAngles` is rate-limited on server and
  only stored, not posed, in sfsim), retargeting to ValveBiped, foot locking, root motion beyond the clip.
