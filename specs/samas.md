# Addon: SAMAS — Spatial Measurement & Alignment (singleplayer GLua addon)

Not a StarfallEx chip. A normal Garry's Mod Lua addon for the user's **singleplayer** game only.
Install folder: `~/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/addons/samas/`
Source in repo: `addons/samas/` (same tree; copy to the install folder after checks pass).

## What it does
A toolgun tool and console commands that measure props, bones and attachments exactly, show the result on the HUD
and in the world, check simple constraints, snap one prop to a target after confirmation, and export the data as
JSON. The export feeds sfsim tests, so chip tests use real in-game geometry (the wall v3 bug was hidden because the
test scenarios used made-up model bounds).

## Realm and authority
- Singleplayer = one listen server + one client in the same game. The player is the admin. No ownership checks,
  no public-server safety layer, no delta compression.
- Server side: measures and moves entities, owns the undo stack, writes files. Client side: HUD, world overlay,
  tool panel. Net messages only for results and commands (`util.AddNetworkString`).
- Guard: if `game.SinglePlayer()` is false, the addon prints one line and does nothing.

## Precision rule (replaces "atomic / double precision")
- Entity positions and angles are stored as 32-bit floats in the engine. Lua math is double.
- Do all maths in plain Lua numbers (x, y, z), not chained Vector ops, when error matters.
- Default tolerance `samas_eps` = 0.01 u and 0.01°. Show values with 3 decimals. Never claim more.

## Files
```
addons/samas/
  addon.json
  lua/autorun/samas_init.lua            -- AddCSLuaFile + include in the right realm, SinglePlayer guard
  lua/samas/util/math.lua               -- pure maths, NO GMod calls (tested outside the game)
  lua/samas/util/serialize.lua          -- JSON via util.TableToJSON, number formatting
  lua/samas/core/point.lua              -- point resolve: entity / bone / attachment / world
  lua/samas/core/measure.lua            -- measurements (list below)
  lua/samas/core/constraint.lua         -- constraint check + single-prop snap
  lua/samas/core/session.lua            -- session state, undo stack, save/load
  lua/samas/core/export.lua             -- model data + layout export (formats below)
  lua/samas/net/sync.lua
  lua/samas/ui/hud.lua                  -- numeric readout
  lua/samas/ui/overlay.lua              -- world lines / axes / boxes (render.DrawLine, render.DrawWireframeBox)
  lua/weapons/gmod_tool/stools/samas.lua
  tests/math_test.lua                   -- runs with LuaJIT outside the game
```
Plain Lua 5.1 syntax only: no GMod extras (`continue`, `!=`, `&&`, `//` comments), so LuaJIT can check it.

## Data types
- **Point** `{ id, ent, kind = "ent"|"bone"|"attach"|"world", bone, attach, localPos, localAng }` — world pos/ang
  are resolved fresh each time (`LocalToWorld`, `GetBonePosition`, `GetAttachment`), never cached across ticks.
- **Result** `{ id, type, value, eps, pass, meta }`.
- **Session** `{ id, points, results, constraints, time, map }` (no author name in files).

## Measurements (v1)
1. Resolve a point: entity origin, OBB centre, OBB bottom centre, bone, attachment, or trace hit.
2. Delta between 2 points: position (world + in A's local frame), angle delta (Euler + axis-angle).
3. Distance: straight, per axis, horizontal.
4. Angle between chosen axes (forward / right / up) of 2 entities: signed and absolute.
5. **Ground offset**: gap between the entity's lowest collision point and the ground under it (traces at the OBB
   bottom corners + centre). Positive = floats, negative = sinks. (The wall bug: −30 u.)
6. **Gap / overlap** between 2 entities: OBB vs OBB (separating-axis test) → gap distance or penetration depth.
7. Centre of mass offset: `PhysObj:GetMassCenter()` vs OBB centre; falls back to OBB centre.
8. Row check (selected group, e.g. a wall): spacing between neighbours, mean / max error, yaw spread,
   ground offset range.
Live mode updates the chosen readout at most 20 Hz.

## Constraints (v1)
Fixed distance, axis parallel / anti-parallel, point on plane, ground contact (offset within eps).
Each: target, tolerance, active. Checked live; violation = red HUD line + red overlay.
**Snap (only correction in v1)**: move ONE entity so ONE constraint is met (translate first, rotate only for axis
constraints). Shows a ghost preview, needs a second click or `samas_apply` to confirm, adds to undo
(`samas_undo`, 32 steps, also registered with the GMod undo list).

## Export (the part that feeds sfsim)
All files go to `garrysmod/data/samas/` (`file.Write`, `.txt` extension because GMod only writes .txt/.json/.dat…).
- **Model data** `samas_export_models [model or "selected"]` → `models_samas.txt`, same JSON shape as the existing
  `sfsim_dump` models file (`{"models": {name: {mins, maxs, mass, mat, bones}}}`) **plus** extra fields:
  `foot` (centre of the lowest 5 u slab of the collision mesh, local), `width_axis` ("x"|"y"), `width`,
  `hull` (convex outline points of `PhysObj:GetMeshConvexes()`, rounded to 0.01, capped at 256 points).
  The model is spawned for one tick and removed if it is not already in the world.
- **Layout** `samas_export_layout` → `layout_<time>.txt`: every selected entity with model, pos, ang, mins, maxs,
  ground offset, and the row-check numbers. A sfsim scenario can use this as its `entities` list, and its
  numbers become assert targets.
- **Clipboard**: `samas_copy` puts the current readout as one text line (`SetClipboardText`).

## Tool modes (toolgun, `samas`)
Left click = point A / B (hold USE = pick bone/attachment nearest the hit). Right click = add / remove entity
to the group. Reload = clear. Tool panel: mode (Measure / Live / Constraint / Snap / Export), readout options,
tolerance slider, buttons for export and undo.

## Console commands
`samas_measure`, `samas_point <name>`, `samas_constraint <type> <value> <tol>`, `samas_check`, `samas_apply`,
`samas_undo`, `samas_save <name>`, `samas_load <name>`, `samas_export_models`, `samas_export_layout`, `samas_copy`.
Each prints a short result line to the console.

## Limits (performance)
Live readout ≤ 20 Hz. OBB gap tests only for the selected pair or the group (≤ 64 entities). Overlay draws ≤ 200
lines per frame; farther than 3000 u → not drawn.

## Checks (no sfsim for GLua — this replaces the score step)
1. **Syntax**: every .lua file loads with LuaJIT `loadfile` (sfsim's bundled LuaJIT; `sfsim.py lua` shows the path).
2. **Maths tests** `tests/math_test.lua` (LuaJIT, small Vector/Angle shim): axis-angle round trip, angle delta wrap
   at ±180, SAT gap / penetration on known boxes, ground offset of the barricade bounds (med01a origin at
   z = 0 → −30.28), row spacing. All pass with error < 1e-6.
2b. **Math fuzz** `tests/math_fuzz.lua` (LuaJIT, fixed seed printed, ≥ 20,000 cases, < 30 s): random boxes / angles /
   points incl. edge cases (±180° wrap, pitch ±90°, parallel and opposite axes, zero-size boxes, touching boxes,
   coords near ±16384). Compare each fast function with a slow reference (box gap: dense point sampling; angle
   delta: rotation-matrix compare). Invariants: gap(A,B) = gap(B,A); same rigid motion on both boxes keeps the gap;
   axis-angle and Euler round trips; snap result meets its constraint within eps; JSON save → load → save is equal.
   A failing case is shrunk and appended to `tests/math_test.lua` as a fixed case.
   Console argument parsing gets random / broken input (empty, text, NaN, huge) → error line, never a Lua error.
3. **Format test**: `models_samas.txt` from a test table loads in `sfsim.py import-dump` without error.
4. **In game (user)**: checklist in the final report — measure a known prop pair, the barricade ground offset reads
   ≈ −30 u when spawned with its origin on the floor, snap + undo works, export files appear.

## Out of scope (v1)
Multi-body solver, 6-DOF locks, plugin hooks, public-server use, editing other players' props, automatic
correction without confirmation.

## Side note for chip work (not part of the addon)
sfsim already holds real bounds for 6,614 models in `engine/gamedata/models.txt` (from `sfsim_dump`). Scenario
`"models"` overrides replace them; only add overrides for models that are not in the gamedata.

---

# v1 CORE CUT (user decision, overrides the sections above where they differ)
Rule: keep a part only if something real breaks without it.

**Keep**
- Measure between point A and B: distance (straight / per axis / horizontal), angle delta, axis angle.
- **Ground offset** of an entity (finds float / sink) and **gap / overlap** between 2 entities (OBB SAT).
- HUD readout (one panel) + overlay: line A→B and the two OBB boxes. Nothing else drawn.
- **Export**: model data (sfsim_dump format + foot, width_axis, width) and layout (selected entities + ground
  offsets + neighbour spacing = the old "row check", now only as export numbers). `samas_copy` clipboard line.
- Toolgun: left = A/B, right = add/remove entity to the export group, reload = clear. No modes, no panel beyond
  2 buttons (Export models, Export layout).
- Console: `samas_measure`, `samas_export_models`, `samas_export_layout`, `samas_copy`.
- Checks: syntax, math_test, math_fuzz (only for the kept maths), import-dump format test.

**Cut from v1**
Constraints, snap / apply, undo stack, sessions save / load, bones / attachments picking (USE key), centre of mass,
hull outline export, heat tint, live 20 Hz mode (readout updates on click + 5 Hz while A/B valid), net sync module
(use one or two net messages inline), separate overlay / session / constraint / point files.

**Files (max 6)**
`lua/autorun/samas_init.lua`, `lua/samas/math.lua` (pure, tested), `lua/samas/sv.lua` (measure + export),
`lua/samas/cl.lua` (HUD + overlay), `lua/weapons/gmod_tool/stools/samas.lua`, `tests/` (math_test, math_fuzz).
