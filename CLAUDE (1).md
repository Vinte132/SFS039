# Task: set up a local Garry's Mod test server for StarfallEx chips (AI-driven)

You're on CachyOS (Arch-based, pacman + AUR via paru/yay). Goal: a private GMod
dedicated server that **you (Claude) can drive and read without a human**, used to
check what sfsim can't simulate (real physics, maps, models, sounds, real CPU quota).
Ask me before running anything with sudo, and show the command first.

## 1. Install
- 32-bit libs srcds needs: `sudo pacman -S --needed lib32-gcc-libs lib32-glibc tmux git`
  (enable `[multilib]` in /etc/pacman.conf first if it's off; check before editing).
- SteamCMD: `paru -S steamcmd` (or the manual tarball into ~/steamcmd if no AUR helper).
- Server (app 4020) into `~/gmodds`:
  `steamcmd +force_install_dir ~/gmodds +login anonymous +app_update 4020 validate +quit`
- Addons via git so they match a known commit:
  - `git clone https://github.com/thegrb93/StarfallEx ~/gmodds/garrysmod/addons/starfallex`
  - `git clone https://github.com/wiremod/wire ~/gmodds/garrysmod/addons/wire`
  If my real server runs a specific StarfallEx version, ask me and check out that commit.

## 2. Configure for AI use (garrysmod/cfg/server.cfg)
- Private only: `sv_lan 1`, a random `sv_password`, `rcon_password` set; bind with
  `+ip 127.0.0.1` on the command line. Don't open firewall ports.
- `sv_hibernate_think 1` — **required**: otherwise the server stops ticking with no
  players and chips never run.
- `log on`, plus launch flag `-condebug` so all console output (incl. SF errors) goes
  to `garrysmod/console.log` — that file is how you read results.
- Copy my real server's StarfallEx limits (sf_* convars: CPU quota, RAM, hologram/prop
  limits). Ask me for them; until then leave defaults and note it.

## 3. Run it so you can control it
- Start inside tmux so you can send console commands and read output:
  `tmux new -d -s gmod 'cd ~/gmodds && ./srcds_run -game garrysmod -condebug -nohltv +ip 127.0.0.1 -port 27015 +maxplayers 12 +map gm_flatgrass'`
- gm_flatgrass ships with GMod and matches sfsim's flat `world.floor`. If I give you a
  custom test map, mirror its boxes in the sfsim scenario's `world.boxes` so both test
  the same geometry.
- **Start once per session and never restart or change map between tests.** No
  workshop collections. Keep the tickrate equal to my real server's.
- Suggest (don't run without asking) `sudo cpupower frequency-set -g performance`
  while testing; srcds is mostly single-threaded.
- Send commands: `tmux send-keys -t gmod 'status' Enter`; read with `tail -n 100 garrysmod/console.log`.
- Write `~/gmodds/start.sh`, `stop.sh` (sends `quit`), `cmd.sh "<console cmd>"` and
  `log.sh` (tail since last marker) so later sessions reuse them.

## 4. Headless chip test harness (queue in, JSON out)
Chips normally need a player to place them. Build a server addon
(`garrysmod/addons/sf_testharness/lua/autorun/server/sf_test.lua`) that works
without console commands or log parsing:

**Input — a queue folder.** Every ~1 s, scan `garrysmod/data/sftest/queue/` for job
files. A job is either a single chip (`<id>.txt`) or a JSON job:
```json
{"id": "arm_v3", "seconds": 5, "timescale": 1,
 "chips": [{"name": "a", "main": "arm.txt", "files": {"arm.txt": "...code...", "lib/ik.txt": "..."}}]}
```
(GMod's `file.Write` only allows certain extensions under data/, e.g. .txt/.json/.dat —
check which; name job files accordingly.) Move a job to `sftest/running/` when picked up.

**Batching.** All chips in one job run at the same time: each gets its own bot owner
(`player.CreateNextBot`, reuse idle bots instead of making new ones) and its own spot
on a grid ~500 units apart so they don't interact. Clean up all entities the chips
created when the job ends.

**Running.** Spawn a `starfall_processor` per chip and load its files. **Read the
StarfallEx source in addons/starfallex to find the real functions for loading code
into a processor and reading its CPU use and errors — don't guess internal names.**
If `timescale` > 1, set `host_timescale` for the job (needs `sv_cheats 1`) and put back
to 1 afterwards; mark such results `"cpu_valid": false, "physics_valid": false`.

**Output — one compact JSON per job** at `garrysmod/data/sftest/results/<id>.json`,
written atomically (write `<id>.tmp` then rename, or write a `<id>.done` marker after):
```json
{"id": "arm_v3", "ok": false, "seconds": 5, "timescale": 1, "cpu_valid": true,
 "chips": [{"name": "a", "errors": ["arm.txt:12: ..."], "prints": ["..."],
            "cpu_peak_pct": 14.2, "cpu_avg_pct": 6.1, "holograms": 8, "props": 0}]}
```
Keep it small: cap prints at ~50 lines, dedupe repeated errors with a count.

**Client helper.** Write `~/gmodds/sftest.py`: `sftest.py chip.txt [more.txt ...]
[--seconds N] [--timescale X]` → bundles the chip(s) plus their `--@include` files
into one job, drops it in the queue, waits for the result, prints the JSON, exits
non-zero if any chip errored. This is the only command you should need per test.

Test it with a trivial chip, a chip that errors on purpose, and a batch of 3.

## 5. Keep sfsim in sync
After any StarfallEx update, regenerate sfsim's API from the same code:
`python3 <sfsim scripts>/sfsim.py build-api ~/gmodds/garrysmod/addons/starfallex/lua/starfall`

## Workflow from then on
1. Iterate in sfsim until it passes (fast loop).
2. `python3 ~/gmodds/sftest.py chip.txt` and read the JSON. Test several variants in
   one batch instead of one at a time. Use `--timescale 3` for logic checks only.
3. Compare in-game CPU % (timescale 1) against sfsim's estimate; if they differ a lot, use sfsim's `--cpu-scale`.
4. Client-side things (HUDs, render hooks, feel) still need me to join in-game: tell me
   exactly what to look at.

Finish by giving me: what's installed where, the helper scripts, a passing batch run,
and the measured round-trip time per job (target: chip duration + ~1 s).
