# Physics calibration (2026-11-15)

Reference: local server, gm_flatgrass, 66.7 tick. Probes: `chips/fidelity_probes/physics_probe.txt`, `impact_probe.txt`.
Run in game: `python3 ~/gmodds/sftest.py <probe> --seconds 6`. Run in sim: `sfsim.py run <probe> -d 5 --no-story`.

| Quantity | GMod (measured) | sfsim before | sfsim now |
|---|---|---|---|
| Gravity | 600 | 600 | 600 (exact match per tick) |
| physenv | MaxVelocity 4000, MaxAngVel 7272.7, air density 2 | stubs (0) | real values |
| Speed cap | 4000 u/s (magnitude) | none | clamp 4000 |
| Air drag | dv/dt = -k v², k = 1.62e-5 · projected area / mass (cube 5.9e-4, barrel 7.0e-4) | 1%/s linear | fitted; fall within 0.5 u/s, barrel within 1.3% |
| Sliding friction | constant decel; mu = friction(prop surface) × friction(ground), e.g. tile 0.8 × default 0.8 = 0.64 (measured 0.63) | exponential 6/s | min(1, product) of real surface values (127 surfaces dumped). User's game stop distance: tile 388 / sim 392, ice 902 / 901, glass 545 / 552, rubber 270 / 279 (all within 3.2%) |
| Entity:setVelocity on a prop | **no effect** | moved the prop | no effect + warning; PhysObj:setVelocity works |
| Prop→NPC impact damage | Source step table 5/10/50/100/500 (zombie mass 100) | 0.5·m·v²/75000 (10–50× too high) | Source rule, c=0.8; 8/8 lanes within one step, 6/8 exact |

Impact lanes (crate 30 kg, cube 64 kg, zombie mass 100). Run 1: local server. Run 2: user's game, most likely singleplayer (same results within one step):

| Throw | Game run 1 | Game run 2 | sfsim now |
|---|---|---|---|
| crate 300 | 0 | 0 | 0 |
| crate 500 | 0 | 0 | 0 |
| crate 800 | 5 | 5 | 5 |
| crate 1200 | 15 (5+10) | 15 (5+10) | 10 |
| crate 2000 | 110 (100+10) | 150 (100+50) | 100 |
| cube 300 | 0 | 0 | 0 |
| cube 500 | 5 | 0 | 5 |
| cube 800 | miss | 10 (5+5) | 10 |

Game damage changes by up to one table step between runs (a hit splits into 1 or 2 contact events).
sfsim is within one step of every game result. Plan chips with a margin of one step.

Combined friction is capped at 1.0 (user's game: phx_rubbertire2 5 x 0.8 slid with mu 0.98, no tipping).
Physics probe in the user's game (2026-11-15): fall, drag, speed cap identical to the local server.

Still approximate: rotation and tipping (barrel lands on its side in game, flat in sim), bounce on landing,
props hitting each other, multi-event hits. Tunable in a scenario: `world.drag_c`, `world.friction`, `world.maxvel`, `world.gravity`.
