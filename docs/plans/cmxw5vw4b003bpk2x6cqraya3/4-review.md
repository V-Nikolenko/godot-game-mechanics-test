VERDICT: CHANGES_REQUESTED

Review of `3-plan.md` (t14) against epic §2.5 / §2.15 and the code as it stands. The design is right and close to what the epic asks
for. It follows the sniper precedent (`sniper_route_actions.gd`), goes through the roots' existing seams (`Bomber.drop`,
`MineLayer.drop_mine`, `MissileCorvette.fire`) and reinvents nothing. Its claims about follower timing hold. Three things must
change before implementation (findings 1-3), and two test-plan gaps should be closed (4-5). The rest are minor.

## Required

1. **`lay` silently switches variant when a pool runs dry, and the plan says the opposite.**
   `mine_layer.gd` `drop_mine()` (the `if mine == null and variant != PROXIMITY: mine = _acquire(PROXIMITY, at)` branch) falls back
   to the PROXIMITY pool when the requested variant's pool is absent or exhausted. `mine_layer.tscn:125-146` sizes the pools at
   Proximity 20, Chain 6, Pulse 5 and Homing 5. The plan's default `count` is `config.mines_per_pass` = 6, so a default
   `lay(PULSE)` or `lay(HOMING)` drops 5 mines of that variant and then 1 PROXIMITY mine. The same happens to a second CHAIN cue
   within the 9 s mine life. The plan's Risks section says "`drop()` / `drop_mine()` return null and the slot is skipped", which is
   wrong for `drop_mine()`. The test row "the requested variant" will either fail or only pass at a count that hides the problem.
   The plan must state what `lay` does here and gate it. Options:
   - (a) skip the slot when the variant's own pool is dry. Check the pool before calling `drop_mine()`, which keeps the root
     unchanged.
   - (b) accept the fallback, document it in the action doc and ENEMY.md, and add a boundary row showing that the 6th default PULSE
     mine is PROXIMITY.

   Either option is fine, but the plan has to say which one and test it. The `ordnance_tail` is unaffected, because PROXIMITY gets
   the same `assault_mine_life`.

2. **The mine `ordnance_tail` formula still under-reports, and this is the case the plan's own deviation exists to fix.**
   - `enemy_mine.gd` `chain_trigger()` (around line 200) accepts a chain while the mine is **warning**: it checks only `_done`,
     `_fizzling`, `_chained` and `_launched`. Its `_update_trigger()` override (around line 249) then replaces the warning with the
     chain clock.
   - So a mine set off at `life - eps` warns for almost `warning`, gets chained just before it would blast, and goes off `d` later.
     Its worst end is `life + warning + d`, not `life + max(warning, fizzle, chain)`.
   - `d` is the *propagating* mine's `chain_delay` (`_propagate_chain()`: `other.chain_trigger(chain_delay)`, with `chain_delay`
     taken from the CHAIN mine doing the propagating), not the chained mine's own. `_chain_neighbours()` matches any mine with a
     `chain_trigger` method, so a Mine Layer's CHAIN mine can chain a **Bomber's** PROXIMITY mine (`mine.tscn` is an `EnemyMine`).
   - Shipped numbers: the bomber's `mines` tail is 8.30 against a true 8.45, and `lay` is 9.30 against 9.45 (backstops 10 / 40).
   - Use `min(life + max(fizzle_time, warning + D), backstop)`, with `D` = the largest `chain_delay` authored by any chain-capable
     variant scene (today `chain_mine.tscn:23`, 0.2).
   - The uncommitted `EnemyMineScenes.tail_of()` already in the working tree (`enemy_mine_scenes.gd`) has the plan's formula and
     reads the variant's own `chain_delay`, so it needs the same fix. Update the DECISIONS line to match.
   - A fizzling mine ignores chains (`chain_trigger()` returns early on `_fizzling`), so `fizzle_time` stays as its own term.

3. **The `gravity_bomb(speed)` parameter breaks the lifetime sweep that §2.15 says to update.**
   - `test_enemy_bullet_lifetime.gd:306-311` asserts `max_distance / slowest fired speed <= max_time`. §2.15 says to make that row
     "read the route action's speed".
   - The plan makes the row read only the default (`gravity_bomb_speed`) while the action accepts any speed. The plan itself says a
     value below 112.5 px/s ends the bomb on its clock (the row's own synthetic boundary at :380 shows 100 px/s fails). The row
     would then pass for a build that lets a layout fire a bomb it calls invalid.
   - Make the action clamp, or refuse, `speed` below `max_distance / max_time` of `gravity_bomb.tscn`'s `ProjectileLifetime` (read
     through `get_state()`, so no new tuning number), and have the row assert against that floor.
   - The alternative is to drop the `speed` parameter. The spec names it, so clamping is the better choice.

## Should fix (test plan)

4. **The tail rows are tautological.** "Each tail recomputed in the test from the scenes / configs by the formulas above" passes
   with whatever formula the code uses, including the one in finding 2. Add two things:
   - (a) Literal pins of the shipped results: `mines` 8.45 (after finding 2), `gravity_bomb` 16, `pursuit_bomb` 10, `lay` 9.45,
     `salvo` 7 (WARHEAD `delayed_warhead.tscn:40`; CLUSTER max(4, 2 + 1.2)).
   - (b) At least one behavioural row: a hand-ticked dropped mine set off on the last tick before its life, and one chained while
     warning, each emitting `expired` no later than the action's `ordnance_tail` after the drop.

   This is the "cannot fail" check the brief asks for.

5. **The moved real-physics corvette row loses an assertion.** The deleted `test_missile_corvette.gd:298-347` row also asserted
   `launch_velocity()` ≈ (0, 330) on the rail (:343-346). The plan keeps the observed velocity specifically because "a route writes
   the position too" (`missile_corvette.gd` `_on_physics_frame` / `_observe_motion`), and that route path is exactly what is new.
   Keep that assertion in the moved 16× row.

## Minor

6. **No editor-safe reader for the bombs' tails.** `describe()` must read `gravity_bomb.tscn` and `pursuit_bomb.tscn`
   `ProjectileLifetime.max_time` (16 / 10, at `:49` / `:53`) without instantiating. `EnemyOrdnanceScenes`
   (`enemy_ordnance_scenes.gd`) has only `scene_for` and `pool_size_for`, with no `export_of`. Name the helper in the plan. The
   simplest option mirrors `EnemyMineScenes.export_of(…, node_path)`, or factors that loop into one shared static so a third copy is
   not added.

7. **`describe()` durations cover only the default parameters.** Lint L6 (`layout_lint.gd:296-310`) sweeps `[at, at + duration]`
   with the described duration, so overriding `count`, `spacing`, `interval`, `gap` or `telegraph` with a longer value escapes it.
   L8 is unaffected because the tail runs from the ship's end. Runtime is still fair, since nothing fires out of view. State this
   in the action docs, as `sniper_route_actions.gd:9-12` does.

8. **Test parameters must fit the pools.** DumbPool is 3, GravityBomb 4, Mine 10 (`missile_corvette.tscn:133`,
   `bomber.tscn:119/125`). The `count` rows and the determinism and real-physics rows have to stay within one pool's capacity, or
   they will read pool refusals as action bugs.
   - A HOMING mine creeps toward a player inside `notice_radius` 260 (`enemy_mine.gd` `_creep`), so "rest where dropped" holds only
     for the static variants, or with the player out of reach. Write the row that way.
   - The 0.22 s gap and 0.7 s telegraph are not multiples of 1/64. "Exactly" has to mean "the first tick with
     `t - target >= -1e-6`", measured from the cue's start rather than chained gap to gap.

## Checked and correct

9. **Follower timing.** Confirmed in `route_follower.gd:179-206` / `:259-276` / `:132-150` / `:210-225`:
   - cues fire and then actions tick on the same tick (`_fire_cues()` before `tick`), so offset 0 lands on the cue tick;
   - `cancel()` runs on `finish_route`, on `tree_exiting` and once per EMP window;
   - there is no action tick in exit mode.

   The hatch plan (eased in `tick()`, snapped closed in `cancel()`) is therefore sound. The corvette's per-tick observation is also
   right on a route: `physics_frame` is emitted before node physics, so one move is one tick.

10. **Sanctioned edits and deleted `_process` callers.**
    - A repo-wide grep for `rail_bomb|rail_mine|rail_rocket|RAIL_AIM_RANGE|_rail_clock` and for `._process(` on these three
      families finds exactly the rows the plan names:
      - `test_bomber.gd:122,150,159`;
      - `test_missile_corvette.gd:159,233,249,298`;
      - `test_mine_layer.gd:257-297`;
      - `test_enemy_bullet_lifetime.gd:310,387`.
    - `test_enemy_rockets.gd`, `test_enemy_emp.gd` and `test_enemy_rounds.gd` have none, so no parse-error trap is missed.
    - The rail rows run in `HARNESS.open_space()`, but §2.15 names them explicitly, so deleting them is sanctioned.
    - `test_missile_corvette.gd:1024` (suspend darkens the tubes) needs no edit and stays green.
    - `test_mine_layer.gd:1259` reads only `on_suspended()` and stays.
    - Only `missile_corvette_config.tres:36` sets a `rail_*` field.

11. **Seams and conventions.** Mines dropped at speed 0 really do rest where dropped:
    - `Bomber.drop()` launches at `global_position`, and `_move_mine` multiplies by `_launch_speed` 0;
    - `MineLayer.drop_mine()` at `dist == 0` gives direction ZERO and speed 0.

    The nose (`rotation + sprite_forward_angle_of`) matches the follower's `_face()`. `pursuit_lead` is the spec's 0.6. The
    rocket tails are correct, because `ProjectileLifetime` keeps running while a warhead is triggered (`enemy_rocket.gd` `_tick` /
    `_mark_done`). Nothing draws from an RNG, and no `uid://` or new config field appears.

Note: implementation has already begun in the working tree (`bomber_route_actions.gd` is untracked, and `enemy_mine_scenes.gd`,
`bomber_config.gd` and `missile_corvette.gd` are modified). Findings 2 and 3 apply to that code as written.

## Round 2

VERDICT: APPROVED

Round 2 review of `3-plan.md` against epic §2.5 / §2.15 and the code. All eight round-1 findings are resolved. I checked each
fix against the scenes, configs and engine code rather than the plan's own wording. What remains is minor and can be fixed
during implementation (notes A-E).

### Round-1 findings: resolution

1. **Pool fallback: resolved (option b).**
   - Plan :39-42 and Risks :140 now say what happens: `drop_mine()` falls back to PROXIMITY, and the slot is skipped only when
     that pool is dry too.
   - This matches `mine_layer.gd:67-73`, `BulletPool.acquire()` returning null when empty (`global/components/bullet_pool.gd:84-90`)
     and the pool sizes in `mine_layer.tscn:128/134/140/146` (20 / 6 / 5 / 5).
   - The boundary row at :123 (a default `lay(PULSE)` gives 5 PULSE + 1 PROXIMITY) gates it. `mines_per_pass` 6 and
     `mine_step / lay_speed` 100 / 170 are the script defaults, because `mine_layer_config.tres` overrides neither.
   - The tail is unaffected. `mine.tscn` is the ProximityPool's scene (`mine_layer.tscn` `11_ml`), with warning 0.25 at :23 and
     backstop 10 at :51, so its tail is min(9 + 0.45, 10) = 9.45, the same as the other variants.

2. **Mine tail: resolved, and the numbers are right.**
   - Formula at plan :59-64: `min(life + max(fizzle, warning + D), backstop)`.
   - The cases it covers, checked in the code:
     - `chain_trigger()` (`enemy_mine.gd:200-205`) accepts a chain while the mine is warning.
     - `_update_trigger()` (:249-254) then runs the chain clock in place of the warning.
     - A fizzling mine is refused (:201).
     - Base fizzle and warning logic: `enemy_ordnance.gd:226-252`.
   - D = 0.2 is the only authored `chain_delay` (`chain_mine.tscn:23`). Nothing writes `chain_delay` at runtime; I grepped every
     `.gd`, `.tscn` and `.tres`.
   - Shipped tails:
     - Bomber: life 8, `mine_warning` 0.25 (`bomber_config.gd:105-106`), fizzle default 0.3 (`enemy_ordnance.gd:61`), backstop 10.
       That gives 8.45.
     - Layer: 9.0 (`mine_layer_config.gd:30`), with warning 0.25 in every variant scene and backstops 10 / 40 / 40 / 40. That
       gives 9.45.
   - With tick quantisation, the worst real end is about life + 0.42. That is below the bound.
   - The working-tree `EnemyMineScenes.tail_of()` / `max_chain_delay()` (`enemy_mine_scenes.gd`, diff) now implements this.

3. **Gravity-bomb speed: resolved.**
   - The clamp to `max_distance / max_time` comes from `gravity_bomb.tscn:49-50` (16, 1800), giving 112.5, read through
     `get_state()` (plan :25-27).
   - The lifetime row reads min(`gravity_bomb_speed`, floor) (plan :133), which is now the true slowest fired speed. The brain
     fires at `gravity_bomb_speed` (`bomber_brain.gd:837`) and the route fires at max(param, floor).
   - The floor term passes by construction. The term that can fail is the config speed (the existing synthetic 100 px/s row at
     `test_enemy_bullet_lifetime.gd:380` shows this). The clamp itself is gated by the new row at plan :124. That combination is
     sound.

4. **Tail tests: resolved.**
   - Plan :102-105 adds literal pins: 8.45 / 16 / 10 / 9.45 / 7.
   - I checked 7 against `delayed_warhead.tscn:40` (7.0) and the CLUSTER max(4, 2 + 1.2) (`cluster_rocket.tscn:38,41`,
     `submunition.tscn:37`).
   - Plan :104-105 also adds a behavioural row: set off on the last tick, then chained while warning.
   - The draft `test_a_mines_tail_bounds_its_real_end` asserts `chained > life + warning`, so it would have caught the round-1
     formula.

5. **Real-physics corvette row: resolved.** The `launch_velocity() ≈ (0, 330)` assertion is kept at plan :126. The observation
   path is unchanged in the working-tree `missile_corvette.gd` (only comments and the `_process` clock are removed).

6. **Editor-safe reader: resolved.** `EnemyOrdnanceScenes.export_of(scene, property, fallback, node_path)` is named at plan :70.

7. **Default-param durations: resolved.** Stated at plan :72-74, and each action's doc comment says it too.

8. **Pool fit, HOMING and tick exactness: mostly resolved.**
   - Test counts stay inside the pools (:140). Pool sizes checked: `bomber.tscn:119/125/131` 4/10/4 and `missile_corvette.tscn:133/139/145/151`
     3/6/3/4.
   - The HOMING caveat is in :111-112, though the sentence is garbled (note C).
   - The lay row uses "first tick at or after". The corvette row (:114) still says "exactly" (note C).

### Notes (fix during implementation; none blocks)

A. **A fast `gravity_bomb(speed)` can pass a stationary player.**
   - The reach floor is `gravity_release_lead` 120 (plan :28-30, working tree `bomber_route_actions.gd:92`).
   - `bomber_config.gd:66-69` says that lead must be at least `trigger_radius + speed × gravity_bomb_arm_delay`, which is 116 at the
     config's 120 px/s. Otherwise the bomb arms with a stationary player already inside its radius and goes off past them.
   - The bomb keeps moving through its 1.0 s fuse (`enemy_ordnance.gd:173-178` moves before `_update_trigger`).
   - So a cue at 300 px/s needs a floor of 80 + 90 = 170, and the 120 floor is too short.
   - Fix: make the floor `max(gravity_release_lead, trigger_radius + speed × gravity_bomb_arm_delay)`. This is bit-identical at
     the default speed. If you choose not to, document it on the action.

B. **`lay` ignores the brain's live-mine cap, and the plan does not say so.**
   - The cap is `assault_max_live_mines` 8 (`mine_layer_config.gd:36`).
   - The working-tree doc comment states it ("The live-mine cap of the brain is not applied"), but the plan and the ENEMY.md
     update list do not.
   - Add one line to ENEMY.md / DECISIONS so the cap's gates and docs do not read as covering route layers.

C. **Test-plan wording.**
   - :114 "rockets at telegraph + i·gap exactly" should read "the first tick with t − (telegraph + i·gap) ≥ −1e-6, measured from
     the cue". 0.7 and 0.22 are not multiples of 1/64. The draft code already does this.
   - :111-112 should say plainly that the resting check covers PROXIMITY / CHAIN / PULSE (or HOMING with the player beyond its
     notice radius).

D. **Duplicated scene reader.** `EnemyOrdnanceScenes.export_of` is a third copy of the `get_state()` loop, after
   `EnemyMineScenes.export_of` and `EnemyRocketScenes.export_of`. That is acceptable. Factoring it into one shared static is
   optional.

E. **At exactly the 112.5 px/s floor the clock ends the bomb, not the distance cap.**
   - At that speed, distance and clock reach their caps on the same tick. `projectile_lifetime.gd` checks `max_time` (:76) before
     `max_distance` (:79), so the clock ends the bomb.
   - This is harmless, because the tail is `max_time` either way. But the wording "the distance cap, not the clock, still ends
     every bomb" (plan :26-27) is strictly "no later than the clock".

### Checked and correct (new in round 2)

- **Rocket tail 7:** the WARHEAD's 7 s dominates the others (DUMB 4, PURSUIT 6, CLUSTER 4 / 3.2).
- **Salvo:** described duration 0.7 + 2 × 0.22 = 1.14 (`missile_corvette_config.tres:23-26`). `salvo_size()` is
  `warhead_salvo_count` or `salvo_count` (`missile_corvette_brain.gd:221-222`). The WARHEAD `± warhead_offset` matches the brain's
  pair rule (:459-460), with a deterministic "across".
- **Follower behaviour:**
  - Actions are ticked every route tick, idle or not (`route_follower.gd:201-202`), so the hatch's idle easing works.
  - `cancel()` runs at the start of an EMP window (:214-217) and on `tree_exiting` (:234).
  - No cue fires or action ticks in exit mode (:185-190), so nothing is released after the route's end.
  - Measuring every mine tail from its drop is therefore a conservative bound for L8 (`layout_lint.gd` `_copies`).
- **Remaining `rail_*` references:** outside the plans, they are exactly the docs the plan's step 4 lists (three ENEMY.md files,
  `docs/enemy-roster.md`, `assault.md:675`) and the sanctioned test rows. No other code reads them.
