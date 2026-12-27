# Enemy rework, phase 20: late-system integration — completion report

Epic `cmug352ue00egm52wcypbbwit`, phase 20 of 20. All 17 tasks are built. **This closes the enemy rework. Nothing in this phase
was play-tested, and nobody has seen it on a screen.**

## What was built

| Task | What shipped | Main files | Commit |
|---|---|---|---|
| t1 | Test time cut by 8.4 s by waiting less, no assertion changed | `tests/helpers/scaled_clock.gd`, eight test files | `4bbe61c8` |
| t2 | The jammer link: a lit tower shortens its group's cooldown, its death stuns the group | `turret_group.gd`, `jamming_structure.gd`, `turret_mount.gd`, `defense_turret.gd` | `c2bf297e` |
| t3 | The hub site linked to the `SectorJammer`; the site's beam no longer hurts it; the Assault preset | `sector_hub.tscn`, `turret_group/presets/jammed_pair.tscn`, `wave_builder.gd` | `3059fe9d` |
| t4 | Yellow battery and broadside lights, a core cue before every Fortress ring, the Dreadnought's ram white at the freeze | the two boss scenes and brains | `0d246d5b` |
| t5 | The Carrier's light moved out from under its core art; red only for a gun that may fire; a gate against covered lights | `carrier.tscn`, the two heavy brains, `test_state_light_sizes.gd` | `5224bfb1` |
| t6 | A ship's death runs once; the Bomber closes its bay after a re-plan; smoke no longer falls | `base_enemy.gd`, `salvage_drone.gd`, `bomber_brain.gd`, `low_health_smoke.gd` | `e7a2b5bc` |
| t7 | The Carrier's difficulty: side beam warning, ram lead and rest, drone screen | `carrier_config`, `carrier_brain.gd` | `0c0ea80a` |
| t8 | Very Hard: the Carrier's answering side beam | `carrier_brain.gd` | `4b75eb14` |
| t9 | The Heavy Gunship's difficulty: heat limit, cover boost, a 0.5 s wall floor, rocket cap removed | `heavy_gunship_config`, `broadside_wall_mount.gd`, `rocket_battery_mount.gd` | `edca7dfc` |
| t12 | The escort bait pinned by tests, and the encounter `carrier_missiles` | `encounter_catalog.gd`, `test_escort_bait.gd` | `77835e76` |
| t10 | Very Hard: the Heavy Gunship vents behind a wreck | `heavy_gunship_brain.gd` | `9b6e8337` |
| t11 | Easy / Hard for the hazard tactics | the Fortress and Dreadnought configs, `enemy_rocket.gd`, both launchers | `7b1179db` |
| t13 | Level 1's difficulty variants: the linked pair, one Carrier cue off on Easy, two Very Hard cues | `level_1_layout.tscn` | `6e715a6f` |
| t14 | Both bosses run the `phases` specification in both modes | `tests/helpers/mode_specs.gd`, `test_mode_compatibility.gd` | `8faca804` |
| t15 | The design checklist re-audited against the code | ten ships' `ENEMY.md`, two config comments | `eb4621e5` |
| t16 | The final roster on top of `ENEMIES.md`, the other documents brought up to date | `ENEMIES.md`, `docs/enemy-roster.md`, architecture docs, `CLAUDE.md` | `49864ce8` |
| t17 | This dossier and the as-built section | `docs/epics-done/cmug352ue00egm52wcypbbwit/`, `DECISIONS.md` | this commit |

No new art. The phase up to t16 changed 100 files (+4332 / −398), of which 39 are under `tests/` (+3119 / −91).

## How it was verified

**Final figures, 2026-12-27, on the t16 tree** (this task changes documents only).

| `scripts/gate-time.sh` | |
|---|---|
| import / boot | 4.7 s / 2.6 s |
| GUT | 234.0 s wall; GUT `Time` **221.05 s** (ceiling 225 s) |
| total | **241.3 s** |
| output | 502 988 bytes of the harness's 1 048 576 |
| tests | **4721 of 4721** passed, 259 scripts, 329 548 asserts |

`scripts/check-test-leaks.sh`: **LEAK CHECK PASS**, suite green and nothing leaked (4721 of 4721, GUT `Time` 221.31 s).

The phase started at 4637 tests in 257 scripts and GUT `Time` 220.1 s; t1 brought it to 210.9 s. The later tasks then added about 10 s
against 9.0 s allotted, which is within run-to-run noise of the plan and still under the ceiling.

**The tests that carry the phase**
- New files: `test_jammer_link.gd` (link, loss, stun, every death order, pools, the hub and the preset), `test_escort_bait.gd`.
- Extended, the boss warnings: `test_fortress_weapons.gd`, `test_dreadnought_weapons.gd`, `test_dreadnought_ram.gd`,
  `test_state_light_sizes.gd` (with two synthetic failures), `test_gun_line_of_sight.gd`.
- Extended, difficulty: `test_difficulty_heavies.gd`, `test_carrier_side_beam.gd`, `test_heavy_gunship_phases.gd`,
  `test_heavy_hazards.gd`, `test_enemy_rockets.gd`, `test_missile_corvette.gd`, `test_defense_turret.gd`, `test_difficulty_layouts.gd`,
  `test_level1_patterns.gd`, `tests/helpers/difficulty_inequalities.gd` (`carrier_side_beam_leave`, `broadside_wall_leave`).
- Extended, the fixes and both modes: `test_base_enemy.gd`, `test_wreck_spawning.gd`, `test_salvage_drone.gd`, `test_bomber.gd`,
  `test_mode_compatibility.gd`, `test_encounter_dynamic.gd`, `test_cover_detour.gd`.

**What the gate cannot cover:** whether a line or light can be seen, whether a tier feels right, and whether a checklist answer is true.

## Decisions and course changes

**Plan review, two rounds.** Round 1 `CHANGES_REQUESTED`: 13 findings, 2 blocking. The level 1 edits as planned would have broken three
existing rows while the plan called them green. And "set the beam clock to 0" for the answering beam gave the wrong side: a player who
crossed and came back got the same beam after 3.85 s instead of 9 s. The plan was rewritten (a remembered side; three named assertions
with new rules; no third Carrier beam in level 1, because measuring showed no free window). Round 2 `APPROVED` with six small points.

**The epic text against the code.** Rockets already struck a Carrier's escorts, so no rocket code changed; the work was tests and a place
for it to happen. Phase 18's report called the broadside wall and the stern gun untuned; they already inherited the gun mounts' tuning.

**Rejected designs.** A jammer as one more power source (it would weaken the reactor); better aim as the link's bonus (not visible when
measured); a second ram straight after the first (the last phase is too short to see it); a wall fired out of a break-away boost (it
takes back the safety that rushing the Gunship earns).

**Earlier decisions changed on purpose** (detail in `DECISIONS.md` → *Phase 20*): the Gunship's rocket cap from Phase 16 is gone; red on
the Carrier and the Gunship means "may fire"; the two bosses lost their root lights; a ship's death branch runs once; smoke has no
gravity, on your fighter too; the hub rolls thirteen encounters; level 1's 62 s jammer is a linked pair on Hard and Very Hard.

**Departures from the approved plan.** One addition: `BomberBrain._solve_arrival()` with no feasible arrival now reports the flight time
to its fallback wall, or the bay could stay open for ever (t6). One review point has no test: nothing checks a tower that outlives its
killed group (the code guards it).

## Numbers

Easy / Normal / Hard / Very Hard. Normal equals the value before this phase everywhere it existed before.

| What | Values | From |
|---|---|---|
| Linked turrets' cooldown factor | 0.9 / 0.75 / 0.7 / 0.65 | judgement; 0.75 measured at about 22 % more rounds |
| Stun when the tower dies | 2.0 s | judgement |
| Pool sizing for a linked turret | factor 0.65 | the smallest factor above |
| Carrier side beam warning | 1.56 / 1.2 / 1.02 / 1.0 s | the Phase 16 telegraph factor, floor 1.0 |
| Carrier ram lead, min / max | 0.09 / 0.15 / 0.18 / 0.18 s, 0.36 / 0.6 / 0.72 / 0.72 s | the Phase 16 lead factor |
| Carrier rest after a ram | 2.6 / 2.0 / 1.7 / 1.6 s | telegraph factor |
| Carrier drone screen | 3 / 6 / 7 / 8 s | judgement |
| Carrier answering beam | off / off / off / on | Very Hard branch |
| Broadside wall warning | 0.78 / 0.60 / 0.51 / 0.50 s | floor 0.5; leaving the wall takes 0.475 s |
| Gunship bursts before a vent | 3 / 4 / 4 / 4 | judgement |
| Gunship emergency boost behind a wreck | off / on / on / on | judgement |
| Gunship vent behind a wreck | off / off / off / on, then 1.0 s longer | judgement, prototyped |
| Gunship rear rockets, turn / lead | 1.2 / 1.6 / 1.76 / 1.76 rad/s, 0.48 / 0.8 / 0.96 / 0.96 s | the common rocket tuning |
| Fortress `danger_side_bonus` | 0 / 250 / 350 / 450 px | judgement |
| Dreadnought herds | off / on / on / on | judgement |
| Guided rockets go round cover; launchers swap a blocked plain rocket | off / on / on / on | judgement |
| Fortress core ring cue | 0.5 s, not tuned | judgement |
| `carrier_missiles` | weight 0.5, 1600 px ahead, threat 21 (not rolled on Easy) | the neighbouring encounters |
| Level 1 cues | Easy drops the Carrier's port side beam; Very Hard adds a battery burst at 6.7 s and a Gunship cannon at 2.6 s | measured windows |

## Declined

Difficulty of mines, bombs, laser walls, fences, hazards and beams other than the Carrier's; attack tokens and morale; switching a dark
turret group back on; a third weapon at once on the Fortress and Dreadnought (needs wider gun arcs); fence posts and twin drones reading
the setting instead of the mission's difficulty; torpedoes and bombs against wrecks; a light on screening drones; the broken scene paths.

## Known gaps

**Not seen or played.** Everything above. See the play-check list.

**This phase**
- On a route the Gunship's and the Carrier's hull lights do not ask `can_fire`: the Carrier's bank cued at a player within 450 px lights
  red and launches nothing. The brain's Carrier light does not ask arc or range either.
- A lit turret beam keeps running if cover comes between, while the turret's light goes off.
- Some AI bomb drops still have under 0.25 s of yellow (a line that lands under the Bomber, or one it starts on).
- No test for a linked tower outliving its killed group. Do not author a tower as a slot beside a shield generator: it would be bubbled.
- A laser fence and a dark group are not stunned when the tower dies.
- At Very Hard a linked gun's cooldown is 0.75 × 0.65 = 0.49 of Normal's.
- The answering beam and the covered vent are Very Hard, brain-driven only: level 1 never shows them. A scripted player met the answering
  beam about 6 times a minute boosting across at 600 px, and never when cruising there. The covered vent needs a wreck nearby.
- The escort bait is positional (50 px beside the line still hits, 250 px does not). That the Carrier's own rocket bank can hit its drones
  was read from the code and is not tested.
- Level 1: the linked pair's pulse ring can cost the arriving Carrier 12 HP a part for about ten seconds (~62–72 s). The density lint
  does not count structures, so crowding there is unmeasured.
- Test time is 221 s against 225. There is about 4 s of room left.
- Each task's own follow-up list is on its board card. This report has the ones written into the repository.

**Older, still open, no phase left to take them**
- `cutscenes/intro/intro_cutscene.tscn` and the Voeter K05M assault mission point at `res://assault/scenes/levels/level_1.tscn`, which
  does not exist, and the Fortuna race mission's `scene_path` is an absolute Windows path (checked today). **A first launch cannot get
  from the intro into level 1. This is the one to make a bug task for first.**
- A route big asteroid never one-shots: flying into a fast one in level 1 costs 40, not 9999.
- Torpedoes, pursuit bombs and gravity bombs pass through wrecks.
- The Dreadnought beside a well U-turns about every 10 s; a Carrier with no engines stays in one; a well on a Fortress station point
  rules out 5 of its 8.
- No off-screen attacker marker (the largest readability gap, Phase 17); no audio; no HUD for bosses or parts.
- `test_fighter.gd` run alone reports leaked objects at exit (Phase 19); the full suite is clean.

## Play-check list for the whole rework

One list to play through. Items 1–34 are the open points of Phases 17 to 19, updated where this phase changed something; 35–45 are
this phase's. Set the difficulty to Normal unless an item says otherwise.

**Phase 17 — readability**
1. Hub patrols at cruise zoom: can you tell the ships apart, see their edges against space and read their lights? Do the edges stay
   quieter than bullets? Include the redrawn Missile Corvette.
2. Level 1 rams and swarm drones: is the white "aim frozen" flash noticed in time to dodge?
3. Level 1 bombers: do the open bay doors and yellow light read at speed, before the drop?
4. A Missile Corvette salvo over the clouds: can you see and follow each rocket?
5. Both boss cores at critical: does the orange blink read as "critical", not "about to fire"?
6. The Bonus Drone: a prize to shoot, not a threat?
7. The Razor Drone at its new size: fair to hit, and still a small ship?
8. The hub minefield and a Mine Layer trail: is there a way through, and is the 0.25 s warning enough?
9. A homing mine (notices at 260 px, chases at 60 px/s): a threat without being unfair?
10. EMP (the mine, the hub zone, your own blast): is each lock noticeable, short enough and worth avoiding?

**Phase 18 — the Carrier and the Heavy Gunship**

11. Carrier, first phase: do the bubbles on engines and hangars read as something to break? Is the half speed ever visible?
12. Side beam: is the 1.2 s warning enough, and does a beam that turns at 0.25 rad/s still threaten?
13. Attack density: two mounts and beams at once, plus the ring and drones. Too much, too little?
14. Core open: stern gun and missiles. Standing far away is safe until then; too safe?
15. Overload: the last phase is about 5 s of focused fire. Do you meet a ram at all? (`overload_ratio` 0.4 is the number to raise.)
16. Ram: is 0.72 s of white readable at 560 px/s? Does the dead stop look abrupt? Does the line-up feel stuck if you circle it?
17. The exhaust runs out partway through a long charge. Does it look wrong?
18. Gunship wall: can you get round it at mid range, and straight under a level 1 Gunship (about 0.35 s)? Is Very Hard's 0.5 s fair?
19. Gunship heat glow and cracks, Carrier cracks and beam lens: visible and top-down in motion?
20. Wreck sparks: size, colour, frequency.
21. Gunship rockets passing through their own ship: does it look like a bug?
22. Drones dying with the Carrier, and a lost gun making the hangar beside it launch: does it read?
23. Level 1: the Carrier's beams and its missiles; move the camera up and down and watch whether a beam cuts another ship.
24. Level 1, damaged Gunships: walls in place of bursts; in `emergency` the starboard side loses its last wall as it leaves.

**Phase 19 — hazards, cover and wrecks**

25. Does a ghost wreck piece read as "not solid yet", and is it fair when a ship dies under you?
26. Do you understand that hugging a wreck saves you from guided missiles, and that standing further back does not (except on Easy,
    where it always does)?
27. Can you farm the Carrier or a boss with a gravity well? Is a Carrier stuck in one with no engines a reward or a dull end?
28. Do the Carrier's drones read as a shield, or as drones that are slow to attack?
29. Level 1: are the capital wreck pieces in the way (the Fortress's drift into the next section)?
30. Does the Dreadnought beside the hub well look like it is herding you, or turning round and round? Does it still shoot enough?
31. Does the Fortress still move enough beside a well?
32. Does the Gunship's boost behind the hub derelict read as taking cover?
33. Do guns that fall silent behind a wreck look deliberate or broken?
34. Damage smoke now drifts where it used to fall, on your fighter too: does it look right?

**Phase 20 — the link, the new warnings and the tiers**

35. The hub defence site: do you read the lines from the tower to the guns, and that the guns fire faster?
36. Is a 2 s stun enough to feel like a reward for killing the tower?
37. The Carrier's hull light, the boss battery and broadside lights, and the Fortress's yellow core before its ring: can you see them?
38. Very Hard, Carrier: is the answering beam fair, or does it feel like a cheat? Do you ever meet it?
39. Very Hard, Heavy Gunship: can you reach a vent that hides behind a wreck, or is your best moment gone?
40. Very Hard at the linked site: the guns wait less than half as long between bursts as on Normal. Is there room to breathe?
41. Level 1 at Hard, 62–75 s (pair, Carrier, drones): too crowded? Does the pair's ring hurting the Carrier look odd?
42. Easy: does it feel easy?
43. Meet `carrier_missiles` (not on Easy): can you lead the Corvette's rockets into the drones on purpose?
44. Level 1 on Very Hard: do the two extra bursts (Carrier, Gunship) read as extra pressure?
45. Red on the Carrier and the Gunship now means "may fire". Does a light going dark behind cover read correctly?

**Also never seen, from before Phase 17:** the *Assault Timeline* editor dock and the layout drawings (Phase 15), the default routes, and
the four difficulty tiers as a whole (Phase 16).

## Links

- Plan directory: `docs/plans/cmug352ue00egm52wcypbbwit/`
- Decisions: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` → *Phase 20*
- Roster: [`docs/enemy-roster.md`](../../enemy-roster.md), [`ENEMIES.md`](../../ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES.md)
- Earlier open lists: [Phase 17](../cmug256vl006dm52w4lr1k3yt/REPORT.md), [Phase 18](../cmug2hsil009dm52w5pl4ohvk/REPORT.md),
  [Phase 19](../cmug2tp2h00abm52wh93kw10d/REPORT.md)
