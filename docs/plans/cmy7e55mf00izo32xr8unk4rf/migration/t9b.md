Task t9b: `wrecks_and_cover` written; the wreck text of `assault.md`, the sight, cover and hull-crushing text of `global_enemy_ai.md` and `global_hazards.md`, the roster's two wreck passages and the heavy-ships bullet of `PROJECT.md` reduced after comparing them with `wreck/HAZARD.md` and the four `ENEMY.md` files.

| Page | Line | Begins with | Fate | Home |
|---|---|---|---|---|
| assault | 1180 | **Wrecks, structures and debris (Phase 6 | merged | wreck/HAZARD.md → Scenes; wrecks_and_cover.md → What leaves a wreck |
| assault | 1180 | `Wreck` (`wreck.gd`, a `CharacterBody2D` | merged | wreck/HAZARD.md → Scenes; wrecks_and_cover.md → What leaves a wreck |
| assault | 1182 | A wreck is two-sided cover: it blocks bo | merged | wrecks_and_cover.md → What each kind of cover blocks; wrecks_and_cover.md → Wrecks |
| assault | 1184 | `enemy_bullet.tscn` masks 1152), the Sni | merged | wreck/HAZARD.md → **Shots from both sides; wreck/HAZARD.md → **Contact: only a moving |
| assault | 1184 | Its `ContactHitBox` (1024, damage 10) sh | merged | wreck/HAZARD.md → **Shots from both sides; wreck/HAZARD.md → **Contact: only a moving |
| assault | 1186 | Assault drift is 60 px/s down until `Pro | merged | wreck/HAZARD.md → Lifetime (one owner) |
| assault | 1187 | `DebrisFragment` (`debris_fragment.gd`,  | merged | wrecks_and_cover.md → Scrap |
| assault | 1188 | `WreckScenes.scene_for(size, explosive)` | merged | wreck/HAZARD.md → Scenes; assault.md → Hazards |
| assault | 1190 | **Capital wreck pieces (Phase 19 t10).** | merged | wreck/HAZARD.md → Capital ship pieces; wrecks_and_cover.md → Hull pieces of the heavy ships |
| assault | 1191 | `Wreck.solid_once_clear` makes each a fa | merged | wreck/HAZARD.md → Capital ship pieces; wrecks_and_cover.md → Hull pieces of the heavy ships |
| assault | 1194 | **The four heavy hulls crush wrecks (Pha | merged | wrecks_and_cover.md → The heavy ships crush wrecks; global_hazards.md → Hull crushing |
| assault | 1197 | The four capital ships leave them on dea | merged | wreck/HAZARD.md → **Who leaves them; wrecks_and_cover.md → Hull pieces of the heavy ships |
| assault | 1197 | `ShipConfig.capital_wreck` with `wreck_c | merged | wreck/HAZARD.md → **Who leaves them; wrecks_and_cover.md → Hull pieces of the heavy ships |
| assault | 1198 | `_maybe_leave_wreck()` spawns the pieces | merged | wreck/HAZARD.md → **Who leaves them; wrecks_and_cover.md → Hull pieces of the heavy ships |
| assault | 1200 | **Wrecks from deaths (Phase 6 t11).** `S | merged | wreck/HAZARD.md → Wrecks left by a death; assault.md → Hazards |
| assault | 1202 | On death `BaseEnemy._maybe_leave_wreck() | merged | wreck/HAZARD.md → Wrecks left by a death; assault.md → Hazards |
| assault | 1204 | The wreck inherits 25 % of the ship's ve | merged | wreck/HAZARD.md → Wrecks left by a death; assault.md → Hazards |
| assault | 1205 | Assault 4, Open Space 8, enforced in `Wr | merged | wreck/HAZARD.md → Wrecks left by a death; assault.md → Hazards |
| assault | 1206 | Wrecks never enter the enemy container,  | merged | wreck/HAZARD.md → Wrecks left by a death; assault.md → Hazards |
| assault | 1208 | **Explosive wrecks (Phase 6 t12).** `Shi | merged | wreck/HAZARD.md → The explosive wreck; wrecks_and_cover.md → Explosive wrecks |
| assault | 1208 | `WreckScenes.scene_for(size, true)` then | merged | wreck/HAZARD.md → The explosive wreck; wrecks_and_cover.md → Explosive wrecks |
| assault | 1208 | It goes off at HP 0 or 1.0 s after a shi | merged | wreck/HAZARD.md → The explosive wreck; wrecks_and_cover.md → Explosive wrecks |
| assault | 1208 | `Hazards.pulse_damage(110, 25)` by centr | merged | wreck/HAZARD.md → The explosive wreck; wrecks_and_cover.md → Explosive wrecks |
| global | 946 | Ph19 §2.5). | history | a plan and section number |
| global | 951 | The point is beside it (radius + 24 + `b | merged | wrecks_and_cover.md → Guided rockets go round cover |
| global | 954 | `EnemyRocket._steer()`, `RocketBatteryMo | history | a phase and task number; the rule that each is off on Easy stays in global_enemy_ai.md → Going round cover |
| global | 958 | `EnemyBrain.can_see_player()` (Phase 6)  | history | phase and task numbers; the text itself stays in global_enemy_ai.md → Going round cover |
| global | 958 | **turret guns ask `TurretMount.line_clea | history | phase and task numbers; the text itself stays in global_enemy_ai.md → Going round cover |
| global | 1019 | **Hull crushing (Phase 19 t12).** `HullC | merged | global_hazards.md → Hull crushing; wrecks_and_cover.md → The heavy ships crush wrecks |
| global | 1019 | Each physics tick with `Hazards.count()  | merged | global_hazards.md → Hull crushing; wrecks_and_cover.md → The heavy ships crush wrecks |
| global | 1019 | Nothing while the host is dying (`Health | merged | global_hazards.md → Hull crushing; wrecks_and_cover.md → The heavy ships crush wrecks |
| global | 1019 | The hulls stay non-solid and take no dam | wrong | wrecks_and_cover.md → The heavy ships crush wrecks |
| PROJECT | 253 | - **The heavy ships and the battlefield  | merged | global_enemy_ai.md → Enemy AI |
| PROJECT | 254 | (1) **A gun asks for its own line:** `Tu | merged | global_enemy_ai.md → Going round cover |
| PROJECT | 256 | (2) **Mass is `hazard_resistance`, steer | merged | global_enemy_ai.md → Enemy AI |
| PROJECT | 258 | (3) **A capital wreck is pieces:** `Ship | merged | wrecks_and_cover.md → Hull pieces of the heavy ships |
| PROJECT | 260 | (4) **A guided rocket goes round one blo | merged | wrecks_and_cover.md → Guided rockets go round cover |
| PROJECT | 261 | (5) **A route ship feels no pull, sight  | merged | hazards.md → Who feels a hazard; wrecks_and_cover.md → Guns that hold fire |
| PROJECT | 262 | None of it is a boss phase. | history | a note against a mix-up with the boss phases; the boss phases have their own page |
| roster | 737 | Hazards as tools: the Sniper fires from  | merged | wrecks_and_cover.md → Who uses cover |
| roster | 738 | Breaking a Ram plate throws a 12-damage  | merged | wrecks_and_cover.md → Scrap |
| roster | 739 | See each `ENEMY.md` and `assault/scenes/ | duplicate | enemy-roster.md → The four heavy ships |
| roster | 741 | **The four heavy ships on the battlefiel | merged | enemy-roster.md → The four heavy ships |
| roster | 743 | - A mine, well, exploding wreck or EMP c | merged | hazards.md → Big ships |
| roster | 743 | On the three armoured ships the nearest  | merged | hazards.md → Big ships |
| roster | 745 | - Each gun holds fire when a wreck or as | merged | wrecks_and_cover.md → Guns that hold fire |
| roster | 745 | Guided missiles bend round cover unless  | merged | wrecks_and_cover.md → Guns that hold fire |
| roster | 747 | - Each breaks any wreck a ship left that | merged | wrecks_and_cover.md → The heavy ships crush wrecks |
| roster | 749 | - A dead one can leave large hull pieces | merged | wrecks_and_cover.md → Hull pieces of the heavy ships |
| roster | 751 | - One trick each, in Open Space: the Gun | merged | heavy_gunship/ENEMY.md → The boost behind a wreck; carrier/ENEMY.md → The screen; space_fortress/ENEMY.md → Brain; dreadnought/ENEMY.md → Herding |
| roster | 754 | - A level's route ships (the Gunships an | merged | hazards.md → Who feels a hazard |
| global | 1372 | `wreck_chance` / `wreck_size`, `explosive_wr | merged | global.md → `ShipConfig` and per |

## Dropped

- Phase numbers and task keys in the moved text (`Phase 6 t10`, `Phase 19 t12`, plan section numbers, `t11`, `t12`).
- "The nine `*_config.tres` carry the plan values": the roster's table is the one home of the chances, and many more configs carry them.
- The sentence that a route ship feels no "sight" rule: it only meant that cues fire past cover, which the new page says.

## Corrected

- `global_hazards.md` said all four heavy hulls are non-solid. The Heavy Gunship's root keeps collision layer 1 and stops the player's body; the other three have layer 0. The new page and the code text say so.
- The roster said wrecks come from "the nine configs"; the table now stands as the only home, and its text no longer counts configs (done by the hazards task).

## Not confirmed

- Nothing was run. Each rule was read in `wreck.gd`, `bullet.gd`, `enemy_bullet.gd`, `enemy_rocket.gd`, `cover_detour.gd`, `line_of_sight.gd`, `base_enemy.gd`, the `.tscn` collision layers and the brains that claim or check cover.
- "Bombs and torpedoes are not stopped by cover" comes from their collision mask (only the player's layer) and from the old text; no test fires one at a wreck.
- Whether allied fighters should take a wreck's blast stays open: one row under *Undecided* in `discrepancies.md`, and an *Undecided* line on the page.
