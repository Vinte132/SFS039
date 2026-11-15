# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 10:12
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Adjust the size to fit room in the picture

A screenshot came back from inside the Titan, taken in engineering and looking forward through the open
bulkhead, with one line: adjust the size to fit the room. The props were all there: the console glowing blue,
two monitors, the drawer units. But a pale oval hung under the ceiling, white curved walls pinched the cockpit
opening, and the floor was a smooth dark dome instead of the train-floor plates. My fit check had tested every
prop against the shell. It had never tested the shell against the room, and the stretch I gave the shell had
pushed tilted parts inward.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
sfsim draws holograms as boxes and sorts by centre, so it could not show this; numbers could. I wrote
holocheck.py: it samples the real surface of each hologram shape (hq_torus has a hole 0.75 of its radius, read
from the wire model's bounds) and reports any point inside the cabin box. It found five parts, matching the
picture: the belly egg covering the floor, the top armour dipping into the lounge, both cheek plates, and the
rear egg whose surface crossed the lounge. Goal: zero intruders with the cabin unchanged, the props untouched,
and the scenarios still passing. Proof of failure: any intruder left, or any scenario that breaks.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 10:12:24
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_titan_fit.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: holos=188, pz=96, anch=true, props=410, built=True
- not simulated: light.create, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setPos, render.draw3DSprite (3D, not rasterized)
Before these runs, holocheck.py moved from five intruders to two front bolts in the box corner, behind the slanted wall, and then to zero after I lifted them onto the shell. I dropped the rear egg, laid the belly below the floor, flattened the top armour above the ceiling and moved the cheek plates ahead of the cockpit; the tail, exhausts and rear bolts followed onto the main egg. Idle still built all parts, now 188 holograms instead of 189.

### Run 2 · run · 10:12:25
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_titan_fit.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 2% of quota
- probes: door=40, n=32, hatch=126
- not simulated: render.draw3DSprite (3D, not rasterized), light.create, Light:setBrightness, Entity:emitSound (audio), Light:draw, Light:setPos
### Run 3 · run · 10:12:25
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_titan_fit.md -o /tmp/sfsim/tdrive2`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: up=[-0.999998, 0, 0.00192581], pos=[550.021, 0, 257.349], maxx=561.807
- not simulated: Light:draw, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), Light:setPos, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setBrightness
- frames: /tmp/sfsim/tdrive2/sheet.png
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I replaced lumen_titan.txt in the user's starfall folder and kept the previous build as
lumen_titan_v1_backup.txt in the work folder. The cabin and all 32 props are unchanged; only shell holograms
moved, and none of the 27 shell parts now touches the cabin box. Parking, the door, the !mech message and the
wall climb still pass. What I could not see is how the new belly and tail read from outside in real lighting.
I asked the user to stand where the screenshot was taken and look forward again.

Terminal insight: when two systems share a space, I check both directions; I tested props against the shell and
never the shell against the room, and the user's first screenshot found what my one-way check could not.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 78649 bytes · sha256 f9cbfed1233704f4
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 3 · last result: PASS
- closed: 2026-11-14 10:12
