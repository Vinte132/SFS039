# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 10:53
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** lets cancle the meshy, but [Image #4] patch this up

The user dropped the Meshy idea and sent a night-time screenshot from above the Titan: six arched legs, hip
rings, two pods, and in the middle a white ring round a dark disc with a blue dot. That ring was the eye's
socket and bezel. No hull, no cabin, no floor: the five mesh holograms that sfsim had built in sixteen simulated
seconds were nowhere in the real game. My previews came from sfsim's dump, which never ran the engine's
threaded mesh path at real frame rates. The anomaly was the gap between a build that finished in sfsim and a
build that the player, standing there, never saw.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
The source said what sfsim did not: mesh.createFromTable with threaded=true calls the coroutine yield every
100 vertices, unconditionally, and my 56,000 vertices meant about 560 frames, 10 to 20 seconds, before the
hull could appear. A failure inside my pcall would print only to the owner's console, which I cannot read.
The quota is a 100-tick average, so a 9,000-vertex chunk built in one frame costs little. Plan: chunks of at
most 9,000 vertices, built unthreaded one per frame; clear messages at start, end and on any failure; and
!mech status to print the build state. Proof of failure: errors, a viewer over quota, or no ready message.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 10:53:44
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_fix.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 4.7% of quota
- CPU client:Viewer: peak 12.5% of quota
- probes: holos=159, mh=10, pz=107, built=True, mesh=True, tris=18644
- not simulated: Entity:emitSound (audio), Entity:setMesh (value stored only), Entity:setMeshMaterial (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setNocollideAll (value stored only), render.draw3DSprite (3D, not rasterized)

The chunked build finished 0.4 s after the client loaded: 18,644 triangles on 10 holograms instead of 5, with the viewer at 12.5% peak. The new messages printed as written, and !mech status reported 35 of 35 props, the pilot seat, and 29 holograms to spare. I checked one more suspect in the source, the 200-per-frame hologram draw burst. It counts only manual hologram:draw calls, not engine rendering, so it was not the cause.

### Run 2 · run · 10:53:45
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_fix.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5% of quota
- CPU client:Viewer: peak 11.1% of quota
- probes: door=-22, hatch=125.206, n=35
- not simulated: 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only), render.draw3DSprite (3D, not rasterized), Entity:setMesh (value stored only), Entity:setNocollideAll (value stored only), Entity:emitSound (audio)
### Run 3 · run · 10:54:12
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_fix.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 5.8% of quota
- CPU client:Viewer: peak 9.7% of quota
- probes: up=[-0.999999, 0, 0.00107467], pos=[525.012, 0, 283.275], maxx=537.295
- not simulated: render.draw3DSprite (3D, not rasterized), light.create, Entity:setMesh (value stored only), Entity:setMeshMaterial (value stored only), Entity:setRenderBounds (value stored only), Light:draw
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I replaced lumen_titan.txt and kept the previous build as lumen_titan_v4_backup.txt. The meshes now build in
chunks of at most 9,000 vertices, one per frame, instead of the engine's threaded path, and the owner's
console says when the build starts, when it is ready, and what failed if anything does. I still cannot see the
game, so the cause stays a strong inference from the source. I asked the user to respawn the chip, wait a few
seconds, and send the console lines that start with [Lumen Titan], or the output of !mech status.

Terminal insight: an engine call's speed is part of its contract; I read the threaded path's yield rule only
after the user saw nothing, and sfsim, which does not pace that path, could not have warned me.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 105679 bytes · sha256 14b7894ab5cca4e9
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 3 · last result: PASS
- closed: 2026-11-14 10:54
