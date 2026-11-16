# The Talon Run

> Writer's sim for: `chips/talon/talon.txt` · started 2026-11-15 20:44
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Make new chip brand new mech, have internal luxury room inside the mech. (spec: specs/talon.md; flying black gunship-mech with two clawed arms, hatch to a luxury lounge in a pocket room, captain's chair flight)

I received a brief from the orchestrator: build specs/talon.md as a new chip, chips/talon/talon.txt, a hovering black gunship-mech with two clawed arms and a luxury lounge inside, based on a reference image of a red-eyed egg-shaped mech. The repo had two chips I was told to reuse: Pocket Portal (hidden room under the sky, shown only to players with a HUD) and G-Man (seat, client input, chase camera). Nothing for Talon existed yet. The anomaly: a chip cannot move players or make a room bigger than its body, so the lounge has to be a pocket room far above the map and the mech a separate invisible prop that flies while the pilot stays seated in the stationary room. The public server (1200 us quota, gm_graveltown) sets the budgets.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I know the realms and API from the index. I cannot know how the real seat ferry, renderView window or hologram cone orientation behave: sfsim draws holograms as boxes and runs renderView as a no-op. Budgets: 80 holograms, props limited to base, three seats and six shell plates, no per-tick net (inputs at 15 Hz), CPU average under 1200 us on the public profile. Goals in order: zero errors, enter/exit via seats, flying that never enters geometry, CPU, then looks. First experiment: run spawn.json; if holograms exceed 80 or any ASSET warning appears, my part list is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 20:44:29
`sfsim.py run chips/talon/talon.txt -s scores/talon/spawn.json --story chips/talon/story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `cpu peak 82.0% > 60%`
- expect fail: `assert error: TALON.built == true -> expr:1: attempt to index global 'TALON' (a nil value)`
- expect fail: `assert error: TALON.P.base ~= nil -> expr:1: attempt to index global 'TALON' (a nil value)`
- CPU server: peak 82% of quota
- CPU client:Owner: peak 0.7% of quota
- CPU client:P2: peak 0.3% of quota
- probes: baseZ=0, holos=68
- not simulated: Entity:setNocollideAll (value stored only), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 2 · run · 20:44:51
`sfsim.py run chips/talon/talon.txt -s scores/talon/spawn.json --story chips/talon/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 32.7% of quota
- CPU client:Owner: peak 0.5% of quota
- CPU client:P2: peak 0.3% of quota
- probes: holos=68, baseZ=0
- not simulated: Entity:setNocollideAll (value stored only), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 3 · run · 20:45:08
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly.json --story chips/talon/story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- expect fail: `assert error: last(track.x)-track.x[1] > 500 -> expr:1: attempt to perform arithmetic on a boolean value`
- expect fail: `assert error: maxv(track.z) - track.z[1] > 20 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:629: attempt to compare number with boolean`
- CPU server: peak 57.7% of quota
- CPU client:Owner: peak 1.8% of quota
- CPU client:P2: peak 0.3% of quota
- probes: dz=ERR: expr:1: attempt to perform arithmetic on a boolean value, maxsp=0, piloted=[-2617, -13294, -104], dx=ERR: expr:1: attempt to perform arithmetic on a boolean value, dy=ERR: expr:1: attempt to perform arithmetic on a boolean value
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 4 · run · 20:45:22
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly.json --story chips/talon/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 43.7% of quota
- CPU client:Owner: peak 7.7% of quota
- CPU client:P2: peak 0.2% of quota
- probes: piloted=[67.0396, -12234.3, 878.255], dx=2684.04, dy=1059.66, dz=1141.96, maxsp=899.398
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 5 · run · 20:47:56
`sfsim.py run chips/talon/talon.txt -s scores/talon/enter_exit.json --no-frames --story chips/talon/story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: G.TALON.chk1.lounge == true and G.TALON.chk1.out == true`
- CPU server: peak 18.1% of quota
- CPU client:Owner: peak 0.3% of quota
- CPU client:P2: peak 16% of quota
- probes: chk1=nilfalse, chk2=2 144 true
- not simulated: mesh.createFromTable (mesh not rasterized), render.renderView, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), Mesh:draw (3D, not rasterized)
### Run 6 · run · 20:47:58
`sfsim.py run chips/talon/talon.txt -s scores/talon/pilot_inside.json --no-frames --story chips/talon/story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: (function() local c = G.TALON.P.chair local o = G.TALON.SITE.o local p = c:getPos() return c:getDriver() == G.owner() and math.abs(p.x-o.x) < 320 `
- CPU server: peak 15% of quota
- CPU client:Owner: peak 6.5% of quota
- CPU client:P2: peak 0.2% of quota
- probes: moved=5490.65
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 7 · run · 20:48:18
`sfsim.py run chips/talon/talon.txt -s scores/talon/enter_exit.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 38.3% of quota
- CPU client:Owner: peak 7.7% of quota
- CPU client:P2: peak 17.4% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), render.renderView, Mesh:draw (3D, not rasterized)
### Run 8 · run · 20:48:20
`sfsim.py run chips/talon/talon.txt -s scores/talon/pilot_inside.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 14.8% of quota
- CPU client:Owner: peak 5.2% of quota
- CPU client:P2: peak 12.7% of quota
- probes: moved=5490.65, chk=true
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 9 · run · 20:48:31
`sfsim.py run chips/talon/talon.txt -s scores/talon/enter_exit.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 36.5% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:P2: peak 17.2% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: Mesh:draw (3D, not rasterized), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), render.renderView
### Run 10 · run · 20:49:12
`sfsim.py run chips/talon/talon.txt -s scores/talon/leave.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 16.1% of quota
- CPU client:Owner: peak 5.6% of quota
- CPU client:P2: peak 13.5% of quota
- not simulated: Mesh:draw (3D, not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, render.renderView, Entity:setDrawShadow (value stored only), mesh.createFromTable (mesh not rasterized), Entity:setNocollideAll (value stored only)
### Run 11 · run · 20:49:13
`sfsim.py run chips/talon/talon.txt -s scores/talon/remove.json --no-frames --story chips/talon/story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: (players[2].pos - chip.pos):getLength() < 800`
- expect fail: `assert failed: (players[3].pos - chip.pos):getLength() < 800`
- CPU server: peak 33.7% of quota
- CPU client:Owner: peak 11.2% of quota
- CPU client:P2: peak 25.6% of quota
- probes: d2=5627.58, d3=5627.58
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 12 · run · 20:49:15
`sfsim.py run chips/talon/talon.txt -s scores/talon/cpu.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 60.3% of quota
- CPU client:Owner: peak 14.8% of quota
- CPU client:P2: peak 16.6% of quota
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 13 · run · 20:49:40
`sfsim.py run chips/talon/talon.txt -s scores/talon/remove.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 31.9% of quota
- CPU client:Owner: peak 12.1% of quota
- CPU client:P2: peak 26.2% of quota
- probes: d2=11.7, d3=11.7
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 14 · run · 20:49:47
`sfsim.py run chips/talon/talon.txt -s scores/talon/spawn.json --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 33.6% of quota
- CPU client:Owner: peak 11.7% of quota
- CPU client:P2: peak 26.9% of quota
- probes: holos=68, hoverH=159.7
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
- frames: /tmp/sfsim/talon.txt/sheet.png
### Run 15 · fuzz · 20:52:31
`sfsim.py fuzz chips/talon/talon.txt -s scores/talon/fly.json -s scores/talon/enter_exit.json -s scores/talon/leave.json --time 60 --out scores/talon/fuzz_out --keep-going --rules scores/talon/rules.json --story chips/talon/story.md`
- 1733 runs in 64s (27 runs/s, guided) · coverage 94.5% seeds -> 97.4% · 3 unique fails
- fail cpu - CPU usage exceeded! (1271us, 105%) (5 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_bfd99f6a.json
- fail error - scenario:1: bad argument #1 to '?' (Entity expected, got nil) (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_18b19887.json
- fail error - scenario:1: attempt to index a nil value (2 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_686eca64.json
### Run 16 · run · 20:53:01
`sfsim.py run chips/talon/talon.txt -s scores/talon/spawn.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 39.4% of quota
- CPU client:Owner: peak 10.6% of quota
- CPU client:P2: peak 25.1% of quota
- probes: holos=68, hoverH=159.7
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 17 · run · 20:53:02
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 25.8% of quota
- CPU client:Owner: peak 5.9% of quota
- CPU client:P2: peak 13.4% of quota
- probes: piloted=[67.0396, -12234.3, 878.255], dx=2684.04, dy=1059.66, dz=1141.96, maxsp=899.398, solid=0
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 18 · run · 20:53:04
`sfsim.py run chips/talon/talon.txt -s scores/talon/enter_exit.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 19.4% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:P2: peak 18% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: mesh.createFromTable (mesh not rasterized), render.renderView, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), Mesh:draw (3D, not rasterized)
### Run 19 · run · 20:53:06
`sfsim.py run chips/talon/talon.txt -s scores/talon/pilot_inside.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 20.8% of quota
- CPU client:Owner: peak 5.6% of quota
- CPU client:P2: peak 13.8% of quota
- probes: moved=5490.65, chk=true
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 20 · run · 20:53:08
`sfsim.py run chips/talon/talon.txt -s scores/talon/leave.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 22.9% of quota
- CPU client:Owner: peak 6% of quota
- CPU client:P2: peak 14.4% of quota
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), mesh.createFromTable (mesh not rasterized), render.renderView, Mesh:draw (3D, not rasterized), Entity:setNocollideAll (value stored only)
### Run 21 · run · 20:53:09
`sfsim.py run chips/talon/talon.txt -s scores/talon/remove.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 33.1% of quota
- CPU client:Owner: peak 11.4% of quota
- CPU client:P2: peak 26.1% of quota
- probes: d2=11.7, d3=11.7
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 22 · run · 20:53:12
`sfsim.py run chips/talon/talon.txt -s scores/talon/cpu.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 56.9% of quota
- CPU client:Owner: peak 15.3% of quota
- CPU client:P2: peak 15.6% of quota
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 23 · run · 20:53:13
`sfsim.py run chips/talon/talon.txt -s scores/talon/views.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 36.4% of quota
- CPU client:Owner: peak 9.9% of quota
- CPU client:P2: peak 23.1% of quota
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I deliver chips/talon/talon.txt: 68 holograms, seven props, a lounge built as meshes only for visitors, flight from the captain's chair. All seven scores pass on the public profile with a server peak of 682 us of 1200. Not verified: the real seat ferry (sfsim does not move seated players), the renderView window (shown as a stub), hologram cone and torus orientation, and ejecting other players on removal, which needs the server to allow Player setPos. Check in game: the claws point down, E on the hatch lands you in the lounge, the window shows the view. Principle: measure the costly calls (hologram creation, hull traces) first, then spread or thin them.

**Product facts (written by sfsim):**
- `chips/talon/talon.txt` · 55228 bytes · sha256 19e0f18cc04f5891
- install path: `garrysmod/data/starfall/talon_mech_v1.txt`
- runs logged: 23 · last result: PASS
- closed: 2026-11-15 20:53
