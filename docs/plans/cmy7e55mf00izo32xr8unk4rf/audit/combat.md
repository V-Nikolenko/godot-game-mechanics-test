# Combat half: audit of the shared rules

Scope: `global.md` 142-1100, `assault.md` 663-990 and 1135-1297, `BULLET_POOL.md`, `enemy-roster.md` 711-757 and 808-888.
Method: passages read in full; every rule below was read in the `.gd`, `.tscn` or `.tres` named beside it. **Nothing was run** (except C3, later): no Godot,
no tests. "From code" means deduced by reading. Paths are relative to the repo; `E/` = `assault/scenes/enemies/`,
`P/` = `assault/scenes/projectiles/`, `H/` = `assault/scenes/hazards/`, `GC/` = `global/components/`.

## 0. Proposed pages

| Page (`docs/game/systems/`) | Owns | Why separate |
|---|---|---|
| `health_and_armour` | player damage order, shield charges, invulnerability, enemy health, damage types, deflection, plates, enemy shields, contact damage | one question: "what happens when X is hit" |
| `projectiles` | who can hit whom, what can be shot down, what outlives its owner, where shots end, friendly fire | the hit matrix is asked by every weapon and enemy page. Numbers per round or rocket do **not** go here, see below |
| `attack_warnings` (new id) | the state light language, drawn lines, the red-is-honest rule | about 25 `ENEMY.md` files need exactly this one link; buried in `enemy_behaviour` it would be a heading in a long page |
| `hazards` | pull, swirl, slow, hull stress, asteroids, how enemies avoid them, the big-hull blast rule | the fields share one script; avoidance is the other half of the same rule |
| `wrecks_and_cover` | wrecks, derelicts, debris, explosive wrecks, hull pieces, what cover blocks, guided weapons and cover, hull crushing | "what blocks what" is a table of its own |
| `jamming_and_emp` | ability lock, boost disruption, EMP on player / enemies / seekers, hijack | all attack the tools, not the hull |
| `destructible_parts` | parts, locked parts, wreckage, hull share, what reaches a part | used by 4 ships; the phase page builds on it |
| `boss_phases` | one-way ladders, reinforcements, ram, exhaust wake, boss death | reinforcements / ram / wake are each short and used by 2-3 ships only; one page of four sections beats four stubs |
| `squads` | roles, attack window, messages and who reacts, formation break | Open Space encounter messages and the role board are told together today |
| `enemy_behaviour` | notice, lose, search, return home, engagement time and break-off, sight | per enemy numbers stay in `ENEMY.md` |

Weapon family values: the writing rules already plan `ROUNDS.md` and `ROCKETS.md` beside `BEAMS.md` and `MINES.md`
([documentation.md](../../../standards/documentation.md#2-where-it-goes-and-what-it-is-called)). The round table (roster 815-822) and the rocket table (roster 858-864) belong there.
Creating those two pages in this epic avoids parking numbers in `projectiles.md` and moving them again.

## 1. Section map

Kinds: **R** rules of play, **V** values, **C** code recipe / API, **E** editor steps, **H** project history, **T** test facts, **1** facts of one element.
"stays" = stays in the module document, cleaned of rules and history. Sizes are characters including tables.

### 1a. `docs/architecture/modules/global.md`

| Heading / block (line) | Chars | Holds | Destination | Also told in |
|---|---|---|---|---|
| 5. Integration recipes, intro and "Not every component" (142-146) | 1500 | C | stays | open_space.md §3.2.1, §3.2.3 |
| - "Every component has a characterization test" (148-161) | 1300 | T | stays as a table component -> test | the per-section "Gated by" lines |
| Health + TempHealth (163) | 2000 | C, R (stack = half base, 5 stacks) | R -> `health_and_armour`; C stays (keep the `stack_hp` trap) | *Shield* ordering paragraph |
| Hurtbox / Hitbox: API, collision wiring (178, 214-227) | 1500 | C | stays | tests/README geometry gates |
| - Sparing a host (182-189) | 750 | C, R (own rockets pass a heavy) | R -> `projectiles`; C stays | assault.md rockets; `heavy_gunship/ENEMY.md`, `carrier/ENEMY.md` |
| - Contact hitboxes are scene-authored (191-212) | 1700 | E, T, H (18 px box story) | E stays; H drop | — |
| - Geometry: hurtbox covers body (218) | 700 | C, T | stays | `.claude/rules/` |
| Armour that deflects (230-255) | 2400 | R, C | R -> `health_and_armour`; C stays | assault.md 820-826; DefenseProfile 518 |
| - First shipped user: Ram (257-260) | 450 | 1 | `ram_corvette/ENEMY.md` (already there) | same |
| Enemy shields: hook (262-276) | 1300 | C, R (shield eats shot; beams bypass) | R -> `health_and_armour`; C stays | assault.md 824 |
| - `EnemyShield` (278-297) | 2300 | C, V (defaults), T, H (P-15) | V: per-ship values to the owners' docs; C stays | `support_ship/ENEMY.md` |
| Destructible parts (299-353) | 5540 | C (tree, exports, API), R (hit rule, wreckage, who reaches), T | R -> `destructible_parts`; C stays | assault.md 1219-1276 |
| Boss phase ladder: `BossPhase`, driver, own_phase (355-381) | 3400 | C, V | R (one way, in order) -> `boss_phases`; C stays | each boss `ENEMY.md` |
| - `ShieldSector` (365-372) | 1000 | C, R (kill the generator) | R -> `health_and_armour` *Generator bubbles*; C stays, own heading | `space_fortress`, `dreadnought`, `carrier` ENEMY.md |
| - Heavy can use it / several tracks (386-388) | 1600 | H, C, 1 | C one line stays; H drop; 1 -> `dreadnought/ENEMY.md` | assault.md 1270 |
| Boss reinforcements (390-434) | 6640 | C mostly, R few, T | R -> `boss_phases`; C stays; hangar options kept next to `Carrier` link | `carrier/ENEMY.md` *Hangars*; scoring.md *Ships launched by a carrier or a boss* |
| Capital-ship ram (436-456) | 2610 | C, R | R -> `boss_phases`; C stays (keep `mover.halt()` trap 453) | `dreadnought`, `carrier` ENEMY.md |
| Capital-ship exhaust trail (458-472) | 1480 | C, R | R -> `boss_phases`; C stays | `engine_wake/HAZARD.md` |
| CollisionLayers (474-500) | 1500 | C, V, T | stays (table is the reference; `projectiles` links to it) | `project.godot` |
| DefenseProfile (502-522) | 1530 | C, H | stays, fix two sentences (section 3) | — |
| ContactProfile and ContactBlast (524-561) | 3030 | C, R (modes, blast) | R -> `health_and_armour` *Contact*; C stays | `swarm_drone`, `razor_drone`, `ram_corvette` ENEMY.md |
| SquadController (563-617) | 4950 | C, R (roles), H (Ph2/Ph3) | R -> `squads`; C stays | roster 788-793; `fighter/ENEMY.md` *Squad* |
| AnchorIdle: base machine (619-637, 675-682) | 2400 | C, R | R -> `enemy_behaviour`; C stays | assault.md 718-747; each ENEMY.md "Hub idle" |
| - Encounter lifecycle (638-673) | 4900 | C, R (leash, search, regroup), T, H | R -> `enemy_behaviour` (leash, search) and `squads` (regroup); C stays | open_space.md encounters |
| - Phase 13 primitives and threat (674) | 900 | C, V, H | C stays under *Steering*; threat_cost -> other agent (difficulty) | roster threat table |
| StateLight (684-728) | 3760 | R (state table), C, E (sizes), T, 1 (exceptions) | R -> `attack_warnings`; C/E stay | `state_light.gd` header; roster *Quick rules* / *Reading an enemy* |
| AttackController (730-755) | 2160 | C, H ("existing users unaffected") | stays | BULLET_POOL.md; `Facing, one rule` |
| SquadComms (757-793) | 5100 | C, R (who posts, who reacts), V, H | R -> `squads`; C stays | open_space.md encounters; ENEMY.md *Squad reactions* |
| IdleProfile (795-826) | 5550 | C, V, 1 (per family kind), H, T | C stays; one line of R (idle ships loop, perch, escort) -> `enemy_behaviour`; kinds per family -> ENEMY.md | ENEMY.md "Hub idle" |
| Enemy AI: recipe, requests, turn rate, facing, constraint, single writer (828-888) | 5000 | C, E | stays | PROJECT.md conventions |
| - Idle cost tier (889-904) | 1900 | C, T (µs figures), H | stays shortened; µs figures -> tests/README.md | — |
| - Ally hooks (905-909) | 1000 | C, R (repair, tow refused while committed) | R -> `support_ship/ENEMY.md`; C stays | same |
| - hazard_fine_drift, EMP override, routes (910-919) | 800 | C traps | stays | assault.md EMP lines |
| - `EnemyWorld` (921-930) | 1500 | C | stays | assault.md 669-685 |
| - `TargetInfo`, line of sight (932-944) | 1200 | C, R (what blocks sight) | R -> `wrecks_and_cover` | `line_of_sight.gd` |
| - `CoverDetour` (946-958) | 1900 | C, V, R | R -> `wrecks_and_cover`; C stays | assault.md 862; roster 745, 871 |
| - `EngagementBudget` (960-974) | 1000 | C, R | R -> `enemy_behaviour`; C stays | assault.md 705-797 |
| - `BurstClock`, `DubinsPath` (976-1000) | 1700 | C, T | stays | — |
| Hazards: contract, pooled mine (1002-1008) | 1060 | C, 1 (mine footprint) | C stays; mine numbers -> `MINES.md` (already there) | assault.md 895 |
| - table of files (1010-1017) | 5020 | C, R inside (falloff, big hull) | R -> `hazards`; C stays, split long cells | — |
| - Hull crushing (1019) | 900 | R, C, T | R -> `wrecks_and_cover`; C stays | assault.md 1194-1196; roster 747 |
| - Enemies feel / steer round (1021-1023) | 3330 | C, R (temperament, commits ignore it), T | R -> `hazards`; C stays | roster 713-719 |
| - Laser wall segment (1025) | 1770 | C, T (measured px), H | C stays; measurements drop (dossier has them) | BEAMS.md |
| - Players feel hazards (1027) | 1120 | R, C | R -> `hazards`; C stays | open_space.md boost |
| - Hazard gates (1029-1035, 1069) | 940 | T | tests list on `hazards` *Implementation* | — |
| - Boost disruption (1037) | 1670 | R, V, C, T | R/V -> `jamming_and_emp`; C stays | assault.md 891; SHIP_MODULES.md |
| - EMP hook Ph7 (1039) | 1140 | H (stand-in replaced), C | **drop**: superseded by 1041; keep the `emp_changed` clock sentence | 1041 |
| - EMP Phase 9 (1041) | 2840 | C, R | R -> `jamming_and_emp`; C stays | assault.md 862, 982 |
| - Ability lock (1043-1061) | 2790 | C, R, V | R -> `jamming_and_emp`; C stays | `jamming_structure/ENEMY.md` |
| - Lock tells (1063) | 1350 | R (what is shown), C | R -> `jamming_and_emp`; C stays | open_space.md HUD |
| - Seeking ordnance (1065) | 3320 | C, R, V, H | R/V -> `jamming_and_emp` *Hijacking*; C stays | assault.md 863-864, 983; `hacker_frigate/ENEMY.md` |
| - Projectiles in fields (1067) | 930 | R, C | R -> `hazards` | `gravity_well/HAZARD.md` |
| ProjectileLifetime (1072-1091) | 1500 | C, T | stays | assault.md 828-846 |
| - Container, persist, exhausted pool (1092-1098) | 1100 | C, 1 | move to `BULLET_POOL.md` (its owner) | BULLET_POOL.md §1, §7 |
| Shield + ordering (1100-1111) | 1800 | C, R | R -> `health_and_armour`; C stays | `shield_component.gd` header |

### 1b. `docs/architecture/modules/assault.md`

| Heading / block (line) | Chars | Holds | Destination | Also told in |
|---|---|---|---|---|
| Enemy AI in Assault: scope note, provider (663-685) | 1950 | C | stays | global.md `EnemyWorld` |
| - `AssaultCorridorConstraint` (687-703) | 1420 | C, V, R (cannot stay off-screen) | C stays; one R line -> `enemy_behaviour` | — |
| - Razor, Swarm paragraphs (705-731, 738-742) | 2800 | 1, H ("Phase 1's proof consumer") | already in their ENEMY.md: drop after a diff | `razor_drone`, `swarm_drone` ENEMY.md |
| - Carrier's drones screen it (733-736) | 490 | 1, V | `swarm_drone/ENEMY.md` *Screening its Carrier* (exists) | roster 751 |
| - Sniper / Bomber / Ram idle and specialists (744-760) | 1660 | 1, V, R (one attack per life) | ENEMY.md; R -> `enemy_behaviour`; **keep** "Bomber never in ENEMIES_CLEARED" in *Levels & director* | BULLET_POOL.md 218, 241 |
| - Level 1's corvettes and supports (762-766) | 500 | 1 (placement times) | other agent (levels) | `level_1_layout.tscn` |
| - Missile Corvette, Support Ship, Fighter, Gatling, COVER (768-802) | 3930 | 1, H | ENEMY.md (exist); drop | same |
| Projectiles & bullet pool: player bullet (804-826) | 1900 | R, C, T | R -> `projectiles`, `health_and_armour`; C stays | global.md *Armour*; `bullet.gd` header |
| - Different despawn boundaries (828-848) | 2000 | C, R (shots end off screen), H, T | R -> `projectiles`; C stays | global.md ProjectileLifetime |
| - round family (849-860) | 1200 | C, V | V -> `ROUNDS.md` | roster 808-837; BULLET_POOL.md 296-318 |
| - `enemy_ordnance/` (861) | 1610 | C, V, R | V -> `bomber/ENEMY.md`, `MINES.md`, `dreadnought/ENEMY.md` (torpedo); R (defuse) -> `projectiles` | roster 839-848; BULLET_POOL.md 200-225 |
| - `enemy_rockets/` (862) | 5310 | C, V, R, T, one paragraph | V and per-kind behaviour -> `ROCKETS.md`; R -> `projectiles`; C stays, cut up | roster 851-885; BULLET_POOL.md 227-244 |
| - `missiles/`, `hijack_pulse/`, `piercing_beam/` (863-865) | 1330 | 1, R | hijack -> `jamming_and_emp`; dart -> `hacker_frigate/ENEMY.md`; rockets -> weapon pages later | global.md 1065 |
| Mines and the Mine Layer (872-921) | 6130 | 1, V, C, T | `MINES.md`, `mine_layer/ENEMY.md`, `minefield/HAZARD.md` (all exist); module keeps 3 lines | those three |
| Enemy energy weapons (923-950) | 4690 | C, V, R, T | `BEAMS.md` (exists); R (who a beam hits) -> `projectiles`; `EnergyHitScan` stays | BEAMS.md; global.md 347-350 |
| Turret and mount: turret, brain, mount seam (952-970) | 4200 | C | stays | `defense_turret/ENEMY.md` |
| - `line_clear`, traverse (967) | 900 | C trap | stays; R (each gun checks its own line) -> `wrecks_and_cover` | roster 745 |
| - Art, burst, wall, beam, battery, ring, fan, tube (971-975) | 4080 | V, C, 1 | V -> `defense_turret/ENEMY.md` *mount table* (one table for 12 variants); C stays | host ENEMY.md files |
| - Groups, generator, emplacement, fence, twin, tender (976-981) | 8650 | 1 | existing ENEMY.md / STRUCTURE.md: diff, then drop | those files |
| - Jamming structure, hacker, variants (982-984) | 6100 | 1, V, R | ENEMY.md exist; R -> `jamming_and_emp` | those files; global.md 1041-1065 |
| - `AssaultDrift`, tests (985-989) | 300 | C, T | stays | — |
| Hazards: intro, asteroids, `LaserRay` (1135-1154) | 1560 | C, R (level lasers hit only the player), 1 | R -> `hazards`; rest `laser_ray/HAZARD.md` | same |
| - Well, anomaly, gravity field, EMP zone (1156-1178) | 2540 | 1, V | HAZARD.md exist; drop after diff | those files |
| - Wrecks, capital pieces, crushing, deaths, explosive (1180-1208) | 4330 | R, V, C, T | R -> `wrecks_and_cover`; V -> `wreck/HAZARD.md`; C (seeded roll, deferred spawn) stays | `wreck/HAZARD.md`; roster 713-755 |
| - Minefields (1211) | 460 | 1 | `minefield/HAZARD.md` | same |
| Enemies: roster paragraph (1215-1225) | 5740 | 1, H, one sentence of 4900 characters | replace with a link to game-reference; content is in ENEMY.md | carrier, fortress, gunship ENEMY.md |
| Per-instance config resources (1227-1247) | 1700 | C | stays | global.md `ShipConfig` |
| - Fortress, Dreadnought (1249-1276) | 4390 | 1, H (task list t6-t14), C (boss frees itself) | ENEMY.md; H drop; the two "load-bearing" rules (1265-1268) stay under global.md `BossDeathSequence` | those ENEMY.md |
| - `enemies_cleared_timeout`, polling (1278-1296) | 1860 | C, H | move to *Levels & director* (wrong heading today) | other agent |

### 1c. `docs/BULLET_POOL.md` and `docs/enemy-roster.md`

| Heading | Chars | Holds | Destination | Also told in |
|---|---|---|---|---|
| Architecture, How It Works 1-3 | 3950 | C, stale snippets | stays as the pool's page (move under `docs/architecture/` is the planner's choice); delete copied code | `bullet_pool.gd` header |
| Key Design Decisions 1-5 | 1870 | C, H ("Why?") | shorten; decision 3 has a wrong sentence (section 3) | same doc *How It Works*, *Failure Modes* |
| 6. Cancelling (`cancel_active()`) | 1450 | C trap | stays | `bullet_pool.gd` |
| 7. Outliving the Owner | 2140 | C, R, V | R -> `projectiles`; C stays; V to family pages | global.md 1093 |
| 8. Enemy rockets | 1690 | C, V, T | two-tick `expired` and submunition ownership stay; V -> `ROCKETS.md` | assault.md 862; roster 873-876 |
| Container Hierarchy, Usage (246-338) | 4350 | C, E, stale legacy bolt example | stays, one example | assault.md 850-860 |
| Failure Modes, Physics Safety, Testing, Summary (342-479) | 5700 | C, repeats | merge: "double fire" is told 3 times, "ship dies" twice, summary repeats all | itself |
| roster: Hazard profile and wrecks (711-739) | 2300 | V, R | R -> `hazards` / `wrecks_and_cover`; the table compares, so it may stay (roster) but needs 6 missing ships | `*_config.tres`; global.md 1021 |
| roster: Four heavy ships on the battlefield (741-754) | 1090 | **R, best plain text we have** | `destructible_parts`, `wrecks_and_cover`, `hazards` | global.md 1015-1019 |
| roster: Enemy Rounds (808-837) | 3020 | V, C, T | table -> `ROUNDS.md`; C stays in BULLET_POOL.md | assault.md 850; BULLET_POOL.md 296 |
| roster: Enemy ordnance (839-848) | 820 | R, 1 | R -> `projectiles`; rest link | assault.md 861 |
| roster: Enemy rockets (851-885) | 3730 | V, R, C, T | table -> `ROCKETS.md`; collision bullet -> `projectiles`; test notes -> tests/README.md | assault.md 862 |

## 2. Rules of play per page, verified in code

"Text today" = best current wording to start from. Values are Normal difficulty.

### 2.1 `health_and_armour`

Text today: global.md *Health*, *Shield*, *Armour*, *Enemy shields*, *ContactProfile*; no page tells it from the player's side.

**The player takes a hit** (`global/entities/player_base.gd` `_apply_damage()`), in this order:

| Step | Rule | Proof / value |
|---|---|---|
| 1 | Ignored completely inside the invulnerability window | `invincibility_sec` 0.5, both ships (no scene override). The window starts after **every** hit taken, also one a shield or temporary health swallowed |
| 2 | One shield charge takes one whole hit, whatever its size (a level laser of 9999 too) | `Shield.consume_one()`; temporary charges first, then permanent |
| 3 | Temporary health drains; only the overflow goes on | `TempHealth.take_damage()`; a stack = half of base health, `MAX_STACKS` 5 |
| 4 | Hull | `HealthComponent.max_health` 50 in `player_fighter.tscn` and `player_ship.tscn` (class default 100) |

- Damage reduction (Armour Plating, Parry) is worked out before step 3, so it also saves temporary health (section 3, C1). It never saves a charge: a parry with a charge up still loses the charge.
- Permanent charges: `ShipProgressionState.permanent_shield_count`, `MAX_SHIELDS` 5; temporary: `max_temporary` 5. One permanent charge returns every `REGEN_INTERVAL_SEC` 5.0. Only **losing a charge** restarts the clock, a hull hit does not (C2).
- Sideways barrel-roll (Assault): the ship cannot be touched by shots, blasts and contact for the roll. `dash_state.gd` `enter()` turns `HurtBox.monitoring` off; `DashingTimer` 0.6 s in `player_fighter.tscn`; no cooldown there (`dash_cooldown_enabled = false`). Forward and backward dashes give nothing. Beams, laser columns, hull stress and exploding wrecks still hit during a roll: they emit damage directly. The Warp blink gives no protection.
- Overclock: each shot fired at or past full heat costs the ship a hit of 3 through the same chain (`weapon_state.gd` `_fire()`).
- Hull at 0: Assault game over screen; Open Space reloads the scene after 1.2 s (`player_ship.gd` `_on_health_changed()`).

**Enemies.** Plain enemy: every accepted hit goes to `Health` (`BaseEnemy._on_received_damage()`), no invulnerability, no charges. Dark smoke at or below 35 % when `max_health` >= 40, only for ships that move and are not built from parts (`SMOKE_HEALTH_RATIO`, `SMOKE_MIN_MAX_HEALTH`). A Support Ship repairs 6 % every 1.5 s, 150 in total (`repair_fraction`, `repair_period`, `repair_budget`); `can_be_repaired()` is false for Support Ship, Carrier, Space Fortress, Dreadnought.
Generic ships (`DamageReaction`: racers): charge first, then hull, no window.

**Damage types** (`HitBox.DamageType`): LASER (all bullets), ROCKET (player and enemy rockets), CONTACT (rams, blasts, rocks). What cares about the type:

| Target | Takes | Proof |
|---|---|---|
| Ram Corvette plate (3 x 50) | rockets of either side; the Sniper Shot | `ArmorPlate.breaks_on()`, `plate_health` 50, `Bullet.is_high_impact()` = `unlimited_pierce` |
| Big asteroid | rockets only; a bullet is **used up** on it without damage | `big_asteroid.tscn` `HurtBox` mask 32, `accepted_damage_types` [ROCKET]; no `deflects_hit` |
| Everything else | all types | empty `accepted_damage_types` (no enemy scene sets one) |

**Deflection.** A shot refused by armour is not used up: it flies on at full damage and spends no pierce (`ArmorQuery.deflects()`; `bullet.gd` `_on_hit_box_area_entered()`; same in both player rockets and `EnemyRocket`). So you shoot *through* a Ram, Carrier, Fortress or Dreadnought hull at the plates or parts. Ram: hull refuses everything while one plate lives, direct hits (nova, beam) included (`ram_corvette.gd` `is_armored()`). The other three hulls refuse for life. Homing rockets aim at the nearest live plate or open part (`homing_point()`).

**Enemy shields** (`enemy_shield.gd`). A cyan arc or bubble eats hits from its side; the shot **is** used up; the breaking hit is absorbed whole; every absorbed hit restarts the refill wait; after a break it is down for the reboot, then refills from zero. It absorbs nothing while its host is armoured or its part locked.

| Shield | Arc | Capacity | Wait / refill / reboot s | Source |
|---|---|---|---|---|
| Support Ship ward | 110 deg (Assault 90, escort 360) | 40 | 3.0 / 1.5 / 4.0 | `support_ship_config.tres` |
| Heavy Gunship cannon | 120 | 60 | 2.0 / 4.0 / 5.0 | `heavy_gunship_config.tres` |
| Shield Generator bubble | 360 | 50 | 3.0 / 2.0 / 5.0 | `shield_generator_config.tres` |
| Carrier engines, hangars | 360 | 90 | 3.0 / 2.0 / 5.0 | `carrier_config.tres` |
| Fortress sector | 360 | 120 | 3.0 / 2.0 / 5.0 | `space_fortress_config.tres` |
| Dreadnought core, engines | 360 | 120 | 3.0 / 4.0 / 6.0 | `dreadnought_config.tres` |

Goes straight past a shield (direct `received_damage.emit()`): Mining Laser, Plasma Nova, Boost Drive ram, Warp landing, Shield Overload, enemy beams and rings, hull stress, exploding wrecks and placed mines. Killing the generator or (Carrier) reaching `underway` ends its bubbles for good.

**Contact.** Touching an enemy costs its `collision_damage` once per touch (an overlap that stays does not repeat: `area_entered`). Your ship deals **nothing** back by touching; only Boost Drive (45 within 32 px) and the Warp landing (25 within 16 px) hurt an enemy, and an allied fighter's hull (25). Modes (`ContactProfile.mode`):

| Mode | Who | What |
|---|---|---|
| NONE | Support Ship, Salvage Drone, all fixed structures; Bonus Drone has no contact box | harmless |
| COLLISION (default) | Fighter, Gatling, Sniper, Bomber, Mine Layer, Missile Corvette, Hacker, Tender, twin drones, Heavy Gunship | always hurts |
| RAMMING | Razor Drone | hurts only in its dash |
| EXPLOSIVE | Swarm Drone | armed in its lunge: 30 contact, bursts (48 px, 15), dies; shot while armed also bursts |
| ARMOR | Ram (shove 260), Carrier (220), Fortress (260), Dreadnought (260) | hurts and shoves you; once its last plate is broken the Ram hurts only while charging (`ram_corvette_brain.gd` `on_exposed()`) |

On a level route every armable enemy is armed for the whole route (`BaseEnemy.suspend_ai()`). Contact values: section 1 of each ENEMY.md; tscn and tres agree (checked).

**Unclear:** whether a shove works on a boosting ship is by design ("a boosting ship rams through", `player_ship.gd` `apply_knockback()`); no document says it.

### 2.2 `projectiles`

Text today: roster 866-873 (collision), BULLET_POOL.md §7, assault.md 820-839.

**Who can hit whom** (layers from `collision_layers.gd` and the scenes; "parts" = `enemy_parts`):

| Attack (layer) | Player | Ally | Enemies, parts | Enemy rockets, bombs, mines | Asteroids | Wrecks |
|---|---|---|---|---|---|---|
| Player / ally bullet (64) | - | - | yes | yes | small yes; big: spent, no damage | yes |
| Player rocket (32): homing 100, warhead 50 | - | - | yes | yes | yes | yes |
| Mining Laser (ray) | - | - | **only some**, see C3 | no | no (known row) | stops, no damage |
| Plasma Nova 50 | - | - | all, anywhere | no | no | no |
| Enemy round (256, mask 1152) | yes | yes | no, passes | no | passes | stops, no damage |
| Enemy rocket impact (32) | sets it off only | sets it off only | **yes** | ordnance yes, rockets no | yes | yes |
| Blast of rocket, bomb, enemy mine, Swarm (256) | yes | yes | no | no | no | no |
| Placed mine, exploding wreck, hull stress (`Hazards.pulse_damage`) | yes | **no** | yes | no | no | no |
| Enemy beam, lance, ring (`EnergyHitScan`) | yes | yes | yes, except its owner set | no | yes | stops at cover |
| Rock, drifting wreck, debris contact (1024) | yes | yes | yes | no | no | no |
| Level laser column (mask 128) | kills (one charge saves) | kills | no | no | no | no |

- Enemy rockets are the friendly-fire weapon: bait them into ships, plates, rocks. A Heavy Gunship's and a Carrier's own rockets pass them (`rockets_pass_through()`, `HitBox.exempt_host`); any other ship can be hurt by its own.
- A ship's beams and rings spare its owner group; escorts of a boss are in it.

**What can be shot down**

| Thing | Shots | Result | Proof |
|---|---|---|---|
| Enemy round | cannot | - | no `HurtBox` |
| Enemy rocket, submunition | one bullet or rocket | pop, no blast; the shot is spent too | `EnemyRocket._on_hurt_box_area_entered()` |
| Cluster rocket before it splits | one | no submunitions | same |
| Gravity / pursuit bomb, mines | one (`Health` 1) | defused, no blast | `EnemyOrdnance._defuse()` |
| Chain mine | one | **detonates** and sets off neighbours | `shot_detonates` in `chain_mine.tscn` |
| Energy torpedo | 120 damage | defused | `energy_torpedo.tscn` `Health` |
| Your own hijacked homing rocket | one bullet, not a rocket | pop | `HurtBox` mask 64 |

The Mining Laser and Plasma Nova reach none of these: they pick targets from groups `enemies`, `asteroids`, `enemy_parts`.

**What outlives its owner**

| Stays | Goes with the owner |
|---|---|
| Bomber bombs and mines, Mine Layer mines, Missile Corvette rockets (scene pools), rocket battery / fan rockets and torpedoes (`persist_after_owner_death`) | every round: Pulse, Scatter, Gatling, Rail, Heavy Shell, Ring (`BulletPool._exit_tree()` -> `cancel_active()`) |
| blasts, gravity field of a bomb, reactor field, exhaust puffs already laid, wrecks | beams, rings, turret pools, Hacker darts (and rockets it hijacked fizzle) |
| submunitions | boss escorts (killed on the boss's death; Carrier, Fortress, Dreadnought `scuttle_all()`) |

**Where a shot ends.** Player bullets and warheads: at the edge of the screen. Homing: 6 s or 2400 px. Enemy rounds, rockets, bombs: own time and distance, and in Assault 64 px outside the corridor (`ProjectileLifetime`; rect x -164..1444, y -444..1164). A rocket that runs out fizzles without a blast. Pierce: extra targets each at 55 % of the previous damage (`PIERCE_DAMAGE_FACTOR`); Sniper Shot passes all enemies at full damage, stops at asteroids (no damage) and wrecks (full damage).

### 2.3 `attack_warnings`

Text today: global.md 709-728 is nearly the finished page; `state_light.gd` header says the same.

| State | Colour | Meaning | Who shows it (code) |
|---|---|---|---|
| OFF | dark | harmless, unpowered, destroyed | default |
| CHARGING | yellow | winding up; also a 0.15 s blink when it notices you | all gun, beam, dash and door wind-ups; `blink_once()` |
| ARMED | red | the threat is live; on a jammer: the field is on | 14 ship families, `jamming_structure.gd`, `laser_fence.gd` |
| COMMIT | white | the aim is frozen, move now | Razor dash, Swarm lunge, Ram (frozen wind-up and charge), Sniper lock, turret with a lance, Carrier and Dreadnought ram, `route_dash.gd` |
| VENTING | orange | overheated, or a reactor near death | Heavy Gunship vents; Fortress, Dreadnought and overloaded Carrier core |
| SHIELDED | cyan | it is feeding a shield | Shield Generator, `ShieldSector` generators |

- Exceptions (white without a frozen aim): explosive wreck fuse blinking white / yellow at 0.1 s; Hacker during its 1.6 s pulse. Both in the text today; confirmed (`wreck.gd` `_tick_fuse()`, `hacker_frigate_brain.gd` line for `Phase.PULSE`).
- A feint shows yellow only (`razor_drone_brain.gd` `_enter_feint_windup()`). Guns that re-aim never go white (no COMMIT in Fighter, Gatling, Corvette, Bomber, Mine Layer, Tender, Twin code).
- Other cues: a beam's thin yellow line (white once a lance commits), its real line; ring outline; ram lane; blink and blast circle of mines, bombs and warheads; dash / hangar doors. No light: Power Source, Bonus Drone, Support Ship. The hulls of Fortress and Dreadnought have none, but their parts' lights are the cue (`NO_LIGHT` in `test_state_light_sizes.gd`).
- Difficulty scales telegraphs 1.3 / 1.0 / 0.85 / 0.8, never below 0.25 s (`EnemyDifficulty.FACTORS`, `GLOBAL_FLOORS`). Beam and rocket scene warnings: BEAMS.md, ROCKETS.md.

### 2.4 `hazards`

Text today: roster 713-719 and 741-754 for the player's view; HAZARD.md per element for values.

| Hazard | Effect inside | Values (`H/<id>/<id>.tscn`) |
|---|---|---|
| Gravity well | pull; hull stress near the core | r 420, core 90, pull 520; 5 per 0.5 s within 150 |
| Energy anomaly | swirl while lit | r 300, 260; 1.0 warn / 2.5 on / 3.0 off |
| Gravity field (after a gravity bomb) | slow | r 150, 40 %, 3.5 s |
| Reactor field (after an exploding wreck) | hull stress | r 90, 4 per 0.5 s, 2.0 s |
| Engine wake | hull stress, not on its own ship | r 40, 5 per 0.5 s, 3.0 s |
| EMP zone | EMP pulse | r 260, 2.0 s; 1.0 / 0.25 / 4.75 |
| Jammer field | ability lock only | see 2.6 |

- Pulls add up, slows do not: the strongest counts, never above 50 % (`Hazards.accel_at()`, `MAX_PENALTY`). Pull is full in the core and fades to nothing at the rim.
- Both sides feel them. Enemies by `hazard_resistance`; the player fully. Open Space: thrust 380 loses to a well inside about 123 px (520 x 90 / 380), so boost out. Assault: the ship drifts, clamped to the arena. The slow scales thrust, top speed, dash and boost; it never touches turning or fire.
- An engine boost (Boost Drive) ignores the pull while it runs (`player_fighter.gd`, `player_ship.gd`).
- Guided ordnance of both sides and gravity bombs bend; bullets, rounds, mines and beams fly straight (`hazard_pull_scale()`).
- Hull stress and wreck blasts skip `EnemyShield`; a plated Ram shrugs them off. Range is to the ship's centre, but to the **hull's edge** for the four heavy ships, where the nearest open part pays once per blast (Gunship: the hull bar) (`HullReach`, `hazard_hurt_box()`).
- Avoidance: enemies steer round a hazard by their own nerve (`hazard_avoidance`, `hazard_margin`), keep the side they chose, never stall; every committed burst, dash or charge flies straight in (`EnemyMover.step()` skips `_avoid()` while boosting). So bait them. Ships on a level route avoid nothing.
- Asteroids hurt both sides (big 40, small 30). A big one breaks into 2-4 small ones, half speed, same way (`split_min`, `split_max`, `split_speed_factor`).
- Level laser columns hurt only the player side (`hit_mask_override` 128) and deal 9999; a charge saves you for 0.5 s (they hit again while you stay in).

**Undecided:** allied fighters are in no group `pulse_damage()` reads, so wells, wreck blasts and placed mines never hurt them. No text says whether that is meant.

### 2.5 `wrecks_and_cover`

Text today: `H/wreck/HAZARD.md`, roster 737-756, assault.md 1180-1208.

| Cover | Ships | Sight | Player bullet | Sniper Shot | Mining Laser | Enemy round | Enemy beam | Guided enemy rocket | Dumb rocket, submunition |
|---|---|---|---|---|---|---|---|---|---|
| Wreck, derelict | blocks | blocks | stops, damages | stops, damages | stops | stops | stops | steers round it (not on Easy; not within 90 px of you) | dies on it |
| Asteroid | blocks | blocks | small: damages; big: spent | stops, no damage | stops | **passes** | stops | steers round | dies on it |
| Ghost hull piece | passes | passes | passes | passes | passes | passes | passes | - | passes |
| Debris fragment | passes | passes | passes | passes | passes | passes | passes | - | passes |

Proof: `wreck.gd` (`blocks_line_of_sight()`, `stops_enemy_rounds()`, `stops_piercing()`), `line_of_sight.gd`, `enemy_bullet.gd` `_stops_rounds()`, `cover_detour.gd` `HUG_RANGE`, `goes_round_cover` values [false, true, true, true], `blocked_by_cover = true` on every beam scene.

- Chance to leave one is rolled on death, only by ships with a brain: values in roster 721-735, plus the missing rows of D8: Mine Layer 0.35 medium, Hacker and Disruptor 0.4 medium, Laser Tender 0.35 medium, Twin-Laser and drones 0. Explosive half of the time for Bomber and Missile Corvette.
- Life: 40 s Open Space, 45 s hull pieces; Assault drifts down at 60 px/s until it leaves. At most 4 (Assault) / 8 (Open Space); the oldest fades; one ship's hull pieces count as one (`CAP_*`).
- HP 200 wreck, 500 hull piece, 800 derelict, 20 explosive. Radii 13 / 25 / 40, 50-65, 28 / 45 / 55.
- A still wreck does not hurt: you stop against it. A drifting one costs 10 once, from 0.6 s after it appears, then holds instead of pushing. Debris costs 8, a broken Ram plate's fragment 12.
- Explosive wreck: goes off when shot dead or 1.0 s after a ship touches it (keeps burning if you leave); 25 within 110 px to **both** sides, then a reactor field.
- Hull pieces: Gunship 1 (50 %), Carrier 2 (75 %), Fortress 3 and Dreadnought 3 (always); faint until no ship is within 8 px.
- The four heavy hulls crush any wreck they touch, a derelict only while boosting or charging (`HullCrusher`, `is_ramming()`; Fortress never). Not on a route, not while dying.
- Enemies use cover: Sniper fires from behind it, Fighter waits (COVER), Gunship hides near death (Open Space). One ship per wreck (`try_claim()`).
- Who holds fire when cover is in the way: Sniper, Hacker, Laser Tender, all turret guns and beams per muzzle; rocket batteries and torpedo tubes fire anyway (`fires_past_cover()`). On a route cues fire regardless.

### 2.6 `jamming_and_emp`

Text today: global.md 1037-1065 (complete but written as API); `jamming_structure/ENEMY.md`.

| | Ability lock | Boost disruption | EMP on you |
|---|---|---|---|
| Stops | H modules and K rockets; press refused, nothing spent | weakens Shift boost, Boost Drive, dash, warp; below 15 % left they are refused | both, boost at 0 |
| Never touches | main weapon, movement, boost, dash, weapon switch, passive modules, cooldowns | cruise, thrust, turning, firing | same |
| From | jammer field, EMP, Hacker Disruptor (1.5 s), Hacker Frigate on Very Hard (1.0 s) | pulse mine: 60 % for 2.5 s, within 170 px | EMP mine 2.0 s within 190 px; EMP zone 2.0 s within 260 px |
| Lasts | while inside + stabilising 0.75 s (local, pulsed) or 1.25 s (sector); timed locks end at once | the longest time, strongest strength; never adds | longest wins |
| Shown | amber static on the ship, JAMMED chip, padlock on the sub-weapon icon | violet spark ring, violet boost bar (Open Space) | both |

Proof: `player_base.gd` (`abilities_locked()`, `MIN_BOOST_EFFICIENCY` 0.15, `apply_emp()`), `rocket_state.gd`, `pulse_mine.tscn`, `emp_mine.tscn`, `emp_zone.tscn`. At 60 %: boost 532, dash 248, warp 48 px.

- Jammers: local r 240 / 140 HP; sector r 640 / 260 HP (Open Space only); pulsed r 300 / 160 HP, 0.8 warn / 3.0 on / 2.5 off. Boost Drive is on H in Assault, so it is locked there and free in Open Space (Shift).
- Inside a lit field **every** guided rocket flies straight: yours (also not hijacked), theirs, pursuit bombs and torpedoes (`_jammed_here()`, `_in_lit_jammer()`). Corvette and rocket batteries switch to dumb rockets while you stand in one. A bullet does not care.
- Turret link: a lit jammer in a turret group makes its turrets reload in 75 % of the time; killing it stuns them 2.0 s (`link_cooldown_factor`, `link_shock_seconds`).
- **EMP on enemies** (`BaseEnemy.apply_emp()`, `answers_emp()`): the ship stops dead, fires nothing, decides nothing, shows static, and **can be shot**. Its Assault time does not run. A route ship stops on its route too: its running action is cancelled, the route clock is held and goes on when the EMP ends (`route_follower.gd`).

| Source | Seconds | Reaches |
|---|---|---|
| EMP Blast module | 5.0 | every enemy anywhere; Ram Corvette immune |
| EMP mine laid by an enemy | 2.0 | you and guided rockets only |
| EMP mine in a minefield, EMP zone | 2.0 | you, enemies (Ram too), guided rockets of both sides |

- Fortress and Dreadnought take 40 % of any time (`emp_factor`), nothing while dying. Jammers go dark, Shield Generator bubbles lapse, twin and fence beams go out, turrets stop.
- A guided rocket caught by an EMP flies straight for the rest of its life and still explodes.
- **Hijacking.** Hacker: 0.9 s yellow (any damage, an EMP or its time running out cancels it), then 1.6 s white pulse; a dart claims each homing rocket within 650 px in sight, at most 3. Your rocket turns amber, comes back at 380 px/s for 2.5 s, blasts you for 18 (never 100). It can be shot, out-turned, lured into an enemy (100), or ended by killing the Hacker. Missiles Barrage cannot be hijacked. Inside a lit jammer a rocket cannot be claimed.

**Undecided:** Ram is immune to the module but not to mines and zones (C6). The Power Source is frozen untouchable by the module (C5); the Bonus Drone only without a route, which the game never has.

### 2.7 `destructible_parts`

Text today: roster 741-754; global.md 329-350.

- Parts have own health; `hull_share` of a hit also goes to the ship (only the Gunship's vents: 1.0). A vent has no health of its own and cannot be destroyed (`max_health = 0`).
- A locked part pings white and takes nothing, whatever the weapon (hangar with shut doors, core before its phase). Its shot passes on.
- A destroyed part stays as a dark wreck on the hull, its guns stop for good, it blocks nothing. Sparks at 50 % (`damaged_ratio`).
- Death: Gunship = hull bar (700); Carrier core 600, Fortress core 1500, Dreadnought core 900.
- What reaches a part: bullets and rockets through the hull, Mining Laser, Plasma Nova (map-wide), rocks, enemy rockets; another ship's beam or ring on the three armoured ships (nearest crossed part); mines, wells, blasts (nearest open part, one per blast).

| Ship | Parts (HP) | Open from the start |
|---|---|---|
| Heavy Gunship | 2 batteries 160, cannon 200, missiles 140, 2 vents | all but the vents (open while venting) |
| Carrier | 2 engines 180, 2 guns 160, 2 hangars 220, core 600 | engines, guns; hangars only with doors open |
| Space Fortress | 5 batteries 260, hangar 300, 2 generators 360, core 1500 | batteries |
| Dreadnought | tube 200, rack 220, 2 broadsides 260, generator 160, 2 engines 240, core 900 | all |

(HP from `*_config.tres` or the scene where the config has no field; they belong in the ENEMY.md files, listed here to check them.)

### 2.8 `boss_phases`

- Phases go one way, in order, never back after a repair; one hit may pass two (`BossPhaseDriver.evaluate()`). Every phase changes at least two things (`validate()`).

| Ship | Ladder (setting) |
|---|---|
| Heavy Gunship | controlled -> overheat at 60 % hull -> emergency at 30 % (`overheat_ratio`, `emergency_ratio`) |
| Carrier | screen -> underway at 2 outer parts -> core_exposed at 3 -> overload at core 40 % |
| Space Fortress | batteries -> shields_exposed at 2 batteries -> core_exposed at both generators -> critical at core 40 % |
| Dreadnought | hunting -> critical at core 35 %; beside it twin_engines -> listing (1 engine) -> crippled (2) |

- **Reinforcements.** Doors open with a yellow light (0.8-1.0 s) before a launch; a wrecked bay never launches again, a launch still behind its doors is lost. No room under the cap = that launch is skipped (Carrier hangars wait instead). Caps: Fortress and Dreadnought 6 / 4 Assault, Carrier 6 (3 per hangar).

| Ship | Launches |
|---|---|
| Fortress | hangar 3 drones every 12 s from shields_exposed (Assault 2 per 14 s); 2 defenders from a generator each time a part of its half dies; surge of 4 when critical |
| Dreadnought | 2 Gatling Interceptors out of each destroyed weapon, once |
| Carrier | each hangar 2 per 9 s; one extra launch when the gun on its side dies; Assault once per hangar |

  Escorts die with the boss and then pay nothing (scoring page owns the points).
- **Ram** (Dreadnought critical; Carrier overload, Open Space only): turns its nose on you, shows a lane as wide as the hull, follows you for 40 % of 1.2 s, then lights turn white and the line is frozen, charges at 560 px/s for up to 2.0 s, 35 damage, rests 2.0 s; next ram after 8.0 s. If it cannot line up in 6.5 s (Carrier 5.0) it gives up. EMP or death calls it off.
- **Wake.** A puff every 48 px behind each live engine, never hurting its own side: Dreadnought always, 1.3 x bigger and longer once listing, up to 40; Carrier only in overload, 24. A destroyed engine stops at once.

Text today: roster 44-47 and the boss ENEMY.md files; no shared text for the player.

### 2.9 `squads`

- **Roles** (same family, `SquadController`): the ship nearest to you leads, the next two flank, the rest wait behind; recomputed whenever one joins or dies. In a Fighter or Swarm Drone squad only leader and flanks attack; a waiting Gatling still fires on its own rhythm. Two Gatlings cross their streams.
- **Messages** exist only between members of one Open Space encounter (`SquadComms`; null in Assault, for scene-placed ships). Nobody hears its own.

| Message | Sent by | Lives s | Who reacts (code) |
|---|---|---|---|
| TARGET_MARKED | Sniper lock, Hacker telegraph | 3.0 | Fighter: takes a flank side (one ship per side, two at most) |
| BEGIN_ATTACK | Swarm, Fighter leaders; Bomber, Corvette, Ram, Razor | 1.5 | Fighter (to Bomber, Corvette); Sniper (to Swarm: settles where it is) |
| PLAYER_BOOSTING | the encounter: you above 115 % cruise while engaged | 1.5 | Swarm, Fighter, Bomber (drops mines), Mine Layer (new line), Corvette (early dumb salvo) |
| ALLY_DAMAGED | the encounter, at most every 0.5 s | 1.0 | Support Ship switches ward |
| RETREAT | Gunship emergency, Carrier panic | 3.0 | Support Ship |
| REPOSITION | Sniper, Hacker, Mine Layer breaking off | 3.0 | Fighter: keeps the mark alive |
| FORMATION_BROKEN | the encounter, once: Support Ship dead or half the fighters lost | 5.0 | survivors pull together 2.5 s; Carrier launches early; the director may call reinforcements |
| ALLY_DESTROYED | the encounter | 3.0 | **nobody** |

- The Razor Drone reads no message, only the channel's "boost just ended" state (waits for your rear). The Carrier's tempo depends on a living Support Ship (`support_alive`).
- A ship reacts to one kind at most every 3.0 s (Easy 4.5, Hard and Very Hard 2.4); Easy lets one ship per mark answer.

Text today: global.md 757-793 (API), ENEMY.md *Squad reactions*.

### 2.10 `enemy_behaviour`

- **Open Space:** idle round their post; notice you inside `perceive_radius` (0.35 s yellow blink; Gunship 0.6), fight, let go beyond the larger `lose_radius`. Encounter members also have a leash, a grace, a search at your last seen place, and return home; a hit wakes a searching or returning one (`AnchorIdle.lifecycle()`).
- **Assault:** no idle; a brain-driven ship fights at once and has a time limit, then flies off and counts as an escape. A started attack is finished first in the families that defer (Corvette, Tender, Twin, Mine Layer).

| Family | Notice / lose px | `engage_seconds` | `exit_speed` |
|---|---|---|---|
| Swarm / Razor | 380 / 620, 450 / 700 | 5.5 / 9.0 | 320 / 320 |
| Fighter / Gatling | 540 / 900, 560 / 900 | 6.0 / 7.0 | 520 / 520 |
| Sniper / Bomber / Ram | 700 / 1300, 650 / 1700, 600 / 1300 | 9.0 / 8.0 / 4.0 | 320 / 260 / 560 |
| Mine Layer / Corvette | 650 / 1500, 720 / 1500 | 9.0 / 7.0 | 300 / 280 |
| Support / Hacker | 600 / 1300, 760 / 1600 | 9.0 / 9.0 | 300 / 300 |
| Tender / Twin | 700 / 1600, 650 / 1500 | 10.0 / 8.0 | 380 / 420 |
| Heavy Gunship | 900 / 1500 | 9.0 | 300 |

  Sniper, Bomber, Mine Layer time and exit speed are class defaults (not written in the `.tres`).
- **Route ships** (all of level 1 except the Fortress and its drones): no time limit, no avoidance, no pull steering, no squad; they act on cues, always at Normal difficulty.
- A ship cannot stay outside the Assault arena: from 120 px out it is pushed back, at 450 px it can go no further (`assault_corridor_constraint.gd` 60 / 120 / 450 / 200).

## 3. Contradictions found (verified in code, not in `discrepancies.md`)

### The document is wrong

| # | Document | It says | Code |
|---|---|---|---|
| D1 | BULLET_POOL.md *Container Separation* | "When the ship dies, active bullets finish their trajectory" | `bullet_pool.gd` `_exit_tree()` -> `cancel_active()` frees them unless `persist_after_owner_death`; the same document says so under *Ship Dies While Bullets Are In Flight* |
| D2 | BULLET_POOL.md *Picking a round* | pools are sized for a "rail-fallback cadence"; "a Gatling on a rail (the station's reinforcements) keeps 36" | the rail fallbacks and the station are gone; no `rail_*` fire field left in `assault/` |
| D3 | BULLET_POOL.md *Initialization*, *Signal-Based Observation* | the connection is a lambda, "permanent" | `_on_bullet_expired.bind(bullet)`, disconnected on hand-over; `acquire()` warns only the first time (global.md 1096 is right) |
| D4 | global.md *Enemy shields* | "The player's ram contact hitbox is a `HitBox` too, so a shield in its arc absorbs a ram contact" | neither player scene has a contact `HitBox`; only `ally_fighter.tscn` does (64, 25). Boost Drive emits directly and bypasses the shield |
| D5 | global.md *DefenseProfile* | an `EnemyModule` has "nothing to resolve" a profile | `enemy_module.gd` `_ready()` applies a `DefenseProfile` child to the part (as *Destructible parts* says) |
| D6 | global.md *Hazards*, Hull crushing | "The hulls stay non-solid" | true for three; `heavy_gunship.tscn` root keeps layer 1 (mask 0), so it stops the player's body (`heavy_gunship/ENEMY.md` 23 is right) |
| D7 | global.md *Enemy AI*, Ally hooks | `can_be_repaired()` is false on the Carrier and the Space Fortress | also on `dreadnought.gd` and `support_ship.gd` |
| D8 | roster *Hazard profile and wrecks* | "Every mover-driven enemy" has a row | missing: Mine Layer 0.8 / 24 / 0.2 / 0.35 medium; Hacker Frigate and Disruptor 0.7 / 80 / 0.4 / 0.4 medium; Laser Tender 0.8 / 24 / 0.3 / 0.35 medium; Twin-Laser 0.6 / 16 / 0.1 / 0; Salvage Drone 1.0 / 60 / 0 / 0. The 13 present rows match |
| D9 | assault.md *Hazards*, wrecks from deaths; global.md 1021 | "the nine `*_config.tres`" carry the values | 19 of the 28 enemy configs set `hazard_avoidance` above 0 and 15 set `wreck_chance` above 0 |
| D10 | assault.md Hacker Frigate | `pulse_lock_seconds` is 0 for the Frigate | `hacker_frigate_config.gd` `DIFFICULTY_VALUES` gives 1.0 on Very Hard |
| D11 | assault.md `enemy_ordnance/`; roster *Enemy ordnance* | any player hit defuses it | not the energy torpedo (120) nor a chain mine (detonates); the first text corrects itself later in the same paragraph |
| D12 | global.md *Armour*, *DefenseProfile* | armoured for life: Carrier and Space Fortress | also `dreadnought.gd` |

### The CODE may be the wrong side (owner's decision)

| # | Where | What does not match |
|---|---|---|
| **C1** | `player_base.gd` `_apply_damage()` | its own comment, global.md *Shield* and SHIP_MODULES.md say damage reduction applies only when health takes the hit; `effective` is computed before `TempHealth.take_damage()`, so temporary health is spared too. `test_player_damage_chain.gd` names only health |
| **C2** | `shield_component.gd` `_restart_regen()` | header and global.md: a charge returns after 5 s **without damage**. Only losing a charge restarts the clock, so with no charge left, hull hits do not delay it |
| **C3** | `beam_behavior.gd` `tick()` | the Mining Laser cannot hurt an ordinary ship that it meets first. The ray stops at the first layer-1 body that does not answer `is_laser_blocking()` false, and that body is left out of the targets. Fighter, Gatling, Sniper, Bomber, Swarm, Razor, Corvette, Support, Hacker, Mine Layer, Tender, Twin, Salvage and Bonus Drone all keep the default layer 1 and lack the method. It burns fixed structures, the exposed Ram and the Gunship, and because it passes through these, also an ordinary ship **behind** one of them. It burns the open parts of the Carrier and the two bosses too, but their hulls have no solid body (`collision_layer = 0`) and do not count: an ordinary ship behind such a hull is the first body, stops the beam and is not hurt (what counts is the first **solid** body in the line; corrected after both plan reviews). Same cause as the known asteroid row, far larger effect; it also empties the Final Resort / damage pickup rows (the only weapon they help). No test fires it at a plain ship. **Confirmed in the engine afterwards** (2-research.md, section 3). **Decided by the owner:** described as it works now, no repair; a later epic reworks all weapons |
| **C4** | `parry_module.gd` | menu: "Negates all incoming damage"; a shield charge is still spent, because `consume_one()` comes first |
| **C5** | `emp_blast_module.gd` `_stun_enemy()` | an enemy that does not answer EMP (Power Source; **not** the Bonus Drone, which always flies a route in the game and so answers, `base_enemy.gd` `answers_emp()`, confirmed in the engine by the plan review) gets `PROCESS_MODE_DISABLED`, which takes it out of physics: 5 s in which it **cannot be hit** |
| **C6** | `emp_blast_module.gd` `_IMMUNE_CLASSES` | Ram Corvette immune to the module, but `EmpPulse` (EMP zone, placed mine) stuns it |
| C7 | `hazards.gd` `pulse_damage()` | groups `enemies`, `player` only: allied fighters take no hull stress, no wreck blast, no placed mine, though beams and rocks hurt them |
| C8 | `squad_comms.gd` `ALLY_DESTROYED` | posted, never read |
| C9 | comments | `shield_component.gd` `set_hacked()` "no caller yet" is true: the hacked state is dead code. `bullet_pool.gd` header sizes pools by a "740 x 740 arena edge" that no longer rules |

## 4. Duplicates

| Fact | Places | Keep |
|---|---|---|
| Rocket kinds, numbers, collision | assault.md 862, roster 851-885, BULLET_POOL.md 227-244 | roster table -> `ROCKETS.md`; collision text of roster 866-870 -> `projectiles` |
| Round family | assault.md 850-860, roster 808-837, BULLET_POOL.md 296-318 | roster table -> `ROUNDS.md` |
| `persist_after_owner_death` | BULLET_POOL.md §7, global.md 1093, assault.md 861, roster 843 | BULLET_POOL.md §7 |
| Armour lets shots through | global.md 230-260, 518; assault.md 820-826; `bullet.gd` header | global.md 230 for code, new page for the rule |
| State colours | global.md 709-728, `state_light.gd` header | global.md table -> `attack_warnings` |
| Wreck rules and values | `wreck/HAZARD.md`, assault.md 1180-1208, global.md 1019, roster 713-756 | rule: roster 741-756; values: HAZARD.md |
| Mines | MINES.md, `mine_layer/ENEMY.md`, assault.md 872-921, global.md 1008, roster 846 | MINES.md and ENEMY.md |
| Beams, who they hit | BEAMS.md, assault.md 923-950, global.md 348-350 | BEAMS.md values; hit matrix on `projectiles` |
| EMP hook | global.md 1039 (old) and 1041 (new) | 1041 |
| Hijacked rocket | global.md 1065, assault.md 863, 983, `hacker_frigate/ENEMY.md` | global.md 1065 for code; rule new |
| Boss ladders and parts | assault.md 1219-1276, global.md 355-388, four ENEMY.md | ENEMY.md |
| Idle and notice per family | assault.md 718-747, global.md 817-826, ENEMY.md | ENEMY.md |
| "Bomber / Corvette / Mine Layer / jammer never in ENEMIES_CLEARED" | assault.md 759, 765, 918, 982-983; BULLET_POOL.md 218, 241 | one line in assault.md *Levels & director* + lint L8 |
| Corridor rect | assault.md 676, 833, 691; global.md 930 | assault.md 676 |
| Pool "double expired" | BULLET_POOL.md three times | one |

## 5. History markers

| Passage | "Phase N" / "PhN" | task ids (t5 ...) | IDEAS § | plan paths | headings |
|---|---|---|---|---|---|
| global.md 142-1112 | 91 | 85 | 4 | 7 | 8 |
| assault.md 663-990 | 51 | 59 | 1 | 0 | 3 |
| assault.md 1135-1297 | 34 | 49 | 1 | 0 | 0 |
| BULLET_POOL.md | 7 | 2 | 0 | 0 | 3 |
| roster 711-757 / 808-888 | 10 | 0 | 0 | 0 | 4 |
| **Total** | **193** | **195** | 6 | 7 | **18** |

(Regular expression count; a few task ids may be false hits.)

- Headings: "(enemy rework phase 11, t1)", "(Phase 14 t11; the six solo families use it since t12, ...)", "(enemy rework phase 12 t10, shared since phase 18 t8)", "Mines and the Mine Layer (Phase 7)", "Enemy rockets (Ph5)". Renaming breaks anchors: collect links first.
- Text: "**The Ph7 effect is a stand-in**", "Phase 1's proof consumer", "formerly the Light Assault Ship", "t6 built the shell; t7 the movement ...", "it was cut out of `DreadnoughtBrain` with no behaviour change", "bit-identical to before", "(retired in Phase 15 t20b)" for `test_engagement_deadline.gd`, which no longer exists.
- Where history carries a **reason** (P-15: `BaseEnemy` does not adopt `DamageReaction`; the 18 px contact box; the station's two carried-over rules) keep the reason, drop the number.

## 6. Traps that are easy to lose

| Trap | Where today |
|---|---|
| Save `stack_hp`, never `max_temp / MAX_STACKS`: silently shrinks the player's pool | global.md *Health* |
| `amount_changed` fires on every call, also without a change | global.md *Health* |
| Spare a host on the `HitBox`, not in the projectile's handler: it would fly through and still hurt | global.md *Hurtbox / Hitbox* |
| Contact box: copy the node's `scale` too, same `SubResource`; `damage_type` must be CONTACT | same |
| Never shrink or remove a hurtbox to make armour; never narrow the mask | same, *DefenseProfile* |
| A target that deflects must answer `deflects_hit()` / `is_armored()`, or the hull eats the shots and the boss cannot be killed | *Armour* |
| Never ask an `ArmorPlate` `deflects_hit()` out of curiosity: the question damages it | `enemy_shield.gd`, *Enemy shields* |
| Plates and parts under `Plates` / `Modules`, never direct children of the root | *Armour*, *Destructible parts* |
| A shield cannot cover an `ArmorPlate` | *Enemy shields* |
| `set_vulnerable()` from a physics callback must be deferred; `ContactProfile.set_armed()` is safe | *Destructible parts*, *ContactProfile* |
| The ARMOR shove must not go through `apply_knockback_motion()` in Open Space (Assault clamp) | *ContactProfile* |
| Members hold the only strong reference to a `SquadController`; `WaveManager` keeps a `WeakRef` | *SquadController* |
| Pass `Side` / `Role` as `int` (static checker) | same |
| `RamCycle.Params` has no defaults; a ship with a `braking` limit must `halt()` or it coasts 3.9 km | *Capital-ship ram* |
| Wake points from methods, not lambdas; `reset()` while the engines are off | *Exhaust trail* |
| A brain with a beam must override `on_emp_started()`: the beam has no other clock | *Enemy AI* |
| `max_turn_rate` turns only the sprite; curve with `Steering.turn_toward()` from the **current** velocity | same |
| A pooled hazard registers in `launch()`, not `_enter_tree()`: phantom hazard | *Hazards* |
| Naming `HullReach` from energy weapons closes a script cycle that fails the import; use `ShapeGap` | *Hazards* table |
| `line_clear()` goes into `can_fire`, never into `tick()`: route cues would stop firing | assault.md *Turret* |
| `ProjectileLifetime` arms on `reset()` or the first tick, never in `_ready()` | *ProjectileLifetime* |
| A slower round needs its lifetime re-derived and a row in the sweep test | same, roster |
| `free_when_offscreen()` stays opt-in: allies pool the same bullet scene | assault.md *Projectiles*, `bullet.gd` |
| `cancel_active()` shrinks the pool for good | BULLET_POOL.md §6 |
| A persisting projectile must have its own lifetime; ordnance holds an ENEMIES_CLEARED section open | BULLET_POOL.md §7 |
| A rocket's `expired` comes two physics ticks after its end; count for it | BULLET_POOL.md §8, roster 874 |
| Pool = direct child of the enemy root, never of a controller | BULLET_POOL.md *Picking a round* |
| Boss frees itself, not the death sequence; the explosion hangs on the host | assault.md 1265-1268 |
| A boss that lingers must silence its weapons itself | BULLET_POOL.md §6 |
| Never write to what `load()` returns; use `privatise_config()` in tests of variant scenes | assault.md 1245, `base_enemy.gd` |
| New enemy with a layer-1 body: without `is_laser_blocking()` false the Mining Laser stops at it and does not hurt it (C3) | nowhere |
| Switching `monitorable` on an area that already overlaps reports nothing: switch the shape too | `wreck.gd` `_arm_contact()`; global.md 1065 in passing |
| Test: a wreck kept inside a heavy hull is crushed; free the crusher | global.md 1019 |
| Test: hazards with `add_child_autofree`, the registry is static | global.md 1069 |
| Test: launch a ring of rockets at once in cover rows (a lone launch costs 0.12 s) | roster 885 |

## 7. Not covered

- C3 was confirmed in the engine after this audit, and the Bonus Drone half of C5 was disproved there; the Power Source half and the roll's behaviour are read from code only.
- Existing `ENEMY.md`, `HAZARD.md`, MINES.md and BEAMS.md were **not** compared line by line with the paragraphs marked "drop after a diff". Do that before deleting.
- `AnchorIdle` leash numbers, `IdleProfile` numbers and the Fighter's reaction precedence were read in the documents and only spot-checked.
- Race combat (`race_level_config.gd`, `wall_impact.gd`, racers' lunges, race lasers) belongs to the other agent.
- Ship modules' own rules beyond their hits (Final Resort, Shield Overload) were not audited.
