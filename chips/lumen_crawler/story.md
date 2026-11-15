# The Lumen Crawler Mech Run

> Writer's sim for: `lumen_crawler_mech.txt` · started 2026-11-14 09:28
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Upgrade

One word arrived with a path: lumen_crawler_mech.txt, 1,211 lines in the user's starfall folder, last saved
the evening before. A six-legged wall-climbing crawler built from parented holograms, driven from an invisible
seat, with the owner's client as the movement authority and 20 Hz snapshots relayed through the server to
everyone else. The last time this user sent a single word, for sfsim itself, they answered my question with
"Upgrade what you think it best", so I did not ask again. The anomaly was that the chip had never been through
the simulator that I had just taught to enforce permissions, limits and other people's clients. It declared
--@include libs/optimizer.txt and never required it, and it called file-free but permission-heavy client
functions (light.create, input.isKeyDown, render.draw3DSprite) on every viewer.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I could prove names, realms, net order, hologram counts, CPU per instance and the permission rules on a second
client. I could not see the legs move in 3D, hear the steps, or drive the seat: sfsim does not simulate
enterVehicle, so a driving test needs a test copy that forces DRIVE on the owner. The hologram budget is 200
per client and the build queue must stay under it; the client quota is 6 ms for viewers, 15 ms for the owner.
Goals, ranked: first, every error and silent failure on a non-owner client; second, CPU and hologram headroom;
third, upgrades a driver would notice. First experiment: a 6 s idle run with two players. If the viewer
client finishes with zero errors and full holograms, my suspicion about viewer permissions is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 09:28:59
`sfsim.py run lumen_crawler_mech.txt -s idle.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 0.8% of quota
- CPU client:Viewer: peak 1.7% of quota
- probes: built_owner=True, holos_cl=368, holos_owner=184
- not simulated: 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, render.draw3DSprite (3D, not rasterized), Light:setPos, Light:draw, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
The idle run proved my suspicion wrong: the viewer finished clean with 184 holograms, and light.create and input.isKeyDown are open to anyone. The real gaps were elsewhere. The source told me enterVehicle is admin-only by default, so !mech fails silently on a server the user does not own, and the 3D render hooks run only with a connected HUD. sfsim ran them for everyone, which was my bug, and I fixed it in the engine.

### Run 2 · run · 09:30:07
`sfsim.py run t_drive.txt -s drive.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: airmax=ERR: ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:395: attempt to compare number with boolean, pos=[373.686, 0, 677.374], up=[3.3597e-06, 0, 1], maxz=ERR: ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:395: attempt to compare number with boolean, maxx=ERR: ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:395: attempt to compare number with boolean
- not simulated: 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, light.create, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), Entity:emitSound (audio), Light:setPos
- frames: /tmp/sfsim/t_drive.txt/sheet.png
The first drive run walked, climbed the wall and topped it, yet the calcview tiles at t=2 and t=4.5 showed an empty floor. The chip reuses one Vector for its camera and sfsim stored the reference, so every frame was drawn from the final camera. A second sfsim bug, fixed by copying the values per frame.

### Run 3 · run · 09:30:17
`sfsim.py run t_drive.txt -s drive.json --story story.md -o /tmp/sfsim/drive`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: maxz=681.874, pos=[373.7, 0, 452.374], maxx=378.334, airmax=1, up=[2.75781e-07, 0, 1]
- not simulated: Light:draw, light.create, render.draw3DSprite (3D, not rasterized), Light:setBrightness, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setPos
- frames: /tmp/sfsim/drive/sheet.png
### Run 4 · run · 09:30:47
`sfsim.py run t_drive.txt -s drive.json --story story.md -o /tmp/sfsim/drive`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Viewer: peak 2% of quota
- probes: maxz=681.874, maxx=378.334, pos=[373.7, 0, 452.374], up=[2.75781e-07, 0, 1], airmax=1
- not simulated: light.create, Entity:setNocollideAll (value stored only), Light:draw, render.draw3DSprite (3D, not rasterized), Entity:emitSound (audio), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized
- frames: /tmp/sfsim/drive/sheet.png
### Run 5 · run · 09:31:09
`sfsim.py run t_drive.txt -s drive.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: up=[2.75781e-07, 0, 1], maxz=681.874, maxx=378.334, pos=[373.7, 0, 452.374], airmax=1
- not simulated: Entity:emitSound (audio), render.draw3DSprite (3D, not rasterized), light.create, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
I expected the unused optimizer include to save CPU if required. Runs 5 to 8 said the reverse: client think rose from 136 to 186 us on the owner and from 112 to 167 us on the viewer. The legs set new values every frame, so its dedupe only adds a lookup. I removed the dead include instead.

### Run 6 · run · 09:31:09
`sfsim.py run t_drive.txt -s drive.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: maxx=378.334, pos=[373.7, 0, 452.374], airmax=1, up=[2.75781e-07, 0, 1], maxz=681.874
- not simulated: Light:setBrightness, Entity:setDrawShadow (value stored only), Light:draw, Light:setPos, render.draw3DSprite (3D, not rasterized), Entity:emitSound (audio)
### Run 7 · run · 09:31:10
`sfsim.py run t_opt.txt -s drive.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 1.5% of quota
- CPU client:Viewer: peak 2.7% of quota
- probes: maxz=681.874, maxx=378.334, airmax=1, pos=[373.7, 0, 452.374], up=[2.75781e-07, 0, 1]
- not simulated: Entity:emitSound (audio), Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), light.create, render.draw3DSprite (3D, not rasterized), Light:draw
### Run 8 · run · 09:31:10
`sfsim.py run t_opt.txt -s drive.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 1.6% of quota
- CPU client:Viewer: peak 2.7% of quota
- probes: maxz=681.874, pos=[373.7, 0, 452.374], maxx=378.334, airmax=1, up=[2.75781e-07, 0, 1]
- not simulated: Light:setBrightness, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setPos, Entity:setNocollideAll (value stored only), Entity:emitSound (audio), render.draw3DSprite (3D, not rasterized)
### Run 9 · run · 09:32:47
`sfsim.py run t_drive.txt -s pounce.json --story story.md -o /tmp/sfsim/pounce`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1% of quota
- CPU client:Viewer: peak 1.7% of quota
- probes: up=[-1, 0, 2.72731e-07], maxx=296.657, pos=[288, 0, 7.43962], airmax=1
- not simulated: Light:setBrightness, Light:setPos, render.draw3DSprite (3D, not rasterized), Entity:setNocollideAll (value stored only), light.create, Entity:setDrawShadow (value stored only)
- frames: /tmp/sfsim/pounce/sheet.png
The first pounce landed on the wall at z=7, under the aimed point, because the launch ignored gravity. I traced the aim line and added the drop over the flight time as an upward lob.

### Run 10 · run · 09:33:05
`sfsim.py run t_drive.txt -s pounce.json --story story.md -o /tmp/sfsim/pounce`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.7% of quota
- probes: pos=[288, 0, 38.6272], up=[-1, 0, 1.36236e-07], maxx=290.837, airmax=1
- not simulated: 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:emitSound (audio), Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), light.create, Light:setBrightness
- frames: /tmp/sfsim/pounce/sheet.png
With the lob it stuck to the wall at z=38.6, against an aim height of 32. Then the regression set: !mech prints the real permission message, the stall notice fires at 142 holograms under a 150 limit, idle and drive still pass, and client CPU stayed at 1.2% owner and 1.9% viewer.

### Run 11 · run · 09:33:16
`sfsim.py run lumen_crawler_mech.txt -s chat.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 0.8% of quota
- CPU client:Viewer: peak 1.5% of quota
- not simulated: Light:setPos, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:emitSound (audio), render.draw3DSprite (3D, not rasterized), Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 12 · run · 09:33:16
`sfsim.py run lumen_crawler_mech.txt -s stall.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 0.6% of quota
- not simulated: Light:setPos, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, render.draw3DSprite (3D, not rasterized), light.create
### Run 13 · run · 09:33:16
`sfsim.py run lumen_crawler_mech.txt -s idle.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 0.8% of quota
- CPU client:Viewer: peak 1.6% of quota
- probes: holos_owner=184, holos_cl=368, built_owner=True
- not simulated: Entity:emitSound (audio), Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), light.create, Light:setBrightness, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 14 · run · 09:33:16
`sfsim.py run t_drive.txt -s drive.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: airmax=1, up=[2.75781e-07, 0, 1], pos=[373.7, 0, 452.374], maxz=681.874, maxx=378.334
- not simulated: Entity:setNocollideAll (value stored only), render.draw3DSprite (3D, not rasterized), Light:setPos, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setBrightness, light.create
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I installed the result as lumen_crawler_mech_v2.txt next to the untouched original. It has the aimed pounce on
Mouse2 + Space, a clear message when !mech is blocked, a notice when the shared hologram limit stops the build,
and no dead include. The things I could not see: whether E finds the invisible nocollided seat inside the shell,
how the pounce feels, and the glow sprites, which only a HUD-connected driver ever sees. I asked the user to
board with E, pounce at a wall and a ceiling, and send the exact error text if anything breaks.

Terminal insight: before I trust a simulator's silence about a feature, I read the gate that decides who runs
it in the real source; two of this run's three findings were gates, not code.

**Product facts (written by sfsim):**
- `lumen_crawler_mech.txt` · 63291 bytes · sha256 b00d331d76b49b22
- install path: `garrysmod/data/starfall/lumen_crawler_mech_v2.txt`
- runs logged: 14 · last result: PASS
- closed: 2026-11-14 09:33
