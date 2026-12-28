--@name sc/core/netmsg
--@shared

--[[
    NETMSG ─ batched + throttled wrapper over SF `net`.

    Problems with raw net usage in companion-style chips:
      * config menus spam one message per slider tick → burst-drops
      * FX events fire in clusters (explosion + sound + flash)

    Solution:
      * N.send(tag, payloadTable [, target]) queues messages
      * a scheduler task flushes the queue at a fixed rate, packing
        multiple messages into ONE net message ("sc_batch")
      * receivers register with N.receive(tag, fn)
      * payloads are serialized with json (SF-safe, handles nested tables)
]]

local R = SC.R
local S = R.use("core/scheduler")

local N = {}
local queue    = {}      -- array of {tag=, data=, target=}
local handlers = {}

local FLUSH_INTERVAL = 0.1   -- 10 Hz flush; menus feel instant, net stays calm
local MAX_PER_FLUSH  = 24

function N.receive(tag, fn)
    handlers[tag] = fn
end

--- Queue a message. target: nil = broadcast/server, player = unicast (server only).
function N.send(tag, data, target)
    queue[#queue + 1] = { tag = tag, data = data, target = target }
end

--- Immediate send for latency-critical one-offs (rare).
function N.sendNow(tag, data, target)
    if not net.isStreaming() then
        net.start("sc_batch")
        net.writeString(json.encode({ { tag = tag, data = data } }))
        if SERVER then net.send(target) else net.send() end
    else
        N.send(tag, data, target) -- fall back to queue
    end
end

local function flush()
    if #queue == 0 then return end
    if net.isStreaming() then return end

    -- Group by target so unicast and broadcast don't mix.
    local buckets = {}
    local count = math.min(#queue, MAX_PER_FLUSH)
    for i = 1, count do
        local m = queue[i]
        local key = m.target or "__all__"
        local b = buckets[key]
        if not b then b = { target = m.target, list = {} }; buckets[key] = b end
        b.list[#b.list + 1] = { tag = m.tag, data = m.data }
    end
    -- Remove flushed messages.
    for _ = 1, count do table.remove(queue, 1) end

    for _, b in pairs(buckets) do
        net.start("sc_batch")
        net.writeString(json.encode(b.list))
        if SERVER then net.send(b.target) else net.send() end
    end
end

S.task("netmsg_flush", FLUSH_INTERVAL, flush, true)

net.receive("sc_batch", function(_, ply)
    local ok, list = pcall(json.decode, net.readString())
    if not ok or type(list) ~= "table" then return end
    for i = 1, #list do
        local m = list[i]
        local h = m and handlers[m.tag]
        if h then
            local okH, err = pcall(h, m.data, ply)
            if not okH then print("[SC net] handler '" .. m.tag .. "' error: " .. tostring(err)) end
        end
    end
end)

return N
