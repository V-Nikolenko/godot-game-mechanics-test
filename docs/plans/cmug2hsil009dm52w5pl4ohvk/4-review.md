VERDICT: CHANGES_REQUESTED

# Review: Carrier and Heavy Gunship on the shared boss machinery (Phase 18)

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
