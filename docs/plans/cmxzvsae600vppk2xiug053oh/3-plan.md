# Phase 16 t3 — the difficulty seam, the map merge, the applier and the identity sweep

Builds epic plan `docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md` §2.3 / §2.4 / §2.5 / §4.3 (approved, revision 5). This document does
not redesign that plan; it pins the exact code, the fixture and the rows, and names the few choices the epic plan left open (marked
**open choice**). Context: `1-context.md` here.

**Revision 2** (after review round 1, `4-review.md`): #1 the runtime guard table in rule 6 and type-safe rule 1 / 2 comparisons; #2
pools fingerprinted as distinct (scene, damage) sets; #3 public `BaseEnemy.privatise_config()` and the recorded caveat, with two rows;
#4 one `FORBIDDEN_FIELDS` const shared by the sweep and its boundary; #5 one planted defect per `map_issues()` check (17), counts
pinned (17 lines, 10 runtime push_errors); #6 explicit assertions in the Normal-returns row; #7 the Normal-override-under-Hard row.

## Problem

Today the difficulty a player picks (t1 / t2) changes nothing: every enemy is spawned with the shipped numbers. Before any family can
tune its behaviour (t4-t8), there has to be one place every enemy passes through that puts the chosen level's numbers on that enemy's
own config copy, from the shipped values, exactly once, before anything reads them, and never touches hit points or damage. At Normal
it must do nothing at all, so the game (and the 4057-test Normal characterisation) is bit-identical.

## Design

### 1. The seam — `assault/scenes/enemies/base_enemy.gd`

```gdscript
## The difficulty this enemy is spawned at (Phase 16 §2.3): -1 = take the level from the game. Set before add_child(); a route
## ship (a child answering finish_route) ignores it and stays Normal.
var difficulty_override: int = -1
var _difficulty_level: int = -1     # -1 until the first _enter_tree()
var _shipped_config: Resource       # the shared .tres privatise() last duplicated; read, never written
var _own_config: Resource           # the private copy privatise() made (or the unsaved config found), to spot a later substitution

func _init() -> void:
	privatise_config()

func _enter_tree() -> void:
	privatise_config()
	if _difficulty_level < 0:
		_apply_difficulty()

func difficulty_level() -> int:              # NORMAL until resolved
func _on_difficulty_applied(_level: int) -> void:   # virtual, pool resizes (t4-t6)

## Public (review round 1, #3): a test that writes fields on one of the four variant scenes before add_child() calls this, never
## ShipConfig.privatise(enemy), so the variant .tres is captured as shipped and the writes survive (rule 1). Idempotent.
func privatise_config() -> void:
	var cfg: Variant = get("config")
	if cfg is Resource:
		if not (cfg as Resource).resource_path.is_empty():
			_shipped_config = cfg            # a shared .tres about to be duplicated: the shipped values
		elif cfg != _own_config:
			_shipped_config = null           # an unsaved config substituted after _init(): its own values serve as shipped
	ShipConfig.privatise(self)               # unchanged
	var now: Variant = get("config")
	_own_config = now as Resource if now is Resource else null

func _apply_difficulty() -> void:
	_difficulty_level = _resolve_difficulty()
	if _difficulty_level == EnemyDifficulty.Level.NORMAL:
		return                               # Normal is identity: nothing read, nothing written
	var cfg: Variant = get("config")
	if cfg is ShipConfig:
		var shipped: Resource = _shipped_config if _shipped_config != null else (cfg as Resource).duplicate()
		EnemyDifficulty.apply(cfg, shipped, _difficulty_level)
		_on_difficulty_applied(_difficulty_level)

func _resolve_difficulty() -> int:
	for child in get_children():
		if child.has_method(&"finish_route"):   # a RouteFollower; never named here (script-cycle leak, Phase 15 rule)
			return EnemyDifficulty.Level.NORMAL
	if difficulty_override >= 0:
		if difficulty_override < EnemyDifficulty.NAMES.size():
			return difficulty_override
		push_error(...)                         # out of range: NORMAL
		return EnemyDifficulty.Level.NORMAL
	return EnemyDifficulty.current()
```

- The four `.tscn` files that reassign `config` (`hacker_disruptor`, `heavy_emplacement`, `pulsed_jammer`, `sector_jammer`) are
  covered: `_init()` captures the script default, `instantiate()` then assigns the variant `.tres` (it has a path again), and
  `_enter_tree()` replaces the capture with it before duplicating.
- Children exist at the root's `_enter_tree()` (an instantiated scene, and every route spawn site adds the follower before
  `add_child()`), and none of them has had `_enter_tree()` / `_ready()` yet, so the apply lands before every child's `_ready()` and the
  root's `_ready()`; `_on_difficulty_applied` can still set a `BulletPool.pool_size` before the pool allocates.
- Runs once: `_difficulty_level >= 0` after the first entry, so a re-parent neither re-resolves nor re-applies.
- `ShipConfig.privatise()` is not touched. `AllyFighter` / `ScoreTracker` never take a difficulty.
- **Caveat recorded (review round 1, #3):** `test_hijack_pulse.gd:152` and `test_enemy_dual_mode.gd:1509` call
  `ShipConfig.privatise(hacker)` on the Disruptor (a variant scene) before writing fields. The seam then sees an unsaved config it did
  not make and uses its current (written) values as shipped, so at a non-Normal level those writes would be scaled. Harmless at Normal
  (those tests stay unedited); `privatise_config()` is the documented way (seam doc comment, `tests/README.md`, DECISIONS t3) and two
  rows pin both behaviours.
- **Open choice:** an out-of-range `difficulty_override` is a `push_error` and resolves NORMAL (the epic plan does not say); this keeps
  `difficulty_level()` always a valid index.

### 2. `EnemyDifficulty` additions — `global/enemy_ai/enemy_difficulty.gd`

```gdscript
const MAP_PREFIXES := { &"levers": "DIFFICULTY_LEVERS", &"values": "DIFFICULTY_VALUES",
		&"floors": "DIFFICULTY_FLOORS", &"ceilings": "DIFFICULTY_CEILINGS" }
const ACCURACY := &"accuracy"
const ACCURACY_EASY_FACTOR := 0.5
const ACCURACY_HARD_BONUS := 0.15
const GLOBAL_FLOORS := { &"telegraph": 0.25, &"decision": 0.1 }

static func merged_maps(script: Script) -> Dictionary      # {levers, values, floors, ceilings}; StringName field keys; read-only; cached
static func map_issues(script: Script) -> PackedStringArray # pure validation for the sweeps (open choice, below)
static func apply(config: Resource, shipped: Resource, level: int) -> void
static func apply_to_object(obj: Object, level: int) -> void
```

**`merged_maps(script)`** — collect the chain with `get_base_script()`, walk it from the base script to the leaf; for each script merge
every own constant (`get_script_constant_map()`) whose name is exactly a prefix or begins with `<prefix>_`, into that kind's map, field
keys normalised to `StringName`; a later script overwrites a field an earlier one set. A constant named `DIFFICULTY_LEVERSWEEP` (prefix
without `_`) is ignored. **A matching constant that is not a `Dictionary` is skipped silently** (`map_issues()` reports it; iterating an
int would invent fields "0".."n-1"). A key that is not a `String` / `StringName` is skipped silently too (reported). The four maps and
the outer dictionary are `make_read_only()`. Cached in a `static var` keyed by the `Script` object, beside the script's property types
(`get_script_property_list()`, which includes inherited script variables: probed), except when `Engine.is_editor_hint()` (an editor
script reload keeps the `Script` object and changes its constants). A reset cache only costs a recompute, unlike the override, which is
why the "never a static var" rule does not apply here. `merged_maps(null)` returns empty maps.

**`apply(config, shipped, level)` / `apply_to_object(obj, level)`** — both return at once at NORMAL (before reading any map). A level
outside 0..3 is a `push_error` and a return. `apply_to_object` is `_apply(obj, obj, level)`: its own current values are the shipped ones,
so rule 1 never skips there and it must be called once on freshly reset values. `_apply(target, shipped, level)`:

1. **Untouched:** skip a field whose `typeof(target.get(f)) != typeof(shipped.get(f))` or whose values differ (`==` only between equal
   types: in Godot 4.6 `==` across mismatched types is a script error, not `false` — review round 1, #1).
2. **Absolute values** first: `values[f]` (4 entries) writes `[level]`, converted to the declared type, only if the shipped value equals
   the Normal entry (`is_equal_approx` for floats, `==` otherwise; only after the type guards below).
3. **Multipliers** for each `levers[f]` not in `values`: `v = shipped × FACTORS[category][level]`; `accuracy`: Easy `shipped × 0.5`,
   Hard / Very Hard `min(1.0, shipped + 0.15)`, then `clampf(v, 0, 1)`.
4. **Kinds** (declared property type): `float` as computed; `int` → `roundi(v)`, raised to 1 when shipped ≥ 1; `bool` only via values.
5. **Floors / ceilings** after scaling (and rounding): floor = max(global floor of the category, `floors[f]`), effective floor =
   `min(floor, shipped)` (ceil'd for an int), `v = max(v, eff)`; effective ceiling = `max(ceilings[f], shipped)` (floor'd for an int),
   `v = min(v, eff)`. For an int, rounding before the clamp and ceil / floor of the bounds keep both bounds on the shipped side, so a
   value never moves past its shipped one.
6. **Runtime guards** — every type is checked before any comparison or arithmetic. Each line below that says *push_error* names the
   script and the field, happens on every `apply` that meets it, and skips only that field (or bound); the others still apply.

   | Defect (as planted in the broken fixture) | At runtime |
   |---|---|
   | values: field missing | push_error, field skipped |
   | values: entry not an `Array` of 4 | push_error, field skipped |
   | values: declared type not bool / int / float | push_error, field skipped |
   | values: an entry's type does not fit the declared type (bool ↔ bool, int ↔ int, float ↔ int / float) | push_error, field skipped |
   | levers: field missing | push_error, field skipped |
   | levers: declared type not int / float (a bool included) | push_error, field skipped |
   | levers: category not a `String` / `StringName`, or not a `FACTORS` key nor `accuracy` | push_error, field skipped |
   | levers: `accuracy` on a non-float field | push_error, field skipped |
   | floors / ceilings: bound not an int / float | push_error, that bound ignored (the field is still scaled) |
   | matching constant not a `Dictionary`; non-name key | silent (skipped by `merged_maps()`) |
   | one field tagged twice in one script | silent (the later constant wins) |
   | a field in both `levers` and `values` | silent (values applies, the lever is skipped) |
   | floor / ceiling on a field that is not a lever | silent (never read) |
   | min / max pair with different categories or unordered bounds | silent (each field applies on its own) |

   The silent ones are `map_issues()`-only; every runtime push_error is also a `map_issues()` line, so a clean `map_issues()` means an
   `apply` that never errors.

`*_min` / `*_max` (and `min_*` / `max_*`) pairs scaled by one factor keep their order because every step above is monotone, provided
their floors and ceilings are ordered — which `map_issues()` checks.

**`map_issues(script)` (open choice: the epic plan names "the map sweep fails" but no function).** A pure function (no `push_error`),
used by the t3 sweep and later by t13, returning exactly one line per defect, each containing a fixed phrase so a row can assert it:
`not a Dictionary` (also a non-name key), `tagged twice`, levers `missing field` / `not numeric` / `unknown category` /
`accuracy on a non-float`, values `missing field` / `not an Array of 4` / `unsupported type` / `entry type`, `in both levers and values`,
`floor on a non-lever` / `ceiling on a non-lever`, `bound is not a number`, and for a min / max pair of levers `pair categories differ` (then no bound
comparison for that pair), `pair floors unordered` (`floor(min) > floor(max)`, a missing floor = the category's global floor or −∞) and
`pair ceilings unordered` (`ceiling(min) > ceiling(max)`, missing = +∞; bounds compared only when both are numbers). A field with a
`missing field` or `unsupported type` line gets no further line.

### 3. Fixture — `tests/fixtures/difficulty/` (no `class_name` anywhere)

- `difficulty_fixture_config.gd` (`extends ShipConfig`): one lever per category plus the floor / ceiling / int / accuracy cases —
  `notice_seconds` 1.0 decision, `quick_notice` 0.12 decision, `wind_up_seconds` 1.0 telegraph, `short_telegraph` 0.3 telegraph,
  `tiny_telegraph` 0.2 telegraph, `fire_cooldown` 1.0 cooldown, `floored_cooldown` 2.0 cooldown (floor 1.8), `high_floor_cooldown` 0.5
  cooldown (floor 0.8), `sync_wait` 1.0 coordination, `flank_wait` 1.0 coordination, `lead_time` 0.5 lead, `capped_lead` 1.0 lead
  (ceiling 1.1), `low_ceiling_lead` 1.5 lead (ceiling 1.0), `aim_accuracy` 0.5 and `sharp_accuracy` 0.95 accuracy, `aim_error_deg` 10.0
  spread, `turn_rate` 2.0 guidance, `volley_count` 1, `pause_ticks` 5 and `zero_count` 0 (ints, cooldown), `hold_min` 1.0 / `hold_max`
  2.0 decision (a valid pair); `DIFFICULTY_VALUES`: `decoy_enabled` `[false, false, false, true]`, `extra_lock` `[0.0, 0.0, 0.5, 1.0]`;
  an untagged `untagged_seconds` 1.0; a distractor `const DIFFICULTY_LEVERSWEEP := {&"untagged_seconds": &"cooldown"}` that must not
  merge.
- `difficulty_fixture_sub_config.gd` (extends the base by path): `sub_hold` 2.0; `DIFFICULTY_LEVERS_SUB := {&"flank_wait": &"telegraph",
  &"sub_hold": &"decision"}` (re-categorises one field, adds one).
- `difficulty_fixture.tres` (sub script; `fire_cooldown` 1.0, `max_health` 40, `collision_damage` 7) and `difficulty_fixture_variant.tres`
  (sub script; `fire_cooldown` **2.0**, `extra_lock` **1.5**).
- `difficulty_fixture_enemy.gd` (`extends BaseEnemy`): `@export var config: Resource = load(".../difficulty_fixture.tres")`,
  `applied_levels: Array[int]` (every `_on_difficulty_applied` call), `static func difficulty_pool_sizes(cfg) -> Dictionary` =
  `{^"FixturePool": ceili(3.5 / cfg.fire_cooldown)}`, and the override `pool.pool_size = maxi(pool.pool_size, size)` reached with
  `get_node()` (the epic plan's family pattern).
- `difficulty_fixture.tscn`: the `fixture_enemy.tscn` shape without brain / mover (HurtBox, Health 40, HitFlashAnimationPlayer) plus a
  `FixturePool` `BulletPool` (an existing enemy round scene, `pool_size` 4 = the Normal formula). Pool sizes per level: Easy formula 3 →
  stays 4 (never shrinks), Normal 4 (hook not called), Hard 5, Very Hard 5.
- `difficulty_variant_fixture.tscn`: the same scene written out standalone (like the four real scenes), its root assigning
  `config = ExtResource(difficulty_fixture_variant.tres)`.
- `difficulty_broken_map_config.gd` (`extends ShipConfig`): **one planted defect per `map_issues()` check** (review round 1, #5), 17 in
  all, plus a clean lever `clean_period` 1.0 cooldown. Under `tests/`, so the production sweep never sees it.

  | # | Planted | `map_issues()` phrase | `apply()` at Hard |
  |---|---|---|---|
  | 1 | `const DIFFICULTY_CEILINGS_BAD := 5` | `not a Dictionary` | silent |
  | 2 | `dup_field` in `DIFFICULTY_LEVERS` and `DIFFICULTY_LEVERS_DUP`, the same category in both (round 2, #9) | `tagged twice` | silent, tuned once |
  | 3 | lever `no_such_field` | `missing field` | push_error |
  | 4 | lever `bool_lever` (bool) | `not numeric` | push_error |
  | 5 | lever `sneeze_period: &"sneeze"` | `unknown category` | push_error |
  | 6 | lever `int_accuracy` (int) as accuracy | `accuracy on a non-float` | push_error |
  | 7 | value `no_such_value` | `missing field` | push_error |
  | 8 | value `short_values` `[1, 2, 3]` | `not an Array of 4` | push_error |
  | 9 | value `label` (String field) | `unsupported type` | push_error |
  | 10 | value `flag_values` (bool field) `[0, 0, 0, 1]` | `entry type` | push_error |
  | 11 | `both_field` lever and value | `in both levers and values` | silent (value applies) |
  | 12 | floor on `untuned` | `floor on a non-lever` | silent |
  | 13 | floor `ok_period: "x"` (lever 1.0 cooldown) | `bound is not a number` | push_error, `ok_period` still 0.8 |
  | 14 | ceiling `ok_lead: "x"` (lever 1.0 lead) | `bound is not a number` | push_error, `ok_lead` still 1.2 |
  | 15 | `spread_min` cooldown / `spread_max` decision | `pair categories differ` | silent |
  | 16 | `gap_min` floor 1.5, `gap_max` none (cooldown) | `pair floors unordered` | silent |
  | 17 | `lead_min` ceiling 3.0, `lead_max` ceiling 2.0 (lead) | `pair ceilings unordered` | silent |

  So `map_issues()` returns exactly 17 lines and `apply()` at Hard raises exactly 10 push_errors, with `clean_period` 0.8.

### 4. Inequality registry — `tests/helpers/difficulty_inequalities.gd` (no `class_name`, `extends RefCounted`)

`static func rules() -> Array[Dictionary]` returns an empty typed array; the header says how t4-t8 add `{name, scene, levels, check,
reason}` (check = `Callable(<this script>, &"_check_x")`, a static method taking the built entity or weapon object, returning `""` or a
message). `static func evaluate(rule, entity) -> String`: `""` when the check returns `""`; else `"<name>: <message>"`; a message too
when the check is missing / invalid, a lambda (`is_custom()`), not static (its object is not a `Script`), or returns a non-`String`.

### 5. Tests

`tests/integration/test_difficulty_seam.gd` (fixture rows) and `tests/integration/test_difficulty_identity.gd` (sweeps); listed under
*Test plan*.

### Alternatives rejected

- **Apply in `_ready()`** — too late: children's `_ready()` (the Fortress `DeathSequence`, brains, `BulletPool`s) read the config first.
- **Apply in `_init()`** — the `.tscn` variant is not assigned yet, the follower child does not exist yet, and `difficulty_override` is
  set after `instantiate()`.
- **Apply inside `ShipConfig.privatise()`** — it also serves `AllyFighter` and `ScoreTracker`; the epic plan forbids changing it.
- **`child is RouteFollower`** — names the class in `base_enemy.gd`, the Phase 15 script-cycle leak.
- **Validate and `push_error` inside `merged_maps()`** — the result is cached, so only the first caller would ever see the error;
  a pure `map_issues()` for the sweeps plus a per-`apply` `push_error` is deterministic.
- **Hold the shipped values as a dictionary snapshot** — the shared `.tres` is already the snapshot and costs nothing; a `duplicate()`
  is made only for an unsaved config.

## Build sequence

1. Progress notes; the fixture files (configs, `.tres`, enemy script, two scenes, broken config) and the empty inequality helper. Load
   check: `godot --headless --path . --import` and a one-off GUT run of `test_project_load_integrity.gd`.
2. `test_difficulty_seam.gd` and `test_difficulty_identity.gd` written first; run them and watch them fail (missing API).
3. `EnemyDifficulty.merged_maps()` / `map_issues()` / `apply()` / `apply_to_object()`; run the merge / applier / boundary rows.
4. The seam in `base_enemy.gd`; run both new files, then `test_config_instance_isolation.gd` and the Phase 15 route rows
   (`test_route_follower.gd`, `test_route_spawning.gd`).
5. `REPO=/workspaces bash /agent/verify.sh`, `scripts/check-test-leaks.sh`, `scripts/gate-time.sh` (allotment 2.0 s).
6. Docs (`updating-project-docs`: `global.md` → EnemyDifficulty / seam, `assault.md` or the BaseEnemy section, `tests/README.md`,
   CLAUDE.md line if the skill asks) and the DECISIONS.md "Phase 16, built in t3" note (`map_issues()`, the out-of-range override, the
   extra map checks).

## Test plan

**`test_difficulty_seam.gd`** (every row restores `set_override(NORMAL)` in `after_each`; spawns go into a throwaway `Node2D` container):

| Row | Asserts |
|---|---|
| `test_normal_writes_nothing` | NORMAL spawn: every stored field of the private copy equals `difficulty_fixture.tres`; `applied_levels` empty; pool 4. |
| `test_normal_apply_returns_before_reading_maps` | `apply(broken_cfg, broken_cfg.duplicate(), NORMAL)` and `apply_to_object(broken_cfg, NORMAL)`: `assert_push_error_count(0)` and every lever / value field of `broken_cfg` unchanged (the same config at Hard raises 10). |
| `test_each_category_scales_by_its_factor` | Easy / Hard / Very Hard: decision, telegraph, cooldown, coordination, lead, spread, guidance fields equal hand-written expected numbers (e.g. `fire_cooldown` 1.3 / 0.8 / 0.75, `turn_rate` 1.5 / 2.3 / 2.4). |
| `test_accuracy_knob` | `aim_accuracy` 0.25 / 0.65 / 0.65; `sharp_accuracy` 0.95 → 1.0 at Hard. |
| `test_ints_round_and_never_reach_zero` | `volley_count` 1 at every level; `pause_ticks` 7 / 4 / 4; `zero_count` 0. |
| `test_floors_hold_and_never_raise_a_short_value` | `short_telegraph` 0.3 → 0.25 at Very Hard, 0.255 at Hard; `tiny_telegraph` 0.2 at Hard / Very Hard (0.26 Easy); `quick_notice` 0.1 at Hard / Very Hard; `floored_cooldown` 1.8 at Hard / Very Hard, 2.6 Easy; `high_floor_cooldown` 0.5 at Hard (floor above shipped). |
| `test_ceilings_hold_and_never_lower_a_value` | `capped_lead` 1.1 at Hard, 0.6 Easy; `low_ceiling_lead` 1.5 at Hard (ceiling below shipped), 0.9 Easy. |
| `test_untagged_and_shipconfig_fields_never_move` | Very Hard: `untagged_seconds` (also named by the `DIFFICULTY_LEVERSWEEP` distractor), `max_health`, `collision_damage`, `threat_cost` equal shipped. |
| `test_absolute_values_written_at_their_level` | `decoy_enabled` true only at Very Hard; `extra_lock` 0.0 / 0.5 / 1.0. |
| `test_absolute_value_skipped_when_shipped_differs` | Variant fixture at Hard and Very Hard keeps `extra_lock` 1.5. |
| `test_subclass_suffix_wins` | `merged_maps(sub).levers.flank_wait == &"telegraph"`, base map says coordination; built Hard value 0.85 (coordination would give 0.8). |
| `test_subclass_added_field_is_tuned` / `test_base_only_field_is_still_tuned` | `sub_hold` 1.6 at Hard; `notice_seconds` is in the sub's merged map and reads 0.8. |
| `test_ship_config_declares_no_map` | `merged_maps(ShipConfig)` four empty maps; no own constant of `ship_config.gd` starts with `DIFFICULTY_`. |
| `test_merged_maps_are_cached_and_read_only` | two calls return the same object; it and its four maps are read-only. |
| `test_apply_to_object_tunes_current_values` | a fresh `difficulty_fixture_config.gd.new()`: Hard `fire_cooldown` 0.8, NORMAL untouched. |
| `test_override_beats_the_global` / `test_the_global_applies_without_override` / `test_normal_override_under_a_hard_global` | global Easy + override Hard → 0.8 / `difficulty_level()` HARD; global Hard → 0.8; global Hard + override NORMAL → 1.0, level NORMAL, hook never called (t10a's stamping case, review round 1, #7). |
| `test_finish_route_child_stays_normal` | a stub child with `finish_route()`: global Hard **and** override Hard → 1.0, level NORMAL, hook never called. |
| `test_real_route_follower_stays_normal` | the same with a real `RouteFollower` (two-point route, finite `origin_override`, physics off). |
| `test_pre_add_child_write_survives` | `config.fire_cooldown = 5.0` before `add_child()` at Hard stays 5.0 while `wind_up_seconds` reads 0.85. |
| `test_reparent_does_not_reapply` | Hard spawn moved to a second container: 0.8 (not 0.64), `applied_levels == [HARD]`. |
| `test_shared_tres_unchanged_after_very_hard` | after a Very Hard spawn, `load()` and a `CACHE_MODE_IGNORE` load both read every shipped value. |
| `test_difficulty_level_reports_the_applied_level` | NORMAL before `add_child()`; VERY_HARD after. |
| `test_out_of_range_override_is_normal` | override 7: `push_error` asserted, level NORMAL, nothing tuned. |
| `test_variant_scene_capture` | variant fixture at Hard 1.6, at Normal 2.0; base fixture at Hard 0.8 (control); the capture is the variant `.tres`. |
| `test_unsaved_substitute_serves_as_shipped` | `e.config = <unsaved sub config, fire_cooldown 3.0>` before `add_child()`, Hard → 2.4 (a stale capture would leave 3.0). |
| `test_pool_hook_sizes_and_never_shrinks` | Very Hard pool 5 (= formula) and five non-null acquires; Easy 4 (formula 3) with the hook called; Normal 4 with the hook never called. |
| `test_inequality_registry_starts_empty` / `test_evaluate_holding_rule` / `test_evaluate_broken_rule` / `test_evaluate_rejects_a_lambda` | `rules()` is an empty `Array[Dictionary]`; `""` / a message naming the rule / a message. |
| `test_fixture_maps_are_clean` | `map_issues()` of both fixture config scripts is empty (the validator does not over-reject; the valid pair passes). |
| `test_broken_map_is_reported` (boundary) | `map_issues(broken)` has exactly 17 lines, one per planted defect of the §3 table, each found by its phrase and field name. |
| `test_broken_map_push_errors_at_runtime` (boundary) | `apply()` at Hard on a fresh instance: one `assert_push_error(<field>)` per push_error row of the §3 table (10), then `assert_push_error_count(10)`; no engine error; `clean_period` 0.8, `ok_period` 0.8 (bad floor ignored), `ok_lead` 1.2 (bad ceiling ignored), `dup_field` tuned once, `both_field` took its value. |
| `test_privatise_config_keeps_writes_on_a_variant_scene` | variant fixture: `e.privatise_config()`, `config.fire_cooldown = 5.0`, Hard spawn → 5.0 survives. Control (the recorded caveat): `ShipConfig.privatise(e)` instead → 4.0 (= 5.0 × 0.8). |

**`test_difficulty_identity.gd`**:

| Row | Asserts |
|---|---|
| `test_every_enemy_keeps_hp_damage_and_untuned_fields` | Directory sweep of `assault/scenes/enemies/<dir>/<dir>.tscn` with a `BaseEnemy` root (≥ 28 today, the four variant scenes named); each spawned at NORMAL / EASY / HARD / VERY_HARD via `difficulty_override` (`difficulty_level()` asserted); a fingerprint of every descendant `Health` (max, current), `EnemyModule` (max_health), `ArmorPlate` (max_health), `EnemyShield` (capacity, regen_delay, regen_seconds, reboot_seconds), `HitBox` (damage), keyed by path (auto-generated `@Type@N` names normalised, collisions numbered), plus every stored config field outside the merged maps, equals the Normal one. **Pools (review round 1, #2):** each `BulletPool` is fingerprinted as its sorted set of distinct `(bullet_scene path, HitBox.damage)` over its pooled children, and the walk does not descend into a pool, so a pool that grows at Hard (t4 on) never changes the fingerprint. |
| `test_the_fingerprint_sees_a_change` (boundary) | two Normal spawns of one scene: equal; after changing one's `Health.max_health` and one untagged config field, they differ on exactly those keys. |
| `test_no_production_map_tags_a_forbidden_field` | `FORBIDDEN_FIELDS`, one const in this file transcribed verbatim from the epic's *For every task* list (`max_health` … `salvo_gap`, 31 patterns), matched by one `_forbidden_hits(fields)` (`String.match()`, whole name) that this row and the boundary row share (review round 1, #4). Every `.gd` outside `addons/`, `tests/`, `.godot/` whose text declares a `DIFFICULTY_` constant: its merged levers / values keys hit no forbidden pattern and `map_issues()` is empty. Vacuity guard: the same scanner pointed at `tests/fixtures/difficulty/` finds the three fixture configs. |
| `test_forbidden_patterns_boundaries` (boundary) | synthetic maps tagging `max_health`, `aimed_speed`, `rear_engage_seconds`, `mine_warning` each fail; `pulse_lock_seconds`, `turn_rate`, `beam_track_rate` pass. |

## Risks

1. **The seam is on every enemy's path** (epic risk 7). Mitigation: Normal returns before touching a map; the existing suite (incl.
   `test_config_instance_isolation.gd`) is the Normal characterisation and must stay green unedited.
2. **Duck-typed follower check** (epic risk 6): the real-`RouteFollower` row fails if `finish_route` is renamed.
3. **Shipped capture wrong for a `.tscn`-assigned config**: the variant-capture row distinguishes a correct capture (1.6) from a capture
   of the script default (2.0).
4. **Fingerprint flakiness**: an enemy writing rng-drawn values into its config or health in `_ready()` would make Normal and Hard
   differ; if one appears, it is fingerprinted from a seeded spawn, never dropped from the sweep.
5. **Gate time**: the sweep is ≈ 0.25 s (probed) plus the seam rows; allotment 2.0 s.

## Out of scope

Family maps (t4-t8), pool resizes in real families (t4-t6), mount / rocket tuning through `apply_to_object` (t6-t7), `DIRECTOR` / `COMMS`
(t9), `WaveManager.difficulty` stamping (t10a), the coverage / pool / inequality evaluation sweeps (t13).
