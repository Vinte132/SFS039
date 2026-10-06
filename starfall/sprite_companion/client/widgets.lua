--@name sc/client/widgets
--@client

--[[
    WIDGETS ─ tiny immediate-mode GUI kit.

    Why immediate mode (vs. building a retained widget tree)?
      * the entire menu is generated from the schema every frame, so
        adding schema entries requires ZERO menu code changes
      * no object lifetime management, no GC churn
      * draws only while the menu is open → zero cost when closed

    Every widget returns its new value (or nil if unchanged).
]]

local R = SC.R
local Theme = R.use("client/theme")

local W = {}

local mx, my = 0, 0
local mDown, mPressed, mReleased = false, false, false
local activeId = nil        -- widget currently captured (slider drag / text focus)
local textBuffer = ""

function W.beginFrame(cursorX, cursorY, down, pressed, released)
    mx, my = cursorX, cursorY
    mDown, mPressed, mReleased = down, pressed, released
end

function W.endFrame()
    if mReleased and activeId and not activeId:find("^text_") then
        activeId = nil
    end
end

local function hovered(x, y, w, h)
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

function W.isActive(id) return activeId == id end
function W.clearActive() activeId = nil end

-- ── Label ─────────────────────────────────────────────────────────────
function W.label(x, y, text, font, color)
    render.setFont(font or Theme.fonts.body)
    render.setColor(color or Theme.colors.text)
    render.drawText(x, y, text)
end

-- ── Button ────────────────────────────────────────────────────────────
function W.button(id, x, y, w, h, text, accent)
    local hov = hovered(x, y, w, h)
    render.setColor(accent and Theme.colors.accent or Theme.colors.bgLight)
    render.drawRoundedBox(6, x, y, w, h)
    if hov then
        render.setColor(Theme.colors.hover)
        render.drawRoundedBox(6, x, y, w, h)
    end
    render.setFont(Theme.fonts.body)
    render.setColor(accent and Theme.colors.bg or Theme.colors.text)
    render.drawText(x + w / 2, y + h / 2 - 8, text, 1)
    return hov and mPressed
end

-- ── Toggle ────────────────────────────────────────────────────────────
function W.toggle(id, x, y, w, value, label)
    local h = 24
    local hov = hovered(x, y, w, h)

    render.setFont(Theme.fonts.body)
    render.setColor(Theme.colors.text)
    render.drawText(x, y + 4, label)

    local bx = x + w - 46
    render.setColor(value and Theme.colors.accent or Theme.colors.sliderBg)
    render.drawRoundedBox(10, bx, y + 2, 40, 20)
    render.setColor(Theme.colors.text)
    render.drawRoundedBox(8, value and (bx + 22) or (bx + 2), y + 4, 16, 16)

    if hov and mPressed then return not value end
    return nil
end

-- ── Slider ────────────────────────────────────────────────────────────
function W.slider(id, x, y, w, value, minV, maxV, step, label)
    local h = 38
    local barY = y + 22
    local hov = hovered(x, barY - 6, w, 18)

    render.setFont(Theme.fonts.body)
    render.setColor(Theme.colors.text)
    render.drawText(x, y, label)
    render.setColor(Theme.colors.textDim)
    local disp = (step and step < 1) and string.format("%.2f", value) or tostring(math.round(value))
    render.drawText(x + w, y, disp, 2)

    render.setColor(Theme.colors.sliderBg)
    render.drawRoundedBox(3, x, barY, w, 6)

    local frac = math.clamp((value - minV) / (maxV - minV), 0, 1)
    render.setColor(Theme.colors.accent)
    render.drawRoundedBox(3, x, barY, w * frac, 6)
    render.drawRoundedBox(7, x + w * frac - 7, barY - 4, 14, 14)

    if hov and mPressed then activeId = id end
    if activeId == id and mDown then
        local nf = math.clamp((mx - x) / w, 0, 1)
        local nv = minV + nf * (maxV - minV)
        if step and step > 0 then
            nv = math.round(nv / step) * step
        end
        nv = math.clamp(nv, minV, maxV)
        if math.abs(nv - value) > 1e-9 then return nv end
    end
    return nil
end

-- ── Choice (cycle button) ─────────────────────────────────────────────
function W.choice(id, x, y, w, value, options, label)
    local h = 26
    render.setFont(Theme.fonts.body)
    render.setColor(Theme.colors.text)
    render.drawText(x, y + 5, label)

    local bw = math.min(w * 0.52, 240)
    local bx = x + w - bw
    local hov = hovered(bx, y, bw, h)

    render.setColor(Theme.colors.bgLight)
    render.drawRoundedBox(6, bx, y, bw, h)
    if hov then
        render.setColor(Theme.colors.hover)
        render.drawRoundedBox(6, bx, y, bw, h)
    end
    render.setColor(Theme.colors.accent)
    local shown = tostring(value):gsub("^models/.*/", "")
    if #shown > 24 then shown = shown:sub(1, 22) .. ".." end
    render.drawText(bx + bw / 2, y + 5, "◂ " .. shown .. " ▸", 1)

    if hov and mPressed then
        local idx = 1
        for i = 1, #options do
            if options[i] == value then idx = i break end
        end
        -- Left half = previous, right half = next.
        local dir = (mx < bx + bw / 2) and -1 or 1
        idx = ((idx - 1 + dir) % #options) + 1
        return options[idx]
    end
    return nil
end

-- ── Color (3 compact sliders) ─────────────────────────────────────────
function W.color(id, x, y, w, value, label)
    render.setFont(Theme.fonts.body)
    render.setColor(Theme.colors.text)
    render.drawText(x, y, label)

    -- Preview swatch
    render.setColor(Color(value[1], value[2], value[3]))
    render.drawRoundedBox(4, x + w - 30, y, 26, 18)

    local changed = nil
    local chans = { "R", "G", "B" }
    local cols = { Theme.colors.bad, Theme.colors.good, Theme.colors.accent }
    for i = 1, 3 do
        local cy = y + 18 + (i - 1) * 20
        local cid = id .. "_c" .. i
        local barX, barW = x + 18, w - 60

        render.setFont(Theme.fonts.small)
        render.setColor(cols[i])
        render.drawText(x, cy + 1, chans[i])

        render.setColor(Theme.colors.sliderBg)
        render.drawRoundedBox(3, barX, cy + 4, barW, 5)
        local frac = value[i] / 255
        render.setColor(cols[i])
        render.drawRoundedBox(3, barX, cy + 4, barW * frac, 5)
        render.drawRoundedBox(5, barX + barW * frac - 5, cy + 1, 10, 10)

        render.setColor(Theme.colors.textDim)
        render.drawText(x + w - 60 + 24 + 12, cy, tostring(math.round(value[i])), 1)

        local hov = hovered(barX, cy - 2, barW, 14)
        if hov and mPressed then activeId = cid end
        if activeId == cid and mDown then
            local nv = math.clamp(math.round((mx - barX) / barW * 255), 0, 255)
            if nv ~= value[i] then
                changed = { value[1], value[2], value[3] }
                changed[i] = nv
            end
        end
    end
    return changed
end

-- ── Text field ────────────────────────────────────────────────────────
function W.text(id, x, y, w, value, label)
    local h = 26
    render.setFont(Theme.fonts.body)
    render.setColor(Theme.colors.text)
    render.drawText(x, y + 5, label)

    local bw = math.min(w * 0.52, 240)
    local bx = x + w - bw
    local focus = activeId == ("text_" .. id)
    local hov = hovered(bx, y, bw, h)

    render.setColor(Theme.colors.sliderBg)
    render.drawRoundedBox(6, bx, y, bw, h)
    if focus then
        render.setColor(Theme.colors.accentDim)
        render.drawRoundedBox(6, bx, y, bw, h)
    end
    render.setColor(focus and Theme.colors.accent or Theme.colors.text)
    render.drawText(bx + 8, y + 5, (focus and textBuffer or tostring(value)) .. (focus and "_" or ""))

    if hov and mPressed then
        activeId = "text_" .. id
        textBuffer = tostring(value)
    elseif mPressed and focus and not hov then
        activeId = nil
        return textBuffer
    end
    return nil
end

--- Feed keyboard input into a focused text field.
-- Returns committed string when Enter pressed on the focused field.
function W.feedKey(id, key)
    if activeId ~= ("text_" .. id) then return nil end
    if key == KEY.ENTER then
        activeId = nil
        return textBuffer
    elseif key == KEY.BACKSPACE then
        textBuffer = textBuffer:sub(1, -2)
    else
        local ch = input.getKeyName(key)
        if ch and #ch == 1 then
            if not input.isKeyDown(KEY.LSHIFT) then ch = ch:lower() end
            if #textBuffer < 32 then textBuffer = textBuffer .. ch end
        elseif key == KEY.SPACE then
            textBuffer = textBuffer .. " "
        end
    end
end

function W.focusedText() return activeId and activeId:find("^text_") ~= nil end
function W.focusedTextId() return activeId and activeId:match("^text_(.+)$") end

return W
