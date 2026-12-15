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
