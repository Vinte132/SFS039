# Chip: <name>

## What it does
<1–3 sentences>

## Realm
client / server / shared

## Inputs / outputs
- Wire inputs/outputs, net messages (name → payload types), user commands

## Tunable CFG values (optimizer will search these)
| name | min | max | default |
|------|-----|-----|---------|
| hudX | 0 | 1920 | 20 |

## Pass criteria (becomes the score function)
- e.g. "turret error < 2° by t=3s", "HUD fully on-screen at 1280–3840 width", "no CPU quota warnings"

## Out of scope
- <things the implementer should NOT add>
