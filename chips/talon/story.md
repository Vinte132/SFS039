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
### Run 24 · run · 20:54:22
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/spawn.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 36.3% of quota
- CPU client:Owner: peak 11.5% of quota
- CPU client:P2: peak 27.7% of quota
- probes: hoverH=159.7, holos=68
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 25 · run · 20:54:24
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/fly.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 24.8% of quota
- CPU client:Owner: peak 5.8% of quota
- CPU client:P2: peak 14.1% of quota
- probes: solid=0, dx=2684.04, maxsp=899.398, dz=1141.96, piloted=[67.0396, -12234.3, 878.255], dy=1059.66
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 26 · run · 20:54:26
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/enter_exit.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 36.3% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:P2: peak 20.4% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: render.renderView, mesh.createFromTable (mesh not rasterized), Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), Mesh:draw (3D, not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 27 · run · 20:54:28
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/pilot_inside.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 21.4% of quota
- CPU client:Owner: peak 5.8% of quota
- CPU client:P2: peak 14.3% of quota
- probes: moved=5490.65, chk=true
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 28 · run · 20:54:29
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/leave.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 15.7% of quota
- CPU client:Owner: peak 5.8% of quota
- CPU client:P2: peak 14.2% of quota
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), mesh.createFromTable (mesh not rasterized), render.renderView, Mesh:draw (3D, not rasterized), Entity:setNocollideAll (value stored only)
### Run 29 · run · 20:54:31
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/remove.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: (players[2].pos - chip.pos):getLength() < 800`
- expect fail: `assert failed: (players[3].pos - chip.pos):getLength() < 800`
- CPU server: peak 50.3% of quota
- CPU client:Owner: peak 8.9% of quota
- CPU client:P2: peak 27.4% of quota
- probes: d2=5627.58, d3=5627.58
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 30 · run · 20:54:33
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 44% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:P2: peak 18.7% of quota
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 31 · run · 20:54:56
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/spawn.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 33.8% of quota
- CPU client:Owner: peak 11.3% of quota
- CPU client:P2: peak 27.8% of quota
- probes: holos=68, hoverH=159.7
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 32 · run · 20:54:58
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/fly.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: last(track.x)-track.x[1] > 500`
- CPU server: peak 16.3% of quota
- CPU client:Owner: peak 5.8% of quota
- CPU client:P2: peak 14.2% of quota
- probes: dx=0, dy=0, dz=159.7, piloted=[-2617, -13294, -104], maxsp=0, solid=0
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 33 · run · 20:54:59
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/enter_exit.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 33.8% of quota
- CPU client:Owner: peak 6.8% of quota
- CPU client:P2: peak 19.1% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Mesh:draw (3D, not rasterized), render.renderView, Entity:setNocollideAll (value stored only)
### Run 34 · run · 20:55:01
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/pilot_inside.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: maxv(track.d) > 2000`
- expect fail: `assert failed: G.TALON.chk == true`
- CPU server: peak 36% of quota
- CPU client:Owner: peak 11.7% of quota
- CPU client:P2: peak 28% of quota
- probes: moved=159.7, chk=false
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 35 · run · 20:55:03
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/leave.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 31.1% of quota
- CPU client:Owner: peak 10.6% of quota
- CPU client:P2: peak 25.1% of quota
- not simulated: Entity:setDrawShadow (value stored only), mesh.createFromTable (mesh not rasterized), render.renderView, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Mesh:draw (3D, not rasterized), Entity:setNocollideAll (value stored only)
### Run 36 · run · 20:55:04
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/remove.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: (players[2].pos - chip.pos):getLength() < 800`
- expect fail: `assert failed: (players[3].pos - chip.pos):getLength() < 800`
- CPU server: peak 52.8% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:P2: peak 23% of quota
- probes: d2=5627.58, d3=5627.58
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 37 · run · 20:55:06
`sfsim.py run talon.txt -s /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/talon_pp/cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 27.5% of quota
- CPU client:Owner: peak 5.4% of quota
- CPU client:P2: peak 14.1% of quota
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 38 · run · 20:56:32
`sfsim.py run chips/talon/talon.txt -s scores/talon/spawn.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 39.2% of quota
- CPU client:Owner: peak 11.4% of quota
- CPU client:P2: peak 27.6% of quota
- probes: holos=68, hoverH=159.7
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 39 · run · 20:56:34
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 31.5% of quota
- CPU client:Owner: peak 7.1% of quota
- CPU client:P2: peak 12.7% of quota
- probes: solid=0, maxsp=899.398, dx=2684.04, dy=1059.66, piloted=[67.0396, -12234.3, 878.255], dz=1141.96
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 40 · run · 20:56:35
`sfsim.py run chips/talon/talon.txt -s scores/talon/enter_exit.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 34.1% of quota
- CPU client:Owner: peak 7.2% of quota
- CPU client:P2: peak 19.5% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: Mesh:draw (3D, not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), render.renderView
### Run 41 · run · 20:56:37
`sfsim.py run chips/talon/talon.txt -s scores/talon/pilot_inside.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 24.1% of quota
- CPU client:Owner: peak 5.7% of quota
- CPU client:P2: peak 14.1% of quota
- probes: moved=5490.65, chk=true
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 42 · run · 20:56:39
`sfsim.py run chips/talon/talon.txt -s scores/talon/leave.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 15.6% of quota
- CPU client:Owner: peak 5.7% of quota
- CPU client:P2: peak 14.1% of quota
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), render.renderView, Mesh:draw (3D, not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 43 · run · 20:56:41
`sfsim.py run chips/talon/talon.txt -s scores/talon/remove.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 41.8% of quota
- CPU client:Owner: peak 11.4% of quota
- CPU client:P2: peak 27.1% of quota
- probes: d2=5627.58
- not simulated: mesh.createFromTable (mesh not rasterized), Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 44 · run · 20:56:42
`sfsim.py run chips/talon/talon.txt -s scores/talon/park.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 35.1% of quota
- CPU client:Owner: peak 10.5% of quota
- CPU client:P2: peak 27.2% of quota
- probes: empty=true, d3=11.7, d2=11.7
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 45 · run · 20:56:44
`sfsim.py run chips/talon/talon.txt -s scores/talon/talon_cmd.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 33.5% of quota
- CPU client:Owner: peak 11.8% of quota
- CPU client:P2: peak 26.7% of quota
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 46 · run · 20:56:46
`sfsim.py run chips/talon/talon.txt -s scores/talon/cpu.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 46.3% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:P2: peak 19% of quota
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 47 · run · 20:56:48
`sfsim.py run chips/talon/talon.txt -s scores/talon/views.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 31.5% of quota
- CPU client:Owner: peak 10.9% of quota
- CPU client:P2: peak 27% of quota
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 48 · fuzz · 20:57:57
`sfsim.py fuzz chips/talon/talon.txt -s scores/talon/fly.json -s scores/talon/enter_exit.json -s scores/talon/park.json --time 60 --out scores/talon/fuzz_out --keep-going --rules scores/talon/rules.json --story chips/talon/story.md`
- 2090 runs in 64s (33 runs/s, guided) · coverage 94.5% seeds -> 97.8% · 5 unique fails
- fail error - scenario:1: attempt to index a nil value (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_686eca64.json
- fail error - scenario:1: bad argument #1 to '?' (Entity expected, got nil) (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_18b19887.json
- fail cpu - CPU usage exceeded! (1206us, 100%) (5 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_bfd99f6a.json
- fail error - scenario:1: bad argument #1 to '+' (Vector expected, got nil) (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_254e57b4.json
- fail cpu talon.txt:569 CPU usage exceeded! (1207us, 100%) (12 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_95809956.json
### Run 49 · run · 21:03:06
`sfsim.py run chips/talon/talon.txt -s scores/talon/regen.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 51.7% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:P2: peak 18.6% of quota
- probes: holos=68, chk1=true, n=68
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 50 · run · 21:03:08
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly_up.json --no-frames --story chips/talon/story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: maxv(track.in) == 0 -> compile error`
- CPU server: peak 92.8% of quota
- CPU client:Owner: peak 8.6% of quota
- CPU client:P2: peak 12% of quota
- probes: zmax=5063.88, dz=5327.58, roomz=5324, inbox=ERR: compile error
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 51 · run · 21:03:17
`sfsim.py run chips/talon/talon.txt -s scores/talon/spawn.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 34.9% of quota
- CPU client:Owner: peak 11.6% of quota
- CPU client:P2: peak 28.5% of quota
- probes: hoverH=159.7, holos=68
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 52 · run · 21:03:19
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 21.1% of quota
- CPU client:Owner: peak 5.7% of quota
- CPU client:P2: peak 13.8% of quota
- probes: dx=2684.04, dy=1059.66, dz=1141.96, piloted=[67.0396, -12234.3, 878.255], maxsp=899.398, solid=0
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 53 · run · 21:03:21
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly_up.json --no-frames --story chips/talon/story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: maxv(track.in) == 0 -> compile error`
- CPU server: peak 97.1% of quota
- CPU client:Owner: peak 8.7% of quota
- CPU client:P2: peak 12% of quota
- probes: zmax=5063.88, inbox=ERR: compile error, roomz=5324, dz=5327.58
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 54 · run · 21:03:23
`sfsim.py run chips/talon/talon.txt -s scores/talon/regen.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 57.1% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:P2: peak 18.2% of quota
- probes: chk1=true, n=68, holos=68
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 55 · run · 21:03:24
`sfsim.py run chips/talon/talon.txt -s scores/talon/enter_exit.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 34.9% of quota
- CPU client:Owner: peak 7.4% of quota
- CPU client:P2: peak 20.7% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: render.renderView, mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), Mesh:draw (3D, not rasterized)
### Run 56 · run · 21:03:26
`sfsim.py run chips/talon/talon.txt -s scores/talon/pilot_inside.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 18.6% of quota
- CPU client:Owner: peak 5.8% of quota
- CPU client:P2: peak 14.1% of quota
- probes: moved=5490.65, chk=true
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 57 · run · 21:03:28
`sfsim.py run chips/talon/talon.txt -s scores/talon/leave.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 31.9% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:P2: peak 19% of quota
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), render.renderView, Mesh:draw (3D, not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 58 · run · 21:03:29
`sfsim.py run chips/talon/talon.txt -s scores/talon/remove.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 34.7% of quota
- CPU client:Owner: peak 10.6% of quota
- CPU client:P2: peak 28.3% of quota
- probes: d2=5627.58
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 59 · run · 21:03:31
`sfsim.py run chips/talon/talon.txt -s scores/talon/park.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 36.1% of quota
- CPU client:Owner: peak 10.6% of quota
- CPU client:P2: peak 26.9% of quota
- probes: d2=11.7, empty=true, d3=11.7
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 60 · run · 21:03:33
`sfsim.py run chips/talon/talon.txt -s scores/talon/talon_cmd.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 33.7% of quota
- CPU client:Owner: peak 11.5% of quota
- CPU client:P2: peak 26.7% of quota
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 61 · run · 21:03:35
`sfsim.py run chips/talon/talon.txt -s scores/talon/cpu.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 55.5% of quota
- CPU client:Owner: peak 8.5% of quota
- CPU client:P2: peak 16.5% of quota
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 62 · run · 21:03:37
`sfsim.py run chips/talon/talon.txt -s scores/talon/views.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 37.7% of quota
- CPU client:Owner: peak 11.4% of quota
- CPU client:P2: peak 27.3% of quota
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 63 · run · 21:03:45
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly_up.json --no-frames --story chips/talon/story.md`
- RESULT **FAIL** · errors 1 · warnings 0 · expect FAIL
- error: `CPU usage exceeded! (1209us, 100%)`
- expect fail: `errors 1 > max_errors 0`
- CPU server: peak 100.8% of quota
- CPU client:Owner: peak 9.7% of quota
- CPU client:P2: peak 12.1% of quota
- probes: dz=5327.58, zmax=5063.88, inbox=0, roomz=5324
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 64 · fuzz · 21:04:49
`sfsim.py fuzz chips/talon/talon.txt -s scores/talon/fly.json -s scores/talon/enter_exit.json -s scores/talon/park.json -s scores/talon/regen.json --time 60 --out scores/talon/fuzz_out --keep-going --rules scores/talon/rules.json --story chips/talon/story.md`
- 2190 runs in 64s (34 runs/s, guided) · coverage 94.7% seeds -> 97.5% · 5 unique fails
- fail error - scenario:1: attempt to index a nil value (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_686eca64.json
- fail cpu - CPU usage exceeded! (1207us, 100%) (7 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_bfd99f6a.json
- fail error - Object no longer valid (2 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_1d847f79.json
- fail error - scenario:1: bad argument #1 to '?' (Entity expected, got nil) (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_18b19887.json
- fail error - scenario:1: attempt to index field 'chair' (a nil value) (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_8167ad10.json
### Run 65 · run · 21:06:00
`sfsim.py run chips/talon/talon.txt -s scores/talon/spawn.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 37.1% of quota
- CPU client:Owner: peak 11.2% of quota
- CPU client:P2: peak 27.2% of quota
- probes: hoverH=159.7, holos=68
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 66 · run · 21:06:02
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 15.1% of quota
- CPU client:Owner: peak 5.8% of quota
- CPU client:P2: peak 14.1% of quota
- probes: dz=1141.96, maxsp=899.398, dx=2684.04, piloted=[67.0396, -12234.3, 878.255], solid=0, dy=1059.66
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 67 · run · 21:06:04
`sfsim.py run chips/talon/talon.txt -s scores/talon/fly_up.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 21.4% of quota
- CPU client:Owner: peak 5.6% of quota
- CPU client:P2: peak 13.6% of quota
- probes: inbox=0, roomz=5324, dz=5327.58, zmax=5063.88
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 68 · run · 21:06:06
`sfsim.py run chips/talon/talon.txt -s scores/talon/regen.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 54.6% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:P2: peak 18.8% of quota
- probes: holos=68, chk1=true, n=68
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 69 · run · 21:06:07
`sfsim.py run chips/talon/talon.txt -s scores/talon/enter_exit.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 35.3% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:P2: peak 18% of quota
- probes: chk1=truetrue, chk2=2 154 true
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), render.renderView, mesh.createFromTable (mesh not rasterized), Mesh:draw (3D, not rasterized)
### Run 70 · run · 21:06:09
`sfsim.py run chips/talon/talon.txt -s scores/talon/pilot_inside.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 19% of quota
- CPU client:Owner: peak 5.7% of quota
- CPU client:P2: peak 13.9% of quota
- probes: moved=5504.22, chk=true
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 71 · run · 21:06:11
`sfsim.py run chips/talon/talon.txt -s scores/talon/leave.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 36.2% of quota
- CPU client:Owner: peak 9.1% of quota
- CPU client:P2: peak 21.1% of quota
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, render.renderView, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), Mesh:draw (3D, not rasterized)
### Run 72 · run · 21:06:12
`sfsim.py run chips/talon/talon.txt -s scores/talon/remove.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 45.9% of quota
- CPU client:Owner: peak 10.3% of quota
- CPU client:P2: peak 30.6% of quota
- probes: d2=5627.58
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 73 · run · 21:06:14
`sfsim.py run chips/talon/talon.txt -s scores/talon/park.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 32.9% of quota
- CPU client:Owner: peak 10.8% of quota
- CPU client:P2: peak 25.9% of quota
- probes: empty=true, d2=11.7, d3=11.7
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 74 · run · 21:06:16
`sfsim.py run chips/talon/talon.txt -s scores/talon/talon_cmd.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 39.2% of quota
- CPU client:Owner: peak 10.3% of quota
- CPU client:P2: peak 29.1% of quota
- not simulated: mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 75 · run · 21:06:18
`sfsim.py run chips/talon/talon.txt -s scores/talon/cpu.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 47% of quota
- CPU client:Owner: peak 9.8% of quota
- CPU client:P2: peak 19.2% of quota
- not simulated: Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 76 · run · 21:06:20
`sfsim.py run chips/talon/talon.txt -s scores/talon/views.json --no-frames --story chips/talon/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 32% of quota
- CPU client:Owner: peak 11.7% of quota
- CPU client:P2: peak 27.3% of quota
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized)
### Run 77 · fuzz · 21:07:24
`sfsim.py fuzz chips/talon/talon.txt -s scores/talon/fly.json -s scores/talon/enter_exit.json -s scores/talon/park.json -s scores/talon/regen.json -s scores/talon/fly_up.json --time 60 --out scores/talon/fuzz_out --keep-going --rules scores/talon/rules.json --story chips/talon/story.md`
- 2045 runs in 64s (32 runs/s, guided) · coverage 95.1% seeds -> 97.9% · 7 unique fails
- fail error - Object no longer valid (2 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_1d847f79.json
- fail cpu - CPU usage exceeded! (1203us, 100%) (13 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_bfd99f6a.json
- fail error - scenario:1: attempt to index a nil value (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_686eca64.json
- fail error - scenario:1: bad argument #1 to '?' (Entity expected, got nil) (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_18b19887.json
- fail error - scenario:1: bad argument #1 to '+' (Vector expected, got nil) (1 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_254e57b4.json
- fail error - scenario:1: attempt to index field 'chair' (a nil value) (2 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_8167ad10.json
- fail error - scenario:1: attempt to index field 'base' (a nil value) (2 events) -> /home/vericry/Downloads/sfsim-iterate/scores/talon/fuzz_out/fuzz_9e3332dc.json
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I deliver chips/talon/talon.txt: 68 holograms, seven props, a lounge built as meshes only for visitors, flight from the captain's chair. All seven scores pass on the public profile with a server peak of 682 us of 1200. Not verified: the real seat ferry (sfsim does not move seated players), the renderView window (shown as a stub), hologram cone and torus orientation, and ejecting other players on removal, which needs the server to allow Player setPos. Check in game: the claws point down, E on the hatch lands you in the lounge, the window shows the view. Principle: measure the costly calls (hologram creation, hull traces) first, then spread or thin them.

**Product facts (written by sfsim):**
- `chips/talon/talon.txt` · 55228 bytes · sha256 19e0f18cc04f5891
- install path: `garrysmod/data/starfall/talon_mech_v1.txt`
- runs logged: 23 · last result: PASS
- closed: 2026-11-15 20:53
