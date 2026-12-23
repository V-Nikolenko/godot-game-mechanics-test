VERDICT: CHANGES_REQUESTED

# Review, round 1

The plan is sound and unusually accurate. I re-measured every sprite, re-ran the rim prototype, swept the config fields and dead members again, and checked the lights, the Bomber, the
routes, the rounds and the phase names in the code. Almost every claim holds. One finding is blocking: the t6 gate, built exactly as §2.6 describes it, is red on its first run, and the task's acceptance
criterion ("green with exactly the listed PENDING entries") cannot be met. The fix is a few words. The rest are minor and can go in with the same edit.

## Verified (no finding)

- **§2.1** Every listed member has no reference in code, tests, scenes or by string. `LevelResource`, `load_level()` and `WaveBuilder.level()` reference only each other. The six PNGs have no path or uid reference in any scene,
  resource, script or project file (`laser_wall.png` is named in `laser_emitter/ENEMY.md:20` as a rejected orphan). `apply_alternate()` is used only by its unit rows.
- **§2.2** A fresh sweep over all enemy configs with comments stripped finds exactly the plan's six unread fields and no other. `BossPhaseDriver` can take `own_phase()` before `bind()`: `phases` is read only from `bind()` on, by id
  and by value. The ids `critical` / `shields_exposed` and the fields `health_ratio` / `count` exist.
- **§2.3** `RouteDash._lock()` sets ARMED (`route_dash.gd:141`), the Ram freezes at `ram_corvette_brain.gd:539-541` while yellow, the Swarm sets ARMED in `_enter_burst()`, and both boss cores blink COMMIT. The tests that pin these
  states are the ones the plan names (`test_route_actions_dash.gd:135`, `test_ram_corvette.gd:770`, `test_swarm_drone.gd:281`, `test_space_fortress.gd:558`, `test_dreadnought.gd:505`). No phase snapshot reads a live light.
- **§2.4** Apart from the Salvage Drone (finding 3), the light nodes are where the plan says. No test pins a light's scale and no script writes it.
- **§2.5** `_capturing()`, `_time_to_start()`, `_t_approach_left`, `_replan_clock` and `_choose()` exist as described. Level 1 has exactly two Bombers (58.0 s, 98.0 s) with the stated cues, and `bomber_cross_top.tres` is the only template
  that drops. Lint L4, L5 and L6 accept an extra non-firing cue with a negative offset. No test pins the Bomber's cue count or its exact action set.
- **§2.6** My independent measurement matches every share in the plan within 1 point. The share half of `PENDING` is complete. Cloud shares are 100 % everywhere, `get_image()` works headless (uncompressed RGBA8), and measuring the
  whole roster and ordnance unoptimised took about 2.5 s including engine start and loading.
- **Rim prototype** re-run on all 26 files: 100 % on both backgrounds, Hacker 93 %. Rockets reach 100 % on their own pixels. No file has an opaque corner, so the tool's refusal rule stops none of them.
- **§2.7-2.8** The sprite files exist and are the ones the scenes use. `hacker_frigate.png` is shared with the Disruptor. No race, ally or hub scene uses a file to be rimmed. The lens pin is `test_ph8_sprites.gd:300`.
- **§2.9** The Pulse Round has 8 s / 1400 px. The Razor writes 250 px/s and its own damage. `CORE_RING_ROUND` is one constant that the pool sizing and the tests read.
- **§2.11-2.12** Transforms, radii and markers are as stated. The hurtbox gate is coverage-only, so an r 18 hurtbox passes.
- **§2.13** Every phase name in the table exists in its enum.
- **§2.14-2.17** There are 28 enemy directories and 25 `ENEMY.md` files. The tables cover 11 + 10 + 4 files plus the three variants, so nothing is missing.
- **Phase borders** Nothing builds into Phases 18-20. The `DECISIONS.md` Phase 17 section agrees with the plan.

## Findings

### 1. BLOCKING - The size half of the t6 `PENDING` list is wrong, so the gate is red as specified (t6, also t10, t11)

- **Where:** plan §2.6 items 3 and 4; `razor_drone.png`; `bonus_drone.tscn:27-30`; `bonus_drone.gd` `_ready()`; t6 acceptance criteria.
- **Evidence:**
  - Razor class is 40-56 "with a 10 % tolerance", so the minimum is 36.0. The Razor is drawn 28 x 36, so it **passes**. The plan lists "sizes Razor 36" in `PENDING` and also says "a pending entry that passes fails the gate".
  - The Bonus Drone is 18 x 16 px at scale 1 in its scene. The 1.5x is written only in `_ready()`. Read from the scene (or an instance outside the tree) its size is 18, below 24 x 0.9 = 21.6, so it **fails** and is not in the size list.
  - t6 must be "green with exactly the listed PENDING entries". That is impossible. The obvious repair, dropping the Razor entry, leaves a gate that accepts the undersized Razor this phase exists to fix.
- **Fix:** Drop the 10 % tolerance. Give the Twin-Laser Drone, the only ship that needs it, its own range 22-36 with the reason written down. I checked every other ship: all lie inside their untoleranced range except the three to fix.
  Then the start list is: sizes Razor 36, Corvette 69 and Bonus Drone 18 (task t10). Say that size is read from the scene file, not after `_ready()`. State in §2.10 that t10 removes both Bonus Drone entries (share and size).

### 2. Minor - "The root-level sprite" is ambiguous (t6)

- **Where:** §2.6 item 1. `mine_layer.tscn` also has a root-level `Hatch` (21 % on the hub), `power_source.tscn` a `Glow` (0 % on clouds), and `sniper.tscn`, `support_ship.tscn`, `hacker_disruptor.tscn` a second one too. The hull node is named
  `Sprite2D`, `AnimatedSprite2D`, `Base` or `Hull`.
- **Fix:** Say "the **first** root-level `Sprite2D` / `AnimatedSprite2D` in tree order; later ones are overlays". I checked that this picks the hull in all 28 scenes.

### 3. Minor - The Salvage Drone has a state light (t4)

- **Where:** §2.4 puts it on `NO_LIGHT`. `salvage_drone.tscn` has a `StateLight` at (0, 8), and `test_salvage_drone.gd:253` reads it.
- **Fix:** Remove it from the `NO_LIGHT` examples and add it to the 1.5 list (44 px drawn). The Support Ship indeed has none: drop the "if".

### 4. Minor - Two white lights that do not mean "the aim is frozen" are not in the exceptions (t3, t14)

- **Where:** the state-language rule, §2.3, and the line planned for `state_light.gd`'s header.
- **Evidence:** `wreck.gd:253` blinks COMMIT / CHARGING while an explosive wreck's fuse burns. `hacker_frigate_brain.gd:174` and `hacker_frigate_route_actions.gd:80` show COMMIT for the whole 1.6 s Hijack Pulse, in which darts chase rockets and no aim is frozen
  (pinned by `test_hijack_pulse.gd:663`). The new header would be false for both.
- **Fix:** Record both as exceptions in *For every task* (white = "the attack is committed"; for the wreck, "about to explode"), or word the rule so that it covers them. No code change is needed.

### 5. Minor - The default kill does not kill a Ram Corvette (t13)

- **Where:** §2.13, "`kill` defaults to a `received_damage` on the root hurtbox". Only the Carrier, Fortress and Dreadnought are named as exceptions.
- **Evidence:** `ram_corvette.gd:128-133` refuses every hit while a plate lives, and exposure is deferred after the last plate breaks.
- **Fix:** Name the Ram: break its three plates, let the deferred exposure run, then hit the root. Also note that a Hacker spawned inside its `min_range` of 420 px breaks off first, so its family spec needs a spawn beyond 420 px and within
  `pulse_trigger_range` 870 px; the shared 360 px geometry does not suit it.

### 6. Minor - The new shooters are left out of the round-lifetime sweep (t9)

- **Where:** §2.9 says `test_enemy_bullet_lifetime.gd` passes "unedited apart from a scene path".
- **Evidence:** `test_every_round_clears_its_own_lifetime_at_its_slowest_fired_speed()` lists the speeds that fire each round. `CLAUDE.md` describes that sweep as reading the shooters' config fields, so that a retuned shooter cannot outrun its round. The Razor becomes a Pulse shooter and
  RING is a new round, and neither would be covered.
- **Fix:** Add `RazorDroneConfig.pulse_speed` (250) to the PULSE entry and a RING entry with `core_ring_speed` (210). Both pass: 5.6 s <= 8 s, and 11.4 s <= 18 s.

### 7. Minor - The "nothing references `enemy_bullet.tscn`" row fails on a comment (t9)

- **Where:** `defense_turret/mounts/burst_cannon_mount.gd:22` names the file in a doc comment.
- **Fix:** Say that the row strips comments from scripts, and that it reads `ext_resource` lines (path or uid) in scenes. `docs/BULLET_POOL.md:300` also lists the round constants: add RING there.

### 8. Minor - The docs gate misses most dead test pointers (t14, t15, t16)

- **Where:** §2.14 checks `res://` and `tests/….gd` paths only.
- **Evidence:** 15 of the 25 `ENEMY.md` files name a deleted test, mostly by bare file name: `test_engagement_deadline.gd` in 14 of them, plus `test_level1_specialist_spawns.gd`, `test_level1_ph8_attacks.gd`, `test_level1_ph9_attacks.gd`,
  `test_level1_fighter_fire_density.gd` and others. `1-context.md` §7 lists only two. With "every answer names a test", a stale bare name would pass as evidence.
- **Fix:** Also check bare `test_*.gd` names against the files under `tests/`, and tell t14-t16 that the gate's own output is the full list.

### 9. Minor - Some hand-overs are neither taken nor declined (plan §1.2 / §6, t17)

- **Where:** `DECISIONS.md:5112-5115` and `:5315` send to Phase 17: a ring round an actual structure, and (Ph17 / Ph18) defense-site encounters, squad beams and re-pairing lone Twin-Laser drones. `1-context.md` §8 lists only the ring. `DECISIONS.md:2852` sends the
  play-testing of mine values to Ph16 / Ph17.
- **Fix:** Add one line to §6 and to the DECISIONS "Not taken" list declining each: new behaviour or encounters; play-testing belongs to the owner's list.

### 10. Minor - Missing order between tasks that edit the same files (t2, t3, t9, t10)

- **Where:** `tasks.json`. t2 and t3 both edit `space_fortress.gd`, `dreadnought.gd`, `test_space_fortress.gd` and `test_dreadnought.gd`, but t3 has no dependencies, although §3 says t1, t2, then t3. t4 and t9 both edit `razor_drone.tscn`. t2 and t10 both edit
  `bonus_drone/ENEMY.md`. This is harmless if tasks run strictly in list order.
- **Fix:** t3 depends on t2, t9 on t4 (which brings t3's `space_fortress.gd` edit first), t10 on t2.

### 11. Minor - The Razor's "15 px off-centre" row barely distinguishes old from new (t11)

- **Where:** §2.11. The player bullet's half-width is 2.36 px (`test_enemy_hurtbox_geometry.gd:48-51`), so today's r 12.5 hurtbox already reaches 14.86 px. A shot at 15 px separates the two by 0.14 px.
- **Fix:** Use 18 px off-centre (the new reach is 20.36 px) and add a control at 22 px that misses.

### 12. Minor - What an EMP does to a Bomber showing its new cue is undefined (t5)

- **Where:** §2.5 defines it for routes only. `bomber_brain.gd` has no `on_emp_started()`, and the brain is not ticked in the window, so an AI Bomber hit in the last half second of APPROACH would hang with open doors and a yellow light.
- **Fix:** Add `on_emp_started()`: while not in RUN, light OFF and doors closed. Re-latch from the prediction after the window. Extend the EMP test row to the brain.

## Per task

| Task | Complexity | Dependencies | planSections sufficient? |
|---|---|---|---|
| t1 | ok (medium) | ok | yes |
| t2 | ok (small; one shared class, additive) | ok | yes |
| t3 | ok | add t2 (finding 10) | yes; exceptions list incomplete (4) |
| t4 | ok | ok | yes, after finding 3 |
| t5 | ok (upper end of medium: art, brain, route action and cues, all specified) | ok | yes, after finding 12 |
| t6 | ok | ok | yes, but contradictory: finding 1 (blocking) and 2 |
| t7 | ok | ok | yes |
| t8 | ok | ok | yes |
| t9 | ok | add t4 (finding 10) | yes, after findings 6 and 7 |
| t10 | ok | add t2 (finding 10) | yes, after finding 1 |
| t11 | ok | ok | yes |
| t12 | ok | ok | yes |
| t13 | ok (medium, high effort) | none needed: touches only new test files, and no other task renames a phase it reads | yes, after finding 5 |
| t14 | ok | ok | yes; also needs `1-context.md` §3.2-3.3 and §7, which the section names and which are on disk |
| t15 | ok | ok (t3, t4, t9 come through t14) | yes |
| t16 | ok | ok (t2, t3, t9 arrive through t15) | yes |
| t17 | ok (large for a closing task, but documents only) | ok | yes |

Throw-away measuring scripts ran from `/tmp`. `git status --short` shows only this file.
