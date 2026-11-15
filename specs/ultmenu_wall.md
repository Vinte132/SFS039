# Chip: ultmenu — Deploy: Defensive Wall

Adds to `chips/ultmenu/Ult_menu01.txt` (existing 4,851-line chip; edit it, don't rewrite it).

## What it does
New "Defensive Wall" section in the **Deploy** tab. One click spawns a closed ring (or an arc / straight line) of
frozen Half-Life 2 **Combine barricade props** around a chosen location, sitting on the ground, faces pointing
outward. Walls can be undone (last wall, or all walls).

## Realm
shared. UI + chat on the owner client; spawning on the server (props are server-only).

## Where the wall goes (center)
Buttons, each greyed out when its location doesn't exist:
- **Wall at Marker**: the deploy map's drop-zone marker (`markerPos`, only when `markerOk`).
- **Wall at Target**: the selected/target player's position (`Target` or `Selected`, same as the rest of the tab).
- **Wall at Me**: owner's position.
- **Wall at Crosshair**: `aim.pos`.
- Chat: `/um wall [radius] [gap]` → ring at the owner's feet (radius optional, clamped; `gap` turns the entrance
  gap on for this wall, facing the owner's aim yaw); `/um wall undo`; `/um wall clear`. Hide these from chat
  (return "") like the existing commands.
  (Extend the existing `PlayerSay` `um_cmd` hook; plain `/um` must still toggle the menu.)

## Shape and placement
- Shapes: `ring` (closed circle), `arc` (half circle, centered on the owner's aim yaw at placement), `line`
  (straight, perpendicular to the owner's aim yaw, centered on the location).
- **Entrance gap** toggle (ring only): leaves out the segments whose angle is within `gapDeg/2` of the owner's
  aim yaw at placement, so there's a doorway facing where you looked.
- Segment yaw: tangent to the circle, so each barricade's long side follows the ring.
- Spacing comes from the segment width. Use the model's width from `CFG.wallModels`, but when the first segment
  spawns, read its real `Entity:obbSize()` and use the larger horizontal axis for the remaining segments (models
  differ between servers/content). Segment count = `ceil(circumference / (width * overlap))`, at least 6.
- Each segment is dropped onto the ground: trace down from `center.z + 200` at the segment's x,y; use the hit
  position (the server already has `groundAt` / `traceLine` helpers — reuse them). Fall back to `center.z`.
- Optional **2 layers**: a second ring stacked on top (z + segment height from obbSize).
- All props spawned **frozen** (`prop.create(pos, ang, model, true)`).

## Server side (follow the existing build-copy pattern near `UM_BSpawn` / `um_bspawn`)
- `net "UM_Wall"`: Vector center, Float faceYaw, UInt8 shape, UInt16 radius, UInt8 modelIdx, UInt8 layers,
  Bool gap. Ignore unless sender is `owner()`. Clamp every value server-side.
- Queue segments, spawn them in a `think` hook only while `prop.canSpawn()` and CPU < 40% of quota (exactly like
  `um_bspawn`). Never call `prop.create` in a loop past the burst limit; wrap it in `pcall`.
- Each wall is one batch in `wallBatches` (cap `CFG.wallMaxBatches`, oldest removed when exceeded).
- `net "UM_WallUndo"` (Bool all): removes the last batch (or every batch) and stops its pending queue.
- Toast via the existing `toast()`: "Wall: N segments queued", "Wall done (N)", "Wall removed (N)", and the
  failure reason if `prop.create` fails (then abort that batch).

## Tunable CFG values (new keys in the top-level CFG; do NOT tune by reasoning)
| name | min | max | default |
|------|-----|-----|---------|
| wallRadius | 64 | 1500 | 200 |
| wallOverlap | 0.80 | 1.00 | 0.95 |
| wallGapDeg | 30 | 120 | 60 |
| wallMaxBatches | 1 | 20 | 10 |
| wallModel | 1 | #wallModels | 1 |

`CFG.wallModels` = list of `{ name, model, width }`, start with:
- `{"Barricade short", "models/props_combine/combine_barricade_short01a.mdl", 64}`
- `{"Barricade medium", "models/props_combine/combine_barricade_med01a.mdl", 64}`
- `{"Barricade tall", "models/props_combine/combine_barricade_tall01a.mdl", 64}`
(widths are fallbacks only; the runtime obbSize wins. Model names must be verified in game — sfsim has no models.)

## UI (Deploy tab, below the existing toggles)
- Section label "Defensive wall".
- Model choice (cycle button or 3 small buttons), Shape choice (Ring / Arc / Line), Radius slider (64–1500),
  toggles "Entrance gap" and "2 layers".
- The 4 placement buttons, then "Undo wall" and "Clear walls" (ghost / danger styles from the existing kit).
- Show a live estimate: "~N segments" from radius + width.
- The tab is already tall: if it no longer fits at 1920x1080 **and** 1280x720, compact the existing rows
  (e.g. put pairs of toggles side by side, shorten labels) rather than letting anything run off the panel.
- Persist the new settings (model, shape, radius, gap, layers) with the existing settings/autosave/profile system.

## Pass criteria (scores in scores/ultmenu/)
- `wall_ring.json`: `/um wall 300` at the origin → ≥ 8 combine props, every prop within 15u of radius 300
  (horizontal), no angular gap bigger than 1.6× the even spacing, all props stay put (frozen), 0 errors,
  0 warnings, server CPU < 50%.
- `wall_ground.json`: same, with a 40u-high world box under part of the ring → the props over the box sit on it
  (z ≈ 40), the others on the floor (z ≈ 0).
- `wall_gap.json`: entrance gap on, owner aiming yaw 0 → no prop within ±25° of +X, ring otherwise closed.
- `wall_undo.json`: spawn, then `/um wall undo` → 0 combine props left, 0 errors.
- `wall_ui.json` (implementer writes it — needs button coordinates): open menu, Deploy tab, click "Wall at Me" →
  props appear; `no_layout: true` at 1920x1080 and at 1280x720.
- `full`: every existing scenario still passes (see `scores/ultmenu/full.md`).

## Out of scope
- No new tabs, no hologram previews of the wall, no health/damage system for the wall, no non-Combine model packs,
  no changes to Anti-Zombie "shield walls" (those are hologram push boxes, unrelated).

---

# v2 (user request): med01a model, pod-style fly-in, square with one entrance

User's words: "use this models/props_combine/combine_barricade_med01a.mdl — have them come in like the pods but
assemble in square with one entrance".

## Model
- `CFG.wallModels[1]` = `{"Barricade medium", "models/props_combine/combine_barricade_med01a.mdl", 64}` and
  `CFG.wallModel = 1` (the default). Keep short/tall after it as options. The runtime obbSize rule still sets spacing.

## Square shape (new default)
- Add shape `square`, make it the default (`CFG.wallShape = "square"`, UI order: Square / Ring / Arc / Line).
- Radius = half the side length (center to edge midpoint), so the radius slider keeps working.
- Each side: segments laid along the edge, yaw parallel to the edge, evenly spaced from corner to corner so the
  corners close (no corner hole, no doubled corner piece).
- **One entrance**, always for square: on the side whose outward normal is closest to the owner's aim yaw at
  placement. Leave out the middle segment(s) of that side covering `CFG.wallDoorW` units (at least 1 segment).
  The other three sides are complete.
- Chat: `/um wall [radius] [square|ring|arc|line] [gap] [instant]` (any order after radius; omitted shape = the
  current setting). `gap` only matters for ring.

## Fly-in like the drop pods (default on)
- Toggle "Fly in (pod style)" in the wall section, saved with the settings; `CFG.wallFly = true` default.
  `instant` in chat or the toggle off = current behaviour.
- Per segment, server-side: a hologram with the segment's model starts at `podApproach(landing)` (the sky entry
  point the drop pod uses), flies to the landing spot with the pod easing (`podEase`) and ends at the segment's final
  angles. Segments launch one after another, `CFG.wallStagger` seconds apart, so landings line up with the prop
  spawn rate.
- On landing: a light impact (one `CFG.podFx` effect + `CFG.podSnd.impact` via the existing `fx`/`snd` helpers,
  which respect the effect/sound burst limits; skip them if a limit is near), then the real frozen prop spawns at the
  exact landing spot through the existing rate-limited queue, and the hologram is removed once the prop exists (or
  if the prop fails: remove the hologram, toast the reason, abort the batch).
- No hologram available (`hologram.canSpawn()` false): that segment falls back to instant spawn.
- Undo/clear during the fly-in removes in-flight holograms too and cancels the batch.
- Reuse the existing `flights` / `newHolo` / `podApproach` / `podEase` machinery; don't write a second animator.

## New tunables
| name | min | max | default |
|------|-----|-----|---------|
| wallDoorW | 60 | 250 | 120 |
| wallStagger | 0.1 | 0.6 | 0.3 |

## Pass criteria (v2 scores)
- `wall_square.json` (`/um wall 300 square instant`, owner at origin aiming yaw 0): every prop is on the square
  (|max(|x|,|y|) − 300| ≤ 15); going round the perimeter there is exactly one gap wider than 1.6× the normal spacing;
  that gap is on the +X side and between 60u and 250u wide; corners closed; 0 errors/warnings.
- `wall_fly.json` (`/um wall 300 square`, fly-in on): barricade holograms appear and at least one is seen above
  z = 1000 (came from the sky); by the end every segment is a frozen prop on the square, 0 barricade holograms are
  left, server CPU < 50%, 0 errors/warnings.
- The v1 ring/ground/gap/undo scores now pass `ring instant` explicitly; they must still pass, as must full.md.
