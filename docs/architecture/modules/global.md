# `global/` Module

> Cross-cutting code shared by every gameplay mode. See [project overview](../PROJECT.md) for how `global/` relates to the `assault/` and race modules that consume it.

## 1. Overview

`global/` is the shared library of the game: reusable components, autoload singletons, the state-machine base classes, ship modules, particle effects, pickups, and data-driven `Resource` types. Nothing here is specific to a single level or mode — `assault/`, the race mode, and the open-space hub all compose these same building blocks. Entities are built by *composition*: you add a `HealthComponent`, `HurtBox`, `ShieldComponent`, etc. as child nodes and wire their signals, rather than inheriting one monolithic actor class.

## 2. Directory map

```
global/
├── autoload/                  # one stray autoload (DialogPlayer) — note the singular name
│   └── dialog_player.gd       # DialogPlayer: global dialog runner (autoload)
├── autoloads/                 # persistent state singletons (autoloads)
│   ├── mission_state.gd       # MissionState: per-mission completion/stars/high score + cutscene flags
│   ├── session_state.gd       # SessionState: temp buffs surviving level transitions / restarts
│   ├── ship_module_state.gd   # ShipModuleState: equipped/unlocked module per slot
│   ├── ship_progression_state.gd # ShipProgressionState: permanent shield slot count
│   ├── upgrade_state.gd       # UpgradeState: unlocked weapon mode ids (validated); STARTING_IDS seeds a fresh profile
│   ├── loadout_state.gd       # LoadoutState: the 3 Main + 3 Sub weapon loadout and the active slot of each
│   ├── log_state.gd           # LogState: which lore-log entries are collected, catalogue swept from disk
│   ├── pickup_state.gd        # PickupState: which persistent_id pickup placements have ever been collected
│   └── settings_state.gd      # SettingsState: player settings (open_space_scheme mouse/keys)
├── components/                # composable child-node behaviours
│   ├── health_component.gd        # Health (Node)
│   ├── temp_health_component.gd   # TempHealth (Node) — drains before Health
│   ├── hurtbox_component.gd       # HurtBox (Area2D) — receives hits; one absorber slot (`set_absorber`, `hit_absorbed`)
│   ├── enemy_shield.gd            # EnemyShield (Node2D) — directional / bubble enemy shield: eats hits in its arc, breaks, reboots, regenerates
│   ├── hitbox_component.gd        # HitBox (Area2D) — deals hits, DamageType enum
│   ├── armor_query.gd             # ArmorQuery (static) — "does this target refuse my hit?": `deflects_hit(hit_box)` first, else `is_armored()`
│   ├── armor_plate.gd             # ArmorPlate (Node2D) — breakable armour piece: HurtBox + Health + Sprite; rockets / high-impact shots break it, bullets glance off
│   ├── enemy_module.gd            # EnemyModule (Node2D) — Ph10: one destructible part of a large enemy (own HurtBox / Health / DefenseProfile, lockable, local-shield-able); a destroyed part stays as wreckage
│   ├── modular_hull.gd            # ModularHull (Node) — Ph10: collects a host's `Modules/*`, forwards `hull_share` to the host Health, re-emits part signals, queries
│   ├── emp_pulse.gd               # EmpPulse (static) — the one EMP entry point, `emit(tree, at, radius, seconds, source, targets := TARGET_PLAYER) -> int`; player / enemies (`answers_emp()`) / seekers (`jam_guidance`)
│   ├── emp_static.gd              # EmpStatic (Node2D) — Ph9 t5: code-built blue-white jagged ring BaseEnemy shows while `is_emp_disrupted()`
│   ├── shield_component.gd        # Shield (Node) — discrete-charge shield
│   ├── damage_reaction.gd         # DamageReaction (Node) — generic "take a hit" router
│   ├── defense_profile.gd         # DefenseProfile (Node) — per-instance HurtBox mask/damage-type data
│   ├── contact_profile.gd         # ContactProfile (Node) — what touching an enemy does: NONE / COLLISION / RAMMING / EXPLOSIVE / ARMOR
│   ├── contact_blast.gd           # ContactBlast (HitBox) — code-built blast an EXPLOSIVE profile leaves in the owner's parent
│   ├── state_light.gd             # StateLight (Node2D) — one small red/yellow/white/orange/cyan attack-telegraph light
│   ├── assault_drift.gd           # AssaultDrift (Node) — Ph8: static structures scroll down with the Assault corridor and free below the world; no-op in Open Space
│   ├── overheat_component.gd      # Overheat (Node) — weapon heat
│   ├── attack_controller.gd       # AttackController (Node) — drives an AttackPatternResource
│   ├── projectile_lifetime.gd     # ProjectileLifetime (Node) — world-space projectile expiry
│   ├── bullet_pool.gd             # BulletPool — bullet object pool
│   ├── bubble_shield.gd/.tscn     # BubbleShield (AnimatedSprite2D) — shield visual
│   ├── shield_icon*.gd/.tscn      # ShieldIconStrip / ShieldIcon — shield HUD
│   ├── hit_effect.gd              # HitEffect — per-hit particle burst
│   ├── explosion_effect.gd        # ExplosionEffect — death burst
│   ├── thruster_effect.gd         # ThrusterEffect — engine flame
│   ├── rocket_trail.gd            # RocketTrail — missile trail (set_colors() / birth_color())
│   ├── seeking_ordnance.gd        # SeekingOrdnance (RefCounted) — the retarget contract's group + eligible(); ENEMY_GROUP for enemy seekers (Phase 9)
│   ├── low_health_smoke.gd        # LowHealthSmoke — smoke below an HP threshold
│   └── wreck_sparks.gd            # WreckSparks — bursts from a wrecked weapon part
├── enemy_ai/                  # mode-neutral enemy AI stack (enemy rework phase 1, squads/idle phase 2)
│   ├── enemy_brain.gd         # EnemyBrain (Node) — decides: tick(delta), on_suspended(), on_emp_started(), seeded rng
│   ├── enemy_mover.gd         # EnemyMover (Node) — the single writer of an AI enemy's velocity/rotation
│   ├── movement_constraint.gd # MovementConstraint (RefCounted) — identity filter; mode constraints extend it
│   ├── steering.gd            # Steering — pure seek/arrive/orbit/intercept/evade/strafe/hold/drift/spiral/corkscrew/… primitives + context_avoid (hazard avoidance)
│   ├── target_info.gd         # TargetInfo — player resolver + prediction/intercept snapshot
│   ├── cover_detour.gd        # CoverDetour (RefCounted): a guided rocket's way round a wreck / asteroid (Ph19); steer_point(), shot_is_blocked()
│   ├── line_of_sight.gd       # LineOfSight (RefCounted) — opt-in-blocker ray between two points (asteroids / blocks_line_of_sight()): clear() / first_blocker() / blocks()
│   ├── engagement_budget.gd   # EngagementBudget (RefCounted) — Assault-only per-brain exit timer
│   ├── burst_clock.gd         # BurstClock (RefCounted) — counts down an exact-size, evenly-spaced burst
│   ├── dubins_path.gd         # DubinsPath (RefCounted) — shortest turn-radius-limited path between two poses
│   ├── squad_controller.gd    # SquadController (RefCounted) — event-driven lead/flank/rear role board
│   ├── anchor_idle.gd         # AnchorIdle (RefCounted) — generic idle-around-an-anchor → combat handover; opt-in encounter lifecycle (Ph13 t2)
│   ├── encounter_tether.gd    # EncounterTether (RefCounted) — the leash / grace / search / slot numbers an encounter hands a member (Ph13 t2), + idle_tier (Ph14 t14)
│   ├── squad_comms.gd         # SquadComms (RefCounted) — the encounter's message channel: 8 append-only message types, deferred double-buffered delivery, claim slots (Ph14 t2)
│   ├── idle_profile.gd        # IdleProfile (RefCounted) — shared idle motion: LOOP / FIGURE_EIGHT / BURSTS (PERCH, ENGINE_TEST) / FORMATION / ESCORT (+ dock legs) through mover requests (Ph14 t11-t13)
│   └── enemy_world.gd         # EnemyWorld — the one lookup of the &"assault_arena" mode provider
├── hazards/                   # shared hazard description + registry (enemy rework phase 6): HazardInfo, Hazards, HazardField, HazardDrift
├── boss/                      # shared boss machinery (enemy rework phase 11): BossPhase, BossPhaseDriver, ShieldSector, BossDeathSequence, ReinforcementBay, BossReinforcements, EscortContainer (free of any one boss's names)
├── physics/
│   └── collision_layers.gd    # CollisionLayers — named constants, one per project.godot layer_names entry
├── entities/
│   └── player_base.gd         # PlayerBase (CharacterBody2D) — shared player base class
├── interactables/              # input-driven world objects (sibling of pickups/, not a subclass)
│   ├── info_log_interactable.gd    # InfoLogInteractable (Area2D) — re-readable message, never consumed
│   └── scenes/
│       └── info_log_interactable.tscn
├── statemachine/
│   ├── state.gd               # State base contract
│   └── state_machine.gd       # StateMachine — runs child States
├── ship_modules/              # 15 module scripts + base (ShipModuleBase) — see SHIP_MODULES.md
│   ├── ship_module_base.gd    # ShipModuleBase (RefCounted) + create() registry
│   └── *_module.gd            # one file per module (armor_plating, overclock, …)
├── systems/                   # global services (some are autoloads)
│   ├── event_bus.gd           # EventBus (autoload) — decoupled signals
│   ├── camera_shake.gd        # CameraShake (autoload) — trauma-based screen shake
│   ├── camera_director.gd     # CameraDirector — arbitrates zoom/offset effects
│   ├── background_controller.gd # BackgroundController — abstract level-bg base
│   └── aim_cursor.gd          # AimCursor — static helper: hardware crosshair cursor (apply/restore)
├── pickups/                   # PickupBase + collectibles (+ scenes/)
├── resources/                 # data-driven Resource definitions
│   ├── attack/                # AttackPatternResource + subtypes
│   ├── formation/             # FormationResource + formation subtypes
│   ├── waves/                 # WaveResource / SpawnEntryResource
│   ├── levels/                # LevelSection / BackgroundPhase
│   ├── ship_config.gd, score_config.gd, skill_challenge_resource.gd
└── ui/                        # dialog system, pause menu, player/ship menu, mission HUD
```

## 3. Autoloads

All twelve are registered in `project.godot` under `[autoload]`. The `*` prefix means the script is the singleton root. Note the path quirk: most live in `global/autoloads/` (plural), `DialogPlayer` lives in `global/autoload/` (singular), and `EventBus`/`CameraShake` live in `global/systems/`.

| Autoload | File | State it owns | Read / written |
|---|---|---|---|
| `MissionState` | `global/autoloads/mission_state.gd` | Per-mission `completed` / `stars` / `high_score`, plus cutscene-seen flags. Persists to `user://mission_state.cfg`. | Written on mission win (`complete`, `record_score`) and when a cutscene plays (`mark_cutscene_seen`); read by the mission-select hub and HUD. Stars run on a `MIN_STARS`–`MAX_STARS` (1–3) scale: **0 is the reserved "never completed" sentinel** returned by `get_stars()` for an unplayed mission and drawn as three empty stars by `MissionListItem`, so a stored clear is always worth at least 1 star. `complete()` clamps out-of-range input into the scale *and* `push_warning`s, since every caller comes via `MissionConfigResource.stars_for_score()` (already floored at 1) and an out-of-range value therefore means the caller miscomputed. |
| `DialogPlayer` | `global/autoload/dialog_player.gd` | Active dialog run state (`is_active`, `auto_mode`, current script/line). Owns a `DialogBox` instance. | Written by callers via `play(script)` / `skip_dialog()`; read by player controllers to gate input while `is_active`. |
| `UpgradeState` | `global/autoloads/upgrade_state.gd` | Set of unlocked ids, one list — `ALL_IDS` weapon modes (`default`, `sniper_shot`, `spread`, `gatling`, `mining_laser`). Persists to `user://upgrades.cfg`. `STARTING_IDS` (`[&"default"]`) is what a fresh profile is seeded with; every other id must be granted by a `WeaponModeUnlockerPickup` in the world. | Written by `unlock(id)` — whose only production caller is that pickup; read by weapon-selection UI via `is_unlocked` / `unlocked_ids`. Emits `unlocked_changed`, which `PlayerMenu` listens to so the main-weapon column rebuilds when an unlock lands mid-scene. Both `unlock()` and `_load()` reject any id failing `is_known_id()` with a `push_warning`, so a typo or a stale save entry can no longer sit in the store invisibly. |
| `LoadoutState` | `global/autoloads/loadout_state.gd` | The weapon loadout: 3 Main and 3 Sub slots (`Kind.MAIN` / `SUB`, ids only, `&""` = empty) and the active slot of each, which is an occupied slot or -1. Persists to `user://loadout.cfg` (`[loadout]`: `version` 1, `main_0..2`, `sub_0..2`, `main_active`, `sub_active`) after every change. A profile's first loadout (first three unlocked mains, first three `SubWeaponResource.ALL_IDS`) is chosen once and saved at once, also when the file is unreadable or has no `[loadout]` section; otherwise a missing, unknown, wrong-kind, locked or repeated entry loads as an empty slot and the file is left as it is. Registered after `UpgradeState`, which it validates against. | `WeaponState` (Main) and `RocketState` (Sub) start on the active slot and follow `active_changed`; E and Q call `cycle()`; the ship menu reads and writes it. `assign` / `clear` refuse with a `Reject` from `check_assign()` (`BAD_SLOT`, `UNKNOWN`, `WRONG_KIND`, `LOCKED`, `DUPLICATE`, `LAST_MAIN`: the last main weapon stays; every sub slot may be emptied). `cycle()` / `set_active_slot()` move the active slot over occupied ones. Also `get_slot`, `get_slots`, `find_slot`, `get_active_index`, `get_active_id`, `is_available` (mains by `UpgradeState.is_unlocked`, every catalogued sub). Emits `slot_changed(kind, slot, id)` and `active_changed(kind, id)`, neither while loading. A newly unlocked weapon is never equipped by itself. Tests: `tests/unit/test_loadout_state.gd`. |
| `EventBus` | `global/systems/event_bus.gd` | No state — pure signal hub (health, overheat, weapon, mission, scoring signals). | Emitted by gameplay (e.g. `PlayerBase` emits `player_health_changed`); subscribed by HUD/UI instead of polling nodes. |
| `ShipModuleState` | `global/autoloads/ship_module_state.gd` | Equipped + unlocked module id per slot (`cockpit`/`armor`/`weapons`/`engines`). Persists to `user://ship_modules.cfg`. **`equip()` refuses a module that is not unlocked** (`&""`/unequip is exempt), so `unlock()` is the only way in. | Written by `equip` / `unlock`; read by the ship menu (`ModuleList` greys locked rows) and the player ship on spawn. Emits `module_equipped` / `module_unequipped` / `module_unlocked`. |
| `ShipProgressionState` | `global/autoloads/ship_progression_state.gd` | Two independent stats on one `ConfigFile`: permanent shield slot count (clamped 1..5) and open-space boost charge capacity (clamped `MIN_BOOST_CHARGES`..`MAX_BOOST_CHARGES` = 2..5). Persists to `user://ship_progression.cfg` (`KEY_SHIELDS` / `KEY_BOOST`). | Shield side written by `add_permanent_shield` / `set_permanent_shield_count`, read by `Shield._ready()` when `bind_progression == true`, emits `permanent_shield_count_changed`. Boost side written by `add_boost_charge` / `set_boost_charge_count`, read by `BoostMeter._ready()` when `bind_progression == true` (the default), emits `boost_charge_count_changed`; `BoostMeter._on_progression_changed()` raises `max_charges` **and** grants the new charge immediately, so a pickup collected mid-flight is usable that session, not the next. Each stat's setter clamps, no-ops when unchanged, saves, and emits independently — raising one never disturbs the other on the shared file. |
| `SessionState` | `global/autoloads/session_state.gd` | Cross-level temporary buffs: temp shield count, temp HP pool, timed damage buff (saved as Unix expiry). Persists to `user://session.cfg`. | `apply_to(player)` called from `PlayerBase._setup_components()`; auto-saved when shield/temp-HP/damage-buff state changes. `apply_to` binds the `TempHealth` node into the `amount_changed` handler so the saved stack size is read off the component rather than derived from the payload. |
| `CameraShake` | `global/systems/camera_shake.gd` | A single `_trauma` float (0..1) that decays each frame. | Written by any system via `add(amount)`; read each frame by cameras via `get_offset()` (used inside `CameraDirector`). |
| `LogState` | `global/autoloads/log_state.gd` | Which `LogEntryResource` ids are collected. Persists to `user://log_state.cfg`. `total_count()` is a `DirAccess` sweep of `catalogue_dir` (`global/resources/logs/entries/` in production) — never a hand-maintained list, unlike `UpgradeState.ALL_IDS`. | `collect_next()` is the only mutator: an anonymous lore-log pickup calls it with no id and it grants the lowest-`sequence` entry not yet collected, so the story reads in catalogue order regardless of where in the world it was found. Read via `is_collected` / `collected_ids` / `all_ids` (catalogue order, unfiltered — the ESC menu's Lore Logs reader below is its only caller) / `get_entry` / `total_count`. Emits `log_collected(id)`. Validates on load like `ShipModuleState`/`UpgradeState`: an id in the save file with no matching catalogue entry is `push_warning`ed and dropped. Information logs (one-time, non-persisted) never touch this store. |
| `PickupState` | `global/autoloads/pickup_state.gd` | Which `StringName` `persistent_id`s have ever been collected, independent of any physical node. Persists to `user://pickup_state.cfg`, same `ConfigFile` shape as `LogState`. | `mark_collected(id)` (idempotent) is the only mutator, called from `PickupBase._on_body_entered()` when a collected pickup's `persistent_id` is non-empty; `has_collected(id)` gates the same handler so a respawned pickup (e.g. an assault mission restart, which reloads the scene) does not re-grant an id already collected. A pickup that leaves `persistent_id` at its default `&""` (every pickup shipped today) never touches this store and keeps respawning every scene load. |
| `SettingsState` | `global/autoloads/settings_state.gd` | Player settings, one `ConfigFile` (`user://settings.cfg`). Also `difficulty` (section `gameplay`, `&"easy"` / `&"normal"` / `&"hard"` / `&"very_hard"`, default normal; `get_difficulty()`, `set_difficulty()`, `difficulty_changed(value: StringName)`; read through `EnemyDifficulty.current()` in `global/enemy_ai/enemy_difficulty.gd`, whose Engine-metadata override the GUT pre-run hook `tests/hooks/pre_run_difficulty.gd` (named by `res://.gutconfig.json`) pins to Normal for every test run). First key: `open_space_scheme` (`&"mouse"` / `&"keys"`, default `&"mouse"`), re-validated against `SCHEMES` on load with a fallback to the default. Named `SettingsState`, not `ControlsState`, so a future setting (e.g. mouse sensitivity) lands as another key here rather than a second autoload. | `set_open_space_scheme(scheme)` validates, saves and emits `open_space_scheme_changed(scheme: StringName)` — but only on an actual change, so a redundant set neither writes to disk nor re-seeds a live `ShipTurnController` mid-flight. `OpenSpacePlayerShip._ready()` seeds its `ShipTurnController.scheme` from `get_open_space_scheme()` and connects the signal to re-seed it live, without a scene reload. The player changes it from the ESC menu's **Settings** panel (`SettingsPanel`, below) — the store's only writer outside tests. |

## 4. Shared systems (`global/systems/`)

### `event_bus.gd` — `EventBus`
Autoload signal hub for decoupling gameplay from UI. Declares typed signals only (no logic): player health/overheat/weapon/rocket/death, ability activate/deselect, mission wave/complete/failed, and scoring (`score_changed`, `combo_changed`, `score_event`, `skill_challenge_completed`, `enemy_spawned_orphan`, `boss_escort_spawned(escort, boss)` — a boss escort, never paired with the orphan signal; Phase 11 t2). Subscribe here instead of `get_nodes_in_group()`.

### `camera_shake.gd` — `CameraShake`
Trauma-model screen shake (Eiserloh). Systems call `CameraShake.add(amount)` to inject trauma in `[0,1]` (saturating); trauma decays at `_DECAY = 1.5`/s. The visible offset is quadratic — `get_offset()` returns a random vector scaled by `trauma² * _MAX_OFFSET (8.0 px)`. Cameras add this to their own offset each frame.

### `camera_director.gd` — `CameraDirector`
Owns a `Camera2D` (default sibling at `camera_path = ".."`) and arbitrates competing zoom/offset drivers. Systems call `set_effect(name, zoom, offset, priority)`; each frame the highest-priority effect wins and the director blends toward it (`blend_speed = 6.0`) so hand-offs don't pop, then composes `CameraShake.get_offset()` on top. If an external animator writes `camera.zoom` directly (e.g. the pause menu tween), the director detects the mismatch, resyncs, and yields that frame.

### `background_controller.gd` — `BackgroundController`
Abstract base for level background renderers. Subclasses must override `transition_to(phase: BackgroundPhase, duration)` to tween toward a `BackgroundPhase` snapshot. Optional overrides `set_scroll_multiplier(m)` and `set_throttle_scroll(m)` (default no-ops) let dash panels / race throttle speed up scrolling. `LevelDirector` calls these per section.

### `aim_cursor.gd` — `AimCursor`
Static-only helper (`RefCounted`, never instantiated) that swaps the OS mouse arrow for a procedurally-drawn 32×32 crosshair via `Input.set_custom_mouse_cursor()` — a hardware cursor rather than a `_draw()`-based one, since a software cursor adds a frame of input latency the engine docs call out by name. `build_image(size, color)` is a pure `Image` builder (four ticks around a transparent centre gap); `apply()`/`restore()` wrap the sticky, process-global `Input` call, and `is_applied()` is the read-back seam tests use since `Input`'s cursor state itself cannot be queried. Currently owned by `OpenSpacePlayerShip` — see [open_space.md](open_space.md) §3.2.6 — but lives here rather than beside the ship because nothing about it is open-space-specific.

## 5. Integration recipes — "How to add X to an entity"

> Entities compose behaviour by adding child nodes and wiring signals. The canonical wiring of all of this for the player is `PlayerBase` (`global/entities/player_base.gd`); generic ships use `DamageReaction` instead. Verify the API of each component (linked file) before copying a snippet.

> **Not every component lives here.** Two of the open-space ship's children are deliberately kept beside it in `open_space/scenes/entities/player/` rather than in `global/components/`, because they are open-space-only verbs and this project's mode isolation is structural: `ShipTurnController` (steering — [open_space.md](open_space.md) §3.2.1) and `BoostMeter` (the Shift boost's charge economy — §3.2.3). Both are resolved **by type** from `player_ship.gd::_ready()`. `class_name` still registers globally, so the placement is a signal of intent; the enforcement is `tests/integration/test_open_space_boost_wiring.gd`'s invariant cases over the assault and infiltration player scenes.

> **Every component in this section has a characterization test.** Before changing one, read its
> test — it is the fastest correct description of what the component actually does, including the
> edge cases the source does not spell out. Mapping: `Health` → `tests/unit/test_health_component.gd`,
> `TempHealth` → `test_temp_health_component.gd`, `HitBox`/`HurtBox` → `test_hitbox_hurtbox.gd`,
> `Shield` → `test_shield_component.gd`, `DamageReaction` → `test_damage_reaction.gd`,
> `DefenseProfile` → `test_defense_profile.gd`, `ContactProfile`/`ContactBlast` → `test_contact_profile.gd` (+ `tests/integration/test_contact_blast_damage.gd`, real player hurtbox and health), `AttackController` → `test_attack_controller.gd`,
> `ProjectileLifetime` → `test_projectile_lifetime.gd` (+ `tests/integration/test_enemy_bullet_lifetime.gd`
> for the `EnemyBullet` migration), `TargetInfo` → `test_target_info.gd`,
> `SquadController` → `test_squad_controller.gd` (+ `tests/integration/test_wave_squads.gd` for how
> Assault spawns get one), `AnchorIdle` → `test_anchor_idle.gd` (+ `test_encounter_tether.gd` for `EncounterTether` and `EnemyBrain.new_anchor_idle()` / `return_home()`), `EngagementBudget` →
> `test_engagement_budget.gd` (a level's timing is checked by layout lint L8 `clears_in_time`), `BurstClock` → `test_burst_clock.gd`, `DubinsPath` → `test_dubins_path.gd`, `StateLight` → `test_state_light.gd`, `Steering` → `test_steering.gd` (+ `test_context_avoidance.gd` for `context_avoid`),
> `Overheat` → `test_overheat_component.gd`, the state machine → `test_state_machine.gd`, and the
> whole `PlayerBase` damage chain → `tests/integration/test_player_damage_chain.gd`. The autoloads
> in §3–4 are covered by `tests/unit/test_<autoload>.gd`. See [`tests/README.md`](../../../tests/README.md).

### Health — `health_component.gd` (+ `temp_health_component.gd`)

Add a `Health` node (`class_name Health extends Node`) as a child named `HealthComponent`. Exports: `max_health: int = 100`, `current_health: int = 100`, `invincibility_frames_enabled: bool = false`, `invincibility_time_in_sec: float = 0.5`. API: `increase(amount)`, `decrease(amount)`, `set_health(v)`; signal `amount_changed(current_health: int)`, emitted by `set_health()` on **every** call including no-op ones, so handlers must tolerate repeats and must take one argument. `decrease()` is ignored while its internal invincibility timer is running (only when `invincibility_frames_enabled`); it also traces the hit to stdout, but only under `--verbose` (see the logging rule in [gdscript.md](../../standards/gdscript.md#10-performance)), and it does not require the component to have a parent.

`TempHealth` (`class_name TempHealth extends Node`, child named `TempHealthComponent`) is an optional buffer that drains *before* `Health`. `add_stack(base_health)` adds one stack of `base_health/2` HP (cap `MAX_STACKS = 5`); `take_damage(amount)` drains and returns the overflow that should hit `Health`. Signal `amount_changed(current, maximum)`.

Read-only properties `max_temp` (the cap, `MAX_STACKS * stack_hp`) and `stack_hp` (what one stack is worth, locked in by the first `add_stack`/`restore` and `0` before that). **Anything persisting the pool must save `stack_hp` and feed it back through `restore(current, saved_stack_hp)` — never recover it as `max_temp / MAX_STACKS`.** That division inverts an invariant the component is free to change, and truncates toward zero if it stops holding, silently handing the player back a smaller pool than they earned. `SessionState` does this correctly by binding the component into its `amount_changed` handler.

```gdscript
# Manual damage routing (TempHealth in front of Health):
var overflow := temp_health.take_damage(damage)   # returns leftover
if overflow > 0:
    health.decrease(overflow)
```

### Hurtbox / Hitbox — `hurtbox_component.gd`, `hitbox_component.gd`

`HitBox` (`extends Area2D`) is the *attacker* side: exports `damage: int = 1` and `damage_type: DamageType` (`enum DamageType { LASER, ROCKET, CONTACT }`). Put it on bullets, rockets, and ramming bodies.

**Sparing a host (Phase 18).** `HitBox.exempt_host: Node` (not exported; null spares nobody) and `spares(node) -> bool`: true while
`exempt_host` is alive and `node` is it or lies under it. **The exemption lives on the hit box because the damage is dealt by the
target**: a projectile that only ignores the contact in its own handler flies through *and still hurts*. So both handlers read it:
`HurtBox._on_area_entered()` first, and the projectile's own. One user: `EnemyRocket.launch()` sets it to the launcher when that
answers the duck-typed `rockets_pass_through() -> bool` with true (the Heavy Gunship and the Carrier), and `reset()` clears it
(rockets are pooled). The rocket still hits every other enemy, and its blast still hurts the player. Gates
`tests/unit/test_hitbox_hurtbox.gd`, the "own rockets" rows of `tests/integration/test_enemy_rockets.gd` and the 60 s chases of
`test_heavy_gunship.gd`.

**Contact hitboxes are scene-authored, not code-built.** An entity that damages the player on
ramming contact — every assault enemy, `ally_fighter`, the asteroid family — authors a
`ContactHitBox` node directly in its `.tscn`: an `Area2D` running `hitbox_component.gd`
(`uid://deqgbl6m44nrj`), with a `CollisionShape2D` child whose `shape` references the **exact same
`SubResource` id** as the entity's body `CollisionShape2D` (Godot resolves a `SubResource` id to
one shared object per scene file, so this reproduces object-identity sharing, not a copy) and
whose `scale` is copied verbatim from the body node. `layer`/`mask`/`damage`/`damage_type` are
authored directly on the node; a script only overwrites `.damage` in `_ready()` when a
`*_config.tres` needs to override the scene's default (see `BaseEnemy.contact_hit_box` below).
Copying only the `Shape2D` and skipping the node's `scale` is how every code-built contact box in
the game used to end up smaller than its visible hull — the gunship rammed with an 18 px box
against a 41.5 px ship — which is why this is authored geometry now, not code. See
`assault/scenes/hazards/big_asteroid/big_asteroid.tscn` for the pattern this was modelled on, and
`assault/scenes/enemies/bomber/bomber.tscn` for a `BaseEnemy` subclass's version.
`tests/integration/test_contact_hitbox_geometry.gd` sweeps every entity that has one and fails the
gate if a hitbox stops matching its body; the same file also asserts `damage_type` is authored as
`CONTACT` rather than the `HitBox` class default of `LASER`, since a ram is contact damage.

`BaseEnemy` exposes the node as `@onready var contact_hit_box: HitBox =
get_node_or_null("ContactHitBox") as HitBox` (nullable — `bonus_drone` authors none, which is its
"contact-harmless" behaviour). `AllyFighter` (not a `BaseEnemy`) does the same under its own
`_contact_hit_box`.

`HurtBox` (`extends Area2D`) is the *target* side. In `_ready()` it connects `area_entered`; when an overlapping area is a `HitBox` that passes the optional `accepted_damage_types` filter, it re-emits `received_damage(damage)` — unless its absorber took the hit (see *Enemy shields* below). Before either, a hit box that `spares()` this hurtbox's parent is ignored altogether (no filter, no absorber, no signal). Filtering by type is via the exported `accepted_damage_types: Array[HitBox.DamageType]` (empty = accept all).

Collision wiring: set the `HitBox`'s `collision_layer` to a "damage" layer and leave its mask empty; set the `HurtBox`'s `collision_mask` to scan that same layer. Only `Area2D`↔`Area2D` overlap is detected — `HurtBox` ignores non-`HitBox` areas. The damage path is **HitBox overlaps HurtBox → `HurtBox.received_damage` → your handler (or `DamageReaction`) → Shield/Health**.

Geometry: a `HurtBox` should **cover** the body `CollisionShape2D` the entity collides with. Armour and invulnerability are damage *rules* applied in the `received_damage` handler — deflect, flash, report 0 — never a shrunken or absent hurtbox, which leaves visible hull that swallows shots and reports nothing (it reads to the player as a broken gun, not as armour, and it silently disables the two systems that drive `received_damage` with no physics at all). `tests/integration/test_enemy_hurtbox_geometry.gd` sweeps every assault entity and fails the gate on a hurtbox that stops covering its body.

```gdscript
# On the target entity:
@onready var hurtbox: HurtBox = $HurtBox
func _ready() -> void:
    hurtbox.received_damage.connect(_on_hit)
func _on_hit(damage: int) -> void:
    health.decrease(damage)   # or route through DamageReaction (below)
```


### Armour that deflects bullets but breaks to rockets — `armor_query.gd`, `armor_plate.gd`

`ArmorQuery.deflects(area, hit_box)` is the one place a player projectile (`bullet.gd`, `homing_missile.gd`,
`warhead_missile.gd`, each through its kept `_hit_is_deflected` wrapper) asks whether the hurtbox it overlapped
refused the hit. **A new target that must deflect a shot without consuming it answers `is_armored()` or
`deflects_hit()`.** An armoured hull that covers its own parts depends on this: if crossing the hull used up the shot, the
parts, and so the boss, could not be killed.
The hurtbox's parent may answer `deflects_hit(hit_box: HitBox) -> bool` (hit-aware, tried first) or
the older hit-blind `is_armored() -> bool` (the retired space station's core implemented only this; the Carrier and the Space Fortress answer both and are
armoured for their whole life). Projectiles do not duck-type either method directly any more.

`ArmorPlate` (a `Node2D`, `HurtBox` layer `ENEMY_HURTBOX` / mask `PLAYER_ROCKETS | PLAYER_HITBOX` with **empty**
`accepted_damage_types`, plus `Health` and a `Sprite2D` named `Sprite`; built in `_ready()` if the scene omits them) is
the first reusable breakable part. It never connects `received_damage` (that carries no type): it classifies each
`HitBox` itself. `breaks_on(hb)` is true for `DamageType.ROCKET` or a projectile answering `is_high_impact()`
(`Bullet.is_high_impact()` returns `unlimited_pierce`, the player's Sniper Shot; a later heavy weapon opts in the same
way); a break applies `hb.damage` to the
plate's Health, anything else emits `deflected(hit_box)`. `deflects_hit(hb)` = "not alive, or not breakable". The
projectile's query and the plate's own `area_entered` have no defined order, so both go through one idempotent
`_resolve(hb)`: the first caller decides and applies damage, later callers read the recorded answer. A rocket is
therefore consumed by the plate it breaks whichever callback runs first, and a plate already broken consumes nothing
(the next rocket of a volley flies on to the next plate). Break = hurtbox closed deferred, sprite hidden, an
`ExplosionEffect`, `broken(plate)`, `queue_free()`. Keep plates under a `Plates` node, never as direct children of the
entity root (the hurtbox-geometry gate). A target made of parts may also answer `homing_point(from: Vector2) ->
Vector2`; `homing_missile._fly_to_target` steers at it instead of `global_position`. Gated by
`tests/integration/test_armor_query.gd` (fixture: `tests/helpers/armored_fixture.gd`).

First shipped user: the **Ram Corvette** (`assault/scenes/enemies/ram_corvette/`, t16) — three plates over a hull whose
`deflects_hit` / `is_armored()` are true while any plate lives (every projectile passes the hull to reach a plate,
and `_on_received_damage` deflects the direct emitters), `homing_point` = nearest live plate, exposure deferred one
step after the last plate breaks. See its `ENEMY.md`; gated by `tests/integration/test_ram_corvette.gd`.

### Enemy shields — the `HurtBox` absorb hook and `enemy_shield.gd`

`HurtBox.received_damage(damage)` carries no hit and Godot orders `area_entered` callbacks undefined, so a
directional shield is decided **inside the hurtbox that owns the hit**, once per hit. `HurtBox` has one absorber slot:
`set_absorber(obj) -> bool` (false while another live absorber holds it, or for an object without `absorbs_hit`; a
freed holder's slot is free), `clear_absorber(obj)` (no-op unless `obj` holds it), `has_absorber()`. After the
`accepted_damage_types` filter, a live absorber answering duck-typed `absorbs_hit(hit_box: HitBox) -> bool` true makes
the hurtbox emit `hit_absorbed(hit_box)` **instead of** `received_damage`. With no absorber nothing changes (the
player's hurtbox, every plate, every existing enemy). Direct emitters (beam, nova, dash, shield overload, engine boost, enemy beams,
laser ray) call `received_damage.emit()` themselves and **bypass** shields, as they bypass plates.

The projectile is not told: the shielded target answers neither `deflects_hit` nor `is_armored` for the shield, so
`ArmorQuery` reports no deflection and the shot is **consumed** ("the shield eats bullets"; a pierce charge is spent;
the Sniper Shot passes on as through any target; a player rocket detonates). The player's ram contact hitbox is a
`HitBox` too, so a shield in its arc absorbs a ram contact.

`EnemyShield` (`Node2D`, a child of what it protects) is the absorber: `attach(hurt_box) -> bool`; the **host** is the
hurtbox's parent, so a shield on a part's own hurtbox (a local module) protects that part only. Exports (defaults =
Open Space projected values): `arc_deg` 110 (≥ 360 = bubble; read live, so it can widen while attached), `capacity` 40,
`regen_delay` 3.0 (restarted by every absorbed hit), `regen_seconds` 1.5 (empty → full, linear), `reboot_seconds` 4.0
(after a break; then refills from 0 at once), `turn_rate` 1.6 rad/s, `radius` 40, `sustain_mode` / `heartbeat` 0.3 /
`fade_seconds` 0.3. Methods: `face(world_dir)` (snap; initial facing `Vector2.DOWN`), `set_threat_point(world)` (the
arc turns toward that bearing at `turn_rate`), `sustain(threat_point)`, `absorbs_hit(hb)`, `points()`, `is_up()`,
`facing()`. Signals: `absorbed(hit_box, remaining)`, `broken()`, `restored()` (every refill to full), `lapsed()`.
A hit inside the arc costs its `damage`; **the breaking hit is absorbed whole**. **It never absorbs while its host
answers the hit-blind `is_armored() == true`** (an armoured Ram lets every shot through to its plates) and never asks
`deflects_hit` (an `ArmorPlate`'s damages the plate). A sustained shield that misses its heartbeat releases the slot at
once, fades, then frees. It draws a cyan arc in world angles and never writes `rotation`. **Limitation:** it does not
cover an `ArmorPlate`, which damages itself in its own `area_entered`. `BaseEnemy` does **not** adopt `DamageReaction`
(Phase 1 P-15, closed in Phase 5). Shipped shields: the Heavy Gunship's cannon (scene-authored), the Support Ship's projected
shield, the Shield Generator's bubbles and `ShieldSector`'s. Gated by
`tests/unit/test_hitbox_hurtbox.gd`, `tests/unit/test_enemy_shield.gd` (the component: arc, capacity, break, reboot,
regeneration, sustain / lapse, nothing absorbed while the host is armoured) and
`tests/integration/test_enemy_shield_hits.gd` (real bullets and player rockets against a shielded hurtbox, the
local-module fixture row, a beam bypassing it).
A shield **can** cover an `EnemyModule` (next section): a part takes damage through its own `received_damage`, after the absorber.

### Destructible parts of a large enemy — `enemy_module.gd`, `modular_hull.gd` (enemy rework phase 10)

A large enemy (the Ph10 Heavy Gunship and Carrier, the Ph11 / Ph12 bosses) is a host plus parts. Each part is an
`EnemyModule` (`Node2D`, group `&"enemy_parts"`) under a `Modules` `Node2D` of the host — never a direct child of the enemy root
(the hurtbox-geometry gate) — and the host carries one `ModularHull` (`Node`, named `ModularHull`) beside it:

```
MyHeavy (BaseEnemy)
├── HurtBox, Health, …           the hull (its own rule: vulnerable, or armoured = deflects_hit / is_armored true)
├── Modules (Node2D)
│   └── BatteryPort (EnemyModule)  module_id &"battery_port", role WEAPON, max_health, hull_share, intact / wreck texture
│       ├── Sprite (Sprite2D)      the wreck texture (or WRECK_TINT) goes here, never on the part node (the beam tints that)
│       ├── HurtBox (HurtBox)      one shape; the part writes layer 512 and, without a DefenseProfile, mask 1120
│       ├── Health                 written from max_health (created if absent; never read when max_health is 0)
│       ├── DefenseProfile         optional: applied to THIS hurtbox by the part (BaseEnemy applies only the root's)
│       ├── MountSlots             optional TurretMountSlots (built by ModularHull.build_mounts(), t3)
│       ├── HomingPoint (Marker2D) optional: homing_point()
│       ├── Light                  optional StateLight: OFF on destruction (the host's brain drives it while the part lives)
│       └── Shield                 optional EnemyShield the HOST attach()es to this part's HurtBox: it covers this part only
│                                  (the Heavy Gunship's cannon, Ph10 t5; the host frees it on module_destroyed)
└── ModularHull (Node)
```

- **Exports:** `module_id`, `role` (`enum Role { WEAPON, ENGINE, HANGAR, CORE, WEAK_POINT }`, append-only), `max_health` (default 100;
  **0 = indestructible**: damage is still reported and forwarded, never destroyed), `starts_vulnerable` (true), `hull_share` (0),
  `intact_texture`, `wreck_texture` (null → intact + `WRECK_TINT` `Color(0.35, 0.35, 0.4)` on `Sprite`), `damaged_ratio` (0.5).
- **API:** `is_destroyed()`, `is_vulnerable()`, `set_vulnerable(on)` (no-op on a wreck; defer it from inside a physics callback),
  `deflects_hit(hit_box)`, `is_armored()` (locked or wrecked), `destroy()`, `mounts()`, `attach_mount(mount)`,
  `visual_state()` (`enum VisualState { INTACT, DAMAGED, WRECK }`), `homing_point()`; vars `sprite`, `hurt_box`, `health`,
  `defense_profile`. Signals `damaged(module, amount)`, `destroyed(module)`, `deflected(module)`, `vulnerability_changed(module, vulnerable)`.
- **The hit rule.** A projectile asks `deflects_hit` through `ArmorQuery`; one cached decision per HitBox (the `ArmorPlate` shape):
  deflect for a wreck from an earlier physics frame, a locked part or a refused damage type, else consume — so the **killing shot
  is consumed** under either callback order. Damage comes **only** through the part's `HurtBox.received_damage` (after its type
  filter and absorber, so a local `EnemyShield` works). A locked part ignores every damage and emits `deflected` (white ping): the
  only guard against the direct emitters (beam, nova, level `LaserRay`), which skip both hurtbox filters — a LASER-only part is
  still hurt by the nova. `deflected` fires once per refused hit (the vulnerability check, or the type filter via the part's own
  `area_entered`). `is_armored()` is read only by `EnemyShield`, so a shield on a locked part absorbs nothing.
- **Destruction = wreckage that stays:** once; out of `enemy_parts`; hurtbox `monitoring` / `monitorable` / shapes off (deferred);
  mounts `power_down()`; wreck sprite; light off; `Sparks` stop; an `ExplosionEffect` into the **host's parent**; `destroyed`. The node
  stays until its host is freed. It blocks nothing (the
  cover a dead **capital** ship leaves is separate: the capital wreck pieces, Phase 19).
- **DAMAGED** reuses `LowHealthSmoke` (a child `Sparks` at `threshold = damaged_ratio`), so the look and `visual_state()` share one rule.
- **`ModularHull`** collects the direct `EnemyModule` children of `Modules` (tree order), forwards `roundi(amount × hull_share)` to
  the host's `Health` child in the same call as the hit, re-emits `module_damaged(module, amount)` / `module_destroyed(module)`,
  and answers `modules()`, `module(id)`, `live(role)`, `destroyed_count(roles)` (empty = any role), `mounts_of(id)`. `build_mounts(host, rng, owner_group,
  telegraph_gate := Callable(), first_index := 0) -> int` (t3) builds every part's `MountSlots` through `TurretMountBuilder` with one running pool index (pools are
  host root children named `<spec>_<index>`), `attach_mount()`s each so it powers down with its part, and returns the next free index. It holds no
  gameplay rule of any heavy (the Ph18 seam).
- **Who reaches a part:** player bullets and rockets (through the host's geometry rule), the player's mining beam and Plasma Nova
  (both also target group `enemy_parts`; the nova map-wide) and a level `LaserRay` (layer 512, 9999). **Enemy beams and rings**
  reach them through the ship (`EnergyHitScan.VICTIM_GROUPS` has no `enemy_parts`): an armoured capital ship answers
  `beam_hurt_boxes()` (Ph19 t17) and one crossed part takes the hit; a ship's own weapons never do. The Ram's plates are not parts.

Gated by `tests/integration/test_enemy_module.gd` (fixture `tests/helpers/fixture_modular_host.tscn`: an armoured root and parts
`Open` / `Locked` / `Laser`).

### Boss phase ladder — `boss/boss_phase.gd`, `boss/boss_phase_driver.gd` (enemy rework phase 11, t1)

A boss is built from `global/boss/` and `EnemyModule` parts, and launches escorts only through `BossReinforcements` (below).
Never call one a "station": Open Space has the "Fortuna Space Station".

A boss's phases are data, and the driver that walks them applies nothing (IDEAS §25).

- **`BossPhase`** (flat `Resource`, authored as sub-resources of the driver, never written at runtime): `phase_id`, `Trigger { START,
  PARTS_DESTROYED, HEALTH_AT_OR_BELOW }`, `module_ids` (else `roles`, else any part) + `count`, `health_module` (empty = the host root) +
  `health_ratio`, and `changes`, bit flags `Change { MOVEMENT, ATTACKS, VULNERABLE, ARENA, REINFORCEMENTS, VISUALS }` (append-only).
- **`ShieldSector`** (RefCounted, `shield_sector.gd`; t15): `ShieldSector.new(generator, protected, params)` builds one 360° `EnemyShield` (child of the part, attached to its
  `HurtBox`, `sustain_mode` false, radius = hurtbox circle radius or rectangle half-diagonal + `radius_pad`) per live protected `EnemyModule`; a part whose
  absorber slot is taken is skipped, never displaced. The generator's `destroyed` detaches and frees every bubble in the same call (`is_exposed()` true for
  good); a protected part's death frees its own only. The generator's `Light` shows `StateLight.State.SHIELDED` (cyan, appended) while it lives.
  **Without a generator (Phase 18 t5):** `ShieldSector.new(null, parts, params, true)` (`standalone`) builds the same bubbles and touches no light; the host ends them with `collapse()`, which is what a generator's death
  calls. The Carrier's engines and hangars use it (`Carrier.part_shield()`).
  `shield_of(id)`, `shields()`, `generator()`, `protected_ids()`. A locked part's bubble absorbs nothing (`EnemyShield` reads `is_armored()`). Gate
  `tests/integration/test_shield_sector.gd`.
- **`BossPhaseDriver.own_phase(id)`** returns a private, writable copy of one phase (the scene's sub-resource is shared by every instance and never written), so a host applies its config **before** `bind()` (null for an unknown id or after `bind()`): the Space Fortress (`shields_exposed_battery_losses`, `critical_core_ratio`), the Dreadnought (`critical_core_ratio`), the Carrier (`underway_count`, `core_exposure_count`, `overload_ratio`) and the Heavy Gunship (`overheat_ratio`, `emergency_ratio`).
- **`BossPhaseDriver`** (Node `PhaseDriver`, a host root child): `bind(hull, host_health)` enters phase 0 and listens to the hull's
  `module_destroyed` / `module_damaged` and to `Health.amount_changed` of the host and of every part a HEALTH rule names. `evaluate()` enters
  each **next** phase whose condition holds, in order, one `phase_entered(index, phase_id)` each (one hit satisfying two rules enters both
  inside the same call). One way: a repair never steps back and a later phase never jumps its predecessor. A HEALTH rule holds at
  `current <= ratio × max` (+ 1e-6 slack, so 0.29 × 100 enters at 29). `current_index()`, `current_id()`, `has_reached(id)`, `phase(i)`.
  `validate(hull := null)` returns the authoring errors: no phases, index 0 not START, a later START, a duplicate id, a non-START phase
  changing fewer than two aspects, `count` < 1 or above the parts it can count, an id the hull lacks, a ratio outside (0, 1).
- **The host listens to `phase_entered` and changes itself**; its `phase_snapshot()` (every host above has one, with the same six keys) must show every declared change in the hub; where a phase cannot change something (the Carrier's crossing, a route) at least two aspects still must.

Gated by `tests/unit/test_boss_phase_driver.gd` and the intent gate `tests/integration/test_boss_phase_rules.gd`, which validates every scene
under `assault/` / `open_space/` holding a `BossPhaseDriver`: the Space Fortress, the Carrier and the Heavy Gunship (one driver each) and the Dreadnought (two). All five ladders' rungs are also reached by damage in both modes (the `phases` spec of `test_mode_compatibility.gd`, `tests/helpers/mode_specs.gd`).

**A heavy can use it too (Phase 18).** The Heavy Gunship is no boss: its three rungs (`controlled`, then two on hull health) sit on the driver so that one ladder serves Open Space, Assault and a route (where its brain, suspended, cannot read the bar). Its brain calls `evaluate()` on its tick as well, for a health write that emits nothing.

**A boss may run several tracks (Phase 12).** When the destruction order is free one ordered ladder cannot express it, so a host carries **two or more ordinary `BossPhaseDriver` nodes** (no driver change): the Dreadnought's `PhaseDriver` (`hunting` → `critical`) and `EngineDriver` (`twin_engines` → `listing` → `crippled`). The host connects each `phase_entered` with its track bound and forwards `(track, phase_id)` to its brain; `test_boss_phase_rules.gd` sweeps every driver in a scene and `BossReinforcements` binds exactly one (the hull track). `ReinforcementBay.Trigger.ON_OWN_DESTROYED` (see *Boss reinforcements*) and the **per-part mount gate** are the other Phase 12 additions to the shared boss machinery, both opt-in (every earlier boss is bit-identical): after `ModularHull.build_mounts()` the host rebinds `mount.telegraph_gate = brain.attack_gate_for.bind(part_id)` on each WEAPON part's mounts, so the gate knows which part asks and a side counts once. New mount variants `MISSILE_FAN` (9, `RocketBatteryMount.fan_count` / `fan_spread_deg`) and `TORPEDO_TUBE` (10, `TorpedoTubeMount`, an `EnemyOrdnance` energy torpedo) are in [assault.md](assault.md); `HazardField.damage_exempt_group` / `Hazards.pulse_damage(..., exempt_group)` let a hazard burn everything but its owner set (the Dreadnought's `EngineWake`, `assault/scenes/hazards/engine_wake/`).

### Boss reinforcements — `boss/reinforcement_bay.gd`, `boss/boss_reinforcements.gd`, `boss/escort_container.gd` (enemy rework phase 11, t2)

Defenders launch from specific parts, so destroying a part changes what the player fights next (IDEAS §10, §26).

- **`ReinforcementBay`** (Node2D `Bay`, a child of the launching `EnemyModule`; optional `Marker2D` `Mouth`): data only. `bay_id`,
  `Trigger { PERIODIC, ON_SECTOR_LOSS, ON_PHASE, ON_OWN_DESTROYED }` (append-only; ON_OWN_DESTROYED, Phase 12 t2: an activated bay whose own part is destroyed runs one door cycle on the wreck, launches `count` once from its `Mouth`, then dies; one chance, no retry), `payload_scene` / `assault_payload_scene` (null = the first), `count` 2,
  `assault_count` / `assault_period` (−1 = `count` / `period`; `count_for(assault)`, `period_for(assault)`), `period` 12.0 / `first_delay` 3.0 (PERIODIC), `active_from_phase` (empty = from the start), `watch_ids` (ON_SECTOR_LOSS), `on_phase`,
  `door_seconds` 0.8, `open_hold_seconds` 0.0, `opens_part` (the part hittable only while its doors are open), `assault_launch_limit` −1, `config_overrides` (`{}`: config fields written on each escort's private config copy before it enters the tree, the WaveManager spawn-override idiom; never the shared `.tres`).
  `part()`, `mouth_position()`, `launch_direction()` (host centre → mouth).
  **Assault routes (Phase 15 t18):** `assault_routes: Array[EnemyRoute]` (relative to the `Mouth`), compiled in `_ready()` from `RouteLaunchPath` children named `AssaultRoute<N>`
  (`LayoutCompiler.route_from_path()`, no `.tres`; stops and cues as the layout's marker children); `route_for(i)` = route `i mod n`, `mirrored(0.0)` when the mouth lies left of the host's
  centre. In Assault a bay with routes gives each escort a `RouteFollower` (origin = the mouth, brain suspended, no `start_engaged`, no outward boost) seeded
  `hash([hash([hash([boss Brain.rng_seed, bay index]), launch index]), escort index])` (never 0, no `_rng` draw; `boss_reinforcements.gd` writes the forwarding rule out and names neither `WaveManager`
  nor a wave class). Empty (default; every Open Space launch, the fortress hangar, every Dreadnought bay) = today's `start_engaged` launch bit for bit. Gate `tests/integration/test_boss_escort_routes.gd`.
- **`BossReinforcements`** (RefCounted, built by the host, ticked by its brain): `new(host, hull, driver, rng, owner_group, live_cap,
  boost_speed, boost_seconds)`; `tick(delta, active)` is the only clock (`active` false freezes PERIODIC clocks, puts a launch mid-OPENING back
  in its queue and closes open doors). Door cycle CLOSED → OPENING (`door_seconds`, part `Light` CHARGING, `opens_part` → vulnerable) →
  LAUNCH → OPEN (`open_hold_seconds`) → CLOSED (light back to the state it had at OPENING). A bay whose part is destroyed is dead (queue
  dropped, a launch mid-OPENING never comes out). Cap: `min(count, live_cap − live_count())`; no room → skipped and counted. Assault →
  `assault_payload_scene` and `assault_launch_limit`. `surge(bay_id, count) -> int` (the count queued, 0 for a dead or unknown bay or a breaching one), `activated_bay_ids()` (sorted; a dead bay stays), `escorts()` (the escort container's live `BaseEnemy`s, the one
  source of truth), `scuttle_all()` (`health.set_health(0)` on each), `live_count()`, `bay_ids()`, `launches()`, `skipped()`, `pending()`,
  `door_open()`, `door()`, `is_breaching()` (true from an ON_OWN_DESTROYED part's loss until its one launch ran or was refused), `is_dead()` (false while breaching); signals `launched(bay_id, escorts)`, `door_changed(bay_id, open)`. Each escort: seeded
  (`Brain.rng_seed`, non-zero), `start_engaged`, one `SquadController` per payload scene for the object's life, spread at the mouth, collision
  exceptions both ways, added to the escort container, owner group, `mover.boost` outward, `EventBus.boss_escort_spawned(escort, boss)`.
  **Never writes `counts_toward_wave_clear` / `counts_as_escape`** and never emits `enemy_spawned_orphan`.
- **Hangar options (Phase 18 t1), all opt-in; only the Carrier's hangars use them (t2, `CarrierHangars`, [ENEMY.md](../../../assault/scenes/enemies/carrier/ENEMY.md) → *Hangars*).** On the bay: `live_cap` −1 (its own cap beside
  the total one), `wait_for_room` (PERIODIC: the clock never queues; the bay opens once `due` is reached **and** there is room, so a full bay keeps
  its doors shut; every launch opening sets `due = clock + period`), `finish_cycle` (going inactive lets a door cycle under way run out),
  `outward_from_part` (`launch_direction()` = part centre → mouth), `loss_count` (each lost part among `watch_ids` queues one launch of that many, on
  a bay of any trigger; one `Bay` per part stays the rule). On the launcher: `set_tempo(period_scale, cap_bonus)`, `pull_forward() -> StringName`,
  `cue_launch(bay_id, count, spacing, make_child) -> bool` / `seal_cue_bays()` / `is_cue_cycle()` (a level route's launch: runs while inactive, ignores
  caps, `due`, the Assault limit, the payload and the rng; refused only for an unknown or dead bay, a count ≤ 0 or doors that are not CLOSED, never for a
  queued launch; a child gets the container, exceptions, owner group and signals, not seed, squad, boost, `start_engaged` or `config_overrides`),
  `hold_open()` (test hook), `children_of()`, `door_progress()`, `clock()`, `due()`. **A queued launch (surge, loss) without room is skipped on a waiting
  bay too**, and `due` does not move.
- **`EscortContainer`** (static): `ensure(host)` creates (lazily) a `Node2D` `<host name>Escorts` sibling of the host (group `&"boss_escorts"`,
  meta `boss`), freed on the host's `tree_exiting`; `of(host)`; `linger(host, seconds)` (opt-in, Phase 18 t1) frees it that long after the host instead
  (a `Timer` node in the container), for a boss that frees itself on the tick it dies. `LevelDirector` keeps counting the enemy container's children, so an
  `ENEMIES_CLEARED` section waits on the boss, its bullets and this one container. Escort pools resolve their container as the nearest
  `BulletPool.CONTAINER_GROUP` ancestor (`ensure()` joins the group), so escort bullets live and die there too.
- **Scoring:** `ScoreTracker._on_boss_escort_spawned` pays an escort kill `floor(score_value × combo)` and the combo step, nothing else (no
  wave tally, no escape penalty) and nothing once the boss is freed or `is_dying()` (duck-typed).

Gated by `tests/integration/test_boss_reinforcements.gd` (fixture `tests/helpers/fixture_boss_host.tscn`: a `Hangar` PERIODIC bay with
`opens_part`, a `Sector` ON_SECTOR_LOSS bay watching `WatchA` / `WatchB`, and `Other`).

### Capital-ship ram — `boss/ram_cycle.gd`, `boss/ram_lane.gd` (enemy rework phase 12 t10, shared since phase 18 t8)

One fair ram for every capital ship. The Dreadnought flies it in `critical` (it was cut out of `DreadnoughtBrain` with no behaviour change), the Carrier in `overload`, Open Space only (Phase 18 t10).

- **`RamCycle`** (RefCounted, built by the brain): `Step { IDLE, LINE_UP, WIND_UP, CHARGE, RECOVER }` (append-only), `step_changed(step)`.
  `new(params, mover, lane, contact_box, hull_size)`; `begin(pos, heading)`; `tick(delta, pos, heading, target, turn, length_limit, clamp_dir)` once per owner tick
  (its only clock) returns the heading to fly; `cancel()` when the brain stops being ticked (EMP, death, a lost engine).
  LINE_UP turns the nose onto the led aim (not aimed at `line_up_cap`: an abort). WIND_UP shows the lane, tracks for `track_fraction`, then **freezes** the line for good.
  CHARGE is one `mover.boost` of a whole number of ticks to a fixed end point, contact damage `damage` meanwhile. RECOVER is only a clock.
- **The cycle owns** the aim, the clocks, the freeze, the lane, the boost and the contact damage. **The brain owns** when to begin and the cooldowns, its turning (`turn`), its speed in
  every step but CHARGE, its lights, and its own movement `Phase`, set from `step_changed`.
- **`RamCycle.Params`** has no defaults: fill every field from the ship's config before `new()` (it is read once). `min_length` above 0 calls off a shorter charge at the freeze.
- `length_limit(pos, dir)` is the ship's boundary, measured from where the line froze: a crawl afterwards never lengthens the charge. `clamp_dir(v)` returns a unit direction (the
  Dreadnought's Assault dive cone). An invalid `Callable()` means no boundary / any direction.
- `line_frozen()`, `aim_point()`, `charge_dir()` / `charge_point()` / `charge_length()` / `charge_limit()` keep their last values after the cycle ends; ask `step()` too.
- **`RamLane`** (Node2D, a child of the hull): the drawn warning, the hull's beam wide from the bow, as long as the charge. No collision; the hull's contact box hurts.

- **The mover decides how a charge ends.** `RamCycle` only lets the boost run out. The Dreadnought's mover has no limits, so it stops at once; one with a `braking` limit coasts on
  (560 px/s at the Carrier's 40 px/s²: 3.9 km). `CarrierBrain._on_ram_step()` calls `mover.halt()` on every step but CHARGE, which also keeps the frozen lane still.

Gated by `tests/unit/test_ram_cycle.gd` (a bare rig), `tests/integration/test_dreadnought_ram.gd` and `tests/integration/test_carrier_ram.gd`.

### Capital-ship exhaust trail — `boss/wake_trail.gd` (enemy rework phase 12 t9, shared since phase 18 t9)

The burning puffs behind a capital ship's engines. The Dreadnought lays it (it was cut out of `DreadnoughtBrain` with no behaviour change), and the overloaded Carrier (Phase 18 t10), whose **root** ticks it, also from `route_tick()`, because a route
never ticks a brain.

- **`WakeTrail`** (RefCounted, built by the ship): `new(tree_host, points, spacing, max_live, owner_group)`; `tick()` once per owner tick while the engines burn
  (its only clock), `reset()` on every tick they do not (the next `tick()` starts a fresh spacing). `set_factors(radius_factor, life_factor)` applies to later puffs.
- `points` is id -> `Callable` returning that engine's live exhaust `Node2D`, or null once it is a wreck (a dead engine stops at once and is forgotten). Make them from
  methods, not lambdas.
- Every `spacing` px a point travels, one `engine_wake.tscn` puff ([HAZARD.md](../../../assault/scenes/hazards/engine_wake/HAZARD.md)) goes deferred into
  `Hazards.container()`; with no container, or `max_live` of this trail's own puffs alive, the slot is skipped. `spawned()` / `skipped()` / `live()`. Puffs never hurt or
  steer `owner_group`.
- **The owner** decides when the engines burn, the factors, and which parts are engines.

Gated by `tests/unit/test_wake_trail.gd` (a bare rig) and `tests/integration/test_dreadnought_wake.gd`; the Carrier's in `test_carrier_phases.gd`.

### CollisionLayers — `global/physics/collision_layers.gd`

`CollisionLayers` (`class_name CollisionLayers extends RefCounted`, constants only) names every
physics layer bit the project uses, mirroring `project.godot [layer_names]` exactly: one constant
per named `2d_physics/layer_N`, equal to `1 << (N - 1)`. Layer numbers and every scene's authored
`collision_layer`/`collision_mask` values are unchanged — this only gives code a name to write
instead of a magic number.

| Constant | Value | `project.godot` name |
|---|---|---|
| `ENVIRONMENT` | 1 | `environment` |
| `ENVIRONMENT_INTERACTABLE` | 2 | `environment_interactable` |
| `ENVIRONMENT_PLAYER` | 4 | `environment_player` (typo `environemnt_player` fixed) |
| `PICKUPS` | 16 | `pickups` |
| `PLAYER_ROCKETS` | 32 | `player_rockets` |
| `PLAYER_HITBOX` | 64 | `player_hitbox` |
| `PLAYER_HURTBOX` | 128 | `player_hurtbox` |
| `ENEMY_HITBOX` | 256 | `enemy_hitbox` |
| `ENEMY_HURTBOX` | 512 | `enemy_hurtbox` |
| `HAZARD_CONTACT` | 1024 | `hazard_contact` |

Bit 4 (value 8) is deliberately unnamed and unused; no layer is allocated until something uses it
(e.g. `area_control`, 2048, planned for the gravity-well phase). `tests/integration/
test_collision_layer_names.gd` sweeps every `.tscn`/`.tres` outside `addons/` for a
`collision_layer`/`collision_mask` value and fails the gate if any set bit has no name in
`project.godot`, and separately asserts every named layer has a matching `CollisionLayers`
constant of the right value.

### DefenseProfile — `defense_profile.gd`

`DefenseProfile` (`class_name DefenseProfile extends Node`) is per-instance data for what a
`HurtBox` accepts, replacing a hardcoded mask assignment. A `Node`, not a `Resource`, because
armour state is runtime state that must be per-instance — a shared `Resource` would leak one
instance's changed flags to every instance using it, the same trap `ShipConfig.privatise()`
exists to avoid.

Exports `accepts_player_bullets` / `accepts_player_rockets` / `accepts_environment` /
`accepts_hazard_contact` (all default `true`) and `accepted_damage_types: Array[HitBox.DamageType]`
(default empty = accept all). `mask()` folds the four flags into a `CollisionLayers` bitmask (all
four true = 1121: `PLAYER_HITBOX | PLAYER_ROCKETS | ENVIRONMENT | HAZARD_CONTACT`). `apply_to(hurt_box)`
writes `mask()` and `accepted_damage_types` onto a `HurtBox`.

`BaseEnemy._ready()` resolves a `DefenseProfile` child by type if the scene authored one (no shipped
scene does today), otherwise creates a default one on the fly (mask 1121, so no scene needs editing)
and exposes it as `defense_profile`. **Armour is never a narrowed mask**: an armoured enemy keeps the
default 1121 and refuses damage in `_on_received_damage` (`RamCorvette`, `Carrier`, `SpaceFortress`; see
`ArmorPlate` / `ArmorQuery`). An `EnemyModule` part (not a `BaseEnemy`) writes its own hurtbox layer and mask (1120) through
the same `CollisionLayers` constants rather than using a profile, since it has nothing to
resolve one for it.

### ContactProfile and ContactBlast — `contact_profile.gd`, `contact_blast.gd`

`ContactProfile` (`class_name ContactProfile extends Node`) is the offensive twin of `DefenseProfile`:
per-instance data for what **touching** an enemy does. `BaseEnemy._ready()` resolves a scene-authored one by
type, otherwise creates a default, exposes it as `contact_profile`, and calls
`setup(self, contact_hit_box, health)` (the hitbox may be null — the Bonus Drone has none).

| `mode` | `ContactHitBox` | On a registered touch |
|---|---|---|
| `NONE` | disabled | nothing |
| `COLLISION` (default) | **never touched** — every legacy enemy keeps its hitbox exactly as authored | `contact_made(area)` |
| `RAMMING` | on only while armed | `contact_made(area)` |
| `EXPLOSIVE` | on only while armed | `contact_made(area)`, then `detonate()` |
| `ARMOR` | on from `setup()`, armable | `contact_made(area)`; never detonates, never harms its owner; with `shove_speed > 0` also duck-typed `apply_knockback(dir * shove_speed)` on the touched hurtbox's parent (`OpenSpacePlayerShip` adds to `velocity`; `PlayerFighter` uses the base shove) |

- **The `ARMOR` shove** goes into the Open Space ship's `velocity`. Never send it through `apply_knockback_motion()`
  there: that clamps the ship to the Assault bounds.
- **Damage is always the hitbox's own `damage`** (`config.collision_damage`); "ramming only hurts while
  committed" is full damage while armed and none at rest.
- `set_armed(bool)` (RAMMING / EXPLOSIVE / ARMOR only; a no-op otherwise) toggles `monitorable` + `monitoring` with
  `set_deferred`, so it is legal from a physics callback. Arming while already overlapping the player registers
  exactly one hit (pinned engine behaviour). `BaseEnemy.suspend_ai()` arms the profile, so a route-driven enemy hurts
  on contact.
- EXPLOSIVE also detonates when the owner's `Health` (the one passed to `setup()`) reaches 0 **while armed**; dying
  unarmed never detonates. `detonate()` is idempotent and emits `detonated(position)` once.
- The blast is a `ContactBlast` (`extends HitBox`, layer 256, mask 0, CONTACT damage, circle of `blast_radius`) built
  by `ContactBlast.spawn(container, at, radius, damage, frames)` into the **owner's parent**, at the owner's global
  position, so it outlives the owner (same reason as `ExplosionEffect`). It parents itself through a deferred call
  on the blast (safe inside `area_entered`; frees itself if the container is gone first), stays live for
  `blast_frames` physics frames (default 3, clamped to ≥ 2 with an error) on its own counter — never
  `create_timer` — and then frees itself. The player's `HurtBox` (mask 1281) takes it like an enemy bullet.

```gdscript
# Scene-authored: add a ContactProfile child to the enemy's .tscn, then from the brain:
contact_profile.set_armed(true)     # entering the committed attack state
contact_profile.set_armed(false)    # leaving it
contact_profile.contact_made.connect(func(_a: Area2D) -> void: health.set_health(0))  # a drone that dies on impact
```

### SquadController — `squad_controller.gd`

`SquadController` (`class_name SquadController extends RefCounted`) is a **role board, not a
mover** — it holds `LEAD` / `FLANK_LEFT` / `FLANK_RIGHT` / `REAR` assignments for a group of
`Node2D` members and moves nothing itself, so it never touches the single-writer gate. It is
**event-driven**: roles are recomputed only inside `join()`, `leave()` and `release_lead()` —
there is no clock and no `_process`.

- `join(member)` / `leave(member)` (explicit and idempotent — route suspension calls `leave()`
  directly, same as a free) / `role_of(member)` / `members()`.
- **Assignment is a full recompute every time**, not an incremental fill: on any join/leave/
  release it re-sorts every current member by distance to `target_position_hint` (ties by join
  order) and reassigns LEAD/FLANK_LEFT/FLANK_RIGHT/REAR from scratch. LEAD always goes to
  whoever is currently closest — "the closest steals the token" is a **steady-state property**,
  not a one-time election. `release_lead(member)` is the one exception: it pins the releasing
  member to REAR for that call only, so a plain recompute cannot just re-elect the same member
  and stall the rotation.
- `update_target(position, heading)` is how members report `TargetInfo` to the board each tick
  (`target_position_hint` / `target_heading_hint`); left/right is the sign of
  `heading.cross(member_pos - position)`, falling back to the squad-centroid → target direction
  when the heading is zero.
- `claim_side(member, preferred: int)` / `release_side(member)` hand out one of four sectors
  (`Side.LEFT/RIGHT/FRONT/BACK`, relative to the target's heading) so two attackers don't
  converge on one point; if every sector is taken, the preferred one is shared. **`claim_side`
  and `role_changed` pass `Side`/`Role` as plain `int`, not the enum type** — Godot 4.6's static
  checker treats `SquadController.Side` named from outside the script as a different type from
  `Side` named from inside, so a caller passes `SquadController.Side.LEFT`-shaped values and
  compares/keys on the underlying int.
- `set_engaged(member, on)` / `is_engaged()` is shared *state*, not a message: it is how a whole
  hub squad wakes and returns together (§*AnchorIdle* below and
  [assault.md](assault.md) → *Enemy AI in Assault*). `attack_window_open` is set by the current
  LEAD entering its committed state so FLANKs know to start their own wind-up, and is cleared
  automatically whenever `_reassign()` changes who holds LEAD — not just on a clean end-of-burst.
- **Membership is weak** (a member that joins inside a tree is dropped by its own `tree_exiting`; while one that
  joined from outside any tree is on the board, every read also prunes `!is_instance_valid` entries — Ph12 t1, a
  bit-identical speed-up; the class doc names the two things that rule rests on) and **members hold the only
  strong reference to the board** — `join()` connects `member.tree_exiting -> leave(member)`, but
  that connection does not itself keep a `RefCounted` alive in this Godot version, so the board
  dies once every member drops its own reference. A caller that wants to keep a board across
  spawns (`WaveManager`, see [assault_levels.md](assault_levels.md) → *Spawning*) must store only a
  `WeakRef`.
- **Convergence fields (Ph3, `convergence_point` / `convergence_stage`).** Two plain data fields, *no clock*, for a pair
  of Gatlings that cross their streams: `convergence_point: Vector2` (`Vector2.INF` = unset) is the shared aim point
  the LEAD rewrites every tick while its window is open, and `convergence_stage: Dictionary` maps member → `0`
  answered / `1` ready / `2` stream done for the rendezvous. `_reassign()` clears both whenever the LEAD changes (the
  `attack_window_open` rule — the window and its point belong to the lead that opened them), and `leave()` erases only
  the leaving member's key. Brains read the *LEAD's intended side* through `members()` / `role_of()`; there is no
  further `SquadController` API.
- Brains read it through a duck-typed `actor.squad` property; `null` means "a squad of one".
  `EnemyBrain` itself gained nothing — this is entirely a brain-side convention.
- **Consumers:** the Swarm Drone (`swarm_drone_brain.gd`, Ph2), the Fighter (`fighter_brain.gd`, Ph3 t9) and the Gatling Interceptor (`gatling_interceptor_brain.gd`, Ph3 t11 — LEAD opens the window at SWING_IN, FLANKs answer from APPROACH / COOLDOWN / REPOSITION, the window closes on the *later* COOLDOWN). Each
  brain gives `attack_window_open` its own timing — the Fighter LEAD opens it on its RUN_IN entry and closes it on its
  own EXTEND entry, and FLANKs answer each window once; REARs fly dry passes in a slot between windows. Details beside
  each entity (`assault/scenes/enemies/fighter/ENEMY.md` → *Squad*). Every board role is recomputed by distance on
  every join/leave, so a brain must expect a role (and its station) to change after any death.

### AnchorIdle — `anchor_idle.gd`

`AnchorIdle` (`class_name AnchorIdle extends RefCounted`) is the **generic idle-around-an-anchor
→ combat handover** any brain can own — it decides *when* to fight, never *how to move*:

```
var state := anchor_idle.update(delta, actor.global_position, TargetInfo.player(tree))
# state is IDLE / NOTICING / COMBAT / RETURNING (int, same int-boundary reason as SquadController)
```

- **Two radii give hysteresis on purpose:** IDLE → NOTICING → COMBAT at `perceive_radius`;
  COMBAT only drops to RETURNING beyond the larger `lose_radius`, so a target drifting back and
  forth across `perceive_radius` alone never flips state. Construction rejects
  `perceive_radius >= lose_radius` (`push_error`, then `lose_radius = perceive_radius * 1.25`).
  RETURNING reaches IDLE within `home_radius` of `anchor` (the idle ring's own radius, not the
  anchor point) and re-enters NOTICING if the target comes back inside `perceive_radius`.
- `hold_combat` is an external reason to keep fighting (a squad mate is still engaged) — while
  true, COMBAT never drops to RETURNING regardless of distance. `force_notice()` moves IDLE or
  RETURNING straight to NOTICING (a squad mate perceived first).
- **The encounter lifecycle is opt-in (Phase 13 t2).** `EnemyBrain.new_anchor_idle(anchor, perceive, lose, notice, home)`
  builds the idle (every brain should call it instead of `AnchorIdle.new(...)`) and applies `EnemyBrain.tether` — an
  `EncounterTether` (`encounter_tether.gd`, plain fields, written by the encounter director before the first tick, never by a
  brain: `leash_radius`, `track_grace`, `search_seconds`, `reengage_notice_factor`, `engage_on_spawn`, `slot_index` /
  `slot_count`, `no_search_center` / `no_search_radius`; every default is off). **With no tether, or an all-default one, the
  machine is exactly the four transitions above** (tests/unit/test_anchor_idle.gd's differential row: 4000 ticks x 3 seeds
  against a reference model). `update()` still returns the four-state `State`; `lifecycle()` is the richer view,
  `Lifecycle { IDLE, NOTICING, VISIBLE, FAR, SEARCHING, REENGAGE, RETURNING, LEASHED, REGROUPING }` (append-only; SEARCHING, LEASHED
  and REGROUPING report RETURNING, REENGAGE reports NOTICING). Transitions, in order:
  1. **Leash first** (`leash_radius > 0`; NOTICING / COMBAT / SEARCHING / REENGAGE, actor beyond the leash from `anchor`) →
     LEASHED, overriding `hold_combat`. LEASHED ignores `perceive_radius` and `force_notice()` and ends **only within
     `home_radius`** of the anchor (→ IDLE): returning inside the leash circle is not home, which is the anti-flap rule.
  2. **Track grace, then search:** COMBAT, `hold_combat` false, target beyond `lose_radius`, not inbound → keep COMBAT (FAR) for
     `track_grace` s (re-entering `lose_radius` restarts it); then, with `search_seconds > 0` → SEARCHING at `last_known` (the
     target's position that tick, pulled onto 0.9 x leash when beyond it), else RETURNING. No target, or a target inside the
     no-search disc → straight to RETURNING.
  3. **SEARCHING:** target inside `perceive_radius` → REENGAGE (NOTICING for `notice_time x reengage_notice_factor`); after
     `search_seconds` → an ordinary RETURNING.
  4. RETURNING and IDLE as before, except IDLE with `hold_home` true (written only by `Encounter`'s unit leash) never notices.
  5. **REGROUPING (Phase 14 t7, plan §2.7):** `regroup(point, seconds)` (called only by `Encounter`, on `FORMATION_BROKEN`) turns a NOTICING / VISIBLE / FAR / REENGAGE member into a
     pulled-together RETURNING one: `regroup_point`, `is_regrouping()`, and `lifecycle()` reports **REGROUPING as its own value, never RETURNING** (the fighter's stored
     reaction slot survives exactly the interludes that are not IDLE / home-bound RETURNING / LEASHED). It is a no-op from IDLE, RETURNING, SEARCHING and LEASHED; it does not
     perceive (a player inside `perceive_radius` does not end it); `force_notice()` / `notify_damaged()` leave it alone; the leash still applies (beyond it → LEASHED, which clears
     it, as does `order_return()` and `force_combat()`); and it ends by its own clock (`seconds` of ticked time, 2.5 s from the encounter) into REENGAGE. `EnemyBrain.return_home()`
     flies `mover.regroup()` to `regroup_point` (this member's ring slot about it) while `is_regrouping()`; a committed phase (a ram's CHARGE, a burst) finishes first, as for any RETURNING.
     With no `regroup()` call the machine is exactly Phase 13's. `Encounter` lists REGROUPING in `_ENGAGED_LIFECYCLES` only (engaged, boost sensor running, never calm, never a unit-re-engage trigger)
     and calls `regroup(centroid of the live combat members, REGROUP_SECONDS)` on every live member with a leash on the tick it posts `FORMATION_BROKEN`; a bespoke member (no leash) is never ordered, and with
     `comms_enabled` false nothing breaks, so nothing regroups. Tests: `test_anchor_idle.gd` (REGROUPING rows), `test_encounter_tether.gd`, `test_encounter_lifecycle_brains.gd` (stub, scout + fighter + support, comms-off twin, ram, regrouping fighter).
  Calls: `force_notice()` (SEARCHING → REENGAGE; no-op while LEASHED), `force_combat()` (any state → COMBAT, an adopted
  engaged child), `engage_inbound()` (IDLE → NOTICING and COMBAT does not drop on `lose_radius` until the target first comes
  within it, or 20 s from the call), `order_return()` (any state but IDLE → LEASHED; the encounter calls it only on the tick another
  member *enters* LEASHED), `notify_damaged(actor_pos)` (SEARCHING / RETURNING / LEASHED → REENGAGE, but only with no leash or
  inside 0.75 x leash). `return_point()` is `last_known` while searching, else `anchor + Steering.ring_slot(slot_index,
  slot_count, slot_spacing)`; a plain-shape brain's RETURNING request is `EnemyBrain.return_home(idle, patrol_anchor, speed)`
  (no tether → `arrive(patrol_anchor)` as before, searching → `arrive(last_known)`, a ring of more than one →
  `EnemyMover.regroup()`). Open Space only (Assault never builds an `AnchorIdle`). All 17 brains build their idle through it; the 13 plain-shape families request RETURNING through `return_home()`.
- **Phase 13 movement primitives and threat (t1, t4).** `Steering.regroup(pos, vel, anchor, index, count, spacing, speed, decel)` arrives at `anchor + Steering.ring_slot(...)` (a ring of more than one, so a squad spreads instead of stacking; `EnemyMover.regroup()` wraps it, consumer `EnemyBrain.return_home()`); `Steering.lead_target(pos, target: TargetInfo, speed, t_min, t_max)` is the intercept point (`EnemyMover.lead_target()`; no migrated consumer, fighters keep `TargetInfo.aim_direction()`); `formation_slot` is Ph2's. `ShipConfig.threat_cost` (Scoring group, 0 = non-combatant) is the cost the encounter director's difficulty budget reads (table in `docs/enemy-roster.md`). Tests: `test_steering.gd`, `test_enemy_mover.gd`, `test_threat_cost.gd`.
- **It never snaps a velocity.** The handover is a state change only; the brain's own request and
  the mover's `acceleration`/`braking` produce the actual turn. Idle ticks are a squared-distance
  check only — no `TargetInfo` prediction, no squad query — so idling is cheap.
- **Assault skips it entirely:** a brain in a world with a provider (`EnemyWorld.arena(tree) !=
  null`) starts straight in combat, because the level has already decided the fight is on.
- The idle *motion* (the ring's drift, brakes, reversals, boosts) is the brain's own request, not
  `AnchorIdle`'s — see [assault.md](assault.md) → *Enemy AI in Assault* and each drone's
  `ENEMY.md` for the exact per-enemy shape.

### StateLight — `state_light.gd`

`StateLight` (`class_name StateLight extends Node2D`) is the **one small light** an enemy shows
to telegraph its own attack intent (IDEAS §21.1 — one gameplay light per state, never a recoloured
hull): `set_state(OFF | ARMED | CHARGING | COMMIT | VENTING | SHIELDED)` maps to invisible / red / yellow / white / orange / cyan
(`VENTING_COLOR`, `SHIELDED_COLOR`; the enum is append-only), and
`blink_once()` flashes CHARGING for `BLINK_SECONDS` then restores whatever state was active
before the call (used for a NOTICING beat, which is not a threat level of its own). Its texture is
a radial `GradientTexture2D` **built in code in `_ready()`**, 8×8 px, white fading to alpha 0 at
the edge — never scene-authored, so `test_entity_sprite_transparency.gd`'s `.tscn` sweep never
sees it; the state colour lives entirely in `modulate`, capped at `MAX_ALPHA = 0.85` so a
projectile stays the most vivid thing on screen. Brains resolve it duck-typed
(`actor.get_node_or_null("StateLight")`).

**Size.** The host light's `scale` is authored per scene by the hull's longest drawn side (used rect × sprite scale): up to 40 px →
1.0, up to 120 px → 1.5, above → 2.0. Part lights (`Modules/*/Light`) keep their own scale. Power Source, Bonus Drone, Support
Ship, Space Fortress and Dreadnought have no host light (glow / never attacks / projector and tether / their parts' lights);
the test's `NO_LIGHT` gives the reason. A new enemy owes `tests/integration/test_state_light_sizes.gd`.

**Seen.** A light must not lie under opaque art drawn after it, and a part's `Light` comes after its `MountSlots` (the gun heads are built
at runtime). The same file sweeps every scene under `assault/scenes/enemies/` for both (tree order, `z_index`, `show_behind_parent`).

**Red is honest.** A gun-driven brain lights ARMED for a mount that fires, or one that tracks or cools down with its last `can_fire`
(`DefenseTurretBrain`, `CarrierBrain` and `HeavyGunshipBrain` remember it per mount), so a blocked or held gun shows no red.

**The state language** (the rule, also in `state_light.gd`'s header):

| State | Colour | Means |
|---|---|---|
| ARMED | red | the threat is live |
| CHARGING | yellow | winding up |
| COMMIT | white | **the aim is frozen** ("locked on, move now"), shown from the tick the attack direction can no longer change |
| VENTING | orange | overheating, or a critical reactor (the Heavy Gunship's vents, the two bosses' `critical` core blink, the overloaded Carrier's core) |
| SHIELDED | cyan | sustaining a shield (a Space Fortress generator, the Dreadnought's generator, the Shield Generator) |
| OFF | invisible | destroyed, unpowered or harmless |

A hull is never tinted by state. A feint may only ever show CHARGING. A route dash (`RouteDash`) is COMMIT from its lock: a Ram for
the whole charge, a Swarm or Razor Drone for 0.15 s and then ARMED; the Ram brain turns white when its wind-up aim freezes, the
Carrier's final ram is white from that freeze to the end of the charge, the Dreadnought's engine lights turn white on the tick its ram line freezes, and a Swarm lunge starts white (0.12 s). A beam's own drawn line is its lock cue (its light stays yellow); the Fighter, Gatling and
Missile Corvette re-aim or fan while firing, so they go yellow → red and never white; baked cyan pixels on a sprite are cockpit
glass (a shield is always a ring, arc or bubble).

**Two exceptions** show white with no aim to freeze, and are left as they are: an explosive wreck's burning fuse blinks white /
yellow (`assault/scenes/hazards/wreck/wreck.gd`, "about to explode"), and the Hacker Frigate shows white for its whole 1.6 s
Hijack Pulse (`hacker_frigate_brain.gd`, `hacker_frigate_route_actions.gd`, "the pulse is out").

### AttackController — `attack_controller.gd` (extended for the enemy AI stack)

`AttackController` (`class_name AttackController extends Node`) drives an `AttackPatternResource`
on a timer; add it as a child of any ship with `pattern` and `bullet_pool` set. Two exports beyond
the original per-ship timer: `enabled: bool = true` is a **hold-fire switch** — while `false` the
fire-interval timer keeps running and wrapping, but the shot itself is withheld, so re-enabling
mid-interval never fires early or double-fires; `driven_by_brain: bool = false` hands the timer to
the owner — `_process` becomes a no-op and something else (an `EnemyBrain`) must call `tick(delta)`
itself, on the same clock as its own AI tick. Existing timer-driven users leave both at their
defaults and are unaffected. `fire_now()` fires immediately regardless of the timer's phase, for a
telegraphed shot the caller triggers directly — it ignores `enabled` and never touches the timer.

`aimed_attack_pattern.gd` and `gatling_attack_pattern.gd` both add `accuracy: float = 0.0` and aim
through `TargetInfo.player(ship.get_tree()).aim_direction(ship.global_position, bullet_speed,
accuracy)` instead of aiming straight at the player. `accuracy = 0.0` (every shipped pattern's
default) reproduces today's direct aim exactly; `1.0` aims at the full lead/intercept point. See
`TargetInfo.aim_direction` below.

Both patterns also carry `aim_point: Vector2 = Vector2.INF` — when finite (`.is_finite()`), the
shot aims there instead of querying `TargetInfo` (a squad's shared convergence point); a per-instance
`rng: RandomNumberGenerator = null` — `null` (every existing consumer) draws jitter from the global
`randf_range`, as before; and `AimedAttackPattern` gained `spread_angle: float = 0.0` (Gatling
already had it), so both patterns jitter the same way. Their non-aimed (`aim_at_player = false`)
branch is `Vector2.RIGHT.rotated(ship.rotation + EnemyMover.sprite_forward_angle_of(ship))` — equal
to the legacy `Vector2.DOWN.rotated(ship.rotation)` only when the actor's `sprite_forward_angle` is
the default `PI/2`, and correct for any other value (see "Facing, one rule" below).

### SquadComms — `squad_comms.gd` (Phase 14 t2)

`SquadComms` (`class_name SquadComms extends RefCounted`) is the **encounter's message channel**: one per `Encounter` (`Encounter.comms`, built in
`Encounter._init`, cleared by `cleanup()`), handed to every member's brain (`EnemyBrain.comms`) by `EncounterDirector` before `add_child()` in
`_spawn_instance()` and in `_adopt()`. It is null for a scene-placed enemy, in Assault, and when the director's test-only `comms_enabled` export is
false. It sits **beside** `SquadController` (the same-family role board, unchanged). The Fighter reacts since t4 (`FighterBrain._read_comms()`, [fighter ENEMY.md](../../../assault/scenes/enemies/fighter/ENEMY.md) -> *Squad reactions*); the Swarm Drone, Razor Drone and Sniper since t5, the Bomber, Mine Layer and Missile Corvette since t6 and the Support Ship and Carrier since t8 (their ENEMY.md → *Squad reactions*); the rest follow later.

- **Messages are facts, never orders.** `enum Type { TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT,
  REPOSITION, FORMATION_BROKEN }` (append-only) with `DEFAULT_TTL` 3.0 / 1.5 / 1.5 / 1.0 / 3.0 / 3.0 / 3.0 / 5.0 s. A `SquadComms.Message` holds `seq`,
  `type`, `sender` (a `Variant`: it may be freed), `sender_id`, `kind`, `position`, `direction`, `value`, `posted_at`, `ttl`, `claims`.
- **Deferred, double-buffered delivery.** `post()` goes to an outbox; `Encounter.tick()` calls `flush(delta)` **last**, which resolves queued claims, advances
  `time`, drops messages with `time - posted_at >= ttl - 1e-6` and appends the outbox in post order. A receiver reads on the next tick; a sender never reads its
  own (`unread()` skips `sender_id == reader_id`). `last_seq` counts the outbox too.
- **Claims** (`claims` 2 = two side slots −1 / +1): `claim(msg, reader_id, side, required := false)` only queues; `flush()` grants required requests first,
  then preferred ones, each in request order (a required one is refused without taking a slot when its side is taken; a preferred one falls back to the other
  free slot), so two grants never share a side. `claim_result()` is `CLAIM_PENDING` (2) until the flush, then the side or `CLAIM_NONE` (0).
  A message grants at most `claim_slots` sides (channel var, default 2; 1 = only the first resolved request, every later one is refused).
- **Brain side** (`EnemyBrain`): `comms` (its setter floors the read cursor at the channel's `last_seq`: **a brain handed a channel reads no history**, so a
  reinforcement or adopted hangar child never reacts to the message that summoned it), `comms_kind()` (virtual, default `&""`), `post()`, `inbox(type)`,
  `react_ready(type)` / `reacted(type)` (per-receiver cooldown `comms.react_cooldown`, default `REACT_COOLDOWN` 3.0 s of channel time, counted by
  `note_reaction()`; the Support Ship's damage switch reads the same value). With `comms == null` every
  brain is exactly what it was.
- **Difficulty (Phase 16 t9).** `react_cooldown` and `claim_slots` are configuration (`clear()` keeps them), set once by `Encounter._init()` from the
  director's level: `EnemyDifficulty.COMMS`, Easy 4.5 s / 1 slot, Hard and Very Hard 2.4 s / 2; Normal keeps the defaults.
- **Encounter-side sensors (t3, `Encounter.tick(delta, player, player_cruise)`, all skipped with `comms == null`, `flush()` last):** `PLAYER_BOOSTING` (only while
  `engaged()`: speed > `BOOST_START_FACTOR` 1.15 x cruise posts once and sets `player_boosting` / `boost_direction` / `boost_started_at`; below cruise for
  `BOOST_END_HOLD` 0.5 s ends it, state only; no second start before an end; the director reads the player node's duck-typed `cruise_speed()` once per tick, else
  `DEFAULT_CRUISE` 420), `ALLY_DAMAGED` (a second `Health.amount_changed` connection per member: a leading post, then one trailing post per `DAMAGE_COALESCE` 0.5 s
  window carrying the latest lower fraction; a repair back to the last post cancels it), `ALLY_DESTROYED` (the member's `died`, never a cleanup free),
  `FORMATION_BROKEN` (once: a `LINCHPIN_KINDS` (`support`) death, or killed combat members >= `BREAK_LOSS_FRACTION` 0.5 x the combat members added with
  `adopted = false`; position = centroid of the live combat members) and `support_alive`.
- **Brain-side posts (t3)**, one line at the phase entry, each family answering `comms_kind()`: Sniper LOCK `TARGET_MARKED` (claims 2) / BREAK_CONTACT `REPOSITION`;
  Hacker TELEGRAPH `TARGET_MARKED` / BREAK_OFF `REPOSITION`; Swarm WINDUP (LEAD or solo), Fighter RUN_IN (LEAD or solo), Bomber RUN, Missile Corvette TELEGRAPH, Ram
  WIND_UP and Razor WINDUP `BEGIN_ATTACK`; Mine Layer BREAK_OFF `REPOSITION`; Heavy Gunship EMERGENCY and Carrier PANIC `RETREAT`. Gatling answers a kind
  and posts nothing; the Twin-Laser, Tender, bosses, turrets and the Salvage Drone post nothing this phase.
- Single writer of motion stays: the channel never writes `velocity` / `rotation` or calls `move_and_slide()`. Gates `tests/unit/test_squad_comms.gd`,
  `tests/integration/test_squad_comms_routing.gd`, `tests/integration/test_squad_comms_sensing.gd`.

### IdleProfile — `idle_profile.gd` (Phase 14 t11; the six solo families use it since t12, the fighters, support ship and hangar children in t13)

`IdleProfile` (`class_name IdleProfile extends RefCounted`) is the shared idle motion a brain can use **instead of** its `mover.orbit(...)` ring line while `AnchorIdle`
says IDLE. `enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }` and `enum Burst { PERCH, ENGINE_TEST }` are append-only; RING is "no profile object".
`IdleProfile.new(kind, anchor, radius, idle_speed, cap_speed, seed, burst)`; the brain calls `reset()` on IDLE entry and `tick(delta, mover, pos)` from `_tick_idle()` only
(**exactly one request per tick**, through `seek` / `arrive` / `orbit` / `formation_slot` / `request_velocity(ZERO)`; it never writes `velocity` / `rotation`).

- **Speeds are the family's own:** path speed `travel = idle_speed x radius`; a followed curve or hop requests `min(1.25 x travel, cap_speed)`, a SURGE `min(1.6 x travel, cap_speed)`;
  `cap_speed` is the speed the brain's RING line passes today. Nothing is clipped by the mover.
- **Own rng**, seeded `seed ^ SEED_SALT` (0 randomizes); the shape is drawn at construction and the legs on the same stream, so a brain's `rng` never moves.
- **LOOP** an ellipse (aspect 1.4-2.0, centre up to 0.2 r off the anchor, semi-major `r - |c|`, quicker round the ends), **FIGURE_EIGHT** a 1 : 2 lissajous of half-width `r`,
  both followed by a point `LOOKAHEAD_RAD` 0.35 ahead; the first tick after `reset()` picks the curve phase nearest the ship. **BURSTS** hop to a perch (0.6-1.0 r out, 60-150 degrees round),
  hold (`PERCH` 2-4 s, `ENGINE_TEST` 0.4-0.8 s) and, for ENGINE_TEST, surge 0.4 s along the ring. Requested points of these three stay within `radius` of the anchor.
- **FORMATION** `mover.formation_slot()` behind `host` (the squad lead) by `slot_index` rank, at `min(1.75 x travel + host speed, cap_speed)`; the slot frame turns toward the
  leader's heading at most `FORMATION_TURN_FACTOR` 2.0 x `idle_speed` rad/s (t13: a LOOP's tight ends would otherwise swing the slot faster than a wingman flies).
  **ESCORT** a ring of `escort_radius` 220 round `host` spaced by `Steering.ring_slot()`.
  A freed or queued-for-deletion `host` (or none) falls back: FORMATION to its own LOOP, ESCORT to the ring round the anchor (`mover.orbit`).
- **ESCORT dock legs (t13, §2.13):** on when `host` answers duck-typed `dock_point(member)` and `member` (the ship) is set. Every 3-5 escort laps (profile rng) the member claims
  the host's dock (`Carrier.dock_claim(member)`; refused = one more lap), flies IN (`arrive` at the mouth; `DOCK_REACH` 12 px), HOLDs 2-4 s keeping station on the mouth and facing
  the hull (`face_toward`), backs OUT 120 px along `dock_outward(member)` (kept in the host's frame) still facing the hull, then releases the claim (`dock_release()`) and rejoins its slot. A dock leg frees nothing and changes no hangar count.
  A mouth that turns `Vector2.INF` (the hangar died) or a 15 s IN / 6 s OUT timeout ends the leg. `release_dock()` (the brain calls it on leaving IDLE, `reset()` too) ends any
  leg at once and releases the claim; `is_docking()` / `is_docked()`; `dock_now()` is a test seam. Gate `tests/integration/test_idle_escort.gd`.
- **Brain side (t12):** `EnemyBrain.idle_profile` / `tick_idle_profile(delta, kind, burst, anchor, radius, idle_speed, cap_speed) -> bool` (builds lazily on the first IDLE tick from `rng_seed`, ticks, returns false for RING so the caller flies its own `mover.orbit` line) / `reset_idle_profile()` (IDLE entry). A family config carries `@export var idle_profile: int = IdleProfile.Kind.RING` (and `idle_burst_preset` for BURSTS); the shipped `.tres` of the Bomber, Missile Corvette and Heavy Gunship set LOOP, the Mine Layer FIGURE_EIGHT, the Sniper BURSTS PERCH, the Ram Corvette BURSTS ENGINE_TEST. Only `_tick_idle()` ticks it. Gates `tests/unit/test_idle_profile.gd`, `tests/integration/test_idle_profile_families.gd`.
- **Brain side (t13):** `EnemyBrain.tick_idle_squad(delta, kind, squad, anchor, radius, idle_speed, cap_speed)` (Fighter / Gatling pairs: the squad LEAD, a lone member and a
  squadless ship fly `kind`, every other member FORMATION on the LEAD, slot = join order among the non-LEADs; rebuilt from `rng_seed` only when the needed kind changes);
  `idle_host` (set by `EncounterDirector._adopt()` on a child whose launcher answers `dock_point(member)`, i.e. a Carrier's hangar child; `has_idle_host` stays true after
  the host dies), `follow_idle_host(idle) -> Vector2` (the swarm, fighter and Gatling brains call it at the top of their tick: while the host lives `patrol_anchor` and
  `anchor_idle.anchor` follow it, so RETURNING goes to the carrier; a Carrier's children die or leave with it since Phase 18 t2, a child that did outlive its host would keep its last position), `tick_idle_escort(...)` (ESCORT round the host at the
  family's `escort_radius`, slot = the payload squad's `member_index()`, `member` = the ship, so dock legs run) and `release_idle_dock()` (every non-IDLE `enter_phase`).
  The Fighter / Gatling configs carry `idle_profile` (shipped LOOP) and `escort_radius` 220; the Swarm Drone config `escort_radius` 220 (copied to the brain); the
  Support Ship config `idle_profile` (shipped ESCORT), `idle_escort_radius` 220 and `idle_host_period` 5.0 s: it circles `best_candidate()` (chosen on IDLE entry and
  every 5 s, no claim taken) and flies its ring line while there is none. Gate `tests/integration/test_idle_escort.gd`.

### Enemy AI — `enemy_brain.gd` + `enemy_mover.gd` (`global/enemy_ai/`)

An AI-driven enemy is a `BaseEnemy` with two extra children, both resolved **by type** in
`BaseEnemy._ready()`: an `EnemyBrain` subclass (decides) and an `EnemyMover` (moves).
`BaseEnemy._physics_process` is the one clock: `brain.tick(delta)` then `mover.step(delta)`, once per
physics frame. With no brain it returns immediately, so every legacy enemy is unchanged (the ones with
their own `_physics_process` replace it outright — GDScript does not chain callbacks).

```
# my_enemy.tscn
MyEnemy (CharacterBody2D, my_enemy.gd extends BaseEnemy)
├── Health / HurtBox / HitFlashAnimationPlayer    # as every BaseEnemy
├── EnemyMover        # max_speed, acceleration, braking (0 = acceleration), turn_lerp,
│                     # max_turn_rate (rad/s, 0 = off), constraint_mode AUTO | NONE
└── Brain (my_enemy_brain.gd extends EnemyBrain)  # rng_seed export (0 = randomize)

# my_enemy_brain.gd
func tick(delta: float) -> void:
	var player := TargetInfo.player(get_tree())     # perception only through TargetInfo
	_clock += delta                                  # accumulated delta, never a Timer
	if player.has_target:
		mover.orbit(player.position, 130.0, _angle, 350.0)  # one primary request per tick
		mover.face_toward(player.position)
```

- **Requests are per step.** `request_velocity()` (or a `Steering` wrapper: `seek`, `arrive`, `orbit`,
  `intercept`, `retreat_from`, `evade`, `break_contact`, `strafe`, `hold_position`, `drift`, `spiral`, `corkscrew`,
  `formation_slot`) is the one primary request — a second call replaces it; `add_nudge()` adds an
  offered correction (flocking's `separation`/`alignment`/`cohesion`, capped at a fraction of
  `max_speed` — there is no weighted blend of every term into the primary request); `face_toward()`
  overrides the heading; all three clear after `step()`. `boost(dir, speed, duration)` overrides
  requests and limits for `duration`; `halt()` stops dead. `clamped_lead_time(distance, speed,
  t_min, t_max)` is the pure `clamp(distance / speed, t_min, t_max)` behind a prediction window
  (e.g. the Swarm Drone's 0.4–0.8 s ram lead).
- **`EnemyMover.max_turn_rate` only turns the sprite — it never bends the path.** `step()` sets
  `velocity` by `move_toward` toward the requested vector and applies `max_turn_rate` to
  `rotation` alone, so a brain that wants an actual curved path (an overshoot after a missed
  attack, a wide turn-back) must build it itself with **`Steering.turn_toward(current_dir,
  desired_dir, max_rate, delta)`**, called every tick from the actor's *current* velocity — never
  from the brain's own last request, which would let the curve run away from what the mover can
  actually follow. Because `move_toward` only ever moves the velocity along the straight segment
  from where it is to what was just requested, the true heading turns by at most `max_rate·delta`
  per tick, which is the bound every curving enemy's test asserts. A config that curves must pin
  `turn_rate × speed ≤ acceleration` so the mover's own accel/braking can keep up with the
  request — see `swarm_drone/ENEMY.md` and `razor_drone/ENEMY.md`'s OVERSHOOT sections for the
  worked numbers.
- **Facing, one rule:** `rotation → heading.angle() - sprite_forward_angle`, heading = the face
  request or the velocity; `sprite_forward_angle` is read duck-typed off the actor (default `PI/2`)
  through the one shared reader, the public static `EnemyMover.sprite_forward_angle_of(node)` —
  a route follower's own facing, and both `AimedAttackPattern`/`GatlingAttackPattern`'s forward
  (non-aimed) fire direction, call the same function instead of duplicating the duck-typed read, so
  a shot fired "forward" always leaves the actor's actual nose, whichever way its sprite was drawn.
- **Constraint:** `AUTO` asks `EnemyWorld.movement_constraint(tree)` once in `_ready()` (none in
  Open Space); `NONE` never asks; a `constraint` set before `add_child` wins.
  `MovementConstraint.inner_rect()` returns the region a brain may treat as "inside the fight"
  without naming the mode's provider — an empty `Rect2()` (the identity) means "unbounded";
  `AssaultCorridorConstraint.inner_rect()` returns its own visible rect, so a brain can keep an
  orbit or hold-position centre clear of the corridor's edge pressure. `mover.release_constraint()`
  drops the constraint for good (a field write, not a motion write — see the Assault exit below).
- **Single writer:** with a mover present, nothing else writes the body's `velocity`/`rotation` or
  calls `move_and_slide()` — gated by `tests/integration/test_enemy_mover_single_writer.gd`.
- **The idle cost tier (Phase 14 t14, plan cmug256ua004pm52wdvir9jd0 §2.14).** Before every `tick()` (past the suspension and EMP branches)
  of a brain with a `tether`, `BaseEnemy._physics_process` asks `EnemyBrain.idle_tier_skip(delta) -> bool` (a brain with none is
  ticked with `delta` and never asked: one null check on the hot path). It skips the think only when **all** hold: the brain's
  `tether` has `EncounterTether.idle_tier` (true from `EncounterCatalog.tether_for()` for every non-bespoke scene, so only
  Open Space encounter members; `EncounterDirector._adopt()` turns it off for a hangar child it gives an `idle_host`, whose escort
  ring and dock legs follow a moving carrier); the duck-typed `anchor_idle` is IDLE (`lifecycle()`) and not `hold_home`; the player distance measured
  at the last think (`TargetInfo.player_position(tree)`, allocation-free, `Vector2.INF` with no player), minus `IDLE_CLOSING_SPEED`
  1000 px/s × the seconds since, is beyond the band `max(IDLE_BAND_PERCEIVE_FACTOR 1.5 × perceive_radius, IDLE_BAND_MIN 1400)`; and
  fewer than `IDLE_THINK_TICKS − 1` (5) ticks in a row were skipped. On a skip the owner calls `EnemyMover.repeat_last_request()` (the
  previous step's primary request, nudge and facing request, saved by `step()` before it clears them once the first tiered tick has
  set `EnemyMover.keeps_last_request`; `halt()` forgets them) and `step(delta)`, so drift, avoidance and the constraint still run every
  tick; the next think is `tick(think_delta)`, its own delta plus every skipped one. Only a calm IDLE think measures the distance, so the
  first calm tick after any other state thinks (a member that starts IDLE thinks 101 times in 600 ticks). Counters for tests:
  `thinks`, `skipped` (kept by `idle_tier_skip()`, so only for a tethered brain). With no tether (Assault, scene-placed enemies, most
  tests) or the tier off, every tick thinks with `delta` itself, bit-identical to before. Gate `tests/integration/test_idle_tier.gd`
  (it prints the mean µs per idle ship-tick on the real hub, throttled against unthrottled: ≈ 15 against ≈ 22 µs, 18 tiered ships).
- **Ally hooks (Ph5 t3):** `BaseEnemy.repair(amount) -> int` restores HP silently (hit flash and burst only play when
  health goes *down*; `can_be_repaired()` is false on the Carrier and the Space Fortress); `accept_tow(v)` nudges the enemy's own mover only if
  `is_ai_driven()` (brain + mover, not suspended), not boosting, and `EnemyBrain.accepts_tow()` — false in every committed or
  telegraphed phase (Sniper DECOY/AIM/LOCK/FIRE, Ram WIND_UP/CHARGE, Bomber RUN, Fighter RUN_IN, Gatling SPIN_UP/STREAM,
  Razor WINDUP/DASH/FEINT_*, Swarm WINDUP/BURST). Gated in `tests/integration/test_base_enemy.gd` §6. `BaseEnemy.ai_mover_max_speed() -> float` is the mover cap the Support Ship scales its tow by; the Missile Corvette adds TELEGRAPH / SALVO to the refusing phases.
- **A ship with mass sets `hazard_fine_drift`** (the Carrier and the Space Fortress): the drift otherwise snaps to zero under
  0.5 px/s, and their high `hazard_resistance` would cancel a pull altogether.
- **A brain of a mover-driven ship that carries a beam must override `on_emp_started()`**: it is not ticked while an EMP
  lasts, and a beam has no other clock. `test_enemy_emp.gd` sweeps every such brain that names `EnemyBeam` or
  `TwinLaserPair`.
- **Routes override it:** a `RouteFollower` calls `suspend_ai()` (brain `on_suspended()`, mover
  `halt()`, no more ticks). A `driven_by_brain` `AttackController` stops with the brain.
  **No rail fallback (Phase 15 t11-t14, t23):** a suspended brain's ship goes quiet; on a route it acts only on cues (`RouteActions`), and the `rail_*` fields are deleted.
- Contract tests: `tests/unit/test_enemy_mover.gd`, `tests/integration/test_enemy_brain_contract.gd`;
  fixture enemy: `tests/helpers/fixture_enemy.tscn`.

**`EnemyWorld` (`enemy_world.gd`, static-only `RefCounted`) is the one lookup of the Assault-vs-Open-Space
mode provider.** The provider is whatever node has joined group `&"assault_arena"` (today, only
`ArenaCamera` — see [assault.md](assault.md) §"Enemy AI in Assault"); `EnemyWorld` is the only file
project-wide that looks that group up, and it does so duck-typed (`has_method`), so nothing under
`global/` names the Assault-only `ArenaCamera` class. With no provider, the mode is Open Space:
every `EnemyWorld` getter returns empty/null. `arena(tree)` returns the provider node or `null`;
`projectile_world_rect(tree)`, `movement_constraint(tree)` and `view_rect(tree)` each have a
`has_*` companion, because an absent result and a legitimately empty `Rect2()` are not
distinguishable by value alone. `EnemyMover`'s `AUTO` constraint mode and `ProjectileLifetime`
(below) are its two callers; tests inject a rect/constraint directly instead of building a provider. **`view_rect(tree)` (Ph5 t4, with `has_view_rect(tree)`) is what the camera shows right now** (`ArenaCamera.enemy_view_rect()`: centre `global_position + follow_offset()`, i.e. the camera's offset **without its shake** since Phase 15 t3, size `viewport size / zoom`), unlike the 1480 x 1480 corridor rect; enemy brains and route actions read it to stay on screen, or to act only on screen, in Assault. Gate `tests/unit/test_enemy_world.gd`.

**`TargetInfo` (`target_info.gd`, `RefCounted`) is the one way new code finds or predicts the
player** — a snapshot (`position`, `velocity`, `facing`, `has_target`) taken once, so reading it
after the source node is freed is safe. `TargetInfo.player(tree)` is the resolver (replaces
scattered `get_nodes_in_group("player")[0]` calls); `TargetInfo.of(node)` snapshots any `Node2D`.
`intercept(from, shot_speed)` is a closed-form quadratic solve returning `{ok, point, time}` — `ok`
is `false` with no target, a non-positive `shot_speed`, or no `t >= 0` solution (the target outruns
the shot). `aim_direction(from, shot_speed, accuracy)` blends direct aim at `position` (`accuracy
0.0`) with the intercept point (`1.0`), clamped, falling back to direct aim whenever `intercept`
fails — this is what `AttackController`'s aimed/gatling patterns call (above). `line_of_sight(from, space,
exclude := [])` is a real raycast: it delegates to `LineOfSight.clear()` (mask `ENVIRONMENT | HAZARD_CONTACT`,
bodies only; a hit blocks only if the collider is in group `asteroids` or answers `blocks_line_of_sight()`
== true, every other body is excluded and the ray recast, at most 4 times, then the line counts as clear).
Physics step only; tests await a physics frame after placing bodies.

**Going round cover: `CoverDetour`** (`global/enemy_ai/cover_detour.gd`, `RefCounted`, one per projectile life; Ph19 §2.5). `steer_point(from,
goal, player_pos, body_radius, tree, space)` answers the point a guided projectile should turn towards; it moves nothing. It returns `goal` outside
a physics frame, and, holding no blocker, with no hazard and no asteroid (so a world without blockers is bit-identical and hand-ticked rows never
cast). Otherwise, every `RECHECK_TICKS` 3 calls while nothing is held, it casts two parallel rays ±(`body_radius` + 4) beside the line through
`LineOfSight.first_blocker()`; the nearer hit is held by instance id (no ray meanwhile) until it is freed, stops blocking, falls behind, or the
line clears it by `body_radius` + 12. The point is beside it (radius + 24 + `body_radius`), on the side chosen when it was first found and kept for
the life; with the player within `HUG_RANGE` 90 of its edge the goal is returned, so hugging cover still works. The blocker's size is
`LineOfSight.blocker_radius()` (`hazard_info().radius`, else the `CollisionShape2D` circle × scale, else 40). A launcher asks the static
`shot_is_blocked(tree, space, from, to, exclude)` (false outside a physics frame). Users: `EnemyRocket._steer()`, `RocketBatteryMount.pick_kind()`,
`MissileCorvetteBrain._roll_kind()`; each is off on Easy (`goes_round_cover` / `swaps_blocked_dumb`, Phase 20 t11). Tests: `tests/unit/test_cover_detour.gd`, the cover rows of `tests/integration/test_enemy_rockets.gd`. `Steering.break_contact(pos, threat_pos,
threat_vel, side, max_speed, lateral_weight := 0.6)` flees the threat with a sideways share that doubles when
the threat is closing (`EnemyMover.break_contact` wraps it). First users: the Sniper (`SniperBrain` — its
firing-point choice, SETTLE and LOCK line-of-sight checks, and its BREAK_CONTACT phase). `EnemyBrain.can_see_player()` (Phase 6) wraps `TargetInfo.line_of_sight` from the enemy's body to the player: false with no player, false behind a wreck or asteroid, true behind a `DebrisFragment`. It is one ray from the body's centre, so it serves enemies that shoot from there; **turret guns ask `TurretMount.line_clear()` instead**, one ray per muzzle (Phase 19 t2).

**`EngagementBudget` (`engagement_budget.gd`, `RefCounted`) is how an Assault AI enemy leaves the
arena in time for an `ENEMIES_CLEARED` section to advance**, rather than living until killed —
`AssaultCorridorConstraint` otherwise forces it to keep re-entering forever. A brain constructs one
with `EngagementBudget.new(seconds, tree)`: `active` resolves once, from `EnemyWorld.arena(tree)
!= null`, so it is only ever true in Assault — in Open Space `update(delta)` is a permanent no-op
and always returns `false`, and the same brain runs there without an exit. The brain calls
`update(delta)` every tick from its first one (the spawn frame); the first `true` is the signal to
enter a DISENGAGE-style state: call `mover.release_constraint()`, raise `mover.max_speed` to an
exit speed, `seek()` the nearest point outside `EnemyWorld.projectile_world_rect()`, and free the
actor once outside that rect (strict compare, as `RouteDash` does). Scoring
is unchanged — the actor leaves with `was_killed == false`, counted as an escape.
`remaining()` returns the seconds left (`INF` when inactive); the Swarm Drone reads it to never start
an attack it cannot finish before expiry, so its exit always begins exactly at `seconds`.
A level ship flies a route and ends by the route's own rule, so no budget arithmetic is pinned per enemy: layout lint L8
`clears_in_time` checks that an `ENEMIES_CLEARED` section empties within its `enemies_cleared_timeout`.

**`BurstClock` (`burst_clock.gd`, `RefCounted`) counts down a fixed-size, evenly-spaced burst of
shots — no node, no `Timer`.** A brain calls `start(count, gap)` once, then `advance(delta) -> int`
from its own tick, firing `attack.fire_now()` once per shot the call reports due; the burst's size
is exact even across a long frame, because `advance()` never reports more shots due than remain in
the burst, however large `delta` is. The first shot is due immediately on the first `advance()`
call, whatever `delta` is — the internal clock starts pre-loaded with `gap`. Time accumulates with
subtract-not-reset, the same overshoot-preserving rule `AttackController.tick()` uses. `is_running()`
reports whether shots remain; `stop()` ends the burst early. `shots_fired` is a running count, reset
by `start()` (docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md §2.3);
the Fighter brain (t8b) and the Gatling Interceptor brain (t10, one stream per pressure window) are its callers —
an exact 3–5 / 5–7 / 8–12-round burst instead of a free-running interval timer.

**`DubinsPath` (`dubins_path.gd`, `RefCounted`) is the shortest path between two poses (position +
heading) for a vehicle with a minimum turn radius** — Dubins 1957, LaValle *Planning Algorithms*
§15.3.1: at most three pieces, each a full-rate arc or a straight. `DubinsPath.candidates(p0, h0,
p1, h1, r)` returns every valid shape **sorted by length**: the four CSC paths (RSR, LSL, and the
inner-tangent RSL/LSR only when the circle centres are ≥ 2r apart), the two CCC paths (only when
the centres are ≤ 4r apart), and a single arc when start and goal share a circle. Per path:
`kind`, `length`, `segments`, `first_arc_angle()`, `first_arc_samples(step)`, the analytic
`end_heading()` and `sample(step) -> PackedVector2Array`. Frame: Godot's y-down world, a turn's
`sign` is +1 when the heading angle increases. Pure maths — no node, no motion writes, so it passes
`test_enemy_mover_single_writer.gd`'s sweep. Its first caller is `FighterBrain`, which plans an
attack run's lead-in with it (take the first candidate whose samples are clear of the player, then
track the samples with `Steering.turn_toward`) — later attack-run enemies (the Ph4 Bomber/Ram
passes) can plan with it the same way. Tests: `tests/unit/test_dubins_path.gd`.

### Hazards — `global/hazards/` (enemy rework phase 6)

One shared, testable description of a pull, a slow and a danger. **A hazard is any node that answers duck-typed
`hazard_info() -> HazardInfo`, calls `Hazards.register(self)` in `_enter_tree()` and `Hazards.unregister(self)` in
`_exit_tree()`.** Hazards are *sampled* by the body they act on; a hazard never writes a ship's velocity, position or
rotation, and no physics layer is allocated (bit 12 stays free).
**A pooled hazard registers on `launch()` instead (Phase 7):** a mine idles inside its `BulletPool`, so registering in `_enter_tree()` would plant a phantom hazard. `EnemyMine` registers when a life starts and unregisters in `_mark_done()`, `_exit_tree()`, `retire()` and when a natural fizzle begins. A mine reports `kind = &"mine"`, `radius = trigger_radius + hazard_pad` (80 + 60), `avoid_weight` 1.0, `velocity` (own motion plus `carry_velocity`), and no pull, slow or LOS block; it never bends in a field (`hazard_pull_scale()` 0). See [assault.md](./assault.md) → *Mines and the Mine Layer*.

| File | Role |
|---|---|
| `hazard_info.gd` (`HazardInfo`, `RefCounted`) | The data: `position`, `radius`, `pull_force`, `damage_per_second`, `movement_penalty`, `disables_abilities` (Ph9: true while a jammer field is lit), `stabilise_seconds` (Ph9: the lock's delay after leaving it), `line_of_sight_blocker`, `kind`, `core_radius`, `damage_radius`, signed `tangential_force` (+ = clockwise), `avoid_weight`, `velocity`, `source`, `claimer_id`, and (Phase 8) `segment_half` (a wall: the footprint is every point within `radius` of `position ± segment_half`; ZERO = a circle, every Ph6/Ph7 hazard; only for walls longer than `2 · radius`) and `exempt_group` (an actor in that group drops the info in its avoidance stage: a twin pair's own beam). Maths: `falloff(r)` (1 in the core, `core/r` to 0.85 r, linear taper to 0 at `radius`), `accel_at`, `penalty_at`, `contains`, `closest_point(pos)` (`position` for a circle, the clamped projection for a wall; `contains` / `penalty_at` / `Hazards.around` measure to it only when `segment_half != ZERO`, so every circle result is the old expression; `falloff` / `accel_at` stay centre-based, a wall has no pull). Claims `try_claim` / `release` / `is_claimed_by` / `is_claimed` store an instance id, so a freed claimer frees the claim. |
| `hazards.gd` (`Hazards`, static) | `register` / `unregister` / `count()` (O(1)) / `around(pos, reach)` / `dangers_around(pos, reach, asker)` (Ph19 t13: the `around()` infos with a pull, a swirl or damage, minus every `engine_wake` and any that exempts `asker`; the Space Fortress picks its station and the Dreadnought its orbit side by these) / `accel_at` / `penalty_at` (strongest slow only, capped at `MAX_PENALTY` 0.5) / `container(tree)` (first node in group `hazard_container`) / `hurt_box_of(ship)` / `bend_heading(heading, speed, pos, delta, scale)` (t8, below) / `pulse_damage(tree, at, radius, damage, exempt_group := &"")` (Ph12 t5: nodes in `exempt_group` are skipped, fed by `HazardField.damage_exempt_group`; a direct `HurtBox.received_damage.emit` on every `enemies` / `player` node whose centre is within `radius`, a big hull excepted (see `HullReach`); bypasses `EnemyShield`) / `jammer_at(pos)` (Ph9: the containing info with `disables_abilities` and the largest `stabilise_seconds`, else null; no allocation). |
| `shape_gap.gd` (`ShapeGap`, static leaf; Ph19 t17) | `to_box(box, at)`: distance to the nearest enabled shape of a `HurtBox`, 0 inside, INF with none (`HullReach.gap()` is this). The energy weapons read it directly: naming `HullReach` from them closes a script cycle (through `ModularHull` and the turret mounts) that fails the import. |
| `hull_reach.gd` (`HullReach`, static; Ph19 t6) | Blasts and pulses against a **big hull**. `gap(box, at)`: distance to the nearest enabled shape of a `HurtBox`, 0 inside, INF with none (exact for rectangle and circle under the shape's global transform). `nearest_open_part(hull, at)`: the live, vulnerable `EnemyModule` with the smallest gap, tree order on a tie, null when none. The Heavy Gunship, Carrier, Space Fortress and Dreadnought answer duck-typed `hull_gap(at)` and `hazard_hurt_box(at, radius) -> HurtBox`: `pulse_damage` asks the second instead of the centre test, so **the blast must touch the hull and the nearest open part pays, once per pulse** (the Gunship's hull bar; a locked part is never picked; nothing while dying or with no part open), and a ship's own `exempt_group` is still tested first. The part need not lie inside the blast. `open_parts(hull)` / `open_hurt_boxes(hull)`: the live, vulnerable parts and their hurtboxes (the latter is what the three armoured ships answer to `beam_hurt_boxes()`, Ph19 t17). `EmpPulse` (`TARGET_ENEMIES`) measures to `hull_gap`. Tests: `tests/integration/test_heavy_hazards.gd`. |
| `hazard_drift.gd` (`HazardDrift`) | Decaying drift integrator (half-life 0.35 s) a ship adds to its own motion: `step(accel, resistance, delta)`. A drift under 0.5 px/s snaps to zero; `keeps_small_feed` (set by `EnemyMover.hazard_fine_drift`, see *Enemy AI*) holds the snap off while a field still feeds it. |
| `hazard_field.gd` (`HazardField`, `Node2D`) | The one field script: exports for radius, core, pull, swirl, penalty, stress and `duration`, a TELEGRAPH → ACTIVE → QUIET cycle, hull-stress pulses via `pulse_damage`; signals `phase_changed(phase: int)`, `stressed(count: int)`. Ph9 jammer exports `disables_abilities` (written into the info only while ACTIVE) and `stabilise_seconds`; both default off, so every earlier field is unchanged. Ph9 t7: `suppress(seconds)` (the jammer's EMP answer: `disables_abilities` reads false for the window, longest wins, `<= 1e-6` clock; the cycle keeps running), `is_suppressed()`, and `restart_cycle()` (what `_enter_tree()` does, for an owner that writes radius or cycle after the field entered the tree). Runtime spawns go through `spawn_into(container, at, rot)`, which defers `_attach` on itself (the `ContactBlast` pattern) and frees itself if the container is gone. |

**Hull crushing (Phase 19 t12).** `HullCrusher` (`global/components/hull_crusher.gd`, a plain `Node` child of the Heavy Gunship, Carrier, Space Fortress and Dreadnought scenes; no exports, no signals). Each physics tick with `Hazards.count() > 0` it calls `Wreck.crush()` on every node of group `wrecks` whose body circle touches the host's hull `HurtBox` (`HullReach.gap() < body_radius()`, so it needs no physics state): a runtime wreck (`spawned`) always, a placed structure only while the host answers the duck-typed `is_ramming()` (`HeavyGunship`: `mover.is_boosting()`; `Carrier`: `ram().step() == CHARGE`; `Dreadnought`: brain `Phase.CHARGE`; `SpaceFortress`: never). Nothing while the host is dying (`Health` 0) or route-driven. The hulls stay non-solid and take no damage from it. A test row that keeps a wreck inside one of these hulls across physics frames frees or disables the crusher.

**Enemies feel hazards through `EnemyMover` (t2).** `step()` order: slow factor (`1 - penalty_at · (1 - hazard_resistance)`, boost included) → avoidance stage (`_avoid()`, t4 below; skipped while boosting) → accel limit on `own_velocity()` → `HazardDrift` added **only when non-zero** (also while boosting) → corridor filter last → write; facing from `v - drift`. `own_velocity()` is `actor.velocity` minus the last drift (exactly `actor.velocity` with none) and is what brains' "settled / stopped" gates read (Ram LINE_UP crawl, Sniper SETTLE, Fighter `is_settled` / `is_braking_onto_station` / RUN_IN standing start, Razor feint stop). `halt()` clears the drift. With `Hazards.count() == 0` and no drift the stage is skipped entirely (bit-identical motion). The three profile fields (`hazard_avoidance`, `hazard_margin`, `hazard_resistance`) live in `ShipConfig` (export group Hazards) and `BaseEnemy._ready()` copies them onto its mover; per-enemy values are in the nine `*_config.tres` (which also carry `wreck_chance` / `wreck_size`, t11). Tests: `tests/unit/test_enemy_mover.gd` (hazard rows) and `tests/integration/test_enemy_dual_mode.gd` (Hazards section).

**Enemies steer round hazards with their own temperament (t4).** `Steering.context_avoid(pos, desired, infos, avoidance, margin, lookahead, prev_dir)` is pure context steering (Fray): 16 heading slots (`CONTEXT_SLOTS`), the brain's request is the interest, and each `HazardInfo` writes a danger cone round its bearing — led by `velocity · CONTEXT_LOOKAHEAD` (0.6 s), a skirt reaching `margin + |desired| · 0.6` past the edge, every heading within 112.5° of the centre once inside — merged per slot by max and counted only above `1 − hazard_avoidance`. A clear way returns `desired` bit-identical; otherwise the least-dangerous slot nearest the request (blended with the previous heading, `CONTEXT_PREV_BLEND` 0.5, so a ship keeps the side it chose) wins, refined by parabolic interpolation, at `|desired| · max(interest, CONTEXT_MIN_SPEED_RATIO 0.35)` — a ship circles the edge, never stalls. `EnemyMover._avoid()` feeds it `Hazards.around(pos, hazard_margin + |desired| · 0.6)` minus any `line_of_sight_blocker` its own actor has claimed (the ship's cover is its destination; wells are never dropped) and keeps `_avoid_prev`, cleared by `halt()`, every boost step and whenever the stage does not run. **A ship that flies along its nose** (the Dreadnought, Phase 19 t8) sets `avoid_by_heading`: `step()` then neither bends its velocity (which would slide the hull sideways) nor clears the memory, and its brain asks `steer_clear(desired, lookahead)` for a heading to turn to, with its own, longer lookahead; only `steer_clear()`, `halt()` and a boost write `_avoid_prev` there. The margin is the skim knob (Swarm 12 runs along a well's edge, Sniper 90 keeps clear); every `boost()` — Swarm BURST, Razor dash / feint / IDLE_BOOST, Ram CHARGE — flies straight through, so committed runs can be baited into a well. The corridor filter still runs after the stage. Tests: `tests/unit/test_context_avoidance.gd`, the avoidance rows of `tests/unit/test_enemy_mover.gd` and the t4 rows of `tests/integration/test_enemy_dual_mode.gd` (helper `tests/helpers/fixture_wreck.gd`, a duck-typed claimable LOS blocker). Task plan: `docs/plans/cmvg30aa90073qs2xrw74hcvg/3-plan.md`.

**A laser wall is a segment, steered round its ends (Phase 8 t4).** An info with `segment_half != ZERO` writes `Steering._segment_danger()` into the same max-merged map instead of a circle cone (the circle loop body is untouched, so with no segment hazard every result is bit-identical). Both ends are led by `velocity · 0.6`; with `c` the led segment's point nearest the ship, nothing is written unless `c` is inside the skirt; then three circle cones, each with its own distance and skirt, at `c` and at both ends (an end is avoided exactly as a `radius` circle there, so a wall alongside the path adds nothing its ends do not), plus the **span**: every heading whose ray meets the footprint — the shorter arc between the end bearings widened by each end's footprint tangent `asin(radius / |end|)` (an end disc overhanging the other end's bearing included), flat at `avoid_weight · skirt(c)`, and half a slot wider each side when the request (or the request blended with `prev_dir`) lies on it, because the parabolic refinement moves a pick up to half a slot back toward the aim. Arc edges are inclusive within `SEGMENT_ARC_TOLERANCE` (1e-5 rad: `Vector2.angle()` is 32-bit). `EnemyMover._avoid()` also drops an info whose `exempt_group` the actor is in. Measured on a 420 px twin-beam footprint (radius 38, weight 0.5) at 200 px/s, 600 px/s²: closest approach to the hit segment ≥ 57.9 / 38.8 / 30.0 px at avoidance 1.0 / 0.8 / 0.6 (bound 24 px at 1.0 / 0.8); a 0.6 Bomber crosses a weight-0.5 wall head-on (figures in DECISIONS → Phase 8, built in t4). Tests: the segment rows of `tests/unit/test_hazards.gd` and `tests/unit/test_context_avoidance.gd`, the exempt rows of `tests/unit/test_enemy_mover.gd`. Task plan: `docs/plans/cmvqw0vn4017jqs2xzwshmrwt/3-plan.md`.

**Players feel hazards too (t3).** `PlayerBase.hazard_speed_factor()` = `1 − Hazards.penalty_at(global_position)` (1.0 with `count() == 0`). Open Space: `OpenSpacePlayerShip._step_hazards(delta)` adds `Hazards.accel_at(global_position) · delta` to the ship's own `velocity` inside `_handle_thrust()` after thrust / damping and before `_step_boost()` (so the ceiling clamp bounds a pull; skipped during an engine boost); the factor scales thrust, reverse, the speed ceiling and boost exit speed where they are read, never the exported values, and `rotation` is never touched (thrust 380 px/s² loses to a well inside ~123 px, so the player must boost). Assault: `AssaultPlayer._physics_process` steps a `HazardDrift` and `move_and_collide`s + clamps (x [-100, 1380], y [-380, 1100]) itself, after the dialog return (which also resets the drift), the knockback return and the engine-boost branch, because the movement states run from the state machine's `_process` and `idle_state` never clamps; `move_state` / `dash_state` multiply `move_speed` / `dash_speed` by the factor. Tests: `tests/integration/test_player_hazards.gd`.

**Hazard gates.** `tests/unit/test_hazards.gd` (the info, the registry and the drift), `test_hazard_field.gd` (the field
script), `test_context_avoidance.gd` (bit-identical with no hazard, avoidance per profile),
`tests/integration/test_player_hazards.gd` (pull and slow on both players), `test_wreck.gd` (body, yield, line of sight,
no ship hurtbox larger than its body except the Razor Drone's), `test_wreck_spawning.gd` (death rolls, caps, no container
means no rng draw, the deferred spawn on real physics), `test_hazard_projectiles.gd` (rockets, bombs and missiles bend,
bullets fly true), `test_hazard_art.gd`, and the cover and well rows of `test_sniper.gd`, `test_fighter.gd` and
`test_ram_corvette.gd`.

**Boost disruption (Phase 7 t5).** `PlayerBase.apply_boost_disruption(strength: float, seconds: float)` weakens every boost verb on both ships; the strongest strength and the longest time win and never stack. `boost_efficiency()` is `1 − strength` while it lasts (1.0 otherwise), `signal boost_disruption_changed(efficiency: float)` fires on start, on a stronger re-apply and at the end (1.0), and `MIN_BOOST_EFFICIENCY` (0.15) is the floor below which a verb is refused **before anything is spent**. A disrupted speed scales only its excess over a floor — `disrupted_speed(speed, floor_speed)` = `floor + (speed − floor) × efficiency`, and exactly `speed` when undisrupted — with the floor `cruise_speed()` (virtual: Open Space `max_speed` 420, Assault `MovementStateMachine/MoveState.move_speed` 360, base 0) for the Shift boost (`OpenSpacePlayerShip._boost_speed()`, 532 px/s at 0.4) and Boost Drive (`EngineBoostModule`, speeds read once at activation: 852 / 452 in Open Space, 816 / 416 in Assault; `try_activate()` refuses below the floor), and the dash's own lateral `move_speed` 180 for the roll (248 px/s at 0.4); the Warp blink is `120 px × efficiency` and both are refused below the floor. The clock is `_step_disruption(delta)` (accumulated delta), called first in both ships' `_physics_process`, ahead of the Assault dialog / knockback / engine-boost returns. Tells: a code-built violet `Line2D` spark ring (`BoostDisruptionRing`, child of the ship) and, in Open Space, `BoostBar` tinting violet (`_FILL_COLOR_DISRUPTED`) and flickering. Cruise, thrust, turning and firing are never touched. Tests: `tests/integration/test_player_boost_disruption.gd`.

**EMP hook (Phase 7 t7; Phase 9 t5 below replaces the effect).** `EmpPulse.emit(tree, at, radius, seconds, source) -> int` (`global/components/emp_pulse.gd`, `RefCounted`, static) is the one EMP entry point and the "same hook" Phase 9's EMP Pulse uses. It calls duck-typed `apply_emp(seconds, source)` on every node of group `player` whose centre is within `radius` (`<=`, the `Hazards.pulse_damage` rule), skips a node without the method, never touches group `enemies` in Ph7, returns the count, and returns 0 for `seconds <= 0`. `PlayerBase` adds `apply_emp(seconds, source)`, `is_emp_disrupted()` and `signal emp_changed(active: bool)` (true on a start only, false once at the end). **The Ph7 effect is a stand-in: one line, `apply_boost_disruption(1.0, seconds)`, which Ph9 replaces without changing a signature, `is_emp_disrupted()` or `emp_changed`.** `is_emp_disrupted()` ends at the EMP's own time even if a longer pulse-mine disruption still runs, so `boost_efficiency()` can stay 0 a little longer. Callers today: `EnemyMine` (EMP variant). Tests: `tests/unit/test_emp_pulse.gd`, `tests/integration/test_player_boost_disruption.gd`.

**EMP, Phase 9 (t5).** `EmpPulse.emit(tree, at, radius, seconds, source, targets: int = TARGET_PLAYER) -> int` gained the trailing bitmask: `TARGET_PLAYER` 1 (the Ph7 loop, byte for byte, so every Ph7 call is unchanged), `TARGET_ENEMIES` 2 (group `enemies`, by centre distance, or from the hull for a node answering `hull_gap(at)` — Ph19 t6; skipping a queued node, one without `answers_emp` / `apply_emp`, and one whose `answers_emp()` is false), `TARGET_SEEKERS` 4 (`jam_guidance(source)` on `SeekingOrdnance.GROUP` and `SeekingOrdnance.ENEMY_GROUP`; never counted), `TARGET_ALL` 7. **The stand-in is gone:** `PlayerBase.apply_emp()` is `apply_boost_disruption(1.0, seconds)` **plus** `apply_ability_lock(seconds, source)`; `is_emp_disrupted()` / `emp_changed` keep the Ph7 clock (ends a tick after the lock, which follows the 1e-6 rule and ends on tick 120 for 2.0 s). **Enemy hook (`base_enemy.gd`):** `answers_emp()` (default `is_ai_driven()`, `or is_route_driven()` since Phase 15 t3: a `RouteFollower` holds the route and counts the window through the public `step_emp(delta)`, and `apply_emp()` never tells a suspended brain; the routing question every EMP source asks; a subclass with its own tangible answer overrides it), `apply_emp(seconds, _source)` (nothing unless it answers; longest wins; on a start `mover.halt()`, then `EnemyBrain.on_emp_started()` once, and the `EmpStatic` overlay), `is_emp_disrupted()`. `_physics_process` counts the window first (`x -= delta`, over at `<= EMP_CLOCK_EPSILON` 1e-6), ahead of the no-brain return; while it runs the brain is not ticked and the mover still steps (only with a brain and a mover); the brain ticks again on the tick it ends. Hurtbox, body and health are never touched. `suspend_ai()` clears a live window. `EmpStatic` (`global/components/emp_static.gd`): 16-point jagged ring at the body circle's radius × scale + 8 (24 otherwise), `Color(0.7, 0.85, 1.0)`, re-jittered every 0.08 s from seed 17, alpha `0.55 + 0.45·|sin(21t)|`. Overrides: `TwinLaserDroneBrain` (releases the pair; `TwinLaserPair.release()` frees drone A's beam when A is suspended **or EMP-disrupted**, since only A's brain ticks it), `LaserTenderBrain` (LAUNCH → HOLD, or DISENGAGE when `_leave_after_launch`). A brain with a beam owes an override of `on_emp_started()` (*Enemy AI*, above). `EnemyRocket` joins `SeekingOrdnance.ENEMY_GROUP` in `launch()` when `turn_rate > 0`, leaves it in `_mark_done()` / `reset()`, and `jam_guidance()` makes `is_guiding()` false for the rest of that life. Callers: `EnemyMine` EMP (`TARGET_PLAYER | TARGET_SEEKERS` enemy-laid, `TARGET_ALL` placed). Tests: `tests/unit/test_emp_pulse.gd`, `tests/integration/test_enemy_emp.gd`, EMP rows in `test_player_ability_lock.gd` / `test_player_boost_disruption.gd`. Task plan: `docs/plans/cmw5k4yjv00a6qs2xvkf73b18/3-plan.md`.

**Ability lock (Phase 9 t1).** The player-side hook jammers, EMP and the Disruptor use; it attacks the player's tools, not the hull. On `PlayerBase`:
`apply_ability_lock(seconds, source)` (a timed lock: `seconds <= 0` is a no-op, the longest wins, two never add, and it ends with **no** stabilisation),
`abilities_locked()`, `ability_lock_fill()` (1.0 in a field or a timed lock, the stabilisation fraction left while only stabilising, 0.0 unlocked),
`allow_ability_press()` (true unlocked; otherwise emits `ability_press_refused()` and returns false), `signal ability_lock_changed(locked: bool)` (edges only:
a timed lock announces itself at the call, a field on the first tick sampled inside) and `signal ability_press_refused()`. The clock is
`_step_ability_lock(delta)`, the first line of `_step_disruption()` (so both ships already run it first in `_physics_process`, ahead of the Assault dialog
return); with `Hazards.count() == 0` and no lock it is one early return. Each tick it samples `Hazards.jammer_at(global_position)`: inside → in field,
delay cleared; the first tick outside (left, the field went dark or was freed) is the **exit tick**, which starts the delay of the last field's
`stabilise_seconds` with no decrement; then the delay counts down. Overlapping fields report the largest `stabilise_seconds`, so leaving the inner of two
starts no delay. Every lock clock is `PlayerBase._tick_clock(x, delta)` (`x -= delta`, 0.0 once `<= LOCK_CLOCK_EPSILON` 1e-6), so with 0.75 s the ship is
locked on the exit tick T through T+44 and unlocked on T+45, and a 1.5 s timed lock ends on tick 90 exactly. **Seams (the only readers):**
`OpenSpacePlayerShip._input` and `AssaultPlayer._input` (after the `use_ability` check, and in Assault after the dialog return) refuse a locked H press,
mark it handled and return before any module's `try_activate()` — so the Assault Boost Drive on H is locked, the Open Space one on Shift is not;
`RocketState._on_action` checks duck-typed `actor.allow_ability_press()` for `special_weapon` after `cooldown_timer.is_stopped()` (a press during the cooldown
is no refusal) and before `_launch()` / `cooldown_timer.start()`; `switch_weapon` is never checked. `WeaponState`, movement, dash, warp, passive modules
and module `tick()` never read the lock. A jammer field is a `HazardField` with `disables_abilities = true` (kind `&"jammer"`, `avoid_weight` 0). Tests:
`tests/integration/test_player_ability_lock.gd` (both real player scenes: timing, every H module and both rockets refused with nothing spent, primary fire for
all five modes and movement bit-identical inside a lit field), the `jammer_at` rows of `tests/unit/test_hazards.gd` and one row of `tests/unit/test_hazard_field.gd`.
Task plan: `docs/plans/cmw5k4yjg009qqs2xbibatkiy/3-plan.md`.

**Lock tells (Phase 9 t2).** The player sees the lock. `PlayerBase._report_lock()` is the edge point: it shows or hides `AbilityLockStatic` (`global/entities/ability_lock_static.gd`, code-built on the first lock like `BoostDisruptionRing`, six jagged amber-white arcs at r 30 re-jittered every 0.08 s from a seeded rng, `modulate.a = 0.3 + 0.6 * ability_lock_fill()`, so 0.9 held; `visible` follows `abilities_locked()` exactly; `allow_ability_press()` flashes it to full alpha for 0.15 s), then emits `ability_lock_changed` and `EventBus.player_ability_lock_changed(locked: bool)` (the audio seam: nothing connects yet; `EventBus.player_ordnance_hijacked(rocket: Node2D, source: Node)` is declared beside it for the homing missile to emit in t4). `MissionHud` (`global/ui/mission_hud.gd`, shared by both HUD scenes) code-builds `JammedChip` (`global/ui/jammed_chip.gd`: "JAMMED" label and a bar of `BAR_WIDTH` 52 px x `ability_lock_fill()`, beside `WeaponContainer`, red tint for 0.2 s on a refusal) and `LockGlyph` (`global/ui/lock_glyph.gd`, a 12x12 padlock over `WeaponIcon`). Both read the first `player`-group node answering `abilities_locked` in `_process` (looked up lazily, so a hub ship that arrives later is tracked; refusals connected once), and are hidden with no player. Gate: `tests/integration/test_player_ability_lock_tells.gd`.

**Seeking ordnance (Phase 9 t4).** The second player hook: a claimer may turn the player's seeking rockets against the player. Its one claimer is the Hacker Frigate's `HijackPulse` dart (t9, `assault/scenes/projectiles/hijack_pulse/`: `eligible(tree, hull, 650)` then `retarget(player, -1.0, hacker)` on arrival). `SeekingOrdnance` (`global/components/seeking_ordnance.gd`, `RefCounted`) holds `GROUP` `&"player_seeking_ordnance"` and `eligible(tree, at, reach) -> Array[Node2D]` (every member within `reach`, centre distance inclusive, whose `can_be_retargeted()` is true, nearest first, ties by instance id). The contract is duck-typed: `can_be_retargeted()`, `retarget(target: Node2D, seconds: float, source: Node) -> bool` (`seconds < 0` = the rocket's own `hijack_seconds`; refused for a null target, a claimed or finished rocket, or inside a lit jammer), `is_retargeted()`, `jam_guidance(source)` (drops `locked_target`; a hijacked rocket flies straight to the end of its window), `signal retargeted(source: Node)`, `signal retarget_ended()`. Only `homing_missile` (`assault/scenes/projectiles/missiles/homing/`) implements it; `WarheadMissile` never does. A successful claim emits `retargeted` then `EventBus.player_ordnance_hijacked(rocket, source)`. **Hijacked flight** (exports on `homing_missile.tscn`): heading kept, then `Steering.turn_toward` at `hijack_turn_rate` 1.6 rad/s (straight inside a lit jammer, after `jam_guidance`, or once the target is freed; `Hazards.bend_heading` still applies), speed eased 500 → `hijack_speed` 380 over `hijack_ease_seconds` 0.5, window `hijack_seconds` 2.5 then a fizzle (no blast); a freed source fizzles it on the next tick (a null source has none to lose). Armed after `hijack_arm_seconds` 0.25 **and** once it has been `hijack_arm_clearance` 60 px from the target; armed and within `hijack_trigger_radius` 30 → `ContactBlast.spawn(get_parent(), …, 40, 18, 3)`, the player's only damage from it (the HitBox, 32 / 513, still deals 100 to enemies: the lure). The shoot-down `HurtBox` (512 / 64, r 7) opens (deferred) only while hijacked. **Self-hit guard:** the rocket's HitBox and `warhead_missile.gd`'s ignore any area whose parent is a `homing_missile` (the rocket compares script identity, so it never names its own `class_name`), so player rockets never hit each other. **One end of life, `_finish(blasted)`:** latches `_done`, pops and emits `retarget_ended` only for a hijack, closes both areas deferred, hides, emits `expired` once through the lifetime's latch and frees at the end of the frame; every end goes through it, including the `ProjectileLifetime` expiry. Tell (IDEAS §21): sprite `self_modulate` amber `Color(1, 0.7, 0.3)`, an amber `RocketTrail` (`set_colors`), a code-drawn bracket (four 4 px corner ticks at r 12 spinning 3 rad/s) and, for `tether_seconds` 0.3, a white → amber tether line from the source (`is_tether_visible()`). Godot note: an area that turns monitorable while already overlapping another forms no pair (measured), so a claimed rocket would not even meet its own HitBox — the guard still matters for anything that enters later (the crossing rows prove it). Gate: `tests/integration/test_seeking_ordnance.gd` (both harnesses; blast rows on both real player scenes). Task plan: `docs/plans/cmw5k4yjr00a2qs2xu2iw7gvd/3-plan.md`.

**Projectiles in fields (t8).** Heavy, guided ordnance bends; bullets fly true. `Hazards.bend_heading(heading, speed, pos, delta, scale)` turns a heading toward `heading · speed + accel_at(pos) · scale · delta` and returns the same unit vector (so the caller keeps its own speed, and every time / distance cap still holds) — the input itself, bit for bit, with no hazard, a zero scale, zero speed or nothing in reach. A family opts in by answering `hazard_pull_scale() -> float` and calling it only when `Hazards.count() > 0`: all five `EnemyRocket` kinds (`_heading`, after steering), `EnemyOrdnance` gravity and pursuit bombs (a mine answers 0.0 and never calls it, so Ph4's mine arithmetic holds), and the player's `homing_missile` / `WarheadMissile` (own `rotation` writer, so the nose follows). Not opted in: `EnemyBullet` rounds, the player `Bullet`, mines, beams. Tests: `tests/integration/test_hazard_projectiles.gd`.

Tests: `tests/unit/test_hazards.gd`, `tests/unit/test_hazard_field.gd`. Add hazard nodes with `add_child_autofree` so the
static registry is empty after each test. Plan: `docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md` §2.1.

### ProjectileLifetime — `projectile_lifetime.gd`

`ProjectileLifetime` (`class_name ProjectileLifetime extends Node`) is a projectile's world-space
lifetime: add it as a child of the projectile (the "host"). Three independent rules, each disabled
at its zero default: `max_time` (seconds since arming), `max_distance` (px from the origin — the
point where it armed, not the owner, which may move or die), and `use_world_rect` (expire on
leaving the mode's rect, via `EnemyWorld.projectile_world_rect()` — a no-op in Open Space or on any
Assault camera that is not a provider). It never frees anything itself: the first rule that trips
emits the host's `expired` signal exactly once (duck-typed via `has_signal("expired")`, so it has
no dependency on `EnemyBullet`) and latches until the next `reset()`. A pooled bullet recycles
through its pool's `expired` connection; an unpooled one frees itself through its own `expired ->
queue_free` wiring. `expire_now()` is an immediate, explicit trip through the same latch.

**It arms lazily** — on `reset()`, or on its own first physics tick, whichever comes first, never
in `_ready()` — because an unpooled projectile positioned at its muzzle only *after* `add_child()`
(the player's sniper shot) is never `reset()`; arming in `_ready()` would record the
wrong origin and never resolve the rect. `EnemyBullet` carries one with derived defaults
(`max_time = 18 s`, `max_distance = 2400 px`) that reproduce its old hardcoded arena-bounds check
exactly against every shipped enemy-bullet speed; a new, slower bullet source must be added to
`tests/integration/test_enemy_bullet_lifetime.gd`'s source list and the defaults re-derived.
**Container (Ph15 t24):** `BulletPool.resolved_container()` = the `container` export, else the nearest ancestor in `CONTAINER_GROUP` (`projectile_container`: `WaveManager.enemy_container` via its setter, the hub's `EnemyContainer` in `sector_hub.tscn`, every `EscortContainer`), else the old `get_parent().get_parent()` (logged under `--verbose`). Gate `tests/integration/test_bullet_pool_container.gd`.
`persist_after_owner_death` is built (Ph4) as a `BulletPool` `@export` (default false): with it on,
the pool's `_exit_tree()` hands in-flight bullets over (recycle callable disconnected, `expired ->
queue_free` one-shot) instead of `cancel_active()`, which ignores the flag. Pinned by
`tests/unit/test_bullet_pool.gd`. An empty pool's `acquire()` returns null on every call but warns
("Pool exhausted") only the first time that pool runs dry, and again only under `--verbose` (Ph10 t5:
a refused shooter asks every tick, and the repeats overflowed the harness's 1 MiB gate output).

### Shield — `shield_component.gd`, `bubble_shield.tscn`, ordering in `damage_reaction.gd`

`Shield` (`class_name Shield extends Node`, child named `ShieldComponent`) is a *discrete-charge* shield: each charge absorbs one whole hit regardless of damage. Exports: `max_temporary: int = 5`, `bind_progression: bool = false`, `permanent_charges: int = 1` (range 0..10). When `bind_progression` is true the permanent count comes from `ShipProgressionState` and tracks it; otherwise it uses `permanent_charges` (use this for racers/generic ships to avoid the autoload dependency). Key API: `consume_one() -> bool` (temp stack first, then permanent; returns true if a hit was absorbed), `add_temporary()`, `restore_all_permanent()`, `set_all_zero()`, `set_hacked(bool)`. Permanent charges regenerate one per `REGEN_INTERVAL_SEC = 5.0` of no damage. Emits `shield_state_changed(snapshot)` (keys `perm_active`, `perm_max`, `temp_count`, `hacked`) and `shield_pickup_collected`.

The visual `bubble_shield.tscn` (`BubbleShield extends AnimatedSprite2D`, animations `shield_idle` / `shield_pick_up` / `shield_break`) is wired automatically by `PlayerBase._setup_bubble_shield()` — it instantiates the scene under `SpriteAnchor` and calls `setup(shield_component)`. Do not add it manually.

Ordering: in `DamageReaction._on_received_damage` the sequence is **on_hit hook → flash → `shield.consume_one()` (return if absorbed) → `health.decrease()`**. In `PlayerBase._apply_damage` it is **invincibility check → `shield.consume_one()` → `temp_health.take_damage()` → `health.decrease()`**, with `damage_reduction` applied only against Health.

```gdscript
shield.consume_one()        # returns true and pops one charge if any available
shield.add_temporary()      # pickup adds a temp charge (false if at cap)
```

### DamageReaction — `damage_reaction.gd`

`DamageReaction` (`class_name DamageReaction extends Node`) is the drop-in "ship takes a hit" router for *generic* destructible ships. Add it as a child, then call:

```gdscript
# setup(health, shield, hurt_box, sprite)
@onready var reaction: DamageReaction = $DamageReaction
func _ready() -> void:
    reaction.setup($HealthComponent, $ShieldComponent, $HurtBox, $Sprite2D)
    reaction.on_hit = func(dmg): top_speed *= 0.9   # optional per-hit hook
    reaction.died.connect(_on_died)
```

`setup(health, shield, hurt_box, sprite)` connects `hurt_box.received_damage → _on_received_damage` and `health.amount_changed → _on_health_changed`, and creates an internal `ExplosionEffect`. On a hit it runs the optional `on_hit: Callable`, flashes `sprite` to `flash_color` (export, default `(1,0.4,0.4,1)`) over `flash_time` (`0.18`), consumes a shield charge if present, else decreases health. When health hits 0 it emits `died`, explodes, and frees the parent. Pass `null` for `shield` if the ship has none.

### Overheat — `overheat_component.gd`

`Overheat` (`class_name Overheat extends Node`, child named `OverheatComponent`) tracks weapon heat. Exports: `heat_limit: float = 20.0`, `cooldown_time: float = 10.0`. Call `increase_heat(amount)` on each shot; heat dissipates in `_physics_process` after a `_SHOOT_GRACE = 0.5 s` grace window with no shots. Emits `overheat(percentage)` (0–100). `PlayerBase._on_overheat_updated` forwards it to `EventBus.player_overheat_changed`.

```gdscript
@onready var overheat: Overheat = $OverheatComponent
func _on_shot_fired() -> void:
    overheat.increase_heat(2.0)   # heat per shot
```

### State machine — `state_machine.gd` + `state.gd`

`State` (`class_name State extends Node`) is the base contract: override `enter()`, `process_physics(delta)`, `exit()`, and emit `state_transition(next_state)` to request a change. `StateMachine` (`class_name StateMachine extends Node`) holds an exported `initial_state: State`. In `_ready()` it connects every child `State`'s `state_transition` signal to `change_state`, then enters `initial_state`. Each `_process(delta)` it calls `current_state.process_physics(delta)`. `change_state` ignores a transition to the same/null state, else calls `exit()` on the old (skipped when the machine is still idle, i.e. built with no `initial_state`) and `enter()` on the new. Its transition tracing is behind `OS.is_stdout_verbose()`.

Convention: states are child nodes of the `StateMachine` node; the **initial state is whatever the `initial_state` export points at**; per-entity state classes live in that entity's own folder (e.g. an `idle_state.gd` / `move_state.gd` / `dash_state.gd` set next to the player scene), each `extends State`.

```gdscript
# move_state.gd
extends State
func process_physics(delta: float) -> void:
    if Input.is_action_just_pressed("dash"):
        state_transition.emit(get_parent().get_node("DashState"))
```

### Ship modules — `ship_module_base.gd`, the 15 modules, `ship_module_state.gd`

> **Full per-module roster:** [`global/ship_modules/SHIP_MODULES.md`](../../../global/ship_modules/SHIP_MODULES.md) — id, class, slot, type, and effect for every module.

A *module* is a `RefCounted` strategy object (not a node) that mutates the player on equip. `ShipModuleBase` defines the contract and a central `static func create(id) -> ShipModuleBase` registry. Override points: `get_display_name`, `get_description`, `get_icon`, `get_slot` (`cockpit`/`armor`/`weapons`/`engines`), `apply(player)` (on equip), `remove(player)` (on unequip/scene change), `try_activate(player) -> bool` (H-key for active modules), `tick(player, delta)` (per-frame for the equipped active module, e.g. cooldown/expiry), `can_activate() -> bool` (report readiness *without* spending anything — mirrors `try_activate()`'s own guard, defaults `false`), and `is_open_space_boost_verb() -> bool` (defaults `false`; `true` marks a module as the open-space Shift boost's own upgraded tier, currently only `EngineBoostModule` — see below). Passive modules (e.g. `ArmorPlatingModule` adds +40 HP and +0.25 `damage_reduction`) only override `apply`/`remove`; active ones (e.g. `TrajectoryCalcModule`, `EMPBlastModule`) implement `try_activate`/`tick`.

**`EngineBoostModule` is the one module `OpenSpacePlayerShip` treats specially.** Equipping it into `&"engines"` re-partitions the ship's `BoostMeter` from one continuous bar (`tanks = 1`) into 3 discrete tanks (4 once `ShipProgressionState.boost_charge_count` is maxed) — `OpenSpacePlayerShip._update_boost_tanks()`, called from the existing `module_equipped`/`module_unequipped` wiring, so the tier switch needed no new state. With it equipped, Shift (`_step_boost()`'s press branch) stops running the default hold-to-boost model and instead spends one tank (`BoostMeter.try_spend_tank()`) to fire the module's own burst — gated on `can_activate()` *before* the spend, so a press during the module's 2 s cooldown costs nothing (the module's own retrigger floor is shorter than the ship's, so spending first would burn a tank for an activation that was always going to refuse). `is_open_space_boost_verb() == true` is also what makes `OpenSpacePlayerShip._input`'s H-key loop skip this module in open space — Shift already pays for the same burst there, so leaving H wired would fire it for free; `AssaultPlayer`'s own H loop does not consult this at all, so Boost Drive still fires on H in assault, where there is no Shift boost to conflict with.

`ShipModuleState` persists which module id is equipped/unlocked per slot (`SLOT_MODULES` lists the valid ids; the registered ids are: cockpit `trajectory_calc`/`emp_blast`/`ai_targeting`/`cockpit_heal`; armor `armor_plating`/`parry`/`shield_overload`/`final_resort`; weapons `overclock`/`plasma_nova`/`overheat_nullifier`/`pierce`/`shooting`; engines `warp`/`engine_boost`). All 15 module scripts are registered in `create()` (one class per id).

**The unlock gate.** `equip(slot, id)` validates the slot, then the catalogue, then `is_unlocked(slot, id)` — a module the player has not recovered cannot be installed. `&""` (unequip) is exempt at every layer, so a slot can always be cleared; a gate that could trap a module in a slot would be worse than no gate. `ShipModuleUnlockerPickup` is the only writer of the unlock store, and the sector hub carries one unlocker for every module (see [`open_space.md`](./open_space.md)). `_load()` grandfathers a module that is equipped but not unlocked — that is every save written before the gate existed — appending it to the slot's unlocked list rather than confiscating a loadout the player is flying with; the append is guarded on `!= &""` and `not in list`, so it neither pollutes the store with the `&""` sentinel nor duplicates on every boot.

In the ship menu, `ModuleList` shows locked modules greyed rather than hiding them, prefixes their description with `LOCKED — recover this module's unlocker to install it.`, and makes `confirm()` a defined no-op on a locked row — the same shape `MissionSelectMenu` already uses for a locked mission. Row 0 (`&""`/None) is never locked.

### Ship menu — `player_menu/player_menu.gd` (`PlayerMenu`)

Tab opens it and pauses the game. Three columns, WASD to move and Space / F to pick: main weapons, sub-weapons and
ship modules (the last opens `ModuleList`). `connect_states(weapon, rocket)` is called by `MissionHud`; the menu keeps
neither state, it reads and writes `LoadoutState` only. The main column is `UpgradeState.unlocked_ids()`, each row's name
and icon from the mode's `.tres`, and rebuilds on `unlocked_changed`. The sub column is `SubWeaponResource.ALL_IDS` (name
and icon from its `.tres`, [assault.md](./assault.md)). Confirming a weapon row flies that weapon
(`_equip_and_activate()`): the slot holding it becomes active; a weapon in no slot goes into the first empty slot of its
kind, or replaces the active one when all three are full. The highlighted row of each column is
`LoadoutState.get_active_id(kind)`, refreshed on `active_changed`. Gate `tests/integration/test_player_menu_loadout.gd`.
The loadout frames and slot picking are designed, not built: until then this is the only way to equip a weapon.

**Loadout slot look (`player_menu/loadout_slot_style.gd`, `LoadoutSlotStyle`; nothing draws with it yet).** `FRAME` is
`loadout_slot_frame.png`, a white copy of the module frame to be tinted with a state colour (never tint the teal art: teal
times pink is darker than teal); `EMPTY_ICON` is `icon_empty_slot.png` (brackets and a plus on the plate colour). Colours:
`PLATE`, `RESTING`, `EMPTY`, `CURSOR` (yellow), `ASSIGNING` (pink), `ACTIVE_MARK`, and `frame_color(assigning, cursor,
empty)` picks a frame's (first true argument wins, else `RESTING`). Gate `tests/unit/test_loadout_slot_art.gd` (contrast
against the menu backgrounds).

### Lore Logs reader — `pause_menu/lore_log_list.gd` (`LoreLogList`), `lore_log_list_item.gd`

A fourth `PauseMenu` option (`Option3`, present in both `mission_mode` states) opens a full-catalogue
reader over `LogState`: every entry from `LogState.all_ids()` gets a row in catalogue order, found
ones show their real title and — once the cursor lands on them — their full body, unfound ones show
a `???` title and a locked placeholder body. The header reads `Lore Logs — <collected> / <total>`.
It reuses `ModuleList`'s locked-row modulate language (`LoreLogListItem` — title only, no icon, no
equipped tint, since nothing here is ever installed) but **pages instead of truncating**:
`ModuleList.MAX_ITEMS = 8` silently drops any row past the 8th, which is fine for a module slot list
that never grows past a handful of options but wrong for a log catalogue expected to outgrow one
screen. `LoreLogList.PAGE_SIZE = 8` instead splits the catalogue into fixed-size pages —
`menu_left`/`menu_right` change page (header appends `(Page P/N)` when there's more than one),
`menu_up`/`menu_down` move the cursor within the current page. There is no separate "confirm to
read" step; navigating already reveals a row's body, the same way `ModuleList._refresh_cursor()`
shows a hovered row's description.

`PauseMenu` owns opening/closing it directly (`_lore_logs_open: bool`, mirroring
`PlayerMenu._module_list_open`) rather than the reader emitting a `closed`/`cancelled` signal:
while it's open, `_unhandled_input` routes `menu_up/down/left/right` to the reader and absorbs
everything else (`menu_confirm` included — it must never fall through to `_confirm()` and
re-trigger `_lore_log_list.open()`), and `ui_cancel` closes the reader back to the option list
instead of closing the whole pause menu.

### Settings panel — `pause_menu/settings_panel.gd` (`SettingsPanel`)

`Option4` = **Settings**, which opens a second sub-overlay with exactly the same
`open()`/`close()`/`navigate(dir)` shape as `LoreLogList` and the same routing rules
(`_settings_open: bool`; while open `_unhandled_input` absorbs **all** menu input, `menu_confirm`
included, and `ui_cancel` returns to the option list rather than closing the pause menu). It adds
one verb the reader does not have: `cycle(dir)`, bound to `menu_left`/`menu_right`.

Settings was **appended before Exit Game, not inserted elsewhere**, so Exit Game stays last where a
player expects it — which moved Exit Game from `Option4` to **`Option5`** in both
`pause_menu.tscn` and `open_space_pause_menu.tscn` (the two scenes duplicate their option nodes
rather than sharing them, and their row geometry differs: mission rows sit at
`110/178/244/310/376/442` under a container at `y = 184`, open-space rows at `112/—/—/178/244/310`
under a container at `y = 226`, with `Option1`/`Option2` bare `Node2D`s carrying no `Label` child
at all — never loop `get_node("Label")` over `_options` in that scene).

One row today — **Open-Space Steering: Mouse Aim / Classic (A/D)** — cycling straight into
`SettingsState.set_open_space_scheme()`, which owns validation, persistence and the change signal.
`_refresh()` re-reads the store on every `open()` and every `cycle()` rather than caching, because
the panel is built with the pause-menu scene long before anyone opens it. A second row is another
entry in `_rows` plus another branch in `cycle()`; there is deliberately **no generic settings
framework**, which for a single two-valued key would be pure churn.

The row is shown in **all three modes**, not just open space: it is a stored preference, and hiding
it during a mission would mean flying back to the hub to change your controls. The label names its
scope, which is what keeps it from being a discoverability trap.

Gated by `tests/integration/test_pause_menu_settings.gd`, whose load-bearing case drives the **live**
`SettingsState` through `menu_right` — a settings row with an empty handler passes every "is it
visible and labelled" assertion, the same placement-only trap `test_weapon_unlock_sources.gd`
records for pickups.

To add a new module:
1. Create `global/ship_modules/foo_module.gd` (`class_name FooModule extends ShipModuleBase`); override `get_slot`, names/icon, and `apply`/`remove` (+ `try_activate`/`tick` if active).
2. Add a `match` arm in `ShipModuleBase.create()`.
3. Add its id to the slot's list in `ShipModuleState.SLOT_MODULES` **and** to the `ShipModuleUnlockerPickup.Module` enum.
4. Place a `ship_module_unlocker_pickup.tscn` instance that grants it. This is **not optional** since the unlock gate landed: a module with no unlocker is a row the player can see and can never install. `tests/integration/test_module_unlock_sources.gd` fails if you skip it.

```gdscript
class_name FooModule
extends ShipModuleBase
func get_slot() -> StringName: return &"weapons"
func apply(player: Node) -> void:
    player.set("damage_multiplier", player.get("damage_multiplier") + 0.2)
func remove(player: Node) -> void:
    player.set("damage_multiplier", player.get("damage_multiplier") - 0.2)
```

### Effects — `hit_effect.gd`, `explosion_effect.gd`, `thruster_effect.gd`, `low_health_smoke.gd`, `rocket_trail.gd`, `wreck_sparks.gd`

All are `Node2D` wrappers around `CPUParticles2D` (`WreckSparks` extends it). Set their `@export`s *before* `add_child()` so `_ready()` reads them.

- **`HitEffect`** — one-shot burst on damage. Call `burst()` from the hit handler. Exports include `amount: int = 10`, `lifetime: float = 0.25`, `color`, velocity/scale ranges.
- **`ExplosionEffect`** — bigger one-shot burst on death; call `explode()` just before `queue_free()`. Resolves its **actor** by walking up from its own parent to the nearest `Node2D` ancestor — so it may sit under a non-`Node2D` behaviour node (`DamageReaction`) without losing its position — and spawns particles at that actor's world position, into that actor's parent by default. `explode(at, container)`: `at` (optional `Vector2`) overrides *where* the blast lands, for entities whose death is a chain of blasts across a large hull rather than one central burst (`BossDeathSequence`); `container` (optional `Node`) overrides *what it lands in*, for an actor whose default parent is not a safe home (an `EnemyModule` part, whose particles would otherwise die with the hull or inherit its spin). Both default to the historic behaviour when omitted. A `container` that is null, freed, or outside the tree falls back to the actor's parent. If no `Node2D` ancestor exists at all, it `push_warning()`s and does nothing, rather than failing silently. `always_process: bool = false` lets the player death burst render while paused.
- **`ThrusterEffect`** — continuous engine flame. Call `set_state(state)` each physics frame with `State.{IDLE,THRUST,BOOST,POWER,BOOST_PANEL}`; transitions are instant and de-duplicated.
- **`LowHealthSmoke`** — call `setup(health)` after `add_child()`; it connects `health.amount_changed` and emits smoke automatically when HP ≤ `threshold` (default `0.3`) and `current > 0`. `deactivate()` stops it. `refresh()` applies the current HP at once, for a caller that adds it in answer to the very change `setup()` was too late for. Its particles have zero gravity (`CPUParticles2D` pulls down by default), so the wisps drift up. The same component is the plain ships' smoke, the damaged parts' `Sparks` and the player's Assault fighter's.
- **Plain ships smoke when nearly dead (Ph19 t18).** `BaseEnemy._maybe_start_smoke()` (from `_on_health_changed()`) creates a `LowHealthSmoke` the first time HP is ≤ `SMOKE_HEALTH_RATIO` 0.35, emission radius a third of the body circle (a rectangle body: the circle inside it); a repair above 35 % stops it, death stops it before the explosion. Not on a ship without an `EnemyMover` (structures), with a `ModularHull` (parts spark) or with `max_health` under `SMOKE_MIN_MAX_HEALTH` 40 (swarm, razor and twin-laser drones). Rows in `tests/integration/test_base_enemy.gd`.
- **`WreckSparks`** — a wrecked weapon part's bursts (6 particles every 0.6–1.4 s), configured in code, off by default, `start()` / `stop()` / `is_running()`. `WreckSparks.attach(parts)` adds one under each WEAPON part and starts it on `destroyed` (the Carrier and the Heavy Gunship only). Own generator and `use_fixed_seed`, so its bursts draw nothing from the global random stream.
- **`RocketTrail`** — continuous world-space trail; add under a rocket scene. `offset_behind: float = 8.0` places it behind the nose.
  `set_colors(birth, death)` recolours its ramp at any time (a hijacked homing rocket turns it amber); `birth_color()` reads the live ramp.

```gdscript
# In an entity's _setup_effects():
var hit := HitEffect.new()
hit.color = Color(0.4, 0.8, 1.0)
add_child(hit)
# ...later, in the hit handler:
hit.burst()
```

### PlayerBase — `player_base.gd`

`PlayerBase` (`class_name PlayerBase extends CharacterBody2D`) is the shared base for every player implementation. In `_ready()` it adds itself to group `"player"`, then `_setup_components()` + `_setup_effects()`. It:

- Resolves and wires components: `$HealthComponent`, `$ShieldComponent`, `$OverheatComponent`, optional `TempHealthComponent`; connects health → `_on_health_changed` (→ `EventBus.player_health_changed`) and overheat → `_on_overheat_updated` (→ `EventBus.player_overheat_changed`).
- Owns the unified damage path `_apply_damage(damage)`: post-hit invincibility (`invincibility_sec = 0.5`), then shield → temp-HP → health, with `damage_reduction` applied only against health.
- Holds the multipliers/flags that ship modules write: `damage_multiplier`, `fire_rate_multiplier`, `damage_reduction`, `overdrive_active`, `can_attack`, `pierce_module_active`, `engine_boost_active`.
- Provides the temporary damage buff API (`apply_temp_damage_buff(bonus, duration)`, persisted via `SessionState`), the bubble-shield auto-setup, and knockback helpers (`apply_knockback`, `is_knockback_active`, `apply_knockback_motion`).
- Provides the disruption hooks other systems apply by duck type: the Phase 7 boost disruption and EMP (`apply_boost_disruption`, `apply_emp`) and the Phase 9 ability lock (`apply_ability_lock`, `abilities_locked`, `allow_ability_press`; see *Ability lock* under *Hazards* above), all stepped by `_step_disruption(delta)`, which both ships call first in `_physics_process`.
- Calls `SessionState.apply_to(self)` to restore cross-level temp buffs on spawn.

Subclasses call `super()` in `_ready()` (and in the overridable hooks `_setup_effects`, `_on_health_changed`, `_on_overheat_updated`) then add mode-specific behaviour.

## 6. Pickups & resources

### Pickups (`global/pickups/`)
`PickupBase` (`class_name PickupBase extends Area2D`) connects `body_entered`; when a body in group `"player"` enters, it casts to `PlayerBase` and, if that succeeds, calls `_collect(player)` exactly as before — subclasses override `_collect(player: PlayerBase)` / `_get_dialog_text`, and none of the 10 concrete pickups below changed. If the cast fails (the body is in group `"player"` but is not a `PlayerBase` — currently only the infiltration player), it instead calls the opt-in fallback hook `_collect_any(body: Node2D) -> bool`, whose base-class default returns `false` and leaves the pickup completely untouched (no free, no notification) — the same no-op as before this hook existed. A subclass meant to work against a non-`PlayerBase` body overrides `_collect_any` and returns `true` when it handles the pickup. Either path then checks `@export var persistent_id: StringName` (empty by default, matching every pickup today): if set and `PickupState.has_collected(persistent_id)` is already true, the pickup silently `queue_free()`s without re-running `_collect`/`_collect_any` — this is what stops a one-time pickup placed in a replayable mission (an assault restart does `get_tree().reload_current_scene()`, respawning every static child fresh) from re-granting itself. `PickupState` (`global/autoloads/pickup_state.gd`, autoload) is the persisted "ever collected" store behind it, modeled on `LogState`'s save shape. Then, same as before: shows a notification via `DialogPlayer` if `_get_dialog_text()` is non-empty, then `queue_free()`s.

**A pickup/interactable Area2D also only ever sees a body whose `collision_layer` overlaps its `collision_mask`** (every pickup scene and `InfoLogInteractable` use `collision_mask = 4`, the `"environemnt_player"` layer) — the group/cast check inside the handler is a second, independent gate that only runs once the signal has already fired. `assault/scenes/player/player_fighter.tscn` sets `collision_layer = 4` on its body; `infiltration/scenes/entities/player/player.tscn`'s `CharacterBody2D` now does too (added alongside its `"player"` group membership — see Interactables below). Concrete pickups:

| Pickup | Effect |
|---|---|
| `health_tank_pickup.gd` | `health.increase(40)` |
| `armor_and_health_pickup.gd`, `armor_tank_pickup.gd` | restore armor (shields) and/or health |
| `ship_shield_up_pickup.gd` | `ShipProgressionState.add_permanent_shield()` (permanent slot) |
| `ship_boost_up_pickup.gd` | `ShipProgressionState.add_boost_charge()` (open-space Shift-boost capacity, +1, capped at `MAX_BOOST_CHARGES`) |
| `temporary_shield_up_pickup.gd`, `temporary_health_up_pickup.gd`, `temporary_health_shield_up_pickup.gd` | add temp shield charge / temp-HP stack (persisted by `SessionState`) |
| `temporary_damage_up_pickup.gd` | `player.apply_temp_damage_buff(0.5, 15.0)` |
| `ship_module_unlocker_pickup.gd` | `ShipModuleState.unlock(slot, module_id)`; inspector-selectable `module_slot` / `module_id` enums |
| `weapon_mode_unlocker_pickup.gd` | `UpgradeState.unlock(weapon_id())` — grants one main-weapon mode permanently; inspector-selectable `weapon` enum (`SNIPER_SHOT`, `SPREAD`, `GATLING`, `MINING_LASER`). Dialog line reads `display_name` off the mode's own `.tres`. |
| `lore_log_pickup.gd` | `LogState.collect_next()` — no `@export`, deliberately anonymous like `LogState`'s own model: grants whichever catalogue entry has the lowest `sequence` and isn't collected yet, regardless of where in the world it was found. Dialog line names the entry title, or is empty (no notification) once the catalogue is exhausted. Placed 3 times in `open_space/scenes/levels/sector_hub.tscn`, one per `global/resources/logs/entries/*.tres` — see [`open_space.md`](open_space.md) → 3.1. |

Each has a matching scene under `global/pickups/scenes/`.

### Interactables (`global/interactables/`)
Deliberately **not** under `pickups/` and **not** a `PickupBase` subclass: `InfoLogInteractable`
(`class_name InfoLogInteractable extends Area2D`) is input-driven and never consumes itself, the
opposite of a pickup's free-on-contact contract. It represents an **information log** — a tablet,
terminal, or scrap of hull carrying one-time flavor text that is never stored and never counted
toward completion (contrast `LogState`'s lore logs, above). `body_entered`/`body_exited` (filtered
to group `"player"`) track how many player bodies currently overlap it and show/hide a child
`PromptLabel` accordingly; `_unhandled_input` fires on the `interact` action (bound to **F** in
`project.godot`) while a player is in range, guarded by `DialogPlayer.is_active` exactly like
`PickupBase._show_notification()`'s busy-guard. Firing builds a one-line, `INSTANT`, `INNER_THOUGHT` `DialogScriptResource` with
`pause_gameplay = false` via its own `_build_script()` (mirrors `PickupBase`'s notification
construction rather than sharing code with it — the two call sites' lifecycles differ enough,
and it's only two of them, that extracting a shared helper wasn't worth touching an unrelated
file for) and hands it to `DialogPlayer.play()` — nothing frees the node or marks it "read," so
interacting again replays the same message.
Physics layers: `collision_layer = 2` (`environment_interactable`, named for exactly this kind of
object in `project.godot`), `collision_mask = 4` (`environemnt_player` — the same mask every
pickup scene uses to detect the `open_space`/`assault` player bodies, which set
`collision_layer = 4` on their main shape). The shipped scene,
`global/interactables/scenes/info_log_interactable.tscn`, carries no sprite by design — "tablet",
"terminal", and "scrap of hull" are different physical dressings for the same interaction
contract, so a placement site adds its own `Sprite2D` child and sets `message`/`prompt_text`.
`infiltration/`'s player is now in group `"player"` (`player.gd::_ready()`) and on
`collision_layer = 4` (`player.tscn`), matching what this interactable and every `PickupBase`
scene require to detect it — both were needed together; the group alone does not make the
Area2D's `body_entered` signal fire at all. `assault/scenes/levels/edelia/1/level_1.tscn` and
`infiltration/scenes/levels/TestIsometricScene.tscn` each place one `InfoLogInteractable`
(node name `LogRecord`) as a static scene child, proving both placements — see
`tests/integration/test_log_record_mission_placement.gd`. `open_space/scenes/levels/sector_hub.tscn`
places two more (`InfoLogHubTerminal`, `InfoLogVoeterWreck`, each with its own `message`) — see
[`open_space.md`](open_space.md) → 3.1 and `tests/integration/test_hub_log_placement.gd`.

**Unlocker pickups are the only unlock source in the game.** Neither `ShipModuleState` nor `UpgradeState` is written from anywhere else, so a module or weapon mode with no unlocker placed in the world is content the player can see and never reach. Both benches live in `open_space/scenes/levels/sector_hub.tscn`, and both pairings are invariant-tested — `tests/integration/test_module_unlock_sources.gd` and `tests/integration/test_weapon_unlock_sources.gd`. The weapon exception is `UpgradeState.STARTING_IDS` (`[&"default"]`), seeded on a fresh profile.

### Resources (`global/resources/`)
Pure-data `Resource` types (shareable `.tres` assets; runtime state is kept out of them so multiple ships can share one asset).

- **attack/** — `AttackPatternResource` (base; `fire_interval = 0.8`, `start_delay = 0.0`, abstract `fire(ship, pool)`). Subtypes: `forward_attack_pattern` (straight up, exports `bullet_damage`, `spawn_offset`), `aimed_attack_pattern`, `gatling_attack_pattern`, `radial_attack_pattern`. Usually driven at runtime by `AttackController` (holds the per-ship timer), but a pattern is just a `fire(ship, pool)` call — `FortressBrain` builds a `RadialAttackPattern` at runtime and calls `fire()` from its own tick for the core ring.
  - `radial_attack_pattern.gd` (`RadialAttackPattern`) fires `bullet_count` bullets spread around `base_angle` in one shot, and covers both boss shapes in one resource: **`arc >= TAU` is a full ring** (spacing `TAU / count`, no duplicate at the seam) and **`arc < TAU` is a fan** of that width *centred* on the base direction (spacing `arc / (count - 1)`). `aim_at_player` adds the angle to the player (`Vector2.DOWN` fallback); `spawn_radius` offsets each bullet **along its own angle**, so a ring emerges from the hull rim and a fan from the barrel mouth. `bullet_count <= 0` fires nothing.
    ⚠️ Unlike its two siblings it **deliberately ignores `ship.rotation`** — `base_angle` is absolute world space and the caller owns any precession. A boss hull spins while its core ring fires (the Space Fortress's `critical` spin; first the retired station's 0.5 rad/s laser phase, where folding in the hull rotation would have added ~1.6 ring spacings of uncontrolled drift per ring). Pinned by `tests/integration/test_radial_attack_pattern.gd`.
- **movement/** — deleted in Phase 15 t23 (`MovementResource` and its subtypes; Assault ships fly `EnemyRoute`s).
- **formation/** — `FormationResource` (base; `compute_slots() -> Array[FormationSlot]`, each slot an `offset` + `delay`). Subtypes: `line`, `v`, `w` (`WFormation`, Ph3: centre first, odd slots trailing at `−depth`, delay growing outward), `wedge`, `diagonal`, `cluster`. `WaveManager` spawns one ship per slot. **A formation is a spawn layout, not a behaviour**: for an AI enemy it only decides where and when the ships appear — their squad roles come from `SquadController` afterwards.
- **waves/** — `WaveResource` (`trigger_time` + `entries`), `SpawnEntryResource` (one ship/formation: `ship_scene`, `base_offset`, `spawn_delay`, `route` fields, optional `formation`, `initial_props`).
- **levels/** — `LevelSection` (one timed segment: `background_phase`, `transition_in_duration`, section-relative `waves`, `end_condition` ∈ {DURATION, WAVES_COMPLETE, ENEMIES_CLEARED}, `duration`) and `BackgroundPhase` (target alphas/scales/timings for the background renderer to tween toward).
- **logs/** — `LogEntryResource` (`id`, `title`, `body`, `sequence`). One `.tres` per lore-log
  entry; the catalogue is whatever sits in `entries/` at runtime — `LogState` sweeps the directory
  rather than reading a hand-written list, so a new entry needs no registration anywhere else.
- Top-level: `ship_config.gd`, `score_config.gd`, `skill_challenge_resource.gd` configure ship stats, scoring tuning, and skill-challenge windows respectively.

#### `ShipConfig` and per-instance config resources

`ShipConfig` (`global/resources/ship_config.gd`) is the base of all ten entity configs
(`max_health`, `collision_damage`, `score_value`, `counts_toward_wave_clear`,
`counts_as_escape`). Every entity declares
`@export var config: XConfig = load("res://.../x_config.tres")`, and `ResourceLoader` caches by
path — so without help, **every entity of a type in the process would hold the same object**, and it
would be the same object a test's `preload()` returns. Writing one enemy's `config.max_health` then
rewrote the shipped balance data for every other live enemy of that type and for the rest of the
process.

The *Hazards* group also carries the death wreck: `wreck_chance` / `wreck_size`, `explosive_wreck_chance`, and `capital_wreck`
(`&""` for an ordinary ship; the kind of broken hull the four capital ships leave through `BaseEnemy._maybe_leave_wreck()`,
see [assault.md](assault.md) → *Capital wreck pieces*).

`ShipConfig.privatise(node)` swaps a node's `config` for a `duplicate()` of it, and is called from
**both** `_init()` and `_enter_tree()` on `BaseEnemy` (`assault/scenes/enemies/base_enemy.gd`) and
`AllyFighter` (`assault/scenes/allies/ally_fighter/ally_fighter.gd`). Both hooks are needed:

- `_init()` runs before `instantiate()` returns, so `config` is private for writes made **before**
  the entity enters the tree — which is where `wave_manager.gd:177-181` applies `initial_props`,
  deliberately. An `_enter_tree()`-only copy would leave the project's own spawn-override idiom
  writing to the shared resource.
- `_enter_tree()` catches a `config` that a `.tscn` override or `initial_props` substituted in after
  the constructor, and still runs before any **child's** `_ready()` — which a boss's behaviour children depend
  on (the Space Fortress's `DeathSequence` reads its host's `config` in its own `_ready()`).

They compose because `duplicate()` blanks `resource_path`, so a blank path *is* the marker of an
already-private copy and the second call is a no-op.

**The copy is shallow**, which is complete only while every config class stays flat — a `Resource`
inside an `Array`/`Dictionary` is never duplicated, not even by `duplicate(true)`.
`tests/integration/test_config_instance_isolation.gd` asserts the isolation, the value-identity
against each shipped `.tres`, and that flatness, and it finds entities by directory sweep so a new
enemy cannot escape it. **The object `load()`/`preload()` returns is still process-wide** — read it,
never write to it. Two windows stay open and are written up in that test's header:
`Node.duplicate()` hands two nodes one private copy, and `entity.config = load(...)` on an entity
already in the tree fires neither hook. Neither is reachable from non-addon code today.

#### Enemy difficulty: the seam, the maps and the applier (Phase 16 t3)

Difficulty (Easy / Normal / Hard / Very Hard, `EnemyDifficulty.Level`, `global/enemy_ai/enemy_difficulty.gd`) changes **behaviour
numbers on an enemy's private config copy**, never HP, damage, speed, size, reach or upper-bounded warnings. Plans:
`docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md` §2.3-§2.5 (epic) and `docs/plans/cmxzvsae600vppk2xiug053oh/3-plan.md` (t3).
Nothing here was play-tested; every number is judgement.

- **The seam** (`base_enemy.gd`). `privatise_config()` (public; called from `_init()` and `_enter_tree()`) wraps
  `ShipConfig.privatise(self)` (unchanged) and remembers, whenever `config` still holds a saved `.tres`, that resource as
  `_shipped_config`, so a `.tscn` that reassigns `config` after `_init()` (Hacker Disruptor, Heavy Emplacement, Sector / Pulsed Jammer)
  is captured as shipped; an unsaved config substituted later serves as its own shipped values. The **first** `_enter_tree()` resolves
  the level, in order: a child answering `has_method(&"finish_route")` (a `RouteFollower`, never named there) → NORMAL; else
  `difficulty_override` (≥ 0; out of range → `push_error`, NORMAL); else `EnemyDifficulty.current()`. Off Normal it calls
  `EnemyDifficulty.apply(config, shipped, level)` and then the virtual `_on_difficulty_applied(level)`, before any child's `_ready()`
  and the root's own. `difficulty_level()` reports the level (NORMAL until resolved). Once per enemy; a re-parent changes nothing.
  **At NORMAL nothing is read or written.** Children an enemy spawns resolve their own level the same way.
- **An Assault mission stamps `difficulty_override`** (t10a): the level director reads the difficulty once at load,
  `WaveManager.difficulty` writes it on every wave spawn and `TurretGroup` on its members, so a setting changed mid-mission waits for
  the next one. Layout `difficulty_mask`s: [assault_levels.md](assault_levels.md) → *Difficulty variants*.
- **The maps** are consts in a config (or weapon) script: `DIFFICULTY_LEVERS { field: category }`, `DIFFICULTY_VALUES { field:
  [easy, normal, hard, very_hard] }` (absolute; the Normal entry is the shipped default), `DIFFICULTY_FLOORS` / `DIFFICULTY_CEILINGS
  { field: number }`. GDScript 4 rejects a subclass const named like its parent's, so a subclass adds a **suffixed** one
  (`DIFFICULTY_LEVERS_BURST_CANNON`). `EnemyDifficulty.merged_maps(script)` walks base → leaf and merges every own constant named
  exactly a prefix or `<prefix>_…` (a later script wins per field; a non-Dictionary constant is skipped), returning read-only
  `{levers, values, floors, ceilings}` cached per `Script` (not in the editor). **`ShipConfig` declares no map.**
  `SettingsState.DIFFICULTY_VALUES` (the saved names, an Array) shares the prefix and is not a map.
- **The applier** (`apply()`; `apply_to_object(obj, level)` takes the object's current values as shipped, for weapon objects, once on
  fresh values): (1) a field whose private value differs from the shipped one was written before `add_child()` and is left alone (types
  compared first: `==` across types is a script error in Godot 4); (2) a value entry is written only if the shipped value equals the
  Normal entry (a variant `.tres` keeps its own); (3) multipliers `shipped × FACTORS[category][level]`, `accuracy` = Easy × 0.5, Hard /
  Very Hard + 0.15, clamped 0..1; (4) an int rounds and never reaches 0 from ≥ 1, a bool only through values; (5) floors (global
  telegraph 0.25 s, decision 0.1 s, or the field's own, the larger) and ceilings, each capped on the shipped side (effective floor =
  min(floor, shipped), effective ceiling = max(ceiling, shipped)); (6) a malformed entry (missing field, non-numeric lever, unknown
  category, accuracy on an int, a value entry not an Array of 4 of the field's type, a non-numeric bound) is a `push_error` that skips
  that field or bound only.
- **`EnemyDifficulty.map_issues(script)`** is the pure validator (no `push_error`): one line per defect, a superset of rule 6 (also a
  non-Dictionary map constant, a field tagged twice in one script, a field in both levers and values, a floor / ceiling on a non-lever,
  and `*_min` / `*_max` lever pairs with different categories or unordered bounds). A clean script never errors at runtime.
- **Pools grow, never shrink:** a family whose scene `BulletPool`s are sized from a tuned field overrides `_on_difficulty_applied` and
  sets `pool_size = maxi(pool_size, …)` from a `static func difficulty_pool_sizes(cfg) -> Dictionary` on its root script (reach nodes
  with `get_node()`: `@onready` vars are still null there). The fixture enemy shows the shape.
- **Tests that write config fields on a variant scene** before `add_child()` call `enemy.privatise_config()`, never
  `ShipConfig.privatise(enemy)`: a copy made behind the seam's back makes the written values the shipped ones, so a non-Normal level
  scales them (harmless at Normal; `test_hijack_pulse.gd` / `test_enemy_dual_mode.gd` still use the old call).
- **Gates:** `tests/integration/test_difficulty_seam.gd` (37 rows on the two-level fixture `tests/fixtures/difficulty/`: every
  category, floors, ceilings, ints, values, the merge, resolution incl. a real `RouteFollower`, the variant capture, the pool hook, the
  broken-map fixture's 17 `map_issues()` lines and 10 runtime errors), `test_difficulty_identity.gd` (every
  `assault/scenes/enemies/<dir>/<dir>.tscn` × four levels: `Health`, `EnemyModule`, `ArmorPlate`, `EnemyShield`, `HitBox` and every
  untagged config field equal Normal's, a `BulletPool` read as its distinct (round scene, damage) set; the forbidden-field sweep
  `FORBIDDEN_FIELDS` over every production map). `tests/helpers/difficulty_inequalities.gd` is the fairness-inequality registry
  (`rules()`, `evaluate(rule, entity)`; static checks only, never a lambda), evaluated per difficulty by t13; t4 registered
  `fighter_cover_budget` (all four levels) and `gatling_assault_deferral` (NORMAL only: an Easy Gatling window is 2.53 s, and a level's Gatlings are route ships);
  t5 added `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake`, `sniper_rail_pool` (all four) and `ram_assault_deferral` (NORMAL only: an Easy
  Ram's wind-up + charge is 2.295 s, and a level's Rams are route ships);
  t6 added `corvette_assault_deferral`, `mine_layer_lead_cycle` and `hacker_assault_one_pulse` (below).
- **Small craft (Phase 16 t4).** `FighterConfig`, `GatlingInterceptorConfig`, `RazorDroneConfig` and `SwarmDroneConfig` carry the first family
  maps (plan §2.6): telegraphs, cooldowns, accuracy / spread, squad waits, decision times and prediction leads, plus Razor's absolute
  `fake_chance` / `reverse_chance`. Promoted from brain consts to config fields (the consts stay as the Normal defaults, a test pins
  equality): Fighter `aim_lead_min` / `aim_lead_max` / `reaction_lead`, Gatling `aim_lead_*` / `convergence_lead_*`, Swarm `boost_lead`
  (the brain reads a `boost_lead` var), Razor `pulse_accuracy` (was `pattern.accuracy = 0.0`). `Fighter` and `GatlingInterceptor` override
  `_on_difficulty_applied()` and size their pools from `static difficulty_pool_sizes(cfg)`, which reads the round's lifetime without
  instancing it (`EnemyRounds.lifetime_of()`, off the scene state) and, for the Gatling, `min_window_period_of(cfg)`. Gate
  `tests/integration/test_difficulty_small_craft.gd`.
- **Specialists A (Phase 16 t5).** `SniperConfig`, `RamCorvetteConfig` and `BomberConfig` (plan §2.7). Sniper: aim time (floor 1.0),
  `break_min` / `break_cap` / `settle_cap` (promoted from `SniperBrain.SETTLE_CAP`), aim tracking rate, and Very Hard absolutes
  `decoy_telegraph`, `min_bearing_change` 60, `random_candidates` 5, `seed_jitter` 25 (`lock_seconds`, `relocate_cap` untagged). Ram:
  wind-up (floor 0.625), `lead_min`, wind-up tracking rate, `line_up_cap` (floor 0.42), stagger (`lead_max`,
  `windup_track_fraction` untagged). Bomber: re-plan / approach / reposition times, `min_run_period`, `lead_factor` (ceiling 1.0),
  `horizon`; ordnance timings and guidance untouched. `Bomber` overrides `_on_difficulty_applied()` with
  `static difficulty_pool_sizes(cfg)` (mines `pool_size_for(MINE)`, each bomb pool `maxi(4, ceil(bomb max_time / min_run_period))`).
  Gate `tests/integration/test_difficulty_specialists_a.gd`.
- **Specialists B (Phase 16 t6).** `MissileCorvetteConfig`, `SupportShipConfig`, `MineLayerConfig`, `HackerFrigateConfig`,
  `LaserTenderConfig` and `TwinLaserDroneConfig` (plan §2.8; per-level tables in each `ENEMY.md`): telegraphs, attack periods, leads
  and decision times. Frozen: the Support Ship's repair / shield numbers, the Mine Layer's mine timings, weights and caps, beam
  numbers. Very Hard adds the Hacker's `pulse_lock_seconds` 1.0 (the Disruptor keeps its 1.5). `MissileCorvette` overrides
  `_on_difficulty_applied()` with `static difficulty_pool_sizes(cfg)` (`EnemyRocketScenes.pool_size_for` per kind). Registry rules
  added: `corvette_assault_deferral` (NORMAL), `mine_layer_lead_cycle` (all four), `hacker_assault_one_pulse` (NORMAL). Gate
  `tests/integration/test_difficulty_specialists_b.gd`.
- **Weapon scenes: rockets and turret mounts (Phase 16 t7).** A weapon object is tuned by whoever launches or builds it, with
  `apply_to_object(obj, EnemyDifficulty.host_level(host))` (`host_level()` is the host's duck-typed `difficulty_level()`, else NORMAL,
  so a route ship and a test rig stay Normal). **`EnemyRocket`**: `turn_rate` (`guidance`, ceiling 1.76: PURSUIT turns at 1.2 / 1.6 /
  1.76 / 1.76 rad/s, radius ≥ 250 px) and `lead_max` (`lead`, ceiling 1.0); applied by `MissileCorvette.fire()` and
  `RocketBatteryMount._launch_one()` between `BulletPool.acquire()` (which `reset()`s the scene's numbers) and `launch()`, so it never
  compounds; `guidance_seconds` / `warning_time` are never tagged. **`TurretMount`**: `cooldown_seconds` (`cooldown`) and `lead_blend`
  (`accuracy`: 0.3 / 0.6 / 0.75 / 0.75); `charge_seconds` (`telegraph`) through the suffixed maps of `BurstCannonMount` (which also
  serves the heavy, spread and rapid pulse scenes), `RocketBatteryMount` (and the missile fan) and `TorpedoTubeMount`.
  `TurretMountBuilder.build()` applies it after `add_child()` and before `pool_specs()`, so the pools are sized for the tuned period,
  and before a host writes its own value onto the mount. **Beam, sweep, lance and pulse-ring mounts are skipped.** A host value written
  over a tuned field must carry the difficulty itself: `CarrierConfig.missile_cooldown` is tagged `cooldown`, so the dorsal bank is
  7.0 × the factor, scaled once. Registry rules added: `pursuit_turn_radius`, `rocket_launcher_speed` (all four). Gates
  `tests/integration/test_difficulty_weapons.gd` and the Very Hard self-hit row of `test_heavy_gunship.gd`.

- **Heavies, bosses and defense turrets (Phase 16 t8).** `HeavyGunshipConfig`, `CarrierConfig`, `SpaceFortressConfig`,
  `DreadnoughtConfig` and `DefenseTurretConfig` (plan §2.10; per-level tables in each `ENEMY.md`). Bosses:
  `max_concurrent_attacks` [1, 2, 3, 3] and `critical_max_concurrent_attacks` [2, 3, 4, 4]; ladder thresholds, part HP and phase
  structure are never tuned. **Busy-time rule:** a period a difficulty shortens stays ≥ the busy time + 1/60 s of a weapon that
  refuses `start()` while running, when the owner's countdown re-arms anyway (`FortressBrain._countdown()`), hence
  `critical_ring_period`'s 3.2 floor (the ring is busy 3.133 s; unfloored, the harder level would fire half as often). Registry
  rules added (all four): `dreadnought_broadside_cooldown`, `dreadnought_ram_lane`, `fortress_ring_fits_period`,
  `fortress_spoke_fits_period`, `heavy_gunship_emergency_boost`, `heavy_gunship_break_window`; Phase 18 t6 added `carrier_side_beam_fits_period` (`side_beam_period` floored at 4.0), t10 `carrier_ram_lane` (`ram_wind_up_seconds` floored at 1.0), and t6 gave the Carrier the
  bosses' `max_concurrent_attacks` values. Phase 20 t7 added `carrier_side_beam_leave` (`side_beam_telegraph`, floored at 1.0, leaves
  time to step off the line) and tagged the Carrier's ram lead, ram recovery and drone screen; t8 added the Very Hard bool
  `side_beam_answer` (the Carrier's other side beam answers a player who crosses over; carrier `ENEMY.md`); t9 added
  `broadside_wall_leave` (`BroadsideWallMount.charge_seconds`, floored at 0.5), tagged the Heavy Gunship's `heat_limit` and
  `boost_takes_cover`, t10 added the Very Hard bool `vent_takes_cover` (the Heavy Gunship vents behind a wreck), and t9 removed the host-side cap on a rocket pod's guidance: a `RocketBatteryMount`'s rockets take the host's level.
  The other structure configs (Laser Emitter, Power Source, Shield Generator) carry no map (the Jamming Structure has one since Phase 20,
  below). Gate `tests/integration/test_difficulty_heavies.gd`.
- **Late-system integration (Phase 20).** `JammingStructureConfig.link_cooldown_factor` (0.9 / 0.75 / 0.7 / 0.65: how much a linked tower
  speeds its turret group); `CarrierConfig.guard_seconds` (3 / 6 / 7 / 8); `SpaceFortressConfig.danger_side_bonus` (0 / 250 / 350 / 450),
  `DreadnoughtConfig.herds`, `EnemyRocket.goes_round_cover` and `swaps_blocked_dumb` (`RocketBatteryMount`, `MissileCorvetteConfig`), the last
  three off on Easy only. A pooled rocket gets `goes_round_cover` back from `reset()` because it is in `_RESET_PROPS`. Difficulty decides
  whether and how eagerly a tactic is used, never its distances, and the random draws are the same either way.

- **The Open Space director and the squad channel (Phase 16 t9).** `EnemyDifficulty.DIRECTOR` / `COMMS` are not map categories but two
  per-level tables, read by `EncounterDirector` ([open_space.md](open_space.md) → *Difficulty*) and `Encounter._init()`. Gates
  `tests/integration/test_difficulty_director.gd` and the difficulty rows of `tests/unit/test_squad_comms.gd`.
- **The roster gate (Phase 16 t13), `tests/integration/test_difficulty_roster.gd`: what a new enemy, weapon or pool owes.**
  (1) Every `ShipConfig` subclass under `assault/scenes/enemies/`, and every enemy scene's config, has a `levers` or `values` map, or is
  on the test's `EXEMPT` list with a reason (Bonus Drone, Salvage Drone, Laser Emitter, Power Source, Shield
  Generator). (2) Every gun mount / rocket export named like a cooldown, charge, telegraph or lead is tagged (beam and ring mounts
  excepted). (3) Every category reaches a field; `levers` never move the wrong way from Easy to Very Hard (`values` may);
  `*_min ≤ *_max`; telegraphs keep their floors. (4) Every mine actually dropped passes the Phase 7 warning rule at all four levels.
  (5) No `BulletPool` is smaller at Very Hard than at Normal; a scene pool of an enemy whose config tags a `cooldown` / `decision`
  field is in `tests/helpers/difficulty_pool_rules.gd` (`rules()`, the family's `difficulty_pool_sizes()`) or in its `POOL_EXEMPT`.
  (6) Every registry rule returns "" on its built scene at every level in its mask, and the sixteen rules of plan §2.16 exist with
  those masks. Each check has a synthetic failing case.

**EMP on structures, Phase 11 (t12).** `DefenseTurret` (and the heavy emplacement), `LaserEmitter` (a fence post) and `ShieldGenerator` override `answers_emp()` → true, so `EMPBlastModule`, `EmpZone` and a placed EMP mine reach them through `apply_emp()` instead of the legacy `PROCESS_MODE_DISABLED` freeze; they stay tangible. A turret's brain gets `on_emp_started()` once (every mount `scan(0.0)`, light OFF) and is not ticked for the window; a generator's is not ticked either, so no `sustain()` is fed and its bubbles lapse and return after the window; a post has neither brain nor mover (`apply_emp`'s null guards), so `LaserFence.step()` polls both posts' `is_emp_disrupted()`: a disrupted post darkens the whole fence on that tick (beam cancelled, `&"laser_wall"` hazard unregistered, lamps OFF, schedule frozen, the later window wins) and the fence relights through a fresh warning phase (STATIC: warn then lit; CYCLE: cycle restarts, `phase_offset` not re-applied). A collapsed or unpowered fence ignores it. The Bonus Drone keeps the legacy freeze. Gate rows: `test_enemy_emp.gd`, `test_emp_blast_module.gd`, `test_laser_fence.gd`, `test_turret_group.gd`.
