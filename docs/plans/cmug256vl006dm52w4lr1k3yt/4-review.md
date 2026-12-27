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

# Review, round 2

VERDICT: APPROVED

The blocking finding of round 1 is resolved in the plan and in the tasks, and I found no new blocking problem. I re-measured the roster and prototyped the parts most likely to be unbuildable: the t13 specs, every kill path and the
Bomber's cue. They work as written, with the small points below. None of them would make a competent builder ship a wrong gate or get stuck, so they can be fixed inside the tasks.

## Status of the 12 round 1 findings

| # | Status | Checked in the text, not in the plan's section 7 |
|---|---|---|
| 1 | Resolved | §2.6 item 3 (no tolerance, scene scale, 22-36 with its reason), item 4 (three sizes), §2.10; acceptance criteria of t6 and t10. My measurement: exactly Razor 36, Corvette 69 and Bonus Drone 18 lie outside their class |
| 2 | Resolved | §2.4 and §2.6 item 1. "First root-level sprite in tree order" picks the hull in all 28 scenes |
| 3 | Resolved | §2.4 and t4. After t3 exactly Power Source, Bonus Drone and Support Ship have no host light |
| 4 | Resolved | *For every task*, §2.3, §2.15, t3. One more case: finding 4 below |
| 5 | Resolved | §2.13 and t13. Prototyped: the Ram dies once after its plates and one frame; a Hacker 520 px away telegraphs at 1.98 s |
| 6 | Resolved | §2.9 and t9. Named test, constant, `pulse_speed` 250 and `core_ring_speed` 210 all exist, and both rows pass |
| 7 | Resolved | §2.9 and t9. `docs/BULLET_POOL.md:299` does say "one of the five rounds" |
| 8 | Resolved | §2.14-2.17, t14-t16. My sweep gives the same ten dead names, 15 files, `test_engagement_deadline.gd` in 14, and the same split 9 / 3 / 3 |
| 9 | Resolved | §1.2, §6, `DECISIONS.md` (*Declined hand-overs*), t17 |
| 10 | Resolved | t3 <- t2, t9 <- t4, t10 <- t2. The graph has no cycle, and t17 reaches all 16 tasks |
| 11 | Resolved | §2.11 and t11 |
| 12 | Resolved | §2.5 and t5. `BaseEnemy.apply_emp()` (`base_enemy.gd:286-299`) calls the hook once, and the brain's run clock is paused in the window, so "the paused run resumes" is true |

## Verified this round

- **Readability numbers.** An independent script gives the plan's share for every hull on the hub, 100 % on the clouds, and the plan's mine and warhead shares. The torpedo, proximity and drifting mines pass.
- **Light classes.** Every drawn length falls in the class the plan gives. `StateLight` nodes sit under the root or `Dish`, and all others under `Modules`.
- **Shared spec and kills (t13).** All 28 scenes, both worlds, 60 hand ticks from (640, 200): in group `enemies`, not freed. The default kill, the Ram's plates and `Modules/Core.destroy()` each give exactly one `died`.
- **`engages` (t13).** All 14 rows reached their phase in both worlds with **one** geometry over three seeds, latest at 5.3 s, always before the Assault budget ends (Sniper 3.6, Corvette 4.7, Mine Layer 3.7, Razor 5.3).
- **Route actions row (t13).** Of the `WaveBuilder` scenes with an `EnemyMover`, only the Fortress and the Dreadnought resolve to the base actions script.
- **Shield Generator (t3).** It overrides `answers_emp()` to true (`shield_generator.gd:51`) and has no mover, so the EMP row is buildable.
- **RING round (t9).** `core_ring_pool_size()` reads the round with fallbacks 18 s / 2400 px (`space_fortress.gd:259-264`). An inherited scene that authors only `Visual` therefore still gives 72.
- **Existing tests.** Of the rows that pin a light state, only the five the plan names change. The tests that read sprite pixels check alpha, or pixels the rim does not touch, except the Twin-Laser Drone's lens, which `--keep` covers.
- **Bomber cues (t5).** Lint L4-L6 and `test_route_templates.gd:282-293` accept a non-firing cue at a negative stop offset. Both level 1 Bombers and the one dropping template have the stops and cues the plan states.
- **planSections.** Every listed heading exists. `DECISIONS.md` Phase 17 agrees with the plan.

## New findings (all minor)

### 1. The Bomber's cue can stay yellow for seconds without a drop (t5)

- **Where:** §2.5 *Brain* ("latched ... until the phase changes or a new `_choose()`"); `bomber_brain.gd` `_tick_approach()`, `_replan()`; `approach_cap`.
- **Evidence:** I ran the rule on the real brain with a player crossing at 200 px/s. In one Open Space case the doors would open at 6.68 s and stay open until the next choice at 12.02 s with no run. In Assault four of 15 cases open after a
  re-choice at 6.0 s and go straight to DISENGAGE. The prediction falls below 0.5 s, but the Bomber misses its line. This weakens "yellow = about to drop".
- **Also:** a re-choice stays inside the same APPROACH phase, so "never CHARGING twice in one approach" can fail for such a geometry. Many 200 px/s crossings never reach RUN at all, so the "0.25 s before the first drop" row needs a chosen spawn.
- **Fix:** Release the latch when RUN has not begun about 1.0 s after the doors opened, and allow a re-open only after a fresh prediction. Or accept it and record it as a known gap. Count "one approach" from one `_choose()` to the next. For the
  crossing row use, for example, the Bomber at (640, -250) and the player at (300, 560) in Assault, which runs at 4.58 s. Pick an Open Space geometry the same way.

### 2. The Space Fortress cannot use the shared geometry in the `aims` spec (t13)

- **Where:** §2.13, `params` paragraph, which names only the Hacker and Disruptor as unsuited; `test_fortress_weapons.gd` `BATTERIES` / `DIAGONALS`.
- **Evidence:** With the player straight below, at (640, 560) or (640, 620), no mount leaves its first phase in 20 s in either world, because the four corner arcs leave the axes free. At (900, 560) and (300, 600) one telegraphs within 0.1 s in both.
- **Fix:** Put the player on a diagonal for the Fortress, for example (900, 560). The Turret, Emplacement and Dreadnought work with the shared 360 px. Silence nothing in a shared `.tres`.

### 3. "Scene equals config" rows can no longer fail after `own_phase()` (t2)

- **Where:** §2.2 *Tests* ("The existing 'scene equals config' rows stay green"); `test_space_fortress.gd:452-455`, `test_dreadnought.gd:394`.
- **Evidence:** These rows read `driver.phase(i)` on a live boss. After the change that is the private copy the host has just written from the config, so config is compared with config. The scene's defaults could drift unseen.
- **Fix:** Read the ratio and count from an instance that never enters the tree. Update the headers of `space_fortress_config.gd:7` and `dreadnought_config.gd:7`, which say the two "must stay equal".

### 4. The Dreadnought freezes its ram line while its engine lights are still yellow (t3, t16)

- **Where:** state-language rule ("from the tick the attack direction can no longer change"); §2.3 "two exceptions"; `dreadnought_brain.gd` `_tick_wind_up()` / `_freeze_line()`, with COMMIT set only in `_begin_charge()` (line 1008).
- **Evidence:** The line freezes at `ram_track_fraction` of the wind-up, as the Ram's does, but white comes only with the charge. White still implies frozen, so nothing shown is false, but the header's "from that tick" is not true for this boss.
- **Fix:** Either set COMMIT on the engine lights in `_freeze_line()` (one line, light only, like the Ram), or list it with the beams: the drawn `RamLane` is its lock cue. Say which in the `dreadnought` checklist.

### 5. The Razor's shorter round range is a second exception to "no range changes" (t9)

- **Where:** *For every task*, Scope ("The one named exception is the Razor Drone's larger hurtbox"), against §2.9 (caps 18 s / 2400 px become 8 s / 1400 px).
- **Evidence:** `pulse_round.tscn` authors 8 s / 1400 px and `enemy_bullet.tscn` 18 s / 2400 px. 1400 px is still beyond the view, so play is not affected.
- **Fix:** Name it as the second exception, and note the 1400 px in `razor_drone/ENEMY.md`. No design change.

## Per task

| Task | Complexity | Dependencies | planSections sufficient? |
|---|---|---|---|
| t1 | ok | ok | yes |
| t2 | ok | ok | yes (finding 3) |
| t3 | ok | ok | yes (finding 4) |
| t4 | ok | ok | yes |
| t5 | ok, upper end of medium | ok | yes (finding 1) |
| t6 | ok | ok | yes; the start list is now consistent |
| t7, t8 | ok | ok | yes |
| t9 | ok | ok | yes (finding 5) |
| t10 | ok | ok | yes |
| t11 | ok | ok | yes |
| t12 | ok; "within 44 px of the centre" at 74-84 px wide forces the shoulder near mid-hull, so expect hand trimming | ok | yes |
| t13 | ok (medium, high effort) | none needed | yes (finding 2) |
| t14, t15, t16 | ok | ok | yes |
| t17 | ok, documents only | ok, reaches every task | yes |

Throw-away scripts ran from `/tmp/r2`. No other file in the repository was changed.
