VERDICT: APPROVED

# Round 1

Round 1 verdict: changes requested.

Two points need a change in the plan text. Both are small; the design itself is sound and follows the epic plan (§2.5, §4.4). Nothing was run: this is a reading of the code.

## Blocking

**1. Speed row (test 5) is not true of the code: inside the band the ship stands still.**
`carrier_brain.gd:326-344` (`_tick_screen`): with the player between `screen_range_min` 600 and `screen_range_max` 950 and the hull inside its leash, it calls `request_velocity(Vector2.ZERO)`. `test_enemy_dual_mode.gd:1497`
pins that (760 px away, moves less than 1 px in 1 s). So "35 inside the band in `screen`" and "70 from `underway`" both measure 0 px/s at a normal in-band distance. The halved cap only shows while the
ship opens from closer than 600 px, or while it is outside its leash with the player within 950 px.
The boundary case "distance exactly at the band edge" has the same problem: at 950 px inside the leash the velocity is 0 in every rung.
Change: state the setups. For example: velocity 35 / 70 with the player held at under 600 px; 70 beyond 950 px; the 950 px edge with the hull held outside its leash (35 at exactly 950, 70 just beyond), or by reading
`EnemyMover.max_speed` after the tick. Keep one row that the ship still holds still inside the band. Also say in `ENEMY.md` that the slow `screen` shows while backing off, not while holding, so the Problem section's "a slow ship ... a ship under way"
is not promised for a player who stays at 600-950 px.

**2. The snapshot has three columns (Open Space / crossing / route), but the plan does not say how the root knows which one it is in, and the obvious source is wrong.**
`CarrierBrain.assault` is `false` until the brain's first tick (`carrier_brain.gd:69`, set in `_start()` at `:213`), and a route carrier's brain never ticks, so there it stays `false` for good. The `screen` rung is entered by
`bind()` in `_ready()`, before any tick. Built on that flag, a crossing carrier would report `[0.5, SCREEN]` until its first tick and `[1.0, CROSS]` after it, so `movement` would "change" with no phase entered.
The exact-set crossing row and the "one lost part changes nothing" row would pass or fail depending on whether the test ticked first.
Change: name the source. Arena found in `_ready()` (`EnemyWorld.arena(get_tree()) != null`, as `Dreadnought._assault` and `carrier_hangars.gd:71` do) for Assault, and `is_ai_suspended()` for a route. Add one assertion: the
snapshot taken before the first tick equals the one after it, in both harnesses.

## Checked and correct

- **Ladder and order.** `BossPhaseDriver` (`own_phase`, `bind`, `evaluate`) gives one entry per rung in order. The connection order in `1-context.md` holds: brain (`carrier.gd` `bind_hull`), launcher
  (`boss_reinforcements.gd:144`), then the driver at `bind()`. A lost gun that exposes the core has queued its hangar's launch by then, and PANIC comes a tick later, as H6 needs.
- **Same-call checks.** `ModularHull` connects to each part's `destroyed` before any test does, so "gone in the call that enters `underway`" is observable from the second part's `destroyed`. A3 in `test_carrier.gd` (`[[false, true]]`) stays true.
- **Shield.** `_release()` detaches before freeing and is safe on a part destroyed after `collapse()`. A closed hangar is `is_armored()`, so its bubble takes nothing (`enemy_shield.gd` `absorbs_hit`). The generator path and all
  existing `test_shield_sector.gd` rows are untouched, the null / dead-generator row included.
- **Battery factor.** Mounts are tuned by the builder before `bind_weapons()`, so that is the right moment to record the base. The smallest cooldown stays × 0.7, so pool sizes face nothing new.
- **Route.** `_start_gun()` reads `cooldown_seconds` live, the bank is ticked with `can_fire` false, `emergency_deploy()` refuses a suspended brain, and the pulse cue has no cooldown. ARENA constant on a route is the honest reading.
- **Existing tests.** W3, H2 and H4 are the rows that break. The others that touch the Carrier read as unaffected: W1, W4, W7, W8, the screen / panic / crossing rows, H6, `test_encounter_reinforcement.gd` (it closes from beyond 950 px at full
  speed), `test_difficulty_weapons.gd:234` (reads the cooldown only), `test_difficulty_identity.gd` (same shield numbers at every level) and `test_squad_comms_sensing.gd:602` (`enter_phase(PANIC)` only posts RETREAT).
- **Declaring MOVEMENT on `core_exposed` (63)** matches the epic's own snapshot definition (brain mode under `movement`).

## Non-blocking

- Step 6 should name the `DECISIONS.md` lines the epic requires for departures: MOVEMENT declared on `core_exposed`, `arena` constant on a route. Also the headers that go stale: `shield_sector.gd`,
  `carrier.gd` / `carrier_brain.gd` (PANIC "multiplies the battery cooldowns"), and `test_boss_phase_rules.gd` ("must find both").
- Why the replay may shift: `RocketBatteryMount.pick_kind()` draws from the brain's shared rng (`rocket_battery_mount.gd:120`), so a silent bank moves every later draw (child seeds, ring gaps), not only the rockets. Look there first if
  `test_emergent_strike_group.gd` changes.
- H4: change the distance for that row only. `RING_RADIUS` 775 is shared by every Open Space row of `test_carrier_hangars.gd`, and its header states why it was chosen.
- H2: two bullets now have to land inside the 0.8 s OPENING (300 px at 900 px/s, about 0.3 s each). It fits, narrowly; take the bubble shot first, or lengthen the doors on that row's private config.

# Round 2

Round 2 verdict: approved. Both blocking findings are resolved and all four notes are taken up. Only the changed parts were re-checked, again by reading.

**Finding 1 (speed row): resolved.** The new setups match the code:
- 400 px off: below `screen_range_min` 600, so `_tick_screen()` asks `arrive()` for the 775 px point (`carrier_brain.gd:338-342`). It is 375 px away, far outside the slowing radius (about 61 px at 70 px/s), so the speed settles on the cap: 35, then 70, and 56 = 70 x 0.8 with one engine lost. 400 px is also outside the 340 px pulse trigger.
- 775 px: zero velocity in both rungs, so the hold inside the band has its own check.
- Edge: `d > screen_range_max` is false at exactly 950 and `outside_leash` keeps the ship moving, so 35 at 950 and 70 at 951 is observable and the row can fail on a wrong comparison.
- "Where the slow phase shows" states the limit plainly and sends it to `ENEMY.md`.

**Finding 2 (snapshot context): resolved.** The arena read in the root's `_ready()` is known before `bind()` enters `screen`. A `RouteFollower` suspends the ship as soon as the ship's `ready` fires (`route_follower.gd:91-95`, `_setup()` `:156-163`), so
`is_ai_suspended()` is already true before a route ship's first tick. The "equal before and after the first tick in every context" row fails on the late-flag version.

**Notes: taken up.** `DECISIONS.md` lines and stale headers are in step 6; the shared-generator cause is in Risks; H4 moves only its own hulls; H2 lengthens the doors on its private config.

Non-blocking, for the implementer:
- Row 5's PANIC reading of 70 needs both engines alive: make the third loss a gun, not an engine (that gives 56).
- Place the 950 / 951 px case on one axis with the player at the origin, so float rounding cannot move 950 past the edge.
- The header of `test_boss_phase_rules.gd` ("must find both") also goes stale; update it with the new row.
