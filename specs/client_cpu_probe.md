# Chip: client_cpu_probe

Chip path: `chips/fidelity_probes/client_cpu_probe.txt` · Scores: `scores/client_cpu_probe/`

## What it does
Measures, in the real game, the cost in microseconds of the client functions that our heavy chips use
(render calls, client hologram setters, matrix calls, plain Lua), plus the cost of one hook entry.
It is the client twin of `chips/fidelity_probes/cpu_probe.txt` (server only, 35 functions) and prints the
same `CPU {json}` line format.

Why: the sim shows that the load of our chips is on the client (lumen_titan 71 % of the 6 ms viewer
budget, observatory 43 % of the owner budget), but no client cost was ever measured in game. Client CPU
numbers in sfsim are the sim's own cost × `lua_scale`.

## Realm
client. The probe runs on the owner's client only (`player() == owner()`); other clients do nothing.

## Inputs / outputs
- No wire, no net, no chat commands. It starts when the chip is placed.
- Output 1: `print` lines to the owner: `CPU {"name": us_per_call, ...}` (max 12 names per line), then one
  last line `CPUDONE cpuMax=<s> fps=<median fps> branch=<live|x86-64> sf=<version()>`.
- Output 2: the same text in one file, `file.write("client_cpu_probe.txt", ...)`, so the user can send
  the file. If the write fails, print a one-line warning and continue.
- Branch detection: the same method as `limits_probe.txt` (`"\u{48}"` compiles only on LuaJIT 2.1; use
  `loadstring`, never a literal escape in the chip source).

## Method (same as the server probe; do not change it)
- One test = N calls of a small function, minus an empty loop of the same shape, timed with
  `timer.systime()`. Result = microseconds per call.
- Every test runs 3 times, spread over time. Report the median.
- Run at most one test per frame, and at most one test per 0.2 s.
- Each test must run in the hook where the call is legal:
  - **think**: plain Lua, vectors, matrices, entity getters, hologram setters, input, misc.
  - **drawhud** (2D context; the probe calls `enableHud(owner(), true)` at start and `false` at the end):
    2D draw calls and `Vector:toScreen`.
  - **renderoffscreen** into one render target made with `render.createRenderTarget`: render-target calls.
  - **postdrawtranslucentrenderables** (3D context): `Mesh:draw`, `render.pushMatrix`/`popMatrix`.
- Draw tests draw into a small corner area (≤ 64 × 64 px) or into the probe's render target, so the
  user's screen stays usable.

### Tests (names are the JSON keys)
Baseline, identical to the server probe (needed for the client `lua_scale`):
`loop_empty`, `lua_arith`, `lua_table_rw`, `lua_closure_call`, `math_sin`, `Vector_new`, `Vector_add`,
`Vector_mul`, `Vector_index`, `Vector_getLength`, `Vector_getNormalized`, `Angle_new`, `Angle_getForward`,
`string_format`, `table_insert`, `bit_band`, `timer_curtime`, `isValid`, `Entity_getPos`, `Entity_getAngles`.

New, chosen by how often the heavy client chips call them:
- Plain Lua: `Vector_index_raw` (`V[1] + V[2]`, compare with `Vector_index`), `math_clamp`, `math_floor`,
  `timer_frametime`, `input_isKeyDown`, `Player_getEyeAngles`, `Vector_getDistanceSqr`.
- Matrix: `Matrix_new`, `Matrix_setIdentity`, `Matrix_setTranslation`, `Matrix_setScale`, `Matrix_setAngles`.
- Client holograms (made with `hologram.create` on the client; one root + children):
  `Holo_setPos`, `Holo_setAngles`, `Holo_setScale`, `Holo_setColor`, `Holo_setLocalPos`,
  `Holo_setLocalAngles`, `Holo_setMaterial`, `Holo_manipulateBoneAngles`, `holo_create` (timed alone, like
  the server probe's spawn test).
  Each setter test also has a `_same` twin that writes the same value again (e.g. `Holo_setPos_same`): this
  shows whether a dirty check before the call is worth it.
- 2D render (drawhud): `render_setRGBA`, `render_setColor`, `render_setMaterial`, `render_setFont`,
  `render_drawRect`, `render_drawRoundedBox`, `render_drawSimpleText`, `render_drawText`, `render_drawPoly`
  (4 points), `render_drawTexturedRect`, `render_drawTexturedRectUV`, `render_drawLine`,
  `render_overrideBlend` (on + off = 1 call pair), `render_getResolution`, `render_isHUDActive`,
  `Vector_toScreen`.
- Render target (renderoffscreen): `render_selectRenderTarget` (select + deselect = 1 pair),
  `render_clear`, `rt_blit` (one `drawTexturedRect` of the 1024 × 1024 target, measured in drawhud).
- 3D (postdrawtranslucentrenderables): `render_pushMatrix` (push + pop = 1 pair), `Mesh_draw_12` and
  `Mesh_draw_1000` (one mesh of 12 and one of 1000 triangles, built once with `mesh.createFromTable`),
  `render_getEyePos`, `mesh_trianglesLeftRender`.

Every name above must be checked with `sfsim.py api <name>` before use. If a function does not exist or
is not legal in that hook, leave the test out and list it in the reply. Do not invent a replacement.

### Hook entry cost (new measurement)
- Add K = 20 extra `think` hooks with an empty body, for 60 frames, then remove them.
- Each of them stores `cpuUsed()` and `timer.systime()`. Per frame:
  `hook_entry_billed = (max cpuUsed − min cpuUsed) / (K − 1)` and
  `hook_entry_wall = (max systime − min systime) / (K − 1)`. Report the median over the 60 frames, in µs.
- Reason: `cpuUsed()` is `perf.cpuTotal`, which StarfallEx updates after each hook run
  (`instance.lua`, `runWithOps`). The difference between two empty hooks is the billed cost of one entry.

## Safety (public server)
- Client only: no props, no net, no sounds, nothing other players can see except the chip.
- At most 12 client holograms and 2 meshes (≤ 1100 triangles), 1 render target. All removed at the end.
- Each test batch uses ≤ 2 ms. The owner's `cpuAverage()` stays under 25 % of `cpuMax()`; if it is
  higher, the probe waits before the next test.
- The probe ends by itself (removes hooks, timers, holograms, HUD) after `CPUDONE`. Target: under 60 s at 60 fps.

## Tunable CFG values (optimizer will search these)
None. The call counts (N) and the 0.2 s spacing are fixed measurement settings, not tuning values.
Use N = 3000 for plain Lua, 1500 for setters, 300 for draw calls, 100 for `Mesh_draw_1000`, and lower
N for any test that breaks the 2 ms batch limit in the sim.

| name | min | max | default |
|------|-----|-----|---------|
| – | – | – | – |

## Pass criteria (becomes the score function)
Scenario base: `scores/fidelity/public_template.json` (`"cpu_profile": "public"`, real map), 2 players, 90 s.
- 0 errors and 0 warnings on server and on both clients.
- The owner client prints every test name listed above (minus the ones reported as left out) exactly once,
  and exactly one `CPUDONE` line. The second client prints nothing.
- The file `client_cpu_probe.txt` holds the same lines.
- `hook_entry_billed` and `hook_entry_wall` are present and ≥ 0.
- Owner CPU peak < 25 % of quota. No hook call > 3 ms.
- At the end: 0 holograms, 0 probe hooks, 0 probe timers, HUD off.
- The probe ends before t = 60 s at 60 fps.
- Lint passes with `--@client`; no `\u{...}` escape in the source.

The sim cannot check the numbers themselves (they are the sim's own costs). Only the game run gives
real values. Say this in the reply.

## Out of scope
- No change to `sfsim-iterate/` (the simulator). Using the results there (new charged functions, a
  client `lua_scale`) is a later step and needs the user's approval.
- No server-side tests (the server probe has them). No net tests (`net_probe.txt` has them).
- No UI, no settings menu, no chat commands.
- No optimization of other chips.

## In-game run (for the user, after the chip passes)
1. Place the chip on the public server. Wait for `CPUDONE` in chat (about 1 minute). Do not open menus.
2. Send the file `garrysmod/data/sf_filedata/client_cpu_probe.txt`.
3. If possible, do the same once on the other game branch (live and x86-64 give very different costs).
