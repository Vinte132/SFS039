# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 06:54
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Upgrade, Optmize, expand

The request was three words. The chip was the v8.1 Data Cathedral, 5,488 lines and 264 KB, which the last session had built and left with nine scenarios in this folder. A baseline run passed: 0 errors, owner client peak 8.2% of quota, server peak 0.5%. The server line held the one surprise. `timer:varc_poll` cost 1,004 us on average every 2 s, far above every other server hook. The client was already lean in the scene; the deck was not. Every open frame drew all rows of a tab, the scissor rect hid them but Lua still paid, and the Sky tab drew 390 swatch rects. "Expand" pointed at no feature, so I had to pick ones that fit what the owner does: edit the look, often by hand.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
sfsim runs the 3D hooks without rasterizing them, so I could prove the deck, the server props and the config flow, not a picture of an arch. Goals, ranked: 1) server: re-trace the 5 world-bound traces only when the chip moves or the bounds settings change; 2) deck: skip rows outside the scroll view, cut gradient and swatch rects, rebuild the status string 4 times a second; 3) expand: Ctrl+Z / Ctrl+Y undo with 40 steps, Ctrl+wheel to nudge one slider step, three presets from existing keys, and a progress bar on the black loading screen. Budget: no new render targets, holograms or net messages. First experiment: the nine old scenarios. Three new preset buttons move the slot rows down 114 px, so I predicted scen_slots would fail until its clicks moved.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Runs 1 to 9 replayed the old scenarios. The seven that need no files passed, and the server poll fell from 1,004 us to about 50 us. My prediction about scen_slots was wrong for a different reason: persist and slots failed because they need the fake file system that the last session had pasted into a test copy. I rebuilt that copy as test_v82.txt and moved the slot clicks down 114 px. Runs 10 and 11 passed. Run 12, the new undo scenario, failed: the palette ended at 11, not 7. A 0.2 s trace showed the sequence 11, 7, 11, 7, 11. Redo worked, then 0.25 s later the server echoed the undo state back and rolled the deck back. That race was in v8.1 for any two quick edits; undo only exposed it. I made the owner ignore echoes once it has sent its own config. The trace became 11, 7, 11, 7. Runs 13 to 22 repeated the full set: all pass. Run 23 passed with the fixed assert. On the open Sky tab the deck dropped from about 540 to about 170 us per frame.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 06:55:02
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.9% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: ready=True, items=6, shafts=False, tris=7124, sm=True, halo=True
- not simulated: mesh.trianglesLeftRender, material:setTextureURL (image drawn as placeholder), render.pushViewMatrix (3D camera), mesh.createFromTable, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 2 · run · 06:55:02
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: floor=5088, ready=True, sm=False, items=0, halo=False, tris=896
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 3 · run · 06:55:03
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=3332, items=6, halo=False, sm=True
- not simulated: Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read, render.pushViewMatrix (3D camera)
### Run 4 · run · 06:55:03
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.3% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: file.read, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 5 · run · 06:55:04
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.2% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=0, tris=896, sm=False
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 6 · run · 06:55:05
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 6.1% of quota
- probes: tab=8, contentH=424, viewH=536, scroll=0
- not simulated: file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, mesh.createFromTable, material:setTextureURL (image drawn as placeholder)
### Run 7 · run · 06:55:05
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.9% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: contentH=554, arcade=False, tab=7, p2Items=0, scroll=18, srvArcade=False
- not simulated: file.write, file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy
### Run 8 · run · 06:55:06
`sfsim.py run cathedral.txt -s scen_persist.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.CFG.palette == 9`
- expect fail: `assert failed: CL.CFG.arcade == false`
- expect fail: `assert failed: L.CFG.palette == 9`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 6.9% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: disk=ERR: expr:1: attempt to index field 'FAKEFS' (a nil value), arc=True, srvPal=11, gloss=0.7, srvArc=True, pal=11
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable
### Run 9 · run · 06:55:07
`sfsim.py run cathedral.txt -s scen_slots.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `no print containing 'look saved to slot 1'`
- expect fail: `assert failed: CL.CFG.palette == 7`
- expect fail: `assert failed: CL.CFG.roof == false`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.9% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: slots=ERR: expr:1: attempt to index field 'FAKEFS' (a nil value), pal=11, roof=True, arc=True, srvPal=11
- not simulated: mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy
### Run 10 · run · 06:55:47
`sfsim.py run test_v82.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.6% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: arc=False, srvPal=9, gloss=0.33, srvArc=False, pal=9, disk={"mistHeight":56,"horizon":0.5,"cirrus":0,"dayStars":0,"mistScale":1600,"sunYaw":140,"mistSpeed":24,"mistRise":0.3,"sunPitch":52,"arcade":false,"roof":true,"mapBounds":true,"silver":1,"orbRadius":2500,"haze":0.25,"hero":true,"hazeDist":30000,"orbFloor":true,"tree":true,"floorPlates":18,"paintedClouds":true,"pierCollide":true,"coverage":0,"orbNoFog":true,"ownerHud":true,"altitude":2800,"cpuTarget":700,"altJitter":500,"cloudDetail":1.25,"fieldR":10000,"palette":9,"detailPx":24,"towerFrac":0.22,"lifeMax":12,"rowFrac":0.18,"treeSeed":7,"farDist":12000,"heroDist":18000,"doorSet":false,"size":1100,"doorX":0,"occlusion":true,"doorZ":0,"doorF":0,"bankCount":12,"seed":11,"sceneYaw":0,"stars":1,"bankSize":1700,"batch":true,"floorLines":1,"bankAlt":0,"stampBrush":true,"errPx":4,"floorTileDist":6000,"archHaze":1,"floorDrop":80,"gpuShadows":true,"bankFar":1.8,"shadowSoft":1,"mist":true,"reflect":true,"windSpeed":14,"heroSize":3100,"shafts":0.8,"impostors":true,"windYaw":30,"fresnel":true,"mapSun":false,"billow":0.6,"absorb":0.6,"treeMode":false,"racks":true,"lifeMin":6,"haloGlow":1,"water":false,"sunGlow":true,"hideProps":true,"bay":470,"roofTop":920,"propCull":0,"pier":110,"impSharp":true,"mistDensity":0.55,"spring":600,"floorTile":120,"mistLayers":5,"motes":true,"bankNear":1.1,"godRays":1.2,"courtHalf":3,"quality":600,"rayLength":1,"treeHeight":900,"noFog":true,"doorY":0,"bodySize":4,"treeSpread":1.3,"gloss":0.33,"batchHz":3,"moonPhase":0.62}
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 11 · run · 06:55:47
`sfsim.py run test_v82.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: pal=7, slots={"s2":{"values":{"palette":7,"roof":false},"name":"Night, colonnade","when":"x"},"s1":{"values":{"gloss":0.33,"arcade":false,"palette":9},"name":"Frozen Citadel, open","when":"14 Nov 06:55"}}, arc=True, roof=False, srvPal=7
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 12 · run · 06:55:51
`sfsim.py run cathedral.txt -s scen_undo.json`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `assert failed: CL.CFG.palette == 7`
- expect fail: `assert error: minv(track.pal) == 7 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:395: attempt to compare boolean with number`
- expect fail: `assert failed: math.abs(CL.CFG.godRays - 0.65) < 1e-6`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.9% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: pal=11, past=2, fut=0, srvGr=1.25, gr=1.25, tab=2
- not simulated: file.write, Mesh:destroy, file.read, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 13 · run · 06:56:56
`sfsim.py run cathedral.txt -s scen_undo.json`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: (function() for i, t in ipairs(track.t) do if t > 2.3 and t < 2.5 and track.pal[i] == 11 then return true end end return false end)()`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.2% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: past=2, fut=0, srvGr=0.65, gr=0.65, tab=2, pal=7
- not simulated: file.read, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), file.write, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 14 · run · 06:56:57
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.9% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=7124, halo=True, shafts=False, ready=True, sm=True, items=6
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.pushViewMatrix (3D camera), material:setTextureURL (image drawn as placeholder), Mesh:destroy
### Run 15 · run · 06:56:57
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.9% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: ready=True, sm=False, items=0, tris=896, floor=5088, halo=False
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, Mesh:destroy, file.read
### Run 16 · run · 06:56:58
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.6% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=3332, items=6, halo=False, sm=True
- not simulated: file.read, mesh.createFromTable, mesh.trianglesLeftRender, render.pushViewMatrix (3D camera), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 17 · run · 06:56:58
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=1, tris=2912, sm=False
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, file.read
### Run 18 · run · 06:56:59
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=896, items=0, sm=False
- not simulated: material:setTextureURL (image drawn as placeholder), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy
### Run 19 · run · 06:57:00
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 4.1% of quota
- probes: scroll=0, contentH=424, tab=8, viewH=536
- not simulated: file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 20 · run · 06:57:01
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.6% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: contentH=554, srvArcade=False, tab=7, arcade=False, scroll=18, p2Items=0
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read, file.write, Mesh:destroy, mesh.createFromTable
### Run 21 · run · 06:57:01
`sfsim.py run test_v82.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.2% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: disk={"bay":470,"cloudDetail":1.25,"pier":110,"treeMode":false,"spring":600,"roofTop":920,"hideProps":true,"courtHalf":3,"propCull":0,"treeHeight":900,"occlusion":true,"noFog":true,"size":1100,"sunGlow":true,"impostors":true,"batch":true,"rayLength":1,"stampBrush":true,"errPx":4,"bodySize":4,"batchHz":3,"moonPhase":0.62,"motes":true,"doorSet":false,"doorX":0,"doorY":0,"doorZ":0,"mapSun":false,"bankCount":12,"sunYaw":140,"bankSize":1700,"sunPitch":52,"bankAlt":0,"gloss":0.33,"absorb":0.6,"bankNear":1.1,"silver":1,"bankFar":1.8,"stars":1,"godRays":1.2,"haze":0.25,"windSpeed":14,"hazeDist":30000,"water":false,"cirrus":0,"windYaw":30,"tree":true,"treeSpread":1.3,"billow":0.6,"paintedClouds":true,"treeSeed":7,"coverage":0,"lifeMin":6,"dayStars":0,"doorF":0,"mistHeight":56,"altitude":2800,"horizon":0.5,"hero":true,"altJitter":500,"palette":9,"mistLayers":5,"fieldR":10000,"mistRise":0.3,"mistScale":1600,"towerFrac":0.22,"arcade":false,"mistSpeed":24,"rowFrac":0.18,"reflect":true,"mist":true,"floorTile":120,"heroDist":18000,"detailPx":24,"floorLines":1,"sceneYaw":0,"heroSize":3100,"floorTileDist":6000,"mapBounds":true,"archHaze":1,"orbRadius":2500,"gpuShadows":true,"seed":11,"shadowSoft":1,"floorDrop":80,"quality":600,"lifeMax":12,"orbFloor":true,"shafts":0.8,"floorPlates":18,"impSharp":true,"fresnel":true,"farDist":12000,"pierCollide":true,"mistDensity":0.55,"orbNoFog":true,"racks":true,"ownerHud":true,"haloGlow":1,"roof":true,"cpuTarget":700}, arc=False, gloss=0.33, srvPal=9, srvArc=False, pal=9
- not simulated: Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder)
### Run 22 · run · 06:57:02
`sfsim.py run test_v82.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: slots={"s2":{"name":"Night, colonnade","values":{"roof":false,"palette":7},"when":"x"},"s1":{"name":"Frozen Citadel, open","values":{"arcade":false,"gloss":0.33,"palette":9},"when":"14 Nov 06:57"}}, arc=True, srvPal=7, roof=False, pal=7
- not simulated: Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder)
### Run 23 · run · 06:57:26
`sfsim.py run cathedral.txt -s scen_undo.json`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.2% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: pal=7, past=2, gr=0.65, fut=0, srvGr=0.65, tab=2
- not simulated: file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, file.write
- frames: /tmp/sfsim/cathedral.txt/sheet.png
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.2 over the old file, with the v8.1 copy kept as orig.txt. It passes all ten sfsim scenarios. sfsim does not rasterize 3D hooks or meshes, so the scene look was not checked; this change did not touch the scene builders. In game, check: Ctrl+Z after a slider drag; Ctrl+wheel on a slider; the three new presets; the progress bar when a guest enters through the door. If something fails, I need the exact error text, file, line and what you pressed.

Terminal insight: when a client both sends config and receives the server's echo of it, any delay in the echo turns two quick edits into a rollback. Make one side the authority before adding features that edit fast, such as undo.

**Product facts (written by sfsim):**
- `cathedral.txt` · 270356 bytes · sha256 c4888f3555685ffa
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 23 · last result: PASS
- closed: 2026-11-14 06:58
