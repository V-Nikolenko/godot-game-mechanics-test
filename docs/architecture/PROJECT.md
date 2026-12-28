# Project Knowledge Base

Authoritative map of the project's structure and game mechanics. This is the source of
truth that `CLAUDE.md` and the per-module docs derive from.

What the game contains: the [game reference](../game-reference.md). How a game document is written and where it goes: the
[writing rules](../standards/documentation.md).


> A space action game built in **Godot 4.6 (Forward+)**. The player cycles between three
> distinct gameplay modes — a fast autoscroller shmup (**Assault**), a free-flight hub
> with mission select (**Open Space**), and isometric ground combat (**Infiltration**) —
> connected through a persistent hub and a boot/cutscene shell. Gameplay systems are
> isolated **per game mode**; all shared, reusable logic lives in a dedicated **global**
> module.

---

## Game loop

```
First launch:  Boot → Intro Cutscene → Assault L1 → Level-Exit Cutscene → Infiltration
               (the step into L1 is broken today: the intro names a scene path that no longer exists)
Every launch:  Boot → Open Space Hub → (select mission) → play → return to Hub
```

`boot/boot.gd` routes the first frame: on first launch (checked via
`MissionState.has_cutscene_been_seen("intro_to_assault")`) it plays the intro cutscene,
otherwise it loads the Open Space hub. Full detail: [`docs/game-structure.md`](../game-structure.md).

---

## Module map

| Module | Path | Role | Doc |
|---|---|---|---|
| Assault Mission | `assault/` | Autoscroller shmup; hosts the race sub-mode | [assault.md](modules/assault.md) |
| Open Space | `open_space/` | Persistent hub world + mission select | [open_space.md](modules/open_space.md) |
| Infiltration | `infiltration/` | Isometric ground combat | [infiltration.md](modules/infiltration.md) |
| Global (shared) | `global/` | Components, entities, ship modules, state machine, pickups, interactables, resources, UI, autoloads | [global.md](modules/global.md) |
| Shell | `boot/`, `cutscenes/`, `dialog/` | Boot entry, cutscenes, dialog data | [shell.md](modules/shell.md) |
| Tests | `tests/` (+ `addons/gut/`) | GUT suite over the autoloads and `global/` | [tests/README.md](../../tests/README.md) |

The codebase is organised **by game mode**: each module holds only its mode-specific
scripts, scenes, and assets. Anything reused across modes belongs in `global/`.
`tests/` is not a gameplay module — it mirrors `global/` and is never imported by game code.

---

## Autoloads

Registered in `project.godot` `[autoload]` (load order matters). Full detail in
[global.md](modules/global.md).

| Autoload | Script | Responsibility |
|---|---|---|
| `MissionState` | `global/autoloads/mission_state.gd` | Mission completion, scores, and "cutscene seen" flags — persisted progression |
| `DialogPlayer` | `global/autoload/dialog_player.gd` | Plays `DialogScriptResource` dialogue; `is_active` gates gameplay input |
| `UpgradeState` | `global/autoloads/upgrade_state.gd` | Which main-weapon modes are unlocked. `STARTING_IDS` seeds a fresh profile; a `WeaponModeUnlockerPickup` in the world is the only other way in |
| `LoadoutState` | `global/autoloads/loadout_state.gd` | The 3 Main + 3 Sub weapon loadout and the active slot of each, persisted; validates against `UpgradeState`, so it loads after it. Not read by the game yet |
| `EventBus` | `global/systems/event_bus.gd` | Global typed signals (decoupled cross-system events) |
| `ShipModuleState` | `global/autoloads/ship_module_state.gd` | Which ship modules are equipped per slot, and which are unlocked — `equip()` refuses a locked module |
| `ShipProgressionState` | `global/autoloads/ship_progression_state.gd` | Ship progression / unlocks |
| `SessionState` | `global/autoloads/session_state.gd` | Per-run session data |
| `CameraShake` | `global/systems/camera_shake.gd` | Global camera-shake requests |
| `LogState` | `global/autoloads/log_state.gd` | Which lore-log entries are collected. Total is derived from a `LogEntryResource` `.tres` directory sweep, never hand-counted; `collect_next()` grants entries in catalogue order |
| `PickupState` | `global/autoloads/pickup_state.gd` | Which `persistent_id`-tagged `PickupBase` placements have ever been collected, independent of the physical node — so a one-time pickup placed in a replayable mission (assault restart reloads the scene) doesn't re-grant on reload. Opt-in: a pickup that leaves `persistent_id` empty (every pickup today) ignores this entirely |
| `SettingsState` | `global/autoloads/settings_state.gd` | Player-chosen settings. First key: `open_space_scheme` (`&"mouse"` / `&"keys"`), read by `OpenSpacePlayerShip` to seed and live-update its `ShipTurnController`; set by the ESC menu's Settings panel |

---

## Shared systems (`global/systems/`)

- **`EventBus`** — global signal hub; emit/connect for cross-system events without hard refs.
- **`CameraShake`** — `CameraShake.add(amount)` to shake the active camera.
- **`CameraDirector`** — camera framing/targeting helper.
- **`BackgroundController`** — parallax/scroll background driver (used by Assault & the race mode).

Detail and APIs: [global.md](modules/global.md).

---

## Conventions

- **Engine:** Godot 4.6, Forward+ renderer. Viewport 1280×720; window override 1920×1080.
- **Assault level time runs on physics ticks (Phase 15 t5).** `WaveManager.advance()` from `_physics_process` with delayed spawns as a
  pending list kept across `load_section()` (`pending_count()`), `LevelDirector` durations and waits on `physics_frame` / physics delta
  (the ENEMIES_CLEARED wait also waits for `pending_count() == 0`), `Level1Director`'s schedule on physics (skipped while paused), level
  lasers on `LaserRay.physics_clock`; one clock rule (`x <= 1e-6`). No `_process`, `SceneTreeTimer` or `create_timer` decides anything in
  a level. Every wave spawn gets a stable seed (`WaveManager.level_seed`, `spawn_seed()` / `member_seed()` / `stamp_seed()`), and
  `WaveManager.spawn_position()` reads the camera pan without shake. [assault.md](modules/assault.md) → *The level clock*.
- **Editor-callable code never instantiates an enemy scene (Phase 15 t7).** Enemy root scripts are not `@tool`, so in the editor an
  instantiated enemy is a placeholder. Level layouts (`assault/layout/`, all `@tool`) read enemy scenes through `PackedScene.get_state()`
  and actions through `RouteActions.describe_scene()`; a resource the editor calls a method on is `@tool` (formations, route data). A
  level's waves are an `AssaultLayout` scene compiled by `LayoutCompiler`. [assault.md](modules/assault.md) → *Level layouts*.
- **Every level is checked by rules, not pinned (Phase 15 t8).** `LayoutLint.check(layout, difficulty)` (L1-L15: route shape, no pop-in / pop-out
  over the camera pan box, valid cues, fire inside the frame, OWN only for allowlisted bosses and structures, ENEMIES_CLEARED
  sections that clear in time, density under the owner-editable `LayoutBudget`, names, section time, no EMP in Assault; L9
  `laser_crossing` and L12 are WARNINGs; well-formed difficulty masks) returns `LintIssue`s; the gate fails on an ERROR at any of the
  four difficulties. Level 1's ceilings live in
  `level_1_budget.tres`. [assault.md](modules/assault.md) → *Layout lint*.
- **Level 1 is a layout (Phase 15 t20a / t20b).** `assault/scenes/levels/edelia/1/level_1_layout.tscn` is level 1, drawn as an
  `AssaultLayout`: `Level1Director` instantiates it, compiles its sections through `LayoutCompiler` and plays them. Every non-boss
  ship flies an authored route with its brain suspended; the opening laser wall is a `LASER_WALL` event. The old code builder is
  deleted. [assault.md](modules/assault.md) → *Levels & director*.
- **Levels have an editor clock (Phase 15 t9).** The `addons/assault_layout/` plugin's *Assault Timeline* bottom panel scrubs / plays
  a layout's section clock, lists waves (kept in child order = trigger order, the order `WaveManager` fires them), adds waves, spawns
  from route templates, mirrors, stops and cues as undoable scene edits, shows the lint, and previews the level at any difficulty
  (Phase 16 t11; view state, never saved). All logic is `LayoutTimelineModel`
  (`assault/layout/`, GUT-tested); the plugin holds none. [assault.md](modules/assault.md) → *The timeline dock*.
- **Composition over inheritance:** entities are assembled from `global/components/`
  (Health, Hurtbox/Hitbox, Shield, Overheat, DamageReaction, effects). See the
  **integration recipes** in [global.md](modules/global.md) for how to wire them.
- **Config-driven enemies:** assault enemies read stats from a `*_config.tres`
  (`Resource`) applied in `_ready()`; the `.tres` value wins over the scene's Health node
  where they differ. The exception is `collision_damage`: the scene-authored `ContactHitBox`
  node defaults to `damage = 20` and knows nothing about the config, so each enemy must
  re-apply it in `_ready()` off `contact_hit_box`, or author a different default directly on
  its own scene node. `tests/integration/test_enemy_contact_damage.gd` asserts the whole
  roster does.
  Each entity holds a **private copy** of its config: `ShipConfig.privatise()` duplicates it from
  `BaseEnemy._init()`/`_enter_tree()` (and `AllyFighter`'s), because `ResourceLoader` caches by path
  and every entity of a type would otherwise share one object with each other and with every
  `preload()` in the test suite. Details and the two remaining windows: the `ShipConfig` section of
  [global.md](modules/global.md); pinned by `tests/integration/test_config_instance_isolation.gd`.
  **The object `load()`/`preload()` returns is still shared — never write to it.**
  **Difficulty is applied to that private copy, once, at the first `_enter_tree()` (Phase 16 t3):** behaviour fields a config
  tags in `DIFFICULTY_LEVERS` / `DIFFICULTY_VALUES` (+ `_FLOORS` / `_CEILINGS`; a subclass uses a suffixed const) are tuned from
  the shipped `.tres` by `EnemyDifficulty.apply()`; HP, damage, speed, radii, ranges and the other `FORBIDDEN_FIELDS` of
  `test_difficulty_identity.gd` are never tagged; Normal writes nothing; a route ship is always Normal. A new enemy without a
  map, or with a scene pool nobody sized, fails `test_difficulty_roster.gd`. A test writing config
  fields on a variant scene before `add_child()` calls `enemy.privatise_config()`. Details: *Enemy difficulty* in
  [global.md](modules/global.md). The Open Space director's budget, pacing and squad-channel values follow difficulty too
  (Phase 16 t9, [open_space.md](modules/open_space.md) → *Difficulty*).
- **An AI-driven enemy has one writer of its motion.** When an enemy carries an `EnemyMover`
  (`global/enemy_ai/enemy_mover.gd`), that mover is the only writer of its `velocity` and `rotation`
  and the only caller of `move_and_slide()`; its `EnemyBrain` only *requests* movement, on the one
  physics tick `BaseEnemy._physics_process` owns. A `RouteFollower` takes over through
  `suspend_ai()`. Recipe: [global.md](modules/global.md) → *Enemy AI*; gated by
  `tests/integration/test_enemy_mover_single_writer.gd`.
- **Touching an enemy is governed by an explicit contact profile, not a hard-coded hitbox.**
  `ContactProfile` (`global/components/contact_profile.gd`) is the offensive twin of
  `DefenseProfile`: `NONE` (no hitbox), `COLLISION` (today's always-on hitbox, the default —
  every legacy enemy), `RAMMING` (the hitbox is live only while the brain calls `set_armed(true)`)
  `ARMOR` (Ph4: armed from `setup()`, never detonates and never hurts its owner, with an optional `shove_speed` that hands the touched ship an `apply_knockback(impulse)`) or `EXPLOSIVE` (RAMMING, plus a `ContactBlast` — a separate `HitBox` re-homed into the *owner's
  parent* so it survives the owner's death, following `ExplosionEffect`'s pattern, since a child
  node dies with its parent in the same frame it would need to be detected in). `BaseEnemy.
  suspend_ai()` arms the profile, so a route-driven rammer still hurts on contact. Recipe:
  [global.md](modules/global.md) → *ContactProfile and ContactBlast*.
- **Open Space enemies belong to encounters, not to the camera (Phase 13).** `EncounterDirector` (`open_space/systems/encounters/`, a child of `SectorHub`, never of `EnemyContainer`) spawns the hub's ambient patrols, paced dynamic encounters and the Salvage Drone event; membership is a registry (ships stay flat in `EnemyContainer`, because `BulletPool` resolves its container as the ship's grandparent). An enemy leaves only by dying, by its launcher's warp-out, or through `EncounterDirector._tick_cleanup()`, the **only non-death removal path** (a cleared dynamic encounter the player left beyond its reach + 1200 px for 30 s); never by camera, screen or distance culling. The lifecycle (VISIBLE → FAR → SEARCHING → REENGAGE, RETURNING, LEASHED) is `AnchorIdle`'s, opt-in through an `EncounterTether`; a brain with no tether is bit-identical to before and Assault never builds one. The director writes no motion (single writer rule). Gates: `test_open_space_no_camera_despawn.gd`, `test_encounter_director.gd`, `test_encounter_dynamic.gd`, `test_encounter_cleanup.gd`, `test_encounter_children.gd`. See [open_space.md](modules/open_space.md) → *Encounters*.
- **Open Space encounters share a message channel (Phase 14).** `SquadComms` (`global/enemy_ai/squad_comms.gd`, `RefCounted`) is owned by each `Encounter` and handed to every member's `EnemyBrain.comms` by `EncounterDirector` (null in Assault and for scene-placed enemies). Eight append-only message types (`TARGET_MARKED`, `BEGIN_ATTACK`, `PLAYER_BOOSTING`, `ALLY_DAMAGED`, `ALLY_DESTROYED`, `RETREAT`, `REPOSITION`, `FORMATION_BROKEN`) are **facts, never orders**; delivery is one tick late (outbox flushed last in `Encounter.tick()`), a sender never reads its own message, and a brain handed a channel reads no history (the `comms` setter floors its cursor at `last_seq`, so a joiner never reacts to the message that summoned it). A reaction is a bounded impulse read in the phase where the family decides anyway, never interrupting a committed phase, with a per-receiver cooldown; every reaction test carries a comms-off control. `AnchorIdle.Lifecycle.REGROUPING` (appended) is the 2.5 s collapse `Encounter` orders on survivors when `FORMATION_BROKEN` posts; the `strike_group.reinforcement` Carrier is summoned once by the director after a break. `IdleProfile` (`global/enemy_ai/idle_profile.gd`; RING / LOOP / FIGURE_EIGHT / BURSTS / FORMATION / ESCORT, mover requests only, own rng) gives each family its idle motion via `config.idle_profile`. Nothing in it was play-tested. See [global.md](modules/global.md) → *SquadComms*, [open_space.md](modules/open_space.md) → *Encounters*.
- **Drones and fighters in a group share roles through a board; encounters also have a deferred `SquadComms` channel beside it (above), the board itself is not a message bus.** `SquadController`
  (`global/enemy_ai/squad_controller.gd`, `RefCounted`) assigns `LEAD`/`FLANK_LEFT`/
  `FLANK_RIGHT`/`REAR` and reassigns them the instant the lead leaves — it moves nothing itself,
  members read it and request their own motion, so it never touches the single-writer rule above.
  `AnchorIdle` (`global/enemy_ai/anchor_idle.gd`) is the generic hysteresis-gated idle-around-an-
  anchor → combat handover any brain can own (Assault skips it — the level has already decided
  the fight is on), and a squad-wide version of it (`SquadController.set_engaged`/`is_engaged`)
  is how a whole hub patrol wakes and returns together. Its encounter lifecycle (track grace, search, re-engage, a leash with an
  anti-flap return, a regroup slot) is **opt-in through an `EncounterTether`** the encounter director sets on the brain, and a
  brain builds its idle with `EnemyBrain.new_anchor_idle()` (Phase 13 t2; no tether = bit-identical to before). Since Phase 14 t14
  a tether's `idle_tier` (every non-bespoke encounter member) also makes a calm IDLE member far from the player think once in
  6 ticks (`EnemyBrain.idle_tier_skip()`, asked by `BaseEnemy._physics_process`), its mover repeating the last request and still
  stepping in between; never in Assault. Recipes:
  [global.md](modules/global.md) → *SquadController*, *AnchorIdle*.
- **A route ship's brain is suspended and it acts only through cues (Ph15).** A `RouteFollower` suspends the brain
  (`suspend_ai()`, `on_suspended()`), and the ship fires, dashes or drops ordnance only when a `RouteCue` runs one of its
  family's `RouteActions` (`<root script>_route_actions.gd`); it draws no random numbers. The rail fallbacks (a
  self-timed legacy weapon built from `rail_*` config fields, `SniperTelegraph`'s rail cycle, the Bomber's `_process`
  clock) were deleted in Phase 15 t11-t14, and the rails themselves (`EnemyPathMover`, `.move()`) in t23. The Ram
  Corvette keeps its ARMOR contact armed. Recipe: [global.md](modules/global.md) → *Enemy AI*.
- **Armour is a deflection rule on a full-size hurtbox, built from breakable parts (Ph4).** An armoured enemy keeps one
  full-size `HurtBox` and answers `is_armored()` / `deflects_hit(hit_box)`; the breakable parts are `ArmorPlate`s
  (`global/components/armor_plate.gd`) under a group node (`Plates`), never direct children of the enemy root, so the
  hurtbox-geometry gate still sees one hurtbox covering the body. A plate breaks on a rocket, or on a projectile that
  answers `is_high_impact()` (the player's Sniper Shot), and glances off anything else. A mask-based armour is rejected:
  it silently consumes bullets. Recipe: [global.md](modules/global.md) → *Armour that deflects bullets but breaks to rockets*.
- **An enemy can break contact and can ask whether a rock is in the way (Ph4).** `Steering.break_contact()` /
  `EnemyMover.break_contact()` back away from a threat at an angle, and `TargetInfo.line_of_sight()` casts a real ray
  through `LineOfSight` (`global/enemy_ai/line_of_sight.gd`): only the group `asteroids` or a collider answering
  `blocks_line_of_sight()` blocks it. A guided enemy rocket goes round such a blocker (`CoverDetour`, Ph19). Recipe:
  [global.md](modules/global.md) → *Enemy AI*.
- **Ordnance outlives its owner without breaking the one-owner rule (Ph4).** `BulletPool.persist_after_owner_death`
  hands every in-flight projectile over to self-freeing when the owning ship leaves the tree; the Bomber's gravity
  bombs, mines and pursuit bombs (`assault/scenes/projectiles/enemy_ordnance/`, `EnemyOrdnance`) are the first user; the Mine Layer (Ph7) is the second, its mines being `EnemyMine` (see *Mines, minefields and the Mine Layer* below).
  Ordnance is not an `EnemyBullet` and not a `BaseEnemy`: never in `enemies`, never scored, and any player hit defuses
  it. Detail: [assault.md](modules/assault.md) → *Projectiles & bullet pool*; [BULLET_POOL.md](../BULLET_POOL.md).
- **Enemy rockets hurt enemies by impact and the player by blast only (Ph5).** `EnemyRocket`
  (`assault/scenes/projectiles/enemy_rockets/`) puts its impact `HitBox` on layer 32 alone, which enemy, ordnance,
  plate and asteroid hurtboxes see and the player's does not; the `ContactBlast` it leaves is the player's only damage.
  A rocket arms only once clear of its launcher's current position, inherits the launcher's speed along its heading,
  and is shot down (no blast) by any player bullet or missile. Tuning lives in each rocket scene's exports. Detail:
  [assault.md](modules/assault.md) → *Projectiles & bullet pool*.
  One rocket is one hit against the player: the impact box never reaches the player's layer, so only the blast (layer 256,
  one hit through the player's 0.5 s i-frames) hurts. A player bullet or missile and a rocket destroy each other, rockets ignore
  each other, and an armoured hull lets a rocket through (`ArmorQuery`). Persistent rocket pools set
  `persist_after_owner_death`; cluster submunitions are unpooled and free themselves.
- **Enemy shields are a temporary resource on a `HurtBox` absorb hook, not a second health bar (Ph5).** `EnemyShield`
  (`global/components/enemy_shield.gd`) attaches through `HurtBox.set_absorber()`; its arc (360° = bubble), capacity,
  regeneration, reboot and lifetime are fields. A hit it absorbs emits `hit_absorbed` instead of `received_damage`, and a
  shielded enemy **consumes** a default player bullet (the shield counts as the hit, unlike a deflection). It never absorbs
  while its host answers `is_armored()`. Direct emitters (beam, nova, dash, overload, boost) bypass it as they bypass armour
  plates. `BaseEnemy` does **not** adopt `DamageReaction` (Ph1 P-15, closed in Ph5): `DamageReaction` stays a racer component.
  Allies act on enemies through `BaseEnemy.repair()` (never flashes) and `accept_tow()` (refused by the target's own brain in
  committed phases via `EnemyBrain.accepts_tow()`). Detail: [global.md](modules/global.md) → *Enemy shields*.
- **A large enemy is built from destructible parts that stay as wreckage (Ph10).** Each part is an `EnemyModule`
  (`global/components/enemy_module.gd`, group `enemy_parts`) under the host's `Modules` node, with its own `HurtBox`, `Health`,
  optional `DefenseProfile` and local `EnemyShield`; `ModularHull` (`global/components/modular_hull.gd`) collects them, forwards
  `hull_share` to the host and re-emits their signals. A part takes damage only through its `received_damage`; a locked part
  ignores every damage (the only guard against the beam, the nova and a `LaserRay`); a part killed this physics frame still
  consumes its killing shot; a destroyed part leaves `enemy_parts`, closes its hurtbox and stays on the hull with its wreck sprite.
  The player's beam and nova reach parts; on the Carrier, the Space Fortress and the Dreadnought another ship's beam or ring damages the open part it crosses (`beam_hurt_boxes()`, Ph19), never its own. Recipe: [global.md](modules/global.md) → *Destructible
  parts of a large enemy*. **On a vulnerable hull (the Heavy Gunship, Ph10 t4) every part a projectile must reach obeys the
  flush-edge rule:** its rectangle hurtbox's outer side lies exactly on the host's rectangle hurtbox, so a shot through that edge
  overlaps part and hull in the same physics step and both take it; a part buried inside the outline could never be hit
  ([ENEMY.md](../../assault/scenes/enemies/heavy_gunship/ENEMY.md), gate `test_heavy_gunship.gd`). Its root `Health` is a one-way
  phase bar (t5: CONTROLLED / OVERHEAT / EMERGENCY; since Phase 18 a `PhaseDriver` ladder `controlled` / `overheat` ≤ 60 % / `emergency`
  ≤ 30 %, whose root shows a heat then a crack overlay and arms a broadside wall in place of the aimed battery burst (`armed_mount()`)
  in every context, a route included, gate `test_heavy_gunship_phases.gd`); its weak points are indestructible `hull_share` 1.0 vents a brain opens
  with `set_vulnerable()`, so an open vent doubles a hit and a closed one deflects; a local `EnemyShield` on a part's own hurtbox
  covers that part only. **In Assault a pod of persistent rockets fires only while the `EngagementBudget` runs** (its gate and
  `can_fire` ask the budget, DISENGAGE `scan(0.0)`s it): the bounded exception to "persistent ordnance stays out of
  `ENEMIES_CLEARED` sections", bounded by `engage_seconds` + the rocket scene's `max_time`. **On an armoured hull (the
  Carrier, Ph10 t6) the root answers `deflects_hit()` / `is_armored()` true and refuses every damage (`armor_deflected`), so
  every player projectile crosses it to whichever part it meets; the core opens only after `core_exposure_count` outer parts
  are wrecks, and its death is the host's; its guns (t7) are module-mounted BURST_CANNONs whose 150° traverse keeps each on its own
  side, plus hull-mounted `HullMounts/*` slots built by `TurretMountBuilder` after `ModularHull.build_mounts()` with the returned
  running index, and its brain owns and ticks an `EnergyRing` (`carrier_pulse_ring.tscn`) exempting its owner group; a HANGAR part (t8) is hittable only while its doors are open, and `CarrierHangars`
  is a front over the bosses' `BossReinforcements` (Phase 18 t2): its children are escorts in `<carrier>Escorts` that die unpaid with the carrier; a wrecked
  hangar never launches again, a lost gun makes the hangar beside it launch once, and PANIC deploys every live one after its door warning; in Open Space, until the core opens, its swarm drones first screen it from the player (`SwarmDroneBrain.Phase.GUARD`, `guard(host, seconds)`, asking the host `guard_wanted()` / `guard_index(child)`; Phase 19); its `PhaseDriver` ladder (Phase 18 t5: `screen` / `underway` / `core_exposed`, t10 `overload`) runs in the hub, the crossing and on a route, where a phase never moves the ship or adds an uncued action; from `underway` each gun part's `EnemyBeam` burns out of its flank and the hull is its aim, under one `attack_gate_for(part)` for mounts and beams (Phase 18 t6); the dorsal bank and a stern gun (own seeded generator) wake with the open core, on a route through `missiles` / `stern_gun` cues (Phase 18 t7); in `overload` it burns a `WakeTrail` and, in Open Space with a live engine, rams through the shared `RamCycle` inside its leash circle (Phase 18 t10)** ([ENEMY.md](../../assault/scenes/enemies/carrier/ENEMY.md), gates `test_carrier.gd`, `test_carrier_hangars.gd`, `test_carrier_phases.gd`, `test_carrier_side_beam.gd`, `test_carrier_density.gd`, `test_carrier_ram.gd`).
  A hull answering duck-typed `accepts_ward() == false` is never a Support Ship's ward; `BaseEnemy.emp_seconds_left()` lets a
  brain commit a move for exactly an EMP window.
- **An enemy picks a round, it does not retune one bullet (Ph3).** The pooled `EnemyBullet` family —
  Pulse, Scatter, Gatling Stream, Rail (the Sniper's, Ph4), Heavy Shell, Ring (`assault/scenes/projectiles/enemy_bullet/rounds/`, `EnemyRounds`) — are
  inherited scenes of `enemy_bullet.tscn`, each with its own `ProjectileLifetime`; `EnemyBullet.reset()` restores the
  scene's authored speed and damage. **One pool per round per shooter, a direct child of the enemy root** (a pool under
  a controller would carry its live bullets with the ship), sized with `EnemyRounds.pool_size_for()` for the shooter's
  burst. Every round's range must fit its lifetime at the slowest speed any shooter fires it at, read
  from config fields (`tests/integration/test_enemy_bullet_lifetime.gd`). Detail: [assault.md](modules/assault.md) →
  *Projectiles & bullet pool*; [BULLET_POOL.md](../BULLET_POOL.md).
- **A burst has an exact size, and "forward" is the nose.** `BurstClock` (`global/enemy_ai/burst_clock.gd`) is the one way
  a brain sequences N shots at a gap — never a free-running interval timer — and
  `EnemyMover.sprite_forward_angle_of(node)` is the one reader of an actor's `sprite_forward_angle`, so a "fire forward"
  pattern leaves the nose whichever way the art was drawn. A weapon mode is chosen **by distance, with hysteresis,
  latched for the whole burst — never by a spawn property**. `DubinsPath` plans an attack run's lead-in. Recipes:
  [global.md](modules/global.md) → *BurstClock*, *DubinsPath*.
- **A formation is a spawn layout; the squad board decides roles.** `WaveBuilder`'s V / W / wedge / line / diagonal /
  cluster only place ships in time and space; an AI enemy then reads its role (LEAD, FLANK_LEFT/RIGHT, REAR) from its
  `SquadController` and the layout is forgotten. At most three fighters attack at once (LEAD + the two flanks); a
  fourth and later are REARs. A Gatling pair shares `SquadController.convergence_point` / `convergence_stage`.
- **An Assault AI enemy leaves the arena on a budget, not when killed.** `EngagementBudget`
  (`global/enemy_ai/engagement_budget.gd`) is active only in Assault (`EnemyWorld.arena(tree) !=
  null`); on expiry the brain releases its movement constraint, raises its exit speed, and seeks
  the nearest point **outside `EnemyWorld.projectile_world_rect()`**, freeing itself once strictly
  past that edge — the corridor constraint otherwise forces re-entry forever, so without this an
  AI drone would live until killed and stall a level's `ENEMIES_CLEARED` section. Scored as an
  escape, same as a route ship that flies out unshot. Recipe:
  [global.md](modules/global.md) → *EngagementBudget*.
- **`EnemyMover.max_turn_rate` turns the sprite only — a curved path is always a brain-side
  request.** `step()` moves `velocity` by `move_toward`, so bending a path (an overshoot after a
  missed attack, a wide turn-back) means calling `Steering.turn_toward(current_dir, desired_dir,
  max_rate, delta)` every tick from the actor's *current* velocity; the true heading then turns by
  at most `max_rate·delta` per tick, and a config that curves pins `turn_rate × speed ≤
  acceleration` so the mover can keep up. Recipe: [global.md](modules/global.md) → *Enemy AI*.
- **An enemy telegraphs its own attack state with one small light, never a recoloured hull.**
  `StateLight` (`global/components/state_light.gd`) is OFF / ARMED (red) / CHARGING (yellow) /
  COMMIT (white) / VENTING (orange: a hull cooling with its weak points open, or a critical boss core) / SHIELDED (cyan: sustaining
  a shield). COMMIT means **the aim is frozen** and shows from the tick the attack direction can no longer change, so a feint or a
  fake can only ever show CHARGING (the two exceptions, a wreck's fuse and the Hijack Pulse, are listed in global.md). A large enemy's parts each carry their own (`Modules/<Part>/Light`). Its texture is a radial gradient built in code, never scene-authored, so it
  never trips the sprite-transparency gate below. Recipe: [global.md](modules/global.md) →
  *StateLight*.
- **Brains tick on physics, on one clock, with no `Timer` nodes.** `BaseEnemy._physics_process`
  calls `brain.tick(delta)` then `mover.step(delta)`, once per physics frame; a brain's clocks are
  accumulated `delta` values and its randomness comes only from its own seeded `rng`
  (`RandomNumberGenerator`), never the global RNG — `StateMachine` ticks in `_process` instead, and
  GUT's `simulate()` never fires a `Timer`. (The old `"AIStateMachine"` name-lookup suspension went with the path mover in Phase 15 t23.)
- **The mode (Assault vs. Open Space) is declared by the world, found by duck type.**
  `ArenaCamera` joins group `&"assault_arena"`; `EnemyWorld` (`global/enemy_ai/enemy_world.gd`) is
  the *only* code that looks that group up, and does so via `has_method` rather than importing the
  Assault-only `ArenaCamera` class — nothing under `global/` may reference it by name. With no
  provider in the tree the mode is Open Space: no projectile rect, no movement
  constraint. See [global.md](modules/global.md) → *Enemy AI* and
  [assault.md](modules/assault.md) → *Enemy AI in Assault*.
- **Every physics collision layer bit in use has a name.** `project.godot [layer_names]` is the
  single place a bit gets a human name — Godot never checks that a bit actually used in a scene or
  resource has one — and `global/physics/collision_layers.gd`'s `CollisionLayers` mirrors it with
  one constant per named layer (`1 << (n-1)`), so code refers to a layer by name instead of a magic
  number. No layer's numeric value changes when it is named. Gated by
  `tests/integration/test_collision_layer_names.gd`, which sweeps every `.tscn`/`.tres` outside
  `addons/` for an unnamed bit and checks every named layer has a matching constant.
- **The mouse is read in exactly one line project-wide.** `player_ship.gd::_handle_rotation`'s
  `get_global_mouse_position()` is it. Everything downstream — the whole open-space turn model in
  `ShipTurnController` (see [open_space.md](modules/open_space.md) §3.2.1) — takes the cursor as an
  injected `Vector2`. This is not style: `Input.warp_mouse()` cannot place a cursor in a headless
  GUT run, so any logic that reads the mouse itself is untestable by this project's gate. Use
  `get_global_mouse_position()` (a `CanvasItem` method that honours the canvas transform and the
  project's `stretch/mode="canvas_items"`), never `DisplayServer.mouse_get_position()`.
- **One writer per transform.** In open space, `ShipTurnController` is the only thing that writes
  the player ship's `rotation`; a second writer (a ship module, a state) fights it invisibly at
  frame rate. Anything that needs to turn the ship goes through the controller's `face_instant()`.
- **State machines:** `global/statemachine/state_machine.gd` + `state.gd`; entities with
  complex behaviour keep one `State` node per file in a `states/` folder (player, racers).
  Enemies use a brain (`EnemyBrain` + `EnemyMover`) or in-script `enum` phases; the Fighter's `states/` folder was
  deleted in Ph3.
- **Signal arity:** a signal is declared with exactly the arguments it is emitted with.
  Godot does not enforce this — `Health.amount_changed` and `State.state_transition` were
  declared with zero parameters and emitted with one until 2026-09-03 — but a mismatch makes
  every handler's shape a guess, and a zero-argument handler on a one-argument emit is a
  hard runtime error. Pinned by `test_health_component.gd::test_amount_changed_declares_the_int_it_emits`
  and `test_state_machine.gd::test_state_transition_declares_the_state_it_emits`.
- **Logging:** anything that can print more than once per frame or once per hit goes behind
  `if OS.is_stdout_verbose():` — `Health.decrease()`, `StateMachine.change_state()` and
  `DialogPlayer` all do. Run Godot with `--verbose` to get the traces back. `push_warning` /
  `push_error` stay unconditional: they are for things that should not happen.
- **Coordinates:** waves and spawn offsets are authored in **design units** (640×360
  space) and scaled by `ArenaCamera.WORLD_SCALE` (2.0) at runtime — never pre-multiply.
- **Unlockable content needs a source in the world.** `ShipModuleState` and `UpgradeState` are
  both written only by a `PickupBase` subclass placed in a level —
  `ShipModuleUnlockerPickup` and `WeaponModeUnlockerPickup`, both benched in
  `open_space/scenes/levels/sector_hub.tscn`. Nothing else calls `unlock()`, so an entry added to
  `ShipModuleState.SLOT_MODULES` or `UpgradeState.ALL_IDS` without a matching pickup is content
  the player can see in the ship menu and can never reach, with no warning at runtime. That is how
  four tuned weapon modes sat unreachable behind a one-row weapon column. Both pairings are
  invariant-tested (`tests/integration/test_module_unlock_sources.gd`,
  `tests/integration/test_weapon_unlock_sources.gd`); the only exempt ids are
  `UpgradeState.STARTING_IDS`, which a fresh profile is seeded with.
- **Projectile lifetime — every projectile has exactly one owner.** Either a `BulletPool`
  recycles it (`docs/BULLET_POOL.md`: *the pool is smart, bullets are dumb*), or it frees itself
  when it leaves the world. There is no third option, and "nothing frees it" is the bug this rule
  exists to prevent: the player's bullets had no owner at all, so every shot ever fired stayed in
  the level for the whole mission. Player bullets go through `WeaponBehavior._launch()`, which
  calls `Bullet.free_when_offscreen()` and connects `Bullet.expired -> Bullet.queue_free`. **A
  default bullet stops on the first hit that actually deals damage; a *deflected* hit does not
  count** — `bullet.gd::_hit_is_deflected()` asks `ArmorQuery.deflects()`, which duck-types `deflects_hit(hit_box)` (hit-aware; `ArmorPlate`) and falls back to `is_armored()` on the hit
  target and, if it returns `true`, the bullet keeps flying at full damage with no pierce charge
  spent. This exists because the Space Fortress's armoured hull spans the whole boss, so a
  shot aimed at a battery has to survive crossing it undeflected, or the parts — and the boss —
  are unkillable. The Ram Corvette's plates use the hit-aware `deflects_hit()` (rockets and `is_high_impact()`
  projectiles break a plate, bullets glance off) and `ArmorQuery` is the one place all three player projectiles
  (bullet, homing rocket, warhead) ask; a later heavy weapon opts in by answering `is_high_impact()`. `PierceModule` raises the number of damaging hits a bullet survives before it
  stops. An **enemy shield** is not a deflection: a hit its `EnemyShield` absorbs (through the `HurtBox` absorber
  slot, `hit_absorbed` instead of `received_damage`) **consumes** the bullet and the hull takes nothing; direct
  emitters (beam, nova, dash) bypass it (`global.md` → Enemy shields). Player bullets despawn at the *viewport* edge and `EnemyBullet` at the *arena* bound;
  that asymmetry is deliberate, because the player's weapons are also mounted in Open Space, which
  has no `ArenaCamera`. Gated by `tests/integration/test_player_bullet_lifetime.gd`.
- **Testing:** **GUT 9.7.1**, vendored in `addons/gut/`, enabled from the
  `[editor_plugins]` section of `project.godot`. Tests live in `tests/` and run headless:
  `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`.
  The suite is almost entirely **characterization**: it pins behaviour as it is today, bugs
  included, so any behaviour change shows up as a failing test rather than as silence. The
  exceptions are the integrity tests — `tests/integration/test_resource_uid_integrity.gd`
  (every `[ext_resource]` UID matches the UID its target declares, resolves to a file that
  actually declares it, is not claimed by two files at once, and the same for the UID-only
  references in `project.godot` / `export_presets.cfg`),
  `tests/integration/test_suite_integrity.gd` (every `tests/**/test_*.gd` compiles and extends
  `GutTest`, because GUT otherwise drops an unloadable test script with only a warning and still
  exits 0), `tests/integration/test_gut_local_patches.gd` (the three local patches
  `addons/gut/LOCAL_PATCHES.md` documents are still applied, since re-vendoring GUT drops them
  and the resulting breakage is silent) and `tests/integration/test_project_load_integrity.gd`
  (every `.tscn`/`.tres`/`.gd` outside `addons/` loads, instantiates and compiles, and the engine
  logs nothing while it happens — the gate's `--import` step never loads a scene at all and its
  `--quit` step boots only `res://boot/…`, so everything reachable only from an assault level,
  the race sub-mode, the hub or infiltration was previously unloaded by any gate step)
  and `tests/integration/test_enemy_contact_damage.gd` (the only one over **balance data**:
  every assault enemy's contact `HitBox` deals the damage its `*_config.tres` declares, which
  is otherwise dead the moment a subclass forgets the re-apply above)
  and `tests/integration/test_contact_hitbox_geometry.gd` (its geometry companion: a contact
  `HitBox` must carry the body `CollisionShape2D`'s transform, not just its `Shape2D` — copying
  the shape alone drops the scale that sizes it, so the gunship rammed with an 18 px box against
  a 41.5 px hull)
  and `tests/integration/test_entity_sprite_transparency.gd` (the only invariant over **art**:
  no texture an entity under `assault/scenes/{enemies,player,projectiles,hazards,allies}` draws
  over the game world may be 90%+ fully opaque, because a painted-in background renders as a card
  that cuts a hard rectangle out of the starfield — the retired space station's `station_core.png` shipped at 100% and no
  gate step could see it, since `--import` loads no scene and `--quit` boots only `res://boot/…`.
  It reads scenes through `PackedScene.get_state()` rather than instantiating them, and resolves
  `Sprite2D.texture`, `AnimatedSprite2D.sprite_frames` and `AtlasTexture.atlas` — a
  `Sprite2D`-only walk finds 9 textures and four of the five roots contribute nothing)
  and `tests/integration/test_sprite_readability.gd` (Phase 17: enemy hulls, rockets and mines can be told from the hub's
  background and from the clouds, and every hull is the size of its class; a dark sprite is
  fixed with `scripts/rim-sprite.sh`, which shares `scripts/lib/sprite_edge.gd` with the gate)
  and `tests/integration/test_enemy_hurtbox_geometry.gd` (the other side of the same collision
  pair: every assault entity's `HurtBox` must **cover** its body `CollisionShape2D`, so armour is
  a damage *rule* on a full-size hurtbox and never an absent one — it carries a permanent
  boundary test that applies the rejected "narrow a boss hurtbox to its core" proposal (first "narrow the station core to 88 x 240") to a live
  Space Fortress and asserts it fails)
  and `tests/integration/test_player_bullet_lifetime.gd` (the projectile-lifetime rule above:
  every `WeaponBehavior` subclass — enumerated from the project class list, so a *future* one is
  covered too — hands off its bullet's lifetime, a pooled bullet is **not** freed by the same
  change, a bullet is consumed by its first damaging hit, and a deflected hit does not consume it)
  and `tests/integration/test_config_instance_isolation.gd` (the config-copy rule above: no two
  entity instances share a config object, the copy is value-identical to the shipped `.tres`, and
  every config class stays flat enough for a shallow `duplicate()` to be a complete copy — the
  roster is a directory sweep, so a new enemy is covered the day it lands)
  and `tests/integration/test_signal_emit_arity.gd` (a signal's declared parameter list is never
  checked by the engine against how it is actually emitted — the 2026-09-03 honesty fix to
  `Health.amount_changed`/`State.state_transition` only helped a reader, not the engine — so this
  sweeps every self-emitted signal project-wide and asserts declared arity matches every
  `.emit()` call site; its first run caught the same drift live in `MovementController`'s
  `action_single_press`/`action_double_press`, fixed alongside it)
  and `tests/integration/test_collision_layer_names.gd` (every collision layer bit used anywhere
  is named in `project.godot [layer_names]`, and every named layer has a matching
  `CollisionLayers` constant)
  and the Phase 17 roster gates (`test_mode_compatibility.gd`: every enemy lives, does its job and dies under one spec in both
  worlds; `test_enemy_docs.gd`: a checklist and a roster-page row per enemy; `test_state_light_sizes.gd`: light scale by hull
  length) and the Phase 4 specialist gates (below)
  — plus the boss family (`test_boss_death_sequence.gd`, `test_fortress_incoming_damage_paths.gd`, the fortress suites) and `tests/integration/test_enemy_mover_single_writer.gd`
  (the AI single-writer rule above).
  The Phase 4 specialist gates: in `test_sniper.gd` / `test_ram_corvette.gd` / `test_bomber.gd`, the behaviour rows of each
  specialist; the ordnance / armour / line-of-sight primitives are covered by `test_enemy_ordnance.gd`, `test_armor_query.gd`,
  `test_line_of_sight.gd` and the `ContactProfile` ARMOR rows in `test_contact_profile.gd`. Level 1's spawns are checked by layout
  lint rules, not pinned (above).
  A few characterization files also carry a handful of clearly-marked **intent** tests, which say
  so in a comment (e.g. `test_health_component.gd::test_amount_changed_declares_the_int_it_emits`).
  Read [`tests/README.md`](../../tests/README.md) before adding a test — it documents the
  save-file sandbox, and the signal-arity trap that will otherwise fail tests for reasons
  unrelated to the code under test.
- **Timers inside coroutines that can be abandoned:** prefer a `Time.get_ticks_msec()` deadline
  over `get_tree().create_timer()` when the wait can end early or the owner can be freed mid-wait.
  A `SceneTreeTimer` outlives an early `return` by its whole remaining duration, and a
  `GDScriptFunctionState` suspended when its object is freed is stranded outright; Godot only
  reports either at *process exit*, as `ObjectDB instances leaked` / `resources still in use`.
  **The gate cannot see those lines** — they arrive after GUT has set the exit code and they match
  none of `/agent/verify.sh`'s `FATAL` patterns, so a leaking suite still prints `GATE PASS`. Run
  `scripts/check-test-leaks.sh` (same arguments as gate step 3, plus a grep for the leak lines)
  after touching anything that awaits. `LevelDirector._wait_for_child_exit_or_timeout()` and
  `_wait_seconds()` are the worked example; `tests/integration/test_level_director_polling.gd` is
  the regression test.
- **Resource UIDs:** a UID is minted by the editor and cannot be written by hand, so a reference
  with no `uid=` is legal (Godot falls back to the `res://` path) but an *invented* one is a
  dangling reference that still loads. `tests/integration/test_resource_uid_integrity.gd` is the
  only tool for this: it reads UIDs from disk — never `ResourceUID`, whose answers depend on how
  warm the gitignored `.godot/uid_cache.bin` is, and which keeps dead UIDs alive as aliases —
  checks every `[ext_resource]` pairing, catches dangling and duplicated UIDs plus the UID-only
  references in `project.godot` / `export_presets.cfg`, and carries two canaries against a mass
  strip. **Do not run the Godot MCP `update_project_uids` tool** — as
  the MCP calls it it is a silent no-op (it searches `res:///work/repo/`), and pointed at `res://`
  by hand it resaves every scene, deleting all UIDs and all comments. Written up in
  [`tests/README.md`](../../tests/README.md).
- **Hazards (enemy rework phase 6):** (1) **hazards are sampled by the body** — a hazard node answers duck-typed
  `hazard_info() -> HazardInfo` and registers in `_enter_tree()` / unregisters in `_exit_tree()` (a *pooled* hazard, i.e. a mine, registers on `launch()` instead) with the static `Hazards`
  registry (`global/hazards/`); ships query `Hazards.accel_at / penalty_at / around`, no `Area2D` field, collision bit 12
  stays unallocated, and a hazard never writes a ship's velocity, position or rotation. A **wall is a segment** (Phase 8):
  `HazardInfo.segment_half != ZERO` makes `contains` / `penalty_at` / `around` measure to `closest_point()` and `context_avoid` steer round its
  ends; `exempt_group` lets an actor in that group (a twin pair) ignore its own wall. With no segment hazard every result is bit-identical. (2) **The mover owns enemy drift** —
  `EnemyMover` adds the pull as a decaying `HazardDrift`, applies the slow and the context-steering avoidance stage, and
  exposes `own_velocity()` (`actor.velocity − drift`); a brain's "am I stopped / settled" gate reads that, never raw
  `actor.velocity`. A committed attack is `mover.boost()` and ignores avoidance. With no hazard in reach, velocity and rotation
  are bit-identical to before. (3) **Runtime hazards are spawned deferred into the `HazardContainer`** — wrecks, debris
  fragments, Gravity Fields and reactor fields call `spawn_into(container, at, rot)` (a `call_deferred` attach, because kills
  happen inside a physics flush); the container is the node in group `hazard_container` (level 1 and the hub), never the enemy
  container; no container means nothing spawns and no rng is drawn. Randomness only from the dying enemy's seeded `rng`.
  Direct hazard damage is `Hazards.pulse_damage`. **A big hull is reached at its hull, not its centre (Ph19):** the Heavy Gunship,
  Carrier, Space Fortress and Dreadnought answer `hazard_hurt_box(at, radius)` / `hull_gap(at)` (`HullReach`), for `pulse_damage`
  and for `EmpPulse`; a blast touching an armoured hull is paid by the nearest open part. The same four crush the wrecks they run
  into (`HullCrusher`, placed structures only while `is_ramming()`). Details: [global.md](modules/global.md) → Hazards.
- **The heavy ships and the battlefield (Phase 19).** Every shared change is opt-in (a duck-typed question or an export whose default
  is the old behaviour), so a world with no hazard, wreck or asteroid is bit-identical. (1) **A gun asks for its own line:**
  `TurretMount.line_clear(target)`, from the muzzle, is passed by the host brain as `can_fire` and is **never** asked inside `tick()`,
  so a route cue always fires. (2) **Mass is `hazard_resistance`, steering is `hazard_avoidance`:** the brains write 1.0 resistance
  where a promised speed or leash must hold, and no avoidance within 250 px of a fixed destination. A ship that flies along its nose
  bends the heading it wants (`EnemyMover.steer_clear()` / `avoid_by_heading`), never its velocity. (3) **A capital wreck is pieces:**
  `ShipConfig.capital_wreck` + `wreck_chance` → `WreckScenes.spawn_capital()`; each piece is an ordinary `Wreck`, a ghost (not solid,
  not shootable, not cover) until no ship is on it. (4) **A guided rocket goes round one blocker** (`CoverDetour`), found at its body's
  width; hugging the cover still works, plain rockets still hit it, torpedoes and bombs pass through. (5) **A route ship feels no
  pull, sight or avoidance rule**; damage, EMP, wrecks and projectile rules do reach it. None of it is a boss phase.
- **Mines, minefields and the Mine Layer (enemy rework phase 7):**
  1. **Mines are one family.** `EnemyMine extends EnemyOrdnance` (`assault/scenes/projectiles/enemy_ordnance/mines/enemy_mine.gd`),
     `enum Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }` (append-only). One scene per variant under `mines/`;
     PROXIMITY **is** the Bomber's `enemy_ordnance/mine.tscn` (same path, no UID). Variant numbers (trigger, warning, blast,
     effect) live in the scene; a dropper overrides only `arm_delay`, `eject_time` and the life. `EnemyMineScenes` reads scene
     exports without instancing, so gates never type a number. Warning rule for every scene:
     `(trigger_radius + effect_radius) / warning_time >= 440 + own_speed`. A mine is never in `enemies`, never scored, and a pooled
     mine never frees itself. `mine_life` 0 means "never fizzles".
  2. **Hostility.** `Hostility.PLAYER` (every mine an enemy lays) is set off by player hurtboxes only and blasts through
     `ContactBlast`. `Hostility.ALL` (placed mines) is also set off by a layer-512 area whose `get_parent()` is in group `enemies`
     and blasts through `Hazards.pulse_damage` (Ph6's rule that environmental blasts hurt both sides). `BaseEnemy` does not join
     `enemies`: a new enemy that placed mines must see joins it in its own `_ready()`.
  3. **A pooled hazard registers on `launch()`, not in `_enter_tree()`.** A mine sits idle in its `BulletPool`; it registers when a
     life starts and unregisters in `_mark_done()` and `_exit_tree()` (a fading mine is no hazard). Any later pooled hazard follows
     this. A mine never writes a ship's velocity, position or rotation.
  4. **The measured footprint.** `HazardInfo.kind = &"mine"`, `radius = trigger_radius + hazard_pad` (80 + 60), `avoid_weight` 1.0
     for every mine, `velocity` for moving mines (plus `carry_velocity`, set by a drifting parent), no pull, slow or LOS block.
     Measured with `Steering.context_avoid`: `hazard_avoidance` >= 0.8 keeps a ship >= 145 px from a mine centre, 0.6-0.7 skirts at
     90-110 px, 0.5 grazes. A smaller pad or weight lets a 0.6 ship cut inside the trigger.
  5. **Placed mines.** `placed = true` makes a mine self-owned (`expired -> queue_free`, no `ProjectileLifetime` backstop, `mine_life =
     placed_life`, default 0). The setup is a deferred `_start_if_placed()` queued by `_ready()`, and the `ProximityArea` mask is set
     from `hostility` in `launch()`, because Godot readies children before their parent: a `Minefield` configures its children in its
     own `_ready()`. A lone mine dropped in any scene arms, registers and triggers.
  6. **Chain.** A CHAIN detonation calls `chain_trigger(chain_delay)` on every live mine whose centre is within `chain_radius` (via
     `Hazards.around`, kind `&"mine"`); a chained mine skips its warning; only CHAIN mines propagate. **`enemy_mine.gd` must not name
     its own `class_name`** (`as EnemyMine`, `Array[EnemyMine]`): the self-reference leaks at exit and fails `verify.sh` with every test green.
  7. **Boost disruption and EMP are player hooks, applied by duck type.** `PlayerBase.apply_boost_disruption(strength, seconds)`
     (strongest and longest win, never stacked; `boost_efficiency()`, `boost_disruption_changed(efficiency: float)`,
     `MIN_BOOST_EFFICIENCY` 0.15). A disrupted speed scales only its **excess** over a floor: `PlayerBase.disrupted_speed(speed,
     floor)` = `floor + (speed - floor) * efficiency`, so a disruption never slows the ship below normal flight; efficiency is checked
     **before** a tank or charge is spent. `EmpPulse.emit(tree, at, radius, seconds, source) -> int` (`global/components/emp_pulse.gd`)
     is the one EMP entry point; Phase 9 (t5) gave it a trailing `targets` bitmask (default `TARGET_PLAYER`, so Ph7 calls are
     unchanged) and made `PlayerBase.apply_emp()` a full boost disruption **plus** a timed ability lock (see *Electronic warfare*).
  8. **The Mine Layer** (`assault/scenes/enemies/mine_layer/`) lays one line of 6 mines per pass across the player's path, never a
     spray, and builds unsafe regions gradually (one line per ~10-14 s in Open Space, one per Assault life). Its mines live in the enemy
     container through `BulletPool.persist_after_owner_death`, and in Open Space they never fizzle, so an area the player leaves and
     returns to is still dangerous. **Nothing that drops persistent mines goes in an `ENEMIES_CLEARED` section** (layout lint
     L8 `clears_in_time`). In LAY the layer skips the avoidance stage (it drives `mover.boost()`); entering DISENGAGE calls
     `mover.release_constraint()` so the Assault corridor never holds an exit in.
  Details: [assault.md](modules/assault.md) → *Mines and the Mine Layer*, [global.md](modules/global.md) → *Boost disruption* / *EMP*,
  `assault/scenes/enemies/mine_layer/ENEMY.md`, `assault/scenes/hazards/minefield/HAZARD.md`.
- **Enemy energy weapons (enemy rework phase 8, built from t2):**
  1. **One beam family, owner-driven.** `EnemyBeam extends Node2D` (`assault/scenes/projectiles/enemy_beams/enemy_beam.gd`,
     `enum Kind { BEAM, SWEEP, LANCE, TWIN }`, `enum Phase { OFF, TELEGRAPH, ACTIVE, FADE }`, both append-only) is a weapon
     component an owner holds: `setup(host, owner_group)`, `start()`, `tick(delta)` on the owner's physics tick, `cancel()`. **`tick()`
     is its only clock** — no `Timer`, `create_timer` or `_process` (`self_tick` exists for scene-placed props only). Emitter beams
     point along the node's **local +X**; the owner rotates the beam's parent, never the beam. `LaserRay` is
     not part of the family (the Space Fortress's spokes are `EnemyBeam`s). The old `LaserRay` has one opt-in, `registers_hazard` (Ph8 t17; level 1's columns and
     `LaserWallWave` set it): a `&"laser_wall"` segment from `start()` to the end of active, so enemies steer round a column. Since Phase 15 t5
     those level lasers also set `physics_clock` (every phase on the ray's physics tick; `LaserRay.lethal_window()`) and `hit_mask_override` 128:
     **level lasers hit only the player** (owner choice 10).
  2. **Tuning lives in the beam scenes** (`beam.tscn`, `sweep_beam.tscn`, `lance.tscn`, `twin_beam.tscn`; the Pulse Ring below),
     read through `EnemyBeamScenes.export_of()` — the Ph5/Ph7 rule, so a beam is identical whoever fires it and gates never type
     a number.
  3. **Friendly fire:** a beam hurts every node in `player`, `allies`, `enemies` and `asteroids` whose hurtbox **shape** meets it
     (`EnergyHitScan`, `Shape2D.collide`, exact for any shape, plus the triangles swept since the last tick), **except its owner
     set** (the host and every node in its `owner_group`). Enemy ordnance is never hit. Damage is a **direct emit**, so it bypasses
     `EnemyShield`, `ArmorPlate`s and `accepted_damage_types`; a plated Ram refuses it in its hull rule; the player's i-frames and
     shield apply. A beam kill scores like any kill. An armoured capital ship takes it on the open part crossed
     (`beam_hurt_boxes()`, Ph19 t17; else its armour only flashes).
  4. **Fairness is gated.** At most one hit per target per `rehit_interval` (0.55 s on every held beam: strictly above the player's
     0.5 s i-frames, because a re-hit on exactly 0.5 s lands before the idle-frame i-frame `Timer` expires); every beam draws a
     ≥ 3 px telegraph line on its path; static beams telegraph ≥ `0.25 + (hit_half_width + r_player) / 360` s, a sweep's tip never
     outruns 360 px/s, a lance commits ≥ 0.5 s with ≥ 0.25 s of uncommitted warning first. A later difficulty tier must stay
     inside them. Real-frame rows that race the player's i-frame `Timer` run at a **4×** clock, not 8×.
  Details: `assault/scenes/projectiles/enemy_beams/BEAMS.md`, [assault.md](modules/assault.md) → *Enemy energy weapons*;
  gates in `tests/integration/test_enemy_beams.gd`.
  5. **The Pulse Ring is the same family, not a beam kind.** `EnergyRing` (`energy_ring.tscn`, via `EnemyBeamScenes.ring_scene()`) is owner-ticked like a beam: a 0.8 s
     warning circle, then a 24 px band grows at 360 px/s to `max_radius` 280 (its outer edge never passes it) with two rotating 45 degree gaps; each target is hit once per
     ring, by the swept interval, by the same owner set and direct emit. Not `PulseRing` (Ph7's visual). Gate: `tests/integration/test_energy_ring.gd`.
  6. **Turret mounts are the aiming seam (t6).** Everything that aims and fires on a turret is a `TurretMount` (`assault/scenes/enemies/defense_turret/mounts/`),
     built at runtime from a host's `TurretMountSlot` markers by `TurretMountBuilder.build()`, one scene per `Variant` (`TurretMountScenes`; `HEAVY_CANNON` added in Ph10 t3, `SPREAD_CANNON` and `RAPID_PULSE` in Ph11 t3, `MISSILE_FAN` in Ph12 t3, `TORPEDO_TUBE` in Ph12 t4, `BROADSIDE_WALL` in Ph18 t13, whose slot also carries its own `rng`), with an optional `traverse_deg` arc limit (360 = none). A mount **writes only its own `rotation`**, never reads its
     host's type (Ph10 bolts the same mounts onto ships), keeps its tuning in its scene's exports, and gets its pools as **root children of the host**
     (`pool_specs()`), so rounds land in the enemy container. Static structures (the `DefenseTurret` first) have no mover, never rotate their root, and scroll with
     the Assault corridor through `AssaultDrift` (`global/components/assault_drift.gd`), firing only inside `EnemyWorld.view_rect()`; their `.tres` sets
     `counts_as_escape = false`. Details: [assault.md](modules/assault.md) → *Stationary Defense Turret and the turret mount*; gate `tests/integration/test_defense_turret.gd`.
  7. **Turret groups are coordinators, not parents (t9).** `TurretGroup` (`assault/scenes/structures/turret_group/`; structures that are not enemies live in
     `assault/scenes/structures/`) spawns its members deferred as siblings in the enemy container, joins them to its `owner_group` and announces them as orphans; it is
     never in `enemies` and never scored. `set_powered(false)` on every member is the only power coupling: the last provider's (a `PowerSource`'s) `died` darkens the
     whole group in the same call, for good. **A jammer link (Phase 20) is the second, separate coupling:** `TurretGroup.link_jammer()` (a slot member, or a tower
     beside the group named by `jammer_path`) speeds every member turret's cooldown while the tower is lit and stuns the group when it is killed; it is not a power
     provider. In Assault a wave-spawned group's x is **world-anchored** (`world_anchored_x`, the
     camera's horizontal pan removed in `_ready()` through `EnemyWorld`). Gate `tests/integration/test_turret_group.gd`.
  8. **A shield generator is a group member that bubbles the others (t9s).** `ShieldGenerator` (`assault/scenes/enemies/shield_generator/`, no mover, a brain) keeps a
     360° `EnemyShield` in sustain mode on every other live `BaseEnemy` member of its group (the power source included; never itself, never a member answering
     `is_fence_post()`), through the Support Ship's projected-shield path; a hurtbox whose absorber slot is already taken (a ward) is skipped, never displaced. No power
     (`set_powered(false)`) or no generator means no `sustain()`, so every bubble lapses after its heartbeat. Beams are direct emitters and bypass the bubbles. Gate
     `tests/integration/test_turret_group.gd` §13 on the test-only preset `tests/helpers/shielded_site.tscn`.
  9. **A laser fence is two destructible posts and a held or cycling beam (t10).** `LaserFence` (`assault/scenes/structures/laser_fence/`, a `Node2D`, never in `enemies`, never scored) owns two `LaserEmitter` posts (`assault/scenes/enemies/laser_emitter/`, no mover, no brain, `counts_as_escape` false, `is_fence_post()`) and one `twin_beam.tscn` `EnemyBeam` (damage 12, `avoid_weight` 1.0) that it ticks itself (`step(delta)`). `Mode.STATIC` warns once then holds; `Mode.CYCLE` flashes off 2.5 s / warn 0.9 s / on 3.0 s from `phase_offset`. The beam registers a `&"laser_wall"` hazard, so AI with `hazard_avoidance` steers round an end. A post's `died` (or exit) cancels the beam in the same call and the fence never relights; after the second post it lingers `linger_seconds` 1.0 (the posts' explosion particles spawn under it) then frees itself. Posts are never shielded. `world_anchored_x` as for groups; `AssaultDrift` carries it in Assault. `WaveBuilder.laser_fence()`. Gate `tests/integration/test_laser_fence.gd`.
  10. **A twin-laser pair is two drones, one rig and one clock (t12).** `TwinLaserPair` (`assault/scenes/enemies/twin_laser_drone/twin_laser_pair.gd`, a `RefCounted` both drones' brains hold, the `SquadController` precedent) binds two `TwinLaserDrone`s (and a controller, t13) into `owner_group` `&"twin_pair_<id>"` and owns one `twin_beam.tscn` as a **child of drone A** (one owner: A's death frees it). **Phase transitions happen only in the leader's tick** (A while it lives, else B); each brain mirrors the rig phase and moves itself through its own `EnemyMover` (ADVANCE = identical per-drone `boost()`, so a well's drift or a wreck strains the line). `| |A − B| − L | > length_tolerance` for `strain_seconds` collapses the beam; a drone's `died` / `tree_exiting` breaks the pair in the same call and the survivor never relights it. Assault frames are planned inside `inner_rect()` inset by `slot_tolerance`; one attack per life, deferred past TELEGRAPH / ADVANCE. Spawned by `TwinLaserPairSpawn` (`WaveBuilder.twin_laser_pair()`), never in an `ENEMIES_CLEARED` section. A hand-ticked drone test clears the body's `collision_mask` (no physics step between hand ticks, so the broadphase holds stale bodies). Gate `tests/integration/test_twin_laser_drones.gd`.
  11. **A Laser Tender launches a pair into a moving wall (t13).** `LaserTender` (`assault/scenes/enemies/laser_tender/`) is the rig's `controller`: `launch_pair(points)` (the Ph10 / Ph11 seam; **synchronous**, so call it on the physics step or from idle code, never from a physics callback) puts two drones at its cradles, binds them with the tender in the owner group (its own pair's beam never hurts it) and calls `TwinLaserPair.launch()`. LAUNCHED (appended to the rig's `Phase`) is a straight boost per drone to its point, a partial last step, a stop tick, and the rig leaves it `LAUNCH_SETTLE_TICKS` 2 ticks after the longer boost; then FORM on a **fixed** frame (`frame_fixed`, no player feed-forward), re-signed at the latch, advance capped at `standoff + overshoot`. At most one live pair; REARM 7 s; a SOLO drone it launched docks. Assault: an upper hold band reached by y, one launch per life, a budget expiring in the cradle telegraph lets the launch finish. Gate `tests/integration/test_laser_tender.gd`.
  12. **Twin drones and the tender idle in the hub; their Assault exits are measured once (t14).** Both the tender and a standalone pair idle round a `patrol_anchor` through `AnchorIdle` (Open Space only; `start_engaged` skips it). The pair's is updated by its leader only, the rig standing down into an appended `TwinLaserPair.Phase.IDLE` (`stand_down()` / `engage()`), and a stand-down never cuts a busy rig phase (an attack shown, its BREAK, a launch). The tender's duck-typed `recalls_drones()` (true in its idle phases) brings a launched pair home to dock. The two DISENGAGE exits are measured over `corridor_starts()` through `tests/helpers/ph8_exit_keys.gd` (`drone_exit()` / `tender_exit()`): the only place those probe keys are built, with the static `prepare_probe` hook (never a lambda: the memo keys on the Callable), so every caller after the first in a GUT run is a memo hit. Drone 5.37 s + 0.463 s reversal term, tender 3.82 s.
  13. **Phase 8 placement rules, in one place (t20).** (a) Static enemies (turret, heavy emplacement, shield generator, power source, fence post) set `counts_as_escape = false` in their
     `.tres`, so drifting off the bottom never breaks the combo; drones and the tender keep the default `true`. (b) A wave-spawned `TurretGroup` / `LaserFence` is world-anchored in x
     (`640 + 2 · design_x`, not camera-relative); a later placement author must not expect camera-relative x. (c) **No turret group, laser fence, twin pair or Laser Tender goes in an
     `ENEMIES_CLEARED` section** (persistent fire, persistent rockets, a pair that outlives being killed); layout lint L8 `clears_in_time`. (d) A static thing placed in
     deep_space must clear the level-start `LaserWallWave` as well as `Level1Director.laser_column_schedule()`. (e) Energy weapons hurt everything on the line except their owner set
     (item 4 above); a kill scores like any kill.
- **Electronic warfare (enemy rework phase 9, built from t1):**
  1. **The ability lock is a player hook, sampled by the body (t1).** `PlayerBase` locks the **H abilities and the K rockets only**:
     `abilities_locked()` is true inside a lit jammer field (`Hazards.jammer_at(global_position)`, a `HazardInfo` with `disables_abilities`),
     for that field's `stabilise_seconds` after the exit tick, and while a timed `apply_ability_lock(seconds, source)` runs (longest wins, never
     added, no stabilisation after it). Signals `ability_lock_changed(locked: bool)` (edges only) and `ability_press_refused()`;
     `ability_lock_fill()` for a HUD. It is checked in exactly three seams, each through `allow_ability_press()`: both ships' `_input` H
     loops (a locked press is refused, consumed, and spends nothing) and `RocketState._on_action` for `special_weapon` (after the empty
     sub-weapon and cooldown checks, before the launch). **Never locked:** thrust, turn, Shift boost and the Open Space Boost Drive on Shift, dash, warp, primary fire
     (`WeaponState` is not touched), `switch_weapon`, passive modules, effects already running, module `tick()` (cooldowns keep counting).
     **Clock rule:** every lock clock is `x -= delta`, over at `x <= 1e-6` (`PlayerBase._tick_clock`), so a lock of `s` seconds at 1/60 ends on
     tick `round(s · 60)`. A jammer is a `HazardField` with `disables_abilities` (written into its info **only while ACTIVE**, so a pulsed field's
     TELEGRAPH / QUIET count as outside) and `stabilise_seconds`. Gate `tests/integration/test_player_ability_lock.gd` (both real player scenes).
     **Tells (t2):** `AbilityLockStatic` on the ship, `JammedChip` + `LockGlyph` built by `MissionHud` (both HUD scenes), and the audio seam `EventBus.player_ability_lock_changed(locked)` (once per edge; `player_ordnance_hijacked(rocket, source)` declared for t4). No audio player. Gate `tests/integration/test_player_ability_lock_tells.gd`.
  2. **Seeking ordnance can be retargeted (t4); a player rocket never hits another player rocket.** The contract is duck-typed (the `is_armored()` precedent): a
     player seeker joins `SeekingOrdnance.GROUP` (`global/components/seeking_ordnance.gd`; `SeekingOrdnance.eligible(tree, at, reach)` nearest first) and answers
     `can_be_retargeted()`, `retarget(target, seconds, source)` (`seconds < 0` = the rocket's own `hijack_seconds`), `is_retargeted()`, `jam_guidance(source)`, signals
     `retargeted(source: Node)` / `retarget_ended()`. Only `homing_missile` implements it (a `WarheadMissile` is never eligible); a rocket is claimed at most once, never
     inside a lit jammer. A **hijacked** rocket turns at `hijack_turn_rate` 1.6 rad/s toward its new target, eases 500 → 380 px/s, fizzles after 2.5 s or at once when its
     source is freed, hurts the player **only through a `ContactBlast`** (18, r 40) once armed (0.25 s **and** once ≥ 60 px from the target), keeps its full 100 on enemies
     (the lure), and is shot down by one player bullet (`HurtBox` 512 / 64, open only while hijacked). Its HitBox and the warhead's ignore any area whose parent is a
     `homing_missile`. Every end goes through `_finish()` (the lifetime expiry too), so `retarget_ended` always fires for a hijack. Inside a lit jammer field every seeker
     flies straight. Tuning on `homing_missile.tscn`. Gate `tests/integration/test_seeking_ordnance.gd`.
  3. **EMP disrupts systems, never the hull, and is routed by `answers_emp()` (t5).** `EmpPulse.emit(tree, at, radius, seconds, source,
     targets := TARGET_PLAYER) -> int` (`TARGET_PLAYER` 1, `TARGET_ENEMIES` 2, `TARGET_SEEKERS` 4, `TARGET_ALL` 7; one centre-distance `<=` rule; returns ships
     reached, seekers never counted). **Player:** `apply_emp()` = `apply_boost_disruption(1.0, s)` + `apply_ability_lock(s, source)` (the lock ends on tick
     `round(s · 60)`, no stabilisation). **Enemies:** `BaseEnemy.answers_emp()` (default `is_ai_driven()`, or `is_route_driven()` since Phase 15 t3) is the one routing question every EMP source asks; an
     answering enemy's `apply_emp(seconds, source)` (longest wins) calls `mover.halt()` then `EnemyBrain.on_emp_started()` once, shows a code-built blue-white
     `EmpStatic` (`global/components/emp_static.gd`), and for the window `_physics_process` skips `brain.tick()` (no fire, no decision, the Assault budget frozen)
     while the mover still steps; hurtbox, body and health are untouched, so **an EMP'd enemy can be shot**. The clock (`<= 1e-6` rule) runs ahead of the no-brain
     return, so a brainless override still ends; `suspend_ai()` clears a live window. `TwinLaserDroneBrain.on_emp_started()` releases the pair (drone A's beam is
     freed), `LaserTenderBrain.on_emp_started()` drops a launch telegraph; any beam brain of a mover-driven ship must override it (sweep row). **Seekers:**
     `TARGET_SEEKERS` calls `jam_guidance(source)` on `SeekingOrdnance.GROUP` and `SeekingOrdnance.ENEMY_GROUP` (`&"enemy_seeking_ordnance"`: an `EnemyRocket` with
     `turn_rate > 0` from `launch()` to `_mark_done()` / `reset()`; jammed = `is_guiding()` false for the rest of its life). **The EMP mine** passes
     `TARGET_PLAYER | TARGET_SEEKERS` when enemy-laid and `TARGET_ALL` when placed (`Hostility.ALL`). Gates `tests/unit/test_emp_pulse.gd`,
     `tests/integration/test_enemy_emp.gd` (both harnesses), the EMP rows of `test_player_ability_lock.gd` / `test_player_boost_disruption.gd`.
  **The EMP zone (t11)** is a placed `EmpZone` (`assault/scenes/hazards/emp_zone/`, a `Node2D` composing a cycled `HazardField`) that makes one `EmpPulse.emit(..., TARGET_ALL)` per cycle; see [assault.md](modules/assault.md) → *EMP Zone*.
  **The Jamming Structure (t7)** is three static towers (`assault/scenes/enemies/jamming_structure/`, `sector_jammer/`, `pulsed_jammer/`; one `JammingStructure` script) whose child `HazardField` (kind `&"jammer"`, `avoid_weight` 0) is the lock's field; its EMP answer is `HazardField.suppress(seconds)` (field quiet, tower shootable), enemy seekers (rockets and pursuit bombs) fly straight inside a lit field, and the Missile Corvette and every `RocketBatteryMount` fire Dumb at a player in one (an ordered `kind_override` stays); see [assault.md](modules/assault.md) → *Jamming Structure*.
  **The Hacker Frigate (t8)** (`assault/scenes/enemies/hacker_frigate/`) holds medium-long range on a lopsided arc (0.18 / 0.30 rad/s), slides out of the player's nose and route cones toward the nearer edge, breaks off with committed boosts when rushed (Open Space) or a view-clamped request (Assault), stays inside `view_rect().grow(-60)` for a 9 s Assault budget and idles round an anchor in the hub. **Its Hijack Pulse (t9):** a TELEGRAPH any damage cancels, then a PULSE in which `HijackPulse` control darts (`assault/scenes/projectiles/hijack_pulse/`, no collision areas, pooled with no `persist_after_owner_death`) fly from its hull centre to up to 3 eligible player homing rockets within 650 px and in sight (Ph6 LOS: enemy bodies never block) and hand them to the player through the t4 retarget contract; the player must be within `pulse_trigger_range` 870 and in sight; one pulse per Assault life; the Disruptor hook (`pulse_lock_seconds`, 0 on the base ship) locks abilities at PULSE end through `HackerFrigate.lock_player_abilities()`. Measured: a salvo a still player fires at it is claimed heading away and never blasts that player. Its measured exit is built only in `tests/helpers/ph9_exit_keys.gd`; see [assault.md](modules/assault.md) → *Hacker Frigate*.
  **Level 1 (t14)** places one Hacker (planet_approach 42.0 s) and, after it has gone, one local jammer (62.0 s, world x 480), both drawn in `level_1_layout.tscn`; layout lint L13 `no_emp_in_assault` keeps every EMP source and the sector jammer out of Assault levels.
  Details: [global.md](modules/global.md) → *Ability lock*, *Seeking ordnance* and *EMP hook*.
- **Git:** `agent/auto-dev` is the working branch; `main` is merged by the owner only. The rules are in `CLAUDE.md`.

---

## Per-entity behaviour docs

Each combat entity carries a behaviour doc **beside its scene**, mirroring a common format:

- **Racers:** `assault/scenes/race/racers/<name>/RACER.md` (6 racers)
- **Assault enemies:** `assault/scenes/enemies/<name>/ENEMY.md` (the wave enemies + the `space_fortress` and `dreadnought` bosses)
- **Assault hazards:** `assault/scenes/hazards/<name>/HAZARD.md` (11 hazard folders: big/small asteroid, laser_ray, gravity_well, energy_anomaly, gravity_field, reactor_field, engine_wake, emp_zone, wreck — wrecks, derelict structures and drifting debris — and minefield)
- **Assault structures:** `assault/scenes/structures/<name>/STRUCTURE.md` (Ph8: turret_group, laser_fence)
- **Race track hazards:** `assault/scenes/race/track/RACE_HAZARDS.md` (walls, asteroids, lasers + the lethal-hazard / AI-avoidance system)

Level 1's **finale** is the `ENEMIES_CLEARED` `CloudDescent` section of
`assault/scenes/levels/edelia/1/level_1_layout.tscn`, documented in
[assault.md](modules/assault.md) — it is a run of waves, not an entity.

The first **boss entity** is `assault/scenes/enemies/space_fortress/` — the **Space Fortress** (Phase 11), a 360° armoured ring hull
over nine destructible parts (five batteries, a hangar, two shield generators, a core) that runs four boss phases (`batteries` →
`shields_exposed` → `core_exposed` → `critical`) and dies with its core. It is placed in Level 1 by the `station_assault` section
(the section keeps its internal name), between `asteroid_belt` and `planet_approach`, which uses `EndCondition.ENEMIES_CLEARED` so the
level cannot continue until the fortress is destroyed, and it patrols its own combat zone in the Open Space hub. See
[`space_fortress/ENEMY.md`](../../assault/scenes/enemies/space_fortress/ENEMY.md). It replaced the legacy two-phase **space station**
mini-boss, retired with its tests in Phase 11 t11 (history: `docs/epics-done/station-mini-boss/`).

A second boss entity is Phase 12's: `assault/scenes/enemies/dreadnought/` — the **Dreadnought**, a hunting boss with an armoured
208 × 448 hull over eight parts that are all vulnerable from the start (the player picks the order), a generator bubble on core and engines, and
**two** phase tracks on one host (`PhaseDriver` hull `hunting` → `critical`, `EngineDriver` engines `twin_engines` → `listing` → `crippled`). Not
placed in a level (Phase 15); it hunts on long arcs (engine loss changes the path), fires broadsides, a missile fan and a torpedo (each silenced by its part's death), lays an engine-wake hazard, rams when critical, bursts interceptors from wrecked weapons, has hand-drawn modular art and patrols the Open Space hub (draw 22). Nothing in it was play-tested. See [`dreadnought/ENEMY.md`](../../assault/scenes/enemies/dreadnought/ENEMY.md).

Its shared machinery lives in `global/boss/` so later bosses, and since Phase 18 the Carrier (hangars, shield, ram, trail, ladder) and the Heavy Gunship (ladder), reuse it: `BossPhase` / `BossPhaseDriver` (the phase ladder and its "every
phase changes two things" rule), `ShieldSector`, `ReinforcementBay` / `BossReinforcements` / `EscortContainer` (escorts launch from
specific parts into one `<boss>Escorts` container, a sibling of the boss freed with it, announced on
`EventBus.boss_escort_spawned(escort, boss)`; `ScoreTracker` pays their kills and nothing else), `RamCycle` / `RamLane` (a capital ship's ram and its lane), `WakeTrail` (its exhaust trail) and `BossDeathSequence` (the death
spectacle; the boss itself owns the timer that frees the wreck) — [global.md](modules/global.md) → *Boss reinforcements*. The
handoff into `planet_approach` needs **no** `LevelDirector` change: `_wait_enemies_cleared()` polls the enemy container's child
count, so a wreck that stays parented (and its escort container) holds its section open for free.

For spawning enemies via `WaveBuilder`, see [`docs/enemy-roster.md`](../enemy-roster.md).

---

## Related docs

- [`docs/game-reference.md`](../game-reference.md) — the index of all game content
- [`docs/standards/documentation.md`](../standards/documentation.md) — the writing rules and templates for game documents
- [`docs/game-structure.md`](../game-structure.md) — game loop & mode transitions
- [`docs/enemy-roster.md`](../enemy-roster.md) — WaveBuilder spawn reference
- [`docs/game/systems/scoring.md`](../game/systems/scoring.md) & [`docs/assault-spawning-scoring-internals.md`](../assault-spawning-scoring-internals.md) — scoring
- [`docs/BULLET_POOL.md`](../BULLET_POOL.md) — bullet pooling
- [`tests/README.md`](../../tests/README.md) — how to run and write tests
- [`addons/gut/LOCAL_PATCHES.md`](../../addons/gut/LOCAL_PATCHES.md) — the three changes made
  to GUT for Godot 4.6.3; re-apply on any GUT upgrade, and
  `tests/integration/test_gut_local_patches.gd` fails if you forget
- [`docs/plans/`](../plans/) — one directory per feature: context, research, plan, the
  independent review verdict, and the implementation log. The audit trail for unattended work
- [`docs/epics-done/`](../epics-done/) — one dossier per finished epic (`PRD.md` / `SOURCES.md` /
  `REPORT.md`). **Start here** for why a shipped system is built the way it is, where its tuning
  numbers came from, and what is known to be unfinished about it

---

## Keeping this current

After any structural change to scenes or scripts, invoke the **`game-documentation`**
skill (`.claude/skills/game-documentation/`) to keep this hub, the per-entity docs, the game
reference and `CLAUDE.md` in sync.
