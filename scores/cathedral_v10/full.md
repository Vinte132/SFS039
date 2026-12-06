# Full run: Data Cathedral Pocket v10

The "full" check for this chip is every scenario in this folder run on the one combined chip, twice, plus the
CPU comparison against v9 and a 60 s fuzz. There is no include file: `chips/cathedral/pocket_v10.txt` is the
bundle, so nothing is bundled.

```bash
scores/cathedral_v10/run_all.sh chips/cathedral/pocket_v10.txt        # PASS/FAIL per scenario, exit 1 on any FAIL (run it twice)
scores/cathedral_v10/run_all.sh chips/cathedral/pocket_v9.txt b_      # the baseline (b_*) on v9
python3 scores/cathedral_v10/cpu_compare.py 4                         # public profile, v9 vs v10, interleaved runs
python3 sfsim-iterate/scripts/sfsim.py fuzz chips/cathedral/pocket_v10.txt \
    -s scores/cathedral_v10/f_void_seated.json -s scores/cathedral_v10/f_holo_short.json \
    -s scores/cathedral_v10/f_waypoints.json -s scores/cathedral_v10/b_seat.json \
    --time 60 --out scores/cathedral_v10/fuzz_out --keep-going --rules scores/cathedral_v10/fuzz.rules --no-story
```

## Scenarios

| prefix | what | runs on v9 |
|---|---|---|
| `b_*` (12) | baseline of v9's behaviour: seat in / !leave, kick, deck scroll, undo + config sync, presets, !floor2 chat and material, stars, tree on/off, default build, owner inside | all pass (12/12) |
| `f_void_*` (5) | void spot chosen when seated, plate when not, ring candidate when the base spot is roofed, shell fallback when every spot is roofed (owner told once), switch off, calcview zfar/origin | fail (new) |
| `f_holo_*` (4) | holograms within budget, direct path with the switch off, short of holograms (50 limit), per-frame draw cap | fail (new) |
| `f_budget` | share owner / unseated visitor / seated, overload brake on and off | fail (new) |
| `f_tags*` (2), `f_waypoints*` (3), `f_chat_y`, `f_holos_cmd`, `f_nan` | name tags, waypoint math and marker, Y chat lock/unlock, `!holos`, NaN/inf guards | fail (new) |
| `fuzz_*` (3) | minimized fuzz fails kept as regression scenarios (CPU quota under coverage, flaky, see results) | pass |
| `cpu_*` | public-profile CPU scenarios, used by `cpu_compare.py` only (not part of run_all) | n/a |

Scenario assertions that look at a visitor's client use `assert(...)` inside a `lua` event (an error counts against
`max_errors`), because probes only read the owner's client.

## Not covered by the sim

sfsim does not rasterize 3D, so see the in-game list in the final report: void spot look, no map visible,
draw order of sky / mirror / floor / clouds, `Hologram:draw` look and lighting, name tags, `concmd("messagemode")`
permission, `!holos` in game.
