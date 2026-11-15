-- sfsim gmodlib: StarfallEx's string / math / table libraries are mostly GMod's own Lua functions
-- (libs_sh/string.lua: string_library.explode = sfstring.Explode, ...). sfsim runs those exact functions:
-- gmodlua/{string,math,table}.lua are copies of garrysmod/lua/includes/extensions from the server, and
-- gmodlib_map.lua (tools/gen_gmodlib_map.py) lists which SF name is which GMod function.
-- They load in their own environment, so sfsim's engine string metatable and globals stay untouched.
return function(S)
local T = S.T
local DIR = S.DIR .. "gmodlua/"

local function copy(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end
local okffi, ffi = pcall(require, "ffi")
local f32box = okffi and ffi.new("float[1]")
local function f32(x) if not f32box then return x end f32box[0] = x return f32box[0] end
local env
env = {
  string = copy(string), math = copy(math), table = copy(table), bit = bit,
  pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring, tonumber = tonumber,
  select = select, unpack = unpack or table.unpack, pcall = pcall, error = error, assert = assert,
  rawget = rawget, rawset = rawset, rawequal = rawequal, setmetatable = setmetatable, debug = debug,
  -- GMod's string.lua edits the shared string metatable; give it a private stand-in
  getmetatable = function(v) if type(v) == "string" then return env.__strmeta end return getmetatable(v) end,
  __strmeta = {},
  Format = string.format,
  isstring = function(v) return type(v) == "string" end,
  isnumber = function(v) return type(v) == "number" end,
  isbool = function(v) return type(v) == "boolean" end,
  isfunction = function(v) return type(v) == "function" end,
  isvector = function(v) return T.isV(v) end,
  isangle = function(v) return T.isA(v) end,
  istable = function(v) return type(v) == "table" and not T.isV(v) and not T.isA(v) and getmetatable(v) ~= "Color" end,
  Vector = function(x, y, z) return T.newV(x or 0, y or 0, z or 0) end,
  Angle = function(p, y, r) return T.newA(p or 0, y or 0, r or 0) end,
  Color = function(r, g, b, a) return T.newC(r or 0, g or 0, b or 0, a or 255) end,
}
env._G = env
-- Lua 5.1 module() for math/ease.lua: module("math.ease", package.seeall)
env.package = { seeall = function(m) setmetatable(m, { __index = env }) end }
env.module = function(name, ...)
  local t = env
  for part in name:gmatch("[^.]+") do t[part] = t[part] or {} t = t[part] end
  for _, f in ipairs({ ... }) do f(t) end
  setfenv(2, t)
end
env.include = function(path)
  local fn = assert(loadfile(DIR .. path))
  setfenv(fn, env)
  return fn()
end

-- StarfallEx helpers used by its SF.SafeStringLib block (sflib.lua), same messages as SF
local TYPEID = { ["nil"] = 0, boolean = 1, number = 3, string = 4, table = 5, ["function"] = 6, thread = 8 }
env.TYPE_NIL, env.TYPE_BOOL, env.TYPE_NUMBER, env.TYPE_STRING, env.TYPE_TABLE, env.TYPE_FUNCTION = 0, 1, 3, 4, 5, 6
local TYPENAME = { [0] = "nil", [1] = "boolean", [3] = "number", [4] = "string", [5] = "table", [6] = "function" }
env.TypeID = function(v) if T.isV(v) then return 10 elseif T.isA(v) then return 11 end return TYPEID[type(v)] or 7 end
env.utf8 = {}  -- sfsim keeps its own string.utf8* functions
env.SF = {
  -- SF.Throw / ThrowTypeError raise SF error objects (pcall returns them as a table)
  Throw = function(msg, level) error(S.makeSFError(msg, (level or 1) + 1), 0) end,
  CheckLuaType = function(val, typ, level, msg)
    if env.TypeID(val) ~= typ then
      level = (level or 1) + 2
      local fname = debug.getinfo(level - 1, "n")
      fname = fname and fname.name or "<unnamed>"
      error(S.makeSFError((msg and #msg > 0 and (msg .. " ") or "") .. "Type mismatch (Expected " .. (TYPENAME[typ] or "?") .. ", got " .. T.typeName(val) .. ") in function " .. fname, level), 0)
    end
  end,
  NormalizePath = S.impl.string and S.impl.string.normalizePath,
}

local ok, err = pcall(function()
  for _, f in ipairs({ "string.lua", "math.lua", "table.lua", "sf_safestring.lua" }) do env.include(f) end
end)
if not ok then
  io.stderr:write("sfsim gmodlib: could not load GMod extensions: " .. tostring(err) .. "\n")
  return
end

local map = dofile(S.DIR .. "gmodlib_map.lua")
local n = 0
S.GMODLIB = {}
for lib, names in pairs(map) do
  local impl = S.impl[lib]
  if impl then
    for name, src in pairs(names) do
      local owner = src[1] == "sfstring" and env.SF.SafeStringLib or env[src[1]]
      local fn = owner and owner[src[2]]
      if type(fn) == "function" and fn ~= string[src[2]] and fn ~= math[src[2]] and fn ~= table[src[2]] then
        impl[name] = fn
        S.GMODLIB[lib .. "." .. name] = true
        n = n + 1
      end
    end
  end
end

-- SF wraps a few GMod math functions around Vectors (libs_sh/math.lua): same GMod code underneath
if S.impl.math and env.math.BSplinePoint then
  -- GMod's math.BSplinePoint (same loop) with sfsim Vectors: GMod's Vector:Add is not an SF method
  S.impl.math.bSplinePoint = function(tDiff, tPoints, tMax)
    local x, y, z = 0, 0, 0
    local tinc = tMax / (#tPoints - 3)
    tDiff = tDiff + tinc
    for j = 1, #tPoints do
      local n = env.math.calcBSplineN(j, 4, tDiff, tinc)
      local p = tPoints[j]
      x, y, z = x + n * p[1], y + n * p[2], z + n * p[3]
    end
    -- the game's result passes through a GMod Vector (32-bit floats) before SF wraps it
    return T.newV(f32(x), f32(y), f32(z))
  end
  S.GMODLIB["math.bSplinePoint"] = true
end

-- SF sets the string metatable to its checked library, so chip code s:gsub(...) gets SF's regex checks.
-- sfsim's engine shares the metatable: pattern methods check who calls (chip chunks are named "SF:...").
do
  local sidx0 = getmetatable("").__index
  local SAFE = env.SF.SafeStringLib
  local getinfo, byte = debug.getinfo, string.byte
  if type(sidx0) == "table" and SAFE then
    for _, name in ipairs({ "find", "match", "gmatch", "gsub" }) do
      local raw, safe = string[name], SAFE[name]
      if safe then
        sidx0[name] = function(s, ...)
          local info = getinfo(2, "S")
          local src = info and info.source
          if src and byte(src, 2) == 83 and byte(src, 3) == 70 and byte(src, 4) == 58 then return safe(s, ...) end -- "@SF:"
          -- a tail call from chip code ("return s:gsub(...)") leaves a C frame (e.g. pcall) as the caller
          if src == "=[C]" then local inst = S.cur if inst and inst.depth and inst.depth > 0 then return safe(s, ...) end end
          return raw(s, ...)
        end
      end
    end
  end
end

-- string values: ("x"):explode() uses the same functions (find/match/gmatch/gsub stay raw for the engine)
local sidx = getmetatable("").__index
if type(sidx) == "table" then
  for name in pairs(map.string or {}) do
    if S.GMODLIB["string." .. name] and name ~= "find" and name ~= "match" and name ~= "gmatch" and name ~= "gsub" then
      sidx[name] = S.impl.string[name]
    end
  end
end
S.GMODLIB_COUNT = n
S.GMODENV = env
end
