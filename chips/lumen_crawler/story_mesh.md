# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 10:41
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** make the room much larger try to get the exact room in the image and blueprints, you can use holo intead of props for higher fidelity

The user wanted the room much larger and as close as possible to the SD-6 cutaway and blueprint, and offered
holograms instead of props. The Titan then had a 285 x 190 box cabin of 36 props: flat walls, couches and a
square workbench, inside a shell of 27 hologram parts. The image shows something no prop room can: walls that are
the curved inside of the hull, a domed ceiling with a warm cove, a horseshoe bench round a glowing table, a
wrap-around console with holographic screens, and server racks full of lights. The anomaly was the budget. The
offer of holograms ran into a hard wall: 200 per player, and the legs, eye and pods already took 155.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
The StarfallEx source gave the way out: Entity:setMesh puts a whole mesh on one hologram, drawn through
GetRenderMesh for every player, with no HUD and no draw-triangle burst. So the hull, cabin and furniture
become meshes on 5 holograms with baked light, and props stay only as invisible colliders and seats. Budgets:
mesh build CPU on a viewer's 6 ms quota, so a coroutine yields at 25% of the quota per frame; holograms about
166 of 200. sfsim cannot rasterize meshes, so I added SFSIM_MESHDUMP and tools/meshview.py to render the dumped
vertices from chosen cameras. First experiment: build the meshes in a 16 s idle run. Failure: an error, a
viewer over its quota, or a room that does not read as the image in the preview.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 10:41:45
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_mesh.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 4.5% of quota
- CPU client:Viewer: peak 12.7% of quota
- probes: tris=18644, holos=159, mh=5, mesh=True, built=True, pz=107
- not simulated: Light:draw, light.create, Entity:emitSound (audio), Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), Entity:setDrawShadow (value stored only)
Before this run two attempts had died on my own mistakes. The first treated StarfallEx's coroutine.resume as protected; it returns the yielded values, so a normal yield looked like a failure. The second called H from a function written above H's local. With both fixed, the idle run built 18,644 triangles on 5 hologram meshes; the viewer peaked at 12.7% of its quota while the coroutine spread the work.

### Run 2 · run · 10:41:45
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_mesh.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 4.2% of quota
- CPU client:Viewer: peak 13% of quota
- probes: n=35, hatch=125.206, door=-22
- not simulated: Entity:setRenderBounds (value stored only), Light:draw, Entity:emitSound (audio), Entity:setNocollideAll (value stored only), Light:setPos, Entity:setDrawShadow (value stored only)
Parking still opened the rear door to 125.2 degrees and the bulkhead door slid to -22 for a player beside it; 35 invisible props were built. The meshview render of the dump showed the room I was after: a horseshoe bench round a glowing table, a warm cove in the dome, an arch into a cockpit of leaning blue screens, racks of lights behind the bulkhead.

### Run 3 · run · 10:41:46
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_mesh.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 4.6% of quota
- CPU client:Viewer: peak 11.1% of quota
- probes: maxx=537.295, pos=[525.012, 0, 283.275], up=[-0.999999, 0, 0.00107467]
- not simulated: Light:draw, Entity:emitSound (audio), light.create, Entity:setMeshMaterial (value stored only), Entity:setRenderBounds (value stored only), Light:setBrightness
Climbing still worked with the heavier body: on the wall at x=525, 175 off the face. The knees stood at 277 to 327 against a hull top of 295, so the legs still arch at the hull line. The real server then spawned all 35 colliders with no errors at 1.9% peak.

### Run 4 · run · 10:41:46
`sfsim.py run t_titan_drive.txt -s titan_legs.json --story story_mesh.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 4.5% of quota
- CPU client:Viewer: peak 12.8% of quota
- probes: foot1=[398.036, 329.795, 170.624], knee3=[9.63728, 218.134, 284.689], foot3=[26.5402, 351.668, 106.64], knee5=[-223.266, 190.868, 277.414], knee1=[242.453, 169.497, 327.207], foot5=[-336.255, 307.388, 106.64]
- not simulated: Entity:emitSound (audio), Light:setPos, Entity:setMesh (value stored only), Entity:setMeshMaterial (value stored only), mesh.createFromTable (mesh not rasterized), light.create
### Run 5 · run · 10:43:02
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_mesh.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 6% of quota
- CPU client:Viewer: peak 13.5% of quota
- probes: built=True, mesh=True, tris=18644, holos=159, mh=5, pz=107
- not simulated: Entity:setNocollideAll (value stored only), Entity:setMesh (value stored only), Entity:setMeshMaterial (value stored only), Entity:setRenderBounds (value stored only), Light:draw, Entity:emitSound (audio)
### Run 6 · run · 10:43:35
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_mesh.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 4.7% of quota
- CPU client:Viewer: peak 12.5% of quota
- probes: tris=18644, mesh=True, holos=159, built=True, mh=5, pz=107
- not simulated: Entity:setMesh (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setRenderBounds (value stored only), render.draw3DSprite (3D, not rasterized), Light:setPos, Entity:setDrawShadow (value stored only)
### Run 7 · run · 10:43:36
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_mesh.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 4.7% of quota
- CPU client:Viewer: peak 12.3% of quota
- probes: door=-22, hatch=125.206, n=35
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), Entity:setMesh (value stored only), Entity:setMeshMaterial (value stored only), Light:setPos, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I replaced lumen_titan.txt and kept the box-cabin build as lumen_titan_v3_backup.txt. The cabin is now the
curved inside of a 9.3 m pod: floor 6.5 x 4.2 m, dome up to 3 m, a cockpit with two bucket seats, a wrap-around
console of seven screens, a radar table and an overhead panel; a lounge with a horseshoe bench for six, a lit
holo-table, a warm cove, shelves with plants and long side windows; a utility bay with two light-studded racks
and a workstation behind a sliding bulkhead. Unverified: how the unlit meshes read under real map light, mesh
build time on a slow client, and whether the invisible colliders line up with the drawn walls everywhere. I
asked the user for screenshots from the same three spots.

Terminal insight: when an engine caps the parts I can place, I look for the call that draws many parts as one;
setMesh on a single hologram turned a 200-hologram limit into an 18,000-triangle room.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 103274 bytes · sha256 d925d79471846315
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 7 · last result: PASS
- closed: 2026-11-14 10:43
