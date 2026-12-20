VERDICT: CHANGES_REQUESTED

Review of `3-plan.md` (+ `1-context.md`, `2-research.md`, `tasks.json`) for epic `cmug256uq0059m52wv34kmb52`, Phase 15 of the enemy rework.
I checked the plan's claims against the code at `354f09e`, `DECISIONS.md` (the Phase 1–14 as-built sections and the Phase 15 section the planner appended), and `tests/README.md` → *Gate time*.

**What holds up.** The scope check is accurate. Every level-1 enemy line is already off rails. The only `.move()` lines left are the 9 `b.ally()` lines and the 40 asteroid lines (25 big, 15 small, `level_1_director.gd:573–636`). Level 2 is referenced by nothing except its own `.tscn`. `WORLD_SCALE` is read at runtime only by `wave_manager.gd:194` and `enemy_path_mover.gd:83/89`. Sixteen brains override `on_suspended()`. `BulletPool` resolves `get_parent().get_parent()` (`bullet_pool.gd:66`). The six `world_anchored_x` subtractions are where the plan says they are. Only Fighter, Swarm Drone and Gatling Interceptor declare `squad`. The encounter catalog gives a squad id only to those three families (`encounter_catalog.gd:145–250`).

The WORLD_SCALE tension is handled explicitly and consistently. *For every task* says the constant lives only in the spawn-layout conversion. t8's sweep 2 enforces that. The Phase 15 section of DECISIONS records it, and t25 updates CLAUDE.md. The design-unit authoring convention itself is kept: `.drift()` takes design units and they are scaled once, in `WaveManager`. Every recorded decision the plan changes (Ph4 sniper, Ph10 carrier CROSS, the Ph12 deferral, the Ph14 "comms null in Assault" rule, the Ph3 X1 rule) is logged, not changed silently. The research has real tradeoff tables. Deleting level 2 and moving only `base_enemy.gd` are both justified.

Seven blocking findings remain:
- the gate-time arithmetic does not close;
- one design hole in t10;
- one internal contradiction in t5;
- two §20 designs (t17, t18) that are under-specified against the real geometry;
- one unacknowledged reinvention (t4);
- one missing permission to edit frozen gates (t6, t8).

Most of the fixes are cheap.

## Blocking

**1. The gate-time arithmetic does not close (t1, all tasks).** `3-plan.md:15` (≈ 19 s spent), `:106–114` (t1 must free ≥ 12 s), `:507–537` (allotments; "Sum ≈ 21 s").
- Phase 14 closed at 233.82 s (`tests/README.md:1300`). The allotments in §4.1 add up to ≈ 18.9 s; the summary says 19 s and §4.1 says 21 s.
- If t1 frees exactly the required 12 s, the phase lands at 233.82 − 12 + 18.9…21 = **240.7–242.8 s**. That is over both the 240 s ceiling and the 237 s escalation line.
- §2.2's fallback is to drop t20, t22 and t24 (3.5 s together). That still ends at ≈ 237.2 s.
- The "deleted rail rows" credit is not measured anywhere.
- The last gate-room task (Ph14 t1, `tests/README.md:836–845`) found only 5.64 s, because rules 1–3 had nothing left. So t1 stopping short of 12 s is a likely outcome, not a corner case.

Fix:
- Derive t1's threshold from the arithmetic. It needs ≥ 233.82 + allotments − 237, which is ≈ 18 s, minus a credit for the rail-row deletions that t1 itself measures (run the gate once with `test_enemy_path_mover.gd` and the rail rows deselected).
- Reconcile the 19 s and 21 s figures.
- Name, now, a drop order that actually closes under 237 s at the 12 s floor. For example, which of t15 / t19 / t20 slips, not only t24 / t22 / t20.

**2. t10: rule 2 silently moves boss-escort bullets out of their escort container.** `3-plan.md:258–272`, `global/boss/escort_container.gd:4–8, 29–33`, `global/boss/boss_reinforcements.gd:333–358`.
- Boss escorts live in a `<boss>Escorts` `Node2D` under the enemy container.
- The class doc says, and the design relies on it: "Escort pools resolve their container as the escort's parent, so escort bullets and explosion particles live and die here too."
- Once `WaveManager.enemy_container` joins `projectile_container`, rule 2 ("nearest ancestor in the group", checked before the grandparent fallback) resolves an escort's pool to the enemy container. That is a behaviour change.
- The differential list in §2.10 covers wave enemy, turret mount, core ring, ally, racer and Open Space member. It omits escorts (fortress `BossReinforcements` and the dreadnought's `ON_OWN_DESTROYED` bays), so nothing would catch it.
- The "join only where proven" guard would then either keep the enemy container out of the group (E §7 left half-done) or be missed.

Fix:
- `EscortContainer.ensure()` adds the container to `BulletPool.CONTAINER_GROUP`. It is the nearer ancestor, so rule 2 resolves it, which equals today's grandparent.
- Add fortress-escort and dreadnought-bay rows to the spawner-kind differential.
- Add a row that killing the boss still frees in-flight escort rounds with the container.

**3. t5 contradicts the LinearDrift free rule (t4, t5).** `3-plan.md:147–149` vs `:189–190`; `level_1_director.gd:186–223`.
- §2.5 frees a drift host once it has been inside `projectile_world_rect()` (x −164…1444) and left it.
- The bonus drone spawns at x = 640 + offset.x ∓ 680, i.e. −40 (or 1320) at rest. That is already inside the rect.
- At 1120 px/s it leaves after ≈ 1.3 s.
- Yet t5's row and acceptance criterion require "the free at 4.0 s ± one tick", which is the rail's `FREE_ON_DURATION`, which ignored the screen.
- As specified, the row cannot pass.

Fix, either of:
- Give `LinearDrift` an export (e.g. `free_on_world_exit`, default true) that the bonus drone turns off, keeping the 4.0 s life bit-identical.
- Or change t5's expectation to "freed on leaving the world rect, ≤ 4.0 s" and record it as a characterization change in DECISIONS (ScoreTracker: `counts_as_escape` is false, so no score change; say so).

**4. t17: in-view firing points are geometrically narrow, and the main row can pass vacuously.** `3-plan.md:369–371, 386–392`; `sniper_config.gd:30–33`; `sniper_brain.gd:61, 462–473, 506–527`; `arena_camera.gd:131–147`.
- Assault candidates sit at `assault_preferred_range` 680 ± 80 px from the player.
- The camera centres the player (deadzone 40 × 30), so `view_rect().grow(−48)` has half-extents 592 × 312 around the player.
- The farthest point of that rect is ≈ 669 px away. Only candidates at ≈ 55–70° bearings and 600–669 px range survive, i.e. near the four corners.
- The 90°, ±135° and 180° seeds never survive. `nearest_firing_point()` clamped into the view returns points well inside the preferred range.
- None of this is analysed. The headline row "every round of a 60 s run fired with the hull inside the view" also holds if the sniper fires zero rounds.

Fix:
- In §2.17, state the geometry and decide. Either an Assault range bounded by the view (a config field such as `min(assault_preferred_range, view half-diagonal − view_fire_margin − hull)`), or accept corner-only firing and say so.
- Add non-vacuity assertions: at least N rounds fired over the 60 s run, a minimum `choose_firing_point()` success rate, and a shots-per-life floor against today's.
- Name the sniper attack-in-budget rows (`test_sniper.gd`, "reaches AIM before its budget expires from every level-1 spawn class") among t17's gates. The (±500, 50) spawns start 460 px outside the view and now also pay the 1.0 s grace.

**5. t18: the lower lane can put the fighter's run under the view, breaking the plan's own F2 rule.** `3-plan.md:61, 396–401`; `fighter_brain.gd:698–707, 731–740`; `fighter_config.tres:15–16`.
- The 29.0 s wave's fighter is a solo. A solo's reaction flank flies the outer lane: `pass_offset` 160 + 2 × `flank_lane_gap` 100 = **360 px**.
- With the player at the view centre that is exactly the view's bottom edge (half-height 360). It is below the view whenever the player sits in the lower deadzone or the camera lags.
- The proposed mirror tests only the corridor bottom (`rect.end.y`, which is 380 px below the resting view), not the view.
- The fighter has no fire-in-view gate (`1-context.md:43`).
- The plan's fairness rule says "an Assault shooter changed in this phase fires only with its hull inside `view_rect()`", but t18 changes the fighter and adds no such gate.

Fix:
- The lower lane must fit inside `EnemyWorld.view_rect()`: mirror or shrink when `anchor.y + |l| + hull > view.end.y`.
- And/or add the fighter's in-view fire gate for that pass.
- Add rows: a solo's lower lane with the player at the view centre and in the lower deadzone, with no round fired from outside the view.

**6. t4: `LinearDrift` re-implements `AssaultDrift` without acknowledging it.** `3-plan.md:137–150`; `global/components/assault_drift.gd`.
- `AssaultDrift` is already the shared component for this job: a child `Node`, a position write on a mover-less host, hand-tickable `step()`, a world-rect free with no camera read, and a `velocity()` accessor. Eight structure scenes use it.
- `LinearDrift` is the same thing plus a vector velocity, facing, `max_life` and a seen-then-out latch.
- `1-context.md:40, 53` names `AssaultDrift` as "the model for asteroid / ally replacement motion", but §2.5 never mentions it. §2.5's "why not a brain" paragraph rejects only option A.

Fix, either of:
- Generalize `AssaultDrift` (vector velocity, `face_motion`, `max_life`, seen-latch; structures keep `(0, speed)`, Assault-only, free below the rect, proven bit-identical by `test_defense_turret.gd` / `test_laser_fence.gd` unedited).
- Or add a paragraph giving the concrete reason for a second component (e.g. Open Space behaviour, the different free rule) and cross-reference the two in both class docs.

**7. t6 / t8 delete APIs that frozen-gate files still call, without permission to edit those files.** `3-plan.md:35–38` ("frozen gates stay green unedited"), `:221–231`.

Besides the rail-lifetime models, these will stop compiling or lose their subject once `.move()`, `b.straight()`, `MovementResource`, `EnemyPathMover.ExitMode` (t8) and `aim_mode` / `shoot_*()` (t6) are deleted:
- `test_level1_fighter_spawns.gd:521` `test_a_fighter_line_given_move_again_fails_the_pin`, and its pin rows' `aim_mode` / `free_after` / `movement` columns (`:93ff`) with their extraction code;
- `test_level1_drone_spawns.gd:272` `test_a_drone_line_regiven_a_move_fails_the_pin`;
- `test_level1_heavy_spawns.gd:158–161`: `_LEGACY_ROWS` built with `b.straight(42/36)`, the per-run legacy-peak recompute at `:206`, and the boundary at `:341`;
- the specialist pin's "a `.move()` put back" boundary and its `aim_mode` extraction (`test_level1_specialist_spawns.gd:340`).

An unattended agent under "unedited" will ESCALATE.

Fix:
- List these rows and columns in §2.7 / §2.8.
- State that they are deleted or rewritten: the `.move()` boundaries move into `test_no_rails.gd`, and the `aim_mode` / `free_after` / `movement` columns are dropped with an "absent key" assertion.
- State that `_LEGACY_PEAK_*` stay as frozen literals, and that this is the sanctioned edit of those files.

## Minor

**8. planSections gaps.**
- t5 lists only 2.6, but its text says "Differential row as in t4" and relies on the LinearDrift API and spawn field. Add 2.5 and 2.3 (the pins it switches).
- t15's §2.15 opens with "Same rules as §2.14". Add 2.14.
- t17 edits the same `choose_firing_point()` filter t14 adds stations to. Add 2.14.
- t18's acceptance asserts sniper in-view rounds and HIDE counts from §2.17 ("t17's rows"). Add 2.17.
- t4 switches `_line_motion()` from §2.3. Add 2.3.

**9. Dependencies.**
- t24 depends only on t1, but it is "only if gate room remains after t1–t23" (`3-plan.md:474`, §3 "optional, last"). Make it depend on t23, or on all of t1–t23.
- t14 changes `sniper_brain.gd` / `test_sniper.gd`, which t6 also edits. §3's own reason for t7 ("edits the same brains' `on_suspended()`") applies to t6 for the sniper. Add t6.
- t10 and t16 edit `wave_manager.gd` (group join; `_physics_process` flush, `_group_comms`) alongside t4 / t5 / t8 / t9, but depend only on t1. §3 asks for "one `_spawn_ship()` edit at a time". Make t16 depend on t9, and t10 on t8.

**10. t21 tolerances will likely produce a spurious ESCALATE.** `3-plan.md:448–453`; `ram_corvette_brain.gd:499–541`; `ram_corvette_config.tres:21–31`.
- `charge_point = pos + aim_dir × _aim_distance`, where `aim_dir` turns at `windup_track_rate` 0.8 rad/s. So the frozen point is not P̂ within "one tick of motion" (5 px) when the player crosses at 300 px/s.
- With the 240 / 240 approach offset and a lead of up to 0.6 s × 300 = 180 px, the heading is ≈ 14° off vertical when the player moves toward the ram's side and ≈ 60° away from it. Both fall outside or on the edge of the 20–60° window.

Fix:
- Assert against `aim_point` at the freeze tick, with a tolerance derived from the turn-rate bound.
- Place the ram on a fixed side relative to the motion.
- Derive the angle window from the config.

**11. t19 / t20 panning rows assume a camera slower than the boss.** `3-plan.md:416–427, 436–443`; `move_state.gd:20` (player 360 px/s); `arena_camera.gd:144` (follow 12/s).
- The carrier follows `hold_y` at ≤ 110 px/s and the fortress at 90 px/s. The camera follows a 360 px/s player.
- "Hull centre inside the view every tick of HOLD" and "stays in the view" therefore hold only for a slow stub.

Fix: specify the stub's pan speed (the player's cruise speed) and assert §20's wording, i.e. the hull rect intersects the view, plus a bounded lag.

**12. t19 vs the 98.0 s laser set.**
- planet_approach's 98.0 s columns are [450, 850] (`level_1_director.gd:125`), and 850 lies inside the carrier's 620–880 sweep.
- The estimated worst life of ≈ 32 s from 65.0 s ends ≈ 97 s, about one second before that set (plus its warning) can matter.
- Say plainly that the life must end before 98.0 s + the warning time. The first lever (hold 14 → 10 s) is the expected outcome if the measurement says otherwise; it should not come as a surprise in the `_carrier_column_conflicts()` re-run.

**13. t12's sweep universe is undefined.** `3-plan.md:291–299`.
- Player projectiles share the directory: `Bullet`, `homing_missile`, `WarheadMissile` and `PiercingBeam` under `assault/scenes/projectiles/`. A "new projectile root class fails until classified" rule needs a defined universe and a player-owned class list.
- The rounds are inherited scenes (`pulse_round.tscn`: `instance=ExtResource(...)`). The derived scene's `get_state()` alone does not carry the base's root script, or an un-overridden `ProjectileLifetime`.

Fix: define the universe and the classification, and walk the instanced base's state.

**14. t8 sweep 1 has no comment or self exclusion.**
- 53 non-doc `.gd` / `.tscn` / `.tres` files mention `EnemyPathMover` or the movement classes today, many only in comments.
- `test_no_rails.gd` itself and the five pin files contain the patterns.

Fix: exclude comments (as sweep 2 does) and the sweep's own pattern literals; otherwise the "empty allowlist" cannot hold.

**15. t4: small asteroids get unfrozen physics too.**
- Wave-spawned small asteroids had physics switched off by the rail. After the switch, `SmallAsteroid._physics_process` runs `move_and_slide()` every tick on a default layer-1 / mask-1 body (`small_asteroid.gd:12–20`, `small_asteroid.tscn:18`), so depenetration can shove it.
- §2.5's lever covers only `BigAsteroid`.

Fix: drop the `move_and_slide()` fallback (and `drift_velocity`) once `LinearDrift` drives shards, and extend the lever to `SmallAsteroid`.

**16. t9 says "exactly" but uses float32 maths.**
- `Vector2` is float32. `view_rect().get_center()` (= (gp + offset − size/2) + size/2) equals `gp + offset` exactly for the integer offsets the row uses, but can differ by an ulp for a lerped camera offset.
- Add a non-integer offset (e.g. (37.3, −211.7)). Either assert within 1e-3 px, or have the helper read `gp + offset` through a provider method.

**17. t20 complexity.** It changes two bosses' Assault movement in both harnesses, under the frozen fortress bounds and the dreadnought density gate, with a lever. That is system work. Mark it `large`, or split it into fortress and dreadnought tasks.

**18. t14: the sniper REAR role is unspecified.** cloud_descent 32.0 s spawns four snipers (`level_1_director.gd:970–973`), so one gets REAR. §2.14 defines only LEAD and FLANK. Specify REAR (e.g. the FLANK filter).

**19. t2: the bonus-drone pin has no data to read.** `_build_schedules()` holds only callables. The drone's speed, offset and life are literals inside `_spawn_bonus_drone()` (`level_1_director.gd:186–223`), so `_line_motion(spawn: Dictionary)` has no dict for it today. Say how the pin reads them: spawn one and read its mover, or freeze the literals.

---
# Round 2 (re-plan b848977)

VERDICT: CHANGES_REQUESTED

Re-review of `3-plan.md` revision 2, `tasks.json` (t1–t26) and the Phase 15 section of `DECISIONS.md` (≈ :5319). I checked them against the code at
`b848977`. The re-plan is a real improvement. The gate-time arithmetic now closes. The escort-container hole is closed, and the code confirms that
every scene-authored `BulletPool` is a direct root child (18 nodes, none deeper). `AssaultDrift` is reused. The bonus drone keeps its 4.0 s life. The
sniper geometry is stated and the range is clamped. The fighter lane is bounded by the view. The task keys match the renumbering, the dependencies
asked for are in, and every `planSections` heading exists.

Three problems would still make tasks fail, or build something the player never sees:
- the sniper's §20 "leave and return" cannot happen within the shipped sniper budget;
- t8 would break four frozen level-1 replay files that it is not allowed to edit;
- the carrier's worst-life arithmetic does not close against the real conflict gate.

All three fixes are short plan edits.

## Round-1 findings

| # | Finding (round 1) | Status | Evidence |
|---|---|---|---|
| 1 | Gate-time arithmetic | resolved | Recomputed §4.1 (`3-plan.md:688–716`): core = 0.2+0.6+0.3+0.1+0.2+0.3+0.4+0.2+0.3+0.3+1.5+1.5+0.3+2.0+1.5+1.5+0.4 = **11.6**; droppable 0.7+0.7+0.8+1.0 = **3.2**; the §2.2 thresholds (`:126–133`) follow exactly from `A − C + 11.6 + kept + 1.5 ≤ 237`. One figure everywhere (summary `:17`, DECISIONS ≈ :5330). See new minor M1 on question 9. |
| 2 | Rule 2 moves escort rounds | resolved | `3-plan.md:357–360, 367–369`. `escort_container.gd:20–33` is the single place to join; every `*Pool*` node in a `.tscn` has `parent="."`, and the code-built pools (`turret_mount_builder.gd:33–38`, `space_fortress.gd:138`, `ally_fighter.gd:34`) are host children, so rule 2 resolves today's grandparent. |
| 3 | Bonus drone freed at ≈ 1.3 s | resolved | `FreeRule.LIFE_ONLY` + `max_life` 4.0 (`3-plan.md:186–189, 241–243`); the EMP process-disable also freezes the child `Node` (`base_enemy.gd` has no rail-side stepping; `emp_blast_module.gd:66`). |
| 4 | Sniper in-view geometry / vacuity / named gates | resolved (but see N1) | `3-plan.md:482–494` (the 60/90/135/180° ranges check out: 312/cos60 = 624, 592, 312/cos45 = 441, 312), choice-rate row with a control (`:511–513`), rounds-per-life floor (`:514–516`), and the `test_sniper.gd` rows named (`:520–523`). |
| 5 | Fighter lower lane under the view | resolved | `3-plan.md:532–544`; the lane geometry matches `fighter_brain.gd:698–707` (FLANK passes run along ±`right` at `anchor.y + l.y`), so bounding `l.y` by `view.end.y` is the right clamp; there is a fire gate for that pass. |
| 6 | `LinearDrift` duplicates `AssaultDrift` | resolved | `3-plan.md:176–195`; the ZERO branch keeps `assault_drift.gd:27–35` verbatim; the structure gates and a trace row are named. |
| 7 | Deleted APIs break frozen pin files | **partly** | §2.7 / §2.9 (`3-plan.md:269–273, 295–312`) list the four pin files, the concurrency helper and the station assert. Four more frozen level-1 files call the deleted API and are not listed (N2). |
| 8 | planSections gaps | resolved | `tasks.json`: t4 [2.5, 2.3], t5 [2.6, 2.5, 2.3], t15 [2.14, 2.15, 2.16], t17 [2.18, 2.15], t18 [2.19, 2.17, 2.18]; all heading strings exist. |
| 9 | Missing dependencies | resolved | t14 → t6, t16 → t9, t10 → t8, t24 → t13 / t23, t25 → every implementation task. See M2 for one ordering left open. |
| 10 | Ram tolerances | resolved | `3-plan.md:617–626` assert `aim_point` at the freeze tick (set before the freeze in the same tick, `ram_corvette_brain.gd:534–541`), a turn-rate bound read from config, and a fixed side. |
| 11 | Panning rows assume a slow camera | resolved | Pan at 360 px/s, "hull rect intersects the view" plus a bounded lag (`3-plan.md:580–583, 594–596, 605–607`). |
| 12 | Carrier vs the 98.0 s set | **partly** | An acceptance is now stated (`3-plan.md:574–577`), but against the wrong window and a static camera (N3). |
| 13 | Lifetime-sweep universe | resolved | `3-plan.md:390–404`; the 20 `class_name`s under `assault/scenes/projectiles/` are each in exactly one set (checked with grep). |
| 14 | No-rails sweep matches comments / itself | resolved | `3-plan.md:315–319`. |
| 15 | Small asteroids unfrozen | resolved | `3-plan.md:209–214` (`small_asteroid.gd:12–33` loses the fallback and the cull). |
| 16 | float32 "exactly" | resolved | `3-plan.md:327–329, 345–346`. |
| 17 | t20 complexity | resolved | Split into t20 (fortress) and t21 (dreadnought), each medium and droppable. |
| 18 | Sniper REAR | resolved | `3-plan.md:428–433`, plus a four-sniper row. |
| 19 | Bonus-drone pin data | resolved | `3-plan.md:156–161` (literals frozen; schedule read by `Callable.get_method()`; read-back spawn). |

**17 resolved, 2 partly (7, 12), 0 not resolved.**

## New findings

### Blocking

**N1. t17 / t18: HIDE, the §20 "sniper leaves and returns", can never run within the shipped Assault budget.** Checked `3-plan.md:500–507` (HIDE,
`_hide_fits()`), `:11` (owner summary), and `sniper_config.gd:19, 30, 45, 80, 83, 94`. The `.tres` overrides none of these, so: `engage_seconds` 9.0,
`relocate_speed` 260, `break_min` 1.0, `aim_seconds` 1.3, `lock_seconds` 0.5.
- `_hide_fits()` needs `budget.remaining() ≥ t_out + hide 0.8 + t_back (680/260 = 2.62) + grace 1.0 + aim 1.3 + lock 0.5 + reserve 0.5 = t_out + 6.72 s`.
- That is checked after `break_min`, i.e. at shot + 1.0 s.
- The earliest possible shot is grace + AIM + LOCK = 2.8 s after the hull first shows. Realistically it is 4–5 s after spawn: every level-1 sniper
  spawns 440–460 px outside the view. So at the check `remaining ≤ 9 − 3.8 ≈ 5.2 s` at the very best, which is less than 6.72 s.
- HIDE is therefore dead code in every Assault life. t17's "with budget room it hides" row can pass only on a hand-raised budget.
- t18's replay will print 0 HIDE legs ("else the print says why", `:554`).
- The owner summary nonetheless promises "between shots it slips out past an upper corner and comes back".
- R5 / §20 ("sniper leaves visible play area temporarily … returns from upper-left or upper-right") is not delivered to the player.

**Fix:** do the budget arithmetic in §2.18 and choose one of these:
- (a) Make the post-shot BREAK_CONTACT → RELOCATE route itself go out past the upper corner. Drop the separate wait and the conservative `t_back`,
  and size `_hide_fits()` to a 9 s life.
- (b) Give an Assault sniper a longer budget where the deadline allows it. Only cloud_descent is `ENEMIES_CLEARED`; that needs an owner choice and
  the deadline rows re-run.
- (c) Tell the owner plainly that the leave-and-return is a mechanism only and never happens in level 1, and add an owner question.

Under (a) or (b), t18's replay must assert ≥ 1 HIDE leg in the grouped 29.0 s wave instead of printing.

**N2. t8 (round-1 #7 left open): four frozen level-1 replay files call the deleted API and are not in §2.9's sanctioned list.** Checked
`3-plan.md:39–43, 295–312`. These are code lines, not comments:
- `test_level1_fighter_exit.gd:150, 229, 242, 339–341` (`entry.movement = StraightMovement.new()`, `child is EnemyPathMover`, the "a .move()
  fighter must carry an EnemyPathMover" boundary);
- `test_level1_specialist_exit.gd:212, 313, 331–333`;
- `test_level1_drone_exit.gd:139, 220, 235–237`;
- `test_level1_fighter_fire_density.gd:201, 302`.

Once `EnemyPathMover` and `StraightMovement` are gone these files no longer compile. `test_suite_integrity.gd` fails, and §4.2 says "every
`test_level1_*` file (edited only as §2.7 / §2.9 sanction)". Under *For every task* ("otherwise it stops with `Result: ESCALATE`") t8 escalates.
There are also **six** `.move()` boundary rows, not three (the three above plus fighter :521, drone :272, heavy :341, specialist :340).

**Fix:** add these four files to §2.9:
- each `is EnemyPathMover` exit flag becomes an absence check, or is dropped;
- the three replay boundaries move into `test_no_rails.gd`;
- add them to the §2.8 credit list.

**N3. t19 (round-1 #12 left open): the carrier's life does not close against the real gate, and HOLD makes it camera-dependent.**
- **(a) Wrong window.** I checked `test_level1_heavy_spawns.gd:1002–1004, 1012–1015`. `_carrier_column_conflicts()` opens a column window at
  `row["time"]`, i.e. **98.0 s, the column's spawn, not 101.0 s lethal**. Column 850 is inside the 620–880 sweep. So the frozen gate needs worst life
  ≤ 33.0 s, not the ≤ 35.0 s that `3-plan.md:575` and t19's acceptance state.
- **(b) The life grows with camera pans.** I checked `3-plan.md:562–566, 571` against `level1_carrier_timeline.gd:77–82`, whose `worst_life()`
  is a worst-camera model ("highest view, shake included").
  - `hold_y` tracks the view during ENTER_VIEW and HOLD. Spawn at the highest view (y ≈ −550), then the player flies low (`hold_y` = 380 + 216 =
    596): ENTER_VIEW ≈ 1146 / 90 ≈ 12.7 s, not ≤ 4.5 s.
  - HOLD is 14 s. Pan back up during HOLD, and LEAVE runs from `hold_y` −164 to 1164 + ≈ 140 px half-height: ≈ 1468 / 110 ≈ 13.3 s.
  - Worst ≈ **40 s**.
  - With both pre-approved levers (hold 10 s, view fraction 0.20) it is still ≈ 35.9 s, which is over 33 s.
  - An honest re-derivation therefore escalates. A static one (≈ 31.5 s) passes the gate, but hides a real overlap with the 98.0 s set.

**Fix:**
- Bound the life by construction. For example, add a config field `assault_max_life` counted from spawn by `Carrier._physics_process` (LEAVE
  starts at min(hold end, cap)), or freeze ENTER_VIEW's target at the spawn-time view.
- State the acceptance as "worst life (adversarial camera) + 65.0 < 98.0 s" against the gate's real window.
- Re-derive the levers from that.

### Minor

**M1. Question 9 may offer no option that closes** (`3-plan.md:28, 134–137`; `tests/README.md:839`).
- If t1 frees about what Ph14 t1 found (5.64 s), "drop t15 too" needs F ≥ 8.42 − C.
- "Accept up to 239 s" with all droppables gone needs F ≥ 7.92 − C with the pool drawn, or 6.42 − C without it. Neither closes.
- Have t1's ESCALATE report state the smallest set that closes at the measured F (e.g. also defer t18 or t19), not only the two fixed options.
- Also: the 233.82 s baseline is a single `verify.sh` run (`tests/README.md:1300`), not a two-run mean. t1 re-measures B anyway.

**M2. The order between t11 and t14 / t15 / t17 / t18 is open.** t11 folds the exit code of the sniper, fighter, ram, razor, bomber, corvette and
support brains (`3-plan.md:375–378`). t14 / t15 / t17 / t18 edit the same brains, and none of them depends on t11 or the reverse. Make t13 (or t14)
depend on t11, so the fold lands on code that has not yet grown HIDE or role branches.

**M3. `face_motion` vs the rail rotation wraps at ±π** (`3-plan.md:184, 236`; `enemy_path_mover.gd:94`).
- `atan2(−vx, vy)` equals the rail's `vel.angle() − sprite_forward_angle_of()` only modulo 2π. This holds because asteroids, allies and the bonus
  drone keep the default PI/2.
- For an ally flying straight up (angle PI) the rail writes −π and the drift writes +π.
- t5's "within 1e-4 rad" must compare with `angle_difference()`; say so.

**M4. t17's new "≥ 1 round per life in every life" row** (`3-plan.md:514–516`) is not a frozen gate, so the levers (`:524`, "only if a named gate
goes red") do not cover it. A budget can expire mid-AIM, and the frozen row only pins reaching AIM. Name the levers for this row too, or state its
fallback.

**M5. §2.3's ally data is inaccurate** (`3-plan.md:153–154`). `level_1_director.gd:399–513, 903–907` have speeds 145–185, angles up to PI ± 0.32 and
design y 400 / 500. The pin reads the real values, so only the prose is wrong; fix it so a reviewer of t2 is not confused.

**M6. t8's deletion list misses two builder methods.** `WaveBuilder.look_in_travel_direction()` / `look_at_angle()` (`wave_builder.gd:68, 74`)
write the deleted `look_*` fields; add them to §2.9.

**M7. t19's `HOLD_GAIN` is a new tuning literal** (`3-plan.md:564`). By the plan's own convention (`:76–77`) it should be a `CarrierConfig` field.

---
# Round 3 (re-plan 2912ebe)

VERDICT: CHANGES_REQUESTED

Re-review of `3-plan.md` revision 3, `tasks.json` (t1–t26) and the Phase 15 section of `DECISIONS.md` (≈ :5319), checked against the code at `2912ebe`.
Every Round-2 finding is answered, and the answers hold against the code:
- the sniper's leave now fits its 9 s budget, and the return is exercised at the shipped budget;
- the four replay files are sanctioned line by line;
- the carrier's life is capped by construction.

I re-ran two gates' arithmetic in a scratch probe (`/tmp`, nothing in the repo touched). The C3 drone gate stays green with the longer carrier life:
planet_approach all-drones peak 13 against a limit of 15, attack-capable 9 against 12, at a worst life of either 20.61 s or 30.53 s. The
gate-time figures agree everywhere:
- §4.1 core sums to 11.6 s and the droppables to 3.2 s;
- every §2.2 threshold equals `B − (237 − 1.5 − kept)`;
- the summary's "about 15 s / about 10 s / 13 s" matches;
- the worked question-9 example is arithmetically right.

Three new problems remain, each with a short fix. Two are in the §20 patterns revision 3 reworked; one is in t19's carrier work.

## Round-2 findings

| # | Finding (round 2) | Status | Evidence |
|---|---|---|---|
| N1 | Sniper HIDE never fits the budget | resolved | `3-plan.md:560–592`. I re-derived the top-spawn timeline from `sniper_config.gd` (`relocate_speed` 260, `break_speed` 320, accel 520, `break_min` 1.0, `break_cap` 2.0, aim 1.3, lock 0.5, `engage_seconds` 9.0, no `.tres` override): first shot ≈ 4.6 s, leg (−540,−312)→(−720,−440) = 221 px ends at `break_min`, remaining ≈ 3.4 s ≥ `t_back` 1.76 + 0.5. `sniper_brain.gd:322–329` confirms an expiry in AIM/LOCK waits for the shot, and `EngagementBudget.remaining()` exists (`engagement_budget.gd:50`). The return row runs at the shipped budget with a sanctioned fallback, so it is not vacuous. |
| N2 | Four replay files call deleted classes | resolved | `3-plan.md:338–354`. These match the code: `test_level1_fighter_exit.gd:148–150, 229, 242, 308, 320–341, 398`; `test_level1_specialist_exit.gd:212, 284, 295–333`; `test_level1_drone_exit.gd:139, 202, 210–237`; `test_level1_fighter_fire_density.gd:201, 302`. A project-wide grep finds no other unlisted code consumer. The `move_state.move(` hits in `test_player_hazards.gd:297` and `test_player_boost_disruption.gd:416` are outside sweep 1's "WaveBuilder / SpawnConfig chain" scope. |
| N3 | Carrier life vs the real window, camera stretch | resolved (see new B2) | `3-plan.md:675–695`. I re-derived it: `y_hold_min` = 360 − 380 − 360 − 8 + 216 − 8 = −180, and 1164 + 140 + 180 = 1484 px at 110 px/s = 13.49 s, so the worst life is ≈ 30.53 s and 65 + 30.53 < 98.0. The carrier root's `_physics_process` (`carrier.gd:91–101`) runs outside the brain tick, so the cap is EMP-proof. An early LEAVE from PANIC is shorter (≤ 19.9 s). |
| M1 | Q9 options may not close | resolved | `3-plan.md:136–143` (prefix order, both thresholds, worked example). |
| M2 | t11 vs t14/t15/t17/t18 order | resolved | `tasks.json`: t14, t15, t17 and t18 all list t11. |
| M3 | ±π facing wrap | resolved | `3-plan.md:233–235, 253–254, 263–264`. |
| M4 | Rounds-per-life row levers | resolved | `3-plan.md:612–615`. |
| M5 | Ally prose numbers | resolved | `3-plan.md:164–166`. |
| M6 | `look_*` builder helpers | resolved | `3-plan.md:310, 358–359`. |
| M7 | `HOLD_GAIN` literal | resolved | `CarrierConfig.assault_hold_gain` (`3-plan.md:665`). |

**10 of 10 resolved.**

## New findings

### Blocking

**B1. t16 / t18: the only grouped wave loses its channel 1 s after it spawns, so the §20 sniper + fighter pattern never happens in the real level.**
Checked:
- `3-plan.md:505` / t16's description and acceptance ("cleared in `load_section()`", "section reload drops channels");
- `DECISIONS.md` Phase 15 ("drops them on `load_section()`");
- `level_1_director.gd:335–336` (deep_space is a 30.0 s DURATION section) and `:548–553` (the grouped wave is "29.0 s — last burst");
- `level_director.gd:99–100` (`wave_manager.load_section()` runs at every section start);
- `squad_comms.gd:118–137` (a post is delivered, and a claim resolved, only by `flush()`).

The sequence:
1. The snipers spawn at 29.0 s. At 30.0 s asteroid_belt loads and `_group_comms` is cleared, so `WaveManager` never flushes `s20` again.
2. The brains still hold that `SquadComms`. The sniper's first `TARGET_MARKED` comes at LOCK, ≈ 33.6 s (§2.18's own arithmetic), so it is never delivered, and the fighter never takes its lower lane.
3. t18's replay cannot see this: `level1_slice_replay.gd:303` calls `load_section()` once and never crosses the section boundary. It goes green on a level where the pattern is dead.

**Fix:**
- A channel outlives `load_section()` while any member lives. The key already carries the section-load count, so nothing collides. Prune a channel in the flush loop once every member is freed.
- t16 replaces "section reload drops channels" with two rows: a post made after a reload is still delivered next tick to a pair grouped before it; a channel with no live member is dropped.
- t18's replay calls `load_section()` at deep_space's 30.0 s end, or asserts the mark → lower pass after a reload.
- Alternatively, make the 11.0 s / 13.5 s waves (`level_1_director.gd:429–444`, mid-section) the default instead of the lever.
- Update the DECISIONS line.

**B2. t19: the lit carrier replay in frozen `test_level1_heavy_spawns.gd` goes red, and t19 has no sanction to edit it, so t19 escalates.**
Checked:
- `test_level1_heavy_spawns.gd:1196–1201`: `_carrier_run()` records `rec["anchor"]` and `rec["max_sway"]` only while `brain.phase == CarrierBrain.Phase.CROSS`;
- `:1236–1239`: it asserts `anchor ≈ 750` and `lived ∈ [worst_life − 0.5, worst_life + TICK]`;
- `3-plan.md:39–41` and §4.2 (`test_level1_*` files are edited only where §2.7 / §2.9 sanction it; t19's only sanction is `worst_life()`);
- I ran the row today: "lived 20.50 s, worst 20.61 s, stub at the highest view".

After t19:
- The Assault carrier never enters CROSS, so `anchor` stays NaN and `assert_almost_eq(NaN, 750)` fails.
- At the high stub (view top −380, spawn y −540, `hold_y` −164) the life is ENTER 4.18 s + HOLD 12 s + LEAVE 1468 / 110 = 13.35 s ≈ 29.5 s. That is below the band's floor of 30.03 s.
- No lever repairs the anchor assert.

**Fix:**
- Add this row to t19's sanctioned edits in §2.20 and *For every task*:
  - record anchor and sway in ENTER_VIEW, HOLD and LEAVE;
  - replace the lived band with `lived ≤ worst_life() + TICK` plus a floor computed from config for the high-stub path (ENTER + `assault_hold_seconds` + LEAVE − 0.5).
- Name the other rows that pin the old CROSS: `test_enemy_dual_mode.gd:1494–1497` ("assault: crossing") and `test_carrier.gd:744–755, 822` (they are intent rows of the decision t19 changes).
- Note for the allotment: the longer replay (~22.6 s → ~31.5 s of game time) cost about +0.9 s here, measured as 2.3 s now. Count it inside t19's 1.5 s.

**B3. t19: the HOLD parks the hull's bottom edge on the player's own line, so the player can never be above or below the carrier, and directly beneath it is in contact.**
Checked:
- `carrier.tscn:37` (hull 176 × 280; contact box `damage` 15, ARMOR shove, `carrier.gd:34`);
- `arena_camera.gd:58–62, 131–145` (the camera keeps the player within ±30 px of the view's vertical centre, `deadzone_half_size` (40, 30), limit ±380);
- `player_fighter.tscn:340–343` (player hurtbox r 5 × 2.7 = 13.5 px);
- `3-plan.md:664` (`hold_y` = view top + 0.30 × 720 = 216).

The geometry:
- The hull spans view y 76–356. The player sits at view y 330–390, so the hull's bottom edge is at the player's height, and any player x-aligned with x ≈ 632–868 above view y ≈ 369 overlaps the contact box.
- `hold_y` follows the view, and the view follows the player. Whenever the player stops, the hull re-settles at the same relative height, at up to 110 px/s. The player can only ever be beside the carrier, never above or below it, except at the corridor extremes.
- That contradicts the owner summary ("lets you circle it") and t19's own heading ("hold partly in view"). No row or lever catches it: the 0.30 → 0.20 lever fires only on a red gate.

**Fix:**
- Derive the hold from a player clearance, not a fraction. For example, hull bottom ≤ view centre − `deadzone_half_size.y` − player hurtbox − `assault_hold_clearance` (new config field, e.g. 48 px). That puts the centre near view y ≤ 120 (fraction ≈ 0.17), or partly above the view top, which also reads literally as "partly inside".
- Re-derive `y_hold_min` / `worst_life()`. It only shrinks.
- Add a row: a player parked at the view centre directly under the held carrier for the whole HOLD takes zero contact hits, and a control at 0.30 does.

### Minor

**m1. t19 adversarial row cannot reach both worst cases in one life.** `3-plan.md:705–708`.
- Starting at offset −380 and panning to +380 at once gives ENTER_VIEW ≈ 1136 / 90 = 12.6 s.
- Panning back "just before" 17 s cannot lift the hull to the highest hold: 760 px at ≤ 110 px/s is ≈ 6.9 s.
- The row passes as an upper bound, but it never approaches the bound.

Fix: split it into two rows. One is a long ENTER. The other holds at the top, with the pan-up starting ≥ 7 s before the cap, and asserts life ≥ bound − 0.5.

**m2. t16 description and acceptance in `tasks.json` say "drops them on `load_section()`" / "section reload drops channels".** Change both with B1, and state the channel-lifetime rule in §2.19 too, because the t18 builder sees only §2.17 / §2.18 / §2.19.

# Round 4 (re-plan 65a983a)

VERDICT: CHANGES_REQUESTED

This round re-reviews `3-plan.md` revision 4, `tasks.json` (t1–t26) and the Phase 15 section of `DECISIONS.md`, checked against the code at `65a983a`. Two independent reviewers worked in parallel:
- **(A)** the squad channel, the sniper/fighter pattern, and a fresh pass over every task's `planSections`, dependencies and complexity;
- **(B)** the carrier and the gate-time arithmetic. B re-ran the frozen carrier gates on a scratch copy in `/tmp`, with the revision-4 `worst_life()`.

All five Round-3 findings are fixed as written, and the fixes hold against the code. One new blocking problem sits behind B1. The channel now survives the 30.0 s section load, but the 29.0 s fighter's own Assault budget runs out before it can fly the lower pass the mark sets up. So the §20 sniper-and-fighter pattern still never shows in level 1, and t18's replay is either vacuous or red. Everything else is minor.

## Round-3 findings

| # | Finding (round 3) | Status | Evidence |
|---|---|---|---|
| B1 | The grouped wave's channel is dropped at the 30.0 s section load | **resolved as mechanics**; the pattern is still unreachable (new N1) | §2.17 (`3-plan.md:505–525`), §2.19 (`:617–622`), *For every task*, DECISIONS Phase 15 and t16/t18 all state the lifetime rule. `wave_manager.gd:85–100` (`load_section()`) clears only `_waves` / `_squads`. Nothing outside tests disables WaveManager physics. `level_director.gd:99–100` reloads at every section start. `squad_comms.gd:117–134` delivers only in `flush()`. Pruning by WeakRef plus `is_queued_for_deletion()` is safe, and a post into a pruned channel is harmless (RefCounted). `reload_at` is feasible: `level1_slice_replay.gd:302–313` owns the `wm` and the physics loop. |
| B2 | The frozen lit carrier replay goes red; t19 has no sanction | resolved | The stub sits at world y −100 (`level1_slice_replay.gd:288`, `test_level1_heavy_spawns.gd:1167`), so the view centre clamps to −20 (`arena_camera.gd:133–145`). `high_view_life()` = 288.5 ÷ 90 + 12.0 + 1555.5 ÷ 110 = **29.35 s**, inside the new band [28.85, 31.34]. In the scratch run with `worst_life()` = 31.32 s: `test_the_carrier_clears_every_lit_column` passes (window 65.00–96.32, overlapping only the 78.0 s set); `_carrier_spills` passes (rockets gone by 102.32 s, drones by 104.60 s, limit 110); the C3 drone gate passes (planet_approach all-drones 13 of 15, attack-capable 9 of 12). The anchor/sway recording edit is sanctioned (§2.20 item 1). |
| B3 | The hold sits on the player's line | resolved for the resting case (see m-D, m-E) | The hurtbox is 13.5 px (`player_fighter.tscn:340–343`) and the deadzone 30 (`arena_camera.gd:60`). `hold_y` = 360 − 43.5 − 48 − 140 = **128.5**, so the hull spans view y −11.5 to 268.5 against the player's highest resting y of 316.5: a 48 px gap. The control (clearance −120) hits both probes. `y_hold_min` = **−267.5**, LEAVE 1571.5 ÷ 110 = 14.29 s, worst life **31.32 s**, and 65 + 31.32 = 96.32 < 98.0. A simulated panning row (gain 2, ±110 px/s, 380 px pan at 360 px/s): hull bottom at most 2.5 px above the view top (limit 16), centre back in view at 2.37 s, at the hold ±8 px at 3.98 s. `carrier.tscn:132` (`constraint_mode` NONE) allows a hold above y −380. |
| m1 | One adversarial row cannot reach both worst cases | resolved | Row A: ENTER 1048.5 ÷ 90 = 11.65 s, cap at 17 s, LEAVE 795.5 ÷ 110 = 7.23 s, life ≈ 24.2 s. Row B: settles ≈ 4 s after the pan-up at 9.5 s, life = 17 + 1555.5 ÷ 110 = 31.14 s, inside [30.82, 31.32], so not vacuous. The hand-tick helper calls the root `_physics_process` (`test_carrier.gd:118–121`), so `assault_age` advances. |
| m2 | t16's task text is stale | resolved | t16's description and acceptance state the lifetime rule and its rows. t18 names the boundary-crossing replay. §2.19 restates the rule. |

**5 of 5 resolved** (B1 only as mechanics; see N1).

**Gate-time arithmetic is consistent:**
- Core sums to 12.1 s and the droppables to 3.2 s.
- The thresholds 220.20 / 221.20 / 222.00 / 222.70 / 223.40 each equal `B − 223.4 − C + kept droppables`.
- The question-9 example checks out: 233.82 − 5.64 − 0.5 + 13.6 = 241.28.
- The summary's "about 15 / 10 / 14 s" and t1's acceptance text match.

**tasks.json pass:**
- Every `planSections` id resolves to a real heading.
- Each task's sections are enough for an agent that sees only *For every task* plus those sections.
- There are no dependency cycles, and nothing stalls on a dropped task.
- Complexity ratings are sensible.

## New findings

### Blocking

**N1. t18: the 29.0 s fighter's Assault budget ends before the mark-shaped lower pass can be flown, so the §20 pattern still never shows in level 1.**

Checked:
- `level_1_director.gd` (`assault/scenes/levels/edelia/1/`) `:548–553`: the fighter is `.at(0, -400).delay(0.3)`, so it spawns at 29.3 s.
- `fighter_config.tres:42`: `engage_seconds = 6.0`, with no per-line override. `fighter_config.tres:22`: `passes = 2`.
- `fighter_brain.gd:403, 543` and `engagement_budget.gd:36–42`: the budget counts from the brain's first tick, i.e. from spawn, not from view entry. So DISENGAGE comes at 35.3 s (≤ 36.1 s with the burst deferral, `:2073–2080`), and DISENGAGE clears the reaction slot (`:2086`).
- `sniper_brain.gd:770`: `TARGET_MARKED` is posted at LOCK entry, i.e. the first shot minus `lock_seconds` 0.5. §2.18's first shot at ≈ 4.6 s after spawn puts the mark at **≈ 33.1 s**, leaving the fighter ≈ 2.2 s.

At 33.1 s the fighter is already latched on pass 1:
- It spawns ≈ 830 px above the player and flies ≈ 824 px to its solo FLANK start point at 300 px/s (700 px/s² acceleration), so RUN_IN starts ≈ 32.0 s.
- The run is ≈ 480 px / 1.6 s, and `_derive_pass` returns early while latched (`:673–675`).

So the grant can shape only pass 2. That pass needs EXTEND (≥ 0.6 s, `:1365`), then a TURN, then the flight to a lower start point (possibly on the far side), then a new RUN_IN. None of it fits in the ≈ 1.4 s left. Besides, `run_budget_slack()` (`:1575–1580`, `:1629`) refuses a run whose closest approach no longer fits the budget.

Consequences:
- The summary ("in level 1 this plays out in the last deep-space wave and carries on into the asteroid belt"), DECISIONS and §9 B1 claim a pattern the level cannot produce.
- t18's replay rows ("first latch after a mark is a lower flank", "every lower-pass round in view") are vacuous. Written non-vacuously, as *For every task* requires, they are red.
- §9 B1's reason for keeping 29.0 s as the default is wrong. It says those are "the two top-spawn snipers", but the 11.0 s snipers are top spawns too (`.at(±185, -400)`, `:430–431`).

**Fix:**
- Add the fighter-side timeline to §2.19: spawn, budget end, mark time, latch state, and travel to the granted lower start point on either side.
- Make the default the placement where the pass fits. That is likely the 11.0 s sniper pair plus the 13.5 s fighter: the fighter's budget runs to 19.5 s, the mark comes ≈ 15.1 s while it is still in APPROACH, but `_mark_line_side` (`:1008–1014`) can grant the far side, so check the travel. That placement needs no `reload_at`, and t16's own rows still cover the section boundary.
- Assert non-vacuously in the replay: at least one lower-flank RUN_IN latch after a mark, and at least one fighter round on it.
- If no placement fits, the task ESCALATEs (or the owner allows a longer budget on the grouped fighter line).
- Correct the summary, DECISIONS and §9.

### Minor

**N2. t16: the group key is read at spawn time, so a delayed spawn can land in a different channel after a reload.**
- §2.17 resolves `"<section load count>:<id>"` in `_spawn_ship()` / `spawn_now()`.
- A `.delay()`'d spawn waits on an idle timer (`wave_manager.gd:170–175`) that `load_section()` does not cancel.
- At 1× this is harmless. In a 16× replay, an idle frame is ≈ 0.3 game s (`level1_slice_replay.gd:17–18`), so a delayed member can spawn after a physics-time `reload_at` and join a new channel.
- **Fix:** stamp the key at `_trigger_wave()`, as `squad_key` already is (`:131–139`).

**N3. §2.17 / §2.19 / t18: the mark time is given as ≈ 33.6 s.** That is the first shot; the mark is posted at LOCK entry (`sniper_brain.gd:770`), ≈ 33.1 s. **Fix:** use shot − `lock_seconds`.

**N4. t10/t9/t16 and t22/t14/t7: unordered tasks edit the same files.**
- t10 edits `wave_manager.gd` (§2.11), as do t9 and t16, but t10 is ordered with neither.
- t22 (ram rows, depends only on t1), t14 (ram-role rows) and t7 (ram rail rows) all edit `test_ram_corvette.gd`, unordered.
- The edits are additive, so this is a merge risk only under parallel runs.
- **Fix:** t10 → t9, t16 → t10, t22 → t14 (and t7).

**m-A. t19: row 15's panic carrier is outside the sanction.**
- `test_carrier.gd:713–714, 742–755`: car k=3 starts with its core exposed, so it is in PANIC from tick 1. The row asserts "every tick at 90 ± 1" and phase `PANIC`.
- Under §2.20 a panicked Assault carrier "starts LEAVE at once" at 110 px/s, and the sanction covers only spawn height and CROSS → ENTER_VIEW.
- `carrier_brain.gd:116–117` re-enters PANIC on every tick where `phase != PANIC`, so a separate LEAVE phase would flip between the two each tick, and the pulse-factor check at `:528` would alternate with it.
- **Fix:** state that a panicked Assault carrier keeps reporting `PANIC` and moves as LEAVE (or guard the re-entry), and sanction k=3 to expect 110 px/s.

**m-B. t19's 2.0 s allotment undercounts.**
- By the plan's own figures: 8,400 ship-ticks ≈ 0.5 s, plus the no-contact pair (2 × 4 s at 8×) ≈ 1.0 s, plus the replay's +0.9 s, which is ≈ 2.4 s.
- Measured, the carrier costs ≈ 130–170 µs per tick (row 15: 3,780 ticks in 0.647 s), so ≈ 2.9 s, at the 1.5× ceiling.
- **Fix:** run the no-contact rows at 16× and spawn them at `hold_y` with ≈ 2 s of HOLD, or raise t19 to 2.5 s and every threshold by 0.5.

**m-C. t19: the no-contact row cannot tell a contact hit from gunfire.**
- `received_damage` carries no source (`hurtbox_component.gd:4`).
- The batteries, the bow Heavy Shell and the ring can all hit layer-128 probes at the player's spot.
- **Fix:** keep the brain's target outside the 340 px trigger and the guns' arcs (as `test_carrier_hangars.gd:597–598` does), or attribute hits by `damage == collision_damage`.

**m-D. §2.20 / summary: the player under the hold is inside the anti-approach ring and the bow's arc.**
- At the view centre the player is 231.5 px from the hull centre: inside `pulse_trigger_range` 340 (it triggers for |dx| < 249) and the ring's 420 px reach (`carrier_pulse_ring.tscn`). That is a 14-damage ring every 5 s, ≈ 4 per life where the crossing gave ≈ 2.
- The 70° bow cannon points straight down at the player for the whole 12 s hold.
- "Fly underneath without touching it" is true only for contact.
- **Fix:** one sentence in the summary and §2.20 saying this is intended hull-hugger pressure, or keep the ring's trigger off in HOLD.

**m-E. §2.20: "view y 316.5 is the highest the player reaches" holds only at rest.**
- A player climbing at 360 px/s sits ≈ 60 px above the view centre (30 deadzone + 30 lerp lag), and the hold can climb at only 110 px/s.
- A player who climbs past the hull's side and stops above it is rammed by the hull rising back to its hold.
- **Fix:** document it, or stop HOLD's climb while the player is within the hull's x-span above it.

**Nit.** "Nose 11.5 px above the view top" (§2.20, summary): the carrier is drawn nose-down (bow at +116, `carrier.tscn:143`), so the part above the view top is the stern and its engines.

# Round 5 (re-plan 58af952)

VERDICT: CHANGES_REQUESTED

**How the re-plan handles the owner's feedback and earlier rounds.** Revision 6 answers the owner's 2026-12-17 request. Every non-boss ship in an Assault level flies a `Curve2D` route drawn with Godot's own `Path2D` tool, with stops, cues and timers set in the Inspector. A timeline dock sits on top, level time runs on the physics tick, lint rules replace content pins, and Open Space is left alone. §2.1 and §7 say which original Phase-15 items are kept (§12, §38, §31, ENEMIES §7, §20 as authored routes), which are transformed, and which are dropped for Assault and why (§34, §35/§17, squad messages, R3/R4/R9). DECISIONS records the reversal. §8 is honest that the round 1–4 AI findings are superseded, and it carries over the one geometric point that still applies (the 48 px gap under the carrier). The plan reuses the existing seams it should: the suspension sequence, `SpawnEntryResource`/`WaveResource`/`LevelSection`, `FormationResource`, the roots' fire seams (all of them exist: `bomber.gd:69`, `mine_layer.gd:80`, `missile_corvette.gd:96`, `hacker_frigate.gd:95`, `carrier.gd:195`, `laser_tender.gd:107`, `twin_laser_pair.gd:254`), `Steering.clamped_lead_time` (`steering.gd:185`), `EnemyWorld`, and `AssaultDrift` for structures. The gate-time arithmetic checks out (233.82 s at the Phase 14 close, `tests/README.md:1300`; the t1 candidates add up to about 35 s, so F ≥ 12 s is safe). The direction is right. But five problems would break a task, a gate, or the owner's main deliverable, and they need fixing in the plan first.

## Blocking

**B1. The editor cannot get a ship's action list: it would call a method on a placeholder script instance (t4, t7, t8, t9).**
- §2.5 (`3-plan.md:234–237`) builds `RouteActions` through the ship root's duck-typed `make_route_actions()` and says "the lint and the editor call [`describe()`] without a live ship". §2.8 (`:323`) builds the cue's `action` enum hint from "the spawn's `describe()`", and the dock (§2.10) shows `LayoutLint` output (L4, L5, L6 and L8 all read `describe()`).
- Enemy root scripts are not `@tool`. In the editor, an instantiated `fighter.tscn` root holds a **placeholder** script instance.
- I tested this in a scratch Godot 4.6.3 project with an enabled `EditorPlugin`, `--headless --editor`. `NonToolActions.new().describe()` works from tool code. `load("ship.tscn").instantiate().make_route_actions()` fails with `SCRIPT ERROR: Invalid call ... Attempt to call a method on a placeholder instance`.
- So in the editor every cue dropdown is empty, and every L4/L5/L6/L8 result is an error or a crash. GUT passes, because GUT runs scripts. The §2.10 smoke script (`--editor --quit-after 120`) opens no layout scene, so it cannot see this.
- **Fix:**
  - Resolve scene → actions script without instantiating the ship: a static `RouteActions.script_for(scene: PackedScene) -> Script`, read from the root script's path (convention `<dir>/<dir>_route_actions.gd`) or from a `const ROUTE_ACTIONS` via `Script.get_script_constant_map()`. Then `.new().describe()`; a RefCounted created with `.new()` runs fine in the editor.
  - The lint and the compiler never instantiate an enemy scene: hull radius already goes through `get_state()`.
  - `make_route_actions()` stays as the runtime path.
  - Make the smoke script open a fixture layout (`godot --headless --editor --path . <fixture>_layout.tscn --quit-after N`) and fail on any `SCRIPT ERROR`.

**B2. The template-to-spawn contract is undefined, so t20's conversion cannot land in one session (t19, t20).**
- §2.21.1 (`:572–573`) translates "the family template … so point 0 = today's spawn point" and mirrors when x > 640.
- Level 1 spawns mostly at design y −400, which is view y −440: 30 + 14 + 5 lines `.at(0, -400)` and dozens more at `(±x, -400)`. Others come from the sides at `(±500, y)` = view x −360 / 1640, and some from below at `(x, 400)` = view y 1160 (`level_1_director.gd`, `grep -o '\.at(...)'`).
- §2.20 never says where a template's point 0 sits. t19 lints each template in a one-spawn fixture, so its builder will put point 0 just outside the frame, e.g. y ≈ −60 for `fighter_dive`. Translating that to y = −440 shifts the whole dive up 380 px, so the stop and `aimed_burst` land off-screen (L6). The same happens to every side or bottom spawn translated from a top template.
- §2.21.4 then says "fix that spawn's route or cue time, never the rule", for about 300 lines and 400+ ships once formations expand. That cannot be bounded in one xhigh session. t20 also bundles the converter, the director switch, the retirement of six or more gate files, and the CLAUDE.md edits.
- **Fix:**
  - In §2.20, fix the contract. Every template declares its entry edge (TOP / LEFT / BOTTOM; RIGHT = mirror) and has point 0 on that level's canonical spawn line (view y −440, x −360, y 1160). The converter picks the template by edge and family and translates **only along the edge** (Δx for TOP/BOTTOM, Δy for sides).
  - Add a converter boundary: if more than N spawns (say 10) need a hand fix, ESCALATE.
  - Split t20 into:
    - **t20a**: converter, `level_1_layout.tscn`, equivalence check, layout lint-clean. The director is untouched, so the old pins stay green.
    - **t20b**: the director reads the layout, plus the named gate retirement. These must land together, because the old pins go red the moment `_build_sections()` changes.

**B3. A route ship would take the legacy EMP stun: intangible for 5 s, timed by an idle-frame timer (t3, t4, t10).**
- `RouteFollower` calls `suspend_ai()`, so `is_ai_driven()` is false and `answers_emp()` is false (`base_enemy.gd:184–186, 253–254`).
- The player's EMP Blast then takes `_stun_enemy()`: `set_process_mode(DISABLED)` for `_STUN_DURATION` 5.0 s, ended by a `SceneTreeTimer` (`emp_blast_module.gd:5, 43–47, 63–70`).
- A disabled `CharacterBody2D`, with its `HurtBox` children inheriting, is removed from physics (`CollisionObject2D.disable_mode` defaults to REMOVE). Every EMP'd route ship becomes unshootable for 5 s.
- That reverses the Phase 9 intent that an EMP'd enemy "stays tangible" (CLAUDE.md, `test_emp_blast_module.gd:2, 64`) for every level enemy, which today are all brain-driven.
- The resume lands on an idle frame, so the pause length is not tick-exact, which breaks the plan's own determinism rule.
- §2.4 (`:213`) says "Nothing extra to build", and owner choice 8 asks about "freezes in place", not "becomes intangible".
- **Fix:**
  - A route ship answers EMP: `BaseEnemy.answers_emp()` is true when a `RouteFollower` drives it. `apply_emp()` tells the follower to hold its clock and positions for the window, counted on the follower's physics tick (`x -= delta`, the Phase 9 clock rule), and cancels or holds a running action.
  - The hull stays tangible.
  - Pin it in t3/t4 with a real `EmpBlastModule` row: the ship can be hit during the window, and the route resumes on the exact tick.

**B4. Retiring `test_engagement_deadline.gd` silently drops intent gates that L8 does not replace (t8, t20).**
- §2.21.5 (`:584–585`) retires "every row that reads a level-1 section", and says the "no ENEMIES_CLEARED section contains X" rows are "replaced by lint L8". But L8 (`:361`) only checks **route ships**.
- Rows lost with no replacement:
  - `test_no_enemies_cleared_section_spawns_a_turret_group` / `_laser_fence` / `_jammer` (`:819, :925, :1106`). These are OWN structures with no route end; one placed in an ENEMIES_CLEARED section stalls to the timeout, and L7 allows them.
  - The Phase 9 EMP bans `test_no_assault_section_spawns_a_sector_jammer`, `test_no_section_spawns_an_emp_zone_or_an_emp_mine`, `test_no_assault_level_source_places_emp_or_a_sector_jammer` and its synthetic boundary (`:1124, :1189, :1292, :1309`). CLAUDE.md names these as gates.
  - `test_the_space_fortress_tail_fits_the_station_assault_timeout` and the persistent-ordnance allowlist (`:1585, :1620`). The fortress is OWN, so L8 does not see it.
- **Fix:**
  - L8 also errors on any OWN scene in an ENEMIES_CLEARED section, except an allowlisted boss whose declared tail (`death_duration` + its persistent ordnance's `max_time`) fits the timeout.
  - Add **L13 `no_emp_in_assault`** (no `EmpZone`, EMP mine, EMP-laying minefield or sector jammer in any layout), with a synthetic failing layout.
  - In §2.21.5, list by name which deadline rows become which lint rule, so nothing disappears by inference.

**B5. Level 1's turret group is unseeded, so t22's determinism gate goes red on deep_space 0–12 s (t5, t22).**
- §2.6 (`:265–267`) seeds only "every spawned node whose `Brain` child has `rng_seed`".
- Level 1 places `b.turret_group(...)` in deep_space's 3.0 s wave (`level_1_director.gd:386`). `TurretGroup` instantiates and adds its members itself (`turret_group.gd:94–108`), with no seed.
- Each `DefenseTurret` hands its brain's rng to its mounts (`defense_turret.gd:148`). With `rng_seed` 0 the brain calls `rng.randomize()` (`enemy_brain.gd:76–80`), and the mount draws its scan offset and scan direction from that rng (`turret_mount.gd:92–97`).
- So the turrets' aim, and with it their first fire tick and round positions, differs per run. t22 hashes "every enemy round's position" over exactly this slice. No task owns the fix.
- **Fix:**
  - In t5, a seeded launcher forwards a derived seed to what it spawns. `TurretGroup` gets an `rng_seed` that `WaveManager` stamps; members get `hash([seed, slot])`. Apply the same to any other OWN spawner with brained members.
  - Add a t5 row: two turret-group spawns with the same level seed give identical mount scan offsets.
  - Extend t22's source sweep to fail on a `rng.randomize()` reachable from a level spawn path (or at least list the known ones).

## Minor

**m1. "Same trajectory ⇒ same run on any frame rate" still has idle-frame and random holes (t5, t22).**
- After an ENEMIES_CLEARED section, `_advance()` runs from `_wait_tick`, which is emitted on `process_frame` (`level_director.gd:51, 198–201`). The next section therefore starts on an idle frame, so planet_approach's start tick depends on frame timing.
- `LaserRay` warn and active use `create_timer` (`laser_ray.gd:189, 225`).
- `in_view()` and the end rule read `EnemyWorld.view_rect()`, which includes `CameraShake`'s `randf_range` offset (`arena_camera.gd:104, 146`; `camera_shake.gd:48–49`).
- `BigAsteroid` splits with the global `randi_range` / `randf_range` (`big_asteroid.gd:54–58`).
- t22 covers only deep_space 0–12 s, so it sees none of these.
- **Fix:**
  - Drive the director's waits from `physics_frame`, keeping the `_cancelled` / `_exit_tree` seam.
  - Use the shake-free frame for `in_view()` and the end rule.
  - Put the column lasers on a physics clock (or state that they are exempt).
  - Seed splits from the level seed.
  - Add a t22 row that crosses one ENEMIES_CLEARED → next-section boundary on a short fixture layout.

**m2. The lint computes "camera at rest", so L8 under-counts the exit (t8).**
- L3 puts the route's end outside the at-rest frame. But a VIEW_AT_SPAWN route is fixed in the world at the spawn-time pan, which can be up to ±100 / ±380 px from rest.
- At route end the end point can be in view, and the overrun runs to the projectile rect. For a spawn at pan +380 that is ≈ 380 px more, which at the 120 px/s floor is ≈ 3.2 s more than L8's at-rest figure, against cloud_descent's 10 s timeout.
- L2 has the same hole for WORLD / WORLD_X_VIEW_Y anchors (pop-in), and L9's pan case is only a WARNING.
- **Fix:** take the worst case over the pan range in L2/L3/L8. Add one cheap runtime row to t20 or t21: cloud_descent at 16× with the stub parked at the top and at the bottom of the corridor, container empty before the timeout. This is the empirical replacement for the retired `test_level1_*_exit.gd`.

**m3. `RouteTimeline` details that the t2 tests cannot catch (t2).**
- Point offsets from `get_closest_offset(point)` (`:184–185`) are wrong for a self-crossing or looping curve, which razor loops and figure-eights produce: a later point near an earlier segment gets the earlier offset.
- `mirrored()` says "x' = 1280 − x on every point **and handle**". Handles are relative, so they must become (−hx, hy).
- The planned "mirror round-trip" row is an identity for both the right and the wrong formula, so it cannot fail.
- **Fix:** compute cumulative offsets from sub-curve baked lengths, or by a monotonic search over `get_baked_points()`. Add a loop route whose later point lies on an earlier segment. Assert a mirrored route's `sample(t).position.x == 1280 − original.x` at several t on a route with non-zero handles.

**m4. "Added as a child of the ship before or after `add_child()`" is unsafe (t3).**
- `BaseEnemy` resolves `_brain` and `_mover` (`_resolve_ai`) and `contact_profile` in its own `_ready()` (`base_enemy.gd:85–93`), which runs **after** its children's `_ready()`.
- A follower added before `add_child()` would call `suspend_ai()` with `_brain` and `contact_profile` still null: contact is never armed, `on_suspended()` is never called, and `_rotate_sprite()` later overwrites the follower's rotation.
- **Fix:** set the follower up on the actor's `ready` (`if not actor.is_node_ready(): await actor.ready`), or require "after `add_child()`" as `EnemyPathMover` does (`wave_manager.gd:217–229`). Add a row that adds the follower first.

**m5. The family tasks lack t11's test sanction (t12–t17), and t1's wording misses two files (t1).**
- Deleting the rail fallbacks breaks compiled rows in:
  - `test_bomber.gd:122–150`;
  - `test_missile_corvette.gd:159, 233–304, 1024`;
  - `test_mine_layer.gd`;
  - `test_enemy_bullet_lifetime.gd:236, 312, 389, 589` (sniper `rail_fallback_speed`, bomber `rail_bomb_speed`);
  - `test_enemy_emp.gd` (`on_suspended`).

  Only t11 sanctions edits.
- t1 retires rows that replay "through `level1_slice_replay.gd`" in `test_sniper.gd` / `test_ram_corvette.gd`, but those rows read `Level1Director._build_sections()` directly (`test_sniper.gd:965–1083`, `test_ram_corvette.gd:1292–1429`), not the helper.
- `test_level1_heavy_spawns.gd`'s remaining lit replays emulate the director on an **idle** clock (`level1_slice_replay.gd` header), and t5 moves that clock to physics.
- **Fix:**
  - Give each family task the t11 sentence: delete its own rail rows and update its shooter-speed rows in `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd`.
  - Define t1's target as "every row that reads `Level1Director` or `level1_slice_replay.gd` and replays AI", and retire the heavy-spawns lit replays in t1 too.

**m6. t10's "EMP pause" row cannot be reached (t10).** The player's EMP skips asteroids (`emp_blast_module.gd:9`, `_IMMUNE_CLASSES`), and allies are in `allies`, not `enemies` (`ally_fighter.gd:30`). **Fix:** move the row to a route `BaseEnemy` (after B3) and drop it for asteroids and allies.

**m7. Launch routes cannot be drawn and break the flat-params rule (t16, t17, t18).**
- `RouteCue.params` is "flat values only" (`:175, :231`), yet `CarrierRouteActions.launch(..., route: EnemyRoute)` (`:520`) takes a route. The tender passes `.tres` paths "saved under the layout's folder" (`:512`), and bay `assault_routes` live on the boss scene.
- The owner cannot draw any of these in the layout.
- **Fix:** add a `RouteLaunchPath` (`Path2D`) child of a `LayoutSpawn`, referenced by node name in the cue's params and compiled to an `EnemyRoute` relative to the launch point.

**m8. t18 authors Dreadnought bay routes for a boss that is in no level.** That changes `test_dreadnought_reinforcements.gd::test_assault_escorts_fire_within_three_seconds_of_launch` (`:314`) without a sanction. **Fix:** author only the fortress bays. An empty `assault_routes` keeps today's `start_engaged`, so the Dreadnought gates stay untouched.

**m9. `planSections` gaps.**
- t7 needs 2.5 (`describe()` for the cue enum) and 2.9 (`LayoutBudget` is the type of `AssaultLayout.budget`, and the no-`enemy` case is "a lint error").
- t8 needs 2.4 (the end rule and `min_exit_speed` behind L3/L8).
- t18 needs 2.12 (escorts fire through fighter / Gatling cues).
- t21 needs 2.12 (`fighter_low_sweep` / `aimed_burst`).
- t9 lists 2.20, but the templates arrive in t19: say t9 tests its picker on a fixture template.

**m10. The converter "kept in the repo for reference" will not survive (t20, t23).**
- `test_project_load_integrity.gd` compiles every `.gd` outside `addons/` (`SKIPPED_DIRS` `:61`), and that includes `tools/` and `docs/`.
- After t20 the converter's source (`_build_section_*()`) is gone, and after t23 it names `StraightMovement` / `EnemyPathMover`.
- **Fix:** delete it at the end of t20; git keeps it.
- Also state that the Carrier, the one world-anchored-x route ship, converts with anchor `WORLD_X_VIEW_Y`.

**m11. `test_no_rails.gd`'s `.move(` pattern hits `move_state.move(...)`** at `test_player_hazards.gd:297, 301` and `test_player_boost_disruption.gd:416`. **Fix:** match a `SpawnConfig` / `b.` receiver, or exclude `move_state`.

**m12. Unexamined reuse: the old movement can already express "fly here, stop, leave".**
- `CurveMovement` (`global/resources/movement/curve_movement.gd`, an editor-drawn `Curve2D` at constant baked speed), `HoldMovement` and `SequenceMovement` already do this, so §1's claim that the old tool "cannot express 'fly here, stop, shoot, leave'" is true only for *shoot*.
- Replacing them is defensible (pixel coordinates without `WORLD_SCALE`, stop-indexed cues, a pure timeline for the lint and the editor, the phase's retirement mandate).
- **Fix:** add the alternative and that reasoning to §2.1.

**m13. §2.16 misstates the Heavy Gunship.** Its mounts and the overheat/VENT logic are ticked by the brain (`heavy_gunship_brain.gd:653–660`), not by the mounts themselves, so with the brain suspended nothing runs "off the mounts". **Fix:** say the action ticks the mounts (and owns heat/VENT, or drops it on routes), and say whether a route gunship vents.

**m14. No scoring row for route ships (t6).** **Fix:** add a `ScoreTracker` row: a route ship killed counts as a kill, a route end counts as an escape (×0.75 combo), and mirror and train copies each enter the wave tally.

**m15. t5 changes the timing semantics behind three wall-clock tests.** The ENEMIES_CLEARED timeout moves from wall time to physics time, and `test_station_assault_section.gd` (header `:12–16`), `test_level_director_polling.gd:53–72` and `test_level1_fortress_section.gd:63, 129` are sized to the old wall-clock semantics. **Fix:** name them in t5, with edits limited to budgets and comments, or ESCALATE.

# Round 6 (re-plan 2ea990e)

VERDICT: CHANGES_REQUESTED

**How revision 7 handled round 5.** Well, and checked against the code. B1: actions are now found from the root script's path and built with `.new()`. I re-ran the editor case in a scratch Godot 4.6.3 project (`--headless --editor` with an enabled `EditorPlugin`). A `@tool` plugin calling a **static** method of a non-tool class, `PackedScene.get_state()`, `Script.get_base_script()`, `.new()` on a non-tool `RefCounted` and its `describe()` all work. Reading the exported fields of a non-tool `.tres` works too, defaults included. So the resolution design holds. B2: the template contract (entry edge, slide range, slide only along the edge), the 10-fix escalation line and the t20a / t20b split are in place. B3: `answers_emp()`, the follower-counted window and the real-module row all match `base_enemy.gd:184–223` and `emp_blast_module.gd:39–47`. B4: I listed all 45 `test_*` functions of `test_engagement_deadline.gd`, and every one is in the §2.21.2 map at the right line. B5: `TurretGroup` seed forwarding plus the t5 row. Most minors are fixed as asked. m1 is only partly fixed (see N2 and m8 below). One new problem would stop a task. Level 1's lasers kill enemies, routes cannot dodge them, and L9 makes that an error, so the t20a conversion will pass the 10-hand-fix escalation line by construction. Everything else is minor and fits into the named tasks.

## Round-5 findings

| # | Status | Evidence (plan / code) |
|---|---|---|
| B1 placeholder enemy scripts in the editor | **Resolved** | *For every task* (`3-plan.md:49–54`), §2.5 `script_for_script` / `script_for_scene` / `describe_scene` (`:290–301`), the non-instantiation sweep (`:326–327`), and the smoke script opening a fixture layout with a real `fighter.tscn` spawn (`:528–531`). Reproduced in a scratch 4.6.3 editor: static call, `get_state()`, `get_base_script()`, `.new().describe()` and exported-field reads of a loaded non-tool `.tres` all work. A residual for non-tool **resources with methods** is new minor m1 |
| B2 template contract, t20 size | **Resolved** (new problems in the conversion: N1, m3) | `entry_edge` / `slide_range` (`:195–196`), the contract and placement rule (§2.20, `:719–735`), the escalation line (`:777–778`), the t20a / t20b split (§2.21, `tasks.json`) |
| B3 legacy EMP stun on route ships | **Resolved** (small residual, m10) | §2.4 (`:254–263`); `base_enemy.gd:184–223` has everything it relies on (`_emp_left`, `_step_emp`, `EMP_CLOCK_EPSILON`, `apply_emp` → `on_emp_started`); the real-module row (`:276–279`) |
| B4 deadline rows dropped | **Resolved** | L8 (b) and L13 (`:480, :485`), the row-by-row map (`:802–811`), all 45 functions of `test_engagement_deadline.gd` accounted for at the cited lines, `test_layout_boss_tails.gd` (`:825–827`) |
| B5 unseeded turret group | **Resolved** | §2.6 seeds (`:345–352`), t5 row (`:368–369`), t22 spawner sweep (`:865–869`). Note: `LaserFence` spawns nothing (posts are scene children `$PostA` / `$PostB`, "a post has no brain", `laser_fence.gd:64–65, :185`), so its forwarding is a no-op (m12) |
| m1 idle-frame and random holes | **Partly** | The director's waits, the steady view, seeded splits and the boundary / shake rows are in. Still open: the `LaserRay` lethal transition is animation-driven (N2), allies fire on `_process`, `Level1Director` runs `PROCESS_MODE_ALWAYS`, and bosses read the shaken `view_rect()` (m8) |
| m2 lint at rest | **Resolved** | the pan box (`:465–469`), L2 / L8 / L9 over it, t20b's parked high / low replays (`:828–831`) |
| m3 closest offset, mirrored handles | **Resolved** | `:210–216`, the rows at `:220–223` |
| m4 follower before the actor's ready | **Resolved** | `:234–237`, row `:275–276` |
| m5 family test sanctions, t1 wording | **Resolved** | `:155–167`, sanction paragraphs in §2.13–§2.18 |
| m6 unreachable EMP row | **Resolved** | `:556–557` |
| m7 launch routes | **Resolved** | `RouteLaunchPath` (`:428`), §2.17–§2.19 |
| m8 Dreadnought bays | **Resolved** | `:706–707` |
| m9 planSections | **Resolved** (t22 now lacks 2.8, m12) | `tasks.json` t7 / t8 / t18 / t21; t9 fixture template (`:522–524`) |
| m10 converter vs load test | **Resolved** | `:783–785`; Carrier `WORLD_X_VIEW_Y` (`:773`) |
| m11 `.move(` pattern | **Resolved** | `:885–889`. I grepped every `.move(` in `*.gd` that does not follow `.at(`: all are comments, which the sweep blanks |
| m12 reuse of the curve / hold / sequence movements | **Resolved** | §2.1 rejected alternative (`:127–133`) |
| m13 gunship mounts brain-ticked | **Resolved** | `:641–647` matches `heavy_gunship_brain.gd:642–660` |
| m14 scoring row | **Resolved** | `:410–413` |
| m15 wall-clock tests | **Resolved** | `:356–360` |
| §8 note | n/a (no finding) | the §8 table answers every round-5 item |

Count: **19 resolved, 1 partly (m1), 0 not resolved.**

## Blocking

**N1. Level 1's lasers kill route ships, routes cannot avoid them, and L9 makes every crossing an ERROR. Converting level 1 then needs far more than 10 hand fixes, so t20a escalates by construction (t8, t20a; also t5, t21).**
- **The lasers kill enemies.**
  - `laser_ray.gd:76, :79, :85`: beam width 56 px, damage 9999, `_HIT_MASK = 128 | 256 | 512`. The fighter's hurtbox is layer 512 (`fighter.tscn:87`).
  - A column is 12 × 128 px long from y −380, so it covers the whole world height.
  - Phase 8 handled this with avoidance (`registers_hazard`, CLAUDE.md *Level 1's laser columns*). A route ship cannot avoid anything.
- **deep_space is nearly un-routable.**
  - It has 84 spawn lines, with waves about every second from 0 to 29 s.
  - The column sets at 6 / 14 / 22 s (`level_1_director.gd:115–119`) keep a warning or lit column on screen from 6 s to about 30 s.
  - L9 (`3-plan.md:481`) errors on any overlap while a column is warning or lit, and widens a `VIEW_AT_SPAWN` route's x by ±100 px (the pan box). For the 6.0 s set (x 128 / 640 / 1152) the forbidden bands are then x ≈ [−29, 285] ∪ [483, 797] ∪ [995, 1309].
  - A ship may live only in two strips about 200 px wide, and the 14.0 s set's free strips do not overlap them.
  - The default templates cross the bands by design: `fighter_dive` "curves out past the far upper corner", and `fighter_side_pass` crosses the whole screen.
  - planet_approach (six sets) and cloud_descent (three) are the same over long spans.
- **L9 never sees the wall at the start of the level.**
  - `LaserWallWave` is placed in `level_1.tscn:46`, not by the director. It has 12 rays at x 28–644, auto-start, warn 3 s, active 4 s (`laser_wall.tscn`).
  - It walls off the left half of the screen for deep_space 0–8 s. It is not a `LayoutEvent`, §2.21.1 never mentions it, and route ships flying through it simply die.
- **Fix.** Decide this in the plan, as owner choice 10:
  - **Default (simplest, and Phase 8's own intent that columns should not kill enemies):**
    - Level lasers do not hit route ships. Set `hit_mask_override` to the player's hurtbox layer on the director's columns and on `laser_wall.tscn`'s rays (in t5, beside `physics_clock`).
    - L9 becomes a WARNING (readability only).
    - In t20a, the `LaserWallWave` becomes a `LayoutEvent` (a new append-only `LayoutEventKind`).
  - **Alternative (keep the kill):**
    - L9 checks only the lethal span (N2).
    - Spawns alive during a column window use `WORLD_X_VIEW_Y` so the ±100 px uncertainty disappears.
    - The wall becomes a `LayoutEvent`.
    - L9 hand fixes get their own counted budget in §2.21.1, and t19 ships column-aware variants of the templates.
  - Either way, reword t21's carrier sentence (`:839–840`) to match.

## Minor

**m1. Editor safety stops at enemy scenes, but the editor also calls methods on non-tool resources (t7, t8, t9).**
- In my scratch run, calling a method on a non-tool `.tres` loaded in the editor gives `SCRIPT ERROR: … Attempt to call a method on a placeholder instance`. Reading its fields works.
- `FormationResource` has no stored slots: they exist only through `compute_slots()`, which each of its six subclasses overrides (`global/resources/formation/formation_resource.gd:19`).
- L8's slot offsets, L9's per-copy sweep, L10's counts and the model's `alive_at()` all need the slots, so on any formation spawn (level 1 has several) the dock's lint and preview hit a script error.
- The smoke fixture has no formation, so it cannot see this.
- **Fix:** add `@tool` to `formation_resource.gd` and its six subclasses (pure math), and to any data script whose methods the editor calls (`EnemyRoute`, `RouteStop`, `RouteCue`, `LayoutBudget` if they gain methods). Extend *Editor-safe code* to "resources: fields only, or `@tool`". Add a formation spawn and an "add spawn from template" call to the t9 smoke fixture.

**m2. `LaserRay.physics_clock` misses the transition that makes the beam lethal, and L9's window is short by it (t5, t8).**
- The beam becomes lethal when the `laser_increase` animation finishes (`laser_ray.gd:203–225`), which runs on idle frames: 7 frames × 0.4 at 5 fps ≈ 0.56 s.
- Re-hits come from a `Timer` on the idle clock (`:131–134`).
- So t5's row "turns lethal on the tick its warn time is used up" fails against the real ray.
- L9's window `time .. time + warn + active` (`:481`) misses the tail of the lethal span. The existing replay helper already knows that span ends at warn + increase + active (`tests/helpers/level1_slice_replay.gd:177–202`).
- **Fix:** with `physics_clock`, count INIT / INCREASE / IDLE / DISSOLVE on physics, taking the INCREASE and DISSOLVE lengths from the `SpriteFrames` as `level1_slice_replay.ray_timing()` does, and run the re-hit timer with `TIMER_PROCESS_PHYSICS`. L9 reads the same timings. Reword t5's row to "lethal on the tick warn + increase is used up".

**m3. Some legacy spawn points fail L2, but the equivalence check pins every point to 0.01 px and the hand-fix list omits L2 (t8, t20a).**
- The Laser Tender at `.at(-300, -200)` is view (40, −40) with radius 40 (`laser_tender.tscn:15`). It is 40 px out and needs 56.
- The Carrier at `.at(55, -260)` is view y −160. Its "half diagonal" radius of the 176 × 280 rectangle is 165, so it needs 181 px; its real rectangle is 20 px out.
- §2.20's counts are also off: BOTTOM spawns are 32, not about 6; side spawns are 45, not about 30; and 19 TOP spawns are off the −440 line, at y −40 to −640.
- **Fix:**
  - L2 uses the hull's rectangle AABB for rectangles (as the end rule does), not the circle.
  - t20a may move point 0 outward along the edge normal to satisfy L2, listing each one.
  - The equivalence table carries those as named exceptions.

**m4. `test_spawn_camera_pan.gd` breaks in t5 / t10 without a sanction (t5, t10).**
- It uses a plain `Camera2D` (not an `ArenaCamera`) with `cam.offset`, calls `wm._process(0.0)`, and checks that the bonus drone lands at rest + pan + (−680, 60) (`:33–125`).
- `spawn_position()` reads `ArenaCamera.follow_offset()`, which a plain camera does not have.
- After t10 the bonus drone is a route whose `AssaultFrame.origin()` is ZERO, with a `push_error`, when there is no arena (`3-plan.md:231–232`).
- Only t20b sanctions this file, and only for builder bodies.
- **Fix:** sanction it in t5 and t10 (an `ArenaCamera` rig and `advance()`, keeping the "spawn includes the current pan" intent), or fall back to `Camera2D.offset` for a non-arena camera.

**m5. t5 uses `ArenaCamera.follow_offset()`, which t3 adds, but t5 depends only on t1 and is scheduled "in parallel with t2–t4" (`tasks.json` t5, `3-plan.md:923`).** Both tasks then edit `arena_camera.gd`, or t5 calls a method that does not exist yet. **Fix:** make t5 depend on t3, or move `follow_offset()` / `steady_view_rect()` into t5 and have t3 depend on t5.

**m6. "`_wait_tick` is emitted from the director's `_physics_process`" (`3-plan.md:336`) deadlocks if read literally (t5).**
- `_advance()` switches processing off for WAVES_COMPLETE and ENEMIES_CLEARED sections (`level_director.gd:104–110`), so a physics-process emitter stops exactly while the waits need it.
- **Fix:** connect `_wait_tick` to `get_tree().physics_frame` the way it is connected to `process_frame` today (`:31–51`), with the same disconnect and final emit in `_exit_tree()`.

**m7. Pending delayed spawns can leak out of an ENEMIES_CLEARED section (t5, t6, t8).**
- `waves_complete` fires when the last wave **triggers**, and the clear-wait polls the container's child count. A delayed spawn, a train member or a formation slot still pending while the container is momentarily empty lets the section advance, and the pending ship then spawns into the next section (`level_1_director.gd:301–303` documents the trap).
- Trains make this likelier.
- **Fix:** in t5, have the clear-wait (or `waves_complete`) also wait for `WaveManager`'s pending list to drain, and say whether `load_section()` clears that list. Add a t5 row.

**m8. Three determinism holes outside the hash the gate takes (t3, t5, t10).**
- `Level1Director` sets `PROCESS_MODE_ALWAYS` (`level_1_director.gd:82`). Its event schedule, which keeps running from `_physics_process` after t5, advances while the game is paused and `WaveManager` does not, so a pause shifts columns relative to waves.
- Allies fire through an `AttackController` on `_process` (`ally_fighter.gd:45`, `attack_controller.gd:30`), and their kills land on frame-dependent ticks.
- OWN bosses and the world-anchored `TurretGroup` (`turret_group.gd:67–68`) read `EnemyWorld.view_rect()`, which includes `CameraShake`'s `randf_range` (`camera_shake.gd:48–49`; the player's hits shake the camera).
- **Fix:**
  - Run the schedule on a pausable clock, ideally from `WaveManager.advance()`.
  - Set the ally controller's `driven_by_brain` and tick it from physics.
  - Simpler than a second rect: make `ArenaCamera.enemy_view_rect()` itself shake-free, which serves every Assault reader; `steady_view_rect()` is then unnecessary.

**m9. The Support Ship's ward cannot be "the brain's ward API" on a route (t15).** The brain refuses and drops any ward that is not `is_ai_driven()` (`support_ship_brain.gd:389, :477`), and every route ship answers false. **Fix:** in §2.16, the action sustains the ward's `EnemyShield` directly, does not go through those filters, and does not change the Open Space brain.

**m10. EMP on route ships: two loose ends (t3, t8).**
- `Carrier.apply_emp()` calls `_carrier_brain.on_emp_refreshed()` on a second EMP (`carrier.gd:149–154`), even though the brain is suspended. Guard it like `on_emp_started()`.
- Each player EMP holds every route ship for up to 5 s (cooldown 15 s), so lifetimes are no longer exact for L8 / L9 / L10. State in §2.9 that this is accepted, as it is today for AI budgets, and that the ENEMIES_CLEARED timeout still frees what is left.

**m11. t3's EMP row asserts "a running test action was cancelled" (`3-plan.md:279`), but actions and cue firing arrive in t4.** **Fix:** move that assertion to t4's rows.

**m12. `tasks.json` and the seeded-spawner list.**
- t22 builds `determinism_boundary_layout.tscn`, but it does not list 2.8, which says how a layout is built. Add it.
- §2.6 and §2.23 name `LaserFence` as a seeded spawner, but it instantiates nothing and its posts have no brain. Drop it from t5 and from the list, or the sweep's "listed but not found" case is undefined.

**m13. t22's 3.5 s allotment is optimistic (t22).**
- It runs deep_space 0–12 s five times: two at 16×, one at 8×, the shaken run and the changed-track boundary. It also runs the fixture twice.
- Phase 10's comparable lit replays cost about 1 s each, so 3.5 s × 1.5 is likely exceeded at the 236.4 s worst case.
- **Fix:**
  - Drop the duplicate 16× run: 16× against 8× already proves run-to-run equality.
  - Run the shake and track rows over 0–6 s, and stop the track row at the first differing tick.

# Round 7 (re-plan 77acd0d)

VERDICT: APPROVED

**Summary.** Revision 8 answers all 14 round-6 findings, and I checked each answer against the code, not only against the plan text. The blocking N1 is settled by owner choice 10 as recommended:
- `LaserRay.hit_mask_override` already exists and is read in `_ready()` (`laser_ray.gd:56, :127`).
- L9 becomes a WARNING, so t20a no longer hand-fixes crossings.
- The opening wall becomes a `LASER_WALL` `LayoutEvent`.

The laser-clock design matches the real state machine: INIT / INCREASE / IDLE / DISSOLVE (`:182–256`), `lethal_window()` = (w + increase, w + increase + active), and `ray_timing()` gives 0.2 / 0.56 / 0.84 s (`test_level1_heavy_spawns.gd:505–509`). The race is untouched: `race_laser.tscn` inherits `laser_ray.tscn` with defaults. `test_laser_ray_hit_mask.gd` and the `registers_hazard` / wall rows of `test_level1_laser_columns.gd` stay green.

The gate-time sums close: 13.5 s before t20b, 5.1 s after; 233.82 − 13 + 13.5 − 3.0 + 5.1 = 236.4 s.

There is one real gap in the laser change, and it is minor:
- Allies sit on the player's hurtbox layer, so "hurts only you" does not spare them.
- Both deep_space allies still die in level lasers, as they do today (R7-m1).

The other findings are small and fit into t5, t8 and t20b. Nothing here stops a task, turns the gate red or breaks the main deliverable.

## Round-6 findings

| # | Status | Evidence (plan / code) |
|---|---|---|
| N1 lasers kill route ships; L9 errors; the wall is unchecked | **Resolved** (an ally residual is new R7-m1) | Owner choice 10 (`3-plan.md:31`). §2.6 `hit_mask_override` 128 on the columns and the 12 wall rays (`:378–383`); the export exists, `laser_ray.gd:56, :127`. L9 is a WARNING (§2.9 table). `LASER_WALL` event (§2.8 table, §2.21.1 step 1, §2.21.2 step 1). The wall's numbers match `laser_wall.tscn` (x 28 + 11 × 56 = 644, warn 3.0) and `level_1.tscn:46–47` ((0, −380)). The t21 carrier sentence is reworded (§2.22) |
| m1 editor calls methods on non-tool formation resources | **Resolved** | §2.8 "Editor-callable resources are `@tool`" plus the source-check row. `formation_resource.gd:19` and its six subclasses in `global/resources/formation/` are pure math (`cluster_formation.gd` uses a fixed `random_seed`). The t9 smoke now has a formation spawn and `ASSAULT_LAYOUT_SMOKE=1` |
| m2 beam lethal on an idle animation; re-hit on an idle timer | **Resolved** | §2.6 counts every phase on physics, takes lengths from `SpriteFrames`, uses `TIMER_PROCESS_PHYSICS` and `lethal_window()`. Line refs `:189, :203–225, :237` are correct. Its w = init case matches `:208–209`. t5's row is reworded |
| m3 tender and carrier fail L2 | **Resolved** | L2 / L3 use the AABB half-extent along the normal (§2.9 L2). Carrier hull 176 × 280 (`carrier.tscn:37`): view y −160 ≤ −156, clean. Tender r 40 (`laser_tender.tscn:15`) at view (40, −40) is pushed 16 px. Pushes are named exceptions in step 3 |
| m4 `test_spawn_camera_pan.gd` unsanctioned | **Resolved** | Plain-`Camera2D.offset` fallback (§2.4 *Origin*, §2.6 *Spawn anchor*). Sanctioned in t5 (the call only) and in t10 (the bonus-drone trigger only) |
| m5 t5 without t3 | **Resolved** | `tasks.json` t5 depends on `["t1","t3"]`; §3 step 2 |
| m6 `_wait_tick` stalls with processing off | **Resolved** (a pause residual is new R7-m4) | §2.6 connects to `get_tree().physics_frame` exactly where `process_frame` is connected today (`level_director.gd:31–51`). `_advance()` turns processing off at `:104–110`, as the plan says. A row runs with processing off |
| m7 pending spawns leak out of ENEMIES_CLEARED | **Resolved** | `pending_count()`, kept across `load_section()`, and the clear-wait drains it (§2.6). t6 train row (§2.7) |
| m8 pause, allies on `_process`, shaken view | **Resolved** | Pause guard (§2.6). `AttackController.driven_by_brain` / `tick()` exist (`attack_controller.gd:16, :30–37`). `enemy_view_rect()` becomes `offset − _applied_shake` (§2.4); `EnemyWorld.view_rect()` delegates to it (`enemy_world.gd:61–65`) |
| m9 Support ward refuses non-AI partners | **Resolved** | §2.16 sustains the partner's `EnemyShield` directly; row with a route-driven partner |
| m10 Carrier repeat EMP; lint slack | **Resolved** | §2.4 guard on every override (overrides found: `carrier.gd:149`; fortress, dreadnought and jammer are not route ships). Slack accepted in §2.9 |
| m11 EMP cancel row in t3 | **Resolved** | Moved to t4 (§2.5, `tasks.json` t4) |
| m12 t22 lacks 2.8; LaserFence | **Resolved** | `tasks.json` t22 lists 2.8; LaserFence is dropped from §2.6 / §2.23 with the reason |
| m13 t22 allotment | **Resolved** | One 16× and one 8× run; shake and track rows over 0–6 s, the track row stopping early (§2.23) |

Count: **14 resolved, 0 partly, 0 not resolved.**

## Blocking

None.

## Minor

**R7-m1. "Level lasers hit only the player" does not spare allies: `AllyFighter`'s HurtBox is on layer 128, the player's layer (t5, t8; summary and owner choice 10).**
- **The evidence.**
  - `ally_fighter.tscn:41–43`: `collision_layer = 128`, the same layer as `player_fighter.tscn:335`.
  - So `hit_mask_override = 128` (§2.6) still kills allies. Owner choice 10 and the summary promise that allies are unhurt.
  - t5's row tests only a 512 enemy and an asteroid, so it passes on this gap.
- **Concrete cases in level 1.**
  - The deep_space 5.4 s ally (`.at(-180, 400)`, view (280, 1160), hurtbox r ≈ 15) appears inside the opening wall: x 0–672, y −380…1156, lethal 3.56–7.56 s.
  - The 8.2 s ally at x 640 climbs at 310 px/s into the 6.0 s set's x 640 column, which is lethal from 9.56 s.
  - On fixed routes both die every run. L9 only warns, and t20a never fixes warnings.
- **The layer cannot change.** Enemy rounds hit allies through 128 (the ally hurtbox mask is 1281).
- **Fix:** add a `LaserRay` export `player_only := false`. When it is true, `_on_area_entered` / `_on_continuous_tick` skip a HurtBox whose owner is not in group `player` (`player_base.gd:102`; allies join `allies`, `ally_fighter.gd:30`). Set it beside `hit_mask_override`, and add a t5 row with a real `ally_fighter.tscn` in the beam. Otherwise reword choice 10 to "enemies and asteroids" and make L9 an ERROR for ally routes.

**R7-m2. `test_level1_laser_columns.gd` after t20b: it keeps content pins, and one of them may go red (t20b).**
- **Content pins contradict owner choice 5 and §4.2.**
  - §2.21.2 keeps the file's "schedule … rows". Two of them pin content: `test_schedule_keeps_the_shipped_times_and_column_counts` (typed `SHIPPED_TIMES`, "34 columns in all", `:13–17, :52–61`) and `test_the_non_column_events_are_still_scheduled` (`{deep_space: 2, planet_approach: 3, cloud_descent: 1}`, `:64–75`).
  - The owner's first column edit in the editor would fail the gate.
- **The wall can turn the count row red.**
  - If t20b routes the `LASER_WALL` event through `_build_schedules()` (which "reads the events"), deep_space's non-column count becomes 3 and the row fails.
- **Wording problems.**
  - "The AI rows of `test_level1_laser_columns.gd`": the file has none.
  - The new "wall starts within one tick" row is added to a file the plan also calls "unedited".
- **Fix:**
  - t20b retires those two content rows. It keeps the bound-arguments consistency row (`:36`), the `registers_hazard` rows and the wall rows.
  - It states whether the wall goes through `_build_schedules()`.
  - It sanctions the new row by name, or puts it in a new file.

**R7-m3. L7's `own_allowlist` includes `LaserRay` (§2.9 L7), and `WaveBuilder.laser()` exists (`wave_builder.gd:142`) (t8).**
- An OWN `LaserRay` spawn gets neither `physics_clock` nor the player-only mask, and L9 does not look at it. It would be a lethal, idle-clocked laser that slips past both owner choice 10 and the determinism rules.
- Level 1 places none: grep finds no `.laser()` caller.
- **Fix:** drop `LaserRay` from the default allowlist. Level lasers are `LayoutEvent`s only.

**R7-m4. `SceneTree.physics_frame` fires while the tree is paused (t5).**
- I verified this in a scratch Godot 4.6.3 project: 29 of 30 frames emitted with `paused = true`.
- So a `_wait_tick` handler that adds physics delta advances the ENEMIES_CLEARED timeout and the 0.2 s settle (`level_director.gd:153–157, :160–200`) during a pause. Pausing comes from `pause_menu.gd:136`, `player_menu.gd:117` and `dialog_player.gd:59`.
- Today's wall-clock deadlines already count pause time, so this is not a regression. But §2.6 guards `Level1Director`'s schedule against pause and not these waits.
- **Fix:** accumulate only when `not get_tree().paused`. Extend t5's pause row to an ENEMIES_CLEARED timeout.

**R7-m5. Nits (owning tasks in brackets).**
- **Stale task title [t8].** t8's title still reads "no path through a lit laser"; L9 is now a warning.
- **Missing planSection [t20b].** t20b's planSections lack 2.8 (the `LayoutEvent` / `LayoutCompiler.events()` shape it consumes). The code exists by then, so this is minor.
- **Wrong method name [t3].** §2.4 says `ArenaCamera._process` writes `offset`. It is `_physics_process` (`arena_camera.gd:122, :146`), which is the better fact for determinism.
- **Stale comments [t5, t26].** `laser_ray.gd:47–52, :64–67` and `test_laser_ray_hit_mask.gd:11–13` still say level columns use the full mask and kill AI enemies. t5 updates the script comments; t26 updates the docs.
- **Late animation signal [t5].** With `physics_clock`, the `laser_increase` branch of `_on_animation_finished` (`laser_ray.gd:211–225`) must not run. Otherwise a late idle-frame finish starts a second `create_timer(active)` dissolve. The plan's "no longer drive the phase" covers this, and t5's 4× / 16× row would catch it.
