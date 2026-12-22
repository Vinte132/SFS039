-- render / material libraries: validates every call; records display lists only on capture frames.
return function(S)
local rawerror = error
local error = S.sfError -- library errors are SF error objects (SF.Throw)
local T = S.T
local V, A, C = T.newV, T.newA, T.newC
local fmt, type, floor, min, max = string.format, type, math.floor, math.min, math.max
local getmetatable = getmetatable
local RL = {}
S.impl.render = RL
local R
local W2R = S.W2R

local function ck(v, t, n, f) if type(v) ~= t then error(fmt("bad argument #%d to '%s' (%s expected, got %s)", n, f, t, T.typeName(v)), 3) end return v end
local function ckn(v, n, f) if type(v) ~= "number" then error(fmt("bad argument #%d to '%s' (number expected, got %s)", n, f, T.typeName(v)), 3) end if v ~= v then error(fmt("bad argument #%d to '%s' (number is NaN)", n, f), 3) end return v end

-- font metrics shared with the rasterizer (approximate GMod sans fonts)
local CW = {}
for c in ("il.,:;'|!`"):gmatch(".") do CW[c] = 0.28 end
for c in ("ftjrI()[]{}\" "):gmatch(".") do CW[c] = 0.34 end
for c in ("mwMW@%"):gmatch(".") do CW[c] = 0.86 end
for c in ("ABCDEFGHJKLNOPQRSTUVXYZ&#"):gmatch(".") do CW[c] = CW[c] or 0.66 end
for c in ("0123456789$?"):gmatch(".") do CW[c] = 0.56 end
local function textW(s, size)
  local w = 0
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do w = w + (CW[ch] or 0.53) end
  return floor(w * size + 0.5)
end
S.textW = textW

local DEFAULT_FONTS = {
  Default = 13, DermaDefault = 13, DermaDefaultBold = 13, DermaLarge = 32, Trebuchet18 = 18, Trebuchet24 = 24, ChatFont = 18,
  TargetID = 24, TargetIDSmall = 16, HudHintTextLarge = 14, HudHintTextSmall = 11, CloseCaption_Normal = 26, CloseCaption_Bold = 26,
  DebugFixed = 10, DebugFixedSmall = 7, BudgetLabel = 13, GModNotify = 20, HudSelectionText = 12, CenterPrintText = 26,
  Roboto = 16, ["Roboto Mono"] = 16, ["Lucida Console"] = 13, Arial = 16, Tahoma = 13, Verdana = 13, Coolvetica = 20, ["DejaVu Sans Mono"] = 13,
}

-------------------------------------------------------------------------------- per-instance render state
local function rs(inst)
  local r = inst.rs
  if not r then
    r = { col = { 255, 255, 255, 255 }, font = "DermaDefault", fontSize = 13, fonts = {}, nfonts = 0, mstack = {}, rts = {}, nrts = 0, mat = nil, scissor = nil, drawCalls = 0 }
    inst.rs = r
  end
  return r
end

local function ctx()
  local inst = S.cur
  local c = inst.rctx
  if not c then error("Not in rendering hook.", 3) end
  return c, rs(inst)
end

-- current 2D affine matrix {a,b,c,d,e,f}: x' = a*x + b*y + e ; y' = c*x + d*y + f
local function curMatrix(r)
  local top = r.mstack[#r.mstack]
  return top
end

local function emit(c, r, op)
  r.drawCalls = r.drawCalls + 1
  c.calls = c.calls + 1
  local list = c.ops
  if not list then return end
  if #list >= (c.rt and 40000 or 8000) then c.truncated = true return end
  local m = curMatrix(r)
  if m then op.m = m end
  if r.scissor then op.s = r.scissor end
  list[#list + 1] = op
end

local function colArr(r) local c = r.col return { c[1], c[2], c[3], c[4] } end

-------------------------------------------------------------------------------- color / font / state
function RL.setColor(c)
  if getmetatable(c) ~= "Color" then error("bad argument #1 to 'setColor' (Color expected, got " .. T.typeName(c) .. ")", 2) end
  local r = rs(S.cur) r.col = { c.r, c.g, c.b, c.a }
end
function RL.setRGBA(r_, g, b, a) local r = rs(S.cur) r.col = { ckn(r_, 1, "setRGBA"), ckn(g, 2, "setRGBA"), ckn(b, 3, "setRGBA"), ckn(a, 4, "setRGBA") } end
function RL.getColor() local c = rs(S.cur).col return C(c[1], c[2], c[3], c[4]) end
function RL.createFont(font, size, weight, antialias, additive, shadow, outline, blursize, extended, scanlines)
  local r = rs(S.cur)
  font = font or "Default"
  size = size or 16
  local name = fmt("%s_%d_%d_%s_%s_%s", tostring(font), size, weight or 400, tostring(antialias), tostring(shadow), tostring(outline))
  if not r.fonts[name] then
    if r.nfonts >= (R.cfg.font_limit or 30) then error("Max fonts reached (" .. (R.cfg.font_limit or 30) .. ")", 2) end
    r.nfonts = r.nfonts + 1
    r.fonts[name] = { size = math.min(size, 256), weight = weight or 400, face = font, outline = outline, shadow = shadow }
  end
  return name
end
function RL.setFont(font)
  local r = rs(S.cur)
  ck(font, "string", 1, "setFont")
  local f = r.fonts[font]
  if f then r.font, r.fontSize, r.fontWeight = font, f.size, f.weight
  elseif DEFAULT_FONTS[font] then r.font, r.fontSize, r.fontWeight = font, DEFAULT_FONTS[font], 400
  else
    r.font, r.fontSize = font, 13
    S.warn("render.setFont('" .. font .. "'): font not created with render.createFont and not a default GMod font; text falls back to a small default", nil, S.chipWhere(3))
  end
end
function RL.getDefaultFont() return "DermaDefault" end
function RL.getTextSize(text)
  local r = rs(S.cur)
  text = tostring(text)
  local w, lines = 0, 0
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines = lines + 1; w = max(w, textW(line, r.fontSize)) end
  return w, floor(r.fontSize * max(1, lines) * 1.0 + 0.5)
end

-------------------------------------------------------------------------------- matrices / scissor
function RL.pushMatrix(m, world)
  local c, r = ctx()
  if getmetatable(m) ~= "VMatrix" then error("bad argument #1 to 'pushMatrix' (VMatrix expected, got " .. T.typeName(m) .. ")", 2) end
  if #r.mstack >= 8 then error("Pushed too many matrices", 2) end
  local mm = m.m
  local n = { mm[1], mm[2], mm[5], mm[6], mm[4], mm[8] }
  local top = r.mstack[#r.mstack]
  if top and not world then
    n = { top[1] * n[1] + top[2] * n[3], top[1] * n[2] + top[2] * n[4], top[3] * n[1] + top[4] * n[3], top[3] * n[2] + top[4] * n[4],
      top[1] * n[5] + top[2] * n[6] + top[5], top[3] * n[5] + top[4] * n[6] + top[6] }
  end
  r.mstack[#r.mstack + 1] = n
end
function RL.popMatrix() local c, r = ctx() if #r.mstack == 0 then error("Popped too many matrices", 2) end r.mstack[#r.mstack] = nil end
function RL.getMatrix() local r = rs(S.cur) local t = r.mstack[#r.mstack] local m = T.newM() if t then m.m[1], m.m[2], m.m[5], m.m[6], m.m[4], m.m[8] = t[1], t[2], t[3], t[4], t[5], t[6] end return m end
function RL.enableScissorRect(x1, y1, x2, y2) local c, r = ctx() r.scissor = { x1, y1, x2, y2 } end
function RL.disableScissorRect() local c, r = ctx() r.scissor = nil end
function RL.pushViewMatrix() S.unsim("render.pushViewMatrix (3D camera)") end
function RL.popViewMatrix() end

-------------------------------------------------------------------------------- 2D primitives
function RL.drawRect(x, y, w, h)
  local c, r = ctx()
  ckn(x, 1, "drawRect"); ckn(y, 2, "drawRect"); ckn(w, 3, "drawRect"); ckn(h, 4, "drawRect")
  if c.ops then emit(c, r, { o = "rect", x = x, y = y, w = w, h = h, c = colArr(r), tex = r.mat }) else emit(c, r) end
end
RL.drawRectFast = RL.drawRect
function RL.drawTexturedRect(x, y, w, h)
  local c, r = ctx()
  ckn(x, 1, "drawTexturedRect"); ckn(y, 2, "drawTexturedRect"); ckn(w, 3, "drawTexturedRect"); ckn(h, 4, "drawTexturedRect")
  if c.ops then emit(c, r, { o = "rect", x = x, y = y, w = w, h = h, c = colArr(r), tex = r.mat or "__notex" }) else emit(c, r) end
end
RL.drawTexturedRectFast = RL.drawTexturedRect
function RL.drawTexturedRectUV(x, y, w, h, u0, v0, u1, v1)
  local c, r = ctx()
  ckn(x, 1, "drawTexturedRectUV"); ckn(y, 2, "drawTexturedRectUV")
  if c.ops then emit(c, r, { o = "rect", x = x, y = y, w = w, h = h, c = colArr(r), tex = r.mat or "__notex", uv = { u0, v0, u1, v1 } }) else emit(c, r) end
end
RL.drawTexturedRectUVFast = RL.drawTexturedRectUV
function RL.drawRectRotated(x, y, w, h, rot)
  local c, r = ctx()
  ckn(x, 1, "drawRectRotated"); ckn(rot, 5, "drawRectRotated")
  if c.ops then emit(c, r, { o = "rect", x = x - w / 2, y = y - h / 2, w = w, h = h, c = colArr(r), rot = rot, cx = x, cy = y, tex = r.mat }) else emit(c, r) end
end
RL.drawRectRotatedFast = RL.drawRectRotated
function RL.drawTexturedRectRotated(x, y, w, h, rot)
  local c, r = ctx()
  ckn(x, 1, "drawTexturedRectRotated"); ckn(rot, 5, "drawTexturedRectRotated")
  if c.ops then emit(c, r, { o = "rect", x = x - w / 2, y = y - h / 2, w = w, h = h, c = colArr(r), rot = rot, cx = x, cy = y, tex = r.mat or "__notex" }) else emit(c, r) end
end
RL.drawTexturedRectRotatedFast = RL.drawTexturedRectRotated
function RL.drawRectOutline(x, y, w, h, th)
  local c, r = ctx()
  ckn(x, 1, "drawRectOutline"); ckn(y, 2, "drawRectOutline"); ckn(w, 3, "drawRectOutline"); ckn(h, 4, "drawRectOutline")
  if c.ops then emit(c, r, { o = "outline", x = x, y = y, w = w, h = h, c = colArr(r), th = th or 1 }) else emit(c, r) end
end
function RL.drawRoundedBox(rad, x, y, w, h)
  local c, r = ctx()
  ckn(rad, 1, "drawRoundedBox"); ckn(x, 2, "drawRoundedBox"); ckn(y, 3, "drawRoundedBox"); ckn(w, 4, "drawRoundedBox"); ckn(h, 5, "drawRoundedBox")
  if c.ops then emit(c, r, { o = "rrect", x = x, y = y, w = w, h = h, rad = rad, c = colArr(r), k = { true, true, true, true } }) else emit(c, r) end
end
function RL.drawRoundedBoxEx(rad, x, y, w, h, tl, tr, bl, br)
  local c, r = ctx()
  ckn(rad, 1, "drawRoundedBoxEx"); ckn(x, 2, "drawRoundedBoxEx"); ckn(y, 3, "drawRoundedBoxEx")
  if c.ops then emit(c, r, { o = "rrect", x = x, y = y, w = w, h = h, rad = rad, c = colArr(r), k = { tl and true or false, tr and true or false, bl and true or false, br and true or false } }) else emit(c, r) end
end
function RL.drawCircle(x, y, rad)
  local c, r = ctx()
  ckn(x, 1, "drawCircle"); ckn(y, 2, "drawCircle"); ckn(rad, 3, "drawCircle")
  if c.ops then emit(c, r, { o = "circle", x = x, y = y, r = rad, c = colArr(r) }) else emit(c, r) end
end
function RL.drawFilledCircle(x, y, rad)
  local c, r = ctx()
  ckn(x, 1, "drawFilledCircle"); ckn(y, 2, "drawFilledCircle"); ckn(rad, 3, "drawFilledCircle")
  if c.ops then emit(c, r, { o = "circle", x = x, y = y, r = rad, c = colArr(r), fill = true }) else emit(c, r) end
end
function RL.drawLine(x1, y1, x2, y2)
  local c, r = ctx()
  ckn(x1, 1, "drawLine"); ckn(y1, 2, "drawLine"); ckn(x2, 3, "drawLine"); ckn(y2, 4, "drawLine")
  if c.ops then emit(c, r, { o = "line", x1 = x1, y1 = y1, x2 = x2, y2 = y2, c = colArr(r) }) else emit(c, r) end
end
function RL.drawPoly(poly)
  local c, r = ctx()
  ck(poly, "table", 1, "drawPoly")
  if c.ops then
    local pts = {}
    for i, v in ipairs(poly) do
      local x, y = v.x or v[1], v.y or v[2]
      if type(x) ~= "number" or type(y) ~= "number" then error("bad argument #1 to 'drawPoly' (vertex " .. i .. " needs numeric x,y)", 2) end
      pts[#pts + 1] = x; pts[#pts + 1] = y
    end
    emit(c, r, { o = "poly", p = pts, c = colArr(r), tex = r.mat })
  else emit(c, r) end
end
function RL.drawTriangle(x1, y1, x2, y2, x3, y3)
  local c, r = ctx()
  if c.ops then emit(c, r, { o = "poly", p = { x1, y1, x2, y2, x3, y3 }, c = colArr(r) }) else emit(c, r) end
end
function RL.drawTexturedTriangleUV(...) RL.drawTriangle(...) end

local function textOp(c, r, x, y, text, ax, ay, outlineW, outlineC)
  text = tostring(text)
  ax = ax or 0; ay = ay or 3
  local w = 0
  local lines = 0
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines = lines + 1; w = max(w, textW(line, r.fontSize)) end
  local h = r.fontSize * lines
  local x0 = x
  if ax == 1 then x0 = x - w / 2 elseif ax == 2 then x0 = x - w end
  local y0 = y
  if ay == 1 then y0 = y - h / 2 elseif ay == 4 then y0 = y - h end
  if c.ops then
    emit(c, r, { o = "text", x = x0, y = y0, w = w, h = h, text = text, size = r.fontSize, font = r.font, bold = (r.fontWeight or 400) >= 600, c = colArr(r), ow = outlineW, oc = outlineC })
  else emit(c, r) end
  return w, h
end
function RL.drawText(x, y, text, align)
  local c, r = ctx()
  ckn(x, 1, "drawText"); ckn(y, 2, "drawText")
  if text == nil then error("bad argument #3 to 'drawText' (string expected, got nil)", 2) end
  return textOp(c, r, x, y, text, align or 0, 3)
end
function RL.drawSimpleText(x, y, text, xa, ya)
  local c, r = ctx()
  ckn(x, 1, "drawSimpleText"); ckn(y, 2, "drawSimpleText")
  if text == nil then error("bad argument #3 to 'drawSimpleText' (string expected, got nil)", 2) end
  return textOp(c, r, x, y, text, xa or 0, ya or 3)
end
function RL.drawSimpleTextOutlined(x, y, text, ow, oc, xa, ya)
  local c, r = ctx()
  ckn(x, 1, "drawSimpleTextOutlined"); ckn(y, 2, "drawSimpleTextOutlined")
  return textOp(c, r, x, y, text, xa or 0, ya or 3, ow, oc and { oc.r, oc.g, oc.b, oc.a })
end
function RL.parseMarkup(str, maxw) S.unsim("render.parseMarkup (markup rendering)") return S.stubObject("Markup") end
function RL.drawBlurEffect() S.unsim("render.drawBlurEffect") end

-------------------------------------------------------------------------------- materials / render targets
function RL.setMaterial(mat)
  local r = rs(S.cur)
  if mat == nil then r.mat = nil return end
  local name = type(mat) == "table" and rawget(mat, "_name") or tostring(mat)
  r.mat = "mat:" .. tostring(name)
end
function RL.setTexture() S.unsim("render.setTexture") end
function RL.createRenderTarget(name)
  local r = rs(S.cur)
  ck(name, "string", 1, "createRenderTarget")
  if r.rts[name] then error("A rendertarget with this name already exists!", 2) end
  if r.nrts >= (R.cfg.rt_limit or 20) then error("Rendertarget limit reached", 2) end
  r.nrts = r.nrts + 1
  r.rts[name] = { ops = {}, calls = 0, name = name }
end
function RL.renderTargetExists(name) return rs(S.cur).rts[name] ~= nil end
function RL.destroyRenderTarget(name) local r = rs(S.cur) if r.rts[name] then r.rts[name] = nil r.nrts = r.nrts - 1 end end
function RL.selectRenderTarget(name)
  local inst = S.cur
  local r = rs(inst)
  if not inst.rctx and not inst.inRenderHook then error("Not in rendering hook.", 2) end
  if name == nil then
    if inst.rtPrev then inst.rctx = inst.rtPrev; inst.rtPrev = nil end
    return
  end
  local rt = r.rts[name]
  if not rt then error("Invalid render target name: " .. tostring(name), 2) end
  if not inst.rtPrev then inst.rtPrev = inst.rctx or false end
  rt.ops = rt.ops or {}
  inst.rctx = { ops = rt.ops, calls = 0, w = 1024, h = 1024, surface = "rt:" .. name, rt = rt }
end
function RL.setRenderTargetTexture(name)
  local r = rs(S.cur)
  if name == nil then r.mat = nil return end
  if not r.rts[name] then error("Invalid render target name: " .. tostring(name), 2) end
  r.mat = "rt:" .. name
end
function RL.isInRenderTarget() local c = S.cur.rctx return c ~= nil and c.rt ~= nil end
function RL.clear(col, depth)
  local c, r = ctx()
  if c.rt then
    for i = #c.ops, 1, -1 do c.ops[i] = nil end
    c.rt.cleared = (c.rt.cleared or 0) + 1
  elseif c.ops then
    for i = #c.ops, 1, -1 do c.ops[i] = nil end
  end
  if col and c.ops then emit(c, r, { o = "rect", x = 0, y = 0, w = c.w, h = c.h, c = { col.r, col.g, col.b, col.a } }) end
end
function RL.clearRGBA(r_, g, b, a) RL.clear(C(r_, g, b, a)) end
function RL.clearDepth() end
function RL.clearStencil() end
function RL.setBackgroundColor(col) local c = S.cur.rctx R.screenBg = col and { col.r, col.g, col.b, col.a } end

-------------------------------------------------------------------------------- info
function RL.getResolution() local c = S.cur.rctx if c then return c.w, c.h end return 512, 512 end
function RL.getGameResolution() local res = R.cfg.resolution or { 1920, 1080 } return res[1], res[2] end
function RL.isHUDActive() local p = S.cur.ply return p and p.hud == true end
function RL.cursorPos(ply, screen)
  local p = S.cur.ply
  if not p or not p.screenCursor then return nil end
  return p.screenCursor[1], p.screenCursor[2]
end
function RL.getScreenEntity() return S.wrap(R.screen or R.chip) end
function RL.getScreenInfo() return { RS = 0.0625, RatioX = 1, x1 = -256, x2 = 256, y1 = -256, y2 = 256, z = 0, Name = "sfsim screen", offset = V(0, 0, 0), rot = A(0, 0, 0) } end
function RL.getEyePos() return S.cur.ply and S.eyePos(S.cur.ply) or V(0, 0, 64) end
function RL.getEyeVector() return S.cur.ply and S.cur.ply.eye:getForward() or V(1, 0, 0) end
function RL.getAngles() return S.cur.ply and S.cur.ply.eye or A(0, 0, 0) end
-- Source view maths (Source SDK 2013 view.cpp ScaleFOVByWidthRatio): a view's fov is defined for a 4:3
-- screen and widened for the real aspect, so the vertical fov is fixed: focal = (h/2) / (tan(fov/2) * 3/4).
-- Default fov 75 = fov_desired in HL2-based games (GMod included); scenario "fov" overrides.
function S.defaultFov() return R.cfg.fov or 75 end
function S.focal(fov, h) return (h / 2) / (math.tan(math.rad(fov / 2)) * 0.75) end
-- Eye position (gamerules VEC_VIEW 64, VEC_DUCK_VIEW 28)
function S.eyePos(ply) local p = S.wpos(ply) return V(p.x, p.y, p.z + (ply.crouch and 28 or 64)) end

-- Vector:toScreen (client only): project from the calcview camera or the player's eye.
-- visible = in front of the camera, as in GMod.
S.T.VectorMethods.toScreen = function(v)
  local inst = S.cur
  if not inst or inst.isServer then error("attempt to call method 'toScreen' (a nil value)", 2) end
  local cam = inst.camera
  local origin = cam and cam.origin or RL.getEyePos()
  local ang = cam and cam.angles or (inst.ply and inst.ply.eye) or A(0, 0, 0)
  local fov = (cam and cam.fov) or S.defaultFov()
  local res = R.cfg.resolution or { 1920, 1080 }
  local w, h = res[1], res[2]
  local d = v - origin
  local z = d:dot(ang:getForward())
  local k = S.focal(fov, h)
  local zz = (z > 1e-3) and z or 1e-3
  return { x = w / 2 + d:dot(ang:getRight()) / zz * k, y = h / 2 - d:dot(ang:getUp()) / zz * k, visible = z > 0 }
end

function RL.getViewSetup() local p = S.cur.ply return { origin = RL.getEyePos(), angles = p and p.eye or A(0, 0, 0), fov = S.defaultFov(), aspect = (R.cfg.resolution or { 1920, 1080 })[1] / (R.cfg.resolution or { 1920, 1080 })[2], width = (R.cfg.resolution or { 1920, 1080 })[1], height = (R.cfg.resolution or { 1920, 1080 })[2] } end
function RL.isInRenderView() return false end
function RL.renderViewsLeft() return 2 end
function RL.setChipOverlay() end
function RL.supportsHDR() return true end
function RL.getHDREnabled() return true end
function RL.getTint() return 1, 1, 1, 1 end
function RL.getBlend() return 1 end
function RL.setBlend() end
function RL.setFilterMag() end
function RL.setFilterMin() end
function RL.overrideBlend() end
function RL.setStencilEnable() end
function RL.resetStencil() end
function RL.enableClipping() return false end
function RL.enableDepth() end
function RL.setLightingMode() end
function RL.suppressEngineLighting() end
function RL.screenShake() end
function RL.readPixel() S.unsim("render.readPixel") return 0, 0, 0, 255 end
function RL.capturePixels() S.unsim("render.capturePixels") end

-- 3D draws: validated (must be in a 3D hook) and counted, not rasterized
for _, n in ipairs({ "draw3DBox", "draw3DLine", "draw3DQuad", "draw3DQuadEasy", "draw3DQuadUV", "draw3DSphere", "draw3DSprite", "draw3DTriangle",
  "draw3DTriangleUV", "draw3DWireframeBox", "draw3DWireframeSphere", "draw3DBeam", "start3DBeam", "add3DBeam", "end3DBeam" }) do
  RL[n] = function(...)
    local inst = S.cur
    if not inst.rctx and not inst.in3D then error("Not in rendering hook.", 2) end
    S.unsim("render." .. n .. " (3D, not rasterized)")
  end
end

-------------------------------------------------------------------------------- material library
local ML = {}
S.impl.material = ML
local matMeta
local function mat(name)
  if not matMeta then
    local meth = {}
    for _, n in ipairs({ "getName", "getTexture", "getString", "getInt", "getFloat", "getVector", "getColor", "getWidth", "getHeight", "getKeyValues", "getShader" }) do
      meth[n] = function(self) if n == "getName" then return rawget(self, "_name") elseif n == "getWidth" or n == "getHeight" then return 512 end return nil end
    end
    for _, n in ipairs({ "setTexture", "setTextureURL", "setTextureRenderTarget", "setString", "setInt", "setFloat", "setVector", "setUndefined", "recompute", "destroy", "setMatrix" }) do
      meth[n] = function(self, k, v, cb)
        if n == "setTextureURL" then rawset(self, "_url", v) S.unsim("material:setTextureURL (image drawn as placeholder)")
          if type(cb) == "function" then local inst = S.cur S.call(inst, "material url cb", cb, self, v, 512, 512, function() end) end
        end
      end
    end
    matMeta = { __index = meth, __metatable = "Material", __tostring = function(s) return "Material [" .. tostring(rawget(s, "_name")) .. "]" end }
  end
  return setmetatable({ _name = name }, matMeta)
end
function ML.load(path) ck(path, "string", 1, "load") S.GD.check("material", path) return mat(path) end
function ML.create(shader) ck(shader, "string", 1, "create") R.matN = (R.matN or 0) + 1 return mat("sfsim_mat" .. R.matN .. "(" .. shader .. ")") end
function ML.createFromImage(path) return mat(path) end
function ML.getTexture(path, key) return path end
function ML.isValid(path) return true end
function ML.getString() return "" end

-------------------------------------------------------------------------------- frame driver (called by scheduler)
local function newCtx(surface, w, h, capture)
  return { surface = surface, w = w, h = h, calls = 0, ops = capture and {} or nil }
end

local function layoutCheck(ops, w, h, label)
  local texts = {}
  for _, op in ipairs(ops) do
    if op.o == "text" and not op.m and op.c[4] > 20 and op.text:find("%S") then texts[#texts + 1] = op end
  end
  local issues = {}
  for _, t in ipairs(texts) do
    local x0, y0, x1, y1 = t.x, t.y, t.x + t.w, t.y + t.h
    if t.s then x0, y0, x1, y1 = max(x0, t.s[1]), max(y0, t.s[2]), min(x1, t.s[3]), min(y1, t.s[4]) end
    if t.x < -2 or t.y < -2 or t.x + t.w > w + 2 or t.y + t.h > h + 2 then
      issues[#issues + 1] = fmt("%s: text '%s' at (%d,%d)-(%d,%d) runs outside the %dx%d surface", label, t.text:sub(1, 30), t.x, t.y, t.x + t.w, t.y + t.h, w, h)
    end
  end
  for i = 1, #texts do
    for j = i + 1, #texts do
      local a, b = texts[i], texts[j]
      if a.text ~= b.text then
        local ix = min(a.x + a.w, b.x + b.w) - max(a.x, b.x)
        local iy = min(a.y + a.h, b.y + b.h) - max(a.y, b.y)
        if ix > 2 and iy > 2 then
          local area = ix * iy
          local small = min(a.w * a.h, b.w * b.h)
          if small > 0 and area / small > 0.25 then
            issues[#issues + 1] = fmt("%s: text '%s' overlaps text '%s' (%d%% of the smaller)", label, a.text:sub(1, 24), b.text:sub(1, 24), floor(area / small * 100))
            if #issues > 8 then return issues end
          end
        end
      end
    end
  end
  return issues
end

-- SF instance:prepareRender (libs_cl/render.lua:565) before every render hook: white draw color, color
-- material (no texture). cleanupRender after it drops the scissor rect. Font is not reset.
local function prepareRender(r)
  r.col = { 255, 255, 255, 255 }; r.mat = nil
  r.mstack = {}; r.scissor = nil
end

-- Run one client frame of render hooks for instance `inst`. capture=true records display lists.
function S.renderFrame(inst, capture)
  if inst.dead then return end
  local ply = inst.ply
  local res = R.cfg.resolution or { 1920, 1080 }
  local frame = capture and { t = S.round(R.t, 3), inst = inst.name, surfaces = {} } or nil
  rs(inst)
  local function run(hook, surface, w, h, ...)
    if not S.hasHook(inst, hook) then return end
    local c = newCtx(surface, w, h, capture)
    inst.rctx = c; inst.rtPrev = nil; inst.inRenderHook = true
    prepareRender(inst.rs)
    S.runHook(inst, hook, ...)
    if #inst.rs.mstack > 0 then S.warn("'" .. hook .. "' ended with " .. #inst.rs.mstack .. " pushed matrices (missing render.popMatrix)", inst) end
    inst.rctx = nil; inst.rtPrev = nil; inst.inRenderHook = false
    if frame and c.ops then
      local s = frame.surfaces[surface]
      if s then for _, op in ipairs(c.ops) do s.ops[#s.ops + 1] = op end
      else frame.surfaces[surface] = { w = w, h = h, ops = c.ops, truncated = c.truncated } end
    end
  end
  run("renderoffscreen", "offscreen", 1024, 1024)
  if R.screenOn then run("render", "screen", R.cfg.screen_res or 512, R.cfg.screen_res or 512) end
  if ply and ply.hud then
    run("predrawhud", "hud", res[1], res[2])
    run("drawhud", "hud", res[1], res[2])
    run("postdrawhud", "hud", res[1], res[2])
    if S.hasHook(inst, "calcview") then
      local view = { S.call(inst, "calcview", function(...) return S.runHook(inst, "calcview", ...) end, S.eyePos(ply), A(ply.eye.p, ply.eye.y, ply.eye.r), S.defaultFov(), 3, 30000) }
      local v = view[2]
      if type(v) == "table" then
        -- copy: chips often reuse one Vector/Angle for calcview, and frames are drawn after the run
        local o, an = v.origin, v.angles
        if getmetatable(o) == "Vector" then o = V(o.x, o.y, o.z) end
        if getmetatable(an) == "Angle" then an = A(an.p, an.y, an.r) end
        local cam = { origin = o, angles = an, fov = v.fov }
        if v.origin ~= nil and getmetatable(v.origin) ~= "Vector" then S.warn("calcview returned origin that isn't a Vector", inst) end
        if v.angles ~= nil and getmetatable(v.angles) ~= "Angle" then S.warn("calcview returned angles that aren't an Angle", inst) end
        inst.camera = cam
      end
    end
  end
  -- SF runs the 3D render hooks only when canRenderHud (render.hud privilege: HUD connected) (libs_cl/render.lua hudPrepareSafeArgs)
  local can3D = S.permCheck(inst, "render.hud")
  for _, h3 in ipairs({ "predrawopaquerenderables", "postdrawopaquerenderables", "predrawtranslucentrenderables", "postdrawtranslucentrenderables", "hologrammatrix" }) do
    if S.hasHook(inst, h3) and (can3D or h3 == "hologrammatrix") then
      S.unsim("3D render hooks (" .. h3 .. "): code runs and is checked, output not rasterized")
      inst.in3D = true
      inst.rctx = newCtx("3d", 512, 512, false); inst.inRenderHook = true; prepareRender(inst.rs)
      S.runHook(inst, h3, false, false, false)
      inst.rctx = nil; inst.inRenderHook = false; inst.in3D = false
    end
  end
  if frame then
    local r = inst.rs
    for name, rt in pairs(r.rts) do
      local copy = {}
      for i = 1, #rt.ops do copy[i] = rt.ops[i] end
      frame.surfaces["rt:" .. name] = { w = 1024, h = 1024, ops = copy, rt = true }
    end
    frame.surfaces.offscreen = nil
    for name, s in pairs(frame.surfaces) do
      if not s.rt then
        for _, iss in ipairs(layoutCheck(s.ops, s.w, s.h, inst.name .. " " .. name)) do
          R.report.layout = R.report.layout or {}
          local seen = R.layoutSeen or {}; R.layoutSeen = seen
          if not seen[iss] and #R.report.layout < 20 then seen[iss] = true; R.report.layout[#R.report.layout + 1] = iss end
        end
      end
    end
    if inst.camera then frame.camera = { origin = inst.camera.origin, angles = inst.camera.angles, fov = inst.camera.fov } end
    frame.view = { pos = S.eyePos(ply), ang = ply.eye, fov = S.defaultFov() }
    R.report.frames[#R.report.frames + 1] = frame
  end
end

-- Functions StarfallEx a631274 guards with `if not renderdata.isRendering then SF.Throw(<text>, 2)`
-- (libs_cl/render.lua; both texts occur). The guard runs before the sim's own code, so the text is exact.
-- Functions the sim does not implement get the guard on top of their API stub.
local GUARDED = {
  ["Not in rendering hook."] = { "setStencilEnable", "suppressEngineLighting", "setWriteDepthToDestAlpha", "setModelLighting",
    "resetModelLighting", "pushMatrix", "enableScissorRect", "disableScissorRect", "popMatrix", "getMatrix", "pushViewMatrix",
    "popViewMatrix", "setLightingMode", "getColor", "setMaterial", "setMaterialEffectAdd", "setMaterialEffectSub",
    "setMaterialEffectBloom", "setMaterialEffectDownsample", "setMaterialEffectTexturize", "setMaterialEffectColorModify",
    "drawBlurEffect", "selectRenderTarget", "setRenderTargetTexture", "setTextureFromScreen", "drawRoundedBox", "drawRoundedBoxEx",
    "drawRectFast", "drawRect", "drawRectRotatedFast", "drawRectRotated", "drawRectOutline", "drawCircle", "drawFilledCircle",
    "drawTriangle", "drawTexturedRectFast", "drawTexturedRect", "drawTexturedRectUVFast", "drawTexturedRectUV",
    "drawTexturedRectRotatedFast", "drawTexturedRectRotated", "drawTexturedTriangleUV", "drawPixelsRGB", "drawPixelsRGBA",
    "drawPixelsSubrectRGB", "drawPixelsSubrectRGBA", "drawLine", "drawText", "drawSimpleText", "drawSimpleTextOutlined",
    "draw3DSphere", "draw3DWireframeSphere", "draw3DLine", "draw3DBox", "draw3DWireframeBox", "draw3DBeam", "start3DBeam",
    "add3DBeam", "end3DBeam", "draw3DQuad", "draw3DQuadEasy", "draw3DQuadUV", "draw3DTriangle", "draw3DTriangleUV",
    "capturePixels", "captureImage", "setViewPort", "readPixel", "readPixelRGBA", "renderView", "enableClipping",
    "pushCustomClipPlane", "popCustomClipPlane", "setFogMode", "setFogColor", "setFogDensity", "setFogStart", "setFogEnd",
    "setFogHeight", "depthRange" },
  ["Not in a rendering hook."] = { "getColorModulation", "setColorModulation", "setCullMode", "clear", "clearRGBA", "enableDepth",
    "overrideBlend", "getBlend", "setBlend", "clearDepth" },
}
for text, names in pairs(GUARDED) do
  for _, n in ipairs(names) do
    local s = S.API.libs.render.fn[n]
    if s then
      local f = RL[n]
      if not f then local _, ps, rets = S.sig(s) f = S.makeStub("render." .. n, rets, ps) end
      RL[n] = function(...)
        local inst = S.cur
        if not inst.rctx and not inst.inRenderHook then error(text, 2) end
        return f(...)
      end
    end
  end
end

local prevStart = S.onRunStart
function S.onRunStart(run)
  prevStart(run)
  R = run
end
end
