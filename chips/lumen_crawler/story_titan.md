# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 10:01
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** make sepereate chip but same mech but Make it 4x larger and I want a fancy room inside, Prop-spawn does work so utilize that. I send a sample image but use [Image #1]

The request came right after the Crawler v2 hand-off, with a concept sheet attached: a white six-legged
"Starfall Spider Drone SD-6" whose shell is cut open to show a two-seat command cockpit, a crew lounge with
bench seating and a holo-table, and a utility bay with server racks and a sliding bulkhead. The user wanted a
separate chip, the same mech at 4x, and a fancy room inside, and said plainly that props spawn on their
server. The anomaly was physical: the Crawler is a shell of client-side holograms, which nobody can stand in,
and its 4x body is only 4.1 m long, too short for three rooms. A room needs server props, and props must move
with a body that climbs walls.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I measured before I designed. The game's VPKs gave exact bounds: plate3x5 is 142.9 x 237.7, the couch is 78
long with its cushion top 4.9 under the origin, and a probe on the local server showed seat riders look along
local +y. So the cabin is 238 x 143 x 86 inside a shell stretched to 416 x 240 x 186, which keeps the 4x height
and width. Budgets: 200 client holograms (the shell uses 184, the holo-table 5), 4 props per second (32 props,
about 8 s), 5 ms server quota for moving every prop at 33 Hz. The server moves an anchor prop and clients hang
the shell on it, so cabin and shell cannot drift apart. First experiment: a 14 s idle run. If the body drifts
upward while the floor builds, my trace filter is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 10:01:33
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_titan.md -o /tmp/sfsim/titan`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: pz=96, props=412, built=True, holos=189, anch=true
- not simulated: Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, render.draw3DSprite (3D, not rasterized), Light:draw, Light:setPos
- frames: /tmp/sfsim/titan/sheet.png
The body held at 96 units while the floor plate spawned under it, so the trace filter and the re-trace for unlisted props worked. A numeric fit check then found the console 2 units through the front wall, the couch backs 3.4 units into the slanted walls and the workbench 8 units into one, all invisible in the preview because it sorts boxes by centre. I moved all three inward.

### Run 2 · run · 10:02:31
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_titan.md -o /tmp/sfsim/tdrive`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: pos=[550.021, 0, 257.349], up=[-0.999998, 0, 0.00192581], maxx=561.807
- not simulated: Light:draw, Entity:setDrawShadow (value stored only), render.draw3DSprite (3D, not rasterized), Light:setPos, light.create, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized
- frames: /tmp/sfsim/tdrive/sheet.png
The pilot test walked at 300 u/s, met the wall at x=700, and ended on it with its centre at x=550, 150 units off the face, up vector (-1,0,0). Server CPU stayed at 0.5% here, but sfsim does not charge engine time for prop setters, so I did not trust that number. On the real server, 32 props moved at 33 Hz cost 3.4% of the quota.

### Run 3 · run · 10:03:00
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_titan.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: hatch=126, n=32, door=40
- not simulated: Light:setPos, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, render.draw3DSprite (3D, not rasterized), Entity:emitSound (audio)
Parked, the hatch reached 126 degrees, which puts the ramp's far edge at the ground for a 96-unit rest height. A player moved next to the bulkhead opened the door to 40, all 32 props were built, and !mech printed the permission text. The same server half then spawned all 32 props on the real srcds with no errors.

### Run 4 · run · 10:04:32
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_titan.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1% of quota
- CPU client:Viewer: peak 1.7% of quota
- probes: holos=189, props=412, anch=true, pz=96, built=True
- not simulated: Light:setBrightness, Light:draw, light.create, Light:setPos, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I installed lumen_titan.txt as a separate chip; the Crawler files are untouched. It is the same mech at 4x
height and width, stretched in length like the SD-6 sheet, with a cockpit, lounge and engineering bay of 32
props that follow the body, a rear ramp when parked and a sliding bulkhead. What I could not prove: that a
seated rider rides smoothly at 33 Hz, how players react when a frozen prop moves under them, the look of the
pack2 materials inside the white shell, and whether the user's server allows 32 more props. I asked the user to
walk in, sit, drive a short loop with a friend on a couch, and to sit down before climbing.

Terminal insight: when a simulator cannot cost a call (prop setters here), I measure that one call on the real
server before I trust the CPU line; it was the only number in this run that sfsim could not give me.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 78225 bytes · sha256 fc86243b983657c8
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 4 · last result: PASS
- closed: 2026-11-14 10:04
