VERDICT: CHANGES_REQUESTED

# Review round 1 — t8 Layout lint (task plan `3-plan.md`, context `1-context.md`)

The plan covers every acceptance item. Its runtime mirrors are mostly right. I checked these against the code:
- copy expansion is formation slot × train × mirror, with the names `_t<k>` and `_m` (`wave_manager.gd:221-279`);
- the end rule's hull and overrun (`route_follower.gd:142-160, 377-393`);
- the projectile rect, (−164, −444)…(1444, 1164) (`arena_camera.gd:42-52, 127-130`);
- `lethal_window()` and the wall rays (`laser_ray.gd:207-210, 280-285`; `laser_wall.tscn:7-86`);
- the carrier hull of 176 × 280 (`carrier.tscn:36-37, 94-95`);
- the legacy peaks and multipliers. Fighters are 10/10/8 × `_ALL_ALIVE_RATIO` 2.0 (`test_level1_fighter_spawns.gd:161-165, 467`). Specialists are 5/3/4 × `_COUNT_RATIO` 2.5 (`test_level1_specialist_spawns.gd:103-107, 318`). Drones are 14/6/5 × `_C3_ALL_RATIO` 2.5 (`test_level1_drone_spawns.gd:177-181, 358`). Heavies are `_LEGACY_PEAK_HEAVIES` {deep_space 1, cloud_descent 3} plus the one `EXPECTED_PH10_CARRIER` (`test_level1_heavy_spawns.gd:45-48, 489-491`).

The L8 overrun "five pans bound it" argument is also sound. The exit time is min(f(x), g(y)) with each term depending on one axis, so its maximum over the box is at a corner. The "misses the union" shortcut is safe too, because the union is wider than the pan range on both axes.

Four findings block approval: one geometry error, one cross-task trap, one missed contract and one hang risk. The rest are should-fix or minor.

## Blocking

**B1. L2's "worst over P" with five sample pans is unsound for WORLD / WORLD_X_VIEW_Y** (`3-plan.md:50`, `:66`; it inherits §2.9's "the corners bound it", epic `3-plan.md:526-528`).
- The L2 separation at pan p is max(gap_x(p.x), gap_y(p.y)). The worst case is the *minimum* of that over the box, and that minimum can sit at an edge midpoint, which none of the five pans sample.
- Counterexample, WORLD spawn with point 0 at (−20, 360) and a zero-size hull (the fixture enemy has no root shape, `fixture_enemy.tscn`):
  - pans (±100, −380): 20 px below the view;
  - pans (±100, +380): 20 px above it;
  - pan (0, 0): 20 px left of it;
  - so all five pass with the 16 px margin.
  - At pan (−100, 0) the view is x −100…1180, y 0…720, and the ship appears **80 px inside it**.
- The exact rule is also the simpler one. A hull grown by the margin misses every view over the box exactly when it misses their union, because the union of views over a box is a box. So test L2 against:
  - for WORLD: the union rect `Rect2(−100, −380, 1480, 1480)`;
  - for WORLD_X_VIEW_Y in its route frame (views at `(p.x, 0)`): `Rect2(−100, 0, 1480, 720)`.
- Add an L2 row for the (−20, 360) WORLD spawn, which must give an error. Add a WORLD_X_VIEW_Y pair: y −200 clean, and x −20 with y 360 an error.
- Record the correction to §2.9's corner claim in DECISIONS.

**B2. The `level_1_budget.tres` row will break the gate in t20b** (`3-plan.md:92-93`, `:131`).
- The row recomputes the ceilings by loading the constant maps of `test_level1_{fighter,specialist,drone,heavy}_spawns.gd`.
- §2.21.2 item 2 (epic `3-plan.md:887-889`) deletes exactly those four files in t20b. Nothing sanctions t20b to edit `test_layout_lint.gd`, so t20b's deletion turns this row red.
- Freeze the twelve legacy numbers and three ratios as literal constants in `test_layout_lint.gd`, each with a comment naming its source line. If a live cross-check is wanted, guard it with `ResourceLoader.exists()` on each test file and keep it on top of the literals, not in their place.

**B3. L4 checks only a param literally named `route`. The approved tender action names its launch paths `route_a` / `route_b`.**
- §2.17 (epic `3-plan.md:747-752`) defines `LaserTenderRouteActions.launch_pair(route_a, route_b, …)` and says "a missing name refuses the start (lint L4 catches it in the editor)". The plan's L4 (`3-plan.md:68`) would not catch it.
- Define `LayoutLint.ROUTE_PARAMS` (`route`, `route_a`, `route_b`) next to `NAME_PARAMS`, and add one L4 row for it.
- L11 has the same contract gap (`3-plan.md:75`): it does not say what *form* a `partner` / `target` value takes. `WaveManager.live_spawn()` keys on the full copy name `<section>/<wave>/<spawn>[_t<k>][_m]` (`wave_manager.gd:255-275, 348-356`).
- t15 and t16 will code against whatever L11 accepts, so the plan must state that form, or state the relative form and how it resolves.

**B4. The sweeping rules can run effectively forever on a route that L1 already rejects.**
- `RouteTimeline` clamps `speed` to `maxf(speed, 0.001)` (`route_timeline.gd:186`). A 1000 px route with speed 0 therefore has a total of about 10⁶ s.
- L9 sweeps "every `sweep_step` over the copy's life". A `loop` wall ray's window "never ends" (`3-plan.md:73`), so a single such copy costs about 6×10⁷ samples. That hangs the gate row, and in t9 it freezes the editor dock on every redraw.
- Fixes:
  - skip L6, L8 (a), L9, L10 and L12's lifetime for a copy with an L1 error, or clamp its life to `max_route_seconds`;
  - sweep L9 only over the overlap of the copy's life and the laser window, and stop at the first hit.
- Add an L1 speed-0 row that has a looping wall event in the same section. This proves the guard works; the gate-time budget is 0.8 s.

## Should fix

**S1. An `ends_route` cue is not reflected in the L8 / L10 lifetime** (`3-plan.md:55-58`, `:72`).
- `finish_route()` ends the route at the cue's time. The overrun then runs from `sample(t)`'s position and heading, at that leg's speed (`route_follower.gd:142-160`), not from point n−1.
- Mid-route, near the centre of the view, that overrun can exceed the time left on the route, so `start + total + overrun(E)` is not an upper bound.
- Use the maximum of the two lifetimes: the natural end, and the cue time plus the overrun from `sample(cue time)`. The action can be refused, in which case the route runs on.

**S2. L11 uniqueness runs on compiled entry names, not on copy names** (`3-plan.md:75`, `:143`).
- A spawn `X` with `mirror` set and a sibling spawn node named `X_m` both register `…/X_m`.
- `live_spawn()` then silently returns whichever registered last (`wave_manager.gd:360-366`).
- Check uniqueness over the expanded copy names within a section, which is the scope `live_spawn()` uses: it is cleared per `load_section()`. Formation slots can stay deferred as written, but log that in DECISIONS.

**S3. Several rows can pass on a lint that always errors; each needs a clean control.**
- **L8 pan-box row** (`3-plan.md:114-116`): add the same route with the timeout raised above 844/120 ≈ 7.03 s, giving no L8 error. Without it, a lint that always errors on that route passes. The route ends in view, so L3 also fires: assert "no L8", not "clean".
- **L2 WORLD row** (`3-plan.md:106-108`): the VIEW_AT_SPAWN control does not exercise the WORLD path. Add WORLD at y ≤ −396 as clean, plus the B1 rows.
- **L13** (`3-plan.md:126`): there is no minefield row. §2.21.2 maps the deadline gate's "EMP-laying minefield `:1225`" row onto L13 (epic `3-plan.md:902`). Add `minefield.tscn` with `initial_props {w_emp: 0.5}` as an error, and the default minefield (`w_emp` 0, `minefield.gd:46`) as clean.

**S4. `level_1_budget.tres` drops legacy "none here" rules.**
- The budget lists only the three sections, and an absent section counts as INF (`3-plan.md:24-25`). The legacy gates also enforce:
  - no heavy in any other section (`test_level1_heavy_spawns.gd:326`, default 0, "checked 5 sections");
  - no fighters in `asteroid_belt` (`test_level1_fighter_spawns.gd:451-454`);
  - no drones in `asteroid_belt` (`test_level1_drone_spawns.gd:475-478`).
- Either add `asteroid_belt` and `station_assault` entries carrying those zeros, or record the drop as a decision.
- Separately, the planet_approach heavies ceiling of 1 differs from §2.9's literal "heavies `_LEGACY_PEAK_HEAVIES`", which gives 0 there. Adding the carrier is right, but it is a deviation and belongs in DECISIONS.

**S5. Pin the duplicated runtime constants.**
- The lint re-states the pan limits, the projectile margin, the beam width and the minimum exit speed. Add one row asserting:
  - `LayoutSection.PAN == Vector2(ArenaCamera.H_LIMIT, ArenaCamera.V_LIMIT)` (`layout_section.gd:8`, `arena_camera.gd:42-43`);
  - the lint's projectile rect equals `ArenaCamera.new().projectile_world_rect()`.
- L8's overrun speed mirrors the runtime, so it should use the follower's `min_exit_speed` (`route_follower.gd:38`), not `budget.min_exit_speed`. The budget value is L3's authoring rule; the two only happen to agree at 120.

## Minor

**M1. `HeavyEmplacement` is not a global class** (`3-plan.md:21`, `:86`). The root script of `heavy_emplacement.tscn` is `defense_turret.gd`, and no file declares `class_name HeavyEmplacement` (checked with grep). The allowlist entry is dead. It is harmless, because `DefenseTurret` covers the scene, but drop it or comment it. The reader row's "HeavyEmplacement → DefenseTurret chain" should read "heavy_emplacement.tscn → DefenseTurret".

**M2. `hull_rect`** should take the first root `CollisionShape2D` *with a non-null shape*, as the runtime's `_body_shape()` does (`route_follower.gd:384-388`). Where an inherited scene state overrides a base node's `shape`, `position` or `scale`, the override wins.

**M3. The `;` source comments in `level_1_budget.tres` are lost on the first editor save.** Godot does not keep comments when it re-saves a resource; CLAUDE.md's MCP note shows a resave strips them. Keep the source table in DECISIONS or `assault.md` as well.

**M4. Record in DECISIONS what L10 does not count:**
- OWN structures. The legacy specialist gate counted the turret group members and the local jammer (CLAUDE.md, Ph8 t19 / Ph9 t14).
- Launched ships. The legacy drone gate counted the carrier's ≤ 4 swarm drones (CLAUDE.md, Ph10 t12).

**M5. Rows that would be cheap to add:** `no_enemy` and `no_points` compile issues surfacing as ERRORs, and an L6 clean control at x 30.

**M6. The t8 implementation has already started before this plan's approval.** The working tree has `lint_issue.gd` (new) and edits to `layout_budget.gd` and `layout_compiler.gd` (`git status`). This does not affect the verdict, but the build must follow the revised plan.

## Round 2

VERDICT: APPROVED

The approval is **conditional** on two build-time amendments, A1 and A2 below. Each is a local fix with a stated replacement and one test row, and neither changes the design, so neither needs another review round. A build that skips them ships a lint that can hang (A1) or under-report L8 / L10 (A2).

What I checked the revised `3-plan.md` against:
- `wave_manager.gd:221-279, 348-366`
- `route_follower.gd:131-147, 176-200, 320`
- `route_timeline.gd:50-67, 185-198`
- `layout_compiler.gd:186-198`, which gives the name form `<section>/<wave>/<spawn>`
- the level-1 director's `asteroid_belt` and `station_assault` builders
- the working-tree `layout_lint.gd`, `layout_budget.gd`, `level_1_budget.tres` and `test_layout_lint.gd`

### Round-1 findings

**B1 — resolved.** L2 now tests the union of views (`3-plan.md:60-65`), and the three rects are right:
- VIEW_AT_SPAWN is (0, 0, 1280, 720).
- WORLD_X_VIEW_Y is (−100, 0, 1480, 720).
- WORLD is (−100, −380, 1480, 1480).

The test rows cover every case asked for: (−20, 360) gives an error, −400 / −390 clean / error, the WORLD_X_VIEW_Y control is clean, and x −60 gives an error. One thing is still missing: the plan does not say that DECISIONS records the correction to §2.9's "the corners bound it" claim. Name it in step 6's DECISIONS entry. This is non-blocking.

**B2 — resolved.**
- The literals are frozen in the test (`3-plan.md:155-157`).
- The cross-check reads the source file's text and is skipped once the file is gone (`test_layout_lint.gd:762-815`).
- t20b's deletion therefore cannot turn the row red.

Two leftovers, both non-blocking:
- Build sequence step 5 (`3-plan.md:104-105`) still says the ceilings are "recomputed … by loading their scripts' constant maps". That contradicts the test plan. Reword it.
- In the implementation, `test_layout_lint.gd:792` subtracts the heavies' planet_approach skip only when `sources == 4`. If t20b ever retires a source other than the heavy file first, the count assertion goes red. Subtract 1 whenever the heavies source is present.

**B3 — resolved.**
- `ROUTE_PARAMS` (`route`, `route_a`, `route_b`) has an L4 row.
- L11 states the full copy-name form, `<section>/<wave>/<spawn>[_t<k>][_m]`. That matches `compile_spawn()` (`layout_compiler.gd:198`) and `_expand_copies()` / `live_spawn()` (`wave_manager.gd:255-275, 350-356`).

**B4 — partly resolved, see A1.**
- Resolved: L9 now sweeps only the overlap of the copy's route time and the laser's window, and stops at the first hit.
- Not resolved: the expansion guard covers only "≥ 2 points, speed > 0" (`3-plan.md:56-58`, as built at `layout_lint.gd:210-227`). `route.speed = 0.0001` passes that guard. So does a stop with `speed_after` 0.01 (`route_timeline.gd:197-198`), or a stop held 10⁶ s. Each of these gives a route lasting 10⁵ to 10⁷ s. L1 does flag it, but the route is still expanded, and L9 against a looping wall ray then sweeps the whole of it (`layout_lint.gd:398-417`). That is the same hang in the gate and the t9 dock.
- The plan's sentence "no swept rule ever runs on a ~10⁶ s speed-0 route" is true only for an exact 0.

**S1 — resolved in substance.**
- `life` is the maximum over the natural end and each `ends_route` cue's time plus its own overrun. A row covers it with a no-cue control.
- The plan's wording at `:68`, "v = that leg's speed, as `finish_route()` does", is imprecise. The runtime uses `max(leg speed, or exit_speed() in a hold, min_exit_speed)` (`route_follower.gd:144-146`), and `exit_overrun()` does the same (`layout_lint.gd:703-704`). Fix the sentence.
- Non-blocking: an `ends_route` action may call `finish_route()` after its own duration, not at once (the `route_actions.gd:20` contract does not fix when). Families t11-t16 may do that. Taking both `c` and `min(c + duration, total)` is cheap and covers both readings.

**S2 — resolved.** Uniqueness is now checked over copy names, there is a row where `X` (mirrored) collides with `X_m`, and formation slots are skipped and logged.

**S3 — resolved.** Three controls were added:
- L8 timeout 12 / 14 s, asserting "no L8" with L3 clean (the route ends 20 px below the view);
- WORLD at −400 clean;
- the minefield rows: `w_emp` 0.5 is an error, the default is clean.

**S4 — resolved.**
- `asteroid_belt: {}` and `station_assault: {}` carry the zeros.
- I checked level 1: `asteroid_belt` spawns only asteroids (no class group) and `station_assault` only the OWN fortress. The zeros therefore will not break t20a's converted level.
- The carrier deviation goes to DECISIONS.

**S5 — resolved.** The constants row pins all of these to the runtime:
- `PAN`;
- the projectile rect;
- `FOLLOWER_MIN_EXIT_SPEED`;
- beam width and tile;
- `EMP_VARIANT`.

The overrun now uses the follower's floor, not the budget's.

**M1-M5 — resolved.** M6 is noted.

### Conditions (apply in the build)

**A1 (B4 residue). Do not expand a route whose total exceeds `max_route_seconds`. Equivalently, `_check_shape()` returns false on any L1 timing error, not only on n < 2 or speed ≤ 0.**
- Where: `3-plan.md:56-58`; `layout_lint.gd:224-227`, which returns true after reporting the over-limit total.
- Row: route speed 0.0001 (or a stop with `speed_after` 0.01) in a section with a looping LASER_WALL. Expect only `route_shape`, back at once.
- The existing speed-0 row passes even on today's guard, so it does not prove this.

**A2 (new, and I missed it in round 1). The five pans do not bound the exit overrun when the end point is outside the views at some pans and its heading points back into the view.**
- Where: `3-plan.md:67-71`; built differently but equally unsound at `layout_lint.gd:696-713`.
- Why the corner argument fails: "min(f(x), g(y)), linear, so a corner" ignores that the overrun is 0 where the hull misses every view, or where the centre lies outside the projectile rect. The supremum then sits on that cut-off, inside the pan box.

Counterexample: a VIEW_AT_SPAWN route whose zero-hull end is (640, −560) with heading down at 120 px/s. L3 passes it (560 px above the view, exit speed 120).
- The world end y is p.y − 560 ∈ [−940, −180].
- The runtime can overrun from world y −380, the top of the union, reached at spawn pan y 180 with the camera at −380 at the end. From there it travels 1544 px to the projectile rect's bottom at 1164: **12.87 s**.
- The plan's rule computes the projectile-rect time at all five pans. The centre pan gives world y −560, outside the projectile rect, so 0. Pan +380 gives y −180: **11.20 s**.
- The built code skips pans whose hull misses the union and gets the same 11.20 s on this case. On the end at −400 it gets 9.87 s against a true 12.87 s.
- L8 and L10 therefore under-report, by up to roughly the 760 px vertical pan range / 120 px/s ≈ 6.3 s.

Fix:
- per axis, clip the pan interval to the pans whose world centre lies inside both the union grown by the hull half-extent and the projectile rect (rect intersection is per-axis, so the feasible set is a box);
- evaluate the exit time at the clipped box's corners; it is per-axis linear there, so its corners now bound it;
- an empty clip gives 0.

The runtime frees on "hull out of the current view", and the current view is a subset of the union, so the result stays an upper bound. Fix the false claim in the comment at `layout_lint.gd:694-695` too.

Row: the (640, −400) heading-down end, VIEW_AT_SPAWN, where `exit_overrun()` must equal 1544/120 (12.87 s). The row fails on both old rules: the built code, which skips pans, gives 9.87 s; the plan's unskipped five pans give 1564/120 = 13.03 s, an over-estimate from the infeasible centre pan.

(An alternative is an L3 clause that the final heading may not point into the at-rest view. That outlaws a shape rather than bounding it, so the clip is preferred.)

### Non-blocking

- `3-plan.md:85`, L9: the sweep stops at the route's `total`, so a copy's exit overrun crossing a live laser draws no WARNING. This is acceptable for a readability rule. Say so in the rule's doc comment.
- L6 is evaluated in the route frame against the at-rest view. Under the pan this is exact for no anchor once the camera moves after spawn. That is §2.9's stated "anchor frame" choice, recorded here only so t9's dock text does not over-promise.
