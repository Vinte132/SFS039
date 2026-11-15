# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 07:23
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** I would like to put this on maps skybox but I don't want other players to see the place or my player walking around like a giant

The user wanted the v8.3 chip inside the map's 3D skybox room, with two conditions: other players must not see the place, and must not see the user's player as a giant. The first condition was already true. Every draw hook in the file returns unless `render.isHUDActive()` is true, and the draw hooks also return in the skybox pass. The second condition was not covered at all. A player who stands in a skybox room is drawn 16 times larger in the sky of every client on the map, and nothing in the chip changed how the owner is drawn. A server-side `setNoDraw` was no answer: the StarfallEx source showed that it needs the server convar `sf_permissions_entity_owneraccess`, which is 0 by default, and it stops the entity networking.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
The source gave the legal path. On a client, the entity permission check passes when the entity is the chip owner's player, and the viewer's client permission for RenderProperty is "Anyone" by default. So the chip's client code on each machine can stop drawing the owner there. It cannot do this for a visitor: that check fails, and I would not work around it. Goals, ranked: 1) a `hideOwner` toggle; clients that are not inside hide the owner and the owner's weapon while the owner is in the world's box, on a 0.5 s timer; 2) visitors inside still see the owner; 3) the door seat is invisible while it carries a visitor in. sfsim cannot show a sky camera, so I could prove only the NoDraw state. First experiment: owner inside, player 2 without HUD: NoDraw must be true. Then player 2 connects inside: NoDraw must go false.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1 was the first experiment and it passed. The owner's NoDraw state, sampled every 0.5 s, went 0, 0, 1, 1, 1, 1, 1 while player 2 had no HUD, then 0 from the sample after player 2 connected inside at 3 s. Run 2 was the control with the toggle off: NoDraw stayed 0 for the whole run. Runs 3 to 15 were the regression set of thirteen older scenarios, with the file scenarios on a rebuilt test copy and the inside scenario on the full-triangle copy. All passed. The door seat change has no scenario: sfsim has no seat to sit in.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 07:23:27
`sfsim.py run cathedral.txt -s scen_skybox.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:Guest: peak 17.2% of quota
- probes: end=false, series=0,0,1,1,1,1,1,0,0,0,0,0,0,0
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.trianglesLeftRender, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, file.read
### Run 2 · run · 07:23:27
`sfsim.py run cathedral.txt -s scen_skybox_off.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: series=0,0,0,0,0,0,0,0,0,0,0,0,0,0, end=false
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender, mesh.createFromTable, file.read, Mesh:destroy
### Run 3 · run · 07:23:28
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: halo=True, sm=True, items=6, ready=True, tris=7124, shafts=False
- not simulated: mesh.trianglesLeftRender, render.pushViewMatrix (3D camera), file.read, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), Mesh:destroy
### Run 4 · run · 07:23:28
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.9% of quota
- CPU client:Player2: peak 0.4% of quota
- probes: sm=False, items=0, tris=896, floor=5088, halo=False, ready=True
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 5 · run · 07:23:29
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=3332, halo=False, items=6, sm=True
- not simulated: material:setTextureURL (image drawn as placeholder), render.pushViewMatrix (3D camera), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read
### Run 6 · run · 07:23:30
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.4% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), file.read, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 7 · run · 07:23:30
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=0, tris=896, sm=False
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read
### Run 8 · run · 07:23:31
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 5.3% of quota
- probes: scroll=0, tab=8, contentH=424, viewH=536
- not simulated: Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 9 · run · 07:23:32
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.8% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: scroll=18, contentH=554, arcade=False, srvArcade=False, tab=7, p2Items=0
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read, Mesh:destroy, material:setTextureURL (image drawn as placeholder)
### Run 10 · run · 07:23:33
`sfsim.py run cathedral.txt -s scen_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.1% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: gr=0.65, srvGr=0.65, tab=2, past=2, pal=7, fut=0
- not simulated: mesh.createFromTable, Mesh:destroy, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 11 · run · 07:23:33
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 10.8% of quota
- probes: vis=0, p2hud=false, mid=1
- not simulated: material:setTextureURL (image drawn as placeholder), file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, render.pushViewMatrix (3D camera)
### Run 12 · run · 07:23:34
`sfsim.py run cathedral.txt -s scen_kick.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9% of quota
- CPU client:Player2: peak 18.3% of quota
- probes: p2hud=false, vis=0, tab=10
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, material:setTextureURL (image drawn as placeholder), Mesh:destroy
### Run 13 · run · 07:23:35
`sfsim.py run test_v84.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.2% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: srvArc=False, gloss=0.33, disk={"arcade":false,"gloss":0.33,"mist":true,"godRays":1.2,"reflect":true,"rayLength":1,"floorLines":1,"bodySize":4,"floorTileDist":6000,"moonPhase":0.62,"courtHalf":3,"gpuShadows":true,"seed":11,"shadowSoft":1,"horizon":0.5,"treeSpread":1.3,"cirrus":0,"treeSeed":7,"fresnel":true,"mapSun":false,"roof":true,"sunYaw":140,"stampBrush":true,"hero":true,"errPx":4,"mistDensity":0.55,"sunPitch":52,"mistLayers":5,"batchHz":3,"bay":470,"mistScale":1600,"pier":110,"mistSpeed":24,"spring":600,"mistRise":0.3,"haze":0.25,"roofTop":920,"hazeDist":30000,"mapBounds":true,"paintedClouds":true,"orbRadius":2500,"coverage":0,"stars":1,"floorDrop":80,"altitude":2800,"orbFloor":true,"altJitter":500,"palette":9,"tree":true,"fieldR":10000,"pierCollide":true,"towerFrac":0.22,"ownerHud":true,"rowFrac":0.18,"cpuTarget":700,"size":1100,"heroDist":18000,"doorF":0,"cloudDetail":1.25,"heroSize":3100,"detailPx":24,"bankCount":12,"quality":600,"bankSize":1700,"farDist":12000,"doorZ":0,"bankAlt":0,"impSharp":true,"treeHeight":900,"occlusion":true,"bankNear":1.1,"hideOwner":false,"racks":true,"bankFar":1.8,"haloGlow":1,"impostors":true,"shafts":0.8,"windSpeed":14,"orbNoFog":true,"motes":true,"sunGlow":true,"windYaw":30,"silver":1,"absorb":0.6,"billow":0.6,"mistHeight":56,"archHaze":1,"treeMode":false,"lifeMin":6,"floorTile":120,"dayStars":0,"water":false,"lifeMax":12,"hideProps":true,"batch":true,"floorPlates":18,"propCull":0,"doorSet":false,"doorX":0,"doorY":0,"noFog":true,"sceneYaw":0}, arc=False, srvPal=9, pal=9
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, Mesh:destroy
### Run 14 · run · 07:23:36
`sfsim.py run test_v84.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: srvPal=7, slots={"s1":{"when":"14 Nov 07:23","name":"Frozen Citadel, open","values":{"arcade":false,"palette":9,"gloss":0.33}},"s2":{"when":"x","name":"Night, colonnade","values":{"palette":7,"roof":false}}}, pal=7, arc=True, roof=False
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
### Run 15 · run · 07:23:36
`sfsim.py run prof_new.txt -s scen_inside.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- probes: think=5.72139, build=5.97128, sky=4.42681, arcade=6.11519, mirror=7.27111, jobs=5.23661
- not simulated: render.setStencilPassOperation, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.setStencilCompareFunction, Mesh:destroy
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.4 over the same file; v8.3 is kept as v83_backup.txt. Fifteen scenarios pass. Not verified: the real sky camera, the weapon model, the seat. The limit is firm: a chip may hide its owner only, so a visitor inside a skybox room is still a giant to players outside. In game, with a second player on the map: turn on Skybox mode in the Door tab, stand in the skybox room, and ask if they see you in the sky; switch weapons and ask again; let them enter and confirm they see you inside. A viewer who set the Starfall client permission RenderProperty to a stricter level will still see the owner.

Terminal insight: when the server realm refuses an action on a player, read the client-side permission check before giving up. The same call can be legal per viewer, and per viewer is what a visual effect needs.

**Product facts (written by sfsim):**
- `cathedral.txt` · 278390 bytes · sha256 6924135655250fe2
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 15 · last result: PASS
- closed: 2026-11-14 07:23
