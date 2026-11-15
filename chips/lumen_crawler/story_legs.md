# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 11:22
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** looks like the legs and positionng is off, leg in the enterace and solid props not aligning with blueprint

The map-light tint worked: the next screenshot showed the hull grey under a night sky, its seams and vents
crisp. The complaint had moved to placement: the legs and positioning looked off, a leg stood in the
entrance, and the solid props did not line up with the blueprint. The picture was taken from above and behind.
The rear door opened in the flat rear face, the ramp hung white and blank from it, and the rear legs rose from
hips at x=-160, ten units from that face, their thighs framing the opening. My first reading of the picture
had the camera at the side and the ramp misplaced, and I spent a test proving the server wrong before I read
it again.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
Two measurements narrowed it. sfsim, given a new chip_ang key, placed the ramp at the rear for a chip turned
90 degrees, and the real server, turned 90 degrees, put all 39 props within 0.001 units of the layout. So
the props are where the layout says, and the layout put the rear legs in the doorway. Plan: rear hips forward
to x=-120 on the flanks with feet out to the side, mid legs a little forward; the ramp and door get hull
colours, dark rails and light edges instead of a white block; and !mech status reports the door and ramp
props in the hull's frame, so a real client mismatch would show up as numbers. Failure: any scenario broken,
or knees and feet that no longer reach.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 11:22:09
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 5.2% of quota
- CPU client:Viewer: peak 9.7% of quota
- probes: mh=12, holos=159, built=True, pz=107, tris=18756, mesh=True
- not simulated: mesh.createFromTable (mesh not rasterized), Entity:setNocollideAll (value stored only), Entity:emitSound (audio), Entity:setDrawShadow (value stored only), Entity:setMeshMaterial (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized

The alignment report printed the door prop at (-53, -80, -4) and the open ramp at (-210, 0, -79) in the hull's frame, which is the layout to the unit; my own expected text had the ramp wrong and I corrected it. A check of the moved hips against the cabin's inner hull then found three hip spheres reaching a few units into the cabin's lower walls, so I pushed every hip and mount outward until all six sat outside it.

### Run 2 · run · 11:22:10
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5.3% of quota
- CPU client:Viewer: peak 10.5% of quota
- probes: hatch=125.206, door=-32, n=39
- not simulated: render.draw3DSprite (3D, not rasterized), Entity:setRenderBounds (value stored only), Light:setPos, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), light.create
### Run 3 · run · 11:22:10
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 4.9% of quota
- CPU client:Viewer: peak 11% of quota
- probes: maxx=525.372, pos=[515.007, 0, 330.933], up=[-1, 0, 0.000599705]
- not simulated: Light:draw, Entity:setMesh (value stored only), Entity:setMeshMaterial (value stored only), Entity:setRenderBounds (value stored only), mesh.createFromTable (mesh not rasterized), Light:setBrightness
### Run 4 · run · 11:22:11
`sfsim.py run t_titan_drive.txt -s titan_legs.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 4.9% of quota
- CPU client:Viewer: peak 11.2% of quota
- probes: knee3=[49.5731, 257.817, 302.379], foot3=[65.7985, 416.825, 116.96], foot1=[454.102, 365.142, 187.136], knee1=[279.224, 187.428, 352.533], knee5=[-195.366, 239.492, 300.084], foot5=[-304.054, 385.859, 116.96]
- not simulated: Light:setPos, mesh.createFromTable (mesh not rasterized), Light:setBrightness, render.computeLighting, render.draw3DSprite (3D, not rasterized), light.create
### Run 5 · run · 11:22:51
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5.2% of quota
- CPU client:Viewer: peak 10.5% of quota
- probes: built=True, tris=18756, mesh=True, holos=159, mh=12, pz=107
- not simulated: Light:draw, Entity:emitSound (audio), Light:setPos, Entity:setNocollideAll (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setDrawShadow (value stored only)
### Run 6 · run · 11:22:52
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5.2% of quota
- CPU client:Viewer: peak 10.3% of quota
- probes: door=-32, hatch=125.206, n=39
- not simulated: Entity:setNocollideAll (value stored only), Light:setPos, Entity:emitSound (audio), mesh.createFromTable (mesh not rasterized), Light:setBrightness, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 7 · run · 11:22:52
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 1% of quota
- CPU client:Owner: peak 5.2% of quota
- CPU client:Viewer: peak 10.7% of quota
- probes: pos=[515.007, 0, 330.933], maxx=525.372, up=[-1, 0, 0.000599705]
- not simulated: Light:setBrightness, light.create, render.computeLighting, Entity:setDrawShadow (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable (mesh not rasterized)
### Run 8 · run · 11:22:53
`sfsim.py run t_titan_drive.txt -s titan_legs.json --story story_legs.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 5.4% of quota
- CPU client:Viewer: peak 10.6% of quota
- probes: foot1=[456.393, 362.805, 187.136], knee3=[49.5731, 257.817, 302.379], foot3=[65.7985, 416.825, 116.96], knee5=[-195.312, 250.416, 300.786], knee1=[276.915, 193.028, 355.908], foot5=[-304.272, 395.696, 116.96]
- not simulated: Light:setBrightness, render.computeLighting, mesh.createFromTable (mesh not rasterized), light.create, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Entity:setMesh (value stored only)
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I replaced lumen_titan.txt and kept the previous build as lumen_titan_v8_backup.txt. The rear legs now rise
from the flanks at x=-120 and plant their feet 350 out to the side, so the ramp and door are clear; the mid
legs moved forward; the ramp has hull colour, dark rails and a light at its edge; the door has a light strip.
I am not certain what "not aligning with blueprint" meant beyond that, so I asked for the !mech status line
and a screenshot of the spot that looks wrong.

Terminal insight: I read a screenshot twice before I test a theory about it; a camera behind the subject
looks like a camera beside it when the subject is an egg.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 110098 bytes · sha256 7e21cda32cb2cecb
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 8 · last result: PASS
- closed: 2026-11-14 11:23
