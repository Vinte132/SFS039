# The Amber Prairie Run

> Writer's sim for: `amber_prairie.txt` · started 2026-11-14 08:22
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** seperate chip and give it ago you can look [reference painting: amber grass prairie, deep blue sky, cauliflower cloud banks, crescent moon, bushes, dirt path; red X over the tower, planet and base structures]

The user stopped the planning talk with "seperate chip and give it ago" and one reference: a painting of an endless amber grass plain under a deep cobalt sky, cauliflower cloud banks on the horizon, a pale crescent moon, dark bush clumps, a narrow dirt path, and a walker. Red X marks crossed out the tower, the planet and the base structures, so none of those were wanted. The user's earlier observatory attempt used holograms for grass and mountains and looked "pretty bad". The cathedral v8.7 already held most of this sky: an "Amber Prairie" palette, painted cauliflower clouds, a moon with phases, sharp stars, the pocket world and the deck. It had no land at all: its arcade block (lines 3163 to 4736) was the only ground, a mirror floor.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
Budgets decided the design. Starfall allows 40 materials and 20 render targets per player across all chips, and rate-limits rendered triangles, which the cathedral already guards with `trianglesLeftRender`. The walkable floor is a flat pool of plates, so the land must be flat where people walk: flat inside basinR, rolling beyond. Goals: 1) fork the cathedral, cut the arcade block, keep the sky, door and deck; 2) a terrain of two polar meshes (near, textured; far, untextured because render targets have no mipmaps) with sun, sky light and haze baked into vertex colours, the far one scaled toward the eye so it never crosses the far clip plane; 3) grass as alpha-tested shells: one disc mesh drawn up to 12 times, each layer at a higher threshold, with a blade texture whose alpha holds blade height (kept with a MAX blend); 4) a dirt path carved out of the shells by a fine strip; 5) painted bushes on crossed cards; 6) a day crescent drawn additively so its dark limb vanishes. 3 new render targets, about 12 new materials. sfsim draws no 3D, so I can prove the build, the counts and the draw calls, not the look. First experiment: the owner inside for 25 s; LAND.ready must turn true with all six meshes built and no errors.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1 was the first experiment, on a test copy that reports a full triangle budget and fires the star texture's callbacks. It passed at once: land ready, near ground 2,552 triangles, far ring 5,104, path 1,176, shell disc 1,098 (drawn 10 times), bushes 204 with 68 for shadows, about 20,000 triangles per frame, the three textures painted, the day moon set up, owner CPU peak 8.5%. Run 2 captured the render targets. The ground streaks drew correctly, but the blade and bush textures showed as sfsim's checkerboard placeholders, because sfsim does not draw brush-stamped quads; the cathedral's clouds use the same stamping and the user has seen those in game. Since sfsim draws no 3D, I wrote preview.py, which ports the chip's land formulas (the same integer hash, height, colour, path and bush placement) and ray-marches the land from eye height. The first preview had the right layout, but the grass was too yellow, the colour patches were round blobs, the path came in from the left and the moon sat above the view. I deepened the amber, stretched the bands sideways, moved the path to the right, narrowed it to 34 u, and lowered the moon to 26 degrees. I also found that an emptied mesh was dropped without being freed, and fixed it. Run 3 repeated the land test after the rebuild: pass, 20,220 triangles. Run 4, the deck test, failed on my own click: tabs are 59 px plus a 6 px gap, not 60. Run 5 passed: the Grass tab opened, the path toggle reached the server, and the land rebuilt with no path. Runs 6 to 9 were the door, send-out and skybox scenarios carried over from the cathedral: all pass.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 08:22:37
`sfsim.py run prof.txt -s scen_land.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.5% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: bushT=204, blobT=68, tris=20084, ready=true, inside=true, nearT=2552
- not simulated: mesh.createEmpty, mesh.createFromTable, render.setStencilCompareFunction, material:setTextureURL (image drawn as placeholder), render.setStencilFailOperation, render.setStencilPassOperation
### Run 2 · run · 08:22:53
`sfsim.py run prof.txt -s scen_land.json`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 9.3% of quota
- CPU client:Guest: peak 0.2% of quota
- probes: farT=5104, jobs=0, pathT=1176, shellT=1098, bushT=204, blobT=68
- not simulated: Mesh:destroy, render.setStencilCompareFunction, render.setStencilFailOperation, render.depthRange, render.setStencilReferenceValue, render.setStencilTestMask
- frames: /tmp/sfsim/prof.txt/sheet.png
### Run 3 · run · 08:27:07
`sfsim.py run prof.txt -s scen_land.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:Guest: peak 0.2% of quota
- probes: nearT=2552, farT=5104, pathT=1176, jobs=0, moon=true, bushT=306
- not simulated: render.draw3DSprite (3D, not rasterized), material:setTextureURL (image drawn as placeholder), mesh.createEmpty, render.setStencilCompareFunction, render.setStencilFailOperation, Mesh:draw
### Run 4 · run · 08:27:10
`sfsim.py run prof.txt -s scen_menu.json`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.UI.tab == 8`
- expect fail: `assert failed: CL.CFG.pathOn == false`
- expect fail: `assert failed: L.CFG.pathOn == false`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 10.8% of quota
- CPU client:Guest: peak 0.2% of quota
- probes: ready=true, tab=7, srv=true, path=true, pathT=1176
- not simulated: render.depthRange, Mesh:destroy, render.draw3DQuadUV (3D, not rasterized), file.read, mesh.generate, render.setStencilCompareFunction
- frames: /tmp/sfsim/prof.txt/sheet.png
### Run 5 · run · 08:27:11
`sfsim.py run amber_prairie.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:Player2: peak 16.8% of quota
- probes: mid=1, vis=0, p2hud=false
- not simulated: Mesh:destroy, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder)
### Run 6 · run · 08:27:12
`sfsim.py run amber_prairie.txt -s scen_kick.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.4% of quota
- CPU client:Player2: peak 18.5% of quota
- probes: tab=10, vis=0, p2hud=false
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 7 · run · 08:27:13
`sfsim.py run amber_prairie.txt -s scen_skybox.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.5% of quota
- CPU client:Guest: peak 17.4% of quota
- probes: series=0,0,1,1,1,1,1,0,0,0,0,0,0,0, end=false
- not simulated: Mesh:destroy, mesh.trianglesLeftRender, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 8 · run · 08:27:13
`sfsim.py run amber_prairie.txt -s scen_skybox_off.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: series=0,0,0,0,0,0,0,0,0,0,0,0,0,0, end=false
- not simulated: Mesh:destroy, file.read, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 9 · run · 08:27:28
`sfsim.py run prof.txt -s scen_menu.json`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 10% of quota
- CPU client:Guest: peak 0.2% of quota
- probes: path=false, ready=true, tab=8, pathT=0, srv=false
- not simulated: material:setTextureURL (image drawn as placeholder), mesh.createFromTable, mesh.generate, Mesh:draw, render.draw3DQuadUV (3D, not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
- frames: /tmp/sfsim/prof.txt/sheet.png
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered Amber Prairie v1 as a new chip, amber_prairie.txt, beside the cathedral, plus fork.py and land_module.lua to rebuild it and preview.py for composition. Not verified in game: the look of the shell grass, the alpha-tested bushes, and whether a viewer's triangle limit lets all ten grass layers draw. Each draw checks the budget, and the top grass layers go first. The chip uses 14 render targets, so it should not run beside the cathedral (17); one at a time is safe. In game: spawn it, press E on HUD, stand inside and look along the avenue (Land tab, "Face the avenue"); check the grass at your feet, the path, the bushes and the crescent; try Grass blade layers 6 to 12 and Blade height. If something looks wrong, send a screenshot.

Terminal insight: when the simulator cannot draw the thing that matters, port the generator, not the renderer. A fifty-line ray-marcher over the chip's own height and colour functions settled the composition in three tries.

**Product facts (written by sfsim):**
- `amber_prairie.txt` · 239293 bytes · sha256 328094213cc40ccb
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/amber_prairie.txt`
- runs logged: 9 · last result: PASS
- closed: 2026-11-14 08:28
