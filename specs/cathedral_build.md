# Chip: cathedral v8.8 — physgun + toolgun inside, like a normal player

Chip: `chips/cathedral/cathedral.txt` (v8.7 → v8.8). Backup first: copy it to `chips/cathedral/v87_backup.txt`
(never overwrite an existing backup). Plan with line pointers:
`/root/.claude/plans/work-on-the-1x1-soft-robin-of-1a7bee29-36e1-52d1-b961-468855427002.md` (read it).

## What it does
Visitors inside the pocket world use the physgun and toolgun as on the normal map: props they spawn, grab or
tool stay visible and rest on the floor, the physgun beam and toolgun tracer show over the painted sky, and the
chip's own invisible floor plates / pier props / door seat cannot be grabbed and rebuild if removed.
Works in skybox mode too: with `hideOwner`, the owner's props inside the world are hidden from outside clients
like the owner. (Visitors' props cannot be hidden: Starfall lets a chip hide only its owner's entities. Write
this limit in the header changelog and as a Door tab hint.)

## Realm
shared (server section 2, client section 3k + the hideOwner block ~line 5415, deck section 4).

## Changes
Server:
1. `disablePhysgun(true)` (pcall) on every floor plate, pier prop and the door seat when spawned.
2. Self-repair in `varc_poll`: any invalid entry in `WORLD.props` → `WORLD.key = nil` (updateWorld rebuilds);
   invalid `D.seat` with `CFG.doorSet` → `D.key = nil`. Count repairs in `CATH_BLD.repairs`.
3. Plates under props: a 1 s timer fills `CATH_BLD.props` with `prop_physics` inside `WORLD.region`
   (find.inBox), excluding the chip's own props/door, nearest to a player first, max `CFG.bldProps`.
   The 0.1 s floor timer adds their cells AFTER all player cells (players are never starved).
4. FX events, net `varc_fx` to HUD-active players only (`p:isHUDActive()`):
   kind 1 physgun pickup (ply, ent) from `OnPhysgunPickup`; kind 2 drop (ply, ent) from `PhysgunDrop`;
   kind 3 toolgun shot (ply, hit pos) from server `KeyPress` IN_KEY.ATTACK/ATTACK2 when the active weapon class
   is `gmod_tool` (trace from getShootPos along getAimVector, length 32768, filter ply).
   Only for players inside the world box. Per player ≥ 0.1 s apart; skip if `net.getBytesLeft()` < 1024.
   The sender is `CATH_BLD.sendFx(kind, ply, a)` so scenarios can call it.
Client:
5. Keepers: list = other players + props in the box (alpha > 0, nearest first, cap `CFG.bldProps`).
   Each keeper gets its own centre (obbCenterW) and radius (half obbSize length, min 16) instead of RAD = 56.
6. Corridors from `varc_fx`: beam (ply → ent) until drop or 4 s since last refresh; tracer (ply shoot pos →
   pos) for 0.3 s. In `O.pre`, after keepers, draw an eye-facing ribbon per corridor (width `CFG.fxWidth`)
   writing stencil bit 16 only (overrideBlend ZERO/ONE so colour is untouched; no depth write needed —
   use depth test off or depthRange so it is never occluded). `O.seal` seals only where bit 2 is set and
   bit 16 is not. Off when `CFG.buildFx` is false.
7. Skybox mode: the hide block also hides (setNoDraw via the same `set` helper) owner-owned props inside the box,
   and shows them again when `want` turns false or on `removed`.
8. Deck Build tab: `T("buildFx", ...)`, `S("bldProps", ...)`; add `buildFx`, `bldProps`, `fxWidth` to PRESETS.keep.
9. Header: `--@name Data Cathedral - Arcade under v8.8 (build tools)` + a v8.8 changelog paragraph (STE).

## Test interface (one global table, both realms; see CLAUDE.md: unique names only)
`CATH_BLD = { world = WORLD.props (server), repairs = 0, props = {}, cells = {}, keepProps = 0, keepN = 0, fx = {}, hidden = 0, sendFx = fn }`
- server: `props` (entities that get plates), `cells` (set of plate keys "ix:iy" in use after the floor timer),
  `repairs`, `sendFx`.
- client: `keepN` (keeper entities this refresh), `keepProps` (props among them), `fx` (live corridors list),
  `hidden` (owner props currently hidden by skybox mode).

## Tunable CFG values (DEFAULTS)
| name | min | max | default |
|------|-----|-----|---------|
| buildFx | bool | | true |
| bldProps | 0 | 128 | 48 |
| fxWidth | 8 | 64 | 24 |
These are visual/cost limits: do not run the optimizer on them (no score can see the picture). Keep defaults.

## Pass criteria
Every scenario in `scores/cathedral_build/` passes (see `full.md` there). Each new one must FAIL on
`v87_backup.txt` first (record it). All existing `chips/cathedral/scen_*.json` still pass. Owner client CPU
peak in `chips/cathedral/scen_inside.json` ≤ v8.7 peak + 1 % of quota. Fuzz 60 s on 2–3 of the new scenarios.
Scenario entity positions / chip_pos may be adjusted to fit the world box; asserts may not be weakened.

## Not provable in sfsim (report as "verify in game")
`getActiveWeapon` is NULL in sfsim (toolgun KeyPress path), the stencil ribbons are not rasterized, physgun
hooks are not fired by the engine. Do not modify sfsim.

## Out of scope
- No sfsim changes. No changes to the cloud / sky / arcade builders.
- No CanTool blocking (Starfall has no such hook); owner-owned hidden props rely on prop protection + self-repair.
