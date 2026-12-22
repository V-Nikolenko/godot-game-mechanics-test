# t8 — Layout lint: every level is checked by rules

## Problem

A level is now a scene the owner draws (t7). Nothing yet tells the owner, or the gate, that a drawn level is broken: a ship that
pops into view, a route that ends on screen, a cue the ship cannot perform, a shot from off screen, an ENEMIES_CLEARED section
that cannot clear before its timeout, a path through a lit level laser, a section denser than the legacy level allowed, or an
EMP threat in Assault. t8 adds the rules (epic plan §2.9, approved) as `LayoutLint`, so the gate (now) and the editor dock (t9)
share one checker, and the owner-editable limits as `LayoutBudget` plus level 1's `level_1_budget.tres`.

## Design

### Files

- `assault/layout/lint_issue.gd` — `@tool class_name LintIssue extends RefCounted`: `enum Severity { ERROR, WARNING }`
  (append-only), `severity`, `rule: StringName`, `node_path: NodePath` (relative to the layout root), `message`, `_init(...)`,
  `_to_string()` = `"ERROR L2 no_pop_in Opening/W1/Lead: …"` (one line).
- `assault/layout/layout_budget.gd` — fills t7's stub (flat exported fields, defaults = §2.9's numbers):
  `max_route_seconds` 60, `edge_margin` 16, `min_exit_speed` 120 (L3's authoring rule only), `fire_margin` 24, `sweep_step`
  1/60 (L6 / L9's sweep), `own_allowlist: Array[StringName]` (SpaceFortress, Dreadnought, TurretGroup, LaserFence,
  JammingStructure, DefenseTurret, LaserRay; `heavy_emplacement.tscn` has no class of its own, its root script is
  DefenseTurret's, so that entry covers it: review M1), `cleared_own_allowlist: Array[StringName]` (SpaceFortress), `class_groups: Dictionary`
  (`fighters` → Fighter, GatlingInterceptor; `drones` → SwarmDrone, RazorDrone; `specialists` → Sniper, RamCorvette, Bomber,
  MissileCorvette, SupportShip, MineLayer, HackerFrigate, TwinLaserDrone, LaserTender; `heavies` → HeavyGunship, Carrier),
  `peak: Dictionary` (`{ section_name: { group: ceiling (float) } }`; empty by default). Helper `group_of(classes) -> StringName`
  and `ceiling(section, group) -> float` (a section absent from `peak` is unchecked: INF; a group absent from a listed section
  is 0, the legacy gates' "a heavy in planet_approach fails" rule).
- `assault/layout/layout_lint.gd` — `@tool class_name LayoutLint extends RefCounted`, static, pure, off-tree safe:
  `check(layout) -> Array[LintIssue]`, `errors(issues)`, `format(issues, max_lines := 200) -> String`, constants
  `NAME_PARAMS` (`partner`, `target`), `ROUTE_PARAMS` (`route`, `route_a`, `route_b`: review B3), `FOLLOWER_MIN_EXIT_SPEED` 120
  (pinned to `RouteFollower.min_exit_speed`; the overrun mirrors the runtime with it, not with the budget's L3 number: S5),
  `PROJECTILE_MARGIN` 64, `BEAM_HALF_WIDTH` 28, `RAY_TILE` 128 (each pinned to the runtime by a test row), and the scene readers
  `hull_rect(scene) -> Rect2` (centre-relative; the first `CollisionShape2D` child of the root **with a shape**, read through
  `get_state()` walking base scene states, a derived state's value winning: `shape.get_rect()` × node scale × root scale, offset by the node position; rotation ignored, the
  runtime end rule's box; no shape = a zero rect at the centre), `hull_half_extent(scene, normal) -> float`, and
  `root_classes(scene) -> Array[StringName]` (the root script's `get_global_name()` and each base script's, base scene states
  walked). Results cached per scene path. **Never `instantiate()`** (t4's sweep covers `assault/layout/**`).
- `assault/layout/layout_compiler.gd` — `_compile_spawn()` becomes public `compile_spawn()` (the private name kept as a
  one-line alias is unnecessary: one caller, renamed). No behaviour change.
- `assault/scenes/levels/edelia/1/level_1_budget.tres` — `LayoutBudget` with the frozen legacy peaks × approved multipliers
  (fighters 20 / 20 / 16, drones 35 / 15 / 12.5, specialists 12.5 / 7.5 / 10, heavies 1 / 1 / 3 for deep_space /
  planet_approach / cloud_descent), plus `asteroid_belt: {}` and `station_assault: {}` (every group 0 there: the legacy "no
  heavy outside its sections", "no fighters / drones in asteroid_belt" rules; asteroid_belt spawns only asteroids, the boss
  section only the OWN fortress, whose launched escorts L10 does not count: review S4). Each source named in a `;` comment above
  the resource **and** in `assault.md` → *Layout lint* and DECISIONS (an editor save drops `.tres` comments: M3). The
  planet_approach heavies ceiling 1 (the Phase 10 t12 carrier; §2.9's literal source gives 0) is logged in DECISIONS. t20a's
  converter references it.

### How `check()` works

For each section, each wave, each `LayoutSpawn`: `LayoutCompiler.compile_spawn()` → entry (compile issues `no_enemy` /
`no_points` become ERRORs with the same rule names). **Copies** are expanded exactly as `WaveManager` does: formation slots
(`formation_offsets()`: route translated by slot offset × 2, start + slot delay) × train members (start + k × spacing, name
`_t<k>`) × mirror (`route.mirrored()`, name `_m`). Each copy has a section start time (trigger + delay + extras), a timing-safe
`RouteTimeline` (`drawable_route()`), its total, its **worst exit overrun** (below) and its **life**: max(total + overrun, and
for every `ends_route` cue at time c < total, c + the overrun from `sample(c)` at that leg's speed; the action may be refused,
so both count: review S1). A spawn whose route fails L1's "≥ 2 points, speed > 0" is not expanded at all, so no swept rule
ever runs on a ~10⁶ s speed-0 route (review B4).

**The pan box.** Pans P = the four corners and the centre of x ∈ [−100, 100], y ∈ [−380, 380] (`LayoutSection.PAN`). At pan p the
view, in world pixels, is `Rect2(p, 1280 × 720)` (camera at rest = view (0, 0)…(1280, 720)); a route's frame origin is p
(VIEW_AT_SPAWN), (0, p.y) (WORLD_X_VIEW_Y) or (0, 0) (WORLD), so in the route's own frame the view at pan p is
`Rect2(p − origin(p), 1280 × 720)`. **L2 is exact**: point 0's hull is tested against the union of those views over the whole
box, `spawn_views(anchor)` = (0, 0, 1280, 720) VIEW_AT_SPAWN, (−100, 0, 1480, 720) WORLD_X_VIEW_Y, (−100, −380, 1480, 1480)
WORLD (sampling five pans missed interior pans: review B1).

**Worst exit overrun** (L8, L10): end point E, heading h = `sample(total).heading`, speed v = max(`exit_speed()`,
`FOLLOWER_MIN_EXIT_SPEED`) (for an `ends_route` cue: E = `sample(c)`, v = that leg's speed, as `finish_route()` does). If the hull at world E (for every anchor pan) misses the union of all views, `Rect2(−100, −380, 1480,
1480)`, the ship is freed on the end tick: 0. Otherwise, per anchor pan, the time for the centre to leave the projectile rect
(that union grown by 64 px, the runtime `projectile_world_rect()`) along h at v; the max over P. The exit time along a fixed
ray is min(f(x), g(y)) with f, g linear, so its max over the box is at a corner: the five pans bound it.

### The rules (as §2.9, with the choices the table leaves open made here)

| Rule | Sev | Applies to | Check, as built |
|---|---|---|---|
| L1 `route_shape` | E | every ROUTE copy's base route and every `RouteLaunchPath` | ≥ 2 points; speed > 0; each stop's point in 1…n−2; total ≤ `max_route_seconds` |
| L2 `no_pop_in` | E | ROUTE copies | separation of point 0's hull box (centre-relative `hull_rect`) from `spawn_views(anchor)`, `max over edges(outside distance − hull extent on that side)` ≥ `edge_margin` |
| L3 `no_pop_out` | E | ROUTE copies | the last point likewise against (0, 0, 1280, 720); and `exit_speed()` ≥ `min_exit_speed` |
| L4 `cue_valid` | E | each cue of a ROUTE spawn | action ∈ `describe_scene(enemy)`; every param key ∈ that action's `params`; every `ROUTE_PARAMS` param names a `RouteLaunchPath` child; 0 ≤ `cue_time` < total |
| L5 `stop_fits` | E | each valid cue | a `needs_stop` action's [t, t + duration] lies in one stop's [arrival, departure] (1e-6 slack); an `ends_route` cue has no cue after it in firing order |
| L6 `fire_in_frame` | E | `fires` cues | the copy's centre at t, t + 1/60 … t + min(duration, total − t) lies inside (0, 0, 1280, 720) shrunk by `fire_margin` |
| L7 `strict_only` | E | OWN spawns | some class of `root_classes(enemy)` is on `own_allowlist` |
| L8 `clears_in_time` | E | ENEMIES_CLEARED sections | (a) each ROUTE copy: start + life + max cue `ordnance_tail` ≤ last wave trigger + `enemies_cleared_timeout`; an INF tail is an error; (b) an OWN spawn whose classes miss `cleared_own_allowlist` |
| L9 `laser_crossing` | **W** | ROUTE copies × level lasers | at the pan-box centre (frame = world): hull box swept every `sweep_step` over **the overlap of the copy's route time and the laser's window only**, stopping at the first hit, overlaps a beam strip (x ± 28 px, `LaserRay._BEAM_WIDTH` / 2; vertical extent: columns the whole world height, wall rays `segment_count × 128` px down from the ray) during [event time, event time + `lethal_window(warn, active).y`]. Columns: `warn`/`active` from the event. Wall rays: each instanced `LaserRay` node of `wall_scene()` read through `get_state()` (its `position`, `warn_duration`, `active_duration`, `segment_count`, `loop`; missing values from the base scene, then the script's defaults), placed at the event's frame position; a `loop` ray's window never ends |
| L10 `density` | E | sections listed in `budget.peak` | peak concurrent copies per group over [start, start + life) ≤ ceiling (not counted, logged in DECISIONS (M4): OWN spawns, which have no route end, and so a turret group's members / a local jammer the legacy specialist gate counted; ships a launcher sends out, such as the carrier's ≤ 4 drones the legacy drone gate counted) |
| L11 `names` | E | layout | **copy** names (`<section>/<wave>/<spawn>[_t<k>][_m]`, the `live_spawn()` keys) unique across the layout (a mirrored `X` and a sibling `X_m` collide: S2; formation slots after the first share the name at runtime and are skipped, logged); a cue param in `NAME_PARAMS` (`partner`, `target`: §2.17 / §2.16) holds another copy's **full** copy name, which must be a copy of the same section alive at the cue's section time ([start, start + total]) — the form t15 / t16 pass to `live_spawn()` (B3) |
| L12 `section_time` | **W** | DURATION sections | last wave trigger > duration; a copy with start + total > duration |
| L13 `no_emp_in_assault` | E | every spawn and LASER_WALL event scene | an EmpZone (`root_classes` has EmpZone, or the scene or a base scene is under `hazards/emp_zone/`); a sector jammer (scene or base under `enemies/sector_jammer/`: its class is the allowlisted JammingStructure); an EnemyMine whose `variant` (initial_props, else the scene's) is EMP; a Minefield whose `w_emp` (initial_props, else the scene's) > 0 or whose AUTHORED child mines include an EMP one; any cue `lay` with param `variant` EMP (int 5 or the name "EMP") |

OWN spawns skip the route rules (L1-L6, L8 (a), L9, L10, L12's lifetime). The **EMP slack** (each EMP Blast holds a route ship up
to 5 s, so L8 / L10 are exact only for a player who never fires it) is a doc comment on `LayoutLint`, modelled nowhere (§2.9).

## Build sequence

1. `LintIssue`, `LayoutBudget` fields, `compile_spawn()` rename. Test rows for the budget defaults first.
2. `LayoutLint` scene readers (`hull_rect`, `hull_half_extent`, `root_classes`) + rows (carrier 176 × 280, a no-shape fixture,
   the Fortress class chain, heavy_emplacement.tscn → DefenseTurret) and a guard that the readers do not
   construct the counting fixture (`fixture_counting_enemy.tscn`'s counter unchanged).
3. Copies, pan box, overrun; rules L1-L13 one by one, each with its synthetic failing layout first.
4. Clean fixture `tests/helpers/fixture_lint_clean_layout.tscn` (two sections: a DURATION one with a fixture enemy that fires
   from a stop and a column event it never crosses; an ENEMIES_CLEARED one with a mirrored WORLD pair that clears in time and a
   SpaceFortress OWN spawn); the sweep row.
5. `level_1_budget.tres` and its row (loads, values = legacy × multiplier, recomputed in the test from the four test files'
   constants by loading their scripts' constant maps).
6. Docs (`assault.md` → *Layout lint*, `PROJECT.md`, `CLAUDE.md` one line, DECISIONS t8 entry), gate, leak check, gate time.

## Test plan — `tests/integration/test_layout_lint.gd` (pure, off-tree layouts built in code; no await, no physics)

A builder helper makes one section / wave / spawn with a given scene, curve and settings; a baseline it builds is lint-clean
(asserted), so each failing row changes one thing and asserts **its rule is among the ERRORs** (and for most rows that it is the
only rule).

- Readers: carrier hull 176 × 280 (half extent 140 on ±y, 88 on ±x); `root_classes(space_fortress.tscn)` has SpaceFortress;
  heavy emplacement has DefenseTurret; the counting fixture's construction counter unchanged after `check()` on a layout
  using it (control: an `instantiate()` moves it). **Constants row (S5):** `LayoutSection.PAN` = (`ArenaCamera.H_LIMIT`,
  `V_LIMIT`); the lint's projectile rect = `ArenaCamera.new().projectile_world_rect()`; `FOLLOWER_MIN_EXIT_SPEED` = a new
  `RouteFollower`'s `min_exit_speed`; beam width and tile = `LaserRay`'s; `EMP_VARIANT` = `EnemyMine.Variant.EMP`.
- Compile issues (M5): a spawn with no enemy and one with no points give `no_enemy` / `no_points` ERRORs.
- L1: one point; speed 0; a stop on point 0; a 70 s route; **speed 0 with a looping wall event in the section** returns at once
  with only `route_shape` (B4).
- L2: a point-0 inside the view; **carrier rectangle 150 px above the top edge → error, 160 px → clean**; **pan-box rows**: a
  WORLD spawn at y −200 (outside the at-rest view by 200, inside the view panned 380 up) → error, the same spawn VIEW_AT_SPAWN →
  clean and WORLD_X_VIEW_Y → clean (controls); a WORLD spawn at (−20, 360) (outside the view at all five sampled pans, inside at
  pan (−100, 0)) → error, and `spawn_views()` equals the three rects above (B1); a WORLD spawn at y −400 → clean, at y −390 →
  error (S3); a WORLD_X_VIEW_Y spawn at x −60 → error.
- L3: ends inside the view; final leg 60 px/s.
- L4: unknown action; unknown param key; `route` naming no launch path; `route_a` naming no launch path (its message names
  it); cue after total; a cue on a ship with no actions (an ally).
- L5: `long` (needs_stop) off a stop; `finale` (ends_route) before another cue.
- L6: `burst` fired at x 10 (inside the view, outside the 24 px margin) → error, at x 30 → clean (M5); a mirrored pair firing
  inside → clean, and one whose copies reach x 1270 / 10 during the burst → error.
- L7: an OWN fixture enemy.
- L8: a route ship whose life overruns the timeout (control: a timeout that covers it); **pan-box row**: a VIEW_AT_SPAWN route
  from y −40 to y 740 (just outside the view, so L3 is clean) at 120 px/s: `exit_overrun()` is 424 / 120 s anchored WORLD and
  804 / 120 s VIEW_AT_SPAWN (worst pan y −380); the lint row with timeout 12 s (6.5 + 3.53 fits, 6.5 + 6.70 does not) → error,
  timeout 14 s → clean (S3); an end below y 1100 has overrun 0; **an `ends_route` cue** (`finale` at 1.4 s on a route that
  turns off to the left) → error at a timeout the natural end fits (control: no cue, clean) (S1); an INF ordnance tail (`long`); **L8 (b) rows**: an OWN `TurretGroup`, `LaserFence`, `JammingStructure` scene in an ENEMIES_CLEARED
  section each give an L8 error; an OWN `SpaceFortress` there gives none.
- L9 (two rows): a route crossing a column at x 640 while the column is in its charge-up (before `lethal_window().x`) → a
  WARNING `laser_crossing` and **no ERROR**; a route crossing ray `Laser3` of a LASER_WALL event → a WARNING and no ERROR;
  control: the same route after the column's window ends → no WARNING.
- L10: two fighters alive at once with `peak {s: {fighters: 1}}` → error; the same with ceiling 2 → clean; a section absent
  from `peak` → clean.
- L11: two sections with the same `section_name` (duplicate compiled names); a mirrored `X` beside a sibling `X_m` → error naming
  `s/W/X_m` (control: a mirrored train `X` alone, clean) (S2); a `target` param with a full name that does not exist / a spawn
  not yet alive at the cue time.
- L12 (WARNING only): a DURATION section whose wave triggers after its duration; a ship alive past the end.
- L13 (four rows + one): an EmpZone spawn, a sector jammer spawn (control: a local jammer, clean), a mine with
  `initial_props {variant: EMP}` and `emp_mine.tscn` (control: a proximity mine), a `lay` cue with `variant` "EMP" or 5; each an
  L13 error; plus `minefield.tscn` with `initial_props {w_emp: 0.5}` → error, the default minefield → no L13 (S3, §2.21.2's map).
- Clean fixture: zero issues of any severity.
- Sweep: every `*_layout.tscn` under `res://assault/` plus the clean fixture lints with zero ERRORs; the set has ≥ 1 member
  (fixture-only until t20a, which adds level 1 and switches the guard to "≥ 1 under `assault/`").
- `level_1_budget.tres`: loads; every ceiling equals the legacy peak × multiplier **frozen as literals in this test** (B2: t20b
  deletes the source test files and may not edit this one); while a source file and its constant still exist, the literal is
  also cross-checked against it (skipped once gone); asteroid_belt and station_assault ceilings are 0 for every group (S4).
- `format()` caps at 200 lines; this file prints only on failure.

Boundary rows: the carrier 150 / 160 pair, the WORLD −390 / −400 pair, the L8 12 / 14 s pair, the L6 x 10 / 30 pair, the L10
ceiling 1 / 2 pair.

## Risks

- **Static calls into non-`@tool` scripts from editor code** (`LaserRay.lethal_window`, `RouteActions.describe_scene`): t7
  verified that `RouteActions` works from the editor; `LaserRay` is the same case (a static on a loaded script). t9 exercises
  it in the dock.
- **Gate time:** pure rows; real scenes (carrier, fortress, turret group, jammer) are loaded, not instantiated. Target ≤ 0.8 s.
- **The sweep is fixture-only now** — vacuous for real levels until t20a; recorded.
- **Formation slots share a compiled name** at runtime (`_expand_formation()` keeps `spawn_name`); L11 skips slots after the
  first. Logged in DECISIONS; a follow-up, not this task's scope.

## Out of scope

The dock (t9), boss tail rows (`test_layout_boss_tails.gd`, t20b), modelling the EMP slack, real level layouts (t20a), any
change to runtime behaviour.

## Revision log

- Round 1 (`4-review.md`, CHANGES_REQUESTED): B1 L2 exact over the union of views; B2 budget literals frozen in the test; B3
  `ROUTE_PARAMS` and the full-name form of `NAME_PARAMS`; B4 no expansion of an untimeable route, L9 swept over the window
  overlap only; S1 `ends_route` lifetimes; S2 copy-name uniqueness; S3 clean controls and the minefield row; S4 the two
  "none here" sections and the carrier deviation in DECISIONS; S5 runtime constants pinned, the follower's exit floor; M1-M5
  applied (M6: the code written before approval was checked against this revision).
