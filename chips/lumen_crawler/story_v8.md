# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 11:14
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** looks better can you adjust the head room near cockpit and overal texture upgrade expand the room more for more walking

The depth fix worked: the user's screenshot from the lounge showed the room the meshes describe, the warm cove,
the horseshoe bench, the glowing table, the arch into a cockpit of blue screens. They asked for three things:
more headroom near the cockpit, better textures overall, and more room to walk. A second screenshot arrived
while I worked, from above at night: the hull now whole, but glowing white against a dark car park. Every
surface was a flat vertex colour on a white texture, unlit, so the hull ignored the night entirely. The cockpit
arch hung 112 units over the floor, and the walkway beside the bench was 60 units wide.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I decoded the candidate VTFs from the game's VPKs to look at them and measure them. hunter/myplastic is a clean
panel grid but half bright (mean 131), so it suits the cabin walls under cream vertex colour and would grey the
hull; the hull keeps white with baked seams and takes the map's light through render.computeLighting, sampled
twice a second, as a tint on its unlit holograms. Floor gets metalfloor_2-3, racks pack2/panel, the underbody
combine metal. The hull grows to 580 x 340 x 235 so the floor reaches 7.6 x 5 m and the cockpit ceiling
rises. meshview learns textures so I can see them before the user does. Failure: a preview where the walls go
muddy, any scenario that breaks, or props the real server will not spawn.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 11:14:10
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_v8.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5.5% of quota
- CPU client:Viewer: peak 13% of quota
- probes: tris=18756, pz=107, mh=12, mesh=True, built=True, holos=159
- not simulated: render.draw3DSprite (3D, not rasterized), Light:setBrightness, Entity:emitSound (audio), Entity:setMeshMaterial (value stored only), Entity:setMesh (value stored only), light.create
The bigger build ran clean: 18,756 triangles on 12 holograms in seven materials, the viewer at 13% peak. The textured meshview render showed panel-grid walls and dome, diamond-plate floor, panel-fronted racks, and a cockpit whose arch now stands 130 units over the floor with the overhead panel at 136.

### Run 2 · run · 11:14:10
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_v8.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5.5% of quota
- CPU client:Viewer: peak 13.2% of quota
- probes: door=-32, hatch=125.206, n=39
- not simulated: 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, light.create, Light:draw, render.computeLighting, Entity:setMesh (value stored only), Entity:setMeshMaterial (value stored only)
### Run 3 · run · 11:14:11
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_v8.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 6.1% of quota
- CPU client:Viewer: peak 11.6% of quota
- probes: up=[-1, 0, 0.000599705], pos=[515.007, 0, 330.933], maxx=525.372
- not simulated: Light:setPos, render.computeLighting, Entity:setNocollideAll (value stored only), Light:draw, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setMeshMaterial (value stored only)
The wall climb still held, 185 off the face at the new stand height. The knees stood at 297 to 352 against a hull top of 320, the front pair above it. Every model path matched the game's file list, and the real server spawned all 39 props with no errors.

### Run 4 · run · 11:14:12
`sfsim.py run t_titan_drive.txt -s titan_legs.json --story story_v8.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 5.6% of quota
- CPU client:Viewer: peak 13.7% of quota
- probes: knee1=[279.224, 187.428, 352.533], foot5=[-391.466, 339.284, 116.96], knee3=[9.30794, 244.841, 308.154], knee5=[-256.998, 211.892, 297.127], foot3=[26.3778, 396.763, 116.96], foot1=[454.102, 365.142, 187.136]
- not simulated: render.computeLighting, Light:setBrightness, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setNocollideAll (value stored only), mesh.createFromTable (mesh not rasterized), Entity:setDrawShadow (value stored only)
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I replaced lumen_titan.txt and kept the previous build as lumen_titan_v7_backup.txt. The cabin floor is now
7.6 x 5 m with a walkway about 80 wide, the cockpit arch and overhead panel sit high, and the walls, floor,
racks and underbody carry real game textures. The hull takes the map's light from a sample above it. What I
could not prove is how computeLighting behaves outside a render hook on every map, and how the panel texture
reads under GMod's filtering. I asked for one screenshot inside and one outside at night.

Terminal insight: when a material is uncertain, I keep the one I have proven to draw and move the missing
behaviour elsewhere; here the map light became an entity colour instead of a new shader.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 108879 bytes · sha256 856833726c867c22
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 4 · last result: PASS
- closed: 2026-11-14 11:14
