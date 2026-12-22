# Phase 16 — behaviour-driven difficulty tiers: plan

Plan stage, epic `cmug256v6005tm52wh0nd6wxl`, task `cmug256vd0061m52wj2awm4l3` (2026-12-22). Built on `1-context.md` (what exists,
requirements R1-R12, hand-overs H1-H13, lever inventory) and `2-research.md` (scope check S1-S12, findings F1-F6, options). Task keys
(t1 … t13) are the keys of `tasks.json` in this directory.

## Summary for the owner

- **For the player:** a new Settings choice (ESC → Settings): Easy, Normal, Hard, Very Hard. Normal plays exactly as today. Easy
  enemies think slower, telegraph longer, aim worse and coordinate less; Hard ones predict better, wait less and coordinate tighter;
  Very Hard adds visible behaviour — the sniper's fake aiming line, more fake dashes and orbit flips, snipers relocating sooner to
  more varied angles, a Hacker pulse that briefly locks abilities.
- **Never changed:** hit points (hull, parts, plates, shields, repairs), damage, speeds, sizes, ranges, score — a test fails if any
  difficulty touches them. Changing the setting affects enemies that arrive next (in a mission: from the next mission).
- **Open Space:** the encounter budget and the gap between surprise encounters scale; squads share fewer flank slots on Easy.
- **Assault:** level ships fly drawn routes, so difficulty there is level content: a spawn, cue or event can be marked "not on Easy",
  "Very Hard only", etc.; level 1 gets a few variants. Bosses, turret groups and jammers there take the difficulty like Open Space.
- **Built:** the setting, one editable table of factors, a short per-enemy list of which numbers are decision / telegraph / cooldown
  / prediction / coordination, rockets and turret guns, the director, layout variants linted per difficulty, tests.
- **Left out:** an "only N attackers at once" token system and morale; beams, mines and hazards (Phase 20); live re-tuning.
- **Risks:** small number changes may go unnoticed (so Very Hard leans on visible branches); nothing was play-tested; shorter
  telegraphs are held above reaction-time floors by tests.
- **Your choices (default in brackets):** (1) damage and speed frozen? [yes] (2) shields, repair, plates count as HP? [yes]
  (3) rockets and turret guns now, beams and mines later? [yes] (4) no token system? [yes] (5) Phase 4's "boosting player gets a
  homing bomb, never a mine wall" unchanged? [yes] (6) Assault bosses / turrets / jammers take the difficulty? [yes] (7) Very Hard
  gives the ordinary Hacker a 1 s ability lock? [yes] (8) enemy search / leash timings unchanged? [yes]

## For every task

- **Names.** Everything is called *difficulty*, never bare *tier* (that word already means `EncounterTether.idle_tier` and the
  sniper's firing-point tiers). Class `EnemyDifficulty` (`global/enemy_ai/enemy_difficulty.gd`, static only, no node, `@tool`):
  `enum Level { EASY, NORMAL, HARD, VERY_HARD }` (0..3, append-only), `NAMES: Array[StringName] = [&"easy", &"normal", &"hard",
  &"very_hard"]`, `MASK_ALL := 15` (bit = `1 << level`), `static func current() -> int`, `set_override(level)`,
  `clear_override()`, `override_level() -> int` (-1 = none), `FACTORS` (the one factor table; t9 adds `DIRECTOR` / `COMMS`), `apply(config, shipped, level)` and
  `apply_to_object(obj, level)` (§2.3).
- **Store.** `SettingsState` key `difficulty` in section `gameplay` (StringName, default `&"normal"`), `get_difficulty()`,
  `set_difficulty(value)`, `signal difficulty_changed(value: StringName)`. No new autoload. `EnemyDifficulty.current()` = the
  override if set, else the stored value looked up through `Engine.get_main_loop().root.get_node_or_null(^"SettingsState")`
  (never the autoload's bare name: the class runs in `@tool` editor code), else NORMAL.
- **Suite guard.** `res://.gutconfig.json` names a GUT pre-run hook that calls `EnemyDifficulty.set_override(Level.NORMAL)`; every
  test that sets another level restores `set_override(Level.NORMAL)` in `after_each`. The whole existing suite is a Normal
  characterisation and must stay green **unedited**.
- **Normal is identity.** At NORMAL the applier returns before touching anything (no multiply by 1.0, no write), the director uses
  its exports unchanged, the compiler emits exactly today's sections. Bit-identical is the bar.
- **Where it lands.** Once per enemy, at the first `BaseEnemy._enter_tree()` after `privatise()`, onto the **private** config,
  computed from the **shipped** values. Level = `BaseEnemy.difficulty_override` (≥ 0) → NORMAL if the enemy has a child answering
  `has_method(&"finish_route")` (a `RouteFollower`; never name the class in `base_enemy.gd`) → `EnemyDifficulty.current()`.
  `BaseEnemy.difficulty_level()` returns the level applied. A field a spawner or test wrote before `add_child()` (private value ≠
  shipped value) is left alone. The shared `.tres` is never written.
- **Route ships stay Normal**, always (their route actions read the private config while lint reads the shipped `.tres`). Assault
  difficulty is layout content: `difficulty_mask` on `LayoutSpawn`, `RouteCueMarker`, `LayoutEvent` (§2.12).
- **Tag maps live in the config script as consts** (not stored properties, so flatness and `duplicate()` are untouched):
  `const DIFFICULTY_LEVERS := { &"field": &"category" }`, optional `const DIFFICULTY_VALUES := { &"field": [easy, normal, hard,
  very_hard] }` (absolute values; Normal entry must equal the shipped default), optional `const DIFFICULTY_FLOORS := { &"field":
  min }` and `DIFFICULTY_CEILINGS`. Weapon scene scripts (`EnemyRocket`, `TurretMount` and subclasses) declare the same consts.
  Maps merge down the script inheritance chain (subclass wins).
- **Categories** (`StringName`): `&"decision"`, `&"telegraph"`, `&"cooldown"`, `&"coordination"` (time multipliers), `&"lead"`
  (prediction times / rates, multiplier up on Hard), `&"accuracy"` (0..1 knob), `&"spread"` (aim error, multiplier down on Hard),
  `&"guidance"` (rocket steering). Variety and branches use `DIFFICULTY_VALUES` only.
- **Never tagged** (a sweep enforces it, §2.5): `max_health`, part / module / plate HP, `*health*`, `*_hp`, `*damage*`, `*speed*`,
  `*radius*`, `*range*`, `shield_*`, `repair_*`, `lock_seconds`, `engage_seconds`, `route_*`, `*_life*`, `max_time`, `threat_cost`,
  `score_*`, `counts_*`, hazard fields, geometry, gaps inside a burst (`aimed_gap`, `forward_gap`, `stream_interval`, `salvo_gap`).
- **Randomness.** A difficulty is an input, never a source of randomness. A Very Hard branch draws from `brain.rng` only while on.
  No extra rng draw anywhere at Normal.
- **Mid-session change** applies to enemies that spawn next; live enemies keep their copy; an Assault level reads the difficulty
  once when it compiles its layout (next mission).
- **Tests.** GUT, `tests/`. Per-difficulty test files are named `test_difficulty_*.gd`. Behaviour rows are hand-ticked, at two or
  three levels, not four × every family. Read `tests/README.md` first (`SaveSandbox`, signal arity, coroutine leaks). Use
  `difficulty_override` or `EnemyDifficulty.set_override()` (restore NORMAL) — never write `SettingsState` to pick a level for an
  enemy test.
- **Conventions.** Signals declared with their arguments; per-frame prints behind `OS.is_stdout_verbose()`; never hand-type a
  `uid://`; GUT ≤ 240 s and this phase's whole addition ≤ 13 s (§8); gate output < 1 MiB. `bash /agent/verify.sh` green before
  finishing; after a structural change run the `updating-project-docs` skill (CLAUDE.md, PROJECT.md, module doc, ENEMY.md).
- **Decision log.** A deviation a later phase depends on goes into `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under
  Phase 16. Nothing here was play-tested; say so wherever numbers are documented.

## 1. Problem

Today every enemy plays one way. The idea document (§29) asks for four difficulties that change **how enemies behave, not how much
HP they have**: Easy — slower decisions, larger telegraphs, fewer coordinated attacks; Normal — today; Hard — better prediction,
tighter coordination, shorter cooldowns; Very Hard — extra behaviour branches (the sniper's decoy telegraph, a sniper that relocates
sooner with more varied angles, more feints). The player has no way to pick a difficulty. Earlier phases left the hooks: the
`TargetInfo` accuracy knob (Ph1), timings on every enemy config (Ph2-12), the sniper's decoy flag (Ph4), the Disruptor lock (Ph9),
boss attack concurrency (Ph11-12), the director's one difficulty budget (Ph13), and the Phase 15 hand-over that Assault difficulty
must be route / cue variants because Assault ships fly routes with their brains suspended.

## 2. Design

### 2.1 The difficulty value: store, getter, override, suite guard (t1)

**`SettingsState`** (`global/autoloads/settings_state.gd`) gains, following its two existing keys exactly:
`const SECTION_GAMEPLAY := "gameplay"`, `const KEY_DIFFICULTY := "difficulty"`, `const DIFFICULTY_VALUES: Array[StringName] =
[&"easy", &"normal", &"hard", &"very_hard"]`, `const DEFAULT_DIFFICULTY: StringName = &"normal"`, `var _difficulty`,
`get_difficulty() -> StringName`, `set_difficulty(value: StringName)` (unknown value → `push_warning` and ignored; equal value →
no save, no signal), `signal difficulty_changed(value: StringName)`, saved in `_save()` and read in `_load()` (unknown stored value
→ Normal with a warning). The header comment's rule "another key in this same store" is the reason; no new autoload.

**`EnemyDifficulty`** (`global/enemy_ai/enemy_difficulty.gd`, `@tool`, `class_name EnemyDifficulty extends RefCounted`, static
members only):

```gdscript
enum Level { EASY, NORMAL, HARD, VERY_HARD }          # append-only
const NAMES: Array[StringName] = [&"easy", &"normal", &"hard", &"very_hard"]
const MASK_ALL := 15
static var _override: int = -1
static func current() -> int        # override ≥ 0 → it; else SettingsState via the root lookup; else NORMAL
static func set_override(level: int) -> void
static func clear_override() -> void
static func override_level() -> int
static func level_of(name: StringName) -> int         # NAMES.find(), unknown → NORMAL
static func bit(level: int) -> int                    # 1 << level
```

`current()` looks the store up with `Engine.get_main_loop()` → `SceneTree.root.get_node_or_null(^"SettingsState")` →
`call(&"get_difficulty")`, and answers NORMAL if any step is missing (editor, off-tree tests, a bare `SceneTree`). It never refers to
the autoload's global name: layout code is `@tool` and runs in the editor, where autoloads are not instanced.

**Suite guard.** `SettingsState` loads `user://settings.cfg` at boot, so a developer who last played on Hard would run the whole
Normal-characterised suite on Hard. Prevention: add `res://.gutconfig.json` containing only `{"pre_run_script":
"res://tests/hooks/pre_run_difficulty.gd"}`; the hook (`extends GutHookScript`) calls `EnemyDifficulty.set_override(
EnemyDifficulty.Level.NORMAL)`. GUT's command line loads `res://.gutconfig.json` by default (`addons/gut/cli/gut_cli.gd:119`) and the
gate command in `/agent/verify.sh` passes no `-gconfig`, so the gate picks it up unchanged. **Verify before relying on it:** run the
gate command with `-gpo` with and without the file and diff the effective options — only `pre_run_script` may differ. If anything
else differs, or the hook does not run, fall back to: `current()` returns NORMAL while no override is set and
`OS.get_cmdline_args()` contains `addons/gut/gut_cmdln.gd` (document the fallback in DECISIONS). Detection: a gate row
(`test_difficulty_suite_guard.gd`) asserts `EnemyDifficulty.current() == NORMAL` and `override_level() == NORMAL`, and that the hook
script exists and is named by `.gutconfig.json` (or that the fallback path is active). Every later per-difficulty test restores
`set_override(Level.NORMAL)` in `after_each`, so the guard holds whatever the run order.

`test_project_load_integrity.gd` loads every `.gd` outside `addons/`: the hook must load and compile cleanly (it extends GUT's
`GutHookScript`, which exists). `test_suite_integrity.gd` sweeps only `test_*.gd`, so the hook is not mistaken for a test.

**`FACTORS` and the applier also live in this file** (§2.3 / §2.4) — t1 creates the file with the enum, store lookup, override and
the `FACTORS` table with the values of §2.4; t3 adds the applier; t9 adds the `DIRECTOR` and `COMMS` dictionaries (§2.11).

### 2.2 The Settings row (t2)

`global/ui/pause_menu/settings_panel.tscn` gains `Rows/Row2` (label "Difficulty", value label) built like Row0 / Row1;
`settings_panel.gd` appends it to `_rows` / `_value_lbls`, adds `_cycle_difficulty(delta)` (wraps easy → normal → hard → very_hard →
easy through `SettingsState.DIFFICULTY_VALUES`) and a `_refresh()` branch showing "Easy" / "Normal" / "Hard" / "Very Hard", and
connects `SettingsState.difficulty_changed` like the other two rows so a change made elsewhere is reflected. A one-line hint under
the row: "Applies to enemies that arrive next; in a mission, from the next mission." Rows 0 and 1 keep their indices (existing
`test_pause_menu_settings.gd` rows address them by index and stay unedited). No title screen exists; this is the player-facing
choice (R10). The panel is reachable from the ESC menu in Open Space and in missions.

### 2.3 The application seam and the applier rules (t3)

**Seam** — `assault/scenes/enemies/base_enemy.gd`:

```gdscript
# -1 = take the level from the game (route ship → NORMAL, else EnemyDifficulty.current()). Set before add_child().
var difficulty_override: int = -1
var _difficulty_level: int = -1          # -1 until the first _enter_tree()
var _shipped_config: Resource            # the shared resource privatise() last duplicated (read-only, never written)

func _init():      _privatise_config()
func _enter_tree():
	_privatise_config()
	if _difficulty_level < 0:
		_difficulty_level = _resolve_difficulty()
		var cfg = get("config")
		if cfg is ShipConfig and _difficulty_level != EnemyDifficulty.Level.NORMAL:
			EnemyDifficulty.apply(cfg, _shipped_config if _shipped_config != null else cfg.duplicate(), _difficulty_level)
func difficulty_level() -> int   # NORMAL until applied
```

- `_privatise_config()` captures `get("config")` into `_shipped_config` **only when it still has a `resource_path`** (i.e. is the
  shared object about to be duplicated), then calls `ShipConfig.privatise(self)`. If a `.tscn` override or a test substitutes an
  unsaved config (no path) after `_init()`, `_shipped_config` is reset to null at `_enter_tree()` and the config's own current values
  serve as shipped (a `duplicate()` snapshot taken before applying). `ShipConfig.privatise()` itself is **not** changed (it also
  serves `AllyFighter` and `ScoreTracker`, which must never take a difficulty).
- `_resolve_difficulty()`: `difficulty_override` if ≥ 0; NORMAL if any child `has_method(&"finish_route")` (WaveManager, the
  tender's `launch_route_pair`, the carrier's cue launch and the boss bays' `assault_routes` all add the `RouteFollower` before
  `add_child()`; verified `wave_manager.gd:415-417`, `laser_tender.gd:149-152`, `boss_reinforcements.gd:356-359`); else
  `EnemyDifficulty.current()`. **Do not name `RouteFollower` in `base_enemy.gd`** (script cycles leak at exit — the Phase 15 rule
  for `laser_tender.gd` / `carrier.gd`).
- Runs once (re-parenting does not re-apply), before any child's `_ready()` and before the root's `_ready()` (which copies config
  values onto patterns / brain vars in Razor, Swarm, Fighter, Gatling, Carrier, Jammer, Fortress, Dreadnought).
- Children spawned by an enemy (hangar drones, bay escorts, turret-group members, tender drones in Open Space, asteroid splits) take
  the level the same way at their own first `_enter_tree()` — the global, unless they carry a follower. Tests that want a whole
  family at one level use `EnemyDifficulty.set_override()`; `difficulty_override` is for single-entity rows.

**Applier** — `EnemyDifficulty.apply(config: Resource, shipped: Resource, level: int) -> void` and `apply_to_object(obj: Object,
level: int) -> void` (weapon scenes, §2.9; shipped = the object's current values, so it must be called exactly once on freshly reset
values). Both return immediately at NORMAL. For each field, merged from the script chain's `DIFFICULTY_LEVERS` /
`DIFFICULTY_VALUES` (subclass wins; read with `get_script_constant_map()` per script, walking `get_base_script()`):

1. **Untouched rule:** skip the field if `config.get(f) != shipped.get(f)` (a spawner / test wrote it before `add_child()`; their
   write wins). A write equal to the shipped value is indistinguishable and gets scaled — harmless.
2. **Absolute values** (`DIFFICULTY_VALUES[f] = [e, n, h, vh]`): write `[level]` **only if the shipped value equals the Normal
   entry**. A variant `.tres` sharing the script (e.g. the Hacker Disruptor's `pulse_lock_seconds` 1.5 against the Normal entry 0.0)
   keeps its authored value at every difficulty.
3. **Multipliers** (`DIFFICULTY_LEVERS[f] = category`): `v = shipped × FACTORS[category][level]` for `decision`, `telegraph`,
   `cooldown`, `coordination`, `lead`, `spread`, `guidance`. `accuracy`: Easy `shipped × 0.5`, Hard / Very Hard `min(1.0, shipped +
   0.15)`, clamped 0..1.
4. **Kinds:** `float` as computed; `int` → `roundi(v)`, and ≥ 1 when shipped ≥ 1 (a count never rounds to 0); `bool` only through
   `DIFFICULTY_VALUES` (a bool in `DIFFICULTY_LEVERS` is a sweep error).
5. **Floors and ceilings**, after scaling: global floor for `telegraph` 0.25 s and for `decision` 0.1 s; per-field
   `DIFFICULTY_FLOORS[f]` (the larger of the two applies); the effective floor is capped by the shipped value (a difficulty never
   *raises* a short value to a floor, it only refuses to shorten below it). `DIFFICULTY_CEILINGS[f]` caps from above.
6. A tag naming a field that does not exist, or a non-numeric field in `DIFFICULTY_LEVERS`, is a `push_error` at runtime and a gate
   failure (§4.3).

`*_min` / `*_max` pairs scaled by the same factor keep their order; a floor that breaks `min ≤ max` is a sweep failure.

### 2.4 The factor table (t1 writes it, t3 uses it)

`EnemyDifficulty.FACTORS` — the one table the owner edits. Every number is *(judgement)*: no source publishes per-difficulty values
(research F1-F6 justify the shape only). Index = `Level` (Easy, Normal, Hard, Very Hard).

| Category | Easy | Normal | Hard | Very Hard | Meaning |
|---|---|---|---|---|---|
| `decision` | 1.4 | 1.0 | 0.8 | 0.7 | notice times, re-pick / relocate caps, holds (floor 0.1 s) |
| `telegraph` | 1.3 | 1.0 | 0.85 | 0.8 | wind-ups, aim, salvo / pulse telegraphs (floor 0.25 s, per-field floors) |
| `cooldown` | 1.3 | 1.0 | 0.8 | 0.75 | periods and gaps **between** bursts / salvos / passes |
| `coordination` | 1.5 | 1.0 | 0.8 | 0.8 | squad waits (flank / lead / sync waits, staggers) |
| `lead` | 0.6 | 1.0 | 1.2 | 1.2 | prediction times, lead fractions, tracking rates (per-field ceilings) |
| `spread` | 1.3 | 1.0 | 0.8 | 0.8 | aim error |
| `guidance` | 0.75 | 1.0 | 1.15 | 1.2 | rocket turn rate and guidance time |
| `accuracy` | × 0.5 | — | + 0.15 | + 0.15 | the `TargetInfo` accuracy knob, clamped 0..1 |

The director's numbers and the comms numbers (Open Space encounter director, t9) are added to the same file as `DIRECTOR` and
`COMMS` dictionaries, so all difficulty numbers sit together.

### 2.5 What never changes: the HP identity sweep (t3)

R2 / R11: "HP identical across tiers". Defined broadly (owner choices 1 and 2, defaults taken): hit points **and** everything that
decides how much damage is dealt or absorbed, how fast things move, how big they are and how far they reach.

- **Forbidden tag patterns** (checked over every `DIFFICULTY_LEVERS` / `DIFFICULTY_VALUES` key of every config and weapon script):
  `max_health`, `*health*`, `*_hp`, `*damage*`, `*speed*`, `*radius*`, `*range*`, `shield_*`, `repair_*`, `lock_seconds`,
  `engage_seconds`, `route_*`, `*_life*`, `max_time`, `threat_cost`, `score_*`, `counts_*`, `hazard_*`, `wreck_*`, and the burst gaps
  `aimed_gap`, `forward_gap`, `stream_interval`, `salvo_gap`. `turn_rate` / `*_track_rate` are allowed (tracking, not travel speed).
- **Built-entity identity:** for every enemy scene under `assault/scenes/enemies/` with a `BaseEnemy` root (directory sweep, the
  roster shape of `test_config_instance_isolation.gd`), spawned with `difficulty_override` = each of the four levels: the root
  `Health.max_health` / `current_health`, every `EnemyModule` part's health, every `ArmorPlate`'s health, every `EnemyShield`'s
  capacity and regeneration, the contact `HitBox.damage`, and every config field **not** in the merged maps are equal to the Normal
  spawn's.

### 2.6 Small craft: Swarm, Razor, Fighter, Gatling (t4)

Tag maps (verify each field name against the config; the sweep fails on an unknown one). `notice_time` → `decision` on every family
that has it (21 of the 24 configs).

| Family | `DIFFICULTY_LEVERS` | `DIFFICULTY_VALUES` / floors / promotions |
|---|---|---|
| Fighter (`fighter_config.gd`) | telegraph `burst_telegraph`; cooldown `min_burst_period`; accuracy `aimed_accuracy`; spread `aimed_spread`, `forward_spread`; coordination `flank_wait_max`, `lead_wait_max`, `flank_stagger`, `run_in_max`; decision `cover_hold`, `reposition_max`; lead `aim_lead_min`, `aim_lead_max`, `reaction_lead` | **promote** `fighter_brain.gd` `LEAD_MIN` 0.3 / `LEAD_MAX` 0.8 → `aim_lead_min` / `aim_lead_max`, `REACTION_LEAD` 1.2 → `reaction_lead` (config fields with today's values, brain reads `config.`) |
| Gatling (`gatling_interceptor_config.gd`) | telegraph `spin_up_seconds`; cooldown `cooldown_seconds`, `reposition_min`, `reposition_max`; accuracy `accuracy`; spread `stream_spread`, `convergence_aim_error_deg`; coordination `sync_wait_max`, `swing_in_max`; lead `aim_lead_min/max`, `convergence_lead_min/max` | **promote** `LEAD_MIN/MAX` 0.3/0.8, `CONVERGENCE_LEAD_MIN/MAX` 0.4/0.8 |
| Razor Drone (`razor_drone_config.gd`) | telegraph `windup_seconds` (0.5); lead `dash_prediction_time`; accuracy `pulse_accuracy` | values `fake_chance` [0.15, 0.35, 0.45, 0.6] (feints), `reverse_chance` [0.2, 0.35, 0.45, 0.5]; **promote** the hard-coded `pattern.accuracy = 0.0` (`razor_drone.gd:52`) → `pulse_accuracy` 0.0 (R8: the post-miss pulse becomes 0.15 on Hard) |
| Swarm Drone (`swarm_drone_config.gd`) | telegraph `windup_seconds` (0.4); lead `lead_time_min`, `lead_time_max`, `boost_lead`; coordination `rear_engage_seconds` | **promote** `SWARM_BOOST_LEAD` 0.6 → `boost_lead` |

Untagged on purpose: burst gaps (density and the round-lifetime sweep), round counts, `passes`, `commit_flash_seconds` (0.12 s, a
flash, not a dodge window), `route_*`. Each promotion is mechanical and Normal-identical; before promoting, confirm the const really
is a prediction lever (bigger = better prediction); drop it from the map otherwise and say so in DECISIONS. These four families copy
config values into patterns / brain vars at `_ready()` — the seam (§2.3) lands before that; rows must read the **copied** value
(pattern / brain var), not the config.

**R8 — the accuracy knob:** `TargetInfo.aim_direction(from, shot_speed, accuracy)` is unchanged; the difficulty moves the number
passed: Fighter `aimed_accuracy` 0.7 → Easy 0.35 / Hard 0.85; Gatling `accuracy` 0.8 → 0.4 / 0.95; Razor `pulse_accuracy` 0.0 →
0.0 / 0.15.

### 2.7 Specialists A: Sniper, Ram Corvette, Bomber (t5)

| Family | `DIFFICULTY_LEVERS` | values / floors / promotions |
|---|---|---|
| Sniper (`sniper_config.gd`) | telegraph `aim_seconds` (1.3); decision `relocate_cap` (4.0), `break_cap` (2.0), `break_min` (1.0), `settle_cap`; lead `aim_track_rate` (2.0) | floor `aim_seconds` 1.0; values `decoy_telegraph` [false, false, false, true], `min_bearing_change` [45, 45, 50, 60] (degrees — the field is degrees, `sniper_config.gd:37`), `random_candidates` [3, 3, 4, 5], `seed_jitter` [15, 15, 20, 25]; **promote** `sniper_brain.gd` `SETTLE_CAP` 1.5 → `settle_cap`. `lock_seconds` 0.5 never tagged (H3 floor) |
| Ram Corvette (`ram_corvette_config.gd`) | telegraph `wind_up_seconds` (0.65); lead `lead_min`, `lead_max`, `windup_track_rate`; accuracy `windup_track_fraction`; decision `line_up_cap`, `stagger_seconds` | floor `wind_up_seconds` 0.5 (IDEAS §5.7 "0.5-0.8 s") |
| Bomber (`bomber_config.gd`) | decision `replan_interval`, `approach_cap`, `reposition_min`, `reposition_max`; cooldown `min_run_period`; telegraph `mine_warning`, `gravity_bomb_fuse`, `gravity_bomb_arm_delay`, `mine_arm_delay`; lead `lead_factor`, `horizon`, `pursuit_lead`, `pursuit_turn_rate` | ceiling `lead_factor` 1.0 |

Result, the IDEAS §29 example: a Very Hard sniper aims for 1.04 s (Normal 1.3, floor 1.0), locks for 0.5 s at every difficulty,
relocates after at most 2.8 s (Normal 4.0), demands 60° of bearing change between firing points, samples five random candidates
with 25° jitter, and first shows a decoy line (Phase 4 t14's `Phase.DECOY`, 0.6 s, CHARGING only) — the same HP. Owner choice 5
(default): the Phase 4 boosting-player rule (pursuit bomb, never a mine wall, above `mine_speed_max` 440 px/s) is unchanged at every
difficulty.

### 2.8 Specialists B: Missile Corvette, Support Ship, Mine Layer, Hacker, Laser Tender / Twin-Laser (t6)

| Family | `DIFFICULTY_LEVERS` | values / floors |
|---|---|---|
| Missile Corvette | telegraph `salvo_telegraph` (0.7); cooldown `salvo_period_min`, `salvo_period_max`, `boost_salvo_cooldown`; lead `salvo_lead_step` | floor `salvo_telegraph` 0.5. Rockets themselves: §2.9 |
| Support Ship | decision `min_ward_seconds`, `no_ward_grace`; cooldown `escort_cooldown` | **`repair_period`, `repair_fraction`, `shield_capacity` frozen** (HP-like, owner choice 2) |
| Mine Layer | cooldown `pass_period_min`, `pass_period_max`, `tail_drop_cooldown`; telegraph `mine_arm_delay`; lead `lead_horizon`; decision `approach_max_seconds` | mine-type weights, counts, live caps untouched |
| Hacker Frigate | telegraph `pulse_telegraph` (0.9); cooldown `pulse_period_min`, `pulse_period_max`, `first_pulse_delay` | floor `pulse_telegraph` 0.6; values `pulse_lock_seconds` [0.0, 0.0, 0.0, 1.0] (owner choice 7; the Disruptor `.tres` keeps 1.5 by applier rule 2) |
| Laser Tender | telegraph `launch_telegraph` (0.6); cooldown `rearm_seconds`, `attack_period_min`, `attack_period_max`; lead `lead_time_max` | — |
| Twin-Laser Drone | `notice_time` and any attack-period fields its config has | beam telegraph stays in `twin_beam.tscn` (beams out of scope) |

A long Hacker movement row writes `first_pulse_delay = 1000` (CLAUDE.md) — an explicit write, so rule 1 keeps it at every level.

### 2.9 Weapon scenes: rockets and turret mounts (t7)

Owner choice 3 (default): rockets and turret mounts this phase; beams, mines, rings stay (their fairness inequalities read scene
exports; Phase 20). Weapon scenes are pooled and `reset()` restores scene values on every acquire, so the difficulty is applied by
the **launcher**, after acquire / build and before use, with `EnemyDifficulty.apply_to_object(obj, host.difficulty_level())`.
Route ships answer NORMAL, so a route corvette's or heavy's guns and rockets are unchanged.

- **`EnemyRocket`** (`assault/scenes/projectiles/enemy_rockets/enemy_rocket.gd`): `DIFFICULTY_LEVERS = { &"turn_rate":
  &"guidance", &"guidance_seconds": &"guidance", &"lead_max": &"lead" }`, ceiling `lead_max` 1.0. **`warning_time` untagged** (the
  warhead fairness row reads it). Applied in `MissileCorvette.fire()` and `RocketBatteryMount._launch_one()` between acquire and
  `launch()` (the rocket re-applies its exports in `launch()`, `enemy_rocket.gd:201`); a cluster's submunitions inherit nothing
  extra. Any other launcher found by `q callers EnemyRocket.launch` gets the same line.
- **`TurretMount`** (`assault/scenes/enemies/defense_turret/mounts/turret_mount.gd` and subclasses): `cooldown_seconds` →
  cooldown, `charge_seconds` → telegraph (floor 0.25), `lead_blend` → accuracy. Applied once in `TurretMountBuilder.build()` with
  the host's level, **before** the builder sizes the mount's pools (so a Very Hard cooldown gets a pool sized for it) and **before**
  any host writes its own config values onto a mount (Carrier `missile_cooldown` → dorsal mount, `carrier.gd:121-122`; the root's
  cooldown / pursuit writes) — so a config-driven mount value is scaled once (by the config), never twice. Subclass exports
  (missile fan, torpedo tube, burst cannon, spread cannon, rapid pulse) are inventoried and tagged where they are cooldowns,
  telegraphs or leads.
- Gate rows read the built objects, not the scenes: the Carrier dorsal mount's cooldown at Hard is exactly `7.0 × 0.8`; pools at
  Very Hard satisfy the existing pool-size rules (`test_turret_mount_variants.gd`, `test_fortress_weapons.gd` shapes) evaluated with
  the tiered period.

### 2.10 Heavies, bosses and structures (t8)

| Family | `DIFFICULTY_LEVERS` | values / floors |
|---|---|---|
| Heavy Gunship | cooldown `emergency_period`, `break_rearm`; telegraph `vent_seconds` (a longer vent on Easy = a longer opening) | guns through §2.9 mounts |
| Carrier | cooldown `pulse_cooldown`, `missile_cooldown`, `launch_period`, `first_launch_delay`; telegraph `door_open_seconds` (0.8) | floor `door_open_seconds` 0.6; launch counts and caps untouched |
| Space Fortress | cooldown `spoke_period`, `ring_period`, `core_ring_period` | values `max_concurrent_attacks` [1, 2, 3, 3], `critical_max_concurrent_attacks` [2, 3, 4, 4] (`space_fortress_config.gd:97-98`; the boss token gate `FortressBrain.attack_gate()`) |
| Dreadnought | telegraph `ram_wind_up_seconds` (1.2); cooldown `broadside_cooldown_seconds`, `ram_cooldown`, `jets_cooldown`; lead `ram_lead_min`, `ram_lead_max`, `hunt_lead` | floor `ram_wind_up_seconds` 0.9; values `max_concurrent_attacks` [1, 2, 3, 3], `critical_max_concurrent_attacks` [2, 3, 4, 4] (`dreadnought_config.gd:52-54`) |
| Jamming structures | telegraph `cycle_telegraph` | `stabilise_seconds` (a player lock duration) untouched |
| Defense turret | `notice_time` | guns through §2.9 |

The §25 phase rule (`phase_snapshot()`, every phase changes ≥ 2 of 6 aspects) is about the ladder's structure; no ladder threshold,
part HP or phase field is tagged. Pools built from config periods at `_ready()` (the Fortress `CoreRingPool`, battery pools) are
built after the seam and so already sized from the tiered value — a Very Hard row asserts it. Owner choice 6 (default): in Assault
the Fortress, turret groups' members and jammers (layout `LayoutMotion.OWN`, no follower) take the global difficulty; the Fortress's
Assault escorts carry a follower and stay Normal. The frozen Assault density bounds (`test_dreadnought_density.gd`, the fortress
measured row) stay Normal-only rows; Hard raises boss density by design.

### 2.11 Coordination channel and the EncounterDirector budget (t9)

**`SquadComms`** (`global/enemy_ai/squad_comms.gd`): `REACT_COOLDOWN` stays the Normal default; add `var react_cooldown: float =
REACT_COOLDOWN` and `var claim_slots: int = 2` (a `TARGET_MARKED` posted with `claims` 2 grants at most `claim_slots` sides;
1 = only the first request is granted, the second gets `CLAIM_NONE`). The two readers of the const switch to the channel's value:
`enemy_brain.gd:250` and `support_ship_brain.gd:337` (`comms.react_cooldown`).

**`EncounterDirector`** (`open_space/systems/encounters/encounter_director.gd`): add `var difficulty_override: int = -1` (test seam)
and `func difficulty() -> int` (override, else `EnemyDifficulty.current()`, read at each use — a Settings change takes effect at the
next check). t9 adds `EnemyDifficulty.DIRECTOR` and `EnemyDifficulty.COMMS` holding these values *(judgement)*:

| Number | Easy | Normal | Hard | Very Hard | Read site |
|---|---|---|---|---|---|
| budget factor on `difficulty_budget` (export stays 30) | 0.67 → 20 | 1.0 → 30 | 1.25 → 38 | 1.5 → 45 | `:273` via `effective_budget() = roundi(difficulty_budget × f)` |
| same factor on `reinforcement_allowance` (16) | → 11 | 16 | → 20 | → 24 | `:390` |
| dynamic interval factor (on the `randf_range(90, 150)` draw, after drawing) | 1.3 | 1.0 | 0.85 | 0.75 | `:573` |
| first dynamic encounter, s (`FIRST_DYNAMIC_SECONDS` 45) | 60 | 45 | 40 | 35 | `_dynamic_clock` initialised in `_ready()` |
| `SquadComms.react_cooldown` on each new encounter's channel, s | 4.5 | 3.0 | 2.4 | 2.4 | where `Encounter` creates `comms` |
| `claim_slots` | 1 | 2 | 2 | 2 | same |

At NORMAL every value is the export / const itself (no multiplication), the rng draw count is unchanged at every difficulty (the
factor scales the drawn value), and `test_encounter_dynamic.gd` / `test_encounter_reinforcement.gd` (which write `difficulty_budget
= 100`) stay unedited. Unchanged at every difficulty: `max_dynamic_encounters`, member caps, `threat_cost`, `RETRY_SECONDS`,
`RELAX_SECONDS`, cleanup, salvage timing, **and every lifecycle number** (`search_seconds`, `track_grace`, `reengage_notice_factor`,
leashes, radii) — owner choice 8. This narrows Phase 13's hand-over ("scales … the lifecycle numbers"): when enemies give up is not
an axis IDEAS §29 names, and the hub clearance sweeps and cleanup rows read them at Normal. Recorded in DECISIONS. Still **one**
budget (Phase 13's rule).

### 2.12 Assault: difficulty masks on layouts (t10)

Phase 15 hand-over H13: Assault difficulty is route / cue variants. Every non-boss level ship is route-driven and stays Normal (§2.3).

- **Data:** `@export_flags("Easy", "Normal", "Hard", "Very Hard") var difficulty_mask: int = 15` on `LayoutSpawn`
  (`assault/layout/layout_spawn.gd`), `RouteCueMarker` (`route_cue_marker.gd`) and `LayoutEvent` (`layout_event.gd`). 15 = every
  difficulty = today. Bit `1 << EnemyDifficulty.Level`.
- **Compiler** (`assault/layout/layout_compiler.gd`, pure, `@tool`): `compile(layout, issues := [], difficulty :=
  EnemyDifficulty.Level.NORMAL)`, `events(layout, difficulty := NORMAL)`, `compile_spawn(..., difficulty := NORMAL)`: a spawn, cue
  or event whose mask lacks the bit is dropped. **Seeds stay put:** `SpawnEntryResource` gains `seed_index: int = -1`; the compiler
  stamps every entry with the index it would have in the **unfiltered** compile of its wave; `WaveManager` (`wave_manager.gd:209`)
  passes `seed_index` instead of the list position to `spawn_seed()` when ≥ 0. With nothing masked, `seed_index` == the list position,
  so Normal is bit-identical; at Easy a dropped spawn does not shift the seeds of the spawns after it.
- **Director:** `Level1Director` (`assault/scenes/levels/edelia/1/level_1_director.gd:85, 120, 137`) compiles and reads events with
  the level read **once** at level load (`var difficulty_override := -1`, else `EnemyDifficulty.current()`).
- **Lint** (`assault/layout/layout_lint.gd`): `check(layout, difficulty := NORMAL)` skips masked spawns / cues / events, so L11
  `names` automatically fails a `partner` / `target` cue param naming a spawn absent at that difficulty. New rule **L14
  `difficulty_mask`** (ERROR): a mask with no bit of 0..3 set, or bits above 3. L10 `density` uses the **same** `LayoutBudget` at every
  difficulty (a Very Hard addition must fit the frozen legacy peaks × the approved multipliers). `test_layout_lint.gd`'s sweep runs
  every `*_layout.tscn` at all four difficulties, zero errors each (≈ +1.2 s).
- **Determinism:** `tests/fixtures/layout/difficulty_variant_layout.tscn` (one Easy-only cue, one Very-Hard-only spawn, one
  not-on-Easy event, plus an OWN seeded ship after the masked spawn) proves: compile at each difficulty drops exactly the masked nodes;
  the OWN ship's `rng_seed` is equal at Easy and Normal; the same difficulty twice hashes equal (`test_assault_determinism.gd`'s hash);
  Easy and Normal differ.

### 2.13 Editor preview (t11)

`LayoutTimelineModel` (`assault/layout/layout_timeline_model.gd`) gains `preview_difficulty: int = NORMAL`; `alive_at(t)` and the
copies it reports honour masks at that difficulty. The *Assault Timeline* dock (`addons/assault_layout/`, no logic) adds a
difficulty dropdown bound to it, and the layout's editor drawing dims masked spawns / cues / events (drawing only). Setting a mask
through the dock is the inspector's flags field (no new dock action). Nobody has seen the dock (Phase 15 caveat); the model rows are
the gate; `scripts/check-editor-plugin.sh` is the manual smoke.

### 2.14 Level 1 variants (t12)

Authored in `assault/scenes/levels/edelia/1/level_1_layout.tscn` with `difficulty_mask` only (no new spawns' templates invented —
reuse the family templates through `LayoutTimelineModel.place()`):

- **Easy** drops at least two coordinated attacks (e.g. one sniper of the 11.0 s pair's `rail_shot` cue, a burst cue of the 14.0 s
  diagonal five), chosen so the pattern still reads.
- **Hard** adds at least one spawn or cue (e.g. a mirrored copy of a drone line) and keeps everything Normal has.
- **Very Hard** = Hard plus at least one more addition.
- Zero lint errors at all four difficulties (L10 density inside the existing budget, L8 clear times, L11 names); the list of
  variants goes into DECISIONS Phase 16. Not play-tested.

No Very Hard decoy route action (`rail_shot(decoy)`) this phase: route ships keep Normal config and the decoy is an Open Space /
OWN behaviour; recorded as a candidate.

### 2.15 Roster completeness and fairness per difficulty (t13)

- **Completeness:** every `ShipConfig` subclass under `assault/scenes/enemies/` (directory sweep) declares a non-empty
  `DIFFICULTY_LEVERS` or `DIFFICULTY_VALUES`, or is on an `EXEMPT` list with a reason (`BonusDroneConfig`: a score target with no
  attack; the Salvage Drone: an event). Every `EnemyRocket` / `TurretMount` script with a cooldown / telegraph / lead export has a map.
  A new enemy without a map fails the gate the day it lands.
- **Category reach:** every `FACTORS` category reaches at least one field across the roster (research F1's "not linked up in code"
  failure).
- **Monotonic:** for every tagged field, Easy ≥ Normal ≥ Hard ≥ Very Hard for `decision` / `telegraph` / `cooldown` /
  `coordination` / `spread`; the reverse for `lead` / `guidance` / `accuracy`; `*_min ≤ *_max` at every level.
- **Floors per difficulty:** sniper `lock_seconds` 0.5 at all levels; every `telegraph` value ≥ min(shipped, max(0.25, its floor));
  warhead `warning_time` untagged (so its fairness row stays exact); the round-lifetime sweep is unaffected (speeds forbidden).
- **Gate time** measured with `scripts/gate-time.sh` before / after; the phase total ≤ 13 s (§8).

### 2.16 Alternatives rejected

- A `DifficultyState` autoload — `SettingsState` says a new setting is a key in it.
- Applying inside `ShipConfig.privatise()` — also reaches `AllyFighter` and `ScoreTracker`; cannot see the route follower.
- Applying in `BaseEnemy._init()` — runs before the follower is added, so route ships would need an undo.
- Spawner stamping (Phase 15 seed precedent) — every member-spawner needs plumbing; a forgotten one silently plays Normal.
- A read-time overlay (`config.tuned(&"x")`) — hundreds of read sites plus every `_ready()` copy.
- Per-field per-difficulty exports (`aim_seconds_hard`) or a central per-class table — ×4 fields, or far from the field.
- Renaming ≈ 900 fields' `@export_group`s to Phase 1's Movement / Attack / Defense / Tactics — churn with no behaviour; the
  category map is what §30's profiles mean (research S2).
- A general attack-token system (Phase 14 H1) and morale (Phase 14 F4) — 13 brains' commit points, a phase of its own (owner
  choice 4); the bosses' token gate is scaled instead.
- Per-difficulty layout files (V3) and a `min_difficulty`-only hook (V2) — four copies to keep in step / cannot express "Easy only".
- Re-applying the difficulty to live enemies — breaks determinism and every `_ready()` copy.

## 3. Build sequence

| Key | Task | Depends on |
|---|---|---|
| t1 | Difficulty value: `SettingsState` key, `EnemyDifficulty` (enum, `current()`, override, `FACTORS`), GUT pre-run guard | — |
| t2 | Settings row in the pause menu | t1 |
| t3 | The seam in `BaseEnemy` + the applier + HP identity sweep + seam rows, proven on a test-only fixture config (families come in t4-t8) | t1 |
| t4 | Small craft maps (Swarm, Razor, Fighter, Gatling), const promotions, the accuracy knob | t3 |
| t5 | Specialists A maps (Sniper incl. Very Hard decoy and relocation, Ram, Bomber) | t3 |
| t6 | Specialists B maps (Corvette, Support, Mine Layer, Hacker incl. Very Hard lock, Tender / Twin) | t3 |
| t7 | Weapon scenes: rockets and turret mounts through their launchers | t3 |
| t8 | Heavies, bosses, structures maps (incl. boss concurrency) | t3, t7 |
| t9 | Coordination channel + director budget and pacing | t1 |
| t10 | Assault: masks, compiler, seeds, lint (L14, per-difficulty sweep), director, determinism | t1 |
| t11 | Editor preview difficulty (model + dock + drawing) | t10 |
| t12 | Level 1 variants | t10 |
| t13 | Roster completeness, monotonic / floors / category-reach sweeps, gate-time audit | t4, t5, t6, t7, t8 |

t4-t8 each touch only their own config / scene scripts and their own `test_difficulty_<group>.gd`, so they can run in any order
after t3. t9 and t10 are independent of the seam.

## 4. Test plan

Every row deterministic; hand-ticked unless stated; restore `EnemyDifficulty.set_override(Level.NORMAL)` in `after_each`.

### 4.1 Value and guard (t1) — `tests/integration/test_settings_state.gd` (extend), `tests/integration/test_difficulty_suite_guard.gd`, `tests/unit/test_enemy_difficulty.gd`

- Settings (`SaveSandbox`): empty disk → `&"normal"`; set / save / reload round trip; unknown value to the setter → warning, value
  unchanged, no signal; unknown stored value → Normal; a redundant set emits nothing; `difficulty_changed` declared with one
  `StringName` argument (signal arity sweep stays green); the other two keys unaffected by a difficulty save.
- `EnemyDifficulty`: `current()` follows the override; with no override and the store answering `&"hard"`, `current()` is HARD
  (temporarily `clear_override()`, set the store, restore both in `after_each`); with no `SettingsState` node reachable → NORMAL;
  `level_of(&"bogus")` → NORMAL; `bit()`; `FACTORS` has every category of §2.4 with four entries and Normal 1.0.
- Guard: `current() == NORMAL` and `override_level() == NORMAL` at the row's run; `.gutconfig.json` parses and names an existing hook
  script (or the documented fallback is active). Boundary: with the override cleared and the store set to Hard, `current()` is HARD —
  proving the guard is what keeps the suite at Normal.

### 4.2 Settings row (t2) — `tests/integration/test_pause_menu_settings.gd` (append rows only)

Row 2 exists and is labelled; `cycle(+1)` from Normal → Hard → Very Hard → Easy → Normal and `cycle(-1)` the reverse; the label
shows "Very Hard"; a `SettingsState.set_difficulty()` made behind the panel's back is reflected; rows 0 / 1 behave as before
(existing rows unedited); `navigate()` reaches row 2 and clamps there.

### 4.3 Seam, applier and HP identity (t3) — `tests/integration/test_difficulty_seam.gd`, `tests/integration/test_difficulty_identity.gd`

Seam rows use a test-only `BaseEnemy` fixture scene with a fixture config script (`tests/fixtures/difficulty/`) declaring one field
per category, one `DIFFICULTY_VALUES` bool, a floor and a ceiling, so t3 is complete before any family has a map.

- Each category scales exactly by its factor at Easy / Hard / Very Hard; Normal writes nothing (the private copy is value-identical
  to the shipped `.tres`; the existing isolation row stays green unedited); ints round and never reach 0 from ≥ 1; accuracy 0.95 at
  Hard → 1.0 (clamped); floors hold (a telegraph 0.3 at Very Hard → 0.25, a telegraph 0.2 is never shortened); a ceiling holds.
- `difficulty_override` beats the global; a fixture with a child answering `finish_route` stays Normal under a Hard global; an
  explicit pre-`add_child()` write survives a Hard spawn; a re-parent does not re-apply; the shared `.tres` is unchanged after a Very
  Hard spawn (compare against a fresh `load()` of a value written by the applier); `difficulty_level()` reports the applied level.
- Absolute values: written at their level; skipped when the shipped value differs from the Normal entry (fixture variant `.tres`).
- Boundary: a map naming a missing field → the applier `push_error`s and the map sweep fails (the sweep row runs over a synthetic map
  and asserts it is rejected).
- Identity sweep (§2.5) over every enemy scene × four levels: HP, part HP, plates, shields, contact damage, untagged config fields
  equal to Normal. Forbidden-pattern sweep over every map found (configs, weapon scripts, fixtures excluded); boundary: a synthetic
  map tagging `max_health` and one tagging `aimed_speed` both fail.

### 4.4 Small craft (t4) — `tests/integration/test_difficulty_small_craft.gd`

- Fighter: the `AimedAttackPattern.accuracy` read from the built ship is 0.35 / 0.7 / 0.85 at Easy / Normal / Hard; against a target
  moving at 300 px/s across the line, the aim point at Hard is nearer the intercept point than at Easy (one `aim_direction` read).
- Gatling: pattern accuracy 0.4 / 0.8 / 0.95.
- Razor: brain vars carry the tiered `fake_chance` / `reverse_chance` (read from the brain, not the config); over a fixed seed set the
  number of fake dashes before the first real dash is ordered Easy < Normal < Very Hard; pulse pattern accuracy 0.15 at Hard.
- Swarm: brain lead window `lead_time_min/max` × 0.6 at Easy (brain vars).
- Promotions: at Normal every promoted config field equals the old const, and a Normal behaviour row of each family (existing file)
  stays green unedited.

### 4.5 Specialists A (t5) — `tests/integration/test_difficulty_specialists_a.gd`

- Sniper, same seed, Open Space harness: at Very Hard the brain enters `Phase.DECOY` before AIM; at Normal it never does; AIM lasts
  `1.3 × 1.3` s at Easy and `max(1.0, 1.3 × 0.8)` s at Very Hard, measured in ticks; LOCK lasts 0.5 s at all four; the second firing
  point's bearing change from the first is ≥ 60° at Very Hard.
- Sniper on a route (has a `RouteFollower`) under a Very Hard global: config Normal, no DECOY.
- Ram: wind-up 0.65 × 0.8 = 0.52 s at Very Hard (above its 0.5 floor), 0.845 s at Easy.
- Bomber: `lead_factor` at Hard ≤ 1.0 (ceiling); predicted mine line point further along the player's path at Hard than at Easy.

### 4.6 Specialists B (t6) — `tests/integration/test_difficulty_specialists_b.gd`

- Missile Corvette: the measured salvo period at Hard is in `[4.0, 5.0] × 0.8`; telegraph 0.595 s at Hard.
- Hacker: `pulse_lock_seconds` 1.0 at Very Hard, 0 below; the Disruptor `.tres` keeps 1.5 at every level; a Very Hard pulse ends
  with `lock_player_abilities()` (existing Disruptor path); Normal unchanged.
- Support Ship: `repair_period`, `repair_fraction`, `shield_capacity` equal at all levels (also covered by §4.3); `min_ward_seconds`
  scaled.
- Mine Layer / Tender: periods scaled; mine weights and counts equal at all levels.

### 4.7 Weapons (t7) — `tests/integration/test_difficulty_weapons.gd`

- A Hard corvette's launched pursuit rocket has `turn_rate` 1.6 × 1.15, `guidance_seconds` 3.0 × 1.15, `lead_max` min(1.0, 0.8 ×
  1.2); the next rocket from the same pool after `reset()` is scaled once, not compounded; a route corvette's rocket is unscaled;
  `warning_time` equal at all levels.
- A Hard defense turret's mount `cooldown_seconds` = scene × 0.8; Carrier dorsal mount cooldown = 7.0 × 0.8 exactly (scaled once);
  mount pools at Very Hard satisfy the existing pool-size rule with the tiered period.

### 4.8 Heavies and bosses (t8) — `tests/integration/test_difficulty_heavies.gd`

- Fortress `attack_gate()` admits 3 battery mounts at Hard and 1 at Easy (2 at Normal, existing rows unedited); critical 4 / 2.
- Dreadnought concurrency likewise; `ram_wind_up_seconds` ≥ 0.9 at Very Hard.
- Fortress `CoreRingPool` size at Very Hard = `EnemyRounds.pool_size_for` of the tiered `core_ring_period`.
- §25 phase rule (`phase_snapshot()` diff) holds at Very Hard for the Fortress (one reuse of `test_boss_phase_rules.gd`'s helper).
- Carrier `first_launch_delay` written by `test_carrier.gd`'s `_spawn` (1e6) survives a Hard global (explicit-write rule).

### 4.9 Coordination and director (t9) — `tests/integration/test_difficulty_director.gd`, `tests/unit/test_squad_comms.gd` (append)

- `SquadComms`: with `claim_slots` 1 a two-claimant `TARGET_MARKED` grants one side and refuses the other; `react_cooldown` 4.5
  makes `can_react()` false at 4.0 s and true at 4.5 s; defaults equal today.
- Director at a fixed seed: an encounter of threat 25 is refused with `SpawnResult.THREAT` at Easy (budget 20) and spawned at Hard
  (38); `effective_budget()` 20 / 30 / 38 / 45; reinforcement allowance 11 / 16 / 20 / 24; first dynamic clock 60 / 45 / 40 / 35;
  the dynamic interval at Hard = the Normal draw × 0.85 with the same seed (same rng draw count); a new encounter's channel carries
  `react_cooldown` / `claim_slots` of its difficulty. Normal: `test_encounter_dynamic.gd`, `test_encounter_reinforcement.gd`,
  `test_emergent_strike_group.gd` unedited and green.

### 4.10 Assault (t10) — `tests/integration/test_layout_compiler.gd`, `test_layout_lint.gd`, `test_assault_determinism.gd` (append), `tests/integration/test_difficulty_layouts.gd`

- Default masks compile identically to today (deep compare of level 1 at NORMAL against the compile without a difficulty argument).
- The fixture layout (§2.12) at each difficulty drops exactly the masked spawn / cue / event; `events()` likewise; `seed_index` of
  the OWN ship after the masked spawn is equal at Easy and Normal, and its runtime `rng_seed` too (through a real `WaveManager`).
- Lint: zero errors for every `*_layout.tscn` at each of four difficulties; L14 fails a synthetic mask 0 and a mask 16; L11 fails a
  synthetic layout whose `partner` cue names a spawn masked out at Easy (passes at Normal).
- `Level1Director` with `difficulty_override` EASY compiles the Easy sections (the director's section count / entry count read back).
- Determinism: the fixture at Easy twice → equal hashes; Easy vs Normal → different.

### 4.11 Editor preview (t11) — `tests/integration/test_layout_timeline_model.gd` (append)

`alive_at(t)` at `preview_difficulty` EASY omits an Easy-masked spawn that NORMAL reports; changing the preview is not an undo action
(it is view state) and does not mark the layout modified.

### 4.12 Level 1 variants (t12) — the lint sweep of §4.10 plus `tests/integration/test_difficulty_layouts.gd` (append)

Level 1 at Easy has fewer route copies than at Normal and Very Hard more; every difficulty lint-clean; `test_level1_layout_play.gd`
and `test_level1_patterns.gd` (Normal) unedited and green.

### 4.13 Completeness, monotonic, floors, reach (t13) — `tests/integration/test_difficulty_roster.gd`

Rows of §2.15, each with a synthetic boundary: a config class with no map and not exempt fails; a category no field uses fails; a
non-monotonic synthetic map fails; a synthetic telegraph floor breach fails.

## 5. Risks

1. **The guard hook changes GUT behaviour** (a `.gutconfig.json` is new to the project). Mitigation: the `-gpo` diff in t1, the
   documented fallback, and the guard row.
2. **Players do not notice small number changes** (F2). Very Hard relies on visible branches (decoy line, feints, reversals, the
   Hacker lock tell); Easy / Hard telegraph changes are 15-30 %. Untested by play; record it.
3. **Pool starvation at Very Hard** where a pool is scene-sized but a tagged cooldown shrinks. Mitigation: mounts sized after the
   tier (t7); config-built pools sized at `_ready()` (t8); t4 checks Fighter / Gatling pools against Very Hard periods and either
   sizes them from config or leaves the cooldown untagged.
4. **Double scaling** where a host copies a tiered config value onto a weapon that the builder also scales (Carrier dorsal mount).
   Mitigation: builder applies before host writes; an exact-value row.
5. **Route-ship exemption by duck typing** (`has_method(&"finish_route")`): a future follower renaming that method silently tiers route
   ships. Mitigation: the t3 row uses a real `RouteFollower` too.
6. **Very Hard branches drawing rng** shift later draws — expected at Very Hard; rows prove Normal draws are unchanged.
7. **Assault density at Hard** for OWN bosses exceeds the frozen Normal bounds by design; only Normal is gated.
8. **Gate time** — data sweeps × four levels; budget §8.

## 6. Out of scope (and where it goes)

- General attack tokens and morale (Phase 14 H1 / F4) — Phase 17 or 20 candidates, owner choice 4.
- Beams, energy rings, mines, laser walls, jammer fields' lock time, hazards (wells, anomalies, reactor fields, EMP zones) — Phase
  20 ("late-system integration … difficulty tiers"), the fairness inequalities must be re-evaluated per difficulty there.
- Lifecycle numbers (search, grace, leashes, radii) and director caps — owner choice 8.
- A Very Hard route-action decoy in Assault; per-difficulty `LayoutBudget`s; masking whole waves or sections.
- The Phase 4 boosting-player mine wall question — unchanged (owner choice 5).
- Adaptive / dynamic difficulty, per-axis difficulty settings (TLOU2-style), a title-screen difficulty prompt.
- Play-testing; the dock and the variants were never seen.

## 7. Requirements coverage

| Req / hand-over | Delivered by |
|---|---|
| R1 four tiers | t1 (value), t2 (row) |
| R2 no HP inflation | t3 (identity + forbidden sweep), t13 |
| R3 Easy: slower decisions, larger telegraphs, fewer coordinated attacks | t3 factors; t4-t8 maps; t9 (claim slots, react cooldown); t8 boss concurrency; t12 Easy variants |
| R4 Normal = intended | Normal identity (every task; existing suite unedited) |
| R5 Hard: prediction, coordination, cooldowns | t4 (accuracy, leads), t5-t8, t9 |
| R6 Very Hard branches: decoy, relocation, feints | t5 (decoy, relocation), t4 (feints / reversals), t6 (Hacker lock), t12 |
| R7 through profile groups, readable config, private copy intact | t3 (consts per config, private copy only), research S2 re-reading |
| R8 TargetInfo accuracy knob | t4 |
| R9 director difficulty budget | t9 |
| R10 player-facing choice | t2 |
| R11 deterministic tests: behaviour changes, HP identical | t3, t4-t9, t13 |
| R12 deterministic per tier | every row; t10 determinism |
| H3 sniper floor / decoy | t5 |
| H5 rocket exports | t7 |
| H6 hazards | out of scope (Phase 20) |
| H7 mines | out of scope (Phase 20) |
| H8 beams | out of scope (Phase 20); turret mounts in t7 |
| H9 Disruptor hook | t6 |
| H10 heavies / bosses | t7, t8 |
| H11 one budget, pacing, lifecycle | t9 (lifecycle narrowed, owner choice 8) |
| H12 tokens / morale | out of scope (owner choice 4) |
| H13 Assault route / cue variants | t10, t11, t12 |
| IDEAS §29, §30, §5.6, §27, §32, §40 | as above |

## 8. Gate time budget

GUT closed Phase 15 at 198.0 s (4034 tests); the phase line is 237 s. This phase may add at most **13 s**: t1 0.3, t2 0.3, t3 2.0
(identity sweep ≈ 30 scenes × 4 levels, instantiate-and-read), t4 1.5, t5 1.5, t6 1.0, t7 1.0, t8 1.5, t9 0.8, t10 2.0 (lint ×4),
t11 0.2, t12 0.4, t13 0.5. Each task reports before / after from `scripts/gate-time.sh` in its final message. A task over its
allotment trims rows (fewer levels per behaviour row) before asking for more.
