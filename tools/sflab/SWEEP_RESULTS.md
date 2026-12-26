# GMan v6 snapshot scheduling experiment

[GitHub run 52025653093](https://github.com/Vinte132/SFS039/actions/runs/52025653093) · [Tested source](https://github.com/Vinte132/SFS039/tree/dbc5fd29de66b4421cff709d2e3c822001770e9b)

Keep 500 ms grace and 500 ms idle for now. The largest reduction across 14 full-chip scenarios was 1,188 of 137,160 gm_st bytes (0.87%). At 550 ms idle the maximum delivery gap got worse in 238 of 240 paired synthetic cases. The strongest alternative for a responsiveness trial is row 2. It cuts worst first motion from 367 to 321 ms for 1.02% more traffic, but starts later in 24 matched cases. No production change.

## Measurements

Each of 20 workers ran 14 full LuaJIT scenarios and 240 controlled replays. The collector reproduced the replays serially and in parallel. No scenario reported a failed run, changed gameplay probe or increased warning count relative to baseline. The existing drive tracking warning remains. Some cases have no assertions.

Grace is the time the fast rate persists after the moving condition clears. While boarded, ST.drive counts as moving even at rest. Bytes are total simulated gm_st traffic across the full scenarios. All remaining columns come from the separate replay harness. Sends count attempts across 240 replays. Gap and start are worst delivery interval and delay to first visible forward motion in ms. Stop is worst absolute position error in game units from 100 ms plus transport delay after stopping. Last three columns count paired cases worse than baseline.

ID | Grace ms | Idle ms | Bytes | Sends | Gap | Start | Stop | Gap worse | Start worse | Stop worse
---|---|---|---|---|---|---|---|---|---|---
0 | 500 | 500 | 137160 | 9342 | 567 | 367 | 13.247 | 0 | 0 | 0
1 | 500 | 400 | 140400 | 9816 | 467 | 336 | 12.073 | 0 | 22 | 31
2 | 500 | 450 | 138564 | 9480 | 467 | 321 | 11.132 | 0 | 24 | 3
3 | 500 | 550 | 135972 | 9000 | 567 | 354 | 12.63 | 238 | 146 | 159
4 | 400 | 500 | 137160 | 9018 | 567 | 367 | 13.247 | 20 | 0 | 0
5 | 400 | 400 | 140400 | 9414 | 467 | 336 | 12.073 | 0 | 22 | 31
6 | 400 | 450 | 138564 | 9060 | 467 | 321 | 11.132 | 0 | 24 | 3
7 | 400 | 550 | 135972 | 8580 | 567 | 354 | 12.63 | 238 | 146 | 159
8 | 300 | 500 | 137160 | 8508 | 567 | 367 | 13.247 | 60 | 0 | 0
9 | 300 | 400 | 140400 | 8922 | 467 | 336 | 12.073 | 0 | 22 | 31
10 | 300 | 450 | 138564 | 8604 | 467 | 321 | 11.132 | 0 | 24 | 3
11 | 300 | 550 | 135972 | 8088 | 567 | 354 | 12.63 | 238 | 146 | 159
12 | 200 | 500 | 137160 | 7980 | 567 | 367 | 13.247 | 24 | 0 | 0
13 | 200 | 400 | 140400 | 8406 | 467 | 336 | 12.073 | 0 | 22 | 31
14 | 200 | 450 | 138564 | 8262 | 467 | 321 | 11.132 | 0 | 24 | 3
15 | 200 | 550 | 135972 | 7686 | 567 | 354 | 12.63 | 238 | 146 | 159
16 | 100 | 500 | 137160 | 7524 | 567 | 367 | 42 | 122 | 0 | 102
17 | 100 | 400 | 140400 | 8094 | 500 | 336 | 44 | 0 | 22 | 70
18 | 100 | 450 | 138564 | 7818 | 533 | 321 | 33 | 14 | 24 | 35
19 | 100 | 550 | 135972 | 7338 | 633 | 354 | 33 | 238 | 146 | 173

Replays use extracted sender and receiver logic with synthetic states, fixed 0 or 80 ms delivery delay, four frame rates, ten movement offsets and zero loss or one lost packet at start or stop. The test sets drive true for one second, then false. It omits real rendering, jitter, live bandwidth contention and wire serialization. The full-chip scenarios do not distinguish grace values by total bytes, so synthetic send savings cannot be assumed in play.

## Follow-up on local LuaJIT

Maximum stopping error after dropping consecutive packets at the first stop, 80 cases per cell. To repeat, use replay.lua with the loss loop fixed to mode 2, replace the Boolean lost flag with a counter starting at zero, drop while the counter is below the requested count and increment on each drop. Only the one-loss mode is part of the GitHub job.

ID | One lost | Two lost | Three lost
---|---|---|---
0 | 13.247 | 15.489 | 22.285
1 | 11.89 | 13.793 | 25.411
2 | 11.132 | 12.87 | 15.334
3 | 12.617 | 14.355 | 15.396
4 | 13.247 | 15.489 | 22.285
5 | 11.89 | 13.793 | 25.411
6 | 11.132 | 12.87 | 15.334
7 | 12.617 | 14.355 | 15.396
8 | 13.247 | 15.489 | 22.285
9 | 11.89 | 13.793 | 25.411
10 | 11.132 | 12.87 | 15.334
11 | 12.617 | 14.355 | 15.396
12 | 13.247 | 42 | 42
13 | 11.89 | 13.793 | 44
14 | 11.132 | 12.87 | 34
15 | 12.617 | 14.355 | 34
16 | 42 | 42.667 | 42.667
17 | 44 | 44 | 44
18 | 33 | 41.333 | 41.718
19 | 33 | 41.333 | 41.333

## Review audit

Four of the workers also ran Qwen2.5-Coder 3B. Discard the visual review's claim of increased worst startup delay for row 5 (336 ms versus 367 ms) and the quota review's interpretation of scheduling intervals as CPU costs. Packet loss was injected by design. A longer replay would not measure actual server loss. Simultaneous joins remain an untested suggestion. No model opinion selected a configuration.
