---
name: "sfsim-iterate"
description: Bundled fast headless StarfallEx (Garry's Mod) simulator for writing, debugging, testing and tuning SF chips without the game. One worker runs a 5-second chip sim in ~5 ms; the built-in optimizer searches CFG values at thousands of runs/second against a score you define, then renders the best variants. Use it whenever you write, fix, port or tune a StarfallEx/Starfall chip (HUDs, screens, holograms, NPC/hologram rigs, wire gates, net sync, props, turrets) — before handing any chip to the user, when a chip "doesn't work in game", when values need tuning (offsets, angles, speeds, layout sizes, colors), or when the user mentions sfsim. Every run starts with the writer's sim: a first-person account (Request, Plan, sfsim runs, Final product) that sfsim enforces before it will run. Pairs with starfallex-chips (API rules); use both together.
---

# sfsim: simulate StarfallEx chips offline

sfsim runs a chip outside Garry's Mod in simulated time. The server instance and one client per player run your code
against an API generated from StarfallEx source, with SF's own realms, hooks, net, CPU quota formula and limits.
Unknown or wrong-realm names fail exactly the way they do in game. Everything is in this skill's `scripts/` folder;
it needs only Python 3 with Pillow and a Lua.

**What it is for:** checking the user's own Garry's Mod chips for mistakes before they go in game. Everything runs offline
in a simulator. It never connects to a game server or to another player.

Why this matters: a chip that "looks right" usually isn't. The fast loop is: run, read the report, fix, run again.
For tuning, let the optimizer run thousands of variants instead of guessing values one edit at a time.

## Setup (once per session, ~1 s)

```bash
SF=<this skill's dir>/scripts            # the folder containing sfsim.py
python3 $SF/sfsim.py lua                 # finds luajit; if missing and git+cc exist it builds LuaJIT once (~30 s)
python3 $SF/sfsim.py selftest            # should print "selftest passed"
```
If no LuaJIT can be found or built, it falls back to lua5.1/5.4/texlua: results are still valid, but CPU % is rougher and
integral floats may print as `3.0` in string concatenation. Say so when reporting. If Pillow is missing, use `--no-frames`.

Work on a copy of the user's chip in the working directory. If the chip has `--@include` files, keep the folder layout:
the chip's folder is the starfall root (`--root` overrides).

## Writer's sim first (enforced)

Every task runs in this order: **1. Request -> 2. Plan -> 3. sfsim runs -> 4. Final product**, written in the first person. `run`, `opt`, `sweep`, `fuzz` and `bench` exit with code 3 until the story file holds a written
Request and Plan; each run then appends a real entry (result, errors, CPU, probes, score) to the story; `story finish`
closes it with the product facts. Phases, narrator rules and writing rules: `references/writers-sim.md`.

```bash
python3 $SF/sfsim.py story init story.md --chip chip.txt --request "<the user's exact words>"
#   write section 1 (Request: Phase 0-1) and section 2 (Plan: Phase 2-3) in the first person
python3 $SF/sfsim.py run chip.txt -s scen.json --story story.md        # every run is logged into section 3
#   narrate between run entries; write section 4 (hand-off + terminal insight)
python3 $SF/sfsim.py story finish story.md --product chip.txt --install garrysmod/data/starfall/chip.txt --html story.html
```
`--story` defaults to `$SFSIM_STORY`, then `story.md` next to the chip. `--no-story` is for automation only.
Deliver the story (or its HTML) with the chip.

## The loop

1. **Look up names before writing them** (the index is SF source at the commit in `scripts/engine/sfapi_meta.json`):
   `python3 $SF/sfsim.py api render.drawRoundedBox`, `api Hologram:` (all methods incl. inherited), `api --hook drawhud`,
   `api --search apply force`. NOT FOUND prints the closest real names. If it isn't in the index, it doesn't exist.
2. **Run it**: `python3 $SF/sfsim.py run chip.txt [-s scenario.json] [-d secs] [-p players] [--set key=value]`.
   Add `--no-frames` while fixing pure logic (faster, no PNGs).
3. **Fix every ERROR** using its `hint:`. One error kills that instance (as in SF), so also fix every
   `WARN ... STATIC` line: those are all the other unknown `lib.name` calls in every file, found before running.
   Fix every other WARN, or tell the user in one line why it's intentional. Treat `LAYOUT` lines as visual bugs.
4. **Look at the picture** whenever the chip draws or moves anything: open the `sheet.png` from the FRAMES line with
   Read. HUD tiles are auto-cropped to what was drawn; holograms/props/players appear in a 3D view (boxes, spheres
   as discs), from the chip's calcview camera when it has one, otherwise an auto-framed overview.
5. **Prove behaviour with a scenario** (`-s scenario.json`, format in `references/scenario.md`): scripted presses,
   keys, chat, wire inputs, player moves, world geometry, plus an `expect` block. `expect` turns "I think it works"
   into PASS/FAIL. Keep the scenario next to the chip and re-run it after every change as a regression test.
6. **Tune with the optimizer instead of hand-editing numbers** (see below).
7. **Keep CPU in budget**: each instance's `peak % of quota` should stay under ~50%. The `hot:` list names the costly hooks.
8. **Try random actions before hand-off**: `python3 $SF/sfsim.py fuzz chip.txt -s scenario.json --time 60` tries action orders you
   didn't script and writes each bug it finds as a minimal failing scenario (see Random action test below).

## Tuning: opt and sweep

Put every tunable in one top-level `local CFG = { ... }` table. sfsim rewrites that table so each run can override keys
(dotted keys for nesting, `{"accent": [255,120,40]}` becomes a Color when the original is a Color). Then write a
**score**: a Lua expression evaluated at the end of the run, where bigger is better (`--minimize` flips it).

```bash
python3 $SF/sfsim.py opt chip.txt -s tune.json --param shoulder=-90:90 --param elbow=-150:150 --param speed=40:120:10 \
        --param font=Roboto,Trebuchet24 --budget 3000 --fast --top 6 --surface world
```
- `name=lo:hi` searches a continuous range (integers if both ends are integers). `lo:hi:step` is a grid. `a,b,c` is a choice
  list (JSON values allowed: `[255,0,0]`, `"text"`).
- Small grids are searched exhaustively; larger spaces use random sampling, then evolution around the best results.
- Runs with errors never beat runs without; failing `expect` ranks below passing.
- `--fast` searches at 20 fps with one player (several times faster); the final renders use your normal settings.
  Don't use `--fast` when the score depends on per-frame client logic or a second player.
- The output lists the top variants with their probes, prints a ready-to-paste `BEST CFG` block, and renders the top
  ones to `variants_sheet.png`. Look at the sheet: a high score with a wrong-looking picture means the score is missing
  a term. Fix the score, not the result.
- Each search uses a new random seed and prints it. To repeat a search exactly, pass that `--seed` and the same `-j`.
- The top list leaves out near-copies (every number within 5 % of its range of a better result). `--near 0` shows all.
  If `different scores` is low, the score cannot tell the variants apart: fix the score before you trust the ranking.
- `sweep` is the same with a grid where every variant is rendered on one labelled sheet. Use it for purely visual
  choices that you judge by eye (radius × font size × accent color).

Writing a good score is most of the work. Score what the user actually asked for, and add penalties for side effects:
```json
{"score": "-dist(holo(4).pos, chip.pos + Vector(60,0,30)) - 0.1*cpu", "probes": {"tip": "holo(4).pos"}}
```
The score env has the chip's own locals (`L.name` server, `CL.name` owner client, read from closures), globals (`G`, `CG`),
hologram/entity states (`holos`, `holo(i)`, `ents`, `chip`), `wire` outputs, `prints`/`printed(s)`, last-frame text
(`texts`/`drawn(s)`), `errors`, `warnings`, `cpu`, `net`, time series from `track`, and helpers `dist near mean maxv
minv last std clamp`. Full list in `references/scenario.md`. Check the score once with `run` (it prints SCORE and
PROBES) before launching a big search.

## Random action test (`fuzz`): find the action orders nobody scripted

`fuzz` is the usual name for testing a program with random input. Here it varies the events of your scenarios (clicks, keys, chat commands found in the chip, leave, remove...) guided by
chip line coverage, and flags Lua errors, CPU over quota, net errors, hangs, hologram/entity growth and `--rules`
asserts. Each new fail is minimized to the fewest events and written as `fuzz_out/fuzz_<hash>.json`, a scenario that
fails now and passes once fixed. Run it on a finished chip before hand-off. Details: `references/fuzz.md`.
```bash
python3 $SF/sfsim.py fuzz chip.txt -s scen.json [-s scen2.json] --time 120 [--keep-going] [--rules rules.json]
```

Throughput guide: `python3 $SF/sfsim.py bench chip.txt` prints runs/s on this machine. Expect ~350 full runs/s per core
for a typical chip (5 s, 2 players, 60 fps), and 1,000–3,000/s per core with `--fast` and short durations. Keep `duration`
as short as the behaviour allows: it's the biggest lever.

## Reading the report

```
RESULT: FAIL  errors=1 warnings=2  expect=FAIL
ERROR [client:Owner t=0.05 in drawhud] hud.txt:5: attempt to call global 'CurTime' (a nil value)
  hint: GMod/E2 name. In StarfallEx use timer.curtime()
WARN hud.txt:6 STATIC render.drawRectangle does not exist in StarfallEx (Did you mean: render.drawRect, ...)
WARN cl.txt:12 net 'cfg': value #1 written with writeString() but read with readUInt() ...
EXPECT FAIL wire Doors = 0, expected 1
LAYOUT client:Owner hud: text 'Total: 12345' at (430,20)-(530,44) runs outside the 512x512 surface
CPU server: peak 12.4% of quota (620us/5000us) | hot: think 140us avg/600us max x330
UNSIMULATED (ran as no-ops/approximations, effect unverified): Entity:emitSound x3, ...
```
Beyond plain Lua errors, sfsim catches mistakes that fail silently in game: net reads that don't match the writes,
net sent before a client initialized (lost), hooks that never fire (misspelled or wrong realm), CFG keys that don't
exist, E2 directives, trailing comments on `--@include`, server `setNoDraw` on holograms, matrices left pushed,
missing `net.receive`, wire port names not starting with a capital, and text that overlaps or runs off-surface.

It also enforces game rules that only fail for other people or after some time, so keep `players` at 2 or more:
- **Permissions**: file, http.post, input emulation and other "own chip only" functions throw on every non-owner
  client; "admin only" server functions throw unless `player_specs[1].admin` is true. Guard them
  (`if player() == owner() then`, `hasPermission("file.write")`) or use `setupPermissionRequest`.
- **Files**: a real data folder per player (`data_files` preloads it, `files[...]` reads it in probes/asserts, the
  `FILES` line lists it). `file.write` into a folder nobody created fails, as in GMod: call `file.createDir` first.
- **HTTP**: script the answers with the scenario `http` table; without one the fail callback runs.
- **Limits**: sounds, emitSound, effects, bone manipulation, hologram clips, meshes and drawn triangles per frame
  (the `LIMITS` line shows the peaks), and the `Regex is too complex!` pattern rule on `string.*` calls.
- **Stub arguments**: a wrong argument type passed to an unsimulated function is a WARN.
- **Mesh previews**: meshes are not drawn in sheets. Run with `SFSIM_MESHDUMP=/tmp/m.txt` to dump the owner
  client's `mesh.createFromTable` vertices, then `python3 $SF/tools/meshview.py /tmp/m.txt out.png --view "name:ex,ey,ez:tx,ty,tz:fov"`
  (vertex colours, z-buffer; `--clipz` cuts the roof off views named `top...`). Mesh coordinates are the mesh's own frame.
- **3D render hooks** run only for players with a connected HUD, as in SF. For geometry everyone must see, put a mesh on a
  hologram with `Entity:setMesh` (no HUD needed, not counted against the 50k drawn-triangle burst).
Scenario keys for all of these: `references/scenario.md`.

A `SIM FAILURE` line is a bug in sfsim, not in the chip. Say so, and fall back to reading the code for that part.

## What's real and what's approximate

Read `references/fidelity.md` before claiming something about physics, 3D rendering, models or CPU numbers. In short:
API surface, realms, hooks, net, timers, limits, wire, CFG, 2D render geometry and hologram transforms/parenting are
exact or close. Physics is simple rigid-body (gravity, floor, world boxes, impulses); there's no map, only `world.floor`
plus `world.boxes` from the scenario. Model animation, meshes, 3D render hooks, sounds, sockets and HTTP run as typed
no-ops, listed under UNSIMULATED. CPU % is this machine's time, so it's an estimate (`--cpu-scale` calibrates it).

For checks sfsim can't do (the real server realm, many chips at once, mesh previews, driving/NPC test copies), read
`references/session-2026-11-08.md`: the local test server in `~/gmodds` with `sftest.py`, plus techniques and gotchas.

## Reporting to the user

- Lead with the finished story (`story finish ... --html`), then the facts below.

- Say "passes sfsim" (with the scenario name if one was used), never "works in game".
- Mention anything under UNSIMULATED that matters to the chip, since those effects weren't checked.
- If you tuned values, give the final numbers, what the score measured, how many variants ran, and show the sheet.
- Deliver the chip file (not just a code block) with its install path `garrysmod/data/starfall/<name>.txt`, plus the
  scenario JSON if you wrote one, so the next session can re-run it.
- List 2–4 quick in-game checks for what the sim can't prove (feel, real map geometry, model animation, other addons).
- If something fails in game, ask for the exact error text, file and line, and what triggered it.

## Maintenance

- Library addons on the user's server: add `--addon <addon>/lua/starfall` to `build-api` (repeatable). The index now includes
  `express` from `periapsises/starfall_express` (commit in `engine/sfapi_meta.json`); its behaviour is in `engine/rules.lua`.
- New SF version on the user's server: `python3 $SF/sfsim.py build-api <StarfallEx>/lua/starfall` (from a clone or their
- After a StarfallEx/GMod update also refresh the real string/math/table code: copy `garrysmod/lua/includes/extensions/{string,math,table}.lua` + `math/ease.lua` to `scripts/engine/gmodlua/`, then `python3 $SF/tools/gen_gmodlib_map.py <StarfallEx>/lua/starfall $SF/engine/gmodlib_map.lua` (also copies SF.SafeStringLib).
- Real game data: `python3 $SF/sfsim.py import-dump` reads `~/gmodds/garrysmod/data/sfsim_dump/` (from `sfsim_dump_sv all` on the local server) into `engine/gamedata/`. sfsim then uses real model bounds, mass and bones, errors on invalid server hologram/prop models like SF, and warns `ASSET ... does not exist on the server` for wrong material, sound and model names. Scenario `"world": {"map": "gm_flatgrass"}` uses the real map mesh for traces, ground and walls (`map_offset`: 0 for real game coordinates; default puts the ground at (0,0) on z = 0). CPU %: measured CPU profiles (`"cpu_profile": "dedicated"` default, `"singleplayer"`, `false`); build one for any server with `sfsim.py cpu-profile <name> <cpu_probe output> --quota <us>` from `chips/fidelity_probes/cpu_probe.txt`. Other maps: dump on the local server with that map loaded (`sfsim_dump_sv map staticmodels brushents`, model list from `tools/bsp_props.py`), then `sfsim.py import-dump` and `sfsim.py import-props <map.bsp>`.
  addon folder) regenerates `engine/sfapi.lua`, `sfperms.lua`, `api_index.tsv` and the bundled middleclass.
- Engine layout, if you need to read or fix it: `engine/core.lua` (instances, sandbox, CPU, hints), `libs.lua` (entities,
  holograms, props, traces, net, wire, builtins), `render.lua` (2D render, RTs, layout checks), `rules.lua` (permission requests, limits, file system, http, sounds, meshes), `sfperms.lua` (generated permission rules), `sim.lua` (scheduler,
  events, physics, probes), `main.lua` (run/serve), `raster.py` (PNG output), `sfsim.py` (CLI, worker pool, optimizer), `fuzz.py` (random action test).
