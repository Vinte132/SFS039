# sfsim fidelity scorecard

Reference: local GMod server (`~/gmodds`), StarfallEx a631274 (2026-11-14, same as the public server), gm_flatgrass, 66.7 tick.
User's game (probe runs 2026-11-15, most likely singleplayer — not the public server): limits = defaults, gm_flatgrass, 66.7 tick, same as the local server.
Public server (limits_probe + map_probe, 2026-11-15): **server CPU quota 1200 µs** (set by the user; probe measured 1500 µs), **gm_graveltown**, tick 66 (0.01515 s), other limits = defaults. Public server: **branch live, StarfallEx a631274** (limits_probe 2026-11-15). Local servers pinned to the same commit (`git checkout -B public-a631274 a631274` in addons/starfallex); sfsim API rebuilt from it.

| Area | Status | Evidence | Next |
|---|---|---|---|
| sf_* limits, map, tick | **public measured**: quota 1200 µs (user setting; probe saw 1500), gm_graveltown, 66 tick → `cpu_profile: public` | limits_probe | — |
| Model bounds | **real data** (6614 models) | gdtest: oildrum 29x29x45.56 sim = game | — |
| Model mass / surface material | **real data** (5465 models) | gdtest: oildrum 30 kg sim = game | — |
| Bones | **real data** (838 models) | gdtest: gman_high 70 bones, head = 6, sim = game | bone positions still approximate |
| Invalid model (server holo/prop) | **errors like SF** | gdtest | — |
| Asset names (material/sound/model) | **warns** `ASSET ...` | gdtest | particles/effects not checked yet |
| string / math / table libraries | **real GMod + SF code** | stdlib_probe 70/70 (pairs order aside) | — |
| net library (a631274 checks, ~8000-byte limit) | **matches game** | net_probe 19/19 | — |
| Type-error text, regex checks on string methods | **matches game** | net_probe, rx checks | — |
| pcall / error values, SF: chunk names | **matches game** | errors_probe 15/15 | — |
| Entity removal timing | **matches game** (valid until end of tick) | errors_probe | — |
| Map geometry (gm_graveltown, public) | **real mesh + terrain + static props + brush entities** | map_probe on public server: 319/324 ground, 16/16 walls | doors move (static in sim) |
| Map geometry (gm_flatgrass) | **real mesh, opt-in** `world.map` | map_probe in user's game: 324/324 ground, 16/16 walls | map entities, static props |
| Gravity, drag, speed cap, friction (per surface), landing friction | **calibrated** | fidelity/physics.md | rotation/tipping still approximate |
| Prop→NPC impact damage | **Source rule, calibrated** | impact_probe: 6/8 exact, 8/8 within one step | player damage table |
| Entity:setVelocity on props | **matches game (no effect + warning)** | physics_probe | — |
| physenv library | **real values** | physics_probe | — |
| Chip spawn height | harness only | test harness places chips 4 u up; a placed chip sits on the ground (sim uses real sfchip bounds) | — |
| CPU per function | **calibrated profiles** (dedicated=live, x64, singleplayer; public = quota/tick + live costs until its branch is known) | fidelity/cpu.md: space_sphere 9.8 % vs 8.3 % | public-server profile (needs one probe run) |
| NPC AI, effect visuals | approximate by design | — | check in game |

Trace masks: brush-only masks skip players/NPCs, hit props (measured).

Refresh data: `~/gmodds/cmd.sh "sfsim_dump_sv all"` then `python3 sfsim-iterate/scripts/sfsim.py import-dump`.
