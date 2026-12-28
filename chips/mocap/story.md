# The Mocap Run

> Writer's sim for: `chips/mocap/mocap.txt` · started 2026-11-19 19:32
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** so you can run playback chip in sim to fine tune animations automatically ... send this to my github and integrate

The user had uploaded toyxyz_RGBMocap-main.zip, an MIT Windows app that turns video into a 22-joint BVH (Y-up, cm, ZXY channels, written by mocap/export.py write_bvh). They asked whether sfsim could tune animations automatically, then told me to put the work in their repo and integrate it. The repo StarfallExA-I had chips for gman, talon and cathedral, and nothing that read motion data. The gap: no path from a BVH file to a Starfall chip, and no way to test playback without GMod. No real BVH existed yet: their RTX laptop was still being set up.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
What I could prove: hologram transforms and the CPU formula are exact in sfsim; model posing is stored, not posed, so I kept to box holograms. Budget: public server quota 1200 us, 21 bones, no net. Server-side bone manipulation is rate-limited, so the chip runs client-only. Goals, ranked: playback that follows the clip within 1 u, no floor clipping, CPU under 50 %. Tuning moved offline into bvh2sf.py, where smoothing can be centered and costs no chip CPU. The test clip is synthetic, made in RGB MoCap's exact format with video-like jitter (1.5 deg, 5 mm). First run: scores/mocap/play.json on gm_graveltown. If any bone center sits more than 1 u from the recomputed clip midpoint, my index math is wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 19:32:35
`sfsim.py run chips/mocap/mocap.txt -s scores/mocap/play.json --story chips/mocap/story.md`
- RESULT **FAIL** · errors 0 · warnings 1 · expect FAIL
- expect fail: `warnings 1 > 0`
- expect fail: `assert failed: #holos_cl == 21`
- expect fail: `assert failed: maxv(track.holos) == 21`
- CPU server: peak 0% of quota
- CPU client:Owner: peak 1.8% of quota
- CPU client:Player2: peak 5.2% of quota
- probes: fps=ERR: expr:1: attempt to index field 'clip' (a nil value), clip_t=1.00833, holos=42, frames=ERR: expr:1: attempt to index field 'clip' (a nil value)
- frames: /tmp/sfsim/mocap.txt/sheet.png
I had predicted 21 client holograms. The run counted 42, and every clip probe failed with a nil `clip`. Two causes, both mine. holos_cl lists the holograms of every client, owner first, so two players make 42. And `clip` was a top-level local that no hook used, so sfsim could not reach it; I hung it on MOCAPX next to the bones.

### Run 2 · run · 19:32:59
`sfsim.py run chips/mocap/mocap.txt -s scores/mocap/play.json --story chips/mocap/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 0% of quota
- CPU client:Owner: peak 2.2% of quota
- CPU client:Player2: peak 7.7% of quota
- probes: clip_t=1.00833, holos_all_clients=42, frames=96, fps=24
- frames: /tmp/sfsim/mocap.txt/sheet.png
<!-- /SFSIM RUN LOG -->

Run 2 passed with every bone center within 1 u of the clip midpoint I recomputed from the raw data. To prove that assert could fail, I copied the chip with interpolation off (`w = 0`). The copy failed the 1 u assert, so the check measures something real. The bundled file passed the same scenario.

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered bvh2sf.py, the client-only chip mocap.txt, one baked test clip and bundles/mocap.txt. The clip is synthetic. On it, smoothing k=2 cut jitter from 1.556 to 0.286 u/frame^2 and auto fps picked 24 at a 1.5 u tolerance. A real RGB MoCap clip needs its own fps and smoothing pass. Unverified until the game: chip size and load time on the live server, how it looks next to real players, and the walk leaving the chip by 229 u before it loops. I need one real BVH and the exact error text if the paste fails.

Terminal insight: when a scenario counts client holograms, multiply by the player count, because holos_cl holds every client's holograms.

**Product facts (written by sfsim):**
- `chips/mocap/mocap.txt` · 2857 bytes · sha256 dc7c691005ed1412
- install path: `garrysmod/data/starfall/mocap.txt`
- runs logged: 2 · last result: PASS
- closed: 2026-11-19 19:33
