# The Lumen Titan Run

> Writer's sim for: `lumen_titan.txt` · started 2026-11-14 11:03
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** same issue

Two words came back: same issue. My last fix had darkened the hull's baked shading and blocked the nose,
on the theory that a pearl hull under an overcast sky simply looked like sky. The user saw no change. So I went
back to the screenshot for what my theory did not explain: the arch and the overhead panel inside the cabin had
been visible from outside, and the seam rings floated as lines with nothing between them. A bright hull would
hide the cabin. A hull that did not hide the cabin was not a lighting problem; it was a depth problem.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
sfsim cannot render the game's passes, so this rests on the engine's rules. My opaque material had flags 16 +
32 + 8192: vertex colour, vertex alpha, no culling. In Source, vertex alpha marks a material translucent; such
surfaces are drawn after the opaque pass without depth writes, unsorted within one entity's mesh. That predicts
exactly the picture: cabin parts drawn over the hull, the far side of the hull over the near side, seams
floating. The fix is flags 16 + 8192 for every opaque mesh and the translucent set for the glass alone. The
scenarios must still pass; the real proof is the user's next screenshot.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 11:03:33
`sfsim.py run lumen_titan.txt -s titan_idle.json --story story_depth.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5.4% of quota
- CPU client:Viewer: peak 10.4% of quota
- probes: mesh=True, mh=10, holos=159, built=True, pz=107, tris=18644
- not simulated: Light:setBrightness, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), light.create, Entity:emitSound (audio), Entity:setRenderBounds (value stored only)

Both scenarios still pass with the new flags. They prove only that nothing else broke; sfsim does not draw render passes, so the depth fix itself waits for the game.

### Run 2 · run · 11:03:34
`sfsim.py run lumen_titan.txt -s titan_park.json --story story_depth.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 5% of quota
- CPU client:Viewer: peak 11.6% of quota
- probes: hatch=125.206, n=37, door=-22
- not simulated: Entity:emitSound (audio), Entity:setDrawShadow (value stored only), Entity:setMesh (value stored only), mesh.createFromTable (mesh not rasterized), Entity:setRenderBounds (value stored only), Entity:setNocollideAll (value stored only)
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I replaced lumen_titan.txt and kept the previous build as lumen_titan_v6_backup.txt. Opaque meshes now use
vertex colour and no culling only, so they write depth and hide what is behind them; the glass alone is
translucent. I could not confirm it. I told the user so and offered the one test that would end the guessing:
starting a GMod client on their machine, joined to the local test server, so I can take my own screenshots.

Terminal insight: when the user says a fix changed nothing, the first theory was wrong, and the next step is
to find the detail in the evidence the first theory could not explain; here it was the cabin visible
through the hull.

**Product facts (written by sfsim):**
- `lumen_titan.txt` · 106390 bytes · sha256 cf1f49a8a13848f7
- install path: `garrysmod/data/starfall/lumen_titan.txt`
- runs logged: 2 · last result: PASS
- closed: 2026-11-14 11:03
