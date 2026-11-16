-- Preprocessing: SF directives, GLua syntax -> Lua (line-exact), CFG override injection.
local P = {}
local sub, find, byte = string.sub, string.find, string.byte

-- SF's own directive scan (preprocessor.lua): gmatch over the WHOLE file, comments and strings included.
function P.directives(src)
  local d = { include = {}, includedir = {}, includedata = {}, raw = {} }
  for name, arg in src:gmatch("%-%-@(%w+)([^\r\n]*)") do
    arg = arg:gsub("^%s+", ""):gsub("%s+$", "")
    d.raw[#d.raw + 1] = { name, arg }
    if name == "include" or name == "includedir" or name == "includedata" then
      local t = d[name]; t[#t + 1] = arg
    elseif name == "server" or name == "client" or name == "shared" then d.realm = name
    else d[name] = (arg ~= "" and arg) or true end
  end
  return d
end

-- Tokenizer that keeps every byte (whitespace and comments) so output lines match input lines.
local kw = {}
for w in ([[and break do else elseif end false for function goto if in local nil not or repeat return then true until while continue]]):gmatch("%a+") do kw[w] = true end

local function longbracket(s, i)
  local a, b, eq = find(s, "^%[(=*)%[", i)
  if not a then return nil end
  local close = "]" .. eq .. "]"
  local c, d = find(s, close, b + 1, true)
  return d or #s
end

function P.tokenize(s)
  local toks, n, i, len = {}, 0, 1, #s
  local function push(k, v) n = n + 1; toks[n] = { k = k, v = v } end
  while i <= len do
    local c = sub(s, i, i)
    if find(c, "^%s") then
      local a, b = find(s, "^%s+", i); push("ws", sub(s, a, b)); i = b + 1
    elseif c == "-" and sub(s, i + 1, i + 1) == "-" then
      local e = longbracket(s, i + 2)
      if e then push("comment", sub(s, i, e)); i = e + 1
      else local a, b = find(s, "^[^\r\n]*", i); push("comment", sub(s, a, b)); i = b + 1 end
    elseif c == "/" and sub(s, i + 1, i + 1) == "/" then -- GLua line comment
      local a, b = find(s, "^[^\r\n]*", i); push("ccomment", sub(s, a, b)); i = b + 1
    elseif c == "/" and sub(s, i + 1, i + 1) == "*" then -- GLua block comment
      local _, b = find(s, "*/", i + 2, true); b = b or len
      push("bcomment", sub(s, i, b)); i = b + 1
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= len do
        local d = sub(s, j, j)
        if d == "\\" then j = j + 2
        elseif d == c or d == "\n" then break
        else j = j + 1 end
      end
      push("str", sub(s, i, j)); i = j + 1
    elseif c == "[" and find(s, "^%[=*%[", i) then
      local e = longbracket(s, i); push("str", sub(s, i, e)); i = e + 1
    elseif find(c, "^[%a_]") then
      local a, b = find(s, "^[%w_]+", i); local w = sub(s, a, b)
      push(kw[w] and "kw" or "name", w); i = b + 1
    elseif find(c, "^%d") or (c == "." and find(s, "^%.%d", i)) then
      local a, b = find(s, "^0[xX]%x*", i)
      if not a then a, b = find(s, "^%d*%.?%d*[eE][-+]?%d+", i) end
      if not a then a, b = find(s, "^%d*%.?%d*", i) end
      push("num", sub(s, a, b)); i = b + 1
    else
      local three, two = sub(s, i, i + 2), sub(s, i, i + 1)
      if three == "..." then push("op", three); i = i + 3
      elseif two == "==" or two == "~=" or two == "<=" or two == ">=" or two == ".." or two == "::"
        or two == "!=" or two == "&&" or two == "||" or two == "<<" or two == ">>" then push("op", two); i = i + 2
      else push("op", c); i = i + 1 end
    end
  end
  return toks
end

-- GLua -> Lua. Returns translated source and a list of notes (GLua features used).
function P.glua(src)
  if not (find(src, "!", 1, true) or find(src, "&&", 1, true) or find(src, "||", 1, true) or find(src, "//", 1, true)
    or find(src, "/*", 1, true) or find(src, "continue", 1, true)) then return src end
  local toks = P.tokenize(src)
  local out, stack, pendingLoop = {}, {}, false
  local lbl = 0
  for idx, t in ipairs(toks) do
    local k, v = t.k, t.v
    if k == "op" and v == "!=" then v = "~="
    elseif k == "op" and v == "!" then v = " not "
    elseif k == "op" and v == "&&" then v = " and "
    elseif k == "op" and v == "||" then v = " or "
    elseif k == "ccomment" then v = "--" .. sub(v, 3)
    elseif k == "bcomment" then
      local body = sub(v, 3, -3):gsub("%]%]", "] ]")
      v = "--[==[" .. body .. "]==]"
    elseif k == "kw" then
      if v == "while" or v == "for" then pendingLoop = true
      elseif v == "do" then stack[#stack + 1] = { loop = pendingLoop }; pendingLoop = false
      elseif v == "repeat" then stack[#stack + 1] = { loop = true, rep = true }
      elseif v == "function" or v == "if" then stack[#stack + 1] = {}
      elseif v == "end" or v == "until" then
        local top = table.remove(stack)
        if top and top.label then v = "::" .. top.label .. ":: " .. v end
      elseif v == "continue" then
        local target
        for j = #stack, 1, -1 do if stack[j].loop then target = stack[j]; break end end
        if target then
          if not target.label then lbl = lbl + 1; target.label = "__sf_continue" .. lbl end
          v = "goto " .. target.label
        end
      end
    end
    out[#out + 1] = v
  end
  return table.concat(out)
end

-- Rewrite the first top-level `local CFG = { ... }` into `local CFG = __SFSIM_CFG({ ... })` so runs can
-- override tunables without recompiling. Returns new source, found(bool).
function P.injectCfg(src, name)
  name = name or "CFG"
  local toks = P.tokenize(src)
  local depth = 0
  for i = 1, #toks do
    local t = toks[i]
    if t.k == "kw" and (t.v == "function" or t.v == "do" or t.v == "if" or t.v == "repeat") then depth = depth + 1
    elseif t.k == "kw" and (t.v == "end" or t.v == "until") then depth = depth - 1 end
    if depth == 0 and t.k == "kw" and t.v == "local" then
      local j = i + 1
      while toks[j] and toks[j].k == "ws" do j = j + 1 end
      if toks[j] and toks[j].k == "name" and toks[j].v == name then
        j = j + 1
        while toks[j] and toks[j].k == "ws" do j = j + 1 end
        if toks[j] and toks[j].v == "=" then
          j = j + 1
          while toks[j] and (toks[j].k == "ws" or toks[j].k == "comment") do j = j + 1 end
          if toks[j] and toks[j].v == "{" then
            local open, b = j, 0
            for m = j, #toks do
              if toks[m].v == "{" and toks[m].k == "op" then b = b + 1
              elseif toks[m].v == "}" and toks[m].k == "op" then
                b = b - 1
                if b == 0 then
                  toks[open].v = "__SFSIM_CFG({"
                  toks[m].v = "})"
                  local o = {}
                  for q = 1, #toks do o[q] = toks[q].v end
                  return table.concat(o), true
                end
              end
            end
          end
        end
      end
    end
  end
  return src, false
end

-- Coverage probes (sfsim fuzz): put `__sfcov[base+line]=true;` before the first token of every line that starts a
-- statement, on the same line, so line numbers and error messages stay exact. A line is a candidate when its first
-- token is a name / statement keyword / `::` and the token before it cannot continue an expression; every candidate
-- is then proven by compiling: a probe that breaks the parse is dropped and the file compiled again.
-- Returns the new source and the sorted probed lines, or nil when the file can't be instrumented.
local START = {}
for w in ("local return if for while repeat function break goto do"):gmatch("%a+") do START[w] = true end
local NOPREV = {}
for w in (", ( { [ = + - * / % ^ # < > <= >= == ~= .. . : and or not local function return in if elseif while until for !"):gmatch("%S+") do NOPREV[w] = true end
local SKIPK = { ws = true, comment = true, ccomment = true, bcomment = true }
function P.coverProbes(src, base)
  local compile = loadstring or load
  if not compile(src, "=cov") then return nil end
  local toks = P.tokenize(src)
  local probes, line, seen, prev = {}, 1, {}, nil
  for i = 1, #toks do
    local t = toks[i]
    if not SKIPK[t.k] then
      if not seen[line] then
        seen[line] = true
        if (t.k == "name" or (t.k == "kw" and START[t.v]) or (t.k == "op" and t.v == "::"))
          and not (prev and (prev.k == "op" or prev.k == "kw") and NOPREV[prev.v]) then probes[line] = i end
      end
      prev = t
    end
    local _, nl = t.v:gsub("\n", "")
    if nl > 0 then line = line + nl; if not SKIPK[t.k] then seen[line] = true end end
  end
  local vals = {}
  for i = 1, #toks do vals[i] = toks[i].v end
  for _ = 1, 4000 do
    local o = {}
    for i = 1, #vals do o[i] = vals[i] end
    for l, i in pairs(probes) do o[i] = "__sfcov[" .. (base + l) .. "]=true; " .. vals[i] end
    local code = "local __sfcov=__sfcov; " .. table.concat(o)
    local f, err = compile(code, "=cov")
    if f then
      local lines = {}
      for l in pairs(probes) do lines[#lines + 1] = l end
      table.sort(lines)
      return code, lines
    end
    err = tostring(err)
    local el = tonumber(err:match(":(%d+):"))
    if not el or err:find("upvalue") or err:find("local variable") then return nil end
    local best
    for l in pairs(probes) do if l <= el and (not best or l > best) then best = l end end
    if not best then return nil end
    probes[best] = nil
  end
  return nil
end

return P
