--@name sc/client/theme
--@client

--[[
    THEME ─ centralized colors/fonts for menu + HUD.
    Change the palette here; every widget updates.
]]

local Theme = {}

Theme.colors = {
    bg        = Color(18, 20, 28, 235),
    bgLight   = Color(28, 32, 44, 255),
    panel     = Color(24, 27, 37, 250),
    accent    = Color(120, 200, 255),
    accentDim = Color(120, 200, 255, 60),
    text      = Color(230, 235, 245),
    textDim   = Color(150, 158, 175),
    good      = Color(110, 230, 150),
    warn      = Color(255, 190, 90),
    bad       = Color(255, 110, 110),
    sliderBg  = Color(40, 45, 60),
    hover     = Color(255, 255, 255, 18),
}

Theme.fonts = {}

function Theme.init()
    Theme.fonts.title  = render.createFont("Roboto", 26, 700, true)
    Theme.fonts.header = render.createFont("Roboto", 18, 600, true)
    Theme.fonts.body   = render.createFont("Roboto", 15, 400, true)
    Theme.fonts.small  = render.createFont("Roboto", 12, 400, true)
end

-- Fonts must be created in a render context on some SF builds; lazy-init.
local inited = false
function Theme.ensure()
    if inited then return end
    inited = true
    pcall(Theme.init)
end

return Theme
