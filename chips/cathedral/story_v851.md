# The Cathedral Run

> Writer's sim for: `cathedral.txt` · started 2026-11-14 07:38
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Hook 'playerchat' errored with: SF:data_cathedral_-_arcade_under_v8_(scene_builder).txt:5462: Regex is too complex! 4 ext search length too long (70 max) ... Vericry: !floor2

The user pasted an in-game error and nothing else. The owner typed `!floor2` and the `playerchat` hook died at line 5462 with "Regex is too complex! 4 ext search length too long (70 max)". Line 5462 was mine, from v8.5: `string.match(text, "^%s*!floor2%s*(.-)%s*$")`. All sixteen sfsim scenarios had passed, including one that typed `!floor2 <path>`. So the sim and the game disagreed about the same call, and the game was right.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I read `checkregex` in StarfallEx's sflib.lua. It strips escapes, sets and captures, counts the `+ - *` extenders, and throws when the data length times the pattern size passes a limit: 15,000 for one extender, 70 for four. My pattern had four extenders and a size of 13, so any chat line over 5 characters threw, not just `!floor2`. sfsim had no such check. Goals: 1) teach sfsim the rule, and prove it by reproducing the user's exact error on the old line; 2) rewrite the parser with plain `string.sub` cuts and `string.trim`, whose default `%s*` pattern allows 15,000 characters; 3) scan every literal pattern in the chip with the same formula. First experiment: the old chip under the patched sfsim must fail at line 5462 with the user's message.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1 was the first experiment: v8.5 under the patched sfsim. It failed exactly as in game: `playerchat`, line 5462, "Regex is too complex! 4 ext search length too long (70 max)", already on the first chat line ("hello everyone, how are you today"), not on `!floor2`. On the way there, my first sfsim patch broke sfsim's selftest. The string metatable is shared with sfsim's own engine, and its directive parser hit the new limit. I kept method calls on the raw functions and guarded only the chip's `string.*` library. Run 2 was the fixed chip with five chat lines: plain chat, `!floor2`, `!floor2x nope`, a padded `materials/...vmt` path, and `!floor2 off`. It passed. The on/off trace went 0, then 1 at 1 s, then 0 at 2.5 s, and the path reached the server stripped. My pattern scanner found no other literal pattern with an extender in the chip. Runs 3 to 19 were the full regression set: all pass.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 07:38:19
`sfsim.py run v85_backup.txt -s scen_chat.json --no-frames`
- RESULT **FAIL** · errors 1 · warnings 0 · expect FAIL
- error: `v85_backup.txt:5462: Regex is too complex! 4 ext search length too long (70 max)`
- expect fail: `errors 1 > max_errors 0`
- expect fail: `no print containing 'lower floor on: models/props_combine/stasisshield_sheet'`
- expect fail: `assert failed: CL.CFG.floor2Mat == 'models/props_combine/stasisshield_sheet'`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 0.5% of quota
- probes: series=-1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, on=false, mat=models/props_combine/portalball001_sheet
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 2 · run · 07:38:19
`sfsim.py run cathedral.txt -s scen_chat.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 5.1% of quota
- probes: on=false, series=-1,0,0,0,1,1,1,1,1,1,0,0,0,0,0,0, mat=models/props_combine/stasisshield_sheet
- not simulated: material:setTextureURL (image drawn as placeholder), mesh.createFromTable, file.write, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 3 · run · 07:38:20
`sfsim.py run prof_new.txt -s scen_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.8% of quota
- probes: fa=2, on=true, srvMat=models/props_combine/stasisshield_sheet, mat=models/props_combine/stasisshield_sheet, f2tris=1
- not simulated: file.write, material:setTextureURL (image drawn as placeholder), render.setStencilCompareFunction, render.setStencilFailOperation, render.setStencilPassOperation, render.setStencilReferenceValue
### Run 4 · run · 07:38:21
`sfsim.py run prof_new.txt -s scen_inside.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.9% of quota
- probes: build=5.97493, sky=4.42319, think=6.18579, mirror=9.69175, mist=4.41543, fx=4.27863
- not simulated: render.setStencilCompareFunction, Mesh:draw, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 5 · run · 07:38:22
`sfsim.py run cathedral.txt -s scen_menu_floor2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.5% of quota
- probes: scroll=190, contentH=726, tab=8, viewH=536
- not simulated: 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, file.read, Mesh:destroy, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 6 · run · 07:38:23
`sfsim.py run cathedral.txt -s scen_skybox.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.6% of quota
- CPU client:Guest: peak 16.2% of quota
- probes: series=0,0,1,1,1,1,1,0,0,0,0,0,0,0, end=false
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), file.read, Mesh:destroy, mesh.trianglesLeftRender, mesh.createFromTable
### Run 7 · run · 07:38:23
`sfsim.py run cathedral.txt -s scen_skybox_off.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.8% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: end=false, series=0,0,0,0,0,0,0,0,0,0,0,0,0,0
- not simulated: Mesh:destroy, mesh.trianglesLeftRender, mesh.createFromTable, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 8 · run · 07:38:24
`sfsim.py run cathedral.txt -s scen_default.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.5% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=6, tris=7124, halo=True, shafts=False, ready=True, sm=True
- not simulated: mesh.trianglesLeftRender, Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 9 · run · 07:38:24
`sfsim.py run cathedral.txt -s scen_noarcade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.3% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: halo=False, ready=True, floor=5088, items=0, sm=False, tris=896
- not simulated: mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, file.read, Mesh:destroy, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 10 · run · 07:38:25
`sfsim.py run cathedral.txt -s scen_colonnade.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.4% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: items=6, halo=False, sm=True, tris=3332
- not simulated: 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), mesh.trianglesLeftRender, mesh.createFromTable, Mesh:destroy, render.pushViewMatrix (3D camera)
### Run 11 · run · 07:38:26
`sfsim.py run cathedral.txt -s scen_tree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8% of quota
- CPU client:Player2: peak 0.1% of quota
- probes: tris=2912, items=1, sm=False
- not simulated: Mesh:destroy, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), file.read, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 12 · run · 07:38:26
`sfsim.py run cathedral.txt -s scen_notree.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 7.8% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: sm=False, items=0, tris=896
- not simulated: Mesh:destroy, material:setTextureURL (image drawn as placeholder), file.read, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 13 · run · 07:38:27
`sfsim.py run cathedral.txt -s scen_menu.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 4.6% of quota
- probes: tab=8, contentH=460, viewH=536, scroll=0
- not simulated: material:setTextureURL (image drawn as placeholder), Mesh:destroy, file.read, mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 14 · run · 07:38:28
`sfsim.py run cathedral.txt -s scen_menu2.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 9.5% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: srvArcade=False, tab=7, p2Items=0, arcade=False, contentH=554, scroll=18
- not simulated: Mesh:destroy, file.write, material:setTextureURL (image drawn as placeholder), mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, file.read
### Run 15 · run · 07:38:29
`sfsim.py run cathedral.txt -s scen_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 9.4% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: pal=7, srvGr=0.65, past=2, gr=0.65, fut=0, tab=2
- not simulated: file.read, file.write, Mesh:destroy, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized
### Run 16 · run · 07:38:30
`sfsim.py run cathedral.txt -s scen_leave.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 12.3% of quota
- probes: p2hud=false, vis=0, mid=1
- not simulated: mesh.createFromTable, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, material:setTextureURL (image drawn as placeholder), render.pushViewMatrix (3D camera)
### Run 17 · run · 07:38:31
`sfsim.py run cathedral.txt -s scen_kick.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.7% of quota
- CPU client:Player2: peak 15.4% of quota
- probes: p2hud=false, vis=0, tab=10
- not simulated: mesh.createFromTable, Mesh:destroy, material:setTextureURL (image drawn as placeholder), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, mesh.trianglesLeftRender, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized
### Run 18 · run · 07:38:31
`sfsim.py run test_v851.txt -s scen_persist.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.1% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: srvPal=9, gloss=0.33, srvArc=False, pal=9, disk={"pierCollide":true,"size":1100,"orbNoFog":true,"floor2Mat":"models/props_combine/portalball001_sheet","hideOwner":false,"windYaw":30,"cpuTarget":700,"mist":true,"billow":0.6,"cloudDetail":1.25,"treeMode":false,"lifeMin":6,"detailPx":24,"floor2R":9000,"water":false,"lifeMax":12,"hideProps":true,"propCull":0,"gloss":0.33,"impSharp":true,"occlusion":true,"sunGlow":true,"godRays":1.2,"floorLines":1,"rayLength":1,"floorTileDist":6000,"archHaze":1,"bodySize":4,"gpuShadows":true,"shadowSoft":1,"moonPhase":0.62,"shafts":0.8,"motes":true,"horizon":0.5,"fresnel":true,"seed":11,"cirrus":0,"roof":true,"dayStars":0,"tree":true,"racks":true,"mapSun":false,"haloGlow":1,"sunYaw":140,"sceneYaw":0,"hero":true,"bay":470,"ownerHud":true,"sunPitch":52,"pier":110,"treeSeed":7,"mistLayers":5,"absorb":0.6,"noFog":true,"bankSize":1700,"roofTop":920,"farDist":12000,"altitude":2800,"courtHalf":3,"haze":0.25,"orbRadius":2500,"treeHeight":900,"quality":600,"mapBounds":true,"floorTile":120,"treeSpread":1.3,"floor2":false,"hazeDist":30000,"paintedClouds":true,"arcade":false,"coverage":0,"bankFar":1.8,"floor2Tile":256,"mistHeight":56,"palette":9,"floor2Mix":0.85,"silver":1,"mistDensity":0.55,"altJitter":500,"floor2Bright":1,"windSpeed":14,"floor2Copy":false,"impostors":true,"mistRise":0.3,"batch":true,"mistSpeed":24,"stampBrush":true,"rowFrac":0.18,"errPx":4,"stars":1,"towerFrac":0.22,"heroDist":18000,"batchHz":3,"mistScale":1600,"fieldR":10000,"heroSize":3100,"floor2See":0.5,"doorSet":false,"bankCount":12,"doorX":0,"doorY":0,"doorZ":0,"doorF":0,"floorDrop":80,"floor2Depth":320,"bankAlt":0,"orbFloor":true,"spring":600,"floorPlates":18,"bankNear":1.1,"reflect":true}, arc=False
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, material:setTextureURL (image drawn as placeholder), mesh.createFromTable
### Run 19 · run · 07:38:32
`sfsim.py run test_v851.txt -s scen_slots.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 8.6% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: slots={"s1":{"name":"Frozen Citadel, open","when":"14 Nov 07:38","values":{"arcade":false,"gloss":0.33,"palette":9}},"s2":{"name":"Night, colonnade","when":"x","values":{"palette":7,"roof":false}}}, roof=False, pal=7, srvPal=7, arc=True
- not simulated: 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (postdrawopaquerenderables): code runs and is checked, output not rasterized, 3D render hooks (predrawtranslucentrenderables): code runs and is checked, output not rasterized, Mesh:destroy, material:setTextureURL (image drawn as placeholder), mesh.createFromTable
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered v8.5.1 over the same file; v8.5 is kept as v85_backup.txt. The chat parser now uses no Lua pattern at all. sfsim now applies StarfallEx's pattern limit to `string.find`, `match`, `gmatch`, `gsub` and `explode`, but not to method calls such as `s:match()`. In game: type a normal chat line, then `!floor2`, then `!floor2 off`, and check that no hook error prints. If one does, I need the exact text and line.

Terminal insight: a pass in a simulator only covers the rules it encodes. When the game rejects what the sim accepted, encode the game's rule in the sim first and reproduce the user's exact message, then fix the chip.

**Product facts (written by sfsim):**
- `cathedral.txt` · 286862 bytes · sha256 9d7890e8f2f2c32d
- install path: `/home/vericry/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/data_cathedral_-_arcade_under_v8_(scene_builder).txt`
- runs logged: 19 · last result: PASS
- closed: 2026-11-14 07:38
