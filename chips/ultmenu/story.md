# The Ult Menu01 Run

> Writer's sim for: `Ult_menu01.txt` · started 2026-11-13 17:48
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Upgrade ultimate_menu and save it sepreat name Ult_menu01

The user sent `ultimate_menu.txt`, a 3,984-line owner-only utility hub that includes `libs/optimizer.txt`, and asked for an upgrade saved as `Ult_menu01`. The original passed a sim run with 0 errors. A tour through all 11 tabs found clipped labels in Settings, and gamemode and NPC faults that came from sfsim stubs. The user's last request in this session was about settings that reset on every spawn. In this chip, `save()` ran only on menu close and on a clean removal, so a crash or a disconnect lost any change made with the menu open.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
sfsim stubs `file.*`, `isNPC` and the gamemode name, so I tested persistence with an in-memory `file` table, as I did for the cathedral. Goals, ranked: 1) autosave every 3 s, writing only when settings or waypoints change; 2) four settings profiles and a Defaults button in the Settings tab; 3) shorter labels; 4) a type guard on the gamemode value. Lua limits matter here: the client function is near the upvalue limit, so all new state goes into the existing `X` table. First experiment: the 11-tab tour on the new file. Any error or clipped label proves the layout wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
Run 1 toured the 11 tabs on the new file with 0 errors. The Settings shot showed the profile Save buttons clipped to "S...", so I widened them. Then the Load buttons clipped, so they now show only the slot number. My first profile test failed on a toast assert because the capture came 5 s after the toast, when it had faded. A track of `S.radar` showed the real sequence: off, on, off, then on after Load. My first autosave test was a wrong experiment. The original passed it too, because sfsim fires `Removed` at the end of the run, and the original saves there. Sampling the file during the run separated them. Ult_menu01 wrote the change 3.5 s after the click with the menu still open. The original wrote nothing.
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 17:48:03
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.4% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: physenv.getGravity, Player:getDeaths, Player:getFrags, Player:isAlive, team.getColor, Player:getMaxArmor
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 2 · run · 17:48:49
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: drawn('Profile 1 loaded')`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 2.3% of quota
- probes: file={"maps":{"gm_construct":{}},"s":{"mapOrtho":true,"espDist":5000,"glassAlpha":185,"espNPCs":false,"chipTags":false,"infoStrip":true,"crosshair":false,"radarRange":2000,"wpMarkers":true,"measureLine":true,"quickPanel":true,"compass":false,"joinToasts":true,"autoRoof":true,"stripPos":"top","espPlayers":true,"radar":true},"profiles":{"p1":{"mapOrtho":true,"espDist":5000,"espPlayers":true,"espNPCs":false,"chipTags":false,"infoStrip":true,"crosshair":false,"radarRange":2000,"wpMarkers":true,"measureLine":true,"quickPanel":true,"compass":false,"joinToasts":true,"autoRoof":true,"stripPos":"top","radar":true,"glassAlpha":185}}}, open=True, radar=True
- not simulated: Player:getFrags, team.getName, Player:getMaxArmor, physenv.getGravity, Player:isAlive, game.getWindSpeed
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 3 · run · 17:49:01
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.S.radar == true`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 2.1% of quota
- probes: file={"profiles":{"p1":{"stripPos":"top","espDist":5000,"mapOrtho":true,"espPlayers":true,"espNPCs":false,"chipTags":false,"infoStrip":true,"crosshair":false,"wpMarkers":true,"glassAlpha":185,"quickPanel":true,"compass":false,"measureLine":true,"joinToasts":true,"radarRange":2000,"radar":true,"autoRoof":true}},"maps":{"gm_construct":{}},"s":{"stripPos":"top","espDist":5000,"mapOrtho":true,"espPlayers":true,"espNPCs":false,"chipTags":false,"infoStrip":true,"crosshair":false,"wpMarkers":true,"glassAlpha":185,"quickPanel":true,"compass":false,"radarRange":2000,"radar":true,"autoRoof":true,"joinToasts":true,"measureLine":true}}, open=True
- not simulated: Player:isAlive, game.getWindSpeed, Player:getDeaths, physenv.getGravity, Player:getFrags, team.getName
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 4 · run · 17:49:24
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 2.2% of quota
- probes: open=True, file={"s":{"espPlayers":true,"espNPCs":false,"chipTags":false,"infoStrip":true,"glassAlpha":185,"wpMarkers":true,"measureLine":true,"quickPanel":true,"compass":false,"joinToasts":true,"autoRoof":true,"stripPos":"top","mapOrtho":true,"radarRange":2000,"crosshair":false,"espDist":5000,"radar":true},"profiles":{"p1":{"espDist":5000,"espNPCs":false,"chipTags":false,"infoStrip":true,"glassAlpha":185,"wpMarkers":true,"measureLine":true,"quickPanel":true,"compass":false,"joinToasts":true,"autoRoof":true,"stripPos":"top","mapOrtho":true,"espPlayers":true,"radarRange":2000,"crosshair":false,"radar":true}},"maps":{"gm_construct":{}}}, radar=True
- not simulated: Player:getDeaths, game.getWindSpeed, Player:isAlive, physenv.getGravity, Player:getMaxArmor, team.getName
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 5 · run · 17:49:36
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.3% of quota
- probes: open=True
- not simulated: Player:getFrags, team.getName, Player:getMaxArmor, Player:isAlive, Player:getDeaths, physenv.getGravity
### Run 6 · run · 17:50:11
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 1 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.6% of quota
- probes: saved=[False, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
- not simulated: team.getName, Player:getMaxArmor, Player:getDeaths, Player:getFrags, Player:isAlive, game.getWindSpeed
### Run 7 · run · 17:50:32
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.6% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: game.getWindSpeed, team.getName, Player:isAlive, file.read, physenv.getGravity, Player:getDeaths
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 8 · run · 17:50:32
`sfsim.py run Ult_menu01.txt --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: file.write, game.getWindSpeed, Player:isAlive, file.read, Player:getDeaths, Player:getFrags
### Run 9 · run · 18:24:43
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `assert error: maxv(track.mapHT) > 4000 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:394: attempt to compare number with boolean`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.6% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: game.getWindSpeed, Player:getFrags, team.getName, file.write, Player:isAlive, physenv.getGravity
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 10 · run · 18:24:57
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: maxv(track.top) == 1`
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.7% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: Player:getDeaths, physenv.getGravity, Player:getFrags, team.getName, game.getWindSpeed, file.read
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 11 · run · 18:25:17
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.9% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: Player:getMaxArmor, game.getWindSpeed, file.write, Player:isAlive, physenv.getGravity, Player:getFrags
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 12 · run · 18:25:44
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.3% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: physenv.getGravity, Player:getMaxArmor, game.getWindSpeed, Player:getDeaths, file.read, Player:getFrags
### Run 13 · run · 18:25:44
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.4% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: file.read, Player:getFrags, team.getColor, team.getName, game.getWindSpeed, Player:getMaxArmor
### Run 14 · run · 18:25:44
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.S.radar == true`
- expect fail: `assert failed: drawn('Profile 1 loaded')`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.6% of quota
- probes: open=True, file={"profiles":{"p1":{"stripPos":"top","radar":true,"mapOrtho":true,"mapFree":true,"mapTop":false,"espPlayers":true,"espNPCs":false,"chipTags":false,"infoStrip":true,"crosshair":false,"wpMarkers":true,"measureLine":true,"quickPanel":true,"compass":false,"espDist":5000,"autoRoof":true,"glassAlpha":185,"joinToasts":true,"radarRange":2000}},"s":{"stripPos":"top","radar":true,"mapOrtho":true,"mapFree":true,"mapTop":false,"espPlayers":true,"espNPCs":false,"chipTags":false,"infoStrip":true,"crosshair":false,"wpMarkers":true,"measureLine":true,"quickPanel":true,"compass":false,"espDist":5000,"autoRoof":true,"glassAlpha":185,"radarRange":2000,"joinToasts":true},"maps":{"gm_construct":{}}}
- not simulated: game.getWindSpeed, Player:getMaxArmor, team.getName, Player:isAlive, Player:getDeaths, physenv.getGravity
### Run 15 · run · 18:25:45
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 1 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.6% of quota
- probes: saved=[False, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
- not simulated: Player:getFrags, team.getName, Player:getDeaths, Player:getMaxArmor, physenv.getGravity, Player:isAlive
### Run 16 · run · 18:25:45
`sfsim.py run Ult_menu01.txt --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: file.read, team.getName, Player:getDeaths, Player:getFrags, Player:isAlive, physenv.getGravity
### Run 17 · run · 18:25:54
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.6% of quota
- probes: file={"profiles":{"p1":{"glassAlpha":185,"measureLine":true,"quickPanel":true,"compass":false,"radar":true,"joinToasts":true,"autoRoof":true,"stripPos":"top","mapFree":true,"espPlayers":true,"espNPCs":false,"chipTags":false,"mapTop":false,"infoStrip":true,"mapOrtho":true,"espDist":5000,"crosshair":false,"radarRange":2000,"wpMarkers":true}},"maps":{"gm_construct":{}},"s":{"glassAlpha":185,"measureLine":true,"quickPanel":true,"compass":false,"radar":true,"joinToasts":true,"autoRoof":true,"stripPos":"top","radarRange":2000,"espPlayers":true,"espNPCs":false,"chipTags":false,"mapTop":false,"infoStrip":true,"mapFree":true,"espDist":5000,"crosshair":false,"mapOrtho":true,"wpMarkers":true}}, radar=True, open=True
- not simulated: Player:isAlive, physenv.getGravity, game.getWindSpeed, team.getName, Player:getDeaths, Player:getMaxArmor
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 18 · run · 19:01:58
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.3% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: team.getName, Player:getFrags, physenv.getGravity, team.getColor, file.write, file.read
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 19 · run · 19:02:33
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getFrags, file.read, Player:isAlive, team.getName, team.getColor, Player:getMaxArmor
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 20 · run · 19:03:12
`sfsim.py run test_az.txt -s scen_az.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: #holos >= 40`
- expect fail: `assert failed: CL.X.az.kills >= 2`
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 1.3% of quota
- CPU client:Player2: peak 0% of quota
- probes: kills=0, stations=1, holos=8
- not simulated: prop.createSent (spawned as a generic entity; SENT behaviour not simulated), file.write, Player:isAlive, Entity:emitSound (audio), Entity:setTrails, Player:getMaxArmor
- frames: /tmp/sfsim/test_az.txt/sheet.png
### Run 21 · run · 19:04:38
`sfsim.py run test_az.txt -s scen_az.json --story story.md`
- RESULT **FAIL** · errors 1 · warnings 0 · expect FAIL
- error: `scenario:1: attempt to index local 'e' (a nil value)`
- expect fail: `errors 1 > max_errors 0`
- expect fail: `assert failed: #holos >= 40`
- CPU server: peak 0.9% of quota
- CPU client:Owner: peak 1.4% of quota
- CPU client:Player2: peak 0% of quota
- probes: stations=1, kills=2, holos=36
- not simulated: Entity:emitSound (audio), game.getWindSpeed, team.getName, file.write, Player:getDeaths, Entity:applyDamage
- frames: /tmp/sfsim/test_az.txt/sheet.png
### Run 22 · run · 19:04:50
`sfsim.py run test_az.txt -s scen_az.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1% of quota
- CPU client:Owner: peak 1.6% of quota
- CPU client:Player2: peak 0% of quota
- probes: kills=3, holos=10, stations=1
- not simulated: Player:getDeaths, Player:getFrags, game.getWindSpeed, Entity:setUnbreakable (value stored only), effect.canCreate, file.read
- frames: /tmp/sfsim/test_az.txt/sheet.png
### Run 23 · run · 19:05:14
`sfsim.py run Ult_menu01.txt -s scen_station.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 0.9% of quota
- probes: holos=8
- not simulated: Player:isAlive, file.read, Player:getDeaths, Entity:removeTrails, Entity:setUnbreakable (value stored only), prop.createSent (spawned as a generic entity; SENT behaviour not simulated)
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 24 · run · 19:05:45
`sfsim.py run Ult_menu01.txt -s scen_station.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 1% of quota
- probes: holos=8
- not simulated: Player:getFrags, Entity:setUnbreakable (value stored only), Player:isAlive, Entity:emitSound (audio), physenv.getGravity, Entity:setTrails
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 25 · run · 19:06:04
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.3% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: file.read, file.write, game.getWindSpeed, Player:isAlive, physenv.getGravity, Player:getMaxArmor
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 26 · run · 19:06:05
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: file.write, Player:getDeaths, physenv.getGravity, Player:getFrags, file.read, game.getWindSpeed
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 27 · run · 19:06:05
`sfsim.py run Ult_menu01.txt -s scen_station.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 0.9% of quota
- probes: holos=8
- not simulated: Player:getFrags, prop.createSent (spawned as a generic entity; SENT behaviour not simulated), physenv.getGravity, game.getWindSpeed, Entity:emitSound (audio), Player:getDeaths
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 28 · run · 19:06:06
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.S.radar == true`
- expect fail: `assert failed: string.find(CG.FAKEFS['ultimate_menu.json'] or '', '"p1"') ~= nil`
- expect fail: `assert failed: string.find(CG.FAKEFS['ultimate_menu.json'] or '', '"radar":true') ~= nil`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.6% of quota
- probes: open=True, radar=False, file={"maps":{"gm_construct":{}},"s":{"azRate":0.15,"azZone":false,"glassAlpha":185,"espDist":5000,"espPlayers":true,"espNPCs":false,"chipTags":false,"infoStrip":true,"mapOrtho":true,"wpMarkers":true,"measureLine":true,"quickPanel":true,"compass":false,"joinToasts":true,"autoRoof":true,"azWallH":160,"azWallW":300,"stripPos":"top","azZDmg":10,"mapFree":true,"mapTop":false,"azRadius":220,"azRing":true,"crosshair":false,"radarRange":2000,"azCombine":false,"azRange":900,"azTurret":false,"radar":false,"azDmg":20},"profiles":{}}
- not simulated: game.getWindSpeed, team.getName, physenv.getGravity, Player:isAlive, Player:getMaxArmor, Player:getFrags
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 29 · run · 19:06:06
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `assert failed: track.saved[#track.saved-1] == 1`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.5% of quota
- probes: saved=[False, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
- not simulated: game.getWindSpeed, physenv.getGravity, Player:isAlive, team.getName, Player:getDeaths, Player:getMaxArmor
### Run 30 · run · 19:06:07
`sfsim.py run Ult_menu01.txt --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:isAlive, game.getWindSpeed, physenv.getGravity, Player:getDeaths, team.getName, Player:getFrags
### Run 31 · run · 19:06:18
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: CL.S.radar == true`
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.8% of quota
- probes: file={"s":{"azZone":false,"azRing":true,"azRadius":220,"espPlayers":true,"espNPCs":false,"espDist":5000,"infoStrip":true,"crosshair":false,"wpMarkers":true,"glassAlpha":185,"radar":true,"compass":false,"joinToasts":true,"autoRoof":true,"azWallH":160,"azWallW":300,"stripPos":"top","azZDmg":10,"mapFree":true,"mapTop":false,"chipTags":false,"measureLine":true,"quickPanel":true,"azTurret":false,"azCombine":false,"azRange":900,"mapOrtho":true,"radarRange":2000,"azDmg":20,"azRate":0.15},"profiles":{"p1":{"azZone":false,"azRing":true,"azRadius":220,"espPlayers":true,"espNPCs":false,"azWallW":300,"infoStrip":true,"crosshair":false,"wpMarkers":true,"glassAlpha":185,"radar":true,"compass":false,"joinToasts":true,"autoRoof":true,"espDist":5000,"azWallH":160,"stripPos":"top","azZDmg":10,"mapFree":true,"mapTop":false,"mapOrtho":true,"measureLine":true,"quickPanel":true,"azTurret":false,"azCombine":false,"azRange":900,"chipTags":false,"radarRange":2000,"azDmg":20,"azRate":0.15}},"maps":{"gm_construct":{}}}, open=True
- not simulated: Player:isAlive, Player:getDeaths, game.getWindSpeed, Player:getFrags, team.getName, Player:getMaxArmor
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 32 · run · 19:06:19
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 1 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.5% of quota
- probes: saved=[False, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
- not simulated: Player:isAlive, Player:getMaxArmor, physenv.getGravity, game.getWindSpeed, Player:getDeaths, Player:getFrags
### Run 33 · run · 19:06:53
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.7% of quota
- not simulated: Player:getFrags, team.getName, Player:getMaxArmor, Player:isAlive, Player:getDeaths, physenv.getGravity
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 34 · run · 19:14:54
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.5% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: physenv.getGravity, Player:isAlive, team.getName, Player:getMaxArmor, file.read, Player:getDeaths
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 35 · run · 19:15:15
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `assert error: maxv(track.busy) >= 2 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:394: attempt to compare number with boolean`
- expect fail: `assert error: maxv(track.marked) >= 2 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:394: attempt to compare number with boolean`
- CPU server: peak 0.9% of quota
- CPU client:Owner: peak 2.1% of quota
- CPU client:Player2: peak 0% of quota
- probes: holos=10, kills=0, stations=1
- not simulated: effect.canCreate, game.getWindSpeed, Player:isAlive, Player:getFrags, prop.createSent (spawned as a generic entity; SENT behaviour not simulated), team.getName
### Run 36 · run · 19:15:31
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `no print containing 'm=2300'`
- CPU server: peak 1.1% of quota
- CPU client:Owner: peak 2.1% of quota
- CPU client:Player2: peak 0% of quota
- probes: kills=0, holos=10, stations=1
- not simulated: Entity:setUnbreakable (value stored only), team.getName, Player:getDeaths, Entity:removeTrails, prop.createSent (spawned as a generic entity; SENT behaviour not simulated), file.write
### Run 37 · run · 19:15:33
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.9% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getMaxArmor, file.read, team.getName, Player:isAlive, physenv.getGravity, team.getColor
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 38 · run · 19:15:34
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: file.write, Player:isAlive, Player:getMaxArmor, Player:getDeaths, Player:getFrags, physenv.getGravity
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 39 · run · 19:15:34
`sfsim.py run Ult_menu01.txt -s scen_station.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 0.8% of quota
- probes: holos=8
- not simulated: game.getWindSpeed, physenv.getGravity, Entity:setTrails, Entity:setUnbreakable (value stored only), team.getName, prop.createSent (spawned as a generic entity; SENT behaviour not simulated)
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 40 · run · 19:15:35
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.9% of quota
- not simulated: game.getWindSpeed, Player:getDeaths, physenv.getGravity, Player:getMaxArmor, team.getName, Player:getFrags
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 41 · run · 19:15:35
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 1 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.3% of quota
- probes: saved=[False, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
- not simulated: team.getName, physenv.getGravity, Player:getDeaths, Player:isAlive, Player:getMaxArmor, game.getWindSpeed
### Run 42 · run · 19:16:00
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1% of quota
- CPU client:Owner: peak 2.1% of quota
- CPU client:Player2: peak 0% of quota
- probes: stations=1, holos=10, kills=0
- not simulated: Entity:setTrails, team.getName, file.write, prop.createSent (spawned as a generic entity; SENT behaviour not simulated), effect.canCreate, file.read
### Run 43 · run · 19:23:45
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 2% of quota
- CPU client:Player2: peak 0% of quota
- probes: holos=9, kills=0, stations=1
- not simulated: effect.canCreate, Player:getMaxArmor, physenv.getGravity, Entity:emitSound (audio), Player:isAlive, Entity:setUnbreakable (value stored only)
### Run 44 · run · 19:24:17
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.1% of quota
- CPU client:Owner: peak 1.8% of quota
- CPU client:Player2: peak 0% of quota
- probes: holos=9, kills=0, stations=1
- not simulated: Player:isAlive, Entity:setTrails, Entity:emitSound (audio), team.getName, Player:getMaxArmor, Player:getFrags
### Run 45 · run · 19:24:19
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.6% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getFrags, file.read, physenv.getGravity, Player:getMaxArmor, file.write, team.getColor
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 46 · run · 19:24:20
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: track.top[8] == 1`
- CPU server: peak 0.3% of quota
- CPU client:Owner: peak 1.6% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: Player:isAlive, file.write, Player:getMaxArmor, Player:getDeaths, team.getName, Player:getFrags
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 47 · run · 19:24:20
`sfsim.py run Ult_menu01.txt -s scen_station.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.5% of quota
- CPU client:Owner: peak 0.8% of quota
- probes: holos=8
- not simulated: prop.createSent (spawned as a generic entity; SENT behaviour not simulated), Player:getDeaths, game.getWindSpeed, Entity:removeTrails, effect.canCreate, Entity:setUnbreakable (value stored only)
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 48 · run · 19:24:21
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 2.1% of quota
- not simulated: physenv.getGravity, Player:getFrags, game.getWindSpeed, Player:getMaxArmor, team.getName, Player:isAlive
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 49 · run · 19:24:21
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 1 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.6% of quota
- probes: saved=[False, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
- not simulated: Player:getFrags, game.getWindSpeed, team.getName, Player:isAlive, physenv.getGravity, Player:getDeaths
### Run 50 · run · 19:26:28
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.4% of quota
- CPU client:Owner: peak 1.8% of quota
- CPU client:Player2: peak 0% of quota
- probes: stations=1, kills=0, holos=9
- not simulated: Player:isAlive, Entity:setUnbreakable (value stored only), physenv.getGravity, Player:getFrags, Player:getMaxArmor, Entity:setDrawShadow (value stored only)
### Run 51 · run · 19:26:28
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.7% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: file.read, file.write, team.getName, Player:getFrags, Player:isAlive, team.getColor
### Run 52 · run · 19:28:06
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1% of quota
- CPU client:Owner: peak 2.2% of quota
- CPU client:Player2: peak 0% of quota
- probes: holos=10, stations=1, kills=0
- not simulated: Entity:setUnbreakable (value stored only), Entity:emitSound (audio), Player:getDeaths, Player:getMaxArmor, team.getName, physenv.getGravity
### Run 53 · run · 19:39:54
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.3% of quota
- CPU client:Owner: peak 2.1% of quota
- CPU client:Player2: peak 0% of quota
- probes: stations=1, holos=10, kills=0
- not simulated: Player:getFrags, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only), prop.createSent (spawned as a generic entity; SENT behaviour not simulated), physenv.getGravity, game.getWindSpeed
### Run 54 · run · 19:45:19
`sfsim.py run Ult_menu01.txt -s scen_tabs.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 1.6% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: team.getName, Player:getMaxArmor, team.getColor, physenv.getGravity, Player:getDeaths, Player:isAlive
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 55 · run · 19:45:38
`sfsim.py run test_az.txt -s scen_silent_on.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 1.8% of quota
- CPU client:Player2: peak 0% of quota
- probes: stations=1, holos=10, kills=0
- not simulated: team.getName, Player:isAlive, Entity:removeTrails, Player:getFrags, Player:getDeaths, effect.canCreate
### Run 56 · run · 19:45:38
`sfsim.py run test_az.txt -s scen_silent_off.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 1.8% of quota
- CPU client:Player2: peak 0% of quota
- probes: holos=10, stations=1, kills=0
- not simulated: game.getWindSpeed, Entity:setTrails, Player:getDeaths, Entity:setUnbreakable (value stored only), Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 57 · run · 19:46:00
`sfsim.py run test_az.txt -s scen_silent_on.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.1% of quota
- CPU client:Owner: peak 1.7% of quota
- CPU client:Player2: peak 0% of quota
- probes: stations=1, kills=0, holos=10
- not simulated: Entity:removeTrails, team.getName, prop.createSent (spawned as a generic entity; SENT behaviour not simulated), file.read, file.write, Entity:setDrawShadow (value stored only)
### Run 58 · run · 19:46:00
`sfsim.py run test_az.txt -s scen_silent_off.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 2.1% of quota
- CPU client:Player2: peak 0% of quota
- probes: stations=1, holos=10, kills=0
- not simulated: Player:getFrags, team.getName, Entity:emitSound (audio), Player:isAlive, file.read, Entity:removeTrails
### Run 59 · run · 19:46:17
`sfsim.py run test_az.txt -s scen_az.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.1% of quota
- CPU client:Owner: peak 2% of quota
- CPU client:Player2: peak 0% of quota
- probes: kills=0, holos=10, stations=1
- not simulated: Player:getFrags, team.getName, physenv.getGravity, file.read, Entity:setDrawShadow (value stored only), Entity:setNocollideAll (value stored only)
### Run 60 · run · 19:46:18
`sfsim.py run Ult_menu01.txt -s scen_freemap.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 1.7% of quota
- CPU client:Player2: peak 0% of quota
- probes: bounds=16384 16384 16384
- not simulated: Player:getDeaths, team.getName, Player:getMaxArmor, physenv.getGravity, Player:isAlive, game.getWindSpeed
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 61 · run · 19:46:18
`sfsim.py run Ult_menu01.txt -s scen_station.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.9% of quota
- probes: holos=8
- not simulated: Player:getMaxArmor, team.getName, Entity:removeTrails, effect.canCreate, Player:getFrags, game.getWindSpeed
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 62 · run · 19:46:19
`sfsim.py run test_files.txt -s scen_profiles.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 2.3% of quota
- not simulated: Player:getFrags, Player:getMaxArmor, team.getName, Player:getDeaths, Player:isAlive, game.getWindSpeed
- frames: /tmp/sfsim/test_files.txt/sheet.png
### Run 63 · run · 19:46:19
`sfsim.py run test_files.txt -s scen_autosave.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 1 · expect PASS
- CPU server: peak 0.1% of quota
- CPU client:Owner: peak 1.9% of quota
- probes: saved=[False, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
- not simulated: Player:getFrags, physenv.getGravity, game.getWindSpeed, Player:getDeaths, team.getName, Player:isAlive
### Run 64 · run · 01:39:42
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_ring.json --story story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.4% of quota
- CPU client:Owner: peak 0.4% of quota
- CPU client:Player2: peak 0% of quota
- probes: n=30
- score: -0.0705273
- not simulated: game.getWindSpeed, team.getName, Player:getDeaths, Player:isAlive, Player:getFrags, Player:getMaxArmor
### Run 65 · run · 18:22:43
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_align.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- CPU server: peak 3.4% of quota
- CPU client:Owner: peak 2.5% of quota
- probes: first=300 -257.14285714286 0 0 90 0, n=27
- not simulated: Player:getMaxArmor, game.getWindSpeed, Player:getDeaths, Player:isAlive, Player:getFrags, team.getName
### Run 66 · run · 18:22:43
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_slope.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() local function G(x,y) if x>=150 and x<=500 and y>=150 and y<=500 then return 40 end return 0 end for _,e in ipairs((function()`
- CPU server: peak 1.9% of quota
- CPU client:Owner: peak 1.3% of quota
- probes: n=27
- not simulated: Player:getMaxArmor, Player:getDeaths, Player:isAlive, game.getWindSpeed, Player:getFrags, team.getName
### Run 67 · run · 18:25:04
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_align.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- CPU server: peak 3.3% of quota
- CPU client:Owner: peak 2.6% of quota
- probes: first=264 -270 28.3 0 0 0, n=38
- not simulated: Player:getDeaths, Player:isAlive, game.getWindSpeed, Player:getMaxArmor, Player:getFrags, team.getName
### Run 68 · run · 18:25:15
`sfsim.py run Ult_menu01.txt -s /tmp/x.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- CPU server: peak 1.5% of quota
- CPU client:Owner: peak 1.2% of quota
- probes: n=38, first=264 -270 28.3 0 0 0, zs=28.3 133.9
- not simulated: Player:getFrags, Player:isAlive, game.getWindSpeed, team.getName, Player:getDeaths, Player:getMaxArmor
### Run 69 · run · 18:25:21
`sfsim.py run Ult_menu01.txt -s /tmp/x.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- CPU server: peak 1.4% of quota
- CPU client:Owner: peak 1.3% of quota
- probes: zs=264,-270,28.3,0 264,-210,28.3,0 264,-150,28.3,0 264,-90,28.3,0 264,90,28.3,0 264,150,28.3,0 264,210,28.3,0 264,270,28.3,0 270,264,133.9,90 210,264,28.3,90 150,264,28.3,90 90,264,28.3,90 30,264,28.3,90 -29,264,28.3,90 -89,264,28.3,90 -149,264,28.3,90 -209,264,28.3,90 -270,264,28.3,90 -263,270,133.9,180 -264,210,28.3,180 -264,150,28.3,180 -264,90,28.3,180 -264,30,28.3,180 -264,-29,28.3,180 -264,-89,28.3,180 -264,-149,28.3,180 -264,-209,28.3,180 -264,-269,28.3,180 -270,-263,133.9,270 -210,-263,28.3,270 -150,-264,28.3,270 -90,-264,28.3,270 -30,-264,28.3,270 29,-264,28.3,270 89,-264,28.3,270 149,-264,28.3,270 209,-264,28.3,270 269,-264,133.9,270, n=38, first=264 -270 28.3 0 0 0
- not simulated: Player:getMaxArmor, team.getName, Player:isAlive, Player:getFrags, game.getWindSpeed, Player:getDeaths
### Run 70 · run · 18:25:28
`sfsim.py run Ult_menu01.txt -s /tmp/x.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- CPU server: peak 1.4% of quota
- CPU client:Owner: peak 1.1% of quota
- probes: n=38, first=264 -270 28.3 0 0 0, zs=270,264,133.9,90 -263,270,133.9,180 -270,-263,133.9,270 269,-264,133.9,270
- not simulated: team.getName, Player:getDeaths, Player:getFrags, game.getWindSpeed, Player:isAlive, Player:getMaxArmor
### Run 71 · run · 18:25:55
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_align.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 1.1% of quota
- probes: first=264 -270 28.3 0 0 0, n=38
- not simulated: Player:isAlive, Player:getFrags, game.getWindSpeed, Player:getDeaths, Player:getMaxArmor, team.getName
### Run 72 · run · 18:25:56
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_slope.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 3.6% of quota
- CPU client:Owner: peak 2.5% of quota
- probes: n=38
- not simulated: Player:isAlive, Player:getFrags, Player:getMaxArmor, Player:getDeaths, team.getName, game.getWindSpeed
### Run 73 · run · 18:25:56
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_ground.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'props_`
- CPU server: peak 1.9% of quota
- CPU client:Owner: peak 2.3% of quota
- probes: n=31
- not simulated: Player:getFrags, team.getName, Player:getMaxArmor, game.getWindSpeed, Player:getDeaths, Player:isAlive
### Run 74 · run · 18:25:57
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_square.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: return (function() for _,e in ipairs((function() local P={} for _,e in ipairs(ents) do if e.class=='prop_physics' and string.find(e.model,'combin`
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 1.2% of quota
- probes: n=38
- not simulated: Player:getFrags, Player:getMaxArmor, Player:getDeaths, game.getWindSpeed, Player:isAlive, team.getName
### Run 75 · run · 18:26:13
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_align.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 1.2% of quota
- probes: n=38, first=264 -270 28.3 0 0 0
- not simulated: game.getWindSpeed, Player:getMaxArmor, Player:isAlive, team.getName, Player:getDeaths, Player:getFrags
### Run 76 · run · 18:26:13
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_slope.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 1.2% of quota
- probes: n=38
- not simulated: Player:getDeaths, Player:getMaxArmor, team.getName, game.getWindSpeed, Player:getFrags, Player:isAlive
### Run 77 · run · 18:26:14
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_ground.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.5% of quota
- CPU client:Owner: peak 1.2% of quota
- probes: n=31
- not simulated: team.getName, game.getWindSpeed, Player:getFrags, Player:getMaxArmor, Player:getDeaths, Player:isAlive
### Run 78 · run · 18:26:14
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_square.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 3.2% of quota
- CPU client:Owner: peak 2.6% of quota
- probes: n=38
- not simulated: Player:getFrags, game.getWindSpeed, Player:getDeaths, Player:isAlive, Player:getMaxArmor, team.getName
### Run 79 · run · 18:26:15
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_fly.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 3.8% of quota
- CPU client:Owner: peak 2.4% of quota
- CPU client:Player2: peak 0% of quota
- probes: n=38
- not simulated: effect.create (visual effect), Player:getFrags, Entity:setTrails, Player:getMaxArmor, game.getWindSpeed, Player:getDeaths
### Run 80 · run · 18:26:15
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_fly_loss.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 2.7% of quota
- CPU client:Owner: peak 1.7% of quota
- CPU client:Player2: peak 0% of quota
- probes: n=38
- not simulated: effect.create (visual effect), Player:getFrags, Entity:setTrails, game.getWindSpeed, team.getName, Player:getDeaths
### Run 81 · run · 18:26:16
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_ring.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 1.2% of quota
- CPU client:Player2: peak 0% of quota
- probes: n=31
- score: -36.3229
- not simulated: Player:isAlive, team.getName, game.getWindSpeed, Player:getFrags, Player:getMaxArmor, Player:getDeaths
### Run 82 · run · 18:26:16
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_gap.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.5% of quota
- CPU client:Owner: peak 1.1% of quota
- probes: n=25
- not simulated: Player:isAlive, game.getWindSpeed, Player:getFrags, Player:getDeaths, team.getName, Player:getMaxArmor
### Run 83 · run · 18:26:17
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_undo.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 3.4% of quota
- CPU client:Owner: peak 2.9% of quota
- not simulated: team.getName, Player:getDeaths, game.getWindSpeed, Player:getMaxArmor, Player:getFrags, Player:isAlive
### Run 84 · run · 18:26:22
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_ui.json`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 3.9% of quota
- CPU client:Owner: peak 14.9% of quota
- CPU client:Player2: peak 0% of quota
- probes: n=12
- not simulated: team.getName, Player:isAlive, Player:getFrags, effect.create (visual effect), Player:getMaxArmor, game.getWindSpeed
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 85 · run · 18:26:23
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_ui_720.json`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 3.1% of quota
- CPU client:Owner: peak 13.4% of quota
- CPU client:Player2: peak 0% of quota
- probes: n=12
- not simulated: effect.create (visual effect), Player:getMaxArmor, Entity:setTrails, team.getName, Player:getDeaths, Player:isAlive
- frames: /tmp/sfsim/Ult_menu01.txt/sheet.png
### Run 86 · run · 18:26:49
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/wall_align.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 1.2% of quota
- probes: n=38, first=264 -270 28.3 0 0 0
- not simulated: Player:getFrags, Player:isAlive, team.getName, Player:getMaxArmor, Player:getDeaths, game.getWindSpeed
### Run 87 · run · 18:27:18
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/az_shield.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: maxv(track.py) > 60 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:629: attempt to compare number with boolean`
- CPU server: peak 2.2% of quota
- CPU client:Owner: peak 1.9% of quota
- CPU client:Player2: peak 0% of quota
- probes: zy=False, nh=0
- not simulated: Player:getDeaths, Player:isAlive, effect.create (visual effect), Player:getMaxArmor, Player:getFrags, team.getName
### Run 88 · run · 18:27:24
`sfsim.py run Ult_menu01.txt -s /tmp/x.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: maxv(track.py) > 60 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:629: attempt to compare number with boolean`
- CPU server: peak 1% of quota
- CPU client:Owner: peak 1.1% of quota
- CPU client:Player2: peak 0% of quota
- probes: nh=0, zy=False
- not simulated: team.getName, Player:getDeaths, Player:getMaxArmor, Player:isAlive, Player:getFrags, game.getWindSpeed
### Run 89 · run · 18:27:29
`sfsim.py run Ult_menu01.txt -s /tmp/x.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: maxv(track.py) > 60 -> ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:629: attempt to compare number with boolean`
- CPU server: peak 1% of quota
- CPU client:Owner: peak 1% of quota
- CPU client:Player2: peak 0% of quota
- probes: zy=False, nh=0
- not simulated: Player:getDeaths, game.getWindSpeed, Player:getFrags, team.getName, Player:isAlive, Player:getMaxArmor
### Run 90 · run · 18:27:40
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/az_shield.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert error: return (function() local m=-99 for i,v in ipairs(track.pb) do if v < 90 and track.nh[i] and v > m then m = v end end return m end)() < 3 and (func`
- CPU server: peak 2% of quota
- CPU client:Owner: peak 1.4% of quota
- CPU client:Player2: peak 0% of quota
- probes: bot=ERR: ...5-bc3a-c323a6cb7e5c/sfsim-iterate/scripts/engine/sim.lua:629: attempt to compare number with boolean, nh=0, hit=6.12
- not simulated: Player:getFrags, effect.create (visual effect), game.getWindSpeed, Player:getDeaths, team.getName, Player:isAlive
### Run 91 · run · 18:27:47
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/az_shield.json --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 2.4% of quota
- CPU client:Owner: peak 1.7% of quota
- CPU client:Player2: peak 0% of quota
- probes: bot=-0.97000000000001 -0.97, nh=0, hit=6.12
- not simulated: Player:isAlive, effect.create (visual effect), game.getWindSpeed, Player:getFrags, Player:getDeaths, Player:getMaxArmor
### Run 92 · run · 18:41:53
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.8% of quota
- CPU client:Owner: peak 1.3% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: game.getWindSpeed, Player:getDeaths, Player:getFrags, Player:isAlive, Player:getMaxArmor, team.getName
### Run 93 · run · 19:05:00
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 1.3% of quota
- CPU client:Owner: peak 2% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: game.getWindSpeed, Player:getDeaths, Player:isAlive, Player:getMaxArmor, team.getName, Player:getFrags
### Run 94 · run · 19:05:00
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.7% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: game.getWindSpeed, Player:getDeaths, team.getName, Player:getMaxArmor, Player:isAlive, Player:getFrags
### Run 95 · run · 19:05:01
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 1.4% of quota
- CPU client:Owner: peak 2.1% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getFrags, Player:isAlive, Player:getDeaths, game.getWindSpeed, Player:getMaxArmor, team.getName
### Run 96 · run · 19:05:01
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.7% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getFrags, Player:getDeaths, Player:isAlive, team.getName, Player:getMaxArmor, game.getWindSpeed
### Run 97 · run · 19:05:02
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 1.4% of quota
- CPU client:Owner: peak 2.1% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getFrags, Player:getMaxArmor, Player:getDeaths, game.getWindSpeed, team.getName, Player:isAlive
### Run 98 · run · 19:05:02
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.7% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getMaxArmor, game.getWindSpeed, team.getName, Player:getDeaths, Player:getFrags, Player:isAlive
### Run 99 · run · 19:05:03
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 2% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getFrags, team.getName, Player:isAlive, Player:getDeaths, game.getWindSpeed, Player:getMaxArmor
### Run 100 · run · 19:05:03
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.7% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:isAlive, Player:getFrags, game.getWindSpeed, team.getName, Player:getMaxArmor, Player:getDeaths
### Run 101 · run · 19:05:04
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 1% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:isAlive, Player:getDeaths, Player:getFrags, Player:getMaxArmor, game.getWindSpeed, team.getName
### Run 102 · run · 19:05:04
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.7% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: game.getWindSpeed, Player:getMaxArmor, team.getName, Player:isAlive, Player:getFrags, Player:getDeaths
### Run 103 · run · 19:05:05
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 1% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getMaxArmor, Player:getDeaths, Player:getFrags, Player:isAlive, team.getName, game.getWindSpeed
### Run 104 · run · 19:05:05
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.7% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: game.getWindSpeed, Player:getFrags, Player:getMaxArmor, Player:isAlive, Player:getDeaths, team.getName
### Run 105 · run · 19:05:05
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 1.2% of quota
- CPU client:Owner: peak 2% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getMaxArmor, team.getName, Player:isAlive, game.getWindSpeed, Player:getDeaths, Player:getFrags
### Run 106 · run · 19:05:06
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.8% of quota
- CPU client:Owner: peak 0.8% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getDeaths, team.getName, game.getWindSpeed, Player:isAlive, Player:getFrags, Player:getMaxArmor
### Run 107 · run · 19:05:06
`sfsim.py run /tmp/claude-1000/-home-vericry-Downloads-sfsim-iterate/ac52c258-6310-4de6-9a14-c00672a77120/scratchpad/old.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 1% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:isAlive, team.getName, game.getWindSpeed, Player:getDeaths, Player:getFrags, Player:getMaxArmor
### Run 108 · run · 19:05:07
`sfsim.py run Ult_menu01.txt -s ../../scores/ultmenu/tabs_idle_cpu.json --no-frames --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0.8% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Player:getDeaths, Player:isAlive, Player:getFrags, Player:getMaxArmor, team.getName, game.getWindSpeed
### Run 109 · fuzz · 19:50:02
`sfsim.py fuzz Ult_menu01.txt -s scen_tabs.json -s ../../scores/ultmenu/tabs_detach.json -s ../../scores/ultmenu/wall_fly.json --time 180 --seed 11 --keep-going --story story.md`
- 5856 runs in 182s (32 runs/s, guided) · coverage 46.9% seeds -> 71.7% · 1 unique fails
- fail growth - chip entities at the end: 25 > limit 20 (5 events) -> /home/vericry/Downloads/sfsim-iterate/chips/ultmenu/fuzz_out/fuzz_aca20402.json
### Run 110 · fuzz · 19:53:46
`sfsim.py fuzz Ult_menu01.txt -s scen_tabs.json -s ../../scores/ultmenu/tabs_detach.json -s ../../scores/ultmenu/wall_fly.json --time 180 --seed 11 --keep-going --story story.md`
- 6282 runs in 181s (35 runs/s, guided) · coverage 46.9% seeds -> 72.0% · 0 unique fails
### Run 111 · fuzz · 19:56:48
`sfsim.py fuzz Ult_menu01.txt -s scen_tabs.json -s ../../scores/ultmenu/tabs_detach.json -s ../../scores/ultmenu/wall_fly.json --time 180 --seed 11 --keep-going --no-coverage --out fuzz_out_blind --story story.md`
- 6868 runs in 182s (38 runs/s, blind) · coverage 46.9% seeds -> 57.9% · 0 unique fails
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I installed `Ult_menu01.txt` next to the untouched `ultimate_menu.txt`. It shares `ultimate_menu.json`, so the user's waypoints and settings carry over. Unverified: the real file permission prompt, and NPC lists, because sfsim returns false for every `isNPC`. I asked for the exact error text, the file and the line if anything fails.

Terminal insight: to test a save feature in sfsim, sample the file with `track` during the run. The end-of-run `Removed` hook can write the file and make a broken autosave pass.

**Product facts (written by sfsim):**
- `Ult_menu01.txt` · 195374 bytes · sha256 affd4edf10f9a0b5
- install path: `garrysmod/data/starfall/Ult_menu01.txt`
- runs logged: 8 · last result: PASS
- closed: 2026-11-13 17:50

**Follow-up request (free map):** "make the deploy map non restricted like skynet zoom style for quicker access to map skybox and model". The map had five limits: zoom 400 to 4,000 u, pan clamped to `mapRadius` (1,500 u), "Out of range" on deploy past it, roof cut capped at 4,000 u, and ground rays only 3,000 u deep. I added `S.mapFree`, on by default. It zooms from 64 to 90,000 u toward the cursor (a fixed world anchor re-solved each frame while the zoom eases), pans anywhere inside the world bounds, and deploys anywhere. Rays go through solid and sky with `FractionLeftSolid`. `S.mapTop` puts the camera 64 u above the worldspawn box, so the engine draws every leaf from the void. A new server message finds `sky_camera` for the K key. In the sfsim run, the wheel reached 7,362 u, HOME reached 28,672 u with Top on, a drop zone 18,410 u from the target read "Clear", K panned 9,150 u to the stand-in sky camera, and BACKSPACE reset. One run failed on a layout check: the DROP ZONE label was drawn about 9,000 px off-screen after the jump. It is now skipped when off-screen. sfsim cannot render the void top view, so that look is unverified.

Terminal insight (free map): when a view becomes unbounded, every overlay that was drawn because it was "always near the target" needs an explicit off-screen check.

**Product facts (written by sfsim):**
- `Ult_menu01.txt` · 203930 bytes · sha256 accd541a1cb8fdd2
- install path: `garrysmod/data/starfall/Ult_menu01.txt`
- runs logged: 17 · last result: PASS
- closed: 2026-11-13 18:26

**Follow-up request (anti-zombie + heal station):** "Look through my sf's for Anti zombie abilities and add healing station similar drop pod but with item_healthcharger item_suitcharger attached", with a reference image of an armoured capsule. I found 17 anti-zombie chips and asked one question. The user chose Ult_menu01 with an Anti-Zombie tab. I ported four abilities: a guard orb turret (priority table and head aim from `zombie_auto_turret`, using `applyDamage`, because that chip's `takeDamage` does not exist in SF), a repel zone (`zombie_protection_zone`, as push and damage), shield walls (`zombie_shield_wall`, as oriented push boxes), and a heal station pod. The pod uses the drop-pod flight and rocks, a 34-hologram capsule, a hinged hatch, and real `item_suitcharger` and `item_healthcharger` entities spawned on the back wall after landing.

The first combat run failed: no damage and zero kills. Prints showed that sfsim reports `isAlive() == false` for a 100 HP player, and that it has no NPC `isNPC` or damage. A patched test copy (`test_az.txt`) worked around those three stubs. It then killed the zombie, the fast zombie and the headcrab, and spared the Combine soldier with "Also shoot Combine" off. The 3D view showed the hatch on the wrong side compared with the image, so I moved the hinge. Adding the tab moved the Settings button down one row, which broke the old click positions in the profile and autosave scenarios until I updated them.

Terminal insight (anti-zombie): when an ability does nothing in sfsim, print the gating condition before doubting the logic. Here one stubbed `isAlive` silenced two working systems.

**Product facts (written by sfsim):**
- `Ult_menu01.txt` · 232081 bytes · sha256 dfde353ce486b415
- install path: `garrysmod/data/starfall/Ult_menu01.txt`
- runs logged: 33 · last result: PASS
- closed: 2026-11-13 19:07

**Follow-up request (physics only):** "Don't use apply dmg and use only physics based attack on zombies and combine setting prop mass 2300 can help look at the magic spells sf". The spells chip spawns props, hides them with alpha 0, sets their mass, and drives them with `applyForceCenter` and velocity. I replaced `hurt()` with a pool of 8 invisible `cube025x025x025` slugs at 2,300 kg (a tab slider sets 100 to 10,000). Each slug carries a glowing hologram bolt with a laser trail. The turret and the zone strikes take an idle slug, unfreeze it, turn off its gravity, and set its velocity at the target. A slug parks again after 1.2 s, or as soon as it slows to under a quarter of its speed, which means it hit something. Kills now come from watching struck NPCs for 2 s. `applyDamage` appears 0 times in the file. The sim run showed 8 pooled props in flight at about 2,690 u/s with mass 2,300. sfsim has no physics damage, so whether impacts kill in game stays unverified. My first compile failed because I named a field `until`, a Lua keyword.

Terminal insight (physics only): pool physics projectiles instead of spawning one per shot. The prop spawn limit, not the fire rate, sets how fast a prop weapon can shoot.

**Product facts (written by sfsim):**
- `Ult_menu01.txt` · 236497 bytes · sha256 6f60079409905233
- install path: `garrysmod/data/starfall/Ult_menu01.txt`
- runs logged: 42 · last result: PASS
- closed: 2026-11-13 19:16

**Follow-up request (rod strike):** "for the turret instead of orb holo just have a high percision rod drops then detaches into smaller rods hits multiple zombies". I removed the orb. The pool now holds 8 small rods and 2 main rods, all 2,300 kg invisible props. Each carries a hologram cylinder set along its flight axis with `localToWorldAngles(Angle(90, 0, 0))`, so a rod points the way it flies. The main rod also has a glowing tip. Every 1.5 s the strike takes up to 6 targets by priority, finds the open air above their centre (a ceiling trace caps the height at 1,400 u), and drops the main rod at 4,200 u/s. At 240 u above the highest target it parks the main rod and fires one small rod at each target's upper body. In the sim run the main rod passed (326, 13, 770) at 4,193 u/s, and 0.25 s later four small rods were flying out at about 2,500 u/s. A freemap regression failed once on the `CL.S.mapTop` probe and passed on the rerun with the same code, which shows sfsim's `CL` name lookup is unstable.

Terminal insight (rod strike): orient a hologram once relative to its physics carrier and steer only the carrier. The hologram then points along every launch with no per-frame work.

**Product facts (written by sfsim):**
- `Ult_menu01.txt` · 239461 bytes · sha256 ae524eae93a52865
- install path: `garrysmod/data/starfall/Ult_menu01.txt`
- runs logged: 49 · last result: PASS
- closed: 2026-11-13 19:24

**Follow-up requests (sounds):** The user heard a zap three times. The first sound swap missed, because the zap came from the `cball_explode` effect, which carries its own sound. The second swap still used `npc/strider/charging` and `ambient/energy/whiteflash`, and both read as electric. I then listed every sound in the file, removed all electric and energy sounds, and replaced the effect with a silent hologram flash. Next came "add silence toggle as default and on for sound for public servers". `CFG.az.silent` (default true) now gates `snd()` and the sound-carrying `Explosion` effect. Rod props get the `gmod_silent` physics material. An `EntityEmitSound` hook, the same one the user's `charger_spawner` uses, blocks sounds from the chip's own rods and chargers. A toggle in the Anti-Zombie tab syncs the flag to the server. The sim showed 0 `emitSound` calls with Silent on and 13 with it clicked off.

Terminal insight (sounds): before swapping a sound file, list every sound source in the file, effects included. An engine effect can carry its own sound that no `emitSound` change will touch.

**Product facts (written by sfsim):**
- `Ult_menu01.txt` · 241434 bytes · sha256 a644452089c8a4c3
- install path: `garrysmod/data/starfall/Ult_menu01.txt`
- runs logged: 63 · last result: PASS
- closed: 2026-11-13 19:46

**Follow-up request (defensive wall):** Spec `specs/ultmenu_wall.md`: a Deploy-tab button spawns a closed ring (or arc / line) of frozen Combine barricades around a chosen spot, with undo. The chip already had a build-copy queue (`UM_BSpawn` and the `um_bspawn` think hook). I reused its gate (`prop.canSpawn()` and CPU under 40%) and the `groundAt` helper rather than writing a new spawner. I could not see the models, so the plan took the real spacing from `obbSize()` of the first segment and kept the first segment's position fixed while recomputing the rest. The Deploy tab already filled the 560 px window, so I put pairs of sliders and rows of three toggles side by side to make room. The ring, ground, gap and undo scores passed on the first run. My first UI scenario failed: the click landed, but the button queued its net message behind a build-tab flush that never ran in the sim. I now send the small `UM_Wall` message directly. The optimizer preferred `wallOverlap = 1` by a hair, so I took it, though I would check the corners of small rings in game.

Terminal insight (wall): when a message must leave on a click, do not park it in a queue owned by another feature. Send it directly if it is tiny.

**Follow-up request (tab windows):** "make the menu tabs detachable and movable, so I have more efficient access to certain commands. Also to save usage, the tabs that are not open reduce activity, or off if that's viable." Spec `specs/ultmenu_tabs.md`; detached windows stay on screen with the menu closed and a held key (LALT) brings the cursor. I added a pop-out button to every sidebar row and the tab header, a floating glass window per tab (Dock, collapse, close), and one z-order stack that holds the menu and the windows. Only the topmost entry under the cursor sees hover, clicks, drags and wheel: the others are drawn with the mouse masked out. A `vis` table (`tabVisible`) says which tabs are on screen; the server stream, the Server refresh, the info refresh, the aim trace, the FPS and clock timers now follow it. The baseline showed that the closed-menu cost was `drawhud`, not the timers: the info strip rebuilt its text and drew nine shapes every frame. It now caches its text at 8 Hz and uses one soft shadow, and `updateInput` and the eight map keys are not polled while nothing needs them. My first load test failed on SF's regex limit (`%-?%d+` over a 150-character budget); the saved window list is now split with `string.explode`. Two scenarios needed new click coordinates (`scen_freemap` after the quick panel got a row), and the stack test needed windows dragged off the sidebar because a window covers the rows it popped out of.

Terminal insight (tab windows): sfsim CPU is real time and flips between a fast and a slow state from run to run, so compare chips by interleaving runs, never by one number.
