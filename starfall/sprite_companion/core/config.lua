--@name sc/core/config
--@shared

--[[
    CONFIG ─ live config store generated from shared/schema.lua.

    * C.get(key)                → current value (always sanitized)
    * C.set(key, value)         → sets locally AND syncs to other realm
    * C.onChange(key, fn)       → react to changes (modules subscribe)
    * persists to sf_filedata on the client (per-player settings)

    Sync protocol (via batched netmsg):
      client menu edit → "cfg_set" → server validates (owner only) →
      applies → broadcasts "cfg_ack" → all clients apply.
]]

local R      = SC.R
local Schema = R.use("shared/schema")
local N      = R.use("core/netmsg")
local E      = R.use("core/events")

local C = {}
local store     = Schema.defaults()
local listeners = {}   -- key → array of fns

local SAVE_FILE = "sprite_companion_cfg.json"

function C.get(key)
    return store[key]
end

function C.all()
    return store
end

local function applyLocal(key, value)
    local clean = Schema.sanitize(key, value)
    if clean == nil then return false end
    store[key] = clean
    local list = listeners[key]
    if list then
        for i = 1, #list do pcall(list[i], clean, key) end
    end
    E.emit("cfg_changed", key, clean)
    return true
end

function C.onChange(key, fn)
    local list = listeners[key]
    if not list then list = {}; listeners[key] = list end
    list[#list + 1] = fn
    return fn
end

if SERVER then
    -- Only the chip owner may change settings (unless owner_only_cmd off).
    N.receive("cfg_set", function(data, ply)
        if type(data) ~= "table" then return end
        if store.owner_only_cmd and ply ~= owner() then return end
        if applyLocal(data.k, data.v) then
            N.send("cfg_ack", { k = data.k, v = store[data.k] })
        end
    end)

    N.receive("cfg_request_full", function(_, ply)
        N.send("cfg_full", store, ply)
    end)

    function C.set(key, value)
        if applyLocal(key, value) then
            N.send("cfg_ack", { k = key, v = store[key] })
        end
    end
else
    N.receive("cfg_ack", function(data)
        if type(data) ~= "table" then return end
        applyLocal(data.k, data.v)
        C.saveLocal()
    end)

    N.receive("cfg_full", function(data)
        if type(data) ~= "table" then return end
        for k, v in pairs(data) do applyLocal(k, v) end
    end)

    --- Client: request server change (validated there).
    function C.set(key, value)
        N.send("cfg_set", { k = key, v = value })
        applyLocal(key, value) -- optimistic local apply for snappy UI
    end

    function C.saveLocal()
        if not file.canWrite or not pcall(file.write, SAVE_FILE, json.encode(store)) then
            -- file perms not granted; silently skip persistence
        end
    end

    function C.loadLocal()
        local ok, raw = pcall(file.read, SAVE_FILE)
        if ok and raw then
            local okJ, data = pcall(json.decode, raw)
            if okJ and type(data) == "table" then
                for k, v in pairs(data) do
                    if applyLocal(k, v) then
                        N.send("cfg_set", { k = k, v = v })
                    end
                end
            end
        end
        N.send("cfg_request_full", {})
    end

    -- Pull persisted settings shortly after boot.
    timer.simple(1, function() pcall(C.loadLocal) end)
end

return C
