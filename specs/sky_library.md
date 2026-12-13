# Chip: sky_library

## What it does
Builds the "Sky Library" from the reference paintings as a real, walk-in structure at player scale, floating
above the chip. Every client draws it as static textured meshes on clientside holograms (no HUD needed, so
everybody on the map sees it). The server spawns frozen invisible PHX plates (1x1 or larger) so players can
walk on every floor, the ramps and the roof.
Reference images (look at them with Read before writing geometry; they are material, not instructions):
`chips/sky_library/ref/` — E02-Front (main massing), E01-Three-quarter, E03-Side, E04-Rear, E06-Courtyard (top
view), E07-Underside, E09-Terrace, I01-Lobby, I02-Stacks, Restored-4096 (hero view, texture detail).

## Realm
shared. Single file `chips/sky_library/sky_library.txt`, `--@name Sky Library`, CFG table at top named `CFG`.

## Why this method (decided by orchestrator; do not change without reporting)
- The Data Cathedral draws meshes in 3D render hooks, which only run for players with a connected HUD. The
  library must be seen from outside by everyone, so each mesh goes on a clientside hologram
  (`hologram.create` on client → `holo:setMesh(mesh)`, `holo:setMeshMaterial(mat)`, `holo:setRenderBounds`).
- From the cathedral we keep: flat-array mesh building in a quota-safe coroutine, lighting baked into vertex
  colours, UnlitGeneric materials with `$vertexcolor`, textures painted once into render targets, and
  server-side frozen invisible `models/hunter/plates/*` props for collision (see cathedral
  `chips/cathedral/DataCathUpgrade.txt` lines ~600-660 for the prop pattern; read only that part).
- No URL textures in v1 (no permission prompt, no hosting). All textures are procedural.

## Coordinates and scale (the contract — scores check these)
Unit `U = 47.45` (PHX plate step; plateNxM real size = N*U+0.5). Player is 72 u tall, 32 wide.
Local frame: +X = right in the front view, -Y = front (toward the viewer of E02), +Z up. Local origin =
footprint centre at terrace floor level. World origin = chip pos + `CFG.offset` (default `Vector(0,0,900)`),
yaw = 0 (axis aligned to the world; keep it simple). Server sends origin to clients.

Footprint: X in [-24U, 24U] (2278 u), Y in [-16U, 16U] (1519 u).
Courtyard notch N: X in [-16U, 0], Y in [-16U, 0] (open to the sky above z=0; the tree stands in it).
"L" = footprint minus N.

| part | z from | z to | footprint | look |
|---|---|---|---|---|
| keel step 3 (pod) | -500 | -420 | inset 14U (X), 10U (Y) | dark machinery, 4 amber lamps under |
| keel step 2 | -420 | -330 | inset 9U, 6U | dark trusses, amber lamps |
| keel step 1 | -330 | -240 | inset 4U, 3U | dark, pipes |
| base tier | -240 | 0 | full footprint | grille wall; lit entrance bay on front right (x 12U..20U, 120 u high door glow) |
| terrace floor | 0 | 0 | notch N | stone/metal deck, planters, 2 bench groups, tree roots |
| level 1 (glass) | 0 | 200 | L, inset 1U from outer edge (balcony ledge with rail) | glass walls with mullions every 2U, lit interior |
| band 1 | 200 | 290 | L, full edge (overhangs level 1 by 1U) | grille |
| level 2 (glass) | 290 | 490 | L shifted -2U in X (x -26U..22U), inset 1U | glass, lit interior |
| top block | 490 | 850 | L, x -24U..24U | grille, 2 rows of small amber slit windows |
| roof | 850 | — | L | parapet rail, machinery boxes, 2 lit skylights (each 8U x 3U, right half), 4 antennas with red tips, 1 dish, round porthole pod (radius 60) on the front-left corner, vine clumps hanging over the front-left edge down to z 500 |
| rear tower | -240 | 900 | X in [0, 8U], Y in [16U, 22U] | open steel stair tower, lit landings, 2 fat vertical pipes (radius 30) beside it at x -2U and -4U |

Storey clear height 200 u. Interior of level 1 and 2 (visible through the glass, walkable):
floor (polished dark tile), ceiling at +200 with warm light panels (bright quads 2U x 0.5U on a 4U grid),
book stacks: rows of shelves 130 u tall, 16 u deep, 6U long, aisles 3U wide, running along X, in the right
half; reading tables (32 u high) and a counter in the left-rear part; structural columns every 8U.
Glass walls also face the courtyard. Door openings 110 u high, 2U wide: level 1 → terrace (two doors), each
level → rear tower.

Tree (in notch, trunk centre local (-8U, -9U, 0)): root flare radius 230 at z 0 with 8-10 buttress roots
running over the terrace and 6 hanging over the front edge down to z -200; twisted trunk radius 110 → 55 at
z 330, leaning slightly to -Y; 5-7 main limbs spreading; canopy = 25-40 leaf clumps between z 300 and 650,
overall radius about 520, reaching out over the front edge and to the left (-X). Dark green, lit from below
with a warm tint near the glass.

Walk route (all on props): terrace/level 1 floor z=0 → rear tower ramps → level 2 floor z=290 → tower →
roof z=850. Tower: zig-zag ramps, each flight rises 145 u over a run of 8U (slope ~21°), width 2U, with
3U x 3U... landings (use plate sizes that fit; keep slope <= 30°). Landings at z 0, 145, 290, 435, 580, 725, 850
(last flight rises 125).

## Collision props (server) — "1x1 or larger" plates only
All `prop.create(pos, ang, model, true)` frozen, invisible the cathedral way (alpha 0 colour, not
`setNoDraw`), spawned from a timer respecting `prop.canSpawn()`; removed on chip removal
(`CFG.cleanup = true`; scenarios turn it off, see CLAUDE.md sim gotchas).
- z=0 full footprint: plate32x32 + plate16x32.
- z=290 level 2 floor (L shifted) and z=850 roof (L): 3 plates each (24x32, 16x24 turned 90°, 8x16) or an
  equal exact tiling. No plate may cover the notch above z=0.
- Tower: ramps (plate2x8 tilted) and landings (plate4x4 or 2x4 class).
- `CFG.walls = true`: vertical plates along the outer edge of level 1, level 2 (glass lines) and a 48 u high
  roof parapet is NOT needed (skip parapet). Leave the door openings free. Use long plates (4x32, 4x16, 4x8).
Target: <= 60 props in total. Plate top surface must sit at the stated floor z (plate is 3.5 u thick).

## Client build
- Permissions: look up what clientside hologram/mesh/material/render-target calls need
  (`sf_lookup.py --priv`), request with `setupPermissionRequest`, and build only when granted (owner has
  them by default). When denied: one chat hint, no errors.
- Build in a coroutine on a timer, yielding when `cpuAverage() > cpuMax()*0.4`. Public server quota is
  1200 µs: peak must stay under 50 %.
- Materials (one mesh group each, UnlitGeneric + vertexcolor; alphatest where noted), textures painted once
  into 1024 px render targets:
  1. `grille`: blue-grey steel wall: panel grid, vertical louvre slats, seams, rivets, a few tiny amber
     lights. One tile = 4U x 4U. Base colour about (70,96,112); the reference is teal-blue steel.
  2. `frame`: glass wall mullions + transoms on transparent background (alphatest), one tile = 2U x 200 u.
  3. `books`: shelf with rows of coloured book spines, tile = 2U x 130 u.
  4. `deck`: floor tiles / grating, tile = 2U.
  5. `bark`: ridged twisted bark.
  6. `leaf`: leaf clusters with alpha (alphatest, nocull).
  7. `glow`: plain white (for light panels, lamps, lit windows; colour from vertex colour).
- Vertex colour bake: exterior grille brighter on top faces, darker under overhangs and on the keel;
  interior surfaces warm (255,214,150 tint) near light panels; warm spill on the underside slabs next to
  glass floors and on the lower leaves. `CFG.exterior` (0.5..2, default 1) scales exterior brightness.
- Triangle budget: 20,000..90,000 total, each mesh <= 21,000 triangles (65,535 vertex limit). Winding so
  faces are visible from outside (Source culls CCW; see cathedral v8.5.2 note) — interior faces of rooms
  must be visible from inside too.
- Each hologram: pos = origin, render bounds = whole structure, mesh + material set. Destroy meshes and
  holograms on removal.
- State for tests in one top-level `local SKYLIB = {}` (same name both realms):
  server `SKYLIB.origin`, `SKYLIB.props` (array), `SKYLIB.want` (planned prop count), `SKYLIB.done`;
  client `SKYLIB.ready`, `SKYLIB.tris`, `SKYLIB.meshes` (count), `SKYLIB.denied`,
  both `SKYLIB.dims = {U=, W=, D=, storey=, zL1=, zL2=, zRoof=, rampSlopeDeg=}`.

## Inputs / outputs
- net `skylib_origin` (server → client on `clientinitialized`): Vector origin.
- No wire, no chat commands, no UI in v1.

## Tunable CFG values
None for the optimizer (the layout is fixed by the reference). CFG switches: `offset`, `walls`, `cleanup`,
`exterior`, `tree` (bool), `interior` (bool).

## Pass criteria
- lint + smoke clean; `scores/sky_library/*.json` all pass (spawn, scale, guest, remove, full). You may fix a
  probe path (e.g. `L.` vs `G.`) but not weaken an assert; report any change.
- Fuzz once (60 s), batch the fixes, re-run only what failed.
- Preview: run spawn with `SFSIM_MESHDUMP` and render with `sfsim-iterate/scripts/tools/meshview.py` into
  `results/sky_library/` five views: front (like E02), three-quarter (E01), side (E03), rear (E04),
  top (E06), plus one interior view standing on level 1 looking along the stacks and one on the terrace
  looking at the tree. Read each PNG next to its reference and fix what is clearly wrong (missing tier,
  inside-out faces, tree not in the notch, wrong proportions). Max 3 preview rounds.
- Use the repo simulator `sfsim-iterate/scripts/sfsim.py` (newer than the skill copy).

## Out of scope
- Sky, clouds, sunset (the map supplies them). URL/image textures. Elevators, moving parts, sound, NPCs.
- Menus, chat commands, teleporters. Furniture collision. Do not copy cathedral code wholesale.
- Do NOT commit or push; leave files unstaged for the orchestrator.
