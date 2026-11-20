# sfsound: sample -> StarfallEx sound

Converts an audio sample into a patch that the `chips/sfsound/lib/sfsound.txt` library plays server-side.
It uses only sounds that ship with the game, so every player hears it with no permission prompts.

```
python tools/sfsound/sfsound.py convert sample.wav --name zap --project chips/<project> [--index hl2.idx.npz]
```
- Installs `chips/<project>/lib/sfsound.txt` and `lib/sfsound_patches/zap.txt`.
- Writes `sfsound_reports/zap.png` (spectrograms of the original vs each engine, plus loudness envelopes)
  and `zap_ab.wav` (original, pause, result).
- In the chip (realm: server): `local SFSound = require("lib/sfsound.txt")`, then
  `SFSound.play("zap", { ent = e, semis = 0, vol = 1 })`. The entry file needs `--@include lib/sfsound.txt`.

Requires Python 3, numpy, scipy, matplotlib and ffmpeg.

| File | Purpose |
|---|---|
| `sfsound.py` | One-step converter: runs the engines, picks the best, installs into a project, writes the report |
| `sfsynth_sndlib.py` | sndlib engine: up to 14 sine partials + 3 noise layers on stock `synth/*.wav` |
| `sfsynth_mosaic.py` | mosaic engine: `index` game sounds, `match` a sample to timed stock sounds |
| `vpk_sounds.py` | Extracts `sound/` files from game VPKs or folders for indexing |
| `sfsynth_analyze.py` | Resynthesis/PCM analyzer for `chips/sfsynth` (temp .wav + bass version) |
| `lua_render.lua` | LuaJIT harness: renders a `chips/sfsynth` patch with the chip's own core |
| `replay.py`, `replay_srv.py` | Rebuild audio from a mock chip's logged sound commands (proof tool) |
| `make_tests.py`, `make_corpus.py` | Generate the test samples and the 400-file stand-in corpus (not real game sounds) |

## Engines
- **sndlib** is always available. It works best for tones, sweeps and hits. Sines stop at ~4.4 kHz;
  energy above that becomes noise.
- **mosaic** needs an index of the game's sounds. It works best for voices and complex sounds. Pitch steps
  are ~2 semitones, and every sound starts at its beginning.

Measured results (stand-in data and generated samples, not in game) are in each chip's `story.md`.
