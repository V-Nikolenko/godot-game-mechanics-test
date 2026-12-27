# Enemy rework, phase 20: late-system integration — PRD

Epic `cmug352ue00egm52wcypbbwit`, phase 20 of 20 of the enemy rework. The last phase.

## The ask

The epic:

> Some requirements in the idea fall between phases because of the order they were built in. Phase 19 closes the same kind of gap for the heavy ships; this phase closes the ones that remain. First, turrets can be linked to a jamming structure. Phase 8 built turret groups that a power source can switch off, but IDEAS §6.5 also asks for turrets connected to a jamming structure, and jammers only arrive in phase 9. So no phase links a turret group to a jammer: while the jammer stands it helps the turrets, and destroying it weakens the group. Second, the Missile Corvette counterplay 'bait it into a carrier escort' becomes real. Phase 5 built the rockets before any Carrier existed, so this phase makes a steering enemy rocket strike the Carrier's escorts through the normal damage path. Third, the difficulty tiers reach the newer behaviour. Phase 16 applied them to everything built up to then, but the Carrier and Heavy Gunship phase ladders, side beam and broadside (phase 18) and the heavy-ship hazard, wreck and line-of-sight use (phase 19) came later and have no tier behaviour. This phase gives them their Easy/Hard/Very Hard branches: wider or tighter telegraphs, sharper prediction, extra branches on Very Hard, and no HP inflation. Fourth, the phase 17 audit is rerun on what phases 18 and 19 changed. That covers the combat-verb and design checklist, the gameplay-light colours, the size rules, visual-state coverage and the invariant that every enemy has a test in both the Open Space and Assault harnesses. It also brings the roster documentation up to date, so the final roster is checked as it really shipped. This phase makes no new art except the gameplay-light or visual-state fixes that the rerun audit finds missing. Its own research uses the as-built reports of phases 5, 8, 9, 16, 17, 18 and 19 to decide the details.

Scope of this phase, as given:

> ENEMIES_OPEN_SPACE_REWORK_IDEAS.md: §6.5 turrets 'connected to a jamming … structure' (turret-group ↔ Jamming Structure linkage and its destruction consequence; the power-source link is phase 8's); §6.1 Missile Corvette counterplay 'bait it into a carrier escort' against the real Carrier and its escorts; §29 difficulty scaling applied to the behaviour added in phases 18 and 19 (Carrier and Heavy Gunship phase ladders, side beam, broadside, heavy-ship hazard/wreck/line-of-sight tactics), including a Very Hard extra branch and no HP inflation; §1.1, §1.2, §21.1–21.3, §23 and §43 checklist re-audit plus the §40 mode-compatibility invariant rerun over the phase 18–19 changes; ENEMIES.md roster documentation brought up to date with the final as-built roster; §40 deterministic tests for the jammer–turret link, the escort-bait counterplay and the new tier branches in both the Open Space and Assault harnesses.

The original idea, in the owner's words:

> Analyze the files with ideas, add improvements to it if you have any great ideas, research and create a plan to implement ALL those ideas. Be sure, to add in the review all changes you proposed at the top of the document, if you have any.  ENEMIES_OPEN_SPACE_REWORK_IDEAS.md - file with all ideas proposed.   ENEMIES.md - current implementation.

## The tasks

### t1 — The test run gets at least 5 seconds faster, so this phase's tests fit under the time limit

Turn awaited frames into work in test_wreck_spawning.gd and test_enemy_ordnance.gd first (shared replays, hand-ticked rows), then other files whose wall time is far above their CPU time, and only last a proven bit-identical speed-up of the fighter tick. Touches test files and tests/README.md.

*Accepted when:* GUT at 215 s or less in scripts/gate-time.sh, or the number reached and why. No assertion, tick count, sample count or bound changed. Before and after per file in tests/README.md.

### t2 — A jamming tower linked to a turret nest makes its guns fire faster; destroying the tower stuns them for two seconds

The link itself: TurretMount.cooldown_factor, DefenseTurret.set_cooldown_factor(), the JammingStructure provider side with its link lines and two config fields, and TurretGroup.link_jammer() / jammer_path / jammer_link_changed. The reactor's rule (its death darkens the group) is unchanged. Nothing is placed in a level yet. Updates jamming_structure/ENEMY.md and turret_group/STRUCTURE.md.

*Accepted when:* The rows of the new tests/integration/test_jammer_link.gd pass in both harnesses, with factor 1.0 giving an identical list of shot ticks. A linked turret never runs out of rounds at Very Hard. No existing row of test_turret_group.gd, test_defense_turret.gd or test_jamming_structure.gd is edited; the jammer config has left EXEMPT in test_difficulty_roster.gd. Report GUT time before and after (scripts/gate-time.sh).

### t3 — The Open Space defence site's turrets are helped by the sector jammer beside them, and no longer shoot it down

Set jammer_path on HubDefenseSite in sector_hub.tscn, and add the Assault preset jammed_pair.tscn with its WaveBuilder constant. The preset is not placed in a level here.

*Accepted when:* In the real hub scene the sector jammer is linked, in the site's owner group and still a direct child of EnemyContainer; the site's beam costs it no HP. The preset spawns through a real WaveManager, is linked and scored, and drifts out without a stun. test_sector_hub_patrol.gd green unedited. Report GUT time before and after (scripts/gate-time.sh).

### t4 — The Fortress and the Dreadnought warn you before every shot: battery lights, a core glow before the bullet ring, a white light when the ram locks

Yellow part lights while a battery or broadside telegraphs (drawn above the gun heads), a 0.5 s yellow core cue before each core bullet ring and never a ring without it, the Dreadnought's engine lights white from the freeze of its ram line, and the two hidden root lights removed. Touches the two boss scenes, their roots and brains, space_fortress_config, and NO_LIGHT in test_state_light_sizes.gd.

*Accepted when:* For every battery and broadside the light is yellow on exactly its telegraph ticks; a wreck's stays off; an EMP turns it off at once. The core is yellow for 30 ticks before each ring, also when the fortress enters the view in its last phase, when the player was lost in the middle of the cue, and after an EMP that began with 0.1 s left. The ram's light is yellow one tick before the freeze and white on it. Both harnesses. Report GUT time before and after (scripts/gate-time.sh).

### t5 — The Carrier's warning light is visible again, and red on the big ships means a gun can really fire

Move the Carrier's StateLight from under the opaque core art to bare hull, count a mount as armed on the Carrier and the Heavy Gunship only when it may fire, and add a gate that no light in any enemy scene is covered by opaque art drawn after it.

*Accepted when:* The sweep in test_state_light_sizes.gd passes over every enemy scene and fails on its two synthetic scenes. With a wreck in every gun's line the hull light is not red; with a clear line it is. The only existing row changed is test_heavy_gunship.gd::test_a_gun_parts_light_is_yellow_exactly_while_its_mount_charges, whose hull expectation now asks the mount's can_fire. Report GUT time before and after (scripts/gate-time.sh).

### t6 — A ship dies and pays out only once, the Bomber closes its bay when it changes its mind, and smoke stops falling

A death latch in BaseEnemy (asked by the Salvage Drone before its payout), BomberBrain clears its bay cue when the line moves away, and LowHealthSmoke gets zero gravity. Skip the smoke part if the owner answered no to question 4.

*Accepted when:* Two lethal hits in one frame give one death, at most one wreck roll and one payout on a fighter, a Salvage Drone, a Carrier and a Dreadnought, with a control that shows two. The bay closes on a re-plan that moves the start away and does not flicker inside the margin; every drop still has at least 0.25 s of yellow. The smoke has no gravity. Report GUT time before and after (scripts/gate-time.sh).

### t7 — The Carrier gives longer warnings and openings on Easy and aims better on Hard

Tune side_beam_telegraph (new), ram_lead_min / ram_lead_max, ram_recover_seconds and guard_seconds in CarrierConfig, pass the config's warning to the side beam, and add or change the two fairness rules in difficulty_inequalities.gd.

*Accepted when:* The built Carrier has the plan's values at all four levels; the beam's measured warning matches them; Normal's beam ticks are identical to before. Both registry rules hold at all four levels and can fail. test_difficulty_identity.gd green unedited. Report GUT time before and after (scripts/gate-time.sh).

### t8 — On Very Hard the Carrier answers with its other side beam when you cross over while the first one burns

side_beam_answer in CarrierConfig (Very Hard only) and its rule in CarrierBrain, Open Space only: the brain remembers the side the player crossed to and starts that side's beam once the first is out, only while the player is still there. The ordinary beam clock is not touched by the crossing. One answer per ordinary beam, always with the full warning.

*Accepted when:* A player carried across gets one answer after the first beam is out, with a 1.0 s warning. A player who crosses and returns gets no beam from either side until a full period after the first. After an EMP during the first beam, or while the answer waits, the next beam is the ordinary one, a period plus the EMP later. None at Normal or Hard, for a player who stays, from a dead gun, in Assault or on a route. Random draws at Normal and Hard are unchanged. Report GUT time before and after (scripts/gate-time.sh).

### t9 — The Heavy Gunship overheats sooner on Easy, its rockets steer better on Hard, and its broadside is always avoidable on Very Hard

heat_limit and boost_takes_cover in HeavyGunshipConfig, a 0.5 s floor for the broadside wall's warning, rocket_difficulty_cap() removed, and the rule broadside_wall_leave in difficulty_inequalities.gd.

*Accepted when:* Built values at all four levels match the plan. The Easy ship vents after three bursts and boosts straight away past a usable wreck; Normal claims it. The self-hit rows still show no rocket hitting its own ship at Very Hard. The registry rule holds and can fail. Report GUT time before and after (scripts/gate-time.sh).

### t10 — On Very Hard an overheated Heavy Gunship hides behind a wreck to cool down, so you have to fly round it

vent_takes_cover (Very Hard only) and vent_cover_extra in HeavyGunshipConfig; HeavyGunshipBrain reuses the emergency boost's cover search and claim at the start of a vent.

*Accepted when:* With a usable wreck the ship hides from a still player for the second half of a 2.76 s vent, its vents open on every tick, and a circling player has a line to it for at least 1.7 s. Coming close, freeing the wreck or entering the emergency phase releases the claim; the first two leave the vent at its full 2.76 s. Without a wreck, at Hard, or on a route it is today's vent. Report GUT time before and after (scripts/gate-time.sh).

### t11 — On Easy a wreck always stops missiles and the bosses do not push you towards danger zones; on Hard the Fortress uses them more

danger_side_bonus per level (Fortress), herds (Dreadnought), goes_round_cover (EnemyRocket, also in its pool reset list) and swaps_blocked_dumb (RocketBatteryMount, MissileCorvetteConfig).

*Accepted when:* Each Easy row stands beside a Normal control: Fortress station, Dreadnought side, a rocket dying on the wreck, both launchers keeping Dumb with the same number of random draws. A pooled rocket reused by a Normal ship curves again. Values at all four levels. Report GUT time before and after (scripts/gate-time.sh).

### t12 — You can lead a Missile Corvette's guided rockets into a Carrier's drones, and meet the two together in Open Space

Tests that pin the counterplay in both modes (no rocket code changes) and a thirteenth random encounter, carrier_missiles, in EncounterCatalog. Updates the encounter rows that pin twelve, docs/enemy-roster.md and the two ENEMY.md files.

*Accepted when:* tests/integration/test_escort_bait.gd: a drone on the line takes rocket damage in both harnesses, two hits kill it, and both controls (no drones, 250 px off the line) show no escort hit. test_cover_detour.gd proves a rocket never steers round a ship. Thirteen encounter ids, the first twelve unchanged; threat 21 is refused at Easy's budget and accepted at Normal's; the four rows of test_encounter_dynamic.gd that count twelve now count thirteen (total weight 13.25), and no other encounter row changes. Report GUT time before and after (scripts/gate-time.sh).

### t13 — Level 1 has a linked jamming tower on Hard and Very Hard, a gentler Carrier on Easy and extra shots on Very Hard

Edit level_1_layout.tscn only: JammedPair as the last child of PlanetApproach/W19_62_0s (Hard and Very Hard), the lone jammer kept for Easy and Normal, one Carrier beam cue off on Easy, and one extra Very Hard cue each for the Carrier (battery, 6.7 s) and the first Heavy Gunship of CloudDescent's 62 s wave (cannon, 2.6 s). Three existing assertions get the new rules the plan gives them. If the owner answered no to question 1, leave the pair out and keep the lone jammer everywhere.

*Accepted when:* Zero lint errors at all four difficulties against the unchanged budget. Normal compiles to the same entries, cues and seed positions. One tower at every difficulty, two linked turrets only at Hard and Very Hard. Changed on purpose, and nothing else: 'Hard keeps everything Normal has' in test_difficulty_layouts.gd (one named swap, JammingStructure for JammedPair); in test_level1_patterns.gd the count of beam cues (Easy 1, others 2) and the drift model (also a TurretGroup, half size 88 px from its slots). No other ship's route meets a lit Carrier beam. Both added cues fire. test_assault_determinism.gd green unedited. Report GUT time before and after (scripts/gate-time.sh).

### t14 — Both bosses are proven to go through all their phases the same way in Open Space and in Assault

Let a SPECS entry in tests/helpers/mode_specs.gd carry several phase runs, each naming its driver method, and add one for the Space Fortress and two (hull, engines) for the Dreadnought.

*Accepted when:* The three new runs pass in both worlds with the same parameters; an unknown driver name is reported as a failure. The Carrier's and the Heavy Gunship's runs are unchanged. Report GUT time before and after (scripts/gate-time.sh).

### t15 — The design checklist is checked again for every enemy that changed since the last audit

Rerun the Phase 17 audit over what Phases 18 to 20 changed: read the code of ten ship families against their ENEMY.md files and correct what is wrong. Also two config comments and one stale reason in test_difficulty_roster.gd. No code changes; defects found go to Follow-ups. The other documents belong to the next task.

*Accepted when:* Each audited ship is listed in the report with what was checked and changed, and the report says what CLAUDE.md, docs/enemy-roster.md and the architecture docs must now say. test_enemy_docs.gd, test_sprite_readability.gd, test_state_light_sizes.gd, test_mode_compatibility.gd and test_difficulty_roster.gd pass.

### t16 — The enemy documents describe the roster as it really shipped

Put the final roster at the top of the idea's ENEMIES.md with the old text kept below as history, and bring docs/enemy-roster.md, CLAUDE.md, the turret group and jamming structure documents and the architecture docs up to date, starting from the audit's report. No code changes.

*Accepted when:* ENEMIES.md opens with 28 enemy rows and none of its old text is lost (the diff only adds lines). docs/enemy-roster.md names the thirteenth random encounter and which Carrier encounters Easy allows. The stale line on enemy energy weapons in CLAUDE.md is corrected. test_enemy_docs.gd passes.

### t17 — The enemy rework is closed with a report and one play-check list for the whole of it

Write the epic dossier (PRD.md, SOURCES.md, REPORT.md) in docs/epics-done/cmug352ue00egm52wcypbbwit/ and append the as-built section to DECISIONS.md. No code changes.

*Accepted when:* The three files exist; REPORT.md has the numbers, the deviations, the known gaps and the play-check list that also carries the open points of Phases 17 to 19. Final figures of scripts/gate-time.sh and scripts/check-test-leaks.sh are in it.

## Owner feedback

No note from the owner on this phase's plan is recorded. The AI plan review asked for changes once (13 findings, 2 blocking, all
accepted) and approved the revision with six small points (see `REPORT.md` → *Decisions and course changes*).

## Player-facing goal

A jamming tower by a turret nest helps it, and destroying the tower buys a two-second opening. A Carrier and a Missile Corvette can
be met together, and the Corvette's missiles can be led into the Carrier's drones. The big ships fight differently by difficulty,
with no extra health: longer warnings and openings on Easy, better aim and recovery on Hard, one new trick each for the Carrier and
the Heavy Gunship on Very Hard. Warnings that were missing or hidden on the Carrier and both bosses can be seen.

## Scope

In: the jammer–turret link (hub site and a level 1 preset); the bait's tests and one encounter; difficulty values for the Phase 18 and
19 behaviour; missing boss warnings, the Carrier's hidden light, honest red lights; three small bugs (dying twice, the Bomber's stuck
bay warning, falling smoke); level 1 difficulty variants; both-modes entries for the two bosses; the audit rerun; the roster documents.

Out, on purpose (plan §6, listed in `REPORT.md` → *Declined*): difficulty of mines, bombs, laser walls, fences and hazards; attack
tokens and morale; switching a dark turret group back on; a third weapon at once on the two bosses; torpedoes and bombs against wrecks;
the broken scene paths of the intro and two missions.

## Constraints

- Normal is identity, bit for bit; difficulty tunes only the whitelisted fields, never HP, damage, speeds, radii or ranges.
- Route ships are always Normal, so level 1's difficulty is `difficulty_mask` on spawns and cues.
- Behaviour rows run in both the Open Space and Assault harnesses.
- GUT time at or under 225 s.
- No new art.

## Open questions at the time

The plan put five choices to the owner, each with a default taken if they said nothing. No answer is recorded, so the defaults were built.

| Question | Built |
|---|---|
| Should level 1 get a linked tower and turrets? | Yes, on Hard and Very Hard only |
| Are the two Very Hard tricks the ones you want? | Yes: the Carrier's answering beam, the Heavy Gunship's vent behind cover |
| May a random encounter bring a Carrier and a Missile Corvette together? | Yes (`carrier_missiles`), rarely, never on Easy |
| Falling smoke: fix it, although it also changes the player's Assault fighter? | Fixed |
| The broken intro / Voeter K05M / Fortuna scene paths | Not part of this phase; still broken |
