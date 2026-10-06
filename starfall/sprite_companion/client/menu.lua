--@name sc/client/menu
--@client

--[[
    MENU ─ full customization UI, generated 100% from shared/schema.lua.

    * open with: Use (E) on the chip, or chat "!sprite menu"
    * left column = categories (from schema), right = that category's items
    * every edit → C.set() → optimistic local apply + validated server sync
    * also draws a minimal status HUD (state / threats / kills / CPU)

    Because widgets are immediate-mode and the layout loop just walks the
    schema, this file never needs touching when options are added.
]]

local R      = SC.R
local C      = R.use("core/config")
local N      = R.use("core/netmsg")
local Theme  = R.use("client/theme")
local W      = R.use("client/widgets")
local Schema = R.use("shared/schema")

local Menu = {}

local open = false
local activeTab = 1
local scroll = 0
local status = { state = "IDLE", mode = "follow", threats = 0, kills = 0, cpu = 0, carrying = false }

-- Mouse state
local cx, cy = 256, 256
local mDown, mPressed, mReleased = false, false, false

local MW, MH = 820, 560   -- menu size

local function setOpen(on)
    if open == on then return end
    open = on
    if on then
        pcall(enableCursor, true)
    else
        pcall(enableCursor, false)
        W.clearActive()
    end
end

N.receive("open_menu", function() setOpen(true) end)
N.receive("sprite_status", function(d) status = d end)

-- Use key on the chip toggles the menu.
hook.add("playerchat", "sc_menu_chat", function(ply, text)
    if ply ~= player() then return end
    local prefix = C.get("chat_prefix")
    if text:lower() == (prefix .. " menu"):lower() then
        setOpen(true)
    end
end)

hook.add("KeyPress", "sc_menu_use", function(ply, key)
    if ply ~= player() or key ~= IN_KEY.USE then return end
    local tr = ply:getEyeTrace()
    if tr.Entity == chip() and tr.HitPos:getDistance(ply:getShootPos()) < 150 then
        setOpen(not open)
    end
end)

-- Input plumbing
hook.add("inputPressed", "sc_menu_key", function(key)
    if not open then return end
    if key == KEY.ESCAPE then setOpen(false) return end

    if key == MOUSE.MOUSE1 then
        mDown, mPressed = true, true
        return
    end
    if key == MOUSE.MOUSE_WHEEL_UP then scroll = math.max(0, scroll - 30) return end
    if key == MOUSE.MOUSE_WHEEL_DOWN then scroll = scroll + 30 return end

    -- Text field input
    local fid = W.focusedTextId()
    if fid then
        local committed = W.feedKey(fid, key)
        if committed then C.set(fid, committed) end
    end
end)

hook.add("inputReleased", "sc_menu_key_up", function(key)
    if key == MOUSE.MOUSE1 then
        mDown, mReleased = false, true
    end
end)

hook.add("mousemoved", "sc_menu_mouse", function(dx, dy)
    if not open then return end
    local w, h = render.getGameResolution()
    cx = math.clamp(cx + dx, 0, w)
    cy = math.clamp(cy + dy, 0, h)
end)

-- ── Drawing ───────────────────────────────────────────────────────────
local function drawItem(it, x, y, w)
    local key = it.key
    local val = C.get(key)
    local newVal, height

    if it.type == "slider" then
        newVal = W.slider(key, x, y, w, val, it.min, it.max, it.step, it.label)
        height = 44
    elseif it.type == "toggle" then
        newVal = W.toggle(key, x, y, w, val, it.label)
        height = 32
    elseif it.type == "choice" then
        newVal = W.choice(key, x, y, w, val, it.options, it.label)
        height = 34
    elseif it.type == "color" then
        newVal = W.color(key, x, y, w, val, it.label)
        height = 84
    elseif it.type == "text" then
        newVal = W.text(key, x, y, w, val, it.label)
        height = 34
    else
        height = 0
    end

    if newVal ~= nil then C.set(key, newVal) end
    return height
end

local function drawMenu(w, h)
    local x0 = (w - MW) / 2
    local y0 = (h - MH) / 2

    W.beginFrame(cx, cy, mDown, mPressed, mReleased)

    -- Window
    render.setColor(Theme.colors.bg)
    render.drawRoundedBox(12, x0, y0, MW, MH)

    -- Title bar
    render.setFont(Theme.fonts.title)
    render.setColor(Theme.colors.accent)
    render.drawText(x0 + 20, y0 + 14, "✦ " .. tostring(C.get("name")) .. " — Sprite Companion")
    render.setFont(Theme.fonts.small)
    render.setColor(Theme.colors.textDim)
    render.drawText(x0 + 20, y0 + 42, "v" .. SC.VERSION .. "  •  schema-driven config  •  ESC to close")

    if W.button("close", x0 + MW - 44, y0 + 12, 32, 32, "✕") then
        setOpen(false)
    end

    -- Category sidebar
    local SCHEMA = Schema.SCHEMA
    local sbX, sbY, sbW = x0 + 14, y0 + 64, 170
    for i = 1, #SCHEMA do
        local cat = SCHEMA[i]
        local by = sbY + (i - 1) * 42
        if W.button("tab_" .. i, sbX, by, sbW, 36, cat.icon .. "  " .. cat.label, i == activeTab) then
            activeTab = i
            scroll = 0
        end
    end

    -- Status footer in sidebar
    local fy = y0 + MH - 108
    render.setColor(Theme.colors.panel)
    render.drawRoundedBox(8, sbX, fy, sbW, 94)
    render.setFont(Theme.fonts.small)
    render.setColor(Theme.colors.textDim)
    render.drawText(sbX + 10, fy + 8,  "State: ")
    render.drawText(sbX + 10, fy + 24, "Mode: ")
    render.drawText(sbX + 10, fy + 40, "Threats: ")
    render.drawText(sbX + 10, fy + 56, "Kills: ")
    render.drawText(sbX + 10, fy + 72, "CPU: ")
    render.setColor(Theme.colors.text)
    render.drawText(sbX + 70, fy + 8,  tostring(status.state))
    render.drawText(sbX + 70, fy + 24, tostring(status.mode))
    render.setColor(status.threats > 0 and Theme.colors.bad or Theme.colors.good)
    render.drawText(sbX + 70, fy + 40, tostring(status.threats))
    render.setColor(Theme.colors.warn)
    render.drawText(sbX + 70, fy + 56, tostring(status.kills))
    render.setColor(status.cpu > 70 and Theme.colors.bad or Theme.colors.good)
    render.drawText(sbX + 70, fy + 72, tostring(status.cpu) .. "%")

    -- Item panel (scrolling, clipped)
    local pX = sbX + sbW + 14
    local pY = y0 + 64
    local pW = MW - (pX - x0) - 18
    local pH = MH - 80

    render.setColor(Theme.colors.panel)
    render.drawRoundedBox(10, pX, pY, pW, pH)

    render.enableClipping(true)
    render.pushCustomClipPlane(Vector(0, 1, 0), pY)
    render.pushCustomClipPlane(Vector(0, -1, 0), -(pY + pH))

    local items = SCHEMA[activeTab].items
    local iy = pY + 16 - scroll
    local iw = pW - 40
    local totalH = 0
    for i = 1, #items do
        local hUsed = drawItem(items[i], pX + 20, iy, iw)
        iy = iy + hUsed + 6
        totalH = totalH + hUsed + 6
    end

    render.popCustomClipPlane()
    render.popCustomClipPlane()
    render.enableClipping(false)

    -- Clamp scroll to content.
    scroll = math.clamp(scroll, 0, math.max(0, totalH - pH + 32))

    -- Reset-category button
    if W.button("reset_cat", pX + pW - 140, y0 + MH - 46, 126, 30, "Reset Category") then
        local defs = Schema.defaults()
        for i = 1, #items do
            C.set(items[i].key, defs[items[i].key])
        end
    end

    -- Cursor
    render.setColor(Theme.colors.text)
    render.drawRoundedBox(2, cx - 1, cy - 8, 2, 16)
    render.drawRoundedBox(2, cx - 8, cy - 1, 16, 2)

    W.endFrame()
    mPressed, mReleased = false, false
end

local function drawHud(w, h)
    if not C.get("debug_hud") then return end
    render.setFont(Theme.fonts.small)
    render.setColor(Theme.colors.bg)
    render.drawRoundedBox(6, 12, h - 70, 230, 58)
    render.setColor(Theme.colors.accent)
    render.drawText(20, h - 64, "✦ " .. tostring(C.get("name")))
    render.setColor(Theme.colors.textDim)
    render.drawText(20, h - 48, "state=" .. tostring(status.state) .. " threats=" .. tostring(status.threats))
    render.drawText(20, h - 32, "kills=" .. tostring(status.kills) .. " cpu=" .. tostring(status.cpu) .. "%"
        .. (status.carrying and " [carrying]" or ""))
end

function Menu.boot()
    hook.add("drawhud", "sc_menu", function()
        Theme.ensure()
        local w, h = render.getGameResolution()
        drawHud(w, h)
        if open then drawMenu(w, h) end
    end)

    print("[SC] Client ready. Press E on the chip or say '" ..
        tostring(C.get("chat_prefix")) .. " menu' to open the customization menu.")
end

return Menu
