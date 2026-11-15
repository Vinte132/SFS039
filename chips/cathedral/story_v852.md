# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 07:45
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** try with this / seems not working (pasted: engine materials test chip, active line test:setMaterial("engine/writez"))

The user pasted a second test chip, a catalogue of engine and post-process materials with notes, and said the lower floor "seems not working". The one line not commented out was `test:setMaterial("engine/writez")`, noted as "blocks rendering of ents within/beyond". Two failures could hide behind those words. One: writez writes depth and no colour, so it can never be seen on a floor drawn after the scene, and it only hides what is drawn later behind it. Two: my floor could be broken for every material. v8.5 had passed sfsim, but sfsim does not rasterize 3D, so a floor that never appears on screen would still pass.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I looked for a reason the floor would vanish with any engine material. Every other mesh in the chip uses a material the chip creates with the $nocull flag. A loaded engine .vmt keeps back-face culling. The Source SDK in this folder (imaterialsystem.h) says the default `MATERIAL_CULLMODE_CCW` "culls polygons with counterclockwise winding". My grid triangles went (x0,y0), (x1,y0), (x1,y1): counter-clockwise seen from above. With Source axes, the view from above keeps that orientation on screen, so every lower-floor triangle faced away from the eye. Flat copy mode used a $nocull material, which explains why only it could work. Goals: 1) wind the grid clockwise; 2) prove the winding with a signed-area check, since sfsim cannot show culling; 3) tell the user which materials on their list can show on a floor and which never can. Test: the floor2 scenario and the full set must still pass; the signed area of both triangles must be negative.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Before the runs, a signed-area check on the new grid gave both triangles as clockwise seen from above, and the old first triangle as counter-clockwise. That is the only proof I have for the fix: sfsim draws no 3D, so culling cannot fail or pass in it. Runs 1 to 18 were the full set, with the lower floor on in floor2 and menu_floor2. All passed; they prove the change broke nothing, not that the floor now shows.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 07:45:26
`sfsim.py run prof_new.txt -s scen_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.9% of quota
- probes: f2tris=1, mat=models/props_combine/stasisshield_sheet, on=true, fa=2, srvMat=models/props_combine/stasisshield_sheet
- not simulated: render.setStencilWriteMask, render.setStencilZFailOperation, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable
### Run 2 · run · 07:45:26
`sfsim.py run prof_new.txt -s scen_inside.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 8.8% of quota
- probes: imps=15, main=True, jobs=4.7645, build=6.1343, sky=5.33349, arcade=8.87278
- not simulated: render.setStencilCompareFunction, render.setStencilFailOperation, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 3 · run · 07:45:27
`sfsim.py run cathedral.txt -s scen_chat.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 4.6% of quota
- probes: mat=models/props_combine/stasisshield_sheet, on=false, series=-1,0,0,0,1,1,1,1,1,1,0,0,0,0,0,0
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, file.write, file.read
### Run 4 · run · 07:45:28
`sfsim.py run cathedral.txt -s scen_menu_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.3% of quota
- probes: scroll=190, contentH=726, tab=8, viewH=536
- not simulated: Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder)
### Run 5 · run · 07:45:29
`sfsim.py run cathedral.txt -s scen_skybox.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Guest: peak 14.3% of quota
- probes: series=0,0,1,1,1,1,1,0,0,0,0,0,0,0, end=false
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, mesh.trianglesLeftRender, Mesh:destroy, file.read
### Run 6 · run · 07:45:29
`sfsim.py run cathedral.txt -s scen_skybox_off.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.7% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: end=false, series=0,0,0,0,0,0,0,0,0,0,0,0,0,0
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.trianglesLeftRender, material:setTextureURL (image drawn as placeholder), file.read, Mesh:destroy, mesh.createFromTable
### Run 7 · run · 07:45:30
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: halo=True, ready=True, tris=7124, items=6, sm=True, shafts=False
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, render.pushViewMatrix (3D camera), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 8 · run · 07:45:30
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.6% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: floor=5088, ready=True, sm=False, items=0, tris=896, halo=False
- not simulated: file.read, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 9 · run · 07:45:31
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.7% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=3332, items=6, halo=False, sm=True
- not simulated: Mesh:destroy, render.pushViewMatrix (3D camera), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 10 · run · 07:45:32
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: sm=False, items=1, tris=2912
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, Mesh:destroy, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 11 · run · 07:45:32
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.5% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: tris=896, items=0, sm=False
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, file.read, material:setTextureURL (image drawn as placeholder), mesh.createFromTable
### Run 12 · run · 07:45:33
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 6.6% of quota
- probes: scroll=0, tab=8, contentH=460, viewH=536
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 13 · run · 07:45:34
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.1% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: contentH=554, arcade=False, srvArcade=False, tab=7, p2Items=0, scroll=18
- not simulated: Mesh:destroy, file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.write
### Run 14 · run · 07:45:35
`sfsim.py run cathedral.txt -s scen_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.9% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: srvGr=0.65, past=2, pal=7, fut=0, gr=0.65, tab=2
- not simulated: Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.write, file.read
### Run 15 · run · 07:45:36
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 10.9% of quota
- probes: vis=0, p2hud=false, mid=1
- not simulated: render.pushViewMatrix (3D camera), Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read
### Run 16 · run · 07:45:37
`sfsim.py run cathedral.txt -s scen_kick.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.9% of quota
- CPU client:Player2: peak 15.8% of quota
- probes: p2hud=false, vis=0, tab=10
- not simulated: material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read
### Run 17 · run · 07:45:37
`sfsim.py run test_v852.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: srvPal=9, gloss=0.33, srvArc=False, pal=9, disk={"floorTileDist":6000,"archHaze":1,"farDist":12000,"gpuShadows":true,"shadowSoft":1,"palette":9,"occlusion":true,"noFog":true,"shafts":0.8,"size":1100,"batch":true,"treeMode":false,"stampBrush":true,"racks":true,"errPx":4,"haloGlow":1,"hideProps":true,"batchHz":3,"bay":470,"propCull":0,"pier":110,"spring":600,"motes":true,"roofTop":920,"stars":1,"courtHalf":3,"tree":true,"treeHeight":900,"bodySize":4,"paintedClouds":true,"arcade":false,"moonPhase":0.62,"mist":true,"gloss":0.33,"mistDensity":0.55,"floor2":false,"altitude":2800,"floor2Depth":320,"sunGlow":true,"altJitter":500,"cirrus":0,"floor2Tile":256,"dayStars":0,"mistHeight":56,"floor2Mix":0.85,"mapSun":false,"floor2See":0.5,"sunYaw":140,"rowFrac":0.18,"doorX":0,"floor2Copy":false,"reflect":true,"sunPitch":52,"coverage":0,"doorSet":false,"fieldR":10000,"heroSize":3100,"doorY":0,"doorZ":0,"bankCount":12,"mistLayers":5,"towerFrac":0.22,"absorb":0.6,"mistScale":1600,"doorF":0,"hazeDist":30000,"mistSpeed":24,"floor2Bright":1,"rayLength":1,"mistRise":0.3,"bankNear":1.1,"godRays":1.2,"roof":true,"bankFar":1.8,"impostors":true,"treeSpread":1.3,"silver":1,"windSpeed":14,"mapBounds":true,"floor2Mat":"models/props_combine/portalball001_sheet","orbRadius":2500,"windYaw":30,"treeSeed":7,"billow":0.6,"floorDrop":80,"bankAlt":0,"bankSize":1700,"orbFloor":true,"lifeMin":6,"floorPlates":18,"seed":11,"heroDist":18000,"lifeMax":12,"pierCollide":true,"quality":600,"orbNoFog":true,"impSharp":true,"ownerHud":true,"fresnel":true,"hideOwner":false,"haze":0.25,"sceneYaw":0,"cpuTarget":700,"hero":true,"horizon":0.5,"floor2R":9000,"cloudDetail":1.25,"floorTile":120,"water":false,"detailPx":24,"floorLines":1}, arc=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, material:setTextureURL (image drawn as placeholder)
### Run 18 · run · 07:45:38
`sfsim.py run test_v852.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: pal=7, arc=True, roof=False, srvPal=7, slots={"s1":{"when":"14 Nov 07:45","name":"Frozen Citadel, open","values":{"palette":9,"gloss":0.33,"arcade":false}},"s2":{"when":"x","name":"Night, colonnade","values":{"palette":7,"roof":false}}}
- not simulated: mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, material:setTextureURL (image drawn as placeholder)
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.5.2 over the same file; v8.5.1 is kept as v851_backup.txt. The fix is one line of vertex order, and it is unverified in game. writez stays invisible by design: it writes depth only, and nothing is drawn behind the lower floor after it. In game: type `!floor2` with the default material and look down; then try `!floor2 matsys_regressiontest/background`, which is an opaque picture and easy to spot; then `!floor2 pp/videoupscale`. If the floor is still missing, check whether Flat copy shows it: if Flat copy works and the shader does not, culling or lighting is still the cause. Send the material path and what you saw.

Terminal insight: a chip that only ever draws with its own $nocull materials hides its winding mistakes. The first engine material exposes them, so set the winding right, clockwise toward the eye, whenever a mesh can take a foreign material.

**Product facts (written by sfsim):**
- `cathedral.txt` · 287224 bytes · sha256 7805eb32ea245d92
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 18 · last result: PASS
- closed: 2026-11-14 07:45
