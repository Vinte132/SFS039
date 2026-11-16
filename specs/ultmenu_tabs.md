# Chip: ultmenu — Detachable tab windows + idle tabs save CPU

Edits `chips/ultmenu/Ult_menu01.txt` (5,277 lines; edit it, don't rewrite it). Shell code: `--== SHELL (VMenu Glass)`
block (`TABS`, `DRAW.menu`, `drawQuick`). Tab bodies: `TAB.<key>(x, y, w, h)`.

User's words: "make the menu tabs detachable and movable, so I have more efficient access to certain commands.
Also to save usage, the tabs that are not open reduce activity, or off if that's viable."
User's answer: detached windows **stay on screen when the menu is closed**; hold a key to get the cursor and click them.

## Realm
Client (owner) for all UI. Server only for the existing `UM_Want` stream switch.

## A. Detach a tab
- Each sidebar tab row gets a small pop-out button at its right end (shown on hover, or always for the current
  tab). The header of the open tab also gets a "Pop out" circle button next to X.
- Click → the tab becomes a **floating window**: glass panel (same `glass()` style), title bar with the tab title,
  buttons **Dock** (back into the menu), **_** (collapse to the title bar only) and **X** (close = dock it and hide).
- Drag the title bar to move it. Clamp to the screen. Window body = the tab's normal draw function at the menu's
  content size (`win.w − SIDEBAR − PAD*2` × `win.h − HEADER − 20`). No resizing.
- Up to `CFG.maxDetached` windows (default 4). Trying more → toast "Max N windows".
- A detached tab stays in the sidebar with a small marker. Clicking it brings its window to the front. If it is
  the current tab in the menu, the menu body shows "Open in its own window" + a Dock button (a tab is never drawn
  twice in one frame: widget ids / anim ids must not collide).
- Z-order: last clicked window on top. **Only the topmost window (or the menu) under the cursor gets clicks**,
  hover and slider drags in that frame. The menu counts as one more window in this stack.
- Saved with settings / autosave / profiles: which tabs are detached, each window's x, y, collapsed state, order.
  Off-screen positions after a resolution change are clamped back on screen.

## B. Pinned windows when the menu is closed
- Detached windows stay drawn on the HUD when the menu is closed (before the toasts, after the world overlays).
- Hold `CFG.pinCursorKey` (default `"LALT"`, a KEY.* name; check it exists) to show the cursor and use the windows.
  Release → cursor off. Must not fight the existing cursor logic (`applyCursor`, freecam, deploy map, typing).
- Without the cursor: windows draw at `CFG.pinAlpha` (0.3–1, default 0.75) and get no input.
- Not drawn while the deploy map, the drop pod view or freecam build mode owns the screen (same rule as the other
  HUD widgets in `DRAW` hook).
- Quick panel + Settings: toggle "Show pinned windows" (`S.pinShow`, saved). Off = windows hidden, their tabs idle.

## C. Idle tabs reduce activity
Rule: a tab is **visible** when it is the current tab of the open menu, or detached + shown (not collapsed,
`S.pinShow` on, not hidden by B). One helper `tabVisible(key)`; replace every `MenuOpen and tab == "<key>"` /
`tab == "<key>"` activity check with it.
- Work that feeds ONLY a tab runs only while that tab is visible (refresh once at the moment it becomes visible,
  so it never shows stale data). Known cases — the implementer must check every timer / think / net for more:
  - `um_srv` (refreshServer, 5 s) → only when Server or Overview is visible (if Overview uses SRV).
  - `UM_Want` server stream (chips + props per owner, every 2 s) → on only when `S.chipTags`, or Chips / Players /
    Overview (whichever reads `Chips`, `PropsOf`, `TimeOn`, `chipTotal`, `propTotal`) is visible.
  - `refreshNPCs` → keep its other reasons (ESP, radar, map); replace the tab check with `tabVisible("npcs")`.
  - `um_info` (1 s) → only when the info strip or a tab that shows it is visible.
  - `um_aim` (0.1 s) → only when something uses `aim` (crosshair info, inspector, deploy/wall at crosshair, measure…).
  - Perms already refresh from their draw function — leave.
- Work that feeds an ON feature never stops: ESP, radar/compass, chip tags, info strip, join/leave feed,
  anti-zombie (server), walls, pods, spectate/freecam, autosave, waypoints.
- Hidden tab = not drawn (already true) and no per-frame state work.
- If cutting a timer off is risky for some feature, slow it (e.g. ×4 interval) instead, and say so in the report.

## Tunable CFG values (do NOT tune by reasoning)
| name | min | max | default |
|------|-----|-----|---------|
| maxDetached | 1 | 6 | 4 |
| pinAlpha | 0.3 | 1 | 0.75 |
| pinCursorKey | — | — | "LALT" |

## Pass criteria (scores in scores/ultmenu/; implementer writes the UI ones — they need button coordinates)
- Baseline (orchestrator ran `tabs_idle_cpu.json` on 7507a93, menu closed, default settings, 20 s):
  owner client peak 1.3 % (201 µs / 15000 µs); `drawhud` 122 µs avg / 2782 µs max (×1198), `think` 14 µs avg,
  `calcview` 10 µs avg; server peak 0.8 %; net 46 B (stream already off while the menu is closed).
  So with the menu closed the main cost is `drawhud`, not the timers. Profile what `DRAW` hook does per frame when
  the menu is closed and nothing is pinned, and cut work whose result is not on screen (keep every ON feature).
  Also measure menu open on Overview (write `tabs_open_cpu.json`) before and after: must not be higher.
- `tabs_idle_cpu.json` (orchestrator wrote it): menu never opened, default settings, 20 s → owner client `drawhud` avg
  **lower than 122 µs** and client peak not higher than 201 µs, server CPU not higher, 0 errors / warnings. Net bytes not higher.
- `tabs_detach.json`: open menu → pop out Deploy → window appears; drag it 200 px → moved; close menu → window still
  drawn (`drawn("Deploy")` or its button labels), no cursor; hold LALT, click "Wall at Me" in the window → wall props
  appear; Dock → window gone, tab back in the menu. 0 errors / warnings, `no_layout: true` at 1920×1080 and 1280×720.
- `tabs_stack.json`: two windows overlapping → a click in the overlap hits only the top one.
- `tabs_save.json` (FAKEFS wrapper like `scen_autosave`): detach 2 tabs, move them, reload → same tabs detached at the
  same places.
- `tabs_server_idle.json`: menu closed, chip tags off → the server stream sends nothing (`UM_Data` not sent after the
  first 3 s); open Chips tab → data arrives within 3 s.
- `full`: every scenario in `scores/ultmenu/full.md` still passes (scen_profiles keeps its old failure only).
  Re-check fixed HUD click coordinates in `scen_tabs.json`, `wall_ui*.json` (sidebar rows get a new button).

## Out of scope
No window resizing, no new tabs, no changes to tab contents except the activity gates and the "detached" placeholder.
