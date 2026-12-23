VERDICT: APPROVED

## Round 1

The seam, its ordering, the merge, the arithmetic of the six rules and the test table are sound. I checked them against the code and
with probes in Godot 4.6.3. One spec gap would make a planned row fail on an engine error, so this is CHANGES_REQUESTED. The fix is
small. The other findings are minor.

### Findings

1. **Blocking: the applier is not type-safe against the broken fixture it is tested on.**
   - **What breaks.** In Godot 4.6 the `==` operator between mismatched types is a SCRIPT ERROR, not `false`. I probed it:
     `false == 0` gives `Invalid operands 'bool' and 'int' in operator '=='`, and `1.5 == "x"` gives the same for float / String.
   - **Where the plan hits it.** Several rules as written hit such an error on defects that `map_issues()` reports and
     `difficulty_broken_map_config.gd` is meant to plant ("every defect `map_issues()` reports"):
     - Rule 2 compares the shipped value with the Normal entry by `==` / `is_equal_approx`. A values entry whose type does not fit the
       field (a bool field with int entries, a String entry) errors.
     - Rule 5's `max` / `min` with a non-numeric floor or ceiling bound errors.
     - `values[f][level]` on an entry that is not an Array errors.
     - `merged_maps()` iterating a matching constant that is not a Dictionary does not error, but it misbehaves: `for k in 5` iterates
       0..4. Those keys become fields "0".."4", which then raise unexpected "missing field" push_errors.
   - **Effect on the rows.** `test_broken_map_push_errors_at_runtime` runs `apply()` at Hard on that config and expects only rule-6
     push_errors. GUT fails a test on any engine error or unconsumed push_error (`addons/gut/gut_config.gd:57`:
     `failure_error_types = ["engine", "gut", "push_error"]`), so the row fails as specified. The same gap also means "a clean
     `map_issues()` means an apply that never errors" is the only protection production has.
   - **Fix.** Extend rule 6 into an explicit runtime guard list:
     - `merged_maps()` silently skips a matching constant that is not a Dictionary.
     - `_apply` checks types before every comparison or arithmetic step:
       - a values entry must be an `Array` of 4 whose Normal entry's `typeof` fits the declared type (bool↔bool, int↔int,
         float↔int/float), else push_error and skip the field;
       - a non-numeric floor or ceiling bound is a push_error and that bound is ignored.
     - `map_issues()` compares a min/max pair's bounds only when both are numeric.
     - In the plan, list which planted defects push_error at runtime and which are silently ignored. Assert that exact number with
       `assert_push_error_count(n)` plus one `assert_push_error(text)` per expected line.

2. **Minor: the identity fingerprint is not robust to pools growing.**
   - **What happens.** The fingerprint reads "every descendant `HitBox` (damage)". That includes every pooled bullet: the children
     `BulletPool._prewarm()` builds (`global/components/bullet_pool.gd:86-95`), auto-named `@EnemyBullet@N`. From t4 on, pools grow at
     Hard / Very Hard by design (epic §2.16: "no `BulletPool` smaller than at Normal"). An implementation that keys bullets by
     normalised name plus an index would then report a key-set difference, and t4 would have to rewrite the t3 sweep.
   - **Fix.** Fingerprint each `BulletPool` as its set of distinct `(bullet_scene path, HitBox.damage)` values. Do not fingerprint per
     bullet instance, and say so in the plan.

3. **Minor: variant scene plus a manual `ShipConfig.privatise()` loses rule 1.**
   - **The pattern.** `tests/integration/test_hijack_pulse.gd:152` (`_spawn_into`) and `test_enemy_dual_mode.gd:1509` call
     `ShipConfig.privatise(hacker)` on the Disruptor scene before `add_child()`, then write fields.
   - **What the seam does with it.** The new private copy is unsaved and differs from `_own_config`, so `_shipped_config` becomes null
     and the copy's current values serve as shipped. At a non-Normal level those pre-`add_child()` writes then get scaled instead of
     surviving. This is harmless at Normal, but t6's Disruptor rows at Hard will meet it.
   - **Fix.** Add a public `BaseEnemy.privatise_config()` (the same body as `_privatise_config()`). Document in the seam's doc comment
     and in `tests/README.md` that a test writing fields on one of the four variant scenes calls it instead of
     `ShipConfig.privatise(enemy)`. At minimum, record the caveat.

4. **Minor: the forbidden-pattern list has no fixed home.**
   - **What is missing.** `test_no_production_map_tags_a_forbidden_field` "hits no forbidden pattern", but the plan never says where the
     list lives or that it is complete.
   - **Fix.** Make it one const, transcribed verbatim from the epic's "For every task" list (all patterns, `aimed_gap` …
     `salvo_gap` included). Put it in `test_difficulty_identity.gd`, or in `EnemyDifficulty` if t13 is to reuse it. The production
     sweep and the boundary row must share the matcher.

5. **Minor: the broken-map boundary proves only six of the validator's checks.**
   - **What is missing.** `test_broken_map_is_reported` asserts six reported defects, but `map_issues()` has about 15 checks
     (non-Dictionary constant, duplicate tag, accuracy on a non-float, a field in both kinds, values entry type, bound type, pair
     category, pair floors, pair ceilings, …). A check that never fires would quietly pass a bad family map in t4-t8.
   - **Fix.** Plant one defect per check. Assert one reported line per planted defect, and pin the count.

6. **Minor: one row has no assertion.** `test_normal_apply_returns_before_reading_maps` relies on GUT failing on a push_error. Add
   `assert_push_error_count(0)`, and assert that the broken config's lever values are unchanged after both calls.

7. **Minor, optional: add a "Normal override under a Hard global" case.** Add `difficulty_override = NORMAL` under a global Hard to
   the override row: the entity stays Normal, the hook is not called and `difficulty_level()` is NORMAL. That is t10a's stamping
   case (a mission fixed at Normal while the settings say Hard), and it costs one spawn.

### Checked and found correct (no finding)

**Ordering.** A probe with an instantiated scene in Godot 4.6.3 confirmed it:
- `_init()` sees the script-default `config`, and the `.tscn` `config = ExtResource(...)` is applied after it.
- `difficulty_override` written after `instantiate()` is visible at `_enter_tree()`.
- At the root's `_enter_tree()` its children exist, and none has run `_enter_tree()` or `_ready()`.
- So `_on_difficulty_applied` can still resize a `BulletPool`, which allocates in `_ready()` (`bullet_pool.gd:72-74`).

**The four variant scenes.** `hacker_disruptor.tscn:60` and `heavy_emplacement` / `pulsed_jammer` / `sector_jammer.tscn:56` are the
only enemy scenes that assign `config`. `sector_hub.tscn`'s assignments are planets.

**Blast radius.**
- No production `BaseEnemy` subclass overrides `_init` or `_enter_tree`.
- `fixture_counting_enemy.gd` overrides `_init` without `super()`, which the `_enter_tree()` capture still covers.
- None of the new member names collides with anything in the project.
- Only `route_follower.gd:135` defines `finish_route`.
- The callers of `privatise` are `AllyFighter`, `ScoreTracker` and the two tests above. `privatise` is unchanged.
- `base_enemy.gd` does not name `RouteFollower`.
- No map is declared on `ShipConfig`.
- Nothing is written at NORMAL.
- The seam adds no velocity / rotation writes (checked against `test_enemy_mover_single_writer.gd`'s patterns).

**Probes.**
- A static `Dictionary` cache keyed by `Script` objects does not leak at exit, even when the key script names the cache's class.
- A self-`load()` / `preload()` static `Callable` in a helper does not leak either.
- `Callable(script, &"static")` has `is_custom()` false.

**Arithmetic.**
- Every expected number in the seam table is right: factors, accuracy, ints 7/4/4 and 1, floors 0.25 / 0.255 / 0.2 / 0.1 / 1.8 /
  0.5, ceilings 1.1 / 1.5, `flank_wait` 0.85, `sub_hold` 1.6, variant 1.6, substitute 2.4, pool sizes 4 / 4 / 5 / 5.
- The int round-then-clamp rule with a ceil'd floor and a floor'd ceiling keeps both bounds on the shipped side.
- Min/max order is preserved under ordered bounds.

**Tests and gate.**
- The real-`RouteFollower` row works with a finite `origin_override`: the base actions are found through `script_for_script()`, and
  the follower's `await actor.ready` resolves inside the same `add_child()`, so no coroutine is left behind.
- The pool row is a genuine ordering test.
- The variant-capture and unsaved-substitute rows distinguish a correct capture from a stale one.
- 28 enemy scenes match the sweep shape.
- The 2.0 s allotment is realistic.
- The fixtures need no `class_name`, and they stay outside every `assault/` roster sweep.

## Round 2

Revision 2 answers all seven round-1 findings. I re-checked each against the code and GUT 9.7.1, and looked for anything the
changes newly break. Two minor issues remain. Neither changes the design, so they can be fixed while implementing.

### Round-1 findings re-checked

- **#1 (was blocking): resolved.**
  - Rule 1 now compares only values of the same `typeof`, and rule 2 compares only after the type guards. This avoids the 4.6
    `Invalid operands` script error I probed in round 1.
  - Every defect that could otherwise raise a script error now has an explicit outcome in the rule-6 table: a push_error and a
    skip, or a silent skip in `merged_maps()`.
  - I traced the 17-row broken fixture against the `map_issues()` phrase rules:
    - Each row yields exactly one line. A missing / unsupported field stops further lines, and differing pair categories stop the
      bound comparison.
    - Row 16 is unordered against the −∞ default for cooldown. Row 17's floors are −∞ on both sides, so it gives no extra line.
  - The ten push_error rows are 3-10, 13 and 14, which matches the pinned count of 10.
  - `ok_period` 0.8, `ok_lead` 1.2 and `clean_period` 0.8 are right.
  - `assert_push_error_count(10)` counts handled errors too (`addons/gut/test.gd:2232-2244`), so asserting every error by text first
    and then the count is valid.
- **#2: resolved.** Each pool is a sorted set of distinct (scene, damage) pairs, and the walk does not descend into it. That also
  covers pools built in `_ready()` (`CoreRingPool`, the mount pools from `TurretMountBuilder`). The numbered collisions outside pools
  are deterministic across levels.
- **#3: resolved.** `privatise_config()` collides with no name in the project. I traced both new rows:
  - The variant fixture, then `privatise_config()`, then a write of 5.0: rule 1 sees 5.0 against the variant's 2.0, so 5.0 survives.
  - The control (the recorded caveat): `ShipConfig.privatise(e)` makes a copy that differs from `_own_config`, so shipped is the
    copy's own values and the result is 5.0 × 0.8 = 4.0.
  - The caveat is recorded where it will be found.
- **#4: resolved.** `FORBIDDEN_FIELDS` has the epic's 31 patterns (I counted them), and the sweep and the boundary row share one
  matcher.
- **#5: resolved.** There is now one planted defect per check, with 17 lines pinned.
- **#6: resolved.** The row now has `assert_push_error_count(0)` and asserts the fields are unchanged.
- **#7: resolved.** `test_normal_override_under_a_hard_global` is added.

### New findings

8. **Minor: one field name is a substring of another, which breaks the text asserts.**
   - **The collision.** In the §3 broken fixture, `flag` (row 4) is a substring of `flag_values` (row 10).
   - **Why it fails.** GUT's `assert_push_error(text)` consumes the first *unhandled* error containing `text`
     (`addons/gut/test.gd:2258-2263`). Rule 2 (values) runs first, so the `flag_values` error comes out first, and
     `assert_push_error("flag")` consumes it. `assert_push_error("flag_values")` then fails, and the real `flag` error stays unhandled.
   - **Fix.** Rename row 4's field to one that is not a substring of any other planted name (e.g. `bool_lever`). Alternatively, assert
     a delimited token the message always contains (e.g. `"'flag'"`). Apply the same rule to every planted name.

9. **Minor: row 2 can be order-dependent.** Its "tuned once" value depends on which constant wins if `DIFFICULTY_LEVERS` and
   `DIFFICULTY_LEVERS_DUP` give `dup_field` different categories. The iteration order of `get_script_constant_map()` within one
   script is not something to rely on. Fix: give `dup_field` the same category in both constants (e.g. cooldown, so 1.0 becomes 0.8).

Nothing else in revision 2 breaks the round-1 checks: ordering, blast radius, no write at NORMAL, `ShipConfig.privatise()`
unchanged, no `RouteFollower` name in `base_enemy.gd`, and the 2.0 s gate.
