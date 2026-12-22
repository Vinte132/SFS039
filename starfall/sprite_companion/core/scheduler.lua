--@name sc/core/scheduler
--@shared

--[[
    SCHEDULER ─ the single biggest performance win in the project.

    Instead of N modules each adding their own "think"/"tick" hook (every
    hook crossing is overhead, and each one burns quota even when idle),
    EVERY subsystem registers a task here:

        S.task("targeting", 0.25, fn)   -- run fn every 0.25s
        S.task("movement",  0,    fn)   -- 0 = every frame/tick

    One hook drains the task list. Features:
      * per-task interval → heavy scans (find.byClass) run at 4 Hz while
        movement runs per-tick.
      * CPU budget guard  → if quotaAverage() exceeds `budget` fraction of
        quotaMax(), non-critical tasks are skipped this tick. The chip
        slows down instead of crashing.
      * priority          → critical tasks (movement) marked priority=true
        always run.
      * profiling         → S.report() prints per-task average cost.
]]

local S = {}
local tasks   = {}        -- ordered array
local byName  = {}
local budget  = 0.55      -- use at most ~55% of allowed average quota

local quotaAverage = quotaAverage
local quotaMax     = quotaMax
local timerCurtime = timer.curtime

function S.setBudget(frac)
    budget = math.clamp(frac, 0.1, 0.95)
end

--- Register / replace a task.
-- name     unique id
-- interval seconds between runs (0 = every tick)
-- fn       callback(dt, now)
-- priority true → never skipped by the budget guard
function S.task(name, interval, fn, priority)
    local t = byName[name]
    if not t then
        t = { name = name }
        byName[name] = t
        tasks[#tasks + 1] = t
    end
    t.interval  = interval or 0
    t.fn        = fn
    t.priority  = priority or false
    t.nextRun   = 0
    t.lastRun   = timerCurtime()
    t.costAvg   = 0
    t.enabled   = true
end

function S.enable(name, on)
    local t = byName[name]
    if t then t.enabled = (on ~= false) end
end

function S.remove(name)
    local t = byName[name]
    if not t then return end
    byName[name] = nil
    for i = #tasks, 1, -1 do
        if tasks[i] == t then table.remove(tasks, i) end
    end
end

local function drain()
    local now  = timerCurtime()
    local qMax = quotaMax() * budget

    for i = 1, #tasks do
        local t = tasks[i]
        if t.enabled and now >= t.nextRun then
            -- Budget guard: skip non-priority work when running hot.
            if t.priority or quotaAverage() < qMax then
                local dt = now - t.lastRun
                t.lastRun = now
                t.nextRun = now + t.interval

                local before = quotaUsed()
                local ok, err = pcall(t.fn, dt, now)
                t.costAvg = t.costAvg * 0.95 + (quotaUsed() - before) * 0.05

                if not ok then
                    print("[SC scheduler] task '" .. t.name .. "' error: " .. tostring(err))
                    t.nextRun = now + math.max(t.interval, 1) -- back off on error
                end
            end
        end
    end
end

hook.add("think", "sc_scheduler", drain)

--- Print per-task profiling to console.
function S.report()
    print("[SC scheduler] budget=" .. budget .. " tasks=" .. #tasks)
    for i = 1, #tasks do
        local t = tasks[i]
        print(string.format("  %-20s every %.2fs  avgCost=%.6f  %s",
            t.name, t.interval, t.costAvg, t.enabled and "on" or "OFF"))
    end
end

return S
