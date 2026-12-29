# `global/` Module

> Cross-cutting code shared by every gameplay mode. See [project overview](../PROJECT.md) for how `global/` relates to the `assault/` and race modules that consume it.

## Where the rest is

| Subject | File |
|---|---|
| Health, hurtboxes and hitboxes, armour, shields, destructible parts, boss machinery, collision layers, contact damage, projectile lifetime | [global_combat.md](global_combat.md) |
| Enemy AI: brain and mover, squads and messages, state lights, attack patterns, idle motion, targeting, difficulty | [global_enemy_ai.md](global_enemy_ai.md) |
| Hazards, hull crushing, boost disruption, EMP, ability lock, seeking ordnance | [global_hazards.md](global_hazards.md) |

---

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
│   ├── enemy_module.gd            # EnemyModule (Node2D) — one destructible part of a large enemy (own HurtBox / Health / DefenseProfile, lockable, local-shield-able); a destroyed part stays as wreckage
│   ├── modular_hull.gd            # ModularHull (Node) — collects a host's `Modules/*`, forwards `hull_share` to the host Health, re-emits part signals, queries
│   ├── emp_pulse.gd               # EmpPulse (static) — the one EMP entry point, `emit(tree, at, radius, seconds, source, targets := TARGET_PLAYER) -> int`; player / enemies (`answers_emp()`) / seekers (`jam_guidance`)
│   ├── emp_static.gd              # EmpStatic (Node2D) — code-built blue-white jagged ring BaseEnemy shows while `is_emp_disrupted()`
│   ├── shield_component.gd        # Shield (Node) — discrete-charge shield
│   ├── damage_reaction.gd         # DamageReaction (Node) — generic "take a hit" router
│   ├── defense_profile.gd         # DefenseProfile (Node) — per-instance HurtBox mask/damage-type data
│   ├── contact_profile.gd         # ContactProfile (Node) — what touching an enemy does: NONE / COLLISION / RAMMING / EXPLOSIVE / ARMOR
│   ├── contact_blast.gd           # ContactBlast (HitBox) — code-built blast an EXPLOSIVE profile leaves in the owner's parent
│   ├── state_light.gd             # StateLight (Node2D) — one small red/yellow/white/orange/cyan attack-telegraph light
│   ├── assault_drift.gd           # AssaultDrift (Node) — static structures scroll down with the Assault corridor and free below the world; no-op in Open Space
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
│   ├── seeking_ordnance.gd        # SeekingOrdnance (RefCounted) — the retarget contract's group + eligible(); ENEMY_GROUP for enemy seekers
│   ├── low_health_smoke.gd        # LowHealthSmoke — smoke below an HP threshold
│   └── wreck_sparks.gd            # WreckSparks — bursts from a wrecked weapon part
├── enemy_ai/                  # mode-neutral enemy AI stack
│   ├── enemy_brain.gd         # EnemyBrain (Node) — decides: tick(delta), on_suspended(), on_emp_started(), seeded rng
│   ├── enemy_mover.gd         # EnemyMover (Node) — the single writer of an AI enemy's velocity/rotation
│   ├── movement_constraint.gd # MovementConstraint (RefCounted) — identity filter; mode constraints extend it
│   ├── steering.gd            # Steering — pure seek/arrive/orbit/intercept/evade/strafe/hold/drift/spiral/corkscrew/… primitives + context_avoid (hazard avoidance)
│   ├── target_info.gd         # TargetInfo — player resolver + prediction/intercept snapshot
│   ├── cover_detour.gd        # CoverDetour (RefCounted): a guided rocket's way round a wreck / asteroid; steer_point(), shot_is_blocked()
│   ├── line_of_sight.gd       # LineOfSight (RefCounted) — opt-in-blocker ray between two points (asteroids / blocks_line_of_sight()): clear() / first_blocker() / blocks()
│   ├── engagement_budget.gd   # EngagementBudget (RefCounted) — Assault-only per-brain exit timer
│   ├── burst_clock.gd         # BurstClock (RefCounted) — counts down an exact-size, evenly-spaced burst
│   ├── dubins_path.gd         # DubinsPath (RefCounted) — shortest turn-radius-limited path between two poses
│   ├── squad_controller.gd    # SquadController (RefCounted) — event-driven lead/flank/rear role board
│   ├── anchor_idle.gd         # AnchorIdle (RefCounted) — generic idle-around-an-anchor → combat handover; opt-in encounter lifecycle
│   ├── encounter_tether.gd    # EncounterTether (RefCounted) — the leash / grace / search / slot numbers an encounter hands a member, + idle_tier
│   ├── squad_comms.gd         # SquadComms (RefCounted) — the encounter's message channel: 8 append-only message types, deferred double-buffered delivery, claim slots
│   ├── idle_profile.gd        # IdleProfile (RefCounted) — shared idle motion: LOOP / FIGURE_EIGHT / BURSTS (PERCH, ENGINE_TEST) / FORMATION / ESCORT (+ dock legs) through mover requests
│   └── enemy_world.gd         # EnemyWorld — the one lookup of the &"assault_arena" mode provider
├── hazards/                   # shared hazard description + registry: HazardInfo, Hazards, HazardField, HazardDrift
├── boss/                      # shared boss machinery: BossPhase, BossPhaseDriver, ShieldSector, BossDeathSequence, ReinforcementBay, BossReinforcements, EscortContainer, RamCycle, RamLane, WakeTrail (free of any one boss's names)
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
Autoload signal hub for decoupling gameplay from UI. Declares typed signals only (no logic): player health/overheat/weapon/rocket/death, ability activate/deselect, mission wave/complete/failed, and scoring (`score_changed`, `combo_changed`, `score_event`, `skill_challenge_completed`, `enemy_spawned_orphan`, `boss_escort_spawned(escort, boss)` — a boss escort, never paired with the orphan signal). Subscribe here instead of `get_nodes_in_group()`.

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

**Recipes on other pages:**

- **Combat and bosses:** [Health](global_combat.md#health) · [Hurtbox and hitbox](global_combat.md#hurtbox-and-hitbox) · [Armour](global_combat.md#armour) · [Enemy shields](global_combat.md#enemy-shields) · [Destructible parts](global_combat.md#destructible-parts) · [Boss phase ladder](global_combat.md#boss-phase-ladder) · [Shield sector](global_combat.md#shield-sector) · [Boss reinforcements](global_combat.md#boss-reinforcements) · [Boss death sequence](global_combat.md#boss-death-sequence) · [Capital-ship ram](global_combat.md#capital-ship-ram) · [Capital-ship exhaust trail](global_combat.md#capital-ship-exhaust-trail) · [CollisionLayers](global_combat.md#collisionlayers) · [DefenseProfile](global_combat.md#defenseprofile) · [ContactProfile and ContactBlast](global_combat.md#contactprofile-and-contactblast) · [ProjectileLifetime](global_combat.md#projectilelifetime) · [Shield](global_combat.md#shield) · [DamageReaction](global_combat.md#damagereaction)
- **Enemy AI:** [SquadController](global_enemy_ai.md#squadcontroller) · [AnchorIdle](global_enemy_ai.md#anchoridle) · [StateLight](global_enemy_ai.md#statelight) · [AttackController](global_enemy_ai.md#attackcontroller) · [SquadComms](global_enemy_ai.md#squadcomms) · [IdleProfile](global_enemy_ai.md#idleprofile) · [Enemy AI](global_enemy_ai.md#enemy-ai) · [EnemyWorld](global_enemy_ai.md#enemyworld) · [Target and line of sight](global_enemy_ai.md#target-and-line-of-sight) · [Going round cover](global_enemy_ai.md#going-round-cover) · [EngagementBudget](global_enemy_ai.md#engagementbudget) · [BurstClock](global_enemy_ai.md#burstclock) · [DubinsPath](global_enemy_ai.md#dubinspath)
- **Hazards, EMP and locks:** [The hazard contract](global_hazards.md#the-hazard-contract) · [Hull crushing](global_hazards.md#hull-crushing) · [How enemies feel and avoid hazards](global_hazards.md#how-enemies-feel-and-avoid-hazards) · [Laser wall segments](global_hazards.md#laser-wall-segments) · [How players feel hazards](global_hazards.md#how-players-feel-hazards) · [Boost disruption](global_hazards.md#boost-disruption) · [EMP](global_hazards.md#emp) · [Ability lock](global_hazards.md#ability-lock) · [Lock tells](global_hazards.md#lock-tells) · [Seeking ordnance](global_hazards.md#seeking-ordnance) · [Projectiles in fields](global_hazards.md#projectiles-in-fields)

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
Slot picking is designed, not built: until then confirming a list row is the only way to equip a weapon.

**The six loadout frames (`loadout_slots_panel.gd` `LoadoutSlotsPanel`, `loadout_slot.gd` `LoadoutSlot`).** `ShipLayout/LoadoutSlotsPanel`
sits at (0, 0) and holds `Main0-2`, `Sub0-2` (48 × 44 frames at x 17/69/121 and 185/237/289, y 27), two headers and a
`Caption` (y 73, 320 wide, cut with an ellipsis; shows the active main weapon, `MAIN 1:  Standard`). It shows `LoadoutState`
and follows `slot_changed` and `active_changed`; `refresh()` keeps the cursor, the assigning mark and the preview. The
menu drives it with `set_cursor(kind, slot)`, `set_assigning(kind, slot)` (slot -1 clears), `preview(kind, slot, id)`
(draws a weapon without equipping; `&""` draws it empty), `clear_preview()` and `set_caption(text)`. **Nothing in the menu
calls these yet**; the slot-picking task does. A `LoadoutSlot` is `Plate`, `Icon` (the weapon's `icon` at half size, or
`EMPTY_ICON`), `ActiveMark`, `Frame` (the white `loadout_slot_frame.png` as a `NinePatchRect`, tinted by `set_state(active,
cursor, assigning)`) and `Number`. All numbers are art pixels in `ShipLayout` (scale 2); the target picture and its drawing
script are in `docs/plans/cmukamteg00e9p52xi2fuoxrx/mockup/`. Opening the module list hides the panel and both lists;
closing it shows them (`_open_module_list()`, `_close_module_list()`).

**The weapon lists (`weapon_frame.gd`, `WeaponFrame`).** 153 × 198 at y 192 (x 93 and 261), the list art as a
`NinePatchRect` (margins 6/6/19/7), row pitch 28, header `title` ("MAIN WEAPONS" / "SUB WEAPONS"). Every row is kept; six show
(`VISIBLE_ROWS`), a window that moves just far enough to include the cursor, the rest are hidden. With more than six rows the
header's right edge shows the cursor row, `7/8`. `WeaponModeResource.load_id(id)` loads a main weapon's `.tres`.

**Loadout slot look (`player_menu/loadout_slot_style.gd`, `LoadoutSlotStyle`).** `FRAME` is
`loadout_slot_frame.png`, a white copy of the module frame to be tinted with a state colour (never tint the teal art: teal
times pink is darker than teal); `EMPTY_ICON` is `icon_empty_slot.png` (brackets and a plus on the plate colour). Colours:
`PLATE`, `RESTING`, `EMPTY`, `CURSOR` (yellow), `ASSIGNING` (pink), `ACTIVE_MARK`, and `frame_color(assigning, cursor,
empty)` picks a frame's (first true argument wins, else `RESTING`). Gate `tests/unit/test_loadout_slot_art.gd` (contrast
against the menu backgrounds); the frames' layout and states are in `tests/integration/test_player_menu_loadout.gd`.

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
- **Plain ships smoke when nearly dead.** `BaseEnemy._maybe_start_smoke()` (from `_on_health_changed()`) creates a `LowHealthSmoke` the first time HP is ≤ `SMOKE_HEALTH_RATIO` 0.35, emission radius a third of the body circle (a rectangle body: the circle inside it); a repair above 35 % stops it, death stops it before the explosion. Not on a ship without an `EnemyMover` (structures), with a `ModularHull` (parts spark) or with `max_health` under `SMOKE_MIN_MAX_HEALTH` 40 (swarm, razor and twin-laser drones). Rows in `tests/integration/test_base_enemy.gd`.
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
- Provides the disruption hooks other systems apply by duck type: the boost disruption and EMP (`apply_boost_disruption`, `apply_emp`) and the ability lock (`apply_ability_lock`, `abilities_locked`, `allow_ability_press`; see [global_hazards.md](global_hazards.md) → *Ability lock*), all stepped by `_step_disruption(delta)`, which both ships call first in `_physics_process`.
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
- **movement/** — does not exist; Assault ships fly `EnemyRoute`s.
- **formation/** — `FormationResource` (base; `compute_slots() -> Array[FormationSlot]`, each slot an `offset` + `delay`). Subtypes: `line`, `v`, `w` (`WFormation`, centre first, odd slots trailing at `−depth`, delay growing outward), `wedge`, `diagonal`, `cluster`. `WaveManager` spawns one ship per slot. **A formation is a spawn layout, not a behaviour**: for an AI enemy it only decides where and when the ships appear — their squad roles come from `SquadController` afterwards.
- **waves/** — `WaveResource` (`trigger_time` + `entries`), `SpawnEntryResource` (one ship/formation: `ship_scene`, `base_offset`, `spawn_delay`, `route` fields, optional `formation`, `initial_props`).
- **levels/** — `LevelSection` (one timed segment: `background_phase`, `transition_in_duration`, section-relative `waves`, `end_condition` ∈ {DURATION, WAVES_COMPLETE, ENEMIES_CLEARED}, `duration`) and `BackgroundPhase` (target alphas/scales/timings for the background renderer to tween toward).
- **logs/** — `LogEntryResource` (`id`, `title`, `body`, `sequence`). One `.tres` per lore-log
  entry; the catalogue is whatever sits in `entries/` at runtime — `LogState` sweeps the directory
  rather than reading a hand-written list, so a new entry needs no registration anywhere else.
- Top-level: `ship_config.gd`, `score_config.gd`, `skill_challenge_resource.gd` configure ship stats, scoring tuning, and skill-challenge windows respectively.

#### `ShipConfig` and per-instance config resources

`ShipConfig` (`global/resources/ship_config.gd`) is the base of every entity config
(`max_health`, `collision_damage`, `score_value`, `counts_toward_wave_clear`,
`counts_as_escape`). Every entity declares
`@export var config: XConfig = load("res://.../x_config.tres")`, and `ResourceLoader` caches by
path — so without help, **every entity of a type in the process would hold the same object**, and it
would be the same object a test's `preload()` returns. Writing one enemy's `config.max_health` then
rewrote the shipped balance data for every other live enemy of that type and for the rest of the
process.

The *Hazards* group also carries the death wreck: `wreck_chance` / `wreck_size`, `explosive_wreck_chance`, and `capital_wreck`
(`&""` for an ordinary ship; the kind of broken hull the four capital ships leave through `BaseEnemy._maybe_leave_wreck()`,
see [Wrecks and cover](../../game/systems/wrecks_and_cover.md#hull-pieces-of-the-heavy-ships)).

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
