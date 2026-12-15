--@name sc/core/registry
--@shared

--[[
    REGISTRY ─ lazy memoized module loader.

    Why not plain --@include + dofile-at-top style?
      * Eager loading executes every file whether used or not (wasted quota
        at init, the most fragile moment of a chip's life).
      * Globals collide and are slow (every access = _G hash lookup).
      * No dependency graph; refactors silently break load order.

    R.use("server/combat_crush") →
      * resolves to "sprite_companion/server/combat_crush.lua"
      * executes it ONCE (memoized), passing the registry in
      * returns whatever table the module returned
      * detects circular requires and raises a readable error
]]

local Registry = {}
local cache    = {}   -- path → module table
local loading  = {}   -- path → true (circular-dep guard)

local BASE = "sprite_companion/"

local function resolve(name)
    if name:sub(-4) ~= ".lua" then name = name .. ".lua" end
    if name:sub(1, #BASE) ~= BASE then name = BASE .. name end
    return name
end

--- Load (once) and return a module table.
function Registry.use(name)
    local path = resolve(name)

    local hit = cache[path]
    if hit ~= nil then return hit end

    if loading[path] then
        error("[SC registry] circular dependency on '" .. path .. "'")
    end
    loading[path] = true

    local ok, mod = pcall(require, path)
    loading[path] = nil

    if not ok then
        error("[SC registry] failed loading '" .. path .. "': " .. tostring(mod))
    end
    if mod == nil or mod == true then mod = {} end

    cache[path] = mod
    return mod
end

--- Optional module: returns nil instead of erroring (feature toggles).
function Registry.try(name)
    local ok, mod = pcall(Registry.use, name)
    return ok and mod or nil
end

--- Replace a cached module (testing / live-patching from console).
function Registry.swap(name, mod)
    cache[resolve(name)] = mod
end

function Registry.loaded()
    local out = {}
    for k in pairs(cache) do out[#out + 1] = k end
    return out
end

return Registry
