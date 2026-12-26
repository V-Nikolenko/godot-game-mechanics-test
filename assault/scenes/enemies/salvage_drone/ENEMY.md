# Salvage Drone (Emergency Cache Drone)

`assault/scenes/enemies/salvage_drone/` — a **world-event reward object**, not a combatant (plan
`docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md` §2.13, task t10). It drifts, flees when the player closes in,
warps out unless the player keeps hitting it, and drops pickups when destroyed. It never fights back and is never
counted as combat. The Assault `bonus_drone/` is a different, untouched entity (a route-driven score medal).

Never in an `ENEMIES_CLEARED` section; the encounter director places it only in Open Space (`EncounterCatalog.salvage_event()`, `EncounterDirector.try_spawn_event()`: an EVENT encounter 1250 px ahead of the player every 120-200 s, never while anything is engaged, cleaned after 90 s + 10 s; `Encounter.engaged()` is always false for it). The Assault harness row in
`test_salvage_drone.gd` exists only to prove the brain is mode-neutral.

## Shape

- `SalvageDrone extends BaseEnemy` + `SalvageDroneBrain extends EnemyBrain` + an `EnemyMover` + a `StateLight`.
- One r 22 circle shared by body and hurtbox (frozen for the art task). **No `ContactHitBox`**; one scene-authored
  `ContactProfile` in mode NONE (the contact-damage gate's `no_hitbox` exception, like the Bonus Drone).
- In group `enemies` (player weapons target it). `counts_toward_wave_clear`, `counts_as_escape` false, `score_value` 0,
  `threat_cost` 0: the Support Ship's ward filter skips it and the director never budgets it.
- Art: `assault/assets/sprites/enemies/salvage_drone/salvage_drone.png`, 48 x 48 at scale 1 (strict top-down swept chevron drone: steel teal-blue hull with a pale cyan edge, an orange cargo pod on the centre line with a cyan beacon baked in, a cyan nose dot, two rear thrusters; no tint, no child beacon sprite). It was drawn with a throwaway Godot script, not PixelLab (PixelLab candidates came out as fighters or dark and 28 px wide); say so if you want it regenerated.

## Phases (`SalvageDroneBrain.Phase`, append-only)

| Phase | What it does | Leaves when |
|---|---|---|
| IDLE | Orbits `idle_radius` 80 round its home at ≤ `idle_speed` 60 | player ≤ `perceive_radius` 700, or a hit -> FLEE; `idle_life` 60 s unnoticed and the player beyond `idle_warp_distance` 1200 (or absent) -> GONE, quietly |
| FLEE | `Steering.break_contact` away from the player at ≤ `flee_speed` 370 (`burst_speed` 520 while a burst runs); beyond `roam_radius` 1500 it seeks home instead | `escape_after` 18 s -> ESCAPE |
| ESCAPE | `StateLight` CHARGING, still fleeing, `escape_telegraph` 2 s | 2 s -> GONE; a hit -> FLEE with a `burst_seconds` 1.5 s burst and the next ESCAPE `interrupt_reset` 6 s later |
| GONE | `SalvageDrone.warp_out()`: a burst, freed; `was_killed` stays false, no payout | terminal |

Every clock is `x -= delta` (over at `<= 1e-6`); no `Timer`. The brain only requests motion from the mover.

## Payout

A kill draws `payout_min..payout_max` (1-2) scenes from `config.payout_scenes` (health tank, armor tank, temporary
shield / damage / health up) with the brain's seeded rng, and adds them **deferred** at the death position into
`reward_parent` (a field the director sets; null -> the drone's parent). Each pickup keeps an empty `persistent_id`, so
`PickupState` never records it. A second lethal hit in the same frame draws and pays nothing (`BaseEnemy`'s death latch).

## Files

```
salvage_drone/
├── ENEMY.md
├── salvage_drone.tscn
├── salvage_drone.gd             ← SalvageDrone: config, hit -> brain, warp_out(), deferred payout
├── salvage_drone_brain.gd       ← SalvageDroneBrain
└── salvage_drone_config.gd / .tres   (flat; payout_scenes is one PackedStringArray)
```

Tests: `tests/integration/test_salvage_drone.gd` plus the roster rows in `test_enemy_contact_damage.gd` (`no_hitbox`),
`test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` and `test_base_enemy.gd::_AUTHORED_CONTACT_MODES`.

---

## Design checklist (IDEAS §43)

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

**Known gaps:** it never fights and combines with nothing (accepted: a reward object); no off-screen indicator, so a fled drone is easy to lose (accepted: a HUD idea outside this phase).
