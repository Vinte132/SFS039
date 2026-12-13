# Chip: sfcore (universal StarfallEx core library)

## What it does
A small shared library (`chips/sfcore/sfcore.txt`, target < 400 lines) that any chip `--@include`s. It bakes in the
measured efficiency rules and the repo's known failure fixes, so every new project starts fast and safe.
Design source: `results/sfcore_research.json` → `judged.synthesis` (principles P1–P10, modules, benchmarks B1–B10).
Every module must earn its place: if its benchmark does not pass, delete it (do not leave it disabled).

## Realm
shared (server + client parts guarded by SERVER/CLIENT)

## Modules (API in `judged.synthesis.core_modules`; one global table `K`, no other globals)
- `K.job`  one Think scheduler per realm: coroutine jobs resumed while `cpuUsed() < cpuMax()*CFG.jobFrac`,
  no new job while `cpuAverage() > cpuMax()*CFG.avgFrac`; `K.job.step()` yields when over budget;
  `K.job.every(name, hz, fn, visibleFn)` = one timer per rate class; resume under pcall (SF resume is unprotected).
  Optional `K.q` quality scalar (AIMD) only if B10/B1 show it helps; otherwise leave it out.
- `K.ent`  gated spawn queue (`hologram.canSpawn` / `prop.canSpawn`), tag registry, `K.ent.v(e)` valid-or-nil,
  `K.ent.list(tag)` prunes invalid in place, pool `get/put` (hide with alpha 0), cleanup on remove behind `CFG.cleanOnRemove`.
- `K.set`  dirty writers: cache last numbers, call setPos/setAngles/setColor only on change > eps, reuse scratch
  Vector/Angle/Color; `K.set.rig(root, kids)` parents once.
- `K.net`  ready-player set (ClientInitialized / PlayerDisconnected, pruned on read); schema compiled at `def()` into
  writer/reader closures with exact bit count; dirty-only pump on a rate timer; > CFG.netMax bytes → writeStream;
  server receive checks sender.
- `K.err`  `msg(e)` (table → e.message), `try(fn, ...)`, rate-limited `note(code, msg)` ring.
- `K.bake` (client) RT atlas cache redrawn only when dirty, `blit`, `mat` for world screens, threaded `mesh` bake.

## Tunable CFG values
| name | min | max | default |
|------|-----|-----|---------|
| jobFrac | 0.05 | 0.6 | 0.25 |
| avgFrac | 0.2 | 0.8 | 0.5 |
| stepEvery | 1 | 32 | 4 |
| spawnPerTick | 1 | 8 | 2 |
| netMax | 4000 | 7900 | 7000 |
| eps | 0.001 | 0.5 | 0.01 |

## Pass criteria
- lint clean; smoke run on `scores/fidelity/public_template.json` (`cpu_profile` public, gm_graveltown) with 0 errors.
- Self-test chip `chips/sfcore/demo.txt` uses every module: builds 120 holos through K.job+K.ent, animates them with
  K.set, syncs 16 values with K.net to 2 players, one K.bake widget on the client. Peak server CPU < 50 % of public
  quota, 0 errors, 0 holo leaks; fuzz 60 s with 0 fails.
- Benchmarks B1–B10 (scores/sfcore/B*.json, chips/sfcore/bench/) run base vs opt under the same scenario; numbers go to
  `results/sfcore_bench.json`. A claim passes only with the output that shows it.

## Out of scope
- Declarative view compiler, FSM module, mesh.getModelMeshes merging (rejected by the judge: no measured benefit).
- Claims about engine-side work sfsim does not charge (setParent movement, render.*, particles): mark "needs in-game".
