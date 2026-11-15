# Map geometry (2026-11-15)

Source: `sfsim_dump_sv map` → brush faces (1641 solid, 1265 sky) → `sfsim.py import-dump` → `gamedata/map_gm_flatgrass.tri` (6605 triangles).
Engine: `engine/worldmesh.lua` (2D grid, 512 u cells). Turn on per scenario:

```json
"world": {"map": "gm_flatgrass"}                       // ground at (0,0) becomes z = 0 (old scenarios keep working)
"world": {"map": "gm_flatgrass", "map_offset": 0}      // real game coordinates (z = -12288 on the spawn platform)
```

Used by: trace.line / trace.hull (walls, ground, sky with HitSky), ground under props and NPCs (ledges, pits),
prop sweep against walls (no tunnelling), Entity:isOnGround.

gm_flatgrass layout: the spawn area is a raised platform (z -12288); about 400–1700 u from (0,0) it drops 512 u
to the main floor (z -12800); sky walls at ±15360.

| Check (`chips/fidelity_probes/map_probe.txt`) | Result |
|---|---|
| User's game (singleplayer), chip at (-669, -333): 324 ground heights | 324/324 match (within 1 u) |
| User's game: 16 wall distances | all within 0.1 u |
| Local server, chip at (0, 0) | 320/324 ground heights (the rest: harness chip is not solid) |
| Cube sliding off the 512 u ledge (physics_probe "ledge") | path within 0.5 u until landing; final x 770 vs 811 (game bounces more) |

Trace rules found on the way:
- Brush-only masks (MASK_SOLID_BRUSHONLY …) pass through players and NPCs but hit props (a placed chip is hit).
- Landing removes sideways speed: dv_side = 0.55 · mu · dv_down (impacts > 50 u/s only).

Limits: hull traces use the box corner per face (exact for big faces, misses box-vs-edge contacts);
props collide with the map by their centre column (ground) and an upright box (walls), no rotation.
Map entities (doors, func_brush) and static props are not in the dump yet.

## gm_graveltown (the public server's map), 2026-11-15

Map file: the user's Workshop download 3701895777 (`gm_graveltown.bsp`), extracted to the local server's `maps/`.
Dumped on the local server (`changelevel gm_graveltown`, `sfsim_dump_sv map staticmodels brushents`, back to flatgrass).

| Layer | Source | Size |
|---|---|---|
| brush faces + sky | dump `map` | 89 038 triangles |
| displacement terrain | dump `map` height grid (64 u, up to 4 layers) | 489 × 489 |
| static props | BSP `sprp` lump (`tools/bsp_props.py`) + physics meshes (`PhysObj:GetMeshConvexes`) | 2370 colliding props on 185 models, instanced |
| brush entities | dump `brushents` (doors, func_breakable, buttons; triggers skipped) | 198 entities |

Rules measured on the way: a VPhysics static prop without a physics mesh (e.g. hedgerows) does not block
traces; one with a mesh (trees: trunk only) does; model bounding boxes are far too big for foliage.

| Check (`map_probe.txt` on the public server, chip at (-2617, -13294, -263.7)) | Result |
|---|---|
| 324 ground heights | 319 / 324 (2 terrain points off 4–14 u from the 64 u grid; 3 where the game trace starts in solid) |
| 16 wall distances | 16 / 16 within 0.1 u |

Commands: `sfsim.py import-dump` (map, terrain), `sfsim.py import-props <map.bsp>` (static props, brush entities).
Scenario template: `scores/fidelity/public_template.json` (public CPU profile + gm_graveltown in game coordinates).
Load time: ~0.9 s per sfsim process, ~45 ms per run after that, ~170 MB.
