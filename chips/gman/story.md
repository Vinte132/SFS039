# The Gman Run

> Writer's sim for: `gman.txt` · started 2026-11-15 02:45
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** Upgrade G-Man Ascendant: replace effects into actual good textures and realism and overall upgrade to everything, and make sure props on zombies NPCs work, it's hit and miss at times

The request came from the orchestrator with spec specs/gman.md, built on the user's words about G-Man Ascendant v5, a 2,339 line chip in chips/gman/gman.txt. The user plays on a public server, NPC Zombies Vs. Players, where the zombies belong to the gamemode, and all three attacks miss at times. They also pasted an error log: a calcview crash at trace.lua:75 and a callback crash at line 218, both right after another player left. My model of the chip had a cached player list that never learns about disconnects, and no model of prop protection on world-owned NPCs. The patched sfsim now has both, so the scores written against it are the first honest measurement.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
What I know: the API index covers every call I plan to use, and sfsim reproduces the leave crash and prop protection exactly. What I cannot know: how particle and effect materials look, since sfsim only checks that those calls do not error and respect limits, and how the real server's prop protection words its refusals. Budgets: CPU peak under 50 percent, hologram count no higher than v5, props bounded by prop.canSpawn. Goals in order: stop the crashes, make hits register, deliver blocked NPC hits only through visible owned props aimed at NPCs and never players, then replace the flat effects. First experiment: run every score on the unchanged v5 chip; if the baselines differ from the numbers in the spec, my reading of the scores is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
<!-- WRITE: The hand-off in the AGI's voice: what it delivers, what stayed unverified, what it asks the user
to check in game, and one distilled principle it will reuse next time. 40+ words. -->
