# sfsim upgrades and optimizations (audit 2026-12-14)

Subject: `sfsim-iterate/` (the simulator). Base: HEAD of main.
Scratch evidence: `/tmp/claude-0/s/180204847434/scratchpad/sfsim_audit/` (probes/, neg/, optc/, cfg1/, cfg2/).
Every change in `sfsim-iterate/`, `.github/` and `fidelity/` is outside the normal folders. CLAUDE.md Git rules: stage only, explain, and wait for the user's "commit".
INFERRED means not reproduced. NEEDS_IN_GAME means only the game can prove it.

## 1. Summary: top 5 upgrades (impact / effort)

1. **gc-fix-unmerged + gc-in-window (S)**: Cherry-pick 23fe91c (Lua GC out of chip CPU) from ultmenu2. Today the same code reads 2-4x apart and committed scenarios fail on CPU alone. Then add an allocation charge so allocation-heavy chips are not undercharged.
2. **neg-charge-ticks (S)**: Profile charges are negative (find.byClass -28.3 us). Hooks read negative CPU, and chips that would die in game PASS. Charge flat game_us and remove the sim time of the call. Clamp to >= 0.
3. **opt-drops-scenario-cfg (S)**: opt/sweep replace the scenario cfg with only the --param keys. The optimizer tunes a different chip than run/fuzz test. Merge cfg instead of replace.
4. **render-state-not-reset-per-hook (S)**: Draw color and material carry over between render hooks. SF resets them at each hook start. Chips that draw before setColor look right in sim and wrong in game.
5. **render-hook-guards-missing (S)**: overrideBlend, setMaterial, depthRange, clearDepth, setStencilEnable and setBlend work outside render hooks in sim. In game they throw and kill the chip.

## 2. Ranked table

Order: chip-result correctness (fidelity, CPU false kills and false passes), then speed, then tooling. Impact uses corrected_impact where given.

| rank | id | area | title | impact | effort | verdict |
|---|---|---|---|---|---|---|
| 1 | gc-fix-unmerged | cpu-model | GC fix 23fe91c only on ultmenu2 | High: committed scenarios flip PASS/FAIL on CPU (round 1-2 of 4-6 fail) | S | CONFIRMED |
| 2 | gc-in-window | cpu-model | GC steps inside timed window; 23fe91c alone overcorrects | High: 8-19 ms spikes, false quota kills; k_gc remedy INFERRED | M | CONFIRMED |
| 3 | neg-charge-ticks | cpu-model | Charged calls cost negative CPU | High: false PASS for find/trace/holo-heavy chips (all profiles, 14/19 negative) | S | CONFIRMED |
| 4 | coverage-cpu-inflation | cpu-model | Coverage probes inflate CPU peaks bimodally | High: 5/10 coverage runs >60 %, false fuzz CPU fails | M | CONFIRMED |
| 5 | render-state-not-reset-per-hook | fidelity | Color/material not reset per hook | High: hidden visual bugs (setColor 1762 lines) | S | CONFIRMED |
| 6 | render-hook-guards-missing | fidelity | Render setters work outside render hooks | High: false PASS, chip dies in game; also 'Not in a rendering hook.' text wrong on clear | S | CONFIRMED |
| 7 | holo-create-remove-in-render | fidelity | Holo create/remove in render hook allowed | Med-High: false PASS, client chip dies | S | CONFIRMED |
| 8 | stencil-on-screen | fidelity | Stencil on starfall_screen does not throw | Med: false PASS for new screen chips | S | CONFIRMED |
| 9 | silent-dead-hooks | fidelity | 7 real client hooks never fire, no warning | Med: code in 44 hook.add lines never tested | M | CONFIRMED |
| 10 | net-writetype-size | fidelity | net.writeType charged fixed 64 bits | Med: false PASS for big payloads (0 repo uses) | S | CONFIRMED |
| 11 | net-float-int-wrap | fidelity | Net keeps doubles and unwrapped ints/colors | Med: sync equality and packing bugs hidden | S | CONFIRMED |
| 12 | net-bitsleft-and-len | fidelity | getBitsLeft ignores open message; len too large | Low-Med | S | CONFIRMED |
| 13 | pos-clamp-16384 | fidelity | No ±16384 position clamp | Med: big builds and flung props differ | S | CONFIRMED |
| 14 | render-clear-non-rt | fidelity | render.clear paints on screen/HUD; no black default in RT | Med: wrong pictures and LAYOUT checks | S | CONFIRMED |
| 15 | getresolution-outside-render | fidelity | getResolution outside hook returns 512x512 | Med: wrong cached layout (232 uses) | S | CONFIRMED |
| 16 | holo-draw-burst | fidelity | Hologram:draw has no 200/frame burst | Low: already listed UNSIMULATED | S | CONFIRMED |
| 17 | format-table-vector | fidelity | string.format('%s', Vector) allowed | Med if confirmed in game (904 format lines) | S | CONFIRMED (sim side), game INFERRED |
| 18 | limit-error-texts | fidelity | Limit error texts differ; no 128 hook cap; no hook name type check | Med: err.message matching wrong; hook cap missing | S | CONFIRMED |
| 19 | props-left | fidelity | propsLeft returns 100, real <= 4 | Low (1 use) | S | CONFIRMED |
| 20 | per-player-pools | fidelity | Limits counted per instance, SF per player | Net burst, fonts, RTs, props burst have no knob; holo/timer already have holo_limit/timer_limit | M | PARTLY |
| 21 | lua-scale-spread | cpu-model | One lua_scale; per-op error up to ~7x | Med: 6 of 16 Lua tests off by >2x | M | PARTLY |
| 22 | probe-arg-pollution | cpu-model | cpu_probe setter cost includes argument building | Med: blocks flat game_us charging (double count) | S | CONFIRMED |
| 23 | charge-coverage | cpu-model | 19 of ~2248 API functions charged | Med: render/net cost invisible (INFERRED size) | M | CONFIRMED |
| 24 | insn-count-model | cpu-model | Deterministic bytecode-count CPU mode | High if it works; gain size INFERRED | L | PARTLY |
| 25 | noise-reporting | cpu-model | CPU verdicts from one noisy run; no --repeat | Med: PASS/DEAD flips near quota | S | CONFIRMED |
| 26 | host-speed-not-normalized | cpu-model | No per-host calibration of cpuScale | Med: size INFERRED (~10-20 %) | M | PARTLY |
| 27 | profile-staleness | cpu-model | Charges tied to old sim build; public has no sim_us/game_us | Med: silent CPU shift per sim edit | S | CONFIRMED |
| 28 | luajit-unpinned | cpu-model | LuaJIT built from unpinned HEAD | Med: CPU shifts across machines | S | CONFIRMED |
| 29 | cov-hook-fallback-200-locals | speed | Coverage falls to line hook on big chips | High: gman fuzz ~7x slower (INFERRED gain) | S | CONFIRMED |
| 30 | fuzz-no-coverage-ignored | speed | fuzz --no-coverage still collects coverage | Med | S | CONFIRMED |
| 31 | lazy-probeenv | speed | probeEnv rebuilds all snapshots per sample | Med: -17..-45 % sim time (INFERRED) | S | CONFIRMED |
| 32 | map-load-string-wrapper-aabb | speed | Map preload 0.9-1.45 s per process | Med: ~0.6-0.9 s per run on maps | S | CONFIRMED |
| 33 | warmup-doubles-run | speed | Every run executes twice (warm-up) | Med: daemon gain INFERRED | M | CONFIRMED |
| 34 | mesh-gc-overhead | speed | Resident map mesh slows GC 12-40 % | Med, not re-run | M | UNVERIFIED |
| 35 | textw-memo | speed | textW per-char gmatch on every draw | Low-Med; lowers reported CPU % | S | PARTLY |
| 36 | chunk-bytecode-cache | speed | Chip source re-parsed per instance per run | Low: ~5 % | S | CONFIRMED |
| 37 | root-walk-cap | speed | --root loads every file; 800 cap broken | Low-Med: 15 MB job with wrong root | S | CONFIRMED |
| 38 | fuzz-flaky-exit1 | tooling | fuzz exits 1 when all fails are FLAKY | Med: blocks commits | S | CONFIRMED |
| 39 | cfg-override-spurious-warn | tooling | False 'override ignored' warns on multi-file chips | Med: max_warnings and warning-based scores broken | S | CONFIRMED |
| 40 | cfg-typo-silent-pass | tooling | Unknown CFG key only warns; opt reports it as BEST | Med | S | CONFIRMED |
| 41 | cfg-second-table-bundle | tooling | Only first `local CFG` per file wrapped | Med: bundle differs from source | S | CONFIRMED |
| 42 | scenario-unknown-keys | tooling | Misspelled scenario keys ignored | Med: wrong quota, no-op expects | S | CONFIRMED |
| 43 | scenario-schema-crash | tooling | Bad key type gives 'SIM FAILURE (bug in sfsim)' | Low-Med | S | CONFIRMED |
| 44 | root-outside-crash | tooling | Chip outside --root gives nil index crash | Low | S | CONFIRMED |
| 45 | fuzz-rules-format | tooling | --rules list crashes; {expect:{asserts}} gives 0 rules | Med: silent pass | S | CONFIRMED |
| 46 | opt-exhausted-space | tooling | opt says '401 generations' on exhausted space | Low | S | CONFIRMED |
| 47 | report-prints-truncated | tooling | PRINTS cut to 8 lines with no marker | Low-Med | S | CONFIRMED |
| 48 | json-stdout-polluted | tooling | --json stdout starts with a WARN line | Low-Med | S | CONFIRMED |
| 49 | outdir-collision | tooling | Output dir keyed by basename | Low-Med | S | CONFIRMED |
| 50 | bench-counts-startup | tooling | bench/opt runs/s include worker startup | Low | S | CONFIRMED |
| 51 | no-push-gate | ci | No CI on push | High for regressions | M | CONFIRMED |
| 52 | no-scenario-manifest | ci | No scenario-to-chip mapping or baseline schema | Med: blocks the gate | M | CONFIRMED |
| 53 | selftest-coverage-gaps | ci | selftest misses worldmesh, file lib, 2 examples | Med (coverage % not re-run) | S | PARTLY |
| 54 | gmodtests-not-in-ci | ci | gmod_tests runner never run automatically | Low-Med | S | CONFIRMED |
| 55 | gmod-ci-unmerged-broken | ci | gmod-ci workflow unmerged, idles 288 s | Low-Med | S | CONFIRMED |
| 56 | calibration-loop | ci | Automated sim-vs-real calibration | Med; needs gmod-ci merge first | L | PARTLY |
| 57 | farm-cpu-noise | ci | sim-farm ranks by single run | Low: only CPU-scored searches | S | PARTLY |
| 58 | no-bundle-tool | tooling | sf_bundle.py/sf_check.py missing | Med: hand bundles drift (new tool: ask user) | M | CONFIRMED |
| 59 | fidelity-doc-stale | docs | fidelity.md wrong on method regex and limit texts | Low-Med | S | CONFIRMED |
| 60 | cpu-doc-drift | docs | fidelity/cpu.md numbers differ from profiles | Low-Med | S | CONFIRMED |
| 61 | tracked-bak-files | tooling | Two .bak files tracked in git | Low | S | CONFIRMED |

## 3. Per finding

Format: E = evidence, P = proposal, T = proof test (must fail on old code first).

### CPU model

**gc-fix-unmerged**
- E: 23fe91c only on origin/ultmenu2 (`git branch -r --contains`). 0 `gc_in_cpu` hits in HEAD core.lua. battlesim round on HEAD, 4 runs: peak 49.8/50.9/50.4/71.2 %, 1 FAIL. Finder: round HEAD 35.9-64.6 vs patch 18.6-29.1; talon spawn HEAD 2 FAIL of 4 vs patch all pass.
- P: Cherry-pick only the core.lua hunk of 23fe91c. Leave tools/drift.py. Re-baseline results/*.json CPU. Do it with gc-in-window additions and a profile refit.
- T: battlesim round x10. HEAD: max/min peak > 1.5 and >= 1 FAIL. After: all pass, max/min < 1.6.

**gc-in-window**
- E: B2_base x8 HEAD avg 683-1168 us (CV 15.1 %), max 8519-19469 us. With 23fe91c: avg 240-368, max 563-1162. alloc.txt: CPU 1527 -> 451 ms (3.4x lower), RSS 26 -> 293 MB. Profiles were fitted with GC inside the window (sfsim.py:841-854).
- P: Merge 23fe91c plus (1) charge KB allocated x k_gc (fit from a new alloc probe), (2) restart GC inside the call if growth > 64 MB, (3) refit dedicated/x64/singleplayer in the same GC mode.
- T: (a) B2_base x8: tick max < 3x tick avg in each run (HEAD fails). (b) alloc.txt: CPU within 1.5x of game alloc cost and RSS < 100 MB (23fe91c alone fails RSS).

**neg-charge-ticks** (dup: negative-cpu-charges)
- E: cpuprofile.lua:30-43 (charge at :36-40, no clamp). Charges: find.byClass -28.28, trace.line -18.41, Hologram.setPos -2.10, setAngles -1.99. Negative counts: public 14/19, dedicated 14/19, x64 8/19, singleplayer 9/17. neg.txt (200x find.byClass/tick, public): `tick -2604us avg/8243us max x66`, peak 0 %. neg/main.txt: `think -2160us avg`, RESULT PASS. results/sfcore_bench.json B3 public 'INVALID: base avg negative'.
- P: In the cpuprofile wrapper, time orig(...), remove that span from chip time, charge flat game_us[key]. Add game_us to cpu_public.json. Clamp each call's net cost >= 0. Fix probe-arg-pollution first to avoid double count.
- T: neg.txt, dedicated: tick avg >= 272 us (200 x game_us find_byClass) and every hook avg > 0. HEAD: -2043..-2917 us.

**coverage-cpu-inflation**
- E: chips/sfcore/demo.txt + scores/sfcore/demo.json, 10 runs each. SFSIM_COVERAGE=0: peak 19.8-30.1 %. =1: 34.8 37.4 74.8 24.1 24.4 62.1 101.5 34.6 74.5 77.6. Probe mode not compensated (core.lua:310-330 compensates only the line hook). results/sfcore.json: 10 CPU fails, all FLAKY. Cause INFERRED.
- P: fuzz.py classify(): ignore the cpu oracle on coverage runs. Raise 'cpu' only if a non-coverage re-run exceeds 100 %.
- T: 60 s fuzz of sfcore reports 0 cpu fails (now 10 flaky).

**noise-reporting** (dup: cpu-noise-single-call)
- E: B2_base sequential mean 900 us CV 15.1 %; 4-parallel mean 703 us. Quota kill on one run's EMA (core.lua:278, :412). fuzz.py:230 uses one run. No --repeat in sfsim.py. battlesim round bs_step max 1180-3924 us over 4 runs.
- P: `run --repeat N` (median, min/max; default 3 when track.cpu or peak > 70 %). Fuzz re-runs a cpu finding 3x and keeps it only if the median > 100 %. Pin CPU affinity for CPU scenarios.
- T: B2_base --repeat 5, 4 times: spread of medians < 1.2x (single runs today 1.71x).

**lua-scale-spread**
- E: game_us/sim_us in cpu_dedicated.json (lua_scale 4.908): Vector_getLength 1.4 ... Vector_dot 33.7. 6 of 16 CPU_LUA_TESTS off by > 2x (sfsim.py:813).
- P: lua_scale per class (pure Lua arith/call/bit; vector methods; string/table builtins). Charge vector methods flat. Long term: insn-count-model.
- T: Each CPU_LUA_TESTS item predicts game_us within 2x. HEAD: 6 of 16 fail.

**probe-arg-pollution**
- E: cpu_probe.txt:43-49 builds Vector/Angle/Color inside the timed loop; run() at :57-62 subtracts only a noop. Vector_new 0.3467 + Vector_add 0.5162 = 0.86 of Holo_setPos 2.1196. Setter-only cost 1.25 us INFERRED.
- P: Pre-build argument pools outside the loop. Keep a same-value variant. Re-measure in game (NEEDS_IN_GAME).
- T: In sim, Holo_setPos_pool vs Holo_setPos differ by about Vector_new+Vector_add sim cost.

**charge-coverage**
- E: cpuprofile.lua:24-28 KEYS = 19. api_index.tsv 2248 rows. Call sites: render.set* 3221, render.draw* 2031, net.write* 1467.
- P: Probe v2 (server: net, setParent, setScale, setMaterial, timer, coroutine, cpuUsed, physobj). New client render probe in a render hook. Add results as flat game_us.
- T: 500 drawRect/frame HUD chip: sim client CPU within 2x of in-game probe (NEEDS_IN_GAME).

**insn-count-model**
- E: Time noise confirmed (sfcore demo peak 19.8-30.1 %). Count-mode 0.05 % spread from finder scratch, not reproduced (INFERRED).
- P: cfg cpu_model='count': debug.sethook count K=50-100 on chip env only; cost = insns x us_per_insn + sum of API game_us. Keep wall_limit.
- T: B2_base x8 in count mode: max/min tick avg < 1.01 (time mode 1.71).

**host-speed-not-normalized**
- E: cpuprofile.lua:108 run.cpuScale = p.lua_scale. No calibration code (grep). Per-host ratios 0.78-1.05x INFERRED.
- P: At worker start, time the probe micro-loops (~20 ms) and scale cpuScale by stored/host. Report the factor.
- T: mech/tune.json under contention vs idle: normalized peak differs < 15 %.

**profile-staleness**
- E: sim_us dedicated/x64/singleplayer: find_byClass 6.04/0.68/0.65; Entity_localToWorld 0.23/1.78/1.69. sfsim.py:857 charge = game - scale*sim. cpu_public.json has no sim_us/game_us.
- P: Store engine hash + sim_us per profile. Add `sfsim.py cpu-check` (warn > 1.5x drift). Advisory once charging is flat game_us.
- T: cpu-check on HEAD flags find_byClass.

**luajit-unpinned**
- E: sfsim.py:64 `git clone --depth 1` LuaJIT, no ref. sim-farm.yml:67 cache key hashes only sfsim.py.
- P: Pin a LuaJIT commit, print it in stats, add it to the cache key.
- T: Two fresh builds print the same version string.

### Fidelity

**render-state-not-reset-per-hook**
- E: render.lua:40-44 sets r.col once; renderFrame (render.lua:450-455) resets only mstack and scissor. SF libs_cl/render.lua:565-570 prepareRender resets color, SetColorMaterial, NoTexture. colorleak.txt: FRAME1 255,255,255 / FRAME2 255,0,0 / FRAME3 255,0,0.
- P: Before each S.runHook in renderFrame and the 3D hook loop: r.col={255,255,255,255}, r.mat=nil. Keep font.
- T: colorleak.txt frame 2 prints 255,255,255.

**render-hook-guards-missing**
- E: probes/render_out.txt (client main chunk): overrideBlend, depthRange, setMaterial, clearDepth, setStencilEnable, setBlend print ok. SF render.lua:2087/2100/2107/1430 'Not in a rendering hook.'; :670, :1072, :1131, :2858 'Not in rendering hook.'. Sim render.clear uses the wrong text.
- P: Add the in-hook guard to these setters with SF's exact text per function. Option: generate the list from SF source in build-api.
- T: render_out.txt: each listed function prints SF's text.

**holo-create-remove-in-render**
- E: holorender.txt in drawhud: CREATE_IN_RENDER ok=true, REMOVE_IN_RENDER ok=true. SF hologram.lua:111, :558, :568.
- P: In H.create and hologram remove: client + in render hook -> error with SF text, level 2.
- T: holorender.txt both ok=false with SF texts.

**stencil-on-screen**
- E: sfsim render.lua:302,357,358 empty stencil functions. SF render.lua:671-797 throws when noStencil and not usingRT; starfall_screen/cl_init.lua:82 sets noStencil. Not tested in game.
- P: Set noStencil during screen 'render'; set usingRT inside RT; throw 'Stencil operations must be used inside RenderTarget or HUD'.
- T: Screen render hook calling setStencilEnable(true) errors.

**silent-dead-hooks**
- E: deadhooks.txt: `FIRED drawhud=24 predrawhud=24`; no warning for setupworldfog, hudshoulddraw, inputbindpressed, renderscene, predrawviewmodels, predrawplayer, postdrawplayer. Names only in sfapi.lua:280-366. 44 repo hook.add lines.
- P: Short: list each registered-but-never-fired hook under UNSIMULATED. Then fire setupworldfog, predrawviewmodels, hudshoulddraw per client frame with HUD; inputbindpressed from key events.
- T: deadhooks.txt report lists the unfired hooks or shows counts > 0.

**net-writetype-size**
- E: libs.lua:1051 `w("Type", 64, v)`. SF net.lua:300-306 writes uint32 + compressed data. nettype.txt (3000 floats): `ok=true bitsleft=79856`; same via writeTable fails at 215864 bits. Real compressed size INFERRED (LZMA).
- P: Charge 32 + estimate*8 bits and run the NETMAX check; share a size helper with writeTable.
- T: nettype.txt errors 'Net message size is too large!'.

**net-float-int-wrap**
- E: net_bytesleft.txt: `FLOAT 0.10000000000000001 INT8(300)=300 COLOR.r(300)=300`. libs.lua:1029-1046. SF net.lua:180, :579, :617. Real: 0.10000000149011612, 44, 44.
- P: float32 rounding on readFloat/Vector/Angle/Matrix; n-bit two's complement for writeInt; floor(v)%256 for color.
- T: probe prints 0.10000000149011612, 44, 44.

**net-bitsleft-and-len**
- E: libs.lua:1071 returns burst only: `BITSLEFT before=80000 afterwrite=80000`. libs.lua:1176/1181 passes m.bits as len (7360; payload 7280). SF net.lua:668,674,107.
- P: Subtract open message bits; pass m.bits - 64 - (#name+1)*8 as len.
- T: afterwrite = 72712; receiver len = 7280.

**pos-clamp-16384**
- E: clamp.txt: `HOLO_SETPOS 20000 -30000 5`, `HOLO_CREATE 1000000 0 0`, `PROP_CREATE 0 0 50000`. SF sflib.lua:1965 and callers. No clampPos in engine.
- P: S.clampPos; call it in H.create, PRP.create, spawnVehicle, createSent, setPos/setLocalPos setters.
- T: clamp.txt prints 16384 -16384 5 / 16384 0 0 / 0 0 16384.

**render-clear-non-rt**
- E: sfsim render.lua:290-299 clears on any surface, paints only with col. SF render.lua:1429-1435 clears only in RT, default (0,0,0,255). Proof test not run.
- P: No-op unless in RT; default color black.
- T: Screen clear(Color(255,0,0)) with no draws: empty ops. RT clear(): one black rect.

**getresolution-outside-render**
- E: render.lua:306 returns 512,512; probe `RES main 512x512`. SF render.lua:2472-2478 falls back to ScrW/ScrH.
- P: Without rctx return R.cfg.resolution (reuse getGameResolution, render.lua:307).
- T: res.txt main prints 1920x1080.

**holo-draw-burst**
- E: libs.lua:680 HL.draw = S.unsim. SF hologram.lua:35 burst 200/frame, :328 use(1). Probe HOLODRAW300 ok=true. Already flagged UNSIMULATED.
- P: Per-frame Burst('holograms_draw','rendered holograms',200,200) in rules.lua; use(1) in HL.draw.
- T: holodraw.txt ok=false with 'The rendered holograms burst limit has been exceeded.'.

**format-table-vector**
- E: strprobe.txt: `format.vector -> ok`, `format.table -> Cannot use table in string.format!`. gmodlib.lua:30 istable excludes V/A/Color; sf_safestring.lua:33 uses istable. SF sflib.lua:2340-2342. Game INFERRED.
- P: First add a probe line to chips/fidelity_probes/stdlib_probe.txt and check in game. Then give sf_safestring format its own table test.
- T: After game check, format.vector prints the error.

**limit-error-texts**
- E: limits.txt: sim 'Can't spawn holograms, maximum of 200 reached.' vs SF 'The holograms limit has been reached. (200)'; timer text missing '.'; RT 'Rendertarget limit reached' (render.lua:263) vs 'The Render targets limit has been reached. (20)'; font render.lua:88 vs 'You have reached the max created fonts!'; destroyRenderTarget silent (render.lua:266) vs SF :1293 throw; hooks.txt HOOK130 ok=true vs SF cap 128 (sflib.lua:1184); hook.add name not type-checked (SF hook.lua:718).
- P: Route through rules.lua Limit() with SF labels; fix texts; add the throw, the 128 cap and checkluatype.
- T: limits.txt/hooks.txt print SF strings; HOOK130 ok=false.

**props-left**
- E: libs.lua:748/752 `return 100`; probe PROPSLEFT 100. SF prop.lua:674-677 min(limit, burst 4/4); 0 without prop.create permission.
- P: min(prop_limit or huge, burst value); 0 without permission.
- T: prints 4 at start, 3 after one create.

**per-player-pools**
- E: SF keys net burst, holos, timers, props burst, fonts, RTs by instance.player. sfsim keys by inst (libs.lua:692-698, :1067). holo_limit/timer_limit already exist (libs.lua:691,702,703,968,996). Multi-chip effect INFERRED.
- P: Add scenario knobs for net bits, fonts, RTs, props burst (pre-used amounts). Document holo_limit/timer_limit as the owner-pool stand-in. Later: multi-chip scenarios sharing one owner record.
- T: Scenario pre-using N net bits: chip fails at the remaining budget.

### Speed

**cov-hook-fallback-200-locals**
- E: pre.lua:192 prefix `local __sfcov=__sfcov; `; pre.lua:202 returns nil on 'local variable'. gman: 'main function has more than 200 local variables'; compiles without prefix. core.lua:858 rawsets __sfcov in env. Finder: 2.7 -> 18.9 runs/s (INFERRED, not re-run).
- P: On that compile error, retry with prefix ''. Keep the hook only for the upvalue error.
- T: P.coverProbes(gman) returns nil on HEAD, code with > 2000 probes after.

**fuzz-no-coverage-ignored**
- E: fuzz.py:725 calls self.variant(..., True); variant (:184-186) sets coverage.
- P: Pass self.guided.
- T: Pool stub asserts coverage=false with --no-coverage.

**lazy-probeenv**
- E: sim.lua:638-690 builds entState, harvest(srv), harvest(owner), lastTexts eagerly; sim.lua:885 per track sample. Finder: demo 105-120 -> 62-66 ms (INFERRED).
- P: __index metatable fills heavy fields on first access.
- T: demo.json track {cpu}: wall_ms median -30 %; golden diff of holos/holo(1)/drawn()/L/CL values identical.

**map-load-string-wrapper-aabb**
- E: gmodlib.lua:121-131 wraps string methods with debug.getinfo per call; worldmesh.lua:46-48 uses s:gmatch; :104-113 allocates 9 tables per triangle. PRELOAD_MS 1407/1298/1095 (battlesim, graveltown).
- P: Local string.gmatch/match; separable min/max AABB (exact).
- T: Preload < 600 ms and mesh equal element by element.

**warmup-doubles-run**
- E: main.lua:32 runs S.execute before the real run. Short warm-up changes CPU peaks (finder), so not a safe fix.
- P: Optional warm daemon reusing Pool; fall back to today's path.
- T: Second run wall <= execute + 100 ms, same score/expect/probes.

**mesh-gc-overhead** (UNVERIFIED)
- E: worldmesh.lua:51 one Lua table per triangle; no ffi. RSS 96.7 MB and +12-40 % timings not re-run.
- P: FFI arrays for triangles and bounds; optional binary cache.
- T: gman exec with mesh resident within 5 % of no mesh; 10k random traces identical.

**textw-memo**
- E: render.lua:24-28 per-char s:gmatch via wrapper; render.lua:110,220. Gain INFERRED.
- P: Local string.gmatch + width memo (capped). Re-check CPU fidelity scenarios after (lowers CPU %).
- T: Same widths for ASCII+UTF-8 set; battlesim wall_ms -10 %.

**chunk-bytecode-cache**
- E: core.lua:835 loadchunk per runFile. lc.lua: gman loadstring 3.03 ms vs bytecode 0.14 ms.
- P: Cache string.dump per final source; keep '@SF:<path>' chunk name.
- T: Tracebacks keep SF:file.txt:N; gman ms/run -4 %.

**root-walk-cap**
- E: sfsim.py:89-100 break leaves only the inner loop. load_chip(spin.txt,'.') -> 231 files, 14,918,019 bytes.
- P: Load the include closure only, or stop the walk and warn.
- T: load_chip(spin.txt,'.') returns 1 file.

### Tooling

**opt-drops-scenario-cfg**
- E: core.lua:928 cfgOver = variant.cfg or job.cfg (replace). sfsim.py:480 variants hold only param keys; :570 same. optc: run PASS; opt 'feasible 0/3, scenario cfg lost: keep=1'; --set keep=42 same.
- P: Merge job.cfg then variant.cfg. Print only param keys in BEST CFG.
- T: optc opt --param tune=1:3: feasible 3/3 (now 0/3). Re-check results/*.json best_cfg made with opt.

**fuzz-flaky-exit1**
- E: fuzz.py:837 `return 1 if fails else 0`; :764-768 keep flaky fails.
- P: Exit 0 (or 4) when all fails are flaky; 'FLAKY only' in END line.
- T: Chip whose only fail is flaky returns rc 0/4.

**cfg-override-spurious-warn**
- E: pre.lua:118-146 wraps first CFG per file; core.lua:766-781 warns per table. R.cfgApplied read at core.lua:768, never set. cfg1 run: values applied and `WARN ... (override ignored) (x3)`; max_warnings:0 -> FAIL.
- P: R.cfgHit[key]; warn once at run end for keys hit by no table. Delete dead R.cfgApplied.
- T: cfg1 with max_warnings:0 PASSes; --set nosuch=1 still warns once.

**cfg-typo-silent-pass**
- E: `run cfg2 --set nosuch=1` PASS rc 0. `opt --param nosuch=1:5` 'BEST CFG nosuch = 2' rc 0. --set without '=' and type change not re-tested.
- P: opt/sweep abort (exit 2) on unknown --param keys. run: unknown override key is an error unless --allow-missing-cfg.
- T: opt with nosuch exits 2 'unknown CFG key nosuch'.

**cfg-second-table-bundle**
- E: pre.lua ~141-146 returns after first match. cfg2 `--set b=7` -> 'b 2' + WARN, PASS.
- P: Wrap every top-level `local CFG = {` in a file, or error on a second one.
- T: cfg2 --set b=7 prints 'b 7', no warning.

**scenario-unknown-keys**
- E: sfsim.py:143-149 copies any key. cfg2/t.json (duraton, cpu_profle, expct): PASS, quota 5000 us.
- P: Known-key set from scenario.md; exit 2 on unknown (allow `_`/`x_` prefix).
- T: t.json exits 2 naming the three keys.

**scenario-schema-crash**
- E: players as list: `SIM FAILURE (bug in sfsim, not your chip): .../sim.lua:21`.
- P: Type-check top-level keys in sfsim.py before launch.
- T: Exit 2 with a scenario message.

**root-outside-crash**
- E: `run cfg2/main.txt --root chips/_selftest` -> `sim.lua:129: attempt to index a nil value`. sfsim.py:101 no '..' check.
- P: Exit 'chip is not under --root'.
- T: Exit 2, no SIM FAILURE.

**fuzz-rules-format**
- E: fuzz.py:142. List -> AttributeError rc 2. {expect:{asserts}} -> 'unique fails 0' rc 0.
- P: Accept list, {asserts}, {expect:{asserts}}; error otherwise. Optional cfg_ranges/pin_cfg (not checked).
- T: r2.json gives 1 rule fail; r1.json no crash.

**opt-exhausted-space**
- E: `--param tune=1:3 --budget 6` -> '3 runs ... (401 generations)'. Loop sfsim.py ~506-526.
- P: Grid for small int ranges; stop on 2 empty batches; print 'space exhausted (N combos)'.
- T: Output says grid/exhausted.

**report-prints-truncated**
- E: sfsim.py:348-350 `pr[:(40 if verbose else 8)]`; render_out 'PRINTS (10)' listed 8.
- P: Add '… N more (see report.json or --verbose)'.
- T: render_out output contains '2 more'.

**json-stdout-polluted**
- E: story.py:124 prints WARN to stdout; json.load fails line 1 col 1.
- P: Print warnings to stderr.
- T: `run --no-story --json | json.load` exits 0.

**outdir-collision**
- E: cfg1/main.txt and cfg2/main.txt both 'OUT /tmp/sfsim/main.txt'.
- P: Add sha1(abs path)[:8] to the dir name.
- T: Two main.txt chips get different OUT paths.

**bench-counts-startup**
- E: sfsim.py:600-604 t0 after Pool(); main.lua:27-31 preload + warm-up. holo_arm bench -n 8: 62 runs/s; -n 64: 443 runs/s.
- P: Workers print 'ready'; report startup_s and steady runs/s apart.
- T: -n 8 and -n 64 steady runs/s within 15 %.

**no-bundle-tool**
- E: SKILL.md:20,66,74 reference sf_check.py/sf_bundle.py; none exist. results/gman.json:16. sf-implementer.md:24 says .lua, bundles are .txt.
- P: `sfsim.py bundle` from load_chip semantics; run bundle and diff report vs source. New tool: ask user.
- T: Bundle of sfcore demo gives same probes/score as multi-file run.

**tracked-bak-files**
- E: git ls-files: SKILL.md.bak-before-story, scripts/sfsim.py.bak-before-story (12346b2).
- P: git rm both (ask user).
- T: `git ls-files sfsim-iterate | grep -c bak` = 0.

### CI and coverage

**no-push-gate**
- E: .github/workflows has only sim-farm.yml (workflow_dispatch). 3 runs ever.
- P: sim-gate.yml on push/PR touching sfsim-iterate/chips/scores: selftest + regress.py over the manifest (errors and expect exact; score 1 % tol; CPU median-of-3 x1.5 or report only). Merge gc fix first.
- T: Revert 4e28691 drag change in scratch: gate red. Unchanged HEAD with gc fix: green 5x.

**no-scenario-manifest**
- E: 0 of 106 scores/*/*.json have "chip". results/ 5 files for 10 folders, different keys. 3 scenarios without expect.
- P: "chip" field per scenario (or manifest.json) and a fixed results schema via `sfsim.py baseline`.
- T: regress.py maps all 106 with 0 errors.

**selftest-coverage-gaps**
- E: sfsim.py:674 omits holo_arm.txt and screen_menu.txt. spin_target / _selftest/spin used by no script. 69.2 % / worldmesh 10.1 % not re-run.
- P: Add both examples; add map trace, file lib and x64 \u{} examples; `selftest --coverage`.
- T: worldmesh coverage >= 70 % after.

**gmodtests-not-in-ci**
- E: tools/gmodtests.lua:2 needs external repos; no workflow uses it. fidelity/errors.md:19 135/143.
- P: Pinned shallow clones in the gate; fail if < 135.
- T: Break string.Explode: job fails.

**gmod-ci-unmerged-broken**
- E: origin/gmod-ci 5d5f286 only. Run 47707676189: install 96 s; 'Run the server' 300 s = timeout. Cache path uses `../gmodds` (not saved). Hang cause INFERRED.
- P: Merge workflow without cache step; wait for result.json then kill srcds; drop copied gman_v26.txt; bump action majors. Ask user.
- T: Run < 3 min; server step < 60 s; same result.json.

**calibration-loop**
- E: sfci.lua:73 (gmod-ci) records GetCPUus once. Manual path: cpu_probe.txt + `sfsim.py cpu-profile` (sfsim.py:824). speedCap/prop_protection comparison not re-run.
- P: After gmod-ci merge: per-Think CPU sampling and print capture in sfci; calibrate.py diffs probe tables and refits on the same runner. Server realm only.
- T: Sim speed cap set to 4000: calibrate flags speedCap.

**farm-cpu-noise**
- E: merge_shards.py:15-16 sorts by one-run score; sim-farm.yml:81. Default scenario has no CPU term.
- P: Re-run top-5 cfgs 5x and rank by median.
- T: Top-1 re-run reproduces within 2 %.

### Docs

**fidelity-doc-stale**
- E: references/fidelity.md:19 'Method calls (s:match()) are not checked'; strprobe shows they throw 'Regex is too complex!'. fidelity.md:12 claims SF's limit texts.
- P: Fix both rows. Add rows for open gaps in this file until fixed.
- T: grep for the method-call 'not checked' claim returns nothing.

**cpu-doc-drift**
- E: fidelity/cpu.md:12 lua_scale 6.757 (json 4.908); :23 Entity_getPos 0.42 (0.2733); :24 Holo_setPos 2.95 (2.1196); :29 prop_create 491.75 (452.71); :30 holo_create 145.93 (287.98); :59 6.8.
- P: Generate the tables from the json; re-run the 4 validation chips; mark the old row superseded.
- T: Script check: all cpu.md numbers equal the json.

## 4. Unmerged sim work on other branches

| branch | commit | content | action |
|---|---|---|---|
| origin/ultmenu2 | 23fe91c | core.lua: collectgarbage stop/restart around S.call (+10 lines); also tools/drift.py and chip 45e3199 | Cherry-pick the core.lua hunk only, with gc-in-window additions and a profile refit. Leave drift.py and the chip. Ask user. |
| origin/gmod-ci | 5d5f286 | gmod-server.yml, gmod_summary.py, ci/gmod/sfci.lua, job.json, probes/fidelity.txt, chips/gman/gman_v26.txt (10665 lines) | Merge workflow + sfci after fixes in gmod-ci-unmerged-broken. Drop gman_v26.txt copy. Ask user. |
| origin/wip/sfsim-npc | e489676 | WIP NPC/leave work ('npc_impact failing'), +7/-37 vs 4b16373 | Superseded by 4b16373 + 4e28691 on main. Do not merge (would revert tuned physics). Ask user to delete. |
| others (cathedral-v10, claude/*, mocap-v1, genspark_ai_developer) | - | chips/scores/specs only | No sim work. |

## 5. Refuted or duplicate findings

- negative-cpu-charges: duplicate of neg-charge-ticks (merged; adds counts for all 4 profiles).
- cpu-noise-single-call: duplicate of noise-reporting (merged; adds battlesim round per-call max 1180-3924 us).
- gc-fix-unmerged vs gc-in-window: same root cause. gc-fix-unmerged is the merge action; gc-in-window adds allocation charge, RSS cap, refit.
- farm-cpu-noise: shares root cause with gc-in-window and noise-reporting; low on its own.
- startup-misc-not-worth: no action. Python import 15 ms, GD.preload 36-49 ms, JSON encode 1.7-8.3 ms (UNVERIFIED). Re-measure only after the map and warm-up fixes.
- No finding was refuted.

## 6. What this audit could not check

- No in-game test. All game-side behavior comes from StarfallEx a631274 source reading. NEEDS_IN_GAME: format-table-vector, stencil-on-screen, probe-arg-pollution setter cost, charge-coverage render/net costs.
- writeType real compressed size (GMod uses LZMA; zlib proxy only).
- Multi-chip per-player pool effects (sfsim loads one chip).
- Count-mode determinism and us_per_insn fit (insn-count-model): finder scratch only.
- Speed gains of lazy-probeenv, map loader fix, coverage probe fix, textw-memo, warm daemon: finder scratch only, not re-run by the verifier.
- mesh-gc-overhead timings and RSS: not re-run (UNVERIFIED).
- selftest line coverage numbers: scratch wrapper, not re-run.
- Per-host CPU ratio and x64/singleplayer lua_scale spreads.
- gmod-ci post-job cache error text, disk size, and the srcds hang cause.
- k_gc allocation charge and its CV effect.
- Client-realm (HUD) CPU calibration: the CI server has a bot owner with no client.
