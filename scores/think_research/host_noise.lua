-- Host noise check outside the sim: plain LuaJIT (the sim's binary), jit off, count hook 20000, the same loop as
-- probe_floor_hooks MODE=load, 800 calls 14 ms apart; per-call os.clock CPU x lua_scale (5.421 public, 16.299 x64).
-- Run: /root/.cache/sfsim/LuaJIT/src/luajit scores/think_research/host_noise.lua <LOAD> [scale]
jit.off()
local LOAD, scale = tonumber(arg[1]) or 16000, tonumber(arg[2]) or 5.421
local sink = 0
local function body() local a = 0 for i = 1, LOAD do a = a + i * 0.5 - 1 end sink = a end
jit.off(body)
debug.sethook(function() end, "", 20000)
local ffi = require("ffi")
ffi.cdef("int usleep(unsigned int);")
local t = {}
for k = 1, 800 do
  local c0 = os.clock() body() local c1 = os.clock()
  t[k] = (c1 - c0) * 1e6 * scale
  ffi.C.usleep(14000)
end
debug.sethook()
local s = {} for k = 67, 800 do s[#s + 1] = t[k] end
local sum = 0 for _, v in ipairs(s) do sum = sum + v end
table.sort(s)
local avg = sum / #s
print(string.format("LOAD %d scale %.3f: avg %.1f p50 %.1f p99 %.1f max %.1f max-avg %.1f p99-avg %.1f", LOAD, scale, avg, s[math.ceil(#s*0.5)], s[math.ceil(#s*0.99)], s[#s], s[#s]-avg, s[math.ceil(#s*0.99)]-avg))
