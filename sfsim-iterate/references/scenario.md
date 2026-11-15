# Scenario JSON reference

A scenario is one JSON file passed with `-s`. Every key is optional. CLI flags (`-d`, `-p`, `--fps`, `--set`) override it.

```json
{
  "duration": 3,              // simulated seconds (default 5). The biggest speed lever: keep it short.
  "players": 2,               // player 1 is the owner (default 2). Each gets a client instance.
  "tickrate": 66.67,          // server ticks/s (GMod default)
  "fps": 60,                  // client frames/s (render + client think)
  "hud": true,                // owner's HUD connected (default true). Set false to test "no HUD" behaviour.
  "screen": true,             // a starfall_screen is linked, so the 'render' hook runs (default true)
  "screen_res": 512,
  "resolution": [1920, 1080], // HUD surface size
  "fov": 75,                  // player view fov (Source defines it at 4:3; default 75 = fov_desired). Used by toScreen, aimVector, calcview, eye view
  "latency": 0.03,            // net delivery delay (s)
  "join": 0.05,               // client i initializes at join*i seconds; clientinitialized fires after latency
  "seed": 1,
  "cfg": {"radius": 12, "colors.bg": [20,20,30,220]},   // CFG overrides (dotted keys for nesting)
  "cfg_table": "CFG",         // name of the top-level table to override (default CFG)
  "player_specs": [{"name": "Owner", "pos": [-150,0,0], "ang": [0,0,0], "admin": true, "model": "models/player/kleiner.mdl"}],  // admin: the owner passes "admin only" server permissions (default false). "friend": true on another player passes "friends only" client permissions
  "chip_pos": [0,0,0],
  "chip_ang": [0,90,0],        // chip angles (pitch, yaw, roll); test chips that read their own facing
  "screen_pos": [0,200,48],   // only if the chip traces/finds its screen; otherwise the screen is non-solid
  "entities": [{"class": "prop_physics", "model": "models/props_junk/wood_crate001a.mdl", "pos": [80,0,20], "frozen": false, "mass": 40}],
  "models": {"models/my/thing.mdl": {"mins": [-10,-10,0], "maxs": [10,10,40]}},   // or [sx,sy,sz] centered
  "world": {"floor": 0, "gravity": 600, "boxes": [{"min": [80,-100,0], "max": [160,100,12]}]},  // floor:false = void
  "permissions": {"http.get": false},  // false: that permission is blocked for every instance (calls throw, hasPermission() is false). true: always allowed
  "grant_permissions": "owner",        // who accepts a setupPermissionRequest dialog 0.3 s later: "owner" (default), "all", "none"
  "data_files": {"mychip/save.json": "{\"n\":1}"},   // files already in the owner's data/sf_filedata folder (a table value is JSON-encoded)
  "http": {"api.example.com/list": {"body": "[1,2]", "code": 200}, "example.com/down": {"fail": "timeout"}},  // scripted http responses; the longest key found in the url wins; a string value is the body. No match: the fail callback runs with "unsuccessful"
  "http_delay": 0.2,                   // seconds before an http callback runs
  "bursts": {"emitSound": [180, 200]}, // [regen per second, max] if the server changed a burst: sounds, emitSound, effects, manipulateBone, mesh_triangles, file_temp_write
  "limits": {"sounds": 20, "mesh": 1000, "mesh_triangles": 1000000, "http_requests": 3, "holo_clips": 8, "sounds_unique": 200},
  "events": [ ... ],          // see below
  "capture": {"times": [1, 3], "all_clients": false},  // frames to capture (default: end of run). false = none
  "track": {"tipz": "holo(4).pos.z"},  // sampled every track_every seconds into series track.tipz
  "track_every": 0.1,
  "probes": {"state": "L.state", "tip": "holo(4).pos"},  // evaluated at the end, printed as PROBES
  "score": "-dist(holo(4).pos, chip.pos + Vector(60,0,30))",  // number (or bool) to maximize in opt
  "expect": { ... },          // see below
  "cpu_scale": 1.0,           // multiply measured CPU time (calibrate against in-game cpuAverage())
  "holo_limit": 200, "timer_limit": 200, "font_limit": 30, "rt_limit": 20
}
```
(Comments are for this document only. Real JSON files can't contain them.)

## Events

Each event has `t` (seconds) and acts for `player` (1-based, default 1 = owner).

| Event | Effect |
|---|---|
| `{"t":1, "press":[x,y]}` | Cursor on the screen at x,y (512×512 space), then E pressed: client `inputPressed(KEY.E)`, server+client `KeyPress(ply, IN_KEY.USE)` and `starfallUsed`. Auto-released after `dur` (0.1 s). |
| `{"t":1, "cursor":[x,y]}` / `"cursor": false` | Set/clear `render.cursorPos()`. With `"surface":"hud"` it sets `input.getCursorPos()` instead. |
| `{"t":1, "key":"W", "dur":0.5}` | KEY enum name (W, E, SPACE, LSHIFT, MOUSE1...). Client `inputPressed`/`inputReleased` (owner or HUD-linked players) and the mapped IN_KEY to server/client `KeyPress`/`KeyRelease` (W→FORWARD, S→BACK, A/D→MOVELEFT/RIGHT, SPACE→JUMP, E→USE, R→RELOAD, LSHIFT→SPEED, LCONTROL→DUCK, MOUSE1/2→ATTACK/ATTACK2). Without `dur`, released after 0.1 s; `"hold": true` keeps it down. `"down": false` releases. |
| `{"t":1, "in":"ATTACK"}` | An IN_KEY directly (server/client KeyPress only). |
| `{"t":1, "chat":"!go 5"}` | Server `PlayerSay(ply, text, team)` (returning "" hides it), then client `PlayerChat` on every client. |
| `{"t":1, "wire":{"A":5, "Pos":[1,2,3]}}` | Sets wire inputs and fires the server `input(name, value)` hook. Tables become Vector/Angle per the declared type. |
| `{"t":1, "move":{"pos":[0,0,0], "ang":[0,90,0], "vel":[100,0,0], "crouch":false}}` | Moves/turns a player. `vel` makes them walk continuously. |
| `{"t":1, "use":true}` | `starfallUsed(ply, chip)` on server and client. |
| `{"t":1, "hud":false}` | Connect or disconnect the player's HUD (fires `hudConnected` / `hudDisconnected`). |
| `{"t":1, "grant":true, "player":2}` | That player accepts (false: takes back) the chip's permission request; client `permissionrequest` runs. |
| `{"t":1, "mouse":[dx,dy]}` / `{"t":1, "wheel":1}` | Client `mousemoved` / `mousewheeled`. |
| `{"t":1, "damage":{"target":"chip", "amount":25}}` | Server `EntityTakeDamage`. |
| `{"t":1, "lua":"return #holos", "realm":"server"}` | Runs code inside the chip's environment (globals only; locals aren't reachable). realm: server, client, shared or owner. Return values are printed. |
| `{"t":2, "remove":true}` | Removes the chip now: `removed` hooks run and the run ends. |

## expect

```json
"expect": {
  "max_errors": 0,                          // default 0
  "max_warnings": 0,
  "max_cpu_pct": 50,                        // peak % of quota, any instance
  "max_net_bytes": 20000,
  "print_contains": ["Lights -> true"],     // string or list
  "print_absent": ["error"],
  "drawn_contains": ["Lights: ON"],         // text drawn in the owner's last captured frame (any surface)
  "no_layout": true,                        // no text overlap/off-surface issues
  "holograms": 4,                           // exact server hologram count at the end
  "wire": {"Lights": 1, "Speed": [90, 110]},// exact value or [min, max]
  "asserts": ["L.state == 'idle'", "holo(1).pos.z > 40", "maxv(track.tipz) < 100"]
}
```
`run` exits 1 and prints `EXPECT FAIL ...` lines when anything fails, so scenarios work as regression tests.

## Probe / score environment

Expressions are Lua (`return` is optional). Values are live objects, so Vector/Angle methods and operators work.

| Name | Meaning |
|---|---|
| `L`, `CL` | Chip locals on the server / owner client, read from the upvalues of every hook, timer and net callback (so any top-level `local` those functions use, e.g. `L.state`, `L.CFG.speed`, `CL.msg`). |
| `G`, `CG` | Chip globals (server / owner client environment). |
| `holos`, `holo(i)` | Server holograms in creation order: `{id, class, model, pos, ang, scale, color, visible, vel, parent, material, anim, valid}`. `holos_cl` has the owner's client-side holograms. |
| `ents`, `chip`, `players` | All non-player entities; the chip entity; players `{name, pos, eye, hud, view}`. |
| `wire`, `wire_in`, `wirehist` | Output values; input values; per-output history `{{t, value}, ...}`. |
| `files` | The owner's data/sf_filedata folder at the end: `files["mychip/save.json"]` is the content (lower-case paths). |
| `prints`, `printed(s)` | Every printed line; substring test. |
| `texts`, `drawn(s)` | Text drawn in the owner's last captured frame. |
| `errors`, `warnings`, `cpu`, `net`, `unsim`, `t` | Counts, peak CPU % of quota, total net bytes, number of unsimulated APIs touched, end time. |
| `track.name`, `track.t` | Sampled series from `track`. |
| helpers | `dist(a,b)`, `near(a,b,tol)`, `mean(t)`, `maxv(t)`, `minv(t)`, `last(t)`, `std(t)`, `clamp(v,a,b)`, `abs min max sqrt`, `Vector Angle Color`, `math string table`. |

## Score patterns

- Reach a target: `-dist(holo(N).pos, target)`
- Hold a value over time: `-std(track.height)` or `-mean(errs)` with a tracked error series
- Hit a speed without overshoot: `-abs(last(track.v) - 100) - 2*max(0, maxv(track.v) - 110)`
- Layout fit: `(drawn('Total') and 1 or 0) * 100 - (#texts == 0 and 1000 or 0)` combined with `"expect": {"no_layout": true}`
- Always add the cost of side effects you care about: `- 0.2*cpu`, `- net/1000`, `- 50*warnings`.
- A boolean score works (true=1, false=0) but gives the optimizer nothing to climb. Prefer a distance.
