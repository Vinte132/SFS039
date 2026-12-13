# The Demo Run

> Writer's sim for: `chips/sfcore/demo.txt` · started 2026-12-13 23:29
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Implement the sfcore library (chips/sfcore/sfcore.txt) and demo per specs/sfcore.md

The task came from the orchestrator as a computed brief: build sfcore, a shared library under 400 lines with one global table K, plus a demo chip that uses every module. The repo holds six slice schedulers and five hand-written net codecs copied between chips, and results/sfcore_research.json lists measured costs: hologram.create at 287.98 us against 2.12 us for a setPos, on a public quota of 1200 us. What did not fit my model was the order of proof. The spec says a module stays only if its benchmark passes, and I had written no module yet.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
I know the API names from the sfsim index and I looked up every call before writing it. I cannot know from sfsim whether setParent or render.* cost anything in game, since sfsim does not charge them, and mesh baking and render target materials run as no-ops, so I leave K.bake.mesh and K.bake.mat out and say so. Budget: server peak under 50 percent of the public quota, 120 holograms of 200, 16 net values. Goals in order: zero errors, no hologram leak, CPU under half quota, then fuzz. First experiment: run demo.json on the public template; a nonzero error count or fewer than 120 holograms proves the spawn queue wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 23:30:11
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md --no-frames`
- RESULT **FAIL** · errors 1 · warnings 1 · expect FAIL
- error: `SF:sfcore.txt:274: attempt to perform arithmetic on a nil value`
- expect fail: `errors 1 > max_errors 0`
- expect fail: `4 server holograms, expected 120`
- CPU server: peak 3.8% of quota
- CPU client:Owner: peak 0.1% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: built=4, err=SF:demo.txt:69: Type mismatch (Expected Vector, got nil) in function create, holos=4, rx=0, jobs=2, writes=2
### Run 2 · run · 23:30:23
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md --no-frames`
- RESULT **FAIL** · errors 1 · warnings 1 · expect FAIL
- error: `SF:sfcore.txt:274: attempt to perform arithmetic on a nil value`
- expect fail: `errors 1 > max_errors 0`
- expect fail: `18 server holograms, expected 120`
- CPU server: peak 7% of quota
- CPU client:Owner: peak 0.1% of quota
- CPU client:Player2: peak 0.2% of quota
- probes: pend=102, rx=0, err=SF:demo.txt:70: Type mismatch (Expected Vector, got nil) in function create, jobs=1, holos=18, writes=16
### Run 3 · run · 23:30:32
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `64 server holograms, expected 120`
- CPU server: peak 16.7% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: ping=2, jobs=0, pend=0, holos=64, built=64, err=SF:demo.txt:73: Type mismatch (Expected Vector, got nil) in function create
### Run 4 · run · 23:30:45
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 1 · expect PASS
- CPU server: peak 25.3% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: rig=10, ping=2, err=SF:demo.txt:73: Type mismatch (Expected Vector, got nil) in function create, jobs=0, writes=2972, built=120
### Run 5 · run · 23:30:54
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 25.9% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: rx=118, pool=True, err=SF:demo.txt:73: Type mismatch (Expected Vector, got nil) in function create, writes=2972, ping=2, jobs=0
### Run 6 · run · 23:31:02
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo_clean.json --story scores/sfcore/story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `120 server holograms, expected 0`
- CPU server: peak 25.8% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: rig=10, ping=2, jobs=0, pend=0, holos=120, built=120
### Run 7 · run · 23:31:03
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md -d 6`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 26.5% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: pool=True, rig=10, ping=2, jobs=0, err=SF:demo.txt:73: Type mismatch (Expected Vector, got nil) in function create, holos=120
- frames: /tmp/sfsim/demo.txt/sheet.png
### Run 8 · run · 23:31:09
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo_clean.json --story scores/sfcore/story.md --no-frames --json`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `120 server holograms, expected 0`
- CPU server: peak 33.5% of quota
- CPU client:Owner: peak 0.3% of quota
- CPU client:Player2: peak 0.4% of quota
- probes: rx=118, writes=2974, pool=True, rig=10, ping=2, jobs=0
### Run 9 · run · 23:31:14
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo_clean.json --story scores/sfcore/story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `120 server holograms, expected 0`
- CPU server: peak 36.7% of quota
- CPU client:Owner: peak 0.3% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: writes=2974, jobs=0, pend=0, built=120, err=SF:demo.txt:73: Type mismatch (Expected Vector, got nil) in function create, rx=118
### Run 10 · run · 23:31:20
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo_clean.json --story scores/sfcore/story.md --no-frames`
- RESULT **FAIL** · errors 0 · warnings 0 · expect FAIL
- expect fail: `120 server holograms, expected 0`
- CPU server: peak 26.4% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: rig=10, ping=2, jobs=0, pend=0, built=120, writes=2974
### Run 11 · run · 23:31:27
`sfsim.py run chips/sfcore/demo.txt -s /tmp/claude-0/s/180204847434/scratchpad/t.json --story scores/sfcore/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 25.9% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: pend=0, built=120, rx=118, pool=True, writes=2014, rig=10
### Run 12 · run · 23:31:35
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo_clean.json --story scores/sfcore/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 26.2% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: pend=0, holos=0, built=120, rx=118, writes=2012, pool=True
### Run 13 · run · 23:31:36
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 29.9% of quota
- CPU client:Owner: peak 0.3% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: rig=10, ping=2, jobs=0, pend=0, holos=120, built=120
### Run 14 · opt · 23:31:50
`sfsim.py opt chips/sfcore/demo.txt -s scores/sfcore/tune.json --param jobFrac=0.05:0.6 --param spawnPerTick=1:8 --budget 300 --top 4 --story scores/sfcore/story.md --no-frames`
- 301 variants in 6.99s · feasible 299/301 · method random+evolution (14 generations)
- best: score=65.74 cpu=19.5% | jobFrac=0.1458 spawnPerTick=1
### Run 15 · run · 23:31:57
`sfsim.py run chips/sfcore/demo.txt -s scores/sfcore/demo.json --story scores/sfcore/story.md --no-frames`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 21.9% of quota
- CPU client:Owner: peak 0.2% of quota
- CPU client:Player2: peak 0.3% of quota
- probes: ping=2, err=SF:demo.txt:73: Type mismatch (Expected Vector, got nil) in function create, jobs=0, pend=0, built=120, holos=120
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
<!-- WRITE: The hand-off in the AGI's voice: what it delivers, what stayed unverified, what it asks the user
to check in game, and one distilled principle it will reuse next time. 40+ words. -->
