# G-Man Ascendant v28.4: HUD cells and mesh cells

## What it does
`chips/gman_ascendant/gman_v28_4.txt` = v28.3 + two cell systems. Built by `scores/gman_ascendant/patch_v28_4.py`
from `gman_v28_3.txt` (every edit must match once). All numbers are from sfsim, `cpu_profile` public. Nothing was run in game.

## Where the owner's fight frame goes (v28.3, 40 s rival fight, own profiler)
hud 677 us, animate 294, beamFx 109, rollStep 107, 44 smaller parts about 925. HUD by part: fighter bars 140,
controls panel 137 to 144, speed panel 71, lock-on 49, the rest under 30 each.

## HUD cells (`Z.HC`)
A panel with a fixed layout is painted into its own render target and then drawn as one textured rectangle.
It is painted again when one of the values that decide its pixels changes (`sig`), and once every `CFG.hudCellHeal`
seconds. The same function paints the cell and draws the panel directly. Direct drawing is used before the first
paint, with `CFG.hudCells = false`, and for good after a failed target or paint.
- Cells: the speed panel and the controls panel (their values change 10 times a second at most).
- Not cells: the fighter bars. Their values (ki, the white damage bar, the power level text) change every frame;
  as cells they were painted 1000 to 2400 times in 3420 frames and cost as much as before. Removed.
- The paint runs in the render-target hook, before the HUD of the same frame: a change shows one frame late.
- Blend: paint with separate alpha (the chip's `Z.dBlend`), draw with ONE / ONE_MINUS_SRC_ALPHA (colour times alpha).

## Mesh cells (`Z.CS`)
The dust rolls and the 3D puffs were two loops with their own rules (rolls every frame; puffs every frame for 1 s,
then one frame in three). They are now one stepper: a cell is posed every frame for `CFG.cellFresh` seconds, then it
takes turns under a second Dynamic Think core (`Z.CS.K`, made by `Z.coreNew`, one copy of the code): `CFG.cellHz`
visits a second per cell by viewer distance, a deadline (0.35 ms a frame at most), a hold under load, and the pose
taken at the core's lead time. A value is sent to the game only when it moved by more than `CFG.cellEps`.
End of life is checked every frame.

## Results
Owner, `fight_public.json`, 3 runs each, us per frame:
| | drawhud | render-target hook | both |
|---|---|---|---|
| v28.3 | 508, 582, 526 | 26, 29, 39 | 534 to 611 |
| v28.4 | 378, 322, 384 | 76, 77, 73 | 399 to 457 |
About 135 us a frame less, of about 1850 (7 %). 506 to 533 paints and 5876 draws in 3420 frames.
HUD picture at t = 16 s (`capture`): v28.3 and v28.4 are the same pixel for pixel in sfsim.

Dust, a scenario that makes 12 puffs and 2 clouds every 2 s for 14 s (`cells_dust.json`), values sent to the game:
| | 60 fps | 144 fps |
|---|---|---|
| v28.3 | 23439 | 53216 |
| v28.4 | 13333 | 22606 |
43 % and 58 % fewer. With about 30 clouds at once the core's 0.35 ms deadline, not the rate, sets the visits.
Poses of 6 puffs at two times: within 0.8 u and 1.5 % of size of v28.3.
Think time in that scenario: no change above noise (the sim's cost of a hologram write is small).

- `join_build`, `fight_public` (state at 30 s equal to v28.3, 389 to 390 holograms), `cells_dust`, `cells_fight`,
  `dt_core_test`, `te_core_test`, `te_core_edge`: PASS.
- Fuzz 90 s (seeds + `cells_dust.json`): 85 runs, 0 fails, 69.6 % of lines.
- The packed mesh data is byte-identical to v28.3.

## Not tested
- The look of the cells in the game: text edges and the see-through panel background through a render target
  (the blend is right on paper and equal in sfsim; sfsim is not the game's renderer). Sharpness of a 1:1 draw.
- The dust rolls as cells: sfsim did not make roll or dome clouds (only puffs ran).
- Real cost of a hologram write and of a render-target paint. The gain in game can be larger or smaller.
- In the normal fight scenario the viewer is too far for 3D puffs: the mesh cells did little there.

## In game
1. Board him. The speed panel (bottom left) and the controls panel (bottom right) must look as in v28.3: same
   sharp text, same see-through dark background. If not: `CFG.hudCells = false` and report what differs.
2. Fly: the speed number and the altitude follow as before.
3. Slam the ground near you: the dust clouds roll out and hang as before, with no jumps.
4. `!gman prof 60` in a fight: the `cells` line shows paints, draws, visits and writes.
