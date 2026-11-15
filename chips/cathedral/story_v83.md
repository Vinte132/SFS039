# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 07:05
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Upgrade, Optmize and Improve

The same three verbs came back one day after v8.2, with "Improve" in place of "expand". The chip was 5,594 lines and passed ten scenarios. I had a blind spot from the last run: every sfsim run had the owner outside the pocket world, so the scene hooks had never run. Two sim facts caused it. The world-edge traces hit the simulated player, so the world box ended just before them. And `mesh.trianglesLeftRender` returned 0, so `O.pre` skipped the whole draw. With the player off the trace axes and a test copy that reports a full triangle budget, the scene ran: each pass cost 5 to 9 us per frame, and clouds were rebuilt from seeds about once per cloud per 45 s. The scene had little left to cut. The gap was elsewhere: a guest who came through the door had no way out. Nothing in the file ever called `enableHud(ply, false)`.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
The API index showed that `enableHud(ply, false)` may disconnect a player who is connected to this chip's HUD, and that the server has `Player:isHUDActive`. sfsim simulates HUD connect, chat and net, so the visitor flow could be proved; the real seat and the real fog could not. Goals, ranked: 1) guests type `!leave` (server `PlayerSay`), with a 12 s hint after arrival; 2) the owner sees visitors in the Door tab with a Send out button, fed by one small net message only when the list changes; 3) a client whose HUD disconnects removes its fog hook and resets its inside state. Budget: one server poll every 2 s, no new timers. First experiment: connect player 2's HUD, expect 1 visitor on the owner's client; then `!leave`, expect 0 and player 2's HUD off. If the list stays at 1, the server check is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1 was the first experiment and it passed: one visitor on the owner's client at 4 s, zero after player 2 sent "  !Leave ", and player 2's HUD off. The server sent `varc_vis` twice, 26 bytes in total. Run 2 was the Send out button and it failed, but the chip was not at fault: I had counted 13 tabs, there are 12, and my click opened Mist. With the click moved from x 1139 to x 1186, run 3 passed: Door tab, one row "Player2", one `varc_kick` of 14 bytes, HUD off. Runs 4 to 14 were the old set plus the two file scenarios on a rebuilt test copy: all pass. Run 15 was new. It runs prof_new.txt, the copy with a full triangle budget, with the owner inside the world, and it asserts that the six scene passes together stay under 200 us per frame. It passed with the owner client at 8.2% peak.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 07:05:04
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 16.3% of quota
- probes: mid=1, vis=0, p2hud=false
- not simulated: material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 2 · run · 07:05:06
`sfsim.py run cathedral.txt -s scen_kick.json`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.UI.tab == 10`
- expect fail: `assert failed: #CL.VISITORS == 0`
- expect fail: `assert failed: players[2].hud == false`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:Player2: peak 19.6% of quota
- probes: vis=1, p2hud=true, tab=9
- not simulated: mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.trianglesLeftRender, material:setTextureURL (image drawn as placeholder)
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 3 · run · 07:05:19
`sfsim.py run cathedral.txt -s scen_kick.json`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:Player2: peak 18.5% of quota
- probes: p2hud=false, vis=0, tab=10
- not simulated: material:setTextureURL (image drawn as placeholder), file.read, render.pushViewMatrix (3D camera), 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.trianglesLeftRender
- frames: /tmp/sfsim/cathedral.txt/sheet.png
### Run 4 · run · 07:05:40
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: halo=True, shafts=False, ready=True, items=6, tris=7124, sm=True
- not simulated: render.pushViewMatrix (3D camera), mesh.createFromTable, material:setTextureURL (image drawn as placeholder), file.read, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 5 · run · 07:05:41
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: halo=False, ready=True, sm=False, items=0, floor=5088, tris=896
- not simulated: Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), file.read
### Run 6 · run · 07:05:41
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=3332, halo=False, sm=True, items=6
- not simulated: material:setTextureURL (image drawn as placeholder), mesh.createFromTable, mesh.trianglesLeftRender, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.pushViewMatrix (3D camera)
### Run 7 · run · 07:05:42
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.6% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy
### Run 8 · run · 07:05:42
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7.7% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=896, items=0, sm=False
- not simulated: mesh.createFromTable, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 9 · run · 07:05:43
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 5.7% of quota
- probes: tab=8, scroll=0, viewH=536, contentH=424
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, mesh.createFromTable, file.read, material:setTextureURL (image drawn as placeholder)
### Run 10 · run · 07:05:44
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.6% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: srvArcade=False, tab=7, p2Items=0, scroll=18, arcade=False, contentH=554
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), Mesh:destroy, file.write, mesh.createFromTable, file.read
### Run 11 · run · 07:05:45
`sfsim.py run cathedral.txt -s scen_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.2% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: fut=0, tab=2, srvGr=0.65, gr=0.65, past=2, pal=7
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, file.read, material:setTextureURL (image drawn as placeholder), file.write, Mesh:destroy, mesh.createFromTable
### Run 12 · run · 07:05:46
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 15.5% of quota
- probes: mid=1, vis=0, p2hud=false
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, render.pushViewMatrix (3D camera), Mesh:destroy, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 13 · run · 07:05:46
`sfsim.py run test_v83.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 7% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: gloss=0.33, pal=9, disk={"cloudDetail":1.25,"detailPx":24,"quality":600,"farDist":12000,"impSharp":true,"occlusion":true,"fieldR":10000,"noFog":true,"treeMode":false,"towerFrac":0.22,"impostors":true,"gloss":0.33,"floorLines":1,"hideProps":true,"stampBrush":true,"heroDist":18000,"propCull":0,"archHaze":1,"heroSize":3100,"batchHz":3,"shadowSoft":1,"bankCount":12,"sunGlow":true,"godRays":1.2,"shafts":0.8,"rayLength":1,"fresnel":true,"bodySize":4,"bankNear":1.1,"racks":true,"haloGlow":1,"roof":true,"bay":470,"horizon":0.5,"pier":110,"windYaw":30,"cirrus":0,"spring":600,"motes":true,"roofTop":920,"mapSun":false,"lifeMin":6,"sunYaw":140,"treeHeight":900,"sunPitch":52,"water":false,"treeSpread":1.3,"rowFrac":0.18,"absorb":0.6,"treeSeed":7,"paintedClouds":true,"sceneYaw":0,"stars":1,"arcade":false,"mistHeight":56,"reflect":true,"bankSize":1700,"floorTile":120,"mistDensity":0.55,"mistSpeed":24,"mistLayers":5,"pierCollide":true,"lifeMax":12,"mistScale":1600,"hero":true,"silver":1,"coverage":0,"moonPhase":0.62,"floorPlates":18,"mistRise":0.3,"batch":true,"altitude":2800,"seed":11,"size":1100,"mist":true,"dayStars":0,"palette":9,"haze":0.25,"mapBounds":true,"bankAlt":0,"orbRadius":2500,"bankFar":1.8,"windSpeed":14,"billow":0.6,"floorDrop":80,"hazeDist":30000,"altJitter":500,"orbFloor":true,"tree":true,"doorSet":false,"errPx":4,"doorX":0,"doorY":0,"doorZ":0,"doorF":0,"orbNoFog":true,"gpuShadows":true,"ownerHud":true,"courtHalf":3,"floorTileDist":6000,"cpuTarget":700}, arc=False, srvArc=False, srvPal=9
- not simulated: Mesh:destroy, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable
### Run 14 · run · 07:05:47
`sfsim.py run test_v83.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: roof=False, slots={"s1":{"name":"Frozen Citadel, open","when":"14 Nov 07:05","values":{"palette":9,"gloss":0.33,"arcade":false}},"s2":{"name":"Night, colonnade","when":"x","values":{"palette":7,"roof":false}}}, arc=True, pal=7, srvPal=7
- not simulated: material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, mesh.createFromTable, Mesh:destroy
### Run 15 · run · 07:05:48
`sfsim.py run prof_new.txt -s scen_inside.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.2% of quota
- probes: build=5.52736, clouds=15, draw=3.76657, imps=15, capture=0.0403516, jobs=4.45313
- not simulated: render.setStencilZFailOperation, render.setStencilWriteMask, file.read, render.setStencilTestMask, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.3 over the same file; v8.2 is kept as v82_backup.txt and v8.1 as orig.txt. Thirteen scenarios pass. Not verified: the real seat, the real map fog coming back after a disconnect, and the hint text, because sfsim has no door seat. In game, check: a guest types !leave and sees the map again; the Door tab lists the guest and Send out works; fog is normal for the guest after they leave; the guest can come back in through the door. If something fails, I need the exact error text, file, line and what was pressed.

Terminal insight: a clean report can mean the code never ran. Before trusting a pass on a gated hook, probe one value that only changes when the gate opens.

**Product facts (written by sfsim):**
- `cathedral.txt` · 274834 bytes · sha256 37ac5e07cbf58428
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 15 · last result: PASS
- closed: 2026-11-14 07:06
