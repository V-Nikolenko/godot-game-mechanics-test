# How game code is written

These rules apply to every change of a `.gd`, `.tscn` or `.tres` file. They are how this project is written today;
section 14 lists where older code differs. A rule marked *(Godot)* is the engine's guidance, which the project does not,
or not fully, follow yet. A rule marked *(new)* is one the project adds here. How to wire a component into an entity:
[global.md → Integration recipes](../architecture/modules/global.md#5-integration-recipes--how-to-add-x-to-an-entity).

## 1. Godot version

- The project runs **Godot 4.6**, Forward+. The viewport is 1280 × 720 (the window opens at 1920 × 1080).
- A scene saved by the 4.6 editor gains a unique id per node, and only 36 of the 201 scenes have them. **Never
  re-save scenes in bulk or as a side effect.** One commit that upgrades all project files, as Godot suggests, is a
  decision for the owner and never part of another task.
- Since 4.5, `duplicate(true)` no longer copies resources of other files; `duplicate_deep()` is the explicit form.
  The flat configs of section 6 avoid the question.

## 2. Scenes and folders

- One folder per game mode, then one per entity. Script, scene, config and document lie together.
  Example: `assault/scenes/enemies/bomber/`.
- A scene works alone. Its parent passes in what it needs (`setup(...)`, an export); it does not fetch it from above.
  Example: `TurretMount.setup()`.
- A child may ask its direct parent (`ProjectileLifetime`). It does not reach for the parent's parent, and nothing
  uses a `/root/` path.
- Code the editor calls (`@tool`) never instantiates an enemy scene: enemy root scripts are not `@tool`, so the editor
  holds a placeholder. Read the scene through `PackedScene.get_state()` (`LayoutSpawn.ghost_texture()`). A resource the
  editor calls a method on is itself `@tool` (formations, route data).

## 3. Components and inheritance

- Build entities from `global/components/`. Inherit only for a true family: `BaseEnemy`, `ShipModuleBase`,
  `WeaponBehavior`.
- A component does one job, is configured from outside and reports by signal. Example: `Health`.
- **A new thing opts in by answering a question by method; the code that asks does not change.** `ArmorPlate` asks
  `is_high_impact()` of a projectile; `EnemyBullet` asks `stops_enemy_rounds()` of what it hits, and only `Wreck` says
  yes.
- A new kind is a new scene, resource or subclass of the family. An enum grows at the end.

## 4. Responsibilities and size

- The root wires, the brain decides, the mover moves. Example: `bomber.gd`, `BomberBrain`, `EnemyMover`.
- A script past 500 lines is a signal to split along a responsibility before adding more *(new)*. Nothing checks it.

## 5. Signals

- Down by call, up by signal: an owner calls its children, a child reports by signal (`Health.amount_changed`).
- Name a signal in the past tense when something happened *(Godot)*: `died`, `amount_changed`.
- Declare a signal with exactly the arguments it is emitted with. Godot does not check this, and a handler of the
  wrong shape is a runtime error. Gate: `test_signal_emit_arity.gd`.
- Connect by reference (`_health.amount_changed.connect(...)`). Connect by name only where just a `Node` is known.
- `EventBus` is only for systems that cannot know each other. Example: `boss_escort_spawned`, heard by `ScoreTracker`.

## 6. Data in resources

- Tuning lives in a `Resource` (`*_config.tres`). Where the scene's `Health` node differs, the `.tres` wins.
- **What `load()` / `preload()` returns is shared by the whole game: never write to it.** `ShipConfig.privatise()` gives
  each entity a private copy, complete only while the config stays flat. Gate: `test_config_instance_isolation.gd`.
- A ramming enemy re-applies `collision_damage` to its `ContactHitBox` in `_ready()`; the scene's node has its own
  default. Gate: `test_enemy_contact_damage.gd`.
- Difficulty is applied once, to the private copy
  ([global_enemy_ai.md → Enemy difficulty](../architecture/modules/global_enemy_ai.md#enemy-difficulty); what it changes:
  [difficulty](../game/systems/difficulty.md)).
- Offsets of waves, spawns and formation slots are **design units** (640 × 360), scaled by `ArenaCamera.WORLD_SCALE`:
  never pre-multiply. Routes and layouts are drawn in view pixels (1280 × 720) and are not scaled.
- Every physics layer bit in use has a name in `project.godot` and a constant in `CollisionLayers`; code uses the
  constant. Gate: `test_collision_layer_names.gd`.
- A `uid://` is minted, never typed and never copied from another file. A reference without one is legal (Godot uses
  the path); an invented one dangles. Never run the Godot MCP `update_project_uids` tool. How to mint:
  [tests/README.md](../../tests/README.md#never-run-the-godot-mcp-update_project_uids-tool). Gate:
  `test_resource_uid_integrity.gd`.
- Unlockable content needs a pickup in the world: nothing else calls `unlock()`, so a new id without one can never be
  reached. Gates: `test_module_unlock_sources.gd`, `test_weapon_unlock_sources.gd`.

## 7. State, time and randomness

- The player uses a `StateMachine` and racers use a `RacerStateMachine`, both with one `State` per file
  (`assault/scenes/player/states/`). Enemies use an `EnemyBrain` with an `EnemyMover`, or an `enum` phase in their
  script.
- An enum whose values are stored or compared as numbers only grows at the end. Example: `EnemyBeam.Kind`.
- **Enemies, enemy weapons, levels and encounters count `delta` on the physics tick**; a clock is over at `x <= 1e-6`
  (`LevelDirector.CLOCK_EPSILON`). No `Timer`, `_process` or `create_timer()` decides when an enemy acts or a level
  moves on: a test that steps the game never fires them. Gate for levels: `test_level_clock.gd`.
- `Timer` nodes are fine for the player's cooldowns (`dash_state.gd`) and for effects.
- **A wait that can be abandoned uses a deadline it checks itself, not a `SceneTreeTimer`.** The timer outlives an early
  `return`, and a coroutine whose object is freed is stranded. Godot reports both at exit (`ObjectDB instances leaked`,
  `resources still in use`), and step 3 of `/agent/verify.sh` fails on those lines. After touching anything that awaits,
  run `scripts/check-test-leaks.sh`. Example: `LevelDirector._wait_for_child_exit_or_timeout()`; gate:
  `test_level_director_polling.gd`.
- Enemies, levels and encounters draw from their owner's seeded `RandomNumberGenerator` (`EnemyBrain.rng`). Effects and
  the spread of the player's shots may use the global functions.

## 8. Names and formatting

- Godot's style guide: `snake_case` files and functions, `PascalCase` classes, `CONSTANT_CASE`, `_private`, tabs,
  `and` / `or` / `not`.
- The file name matches the class (`ship_turn_controller.gd` is `ShipTurnController`). `class_name` comes before
  `extends`.
- Ids are `StringName` (`&"default"`).
- A class and its exports have a `##` comment (`bomber.gd`).
- A comment says why, not which phase or task *(new)*.
- New code lines are up to 100 characters, comments up to 120 *(new)*.

## 9. Types

- Every variable, parameter and return is typed.
- Use a typed `Array[...]` when the element type is known (`Array[RouteStop]`), and a typed `Dictionary[..., ...]` too
  *(Godot)*.
- `as` turns a wrong type into `null` without a word. Use a typed variable when the type must hold, and `as` only when
  `null` is handled *(Godot)*.

## 10. Performance

- Measure before optimising *(Godot)*.
- Pool what enemies and allies fire often ([BULLET_POOL.md](../BULLET_POOL.md)). The player's bullets are unpooled on
  purpose.
- Anything that can print every frame or every hit goes behind `if OS.is_stdout_verbose():`
  (`Health`, `StateMachine`); run Godot with `--verbose` to see it. `push_warning` / `push_error` stay unconditional:
  they are for things that should not happen.
- Keep a reference to a fixed node instead of looking it up every frame *(Godot)*. Asking a group for things that come
  and go is normal here.

## 11. Coupling and ownership

- `global/` does not name code of a mode *(new)*.
- Ask a question by method (`has_method("is_armored")`, `ArmorQuery`), not by class. Say what the answer means where
  it is asked.
- The mode (Assault or Open Space) is declared by the world: find it through `EnemyWorld`, the only code that looks up
  the Assault camera's group.
- **One writer of an enemy's motion:** `EnemyMover` alone writes `velocity` and `rotation` and calls `move_and_slide()`;
  the brain only requests. A `RouteFollower` takes over through `suspend_ai()`. Gate:
  `test_enemy_mover_single_writer.gd`.
- **One writer of the Open Space ship's `rotation`:** `ShipTurnController`. Others call `face_instant()`. Gate for ship
  modules: `test_ship_rotation_single_writer.gd`.
- **One line reads the mouse** (`player_ship.gd::_handle_rotation`); everything after it takes the cursor as a
  `Vector2`. A headless test cannot place a cursor, so code that reads the mouse itself cannot be tested.
- **Every projectile has exactly one owner:** a `BulletPool` recycles it, or it frees itself when it leaves the world.
  Who can hit whom: [projectiles](../game/systems/projectiles.md). Gate for player bullets: `test_player_bullet_lifetime.gd`.
- Scripts that name each other by class can form a cycle that leaks at exit; `laser_tender.gd` therefore names neither
  `RouteFollower` nor `WaveManager`. A script using its own class as a type is normal (`Array[FighterBrain]`,
  `Array[Wreck]`). Leave that type out only when `scripts/check-test-leaks.sh` reports a leak, as `enemy_mine.gd` does.

## 12. Logic, presentation and UI

- Rules live in components, brains and autoloads.
- Effects, lights and sounds react to signals (`DamageReaction`, `LowHealthSmoke`).
- UI listens to `EventBus` or an autoload and sends requests; it holds no game rule. `ShipModuleState.equip()`, not the
  menu, refuses a locked module.
- Add an autoload only for data needed everywhere *(Godot)*.

## 13. When not to abstract

- No base class, signal, setting or component before a second user exists *(new)*. Prefer the plain solution inside one
  script to a framework; three similar lines are fine.

## 14. Where the code differs today

These rules are for new and changed code; nobody refactors only to comply. Counted on 2026-12-28 over the 450 scripts
(65,857 lines) in `assault`, `open_space`, `infiltration`, `global`, `boot`, `cutscenes` and `dialog`; a tab counts as
one character.

| Rule | Today |
|---|---|
| Code lines up to 100 characters, comments up to 120 | About 900 code lines and 2,700 comment lines are longer. (Over 100 characters, code and comments together: about 5,600) |
| Think before 500 lines | 30 scripts are longer, mostly enemy brains; the largest, `fighter_brain.gd`, has 2,360 |
| `global/` does not name mode code | about 20 scripts do, among them `boss_reinforcements.gd` and `player_menu.gd` |
| No reaching for the parent's parent | `armor_plate.gd`, `mine_wake.gd`, and the last fallback of `BulletPool` |
| Signals connected by reference | 10 connections by name, where only a `Node` is known, for example in `encounter.gd` |
| Signal names in the past tense | some are not, for example `state_transition`, `movement_lock`, `action_single_press` |
| Levels and gameplay count on the physics tick | `skill_challenge_runner.gd` ends a skill challenge with `create_timer()`, and so does the EMP Blast's stun of a legacy enemy; a `LaserRay` without `physics_clock` uses timers; `ScrollController` and the combo window of `ScoreTracker` run in `_process`; the two bosses free their wreck by a `Timer` node |
| States run on the physics tick | `StateMachine` calls `process_physics()` from `_process`, so the player's states run on drawn frames |
| File name matches the class | 21 do not, for example `health_component.gd` (`Health`) |
| A `##` comment on a class and its exports | about 1 script in 10 has none near its top, and about 600 of 2,000 exports have none |
| `class_name` before `extends` | 14 scripts in `infiltration/` have the other order |
| `and` / `or` / `not` | 8 lines use `!` or `&&`, among them `dash_state.gd` and `movement_controller.gd` |
| Every variable, parameter and return is typed | about 30 places are not, for example in `weapon_state.gd` and `state_machine.gd` |
| Typed `Array` and `Dictionary` | about 200 variables, parameters and returns are a plain `Array`, 340 a plain `Dictionary`; no typed `Dictionary` at all |
| Comments without project history | about 600 mentions of a phase |
