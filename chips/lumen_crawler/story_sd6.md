# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 10:22
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** resize to fit like in the sd6 image you can restructure the mech to still have nice look thaty shape doesn't look odd if you want

The user answered my last question: resize to match the SD-6 sheet, and restructure the mech if that keeps
it looking right. The Titan at that point had a 238 x 143 x 86 cabin inside a stretched Crawler shell, with
two side couches and an engineering bay where the rack had to be a power box because nothing taller fit. The
sheet shows something else: a low, wide oval hull about 1.6 times longer than wide, a big lens on the nose with
two small ones under it, a dark armoured underbody, legs that arch above the hull, and a cabin roomy enough for
bench seating around a holo-table. The old shell was a stretched sphere stack, and stretching it was what had
pushed parts into the room the first time.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I rebuilt the shell in game units around the room instead of scaling old parts. Cabin first: 285 x 190 floor
(plate4x6), 92 headroom, walls leaning 15 degrees. The egg that encloses it is 488 x 316 x 206 (9.3 x 6.0 x
3.9 m), worst prop corner 0.977 of its surface. Every other shell part must stay out of the cabin box;
holocheck.py now knows thin tori (hole 0.95 of the radius), so seam rings can circle the hull. Budget: about
190 client holograms of 200 (body 27 parts, legs 130), 36 props. The scenarios must pass with the new numbers:
36 props, hatch at 127.4 degrees so a 95.4 ramp meets the ground at rest height 100, door at 46.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 10:22:45
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_sd6.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: pz=100, anch=true, built=True, props=416, holos=189
- not simulated: Light:setBrightness, Entity:setNocollideAll (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, render.draw3DSprite (3D, not rasterized), Light:setPos, light.create
Before this run holocheck.py had caught five more parts on the first pass, the chin block and four leg mounts touching the cabin's bottom corners, and the front and rear walls poked 1.8% past the egg at their top corners. I moved the mounts and hips out to x=192 and grew the egg to 488 x 316 x 206. The idle run built 189 holograms and 36 props and settled at 100.

### Run 2 · run · 10:22:45
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_sd6.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: hatch=127.443, n=36, door=46
- not simulated: light.create, Light:setPos, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setBrightness
### Run 3 · run · 10:22:55
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_sd6.md -o /tmp/sfsim/sd6`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: up=[-0.999999, 0, 0.00137991], pos=[550.015, 0, 288.024], maxx=560.418
- not simulated: Light:setPos, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, light.create, Entity:emitSound (audio), Entity:setNocollideAll (value stored only), Light:draw
- frames: /tmp/sfsim/sd6/sheet.png
The preview draws spheres as flat discs, so it could not judge the silhouette. Numbers could: standing, the hull top is at 253, and the knees were at 192 to 241, under it. The sheet's legs arch above the hull.

### Run 4 · run · 10:23:20
`sfsim.py run t_titan_drive.txt -s titan_legs.json --story story_sd6.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.5% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: foot3=[23.8169, 413.513, 89.44], knee1=[262.96, 190.614, 241.375], foot5=[-359.268, 346.318, 89.44], foot1=[386.933, 355.91, 143.104], knee5=[-265.572, 206.1, 192.424], knee3=[10.1327, 257.512, 192.009]
- not simulated: Light:setBrightness, light.create, Entity:setDrawShadow (value stored only), render.draw3DSprite (3D, not rasterized), Entity:emitSound (audio), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized
With legs at 6.2x and the feet pulled in to 270-300 sideways, the knees rose to 267-307, above the hull, and the stance narrowed from 10.6 m to about 8 m. Parking, the door, the !mech text and the wall climb still passed, and the real server spawned all 36 props with no errors at 2.6% peak.

### Run 5 · run · 10:23:39
`sfsim.py run t_titan_drive.txt -s titan_legs.json --story story_sd6.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.5% of quota
- CPU client:Viewer: peak 1.9% of quota
- probes: foot3=[26.5402, 351.668, 106.64], knee1=[240.842, 153.422, 306.815], foot5=[-362.362, 310.805, 106.64], foot1=[393.988, 333.473, 170.624], knee5=[-254.67, 175.018, 266.239], knee3=[7.16328, 198.59, 267.916]
- not simulated: render.draw3DSprite (3D, not rasterized), Light:draw, 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setPos, Light:setBrightness, Entity:emitSound (audio)
### Run 6 · run · 10:23:55
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_sd6.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.3% of quota
- CPU client:Viewer: peak 2.2% of quota
- probes: pz=100, holos=189, props=416, built=True, anch=true
- not simulated: render.draw3DSprite (3D, not rasterized), Light:setPos, Entity:emitSound (audio), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:setBrightness, Entity:setDrawShadow (value stored only)
### Run 7 · run · 10:23:56
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_sd6.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Viewer: peak 1.8% of quota
- probes: door=46, n=36, hatch=127.443
- not simulated: render.draw3DSprite (3D, not rasterized), Light:setBrightness, light.create, Light:setPos, Entity:emitSound (audio), Light:draw
### Run 8 · run · 10:23:57
`sfsim.py run t_titan_drive.txt -s titan_drive.json --story story_sd6.md -o /tmp/sfsim/sd6`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 1.3% of quota
- CPU client:Viewer: peak 2% of quota
- probes: up=[-0.999999, 0, 0.00137991], pos=[550.015, 0, 288.024], maxx=560.418
- not simulated: Light:setBrightness, render.draw3DSprite (3D, not rasterized), Entity:emitSound (audio), 3D render hooks (postdrawtranslucentrenderables): code runs and is checked, output not rasterized, Light:draw, Entity:setDrawShadow (value stored only)
- frames: /tmp/sfsim/sd6/sheet.png
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I replaced lumen_titan.txt and kept the previous build as lumen_titan_v2_backup.txt. The cabin is now 285 x
190 with 92 of headroom: a cockpit with two seats, console and screens; a lounge with long and short benches
on both walls, six seats, and a pedestal holo-table; a utility bay with a rack, power unit and workbench behind
a sliding door; and a 95-wide rear ramp. Outside it is one low pearl egg with seam rings, a spine with vents,
dark viewports and window bands, blue-lined skirts, a dark underbody, six leg mounts, a tail module and a lens
housing round the eye, on longer legs whose knees clear the hull. I could not judge the silhouette in sfsim,
so I asked the user for one outside screenshot and one from the lounge.

Terminal insight: I design a vehicle with a room from the room outward, writing the shell in game units;
scaling an old shell around a new room made every part a negotiation.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 79872 bytes · sha256 43d021cc277fd0ea
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 8 · last result: PASS
- closed: 2026-11-14 10:24
