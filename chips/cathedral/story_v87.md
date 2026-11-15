# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 08:01
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** band looks good, any way to sharpen the stars and image looks blurry a bit [screenshot]

The user liked the single band from v8.6 and sent a screenshot looking up at night: the stars were soft blobs, smeared outward near the screen edges, with the galaxy's dust lanes a little mushy. The cause was in Starfall's own loader, which I read in sflib.lua: a URL image is drawn by an HTML panel into one 1024 by 1024 render target. The 2048 px photo is halved, then spread over the whole dome, about 6 texels per degree of sky. On the user's 2560 px wide screen that is magnified three to four times.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
Loading the photo at full resolution in four quadrants would work through `layout` offsets, but each quadrant costs a render target, and Starfall's default bank is 20 per player across all chips; this chip already holds 17. I rejected that. The other road is geometry: stars drawn as tiny quads are sharp at any resolution, since the GPU rasterizes their edges at screen pixels. Goals: 1) a static mesh of about 2,500 star quads on the dome, each facing the eye and textured with one round dot from the existing brush atlas (no new render target), fixed seed so every player sees the same stars, denser near the band, magnitudes m = r^4, a few warm and blue tints, the same horizon fade; 2) the photo kept for the glow, dimmed to 0.75; 3) sliders for count, size and photo brightness; 4) both layers mirrored in the floor. Test: with the URL callbacks forced, the sharp mesh must hold 5,000 triangles and both layers must draw with no errors; with sharp stars at 0, the mesh must be gone.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1, Night with the URL callbacks forced, built the photo dome at 736 triangles and the sharp layer at 4,704 triangles: 2,352 of the 2,500 stars, the rest dropped by the horizon fade. One assert failed, and it was mine: I probed `CL.BRUSH`, but `BRUSH` is a chip global, so the probe needed `CG.BRUSH`. Run 2, sharp stars at 0, passed with no sharp mesh and the photo alone. After the probe fix, runs 3 and 4 passed; the owner client peaked at 8.6% with and 8.7% without the sharp layer, so the static mesh costs no measurable Lua time. Runs 5 to 22 were the full regression set: all pass. sfsim cannot show the result, so I rendered a 40 by 25 degree patch at the user's screen scale (stars_sharp_preview.png): the photo magnified four times on the left, the photo at 0.75 with crisp dots on the right.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 08:01:06
`sfsim.py run prof_stars.txt -s scen_night.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: CL.BRUSH.ready == true -> expr:1: attempt to index field 'BRUSH' (a nil value)`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.5% of quota
- probes: key=1.000:0.500:35.0:0.75, stris=736, sharpTris=4704, smesh=Mesh [sfsim stand-in], brush=ERR: expr:1: attempt to index field 'BRUSH' (a nil value), ready=true
- not simulated: mesh.createEmpty, mesh.createFromTable, mesh.generate, Mesh:destroy, Mesh:draw, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 2 · run · 08:01:07
`sfsim.py run prof_stars.txt -s scen_night_nosharp.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.9% of quota
- probes: failed=false, stris=736, sharpTris=0, smesh=Mesh [sfsim stand-in], brush=ERR: expr:1: attempt to index field 'BRUSH' (a nil value), ready=true
- not simulated: render.setStencilZFailOperation, mesh.generate, file.read, mesh.createEmpty, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 3 · run · 08:01:20
`sfsim.py run prof_stars.txt -s scen_night.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.6% of quota
- probes: ready=true, failed=false, key=1.000:0.500:35.0:0.75, stris=736, sharpTris=4704, smesh=Mesh [sfsim stand-in]
- not simulated: render.setStencilCompareFunction, render.setStencilFailOperation, render.setStencilPassOperation, render.setStencilReferenceValue, mesh.createEmpty, render.setStencilTestMask
### Run 4 · run · 08:01:21
`sfsim.py run prof_stars.txt -s scen_night_nosharp.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.7% of quota
- probes: failed=false, stris=736, sharpTris=0, smesh=Mesh [sfsim stand-in], brush=true, ready=true
- not simulated: mesh.createFromTable, render.setStencilFailOperation, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, render.depthRange, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 5 · run · 08:01:21
`sfsim.py run prof_new.txt -s scen_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.5% of quota
- probes: fa=2, on=true, srvMat=models/props_combine/stasisshield_sheet, mat=models/props_combine/stasisshield_sheet, f2tris=1
- not simulated: render.setStencilTestMask, render.setStencilWriteMask, Mesh:destroy, render.draw3DQuadUV (3D, not rasterized), file.read, mesh.createEmpty
### Run 6 · run · 08:01:22
`sfsim.py run prof_new.txt -s scen_inside.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.5% of quota
- probes: capture=0.0396613, jobs=4.1652, build=6.56187, sky=5.64353, think=5.91828, mirror=9.49444
- not simulated: Mesh:destroy, Mesh:draw, render.draw3DQuadUV (3D, not rasterized), render.setStencilCompareFunction, render.depthRange, render.setStencilFailOperation
### Run 7 · run · 08:01:23
`sfsim.py run cathedral.txt -s scen_chat.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 5.7% of quota
- probes: mat=models/props_combine/stasisshield_sheet, on=false, series=-1,0,0,0,1,1,1,1,1,1,0,0,0,0,0,0
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, mesh.createFromTable, file.write, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 8 · run · 08:01:24
`sfsim.py run cathedral.txt -s scen_menu_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.2% of quota
- probes: scroll=190, tab=8, contentH=726, viewH=536
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read, Mesh:destroy, mesh.createFromTable
### Run 9 · run · 08:01:24
`sfsim.py run cathedral.txt -s scen_skybox.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.6% of quota
- CPU client:Guest: peak 13.8% of quota
- probes: series=0,0,1,1,1,1,1,0,0,0,0,0,0,0, end=false
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.trianglesLeftRender, mesh.createFromTable, file.read, material:setTextureURL (image drawn as placeholder)
### Run 10 · run · 08:01:25
`sfsim.py run cathedral.txt -s scen_skybox_off.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:Guest: peak 0.2% of quota
- probes: series=0,0,0,0,0,0,0,0,0,0,0,0,0,0, end=false
- not simulated: mesh.trianglesLeftRender, Mesh:destroy, mesh.createFromTable, file.read, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 11 · run · 08:01:26
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: tris=7124, halo=True, ready=True, sm=True, items=6, shafts=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read, mesh.trianglesLeftRender, Mesh:destroy
### Run 12 · run · 08:01:26
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: floor=5088, tris=896, ready=True, halo=False, items=0, sm=False
- not simulated: Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 13 · run · 08:01:27
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=6, tris=3332, sm=True, halo=False
- not simulated: mesh.createFromTable, Mesh:destroy, file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder)
### Run 14 · run · 08:01:28
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.7% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: mesh.createFromTable, material:setTextureURL (image drawn as placeholder), file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 15 · run · 08:01:28
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.3% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=896, items=0, sm=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read, Mesh:destroy, material:setTextureURL (image drawn as placeholder)
### Run 16 · run · 08:01:29
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 6.6% of quota
- probes: tab=8, scroll=0, viewH=536, contentH=460
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable
### Run 17 · run · 08:01:30
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.6% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: contentH=554, arcade=False, tab=7, p2Items=0, scroll=18, srvArcade=False
- not simulated: file.write, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable
### Run 18 · run · 08:01:31
`sfsim.py run cathedral.txt -s scen_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.8% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: gr=0.65, srvGr=0.65, tab=2, past=2, pal=7, fut=0
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, file.read, mesh.createFromTable
### Run 19 · run · 08:01:32
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 13.2% of quota
- probes: mid=1, vis=0, p2hud=false
- not simulated: material:setTextureURL (image drawn as placeholder), render.pushViewMatrix (3D camera), Mesh:destroy, mesh.trianglesLeftRender, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 20 · run · 08:01:33
`sfsim.py run cathedral.txt -s scen_kick.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.7% of quota
- CPU client:Player2: peak 17.2% of quota
- probes: p2hud=false, vis=0, tab=10
- not simulated: mesh.trianglesLeftRender, render.pushViewMatrix (3D camera), file.read, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 21 · run · 08:01:33
`sfsim.py run test_v87.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: srvPal=9, srvArc=False, pal=9, disk={"lifeMax":12,"quality":600,"farDist":12000,"impSharp":true,"sceneYaw":0,"noFog":true,"reflect":true,"floorTile":120,"batch":true,"floorLines":1,"stampBrush":true,"floorTileDist":6000,"cirrus":0,"archHaze":1,"dayStars":0,"gpuShadows":true,"galaxyYaw":35,"stars":1,"galaxyGlow":0.75,"shafts":0.8,"sharpStars":2500,"bodySize":4,"fresnel":true,"mistDensity":0.55,"hideProps":true,"hero":true,"water":false,"propCull":0,"mapSun":false,"haloGlow":1,"sunYaw":140,"godRays":1.2,"palette":9,"bay":470,"gloss":0.33,"sunPitch":52,"pier":110,"treeMode":false,"floor2":false,"rayLength":1,"floor2Depth":320,"silver":1,"arcade":false,"racks":true,"mist":true,"courtHalf":3,"roofTop":920,"floor2Mix":0.85,"treeHeight":900,"floor2See":0.5,"windYaw":30,"floor2Bright":1,"treeSpread":1.3,"floor2Copy":false,"paintedClouds":true,"floor2Tile":256,"coverage":0,"mistHeight":56,"size":1100,"errPx":4,"occlusion":true,"altitude":2800,"roof":true,"mistLayers":5,"altJitter":500,"doorF":0,"mistScale":1600,"fieldR":10000,"impostors":true,"mistSpeed":24,"towerFrac":0.22,"orbNoFog":true,"mistRise":0.3,"rowFrac":0.18,"bankFar":1.8,"hazeDist":30000,"haze":0.25,"motes":true,"heroSize":3100,"seed":11,"sunGlow":true,"mapBounds":true,"heroDist":18000,"orbRadius":2500,"bankCount":12,"bankAlt":0,"treeSeed":7,"floorDrop":80,"tree":true,"bankSize":1700,"orbFloor":true,"moonPhase":0.62,"floorPlates":18,"absorb":0.6,"bankNear":1.1,"doorSet":false,"pierCollide":true,"doorX":0,"doorY":0,"doorZ":0,"ownerHud":true,"windSpeed":14,"hideOwner":false,"batchHz":3,"shadowSoft":1,"cpuTarget":700,"floor2R":9000,"billow":0.6,"floor2Mat":"models/props_combine/portalball001_sheet","cloudDetail":1.25,"spring":600,"lifeMin":6,"detailPx":24,"starSize":1,"horizon":0.5}, arc=False, gloss=0.33
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable
### Run 22 · run · 08:01:34
`sfsim.py run test_v87.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: arc=True, srvPal=7, slots={"s2":{"when":"x","values":{"roof":false,"palette":7},"name":"Night, colonnade"},"s1":{"when":"14 Nov 08:01","values":{"arcade":false,"palette":9,"gloss":0.33},"name":"Frozen Citadel, open"}}, pal=7, roof=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, Mesh:destroy, material:setTextureURL (image drawn as placeholder)
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.7 over the same file; v8.6 is kept as v86_backup.txt. Not verified in game: how 1 to 3 pixel quads look in motion, since tiny quads can shimmer when the view turns. If they do, raise Sharp star size; if the sky looks too busy, lower Sharp stars or Galaxy photo brightness. In game, at Night: look up and compare; try size 1.5 and count 4000; check the floor reflection. If something is off, send a screenshot.

Terminal insight: when an engine caps texture resolution, put sharp detail in geometry, not in texels. Edges drawn as triangles are rasterized at screen resolution; a texture never gets sharper than its target.

**Product facts (written by sfsim):**
- `cathedral.txt` · 294824 bytes · sha256 9fcd408e1a6431d3
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 22 · last result: PASS
- closed: 2026-11-14 08:02
