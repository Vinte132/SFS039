# cathedral v8.8 full regression (run from repo root against chips/cathedral/cathedral.txt); every one must PASS

| scenario | note |
|---|---|
| props_visible, plates_props, protect, fx_beam, skybox_props | specs/cathedral_build.md |
| chips/cathedral/scen_*.json | all v8.7 scenarios unchanged |
| public | one run of chips/cathedral/scen_inside.json settings on scores/fidelity/public_template.json (gm_graveltown, 1200 µs) |

Not provable in sfsim: toolgun KeyPress (getActiveWeapon is NULL), real physgun hooks, stencil ribbons on screen.
