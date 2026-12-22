# Phase 16 — behaviour-driven difficulty tiers: context

Research stage, epic `cmug256v6005tm52wh0nd6wxl`, task `cmug256va005xm52wvku58vt5` (2026-12-22). This file is **what is already
here**. `2-research.md` (same directory) opens with the *Scope check*, then shipped-game findings, the candidate designs and the
recommendation.

Read for this: `CLAUDE.md`, `docs/architecture/PROJECT.md` (Conventions), the idea's `DECISIONS.md` (every "Ph16" hand-over, by grep
— the file is 785 KB; lines cited below), the Phase 13 / 14 / 15 as-built sections and dossiers, Phase 14's `2-research.md` (its
findings F2 / F3 / F4 are reused, not repeated), and the code below. Code facts were taken from the files at `be7f843`.

---

## Requirements from the attached documents

Quoted briefly. "IDEAS" = `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`; "EPIC" = this phase's description
in the prompt.

| # | Requirement | Source |
|---|---|---|
| R1 | Four tiers: Easy, Normal, Hard, Very Hard. | IDEAS §29, EPIC |
| R2 | "Do not make enemies simply faster and stronger" — no HP inflation; "a hard sniper does not need 3× HP". | IDEAS §29 |
| R3 | Easy: "slower decisions, larger telegraphs, fewer coordinated attacks". | IDEAS §29, EPIC |
| R4 | Normal: "intended behavior". | IDEAS §29 |
| R5 | Hard: "better prediction, tighter coordination, shorter attack cooldowns". | IDEAS §29, EPIC |
| R6 | Very Hard: "additional behavioral branches, not huge HP inflation" — the sniper's decoy telegraph (§5.6 "only on higher difficulty"), "a sniper that relocates sooner with more varied angles", "more feints". | IDEAS §29, §5.6, EPIC |
| R7 | The tier is applied through the profile groups (IDEAS §30 Movement / Attack / Defense / Tactical profiles), "so an enemy config stays readable at a glance and the per-instance config copy stays intact". | EPIC, IDEAS §30 |
| R8 | The §27 `TargetInfo` accuracy knob is driven by the tier. | EPIC scope line |
| R9 | The tier feeds the EncounterDirector's difficulty budget (IDEAS §32 "difficulty budget"). | EPIC, IDEAS §32 |
| R10 | A player-facing way to choose the tier "if none exists". | EPIC |
| R11 | Deterministic tests pin that each tier changes behaviour parameters and that HP is identical across tiers (IDEAS §40 "deterministic AI tests"). | EPIC, IDEAS §40 |
| R12 | IDEAS §43 checklist: "Can its behavior be tested deterministically?" — still true per tier. | IDEAS §43 |

## Hand-overs to Phase 16 recorded by earlier phases

Every "Ph16" line in `DECISIONS.md` (grep `Ph16\|difficulty`), with what it constrains.

| # | Hand-over | Where | Constraint it carries |
|---|---|---|---|
| H1 | "Difficulty tiers — only the `accuracy` hook exists." `TargetInfo.aim_direction(from, shot_speed, accuracy)`, 0 = direct aim, 1 = intercept. | Ph1, DECISIONS L44, L126, L245 | Accuracy is a 0..1 lerp; consumers are the Fighter (`aimed_accuracy` 0.7), Gatling (`accuracy` 0.8), Razor (hard-coded 0.0). |
| H2 | Config "profiles" are `@export_group` sections of **flat** fields; no nested resources, arrays or dictionaries (`test_config_instance_isolation.gd`). | Ph1, L118-121 | The tier cannot live as a nested resource inside a config. |
| H3 | `SniperConfig.decoy_telegraph` (default false) is "the first behaviour-branch flag"; a decoy is CHARGING-only; **"Ph16 should shorten `aim_seconds`, never `lock_seconds` (0.5 s is the reactable floor)"**; "relocates sooner, more varied angles" → levers `aim_seconds` / `min_bearing_change`. | Ph4, L1568-1592, L1657-1660 | A hard floor; decoy adds `decoy_seconds` 0.6 s to the cycle. |
| H4 | Owner question: a boosting player (> `mine_speed_max` 440 px/s) gets a pursuit bomb, never a mine wall — "Ph16 owns whether that is acceptable". | Ph4, L1632, L1767, L1822 | An open owner decision, not a tier value by itself. |
| H5 | Rocket levers `EnemyRocket.lead_max`, `turn_rate`, `guidance_seconds`; corvette `salvo_period_*`; support `repair_fraction`, `shield_capacity`. "Ph16 scales a rocket by setting exports before `launch()`" (the rocket re-applies exports in `launch()`, `enemy_rocket.gd:201`). | Ph5, L1876, L1990, L2152, L2206 | Rocket tuning is in **weapon-scene exports**, not configs. `shield_capacity` 40 vs one Standard shot 50 — "tune knowingly". |
| H6 | Difficulty scaling of hazard values. | Ph6, L2305 | Hazards are environment, not enemies. |
| H7 | Mine numbers by difficulty (`mines_per_pass`, `max_live_mines`, `assault_max_live_mines`, `pass_period_*`, scene `warning_time`). | Ph7, L2589, L2849 | `warning_time` is a scene export; the mine warning rule is read from scene exports by a gate. |
| H8 | Beam / turret telegraph, lead and cadence by difficulty, "decoy lance telegraph"; **"a later difficulty tier must stay inside"** the fairness rules (static beam `telegraph ≥ 0.25 + (hit_half_width + r_player)/360`; sweep `sweep_rate·length ≤ 360`; lance `commit ≥ 0.5`, `telegraph − commit ≥ 0.25`; walls `advance_speed < 360` …; rings gap ≥ 3·r_player). | Ph8, L2892, L2956, L3432; PROJECT.md L496 | Hard floors, enforced today by gate rows that read **scene exports**. |
| H9 | EW numbers by difficulty; the Disruptor hook `pulse_lock_seconds` (0 on the base Hacker; `hacker_disruptor/` not placed). | Ph9, L3459, L3530 | A ready-made Very Hard branch candidate. |
| H10 | Difficulty scaling of heavies (Ph10), the fortress (Ph11), the Dreadnought (Ph12). | L3900, L4350, L4443, L4643 | Bosses obey the §25 phase gate (`phase_snapshot()`): a tier must not change the phase ladder's structure. |
| H11 | **"Ph16 scales `difficulty_budget`, the pacing numbers and the lifecycle numbers; it must not add a second budget."** Every budget / pacing / lifecycle number is an untuned judgement value. | Ph13, L4881-4882, L4899, L5001 | One budget (`EncounterDirector.difficulty_budget` 30). |
| H12 | General attack tokens (H1 of Phase 14) and morale / infectious panic (F4) → Ph16 "difficulty levers". Two squads can still share a lane. | Ph14, L5044, L5111, L5314; Ph14 `3-plan.md` L985-987 | Candidates, not obligations; Phase 14's research recommended "T1 tokens recorded as a Ph16 lever". |
| H13 | **"Difficulty variants of a layout (a `RouteCue.min_difficulty`-style hook) → Phase 16, which must now express Assault difficulty as route / cue variants, not AI tuning."** | Ph15, L5401; Ph15 `3-plan.md` L20, L1090 | Assault level ships are route-driven with their brain suspended (lint L7); AI tuning has no effect on them. |

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `global/resources/ship_config.gd` | `ShipConfig` base (Defense: `max_health`, `collision_damage`; Scoring incl. `threat_cost`; Hazards) and the static `privatise(node, property)` that duplicates the cached `.tres` per instance (idempotent: a blank `resource_path` marks a private copy). | The natural seam: the private copy is made exactly once per entity, in `BaseEnemy._init()` (and `_enter_tree()` as a no-op second call). A tier written onto the private copy never reaches the shared resource. |
| `assault/scenes/enemies/base_enemy.gd:79-85` | `_init()` and `_enter_tree()` both call `ShipConfig.privatise(self)`. | Where a tier would be applied for every enemy. `_enter_tree()` still runs before any child's `_ready()` (gated by `test_config_instance_isolation.gd::test_fortress_children_see_the_private_copy_in_their_ready`). |
| `assault/scenes/enemies/*/*_config.gd` (24 classes, ≈ 900 `@export var` lines) | Per-family flat configs. Groups are **family-specific** (e.g. Sniper: Movement / Firing point / Cover / Shot / Engagement / Decoy / Idle; Bomber: Bombing line / Choice / Engagement / Gravity bomb / Idle / Mine / Movement / Prediction / Pursuit bomb). | The "profile groups" are not a uniform Movement / Attack / Defense / Tactics set any more (Phase 1's intent, L118-121, was not kept by Phases 2-12). See the lever table below. |
| `assault/scenes/enemies/*/*_brain.gd` | Brains read `config.<field>` **live** (e.g. `sniper_brain.gd:384` `config.relocate_cap`, `:527` `config.min_bearing_change`, `:697` `config.decoy_telegraph`, `:761` `config.aim_seconds`). Many tunables are brain `const`s (fighter 50, bomber 25, razor / gatling 20, swarm 18 numeric consts; e.g. `fighter_brain.gd:87-88` `LEAD_MIN` 0.3 / `LEAD_MAX` 0.8). | A tier written onto the private config before `_ready()` reaches most of the behaviour; a `const` lever must be promoted to a config field first. |
| `assault/scenes/enemies/*/<family>.gd` `_ready()` | Copies config values onto child nodes once (e.g. `fighter.gd:72` `aimed.accuracy = cfg.aimed_accuracy`, `gatling_interceptor.gd:66`, `razor_drone.gd:52` `pattern.accuracy = 0.0`; `sniper.gd:10` "copies the config onto every node that uses it"). | The tier must be on the config **before** the root's `_ready()`, so `_init()` / first `_enter_tree()`, not later. |
| `global/enemy_ai/target_info.gd:112-120` | `aim_direction(from, shot_speed, accuracy)`: `position.lerp(intercept_point, clamp(accuracy))`; failed intercept → direct aim. `intercept()`, `predicted_position()`. | R8. The knob is per-call; the tier changes the number passed (config field), not `TargetInfo`. |
| `global/resources/attack/aimed_attack_pattern.gd:13,37`, `gatling_attack_pattern.gd:17,41` | Patterns carry `accuracy` (default 0) and pass it to `aim_direction`. | Already plumbed. |
| `assault/scenes/enemies/sniper/sniper_config.gd` | Shot: `aim_seconds` 1.3, `lock_seconds` 0.5 (floor), `aim_track_rate` 2.0; Firing point: `min_bearing_change` 45°, `random_candidates` 3, `seed_jitter` 15°, `relocate_cap` 4.0, `break_cap` 2.0, `break_min` 1.0; Decoy: `decoy_telegraph` false, `decoy_seconds` 0.6, offsets 25-35°. | R6's named example, every lever already a field. |
| `assault/scenes/projectiles/enemy_rockets/enemy_rocket.gd:35-88` | Rocket exports (`turn_rate`, `guidance_seconds`, `lead_max` 0.8, `warning_time` …); `launch()` re-applies exports (`:201`, "a difficulty tier sets exports before `launch()`"). | H5. Weapon-scene tuning; gates read the scenes / `missile_corvette_config.tres`. |
| `assault/scenes/projectiles/enemy_beams/` (`EnemyBeamScenes.export_of()`, BEAMS.md) | Beam tuning in scene exports; fairness rows read scene exports. | H8. |
| `global/enemy_ai/squad_comms.gd` | Phase 14 channel: `REACT_COOLDOWN` 3.0 s per receiver, `DEFAULT_TTL`, two claim slots on `TARGET_MARKED`. | Coordination levers (R3 / R5): claim slots, reaction cooldown, TTL. |
| `open_space/systems/encounters/encounter_director.gd:35-77` | Consts `FIRST_DYNAMIC_SECONDS` 45, `DYNAMIC_INTERVAL_MIN/MAX` 90/150, `RETRY_SECONDS` 5, `RELAX_SECONDS` 40, salvage 120-200; exports `difficulty_budget` 30 (`:66`, checked at `:273`), `reinforcement_allowance` 16 (`:390`), `max_dynamic_encounters` 2, `max_dynamic_members` 12, `max_owned_members` 48, `cleanup_seconds` 30. `_spawn_instance()` (`:624-657`) stamps `rng_seed`, `patrol_anchor`, `tether`, `comms` on the Brain before `add_child()`. | R9 / H11. The one budget. The stamp point is also a candidate seam for a per-instance tier in Open Space. |
| `global/enemy_ai/encounter_tether.gd` | Per-member lifecycle numbers (`leash_radius`, `track_grace`, `search_seconds`, `reengage_notice_factor`) **and `idle_tier`** (Phase 14 idle cost tier). | "Lifecycle numbers" of H11. **Name clash:** "tier" already means the idle think tier (`EncounterTether.idle_tier`, `EnemyBrain.idle_tier_skip()`) and the sniper's firing-point tiers A/B/C. New identifiers should say `difficulty`, never bare `tier`. |
| `global/autoloads/settings_state.gd` | The settings autoload (`user://settings.cfg`, sections `controls` / `camera`), validated setters, change signals, "a future setting lands as another key in this same store rather than a second autoload". | R10: the home for the chosen difficulty. |
| `global/ui/pause_menu/settings_panel.gd` / `.tscn`, `pause_menu.gd` | The ESC menu's Settings sub-overlay, two rows (steering, camera motion), `navigate()` / `cycle()`; "Another row is another entry in `_rows`/`_value_lbls` and another branch in `cycle()`/`_refresh()`". Reachable in missions and in Open Space. | R10: the player-facing choice is one more row. No title screen exists (`boot/boot.gd` routes straight to the intro or the hub). |
| `assault/layout/` (`LayoutSpawn`, `LayoutWave`, `RouteCueMarker`, `LayoutEvent`, `LayoutCompiler.compile(layout, issues)`, `LayoutLint`, `LayoutBudget`, `LayoutTimelineModel`) | Phase 15 authoring: no field selects content by difficulty today. `Level1Director` compiles `level_1_layout.tscn` at runtime (`level_1_director.gd:115-120`). | H13: Assault difficulty = per-difficulty spawn / cue variants filtered at compile time; lint, determinism and the dock must handle each difficulty. |
| `assault/scenes/enemies/*/*_route_actions.gd`, `assault/scenes/systems/routes/` | Route actions read the entity's **private** config at run time for telegraphs (`cfg.salvo_telegraph`, `cfg.windup_seconds`, `cfg.aim_seconds`, `cfg.lock_seconds`, `cfg.pulse_telegraph`, `cfg.route_dash_telegraph` …), while `describe()` (what lint L5 / L8 read) loads the **shipped** `.tres` (`sniper_route_actions.gd:17,33-36`). | **A tier applied to a route ship's config would desync the lint from the level that plays.** Route ships must keep Normal config; the Assault tier lives in layout content. |
| `assault/scenes/systems/wave_manager/wave_manager.gd:179-185` | `initial_props` → `e.set(key, value)` before `add_child()`; route entries get a `RouteFollower` child before the ship enters the tree. | A route ship is recognisable at its first `_enter_tree()` (it already has a `RouteFollower` child) — a possible mode-free exemption rule. |

## Lever inventory (config fields and consts, by category)

From a read-only sweep of every enemy config, brain and weapon scene (subagent; spot-checked: `razor_drone.gd:60-72`,
`space_fortress_config.gd:95-98`, `dreadnought_config.gd:52-54`, `squad_comms.gd:28-33`, `sniper_config.gd`). Shipped values are the
`.tres` value, else the `.gd` default. Categories: **DEC** decision timing, **TEL** telegraph, **CD** cooldown / period, **PRED**
prediction / accuracy, **COORD** coordination, **BR** behaviour branch, **VAR** variety. Every family also has `notice_time` (DEC,
0.35 s for most; Carrier 0.6, bosses 0.8, turrets 0.3). Movement speeds, HP, damage, geometry, radii, idle and scoring are left out
on purpose.

| Family | Levers (shipped value) |
|---|---|
| Fighter | TEL `burst_telegraph` 0.3; CD `min_burst_period` 1.2, `aimed_gap` 0.10, `forward_gap` 0.05; PRED `aimed_accuracy` 0.7, `aimed_spread` 0.035, `forward_spread` 0.13; COORD `flank_wait_max` 2.0, `lead_wait_max` 3.5, `flank_stagger` 0.4, `run_in_max` 4.0, `regroup_seconds` 1.5; DEC `cover_hold` 1.2, `reposition_max` 3.0; BR `aimed_min/max` 3/5, `forward_min/max` 5/7, `passes` 2. Brain consts: `LEAD_MIN/MAX` 0.3/0.8, `REACTION_LEAD` 1.2, `CORVETTE_FOLLOW_DELAY` 1.0, `EXTEND_MIN/MAX_SECONDS` 0.6/1.5. |
| Gatling | TEL `spin_up_seconds` 0.25; CD `cooldown_seconds` 0.4, `stream_interval` 0.09, `reposition_min/max` 1.0/1.5; PRED `accuracy` 0.8, `stream_spread` 0.05, `convergence_aim_error_deg` 3.0; COORD `sync_wait_max` 0.75, `swing_in_max` 1.5; BR `stream_rounds_min/max` 8/12. Consts `LEAD_MIN/MAX` 0.3/0.8, `CONVERGENCE_LEAD_MIN/MAX` 0.4/0.8. |
| Razor Drone | TEL `windup_seconds` 0.5, `commit_flash_seconds` 0.12, `fake_windup_scale` 1.5; PRED `dash_prediction_time` 0.2; BR/VAR `fake_chance` 0.35 (feints), `reverse_chance` 0.35, `side_lane_min/max_deg` 30/75. **Copied into brain vars at `_ready()`** (`razor_drone.gd:36-88`); the brain never reads the config. |
| Swarm Drone | TEL `windup_seconds` 0.4, `route_dash_telegraph` 0.3 (route); PRED `lead_time_min/max` 0.4/0.8, `route_dash_lead` 0.4 (route); BR `second_passes` 1; COORD `flank_angle_deg` 70, `rear_engage_seconds` 5.5. Copied into brain vars at `_ready()` (`swarm_drone.gd:44-85`). Consts `BOOST_REACT_SECONDS` 3.0, `SWARM_BOOST_LEAD` 0.6. |
| Sniper | TEL `aim_seconds` 1.3, `lock_seconds` 0.5 (**floor**); PRED `aim_track_rate` 2.0; DEC `break_cap` 2.0, `relocate_cap` 4.0, `break_min` 1.0 (const `SETTLE_CAP` 1.5); BR `decoy_telegraph` false, `decoy_seconds` 0.6; VAR `min_bearing_change` 45°, `random_candidates` 3, `seed_jitter` 15°, `range_jitter` 100, `decoy_offset_min/max` 25/35°. |
| Bomber | DEC `replan_interval` 0.25, `approach_cap` 6.0, `reposition_min/max` 1.0/1.8; CD `min_run_period` 4.0; TEL `mine_warning` 0.25, `gravity_bomb_fuse` 1.0, `gravity_bomb_arm_delay` 0.3, `mine_arm_delay` 0.5; PRED `lead_factor` 0.6, `horizon` 1.2, `pursuit_lead` 0.6, `pursuit_turn_rate` 1.2; VAR `choice_jitter` 0.2; BR mines per run 3/5. Reads config live per drop (`bomber.gd:60-80`). |
| Missile Corvette | TEL `salvo_telegraph` 0.7; CD `salvo_period_min/max` 4.0/5.0, `salvo_gap` 0.22, `boost_salvo_cooldown` 1.0; PRED `salvo_lead_step` 0.25 (+ rocket scenes); BR `salvo_count` 3, `warhead_salvo_count` 2; const `DUMB_SWAP_CHANCE` 0.25. |
| Mine Layer | CD `pass_period_min/max` 5/7, `tail_drop_cooldown` 2.5; TEL `mine_arm_delay` 0.5 (mine scene `warning_time` 0.25); PRED `lead_horizon` 3.0; DEC `approach_max_seconds` 6.0; BR/VAR mine-type weights `w_proximity/chain/pulse/homing/drifting/emp` 0.5/0.2/0.15/0.15/0/0, `arc_chance` 0.5. |
| Ram Corvette | TEL `wind_up_seconds` 0.65; PRED `lead_min/max` 0.15/0.6, `windup_track_fraction` 0.6, `windup_track_rate` 0.8; DEC `line_up_cap` 0.5, `stagger_seconds` 0.4. |
| Hacker Frigate / Disruptor | TEL `pulse_telegraph` 0.9; CD `pulse_period_min/max` 6/8, `first_pulse_delay` 2.0; BR `max_claims_per_pulse` 3, `pulse_lock_seconds` 0.0 (Disruptor `.tres` 1.5). |
| Heavy Gunship | CD `emergency_period` 5.0, `break_rearm` 3.0, `vent_seconds` 2.2; BR `heat_limit` 4, `missile_window` 2.0. Gun timing lives in its `TurretMount` scenes. |
| Laser Tender / Twin-Laser | TEL `launch_telegraph` 0.6; CD `rearm_seconds` 7.0, `attack_period_min/max` 4/6; PRED `lead_time_max` 1.5; beam telegraph in `twin_beam.tscn` (0.8). |
| Support Ship | DEC `min_ward_seconds` 2.0, `no_ward_grace` 1.5, `damaged_ward_hold` 5.0; CD `repair_period` 1.5, `escort_cooldown` 6.0. (`repair_fraction`, `shield_capacity`: HP-like, see open questions.) |
| Carrier | CD `pulse_cooldown` 5.0, `missile_cooldown` 7.0, `launch_period` 9.0, `first_launch_delay` 3.0; TEL `door_open_seconds` 0.8; BR `launch_count` 2, caps 3/6. `missile_cooldown` copied into the dorsal mount (`carrier.gd:121-122`). |
| Space Fortress | CD `spoke_period` 8.0, `ring_period` 6.0, `core_ring_period` 2.0, `critical_cooldown_factor` 0.6; **COORD `max_concurrent_attacks` 2 / critical 3** (an attack-token gate, `FortressBrain.attack_gate()`); BR `spoke_count`, `hangar_surge_count` 4. |
| Dreadnought | TEL `ram_wind_up_seconds` 1.2; CD `broadside_cooldown_seconds` 3.2, `ram_cooldown` 8.0, `jets_cooldown` 8.0; PRED `ram_lead_min/max` 0.15/0.6, `hunt_lead` 1.0; **COORD `max_concurrent_attacks` 2 / critical 3**. |
| Jammers / turrets | Jammer `cycle_telegraph` (Pulsed 0.8), `stabilise_seconds`, `cycle_active/quiet` 3.0/2.5; turret `notice_time` 0.3. |
| Weapon scenes | `TurretMount` (`defense_turret/mounts/turret_mount.gd:45-62`): CD `cooldown_seconds` 2.2-7.0, PRED `lead_blend` 0.6, `turn_rate` 2.0, TEL `charge_seconds` 0.3-1.0. Beams: `telegraph_seconds` 0.8-1.0, lance `commit_seconds` 0.5 (floors above). Rockets: PRED `turn_rate` / `guidance_seconds` / `lead_max` (pursuit 1.6 / 3.0 / 0.8), TEL `warning_time` 0.4. Mines: `arm_delay` / `warning_time` on `enemy_ordnance.gd:39,43` (bomber overrides per drop). |
| Shared | `SquadComms.REACT_COOLDOWN` 3.0, `DEFAULT_TTL` (`BEGIN_ATTACK` 1.5, `TARGET_MARKED` 3.0), two claim slots. |

**Values copied out of the config** (a tier must land before these run): `fighter.gd:72,81` (accuracy, spreads into patterns),
`gatling_interceptor.gd:66`, `razor_drone.gd:36-88` and `swarm_drone.gd:44-85` (every behaviour field into brain vars),
`carrier.gd:121-122`, `carrier_hangars.gd:109`, `dreadnought_brain.gd:363` (`bind()`), `fortress_brain.gd:158-163`,
`jamming_structure.gd:39-42`; first-tick copies (`notice_time`, radii, `engage_seconds` into `AnchorIdle` / `EngagementBudget`) are
fine for any tier applied before `_ready()`.

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `ShipConfig.privatise()` | The once-per-entity private copy: apply the difficulty there (or right after) and the shared `.tres` stays untouched by construction. |
| `test_config_instance_isolation.gd` | Directory-swept roster of every config class, flatness check, value-identity of the private copy with the shipped `.tres` (still true at Normal), and the pre-`add_child` window row. The HP-identical-across-tiers gate is this file's sweep shape. |
| `TargetInfo.aim_direction(..., accuracy)` + `AimedAttackPattern` / `GatlingAttackPattern.accuracy` | The R8 knob, already wired; the tier only changes config `aimed_accuracy` / `accuracy`. |
| `SniperConfig.decoy_telegraph` + `SniperBrain.Phase.DECOY` + `SniperTelegraph.show_decoy_line()` | The R6 Very Hard branch, built and tested in Phase 4 t14 behind the flag. |
| `HackerFrigateConfig.pulse_lock_seconds` (+ `HackerFrigate.lock_player_abilities()`) | A built "advanced variant" hook (Ph9) — a Very Hard branch candidate. |
| `SettingsState` + `SettingsPanel` + `SaveSandbox` (`tests/helpers/save_sandbox.gd`) | Persisted, validated setting with a change signal, a UI row pattern, and the test sandbox for `user://settings.cfg`. `test_settings_state.gd`, `test_pause_menu_settings.gd` are the test templates. |
| `EncounterDirector` exports + `try_spawn()` threat check | The one difficulty budget; scaling it is a number change at one read site (`:273`, `:390`). |
| `SquadComms` claim slots, `REACT_COOLDOWN` | Coordination knobs without new AI (Easy: fewer slots / longer cooldown). |
| Phase 15 seed stamping (`WaveManager.spawn_seed()`, `member_seed()`, the `SEEDED` / `EXEMPT` sweep in `test_assault_determinism.gd`) | The precedent for "every spawner forwards X", if the plan chooses a per-instance stamp instead of a global read. |
| `LayoutLint` sweep over every `*_layout.tscn` (`test_layout_lint.gd`) | Running it once per difficulty is the gate for Assault variants (level 1's `check()` ≈ 0.40 s, so ×4 ≈ +1.2 s). |

## Conventions that constrain this

- **Config-driven `.tres`, flat configs, per-instance private copy** (CLAUDE.md; `test_config_instance_isolation.gd`). "The object
  `load()`/`preload()` returns is still shared — never write to it." A tier table must not be a nested resource in a config.
- **Normal must be bit-identical to today.** Every existing gate (≈ 4034 tests, the hub patrol sweep, `test_sector_hub_patrol.gd`
  "unedited" rule, the §42 replay, the determinism gate, density / lint budgets) is a Normal-tier characterisation. Normal = identity
  makes the change additive. A Very Hard branch that draws from `brain.rng` must draw only when on (decoy precedent: the flag off
  leaves every draw unchanged).
- **Randomness only from `brain.rng`; clocks are accumulated deltas; physics-tick clocks** (Ph1, Ph15). A tier is an input, never a
  source of randomness.
- **Fairness floors are gates, not prose:** sniper `lock_seconds` 0.5 s; beam / lance / sweep / wall / ring inequalities (BEAMS.md,
  `test_enemy_beams.gd`, `test_energy_ring.gd`); warhead fairness `(trigger + blast)/warning ≥ 420` (`test_enemy_rockets.gd`); mine
  warning rule (`test_enemy_mines.gd`); round lifetime vs. slowest shooter speed (`test_enemy_bullet_lifetime.gd`). Hard / Very Hard
  values must satisfy them; the gates read `.tres` / scene exports, so a tiered value is invisible to them unless the gate also reads
  the tiered values.
- **Hub clearance sweeps** (`test_sector_hub_patrol.gd`) read `perceive_radius`, `idle_radius`, `lose_radius` and leashes at Normal: a
  tier that changes perception or idle radii would move every patrol's footprint unseen by the gate. Keep radii out of the tier, or
  sweep per tier.
- **Assault levels are strict and replayable** (Ph15): same level + same player track = same enemies at any frame rate; level content
  is checked by lint rules, not pins; route ships fly with suspended brains. The tier becomes a second input of that determinism.
- **Signal arity, verbose-gated logging, GUT ≤ 240 s, gate output < 1 MiB** (CLAUDE.md, `tests/README.md` → *Gate time*). Phase 15
  closed at GUT 198.0 s (4034 tests): ≈ 40 s of room under the 237 s phase line.
- **Never hand-type a `uid://`**; a new `.tres` / `.tscn` reference is left UID-less or minted (CLAUDE.md).
- **Keep the docs current** (`updating-project-docs`): a new autoload key / class / UI row is structural.

## Dependencies and blast radius

- `ShipConfig.privatise` callers (`q callers`): `base_enemy.gd:80,84`, `ally_fighter.gd:27,31`, `score_tracker.gd:57`, and two tests
  that call it directly (`test_enemy_dual_mode.gd:1511`, `test_hijack_pulse.gd:152`). Putting the difficulty inside `privatise()`
  reaches allies and the score config too (must be excluded: they are not enemies) — a separate call next to it in `BaseEnemy` is
  narrower.
- Every enemy scene (≈ 30 `BaseEnemy` subclasses) and every test that spawns one: harmless at Normal, so the blast radius is only
  what the new per-difficulty tests touch.
- `EncounterDirector` budget / pacing: `test_encounter_dynamic.gd` asserts `difficulty_budget == 30` (`:428`) and pins seeds and
  timings; `test_encounter_reinforcement.gd` writes `difficulty_budget = 100`. A scaled budget must leave Normal at 30 and keep the
  export as the Normal value (or tests break).
- `SettingsState`: `settings_panel.gd`, `test_settings_state.gd`, `test_pause_menu_settings.gd`,
  `test_module_list_lock.gd` / `test_weapon_unlock_sources.gd` (read and restore the live singleton). A third key extends `_save()` /
  `_load()`; a third panel row shifts `_rows` (tests address rows 0 and 1 by index).
- Assault: `LayoutCompiler.compile()` (called by `Level1Director`, `test_layout_compiler.gd`, `test_layout_lint.gd`,
  `test_level1_layout_play.gd`, `test_assault_determinism.gd`, `LayoutTimelineModel`), `LayoutLint.check()`, `LayoutBudget`
  (`level_1_budget.tres`), the editor dock. A difficulty filter at compile time changes the compiler's signature (default = today).
- Fairness gates listed above: each would need a per-difficulty loop over the tiered values.
- Weapon scenes (rockets, beams, mines): pooled; `BulletPool.acquire()` → `reset()` restores the scene's own values — a launcher that
  writes tiered exports between `acquire()` and `launch()` is the established seam (Ph5).

## Risks, edge cases, testing requirements

1. **A saved difficulty on a developer's disk runs the whole suite off Normal.** `SettingsState` loads `user://settings.cfg` at boot,
   before any test; `SaveSandbox` covers the file, not the autoload's memory. Every gate is a Normal characterisation, so a player who
   last played on Hard would see hundreds of red rows locally (the container gate is clean only because the file is absent). The plan
   needs a guard (e.g. the difficulty getter answers Normal under GUT unless a test overrides it, a `.gutconfig.json` pre-run hook,
   or a separate store) **and** a gate row that proves the suite starts at Normal.
2. **Route ships must not be tiered** (see `*_route_actions.gd` above), or Easy lengthens a cue past its stop while lint reads the
   shipped duration. Launched route ships (tender drones, carrier cue launches) too.
3. **Spawner writes vs. tier order.** Tests and some spawners write config fields between `instantiate()` and `add_child()`. A tier
   applied in `_init()` runs before them (explicit writes win); one applied at first `_enter_tree()` runs after them (and would scale
   them if multiplicative). The plan must pick one and say which wins.
4. **Changing difficulty mid-session.** The ESC menu is reachable in missions. Live enemies already hold their private copy; an
   Assault layout is compiled at level start. Options: apply to new spawns only, lock the row during a mission, or re-apply live.
5. **HP-like fields beyond `max_health`:** part HP on modular hulls (Heavy Gunship, Carrier, Fortress, Dreadnought `*_hp` /
   module health fields), `EnemyShield` capacity, armour plates, `repair_fraction`. R2 / R11 need an explicit list of what "HP"
   covers, and a sweep that would catch a tier touching any of them.
6. **Fairness under the tier:** shortened telegraphs must stay above the documented floors; a gate must evaluate the inequalities
   over every difficulty, or the floor becomes prose again.
7. **Lint budgets per difficulty:** Very Hard adds spawns / cues; `level_1_budget.tres` peaks (L10 density) are a single set. Either
   per-difficulty budgets or "variants only remove / replace at equal cost".
8. **Determinism per difficulty:** `test_assault_determinism.gd` hashes Normal runs; a per-difficulty hash row (cheap: one
   difficulty, a short window) shows the variant filter is deterministic.
9. **Very Hard branches that draw rng** shift every later draw of that brain — fine at Very Hard, but must not draw at Normal.
10. **Gate time:** per-difficulty sweeps multiply cost; keep them data-only (config arithmetic, compile + lint) and run behaviour rows
    at one or two difficulties, hand-ticked.
11. **The name "tier"** collides with the idle think tier and the sniper's firing-point tiers (above).

## Open questions for the plan

1. Is damage frozen across difficulties too (strict "behaviour only"), or may Very Hard raise contact / round damage? (IDEAS §29 "not
   simply faster and stronger" suggests frozen; Halo raises it.) The same for speeds.
2. Shield capacity / repair amount: HP-like (frozen) or behaviour (tiered)?
3. Mid-session change: new spawns only, or locked during missions?
4. Weapon-scene levers (rocket guidance, beam telegraphs, mine warning): in this phase, or only config fields?
5. Attack tokens (Phase 14 H1): build a minimal Easy-only cap, or keep coordination levers to the existing comms knobs?
6. The Phase 4 owner question (boosting player gets a pursuit bomb, not a mine wall): settle it here as "Hard+ allows a longer-lead
   wall" or leave it?
7. Assault: which variant hooks (spawn, cue, event, wave) and which lint budget per difficulty?
8. Hazard scaling (H6): out of scope (environment, not enemy behaviour)?
