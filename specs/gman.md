# Chip: gman — G-Man Ascendant upgrade (v6)

Edit `chips/gman/gman.txt` in place (2,339 lines; the user runs it as `walking_g-man_-_ascendant_v5.txt`).
Bump the header to v6. Keep every existing control and power working.

## User's words
"Upgrade G-Man Ascendant: replace effects into actual good textures and realism and overall upgrade to everything,
and make sure props on zombies NPCs work, it's hit and miss at times" — all three attacks miss sometimes:
thrown props (H), punches / K combo, eye beams. Played on a public server, "NPC Zombies Vs. Players": the
zombies are spawned by the server/gamemode, NOT by the user. Plus this in-game error log:

```
Hook 'calcview' errored with: libs_sh/trace.lua:75: Object no longer valid
  SF:walking_g-man_-_ascendant_v5.txt:428: in function 'ray'
  SF:walking_g-man_-_ascendant_v5.txt:1967: in calcview
Callback errored with: SF:walking_g-man_-_ascendant_v5.txt:218: Object no longer valid
```
(right after another player left the server).

## Realm
shared (owner client simulates + streams, server relays and applies powers, every client draws).

## 1. Crash fixes (must)
- `filt()` (line ~413) caches `find.allPlayers()` for 1.5 s; a player who leaves stays in the trace filter →
  `trace.line` throws, killing calcview/the client instance. `getOthers()` (line ~126) caches for 2 s → `net.send`
  to a gone player throws in the `gm_st` net callback, killing the server instance.
- Fix the cause, not with pcall-swallowing: drop invalid entries every time a cached list is used (or rebuild it on
  `PlayerDisconnected` / `EntityRemoved`), and never pass an invalid entity to trace filters, `net.send`,
  `find`/`applyDamage`, holograms, etc.
- Audit every other cached entity the same way: SEAT/seat, HELD.ent, the K combo's locked NPC list (an NPC dying
  or being removed mid-combo, especially by the combo's own punch), FILTER, readyList, beam/punch targets, ghosts.

## 2. Hits on zombies (must)
On that server, `applyDamage` / `setVelocity` / `applyForce` on zombies the user doesn't own are expected to be
blocked by prop protection; physics impact damage from a prop the user owns and throws is normal gameplay. The user
says the server's rules allow chip-driven prop attacks in PvE.

Policy (do not violate):
- Direct calls (`applyDamage` etc.) first. When the server blocks them on an **NPC**, G-Man may deliver the hit as a
  **physical impact**: a real, **visible** prop the user owns (see 2f), so the game's physics does the damage.
- **NPCs only.** Impact props never target, home on or get launched at players (PvE only). If a player is in the
  way, skip the impact.
- **Never invisible** (no alpha 0, no nodraw, no tiny/hidden models), never a way around anything else
  (no setPos onto NPCs, no other permission workaround).
- Respect `prop.canSpawn()` and the prop burst; never error on the limit; remove every impact prop shortly after
  (`impactLife` s) and in `Removed`.

a. **No silent failures.** Every damage/force call reports whether it worked. When the server blocks it (pcall
   false; prop-protection message), show the owner a HUD notice, at most once per 10 s:
   "Server prop protection blocks direct hits on NPCs you don't own — thrown props still hurt them".
   Count blocked vs landed hits in a small debug readout (toggle, off by default) so the user can see which is which.
   Also `print()` the notice to the owner's console (once per 10 s), containing the words "prop protection".
b. **Punch registration** (when damage is allowed): the server traces from a fist position the owner's client sent
   ~ping ago, against NPCs that kept moving. Replace "line + 9u hull" with a lag-tolerant target pick: candidates
   are NPCs/players whose OBB is within `reach + slack` of the fist segment, where
   `slack = punchSlack + ping * relativeSpeed` (clamped); pick the one closest to the punch direction (cone
   `punchCone`°), then damage that entity. Keep the haymaker shock cone.
c. **K combo**: the client sends the locked targets' entities to the server; each strike damages that entity
   directly if it is still valid and within `comboSlack` of where G-Man struck (no trace that can whiff). Skip
   targets that died/vanished; the combo must finish and return home cleanly.
d. **Eye beams**: beam trace becomes a thin hull (radius `beamHull`) so it doesn't slip between a zombie's limbs;
   the area blast also counts as a hit on NPCs inside it.
e. **Thrown props (H)** — the path that works on server zombies, so make it reliable:
   - Aim assist: on throw, if a zombie/NPC is within `throwAssistDeg`° of the crosshair (or one is K-locked),
     aim at its chest, leading it by its velocity × flight time.
   - Release point clear of G-Man's body and the seat (no first-tick collision with himself).
   - Throw speed `throwSpeed` (tunable; 3500 = Source's cap tunnels through thin NPC hulls).
   - Anti-tunnelling: for ~2 s after release, each tick sweep the prop's path (hull ≈ its OBB) against NPCs; if it
     will pass through one this tick, place the prop at the contact point with its velocity intact so the engine's
     own collision (and impact damage) happens. If direct damage is allowed, also add `throwDamage` once per NPC.
   - Lift: if the owner tries to lift a prop they don't own, the notice explains why (existing print → HUD notice).
f. **Impact fallback for blocked NPC hits** (toggle `CFG.impactProps`, default on; HUD toggle in the debug readout):
   when a punch / K-combo strike / beam tick lands on an NPC but `applyDamage` is blocked, launch a visible owned
   prop at that NPC so physics deals the hit, then clean it up:
   - Punch / combo: a concrete chunk (`models/props_debris/concrete_chunk05g.mdl` or similar base-HL2 debris,
     fits the existing debris look) spawned at the fist's contact point, launched into the NPC's chest at a speed
     that matches the punch strength (`impactSpeed` × k), mass set to scale damage (`impactMass`).
   - Beam: at most one impact every `beamImpactEvery` s per target (a molten slug / small debris), not per tick.
   - Use the same anti-tunnelling sweep as 2e so the impact actually connects.
   - Rate limit with `prop.canSpawn()`; if no prop can spawn, show the blocked-hit notice instead.
   - Remove each impact prop `impactLife` s after spawning; cancel them all on chip removal.
   - Count impacts separately in the debug readout (direct / impact / blocked).

## 3. Effects with real textures (realism pass)
All current effects are `models/debug/debugwhite` hologram primitives (spheres/cones/tori) — that's the flat look.
- Replace the dust, smoke, sparks, embers, flashes, glow, vapor cone, sonic-boom cloud, heat shimmer, landing /
  ground-slam dust and beam-impact effects with **client particle emitters** (`particle.create`, every client draws
  them, no HUD needed) using real HL2/GMod materials, e.g. smoke `particle/particle_smokegrenade`,
  `particle/smokesprites_0001`…`0016`; sparks `effects/spark`; embers `effects/fire_embers1`; glow
  `sprites/light_glow02_add`; refraction `particle/warp1_warp`. Put material names in `CFG.fxMat` so they can be
  swapped, and fall back gracefully if one fails to load.
- Use engine effects (`effect.create`, `effect.beamRingPoint`) where Source already has the real thing:
  flesh hits `BloodImpact`, metal `MetalSpark`/`ManhackSparks`, ground pound `ThumperDust`, shock rings via
  `beamRingPoint`. Respect `effect.canCreate()` / `effectsLeft()`; never error on the burst limit.
- Keep geometry that is geometry: concrete debris chunks (already a real model+material), G-Man's rig, afterimage
  ghosts (give them a real translucent material instead of debugwhite). Eye-beam cores may stay holograms (others
  must see them) but use a real material + particle glow/heat along the beam.
- Tie particle counts to the existing adaptive quality `QUAL` and distance LOD. Check
  `particle.particleEmittersLeft()`; reuse a few emitters instead of creating one per burst.
- Remove the debugwhite pieces you replaced (don't draw both). Hologram count must go down or stay equal.

## 3b. Boarding
- `!gman` uses `Player:enterVehicle`, which is admin-only AND an entity-provider check on the owner's own player
  (`sf_permissions_entity_owneraccess` 0 by default), so on most servers it silently fails. Keep trying it, but
  when it fails, tell the owner (HUD notice + print): "Press E on G-Man to board (this server blocks !gman seating)".
  Boarding by E on the seat (the engine's own use) is unchanged.

## 4. Overall upgrade (bounded)
- Flesh-hit realism: NPC/player punches get blood + a heavier body-impact sound layer; props/world keep theirs.
- HUD: the existing HUD shows the hit/blocked notice (2a) and the lock brackets keep working.
- No new powers, no control changes.

## Tunable CFG values (optimizer; never tune by reasoning)
| name | min | max | default |
|------|-----|-----|---------|
| punchSlack | 0 | 60 | 24 |
| punchCone | 10 | 60 | 30 |
| comboSlack | 40 | 300 | 140 |
| beamHull | 2 | 16 | 6 |
| throwAssistDeg | 0 | 20 | 8 |
| throwSpeed | 1200 | 3500 | 2200 |
| throwDamage | 0 | 200 | 60 |
| impactSpeed | 800 | 3500 | 2000 |
| impactMass | 5 | 200 | 40 |
| impactLife | 0.5 | 5 | 1.5 |
| beamImpactEvery | 0.2 | 2 | 0.6 |

## Pass criteria (scores/gman/, written by the orchestrator against the patched sfsim)
Baseline on v5 (patched sfsim; scenarios use an admin owner with owner-access so `!gman` can seat): leave_drive
reproduces the exact `trace.lua:75` crash; punch_owned lands only the first jab (120 of 3 punches); punch_moving
lands 0 of 6 at 0.15 s latency; punch_world_blocked gives no feedback; throw_world sails over the zombie's head
(released from the overhead hold along the flat aim). Make them pass; don't edit their asserts.
- A player leaves mid-drive (stale filter + net.send paths) → 0 errors on every instance.
- Owner-owned NPCs: jab / haymaker / K combo / beam land on moving NPCs at 0.15 s latency (hit-rate score).
- World-owned NPCs with prop protection on: 0 errors; with `impactProps` off the owner sees the notice and
  punches leave NPC health unchanged (honest); with it on, punches/combo/beam damage the NPC through impact props,
  every impact prop is visible and gone after `impactLife`; a thrown owned prop damages it with no tunnelling.
- A player standing where an impact would go is never hit by an impact prop (PvE only).
- K combo where a target dies mid-combo → finishes, returns home, 0 errors.
- Existing chips/gman/*.json still pass; CPU peak < 50% everywhere; hologram count ≤ before.

## Out of scope
- Anything outside the 2-policy (invisible props, targeting players, other permission workarounds). New powers.
  Rig/animation changes.
