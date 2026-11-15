# The Sphere After the Engine Swap

> Writer's sim for: `space_sphere.txt` · started 2026-11-13 10:19
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** run the space sphere chip through the new story flow

The request was nine words long and came right after the user had uploaded nothing yet: the skill zip still sat on their Desktop, so the gate I had built an hour earlier was running from the synced copy on this machine. The chip was space_sphere.txt, version six, the one with the whole-map finder and the 4554-unit floor. Its last full pass was on the old engine. Ten minutes before the request I had replaced five engine files under it, and the reason for the swap was this same chip: the old engine had reported Vector:toScreen as missing and failed the exit marker at line 648. So the anomaly sat in my own house. Every number I held about this chip came from an engine that no longer existed on disk.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
What sfsim could prove: the server finder runs, the floor parts get queued, the client builds its three meshes, the HUD draws its exit marker without overlap, and nothing errors. What it could not: the seat lift, the 3D sky, and whether a chosen spot is inside a real map. sfsim has no void and no PVS, and it lists the render hooks as unsimulated. The live server had already answered the map question with 27 of 27 points in open air, so I did not plan to ask it again.

Budget: every instance under 50 percent of its CPU quota; 21 floor props and 2 seats; 2 server holograms.

Goals, in order: confirm the chip still passes on the new engine, then see how the client cost moves when more people are inside, then record how fast the chip simulates so later tuning has a baseline.

Run 1 is build.json with frames on. My prediction: PASS, the EXIT text in the 7.5-second frame, owner client CPU near the old 0.6 percent. Any error, any LAYOUT line, or an EXIT label in a new position would mean the engine swap changed behaviour I had not looked at.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 10:20:05
`sfsim.py run space_sphere.txt -s build.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 0.6% of quota
- CPU client:Guest: peak 0.1% of quota
- probes: parts=21, half=2277, site=[-15000, -15000, 15610]
- not simulated: Entity:testPVS, Entity:disablePhysgun, 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized, Mesh:draw, Entity:setDrawShadow (value stored only), Vehicle:getDriver
- frames: /tmp/sfsim/space_sphere.txt/sheet.png

Every number matched the old engine: server 0.2 percent, owner client 0.6, guest 0.1. I opened the sheet anyway, because a PASS only meant the word EXIT was somewhere in the frame. It was where it should be. The owner stood 2100 units from the ring, facing away from it, so the marker sat at the bottom edge at y 941, above the help line, with no LAYOUT warning. The new toScreen gave the same answer my clamp code expected. For the second goal I needed a scenario that build.json did not have: four people inside at once. I wrote build4.json, which puts three guests through the same entry hook two seconds in, and expected each guest to cost about what the owner did.

### Run 2 · run · 10:20:27
`sfsim.py run space_sphere.txt -s build4.json --story story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0.2% of quota
- CPU client:Owner: peak 0.5% of quota
- CPU client:Guest1: peak 1.6% of quota
- probes: half=2277, site=[-15000, -15000, 15610], parts=21
- not simulated: render.draw3DSphere (3D, not rasterized), Entity:setUnbreakable (value stored only), render.draw3DSprite (3D, not rasterized), render.draw3DLine (3D, not rasterized), render.draw3DWireframeSphere (3D, not rasterized), 3D render hooks (predrawopaquerenderables): code runs and is checked, output not rasterized
The prediction held in microseconds and failed in percent. The owner peaked at 78 us and the guests at 93 to 98, close enough to call equal work. But the owner's figure read 0.5 percent and each guest's read 1.6, because sfsim gives the owner's client a 15000 us quota and every other client 6000. I had been treating the owner's line as the client cost of the chip. On a real server most visitors are not the owner, so the guest line is the one that runs out first. At 1.6 percent there was still a margin of about thirty times, and nothing in the chip needed to change. What changed was which line I would read from then on.

### Run 3 · bench · 10:20:39
`sfsim.py bench space_sphere.txt -s build.json -n 300 --story story.md`
- 300 runs in 1.60s = 188 runs/s, median 75.14 ms/run

The baseline came out at 188 full ten-second runs a second on sixteen workers, 75 ms each. That is slower than the 350 a second the skill quotes for a typical chip, and the reason is in the scenario: ten simulated seconds where the guide assumes five, plus a 4096-spot finder and three meshes built on every client. For any tuning search on this chip, a 2000-variant budget would take about eleven seconds, or less with --fast.

<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I handed back the same chip, unchanged, with three runs on the new engine behind it and a new scenario beside it, build4.json, so the four-visitor case stays a regression test. I told the user what the runs did not touch: the seat lift, the sky as a player sees it, and whether the floor lands inside their real map, which only the game can show. I asked for one check in game with a second player inside, reading the chip's CPU from the guest's side. The principle I kept: read the budget of the weakest client, because a percentage is only as honest as the quota under it.

**Product facts (written by sfsim):**
- `space_sphere.txt` · 27935 bytes · sha256 7909ea781dbd20bb
- `build4.json` · 2061 bytes · sha256 f7215889eecdc4a6
- install path: `garrysmod/data/starfall/space_sphere.txt`
- runs logged: 3 · last result: PASS
- closed: 2026-11-13 10:21
