VERDICT: CHANGES_REQUESTED

Independent review of `3-plan.md` (t20a), against epic §2.21.1 / §2.21.2 / §2.20 / §2.9 / §2.17 / §2.18 / §2.22 / §4.1, DECISIONS Phase 15 t7–t19 and
the code. I re-ran the spike (`--dry`) and a scratch copy of it under `/tmp/review_t20a/` (never writing into the repo) to measure lint time, test
the L9 pre-reject for bit-identity, measure the curve-sampling overshoot, and lint with the waves' list-order trigger times. Results:

- full `LayoutLint.check()` of the converted level 1: **1.04 s**, run three times, 0 errors, 418 warnings (L9 379, L12 39)
- L9 (`_check_lasers`) alone: **0.72 s**; with a 1 px AABB pre-reject: **0.29 s**, the 379 warnings identical in order and text
- instantiating the packed layout: 4 ms; `LayoutCompiler.compile()`: 10 ms (303 entries, 380 route copies); the director's `_build_sections()`: 4 ms (302 entries)
- with deep_space's two out-of-order waves moved to the time they actually fire (2.0 s and 3.0 s both become 3.5 s): still **0 errors**

The design is mostly sound. The equivalence-table triangle (rows 3 and 4) is a real, independent check, the L2 push matches the lint's
geometry, and the twin conversion matches `TwinLaserPairSpawn`. One problem predictably fails the run (finding 1), and the plan's
bit-identity argument for the speed-up is factually wrong (finding 2). Both are cheap to fix.

## Findings

1. **BLOCKING: the gate-time plan undercounts by about 1 s, and the conditional speed-up does not rescue it.**
   - The problem (3-plan.md:98, :116):
     - Row 1 lints the whole level (`lints with zero errors`), but the gate-time section prices the new file at "≈ 0.2 s".
     - `test_layout_lint.gd::test_every_layout_lints_with_zero_errors` (:776–789) lints the same file again.
     - Measured cost: two lints at 1.04 s each + about 0.15 s for the other rows ≈ **2.2 s**, against the 0.9 s line (0.6 × 1.5).
     - With the L9 pre-reject: 2 × about 0.61 s + 0.15 ≈ **1.4 s**, still over 0.9 s. The run then has to stop and report under §4.1.
   - Required:
     - Drop the lint from row 1. The existing sweep already gates zero errors on every `*_layout.tscn` under `res://assault`. Row 1 should assert only that the file sits where the sweep finds it (under `res://assault/`, name ends `_layout.tscn`), loads as an `AssaultLayout` with budget `level_1_budget.tres`, and holds ≥ 250 route copies (count them with `LayoutCompiler.copies()`, 10 ms).
     - Make the L9 pre-reject part of the plan, not conditional on a measurement. The sweep alone (1.04 s) plus the new file already exceeds 0.9 s.
     - Expected after both changes: sweep about +0.61 s, new file about +0.15 s ≈ 0.76 s.
     - Load and instantiate the layout once, in `before_all()`.

2. **The L9 pre-reject's bound is stated wrongly (3-plan.md:117–121); its 1 px margin is safe only for small bake intervals.**
   - Sampled positions do leave the control AABB:
     - `RouteTimeline._position_at()` (route_timeline.gd:141–142) calls `Curve2D.sample_baked(offset, true)`. That is a **cubic (Catmull-Rom) interpolation across the baked points**, not the Bézier itself, and it overshoots.
     - On the converted level 1, **65,818 of 679,132 samples (9.7 %) lie outside the AABB of the points plus their absolute handles**, by up to 0.266 px.
     - The claim "the sampled curve stays inside its Bézier control polygons" is false.
   - The true bound: Catmull-Rom's negative weights sum to at most t(1−t)/2 ≤ 1/8, and consecutive baked points are at most `bake_interval` apart. So the overshoot is at most `bake_interval / 8` per axis, 0.625 px at the default 5 px.
   - So the 1 px growth happens to keep level 1 identical (I verified it). It would silently drop warnings on a curve whose `bake_interval` is above 8 px, and the Curve2D inspector exposes that value to the owner.
   - Required:
     - State the correct bound.
     - Grow the box by `max(1.0, curve.bake_interval / 8.0 + 0.5)` (or simply by `bake_interval`; the cost difference is negligible).
     - Build the AABB from the copy's timeline curve, using `point + in` / `point + out` (absolute handles), then grow it by the hull rect exactly as the overlap test does (`Rect2(box.position + hull.position, box.size + hull.size)`).
     - Keep the differential run.
   - The idea itself is good: L9 is the only part of the lint the pre-reject touches, the loop's issue order (copies outer, strips inner, break on first hit) is unchanged by skipping strips that cannot hit, and L9 never samples past `total` (`b = minf(total, …)`), so exit overruns and dashes are outside its domain.

3. **The test never checks two explicit task requirements: "Carrier WORLD_X_VIEW_Y; bosses and structures OWN" (3-plan.md:98–113).**
   - Rows 3 and 4 compare `[section, trigger, delay, scene, p, formation]`, which is blind to anchor and motion.
   - The lint does not catch these mistakes either: L2 passes the Carrier under `VIEW_AT_SPAWN` as well, and L7 restricts only OWN, so a turret group or jammer written as ROUTE lints clean.
   - Required: add a cheap row.
     - In the compiled layout the OWN entries are exactly the fortress, the `assault_pair` turret group and the local jammer (3 entries).
     - The only anchor other than `VIEW_AT_SPAWN` is the Carrier's `WORLD_X_VIEW_Y`.
   - This holds unchanged across t20b, which compiles the same file.

4. **"Git keeps it" (§2.21.1 item 4) is not true as planned (3-plan.md:13, :138).**
   - The converter is created and deleted inside one run, and the harness commits only the end state. The source the frozen tables came from is therefore never in history.
   - Required: either commit once with the converter present (the gate is green with it: `test_project_load_integrity.gd` only calls `can_instantiate()` on a `.gd`, :191–206) and delete it in a second commit, or archive the source as text in this dossier (e.g. `convert_level1_layout.gd.txt`, which no `.gd` sweep picks up). Record which one in DECISIONS.
   - Also delete `tools/convert_level1_layout.gd.uid` if a `--import` or editor scan generated one while the converter existed. Finish with `git status` showing nothing under `tools/` (beyond `codegraph/`).

5. **Converter-internal metadata would be saved into the layout.**
   - The spike sets `set_meta(&"key")` and `set_meta(&"template")` on every templated spawn and never removes them; I confirmed both are still present at save time.
   - `PackedScene.pack()` writes them as `metadata/key` and `metadata/template` on about 300 nodes. The owner would see them in the inspector, and they go stale after t21's edits.
   - Required: remove all metadata before `pack()` (as is already done for `pair_b`), or decide to keep them as provenance and record that in DECISIONS.

6. **State the hand-fix count both ways (3-plan.md:75).**
   - The twin-pair fix moves two `LayoutSpawn`s (A and B), so the table is 8 old entries but **9 layout spawns**.
   - The epic counts "spawns" (only a formation's slot copies count as one). Both counts are under 10, so ESCALATE is not triggered.
   - Report "8 entries / 9 spawns" rather than "8 hand-fixed spawns".
   - The classification itself is right:
     - The 8 fixes are per-spawn route, speed or body changes, not rule changes.
     - The causes are named per template and edge.
     - Fallbacks and the converter cues are correctly kept out of the count (finding 10).

7. **The squad-id deviation is justified; keep it as logged.**
   - `squad_id` only feeds `WaveManager._resolve_squad()` → `entity.squad` (wave_manager.gd:206–216, :410–414).
   - Its only readers are brains (and the hangar, boss-bay and encounter code paths that start brains): `fighter.gd:29–53` hands it to `FighterBrain`, and the swarm and Gatling roots do the same.
   - No `*_route_actions.gd` or `assault/scenes/systems/routes/` file reads a squad, and a route ship's brain is suspended.
   - Re-adding the field would carry dead data. DECISIONS t7 already removed it from `LayoutSpawn`.
   - No change needed beyond the DECISIONS line the plan already lists.

8. **The equivalence design is sound and survives t20b. Two small hardenings.**
   - Why it is sound:
     - Rows 3 and 4 make a triangle: layout = table = live builder. Row 4 computes p independently, from `(640, 360) + 2 × base_offset` or route point 0, so a converter bug in p, delay or formation cannot hide in a self-consistent table.
     - After t20b, `_build_sections()` returns compiled entries (the pushed tender, two drones). The canon maps both forms to the same multiset.
     - The mutated-delay boundary proves row 3 can fail.
   - (a) Row 3 is a multiset, so it cannot see wave **order**. The runtime depends on that order (`WaveManager.advance()` fires in list order, wave_manager.gd:95–101: the 3.5 s wave fires before 2.0 s and 3.0 s). Add each section's ordered list of wave trigger times to `OLD_SECTIONS` and compare it in row 2.
   - (b) Row 6's wall branch keys on the node **name** `LaserWallWave` (3-plan.md:110–112), so a rename flips it to the post-t20b branch silently. Key it on "a node instancing `laser_wall.tscn`" (via `get_state()`). In the else branch, "no `LaserWallWave` node is left" is then a real check, not the branch condition restated.
   - Optional: before t20b, also check that each `OLD_BONUS_DRONES` / `OLD_CHALLENGES` (section, time) appears among `_build_schedules()`'s times. This is time-only, so it survives t20b, whose `_build_schedules()` reads the events. It gives the times an independent source; today they are frozen by the converter itself.

9. **The converter should refuse an entry field it does not carry, not only `movement` / `initial_props` (3-plan.md:25–26).**
   - Assert defaults for `rng_seed`, `mirror`, `train_count`, `spawn_name`, `anchor`, `motion`, `launch_routes`, `exit_mode` / `exit_time`, `look_*`.
   - Copy `formation` on every branch, or assert it is null for rails, OWN and the pair. The spike's rail branch drops it silently; level 1 has none today.
   - A non-default value would otherwise vanish with every row green.

10. **The converter-added cues are legitimate (DECISIONS t19: "the converter / author adds them on the spawn"); list them in the report with their judgement values.**
    - Twin pair:
      - The two bodies are exact translations ±210 of the placed midpoint body. This matches `TwinLaserPairSpawn.spawn_pair()` (±`rig_length / 2` along local x, twin_laser_pair_spawn.gd:40–46), so the drones stay 420 px apart in lockstep.
      - The 260 px hand-fixed midpoint is needed: t19's template lint was cue-less, so `twin_pair_wall_top`'s slide range never accounted for the 420 px rig.
    - Tender:
      - The two launch legs differ (282.8 vs 297.3 px at 280 px/s), so B arrives 0.05 s after A. `beam_on` at 1.0 s telegraphs while B is still about 17 px short.
      - Harmless: ACTIVE starts at 1.8 s, and route beams have no strain check. Say so, or make the legs symmetric.
    - Support (3-plan.md:53):
      - "Rides 120 px behind" is true only at the 2.0 s cue. The support template's stop is at view y 200 and the ram's at y 140, so from about 2.8 s the support holds **in front of** (below) its ram.
      - This is a nit of judgement, but the report should not describe it as "behind".
    - Carrier: deferring the hangar launches to t21 matches §2.22. Note in the report that between t20b and t21 the Carrier launches nothing; it launched up to 4 swarm drones before.

11. **Hand-offs to record in DECISIONS for t20b and t26.**
    - (a) `BONUS_DRONE`'s `position` is the route's point 0 in view pixels (`VIEW_AT_SPAWN`, (−40, 420) / (1320, 420)), and its direction is +x when x < 640. `LayoutEvent`'s own comment describes only the LASER_WALL meaning (anchor WORLD).
    - (b) `test_layout_lint.gd:780` says the vacuous-pass guard "becomes '>= 1 under assault/'" after t20a, but no existing test may be edited here. The conversion test covers that gap only until t21 deletes it; name who tightens the guard.
    - (c) The wave-order quirk persists in the layout. Record my measurement: with deep_space's 2.0 s and 3.0 s waves linted at the 3.5 s they actually fire, there are still 0 errors.

12. **Checked and fine.**
    - L2 push (3-plan.md:44–47):
      - It uses `LayoutLint.separation()`, the maximum of the four axis gaps (layout_lint.gd:678–681), against `spawn_views(anchor)` and the copy's hull.
      - A push along `edge_of(p)`'s normal grows the chosen axis gap 1:1, so the shortfall is exact for every formation copy.
      - The Carrier's anchor is set before the push.
      - The spike's single push (tender (40, −40) → (40, −56)) matches §2.21.1, and the Carrier needs none.
    - Fallbacks: `place()` (layout_timeline_model.gd:278–316) only replaces point 0 for "another edge", unmirrored. So the 30 fallbacks follow the unmirrored body. For example, the 92.0 s right-side sniper crosses to the upper-left corner. This is §2.20's rule as built, reported and not counted as hand fixes. Correct; list the visible effect for the owner.
    - UIDs:
      - Stripping is legal (the fixture precedent).
      - The UID-strip canaries are absolute floors (358 ≥ 250 references, 96 ≥ 75 declaring files), so one UID-less file cannot trip them.
      - No UID is typed.
    - `test_engagement_deadline.gd`'s EMP source scan (:1242–1290) will now read `level_1_layout.tscn`. None of its needles (`emp_zone.tscn`, `EmpZone`, `emp_mine`, `EMP_MINE`, `sector_jammer`, `SECTOR_JAMMER`, a non-zero `w_emp`) occur in what the converter writes. The local jammer is `jamming_structure.tscn`.
    - Ownership for `pack()` is set by `LayoutTimelineModel.attach()` and `add_spawn()`.
    - The layout nodes' runtime code is editor-guarded, so the load-integrity instantiate should be clean. Build step 2 verifies this.
    - The director, `level_1.tscn` and every existing test stay untouched. The only production edit, `LayoutLint._check_lasers`, is sanctioned by gate-time rule 4.

## Round 2
VERDICT: CHANGES_REQUESTED

Independent review of revision 2 of `3-plan.md`. Checked against the code (`layout_lint.gd`, `route_timeline.gd`, `enemy_route.gd`, `layout_compiler.gd`,
`test_layout_lint.gd`, `level_1.tscn`, `level_1_director.gd`, `test_level1_laser_columns.gd`, `tests/README.md` → *Gate time*), the spike (`--dry` only:
0 errors, 418 warnings, 1 push, 8 / 9 hand fixes, lint 1.35 s), and three throw-away probes, none of them in the repo. Two ran in an empty Godot 4.6.3
project under `/tmp/review2/proj`: baked-point spacing and `sample_baked(o, true)` overshoot over random and adversarial curves. One ran read-only
against the repo: the control-leg lengths of the 23 templates.

Every round-1 finding is resolved in substance; the table below gives the status of each. The design is sound and survives t20b. Two required changes
remain, both cheap. The first is the gate-time measurement and the rule-4 proof protocol, which as written would hide the task's own cost. The second is
the pre-reject bound, whose premise is false in Godot 4.6, although its margin is safe for level 1. A round 3 needs to check only findings 1 and 2.

### Round-1 findings: status
| R1 | Status |
|---|---|
| 1 gate time | Resolved in design: row 1 no longer lints (3-plan.md:117–120), the pre-reject is unconditional (:143–144), and the layout is loaded once (:104). The measurement protocol is still wrong: see finding 1 below |
| 2 bound | The text, the formula, the absolute handles, the hull growth and the differential run are adopted (:144–154). The premise "consecutive baked points are at most `bake_interval` apart" is false: see finding 2 |
| 3 motion / anchor | Resolved: row 5 (:128–129) |
| 4 git keeps it | Resolved: `.gd.txt` archive, delete, `.uid`, `git status` (:98–101). `"convert_level1_layout.gd.txt".ends_with(".gd")` is false, so no `.gd` sweep reads it |
| 5 metadata | Resolved (:94). No layout or dock code reads node metadata (`grep set_meta/get_meta/has_meta` over `assault/layout`, `addons/assault_layout` and `routes/` finds nothing), so stripping everything is safe |
| 6 count | Resolved: "8 old entries / 9 layout spawns" (:88). I re-counted from the table and the dry run |
| 7 squad id | Unchanged, as it should be (:158–159) |
| 8 equivalence | Resolved. (a) Ordered trigger lists are in `OLD_SECTIONS` and row 2. (b) Row 8 keys on the instanced scene: `level_1.tscn:4` / `:46` instance `laser_wall.tscn` directly, so the pre-t20b branch is the one taken today. The optional time check is in row 7 |
| 9 field guards | Resolved, except `route` (finding 4) |
| 10 cues | Resolved: symmetric tender legs, the support described as in front from about 2.8 s, and the Carrier's missing launches stated (:60–67) |
| 11 hand-offs | Resolved: (a), (b) and (c), plus the Carrier (:166–169) |

### Findings

1. **BLOCKING: the gate-time pair is measured against the wrong baseline, and the rule-4 proof is thinner than `tests/README.md` requires (3-plan.md:152–155, :176–178).**
   - **The baseline.** Build step 4 takes its "before" on "the tree with the layout and the test but the old lint". That tree already carries the
     task's whole cost (about +1.04 s for the sweep's lint of level 1, plus the new file). The recorded pair would therefore show a *decrease* of about
     0.43 s, and the §4.1 check (≤ 0.6 × 1.5 = 0.9 s, else ESCALATE) would never see the task's real Δ, which is about +0.76 s by the plan's own
     estimate.
   - **Required for the baseline.**
     - Take B on a clean `git archive HEAD` copy, as every Phase 15 entry does (`tests/README.md:943`, `:1327`, `:1329`, `:1333`), and A on the final tree.
     - Judge the 0.9 s line on A − B.
     - Report the speed-up's own effect separately: `LayoutLint.check()` wall time on `level_1_layout.tscn`, old against new, or an extra run of the
       intermediate tree.
     - Note in the estimate that the other sweeps now also read the new file: the load-integrity load and instantiate, the UID text parse, the
       collision-layer names, the EMP source scan and the boss-rules pre-filter. Each is small, but the margin is only about 0.14 s. If A − B > 0.9 s,
       the run stops with ESCALATE.
   - **The proof.** Rule 4 (`tests/README.md:438–453`) requires two proofs, recorded in README and DECISIONS:
     - (a) the whole suite's printed `gut.p` lines, byte-identical between the HEAD copy (run twice) and the changed tree;
     - (b) a differential run with **three controls**: A/A, A/B, and a **negative control** that must show mismatches.
   - The plan names only an A/B of `check()` output.
   - **Required for the proof.**
     - State (a).
     - State the A/A of `check()`. It is trivially deterministic, but it is cheap and the rule asks for it.
     - State a negative control, for example the pre-reject **without** the hull growth, which must drop L9 warnings on level 1. A margin of 0 is not a
       usable control: it may drop nothing, because the overshoot sliver is ≤ 0.27 px.

2. **BLOCKING (a one-line text and formula fix): the bound's premise is false in Godot 4.6 (3-plan.md:146–149).**
   - **What is right.**
     - `_sample_baked(..., cubic=true)` is uniform Catmull-Rom over the baked points.
     - The negative weights are −t(1−t)²/2 and −t²(1−t)/2. Each is no larger in magnitude than its neighbour's positive weight, so a sample exceeds
       max(from, to) on an axis by at most (|w_pre| + |w_post|) × spacing ≤ spacing / 8.
     - The first and last baked intervals duplicate the end point (`pre = r[idx]`, `post = r[idx+1]`), so they are tighter, not looser.
     - The last baked point is exactly the curve's end point: 0 mismatches in 2400 curves.
     - Baked points lie on the Bézier, inside the hull of its control points, and `point ± handle` covers that hull.
     - `drawable_route()` → `translated()` keeps `bake_interval` (enemy_route.gd:56), and so do `mirrored()` (:40) and `route_from_path()` (layout_compiler.gd:75).
   - **What is false.** `Curve2D._bake()` bisects each Bézier segment while a chord exceeds `bake_interval`, but **at most 10 levels deep (1024 pieces
     per segment)**. Measured on 4.6.3:

     | Curve | Max baked spacing |
     |---|---|
     | straight 5000 px leg, bake 5 | 7.32 px |
     | straight 6000 px leg, bake 5 | 8.79 px |
     | straight 10000 px leg, bake 5 | 14.65 px |
     | random curves, bake 0.5 | 7.3 × bake_interval |
     | random curves, bake 1.0 | 3.7 × bake_interval |

   - **Consequence.**
     - An adversarial search (4000 hairpins) found an overshoot of **1.258 px against the plan's 1.0 px margin** at bake 1.0, with a ≈ 6000 px out handle.
     - The margin is safe for level 1 and every template. Their bake interval is 5, and the longest control leg is 1780 px (`sniper_corner_shot_top`),
       which gives a depth-cap spacing bound of at most 5.21 px. The differential run will confirm this.
     - It is not safe in general. The lint now also runs on owner-drawn layouts (t21, the dock), where a dropped L9 warning would go unseen.
   - **Required.** Per copy, use s = max(`bake_interval`, 3 × the longest control-polygon leg / 1024) and grow the box by max(1.0, s / 8 + 0.5).
     - The control-polygon legs of each segment are |out_i|, |(P_{i+1} + in_{i+1}) − (P_i + out_i)| and |in_{i+1}|.
     - The bound holds because |B′| ≤ 3 × the longest leg, and a depth-10 leaf spans 1/1024 of t.
     - The cost is O(points) per copy, which is negligible.
     - Correct the sentence in the plan and the DECISIONS / README text.

3. **Zero-size hull (fold into finding 2; not blocking).**
   - **The gap.**
     - The hit test is `strip.intersects(Rect2(c + hull.position, hull.size), true) or (hull.size == ZERO and strip.has_point(c))` (layout_lint.gd:410–411).
     - The `has_point` branch tests **c**, not c + `hull.position`.
     - The plan's box is shifted by `hull.position`, so it covers that branch only when `hull.position` is zero. That holds for `hull_rect()`'s no-shape
       fallback (`Rect2()`, :156). It fails for a degenerate shape at an offset, such as a zero-radius circle, a zero-scale `CollisionShape2D` at a
       non-zero position, or a degenerate `SegmentShape2D`.
     - No shipped scene has one.
   - **Fix.** When `hull.size == ZERO`, pre-reject against the union of the shifted box and the grown AABB itself.
   - **The rest of `_check_lasers` is covered.**
     - Inclusive `intersects` is monotone under containment.
     - The column strips are finite: ±1e9 and 2e9 are exact in float32.
     - INF appears only in the time window, which `minf(total, …)` clamps before any sampling.
     - `sample()` has no side effects: the curve is baked in `RouteTimeline._init()`.
     - Skipping a strip that cannot hit leaves the issue order and every message (`start + t`) unchanged.
     - `RouteTimeline` exposes no curve getter, so build the AABB from `copy["route"].curve`. It has the same points and handles as the timeline's
       `drawable_route()` copy.

4. **Converter guards (not blocking, 3-plan.md:29–33).**
   - The `route` field must be refused off its branch: non-null on a template, OWN or pair entry, or not a two-point curve on a rail. Otherwise a future
     `.route()` on a fighter would be replaced by a template silently.
   - An entry whose scene is in no branch (rail, OWN, pair, family table) must also be refused, not skipped.

5. **The t20b dependency of rows 4 and 7 (not blocking).**
   - Both call `_build_sections()` / `_build_schedules()` on an off-tree `.new()` director and read `{section: [{time, …}]}`.
   - t20b is already held to that shape by `test_level1_laser_columns.gd:20–33` / `:62–74`, whose schedule rows stay unedited (§2.21.2 item 2), so the
     new rows are safe.
   - Name the dependency in the t20b hand-off anyway, so that t20b knows this file pins it too.
   - The test must free the director it builds (rows 4 and 7) and the layout instance (`after_all()`). Build step 5's `check-test-leaks.sh` would
     catch a miss.

6. **New since the spike (not blocking).**
   - The symmetric tender legs (:60–62) were never linted: the spike's legs were (−200, 200) / (220, 200), convert_level1_layout.gd:294. Build step 1's
     dry run is their first lint.
   - If they change the error set, fix the cue (it is not a hand fix) and report it.
   - The spike's `-s` run prints `SCRIPT ERROR … CameraShake` compile lines before it runs, and leaks at exit. Build step 2's "no engine error" must
     therefore come from a separate headless load of the saved file, not from the converter's log.

### Checked and fine
- The post-t20b branches of rows 2–8.
  - §2.21.2 keeps `laser_column_schedule()` static and `_build_sections()` / `_build_schedules()` callable off-tree.
  - The canon maps the old twin-pair and tender rows onto the compiled ones.
  - Row 8 holds once `level_1.tscn` loses the node.
- UID-less scenes already exist under `assault/` (e.g. `twin_laser_drone.tscn`, `laser_tender.tscn`), so the stripped file is not an outlier.
- `compile_spawn()` sets `spawn_name` and `base_offset` for every entry (layout_compiler.gd:228–247). Row 4's p rule (route point 0, else base_offset)
  therefore works for OWN entries, which carry a one-point route, and for both forms of the director.
- Launch paths compile relative to their own point 0 (:237–241), so drawing them from the hold point in spawn coordinates is correct.

## Round 3
VERDICT: APPROVED

Independent review of revision 3 of `3-plan.md`, limited to round 2's findings 1–6 and anything revision 3 introduced. Checked
against `tests/README.md` → *Gate time* rule 4 (:438–456) and the Phase 15 entries (:930–947, :1327–1345), `scripts/gate-time.sh`,
`layout_lint.gd` `_check_lasers()` (:372–419), `route_timeline.gd`, `enemy_route.gd`, `layout_compiler.gd`, `wave_builder.gd` and
`test_engagement_deadline.gd`. One throw-away probe ran in an empty Godot 4.6.3 project under `/tmp/r3probe/`, outside the repo. It
tested the R2.2 bound on 6500 curves with 39.4 M `Curve2D.sample_baked(offset, true)` samples:
- 3000 random curves: 2–5 points, handles 0–8000 px, `bake_interval` 0.25–60;
- 3000 adversarial hairpins, out / in handles up to 9000 px;
- 500 straight legs up to 12000 px.

Nothing is blocking. Round 2's findings 1 and 2 are resolved, and 3–6 are folded in. Below are build-time notes the implementer should
act on. None of them changes the design.

### Findings

1. **R2.1 (gate time and the rule-4 proof): resolved.** Non-blocking build notes follow.
   - **What is now right.**
     - B comes from a clean `git archive HEAD` copy and A from the final tree, and the 0.9 s line is judged on A − B
       (3-plan.md:179–184). This matches every Phase 15 entry, and it is the right baseline, because B carries none of the task's cost.
     - The speed-up's own effect is reported separately (`check()` wall time old against new, in the differential copies).
     - The other sweeps that now read the new file are named.
     - A − B > 0.9 s stops the run with ESCALATE.
     - Proof (a) runs HEAD twice and the final tree once (:170–172).
     - Proof (b) has A/A, A/B and a negative control that is not the void "margin 0" (:173–177).
     - (b)'s old tree is the final tree with only `layout_lint.gd` swapped back. That is necessary, since HEAD has no level-1 layout. Keep it that way.
   - **(a) Interleave the runs; do not judge on a single pair.**
     - The epic asks for "an interleaved before / after pair" (epic 3-plan.md:88, :1054).
     - The plan's expected Δ, 0.76–0.85 s, is within 0.05–0.14 s of the line. Run noise in this suite is about ±1 s: t4 says
       "inside the ±1 s run noise" (README:945), and t8's two B runs read 192.45 and 195.17 s (README:1333).
     - So one B and one A cannot decide ESCALATE either way.
     - Run B, A, B, A. The two B runs double as proof (a)'s "HEAD twice".
     - Judge on the means.
     - If the mean Δ is within noise of 0.9 s, attribute it with junit testcase sums before stopping, as t5 did (README:947). That means
       the new file, plus `test_layout_lint.gd`'s change, plus the sweeps.
   - **(b) `scripts/gate-time.sh` cannot capture the printed lines.**
     - It writes the GUT log to a `mktemp -d` directory and deletes it on exit (`trap 'rm -rf "$TMP"' EXIT`, gate-time.sh:12–13,
       :25–26). So "also capturing the printed lines for proof (a)" (3-plan.md:213) cannot come from that script.
     - Capture each run's GUT output separately, with a plain `godot … gut_cmdln.gd …` run tee'd to `/tmp`, or the saved
       `/agent/verify.sh` output.
     - Do not edit the script for this.
   - **(c) Proof (a) has one more expected difference than the plan names.**
     - Compare `gut.p` lines, which is what rule 4 says (README:442–444), not GUT's own headers and totals. The test counts differ by
       construction.
     - Apart from the new file's own lines, `test_engagement_deadline.gd:1295` prints `scanned %d Assault level sources`. It counts
       every `.tscn` / `.gd` under `LEVELS_DIR` = `res://assault/scenes/levels/` (:1164, :1242–1260), so it rises by exactly 1 when
       `level_1_layout.tscn` lands.
     - No other `gut.p` counts files the task adds. I swept the suite: `test_boss_phase_rules.gd:71` pre-filters on the driver
       script, which the layout does not name, and `test_layout_lint.gd`, `test_project_load_integrity.gd` and
       `test_resource_uid_integrity.gd` print nothing.
     - Name these exceptions in advance. Any other difference fails the proof.
   - **(d) Name a fallback negative control before running.**
     - "Without the hull growth" will very likely drop some of level 1's 379 L9 warnings (a hull-only overlap near a column), but
       nothing guarantees it.
     - A control that drops nothing voids (b). Before the run, write down a fallback that certainly changes level 1's L9 dump, for
       example a box from the points alone without handles, or g = −8 px. Record which control was used.
     - Any L9 change is "a perturbation the suite's own asserts miss" (README:452–453), because the sweep gates errors only and L9 is
       WARNING-only.

2. **R2.2 (the bound): resolved. The formula is sound, and the 0.5 px slack is ample.**
   - **Derivation, checked against 4.6.**
     - `_sample_baked(…, cubic=true)` is uniform Catmull-Rom.
     - With M = max(from, to) on an axis, x − M ≤ |w_pre|·|from − pre| + |w_post|·|to − post|. This uses |w_pre| ≤ w_from and
       |w_post| ≤ w_to on [0, 1]: the ratios are t(1−t)/(2+2t−3t²) and t(1−t)/(1+4t−3t²).
     - That is ≤ t(1−t)/2 × the larger *adjacent* baked spacing ≤ s/8.
     - Consecutive baked points are the ends of one bisection leaf. A leaf either stopped on its chord (≤ `bake_interval`) or at depth
       10, where Δt = 1/1024 and chord ≤ ∫|B′| ≤ 3·Lmax/1024, because B′ is a convex combination of 3 × the three control legs.
     - Across a segment boundary the neighbours are still leaf ends, and Lmax is taken over the whole copy, so s bounds every spacing.
     - Loops whose chord is small and that skip their arc do not matter: the bound is on baked points, which lie on the Bézier.
   - **Measured** (6500 curves, 39.4 M samples):
     - Baked spacing never exceeded s (max ratio 1.000).
     - The worst overshoot outside the points-plus-handles AABB was 3.56 px, 0.44 g (bake 60, s/8 = 7.5).
     - The worst "overshoot − (measured max spacing)/8" was **−0.009 px**. float32 error never used up even the analytic bound, so
       the 0.5 px slack is unused margin for view-pixel coordinates.
   - **Positions L9 can see** come only from `_position_at()` (route_timeline.gd:111, :125, :141–142) or point 0 (:99–102).
     - An empty curve is skipped before any copy is built (layout_lint.gd:89–90).
     - `_position_at()` clamps the offset to [0, `_length`], so `_find_interval`'s out-of-range error path, which returns (0, 0), is
       unreachable.
   - **R2.3, zero-size hull.** The plan's two-test form (:163–164) is correct, and tighter than a union rect: skip only when
     `not strip.intersects(hit_box, true) and not strip.intersects(aabb, true)`. `has_point(c)` with c in the grown `aabb` implies the
     inclusive `intersects`.
   - **Two text nits for the README / DECISIONS wording.**
     - :157 says the overshoot is bounded by "their spacing". It is the two *adjacent* intervals' spacings (pre→from, to→post), not
       from→to. The formula is unaffected, because s bounds all of them.
     - :161–162, "Level 1 and every template … longest leg 1780 px", is the templates' measured figure. The converted level's
       fallback first legs were not measured (`place()` replaces point 0 on another edge). Neither were the rails, which reach about
       1640 px (straight_route to the 1608 × 1608 rect, wave_builder.gd:213–219). This is harmless, because s and g are computed per
       copy. Say "every template", or quote the dry run's figure.

3. **R2.4–R2.6: folded in.**
   - R2.4: the `route` guards per branch, and refusing a scene that fits no branch (3-plan.md:35–37).
   - R2.5: the t20b hand-off naming rows 4 and 7 and the `{section: [{time, …}]}` shape (:198–200), plus the test teardown: the
     director freed per row and the layout in `after_all()` (:207–208). Build step 6's `check-test-leaks.sh` (:214) backs it up.
   - R2.6: the tender legs' first lint in the dry run (:67–68, :203–204), and the separate headless load of the saved file (:205–206).

4. **Nothing new is blocking. The pre-reject fits `_check_lasers()` as written.**
   - The aabb, g and `hit_box` are built once per copy, before `for s: Array in strips` (layout_lint.gd:401).
   - The per-strip skip can sit before or after the `a > b` window check (:404–406), with identical output.
   - The inner `break` (:415, and :417 at `b`) leaves only the `while`, so each (copy, strip) gives at most one warning. A skipped strip had no hit,
     so the issue order, the messages and `start + t` are unchanged.
   - The copy's `route` is exactly what the timeline bakes:
     - Formation and mirror copies come from `translated()` / `mirrored()`, which copy the points and handles and keep
       `bake_interval` (enemy_route.gd:36–60, layout_compiler.gd:146–163).
     - The timeline is built from `drawable_route(route)` = `translated(Vector2.ZERO)` (layout_compiler.gd:169–170;
       layout_lint.gd:628), which gives identical baked points.
   - Building the aabb from `copy["route"].curve` is therefore exact.
