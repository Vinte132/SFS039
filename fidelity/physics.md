# Physics calibration (2026-11-15)

Reference: local server, gm_flatgrass, 66.7 tick. Probes: `chips/fidelity_probes/physics_probe.txt`, `impact_probe.txt`.
Run in game: `python3 ~/gmodds/sftest.py <probe> --seconds 6`. Run in sim: `sfsim.py run <probe> -d 5 --no-story`.

| Quantity | GMod (measured) | sfsim before | sfsim now |
|---|---|---|---|
| Gravity | 600 | 600 | 600 (exact match per tick) |
| physenv | MaxVelocity 4000, MaxAngVel 7272.7, air density 2 | stubs (0) | real values |
| Speed cap | 4000 u/s (magnitude) | none | clamp 4000 |
| Air drag | dv/dt = -k v², k = 1.62e-5 · projected area / mass (cube 5.9e-4, barrel 7.0e-4) | 1%/s linear | fitted; fall within 0.5 u/s, barrel within 1.3% |
| Sliding friction | constant decel; mu = friction(prop surface) × friction(ground), e.g. tile 0.8 × default 0.8 = 0.64 (measured 0.63) | exponential 6/s | product of real surface values (127 surfaces dumped); tile, gmod_ice, combine_glass within 1% over 0.9 s |
| Entity:setVelocity on a prop | **no effect** | moved the prop | no effect + warning; PhysObj:setVelocity works |
| Prop→NPC impact damage | Source step table 5/10/50/100/500 (zombie mass 100) | 0.5·m·v²/75000 (10–50× too high) | Source rule, c=0.8; 8/8 lanes within one step, 6/8 exact |

Impact lanes (crate 30 kg, cube 64 kg, zombie):

| Throw | Game damage | sfsim now |
|---|---|---|
| crate 300 / 500 | 0 / 0 | 0 / 0 |
| crate 800 | 5 | 5 |
| crate 1200 | 15 (5+10, two contact events) | 10 |
| crate 2000 | 110 (100+10) | 100 |
| cube 300 / 500 | 0 / 5 | 0 / 5 |

Friction model confirmed by reading Gmod-vphysics (Bullet port: friction = product of both surfaces; its drag is linear,
but real GMod drag measured quadratic, so its drag formula was not used).

Still approximate: high friction (mu > ~1, e.g. phx_rubbertire2) makes a box tip and tumble in game (travels 309 u), sfsim stops it (100 u); rotation and tipping (barrel lands on its side in game, flat in sim), bounce on landing,
props hitting each other, multi-event hits. Tunable in a scenario: `world.drag_c`, `world.friction`, `world.maxvel`, `world.gravity`.
