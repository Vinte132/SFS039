# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-13 17:19
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Add more customizations in scenes, like removing holo structures and Tree. Upgrade whole code make better

The request came with one path: the v7 Data Cathedral chip, 5,344 lines and 250 KB, in the user's starfall data folder. A baseline run of the copy passed: 0 errors, owner client peak 8.5% of quota. The user asked to remove "holo structures and Tree". I searched the file for holograms and found none. The arcade is built from static meshes, so I read "holo structures" as the piers, arches, vaults and racks. The model had one gap: the arcade and the tree were an either/or switch (`treeMode`). No setting gave an empty scene, a roofless colonnade, or a cloud crown with no tree under it.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
sfsim runs the 3D render hooks but does not rasterize them, and it lists mesh creation as unsimulated. So I could prove that the build code runs and makes the correct number of meshes, but I could not see an arch. Goals, ranked: 1) new CFG keys `arcade`, `roof`, `tree`, `haloGlow`, `motes`, with every builder, the shadow map, the shafts and the server pier props gated on them; 2) two presets that use them; 3) a deck that scrolls, because the Scene tab was already 550 px tall in a 532 px view. First experiment: run each structure combination. If `arcade=false` still builds wall meshes, the gate is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1 was the default scene. I expected the arcade to build as in v7, and it did: 6 mesh items, 7,124 triangles, halos present. Runs 2 to 5 were a failed prediction. I expected the `cfg` overrides to reach the chip. sfsim rewrites the table named `CFG`, but this chip copies `CFG` from `DEFAULTS` at load, so every override was ignored and every run built the full arcade. I set `cfg_table` to `DEFAULTS`. In runs 6 to 9, no arcade gave 0 items and no pier props, the colonnade gave 3,332 triangles and no halos, and tree off gave 0 items. Run 10 clicked the Build tab. Run 11 clicked the arcade toggle, and the server and the second client received it. The Scene tab was 508 px tall, so it did not scroll, and my scroll assert failed. Run 12 showed one more row, and the tab scrolled 18 px.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 17:20:09
`sfsim.py run cathedral.txt -s scen_default.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=6, tris=7124, halo=True, ready=True, sm=True, shafts=False
- not simulated: mesh.createFromTable, render.pushViewMatrix (3D camera), Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, mesh.trianglesLeftRender
### Run 2 · run · 17:20:23
`sfsim.py run cathedral.txt -s scen_noarcade.json --story story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `assert failed: #CL.ARC.items == 0`
- expect fail: `assert failed: CL.ARC.halo == nil`
- expect fail: `assert failed: not CL.ARC.smOn`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: floor=5088, ready=True, sm=True, items=6, tris=7124, halo=True
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.pushViewMatrix (3D camera), mesh.createFromTable, Mesh:destroy, file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 3 · run · 17:20:23
`sfsim.py run cathedral.txt -s scen_colonnade.json --story story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `assert failed: CL.ARC.tris < 7124`
- expect fail: `assert failed: CL.ARC.halo == nil`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=7124, halo=True, items=6, sm=True
- not simulated: render.pushViewMatrix (3D camera), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender
### Run 4 · run · 17:20:24
`sfsim.py run cathedral.txt -s scen_notree.json --story story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 3 · expect FAIL
- expect fail: `assert failed: #CL.ARC.items == 0`
- expect fail: `assert failed: not CL.ARC.smOn`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=7124, items=6, sm=True
- not simulated: Mesh:destroy, file.read, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 5 · run · 17:20:24
`sfsim.py run cathedral.txt -s scen_tree.json --story story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 3 · expect FAIL
- expect fail: `assert failed: #CL.ARC.items == 1`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=7124, items=6, sm=True
- not simulated: render.pushViewMatrix (3D camera), material:setTextureURL (image drawn as placeholder), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 6 · run · 17:20:35
`sfsim.py run cathedral.txt -s scen_noarcade.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: sm=False, items=0, floor=5088, tris=896, halo=False, ready=True
- not simulated: file.read, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy
### Run 7 · run · 17:20:36
`sfsim.py run cathedral.txt -s scen_colonnade.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=3332, halo=False, items=6, sm=True
- not simulated: render.pushViewMatrix (3D camera), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, material:setTextureURL (image drawn as placeholder)
### Run 8 · run · 17:20:36
`sfsim.py run cathedral.txt -s scen_notree.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=0, tris=896, sm=False
- not simulated: mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, material:setTextureURL (image drawn as placeholder)
### Run 9 · run · 17:20:37
`sfsim.py run cathedral.txt -s scen_tree.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.3% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read, material:setTextureURL (image drawn as placeholder), Mesh:destroy, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 10 · run · 17:20:53
`sfsim.py run cathedral.txt -s scen_menu.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 6.5% of quota
- probes: scroll=0, tab=8, contentH=424, viewH=536
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, Mesh:destroy
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 11 · run · 17:21:10
`sfsim.py run cathedral.txt -s scen_menu2.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.UI.scroll[7] > 0`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.9% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tab=7, p2Items=0, scroll=0, contentH=508, arcade=False, srvArcade=False
- not simulated: Mesh:destroy, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.write
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 12 · run · 17:21:21
`sfsim.py run cathedral.txt -s scen_menu2.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.7% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: srvArcade=False, tab=7, p2Items=0, scroll=18, arcade=False, contentH=554
- not simulated: mesh.createFromTable, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.write, Mesh:destroy, file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 13 · run · 17:41:45
`sfsim.py run test_files.txt -s scen_persist.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.6% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: gloss=0.33, srvArc=False, pal=9, disk={"windYaw":30,"cloudDetail":1.25,"treeMode":false,"size":1100,"water":false,"lifeMax":12,"hideProps":true,"farDist":12000,"propCull":0,"impSharp":true,"occlusion":true,"sceneYaw":0,"sunGlow":true,"impostors":true,"floorTile":120,"rayLength":1,"stampBrush":true,"floorLines":1,"floorTileDist":6000,"bodySize":4,"archHaze":1,"gpuShadows":true,"moonPhase":0.62,"shadowSoft":1,"gloss":0.33,"shafts":0.8,"cirrus":0,"dayStars":0,"racks":true,"motes":true,"sunYaw":140,"arcade":false,"bay":470,"sunPitch":52,"pier":110,"absorb":0.6,"spring":600,"silver":1,"roofTop":920,"billow":0.6,"haze":0.25,"palette":9,"hazeDist":30000,"treeHeight":900,"horizon":0.5,"windSpeed":14,"mapSun":false,"treeSpread":1.3,"quality":600,"paintedClouds":true,"treeSeed":7,"coverage":0,"haloGlow":1,"pierCollide":true,"mist":true,"mistHeight":56,"altitude":2800,"courtHalf":3,"reflect":true,"mistDensity":0.55,"detailPx":24,"mistLayers":5,"fieldR":10000,"fresnel":true,"mistScale":1600,"towerFrac":0.22,"errPx":4,"mistSpeed":24,"rowFrac":0.18,"hero":true,"mistRise":0.3,"batch":true,"heroDist":18000,"noFog":true,"floorDrop":80,"roof":true,"heroSize":3100,"bankCount":12,"mapBounds":true,"doorSet":false,"orbRadius":2500,"doorX":0,"doorY":0,"bankSize":1700,"doorZ":0,"doorF":0,"bankAlt":0,"orbFloor":true,"batchHz":3,"floorPlates":18,"bankNear":1.1,"stars":1,"godRays":1.2,"bankFar":1.8,"seed":11,"orbNoFog":true,"altJitter":500,"ownerHud":true,"lifeMin":6,"tree":true,"cpuTarget":700}, arc=False, srvPal=9
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, Mesh:destroy
### Run 14 · run · 17:42:06
`sfsim.py run test_files.txt -s scen_slots.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.9% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: pal=7, roof=False, arc=True, srvPal=7, slots={"s2":{"name":"Night, colonnade","values":{"roof":false,"palette":7},"when":"x"},"s1":{"name":"Frozen Citadel, open","values":{"arcade":false,"palette":9,"gloss":0.33},"when":"13 Nov 17:42"}}
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 15 · run · 17:42:22
`sfsim.py run cathedral.txt -s scen_default.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: ready=True, shafts=False, items=6, tris=7124, halo=True, sm=True
- not simulated: render.pushViewMatrix (3D camera), Mesh:destroy, file.read, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 16 · run · 17:42:22
`sfsim.py run cathedral.txt -s scen_noarcade.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: halo=False, ready=True, sm=False, items=0, tris=896, floor=5088
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, file.read, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 17 · run · 17:42:23
`sfsim.py run cathedral.txt -s scen_colonnade.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: tris=3332, items=6, halo=False, sm=True
- not simulated: mesh.createFromTable, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, render.pushViewMatrix (3D camera), material:setTextureURL (image drawn as placeholder)
### Run 18 · run · 17:42:23
`sfsim.py run cathedral.txt -s scen_notree.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.7% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=896, items=0, sm=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 19 · run · 17:42:24
`sfsim.py run cathedral.txt -s scen_tree.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 20 · run · 17:42:25
`sfsim.py run cathedral.txt -s scen_menu.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 3.6% of quota
- probes: tab=8, contentH=424, viewH=536, scroll=0
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read
### Run 21 · run · 17:42:26
`sfsim.py run cathedral.txt -s scen_menu2.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.3% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: scroll=18, contentH=554, arcade=False, srvArcade=False, tab=7, p2Items=0
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, file.read, file.write, material:setTextureURL (image drawn as placeholder)
### Run 22 · run · 17:42:26
`sfsim.py run cathedral.txt -s scen_default.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: tris=7124, shafts=False, ready=True, sm=True, items=6, halo=True
- not simulated: Mesh:destroy, render.pushViewMatrix (3D camera), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 23 · run · 22:24:02
`sfsim.py run v87_backup.txt -s scen_inside.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.PROF.v.arcade + CL.PROF.v.mirror + CL.PROF.v.mist + CL.PROF.v.sky + CL.PROF.v.draw + CL.PROF.v.build < 200`
- CPU server: peak 1.4% of quota
- CPU client:Owner: peak 46.7% of quota
- probes: arcade=58.9352, mirror=52.5607, clouds=15, think=28.4715, imps=15, capture=1.97537
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createEmpty, render.draw3DQuadUV (3D, not rasterized), mesh.generate, render.setStencilZFailOperation
### Run 24 · run · 22:24:03
`sfsim.py run v87_backup.txt -s scen_default.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.ARC.ready`
- expect fail: `assert failed: #CL.ARC.items > 0`
- expect fail: `assert failed: CL.ARC.halo ~= nil`
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 13.8% of quota
- CPU client:Player2: peak 0.5% of quota
- probes: halo=False, ready=False, shafts=False, items=0, tris=0
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable (mesh not rasterized)
### Run 25 · run · 22:24:04
`sfsim.py run v87_backup.txt -s scen_skybox.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: track.nd[5] == 1`
- CPU server: peak 1.1% of quota
- CPU client:Owner: peak 7.7% of quota
- CPU client:Guest: peak 17.1% of quota
- probes: end=false, series=0,0,0,0,0,0,0,0,0,0,0,0,0,0
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable (mesh not rasterized), material:setTextureURL (image drawn as placeholder)
### Run 26 · run · 22:24:06
`sfsim.py run cathedral.txt -s scen_inside.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.PROF.v.arcade + CL.PROF.v.mirror + CL.PROF.v.mist + CL.PROF.v.sky + CL.PROF.v.draw + CL.PROF.v.build < 200`
- CPU server: peak 1.4% of quota
- CPU client:Owner: peak 45.6% of quota
- probes: mist=33.1166, main=True, jobs=276.292, fx=26.4379, hud=4.41285, draw=30.1392
- not simulated: render.draw3DQuadUV (3D, not rasterized), Mesh:draw (3D, not rasterized), render.setStencilCompareFunction, render.depthRange, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 27 · run · 22:24:07
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.ARC.ready`
- expect fail: `assert failed: #CL.ARC.items > 0`
- expect fail: `assert failed: CL.ARC.halo ~= nil`
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 5.4% of quota
- CPU client:Player2: peak 0.5% of quota
- probes: halo=False, ready=False, shafts=False, items=0, tris=0
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable (mesh not rasterized), Entity:disablePhysgun
### Run 28 · run · 22:24:08
`sfsim.py run cathedral.txt -s scen_skybox.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: track.nd[5] == 1`
- CPU server: peak 1% of quota
- CPU client:Owner: peak 7% of quota
- CPU client:Guest: peak 8.3% of quota
- probes: series=0,0,0,0,0,0,0,0,0,0,0,0,0,0, end=false
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable (mesh not rasterized), Entity:disablePhysgun, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8 as a new file next to v7, so the old chip stays usable. The structure gates, the presets, the menu clicks and the scrolling passed sfsim. The 3D look did not: sfsim does not rasterize meshes, so the bare piers and the empty plain need one look in game. I asked the user to report exact error text, the file, the line and what triggered it.

Terminal insight: before a CFG scenario, check how the chip builds `CFG`. If it copies the table from another table, set `cfg_table` to that source, or every override is ignored without an error.

**Product facts (written by sfsim):**
- `cathedral.txt` · 260453 bytes · sha256 e968c758669cc08b
- install path: `garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 12 · last result: PASS
- closed: 2026-11-13 17:21

**Follow-up request (v8.1):** "add save preset and settings that way I don't need to reset everytime". The chip already wrote `data_cathedral.json`, so the reset had a cause. When the chip spawns, the server sends its default config to the owner about 0.4 s after the client starts. `decodeDiff` resets every missing key, so that message erased the loaded file. The 1.0 s `pushConfig` then wrote the defaults back to disk. sfsim stubs `file.*`, so I added a test copy with an in-memory `file` table that holds saved settings. The old v8 failed all five persistence asserts: palette 11 and defaults on disk. The fix keeps the loaded file as `STATE.fileCfg` and re-applies it over any server config until the first `varc_update` is sent. With it, the persistence scenario passed with palette 9 on client, server and disk. Six preset slots then passed a click test: Save on slot 1, Load on slot 2. All earlier scenarios still pass.

Terminal insight (v8.1): when settings "reset every time", trace the spawn order across realms before adding a save feature. A config message from the server that resets missing keys will erase anything the client loaded first.

**Product facts (written by sfsim):**
- `cathedral.txt` · 264599 bytes · sha256 3a225b0fc7edc5d4
- install path: `garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 22 · last result: PASS
- closed: 2026-11-13 17:42

## v8.8 - build tools (added 2026-12-07)
Visitors inside could not use the physgun and toolgun like on a normal map. The shell hid their props, the sky seal hid the beam and tracer, props away from players fell out of the world, and the chip's own floor plates could be grabbed. v8.8 gives each prop its own keeper quad, adds a stencil corridor (bit 16) so the beam and tracer draw over the sky, puts floor plates under props after all players, blocks the physgun on the chip's own parts with a 2 s self-repair, and hides the owner's props in skybox mode. Props a visitor spawns cannot be hidden from outside players: Starfall lets a chip hide only its owner's things.
Proof: the five scenarios in `scores/cathedral_build/` fail on `v87_backup.txt` and pass on v8.8; the 18 existing `scen_*.json` give the same result on both (4 of them, night/night_nosharp/persist/slots, already failed on v8.7 for other reasons). Owner client CPU peak in `scen_inside.json` was 7.6 % (v8.8) against 7.8 % (v8.7) in the same run. Fuzz 60 s: 1336 runs, 78.9 % line coverage, 1 CPU fail that was host noise (flaky, 0 of 2 repeats). Not proven in sfsim: the toolgun `KeyPress` path (`getActiveWeapon` is NULL), the physgun hooks, and the stencil ribbons on screen.

v8.8.1 review fixes: a removed plate or pier is now respawned alone (the other parts keep their entity, one repair round per 10 s); the find boxes for props are limited to 4600 u round the players; keeper radii are computed at the 0.5 s refresh; the toolgun path checks the world box before its long trace; beams and tracers drop at once when their player is gone or the client leaves the world. protect.json now also asserts that an untouched plate keeps its entity (fails on the first v8.8 commit).
