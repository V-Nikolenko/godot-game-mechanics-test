# Salvage Drone — emergency cache drone

**Status:** Implemented

The Salvage Drone is a world-event reward in Open Space, not a combatant: it drifts, flees when you close in, warps out unless you keep hitting it, and drops pickups when destroyed. It never fights back and is never counted as combat; catch it before it warps.

**Concepts:** [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [squads](../../../../docs/game/systems/squads.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [hazards](../../../../docs/game/systems/hazards.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

## Design

### Behaviour

- **Drift.** Unnoticed, it drifts slowly round its home point. If you come close, or hit it, it takes fright.
- **Flee.** It runs away from you, from whichever side you are on, and does not calm down once it has started. If it strays too far from home, it turns back toward home instead.
- **Warp warning.** After it has fled for a while it begins to warp out: its light warns for a short time, still fleeing, and then it is gone. If you hit it during the warning, the warp is cancelled: it bursts forward, and the next warp warning comes later than the first.
- **Quiet exit.** If you never come near, it is gone after a while without any sign once you are far enough away.
- **Death and payout.** A kill drops one or two pickups from a short list (health tank, armour tank, and the temporary shield, damage and health boosts), drawn from a seeded roll at the place it died. A second lethal hit in the same moment pays nothing more.
- **It never fights.** It has no contact damage, nothing hurts on touch, and it sends nothing on the squad channel. A warp that ends it is not a kill: there is no payout.

### Telegraphs

The yellow state light shows the warp charge for a short time before the warp ([attack warnings](../../../../docs/game/systems/attack_warnings.md)). The hull never changes. A hit during the warning cancels it.

### Counterplay

Keep hitting it. It has more health than one shot removes, so the chase continues; the warning is your last chance, and a hit then buys more time. Your cruise speed is only a little faster than its flee speed, so closing in takes a while.

### Assault and Open Space

- **Open Space:** the encounter director places it as a world event, ahead of you, never while anything is engaged; if you do not notice it, it is gone after a while. See [encounters](../../../../docs/game/systems/encounters.md#the-salvage-drone).
- **Assault:** no level spawns it, and it has no route actions. The brain is mode-neutral and runs unchanged there, which a test proves.

### Difficulty

The level changes nothing about it ([difficulty](../../../../docs/game/systems/difficulty.md)).

## Design checklist

**Combat verb:** Can you catch it before it warps out?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A teal chevron with an orange cargo pod and a cyan beacon, drawn 44 × 39 (class 32–96 px, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | It wants to be outside `perceive_radius` 700. |
| 3 | Movement signature? | A slow ring (`idle_speed` 60), then flight at `flee_speed` 370, bursting to `burst_speed` 520 when a warp is interrupted. |
| 4 | How does it attack? | Never: no `ContactHitBox` (`test_one_r22_circle_is_shared_by_body_and_hurtbox_and_nothing_hurts_on_touch`). |
| 5 | Player approaches from behind? | It flees away from whichever side the player is on (`Steering.break_contact`). |
| 6 | Player boosts away? | Once fleeing it does not calm down: it runs until it warps. The player's 420 cruise closes on its 370 (`escape_after`). |
| 7 | Fights off-screen? | It runs in world space; unnoticed for `idle_life` 60 s and beyond 1200 px it warps out quietly. |
| 8 | Retreat or reposition? | It flees, turns back toward home past `roam_radius` 1500, and warps after `escape_after` 18 s. |
| 9 | Distinct telegraph? | A yellow `StateLight` for `escape_telegraph` 2 s before the warp; a hit cancels it (`test_a_hit_during_the_telegraph_cancels_it_with_a_burst_and_the_next_comes_6_s_later`). |
| 10 | Does killing it change the encounter? | Only the reward: 1–2 pickups (`test_a_kill_pays_one_or_two_seeded_pickups_into_reward_parent_the_next_frame`). |
| 11 | Works in Open Space without camera coordinates? | Yes: distances only (`test_salvage_drone.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | The brain runs unchanged under Assault (`test_assault_the_brain_runs_never_hurts_and_warps_out_on_its_timers`); no level spawns it and it has no route actions. |
| 13 | Does its sprite communicate its state? | The light shows the warp charge; the hull never changes (`StateLight`). It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 120, so one shot never ends the chase. |
| 15 | Works alone? | Yes, by design; it is never part of a combat encounter (`threat_cost` 0). |
| 16 | Better combined with? | Nothing: the director spawns it only while no encounter is engaged (`try_spawn_event()`). |
| 17 | Deterministic tests? | `test_salvage_drone.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** it never fights and combines with nothing (accepted: a reward object); no off-screen indicator, so a fled drone is easy to lose (accepted: no marker exists for it).

## Stats

Every value is read from `salvage_drone_config.tres` (field named in Setting) unless another file is named. Distances in px, times in s, speeds in px/s, turn rates in rad/s.

| Property | Value | Setting |
|---|---|---|
| Hull health | 120 | `max_health` |
| Contact damage | 0; no `ContactHitBox` | `collision_damage`; `salvage_drone.tscn` |
| Wave and escape counting | neither: it is not a wave ship and its escape costs nothing | `counts_toward_wave_clear`, `counts_as_escape` (both false) |
| Points | none (the payout is its reward) | `score_value` 0 |
| Encounter cost | 0: never budgeted; the Support Ship's ward filter skips it | `threat_cost` |
| Acceleration / turn rate | 1200 / 8.0 | `acceleration`, `max_turn_rate` |
| Hazard profile | avoidance 1.0, margin 60, resistance 0.0 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Drift | circles home at radius 80, speed 60 | `idle_radius`, `idle_speed` |
| Notice | the player within 700, or a hit | `perceive_radius` |
| Unnoticed life | 60, and warps quietly only while the player is beyond 1200 (or absent) | `idle_life`, `idle_warp_distance` |
| Flee speed | 370; a burst of 520 for 1.5 after an interrupted warp | `flee_speed`, `burst_speed`, `burst_seconds` |
| Roam limit | beyond 1500 from home it seeks home | `roam_radius` |
| Warp | starts after 18 of fleeing; warns for 2; the next warp after an interrupt comes 6 later | `escape_after`, `escape_telegraph`, `interrupt_reset` |
| Payout | 1–2 pickups drawn from five scenes | `payout_min`, `payout_max`, `payout_scenes` |
| Body | one circle, r 22, shared by the body and the hurtbox; one `ContactProfile` in mode NONE | `salvage_drone.tscn` → `CircleShape2D` |
| Sprite | `salvage_drone.png`, 48 × 48 at scale 1: a strict top-down swept chevron drone, steel teal-blue hull with a pale cyan edge, an orange cargo pod on the centre line with a cyan beacon baked in, a cyan nose dot, two rear thrusters; no tint, no child beacon sprite. Drawn with a throwaway Godot script, not PixelLab | `assault/assets/sprites/enemies/salvage_drone/salvage_drone.png` |
| Director placement | a world event 1250 ahead of the player every 120–200, never while engaged; cleaned after 90 + 10 | `EncounterCatalog.salvage_event()`, `EncounterDirector.try_spawn_event()`; the table on [encounters](../../../../docs/game/systems/encounters.md#limits-and-times) |

## Implementation

### Scene

`salvage_drone.tscn` with `salvage_drone.gd` (`SalvageDrone extends BaseEnemy`) at the root, configured by the flat `SalvageDroneConfig` in `salvage_drone_config.tres`. Children: `Sprite2D`, the root `HurtBox` and `Health`, a hit-flash `AnimationPlayer`, a scene-authored `ContactProfile` in mode NONE (the contact-damage gate's `no_hitbox` exception, like the [Bonus Drone](../bonus_drone/ENEMY.md)), an `EnemyMover` (AUTO), the `Brain` (`SalvageDroneBrain extends EnemyBrain`) and a `StateLight`. Group `enemies`, so player weapons target it. No `ContactHitBox`.

### Brain and phases

`SalvageDroneBrain.Phase { IDLE, FLEE, ESCAPE, GONE }` (append-only). The brain only requests motion from the mover; the flee uses `mover.break_contact()` (`EnemyMover`, which wraps `Steering.break_contact`).

| Phase | What it does | Leaves when |
|---|---|---|
| IDLE | Orbits `idle_radius` round its home at ≤ `idle_speed` | player ≤ `perceive_radius`, or a hit → FLEE; `idle_life` unnoticed and the player beyond `idle_warp_distance` (or absent) → GONE, quietly |
| FLEE | `break_contact` away from the player at ≤ `flee_speed` (`burst_speed` while a burst runs); beyond `roam_radius` it seeks home instead | `escape_after` → ESCAPE |
| ESCAPE | `StateLight` CHARGING, still fleeing, `escape_telegraph` | the telegraph ends → GONE; a hit → FLEE with a `burst_seconds` burst and the next ESCAPE `interrupt_reset` later |
| GONE | `SalvageDrone.warp_out()`: a burst, freed; `was_killed` stays false, no payout | terminal |

Every clock is `x -= delta` (over at `<= 1e-6`, `CLOCK_EPSILON`); no `Timer`.

### Weapons

None: it never attacks.

### Route actions

None: no level spawns it on a route ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Encounter use

The encounter director places it only in Open Space, as an EVENT encounter (`EncounterCatalog.salvage_event()`, `EncounterDirector.try_spawn_event()`; `Encounter.engaged()` is always false for it). It is never in an `ENEMIES_CLEARED` section. The numbers are on [encounters](../../../../docs/game/systems/encounters.md#limits-and-times); the spread and placement reach of `salvage_event()` and the refusal reasons are on the hub map ([open space](../../../../docs/architecture/modules/open_space.md)). It sends nothing on the squad channel ([squads](../../../../docs/game/systems/squads.md)). `threat_cost` 0 keeps it out of every budget. The Assault harness row in `test_salvage_drone.gd` exists only to prove the brain is mode-neutral.

### Payout

A kill draws `payout_min..payout_max` scenes from `config.payout_scenes` (health tank, armour tank, temporary shield, damage and health boosts) with the brain's seeded rng, and adds them **deferred** at the death position into `reward_parent` (a field the director sets; null → the drone's parent). Each pickup keeps an empty `persistent_id`, so `PickupState` never records it. A second lethal hit in the same frame draws and pays nothing (`BaseEnemy`'s death latch).

### Spawning

By the encounter director only (above); there is no WaveBuilder method and no level uses it.

### Tests

`tests/integration/test_salvage_drone.gd`, plus the roster rows in `test_enemy_contact_damage.gd` (`no_hitbox`), `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` and `test_base_enemy.gd::_AUTHORED_CONTACT_MODES`.

### Files

```text
salvage_drone/
├── ENEMY.md
├── salvage_drone.tscn
├── salvage_drone.gd                   SalvageDrone: config, hit -> brain, warp_out(), deferred payout
├── salvage_drone_brain.gd             SalvageDroneBrain
└── salvage_drone_config.gd / .tres    flat; payout_scenes is one PackedStringArray
```
