# The Server Mosaic

> Writer's sim for: `chips/sfsynth_srv/main.txt` · started 2026-11-20 16:24
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** is there  way to mesh the sounds to match to match sample sound into sf projects like gman aceseded for quicker integration. Only reason for this is that all players can hear the sounds without permisions if we mesh current audiofiles already present in game

The user wanted every player to hear the sounds with no permission prompts, and asked to mesh existing game sounds into the sample, like the G-Man clips used in chips/gman. chips/sfsynth_sl created sounds on each client. The gap: server-side emitSound and sound.create network to all players without client permissions, and a mosaic tool must choose stock files, pitches, onsets and cut-off times that sum to the target. I had no real game sound files in the workspace.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
Known: Entity:emitSound(path, level, pitch, volume) sets pitch from the first sample; Entity:stopSound(path) stops every copy of that path, so the matcher forbids same-path overlap. Unknown: the real HL2 library; I tested against a stand-in corpus of 400 generated sounds packed into a VPK (tools/sfsound/make_corpus.py). Budget: public server quota 1200 us, emit burst limit, 12 concurrent mosaic sounds. Goals: 1) 0 errors on the public profile and real map; 2) replayed server log equals the matcher's predicted score; 3) chat, wire, stop and info commands work. The demo_hl2 patch is hand-written and only proves the paths in game.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 16:24:36
`sfsim.py run chips/sfsynth_srv/main.txt -s chips/sfsynth_srv/scen.json --no-frames --story chips/sfsynth_srv/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 2% of quota
- CPU client:Owner: peak 0% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: Entity:emitSound (audio), sound.exists
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered chips/sfsynth_srv: realm server only, so all players hear it with no permission prompts. It plays "mosaic" patches (emitSound/stopSound of stock files) and "sndlib" patches (server-side synth voices). On the stand-in corpus the replayed server log matched the matcher's predictions: voice-like target 5.00 dB (predicted 5.09), kick 2.91 (2.91), snare 5.17 (5.16), bell 5.71 (5.70). Server synth replays: bell 1.00 dB, kick 1.99, pluck 2.44, laser 2.77, snare 3.29. Unverified: every real HL2 path, including the hand-written demo_hl2 (buttons/button14.wav, vo/gman_misc/gman_riseshine.wav), and the emit burst limit under spam. In-game checks: !syn demo_hl2, a second player confirms hearing it, !syn info after spamming shows skipped emits.

**Insight:** stopSound acts on every copy of a path, so a mosaic matcher must treat same-path overlap as a hard constraint, not a cost.

**Product facts (written by sfsim):**
- `chips/sfsynth_srv/main.txt` · 11925 bytes · sha256 6fa71c8b6376de41
- install path: `garrysmod/data/starfall/sfsynth_srv/main.txt`
- runs logged: 1 · last result: PASS
- closed: 2026-11-20 16:27
