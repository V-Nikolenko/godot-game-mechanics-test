# Enemy rework, phase 18: Carrier and Heavy Gunship on the shared boss machinery — PRD

Epic `cmug2hsil009dm52w5pl4ohvk`, phase 18 of 20 of the enemy rework.

## The ask

The epic:

> Phase 10 builds the Carrier and the Heavy Gunship. Phase 11 builds the reusable boss machinery afterwards: reinforcements tied to modules and taken out of the generic Assault enemy container and scoring path, geometry-driven weapons and the boss phase rules. Phase 12 then uses that machinery for the Dreadnought. Three parts of the idea that are written around the Carrier have no owner. Phase 10's scope does not list §24 or §25, and the phase-1 roadmap assigns §10, §24 and §25 only to the fortress and the Dreadnought. The three parts are the Carrier example in §10 (drones launched from specific active or destroyed hangars), the 'long carrier fires a long side beam' example in §24, and the §25 example phase ladder, which describes a carrier: four weapon pods and slow movement, then a shield collapse that starts it moving, then an exposed core with missiles and a rear attack, then engines overloading into a final ram. This phase moves the Carrier's launches off whatever Phase 10 built and onto Phase 11's module-tied reinforcement mechanism, so each hangar owns its launches and its losses change what the player fights next. It gives the Carrier the long-hull side beam, built on Phase 8's beam family. It checks every Carrier phase and every Heavy Gunship phase against the §25 rule that each phase changes at least two of movement, attack pattern, vulnerable areas, arena control, reinforcement behaviour and visual state, and reworks any phase that only means 'less HP'. Both ships keep their Phase 10 art. This phase adds only the sprites and effects the new beam, launch and phase states need, within the faction readability rules. Its own research decides how the Phase 10 and Phase 11 code is reconciled, working from both phases' as-built reports.

Scope of this phase, as given: `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §10 applied to the Carrier (drones launched from specific active or destroyed hangars through the Phase 11 reusable module-tied reinforcement mechanism, outside the generic Assault enemy container and scoring path); §24 applied to the Carrier (the long side beam) and to the Heavy Gunship's broadside geometry; §25 boss phase rules applied to the Carrier and to the Heavy Gunship's §7 HP phases; §23 and §21–23 art only for the new beam, launch and phase states of these two ships; §40 tests in both the Open Space and Assault harnesses.

The original idea, in the owner's words:

> Analyze the files with ideas, add improvements to it if you have any great ideas, research and create a plan to implement ALL those ideas. Be sure, to add in the review all changes you proposed at the top of the document, if you have any.  ENEMIES_OPEN_SPACE_REWORK_IDEAS.md - file with all ideas proposed.   ENEMIES.md - current implementation.

## Owner feedback

- **Plan review.** The AI review asked for changes twice; after the second the owner sent the plan back without a note of their own
  (plan §8). The third round approved it.
- **The side beam's task plan (t6)** hit the two-round review cap with the design accepted and two test-row fixes open. The owner
  decided: **"Build it now"** (`docs/plans/cmy1juvpu01pkpk2xo1qwdpm2/4-review.md`).

## Player-facing goal

The Carrier is a fight in four visible steps: shields over its engines and hangars, then under way with a long beam out of its side, then
an open core with missiles and a stern gun, then a burning ship that rams. Its drones come out of its own hangars and go down with it.
The Heavy Gunship glows when it runs hot and fires a wall of shots along its flank. Destroying a part changes what comes next.

## Scope

In: the two ships, the shared launcher, ram and exhaust code they use, one lint rule, four small textures, level 1's Carrier cues.
Out, on purpose: hazards, hull line of sight, capital-ship wrecks and damaged looks for plain hulls (Phase 19); difficulty beyond the
tags named here and the Gunship's rocket guidance on Hard (Phase 20); defence-site encounters, squad beams, re-pairing lone Twin-Laser
Drones, the anti-approach pulse as an EMP, EMP dropping boss shields, a ram or extra motion on a level route, audio and a boss bar.

## Constraints

- Strict top-down art; Phase 10 art, hurtbox shapes and part positions unchanged.
- The Space Fortress and the Dreadnought must not change; their test files stay unedited.
- Three contexts, one behaviour: Open Space, the Assault constrained brain, an Assault route. On a route a phase changes what a cue
  does, what is vulnerable and what is drawn; it never adds an uncued action and never moves the ship.
- Configs stay flat; HP, damage, speeds, radii and live caps are never difficulty-tuned.
- GUT time at or under 219 s.

## Open questions at the time

The plan put six choices to the owner, each with a default taken if they said nothing. No answer is recorded, so the defaults were built.

| Question | Built |
|---|---|
| Do the Carrier's drones die with it? | Yes, and unpaid, like the bosses' escorts |
| Does a wrecked hangar get one last launch? | No |
| When does the core open? | After three lost parts |
| Is the side beam a thin line or a curtain? | A line |
| Do missiles stay off until the core is open? | Yes |
| May the player still trick the Gunship into its own rockets? | No, they pass through it |

## The tasks

**t1 — A boss's launch bay can wait for room, launch on a cue and answer a lost part** (large). Extend ReinforcementBay and BossReinforcements with the opt-in fields and methods the Carrier's hangars need (per-bay cap, wait for room, finish the door cycle, launch direction from the part, a launch on a lost part, tempo, pull-forward, cue launches, queries) and give EscortContainer an optional linger. Files: global/boss/reinforcement_bay.gd, boss_reinforcements.gd, escort_container.gd, tests/integration/test_boss_reinforcements.gd. No ship uses the new options yet.
*Accepted when:* Every row of 4.1 passes, including: a queued launch never makes a bay "busy" for a cue, and a queued launch without room is skipped. The Space Fortress and Dreadnought test files are green and unedited, and a one-off before/after run of their escorts (tick, position, seed) shows no difference; the result is quoted in the final message.

**t2 — The Carrier's drones come from its own hangars through the boss launcher, and go down with it** (large). Turn CarrierHangars into a front over BossReinforcements: Bay nodes in carrier.tscn, config written to the bays, escorts in the Carrier's escort container, is_dying() with a scuttle and a lingering container, the encounter director's adoption with the idle host, and the route launch cue. Rewrite the tests that assert the old sibling / outlive rule and remove carrier_hangars.gd from the determinism test's SEEDED list.
*Accepted when:* Rows of 4.2 pass in both harnesses. carrier_hangars.gd instantiates nothing. A destroyed hangar launches nothing in any door state; a gun lost as the third part gives the hangar beside it one launch, not two; on a route a lost gun never blocks that side's launch cue; a killed Carrier's live drones die with it and pay no score; a hub Carrier's drones join its encounter and still dock. test_emergent_strike_group.gd is green unedited. The leak check is clean.

**t3 — A level cannot be drawn so that the Carrier's drones vanish in front of the player** (small). Add lint rule L15 launch_outlives_ship and RouteActions.children_die_with_ship(). Files: assault/layout/layout_lint.gd, route_actions.gd, carrier_route_actions.gd, test_layout_lint.gd, and the lint section of docs/architecture/modules/assault.md.
*Accepted when:* A synthetic Carrier leaving 0.5 s too early is an error, one leaving in time is not, the Laser Tender is not checked, and every shipped layout has zero errors at all four difficulties.

**t4 — Art for the overheating Gunship, the dying Carrier and the side-beam lens** (medium). Draw four PNGs with PixelLab under assault/assets/sprites/enemies/: carrier/critical_overlay.png, carrier/beam_emitter.png, heavy_gunship/heat_overlay.png, heavy_gunship/critical_overlay.png. Follow the pixel-art-generation skill; add their size and opacity rows to test_ph10_sprites.gd. No scene change.
*Accepted when:* All four files have the stated sizes, are strictly top-down, line up with the shipped hull textures when laid over them, are at most 90 % opaque and were each opened and looked at. No existing texture changed.

**t5 — Taking the Carrier apart moves it through phases: shields up, then underway, then open core** (large). Add the PhaseDriver with three rungs to carrier.tscn, phase_snapshot(), the collapsing shield over engines and hangars (a generator-free mode of ShieldSector), the slow first phase, the per-phase battery cooldown and the missile bank held until the core opens. Works in Open Space, in the Assault crossing and on a route. New test_carrier_phases.gd. Two rows of test_carrier_hangars.gd and the bank row of test_carrier.gd change on purpose (named in 4.4).
*Accepted when:* Rows of 4.4 pass. test_boss_phase_rules.gd finds carrier.tscn and validates it. Each rung changes every declared aspect in Open Space and at least two in the crossing and on a route. The crossing speed stays 90 px/s. test_shield_sector.gd's existing rows are unedited.

**t6 — The Carrier burns a long beam out of its side, and losing that gun stops it** (large). Add carrier_side_beam.tscn on both gun parts, its clock and turn cap in CarrierBrain, the per-part attack gate for all Carrier weapons, the side_beam route cue, the emitter sprite, the difficulty tags and their inequality. New test_carrier_side_beam.gd.
*Accepted when:* Rows of 4.5 pass in both harnesses. The fairness check reads the scene and config and fails for a synthetic turn cap of 0.35. A dead gun's side is safe from beam and battery. A beam that may not start never silences its battery. No beam stays lit or drawn after an EMP, a suspension or death. The crossing row destroys two parts above the view and sees one beam in the short start window.

**t7 — With its core open the Carrier fires missiles and guards its stern** (medium). Add the stern gun slot with its own random generator, arm it and the missile bank from core_exposed, add the missiles and stern_gun route cues (refused until the core is open), and measure the Carrier's bullet density. New test_carrier_density.gd.
*Accepted when:* Rows of 4.6 pass. Both weapons are silent before the core opens in every context. Density stays inside 13.3 rounds/s mean and 30 in any 2 s, with the bounds unchanged. test_idle_escort.gd and test_emergent_strike_group.gd are green unedited.

**t8 — The Dreadnought's ram works exactly as before, from code another ship can use** (large). Extract the ram cycle from dreadnought_brain.gd into global/boss/ram_cycle.gd and move ram_lane.gd to global/boss/. No behaviour change. New tests/unit/test_ram_cycle.gd; update the docs that name the old path.
*Accepted when:* Every Dreadnought test file is green and unedited. The differential run (one seed per harness, 60 s of critical) shows zero differences and is quoted in the final message. The ram_cycle rows of 4.7 pass.

**t9 — The Dreadnought's exhaust trail works exactly as before, from code another ship can use** (small). Extract the wake laying from dreadnought_brain.gd into global/boss/wake_trail.gd. No behaviour change. New tests/unit/test_wake_trail.gd.
*Accepted when:* test_dreadnought_wake.gd and test_engine_wake.gd are green and unedited; the wake_trail rows of 4.7 pass.

**t10 — A dying Carrier overloads its engines and tries to ram the player** (large). Add the overload rung, the Open Space ram through RamCycle held inside the leash circle, the engine exhaust, the critical overlay and the orange core light. New test_carrier_ram.gd; ladder rows in test_carrier_phases.gd; difficulty tags for the ram. The brain's phase-name list in test_carrier.gd gains the four RAM_* names.
*Accepted when:* Rows of 4.8 pass. The hull centre never leaves the leash circle. The lane leaves both player ships time to step out at all four difficulties. No ram with both engines dead, in the crossing or on a route. No ram lines up while a side beam warns or is lit. With both engines dead the side beams and batteries keep firing.

**t11 — The Heavy Gunship no longer kills itself with its own rockets** (medium). A rocket's damage is dealt by the target's hurt box, not by the rocket, so the exemption goes on the hit box: HitBox.exempt_host / spares(), read by HurtBox._on_area_entered() and by the rocket's own handler, set in EnemyRocket.launch() when the launcher answers rockets_pass_through() and cleared in reset(). The Heavy Gunship and the Carrier answer true; every other launcher behaves as today. Files: global/components/hitbox_component.gd, hurtbox_component.gd, enemy_rocket.gd, heavy_gunship.gd, carrier.gd, tests/unit/test_hitbox_hurtbox.gd, test_enemy_rockets.gd, test_heavy_gunship.gd, and the HitBox / HurtBox entries of docs/architecture/modules/global.md.
*Accepted when:* Rows of 4.9 pass, the through-the-hull and through-a-part rows on real physics with a control that takes the damage. A one-off run of 24 seeds at Normal and at Hard shows zero HP lost and zero detonations on the ship's own hull and parts, with its overlap count above zero, and is quoted in the final message. rocket_difficulty_cap() is unchanged.

**t12 — You can see when the Heavy Gunship overheats and when it is nearly dead** (medium). Put the Heavy Gunship's three health bands on a PhaseDriver, add phase_snapshot() and the heat and critical overlays, and make the overlays show on a level route too. New test_heavy_gunship_phases.gd; the band-edge rows in test_heavy_gunship.gd move by one hit point.
*Accepted when:* Rows of 4.10 pass. test_boss_phase_rules.gd validates heavy_gunship.tscn. Heat, venting and emergency boosts behave as before. On a route the overlays change with the phase and the vents never open; two changed aspects on a route is the next task's row, not this one's.

**t13 — A hot Heavy Gunship fires a wall of shots along its whole side** (medium). Add the BROADSIDE_WALL turret mount variant, a second slot with its own random generator (TurretMountSlot.rng) and the same 160 degree arc as the first on both battery parts, and switch the batteries to it from overheat (two walls in emergency), in the brain and in the battery route cue. Add the weapon and walls-per-burst entries to phase_snapshot(). Seven existing test rows change on purpose; 4.11 names them, including the head-sprite rule of test_ph8_sprites.gd.
*Accepted when:* Rows of 4.11 pass in both harnesses and on a route, where overheat and emergency each change at least two aspects. The wall can be left in time by the slower player, read from the scene, and a synthetic wider wall fails. A dead battery fires neither weapon; a burst already firing at the switch finishes. On a route, nose down at a level 1 hold with the player at view y 560 and 650, a damaged hull fires its walls from every spot where a healthy one fires its bursts. The two 60 s chase rows stay green.

**t14 — Wrecked gun banks on both heavy ships throw sparks** (small). Add global/components/wreck_sparks.gd and attach it to the weapon parts of the Carrier and the Heavy Gunship, started when the part is destroyed.
*Accepted when:* Rows of 4.12 pass; the determinism test is unedited and green.

**t15 — Level 1's Carrier uses its side beam, and its missiles once you open the core** (medium). Add side_beam and missiles cues to the Carrier spawn in level_1_layout.tscn, in windows where no other level ship crosses the beam, and move its starboard battery cue if that is needed to fit a beam on each side. Add the row that checks the four Heavy Gunship spawns still fire once damaged. Update test_level1_patterns.gd and the level 1 notes in assault.md.
*Accepted when:* Rows of 4.13 pass and no cue is refused. Each of the four Gunship spawns, at 60 % health with the player at view y 600, fires a wall wherever the healthy ship fires. Zero lint errors at all four difficulties with the budget unchanged. The final message lists the chosen cue times, any battery cue that moved and, if one side got no beam, why.

**t16 — Both ships prove their phases in both modes, and the game's documentation describes them** (medium). Add the shared phases spec to mode_specs.gd for both ships, re-read both ENEMY.md checklists, the roster table, global.md, assault.md, PROJECT.md and CLAUDE.md against the code, run the gate, leak and timing scripts, and write the epic dossier in docs/epics-done/cmug2hsil009dm52w5pl4ohvk/ plus the 'Phase 18 - as built' section of DECISIONS.md with the owner's play-check list.
*Accepted when:* Rows of 4.14 pass. GUT time is at or under 219 s, or the overrun is explained. The dossier names every number that was never played, and what Phases 19 and 20 inherit.
