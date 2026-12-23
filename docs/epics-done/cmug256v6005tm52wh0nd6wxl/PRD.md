# Enemy rework, phase 16: behaviour-driven difficulty tiers — PRD

Epic `cmug256v6005tm52wh0nd6wxl`, phase 16 of the 20-phase enemy rework.

## The ask

The epic's own description:

> This phase adds Easy, Normal, Hard and Very Hard tiers that change how enemies behave, not their HP. It builds on the accuracy hook phase 1 left in TargetInfo and on the per-enemy telegraph, cooldown and decision timings earlier phases exposed through their profile groups. Easy slows decisions, lengthens telegraphs and reduces coordinated attacks. Normal is the intended behaviour. Hard sharpens prediction, tightens squad coordination and shortens cooldowns. Very Hard unlocks extra behaviour branches, such as the sniper's decoy telegraph that phase 4 put behind a flag, a sniper that relocates sooner with more varied angles, and more feints. The tier is applied through the profile groups, so an enemy config stays readable at a glance and the per-instance config copy stays intact. It also feeds the EncounterDirector's difficulty budget. The phase provides a player-facing way to choose the tier if none exists. Deterministic tests pin that each tier changes behaviour parameters and that HP is identical across tiers.

Scope as given:

> ENEMIES_OPEN_SPACE_REWORK_IDEAS.md: §29 difficulty scaling in full (Easy, Normal, Hard, Very Hard; no HP inflation; the example of a Hard sniper); §30 profile groups used as the tier's application surface; the §5.6 decoy telegraph and other higher-difficulty-only branches wired to the tier; the §27 TargetInfo accuracy knob driven by the tier; §32 difficulty budget connected to the tier; §40 tests for tier behaviour.

The original idea (verbatim):

> Analyze the files with ideas, add improvements to it if you have any great ideas, research and create a plan to implement ALL those ideas. Be sure, to add in the review all changes you proposed at the top of the document, if you have any.  ENEMIES_OPEN_SPACE_REWORK_IDEAS.md - file with all ideas proposed.   ENEMIES.md - current implementation.

The attached documents are `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` and `ENEMIES.md`.

**The owner's notes under plan review.** The owner returned revisions 2, 3 and 4 of the plan with `CHANGES_REQUESTED`, each time
without further notes (plan §10-§12); the changes made were the reviewer's findings.

### The tasks, verbatim

### t1 — The game remembers a chosen difficulty (Easy / Normal / Hard / Very Hard), and the test suite always runs at Normal

Add the difficulty value. `SettingsState` (global/autoloads/settings_state.gd) gains key `difficulty` in section `gameplay` (get_difficulty / set_difficulty / difficulty_changed(value: StringName)). Create `global/enemy_ai/enemy_difficulty.gd` (`@tool`, static only): `Level` enum, NAMES, MASK_ALL, `current()` (Engine-meta override, else SettingsState found through the tree root, else NORMAL), `set_override` / `clear_override` / `override_level` stored in `Engine` metadata (never a static var), `level_of`, `bit`, and the `FACTORS` table. Add `res://.gutconfig.json` + `tests/hooks/pre_run_difficulty.gd` so every GUT run is pinned to Normal; verify with `-gpo` that only `pre_run_script` changes, else use the documented command-line fallback and log it in DECISIONS.

### t2 — The player can pick the difficulty from the pause menu's Settings panel

Add a third Settings row "Difficulty" (global/ui/pause_menu/settings_panel.tscn / settings_panel.gd) cycling Easy → Normal → Hard → Very Hard through SettingsState, with the hint line. The panel re-reads the store on open() / cycle() like the other two rows (no signal connection). The one permitted edit to an existing test: the row-count assertion in tests/integration/test_pause_menu_settings.gd:172 becomes 3 (log it in DECISIONS).

### t3 — Enemies spawned at a non-Normal difficulty take tuned behaviour numbers on their own config copy, while hit points and damage stay identical

Cross-cutting: the seam every enemy passes through. In assault/scenes/enemies/base_enemy.gd add difficulty_override, the shipped-config capture (whenever config still has a resource_path, covering the four scenes that reassign config in their .tscn), level resolution (follower child answering finish_route → NORMAL first, then difficulty_override, then EnemyDifficulty.current()), the one-time apply at the first _enter_tree(), difficulty_level(), and the _on_difficulty_applied(level) virtual for pool resizes. In enemy_difficulty.gd add merged_maps() (suffixed consts DIFFICULTY_LEVERS[_X] etc. merged base → leaf, later wins, cached; never a map on ShipConfig), apply() with the six applier rules and apply_to_object(). Build the two-level fixture under tests/fixtures/difficulty/, the identity sweep over every enemy scene × 4 levels and the forbidden-field sweep (String.match whole-name globs). No family maps yet (t4-t8). Needs its own plan and review. Also create tests/helpers/difficulty_inequalities.gd (no class_name; static rules() returning an empty Array[Dictionary] of {name, scene, levels, check: static Callable, reason}, and static evaluate(rule, entity) -> String) that t4-t8 fill and t13 evaluates, and the variant-capture fixture difficulty_variant_fixture.tscn (its .tscn reassigns config to difficulty_fixture_variant.tres, cooldown field 2.0 against the base .tres's 1.0). Floors and ceilings never move a value past its shipped one (effective floor = min(floor, shipped), effective ceiling = max(ceiling, shipped)).

### t4 — Swarm Drones, Razor Drones, Fighters and Gatlings aim, feint and coordinate differently per difficulty, and fire their full bursts on Hard

Add DIFFICULTY_LEVERS / DIFFICULTY_VALUES to fighter_config.gd, gatling_interceptor_config.gd, razor_drone_config.gd, swarm_drone_config.gd per plan §2.6 (not rear_engage_seconds). Promote the named brain consts to config fields while keeping every const as the Normal default; promote Razor's hard-coded pulse accuracy to pulse_accuracy. Override _on_difficulty_applied() in fighter.gd and gatling_interceptor.gd so their scene pools grow to the existing pool formulas on the private config. The pool hook runs inside _enter_tree(): reach pools with get_node(), read the round's lifetime off its PackedScene (no instancing), compute the Gatling's min_window_period() from config fields; write the formulas as `static func difficulty_pool_sizes(cfg) -> Dictionary` (pool node path → needed size) on fighter.gd and gatling_interceptor.gd; the hook and t13's pool registry both call it. Before tagging a field, grep tests/ for an existing inequality that reads it: keep it with a floor / ceiling and add a rule to tests/helpers/difficulty_inequalities.gd, or leave the field untagged. Register two inequalities found by review round 3 (#22): `fighter_cover_budget` (cover_min_budget ≥ cover_pass_reserve + cover_hold, all four levels, test_fighter.gd:1490) and `gatling_assault_deferral` (spin_up_seconds + sync_wait_max + stream_rounds_max × stream_interval ≤ 2.08, NORMAL only, reason: Assault Gatlings are route ships and a longer Easy window only defers longer).

### t5 — A Very Hard sniper shows a decoy line and leaves its firing point sooner for more varied angles; Ram Corvettes and Bombers follow difficulty too

Maps for sniper_config.gd (aim_seconds, break_min, break_cap, settle_cap, aim_track_rate; Very Hard decoy_telegraph, min_bearing_change, random_candidates, seed_jitter; relocate_cap untagged; SETTLE_CAP promoted, const kept), ram_corvette_config.gd and bomber_config.gd per plan §2.7. Ram fairness inequalities (review round 2): lead_max and windup_track_fraction stay untagged; wind_up_seconds gets floor 0.625 (post-freeze dodge window wind_up × (1 − 0.6) ≥ 0.25 s); line_up_cap gets floor 0.42 (hard-brake rule (700 − 30) / 1600 ≤ line_up_cap); add `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake` (all four levels) and `ram_assault_deferral` (NORMAL only, with its reason) to tests/helpers/difficulty_inequalities.gd under exactly those names. Bomber ordnance timings and guidance (mine_warning, mine_arm_delay, gravity_bomb_*, pursuit_lead, pursuit_turn_rate) stay untagged. Bomber tags min_run_period as decision and overrides _on_difficulty_applied() so MinePool and the bomb pools grow on Hard / Very Hard. The Bomber pool hook runs inside _enter_tree(): reach pools with get_node() and read bomb max_time off the PackedScene. Put the three formulas in `static func difficulty_pool_sizes(cfg) -> Dictionary` on bomber.gd (MinePool = pool_size_for(MINE, cfg); GravityBombPool / PursuitBombPool = maxi(4, ceili(bomb max_time / min_run_period))); the hook and t13's pool registry call it. Review round 4 #29: register `sniper_rail_pool` (all four levels; built RailPool.pool_size ≥ EnemyRounds.pool_size_for(1, rail round life, aim_seconds + lock_seconds), the existing test_sniper.gd:66 rule, which reads the tagged aim_seconds) — every kept inequality over a tagged field is registered, even one that holds unfloored.

### t6 — Missile Corvettes, Support Ships, Mine Layers, Hackers, Laser Tenders and Twin-Laser Drones follow difficulty; a Very Hard Hacker pulse locks abilities

Maps per plan §2.8 for missile_corvette_config.gd, support_ship_config.gd (repair / shield fields frozen), mine_layer_config.gd (mine timings untouched), hacker_frigate_config.gd (pulse_lock_seconds [0,0,0,1.0]; Disruptor keeps 1.5), laser_tender_config.gd and twin_laser_drone_config.gd (attack_period_min/max). missile_corvette.gd overrides _on_difficulty_applied() so its four rocket pools grow to EnemyRocketScenes.pool_size_for(kind, private cfg). The corvette pool hook runs inside _enter_tree(): reach pools with get_node() (the @onready refs are null there); pool_size_for reads rocket max_time off the PackedScene. Put the formula in `static func difficulty_pool_sizes(cfg) -> Dictionary` on missile_corvette.gd (each rocket pool → EnemyRocketScenes.pool_size_for(kind, cfg)); the hook and t13's pool registry call it. The Hacker Disruptor row is a regression row only (t3's variant fixture proves the capture). Before tagging a field, grep tests/ for an existing inequality that reads it (floor / ceiling plus a registry rule, or untagged). Register `corvette_assault_deferral` (brain attack_window() ≤ 1.14, test_missile_corvette.gd:765-771; NORMAL only, reason: Assault corvettes are route ships and a longer Easy window only defers longer) in tests/helpers/difficulty_inequalities.gd (review round 3, #22).

### t7 — Enemy rockets and turret guns track and fire to the difficulty of the ship that carries them

EnemyRocket gets a map (turn_rate → guidance with ceiling 1.76, which keeps Phase 5's PURSUIT dodge rule cruise_speed / turn_rate ≥ 250; lead_max → lead, ceiling 1.0; guidance_seconds and warning_time never tagged), applied by MissileCorvette.fire() and RocketBatteryMount._launch_one() (and any other launcher from `q callers EnemyRocket.launch`) between acquire and launch, surviving launch()'s re-read. TurretMount gets a base map; BurstCannonMount / RocketBatteryMount / TorpedoTubeMount add suffixed consts for charge_seconds. TurretMountBuilder.build() applies after slot.add_child(mount) and before pool_specs(), with the host level duck-typed (else NORMAL), and skips BeamTurretMount / PulseRingMount. Add `pursuit_turn_radius` (PURSUIT cruise_speed / turn_rate ≥ 250) and `rocket_launcher_speed` (test_enemy_rockets.gd:307-308) to tests/helpers/difficulty_inequalities.gd (all four levels, evaluated on a rocket acquired and tuned by MissileCorvette.fire() of a corvette spawned at that level, read after launch()). Review rounds 3-4 (#24, #28): run the Heavy Gunship's 60 s Open Space 'never hits itself' row (test_heavy_gunship.gd row 15, test_in_open_space_it_stays_in_the_fight_60_s_into_emergency_and_never_hits_itself) once more at Very Hard. Its body is inline, so make the plan's second permitted edit to an existing test: move the body unchanged into a helper `_emergency_chase() -> Dictionary` in test_heavy_gunship.gd (keys alive, phase, farthest, launched, overlaps, hull_lost, parts_hit, rocket_turn_rate, rocket_lead_max); the Normal test keeps its name and every assertion, read from the dictionary; log the edit in DECISIONS. A new test in the same file sets set_override(VERY_HARD) before the spawn (NORMAL restored in after_each) and asserts only: rockets read turn_rate 1.76 and lead_max 0.96, ≥ 1 rocket launched, zero overlaps (same self-hit definition), hull HP unchanged, no part damaged; EMERGENCY reached, farthest and the launch count are printed with gut.p, never asserted. Only own-fire damage at Very Hard is fixed by lowering this host's rocket ceilings (never a launcher guard); any other surprise is reported in DECISIONS and the final message.

### t8 — Heavy Gunships, Carriers, the Space Fortress, the Dreadnought and defense turrets follow difficulty; bosses attack with one more or one fewer gun at once

Maps per plan §2.10 for heavy_gunship_config.gd, carrier_config.gd, space_fortress_config.gd and dreadnought_config.gd (max_concurrent_attacks [1,2,3,3], critical [2,3,4,4]), defense_turret_config.gd (notice_time). Review round 3: the Dreadnought's ram_wind_up_seconds gets floor 1.0 (not 0.9) and ram_track_fraction stays untagged, keeping test_dreadnought_ram.gd:518-522's lane rule (window ram_wind_up_seconds × (1 − ram_track_fraction) ≥ (104 + hurt radius) / cruise + 0.25; 0.5764 s for the Assault fighter) at Very Hard; the Fortress's critical_spoke_period and critical_ring_period are tagged cooldown so the critical phase still speeds up. Review round 4 #27 (busy-time rule): FortressBrain._countdown() re-arms whether or not EnergyRing.start() took effect, and the ring refuses a start while TELEGRAPH / EXPANDING (busy 1.0 + 640 / 300 = 3.133 s), so critical_ring_period gets DIFFICULTY_FLOORS 3.2 (Easy 4.55, Normal 3.5, Hard / Very Hard 3.2; still below ring_period at every level). Register `fortress_ring_fits_period` (ring_period and critical_ring_period each ≥ the built ring's telegraph_seconds + max_radius / ring_speed + 1/60) and `fortress_spoke_fits_period` (spoke_period and critical_spoke_period each ≥ the built spoke's telegraph_seconds + commit_seconds + active_seconds + 1/60), all four levels. Review round 4 #29: also register `heavy_gunship_emergency_boost` (emergency_boost_seconds ≤ emergency_period, test_heavy_gunship.gd:296) and `heavy_gunship_break_window` (break_seconds ≤ brain attack_window() with the HEAVY_CANNON mount built at that level, test_heavy_gunship.gd:293), all four levels — every kept inequality is registered, even one that holds unfloored. Jamming Structure, Laser Emitter, Power Source and Shield Generator configs stay map-free (exempt, reasons in §2.10). No ladder threshold, part HP or phase field tagged. Add `dreadnought_broadside_cooldown` (broadside_cooldown_seconds ≥ its built HEAVY_CANNON mount's cooldown) and `dreadnought_ram_lane` (the lane rule above, both player scenes, Dreadnought built through tests/helpers/dreadnought_fixture.gd) to tests/helpers/difficulty_inequalities.gd, all four levels; grep tests/ before tagging any other field (and check any countdown that restarts a refusing weapon against the busy-time rule).

### t9 — Open Space sends fewer, sparser encounters on Easy and more, sooner ones on Hard and Very Hard; squads share fewer flank slots on Easy

SquadComms gains react_cooldown (default REACT_COOLDOWN) and claim_slots (default 2); its two readers switch to the channel value. EncounterDirector gains difficulty_override / difficulty() / effective_budget(), scales the budget and reinforcement allowance, the dynamic interval after the draw (same draw count) and the first dynamic time, and sets each new encounter's channel values. Add DIRECTOR and COMMS to enemy_difficulty.gd. Lifecycle numbers and caps unchanged.

### t10a — Assault level layouts can mark spawns, cues and events per difficulty; a mission plays at the difficulty it started with, and Normal seeds never move

difficulty_mask (@export_flags, default 15) on LayoutSpawn, RouteCueMarker, LayoutEvent. LayoutCompiler.compile / events / compile_spawn and route_from_path(path, relative_to, difficulty := NORMAL) drop masked nodes; other route_from_path callers keep the default. SpawnEntryResource.seed_index (from the unfiltered compile) used by WaveManager for spawn_seed(). WaveManager.difficulty stamps difficulty_override on every spawn before add_child(); TurretGroup forwards it to its members. Level1Director resolves the level once at load (difficulty_override test seam), compiles with it and sets wave_manager.difficulty. Fixture layout tests/fixtures/layout/difficulty_variant_layout.tscn and determinism rows. Depends on t3 because the stamp writes BaseEnemy.difficulty_override and the rows read difficulty_level() and the seam's follower check, all built by t3 — do not add them here.

### t10b — Assault layouts are linted at every difficulty, and a malformed difficulty mask fails the gate

LayoutLint.check(layout, difficulty := NORMAL) checks each difficulty's content through the compiler; new ERROR rule L14 difficulty_mask; one LayoutBudget for every difficulty; the test_layout_lint.gd sweep runs every *_layout.tscn at all four difficulties.

### t11 — The Assault Timeline editor previews a layout at any difficulty

LayoutTimelineModel.preview_difficulty honoured by alive_at() and its route_from_path() calls; dock dropdown in addons/assault_layout/ (no logic); editor drawing dims masked nodes. View state only: no undo action, layout not marked modified.

### t12 — Level 1 plays lighter on Easy and busier on Hard and Very Hard, with Normal unchanged

Author masks in assault/scenes/levels/edelia/1/level_1_layout.tscn: Easy drops at least two coordinated attacks (prefer cues), Hard adds at least one spawn or cue, Very Hard one more. Difficulty-only spawns only as the last child of an existing wave; no new waves or sections. List the variants in DECISIONS Phase 16.

### t13 — Every enemy is covered by a difficulty map and every difficulty respects the fairness floors, mine warnings and ammunition pools — a new enemy without one fails the gate

tests/integration/test_difficulty_roster.gd + tests/helpers/difficulty_pool_rules.gd: completeness over every ShipConfig subclass (EXEMPT list with reasons) and every EnemyRocket / TurretMount script (merged maps, beam and ring mounts excluded); category reach across the configs and weapon scripts (guidance reaches only EnemyRocket.turn_rate); monotonic order; telegraph floors; the Phase 7 mine warning rule per difficulty; pools never smaller than Normal and each registered formula held at Very Hard; POOL_EXEMPT with reasons; the fairness inequality sweep: every rule in tests/helpers/difficulty_inequalities.gd holds on its built scene at every level in its mask, the sixteen named rules of plan §2.16's table exist with their masks (fighter_cover_budget, gatling_assault_deferral, ram_worst_case, ram_post_freeze, ram_hard_brake, ram_assault_deferral, corvette_assault_deferral, pursuit_turn_radius, rocket_launcher_speed, dreadnought_broadside_cooldown, dreadnought_ram_lane, sniper_rail_pool, fortress_ring_fits_period, fortress_spoke_fits_period, heavy_gunship_emergency_boost, heavy_gunship_break_window; the three *_assault_deferral NORMAL only, the rest all four), with synthetic failing cases. The pool registry calls each resized family's static difficulty_pool_sizes(cfg) (Fighter, Gatling, Bomber, Missile Corvette). The monotonic check runs over levers (multiplier) maps only. Gate-time audit of the whole phase: t13 depends on every other task, so it runs last.

## Player-facing goal

The player picks Easy, Normal, Hard or Very Hard in ESC → Settings. Normal plays as before. Easy enemies think slower, telegraph
longer, aim worse and coordinate less; Hard ones predict better, wait less and attack more often; Very Hard adds behaviour that can
be seen: the sniper's fake aiming line, more fake dashes and orbit flips, snipers leaving a firing point sooner for more varied
angles, a Hacker pulse that briefly locks abilities. Enemies are never tougher or harder-hitting.

## Scope

**In:** the stored value and Settings row; the per-enemy application seam and per-config maps; every mobile family, gun mounts,
enemy rockets, heavies, bosses and defense turrets; the Open Space director's budget, pacing and squad channel; Assault layout masks,
lint per difficulty, editor preview and level 1 variants; a roster gate.

**Out** (plan §6): attack tokens and morale; beams, energy rings, mines, bombs, laser walls, jammer fields and hazards (Phase 20);
search / leash timings and director caps; per-difficulty layout budgets; adaptive or per-axis difficulty; a title-screen prompt;
play-testing.

## Constraints

- No HP inflation, read broadly: HP of every kind, damage, speeds, sizes, ranges and score never change.
- Normal is identity, bit for bit: the whole existing suite stays a Normal characterisation.
- The per-instance private config copy stays intact; the shipped `.tres` is never written.
- Assault level ships fly drawn routes with their brains suspended, so difficulty there is level content.
- Gate time: at most +14.2 s over the Phase 15 close (198.0 s), GUT under 240 s.

## Open questions at the time

The plan put eight choices to the owner and took the default for each, pending approval: (1) damage and speed frozen (yes);
(2) shields, repair and plates count as HP (yes); (3) rockets and turret guns now, beams and mines later (yes); (4) no token system
(yes); (5) Phase 4's "boosting player gets a homing bomb, never a mine wall" unchanged (yes); (6) Assault bosses, turrets and jammers
take the difficulty (yes); (7) Very Hard gives the ordinary Hacker a 1 s ability lock (yes); (8) enemy search and leash timings
unchanged (yes). The plan was approved in review round 5 and built with those defaults.
