# Engine Wake — a capital ship's burning exhaust

**Role / threat:** One puff of the exhaust trail a hunting Dreadnought leaves behind it (IDEAS §9 "engine wake hazard", §24 "dangerous
exhaust trails"). It hurts whoever flies through it, the player and other enemies alike, never the ship that left it. It pulls and slows
nothing; the AI keeps clear of it. An overloaded Carrier leaves the same puffs at 0.8 of the radius (Phase 18 t10). Phase 12 plan §2.5 (`docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md`).

## Stats

| Property | Value |
|---|---|
| `kind` | `&"engine_wake"` |
| `radius` / `damage_radius` | 40 px / 40 px: the drawn ring **is** the damage radius, by **centre distance** (`Hazards.pulse_damage`) |
| `core_radius` | 0 |
| `stress_damage` / `stress_period` | 5 every 0.5 s (10 /s) |
| `duration` | 3.0 s, then it frees itself |
| `damage_cutoff` | 0.5 s: no stress in the last 0.5 s, and the drawing fades linearly to 0 over exactly that window (it hurts only while drawn bright; pulses land at 0.5 .. 2.0 s) |
| `avoid_weight` | 0.6 |
| Pull, swirl, slow, cycle | none |
| Scene | `engine_wake.tscn`: `EngineWake` (`engine_wake.gd`, a `HazardField`); code-drawn disc, core and ring, no texture |

## API

- `set_owner_group(group)` writes `HazardField.damage_exempt_group` (no stress to that group) and the `HazardInfo.exempt_group` (a mover in
  the group does not steer away from it). Call before `spawn_into()`.
- `set_scale_factors(radius_factor, life_factor)` multiplies `radius`, `damage_radius` and `duration` (a listing Dreadnought overburns). Call
  once, before `spawn_into()`.
- Spawned deferred through `spawn_into(Hazards.container(tree), at)`; with no container nothing is instanced.

## Behaviour

- Hull stress is a direct `received_damage` emit on the root `HurtBox` of every `enemies` / `player` node: it bypasses `EnemyShield`, an
  armoured boss refuses it (`armor_deflected`), and parts (`enemy_parts`) are never reached.
- Shared, bit-identical by default: `HazardField.damage_exempt_group` `&""` and `Hazards.pulse_damage(..., exempt_group := &"")`.
- No physics body, does not block line of sight.

## Tests

`tests/integration/test_engine_wake.gd` (scene numbers, 5 per 0.5 s at 30 px, nothing at 45 px, nothing after the cutoff, freed at
`duration`, exempt group, drawn radius == damage radius incl. scaled, fade, owner-group mover does not avoid it) and the exempt-group row of
`tests/unit/test_hazards.gd`.
