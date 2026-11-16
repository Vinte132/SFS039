# ultmenu full regression (run all; every one must PASS)

Chip = chips/ultmenu/Ult_menu01.txt unless a wrapper is named. Run from chips/ultmenu/.

| scenario | chip file | note |
|---|---|---|
| scen_tabs.json | Ult_menu01.txt | |
| scen_freemap.json | Ult_menu01.txt | |
| scen_station.json | Ult_menu01.txt | |
| scen_autosave.json | test_files.txt | wrapper exposes FAKEFS |
| scen_profiles.json | test_files.txt | already FAILS before this change ("Profile 1 loaded" not drawn) — must not get worse |
| scen_az.json / scen_az_vis.json / scen_silent_on.json / scen_silent_off.json | test_az.txt | |
| scores/ultmenu/wall_*.json | Ult_menu01.txt | new (v2 adds wall_square, wall_fly) |

Wrappers (test_files.txt, test_az.txt) are copies of an older chip version plus test hooks: after the feature lands,
re-generate them from the new Ult_menu01.txt with the same hook edits (diff them against Ult_menu01.txt first to
see what the hooks are) so the regression covers the new code.
| scores/ultmenu/az_shield.json | test_az.txt | wall v3 shield wall |
| scores/ultmenu/tabs_*.json | Ult_menu01.txt | detachable tabs + idle gates; tabs_idle_cpu compares drawhud avg to the 7507a93 baseline — run old/new interleaved, sfsim timing drifts |
