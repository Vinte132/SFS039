--@name Ultimate Sprite Companion
--@author StarfallExA-I
--@shared
--@includedir sprite_companion/core
--@includedir sprite_companion/shared
--@includedir sprite_companion/server
--@includedir sprite_companion/client

--[[
    ULTIMATE SPRITE COMPANION ─ entry chip
    ──────────────────────────────────────
    INCLUDE APPROACH (the "edge"):
      Classic SF projects use raw --@include + top-level code that runs
      eagerly and dumps everything into globals. This project instead uses:

      1. --@includedir       → whole folders bundled; add a file = zero
                               directive edits, no missed includes.
      2. core/registry.lua   → lazy, memoized module loader. A module's
                               code executes ONCE, only when first used,
                               and returns a table. No global pollution,
                               circular-dependency detection, and modules
                               can be hot-swapped for testing.
      3. core/scheduler.lua  → ONE think hook for the whole chip. Every
                               subsystem registers a task with its own
                               interval + CPU budget. The scheduler skips
                               work when quotaAverage() nears quotaMax(),
                               so the chip degrades gracefully instead of
                               erroring out ("cpu exceeded").
      4. Hot-path locals     → every module localizes the SF functions it
                               hammers (Vector, math, find.*) at load time;
                               table lookups are removed from inner loops.
      5. core/netmsg.lua     → batched/throttled net layer so config sync
                               and FX never flood the net channel.
]]

SC = {
    VERSION  = "1.0.0",
    BASE     = "sprite_companion/",
}

-- Boot the registry first (only eager require in the whole project).
SC.R = require("sprite_companion/core/registry.lua")

local R = SC.R

-- Shared foundations (both realms)
R.use("core/util")
R.use("core/events")
R.use("core/scheduler")
R.use("core/netmsg")
R.use("shared/schema")
R.use("core/config")

if SERVER then
    R.use("server/movement")
    R.use("server/targeting")
    R.use("server/interact")
    R.use("server/combat_explosive")
    R.use("server/combat_crush")
    R.use("server/protect")
    R.use("server/persona")
    R.use("server/ai_core").boot()
else
    setupPermissionRequest({ "entities.emitSound" }, "Sprite companion sounds/FX", true)
    R.use("client/theme")
    R.use("client/fx")
    R.use("client/sprite")
    R.use("client/widgets")
    R.use("client/menu").boot()
end
