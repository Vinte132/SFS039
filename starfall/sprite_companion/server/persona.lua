--@name sc/server/persona
--@server

--[[
    PERSONA ─ flavor layer. Reacts to events with personality-specific
    chat lines & FX triggers. Zero gameplay impact; purely cosmetic, and
    fully disableable via `voice_lines`.
]]

local R = SC.R
local C = R.use("core/config")
local E = R.use("core/events")
local N = R.use("core/netmsg")
local U = R.use("core/util")

local Persona = {}

local LINES = {
    guardian = {
        kill   = { "Threat neutralized.", "You're safe now.", "None shall harm you." },
        danger = { "Stay behind me!", "Hostiles inbound — I've got this." },
        pet    = { "*glows warmly*", "Your safety is my purpose." },
        abort  = { "Holding fire — you're too close!" },
    },
    playful = {
        kill   = { "Boop! ✦ Gone!", "Hehe, splat!", "Did you SEE that?!" },
        danger = { "Ooh ooh, zombies! My turn!", "Incoming funsies!" },
        pet    = { "Eeee! Again again!", "*spins happily*" },
        abort  = { "Whoa! Almost booped YOU. Careful!" },
    },
    stoic = {
        kill   = { "Done.", "Next.", "..." },
        danger = { "Contact.", "Engaging." },
        pet    = { "...acceptable.", "*dims slightly*" },
        abort  = { "Negative. Friendly proximity." },
    },
    chaotic = {
        kill   = { "BOOM BABY!", "AHAHAHA! MORE!", "The void hungers!!" },
        danger = { "OH YES. VIOLENCE TIME.", "Fresh meat approaches!" },
        pet    = { "*vibrates ominously*", "You DARE touch the sprite?! ...do it again." },
        abort  = { "Ugh, FINE, I won't blow you up. This time." },
    },
}

local say = U.throttle(2, function(category)
    if not C.get("voice_lines") then return end
    local set = LINES[C.get("persona")] or LINES.guardian
    local pool = set[category]
    if pool then
        N.send("sprite_say", { text = pool[math.random(#pool)] })
    end
end)

E.on("sc_kill", function() say("kill") end)
E.on("threats_updated", U.throttle(20, function() say("danger") end))
E.on("petted", function() say("pet") end)
E.on("strike_aborted", function() say("abort") end)

return Persona
