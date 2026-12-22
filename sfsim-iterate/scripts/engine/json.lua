-- Minimal fast JSON for sfsim (encode/decode). Arrays = tables with [1]; empty table -> {}.
local J = {}
local byte, char, sub, find, fmt, concat = string.byte, string.char, string.sub, string.find, string.format, table.concat
local floor, huge = math.floor, math.huge

local esc = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
local function estr(s)
  return '"' .. s:gsub('[%c"\\]', function(c) return esc[c] or fmt("\\u%04x", byte(c)) end) .. '"'
end

local function enc(v, out, n, depth)
  local t = type(v)
  if t == "string" then n = n + 1; out[n] = estr(v)
  elseif t == "number" then
    n = n + 1
    if v ~= v or v == huge or v == -huge then out[n] = "null"
    elseif v == floor(v) and v > -1e15 and v < 1e15 then out[n] = fmt("%d", v)
    else out[n] = fmt("%.6g", v) end
  elseif t == "boolean" then n = n + 1; out[n] = tostring(v)
  elseif t == "table" then
    if depth > 40 then n = n + 1; out[n] = '"<deep>"'; return n end
    local mt = debug.getmetatable(v)
    if type(mt) == "table" and mt.__tojson then return enc(mt.__tojson(v), out, n, depth) end
    if rawget(v, 1) ~= nil or next(v) == nil and mt and mt.__array then
      n = n + 1; out[n] = "["
      for i = 1, #v do
        if i > 1 then n = n + 1; out[n] = "," end
        n = enc(v[i], out, n, depth + 1)
      end
      n = n + 1; out[n] = "]"
    else
      n = n + 1; out[n] = "{"
      local first = true
      for k, val in pairs(v) do
        local tk = type(k)
        if (tk == "string" or tk == "number") and type(val) ~= "function" then
          if not first then n = n + 1; out[n] = "," end
          first = false
          n = n + 1; out[n] = estr(tostring(k)); n = n + 1; out[n] = ":"
          n = enc(val, out, n, depth + 1)
        end
      end
      n = n + 1; out[n] = "}"
    end
  else n = n + 1; out[n] = "null" end
  return n
end

function J.encode(v) local out = {}; enc(v, out, 0, 0); return concat(out) end

-- decode
local function skip(s, i) local _, e = find(s, "^[ \n\r\t]*", i); return e + 1 end
local dec
local function dstr(s, i)
  local out, n, j = {}, 0, i + 1
  while true do
    local a, b = find(s, '["\\]', j)
    if not a then error("json: unterminated string") end
    n = n + 1; out[n] = sub(s, j, a - 1)
    if sub(s, a, a) == '"' then return concat(out), a + 1 end
    local c = sub(s, a + 1, a + 1)
    if c == "u" then
      local cp = tonumber(sub(s, a + 2, a + 5), 16)
      if cp < 0x80 then n = n + 1; out[n] = char(cp)
      elseif cp < 0x800 then n = n + 1; out[n] = char(0xC0 + floor(cp / 64), 0x80 + cp % 64)
      else n = n + 1; out[n] = char(0xE0 + floor(cp / 4096), 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64) end
      j = a + 6
    else
      local m = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
      n = n + 1; out[n] = m[c] or c
      j = a + 2
    end
  end
end
dec = function(s, i)
  i = skip(s, i)
  local c = sub(s, i, i)
  if c == "{" then
    local t = {}
    i = skip(s, i + 1)
    if sub(s, i, i) == "}" then return t, i + 1 end
    while true do
      local k; k, i = dstr(s, skip(s, i))
      i = skip(s, i)
      if sub(s, i, i) ~= ":" then error("json: expected : at " .. i) end
      t[k], i = dec(s, i + 1)
      i = skip(s, i)
      local d = sub(s, i, i)
      if d == "}" then return t, i + 1 end
      if d ~= "," then error("json: expected , or } at " .. i) end
      i = i + 1
    end
  elseif c == "[" then
    local t, n = {}, 0
    i = skip(s, i + 1)
    if sub(s, i, i) == "]" then return setmetatable(t, { __array = true }), i + 1 end
    while true do
      n = n + 1; t[n], i = dec(s, i)
      i = skip(s, i)
      local d = sub(s, i, i)
      if d == "]" then return t, i + 1 end
      if d ~= "," then error("json: expected , or ] at " .. i) end
      i = i + 1
    end
  elseif c == '"' then return dstr(s, i)
  elseif sub(s, i, i + 3) == "true" then return true, i + 4
  elseif sub(s, i, i + 4) == "false" then return false, i + 5
  elseif sub(s, i, i + 3) == "null" then return nil, i + 4
  else
    local a, b = find(s, "^-?%d+%.?%d*[eE]?[-+]?%d*", i)
    if not a then error("json: bad value at " .. i .. ": " .. sub(s, i, i + 20)) end
    return tonumber(sub(s, a, b)), b + 1
  end
end
function J.decode(s) local v = dec(s, 1); return v end

-------------------------------------------------------------------------------- the chip's json library
-- SF json = GMod util.TableToJSON / JSONToTable. Separate from J.encode/J.decode, which sfsim uses for its own files.
-- Vector is the text "[x y z]", Angle "{p y r}", and both come back as Vector/Angle; keys that look like numbers become
-- numbers. NEEDS_IN_GAME: digits printed for fractions, and empty table = [].
local function num(v)
  if v == floor(v) and v > -1e15 and v < 1e15 then return fmt("%d", v) end
  return fmt("%.14g", v)
end
local function isList(t)
  local n = 0
  for _ in pairs(t) do n = n + 1; if t[n] == nil then return false end end
  return true
end
local COLOR = { "r", "g", "b", "a" }
local function sfEnc(v, out, pretty, parents, depth)
  local t = type(v)
  if t == "string" then out[#out + 1] = estr(v) return
  elseif t == "number" then out[#out + 1] = (v ~= v or v == huge or v == -huge) and "null" or num(v) return
  elseif t == "boolean" then out[#out + 1] = tostring(v) return
  elseif t ~= "table" then out[#out + 1] = "null" return end
  local mt = getmetatable(v)
  if mt == "Vector" then out[#out + 1] = '"[' .. num(v[1]) .. " " .. num(v[2]) .. " " .. num(v[3]) .. ']"' return
  elseif mt == "Angle" then out[#out + 1] = '"{' .. num(v[1]) .. " " .. num(v[2]) .. " " .. num(v[3]) .. '}"' return
  elseif mt == "Color" then local c = {} for i, k in ipairs(COLOR) do c[k] = v[i] end v = c
  elseif mt == "Quaternion" then v = { v[1], v[2], v[3], v[4] }
  elseif type(mt) == "string" then out[#out + 1] = "null" return end
  if parents[v] then error("Cannot encode a table with cyclic references", 0) end
  parents[v] = true
  local list = isList(v)
  local nl, sep = "", ":"
  if pretty then nl, sep = "\n" .. ("\t"):rep(depth + 1), ": " end
  out[#out + 1] = list and "[" or "{"
  local first = true
  local function item(k, x)
    out[#out + 1] = (first and "" or ",") .. nl .. (k and estr(tostring(k)) .. sep or "")
    first = false
    sfEnc(x, out, pretty, parents, depth + 1)
  end
  if list then for i = 1, #v do item(nil, v[i]) end
  else
    for k, x in pairs(v) do
      if (type(k) == "string" or type(k) == "number") and type(x) ~= "function" then item(k, x) end
    end
  end
  if pretty and not first then out[#out + 1] = "\n" .. ("\t"):rep(depth) end
  out[#out + 1] = list and "]" or "}"
  parents[v] = nil
end
function J.sfEncode(t, pretty) local out = {} sfEnc(t, out, pretty, {}, 0) return concat(out) end

local N = "(%-?[%d.]+[eE]?[-+]?%d*)"
local VEC, ANG = "^%[" .. N .. " " .. N .. " " .. N .. "%]$", "^{" .. N .. " " .. N .. " " .. N .. "}$"
-- nil for text that is not one JSON object or array, like util.JSONToTable
function J.sfDecode(s, keepKeys, newV, newA)
  local ok, v, i = pcall(dec, s, 1)
  if not ok or type(v) ~= "table" or skip(s, i) <= #s then return nil end
  local function conv(x)
    if type(x) == "string" then
      local a, b, c = x:match(VEC)
      local mk = newV
      if not a then a, b, c = x:match(ANG); mk = newA end
      a, b, c = tonumber(a or ""), tonumber(b or ""), tonumber(c or "")
      if a and b and c then return mk(a, b, c) end
      return x
    elseif type(x) ~= "table" then return x end
    local o = {}
    for k, y in pairs(x) do
      if type(k) == "string" and not keepKeys and k:find("^%-?%d+%.?%d*$") then k = tonumber(k) end
      o[k] = conv(y)
    end
    return o
  end
  return conv(v)
end

return J
