# Chip: mech_v3 — mech_v2 made live-tunable (TUNE contract for the aitune suite)

New file `chips/mech/mech_v3.txt` (`--@name Simple Mech v3`). Copy `chips/mech/mech_v2.txt` (works; do NOT modify
it) and make it data-driven. **No look or gait changes** — same parts, colours, numbers as v2 by default. The look
gets fixed afterwards, live in game, through the TUNE table.

## Why
The user wants to tune the mech live in game: Claude edits values through gmod-mcp (server Lua reaches the chip's
env as `proc.instance.env`), sees the result in a screenshot, repeats, then saves. No recompile per change.

## TUNE contract (global in the chip env; the in-game helper reads/writes it)
Only **plain Lua numbers, strings, booleans and arrays** inside TUNE (no SF Vector/Angle/Color objects — the helper
lives outside the sandbox and writes plain tables).

```lua
TUNE = {
  rev = 0,               -- helper increments after every edit; chip re-applies parts when rev changes
  cfg = {                -- every number the gait/IK/body uses (all v2 CFG + the v2 locals below)
    walkSpeed=…, turnSpeed=…, accel=…, stepLen=…, stepHeight=…, stepTime=…, bobAmt=…, swayAmt=…,
    thigh=40, shin=40, hipY=30, ankle=8, hipH=60, hipZ=-26, maxStep=40, idleThr=6,
    leanAmt=…, footOut=0,   -- footOut: extra sideways offset of the foot rest spot (u), 0 = v2 behaviour
  },
  parts = {              -- one entry per hologram, keyed by v2's part name
    [name] = { parent = "seat" | "<part name>" | "world",   -- world = feet (placed by IK)
               model = "models/holograms/cube.mdl",
               pos = {x,y,z}, ang = {p,y,r}, scale = {x,y,z},   -- local to parent (scale in units, like v2)
               color = {r,g,b,a}, mat = "phoenix_storms/metalfloor_2-3", hide = false },
  },
  ai = { fwd = 0, turn = 0, untilT = 0 },  -- AI drive: while timer.curtime() < untilT and nobody is seated,
                                           -- act as if keys were held (fwd -1..1 = S/W, turn -1..1 = D/A)
}
```

- **Defaults come from one JSON block** at the top of the chip:
  `local DEFAULTS = [==[ { ...json... } ]==]` → `TUNE = json.decode(DEFAULTS)` (+ `rev`, `ai`). This block is the
  single place values live, so a saved tune can be pasted back in verbatim. Keep it pretty-printed (one part per
  line) so diffs are readable.
- Gait/IK/body code reads `TUNE.cfg.<name>` **every tick** (no copies into upvalues at start). Leg IK uses
  `thigh/shin` from cfg, so changing them works live (the thigh/shin holograms rescale to match).
- When `TUNE.rev` changes: re-apply every part (model, local pos/ang, scale, colour incl. alpha, material,
  hide → `setNoDraw` or alpha 0). Spread over ticks only if CPU needs it. Bad values (missing field, wrong type)
  must not crash the chip: skip that part and record the message in `TUNE.err` (string, last error).
- `TUNE.hash` (string) — a short checksum of the current values after apply (e.g. rev .. part count), so the
  helper can confirm the chip applied the edit.
- Keep v2's `MECHX` state table exactly (sims probe it). Add `MECHX.S.rev` = last applied rev and `MECHX.P` = holograms by part name.

## Pass criteria (scores/mech_v3/)
- Copy every v2 scenario from `scores/mech_v2/` (spawn, walk, turn, idle, full) — they must still pass unchanged
  (same default numbers ⇒ same behaviour).
- `tune.json` (new): at t=4 an event sets `TUNE.cfg.walkSpeed = 40`, `TUNE.parts.<some cube>.color = {255,0,0,255}`,
  `TUNE.parts.<thigh>.scale[1]` changed, `TUNE.cfg.thigh = 50`, then `TUNE.rev = TUNE.rev + 1`. Asserts: the
  hologram's colour is red by t=5, `MECHX.S.rev == 1`, max walking speed after the edit ≤ 41, foot slip still < 2,
  0 errors.
- `bad.json` (new): an event writes garbage (`TUNE.parts.<name>.pos = "x"`, `TUNE.cfg.walkSpeed = nil`) + rev++.
  Chip keeps running (0 errors), `TUNE.err` is a non-empty string; walkSpeed nil falls back to the default.
- `ai.json` (new): nobody seated; event sets `TUNE.ai = {fwd=1, turn=0, untilT=timer.curtime()+3}` → mech walks
  > 100 u, then stops by itself after untilT; when a player sits, ai input is ignored.
- CPU < 40 % public profile in every scenario.

## Out of scope
Look/gait changes (tuned later live), net messages, client code, file I/O in the chip (the helper saves files).
