# Enemy rework, phase 19: hazards, line of sight and wrecks for the heavy ships and bosses — completion report

Epic `cmug2tp2h00abm52wh93kw10d`, 2026-12-26, 19 tasks. **Nothing in it was play-tested.** Every number under *Numbers* is a first
guess. "The four" = Heavy Gunship, Carrier, Space Fortress, Dreadnought; "the three armoured" = the last three.

## What was built

| Task | What shipped | Main files | Commit |
|---|---|---|---|
| t1 | GUT 216.8 → about 204 s, by clock speed alone; no assertion or bound changed | eight test files, `tests/README.md` | `3c2fc672` |
| t2 | Each gun checks its own line from its muzzle, for the four and the Defense Turret; route cues still fire | `defense_turret/mounts/turret_mount.gd` (`line_clear()`), the five brains | `92d163dc` |
| t3 | A Support Ship stops feeding its shield when it cannot see its ward | `support_ship_brain.gd`, config | `3708dad3` |
| t4 | Turret and capital rocket batteries fire Dumb at a jammed player; the torpedo and pursuit bomb fly straight in a lit jammer | `rocket_battery_mount.gd`, `enemy_ordnance.gd` | `bc9e12f3` |
| t5 | Guided rockets go round cover; launchers that mix in guided rockets pick one when the line is blocked | `global/enemy_ai/cover_detour.gd`, `enemy_rocket.gd`, `line_of_sight.gd` | `a3e59c08` |
| t6 | Mines, wells, blasts and EMP measure to the hull; the nearest open part pays | `global/hazards/hull_reach.gd`, `hazards.gd`, `emp_pulse.gd`, the four roots | `e1811d23` |
| t9 | Nine broken-hull textures, cut from the ships' own art | `assault/assets/sprites/wrecks/capital/` | `d9f40b62` |
| t7 | A well drags the Carrier and Fortress; both steer round danger; the Carrier drives out of a well | `carrier_brain.gd`, `fortress_brain.gd`, `enemy_mover.gd`, `hazard_drift.gd`, configs | `1feaf0ab` |
| t10 | A wreck piece is a ghost until no ship is on it; nine piece scenes; a ship's pieces count once in the cap | `wreck.gd`, `wreck_scenes.gd`, `wreck/capital/*.tscn` | `e5e10946` |
| t8 | The Dreadnought bends the heading it wants round wrecks and wells | `enemy_mover.gd` (`steer_clear()`, `avoid_by_heading`), `dreadnought_brain.gd` | `a4617c78` |
| t11 | The four leave their hulls on death | `ship_config.gd` (`capital_wreck`), `base_enemy.gd`, the four configs, the two bosses | `8899c27d` |
| t12 | A capital hull crushes wrecks; a ram or boost also breaks placed structures | `global/components/hull_crusher.gd`, the four scenes, `Wreck.crush()` | `bb767404` |
| t13 | The Fortress keeps danger zones between itself and the player; the Dreadnought orbits to push the player towards one | `Hazards.dangers_around()`, the two brains | `c25df0f9` |
| t14 | A nearly dead Gunship boosts behind a wreck and holds there for its missile window | `heavy_gunship_brain.gd`, config | `64a7b369` |
| t15 | The Carrier's swarm drones screen it from the player before attacking | `swarm_drone_brain.gd` (`Phase.GUARD`), `carrier_hangars.gd`, `carrier.gd` | `1b39f264` |
| t16 | A gravity well and a derelict on the hub Gunship's ground | `open_space/scenes/levels/sector_hub.tscn` (`HeavyGround`) | `73281344` |
| t17 | Another ship's beam or ring damages the part of an armoured ship it crosses | `energy_hit_scan.gd`, `enemy_beam.gd`, `energy_ring.gd`, `global/hazards/shape_gap.gd` | `203dc339` |
| t18 | Plain ships smoke at 35 % health | `base_enemy.gd`, `low_health_smoke.gd` | `fd574806` |
| t19 | Documents, this dossier, the as-built section of the decision log | `docs/` | this run |

No signal or `EventBus` change. New duck types: `hull_gap(at)`, `hazard_hurt_box(at, radius)`, `beam_hurt_boxes()`, `is_ramming()`,
`guard_wanted()` / `guard_index(child)`, `guard(host, seconds)`.

## How it was verified

- **New test files:** `test_gun_line_of_sight.gd`, `test_heavy_hazards.gd` (blasts, EMP, mass, crushing, danger zones),
  `tests/unit/test_cover_detour.gd`, `test_capital_wreck_sprites.gd`.
- **Rows added to:** `test_support_ship.gd`, `test_defense_turret.gd`, `test_carrier.gd`, `test_enemy_ordnance.gd`,
  `test_enemy_rockets.gd` (curving, with a plain-rocket control), `test_missile_corvette.gd`, `test_dreadnought_weapons.gd`,
  `test_dreadnought_movement.gd`, `test_wreck.gd`, `test_wreck_spawning.gd`, `test_heavy_gunship_phases.gd`,
  `test_carrier_hangars.gd`, `test_sector_hub_patrol.gd`, `test_enemy_beams.gd`, `test_energy_ring.gd`, `test_base_enemy.gd`,
  `tests/unit/test_hazards.gd`, `test_enemy_mover.gd`.
- **Requirements (plan §1.3):** every row is covered by a test; `test_heavy_hazards.gd` and the other behaviour rows use both
  harnesses, with an Assault row where a rule is off there. The §28 sniper rule was done in Phase 4. §6.10's hulls were done in Phase 8.
- **At the close:** `scripts/gate-time.sh` — 4637 of 4637 tests in 257 scripts, 327266 asserts; GUT `Time` **219.23 s** (ceiling 225),
  wall 231.8 s, total 239.2 s, output 491640 bytes of the harness's 1 MiB.

The gate cannot show how any of this looks or feels. The wreck pieces were looked at as images; no piece, screen, curve, ghost or smoke
was seen in a running game.

## Decisions and course changes

- **Plan review, round 1: changes requested**, 13 findings, 7 blocking, several measured on prototypes: the avoidance values let hulls
  clip wrecks; `avoid_by_heading` would have erased the side memory; curving rockets hit small wrecks; a blocked fan would have turned
  into five homing rockets; the Dreadnought would have herded by its own exhaust; the drone screen left a hole on the line; a Carrier
  could be trapped by a well with both engines alive. All accepted.
- **Round 2: approved** with six small points. Built: the drones' `hold_combat` before the idle update and `guard_wanted()` needing
  SCREEN; the corrected list of tests to edit; no screen at close range written down. **Not built:** the Dreadnought's U-turn beside a
  well (point 2) kept the planned 20°, and is now under *Known gaps*.
- **As built beyond the plan** (also in `DECISIONS.md`):
  - `HazardDrift` needed an opt-in (`EnemyMover.hazard_fine_drift`), or its 0.5 px/s snap cancelled a well's pull on a heavy hull.
  - A capital ship rolls for its wreck at most once, because `Health` re-emits on a second hit in one frame.
  - In Assault the Carrier's and Dreadnought's rear pieces can fall onto a fighter that stays at the hull's centre.
  - The Gunship looks for no cover with the player already inside `min_range`.
  - For beams and rings, an armour flash is not a hit: it spends neither the re-hit window nor the ring's one hit.
  - `HullReach`'s maths moved to `ShapeGap`, because naming `HullReach` from a weapon script made a script cycle the import refuses.
  - The hub's dark background was stretched left, so the new well does not sit on grey.
- **One unexplained failure.** During t14 one full gate run failed 1 test of 4607; its name was not captured. Six further full runs of
  that change passed, as did every later task's gate and this one.

## Numbers

All unplayed. "Rule" names what bounds a value; otherwise it is judgement. None is difficulty-tagged.

| What | Value | Rule |
|---|---|---|
| Sight cache (`TurretMount.LINE_REFRESH_TICKS`) | 12 ticks | a shot that could start or go on always casts |
| Shield sight grace | 0.5 s | |
| `CoverDetour` | look every 3 ticks; rays ± (body + 4) px; let go at blocker + body + 12; aim blocker + 24 + body; hug range 90 px | 8 of 9 rockets past r 25 / 40 / 80 |
| Gunship mass | resistance 0.6, avoidance 1.0, margin 90 (unchanged) | 105 px/s of drift 90 px from the hub well |
| Carrier mass | resistance 0.8, avoidance 1.0, margin 140 | 53 px/s; hull centre ≥ 100 px from a wreck's edge |
| Fortress mass | resistance 0.95, avoidance 1.0, margin 190 | 13 px/s; ≥ 185 px |
| Dreadnought mass | resistance 0.85, avoidance 1.0, margin 60, lookahead 4.0 s | 39 px/s; ≥ 105 px |
| No avoidance near a fixed destination | 250 px | or the ship circles a wreck for ever |
| Wreck chance | Gunship 0.5, Carrier 0.75, both bosses 1.0; never explosive | owner question 2's default |
| Wreck pieces | 1 × r 50 / 2 × r 65 / 3 × r 60 / 3 × r 65; 500 HP, contact 10, 45 s, 8 px/s outward | every gap ≥ 64 px (the player) |
| Ghost | solid once no ship is within 8 px; alpha 0.55 | |
| Alive cap | 8 Open Space, 4 Assault; one ship's pieces count once | |
| Danger zones, Fortress | 176 px clearance, +250 px score for a danger in between | hull radius |
| Herding, Dreadnought | danger within 900 px of the player, stop correcting within 20°; side switch ≤ 1 per 6 s | |
| Cover boost | search 650, wreck r ≥ 36, 160 px behind it, reach 450, turn ≤ 75°, path ≥ 100 px clear | the hull's half-diagonal and a rocket's turn |
| Drone screen | 6 s, 230 px out, 28 px apart, broken at 200 px to the player | a bullet cannot pass between neighbours |
| Smoke | at ≤ 35 % health, max health ≥ 40 | |

## Known gaps

**Not seen or played.** Everything above. Play-check list in `DECISIONS.md` → *Phase 19 - as built*.

- **Dreadnought beside a well:** it cannot stop at the far point, so it U-turns about every 10 s and its broadsides stay quiet. The plan
  reviewer's prototype measured about half the broadside rounds at a moving player (61 against 126 side to side, 54 against 113
  wandering). Not re-measured on the built ship. On the same prototype, stopping at 90° instead won back much of the fire (121 and 77)
  but left the ship on the far side only 41–48 % of the time against 76–92 %.
- **Dreadnought with one engine** clears a wreck only when it lies on its path (prototype: 18–35 px with the wreck 60 px aside).
- **Fortress beside a well:** one on a station point rules out 5 of its 8 points.
- **Drone screen:** almost none with the player closer than about 510 px; a squad mate waits to flank until the lead's guard ends.
- **Gunship cover boost:** checks only the chosen wreck, not other hazards on the way; drifts up to 10 px while holding.
- **Torpedoes, pursuit bombs and gravity bombs pass through wrecks**, as before.
- **A derelict can be lost:** a Gunship boosting into the hub's one breaks it until the hub reloads.
- **A Carrier with no engines** stays in a well. Whether that farms it too easily was not checked. Before its overload a well may carry it
  past its leash circle.
- **Route ships** (level 1's Gunships and Carrier) show only the damage, EMP, wreck and rocket changes.
- **The smoke probably falls instead of rising:** `LowHealthSmoke` keeps Godot's default gravity. It already did for the player, allies
  and part sparks; turning it off changes all of them.
- `test_fighter.gd` run alone reports leaked objects at exit, with or without this phase. The full suite is clean.
- Test time is 219.2 s against 225: Phase 20 has under 6 s before it must buy room.

## What Phase 20 inherits

- Difficulty of every number in the table above (nothing is tagged), and the checklist audit of the changed rows.
- Jammer-linked turret groups can rely on `TurretMount.line_clear()` being asked by the brain, never by `tick()`.
- The open balance questions: the Dreadnought's U-turn, farming a boss with a well, the drone screen's strength.
- Earlier hand-overs still open: burst-cannon warnings, the guard against dying twice (only the capital wreck roll is guarded).

## Links

- Plan directory: `docs/plans/cmug2tp2h00abm52wh93kw10d/`
- Decisions: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` → *Phase 19*
- Ship docs: [`heavy_gunship`](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md), [`carrier`](../../../assault/scenes/enemies/carrier/ENEMY.md),
  [`space_fortress`](../../../assault/scenes/enemies/space_fortress/ENEMY.md), [`dreadnought`](../../../assault/scenes/enemies/dreadnought/ENEMY.md),
  [`wreck/HAZARD.md`](../../../assault/scenes/hazards/wreck/HAZARD.md)
