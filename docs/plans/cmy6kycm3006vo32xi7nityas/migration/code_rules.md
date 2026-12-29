# Migration record: general code rules (t1)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task.

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 46 | **Engine:** Godot 4.6 | merged | standards/gdscript.md → Godot version |
| 48-49 | **Composition over inheritance** | merged | standards/gdscript.md → Components and inheritance |
| 50-54 | **Config-driven enemies** | already there | global.md → ShipConfig and per-instance config resources; standards/gdscript.md → Data in resources |
| 55 | **The object `load()`/`preload()` returns is still shared | merged | standards/gdscript.md → Data in resources |
| 71-74 | **The mouse is read in exactly one line | already there | modules/open_space.md → 3.2.1; standards/gdscript.md → Coupling and ownership |
| 75-80 | reads no `Input`, because `Input.warp_mouse()` | already there | modules/open_space.md → 3.2.1 |
| 81 | **State machines** | merged | standards/gdscript.md → State, time and randomness |
| 82 | folder for complex entities; simpler enemies | wrong | An enemy has an `EnemyBrain` with an `EnemyMover` (`global/enemy_ai/`), or `enum` phases in its script; not `enum` phases only. `gdscript.md` → 7 says so |
| 83-86 | **Signal arity & logging** | merged | standards/gdscript.md → Signals; standards/gdscript.md → Performance |
| 87-88 | **Design-unit coordinates** | merged | standards/gdscript.md → Data in resources |
| 521-525 | **Resource UIDs | already there | tests/README.md → Never run the Godot MCP; standards/gdscript.md → Data in resources |
| 526-529 | **Never hand-type a `uid://` | merged | standards/gdscript.md → Data in resources |

Line 87 is true for spawn and formation offsets only: routes and layouts are drawn in view pixels and are not scaled
(`spawn_entry_resource.gd`, `wave_manager.gd`). The standards say both.

## Bullets moved out of `PROJECT.md` → Conventions

`P` is the line of the bullet in `docs/architecture/PROJECT.md` at `1142efbe`. Every bullet below is deleted there.

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| P85 | Engine | merged | `gdscript.md` → 1 |
| P86-91 | Assault level time runs on physics ticks | merged | `gdscript.md` → 7; detail already in `assault_levels.md` → *The level clock* and `assault_routes.md` → *Route spawning* |
| P92-95 | Editor-callable code never instantiates an enemy scene | merged | `gdscript.md` → 2; detail already in `assault_levels.md` → *Layouts and the compiler* and `assault_routes.md` → *Cues and route actions* |
| P111-113 | Composition over inheritance | merged | `gdscript.md` → 3 |
| P114-134 | Config-driven enemies | merged | `gdscript.md` → 6; detail already in `global.md` → *`ShipConfig`*, `global_enemy_ai.md` → *Enemy difficulty* and `open_space.md` → *Difficulty* |
| P135-140 | One writer of its motion | merged | `gdscript.md` → 11; detail already in `global_enemy_ai.md` → *Enemy AI* |
| P272-276 | Brains tick on physics | merged | `gdscript.md` → 7; detail already in `global_enemy_ai.md` → *Enemy AI*. The `AIStateMachine` sentence is history of the deleted path mover |
| P277-283 | The mode is declared by the world | merged | `gdscript.md` → 11; detail already in `global_enemy_ai.md` → *Enemy AI* (`EnemyWorld`) |
| P284-290 | Every physics collision layer bit has a name | merged | `gdscript.md` → 6; detail already in `global_combat.md` → *CollisionLayers* |
| P291-297 | The mouse is read in one line | merged | `gdscript.md` → 11; the `get_global_mouse_position()` choice added to `open_space.md` → 3.2.1 |
| P298-300 | One writer per transform | merged | `gdscript.md` → 11; detail already in `open_space.md` → 3.2.1 |
| P301-304 | State machines | merged | `gdscript.md` → 7; detail already in `global.md` → *State machine*. The deleted Fighter `states/` folder is history |
| P305-310 | Signal arity | merged | `gdscript.md` → 5. The two fixed signals and their date are history |
| P311-314 | Logging | merged | `gdscript.md` → 10; the link in `global_combat.md` → *Health* now points there |
| P315-316 | Coordinates | merged | `gdscript.md` → 6 |
| P317-326 | Unlockable content needs a source | merged | `gdscript.md` → 6; detail already in `tests/README.md` → the two unlock gates |
| P327-345 | Projectile lifetime | merged | `gdscript.md` → 11; the stop, deflect and pierce rules added to `assault.md` → *Projectiles & bullet pool* |
| P418-428 | Timers inside coroutines | merged | `gdscript.md` → 7; detail already in `tests/README.md` → the `LevelDirector` leak trap |
| P429-439 | Resource UIDs | merged | `gdscript.md` → 6; detail already in `tests/README.md` |
| P605 | Git | already there | `CLAUDE.md`, which holds the git rules |

## Corrected while moving

- The coroutine bullet said the gate cannot see leaked objects. Step 3 of `/agent/verify.sh` fails on
  `ObjectDB instances leaked` and `resources still in use`. `gdscript.md` → 7 says so.
- `assault.md` → *Projectiles & bullet pool* said the player path must not connect `expired` to `queue_free`.
  `WeaponBehavior._launch()` does connect it (`weapon_behavior.gd`); the paragraph is rewritten.

## For t11

`tests/README.md` still says in places that leaks do not fail the gate, and that the `LevelDirector` waits measure
`Time.get_ticks_msec()`. They sum physics delta (`level_director.gd`).
