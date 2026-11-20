# The Drop-in Library

> Writer's sim for: `chips/sfsound/main.txt` · started 2026-11-20 16:24
> Narrator: the AGI doing the work. First person, past tense. Only facts it could know at that moment.
> Guide: references/writers-sim.md

## 1. Request
<!-- Phase 0 (initial state) + Phase 1 (anomaly detection). -->
**User's words:** I would rather have it automated on your end and converted into any sf projects that require sound. key thing is helping you get grasp on requested sound example going for more accuretly

The user asked for the conversion to run on my side and to land in any SF project that needs sound, with better accuracy on each requested sample. chips/sfsynth_srv was a standalone player with chat and wire controls. The gap: no reusable module existed, and a single dB score hid errors I could not hear. A report image of the original next to each engine would let me see onset, pitch track and texture errors.

## 2. Plan
<!-- Phase 2 (boundary / self-model) + Phase 3 (goal refinement under resource pressure). -->
Known: the server engine works (replay matched the predictions). Plan: lib/sfsound.txt is the same engine as a require-able server module with play/stop/stopAll/list/has/length and an ent option; tools/sfsound/sfsound.py runs every engine, keeps the best, installs the lib and patch into a project and writes a spectrogram report. Unknown: whether --@includedir inside a required module resolves its patches; the first sim run answers that. Budget: 1200 us public quota, 16 synth voices. A failed print of the patch list proves the include plan wrong.

## 3. Simulation
<!-- Phase 4 (counterfactual simulation and principle extraction). Run entries below are written by sfsim
from the real report; never edit the numbers. Add narration between entries: what the AGI expected, what
happened, what it changed. -->
<!-- SFSIM RUN LOG (auto) -->
### Run 1 · run · 16:24:38
`sfsim.py run chips/sfsound/main.txt -s chips/sfsound/scen.json --no-frames --story chips/sfsound/story.md`
- RESULT **FAIL** · errors 1 · warnings 0 · expect FAIL
- error: `SF:main.txt:18: Regex is too complex! 4 ext search length too long (70 max)`
- expect fail: `errors 1 > max_errors 0`
- expect fail: `no print containing 'unknown patch 'nothere''`
- CPU server: peak 1.6% of quota
- CPU client:Owner: peak 0% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: sound.exists
### Run 2 · run · 16:26:47
`sfsim.py run chips/sfsound/main.txt -s chips/sfsound/scen.json --no-frames --story chips/sfsound/story.md`
- RESULT **PASS** · errors 0 · warnings 0 · expect PASS
- CPU server: peak 1.7% of quota
- CPU client:Owner: peak 0% of quota
- CPU client:Player2: peak 0% of quota
- not simulated: sound.exists
<!-- /SFSIM RUN LOG -->

## 4. Final product
<!-- Phase 5 (communicative extension) + terminal insight. -->
I delivered chips/sfsound: lib/sfsound.txt is the server engine as a require-able module (play/stop/stopAll/list/has/length, ent and level options), and main.txt shows the two-line integration. tools/sfsound/sfsound.py converts a sample with every available engine, keeps the best, installs the lib and patch into a project and writes a spectrogram report. On the laser sample the report showed the upper sweep above 4.4 kHz replaced by broadband noise for 0.2 s, which the 2.34 dB score did not reveal. A mock replay of the library gave bell 1.01 dB (pipeline predicted 0.90). The repo sim caught a crash in the demo chat parser: the pattern ^!snd (%w+)%s*(-?%d*) exceeded SF's regex limit; I replaced it with a %S+ word split. Unverified: real HL2 sounds for mosaic (needs the user's game files) and server network load from sndlib patches. In-game checks: !snd laser, a second player hears it, unknown names print a warning.

**Insight:** Look at the spectrogram before trusting a single dB number; the picture names the fix.

**Product facts (written by sfsim):**
- `chips/sfsound/main.txt` · 895 bytes · sha256 796370298a742e4f
- install path: `garrysmod/data/starfall/sfsound/main.txt`
- runs logged: 2 · last result: PASS
- closed: 2026-11-20 16:27
