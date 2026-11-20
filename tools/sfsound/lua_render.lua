-- harness: luajit lua_render.lua core.txt patch.txt out.wav
local b64 = function(s)
  local A='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'; local m={} for i=1,64 do m[A:sub(i,i)]=i-1 end
  local out, bits, n = {}, 0, 0
  for c in s:gmatch('[%w%+/]') do bits = bits*64 + m[c]; n = n+6
    if n >= 8 then n = n-8; local v = math.floor(bits / 2^n); out[#out+1]=string.char(v); bits = bits - v*2^n end end
  return table.concat(out) end
local core = assert(loadfile(arg[1]))({b64decode=b64})
local patch = assert(loadfile(arg[2]))()
local t=os.clock(); local wav = core.renderWav(patch, nil); local dt=os.clock()-t
local f=io.open(arg[3],'wb'); f:write(wav); f:close()
print(string.format('%s: %.3fs audio rendered in %.3fs (luajit)', patch.name, patch.len, dt))
