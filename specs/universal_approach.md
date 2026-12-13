# Universal approach to StarfallEx code

Status: sim-measured, NOT run in game. Every number below comes from `results/sfcore_bench.json`
(bench + verifier re-runs, sfsim) or `results/sfcore_research.json` (game probe data in `gamedata/cpu_*.json`).
"sim" means sfsim wall time x `lua_scale`. "game" means a per-call cost measured by `cpu_probe.txt` in a real server.

## (a) The honest scale

There is no single 100x. Gains come from a ladder of small multipliers. Compound gains above ~10x per
project are inferred until a benchmark shows them.

Per-call ladder (game data, `cpu_dedicated.json` / `cpu_x64.json`, research `judged.synthesis` P1 and `maps.costs`):

| Swap | dedicated (= public) | x64 | Source |
|---|---|---|---|
| hologram.create vs reuse (setPos) | 287.98 vs 2.12 us = 136x | 112 vs 15.01 us | game |
| find.inSphere(300) vs find.byClass | 4.83 vs 1.36 us = 3.5x | 97.53 vs 11.06 us = 8.8x | game |
| Entity:getPos vs Lua table read | 0.273 vs 0.077 us = 3.5x | 2.517 vs 0.357 us = 7.0x | game |
| trace.hull vs trace.line | 18.31 vs 9.66 us = 1.9x | 52.3 vs 26.0 us = 2.0x | game |
| json.encode (4 fields) | 16.66 us | 124.4 us | game |
| prop.create | 452.71 us = 38% of the 1200 us public tick | 430 us | game |

Whole-chip results (sfsim, `results/sfcore_bench.json`):

| Change | Result | Verdict |
|---|---|---|
| Write only changed holos, 10% change (B2A) | tick opt/base 0.21-0.31 public, 0.16-0.20 x64; base dies on the 1200 us quota, opt peaks 16.9-19.6% | PROVEN (sim) |
| Same wrapper, 100% change (B2B) | +11% mean public, +17% mean x64 | REFUTED |
| RT-cached static UI (B6) | per-frame cost ~97-98% less | NEEDS_IN_GAME (render.* not charged) |
| Parenting 50 children (B3) | x64 tick opt/base ~0.08-0.10, Lua side only | NEEDS_IN_GAME (setParent not charged) |
| K.job vs inline Lua per op (B10) | ~4.7x (step 16) to ~15x (step 1) more per op, public | NEEDS_IN_GAME (cpuUsed/resume not charged) |
| Live server setter skip (repo) | 10.0% -> 6.63% of quota (`chip_optimizer/story.md:669`) | game |

Branch matters more than code style: SF calls cost 5-20x more on x64/singleplayer
(Holo_setPos 2.12 / 15.01 / 17.25 us dedicated / x64 / singleplayer). Pure Lua costs about the same on all.

## (b) The rules

Each rule has its proof. A rule without a passing benchmark is marked.

1. **Measure the branch, do not guess.** Test on `cpu_profile` public (server, 1200 us) and x64 (client).
   Proof: same setPos costs 2.12 vs 15.01 us (game). B2A base dies on both the public (1200 us) and x64 (5000 us) quotas; opt survives both.
2. **Write only what changed, when few things change.** Cache last values. Skip the setter under eps.
   Proof: B2A, PROVEN, saves 69-84% tick time. Live 10.0% -> 6.63%.
   Limit: when every part changes every tick, the check is pure overhead. B2B REFUTED (+11% public, +17% x64).
   Use `K.set.raw(h)` or call the setter directly for always-moving parts.
3. **Create once, reuse forever.** Spawn through one gated queue. Hide with alpha 0. Pool.
   Proof: create 287.98 us vs setPos 2.12 us (136x, game). B9 (pool vs create/remove) NOT_RUN.
4. **Cross the SF boundary once.** Read engine state into Lua tables at a rate class. Compute on numbers.
   Proof: getPos 3.5x / 7.0x a table read; find.byClass 3.5x / 8.8x cheaper than inSphere (game, per call).
   B4 (whole-chip snapshot) NOT_RUN: the per-call ratio is proven, the chip-level ratio is not.
5. **Budgets are fractions of cpuMax(), never seconds.** Sustained mean <= 50% of quota.
   Proof (repo bug): talon died at 'CPU usage exceeded! (1209us, 100%)' with absolute caps
   (`talon.txt:206` 0.00035, `:688` 0.0025 = 2x public quota). B1 NOT_RUN.
   K.job slices cost real overhead in sim (B10: 0.56-0.63 us/op at step 16 vs 0.125-0.136 inline, public).
   Use jobs for heavy, spiky work (spawns, builds, scans). Do not wrap cheap Lua loops in a job.
6. **Rate classes.** Frame hooks do math, setters and blits only. find, trace, net, spawn and file run at
   2-20 Hz from a few named timers, each with a visible() predicate.
   Proof (repo bug): ultmenu hidden tabs kept costing CPU; fixed in commit abb62ab (`specs/ultmenu_tabs.md:36-51`).
7. **Never keep a stale entity.** Prune every cached list with isValid on read. pcall only around spawn,
   permission, file, http and coroutine.resume (SF resume is not protected).
   Proof (repo bug): gman crash on send to a gone player (`specs/gman.md:24-28`). B5, B8 NOT_RUN.
8. **Gate before acting.** Check `hologram.canSpawn`, `prop.canSpawn`, `net.getBitsLeft`,
   `timer.getTimersLeft` before the call. Never find a limit by catching its error.
   Proof: none by benchmark (cost of the gate queries is unmeasured). Kept: it removes a class of errors.
9. **Cache static drawing in a render target.** Redraw only when dirty. Blit once per frame.
   Proof: B6, ~97% less per frame in sim; NEEDS_IN_GAME (render.* not charged, GPU not modelled).
   Earlier repo sim: 45.5% / 82.0% less (`chip_optimizer/story.md:505,545`).
10. **Prefer engine-side work, but prove it.** setParent, setLocalAngularVelocity, setMesh, listeners.
    Proof: B3 same world transform, x64 Lua side ~90% less; engine cost NOT charged. NEEDS_IN_GAME.

Dropped or marked:
- "Compile specs, don't interpret" (P5): B10-spec shows spec/closures 0.92-1.89, noise as large as the effect.
  Not a proven speed rule. Keep it only as a readability habit.
- "Core overhead <= 10%" (B10): refuted in every sim run; NEEDS_IN_GAME. Do not claim cheap scheduling.
- "Dirty writers cost <= 10% at full change" (B2B): REFUTED. Folded into rule 2 as a limit.

## (c) The sfcore API

File: `chips/sfcore/sfcore.txt` (394 lines, shared). One global table `K`. Include the file, then
`require("sfcore.txt")`. S = server only, C = client only.

- `K.cfg` (jobFrac 0.15, avgFrac 0.5, stepEvery 16, spawnPerTick 1, netMax 7000, netHz 10, netFull 2, eps 0.01, cleanOnRemove true)
- `K.configure(t)`: copy known keys into K.cfg. Call before the first job or net use.
- `K.err.msg(e)`, `K.err.try(fn, ...) -> ok, result|msg`, `K.err.note(code, msg)` (10 s per code, ring of 32 in `K.err.ring`)
- `K.job.add(name, fn, onDone)`, `K.job.step(n)`, `K.job.wait()`, `K.job.every(name, hz, fn, visibleFn)`, `K.job.count()`
- `K.ent.holo(tag, pos, ang, model, scale, cb)`, `K.ent.prop(tag, pos, ang, model, frozen, cb)` (S),
  `K.ent.v(e)`, `K.ent.list(tag)`, `K.ent.get(tag)`, `K.ent.put(e)`, `K.ent.clean()`, `K.ent.pending()`
- `K.set.pos(h,x,y,z)`, `K.set.ang(h,p,y,r)`, `K.set.col(h,r,g,b,a)` (return true when written), `K.set.rig(root, kids)`, `K.set.raw(h)`
- `K.net.def(name, fields, opts)` with fields `{{key, 'i'|'u'|'b', bits, scale}}`; `K.net.set(name, key, val)` (S);
  `K.net.on(name, fn(vals, ply))` (C); `K.net.vals(name)`; `K.net.ready()` (S); `K.net.recv(name, fn(len, ply))` (S);
  `K.net.blob(name, str, targets)`; `K.net.onblob(name, fn(str, ply))`
- `K.bake.rt(name, w, h, drawFn(x,y,w,h))` (C), `K.bake.blit(widget, x, y)` (C). Set `widget.dirty = true` to redraw.

Not in sfcore (designed, not built): `K.q` governor, `K.bake.mat`, `K.bake.mesh`.
Known costs: one-time load 1.7-4.4 ms main on public in sim (above the 1200 us quota for that tick);
the think hook and net timer start only on first `K.job.add` / server `K.net.def`.

```lua
--@name rig_example
--@shared
--@include sfcore.txt
require("sfcore.txt")
K.configure({ spawnPerTick = 1 })
K.net.def("s", { { "hp", "u", 7 }, { "on", "b" } })
if SERVER then
    local hs, rigged, base = {}, false, chip():getPos()
    K.job.add("build", function()
        for i = 1, 20 do
            K.ent.holo("rig", base + Vector(0, 0, 10 * i), Angle(), "models/holograms/cube.mdl", Vector(1, 1, 1), function(h) hs[#hs + 1] = h end)
            K.job.step()
        end
    end)
    K.job.every("anim", 20, function()
        local r = K.ent.v(hs[1]) if not r then return end
        if not rigged and #hs == 20 then K.set.rig(r, { unpack(hs, 2) }) rigged = true end
        K.set.pos(r, base.x, base.y, base.z + 40 + math.sin(timer.curtime()) * 5)
    end)
    K.job.every("vals", 10, function() K.net.set("s", "hp", 50) K.net.set("s", "on", true) end)
else
    K.net.on("s", function(v) print(v.hp, v.on) end)
end
```

The example passes sfsim (5 s default profile, errors 0, warnings 0). Not run in game.

## (d) Recipes per project type

| Type | K modules | Core SF functions |
|---|---|---|
| HUD | K.bake, K.net.on, K.job.every | render.createFont (top level), render.drawTexturedRectUV, render.drawSimpleText, render.pushMatrix, render.isHUDActive, hook drawhud |
| 3D screen / RT | K.net, K.bake | render.createRenderTarget, render.selectRenderTarget, render.setRenderTargetTexture, Material:setTextureRenderTarget, Entity:setMesh, Entity:setMeshMaterial, hook renderoffscreen |
| Hologram rig | K.ent.holo, K.set (rig + root setters), K.job | hologram.create, hologram.canSpawn, Entity:setParent, Hologram:setLocalAngularVelocity (S), Hologram:setRenderMatrix (C) |
| Prop / NPC logic | K.job.every, K.ent.list, K.ent.prop, K.ent.v | find.byClass, trace.line, PhysObj:setVelocity via getPhysicsObject(), Entity:addCollisionListener, game.blastDamage, prop.canSpawn |
| Multiplayer net sync | K.net.def/set/on/ready/recv, K.net.blob | net.writeUInt, net.writeInt, net.writeBit, net.getBitsLeft, net.send(target, true), net.writeStream, hook clientinitialized |
| Game loop | K.job.every, K.set, K.ent, K.net, K.cfg | timer.curtime, cpuAverage, cpuMax, plain Lua tables; unique probe table (e.g. GAMEX) |
| Menu / UI | K.bake, K.job.every(name, hz, fn, visibleFn) | render.drawTexturedRectUV, render.selectRenderTarget, string.find(s, sep, i, true) + string.sub |

Recipe notes (from research `project_recipes`):
- HUD: static frame and slow values in baked widgets, dirty from K.net.on or a 2-10 Hz timer. Live text drawn directly. Proof: B6 (NEEDS_IN_GAME).
- 3D screen: draw into the RT only when dirty; one atlas for many widgets (20-RT cap). In-game visual check required.
- Rig: spawns at spawnPerTick 1 (288 us each). Parent rigid groups; write only roots. Use `K.set.raw` for parts that move every tick (B2B).
- Prop/NPC: 5-10 Hz snapshot into Lua arrays, then dist^2 in Lua. trace.line over hull. Move props through the physics object.
- Net: positions as int16 relative to a centre, yaw u10, inputs as bits at 15 Hz; pump 10-20 Hz, dirty only, ready players only.
- Game loop: fixed step from a 10-20 Hz timer; game objects are Lua tables; every rule number in CFG; `cleanOnRemove = false` in scenarios.
- Menu: one RT per menu, redrawn on input or data change; hit-test cached rects in Lua; hidden tabs pass a visible() predicate.

## (e) Core SF functions with most leverage, per domain

All names checked in the API index (`sfsim.py api`). Gains marked INFERRED in research are not measured.
- **Runtime/CPU**: cpuUsed, cpuAverage, cpuMax, coroutine.create, coroutine.resume, coroutine.yield, timer.create, timer.getTimersLeft, hook.runRemote.
- **Server world**: find.byClass (3.5x/8.8x vs find.inSphere, game), trace.line (1.9x/2.0x vs trace.hull, game), Entity:addCollisionListener (INFERRED), trace.intersectRayWithOBB (INFERRED), prop.createCustom (INFERRED), game.blastDamage (INFERRED), PhysObj:setVelocity (Entity:setVelocity does nothing on physics props).
- **Spawning/limits**: hologram.create (288 us), hologram.canSpawn, hologram.hologramsLeft, prop.create (453 us), prop.canSpawn, prop.propsLeft, mesh.trianglesLeft.
- **Holograms**: Hologram:setPos (2.12 us), Hologram:setAngles (1.385 us), Entity:setColor (3.367 us), Entity:setParent, Hologram:setLocalAngularVelocity, Hologram:setRenderMatrix (client).
- **Render (client)**: render.createRenderTarget, render.selectRenderTarget, render.setRenderTargetTexture, render.drawTexturedRectUV, render.pushMatrix, Material:setTextureRenderTarget, mesh.createFromTable, Entity:setMesh, Entity:setMeshMaterial, Entity:setRenderBounds. No client call has a game cost yet.
- **Net**: net.writeUInt, net.writeInt, net.writeBit, net.getBitsLeft, net.send, net.writeStream, net.readStream, bit.stringstream, bit.compress. Sizes: writeVector 96 bits vs 3x writeInt(16) 48 bits; one message ~8000 bytes; burst 40000 bits/s, cap 80000.

## (f) Not proven: in-game checks

Run in game on the public server (gm_graveltown, 1200 us) and on an x64 client. Read the CPU with
`print(cpuAverage() * 1e6)` once per second, or the cpu_governor readout.

1. **Public per-call costs.** `cpu_public.json` copies the dedicated numbers. Run `chips/fidelity_probes/cpu_probe.txt`
   unchanged on the public server and save the `CPU {...}` lines.
2. **cpuUsed and coroutine.resume cost (B10, rule 5, stepEvery default 16).** Add to `cpu_probe.txt`:
   ```lua
   local co = coroutine.create(function() while true do coroutine.yield() end end)   -- above TESTS
   { "cpuUsed",          3000, function(i) local c = cpuUsed() end },
   { "coroutine_resume", 3000, function(i) coroutine.resume(co) end },
   ```
   Then set `stepEvery` so the check costs < 10% of the ops between checks.
3. **setParent and angular velocity (B3, rule 10).** Add:
   ```lua
   local holo2 = hologram.create(base + Vector(0, 0, 60), Angle(), "models/holograms/cube.mdl")   -- above TESTS
   { "Holo_setParent",   1000, function(i) holo2:setParent(i % 2 == 0 and holo or nil) end },
   { "Holo_setLocalAngVel", 1500, function(i) holo:setLocalAngularVelocity(Angle(0, i % 360, 0)) end },
   ```
   Remove `holo2` with `holo` at the end (probe header then says 42 holograms). Then run `B3_base.txt` and
   `B3_opt.txt` and compare the CPU readout; check by eye that the 50 children follow the root.
4. **Client render cost (B6, rule 9).** cpu_probe is server-only. Place `B6_base.txt` and `B6_opt.txt` on a screen,
   read the client `cpuAverage()` on a second player. The sim says ~97% less; the claim to check is 45-82%.
5. **K.set at full change (B2B).** Run `B2_base.txt` / `B2_opt.txt` with `every=1` on public. Expect opt not cheaper.
6. **sfcore load spike.** Place `bundles/sfcore_demo.txt` on the public server. Check it does not die in the first
   tick (sim main 1.7-4.4 ms vs 1200 us quota; the kill uses a 100-tick average).
7. **Spec vs closures under the JIT (B10-spec).** Run `B10_base.txt` with `mode=spec` and `B10_opt_direct.txt` in game.
8. **Not run at all:** B1 (job keeps spend under jobFrac), B4 (snapshot vs per-consumer find), B5 (trace.line + pruned
   filter), B7 (schema bits vs writeTable), B8 (ready set), B9 (pool vs create/remove). Also not exercised by the demo:
   `K.net.blob`, `K.ent.prop`.
