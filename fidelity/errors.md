# Errors, pcall and entity removal (2026-11-15)

Found with CFC's gmod_tests (run against sfsim with `tools/gmodtests.lua`) and checked on the local server
with `chips/fidelity_probes/errors_probe.txt` (15/15 lines match; 2 differ only by the chip position).

| Behaviour (game) | sfsim before | sfsim now |
|---|---|---|
| Error text carries the chunk name `SF:file.txt:3: ...` (SF compiles files as `SF:<path>`) | `file.txt:3: ...` | `SF:file.txt:3: ...` |
| `pcall(function() error("a") end)` → `false, "a"` (no position: SF's error keeps the original value) | `"SF:..:3: a"` | `"a"` |
| Library errors under pcall (`SF.Throw`: burst limits, invalid model, file errors) → a plain **table** (`err.message`, `.file`, `.line`, `.traceback`); `print(err)` shows `table: 0x...` | string | table |
| Lua runtime errors (index nil, bad argument to ipairs/unpack) → string | string | string |
| `assert(false, "d")` → `"SF:file:8: d"` | same | same |
| `loadstring` chunks: `SF:<name>` (default `SF:=(load)`) | `@name` | same as game |
| Invalid model: `"[C]:-1: Invalid model: <model>"` | `"Invalid model"` | same as game |
| `ent:remove()`: entity stays valid until the end of the tick (`isValid` true, methods work); hologram count is freed at once | invalid at once | same as game |

Chip rule: read pcall errors as `type(err) == "table" and err.message or err`.

gmod_tests areas StarfallEx exposes (bit, string, math, table, utf8, ipairs/next/pairs/tostring/tonumber/select/type/unpack):
135/143 pass in sfsim's runtime; the rest are GMod-only (`string.NiceName`, which SF does not expose), GMod-version
details (`NiceTime` of invalid input) or harness-only differences (function name `'?'` in direct pcall).
