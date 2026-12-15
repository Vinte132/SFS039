--@name sc/core/events
--@shared

--[[
    EVENTS ─ tiny pub/sub bus.
    Modules talk through events instead of calling each other directly,
    which keeps the dependency graph flat and lets the menu / FX react to
    AI decisions without the AI knowing they exist.

    E.on("sc_kill", fn)          subscribe
    E.emit("sc_kill", npc, how)  publish (iterates a plain array: fast)
]]

local E = {}
local subs = {}   -- event → array of fns

function E.on(name, fn)
    local list = subs[name]
    if not list then list = {}; subs[name] = list end
    list[#list + 1] = fn
    return fn
end

function E.off(name, fn)
    local list = subs[name]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == fn then table.remove(list, i) end
    end
end

function E.emit(name, ...)
    local list = subs[name]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then print("[SC events] '" .. name .. "' handler error: " .. tostring(err)) end
    end
end

return E
