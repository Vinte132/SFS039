# CPU calibration (2026-11-15)

Probe: `chips/fidelity_probes/cpu_probe.txt` (35 functions + spawn costs; safe on public servers, no admin).
Profiles: `sfsim.py cpu-profile <name> <probe output> [--quota us]` → `engine/gamedata/cpu_<name>.json`.
Scenario: `"cpu_profile": "dedicated"` (default), `"singleplayer"`, or `false` (old behaviour).

Model: chip CPU = sim Lua time × lua_scale + per-call charge for measured engine functions
(charge = game cost − lua_scale × sim cost, so every measured function costs what it costs in game).

| Profile | Source | lua_scale |
|---|---|---|
| dedicated | local dedicated server (`fidelity/data/cpu_dedicated_local.txt`) | 6.757 |
| singleplayer | user's game, singleplayer (`fidelity/data/cpu_singleplayer.txt`) | 17.532 |

Game cost per call (µs):

| Function | dedicated | singleplayer |
|---|---|---|
| lua_closure_call | 0.45 | 0.43 |
| math_sin | 0.28 | 0.39 |
| Vector_new | 0.47 | 1.42 |
| Vector_add | 0.21 | 0.80 |
| Entity_getPos | 0.42 | 2.64 |
| Holo_setPos | 2.95 | 17.25 |
| Holo_setColor | 7.26 | 22.37 |
| trace_line | 12.90 | 12.26 |
| find_inSphere | 34.50 | 58.31 |
| json_encode | 12.10 | 120.16 |
| prop_create | 491.75 | nan |
| holo_create | 145.93 | nan |

Singleplayer costs 2–10× more than the dedicated server. CPU % is only meaningful for the environment it was
measured in: measure the public server with the probe and build a `public` profile (user reports its quota may be 1200 µs).

Validation (server CPU peak, 10 s, chips not used for fitting, local dedicated server):

| Chip | Game | sfsim before | sfsim now |
|---|---|---|---|
| space_sphere (on real map) | 8.3 % | 1.1 % | 9.8 % |
| gman | 0.16 % | 0.5 % | 0.2 % |
| cpu_governor | 0.23 % | 0.4 % | 0.1 % |
| lumen_crawler_mech | 0.18 % | 0.4 % | 0.1 % |

Fixes found on the way:
- sfsim charged its own first-time work (type tables, gamedata loading, JIT warm-up) to the chip's first call
  (up to 12 ms "main"). Now: gamedata preload + one hidden warm-up run (`"warmup": false` turns it off).
- `timer.systime()` now moves forward with the chip's CPU use inside a call (GMod SysTime is a real clock).
- `trace.pointContents`, `Entity:testPVS` and `world:getModelBounds` use the real map (space_sphere's site search
  depends on them; contents match the game at 7/8 test points — the 3D skybox floor is a displacement, not in the mesh).
- No LuaJIT mode (hook every 2000 instructions, JIT off) closes the Lua speed gap: GMod's server is LuaJIT 2.0.4 32-bit.

## GMod branches (2026-11-15)

Second local server: `~/gmodds64` (x86-64 branch, LuaJIT 2.1.0-beta3 x64, tmux `gmod64`, port 27016, same addons
linked from `~/gmodds`; `~/gmodds64/sftest.py` runs chips there). The live server stays at `~/gmodds`.

| Profile | Branch | lua_scale | Example costs (µs): Vector add / getPos / holo setPos / json.encode |
|---|---|---|---|
| dedicated | live (32-bit LuaJIT 2.0.4) | 6.8 | 0.21 / 0.42 / 3.0 / 12 |
| x64 | x86-64 (LuaJIT 2.1) | 13.8 | 0.94 / 2.5 / 15 / 124 |

Most StarfallEx calls cost 2–10× more on x86-64; spawning is slightly cheaper. The singleplayer profile
(user's game) is close to x64, so the user's client is probably on the x86-64 branch.

Branch detection (limits_probe `branch=`): the `"\u{48}"` escape compiles only on LuaJIT 2.1. A plain-Lua
speed mark does NOT work (both branches interpret SF code under the CPU hook: ~74 µs per 1000 steps).

sfsim syntax rule: on the live branch (default, `gmod_branch` / profile `branch`) a `\u{...}` escape fails to
compile like in game: `SF:file.txt:3: invalid escape sequence near '"'`.
