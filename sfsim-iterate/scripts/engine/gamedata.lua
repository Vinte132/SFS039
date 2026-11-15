-- sfsim gamedata: real data measured in GMod by the sfsim_dump addon, converted by
-- `sfsim.py import-dump`. Every table loads on first use. Without gamedata/ all lookups return nil
-- and sfsim keeps its built-in guesses.
return function(S)
local DIR = S.DIR .. "gamedata/"
local GD = {}
S.GD = GD

local function lines(name)
  local f = io.open(DIR .. name, "rb")
  if not f then return nil end
  local s = f:read("*a") f:close()
  return s
end

local cache = {}
local function set(kind)
  local t = cache[kind]
  if t ~= nil then return t or nil end
  local s = lines("assets_" .. kind .. ".txt")
  if not s then cache[kind] = false return nil end
  t = {}
  for n in s:gmatch("[^\n]+") do t[n] = true end
  cache[kind] = t
  return t
end

-- models.txt: name x1 y1 z1 x2 y2 z2 mass|- surfmat|-
local models
local function modelTable()
  if models ~= nil then return models or nil end
  local s = lines("models.txt")
  if not s then models = false return nil end
  models = {}
  for name, x1, y1, z1, x2, y2, z2, mass, mat in s:gmatch("(%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)\n") do
    models[name] = { tonumber(x1), tonumber(y1), tonumber(z1), tonumber(x2), tonumber(y2), tonumber(z2), mass = tonumber(mass), mat = mat ~= "-" and mat or nil }
  end
  return models
end

local function normModel(m) return ((m or ""):lower():gsub("\\", "/")) end

function GD.loaded() return modelTable() ~= nil end

-- load everything up front, outside chip calls (lazy loading inside a call was charged as chip CPU)
function GD.preload()
  modelTable()
  for _, k in ipairs({ "models", "materials", "sounds", "soundscripts" }) do set(k) end
  GD.bones("")
  GD.surface("default")
end

-- real record for a model: { x1,y1,z1,x2,y2,z2, mass=, mat= } or nil
function GD.model(m)
  local t = modelTable()
  return t and t[normModel(m)]
end

-- real bounds, or nil when unknown or the model has no size (0 0 0 0 0 0)
function GD.bounds(m)
  local r = GD.model(m)
  if r and (r[4] - r[1]) > 0 then return { r[1], r[2], r[3], r[4], r[5], r[6] } end
end

-- true / false when gamedata knows, nil when there is no gamedata
function GD.modelExists(m)
  local t = set("models")
  if not t then return nil end
  m = normModel(m)
  local rel = m:match("^models/(.+)%.mdl$")
  return rel ~= nil and t[rel] == true
end

local bones
function GD.bones(m)
  if bones == nil then
    local s = lines("bones.txt")
    bones = false
    if s then
      bones = {}
      for line in s:gmatch("[^\n]+") do
        local name, rest = line:match("^([^\t]+)\t(.*)$")
        if name then
          local b = {}
          for n in rest:gmatch("[^\t]+") do b[#b + 1] = n end
          bones[name] = b
        end
      end
    end
  end
  return bones and bones[normModel(m)]
end

-- surface properties: name -> { friction, elasticity, density } (nil without gamedata)
local surfaces
function GD.surface(name)
  if surfaces == nil then
    local s = lines("surfaces.txt")
    surfaces = false
    if s then
      surfaces = {}
      for n, f, e, d in s:gmatch("(%S+) (%S+) (%S+) (%S+)\n") do
        surfaces[n] = { friction = tonumber(f), elasticity = tonumber(e), density = tonumber(d) }
      end
    end
  end
  return surfaces and surfaces[(name or "default"):lower()]
end

-- material name as SF code passes it -> exists? (nil = cannot tell)
function GD.materialExists(name)
  if type(name) ~= "string" or name == "" then return nil end
  local n = name:lower():gsub("\\", "/"):gsub("^materials/", "")
  if n:match("^!") or n:match("^sfsim_mat") or n:match("^https?:") then return nil end
  local ext = n:match("%.(%w+)$")
  if ext and ext ~= "vmt" then return nil end -- .png/.jpg/.vtf: not in the vmt list
  n = n:gsub("%.vmt$", "")
  local t = set("materials")
  if not t then return nil end
  return t[n] == true
end

-- sound path or soundscript name -> exists? (nil = cannot tell)
function GD.soundExists(name)
  if type(name) ~= "string" or name == "" then return nil end
  local n = name:lower():gsub("\\", "/"):gsub("^[%^#@<>%)%*!%?]+", ""):gsub("^sound/", "")
  if n:match("^https?:") then return nil end
  local scripts, files = set("soundscripts"), set("sounds")
  if not scripts or not files then return nil end
  if scripts[n] then return true end
  local base = n:gsub("%.%w+$", "")
  return files[base] == true
end

-- warn (deduped by S.warn) when gamedata says the asset does not exist on the server
function GD.check(kind, name)
  local ok
  if kind == "material" then ok = GD.materialExists(name)
  elseif kind == "sound" then ok = GD.soundExists(name)
  elseif kind == "model" then ok = GD.modelExists(name) end
  if ok == false then
    local what = kind == "material" and "purple/black checkerboard in game"
      or kind == "sound" and "silent in game" or "ERROR model in game"
    S.warn("ASSET " .. kind .. " '" .. name .. "' does not exist on the server (" .. what .. ")")
  end
  return ok
end
end
