# ✦ Ultimate Sprite Companion — StarfallEX + E2

A fully modular AI sprite companion for Garry's Mod that:

- **Follows & interacts** with you and other players (greetings, E-key petting, personality chat)
- **Picks up & fetches props** (physics-steered carry, mass caps, delivery to owner)
- **Protects players from zombies/NPCs** using two kill methods:
  - **Explosive strikes** (E2-style blast damage with a player-safety abort ring)
  - **Prop crushing** (leads the target, slams a 20-ton prop at configurable velocity)
- **Extensive in-game customization menu** — 50+ settings across 8 categories, generated automatically from a single schema

Two implementations are included: a full-featured **StarfallEX** chip (primary) and a compact **Expression 2** port.

---

## 📁 Folder Structure

```
.
├── starfall/
│   └── sprite_companion/              ← copy into garrysmod/data/starfall/
│       ├── main.lua                   ← ENTRY CHIP (open this in the SF editor & spawn)
│       │
│       ├── core/                      ← realm-agnostic framework
│       │   ├── registry.lua           lazy memoized module loader (the include "edge")
│       │   ├── util.lua               hot-path math helpers (localized stdlib)
│       │   ├── events.lua             pub/sub bus (modules never call each other directly)
│       │   ├── scheduler.lua          ONE think hook, per-task intervals + CPU budget guard
│       │   ├── netmsg.lua             batched/throttled net layer (10 Hz flush, packed JSON)
│       │   └── config.lua             live config store, owner-validated sync, persistence
│       │
│       ├── shared/
│       │   └── schema.lua             ★ SINGLE SOURCE OF TRUTH for every tweakable value
│       │
│       ├── server/
│       │   ├── ai_core.lua            state machine: IDLE/FOLLOW/STAY/CARRY/COMBAT
│       │   ├── movement.lua           spring-damped hover body (pure math, no physics)
│       │   ├── targeting.lua          threat scanner (cached, squared-distance, 1–10 Hz)
│       │   ├── protect.lua            weapon-choice logic (cluster→boom, loner→crush)
│       │   ├── combat_explosive.lua   blast strikes + player-safety abort
│       │   ├── combat_crush.lua       prop-crusher spawner (target leading, cleanup, caps)
│       │   ├── interact.lua           greetings, pickup/carry/fetch, chat commands, petting
│       │   └── persona.lua            4 personalities (guardian/playful/stoic/chaotic)
│       │
│       └── client/
│           ├── sprite.lua             holo body, extrapolated motion, ring-buffer trail
│           ├── fx.lua                 explosion/crush/pet/greet effects & sounds
│           ├── theme.lua              palette + fonts (restyle everything in one file)
│           ├── widgets.lua            immediate-mode GUI kit (slider/toggle/choice/color/text)
│           └── menu.lua               schema-driven menu + status HUD
│
└── expression2/
    └── sprite_companion/              ← copy into garrysmod/data/expression2/
        ├── sc_main.txt                ← paste/spawn this one (#includes the rest)
        ├── sc_config.txt              all tweakables + live `!sprite set <key> <val>`
        ├── sc_movement.txt            spring hover motion
        ├── sc_combat.txt              threat scan + explosive/crush strikes
        └── sc_interact.txt            greetings, pickup, chat commands
```

---

## 🚀 The Include Approach (and why it wins)

### What classic `--@include` projects do wrong

```lua
--@include lib/a.lua
--@include lib/b.lua   ← forget one and the chip errors at runtime
dofile("lib/a.lua")    ← executes EVERYTHING eagerly at init (quota spike)
-- ...globals everywhere, load-order landmines, no dependency graph
```

### What this project does instead

| Technique | Edge |
|---|---|
| **`--@includedir`** per folder | Whole directories bundled. Adding a module = create the file; zero directive edits, no missed includes. |
| **Lazy registry** (`core/registry.lua`) | `R.use("server/combat_crush")` executes a module **once, on first use**, memoizes the returned table. No global pollution (globals are slow `_G` lookups), circular-dep detection, live module hot-swapping for testing. Init cost is spread out instead of spiking at spawn — the most fragile moment of a chip's life. |
| **Single-hook scheduler** (`core/scheduler.lua`) | Instead of N modules each adding a `think` hook (every hook crossing costs quota even when idle), all subsystems register tasks with intervals. Threat scans run at 4 Hz, movement at tick rate, status at 2 Hz — each paying only what it needs. |
| **CPU budget guard** | If `quotaAverage()` nears `quotaMax() × budget`, non-priority tasks are **skipped** that tick. The sprite degrades gracefully (slower scans) instead of dying with *"cpu exceeded"*. Budget is user-tunable in the Performance tab. |
| **Hot-path locals** | Every module captures `math.*`, `find.*`, `timer.curtime` etc. into locals at load time — removes table lookups from inner loops. |
| **Batched netmsg** (`core/netmsg.lua`) | Menu edits and FX events are queued and flushed 10×/s packed into single net messages. Slider drags can't flood the channel; a burst of explosion FX becomes one packet. |
| **Squared-distance math** | All range checks use `getLengthSqr()` vs `range²`; `sqrt` never appears in a loop. |
| **Cached threat list** | `find.byClass("npc_*")` (expensive) runs only at scan rate; AI/combat/menu read the cached, pre-sorted result for free. |
| **Schema-driven everything** | One table (`shared/schema.lua`) generates the menu widgets, net sync, validation, and persistence. Adding a new option is **one line** — complexity stays flat as features grow. |

### E2's `#include` difference

E2 `#include` **pastes** files into one compile unit (shared scope, shared `@persist`), unlike Starfall's module system. The E2 port exploits that: config/movement/combat/interact share state directly, and a **phase-sliced scheduler** inside one `runOnTick` amortizes expensive `findByClass` calls across ticks with `perf()` guards so the chip never trips the ops cap.

---

## 🧰 Installation

### StarfallEX
1. Copy `starfall/sprite_companion/` into `garrysmod/data/starfall/sprite_companion/`
2. In-game: Starfall tool → open `sprite_companion/main.lua` → spawn the chip
3. Press **E on the chip** (or say `!sprite menu`) to open the customization menu

### Expression 2 (Wiremod)
1. Copy `expression2/sprite_companion/` into `garrysmod/data/expression2/sprite_companion/`
2. In-game: E2 tool → open `sprite_companion/sc_main.txt` → spawn
3. Say `!sprite help` for commands; tweak live with `!sprite set <key> <value>`

---

## 💬 Chat Commands (both versions)

| Command | Effect |
|---|---|
| `!sprite come` | Resume following you |
| `!sprite stay` | Hold current position |
| `!sprite guard` | Hold position + keep fighting |
| `!sprite passive` | Stand down (no combat) |
| `!sprite pickup` | Grab the nearest liftable prop |
| `!sprite fetch` | Grab a prop and bring it to you (SF) |
| `!sprite drop` | Release carried prop |
| `!sprite menu` | Open the customization menu (SF) |
| `!sprite set k v` | Live config tweak (E2) |

---

## 🎛 Customization Menu (Starfall)

Schema-generated, 8 tabs:

- **General** — name, command prefix, owner-only lock, personality (guardian / playful / stoic / chaotic)
- **Appearance** — core/aura colors (RGB sliders), size, glow, pulse, orbit rings, particle trail, dynamic light
- **Movement** — follow distance, hover height, speed, spring stiffness/damping, bobbing, idle orbit, teleport catch-up
- **Interaction** — greetings + range, prop pickup toggle/range/mass cap, carry height, fetch, E-key petting
- **Combat** — protect mode, protect-all-players, scan/engage ranges, attack mode (auto/explosive/crush/both), target filter (zombies / hostile NPCs / all NPCs)
- **Explosives** — damage, radius, cooldown, **player safe distance**, effect type, sound
- **Prop Crush** — crusher model, drop height, slam velocity, mass, cooldown, cleanup delay, live-crusher cap
- **Performance** — CPU budget %, scan rate (Hz), FX quality, max holograms, debug HUD

Settings sync owner→server→all clients (validated server-side) and persist to `sf_filedata` per player. Each tab has a **Reset Category** button.

## ⚔ Combat Logic

```
targeting (4 Hz)  →  threat cache (sorted by distance to nearest protectee)
       ↓
ai_core (20 Hz)   →  COMBAT state: hover between protectee & threat
       ↓                 ↓ inside engage_range?
protect.engage()  →  auto mode: cluster ≥ 2 → explosive | loner → crush
       ↓                                 (cooldown fallback to the other)
combat_explosive  →  blastDamage, ABORTED if any player within safe ring
combat_crush      →  leads target velocity, spawns crusher at height,
                     slams at -velocity, auto-cleanup, live cap
```

## ⚠️ Notes

- Explosive strikes require `game.blastDamage` permission on the server's SF config; a direct-damage fallback is included.
- Prop crushing respects the server's prop-spawn burst limits (`props.canSpawn()` checked).
- The E2 explosive uses the classic explosive-barrel idiom since vanilla E2 has no direct damage function; servers with damage extensions can swap one line in `sc_combat.txt`.
