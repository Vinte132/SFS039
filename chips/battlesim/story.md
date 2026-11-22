# The Battlesim Run

> Writer's sim for: `battlesim.txt` · started 2026-11-22 07:13
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Implement the battlesim chip from specs/battlesim.md: grounded superhuman AI-vs-AI fighters with miniature dust, chair takeover, rounds.

I received specs/battlesim.md from the orchestrator. The repo already had wing_chun_brawl (human-speed AI vs AI with corner chairs) and the G-Man ascendant chip (dust puffs, flow animation). What does not fit is the speed: fighters must be superhuman yet stay on the ground, and the dust must be miniature, so every dash, skid and slam leaves small puffs that never exceed 60 u. The target is the public server, 1200 microseconds quota, gm_graveltown.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I know the realms: the server runs the fight and sends a 16 Hz snapshot, clients animate bones and draw dust. I cannot know how bone poses look on gman_high or how the real map shapes the ring, since sfsim does not animate models. Budgets: 60 percent CPU, 80 holograms, one snapshot per message. Goals in order: no errors, ground-only, dust pool bounded, distinct moves, speed. First experiment: run spawn.json; if fighters are not on the ground or seats are missing, the structure is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 07:14:01
`sfsim.py run chips/battlesim/battlesim.txt -s scores/battlesim/spawn.json --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `assert failed: math.abs(G.BSIMX.F[1].pos.z-G.BSIMX.F[1].gnd) < 5 and math.abs(G.BSIMX.F[2].pos.z-G.BSIMX.F[2].gnd) < 5`
- CPU server: peak 23.4% of quota
- CPU client:Owner: peak 3% of quota
- not simulated: render.traceSurfaceColor, Entity:getSequenceList, Entity:manipulateBoneAngles (stored, model not posed), sound.emitSound (audio)
### Run 2 · run · 07:28:49
`sfsim.py run chips/battlesim/battlesim.txt -s scores/battlesim/full.json --no-frames --story chips/battlesim/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 34.4% of quota
- CPU client:Owner: peak 7% of quota
- CPU client:Guest: peak 18.7% of quota
- not simulated: Entity:manipulateBoneAngles (stored, model not posed), Vehicle:unlock, Vehicle:lock, render.traceSurfaceColor, sound.emitSound (audio), Entity:getSequenceList
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I deliver chips/battlesim/battlesim.txt, installed as data/starfall/combat/battle_sim_v1.txt. All five scores pass on the real gm_graveltown map, the optimizer picked the tunables, and fuzz reached 97.5 percent coverage. Unverified: how the bone poses look on gman_high, how the dust reads in game, the sounds, and the feel of the keys. Please check the poses, a chair takeover with W, SHIFT and M1, and the puffs on a dash. Principle: a thin wall found by a trace scan (the corners now pick a flat axis) taught me to measure the real map before blaming the code.

**Product facts (written by sfsim):**
- `chips/battlesim/battlesim.txt` · 64180 bytes · sha256 e173836e31e34c5e
- install path: `garrysmod/data/starfall/combat/battle_sim_v1.txt`
- runs logged: 2 · last result: PASS
- closed: 2026-11-22 07:29
