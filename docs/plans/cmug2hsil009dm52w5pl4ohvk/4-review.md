VERDICT: APPROVED

# Review: Carrier and Heavy Gunship on the shared boss machinery (Phase 18)

VERDICT: CHANGES_REQUESTED (round 1)

## Summary

The plan is good and close to ready. It covers the scope, reuses what exists, and its description of the code and nearly all its numbers are right.

Two tasks cannot be finished as written:

- **t11 (self-hits).** The fix described does not stop the damage. I built it in a copy of the project: the Gunship still lost 16 HP to its own rocket. The planned
  replacement test would pass anyway, because it cannot see damage at all.
- **t12 (Gunship phases).** Its acceptance asks for two changes per phase on a level route, but on a route only one exists until t13 adds the wall.

Both are small text changes. The other findings are minor, but each one will cost an unattended agent time, so fix them in the same pass.

How I checked: I read the code, and ran experiments with the real test suite in a copy under `/tmp`. Nothing in the repo changed except this file.

## Findings

### 1. [blocking] t11: "ignore the launcher in `_on_hit_box_area_entered()`" leaves the damage in place, and the new test cannot fail

**Evidence**

- A rocket's damage to an enemy is not dealt by the rocket. The target's own `HurtBox._on_area_entered()` (`global/components/hurtbox_component.gd:38`) emits
  `received_damage` for any `HitBox` that enters it. The rocket's handler (`enemy_rocket.gd:416`) only decides whether it detonates. The rocket's `HitBox` is on layer 32;
  the Gunship hull (mask 1121) and all its parts (1120) see layer 32.
- I added the plan's exact rule to `enemy_rocket.gd` and flew an armed `dumb_rocket` through its own launcher on real physics:
  - Heavy Gunship: no detonation, but hull **700 -> 684**.
  - Carrier: `gun_port` **160 -> 144** and `gun_starboard` **160 -> 144**, from one rocket. Today it stops at the first part; with the rule it carries on and hits both.
- Section 2.11 changes the two 60 s chase rows of `test_heavy_gunship.gd` from "never overlapped" to "no damage and no detonation". Those rows are hand-ticked with the
  rockets' physics off (`_emergency_chase()`, lines 1745-1775), so no `area_entered` ever fires in them. In one of my runs (finding 3) the chase had **2 real overlaps**: the
  overlap assertion failed, while `hull_lost == 0` and every "part took nothing" assertion passed. The overlap count is the only thing in those rows that can fail, and the
  plan removes it.
- The "24 seeds, zero self-hits" proof has the same problem if it is measured by damage in that harness.

**Why it matters.** The owner is told the ship can no longer kill itself. An agent could ship the bug with every test green.

**Fix**

- Put the exemption where the damage is dealt. For example: `HitBox` gains an `exempt_host: Node2D` (null by default, so nothing else changes). The rocket sets it in `launch()` when
  the launcher answers `rockets_pass_through()` and clears it in `reset()` (rockets are pooled). `HurtBox._on_area_entered()` returns first, before the absorber and the type filter,
  when its parent is that host or a node under it. Keep the rule in the rocket's own handler as well, so it does not detonate.
- The proof must be **real-physics** rows in `test_enemy_rockets.gd`: through the Gunship's hull and one part, and through a Carrier part, asserting HP, no detonation and no hit flash. Add a
  launcher without the method (still hurt), another enemy (still hurt), and a rocket reused from the pool by a launcher that does not opt in.
- In the two chase rows, drop the overlap assertion only because the real-physics rows replace it, and say so. State how the 24-seed run counts a self-hit.
- Add `hurtbox_component.gd`, `hitbox_component.gd` and their unit tests to the task's files. This now touches a component every entity uses: make it **medium**.

### 2. [blocking] t12: its route row cannot pass before t13

**Evidence.** Row 4.10 asks for a snapshot "on a route (at least two)" per rung, and t12's acceptance is "Rows of 4.10 pass". By section 2.12, on a route `movement` and the heat entry are constant,
and `vulnerable`, `arena` and `reinforcements` are always constant. The two remaining entries, `weapon` and `walls per burst`, only change once the wall exists, which is t13. Route
actions run no heat, vent or boost (`heavy_gunship_route_actions.gd`, header), and `rear_missiles` already fires in every phase. So after t12, both `overheat` and `emergency` change **VISUALS only** on a route.

**Why it matters.** The agent either cannot finish, or makes the snapshot report a weapon change that does not exist, which section 2.5 forbids ("a phase that declares changes it does not make must not ship").

**Fix.** In 4.10, make t12's route row "the overlays change and vents never open". Move "at least two aspects on a route" for both rungs to 4.11 and t13. Say in 2.12 that `weapon` and `walls per burst` are added
to the snapshot by t13. The same applies to t12's acceptance text.

### 3. [minor] t7, t13: a new mount shifts the ship's seeded random stream and breaks existing tests

**Evidence.** `TurretMount.setup()` draws twice from the brain's rng (`turret_mount.gd:104-105`).

- I added only `HullMounts/Stern`: `test_idle_escort.gd` fails, "no dock leg went near the wrecked port hangar" (18 of 18 pass without it). Every hangar child's seed moved.
- I added only `Slot1` to both batteries: the 60 s Gunship chase goes from 0 to 2 own-rocket overlaps.
- `test_emergent_strike_group.gd` stayed green, 19 of 19, with the Stern mount, the shields, the slower first phase and the held bank all in place.

Section 2.2's "same draws" holds only until t7.

**Fix.** State in 2.7 and 2.13 that a mount added in this phase is built with its **own** `RandomNumberGenerator`, seeded from the brain's `rng_seed`, so the ship's stream is untouched.
`TurretMountBuilder.build()` takes an rng, so Stern is easy. `ModularHull.build_mounts()` passes one rng for all slots, so 2.13 must say how `Slot1` gets its own.

### 4. [minor] t13: contradicts one gate and does not name the tests it breaks

**Evidence**

- Section 2.13 says the new mount has "No `Head` sprite". `test_ph8_sprites.gd:194` asserts one head texture per `TurretMount.Variant`, so appending the variant fails the gate.
- With only `Slot1` added, these rows of `test_heavy_gunship.gd` fail: `test_the_hull_is_six_parts_four_mounts_and_a_700_hp_phase_bar` (one mount per gun part, four in total) and
  `test_a_gun_parts_light_is_yellow_exactly_while_its_mount_charges`.
- Rows that force OVERHEAT and read `mounts_of(...)[0]` (from line 1334) will look at a gun that no longer fires once the switch is in.

**Fix.** List these as rewritten on purpose. State the head rule: a named exemption in `test_ph8_sprites.gd` with the reason, not a new sprite. Also say what happens to a `Slot0` burst already firing when `overheat` starts (the
VENT rule fits: it finishes, none starts).

### 5. [minor] t5: the list of changed tests is incomplete

**Evidence.** I built a rough version (bubbles, held bank, half speed) and ran 12 Carrier suites. Besides `test_carrier.gd` (the bank row), two rows of **`test_carrier_hangars.gd`** fail:

- `test_a_hangar_takes_a_bullet_only_while_its_doors_are_open`: the bubble now takes the bullets.
- `test_a_destroyed_hangar_never_launches_again_in_open_space`: it uses the missile bank as proof the ship is fighting.

Section 4.4 names only `test_carrier.gd`. Also, `test_carrier.gd:485` pins the brain's `Phase` names, so t10 must extend it.

**Fix.** Name the three places in 4.4 and 4.8.

### 6. [minor] Section 2.5 is corrupted

Lines 225-232 hold the same paragraph ("`Carrier._build_hangars()` passes the driver ...") **three times**. Keep one.

### 7. [minor] t7 and t10 do not get the ladder's section

t7 arms weapons "from `core_exposed`", appends to the snapshot and reads `weapon_armed()`. t10 adds the fourth rung and rows to `test_carrier_phases.gd`. How the ladder, `on_boss_phase()` and the snapshot
entries work is in **2.5**, and neither task lists it. Neither has t5 as a direct prerequisite, so they do not get its report either.

**Fix.** Add `2.5` to both, and `4.4` to t10.

### 8. [minor] t10: nothing says what happens to a lit side beam when a ram lines up

Line-up turns at 1.05 rad/s. A beam still lit then would sweep its tip at 1.05 × 964 = about 1010 px/s, against the 360 px/s limit of 2.6. If the 0.25 cap wins instead, the line-up is stuck behind the beam and may hit
its 5 s limit. Section 2.10 only forbids *starting* a beam.

**Fix.** Add a start condition: no line-up while a side beam warns or is lit. Add a row for it.

### 9. [minor] t2, t5: a gun lost as the third part gives two launches from one hangar

`loss_count` queues a launch, and `core_exposed` then queues another through `emergency_deploy()`. In Open Space that hangar launches 2, then 1 more under its cap of 3. Row 4.2 says "each live hangar's
drones come out ... once". In Assault the limit of one launch already prevents it.

**Fix.** Pick one. Simplest: `emergency_deploy()` skips a hangar that already has a launch queued.

### 10. [minor] t6: in the Assault crossing the beam almost never fires

At 90 px/s with a 3.7 s beam and a 240 px floor, the gun must start at view y 147 or higher, so the hull centre must be between y 0 and 107. That is a **1.2 s** window, and 1.0 s of it goes to
`side_beam_first_delay`. Two parts must be dead before the centre is 17 px into the view. No shipped Carrier uses the crossing, so players lose nothing, but the "both harnesses" rows need it spelled out.

**Fix.** Say so in 2.6, and tell 4.5 to wreck the two parts at spawn, above the view.

### 11. [minor] t15: one beam per side also means moving a battery cue

I compiled the shipped layout at all four difficulties and checked what crosses each beam during the hold:

| Side | Crossed by other ships (s into the hold) | Clean start times for a cue |
|---|---|---|
| port | 2.96-3.33, 6.16-8.28 | from 7.0; 8.7 as the plan says is right, once its battery is done |
| starboard | 0-2.19, 2.51-3.03, 5.86-9.80 | 1.73-2.16, or from 8.5 |

Two beams do not fit after 8.5 s, since they may never overlap. The early starboard slot runs into the starboard battery cue at 4.7 s, which 2.6 would then refuse. (Straight compiled routes only: a drone's dash is aimed at
the player and is not in them.)

**Fix.** Let t15 move the starboard battery cue, not only "add" cues.

## Per task

| Task | Buildable from its sections? | Complexity | Dependencies |
|---|---|---|---|
| t1 | Yes | right (large) | right |
| t2 | Yes; see 9 | right (large) | right |
| t3 | Yes | right (small) | right |
| t4 | Yes | right (medium) | right |
| t5 | Yes; see 5, 6 | right (large) | right |
| t6 | Yes; see 10 | right (large) | right |
| t7 | Needs 2.5; see 3, 7 | right (medium) | right |
| t8 | Yes | right (large) | right |
| t9 | Yes | right (small) | right |
| t10 | Needs 2.5 and 4.4; see 7, 8 | right (large) | right |
| t11 | **No**: the mechanism does not work (1) | small -> **medium** | right |
| t12 | **No**: one acceptance row needs t13 (2) | right (medium) | right |
| t13 | Yes; see 3, 4 | right (medium) | right |
| t14 | Yes | right (small) | right |
| t15 | Yes; see 11 | right (medium) | right |
| t16 | Yes | right (medium) | right, the rest follows through t10, t14, t15 |

Every section number listed in `tasks.json` exists.

## Checked and correct

- **Launcher.** The gap table is accurate. Both launchers step their doors on the same ticks and draw one `randi_range` per child.
- **Scoring and freeing.** `ScoreTracker` skips payment only if the boss is gone or answers `is_dying()`. The escort container is freed on `tree_exiting`. Setting `_dying` before the scuttle is right.
- **Adoption.** `_on_escort()` sets no `idle_host` today, and only `dock_point()` hosts qualify.
- **Shield.** `EnemyShield` asks the *part's* `is_armored()`, not the hull's, so a bubble on a Carrier part does absorb. A closed hangar is armoured, as stated.
- **Driver.** Roles, a part's health and "at or below" are supported; 420 and 210 of 700 enter exactly on the edge. It fires inside the damage callback.
- **Beam numbers.** Gun part at (64, 40), slot at x 88, tip at 964 px; 0.25 rad/s gives 311 px/s and 0.35 gives 407; 3.85 s in all, 3.7 s busy. The slower player's 360 px/s and the 20.1 px radius are the project's own.
- **Ram numbers.** Frozen line 0.72 s against 0.55 s needed; on Very Hard the 1.0 s floor leaves 0.60 s. 90 degrees in 1.5 s, or 3 s with one engine.
- **Wall numbers.** 112 px wide, 0.48 s to leave, 1.4 s of flight at 420 px.
- **Battery cooldown** 2.2 -> 1.87 -> 1.54 s. **Density bounds** 13.3 and 30.
- **Level 1.** Hold centre (750, 120), total 20.08 s, second launch over at 15.06 s, swarm crossing about 2.6 s into the hold.
- **Art.** The overlay sizes match the shipped hulls (192 × 288 and 112 × 144).
- **Suites that stayed green** with my rough t5 and Stern changes: encounter reinforcement, dual mode, lifecycle brains, strike group, hub patrol, Carrier route actions, level 1 patterns, mode compatibility, encounter children.
- **Earlier decisions.** All five reversals are recorded in DECISIONS, and every hand-over to Phase 18 is taken or declined with a reason.
- **Research.** I opened the *Battle Garegga* and *KM-2 Redwing* pages: both support what is claimed.

## Not verified

- That the ram and exhaust extraction can be bit-identical. It looks plausible, no test reads the brain's private ram or wake fields, and t8 gets its own plan.
- That naming `BossReinforcements` from `carrier_hangars.gd` does not leak at exit. The plan has a fallback.
- The 24-seed self-hit figures of Phase 16, the gate time, and the Carrier's bullet density.
- The other four web sources, and how any of this plays.

# Round 2

VERDICT: CHANGES_REQUESTED

## Summary

All 11 earlier findings are resolved, and the new self-hit fix works: I built it again and flew rockets through both ships.

One new problem blocks. **In level 1 the new broadside wall makes a hot Heavy Gunship go quiet instead of dangerous.** There the ship hangs nose-down near the top and cannot turn. The wall only
fires 30 degrees either side of straight sideways, and the player is nearly always below that. The planned tests put the player at the ship's side, so they would pass.

It is one number and one test row (t13, checked again in t15). The two other findings are minor and fit in the same edit. Nothing else needs to move.

## The 11 earlier findings

| # | Resolved? | Evidence |
|---|---|---|
| 1 self-hits | Yes | Built 2.11 in a scratch copy, real physics. Own rocket through the Gunship: hull 700 of 700, all parts full, no detonation. Through the Carrier's two guns: 160 / 160 each. Same rocket with no launcher: hull 684, battery 144, detonated. Nothing else listens: the parts' own `area_entered` only pings for a refused damage type, and no part here refuses one; the rocket returns before the armour query, so nothing is cached; the blast is on layer 256, which no enemy hurt box reads |
| 2 t12's route row | Yes | 2.12, 4.10, 4.11 and both tasks agree |
| 3 random stream | Yes | `setup()` draws only from `mount.rng`; `build()` can read `slot.rng` before that. The root runs after its brain's `_ready()`, so the seed is known |
| 4 head sprite, tests, running burst | Yes | `test_ph8_sprites.gd:194` is the only row that counts heads. But see new finding 1 on two of the listed rows |
| 5 Carrier tests named | Yes | 4.4, 4.8 |
| 6 paragraph three times | Yes | One copy |
| 7 ladder section for t7, t10 | Yes | `tasks.json`; every listed heading exists |
| 8 ram under a lit beam | Yes | At most 3.7 s of waiting, no deadlock while an engine lives. See new finding 2 for the case without |
| 9 two launches | Yes | `pending()` exists and counts queued launches, not the one whose doors are opening, which the "already OPENING" rule covers. Safe whichever of the two runs first in the tick |
| 10 crossing window | Yes | gun y = centre + 40, 90 × 3.7 = 333, 720 - 240 = 480, so centre 0-107, 1.2 s |
| 11 level 1 cue times | Yes | Starboard beam 1.9-5.75 (lit 3.1-5.6, clear of 2.51-3.03 and 5.86); battery 5.9-9.82; port beam 8.7-12.55. No overlap, all inside 13 s. Hangar drones are in the owner group, so the beams spare them |

## New findings

### 1. [blocking] t13, t15: with a 60 degree arc, a hot Gunship on a level route hardly ever fires

**Where.** Plan 2.13: "`Slot1` ... traverse 60° (side-on, as the hull flies)", "On a route a `battery` cue fires the slot that is armed", and 2.15: "The four Gunship spawns need no edit".

**Evidence**

- "Side-on, as the hull flies" is true only for the brain. On a route the hull faces along its path (`EnemyRoute.face` TRAVEL, `route_follower.gd::_face`). All four level 1 spawns come straight down and hold at view y 200, nose down.
- `TurretMount.tick()` refuses a target outside the traverse. From that hold a player must be further sideways than 1.7 times his distance below, and also within 700 px.
- I ran the real ship on a route with a `battery` cue, nose down, at the four level 1 hold points, with the player at 5 positions across (x 100 to 1180) for each height. Only the arc was changed:

| Player height (view y) | Spots where the battery fires today (160°) | With 60° |
|---|---|---|
| 330 | 15 of 20 | 11 of 20 |
| 450 | 14 of 20 | 5 of 20 |
| 560 | 14 of 20 | 1 of 20 |
| 650 | 13 of 20 | **0 of 20** |

- `battery` is the only weapon those four ships are cued to use. So shooting one down to 60 % switches it off for the rest of its visit.
- The brain is not affected: in both harnesses the burst counts are the same or within one of today's.
- The plan's own test list shows it. 4.11 wants `test_no_heat_and_no_vent_on_a_route` to count 4 × 5 rounds, but its player stands at `PORT_SPOT`, 67 degrees off the side (`test_route_actions_heavy.gd:39`). It would count 0.

**Why it matters.** The phase makes the ship weaker in the one level that exists, the opposite of 2.13 and of "the level ships show it too". No planned row stands the player where a player flies.

**Fix**

- Give `Slot1` the same 160° traverse as `Slot0`. 2.13 already places the rounds "on the line across the aim", so nothing else in the mount changes, and the fairness sum is measured across the aim too. Say in one sentence that
  at a steep angle the wall faces the player instead of lying along the flank. (A cue that turns the hull would break the rule that a phase never moves a level ship.)
- 4.11: add a route row at a level 1 hold (nose down, (560, 200)) with the player at y 560 and 650. A hull at or below 60 % fires every wall its cue asks for, wherever the full-health hull fires its burst.
- 4.13: one row over the four compiled Gunship spawns with the player at y 600: a hot hull fires at least one wall.
- 4.11's list: `test_emergency_closes_an_open_vent_for_good` no longer needs its player moved.

### 2. [minor] t10: "while a ram is due no new beam starts" must not count a ram that cannot happen

If "due" is only "the clock is at 0", it stays true forever with both engines dead, and in the Assault crossing. The side beam would then never fire again in `overload`, though 2.10 says the ship "stays put and shoots".
With rule 1 of 2.6 (a battery waits while its beam is due and aimed), the batteries would go quiet as well. No row in 4.8 would notice.

**Fix.** In 2.10: a ram is due only in Open Space with a live engine. In 2.6: a beam barred by the ram does not hold its battery back. In 4.8: with both engines dead in `overload`, a side beam still starts.

### 3. [minor] t1: say what "busy" means and what a queued launch does at the cap

- On a route a lost gun queues a launch that never opens (nothing opens while inactive). If `cue_launch()` counts a queued launch as "busy", the level's own launch cue is refused once that side's gun is dead. Today's code refuses only while doors move
  (`carrier_hangars.gd::cue_launch`).
- 2.1 does not say whether a loss launch or a surge on a `wait_for_room` bay with no room is dropped (today's launcher) or waits.

**Fix.** In 2.1: "busy" = doors not closed, a queue does not count; a queued launch that finds no room is skipped, as today. Add to 4.2: gun lost on a route, then that side's `launch` cue still works.

## Per task

| Task | Buildable from its sections? | Complexity | Dependencies |
|---|---|---|---|
| t1 | Yes; see 3 | right (large) | right |
| t2 | Yes | right (large) | right |
| t3 | Yes | right (small) | right |
| t4 | Yes | right (medium) | right |
| t5 | Yes | right (large) | right |
| t6 | Yes; see 2 | right (large) | right |
| t7 | Yes | right (medium) | right |
| t8 | Yes | right (large) | right |
| t9 | Yes | right (small) | right |
| t10 | Yes; see 2 | right (large) | right |
| t11 | Yes | right (medium) | right |
| t12 | Yes | right (medium) | right |
| t13 | Yes, but as written it ships finding 1 | right (medium) | right |
| t14 | Yes | right (small) | right |
| t15 | Yes; add the row from finding 1 | right (medium) | right |
| t16 | Yes | right (medium) | right |

## Checked and correct

- **Exemption life cycle.** Set on every `launch()` (null for a cluster's children), cleared in `reset()`, which the pool calls on reuse; a freed launcher spares nobody. The mount passes the ship itself as launcher. Drones live beside the ship, not under it, so they are still hit.
- **Delivered contacts in the chase rows.** Both handlers can be called by hand. On those seeds there may be no overlap, so the real-physics rows are the proof, as the plan says.
- **Wall mount.** Overriding `_shoot()` and multiplying the pool size fits `BurstCannonMount`; both slots count heat through `_gun_mounts()`; described time 4.70 s and today's 3.92 s are right.
- **The cue's remembered mount.** A cue can indeed be erased inside a mount's `tick()`, so the warning in 2.13 is needed.
- **Adoption, `is_dying()`, shield sector without a generator.** They fit the code as described.
- **Scope, reuse, order.** Unchanged since round 1. DECISIONS matches the revision.

## Not verified

- The 24-seed runs, gate time, the Carrier's bullet density, and that the ram and exhaust extractions are bit-identical (as in round 1).
- The full list of seven rows broken by the wall: I checked the two that touch finding 1, not the rest.
- Lint with the new cue times and the final beam scene; t15 measures that.
- In Open Space a nearly dead Gunship flees a player who stands still and fired 0 or 1 bursts in 60 s; chased, it fires normally. That is today's Phase 10 behaviour, so not a finding, but the "two walls" will only be seen by a player who follows it.

# Round 3

VERDICT: APPROVED

## Summary

All three findings of round 2 are resolved, in the plan, the test rows, `tasks.json` and DECISIONS. I built the wall gun again from the text of 2.13 and it does what the plan says, with the same numbers.
I also put a two-at-a-time attack gate on today's Carrier: every Carrier suite I ran stayed green.

I found nothing that blocks. There are four small notes below. They are worth reading before t6, t13 and t15, but none needs another round.

## The 3 findings of round 2

| # | Resolved? | Evidence |
|---|---|---|
| 1 wall gun silent in level 1 | Yes | Built in a scratch copy (`Slot1` at 160 degrees, own generator, armed slot in the brain and the route cue) and flown on the four compiled level 1 spawns, player at x 100, 370, 640, 910, 1180 and view y 330 and 600. **At every spot where the healthy hull fires, the damaged one fires too; where it does not, neither does.** See the table below |
| 2 a ram that never comes | Yes | 2.10: due only in Open Space, with a live engine, clock at 0. 2.6 rule 1 holds a battery only for a beam that could start on that tick. Rows in 4.5 and 4.8 can fail. I looked for a deadlock and found none (below) |
| 3 "busy" and queued launches | Yes | 2.1 and 2.2 match today's code: `CarrierHangars.cue_launch()` refuses on `door != CLOSED`, `BossReinforcements._open()` drops a launch without room and counts it, and `_hold()` opens nothing while inactive. Rows in 4.1 and 4.2 |

**Wall gun, rounds fired by both cues together** (hull at 100 % / 60 % / 30 %):

| Spawn | Spots that fire at y 600 | Rounds |
|---|---|---|
| 3.5 s | 2 of 5 | 8 / 10 / 15 |
| 50.0 s | 5 of 5 | 8 / 10 / 15 to starboard, 20 to port |
| 62.0 s, first | 3 of 5 | the same |
| 62.0 s, second | 3 of 5 | the same |

- The 15 instead of 20 is the lost last wall of the starboard cue that 2.15 states and accepts. "At least two spots per spawn" (4.13) holds.
- **Cue time 4.70 s:** 2 x (0.6 + 0.35 + 0.1) + 2.6. `test_layout_lint.gd` is green with it, 66 of 66, and so is `test_difficulty_layouts.gd`, 12 of 12. A battery cue does not have to end inside the hold.
- **The list of tests that change (4.11) is right.** Only rows it names failed (`test_venting_starts_no_burst_and_fires_again_after`, also named, still passed in my version): three in `test_heavy_gunship.gd`, two in `test_route_actions_heavy.gd`, the head count in `test_ph8_sprites.gd`. Both 60 s chases stayed green.
  26 other test files that touch mounts or the Gunship stayed green. The fourth-burst note (three walls have left at 10.1 s) is right as well: I got 15 of 20 rounds.

**The attack gate (2.6) cannot lock up**

- The beam steps before the mounts, and its battery needs at least 1.54 s of cooldown after a burst, so the beam takes the first free tick.
- With the player at a side's beam angle, only that battery and the missile bank can aim at him: the bow covers 35 degrees either side of the nose, the stern gun 30 either side of the stern. So the beam has at most two rivals. Even with Easy's cap of 1
  it gets its turn while the battery cools down.
- A due ram stops new beams and waits at most 3.7 s for a lit one. A refused ram waits 2 s, and beams may start again then.
- With a plain cap of two on today's mounts, these stayed green: `test_carrier.gd`, `test_carrier_hangars.gd`, `test_emergent_strike_group.gd`, `test_idle_escort.gd`, `test_route_actions_carrier.gd`, `test_enemy_dual_mode.gd`,
  `test_mode_compatibility.gd`, `test_difficulty_heavies.gd`.

## Notes for the implementers (all minor)

1. **t12, t13, t15: on a route, set the hull's health with `health.set_health()`, not by writing `current_health`.** `PhaseDriver` hears `Health.amount_changed`, and a direct write emits nothing (`health_component.gd`). Off a route the brain's
   `evaluate()` covers that (2.12); on a route nobody calls it. `test_no_heat_and_no_vent_on_a_route` writes the field today (`test_route_actions_heavy.gd:288`), so with the driver it would stay in `controlled` and still count 16 old rounds.
   Change that line together with the count, or let the route actions call `evaluate()` when a cue starts.
2. **t6: the beam must respect the cap too.** The list "starts when all hold" does not say it, but rule 3 counts the beam and the row "never more than `max_concurrent_attacks`" needs it: the beam starts only with fewer than the cap committed.
3. **t13: the wall's fairness sum is about the held range of 420 px.** In level 1 a player at view y 330 right under the hull is only 130 px away. There the wall arrives in about 0.35 s after the last aim, less than the 0.48 s needed to leave it. It costs
   one Pulse hit, and the charge light warns for 0.6 s before, so I accept it. Put it on the owner's play-check list.
4. **t15: "view y 570 or lower is always beyond 450 px" is exactly 450 at y 570** straight below, and the rule is "farther than". Test at y 600, as 4.6 does.

## Per task

| Task | Buildable from its sections? | Complexity | Dependencies |
|---|---|---|---|
| t1 | Yes | right (large) | right |
| t2 | Yes | right (large) | right |
| t3 | Yes | right (small) | right |
| t4 | Yes | right (medium) | right |
| t5 | Yes | right (large) | right |
| t6 | Yes; note 2 | right (large) | right |
| t7 | Yes | right (medium) | right |
| t8 | Yes | right (large) | right |
| t9 | Yes | right (small) | right |
| t10 | Yes | right (large) | right |
| t11 | Yes | right (medium) | right |
| t12 | Yes; note 1 | right (medium) | right |
| t13 | Yes; notes 1, 3. I built its core from 2.13 alone | right (medium) | right |
| t14 | Yes | right (small) | right |
| t15 | Yes; notes 1, 4 | right (medium) | right |
| t16 | Yes | right (medium) | right |

Every section named in `tasks.json` exists as a heading. Several tasks touch the same ship scripts (t2, t5, t6, t7, t10 and t11 on `carrier.gd`; t3 and t6 on the Carrier's route actions). The dependencies order most of them; run the
rest one after another, as this project does, not in parallel.

## Not verified

- The beam itself, the ram, the shields, the ladder and the new launcher options were read, not built. My attack gate test had no beam in it.
- That the ram and exhaust extractions are bit-identical, and that the shared launcher does not leak at exit when the Carrier uses it.
- The 24-seed self-hit run, the Carrier's bullet density and the gate time.
- Lint with the new Carrier cues and the final beam scene; t15 measures that.
- How any of it plays. Nobody has.
