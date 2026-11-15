# sfsim fidelity scorecard

Reference: local GMod server (`~/gmodds`), StarfallEx de7b8e1 (2026-11-08), GMod 2026.09.17, gm_flatgrass, 66.7 tick.
Public server (measured 2026-11-15 with limits_probe): limits = StarfallEx defaults, map gm_flatgrass, 66.7 tick — same as the local server.
Still not pinned: StarfallEx version; public server addons (it runs at least a Custom Chat addon).

| Area | Status | Evidence | Next |
|---|---|---|---|
| sf_* limits, map, tick | **match (measured on public server)** | limits_probe SFLIMITS line = local server | — |
| Model bounds | **real data** (6614 models) | gdtest: oildrum 29x29x45.56 sim = game | — |
| Model mass / surface material | **real data** (5465 models) | gdtest: oildrum 30 kg sim = game | — |
| Bones | **real data** (838 models) | gdtest: gman_high 70 bones, head = 6, sim = game | bone positions still approximate |
| Invalid model (server holo/prop) | **errors like SF** | gdtest | — |
| Asset names (material/sound/model) | **warns** `ASSET ...` | gdtest | particles/effects not checked yet |
| pcall error value | GAP | game returns SF error table, sim returns string | fix in core |
| Map geometry (gm_flatgrass) | **real mesh, opt-in** `world.map` | map_probe on public server: 324/324 ground, 16/16 walls | map entities, static props |
| Gravity, drag, speed cap, friction (per surface), landing friction | **calibrated** | fidelity/physics.md | rotation/tipping still approximate |
| Prop→NPC impact damage | **Source rule, calibrated** | impact_probe: 6/8 exact, 8/8 within one step | player damage table |
| Entity:setVelocity on props | **matches game (no effect + warning)** | physics_probe | — |
| physenv library | **real values** | physics_probe | — |
| Chip spawn height | harness only | test harness places chips 4 u up; a placed chip sits on the ground (sim uses real sfchip bounds) | — |
| CPU per function | partial (chips/sfsim_fixes) | — | step 5 |
| NPC AI, effect visuals | approximate by design | — | check in game |

Trace masks: brush-only masks skip players/NPCs, hit props (measured).

Refresh data: `~/gmodds/cmd.sh "sfsim_dump_sv all"` then `python3 sfsim-iterate/scripts/sfsim.py import-dump`.
