-- sfsim engine entry.
--   lua main.lua run   <job.json> [out.json]   one run, full report JSON
--   lua main.lua serve <job.json>              persistent worker: one variant JSON per stdin line -> one result line
local DIR = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./")
local S = dofile(DIR .. "core.lua")
dofile(DIR .. "gamedata.lua")(S)
dofile(DIR .. "libs.lua")(S)
dofile(DIR .. "render.lua")(S)
dofile(DIR .. "rules.lua")(S)
dofile(DIR .. "gmodlib.lua")(S)
dofile(DIR .. "worldmesh.lua")(S)
dofile(DIR .. "sim.lua")(S)
dofile(DIR .. "cpuprofile.lua")(S)
local J = S.J
do
  local f = io.open(DIR .. "sfapi_meta.json")
  if f then local m = J.decode(f:read("*a")) f:close() S.apiCommit = m.commit end
end

local function readFile(p) local f = assert(io.open(p, "rb")) local s = f:read("*a") f:close() return s end

local mode, jobPath, outPath = arg[1], arg[2], arg[3]
if not mode or not jobPath then
  io.stderr:write("usage: main.lua run|serve <job.json> [out.json]\n")
  os.exit(2)
end
local job = S.prepareJob(J.decode(readFile(jobPath)))
if job.jit == false and jit then jit.off() end
S.GD.preload()
if job.world and job.world.map then S.WM.preload(job.world.map) end
-- one hidden warm-up run: sfsim's own first-time work (type tables, JIT warm-up) must not count as chip CPU
if job.warmup ~= false then pcall(S.execute, job, job.variant) end

local function compact(rep, i)
  local e1 = rep.errors[1]
  local cpu = 0
  for _, c in ipairs(rep.cpu or {}) do if c.peak_pct > cpu then cpu = c.peak_pct end end
  return {
    i = i, score = rep.score, score_error = rep.score_error, errors = #rep.errors, warnings = #rep.warnings,
    err = e1 and ((e1.where or "") .. " " .. e1.msg):sub(1, 200) or nil, cpu = cpu,
    expect = rep.expect and rep.expect.pass, fails = rep.expect and #rep.expect.fails > 0 and rep.expect.fails or nil,
    probes = rep.probes, ms = rep.stats.wall_ms,
  }
end

if mode == "run" then
  local ok, rep = pcall(S.execute, job, job.variant)
  if not ok then
    rep = { sim_failure = tostring(rep), errors = {}, warnings = {} }
  end
  local s = J.encode(rep)
  if outPath then local f = assert(io.open(outPath, "wb")) f:write(s) f:close() else io.write(s, "\n") end
elseif mode == "serve" then
  io.stdout:setvbuf("full")
  for line in io.lines() do
    if line == "" then break end
    local okd, v = pcall(J.decode, line)
    local res
    if not okd then res = { sim_failure = "bad variant json: " .. tostring(v) }
    else
      local ok, rep = pcall(S.execute, job, v)
      if not ok then res = { i = v.i, sim_failure = tostring(rep) }
      elseif v.full then rep.i = v.i res = rep
      else
        res = compact(rep, v.i)
        if v.fuzz then
          -- sfsim fuzz: every error, warning texts, end counts, coverage
          local es, ws = setmetatable({}, S.ARR), setmetatable({}, S.ARR)
          for k, e in ipairs(rep.errors) do if k > 20 then break end es[k] = { msg = e.msg, where = e.where, inst = e.inst, hook = e.hook, t = e.t } end
          for k, w in ipairs(rep.warnings) do if k > 60 then break end ws[k] = (w.where and (w.where .. " ") or "") .. tostring(w.msg) end
          res.errs, res.warns, res.counts, res.cov, res.cov_totals, res.t_end = es, ws, rep.fuzz_counts, rep.cov, rep.cov_totals, rep.t_end
        end
      end
    end
    io.write(J.encode(res), "\n")
    io.stdout:flush()
  end
else
  io.stderr:write("unknown mode " .. tostring(mode) .. "\n")
  os.exit(2)
end
