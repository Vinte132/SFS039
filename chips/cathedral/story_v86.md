# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 07:54
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** This will work, can you patch the galaxy nighttime as it square and material isn't synced right off set c

The user accepted the lower-floor fix and named a new fault in few words: the night galaxy is "square", and its material "isn't synced right", "off set". The night sky's HD stars come from one URL texture, `stars-up.png` on GitHub, put on a 5-face cube around the eye with each face's UVs rotated by a quarter turn "so faces don't repeat visibly". I downloaded the texture: 2048 by 2048, a single photo of the Milky Way as one vertical band, and its edges do not tile (top-to-bottom edge difference 8.1 against 3.1 between neighbouring rows). The cube design assumed a tileable star field. With a band, each face showed its own copy, turned, cut off at the cube edges.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
sfsim does not draw 3D, so the picture had to come from the mapping itself. I wrote a small renderer that looks straight up and samples the texture with the chip's old face formulas and with the new ones. Goals: 1) map the photo once over a dome, zenith at the picture's centre and the horizon on its inscribed circle (azimuthal equidistant), 12 rings by 32 sectors, so the band runs through the zenith and arcs from horizon to horizon with no seam; 2) keep the horizon fade and brightness in the vertex colours as before; 3) show the stars in the floor reflection with a z-mirrored matrix, because the painted sky already mirrors there and the HD stars did not; 4) a Galaxy direction slider. Test: the before picture must show the seams the user described, the after picture one band; then a Night run must build the star mesh with no errors.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Before any sfsim run, the look-up renderer drew both mappings into galaxy_before_after.png. Before: a square central face with its own vertical band, cut-off bands on the side faces, hard seams at every cube edge, the user's "square" and "off set". After: one band from horizon to horizon at the chosen direction, no seam. My first dome put the band across the Galaxy direction, not along it; I added a quarter turn so the slider points the band. Run 1, Night palette with the owner inside, built the star mesh at 736 triangles, but `STARS.ready` stayed false: sfsim never fires the texture-download callbacks, so the draw path, the new mirrored draw included, never ran. I made a test copy that grants the URL permission and fires both callbacks after 0.5 s, as the game does. Run 2 failed only on that assert, because I had granted permission without the callbacks; run 3 passed with ready true, so the dome and the mirrored dome were drawn every frame without errors. Runs 4 to 21 were the full regression set: all pass.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 07:54:17
`sfsim.py run prof_new.txt -s scen_night.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.5% of quota
- probes: key=1.000:0.500:35.0, failed=false, stris=736, ready=false, smesh=Mesh [sfsim stand-in]
- not simulated: render.setStencilTestMask, render.setStencilWriteMask, render.setStencilZFailOperation, mesh.createFromTable, mesh.generate, render.draw3DQuadUV (3D, not rasterized)
### Run 2 · run · 07:54:28
`sfsim.py run prof_stars.txt -s scen_night.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.STARS.ready == true`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- probes: stris=736, key=1.000:0.500:35.0, smesh=Mesh [sfsim stand-in], ready=false, failed=false
- not simulated: Mesh:destroy, render.setStencilReferenceValue, render.setStencilPassOperation, render.setStencilFailOperation, render.draw3DQuadUV (3D, not rasterized), render.pushViewMatrix (3D camera)
### Run 3 · run · 07:54:50
`sfsim.py run prof_stars.txt -s scen_night.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.7% of quota
- probes: ready=true, key=1.000:0.500:35.0, failed=false, stris=736, smesh=Mesh [sfsim stand-in]
- not simulated: render.draw3DQuadUV (3D, not rasterized), render.pushViewMatrix (3D camera), render.setStencilCompareFunction, render.depthRange, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 4 · run · 07:55:00
`sfsim.py run prof_new.txt -s scen_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9% of quota
- probes: srvMat=models/props_combine/stasisshield_sheet, mat=models/props_combine/stasisshield_sheet, f2tris=1, fa=2, on=true
- not simulated: render.setStencilFailOperation, render.setStencilPassOperation, render.setStencilReferenceValue, material:setTextureURL (image drawn as placeholder), file.read, mesh.createFromTable
### Run 5 · run · 07:55:01
`sfsim.py run prof_new.txt -s scen_inside.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 9% of quota
- probes: sky=5.3708, think=5.61972, mirror=8.53707, mist=4.41015, fx=4.52346, build=5.25943
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.setStencilCompareFunction, render.setStencilFailOperation, Mesh:destroy
### Run 6 · run · 07:55:01
`sfsim.py run cathedral.txt -s scen_chat.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 4% of quota
- probes: on=false, mat=models/props_combine/stasisshield_sheet, series=-1,0,0,0,1,1,1,1,1,1,0,0,0,0,0,0
- not simulated: Mesh:destroy, file.read, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 7 · run · 07:55:02
`sfsim.py run cathedral.txt -s scen_menu_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- probes: tab=8, contentH=726, viewH=536, scroll=190
- not simulated: Mesh:destroy, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 8 · run · 07:55:03
`sfsim.py run cathedral.txt -s scen_skybox.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Guest: peak 15.3% of quota
- probes: end=false, series=0,0,1,1,1,1,1,0,0,0,0,0,0,0
- not simulated: Mesh:destroy, mesh.trianglesLeftRender, file.read, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder)
### Run 9 · run · 07:55:03
`sfsim.py run cathedral.txt -s scen_skybox_off.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.5% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: series=0,0,0,0,0,0,0,0,0,0,0,0,0,0, end=false
- not simulated: mesh.createFromTable, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender
### Run 10 · run · 07:55:04
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=6, tris=7124, halo=True, sm=True, ready=True, shafts=False
- not simulated: render.pushViewMatrix (3D camera), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), Mesh:destroy
### Run 11 · run · 07:55:05
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: sm=False, items=0, tris=896, floor=5088, halo=False, ready=True
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, file.read
### Run 12 · run · 07:55:05
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=3332, halo=False, items=6, sm=True
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.trianglesLeftRender, file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 13 · run · 07:55:06
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: material:setTextureURL (image drawn as placeholder), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 14 · run · 07:55:07
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: tris=896, items=0, sm=False
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, file.read, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 15 · run · 07:55:07
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 5.7% of quota
- probes: scroll=0, tab=8, contentH=460, viewH=536
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, file.read, mesh.createFromTable, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 16 · run · 07:55:08
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.4% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: tab=7, p2Items=0, scroll=18, contentH=554, arcade=False, srvArcade=False
- not simulated: Mesh:destroy, file.write, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 17 · run · 07:55:09
`sfsim.py run cathedral.txt -s scen_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.5% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: fut=0, tab=2, srvGr=0.65, gr=0.65, past=2, pal=7
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read, material:setTextureURL (image drawn as placeholder), Mesh:destroy, file.write, mesh.createFromTable
### Run 18 · run · 07:55:10
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 12.7% of quota
- probes: p2hud=false, vis=0, mid=1
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), render.pushViewMatrix (3D camera), Mesh:destroy, mesh.trianglesLeftRender, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 19 · run · 07:55:11
`sfsim.py run cathedral.txt -s scen_kick.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.2% of quota
- CPU client:Player2: peak 16.8% of quota
- probes: p2hud=false, vis=0, tab=10
- not simulated: mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, render.pushViewMatrix (3D camera), material:setTextureURL (image drawn as placeholder), Mesh:destroy
### Run 20 · run · 07:55:12
`sfsim.py run test_v86.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.9% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: disk={"floor2Bright":1,"mistDensity":0.55,"mistLayers":5,"size":1100,"mistScale":1600,"mistSpeed":24,"mistRise":0.3,"rayLength":1,"mapBounds":true,"bodySize":4,"bankFar":1.8,"moonPhase":0.62,"pierCollide":true,"seed":11,"orbFloor":true,"errPx":4,"floorPlates":18,"horizon":0.5,"windYaw":30,"godRays":1.2,"treeMode":false,"bay":470,"dayStars":0,"motes":true,"ownerHud":true,"galaxyYaw":35,"hideOwner":false,"mapSun":false,"lifeMax":12,"cpuTarget":700,"shadowSoft":1,"sunYaw":140,"floor2":false,"cloudDetail":1.25,"stars":1,"floor2Copy":false,"detailPx":24,"sceneYaw":0,"doorSet":false,"absorb":0.6,"quality":600,"reflect":true,"silver":1,"floorTile":120,"farDist":12000,"fieldR":10000,"impSharp":true,"cirrus":0,"hazeDist":30000,"floorTileDist":6000,"doorX":0,"archHaze":1,"doorZ":0,"doorF":0,"impostors":true,"paintedClouds":true,"batch":true,"coverage":0,"stampBrush":true,"hideProps":true,"shafts":0.8,"floor2R":9000,"altitude":2800,"fresnel":true,"batchHz":3,"altJitter":500,"billow":0.6,"arcade":false,"racks":true,"mist":true,"haloGlow":1,"towerFrac":0.22,"palette":9,"windSpeed":14,"rowFrac":0.18,"sunPitch":52,"tree":true,"pier":110,"heroDist":18000,"floorLines":1,"spring":600,"gloss":0.33,"heroSize":3100,"roofTop":920,"treeHeight":900,"bankCount":12,"courtHalf":3,"roof":true,"hero":true,"bankSize":1700,"haze":0.25,"bankAlt":0,"bankNear":1.1,"treeSpread":1.3,"water":false,"lifeMin":6,"treeSeed":7,"doorY":0,"noFog":true,"propCull":0,"floor2Mat":"models/props_combine/portalball001_sheet","floor2Depth":320,"occlusion":true,"orbRadius":2500,"floorDrop":80,"floor2Tile":256,"sunGlow":true,"orbNoFog":true,"floor2Mix":0.85,"mistHeight":56,"floor2See":0.5,"gpuShadows":true}, arc=False, srvPal=9, gloss=0.33, srvArc=False, pal=9
- not simulated: Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 21 · run · 07:55:13
`sfsim.py run test_v86.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.9% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: srvPal=7, roof=False, pal=7, arc=True, slots={"s1":{"when":"14 Nov 07:55","name":"Frozen Citadel, open","values":{"arcade":false,"palette":9,"gloss":0.33}},"s2":{"when":"x","name":"Night, colonnade","values":{"palette":7,"roof":false}}}
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.6 over the same file; v8.5.2 is kept as v852_backup.txt, with galaxy_before_after.png as the picture of the change. Not verified in game: the exact on-screen look, and how the mirrored band reads through the glossy floor. In game, at Night: look up and follow the band from one horizon to the other; turn Galaxy direction in the Sky tab; look down at the floor for the reflected band. Each viewer must allow the URL texture permission once, or they see the simpler painted stars. If the band looks stretched or wrong, send a screenshot.

Terminal insight: download the asset before reasoning about its mapping. One look at stars-up.png showed a single band, not a tileable field, and that fact decided the whole design.

**Product facts (written by sfsim):**
- `cathedral.txt` · 288700 bytes · sha256 0945ceeedba7e5b7
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 21 · last result: PASS
- closed: 2026-11-14 07:55
