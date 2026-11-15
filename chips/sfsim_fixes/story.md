# Two Lies the Simulator Told

> Writer's sim for: `holo_cost.txt` · started 2026-11-13 10:51
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** fix both

Two words, and both of them pointed at my own tools. In the last task sfsim had told me two things the live server contradicted. It said a hologram cache would double a rig's CPU, and the server measured a third less. It said reading index 4 of a Vector was harmless, and the server killed the chip at vectors.lua:112 for doing it. The user wanted both fixed. The anomaly was the trust I had been putting in the simulator: every chip I had shipped this week was judged by it, and I now had proof of two places where it was wrong in a way that changes decisions, one about cost and one about whether code runs at all.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
The Vector fix is a matter of copying the source. vectors.lua stores components raw at 1 to 3 and sends every other key to a swizzle routine that runs #k, so a number key errors at line 112 on read and line 81 on write; strings like xy return a new Vector; unknown string writes are stored with rawset. Angle and Color return nil on unknown reads and store unknown writes. sfsim errors on those writes and returns nil where it should error.

The cost fix cannot come from reading. sfsim times chip code with os.clock and has no way to add what the engine pays inside a call, so I will add a charge to the instance's clock, and the size of each charge has to be measured. The live server runs on this same machine, which makes its microseconds comparable to sfsim's. Plan: a calibration chip that calls each hologram setter 2000 times per tick, once with changing values and once with a repeated value, against an empty loop; run it on the server and in sfsim; charge the difference per call.

What would prove me wrong: if, after the charge, sfsim still predicts the idle rig gets slower with the optimizer, or if the Vector change breaks the selftest or any chip that passed before.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 10:52:58
`sfsim.py run holo_cost.txt -d 5 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 0% of quota
### Run 2 · run · 10:52:58
`sfsim.py run holo_cost.txt -d 5 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 0.7% of quota
- CPU client:Owner: peak 0% of quota
### Run 3 · run · 10:52:58
`sfsim.py run holo_cost.txt -d 5 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 0% of quota
### Run 4 · run · 10:53:35
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 0% of quota
- not simulated: Entity:setSkin (value stored only)
### Run 5 · run · 10:53:43
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 0% of quota
- not simulated: Entity:setSkin (value stored only)
### Run 6 · run · 10:53:51
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 0.6% of quota
- CPU client:Owner: peak 0% of quota
- not simulated: Entity:setSkin (value stored only)
### Run 7 · run · 10:55:40
`sfsim.py run vec_rules.txt -d 0.2 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 0
- CPU server: peak 0% of quota
- CPU client:Owner: peak 0% of quota
### Run 8 · run · 10:56:01
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 2.6% of quota
- CPU client:Owner: peak 0% of quota
- not simulated: Entity:setSkin (value stored only)
### Run 9 · run · 10:56:01
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 2.6% of quota
- CPU client:Owner: peak 0% of quota
- not simulated: Entity:setSkin (value stored only)
### Run 10 · run · 10:56:01
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 2.6% of quota
- CPU client:Owner: peak 0% of quota
- not simulated: Entity:setSkin (value stored only)
### Run 11 · run · 10:57:35
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 4.7% of quota
- CPU client:Owner: peak 0% of quota
### Run 12 · run · 10:57:35
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 4.7% of quota
- CPU client:Owner: peak 0% of quota
### Run 13 · run · 10:57:35
`sfsim.py run holo_cost.txt -d 6 -p 1 --no-frames --story story.md -v`
- RESULT **PASS** · errors 0 · warnings 1
- CPU server: peak 4.7% of quota
- CPU client:Owner: peak 0% of quota
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
<!-- WRITE: The hand-off in the AGI's voice: what it delivers, what stayed unverified, what it asks the user
to check in game, and one distilled principle it will reuse next time. 40+ words. -->
