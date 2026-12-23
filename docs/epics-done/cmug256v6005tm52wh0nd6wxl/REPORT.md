# Enemy rework, phase 16: behaviour-driven difficulty tiers — completion report

Epic `cmug256v6005tm52wh0nd6wxl`. Built 2026-12-23 on `agent/auto-dev`. **Nothing in this phase was play-tested.** Every number is
judgement. The game now has Easy, Normal, Hard and Very Hard; Normal behaves as before.

## What was built

| Task | What shipped | Main files | Commit |
|---|---|---|---|
| t1 | The stored difficulty and the suite guard | `settings_state.gd`, `global/enemy_ai/enemy_difficulty.gd`, `.gutconfig.json`, `tests/hooks/pre_run_difficulty.gd` | `5cb5383` |
| t2 | A "Difficulty" row in ESC → Settings | `global/ui/pause_menu/settings_panel.tscn` / `.gd` | `ed878e7`, `56a99db` |
| t3 | The application seam, map merge and applier; identity and forbidden-field sweeps; the empty inequality registry | `base_enemy.gd`, `enemy_difficulty.gd`, `tests/fixtures/difficulty/`, `tests/helpers/difficulty_inequalities.gd` | `d67d5bd` |
| t4 | Swarm, Razor, Fighter, Gatling maps; promoted brain consts; pools that grow | the four `*_config.gd`, `fighter.gd`, `gatling_interceptor.gd` | `7ed8027` |
| t5 | Sniper (decoy, sooner relocation), Ram Corvette, Bomber | their configs, `bomber.gd` | `7cac48c` |
| t6 | Missile Corvette, Support Ship, Mine Layer, Hacker, Laser Tender, Twin-Laser Drone | their configs, `missile_corvette.gd` | `6d9882e` |
| t9 | Open Space director budget and pacing; squad-channel values | `encounter_director.gd`, `encounter.gd`, `squad_comms.gd` | `8ff815c` |
| t7 | Enemy rockets and turret guns | `enemy_rocket.gd`, the mount scripts, `turret_mount_builder.gd`, `rocket_battery_mount.gd` | `e789672` |
| t10a | Layout `difficulty_mask`, seeds that never move, the mission's level | `assault/layout/`, `wave_manager.gd`, `turret_group.gd`, `level_1_director.gd` | `a9e7232` |
| t8 | Heavy Gunship, Carrier, Space Fortress, Dreadnought, defense turret | their configs, `heavy_gunship.gd` | `bbf457f` |
| t10b | Layout lint at all four difficulties, rule L14 | `layout_lint.gd` | `7b867f6` |
| t11 | Difficulty preview in the Assault Timeline editor | `layout_timeline_model.gd`, `addons/assault_layout/timeline_dock.gd` | `a4e88cf` |
| t12 | Level 1's variants | `level_1_layout.tscn` | `ad89196`, `a702a42` |
| t13 | The roster gate and pool registry; this dossier | `tests/integration/test_difficulty_roster.gd`, `tests/helpers/difficulty_pool_rules.gd` | this run's commit |

**How it works.** `EnemyDifficulty` holds the level and the factor tables. A config or weapon script tags its tunable fields
(`DIFFICULTY_LEVERS` / `_VALUES` / `_FLOORS` / `_CEILINGS`). `BaseEnemy` applies them once, at its first `_enter_tree()`, to the
private config copy. A route ship is always Normal; Assault difficulty is layout content, and a mission keeps the level it started
with. Current description: `docs/architecture/modules/global.md` → *Enemy difficulty*.

## How it was verified

- `bash /agent/verify.sh` (import, boot, GUT) passed at the close with 4245 of 4245 tests.
- New test files: `test_difficulty_suite_guard`, `test_enemy_difficulty` (unit), `test_difficulty_seam`, `test_difficulty_identity`,
  `test_difficulty_small_craft`, `test_difficulty_specialists_a`, `test_difficulty_specialists_b`, `test_difficulty_weapons`,
  `test_difficulty_heavies`, `test_difficulty_director`, `test_difficulty_layouts`, `test_difficulty_roster`; rows added to the
  pause-menu, squad-comms, layout compiler / lint / timeline and determinism tests.
- **HP identical across difficulties** is `test_difficulty_identity.gd`: every enemy scene at four levels, plus a forbidden-field
  sweep over every production map.
- `test_difficulty_roster.gd` (t13, 17 rows, each check with a synthetic failing case): completeness of maps, category reach,
  direction and order of levers, telegraph floors, the mine warning rule on dropped mines, pools, and all registry rules.
- Gate time: GUT 203.08 s before t13, 203.65 s after; against the Phase 15 close (198.0 s) the whole phase adds **+5.65 s** of the
  14.2 s allowed (4034 → 4245 tests). Gate output 477 KB of 1 MiB. The roster file runs in about 1.1 s with warm caches, over its own
  0.5 s allotment; most of it is loading the enemy scenes and the inequality sweep.
- **What the gate cannot cover:** whether a difficulty feels different or fair; the editor dock and level 1's variants as seen on
  screen; fairness rules that no test states.

## Decisions and course changes

- **Plan review: five rounds, 29 findings.** Rounds 1-4 ended `CHANGES_REQUESTED` and round 5 approved. What they changed:
  t10a's missing dependency on the seam; a registry of fairness inequalities after Hard / Very Hard was found to break earlier dodge
  rules that only read shipped values (rocket turn rate, Ram charge and dodge window, the Dreadnought's ram lane); a test fixture
  that could actually fail for the variant-config capture; the "busy-time" rule after the Fortress's critical ring was found to fire
  *less* often on harder levels; pool growth and pool formulas shared with the gate. No round was rejected.
- **t3** had its own plan and review (approved in round 2). It made `privatise_config()` public for tests that write fields on a
  variant scene.
- **Departure from the plan (t8):** the Heavy Gunship's rear rockets are never sharpened past Normal
  (`rocket_difficulty_cap()`), because Very Hard rockets and a shorter boost period turned its self-hit test red.
- **t6 registered two rules the plan did not list** (`mine_layer_lead_cycle`, `hacker_assault_one_pulse`): 18 rules in all.
- **t7 tagged `CarrierConfig.missile_cooldown`** early, because the Carrier writes it over its mount after the builder.
- **Edits to existing tests:** the Settings row count (2 → 3); the Heavy Gunship's chase moved into a helper; the registry's
  "starts empty" row became a completeness row (t4).
- **t12** was sent back once by review: the added Hard fighter had lost its template's curve handles; a row now checks all three
  added spawns against their templates.
- **t13:** the plan's gate as written, plus one stronger check (every enemy *scene's* config is mapped, so a scene using
  `ShipConfig` directly cannot slip past the script sweep). Mine Layer pools are exempt per pool, not per scene.

## Numbers

All from judgement, shaped by the research in `SOURCES.md`; Normal is the existing code's value.

| Category | Easy | Hard | Very Hard |
|---|---|---|---|
| decision | ×1.4 | ×0.8 | ×0.7 |
| telegraph | ×1.3 | ×0.85 | ×0.8 |
| cooldown | ×1.3 | ×0.8 | ×0.75 |
| coordination | ×1.5 | ×0.8 | ×0.8 |
| lead | ×0.6 | ×1.2 | ×1.2 |
| spread | ×1.3 | ×0.8 | ×0.8 |
| guidance (rocket turn rate) | ×0.75 | ×1.15 | ×1.2 |
| accuracy | ×0.5 | +0.15 | +0.15 |

Open Space, Easy / Normal / Hard / Very Hard: threat budget 20 / 30 / 38 / 45; reinforcement allowance 11 / 16 / 20 / 24; dynamic
interval ×1.3 / 1 / 0.85 / 0.75; first dynamic encounter 60 / 45 / 40 / 35 s; squad reaction cooldown 4.5 / 3 / 2.4 / 2.4 s; flank
slots 1 / 2 / 2 / 2. Floors: telegraph 0.25 s, decision 0.1 s, plus per-field floors (sniper aim 1.0, Ram wind-up 0.625, Ram line-up
0.42, Dreadnought ram wind-up 1.0, Fortress critical ring 3.2); ceilings (rocket turn 1.76, rocket lead 1.0, Bomber lead factor 1.0).
Per-enemy tables are in each `ENEMY.md`.

## Known gaps

- **Nothing was play-tested.** Small changes on Easy and Hard may go unnoticed.
- **Bosses do not really get "one more gun".** Their weapon arcs let only two attack one player, so only Easy's limit of 1 changes
  play. Hard and Very Hard bosses are harder through cooldowns alone. Real effect needs wider arcs (a scene change).
- **Heavy Gunships can be hit by their own rockets, Normal included.** Over 24 seeds of the 60 s chase: Easy 0, Normal 10, Hard 3,
  Very Hard 8. The test checks one seed. A fix needs a launcher guard, which the plans ruled out: an owner decision.
- **Easy's budget of 20 means `convoy`, `strike_group` (and its Carrier reinforcement) and `carrier_escort` never spawn on Easy.**
- **Possible Normal-difficulty bug, from reading the code, not reproduced:** a player boosting away cuts the Corvette's wait to 1 s,
  and a second Dumb salvo could find the 3-rocket pool short.
- **The Mine Layer's `lead_horizon` only changes anything on Easy** at current pass settings.
- **The Dreadnought's "own fire never hits it" row is Normal only.** Run it at Very Hard when the Dreadnought is placed.
- **Not tuned:** beams, energy rings, mines, bombs, laser walls, jammer fields, hazards (Phase 20).
- **Not forwarded:** a wave-spawned laser fence's posts and a twin pair's drones read the live setting, not the mission's.
- A difficulty change reaches only later spawns (in a mission, the next mission).
- **The roster gate's limits:** it sweeps `assault/scenes/enemies/` (an enemy elsewhere is not seen); a pool row is demanded only
  where a `cooldown` / `decision` field is tagged; code-built pools are checked for "never smaller", their formulas by the family
  tests; a fairness rule nobody wrote as a test cannot be found.
- `test_support_ship.gd` run on its own prints leak warnings, as it did before this phase; the import step prints
  `ObjectDB instances leaked at exit`.
- Nobody has seen the editor dock, its dimming, or level 1's variants on screen.

## Links

- Epic plan directory: `docs/plans/cmug256v6005tm52wh0nd6wxl/` (`1-context.md`, `2-research.md`, `3-plan.md`, `4-review.md`,
  `tasks.json`); t3's task plan: `docs/plans/cmxzvsae600vppk2xiug053oh/`.
- Phase hand-over: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` → *Phase 16* and *Phase 16 - as built*.
- Key commits: `d67d5bd` (seam), `e789672` (weapons), `a9e7232` (layout masks), `8ff815c` (director), `a702a42` (level 1).
