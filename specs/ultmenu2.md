# Chip: ultmenu2 — Ult_menu rebuilt from the ground up, new look

Output: `chips/ultmenu2/main.txt` (one file, no @include). Branch: `ultmenu2` (never touch `chips/ultmenu/`).
Reference for BEHAVIOUR only: `chips/ultmenu/Ult_menu01.txt` (5,568 lines). Read it to learn what a feature does,
which SF calls work and which game quirks it handles. **Do not copy its code, names, layout or comments.** Write new
code with new structure. Drift is measured after every stage (`tools/drift.py`); the goal is < 10 % shared lines
with `orig.txt` and with `Ult_menu01.txt` at the end. Keeping a proven SF workaround is fine; write it fresh.

User's words: "build it from ground up with sf-sim", all features, in stages, **new visual style** so it is
unrecognizable in game, "re-run tests + drift table each stage".

## New look: "Slate"
- No glass blur, no rounded corners, no left sidebar. Flat near-opaque dark panels (`#111418`, alpha from
  Settings), 1 px accent lines, sharp corners. One accent colour (Settings: 6 presets).
- Layout: a **top command bar** (logo text "UM2", tab strip as text tabs with an underline on the active tab,
  clock + player count right). Body below is a **card grid**: each tab draws cards (title row + content).
- **Command palette**: press `CFG.paletteKey` (default `"TAB"` while the menu is open) or type `/um2 <words>`
  → a centred box lists matching actions from every tab (fuzzy contains-match), arrows + ENTER run one.
  Every button-type action in every stage registers itself here (`ACT.add(id, label, tab, fn)`).
- Window: centred, `CFG.w × CFG.h` (default 1180 × 700) at 1920×1080, scaled by `min(sw/1920, sh/1080)`,
  clamped on screen. Must be fully on screen at 1280×720 and 3840×2160.
- Toggle: `CFG.menuKey` (default `"INSERT"`) and chat `/um2`. Owner-only, like the old chip.

## Test hooks (required, every stage)
- Expose state in ONE uniquely named table `UM2X` (never short names; see CLAUDE.md gotcha):
  `UM2X.open`, `UM2X.tab`, `UM2X.palette`, `UM2X.S` (settings), `UM2X.rect[id] = {x,y,w,h}` for every clickable
  thing drawn last frame, `UM2X.acts` (palette action ids), `UM2X.log` (last 20 toasts as strings).
- Layout must be deterministic at 1920×1080 so scenarios can click fixed coordinates; scenarios should take their
  coordinates from a run that prints `UM2X.rect` (keep a `scores/ultmenu2/rects.json` dump up to date).
- File access through a local `FS.read/FS.write` wrapper so a test copy can swap in a fake (like test_files.txt).

## Stages (each one: implement → lint → focused sims → fuzz 60 s → full → drift table → commit on branch)
1. **Core**: shell (command bar, card grid, palette, window scale), input (menu key, chat, cursor rules: never
   fight freecam / map / typing), settings table + save (`ultimate_menu2.json`, autosave after a change, 4
   profiles + Defaults), import waypoints/settings once from `ultimate_menu.json` if present, toasts,
   server↔client stream switch (server only streams while the menu is open or an overlay needs it),
   Overview tab (server name/map/players/uptime/your chip CPU), Settings tab (all settings of this stage).
2. **Info**: Players (list, actions: TP to, bring-to-seat trick, spectate), Server, Chips & CPU (per-chip CPU
   colour, owner totals, chip tags overlay), NPCs (list + ESP), Inspector (look-at / locked entity details),
   Perms (permission profiler). HUD overlays: compass, mini radar, ESP, info strip, join/leave/death feed,
   crosshair, measure line.
3. **Camera & travel**: Spectate (orbit / freecam / map view, PVS point), standalone freecam (F) with aim-to-spawn,
   deploy map (ortho satellite, free zoom/pan, top view, grid, threats, roof cut, skybox key), teleport + history
   (back), per-map waypoints, drop pod (holo pod, rocks, light, shake, sounds; silent mode respected).
4. **Build & walls**: freecam build mode (select / box-select / move / rotate / copy, grid + angle snap, undo,
   own-only server check, chunked net), defensive wall (square / ring / arc / line, door gap, fly-in, undo,
   batches, clean on remove switch).
5. **Anti-Zombie**: rod strike turret, physics slugs (pooled props, no damage calls), repel zone, shield wall,
   heal station pod, priority + combine toggle, silent mode, stats to client.
6. **Windows**: pop any tab out as a floating window, drag, collapse, max N, pinned on HUD when the menu is
   closed (hold `CFG.pinCursorKey`), z-order input, saved positions; idle tabs do no work.

## Pass criteria (scores/ultmenu2/)
- Every stage adds focused scenarios mirroring the matching old ones (old list: `scores/ultmenu/full.md`):
  same behaviour asserted, new coordinates/probes. 0 errors in every scenario.
- CPU: menu closed and no overlays → server + client think/draw ≤ 5 % of the 1200 µs public quota
  (`scores/fidelity/public_template.json`, `"cpu_profile": "public"`); menu open on Overview ≤ old chip's value.
- Fully on screen at 1280×720, 1920×1080, 3840×2160 (rect checks).
- Drift: `python3 tools/drift.py` after each stage; report the table.

## Tunable CFG values
| name | min | max | default |
|------|-----|-----|---------|
| w | 900 | 1400 | 1180 |
| h | 560 | 820 | 700 |
| barH | 36 | 64 | 48 |
| cardGap | 6 | 20 | 12 |
| streamRate | 0.5 | 5 | 2 |

## Out of scope
- New features the old chip did not have (except the palette and the new look).
- Changing `chips/ultmenu/` or its scores.
