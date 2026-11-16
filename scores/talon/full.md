# talon full regression: run from the repo root against chips/talon/talon.txt; every one must PASS

| scenario | note |
|---|---|
| spawn, fly, enter_exit, pilot_inside, leave, remove, cpu | pass criteria of specs/talon.md (public profile, gm_graveltown) |
| views | exterior frames (front, 3/4, top) through the chase camera, for the look check |
| fuzz_out/ | fuzz output (not committed); the two scenario-side errors and the load-flaky CPU fail are explained in the report |

Seat moves (ferry) cannot be simulated by sfsim (players do not follow seats): enter_exit asserts the ferry destination from the chip log and that the player was ejected.
remove.json sets prop_protection false: with the default entity protection a chip may not move other players (setPos is refused), so ejectOnRemove only works on servers that allow it.
