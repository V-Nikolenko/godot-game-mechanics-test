# Salvage Drone (Emergency Cache Drone)

`assault/scenes/enemies/salvage_drone/` — a **world-event reward object**, not a combatant (plan
`docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md` §2.13, task t10). It drifts, flees when the player closes in,
warps out unless the player keeps hitting it, and drops pickups when destroyed. It never fights back and is never
counted as combat. The Assault `bonus_drone/` is a different, untouched entity (a rail-driven score medal).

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
`PickupState` never records it.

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

## Design checklist (ideas §43)

| Question | Answer |
|---|---|
| Silhouette | A teal-blue chevron with an orange cargo pod and a cyan beacon: not the red Assault score drone |
| Preferred distance | Outside 700 px: it wants the player away |
| Movement signature | Slow ring drift, then a straight run that bursts when it is hit |
| Attack | None, ever |
| Player behind it | It runs on; the player's 420 cruise closes on its 370 |
| Player boosts away | It stops being noticed past 700 px and drifts again |
| Off-screen | Open Space has no camera culling; it warps out quietly after 60 s unnoticed and beyond 1200 px |
| Retreat / reposition | Flees; steers back toward its spawn past 1500 px; warps out after 18 s of fleeing |
| Telegraph | `StateLight` CHARGING for the 2 s before the warp; a hit cancels it |
| Destroying it changes the encounter | It pays 1-2 pickups; nothing else changes (not combat) |
| Armour / shields | None; 120 HP so one shot never ends the chase |
| Alone / combined | Alone by design; never in a combat encounter |
| Deterministic tests | Yes (seeded rng, hand-ticked in both harnesses) |
