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
