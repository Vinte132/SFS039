# Multi-utilization: where a chip's work can go, encoding, and the mu_core scheduler

Research note, 2026-12-20. API facts are from the StarfallEx index in this repo (`sfsim-iterate/scripts/engine/api_index.tsv`)
and the StarfallEx source (master). Sizes are measured on `chips/gman_ascendant/gman_v28_4.txt`. Nothing here was run in game.

## 1. Where work can go (and what StarfallEx allows)
| Target | Method | In StarfallEx | Note |
|---|---|---|---|
| Game engine | Hologram velocity / spin (`setLocalVelocity`, `setLocalAngularVelocity`) | **server only** | Not for client holograms (G-Man's dust, debris, effects are client holograms). A server hologram costs the 1200 us server quota, the server's hologram limit and networking. |
| Game engine | Parenting (move one parent, children follow) | shared | One write for a group. |
| Game engine | Model animation (`Hologram:setAnimation`) | shared | The engine plays a model's own sequence. Only for models that have sequences. |
| Game engine | Particles (velocity, gravity, fade at birth) | client | Already used. Cost left = the spawn calls. Meter: `particle.particleEmittersLeft`. |
| GPU | Render target as a cached picture (`render.createRenderTarget`, 1024 x 1024) | client | The v28.4 HUD cells. Only pays for pictures that change a few times a second or less. |
| GPU | Baked mesh (`mesh.createFromTable`), moved by one matrix | client | The Ronin parts, dust shapes. Meter: `mesh.trianglesLeft`. |
| GPU | Skinned mesh (`mesh.createEmptySkinned`, `mesh.writeBoneData`) | client / shared | In the API. Not tested here. The direct answer to bone posing in Lua. |
| GPU | Material values (`Material:setMatrix`, `setFloat`, `setVector`) | client | One call scrolls or scales a texture on every surface that uses the material. |
| GPU | Custom shaders, vertex animation textures | **no** | `material.create` allows a fixed list of shaders; `screenspace_general` is not on it. Garry's Mod loads custom shaders only from game files, a map or a Workshop addon. |
| RAM | Lookup tables, baked poses, reused tables and strings | shared | Meters: `ramUsed`, `ramMax` (limit `sf_ram_max`, 1 500 000 kB by default). RAM is the budget with the most room. |
| Disk | Save a built result, load it at the next spawn (`file`) | client | For one-time builds (dust shapes, decoded mesh). |
| Other machines | Visual work on each client, small state from the server | shared | Each client has its own quota. Already the chip's layout. |
| Lua itself | Plain `for` loops; no closures, `unpack` or `pairs` in hot loops | - | LuaJIT cannot compile some operations and falls back to the interpreter. |

## 2. Encoding
StarfallEx has: `bit.stringstream` (binary read / write), `bit.compress` / `bit.decompress` (LZMA), `http.base64Encode` /
`Decode`, `json`, typed `net.write*` (bit-exact ints), `net.writeStream`.

Measured on v28.4 (6.04 MB): code 0.72 MB (12 %), packed data 5.32 MB (88 %), all base64.
| Asset kind | base64 now | raw | LZMA of raw | saving |
|---|---|---|---|---|
| Ronin mesh (47 193 vertices, 17 bytes each, 51 154 triangles) | 1.55 MB | 1.17 MB | 0.83 MB | 28 % |
| 6 effect meshes | 1.15 MB | 0.86 MB | 0.53 MB | 38 % |
| 9 textures (already compressed images) | 2.58 MB | 1.93 MB | 1.93 MB | 0 to 2 % |
| all | 5.28 MB | 3.96 MB | 3.30 MB | file 17 % smaller (about 0.9 MB) |
Columns + delta before LZMA (positions, normals, UVs each as their own byte stream): 0.86 MB for the Ronin mesh. No gain over plain LZMA.
Verdict: the mesh is already quantized (16-bit positions and UVs, 8-bit normals and tangents); the textures are already
compressed. LZMA on the meshes would make the file 17 % smaller and add a decompress at spawn. Small. Not done.

Net: the usual methods are fewer bits per value (quantization) and sending only what changed (delta). The v28.0 pass
already cut networking; no new measurement here.

## 3. mu_core (`chips/multi_util/mu_core.txt`): a scheduler for more than one budget
dt_core schedules CPU time. A chip also has RAM, holograms, triangles, net bytes, particle emitters, sounds. mu_core
is asked before the work starts:
- lane = one budget with a meter and a reserve. `M.std()` adds cpu, ram, holo, net and on a client tris, emit, sound, effect.
- cost = `{ lane = amount per unit }`. path = one way to do a job. A job lists its paths best first.
- `M.frame(t)` reads the meters. `M.pick(paths, units)` returns the first path that fits in every lane it uses and how
  many units fit; if none fits, the lane that stopped it. `M.spend` takes the cost. `M.learn` follows a measured cost.
Example: a dust puff = `{ holo = 1, tris = 240, cpu = c1 }`, else `{ emit = 1, cpu = c2 }`, else nothing. Under a
hologram limit it turns into particles by itself; out of emitters too, it is skipped and `M.stats.by.holo` counts it.
The cpu count is a forecast; a loop still stops at its deadline (dt_core's, or `C.current` of the limit).

`mu_core_test.json` (client): PASS, 3 runs. Logic on a controlled lane (fits, order, spend, reserve, denial, no-limit
meter); 6 holograms made with 6 allowed and 0 errors thrown, the other 54 puffs on the second path; a CPU job with a
learned cost stays within 3 % of the limit over its cap.

## Not tested
- mu_core inside G-Man (it is a module and a test, not in the chip).
- The particle emitter meter (sfsim does not model it: the test's second path uses a stand-in lane).
- Skinned meshes, material matrix animation, parenting cost: listed from the API, not measured.

## Next (needs a yes)
1. G-Man: his effects ask mu_core instead of each checking its own limit (dust: mesh puff / sprite / skip; debris;
   afterimages). Gain = no dropped or failed effects at the hologram limit, one place to see which budget is full.
2. A skinned-mesh test chip: one mesh, bone matrices, against the 13 posed parts. This is the only item above aimed at
   the second largest cost (body animation).
