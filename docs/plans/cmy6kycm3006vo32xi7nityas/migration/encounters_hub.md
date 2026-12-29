# Migration record: encounters, squad messages and the hub (t10)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task. Phase numbers and task keys inside a
passage are history: the finished epics' dossiers in `docs/epics-done/` have them.

Names the `names` command still prints: `Steering.regroup()` and `Carrier.dock_claim()` (global_enemy_ai.md writes both with their
arguments), `SquadComms.react_cooldown`
(written as `react_cooldown` under the channel) and the dossier path `docs/epics-done/cmug256ua004pm52wdvir9jd0/` (history).

## Hub placement and encounters

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 130 | **Hub placement (Phase 10 t10):** | merged | modules/open_space.md → Heavy ships in the hub |
| 266 | **Open Space enemies belong to encounters | already there | modules/open_space.md → Encounters (Phase 13 t5) |
| 266 | because `BulletPool` resolves its container as the ship's grandparent | wrong | `global/components/bullet_pool.gd` `resolved_container()`: the grandparent is only the last fallback, after the `container` export and group `projectile_container`. Ships still stay flat in `EnemyContainer`. The old reason in PROJECT.md has a row in `docs/discrepancies.md` |
| 266 | spawns the hub's 16 ambient encounters | already there | modules/open_space.md → Encounters (Phase 13 t5) |
| 266 | paced DYNAMIC encounters (thirteen: | already there | modules/open_space.md → Dynamic encounters; modules/open_space.md → The escort bait |
| 266 | and one EVENT, the Salvage Drone | already there | modules/open_space.md → The Salvage event; salvage_drone/ENEMY.md → Salvage Drone |
| 266 | `SpawnPlacement` places by `RelativeTo` | merged | modules/open_space.md → Semantic spawn placement |
| 266 | The lifecycle lives in `AnchorIdle` | already there | global_enemy_ai.md → AnchorIdle; modules/open_space.md → Tethers |
| 266 | The leash is per `Encounter` instance | merged | modules/open_space.md → Dynamic encounters; modules/open_space.md → Group rules |
| 266 | **`EncounterDirector._tick_cleanup()` is the only | merged | modules/open_space.md → Cleanup and respawn |
| 266 | The director and encounters never write | merged | modules/open_space.md → Encounters (Phase 13 t5) |
| 266 | `Steering.regroup()` / `ring_slot()` | already there | global_enemy_ai.md → AnchorIdle |
| 266 | Not built, recorded: | moved | modules/open_space.md → Not built |
| 266 | Gates `tests/integration/test_encounter_director.gd` | merged | modules/open_space.md → Gates |
| 266 | **Nothing in it was play-tested.** | moved | modules/open_space.md → Encounters (Phase 13 t5) |
| 267-270 | **Difficulty (Phase 16 t9):** | already there | modules/open_space.md → Difficulty (Phase 16 t9) |

## Squad messages, reactions and idle motion

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 271 | **Open Space encounters share a message channel | already there | global_enemy_ai.md → SquadComms |
| 271 | Encounter-side sensors (t3: | already there | global_enemy_ai.md → SquadComms |
| 271 | **the Fighter reacts since t4** | already there | fighter/ENEMY.md → Squad reactions |
| 271 | the Swarm Drone (leads a boosting player | already there | swarm_drone/ENEMY.md → Squad reactions; razor_drone/ENEMY.md → Squad reactions; sniper/ENEMY.md → Squad reactions |
| 271 | and the Bomber (a MINE re-choice | already there | bomber/ENEMY.md → Squad reactions; mine_layer/ENEMY.md → Squad reactions; missile_corvette/ENEMY.md → Squad reactions |
| 271 | **The collapse (t7):** | already there | global_enemy_ai.md → AnchorIdle |
| 271 | The Support Ship (t8: a damaged or retreating | already there | support_ship/ENEMY.md → Squad reactions; carrier/ENEMY.md → Squad reactions |
| 271 | no other brain reacts (Gatling | already there | modules/open_space.md → Squad channel |
| 271 | **The reinforcement (t10):** | already there | modules/open_space.md → The strike group's carrier reinforcement |
| 271 | Gates `tests/unit/test_squad_comms.gd` | already there | global_enemy_ai.md → SquadComms |
| 271 | **Idle motion (t11):** | merged | global_enemy_ai.md → IdleProfile |
| 271 | **since t12 the Bomber, Missile Corvette | already there | global_enemy_ai.md → IdleProfile |
| 271 | **since t13** Fighter / Gatling pairs | merged | global_enemy_ai.md → IdleProfile |
| 271 | **Idle cost (t14):** | already there | global_enemy_ai.md → The idle cost tier; modules/open_space.md → Tethers |
| 271 | **The §42 acceptance replay (t15):** | merged | modules/open_space.md → The §42 acceptance replay |
| 271 | **Phase 14 is closed; its dossier | history | `docs/epics-done/cmug256ua004pm52wdvir9jd0/` |
| 271 | Nothing in it was play-tested.** | moved | modules/open_space.md → Encounters (Phase 13 t5) |

## The hub clearance check

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 443-448 | `tests/integration/test_sector_hub_patrol.gd` is a | merged | modules/open_space.md → Adding something to the hub; tests/README.md → The hub clearance check |
| 449-451 | Phase 3 shooters joined it: | merged | modules/open_space.md → Patrols |
| 452-453 | Phase 7 added the Mine Layer | already there | modules/open_space.md → Patrols |
| 454-457 | Phase 8 (t18) added the Laser Tender | merged | modules/open_space.md → Defended derelict site; modules/open_space.md → Adding something to the hub |
| 458-460 | Phase 9 (t13) added the Hacker Frigate | merged | modules/open_space.md → Electronic warfare in the hub; modules/open_space.md → Adding something to the hub |
| 461-462 | Phase 19 (t16) added `HeavyGround` | merged | modules/open_space.md → Heavy ground; modules/open_space.md → Adding something to the hub |
