VERDICT: CHANGES_REQUESTED

# Phase 16 plan review, round 1

Reviewed `3-plan.md`, `1-context.md`, `2-research.md` and `tasks.json` against the code at `7ce0bab`, with CLAUDE.md, DECISIONS.md
(the Ph16 hand-overs and the drafted Phase 16 section at L5626) and `tests/README.md`. The overall shape is right and most code claims
hold. Four problems break the design or the fairness gates and need a plan change before unattended work starts: (1) the
const-map inheritance rule cannot compile, (2) Hard and Very Hard silently run out of pooled ordnance, (3) the Bomber's mine warning
fails the Phase 7 warning rule on Easy, and (4) t3 is sized too small. The rest are minor fixes.

## Verified (no finding)

- `BaseEnemy._init()` / `_enter_tree()` both call `ShipConfig.privatise(self)` (`base_enemy.gd:79-84`). No enemy subclass overrides
  either (grep). No root script reads `config` in a member initialiser, so a seam at the first `_enter_tree()` lands before every
  `_ready()` copy (`fighter.gd:55-84`, `razor_drone.gd:36-90`, `carrier.gd:106-123`).
- A route follower is added before `add_child()` at every route spawn site: `wave_manager.gd:407-417`, `laser_tender.gd:149-152`,
  `boss_reinforcements.gd:356-359`, `carrier_route_actions.gd:335-340`. `RouteFollower.finish_route` exists (`route_follower.gd:135`).
- The `SettingsState` header invites "another key in this same store" (`settings_state.gd:11-12`). `SettingsPanel` says "another row is
  another entry in `_rows`/`_value_lbls`".
- GUT's CLI defaults `-gconfig` to `res://.gutconfig.json` (`addons/gut/cli/gut_cli.gd:119`), no such file exists, `GutHookScript`
  exists (`addons/gut/hook_script.gd:1`), and `/agent/verify.sh:57` passes no `-gconfig`.
- `TargetInfo.aim_direction(from, shot_speed, accuracy)` (`target_info.gd:115`). `SniperConfig.decoy_telegraph` →
  `Phase.DECOY` (`sniper_brain.gd:697`). `pulse_lock_seconds` 0.0 on the base Hacker and 1.5 in `hacker_disruptor_config.tres:53`.
- Fortress / Dreadnought `max_concurrent_attacks` 2 / critical 3 (`space_fortress_config.gd:97-98`, `dreadnought_config.gd:52-54`,
  `fortress_brain.gd:191-192,275-277`).
- Director read sites `:273`, `:390`, `:573`. `FIRST_DYNAMIC_SECONDS` 45 (`:35`, initialised at `:93`). Comms is created in
  `Encounter._init()` (`encounter.gd:110`). The `REACT_COOLDOWN` readers are exactly `enemy_brain.gd:250` and `support_ship_brain.gd:337`.
- `WaveManager.spawn_seed(..., index, spawn_index, slot)` (`wave_manager.gd:209`). Level1Director compile / events at `:85, :120, :137`.
- Every config field named in §2.6-§2.10 exists, except the two in finding 13 (script sweep over the 24 `*_config.gd`).
- `const` maps leave `test_config_instance_isolation.gd`'s flatness check untouched: it walks `get_script_property_list()` STORAGE
  properties only (`:132-137`, `:210-225`).
- The research weighs real tradeoffs (F2 argues against the chosen direction, and the plan accepts that and leans on visible
  branches), and the sources support the claims made for them.

## Findings

### 1. blocking: "Maps merge down the script inheritance chain (subclass wins)" does not compile (t3, t7, t13)

`3-plan.md` "For every task" (Tag maps), §2.3 (applier: "subclass wins; read with `get_script_constant_map()` per script, walking
`get_base_script()`"), §2.9 ("`TurretMount` and subclasses ... declare the same consts").

GDScript 4 refuses a subclass constant that has the same name as one in its parent. I checked this on the installed Godot:
`extends ShadowA` + `const MAP := {...}` fails with `Parse Error: The member "MAP" already exists in parent class ShadowA.` So
`BurstCannonMount` / `RocketBatteryMount` / `TorpedoTubeMount` cannot declare `DIFFICULTY_LEVERS` once `TurretMount` does. They need
to, because `charge_seconds` exists only on the subclasses (`burst_cannon_mount.gd:21`, `rocket_battery_mount.gd:28`,
`torpedo_tube_mount.gd:21`), not on `turret_mount.gd`. `get_script_constant_map()` also returns only the script's **own** constants
(checked: a child with `MAP_B` returns `{MAP_B}` alone), so the walk has to merge differently-named constants. The t3 fixture rows
cannot test "subclass wins" as written, and the t7 implementer hits a parse error. The configs happen to be safe, since all 24 extend
`ShipConfig` directly and `ShipConfig` declares no map, but nothing in the plan stops someone from adding a base map there.

**Fix:** state the mechanism in "For every task" and §2.3. Use a name-prefix rule: the applier merges, walking from the base script
down to the leaf, every own constant whose name starts with `DIFFICULTY_LEVERS` / `DIFFICULTY_VALUES` / `DIFFICULTY_FLOORS` /
`DIFFICULTY_CEILINGS`, and later scripts win. For example, `TurretMount.DIFFICULTY_LEVERS` and
`BurstCannonMount.DIFFICULTY_LEVERS_BURST_CANNON`. Alternatively use an overridable instance method that calls `super()`. Also say
"never declare a map on `ShipConfig`". The t3 fixture needs a two-level chain (base + subclass with a suffixed const), and the t13
sweep must read the suffixed names.

### 2. blocking: Hard / Very Hard drain scene-sized ordnance pools, and BulletPool returns null (t5, t6, t13)

§5 risk 3 covers only Fighter / Gatling (t4), mounts (t7) and code-built pools (t8). Several pools are sized in the `.tscn` from a
config period that t5 / t6 shorten:

- **Missile Corvette:** `missile_corvette.tscn:133-151` sizes the pools at 3 / 6 / 3 / 4, which equals
  `EnemyRocketScenes.pool_size_for()` = `count × ceil(max_time / salvo_period_min)` (`enemy_rocket_scenes.gd:36-38`). The Dumb rocket's
  `max_time` is 4.0 (`dumb_rocket.tscn`). At Hard, `salvo_period_min` 3.2 needs 3 × ceil(4 / 3.2) = **6** against the 3 in the scene.
  Pursuit at Very Hard (3.0) needs 3 × ceil(6 / 3) = 9 against 6.
- **Bomber:** mines need `max_mines_per_run × ceil(mine_life / min_run_period)` (`enemy_ordnance_scenes.gd:53-56`), which is
  5 × ceil(8 / 3.2) = **15** at Hard against the scene's 10 (`bomber.tscn:125`).
- **Mine Layer:** `pass_period_min` / `max` are tagged and the pools are fixed in the scene (`mine_layer.tscn:128-146`).

`BulletPool.acquire()` returns null after one warning when the pool is empty (`bullet_pool.gd:103-110`). Hard therefore fires
*fewer* rockets and mines, the opposite of the intent, with no failing row. The §4.6 "measured salvo period at Hard" row would pass
while the rockets are missing.

**Fix:** add a step for t5 / t6 (and generalise it in §2.3). A family whose scene pools are sized from a tagged field resizes them
from the private config after the seam and before the pools' own `_ready()`, only when level != NORMAL. The same `_enter_tree()`
window works, for example a `_on_difficulty_applied()` virtual that `BaseEnemy` calls right after `apply()`. Use the existing
`pool_size_for()`. Add a Very Hard row per family: `pool.pool_size >= pool_size_for(kind, tiered cfg)`, with a control showing the
unresized pool is short. Add §5 to the t5 and t6 `planSections`. Extend the t13 sweep: for every pool whose `pool_size_for` reads a
tagged field, the size at each difficulty covers the tiered need. If t6 puts the resize in `missile_corvette.gd`, order it against
t7, which edits `fire()` in the same file (see finding 12).

### 3. blocking: tagging the Bomber's `mine_warning` as `telegraph` breaks the Phase 7 mine warning rule on Easy (t5, t13)

§2.7 tags Bomber `mine_warning`, `gravity_bomb_fuse`, `gravity_bomb_arm_delay` and `mine_arm_delay` as `telegraph`, while §6 /
§2.9 say mines are out of scope. The bomber writes these onto each mine it drops (`bomber.gd:62-69`: `o.warning_time =
config.mine_warning`).

The Phase 7 warning rule is an **upper** bound on the warning time: `(trigger_radius + effect_radius) / warning_time >= 440 +
own_speed` (`test_enemy_mines.gd:613-617`). `mine.tscn` had to drop 0.5 → 0.25 to pass it (`:229`), and the rule's own boundary
row puts PROXIMITY's (trigger + effect) at about 128 px (512 px/s at 0.25 s). On Easy, ×1.3 gives 0.325 s → 128 / 0.325 ≈ 394 <
440, so a crossing player is caught by a mine he should have outrun. The gate reads scene exports, not the bomber's per-drop value,
so nothing fails. t13's "telegraph floors" rule only checks lower bounds and would call this monotonic and fine.

**Fix:** leave `mine_warning` untagged (Phase 20, with the mines). Leave the other three untagged too unless t5 shows each one is
safe on both sides, which keeps them consistent with "mines out of scope". Add a t13 row that evaluates the mine warning rule with
every difficulty's bomber / mine-layer per-drop warning, with a synthetic failing case. Say in §2.3 / §2.15 that a "telegraph"
category is only for fields where longer is always safer.

### 4. blocking: t3 is cross-cutting system work, marked medium (t3)

t3 adds a seam to `BaseEnemy` that every enemy passes through. It also builds the six-rule applier, the inheritance merge (which
finding 1 shows still needs design), a fixture enemy, the identity sweep over about 30 scenes × 4 levels and the forbidden-tag
sweep. Every later family task builds on it. A wrong decision here (shipped-config capture across the four scenes whose `.tscn`
reassigns `config`: `hacker_disruptor.tscn`, `heavy_emplacement.tscn`, `pulsed_jammer.tscn`, `sector_jammer.tscn`; the
untouched rule; the route exemption) silently breaks Normal identity for the whole roster. That is "large": it needs its own plan
and review on a strong model.

**Fix:** set t3 `complexity: "large"`.

### 5. minor: the forbidden-tag patterns are ambiguous and the plan itself breaks one (t3, t4, t6)

§2.5 mixes globs (`*speed*`) with bare names (`lock_seconds`, `engage_seconds`) and does not say whether bare names match exactly
or as substrings:

- Under substring matching, t6's own `DIFFICULTY_VALUES` key `pulse_lock_seconds` fails the sweep.
- t4 tags Swarm `rear_engage_seconds` as `coordination` (§2.6). That field is an Assault leave deadline that "must not exceed
  `engage_seconds`" (`swarm_drone_config.gd:80-82`; both are 5.5 in the `.tres`). Easy ×1.5 gives 8.25 > 5.5 and breaks the
  documented invariant. Under substring matching it also fails the sweep.

**Fix:** define exact versus glob matching for every pattern (for example `lock_seconds` exact). Drop `rear_engage_seconds` from the
Swarm map; it is an engagement budget like `engage_seconds`.

### 6. minor: t2's "existing rows unedited" is impossible, and §2.2 misdescribes the panel (t2)

`tests/integration/test_pause_menu_settings.gd:172` has `assert_eq(panel._rows.size(), 2, "the panel grew by exactly one row")`, and
a third row breaks it. §2.2 says the panel "connects `SettingsState.difficulty_changed` like the other two rows". It does not:
`settings_panel.gd` connects no signal and re-reads the store on every `open()` / `cycle()` (`:104-111`), which is what the existing
"behind its back" row tests (`:153-162`).

**Fix:** allow t2 to update that one assertion to 3 and log it. Drop the signal-connection sentence, since refresh-on-open is the
existing pattern.

### 7. minor: t4's const promotions must keep the consts (t4)

Existing tests read the consts directly. `FighterBrain.REACTION_LEAD` / `LEAD_MAX` appear in `test_fighter_reactions.gd:407-548`
and `test_emergent_strike_group.gd:845-996`, and `SwarmDroneBrain.SWARM_BOOST_LEAD` in `test_swarm_drone.gd:1455,1517`. The
fighter's `var _lead: float = LEAD_MAX` (`fighter_brain.gd:236`) is a member initialiser and cannot read the config. A promotion that
deletes the const breaks "existing tests unedited".

**Fix:** state in §2.6 that every promoted const stays as the Normal default (`config field default = Brain.CONST`), and that
initialisers keep the const until the first config read.

### 8. minor: "relocates sooner" is misdescribed and untested (t5)

§2.7 says a Very Hard sniper "relocates after at most 2.8 s (Normal 4.0)". `relocate_cap` is a travel timeout for re-picking a point
mid-move, floored by `distance / relocate_speed + 1` (`sniper_brain.gd:384-386`, `sniper_config.gd:42-43`). It is not a delay
before relocating. The levers that make the sniper leave sooner after a shot are `break_min` / `break_cap` (`sniper_brain.gd:867-874`),
which are tagged. §4.5 has no row for R6's "relocates sooner", one of the three named Very Hard examples.

**Fix:** correct the §2.7 sentence. Add a §4.5 row that measures, on the same seed, the time from the shot to entering RELOCATE as
Very Hard < Normal.

### 9. minor (required): level-1 variants can silently change Normal's seeds (t12, t10)

`seed_index` is "the index in the **unfiltered** compile of its wave" (§2.12). If t12 inserts a Hard / Very-Hard-only spawn before
existing spawns in a wave, every later Normal spawn's `seed_index`, and so its `rng_seed`, moves. A new wave inserted before others
shifts every later wave index. Normal level 1 then stops being bit-identical, and no gate catches it: §4.10 compares the Normal
compile only against itself, and owner choice 5 pins nothing.

**Fix:** t12 adds difficulty-only spawns only as the last children of an existing wave, never as new waves before existing ones.
Add a t12 row: for level 1 at NORMAL, every compiled entry's `seed_index` equals its index among the NORMAL-visible entries of its
wave, and the wave count equals the count before t12 (record it in the test).

### 10. minor: Assault OWN enemies read the live setting, not the level's (t10)

`Level1Director` reads the difficulty once at load (§2.12), but OWN spawns (the fortress, turret groups, jammers) resolve
`EnemyDifficulty.current()` at their own first `_enter_tree()` (§2.3). A mid-mission change therefore reaches the current mission's
boss, which contradicts "in a mission: from the next mission" (Summary, §2.2 hint). The director's `difficulty_override` test seam
never reaches them either.

**Fix:** have the director hand its level to `WaveManager` (for example `WaveManager.difficulty`), and have `WaveManager` stamp
`difficulty_override` on every entity it spawns before `add_child()` (route ships still resolve NORMAL first, or stamp NORMAL). Add
a row: director override EASY with the global HARD, and an OWN spawn reports `difficulty_level() == EASY`.

### 11. minor: t10 misses `route_from_path()` and is several tasks in one (t10)

Cues are built inside `LayoutCompiler.route_from_path()` (`layout_compiler.gd:86-91`), not `compile_spawn()`. It is also called by
`layout_spawn.gd:79,134`, `layout_path.gd:78`, `layout_timeline_model.gd:130,398` and `reinforcement_bay.gd:75`, so cue masking needs
a difficulty argument there, defaulting to Normal for the bay. §2.12 does not mention it. t10 also spans three resource classes, the
compiler, `SpawnEntryResource`, `WaveManager`, `Level1Director`, lint plus L14 plus the four-difficulty sweep, a fixture layout and
determinism rows.

**Fix:** name `route_from_path(path, relative_to, difficulty := NORMAL)` in §2.12. Split t10 into t10a (masks, compiler including
`route_from_path`, `seed_index`, `WaveManager`, director, fixture and determinism) and t10b (lint `check(..., difficulty)`, L14, the
×4 sweep, L11 cross-reference row; depends on t10a), or mark t10 large. t11 / t12 then depend on t10b.

### 12. minor: missing dependencies make parallel tasks collide (t9, t6, t7)

- t9 adds `DIRECTOR` / `COMMS` to `global/enemy_ai/enemy_difficulty.gd`, the file t3 is rewriting, and t9 depends only on t1.
  **Fix:** make t9 depend on t3.
- With finding 2's fix, t6 and t7 both edit `missile_corvette.gd` (pool resize and `fire()`). **Fix:** make t7 depend on t6, or put
  the corvette pool resize in t7.

### 13. minor: wrong fields, and configs no task owns (t6, t13)

- §2.8 Laser Tender row: `attack_period_min` / `attack_period_max` are not on `LaserTenderConfig`. They are on
  `TwinLaserDroneConfig` (`twin_laser_drone_config.gd:36-37`). **Fix:** move them to the Twin-Laser row.
- t13 completeness covers every `ShipConfig` subclass, but `LaserEmitterConfig`, `PowerSourceConfig` and `ShieldGeneratorConfig` get
  no map in t4-t8 and are not on the §2.15 EXEMPT list (only Bonus / Salvage are). **Fix:** list them, as exempt with a reason or
  with a `notice_time`-only map in t8.

### 14. minor: TurretMount scope and the builder's host (t7)

- `BeamTurretMount`, `SweepBeamMount` and `PulseRingMount` extend `TurretMount`, so they inherit its `cooldown_seconds` /
  `lead_blend` map. Beams and rings are partly tuned even though §6 declares them out of scope. **Fix:** say so explicitly (cadence
  and lead only, not beam telegraph or geometry), or exclude those classes.
- `TurretMountBuilder.build(host, ...)` is called with non-`BaseEnemy` hosts in tests (`_Rig` in `test_turret_mount_traverse.gd:49`
  and `test_turret_mount_variants.gd:43`). **Fix:** §2.9 says "`host.difficulty_level()` if the host has it, else NORMAL"
  (duck-typed).

### 15. minor: hardening the suite guard, and a wrong path (t1)

- `_override` is a `static var` on a class that, until t3, only the hook and the tests reference. If the script were ever unloaded
  and reloaded mid-run, the override would fall back to the stored setting on a developer machine. **Fix:** keep the override where
  it cannot be reset, for example `Engine.set_meta(&"enemy_difficulty_override", level)` read by `current()`, or keep a strong
  reference to the script in the hook. Keep the guard row.
- §4.1 and the t1 acceptance cite `tests/integration/test_settings_state.gd`. The file is `tests/unit/test_settings_state.gd`.
  **Fix:** correct the path.

# Review round 2 (2026-12-22)

VERDICT: CHANGES_REQUESTED

Reviewed `3-plan.md` revision 2, its §9, `tasks.json` (t1-t9, t10a, t10b, t11-t13), the Phase 16 section of `DECISIONS.md` (L5626)
and the code at `7f27b66`. The re-plan answers round 1 well: 13 of the 15 findings are fully resolved in both the text and the code,
and the design is sound. Two problems still have to be fixed before unattended work. Both fixes are small (one dependency edit, and
a few ceilings or untags plus one t13 rule), so the owner can apply them directly without another planning round:

- **16:** t10a cannot be built without t3's seam, but it depends only on t1.
- **17:** round 1's finding 3 was fixed for mines only. Tagged `guidance` / `lead` / `accuracy` fields still break existing Normal-only
  fairness and design inequalities at Hard and Very Hard, and nothing fails.

The other new findings are minor.

## Round-1 findings

| # | Status | Evidence |
|---|---|---|
| 1 Same-named map consts | RESOLVED | Checked on Godot 4.6.3 headless (scratch project): `SubB extends BaseA` with `const DIFFICULTY_LEVERS_BURST_CANNON` compiles. `get_script_constant_map()` returns own consts only (`[DIFFICULTY_LEVERS_BURST_CANNON]` / `[DIFFICULTY_LEVERS]`). A base→leaf prefix merge gives `{cooldown_seconds: decision (sub wins), lead_blend, charge_seconds}`. "Never a map on `ShipConfig`" has a row. |
| 2 Pool starvation | RESOLVED | `BulletPool` allocates in `_ready()` → `_prewarm()` from `pool_size` (`bullet_pool.gd:70-72,89-90`), so a resize in the root's `_enter_tree()` lands before it. Formulas checked: Fighter 5×ceil(4.67/0.96)=25 > 20 at Hard; Gatling `min_window_period()` (`gatling_interceptor_brain.gd:258-260`) VH 1.93 s → 48 > 36; Bomber 15 > 10; Corvette Dumb 6 > 3. Mine Layer pools are sized by `max_live_mines` + weights (`mine_layer_config.gd:9,35-38`). The Fortress `CoreRingPool` is built from `cfg.core_ring_period` (`space_fortress.gd:264`). Sniper exempt holds: rail life min(4.0, 2400/2200) = 1.09 s < VH aim+lock 1.54 s. See finding 20 for an implementation note. |
| 3 Bomber mine warning | RESOLVED for mines | `mine_warning`, `mine_arm_delay` and the `gravity_bomb_*` fields are untagged and forbidden. The Mine Layer writes no warning, only `arm_delay` / life (`mine_layer.gd:65-80`). The t13 row has a synthetic failing case. The same class of bug is still open for other weapons: finding 17. |
| 4 t3 size | RESOLVED | `large`, effort `xhigh`, "needs its own plan and review". |
| 5 Pattern ambiguity, Swarm | RESOLVED | `String.match()` checked: `*engage_seconds` matches both `rear_engage_seconds` and `engage_seconds`; `lock_seconds` does not match `pulse_lock_seconds`. A script over every tagged field in §2.6-§2.10 finds no forbidden hit. |
| 6 Settings row count / signal | RESOLVED | `test_pause_menu_settings.gd:172` is the only existing assertion that changes (the navigate rows at :175-184 only go 0→1). The signal sentence is gone. |
| 7 Promoted consts | RESOLVED | Consts kept as Normal defaults (`fighter_brain.gd:87-88,191,236`; `gatling_interceptor_brain.gd:61-62,86-87`; `swarm_drone_brain.gd:100`; `sniper_brain.gd:66`). |
| 8 Sniper relocation | RESOLVED | `_tick_break_contact` leaves at `_phase_time >= config.break_cap` when the player stays inside 0.9 × range (`sniper_brain.gd:859-880`). §4.5 has the shot-to-RELOCATE row. |
| 9 Level-1 seeds | RESOLVED | `spawn_seed(level_seed, section, index, spawn_index, slot)` (`wave_manager.gd:209`). The Normal pin row (seed_index == visible index, plus the wave count) also catches an Easy-only spawn inserted mid-wave. |
| 10 OWN spawns' level | PARTLY | The design is right: the `WaveManager.difficulty` stamp before `add_child()` (`wave_manager.gd:385-417`), the `TurretGroup` forward next to `stamp_seed` (`turret_group.gd:114-116`), and the follower check first. But the task that builds it cannot run on its own dependencies (finding 16). |
| 11 `route_from_path` / t10 split | RESOLVED | `route_from_path(path, relative_to := Vector2.ZERO)` at `layout_compiler.gd:67`. Callers are listed. `LayoutLint.check()` calls `compile_spawn()` and skips null (`layout_lint.gd:77-81`), and `_check_cues` reads `entry` cues, not marker nodes, so masked cues drop out cleanly. |
| 12 Dependencies | PARTLY | t9→t3 and t7→t6 were added. t10a→t3 is missing (finding 16). |
| 13 Fields / unowned configs | RESOLVED | All 24 `ShipConfig` subclasses under `assault/scenes/enemies/` are covered: 18 get maps, 6 are on EXEMPT with reasons. Every field named in §2.6-§2.10 exists, and every `DIFFICULTY_VALUES` Normal entry equals the shipped `.tres` value (Razor 0.35 / 0.35, sniper 45 / 3 / 15 / false, Hacker 0.0, bosses 2 / 3), so rule 2 does not skip them silently. |
| 14 Beam mounts / builder host | RESOLVED | `BeamTurretMount`, `SweepBeamMount extends BeamTurretMount` and `PulseRingMount` exist. Every production `build()` / `build_mounts()` caller passes the `BaseEnemy` root as host (`carrier.gd:108`, `space_fortress.gd:135`, `dreadnought.gd:143`, `heavy_gunship.gd:45`, `defense_turret.gd:148`), and test rigs fall back to NORMAL. The applier runs before `pool_specs()` and before the two host writes (`carrier.gd:121`; `dreadnought_brain.gd:363` writes `maxf(scaled, scaled)`, so it is scaled once). `EnemyRocket.reset()` restores `_authored` and `launch()` re-runs `_apply_exports()` with a comment written for this ("a difficulty tier", `enemy_rocket.gd:201`), so apply-between-acquire-and-launch works. |
| 15 Override storage / path | RESOLVED | `Engine.set_meta` / `get_meta(k, -1)` / `remove_meta` checked headless. `tests/unit/test_settings_state.gd` exists. |

## New findings

### 16. blocking: t10a depends on t3's seam but lists only t1 (t10a)

- Plan §3 (line 612) says "t10a / t10b are independent of the seam except for the shared enum (t1)", and `tasks.json` t10a has
  `dependsOn: ["t1"]`.
- But t10a's design and acceptance need t3's API:
  - `WaveManager._spawn_ship()` stamps `BaseEnemy.difficulty_override`, which t3 adds to `base_enemy.gd`.
  - `TurretGroup` writes `member.difficulty_override` onto `DefenseTurret` members.
  - The §4.10 rows assert "the OWN fixture ship reports `difficulty_level() == EASY`, a route ship NORMAL, turret-group members EASY".
    That is t3's seam, including its follower check.
- t3 is `large`, and per CLAUDE.md a large item waits for its own plan and `VERDICT: APPROVED`. Once t1 lands, t10a is therefore very
  likely to be the next ready task. Its agent must then either build t3's seam inside `base_enemy.gd`, which collides with the
  `xhigh` t3 work, or fail its acceptance.

**Fix:** set t10a `dependsOn: ["t1", "t3"]` and correct the §3 sentence. t10b, t11 and t12 inherit the dependency through t10a.

### 17. blocking: tagged `guidance` / `lead` / `accuracy` fields break existing fairness and design inequalities at Hard / Very Hard, and the gates check only Normal (t7, t5, t13)

Round 1's finding 3 was fixed for mines only ("`telegraph` only where longer is always safer"). The mirror rule — a field that a
difficulty *strengthens* may have a **lower** fairness bound — is not stated, and the plan breaks two existing inequalities. The
existing rows read scene exports or the shipped `.tres`, so the gate stays green.

- **Pursuit rocket dodgeability.** `test_enemy_rockets.gd:310` asserts `cruise_speed / turn_rate >= 250` for PURSUIT. The Phase 5
  plan lists it under "dodgeability" (`docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md:533-538`). `pursuit_rocket.tscn` has cruise
  440 and turn 1.6, a 275 px radius. §2.9 tags `turn_rate` as `guidance` ×1.15 / ×1.2, which gives 1.84 / 1.92 rad/s, a 239 / 229 px
  radius: **below 250 at Hard and Very Hard**. `guidance_seconds` ×1.2 also lengthens the steering window that the dodge rows (a) and
  (b) were measured against.
- **Ram worst case.** `test_ram_corvette.gd:718-720` asserts `engage_range + lead_max × 420 + overshoot <= charge_speed ×
  charge_max_time`: 420 + 0.6 × 420 + 220 = 892 ≤ 899. §2.7 tags `lead_max` as `lead` ×1.2 = 0.72, which gives 942 > 899 at Hard and
  Very Hard, so the designed charge times out before its overshoot.
- **Ram post-freeze window.** `windup_track_fraction` ("the aim tracks the player for this share of the wind-up, then freezes",
  `ram_corvette_config.gd:47-48`; `ram_corvette_brain.gd:538`) is tagged `accuracy` (0.6 → 0.75), and `wind_up_seconds` is shortened
  at the same time. The window between the freeze and the charge, which is what the player actually reacts to, drops from
  0.65 × 0.4 = 0.26 s to 0.52 × 0.25 = **0.13 s** at Very Hard. The 0.5 s floor on `wind_up_seconds` guards only the total, so it
  does not prevent this. The plan's Summary promises "shorter telegraphs are held above reaction-time floors by tests".

**Fix:**

1. State the rule in *For every task* / §2.3: a field in an existing config inequality gets a `DIFFICULTY_CEILINGS` / `DIFFICULTY_FLOORS`
   entry that keeps the inequality, or stays untagged.
2. Concretely:
   - `EnemyRocket` `DIFFICULTY_CEILINGS { turn_rate: 1.76 }` (= 440 / 250; the other kinds turn at ≤ 0.7 and are unaffected), or
     untag `turn_rate`.
   - Untag Ram `lead_max` (the shipped 0.6 already sits at the inequality's limit of about 0.617), or give it ceiling 0.6.
   - Untag `windup_track_fraction`, or add a floor on `wind_up_seconds × (1 − windup_track_fraction)` ≥ 0.25 s.
3. Add a t13 rule with a synthetic failing case: the existing config inequalities over tagged fields are re-evaluated on the built
   entity at each of the four difficulties — at least the PURSUIT turn radius, the Ram worst case and the Ram post-freeze window.
4. Add §2.9 / §4.7 and §2.7 / §4.5 rows that read the Very Hard values.

### 18. minor: t3's "Disruptor keeps 1.5" row cannot prove the shipped-config capture (t3, t6)

- §4.3 and the t3 acceptance use the Hacker Disruptor (config reassigned in its `.tscn`) to prove "the shipped capture follows the
  scene's variant `.tres`".
- At t3 no family has a map (the Hacker map arrives in t6), so the row passes trivially.
- Even with t6's map, a **wrong** capture (the script default `hacker_frigate_config.tres`, 0.0) still keeps 1.5: applier rule 1 sees
  private 1.5 ≠ "shipped" 0.0 and skips. So the row stays green on a broken capture.
- A broken capture fails only for a *multiplier* field whose variant value differs from the base value. In that case the wrong
  capture leaves the field untuned, silently.

**Fix:** in t3, add a fixture **scene** whose `.tscn` reassigns `config` to a fixture variant `.tres` that changes a lever field (for
example a `cooldown` 2.0 against the base 1.0). At Hard, assert the field is 2.0 × 0.8, which only a correct capture produces. Keep
the Disruptor row in t6 as a regression row only.

### 19. minor: t13 audits the whole phase's gate time but runs before t9-t12 can finish; "category reach" is ambiguous (t13)

- t13 acceptance: "Phase total gate-time addition ≤ 13 s". But `dependsOn` is t4-t8, so t9, t10a, t10b, t11 and t12 may land after
  it.
- **Fix:** either add t9, t11 and t12 to t13's `dependsOn`, or rescope t13's criterion to
  "t1-t8 total" and put the phase total in the last task's acceptance.
- "Category reach: every `FACTORS` category reaches at least one field across the roster" — `guidance` reaches only `EnemyRocket`, a
  weapon script. **Fix:** say "across the configs and weapon scripts".

### 20. minor: the pool hook runs before `@onready` (t4, t5, t6)

- `_on_difficulty_applied()` runs inside the root's `_enter_tree()`. The pool nodes exist then, but `@onready` vars are not assigned
  yet (they are assigned just before `_ready()`). An override that uses an `@onready` pool reference gets null.
- The Fighter formula also needs the round's life, which the existing tests get by instantiating the round
  (`test_fighter.gd:258-261`).
- **Fix:** one sentence in *For every task* → *Pools grow*: use `get_node()` in the override, and read round / rocket scene values off
  the `PackedScene` (`EnemyOrdnanceScenes.export_of()` / `get_state()` shape, or `EnemyRocketScenes.pool_size_for`), never `@onready`
  members.

## Verified with no new finding

- The 24 configs and every tagged field: none matches a forbidden pattern (scripted check).
- Gate time: level 1's `LayoutLint.check()` is ≈ 0.40 s (DECISIONS Phase 15 t20a), so lint ×4 fits t10b's 1.0 s. A 13 s phase on the
  198.0 s close is 211 s, under the 237 s line.
- `SpawnResult.THREAT` and the budget read sites `:273` / `:390` / `:573` exist. `SquadComms` claims have two side slots
  (`squad_comms.gd:12-16,148`). Hacker `pulse_lock_seconds > 0` triggers `lock_player_abilities()` (`hacker_frigate_brain.gd:503-507`).
- No `BaseEnemy` subclass overrides `_init()` or `_enter_tree()`. Only the four named `.tscn` files reassign `config`.
- `planSections`: every listed heading exists. With finding 17's rule written into *For every task*, each task can be built from its
  sections.

# Review round 3 (2026-12-23)

VERDICT: CHANGES_REQUESTED

Reviewed `3-plan.md` revision 3 (§10), `tasks.json` and the code at `3698d6d`. Revision 3 resolves all five round-2 findings in the
text and in `tasks.json`, and the new claims it makes about rockets and the Ram Corvette check out against the code and the tests.
One problem still needs a fix before unattended work: the same kind of bug as #17, in the Dreadnought. The plan says it grepped the
heavy and boss fields and found "none", but there is a Dreadnought dodge inequality over a tagged field that fails at Very Hard. The
fix is one number plus one registry rule. The other findings are minor. None needs re-planning, so the owner can apply every fix
directly.

## Earlier findings

| # | Status | Evidence |
|---|---|---|
| 1 Same-named map consts | resolved | Suffix merge in *For every task* and §2.3; `ShipConfig` row; two-level fixture (§4.3). |
| 2 Pool starvation | resolved | *Pools grow* rule; Fighter / Gatling / Bomber / Corvette hooks; t13 pool registry. |
| 3 Bomber mine warning | resolved | `mine_*`, `gravity_bomb_*`, `pursuit_lead`, `pursuit_turn_rate` forbidden; Bomber ordnance is `EnemyOrdnance`, not `EnemyRocket` (`bomber.gd:52-80`), so t7's launcher rule does not reach it. |
| 4 t3 size | resolved | `large`, effort `xhigh`. |
| 5 Pattern ambiguity | resolved | Whole-name globs; boundary rows. |
| 6 Settings row count | resolved | Only `:172` changes. |
| 7 Promoted consts | resolved | Consts kept as Normal defaults. |
| 8 Sniper relocation | resolved | `break_min` / `break_cap`; VH 0.7 / 1.4 keeps the order. |
| 9 Level-1 seeds | resolved | Append-only rule and the seed pin row (§2.15, §4.13). |
| 10 OWN spawns' level | resolved | t10a now depends on t3. |
| 11 `route_from_path` / split | resolved | Unchanged from round 2. |
| 12 Dependencies | resolved | t9→t3, t7→t6, t10a→t3. |
| 13 Fields / unowned configs | resolved | Unchanged. |
| 14 Beam mounts / builder host | resolved | Builder checked (`turret_mount_builder.gd:14-40`): `slot.add_child(mount)` comes before `pool_specs()`, and hosts call `build()` from `_ready()`, after the seam. |
| 15 Override storage / path | resolved | Unchanged. |
| 16 t10a depends on t3 | resolved | `tasks.json` t10a `dependsOn: ["t1","t3"]`; §3 text gives the reason. |
| 17 Inequalities at Hard / VH | partly | The rule, the registry, the rocket ceiling and the Ram numbers are right (verified below). The plan's grep of the heavy / boss fields missed one inequality (#21) and the small-craft grep missed others (#22). |
| 18 Variant-capture row | resolved | The fixture `.tscn` reassigns `config` to a 2.0 variant; Hard must read 1.6. `ShipConfig.privatise()` duplicates whenever `resource_path` is non-empty (`ship_config.gd:65-68`), so capture at `_enter_tree()` works. `test_carrier.gd:104-113` writes the private copy before `add_child()`, so rule 1 holds for the §4.8 carrier row. |
| 19 t13 audit / reach | resolved | t13 depends on t2, t4-t9, t11, t12 (all tasks, transitively); "configs and weapon scripts". |
| 20 Pool hook before `@onready` | resolved | *For every task* → *Pools grow*, §2.3, §2.6, §2.8. |

## New findings

### 21. blocking: the Dreadnought ram's frozen-lane dodge rule fails at Very Hard, and §2.10 says no such rule exists (t8, t13)

- **Plan:** `3-plan.md:483` tags `ram_wind_up_seconds` (1.2) as `telegraph` with floor 0.9. `:495-496` says "grep `tests/` for an
  assertion reading it; none was found for the fields in the table above". `tasks.json` t8 repeats "grep tests/ before tagging any
  *other* field", so its agent will trust the table.
- **The rule:** `tests/integration/test_dreadnought_ram.gd:518-522`, "Fairness and the lane", asserts
  `window = ram_wind_up_seconds × (1 − ram_track_fraction) >= (HULL_HALF.x + hurt_radius) / cruise_speed() + 0.25` for both player
  scenes. The code matches: the heading freezes at `ram_wind_up_seconds × ram_track_fraction` (`dreadnought_brain.gd:963`), and
  CHARGE starts at `ram_wind_up_seconds` (`:968`).
- **The numbers:**
  - Assault fighter: hurt radius 5 × 2.7 = 13.5 (`player_fighter.tscn:340-343`) and cruise 360 (`move_state.gd:20`). It needs
    117.5 / 360 + 0.25 = 0.5764 s.
  - Open Space ship: 11 px, 420 px/s, so it needs 0.5238 s.
  - Normal: 1.2 × 0.6 = 0.72 s. Hard: 1.02 × 0.6 = 0.612 s.
  - **Very Hard: 0.96 × 0.6 = 0.576 s < 0.5764 s.** The fighter half fails.
  - The stated floor 0.9 would give 0.54 s, which fails the fighter by 36 ms. The floor protects nothing.
- **Why it matters:** owner choice 6 makes an Assault Dreadnought (`OWN`, no follower) take the mission's difficulty. The fighter half
  of the rule therefore binds whenever the Dreadnought is placed in a level. It is not placed today (Ph15), so the game is unaffected
  now. But the registry will not have the rule, and t13 will not catch the break later.

**Fix:**
- §2.10: give `ram_wind_up_seconds` the per-field floor **0.97**, which yields a 0.582 s window, or 1.0 for a round number. Correct the
  "none was found" sentence.
- §2.10 / §4.8 / §2.16 and `tasks.json` t8 / t13: add a registry rule "Dreadnought ram lane window ≥ the need of both player scenes"
  at all four levels, evaluated on the built Dreadnought through `tests/helpers/dreadnought_fixture.gd`. That makes seven named rules
  in t13.
- §4.8: change "`ram_wind_up_seconds` ≥ 0.9 at Very Hard" to read the window.
- Leave `ram_track_fraction` untagged, as it is now.

### 22. minor: §2.6's "no other inequality" claim is wrong, and two deferral bounds are treated unlike the Ram's (t4, t6, t13)

- `3-plan.md:339-340` says that apart from the pool rules, no Fighter / Gatling field this task tags is in an existing inequality.
  The grep finds these:
  - `test_fighter.gd:1490-1491`: `cover_min_budget >= cover_pass_reserve + cover_hold`, with `cover_hold` tagged `decision`. It holds
    at Easy (3.0 + 1.68 = 4.68 ≤ 5.0), but it belongs in the registry at all four levels.
  - `test_gatling_interceptor.gd:548-550`: the Assault deferral bound `spin_up_seconds + sync_wait_max + stream_rounds_max ×
    stream_interval` = 2.08 s. At Easy it is 0.325 + 1.125 + 1.08 = 2.53 s.
  - `test_missile_corvette.gd:765-771`: the corvette's equivalent, `attack_window()` 1.14 s (the §2.10.9 deferral bound). At Easy,
    `salvo_telegraph` 0.91 gives 1.35 s.
- These are the same kind of rule as the Ram's Assault deferral, which §2.7 registers as Normal-only with a reason. AI-driven Gatlings
  do exist in Assault (the Dreadnought's bays have no `assault_routes`, so its escorts are brain-driven), but only as escorts of an
  unplaced boss.

**Fix:**
- Correct the §2.6 sentence.
- t4: register the fighter cover rule at all four levels, and the Gatling deferral bound with `levels` = NORMAL and that reason.
- t6: register the corvette `attack_window` bound the same way.
- Add both deferral bounds to §2.16's list.

### 23. minor: the Fortress's critical spoke cadence stops escalating at Very Hard (t8)

- `3-plan.md:482` tags `spoke_period` (8.0), `ring_period` (6.0) and `core_ring_period`, but not `critical_spoke_period` (6.0) or
  `critical_ring_period` (3.5). The brain switches to those two in critical (`fortress_brain.gd:246, 253-255`).
- At Very Hard, `spoke_period` 8.0 × 0.75 = 6.0 equals the critical 6.0, so critical no longer speeds the spokes up.
- §4.8's §25 row will likely still pass, because concurrency 3 → 4 also differs. Even so, the boss's climax is the one phase the
  difficulty leaves untouched.

**Fix:** tag both `critical_*_period` fields as `cooldown`. The same factor keeps each critical / normal ratio. Alternatively, record
in DECISIONS that critical cadence is deliberately fixed.

### 24. minor: the "own rockets never hit their launcher" rows are measured at Normal only, and Hard rockets turn tighter (t7)

- `test_heavy_gunship.gd:1718-1722` (row 15, "never hits itself", 60 s Open Space) and `test_dreadnought_ram.gd:525` ("own fire never
  hits it") were measured with PURSUIT `turn_rate` 1.6 and `lead_max` 0.8. Heavy Gunship CLAUDE.md: "Its own rockets were measured
  never to hit it (no launcher guard)".
- At Hard / Very Hard, t7 gives the same rockets 1.76 / 0.96: a 10 % tighter turn and a 20 % longer lead.
- §5 risk 4a's residue covers timing rows, not this correctness property.

**Fix:** either add one Very Hard variant of the Heavy Gunship self-hit row to §4.7 (a `set_override(VERY_HARD)` run of the same
helper), or name this residue in §5 4a and in DECISIONS.

### 25. minor: t13's `planSections` lack the pool formulas and the rule names it must check (t13, t5, t6)

- t13 builds `tests/helpers/difficulty_pool_rules.gd` "with the formula of each resized family" and asserts "the six named rules
  exist". It gets §2.3, §2.4, §2.5, §2.10, §2.16, §4.14 and §8, but:
  - The Bomber bomb-pool formula `maxi(4, ceili(max_time / min_run_period))` is only in §2.7.
  - The Fighter / Gatling static formula functions are only in §2.6.
  - The corvette resize is only in §2.8.
  - How the PURSUIT rule is evaluated ("a rocket launched by a corvette") is only in §2.9.
- Only t4 is told to expose its formula as a static function the registry can call; t5 and t6 are not.
- No task fixes the rules' `name` strings, so t13 cannot assert they exist without guessing them.

**Fix:**
- Add `2.6`, `2.7`, `2.8`, `2.9` to t13's `planSections`.
- Add "write each pool formula as a static function the t13 registry calls" to *For every task* → *Pools grow*.
- Fix the rule names in §2.16 (for example `pursuit_turn_radius`, `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake`,
  `ram_assault_deferral`, `dreadnought_broadside_cooldown`, `dreadnought_ram_lane`) and use the same strings in §2.7, §2.9 and §2.10.

### 26. minor (nit): leftover text

- §2.4's `guidance` row still says "rocket turn rate and guidance time", but `guidance_seconds` is now untagged. Drop "and guidance
  time".
- §2.16 "Monotonic" applies per category. `DIFFICULTY_VALUES` fields have no category, and most of them rise with difficulty
  (`random_candidates`, `max_concurrent_attacks`, `fake_chance`). Say the check runs over `levers` only.

## Verified with no new finding

- **PURSUIT ceiling 1.76:**
  - `pursuit_rocket.tscn:25,28`: cruise 440, turn 1.6, so 440 / 1.76 = 250 exactly.
  - The other kinds: cluster 380 / 0.7, warhead 240 / 0.6, dumb and submunition 0 (`*.tscn`). PURSUIT is the only kind the `>= 250`
    rule covers (`test_enemy_rockets.gd:303-310`). Cluster at VH: 0.84, a 452 px radius.
  - Every launcher of PURSUIT rockets goes through `MissileCorvette.fire()` or `RocketBatteryMount._launch_one()` (callers sweep;
    the Carrier bank and the Dreadnought fan are rocket-battery mounts). Neither writes `turn_rate` on the rocket.
  - `launch()` re-runs `_apply_exports()` from the current values (`enemy_rocket.gd:184-205`), so a pre-launch apply survives.
  - No test bounds rocket `lead_max`.
- **`guidance_seconds` untagged:** read only by the guidance and freeze rows (`test_enemy_rockets.gd:368, 414`).
- **Ram Corvette:**
  - Shipped `.tres`: `wind_up_seconds` 0.65, `windup_track_fraction` 0.6, `lead_max` 0.6, `line_up_cap` 0.5, `braking` 1600,
    `charge_speed` 620 / 700, `charge_max_time` 1.45, `overshoot` 220.
  - The brain freezes at `wind_up_seconds × windup_track_fraction` (`ram_corvette_brain.gd:538`) and charges at `wind_up_seconds`
    (`:545`). With the 0.625 floor the window is exactly 0.25 s (0.625 × 0.4 in float64 = 0.25); Hard 0.5525 and VH 0.52 are
    floored, Easy is 0.845.
  - Hard brake: 670 / 1600 = 0.4188 ≤ 0.42; Hard 0.4 and VH 0.35 are floored to 0.42.
  - Worst case: 892 ≤ 899 with `lead_max` untagged. `lead_min` 0.18 at Hard stays below 0.6.
- **Floor / ceiling direction:**
  - Every ceiling in the plan (rocket `turn_rate` / `lead_max`, Bomber `lead_factor`) is on a category that rises on Hard (`lead`,
    `guidance`). Every floor (sniper `aim_seconds`, Ram `wind_up_seconds` / `line_up_cap`, corvette `salvo_telegraph`, Hacker
    `pulse_telegraph`, Carrier `door_open_seconds`, Dreadnought `ram_wind_up_seconds`) is on one that falls.
  - `min(floor, shipped)` / `max(ceiling, shipped)` therefore never blocks Easy's direction, and never moves a value past its
    shipped one. A future time field with an upper bound would take a ceiling, which caps Easy as intended.
  - The t13 monotonic check is non-strict, so floored equal values (Hard = VH) pass.
- **Dreadnought broadside:** config 3.2 and `heavy_cannon_mount.tscn` 3.2 are scaled by the same factor, and
  `dreadnought_brain.gd:363` writes `maxf`, so the rule holds at all four levels. The Carrier bank is the same: 5.5 is built, then
  `missile_cooldown` 7.0 is written upward (`carrier.gd:120-121`), both scaled.
- **Registry ownership:** t3 creates it (`tasks.json` description and acceptance). The plan text tells t4, t5, t6, t7 and t8 to fill
  it, and t13 evaluates it. The planSections of the three filling tasks with named rules contain those rules: t5 → §2.7, t7 → §2.9,
  t8 → §2.10. The t4 and t6 descriptions carry the grep instruction.
- **Other config inequalities swept** (every `assert_lte/gte/lt/gt` over `CONFIG.` / `SHIPPED.` / `cfg.` / `c.` / `RAM_CONFIG.` in
  `tests/integration`, plus every tagged field name in any inequality assert):
  - None reads a tagged field, apart from #21, #22, the four Ram rules and the broadside rule.
  - The idle-radius rows, Mine Layer lead form, Heavy Gunship emergency / attack window, Carrier ring re-arm guard
    (`carrier_brain.gd:521-528`) and Dreadnought line-up cap either read untagged fields or hold at all four levels:
    - Mine Layer `lead_horizon` enters through `minf(lead_c 2.26, horizon)`.
    - `emergency_period` VH 3.75 ≥ 0.9.
    - The Gunship attack window at VH is 0.91 ≥ `break_seconds` 0.7.
  - `tests/unit` has no such inequality.
- **`planSections`:** every listed number matches a heading in `grep -n '^##' 3-plan.md`. Apart from #25, each task can be built from
  *For every task* plus its sections.
- **Gate time (§8):** 13.0 s summed. Phase 15 closed at 198.0 s (tests/README), so the projection is about 211 s, under the 237 s
  escalation line and the 240 s ceiling.

# Review round 4 (2026-12-23)

VERDICT: CHANGES_REQUESTED

Reviewed `3-plan.md` revision 4 (§11), `tasks.json`, the Phase 16 section of `DECISIONS.md` (L5626) and the code at `732bdb0`.
Revision 4 resolves all six round-3 findings in both the plan and `tasks.json`. I re-did the arithmetic from the shipped `.tres` and
scene values, and it holds. The systematic sweep of every tagged field against `tests/` finds no further broken test inequality.

One new problem blocks unattended work. Round 3's fix #23 tags the Fortress's `critical_ring_period`. The Fortress brain fires its ring
on a fixed countdown, and the ring refuses a `start()` while it is still running. So at Hard and Very Hard the critical ring pulse fires
**less** often than at Normal: every second start is refused. Every planned row still passes, so the defect is silent. It also affects
the shipped game: the level-1 Fortress takes the mission's difficulty. The fix is one floor (or untagging the field) plus one registry
rule. The owner can apply it directly; no re-plan is needed. The other two findings are minor.

## Earlier findings

| # | Status | Evidence |
|---|---|---|
| 21 Dreadnought ram lane | resolved | Checked against the code and test:<br>- `dreadnought_config.tres:53-54`: `ram_wind_up_seconds` 1.2, `ram_track_fraction` 0.4. The heading freezes at `ram_wind_up_seconds × ram_track_fraction` (`dreadnought_brain.gd:963`) and CHARGE starts at `ram_wind_up_seconds` (`:968`).<br>- The test (`test_dreadnought_ram.gd:518-522`) needs (104 + 13.5) / 360 + 0.25 = 0.5764 s.<br>- With floor 1.0 the wind-up is 1.56 / 1.2 / 1.02 / 1.0, so the window is 0.936 / 0.72 / 0.612 / 0.6 s. All four pass.<br>- The effective floor is min(max(0.25, 1.0), 1.2) = 1.0.<br>- `dreadnought_ram_lane` is in §2.10, §2.16, §4.8, §4.14, t8 and t13, with a boundary case that removes the floor. The "none was found" sentence is replaced. |
| 22 Cover / deferral rules | resolved | Shipped values: `fighter_config.tres:58-62` gives Easy 3.0 + 1.68 = 4.68 ≤ 5.0. The Gatling (`:20-24`) gives 0.325 + 1.125 + 1.08 = 2.53 s at Easy. The corvette (`:23-26`) gives 0.7 + 2 × 0.22 = 1.14 at Normal and 1.35 at Easy. All three rules are named in §2.6, §2.8 and §2.16, and in t4 and t6 (acceptance with a hand-run Easy failure). The §2.6 sentence is corrected. |
| 23 Fortress critical cadence | resolved as asked, but the fix creates **#27** | Both fields are tagged `cooldown` (§2.10 table, t8, §4.8), and the config-level ratio is kept. The ring's runtime refusal makes the effective critical ring cadence slower at Hard and Very Hard (#27). |
| 24 Very Hard self-hit | resolved (see #28 for a build note) | §2.9 and §4.7 add one Very Hard run. Its acceptance requires turn rate 1.76, lead 0.96 and zero self-hits. §5 4a and DECISIONS name the Dreadnought residue. t7's allotment is 1.8 s, and §8 totals 13.8 s. |
| 25 t13 sections / formulas / names | resolved | t13's `planSections` now include 2.6, 2.7, 2.8 and 2.9. *Pools grow* gives each family `static func difficulty_pool_sizes(cfg)`, and §2.16 lists the formula per family. The eleven names are identical in §2.6-§2.10, §2.16, §4.14, the descriptions of t4-t8 and t13, and DECISIONS. Every listed heading exists. |
| 26 Leftover text | resolved | §2.4's `guidance` row reads "rocket turn rate only". §2.16 and §4.14 run the monotonic check over `levers` only, with a passing synthetic rising `DIFFICULTY_VALUES` map. |

**Regressions:** none.
- #1, #2, #14 and #20: the merge, pool-hook and builder text is unchanged from round 3.
- #16 and #19: t10a depends on t1 and t3, and t13 depends on t2, t4-t9, t11 and t12.
- #17: the PURSUIT ceiling 1.76 and the Ram floors 0.625 / 0.42 are unchanged, and their arithmetic was re-checked (`pursuit_rocket.tscn` 440 / 1.6; `ram_corvette_config.tres`).

## New findings

### 27. blocking: at Hard and Very Hard the Fortress's critical ring pulse fires less often than at Normal (t8, t13)

**Code:**
- `FortressBrain._tick_geometry()` (`fortress_brain.gd:665-680`) runs `_countdown(_ring_left, _ring_period, …, _start_ring)`.
- `_countdown` (`:686-693`) calls `fire` and always re-arms `left + period`.
- `_start_ring()` (`:707-709`) calls `EnergyRing.start()`, which **returns without starting** while the ring is in TELEGRAPH or EXPANDING
  (`energy_ring.gd:98-100`).
- The Carrier guards against this: `carrier_brain.gd:521-528` waits for the ring to finish. The Fortress does not.

**Numbers:**
- `fortress_pulse_ring.tscn`: `telegraph_seconds` 1.0, `ring_speed` 300, `max_radius` 640. The expansion takes 640 / 300 = 2.133 s
  (`energy_ring.gd:184-185`), so the ring is busy for 3.133 s.
- `critical_ring_period` is 3.5 at Normal (it fits), 2.8 at Hard and 2.625 at Very Hard.
- Checked headless: a ring started at t = 0 is still EXPANDING at 2.633 s and 2.8 s, and enters FADE at 3.2 s.
- So the Hard tick's start is refused, the countdown re-arms, and the next ring comes one more period later. The effective critical
  cadence is **5.6 s at Hard and 5.25 s at Very Hard, against 3.5 s at Normal**. That is the opposite of what #23 set out to do.
- The normal-phase `ring_period` is fine at every level: 6.0 × 0.75 = 4.5 > 3.133.
- The spokes are fine too. A spoke is busy for 1.2 + 2.5 = 3.7 s (`fortress_spoke_beam.tscn`; `enemy_beam.gd:154-156` refuses
  TELEGRAPH / ACTIVE). The shortest tuned spoke period is 4.5 s.

**Why nothing catches it:**
- §4.8 asserts the *config* critical periods are below the normal ones.
- The §25 row reads `_ring_period`, which is a config value.
- `test_fortress_weapons.gd:782` measures the cadence at Normal only.
- Every row passes while the climax slows.
- The level-1 Fortress is `OWN` and takes the mission's difficulty (owner choice 6), so this affects the shipped game on Hard, not
  only an unplaced boss.

**Fix (t8, t13, §2.10, §2.16, §4.8):**
- Choose one:
  - (a) `DIFFICULTY_FLOORS { critical_ring_period: 3.2 }` (> 3.133 s plus a tick). This gives Easy 4.55, Normal 3.5, Hard and Very
    Hard 3.2, still below the tuned `ring_period` at every level.
  - (b) Untag `critical_ring_period`. Very Hard `ring_period` 4.5 is still above the critical 3.5.
- Register `fortress_ring_fits_period` at all four levels: each of `ring_period` and `critical_ring_period` must be ≥ the built
  `PulseRing`'s `telegraph_seconds + max_radius / ring_speed`.
- Register `fortress_spoke_fits_period` likewise: `spoke_period` and `critical_spoke_period` must be ≥ the spoke's `telegraph_seconds +
  commit_seconds + active_seconds`.
- Make the §4.8 row measure the critical ring cadence in ticks at Hard (≤ 3.5 s between ring starts), not only the config value.
- Add both rule names to the §2.16 table, the t13 list and DECISIONS. That makes thirteen rules.
- Add one sentence to *For every task* → *Fairness inequalities*: a tuned period must also cover the busy time of anything it
  restarts that refuses a restart while running (an owner-ticked beam or ring).

### 28. minor: t7's Very Hard self-hit run needs an edit to an existing test that *For every task* does not permit, and it re-asserts Normal-tuned outcomes (t7)

- The row (`test_heavy_gunship.gd:1722-1776`) has no reusable helper: its whole body is inline. So the "thin wrapper that runs the
  existing body once more" means extracting the body into a helper. That edits an existing test.
- *For every task* says "an existing test is edited only where this plan names the edit (**one: §2.2**)". t7's agent gets both texts
  and they conflict.
- The body also asserts outcomes unrelated to self-hits: `phase == EMERGENCY`, `farthest < lose_radius` and `launched >= 4`.
  - At Very Hard, `emergency_period` 3.75, `break_rearm` 2.25 and the mount timings change, so one of these could fail for a reason
    other than a self-hit.
  - §2.9's remedy ("lower this host's rocket ceilings") would then be the wrong lever.

**Fix:**
- In *For every task*, list the extraction as the second permitted edit: the body moves into a helper, the Normal test keeps its name
  and assertions, and the edit is logged in DECISIONS.
- In §2.9 and §4.7, say the Very Hard run requires only the self-hit, hull-HP and part-HP assertions, plus the 1.76 / 0.96 reads. A
  failure of the other assertions at Very Hard is reported, not "fixed" by lowering ceilings.

### 29. minor (nit): registry scope is inconsistent for inequalities that hold at all four levels (t4, t8)

- *For every task* says "add every inequality you keep to the registry".
- `fighter_cover_budget` holds unfloored at all four levels and is registered.
- `test_heavy_gunship.gd:296` (`emergency_boost_seconds 0.9 <= emergency_period`, tagged `cooldown`; Very Hard 3.75) also holds, but
  §2.10 cites it without registering it.
- **Fix:** either register it (`heavy_gunship_emergency_boost`), or say in *For every task* that a bound which holds unfloored at all
  four levels with a wide margin needs only a mention in its design section.

## Verified with no new finding

**Systematic tagged-field sweep.** For every field in the maps of §2.6-§2.10 (73 config fields, plus the weapon fields `turn_rate`,
`lead_max`, `cooldown_seconds`, `lead_blend` and `charge_seconds`), I grepped `tests/` for every
`assert_lt/lte/gt/gte/between/true`, `<=` and `>=` line naming the field, plus the promoted consts (`LEAD_MAX`, `REACTION_LEAD`,
`SWARM_BOOST_LEAD`, `SETTLE_CAP`, `CONVERGENCE_LEAD_*`). Every hit is one of the following:

- **A registered rule:**
  - `test_fighter.gd:1490`
  - `test_gatling_interceptor.gd:548`
  - `test_ram_corvette.gd:718-722` and `:716`
  - `test_missile_corvette.gd:765-771`
  - `test_enemy_rockets.gd:307-310`
  - `test_dreadnought_weapons.gd:491`
  - `test_dreadnought_ram.gd:518-522`
- **A bound that holds at all four levels:**
  - `test_heavy_gunship.gd:296` (#29)
  - `test_sniper.gd:66`: the Sniper pool at Very Hard is 1 × ceil(1.09 / 1.54) = 1.
  - `cover_hold` against `cover_max` 5.0: Easy 1.68.
  - Ram `lead_min` against the untagged `lead_max`: 0.18 ≤ 0.6.
  - The Fighter `burst_telegraph` (0.3 → 0.24) is floored to 0.25.
- **A Normal-pinned behaviour or timing row:**
  - Fighter squad waits, `run_in_max`, spreads
  - Gatling convergence cap (`test_gatling_convergence.gd:328`)
  - Razor and Swarm wind-ups
  - Sniper break and bearing rows
  - Ram line-up rows
  - Support Ship `min_ward_seconds` and `no_ward_grace`
  - Mine Layer pass gaps
  - Hacker pulse periods
  - Tender rearm, telegraph and `lead_time_max`
  - Twin-Laser periods
  - Carrier hangar `launch_period` and `door_open_seconds`, and the hub carrier row (`test_sector_hub_patrol.gd:1977`)
  - Fortress period, cadence and core-pool rows
  - Turret cadence rows
- **A route-ship-only bound:** `test_route_templates.gd:305` (stop hold ≥ aim + lock + 0.4; route ships are always Normal).

`tests/unit` has no such inequality.

**Other checks that held:**
- **Busy-time check on other owner-ticked or periodic weapons:**
  - Carrier pulse: it waits for the ring (`carrier_brain.gd:521-528`). The Very Hard panic 1.875 s becomes ≈ 2.17 s, still faster than
    Normal's 2.5 s.
  - Hacker, Twin-Laser, Mine Layer, Tender, Gunship and Dreadnought cooldowns: each counts from the end of its attack.
  - Corvette salvo period at Very Hard: 3.0 ≥ 1.14.
  - Carrier `launch_period` at Very Hard: 6.75 ≥ door 0.8 + hold 2.0 (4.05 supported).
  - Gunship missile window 0.9-2.9 s against `emergency_period` 3.75 at Very Hard.
- **`*_min ≤ *_max` pairs:** every tagged pair is scaled by one category. Ram `lead_min` (tagged) stays ≤ `lead_max` (untagged).
- **TurretMount subclasses** (grep `extends TurretMount`): only BurstCannon, RocketBattery and TorpedoTube own `charge_seconds`.
  `burst_gap` and `salvo_gap` stay untagged. The beam and pulse-ring mounts are excluded by the builder.
- **`planSections`:** every heading listed by every task exists. With *For every task*, each task can be built from its sections. #27's
  fix lands in §2.10 / §2.16, which t8 and t13 already list.
- **Gate time:** §8 sums to 13.8 s on the 198.0 s Phase 15 close, ≈ 212 s, under 237 s. The Heavy Gunship 60 s chase was part of a
  file that summed ≈ 3.4 s for 45 functions (tests/README Phase 10 t5), so 0.8 s for one more run is plausible. Two extra registry
  rules from #27 read built values only.

# Round 5

VERDICT: APPROVED

Reviewed revision 5 (`git diff 37bdb29 cabd645`), `tasks.json`, and the code and scenes the round-4 fixes cite.

## Resolution of round-4 findings

- **#27 (blocking): resolved.** I checked the numbers against the code:
  - **Ring busy time.** `fortress_pulse_ring.tscn` authors `telegraph_seconds` 1.0, `ring_speed` 300 and `max_radius` 640.
    `EnergyRing._expand_duration()` is `max_radius / ring_speed` (`energy_ring.gd:184-185`), so the ring is busy for 1.0 + 2.133 =
    3.133 s. `start()` refuses only in TELEGRAPH / EXPANDING (`:98-100`), and FADE accepts a restart.
  - **Spoke busy time.** `fortress_spoke_beam.tscn` authors 1.2 + 2.5 s. `commit_seconds` is the *last part of* TELEGRAPH
    (`enemy_beam.gd:218-220`), not a separate phase. So adding it in `fortress_spoke_fits_period` over-counts, but only to the safe
    side, and the value is 0.0 anyway. `start()` refuses in TELEGRAPH / ACTIVE (`:154-156`).
  - **A volley lasts no longer than one beam.** `_start_volley()` starts every spoke on the same tick (`fortress_brain.gd:697-703`).
    The spin is edge-triggered off the volley's ACTIVE state (`:721-731`) and gates nothing, so a volley is busy exactly as long as one
    beam (3.7 s). The tuned spoke periods all clear 3.7 + 1/60: `spoke_period` ≥ 6.0 and `critical_spoke_period` ≥ 4.5.
  - **`attack_gate()` does not interfere.** It counts battery mounts only (`:191-202`). The geometry countdowns in `_tick_geometry()`
    never consult it, so no gate refusal can bend the §4.8 cadence row.
  - **Tick granularity: the ring is always startable when its countdown fires.**
    - Each tick, `_tick_geometry()` ticks the ring *before* running the countdown (`:666-680`).
    - The ring leaves EXPANDING after 60 + 128 = 188 ticks and is in FADE from then on.
    - The 3.2 s countdown fires at tick 192, because `_countdown()` carries the overshoot, `:686-693`.
    - So there are 4 ticks of margin, and FADE accepts the start anyway.
    - At the unfloored 2.8 s (168 ticks) the start lands in EXPANDING and is refused. The next fire, at 336 ticks (5.6 s), succeeds,
      so the boundary's "gap ≥ 5.5 s" is achievable and meaningful.
  - **Entering critical cannot cause a refusal either.** `_armed_left()` (`:267-268`) makes the first critical fire land at
    min(P_core − τ, 3.2) after entry, while the ring stays busy until 3.133 − τ. Both terms clear that, so the "no refused start" half
    of the row holds from the first period.
  - **The row can be built with existing machinery.** `test_fortress_weapons.gd` already has `_ladder_to`, `_stub`,
    `_watch_geometry` / `_starts` and `_run(step = DT)`. The `_spawn` props write onto the private config before `add_child()`.
  - **The boundary write reaches the brain.** The brain reads `critical_ring_period` only on phase entry (`:253-255`). A write made
    after the spawn and before `_ladder_to(&"critical")` therefore takes effect.
  - **Per-level values.** The floor gives Easy 4.55, Normal 3.5, Hard 3.2 and Very Hard 3.2, each strictly below `ring_period` at the
    same level: 7.8 / 6.0 / 4.8 / 4.5 (shipped values from `space_fortress_config.tres:66-70`).
  - **No other owner has this shape.** I swept every `EnemyBeam` / `EnergyRing` user:
    - Carrier: waits for its ring (`carrier_brain.gd:521-528`).
    - Twin-Laser pair: its WAIT period starts only after BREAK (`twin_laser_pair.gd:505-510`).
    - Laser fence: map-free.
    - Beam and ring mounts: skipped by the builder.
    - Route actions: Normal only.
- **#28 (minor): resolved.**
  - **The extraction is feasible.** The row's body (`test_heavy_gunship.gd:1722-1776`) is self-contained and uses `await`. As a helper
    it becomes a coroutine, `var r: Dictionary = await _emergency_chase()`, which GDScript allows with a typed return. Every value the
    Normal assertions read maps onto the listed keys.
  - **The rocket rates read correctly.** The Missiles mount draws PURSUIT or DUMB (`rocket_battery_mount.gd:111-127`), so reading
    `rocket_turn_rate` / `rocket_lead_max` off the first *PURSUIT* rocket, as the plan says, is right.
  - **Very Hard values check out.** 1.6 × 1.2 = 1.92 is capped to 1.76, and 0.8 × 1.2 = 0.96.
  - **The NORMAL restore is covered.** The file's `after_each` (`:76-79`) needs one added restore line. The plan names that
    restore in §2.9 and in t7's description, so it is covered by the named edit.
- **#29 (minor): resolved.**
  - **`emergency_boost_seconds` (`test_heavy_gunship.gd:296`).** 0.9 ≤ 5.0 × 0.75 = 3.75 at Very Hard.
  - **Break window (`:293`).** `attack_window()` is the longest gun-mount charge + (count − 1) × gap (`heavy_gunship_brain.gd:281-287`).
    For the heavy cannon at Very Hard that is 0.7 × 0.8 + 0.35 = 0.91 ≥ 0.7. `burst_gap` is untagged.
  - **Sniper rail pool (`test_sniper.gd:66`).** Round life = min(4.0, 2400 / 2200) = 1.09 s (`rail_round.tscn`, `sniper_config.gd:84`).
    The Very Hard cycle is 1.04 + 0.5 = 1.54 s, so one round is needed, and the scene pool holds 2 (`sniper.tscn:127`).
  - **Wiring.** The rules are owned by t5 and t8, and t8 depends on t7 for the built cannon mount.

## New findings

None.

## Verified with no new finding

- **The sixteen rule names are consistent.** The same 16 names and masks appear in the §2.16 table, the §4.14 list, the t13
  description and the §5 risk 4a count. The three `*_assault_deferral` rules are NORMAL-only and the other thirteen apply at all four
  levels. No stale "eleven" or "13.8" remains.
- **Gate time.** §8 sums to 14.2 s (t1 0.3 … t13 0.5). That projects ≈ 212.2 s against the 237 s line. *For every task*, §2.16 and
  t13's acceptance all say 14.2.
- **Dependencies.** They are unchanged and still right:
  - t8 depends on t7 (built cannon mount for `heavy_gunship_break_window`).
  - t5 owns `sniper_rail_pool`.
  - t13 depends on every task that writes a rule.
- **`planSections`.**
  - Every listed heading exists.
  - t8 carries 2.3 (busy-time rule), 2.9 and 2.10.
  - t7 carries 2.9 (the chase-helper extraction).
  - t13 carries 2.6-2.10 and 2.16.
  - *For every task* names both permitted edits to existing tests.
- **Floor and monotonic rules.** The `critical_ring_period` floor obeys effective floor = min(floor, shipped). The Easy → Very Hard
  order stays monotonic (non-increasing) for every tagged field.
- **No new inequality over newly tagged heavy / boss fields.** I re-grepped `tests/` for `assert_lte/gte/lt/gt` over every newly
  tagged heavy / boss field. The only hits are the rules above and behaviour rows (Hacker rearm, Carrier hangar cadence, hub carrier
  row) that read `SHIPPED` at Normal.
- **Dreadnought.** Its tagged cooldowns (`broadside_cooldown_seconds`, `ram_cooldown`, `jets_cooldown`) re-arm only after the attack
  ends. None of them restarts a refusing weapon.
- **Two cosmetic inaccuracies, no action needed.** Neither is in any task's `planSections`, and neither affects implementation:
  - §7's R4 row still says "one named edit" (it is now two).
  - `fortress_spoke_fits_period` adds `commit_seconds` to the telegraph, which over-counts on the safe side.
