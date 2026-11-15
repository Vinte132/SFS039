# Module: sfsim engine — player leave, NPCs, prop protection

Engine: `sfsim-iterate/scripts/engine/` (Lua) + `sfsim-iterate/scripts/sfsim.py` only if a CLI/JSON key needs it.
Follow `chips/sfsim_fixes/patch_engine.py`'s spirit: match real StarfallEx behaviour (read SF source rules already
encoded in `sfapi.lua` / `sfperms.lua`); never make the sim more permissive than the game.

## Why
A real chip (G-Man Ascendant) crashed on a public server when a player left: a cached player list went into
`trace.line` filters and `net.send`, and SF threw `Object no longer valid`. Its punches/beams/throws also
"hit and miss" on server-spawned zombie NPCs. sfsim can't reproduce either: no leave event, `E.isNPC()` is always
false, and the entity provider (prop protection / CPPI, `ent=1` privileges) is not modelled.

## 1. Player leave
- Scenario event `{"t": 2, "leave": true, "player": 3}` (player index as elsewhere; the owner can't leave).
- Effect, in SF's order: server `PlayerDisconnected(ply)` hook (and the client ones that SF fires), the player's
  client instance is shut down, the player entity becomes invalid (`isValid(p)` false), and it's removed from
  `find.allPlayers()` / `player.getAll`-style lists and `players` in the probe env.
- Using the stale entity must fail like SF:
  - any method call on it → error `Object no longer valid` (check what SF's entity wrapper does; match it);
  - an invalid entity inside a `trace.line` / `trace.hull` filter table → `Object no longer valid` (SF's
    libs_sh/trace.lua:75 converts the filter and throws);
  - `net.send(tbl)` where `tbl` holds an invalid player → error (check SF libs_sh/net.lua's message; match it).
- Report line: `LEAVE t=2 Player3`.

## 2. NPC entities
- Scenario `entities` entries accept `"npc": true` (default true when `class` starts with `npc_`), plus
  `"health"` (default 50), `"vel"` (constant walk velocity, optional) and `"owner"` (see 3).
- `isNPC()` true for them; `getHealth()`, `isAlive()` work; `applyDamage(amt, ...)` lowers health; at 0 the NPC
  dies: `isValid` false at the end of that tick, removed from `find.*` results, report `KILL npc_zombie#id t=..`.
- `setVelocity` on an NPC moves it (simple: velocity then friction back to its walk velocity over ~0.5 s).
- NPCs collide with traces (`trace.line`/`hull` with MASK.SHOT/SOLID hit their OBB; default OBB for unknown
  models: mins (-16,-16,0) maxs (16,16,72)). `find.inSphere`/`inBox` return them.
- Physics props vs NPCs: when a physics prop's swept path this tick intersects an NPC's OBB at speed > 250 u/s,
  apply Source-like impact damage `dmg = 0.5 * mass * speed^2 / 75000` (state it in fidelity.md as an
  approximation) and stop/deflect the prop (reflect velocity * 0.3). Don't tunnel: test the swept segment, not
  just the end position.
- Probe env: `npcs` = list of `{id, class, pos, health, alive, vel}`; `kills` = count.

## 3. Prop protection (entity provider)
- Every scenario entity gets an owner: `"owner": "world"` (default for npc_* and map-placed entities), `"owner": 1`
  (a player index; 1 = the chip owner) etc. Props the chip creates are owned by the chip owner (already true).
- Functions whose privilege has `ent=1` in `sfperms.lua` (applyDamage, applyForce*, setVelocity, setPos, remove,
  ignite, setColor, …) called on an entity the chip owner does not own → throw SF's message
  (`You're not the owner of this prop`? check SF's provider text; match it). Admin owner
  (`player_specs[1].admin`) does NOT bypass by default (matches typical CPPI setups); scenario key
  `"prop_protection": false` turns the whole check off; `"prop_protection": "admin"` lets admins bypass.
- Physics impact damage from a prop the owner owns hitting a world-owned NPC is NOT blocked (it's the engine, not
  the chip), exactly as in game.

## 4. Docs + tests
- Update `references/scenario.md` (new event, entity keys, probe names, `prop_protection`) and
  `references/fidelity.md` (what's modelled, the damage formula approximation).
- Add selftest examples under `assets/examples/` covering: leave + stale filter error, leave + net.send error,
  NPC damage/kill, prop-protection throw on a world NPC, own-prop impact damage on a world NPC with no tunnelling
  at 3500 u/s. `python3 sfsim.py selftest` must pass and must still pass the existing examples.
- Every existing chip scenario in `chips/*/` that passed before must still pass (run the ones listed in
  `scores/ultmenu/full.md` plus `chips/gman/*.json` against `chips/gman/gman.txt` and `chips/_selftest`).
  If an existing scenario breaks only because it relied on the old permissive behaviour, report it; don't hide it.

## Out of scope
- No NPC AI (no pathing, attacking, sight). No ragdolls. No changes to chips.
