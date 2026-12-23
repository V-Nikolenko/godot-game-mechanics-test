# Phase 16 — behaviour-driven difficulty tiers: plan (revision 5)

Plan stage, epic `cmug256v6005tm52wh0nd6wxl`, task `cmug256vd0061m52wj2awm4l3` (2026-12-22). Built on `1-context.md` (what exists,
requirements R1-R12, hand-overs H1-H13, lever inventory) and `2-research.md` (scope check S1-S12, findings F1-F6, options). Task keys
(t1 … t13, with t10a / t10b) are the keys of `tasks.json` in this directory. Revision 2 answered the 15 findings of review round 1
(`4-review.md`; §9 maps each to what changed); revision 3 answers the 5 findings of review round 2 (#16-#20) and the owner's
CHANGES_REQUESTED that followed it (§10); revision 4 answers the 6 findings of review round 3 (#21-#26) and the owner's
CHANGES_REQUESTED that followed it (§11); revision 5 answers the 3 findings of review round 4 (#27-#29) and the owner's
CHANGES_REQUESTED that followed it (§12).

## Summary for the owner

- **For the player:** a new Settings choice (ESC → Settings): Easy, Normal, Hard, Very Hard. Normal plays exactly as today. Easy
  enemies think slower, telegraph longer, aim worse and coordinate less. Hard ones predict better, wait less and coordinate more
  tightly. Very Hard adds behaviour you can see: the sniper's fake aiming line, more fake dashes and orbit flips, snipers leaving a
  firing point sooner for more varied angles, and a Hacker pulse that briefly locks abilities.
- **Never changed:** hit points (hull, parts, plates, shields, repairs), damage, speeds, sizes, ranges and score. A test fails if any
  difficulty touches them. Mines and bombs keep their warning times at every difficulty. Changing the setting affects enemies that
  arrive next; in a mission, it applies from the next mission.
- **Harder levels really fire more:** ships whose ammunition pools were sized for Normal get bigger pools on Hard and Very Hard.
- **Open Space:** the encounter budget and the gap between surprise encounters scale; squads share fewer flank slots on Easy.
- **Assault:** level ships fly drawn routes, so difficulty there is level content: a spawn, cue or event can be marked "not on Easy",
  "Very Hard only", and so on. Level 1 gets a few variants. Bosses, turret groups and jammers there take the mission's difficulty.
- **Left out:** an "only N attackers at once" token system and morale; beams, mines and hazards (Phase 20); live re-tuning.
- **Risks:** small changes may go unnoticed (Very Hard leans on visible behaviour); nothing was play-tested; tests hold telegraphs
  above reaction floors and re-check earlier dodge rules (rocket turns, the Ram's charge and dodge window, the Dreadnought's ram lane)
  at every difficulty; a boss weapon that cannot restart while still firing never gets a period shorter than its own shot.
- **Your choices (default in brackets):** (1) damage and speed frozen? [yes] (2) shields, repair and plates count as HP? [yes]
  (3) rockets and turret guns now, beams and mines later? [yes] (4) no token system? [yes] (5) Phase 4's "boosting player gets a
  homing bomb, never a mine wall" unchanged? [yes] (6) Assault bosses, turrets and jammers take the difficulty? [yes] (7) Very Hard
  gives the ordinary Hacker a 1 s ability lock? [yes] (8) enemy search and leash timings unchanged? [yes]

## For every task

- **Names.** Always *difficulty*, never bare *tier* (`EncounterTether.idle_tier` and the sniper's firing-point tiers own that word).
  `EnemyDifficulty` (`global/enemy_ai/enemy_difficulty.gd`, `@tool`, `class_name EnemyDifficulty extends RefCounted`, static only):
  `enum Level { EASY, NORMAL, HARD, VERY_HARD }` (0..3, append-only), `NAMES` `[&"easy", &"normal", &"hard", &"very_hard"]`,
  `MASK_ALL := 15` (bit = `1 << level`), `current()`, `set_override(level)`, `clear_override()`, `override_level()` (-1 = none),
  `level_of(name)`, `bit(level)`, `FACTORS`, `merged_maps(script)`, `apply(config, shipped, level)`, `apply_to_object(obj, level)`;
  t9 adds `DIRECTOR` / `COMMS`.
- **Store.** `SettingsState` key `difficulty`, section `gameplay` (StringName, default `&"normal"`), `get_difficulty()`,
  `set_difficulty(value)`, `signal difficulty_changed(value: StringName)`. No new autoload. `current()` = the override if set, else the
  store found through `Engine.get_main_loop().root.get_node_or_null(^"SettingsState")` (never the autoload's bare name), else NORMAL.
- **Override storage.** `set_override()` writes `Engine.set_meta(&"enemy_difficulty_override", level)`; `clear_override()` removes it.
  Never a `static var` (a script reload would reset it).
- **Suite guard.** `res://.gutconfig.json` names a GUT pre-run hook that calls `set_override(Level.NORMAL)`. Every test that sets
  another level restores `set_override(Level.NORMAL)` in `after_each`. The existing suite is a Normal characterisation and stays green;
  an existing test is edited only where this plan names the edit (two: §2.2's row count; §2.9's Heavy Gunship chase-helper extraction).
- **Normal is identity.** At NORMAL the applier returns before touching anything, pools keep their scene sizes, the director uses its
  exports, the compiler emits today's sections. Bit-identical is the bar.
- **The seam.** Once per enemy, at the first `BaseEnemy._enter_tree()` after `privatise()`, onto the **private** config, from the
  **shipped** values. Level resolution, in this order: a child answering `has_method(&"finish_route")` (a `RouteFollower`; never name
  the class in `base_enemy.gd`) → NORMAL; else `BaseEnemy.difficulty_override` if ≥ 0; else `EnemyDifficulty.current()`.
  `difficulty_level()` reports it. A field written before `add_child()` (private ≠ shipped) is left alone. The `.tres` is never written.
- **Pools grow, never shrink.** When a family's scene `BulletPool` is sized from a field a difficulty shortens, the root overrides
  `BaseEnemy._on_difficulty_applied(level: int)` (called by the seam right after `apply()`, only when level ≠ NORMAL, before any
  child's `_ready()`) and sets `pool.pool_size = maxi(pool.pool_size, <the existing sizing helper on the private config>)`. It runs
  inside `_enter_tree()`, so `@onready` vars are still null: reach pools with `get_node(^"…")`, read round / rocket / bomb values off
  the `PackedScene` (`EnemyRocketScenes.pool_size_for`, `EnemyOrdnanceScenes.export_of()`, `get_state()`), and compute brain-derived
  periods from the config fields the brain would read. Each resizing family (t4-t6) puts its formula in `static func
  difficulty_pool_sizes(cfg) -> Dictionary` (pool node path → needed size) on its root script; the hook and t13's pool registry call it.
- **Tag maps** are consts in the config script (and in weapon scripts): `DIFFICULTY_LEVERS` `{ &"field": &"category" }`,
  `DIFFICULTY_VALUES` `{ &"field": [easy, normal, hard, very_hard] }` (absolute; Normal entry = shipped default),
  `DIFFICULTY_FLOORS` / `DIFFICULTY_CEILINGS` `{ &"field": number }`. GDScript forbids a subclass constant with its parent's name, so a
  subclass adds a **suffixed** const (`DIFFICULTY_LEVERS_BURST_CANNON`). `merged_maps()` walks from the base script to the leaf and
  merges every own constant named exactly a prefix or `<prefix>_<SUFFIX>`; later scripts win per field. **Never a map on `ShipConfig`.**
- **Fairness inequalities.** A field that appears in an existing config inequality (a dodge, fairness or design bound asserted by an
  earlier phase's test on shipped values) gets a `DIFFICULTY_FLOORS` / `DIFFICULTY_CEILINGS` entry that keeps the inequality at all
  four levels, or stays untagged. Before tagging a field, grep `tests/` for assertions that read it; add every inequality you keep to
  the registry `tests/helpers/difficulty_inequalities.gd` (t3 creates it empty; t13 evaluates it on built entities) under the rule
  `name` its design section fixes; a bound that binds only on Assault route ships (always Normal) is registered NORMAL-only with that reason. A floor or ceiling
  never moves a value past its shipped one (effective floor = min(floor, shipped), effective ceiling = max(ceiling, shipped)).
  **Every** kept inequality over a tagged field is registered, even one that holds unfloored at all four levels. A tuned period that
  restarts a weapon refusing `start()` mid-shot (an owner-ticked beam / ring, re-armed by a countdown that does not wait) stays ≥ that
  weapon's busy time + 1/60 s: a floor plus a registered rule.
- **Categories:** `decision`, `telegraph`, `cooldown`, `coordination` (time multipliers), `lead` (prediction, up on Hard), `accuracy`
  (0..1 knob), `spread` (aim error, down on Hard), `guidance` (rocket steering). `telegraph` is only for a field where **longer is always
  safer for the player**; anything with an upper fairness bound (mine warnings) is never tagged.
- **Forbidden fields** (sweep, `String.match()` whole-name globs; no `*` = exact name): `max_health`, `*health*`, `*_hp`, `*damage*`,
  `*speed*`, `*radius*`, `*range*`, `shield_*`, `repair_*`, `lock_seconds`, `*engage_seconds`, `route_*`, `*_life`, `*lifetime*`,
  `max_time`, `warning_time`, `threat_cost`, `score_*`, `counts_*`, `hazard_*`, `wreck_*`, `mine_*`, `gravity_bomb_*`, `pursuit_lead`,
  `pursuit_turn_rate`, `stabilise_seconds`, `max_live_*`, `aimed_gap`, `forward_gap`, `stream_interval`, `salvo_gap`.
- **Randomness.** A difficulty is an input, never a source of randomness; a Very Hard branch draws from `brain.rng` only while on; no
  extra draw at Normal. **Mid-session change**: next spawns only (live enemies keep their copy); a mission fixes its level at load.
- **Tests.** GUT in `tests/`; per-difficulty files `test_difficulty_*.gd`; hand-ticked rows at two or three levels; read
  `tests/README.md` (`SaveSandbox`, signal arity, coroutine leaks). Pick a level with `difficulty_override` or `set_override()`
  (restore NORMAL), never by writing `SettingsState`. Rows read the value the entity actually uses (pattern / brain var / built pool).
- **Conventions.** Signals declared with their arguments; per-frame prints behind `OS.is_stdout_verbose()`; never hand-type a `uid://`;
  GUT ≤ 240 s and this phase ≤ 14.2 s total (each task's allotment is in its design section); gate output < 1 MiB;
  `bash /agent/verify.sh` green; after a structural change run the `updating-project-docs` skill.
- **Decision log.** A deviation a later phase depends on goes into `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under Phase 16.
  Nothing here was play-tested; say so wherever numbers are documented.

## 1. Problem

Today every enemy plays one way. The idea document (§29) asks for four difficulties that change **how enemies behave, not how much HP
they have**: Easy — slower decisions, larger telegraphs, fewer coordinated attacks; Normal — today; Hard — better prediction, tighter
coordination, shorter cooldowns; Very Hard — extra behaviour branches (the sniper's decoy telegraph, a sniper that relocates sooner
with more varied angles, more feints). The player has no way to pick a difficulty. Earlier phases left the hooks: the `TargetInfo`
accuracy knob (Phase 1), timings on every enemy config (Phases 2-12), the sniper's decoy flag (Phase 4), the Disruptor lock (Phase 9),
boss attack concurrency (Phases 11-12), the director's single difficulty budget (Phase 13), and the Phase 15 hand-over that Assault
difficulty must be route / cue variants because Assault ships fly routes with their brains suspended.

## 2. Design

### 2.1 The difficulty value: store, getter, override, suite guard (t1)

**`SettingsState`** (`global/autoloads/settings_state.gd`) gains, following its two existing keys: `const SECTION_GAMEPLAY :=
"gameplay"`, `const KEY_DIFFICULTY := "difficulty"`, `const DIFFICULTY_VALUES: Array[StringName] = [&"easy", &"normal", &"hard",
&"very_hard"]`, `const DEFAULT_DIFFICULTY: StringName = &"normal"`, `var _difficulty`, `get_difficulty() -> StringName`,
`set_difficulty(value: StringName)` (unknown value → `push_warning`, ignored; equal value → no save, no signal),
`signal difficulty_changed(value: StringName)`, saved in `_save()` and read in `_load()` (unknown stored value → Normal with a warning).
The file's header rule ("another key in this same store") is why there is no new autoload.

**`EnemyDifficulty`** (`global/enemy_ai/enemy_difficulty.gd`, `@tool`, `class_name EnemyDifficulty extends RefCounted`, static only):

```gdscript
enum Level { EASY, NORMAL, HARD, VERY_HARD }          # append-only
const NAMES: Array[StringName] = [&"easy", &"normal", &"hard", &"very_hard"]
const MASK_ALL := 15
const OVERRIDE_META := &"enemy_difficulty_override"
static func current() -> int        # Engine meta override ≥ 0 → it; else SettingsState via the root lookup; else NORMAL
static func set_override(level: int) -> void    # Engine.set_meta(OVERRIDE_META, level)
static func clear_override() -> void            # Engine.remove_meta(OVERRIDE_META)
static func override_level() -> int             # Engine.get_meta(OVERRIDE_META, -1)
static func level_of(name: StringName) -> int   # NAMES.find(), unknown → NORMAL
static func bit(level: int) -> int              # 1 << level
```

The override lives in `Engine` metadata, not a `static var`, so nothing resets it if the script is unloaded and reloaded mid-run.
`current()` looks the store up through `Engine.get_main_loop()` → `SceneTree.root.get_node_or_null(^"SettingsState")` →
`call(&"get_difficulty")` → `level_of()`, and answers NORMAL if any step is missing (editor, off-tree tests, a bare `SceneTree`). It
never refers to the autoload's global name: layout code is `@tool` and runs in the editor, where autoloads are not instanced.

**Suite guard.** `SettingsState` loads `user://settings.cfg` at boot, so a developer who last played on Hard would run the whole
Normal-characterised suite on Hard. Add `res://.gutconfig.json` containing only `{"pre_run_script":
"res://tests/hooks/pre_run_difficulty.gd"}`; the hook (`extends GutHookScript`) calls `EnemyDifficulty.set_override(
EnemyDifficulty.Level.NORMAL)`. GUT's command line loads `res://.gutconfig.json` by default (`addons/gut/cli/gut_cli.gd:119`) and the
gate command in `/agent/verify.sh:57` passes no `-gconfig`. **Verify before relying on it:** run the gate command with `-gpo` with and
without the file and diff the effective options — only `pre_run_script` may differ. If anything else differs or the hook does not run,
fall back to: `current()` returns NORMAL while no override is set and `OS.get_cmdline_args()` contains `addons/gut/gut_cmdln.gd`; log
the fallback in DECISIONS. `test_project_load_integrity.gd` loads every `.gd` outside `addons/`, so the hook must compile cleanly
(`GutHookScript` exists, `addons/gut/hook_script.gd:1`); `test_suite_integrity.gd` sweeps only `test_*.gd`.

**`FACTORS`** also lives in this file (values in §2.4). t1 creates the file with the enum, store lookup, override, `level_of`, `bit`
and `FACTORS`; t3 adds `merged_maps`, `apply` and `apply_to_object`; t9 adds `DIRECTOR` and `COMMS`.

Tests (t1): see §4.1. Gate-time allotment 0.3 s.

### 2.2 The Settings row (t2)

`global/ui/pause_menu/settings_panel.tscn` gains `Rows/Row2` (label "Difficulty", value label) built like Row0 / Row1;
`settings_panel.gd` appends it to `_rows` / `_value_lbls` (its own comment: "another row is another entry in `_rows`/`_value_lbls`"),
adds `_cycle_difficulty(delta)` (wraps easy → normal → hard → very_hard → easy through `SettingsState.DIFFICULTY_VALUES`) and a
`_refresh()` branch showing "Easy" / "Normal" / "Hard" / "Very Hard". The panel connects **no** signal: it re-reads the store on every
`open()` / `cycle()` (`settings_panel.gd:104-111`), which is the existing pattern the "behind its back" row tests
(`test_pause_menu_settings.gd:153-162`); the new row follows it. A one-line hint under the row: "Applies to enemies that arrive next;
in a mission, from the next mission." Rows 0 and 1 keep their indices.

**The one permitted edit to an existing test:** `tests/integration/test_pause_menu_settings.gd:172`
(`assert_eq(panel._rows.size(), 2, ...)`) becomes 3; record it in the task's final message and in DECISIONS. Every other existing row
stays unedited. No title screen exists; this row is the player-facing choice (R10), reachable from the ESC menu in Open Space and in
missions.

Tests (t2): see §4.2. Gate-time allotment 0.3 s.

### 2.3 The application seam, the map merge and the applier (t3)

**Seam** — `assault/scenes/enemies/base_enemy.gd` (today `_init()` / `_enter_tree()` both call `ShipConfig.privatise(self)`,
`base_enemy.gd:79-84`; no subclass overrides either):

```gdscript
var difficulty_override: int = -1    # -1 = take the level from the game; set before add_child(); a route ship ignores it
var _difficulty_level: int = -1          # -1 until the first _enter_tree()
var _shipped_config: Resource            # the shared resource privatise() last duplicated (read-only, never written)

func _init():      _privatise_config()
func _enter_tree():
	_privatise_config()
	if _difficulty_level < 0:
		_difficulty_level = _resolve_difficulty()
		var cfg = get("config")
		if cfg is ShipConfig and _difficulty_level != EnemyDifficulty.Level.NORMAL:
			var shipped: Resource = _shipped_config if _shipped_config != null else cfg.duplicate()
			EnemyDifficulty.apply(cfg, shipped, _difficulty_level)
			_on_difficulty_applied(_difficulty_level)
func difficulty_level() -> int        # NORMAL until resolved
func _on_difficulty_applied(_level: int) -> void: pass    # virtual: pool resizes (see "Pools" below)
```

- `_privatise_config()` captures `get("config")` into `_shipped_config` **whenever it still has a `resource_path`** (it is a shared
  `.tres` about to be duplicated), then calls `ShipConfig.privatise(self)`. This covers the four scenes whose `.tscn` reassigns
  `config` after `_init()` (`hacker_disruptor.tscn`, `heavy_emplacement.tscn`, `pulsed_jammer.tscn`, `sector_jammer.tscn`): at
  `_init()` the script default is captured, then at `_enter_tree()` the scene's variant `.tres` has a path again and replaces the
  capture. If a test substitutes an unsaved config (no path) after `_init()`, `_enter_tree()` resets `_shipped_config` to null and the
  config's own current values serve as shipped (the `duplicate()` snapshot above). `ShipConfig.privatise()` itself is **not** changed
  (it also serves `AllyFighter` and `ScoreTracker`, which never take a difficulty).
- `_resolve_difficulty()`: NORMAL if any child `has_method(&"finish_route")` — every route spawn site adds the `RouteFollower` before
  `add_child()` (`wave_manager.gd:407-417`, `laser_tender.gd:149-152`, `boss_reinforcements.gd:356-359`,
  `carrier_route_actions.gd:335-340`); else `difficulty_override` if ≥ 0; else `EnemyDifficulty.current()`. The follower check comes
  **first**, so a spawner that stamps `difficulty_override` on every entity (the Assault `WaveManager`, t10a) never tunes a route ship.
  **Do not name `RouteFollower` in `base_enemy.gd`** (script cycles leak at exit — the Phase 15 rule for `laser_tender.gd` /
  `carrier.gd`). Route ships always stay Normal because their route actions read the private config while the layout lint reads the
  shipped `.tres`.
- Runs once (re-parenting does not re-apply), before any child's `_ready()` and before the root's `_ready()` (which copies config
  values onto patterns and brain vars in Razor, Swarm, Fighter, Gatling, Carrier, Jammer, Fortress, Dreadnought).
- Children an enemy spawns (hangar drones, bay escorts, turret-group members, tender drones in Open Space, asteroid splits) take the
  level the same way at their own first `_enter_tree()`. Tests that want a whole family at one level use `set_override()`;
  `difficulty_override` is for single-entity rows.

**Map merge** — `EnemyDifficulty.merged_maps(script: Script) -> Dictionary` returns `{levers, values, floors, ceilings}`. GDScript 4
rejects a subclass constant named like a parent's (`The member "X" already exists in parent class`), and `get_script_constant_map()`
returns a script's **own** constants only. So: collect the chain with `get_base_script()`, walk it **from the base script to the
leaf**, and for each script merge every own constant whose name is exactly `DIFFICULTY_LEVERS` / `DIFFICULTY_VALUES` /
`DIFFICULTY_FLOORS` / `DIFFICULTY_CEILINGS` or starts with that name plus `_` (`DIFFICULTY_LEVERS_BURST_CANNON`); a later script
overwrites a field an earlier one set. Cache the result per script (keyed by the `Script` object). **`ShipConfig` declares no map**
(a t3 row asserts its own constant map has no `DIFFICULTY_*` key): a base map there would reach every config.

**Applier** — `EnemyDifficulty.apply(config: Resource, shipped: Resource, level: int) -> void` and `apply_to_object(obj: Object,
level: int) -> void` (weapon scenes; shipped = the object's current values, so call it exactly once on freshly reset values). Both
return immediately at NORMAL. For each field of `merged_maps(config.get_script())`:

1. **Untouched rule:** skip the field if `config.get(f) != shipped.get(f)` (a spawner or test wrote it before `add_child()`; that write
   wins). A write equal to the shipped value is indistinguishable and gets scaled — harmless.
2. **Absolute values** (`values[f] = [e, n, h, vh]`): write `[level]` **only if the shipped value equals the Normal entry**. A variant
   `.tres` sharing the script (the Hacker Disruptor's `pulse_lock_seconds` 1.5 against the Normal entry 0.0) keeps its own value.
3. **Multipliers** (`levers[f] = category`): `v = shipped × FACTORS[category][level]` for `decision`, `telegraph`, `cooldown`,
   `coordination`, `lead`, `spread`, `guidance`. `accuracy`: Easy `shipped × 0.5`, Hard / Very Hard `min(1.0, shipped + 0.15)`,
   clamped 0..1.
4. **Kinds:** `float` as computed; `int` → `roundi(v)`, and ≥ 1 when shipped ≥ 1; `bool` only through `values` (a bool in `levers` is
   a sweep error).
5. **Floors and ceilings**, after scaling: global floor 0.25 s for `telegraph`, 0.1 s for `decision`; a per-field `floors[f]` (the
   larger of the two applies); the effective floor is capped by the shipped value (a difficulty never *raises* a short value, it only
   refuses to shorten below the floor). `ceilings[f]` caps from above, with the effective ceiling = max(ceiling, shipped) (a ceiling
   never lowers a value; it only refuses to raise it past the ceiling). Floors and ceilings are how a tagged field keeps an existing
   fairness inequality (see "Fairness inequalities" below).
6. A map key naming a missing field, or a non-numeric field in `levers`, is a `push_error` at runtime and a gate failure (§4.3).

`*_min` / `*_max` pairs scaled by the same factor keep their order; a floor that breaks `min ≤ max` is a sweep failure.

**Pools.** `BulletPool.acquire()` returns null after one warning when empty (`bullet_pool.gd:103-110`), so a pool sized in a `.tscn`
for a Normal period silently fires *less* when a difficulty shortens that period. Rule: a family whose scene pools are sized from a
tagged field overrides `_on_difficulty_applied(level)` and sets each such pool's `pool_size = maxi(scene size, existing helper on the
private config)`. The seam calls it inside the root's `_enter_tree()`, when the scene's child nodes exist but before their `_ready()`
(where `BulletPool` allocates from `pool_size`). Never shrinks; never runs at NORMAL. Because it runs inside `_enter_tree()`, the
root's `@onready` vars are still null: an override reaches its pools with `get_node(^"FooPool")`, reads round / rocket / bomb values
(lifetime, `max_time`) off the `PackedScene` without instancing it (`EnemyRocketScenes.pool_size_for(kind, cfg)`,
`EnemyOrdnanceScenes.export_of()`, or `PackedScene.get_state()` as `EnemyBeamScenes.export_of()` does), and computes a brain-derived
period (the Gatling's `min_window_period()`) from the config fields the brain would read, since the brain child is not ready yet. Families: Fighter, Gatling (t4), Bomber (t5),
Missile Corvette (t6). Mounts size their pools after the builder applies the difficulty (t7); code-built pools (Fortress
`CoreRingPool`) are built in `_ready()` from the private config and need nothing.

**Fairness inequalities.** Round 1's mine finding generalises: a difficulty that *strengthens* a field can break a lower bound an
earlier phase asserted, and a difficulty that lengthens one can break an upper bound — and those rows read shipped values only, so the
gate stays green. Rule: a field used in an existing config inequality gets a floor or ceiling that keeps the inequality at all four
levels, or stays untagged. t3 creates `tests/helpers/difficulty_inequalities.gd` (no `class_name`; `static func rules() ->
Array[Dictionary]`, each `{name: String, scene: String, levels: int (a difficulty mask), check: Callable, reason: String}` where
`check` is a **static** method of the helper taking the built entity (or the built weapon object) and returning `""` when the
inequality holds, else a message; never a lambda) with an empty list and `static func evaluate(rule, entity) -> String`. Tasks t4-t8
append a rule for every inequality they keep over a field they tag; t13 spawns each rule's scene at every level in its mask and fails
on any message. A bound that only binds in Assault, where every ship it concerns is route-driven and so always Normal, is listed with
`levels` = NORMAL only and that reason. Every kept inequality over a tagged field is registered, including one that holds unfloored at all
four levels with a wide margin (review round 4, #29: one rule, no judgement call about margins). **Busy-time rule (review round 4,
#27):** a period a difficulty shortens must stay ≥ the busy time (+ 1/60 s) of any weapon it restarts that refuses `start()` while
running — `EnergyRing.start()` returns early in TELEGRAPH / EXPANDING (`energy_ring.gd:98-100`), `EnemyBeam.start()` in TELEGRAPH /
ACTIVE (`enemy_beam.gd:154-156`) — when the owner's countdown re-arms whether or not the start took effect (`FortressBrain._countdown()`,
`fortress_brain.gd:686-693`): a refused start costs a whole extra period, so the harder level fires *less*. Owners that wait for the
weapon to finish (the Carrier ring, `carrier_brain.gd:521-528`; cooldowns that count from the end of an attack) are not affected.

**Fixture** (`tests/fixtures/difficulty/`): a `BaseEnemy` fixture scene with a fixture config chain of **two levels** —
`difficulty_fixture_config.gd` (extends `ShipConfig`; `DIFFICULTY_LEVERS` with one field per category, `DIFFICULTY_VALUES` with one
bool and one float, one floor, one ceiling) and `difficulty_fixture_sub_config.gd` (extends it; `DIFFICULTY_LEVERS_SUB` re-categorises
one field and adds one) — plus a `BulletPool` child sized from a cooldown field and an `_on_difficulty_applied` override, so t3 is
complete before any family has a map. **Variant-capture fixture:** a second fixture scene (`difficulty_variant_fixture.tscn`) whose
`.tscn` reassigns `config` to `difficulty_fixture_variant.tres` — same script as the base fixture config, but its `cooldown`-tagged
field is 2.0 against the base `.tres`'s 1.0 (the script default `config`). At Hard that field must read 2.0 × 0.8 = 1.6: only a
capture of the scene's variant `.tres` as shipped produces it (a wrong capture of the script default sees private 2.0 ≠ shipped 1.0 and
leaves 2.0 by rule 1). This is the row that proves the capture; the Hacker Disruptor row (t6) is a regression row only.

Tests (t3): see §4.3. Gate-time allotment 2.0 s.

### 2.4 The factor table (t1 writes it, t3 uses it)

`EnemyDifficulty.FACTORS` — the one table the owner edits. Every number is *(judgement)*: no source publishes per-difficulty values
(research F1-F6 justify the shape only). Index = `Level` (Easy, Normal, Hard, Very Hard).

| Category | Easy | Normal | Hard | Very Hard | Meaning |
|---|---|---|---|---|---|
| `decision` | 1.4 | 1.0 | 0.8 | 0.7 | notice times, re-pick / break caps, holds (floor 0.1 s) |
| `telegraph` | 1.3 | 1.0 | 0.85 | 0.8 | wind-ups, aim, salvo / pulse telegraphs; only fields where longer is always safer (floor 0.25 s, per-field floors) |
| `cooldown` | 1.3 | 1.0 | 0.8 | 0.75 | periods and gaps **between** bursts / salvos / passes |
| `coordination` | 1.5 | 1.0 | 0.8 | 0.8 | squad waits (flank / lead / sync waits, staggers) |
| `lead` | 0.6 | 1.0 | 1.2 | 1.2 | prediction times, lead fractions, tracking rates (per-field ceilings) |
| `spread` | 1.3 | 1.0 | 0.8 | 0.8 | aim error |
| `guidance` | 0.75 | 1.0 | 1.15 | 1.2 | rocket turn rate only (ceiling 1.76 rad/s keeps Phase 5's PURSUIT dodge rule; `guidance_seconds` untagged) |
| `accuracy` | × 0.5 | — | + 0.15 | + 0.15 | the `TargetInfo` accuracy knob, clamped 0..1 |

`FACTORS` is a `const Dictionary` `{ &"decision": [1.4, 1.0, 0.8, 0.7], … }`; `accuracy` is handled by rule 3's formula, not a
multiplier row. The Open Space director's and the squad channel's numbers (t9) are added to the same file as `DIRECTOR` and `COMMS`.

### 2.5 What never changes: forbidden fields and the HP identity sweep (t3)

R2 / R11: "HP identical across tiers", defined broadly (owner choices 1 and 2, defaults taken): hit points **and** everything that
decides how much damage is dealt or absorbed, how fast things move, how big they are, how far they reach, and the warning times with an
upper fairness bound.

- **Forbidden fields.** Every key of every merged `levers` / `values` map (configs and weapon scripts; test fixtures excluded) is
  matched with `String.match()` against each pattern below — a whole-name glob where `*` is any run of characters and a pattern
  without `*` is an exact name (so `lock_seconds` forbids only `lock_seconds`, never the Hacker's `pulse_lock_seconds`):
  `max_health`, `*health*`, `*_hp`, `*damage*`, `*speed*`, `*radius*`, `*range*`, `shield_*`, `repair_*`, `lock_seconds`,
  `*engage_seconds`, `route_*`, `*_life`, `*lifetime*`, `max_time`, `warning_time`, `threat_cost`, `score_*`, `counts_*`, `hazard_*`,
  `wreck_*`, `mine_*`, `gravity_bomb_*`, `pursuit_lead`, `pursuit_turn_rate`, `stabilise_seconds`, `max_live_*`, and the burst gaps
  `aimed_gap`, `forward_gap`, `stream_interval`, `salvo_gap`. `turn_rate` and `*_track_rate` are allowed (tracking, not travel).
  `*engage_seconds` also covers the Swarm's `rear_engage_seconds`, an Assault leave deadline that must not exceed `engage_seconds`
  (`swarm_drone_config.gd:80-82`).
- **Built-entity identity:** for every enemy scene under `assault/scenes/enemies/` with a `BaseEnemy` root (directory sweep, the roster
  shape of `test_config_instance_isolation.gd`), spawned with `difficulty_override` = each of the four levels: the root
  `Health.max_health` / `current_health`, every `EnemyModule` part's health, every `ArmorPlate`'s health, every `EnemyShield`'s
  capacity and regeneration, the contact `HitBox.damage`, and every config field **not** in the merged maps equal the Normal spawn's.
  The four variant scenes above are part of the sweep.

### 2.6 Small craft: Swarm, Razor, Fighter, Gatling (t4)

`notice_time` → `decision` on every family that has it. Field names are checked by the t3 sweep.

| Family | `DIFFICULTY_LEVERS` | `DIFFICULTY_VALUES` / floors / promotions |
|---|---|---|
| Fighter (`fighter_config.gd`) | telegraph `burst_telegraph`; cooldown `min_burst_period`; accuracy `aimed_accuracy`; spread `aimed_spread`, `forward_spread`; coordination `flank_wait_max`, `lead_wait_max`, `flank_stagger`, `run_in_max`; decision `cover_hold`, `reposition_max`; lead `aim_lead_min`, `aim_lead_max`, `reaction_lead` | **promote** `fighter_brain.gd` `LEAD_MIN` 0.3 / `LEAD_MAX` 0.8 → `aim_lead_min` / `aim_lead_max`, `REACTION_LEAD` 1.2 → `reaction_lead` |
| Gatling (`gatling_interceptor_config.gd`) | telegraph `spin_up_seconds`; cooldown `cooldown_seconds`, `reposition_min`, `reposition_max`; accuracy `accuracy`; spread `stream_spread`, `convergence_aim_error_deg`; coordination `sync_wait_max`, `swing_in_max`; lead `aim_lead_min/max`, `convergence_lead_min/max` | **promote** `LEAD_MIN/MAX` 0.3 / 0.8, `CONVERGENCE_LEAD_MIN/MAX` 0.4 / 0.8 |
| Razor Drone (`razor_drone_config.gd`) | telegraph `windup_seconds` (0.5); lead `dash_prediction_time`; accuracy `pulse_accuracy` | values `fake_chance` [0.15, 0.35, 0.45, 0.6], `reverse_chance` [0.2, 0.35, 0.45, 0.5]; **promote** the hard-coded `pattern.accuracy = 0.0` (`razor_drone.gd:52`) → `pulse_accuracy` 0.0 |
| Swarm Drone (`swarm_drone_config.gd`) | telegraph `windup_seconds` (0.4); lead `lead_time_min`, `lead_time_max`, `boost_lead` | **promote** `SWARM_BOOST_LEAD` 0.6 → `boost_lead`. **Not** `rear_engage_seconds` (an engagement deadline ≤ `engage_seconds`; forbidden by `*engage_seconds`) |

**Promotions keep the consts.** Existing tests read them (`FighterBrain.REACTION_LEAD` / `LEAD_MAX` in `test_fighter_reactions.gd`
and `test_emergent_strike_group.gd`, `SwarmDroneBrain.SWARM_BOOST_LEAD` in `test_swarm_drone.gd`). Each promoted const stays where it
is, as the Normal default: the config field's default is the same literal and a comment names the const; the brain reads the config
field. A member initialiser that uses the const (`var _lead: float = LEAD_MAX`, `fighter_brain.gd:236`) keeps it until the first config
read overwrites it. Before promoting, confirm the const really is a prediction lever (bigger = better prediction); if not, drop it
from the map and say so in DECISIONS.

Untagged on purpose: burst gaps (density and the round-lifetime sweep), round counts, `passes`, `commit_flash_seconds` (0.12 s, a
flash, not a dodge window), `route_*`. These four families copy config values into patterns / brain vars at `_ready()` — the seam lands
before that; rows read the **copied** value.

**Pools (Fighter, Gatling).** `min_burst_period` and `cooldown_seconds` / `reposition_min` size the scene pools today (`fighter.tscn`
pools 20 and 8; `gatling_interceptor.tscn` `StreamPool` 36; the Normal formulas are the pool rows `test_fighter.gd:259-280` —
`EnemyRounds.pool_size_for(max_burst, round_lifetime, min_burst_period)` — and `test_gatling_interceptor.gd:208` with
`brain.min_window_period()`). Override `_on_difficulty_applied(level)` in `fighter.gd` / `gatling_interceptor.gd` to set each pool to
`maxi(scene size, that formula on the private config)`. The hook runs inside `_enter_tree()`: reach the pools with `get_node()` (the
`@onready` refs are still null), read the round's lifetime off the round's `PackedScene` (the `get_state()` / `export_of()` shape; the
existing pool rows instance the round, `test_fighter.gd:258-261`, which the hook must not do), and compute the Gatling's
`min_window_period()` from the config fields that brain method reads (the brain is not ready yet). Write each formula as
`static func difficulty_pool_sizes(cfg) -> Dictionary` (pool node path → needed size) on `fighter.gd` / `gatling_interceptor.gd`; the
hook and t13's pool registry (`tests/helpers/difficulty_pool_rules.gd`) both call it.

**Inequalities over tagged fields (review round 3, #22).** Besides the pool rules, a grep of `tests/` finds two, and t4 registers both
in `tests/helpers/difficulty_inequalities.gd` (re-grep before tagging anything else):

- `fighter_cover_budget`, all four levels: `cover_min_budget >= cover_pass_reserve + cover_hold` (`test_fighter.gd:1490-1491`;
  `cover_hold` is tagged `decision`). 5.0 ≥ 3.0 + 1.2 at Normal; Easy 3.0 + 1.68 = 4.68 ≤ 5.0 holds, so no floor or ceiling is needed.
- `gatling_assault_deferral`, NORMAL only: `spin_up_seconds + sync_wait_max + stream_rounds_max × stream_interval <= 2.08`
  (`test_gatling_interceptor.gd:548-550`, the Assault deferral bound). Easy gives 0.325 + 1.125 + 1.08 = 2.53 s. Reason: Assault Gatlings
  in levels are route ships (always Normal); the only brain-driven Assault Gatlings are escorts of the unplaced Dreadnought, and a longer
  window on Easy only defers the other attackers longer, which is safe (the same reason as the Ram's `ram_assault_deferral`).

**R8 — the accuracy knob:** `TargetInfo.aim_direction(from, shot_speed, accuracy)` (`target_info.gd:115`) is unchanged; the difficulty
moves the number passed: Fighter `aimed_accuracy` 0.7 → Easy 0.35 / Hard 0.85; Gatling `accuracy` 0.8 → 0.4 / 0.95; Razor
`pulse_accuracy` 0.0 → 0.0 / 0.15.

Tests (t4): §4.4. Gate-time allotment 1.5 s.

### 2.7 Specialists A: Sniper, Ram Corvette, Bomber (t5)

| Family | `DIFFICULTY_LEVERS` | values / floors / promotions |
|---|---|---|
| Sniper (`sniper_config.gd`) | telegraph `aim_seconds` (1.3); decision `break_min` (1.0), `break_cap` (2.0), `settle_cap`; lead `aim_track_rate` (2.0) | floor `aim_seconds` 1.0; values `decoy_telegraph` [false, false, false, true], `min_bearing_change` [45, 45, 50, 60] (degrees, `sniper_config.gd:37`), `random_candidates` [3, 3, 4, 5], `seed_jitter` [15, 15, 20, 25]; **promote** `sniper_brain.gd` `SETTLE_CAP` 1.5 → `settle_cap` (the const stays as the Normal default). `lock_seconds` 0.5 never tagged (H3 floor). `relocate_cap` **not** tagged |
| Ram Corvette (`ram_corvette_config.gd`) | telegraph `wind_up_seconds` (0.65); lead `lead_min` (0.15), `windup_track_rate`; decision `line_up_cap`, `stagger_seconds` | floor `wind_up_seconds` **0.625** (keeps the post-freeze dodge window ≥ 0.25 s, below); floor `line_up_cap` **0.42** (keeps the hard-brake rule, below); **`lead_max` and `windup_track_fraction` untagged** (fairness inequalities, below) |
| Bomber (`bomber_config.gd`) | decision `replan_interval`, `approach_cap`, `reposition_min`, `reposition_max`, `min_run_period`; lead `lead_factor`, `horizon` | ceiling `lead_factor` 1.0. **Ordnance timings and guidance never tagged** |

**How the sniper "relocates sooner".** After a shot the sniper is in BREAK_CONTACT; it leaves for a new firing point (RELOCATE) once
`break_min` has passed and it is at 0.9 × range, or at `break_cap` at the latest (`sniper_brain.gd:867-874`). So `break_min` /
`break_cap` are the levers: Very Hard 0.7 / 1.4 s (Normal 1.0 / 2.0; order kept). `relocate_cap` is a travel timeout for a move already
under way, floored by `distance / relocate_speed + 1` (`sniper_brain.gd:384-386`); shortening it only abandons far points, so it stays
untagged.

**Ram fairness inequalities (review round 2, #17).** Two existing Ram rows bound fields this phase would otherwise tag:

- *Worst case fits the charge* (`test_ram_corvette.gd:718-720`): `engage_range + lead_max × 420 + overshoot <= charge_speed ×
  charge_max_time` — 420 + 0.6 × 420 + 220 = 892 ≤ 899 at Normal. `lead_max` × 1.2 = 0.72 would give 942 > 899 (the charge times out
  before its overshoot), and the shipped 0.6 already sits at the inequality's limit (≈ 0.617). So `lead_max` stays **untagged**;
  `lead_min` (0.15 → 0.18 at Hard, below `lead_max`, order kept) carries the Ram's prediction lever with `windup_track_rate`.
- *Post-freeze dodge window*: the aim tracks the player for `windup_track_fraction` (0.6) of the wind-up and then freezes
  (`ram_corvette_config.gd:47-48`, `ram_corvette_brain.gd:538`); the window the player reacts to is `wind_up_seconds × (1 −
  windup_track_fraction)` = 0.65 × 0.4 = 0.26 s at Normal. Tagging the fraction as `accuracy` while the wind-up shortens would give
  0.13 s at Very Hard. So `windup_track_fraction` stays **untagged**, and `wind_up_seconds` gets the per-field floor 0.625 = 0.25 /
  (1 − 0.6), so the window is ≥ 0.25 s (the global telegraph floor) at every level: wind-up Easy 0.845, Normal 0.65, Hard 0.625
  (0.5525 floored), Very Hard 0.625. The 0.5 s total floor (IDEAS §5.7 "0.5-0.8 s") is implied.
- *The hard brake fits the line-up* (`test_ram_corvette.gd:721-722`): `(max(charge_speed, exposed_charge_speed) − 30) / braking <=
  line_up_cap` — (700 − 30) / 1600 = 0.419 ≤ 0.5. `line_up_cap` is tagged `decision`, and × 0.8 = 0.4 would break it, so it gets the
  per-field floor 0.42: Easy 0.7, Normal 0.5, Hard 0.42 (0.4 floored), Very Hard 0.42.
- *Assault deferral bound* (`test_ram_corvette.gd:716`, `wind_up_seconds + charge_max_time` = 2.1 s, "the Assault deferral bound
  t21/t22 rely on"): Easy's 0.845 + 1.45 = 2.295 s exceeds it. Assault Rams are route ships (always Normal), and an AI-driven Ram on
  Easy only defers the other attackers *longer*, which is safe; the registry lists it with `levels` NORMAL and that reason.

All four go into `tests/helpers/difficulty_inequalities.gd` under these `name`s: `ram_worst_case`, `ram_post_freeze`,
`ram_hard_brake` (all four levels) and `ram_assault_deferral` (NORMAL only, with the reason above). The Sniper's and Bomber's tagged fields
were checked against their existing rows: `aim_seconds` (floor 1.0) and `lock_seconds` (untagged) are the H3 floor; `lead_factor` has
its ceiling 1.0. One more existing inequality reads a tagged field (review round 4, #29 — every kept inequality is registered): the
Sniper's rail pool rule (`test_sniper.gd:66`, `RailPool.pool_size >= EnemyRounds.pool_size_for(1, round life, aim_seconds +
lock_seconds)`, round life = min(`max_time`, `max_distance / rail_speed`) read off `EnemyRounds.RAIL`). It holds unfloored at all four
levels (Very Hard cycle 1.04 + 0.5 = 1.54 s against a ≈ 1.09 s round life → need 1, pool ≥ 2), so t5 registers it as
`sniper_rail_pool`, all four levels, evaluated on the built Sniper's `RailPool` and private config (the Sniper stays on t13's
`POOL_EXEMPT`: nothing resizes its pool). No other existing inequality reads a tagged field — recheck with a grep of `tests/` before
tagging.

Result, the IDEAS §29 example: a Very Hard sniper aims for 1.04 s (Normal 1.3, floor 1.0), locks for 0.5 s at every difficulty,
breaks contact and leaves for its next firing point after at most 1.4 s (Normal 2.0), demands 60° of bearing change between firing
points, samples five random candidates with 25° jitter, and first shows a decoy line (Phase 4 t14's `Phase.DECOY`, 0.6 s, CHARGING
only, `sniper_brain.gd:697`) — with the same HP.

**Bomber ordnance stays out.** The bomber writes `mine_warning`, `mine_arm_delay`, `gravity_bomb_fuse`, `gravity_bomb_arm_delay` and
the pursuit bomb's `pursuit_lead` / `pursuit_turn_rate` onto what it drops (`bomber.gd:62-69`). The Phase 7 mine warning rule is an
**upper** bound on the warning — `(trigger_radius + effect_radius) / warning_time >= 440 + own_speed` (`test_enemy_mines.gd:613-617`;
`mine.tscn` had to drop 0.5 → 0.25 s to meet it). A longer Easy warning (0.325 s ≈ 394 px/s) would catch a player who should outrun the
mine. All bomb and mine timings and guidance belong to Phase 20 with the mines; the forbidden patterns `mine_*`, `gravity_bomb_*`,
`pursuit_lead`, `pursuit_turn_rate` enforce it.

**Bomber pools.** `min_run_period` is not a timer: it is the shortest run cycle, used only to size the mine pool
(`EnemyOrdnanceScenes.pool_size_for(MINE, cfg)` = `max_mines_per_run × ceil(mine_life / min_run_period)`,
`enemy_ordnance_scenes.gd:53-56`; `bomber_config.gd:107`). The run cycle is made of the decision fields above, so `min_run_period` is
tagged `decision` with them and the pools follow: `bomber.gd` overrides `_on_difficulty_applied(level)`: `MinePool.pool_size =
maxi(10, pool_size_for(MINE, private cfg))` (Hard: 5 × ceil(8 / 3.2) = 15); `GravityBombPool` / `PursuitBombPool` =
`maxi(4, ceili(max_time / private cfg.min_run_period))` with `max_time` read from the bomb scene (gravity bomb 16.0 s → 5 at Hard, 6 at
Very Hard; pursuit bomb 10.0 s → 4). At Easy nothing shrinks. The three formulas live in `static func difficulty_pool_sizes(cfg) ->
Dictionary` on `bomber.gd` (`{"MinePool": …, "GravityBombPool": …, "PursuitBombPool": …}`, bomb `max_time` read off the bomb
`PackedScene`); the hook takes `maxi(scene size, need)` and t13's pool registry calls the same function.

Owner choice 5 (default): the Phase 4 boosting-player rule (pursuit bomb, never a mine wall, above `mine_speed_max` 440 px/s) is
unchanged at every difficulty.

Tests (t5): §4.5. Gate-time allotment 1.5 s.

### 2.8 Specialists B: Missile Corvette, Support Ship, Mine Layer, Hacker, Laser Tender, Twin-Laser Drone (t6)

| Family | `DIFFICULTY_LEVERS` | values / floors |
|---|---|---|
| Missile Corvette | telegraph `salvo_telegraph` (0.7); cooldown `salvo_period_min`, `salvo_period_max`, `boost_salvo_cooldown`; lead `salvo_lead_step` | floor `salvo_telegraph` 0.5. The rockets themselves: t7 |
| Support Ship | decision `min_ward_seconds`, `no_ward_grace`; cooldown `escort_cooldown` | **`repair_period`, `repair_fraction`, `shield_capacity` frozen** (HP-like, owner choice 2) |
| Mine Layer | cooldown `pass_period_min`, `pass_period_max`, `tail_drop_cooldown`; lead `lead_horizon`; decision `approach_max_seconds` | mine timings (`mine_arm_delay` etc.), weights, counts and live caps untouched |
| Hacker Frigate | telegraph `pulse_telegraph` (0.9); cooldown `pulse_period_min`, `pulse_period_max`, `first_pulse_delay` | floor `pulse_telegraph` 0.6; values `pulse_lock_seconds` [0.0, 0.0, 0.0, 1.0] (owner choice 7; the Disruptor `.tres` keeps 1.5 by applier rule 2) |
| Laser Tender (`laser_tender_config.gd`) | telegraph `launch_telegraph` (0.6); cooldown `rearm_seconds`; lead `lead_time_max`; decision `notice_time` | — |
| Twin-Laser Drone (`twin_laser_drone_config.gd`) | cooldown `attack_period_min`, `attack_period_max` (`:36-37`); decision `notice_time` | the beam telegraph stays in `twin_beam.tscn` (beams out of scope) |

A long Hacker movement row writes `first_pulse_delay = 1000` (CLAUDE.md) — an explicit write, so applier rule 1 keeps it.

**Missile Corvette pools.** `missile_corvette.tscn:130-151` sizes `DumbPool` / `PursuitPool` / `ClusterPool` / `WarheadPool` at 3 / 6 /
3 / 4, which equals `EnemyRocketScenes.pool_size_for(kind, cfg)` = `count × ceil(max_time / salvo_period_min)`
(`enemy_rocket_scenes.gd:36-38`) at the shipped period. At Hard the Dumb pool needs 3 × ceil(4.0 / 3.2) = 6. `missile_corvette.gd`
overrides `_on_difficulty_applied(level)`: each pool's `pool_size = maxi(scene size, pool_size_for(kind, private cfg))`, the pools
reached with `get_node(^"DumbPool")` etc. (the hook runs in `_enter_tree()`, before `@onready`), `pool_size_for` reading each rocket's
`max_time` off its `PackedScene` as it already does. The formula lives in `static func difficulty_pool_sizes(cfg) -> Dictionary` on
`missile_corvette.gd` (pool node path → `pool_size_for(kind, cfg)`); the hook and t13's pool registry call it. This task owns that edit; t7 (which edits `MissileCorvette.fire()` in the same file) depends on t6.

**Inequalities over tagged fields (review round 3, #22).** A grep of `tests/` finds one for this group, and t6 registers it:
`corvette_assault_deferral`, NORMAL only: `attack_window() = salvo_telegraph + (max(salvo_count, warhead_salvo_count) − 1) × salvo_gap
<= 1.14` (`test_missile_corvette.gd:765-771`, the Phase 5 §2.10.9 Assault deferral bound). Easy's `salvo_telegraph` 0.91 gives 1.35 s.
Reason: Assault corvettes are route ships (always Normal), and a longer window on Easy only defers the other attackers longer, which is
safe (the reason given for `ram_assault_deferral`). Re-grep `tests/` for each field before tagging it; anything else found is registered.

**Mine Layer pools need nothing:** they are sized from `max_live_mines` and the variant weights (`mine_layer_config.gd:35-38`), a live
cap that is never tagged, so a shorter pass period never starves them (the cap just binds sooner). The Hacker's `DartPool` (4) holds at
most 3 darts per pulse, each gone long before the next pulse; it is listed as pool-exempt with that reason (t13).

Tests (t6): §4.6. Gate-time allotment 1.0 s.

### 2.9 Weapon scenes: rockets and turret mounts (t7)

Owner choice 3 (default): rockets and turret guns this phase; beams, energy rings and mines stay (their fairness inequalities read
scene exports; Phase 20). Weapon scenes are pooled and `reset()` restores scene values on every acquire, so the **launcher** applies
the difficulty, after acquire / build and before use, with `EnemyDifficulty.apply_to_object(obj, level)`. The level comes from the host,
duck-typed: `host.difficulty_level()` if `host.has_method(&"difficulty_level")`, else NORMAL (test rigs such as `_Rig` in
`test_turret_mount_traverse.gd:49` / `test_turret_mount_variants.gd:43` are not enemies). Route ships answer NORMAL, so a route
corvette's or heavy's guns and rockets are unchanged.

- **`EnemyRocket`** (`assault/scenes/projectiles/enemy_rockets/enemy_rocket.gd`): `DIFFICULTY_LEVERS = { &"turn_rate": &"guidance",
  &"lead_max": &"lead" }`, `DIFFICULTY_CEILINGS = { &"turn_rate": 1.76, &"lead_max": 1.0 }`. The `turn_rate` ceiling keeps Phase 5's
  PURSUIT dodgeability rule `cruise_speed / turn_rate >= 250` (`test_enemy_rockets.gd:310`; `pursuit_rocket.tscn` cruise 440, turn
  1.6 = 275 px; 440 / 250 = 1.76): PURSUIT turns at 1.2 / 1.6 / 1.76 / 1.76 rad/s (Easy / Normal / Hard / Very Hard; × 1.15 = 1.84 would
  be 239 px). The other kinds turn at ≤ 0.7 (cluster 0.7, warhead 0.6; dumb and submunition 0) and stay far under the ceiling (cluster
  0.84 at Very Hard = 452 px). **`guidance_seconds` untagged:** the Phase 5 dodge rows were measured against the shipped steering window
  (3.0 s PURSUIT), and a longer window at Hard is a dodge the gate never measured. **`warning_time` untagged** (forbidden; the warhead
  fairness row reads it). The rule `cruise_speed / turn_rate >= 250` for PURSUIT goes into `tests/helpers/difficulty_inequalities.gd`
  as `pursuit_turn_radius` (all four levels; evaluated on a PURSUIT rocket acquired and tuned by `MissileCorvette.fire()` of a corvette
  spawned with `difficulty_override` = the level, read after `launch()`), as does the launcher-speed pair at
  `test_enemy_rockets.gd:307-308` as `rocket_launcher_speed` (all four levels; `cruise_speed >= 1.1 × corvette max_speed` and
  `launch_speed > acceleration × boost_seconds` — untagged fields, kept as a guard). Applied in `MissileCorvette.fire()` and `RocketBatteryMount._launch_one()` between
  acquire and `launch()` (the rocket re-applies its exports in `launch()`, `enemy_rocket.gd:201`, so check that the applied values
  survive it; apply after that re-read if needed). Any other launcher found by `tools/codegraph/q callers EnemyRocket.launch` gets the
  same line. Cluster submunitions inherit nothing extra.
- **`TurretMount`** (`assault/scenes/enemies/defense_turret/mounts/turret_mount.gd`): `DIFFICULTY_LEVERS = { &"cooldown_seconds":
  &"cooldown", &"lead_blend": &"accuracy" }`. The subclasses that own `charge_seconds` add a suffixed const (a same-named const does
  not compile): `BurstCannonMount.DIFFICULTY_LEVERS_BURST_CANNON`, `RocketBatteryMount.DIFFICULTY_LEVERS_ROCKET_BATTERY`,
  `TorpedoTubeMount.DIFFICULTY_LEVERS_TORPEDO_TUBE`, each `{ &"charge_seconds": &"telegraph" }` (floor 0.25 s, the global one), plus any
  other cooldown / telegraph / lead export of that subclass found in the inventory. Heavy cannon, spread cannon, rapid pulse and missile
  fan scenes use these scripts and inherit the maps.
- **Beam and ring mounts are excluded:** `BeamTurretMount`, `SweepBeamMount` (extends `BeamTurretMount`) and `PulseRingMount` extend
  `TurretMount` and would inherit its map. `TurretMountBuilder.build()` skips the apply when `mount is BeamTurretMount or mount is
  PulseRingMount`, so beam / sweep / lance / pulse-ring cadence, telegraph and geometry are all untouched this phase.
- **Where:** in `TurretMountBuilder.build()` (`turret_mount_builder.gd:14-40`), right after the slot overrides and `slot.add_child(mount)`
  and **before** `for spec in mount.pool_specs()` — so the pools are sized for the tuned period — and so before `build()` returns and any
  host writes its own config values onto a mount (the Carrier's `missile_cooldown` → dorsal mount, `carrier.gd:121-122`): a
  config-driven mount value is then scaled once (by the config), never twice.
- Gate rows read the built objects: the Carrier dorsal mount's cooldown at Hard is exactly `7.0 × 0.8`; pools at Very Hard satisfy the
  existing pool-size rules (`test_turret_mount_variants.gd`, `test_fortress_weapons.gd` shapes) with the tuned period.
- **Own rockets never hit their launcher, at Very Hard (review round 3, #24).** The Heavy Gunship's "never hits itself" row
  (`test_heavy_gunship.gd:1718-1722`, row 15, 60 s Open Space in emergency; CLAUDE.md: "its own rockets were measured never to hit
  it (no launcher guard)") was measured with PURSUIT `turn_rate` 1.6 and `lead_max` 0.8; at Very Hard the rockets turn at 1.76 and lead
  0.96. t7 adds one Very Hard run of the same row. The row's body is inline (`test_heavy_gunship.gd:1722-1776`, no reusable helper), so
  t7 makes the **second permitted edit to an existing test** (review round 4, #28): it moves the body unchanged into a helper in
  `test_heavy_gunship.gd`, `_emergency_chase() -> Dictionary` (keys `alive`, `phase`, `farthest`, `launched`, `overlaps`, `hull_lost`,
  `parts_hit`, `rocket_turn_rate`, `rocket_lead_max`, the last two read off the first launched PURSUIT rocket), and the Normal test keeps
  its name and **every** assertion, now read from the dictionary; the edit is logged in DECISIONS. A new test in the same file (the
  helpers are private to it) sets `EnemyDifficulty.set_override(VERY_HARD)` before the spawn (restored to NORMAL in `after_each`), calls
  the helper and asserts **only**: `rocket_turn_rate` 1.76 and `rocket_lead_max` 0.96 (the difficulty reached the rockets), at least one
  rocket launched (else the row proves nothing), `overlaps` 0 (same self-hit definition: an OPEN rocket HitBox overlapping the hull's root
  hurtbox shape on the same 1/60 steps), hull HP unchanged and no part damaged. It does **not** assert `phase == EMERGENCY`,
  `farthest < lose_radius` or `launched >= 4`: those are Normal-tuned outcomes (Very Hard changes `emergency_period`, `break_rearm` and
  the mount timings) and are reported with `gut.p`, never asserted. Only a self-hit or own-fire damage at Very Hard is fixed by a lower
  `turn_rate` / `lead_max` ceiling for this host's rockets (never a launcher guard); any other surprise is reported in the final message
  and DECISIONS, not "fixed" with ceilings. The Dreadnought's "own fire never hits it" row (`test_dreadnought_ram.gd:525`) is **not** repeated at Very Hard (gate
  time; the Dreadnought is not placed in any level): accepted residue, §5 risk 4a.

Tests (t7): §4.7. Gate-time allotment 1.8 s (the Very Hard self-hit run ≈ 0.8 s of it).

### 2.10 Heavies, bosses and defense turrets (t8)

| Family | `DIFFICULTY_LEVERS` | values / floors |
|---|---|---|
| Heavy Gunship | cooldown `emergency_period`, `break_rearm`; telegraph `vent_seconds` (a longer vent on Easy = a longer opening, slower ship, no new burst) | guns through the t7 mounts |
| Carrier | cooldown `pulse_cooldown`, `missile_cooldown`, `launch_period`, `first_launch_delay`; telegraph `door_open_seconds` (0.8) | floor `door_open_seconds` 0.6; launch counts and caps untouched |
| Space Fortress | cooldown `spoke_period`, `ring_period`, `core_ring_period`, `critical_spoke_period` (6.0), `critical_ring_period` (3.5) | floor `critical_ring_period` **3.2** (busy-time rule, below); values `max_concurrent_attacks` [1, 2, 3, 3], `critical_max_concurrent_attacks` [2, 3, 4, 4] (`space_fortress_config.gd:97-98`; the boss token gate `FortressBrain.attack_gate()`, `fortress_brain.gd:191-192, 275-277`) |
| Dreadnought | telegraph `ram_wind_up_seconds` (1.2); cooldown `broadside_cooldown_seconds`, `ram_cooldown`, `jets_cooldown`; lead `ram_lead_min`, `ram_lead_max`, `hunt_lead` | floor `ram_wind_up_seconds` **1.0** (keeps the ram lane rule, below); `ram_track_fraction` **untagged**; values `max_concurrent_attacks` [1, 2, 3, 3], `critical_max_concurrent_attacks` [2, 3, 4, 4] (`dreadnought_config.gd:52-54`) |
| Defense turret (`defense_turret_config.gd`) | decision `notice_time` | guns through the t7 mounts |

**Configs with no map, exempt with a reason** (t13 enforces the list): `JammingStructureConfig` (its only timings drive the jammer
`HazardField` cycle — a hazard, Phase 20 — and `stabilise_seconds` is a player lock duration), `LaserEmitterConfig` (no fields of its
own; the fence beam is a beam, Phase 20), `PowerSourceConfig` (no attack; `assault_drift_speed` only), `ShieldGeneratorConfig` (every
field is shield capacity / regeneration, HP-like, owner choice 2), `BonusDroneConfig` (a score target with no attack),
`SalvageDroneConfig` (an Open Space event, never combat).

**Inequalities (registry `tests/helpers/difficulty_inequalities.gd`).** `test_dreadnought_weapons.gd:491` asserts
`broadside_cooldown_seconds >= the HEAVY_CANNON scene's cooldown` ("only written upward"). At a non-Normal level both sides are
scaled by the same `cooldown` factor (the config by the seam, the mount by t7's builder, before `dreadnought_brain.gd:363` writes the
larger onto the mount), so it holds; t8 adds it as `dreadnought_broadside_cooldown`, evaluated on the **built** mount and config at all four levels.

**The Dreadnought ram lane (review round 3, #21).** `test_dreadnought_ram.gd:518-522` ("Fairness and the lane") asserts, for both player
scenes, `ram_wind_up_seconds × (1 − ram_track_fraction) >= (HULL_HALF.x + player hurt radius) / player cruise speed + 0.25`: the heading
freezes at `ram_wind_up_seconds × ram_track_fraction` (`dreadnought_brain.gd:963`) and CHARGE starts at `ram_wind_up_seconds` (`:968`).
The Assault fighter needs (`HULL_HALF.x` 104 + 13.5) / 360 + 0.25 = 0.5764 s, the Open Space ship 0.5238 s. Shipped 1.2 × 0.6 = 0.72 s; Hard
1.02 × 0.6 = 0.612 s; Very Hard unfloored 0.96 × 0.6 = 0.576 s **fails** the fighter. Hence the per-field floor **1.0** on
`ram_wind_up_seconds` (Easy 1.56, Normal 1.2, Hard 1.02, Very Hard 1.0 → window 0.6 s ≥ 0.5764 s); `ram_track_fraction` stays untagged.
The fighter half binds whenever an Assault level places the Dreadnought (owner choice 6: an `OWN` boss takes the mission's difficulty);
it is not placed today. t8 registers it as `dreadnought_ram_lane`, all four levels, evaluated on a Dreadnought built through
`tests/helpers/dreadnought_fixture.gd` at each level against both player scenes (read the hurt radius and cruise speed exactly as the
existing row's `_hurt_radius()` / `_cruise()` do).

**Fortress critical cadence (review round 3, #23).** The brain switches to `critical_spoke_period` / `critical_ring_period` in critical
(`fortress_brain.gd:246, 253-255`). Leaving them untagged would make Very Hard's normal spoke period (8.0 × 0.75 = 6.0) equal the critical
one, so the climax would stop speeding up. Both are tagged `cooldown`, the same factor as their normal-phase fields. Existing rows that
read them (`test_fortress_weapons.gd:776, 782`) read `SHIPPED` at Normal, and `test_fortress_weapons.gd:941` / `test_space_fortress.gd:776`
write them explicitly (applier rule 1 keeps the write).

**Fortress busy-time floor (review round 4, #27).** `FortressBrain._countdown()` (`fortress_brain.gd:686-693`) calls the fire callable and
re-arms `left + period` whether or not the weapon started, and `EnergyRing.start()` returns early while the ring is in TELEGRAPH or
EXPANDING (`energy_ring.gd:98-100`); `EnemyBeam.start()` likewise in TELEGRAPH / ACTIVE (`enemy_beam.gd:154-156`). A period shorter than
the weapon's busy time therefore swallows every other start. Busy times, read off the scenes: the ring (`fortress_pulse_ring.tscn`)
`telegraph_seconds` 1.0 + `max_radius` 640 / `ring_speed` 300 = **3.133 s**; a spoke (`fortress_spoke_beam.tscn`) `telegraph_seconds`
1.2 + `commit_seconds` 0.0 + `active_seconds` 2.5 = **3.7 s**. Unfloored, `critical_ring_period` would be 2.8 s at Hard and 2.625 s at
Very Hard, so the real critical ring gap would be 5.6 / 5.25 s against 3.5 s at Normal — the harder level slower. Hence
`DIFFICULTY_FLOORS { &"critical_ring_period": 3.2 }` (≥ 3.133 + 1/60): Easy 4.55, Normal 3.5, Hard 3.2, Very Hard 3.2 — still strictly
below the tuned `ring_period` at every level (7.8 / 6.0 / 4.8 / 4.5), so the critical phase still speeds up. The other periods already
fit: `ring_period` ≥ 4.5, `spoke_period` ≥ 6.0, `critical_spoke_period` ≥ 4.5 (all ≥ 3.7 + 1/60). The core ring is a bullet burst from
`CoreRingPool`, not a refusing weapon, so `core_ring_period` needs no floor. t8 registers two rules, all four levels, evaluated on the
built Fortress (its brain's spoke and ring nodes and its private config): `fortress_ring_fits_period` — `ring_period` and
`critical_ring_period` each ≥ the built `PulseRing`'s `telegraph_seconds + max_radius / ring_speed + 1/60`; `fortress_spoke_fits_period`
— `spoke_period` and `critical_spoke_period` each ≥ the built spoke's `telegraph_seconds + commit_seconds + active_seconds + 1/60`. The
§4.8 cadence row measures the critical ring's start ticks at Hard (the ring scene's values are untagged, so the busy time is the same at
every level).

**Heavy Gunship bounds (review round 4, #29).** Two existing assertions read fields this phase changes, and both hold unfloored at every
level; t8 registers them anyway (every kept inequality is registered), all four levels, on the built Heavy Gunship:
`heavy_gunship_emergency_boost` — `emergency_boost_seconds <= emergency_period` (`test_heavy_gunship.gd:296`; 0.9 ≤ 3.75 at Very Hard,
`emergency_period` tagged `cooldown`); `heavy_gunship_break_window` — `break_seconds <= brain.attack_window()` (`test_heavy_gunship.gd:293`;
the window is the HEAVY_CANNON mount's `charge_seconds` + gap, which t7 tunes as `telegraph`: Very Hard ≈ 0.91 ≥ 0.7, Easy longer). The
second reads the mount built for the host at that level, so it needs t7.

Before tagging any other heavy / boss field, grep `tests/` for an assertion reading it. Review rounds 3 and 4 swept every
`assert_lte/gte/lt/gt` over config fields in `tests/integration`: apart from the six rules above (`dreadnought_broadside_cooldown`,
`dreadnought_ram_lane`, `fortress_ring_fits_period`, `fortress_spoke_fits_period`, `heavy_gunship_emergency_boost`,
`heavy_gunship_break_window`), the heavy / boss fields in the table appear in no inequality (the Carrier ring re-arm guard and the
Dreadnought line-up cap read untagged fields; the Carrier waits for its ring, `carrier_brain.gd:521-528`, so its `pulse_cooldown` needs
no busy-time floor).

The §25 phase rule (`phase_snapshot()`, every phase changes ≥ 2 of 6 aspects) is about the ladder's structure; no ladder threshold,
part HP or phase field is tagged. Pools built from config periods in `_ready()` (the Fortress `CoreRingPool`, sized by
`EnemyRounds.pool_size_for`) are built after the seam and so already sized from the tuned value; a Very Hard row asserts it. Owner
choice 6 (default): in Assault the Fortress, turret groups' members and jammers (`LayoutMotion.OWN`, no follower) take the mission's
difficulty (stamped by `WaveManager`, t10a); the Fortress's Assault escorts carry a follower and stay Normal. The frozen Assault density
bounds (`test_dreadnought_density.gd`, the fortress measured row) stay Normal-only rows; Hard raises boss density by design.

Tests (t8): §4.8. Gate-time allotment 1.9 s (the measured critical ring cadence and its boundary run ≈ 0.4 s of it).

### 2.11 Coordination channel and the EncounterDirector budget (t9)

**`SquadComms`** (`global/enemy_ai/squad_comms.gd`): `REACT_COOLDOWN` stays the Normal default; add `var react_cooldown: float =
REACT_COOLDOWN` and `var claim_slots: int = 2` (a `TARGET_MARKED` posted with `claims` 2 grants at most `claim_slots` sides; 1 = only the
first request is granted, the second gets `CLAIM_NONE`). The two readers of the const switch to the channel's value
(`comms.react_cooldown`): `enemy_brain.gd:250` and `support_ship_brain.gd:337`.

**`EncounterDirector`** (`open_space/systems/encounters/encounter_director.gd`): add `var difficulty_override: int = -1` (test seam) and
`func difficulty() -> int` (override if ≥ 0, else `EnemyDifficulty.current()`, read at each use — a Settings change takes effect at the
next check). t9 adds `EnemyDifficulty.DIRECTOR` and `EnemyDifficulty.COMMS` (const dictionaries in `global/enemy_ai/enemy_difficulty.gd`,
the file t3 extends — hence t9 depends on t3) with these values *(judgement)*:

| Number | Easy | Normal | Hard | Very Hard | Read site |
|---|---|---|---|---|---|
| budget factor on `difficulty_budget` (export stays 30) | 0.67 → 20 | 1.0 → 30 | 1.25 → 38 | 1.5 → 45 | `:273` via `effective_budget() = roundi(difficulty_budget × f)` |
| same factor on `reinforcement_allowance` (16) | → 11 | 16 | → 20 | → 24 | `:390` |
| dynamic interval factor (on the `randf_range(90, 150)` draw, after drawing) | 1.3 | 1.0 | 0.85 | 0.75 | `:573` |
| first dynamic encounter, s (`FIRST_DYNAMIC_SECONDS` 45) | 60 | 45 | 40 | 35 | `_dynamic_clock`, initialised at `:93` |
| `SquadComms.react_cooldown` on each new encounter's channel, s | 4.5 | 3.0 | 2.4 | 2.4 | where `Encounter` creates `comms` (`encounter.gd:110`) |
| `claim_slots` | 1 | 2 | 2 | 2 | same |

At NORMAL every value is the export / const itself (no multiplication); the rng draw count is unchanged at every difficulty (the factor
scales the drawn value); `test_encounter_dynamic.gd` / `test_encounter_reinforcement.gd` (which write `difficulty_budget = 100`) stay
unedited. The encounter receives its difficulty from the director when created (the channel values are set there; `Encounter` does not
read the global itself). Unchanged at every difficulty: `max_dynamic_encounters`, member caps, `threat_cost`, `RETRY_SECONDS`,
`RELAX_SECONDS`, cleanup, salvage timing, **and every lifecycle number** (`search_seconds`, `track_grace`, `reengage_notice_factor`,
leashes, radii) — owner choice 8. This narrows Phase 13's hand-over ("scales … the lifecycle numbers"): when enemies give up is not an
axis IDEAS §29 names, and the hub clearance sweeps and cleanup rows read them at Normal. Still **one** budget (Phase 13's rule).

Tests (t9): §4.9. Gate-time allotment 0.8 s.

### 2.12 Assault layouts: masks, compiler, seeds, mission level (t10a)

Phase 15 hand-over H13: Assault difficulty is route / cue variants. Every non-boss level ship is route-driven and always Normal (the
seam's follower check).

- **Data:** `@export_flags("Easy", "Normal", "Hard", "Very Hard") var difficulty_mask: int = 15` on `LayoutSpawn`
  (`assault/layout/layout_spawn.gd`), `RouteCueMarker` (`route_cue_marker.gd`) and `LayoutEvent` (`layout_event.gd`). 15 = every
  difficulty = today; bit `1 << EnemyDifficulty.Level`.
- **Compiler** (`assault/layout/layout_compiler.gd`, pure, `@tool`): `compile(layout, issues := [], difficulty := NORMAL)` (`:18`),
  `events(layout, difficulty := NORMAL)` (`:30`), `compile_spawn(..., difficulty := NORMAL)` (`:218`) drop a spawn or event whose mask
  lacks the bit. **Cues are built inside `route_from_path(path, relative_to := Vector2.ZERO)`** (`:67`, cue markers read at `:86-91`),
  so it gains a third parameter `difficulty := EnemyDifficulty.Level.NORMAL` and drops a `RouteCueMarker` whose mask lacks the bit;
  `compile_spawn` passes its difficulty through. Its other callers keep the default: `layout_spawn.gd:79,134` and `layout_path.gd:78`
  (editor drawing), `layout_timeline_model.gd:130,398` (t11 passes its preview difficulty there) and `reinforcement_bay.gd:75` (boss bay
  routes: compiled at NORMAL; masks are for level layouts only, and a mask on a bay cue is not supported).
- **Seeds stay put:** `SpawnEntryResource` gains `seed_index: int = -1`; the compiler stamps every entry with the index it has in the
  **unfiltered** compile of its wave; `WaveManager` (`wave_manager.gd:209`) passes `seed_index` to `spawn_seed()` instead of the list
  position when ≥ 0. With nothing masked, `seed_index` == the list position, so Normal is bit-identical; at Easy a dropped spawn does not
  shift the seeds of the spawns after it.
- **The mission's level, for every spawn:** `WaveManager` gains `var difficulty: int = -1` (-1 = stamp nothing, today's behaviour). The
  director sets it once at level load; `WaveManager._spawn_ship()` then sets `difficulty_override = difficulty` on every spawned node
  that has that property, before `add_child()`. Route ships are unaffected (the seam checks the follower first). `TurretGroup`
  (`assault/scenes/structures/turret_group/`, not a `BaseEnemy`) gains `var difficulty_override: int = -1` and forwards it to each member
  before the member's `add_child()` (it already forwards `member_seed()` there). So a mid-mission Settings change never reaches the
  current mission's Fortress, turret-group members or jammers. Known residue: other children spawned later by an OWN enemy (Open Space
  style hangar or bay launches without routes) read the live setting; in level 1 there are none (the Fortress's Assault escorts are
  route ships).
- **Director:** `Level1Director` (`level_1_director.gd:85, 120, 137`) gains `var difficulty_override := -1`; at level load it resolves
  the level once (override, else `EnemyDifficulty.current()`), compiles and reads events with it, and sets `wave_manager.difficulty`.
- **Determinism fixture:** `tests/fixtures/layout/difficulty_variant_layout.tscn` — one Easy-only cue, one Very-Hard-only spawn, one
  not-on-Easy event, and an OWN seeded ship after the masked spawn in the same wave.

Tests (t10a): §4.10. Gate-time allotment 1.0 s.

### 2.13 Assault layouts: lint per difficulty (t10b)

- `LayoutLint.check(layout, difficulty := EnemyDifficulty.Level.NORMAL)` (`assault/layout/layout_lint.gd`) compiles and checks at that
  difficulty (through t10a's `LayoutCompiler` parameters), so masked spawns / cues / events are skipped and every rule (L8 clear times,
  L10 density, L11 names, …) is evaluated for that difficulty's content. L11 `names` thereby fails a `partner` / `target` cue param that
  names a spawn absent at that difficulty.
- New rule **L14 `difficulty_mask`** (ERROR, difficulty-independent): a `LayoutSpawn`, `RouteCueMarker` or `LayoutEvent` whose mask has no
  bit of 0..3 set, or has a bit above 3.
- L10 `density` uses the **same** `LayoutBudget` at every difficulty (a Very Hard addition must fit the frozen legacy peaks × the approved
  multipliers; `level_1_budget.tres` unchanged).
- `test_layout_lint.gd`'s sweep (every `*_layout.tscn` under `assault/`) runs at all four difficulties, zero errors each.

Tests (t10b): §4.11. Gate-time allotment 1.0 s.

### 2.14 Editor preview (t11)

`LayoutTimelineModel` (`assault/layout/layout_timeline_model.gd`) gains `preview_difficulty: int = EnemyDifficulty.Level.NORMAL`;
`alive_at(t)` and the copies it reports honour masks at that difficulty (it passes `preview_difficulty` to `LayoutCompiler` and to its
two `route_from_path()` calls at `:130, :398`). The *Assault Timeline* dock (`addons/assault_layout/`, no logic, no `class_name`) adds a
difficulty dropdown bound to it; the layout's editor drawing dims masked spawns / cues / events (drawing only). Setting a mask is the
inspector's flags field (no new dock action). Changing the preview is view state: not an undo action, does not mark the layout modified.
Nobody has seen the dock (Phase 15 caveat); the model rows are the gate; `scripts/check-editor-plugin.sh` is the manual smoke.

Tests (t11): §4.12. Gate-time allotment 0.2 s.

### 2.15 Level 1 variants (t12)

Authored in `assault/scenes/levels/edelia/1/level_1_layout.tscn` with `difficulty_mask`; any added spawn reuses the family templates
through `LayoutTimelineModel.place()` (no new templates):

- **Easy** drops at least two coordinated attacks (e.g. one sniper's cue of the 11.0 s pair, a burst cue of the 14.0 s diagonal five),
  chosen so the pattern still reads. Prefer masking **cues** (no effect on seeds); a masked Normal spawn relies on `seed_index`.
- **Hard** adds at least one spawn or cue (e.g. a mirrored copy of a drone line) and keeps everything Normal has.
- **Very Hard** = Hard plus at least one more addition.
- **Normal seeds must not move.** A spawn that exists only at Hard / Very Hard is added **only as the last child of an existing wave**,
  never before existing spawns, and never as a new wave or section (a new wave before others would shift every later wave index). A
  row pins it (§4.13).
- Zero lint errors at all four difficulties (L8, L10 inside the existing budget, L11, L14). The list of variants goes into DECISIONS
  Phase 16. Not play-tested.

No Very Hard decoy route action (`rail_shot(decoy)`) this phase: route ships keep Normal config, and the decoy is an Open Space / OWN
behaviour; recorded as a candidate.

Tests (t12): §4.13. Gate-time allotment 0.4 s.

### 2.16 Roster completeness and fairness per difficulty (t13)

- **Completeness:** every `ShipConfig` subclass under `assault/scenes/enemies/` (directory sweep) has a non-empty merged `levers` or
  `values` map, or is on `EXEMPT` with a reason: `BonusDroneConfig`, `SalvageDroneConfig`, `JammingStructureConfig`,
  `LaserEmitterConfig`, `PowerSourceConfig`, `ShieldGeneratorConfig` (reasons in the heavies' design: score target / event / hazard
  cycle, Phase 20 / no fields, beam / no attack / shield fields are HP-like). Every `EnemyRocket` / `TurretMount` script with a
  cooldown / telegraph / lead export has a map (base or suffixed), except the beam and ring mounts, which are excluded by the builder.
  A new enemy without a map fails the gate the day it lands. `ShipConfig` itself declares no `DIFFICULTY_*` constant.
- **Category reach:** every `FACTORS` category reaches at least one field across the configs **and weapon scripts** (`EnemyRocket`,
  `TurretMount` and its subclasses) — `guidance` reaches only `EnemyRocket.turn_rate` (research F1's "not linked up in code").
- **Monotonic (multiplier maps only):** for every field in a merged `levers` map, Easy ≥ Normal ≥ Hard ≥ Very Hard for `decision` /
  `telegraph` / `cooldown` / `coordination` / `spread`; the reverse for `lead` / `guidance` / `accuracy` (non-strict, so floored or
  ceiled equal values pass). `DIFFICULTY_VALUES` fields have no category and many rise with difficulty on purpose (`random_candidates`,
  `max_concurrent_attacks`, `fake_chance`), so they are not checked for direction. `*_min ≤ *_max` at every level for both kinds.
- **Floors per difficulty:** sniper `lock_seconds` 0.5 at all levels; every `telegraph` value ≥ min(shipped, max(0.25, its floor)).
- **Mine warning rule per difficulty:** the Phase 7 rule `(trigger_radius + effect_radius) / warning >= 440 + own_speed` evaluated with
  the per-drop warning each mine-dropping family writes (Bomber `mine_warning`, the Mine Layer's per-drop values if it writes any), read
  from the built entity's private config at each of the four difficulties; plus a synthetic config whose warning scales with difficulty,
  which must fail at Easy.
- **Fairness inequalities per difficulty:** every rule in `tests/helpers/difficulty_inequalities.gd` (created empty by t3, filled by
  t4-t8) is evaluated on its scene **built** at every level in its `levels` mask (the entity spawned with `difficulty_override`; a
  rocket launched by a corvette spawned at that level; a mount built for a host at that level) and must return `""`. At least these
  sixteen rules are present (t13 asserts each `name` exists and its `levels` mask; the owning task writes the rule):

  | `name` | Inequality | Levels | Owner |
  |---|---|---|---|
  | `fighter_cover_budget` | `cover_min_budget >= cover_pass_reserve + cover_hold` | all four | t4 |
  | `gatling_assault_deferral` | `spin_up_seconds + sync_wait_max + stream_rounds_max × stream_interval <= 2.08` | NORMAL (Assault Gatlings are route ships; Easy only defers longer) | t4 |
  | `ram_worst_case` | `engage_range + lead_max × 420 + overshoot <= charge_speed × charge_max_time` | all four | t5 |
  | `ram_post_freeze` | `wind_up_seconds × (1 − windup_track_fraction) >= 0.25` | all four | t5 |
  | `ram_hard_brake` | `(max(charge_speed, exposed_charge_speed) − 30) / braking <= line_up_cap` | all four | t5 |
  | `ram_assault_deferral` | `wind_up_seconds + charge_max_time <= 2.1` | NORMAL (Assault Rams are route ships) | t5 |
  | `corvette_assault_deferral` | brain `attack_window() <= 1.14` | NORMAL (Assault corvettes are route ships) | t6 |
  | `pursuit_turn_radius` | PURSUIT `cruise_speed / turn_rate >= 250` on a corvette-launched rocket | all four | t7 |
  | `rocket_launcher_speed` | `cruise_speed >= 1.1 × corvette max_speed` and `launch_speed > acceleration × boost_seconds` | all four | t7 |
  | `dreadnought_broadside_cooldown` | `broadside_cooldown_seconds >=` its built HEAVY_CANNON mount's cooldown | all four | t8 |
  | `dreadnought_ram_lane` | `ram_wind_up_seconds × (1 − ram_track_fraction) >= (104 + hurt radius) / cruise + 0.25`, both player scenes | all four | t8 |
  | `sniper_rail_pool` | `RailPool.pool_size >= EnemyRounds.pool_size_for(1, rail round life, aim_seconds + lock_seconds)` | all four | t5 |
  | `fortress_ring_fits_period` | `ring_period` and `critical_ring_period` each `>=` built ring `telegraph_seconds + max_radius / ring_speed + 1/60` | all four | t8 |
  | `fortress_spoke_fits_period` | `spoke_period` and `critical_spoke_period` each `>=` built spoke `telegraph_seconds + commit_seconds + active_seconds + 1/60` | all four | t8 |
  | `heavy_gunship_emergency_boost` | `emergency_boost_seconds <= emergency_period` | all four | t8 |
  | `heavy_gunship_break_window` | `break_seconds <=` brain `attack_window()` (built HEAVY_CANNON mount) | all four | t8 |
 Boundary: a synthetic rule over the fixture config whose
  tagged field breaks its bound at Hard only must report a message at Hard and none at Normal; a second synthetic rule over the PURSUIT
  rocket with the ceiling removed (`turn_rate` × 1.15 computed by the test) fails; a third over the Fortress with the
  `critical_ring_period` floor removed (2.625 s computed by the test at Very Hard) fails `fortress_ring_fits_period`.
- **Pools per difficulty:** every enemy scene spawned at Very Hard has no `BulletPool` smaller than at Normal; a registry
  (`tests/helpers/difficulty_pool_rules.gd`, `{scene, pool node, sizing callable}`) holds the formula of each resized family — the
  sizing callable is the family root's `static func difficulty_pool_sizes(cfg) -> Dictionary` (pool node path → needed size), written by
  t4 (`fighter.gd`: its two pools via `EnemyRounds.pool_size_for(max_burst, round lifetime, min_burst_period)`; `gatling_interceptor.gd`:
  `StreamPool` via `min_window_period()` computed from config fields), t5 (`bomber.gd`: `MinePool` = `pool_size_for(MINE, cfg)`,
  `GravityBombPool` / `PursuitBombPool` = `maxi(4, ceili(bomb max_time / min_run_period))`) and t6 (`missile_corvette.gd`: each rocket
  pool = `EnemyRocketScenes.pool_size_for(kind, cfg)`) — and each built pool at Very Hard is ≥ that need; every enemy scene with a scene-authored `BulletPool` whose config has a
  `cooldown` / `decision`-tagged field is in the registry or on `POOL_EXEMPT` with a reason (Sniper: one rail shot per cycle far longer
  than the round's life; Hacker / Disruptor `DartPool`: ≤ 3 darts per pulse; Razor: one post-miss pulse per dash; Mine Layer: sized by the
  live cap).
- **Gate time** measured with `scripts/gate-time.sh` before / after; the phase total ≤ 14.2 s. t13 runs last (it depends on every other
  task), so this is the phase's audit: compare against the Phase 15 close (198.0 s).

Tests (t13): §4.14. Gate-time allotment 0.5 s.

### 2.17 Alternatives rejected

- A `DifficultyState` autoload — `SettingsState` says a new setting is a key in it.
- Applying inside `ShipConfig.privatise()` — also reaches `AllyFighter` and `ScoreTracker`; cannot see the route follower.
- Applying in `BaseEnemy._init()` — runs before the follower is added, so route ships would need an undo.
- Spawner stamping as the main mechanism (Phase 15 seed precedent) — every member-spawner needs plumbing and a forgotten one silently
  plays Normal. Kept only for the Assault mission level (`WaveManager` + `TurretGroup`), on top of the seam's global fallback.
- A read-time overlay (`config.tuned(&"x")`) — hundreds of read sites plus every `_ready()` copy.
- Same-named map consts down the chain — does not compile in GDScript 4; suffixed consts or an overridable method. Suffixed consts chosen:
  they are data, visible at a glance, and readable off-tree by sweeps; a virtual method needs an instance.
- Per-field per-difficulty exports (`aim_seconds_hard`) or a central per-class table — ×4 fields, or far from the field.
- Renaming ≈ 900 fields' `@export_group`s to Phase 1's Movement / Attack / Defense / Tactics — churn with no behaviour; the category map
  is what §30's profiles mean (research S2).
- Leaving pool-sizing periods untagged to avoid resizing — Hard would then not shorten the Fighter's / Corvette's real cooldowns at all.
- A general attack-token system (Phase 14 H1) and morale (Phase 14 F4) — 13 brains' commit points, a phase of its own (owner choice
  4); the bosses' token gate is scaled instead.
- Per-difficulty layout files and a `min_difficulty`-only hook — four copies to keep in step / cannot express "Easy only".
- Re-applying the difficulty to live enemies — breaks determinism and every `_ready()` copy.

## 3. Build sequence

| Key | Task | Complexity | Depends on |
|---|---|---|---|
| t1 | Difficulty value: `SettingsState` key, `EnemyDifficulty` (enum, `current()`, Engine-meta override, `FACTORS`), GUT pre-run guard | medium | — |
| t2 | Settings row in the pause menu | small | t1 |
| t3 | Seam in `BaseEnemy`, suffix map merge, applier, pool hook, identity and forbidden sweeps, two-level fixture | **large** | t1 |
| t4 | Small craft maps, const promotions, accuracy knob, Fighter / Gatling pools | medium | t3 |
| t5 | Specialists A: Sniper (decoy, break caps, varied angles), Ram, Bomber (no ordnance timings; pools) | medium | t3 |
| t6 | Specialists B: Corvette (+ pools), Support, Mine Layer, Hacker (Very Hard lock), Tender, Twin-Laser | medium | t3 |
| t7 | Weapon scenes: rockets and turret mounts through their launchers; beam / ring mounts excluded | medium | t3, t6 |
| t8 | Heavies, bosses, defense turrets (boss concurrency); exempt configs listed | medium | t3, t7 |
| t9 | Coordination channel + director budget and pacing | medium | t3 |
| t10a | Assault: masks, compiler incl. `route_from_path`, `seed_index`, `WaveManager` stamp + `TurretGroup` forward, director, fixture, determinism | medium | t1, t3 |
| t10b | Assault lint per difficulty, L14, four-difficulty sweep | medium | t10a |
| t11 | Editor preview difficulty (model + dock + drawing) | small | t10b |
| t12 | Level 1 variants | medium | t10b |
| t13 | Roster completeness, monotonic / floors / mine-warning / fairness-inequality / pool sweeps, phase gate-time audit | medium | t2, t4, t5, t6, t7, t8, t9, t11, t12 |

t4-t6 each touch only their own family scripts and their own `test_difficulty_<group>.gd`, so they run in any order after t3. t7 waits
for t6 because both edit `missile_corvette.gd`. t9 waits for t3 because both edit `enemy_difficulty.gd`. t10a waits for t3 as well as t1:
`WaveManager` stamps `BaseEnemy.difficulty_override` and `TurretGroup` forwards it, both added by t3, and its mission-level rows read
t3's `difficulty_level()` and follower check (t10b, t11 and t12 inherit the dependency). t13 waits for every other task, so its
roster, registry and gate-time audits cover the whole phase.

## 4. Test plan

Every row deterministic; hand-ticked unless stated; restore `EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)` in
`after_each`. Rows read the value the entity actually uses.

### 4.1 Value and guard (t1) — `tests/unit/test_settings_state.gd` (extend), `tests/integration/test_difficulty_suite_guard.gd`, `tests/unit/test_enemy_difficulty.gd`

- Settings (`SaveSandbox`): empty disk → `&"normal"`; set / save / reload round trip; unknown value to the setter → warning, unchanged,
  no signal; unknown stored value → Normal; a redundant set emits nothing; `difficulty_changed` declared with one `StringName` argument
  (signal arity sweep stays green); the other two keys unaffected by a difficulty save.
- `EnemyDifficulty`: `current()` follows the override; `override_level()` reads the `Engine` meta (`Engine.get_meta(OVERRIDE_META)` equals
  it after `set_override`); with the override cleared and the store answering `&"hard"`, `current()` is HARD (restore both in
  `after_each`); with no `SettingsState` reachable → NORMAL; `level_of(&"bogus")` → NORMAL; `bit()`; `FACTORS` has every category with
  four entries and Normal 1.0.
- Guard: `current() == NORMAL` and `override_level() == NORMAL` at the row's run; `.gutconfig.json` parses and names an existing hook
  script (or the documented fallback is active). Boundary: with the override cleared and the store set to Hard, `current()` is HARD —
  proving the guard is what keeps the suite at Normal.

### 4.2 Settings row (t2) — `tests/integration/test_pause_menu_settings.gd`

Append rows: Row 2 exists and is labelled "Difficulty"; `cycle(+1)` from Normal → Hard → Very Hard → Easy → Normal and `cycle(-1)` the
reverse; the label shows "Very Hard"; a `SettingsState.set_difficulty()` made behind the panel's back shows after the next `open()`;
`navigate()` reaches row 2 and clamps there. The one edit: the row count assertion at `:172` becomes 3. Rows 0 / 1 unchanged.

### 4.3 Seam, merge, applier, pools and identity (t3) — `tests/integration/test_difficulty_seam.gd`, `tests/integration/test_difficulty_identity.gd`

On the two-level fixture (`tests/fixtures/difficulty/`):

- Each category scales exactly by its factor at Easy / Hard / Very Hard; Normal writes nothing (the private copy is value-identical to
  the shipped `.tres`; `test_config_instance_isolation.gd` stays green unedited); ints round and never reach 0 from ≥ 1; accuracy 0.95 at
  Hard → 1.0; floors hold (a telegraph 0.3 at Very Hard → 0.25; a telegraph 0.2 is never shortened); a ceiling holds.
- Merge: the subclass's `DIFFICULTY_LEVERS_SUB` re-categorisation wins over the base map for that field; the field it adds is tuned; a
  base-only field is still tuned; `merged_maps(ShipConfig)` is empty and `ShipConfig`'s own constant map has no `DIFFICULTY_*` key.
- Resolution: `difficulty_override` beats the global; a fixture with a child answering `finish_route` stays Normal under a Hard global
  **and** with `difficulty_override` HARD; the same with a real `RouteFollower` child; an explicit pre-`add_child()` write survives a Hard
  spawn; a re-parent does not re-apply; the shared `.tres` is unchanged after a Very Hard spawn (fresh `load()`); `difficulty_level()`
  reports the applied level.
- Absolute values: written at their level; skipped when the shipped value differs from the Normal entry (fixture variant `.tres`).
- **Variant capture:** `difficulty_variant_fixture.tscn` (its `.tscn` reassigns `config` to `difficulty_fixture_variant.tres`, whose
  `cooldown`-tagged field is 2.0 against the base `.tres`'s 1.0) spawned at Hard reads 1.6 (= 2.0 × 0.8) — only a capture of the
  scene's variant as shipped gives that (a capture of the script default leaves 2.0); at Normal 2.0. Control: the base fixture at Hard
  reads 0.8.
- Inequality registry: `tests/helpers/difficulty_inequalities.gd` compiles, `rules()` returns an empty array, `evaluate()` returns
  `""` for a synthetic holding rule and a message for a synthetic broken one.
- Pool hook: the fixture's pool at Very Hard has the formula's size, at Easy and Normal the scene size; `_on_difficulty_applied` is not
  called at NORMAL.
- Boundary: a map naming a missing field → `push_error` and the map sweep fails (run over a synthetic map, asserted rejected).
- Identity sweep over every enemy scene × four levels: HP, part HP, plates, shields, contact damage and untagged config fields equal to
  Normal. Forbidden-field sweep over every merged map found; boundaries: synthetic maps tagging `max_health`, `aimed_speed`,
  `rear_engage_seconds` and `mine_warning` each fail; one tagging `pulse_lock_seconds` passes (exact-name rule).

### 4.4 Small craft (t4) — `tests/integration/test_difficulty_small_craft.gd`

- Fighter: the `AimedAttackPattern.accuracy` read from the built ship is 0.35 / 0.7 / 0.85 at Easy / Normal / Hard; against a target
  moving at 300 px/s across the line, the aim point at Hard is nearer the intercept point than at Easy (one `aim_direction` read).
- Gatling: pattern accuracy 0.4 / 0.8 / 0.95.
- Razor: brain vars carry the tuned `fake_chance` / `reverse_chance`; over a fixed seed set the number of fake dashes before the first
  real dash is ordered Easy < Normal < Very Hard; pulse pattern accuracy 0.15 at Hard.
- Swarm: brain lead window `lead_time_min/max` × 0.6 at Easy (brain vars); `rear_engage_seconds` equal at all levels.
- Promotions: every promoted config field's default equals its const, the consts still exist, and the families' existing behaviour rows
  stay green unedited.
- Pools at Very Hard: each Fighter pool and the Gatling `StreamPool` ≥ the existing formula with the tuned period; control: the
  scene size is short of that need (the resize matters); at Easy and Normal the scene sizes. The static formula functions the hook uses
  equal the existing pool rows' values at Normal (`test_fighter.gd:259-280`, `test_gatling_interceptor.gd:208`), computed without
  instancing the round; they are `Fighter.difficulty_pool_sizes(cfg)` / `GatlingInterceptor.difficulty_pool_sizes(cfg)`.
- Registry: `fighter_cover_budget` (all four) and `gatling_assault_deferral` (NORMAL only, with its reason) are in
  `tests/helpers/difficulty_inequalities.gd` and each returns `""` on the built ship at every level of its mask; the Gatling rule run
  by hand at Easy returns a message (proves it is a real bound, and why it is NORMAL-only).

### 4.5 Specialists A (t5) — `tests/integration/test_difficulty_specialists_a.gd`

- Sniper, same seed, Open Space harness: at Very Hard the brain enters `Phase.DECOY` before AIM, at Normal never; AIM lasts `1.3 × 1.3`
  s at Easy and `max(1.0, 1.3 × 0.8)` s at Very Hard, measured in ticks; LOCK lasts 0.5 s at all four.
- **Relocates sooner:** same seed, a target that stays inside 0.9 × range: the time from the shot to entering RELOCATE is ≈ `break_cap`
  — 1.4 s at Very Hard against 2.0 s at Normal (Very Hard < Normal).
- **More varied angles:** the second firing point's bearing change from the first is ≥ 60° at Very Hard; `random_candidates` 5.
- Sniper on a route (`RouteFollower` child) under a Very Hard global: config Normal, no DECOY.
- Ram: wind-up 0.625 s at Hard and Very Hard (the 0.625 floor; 0.5525 / 0.52 unfloored), 0.845 s at Easy, 0.65 at Normal, read from
  the built ship's private config and measured in ticks from WIND_UP entry to CHARGE; the post-freeze window `wind_up × (1 −
  windup_track_fraction)` ≥ 0.25 s at all four; `lead_max` 0.6 and `windup_track_fraction` 0.6 at all four; `line_up_cap` 0.42 at Hard
  and Very Hard, 0.7 at Easy; `lead_min` 0.18 at Hard. The worst-case, post-freeze and hard-brake rules are in the inequality registry
  (evaluated by t13 at all four).
- Ram registry rules `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake` (all four) and `ram_assault_deferral` (NORMAL) exist under
  those names and return `""` on the built Ram at every level of their masks.
- Sniper registry rule `sniper_rail_pool` (all four) exists and returns `""` on the built Sniper at every level; boundary: the same check
  against a synthetic pool of size 0 returns a message.
- Bomber: `lead_factor` at Hard ≤ 1.0 (ceiling); `Bomber.difficulty_pool_sizes(cfg)` at Normal equals today's scene-row values; the predicted mine-line point lies further along the player's path at Hard than at
  Easy; `mine_warning`, `mine_arm_delay`, `gravity_bomb_fuse`, `gravity_bomb_arm_delay`, `pursuit_lead`, `pursuit_turn_rate` equal at all
  four levels; at Very Hard `MinePool.pool_size` ≥ `pool_size_for(MINE, private cfg)` (control: 10 is short) and the gravity bomb pool
  ≥ ceil(16.0 / tuned `min_run_period`); at Easy the scene sizes.

### 4.6 Specialists B (t6) — `tests/integration/test_difficulty_specialists_b.gd`

- Missile Corvette: the pool hook reaches its pools with `get_node()` (a row spawns the corvette at Very Hard and asserts no error was
  logged and the pools were resized before `_ready()`); the measured salvo period at Hard lies in `[4.0, 5.0] × 0.8`; telegraph 0.595 s at Hard; at Very Hard every pool ≥
  `EnemyRocketScenes.pool_size_for(kind, private cfg)` (control: the scene's `DumbPool` 3 is short); over a Very Hard run long enough for
  three salvos, no `acquire()` returns null (every salvo launches its full count); the pools are sized by
  `MissileCorvette.difficulty_pool_sizes(cfg)`.
- `corvette_assault_deferral` (NORMAL only) is registered and holds on the built corvette at Normal; run by hand at Easy it returns a
  message (1.35 > 1.14).
- Hacker: `pulse_lock_seconds` 1.0 at Very Hard, 0 below; the Disruptor keeps 1.5 at every level (a regression row; the capture
  itself is proven by t3's variant fixture); a Very Hard pulse ends with
  `lock_player_abilities()` (existing Disruptor path); Normal unchanged.
- Support Ship: `repair_period`, `repair_fraction`, `shield_capacity` equal at all levels; `min_ward_seconds` scaled.
- Mine Layer: pass periods scaled; mine weights, counts, live caps and every pool size equal at all levels.
- Laser Tender: `launch_telegraph` 0.6 × 0.85 at Hard; Twin-Laser Drone: `attack_period_min/max` × 0.8 at Hard.

### 4.7 Weapons (t7) — `tests/integration/test_difficulty_weapons.gd`

- A corvette's launched PURSUIT rocket, read after `launch()`: `turn_rate` 1.2 / 1.6 / 1.76 / 1.76 at Easy / Normal / Hard / Very Hard
  (the 1.76 ceiling; turn radius 440 / 1.76 = 250 px ≥ 250), `lead_max` = min(1.0, 0.8 × 1.2) = 0.96 at Hard; `guidance_seconds` 3.0
  and `warning_time` equal at all levels; a cluster rocket's `turn_rate` 0.7 × 1.15 = 0.805 at Hard (unaffected by the ceiling); the
  next rocket from the same pool after `reset()` is scaled once, not compounded; a route corvette's rocket is unscaled. The PURSUIT
  turn-radius rule is in the inequality registry.
- A Hard defense turret's burst-cannon mount: `cooldown_seconds` = scene × 0.8 and `charge_seconds` = scene × 0.85 (the suffixed
  subclass map works); Carrier dorsal mount cooldown = 7.0 × 0.8 exactly (scaled once); mount pools at Very Hard satisfy the existing
  pool-size rule with the tuned period.
- A sweep-beam mount and a pulse-ring mount built for a Hard host keep their scene `cooldown_seconds` / `lead_blend`.
- `TurretMountBuilder.build()` with a non-enemy host (a `_Rig`-style `Node2D`) builds at Normal without error.
- `pursuit_turn_radius` and `rocket_launcher_speed` are registered (all four levels) and hold on a corvette-launched rocket at each level.
- **Very Hard self-hit** (in `test_heavy_gunship.gd`, not this file: the chase helpers are private to it): row 15's body is moved
  unchanged into `_emergency_chase() -> Dictionary` (the one permitted edit there; the Normal test keeps its name and every assertion).
  A new test runs it under `set_override(VERY_HARD)` and asserts only: the rockets read `turn_rate` 1.76 and `lead_max` 0.96, at least
  one rocket launched, zero overlaps (same self-hit definition), hull HP unchanged, no part damaged. EMERGENCY reached, `farthest` and
  the launch count are printed with `gut.p`, not asserted.

### 4.8 Heavies and bosses (t8) — `tests/integration/test_difficulty_heavies.gd`

- Fortress `attack_gate()` admits 3 battery mounts at Hard and 1 at Easy (2 at Normal, existing rows unedited); critical 4 / 2.
- Dreadnought concurrency likewise; the built Dreadnought's `ram_wind_up_seconds` is 1.56 / 1.2 / 1.02 / 1.0 at Easy / Normal / Hard /
  Very Hard (the 1.0 floor), and the frozen-lane window `ram_wind_up_seconds × (1 − ram_track_fraction)` is ≥ 0.5764 s (the Assault
  fighter's need, computed as `test_dreadnought_ram.gd:518-522` does) at all four; `ram_track_fraction` 0.4 at all four.
- Fortress `critical_spoke_period` = 6.0 × 0.75 = 4.5 at Very Hard; `critical_ring_period` = 4.55 / 3.5 / 3.2 / 3.2 at Easy / Normal /
  Hard / Very Hard (the 3.2 floor); both strictly below the tuned `spoke_period` / `ring_period` at every level (the critical phase
  still speeds up).
- **Fortress critical ring cadence, measured** (review round 4, #27): a Fortress spawned at Hard, put in its critical phase as the
  existing critical rows of `test_fortress_weapons.gd` do (reuse their setup; hand-ticked brain, target present, hull in view), its
  ring's phase sampled each 1/60 tick for ≥ 3 critical periods: every gap between consecutive TELEGRAPH entries is ≤ 3.5 s + 1 tick
  (expected 3.2 s ± 1 tick) and every countdown fire produced a TELEGRAPH entry (no refused start). Boundary in the same test: the
  same run with the private config's `critical_ring_period` written to 2.8 after the spawn (the unfloored Hard value) shows a gap ≥
  5.5 s, which proves the row can fail.
- Registry: `dreadnought_broadside_cooldown`, `dreadnought_ram_lane`, `fortress_ring_fits_period`, `fortress_spoke_fits_period`,
  `heavy_gunship_emergency_boost` and `heavy_gunship_break_window` exist (all four) and hold on the built Dreadnought / Fortress / Heavy
  Gunship at every level.
- Fortress `CoreRingPool` size at Very Hard = `EnemyRounds.pool_size_for` with the tuned `core_ring_period`.
- §25 phase rule (`phase_snapshot()` diff) holds at Very Hard for the Fortress (reuse `test_boss_phase_rules.gd`'s helper).
- Carrier `first_launch_delay` written by `test_carrier.gd`'s `_spawn` (1e6) survives a Hard global (explicit-write rule).
- Defense turret `notice_time` × 0.8 at Hard.
- Dreadnought broadside cooldown ≥ its built HEAVY_CANNON mount's cooldown at Easy and Very Hard (also the registry rule
  `dreadnought_broadside_cooldown`).

### 4.9 Coordination and director (t9) — `tests/integration/test_difficulty_director.gd`, `tests/unit/test_squad_comms.gd` (append)

- `SquadComms`: with `claim_slots` 1 a two-claimant `TARGET_MARKED` grants one side and refuses the other; `react_cooldown` 4.5 makes
  `can_react()` false at 4.0 s and true at 4.5 s; defaults equal today.
- Director at a fixed seed: an encounter of threat 25 is refused with `SpawnResult.THREAT` at Easy (budget 20) and spawned at Hard (38);
  `effective_budget()` 20 / 30 / 38 / 45; reinforcement allowance 11 / 16 / 20 / 24; first dynamic clock 60 / 45 / 40 / 35; the dynamic
  interval at Hard = the Normal draw × 0.85 with the same seed (same rng draw count); a new encounter's channel carries `react_cooldown` /
  `claim_slots` of its difficulty. Normal: `test_encounter_dynamic.gd`, `test_encounter_reinforcement.gd`, `test_emergent_strike_group.gd`
  unedited and green.

### 4.10 Assault compile, seeds and mission level (t10a) — `tests/integration/test_layout_compiler.gd`, `test_assault_determinism.gd` (append), `tests/integration/test_difficulty_layouts.gd`

- Default masks compile identically to today (deep compare of level 1 at NORMAL against the compile without a difficulty argument).
- The fixture layout at each difficulty drops exactly the masked spawn / cue / event; `events()` likewise; `route_from_path()` drops the
  Easy-only cue at Normal and keeps it at Easy; called without the argument it behaves as NORMAL.
- `seed_index` of the OWN ship after the masked spawn is equal at Easy and Normal, and its runtime `rng_seed` too (through a real
  `WaveManager`).
- Mission level: director `difficulty_override` EASY with the global HARD → the OWN fixture ship reports `difficulty_level() == EASY`; a
  route ship in the same wave reports NORMAL; a `TurretGroup` spawned by that `WaveManager` gives its members EASY; with
  `WaveManager.difficulty` -1 nothing is stamped (today's behaviour).
- `Level1Director` with `difficulty_override` EASY compiles the Easy sections (section / entry counts read back).
- Determinism: the fixture at Easy twice → equal hashes; Easy vs Normal → different.

### 4.11 Lint per difficulty (t10b) — `tests/integration/test_layout_lint.gd` (append)

- Zero errors for every `*_layout.tscn` at each of the four difficulties.
- L14 fails a synthetic mask 0 and a mask 16 on a spawn, a cue and an event; passes 15 and 4.
- L11 fails a synthetic layout whose `partner` cue names a spawn masked out at Easy, checked at Easy; passes at Normal.
- L10 at Very Hard reads the same `LayoutBudget` (a synthetic Very-Hard-only spawn that overflows the budget fails at Very Hard only).

### 4.12 Editor preview (t11) — `tests/integration/test_layout_timeline_model.gd` (append)

`alive_at(t)` at `preview_difficulty` EASY omits a spawn masked out at Easy that NORMAL reports, and a cue masked out at Easy is absent
from its route; changing the preview is not an undo action and does not mark the layout modified.

### 4.13 Level 1 variants (t12) — the t10b lint sweep plus `tests/integration/test_difficulty_layouts.gd` (append)

- Level 1 at Easy has fewer route copies or cues than at Normal, and Very Hard more than Hard ≥ Normal; every difficulty lint-clean.
- **Normal seed pin:** for level 1 at NORMAL, every compiled entry's `seed_index` equals its index among the NORMAL-visible entries of
  its wave, and the section and wave counts equal the counts recorded in the test before t12's edit.
- `test_level1_layout_play.gd` and `test_level1_patterns.gd` (Normal) unedited and green.

### 4.14 Completeness, monotonic, floors, mine warnings, pools (t13) — `tests/integration/test_difficulty_roster.gd`, `tests/helpers/difficulty_pool_rules.gd`

The rows of the roster design (completeness, category reach, monotonic, floors, mine warning rule per difficulty, pools per
difficulty), each with a synthetic boundary: a config class with no map and not exempt fails; a category no field uses fails; a
non-monotonic synthetic map fails; a telegraph floor breach fails; a synthetic mine config whose warning grows on Easy fails the
warning rule at Easy; an enemy scene with a cooldown-tagged config and a scene pool, neither registered nor exempt, fails. Plus the
fairness inequality sweep: every registry rule holds on its built scene at every level in its mask; the sixteen named rules exist with
their masks (`fighter_cover_budget`, `gatling_assault_deferral`, `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake`,
`ram_assault_deferral`, `corvette_assault_deferral`, `pursuit_turn_radius`, `rocket_launcher_speed`, `dreadnought_broadside_cooldown`,
`dreadnought_ram_lane`, `sniper_rail_pool`, `fortress_ring_fits_period`, `fortress_spoke_fits_period`, `heavy_gunship_emergency_boost`,
`heavy_gunship_break_window`; the three `*_assault_deferral` ones NORMAL only, the rest all four); a synthetic rule broken at Hard only
reports at Hard and not at Normal; the PURSUIT turn-radius rule fails with the ceiling removed; `dreadnought_ram_lane` fails with the
floor removed (the test computes 0.96 × 0.6 = 0.576 < 0.5764); `fortress_ring_fits_period` fails with the floor removed (the test
computes 3.5 × 0.75 = 2.625 < 3.133 + 1/60). The monotonic row runs over `levers` maps only; a synthetic `DIFFICULTY_VALUES` map that rises
with difficulty passes it. The pool registry calls each family's `difficulty_pool_sizes(cfg)`.
Gate time: the phase total (t1-t13) against the Phase 15 close, ≤ 14.2 s.

## 5. Risks

1. **The guard hook changes GUT behaviour** (`.gutconfig.json` is new to the project). Mitigation: the `-gpo` diff in t1, the documented
   fallback, the guard row; the override lives in `Engine` metadata so no script reload can reset it.
2. **Players do not notice small number changes** (F2). Very Hard relies on visible branches (decoy line, feints, reversals, the Hacker
   lock tell); Easy / Hard telegraph changes are 15-30 %. Untested by play; record it.
3. **Pool starvation on Hard / Very Hard.** `BulletPool.acquire()` returns null with one warning, so a too-small pool makes a harder
   difficulty fire *less* while timing rows still pass. Mitigation: the "pools grow" hook (Fighter, Gatling, Bomber, Missile Corvette),
   mounts sized after tuning (t7), config-built pools sized in `_ready()` (t8), a Very Hard pool row with a control per family, a
   no-null-acquire run for the corvette, and t13's pool registry sweep.
4. **Upper-bounded warnings lengthened on Easy.** The mine warning rule bounds warning time from above. Mitigation: `telegraph` only
   where longer is always safer; all mine / bomb timings forbidden; t13 evaluates the mine rule per difficulty.
4a. **Strengthened fields break lower bounds** (review round 2, #17): a sharper rocket turn, a longer Ram lead or a later aim freeze
   breaks a dodge rule an earlier phase asserted on shipped values only. Mitigation: the "fairness inequalities" rule (floor / ceiling
   or untagged), the registry `tests/helpers/difficulty_inequalities.gd` evaluated at all four levels by t13, and a grep of `tests/`
   before tagging any field. Revision 4 adds the rules round 3 found (Dreadnought ram lane: floor 1.0; Fighter cover; the Gatling and
   corvette Assault deferral bounds, NORMAL-only with a reason); revision 5 adds the busy-time rule (Fortress ring floor 3.2,
   `fortress_ring_fits_period`, `fortress_spoke_fits_period`) and registers every kept inequality, also those that hold unfloored
   (`sniper_rail_pool`, `heavy_gunship_emergency_boost`, `heavy_gunship_break_window`) — sixteen named rules in all. Residue: an inequality no test states cannot
   be found by this; behaviour timing rows stay Normal-only; the Dreadnought's "own fire never hits it" row is measured at Normal only
   (the Heavy Gunship's self-hit row is repeated at Very Hard, t7; the Dreadnought is not placed in any level, so its row waits for the
   phase that places it).
4b. **A shorter period that fires less** (review round 4, #27): an owner countdown that re-arms whether or not its weapon started, over a
   weapon that refuses a restart while busy (the Fortress ring and spokes), turns a period below the busy time into one refused start in
   two. Mitigation: the busy-time rule in *For every task*, the Fortress `critical_ring_period` floor 3.2, the registry rules
   `fortress_ring_fits_period` / `fortress_spoke_fits_period` at all four levels, and a measured cadence row at Hard (§4.8). Residue:
   another owner of that shape added later is caught only if its task follows the rule.
5. **Double scaling** where a host copies a tuned config value onto a weapon the builder also tunes (Carrier dorsal mount). Mitigation:
   the builder applies before host writes; an exact-value row.
6. **Route-ship exemption by duck typing** (`has_method(&"finish_route")`): a renamed follower method silently tunes route ships.
   Mitigation: the t3 row with a real `RouteFollower`.
7. **The seam is the path every enemy takes.** A mistake in the shipped-config capture or the untouched rule breaks Normal for the
   whole roster. Mitigation: t3 is planned and reviewed on its own (large), Normal returns before any work, and the existing suite is the
   Normal characterisation.
8. **Very Hard branches drawing rng** shift later draws — expected at Very Hard; rows prove Normal draws are unchanged.
9. **Assault density at Hard** for OWN bosses exceeds the frozen Normal bounds by design; only Normal is gated.
10. **Level 1 seeds.** A careless variant shifts Normal seeds. Mitigation: append-only rule and the Normal seed pin row.
11. **Gate time** — data sweeps × four levels; budget §8.

## 6. Out of scope (and where it goes)

- General attack tokens and morale (Phase 14 H1 / F4) — Phase 17 or 20 candidates, owner choice 4.
- Beams, beam / sweep / lance / pulse-ring mounts, energy rings, mines and every bomb / mine timing and guidance (also when a Bomber or
  Mine Layer writes them per drop), laser walls, jammer fields and their lock time, hazards (wells, anomalies, reactor fields, EMP zones)
  — Phase 20 ("late-system integration … difficulty tiers"); their fairness inequalities must be re-evaluated per difficulty there.
- Lifecycle numbers (search, grace, leashes, radii) and director caps — owner choice 8.
- A Very Hard route-action decoy in Assault; per-difficulty `LayoutBudget`s; masking whole waves or sections; masks on boss bay routes.
- Forwarding the mission level to children that OWN enemies launch later without routes (none in level 1).
- The Phase 4 boosting-player mine wall question — unchanged (owner choice 5).
- Adaptive / dynamic difficulty, per-axis difficulty settings, a title-screen difficulty prompt.
- Play-testing; the dock and the variants were never seen.

## 7. Requirements coverage

| Req / hand-over | Delivered by |
|---|---|
| R1 four tiers | t1 (value), t2 (row) |
| R2 no HP inflation | t3 (identity + forbidden sweep), t13 |
| R3 Easy: slower decisions, larger telegraphs, fewer coordinated attacks | t3 factors; t4-t8 maps; t9 (claim slots, react cooldown); t8 boss concurrency; t12 Easy variants |
| R4 Normal = intended | Normal identity (every task; existing suite green, one named edit) |
| R5 Hard: prediction, coordination, cooldowns | t4 (accuracy, leads), t5-t8, t9; pools grow so the shorter cooldowns really fire (t4-t7) |
| R6 Very Hard branches: decoy, relocation, feints | t5 (decoy, break caps, angles), t4 (feints / reversals), t6 (Hacker lock), t12 |
| R7 through profile groups, readable config, private copy intact | t3 (consts per config, suffix merge, private copy only), research S2 |
| R8 TargetInfo accuracy knob | t4 |
| R9 director difficulty budget | t9 |
| R10 player-facing choice | t2 |
| R11 deterministic tests: behaviour changes, HP identical | t3, t4-t9, t13 |
| R12 deterministic per tier | every row; t10a determinism |
| H3 sniper floor / decoy | t5 |
| H5 rocket exports | t7 |
| H6 hazards | out of scope (Phase 20) |
| H7 mines | out of scope (Phase 20); per-difficulty mine rule check in t13 |
| H8 beams | out of scope (Phase 20); gun mounts in t7, beam / ring mounts excluded |
| H9 Disruptor hook | t6 |
| H10 heavies / bosses | t7, t8 |
| H11 one budget, pacing, lifecycle | t9 (lifecycle narrowed, owner choice 8) |
| H12 tokens / morale | out of scope (owner choice 4) |
| H13 Assault route / cue variants | t10a, t10b, t11, t12 |
| IDEAS §29, §30, §5.6, §27, §32, §40 | as above |

## 8. Gate time budget

GUT closed Phase 15 at 198.0 s (4034 tests); the phase line is 237 s. This phase may add at most **14.2 s**: t1 0.3, t2 0.3, t3 2.0
(identity sweep ≈ 30 scenes × 4 levels, instantiate-and-read), t4 1.5, t5 1.5, t6 1.0, t7 1.8 (incl. ≈ 0.8 s for the Very Hard
Heavy Gunship self-hit run), t8 1.9 (incl. ≈ 0.4 s for the measured Fortress critical ring cadence), t9 0.8, t10a 1.0, t10b 1.0 (lint
×4), t11 0.2, t12 0.4, t13 0.5 (the inequality registry adds 16 rules × up to 4 levels of spawn-and-read; shared
spawns per scene and level). Projected close ≈ 198.0 + 14.2 ≈ 212.2 s, under the 237 s line. t13 depends on every other
task and audits the phase total. Each task reports before / after from `scripts/gate-time.sh` in its final message. A task over its
allotment trims rows (fewer levels per behaviour row) before asking for more.

## 9. Response to review round 1

| # | Finding | What changed |
|---|---|---|
| 1 | Same-named map consts down the chain do not compile; mount subclasses need their own map | Suffix merge rule (`DIFFICULTY_LEVERS_<SUFFIX>`, base → leaf, later wins) in *For every task* and §2.3; `merged_maps()`; never a map on `ShipConfig` (row); two-level fixture (§4.3); mount subclasses' suffixed consts named in §2.9; t13 reads merged maps |
| 2 | Hard / Very Hard starve scene-sized pools | "Pools grow, never shrink" rule and `_on_difficulty_applied()` hook (§2.3); Fighter / Gatling (§2.6), Bomber (§2.7), Missile Corvette (§2.8) resizes with Very Hard rows and controls; Mine Layer shown safe (cap-sized); t13 pool registry sweep; risk 3 rewritten and §5 given to t4-t6 |
| 3 | Easy Bomber mine warning breaks the Phase 7 rule | All Bomber ordnance timings and guidance untagged and forbidden (`mine_*`, `gravity_bomb_*`, `pursuit_lead`, `pursuit_turn_rate`); `telegraph` defined as "longer is always safer"; t13 per-difficulty mine warning row with a synthetic failing case |
| 4 | t3 under-sized | t3 is `large` |
| 5 | Ambiguous forbidden patterns; Swarm `rear_engage_seconds` | `String.match()` whole-name globs, bare name = exact (§2.5); `*engage_seconds` added; `rear_engage_seconds` dropped from the Swarm map; boundary rows for both |
| 6 | Pause-menu row count assertion; no signal connection | §2.2 permits exactly that one edit (2 → 3); signal sentence removed (refresh-on-open) |
| 7 | Promoted consts read by tests | Consts stay as the Normal default; initialisers keep them (§2.6) |
| 8 | "Relocates sooner" misattributed and untested | `break_min` / `break_cap` are the levers, `relocate_cap` untagged (§2.7); shot-to-RELOCATE row (§4.5) |
| 9 | Level 1 variants can move Normal seeds | Append-only rule (§2.15) and the Normal seed pin row (§4.13) |
| 10 | OWN Assault spawns read the live setting | `WaveManager.difficulty` stamps `difficulty_override` before `add_child()`; `TurretGroup` forwards; follower check first in the seam (§2.3, §2.12); mission-level row (§4.10) |
| 11 | `route_from_path()` missed; t10 too big | `route_from_path(path, relative_to, difficulty := NORMAL)` with its callers listed (§2.12); t10 split into t10a (compile / seeds / mission level / determinism) and t10b (lint); t11 / t12 depend on t10b |
| 12 | Missing dependencies | t9 depends on t3; t7 depends on t6 (corvette pool resize is t6's) |
| 13 | Twin-Laser fields misplaced; three configs unowned | `attack_period_min/max` moved to the Twin-Laser row (§2.8); Jamming, Laser Emitter, Power Source, Shield Generator listed exempt with reasons (§2.10, §2.16) |
| 14 | Beam mounts inherit the base map; non-enemy builder hosts | Builder excludes `BeamTurretMount` / `PulseRingMount`; host level duck-typed, else NORMAL (§2.9); rows for both (§4.7) |
| 15 | Static override could reset; wrong test path | Override in `Engine` metadata (§2.1); path corrected to `tests/unit/test_settings_state.gd` (§4.1) |

## 10. Response to review round 2 and the owner's CHANGES_REQUESTED

The owner returned revision 2 after review round 2 without further notes; revision 3 applies every round-2 fix the reviewer listed
(the reviewer said they were small enough to apply directly) and closes the two partly-resolved round-1 findings (#10, #12).

| # | Finding | What changed |
|---|---|---|
| 16 | t10a needs t3's seam but depends only on t1 | t10a depends on t1 **and t3** (§3 table and tasks.json); the "independent of the seam" sentence is replaced by the reason (§3). t10b / t11 / t12 inherit it. Round-1 #10 and #12 are now fully resolved |
| 17 | Hard / Very Hard break existing inequalities checked only at Normal | New rule in *For every task* and §2.3: a field in an existing config inequality gets a floor / ceiling that keeps it, or stays untagged; floors / ceilings never move a value past its shipped one. Concretely: `EnemyRocket` `turn_rate` ceiling 1.76 and `guidance_seconds` untagged (§2.9); Ram `lead_max` and `windup_track_fraction` untagged, `wind_up_seconds` floor 0.625 (post-freeze window ≥ 0.25 s); also found while checking: Ram `line_up_cap` floor 0.42 (the hard-brake rule `(700 − 30) / 1600 <= line_up_cap`) (§2.7); Dreadnought broadside cooldown ≥ its built mount's (§2.10). A registry `tests/helpers/difficulty_inequalities.gd` (t3 creates it, t4-t8 fill it) is evaluated on built entities at all four levels by t13, with synthetic failing cases (§2.16, §4.14); per-family Very Hard rows (§4.5, §4.7, §4.8) |
| 18 | Disruptor capture row cannot fail | t3 adds `difficulty_variant_fixture.tscn` reassigning `config` to a variant `.tres` whose cooldown field is 2.0 against 1.0; Hard must read 1.6, which only a correct capture gives (§2.3, §4.3). The Disruptor row in t6 is a regression row only (§4.6) |
| 19 | t13's gate-time audit can run before t9-t12; "category reach" wording | t13 depends on t2, t4-t9, t11, t12 (so on every task), and audits the phase total; category reach is "across the configs and weapon scripts" (§2.16) |
| 20 | Pool hook runs before `@onready` | *For every task* → *Pools grow* and §2.3 *Pools*: reach pools with `get_node()`, read round / rocket / bomb values off the `PackedScene` (`pool_size_for`, `export_of()`, `get_state()`), compute brain-derived periods from config fields; per-family notes in §2.6 and §2.8; rows in §4.4 / §4.6 |

## 11. Response to review round 3 and the owner's CHANGES_REQUESTED

The owner returned revision 3 after review round 3 without further notes; revision 4 applies every round-3 fix the reviewer listed
(the reviewer said each is a short text or `tasks.json` edit) and closes the partly-resolved #17.

| # | Finding | What changed |
|---|---|---|
| 21 | Dreadnought ram lane window fails at Very Hard (0.576 < 0.5764 s); "none was found" was wrong | §2.10: `ram_wind_up_seconds` floor **1.0** (Very Hard window 0.6 s), `ram_track_fraction` untagged, the existing rule quoted with its numbers, the "none was found" sentence replaced by round 3's sweep result; registry rule `dreadnought_ram_lane` (all four, built through `tests/helpers/dreadnought_fixture.gd`, both player scenes); §4.8 row reads the window; §4.14 boundary with the floor removed; t8 / t13 in `tasks.json` |
| 22 | Fighter cover rule, Gatling and corvette Assault deferral bounds missing | §2.6 sentence corrected; `fighter_cover_budget` (all four) and `gatling_assault_deferral` (NORMAL, reason) registered by t4; `corvette_assault_deferral` (NORMAL, reason) by t6 (§2.8); all in §2.16's table and §4.4 / §4.6 / §4.14 |
| 23 | Fortress critical phase stops speeding up at Very Hard | §2.10: `critical_spoke_period` and `critical_ring_period` tagged `cooldown` (ratios kept); §4.8 row asserts critical < normal at every level |
| 24 | Rocket self-hit rows measured at Normal only | §2.9 / §4.7: t7 runs the Heavy Gunship's 60 s self-hit row once more at Very Hard (zero self-hits; rockets read 1.76 / 0.96); the Dreadnought's row is named accepted residue in §5 4a; t7's allotment 1.0 → 1.8 s, phase budget 13 → 13.8 s (§8) |
| 25 | t13 lacks pool formulas and rule names | *For every task* → *Pools grow*: each resizing family (t4-t6) exposes `static func difficulty_pool_sizes(cfg) -> Dictionary`; §2.6 / §2.7 / §2.8 name it per family; §2.16 lists each family's formula and a table of the eleven rule `name`s with masks and owners, the same strings used in §2.6-§2.10; t13's `planSections` gain 2.6, 2.7, 2.8, 2.9 |
| 26 | Stale `guidance` text; monotonic check over value maps | §2.4 row: "rocket turn rate only"; §2.16 / §4.14: the direction check runs over `levers` maps only, with a passing synthetic rising `DIFFICULTY_VALUES` map |

## 12. Response to review round 4 and the owner's CHANGES_REQUESTED

The owner returned revision 4 after review round 4 without further notes; revision 5 applies the three round-4 fixes as the reviewer
listed them (each a text or `tasks.json` edit; no design change beyond one floor).

| # | Finding | What changed |
|---|---|---|
| 27 | Fortress critical ring fires less often at Hard / Very Hard (period 2.8 / 2.625 s < ring busy time 3.133 s; refused starts) | Option (a): §2.10 `DIFFICULTY_FLOORS { critical_ring_period: 3.2 }` (Easy 4.55, Normal 3.5, Hard / Very Hard 3.2, still below `ring_period` at every level); the busy-time rule added to *For every task* → *Fairness inequalities* and to §2.3; registry rules `fortress_ring_fits_period` and `fortress_spoke_fits_period` (all four, built Fortress) in §2.10 / §2.16 / §4.8 / §4.14; §4.8 measures the critical ring's start ticks at Hard (gaps ≤ 3.5 s + 1 tick, no refused start) with a boundary run at the unfloored 2.8 s; §4.14 boundary with the floor removed; risk §5 4b; t8 allotment 1.5 → 1.9 s, phase budget 13.8 → 14.2 s (§8) |
| 28 | The Very Hard self-hit run needs an unpermitted edit and re-asserts Normal-tuned outcomes | *For every task* names the extraction of row 15's body into `_emergency_chase() -> Dictionary` as the second permitted edit (Normal test name and every assertion kept; logged in DECISIONS); §2.9 / §4.7: the Very Hard test asserts only the 1.76 / 0.96 reads, ≥ 1 rocket launched, zero overlaps, hull HP unchanged and no part damaged; EMERGENCY, `farthest` and the launch count are printed, not asserted; only own-fire damage is fixed with rocket ceilings |
| 29 | Registry scope inconsistent for bounds that hold at all four levels | One rule, no margin judgement: *every* kept inequality over a tagged field is registered (*For every task*, §2.3). Newly registered: `heavy_gunship_emergency_boost` (`test_heavy_gunship.gd:296`) and `heavy_gunship_break_window` (`:293`, reads the t7-tuned cannon charge) by t8, `sniper_rail_pool` (`test_sniper.gd:66`, reads the tagged `aim_seconds`) by t5 — sixteen named rules in all (§2.16 table, §4.14 list). `*_min ≤ *_max` pairs and telegraph floors stay covered by t13's own pair and floor rows, not the registry. The round-4 sweep's other "holds at all four" items are Normal behaviour rows or route-only bounds, not config inequalities |
