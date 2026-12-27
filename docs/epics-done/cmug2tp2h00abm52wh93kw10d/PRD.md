# Enemy rework, phase 19: hazards, line of sight and wrecks for the heavy ships and bosses — PRD

Epic `cmug2tp2h00abm52wh93kw10d`, phase 19 of 20 of the enemy rework.

## The ask

The epic:

> Several shared systems are built before the enemies they are meant to act on, so their interactions with those enemies have no owner. Hazard perception, avoidance, gravity wells, anomalies and wreck fields come in phase 6, mines in phase 7, turrets in phase 8 and jammers and EMP in phase 9. The Heavy Gunship and Carrier (phases 10 and 18), the Space Fortress (phase 11) and the Dreadnought (phase 12) all come later. Real line of sight comes in phase 4, but only the sniper's scope names it; the Missile Corvette and Support Ship (phase 5) and the boss turrets (phases 8, 10 and 11) do not. This phase connects those finished systems to the enemies that arrived after them. Heavy ships and bosses get hazard profiles, so a gravity well pulls them and they partly resist it according to their mass, instead of ignoring it. The same physical rules apply to them for mines, gravity fields, jammers and EMP. The Carrier positions its escorts between itself and hostile turrets, and heavy ships use wrecks and hazards as tactical tools the way the smaller enemies do from phase 6 on. When a capital ship dies, it sometimes leaves a wreck or debris obstacle that blocks line of sight, on the phase-6 wreck-field machinery. This is separate from the destroyed-module wreckage phases 10–12 leave on a living hull. Each enemy gets its line-of-sight rule: the sniper and boss turrets hold fire when the shot is blocked, the Missile Corvette still fires because its missiles can curve around obstacles, and the Support Ship needs line of sight to repair or shield an ally. Any new art is limited to the capital-ship wreck remnants, within the faction readability rules. This phase's own research decides the details from the as-built reports of phases 4–12 and 18.

Scope of this phase, as given: `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §3.2.5 shared hazard perception and its key rule (hazards affect enemies
by their physical rules unless the movement profile resists), applied to the Heavy Gunship, Carrier, Space Fortress and Dreadnought; §6.7
'heavy enemies can partially resist the pull' and 'actually dragged inward'; §18.6 'hazard avoidance should be intentional' and 'hazards can
be tactical tools', for the ships built after phase 6, including 'carriers position escorts between themselves and turrets'; §6.6 'enemies
should respect the jammer', §6.9 mines and §11.4 EMP Pulse / Gravity Field, applied to the heavy ships and bosses; §6.8 wreck remnants, as a
temporary obstacle around a destroyed capital ship; §28 line-of-sight rules for the Missile Corvette, the Support Ship and boss turrets; §21–23
art for the capital-ship wreck remnants only; §40 deterministic tests in both the Open Space and Assault harnesses.

The original idea, in the owner's words:

> Analyze the files with ideas, add improvements to it if you have any great ideas, research and create a plan to implement ALL those ideas. Be sure, to add in the review all changes you proposed at the top of the document, if you have any.  ENEMIES_OPEN_SPACE_REWORK_IDEAS.md - file with all ideas proposed.   ENEMIES.md - current implementation.

## Owner feedback

No note from the owner on this phase's plan is recorded. The AI plan review asked for changes once (13 findings, 7 blocking, all
accepted) and approved the revision with six small points (see `REPORT.md` → *Decisions and course changes*).

## Player-facing goal

The Heavy Gunship, Carrier, Space Fortress and Dreadnought stop ignoring the battlefield. They steer round wrecks and wells, a well
drags them by their mass, and mines, blasts and EMPs reach them. Each gun holds fire when a wreck is in its own way. Guided missiles
bend round wrecks unless the player hugs one. A dead capital ship can leave large pieces to hide behind.

## Scope

In: the four ships; the shared hazard, EMP, rocket, wreck and beam code they needed; the Support Ship's shield; the Carrier's drones; nine
wreck textures; a gravity well and a derelict in the hub; smoke on plain ships.
Out, on purpose: enemy hulls blocking sight, squad-shared cover, wreckage of turrets and jammers, route ships feeling hazards, torque or
multi-point hazard sampling, solid hulls, torpedoes and bombs stopping on a wreck, the Razor Drone inspecting debris (§18.5), and the
difficulty of every new number (Phase 20).

Changes against the epic text (plan §1.2): the guns' sight rule already existed and only moved from the hull centre to each gun; the Sniper
needed nothing; no turret is hostile to a Carrier, so its drones screen it from the **player**; two hand-overs from earlier phases were
taken (beams and rings against parts; a damaged look for plain hulls).

## Constraints

- Every shared change is opt-in: a world with no hazard, wreck or asteroid stays bit-identical; small-ship hazard rows, rocket dodge rows,
  hub seed rows and `test_assault_determinism.gd` are not edited.
- `EnemyMover` and `RouteFollower` stay the only writers of motion; a hazard never writes it.
- Behaviour rows run in both harnesses; GUT time at or under 225 s.
- Art: strict top-down, no lights, no rim, the picture is the collision.

## Open questions at the time

The plan put seven choices to the owner, each with a default taken if they said nothing. No answer is recorded, so the defaults were built.

| Question | Built |
|---|---|
| Should the Carrier's drones screen it from the player? | Yes |
| How often do capital ships leave a wreck? | Bosses always, Carrier 75 %, Heavy Gunship 50 % |
| Should guided missiles bend round wrecks? | Yes, except close behind the wreck; plain rockets still hit it |
| Should wells, mines and blasts damage a Carrier's or boss's parts? | Yes, one part per pulse |
| May the hub get a well and a wreck near the Heavy Gunship? | Yes |
| Should enemy lasers damage the parts of big ships? | Yes |
| Should ordinary ships smoke when nearly dead? | Yes |

## The tasks

**t1 — The test run gets at least 9 seconds faster, so this phase's tests fit under the time limit** (medium). Bring GUT from 216.5 s to 207 s or less with the legal means of tests/README.md (16x clock for tick-paced files, shared replays, a proven bit-identical speed-up if needed). Touches test files, tests/README.md and, only for the last means, the fighter's tick.
*Accepted when:* GUT <= 207 s in scripts/gate-time.sh, or the reached number and why. No assertion, tick count, sample count or bound changed. Before / after per file in tests/README.md.

**t2 — Each gun on a big ship or turret holds fire when a wreck is in its own way** (medium). TurretMount.line_clear() casts from the muzzle, only when a shot could start or go on. The brains of the Carrier, Heavy Gunship, Space Fortress, Dreadnought and Defense Turret ask it per mount instead of once from the hull centre. Route cues keep firing.
*Accepted when:* The rows of test_gun_line_of_sight.gd pass in both harnesses, with the old centre ray as failing control. The first check of a fight is a real ray. No ray is cast in a world without blockers. test_defense_turret.gd row 15 unedited. Report GUT time before and after (scripts/gate-time.sh).

**t3 — A Support Ship can only shield an ally it can see** (small). support_ship_brain.gd stops feeding the projected shield after 0.5 s of a blocked line and projects a new one when the line clears. The route cue is unchanged.
*Accepted when:* The four rows in test_support_ship.gd pass in both harnesses.

**t4 — Big ships stop wasting guided rockets on a player inside a jammer field** (small). RocketBatteryMount.pick_kind() turns PURSUIT into DUMB at a jammed player after today's draw; an ordered kind stays ordered. The energy torpedo and the pursuit bomb fly straight inside a lit field.
*Accepted when:* Rows in test_defense_turret.gd, test_carrier.gd and test_enemy_ordnance.gd pass; the random sequence is proven unchanged.

**t5 — Guided enemy missiles curve around a wreck, unless you hug it** (medium). New CoverDetour helper used by EnemyRocket: it finds a wreck with the missile's body width and goes round until there is room for that body. Launchers that already mix in guided rockets, and the Missile Corvette, pick a guided one when their line is blocked.
*Accepted when:* Per guided kind at least 8 of 9 rockets, launched together at wrecks of r 25 / 40 / 80 and up to 60 px off the line, get past; plain rockets all hit; a player 60 px behind the wreck is safe. A blocked Dreadnought fan is still five plain rockets. Existing dodge rows unedited. Report GUT time before and after (scripts/gate-time.sh).

**t6 — Mines, gravity wells, exploding wrecks and EMPs work on the Carrier and the bosses** (medium). Hazards.pulse_damage() and EmpPulse ask a big ship whether the blast touches its hull; the nearest open part pays, once per pulse (the Heavy Gunship's hull bar for the Gunship). New HullReach helper, hull_gap() and hazard_hurt_box() on the four roots.
*Accepted when:* The rows of test_heavy_hazards.gd for damage and EMP pass in both harnesses. test_hazards.gd and test_emp_pulse.gd unedited and green.

**t7 — Gravity wells drag the Carrier and nudge the Space Fortress, and both steer around danger** (medium). New resistance, avoidance and margin values; the Carrier pushes out of a well at whole engine speed in every Open Space phase but the ram; neither ship avoids hazards within 250 px of a fixed destination, so it can settle there; resistance 1.0 only during the Carrier's Assault crossing and while its ram is armed with a live engine.
*Accepted when:* Drift per ship matches the formula within 5 %. Hull centre to wreck edge stays at least 100 px (Carrier) and 185 px (Fortress). With the player at 450 px, a Carrier with one or two engines leaves a well and one with none does not. The crossing stays 90 +/- 1 px/s and an armed Carrier never leaves its leash circle. Pinned config rows updated on purpose.

**t8 — The Dreadnought turns away from wells and wrecks instead of sliding or flying through them** (medium). EnemyMover gains steer_clear() and avoid_by_heading, which keeps the memory of the chosen side; DreadnoughtBrain bends its wanted heading with a long lookahead, in Open Space only, and only when avoidance changed it. Its ram ignores hazards.
*Accepted when:* The rows in test_dreadnought_movement.gd pass: at least 105 px from hull centre to edge head on and off the line, the chosen side never flips, velocity along the nose within 1 degree, and a bit-identical path with only its own exhaust around.

**t9 — Nine broken-hull pieces, drawn to match the ship that died** (medium). Art for the capital wrecks: one Heavy Gunship, two Carrier, three Dreadnought and three Fortress pieces, each filling its collision circle. Use the pixel-art-generation skill; try cutting them from the existing hull textures first.
*Accepted when:* Nine PNGs in assault/assets/sprites/wrecks/capital/ pass test_capital_wreck_sprites.gd, and each was opened and looked at next to its ship.

**t10 — A large wreck piece stays ghostly until you are clear of it, then becomes solid cover** (medium). Wreck.solid_once_clear, piece_group and the alive cap by group; WreckScenes.capital_pieces() / spawn_capital(); nine scenes under assault/scenes/hazards/wreck/capital/. No ship leaves them yet.
*Accepted when:* Rows in test_wreck.gd and test_wreck_spawning.gd pass in both harnesses; a ghost is never offered as cover; every gap between pieces is at least 64 px; today's wrecks behave exactly as before. Report GUT time before and after (scripts/gate-time.sh).

**t11 — A destroyed capital ship leaves its broken hull behind as cover** (medium). ShipConfig.capital_wreck and wreck_chance on the four (Gunship 50 %, Carrier 75 %, bosses always); BaseEnemy._maybe_leave_wreck() spawns the pieces; the two bosses call it at the end of their death sequence.
*Accepted when:* Rows in test_wreck_spawning.gd pass in both harnesses; a player at the hull's centre is neither moved nor hurt; no wreck holds a level section open; test_layout_boss_tails.gd unedited.

**t12 — A capital ship crushes small wrecks it runs into, and a ram smashes any wreck** (medium). New HullCrusher component on the four scenes, is_ramming() on the roots, Wreck.crush().
*Accepted when:* The crusher rows in test_heavy_hazards.gd pass in both harnesses; placed structures survive a cruising hull and die to a charge.

**t13 — The Space Fortress keeps danger zones between itself and you, and the Dreadnought drives you towards them** (medium). One more score term in FortressBrain.pick_station_point() and one more tie-break in DreadnoughtBrain._update_side(), both from Hazards.dangers_around().
*Accepted when:* Hand-ticked rows for both ships pass; without hazards, and with only exhaust trails around, both make exactly today's choices.

**t14 — A nearly dead Heavy Gunship boosts behind a wreck and lets its missiles come around it** (medium). HeavyGunshipBrain picks a cover point for its emergency boost, claims the wreck, boosts with room to brake, holds behind it for the missile window, then goes on as today.
*Accepted when:* Rows in test_heavy_gunship_phases.gd pass in both harnesses: 1.6 s after the boost starts it is within 40 px of the cover point and stays there for the window; with no usable wreck the boost is bit-identical.

**t15 — The Carrier's drones shield it from your fire before they attack** (medium). SwarmDroneBrain.Phase.GUARD, handed out by CarrierHangars on launch in Open Space until the core opens: up to 6 s on the line between the Carrier and the player, the centre filled first.
*Accepted when:* Rows in test_carrier_hangars.gd pass, including a real bullet stopped by a drone and an Assault row showing the rule is off there; no guard once the missile bank is armed; drones without a carrier behave as before.

**t16 — The hub has a gravity well and a derelict on the Heavy Gunship's ground, so you can meet all this** (small). New HeavyGround node in sector_hub.tscn with its own clearance sweep; only the Heavy Gunship may be near it.
*Accepted when:* The new sweep in test_sector_hub_patrol.gd passes and can reject; patrol seeds, composition and the TacticalSpace tests unchanged.

**t17 — Enemy laser walls and rings damage the parts of a Carrier or boss they cross** (medium). EnergyHitScan.deliver() sends the hit to the nearest open part under the beam or ring, through beam_hurt_boxes() on the three armoured ships. First candidate to cut.
*Accepted when:* Rows in test_enemy_beams.gd and test_energy_ring.gd pass; own weapons never hurt own parts; every existing row unedited.

**t18 — Ordinary enemy ships smoke when they are nearly dead** (small). BaseEnemy starts a LowHealthSmoke at 35 % health, created only when needed. No new art. Second candidate to cut.
*Accepted when:* Rows in test_base_enemy.gd pass; swarm drones, structures and ships built from parts are left out.

**t19 — The phase is documented and closed** (medium). Check every requirement against what was built, update the project docs, the four ENEMY.md files, the roster page and CLAUDE.md, write the dossier and the as-built section of the decision log, with the owner's play-check list.
*Accepted when:* Dossier in docs/epics-done/cmug2tp2h00abm52wh93kw10d/; Phase 19 as-built section in DECISIONS.md; test_enemy_docs.gd green; final GUT time reported, 225 s or less.
