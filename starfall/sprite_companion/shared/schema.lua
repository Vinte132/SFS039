--@name sc/shared/schema
--@shared

--[[
    SCHEMA ─ single source of truth for EVERY tweakable value.

    The menu (client) and config store (shared) are both generated from
    this table, so adding a new option is ONE line here:
      * it appears in the menu automatically (correct widget by type)
      * it syncs server<->client automatically
      * it persists to file automatically

    Entry types:
      slider  { min, max, step, default }
      toggle  { default }
      choice  { options = {..}, default }
      color   { default = {r,g,b} }
      text    { default }
]]

local SCHEMA = {
    {
        id = "general", label = "General", icon = "★",
        items = {
            { key = "enabled",        label = "Sprite Enabled",        type = "toggle", default = true },
            { key = "name",           label = "Sprite Name",           type = "text",   default = "Wisp" },
            { key = "owner_only_cmd", label = "Only Owner Commands",   type = "toggle", default = true },
            { key = "voice_lines",    label = "Chat Personality",      type = "toggle", default = true },
            { key = "chat_prefix",    label = "Command Prefix",        type = "text",   default = "!sprite" },
            { key = "persona",        label = "Personality",           type = "choice", default = "guardian",
              options = { "guardian", "playful", "stoic", "chaotic" } },
        },
    },
    {
        id = "visual", label = "Appearance", icon = "✦",
        items = {
            { key = "color",          label = "Core Color",            type = "color",  default = { 120, 200, 255 } },
            { key = "color2",         label = "Aura Color",            type = "color",  default = { 255, 255, 255 } },
            { key = "size",           label = "Sprite Size",           type = "slider", min = 4,   max = 64,  step = 1,    default = 18 },
            { key = "glow_intensity", label = "Glow Intensity",        type = "slider", min = 0,   max = 3,   step = 0.05, default = 1.2 },
            { key = "trail",          label = "Particle Trail",        type = "toggle", default = true },
            { key = "trail_length",   label = "Trail Length",          type = "slider", min = 2,   max = 40,  step = 1,    default = 14 },
            { key = "pulse_speed",    label = "Pulse Speed",           type = "slider", min = 0,   max = 10,  step = 0.1,  default = 3 },
            { key = "ring_count",     label = "Orbit Rings",           type = "slider", min = 0,   max = 4,   step = 1,    default = 2 },
            { key = "light",          label = "Dynamic Light",         type = "toggle", default = true },
            { key = "light_radius",   label = "Light Radius",          type = "slider", min = 32,  max = 512, step = 8,    default = 180 },
        },
    },
    {
        id = "movement", label = "Movement", icon = "➤",
        items = {
            { key = "follow_dist",    label = "Follow Distance",       type = "slider", min = 30,  max = 400, step = 5,    default = 90 },
            { key = "hover_height",   label = "Hover Height",          type = "slider", min = 10,  max = 150, step = 2,    default = 55 },
            { key = "speed",          label = "Move Speed",            type = "slider", min = 50,  max = 2000, step = 25,  default = 600 },
            { key = "stiffness",      label = "Spring Stiffness",      type = "slider", min = 1,   max = 40,  step = 0.5,  default = 12 },
            { key = "damping",        label = "Spring Damping",        type = "slider", min = 1,   max = 20,  step = 0.5,  default = 6 },
            { key = "bob_amp",        label = "Bob Amplitude",         type = "slider", min = 0,   max = 20,  step = 0.5,  default = 5 },
            { key = "bob_speed",      label = "Bob Speed",             type = "slider", min = 0,   max = 10,  step = 0.1,  default = 2.4 },
            { key = "orbit_mode",     label = "Idle Orbit Owner",      type = "toggle", default = true },
            { key = "orbit_radius",   label = "Orbit Radius",          type = "slider", min = 20,  max = 200, step = 5,    default = 70 },
            { key = "teleport_dist",  label = "Teleport If Further",   type = "slider", min = 500, max = 5000, step = 100, default = 1500 },
        },
    },
    {
        id = "interact", label = "Interaction", icon = "✋",
        items = {
            { key = "greet_players",  label = "Greet Players",         type = "toggle", default = true },
            { key = "greet_range",    label = "Greet Range",           type = "slider", min = 50,  max = 600, step = 10,  default = 250 },
            { key = "pickup_enabled", label = "Prop Pickup",           type = "toggle", default = true },
            { key = "pickup_range",   label = "Pickup Range",          type = "slider", min = 50,  max = 500, step = 10,  default = 200 },
            { key = "pickup_mass",    label = "Max Prop Mass",         type = "slider", min = 10,  max = 2000, step = 10, default = 350 },
            { key = "carry_height",   label = "Carry Height",          type = "slider", min = 20,  max = 150, step = 5,   default = 60 },
            { key = "fetch_to_owner", label = "Fetch Props To Owner",  type = "toggle", default = true },
            { key = "pet_response",   label = "React To Use Key (E)",  type = "toggle", default = true },
        },
    },
    {
        id = "combat", label = "Combat", icon = "⚔",
        items = {
            { key = "protect_enabled", label = "Protect Mode",         type = "toggle", default = true },
            { key = "protect_others",  label = "Protect All Players",  type = "toggle", default = true },
            { key = "threat_range",    label = "Threat Scan Range",    type = "slider", min = 200, max = 3000, step = 50, default = 1200 },
            { key = "engage_range",    label = "Engage Range",         type = "slider", min = 100, max = 1500, step = 25, default = 700 },
            { key = "attack_mode",     label = "Attack Mode",          type = "choice", default = "auto",
              options = { "auto", "explosive", "crush", "both" } },
            { key = "target_filter",   label = "Target Filter",        type = "choice", default = "zombies",
              options = { "zombies", "hostile_npcs", "all_npcs" } },
        },
    },
    {
        id = "explosive", label = "Explosives", icon = "✹",
        items = {
            { key = "boom_damage",    label = "Explosion Damage",      type = "slider", min = 10,  max = 200, step = 5,   default = 80 },
            { key = "boom_radius",    label = "Explosion Radius",      type = "slider", min = 50,  max = 500, step = 10,  default = 180 },
            { key = "boom_cooldown",  label = "Cooldown (s)",          type = "slider", min = 0.5, max = 15,  step = 0.5, default = 3 },
            { key = "boom_safe_dist", label = "Player Safe Distance",  type = "slider", min = 50,  max = 500, step = 10,  default = 160 },
            { key = "boom_effect",    label = "Explosion Effect",      type = "choice", default = "Explosion",
              options = { "Explosion", "HelicopterMegaBomb", "cball_explode" } },
            { key = "boom_sound",     label = "Explosion Sound",       type = "toggle", default = true },
        },
    },
    {
        id = "crush", label = "Prop Crush", icon = "▼",
        items = {
            { key = "crush_prop",     label = "Crusher Model",         type = "choice", default = "models/props_phx/cannonball_solid.mdl",
              options = {
                  "models/props_phx/cannonball_solid.mdl",
                  "models/props_junk/sawblade001a.mdl",
                  "models/props_phx/misc/flakshell_big.mdl",
                  "models/props_c17/oildrum001_explosive.mdl",
              } },
            { key = "crush_height",   label = "Drop Height",           type = "slider", min = 100, max = 1200, step = 25, default = 450 },
            { key = "crush_speed",    label = "Slam Velocity",         type = "slider", min = 500, max = 10000, step = 100, default = 4000 },
            { key = "crush_mass",     label = "Crusher Mass",          type = "slider", min = 100, max = 50000, step = 100, default = 20000 },
            { key = "crush_cooldown", label = "Cooldown (s)",          type = "slider", min = 0.5, max = 15,  step = 0.5, default = 2 },
            { key = "crush_cleanup",  label = "Cleanup Delay (s)",     type = "slider", min = 1,   max = 20,  step = 1,   default = 4 },
            { key = "crush_count",    label = "Max Live Crushers",     type = "slider", min = 1,   max = 6,   step = 1,   default = 2 },
        },
    },
    {
        id = "performance", label = "Performance", icon = "⚡",
        items = {
            { key = "cpu_budget",     label = "CPU Budget %",          type = "slider", min = 20,  max = 90,  step = 5,   default = 55 },
            { key = "scan_rate",      label = "Threat Scan Rate (Hz)", type = "slider", min = 1,   max = 10,  step = 1,   default = 4 },
            { key = "fx_quality",     label = "FX Quality",            type = "choice", default = "high",
              options = { "low", "medium", "high" } },
            { key = "max_holos",      label = "Max Holograms",         type = "slider", min = 1,   max = 12,  step = 1,   default = 8 },
            { key = "debug_hud",      label = "Debug Overlay",         type = "toggle", default = false },
        },
    },
}

local M = { SCHEMA = SCHEMA }

--- Flatten schema into { key → default }.
function M.defaults()
    local out = {}
    for c = 1, #SCHEMA do
        local items = SCHEMA[c].items
        for i = 1, #items do
            local it = items[i]
            if it.type == "color" then
                out[it.key] = { it.default[1], it.default[2], it.default[3] }
            else
                out[it.key] = it.default
            end
        end
    end
    return out
end

--- Find item definition by key.
function M.item(key)
    for c = 1, #SCHEMA do
        local items = SCHEMA[c].items
        for i = 1, #items do
            if items[i].key == key then return items[i], SCHEMA[c] end
        end
    end
end

--- Validate + coerce a value against its schema entry.
function M.sanitize(key, value)
    local it = M.item(key)
    if not it then return nil end
    local t = it.type
    if t == "slider" then
        local n = tonumber(value)
        if not n then return nil end
        return math.clamp(n, it.min, it.max)
    elseif t == "toggle" then
        return value and true or false
    elseif t == "choice" then
        for i = 1, #it.options do
            if it.options[i] == value then return value end
        end
        return it.default
    elseif t == "color" then
        if type(value) ~= "table" then return nil end
        return {
            math.clamp(tonumber(value[1]) or 255, 0, 255),
            math.clamp(tonumber(value[2]) or 255, 0, 255),
            math.clamp(tonumber(value[3]) or 255, 0, 255),
        }
    elseif t == "text" then
        return tostring(value):sub(1, 48)
    end
end

return M
