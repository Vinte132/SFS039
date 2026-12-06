# Chip: Data Cathedral - Pocket v10 (Blockworld techniques)

Input: `chips/cathedral/pocket_v9.txt` (user's v9, 6,190 lines, passes the default sfsim smoke run with 0 errors).
Output: `chips/cathedral/pocket_v10.txt` (new file; never edit v9). Branch `cathedral-v10`.
Reference: `chips/cathedral/ref/mini_blockworld.txt` (the user's Mini Blockworld main file; its `blockworld/*.txt`
include files are NOT available). Borrow its techniques, write them fresh for the cathedral.

User's words: "Take samples from mini blockworld to upgrade data cathedral pocket." Chosen samples: void spot +
hologram draws, visitor-aware CPU budget, multiplayer touches. Keep the owner's outside diorama on the plate.

## 1. Void spot + hologram draws (the main change)
- **Void spot** (Blockworld `CFG.VIEW_SPOT`, `R.rootAway`): while a player is seated, THEIR copy of the world is drawn
  around a point in empty space far from the map (default `Vector(0, 0, 15500)`, CFG `voidSpot`), not at the plate.
  In v9 terms: `VIEW.RO` becomes the void spot for a seated client (G, VEYE, calcview, VIEW.real follow). Everyone
  else, and the owner outside, still sees the diorama on the plate (O.diorama unchanged).
  - zfar stays small (virtual far distance × S), so no map geometry is inside the view frustum's depth range.
  - Check the spot is outside the map before using it (e.g. a short trace / point-contents test, verify the API
    with the SF index); if the spot is inside the world, try a few higher spots, then fall back to v9's shell path
    and tell the owner once.
  - With the void spot active, remove the work it makes unnecessary: the black shell sphere, the stencil bits that
    separate "arcade" from "vast layer", the SetupWorldFog hook and the translucent seal. Sky, mirror, floor, clouds
    then simply draw in order (sky first + clearDepth like Blockworld's `vx_skybox`). Keep v9's shell path only as
    the fallback when no void spot works (one switch, decided at entry).
- **Hologram draws** (Blockworld `putMesh` + `R.hdraw`): the arcade's static meshes go onto holograms
  (`setMesh`, `setMeshMaterial`, `setRenderBounds`), are hidden from the engine (`setNoDraw(true)`) and drawn by hand
  with `h:draw()` in the render hooks, with a per-frame draw cap (Blockworld uses 190). Reason: Blockworld found
  direct mesh draws are limited by the mesh triangle budget (`sf_mesh_triangles` / `mesh.trianglesLeftRender`),
  which caps how big and rich the cathedral can get; hologram draws avoid that cap. Measure it: report the
  triangle budget numbers before/after in the sim, and keep v9's direct path for anything that must stay dynamic.
  - Respect the shared 200-hologram limit for all of the owner's chips on each client: check `hologram.canSpawn()` /
    `hologramsLeft()`, merge meshes into as few holograms as practical, and tell the owner once what could not be
    shown (Blockworld `R.holoShort`).
  - Visitors' figures keep working (they are holograms already); draw them in the same pass.

## 2. Visitor-aware CPU budget (Blockworld `cpuFree` / `genFree`)
- Other players' games give a chip far less time than the owner's (sf_timebuffer_cl about 6 ms vs 15 ms). The job
  scheduler (3b) and every optional per-frame feature (shafts, motes, mist layers, SSB rebuilds) use a budget that is
  a share of `cpuMax()`, with a smaller share for non-owners (CFG `viewerCpu`, default 0.6) and the full share for
  the seated player's own client. Add Blockworld's overload brake: when `cpuAverage() > cpuMax() * 0.75`, skip all
  optional work that frame.
- NaN/inf guards on the walker and collision loops (Blockworld `boxHits` guard).

## 3. Multiplayer touches
- **Name tags** over visitor figures: names painted into one render target (one row per visitor), a camera-facing
  quad hologram per figure, updated only when the angle changes noticeably (Blockworld `buildTag` / `faceTag`).
- **HUD waypoints** for other visitors beyond a distance (CFG), clamped to the screen edge when off-screen or behind
  (Blockworld `R.drawWaypoints`).
- **Y opens chat while seated**: unlock controls, open chat (owner: `concmd("messagemode")`, others: a hint), lock
  again on `finishchat` (Blockworld). Keep `!leave` and the existing ways out.
- **`!holos`** owner chat command: hologram use of this chip by part and how many of the 200 are left.

## Pass criteria
- 0 errors in every scenario. Existing v9 behaviour kept (seat in/out, !leave, kick, deck, presets, undo, config
  sync, floor2, stars): write v10 scenarios for these first and run them on v9 to get the baseline.
- Focused scenarios for: void spot chosen when seated / plate when not / fallback when the spot is inside the world;
  shell + stencil not used with void spot; hologram counts within budget and the holoShort message; budget share for
  owner vs visitor and the overload brake; name tags created/removed with visitors; waypoint math on/off screen;
  Y-chat lock/unlock; !holos output.
- CPU on the public profile (`scores/fidelity/public_template.json`): visitor client while seated ≤ v9's, owner
  client ≤ v9's, server unchanged. Report before/after.
- Fuzz 60 s. sfsim does not rasterize 3D: list exactly what needs checking in game (void spot look, map not visible,
  hologram draw order with sky/mirror/clouds, lighting of hand-drawn holograms, name tags).

## Tunable CFG values
| name | min | max | default |
|------|-----|-----|---------|
| voidSpotZ | 8000 | 30000 | 15500 |
| holoDrawCap | 60 | 300 | 190 |
| viewerCpu | 0.3 | 1 | 0.6 |
| waypointFrom | 200 | 4000 | 800 |
