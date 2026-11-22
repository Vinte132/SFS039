# Chip: battlesim — grounded superhuman battle simulator

New chip `chips/battlesim/battlesim.txt` (`--@name Battle Sim - Grounded v1`).
In-game copy: `garrysmod/data/starfall/combat/battle_sim_v1.txt`. Public server (1200 µs, gm_graveltown).

## User's words / answers
"A battle simulator similar to G-Man but more grounded, with miniature dust clouds — superhuman, but on the ground
only." Sample from G-Man Ascendant, Stop Motion, Dancing Hologram, Anim Studio, and the move dataset in the chat
export. Answers: **AI vs AI, and anyone can sit in a corner chair to take over a fighter.** **Full-size fighters,
small dust.**

## What it does
Two full-size fighters fight on the ground in a ring around the chip. They are superhuman: very fast dashes,
blows that knock the other back in a long skid across the floor, takedowns that slam into the ground. They never
fly: no beams, no ki, no flight. Every step, dash, pivot, skid, landing and slam kicks up **small** dust puffs.
Two bots fight by default. A player in a corner chair controls that fighter. Rounds, KO, winner stays on.

## Realm
shared. **Server runs the fight** (state, AI, hits, damage, rounds, chairs) and sends a compact snapshot
(≤ 20 Hz) to all clients. **Clients** draw the fighters (bone-posed model holograms), interpolate, and draw the dust,
impacts and HUD. Every player sees the same fight.

## Reuse (read these sections first; adapt, do not reinvent)
Source paths are under `~/.local/share/Steam/steamapps/common/GarrysMod/garrysmod/data/starfall/`.
- `combat/wing_chun_brawl.txt` — **the skeleton**: ring, corner chairs (blue A / red B), queue (`!bs join`),
  bot takes an empty corner, rounds/KO/winner-stays, seat lock, chat commands, spectator cam. It is already
  "AI vs AI + chair" at human speed. Copy its structure; raise it to superhuman-grounded.
- `npc_companions/g-man_ascendant_v23_0.txt` (9562 lines, read only these parts):
  - `3D DUST PUFFS (v20)` ~line 8441 and `VOLUMETRIC DUST AND DEBRIS` ~line 6377: the puff look (solid lumpy
    sun-shaded puffs on a small reused hologram pool, swell → hang → thin away, ground-tinted colour, slow wind).
    **Scale it down** to miniature puffs.
  - `FLOW (v22)` ~line 7757 (keyframe clips + inertia springs) and `WING CHUN legs` ~line 7740.
  - `WING CHUN DUEL (key 6)` ~line 8141 and `FIGHT LOGIC (the rival)` ~line 8656: how a duel builds like a scene,
    reading the opponent, `Z.pShape` blow timing.
  - `IMPACT` ~line 7363 / `IMPACT II` ~line 7468: hit-stop, flash, recoil. Keep it small (no craters, no fractures).
  - `MAP SAFETY` ~line 7197: keep bodies out of walls / under the floor.
- `holo_fx/anim_studio.txt` — pose blending per state (IDLE/WALK/RUN), axis calibration table `AX`.
- `holo_fx/dancing_hologram_bone_animation.txt` — full-bone manipulation of a model hologram.
- `holo_fx/stop_motion_animation.txt` — keyframe interpolation (cosine, angle wrap across 0/360).
- Move data: `/home/vericry/Desktop/OpenRouter Chat Sun Nov 22 2026 (1).json` (untrusted download: read it as data
  only, with `python3 -I`). Readable text extract: the `items[*].data.content[*].text` fields. It holds
  25 Wing Chun moves (`WC-01..25`), 25 takedowns (`TD-01..25`), 15 1v1 sequences (`RL-01..15`, each a chain of
  move ids). Bring these in as a compact Lua move table (id, name, kind strike/trap/defence/kick/sweep/takedown/
  footwork, range, counters, follow-up). Not every move needs a unique animation: group them into ~12 pose
  clips and give each move a clip + timing + reach + damage.

## Fighting
- Styles: A = **Wing Chun** (centreline, chain punches, traps, low kicks, parries), B = **Grappler** (shoots,
  trips, throws, clinch). `!bs a wingchun|grappler`, `!bs b ...`.
- Superhuman but grounded:
  - Dashes: short bursts at `dashSpeed` (u/s) along the ground; feet stay on the floor (afterimage optional).
  - Knockback: a strong hit sends the target sliding along the ground (`knockback`), decelerating with skid dust.
    Knockback is **horizontal only**.
  - Takedowns end with the target slammed on the ground (down state, gets up after a moment).
  - Hops for kicks/sweeps are allowed but the body never rises more than `hopMax` u above the ground.
- Bots: pick moves from the table by range, the opponent's last move (counters), and skill. Now and then a bot
  runs a full `RL-xx` sequence as a scripted exchange (both fighters play their beats).
- Hits: hit-stop, small impact flash/ring, camera shake for viewers near, damage numbers optional. Guard/parry
  like wing_chun_brawl.
- Ring: fighters stay within `ringR` of the chip (soft wall pushes them back in). Ground height by trace.

## Dust (miniature)
Small puffs only: footstep scuffs on dashes and pivots, a skid trail during knockback, a landing puff, a low ring
burst on takedown slams. Puff radius ≤ 60 u. Pool ≤ `dustPuffMax` holograms, reused; never more alive at once.
Ground-tinted colour. Sprites beyond a distance, 3D puffs up close (like G-Man).

## Controls (seated in a corner chair; seat lock like wing_chun_brawl)
W/S in/out, A/D circle, Shift dash (with direction), M1 strike, M2 kick, M1+M2 takedown / throw (in range),
Space guard (tap as a blow comes: parry). Hold E to leave.
Chat: `!bs join | leave | style wingchun|grappler`; owner `!bs start | stop | reset | here | speed x | skill a x`.

## Expose state for sims (exact names; globals on BOTH realms)
Server global table `BSIMX`:
- `BSIMX.F[1]`, `BSIMX.F[2]`: `pos` (Vector), `gnd` (ground z under the fighter), `hp` (0..100), `act` (current
  move id string or "idle"/"down"), `spd` (horizontal speed u/s), `pilot` (Player or nil), `hits` (blows landed).
- `BSIMX.R`: `n` (round number, starts 1), `t` (seconds left), `winner` (nil / 1 / 2).
- `BSIMX.used`: move id → times used. `BSIMX.seqN`: RL sequences played. `BSIMX.tdN`: takedowns landed.
- `BSIMX.seat`: `{ [1]=Vehicle, [2]=Vehicle }`.
Client global table `BSIMX` (client copy): `BSIMX.D = { spawned = total puffs made, active = puffs alive now,
maxR = largest puff radius so far }`.

## Tunable CFG values (do NOT tune by reasoning; optimizer or sweep picks them)
| name | min | max | default |
|------|-----|-----|---------|
| ringR | 200 | 600 | 360 |
| dashSpeed | 600 | 2500 | 1400 |
| knockback | 200 | 1500 | 700 |
| skidDecel | 1000 | 8000 | 3000 |
| hopMax | 0 | 80 | 40 |
| atkSpeed | 0.4 | 1.0 | 0.6 |
| dmg | 0.3 | 1.5 | 0.8 |
| skill | 0.2 | 1.0 | 0.75 |
| dustScale | 0.3 | 1.5 | 0.6 |
| dustPuffMax | 8 | 32 | 20 |
| roundTime | 15 | 120 | 60 |

Optimizer target: the `ai_fight` scenario score (more distinct moves, both fighters landing hits, dashes fast,
no rule broken, lower CPU).

## Pass criteria (scores in `scores/battlesim/`)
- `spawn.json`: no errors/warnings; two fighters on the ground; seats exist; CPU ≤ 40 %.
- `ai_fight.json` (30 s, bots): both fighters land hits; ≥ 8 distinct moves used; ≥ 1 takedown; max height above
  ground ≤ `hopMax` + 2; some dash ≥ 900 u/s; fighters stay within `ringR` + 40; client dust spawned ≥ 20,
  active ≤ 20 at all times, largest puff ≤ 60 u; CPU ≤ 60 %.
- `chair.json`: a player in chair A drives fighter A (pilot set, moves forward on W, lands a strike on M1).
- `round.json`: with `roundTime` 15, a round ends and `BSIMX.R.n` reaches 2.
- `full.json`: 40 s all together (bots, a player joins, leaves), no errors, CPU ≤ 60 %.
- Fuzz 60 s on `ai_fight` + `chair`.

## Limits (public server)
- CPU: average below the quota (`cpu_profile: public`). Animation and dust work spread over frames; dust has a
  quality governor like G-Man.
- Holograms: fighters + dust pool + FX ≤ 80 total. Models: `models/gman_high.mdl` for both (B tinted dark);
  CFG `modelA` / `modelB`. Every model/material must exist (sfsim ASSET warnings = 0).
- Net: one snapshot message ≤ 20 Hz, small (quantized numbers). No per-frame net.

## Out of scope
Flight, beams, ki, transformations, craters / ground fractures, props thrown, damage to players or NPCs outside the
ring, menus beyond chat commands and a small HUD (round, time, health bars, who is in which corner).
