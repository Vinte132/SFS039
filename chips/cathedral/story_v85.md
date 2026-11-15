# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 07:31
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** what if you make second floor below first one and use this material on it

The user pointed at engine_materials_effect_model_test.txt in their debug_tests folder and asked for a second floor below the first, using "this material". I read the 81-line file before anything else. It names no material: it welds to a prop and applies any path typed after `!mat`. So "this material" meant whichever path the user was testing in chat, and I could not know it. The cathedral's floor already draws translucent over the reflections in the vast layer: with default gloss 0.7 and the fresnel option, its alpha is about 103 of 255. A plane below it would show through, but nothing in v8.4 drew below the floor except the mirrored arcade.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
The StarfallEx source settled three facts. `material.load` accepts any engine .vmt that is not blacklisted and needs the viewer's client permission, which allows anyone by default. `render.setRGBA` only tints 2D draws, so a mesh needs `render.setBlend` and `render.setColorModulation`. Model materials are lit, so I would use `suppressEngineLighting` with a fixed light. The material follows the user's own `!mat` habit: `!floor2 <path>`, with the default `models/props_combine/portalball001_sheet`, which I found in the HL2 files on this machine. Goals: 1) one 1,152-triangle grid kept under the eye in whole texture repeats, drawn after the reflections and before the glossy floor, with depth cleared so the reflections cannot cut holes in it; 2) a "clearness" setting that bakes more transparency into the top floor and fades the matte disc at the player's feet; 3) a flat-copy mode in case a model material comes out dark. sfsim does not rasterize 3D, so I could prove only that it runs, loads the material and draws. First experiment: floor2 on in the inside scenario. If no material loads or the draw is never reached, the test fails.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1 was a failed prediction. The owner client died at 3.55 s in `postdrawopaquerenderables` with "attempt to yield across C-call boundary". I had called `genMesh` from the draw hook, and `genMesh` yields to the job scheduler every 600 vertices. In game the chip would have died the same way, the first frame the lower floor was on. I moved the build into a background job with its own key. Run 2 passed: the chat line `!floor2 materials/models/props_combine/stasisshield_sheet.vmt` was stripped to the bare path and reached the server. A probe run outside the story showed the mesh at 1,152 triangles, the stasis-shield material loaded, and 761 more mesh draws than the same run with the floor off, so the draw path really ran. Run 3 added those checks to the scenario. Run 5 opened the Build tab with the floor on. It passed, with three LAYOUT lines for rows scrolled under the tab bar; the picture shows the scissor rect hides them, so they are never visible. Runs 6 to 19 repeated the old scenarios: all pass.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 07:31:57
`sfsim.py run prof_new.txt -s scen_floor2.json --no-frames`
- RESULT **FAIL** · errors 1 · warnings 0 · expect FAIL
- error: `prof_new.txt:808: attempt to yield across C-call boundary`
- expect fail: `errors 1 > max_errors 0`
- expect fail: `no print containing 'lower floor on: models/props_combine/stasisshield_sheet'`
- expect fail: `assert failed: CL.CFG.floor2Mat == 'models/props_combine/stasisshield_sheet'`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 3.1% of quota
- probes: fa=2, mat=models/props_combine/portalball001_sheet, srvMat=models/props_combine/portalball001_sheet, f2tris=1, on=true
- not simulated: render.setStencilPassOperation, mesh.createFromTable, render.depthRange, render.setStencilCompareFunction, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 2 · run · 07:32:10
`sfsim.py run prof_new.txt -s scen_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.5% of quota
- probes: fa=2, mat=models/props_combine/stasisshield_sheet, srvMat=models/props_combine/stasisshield_sheet, on=true, f2tris=1
- not simulated: render.resetModelLighting, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.depthRange, render.setColorModulation
### Run 3 · run · 07:32:40
`sfsim.py run prof_new.txt -s scen_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.2% of quota
- probes: srvMat=models/props_combine/stasisshield_sheet, f2tris=1, fa=2, mat=models/props_combine/stasisshield_sheet, on=true
- not simulated: render.setStencilReferenceValue, render.resetModelLighting, render.setStencilPassOperation, render.setStencilFailOperation, mesh.createEmpty, material:setTextureURL (image drawn as placeholder)
### Run 4 · run · 07:32:41
`sfsim.py run prof_new.txt -s scen_inside.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 8.4% of quota
- probes: njobs=0, imps=15, inside=True, main=True, arcade=9.21172, clouds=15
- not simulated: Mesh:destroy, material:setTextureURL (image drawn as placeholder), render.draw3DQuadUV (3D, not rasterized), file.read, render.draw3DSprite (3D, not rasterized), mesh.createEmpty
### Run 5 · run · 07:32:44
`sfsim.py run cathedral.txt -s scen_menu_floor2.json`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- probes: tab=8, contentH=726, viewH=536, scroll=190
- not simulated: material:setTextureURL (image drawn as placeholder), file.read, mesh.createFromTable, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 6 · run · 07:32:44
`sfsim.py run cathedral.txt -s scen_skybox.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Guest: peak 16.1% of quota
- probes: series=0,0,1,1,1,1,1,0,0,0,0,0,0,0, end=false
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, Mesh:destroy, material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender, file.read
### Run 7 · run · 07:32:45
`sfsim.py run cathedral.txt -s scen_skybox_off.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: series=0,0,0,0,0,0,0,0,0,0,0,0,0,0, end=false
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.trianglesLeftRender, mesh.createFromTable, file.read
### Run 8 · run · 07:32:46
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=6, tris=7124, halo=True, sm=True, shafts=False, ready=True
- not simulated: file.read, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.pushViewMatrix (3D camera)
### Run 9 · run · 07:32:46
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=896, floor=5088, halo=False, ready=True, sm=False, items=0
- not simulated: Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable
### Run 10 · run · 07:32:47
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=6, tris=3332, sm=True, halo=False
- not simulated: file.read, render.pushViewMatrix (3D camera), Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender
### Run 11 · run · 07:32:47
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: sm=False, items=1, tris=2912
- not simulated: Mesh:destroy, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 12 · run · 07:32:48
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=896, items=0, sm=False
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 13 · run · 07:32:49
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 5.9% of quota
- probes: tab=8, scroll=0, viewH=536, contentH=460
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 14 · run · 07:32:50
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: contentH=554, arcade=False, srvArcade=False, tab=7, p2Items=0, scroll=18
- not simulated: mesh.createFromTable, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder)
### Run 15 · run · 07:32:51
`sfsim.py run cathedral.txt -s scen_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.4% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: pal=7, fut=0, gr=0.65, srvGr=0.65, tab=2, past=2
- not simulated: mesh.createFromTable, material:setTextureURL (image drawn as placeholder), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.write, Mesh:destroy
### Run 16 · run · 07:32:51
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 10.4% of quota
- probes: p2hud=false, vis=0, mid=1
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, file.read, mesh.trianglesLeftRender, render.pushViewMatrix (3D camera), Mesh:destroy
### Run 17 · run · 07:32:52
`sfsim.py run cathedral.txt -s scen_kick.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 15.7% of quota
- probes: tab=10, vis=0, p2hud=false
- not simulated: render.pushViewMatrix (3D camera), mesh.createFromTable, material:setTextureURL (image drawn as placeholder), file.read, Mesh:destroy, mesh.trianglesLeftRender
### Run 18 · run · 07:32:53
`sfsim.py run test_v85.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: srvArc=False, pal=9, disk={"haze":0.25,"roofTop":920,"hazeDist":30000,"courtHalf":3,"treeHeight":900,"tree":true,"coverage":0,"treeSeed":7,"palette":9,"altitude":2800,"mistHeight":56,"fieldR":10000,"mistDensity":0.55,"towerFrac":0.22,"rowFrac":0.18,"floor2Tile":256,"mistSpeed":24,"floor2Mix":0.85,"seed":11,"mistRise":0.3,"floor2Bright":1,"floor2Copy":false,"bankCount":12,"paintedClouds":true,"moonPhase":0.62,"cirrus":0,"bankSize":1700,"cloudDetail":1.25,"orbRadius":2500,"arcade":false,"hideOwner":false,"mist":true,"floorDrop":80,"bankNear":1.1,"water":false,"orbFloor":true,"hideProps":true,"floorPlates":18,"propCull":0,"floor2See":0.5,"windSpeed":14,"pierCollide":true,"mapBounds":true,"orbNoFog":true,"sunGlow":true,"ownerHud":true,"godRays":1.2,"billow":0.6,"cpuTarget":700,"rayLength":1,"floor2Mat":"models/props_combine/portalball001_sheet","lifeMin":6,"doorSet":false,"bodySize":4,"doorX":0,"doorY":0,"doorZ":0,"doorF":0,"motes":true,"quality":600,"noFog":true,"mapSun":false,"farDist":12000,"floor2R":9000,"sceneYaw":0,"impSharp":true,"gloss":0.33,"occlusion":true,"dayStars":0,"reflect":true,"mistScale":1600,"floorTile":120,"floor2":false,"sunYaw":140,"floorLines":1,"batch":true,"archHaze":1,"stampBrush":true,"horizon":0.5,"errPx":4,"shadowSoft":1,"gpuShadows":true,"stars":1,"batchHz":3,"floor2Depth":320,"altJitter":500,"heroSize":3100,"windYaw":30,"shafts":0.8,"mistLayers":5,"treeSpread":1.3,"fresnel":true,"hero":true,"heroDist":18000,"roof":true,"bankAlt":0,"bankFar":1.8,"racks":true,"size":1100,"haloGlow":1,"sunPitch":52,"floorTileDist":6000,"impostors":true,"bay":470,"absorb":0.6,"treeMode":false,"pier":110,"silver":1,"lifeMax":12,"spring":600,"detailPx":24}, gloss=0.33, srvPal=9, arc=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, Mesh:destroy
### Run 19 · run · 07:32:54
`sfsim.py run test_v85.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: slots={"s2":{"name":"Night, colonnade","values":{"palette":7,"roof":false},"when":"x"},"s1":{"name":"Frozen Citadel, open","values":{"palette":9,"gloss":0.33,"arcade":false},"when":"14 Nov 07:32"}}, arc=True, srvPal=7, roof=False, pal=7
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.5 over the same file; v8.4 is kept as v84_backup.txt. Sixteen scenarios pass. Not verified: how any material looks on a flat plane under the glass, because sfsim does not rasterize 3D. Refract materials such as portalball001_sheet bend what is behind them, and a lit model material may look flat or dark; flat copy mode is the fallback. In game: type `!floor2` and look down through the floor; type `!floor2 <the path you used with !mat>`; move Top floor clearness and Lower floor depth; turn on Flat copy if the floor looks black. If something fails, I need the exact error text, file, line and what you typed.

Terminal insight: a helper that yields is safe only inside a coroutine. Before calling a build helper from a hook, grep it for `J_tick` or `coroutine.yield`; if it yields, queue it as a job.

**Product facts (written by sfsim):**
- `cathedral.txt` · 286146 bytes · sha256 76c8bf08ee297bdc
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 19 · last result: PASS
- closed: 2026-11-14 07:33
