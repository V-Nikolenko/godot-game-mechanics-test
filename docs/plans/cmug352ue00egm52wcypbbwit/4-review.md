VERDICT: CHANGES_REQUESTED

Review round 1. Two blocking findings, both text-level fixes; the design, the scope and the breakdown are otherwise sound. Checked at commit
`1fe252b9`. "Ran" = executed in a scratch copy under `/tmp/rv20`; the only file changed in the repository is this one.

## Blocking

### 1. Section 2.13 breaks two existing rows, and says one of them stays green — t13

The plan gives the lone `JammingStructure` mask 3, adds the OWN spawn `JammedPair` with mask 12, removes one Carrier `side_beam` cue on Easy and
adds one on Very Hard. It says "`test_difficulty_layouts.gd` stays green" and uses
`test_level1_patterns.gd::test_no_other_ship_meets_a_lit_carrier_beam_at_any_difficulty` as the check for the beam windows. I made these layout
edits (all but the Very Hard cue) in a copy and ran both files:

- `test_difficulty_layouts.gd:360` fails: `_assert_contains(hard, normal, "Hard keeps everything Normal has")` reports
  `planet_approach/W19_62_0s/JammingStructure` missing on Hard. The mask 3 / mask 12 swap cannot pass this row as written.
- `test_level1_patterns.gd:530` fails: `assert_eq(checked, 2, "both beam cues were checked")` runs at all four difficulties. Easy now has 1 and
  Very Hard would have 3.
- `test_level1_patterns.gd:483` fails at Hard and Very Hard: every OWN spawn of the section must have the root class `JammingStructure` ("only the
  jamming tower's drift is modelled"). `JammedPair`'s root is a `TurretGroup`, and `LayoutLint.hull_rect()` knows nothing of its members, which
  reach 88 px from its centre.

The t13 agent is told one file stays green and is not told the other must change, so it either gets stuck or loosens a row without guidance.

**Fix.** In 2.13 and in t13's acceptance criteria name the three assertions as changed on purpose, with the new rule for each:
- "Hard keeps everything Normal has" gets a named substitution, `JammingStructure` -> `JammedPair` (one entry, with its reason), not a general exemption.
- `checked` is compared with a table per difficulty: Easy 1, Normal 2, Hard 2, Very Hard 3 (or 2 if the `battery` fallback is used).
- The drift model also takes a `TurretGroup`, with a half size read from its slots plus the turret radius (60 + 28 = 88 px).

The geometry itself is fine: with the 88 px half size the pair is clear of every lit beam at all four difficulties, and the lint passed 71 of 71
rows with the pair in place.

### 2. Section 2.8's "set the beam clock to 0" gives the wrong beam — t8

The rule sets the shared clock to 0 while the first beam is lit. The side is then chosen again at the start by `_beam_side(target)`
(`carrier_brain.gd`, `_tick_beam_clock()` / `_beam_side()`). Built literally and run (pinned hull, player 600 px away, period 9 s = 540 ticks):

| Player | Port starts (tick) | Starboard starts (tick) |
|---|---|---|
| Crosses and stays across | 0 | 231 (as intended) |
| Crosses, then comes back before the first beam is out | 0, **231** | none |
| Crosses, then an EMP hits during the first beam | 0 | **289**, right after the EMP |
| Never crosses | 0, 540 | none |

So a player who dodges across and back gets the **same** side again after 3.85 s instead of 9 s. That is not an answer from the other side, and no
planned row covers it. The third case breaks the plan's own control ("an EMP during the first beam: no answer").

**Fix.** Do not touch the ordinary clock when the crossing is seen. Remember the answering side (`_answer_side`). Start that side's beam, through
the ordinary path, only while it is still the player's side. Drop it when the player goes back, when that gun dies, in `cancel_side_beams()` and when
a ram starts. Set `_beam_left` to a full period at the answer's start. Say what happens when the ordinary beam comes due first (suggestion: it starts and
the answer is dropped). Add a test row for "crosses and returns: the next beam comes a full period after the first".

## Minor

3. **The core ring can still come without its cue — t4.** 2.4 says "a ring never comes without its cue" because the countdown waits at 0.5 s while
   the brain may not fire. During an EMP the brain is not ticked at all, and outside `is_engaged()` the countdown is frozen
   (`fortress_brain.gd::_tick_geometry()`), so the wait never happens. Ran with 2.4's rule built: an EMP at 0.1 s left gives a ring with 4 ticks of
   yellow after the window. Fix: in `on_emp_started()` and on every tick the brain is not engaged, also lift `_core_ring_left` to at least
   `core_ring_cue_seconds`, and add an EMP row.

4. **2.5 names the wrong test files — t5.** It says the light rows of `test_carrier.gd`, `test_carrier_side_beam.gd` and
   `test_heavy_gunship_phases.gd` change on purpose. With the rule built for both ships those three, and `test_carrier_ram.gd` and
   `test_carrier_phases.gd`, stay green. The row that breaks is
   `test_heavy_gunship.gd::test_a_gun_parts_light_is_yellow_exactly_while_its_mount_charges` (from line 1320, tick 771: light OFF, row wants ARMED).
   Name that one, and ask for its expectation to use the mount's `can_fire`.

5. **2.12 lists two of the four rows that break — t12.** Ran with the thirteenth encounter appended:
   `test_encounter_dynamic.gd::test_ten_thousand_rolls_match_the_weights_per_id` (size 12) and `test_the_frequency_check_rejects_an_id_six_sigma_off`
   (hard-coded 12.75 and `0.5 / 8.0`) fail too. Add both, with total 13.25 and `0.5 / 9.0`. Also add `carrier_missiles` to `PH14_TABLE` so
   `_check_combination()` covers it (it passed when I did). No other encounter file broke.

6. **"Every other Carrier encounter is refused on Easy" is wrong — t12, t15.** `carrier_sniper` costs 20 and is accepted at Easy's budget of 20
   (`test_difficulty_director.gd:126-127`). The claim for `carrier_missiles` (21) is right. Correct the sentence in 2.12 before it reaches the roster page.

7. **`RocketBatteryMount` does have a refusal counter — t2.** `rockets_refused` (`rocket_battery_mount.gd:45`, counted at `:165`). Use it in the pool row
   instead of counting salvos.

8. **The risk table's number is wrong — t16.** Cooldown × 0.56 is Hard (0.7 × 0.8). Very Hard is 0.65 × 0.75 = **0.49**, more than twice Normal's rate
   for the burst cannon and the rocket battery. Beam and ring mounts are not tuned, so they get the link factor only. It is the hub's real worst case, so put the right number in the play-check list.

9. **The 232 s fallback never reaches the other tasks — t1 to t14.** It stands only in 2.1, which only t1 receives; `For every task` says 225 s.
   Move the sentence there. The sums are right: allotments 9.0 s, 215 + 9 = 224 s, or 220 + 9 = 229 s with no saving. The room in 2.1 is smaller
   than it reads: 7.3 s and 5.9 s are process times with about 2 s of start-up each. The two files take 4.9 s and 4.3 s of GUT time, so saving 5 s from
   them means more than halving both.

10. **t15 is large for one session.** It re-reads the code of about ten ship families against 17 checklist rows each, fixes five groups of stale text, writes the
    28-row roster and updates six documents. Phase 17 used three tasks for the checklists alone. Consider splitting it: the audit with the `ENEMY.md` files, then
    `ENEMIES.md`, `CLAUDE.md`, the roster page and the architecture docs. If kept whole, add one more stale line to its list: the reason
    "beam difficulty is Phase 20" at `test_difficulty_roster.gd:45`, which this phase declines.

11. **The pair's pulse ring can hurt the level's Carrier — t13.** Until about ten seconds after the pair spawns the ring turret stands 132 to 236 px from the Carrier's
    hull and the ring reaches 280 px. Since Phase 19 a ring damages the parts it crosses (12 points a ring, only with the player within 300 px of
    the turret). Not worth redesigning; name it in 2.13 and on the play-check list so it is not reported as a bug.

12. **How long a covered vent lasts after the cover is given up — t10.** "A vent spent behind cover lasts `vent_seconds` + `vent_cover_extra`" does not
    say whether the extra second stays when the claim is released. State it (suggestion: it stays, decided once at the claim) and assert it.

13. **Section 4 contradicts 2.11 about `test_defense_turret.gd`.** Section 4 lists it as "must stay green and unedited"; 2.11 puts new rows in it. Say "no existing row edited".

## Verified as correct

- **Link (2.2, 2.3).** Every cooldown goes through `_cooldown_left`, set at `turret_mount.gd:169` and `:348` and counted at `:353`. With the division
  built, `test_turret_group`, `test_defense_turret`, `test_turret_mount_variants` and `test_heavy_gunship_phases` pass. `pool_period_factor` is copied before
  the difficulty is applied and before `pool_specs()` (`turret_mount_builder.gd`). `died` is emitted before `queue_free()` (`base_enemy.gd`), so
  `members()` still holds the tower. Turrets, shield generators and jammers answer EMP; the power source and the fence do not. The shortest linked
  cooldown (1.95 s) is far above any beam's or ring's fade (0.15 s). The two hub nodes are siblings (`sector_hub.tscn:94`, `:97`).
- **Difficulty names.** No new field matches `FORBIDDEN_FIELDS` (`test_difficulty_identity.gd`). `_VALUES` takes bools and ints; suffixed constants merge base to
  leaf; a floor needs the inherited lever, which `charge_seconds` has. The tables of 2.7 and 2.9 follow from the factors and floors.
- **Boss warnings (2.4).** Node order as described (`space_fortress.tscn:290` before `:502`, `dreadnought.tscn:321` before `:489`). With lights moved,
  root lights removed, the ram white at the freeze and the core cue built, 14 of 15 suites I ran need no change for it (fortress, Dreadnought, both-modes,
  docs, phase rules); only `test_state_light_sizes.gd` does, for the planned `NO_LIGHT` entries.
- **Carrier light (2.5).** (0, -64) is fully opaque hull with no sprite over it. A sweep of all enemy scenes finds only the Carrier's and the Fortress's
  root lights under opaque art, so the new gate will not surprise t5.
- **Death latch (2.6).** Fortress and Dreadnought return before `super` when dying; the Carrier latches its scuttle and calls `super`; the Salvage Drone
  pays before `super`. `test_mode_compatibility.gd`'s twice-dying fixture emits by itself and is unaffected. `LowHealthSmoke` has exactly the three users named.
- **Gunship (2.9, 2.10).** Without the rocket cap, 12 seeds at Very Hard: 1.76 rad/s, 20 to 22 rockets each, no self-hit. The vent trick, built as
  written: 165 ticks, vents open on all of them, a still player sees the ship for 19 to 37 ticks (0.3 to 0.6 s), a circling one throughout, in both modes.
- **Hazard tactics (2.11).** `_steer()`, `reset()`, `pick_kind()`, `_roll_kind()`, `_herd_side()` and `pick_station_point()` are as described, and
  both launchers draw before the blocked-line check.
- **Encounter (2.12).** Threats 16 and 5; spawns with the Corvette 1440 px and the Carrier 1600 px from the player.
- **Both-modes entries (2.14).** Built with an optional `driver`: Fortress, Dreadnought hull and Dreadnought engines pass in both worlds, 0.27 s together.
- **Scope.** Both §6 items, §29, §40, §43 and the roster document are covered. Every hand-over in the Phase 8, 9, 16, 17, 18 and 19 reports that I found is taken or declined with a reason.
- **Baseline.** 219.8 s GUT time, 4637 of 4637 tests, output 576 kB. **Sources:** the three I opened (Blizzard, Halo GDC talk, Dark Souls 3 article) say what the research claims.

## planSections, all 16 tasks

"OK" = buildable from its sections plus `For every task`. Every heading named exists. Complexity ratings and dependencies are right unless noted.

| Task | Sections | Result |
|---|---|---|
| t1 | 2.1 | OK |
| t2 | 2.2 | OK (finding 7) |
| t3 | 2.3 | OK |
| t4 | 2.4 | OK (finding 3) |
| t5 | 2.5 | OK (finding 4) |
| t6 | 2.6 | OK |
| t7 | 2.7 | OK |
| t8 | 2.8 | **Not as written** (finding 2) |
| t9 | 2.9 | OK |
| t10 | 2.10 | OK (finding 12) |
| t11 | 2.11 | OK |
| t12 | 2.12 | OK (findings 5, 6) |
| t13 | 2.13 | **Not as written** (finding 1) |
| t14 | 2.14 | OK |
| t15 | 1.2, 2.15 | OK, but large (finding 10) |
| t16 | 1.2, 2.16, 5, 6 | OK (finding 8) |

Several tasks edit the same files without depending on each other (`test_difficulty_heavies.gd`: t7, t9, t10, t11; the Carrier's and Corvette's `ENEMY.md`:
t7, t8, t11, t12). They run one at a time and touch different rows, so I do not ask for more dependencies.

## Not verified

- Anything on a screen: link lines, light visibility, whether the two Very Hard tricks feel fair.
- The hub friendly-fire measurement and the bait's hit counts (taken from `1-context.md`).
- A clean window for the extra Very Hard side beam, and the Gunship's extra `cannon` cue. The plan has a fallback for the first.
- That t1 can reach 5 s. The two files idle for roughly 7 s of their 9.2 s by my estimate, so it is possible but tight.
- The answer rates in 2.8 (the "answers per minute" figures).

---

# Round 2

VERDICT: APPROVED

Checked at commit `9043e0e5`. The new text of 2.2 to 2.5, 2.8, 2.10, 2.12 and 2.13 was built in a scratch copy (`/tmp/rv20b`, deleted) and run. Only minor
findings remain. An agent following the text would build the right thing in every section.

## The 13 findings of round 1

| # | Status | How it was checked |
|---|---|---|
| 1 | Resolved | Built: exactly the three named assertions fail, and all pass with the three new rules |
| 2 | Resolved | Built: 18 scenarios give the behaviour of the table in 2.8 |
| 3 | Resolved | Built: 30 yellow ticks before every ring, 9 scenarios in both modes |
| 4 | Resolved | Built on both ships: only the named row breaks, and it passes with the new expectation |
| 5 | Resolved | Built: only the four named rows fail |
| 6 | Resolved | `test_difficulty_director.gd:126-127`; 2.12, 2.16 and t16 now say it right |
| 7 | Resolved | 2.2 uses `rockets_refused` |
| 8 | Resolved | 0.49 in section 5 and in 2.17 |
| 9 | Resolved | The 232 s rule is in *For every task* |
| 10 | Resolved | t15, t16, t17; the stale reason in `test_difficulty_roster.gd` is in 2.15 |
| 11 | Resolved | Named in 2.13 and on the play-check list |
| 12 | Resolved | Built: 165 ticks with the claim kept, released by a close player, or the wreck freed |
| 13 | Resolved | "No existing row edited" in 2.2 and section 4 |

## Blocking

None.

## Minor

1. **t8: the table in 2.8 uses a 9 s period, but Very Hard's is 6.75 s.** The difficulty is applied when the ship enters the tree
   (`base_enemy.gd:108-111`, `_enter_tree()`), so a row that writes `side_beam_period = 9.0` before `add_child()`, as
   `test_carrier_side_beam.gd::_spawn` does (line 60), gets 6.75 s and its numbers do not match the table. I hit this. Fix: write the period after
   `add_child()`, or expect one built `config.side_beam_period` (405 ticks). With 405 the pattern is the same: port 59, starboard 278, 683, ...
2. **t2: the hub's tower outlives its group.** A group frees itself when its last member leaves (`turret_group.gd::_on_member_exiting`), and the
   path-linked sector jammer is not a member. If the player kills the nest and leaves the tower, its reference to the group is dead, and the
   lines are refreshed every frame. `PowerSource._refresh_lines()` asks `is_instance_valid(group)`; keep that check, and add a row to `test_jammer_link.gd`:
   all members dead, tower alive, no lines, no error.
3. **t15: "the same phrase in `carrier/ENEMY.md` near its line 151" is not there.** "One more gun" stands only in `space_fortress/ENEMY.md:296` and
   `dreadnought/ENEMY.md:390`. What is stale at `carrier/ENEMY.md:149-151` is "It never reaches a part (enemy energy weapons never target `enemy_parts`)":
   true for the Carrier's own parts, wrong for another ship's since Phase 19.
4. **t9, t12, t16: three stale places are not named.** `rocket_difficulty_cap()` is described as living code in `CLAUDE.md:126` and
   `docs/architecture/modules/global.md:1448` (t9 removes it; line 1446 also says the Jamming Structure has no difficulty map), and `open_space.md:310` says "twelve, total weight 12.75". Add them to t16's list; t9 and
   t12 update their own ship files only.
5. **t4: say two things the test rows already force.** The cue flag is cleared by the same lift (EMP, not engaged), or the core stays yellow through
   an EMP. And the blink restarts on the tick after the ring: `SpaceFortress._process()` returns early while `_blink_left` runs, so otherwise the
   yellow lasts up to `core_blink_period` longer.
6. **t16: `small` is optimistic.** A 28-row roster plus about eight documents fits `medium` better. The process is the same, so this does not block.

## Verified as correct (run in the scratch copy)

- **2.13, layout.** With `jammed_pair.tscn`, the masks and both Very Hard cues in place and the three rows changed as written: `test_level1_patterns` 11,
  `test_difficulty_layouts` 12, `test_layout_lint` 71, `test_level1_layout_play` 6, `test_layout_compiler` 31, `test_level1_laser_columns` 12,
  `test_layout_boss_tails` 2 and `test_assault_determinism` 11 pass. No ship meets a lit beam with the 88 px half size. Normal's seed row passes unedited.
- **2.13, cues.** Both routes flown at Normal and Very Hard with the player at five places: the Carrier's added burst is at 7.1 to 7.5 s at x 1180, the Gunship's
  shells at 3.3 and 3.7 s at x 100 and 370. No battery or beam cue is refused, and every other shot is unchanged. All as the plan says.
- **2.8, the state machine.** Never crosses; stays; returns before or after the first beam ends; crosses in the fade; reaches the arc early and late; EMP during
  the first beam, while the answer waits, and during the answer; far gun dead; burning gun dies (the answer starts at once, still with its full warning);
  crosses back during the answer; player lost during the beam; a ram falling due while the answer waits (no beam until after RECOVER); real mounts with the attack cap; Hard, Normal and Assault
  (none). Never two beams at once. `x >= 0` is port, as in `_beam_side()`. `_answer_earned` staying true after a cancel is harmless: a side is only
  remembered while a beam is ACTIVE. `test_carrier_side_beam` 23 and `test_carrier_ram` 19 pass.
- **2.4, core ring.** Plain, EMP at 0.1 / 0.4 / 0.5 / 0.52 / 1.0 s left, a very short EMP, the player lost for 1 s, and Very Hard: always 30 yellow ticks, none inside the
  EMP. `test_fortress_weapons`, `test_space_fortress`, `test_boss_phase_rules` and `test_level1_fortress_section` pass unedited.
- **2.5.** The five files that must stay green do, as do `test_heavy_hazards`, `test_route_actions_heavy` and `test_gun_line_of_sight`. Route ships already light up
  only for a cued gun. A sweep of every enemy scene finds only the two root lights and the bosses' part lights under opaque art, so the new gate has no other hits.
- **2.10.** Ten scenarios in both modes: 2.75 s with cover, 1.75 s without, with the flag off, or with a wreck already claimed; vents open on every tick; a still player sees the ship for 19 to 37
  ticks, a circling one throughout; EMERGENCY in the middle gives exactly one boost. `test_heavy_gunship` and `test_heavy_gunship_phases` pass.
- **2.2, 2.3.** Link, pool factor, stun and the hub path built: at Very Hard the gap between bursts falls from 142 to 108 ticks; killing the tower stuns both turrets in the
  same call; in the real hub all four turret members have 0.75 and the tower is in the owner group. `test_turret_group` 25, `test_defense_turret` 47, `test_jamming_structure` 16,
  `test_sector_hub_patrol` 80 and `test_laser_fence` 29 pass unedited; only the `EXEMPT` entry the plan removes fails.
- **2.12.** With the thirteenth encounter, seven other encounter and difficulty files pass unedited.
- **Read only.** 2.4's battery lights and ram light (round 1 built them), and 2.6, 2.7, 2.9, 2.11 and 2.14 against the code (round 1 built parts of 2.9 and 2.14): death branch and payout order, bay latch, untagged ram leads, the leads the Dreadnought already
  tags, `phases()` reading `phase_driver`, `engine_driver()` present. 28 enemy scene directories. The time allotments add up to 9.0 s.

## planSections, all 17 tasks

Every heading exists; every dependency comes earlier in the list; no collisions that running one task at a time does not solve. "OK" = buildable from
its sections plus *For every task*, with title, description and criteria agreeing with the section.

| Task | Sections | Result |
|---|---|---|
| t1 | 2.1 | OK |
| t2 | 2.2 | OK (minor 2) |
| t3 | 2.3 | OK |
| t4 | 2.4 | OK (minor 5) |
| t5 | 2.5 | OK |
| t6 | 2.6 | OK |
| t7 | 2.7 | OK |
| t8 | 2.8 | OK (minor 1) |
| t9 | 2.9 | OK (minor 4) |
| t10 | 2.10 | OK |
| t11 | 2.11 | OK |
| t12 | 2.12 | OK (minor 4) |
| t13 | 2.13 | OK |
| t14 | 2.14 | OK |
| t15 | 1.2, 2.15 | OK (minor 3) |
| t16 | 1.2, 2.16 | OK (minors 4, 6) |
| t17 | 1.2, 2.17, 5, 6 | OK |

The scope is covered: both §6 items, §29 with its Very Hard branches and no HP change, §21, §23, §43, §40 and the roster document. What is dropped is in section 6 with
a reason.

## Not verified

- Anything on a screen, and whether the numbers are fun.
- 2.8's "answers per minute" figures, 2.12's hit counts and 2.13's claim that no window exists for a third side beam. The plan no longer depends on the last one.
- That t1 can save 5 s. The fallback is now known to every task.
- The full gate with everything built at once; I ran the files named above one at a time.
