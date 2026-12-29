# Where documents and the game disagree

- Add a row when a document and the code disagree and the same change does not fix it.
- Remove the row when it is resolved. Git keeps the history.
- The code is the source of truth. When the code may be the side that is wrong, the row goes under
  [Undecided](#undecided-the-game-may-be-wrong) and the owner decides.
- A row about a weapon goes under [Waiting for the weapon rework](#waiting-for-the-weapon-rework), not under Undecided. No page marks a weapon rule as undecided.
- Name the file and the setting, not a line number. One row per cause. *Found* is a date.
- Do not use [discovered-bugs.md](discovered-bugs.md): it is a closed log. Live problems a player meets are in
  [game-structure.md → Known problems](game-structure.md#known-problems).

## The document is wrong

| Document | It says | The code does | Found |
|---|---|---|---|
| [Writing rules](standards/documentation.md#2-where-it-goes-and-what-it-is-called) | a lore log gets its row on the page of the interactable that shows it | no interactable shows lore logs: `lore_log_pickup.gd` collects them and the pause menu reader (`lore_log_list.gd`) shows them | 2026-12-28 |
| [Fang](../assault/scenes/race/racers/fang/RACER.md) | `fire_cd` is 0.7 s, and no limit on how often Fang lunges is described | `fang_hunt_state.gd` `fire_cd` = 1.4; `fang_lunge_state.gd` allows the first lunge after `initial_delay` 20 s, then one per `lunge_cooldown` 10 s | 2026-12-28 |
| [Isac](../assault/scenes/race/racers/isac/RACER.md) | fires every 0.12 s at any ship in its radius, about 33 damage per second | `isac_spray_state.gd` `fire_interval` = 0.25 (16 damage per second), and it fires only at a ship ahead and within `aim_tol` of its line | 2026-12-28 |
| [Isac](../assault/scenes/race/racers/isac/RACER.md) | positions near ship clusters and drifts toward the densest part of the field | `isac_prowl_state.gd` steers at the nearest panel ahead or holds its lane; nothing looks for clusters (the script's header comment says the same as the document) | 2026-12-28 |
| [Booster Gold](../assault/scenes/race/racers/booster_gold/RACER.md) | `fire_cd` 0.5 s, dash `cooldown` 7 s | `bg_reclaim_state.gd` `fire_cd` = 1.0; `bg_dash_state.gd` `cooldown` = 12, and the first dash waits `initial_delay` 25 s | 2026-12-28 |
| [Booster Gold](../assault/scenes/race/racers/booster_gold/RACER.md) | its speed decay of 16 is the lowest | `isac.tscn` `decay_per_sec` = 14; `booster_gold.tscn` has 16 | 2026-12-28 |
| [Bogomol](../assault/scenes/race/racers/bogomol/RACER.md) | places a mine with `RaceWorld.track_y_for_screen_y`, under Bogomol's parent | no such function; `bogomol_mine_state.gd` adds the mine to the `race_track` node at `to_local(drop_at)` | 2026-12-28 |
| [Race hazards](../assault/scenes/race/track/RACE_HAZARDS.md) | speed effects are still to come | `race_level_1.tscn` has a `SpeedStreaks` node (`speed_streaks.gd`) | 2026-12-28 |
| [Scoring internals](assault-spawning-scoring-internals.md) | a skill challenge starts at the `trigger_time` of its `SkillChallengeResource` | `level_1_director.gd` starts it at the `trigger_time` of the layout's event (`layout_event.gd`); nothing reads the resource's field | 2026-12-28 |
| [Ship modules](../global/ship_modules/SHIP_MODULES.md) | EMP Blast disables every enemy that is not immune | `emp_blast_module.gd`: an enemy whose `answers_emp()` is true gets `apply_emp()` and can still be hit; only the others are disabled | 2026-12-28 |
| [Ship modules](../global/ship_modules/SHIP_MODULES.md) | `warp_module_active` and `overclock_module_active` are on `PlayerBase` | each ship declares them: `player_fighter.gd` and `player_ship.gd` | 2026-12-28 |
| [Ship modules](../global/ship_modules/SHIP_MODULES.md) | Plasma Nova hits the enemies on screen | `plasma_nova_module.gd` hits every node in groups `enemies` and `enemy_parts`, wherever it is | 2026-12-28 |
| [Infiltration](architecture/modules/infiltration.md) | `effects/` and `entities/props/explosive_barrel/` are empty placeholder folders | neither folder exists | 2026-12-28 |
| [Infiltration](architecture/modules/infiltration.md) | `should_emit_dash_effect()` spaces the dash afterimages | nothing calls it; `update_dash_particles()` in `player_visual_controller.gd` emits for the whole dash | 2026-12-28 |
| [Infiltration](architecture/modules/infiltration.md) | the test level holds a backdrop, the player and the pause menu | `TestIsometricScene.tscn` also holds `LogRecord`, an information log | 2026-12-28 |
| [Infiltration](architecture/modules/infiltration.md) and [Global](architecture/modules/global.md) | physics layer 3 is named `environemnt_player` | `project.godot` `2d_physics/layer_3` = `environment_player` | 2026-12-28 |
| [Open Space](architecture/modules/open_space.md) | the ship's shield relies on the default of `bind_progression` | `player_ship.tscn` sets `bind_progression` = true on `ShieldComponent` | 2026-12-28 |
| [Open Space](architecture/modules/open_space.md) | both planet resources set a `background_texture` | only `edelia.tres` does | 2026-12-28 |
| [Global](architecture/modules/global.md) | there are 10 pickups | `global/pickups/scenes/` holds 12 | 2026-12-28 |
| [Global](architecture/modules/global.md) | `ShipConfig` is the base of ten configs | 25 classes extend it | 2026-12-28 |
| [Game structure](game-structure.md) | the player carries "homing and warhead rockets" | the two sub-weapons are named Homing Missile and Missiles Barrage (`display_name` in `homing_missile.tres` and `missile_barrage.tres`) | 2026-12-28 |
| [Game structure](game-structure.md) | the saves hold boost charges, the steering scheme and the difficulty | `ship_progression.cfg` also holds `permanent_shield_count`, and `settings.cfg` also holds `camera_motion` | 2026-12-28 |
| [Space Fortress](../assault/scenes/enemies/space_fortress/ENEMY.md) | a spoke's tip speed comes from `spin_rate` | the setting is `beam_spin_rate` in `space_fortress_config.gd` | 2026-12-28 |
| Enemy documents, for example [Fighter](../assault/scenes/enemies/fighter/ENEMY.md) | route actions are classes, such as `FighterRouteActions` | no `*_route_actions.gd` under `assault/scenes/enemies/` declares a `class_name` | 2026-12-28 |

## Undecided: the game may be wrong

| Where | What does not match | What has to be decided | Found |
|---|---|---|---|
| `permanent_charges` in the six racer scenes under `assault/scenes/race/racers/` | every racer has 10 shield charges; the `RACER.md` files say 1, and 2 for Bogomol | whether 10 is meant or is a test value left in | 2026-12-28 |
| `race_asteroid.gd` `_ready()`, `race_asteroid.tscn` `ContactHitBox` | the script and [Race hazards](../assault/scenes/race/track/RACE_HAZARDS.md) say the contact box is disabled. Only `monitoring` is switched off, so it still hits: a ship that grazes the asteroid, short of its lethal `danger_size`, takes `contact_damage` 40 | whether a graze should hurt | 2026-12-28 |
| `score_tracker.gd` `_award_survival()`, `_on_skill_completed()` | they look for the player in group `players`; the group is `player`. The survival and skill popups are placed at the world origin, not beside the ship | whether to correct the group name | 2026-12-28 |
| `score_tracker.gd` `_on_orphan_spawned()` | [Scoring](game/systems/scoring.md) says shards belong to no wave, and the comment in `score_tracker.gd` says an enemy announced outside a wave never counts toward a wave clear. The code keeps a wave −1 for them and pays its bonus when all of them are destroyed | whether shards should pay a wave bonus | 2026-12-28 |
| `score_tracker.gd` `_on_player_health_changed()`, `skill_challenge_runner.gd` | [Scoring](game/systems/scoring.md) says damage cuts the combo and spoils a clean challenge. Each takes the first hull change it sees as the starting value, so a first hit usually costs no combo in a mission and still pays the clean bonus in a challenge window | whether the first hit should count | 2026-12-28 |
| `score_tracker.gd` `_maybe_award_wave_clear()` | [Scoring internals](assault-spawning-scoring-internals.md) says the bonus is paid when the wave is fully cleared. It is paid when every ship that has appeared so far is destroyed, so ships that arrive later add nothing | whether the bonus should wait for the whole wave | 2026-12-28 |
| `score_tracker.gd` `_on_enemy_died()`, `_on_enemy_freed()` | [Scoring internals](assault-spawning-scoring-internals.md) says a ship left over from the last section contributes to no wave tally. It keeps its wave number, so it counts for, or spoils, the new section's wave with the same number | whether leftover ships should be left out | 2026-12-28 |
| `level_1_layout.tscn` `StationAssault` (`enemies_cleared_timeout` 240), `level_director.gd` `_wait_enemies_cleared()` | the Space Fortress has no way out of its own, so after 240 s of the fight the director frees it and the mission goes on, with no message. The Fortress's [ENEMY.md](../assault/scenes/enemies/space_fortress/ENEMY.md) names the number only | whether the limit is a rule of the fight or a safety net | 2026-12-29 |
| `level_1_layout.tscn` `DeepSpace`, `wave_manager.gd` `advance()` | the 3.5 s wave (Heavy Gunship) is listed before the 2.0 s and 3.0 s waves, so those two wait until 3.5 s. Their delays are then already spent, so five Fighters, five drones and the turret pair appear on one tick with the Gunship, without stagger. The lint and the timeline dock show them at 2.0 and 3.0 s. The order was kept on purpose when the level was converted; the lost stagger is written nowhere | whether to sort the waves or keep the order | 2026-12-29 |
| `assault_layout.gd` `level_seed` | the layout exports a seed that nothing reads; `WaveManager.level_seed` is used. Both are 0x5EED15 today, so an edit in the layout has no effect | whether to connect the field or remove it | 2026-12-29 |
| `player_base.gd` `_apply_damage()`, the comment above it, [Ship modules](../global/ship_modules/SHIP_MODULES.md) | the comment and the module page say `damage_reduction` applies only when the hull takes the hit. The code works it out before temporary health, so Armour Plating, a Parry and the Boost Drive spare temporary health too. A shield charge is never spared by it. See [Health, armour and shields](game/systems/health_and_armour.md#when-you-are-hit) | whether reduction should apply to temporary health | 2026-12-29 |
| `shield_component.gd` header, `_restart_regen()` | the header says permanent charges return after a time of no damage. Only `consume_one()` and `set_all_zero()` restart the wait, so a hit on the hull does not. See [Health, armour and shields](game/systems/health_and_armour.md#shield-charges) | whether a hull hit should restart the wait | 2026-12-29 |
| `parry_module.gd` `get_description()` | the menu text says a Parry negates all incoming damage for 0.5 s. A shield charge is spent first, so a parried hit still costs a charge while one is up. See [Health, armour and shields](game/systems/health_and_armour.md#when-you-are-hit) | whether a Parry should spare the charge | 2026-12-29 |
| `final_resort_module.gd` `_disengage()` | the menu text promises the HP back. The code restores the lower of the saved and the current HP, so the ship stays at 1 unless healed meanwhile | whether turning it off should give the HP back | 2026-12-28 |
| `shield_overload_module.gd` | the menu text says it destroys nearby projectiles, and [Ship modules](../global/ship_modules/SHIP_MODULES.md) adds that it pushes enemies away. Nothing joins the groups in `_BULLET_GROUPS`, and no enemy has `apply_knockback()` | whether to build the two effects or stop promising them | 2026-12-28 |
| `engine_boost_module.gd` `_BOOST_DURATION` | the menu text says 0.4 s; the value is 0.55 s, and [Ship modules](../global/ship_modules/SHIP_MODULES.md) says 0.55 s | which duration is meant | 2026-12-28 |
| `plasma_nova_module.gd`, `emp_blast_module.gd` `get_description()` | the menu text limits Plasma Nova to enemies "on screen" and EMP Blast to "nearby" enemies. Neither has a range limit | whether the text or the reach is wrong | 2026-12-28 |
| `fortuna_station_01_race_mission_first_cup.tres` `mission_number` | First Cup is mission 1, as is Edelia's Orbit, so the two share a stored result and the race shows the other mission's stars | which number First Cup should have | 2026-12-28 |
| `hazards.gd` `pulse_damage()` (reads only groups `enemies` and `player`) | allied fighters (group `allies`) take no hull stress from wells, reactor fields or engine wakes, no blast from an exploding wreck and no placed mine, although enemy beams and asteroids hurt them. [Hazards](game/systems/hazards.md#hull-stress) and [Wrecks and cover](game/systems/wrecks_and_cover.md#explosive-wrecks) say so, and no document says whether it is meant | whether allied fighters should take hull stress and blasts | 2026-12-29 |

## Waiting for the weapon rework

The owner decided on 2026-12-28 that documents describe the weapons as they work now, and that a later epic reworks all weapons. These rows are the input of that epic. No page marks them as undecided.

| Where | What does not match | What has to be decided | Found |
|---|---|---|---|
| `beam_behavior.gd` `tick()`, the Mining Laser's stop | the laser takes enemies, parts and asteroids as targets, but its one ray stops at the first solid body and leaves that body out. So an asteroid, a wreck or an ordinary ship (Fighter, drones, Missile Corvette and others) is never burned by it, and only what lies before that body is. Ships behind a fixed structure or a Heavy Gunship are burned. See [projectiles](game/systems/projectiles.md#the-mining-laser) | whether the laser should burn the body it stops at, and so ordinary ships and asteroids | 2026-12-28 |
| `damage_multiplier`, read only by `beam_behavior.gd` | the Final Resort menu text promises tripled damage, `temporary_damage_up_pickup.gd` says "Weapon output overcharged!", and [Ship modules](../global/ship_modules/SHIP_MODULES.md) gives a multiplier of 3.0. Bullets and rockets never read it, so only the Mining Laser gets stronger | whether every weapon should get the bonus | 2026-12-28 |
| `default.tres` `pellet_spread_deg` | the Standard gun has 60, the class default, and `straight_behavior.gd` scatters any straight shot by half of it to either side. Its comment names only the Gatling, and `weapon_mode.gd` calls the setting spread-only | whether the Standard gun should scatter | 2026-12-28 |
