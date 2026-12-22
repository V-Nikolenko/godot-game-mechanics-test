# t20a — Level 1 drawn as a strict layout beside the old level

Epic plan §2.21.1 (approved). This task plan fixes only what §2.21.1 leaves open; it is backed by a spike (1-context.md → *Spike*)
that built the whole layout with the rule below and linted it to zero errors. **Revision 2** answers review round 1 (4-review.md):
findings 1–6 and 8–11 are folded in below (marked R1.n); 7 and 12 needed no change. **Revision 3** answers round 2 (marked R2.n):
the gate-time baseline and the full rule-4 proof (R2.1), the pre-reject's spacing bound (R2.2) and zero-size hull (R2.3), two more
converter guards (R2.4), the t20b hand-off and test teardown (R2.5), and two build-step notes (R2.6).

## Problem
Level 1 exists only as `Level1Director`'s builder code. The owner must get the same level as a scene they can open and edit in the
Godot editor (`AssaultLayout`): the same sections, wave times, delays, entry points and events, every non-boss ship on a drawn path
from the shared templates, and every lint rule clean — while the game still runs the old builder (t20b switches it).

## Design

### Converter `tools/convert_level1_layout.gd` (run once, archived as text, deleted at the end of this task)
`extends SceneTree`, work in `_initialize()` (autoloads registered). Run:
`godot --headless --path . -s tools/convert_level1_layout.gd` (`-- --dry` lints and reports without writing). It:

1. Loads `level_1_director.gd` by path, `.new()`s it under an off-tree holder `Node`, calls `_build_sections()`,
   `laser_column_schedule()` and `_build_schedules()` (nothing else of the director runs, apart from the two skill-challenge
   builders in step 5).
2. Builds an off-tree `AssaultLayout` `Level1Layout` (`level_name` "Edelia 1", `level_seed` 0x5EED15 = `WaveManager.level_seed`'s
   default, which `level_1.tscn` does not override; `budget` = `level_1_budget.tres`). One `LayoutSection` per old section, in order,
   named PascalCase (`DeepSpace` …) with `section_name`, `end_condition`, `duration`, `enemies_cleared_timeout`, `background_phase`,
   `transition_in_duration` copied, placed on the canvas at x = 2600 × index *(judgement: the frame + pan box + off-screen route
   legs of x −360 … 1700 fit without overlap)*. One `LayoutWave` per old wave **in the old list order** with its authored
   `trigger_time` (deep_space's 3.5 s wave stays before 2.0 / 3.0 s: `WaveManager` fires in list order, so runtime is unchanged;
   DECISIONS t9; the reviewer measured 0 lint errors with those two waves at the 3.5 s they really fire), named `W<index>_<time>s`
   (`W04_3_5s`). Waves and spawns sit at the origin, so curve points are view pixels.
3. Per old entry (key `section/wave index/entry index`), with p = (640, 360) + 2 × `base_offset` (or route point 0 for a route
   entry). **It refuses (assert, no file written) any entry field it does not carry (R1.9):** `movement`, `initial_props`,
   `rng_seed`, `mirror`, `train_count` ≠ 1, `train_spacing`, `spawn_name`, `launch_routes`, `exit_mode` / `exit_time`,
   `look_in_moving_direction` / `look_angle` must be the defaults, `anchor` `VIEW_AT_SPAWN`, `motion` ROUTE, and `formation` null on
   the rail, OWN and pair branches (level 1 has none of them; `squad_id` is the one field deliberately dropped, below). **`route`
   must be null on the template, OWN and pair branches and a two-point curve on the rail branch, and a scene that fits no branch
   (rail, OWN, pair or the family table) is refused, never skipped (R2.4).**
   - **Rails** (ally, big / small asteroid; they carry t10's `straight_route()`): a `LayoutSpawn` with that exact two-point curve,
     speed and TRAVEL facing.
   - **OWN** (`SpaceFortress`, the `assault_pair` turret group, the local jammer): one curve point at p, `motion = OWN`.
   - **The twin pair** (`twin_laser_pair_spawn.tscn`, §2.17): `twin_pair_wall_top` placed on the pair's midpoint gives the body; drone
     A = body translated −`rig_length`/2 with point 0 = midpoint − (210, 0), drone B = +210 with point 0 = midpoint + (210, 0) (the
     points the old spawn put each drone at), two `twin_laser_drone.tscn` spawns `TwinLaserDroneA` / `B`, the stop copied to both.
     The bodies stay exact ±210 translations of one body, as `TwinLaserPairSpawn.spawn_pair()` places them (420 px apart in lockstep).
   - **Everything else:** the family template for p's edge through `LayoutTimelineModel.add_spawn(wave, template, scene, p)` (the
     dock's own path: `place()` = §2.20's rule, markers, naming after the scene file). Family table (scene → TOP / LEFT(+RIGHT) / BOTTOM
     template): fighter `fighter_dive_top` / `fighter_side_pass_left` / `fighter_rise_bottom`; swarm drone `drone_dive_top` /
     `drone_weave_left` / –; ram `ram_line_charge_top` / `ram_line_charge_left` / –; sniper `sniper_corner_shot_top` / – / –; gatling
     `gatling_flank_top` / `gatling_flank_left` / –; razor `razor_orbit_dash_top`; heavy gunship `gunship_broadside_top`; carrier
     `carrier_hold_top`; bomber `bomber_cross_top`; missile corvette `corvette_arc_top`; support `support_escort_top`; mine layer – /
     `mine_layer_cross_left`; hacker – / `hacker_arc_left`; tender – / `tender_hold_left`. A missing edge falls back to the family's
     TOP template, or its only template (the tender, whose spawn is a TOP point); every fallback is reported (spike: 30 entries) with
     its visible effect (`place()` only replaces point 0 on another edge, unmirrored: e.g. the 92.0 s right-side sniper crosses to the
     upper-left corner). `delay` and `formation` (the same `FormationResource` object: its fields and slots are unchanged) are copied.
     The Carrier gets `anchor = WORLD_X_VIEW_Y` (set before the push).
   - **L2 push** (automatic, every templated spawn): every copy's point 0 (`LayoutCompiler.copies()`) is measured with
     `LayoutLint.separation(q, hull_rect, spawn_views(anchor))`; if the worst is short of `budget.edge_margin`, point 0 alone moves
     outward along `edge_of(p)`'s normal by the shortfall. Spike: only the Laser Tender, (40, −40) → (40, −56); the Carrier needs
     none (rectangle L2: view y −160, needs −156).
4. **Cues the cue-less templates leave to the spawn** (DECISIONS t19: "the converter / author adds them on the spawn"; *(judgement)*
   values, listed in the report, not hand fixes — the rule never adds them):
   - Twin pair: drone A `beam_on(partner = "<section>/<wave>/TwinLaserDroneB")` at stop 0 + 0.2 s and `beam_off` at stop 0 + 3.6 s
     (hold 4.0; the beam fades before the drones move on).
   - Tender: two `RouteLaunchPath`s `LaunchA` / `LaunchB` drawn from its hold point, **symmetric (R1.10)**: (0, 0) → (∓200, 200)
     stop 4.0 s → (∓200, 800), 280 px/s, so both drones arrive together about 400 px + the cradles' 48 px apart; and
     `launch_pair(route_a LaunchA, route_b LaunchB, beam_on 1.0, beam_off 4.0)` at stop 0 + 0.5 s (route beams have no strain check).
     These symmetric legs are new since the spike: build step 1's dry run is their first lint; if they change the error set the cue is
     fixed (not a hand fix) and reported (R2.6).
   - Support Ship: `ward(target = the nearest Ram Corvette spawn of its wave)` at route time 2.0 s. At the cue it is 120 px behind
     (above) that ram, which holds at its stop from 2.07 s and charges at ≈ 2.8 s; from ≈ 2.8 s the support holds at view y 200,
     i.e. in front of (below) where the ram stopped (y 140) (R1.10).
   - The Carrier keeps the template's battery / bow cannon / ring cues; its hangar launches are t21's (§2.22). **Between t20b and t21
     the level-1 Carrier launches no drones** (the AI carrier launched up to 4) — stated in the report and DECISIONS.
5. **Events** (`LayoutEvent` children of their section): `LASER_WALL` at deep_space 0.0 s, node position = the position of the node
   in `level_1.tscn` that instances `laser_wall.tscn` (read through `get_state()`: (0, −380)), `scene` = `laser_wall.tscn`; one
   `LASER_COLUMNS` per `laser_column_schedule()` row (columns, `warn` / `active` defaults 3.0 / 4.0); one `BONUS_DRONE` per
   `_spawn_bonus_drone_*` row, position = the old spawn point in view pixels, (640, 360) + the director's camera offset ((−40, 420)
   left-to-right, (1320, 420) right-to-left; direction +x when x < 640); one `SKILL_CHALLENGE` per `_trigger_skill_challenge_*` row,
   `challenge` = a copy of the resource that method builds (the converter calls it on the off-tree director and reads the runner it
   adds to the holder).
6. **Hand fixes** (a table keyed by the old entry key; each applied after placement and listed with rule and change). Spike, all
   verified to lint clean:

   | Old entry | Compiled spawn | Rule | Change |
   |---|---|---|---|
   | deep_space/11/0 (8.0 s diagonal 5 at (370, −400), RIGHT) | `deep_space/W11_8_0s/Fighter` | L6 | side-pass body slid to stop y 180 (rule clamp: 90): the ±140 px slot spread fires in frame |
   | deep_space/16/0 (14.0 s diagonal 5 at (−370, −400), LEFT) | `deep_space/W16_14_0s/Fighter` | L6 | same |
   | deep_space/31/3 (29.0 s twin pair at (−250, −220)) | `deep_space/W31_29_0s/TwinLaserDroneA` and `…B` | L6 | pair body's midpoint stop at x 260 (rule: 140, drone A at x −70) |
   | planet_approach/23/1 (75.0 s sniper at (−260, −400)) | `planet_approach/W23_75_0s/Sniper` | L10 | legs after stop 0 at 420 px/s (template 320): gone at 90.6 s, before the 92.0 s pair (8 > 7.5 specialists at 92.0 s) |
   | planet_approach/25/0 (80.0 s diagonal 5 at (375, −400), RIGHT) | `planet_approach/W25_80_0s/Fighter` | L6 | side-pass body slid to stop y 180 |
   | planet_approach/25/1 (80.4 s diagonal 3 at (−280, −400), TOP) | `planet_approach/W25_80_0s/Fighter2` | L6 | dive body slid to stop x 100 (rule: 80): the left slot fires at x 40 |
   | cloud_descent/23/3, /23/4 (76.6 / 76.8 s drones) | `cloud_descent/W23_76_0s/SwarmDrone4` and `…5` | L8 | stop 0 `speed_after` 320 (template 220): gone before 86.0 s (were 86.12 / 86.32 s) |

   **8 old entries / 9 layout spawns** hand-fixed (R1.6; the twin fix moves both drones), under the boundary of 10 either way. Causes:
   `fighter_side_pass_left`'s slide range does not know a formation's slot spread (3 entries); `twin_pair_wall_top`'s slide range was
   linted cue-less and does not know the 420 px rig (1); `sniper_corner_shot_top`'s 16.6 s life (1); `drone_dive_top`'s 220 px/s exit
   in an ENEMIES_CLEARED section's last wave (2); `fighter_dive_top`'s slide range vs. a diagonal's spread (1). If the real run needs
   **more than 10**, stop with `Result: ESCALATE` and that list.
7. Lints the layout (`LayoutLint.check()`), prints errors (must be 0), the warning counts per rule (spike: L9 379, L12 39), the
   pushes, the fallbacks and the hand fixes; **removes every node's metadata (R1.5)**; then saves: `PackedScene.pack()` +
   `ResourceSaver.save()` to `assault/scenes/levels/edelia/1/level_1_layout.tscn`, and strips every `uid="uid://…"` (header and
   `ext_resource`s), so the file is UID-less like `fixture_lint_clean_layout.tscn`. It also prints the frozen tables for the test as
   GDScript literals.
8. **Archive and delete (R1.4).** The harness commits only the end state, so a converter created and deleted in one run never reaches
   git. Its source is archived as text in this dossier, `docs/plans/cmxw5vw4t003zpk2xbly13hr3/convert_level1_layout.gd.txt` (no `.gd`
   sweep reads it); `tools/convert_level1_layout.gd` and any `.uid` an import made for it are deleted; `git status` shows nothing under
   `tools/` but the code graph's own files. Recorded in DECISIONS.

### Equivalence test `tests/integration/test_level1_layout_conversion.gd` (lives until t21)
The layout is loaded and instantiated once in `before_all()` and compiled once. Constants frozen from the old builder by the converter:
- `OLD_SECTIONS`: per section in order `[name, end_condition, duration, enemies_cleared_timeout, transition_in_duration,
  background_phase path, [wave trigger times in list order]]` (R1.8a: the runtime fires waves in list order).
- `OLD_ENTRIES`: per entry `[section, trigger, delay, scene path, p, formation signature]` (formation signature = class name +
  every stored script property, e.g. `"VFormation(count=5,spread=40,row_gap=12,stagger_delay=0.1)"`; "" for none). **No squad id
  column** (deviation, below).
- `L2_PUSHES`: `{ "planet_approach/W00_2_0s/LaserTender": [old p (40, −40), pushed p (40, −56)] }`.
- `CONVERSIONS`: the twin pair: the old row `[deep_space, 29.0, 0.0, twin_laser_pair_spawn.tscn, (140, −80), ""]` → two rows
  `twin_laser_drone.tscn` at (−70, −80) and (350, −80).
- `OLD_COLUMNS` / `OLD_BONUS_DRONES` / `OLD_CHALLENGES` per section, and `WALL_POSITION` (0, −380).

`_canon(rows)` replaces every row equal to a CONVERSIONS / L2_PUSHES old row by its new row(s) and sorts the multiset
(positions rounded to 0.01 px). Rows:
1. **No lint here (R1.1):** the existing sweep `test_layout_lint.gd::test_every_layout_lints_with_zero_errors` gates zero errors on
   every `*_layout.tscn` under `res://assault`. This row asserts the file is where that sweep finds it (under `res://assault/`, name
   ends `_layout.tscn`), loads as an `AssaultLayout` whose budget is `level_1_budget.tres`, and holds ≥ 250 route copies
   (`LayoutCompiler.copies()`).
2. Compiled sections equal `OLD_SECTIONS`: order, names, end conditions, durations, timeouts, transitions, backgrounds and each
   section's ordered wave trigger list.
3. `_canon(compiled layout entries)` == `_canon(OLD_ENTRIES)` (p = route point 0; ≥ 280 rows each side; the first mismatch is
   printed). Boundary: the same comparison with one compiled delay changed by 0.1 s fails (a mutated copy).
4. `_canon(live director _build_sections())` == `_canon(OLD_ENTRIES)`, p computed independently ((640, 360) + 2 × `base_offset`, or
   route point 0): the table is the builder. Robust across t20b, which makes the director return the compiled layout: the canon maps
   both forms to one.
5. **Motion and anchor (R1.3):** the compiled OWN entries are exactly the fortress, the `assault_pair` turret group and the local
   jammer (3); the only entry whose anchor is not `VIEW_AT_SPAWN` is the Carrier, with `WORLD_X_VIEW_Y`.
6. Each L2 push moved point 0 only outward along its edge normal (`edge_of(old p)`), by at most the hull extent + margin, and the
   compiled spawn's point 0 is the pushed point; the CONVERSIONS row's two drones exist, named `…/TwinLaserDroneA` / `B`, with the
   frozen points, and A carries a `beam_on` cue naming B's full compiled name.
7. Events: the compiled `LayoutCompiler.events()` columns equal `OLD_COLUMNS` **and** the live `Level1Director.laser_column_schedule()`;
   bonus drones equal `OLD_BONUS_DRONES` (time, position) and challenges `OLD_CHALLENGES` (time, name, duration, clean / partial
   bonus); every `(section, time)` of `OLD_BONUS_DRONES` and `OLD_CHALLENGES` is among the times of the live `_build_schedules()`
   (time only, so it holds when t20b makes it read the events; R1.8 optional); exactly one `LASER_WALL` event, in deep_space at
   0.0 s, scene `laser_wall.tscn`, position `WALL_POSITION`.
8. The wall's source (R1.8b): if `level_1.tscn` has a node instancing `laser_wall.tscn` (found through `get_state()` by the scene it
   instances, not by name), its position equals `WALL_POSITION`; otherwise (after t20b removed it) the row asserts no node of
   `level_1.tscn` instances it and the layout's `LASER_WALL` event is the one wall.

### Gate time
Allotment 0.6 s (× 1.5 = 0.9 s). Without changes the sweep's lint of level 1 alone is ≈ 1.04 s, so **the L9 pre-reject is part of the
plan (R1.1)**: a bit-identical speed-up of `LayoutLint._check_lasers()` (gate-time rule 4, `tests/README.md` → *Gate time* item 4).

**The pre-reject.** Per copy, before sampling it against any strip, a box `aabb` of the copy's route curve (`copy["route"].curve`: the
same points and handles as the timeline's `drawable_route()` copy; `RouteTimeline` has no curve getter) built from every point and its
absolute handles (`point + in`, `point + out`), grown by `g = max(1.0, s / 8.0 + 0.5)` px with **`s = max(bake_interval, 3 × the
longest control-polygon leg / 1024)` (R2.2)**; a segment's legs are `|out_i|`, `|(P_{i+1} + in_{i+1}) − (P_i + out_i)|` and
`|in_{i+1}|`. Why: `RouteTimeline._position_at()` samples `sample_baked(offset, true)`, uniform Catmull-Rom over the baked points,
which leaves the hull of two neighbouring baked points by at most their spacing / 8 per axis (the end intervals are tighter; the last
baked point is the curve's end); baked points lie on the Bézier, inside its control hull. `Curve2D._bake()` bisects a segment while a
chord exceeds `bake_interval`, **but at most 10 levels deep**, so the spacing is ≤ max(`bake_interval`, |B′|max / 1024) and |B′| ≤ 3 ×
the longest control-polygon leg — the round-2 reviewer measured 8.79 px spacing on a 6000 px leg at interval 5 and a 1.258 px
overshoot on an adversarial hairpin, which the old "spacing ≤ `bake_interval`" premise missed. Level 1 and every template: interval 5,
longest leg 1780 px, s ≤ 5.22 px, g ≈ 1.15 px. Then the box the overlap test would see, `hit_box = Rect2(aabb.position +
hull.position, aabb.size + hull.size)`; a strip is skipped when `not strip.intersects(hit_box, true)` and, **for a zero-size hull
(R2.3)**, also `not strip.intersects(aabb, true)` (the overlap test's `strip.has_point(c)` branch reads the unshifted centre).
Skipping only strips that cannot hit keeps the loop's order (copies outer, strips inner, break on the first hit) and every warning's
text and first time; L9 never samples past `total`, and `sample()` has no side effects (the curve is baked in `RouteTimeline._init()`).
Reviewer's measurement: L9 0.72 → 0.29 s, 379 warnings identical.

**The rule-4 proof (R2.1),** recorded in `tests/README.md` and DECISIONS:
- **(a) printed figures:** the whole suite's output on a clean `git archive HEAD` copy, run twice (lines that differ between those two
  are real-clock lines), and on the final tree; every other printed line must be byte-identical, apart from the new test file's own
  lines (which HEAD does not have).
- **(b) a throw-away differential run with three controls**, in `/tmp` copies of the project (old `layout_lint.gd` / new; never in
  `/workspaces/tests`): a script dumps `LayoutLint.check()` (severity, rule, path, message, in order) for `level_1_layout.tscn` and
  every `*_layout.tscn` fixture under `tests/`, hashed per layout. **A/A**: each tree twice, identical (else void). **A/B**: old
  against new, 0 mismatches. **Negative control**: the pre-reject **without** the hull growth (the test against `aabb` alone), which
  must drop L9 warnings on level 1 (a margin of 0 is not a control: the overshoot sliver is ≤ 0.27 px and may drop nothing).

**The measurement (R2.1).** B = `scripts/gate-time.sh` on a clean `git archive HEAD` copy (the Phase 15 practice); A = the same script
on the final tree; the 0.9 s line is judged on **A − B**. The speed-up's own effect is reported separately: `LayoutLint.check()` wall
time on `level_1_layout.tscn`, old against new, in the differential copies. Expected: sweep ≈ +0.61 s, new file ≈ +0.15 s, plus the
other sweeps that now also read the new file (load-integrity load and instantiate, UID parse, collision-layer names, the EMP source
scan, the boss-rules pre-filter; each small) ≈ 0.76–0.85 s. **If A − B > 0.9 s, the run stops with `Result: ESCALATE`** and the
numbers (§4.1).

### Deviations and hand-offs (logged in DECISIONS, Phase 15, built in t20a)
- **No squad id** in the layout or the equivalence table: DECISIONS t7 removed it from `LayoutSpawn`; only brains read a squad
  (`wave_manager.gd` `_resolve_squad()` → `entity.squad` → the brain), and a route ship's brain is suspended.
- The twin pair becomes two named drone spawns at the old drones' own spawn points (§2.17), a named CONVERSIONS exception beside the
  L2 pushes.
- The bonus-drone and challenge constants are frozen; only their times are re-read from `_build_schedules()`.
- The wall row keys on the instanced scene and has a post-t20b branch.
- The converter is archived as `.txt` in this dossier instead of reaching git history as a `.gd`.
- `LayoutLint._check_lasers()` gains the bit-identical AABB pre-reject.
- Hand-offs: `BONUS_DRONE.position` is the drone route's point 0 in view pixels (`VIEW_AT_SPAWN`), direction +x when x < 640 (t20b);
  the Carrier launches nothing between t20b and t21; `test_layout_lint.gd:780`'s vacuous-pass guard is still "≥ 1 layout" (this task
  may not edit it; the conversion test checks the level-1 file is under the sweep only until t21 deletes it) — the owner / t26 should
  tighten it; the deep_space wave-order quirk persists in the layout (0 errors at the real firing times too); **t20b: rows 4 and 7 of
  `test_level1_layout_conversion.gd` call `_build_sections()` / `_build_schedules()` on an off-tree `.new()` director and read
  `{section: [{time, …}]}` (already pinned by `test_level1_laser_columns.gd`'s unedited schedule rows) (R2.5).**

## Build sequence
1. Converter in `tools/` (the spike, cleaned: field and `route` guards, metadata strip, symmetric tender legs, table printing); dry
   run: 0 errors, 1 push, 8 / 9 hand fixes (the tender legs' first lint).
2. Write the layout; a **separate** headless load and instantiate of the saved file shows no engine error (the converter's own `-s`
   log has harmless compile lines and exit leaks, R2.6); lint it again from the file (0 errors).
3. Write `test_level1_layout_conversion.gd` with the converter's printed tables (director and layout freed: rows free the director
   they build, `after_all()` frees the layout, R2.5); run it alone, then the mutation boundary.
4. The L9 pre-reject in `layout_lint.gd`; the throw-away differential run (A/A, A/B, negative control) in `/tmp` copies; run
   `test_layout_lint.gd` and `test_project_load_integrity.gd` alone.
5. Archive the converter as `.txt`, delete it (and any `.uid`); docs (`updating-project-docs`: assault.md → *Level layouts*,
   CLAUDE.md, DECISIONS t20a, tests/README gate time and the rule-4 proof).
6. B on a clean `git archive HEAD` copy and A on the final tree (`scripts/gate-time.sh`, also capturing the printed lines for proof
   (a)); judge A − B ≤ 0.9 s; `bash /agent/verify.sh`; `scripts/check-test-leaks.sh`.

## Test plan
`tests/integration/test_level1_layout_conversion.gd` rows 1–8 above (row 3 has the mutated-delay boundary; row 6 the push direction
/ size check; row 5 the motion / anchor check). The existing sweep `test_layout_lint.gd::test_every_layout_lints_with_zero_errors`
covers the layout's zero errors (no edit). `test_project_load_integrity.gd` covers loading it. `test_layout_lint.gd` as a whole
re-proves the lint after the pre-reject; the differential run proves bit-identity.

## Risks
- The real run differs from the spike (more hand fixes): boundary > 10 → ESCALATE.
- `test_project_load_integrity.gd` compiles `tools/*.gd` while the converter exists: it is deleted before the final gate.
- t20b may not edit `test_level1_layout_conversion.gd`: rows 4, 7 and 8 hold for both the old and the layout-driven director.
- A `PackedScene.pack()` of an off-tree layout needs every node's `owner` = the root: `LayoutTimelineModel.attach()` sets it.

## Out of scope
The director switch, the `LaserWallWave` removal and gate retirements (t20b); the §20 patterns, the Carrier's hangar launches
(t21); determinism (t22).

## As built (deviations from revision 3)
- **A second rule-4 speed-up.** With the pre-reject alone the interleaved gate time was B 197.159 / 197.46 s, A 198.36 / 198.193 s:
  A − B ≈ +0.97 s, over the 0.9 s line. Profiling `LayoutLint.check()` on level 1 (0.64 s) showed L9's sweep at 305 ms and L6's at
  112 ms, most of it `RouteTimeline.sample()`'s heading (`sample_baked_with_rotation()`) and its `RouteSample` allocation, which
  neither rule reads. `RouteTimeline.position_at(t)` returns `sample(t).position` by the same arithmetic (`sample()` itself is
  unchanged, so no runtime path changes); L6 and L9 call it. `tests/unit/test_route_timeline_position_at.gd` pins it to
  `sample().position` with `==` on synthetic shapes (straight, handles, holds with `speed_after`, eased legs, a loop, one point,
  none) and every template, mirrored; dropping the ease in `position_at()` fails it. The differential run was repeated with both
  changes (A/A identical in both trees, A/B identical, negative control 379 → 360 L9); level 1's `check()` ≈ 0.40 s (HEAD ≈ 1.07 s).
- **The converter's table printer** appended to copies of `PackedStringArray`s held in a Dictionary, so the bonus-drone and
  challenge tables printed empty in the first run; fixed before the tables were frozen (the layout's events were right all along).
- **Proof (a)** used normalised logs (ANSI codes and object instance ids stripped) compared as line multisets, with run-to-run
  variation taken within each tree (four HEAD runs, the two final-tree runs): outside the new files' own lines and the totals the
  differences are `test_engagement_deadline.gd`'s EMP source scan printing 8 Assault level sources instead of 7 (it now also reads
  `level_1_layout.tscn`), a `route_timeline.gd` backtrace line number moved by the inserted method, and lines that vary on unchanged
  HEAD too (the Hacker arc row's "nose worst", wall-clock probe figures).
- **Gate time** (GUT `Time`, interleaved, B on a clean `git archive HEAD` copy): B 197.159 / 197.460 / 196.983 / 198.130 s (mean
  197.43); final tree A 198.250 / 198.084 s (mean 198.17): A − B ≈ +0.74 s ≤ 0.9 s.
