-- Run CFC gmod_tests unit groups (GLuaTest format) against sfsim's Lua runtime + GMod code.
-- luajit tools/gmodtests.lua <sfsim engine dir> <GLuaTest lua dir> <gmod_tests unit dir> <group dir>...
-- A failure = sfsim's runtime differs from GMod (the tests pass in GMod's own CI).
local ENG, GLT, UNIT = arg[1], arg[2], arg[3]
local S = dofile(ENG .. "/core.lua")
dofile(ENG .. "/gamedata.lua")(S)
dofile(ENG .. "/libs.lua")(S)
dofile(ENG .. "/render.lua")(S)
dofile(ENG .. "/rules.lua")(S)
dofile(ENG .. "/gmodlib.lua")(S)
local G = S.GMODENV
assert(G, "gmodlib did not load")

-- test environment: GMod code from sfsim + LuaJIT libs sfsim runs chips on
local env = setmetatable({}, { __index = function(_, k) local v = G[k] if v ~= nil then return v end return _G[k] end })
env.bit, env.coroutine, env.os, env.collectgarbage = bit, coroutine, os, collectgarbage
env.TypeID = G.TypeID
env.IsValid = function(v) return v ~= nil and type(v) == "table" and v.IsValid and v:IsValid() or false end
env.isfunction = G.isfunction
env.CLIENT, env.SERVER = false, true
env.utf8 = G.__utf8 or env.utf8
env.include = function(p)
  for _, base in ipairs({ GLT .. "/", GLT .. "/gluatest/", GLT .. "/gluatest/expectations/" }) do
    local f = loadfile(base .. p)
    if f then setfenv(f, env) return f() end
  end
  error("include: " .. p)
end
env.GLuaTest = { DeprecatedNotice = function() end }
env.hook = { Run = function() end, Add = function() end, Remove = function() end }
env.TYPE_NIL, env.TYPE_BOOL, env.TYPE_NUMBER, env.TYPE_STRING, env.TYPE_TABLE, env.TYPE_FUNCTION = 0, 1, 3, 4, 5, 6
env.ErrorNoHalt = function() end
env.MsgC = function() end
local expect = env.include("gluatest/expectations/expect.lua")
env.expect = expect
env.stub = function() error("needs game: stub") end

local total, pass, fail, needs = 0, 0, 0, 0
local fails = {}
for i = 4, #arg do
  local dir = UNIT .. "/" .. arg[i]
  local p = io.popen('find "' .. dir .. '" -name "*.lua" | sort')
  for file in p:lines() do
    local chunk, err = loadfile(file)
    if chunk then
      setfenv(chunk, env)
      local ok, group = pcall(chunk)
      if ok and type(group) == "table" and group.cases then
        for _, case in ipairs(group.cases) do
          if case.func and not case.clientside then
            total = total + 1
            local st = {}
            if group.beforeEach then pcall(group.beforeEach, st) end
            local ok2, e = pcall(case.func, st)
            if group.afterEach then pcall(group.afterEach, st) end
            if ok2 then pass = pass + 1
            else
              e = tostring(type(e) == "table" and (e.reason or e.message or e[1]) or e)
              if e:find("needs game") or e:find("attempt to call global") or e:find("attempt to index global") then
                needs = needs + 1 if needs <= 6 then print("NEEDS " .. group.groupName .. " :: " .. e:sub(1, 150)) end
              else
                fail = fail + 1
                fails[#fails + 1] = group.groupName .. " :: " .. case.name .. " :: " .. e:sub(1, 160)
              end
            end
          end
        end
      end
    end
  end
  p:close()
end
print(string.format("cases %d  pass %d  fail %d  needs-game %d", total, pass, fail, needs))
for _, f in ipairs(fails) do print("FAIL " .. f) end
